--!nocheck
-- GameplayHUDNew fix 3 (2026-10-16): the in-ink border's drips (plan M20: "its drips ooze down and back, drops fall off
-- them"): a copy of SplattedScreen.Screen.Border.Drips (same tile layout) as EnemyInkBorder.Drips, which the feedborder
-- session's GameplayScreen.HitInk oozes (x1 -> x1.45 -> x1 over 2.6 s) and drops ink from.
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local live = UI:FindFirstChild("GameplayHUDScreen")
assert(live and live:GetAttribute("Layout") == "GameplayHUDNew", "the live HUD is not GameplayHUDNew")
local border = live.Screen.EnemyInkBorder
if border:FindFirstChild("Drips") then
	return "EnemyInkBorder.Drips already there"
end
local src = UI.SplattedScreen.Screen.Border.Drips
local copy = src:Clone()
copy.Visible = true
copy.Parent = border
return "EnemyInkBorder.Drips added (" .. #copy:GetChildren() .. " drips)"
