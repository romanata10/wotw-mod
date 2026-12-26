-- Красный треножник: носовая тепловая пушка + вращающаяся башня с лучом.
include("wotw/definitions.lua")
include("wotw/ik.lua")

ENT.Base = "wotw_tripod_base"
ENT.Type = "animate"
ENT.PrintName = "Красный треножник (Red)"
ENT.Category = "War of the Worlds"
ENT.Spawnable = true
ENT.AdminOnly = false
ENT.WOTWType = "red"

if CLIENT then
    function ENT:CustomSpawnIcon(icon, w, h)
        surface.SetDrawColor(170, 20, 25)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(230, 180, 60)
        surface.DrawRect(w * 0.15, h * 0.52, w * 0.7, h * 0.07)
        draw.SimpleText("RED", "DermaDefaultBold", w * 0.5, h * 0.3, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end
