-- Пыль/обломки под стопой треножника при приземлении шага.
function EFFECT:Init(data)
    local pos = data:GetOrigin()
    local scl = data:GetScale()
    self.Die = CurTime() + 1.2
    local n = 5 + math.floor(math.Clamp(scl, 0, 3) * 3)
    if ParticleEmitter then
        local em = ParticleEmitter(pos)
        for i = 1, n do
            local ang = math.random(0, 360)
            local rad = math.rad(ang)
            local off = Vector(math.cos(rad) * math.random(8, 60), math.sin(rad) * math.random(8, 60), math.random(2, 14))
            local p = em:Add("particle/smokesprites_0001", pos + off)
            if p then
                p:SetVelocity(Vector(math.cos(rad) * math.random(50, 190), math.sin(rad) * math.random(50, 190), math.random(20, 110)))
                p:SetDieTime(math.Rand(0.6, 1.5))
                p:SetStartSize(math.random(16, 36))
                p:SetEndSize(math.random(50, 95))
                p:SetColor(118, 106, 88)
                p:SetGravity(Vector(0, 0, -60))
                p:SetAirResistance(120)
            end
        end
        for i = 1, 3 do
            local p = em:Add("effects/spark", pos + Vector(math.random(-30, 30), math.random(-30, 30), 6))
            if p then
                p:SetVelocity(VectorRand() * 160 + Vector(0, 0, 130))
                p:SetDieTime(math.Rand(0.15, 0.4))
                p:SetStartSize(4)
                p:SetEndSize(1)
                p:SetColor(255, 210, 130)
                p:SetGravity(Vector(0, 0, -500))
            end
        end
        em:Finish()
    end
end

function EFFECT:Think()
    return CurTime() < self.Die
end

function EFFECT:Render()
    return false
end
