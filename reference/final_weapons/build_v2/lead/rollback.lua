-- (2026-11-08) puts the 11-05 FinalWeapons frame and the 11-04 Test Range HUD back. Code: push build_v2/before/* back with the
-- reverse edits in build_v2/lead/rollback_code_edits.json (the binder and layout only work with their own template).
local UI = game.StarterGui.UI
local Drafts = UI.Drafts
local live = UI.WeaponsScreen
local parked = Drafts:FindFirstChild("WeaponsScreen_FinalV1")
if parked ~= nil then
	live.Final:Destroy()
	parked.Final:Clone().Parent = live
	live:SetAttribute("FinalV2", nil)
end
local range = UI.GunPreviewScreen.Range
local firing = range:FindFirstChild("Firing")
if firing then
	firing:Destroy()
end
range.Board.Visible = true
range.Touch.ResetBtn.Position = UDim2.new(1, -60, 1, -400)
return "rolled back (templates); push the code reverse edits too"
