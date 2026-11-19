--!nocheck
-- Undo GameplayHUDNew fix 7 (the Figma HP bar, 2026-10-18): the live template's Screen.Player goes back to the picture
-- bar parked as Drafts.GameplayHUDScreen_PictureHpBar (Screen > Player). No code change: the binder still drives picture
-- bars with a Crop (and paints them with healthColor).
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local live = UI:FindFirstChild("GameplayHUDScreen")
assert(live and live:GetAttribute("Layout") == "GameplayHUDNew", "the live HUD is not GameplayHUDNew")
local park = UI:FindFirstChild("Drafts") and UI.Drafts:FindFirstChild("GameplayHUDScreen_PictureHpBar")
local old = park and park:FindFirstChild("Screen") and park.Screen:FindFirstChild("Player")
assert(old, "Drafts.GameplayHUDScreen_PictureHpBar.Screen.Player is missing")
local rec = CHS:TryBeginRecording("GameplayHUDNew fix 7 rollback (picture HP bar)")
local ok, err = pcall(function()
	local screen = live.Screen
	local current = screen:FindFirstChild("Player")
	local copy = old:Clone()
	if current then
		copy.LayoutOrder = current.LayoutOrder
		current:Destroy()
	end
	copy.Parent = screen
	live:SetAttribute("HpBar", nil)
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
return if ok then "Player = the picture bar again (Fill " .. live.Screen.Player.Fill.ClassName .. ")" else "FAILED: " .. tostring(err)
