-- weapon_wotw_heatray.lua
-- Тепловой луч инопланетян: выдаётся рабам по сюжету (визуально),
-- но игрок также может взять его в меню оружия.
include("wotw/definitions.lua")

SWEP.PrintName = "Тепловой луч (треножник)"
SWEP.Author = "War of the Worlds Mod"
SWEP.Purpose = "Сжигает врагов непрерывным инопланетным лучом. Перегрев!"
SWEP.Instructions = "ЛКМ - луч (держите) | ПКМ - короткий мощный залп | Перегрев не даёт стрелять долго"
SWEP.Category = "War of the Worlds"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.ViewModel = "models/weapons/v_smg1.mdl"
SWEP.WorldModel = "models/weapons/w_smg1.mdl"
SWEP.UseHands = true
SWEP.HoldType = "ar2"

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "none"
SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.DrawAmmo = false
SWEP.DrawCrosshair = true

local FIRE_SOUND = "weapons/airboat/airboat_gun_energy1.wav"

function SWEP:Initialize()
    self:SetHoldType(self.HoldType)
    self.Heat = 0
    self.Firing = false
    self.NextFx = 0
end

function SWEP:Deploy()
    return true
end

function SWEP:Holster()
    self.Firing = false
    return true
end

function SWEP:GetMuzzlePos()
    local owner = self:GetOwner()
    if SERVER then
        return owner:EyePos() + owner:GetAimVector() * 30 + Vector(0, 0, -6), owner:GetAimVector()
    end
    local vm = owner:GetViewModel()
    local muzzle = nil
    if IsValid(vm) then
        local bone = vm:LookupBone("muzzle")
        if bone then
            local pos = vm:GetBonePosition(bone)
            if pos then muzzle = pos end
        end
    end
    if muzzle then return muzzle, owner:GetAimVector() end
    return owner:EyePos() + owner:GetAimVector() * 30, owner:GetAimVector()
end

function SWEP:FireBeamFx(hitPos, muzzlePos)
    if CLIENT then return end
    local ply = self:GetOwner()
    ply:SetNW2Vector("wotw_player_beamend", hitPos)
    ply:SetNW2Float("wotw_player_beam", CurTime())
    if IsValid(ply) and hitPos then
        local ef = EffectData()
        ef:SetOrigin(hitPos)
        ef:SetStart(muzzlePos)
        util.Effect("wotw_heat_hit", ef, true)
    end
end

function SWEP:TraceBeam()
    local owner = self:GetOwner()
    local muzzle, dir = self:GetMuzzlePos()
    local aimDir = owner:GetAimVector()
    local tr = util.TraceLine({
        start = muzzle,
        endpos = muzzle + aimDir * 2200,
        mask = MASK_SHOT,
        filter = owner,
    })
    return tr, muzzle, aimDir
end

function SWEP:PrimaryAttack()
    local owner = self:GetOwner()
    if not IsValid(owner) then return end
    self:SetNextPrimaryFire(CurTime() + 0.05)
    if self.Heat >= 100 then
        if SERVER then owner:EmitSound("weapons/physgun/physgun_reload.wav", 70, 140, 0.6) end
        return
    end
    self.Heat = math.min(100, self.Heat + 2.4)
    self.Firing = true
    if SERVER then
        local tr, muzzle = self:TraceBeam()
        local hitPos = tr.HitPos
        if tr.Hit and WOTW and WOTW.SpawnBurnPatch then
            local he = tr.Entity
            local isSurface = not (IsValid(he) and WOTW.IsCharacterEnt(he))
            if isSurface and CurTime() >= (self.NextPatchT or 0) then
                self.NextPatchT = CurTime() + 0.25
                WOTW.SpawnBurnPatch(hitPos, tr.HitNormal, 80, 110, owner)
            end
        end
        if tr.Hit and IsValid(tr.Entity) and WOTW and WOTW.IsAliveEnt(tr.Entity) then
            WOTW.DamageEnt(tr.Entity, owner, 46 * WOTW.CVar("wotw_damage_scale", 1),
                DMG_BURN, hitPos, owner:GetAimVector(), 250)
            if tr.Entity:IsPlayer() or tr.Entity:IsNPC() then tr.Entity:Ignite(1.2, 0) end
        end
        self:FireBeamFx(hitPos, muzzle)
        if math.random() < 0.4 then
            owner:EmitSound(FIRE_SOUND, 76, math.random(95, 110), 0.5)
        end
    end
end

function SWEP:SecondaryAttack()
    local owner = self:GetOwner()
    if not IsValid(owner) or self.Heat > 55 then return end
    self:SetNextSecondaryFire(CurTime() + 1.1)
    self.Heat = math.min(100, self.Heat + 35)
    if SERVER then
        local tr, muzzle = self:TraceBeam()
        local hitPos = tr.HitPos
        owner:EmitSound(FIRE_SOUND, 92, 75, 1)
        local efm = EffectData()
        efm:SetOrigin(muzzle)
        util.Effect("wotw_muzzle", efm, true)
        self:FireBeamFx(hitPos, muzzle)
        if tr.Hit and WOTW and WOTW.SpawnBurnPatch then
            local he2 = tr.Entity
            if not (IsValid(he2) and WOTW.IsCharacterEnt(he2)) then
                WOTW.SpawnBurnPatch(hitPos, tr.HitNormal, 120, 170, owner)
            end
        end
        if tr.Hit and IsValid(tr.Entity) and WOTW and WOTW.IsAliveEnt(tr.Entity) then
            local dmg = tr.Entity.WOTWIsTripod and 260 or 180
            WOTW.DamageEnt(tr.Entity, owner, dmg * WOTW.CVar("wotw_damage_scale", 1),
                DMG_BURN, hitPos, owner:GetAimVector(), 600)
        end
    end
end

function SWEP:Think()
    local owner = self:GetOwner()
    -- остывание
    self.Heat = math.max(0, self.Heat - 0.32)
    if CLIENT and IsValid(owner) and owner == LocalPlayer() then
        -- HUD перегрева рисует rigs_client по NW-переменной ниже
    end
    if SERVER then
        self:SetNWFloat("wotw_heat", self.Heat)
    end
    if self.Firing and not owner:KeyDown(IN_ATTACK) then
        self.Firing = false
        if SERVER then owner:SetNW2Float("wotw_player_beam", -100) end
    end
end

function SWEP:OnRemove()
    if SERVER then
        local owner = self:GetOwner()
        if IsValid(owner) then owner:SetNW2Float("wotw_player_beam", -100) end
    end
end
