-- (2026-11-08) swaps the reworked FinalWeapons frame and FiringRangeUI into the live screens. Idempotent.
-- Old Final parked as StarterGui.UI.Drafts.WeaponsScreen_FinalV1 (rollback.lua puts it back).
local UI = game.StarterGui.UI
local Drafts = UI.Drafts
local live = UI.WeaponsScreen
if live:GetAttribute("FinalV2") ~= true then
	if Drafts:FindFirstChild("WeaponsScreen_FinalV1") == nil then
		local park = Instance.new("ScreenGui")
		park.Name = "WeaponsScreen_FinalV1"
		park.Enabled = false
		park.ResetOnSpawn = false
		park.IgnoreGuiInset = live.IgnoreGuiInset
		park.ScreenInsets = live.ScreenInsets
		park.ZIndexBehavior = live.ZIndexBehavior
		park:SetAttribute("Note", "FinalWeapons as of 2026-11-05 (parked 2026-11-08); build_v2/lead/rollback.lua")
		live.Final:Clone().Parent = park
		park.Parent = Drafts
	end
	live.Final:Destroy()
	local new = Drafts.WeaponsScreen_V3.Final:Clone()
	new.Name = "Final"
	new.Parent = live
	live:SetAttribute("FinalV2", true)
end
local gps = UI.GunPreviewScreen
local range = gps.Range
local old = range:FindFirstChild("Firing")
if old then
	old:Destroy()
end
local firing = Drafts.FiringRangeUI_V1.Firing:Clone()
firing.Parent = range
range.Board.Visible = false
-- the touch Reset button sat off-screen on 390 pt tall phones
range.Touch.ResetBtn.Position = UDim2.new(1, -215, 1, -300)
return "swapped: WeaponsScreen.Final (cards " .. tostring(live.Final.Board.Grid:FindFirstChild("Card1") ~= nil) .. "), Range.Firing " .. #firing:GetDescendants()
