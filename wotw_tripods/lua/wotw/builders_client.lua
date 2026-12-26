-- wotw/builders_client.lua (CLIENT)
-- Визуальные корпуса всех четырёх треножников по фотографиям:
-- 1) Ходун 2005 - тёмный краб с короной шипов и зелёным глазом.
-- 2) Голиаф - белый био-корпус с красной отделкой, головой-маской,
--    грудной пушкой и множеством щупалец.
-- 3) Белый - серебристое "яйцо" с зелёной полосой огней, башней и клешнёй.
-- 4) Красный - глянцевый красный корпус с золотой полосой, носовой
--    пушкой и верхней башней.
-- v9: размеры деталей заданы в мировых юнитах под исправленный ModelSize,
-- материалы больше не зависят от внешних текстур (не будет ERROR-клеток).
if WOTW and WOTW.BuildersLoaded then return end
WOTW = WOTW or {}
WOTW.BuildersLoaded = true

local function AZ(x, y, z)
    return WOTW.AngleAlignZ(Vector(x, y, z))
end

local function A(p, y, r)
    return Angle(p or 0, y or 0, r or 0)
end

local function addPulse(ent, entry, turretIdx)
    if entry then
        ent.WOTVGlowPulses = ent.WOTVGlowPulses or {}
        table.insert(ent.WOTVGlowPulses, { Entry = entry, Turret = turretIdx or 0 })
    end
    return entry
end

local function addDecorTentacle(ent, anchor, points, mat, thick, phase)
    local segs = {}
    local n = #points + 1
    for i = 1, n - 1 do
        local t = i / n
        local th = thick * (1 - t * 0.55)
        segs[i] = WOTW.MakeSeg(ent, WOTW.Models.Sphere, mat, "sphereX", th)
    end
    local tip = WOTW.MakeFreePart(ent, WOTW.Models.Cone, mat, Vector(15, 15, 40))
    table.insert(ent.WOTVTentacles, {
        Kind = "decor", Anchor = Vector(anchor), Points = points,
        Segs = segs, Tip = tip, Phase = phase or math.random() * 10,
    })
end

local function addFuncTentacle(ent, anchor, hang, mat, thick, clawMat, palmSize)
    local segs = {}
    for i = 1, 5 do
        segs[i] = WOTW.MakeSeg(ent, WOTW.Models.Sphere, mat, "sphereX", thick * (1 - (i - 1) * 0.11))
    end
    local palm = WOTW.MakeFreePart(ent, WOTW.Models.Sphere, clawMat, Vector(palmSize, palmSize, palmSize))
    local claw = {}
    for i = 1, 3 do
        claw[i] = WOTW.MakeFreePart(ent, WOTW.Models.Cone, clawMat, Vector(20, 20, 70))
    end
    table.insert(ent.WOTVTentacles, {
        Kind = "func", Anchor = Vector(anchor), Hang = Vector(hang),
        Segs = segs, Palm = palm, Claw = claw,
    })
end

------------------------------------------------------------------------
-- 1) ХОДУН (фильм 2005): плоский тёмный краб, корона шипов, один глаз
------------------------------------------------------------------------
local function buildWalker(ent, def)
    local M, MD = WOTW.Mats, WOTW.Models
    local function P(model, mat, pos, ang, size, groupOrShadow, shadowArg)
        local group, shadow = "body", false
        if type(groupOrShadow) == "string" then
            group = groupOrShadow
            shadow = shadowArg or false
        elseif groupOrShadow then
            shadow = true
        end
        return WOTW.RigPart(ent, model, mat, pos, ang, size, group, shadow)
    end

    -- главный плоский корпус-капсула (как у ходячего треножника 2005)
    P(MD.Sphere, M.walker_dark, Vector(0, 0, 10), nil, Vector(375, 330, 105), true)
    -- выпуклый верх корпуса
    P(MD.Sphere, M.walker_black, Vector(-8, 0, 52), nil, Vector(250, 215, 82), true)
    -- стреловидная морда спереди
    P(MD.Cone, M.walker_black, Vector(212, 0, -2), AZ(1, 0, -0.12), Vector(128, 315, 195))
    -- хвост сзади
    P(MD.Cone, M.walker_black, Vector(-222, 0, -2), AZ(-1, 0, 0.08), Vector(108, 255, 165))

    -- корона из шипов вдоль спины
    local spikeX = { 128, 48, -35, -112, -175 }
    local spikeH = { 104, 138, 152, 126, 92 }
    for i = 1, #spikeX do
        P(MD.Cone, M.walker_dark, Vector(spikeX[i], 0, 96 + spikeH[i] * 0.3), AZ(-0.3, 0, 1),
            Vector(44, 44, spikeH[i]))
    end
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cone, M.walker_dark, Vector(62, s * 122, 88), AZ(-0.22, s * 0.72, 0.85), Vector(40, 40, 112))
        P(MD.Cone, M.walker_dark, Vector(-98, s * 118, 82), AZ(-0.32, s * 0.65, 0.8), Vector(36, 36, 98))
        P(MD.Cone, M.walker_dark, Vector(-165, s * 82, 66), AZ(-0.5, s * 0.4, 0.75), Vector(30, 30, 78))
    end

    -- рваные пластины по ободу корпуса
    for k = 1, 12 do
        local ang = math.rad(k * 30)
        local x, y = math.cos(ang) * 178, math.sin(ang) * 158
        P(MD.Box, (k % 2 == 0) and M.walker_rust or M.walker_dark, Vector(x, y, -26),
            A(0, math.deg(ang) + 90, 22), Vector(100, 82, 20))
    end

    -- брюхо, центральный подвес и трубы-имитаторы внутренностей
    P(MD.Sphere, M.walker_black, Vector(0, 0, -52), nil, Vector(290, 255, 92))
    P(MD.Sphere, M.walker_rust, Vector(16, 0, -96), nil, Vector(155, 165, 78))
    P(MD.Box, M.walker_dark, Vector(92, 0, -104), A(-9, 0, 0), Vector(115, 95, 66))
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cylinder, M.walker_rust, Vector(56, s * 48, -120), AZ(0.35, s * 0.2, -1), Vector(22, 22, 118))
        P(MD.Cylinder, M.walker_dark, Vector(-52, s * 66, -112), AZ(-0.3, s * 0.15, -1), Vector(18, 18, 104))
    end

    -- единственный зелёный глаз спереди (turret1: поворачивается за лучом)
    local E = "turret1"
    P(MD.Sphere, M.walker_black, Vector(-6, 0, -12), nil, Vector(100, 128, 100), E)
    P(MD.Cylinder, M.walker_dark, Vector(36, 0, -12), AZ(1, 0, 0), Vector(112, 112, 42), E)
    local eye = P(MD.Sphere, M.glow_green, Vector(56, 0, -12), nil, Vector(50, 50, 50), E)
    addPulse(ent, eye, 1)
    local halo = P(MD.Sphere, M.halo_green, Vector(56, 0, -12), nil, Vector(88, 88, 88), E)
    addPulse(ent, halo, 1)
    P(MD.Sphere, M.eye_lens, Vector(82, 0, -12), nil, Vector(17, 17, 17), E)
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cone, M.walker_dark, Vector(28, s * 58, 34), AZ(0.5, s * 0.5, 0.7), Vector(20, 20, 72), E)
    end
    P(MD.Box, M.walker_dark, Vector(40, 0, -52), A(14, 0, 0), Vector(70, 110, 26), E)

    -- вентиляционные решётки сверху сзади
    for i = -1, 1 do
        P(MD.Box, M.walker_dark, Vector(-128, i * 36, 108), A(5, 0, 0), Vector(84, 22, 16))
    end
    -- боковые воздухозаборники
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Box, M.walker_rust, Vector(-38, s * 168, 18), A(0, s * -14, 0), Vector(145, 40, 68))
        P(MD.Sphere, M.walker_black, Vector(-38, s * 186, 18), nil, Vector(120, 14, 46))
    end
    -- антенны сзади со светящимися кончиками
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cylinder, M.walker_dark, Vector(-168, s * 52, 92), AZ(-0.4, s * 0.25, 1), Vector(7, 7, 128))
        local tip = P(MD.Sphere, M.glow_green, Vector(-196, s * 70, 150), nil, Vector(13, 13, 13))
        addPulse(ent, tip, 0)
    end
    -- заклёпки по верхней пластине
    for k = 1, 8 do
        local ang = math.rad(k * 45 + 20)
        P(MD.Sphere, M.walker_rust, Vector(math.cos(ang) * 128, math.sin(ang) * 112, 86), nil, Vector(13, 13, 13))
    end
    -- крепления ног: шаровые шарниры и броневые щитки
    for _, ld in ipairs(def.Legs) do
        local s = (ld.Hip.y > 0) and 1 or -1
        P(MD.Sphere, M.walker_dark, Vector(ld.Hip.x, ld.Hip.y, ld.Hip.z + 14), nil, Vector(88, 88, 66))
        P(MD.Box, M.walker_rust, Vector(ld.Hip.x - 6, ld.Hip.y + s * 22, ld.Hip.z + 34), A(0, 0, s * 16), Vector(118, 44, 104))
    end
end

------------------------------------------------------------------------
-- 2) ГОЛИАФ: белый био-корпус, красная отделка, голова-маска, щупальца
------------------------------------------------------------------------
local function buildGoliath(ent, def)
    local M, MD = WOTW.Mats, WOTW.Models
    local function P(model, mat, pos, ang, size, groupOrShadow, shadowArg)
        local group, shadow = "body", false
        if type(groupOrShadow) == "string" then
            group = groupOrShadow
            shadow = shadowArg or false
        elseif groupOrShadow then
            shadow = true
        end
        return WOTW.RigPart(ent, model, mat, pos, ang, size, group, shadow)
    end

    -- массивный био-корпус: грудь, торс и брюхо
    P(MD.Sphere, M.goliath_white, Vector(0, 0, 18), nil, Vector(325, 262, 242), true)
    P(MD.Sphere, M.goliath_white, Vector(96, 0, 34), nil, Vector(192, 182, 164), true)
    P(MD.Sphere, M.goliath_white, Vector(-112, 0, 26), nil, Vector(172, 182, 172))
    P(MD.Sphere, M.goliath_dark, Vector(-6, 0, -104), nil, Vector(202, 192, 148))
    -- шея к голове
    P(MD.Cylinder, M.goliath_white, Vector(135, 0, 112), AZ(0.62, 0, 0.72), Vector(68, 68, 205))

    -- спинной гребень из костяных пластин и шипов
    for i = 1, 5 do
        local x = 52 - i * 46
        local z = 168 - i * 14
        local w = 128 - i * 10
        P(MD.Box, M.goliath_white, Vector(x, 0, z), A(16 - i * 5, 0, 0), Vector(56, w, 44))
        P(MD.Cone, M.goliath_dark, Vector(x - 6, 0, z + 44), AZ(-0.4, 0, 1), Vector(26, 26, 84))
        P(MD.Sphere, M.goliath_red, Vector(x - 4, 0, z + 16), nil, Vector(20, 20, 20))
    end
    -- красные наросты по бокам шеи и плеч
    for _, sd in ipairs({ -1, 1 }) do
        P(MD.Cylinder, M.tentacle_dark, Vector(102, sd * 70, 92), AZ(0.72, sd * 0.34, 0.55), Vector(17, 17, 148))
        P(MD.Box, M.goliath_red, Vector(56, sd * 104, -30), A(0, 0, sd * 12), Vector(146, 26, 126))
        P(MD.Sphere, M.goliath_red, Vector(96, sd * 92, 66), nil, Vector(44, 44, 44))
    end

    -- золотые катушки и трубы по бокам
    for i = 1, 3 do
        P(MD.Cylinder, M.gold, Vector(26, -118, -22 + i * 28), AZ(1, 0, 0), Vector(28, 28, 58))
        P(MD.Cylinder, M.gold, Vector(26, 118, -22 + i * 28), AZ(1, 0, 0), Vector(28, 28, 58))
    end
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cylinder, M.goliath_dark, Vector(24, s * 120, -26), AZ(1, 0, 0.2), Vector(22, 22, 92))
    end

    -- светящееся ядро под корпусом
    local core = P(MD.Sphere, M.glow_red, Vector(6, 0, -170), nil, Vector(44, 44, 44))
    addPulse(ent, core, 0)

    -- бедренные пластины и шаровые плечи
    for _, ld in ipairs(def.Legs) do
        local s = (ld.Hip.y > 0) and 1 or ((ld.Hip.y < 0) and -1 or 0)
        P(MD.Sphere, M.goliath_red, Vector(ld.Hip.x, ld.Hip.y, ld.Hip.z + 16), nil, Vector(92, 92, 92))
        if s ~= 0 then
            P(MD.Box, M.goliath_white, Vector(ld.Hip.x - 6, ld.Hip.y + s * 28, ld.Hip.z + 42), A(0, 0, s * 18), Vector(146, 54, 132))
        end
    end

    ---- Турель 1: грудная пушка (мощный луч) ----
    local G = "turret1"
    P(MD.Sphere, M.goliath_dark, Vector(0, 0, 0), nil, Vector(128, 138, 118), G, true)
    P(MD.Box, M.goliath_red, Vector(-10, 0, 58), nil, Vector(108, 118, 34), G)
    P(MD.Cylinder, M.goliath_dark, Vector(104, 0, 0), AZ(1, 0, 0), Vector(46, 46, 165), G)
    P(MD.Cylinder, M.goliath_red, Vector(178, 0, 0), AZ(1, 0, 0), Vector(33, 33, 52), G)
    P(MD.Cylinder, M.eye_lens, Vector(206, 0, 0), AZ(1, 0, 0), Vector(20, 20, 26), G)
    local m1 = P(MD.Sphere, M.glow_orange, Vector(224, 0, 0), nil, Vector(27, 27, 27), G)
    addPulse(ent, m1, 1)
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cylinder, M.gold, Vector(-30, s * 74, -6), nil, Vector(27, 27, 70), G)
        P(MD.Box, M.goliath_dark, Vector(-40, s * 58, 32), nil, Vector(66, 28, 42), G)
        P(MD.Cone, M.goliath_white, Vector(-52, s * 40, 54), AZ(-0.5, s * 0.3, 1), Vector(20, 20, 66), G)
    end
    local s1 = P(MD.Sphere, M.glow_red, Vector(48, 60, 38), nil, Vector(18, 18, 18), G)
    addPulse(ent, s1, 1)

    ---- Турель 2: голова (слабый луч) ----
    local H = "turret2"
    P(MD.Sphere, M.goliath_white, Vector(8, 0, 12), nil, Vector(186, 212, 168), H, true)
    P(MD.Box, M.goliath_white, Vector(108, 0, -2), A(-4, 0, 0), Vector(112, 132, 86), H)
    P(MD.Box, M.goliath_dark, Vector(120, 0, 52), A(-10, 0, 0), Vector(56, 176, 30), H)
    -- рваный рот с зубами
    P(MD.Sphere, M.mouth_black, Vector(142, 0, -44), nil, Vector(54, 118, 82), H)
    P(MD.Box, M.mouth_red, Vector(162, 0, -44), nil, Vector(20, 88, 52), H)
    for i = -2, 2 do
        P(MD.Cone, M.goliath_white, Vector(168, i * 22, -24), AZ(1, 0, -1), Vector(10, 10, 38), H)
    end
    for i = -1, 1 do
        P(MD.Cone, M.goliath_white, Vector(164, i * 25, -66), AZ(1, 0, 1), Vector(10, 10, 28), H)
    end
    P(MD.Box, M.goliath_dark, Vector(116, 0, -88), A(12, 0, 0), Vector(70, 104, 34), H)
    -- красные глаза под бровями
    for _, s in ipairs({ -1, 1 }) do
        local eye = P(MD.Sphere, M.glow_red, Vector(148, s * 50, 30), nil, Vector(24, 24, 24), H)
        addPulse(ent, eye, 2)
        P(MD.Box, M.goliath_dark, Vector(146, s * 50, 50), A(0, 0, s * -14), Vector(40, 58, 14), H)
        -- плавники-«уши» по бокам головы
        P(MD.Cone, M.goliath_white, Vector(-16, s * 128, 28), AZ(-0.32, s * 1, 0.28), Vector(50, 148, 118), H)
        P(MD.Sphere, M.goliath_red, Vector(58, s * 54, 94), nil, Vector(26, 26, 26), H)
        P(MD.Cone, M.goliath_dark, Vector(-40, s * 52, 98), AZ(-0.45, s * 0.2, 1), Vector(30, 30, 78), H)
    end
    -- центральная пушка головы
    P(MD.Cylinder, M.goliath_dark, Vector(156, 0, -4), AZ(1, 0, 0), Vector(19, 19, 88), H)
    local m2 = P(MD.Sphere, M.glow_red, Vector(204, 0, -4), nil, Vector(28, 28, 28), H)
    addPulse(ent, m2, 2)

    -- декоративные щупальца с боков и спины (длинные, как на концепте)
    local function decor(anchor, points, phase)
        addDecorTentacle(ent, anchor, points, M.tentacle, 16, phase)
    end
    decor(Vector(-30, 104, -64), { Vector(-35, 52, -218), Vector(-12, 104, -428), Vector(28, 144, -592) }, 1.3)
    decor(Vector(-30, -104, -64), { Vector(-35, -52, -218), Vector(-12, -104, -428), Vector(28, -144, -592) }, 3.9)
    decor(Vector(-112, 58, -26), { Vector(-68, 42, -228), Vector(-44, 76, -442), Vector(-10, 114, -606) }, 5.4)
    decor(Vector(-112, -58, -26), { Vector(-68, -42, -228), Vector(-44, -76, -442), Vector(-10, -114, -606) }, 2.2)
    decor(Vector(-136, 0, -54), { Vector(-58, 16, -248), Vector(-34, 28, -462), Vector(5, 42, -616) }, 4.6)
    decor(Vector(58, 92, -112), { Vector(28, 62, -198), Vector(44, 100, -384), Vector(68, 134, -538) }, 0.4)
    decor(Vector(-58, 114, -36), { Vector(-52, 58, -248), Vector(-28, 110, -452), Vector(15, 154, -598) }, 6.1)
    decor(Vector(-58, -114, -36), { Vector(-52, -58, -248), Vector(-28, -110, -452), Vector(15, -154, -598) }, 1.9)

    -- функциональное хватающее щупальце с клешнёй (справа снизу)
    addFuncTentacle(ent, def.Tentacle.Anchor, Vector(72, -126, -262), M.tentacle, 26, M.tentacle_dark, 54)
end

------------------------------------------------------------------------
-- 3) БЕЛЫЙ ТРЕНОЖНИК: серебристое «яйцо», зелёная полоса огней, клешня
------------------------------------------------------------------------
local function buildWhite(ent, def)
    local M, MD = WOTW.Mats, WOTW.Models
    local function P(model, mat, pos, ang, size, groupOrShadow, shadowArg)
        local group, shadow = "body", false
        if type(groupOrShadow) == "string" then
            group = groupOrShadow
            shadow = shadowArg or false
        elseif groupOrShadow then
            shadow = true
        end
        return WOTW.RigPart(ent, model, mat, pos, ang, size, group, shadow)
    end

    -- яйцевидный серебристый корпус
    P(MD.Sphere, M.white_silver, Vector(0, 0, 0), nil, Vector(332, 292, 302), "body", true)
    P(MD.Sphere, M.white_dark, Vector(0, 0, -132), nil, Vector(225, 218, 130))

    -- тёмный экваториальный шов + зелёные огни по нему (как на фото)
    for k = 1, 14 do
        local ang = math.rad((k - 1) * (360 / 14))
        local x, y = math.cos(ang) * 172, math.sin(ang) * 149
        P(MD.Box, M.dark_joint, Vector(x, y, 15), A(0, -math.deg(ang) + 90, 0), Vector(40, 11, 14))
    end
    for k = 1, 12 do
        local ang = math.rad((k - 1) * 30 + 8)
        local x, y = math.cos(ang) * 177, math.sin(ang) * 154
        local lamp = P(MD.Sphere, M.glow_green, Vector(x, y, 15), nil, Vector(17, 17, 17))
        if k % 2 == 0 then addPulse(ent, lamp, 0) end
    end

    -- центральная надстройка сверху и решётки вентиляции
    P(MD.Box, M.white_dark, Vector(6, 0, 138), nil, Vector(238, 72, 42))
    P(MD.Sphere, M.dark_joint, Vector(88, 0, 154), nil, Vector(28, 28, 28))
    for _, gx in ipairs({ 124, -172 }) do
        P(MD.Box, M.dark_joint, Vector(gx, 0, 142), nil, Vector(88, 108, 26))
        for i = 1, 4 do
            P(MD.Box, M.white_panel, Vector(gx, -36 + i * 18, 158), nil, Vector(62, 8, 8))
        end
    end

    -- носовой люк-дверь с ручкой и петлями
    P(MD.Box, M.white_dark, Vector(146, 0, 0), nil, Vector(24, 200, 218))
    P(MD.Sphere, M.white_panel, Vector(160, 0, 0), nil, Vector(70, 180, 198), "body", true)
    P(MD.Sphere, M.dark_joint, Vector(202, 0, 0), nil, Vector(24, 24, 24))
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cylinder, M.dark_joint, Vector(168, s * 80, 0), nil, Vector(16, 16, 118))
    end
    for i = -1, 1 do
        P(MD.Box, M.white_dark, Vector(190, 0, i * 50), nil, Vector(11, 88, 12))
    end
    local dl = P(MD.Sphere, M.glow_green, Vector(182, 0, 86), nil, Vector(16, 16, 16))
    addPulse(ent, dl, 0)

    -- боковые панели, заклёпки и кабель-трос вдоль борта
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Box, M.white_panel, Vector(-22, s * 148, 20), A(0, s * 4, 0), Vector(148, 24, 106))
        for i = 1, 3 do
            P(MD.Sphere, M.dark_joint, Vector(-62 + i * 42, s * 163, 58), nil, Vector(11, 11, 11))
        end
        P(MD.Cylinder, M.dark_joint, Vector(-56, s * 136, -74), AZ(-0.55, s * 0.12, -0.82), Vector(12, 12, 184))
    end

    -- тыльная панель
    P(MD.Cylinder, M.white_dark, Vector(-172, 0, 5), AZ(-1, 0, 0), Vector(148, 148, 50))
    P(MD.Box, M.dark_joint, Vector(-194, 0, 5), nil, Vector(18, 92, 66))

    -- подбрюшный люк кабины
    P(MD.Cylinder, M.dark_joint, Vector(0, 0, -158), nil, Vector(148, 148, 44))
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Box, M.white_panel, Vector(0, s * 34, -182), A(0, 0, s * 20), Vector(108, 58, 14))
    end
    local hatch = P(MD.Sphere, M.glow_red, Vector(0, 0, -170), nil, Vector(40, 40, 40))
    addPulse(ent, hatch, 0)
    ent.WOTVHatchGlow = hatch

    -- корпуса креплений ног: шаровые шарниры и оси
    for _, ld in ipairs(def.Legs) do
        P(MD.Sphere, M.white_dark, Vector(ld.Hip.x, ld.Hip.y, ld.Hip.z + 14), nil, Vector(106, 106, 106))
        P(MD.Cylinder, M.dark_joint, Vector(ld.Hip.x, ld.Hip.y, ld.Hip.z + 14), AZ(0, 1, 0), Vector(32, 32, 122))
    end

    ---- Турель 1: вращающаяся пулемётная башня сверху сзади ----
    local T = "turret1"
    P(MD.Sphere, M.white_dark, Vector(0, 0, 18), nil, Vector(146, 146, 84), T, true)
    P(MD.Box, M.white_silver, Vector(66, 0, 18), nil, Vector(30, 118, 58), T)
    P(MD.Box, M.dark_joint, Vector(-58, 0, 26), nil, Vector(48, 90, 66), T)
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cylinder, M.dark_joint, Vector(128, s * 24, 22), AZ(1, 0, 0), Vector(14, 14, 168), T)
        P(MD.Cylinder, M.eye_lens, Vector(214, s * 24, 22), AZ(1, 0, 0), Vector(9, 9, 28), T)
        local tip = P(MD.Sphere, M.glow_orange, Vector(232, s * 24, 22), nil, Vector(16, 16, 16), T)
        addPulse(ent, tip, 1)
    end
    P(MD.Box, M.white_dark, Vector(-44, 68, 10), nil, Vector(88, 42, 58), T)
    for i = 1, 3 do
        P(MD.Sphere, M.gold, Vector(-74, 68, -6 + i * 13), nil, Vector(14, 14, 14), T)
    end
    local sensor = P(MD.Sphere, M.glow_red, Vector(52, 0, 62), nil, Vector(20, 20, 20), T)
    addPulse(ent, sensor, 1)
    P(MD.Cylinder, M.dark_joint, Vector(-44, 0, 94), nil, Vector(5, 5, 118), T)
    P(MD.Sphere, M.glow_green, Vector(-44, 0, 156), nil, Vector(10, 10, 10), T)

    -- задние сопла-двигатели, фары у двери, перископ и боковые сенсоры
    for _, sd in ipairs({ -1, 0, 1 }) do
        P(MD.Cone, M.white_dark, Vector(-186, sd * 68, -82), AZ(-1, sd * 0.12, -0.3), Vector(52, 52, 108))
    end
    for _, sd in ipairs({ -1, 1 }) do
        local hl = P(MD.Sphere, M.glow_orange, Vector(180, sd * 118, 60), nil, Vector(19, 19, 19))
        addPulse(ent, hl, 0)
        P(MD.Sphere, M.white_dark, Vector(-40, sd * 162, 80), nil, Vector(52, 52, 52))
        local sr = P(MD.Sphere, M.glow_red, Vector(-40, sd * 186, 80), nil, Vector(19, 19, 19))
        addPulse(ent, sr, 0)
    end
    P(MD.Cylinder, M.white_dark, Vector(144, 0, 172), nil, Vector(19, 19, 68))
    P(MD.Sphere, M.glow_green, Vector(144, 0, 210), nil, Vector(17, 17, 17))

    -- функциональная клешня снизу спереди
    addFuncTentacle(ent, def.Tentacle.Anchor, Vector(60, 24, -208), M.white_dark, 22, M.dark_joint, 48)
end

------------------------------------------------------------------------
-- 4) КРАСНЫЙ ТРЕНОЖНИК: глянцевое «яйцо», золотая полоса, две пушки
------------------------------------------------------------------------
local function buildRed(ent, def)
    local M, MD = WOTW.Mats, WOTW.Models
    local function P(model, mat, pos, ang, size, groupOrShadow, shadowArg)
        local group, shadow = "body", false
        if type(groupOrShadow) == "string" then
            group = groupOrShadow
            shadow = shadowArg or false
        elseif groupOrShadow then
            shadow = true
        end
        return WOTW.RigPart(ent, model, mat, pos, ang, size, group, shadow)
    end

    -- яйцевидный глянцевый красный корпус
    P(MD.Sphere, M.red_gloss, Vector(0, 0, 0), nil, Vector(348, 306, 322), "body", true)
    P(MD.Sphere, M.red_dark, Vector(0, 0, -140), nil, Vector(248, 232, 148))

    -- золотая полоса и тёмная полоса под ней (как на фото 1953 года)
    for k = 1, 18 do
        local ang = math.rad((k - 1) * 20)
        local x, y = math.cos(ang) * 184, math.sin(ang) * 159
        P(MD.Box, M.gold, Vector(x, y, 42), A(0, -math.deg(ang) + 90, 0), Vector(42, 12, 16))
        local ang2 = ang + math.rad(10)
        P(MD.Box, M.dark_joint, Vector(math.cos(ang2) * 186, math.sin(ang2) * 161, 18), A(0, -math.deg(ang2) + 90, 0), Vector(38, 10, 10))
    end

    -- носовая тарелка и золотое кольцо пушки с болтами
    P(MD.Sphere, M.red_dark, Vector(164, 0, 0), nil, Vector(80, 218, 208))
    P(MD.Cylinder, M.gold, Vector(186, 0, 0), AZ(1, 0, 0), Vector(158, 158, 28))
    for i = 1, 4 do
        local ang = math.rad(i * 90 + 45)
        P(MD.Box, M.red_dark, Vector(184, math.cos(ang) * 92, math.sin(ang) * 92), A(math.deg(ang), 0, 0), Vector(34, 32, 54))
    end

    -- верхняя надстройка, задний блок, выхлопы
    P(MD.Box, M.red_dark, Vector(-30, 0, 150), nil, Vector(216, 80, 40))
    P(MD.Box, M.red_dark, Vector(-184, 0, 20), nil, Vector(88, 178, 148))
    for _, s in ipairs({ -1, 0, 1 }) do
        P(MD.Cylinder, M.dark_joint, Vector(-234, s * 50, 20), nil, Vector(23, 23, 108))
    end
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cone, M.dark_joint, Vector(-256, s * 70, 80), AZ(-1, 0, 0.25), Vector(48, 48, 88))
    end

    -- боковые трубы и стойки
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cylinder, M.white_dark, Vector(-14, s * 150, -32), AZ(1, 0, 0), Vector(25, 25, 238))
        P(MD.Cylinder, M.red_dark, Vector(114, s * 146, -88), AZ(0.5, s * 0.18, -0.85), Vector(21, 21, 158))
        P(MD.Box, M.red_dark, Vector(-94, s * 138, 50), A(0, s * 6, 0), Vector(114, 38, 70))
    end

    -- заклёпки над золотой полосой
    for k = 1, 12 do
        local ang = math.rad(k * 30 + 15)
        P(MD.Sphere, M.gold, Vector(math.cos(ang) * 180, math.sin(ang) * 156, 66), nil, Vector(10, 10, 10))
    end

    -- подбрюшный сенсор и киль
    local sens = P(MD.Sphere, M.glow_orange, Vector(60, 0, -192), nil, Vector(26, 26, 26))
    addPulse(ent, sens, 0)
    P(MD.Box, M.red_dark, Vector(-6, 0, -202), A(-5, 0, 0), Vector(254, 24, 68))

    -- задние стабилизаторы
    for _, sd in ipairs({ -1, 1 }) do
        P(MD.Cone, M.red_dark, Vector(-224, sd * 114, 92), AZ(-0.72, sd * 0.68, 0.42), Vector(44, 44, 134))
    end

    -- шарниры ног
    for _, ld in ipairs(def.Legs) do
        P(MD.Sphere, M.red_dark, Vector(ld.Hip.x, ld.Hip.y, ld.Hip.z + 16), nil, Vector(114, 114, 114))
        P(MD.Cylinder, M.dark_joint, Vector(ld.Hip.x, ld.Hip.y, ld.Hip.z + 16), AZ(0, 1, 0), Vector(34, 34, 134))
    end

    ---- Турель 1: носовая тепловая пушка ----
    local C = "turret1"
    P(MD.Cylinder, M.red_dark, Vector(12, 0, 0), AZ(1, 0, 0), Vector(106, 106, 88), C)
    P(MD.Sphere, M.red_gloss, Vector(72, 0, 0), nil, Vector(128, 118, 118), C, true)
    P(MD.Cylinder, M.dark_joint, Vector(188, 0, 0), AZ(1, 0, 0), Vector(33, 33, 206), C)
    P(MD.Cylinder, M.gold, Vector(136, 0, 0), AZ(1, 0, 0), Vector(47, 47, 25), C)
    P(MD.Cylinder, M.red_dark, Vector(244, 0, 0), AZ(1, 0, 0), Vector(44, 44, 23), C)
    P(MD.Cylinder, M.gold, Vector(98, 0, 0), AZ(1, 0, 0), Vector(49, 49, 22), C)
    P(MD.Cylinder, M.dark_joint, Vector(212, 0, 0), AZ(1, 0, 0), Vector(46, 46, 19), C)
    local m1 = P(MD.Sphere, M.glow_orange, Vector(294, 0, 0), nil, Vector(33, 33, 33), C)
    addPulse(ent, m1, 1)
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cylinder, M.dark_joint, Vector(144, s * 52, -28), AZ(1, 0, 0), Vector(16, 16, 118), C)
        local tip = P(MD.Sphere, M.glow_orange, Vector(206, s * 52, -28), nil, Vector(16, 16, 16), C)
        addPulse(ent, tip, 1)
    end

    ---- Турель 2: верхняя вращающаяся башня с лучом ----
    local T = "turret2"
    P(MD.Sphere, M.red_dark, Vector(0, 0, 14), nil, Vector(148, 148, 84), T, true)
    P(MD.Box, M.red_gloss, Vector(-54, 0, 24), nil, Vector(54, 100, 68), T)
    P(MD.Cylinder, M.dark_joint, Vector(106, 0, 10), AZ(1, 0, 0), Vector(20, 20, 148), T)
    P(MD.Cylinder, M.gold, Vector(162, 0, 10), AZ(1, 0, 0), Vector(30, 30, 23), T)
    local m2 = P(MD.Sphere, M.glow_orange, Vector(190, 0, 10), nil, Vector(25, 25, 25), T)
    addPulse(ent, m2, 2)
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Box, M.dark_joint, Vector(-18, s * 70, 6), nil, Vector(92, 32, 54), T)
        local sen = P(MD.Sphere, M.glow_red, Vector(46, s * 38, 50), nil, Vector(17, 17, 17), T)
        addPulse(ent, sen, 2)
        -- ракетные кассеты по бокам башни
        P(MD.Box, M.red_gloss, Vector(-12, s * 96, 28), nil, Vector(120, 36, 38), T)
        for ri = 1, 2 do
            P(MD.Cylinder, M.dark_joint, Vector(54, s * 96 + (ri - 1.5) * 19, 28), AZ(1, 0, 0), Vector(14, 14, 32), T)
        end
    end
end

------------------------------------------------------------------------
function WOTW.BuildBodyRig(ent, tp, def)
    ent.WOTVGlowPulses = ent.WOTVGlowPulses or {}
    if tp == "walker" then
        buildWalker(ent, def)
    elseif tp == "goliath" then
        buildGoliath(ent, def)
    elseif tp == "white" then
        buildWhite(ent, def)
    else
        buildRed(ent, def)
    end
end
