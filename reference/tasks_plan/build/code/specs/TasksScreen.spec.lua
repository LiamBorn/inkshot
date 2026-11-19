--!strict
--[[
	Lobby/TasksScreen (2026-11-19, TASKS build; reference/tasks_plan/build/CHANGES.md, PLAN.md): the TASKS look of the PASS
	page (Figma NewInkShot 2226:2698). The binder PassController.Tasks on a non-Archivable clone of the TASKS template
	(StarterGui.UI.PassScreen when its Version is "Tasks", else Drafts.PassScreen_Tasks) parked in ServerStorage (Edit: nothing
	is drawn, nothing stays); its clock only moves with Step(dt). Also TasksLayout's pure rules and PassController picking
	the binder by the gui's Version (Tasks / Missions = the rollback).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local PassController = require(Controllers.PassController) :: any
local Tasks = require(Controllers.PassController.Tasks) :: any
local Layout = require(Controllers.PassController.Tasks.TasksLayout) :: any
local Motion = require(Controllers.PassController.Tasks.TasksMotion) :: any
local MissionsView = require(ReplicatedStorage.Shared.Missions.MissionsView) :: any
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx) :: any

local FOLDER = "TasksScreenSpec"
local NOW = 1762231560

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("PassScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "Tasks" then
		return live
	end
	local drafts = ui:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("PassScreen_Tasks") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

-- the plan's sample (in step with the new lobby): 3 weekly quests, 6 dailies (the 4th done, the 5th claimed), the track
local function data(): (any, any)
	local view = MissionsView.sample(NOW)
	local words = { "Splat 20 enemies", "Ink 1,000p of turf", "Get 5 head-hit splats", "Bounce off a jump pad 10 times", "Play 2 rounds", "Use your special 5 times" }
	local prog = { { 12, 20 }, { 450, 1000 }, { 4, 5 }, { 10, 10 }, { 2, 2 }, { 2, 5 } }
	for i, d in view.Daily do
		d.Text = words[i]
		d.Progress, d.Target = prog[i][1], prog[i][2]
		d.Done = d.Progress >= d.Target
		d.Claimed = i == 5
	end
	view.ResetsAt = NOW + 8 * 3600 + 22 * 60 + 47
	view.ResetUsed = false
	local quests = { Enabled = true, Week = 1, ResetsAt = NOW + 5 * 86400 + 8 * 3600 + 22 * 60 + 46, Slots = {
		{ Tier = "Easy", Text = "Win 15 rounds", Target = 15, Progress = 6, Reward = { Kind = "Coins", Amount = 250 }, Done = false },
		{ Tier = "Medium", Text = "Get 20 assists", Target = 20, Progress = 3, Reward = { Kind = "Coins", Amount = 500 }, Done = false },
		{ Tier = "Hard", Text = "Ink 6,000p of turf", Target = 6000, Progress = 3100, Reward = { Kind = "Coins", Amount = 1000 }, Done = false },
	} }
	return view, quests
end

type Rig = { B: any, Gui: ScreenGui, Calls: { string }, Folder: Folder, View: any, Quests: any, Now: { number }, Rerolls: { number }, Use: { any } }

local function rig(opts: { [string]: any }?): Rig
	local o = opts or {}
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = (template() :: ScreenGui):Clone()
	gui.Archivable = false
	gui.Parent = folder
	local view, quests = data()
	local calls: { string } = {}
	local now = { NOW }
	local rerolls = { if o.Rerolls ~= nil then o.Rerolls else 2 }
	local use: { any } = { nil, nil }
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
		Input = function(): any return o.Input or { Touch = false, TenFoot = false, Gamepad = false } end,
	}
	local b = Tasks.bind(gui, actions)
	b:SetData(view, 0, 0, NOW)
	return { B = b, Gui = gui, Calls = calls, Folder = folder, View = view, Quests = quests, Now = now, Rerolls = rerolls, Use = use }
end

local function steps(b: any, seconds: number)
	for _ = 1, math.ceil(seconds * 60) do
		b:Step(1 / 60)
	end
end

local function opened(opts: { [string]: any }?): Rig
	local r = rig(opts)
	r.B:Shown()
	steps(r.B, 1.3)
	return r
end

local function done(r: Rig)
	r.B:Destroy()
	r.Folder:Destroy()
end

local function row(state: any, key: string): any
	for _, it in state.Rows do
		if it.Key == key then
			return it
		end
	end
	return nil
end

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

return function(t: TestKit.Context)
	if template() == nil then
		t.skip("Lobby/TasksScreen (the TASKS template is not in this place)", function() end)
		return
	end
	t.afterEach(function()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("template", function()
		t.it("is the TASKS frame under the names the game looks up, every part anchored at 0.5, 0.5", function()
			local g = template() :: ScreenGui
			t.expect(g:GetAttribute("Version")).toBe("Tasks")
			t.expect(g.Enabled).toBe(false)
			t.expect(g.ScreenInsets).toBe(Enum.ScreenInsets.None)
			t.expect(g.IgnoreGuiInset).toBe(true)
			local root = g:FindFirstChild("Missions")
			t.expect(root ~= nil).toBe(true)
			for _, path in { "Board.List.Clip.Content", "Board.Detail.ActionBtn.Look.Label", "Board.Close.CloseBtn.Look", "Board.Templates.Card.ClaimBtn.Look", "Board.Templates.Header.RefreshBtn.Look" } do
				local node: Instance? = root
				for part in string.gmatch(path, "[^%.]+") do
					node = if node ~= nil then node:FindFirstChild(part) else nil
				end
				t.expect(node ~= nil).toBe(true)
			end
			for _, d in (root :: Instance):GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					t.fail("anchor not 0.5, 0.5: " .. d:GetFullName())
				end
				if d:GetAttribute(Tasks.RuntimeAttribute) ~= nil then
					t.fail("runtime instance in the template: " .. d:GetFullName())
				end
				if d:IsA("UIStroke") and d:GetAttribute("BaseThickness") ~= nil then
					t.fail("a TASKS outline marked BaseThickness (UiScale.Attach would scale it): " .. d:GetFullName())
				end
			end
		end)
	end)

	t.describe("TasksLayout (pure)", function()
		t.it("formats the frame's timers, counts and amounts", function()
			t.expect(Layout.hms(8 * 3600 + 22 * 60 + 47)).toBe("8:22:47")
			t.expect(Layout.hms(3599.2)).toBe("1:00:00")
			t.expect(Layout.hms(3599)).toBe("0:59:59")
			t.expect(Layout.days(5 * 86400 + 8 * 3600 + 5)).toBe("5 DAYS 8 HOURS")
			t.expect(Layout.days(86400 + 3600)).toBe("1 DAY 1 HOUR")
			t.expect(Layout.count(3100, 6000)).toBe("3,100/6,000")
			t.expect(Layout.amount(1000)).toBe('<font size="18">x</font>1,000')
			t.expect(Layout.underHour(3599)).toBe(true)
			t.expect(Layout.underHour(3600.4)).toBe(false)
		end)

		t.it("turns the live views into rows: 3 weekly, 6 daily, 2 special, the 19 tiers", function()
			local view, quests = data()
			local rows = Layout.rows(view, quests, { Xp = { Daily = 50, Special = 100 }, QuestRewards = { "XpBoost", "CoinBoost", "QuestReroll" } })
			local count: { [string]: number } = {}
			for _, r in rows do
				count[r.Section] = (count[r.Section] or 0) + 1
			end
			t.expect(count.Weekly).toBe(3)
			t.expect(count.Daily).toBe(6)
			t.expect(count.Special).toBe(2)
			t.expect(count.Track).toBe(19)
			t.expect(rows[1].Text).toBe("Win 15 rounds")
			t.expect(rows[1].Tiles[1].Kind).toBe("Coins")
			t.expect(rows[1].Tiles[2].ItemId).toBe("XpBoost")
			t.expect(rows[4].Text).toBe("Splat 20 enemies") -- the daily's own case (MissionsView Text)
			t.expect(rows[7].State).toBe("Done")
			t.expect(rows[8].State).toBe("Claimed")
			t.expect(Layout.pays(rows[4])).toBe("+250 coins · +10 gems · +50 PASS XP")
		end)

		t.it("shows SKIP TASK only on an unfinished weekly with a reroll, CLAIM only on a finished claimable row", function()
			local weekly = { Kind = "Weekly", State = "Open" }
			t.expect(Layout.actionFor(weekly, 2)).toBe("Skip")
			t.expect(Layout.actionFor(weekly, 0)).toBeNil()
			t.expect(Layout.actionFor({ Kind = "Weekly", State = "Done" }, 2)).toBeNil()
			t.expect(Layout.actionFor({ Kind = "Daily", State = "Done" }, 0)).toBe("Claim")
			t.expect(Layout.actionFor({ Kind = "Daily", State = "Open" }, 3)).toBeNil()
			t.expect(Layout.actionFor({ Kind = "Tier", State = "Claimed" }, 3)).toBeNil()
		end)

		t.it("picks the device and its layout (PLAN §6)", function()
			t.expect(Layout.device({}, 1920, 1080)).toBe("PC")
			t.expect(Layout.device({}, 2560, 1080)).toBe("Wide")
			t.expect(Layout.device({ TenFoot = true }, 1920, 1080)).toBe("Console")
			t.expect(Layout.device({ Touch = true }, 844, 390)).toBe("Phone")
			t.expect(Layout.device({ Touch = true }, 1024, 768)).toBe("Tablet")
			t.expect(Layout.place("PC", 1920, 1080).Fit).toBeCloseTo(1, 0.001)
			t.expect(Layout.place("Console", 1920, 1080).Fit).toBeCloseTo(0.92, 0.001)
			local phone = Layout.place("Phone", 844, 390)
			t.expect(phone.List.Scale).toBe(0.6)
			t.expect(phone.Detail.Scale).toBe(0.8)
			t.expect(phone.Touch).toBe(true)
		end)
	end)

	t.describe("binder", function()
		t.it("opens after the reveal on the first weekly quest, at the top (D3, D27)", function()
			local r = opened()
			local s = r.B:Inspect()
			t.expect(s.Design).toBe("Tasks")
			t.expect(s.Phase).toBe("open")
			t.expect(s.Selected).toBe("Weekly.1")
			t.expect(s.Scroll).toBe(0)
			t.expect(#s.Rows).toBe(30)
			t.expect(s.Detail.Kind).toBe("WEEKLY")
			t.expect(s.Detail.Pays).toBe("+250 coins · +2× XP Boost")
			t.expect(s.Detail.Action).toBe("Skip")
			t.expect(s.Timers["Timer.Week"].Text).toBe("5 DAYS 8 HOURS")
			t.expect(s.Timers["Timer.Daily.1"].Text).toBe("8:22:47")
			done(r)
		end)

		t.it("keeps CLAIM hidden until a daily is done; CLAIM sends once, then CLAIMED and the rewards rise (D7, E6)", function()
			local r = opened()
			local s = r.B:Inspect()
			t.expect(row(s, "Daily.1").Claim).toBe(false)
			t.expect(row(s, "Daily.4").Claim).toBe(true)
			t.expect(row(s, "Daily.5").Done).toBe(true)
			t.expect(r.B:Press("Card.Daily.4")).toBe(true)
			steps(r.B, 0.5)
			t.expect(r.B:Inspect().Detail.Action).toBe("Claim")
			t.expect(r.B:Press("Claim.Daily.4")).toBe(true)
			t.expect(r.B:Press("Claim.Daily.4")).toBe(false) -- one at a time
			t.expect(has(r.Calls, "Claim Daily 4")).toBe(true)
			r.B:ClaimResult({ Ok = true, Kind = "Daily", Slot = 4, Coins = 250, Gems = 10, Xp = 50 })
			steps(r.B, 0.2)
			t.expect(r.B:Inspect().Flies).toBe(3)
			steps(r.B, 1.2)
			s = r.B:Inspect()
			t.expect(row(s, "Daily.4").Claim).toBe(false)
			t.expect(row(s, "Daily.4").Done).toBe(true)
			t.expect(row(s, "Daily.4").DoneWord).toBe("CLAIMED")
			t.expect(s.Flies).toBe(0)
			done(r)
		end)

		t.it("asks SURE? before Refresh resets the dailies, and lets go after 2 s (M6, E10)", function()
			local r = opened()
			t.expect(r.B:Inspect().Refresh.Visible).toBe(true)
			t.expect(r.B:Press("Refresh")).toBe(true)
			t.expect(r.B:Inspect().Refresh.Label).toBe("SURE?")
			t.expect(has(r.Calls, "Reset")).toBe(false)
			steps(r.B, 2.2)
			t.expect(r.B:Inspect().Refresh.Label).toBe("Refresh")
			r.B:Press("Refresh")
			steps(r.B, 0.5)
			r.B:Press("Refresh")
			t.expect(has(r.Calls, "Reset")).toBe(true)
			done(r)
		end)

		t.it("hides Refresh once today's reset is used (hidden until usable)", function()
			local r = rig()
			r.View.ResetUsed = true
			r.B:SetData(table.clone(r.View), 0, 0, NOW)
			r.B:Shown()
			steps(r.B, 1.3)
			t.expect(r.B:Inspect().Refresh.Visible).toBe(false)
			t.expect(r.B:Press("Refresh")).toBe(false)
			done(r)
		end)

		t.it("asks SURE? before SKIP TASK spends a Quest Reroll on that quest; with none left it hides (M7, D9)", function()
			local r = opened()
			r.B:Press("Card.Weekly.2")
			steps(r.B, 0.5)
			t.expect(r.B:Press("Action")).toBe(true)
			t.expect(r.B:Inspect().Detail.ActionLabel).toBe("SURE?")
			t.expect(has(r.Calls, "Skip 2")).toBe(false)
			r.B:Press("Action")
			t.expect(has(r.Calls, "Skip 2")).toBe(true)
			done(r)
			local none = opened({ Rerolls = 0 })
			t.expect(none.B:Inspect().Detail.Action).toBeNil()
			t.expect(none.B:Inspect().Detail.ActionVisible).toBe(false)
			done(none)
		end)

		t.it("jumps between WEEKLY, DAILY, SPECIAL and PASS with Q / E, LB / RB (M14)", function()
			local r = opened()
			t.expect(r.B:Inspect().Sections).toEqual({ "Weekly", "Daily", "Special", "Track" })
			local y = 0
			for _ = 1, 3 do
				t.expect(r.B:CycleTab(1)).toBe(true)
				steps(r.B, 0.5)
				local now = r.B:Inspect().Scroll
				t.expect(now > y).toBe(true)
				y = now
			end
			r.B:CycleTab(-1)
			steps(r.B, 0.5)
			t.expect(r.B:Inspect().Scroll < y).toBe(true)
			done(r)
		end)

		t.it("turns a day timer orange as it reads 0:59:59 (E7)", function()
			local r = opened()
			r.Now[1] = r.View.ResetsAt - 3599
			steps(r.B, 1.1)
			local s = r.B:Inspect()
			t.expect(s.Timers["Timer.Daily.1"].Text).toBe("0:59:59")
			t.expect(s.Timers["Timer.Daily.1"].Warn).toBe(true)
			done(r)
		end)

		t.it("lays out the phone and the console (PLAN §6)", function()
			local r = opened()
			r.B:SetDevice("Phone")
			local s = r.B:Inspect()
			t.expect(s.Device).toBe("Phone")
			t.expect(s.Place.List).toBe(0.6)
			t.expect(s.Place.Detail).toBe(0.8)
			r.B:SetDevice("Console")
			s = r.B:Inspect()
			t.expect(s.Device).toBe("Console")
			t.expect(s.Glyphs).toBe(true)
			done(r)
		end)

		t.it("wraps a long quest name onto two lines instead of shrinking it; its count moves beside the bar (11-19)", function()
			local r = rig()
			r.Quests.Slots[2].Text = "Get 12 head-hit splats with the Ink Burst Rifle" -- the game's longest name (51 % on one line)
			r.B:SetData(table.clone(r.View), 0, 0, NOW)
			r.B:Shown()
			steps(r.B, 1.3)
			local s = r.B:Inspect()
			local short, long = row(s, "Weekly.1"), row(s, "Weekly.2")
			t.expect(short.Lines).toBe(1)
			t.expect(short.TaskSize).toBe(31)
			t.expect(short.BarFull).toBeCloseTo(Layout.CardBar.Full, 0.001)
			t.expect(long.Lines).toBe(2)
			t.expect(long.TaskSize >= 22 and long.TaskSize <= 26).toBe(true)
			t.expect(long.BarFull < Layout.CardBar.Full and long.BarFull >= 150).toBe(true)
			r.B:Press("Card.Weekly.2")
			steps(r.B, 0.5)
			s = r.B:Inspect()
			t.expect(s.Detail.TitleLines).toBe(2)
			t.expect(s.Detail.TitleSize >= 32 and s.Detail.TitleSize <= 46).toBe(true)
			r.B:Press("Card.Weekly.1")
			steps(r.B, 0.5)
			s = r.B:Inspect()
			t.expect(s.Detail.TitleLines).toBe(1)
			t.expect(s.Detail.TitleSize).toBe(58)
			done(r)
		end)

		t.it("opens on the task a lobby quest row asks for (D28)", function()
			local r = rig()
			r.B:Focus("Weekly", 3)
			r.B:Shown()
			steps(r.B, 1.3)
			t.expect(r.B:Inspect().Selected).toBe("Weekly.3")
			done(r)
		end)

		t.it("closes on B / Backspace / X with its own motion, then goes Back once (M12)", function()
			local r = opened()
			t.expect(r.B:HandleBack()).toBe(true)
			t.expect(r.B:HandleBack()).toBe(true) -- a second press while closing
			steps(r.B, 0.5)
			local backs = 0
			for _, c in r.Calls do
				if c == "Back" then
					backs += 1
				end
			end
			t.expect(backs).toBe(1)
			done(r)
		end)

		t.it("presses the X through UiFx like a click", function()
			local r = opened()
			UiFx.Activate(r.Gui.Missions.Board.Close.CloseBtn)
			steps(r.B, 0.5)
			t.expect(has(r.Calls, "Back")).toBe(true)
			done(r)
		end)

		t.it("leaves no runtime instance after Destroy", function()
			local r = opened()
			r.B:Press("Card.Daily.2")
			steps(r.B, 0.6)
			r.B:Hidden()
			r.B:Destroy()
			for _, d in r.Gui:GetDescendants() do
				if d:GetAttribute(Tasks.RuntimeAttribute) == true then
					t.fail("runtime instance left: " .. d:GetFullName())
				end
			end
			r.Folder:Destroy()
		end)

		t.it("keeps its switches at the plan's ★ values", function()
			t.expect(Motion.InkFx).toBe(false)
			t.expect(Motion.Shine).toBe(true)
			t.expect(Motion.PassSection).toBe(true)
			t.expect(Motion.Counters).toBe(false)
			t.expect(Motion.WeeklyCards).toBe(3)
		end)
	end)

	t.describe("PassController", function()
		t.it("binds Tasks for Version Tasks (Missions otherwise)", function()
			local folder = Instance.new("Folder")
			folder.Name = FOLDER
			folder.Archivable = false
			folder.Parent = ServerStorage
			local g = (template() :: ScreenGui):Clone()
			g.Archivable = false
			g:SetAttribute("Topic", "Pass")
			g.Parent = folder
			PassController:Stop()
			PassController:UseEnv({
				Missions = function(): any return nil end,
				Quests = function(): any return nil end,
				Revealed = function(): boolean return true end,
				ServerNow = function(): number return NOW end,
				Clock = function(): number return 0 end,
				RegisterDefault = function(): boolean return true end,
			})
			PassController:Bind(g)
			local s = PassController:Inspect()
			t.expect(s.Design).toBe("Tasks")
			t.expect(s.Active).toBe("Missions")
			t.expect(type(PassController.OpenTask)).toBe("function")
			PassController:Stop()
			folder:Destroy()
		end)
	end)
end
