--!strict
-- (Chat 27B) QUIT MATCH end to end without Studio: LeaveRules (who may quit), MatchMachine:LeaveMatch
-- on the real machine with MatchFakes (counts as leaving: mode OnPlayerLeft, no results entry,
-- benched until the reset, ParticipantLeft "Quit" / "Disconnected" for ranked), the client's
-- QuitModel and MenuFlow (Menu, benched until the match is over) and the pause screen's
-- two-press QUIT MATCH button.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local LeaveRules = require(ServerScriptService.Server.Services.MatchService.LeaveRules)
local MatchFakes = require(script.Parent.Parent.Match.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Menus = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus
local MenuFlow = require(Menus.Model.MenuFlow)
local QuitModel = require(Menus.Model.QuitModel)

local combatant = MatchFakes.combatant

type Setup = {
	H: MatchFakes.Harness,
	Left: { any }, -- OnPlayerLeft calls (combatant ids)
	Leaves: { any }, -- ParticipantLeft infos
	Benched: { number }, -- env.Bench calls
	MatchId: string,
}

local function phaseIs(h: MatchFakes.Harness, phase: string): () -> boolean
	return function()
		return h:Phase() == phase
	end
end

-- A running match of a test mode whose results list the roster, players 1 and 2 plus bot 3.
local function playing(settings: { [string]: any }?): Setup
	local left: { any } = {}
	local mode = MatchFakes.validMode({
		Id = "QuitTest",
		OnPlayerLeft = function(_ctx: any, who: any)
			table.insert(left, who.Id)
		end,
		BuildResults = function(ctx: any, winner: any): any
			local rows = {}
			for _, member in ctx:GetCombatants() do
				table.insert(rows, { CombatantId = member.Id, TeamId = member.TeamId, Score = 0, Kills = 0, Deaths = 0, Assists = 0, TurfPoints = 0, Medals = {} })
			end
			return {
				MatchId = ctx.MatchId,
				ModeId = ctx.ModeId,
				MapId = ctx.MapId,
				DurationPlayed = ctx:GetElapsed(),
				Winner = winner,
				Teams = {},
				Combatants = rows,
			}
		end,
	})
	local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2), combatant(3, "Bot") }, Modes = { mode } })
	local benched: { number } = {}
	local leaves: { any } = {}
	local env: any = h.Fake.Env
	env.Bench = function(id: number)
		table.insert(benched, id)
	end
	-- The harness builds its machine without the ParticipantLeft callback: attach it for the spec.
	(h.Machine :: any)._onParticipantLeft = function(info: any)
		table.insert(leaves, info)
	end
	local request: { [string]: any } = { ModeId = "QuitTest", MapId = "TestMap" }
	local extra: { [string]: any } = settings or {}
	for key, value in extra do
		request[key] = value
	end
	local matchId = h.Machine:StartMatch(request :: any)
	assert(h:RunUntil(phaseIs(h, "Playing"), 10), "match never reached Playing")
	return { H = h, Left = left, Leaves = leaves, Benched = benched, MatchId = matchId }
end

local function fakePauseApp(): any
	local app: any = {
		Quits = 0,
		Quitting = false,
		DeviceChanged = Signal.new(),
		Cue = function() end,
		Resume = function() end,
		Open = function() end,
		Back = function() end,
		GetDevice = function()
			return "KeyboardMouse"
		end,
		GetPadStyle = function()
			return "Xbox"
		end,
		IsBenched = function()
			return false
		end,
	}
	app.QuitMatch = function()
		app.Quits += 1
		app.Quitting = true
	end
	app.IsQuitting = function()
		return app.Quitting
	end
	return app
end

return function(t: TestKit.Context)
	t.describe("LeaveRules", function()
		t.it("admits only a running match the player is part of", function()
			t.expect((LeaveRules.check("Playing", "m1", "m1", 1, true))).toBe(true)
			t.expect((LeaveRules.check("Loading", "m1", "m1", 1, true))).toBe(true)
			t.expect((select(2, LeaveRules.check("Lobby", nil, "m1", 1, true)))).toBe("NoMatch")
			t.expect((select(2, LeaveRules.check("Resetting", nil, "m1", 1, true)))).toBe("NoMatch")
			t.expect((select(2, LeaveRules.check("Results", "m1", "m1", 1, true)))).toBe("MatchOver")
			t.expect((select(2, LeaveRules.check("Ended", "m1", "m1", 1, true)))).toBe("MatchOver")
			t.expect((select(2, LeaveRules.check("Playing", "m1", "m0", 1, true)))).toBe("WrongMatch")
			t.expect((select(2, LeaveRules.check("Playing", "m1", "m1", nil, false)))).toBe("NoCombatant")
			t.expect((select(2, LeaveRules.check("FinalPhase", "m1", "m1", 1, false)))).toBe("NotParticipant")
		end)

		t.it("validates the request payload strictly", function()
			t.expect((LeaveRules.validateRequest({ MatchId = "abc" }))).toBe(true)
			t.expect((LeaveRules.validateRequest({}))).toBe(false)
			t.expect((LeaveRules.validateRequest({ MatchId = "" }))).toBe(false)
			t.expect((LeaveRules.validateRequest({ MatchId = string.rep("x", 129) }))).toBe(false)
			t.expect((LeaveRules.validateRequest({ MatchId = 5 }))).toBe(false)
			t.expect((LeaveRules.validateRequest({ MatchId = "abc", Extra = true }))).toBe(false)
			local reply = LeaveRules.reply("m1", false, "WrongMatch")
			t.expect(reply.Kind).toBe(QuitModel.NotifyKind)
			t.expect(reply.Data).toEqual({ MatchId = "m1", Ok = false, Reason = "WrongMatch" })
		end)
	end)

	t.describe("MatchMachine:LeaveMatch", function()
		t.it("takes the player out like a leave: mode told, off the roster, benched, ranked hook", function()
			local s = playing({ Ranked = true })
			local machine = s.H.Machine
			t.expect(machine:IsInMatch(1)).toBe(true)
			local ok, reason = machine:LeaveMatch(1, s.MatchId)
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(s.Left).toEqual({ 1 })
			t.expect(machine:IsInMatch(1)).toBe(false)
			t.expect(machine:IsBenched(1)).toBe(true)
			t.expect(s.Benched).toEqual({ 1 })
			t.expect(#s.Leaves).toBe(1)
			local info = s.Leaves[1]
			t.expect(info.Reason).toBe("Quit")
			t.expect(info.CombatantId).toBe(1)
			t.expect(info.UserId).toBe(1001)
			t.expect(info.MatchId).toBe(s.MatchId)
			t.expect(info.ModeId).toBe("QuitTest")
			t.expect(info.Ranked).toBe(true)
			t.expect(info.Phase).toBe("Playing")
			-- The others keep playing.
			t.expect(machine:IsInMatch(2)).toBe(true)
			t.expect(machine:IsInMatch(3)).toBe(true)
		end)

		t.it("refuses stale, repeated and foreign requests", function()
			local s = playing()
			local machine = s.H.Machine
			t.expect((select(2, machine:LeaveMatch(1, "another-match")))).toBe("WrongMatch")
			t.expect((select(2, machine:LeaveMatch(nil, s.MatchId)))).toBe("NoCombatant")
			t.expect((select(2, machine:LeaveMatch(99, s.MatchId)))).toBe("NotParticipant")
			t.expect((machine:LeaveMatch(1, s.MatchId))).toBe(true)
			t.expect((select(2, machine:LeaveMatch(1, s.MatchId)))).toBe("NotParticipant")
			t.expect(#s.Leaves).toBe(1)
			t.expect(s.Left).toEqual({ 1 })
		end)

		t.it("keeps a quitter out: a pending respawn is benched again", function()
			local s = playing()
			s.H.Machine:LeaveMatch(1, s.MatchId)
			s.H.Fake.Signals.Respawned:Fire(combatant(1))
			t.expect(s.Benched).toEqual({ 1, 1 })
			s.H.Fake.Signals.Respawned:Fire(combatant(2)) -- a participant: untouched
			t.expect(s.Benched).toEqual({ 1, 1 })
		end)

		t.it("gives no results entry (no rewards) and respawns the quitter in the lobby after the reset", function()
			local s = playing()
			local h = s.H
			h.Machine:LeaveMatch(1, s.MatchId)
			h.Machine:EndMatch("Spec")
			t.expect(h:RunUntil(phaseIs(h, "Results"), 20)).toBe(true)
			local results = h.Ended[#h.Ended]
			local ids = {}
			for _, row in results.Combatants do
				table.insert(ids, row.CombatantId)
			end
			table.sort(ids)
			t.expect(ids).toEqual({ 2, 3 })
			h.Fake:ClearLogs()
			t.expect(h:RunUntil(function()
				return h:Phase() == "Lobby" or h:Phase() == "Waiting"
			end, 40)).toBe(true)
			local spawned: { [number]: boolean } = {}
			for _, args in h.Fake:CallsNamed("SpawnNow") do
				spawned[args[1]] = true
			end
			t.expect(spawned[1]).toBe(true)
			t.expect(h.Machine:IsBenched(1)).toBe(false)
		end)

		t.it("cannot quit once the match is over; disconnects report the ranked hook, bots never", function()
			local s = playing({ Ranked = true })
			local h = s.H
			h.Fake:RemoveCombatant(3) -- a bot leaves: not reported
			t.expect(#s.Leaves).toBe(0)
			h.Fake:RemoveCombatant(2)
			t.expect(#s.Leaves).toBe(1)
			t.expect(s.Leaves[1].Reason).toBe("Disconnected")
			t.expect(s.Leaves[1].CombatantId).toBe(2)
			h.Machine:EndMatch("Spec")
			t.expect((select(2, h.Machine:LeaveMatch(1, s.MatchId)))).toBe("MatchOver")
			t.expect(#s.Leaves).toBe(1)
		end)
	end)

	t.describe("client", function()
		t.it("QuitModel builds requests only in a running match and reads the answer", function()
			t.expect(QuitModel.request("m1", "Playing")).toEqual({ MatchId = "m1" })
			t.expect(QuitModel.request("m1", "Results")).toBeNil()
			t.expect(QuitModel.request(nil, "Playing")).toBeNil()
			t.expect(QuitModel.request("", "Playing")).toBeNil()
			t.expect(QuitModel.parseReply({ Kind = "LeftMatch", Data = { MatchId = "m1", Ok = true } })).toEqual({
				MatchId = "m1",
				Ok = true,
				Reason = nil,
			})
			t.expect(QuitModel.parseReply({ Kind = "Callout", Data = { Id = "Go" } })).toBeNil()
			t.expect(QuitModel.reasonText("MatchOver")).toBe("The match is already over")
			t.expect(QuitModel.reasonText("Unknown")).toBe(QuitModel.reasonText("Failed"))
			for _, reason in { "NoMatch", "MatchOver", "WrongMatch", "NoCombatant", "NotParticipant" } do
				t.expect(QuitModel.knownReasons()[reason]).never.toBeNil()
			end
		end)

		t.it("MenuFlow: LeftMatch opens the menu and keeps it until the match is over", function()
			local state = MenuFlow.new(0)
			MenuFlow.handle(state, { Kind = "Phase", Phase = "Playing" })
			MenuFlow.handle(state, { Kind = "ProfileLoaded", FirstTime = false })
			t.expect(state.Flow).toBe("Match")
			MenuFlow.handle(state, { Kind = "PauseKey" })
			t.expect(state.Flow).toBe("Paused")
			t.expect(MenuFlow.handle(state, { Kind = "LeftMatch" })).toBe(true)
			local shown = MenuFlow.present(state)
			t.expect(shown.Flow).toBe("Menu")
			t.expect(shown.Screen).toBe("Home")
			t.expect(shown.Benched).toBe(true)
			t.expect(shown.HudVisible).toBe(false)
			t.expect(shown.InputContext).toBe("Menu")
			t.expect(shown.LobbyCamera).toBe(true) -- no character: overview the match map
			t.expect(shown.Transition).toBe("ToLobby")
			-- The match goes on: phases keep the menu, closing it has nowhere to go.
			MenuFlow.handle(state, { Kind = "Phase", Phase = "FinalPhase" })
			t.expect(state.Flow).toBe("Menu")
			t.expect(MenuFlow.handle(state, { Kind = "Close" })).toBe(false)
			t.expect(MenuFlow.handle(state, { Kind = "PauseKey" })).toBe(false)
			MenuFlow.handle(state, { Kind = "Phase", Phase = "Ended" })
			MenuFlow.handle(state, { Kind = "Phase", Phase = "Results" })
			t.expect(state.Flow).toBe("Menu")
			t.expect(MenuFlow.present(state).FocusResults).toBe(false)
			-- Over: back to normal (PRACTICE works again).
			MenuFlow.handle(state, { Kind = "Phase", Phase = "Resetting" })
			t.expect(state.Benched).toBe(false)
			t.expect(state.Flow).toBe("Menu")
			t.expect(MenuFlow.handle(state, { Kind = "Close" })).toBe(true)
			t.expect(state.Flow).toBe("Roam")
		end)

		t.it("MenuFlow: LeftMatch means nothing outside a match", function()
			local state = MenuFlow.new(0)
			MenuFlow.handle(state, { Kind = "Phase", Phase = "Lobby" })
			MenuFlow.handle(state, { Kind = "ProfileLoaded", FirstTime = false })
			t.expect(MenuFlow.handle(state, { Kind = "LeftMatch" })).toBe(false)
			t.expect(state.Benched).toBe(false)
		end)

		t.it("the pause screen's QUIT MATCH needs a second press", function()
			local Pause = require(Menus.Screens.Pause)
			local app = fakePauseApp()
			local canvas = Instance.new("Frame")
			local screen = Pause.new(app, canvas, function(): any
				return { ModeName = "Turf War", MapName = "Spec Arena", Remaining = 60, Turf = 0, Kills = 0, Deaths = 0, SpecialReady = false }
			end)
			screen:Layout(Vector2.new(1920, 1080), false)
			screen:Show()
			local Kit = require(Menus.Kit)
			local button: GuiButton? = nil
			for _, object in screen.Root:GetDescendants() do
				if object:IsA("GuiButton") and object.Name == "QuitButton" then
					button = object
				end
			end
			t.expect(button).never.toBeNil()
			t.expect(Pause.GetQuitText(screen)).toBe("QUIT MATCH")
			Kit.activate(button)
			t.expect(app.Quits).toBe(0) -- armed only
			t.expect(Pause.GetQuitText(screen)).toBe("PRESS AGAIN TO QUIT")
			Kit.activate(button)
			t.expect(app.Quits).toBe(1)
			t.expect(Pause.GetQuitText(screen)).toBe("LEAVING...")
			screen:Destroy()
			canvas:Destroy()
		end)
	end)
end
