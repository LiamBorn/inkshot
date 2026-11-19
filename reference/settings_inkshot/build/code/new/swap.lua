-- InkShot Settings go-live (2026-10-15): the InkShot template becomes StarterGui.UI.SettingsScreen (same name, so
-- Keys.UiScreens / ScreenPolicy / the screen-count specs stay valid); today's Figma 577:146 template is parked as
-- StarterGui.UI.Drafts.SettingsScreen_Pre_InkShot (the rollback, bound by SettingsDesigner). No code changes: the
-- Settings facade picks SettingsInkShot for a template with Design = "InkShot". Undo: rollback.lua.
local CHS = game:GetService("ChangeHistoryService")
local ui = game:GetService("StarterGui"):FindFirstChild("UI")
assert(ui ~= nil, "StarterGui.UI is missing")
local drafts = ui:FindFirstChild("Drafts")
local live = ui:FindFirstChild("SettingsScreen")
local new = drafts and drafts:FindFirstChild("SettingsScreen_InkShot")
assert(live ~= nil and live:IsA("ScreenGui"), "StarterGui.UI.SettingsScreen is missing")
assert(live:GetAttribute("Design") ~= "InkShot", "the InkShot design is already live")
assert(new ~= nil and new:GetAttribute("Design") == "InkShot", "Drafts.SettingsScreen_InkShot (Design = InkShot) is missing")
assert(drafts:FindFirstChild("SettingsScreen_Pre_InkShot") == nil, "Drafts.SettingsScreen_Pre_InkShot already exists")
local recording = CHS:TryBeginRecording("InkShotSettingsSwap")
local ok, err = pcall(function()
	live.Enabled = false
	live.Name = "SettingsScreen_Pre_InkShot"
	live:SetAttribute("Parked", "2026-10-15: replaced by the InkShot design (rollback.lua brings it back)")
	live.Parent = drafts
	new.Enabled = false
	new.Name = "SettingsScreen"
	new.Parent = ui
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
local now = ui:FindFirstChild("SettingsScreen")
return string.format("live: %s (Design %s) | parked: %s", now:GetFullName(), tostring(now:GetAttribute("Design")),
	drafts.SettingsScreen_Pre_InkShot:GetFullName())
