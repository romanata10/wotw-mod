-- wotw/definitions.lua
-- Общие определения всех треножников "Войны миров".
-- Координаты локальные: X = вперёд, Y = влево, Z = вверх (стандарт Source).
-- home  - "домашняя" точка стопы относительно центра корпуса (куда нога стремится)
-- hip   - точка крепления ноги на корпусе
-- pole  - направление изгиба колена (куда смотрит "коленная чашечка")
if WOTW and WOTW.Defs then return end
WOTW = WOTW or {}

local function V(x, y, z) return Vector(x, y, z) end

WOTW.Defs = {

    ------------------------------------------------------------------------
    -- 1) WALKER - шестиногое ходящее орудие из фильма 2005 года.
    --    Крабоподобный робот: 3 ноги с каждой стороны, один зелёный глаз
    --    спереди, из которого бьёт тепловой луч.
    ------------------------------------------------------------------------
    walker = {
        TypeName      = "walker",
        PrintName     = "Ходун (Walker)",
        Health        = 6000,
        Speed         = 105,
        Accel         = 70,
        TurnRate      = 26,          -- град/сек разворота корпуса
        VertSpeed     = 260,
        AggroRangeMul = 1.0,
        StopDist      = 850,
        MaxStride     = 175,         -- на таком смещении от дома нога шагает
        StepSpeed     = 420,
        MaxStepHeight = 200,
        AnkleH        = 24,
        SegKind       = "sphere",    -- визуал сегментов ног
        UpperR        = 27,
        LowerR        = 19,
        UpperLen      = 262,
        LowerLen      = 288,
        Radius        = 270,
        BottomDrop    = 165,
        TopUp         = 180,
        GaitGroups    = { {1, 4, 5}, {2, 3, 6} },  -- насекомый треножный шаг
        Legs = {
            -- LF
            { Hip = V(150,  175, -40), Home = V( 340,  310, -435), Pole = V( 0.35,  1, 0.45) },
            -- RF
            { Hip = V(150, -175, -40), Home = V( 340, -310, -435), Pole = V( 0.35, -1, 0.45) },
            -- LM
            { Hip = V(  0,  215, -50), Home = V(  20,  400, -465), Pole = V( 0,     1, 0.5)  },
            -- RM
            { Hip = V(  0, -215, -50), Home = V(  20, -400, -465), Pole = V( 0,    -1, 0.5)  },
            -- LR
            { Hip = V(-160, 175, -40), Home = V(-340,  310, -435), Pole = V(-0.35,  1, 0.45) },
            -- RR
            { Hip = V(-160,-175, -40), Home = V(-340, -310, -435), Pole = V(-0.35, -1, 0.45) },
        },
        Turrets = {
            { -- зелёный глаз
                Kind = "heatray", Offset = V(245, 0, -55), Muzzle = V(98, 0, -17),
                YawLimit = 38, PitchMin = -32, PitchMax = 38, TurnSpeed = 42,
                DPS = 360, Range = 2700, ChargeTime = 0.7, FireTime = 1.5, Cooldown = 1.8,
            },
        },
        Tentacle = nil,
        Stomp = { Range = 520, Radius = 370, Damage = 150, Cooldown = 11 },
        FrontArmor = 0.35,           -- лобовая броня режет входящий урон
    },

    ------------------------------------------------------------------------
    -- 2) GOLIATH - биомеханический треножник из "War of the Worlds: Goliath".
    --    Белый с красным, очень длинные ноги, два тепловых луча
    --    (мощный турельный + слабый из головы) и щупальце, которое
    --    хватает жертву и швыряет об стены и пол.
    ------------------------------------------------------------------------
    goliath = {
        TypeName      = "goliath",
        PrintName     = "Голиаф (Goliath)",
        Health        = 6800,
        Speed         = 155,
        Accel         = 110,
        TurnRate      = 36,
        VertSpeed     = 320,
        AggroRangeMul = 1.05,
        StopDist      = 950,
        MaxStride     = 160,
        StepSpeed     = 560,
        MaxStepHeight = 190,
        AnkleH        = 30,
        SegKind       = "sphere",
        UpperR        = 21,
        LowerR        = 15,
        UpperLen      = 372,
        LowerLen      = 398,
        Radius        = 200,
        BottomDrop    = 175,
        TopUp         = 240,
        GaitGroups    = { {1}, {2}, {3} },
        Legs = {
            { Hip = V( 95,  125, -60), Home = V( 265,  335, -655), Pole = V( 0.45,  0.9, 0.35) },
            { Hip = V( 95, -125, -60), Home = V( 265, -335, -655), Pole = V( 0.45, -0.9, 0.35) },
            { Hip = V(-125,     0, -60), Home = V(-285,     0, -685), Pole = V(-0.8,  0,   0.5)  },
        },
        Turrets = {
            { -- главная пушка на груди - МОЩНЫЙ луч
                Kind = "heatray", Offset = V(150, 0, -35), Muzzle = V(135, 0, 0),
                YawLimit = 155, PitchMin = -35, PitchMax = 48, TurnSpeed = 75,
                DPS = 540, Range = 2900, ChargeTime = 0.6, FireTime = 1.7, Cooldown = 2.0,
            },
            { -- голова - слабый луч
                Kind = "heatray", Offset = V(170, 0, 155), Muzzle = V(120, 0, -5),
                YawLimit = 180, PitchMin = -42, PitchMax = 52, TurnSpeed = 95,
                DPS = 200, Range = 2400, ChargeTime = 0.4, FireTime = 2.3, Cooldown = 1.2,
            },
        },
        Tentacle = {
            Anchor = V(105, -95, -145), Range = 920, Cooldown = 8,
            Mode = "throw",   -- хватает и швыряет
        },
        Regen = 6,           -- ед/сек после 10 сек без урона (био-корпус)
    },

    ------------------------------------------------------------------------
    -- 3) WHITE - серебристый треножник с яйцевидным корпусом.
    --    Теплового луча НЕТ. Вращающаяся башня с пулемётом + щупальце
    --    с клешнёй снизу: уносит игрока в кабину и обращает его
    --    в раба-НПС с собственным скином и тепловой пушкой.
    ------------------------------------------------------------------------
    white = {
        TypeName      = "white",
        PrintName     = "Белый треножник (White)",
        Health        = 3900,
        Speed         = 190,
        Accel         = 150,
        TurnRate      = 62,
        VertSpeed     = 300,
        AggroRangeMul = 0.9,
        StopDist      = 780,
        ClawApproachDist = 370,
        MaxStride     = 115,
        StepSpeed     = 650,
        MaxStepHeight = 150,
        AnkleH        = 22,
        SegKind       = "cylinder",  -- телескопические металлические ноги
        UpperR        = 27,
        LowerR        = 18,
        UpperLen      = 245,
        LowerLen      = 252,
        Radius        = 185,
        BottomDrop    = 155,
        TopUp         = 200,
        GaitGroups    = { {1}, {2}, {3} },
        Legs = {
            { Hip = V(105,  115, -70), Home = V(285,  330, -405), Pole = V( 0.4,  0.9, 0.4) },
            { Hip = V(105, -115, -70), Home = V(285, -330, -405), Pole = V( 0.4, -0.9, 0.4) },
            { Hip = V(-115,     0, -70), Home = V(-305,     0, -430), Pole = V(-0.75, 0,   0.5) },
        },
        Turrets = {
            { -- вращающаяся пулемётная башня
                Kind = "mg", Offset = V(-75, 0, 160), Muzzle = V(155, 0, 8),
                YawLimit = 180, PitchMin = -48, PitchMax = 62, TurnSpeed = 150,
                DPS = 150, Range = 1800, BurstRate = 11, BulletDamage = 14,
            },
        },
        Tentacle = {
            Anchor = V(95, 0, -150), Range = 560, Cooldown = 6,
            Mode = "convert",        -- хватает и обращает в раба
            Hatch = V(0, 0, -165),   -- люк кабины под корпусом
        },
    },

    ------------------------------------------------------------------------
    -- 4) RED - красный треножник. Два тепловых луча (носовая пушка +
    --    верхняя башня), вращающаяся башня, но щупальца с клешнёй нет.
    ------------------------------------------------------------------------
    red = {
        TypeName      = "red",
        PrintName     = "Красный треножник (Red)",
        Health        = 4900,
        Speed         = 155,
        Accel         = 130,
        TurnRate      = 48,
        VertSpeed     = 300,
        AggroRangeMul = 1.0,
        StopDist      = 900,
        MaxStride     = 130,
        StepSpeed     = 620,
        MaxStepHeight = 160,
        AnkleH        = 24,
        SegKind       = "cylinder",
        UpperR        = 22,
        LowerR        = 15,
        UpperLen      = 290,
        LowerLen      = 298,
        Radius        = 190,
        BottomDrop    = 165,
        TopUp         = 215,
        GaitGroups    = { {1}, {2}, {3} },
        Legs = {
            { Hip = V(110,  120, -70), Home = V(335,  385, -455), Pole = V( 0.4,  0.9, 0.4) },
            { Hip = V(110, -120, -70), Home = V(335, -385, -455), Pole = V( 0.4, -0.9, 0.4) },
            { Hip = V(-120,     0, -70), Home = V(-370,     0, -490), Pole = V(-0.75, 0,   0.5) },
        },
        Turrets = {
            { -- носовая тепловая пушка - САМЫЙ мощный луч, короткими залпами
                Kind = "heatray", Offset = V(195, 0, -5), Muzzle = V(185, 0, 0),
                YawLimit = 78, PitchMin = -32, PitchMax = 38, TurnSpeed = 52,
                DPS = 700, Range = 2800, ChargeTime = 0.9, FireTime = 1.1, Cooldown = 2.2,
            },
            { -- верхняя вращающаяся башня - второй луч, слабее, дольше держит
                Kind = "heatray", Offset = V(-55, 0, 170), Muzzle = V(140, 0, 0),
                YawLimit = 180, PitchMin = -45, PitchMax = 55, TurnSpeed = 115,
                DPS = 230, Range = 2400, ChargeTime = 0.4, FireTime = 2.5, Cooldown = 1.0,
            },
        },
        Tentacle = nil,
    },
}
