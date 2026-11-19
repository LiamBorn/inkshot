-- NewInkShot Settings rollback (lead, 2026-11-19; build/lead/CHANGES.md): the FinalSettings template comes back live and the Tabs
-- template is parked again as StarterGui.UI.Drafts.SettingsScreen_Tabs. No code change: the facade routes "Final" to SettingsFinal
-- (the Tabs branch, the "Clear" backdrop and the new fields stay in the place, unused by Final).
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui").UI
local D = UI.Drafts
local live = UI:FindFirstChild("SettingsScreen")
local final = D:FindFirstChild("SettingsScreen_Final")
assert(live ~= nil and live:GetAttribute("Design") == "Tabs", "the live SettingsScreen is not the Tabs design")
assert(final ~= nil and final:GetAttribute("Design") == "Final", "Drafts.SettingsScreen_Final is missing")
assert(D:FindFirstChild("SettingsScreen_Tabs") == nil, "Drafts.SettingsScreen_Tabs already exists")
local rec = CHS:TryBeginRecording("Settings Tabs rollback")
local ok, err = pcall(function()
	live.Name = "SettingsScreen_Tabs"
	live.Parent = D
	final.Name = "SettingsScreen"
	final.Parent = UI
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "live SettingsScreen Design=" .. tostring(UI.SettingsScreen:GetAttribute("Design"))
