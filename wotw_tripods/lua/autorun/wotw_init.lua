-- wotw_init.lua
-- War of the Worlds: Tripods для Garry's Mod.
-- Загрузка общих модулей, консольные переменные, серверные утилиты.
WOTW = WOTW or {}
WOTW.VERSION = "v10"

if SERVER then
    AddCSLuaFile("wotw/definitions.lua")
    AddCSLuaFile("wotw/ik.lua")
    AddCSLuaFile("wotw/rigs_client.lua")
    AddCSLuaFile("wotw/builders_client.lua")
end

include("wotw/definitions.lua")
include("wotw/ik.lua")

------------------------------------------------------------------------
-- Регистрация во вкладке NPC меню спавна (SpawnMenu -> NPCs)
------------------------------------------------------------------------
if list then
    local npcEntries = {
        { Class = "wotw_walker",  Name = "Ходун (Walker)",        Model = "models/props_combine/combine_mine01.mdl" },
        { Class = "wotw_goliath", Name = "Голиаф (Goliath)",      Model = "models/props_junk/watermelon01.mdl" },
        { Class = "wotw_white",   Name = "Белый треножник",       Model = "models/props_junk/watermelon01.mdl" },
        { Class = "wotw_red",     Name = "Красный треножник",     Model = "models/props_junk/watermelon01.mdl" },
    }
    for _, e in ipairs(npcEntries) do
        list.Set("NPC", e.Class, {
            Name = e.Name,
            Class = e.Class,
            Model = e.Model,
            Category = "War of the Worlds",
        })
    end
end

------------------------------------------------------------------------
-- Консольные переменные
------------------------------------------------------------------------
if SERVER then
    local function CV(name, def, help)
        CreateConVar(name, def, { FCVAR_ARCHIVE, FCVAR_REPLICATED }, help)
    end
    CV("wotw_max_tripods", "6", "Максимум треножников одновременно (0 = без лимита)")
    CV("wotw_aggro_range", "2300", "Радиус захвата цели треножниками")
    CV("wotw_damage_scale", "1", "Множитель урона треножников")
    CV("wotw_tripod_vs_tripod", "0", "Треножники атакуют друг друга (1 = да)")
    CV("wotw_convert_players", "1", "Белый треножник обращает игроков в рабов (1 = да)")
    CV("wotw_grab_players", "1", "Голиаф хватает игроков щупальцем (1 = да)")
    CV("wotw_passive", "0", "Треножники только ходят, не атакуют (1 = да)")
    CV("wotw_slave_cap", "6", "Максимум рабов у одного белого треножника")
    CV("wotw_debug_ik", "0", "Показать отладку процедурных ног (линии бедро-колено-стопа)")
end

if SERVER then
    -- На гейммодах без Sandbox конваров sbox_max* может не существовать:
    -- при отсутствующем конваре Sandbox считает лимит равным 0 и блокирует любой спавн.
    if not GetConVar("sbox_maxnpcs") then
        CreateConVar("sbox_maxnpcs", "50", { FCVAR_ARCHIVE, FCVAR_REPLICATED }, "Максимум NPC одного игрока")
    end
    if not GetConVar("sbox_maxsents") then
        CreateConVar("sbox_maxsents", "256", { FCVAR_ARCHIVE, FCVAR_REPLICATED }, "Максимум сущностей одного игрока")
    end
    print("[War of the Worlds Tripods] версия " .. WOTW.VERSION .. " загружена. Треножники: вкладка NPCs -> War of the Worlds.")
    -- Приветствие в чат при входе: по нему сразу видно, какая версия мода запущена
    hook.Add("PlayerInitialSpawn", "WOTW.Greet", function(ply)
        ply:ChatPrint("[War of the Worlds Tripods] версия мода: " .. WOTW.VERSION .. ". Треножники: вкладка NPCs -> War of the Worlds.")
    end)
end

function WOTW.CVar(name, def)
    local c = GetConVar(name)
    if c then return c:GetFloat() end
    return def
end

function WOTW.CVarInt(name, def)
    return math.floor(WOTW.CVar(name, def) + 0.5)
end

------------------------------------------------------------------------
-- Серверные утилиты
------------------------------------------------------------------------
if SERVER then
    local soundCache = {}

    --- Выбрать первый существующий звук из списка (пути - относительно sound/)
    function WOTW.PickSound(list)
        local key = table.concat(list, "|")
        if soundCache[key] then return soundCache[key] end
        local picked = list[1]
        for _, p in ipairs(list) do
            if file.Exists("sound/" .. p, "GAME") then
                picked = p
                break
            end
        end
        soundCache[key] = picked
        return picked
    end

    function WOTW.PlayAt(ent, list, level, pitch)
        if not IsValid(ent) then return end
        local s = WOTW.PickSound(list)
        ent:EmitSound(s, level or 80, pitch or 100, 1, CHAN_STATIC)
    end

    --- Нанести урон сущности с полной информацией
    function WOTW.DamageEnt(victim, attacker, amount, dmgType, hitPos, forceDir, forceAmt)
        if not IsValid(victim) or amount <= 0 then return end
        local dmg = DamageInfo()
        dmg:SetDamage(amount)
        dmg:SetDamageType(dmgType or DMG_GENERIC)
        if attacker and IsValid(attacker) then
            dmg:SetAttacker(attacker)
            dmg:SetInflictor(attacker)
        end
        if hitPos then dmg:SetDamagePosition(hitPos) end
        if forceDir then
            dmg:SetDamageForce(forceDir * (forceAmt or 100))
        end
        victim:TakeDamageInfo(dmg)
    end

    --- Проверка: жива ли и активна сущность-цель
    function WOTW.IsAliveEnt(ent)
        if not IsValid(ent) then return false end
        if ent:IsPlayer() then return ent:Alive() end
        if ent:IsNPC() or ent.WOTWIsTripod or ent.WOTWIsSlave then
            return ent:Health() > 0
        end
        return ent:GetClass() ~= "worldspawn"
    end

    --- Враждебна ли сущность треножнику master
    function WOTW.IsHostileToTripod(ent, master)
        if not IsValid(ent) or ent == master then return false end
        if ent.WOTWGrabbedBy == master then return false end
        if ent.WOTWIsSlave and ent.WOTVMaster == master then return false end
        if ent:IsPlayer() then
            if not ent:Alive() then return false end
            if ent:Team() == TEAM_SPECTATOR then return false end
            return true
        end
        if ent.WOTWIsTripod then
            return WOTW.CVarInt("wotw_tripod_vs_tripod", 0) >= 1
        end
        if ent.WOTWIsSlave then
            -- раб чужого хозяина враждебен
            return ent.WOTVMaster ~= master
        end
        if ent:IsNPC() then
            -- дружелюбные NPC (например resistance) тоже являются врагами
            -- инопланетян; нейтральные тоже годятся как цели
            return true
        end
        if ent:IsVehicle() and IsValid(ent:GetDriver()) then
            return ent:GetDriver():IsPlayer()
        end
        return false
    end

    --- Точка прицеливания в сущность
    function WOTW.AimPoint(ent)
        if not IsValid(ent) then return Vector(0, 0, 0) end
        if ent:IsPlayer() or ent:IsNPC() or ent.WOTWIsSlave then
            local mins, maxs = ent:GetCollisionBounds()
            return ent:GetPos() + Vector(0, 0, (mins.z + maxs.z) * 0.5 + 10)
        end
        if ent:IsVehicle() then
            return ent:GetPos() + Vector(0, 0, 40)
        end
        return ent:GetPos() + Vector(0, 0, 40)
    end

    --- Живой персонаж (игрок/NPC/треножник/раб), а не поверхность/проп
    function WOTW.IsCharacterEnt(ent)
        if not IsValid(ent) then return false end
        return ent:IsPlayer() or ent:IsNPC() or ent.WOTWIsTripod or ent.WOTWIsSlave or false
    end

    --- Горящий след теплового луча на поверхности: живёт 5 секунд,
    --- жжёт всех, кто стоит в нём. Луч, который ведёт по земле, оставляет
    --- за собой дорожку таких пятен.
    local burnCap = 90
    function WOTW.SpawnBurnPatch(pos, normal, radius, dps, attacker)
        if not pos then return nil end
        local existing = ents.FindByClass("wotw_burn")
        if #existing >= burnCap then
            local oldest = existing[1]
            if IsValid(oldest) then oldest:Remove() end
        end
        local ent = ents.Create("wotw_burn")
        if not IsValid(ent) then return nil end
        ent.BurnRadius = radius or 80
        ent.BurnDPS = dps or 80
        ent.BurnAttacker = attacker
        ent.BurnNormal = normal and Vector(normal) or Vector(0, 0, 1)
        ent:SetPos(pos)
        ent:Spawn()
        ent:Activate()
        return ent
    end

    --- Спавн треножника перед игроком (консольные команды wotw_spawn_*)
    local function spawnTripod(ply, class)
        if not IsValid(ply) or not ply:IsPlayer() then return end
        if not ply:IsAdmin() and ply.WOTWNextSpawn and ply.WOTWNextSpawn > CurTime() then return end
        ply.WOTWNextSpawn = CurTime() + 1
        local tr = util.TraceLine({
            start = ply:EyePos(),
            endpos = ply:EyePos() + ply:GetAimVector() * 600,
            mask = MASK_SOLID,
            filter = ply,
        })
        local pos = tr.HitPos + Vector(0, 0, 50)
        local maxT = WOTW.CVarInt("wotw_max_tripods", 6)
        if maxT > 0 and WOTW.CountTripods and WOTW.CountTripods() >= maxT then
            WOTW.NotifyTripodLimit(ply)
            return
        end
        local ent = ents.Create(class)
        if not IsValid(ent) then return end
        ent:SetPos(pos)
        ent:SetAngles(Angle(0, ply:EyeAngles().y, 0))
        ent:Spawn()
        ent:Activate()
        ply.WOTWLastTripod = ent
    end

    concommand.Add("wotw_spawn_walker", function(ply) spawnTripod(ply, "wotw_walker") end)
    concommand.Add("wotw_spawn_goliath", function(ply) spawnTripod(ply, "wotw_goliath") end)
    concommand.Add("wotw_spawn_white", function(ply) spawnTripod(ply, "wotw_white") end)
    concommand.Add("wotw_spawn_red", function(ply) spawnTripod(ply, "wotw_red") end)

    --- Треножники не должны занимать общий лимит Sandbox: sbox_maxnpcs по умолчанию
    --- всего 10, а мёртвый треножник ещё 7 секунд числится в счётчике игрока.
    --- Хуком PlayerCheckLimit вычитаем свои сущности из счётчика.
    local function countPlayerTripods(ply, countType)
        local n = 0
        for _, t in ipairs(ents.GetAll()) do
            if IsValid(t) and WOTW.IsTripodClass and WOTW.IsTripodClass(t:GetClass())
                and t:GetCreator() == ply and t.WOTWCountType == countType then
                n = n + 1
            end
        end
        return n
    end

    hook.Add("PlayerCheckLimit", "WOTW.TripodSandboxExempt", function(ply, str, count, limit)
        if str ~= "npcs" and str ~= "sents" then return nil end
        if limit < 0 then return nil end
        local ct = countPlayerTripods(ply, str)
        if ct > 0 and ((count - ct) < limit or ct >= count) then return true end
        return nil
    end)

    --- Метка, в какой Sandbox-счётчик попала сущность + наш лимит с сообщением
    local function tripodSpawnedHandler(countType)
        return function(ply, ent)
            if not IsValid(ent) then return end
            if not (WOTW.IsTripodClass and WOTW.IsTripodClass(ent:GetClass())) then return end
            ent.WOTWCountType = countType
            local maxT = WOTW.CVarInt("wotw_max_tripods", 6)
            if maxT > 0 and WOTW.CountTripods and WOTW.CountTripods() > maxT then
                ent:Remove()
                WOTW.NotifyTripodLimit(ply)
            end
        end
    end
    hook.Add("PlayerSpawnedNPC", "WOTW.TripodSpawnedNPC", tripodSpawnedHandler("npcs"))
    hook.Add("PlayerSpawnedSENT", "WOTW.TripodSpawnedSENT", tripodSpawnedHandler("sents"))

    --- Освободить всех рабов указанного (или последнего) белого треножника:
    --- раб просто погибает, игрок при этом возрождается обычным порядком.
    concommand.Add("wotw_free_slaves", function(ply)
        if not IsValid(ply) or not ply:IsPlayer() then return end
        local master = ply.WOTWLastTripod
        local freed = 0
        for _, s in ipairs(ents.FindByClass("wotw_slave")) do
            if not IsValid(master) or s.WOTVMaster == master then
                s.WOTVMaster = nil
                if s:Health() > 0 then
                    WOTW.DamageEnt(s, ply, 99999, DMG_GENERIC, s:GetPos())
                end
                freed = freed + 1
            end
        end
        ply:ChatPrint("[War of the Worlds] Освобождено рабов: " .. freed)
    end)
end

if CLIENT then
    include("wotw/rigs_client.lua")
end
