--!strict
-- Hud/Leaderboard (2026-10-10, user request: the Leaderboard&Quests screen live in the gameplay, held on Tab;
-- reference/leaderboard_live/CHANGES.md): the list's content and order (Screens/LeaderboardScreen.sections / layout),
-- the binder on DETACHED, script-free copies of the live LeaderboardQuestsScreen (team bars, every player, the
-- viewer's highlight, the canvas, the quests panel untouched), MatchHud's policy and wiring (Tab held: the board; not
-- over the map, not outside a round) and the input (the map on M only, Tab free, the key caps).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchScore = require(ReplicatedStorage.Shared.Modes.MatchScore)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local Bindings = require(MatchHudFolder.Bindings)
local GameplayScreen = require(MatchHudFolder.Screens.GameplayScreen)
local KeyHints = require(MatchHudFolder.KeyHints)
local LeaderboardScreen = require(MatchHudFolder.Screens.LeaderboardScreen)
local MatchHud = require(MatchHudFolder)
local Store = require(MatchHudFolder.Store)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local ScreenPolicy = require(Controllers.UiScreens.ScreenPolicy)

local ATTR = Keys.CombatantAttributes
local SCREENS = Keys.UiScreens
local BOARD = "LeaderboardQuestsScreen"
local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")
local ME = 7 -- the viewer: on team 2 (Magenta), so their team comes first

local function copy(host: Instance): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local found = if folder ~= nil then folder:FindFirstChild(BOARD) else nil
	return if found ~= nil and found:IsA("ScreenGui") then ScreenCloner.CloneScreen(found, host) else nil
end

-- 10 v 10 (TestingMap's size): ids 1-10 Lime (team 1), 11-20 Magenta (team 2); kills fall with the id (2 deaths, 1
-- assist each: score = 100 x kills), so a section is in id order; the viewer (ME = 7) moves to team 2 with no kills.
local function world(modeId: string?): Store.Store
	local store = Store.new()
	store:SetTeam(1, "Lime", LIME)
	store:SetTeam(2, "Magenta", MAGENTA)
	for id = 1, 20 do
		store:ApplyAttribute(id, ATTR.DisplayName, "Player" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id <= 10 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, 30 - id)
		store:ApplyAttribute(id, ATTR.Deaths, 2)
		store:ApplyAttribute(id, ATTR.Assists, 1)
	end
	-- the viewer is on team 2, last of it by score (scrolled into view when the board opens)
	store:ApplyAttribute(ME, ATTR.TeamId, 2)
	store:ApplyAttribute(ME, ATTR.Kills, 0)
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, ME)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	store:OnMatchState({
		MatchId = "m1",
		Phase = "Playing",
		ModeId = modeId or "TeamDeathmatch",
		MapId = "TestingMap",
		Overtime = false,
		Data = {},
	})
	return store
end

local function ids(section: LeaderboardScreen.Section): { number }
	local list = {}
	for _, row in section.Rows do
		table.insert(list, row.Id)
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("LeaderboardScreen.sections (pure)", function()
		t.it("lists every player by team, the viewer's team first, best first by the round's match score", function()
			local store = world()
			local sections = LeaderboardScreen.sections(store)
			t.expect(#sections).toBe(2)
			t.expect(sections[1].TeamId).toBe(2) -- the viewer's team
			t.expect(sections[1].Name).toBe("Magenta")
			t.expect(sections[1].Color).toBe(MAGENTA)
			t.expect(sections[2].TeamId).toBe(1)
			t.expect(#sections[1].Rows + #sections[2].Rows).toBe(20)
			t.expect(ids(sections[1])).toEqual({ 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, ME })
			t.expect(ids(sections[2])).toEqual({ 1, 2, 3, 4, 5, 6, 8, 9, 10 })
			for _, section in sections do
				local totals = { Score = 0, Kills = 0, Deaths = 0, Assists = 0 }
				for index, row in section.Rows do
					local entry = store:Get(row.Id) :: Store.Combatant
					t.expect(row.Name).toBe("Player" .. row.Id)
					t.expect(row.Kills).toBe(entry.Kills)
					t.expect(row.Deaths).toBe(entry.Deaths)
					t.expect(row.Assists).toBe(entry.Assists)
					t.expect(row.Score).toBe(MatchScore.score({ Kills = entry.Kills, Deaths = entry.Deaths, Assists = entry.Assists }))
					t.expect(row.You).toBe(row.Id == ME)
					if index > 1 then
						t.expect(row.Score <= section.Rows[index - 1].Score).toBe(true)
					end
					totals.Score += row.Score
					totals.Kills += row.Kills
					totals.Deaths += row.Deaths
					totals.Assists += row.Assists
				end
				t.expect(section.Totals).toEqual(totals)
			end
		end)

		t.it("re-ranks on new kills, drops leavers and keeps an empty team's bar", function()
			local store = world()
			store:ApplyAttribute(ME, ATTR.Kills, 40)
			t.expect(LeaderboardScreen.sections(store)[1].Rows[1].Id).toBe(ME)
			store:MarkRemoved(11)
			t.expect(table.find(ids(LeaderboardScreen.sections(store)[1]), 11)).toBeNil()
			for id = 1, 10 do
				if id ~= ME then -- the viewer (moved to team 2) stays
					store:MarkRemoved(id)
				end
			end
			local sections = LeaderboardScreen.sections(store)
			t.expect(#sections).toBe(2)
			t.expect(sections[2].TeamId).toBe(1)
			t.expect(#sections[2].Rows).toBe(0)
			t.expect(sections[2].Totals).toEqual({ Score = 0, Kills = 0, Deaths = 0, Assists = 0 })
		end)

		t.it("counts Capture the Flag captures and lists free-for-all modes as one list without team bars", function()
			local ctf = world("CaptureTheFlag")
			ctf:OnScores({ MatchId = "m1", Hidden = false, Teams = {}, Combatants = { { Id = 20, Score = 9 } } })
			local first = LeaderboardScreen.sections(ctf)[1].Rows[1]
			t.expect(first.Id).toBe(20) -- 9 captures x 300 beat 19 kills x 100
			t.expect(first.Captures).toBe(9)
			local ffa = LeaderboardScreen.sections(world("FreeForAll"))
			t.expect(#ffa).toBe(1)
			t.expect(ffa[1].Name).toBeNil()
			t.expect(#ffa[1].Rows).toBe(20)
		end)
	end)

	t.describe("LeaderboardScreen.layout (pure)", function()
		t.it("stacks a team bar, its rows, then the next team with the gaps", function()
			local sections: { LeaderboardScreen.Section } = {
				{ TeamId = 1, Name = "A", Color = LIME, Rows = { {} :: any, {} :: any }, Totals = {} :: any },
				{ TeamId = 2, Name = "B", Color = MAGENTA, Rows = { {} :: any }, Totals = {} :: any },
			}
			local metrics = { RowHeight = 50, HeaderHeight = 40, PadTop = 6, PadBottom = 8, RowGap = 21, HeaderGap = 10, SectionGap = 26 }
			local slots, content = LeaderboardScreen.layout(sections, metrics)
			local tops, kinds = {}, {}
			for _, slot in slots do
				table.insert(tops, slot.Top)
				table.insert(kinds, slot.Kind)
			end
			t.expect(kinds).toEqual({ "Header", "Row", "Row", "Header", "Row" })
			t.expect(tops).toEqual({ 6, 56, 127, 203, 253 })
			t.expect(content).toBe(311)
			-- no team bar (free-for-all): rows only
			local single, height = LeaderboardScreen.layout({ { TeamId = 0, Name = nil, Color = LIME, Rows = { {} :: any }, Totals = {} :: any } }, metrics)
			t.expect(#single).toBe(1)
			t.expect(single[1].Top).toBe(6)
			t.expect(height).toBe(64)
		end)
	end)

	t.describe("the live template", function()
		t.it("is registered: Keys, an Overlay rule above the stage map that frees the cursor", function()
			t.expect((SCREENS :: any).LeaderboardQuestsScreen).toBe(BOARD)
			local rule = ScreenPolicy.Screens[BOARD]
			t.expect(rule).never.toBeNil()
			t.expect(rule.Layer).toBe("Overlay")
			t.expect(ScreenPolicy.freesCursor(BOARD)).toBe(true)
			t.expect(ScreenPolicy.displayOrder(BOARD) > ScreenPolicy.displayOrder("StageMapScreen")).toBe(true)
			t.expect(ScreenPolicy.displayOrder(BOARD) < ScreenPolicy.displayOrder("LobbyScreen")).toBe(true)
		end)

		t.it("has the scrolling list with its two templates, every frame anchored at its centre", function()
			local host = Instance.new("Folder")
			local gui = copy(host)
			t.expect(gui).never.toBeNil()
			if gui == nil then
				return
			end
			local list = gui:FindFirstChild("List", true)
			t.expect(list ~= nil and list:IsA("ScrollingFrame")).toBe(true)
			t.expect((list :: Instance):FindFirstChild("Row")).never.toBeNil()
			t.expect((list :: Instance):FindFirstChild("TeamHeader")).never.toBeNil()
			t.expect(((list :: Instance):FindFirstChild("Row") :: Instance):FindFirstChild("Highlight", true)).never.toBeNil()
			for _, item in gui:GetDescendants() do
				if item:IsA("GuiObject") and item.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					t.fail(item:GetFullName() .. " is not anchored at 0.5, 0.5")
				end
				if item.Name == "Name" then
					t.fail(item:GetFullName() .. " is named Name")
				end
			end
			host:Destroy()
		end)
	end)

	t.describe("LeaderboardScreen (binder)", function()
		t.it("fills every player into the list under the two team bars, highlights the viewer, leaves the quests alone", function()
			local host = Instance.new("Folder")
			local gui = copy(host)
			if gui == nil then
				t.fail("no LeaderboardQuestsScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: Instance
			local quests = root:FindFirstChild("Quests") :: Instance
			local questTexts: { [Instance]: string } = {}
			for _, item in quests:GetDescendants() do
				if item:IsA("TextLabel") then
					questTexts[item] = item.Text
				end
			end
			local store = world()
			local screen = LeaderboardScreen.new(gui, store)
			local list = root:FindFirstChild("List", true) :: ScrollingFrame
			t.expect((list:FindFirstChild("Row") :: GuiObject).Visible).toBe(false)
			t.expect((list:FindFirstChild("TeamHeader") :: GuiObject).Visible).toBe(false)
			screen:Step(false) -- built while hidden, so it opens complete
			local view = screen:Inspect()
			t.expect(view.Bound).toBe(true)
			t.expect(view.Frames).toBe(22) -- 20 players + 2 team bars
			t.expect(view.Slots).toBe(22)
			t.expect(view.Canvas > 1).toBe(true) -- more than the window: the list scrolls
			-- the canvas is the List's width and `Canvas` List heights (CanvasSize's scale is measured on the panel)
			t.expect(list.CanvasSize.X.Scale).toBeCloseTo(list.Size.X.Scale, 1e-6)
			t.expect(list.CanvasSize.Y.Scale).toBeCloseTo(list.Size.Y.Scale * view.Canvas, 1e-6)
			-- the team bars: the viewer's team first, in its ink, with its totals
			local first = list:FindFirstChild("Team2") :: Instance
			t.expect(first).never.toBeNil()
			t.expect((first:FindFirstChild("Bar") :: Frame).BackgroundColor3).toBe(MAGENTA)
			local function text(frame: Instance, part: string): string
				local label = frame:FindFirstChild("Bar") and (frame:FindFirstChild("Bar") :: Instance):FindFirstChild(part)
				local found = if label then (label :: Instance):FindFirstChild("Text") else nil
				return if found ~= nil and found:IsA("TextLabel") then found.Text else "?"
			end
			t.expect(text(first, "Player")).toBe("MAGENTA")
			t.expect(text(first, "Kills")).toBe(tostring(view.Sections[1].Totals.Kills))
			-- the rows top to bottom: team 2's best first, then the viewer at its end, then team 1
			local frames: { GuiObject } = {}
			for _, child in list:GetChildren() do
				if child:IsA("GuiObject") and child.Visible then
					table.insert(frames, child)
				end
			end
			table.sort(frames, function(a: GuiObject, b: GuiObject): boolean
				return a.Position.Y.Scale < b.Position.Y.Scale
			end)
			t.expect(#frames).toBe(22)
			t.expect(frames[1].Name).toBe("Team2")
			t.expect(frames[2].Name).toBe("Player11")
			t.expect(frames[12].Name).toBe("Player" .. ME)
			t.expect(frames[13].Name).toBe("Team1")
			t.expect(frames[14].Name).toBe("Player1")
			for _, frame in frames do
				local half = frame.Size.Y.Scale / 2
				t.expect(frame.Position.Y.Scale - half >= 0 and frame.Position.Y.Scale + half <= 1 + 1e-6).toBe(true)
			end
			local me = frames[12]
			t.expect(text(me, "Player")).toBe("Player" .. ME)
			local entry = store:Get(ME) :: Store.Combatant
			t.expect(text(me, "Score")).toBe(tostring(MatchScore.score({ Kills = entry.Kills, Deaths = entry.Deaths, Assists = entry.Assists })))
			t.expect(((me:FindFirstChild("Bar") :: Instance):FindFirstChild("Highlight") :: GuiObject).Visible).toBe(true)
			t.expect(((frames[2]:FindFirstChild("Bar") :: Instance):FindFirstChild("Highlight") :: GuiObject).Visible).toBe(false)
			-- the score in thousands: "1,203"
			store:ApplyAttribute(11, ATTR.Kills, 25)
			store:ApplyAttribute(11, ATTR.Assists, 4) -- 2500 + 200 - 50
			screen:Step(true)
			t.expect(text(list:FindFirstChild("Player11") :: Instance, "Score")).toBe("2,650")
			-- a leaver's row goes
			store:MarkRemoved(12)
			screen:Step(true)
			t.expect(list:FindFirstChild("Player12")).toBeNil()
			t.expect(screen:Inspect().Frames).toBe(21)
			-- the quests panel is not touched (the weekly quests work fills it)
			for label, before in questTexts do
				t.expect(label.Text).toBe(before)
			end
			screen:Destroy()
			t.expect(#list:GetChildren() >= 2).toBe(true)
			t.expect(list:FindFirstChild("Player11")).toBeNil()
			host:Destroy()
		end)

		t.it("opens scrolled to the viewer when they are below the window", function()
			local old = StarterGui:FindFirstChild("LeaderboardSpecCopy")
			if old ~= nil then
				old:Destroy()
			end
			local gui = copy(StarterGui)
			if gui == nil then
				t.fail("no LeaderboardQuestsScreen template")
				return
			end
			gui.Name = "LeaderboardSpecCopy"
			gui.Archivable = false
			gui.Enabled = true
			local store = world()
			local screen = LeaderboardScreen.new(gui, store)
			local list = gui:FindFirstChild("List", true) :: ScrollingFrame
			screen:Step(false)
			task.wait()
			if list.AbsoluteSize.Y <= 0 then
				gui:Destroy() -- not laid out (Studio is not drawing): nothing to measure
				return
			end
			screen:Step(true)
			local y = screen:Inspect().CanvasY
			t.expect(y > 0).toBe(true)
			-- the viewer's row ends inside the window
			local me = list:FindFirstChild("Player" .. ME) :: GuiObject
			task.wait()
			local bottom = me.AbsolutePosition.Y + me.AbsoluteSize.Y
			t.expect(bottom <= list.AbsolutePosition.Y + list.AbsoluteSize.Y + 1).toBe(true)
			t.expect(me.AbsolutePosition.Y >= list.AbsolutePosition.Y - 1).toBe(true)
			-- held open: the player's own scrolling stays
			list.CanvasPosition = Vector2.new(0, 0)
			screen:Step(true)
			t.expect(list.CanvasPosition.Y).toBe(0)
			screen:Destroy()
			gui:Destroy()
		end)
	end)

	t.describe("MatchHud", function()
		local function liveStore(deployed: boolean): Store.Store
			local store = world()
			store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, deployed)
			return store
		end

		t.it("shows the board while Tab is held in a round, also splatted, never over the map or outside a round", function()
			local store = liveStore(true)
			t.expect(MatchHud.wanted(store, true, false, nil, nil, false, nil, true)[BOARD]).toBe(true)
			t.expect(MatchHud.wanted(store, true, false, nil, nil, false, nil, false)[BOARD]).toBe(false)
			t.expect(MatchHud.wanted(store, true, false, nil, nil, false, nil, nil)[BOARD]).toBe(false)
			t.expect(MatchHud.wanted(store, true, false, nil, nil, true, nil, true)[BOARD]).toBe(true) -- splatted
			local map = MatchHud.wanted(store, true, true, nil, nil, false, nil, true)
			t.expect(map[BOARD]).toBe(false)
			t.expect(map[SCREENS.StageMapScreen]).toBe(true)
			t.expect(MatchHud.wanted(store, false, false, nil, nil, false, nil, true)[BOARD]).toBe(false) -- a menu
			t.expect(MatchHud.wanted(liveStore(false), true, false, nil, nil, false, nil, true)[BOARD]).toBe(false)
		end)

		t.it("binds the screen last and steps the board (preview: SetPreviewBoard)", function()
			local host = Instance.new("Folder")
			local gui = copy(host)
			if gui == nil then
				t.fail("no LeaderboardQuestsScreen template")
				return
			end
			local calls: { string } = {}
			local guis: { [string]: ScreenGui } = { [BOARD] = gui }
			-- every other screen too (as UiScreens has them), so nothing binds late
			local templates = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
			for _, name in SCREENS :: { [string]: string } do
				local found = if templates ~= nil and name ~= BOARD then templates:FindFirstChild(name) else nil
				if found ~= nil and found:IsA("ScreenGui") then
					guis[name] = ScreenCloner.CloneScreen(found, host)
				end
			end
			local ui = {
				Ready = Signal.new(),
				Bound = Signal.new(),
				WaitFor = function(_self: any, name: string, _timeout: number?): ScreenGui?
					return guis[name]
				end,
				Get = function(_self: any, name: string): ScreenGui?
					return guis[name]
				end,
				IsReady = function(_self: any): boolean
					return true
				end,
				Show = function(_self: any, name: string, _options: any): boolean
					table.insert(calls, "show:" .. name)
					return guis[name] ~= nil
				end,
				Hide = function(_self: any, name: string, _options: any): boolean
					table.insert(calls, "hide:" .. name)
					return guis[name] ~= nil
				end,
				SetDefaultSelection = function(_self: any, _name: string, _object: any) end,
			}
			local root = Instance.new("Folder")
			local folder = Bindings.ensurePreviewFolder(root)
			local combatants = folder:FindFirstChild(Keys.Instances.CombatantsFolder) :: Folder
			for id = 1, 4 do
				local entry = Instance.new("Folder")
				entry.Name = tostring(id)
				entry:SetAttribute(ATTR.DisplayName, "P" .. id)
				entry:SetAttribute(ATTR.TeamId, if id <= 2 then 1 else 2)
				entry:SetAttribute(ATTR.Alive, true)
				entry:SetAttribute(ATTR.Kills, id)
				entry.Parent = combatants
			end
			local player = folder:FindFirstChild("Player") :: Folder
			player:SetAttribute(Keys.PlayerAttributes.CombatantId, 1)
			player:SetAttribute(Keys.PlayerAttributes.Deployed, true)
			local match = folder:FindFirstChild("Match") :: Folder
			match:SetAttribute(Keys.MatchAttributes.MatchId, "m1")
			match:SetAttribute(Keys.MatchAttributes.MatchPhase, "Playing")
			local hud = MatchHud.new({ AutoStep = false, Source = Bindings.preview(folder), UiScreens = ui })
			for _ = 1, 60 do
				if hud:Inspect().Ready then
					break
				end
				task.wait()
			end
			task.wait()
			hud:Step(1 / 60)
			local view = hud:Inspect()
			t.expect(view.Leaderboard).never.toBeNil()
			t.expect(table.find(view.History, "bind:" .. BOARD)).never.toBeNil()
			t.expect(view.LateScreens).toEqual({})
			t.expect(view.Leaderboard.Frames).toBe(6) -- 4 players, 2 team bars, built while hidden
			t.expect(table.find(calls, "show:" .. BOARD)).toBeNil()
			hud:SetPreviewBoard(true)
			hud:Step(1 / 60)
			t.expect(table.find(calls, "show:" .. BOARD)).never.toBeNil()
			t.expect(hud:Inspect().Leaderboard.Shown).toBe(true)
			hud:SetPreviewBoard(false)
			hud:Step(1 / 60)
			t.expect(table.find(calls, "hide:" .. BOARD)).never.toBeNil()
			hud:Destroy()
			root:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("input", function()
		t.it("holds the map on M only; Tab is bound to no InputConfig action (MatchHud reads it)", function()
			for _, action in InputConfig.Actions do
				if action.Name == "Map" then
					t.expect(action.Keys).toEqual({ Enum.KeyCode.M })
				end
				t.expect(table.find(action.Keys, Enum.KeyCode.Tab)).toBeNil()
			end
		end)

		t.it("shows M on the map card and TAB on the Leaderboard shortcut (no pad key yet)", function()
			t.expect(GameplayScreen.mapKeyText("KeyboardMouse")).toBe("M")
			t.expect(KeyHints.text("Scoreboard", "KeyboardMouse")).toBe("TAB")
			t.expect(KeyHints.text("Scoreboard", "Gamepad")).toBe("")
			t.expect(KeyHints.text("Scoreboard", "Touch")).toBe("")
		end)
	end)
end
