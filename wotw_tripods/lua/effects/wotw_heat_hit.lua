-- Точка попадания теплового луча: искры, дым, вспышка, свет.
function EFFECT:Init(data)
    local pos, start = data:GetOrigin(), data:GetStart()
    self.Pos = pos
    self.StartPos = start
    self.Die = CurTime() + 0.45
    self.Light = DynamicLight(self:EntIndex())
    if self.Light then
        self.Light.pos = pos
        self.Light.r = 255
        self.Light.g = 140
        self.Light.b = 45
        self.Light.brightness = 3.2
        self.Light.Decay = 700
        self.Light.Size = 420
        self.Light.DieTime = CurTime() + 0.4
    end
    local sparkData = EffectData()
    sparkData:SetOrigin(pos)
    util.Effect("Sparks", sparkData, true)
    if ParticleEmitter then
        local em = ParticleEmitter(pos)
        for i = 1, 7 do
            local dir = VectorRand() * 190
            dir.z = math.abs(dir.z)
            local p = em:Add("effects/fire_cloud1", pos)
            if p then
                p:SetVelocity(dir)
                p:SetDieTime(math.Rand(0.3, 0.75))
                p:SetStartSize(math.random(14, 30))
                p:SetEndSize(math.random(2, 8))
                p:SetColor(255, math.random(90, 170), 30)
                p:SetGravity(Vector(0, 0, 240))
                p:SetAirResistance(60)
            end
        end
        local s = em:Add("particle/smokesprites_0001", pos)
        if s then
            s:SetVelocity(Vector(0, 0, 160))
            s:SetDieTime(math.Rand(0.7, 1.3))
            s:SetStartSize(22)
            s:SetEndSize(70)
            s:SetColor(45, 45, 45)
            s:SetGravity(Vector(0, 0, 60))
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
