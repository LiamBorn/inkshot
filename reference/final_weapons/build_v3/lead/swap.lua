-- (2026-11-10) swaps the updated FinalWeapons frame (StarterGui.UI.Drafts.WeaponsScreen_V4, build_v3/template_v4.lua) into the live
-- screen. Idempotent. The 11-08 frame (+ the Legendary shine) is parked as StarterGui.UI.Drafts.WeaponsScreen_FinalV2;
-- build_v3/lead/rollback.lua puts it back.
local UI = game.StarterGui.UI
local Drafts = UI.Drafts
local live = UI.WeaponsScreen
if live:GetAttribute("FinalV3") ~= true then
	if Drafts:FindFirstChild("WeaponsScreen_FinalV2") == nil then
		local park = Instance.new("ScreenGui")
		park.Name = "WeaponsScreen_FinalV2"
		park.Enabled = false
		park.ResetOnSpawn = false
		park.IgnoreGuiInset = live.IgnoreGuiInset
		park.ScreenInsets = live.ScreenInsets
		park.ZIndexBehavior = live.ZIndexBehavior
		park:SetAttribute("Note", "FinalWeapons as of 2026-11-08 (+ the Legendary shine), parked 2026-11-10; build_v3/lead/rollback.lua")
		live.Final:Clone().Parent = park
		park.Parent = Drafts
	end
	live.Final:Destroy()
	local new = Drafts.WeaponsScreen_V4.Final:Clone()
	new.Name = "Final"
	new.Parent = live
	live:SetAttribute("FinalV3", true)
end
local grid = live.Final.Board.Grid
return "swapped: Final (" .. tostring(live.Final:GetAttribute("Figma")) .. "), Card1.Name " .. tostring(grid.Card1:FindFirstChild("Name") ~= nil)
	.. ", SplatR " .. tostring(live.Final.Board.Tabs.PrimaryTab:FindFirstChild("SplatR") ~= nil) .. ", parked " .. tostring(Drafts:FindFirstChild("WeaponsScreen_FinalV2") ~= nil)
