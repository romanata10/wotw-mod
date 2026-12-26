-- Вспышка у дульного среза: свет + искры + короткое облачко энергии.
function EFFECT:Init(data)
    local pos = data:GetOrigin()
    self.Pos = pos
    self.Die = CurTime() + 0.22
    self.Light = DynamicLight(self:EntIndex())
    if self.Light then
        self.Light.pos = pos
        self.Light.r = 255
        self.Light.g = 165
        self.Light.b = 60
        self.Light.brightness = 4
        self.Light.Decay = 800
        self.Light.Size = 380
        self.Light.DieTime = CurTime() + 0.2
    end
    if ParticleEmitter then
        local em = ParticleEmitter(pos)
        for i = 1, 5 do
            local p = em:Add("effects/yellowflare", pos)
            if p then
                p:SetDieTime(math.Rand(0.08, 0.2))
                p:SetStartSize(math.random(18, 34))
                p:SetEndSize(2)
                p:SetColor(255, 200, 90)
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
