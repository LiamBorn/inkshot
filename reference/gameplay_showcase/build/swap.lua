-- GameplayShowcase (2026-11-09; CHANGES.md here): make the new template live. The live StarterGui.UI.GameplayHUDScreen (Version FinalV3)
-- is parked as StarterGui.UI.Drafts.GameplayHUDScreen_FinalV3; Drafts.GameplayHUDScreen_Showcase (Version FinalV4) becomes the live
-- GameplayHUDScreen with the old one's Enabled. No code changes (the binders read the template). rollback.lua undoes it. Edit only.
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):FindFirstChild("UI")
local Drafts = UI:FindFirstChild("Drafts")
local live = UI:FindFirstChild("GameplayHUDScreen")
local new = Drafts:FindFirstChild("GameplayHUDScreen_Showcase")
assert(live ~= nil and live:GetAttribute("Version") == "FinalV3", "the live GameplayHUDScreen is not FinalV3: " .. tostring(live and live:GetAttribute("Version")))
assert(new ~= nil and new:GetAttribute("Version") == "FinalV4", "no Drafts.GameplayHUDScreen_Showcase (FinalV4)")
assert(Drafts:FindFirstChild("GameplayHUDScreen_FinalV3") == nil, "Drafts.GameplayHUDScreen_FinalV3 already exists")
local enabled = live.Enabled
local rec = CHS:TryBeginRecording("GameplayShowcase swap")
live.Name = "GameplayHUDScreen_FinalV3"
live.Parent = Drafts
new.Name = "GameplayHUDScreen"
new.Enabled = enabled
new.Parent = UI
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return string.format("swapped: UI.GameplayHUDScreen = %s (Enabled %s), parked Drafts.GameplayHUDScreen_FinalV3 = %s",
	tostring(UI.GameplayHUDScreen:GetAttribute("Version")), tostring(UI.GameplayHUDScreen.Enabled), tostring(Drafts.GameplayHUDScreen_FinalV3:GetAttribute("Version")))
