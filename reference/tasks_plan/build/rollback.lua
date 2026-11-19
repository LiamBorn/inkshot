-- rollback.lua — TASKS build (2026-11-19; reference/tasks_plan/build/CHANGES.md). Edit mode. Undoes swap.lua: the 11-04
-- Missions page (Drafts.PassScreen_Missions) is StarterGui.UI.PassScreen again and TASKS goes back to Drafts.PassScreen_Tasks.
-- No code change: PassController binds PassController.Missions for any Version but "Tasks".
local UI = game.StarterGui.UI
local Drafts = UI.Drafts
local live = UI:FindFirstChild("PassScreen")
local missions = Drafts:FindFirstChild("PassScreen_Missions")
assert(live ~= nil and live:GetAttribute("Version") == "Tasks", "UI.PassScreen is not TASKS")
assert(missions ~= nil and missions:GetAttribute("Version") == "Missions", "Drafts.PassScreen_Missions is missing")
assert(Drafts:FindFirstChild("PassScreen_Tasks") == nil, "Drafts.PassScreen_Tasks exists already")
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("TASKS rollback (PassScreen = Missions)")
local ok, err = pcall(function()
	local enabled, reset, order = live.Enabled, live.ResetOnSpawn, live.DisplayOrder
	live.Name = "PassScreen_Tasks"
	live.Parent = Drafts
	missions.Name = "PassScreen"
	missions.Enabled = enabled
	missions.ResetOnSpawn = reset
	missions.DisplayOrder = order
	missions.Parent = UI
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, tostring(err))
return "live PassScreen Version=" .. tostring(UI.PassScreen:GetAttribute("Version")) .. "; TASKS parked as Drafts.PassScreen_Tasks"
