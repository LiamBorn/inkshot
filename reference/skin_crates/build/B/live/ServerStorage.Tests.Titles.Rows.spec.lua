--!strict
--[[
	Titles/Rows (titles build, helper B2, 2026-10-12; reference/titles/build/CONTRACT.md §5): titles in the TAB
	leaderboard's rows.
	  * MatchHud.Store keeps a record's TitleId ("" = none) and bumps RosterVersion, so the board rebuilds.
	  * LeaderboardScreen on a DETACHED, script-free copy of the live LeaderboardQuestsScreen with a stand-in renderer
	    (TitleController:UseRender): a titled player's row gets a "Row" render in Bar.Player (TitleRow) with its
	    Text / Shadow hidden (Visible, never a transparency), untitled rows keep their plain names, the renders draw
	    only while the board shows, an unequip / a new title / a leaver / Reset / Destroy each take their mount away
	    (nothing leaks), and the viewer's highlight stays.
	  * RowTitles on its own: no mount for a TextLabel cell or without a renderer.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local PlacementFakes = require(script.Parent.Support.PlacementFakes) :: any

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local LeaderboardScreen = require(MatchHudFolder.Screens.LeaderboardScreen) :: any
local Store = require(MatchHudFolder.Store)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local TitleController = require(Controllers.TitleController) :: any
local RowTitles = require(Controllers.TitleController.RowTitles) :: any

local ATTR = Keys.CombatantAttributes
local TITLE = PlacementFakes.TitleAttribute
local BOARD = "LeaderboardQuestsScreen"
local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")
local ME = 7

local function copy(host: Instance): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local found = if folder ~= nil then folder:FindFirstChild(BOARD) else nil
	return if found ~= nil and found:IsA("ScreenGui") then ScreenCloner.CloneScreen(found, host) else nil
end

local function world(): Store.Store
	local store = Store.new()
	store:SetTeam(1, "Lime", LIME)
	store:SetTeam(2, "Magenta", MAGENTA)
	for id = 1, 10 do
		store:ApplyAttribute(id, ATTR.DisplayName, "Player" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id <= 5 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, 20 - id)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, ME)
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TestingMap", Overtime = false, Data = {} })
	return store
end

local function cellOf(list: Instance, id: number): Instance?
	local row = list:FindFirstChild("Player" .. id)
	local bar = if row ~= nil then row:FindFirstChild("Bar") else nil
	return if bar ~= nil then bar:FindFirstChild("Player") else nil
end

local function labelsVisible(cell: Instance): boolean
	local text = cell:FindFirstChild("Text") :: GuiObject
	local shadow = cell:FindFirstChild("Shadow") :: GuiObject
	return text.Visible and shadow.Visible
end

return function(t: TestKit.Context)
	t.describe("Store TitleId", function()
		t.it("keeps the record's title and rebuilds the roster when it changes", function()
			local store = Store.new()
			store:ApplyAttribute(3, ATTR.DisplayName, "Kelp")
			local entry = store:Get(3) :: Store.Combatant
			t.expect(entry.TitleId).toBe("")
			local roster = store.RosterVersion
			t.expect(store:ApplyAttribute(3, TITLE, "GoldVolt")).toBe(true)
			t.expect(entry.TitleId).toBe("GoldVolt")
			t.expect(store.RosterVersion).toBeGreaterThan(roster)
			roster = store.RosterVersion
			t.expect(store:ApplyAttribute(3, TITLE, "GoldVolt")).toBe(false) -- no change: no rebuild
			t.expect(store.RosterVersion).toBe(roster)
			store:ApplyAttribute(3, TITLE, nil)
			t.expect(entry.TitleId).toBe("")
			store:ApplyAttribute(3, TITLE, 42)
			t.expect(entry.TitleId).toBe("")
		end)
	end)

	t.describe("LeaderboardScreen rows", function()
		t.afterEach(function()
			TitleController:Stop()
		end)

		t.it("mounts a Row title in a titled player's name cell, keeps plain names elsewhere, animates only while shown", function()
			local stub = PlacementFakes.render()
			TitleController:UseRender(stub)
			local host = Instance.new("Folder")
			local gui = copy(host)
			if gui == nil then
				t.fail("no LeaderboardQuestsScreen template")
				return
			end
			local store = world()
			store:ApplyAttribute(2, TITLE, "FrostGlint")
			store:ApplyAttribute(ME, TITLE, "HoloFoil")
			local screen = LeaderboardScreen.new(gui, store)
			local list = gui:FindFirstChild("List", true) :: ScrollingFrame
			screen:Step(false) -- built while hidden
			local titled = cellOf(list, 2) :: Instance
			t.expect(titled:FindFirstChild("TitleRow")).never.toBeNil()
			t.expect(labelsVisible(titled)).toBe(false)
			t.expect(((titled:FindFirstChild("Text") :: TextLabel).Text)).toBe("Player2") -- the plain name stays set, hidden
			local plain = cellOf(list, 3) :: Instance
			t.expect(plain:FindFirstChild("TitleRow")).toBeNil()
			t.expect(labelsVisible(plain)).toBe(true)
			local mine = list:FindFirstChild("Player" .. ME) :: Instance
			t.expect(((mine:FindFirstChild("Bar") :: Instance):FindFirstChild("Highlight") :: GuiObject).Visible).toBe(true)
			local frost = stub.latest("FrostGlint", "Player2")
			t.expect(frost.Opts.Surface).toBe("Row")
			t.expect(frost.Opts.Ink).toBe(LIME) -- the row's team ink
			t.expect(stub.latest("HoloFoil", "Player" .. ME).Opts.Ink).toBe(MAGENTA)
			local view = screen:Inspect()
			t.expect(view.Titles.Count).toBe(2)
			t.expect(view.Titles.Shown).toBe(false)
			t.expect(view.Frames).toBe(12) -- 10 players + 2 team bars, as before
			-- hidden: no draws; shown: drawing
			TitleController:Step(1 / 60)
			t.expect(frost.Steps).toBe(0)
			screen:Step(true)
			TitleController:Step(1 / 60)
			TitleController:Step(1 / 60)
			t.expect(frost.Steps).toBe(1)
			t.expect(screen:Inspect().Titles.Shown).toBe(true)
			-- a new title: a new render; unequipped: the plain name is back
			store:ApplyAttribute(2, TITLE, "GoldVolt")
			screen:Step(true)
			t.expect(frost.Gone).toBe(true)
			t.expect(stub.latest("GoldVolt", "Player2")).never.toBeNil()
			store:ApplyAttribute(2, TITLE, nil)
			screen:Step(true)
			t.expect((cellOf(list, 2) :: Instance):FindFirstChild("TitleRow")).toBeNil()
			t.expect(labelsVisible(cellOf(list, 2) :: Instance)).toBe(true)
			-- a renamed player: the title is rebuilt with the new name
			store:ApplyAttribute(ME, ATTR.DisplayName, "Liam")
			screen:Step(true)
			t.expect(stub.latest("HoloFoil", "Liam")).never.toBeNil()
			-- a leaver: the row and its title go
			store:MarkRemoved(ME)
			screen:Step(true)
			t.expect(screen:Inspect().Titles.Count).toBe(0)
			t.expect(stub.Created).toBe(stub.Destroyed)
			-- Reset (a new source) and Destroy leave nothing behind
			store:ApplyAttribute(4, TITLE, "Inferno")
			screen:Step(false)
			t.expect(screen:Inspect().Titles.Count).toBe(1)
			screen:Reset()
			t.expect(stub.Created).toBe(stub.Destroyed)
			screen:Step(false)
			t.expect(screen:Inspect().Titles.Count).toBe(1)
			screen:Destroy()
			t.expect(stub.Created).toBe(stub.Destroyed)
			t.expect(TitleController:Inspect().Mounted).toBe(0)
			host:Destroy()
		end)

		t.it("keeps every plain name when no renderer is there", function()
			TitleController:UseRender({ new = function(): any
				return nil
			end })
			local host = Instance.new("Folder")
			local gui = copy(host)
			if gui == nil then
				t.fail("no LeaderboardQuestsScreen template")
				return
			end
			local store = world()
			store:ApplyAttribute(2, TITLE, "FrostGlint")
			local screen = LeaderboardScreen.new(gui, store)
			local list = gui:FindFirstChild("List", true) :: ScrollingFrame
			screen:Step(true)
			local cell = cellOf(list, 2) :: Instance
			t.expect(cell:FindFirstChild("TitleRow")).toBeNil()
			t.expect(labelsVisible(cell)).toBe(true)
			screen:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("RowTitles", function()
		t.it("mounts only into a Frame name cell, through the mount it was given", function()
			local mounted = 0
			local stub = PlacementFakes.render()
			local TitleMount = require(Controllers.TitleController.TitleMount) :: any
			local board = RowTitles.new({
				Mount = function(cell: GuiObject, titleId: string, name: string, ink: Color3?): any
					mounted += 1
					return TitleMount.row(stub, cell, titleId, name, ink)
				end,
			})
			local frame = Instance.new("Frame")
			local bar = Instance.new("Frame")
			bar.Name = "Bar"
			bar.Parent = frame
			local label = Instance.new("TextLabel")
			label.Name = "Player"
			label.Parent = bar
			board:Restyle(1, frame, "FreshInk", "Liam", nil)
			t.expect(mounted).toBe(0) -- a TextLabel cell: its name stays
			label:Destroy()
			local cell = Instance.new("Frame")
			cell.Name = "Player"
			cell.Parent = bar
			for _, name in { "Text", "Shadow" } do
				local text = Instance.new("TextLabel")
				text.Name = name
				text.Parent = cell
			end
			board:Restyle(1, frame, "", "Liam", nil)
			t.expect(mounted).toBe(0)
			board:Restyle(1, frame, "FreshInk", "Liam", nil)
			board:Restyle(1, frame, "FreshInk", "Liam", nil) -- the same: no remount
			t.expect(mounted).toBe(1)
			t.expect(board:Inspect().Count).toBe(1)
			board:Prune({})
			t.expect(board:Inspect().Count).toBe(0)
			t.expect(labelsVisible(cell)).toBe(true)
			board:Restyle(1, frame, "FreshInk", "Liam", nil)
			board:Destroy()
			t.expect(stub.Created).toBe(stub.Destroyed)
			frame:Destroy()
		end)
	end)
end
