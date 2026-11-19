-- preview_tasks_long.lua — TASKS long-name fix (2026-11-19): preview_tasks.lua with the game's longest quest names. Binds a clone of the live TASKS template
-- (StarterGui.TasksPreview, drawn in the viewport, non-Archivable) with FRESH code and the spec's sample data (3 weekly
-- quests, 6 dailies: the 4th done, the 5th claimed). The binder's clock only moves with Step(dt).
-- State: _G.TasksPreview = { B, Gui, Calls, View, Quests, Now, Rerolls, Use }. Then e.g.
--   local p = _G.TasksPreview; p.B:Press("Card.Daily.4"); for _ = 1, 40 do p.B:Step(1/60) end
-- and screen_capture. ALWAYS end with tools/preview_close.lua (the clone sits in StarterGui).
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local fresh = loadstring(ServerStorage.DevTools.FreshRequire.Source)().new()
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Tasks = fresh:Require(Controllers.PassController.Tasks)
local MissionsView = fresh:Require(ReplicatedStorage.Shared.Missions.MissionsView)

local NAME = "TasksPreview"
if _G.TasksPreview ~= nil then
	pcall(function()
		_G.TasksPreview.B:Destroy()
	end)
	_G.TasksPreview = nil
end
local old = StarterGui:FindFirstChild(NAME)
if old ~= nil then
	old:Destroy()
end
local live = StarterGui.UI.PassScreen
assert(live:GetAttribute("Version") == "Tasks", "StarterGui.UI.PassScreen is not the TASKS template")
local gui = live:Clone()
gui.Name = NAME
gui.Archivable = false
gui.Enabled = true
gui.DisplayOrder = 100
gui.Parent = StarterGui
task.wait(0.1)

local NOW = os.time()
local view = MissionsView.sample(NOW)
local words = { "Splat 10 enemies in one round", "Super Jump to a teammate 3 times", "Get 5 head-hit splats", "Bounce off a jump pad 10 times", "Play 2 rounds", "Splat more than you're splatted in 3 rounds" }
local prog = { { 4, 10 }, { 1, 3 }, { 4, 5 }, { 10, 10 }, { 2, 2 }, { 1, 3 } }
for i, d in view.Daily do
	d.Text = words[i]
	d.Progress, d.Target = prog[i][1], prog[i][2]
	d.Done = d.Progress >= d.Target
	d.Claimed = i == 5
end
view.ResetsAt = NOW + 8 * 3600 + 22 * 60 + 47
view.ResetUsed = false
local quests = { Enabled = true, Week = 1, ResetsAt = NOW + 5 * 86400 + 8 * 3600 + 22 * 60 + 46, Slots = {
	{ Tier = "Easy", Text = "Splat 50 enemies with the Ink Sniper", Target = 50, Progress = 2, Reward = { Kind = "Coins", Amount = 250 }, Done = false },
	{ Tier = "Medium", Text = "Get 12 head-hit splats with the Ink Burst Rifle", Target = 12, Progress = 3, Reward = { Kind = "Coins", Amount = 500 }, Done = false },
	{ Tier = "Hard", Text = "Ink 6,000p of turf", Target = 6000, Progress = 3100, Reward = { Kind = "Coins", Amount = 1000 }, Done = false },
} }

local calls: { string } = {}
local now = { NOW }
local rerolls = { 2 }
local use: { any } = { nil, nil }
local input = { Touch = false, TenFoot = false, Gamepad = false }
local actions = {
	Back = function() table.insert(calls, "Back") end,
	Claim = function(kind: string, slot: number): (boolean, string?)
		table.insert(calls, "Claim " .. kind .. " " .. slot)
		return true, "Sent"
	end,
	Reset = function(): (boolean, string?)
		table.insert(calls, "Reset")
		return true, "Sent"
	end,
	Sound = function(_cue: string) end,
	Revealed = function(): boolean return true end,
	ServerNow = function(): number return now[1] end,
	Quests = function(): any return quests end,
	Skip = function(slot: number): (boolean, string?)
		table.insert(calls, "Skip " .. slot)
		use[1] = "QuestReroll"
		return true, "Sent"
	end,
	SkipState = function(): (any, any) return use[1], use[2] end,
	Rerolls = function(): number return rerolls[1] end,
	Input = function(): any return input end,
}
local b = Tasks.bind(gui, actions)
b:SetData(view, 0, 0, NOW)
b:Shown()
for _ = 1, 80 do
	b:Step(1 / 60)
end
_G.TasksPreview = { B = b, Gui = gui, Calls = calls, View = view, Quests = quests, Now = now, Rerolls = rerolls, Use = use, Input = input }
local s = b:Inspect()
return string.format("preview bound at %s; device %s, phase %s, selected %s, %d rows", tostring(gui.AbsoluteSize), tostring(s.Device), tostring(s.Phase), tostring(s.Selected), #s.Rows)
