--!strict
-- Lobby/LobbyHudQuests (2026-11-18, New lobby build: reference/lobby_hud_polished/build/newlobby/CHANGES.md): the new
-- lobby's Quest Progress (Figma NewInkShot 2214:2094 › "Quest Progress" 2336:38; Screen.Quests on the live LobbyScreen
-- once swapped, else Drafts.LobbyScreen_NewLobby) and its binder LobbyScreen.HudQuests hosted by HudPolished.
-- The rules: 2 dailies + 1 weekly, the closest to done (the Missions Panel's D28 / D29), the real text in one line, the
-- count done / goal and the bar = % done, a row click opens the Missions page with the left-end pink splat, hover lifts
-- and shines, every screen keeps it clear of the coins with 44 pt rows on touch, the motions Q1 / Q4 / Q5 / Q6 / Q7 on the
-- spec's own clock.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Lobby = Controllers.LobbyController
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local SoonBubble = require(StarterPlayer.StarterPlayerScripts.Client.UI.SoonBubble)
local HudPolished = require(Lobby.Screens.LobbyScreen.HudPolished)
local HudQuests = require(Lobby.Screens.LobbyScreen.HudQuests)
local HudMissions = require(Lobby.Screens.LobbyScreen.HudMissions)

-- the new lobby: the live one once swapped, else the draft
local function template(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	if folder == nil then
		return nil
	end
	local live = folder:FindFirstChild("LobbyScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:FindFirstChild("Screen") ~= nil and (live :: any).Screen:FindFirstChild("Quests") ~= nil then
		return live
	end
	local drafts = folder:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("LobbyScreen_NewLobby") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end
-- the Missions Panel lobby it replaces (live before the swap, parked after it)
local function missionsTemplate(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	if folder == nil then
		return nil
	end
	local live = folder:FindFirstChild("LobbyScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:FindFirstChild("Screen") ~= nil and (live :: any).Screen:FindFirstChild("Missions") ~= nil then
		return live
	end
	local drafts = folder:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("LobbyScreen_PolishedMissions") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

local function q(kind: string, id: string, done: number, goal: number, claimed: boolean?, order: number?): HudQuests.Quest
	return { Id = id, Kind = kind, Text = id, Done = done, Goal = goal, Claimed = claimed == true, Finished = goal > 0 and done >= goal, Order = order or 1 }
end
local function texts(list: { any }): string
	local out = {}
	for _, r in list do
		table.insert(out, r.Text)
	end
	return table.concat(out, " | ")
end

-- the Missions Panel spec's sample player
local function sampleView(): any
	return {
		Day = 20000,
		Daily = {
			{ Slot = 1, Id = "Splat", Title = "Splat 15 enemies", Progress = 15, Target = 15, Done = true, Claimed = false },
			{ Slot = 2, Id = "Turf", Title = "Ink 1,000p of turf", Progress = 135, Target = 1000 },
			{ Slot = 3, Id = "Head", Title = "Get 5 head-hit splats", Progress = 4, Target = 5 },
			{ Slot = 4, Id = "Dmg", Title = "Deal 2,500 damage", Progress = 63, Target = 2500 },
			{ Slot = 5, Id = "Coins", Title = "Earn 500 coins from rounds", Progress = 120, Target = 500 },
			{ Slot = 6, Id = "Pad", Title = "Bounce off a jump pad 10 times", Progress = 4, Target = 10 },
		},
		Special = {
			{ Slot = 1, Id = "Daily3", Title = "Complete 3 daily challenges", Progress = 0, Target = 3 },
			{ Slot = 2, Id = "Weekly3", Title = "Complete all 3 weekly quests", Progress = 1, Target = 3 },
		},
	}
end
local function sampleQuests(): any
	return {
		Week = 1,
		Slots = {
			{ Template = "WinTDM", Text = "Win 2 Team Deathmatch rounds", Progress = 2, Target = 2, Done = true, Paid = true },
			{ Template = "Turf", Text = "Ink 3,000p of turf", Progress = 1050, Target = 3000 },
			{ Template = "Assist", Text = "Get 20 assists", Progress = 3, Target = 20 },
		},
	}
end
local function copyView(view: any): any
	local v = table.clone(view)
	v.Daily = {}
	for i, r in view.Daily do
		v.Daily[i] = table.clone(r)
	end
	v.Special = {}
	for i, r in view.Special do
		v.Special[i] = table.clone(r)
	end
	return v
end

type Clock = { T: number }
local function bind(gui: ScreenGui): (any, Clock, { [string]: any })
	local clock: Clock = { T = 1000 }
	local box: { [string]: any } = { View = sampleView(), Quests = sampleQuests(), Opens = {}, Deploys = 0 }
	local actions = {
		Open = function(id: string)
			table.insert(box.Opens, id)
		end,
		SpawnAction = function(): string
			return "Matchmaking" -- as the live lobby: PLAY opens the Gamemodes screen
		end,
		Deploy = function()
			box.Deploys += 1
		end,
		Has = function(): boolean
			return true
		end,
		Focus = function(): boolean
			return false
		end,
	}
	box.Actions = actions -- (2026-11-19, D28) a case adds actions.OpenTask
	local binder = HudPolished.new(gui, actions, nil, {
		Clock = function(): number
			return clock.T
		end,
		Corner = false,
		Players = false,
		MissionsData = function(): (any, any)
			return box.View, box.Quests
		end,
	})
	return binder, clock, box
end
local function run(binder: any, clock: Clock, seconds: number)
	local frames = math.max(1, math.ceil(seconds * 60 - 1e-6))
	for _ = 1, frames do
		clock.T += seconds / frames
		binder:Step(clock.T)
	end
end
-- a copy of the new lobby, bound, laid out at `view` (and `device`), opened and at rest
local function opened(view: Vector2?, device: string?): (ScreenGui, any, Clock, { [string]: any })
	local real = template() :: ScreenGui
	local gui = ScreenCloner.CloneScreen(real, nil, 40)
	gui:SetAttribute("ForceDevice", device)
	local binder, clock, box = bind(gui)
	binder:Refit(view or Vector2.new(1920, 1080))
	run(binder, clock, 0.1)
	binder:PlayIntro()
	run(binder, clock, 2.5)
	return gui, binder, clock, box
end
local function done(gui: ScreenGui, binder: any)
	binder:Destroy()
	SoonBubble.clear()
	gui:Destroy()
end
local function at(root: Instance, path: string): any
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

return function(t: TestKit.Context)
	local savedManual = SoonBubble.Manual
	t.beforeEach(function()
		SoonBubble.Manual = true
		UiFx.ResetConfiguration()
		UiFx.Configure({ PlaySound = function(_cue: string) end, ReducedMotion = false })
	end)
	t.afterEach(function()
		SoonBubble.clear()
		SoonBubble.Manual = savedManual
		UiFx.ResetConfiguration()
	end)

	t.describe("HudQuests.pick (2 dailies + 1 weekly, the closest to done)", function()
		t.it("the sample player: Splat 15 enemies, Get 5 head-hit splats, Win 2 Team Deathmatch rounds (dailies first, each in its own case)", function()
			local list, day = HudQuests.pick(sampleView(), sampleQuests())
			t.expect(texts(list)).toBe("Splat 15 enemies | Get 5 head-hit splats | Win 2 Team Deathmatch rounds")
			t.expect(list[1].Kind .. "," .. list[2].Kind .. "," .. list[3].Kind).toBe("Daily,Daily,Weekly")
			t.expect(day).toBe(20000)
		end)
		t.it("a side with too few fills from the other; no views = no rows", function()
			local onlyWeekly = HudQuests.pick(nil, sampleQuests())
			t.expect(#onlyWeekly).toBe(3)
			t.expect(onlyWeekly[1].Kind).toBe("Weekly")
			local onlyDaily = HudQuests.pick({ Day = 20000, Daily = sampleView().Daily }, nil) -- (no specials: the weekly special is a weekly)
			t.expect(#onlyDaily).toBe(3)
			t.expect(onlyDaily[3].Kind).toBe("Daily")
			t.expect(onlyDaily[3].Text).toBe("Bounce off a jump pad 10 times")
			local none = HudQuests.pick(nil, nil)
			t.expect(#none).toBe(0)
		end)
		t.it("the same order as the Missions Panel's rule (HudMissions.top), never a closer quest left out (property loop)", function()
			local rnd = Random.new(11)
			for _ = 1, 60 do
				local list = {}
				for i = 1, rnd:NextInteger(0, 7) do
					local goal = rnd:NextInteger(1, 20)
					table.insert(list, q("Daily", "m" .. i, rnd:NextInteger(0, goal), goal, rnd:NextNumber() < 0.3, i))
				end
				local mine = HudQuests.rank(list)
				local theirs = HudMissions.top(list :: any, #list)
				local a, b = {}, {}
				for i, m in mine do
					a[i] = m.Id
				end
				for i, m in theirs do
					b[i] = m.Id
				end
				t.expect(table.concat(a, ",")).toBe(table.concat(b, ","))
			end
		end)
		t.it("D28: each quest knows its TASKS task, by TASKS' own rule (Daily / Special: the row's Slot, else its place; Weekly: its place)", function()
			local function tasksOf(data: any): { [string]: string }
				local out: { [string]: string } = {}
				for _, side in { data.Daily, data.Weekly } do
					for _, m in side do
						out[m.Id] = tostring(m.TaskKind) .. "." .. tostring(m.TaskSlot)
					end
				end
				return out
			end
			local got = tasksOf(HudQuests.candidates(sampleView(), sampleQuests()))
			t.expect(got["D1:Splat"]).toBe("Daily.1")
			t.expect(got["D6:Pad"]).toBe("Daily.6")
			t.expect(got["S:Daily3"]).toBe("Special.1")
			t.expect(got["W1:WinTDM"]).toBe("Weekly.1")
			t.expect(got["W3:Assist"]).toBe("Weekly.3")
			t.expect(got["S:Weekly3"]).toBe("Special.2")
			-- no usable Slot: the row's place
			local loose = copyView(sampleView())
			loose.Daily[2].Slot = nil
			loose.Special[2].Slot = 0
			local seen = tasksOf(HudQuests.candidates(loose, nil))
			t.expect(seen["D2:Turf"]).toBe("Daily.2")
			t.expect(seen["S:Weekly3"]).toBe("Special.2")
			-- every task is a row of the TASKS page on the same data (TasksLayout.rows), when TASKS is in the place
			local pass = Controllers:FindFirstChild("PassController")
			local tasks = if pass ~= nil then pass:FindFirstChild("Tasks") else nil
			local layout = if tasks ~= nil then tasks:FindFirstChild("TasksLayout") else nil
			if layout ~= nil and layout:IsA("ModuleScript") then
				local TasksLayout = require(layout) :: any
				for _, pair in { { sampleView(), sampleQuests() }, { loose, nil } } do
					local keys: { [string]: boolean } = {}
					for _, row in TasksLayout.rows(pair[1], pair[2]) do
						keys[tostring(row.Kind) .. "." .. tostring(row.Slot)] = true
					end
					for id, key in tasksOf(HudQuests.candidates(pair[1], pair[2])) do
						t.expect(id .. " " .. key .. " " .. tostring(keys[key] == true)).toBe(id .. " " .. key .. " true")
					end
				end
			end
		end)
	end)

	t.describe("counts, bar and text fit", function()
		t.it("done / goal: 1/15, 1,250/2,500, 12.5K/20K, 1.2M/2M; never past the goal", function()
			t.expect(HudQuests.countText(1, 15)).toBe("1/15")
			t.expect(HudQuests.countText(1250, 2500)).toBe("1,250/2,500")
			t.expect(HudQuests.countText(12500, 20000)).toBe("12.5K/20K")
			t.expect(HudQuests.countText(1234567, 2000000)).toBe("1.2M/2M")
			t.expect(HudQuests.countText(3, 2)).toBe("2/2")
			t.expect(HudQuests.countText(0, 0)).toBe("0/0")
		end)
		t.it("the bar: Figma's 212.2 px with a short count; a longer count pushes the bar's end left, 8.8 px apart", function()
			local left, track = HudQuests.barLayout(29)
			t.expect(left).toBeCloseTo(258, 1e-6)
			t.expect(track).toBeCloseTo(212.2, 1e-6)
			local left2, track2 = HudQuests.barLayout(80)
			t.expect(left2).toBeCloseTo(212, 1e-6)
			t.expect(track2).toBeCloseTo(212 - 8.8 - 37, 1e-6)
		end)
		t.it("the text: Figma's 19.53 px when it fits, smaller for a long quest (never under 13)", function()
			local size, fits = HudQuests.fitText("Get 15 wins")
			t.expect(size).toBeCloseTo(19.53, 1e-6)
			t.expect(fits).toBe(true)
			local long, _ = HudQuests.fitText("Win a Capture the Flag round on Tidewater")
			t.expect(long < 19.53 and long >= 13).toBe(true)
		end)
	end)

	t.describe("the Quests template (Figma 2336:38)", function()
		if template() == nil then
			t.skip("Drafts.LobbyScreen_NewLobby is not built (build/newlobby/tools/build_newlobby.lua)", function() end)
			return
		end
		t.it("Screen.Quests: Panel (UIScale) with Rows, Gift, Fx and a hidden Row template (card, shine, flash, tag, text, bar, count, splat); Luckiest Guy; no buttons; anchors 0.5, 0.5; QuestsSize 1.25", function()
			local gui = template() :: ScreenGui
			local host = (gui :: any).Screen.Quests
			for _, path in { "Panel.Scale", "Panel.Rows", "Panel.Gift.Pose", "Panel.Fx", "Templates.Row.Pose", "Templates.Row.Card", "Templates.Row.Shine.Band", "Templates.Row.Flash", "Templates.Row.Tag", "Templates.Row.Text", "Templates.Row.Track.Fill", "Templates.Row.Count.Pose", "Templates.Row.Splat" } do
				t.expect(at(host, path) ~= nil).toBe(true)
			end
			t.expect(host.Templates.Row.Visible).toBe(false)
			t.expect(host:GetAttribute("LayoutDecor")).toBe(true)
			for _, name in { "Tag", "Text", "Count" } do
				t.expect(host.Templates.Row[name].FontFace.Family).toBe(Font.fromEnum(Enum.Font.LuckiestGuy).Family)
			end
			t.expect(host.Templates.Row.Tag.Rotation).toBe(-90)
			t.expect(gui:GetAttribute("QuestsSize")).toBeCloseTo(1.25, 1e-6)
			-- (2026-11-20, lobby UI scale pass L1) phones 1.75: at 1.45 the rows drew at 7.7-9.9 pt; the old pick is kept
			t.expect(gui:GetAttribute("QuestsPhoneSize")).toBeCloseTo(1.75, 1e-6)
			t.expect(gui:GetAttribute("QuestsPhoneSizeBefore")).toBeCloseTo(1.45, 1e-6)
			for _, d in host:GetDescendants() do
				t.expect(d:IsA("GuiButton")).toBe(false) -- the binder makes the hit buttons
				if d:IsA("GuiObject") then
					t.expect(d.AnchorPoint).toBe(Vector2.new(0.5, 0.5))
				end
			end
			t.expect((gui :: any).Screen:FindFirstChild("Missions")).toBeNil()
		end)
	end)

	t.describe("HudQuests in the lobby (HudPolished hosts it)", function()
		if template() == nil then
			t.skip("no new lobby template", function() end)
			return
		end
		t.it("Q1: after the opening the 3 rows show (DAILY, DAILY, WEEKLY) with their text, count and bar; the gift is on", function()
			local gui, binder = opened()
			local i = binder:Inspect()
			t.expect(i.HasMissions).toBe(true)
			t.expect(i.Panel).toBe("Quests")
			t.expect(i.MissionsError).toBeNil()
			local m = i.Missions
			t.expect(m.Design).toBe("QuestProgress")
			t.expect(texts(m.Rows)).toBe("Splat 15 enemies | Get 5 head-hit splats | Win 2 Team Deathmatch rounds")
			t.expect(m.Rows[1].Tag .. "," .. m.Rows[2].Tag .. "," .. m.Rows[3].Tag).toBe("DAILY,DAILY,WEEKLY")
			t.expect(m.Rows[1].Count).toBe("15/15")
			t.expect(m.Rows[2].Count).toBe("4/5")
			t.expect(m.Rows[3].Count).toBe("2/2")
			t.expect(m.Rows[2].Shown).toBeCloseTo(0.8, 1e-3)
			t.expect(m.Rows[2].FillWidth).toBeCloseTo(0.8 * m.Rows[2].TrackWidth, 1) -- (UDim2 offsets are whole px)
			for _, r in m.Rows do
				t.expect(r.Visible).toBe(true)
			end
			t.expect(m.GiftShown).toBe(true)
			done(gui, binder)
		end)
		t.it("before the opening nothing shows; the opening lands it within 2 s", function()
			local real = template() :: ScreenGui
			local gui = ScreenCloner.CloneScreen(real, nil, 40)
			local binder, clock = bind(gui)
			binder:Refit(Vector2.new(1920, 1080))
			run(binder, clock, 0.2)
			local panel = (gui :: any).Screen.Quests.Panel
			t.expect(#panel.Rows:GetChildren()).toBe(0) -- no rows and no gift before the opening
			t.expect(panel.Gift.Visible).toBe(false)
			binder:PlayIntro()
			run(binder, clock, 0.5)
			t.expect(panel.Visible).toBe(false) -- it lands after the bar (0.55 s)
			run(binder, clock, 1.5)
			t.expect(panel.Visible).toBe(true)
			done(gui, binder)
		end)
		t.it("Q4 / Q5: a bar grows to its new %, a finished quest fills, flashes and bursts", function()
			local gui, binder, clock, box = opened()
			local v = copyView(box.View)
			v.Daily[3].Progress = 5 -- Get 5 head-hit splats: done
			v.Daily[3].Done = true
			box.View = v
			run(binder, clock, 0.15)
			local mid = binder:Inspect().Missions
			t.expect(mid.Rows[2].Completing).toBe(true)
			run(binder, clock, 1.5)
			local m = binder:Inspect().Missions
			t.expect(m.Rows[2].Count).toBe("5/5")
			t.expect(m.Rows[2].Shown).toBeCloseTo(1, 1e-3)
			t.expect(m.Stats.Completes).toBe(1)
			-- progress on a shown row
			local v2 = copyView(box.View)
			v2.Daily[3].Done = false
			v2.Daily[3].Progress = 6
			v2.Daily[3].Target = 10
			box.View = v2
			run(binder, clock, 1.5)
			m = binder:Inspect().Missions
			t.expect(m.Stats.Progress >= 1).toBe(true)
			done(gui, binder)
		end)
		t.it("Q6: a closer quest takes a spot (Bounce off a jump pad 90 % passes Get 5 head-hit splats 80 %)", function()
			local gui, binder, clock, box = opened()
			local v = copyView(box.View)
			v.Daily[6].Progress = 9
			box.View = v
			run(binder, clock, 1.5)
			local m = binder:Inspect().Missions
			t.expect(texts(m.Rows)).toBe("Splat 15 enemies | Bounce off a jump pad 10 times | Win 2 Team Deathmatch rounds")
			t.expect(m.Rows[2].Shown).toBeCloseTo(0.9, 1e-3)
			t.expect(m.Stats.Reorders >= 1).toBe(true)
			done(gui, binder)
		end)
		t.it("Q7: a new day: the daily rows dry and the new ones drop in at 0; the weekly stays", function()
			local gui, binder, clock, box = opened()
			box.View = {
				Day = 20001,
				Daily = {
					{ Slot = 1, Id = "Win", Title = "Win 2 rounds", Progress = 0, Target = 2 },
					{ Slot = 2, Id = "Swim", Title = "Swim 1,000 studs as a squid", Progress = 0, Target = 1000 },
					{ Slot = 3, Id = "Flags", Title = "Capture 2 flags", Progress = 0, Target = 2 },
				},
				Special = { { Slot = 1, Id = "Daily3", Title = "Complete 3 daily challenges", Progress = 0, Target = 3 }, box.View.Special[2] },
			}
			run(binder, clock, 1.5)
			local m = binder:Inspect().Missions
			t.expect(m.Stats.Resets).toBe(1)
			t.expect(texts(m.Rows)).toBe("Win 2 rounds | Capture 2 flags | Win 2 Team Deathmatch rounds")
			t.expect(m.Rows[1].Shown).toBeCloseTo(0, 1e-6)
			done(gui, binder)
		end)
		t.it("a row click opens the Missions page (Pass) and splats the row's left end; hover lifts it and one shine passes", function()
			local gui, binder, clock, box = opened()
			local panel = binder:GetMissions()
			local hits = panel:GetParts().Hits
			local handle = UiFx.Get(hits[1]) :: any
			handle.StateChanged:Fire("Hot")
			run(binder, clock, 0.1)
			local m = binder:Inspect().Missions
			t.expect(m.Hover[1] > 0.3).toBe(true)
			t.expect(m.Rows[1].Shine).toBe(true)
			run(binder, clock, 0.4)
			m = binder:Inspect().Missions
			t.expect(m.Rows[1].Scale).toBeCloseTo(HudQuests.Motion.Hover.Grow, 1e-3)
			t.expect(m.Rows[1].Shine).toBe(false) -- one pass
			handle.StateChanged:Fire("Idle")
			panel:Press(2)
			run(binder, clock, 0.1)
			t.expect(table.find(box.Opens, "Pass") ~= nil).toBe(true)
			t.expect(binder:Inspect().Missions.Rows[2].Splat).toBe(true)
			run(binder, clock, 1.5)
			t.expect(binder:Inspect().Missions.Rows[2].Splat).toBe(false)
			done(gui, binder)
		end)
		t.it("D28: a row click opens TASKS on that row's quest (actions.OpenTask kind + slot, no second open); without OpenTask, Edit opens the Pass page as before", function()
			local gui, binder, clock, box = opened()
			local panel = binder:GetMissions()
			local asked: { string } = {}
			box.Actions.OpenTask = function(kind: string, slot: number)
				table.insert(asked, kind .. "." .. tostring(slot))
			end
			box.Opens = {}
			local rows = binder:Inspect().Missions.Rows
			t.expect(tostring(rows[1].Task) .. " " .. tostring(rows[2].Task) .. " " .. tostring(rows[3].Task)).toBe("Daily.1 Daily.3 Weekly.1")
			for i = 1, 3 do
				panel:Press(i)
				run(binder, clock, 0.1)
			end
			-- the sample player's rows: Splat 15 enemies (Daily 1), Get 5 head-hit splats (Daily 3), Win 2 Team Deathmatch rounds (Weekly 1)
			t.expect(table.concat(asked, " ")).toBe("Daily.1 Daily.3 Weekly.1")
			t.expect(#box.Opens).toBe(0) -- OpenTask opens the page itself
			local m = binder:Inspect().Missions
			t.expect(m.Stats.Tasks).toBe(3)
			t.expect(m.LastTask).toBe("Weekly.1")
			t.expect(m.Rows[3].Splat).toBe(true) -- the press still splats the row's left end
			box.Actions.OpenTask = nil
			panel:Press(2)
			run(binder, clock, 0.1)
			t.expect(table.concat(box.Opens, " ")).toBe("Pass") -- Edit without the hook: never the live PassController
			done(gui, binder)
		end)
		t.it("pad: ◀ from PLAY reaches the bottom row, which goes ▼ to the coins' +", function()
			local gui, binder = opened()
			local m = binder:Inspect().Missions
			t.expect(m.PadLeftOfPlay).toBe("Slot3")
			local hits = binder:GetMissions():GetParts().Hits
			t.expect(hits[3].NextSelectionDown ~= nil).toBe(true)
			t.expect(hits[1].NextSelectionDown).toBe(hits[2])
			done(gui, binder)
		end)
		t.it("every screen: inside the view, under Roblox's buttons, clear of the coins; touch rows >= 44 pt", function()
			local cases = {
				{ View = Vector2.new(1920, 1080), Device = nil },
				{ View = Vector2.new(2520, 1080), Device = nil },
				{ View = Vector2.new(1024, 768), Device = "Tablet" },
				{ View = Vector2.new(1920, 1080), Device = "TV" },
				{ View = Vector2.new(844, 390), Device = "Phone" },
				{ View = Vector2.new(667, 375), Device = "Phone" },
			}
			for _, case in cases do
				local gui, binder = opened(case.View, case.Device)
				local i = binder:Inspect()
				local m = i.Missions
				t.expect(m.Top >= 0 and m.Bottom <= case.View.Y).toBe(true)
				local coins = i.Sections.Currency
				local coinsTop = coins.Centre.Y - coins.Size.Y / 2
				t.expect(m.Bottom <= coinsTop + 1e-6).toBe(true)
				if case.Device == "Phone" or case.Device == "Tablet" then
					t.expect(HudQuests.Geometry.Row.Y * m.Scale >= 44 - 1e-6).toBe(true)
					t.expect(m.HitSize.Y.Offset * m.Scale >= 44 - 1e-6).toBe(true)
				end
				t.expect(m.Phone).toBe(case.Device == "Phone")
				done(gui, binder)
			end
		end)
		t.it("rollback: the Missions Panel lobby still binds HudMissions", function()
			local real = missionsTemplate()
			if real == nil then
				return
			end
			local gui = ScreenCloner.CloneScreen(real, nil, 40)
			local binder, clock = bind(gui)
			binder:Refit(Vector2.new(1920, 1080))
			binder:PlayIntro()
			run(binder, clock, 2)
			local i = binder:Inspect()
			t.expect(i.Panel).toBe("Missions")
			t.expect(i.Missions.Design).toBe(HudMissions.Design)
			done(gui, binder)
		end)
		t.it("the green PLAY (Figma 2336:78): rim + plate pictures, the shine runs through the plate's mask, hover keeps Figma's colours, a press pops and opens Gamemodes; SpawnSize 1.25", function()
			local real = template() :: ScreenGui
			t.expect(real:GetAttribute("SpawnSize")).toBeCloseTo(1.25, 1e-6)
			t.expect(real:GetAttribute("SpawnDesign")).toBe("PlayGreen")
			local fillT = at(real, "Screen.SpawnBtn.Body.Fill")
			t.expect(fillT ~= nil and fillT:IsA("ImageLabel")).toBe(true)
			t.expect(type(fillT:GetAttribute("ShineMask"))).toBe("string")
			t.expect(at(real, "Screen.SpawnBtn.Body.Border").Image ~= "").toBe(true)
			local text = at(real, "Screen.SpawnBtn.Title.Text") :: TextLabel
			t.expect(text.FontFace.Family).toBe(Font.fromEnum(Enum.Font.LuckiestGuy).Family)
			local outline = text:FindFirstChildOfClass("UIStroke")
			t.expect(outline ~= nil and outline.Color:ToHex():upper()).toBe("058A62")
			local gui, binder, clock, box = opened()
			local band = at(gui, "Screen.SpawnBtn.Body.Fill.SweepShine")
			t.expect(band ~= nil and band:IsA("ImageLabel")).toBe(true) -- masked, so it stays inside the slant
			local seen = false
			for _ = 1, 40 do
				run(binder, clock, 0.05)
				seen = seen or band.Visible
			end
			t.expect(seen).toBe(true)
			local handle = UiFx.Get(at(gui, "Screen.SpawnBtn")) :: any
			handle.StateChanged:Fire("Hot")
			run(binder, clock, 0.4)
			local i = binder:Inspect()
			t.expect(i.Play.Border:ToHex():upper()).toBe("FFFFFF") -- the rim picture untinted (no lime on hover)
			handle.StateChanged:Fire("Idle")
			box.Opens = {}
			UiFx.Activate(at(gui, "Screen.SpawnBtn"))
			local lo, hi = 9, 0
			for _ = 1, 20 do
				run(binder, clock, 0.02)
				local k = binder:Inspect().Play.Scale
				lo, hi = math.min(lo, k), math.max(hi, k)
			end
			t.expect(lo < 0.96 and hi > 1.04).toBe(true)
			t.expect(table.find(box.Opens, "Gamemodes") ~= nil).toBe(true) -- PLAY opens the Gamemodes screen
			t.expect(box.Deploys).toBe(0)
			done(gui, binder)
		end)
		t.it("the coin / gem counters (Figma 2368:245 / 2356:223): pills, Luckiest Guy counters, the + buttons with shine masks; every lobby text is Luckiest Guy", function()
			local real = template() :: ScreenGui
			for _, name in { "Coins", "Gems" } do
				local row = at(real, "Screen.Currency." .. name)
				t.expect(row:FindFirstChild("Pill") ~= nil and row:FindFirstChild("Holder") == nil).toBe(true)
				t.expect(row.Counter.FontFace.Family).toBe(Font.fromEnum(Enum.Font.LuckiestGuy).Family)
				t.expect(type(row.AddBtn:GetAttribute("ShineMask"))).toBe("string")
				t.expect(row.AddBtn:FindFirstChild("Icon")).toBeNil()
			end
			t.expect(real:GetAttribute("TextFont")).toBe("Luckiest")
			t.expect(real:GetAttribute("LabelFont")).toBe("Luckiest")
			local others = {}
			for _, d in (real :: any).Screen:GetDescendants() do
				if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.FontFace.Family ~= Font.fromEnum(Enum.Font.LuckiestGuy).Family then
					table.insert(others, d:GetFullName())
				end
			end
			t.expect(table.concat(others, ", ")).toBe("")
			-- +250 floats in Luckiest Guy beside the coins
			local gui, binder, clock = opened()
			binder:SetCurrency(14250, 120)
			run(binder, clock, 0.2)
			binder:SetCurrency(14500, 120)
			run(binder, clock, 0.2)
			local float: TextLabel? = nil
			for _, d in gui:GetDescendants() do
				if d.Name == "GainFloat" and d:IsA("TextLabel") then
					float = d
				end
			end
			if float ~= nil then
				t.expect(float.FontFace.Family).toBe(Font.fromEnum(Enum.Font.LuckiestGuy).Family)
			end
			done(gui, binder)
		end)
		t.it("Destroy leaves nothing behind (rows, hits, drops)", function()
			local gui, binder = opened()
			local host = (gui :: any).Screen.Quests
			binder:Destroy()
			t.expect(#host.Panel.Rows:GetChildren()).toBe(0)
			t.expect(host.Panel:FindFirstChild("Hits")).toBeNil()
			gui:Destroy()
		end)
	end)
end
