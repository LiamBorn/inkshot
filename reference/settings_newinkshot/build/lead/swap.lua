-- NewInkShot Settings go-live swap (lead, 2026-11-19; build/lead/CHANGES.md): StarterGui.UI.Drafts.SettingsScreen_Tabs (Design "Tabs",
-- bound by Menus.Screens.SettingsTabs through the Settings facade) becomes the live StarterGui.UI.SettingsScreen; the FinalSettings
-- template (Design "Final", SettingsFinal) is parked as StarterGui.UI.Drafts.SettingsScreen_Final (the name its specs look for).
-- Rollback: rollback.lua (the reverse). No code change either way: the facade routes by the template's Design attribute.
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui").UI
local D = UI.Drafts
local live = UI:FindFirstChild("SettingsScreen")
local new = D:FindFirstChild("SettingsScreen_Tabs")
assert(live ~= nil and live:GetAttribute("Design") == "Final", "the live SettingsScreen is not the Final design")
assert(new ~= nil and new:GetAttribute("Design") == "Tabs", "Drafts.SettingsScreen_Tabs is missing")
assert(D:FindFirstChild("SettingsScreen_Final") == nil, "Drafts.SettingsScreen_Final already exists")
local rec = CHS:TryBeginRecording("Settings Tabs go-live swap")
local ok, err = pcall(function()
	new.DisplayOrder = live.DisplayOrder -- the live screen's ScreenGui settings carry over (ScreenPolicy sets 57 at run time)
	new.ResetOnSpawn = live.ResetOnSpawn
	new.IgnoreGuiInset = live.IgnoreGuiInset
	new.ScreenInsets = live.ScreenInsets
	new.ZIndexBehavior = live.ZIndexBehavior
	new.Enabled = false
	new:SetAttribute("LiveSince", "2026-11-19")
	live.Name = "SettingsScreen_Final"
	live.Parent = D
	new.Name = "SettingsScreen"
	new.Parent = UI
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "live SettingsScreen Design=" .. tostring(UI.SettingsScreen:GetAttribute("Design")) .. " | parked " .. D.SettingsScreen_Final:GetFullName()
	.. " Design=" .. tostring(D.SettingsScreen_Final:GetAttribute("Design"))
