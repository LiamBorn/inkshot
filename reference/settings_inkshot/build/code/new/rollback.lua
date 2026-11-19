-- InkShot Settings rollback (2026-10-15): puts today's Figma 577:146 Settings template back live and parks the InkShot
-- one as Drafts.SettingsScreen_InkShot. No code changes needed: the Settings facade binds SettingsDesigner for a
-- template without Design = "InkShot". The new settings fields stay (they are harmless and listed by both panels).
local CHS = game:GetService("ChangeHistoryService")
local ui = game:GetService("StarterGui"):FindFirstChild("UI")
assert(ui ~= nil, "StarterGui.UI is missing")
local drafts = ui:FindFirstChild("Drafts")
local live = ui:FindFirstChild("SettingsScreen")
local old = drafts and drafts:FindFirstChild("SettingsScreen_Pre_InkShot")
assert(live ~= nil and live:GetAttribute("Design") == "InkShot", "the InkShot design is not live")
assert(old ~= nil and old:IsA("ScreenGui"), "Drafts.SettingsScreen_Pre_InkShot is missing")
assert(drafts:FindFirstChild("SettingsScreen_InkShot") == nil, "Drafts.SettingsScreen_InkShot already exists")
local recording = CHS:TryBeginRecording("InkShotSettingsRollback")
local ok, err = pcall(function()
	live.Enabled = false
	live.Name = "SettingsScreen_InkShot"
	live.Parent = drafts
	old.Enabled = false
	old.Name = "SettingsScreen"
	old:SetAttribute("Parked", nil)
	old.Parent = ui
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "rolled back: " .. ui.SettingsScreen:GetFullName() .. " is the Figma 577:146 panel again"
