--!strict
-- Audit/Hud/HudFrameWork (2026-11-12, audit client_ui_hud#1 / #22): the match HUD's per-frame work happens only when
-- something changed.
--   * Announce scans the roster (store:Participants) only when RosterVersion or StreakVersion moved, or after a splat
--     event; a Store streak still announces through that path (StreakVersion: Streak is no roster field).
--   * The TAB board in Capture the Flag rebuilds on the captures (Store.ScoresVersion), not on every HP change.
--   * KeyHints' cached key caps follow a rebind (KeyBinds.Changed) at once.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local Announce = require(MatchHudFolder.Screens.GameplayHUDNew.Final.Announce)
local KeyHints = require(MatchHudFolder.KeyHints)
local LeaderboardScreen = require(MatchHudFolder.Screens.LeaderboardScreen)
local Store = require(MatchHudFolder.Store)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local ATTR = Keys.CombatantAttributes
local STREAK: string = (ATTR :: any).Streak or "Streak"
local VISIBLE = { Visible = true, MapOpen = false }

local function frame(now: number): any
	return { Now = now, Dt = 1 / 60, ServerNow = now, Device = "KeyboardMouse" }
end

-- the Final HUD's screen as FinalAnnounce.spec builds it (Announce makes its own tree)
local function fakeScreen(): (Folder, ScreenGui, Frame)
	local host = Instance.new("Folder")
	local gui = Instance.new("ScreenGui")
	gui.Name = "GameplayHUDScreen"
	gui:SetAttribute("Layout", "GameplayHUDNew")
	gui:SetAttribute("Design", "Final")
	gui.Parent = host
	local screen = Instance.new("Frame")
	screen.Name = "Screen"
	screen.Size = UDim2.fromScale(1, 1)
	screen.Parent = gui
	local abilities = Instance.new("Frame")
	abilities.Name = "Abilities"
	abilities.Parent = screen
	return host, gui, screen
end

-- a real Store: P1 and P2 Lime (team 1), P3 and P4 Pink (team 2), the viewer = 1
local function world(modeId: string?): Store.Store
	local store = Store.new()
	store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
	store:SetTeam(2, "Pink", Color3.fromHex("#e02cd8"))
	for id = 1, 4 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id <= 2 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, 0)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = modeId or "TeamDeathmatch", MapId = "TestingMap", Overtime = false, Data = {} } :: any)
	return store
end

return function(t: TestKit.Context)
	t.describe("Announce scans (audit client_ui_hud#1)", function()
		t.it("scans the roster only when it changed or after a splat, not every frame", function()
			local host, gui, screen = fakeScreen()
			local store = world()
			local announce = Announce.new({ screen = screen, store = store, gui = gui } :: any)
			local calls = 0
			local participants = store.Participants
			;(store :: any).Participants = function(self: any): { any }
				calls += 1
				return participants(self)
			end
			for i = 0, 9 do
				announce:Step(frame(1 + i / 60), VISIBLE)
			end
			t.expect(calls).toBe(1) -- one scan, not ten
			store:ApplyAttribute(3, ATTR.Kills, 1) -- a roster change (RosterVersion)
			announce:Step(frame(1.2), VISIBLE)
			t.expect(calls).toBe(2)
			store:ApplyAttribute(3, STREAK, 1) -- the Store's streak alone (StreakVersion)
			announce:Step(frame(1.22), VISIBLE)
			t.expect(calls).toBe(3)
			announce:OnEvent("CombatantEliminated", { VictimId = 4, KillerId = 3 }, 1.25) -- KillFeats' streaks moved
			announce:Step(frame(1.25), VISIBLE)
			t.expect(calls).toBe(4)
			announce:Step(frame(1.3), VISIBLE)
			t.expect(calls).toBe(4)
			announce:Destroy()
			host:Destroy()
		end)

		t.it("announces a Store streak that moved on its own (no roster field changed)", function()
			local host, gui, screen = fakeScreen()
			local store = world()
			store:ApplyAttribute(3, STREAK, 9)
			local announce = Announce.new({ screen = screen, store = store, gui = gui } :: any)
			announce:Step(frame(1), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil() -- first sight: remembered, no line
			store:ApplyAttribute(3, STREAK, 11) -- passes 10
			announce:Step(frame(2), VISIBLE)
			t.expect((announce:Inspect().Line :: any).Text).toBe("P3 IS ON A 10 SPLAT STREAK")
			announce:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("the TAB board in Capture the Flag (audit client_ui_hud#22)", function()
		t.it("rebuilds on captures and roster changes, not on every HP change", function()
			local templates = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
			local found = if templates ~= nil then templates:FindFirstChild("LeaderboardQuestsScreen") else nil
			t.expect(found).never.toBeNil()
			if found == nil or not found:IsA("ScreenGui") then
				return
			end
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(found, host)
			local store = world("CaptureTheFlag")
			local board = LeaderboardScreen.new(gui, store)
			local rebuilds = 0
			local rebuild = (board :: any)._rebuild
			;(board :: any)._rebuild = function(self: any, ...: any): any
				rebuilds += 1
				return rebuild(self, ...)
			end
			board:Step(false)
			t.expect(rebuilds).toBe(1)
			local version = store.Version
			store:ApplyAttribute(3, ATTR.HP, 50) -- a hit: the store's Version moves, the board's rows do not
			t.expect(store.Version > version).toBe(true)
			board:Step(false)
			board:Step(false)
			t.expect(rebuilds).toBe(1)
			store:OnScores({ MatchId = "m1", Hidden = false, Teams = {}, Combatants = { { Id = 3, Score = 1 } } } :: any)
			board:Step(false)
			t.expect(rebuilds).toBe(2)
			store:ApplyAttribute(3, ATTR.Kills, 2)
			board:Step(false)
			t.expect(rebuilds).toBe(3)
			host:Destroy()
		end)
	end)

	t.describe("KeyHints cache (audit client_ui_hud#1)", function()
		t.it("follows a rebind at once", function()
			local saved = KeyBinds.Overrides()
			local ok, err = pcall(function()
				KeyBinds._TestEnabled = true
				KeyBinds.SetOverrides({})
				t.expect(KeyHints.text("Lobby", "KeyboardMouse")).toBe("L")
				t.expect(KeyHints.text("Lobby", "KeyboardMouse")).toBe("L") -- (now from the cache)
				KeyBinds.SetOverrides({ Lobby = { "P" } })
				t.expect(KeyHints.text("Lobby", "KeyboardMouse")).toBe("P")
				KeyBinds.SetOverrides({})
				t.expect(KeyHints.text("Lobby", "KeyboardMouse")).toBe("L")
				t.expect(KeyHints.text("Lobby", "Touch")).toBe("")
			end)
			KeyBinds.SetOverrides(saved)
			KeyBinds._TestEnabled = nil
			if not ok then
				error(err, 0)
			end
		end)
	end)
end
