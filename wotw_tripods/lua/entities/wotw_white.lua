-- Белый треножник: пулемётная башня + клешня, обращает игроков в рабов.
include("wotw/definitions.lua")
include("wotw/ik.lua")

ENT.Base = "wotw_tripod_base"
ENT.Type = "animate"
ENT.PrintName = "Белый треножник (White)"
ENT.Category = "War of the Worlds"
ENT.Spawnable = true
ENT.AdminOnly = false
ENT.WOTWType = "white"

if CLIENT then
    function ENT:CustomSpawnIcon(icon, w, h)
        surface.SetDrawColor(170, 175, 180)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(40, 255, 140)
        for i = 1, 6 do
            surface.DrawRect(w * (0.2 + i * 0.1), h * 0.58, w * 0.05, h * 0.08)
        end
        draw.SimpleText("WHITE", "DermaDefaultBold", w * 0.5, h * 0.3, color_black, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end
