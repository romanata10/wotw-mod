-- wotw_tripod_base.lua
-- База всех треножников: процедурная ходьба (IK), ИИ, тепловые лучи,
-- захваты щупальцем, превращение в раба, топот Ходуна, смерть.
include("wotw/definitions.lua")
include("wotw/ik.lua")
if SERVER then
    AddCSLuaFile("wotw/rigs_client.lua")
end

ENT.Base = "base_entity"
ENT.Type = "anim"
ENT.PrintName = "Tripod Base"
ENT.Category = "War of the Worlds"
ENT.Spawnable = false
ENT.AdminOnly = false
ENT.Model = "models/props_junk/popcan001a.mdl"
ENT.WOTWIsTripod = true

local CLASS_TYPE = {
    wotw_walker = "walker",
    wotw_goliath = "goliath",
    wotw_white = "white",
    wotw_red = "red",
}

local FOOTSTEP_SOUNDS = {
    "npc/strider/strider_step1.wav",
    "npc/strider/strider_step2.wav",
    "npc/strider/strider_step3.wav",
    "npc/strider/strider_step4.wav",
    "physics/metal_sheet_impact_hard1.wav",
    "physics/metal_sheet_impact_hard2.wav",
    "physics/metal_sheet_impact_hard3.wav",
}
local ROAR_SOUNDS = {
    "npc/strider/strider_pain1.wav",
    "npc/strider/strider_voice1.wav",
    "ambient/alarms/siren1.wav",
    "ambient/alarms/alarm1.wav",
}
local EXPLOSION_SOUNDS = {
    "ambient/explosions/explosion1.wav",
    "weapons/explosion/explosion_01.wav",
    "weapons/mortar/mortar_explode1.wav",
}
local CHARGE_SOUNDS = {
    "weapons/physgun/physgun_suck.wav",
    "weapons/airboat/airboat_gun_energy1.wav",
    "ambient/energy/gauss1.wav",
    "weapons/smg1/smg1_fire2.wav",
}
local GRAVEL_SOUNDS = {
    "player/footsteps/grass1.wav",
    "player/footsteps/grass2.wav",
    "player/footsteps/concrete1.wav",
    "player/footsteps/gravel1.wav",
    "physics/concrete/concrete_impact_soft1.wav",
}
local SERVO_SOUNDS = {
    "weapons/physgun/physgun_suck.wav",
    "ambient/energy/gauss1.wav",
    "weapons/physgun/physgun_bounce.wav",
}
local HORN_SOUNDS = {
    "npc/scanner/scanner_siren1.wav",
    "ambient/alarms/siren1.wav",
    "npc/strider/strider_voice1.wav",
}
local FIRE_SOUNDS = {
    "weapons/airboat/airboat_gun_energy1.wav",
    "ambient/energy/gauss2.wav",
    "weapons/manhack/mh_fire1.wav",
    "weapons/physgun/physglow.wav",
}

local function isTripodClass(c)
    return c == "wotw_walker" or c == "wotw_goliath" or c == "wotw_white" or c == "wotw_red"
end

local function countTripods()
    local n = 0
    for _, t in ipairs(ents.GetAll()) do
        if isTripodClass(t:GetClass()) and not t.Dead then n = n + 1 end
    end
    return n
end

WOTW.IsTripodClass = isTripodClass
WOTW.CountTripods = countTripods

--- Честное сообщение игроку о нашем лимите треножников (вместо молчаливого удаления)
function WOTW.NotifyTripodLimit(ply)
    if not IsValid(ply) then return end
    local maxT = WOTW.CVarInt("wotw_max_tripods", 6)
    ply:ChatPrint("[War of the Worlds] Достигнут лимит треножников (" .. maxT ..
        "). Изменить: wotw_max_tripods <число> в консоли сервера (0 — без лимита).")
end

--- Спавн из вкладки Entities: заранее проверяем наш лимит и сообщаем игроку
function ENT:SpawnFunction(ply, tr, className)
    if CLIENT then return nil end
    local maxT = WOTW.CVarInt("wotw_max_tripods", 6)
    if maxT > 0 and countTripods() >= maxT then
        WOTW.NotifyTripodLimit(ply)
        return nil
    end
    local ent = ents.Create(className)
    if not IsValid(ent) then return nil end
    ent:SetPos(tr.HitPos + tr.HitNormal * 64)
    ent:SetAngles(Angle(0, ply:EyeAngles().y, 0))
    ent:Spawn()
    ent:Activate()
    return ent
end

local function lerpVec(a, b, t)
    return a + (b - a) * t
end

------------------------------------------------------------------------
-- Инициализация
------------------------------------------------------------------------
function ENT:Initialize()
    if CLIENT then
        if WOTW and WOTW.InitRig then WOTW.InitRig(self) end
        return
    end

    -- Состояние по умолчанию ставим сразу: если что-то ниже в Initialize упадёт,
    -- Think всё равно не будет спамить ошибками на nil-полях.
    self.Grab = { Phase = 0, Timer = 0, Victim = nil, Pos = Vector(0, 0, 0), CooldownEnd = 0, ReachDur = 0.6, HoldDur = 1, From = nil }
    self.Thrown = {}
    self.Legs = {}
    self.Turrets = {}
    self.Enemies = {}
    self.MainTarget = nil
    self.Waypoint = nil
    self.IdleUntil = 0
    self.StuckT = 0
    self.OrbitDir = 1
    self.OrbitFlipT = 0
    self.NextStomp = 0
    self.SpecialT = -100
    self.Dead = false
    self.RemoveAt = 0
    self.ExceedLimit = false
    self.Velocity = Vector(0, 0, 0)
    self.BodyPos = self:GetPos() + Vector(0, 0, 350)
    self.BodyAng = Angle(0, self:GetAngles().y, 0)
    self.Yaw = self:GetAngles().y
    self.Pitch = 0
    self.Roll = 0
    self.LastThink = 0
    self.LastDamageT = -100
    self.FxLast = 0
    self.WOTWType = self.WOTWType or CLASS_TYPE[self:GetClass()] or "walker"
    self.Def = WOTW.Defs and WOTW.Defs[self.WOTWType]

    local ok, err = xpcall(function() self:WOTWInitBody() end, debug.traceback)
    if not ok then
        local msg = "[WOTW-DIAG] Ошибка инициализации треножника:\n" .. tostring(err)
        print(msg)
        file.Write("wotw_diag.txt", msg)
        for _, p in ipairs(player.GetAll()) do
            if IsValid(p) then p:ChatPrint("[WOTW-DIAG] Ошибка инициализации треножника. Подробности: файл data/wotw_diag.txt") end
        end
    end
end

function ENT:WOTWInitBody()
    self.WOTWType = self.WOTWType or CLASS_TYPE[self:GetClass()] or "walker"
    local def = WOTW.Defs[self.WOTWType]
    self.Def = def
    self.WOTWIsTripod = true

    self:SetModel(self.Model)
    self:PhysicsInit(SOLID_BBOX)
    self:SetSolid(SOLID_BBOX)
    self:SetMoveType(MOVETYPE_NONE)
    local phys = self:GetPhysicsObject()
    if IsValid(phys) then
        phys:EnableGravity(false)
        phys:EnableMotion(false)
        phys:SetMass(4000)
    end
    self:SetCollisionBounds(
        Vector(-def.Radius, -def.Radius, -def.BottomDrop),
        Vector(def.Radius, def.Radius, def.TopUp))
    self:SetUseType(SIMPLE_USE)

    -- лимит числа треножников
    local maxT = WOTW.CVarInt("wotw_max_tripods", 6)
    self.ExceedLimit = (maxT > 0 and countTripods() > maxT)

    self.HealthCur = def.Health
    self:SetHealth(def.Health)
    self.Yaw = self:GetAngles().y
    self.Pitch = 0
    self.Roll = 0
    self.BodyAng = Angle(0, self.Yaw, 0)
    self.Velocity = Vector(0, 0, 0)
    self.SpawnPos = self:GetPos()
    self.LastThink = CurTime()
    self.LastDamageT = -100
    self.FxLast = 0

    local pos = self:GetPos()
    local gPos = WOTW.TraceGroundAt(pos.x, pos.y, pos.z + 200, self)
    local nominalH = 0
    for _, leg in ipairs(def.Legs) do nominalH = nominalH - leg.Home.z end
    nominalH = nominalH / #def.Legs
    self.BodyPos = Vector(pos.x, pos.y, gPos.z + nominalH + def.AnkleH)
    self.BodyPos.z = math.max(self.BodyPos.z, gPos.z + 120)

    -- ноги
    self.Legs = {}
    local yawAng = Angle(0, self.Yaw, 0)
    for i, ld in ipairs(def.Legs) do
        local homeOff = Vector(ld.Home):Rotate(yawAng)
        local wx, wy = self.BodyPos.x + homeOff.x, self.BodyPos.y + homeOff.y
        local gp, gn = WOTW.TraceGroundAt(wx, wy, self.BodyPos.z, self)
        local foot = gp + gn * def.AnkleH
        self.Legs[i] = {
            Hip = ld.Hip, Home = ld.Home, Pole = ld.Pole,
            Foot = foot,
            State = "stance", StepT = 0, StepDur = 0.3,
            From = foot, To = foot, StepH = 40,
            Group = 1,
        }
    end
    for gi, group in ipairs(def.GaitGroups) do
        for _, li in ipairs(group) do
            if self.Legs[li] then self.Legs[li].Group = gi end
        end
    end

    -- турели
    self.Turrets = {}
    for i = 1, #def.Turrets do
        self.Turrets[i] = {
            Yaw = 0, Pitch = 0, State = "idle", Timer = 0, Charge = 0,
            Target = nil, NextScan = 0, BurstAcc = 0,
        }
    end

    self.Grab = { Phase = 0, Timer = 0, Victim = nil, Pos = Vector(0, 0, 0), CooldownEnd = 0, ReachDur = 0.6, HoldDur = 1, From = nil }
    self.Thrown = {}
    self.Enemies = {}
    self.MainTarget = nil
    self.Waypoint = nil
    self.IdleUntil = 0
    self.StuckT = 0
    self.OrbitDir = 1
    self.OrbitFlipT = 0
    self.NextStomp = CurTime() + 4
    self.SpecialT = -100
    self.Dead = false
    self.RemoveAt = 0

    self:SetPos(self.BodyPos)
    self:SetAngles(self.BodyAng)
    self:SyncNW()
end

function ENT:OnRemove()
    if CLIENT then
        if WOTW and WOTW.CleanupRig then WOTW.CleanupRig(self) end
        return
    end
    if self.Grab and self.Grab.Victim and IsValid(self.Grab.Victim) then
        self:ReleaseVictim(self.Grab.Victim, nil)
    end
    for victim in pairs(self.Thrown or {}) do
        if IsValid(victim) then victim.WOTWThrownBy = nil end
    end
end

------------------------------------------------------------------------
-- Утилиты трансформации
------------------------------------------------------------------------
function ENT:LocalToWorld(vec)
    return self.BodyPos + Vector(vec):Rotate(self.BodyAng)
end

function ENT:TurretOrigin(tDef)
    return self.BodyPos + Vector(tDef.Offset):Rotate(self.BodyAng)
end

function ENT:TurretMuzzleWorld(idx)
    local tDef = self.Def.Turrets[idx]
    local st = self.Turrets[idx]
    local origin = self:TurretOrigin(tDef)
    local wAng = Angle(self.Pitch + st.Pitch, self.Yaw + st.Yaw, 0)
    return origin + Vector(tDef.Muzzle):Rotate(wAng), wAng
end

function ENT:AnchorWorld()
    if not self.Def.Tentacle then return self.BodyPos end
    return self:LocalToWorld(self.Def.Tentacle.Anchor)
end

function ENT:HasLOS(from, ent)
    if not IsValid(ent) then return false end
    local target = WOTW.AimPoint(ent)
    local tr = util.TraceLine({
        start = from,
        endpos = target,
        mask = MASK_SOLID,
        filter = self,
    })
    if not tr.Hit then return true end
    if tr.Entity == ent then return true end
    if tr.HitPos:Distance(target) < 90 then return true end
    return tr.Fraction > 0.97
end

------------------------------------------------------------------------
-- Сеть (NW2)
------------------------------------------------------------------------
function ENT:SyncNW()
    self:SetNW2Int("wotw_health", math.floor(self.HealthCur))
    self:SetNW2Int("wotw_maxhealth", self.Def.Health)
    self:SetNW2Bool("wotw_dead", self.Dead or false)
    self:SetNW2Float("wotw_deadtime", self.DeadTime or 0)
    self:SetNW2Float("wotw_special", self.SpecialT or -100)
    if self.Legs then
        for i, leg in ipairs(self.Legs) do
            self:SetNW2Vector("wotw_foot" .. i, Vector(leg.Foot))
        end
    end
    if self.Turrets then
        for i, st in ipairs(self.Turrets) do
            self:SetNW2Angle("wotw_turret" .. i, Angle(st.Pitch, st.Yaw, 0))
            self:SetNW2Bool("wotw_firing" .. i, st.State == "fire")
            self:SetNW2Float("wotw_charge" .. i, st.Charge or 0)
            self:SetNW2Vector("wotw_beamend" .. i, Vector(st.BeamEnd or self.BodyPos))
            self:SetNW2Float("wotw_muzzle" .. i, st.MuzzleT or -100)
        end
    end
    if self.Grab then
        self:SetNW2Int("wotw_grabphase", self.Grab.Phase)
        self:SetNW2Float("wotw_grabblend", self.Grab.Blend or 0)
        self:SetNW2Vector("wotw_grabpos", Vector(self.Grab.Pos or Vector(0, 0, 0)))
        self:SetNW2Entity("wotw_grabent", self.Grab.Victim or NULL)
    end
end

------------------------------------------------------------------------
-- ИИ: поиск целей и выбора точки назначения
------------------------------------------------------------------------
function ENT:ScanEnemies(ct)
    self.Enemies = {}
    if WOTW.CVarInt("wotw_passive", 0) >= 1 then
        self.MainTarget = nil
        return
    end
    local range = WOTW.CVar("wotw_aggro_range", 2300) * (self.Def.AggroRangeMul or 1)
    local center = self.BodyPos
    local found = ents.FindInSphere(center, range)
    local list = {}
    for _, ent in ipairs(found) do
        if WOTW.IsHostileToTripod(ent, self) then
            local p = ent:GetPos()
            local d = (p - center):Length()
            table.insert(list, { Ent = ent, Dist = d })
        end
    end
    table.sort(list, function(a, b) return a.Dist < b.Dist end)
    self.Enemies = list

    -- главная цель: ближайшая; фокус на атакующем, если ещё жив и рядом
    local prevMain = self.MainTarget
    self.MainTarget = nil
    if IsValid(self.FocusEnt) and self.FocusUntil and ct < self.FocusUntil then
        if WOTW.IsHostileToTripod(self.FocusEnt, self) then
            self.MainTarget = self.FocusEnt
        end
    end
    if not IsValid(self.MainTarget) and #list > 0 then
        self.MainTarget = list[1].Ent
    end
    -- сигнал/рёв при первой фиксации новой цели (не чаще раза в 18 сек)
    if IsValid(self.MainTarget) and self.MainTarget ~= prevMain and ct - (self.LastHornT or -100) > 18 then
        self.LastHornT = ct
        local hpitch = 90
        if self.WOTWType == "walker" then hpitch = math.random(52, 66)
        elseif self.WOTWType == "goliath" then hpitch = math.random(78, 92)
        else hpitch = math.random(105, 122) end
        self:EmitSound(WOTW.PickSound(HORN_SOUNDS), 98, hpitch, 1, CHAN_STATIC)
    end
end

function ENT:PickWaypoint(ct)
    local base = self.SpawnPos
    local ang = math.random() * 360
    local dist = math.random(900, 2400)
    local rad = math.rad(ang)
    local x, y = base.x + math.cos(rad) * dist, base.y + math.sin(rad) * dist
    local gp = WOTW.TraceGroundAt(x, y, base.z + 400, self)
    self.Waypoint = Vector(gp.x, gp.y, gp.z)
    self.IdleUntil = ct + math.random(2, 5)
end

------------------------------------------------------------------------
-- Движение корпуса
------------------------------------------------------------------------
function ENT:TryMove(nx, ny)
    local def = self.Def
    local from = self.BodyPos
    local to = Vector(nx, ny, from.z)
    if from:Distance(to) < 0.01 then return true end
    local tr = util.TraceHull({
        start = from,
        endpos = to,
        mins = Vector(-def.Radius * 0.75, -def.Radius * 0.75, -90),
        maxs = Vector(def.Radius * 0.75, def.Radius * 0.75, 90),
        mask = MASK_PLAYERSOLID,
        filter = self,
    })
    return not tr.Hit or tr.Fraction > 0.99
end

function ENT:MoveThink(dt, ct)
    local def = self.Def
    local pos = self.BodyPos

    -- точка назначения
    local objPos, stopDist, isEnemy = nil, 150, false
    local grabbing = self.Grab and self.Grab.Phase > 0
    if grabbing then
        objPos, stopDist = pos, 0
    elseif IsValid(self.MainTarget) then
        objPos = self.MainTarget:GetPos()
        isEnemy = true
        stopDist = def.StopDist
        if def.Tentacle and def.Tentacle.Mode == "convert" and (not self.Grab or ct >= self.Grab.CooldownEnd) then
            stopDist = def.ClawApproachDist or def.StopDist
        end
        if def.Tentacle and def.Tentacle.Mode == "throw" and (not self.Grab or ct >= self.Grab.CooldownEnd) then
            stopDist = def.Tentacle.Range * 0.72
        end
    else
        if not self.Waypoint then self:PickWaypoint(ct) end
        objPos = self.Waypoint
    end

    local toObj = Vector(objPos.x - pos.x, objPos.y - pos.y, 0)
    local distObj = toObj:Length()

    -- разворот корпуса
    local yawTarget = self.Yaw
    if distObj > 30 then
        yawTarget = math.deg(math.atan2(toObj.y, toObj.x))
        self.IdleUntil = ct
    elseif isEnemy then
        yawTarget = math.deg(math.atan2(toObj.y, toObj.x))
    else
        -- патрульный осмотр: медленно разворачиваться на месте
        yawTarget = self.Yaw + 12 * dt
    end
    self.Yaw = WOTW.ApproachAngle(self.Yaw, yawTarget, def.TurnRate * dt)

    local fwd = Angle(0, self.Yaw, 0):Forward()
    fwd.z = 0
    fwd:Normalize()
    local diff = math.abs(WOTW.AngleDiff(yawTarget, self.Yaw))
    local speedMul = math.Clamp(math.cos(math.rad(diff)), 0, 1)
    if diff > 78 then speedMul = 0 end

    local desired = Vector(0, 0, 0)
    if grabbing then
        desired = Vector(0, 0, 0)
    elseif distObj >= stopDist then
        if distObj > 1 then
            local dir = toObj / distObj
            desired = fwd * (def.Speed * speedMul) + (dir - fwd) * (def.Speed * 0.45 * speedMul)
            desired.z = 0
        end
    else
        -- в радиусе остановки: медленное боковое маневрирование (особенно Ходуну-крабу)
        if ct > self.OrbitFlipT then
            self.OrbitDir = (math.random(0, 1) == 0) and 1 or -1
            self.OrbitFlipT = ct + math.random(3, 6)
        end
        if isEnemy then
            local side = Vector(-fwd.y, fwd.x, 0)
            desired = side * (self.OrbitDir * def.Speed * 0.22)
        end
    end

    -- ускорение
    local dv = desired - self.Velocity
    local maxDv = def.Accel * dt
    if dv:Length() > maxDv and dv:Length() > 0.001 then
        dv = dv / dv:Length() * maxDv
    end
    self.Velocity = self.Velocity + dv
    self.Velocity.z = 0

    local nx = pos.x + self.Velocity.x * dt
    local ny = pos.y + self.Velocity.y * dt
    if self:TryMove(nx, ny) then
        self.BodyPos = Vector(nx, ny, pos.z)
        self.StuckT = 0
    elseif self:TryMove(nx, pos.y) then
        self.BodyPos = Vector(nx, pos.y, pos.z)
        self.Velocity.y = 0
    elseif self:TryMove(pos.x, ny) then
        self.BodyPos = Vector(pos.x, ny, pos.z)
        self.Velocity.x = 0
    else
        self.Velocity = Vector(0, 0, 0)
        self.StuckT = self.StuckT + dt
        if self.StuckT > 5 and not isEnemy then
            self.Waypoint = nil
            self.StuckT = 0
        end
    end

    -- прибытие в патрульную точку
    if not isEnemy and self.Waypoint and not grabbing then
        if distObj < 220 or (ct > self.IdleUntil and distObj < 400) then
            self.Waypoint = nil
            self.IdleUntil = ct + math.random(3, 6)
        end
    end
end

------------------------------------------------------------------------
-- Процедурные ноги: шаги + подгонка корпуса под рельеф
------------------------------------------------------------------------
function ENT:IKThink(dt, ct)
    local def = self.Def
    local pos = self.BodyPos
    local yawAng = Angle(0, self.Yaw, 0)

    -- замер земли под домашними точками стоп
    local pts = {}
    for i, leg in ipairs(self.Legs) do
        local homeYaw = Vector(leg.Home):Rotate(yawAng)
        local gp, gn = WOTW.TraceGroundAt(pos.x + homeYaw.x, pos.y + homeYaw.y, pos.z, self)
        leg.GroundHome = gp
        leg.GroundNormalHome = gn
        pts[i] = { x = leg.Home.x, y = leg.Home.y, z = gp.z }
    end

    -- плоскость рельефа -> целевой наклон корпуса
    local a, b = WOTW.SolvePlane(pts)
    local targetPitch, targetRoll = 0, 0
    if a and b then
        local slope = math.sqrt(a * a + b * b)
        local maxSlope = 0.55 -- ~29 градусов
        if slope > maxSlope then
            local s = maxSlope / slope
            a, b = a * s, b * s
        end
        local upLocal = Vector(-a, -b, 1)
        upLocal:Normalize()
        targetPitch = -math.deg(math.asin(math.Clamp(upLocal.x, -1, 1))) * 0.9
        targetRoll = -math.deg(math.asin(math.Clamp(upLocal.y, -1, 1))) * 0.9
    end
    targetPitch = math.Clamp(targetPitch, -30, 30)
    targetRoll = math.Clamp(targetRoll, -30, 30)

    -- походка: лёгкое покачивание корпуса и наклон при ускорении
    local speed2d = Vector(self.Velocity.x, self.Velocity.y, 0):Length()
    local spdMul = math.Clamp(speed2d / def.Speed, 0, 1)
    local bobFreq = 2.2 + spdMul * 3.2
    targetPitch = targetPitch + math.sin(ct * bobFreq * 2) * 1.1 * spdMul
    targetRoll = targetRoll + math.sin(ct * bobFreq * 2 + 1.3) * 1.6 * spdMul

    local k = math.min(1, dt * 5)
    self.Pitch = self.Pitch + (targetPitch - self.Pitch) * k
    self.Roll = self.Roll + (targetRoll - self.Roll) * k
    self.BodyAng = Angle(self.Pitch, self.Yaw, self.Roll)

    -- высота корпуса над средней точкой рельефа
    local sumY, cnt = 0, 0
    for _, leg in ipairs(self.Legs) do
        if leg.GroundHome then
            local rotated = Vector(leg.Home):Rotate(self.BodyAng)
            local wantY = leg.GroundHome.z + def.AnkleH - rotated.z
            sumY = sumY + wantY
            cnt = cnt + 1
        end
    end
    if cnt > 0 then
        local targetY = sumY / cnt
        self.BodyPos.z = WOTW.ApproachNumber(self.BodyPos.z, targetY, def.VertSpeed * dt)
    end
    pos = self.BodyPos

    -- кандидаты на шаг
    local lead = 0.32
    local candidates = {}
    for i, leg in ipairs(self.Legs) do
        local rotated = Vector(leg.Home):Rotate(self.BodyAng)
        local pred = pos + rotated + Vector(self.Velocity.x, self.Velocity.y, 0) * lead
        local gp, gn = WOTW.TraceGroundAt(pred.x, pred.y, pos.z, self)
        leg.PredPos = gp + gn * def.AnkleH
        leg.PredNormal = gn
        if leg.State == "stance" then
            local d = leg.Foot:Distance(leg.PredPos)
            candidates[#candidates + 1] = { Leg = leg, Index = i, Dist = d }
        end
    end
    table.sort(candidates, function(x, y) return x.Dist > y.Dist end)

    local threshold = def.MaxStride * (0.72 + 0.55 * spdMul)
    local nLegs = #self.Legs
    local maxAir = (nLegs == 3) and 1 or 3
    local steppingCount, groupStepping = 0, {}
    for _, leg in ipairs(self.Legs) do
        if leg.State == "step" then
            steppingCount = steppingCount + 1
            groupStepping[leg.Group] = true
        end
    end

    for _, cand in ipairs(candidates) do
        local overdue = cand.Dist > threshold * 2.4
        -- группа уже в воздухе: эту ногу пропускаем, пока не станет совсем плохо
        local groupBusy = groupStepping[cand.Leg.Group] and cand.Dist <= threshold * 3
        local canStep = cand.Dist > threshold
            and not groupBusy
            and (steppingCount < maxAir or overdue)
            and not (nLegs == 3 and steppingCount >= 2)
        if canStep then
            local leg = cand.Leg
            leg.State = "step"
            leg.StepT = 0
            leg.StepDur = math.Clamp(cand.Dist / def.StepSpeed, 0.16, 0.5)
            leg.From = leg.Foot
            leg.To = leg.PredPos
            leg.StepH = math.Clamp(cand.Dist * 0.38, 22, def.MaxStepHeight)
            steppingCount = steppingCount + 1
            groupStepping[leg.Group] = true
        end
    end

    -- обновление шагов и стоянки на земле
    for _, leg in ipairs(self.Legs) do
        if leg.State == "step" then
            leg.StepT = leg.StepT + dt / math.max(leg.StepDur, 0.01)
            if leg.StepT >= 1 then
                leg.Foot = leg.To
                leg.State = "stance"
                self:OnFootLand(leg)
            else
                local t = WOTW.SmoothStep(leg.StepT)
                local p = lerpVec(leg.From, leg.To, t)
                p.z = p.z + math.sin(math.pi * leg.StepT) * leg.StepH
                leg.Foot = p
            end
        else
            -- стопа твёрдо стоит на поверхности (склон, крыша, проп)
            local gp, gn = WOTW.TraceGroundAt(leg.Foot.x, leg.Foot.y, pos.z, self)
            local snapped = gp + gn * def.AnkleH
            if snapped:Distance(leg.Foot) > 3 then
                leg.Foot = snapped
            end
        end
    end

    -- гидравлический гул сервоприводов на ходу
    if speed2d > 25 and math.random() < dt * 0.55 then
        self:EmitSound(WOTW.PickSound(SERVO_SOUNDS), 34, math.random(78, 118), 0.5, CHAN_STATIC)
    end

    self:SetPos(self.BodyPos)
    self:SetAngles(self.BodyAng)
end

function ENT:OnFootLand(leg)
    local def = self.Def
    local foot = leg.Foot
    -- пыль
    local ef = EffectData()
    ef:SetOrigin(foot)
    ef:SetScale(def.Radius * 0.02)
    util.Effect("wotw_stepdust", ef, true)
    -- звук шага: металлический удар + слой грунта, тон зависит от машины
    local vol, pMin, pMax = 82, 82, 95
    if self.WOTWType == "walker" then
        vol, pMin, pMax = 98, 52, 68
    elseif self.WOTWType == "goliath" then
        vol, pMin, pMax = 86, 88, 108
    elseif self.WOTWType == "white" then
        vol, pMin, pMax = 80, 96, 118
    else
        vol, pMin, pMax = 84, 92, 114
    end
    self:EmitSound(WOTW.PickSound(FOOTSTEP_SOUNDS), vol, math.random(pMin, pMax), vol * 0.01, CHAN_STATIC)
    if math.random() < 0.75 then
        self:EmitSound(WOTW.PickSound(GRAVEL_SOUNDS), vol * 0.5, math.random(pMin + 12, pMax + 18), vol * 0.006, CHAN_STATIC)
    end
    -- тряска у земли
    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) and ply:Alive() then
            local d = (ply:GetPos() - foot):Length()
            if d < 900 then
                local amp = math.Clamp(3.2 * (1 - d / 900), 0, 3)
                if amp > 0.15 then
                    ply:ScreenShake(foot, amp, 6, 0.35, 900)
                end
            end
        end
    end
    -- раздавить того, кто стоит под стопой
    local crushR = (self.WOTWType == "walker") and 95 or 70
    local crushDmg = (self.WOTWType == "walker") and 130 or 85
    local near = ents.FindInSphere(foot, crushR)
    for _, ent in ipairs(near) do
        if ent ~= self and WOTW.IsAliveEnt(ent) and (ent:IsPlayer() or ent:IsNPC()) then
            local ep = ent:GetPos()
            if math.abs(ep.z - foot.z) < 110 then
                WOTW.DamageEnt(ent, self, crushDmg * WOTW.CVar("wotw_damage_scale", 1),
                    DMG_CRUSH, foot, Vector(0, 0, 1), 500)
                if ent:IsPlayer() then
                    ent:SetVelocity(Vector(0, 0, 380))
                end
            end
        end
    end
end

------------------------------------------------------------------------
-- Турели и тепловые лучи
------------------------------------------------------------------------
function ENT:TurretDesiredPoint(tDef, point)
    local origin = self:TurretOrigin(tDef)
    local dir = point - origin
    local worldYaw = math.deg(math.atan2(dir.y, dir.x))
    local localYaw = WOTW.AngleDiff(worldYaw, self.Yaw)
    local localYawClamped = math.Clamp(localYaw, -tDef.YawLimit, tDef.YawLimit)
    local horiz = math.sqrt(dir.x * dir.x + dir.y * dir.y)
    local worldPitch = math.deg(math.atan2(dir.z, math.max(horiz, 1)))
    local localPitch = math.Clamp(worldPitch - self.Pitch, tDef.PitchMin, tDef.PitchMax)
    return localYawClamped, localPitch, origin
end

function ENT:TurretDesired(tDef, st, target)
    return self:TurretDesiredPoint(tDef, WOTW.AimPoint(target))
end

function ENT:CombatThink(dt, ct)
    local def = self.Def
    if WOTW.CVarInt("wotw_passive", 0) >= 1 then return end
    local claimed = {}

    for idx, tDef in ipairs(def.Turrets) do
        local st = self.Turrets[idx]
        -- сканирование цели
        if ct >= st.NextScan then
            st.NextScan = ct + 0.25
            st.Target = nil
            local bestD = nil
            local origin = self:TurretOrigin(tDef)
            for _, e in ipairs(self.Enemies) do
                local ent = e.Ent
                if not claimed[ent] and WOTW.IsHostileToTripod(ent, self) then
                    if e.Dist < (tDef.Range or 2000) + def.Radius then
                        -- цель должна быть в пределах допустимого разворота башни
                        local aim = WOTW.AimPoint(ent)
                        local dir = aim - origin
                        local worldYaw = math.deg(math.atan2(dir.y, dir.x))
                        local rawLocalYaw = math.abs(WOTW.AngleDiff(worldYaw, self.Yaw))
                        if rawLocalYaw <= tDef.YawLimit + 5 and self:HasLOS(origin, ent) then
                            if not bestD or e.Dist < bestD then
                                bestD = e.Dist
                                st.Target = ent
                            end
                        end
                    end
                end
            end
            if IsValid(st.Target) then claimed[st.Target] = true end
        end

        local targetAlive = IsValid(st.Target) and WOTW.IsHostileToTripod(st.Target, self)
        if targetAlive then
            -- ЛАЗЕРНАЯ УКАЗКА: башня целится не в мгновенную позицию жертвы,
            -- а в сглаженную точку, которая отстаёт при движении цели.
            -- Жертва бегом вбок реально уходит из луча, луч ползёт по земле.
            local aimPt = WOTW.AimPoint(st.Target)
            local tvel = Vector(0, 0, 0)
            if st.Target.GetVelocity then
                local okV, v = pcall(function() return st.Target:GetVelocity() end)
                if okV and v then tvel = v end
            end
            aimPt = aimPt + tvel * 0.1
            if st.AimTarget ~= st.Target or not st.AimSmooth then
                st.AimTarget = st.Target
                st.AimSmooth = aimPt
            end
            local lagRate = 4.2 -- MG следит быстрее, но с разбросом пуль
            if tDef.Kind == "heatray" then
                if tDef.DPS >= 500 then lagRate = 2.7
                elseif tDef.DPS >= 300 then lagRate = 2.3
                else lagRate = 1.9 end
            end
            local aimK = math.min(1, dt * lagRate)
            st.AimSmooth = st.AimSmooth + (aimPt - st.AimSmooth) * aimK
            local desYaw, desPitch = self:TurretDesiredPoint(tDef, st.AimSmooth)
            local turnMul = 1
            if st.State == "fire" then turnMul = 0.28 end
            st.Yaw = WOTW.ApproachAngle(st.Yaw, desYaw, tDef.TurnSpeed * turnMul * dt)
            st.Pitch = WOTW.ApproachNumber(st.Pitch, desPitch, tDef.TurnSpeed * 0.7 * turnMul * dt)
        else
            -- нет цели: медленно оглядываться
            st.Yaw = WOTW.ApproachAngle(st.Yaw, math.sin(ct * 0.4 + idx * 2) * math.min(tDef.YawLimit, 90),
                tDef.TurnSpeed * 0.3 * dt)
            st.Pitch = WOTW.ApproachNumber(st.Pitch, 0, tDef.TurnSpeed * 0.3 * dt)
            if st.State == "charge" then
                st.State = "idle"
                st.Charge = 0
            end
        end

        local settled = false
        if targetAlive and st.AimSmooth then
            local desYaw, desPitch = self:TurretDesiredPoint(tDef, st.AimSmooth)
            local tol = (tDef.Kind == "mg") and 8 or 11
            settled = math.abs(WOTW.AngleDiff(desYaw, st.Yaw)) < tol
                and math.abs(desPitch - st.Pitch) < tol
        end

        if tDef.Kind == "heatray" then
            if st.State == "idle" then
                st.Charge = 0
                if targetAlive and settled and ct >= (st.CoolUntil or 0) then
                    st.State = "charge"
                    st.Timer = tDef.ChargeTime
                    st.Charge = 0
                    self:EmitSound(WOTW.PickSound(CHARGE_SOUNDS), 78, math.random(105, 125), 1, CHAN_STATIC)
                end
            elseif st.State == "charge" then
                st.Timer = st.Timer - dt
                st.Charge = math.Clamp(1 - st.Timer / math.max(tDef.ChargeTime, 0.01), 0, 1)
                if not targetAlive then
                    st.State = "idle"
                    st.Charge = 0
                elseif st.Timer <= 0 then
                    st.State = "fire"
                    st.Timer = tDef.FireTime
                    st.Charge = 1
                    st.MuzzleT = ct
                    self:EmitSound(WOTW.PickSound(FIRE_SOUNDS), 92, math.random(90, 105), 1, CHAN_STATIC)
                    local mPos = self:TurretMuzzleWorld(idx)
                    local efm = EffectData()
                    efm:SetOrigin(mPos)
                    util.Effect("wotw_muzzle", efm, true)
                end
            elseif st.State == "fire" then
                st.Timer = st.Timer - dt
                self:FireHeatBeam(idx, dt, ct)
                if st.Timer <= 0 then
                    st.State = "idle"
                    st.Charge = 0
                    st.CoolUntil = ct + tDef.Cooldown
                end
            end
        elseif tDef.Kind == "mg" then
            if targetAlive and settled and ct >= (st.CoolUntil or 0) then
                st.BurstAcc = (st.BurstAcc or 0) + dt * (tDef.BurstRate or 10)
                while st.BurstAcc >= 1 do
                    st.BurstAcc = st.BurstAcc - 1
                    self:FireMG(idx, ct, st.Target)
                end
                st.Charge = 1
            else
                st.BurstAcc = 0
                st.Charge = 0
            end
        end
    end
end

function ENT:FireHeatBeam(idx, dt, ct)
    local tDef = self.Def.Turrets[idx]
    local st = self.Turrets[idx]
    local muzzle, wAng = self:TurretMuzzleWorld(idx)
    local dir = wAng:Forward()
    local endPos = muzzle + dir * tDef.Range
    local tr = util.TraceLine({
        start = muzzle,
        endpos = endPos,
        mask = MASK_SOLID,
        filter = self,
    })
    local hitPos = tr.Hit and tr.HitPos or endPos
    st.BeamEnd = hitPos
    st.MuzzleT = ct
    -- луч, ползущий по земле/стене, оставляет горящий след на 5 секунд
    if tr.Hit then
        local he = tr.Entity
        local isSurface = not (IsValid(he) and WOTW.IsCharacterEnt(he))
        if isSurface and ct >= (st.NextPatchT or 0) then
            st.NextPatchT = ct + 0.22
            local pradius = math.Clamp(tDef.DPS * 0.09, 50, 115)
            local pdps = math.Clamp(tDef.DPS * 0.28, 50, 180)
            WOTW.SpawnBurnPatch(hitPos, tr.HitNormal, pradius, pdps, self)
        end
    end
    if tr.Hit and IsValid(tr.Entity) and tr.Entity ~= self then
        local hitEnt = tr.Entity
        local amount = tDef.DPS * dt * WOTW.CVar("wotw_damage_scale", 1)
        if WOTW.IsAliveEnt(hitEnt) then
            WOTW.DamageEnt(hitEnt, self, amount, DMG_BURN, hitPos, dir, 300)
            if hitEnt:IsPlayer() or hitEnt:IsNPC() then
                hitEnt:Ignite(1.2, 0)
            end
            if ct - (st.HitFxT or 0) > 0.09 then
                st.HitFxT = ct
                local ef = EffectData()
                ef:SetOrigin(hitPos)
                ef:SetStart(muzzle)
                util.Effect("wotw_heat_hit", ef, true)
            end
        else
            if ct - (st.HitFxT or 0) > 0.12 then
                st.HitFxT = ct
                local ef = EffectData()
                ef:SetOrigin(hitPos)
                ef:SetNormal(tr.HitNormal or dir)
                util.Effect("Sparks", ef, true)
            end
        end
    end
end

function ENT:FireMG(idx, ct, target)
    local tDef = self.Def.Turrets[idx]
    local st = self.Turrets[idx]
    local muzzle, wAng = self:TurretMuzzleWorld(idx)
    local dir = wAng:Forward()
    -- разброс
    local side = wAng:Right()
    local upv = wAng:Up()
    dir = (dir + side * (math.random(-14, 14) * 0.004) + upv * (math.random(-12, 12) * 0.004)):GetNormalized()
    local endPos = muzzle + dir * tDef.Range
    local tr = util.TraceLine({
        start = muzzle,
        endpos = endPos,
        mask = MASK_SOLID,
        filter = self,
    })
    local hitPos = tr.Hit and tr.HitPos or endPos
    st.BeamEnd = hitPos
    st.MuzzleT = ct
    self:EmitSound("weapons/smg1/smg1_fire2.wav", 72, math.random(92, 108), 0.6, CHAN_STATIC)
    local ef = EffectData()
    ef:SetOrigin(hitPos)
    ef:SetNormal(tr.HitNormal or -dir)
    if tr.Hit then util.Effect("Sparks", ef, true) end
    if tr.Hit and IsValid(tr.Entity) and tr.Entity ~= self and WOTW.IsAliveEnt(tr.Entity) then
        WOTW.DamageEnt(tr.Entity, self, (tDef.BulletDamage or 12) * WOTW.CVar("wotw_damage_scale", 1),
            DMG_BULLET, hitPos, dir, 200)
    end
end

------------------------------------------------------------------------
-- Щупальца: захват, бросок (Голиаф) и обращение в раба (Белый)
------------------------------------------------------------------------
local function setNextBotSpeed(victim, speed)
    if victim and victim.IsNextBot and victim:IsNextBot() then
        local loco = victim:GetLocomotion()
        if loco then
            if loco.SetDesiredSpeed then pcall(function() loco:SetDesiredSpeed(speed) end) end
            if loco.SetSpeed then pcall(function() loco:SetSpeed(speed) end) end
        end
    end
end

function ENT:ReleaseVictim(victim, throwVel)
    if not IsValid(victim) then return end
    victim.WOTWGrabbedBy = nil
    victim:SetNW2Bool("wotw_converting", false)
    if victim:IsPlayer() then
        victim:Freeze(false)
        if throwVel then victim:SetVelocity(throwVel) end
    else
        local prev = victim.WOTWPrevMoveType or MOVETYPE_WALK
        victim:SetMoveType(prev)
        if throwVel then
            -- NextBot не должен сразу перехватывать управление и гасить бросок
            victim.WOTVNoControlUntil = CurTime() + 1.4
            setNextBotSpeed(victim, 0)
        else
            setNextBotSpeed(victim, 260)
        end
        if throwVel and victim.SetVelocity then
            victim:SetVelocity(throwVel)
        end
    end
end

function ENT:CaptureVictim(victim)
    victim.WOTWGrabbedBy = self
    if victim:IsPlayer() then
        victim:Freeze(true)
        local look = self.BodyPos - victim:GetPos()
        victim:SetEyeAngles(Angle(0, math.deg(math.atan2(look.y, look.x)), 0))
    else
        victim.WOTWPrevMoveType = victim:GetMoveType()
        if victim.SetVelocity then victim:SetVelocity(Vector(0, 0, 0)) end
        victim:SetMoveType(MOVETYPE_NONE)
        setNextBotSpeed(victim, 0)
    end
end

function ENT:FindGrabTarget()
    local tDef = self.Def.Tentacle
    if not tDef then return nil end
    local anchor = self:AnchorWorld()
    local best, bestD = nil, nil
    for _, e in ipairs(self.Enemies) do
        local ent = e.Ent
        local skipEnt = false
        if not WOTW.IsHostileToTripod(ent, self) or ent.WOTWGrabbedBy then skipEnt = true end
        if ent:IsPlayer() and ent:InVehicle() then skipEnt = true end
        if ent:IsPlayer() and tDef.Mode == "convert" and WOTW.CVarInt("wotw_convert_players", 0) < 1 then skipEnt = true end
        if ent:IsPlayer() and tDef.Mode == "throw" and WOTW.CVarInt("wotw_grab_players", 1) < 1 then skipEnt = true end
        if ent.WOTWIsSlave and tDef.Mode == "convert" then skipEnt = true end
        if not skipEnt then
            local p = WOTW.AimPoint(ent)
            local d = anchor:Distance(p)
            if d < tDef.Range and self:HasLOS(anchor, ent) then
                if not bestD or d < bestD then
                    best, bestD = ent, d
                end
            end
        end
    end
    return best
end

function ENT:CountSlaves()
    local n = 0
    for _, s in ipairs(ents.FindByClass("wotw_slave")) do
        if s.WOTVMaster == self and s:Health() > 0 then n = n + 1 end
    end
    return n
end

function ENT:GrabThink(dt, ct)
    if not self.Grab then self.Grab = { Phase = 0, Timer = 0, Victim = nil, Pos = Vector(0, 0, 0), CooldownEnd = 0, ReachDur = 0.6, HoldDur = 1, From = nil } end
    local tDef = self.Def.Tentacle
    self.Grab.Blend = self.Grab.Blend or 0
    if not tDef then return end
    local G = self.Grab

    if G.Phase == 0 then
        G.Blend = 0
        if ct < G.CooldownEnd then return end
        if WOTW.CVarInt("wotw_passive", 0) >= 1 then return end
        if tDef.Mode == "convert" and self:CountSlaves() >= WOTW.CVarInt("wotw_slave_cap", 6) then return end
        local target = self:FindGrabTarget()
        if target then
            G.Victim = target
            G.Phase = 1
            G.ReachDur = (tDef.Mode == "convert") and 0.75 or 0.55
            G.Timer = G.ReachDur
            G.Pos = WOTW.AimPoint(target)
            self:EmitSound(WOTW.PickSound(ROAR_SOUNDS), 88, math.random(85, 100), 0.8, CHAN_STATIC)
        end
        return
    end

    local victim = G.Victim
    if not IsValid(victim) or not WOTW.IsAliveEnt(victim) then
        if IsValid(victim) then self:ReleaseVictim(victim, nil) end
        G.Phase, G.Victim, G.Blend = 0, nil, 0
        G.CooldownEnd = ct + 2
        return
    end

    if G.Phase == 1 then
        -- щупальце тянется к жертве, но НЕ сквозь стены: если между
        -- клешнёй и целью стена, клешня упирается в неё и останавливается
        G.Timer = G.Timer - dt
        G.Blend = math.Clamp(1 - G.Timer / G.ReachDur, 0, 1)
        G.Pos = WOTW.AimPoint(victim)
        local anchorW = self:AnchorWorld()
        G.Blocked = false
        local wallTr = util.TraceLine({
            start = anchorW,
            endpos = G.Pos,
            mask = MASK_SOLID,
            filter = self,
        })
        if wallTr.Hit and wallTr.HitPos:Distance(G.Pos) > 70 then
            G.Pos = wallTr.HitPos
            G.Blocked = true
        end
        if G.Timer <= 0 then
            local anchor = anchorW
            local d = anchor:Distance(WOTW.AimPoint(victim))
            if not G.Blocked and d < tDef.Range * 1.35 then
                self:CaptureVictim(victim)
                G.BlockedT = 0
                G.From = victim:GetPos()
                G.Phase = 2
                G.HoldDur = (tDef.Mode == "convert") and 1.1 or 1.15
                G.Timer = G.HoldDur
                G.Blend = 1
                self:EmitSound("npc/strider/strider_pain2.wav", 80, 90, 0.7, CHAN_STATIC)
            else
                G.Phase, G.Victim, G.Blend = 0, nil, 0
                G.CooldownEnd = ct + 2.5
            end
        end
    elseif G.Phase == 2 then
        -- жертва в щупальце: переносим её, но не сквозь стены -
        -- если путь перегородила стена, жертва упирается в неё,
        -- а при длительной блокировке щупальце отпускает добычу
        G.Timer = G.Timer - dt
        local prog = 1 - math.Clamp(G.Timer / math.max(G.HoldDur, 0.01), 0, 1)
        local eased = WOTW.SmoothStep(prog)
        local destPos
        if tDef.Mode == "throw" then
            local holdLocal = Vector(275, -310, -130)
            local holdPos = self:LocalToWorld(holdLocal)
            holdPos.z = holdPos.z + math.sin(math.pi * prog) * 90
            destPos = lerpVec(G.From or victim:GetPos(), holdPos, eased)
            destPos.z = destPos.z + math.sin(ct * 9) * 8
        else
            local hatchPos = self:LocalToWorld(tDef.Hatch)
            destPos = lerpVec(G.From or victim:GetPos(), hatchPos, eased)
        end
        local curPos = victim:GetPos()
        local wallTr = util.TraceLine({
            start = curPos + Vector(0, 0, 36),
            endpos = destPos + Vector(0, 0, 36),
            mask = MASK_SOLID,
            filter = { self, victim },
        })
        local blocked = false
        if wallTr.Hit and wallTr.HitPos:Distance(destPos + Vector(0, 0, 36)) > 24 then
            destPos = wallTr.HitPos - Vector(0, 0, 36)
            blocked = true
        end
        if blocked then
            G.BlockedT = (G.BlockedT or 0) + dt
            if G.BlockedT > 0.45 then
                self:ReleaseVictim(victim, nil)
                G.Phase, G.Victim, G.Blend, G.BlockedT = 0, nil, 0, 0
                G.CooldownEnd = ct + 3
                return
            end
        else
            G.BlockedT = 0
        end
        victim:SetPos(destPos)
        G.Pos = destPos
        if G.Timer <= 0 then
            if tDef.Mode == "throw" then
                self:ThrowVictim(victim)
                G.Phase, G.Victim, G.Blend = 0, nil, 0
                G.CooldownEnd = ct + tDef.Cooldown
            else
                G.Phase = 3
                G.Timer = 3.5
                G.HoldDur = 3.5
                victim:SetNW2Bool("wotw_converting", true)
                victim:SetNW2Float("wotw_convertprog", 0)
                if victim:IsPlayer() then
                    victim:ChatPrint("[War of the Worlds] Треножник уносит вас в кабину... вас обращают в раба!")
                end
            end
        end
    elseif G.Phase == 3 and tDef.Mode == "convert" then
        -- обращение под люком кабины
        G.Timer = G.Timer - dt
        local prog = 1 - math.Clamp(G.Timer / 3.5, 0, 1)
        local hatchPos = self:LocalToWorld(tDef.Hatch)
        victim:SetPos(hatchPos)
        G.Pos = hatchPos
        G.Blend = 1
        victim:SetNW2Float("wotw_convertprog", prog)
        if math.random() < dt * 3 then
            local ef = EffectData()
            ef:SetOrigin(hatchPos + Vector(0, 0, 30))
            ef:SetNormal(Vector(0, 0, -1))
            util.Effect("Sparks", ef, true)
        end
        if G.Timer <= 0 then
            self:CompleteConversion(victim)
            G.Phase, G.Victim, G.Blend = 0, nil, 0
            G.CooldownEnd = ct + tDef.Cooldown
        end
    end
end

function ENT:ThrowVictim(victim)
    local ct = CurTime()
    local vp = victim:GetPos()
    -- ищем ближайшую стену вокруг жертвы - швырнуть именно в неё
    local bestDir, bestDist = nil, nil
    for k = 0, 7 do
        local ang = math.rad(k * 45)
        local dir = Vector(math.cos(ang), math.sin(ang), 0)
        local tr = util.TraceLine({
            start = vp + Vector(0, 0, 40),
            endpos = vp + dir * 800 + Vector(0, 0, 40),
            mask = MASK_SOLID,
            filter = { self, victim },
        })
        local d = tr.Hit and tr.HitPos:Distance(vp) or 9999
        if tr.Hit and (not bestDist or d < bestDist) then
            bestDist, bestDir = d, dir
        end
    end
    local vel
    if bestDir and bestDist and bestDist < 650 then
        vel = bestDir * 980 + Vector(0, 0, 260)
    else
        local fwd = self.BodyAng:Forward()
        fwd.z = 0
        fwd:Normalize()
        vel = fwd * 900 + Vector(0, 0, 280)
    end
    self:ReleaseVictim(victim, vel)
    victim.WOTWThrownBy = self
    self.Thrown[victim] = { Time = ct, PrevVel = vel, PrevSpeed = vel:Length(), Damaged = false }
    self:EmitSound(WOTW.PickSound(ROAR_SOUNDS), 90, 80, 0.9, CHAN_STATIC)
end

function ENT:CompleteConversion(victim)
    local ct = CurTime()
    victim:SetNW2Bool("wotw_converting", false)
    victim.WOTWGrabbedBy = nil

    local model, skin, groups, wasName = nil, 0, {}, nil
    if victim:IsPlayer() then
        model = victim:GetModel()
        skin = victim:GetSkin() or 0
        wasName = victim:Nick()
        for gid = 0, 12 do
            local ok, num = pcall(function() return victim:GetBodygroup(gid) end)
            if ok and num and num ~= 0 then
                groups[#groups + 1] = { id = gid, num = num }
            end
        end
        if #groups == 0 and victim.GetBodyGroups then
            local ok, tbl = pcall(function() return victim:GetBodyGroups() end)
            if ok and tbl then groups = tbl end
        end
        victim:ChatPrint("[War of the Worlds] Вы обращены в раба треножника!")
    elseif victim.GetModel then
        model = victim:GetModel()
        skin = victim:GetSkin() or 0
    end
    if not model or model == "" then model = "models/player/group03/male_07.mdl" end

    local slave = ents.Create("wotw_slave")
    if IsValid(slave) then
        slave.WOTVMaster = self
        slave.WOTVModelInfo = { Model = model, Skin = skin, Groups = groups, WasPlayer = wasName }
        slave:SetPos(victim:GetPos() + Vector(0, 0, 10))
        slave:SetAngles(victim:GetAngles())
        slave:Spawn()
        slave:Activate()
        local ef = EffectData()
        ef:SetOrigin(victim:GetPos() + Vector(0, 0, 40))
        util.Effect("wotw_muzzle", ef, true)
    end

    if victim:IsPlayer() then
        victim:Freeze(false)
        victim:KillSilent()
    else
        victim:Remove()
    end
    self:EmitSound(WOTW.PickSound(ROAR_SOUNDS), 92, 120, 1, CHAN_STATIC)
    print("[War of the Worlds] Треножник " .. self.WOTWType .. " обратил в раба: " .. (wasName or victim:GetClass()))
end

function ENT:ThrownThink(dt, ct)
    for victim, data in pairs(self.Thrown) do
        if not IsValid(victim) or ct - data.Time > 5 then
            if IsValid(victim) then victim.WOTWThrownBy = nil end
            self.Thrown[victim] = nil
        else
            local vel = victim:GetVelocity()
            local speed = vel:Length()
            if not data.Damaged and data.PrevSpeed > 480 and speed < data.PrevSpeed * 0.45 then
                local dmg = math.Clamp(data.PrevSpeed * 0.2, 50, 340) * WOTW.CVar("wotw_damage_scale", 1)
                WOTW.DamageEnt(victim, self, dmg, DMG_CRUSH, victim:GetPos(), vel, 0.1)
                local ef = EffectData()
                ef:SetOrigin(victim:GetPos())
                ef:SetNormal(-vel:GetNormalized())
                util.Effect("wotw_heat_hit", ef, true)
                data.Damaged = true
            end
            data.PrevVel = vel
            data.PrevSpeed = math.max(speed, data.PrevSpeed * 0.97)
        end
    end
end

------------------------------------------------------------------------
-- Особые способности
------------------------------------------------------------------------
function ENT:AbilitiesThink(dt, ct)
    self:GrabThink(dt, ct)
    self:ThrownThink(dt, ct)

    -- Ходун: топот-ударная волна на близких врагов
    local stomp = self.Def.Stomp
    if stomp and ct >= self.NextStomp and IsValid(self.MainTarget) then
        local d = (self.MainTarget:GetPos() - self.BodyPos):Length()
        if d < stomp.Range + self.Def.Radius then
            self.NextStomp = ct + stomp.Cooldown
            self.SpecialT = ct
            local center = self.BodyPos - Vector(0, 0, self.Def.BottomDrop)
            local gp = WOTW.TraceGroundAt(center.x, center.y, self.BodyPos.z, self)
            local ef = EffectData()
            ef:SetOrigin(gp)
            ef:SetScale(3)
            util.Effect("wotw_stepdust", ef, true)
            util.Effect("Explosion", ef, true)
            self:EmitSound(WOTW.PickSound(EXPLOSION_SOUNDS), 110, 70, 3, CHAN_STATIC)
            for _, ply in ipairs(player.GetAll()) do
                if IsValid(ply) then
                    local pd = (ply:GetPos() - gp):Length()
                    if pd < 1400 then
                        ply:ScreenShake(gp, math.Clamp(6 * (1 - pd / 1400), 0, 6), 5, 0.8, 1400)
                    end
                end
            end
            for _, ent in ipairs(ents.FindInSphere(gp, stomp.Radius)) do
                if ent ~= self and WOTW.IsAliveEnt(ent) and (ent:IsPlayer() or ent:IsNPC() or ent:IsVehicle()) then
                    local ed = (ent:GetPos() - gp):Length()
                    local dmg = stomp.Damage * (1 - ed / stomp.Radius) * WOTW.CVar("wotw_damage_scale", 1)
                    if dmg > 5 then
                        local dir = (ent:GetPos() - gp)
                        dir.z = math.abs(dir.z)
                        if dir:LengthSqr() > 0.01 then dir:Normalize() end
                        WOTW.DamageEnt(ent, self, dmg, DMG_BLAST, ent:GetPos(), dir, 900)
                    end
                end
            end
        end
    end

    -- Голиаф: биологическая регенерация
    if self.Def.Regen and ct - self.LastDamageT > 10 and self.HealthCur < self.Def.Health then
        self.HealthCur = math.min(self.Def.Health, self.HealthCur + self.Def.Regen * dt)
        self:SetHealth(math.ceil(self.HealthCur))
    end
end

------------------------------------------------------------------------
-- Урон и смерть
------------------------------------------------------------------------
function ENT:OnTakeDamage(dmginfo)
    if self.Dead then return end
    local ct = CurTime()
    local amount = dmginfo:GetDamage()
    if amount <= 0 then return end

    -- лобовая броня Ходуна
    if self.Def.FrontArmor then
        local atk = dmginfo:GetAttacker()
        local atkPos = IsValid(atk) and atk:GetPos() or nil
        if atkPos then
            local toAtk = atkPos - self.BodyPos
            toAtk.z = 0
            if toAtk:LengthSqr() > 1 then
                toAtk:Normalize()
                local fwd = Angle(0, self.Yaw, 0):Forward()
                fwd.z = 0
                if toAtk:Dot(fwd) > 0.25 then
                    amount = amount * (1 - self.Def.FrontArmor)
                end
            end
        end
    end

    self.HealthCur = self.HealthCur - amount
    self:SetHealth(math.max(math.ceil(self.HealthCur), 0))
    self.LastDamageT = ct

    local atk = dmginfo:GetAttacker()
    if IsValid(atk) and (atk:IsPlayer() or atk:IsNPC()) then
        self.FocusEnt = atk
        self.FocusUntil = ct + 6
    end

    if ct - self.FxLast > 0.06 then
        self.FxLast = ct
        local ef = EffectData()
        ef:SetOrigin(dmginfo:GetDamagePosition())
        ef:SetNormal(-dmginfo:GetDamageForce():GetNormalized())
        util.Effect("Sparks", ef, true)
    end

    if self.HealthCur <= 0 then
        self:Die(dmginfo)
    end
end

function ENT:Die(dmginfo)
    if self.Dead then return end
    self.Dead = true
    self.DeadTime = CurTime()
    self.RemoveAt = CurTime() + 7
    self.HealthCur = 0
    self:SetHealth(0)

    if self.Grab and IsValid(self.Grab.Victim) then
        self:ReleaseVictim(self.Grab.Victim, nil)
        self.Grab.Victim = nil
        self.Grab.Phase = 0
    end
    for i, st in ipairs(self.Turrets) do
        st.State = "idle"
        st.Charge = 0
    end

    local center = self.BodyPos - Vector(0, 0, 40)
    local ef = EffectData()
    ef:SetOrigin(center)
    ef:SetScale(2.5)
    util.Effect("Explosion", ef, true)
    self:EmitSound(WOTW.PickSound(EXPLOSION_SOUNDS), 120, 90, 4, CHAN_STATIC)
    self:EmitSound(WOTW.PickSound(ROAR_SOUNDS), 100, 60, 2, CHAN_STATIC)

    for _, ent in ipairs(ents.FindInSphere(center, 620)) do
        if ent ~= self and WOTW.IsAliveEnt(ent) then
            local d = (ent:GetPos() - center):Length()
            local dmg = 360 * (1 - d / 620)
            if dmg > 8 and (ent:IsPlayer() or ent:IsNPC() or ent:IsVehicle()) then
                local dir = ent:GetPos() - center
                if dir:LengthSqr() > 0.01 then dir:Normalize() end
                WOTW.DamageEnt(ent, self, dmg, DMG_BLAST, ent:GetPos(), dir, 1200)
            end
        end
    end
    self:SyncNW()
end

------------------------------------------------------------------------
-- Главный цикл
------------------------------------------------------------------------
function ENT:Think()
    if CLIENT then return true end
    local ct = CurTime()

    if not self.Grab then
        self.Grab = { Phase = 0, Timer = 0, Victim = nil, Pos = Vector(0, 0, 0), CooldownEnd = 0, ReachDur = 0.6, HoldDur = 1, From = nil }
    end

    if self.ExceedLimit then
        self:Remove()
        return true
    end

    if self.Dead then
        if math.random() < 0.08 then
            local ef = EffectData()
            ef:SetOrigin((self.BodyPos or self:GetPos()) + Vector(math.random(-120, 120), math.random(-120, 120), math.random(-40, 80)))
            util.Effect("wotw_stepdust", ef, true)
        end
        if ct >= (self.RemoveAt or 0) then
            self:Remove()
        end
        return true
    end

    -- Самовосстановление: если Initialize упал на полпути, достраиваем
    -- состояние здесь, чтобы треножник жил дальше, а не спамил ошибками.
    if not self.Def then
        self.WOTWType = self.WOTWType or CLASS_TYPE[self:GetClass()] or "walker"
        self.Def = WOTW.Defs and WOTW.Defs[self.WOTWType]
    end
    local def = self.Def
    if def then
        if not self.BodyPos then self.BodyPos = self:GetPos() + Vector(0, 0, 350) end
        if not self.BodyAng then self.BodyAng = Angle(0, self.Yaw or self:GetAngles().y, 0) end
        if not self.Velocity then self.Velocity = Vector(0, 0, 0) end
        if not self.Legs then self.Legs = {} end
        if #self.Legs < #def.Legs then
            local yawAng = Angle(0, self.Yaw or self:GetAngles().y, 0)
            for i, ld in ipairs(def.Legs) do
                if not self.Legs[i] then
                    local homeOff = Vector(ld.Home):Rotate(yawAng)
                    local wx, wy = self.BodyPos.x + homeOff.x, self.BodyPos.y + homeOff.y
                    local gp, gn = WOTW.TraceGroundAt(wx, wy, self.BodyPos.z, self)
                    local foot = gp + gn * (def.AnkleH or 24)
                    self.Legs[i] = {
                        Hip = ld.Hip, Home = ld.Home, Pole = ld.Pole,
                        Foot = foot, State = "stance", StepT = 0, StepDur = 0.3,
                        From = foot, To = foot, StepH = 40, Group = 1,
                    }
                end
            end
            for gi, group in ipairs(def.GaitGroups or {}) do
                for _, li in ipairs(group) do
                    if self.Legs[li] then self.Legs[li].Group = gi end
                end
            end
        end
        if not self.Turrets then self.Turrets = {} end
        for i = 1, #def.Turrets do
            if not self.Turrets[i] then
                self.Turrets[i] = { Yaw = 0, Pitch = 0, State = "idle", Timer = 0, Charge = 0, Target = nil, NextScan = 0, BurstAcc = 0 }
            end
        end
    end

    local dt = ct - (self.LastThink or ct)
    self.LastThink = ct
    if dt <= 0 or dt > 0.1 then dt = 0.033 end

    -- Подсистемы в pcall: падение одной не должно ронять остальные и SyncNW.
    -- Первая ошибка каждой подсистемы пишется в консоль и в data/wotw_diag.txt.
    local function subsystem(name, fn)
        local ok, err = pcall(fn)
        if not ok then
            self.WOTVDiagSeen = self.WOTVDiagSeen or {}
            if not self.WOTVDiagSeen[name] then
                self.WOTVDiagSeen[name] = tostring(err)
                local msg = "[WOTW-DIAG] " .. name .. " error:\n" .. tostring(err)
                print(msg)
                file.Write("wotw_diag.txt", msg)
            end
        end
    end

    if ct >= (self.NextScan or 0) then
        self.NextScan = ct + 0.3
        subsystem("ScanEnemies", function() self:ScanEnemies(ct) end)
    end

    subsystem("MoveThink", function() self:MoveThink(dt, ct) end)
    subsystem("IKThink", function() self:IKThink(dt, ct) end)
    subsystem("CombatThink", function() self:CombatThink(dt, ct) end)
    subsystem("AbilitiesThink", function() self:AbilitiesThink(dt, ct) end)
    subsystem("SyncNW", function() self:SyncNW() end)
    self:NextThink(ct + 0.033)
    return true
end

function ENT:Draw()
    -- модель-пустышка не рисуется: визуал строит клиентский риг из примитивов
    return
end

-- стрельба турелей и захват играются только сервером, но клиентский
-- ENT:Think не нужен - риг обновляется глобальным хуком в rigs_client.lua
