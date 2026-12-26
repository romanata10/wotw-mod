-- Ходун (Walker), 2005: шестиногое крабоподобное орудие с зелёным глазом.
include("wotw/definitions.lua")
include("wotw/ik.lua")

ENT.Base = "wotw_tripod_base"
ENT.Type = "animate"
ENT.PrintName = "Ходун (Walker)"
ENT.Category = "War of the Worlds"
ENT.Spawnable = true
ENT.AdminOnly = false
ENT.WOTWType = "walker"

if CLIENT then
    function ENT:CustomSpawnIcon(icon, w, h)
        surface.SetDrawColor(24, 24, 26)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(40, 200, 120)
        surface.DrawRect(w * 0.44, h * 0.62, w * 0.12, h * 0.12)
        draw.SimpleText("WALKER", "DermaDefaultBold", w * 0.5, h * 0.3, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end
