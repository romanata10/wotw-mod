-- wotw/rigs_client.lua (CLIENT)
-- Процедурный визуальный риг треножников: корпус и детали строятся из
-- примитивов (сферы, кубы, цилиндры, конусы - стоковые модели GMod),
-- ноги - двухсуставный IK каждый кадр, щупальца - кривые Безье,
-- лучи - растянутые светящиеся цилиндры от дула до точки серверного трейса.
if WOTW and WOTW.RigLoaded then return end
WOTW = WOTW or {}
WOTW.RigLoaded = true
include("wotw/definitions.lua")
include("wotw/ik.lua")

------------------------------------------------------------------------
-- Материалы
------------------------------------------------------------------------
local function vmat(name, col, tex, extra)
    -- Плоский цвет через UnlitGeneric: не нужна ни текстура, ни вершинные цвета,
    -- поэтому материал рендерится цветом в любой сборке (нет чёрных силуэтов
    -- и ERROR-клеток). Аргументы tex/extra намеренно не используются: внешние
    -- текстуры (phoenix_storms) могут отсутствовать.
    CreateMaterial(name, "UnlitGeneric", { ["$color"] = col })
    return name
end

local function umat(name, col, extra)
    local params = { ["$color"] = col }
    if extra then
        for k, v in pairs(extra) do params[k] = v end
    end
    CreateMaterial(name, "UnlitGeneric", params)
    return name
end

WOTW.Mats = {
    walker_dark    = vmat("wotw_walker_dark", "42 42 48", "phoenix_storms/metal2", { ["$specular"] = "0.3" }),
    walker_black   = vmat("wotw_walker_black", "20 20 24", "phoenix_storms/metal2"),
    walker_rust    = vmat("wotw_walker_rust", "105 78 60", "phoenix_storms/metal2"),
    goliath_white  = vmat("wotw_goliath_white", "238 234 226", "phoenix_storms/metal2"),
    goliath_red    = vmat("wotw_goliath_red", "188 28 38", "phoenix_storms/metal2"),
    goliath_dark   = vmat("wotw_goliath_dark", "34 30 34", "phoenix_storms/metal2"),
    mouth_black    = vmat("wotw_mouth_black", "14 10 12", nil),
    mouth_red      = vmat("wotw_mouth_red", "120 12 18", nil),
    tentacle       = vmat("wotw_tentacle", "198 182 176", "phoenix_storms/metal2"),
    tentacle_dark  = vmat("wotw_tentacle_dark", "120 112 110", "phoenix_storms/metal2"),
    white_silver   = vmat("wotw_white_silver", "182 188 194", "phoenix_storms/metal2", { ["$specular"] = "0.45" }),
    white_dark     = vmat("wotw_white_dark", "92 98 104", "phoenix_storms/metal2"),
    white_panel    = vmat("wotw_white_panel", "148 153 160", "phoenix_storms/metal2"),
    red_gloss      = vmat("wotw_red_gloss", "178 20 26", "phoenix_storms/metal2",
                          { ["$specular"] = "0.6", ["$phong"] = "1", ["$phongexponent"] = "16" }),
    red_dark       = vmat("wotw_red_dark", "118 12 17", "phoenix_storms/metal2"),
    gold           = vmat("wotw_gold", "215 160 55", "phoenix_storms/metal2", { ["$specular"] = "0.5" }),
    dark_joint     = vmat("wotw_dark_joint", "42 42 48", "phoenix_storms/metal2"),
    eye_lens       = vmat("wotw_eye_lens", "10 12 16", nil, { ["$specular"] = "0.8", ["$phong"] = "1", ["$phongexponent"] = "28" }),
    glow_green     = umat("wotw_glow_green", "45 255 145"),
    glow_green_dim = umat("wotw_glow_green_dim", "14 130 68"),
    glow_red       = umat("wotw_glow_red", "255 48 32"),
    glow_orange    = umat("wotw_glow_orange", "255 155 45"),
    glow_white     = umat("wotw_glow_white", "255 250 238"),
    beam_core      = umat("wotw_beam_core", "255 255 248", { ["$additive"] = "1" }),
    beam_green     = umat("wotw_beam_green", "55 255 140", { ["$additive"] = "1", ["$translucent"] = "1" }),
    beam_red       = umat("wotw_beam_red", "255 72 40", { ["$additive"] = "1", ["$translucent"] = "1" }),
    beam_orange    = umat("wotw_beam_orange", "255 150 50", { ["$additive"] = "1", ["$translucent"] = "1" }),
    halo_green     = umat("wotw_halo_green", "40 220 120", { ["$additive"] = "1", ["$translucent"] = "1" }),
    halo_orange    = umat("wotw_halo_orange", "255 140 45", { ["$additive"] = "1", ["$translucent"] = "1" }),
}

------------------------------------------------------------------------
-- Модели-примитивы (с запасными вариантами)
------------------------------------------------------------------------
local probeMissingSize = false -- false = ещё не пробовали, nil = проба не удалась
local function probeBoundsSize(m)
    local ok, ent = pcall(function() return ClientsideModel(m) end)
    if not ok or not IsValid(ent) then return nil end
    local okB, mins, maxs = pcall(function() return ent:GetModelBounds() end)
    pcall(function() ent:Remove() end)
    if okB and mins and maxs then return maxs - mins end
    return nil
end

local function probeModel(m)
    local s = probeBoundsSize(m)
    if not s then return "unknown" end
    if s.x <= 0 or s.y <= 0 or s.z <= 0 then return "missing" end
    if probeMissingSize == false then
        probeMissingSize = probeBoundsSize("models/__wotw_missing_probe__.mdl")
    end
    if not probeMissingSize then return "unknown" end
    local mb = probeMissingSize
    if math.abs(s.x - mb.x) < 0.01 and math.abs(s.y - mb.y) < 0.01 and math.abs(s.z - mb.z) < 0.01 then
        return "missing"
    end
    return "ok"
end

local function pickModel(candidates)
    local fallback = nil
    for _, m in ipairs(candidates) do
        local st = probeModel(m)
        if st == "ok" then return m end
        if st == "unknown" and not fallback then
            local okF, exists = pcall(function() return file.Exists(m, "GAME") end)
            if okF and exists then fallback = m end
        end
    end
    return fallback or candidates[#candidates]
end

WOTW.Models = {
    Sphere = pickModel({
        "models/wotw/prim_sphere.mdl",
        "models/hunter/misc/sphere1x1x1.mdl",
        "models/hunter/misc/sphere025x025x025.mdl",
        "models/props_junk/watermelon01.mdl",
        "models/props_junk/popcan001a.mdl",
    }),
    Box = pickModel({
        "models/wotw/prim_box.mdl",
        "models/props_c17/concrete_block001a.mdl",
        "models/hunter/blocks/cube1x1x1.mdl",
        "models/hunter/blocks/cube025x025x025.mdl",
        "models/props_junk/popcan001a.mdl",
        "models/props_junk/watermelon01.mdl",
    }),
    Cylinder = pickModel({
        "models/wotw/prim_cyl.mdl",
        "models/props_c17/canister001a.mdl",
        "models/props_junk/metal_paintcan001a.mdl",
        "models/hunter/misc/cylinder025x025x025.mdl",
        "models/props_junk/popcan001a.mdl",
        "models/props_junk/watermelon01.mdl",
    }),
    Cone = pickModel({
        "models/wotw/prim_cone.mdl",
        "models/props_junk/traffic_cone001a.mdl",
        "models/hunter/misc/cone025x05x05.mdl",
        "models/hunter/misc/cone025x025x025.mdl",
        "models/props_junk/watermelon01.mdl",
    }),
}
print("[WOTW] примитивы: сфера=" .. WOTW.Models.Sphere .. " куб=" .. WOTW.Models.Box
    .. " цилиндр=" .. WOTW.Models.Cylinder .. " конус=" .. WOTW.Models.Cone)

-- Та же диагностика в чат при входе: видно без консоли
do
    local primDiagSent = false
    hook.Add("Think", "WOTW_PrimDiag", function()
        if primDiagSent then return end
        primDiagSent = true
        pcall(function()
            local lp = LocalPlayer()
            if lp and IsValid(lp) and chat and chat.AddText then
                local col = Color(255, 180, 60)
                chat.AddText(col, "[WOTW] сфера=" .. WOTW.Models.Sphere)
                chat.AddText(col, "[WOTW] куб=" .. WOTW.Models.Box .. " цилиндр=" .. WOTW.Models.Cylinder .. " конус=" .. WOTW.Models.Cone)
            end
        end)
        hook.Remove("Think", "WOTW_PrimDiag")
    end)
end

local boundsCache = {}
function WOTW.ModelSize(model)
    if boundsCache[model] then return boundsCache[model] end
    local size = nil
    if util.GetModelInfo then
        local ok, info = pcall(util.GetModelInfo, model)
        if ok and info and info.size and info.size.x > 0 and info.size.y > 0 and info.size.z > 0 then
            size = info.size
        end
    end
    if not size and util.GetModelBounds then
        local ok, mins, maxs = pcall(util.GetModelBounds, model)
        if ok and mins and maxs then
            local s = maxs - mins
            if s.x > 0 and s.y > 0 and s.z > 0 then size = s end
        end
    end
    if not size then size = Vector(48, 48, 48) end
    boundsCache[model] = size
    return size
end

------------------------------------------------------------------------
-- Создание деталей
------------------------------------------------------------------------
local function registerPart(self, part)
    if not IsValid(part) then return nil end
    part:DrawShadow(false)
    self.WOTVAll = self.WOTVAll or {}
    table.insert(self.WOTVAll, part)
    return part
end

--- Трансформ детали. Entity:SetScale в GMod нет, а доступность матричного
--- трансформа зависит от сборки движка: пробуем кости (как голограммы Wiremod),
--- иначе матрицу мира, иначе деталь остаётся родного размера модели.
local partScaleModes = {}

local function partScaleMode(part)
    local okM, model = pcall(function() return part:GetModel() end)
    if not okM or not model then model = "__unknown__" end
    local mode = partScaleModes[model]
    if mode then return mode end
    mode = "none"
    if part.ManipulateBoneScale then
        local ok, n = pcall(function() return part:GetBoneCount() end)
        if ok and n and n > 0 then mode = "bone" end
    end
    if mode == "none" and part.GetWorldTransformMatrix then
        local ok, m = pcall(function() return part:GetWorldTransformMatrix() end)
        if ok and m and m.SetScale then mode = "matrix" end
    end
    if mode == "none" and part.SetModelScale then mode = "modelscale" end
    print("[WOTW] scale-mode " .. tostring(model) .. " = " .. mode)
    partScaleModes[model] = mode
    return mode
end

local function applyModelScale(part, sx, sy, sz)
    local okM, mdl = pcall(function() return part:GetModel() end)
    local ms = (okM and mdl) and WOTW.ModelSize(mdl) or Vector(48, 48, 48)
    local vol = math.max(ms.x * ms.y * ms.z, 1)
    local s = math.pow(math.max((sx * sy * sz) / vol, 0.0001), 1 / 3)
    pcall(function() part:SetModelScale(s, 0) end)
end

local function partTransform(part, pos, ang, sx, sy, sz)
    if not IsValid(part) then return end
    local mode = partScaleMode(part)
    if mode == "matrix" then
        local m = part:GetWorldTransformMatrix()
        if m then
            if pos then m:SetPos(pos) end
            if ang then m:SetAngles(ang) end
            if sx then m:SetScale(Vector(sx, sy, sz)) end
            return
        end
        mode = "none"
    end
    if pos then part:SetPos(pos) end
    if ang then part:SetAngles(ang) end
    if sx and mode == "bone" then
        local v = Vector(sx, sy, sz)
        local n = part:GetBoneCount() or 0
        if n > 0 then
            for b = 0, n - 1 do part:ManipulateBoneScale(b, v) end
        elseif part.SetModelScale then
            applyModelScale(part, sx, sy, sz)
        end
    end
    if sx and mode == "modelscale" then
        applyModelScale(part, sx, sy, sz)
    end
end

local function partScaleM(part, sx, sy, sz)
    partTransform(part, nil, nil, sx, sy, sz)
end

--- Композиция углов: сначала b, потом a (Angle * Angle в GMod не работает).
--- Поворачиваем базис b углом a и восстанавливаем углы из базиса.
local function angCompose(a, b)
    local f = WOTW.RotV(b:Forward(), a)
    local u = WOTW.RotV(b:Up(), a)
    local pitch = math.deg(math.asin(math.Clamp(f.z, -1, 1)))
    local yaw = math.deg(math.atan2(f.y, f.x))
    local r = f:Cross(u)
    local baseAng = Angle(pitch, yaw, 0)
    local roll = math.deg(math.atan2(r:Dot(baseAng:Up()), r:Dot(baseAng:Right())))
    return Angle(pitch, yaw, roll)
end


--- Деталь корпуса/башни: pos/ang локальные, size - желаемый мировой размер.
--- group: "body" или "turret1"/"turret2" (номер - индекс башни в определениях)
function WOTW.RigPart(self, model, mat, pos, ang, size, group, shadow)
    if type(group) ~= "string" then
        if group then shadow = true end
        group = "body"
    end
    local part = ClientsideModel(model)
    if not IsValid(part) then return nil end
    registerPart(self, part)
    part:SetMaterial(mat)
    if shadow then part:DrawShadow(true) end
    local bounds = WOTW.ModelSize(model)
    local sz = size or Vector(20, 20, 20)
    partScaleM(part, sz.x / bounds.x, sz.y / bounds.y, sz.z / bounds.z)
    local entry = {
        Part = part, Pos = Vector(pos), Ang = ang or Angle(0, 0, 0),
        Size = sz, Bounds = bounds, Group = group or "body", Model = model,
        ScaleMul = 1,
    }
    self.WOTVParts = self.WOTVParts or {}
    table.insert(self.WOTVParts, entry)
    return entry
end

--- Динамический сегмент конечности. kind="sphereX" - вытянутая сфера вдоль X,
--- kind="cylZ" - цилиндр вдоль Z. Оба режима покрывают все примитивы.
function WOTW.MakeSeg(self, model, mat, kind, thick)
    local part = ClientsideModel(model)
    if not IsValid(part) then return nil end
    registerPart(self, part)
    part:SetMaterial(mat)
    local entry = {
        Part = part, Bounds = WOTW.ModelSize(model),
        Kind = kind or "sphereX", Thick = thick or 20,
    }
    return entry
end

function WOTW.SetSeg(entry, a, b, thick)
    if not entry or not IsValid(entry.Part) then return end
    local dir = b - a
    local len = dir:Length()
    if len < 0.5 then len = 0.5 end
    local mid = (a + b) * 0.5
    local t = thick or entry.Thick or 20
    if entry.Kind == "cylZ" then
        partTransform(entry.Part, mid, WOTW.AngleAlignZ(dir), t / entry.Bounds.x, t / entry.Bounds.y, len / entry.Bounds.z)
    else
        partTransform(entry.Part, mid, dir:Angle(), len / entry.Bounds.x, t / entry.Bounds.y, t / entry.Bounds.z)
    end
end

--- Свободная деталь, позицию/масштаб которой выставляет код каждый кадр
function WOTW.MakeFreePart(self, model, mat, size, shadow)
    local part = ClientsideModel(model)
    if not IsValid(part) then return nil end
    registerPart(self, part)
    part:SetMaterial(mat)
    if shadow then part:DrawShadow(true) end
    local bounds = WOTW.ModelSize(model)
    local sz = size or Vector(20, 20, 20)
    partScaleM(part, sz.x / bounds.x, sz.y / bounds.y, sz.z / bounds.z)
    return { Part = part, Bounds = bounds, Size = Vector(sz), Model = model }
end

function WOTW.SetFreePart(entry, pos, ang, sizeMul)
    if not entry or not IsValid(entry.Part) then return end
    if sizeMul then
        local s = entry.Size
        partTransform(entry.Part, pos, ang, s.x * sizeMul / entry.Bounds.x, s.y * sizeMul / entry.Bounds.y, s.z * sizeMul / entry.Bounds.z)
    else
        partTransform(entry.Part, pos, ang, nil, nil, nil)
    end
end

--- Конус между точками a->b (остриё в b), диаметр основания baseD
function WOTW.SetConeSeg(entry, a, b, baseD)
    if not entry or not IsValid(entry.Part) then return end
    local dir = b - a
    local len = math.max(dir:Length(), 0.5)
    partTransform(entry.Part, (a + b) * 0.5, WOTW.AngleAlignZ(dir), baseD / entry.Bounds.x, baseD / entry.Bounds.y, len / entry.Bounds.z)
end

------------------------------------------------------------------------
-- Материалы ног по типу
------------------------------------------------------------------------
local function legMats(tp)
    local M = WOTW.Mats
    if tp == "walker" then
        return { Upper = M.walker_dark, Lower = M.walker_black, Joint = M.walker_rust, Collar = M.walker_rust, Foot = M.walker_black }
    elseif tp == "goliath" then
        return { Upper = M.goliath_white, Lower = M.goliath_white, Joint = M.goliath_red, Collar = M.goliath_red, Foot = M.goliath_red }
    elseif tp == "white" then
        return { Upper = M.white_silver, Lower = M.white_silver, Joint = M.white_dark, Collar = M.dark_joint, Foot = M.white_dark }
    else
        return { Upper = M.red_gloss, Lower = M.red_gloss, Joint = M.red_dark, Collar = M.dark_joint, Foot = M.dark_joint }
    end
end

local TRIPOD_CLASSES = { "wotw_walker", "wotw_goliath", "wotw_white", "wotw_red" }
local function typeOf(ent)
    if ent.WOTWType and WOTW.Defs[ent.WOTWType] then return ent.WOTWType end
    local cls = ent:GetClass()
    if cls == "wotw_walker" then return "walker" end
    if cls == "wotw_goliath" then return "goliath" end
    if cls == "wotw_white" then return "white" end
    return "red"
end

------------------------------------------------------------------------
-- Сборка рига
------------------------------------------------------------------------
function WOTW.InitRig(ent)
    if ent.WOTVRigBuilt then return end
    local tp = typeOf(ent)
    ent.WOTWType = tp
    local def = WOTW.Defs[tp]
    if not def then return end
    local M = WOTW.Mats
    local MD = WOTW.Models
    ent.WOTVParts = {}
    ent.WOTVAll = {}

    -- ноги (сегменты, суставы, стопы)
    local lm = legMats(tp)
    local segModel = (def.SegKind == "cylinder") and MD.Cylinder or MD.Sphere
    local segKind = (def.SegKind == "cylinder") and "cylZ" or "sphereX"
    ent.WOTVLegs = {}
    for i, ld in ipairs(def.Legs) do
        local leg = {
            Def = ld,
            Upper = WOTW.MakeSeg(ent, segModel, lm.Upper, segKind, def.UpperR * 2),
            Lower = WOTW.MakeSeg(ent, segModel, lm.Lower, segKind, def.LowerR * 2),
            Knee = WOTW.MakeFreePart(ent, MD.Sphere, lm.Joint, Vector(def.UpperR * 2.5, def.UpperR * 2.5, def.UpperR * 2.5)),
            Ankle = WOTW.MakeFreePart(ent, MD.Sphere, lm.Joint, Vector(def.LowerR * 2.4, def.LowerR * 2.4, def.LowerR * 2.4)),
            CollarUp = nil, CollarLo = nil, Plate = nil, KneeSpike = nil, Piston = nil,
            Toes = {}, Disc = nil, Pad = nil,
            Foot = nil,
        }
        if def.SegKind == "cylinder" then
            leg.CollarUp = WOTW.MakeSeg(ent, MD.Cylinder, lm.Collar, "cylZ", def.UpperR * 2 + 7)
            leg.CollarLo = WOTW.MakeSeg(ent, MD.Cylinder, lm.Collar, "cylZ", def.LowerR * 2 + 7)
        end
        if tp == "walker" or tp == "goliath" then
            leg.Plate = WOTW.MakeSeg(ent, MD.Box, (tp == "walker") and M.walker_rust or M.goliath_red, "sphereX", def.LowerR * 2.6)
            leg.KneeSpike = WOTW.MakeFreePart(ent, MD.Cone, lm.Collar, Vector(30, 30, 95))
        end
        if def.SegKind == "cylinder" then
            leg.Piston = WOTW.MakeSeg(ent, MD.Cylinder, M.dark_joint, "cylZ", 9)
        end
        if tp == "walker" then
            for k = 1, 2 do
                leg.Toes[k] = WOTW.MakeFreePart(ent, MD.Cone, lm.Foot, Vector(26, 26, 120))
            end
        elseif tp == "goliath" then
            for k = 1, 3 do
                leg.Toes[k] = WOTW.MakeFreePart(ent, MD.Cone, lm.Foot, Vector(30, 30, 150))
            end
        else
            leg.Disc = WOTW.MakeFreePart(ent, MD.Cylinder, lm.Foot, Vector(132, 132, 24))
            leg.Pad = WOTW.MakeFreePart(ent, MD.Cylinder, M.dark_joint, Vector(110, 110, 14))
        end
        -- начальная позиция стопы из сети
        local nw = ent:GetNW2Vector("wotw_foot" .. i, Vector(0, 0, 0))
        if nw:LengthSqr() > 1 then
            leg.Foot = nw
        else
            leg.Foot = ent:GetPos() + Vector(ld.Home.x, ld.Home.y, ld.Home.z)
        end
        ent.WOTVLegs[i] = leg
    end

    -- лучи турелей (ядро + внешняя оболочка + свечения)
    ent.WOTVBeams = {}
    for i, tDef in ipairs(def.Turrets) do
        local outerMat = M.beam_red
        if tp == "walker" then outerMat = M.beam_green
        elseif tDef.Kind == "mg" then outerMat = M.beam_orange end
        local core = WOTW.MakeSeg(ent, MD.Cylinder, M.beam_core, "cylZ", 7)
        local outer = WOTW.MakeSeg(ent, MD.Cylinder, outerMat, "cylZ", 16)
        local mGlow = WOTW.MakeFreePart(ent, MD.Sphere, M.glow_orange, Vector(46, 46, 46))
        local hGlow = WOTW.MakeFreePart(ent, MD.Sphere, M.glow_orange, Vector(60, 60, 60))
        if core then core.Part:SetNoDraw(true) end
        if outer then outer.Part:SetNoDraw(true) end
        if mGlow then mGlow.Part:SetNoDraw(true) end
        if hGlow then hGlow.Part:SetNoDraw(true) end
        ent.WOTVBeams[i] = { Core = core, Outer = outer, Muzzle = mGlow, Hit = hGlow, TDef = tDef }
    end

    ent.WOTVGlowPulses = {}
    ent.WOTVTentacles = {}

    -- корпус, башни, декоративные щупальца - в builders_client.lua
    if WOTW.BuildBodyRig then
        WOTW.BuildBodyRig(ent, tp, def)
    end

    ent.WOTVRigBuilt = true
end

function WOTW.CleanupRig(ent)
    if ent.WOTVAll then
        for _, p in ipairs(ent.WOTVAll) do
            if IsValid(p) then pcall(function() p:Remove() end) end
        end
    end
    ent.WOTVAll = nil
    ent.WOTVParts = nil
    ent.WOTVLegs = nil
    ent.WOTVRigBuilt = nil
end

hook.Add("EntityRemoved", "WOTW_RigCleanup", function(ent)
    if ent.WOTVAll then WOTW.CleanupRig(ent) end
end)

------------------------------------------------------------------------
-- Обновление рига каждый кадр
------------------------------------------------------------------------
local function updateLegs(ent, visPos, visAng, def, ct, ftime)
    local entPos = ent:GetPos()
    for i, leg in enumerateLegs(ent) do
        local ld = leg.Def
        local hip = visPos + WOTW.RotV(ld.Hip, visAng)
        local target = ent:GetNW2Vector("wotw_foot" .. i, leg.Foot)
        if target:LengthSqr() < 1 then target = leg.Foot end
        if not leg.FootInit then
            leg.Foot = target
            leg.FootInit = true
        else
            local rate = 1 - math.exp(-ftime * 16)
            local dist = leg.Foot:Distance(target)
            if dist > 260 then
                leg.Foot = target
            else
                leg.Foot = leg.Foot + (target - leg.Foot) * rate
            end
        end
        local foot = leg.Foot
        local pole = WOTW.RotV(ld.Pole, visAng)
        local knee = WOTW.SolveKnee(hip, foot, pole, def.UpperLen, def.LowerLen)

        WOTW.SetSeg(leg.Upper, hip, knee)
        WOTW.SetSeg(leg.Lower, knee, foot)
        local poleN = Vector(pole):GetNormalized()
        if leg.KneeSpike then
            WOTW.SetConeSeg(leg.KneeSpike, knee + poleN * 8, knee + poleN * 94, 30)
        end
        if leg.Piston then
            local off = poleN * (def.UpperR + 11)
            local pa = hip + off + (knee - hip) * 0.18
            local pb = hip + off + (knee - hip) * 0.84
            WOTW.SetSeg(leg.Piston, pa, pb)
        end
        WOTW.SetFreePart(leg.Knee, knee, nil, 1)
        WOTW.SetFreePart(leg.Ankle, foot, nil, 1)
        if leg.Knee and IsValid(leg.Knee.Part) then
            local ks, kb = leg.Knee.Size, leg.Knee.Bounds
            partTransform(leg.Knee.Part, nil, visAng, ks.x / kb.x, ks.y / kb.y, ks.z / kb.z)
        end

        if leg.CollarUp then
            local a = hip + (knee - hip) * 0.16
            local b = hip + (knee - hip) * 0.3
            WOTW.SetSeg(leg.CollarUp, a, b)
        end
        if leg.CollarLo then
            local a = knee + (foot - knee) * 0.1
            local b = knee + (foot - knee) * 0.22
            WOTW.SetSeg(leg.CollarLo, a, b)
        end
        if leg.Plate then
            -- бронированная пластина на голени со стороны pole
            local dirSF = foot - knee
            if dirSF:LengthSqr() > 1 then
                dirSF:Normalize()
                local perp = pole - dirSF * pole:Dot(dirSF)
                if perp:LengthSqr() > 0.001 then
                    perp:Normalize()
                    local a = knee + dirSF * (def.LowerLen * 0.2) + perp * (def.LowerR + 3)
                    local b = knee + dirSF * (def.LowerLen * 0.62) + perp * (def.LowerR + 3)
                    WOTW.SetSeg(leg.Plate, a, b)
                end
            end
        end

        -- стопы
        local fwd = visAng:Forward()
        fwd.z = 0
        if fwd:LengthSqr() > 0.001 then fwd:Normalize() end
        local sideSign = (ld.Home.y >= 0) and 1 or -1
        local tp = ent.WOTWType
        if tp == "walker" then
            -- две когтистые «лапы» веером
            for k, toe in ipairs(leg.Toes) do
                local spread = ((k == 1) and 0.5 or -0.5) * sideSign
                local dir = (fwd + Vector(-fwd.y, fwd.x, 0) * spread)
                dir:Normalize()
                local a = foot + dir * 6
                local b = foot + dir * 105 - Vector(0, 0, def.AnkleH * 0.82)
                WOTW.SetConeSeg(toe, a, b, 30)
            end
        elseif tp == "goliath" then
            -- три красных клинка, как на концепте
            local spreads = { 0.55, 0, -0.55 }
            for k, toe in ipairs(leg.Toes) do
                local dir = (fwd + Vector(-fwd.y, fwd.x, 0) * spreads[k] * sideSign)
                dir:Normalize()
                local a = foot + dir * 4
                local b = foot + dir * 150 - Vector(0, 0, def.AnkleH * 0.85)
                WOTW.SetConeSeg(toe, a, b, 34)
            end
        else
            -- дисковые стопы серебристого и красного
            local ground = foot - Vector(0, 0, def.AnkleH)
            if leg.Disc then
                WOTW.SetFreePart(leg.Disc, ground + Vector(0, 0, 11), Angle(0, 0, 0), 1)
            end
            if leg.Pad then
                WOTW.SetFreePart(leg.Pad, ground + Vector(0, 0, 4), Angle(0, 0, 0), 1)
            end
        end

        ent.WOTVDebugLegs = ent.WOTVDebugLegs or {}
        ent.WOTVDebugLegs[i] = { hip, knee, foot }
    end
end

-- маленький хелпер, чтобы не тащить ipairs с ключом: возвращает legs по порядку
function enumerateLegs(ent)
    local list = {}
    for i = 1, #ent.WOTVLegs do list[i] = ent.WOTVLegs[i] end
    return ipairs(list)
end

local function updateBeams(ent, visPos, visAng, def, ct)
    for i, beam in ipairs(ent.WOTVBeams or {}) do
        local tDef = beam.TDef
        local turretAng = ent:GetNW2Angle("wotw_turret" .. i, Angle(0, 0, 0))
        local origin = visPos + WOTW.RotV(tDef.Offset, visAng)
        local wAng = angCompose(visAng, turretAng)
        local muzzle = origin + WOTW.RotV(tDef.Muzzle, wAng)
        local firing = ent:GetNW2Bool("wotw_firing" .. i, false)
        local muzzleT = ent:GetNW2Float("wotw_muzzle" .. i, -100)
        local isMG = (tDef.Kind == "mg")
        local mgFlash = isMG and (ct - muzzleT < 0.07)
        local showBeam = firing or mgFlash
        local charge = ent:GetNW2Float("wotw_charge" .. i, 0)

        local function vis(entry, on)
            if entry and IsValid(entry.Part) then entry.Part:SetNoDraw(not on) end
        end

        if showBeam and not isMG then
            local beamEnd = ent:GetNW2Vector("wotw_beamend" .. i, Vector(0, 0, 0))
            if beamEnd:LengthSqr() > 1 then
                local coreT = math.Clamp(5 + (tDef.DPS or 300) * 0.012, 5, 13)
                local flick = 1 + math.sin(ct * 90 + i * 7) * 0.16
                vis(beam.Core, true)
                vis(beam.Outer, true)
                vis(beam.Muzzle, true)
                vis(beam.Hit, true)
                WOTW.SetSeg(beam.Core, muzzle, beamEnd, coreT * flick)
                WOTW.SetSeg(beam.Outer, muzzle, beamEnd, coreT * 2.7 * flick)
                WOTW.SetFreePart(beam.Muzzle, muzzle, nil, 1.5)
                WOTW.SetFreePart(beam.Hit, beamEnd, nil, 1.3 + math.sin(ct * 70) * 0.2)
            else
                vis(beam.Core, false); vis(beam.Outer, false); vis(beam.Muzzle, false); vis(beam.Hit, false)
            end
        elseif showBeam and isMG then
            vis(beam.Muzzle, true)
            vis(beam.Outer, false); vis(beam.Hit, false)
            WOTW.SetFreePart(beam.Muzzle, muzzle, nil, 1.4)
            local beamEnd = ent:GetNW2Vector("wotw_beamend" .. i, Vector(0, 0, 0))
            if beamEnd:LengthSqr() > 1 then
                vis(beam.Core, true)
                WOTW.SetSeg(beam.Core, muzzle, beamEnd, 3)
            else
                vis(beam.Core, false)
            end
        elseif charge > 0.02 then
            -- нарастающее свечение дула при зарядке луча
            vis(beam.Muzzle, true)
            vis(beam.Core, false); vis(beam.Outer, false); vis(beam.Hit, false)
            WOTW.SetFreePart(beam.Muzzle, muzzle, nil, 0.4 + charge * 1.1)
        else
            vis(beam.Core, false); vis(beam.Outer, false); vis(beam.Muzzle, false); vis(beam.Hit, false)
        end
        beam.MuzzleWorld = muzzle
    end
end

local function updateTentacles(ent, visPos, visAng, ct)
    for _, tent in ipairs(ent.WOTVTentacles or {}) do
        local anchorW = visPos + WOTW.RotV(tent.Anchor, visAng)
        if tent.Kind == "decor" then
            local sway = Vector(math.sin(ct * 1.4 + tent.Phase) * 14, math.cos(ct * 1.1 + tent.Phase * 2) * 14,
                math.sin(ct * 0.9 + tent.Phase) * 12)
            local pts = { anchorW }
            for _, lp in ipairs(tent.Points) do
                pts[#pts + 1] = anchorW + WOTW.RotV(lp, visAng) + sway
            end
            for si, seg in ipairs(tent.Segs) do
                if pts[si] and pts[si + 1] then
                    WOTW.SetSeg(seg, pts[si], pts[si + 1])
                end
            end
            if tent.Tip and pts[#pts - 1] and pts[#pts] then
                WOTW.SetConeSeg(tent.Tip, pts[#pts - 1], pts[#pts] + (pts[#pts] - pts[#pts - 1]):GetNormalized() * 26, 13)
            end
        elseif tent.Kind == "func" then
            local phase = ent:GetNW2Int("wotw_grabphase", 0)
            local blend = ent:GetNW2Float("wotw_grabblend", 0)
            local grabPos = ent:GetNW2Vector("wotw_grabpos", Vector(0, 0, 0))
            local endPos
            if phase == 0 or grabPos:LengthSqr() < 1 then
                local hang = Vector(tent.Hang or Vector(40, -30, -230))
                endPos = anchorW + WOTW.RotV(hang, visAng)
                endPos = endPos + Vector(math.sin(ct * 1.3 + 2) * 12, math.cos(ct * 1.7) * 12, math.sin(ct * 2.1) * 8)
            else
                endPos = grabPos
            end
            -- визуально клешня тоже не проходит сквозь стены
            if phase > 0 then
                local wallTr = util.TraceLine({
                    start = anchorW,
                    endpos = endPos,
                    mask = MASK_SOLID,
                    filter = ent,
                })
                if wallTr.Hit and wallTr.HitPos:Distance(endPos) > 25 then
                    endPos = wallTr.HitPos
                end
            end
            local sagAmt = 200 * (1 - blend * 0.55)
            local mid = (anchorW + endPos) * 0.5 - Vector(0, 0, sagAmt)
            local nSeg = #tent.Segs
            local prev = anchorW
            local ptList = {}
            for si = 1, nSeg do
                local t = si / nSeg
                local a = anchorW * ((1 - t) * (1 - t)) + mid * (2 * (1 - t) * t) + endPos * (t * t)
                ptList[#ptList + 1] = a
                WOTW.SetSeg(tent.Segs[si], prev, a)
                prev = a
            end
            -- клешня на конце
            local endDir = endPos - (ptList[#ptList] or anchorW)
            if endDir:LengthSqr() < 0.01 then endDir = Vector(1, 0, 0) end
            endDir:Normalize()
            local perp1 = endDir:Cross(Vector(0, 0, 1))
            if perp1:LengthSqr() < 0.001 then perp1 = endDir:Cross(Vector(1, 0, 0)) end
            perp1:Normalize()
            local perp2 = endDir:Cross(perp1)
            perp2:Normalize()
            if tent.Palm then
                WOTW.SetFreePart(tent.Palm, endPos, nil, 1)
            end
            local openAmt = 34
            if phase == 1 then openAmt = 44
            elseif phase >= 2 then openAmt = 10 end
            for fi, finger in ipairs(tent.Claw) do
                local ang = (fi - 1) / 3 * math.pi * 2 + ct * 0.6
                local radial = perp1 * math.cos(ang) + perp2 * math.sin(ang)
                local base = endPos + radial * 10
                local tip = endPos + endDir * 62 + radial * openAmt
                if phase >= 2 then
                    tip = tip - endDir * 26
                end
                WOTW.SetConeSeg(finger, base, tip, 17)
            end
        end
    end
end

function WOTW.UpdateRig(ent)
    if not ent.WOTVRigBuilt then return end
    local ct = CurTime()
    local ftime = FrameTime()
    local tp = ent.WOTWType
    local def = WOTW.Defs[tp]
    if not def then return end

    local entPos = ent:GetPos()
    local entAng = ent:GetAngles()
    local visPos, visAng = entPos, entAng

    -- смерть: корпус оседает и заваливается
    local dead = ent:GetNW2Bool("wotw_dead", false)
    local deadT = 0
    if dead then
        local dt0 = ct - ent:GetNW2Float("wotw_deadtime", ct)
        deadT = math.Clamp(dt0 / 1.8, 0, 1)
        local eased = WOTW.SmoothStep(deadT)
        visPos = entPos + Vector(0, 0, -130 * eased)
        visAng = Angle(entAng.p, entAng.y, entAng.r + 26 * eased)
    end
    -- топот Ходуна: корпус приседает
    local specialT = ent:GetNW2Float("wotw_special", -100)
    local stDt = ct - specialT
    if specialT > 0 and stDt >= 0 and stDt < 0.45 then
        visPos = visPos + Vector(0, 0, -26 * math.sin(math.pi * stDt / 0.45))
    end

    -- статические детали корпуса и башен
    for _, entry in ipairs(ent.WOTVParts or {}) do
        if IsValid(entry.Part) then
            local wPos, wAng
            if entry.Group == "body" then
                local rv0 = entry.Pos and WOTW.RotV(entry.Pos, visAng)
                if rv0 then wPos = visPos + rv0 end
                wAng = angCompose(visAng, entry.Ang)
            else
                local idx = tonumber(string.sub(entry.Group, 7)) or 1
                local tDef = def.Turrets[idx]
                if tDef then
                    local tAng = ent:GetNW2Angle("wotw_turret" .. idx, Angle(0, 0, 0))
                    local ro = WOTW.RotV(tDef.Offset, visAng)
                    local rv1 = entry.Pos and WOTW.RotV(entry.Pos, tAng)
                    local rv = rv1 and WOTW.RotV(rv1, visAng)
                    if ro and rv then wPos = visPos + ro + rv end
                    wAng = angCompose(visAng, angCompose(tAng, entry.Ang))
                end
            end
            if wPos then
                local samePos = entry.LastPos and entry.LastPos:Distance(wPos) < 0.05
                local la = entry.LastAng
                local sameAng = la and math.abs(la.p - wAng.p) < 0.05 and math.abs(la.y - wAng.y) < 0.05 and math.abs(la.r - wAng.r) < 0.05
                if not samePos or not sameAng or entry.ScaleMul ~= entry.LastScaleMul then
                    entry.LastPos = Vector(wPos)
                    entry.LastAng = wAng
                    entry.LastScaleMul = entry.ScaleMul
                    local s2, b2, m2 = entry.Size, entry.Bounds, entry.ScaleMul
                    partTransform(entry.Part, wPos, wAng, s2.x * m2 / b2.x, s2.y * m2 / b2.y, s2.z * m2 / b2.z)
                end
            end
        end
    end

    -- пульсирующие свечения (глаз Ходуна, лампочки башен)
    for _, pulse in ipairs(ent.WOTVGlowPulses or {}) do
        local e = pulse.Entry
        if e and IsValid(e.Part) then
            local mul = 1
            local idx = pulse.Turret or 0
            if idx > 0 then
                local firing = ent:GetNW2Bool("wotw_firing" .. idx, false)
                local charge = ent:GetNW2Float("wotw_charge" .. idx, 0)
                if firing then
                    mul = 1.45 + math.sin(ct * 42 + idx) * 0.15
                elseif charge > 0 then
                    mul = 0.75 + charge * 0.8
                else
                    mul = 0.9 + math.sin(ct * 3 + idx * 2) * 0.08
                end
            elseif ent:GetNW2Int("wotw_grabphase", 0) == 3 then
                -- люк кабины горит, пока идёт обращение в раба
                local victim = ent:GetNW2Entity("wotw_grabent", NULL)
                local prog = 0
                if IsValid(victim) then prog = victim:GetNW2Float("wotw_convertprog", 0) end
                mul = 1.3 + prog * 1.4 + math.sin(ct * 18) * 0.25
            else
                mul = 1 + math.sin(ct * 2.4) * 0.07
            end
            if math.abs(mul - (e.ScaleMul or 1)) > 0.01 then
                e.ScaleMul = mul
                local s, b = e.Size, e.Bounds
                partScaleM(e.Part, s.x * mul / b.x, s.y * mul / b.y, s.z * mul / b.z)
            end
        end
    end

    updateLegs(ent, visPos, visAng, def, ct, ftime)
    updateBeams(ent, visPos, visAng, def, ct)
    updateTentacles(ent, visPos, visAng, ct)

    -- дым и огонь у подбитого треножника
    if dead and math.random() < 0.35 then
        local localP = Vector(def.Radius * math.random(-60, 60) * 0.01, def.Radius * math.random(-60, 60) * 0.01, math.random(-30, 90))
        local wp = visPos + WOTW.RotV(localP, visAng)
        local em = ParticleEmitter(wp)
        if em then
            local p = em:Add("particle/smokesprites_0001", wp)
            if p then
                p:SetVelocity(Vector(math.random(-30, 30), math.random(-30, 30), math.random(120, 220)))
                p:SetDieTime(math.Rand(1.2, 2.4))
                p:SetStartSize(math.random(24, 44))
                p:SetEndSize(math.random(80, 130))
                p:SetColor(38, 36, 36)
                p:SetGravity(Vector(0, 0, 90))
            end
            local f = em:Add("effects/fire_cloud1", wp)
            if f then
                f:SetVelocity(Vector(0, 0, 150))
                f:SetDieTime(math.Rand(0.4, 0.9))
                f:SetStartSize(math.random(20, 36))
                f:SetEndSize(6)
                f:SetColor(255, math.random(90, 150), 30)
                f:SetGravity(Vector(0, 0, 260))
            end
            em:Finish()
        end
    elseif not dead then
        local hp = ent:GetNW2Int("wotw_health", def.Health)
        if hp < def.Health * 0.35 and math.random() < 0.12 then
            local wp = visPos + WOTW.RotV(Vector(def.Radius * 0.3, 0, 60), visAng)
            local em = ParticleEmitter(wp)
            if em then
                local p = em:Add("particle/smokesprites_0001", wp)
                if p then
                    p:SetVelocity(Vector(0, 0, 140))
                    p:SetDieTime(math.Rand(0.8, 1.6))
                    p:SetStartSize(20)
                    p:SetEndSize(65)
                    p:SetColor(55, 55, 55)
                    p:SetGravity(Vector(0, 0, 70))
                end
                em:Finish()
            end
        end
    end
end

------------------------------------------------------------------------
-- Пушки рабов и лучи ручного теплового орудия
------------------------------------------------------------------------
local slaveGuns = {}

local function ensureSlaveGun(ent)
    local key = ent:EntIndex()
    local gun = slaveGuns[key]
    if gun and IsValid(gun.Holder) and gun.Holder == ent then return gun end
    local M = WOTW.Mats
    local MD = WOTW.Models
    local holder = {}
    local function mk(model, mat, size)
        local part = ClientsideModel(model)
        if not IsValid(part) then return nil end
        part:SetMaterial(mat)
        part:DrawShadow(false)
        holder[#holder + 1] = part
        local bounds = WOTW.ModelSize(model)
        partScaleM(part, size.x / bounds.x, size.y / bounds.y, size.z / bounds.z)
        return { Part = part, Bounds = bounds, Size = Vector(size), Model = model }
    end
    gun = {
        Holder = ent,
        Parts = holder,
        Body = mk(MD.Box, M.goliath_dark, Vector(52, 20, 26)),
        Barrel = mk(MD.Cylinder, M.dark_joint, Vector(13, 13, 52)),
        TipGlow = mk(MD.Sphere, M.glow_orange, Vector(20, 20, 20)),
        Beam = mk(MD.Cylinder, M.beam_orange, Vector(8, 8, 10)),
        BeamCore = mk(MD.Cylinder, M.beam_core, Vector(4, 4, 10)),
        HitGlow = mk(MD.Sphere, M.glow_orange, Vector(34, 34, 34)),
    }
    if gun.Beam and IsValid(gun.Beam.Part) then gun.Beam.Part:SetNoDraw(true) end
    if gun.BeamCore and IsValid(gun.BeamCore.Part) then gun.BeamCore.Part:SetNoDraw(true) end
    if gun.HitGlow and IsValid(gun.HitGlow.Part) then gun.HitGlow.Part:SetNoDraw(true) end
    slaveGuns[key] = gun
    return gun
end

local function setSegFree(entry, a, b, thick)
    if not entry or not IsValid(entry.Part) then return end
    local dir = b - a
    local len = math.max(dir:Length(), 0.5)
    partTransform(entry.Part, (a + b) * 0.5, WOTW.AngleAlignZ(dir), thick / entry.Bounds.x, thick / entry.Bounds.y, len / entry.Bounds.z)
end

function WOTW.UpdateSlaveGuns(list)
    -- уборка пушек удалённых рабов
    for key, gun in pairs(slaveGuns) do
        if not IsValid(gun.Holder) then
            for _, p in ipairs(gun.Parts) do
                if IsValid(p) then p:Remove() end
            end
            slaveGuns[key] = nil
        end
    end

    for _, ent in ipairs(list or ents.FindByClass("wotw_slave")) do
        if IsValid(ent) then
            local gun = ensureSlaveGun(ent)
            local handPos, handAng = nil, nil
            local bone = ent:LookupBone("ValveBiped.Bip01_R_Hand")
            if bone then
                local ok, p, a = pcall(function() return ent:GetBonePosition(bone) end)
                if ok and p and a and p:LengthSqr() > 1 then handPos, handAng = p, a end
            end
            if not handPos then
                handPos = ent:GetPos() + Vector(0, 0, 45)
                handAng = ent:GetAngles()
            end
            local fwd, right, upv = handAng:Forward(), handAng:Right(), handAng:Up()
            local bodyPos = handPos + fwd * 16 + upv * 2
            WOTW.SetFreePart(gun.Body, bodyPos, fwd:Angle(), 1)
            local barrelCenter = handPos + fwd * 48 + upv * 4
            if gun.Barrel then
                local bs, bb = gun.Barrel.Size, gun.Barrel.Bounds
                partTransform(gun.Barrel.Part, barrelCenter, WOTW.AngleAlignZ(fwd), bs.x / bb.x, bs.y / bb.y, bs.z / bb.z)
            end
            local tipPos = handPos + fwd * 76 + upv * 4
            WOTW.SetFreePart(gun.TipGlow, tipPos, nil, 1)
            gun.MuzzlePos = tipPos

            local ct = CurTime()
            local fired = ct - ent:GetNW2Float("wotw_slave_muzzle", -100) < 0.14
            local beamEnd = ent:GetNW2Vector("wotw_slave_beamend", Vector(0, 0, 0))
            if fired and beamEnd:LengthSqr() > 1 then
                if gun.Beam and IsValid(gun.Beam.Part) then gun.Beam.Part:SetNoDraw(false) end
                if gun.BeamCore and IsValid(gun.BeamCore.Part) then gun.BeamCore.Part:SetNoDraw(false) end
                if gun.HitGlow and IsValid(gun.HitGlow.Part) then gun.HitGlow.Part:SetNoDraw(false) end
                setSegFree(gun.Beam, tipPos, beamEnd, 9)
                setSegFree(gun.BeamCore, tipPos, beamEnd, 4)
                WOTW.SetFreePart(gun.HitGlow, beamEnd, nil, 1.2)
            else
                if gun.Beam and IsValid(gun.Beam.Part) then gun.Beam.Part:SetNoDraw(true) end
                if gun.BeamCore and IsValid(gun.BeamCore.Part) then gun.BeamCore.Part:SetNoDraw(true) end
                if gun.HitGlow and IsValid(gun.HitGlow.Part) then gun.HitGlow.Part:SetNoDraw(true) end
            end
        end
    end
end

-- луч ручного теплового орудия игрока
local playerBeams = {}
local function updatePlayerBeam(ply)
    local key = ply:EntIndex()
    local b = playerBeams[key]
    if not b then
        local M = WOTW.Mats
        local MD = WOTW.Models
        local holderEnt = ply -- заглушка, части храним свою таблицу
        local core = ClientsideModel(MD.Cylinder)
        local glow = ClientsideModel(MD.Sphere)
        if not IsValid(core) or not IsValid(glow) then return end
        core:SetMaterial(M.beam_orange)
        core:DrawShadow(false)
        glow:SetMaterial(M.glow_orange)
        glow:DrawShadow(false)
        partScaleM(glow, 2, 2, 2)
        b = {
            Holder = ply, Parts = { core, glow },
            Core = { Part = core, Bounds = WOTW.ModelSize(MD.Cylinder), Size = Vector(10, 10, 10) },
            Glow = { Part = glow, Bounds = WOTW.ModelSize(MD.Sphere), Size = Vector(42, 42, 42) },
        }
        core:SetNoDraw(true)
        glow:SetNoDraw(true)
        playerBeams[key] = b
    end
    local ct = CurTime()
    local beamT = ply:GetNW2Float("wotw_player_beam", -100)
    local beamEnd = ply:GetNW2Vector("wotw_player_beamend", Vector(0, 0, 0))
    if ct - beamT < 0.14 and beamEnd:LengthSqr() > 1 and IsValid(ply:GetActiveWeapon()) then
        local wep = ply:GetActiveWeapon()
        if wep:GetClass() == "weapon_wotw_heatray" then
            local muzzle = ply:EyePos() + ply:GetAimVector() * 46 + Vector(0, 0, -8)
            setSegFree(b.Core, muzzle, beamEnd, 8)
            WOTW.SetFreePart(b.Glow, beamEnd, nil, 1.2)
            b.Core.Part:SetNoDraw(false)
            b.Glow.Part:SetNoDraw(false)
            return
        end
    end
    b.Core.Part:SetNoDraw(true)
    b.Glow.Part:SetNoDraw(true)
end

------------------------------------------------------------------------
-- Главный клиентский хук
------------------------------------------------------------------------
local rigCacheTripods = {}
local rigCacheSlaves = {}
local rigCacheT = 0

hook.Add("Think", "WOTW_RigsThink", function()
    local ct = CurTime()
    -- кэш списка сущностей: полный скан классов только 2 раза в секунду
    if ct >= rigCacheT then
        rigCacheT = ct + 0.5
        for _, old in ipairs(rigCacheTripods) do
            if old.WOTVAll and not IsValid(old) then WOTW.CleanupRig(old) end
        end
        rigCacheTripods = {}
        for _, cls in ipairs(TRIPOD_CLASSES) do
            for _, ent in ipairs(ents.FindByClass(cls)) do
                table.insert(rigCacheTripods, ent)
            end
        end
        rigCacheSlaves = ents.FindByClass("wotw_slave")
    end
    local lp = LocalPlayer()
    local lpPos = (lp and IsValid(lp)) and lp:GetPos() or Vector(0, 0, 0)
    for _, ent in ipairs(rigCacheTripods) do
        if IsValid(ent) then
            if not ent.WOTVRigBuilt then WOTW.InitRig(ent) end
            if ent.WOTVRigBuilt then
                -- LOD: далёкие треножники обновляем реже, чтобы не лагало
                local dist2 = lpPos:Distance(ent:GetPos()) ^ 2
                local farSkip = dist2 > 3000 * 3000 and ct < (ent.WOTVNextFarT or 0)
                if not farSkip then
                    WOTW.UpdateRig(ent)
                    ent.WOTVNextFarT = ct + (dist2 > 3000 * 3000 and 0.12 or 0)
                end
            end
        end
    end
    WOTW.UpdateSlaveGuns(rigCacheSlaves)
    for key, b in pairs(playerBeams) do
        if not IsValid(b.Holder) then
            for _, p in ipairs(b.Parts) do if IsValid(p) then p:Remove() end end
            playerBeams[key] = nil
        end
    end
    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) and ply ~= LocalPlayer() then
            updatePlayerBeam(ply)
        end
    end
end)

-- отладочные линии IK
hook.Add("PostDrawOpaqueRenderables", "WOTW_DebugIK", function()
    if WOTW.CVar("wotw_debug_ik", 0) < 1 then return end
    for _, cls in ipairs(TRIPOD_CLASSES) do
        for _, ent in ipairs(ents.FindByClass(cls)) do
            if IsValid(ent) and ent.WOTVDebugLegs then
                for _, pts in pairs(ent.WOTVDebugLegs) do
                    render.SetColor(Color(255, 40, 40))
                    render.DrawLine(pts[1], pts[2], Color(255, 40, 40))
                    render.SetColor(Color(40, 255, 80))
                    render.DrawLine(pts[2], pts[3], Color(40, 255, 80))
                end
            end
        end
    end
end)

------------------------------------------------------------------------
-- HUD: обращение в раба, перегрев ручного луча, инфо о треножнике
------------------------------------------------------------------------
local TRIPOD_NAMES = {
    wotw_walker = "Ходун (Walker)",
    wotw_goliath = "Голиаф (Goliath)",
    wotw_white = "Белый треножник",
    wotw_red = "Красный треножник",
    wotw_slave = "Раб треножника",
}

hook.Add("HUDPaint", "WOTW_HUD", function()
    local lp = LocalPlayer()
    if not IsValid(lp) then return end

    -- обращение в раба: затемнение и прогресс
    if lp:GetNW2Bool("wotw_converting", false) then
        local prog = lp:GetNW2Float("wotw_convertprog", 0)
        local pulse = 165 + math.sin(CurTime() * 4) * 35
        surface.SetDrawColor(0, 0, 0, pulse + prog * 60)
        surface.DrawRect(0, 0, ScrW(), ScrH())
        draw.SimpleText("ВАС УНОСЯТ В КАБИНУ ТРЕНОЖНИКА", "DermaLarge", ScrW() * 0.5, ScrH() * 0.38,
            Color(255, 70, 50), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("Идёт обращение в раба... вы получите тепловой луч", "DermaDefaultBold",
            ScrW() * 0.5, ScrH() * 0.46, Color(255, 220, 200), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        local bw = 420
        surface.SetDrawColor(60, 60, 60, 230)
        surface.DrawRect(ScrW() * 0.5 - bw * 0.5, ScrH() * 0.52, bw, 14)
        surface.SetDrawColor(255, 80, 40, 255)
        surface.DrawRect(ScrW() * 0.5 - bw * 0.5, ScrH() * 0.52, bw * prog, 14)
    end

    -- шкала перегрева
    local wep = lp:GetActiveWeapon()
    if IsValid(wep) and wep:GetClass() == "weapon_wotw_heatray" then
        local heat = wep:GetNWFloat("wotw_heat", 0) or 0
        local bw = 260
        local x, y = ScrW() * 0.5 - bw * 0.5, ScrH() * 0.82
        surface.SetDrawColor(0, 0, 0, 160)
        surface.DrawRect(x - 4, y - 18, bw + 8, 30)
        surface.SetDrawColor(70, 70, 70, 255)
        surface.DrawRect(x, y + 4, bw, 10)
        surface.SetDrawColor(255, 140, 40, 255)
        surface.DrawRect(x, y + 4, bw * math.Clamp(heat / 100, 0, 1), 10)
        draw.SimpleText("ПЕРЕГРЕВ", "DermaDefaultBold", ScrW() * 0.5, y - 4, Color(255, 200, 150),
            TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    -- информация о треножнике под прицелом
    local tr = util.TraceLine({
        start = lp:EyePos(),
        endpos = lp:EyePos() + lp:GetAimVector() * 2600,
        mask = MASK_SOLID,
        filter = lp,
    })
    local ent = tr.Entity
    if IsValid(ent) and TRIPOD_NAMES[ent:GetClass()] then
        local name = TRIPOD_NAMES[ent:GetClass()]
        local hp, maxhp = nil, nil
        if ent:GetClass() == "wotw_slave" then
            hp = ent:Health()
            maxhp = 160
            local sName = ent:GetNW2String("wotw_slave_name", "")
            if sName ~= "" then name = name .. " (" .. sName .. ")" end
        else
            hp = ent:GetNW2Int("wotw_health", 0)
            maxhp = ent:GetNW2Int("wotw_maxhealth", 1)
        end
        if hp and maxhp and maxhp > 0 then
            local bw = 320
            local x, y = ScrW() * 0.5 - bw * 0.5, ScrH() * 0.68
            surface.SetDrawColor(0, 0, 0, 150)
            surface.DrawRect(x - 6, y - 16, bw + 12, 44)
            draw.SimpleText(name, "DermaDefaultBold", ScrW() * 0.5, y - 4, Color(255, 230, 210),
                TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            surface.SetDrawColor(70, 70, 70, 255)
            surface.DrawRect(x, y + 8, bw, 12)
            surface.SetDrawColor(200, 40,  everywhere or 40, 255)
            surface.SetDrawColor(200, 40, 40, 255)
            surface.DrawRect(x, y + 8, bw * math.Clamp(hp / maxhp, 0, 1), 12)
        end
    end
end)

include("wotw/builders_client.lua")
