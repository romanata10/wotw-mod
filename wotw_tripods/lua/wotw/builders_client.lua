-- wotw/builders_client.lua (CLIENT)
-- Визуальные корпуса всех четырёх треножников по фотографиям:
-- 1) Ходун 2005 - тёмный краб с короной шипов и зелёным глазом.
-- 2) Голиаф - белый био-корпус с красной отделкой, головой-маской,
--    грудной пушкой и множеством щупалец.
-- 3) Белый - серебристое "яйцо" с зелёной полосой огней, башней и клешнёй.
-- 4) Красный - глянцевый красный корпус с золотой полосой, носовой
--    пушкой и верхней башней.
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
-- 1) ХОДУН
------------------------------------------------------------------------
local function buildWalker(ent, def)
    local M, MD = WOTW.Mats, WOTW.Models
    local function P(model, mat, pos, ang, size, groupOrShadow, shadowArg)
        -- 6-й аргумент: группа ("turret1"...) или булево "тень" для корпуса
        local group, shadow = "body", false
        if type(groupOrShadow) == "string" then
            group = groupOrShadow
            shadow = shadowArg or false
        elseif groupOrShadow then
            shadow = true
        end
        return WOTW.RigPart(ent, model, mat, pos, ang, size, group, shadow)
    end

    -- главный плоский корпус-капсула
    P(MD.Sphere, M.walker_dark, Vector(0, 0, 12), nil, Vector(545, 585, 155), true)
    -- стреловидная морда спереди
    P(MD.Cone, M.walker_black, Vector(262, 0, -4), AZ(1, 0, 0), Vector(135, 395, 270))
    -- хвост сзади
    P(MD.Cone, M.walker_black, Vector(-285, 0, -6), AZ(-1, 0, 0), Vector(115, 315, 190))
    -- верхняя корона-купол
    P(MD.Sphere, M.walker_black, Vector(-12, 0, 96), nil, Vector(365, 390, 135), true)
    P(MD.Box, M.walker_rust, Vector(-18, 0, 152), A(6, 0, 0), Vector(310, 64, 48))

    -- шипы короны
    local spikeX = { 135, 55, -28, -108, -185 }
    local spikeH = { 118, 152, 168, 140, 105 }
    for i = 1, #spikeX do
        P(MD.Cone, M.walker_dark, Vector(spikeX[i], 0, 158 + spikeH[i] * 0.32), AZ(-0.28, 0, 1),
            Vector(52, 52, spikeH[i]))
    end
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cone, M.walker_dark, Vector(70, s * 150, 135), AZ(-0.2, s * 0.72, 0.85), Vector(46, 46, 125))
        P(MD.Cone, M.walker_dark, Vector(-105, s * 145, 128), AZ(-0.3, s * 0.65, 0.8), Vector(42, 42, 110))
    end

    -- рваные пластины по ободу корпуса
    for k = 1, 10 do
        local ang = math.rad(k * 36)
        local x, y = math.cos(ang) * 252, math.sin(ang) * 278
        P(MD.Box, (k % 2 == 0) and M.walker_rust or M.walker_dark, Vector(x, y, -38),
            A(0, math.deg(ang) + 90, 24), Vector(115, 95, 26))
    end

    -- брюхо и центральный подвес
    P(MD.Sphere, M.walker_black, Vector(0, 0, -78), nil, Vector(425, 445, 135))
    P(MD.Sphere, M.walker_rust, Vector(24, 0, -142), nil, Vector(225, 245, 115))
    P(MD.Box, M.walker_dark, Vector(128, 0, -152), A(-9, 0, 0), Vector(155, 125, 92))

    -- единственный зелёный глаз спереди (группа turret1: поворачивается за лучом)
    local E = "turret1" -- начало системы координат - центр глаза в определениях
    P(MD.Sphere, M.walker_black, Vector(-8, 0, -17), nil, Vector(135, 175, 135), E)
    P(MD.Cylinder, M.walker_dark, Vector(47, 0, -17), AZ(1, 0, 0), Vector(152, 152, 52), E)
    local eye = P(MD.Sphere, M.glow_green, Vector(67, 0, -17), nil, Vector(66, 66, 66), E)
    addPulse(ent, eye, 1)
    local halo = P(MD.Sphere, M.halo_green, Vector(67, 0, -17), nil, Vector(122, 122, 122), E)
    addPulse(ent, halo, 1)
    P(MD.Sphere, M.eye_lens, Vector(97, 0, -17), nil, Vector(22, 22, 22), E)

    -- вентиляционные решётки сверху сзади
    for i = -1, 1 do
        P(MD.Box, M.walker_dark, Vector(-150, i * 42, 168), A(4, 0, 0), Vector(95, 26, 20))
    end
    -- боковые воздухозаборники
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Box, M.walker_rust, Vector(-45, s * 262, 28), A(0, s * -14, 0), Vector(185, 52, 86))
        P(MD.Box, M.walker_black, Vector(-45, s * 285, 28), A(0, s * -14, 0), Vector(150, 16, 56))
    end

    -- челюстные клешни спереди снизу и надбровная плита над глазом
    for _, sd in ipairs({ -1, 1 }) do
        P(MD.Cone, M.walker_black, Vector(215, sd * 92, -158), AZ(0.82, sd * 0.28, -0.52), Vector(46, 46, 175))
    end
    P(MD.Box, M.walker_rust, Vector(228, 0, -6), A(18, 0, 0), Vector(74, 215, 38))

    -- второй ряд шипов короны между главными
    for i = 1, 4 do
        local sx2 = 96 - i * 62
        for _, sd in ipairs({ -1, 1 }) do
            P(MD.Cone, M.walker_dark, Vector(sx2, sd * 62, 172), AZ(-0.3, sd * 0.18, 1), Vector(36, 36, 92))
        end
    end

    -- задние выхлопные трубы
    for _, sd in ipairs({ -1, 1 }) do
        P(MD.Cylinder, M.walker_rust, Vector(-212, sd * 92, 118), AZ(-0.32, sd * 0.16, 1), Vector(35, 35, 135))
        P(MD.Cone, M.walker_black, Vector(-238, sd * 103, 182), AZ(-0.32, sd * 0.16, 1), Vector(44, 44, 62))
    end

    -- боковые бронеплиты корпуса
    for i = 1, 3 do
        local px = -150 + i * 130
        for _, sd in ipairs({ -1, 1 }) do
            P(MD.Box, (i % 2 == 0) and M.walker_dark or M.walker_rust, Vector(px, sd * 268, 44),
                A(0, sd * -8, sd * 14), Vector(155, 30, 96))
        end
    end

    -- антенны с зелёными наконечниками
    for _, s in ipairs({ -1, 1 }) do
        local dir = Vector(0.68, s * 0.5, 0.82)
        P(MD.Cylinder, M.walker_dark, Vector(185, s * 152, 122), AZ(dir.x, dir.y, dir.z), Vector(9, 9, 195))
        P(MD.Sphere, M.glow_green_dim, Vector(185 + dir.x * 98, s * 152 + dir.y * 98, 122 + dir.z * 98), nil, Vector(17, 17, 17))
    end

    -- заклёпки по верхнему ободу
    for k = 1, 12 do
        local ang = math.rad(k * 30 + 12)
        P(MD.Sphere, M.walker_rust, Vector(math.cos(ang) * 238, math.sin(ang) * 262, 62), nil, Vector(15, 15, 15))
    end

    -- крепления ног на корпусе
    for _, ld in ipairs(def.Legs) do
        local s = (ld.Hip.y >= 0) and 1 or -1
        P(MD.Sphere, M.walker_dark, Vector(ld.Hip.x, ld.Hip.y + s * 14, ld.Hip.z + 12), nil, Vector(128, 128, 112))
        P(MD.Box, M.walker_rust, Vector(ld.Hip.x, ld.Hip.y + s * 52, ld.Hip.z + 34), A(0, s * 10, 0), Vector(138, 62, 64))
    end
end

------------------------------------------------------------------------
-- 2) ГОЛИАФ
------------------------------------------------------------------------
local function buildGoliath(ent, def)
    local M, MD = WOTW.Mats, WOTW.Models
    local function P(model, mat, pos, ang, size, groupOrShadow, shadowArg)
        -- 6-й аргумент: группа ("turret1"...) или булево "тень" для корпуса
        local group, shadow = "body", false
        if type(groupOrShadow) == "string" then
            group = groupOrShadow
            shadow = shadowArg or false
        elseif groupOrShadow then
            shadow = true
        end
        return WOTW.RigPart(ent, model, mat, pos, ang, size, group, shadow)
    end

    -- торс
    P(MD.Sphere, M.goliath_white, Vector(0, 0, 32), nil, Vector(255, 195, 275), true)
    P(MD.Sphere, M.goliath_white, Vector(108, 0, 8), nil, Vector(155, 205, 235), true)
    P(MD.Sphere, M.goliath_dark, Vector(-12, 0, -108), nil, Vector(205, 175, 185))
    P(MD.Cylinder, M.goliath_white, Vector(122, 0, 108), AZ(0.6, 0, 0.8), Vector(92, 92, 155))

    -- спинной гребень из сегментов
    for i = 1, 4 do
        local x = -52 - i * 38
        local z = 168 - i * 16
        local sz = 120 - i * 14
        P(MD.Box, M.goliath_white, Vector(x, 0, z), A(14 - i * 4, 0, 0), Vector(58, sz * 0.55, 46))
        P(MD.Sphere, M.goliath_red, Vector(x - 8, 0, z + 26), nil, Vector(22, 22, 22))
    end

    -- шипы вдоль спинного гребня и трубки шеи к голове
    for i = 1, 4 do
        P(MD.Cone, M.goliath_dark, Vector(-66 - i * 36, 0, 188 - i * 15), AZ(-0.38, 0, 1), Vector(30, 30, 92))
    end
    for _, sd in ipairs({ -1, 1 }) do
        P(MD.Cylinder, M.tentacle_dark, Vector(104, sd * 72, 96), AZ(0.72, sd * 0.34, 0.55), Vector(18, 18, 155))
        P(MD.Box, M.goliath_red, Vector(58, sd * 108, -34), A(0, 0, sd * 12), Vector(152, 28, 132))
    end

    -- бока: золотые катушки и трубы
    for i = 1, 3 do
        P(MD.Cylinder, M.gold, Vector(28, -122, -18 + i * 30), AZ(1, 0, 0), Vector(30, 30, 62))
    end
    for i = 1, 2 do
        P(MD.Cylinder, M.goliath_dark, Vector(30, 122, -28 + i * 34), AZ(1, 0, 0.25), Vector(24, 24, 95))
    end

    -- светящееся ядро под корпусом
    local core = P(MD.Sphere, M.glow_red, Vector(0, 0, -188), nil, Vector(46, 46, 46))
    addPulse(ent, core, 0)

    -- бедренные пластины и плечи
    for _, ld in ipairs(def.Legs) do
        local s = (ld.Hip.y >= 0) and 1 or ((ld.Hip.y < 0) and -1 or 0)
        P(MD.Sphere, M.goliath_red, Vector(ld.Hip.x, ld.Hip.y, ld.Hip.z + 18), nil, Vector(96, 96, 96))
        if s ~= 0 then
            P(MD.Box, M.goliath_red, Vector(ld.Hip.x - 6, ld.Hip.y + s * 30, ld.Hip.z + 44), A(0, 0, s * 18), Vector(152, 58, 138))
        end
    end

    ---- Турель 1: грудная пушка (мощный луч) ----
    local G = "turret1"
    P(MD.Sphere, M.goliath_dark, Vector(0, 0, 0), nil, Vector(135, 145, 125), G, true)
    P(MD.Box, M.goliath_red, Vector(-12, 0, 64), nil, Vector(115, 125, 38), G)
    P(MD.Cylinder, M.dark_joint, Vector(98, 0, 0), AZ(1, 0, 0), Vector(27, 27, 155), G)
    P(MD.Cylinder, M.eye_lens, Vector(182, 0, 0), AZ(1, 0, 0), Vector(17, 17, 34), G)
    P(MD.Cylinder, M.dark_joint, Vector(72, 36, -26), AZ(1, 0, 0), Vector(16, 16, 100), G)
    local m1 = P(MD.Sphere, M.glow_orange, Vector(202, 0, 0), nil, Vector(26, 26, 26), G)
    addPulse(ent, m1, 1)
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cylinder, M.gold, Vector(-34, s * 78, -8), nil, Vector(29, 29, 74), G)
        P(MD.Box, M.goliath_dark, Vector(-44, s * 62, 34), nil, Vector(70, 30, 44), G)
    end
    local s1 = P(MD.Sphere, M.glow_red, Vector(52, 64, 40), nil, Vector(19, 19, 19), G)
    addPulse(ent, s1, 1)

    ---- Турель 2: голова (слабый луч) ----
    local H = "turret2"
    P(MD.Sphere, M.goliath_white, Vector(35, 0, 25), nil, Vector(195, 220, 175), H, true)
    P(MD.Sphere, M.goliath_white, Vector(118, 0, 8), nil, Vector(92, 198, 148), H)
    P(MD.Box, M.goliath_dark, Vector(138, 0, 74), A(-9, 0, 0), Vector(62, 202, 34), H)
    -- рваный рот с зубами
    P(MD.Sphere, M.mouth_black, Vector(152, 0, -48), nil, Vector(56, 128, 88), H)
    P(MD.Box, M.mouth_red, Vector(174, 0, -48), nil, Vector(22, 96, 56), H)
    for i = -2, 2 do
        P(MD.Box, M.goliath_white, Vector(180, i * 23, -26), nil, Vector(12, 11, 42), H)
    end
    for i = -1, 1 do
        P(MD.Box, M.goliath_white, Vector(178, i * 26, -70), nil, Vector(12, 11, 30), H)
    end
    P(MD.Box, M.goliath_dark, Vector(128, 0, -96), A(10, 0, 0), Vector(74, 112, 38), H)
    -- красные глаза под бровями
    for _, s in ipairs({ -1, 1 }) do
        local eye = P(MD.Sphere, M.glow_red, Vector(160, s * 54, 34), nil, Vector(25, 25, 25), H)
        addPulse(ent, eye, 2)
        -- плавники-«уши» по бокам головы
        P(MD.Cone, M.goliath_white, Vector(-12, s * 138, 32), AZ(-0.32, s * 1, 0.28), Vector(54, 158, 125), H)
        P(MD.Sphere, M.goliath_red, Vector(62, s * 58, 102), nil, Vector(27, 27, 27), H)
        P(MD.Cone, M.goliath_dark, Vector(-44, s * 56, 104), AZ(-0.45, s * 0.2, 1), Vector(34, 34, 84), H)
    end
    -- центральная пушка головы
    P(MD.Cylinder, M.goliath_dark, Vector(168, 0, -5), AZ(1, 0, 0), Vector(21, 21, 92), H)
    local m2 = P(MD.Sphere, M.glow_red, Vector(214, 0, -5), nil, Vector(30, 30, 30), H)
    addPulse(ent, m2, 2)

    -- декоративные щупальца с боков и спины (длинные, как на концепте)
    local function decor(anchor, points, phase)
        addDecorTentacle(ent, anchor, points, M.tentacle, 17, phase)
    end
    decor(Vector(-30, 108, -70), { Vector(-35, 55, -230), Vector(-12, 108, -445), Vector(28, 150, -615) }, 1.3)
    decor(Vector(-30, -108, -70), { Vector(-35, -55, -230), Vector(-12, -108, -445), Vector(28, -150, -615) }, 3.9)
    decor(Vector(-115, 62, -30), { Vector(-70, 45, -240), Vector(-45, 80, -460), Vector(-10, 120, -630) }, 5.4)
    decor(Vector(-115, -62, -30), { Vector(-70, -45, -240), Vector(-45, -80, -460), Vector(-10, -120, -630) }, 2.2)
    decor(Vector(-140, 0, -60), { Vector(-60, 18, -260), Vector(-35, 30, -480), Vector(5, 45, -640) }, 4.6)
    decor(Vector(60, 95, -120), { Vector(30, 65, -210), Vector(45, 105, -400), Vector(70, 140, -560) }, 0.4)

    decor(Vector(-60, 118, -40), { Vector(-55, 60, -260), Vector(-30, 115, -470), Vector(15, 160, -620) }, 6.1)
    decor(Vector(-60, -118, -40), { Vector(-55, -60, -260), Vector(-30, -115, -470), Vector(15, -160, -620) }, 1.9)

    -- функциональное хватающее щупальце с клешнёй (справа снизу)
    addFuncTentacle(ent, def.Tentacle.Anchor, Vector(75, -130, -275), M.tentacle, 27, M.tentacle_dark, 56)
end

------------------------------------------------------------------------
-- 3) БЕЛЫЙ ТРЕНОЖНИК
------------------------------------------------------------------------
local function buildWhite(ent, def)
    local M, MD = WOTW.Mats, WOTW.Models
    local function P(model, mat, pos, ang, size, groupOrShadow, shadowArg)
        -- 6-й аргумент: группа ("turret1"...) или булево "тень" для корпуса
        local group, shadow = "body", false
        if type(groupOrShadow) == "string" then
            group = groupOrShadow
            shadow = shadowArg or false
        elseif groupOrShadow then
            shadow = true
        end
        return WOTW.RigPart(ent, model, mat, pos, ang, size, group, shadow)
    end

    -- яйцевидный корпус
    P(MD.Sphere, M.white_silver, Vector(0, 0, 0), nil, Vector(355, 308, 268), "body", true)
    P(MD.Sphere, M.white_dark, Vector(0, 0, -122), nil, Vector(235, 232, 122))

    -- тёмный экваториальный шов + зелёные огни по нему (как на фото)
    for k = 1, 14 do
        local ang = math.rad((k - 1) * (360 / 14))
        local x, y = math.cos(ang) * 174, math.sin(ang) * 152
        P(MD.Box, M.dark_joint, Vector(x, y, 16), A(0, -math.deg(ang) + 90, 0), Vector(42, 12, 15))
    end
    for k = 1, 12 do
        local ang = math.rad((k - 1) * 30 + 8)
        local x, y = math.cos(ang) * 179, math.sin(ang) * 157
        local lamp = P(MD.Sphere, M.glow_green, Vector(x, y, 16), nil, Vector(18, 18, 18))
        if k % 2 == 0 then addPulse(ent, lamp, 0) end
    end

    -- центральная надстройка сверху и решётки вентиляции
    P(MD.Box, M.white_dark, Vector(8, 0, 140), nil, Vector(245, 76, 46))
    P(MD.Sphere, M.dark_joint, Vector(92, 0, 158), nil, Vector(30, 30, 30))
    for _, gx in ipairs({ 128, -178 }) do
        P(MD.Box, M.dark_joint, Vector(gx, 0, 146), nil, Vector(92, 112, 28))
        for i = 1, 4 do
            P(MD.Box, M.white_panel, Vector(gx, -38 + i * 19, 162), nil, Vector(66, 9, 9))
        end
    end

    -- носовой люк-дверь с ручкой и петлями
    P(MD.Box, M.white_dark, Vector(150, 0, 0), nil, Vector(26, 208, 228))
    P(MD.Sphere, M.white_panel, Vector(166, 0, 0), nil, Vector(72, 188, 208), "body", true)
    P(MD.Sphere, M.dark_joint, Vector(208, 0, 0), nil, Vector(26, 26, 26))
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cylinder, M.dark_joint, Vector(174, s * 84, 0), nil, Vector(17, 17, 124))
    end
    for i = -1, 1 do
        P(MD.Box, M.white_dark, Vector(196, 0, i * 52), nil, Vector(12, 92, 13))
    end
    local dl = P(MD.Sphere, M.glow_green, Vector(188, 0, 90), nil, Vector(17, 17, 17))
    addPulse(ent, dl, 0)

    -- боковые панели и заклёпки
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Box, M.white_panel, Vector(-24, s * 152, 22), A(0, s * 4, 0), Vector(155, 26, 112))
        for i = 1, 2 do
            P(MD.Sphere, M.dark_joint, Vector(-58 + i * 46, s * 168, 62), nil, Vector(12, 12, 12))
        end
        -- кабель-трос вдоль борта
        P(MD.Cylinder, M.dark_joint, Vector(-60, s * 140, -78), AZ(-0.55, s * 0.12, -0.82), Vector(13, 13, 190))
    end

    -- тыльная панель
    P(MD.Cylinder, M.white_dark, Vector(-176, 0, 6), AZ(-1, 0, 0), Vector(152, 152, 54))
    P(MD.Box, M.dark_joint, Vector(-198, 0, 6), nil, Vector(20, 96, 70))

    -- подбрюшный люк кабины
    P(MD.Cylinder, M.dark_joint, Vector(0, 0, -162), nil, Vector(152, 152, 48))
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Box, M.white_panel, Vector(0, s * 36, -188), A(0, 0, s * 20), Vector(112, 62, 15))
    end
    local hatch = P(MD.Sphere, M.glow_red, Vector(0, 0, -176), nil, Vector(42, 42, 42))
    addPulse(ent, hatch, 0)
    ent.WOTVHatchGlow = hatch

    -- корпуса креплений ног: шаровые шарниры и оси
    for _, ld in ipairs(def.Legs) do
        P(MD.Sphere, M.white_dark, Vector(ld.Hip.x, ld.Hip.y, ld.Hip.z + 16), nil, Vector(112, 112, 112))
        P(MD.Cylinder, M.dark_joint, Vector(ld.Hip.x, ld.Hip.y, ld.Hip.z + 16), AZ(0, 1, 0), Vector(34, 34, 128))
    end

    ---- Турель 1: вращающаяся пулемётная башня сверху сзади ----
    local T = "turret1"
    P(MD.Sphere, M.white_dark, Vector(0, 0, 20), nil, Vector(152, 152, 88), T, true)
    P(MD.Box, M.white_silver, Vector(70, 0, 20), nil, Vector(32, 124, 62), T)
    P(MD.Box, M.dark_joint, Vector(-62, 0, 30), nil, Vector(52, 96, 70), T)
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cylinder, M.dark_joint, Vector(132, s * 25, 24), AZ(1, 0, 0), Vector(15, 15, 172), T)
        P(MD.Cylinder, M.eye_lens, Vector(222, s * 25, 24), AZ(1, 0, 0), Vector(10, 10, 30), T)
        local tip = P(MD.Sphere, M.glow_orange, Vector(240, s * 25, 24), nil, Vector(17, 17, 17), T)
        addPulse(ent, tip, 1)
    end
    P(MD.Box, M.white_dark, Vector(-48, 70, 12), nil, Vector(92, 46, 62), T)
    for i = 1, 3 do
        P(MD.Sphere, M.gold, Vector(-78, 70, -6 + i * 14), nil, Vector(15, 15, 15), T)
    end
    local sensor = P(MD.Sphere, M.glow_red, Vector(56, 0, 66), nil, Vector(21, 21, 21), T)
    addPulse(ent, sensor, 1)
    P(MD.Cylinder, M.dark_joint, Vector(-48, 0, 98), nil, Vector(6, 6, 124), T)
    P(MD.Sphere, M.glow_green, Vector(-48, 0, 164), nil, Vector(11, 11, 11), T)

    -- задние сопла-двигатели, фары у двери, перископ и боковые сенсоры
    for _, sd in ipairs({ -1, 0, 1 }) do
        P(MD.Cone, M.white_dark, Vector(-192, sd * 72, -88), AZ(-1, sd * 0.12, -0.32), Vector(56, 56, 115))
    end
    for _, sd in ipairs({ -1, 1 }) do
        local hl = P(MD.Sphere, M.glow_orange, Vector(186, sd * 122, 64), nil, Vector(20, 20, 20))
        addPulse(ent, hl, 0)
        P(MD.Sphere, M.white_dark, Vector(-42, sd * 166, 84), nil, Vector(56, 56, 56))
        P(MD.Sphere, M.glow_red, Vector(-42, sd * 192, 84), nil, Vector(20, 20, 20))
    end
    P(MD.Cylinder, M.white_dark, Vector(148, 0, 178), nil, Vector(21, 21, 72))
    P(MD.Sphere, M.glow_green, Vector(148, 0, 218), nil, Vector(18, 18, 18))

    -- функциональная клешня снизу спереди
    addFuncTentacle(ent, def.Tentacle.Anchor, Vector(62, 26, -215), M.white_dark, 23, M.dark_joint, 50)
end

------------------------------------------------------------------------
-- 4) КРАСНЫЙ ТРЕНОЖНИК
------------------------------------------------------------------------
local function buildRed(ent, def)
    local M, MD = WOTW.Mats, WOTW.Models
    local function P(model, mat, pos, ang, size, groupOrShadow, shadowArg)
        -- 6-й аргумент: группа ("turret1"...) или булево "тень" для корпуса
        local group, shadow = "body", false
        if type(groupOrShadow) == "string" then
            group = groupOrShadow
            shadow = shadowArg or false
        elseif groupOrShadow then
            shadow = true
        end
        return WOTW.RigPart(ent, model, mat, pos, ang, size, group, shadow)
    end

    -- яйцевидный глянцевый корпус
    P(MD.Sphere, M.red_gloss, Vector(0, 0, 0), nil, Vector(368, 312, 288), "body", true)
    P(MD.Sphere, M.red_dark, Vector(0, 0, -132), nil, Vector(262, 242, 142))

    -- золотая полоса и тёмная полоса под ней (как на фото 1953 года)
    for k = 1, 18 do
        local ang = math.rad((k - 1) * 20)
        local x, y = math.cos(ang) * 186, math.sin(ang) * 161
        P(MD.Box, M.gold, Vector(x, y, 44), A(0, -math.deg(ang) + 90, 0), Vector(44, 13, 17))
        local ang2 = ang + math.rad(10)
        P(MD.Box, M.dark_joint, Vector(math.cos(ang2) * 188, math.sin(ang2) * 163, 20), A(0, -math.deg(ang2) + 90, 0), Vector(40, 11, 11))
    end

    -- носовая тарелка и кольцо пушки
    P(MD.Sphere, M.red_dark, Vector(168, 0, 0), nil, Vector(82, 224, 214))
    P(MD.Cylinder, M.dark_joint, Vector(192, 0, 0), AZ(1, 0, 0), Vector(174, 174, 38))
    for i = 1, 4 do
        local ang = math.rad(i * 90 + 45)
        P(MD.Box, M.red_dark, Vector(186, math.cos(ang) * 96, math.sin(ang) * 96), A(math.deg(ang), 0, 0), Vector(36, 34, 58))
    end

    -- верхняя надстройка, задний блок, выхлопы
    P(MD.Box, M.red_dark, Vector(-32, 0, 152), nil, Vector(224, 82, 42))
    P(MD.Box, M.red_dark, Vector(-188, 0, 22), nil, Vector(92, 184, 154))
    for _, s in ipairs({ -1, 0, 1 }) do
        P(MD.Cylinder, M.dark_joint, Vector(-238, s * 52, 22), nil, Vector(25, 25, 112))
    end
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cone, M.dark_joint, Vector(-262, s * 72, 84), AZ(-1, 0, 0.25), Vector(52, 52, 92))
    end

    -- боковые трубы и стойки
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cylinder, M.white_dark, Vector(-16, s * 152, -34), AZ(1, 0, 0), Vector(27, 27, 246))
        P(MD.Cylinder, M.red_dark, Vector(116, s * 148, -92), AZ(0.5, s * 0.18, -0.85), Vector(23, 23, 165))
        P(MD.Box, M.red_dark, Vector(-96, s * 140, 52), A(0, s * 6, 0), Vector(120, 40, 74))
    end

    -- заклёпки над золотой полосой
    for k = 1, 12 do
        local ang = math.rad(k * 30 + 15)
        P(MD.Sphere, M.gold, Vector(math.cos(ang) * 182, math.sin(ang) * 158, 68), nil, Vector(11, 11, 11))
    end

    -- подбрюшный сенсор
    local sens = P(MD.Sphere, M.glow_orange, Vector(64, 0, -196), nil, Vector(28, 28, 28))
    addPulse(ent, sens, 0)

    -- киль под корпусом и задние стабилизаторы
    P(MD.Box, M.red_dark, Vector(-8, 0, -208), A(-5, 0, 0), Vector(265, 26, 72))
    for _, sd in ipairs({ -1, 1 }) do
        P(MD.Cone, M.red_dark, Vector(-228, sd * 118, 96), AZ(-0.72, sd * 0.68, 0.42), Vector(48, 48, 140))
    end

    -- шарниры ног
    for _, ld in ipairs(def.Legs) do
        P(MD.Sphere, M.red_dark, Vector(ld.Hip.x, ld.Hip.y, ld.Hip.z + 18), nil, Vector(122, 122, 122))
        P(MD.Cylinder, M.dark_joint, Vector(ld.Hip.x, ld.Hip.y, ld.Hip.z + 18), AZ(0, 1, 0), Vector(36, 36, 140))
    end

    ---- Турель 1: носовая тепловая пушка ----
    local C = "turret1"
    P(MD.Cylinder, M.red_dark, Vector(18, 0, 0), AZ(1, 0, 0), Vector(112, 112, 92), C)
    P(MD.Sphere, M.red_gloss, Vector(78, 0, 0), nil, Vector(134, 124, 124), C, true)
    P(MD.Cylinder, M.dark_joint, Vector(195, 0, 0), AZ(1, 0, 0), Vector(35, 35, 214), C)
    P(MD.Cylinder, M.gold, Vector(142, 0, 0), AZ(1, 0, 0), Vector(50, 50, 27), C)
    P(MD.Cylinder, M.red_dark, Vector(252, 0, 0), AZ(1, 0, 0), Vector(47, 47, 25), C)
    P(MD.Cylinder, M.gold, Vector(102, 0, 0), AZ(1, 0, 0), Vector(52, 52, 24), C)
    P(MD.Cylinder, M.dark_joint, Vector(218, 0, 0), AZ(1, 0, 0), Vector(49, 49, 22), C)
    local m1 = P(MD.Sphere, M.glow_orange, Vector(308, 0, 0), nil, Vector(36, 36, 36), C)
    addPulse(ent, m1, 1)
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Cylinder, M.dark_joint, Vector(150, s * 54, -30), AZ(1, 0, 0), Vector(17, 17, 124), C)
        local tip = P(MD.Sphere, M.glow_orange, Vector(216, s * 54, -30), nil, Vector(17, 17, 17), C)
        addPulse(ent, tip, 1)
    end

    ---- Турель 2: верхняя вращающаяся башня с лучом ----
    local T = "turret2"
    P(MD.Sphere, M.red_dark, Vector(0, 0, 16), nil, Vector(154, 154, 88), T, true)
    P(MD.Box, M.red_gloss, Vector(-58, 0, 26), nil, Vector(56, 104, 72), T)
    P(MD.Cylinder, M.dark_joint, Vector(112, 0, 12), AZ(1, 0, 0), Vector(21, 21, 154), T)
    P(MD.Cylinder, M.gold, Vector(168, 0, 12), AZ(1, 0, 0), Vector(32, 32, 24), T)
    local m2 = P(MD.Sphere, M.glow_orange, Vector(196, 0, 12), nil, Vector(26, 26, 26), T)
    addPulse(ent, m2, 2)
    for _, s in ipairs({ -1, 1 }) do
        P(MD.Box, M.dark_joint, Vector(-20, s * 72, 8), nil, Vector(96, 34, 58), T)
        local sen = P(MD.Sphere, M.glow_red, Vector(48, s * 40, 54), nil, Vector(18, 18, 18), T)
        addPulse(ent, sen, 2)
        -- ракетные кассеты по бокам башни
        P(MD.Box, M.red_gloss, Vector(-14, s * 98, 30), nil, Vector(125, 38, 40), T)
        for ri = 1, 2 do
            P(MD.Cylinder, M.dark_joint, Vector(56, s * 98 + (ri - 1.5) * 20, 30), AZ(1, 0, 0), Vector(15, 15, 34), T)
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
