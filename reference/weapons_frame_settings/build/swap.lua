-- Weapons Frame & Settings (2026-11-07; CHANGES.md here): make the new template live. The live
-- StarterGui.UI.GameplayHUDScreen (Version FinalV2: the classic cards / name / key caps) is parked as
-- StarterGui.UI.Drafts.GameplayHUDScreen_FinalV2; Drafts.GameplayHUDScreen_Frames (Version FinalV3) becomes the live
-- GameplayHUDScreen with the old one's Enabled. No code changes (the binders read the template's switches). rollback.lua
-- undoes it. Run in Edit, never during a playtest.
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):FindFirstChild("UI")
local Drafts = UI:FindFirstChild("Drafts")
local live = UI:FindFirstChild("GameplayHUDScreen")
local new = Drafts:FindFirstChild("GameplayHUDScreen_Frames")
assert(live ~= nil and live:GetAttribute("Version") == "FinalV2", "the live GameplayHUDScreen is not FinalV2: " .. tostring(live and live:GetAttribute("Version")))
assert(new ~= nil and new:GetAttribute("Version") == "FinalV3", "no Drafts.GameplayHUDScreen_Frames (FinalV3)")
assert(Drafts:FindFirstChild("GameplayHUDScreen_FinalV2") == nil, "Drafts.GameplayHUDScreen_FinalV2 already exists")
local enabled = live.Enabled
local rec = CHS:TryBeginRecording("Weapons Frame & Settings swap")
live.Name = "GameplayHUDScreen_FinalV2"
live.Parent = Drafts
new.Name = "GameplayHUDScreen"
new.Enabled = enabled
new.Parent = UI
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return string.format("swapped: UI.GameplayHUDScreen = %s (Enabled %s), parked Drafts.GameplayHUDScreen_FinalV2 = %s",
	tostring(UI.GameplayHUDScreen:GetAttribute("Version")), tostring(UI.GameplayHUDScreen.Enabled), tostring(Drafts.GameplayHUDScreen_FinalV2:GetAttribute("Version")))
