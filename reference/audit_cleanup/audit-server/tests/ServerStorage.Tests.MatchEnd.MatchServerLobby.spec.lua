--!strict
--[[
	MatchEnd/MatchServerLobby (2026-11-06, live audit #2; reference/live_audit_2026-11-06/fixes/lobby_button/CHANGES.md)
	The round-end show's LOBBY (StarterGui.UI.Top5PlayersScreen, Version "Top3" -> Top3Screen's LobbyBtn; the old
	ResultsScreen's LobbyBtn) -> MatchHud._lobby -> UIController.MainMenuRequested. On a LIVE match server LobbyController
	is off and Menus is settings-only, and MatchTripController asked to leave only on an arcade vote server, so on a Duel
	LOBBY only dismissed the results and the player stood on the bare map until the trip back (~18 s). Pins:
	  * MatchTripController.leaveRoute: a match server without the lobby's keys (a live Duel) -> "Return" (RETURNING TO
	    LOBBY now + RequestMapVote "Lobby"); an arcade vote server -> "Vote" (as before); the lobby's keys bound (a lobby
	    server, Studio's trip) -> nothing (LobbyController shows the lobby); a live match, a return already up, off ->
	    nothing
	  * the press (_leaveNow with stand-in effects): one request, the cover on "Return" only, nothing again within
	    LeaveRetry, a failed send still covers
	  * the lobby's keys: none in Edit; a stand-in "Inkwave.Lobby" binding (LobbyController's ACTION_NAME) counts
	  * the server: RotationService.MatchLeave hands "Lobby" to a match server's receiver (a real MatchPlaceReceiver of a
	    Duel): MatchLive while live; after the match Notify MatchTrip Leave + the trip back ("Quit") LeaveLead s later; a
	    repeat, or a press once the server sends everyone back, is answered LeaveRefused and sends nothing more; a lobby
	    server / no receiver is not handled (RotationService answers NotAnOption, as before)
	  * wiring: LOBBY -> MatchHud._lobby -> MainMenuRequested -> leaveNow; RotationService's "Lobby" branch asks MatchLeave
	    after the vote delegate and before NotAnOption; no new remote
]]

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local Services = ServerScriptService.Server.Services
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local Launcher = require(Services.MatchmakingService.Launcher)
local MatchPlaceReceiver = require(Services.MatchmakingService.MatchPlaceReceiver)
local MatchPort = require(Services.MatchmakingService.MatchPort)
local MatchVote = require(Services.MatchmakingService.MatchVote)
local TeleportAdapter = require(Services.MatchmakingService.TeleportAdapter)
local MatchLeave = require(Services.RotationService.MatchLeave)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Social.Fakes.SocialFakes) :: any

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchTripController = require(Controllers.MatchTripController) :: any

local MATCH_PLACE = 777
local LOBBY_PLACE = 555
local DUEL = { ModeId = "Duel", MapId = "Starter2v2", BotFill = true, Ranked = false, TeamSize = 2, TeamAssignments = { [1] = 1, [2] = 2 } }

------------------------------------------------------------------------------------------------
-- The client
------------------------------------------------------------------------------------------------

-- A live Duel match server's client after the match (no vote, LobbyController off); `overrides` change it.
local function view(overrides: { [string]: any }?): any
	local v: { [string]: any } = {
		Enabled = true,
		MatchServer = true,
		VoteServer = false,
		InMatch = true,
		MatchOver = true,
		ReturnShown = false,
		LobbyKeys = false,
	}
	for key, value in overrides or {} do
		v[key] = value
	end
	return v
end

-- One LOBBY press through _leaveNow with stand-in effects: (its result, the requests sent, covers shown).
local function press(v: any, failSend: boolean?): (boolean, { any }, number)
	local fired: { any } = {}
	local shown = 0
	local result = MatchTripController._leaveNow({
		View = function(): any
			return v
		end,
		Fire = function(name: string, payload: any)
			if failSend then
				error("no remote", 0)
			end
			table.insert(fired, { Name = name, Payload = payload })
		end,
		Show = function()
			shown += 1
		end,
	})
	return result, fired, shown
end

-- Runs `body` with MatchTripController.LeaveRetry = `seconds`, always restoring it.
local function withRetry(seconds: number, body: () -> ())
	local saved = MatchTripController.LeaveRetry
	MatchTripController.LeaveRetry = seconds
	local ok, problem = pcall(body)
	MatchTripController.LeaveRetry = saved
	if not ok then
		error(problem, 0)
	end
end

------------------------------------------------------------------------------------------------
-- The server: a Duel's receiver (MatchVote.spec's world, no vote) and MatchLeave's hooks on it
------------------------------------------------------------------------------------------------

local function duelWorld(): any
	local clock = SocialFakes.clock(1000)
	local w: any = {
		Clock = clock,
		Store = MockMemoryStore.new(clock.Now),
		Adapter = TeleportAdapter.mock(),
		Players = SocialFakes.players(),
		Fake = SocialFakes.matchService(),
		Notes = {},
		Delayed = {},
	}
	local launcher = Launcher.reservedServer({
		Teleport = w.Adapter,
		Store = w.Store,
		MatchPlaceId = MATCH_PLACE,
		RecordTtl = 600,
		Now = clock.Now,
		Log = SocialFakes.silentLog(),
	})
	local ok = launcher:Launch({
		Kind = "Queue",
		MatchId = "M-DUEL",
		Settings = DUEL,
		UserIds = { 1, 2 },
		Players = {},
		QueueId = "Duels2v2",
		Seats = 8,
	})
	assert(ok, "launch failed")
	w.Players.Add(1)
	w.Players.Add(2)
	local function note(player: any, payload: any)
		local list = w.Notes[player.UserId] or {}
		table.insert(list, payload)
		w.Notes[player.UserId] = list
	end
	w.Receiver = MatchPlaceReceiver.new({
		Store = w.Store,
		PrivateServerId = "mock-server-1",
		Port = MatchPort.fromService(w.Fake),
		Teleport = w.Adapter,
		LobbyPlaceId = LOBBY_PLACE,
		RosterWait = 5,
		Now = clock.Now,
		GetPlayers = w.Players.List,
		Wait = function(seconds: number)
			clock.Advance(seconds)
		end,
		Delay = function(seconds: number, fn: () -> ())
			table.insert(w.Delayed, { At = clock.Now() + seconds, Fn = fn })
		end,
		SetAttribute = function(_name: string, _value: any) end,
		SetPlayerAttribute = function(_player: any, _name: string, _value: any) end,
		Notify = note,
		IsActive = function(): boolean
			return true
		end,
		Log = SocialFakes.silentLog(),
	} :: any)
	-- RotationService's live hooks, on this world: a match server, its receiver, Notify
	w.Hooks = {
		IsMatchServer = function(): boolean
			return true
		end,
		GetReceiver = function(): any
			return w.Receiver
		end,
		Reply = function(player: any, kind: string, data: any)
			note(player, { Kind = kind, Data = data })
		end,
	}
	return w
end

-- Advances the clock by `seconds` and runs the delayed calls that are due, in order.
local function runDue(w: any, seconds: number)
	w.Clock.Advance(seconds)
	local now = w.Clock.Now()
	local i = 1
	while i <= #w.Delayed do
		local entry = w.Delayed[i]
		if entry.At <= now + 1e-9 then
			table.remove(w.Delayed, i)
			entry.Fn()
		else
			i += 1
		end
	end
end

local function lastNote(w: any, userId: number): any
	local list = w.Notes[userId]
	return if list ~= nil then list[#list] else nil
end

local function lastTeleport(w: any): any
	return w.Adapter.Teleports[#w.Adapter.Teleports]
end

return function(t: TestKit.Context)
	t.describe("the show's LOBBY on a match server: the client (MatchTripController)", function()
		t.it("leaveRoute: a live Duel -> Return; a vote server -> Vote; the lobby's keys / a lobby server -> nothing", function()
			t.expect(MatchTripController.leaveRoute(view())).toBe("Return")
			-- Studio's trip keeps the lobby client: LobbyController shows the lobby, as before
			t.expect(MatchTripController.leaveRoute(view({ LobbyKeys = true }))).toBeNil()
			-- an arcade vote server: unchanged (asks, then waits for the server's Leave), wherever it runs
			t.expect(MatchTripController.leaveRoute(view({ VoteServer = true }))).toBe("Vote")
			t.expect(MatchTripController.leaveRoute(view({ VoteServer = true, LobbyKeys = true }))).toBe("Vote")
			-- a lobby server: nothing here (LobbyController)
			t.expect(MatchTripController.leaveRoute(view({ MatchServer = false }))).toBeNil()
			t.expect(MatchTripController.leaveRoute(view({ MatchServer = false, LobbyKeys = true }))).toBeNil()
			-- a match still live (QUIT MATCH is the way out), a return already up, switched off, not this client's match
			t.expect(MatchTripController.leaveRoute(view({ MatchOver = false }))).toBeNil()
			t.expect(MatchTripController.leaveRoute(view({ ReturnShown = true }))).toBeNil()
			t.expect(MatchTripController.leaveRoute(view({ Enabled = false }))).toBeNil()
			t.expect(MatchTripController.leaveRoute(view({ InMatch = false }))).toBeNil()
		end)

		t.it("a live Duel: one press = RETURNING TO LOBBY now + RequestMapVote Lobby; nothing again within LeaveRetry", function()
			withRetry(0, function()
				local ok, fired, shown = press(view())
				t.expect(ok).toBe(true)
				t.expect(shown).toBe(1)
				t.expect(fired).toEqual({ { Name = "RequestMapVote", Payload = { OptionId = "Lobby" } } })
				t.expect(MatchTripController.LeaveOption).toBe(MatchVote.LEAVE)
			end)
			withRetry(60, function()
				local ok, fired, shown = press(view())
				t.expect(ok).toBe(true) -- asked already: the answer is on its way
				t.expect(#fired).toBe(0)
				t.expect(shown).toBe(0)
			end)
		end)

		t.it("a vote server: the request only (the cover waits for the server's Leave), as before", function()
			withRetry(0, function()
				local ok, fired, shown = press(view({ VoteServer = true }))
				t.expect(ok).toBe(true)
				t.expect(#fired).toBe(1)
				t.expect(shown).toBe(0)
			end)
		end)

		t.it("a lobby server, Studio's trip, a live match, a return already up: nothing sent, nothing shown", function()
			withRetry(0, function()
				for _, v in { view({ MatchServer = false }), view({ LobbyKeys = true }), view({ MatchOver = false }), view({ ReturnShown = true }) } do
					local ok, fired, shown = press(v)
					t.expect(ok).toBe(false)
					t.expect(#fired).toBe(0)
					t.expect(shown).toBe(0)
				end
			end)
		end)

		t.it("a failed send still covers (the server sends everyone back after the show); the next press sends again", function()
			withRetry(0, function()
				local ok, fired, shown = press(view(), true)
				t.expect(ok).toBe(true)
				t.expect(#fired).toBe(0)
				t.expect(shown).toBe(1)
			end)
			withRetry(60, function()
				local _, fired = press(view())
				t.expect(#fired).toBe(1) -- the failure did not count as asked
			end)
		end)

		t.it("the lobby's keys: none in Edit (no LobbyController); a stand-in Inkwave.Lobby binding counts", function()
			local name = MatchTripController.LobbyKeysAction
			t.expect(name).toBe("Inkwave.Lobby")
			t.expect(MatchTripController._lobbyKeysBound()).toBe(false)
			t.expect(MatchTripController:Inspect().LeaveRoute).toBeNil() -- Edit: no ServerRole, a lobby
			ContextActionService:BindActionAtPriority(name, function(): Enum.ContextActionResult
				return Enum.ContextActionResult.Pass
			end, false, 3050, Enum.KeyCode.K)
			local ok, problem = pcall(function()
				t.expect(MatchTripController._lobbyKeysBound()).toBe(true)
				t.expect(MatchTripController:Inspect().LobbyKeys).toBe(true)
			end)
			ContextActionService:UnbindAction(name)
			if not ok then
				error(problem, 0)
			end
			t.expect(MatchTripController._lobbyKeysBound()).toBe(false)
		end)
	end)

	t.describe("the show's LOBBY on a match server: the server (RotationService.MatchLeave -> the receiver)", function()
		t.it("a Duel: MatchLive while live; after the match RETURNING TO LOBBY + the trip back; repeats are harmless", function()
			local w = duelWorld()
			local r = w.Receiver
			t.expect((r:Run())).toBe(true)
			t.expect(r:GetVote()).toBeNil() -- a Duel never votes
			local alice, bob = w.Players.Find(1), w.Players.Find(2)
			-- live: refused, told (QUIT MATCH is the way out then)
			w.Fake.Phase = "Playing"
			t.expect(MatchLeave.handle(bob, w.Hooks)).toBe(true)
			t.expect(lastNote(w, 2)).toEqual({ Kind = "MatchTrip", Data = { Phase = "LeaveRefused", Reason = "MatchLive" } })
			t.expect(#w.Adapter.Teleports).toBe(0)
			-- the show: the receiver's Leave notice now, the trip back LeaveLead s later ("Quit")
			w.Fake.Phase = "Results"
			r:HandlePhaseChanged("Results", "Ended")
			t.expect(MatchLeave.handle(bob, w.Hooks)).toBe(true)
			local notice = lastNote(w, 2)
			t.expect(notice.Kind).toBe("MatchTrip")
			t.expect(notice.Data.Phase).toBe("Leave")
			t.expect(notice.Data.Hint).toEqual({ Kind = "Return", FromMatchId = "M-DUEL", Reason = "Quit" })
			t.expect(#w.Adapter.Teleports).toBe(0)
			t.expect(w.Delayed[#w.Delayed].At - w.Clock.Now()).toBeCloseTo((QueueConfig :: any).Arcade.LeaveLead, 1e-6)
			runDue(w, (QueueConfig :: any).Arcade.LeaveLead)
			t.expect(#w.Adapter.Teleports).toBe(1)
			t.expect(lastTeleport(w).UserIds).toEqual({ 2 })
			t.expect(lastTeleport(w).Data.Reason).toBe("Quit")
			-- a second press while that teleport flies: told, nothing sent again
			t.expect(MatchLeave.handle(bob, w.Hooks)).toBe(true)
			t.expect(lastNote(w, 2).Data).toEqual({ Phase = "LeaveRefused", Reason = "NotInMatch" })
			t.expect(#w.Adapter.Teleports).toBe(1)
			-- the server's own trip back (Resetting + ReturnDelay); a press after it is harmless
			w.Fake.Phase = "Resetting"
			r:HandlePhaseChanged("Resetting", "Results")
			runDue(w, 1)
			local sent = #w.Adapter.Teleports
			t.expect(sent).toBe(2)
			t.expect(lastTeleport(w).Data.Reason).toBe("MatchEnded")
			t.expect(MatchLeave.handle(alice, w.Hooks)).toBe(true)
			t.expect(lastNote(w, 1).Data).toEqual({ Phase = "LeaveRefused", Reason = "Returning" })
			runDue(w, 5)
			t.expect(#w.Adapter.Teleports).toBe(sent)
		end)

		t.it("a press between Resetting and the server's trip back: one trip back, never two", function()
			local w = duelWorld()
			local r = w.Receiver
			r:Run()
			local alice = w.Players.Find(1)
			w.Fake.Phase = "Resetting"
			r:HandlePhaseChanged("Resetting", "Results")
			t.expect(MatchLeave.handle(alice, w.Hooks)).toBe(true)
			t.expect(lastNote(w, 1).Data.Phase).toBe("Leave")
			runDue(w, 1) -- the server's ReturnAll (everyone)
			runDue(w, 1) -- the leave's own send finds alice already sent back
			t.expect(#w.Adapter.Teleports).toBe(1)
			t.expect(lastTeleport(w).Data.Reason).toBe("MatchEnded")
		end)

		t.it("not handled on a lobby server or without a receiver (NotAnOption as before); a throwing receiver is told Failed", function()
			local calls = 0
			local answer: { any } = { true }
			local receiver = {
				Leave = function(_self: any, _player: any): (boolean, string?)
					calls += 1
					return answer[1], answer[2]
				end,
			}
			local replies: { any } = {}
			local warnings = 0
			local matchServer = false
			local current: any = receiver
			local hooks: any = {
				IsMatchServer = function(): boolean
					return matchServer
				end,
				GetReceiver = function(): any
					if current == "boom" then
						error("no service", 0)
					end
					return current
				end,
				Reply = function(_player: any, kind: string, data: any)
					table.insert(replies, { Kind = kind, Data = data })
				end,
				Warn = function(_message: string)
					warnings += 1
				end,
			}
			local player = { UserId = 7 }
			-- a lobby server: not handled, the receiver never asked
			t.expect(MatchLeave.handle(player, hooks)).toBe(false)
			t.expect(calls).toBe(0)
			matchServer = true
			-- no receiver running / it cannot be reached: not handled
			current = nil
			t.expect(MatchLeave.handle(player, hooks)).toBe(false)
			current = "boom"
			t.expect(MatchLeave.handle(player, hooks)).toBe(false)
			t.expect(warnings).toBe(1)
			t.expect(#replies).toBe(0)
			-- the receiver leaves: its own notice, no reply here
			current = receiver
			t.expect(MatchLeave.handle(player, hooks)).toBe(true)
			t.expect(calls).toBe(1)
			t.expect(#replies).toBe(0)
			-- a refusal is told; a throw is told Failed (never reported: it is not a ballot)
			answer = { false, "MatchLive" }
			t.expect(MatchLeave.handle(player, hooks)).toBe(true)
			t.expect(replies[1]).toEqual({ Kind = "MatchTrip", Data = { Phase = "LeaveRefused", Reason = "MatchLive" } })
			current = {
				Leave = function(): boolean
					error("broken", 0)
				end,
			}
			t.expect(MatchLeave.handle(player, hooks)).toBe(true)
			t.expect(replies[2]).toEqual({ Kind = "MatchTrip", Data = { Phase = "LeaveRefused", Reason = "Failed" } })
			t.expect(warnings).toBe(2)
			t.expect(MatchLeave.Option).toBe(MatchVote.LEAVE)
		end)
	end)

	t.describe("the show's LOBBY on a match server: wiring", function()
		t.it("LOBBY -> MatchHud._lobby -> UIController.MainMenuRequested -> MatchTripController's leave now", function()
			local top3 = (Controllers.UIController.MatchHud.Screens.Top3Screen :: any).Source :: string
			t.expect(string.find(top3, 'Ui.find(root, "LobbyBtn")', 1, true)).never.toBeNil()
			local hud = (Controllers.UIController.MatchHud :: any).Source :: string
			t.expect(string.find(hud, "Top5PlayersScreen.new(gui, function()\n\t\t\t\tself:_lobby()", 1, true)).never.toBeNil()
			t.expect(string.find(hud, "screens.Results = ResultsScreen.new(gui, store, function()\n\t\t\tself:_lobby()", 1, true)).never.toBeNil()
			t.expect(string.find(hud, "local callback = self._options.OnLobby", 1, true)).never.toBeNil()
			local ui = (Controllers.UIController :: any).Source :: string
			t.expect(string.find(ui, "OnLobby = function()\n\t\t\tstate.MainMenuRequested:Fire()", 1, true)).never.toBeNil()
			local trip = (Controllers.MatchTripController :: any).Source :: string
			t.expect(string.find(trip, "pcall(lobbySignal.Connect, lobbySignal, function()\n\t\t\tleaveNow()", 1, true)).never.toBeNil()
			-- the reason: on a match server nothing else acts (Menus is settings-only, LobbyController is off)
			local menus = (Controllers.UIController.Menus :: any).Source :: string
			t.expect(string.find(menus, "function MenuSystem.MainMenu(self: Menus)\n\tif self._settingsOnly then\n\t\treturn", 1, true)).never.toBeNil()
			local lobby = (Controllers.LobbyController :: any).Source :: string
			t.expect(string.match(lobby, 'local ACTION_NAME = "([^"]+)"')).toBe(MatchTripController.LobbyKeysAction)
			t.expect(string.find(lobby, 'ReplicatedStorage:GetAttribute(Keys.MatchmakingAttributes.ServerRole) ~= "Match"', 1, true)).never.toBeNil()
		end)

		t.it("RotationService: Lobby goes to MatchLeave after the vote delegate and before NotAnOption; no new remote", function()
			local rotation = (Services.RotationService :: any).Source :: string
			t.expect(string.find(rotation, "local MatchLeave = require(script.MatchLeave)", 1, true)).never.toBeNil()
			t.expect(string.find(rotation, "IsMatchServer = Deployment.IsMatchServer,", 1, true)).never.toBeNil()
			t.expect(string.find(rotation, "service:GetMatchReceiver()", 1, true)).never.toBeNil()
			local delegate = string.find(rotation, "local delegate = voteDelegate", 1, true)
			local branch = string.find(rotation, "\tif optionId == LOBBY_OPTION then\n\t\t-- (2026-11-06, live audit #2) a match server without a vote (a Duel): leave now through its receiver\n\t\tif MatchLeave.handle(player, matchLeaveHooks) then\n\t\t\treturn\n\t\tend\n\t\treply(player, \"MapVote\", { Ok = false, Reason = \"NotAnOption\", OptionId = optionId })", 1, true)
			t.expect(delegate).never.toBeNil()
			t.expect(branch).never.toBeNil()
			t.expect((delegate :: number) < (branch :: number)).toBe(true)
			local mm = (Services.MatchmakingService :: any).Source :: string
			t.expect(string.find(mm, "function MatchmakingService:GetMatchReceiver()", 1, true)).never.toBeNil()
			t.expect(type((MatchPlaceReceiver :: any).new)).toBe("function")
			-- the request is the arcade vote's own remote: owned by RotationService, rate limited
			local definition = (Remotes :: any).RequestMapVote
			t.expect(definition).never.toBeNil()
		end)
	end)
end
