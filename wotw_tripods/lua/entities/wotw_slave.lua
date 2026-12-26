-- wotw_slave.lua
-- Обращённый раб белого треножника: НПС с внешностью жертвы (модель, скин,
-- бодигруппы игрока/NPC) и тепловой пушкой. Следует за хозяином и стреляет
-- лучом по врагам. Визуал пушки добавляет клиентский риг (rigs_client.lua).
include("wotw/definitions.lua")
include("wotw/ik.lua")

ENT.Base = "base_nextbot"
ENT.Type = "nextbot"
ENT.PrintName = "Раб треножника"
ENT.Category = "War of the Worlds"
ENT.Spawnable = false
ENT.AdminOnly = false
ENT.Model = "models/player/group03/male_07.mdl"

if SERVER then

    local function callIf(obj, name, ...)
        if obj and obj[name] then
            local ok = pcall(obj[name], obj, ...)
            return ok
        end
        return false
    end

    function ENT:Initialize()
        local info = self.WOTVModelInfo or {}
        local model = info.Model or self.Model
        self:SetModel(model)
        if info.Skin then self:SetSkin(info.Skin) end
        if info.Groups then
            for _, g in ipairs(info.Groups) do
                if g.id and g.num then
                    local ok = pcall(function() self:SetBodygroup(g.id, g.num) end)
                end
            end
        end
        if info.WasPlayer then
            self:SetName(info.WasPlayer)
        end

        self:PhysicsInit(SOLID_BBOX)
        self:SetCollisionBounds(Vector(-16, -16, 0), Vector(16, 16, 72))
        local phys = self:GetPhysicsObject()
        if IsValid(phys) then
            phys:SetMass(85)
            phys:Wake()
        end
        self:SetHealth(160)
        self.WOTWIsSlave = true
        self.WOTVMaster = self.WOTVMaster or NULL
        self:SetNW2Entity("wotw_master", self.WOTVMaster or NULL)
        self:SetNW2String("wotw_slave_name", info.WasPlayer or "")

        self.locomotion = self:GetLocomotion()
        if self.locomotion then
            callIf(self.locomotion, "SetStepHeight", 26)
            callIf(self.locomotion, "SetJumpHeight", 70)
            callIf(self.locomotion, "SetMaxSlope", 0.95)
            callIf(self.locomotion, "SetDesiredSpeed", 260)
            callIf(self.locomotion, "SetSpeed", 260)
            callIf(self.locomotion, "SetMaxSpeed", 260)
        end
        self.SpawnPos = self:GetPos()
        self.NextScan = 0
        self.NextShot = 0
        self.Enemy = nil
        self.WanderPos = nil
    end

    function ENT:SlaveHostile(ent)
        if not IsValid(ent) or ent == self then return false end
        local master = self.WOTVMaster
        if IsValid(master) and ent == master then return false end
        if ent.WOTWIsSlave then
            return ent.WOTVMaster ~= master
        end
        if ent.WOTWIsTripod then
            -- чужой треножник (не хозяин) - тоже цель
            return ent ~= master
        end
        if ent:IsPlayer() then return ent:Alive() end
        if ent:IsNPC() then return true end
        return false
    end

    function ENT:SlaveCombatThink()
        local ct = CurTime()
        if ct < (self.NextScan or 0) then
            -- стрельба по уже выбранной цели - на каждый вызов (каждый кадр)
        else
            self.NextScan = ct + 0.3
            self.Enemy = nil
            local center = self:GetPos() + Vector(0, 0, 50)
            local found = ents.FindInSphere(center, 1500)
            local bestD = nil
            for _, ent in ipairs(found) do
                if self:SlaveHostile(ent) then
                    local d = (ent:GetPos() - center):Length()
                    if not bestD or d < bestD then
                        local tr = util.TraceLine({
                            start = center,
                            endpos = WOTW.AimPoint(ent),
                            mask = MASK_SOLID,
                            filter = self,
                        })
                        local los = (not tr.Hit) or tr.Entity == ent or tr.HitPos:Distance(WOTW.AimPoint(ent)) < 90
                        if los then
                            bestD = d
                            self.Enemy = ent
                        end
                    end
                end
            end
        end

        local ent = self.Enemy
        if not IsValid(ent) or not self:SlaveHostile(ent) then return end
        if ct < self.NextShot then return end

        local eye = self:GetPos() + Vector(0, 0, 52)
        local aimRaw = WOTW.AimPoint(ent)
        -- луч раба тоже отстаёт от цели (жертва может уворачиваться)
        if self.AimTarget ~= ent or not self.AimSmooth then
            self.AimTarget = ent
            self.AimSmooth = aimRaw
        end
        local ct2 = CurTime()
        local aimK = math.min(1, FrameTime() * 3.0)
        if self.AimLastT then aimK = math.min(1, math.max(ct2 - self.AimLastT, 0.001) * 3.0) end
        self.AimLastT = ct2
        self.AimSmooth = self.AimSmooth + (aimRaw - self.AimSmooth) * aimK
        local aim = self.AimSmooth
        local dir = aim - eye
        local dist = dir:Length()
        if dist > 1650 or dist < 1 then return end
        dir:Normalize()
        -- повернуться к цели
        self:SetAngles(Angle(0, math.deg(math.atan2(dir.y, dir.x)), 0))

        local fwd = Angle(0, math.deg(math.atan2(dir.y, dir.x)), 0):Forward()
        local muzzle = eye + fwd * 42 + Vector(0, 0, 6)
        local spreadDir = (dir + Vector(math.Rand(-0.015, 0.015), math.Rand(-0.015, 0.015), math.Rand(-0.01, 0.01)))
        spreadDir:Normalize()
        local tr = util.TraceLine({
            start = muzzle,
            endpos = muzzle + spreadDir * 1700,
            mask = MASK_SOLID,
            filter = self,
        })
        local hitPos = tr.Hit and tr.HitPos or (muzzle + spreadDir * 1700)
        self:SetNW2Vector("wotw_slave_beamend", hitPos)
        self:SetNW2Float("wotw_slave_muzzle", ct)
        self.NextShot = ct + 0.11
        self:EmitSound("weapons/airboat/airboat_gun_energy1.wav", 70, math.random(100, 115), 0.5, CHAN_STATIC)
        if tr.Hit then
            local he = tr.Entity
            local isSurface = not (IsValid(he) and WOTW.IsCharacterEnt(he))
            if isSurface and ct >= (self.NextPatchT or 0) then
                self.NextPatchT = ct + 0.3
                WOTW.SpawnBurnPatch(hitPos, tr.HitNormal, 65, 75, self)
            end
        end
        if tr.Hit and IsValid(tr.Entity) and tr.Entity ~= self and WOTW.IsAliveEnt(tr.Entity) then
            WOTW.DamageEnt(tr.Entity, self, 30 * WOTW.CVar("wotw_damage_scale", 1),
                DMG_BURN, hitPos, spreadDir, 150)
            if tr.Entity:IsPlayer() or tr.Entity:IsNPC() then
                tr.Entity:Ignite(0.8, 0)
            end
            local ef = EffectData()
            ef:SetOrigin(hitPos)
            ef:SetStart(muzzle)
            util.Effect("wotw_heat_hit", ef, true)
        end
    end

    function ENT:SlaveDestination()
        local master = self.WOTVMaster
        if IsValid(master) and master.HealthCur ~= 0 then
            local mp = master:GetPos()
            local d = (mp - self:GetPos()):Length()
            if d > 280 then
                local a = math.rad((self:EntIndex() * 47) % 360)
                return mp + Vector(math.cos(a) * 150, math.sin(a) * 150, 0)
            end
            return nil
        end
        -- хозяина нет: преследуем врага поблизости или бродим
        if IsValid(self.Enemy) and self:SlaveHostile(self.Enemy) then
            if (self.Enemy:GetPos() - self:GetPos()):Length() > 420 then
                return self.Enemy:GetPos()
            end
            return nil
        end
        if not self.WanderPos or (self.WanderPos - self:GetPos()):Length() < 160 then
            local a = math.random() * 360
            local r = math.random(300, 900)
            self.WanderPos = self.SpawnPos + Vector(math.cos(math.rad(a)) * r, math.sin(math.rad(a)) * r, 0)
        end
        return self.WanderPos
    end

    function ENT:RunBehaviour()
        local path = Path("Follow")
        path:SetMinGoalDist(120)
        while true do
            -- после броска щупальцем какое-то время не перехватываем управление
            if self.WOTVNoControlUntil and CurTime() < self.WOTVNoControlUntil then
                local loco = self.locomotion or self:GetLocomotion()
                if loco and loco.SetDesiredSpeed then
                    pcall(function() loco:SetDesiredSpeed(0) end)
                end
                coroutine.yield()
            else
                if self.WOTVNoControlUntil then
                    self.WOTVNoControlUntil = nil
                    local loco = self.locomotion or self:GetLocomotion()
                    if loco and loco.SetDesiredSpeed then
                        pcall(function() loco:SetDesiredSpeed(260) end)
                    end
                end
                local dest = self:SlaveDestination()
                if dest then
                    local usedPath = false
                    local okCompute = false
                    local okCall = pcall(function()
                        okCompute = path:Compute(self, dest)
                    end)
                    if okCall and okCompute and path:IsValid() then
                        usedPath = true
                        local guard = 0
                        while path:IsValid() and guard < 600 do
                            guard = guard + 1
                            self:SlaveCombatThink()
                            path:Update()
                            coroutine.yield()
                        end
                    end
                    if not usedPath then
                        -- на картах без navmesh идём напрямую через locomotion
                        local untilT = CurTime() + 1.2
                        while CurTime() < untilT do
                            self:SlaveCombatThink()
                            local loco = self.locomotion or self:GetLocomotion()
                            if loco and loco.Approach then
                                loco:Approach(dest, 300)
                            end
                            coroutine.yield()
                            dest = self:SlaveDestination() or dest
                        end
                    end
                else
                    self:SlaveCombatThink()
                    coroutine.yield()
                end
            end
        end
    end

    function ENT:OnRemove()
        -- клиентскую пушку уберёт клиентский OnRemove в rigs_client через хук,
        -- здесь ничего не требуется
    end
end

if CLIENT then
    -- пушку рисует глобальный клиентский хук в rigs_client.lua (WOTW.UpdateSlaveGuns)
end
