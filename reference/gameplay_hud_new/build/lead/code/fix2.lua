--!nocheck
-- GameplayHUDNew fix 2 (2026-10-16): the pink arc at its Figma size and spot (callouts session's DamageArcs attributes):
-- DW / DH = the IncomingShot art's design size (302 x 77), RingRadius = 67.5 design px from the screen centre (the frame's
-- IncomingShot centre at y 472.5, above the crosshair for a shot from the front). NoTint stays true (as drawn, D21).
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local live = UI:FindFirstChild("GameplayHUDScreen")
assert(live and live:GetAttribute("Layout") == "GameplayHUDNew", "the live HUD is not GameplayHUDNew")
local indicator = live.Screen.IncomingShot.Indicator
indicator:SetAttribute("DW", 302)
indicator:SetAttribute("DH", 77)
indicator:SetAttribute("RingRadius", 67.5)
return string.format("Indicator NoTint %s DW %s DH %s RingRadius %s", tostring(indicator:GetAttribute("NoTint")), tostring(indicator:GetAttribute("DW")), tostring(indicator:GetAttribute("DH")), tostring(indicator:GetAttribute("RingRadius")))
