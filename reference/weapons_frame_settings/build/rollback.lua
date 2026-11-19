-- Weapons Frame & Settings ROLLBACK (2026-11-07; CHANGES.md here): puts the classic match HUD back. The live
-- StarterGui.UI.GameplayHUDScreen (Version FinalV3: the Figma "Weapons Frame & Settings" cards / name / pill hints) goes
-- back to Drafts as GameplayHUDScreen_Frames, and Drafts.GameplayHUDScreen_FinalV2 becomes the live GameplayHUDScreen
-- again. No code change needed: without GunSlots CardLook / KeyBar HintLook / WeaponName GradientFit the binders draw the
-- classic look. swap.lua redoes the swap. Run in Edit, never during a playtest.
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):FindFirstChild("UI")
local Drafts = UI:FindFirstChild("Drafts")
local live = UI:FindFirstChild("GameplayHUDScreen")
local old = Drafts:FindFirstChild("GameplayHUDScreen_FinalV2")
assert(live ~= nil and live:GetAttribute("Version") == "FinalV3", "the live GameplayHUDScreen is not FinalV3: " .. tostring(live and live:GetAttribute("Version")))
assert(old ~= nil and old:GetAttribute("Version") == "FinalV2", "no Drafts.GameplayHUDScreen_FinalV2 (FinalV2)")
assert(Drafts:FindFirstChild("GameplayHUDScreen_Frames") == nil, "Drafts.GameplayHUDScreen_Frames already exists")
local enabled = live.Enabled
local rec = CHS:TryBeginRecording("Weapons Frame & Settings rollback")
live.Name = "GameplayHUDScreen_Frames"
live.Enabled = false
live.Parent = Drafts
old.Name = "GameplayHUDScreen"
old.Enabled = enabled
old.Parent = UI
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return string.format("rolled back: UI.GameplayHUDScreen = %s, Drafts.GameplayHUDScreen_Frames = %s",
	tostring(UI.GameplayHUDScreen:GetAttribute("Version")), tostring(Drafts.GameplayHUDScreen_Frames:GetAttribute("Version")))
