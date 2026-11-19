-- GameplayShowcase (2026-11-09; CHANGES.md here): puts the FinalV3 template back. The live GameplayHUDScreen (FinalV4) is parked as
-- Drafts.GameplayHUDScreen_Showcase; Drafts.GameplayHUDScreen_FinalV3 becomes live again. No code change: without ServerStatus / CornerBand /
-- Look the binders draw the 2026-11-07 HUD. swap.lua redoes it. Edit only.
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):FindFirstChild("UI")
local Drafts = UI:FindFirstChild("Drafts")
local live = UI:FindFirstChild("GameplayHUDScreen")
local old = Drafts:FindFirstChild("GameplayHUDScreen_FinalV3")
assert(live ~= nil and live:GetAttribute("Version") == "FinalV4", "the live GameplayHUDScreen is not FinalV4: " .. tostring(live and live:GetAttribute("Version")))
assert(old ~= nil and old:GetAttribute("Version") == "FinalV3", "no Drafts.GameplayHUDScreen_FinalV3")
assert(Drafts:FindFirstChild("GameplayHUDScreen_Showcase") == nil, "Drafts.GameplayHUDScreen_Showcase already exists")
local enabled = live.Enabled
local rec = CHS:TryBeginRecording("GameplayShowcase rollback")
live.Name = "GameplayHUDScreen_Showcase"
live.Parent = Drafts
old.Name = "GameplayHUDScreen"
old.Enabled = enabled
old.Parent = UI
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return "rolled back: UI.GameplayHUDScreen = " .. tostring(UI.GameplayHUDScreen:GetAttribute("Version"))
