-- swap.lua — TASKS build (2026-11-19; reference/tasks_plan/build/CHANGES.md). Edit mode, run once.
-- StarterGui.UI.PassScreen (Version "Missions", the 11-04 Missions page) is parked as Drafts.PassScreen_Missions (the name the
-- Missions specs look for first, MissionsFake.template) and Drafts.PassScreen_Tasks (Version "Tasks") becomes
-- StarterGui.UI.PassScreen, with the parked screen's Enabled / ResetOnSpawn / DisplayOrder. PassController binds
-- PassController.Tasks for Version "Tasks". Undo: rollback.lua. Nothing changes unless every check passes.
local UI = game.StarterGui.UI
local Drafts = UI.Drafts
local live = UI:FindFirstChild("PassScreen")
local tasks = Drafts:FindFirstChild("PassScreen_Tasks")
assert(live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "Missions", "UI.PassScreen is not the Missions page")
assert(tasks ~= nil and tasks:IsA("ScreenGui") and tasks:GetAttribute("Version") == "Tasks", "Drafts.PassScreen_Tasks is missing")
assert(Drafts:FindFirstChild("PassScreen_Missions") == nil, "Drafts.PassScreen_Missions exists already")
assert(tasks:FindFirstChild("Missions") ~= nil, "the TASKS template has no Missions frame")
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("TASKS swap (PassScreen = TASKS; Missions parked)")
local ok, err = pcall(function()
	local enabled, reset, order = live.Enabled, live.ResetOnSpawn, live.DisplayOrder
	live.Name = "PassScreen_Missions"
	live.Parent = Drafts
	tasks.Name = "PassScreen"
	tasks.Enabled = enabled
	tasks.ResetOnSpawn = reset
	tasks.DisplayOrder = order
	tasks:SetAttribute("Swapped", "2026-11-19")
	tasks.Parent = UI
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, tostring(err))
local now = UI:FindFirstChild("PassScreen")
local parked = Drafts:FindFirstChild("PassScreen_Missions")
return string.format("live PassScreen Version=%s (Missions=%s, Minimal=%s); parked Drafts.PassScreen_Missions Version=%s",
	tostring(now:GetAttribute("Version")), tostring(now:FindFirstChild("Missions") ~= nil), tostring(now:FindFirstChild("Minimal") ~= nil),
	tostring(parked and parked:GetAttribute("Version")))
