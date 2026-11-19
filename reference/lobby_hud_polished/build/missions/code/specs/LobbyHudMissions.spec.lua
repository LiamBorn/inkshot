--!strict
-- Lobby/LobbyHudMissions (2026-11-12, Missions Panel build: reference/lobby_hud_polished/PLAN.md §14, build/missions/
-- CHANGES.md): the lobby's Missions Panel (Figma 2062:140 + [Arrow] 2079:337; Screen.Missions on the live LobbyScreen once
-- swapped, else Drafts.LobbyScreen_PolishedMissions) and its binder LobbyScreen.HudMissions hosted by HudPolished.
-- The user's rules: daily + weekly, the 3 most complete of each (D28 / D29), the % in the ring (D30), the real text in
-- capitals (D31), VIEW ALL MISSIONS opens the Missions page (D34) with the left-end splat, the arrow tucks it away and
-- is remembered (M26 / D42), phones start tucked away with 44 pt targets (D37), every screen keeps it clear of the
-- coins (§14.8), the motions M18 / M21 / M22 / M23 / M24 on the spec's own clock.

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
local HudMissions = require(Lobby.Screens.LobbyScreen.HudMissions)

-- the Missions lobby: the live one once swapped, else the draft
local function template(): ScreenGui?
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

local function mission(id: string, done: number, goal: number, claimed: boolean?, order: number?): HudMissions.Mission
	return { Id = id, Text = id, Done = done, Goal = goal, Claimed = claimed == true, Finished = goal > 0 and done >= goal, Order = order or 1 }
end
local function ids(list: { HudMissions.Mission }): string
	local out = {}
	for _, m in list do
		table.insert(out, m.Id)
	end
	return table.concat(out, ",")
end

-- the plan's sample player (= the Missions page still)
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
local function copyQuests(q: any): any
	local c = table.clone(q)
	c.Slots = {}
	for i, s in q.Slots do
		c.Slots[i] = table.clone(s)
	end
	return c
end

type Clock = { T: number }
local function bind(gui: ScreenGui): (any, Clock, { [string]: any })
	local clock: Clock = { T = 1000 }
	local box: { [string]: any } = { View = sampleView(), Quests = sampleQuests(), Opens = {}, Saved = nil }
	local actions = {
		Open = function(id: string)
			table.insert(box.Opens, id)
		end,
		Has = function(): boolean
			return true
		end,
		Focus = function(): boolean
			return false
		end,
	}
	local binder = HudPolished.new(gui, actions, nil, {
		Clock = function(): number
			return clock.T
		end,
		Corner = false,
		Players = false,
		MissionsData = function(): (any, any)
			return box.View, box.Quests
		end,
		MissionsSettings = {
			Get = function(): string?
				return box.Saved
			end,
			Set = function(value: string)
				box.Saved = value
			end,
		},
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
local function texts(rows: { any }): string
	local out = {}
	for _, r in rows do
		table.insert(out, r.Text)
	end
	return table.concat(out, " | ")
end
-- a copy of the Missions lobby, bound, laid out at `view` (and `device`), opened and at rest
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

	t.describe("HudMissions.top (D28 / D29: the 3 most complete)", function()
		t.it("finished first (unclaimed before claimed), then the highest %, ties = fewest left, then the page's order", function()
			local list = {
				mission("a", 2, 10, false, 1), -- 20 %
				mission("b", 5, 5, true, 2), -- done, claimed
				mission("c", 8, 10, false, 3), -- 80 %
				mission("d", 3, 3, false, 4), -- done, unclaimed
				mission("e", 1, 2, false, 5), -- 50 %, 1 left
				mission("f", 50, 100, false, 6), -- 50 %, 50 left
			}
			t.expect(ids(HudMissions.top(list))).toBe("d,b,c")
			t.expect(ids(HudMissions.top(list, 6))).toBe("d,b,c,e,f,a")
			t.expect(ids(HudMissions.top({ mission("x", 0, 5, false, 2), mission("y", 0, 2, false, 3), mission("z", 0, 2, false, 1) }))).toBe("z,y,x")
		end)
		t.it("never more than 3, never a closer mission left out (property loop)", function()
			local rnd = Random.new(7)
			for _ = 1, 60 do
				local list = {}
				for i = 1, rnd:NextInteger(0, 7) do
					local goal = rnd:NextInteger(1, 20)
					table.insert(list, mission("m" .. i, rnd:NextInteger(0, goal), goal, rnd:NextNumber() < 0.3, i))
				end
				local top = HudMissions.top(list)
				t.expect(#top <= 3 and #top == math.min(3, #list)).toBe(true)
				local shown: { [string]: boolean } = {}
				local lowest = 2
				for _, m in top do
					shown[m.Id] = true
					lowest = math.min(lowest, HudMissions.pct(m))
				end
				for _, m in list do
					if not shown[m.Id] then
						t.expect(HudMissions.pct(m) <= lowest + 1e-9).toBe(true)
					end
				end
			end
		end)
	end)

	t.describe("HudMissions.candidates (the live views)", function()
		t.it("DAILY = the 6 dailies + COMPLETE 3 DAILY CHALLENGES, WEEKLY = the 3 weekly quests + COMPLETE ALL 3 WEEKLY QUESTS, in capitals", function()
			local c = HudMissions.candidates(sampleView(), sampleQuests())
			t.expect(#c.Daily).toBe(7)
			t.expect(#c.Weekly).toBe(4)
			t.expect(c.Day).toBe(20000)
			t.expect(c.Daily[1].Text).toBe("SPLAT 15 ENEMIES")
			t.expect(c.Daily[7].Text).toBe("COMPLETE 3 DAILY CHALLENGES")
			t.expect(c.Weekly[1].Text).toBe("WIN 2 TEAM DEATHMATCH ROUNDS")
			t.expect(c.Weekly[1].Finished and c.Weekly[1].Claimed).toBe(true) -- weekly quests pay on completion
			t.expect(c.Weekly[4].Text).toBe("COMPLETE ALL 3 WEEKLY QUESTS")
			t.expect(texts(HudMissions.top(c.Daily) :: any)).toBe("SPLAT 15 ENEMIES | GET 5 HEAD-HIT SPLATS | BOUNCE OFF A JUMP PAD 10 TIMES")
			t.expect(texts(HudMissions.top(c.Weekly) :: any)).toBe("WIN 2 TEAM DEATHMATCH ROUNDS | INK 3,000P OF TURF | COMPLETE ALL 3 WEEKLY QUESTS")
		end)
		t.it("no views yet: empty lists, no error", function()
			local c = HudMissions.candidates(nil, nil)
			t.expect(#c.Daily + #c.Weekly).toBe(0)
			t.expect(c.Day).toBeNil()
		end)
		t.it("the ring's sprite frame: 0 % top-left, 50 % frame 50, 100 % frame 100", function()
			t.expect(HudMissions.ringOffset(0)).toBe(Vector2.new(0, 0))
			t.expect(HudMissions.ringOffset(0.5)).toBe(Vector2.new(64 * (50 % 11), 64 * math.floor(50 / 11)))
			t.expect(HudMissions.ringOffset(1)).toBe(Vector2.new(64, 576))
			t.expect(HudMissions.ringOffset(2)).toBe(Vector2.new(64, 576))
		end)
	end)

	t.describe("the Missions template (Figma 2062:140 + [Arrow] 2079:337)", function()
		if template() == nil then
			t.skip("Drafts.LobbyScreen_PolishedMissions is not built (build/missions/tools/build_missions.lua)", function() end)
			return
		end
		t.it("Screen.Missions: Dim, Clip.Panel (UIScale) with Body (backing, DAILY / WEEKLY, VIEW ALL) and the arrow, two row templates; anchors 0.5, 0.5; MissionsSize 1.25", function()
			local gui = template() :: ScreenGui
			local host = (gui :: any).Screen.Missions
			for _, path in { "Dim", "Clip.Panel.Scale", "Clip.Panel.Body.Backing", "Clip.Panel.Body.Daily.Header.Title", "Clip.Panel.Body.Weekly.Rows", "Clip.Panel.Body.ViewAll.Bar", "Clip.Panel.Body.ViewAll.Label", "Clip.Panel.Body.ViewAll.Splat", "Clip.Panel.ArrowBtn.Shape", "Clip.Panel.ArrowBtn.Shadow", "Templates.DailyRow.Ring.Arc", "Templates.WeeklyRow.Flood.Text", "Templates.DailyRow.Check.Draw" } do
				local node: Instance? = host
				for part in string.gmatch(path, "[^%.]+") do
					node = if node ~= nil then node:FindFirstChild(part) else nil
				end
				t.expect(node ~= nil).toBe(true)
			end
			t.expect(host.Clip.Panel.Body.Daily.Header.Title.Text).toBe("DAILY")
			t.expect(host.Clip.Panel.Body.ViewAll.Label.Text).toBe("VIEW ALL MISSIONS")
			t.expect(host.Templates.DailyRow.Ring.Arc.ImageRectSize).toBe(Vector2.new(64, 64))
			t.expect(gui:GetAttribute("MissionsSize")).toBeCloseTo(1.25, 1e-6)
			-- (2026-11-13, found on screen) the row templates never draw, and the only buttons are the arrow and the dim (a
			-- picture that is a GuiButton gets UiFx.BindAll's own hover on top of the binder's)
			t.expect(host.Templates.DailyRow.Visible).toBe(false)
			t.expect(host.Templates.WeeklyRow.Visible).toBe(false)
			local buttons = {}
			for _, d in host:GetDescendants() do
				if d:IsA("GuiButton") then
					table.insert(buttons, d.Name)
				end
			end
			table.sort(buttons)
			t.expect(table.concat(buttons, ",")).toBe("ArrowBtn,Dim")
			for _, d in host:GetDescendants() do
				if d:IsA("GuiObject") then
					t.expect(d.AnchorPoint).toBe(Vector2.new(0.5, 0.5))
				end
			end
		end)
	end)

	t.describe("HudMissions in the lobby (HudPolished hosts it)", function()
		if template() == nil then
			t.skip("no Missions template", function() end)
			return
		end
		t.it("M18: after the opening DAILY and WEEKLY show their 3 most complete, the % in each ring, the finished ones done", function()
			local gui, binder, _clock = opened()
			local i = binder:Inspect()
			t.expect(i.HasMissions).toBe(true)
			t.expect(i.MissionsError).toBeNil()
			local m = i.Missions
			t.expect(texts(m.Daily)).toBe("SPLAT 15 ENEMIES | GET 5 HEAD-HIT SPLATS | BOUNCE OFF A JUMP PAD 10 TIMES")
			t.expect(texts(m.Weekly)).toBe("WIN 2 TEAM DEATHMATCH ROUNDS | INK 3,000P OF TURF | COMPLETE ALL 3 WEEKLY QUESTS")
			t.expect(m.Daily[1].Done).toBe("Full")
			t.expect(m.Daily[2].Shown).toBe(80)
			t.expect(m.Daily[3].Shown).toBe(40)
			t.expect(m.Weekly[2].Shown).toBe(35)
			t.expect(m.Weekly[3].Shown).toBe(33)
			for _, r in m.Daily do
				t.expect(r.Visible).toBe(true)
			end
			done(gui, binder)
		end)
		t.it("before the opening nothing shows; the opening lands it within 2 s", function()
			local real = template() :: ScreenGui
			local gui = ScreenCloner.CloneScreen(real, nil, 40)
			local binder, clock = bind(gui)
			binder:Refit(Vector2.new(1920, 1080))
			run(binder, clock, 0.2)
			local panel = (gui :: any).Screen.Missions.Clip.Panel
			t.expect(panel.Body.ViewAll.Visible).toBe(false)
			binder:PlayIntro()
			run(binder, clock, 0.5)
			t.expect(panel.Body.ViewAll.Visible).toBe(false) -- the panel lands after the bar (0.55 s)
			run(binder, clock, 1.5)
			t.expect(panel.Body.ViewAll.Visible).toBe(true)
			done(gui, binder)
		end)
		t.it("M21 / M22: a ring moves to its new %, a finished mission floods and gets its check", function()
			local gui, binder, clock, box = opened()
			local v = copyView(box.View)
			v.Daily[6].Progress = 9 -- the jump pad: 40 -> 90 %
			v.Daily[3].Progress = 5 -- the head-hit splats: done
			v.Daily[3].Done = true
			box.View = v
			run(binder, clock, 0.2)
			local mid = binder:Inspect().Missions
			t.expect(mid.Daily[2].Done).toBe("Complete")
			t.expect(mid.Daily[3].Shown > 40 and mid.Daily[3].Shown < 90).toBe(true)
			run(binder, clock, 2)
			local m = binder:Inspect().Missions
			t.expect(m.Daily[2].Done).toBe("Full")
			t.expect(m.Daily[3].Shown).toBe(90)
			t.expect(m.Stats.Completes).toBe(1)
			t.expect(m.Stats.Progress).toBe(1)
			done(gui, binder)
		end)
		t.it("M23: a closer mission takes a top-3 spot (GET 20 ASSISTS 45 % passes COMPLETE ALL 3 WEEKLY QUESTS 33 %)", function()
			local gui, binder, clock, box = opened()
			local q = copyQuests(box.Quests)
			q.Slots[3].Progress = 9
			box.Quests = q
			run(binder, clock, 1.5)
			local m = binder:Inspect().Missions
			t.expect(texts(m.Weekly)).toBe("WIN 2 TEAM DEATHMATCH ROUNDS | GET 20 ASSISTS | INK 3,000P OF TURF")
			t.expect(m.Weekly[2].Shown).toBe(45)
			t.expect(m.Stats.Reorders >= 1).toBe(true)
			done(gui, binder)
		end)
		t.it("M24: a new day: the daily rows dry and the new ones drop in at 0", function()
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
			t.expect(texts(m.Daily)).toBe("WIN 2 ROUNDS | CAPTURE 2 FLAGS | COMPLETE 3 DAILY CHALLENGES")
			t.expect(m.Daily[1].Shown).toBe(0)
			done(gui, binder)
		end)
		t.it("M26 / D42: the arrow tucks it away (▶, saved \"Tucked\", PLAY's ◀ goes to the arrow) and brings it back", function()
			local gui, binder, clock, box = opened()
			local panel = binder:GetMissions()
			t.expect(binder:Inspect().Missions.PadLeftOfPlay).toBe("Hit")
			panel:SetOpen(false, clock.T)
			run(binder, clock, 0.6)
			local m = binder:Inspect().Missions
			t.expect(m.Open).toBe(false)
			t.expect(m.Out).toBeCloseTo(1, 1e-3)
			t.expect(m.ArrowRotation).toBeCloseTo(0, 1e-3)
			t.expect(box.Saved).toBe("Tucked")
			t.expect(m.PadLeftOfPlay).toBe("ArrowBtn")
			panel:SetOpen(true, clock.T)
			run(binder, clock, 0.6)
			m = binder:Inspect().Missions
			t.expect(m.Out).toBeCloseTo(0, 1e-3)
			t.expect(m.ArrowRotation).toBeCloseTo(180, 1e-3)
			t.expect(box.Saved).toBe("Open")
			done(gui, binder)
		end)
		t.it("D42: a saved \"Tucked\" opens tucked away", function()
			local real = template() :: ScreenGui
			local gui = ScreenCloner.CloneScreen(real, nil, 40)
			local binder, clock, box = bind(gui)
			box.Saved = "Tucked"
			binder:Refit(Vector2.new(1920, 1080))
			binder:PlayIntro()
			run(binder, clock, 2)
			t.expect(binder:Inspect().Missions.Open).toBe(false)
			done(gui, binder)
		end)
		t.it("D34 / E17: VIEW ALL MISSIONS opens the Missions page (Pass) and splats its left end", function()
			local gui, binder, clock, box = opened()
			binder:GetMissions():PressViewAll()
			run(binder, clock, 0.1)
			t.expect(table.find(box.Opens, "Pass") ~= nil).toBe(true)
			t.expect(binder:Inspect().Missions.SplatShown).toBe(true)
			run(binder, clock, 1.5)
			t.expect(binder:Inspect().Missions.SplatShown).toBe(false)
			done(gui, binder)
		end)
		t.it("§14.8 every screen: inside the view, under Roblox's buttons, clear of the coins; phones start tucked away with 44 pt targets", function()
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
				if case.Device == "Phone" then
					t.expect(m.Phone).toBe(true)
					t.expect(m.Open).toBe(false)
					t.expect(m.ArrowSize.X.Offset * m.Scale >= 44 - 1e-6).toBe(true)
					t.expect(m.ViewHitSize.Y.Offset * m.Scale >= 44 - 1e-6).toBe(true)
					t.expect(m.Scale).toBeCloseTo(case.View.Y / 1080 * 1.75, 1e-3)
				else
					t.expect(m.Open).toBe(true)
					t.expect(m.Top >= 64 - 1e-6).toBe(true)
					if case.Device == "TV" then
						t.expect(m.Scale).toBeCloseTo(1.25 * 1.12, 1e-3)
					end
				end
				done(gui, binder)
			end
		end)
		t.it("a lobby without Screen.Missions binds no panel (the rollback)", function()
			local real = template() :: ScreenGui
			local gui = ScreenCloner.CloneScreen(real, nil, 40)
			local host = (gui :: any).Screen:FindFirstChild("Missions")
			if host ~= nil then
				host:Destroy()
			end
			local binder, clock = bind(gui)
			binder:Refit(Vector2.new(1920, 1080))
			binder:PlayIntro()
			run(binder, clock, 0.5)
			local i = binder:Inspect()
			t.expect(i.HasMissions).toBe(false)
			t.expect(i.Missions).toBeNil()
			done(gui, binder)
		end)
		t.it("Destroy removes every row and effect it made", function()
			local gui, binder = opened()
			local rowsHost = (gui :: any).Screen.Missions.Clip.Panel.Body.Daily.Rows
			t.expect(#rowsHost:GetChildren() > 0).toBe(true)
			binder:Destroy()
			t.expect(#rowsHost:GetChildren()).toBe(0)
			SoonBubble.clear()
			gui:Destroy()
		end)
	end)
end
