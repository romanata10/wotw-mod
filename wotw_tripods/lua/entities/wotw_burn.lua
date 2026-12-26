-- wotw_burn.lua
-- Горящий след теплового луча: обугленное пятно с огнём на поверхности,
-- живёт 5 секунд и жжёт всех стоящих в нём. Создаётся WOTW.SpawnBurnPatch
-- при попадании луча в землю/стену/проп.
ENT.Base = "base_entity"
ENT.Type = "animate"
ENT.PrintName = "Горящий след луча"
ENT.Category = "War of the Worlds"
ENT.Spawnable = false
ENT.AdminOnly = false
ENT.Model = "models/props_junk/popcan001a.mdl"

local LIFE = 5

local scorchMat, glowMat, coneGlowMat
if CLIENT then
    scorchMat = CreateMaterial("wotw_burn_scorch", "VertexLitGeneric", {
        ["$color"] = "22 19 17",
        ["$basetexture"] = "phoenix_storms/metal2",
        ["$model"] = "1",
    })
    glowMat = CreateMaterial("wotw_burn_glow", "UnlitGeneric", {
        ["$color"] = "255 110 30",
        ["$additive"] = "1",
        ["$translucent"] = "1",
    })
    coneGlowMat = CreateMaterial("wotw_burn_hdr", "UnlitGeneric", {
        ["$color"] = "255 190 80",
        ["$additive"] = "1",
        ["$translucent"] = "1",
    })
end

function ENT:Initialize()
    local radius = self.BurnRadius or 80
    local normal = self.BurnNormal or Vector(0, 0, 1)
    local birth = CurTime()
    self.Birth = birth
    self.EndT = birth + LIFE
    self.NextDamageT = 0

    self:SetNW2Float("wotw_burn_birth", birth)
    self:SetNW2Vector("wotw_burn_normal", Vector(normal))
    self:SetNW2Float("wotw_burn_radius", radius)

    if CLIENT then
        self:SetNoDraw(true)
        local MD = WOTW and WOTW.Models
        local cylModel = (MD and MD.Cylinder) or "models/props_c17/canister001a.mdl"
        local bounds = WOTW and WOTW.ModelSize and WOTW.ModelSize(cylModel) or Vector(12, 12, 24)
        local pos = self:GetPos()
        local ang = WOTW and WOTW.AngleAlignZ and WOTW.AngleAlignZ(normal) or Angle(0, 0, 0)

        local function disc(mat, diam, thick, off)
            local part = ClientsideModel(cylModel)
            if not IsValid(part) then return nil end
            part:SetMaterial(mat)
            part:DrawShadow(false)
            part:SetPos(pos + normal * off)
            part:SetAngles(ang)
            part:SetScale(Vector(diam / bounds.x, diam / bounds.y, thick / bounds.z))
            return { Part = part, Bounds = bounds, Diam = diam, Thick = thick, Off = off }
        end

        self.BurnScorch = disc(scorchMat, radius * 2, 5, 2.5)
        self.BurnGlow = disc(glowMat, radius * 1.7, 4, 6)
        self.BurnCore = disc(coneGlowMat, radius * 0.9, 3, 8)
        self.BurnNormalC = Vector(normal)
        self.BurnRadiusC = radius

        local light = DynamicLight(self:EntIndex())
        if light then
            light.pos = pos + normal * 26
            light.r = 255
            light.g = math.random(95, 135)
            light.b = 35
            light.brightness = 2.4
            light.Decay = 600
            light.Size = radius * 3.4
            light.DieTime = birth + LIFE
            self.BurnLight = light
        end
        self.NextFlameT = 0
        return
    end

    self:SetSolid(SOLID_NONE)
    self:SetMoveType(MOVETYPE_NONE)
    self:SetCollisionBounds(Vector(-4, -4, -4), Vector(4, 4, 4))
end

function ENT:Think()
    local ct = CurTime()
    if ct >= self.EndT then
        self:Remove()
        return true
    end

    if CLIENT then
        local age = ct - (self.Birth or ct)
        local remain = math.Clamp(1 - age / LIFE, 0, 1)
        local normal = self.BurnNormalC or Vector(0, 0, 1)
        local pos = self:GetPos()
        local ang = WOTW and WOTW.AngleAlignZ and WOTW.AngleAlignZ(normal) or Angle(0, 0, 0)

        local function updateDisc(entry, diamMul, thickMul)
            if entry and IsValid(entry.Part) then
                local b = entry.Bounds
                local d = entry.Diam * diamMul
                entry.Part:SetPos(pos + normal * entry.Off)
                entry.Part:SetAngles(ang)
                entry.Part:SetScale(Vector(d / b.x, d / b.y, (entry.Thick * thickMul) / b.z))
                if remain <= 0.001 then entry.Part:SetNoDraw(true) end
            end
        end

        -- обугливание растёт, свечение и ядро остывают и съёживаются
        updateDisc(self.BurnScorch, 1 + age * 0.05, 1)
        updateDisc(self.BurnGlow, 0.55 + remain * 0.55, 0.4 + remain * 0.6)
        updateDisc(self.BurnCore, 0.25 + remain * 0.75, 0.3 + remain * 0.7)

        if self.BurnLight then
            self.BurnLight.brightness = (1.4 + remain * 1.4) * (0.85 + math.random() * 0.3)
        end

        if ct >= (self.NextFlameT or 0) then
            self.NextFlameT = ct + math.Rand(0.08, 0.22)
            local r = self.BurnRadiusC or 80
            local off = Vector(math.random(-r, r) * 0.7, math.random(-r, r) * 0.7, 0)
            if math.abs(normal.z) < 0.5 then
                off = Vector(normal.x * 10, math.random(-r, r) * 0.6, math.random(-r, r) * 0.6)
            end
            local em = ParticleEmitter(pos + off + normal * 6)
            if em then
                local p = em:Add("effects/fire_cloud1", pos + off + normal * 6)
                if p then
                    p:SetVelocity(normal * math.random(90, 190) + Vector(math.random(-30, 30), math.random(-30, 30), math.random(-15, 15)))
                    p:SetDieTime(math.Rand(0.35, 0.8))
                    p:SetStartSize(math.random(16, 34) * (0.4 + remain * 0.6))
                    p:SetEndSize(4)
                    p:SetColor(255, math.random(95, 160), 32)
                    p:SetGravity(Vector(0, 0, 160))
                    p:SetAirResistance(70)
                end
                if remain < 0.6 and math.random() < 0.5 then
                    local s = em:Add("particle/smokesprites_0001", pos + off + normal * 16)
                    if s then
                        s:SetVelocity(normal * 130 + Vector(0, 0, 60))
                        s:SetDieTime(math.Rand(0.8, 1.5))
                        s:SetStartSize(18)
                        s:SetEndSize(55)
                        s:SetColor(50, 48, 48)
                        s:SetGravity(Vector(0, 0, 80))
                    end
                end
                em:Finish()
            end
        end
        return true
    end

    -- сервер: урон всем, кто стоит в пятне
    if ct >= (self.NextDamageT or 0) then
        local tick = 0.18
        self.NextDamageT = ct + tick
        local radius = self.BurnRadius or 80
        local dps = self.BurnDPS or 80
        local center = self:GetPos()
        for _, ent in ipairs(ents.FindInSphere(center, radius)) do
            if ent ~= self and WOTW and WOTW.IsAliveEnt(ent) then
                local isChar = ent:IsPlayer() or ent:IsNPC() or ent.WOTWIsTripod or ent.WOTWIsSlave
                if isChar then
                    local d = ent:GetPos():Distance(center)
                    if d < radius + 18 then
                        WOTW.DamageEnt(ent, self.BurnAttacker or self, dps * tick, DMG_BURN,
                            ent:GetPos(), nil, 0)
                        if ent:IsPlayer() or ent:IsNPC() then
                            ent:Ignite(0.7, 0)
                        end
                    end
                end
            end
        end
    end
    return true
end

function ENT:OnRemove()
    if CLIENT then
        for _, entry in ipairs({ self.BurnScorch, self.BurnGlow, self.BurnCore }) do
            if entry and IsValid(entry.Part) then entry.Part:Remove() end
        end
    end
end

function ENT:Draw()
    return
end
