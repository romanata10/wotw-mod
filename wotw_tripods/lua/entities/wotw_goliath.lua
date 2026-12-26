-- Голиаф: био-треножник с двумя тепловыми лучами и хватающим щупальцем.
include("wotw/definitions.lua")
include("wotw/ik.lua")

ENT.Base = "wotw_tripod_base"
ENT.Type = "animate"
ENT.PrintName = "Голиаф (Goliath)"
ENT.Category = "War of the Worlds"
ENT.Spawnable = true
ENT.AdminOnly = false
ENT.WOTWType = "goliath"

if CLIENT then
    function ENT:CustomSpawnIcon(icon, w, h)
        surface.SetDrawColor(235, 235, 230)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(200, 30, 40)
        surface.DrawRect(w * 0.18, h * 0.55, w * 0.64, h * 0.1)
        draw.SimpleText("GOLIATH", "DermaDefaultBold", w * 0.5, h * 0.3, color_black, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end
