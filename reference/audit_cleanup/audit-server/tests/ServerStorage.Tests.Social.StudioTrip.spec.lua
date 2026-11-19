--!strict
-- StudioTrip (matchmaking 2026-10-20, BACKEND §F; reference/matchmaking/build/CONTRACT.md "Studio trip"): in Studio a
-- matched group's mock teleport plays the trip in this server — Notify MatchTrip Arrive, the match-server role, the
-- rotation paused, the receiver started on the reservation's PrivateServerId — and the receiver's trip back ends it
-- (the trip match ended / abandoned, role back, Notify Return, rotation resumed). A QUIT MATCH is simulated like a
-- real match server's teleport: the last human out ends the trip; anyone else gets their own Return. One trip at a
-- time; a failing mock teleport makes no trip. The last cases run the real chain: MatchPlaceReceiver -> TeleportWatch
-- -> the wrapped mock -> the trip, for a QUIT and for the match's normal end. While the rotation is paused clients get its
-- state without a round clock (pausedRotationState), so the match HUD counts the trip match's clock.

local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local Services = ServerScriptService.Server.Services
local Launcher = require(Services.MatchmakingService.Launcher)
local MatchPlaceReceiver = require(Services.MatchmakingService.MatchPlaceReceiver)
local MatchPort = require(Services.MatchmakingService.MatchPort)
local StudioTrip = require(Services.MatchmakingService.StudioTrip)
local TeleportAdapter = require(Services.MatchmakingService.TeleportAdapter)
local TeleportWatch = require(Services.MatchmakingService.TeleportWatch)
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Fakes.SocialFakes)

type World = {
	Adapter: any,
	Trip: StudioTrip.StudioTrip,
	Players: SocialFakes.PlayerDirectory,
	Events: { string },
	Notified: { { UserIds: { number }, Phase: string, Hint: any } },
	Forgotten: { number },
	StartReceiver: ((privateServerId: string) -> any)?,
}

local function world(): World
	local w: any = {
		Adapter = TeleportAdapter.mock(),
		Players = SocialFakes.players(),
		Events = {},
		Notified = {},
		Forgotten = {},
		StartReceiver = nil,
	}
	w.Trip = StudioTrip.wrap(w.Adapter, {
		Suspend = function(): () -> ()
			table.insert(w.Events, "Suspend")
			return function()
				table.insert(w.Events, "Resume")
			end
		end,
		SetRole = function(role: string)
			table.insert(w.Events, "Role:" .. role)
		end,
		Notify = function(players: { Player }, data: { [string]: any })
			local ids = {}
			for _, player in players do
				table.insert(ids, player.UserId)
			end
			table.insert(w.Notified, { UserIds = ids, Phase = data.Phase, Hint = data.Hint })
			table.insert(w.Events, "Notify:" .. tostring(data.Phase))
		end,
		StartReceiver = function(privateServerId: string): any
			table.insert(w.Events, "Receiver:" .. privateServerId)
			local start = w.StartReceiver
			return if start then start(privateServerId) else nil
		end,
		StopReceiver = function()
			table.insert(w.Events, "StopReceiver")
		end,
		Forget = function(player: Player)
			table.insert(w.Forgotten, player.UserId)
		end,
		Spawn = function(fn: () -> ())
			fn()
		end,
		Defer = function(fn: () -> ())
			fn()
		end,
		Log = SocialFakes.silentLog(),
	})
	return w
end

local function hint(matchId: string): { [string]: any }
	return { Kind = "Match", MatchId = matchId, QueueId = "Duels1v1", ModeId = "Duel", MapId = "Starter1v1", TeamSize = 1, SentAt = 1 }
end

local function back(reason: string): { [string]: any }
	return { Kind = "Return", FromMatchId = "M1", Reason = reason }
end

return function(t: TestKit.Context)
	t.it("a matched group's mock teleport starts the trip: arrive, match role, rotation paused, receiver", function()
		local w = world()
		local ok, code, serverId = w.Adapter:ReserveServer(777)
		t.expect(ok).toBe(true)
		local a = w.Players.Add(1)
		t.expect((w.Adapter:TeleportToReserved({ a }, 777, code, hint("M1")))).toBe(true)
		t.expect(#w.Adapter.Teleports).toBe(1) -- still recorded
		t.expect(w.Events).toEqual({ "Notify:Arrive", "Role:Match", "Suspend", "Receiver:" .. serverId })
		t.expect(w.Notified[1].UserIds).toEqual({ 1 })
		t.expect(w.Notified[1].Hint.MatchId).toBe("M1")
		t.expect(w.Forgotten).toEqual({ 1 })
		local state = w.Trip:GetState()
		t.expect(state.Active).toBe(true)
		t.expect(state.Phase).toBe("Playing")
		t.expect(state.PrivateServerId).toBe(serverId)
		t.expect(state.MatchId).toBe("M1")
		t.expect(state.UserIds).toEqual({ 1 })
	end)

	t.it("another group of the same match arrives into the trip; another match waits (StudioTripBusy)", function()
		local w = world()
		local _, code = w.Adapter:ReserveServer(777)
		local _, otherCode = w.Adapter:ReserveServer(777)
		local a, b, c = w.Players.Add(1), w.Players.Add(2), w.Players.Add(3)
		w.Adapter:TeleportToReserved({ a }, 777, code, hint("M1"))
		table.clear(w.Events)
		t.expect((w.Adapter:TeleportToReserved({ b }, 777, code, hint("M1")))).toBe(true)
		t.expect(w.Events).toEqual({ "Notify:Arrive" })
		t.expect(w.Trip:GetState().UserIds).toEqual({ 1, 2 })
		local ok, why = w.Adapter:TeleportToReserved({ c }, 777, otherCode, hint("M2"))
		t.expect(ok).toBe(false)
		t.expect(why).toBe("StudioTripBusy")
	end)

	t.it("the receiver's trip back ends it: receiver off, lobby role, Notify Return, rotation resumed", function()
		local w = world()
		local _, code = w.Adapter:ReserveServer(777)
		local a, stranger = w.Players.Add(1), w.Players.Add(9)
		w.Adapter:TeleportToReserved({ a }, 777, code, hint("M1"))
		table.clear(w.Events)
		-- a player sent back who is not on the trip (a stranger) changes nothing
		t.expect((w.Adapter:TeleportToPlace({ stranger }, 555, back("NotInMatch")))).toBe(true)
		t.expect(w.Events).toEqual({})
		t.expect(w.Trip:GetState().Active).toBe(true)
		w.Adapter:TeleportToPlace({ a }, 555, back("MatchEnded"))
		t.expect(w.Events).toEqual({ "StopReceiver", "Role:Lobby", "Notify:Return", "Resume" })
		t.expect(w.Notified[#w.Notified].UserIds).toEqual({ 1 })
		t.expect(w.Notified[#w.Notified].Hint.Reason).toBe("MatchEnded")
		local state = w.Trip:GetState()
		t.expect(state.Active).toBe(false)
		t.expect(state.LastReturn).toBe("MatchEnded")
		-- the next match can start a trip again
		local _, code2 = w.Adapter:ReserveServer(777)
		t.expect((w.Adapter:TeleportToReserved({ a }, 777, code2, hint("M3")))).toBe(true)
		t.expect(w.Trip:GetState().Trips).toBe(2)
	end)

	-- (2026-10-21, the user's Studio playtest: QUIT left the player in the trip match with no way back)
	t.it("a QUIT by the only player on the trip ends it like a real match server would send them back", function()
		local w = world()
		local _, code = w.Adapter:ReserveServer(777)
		local a = w.Players.Add(68666864)
		w.Adapter:TeleportToReserved({ a }, 777, code, hint("M1"))
		table.clear(w.Events)
		t.expect((w.Adapter:TeleportToPlace({ a }, 555, back("Quit")))).toBe(true)
		-- the trip match is abandoned (StopReceiver), the lobby role, the player's Return, the rotation back
		t.expect(w.Events).toEqual({ "StopReceiver", "Role:Lobby", "Notify:Return", "Resume" })
		t.expect(w.Notified[#w.Notified].UserIds).toEqual({ 68666864 })
		t.expect(w.Notified[#w.Notified].Hint.Reason).toBe("Quit")
		t.expect(w.Trip:GetState().Active).toBe(false)
		t.expect(w.Trip:GetState().LastReturn).toBe("Quit")
	end)

	t.it("with two players the first quitter gets their own Return and the other plays on; the last one ends it", function()
		local w = world()
		local _, code = w.Adapter:ReserveServer(777)
		local a, b = w.Players.Add(1), w.Players.Add(2)
		w.Adapter:TeleportToReserved({ a, b }, 777, code, hint("M1"))
		table.clear(w.Events)
		w.Adapter:TeleportToPlace({ a }, 555, back("Quit"))
		t.expect(w.Events).toEqual({ "Notify:Return" })
		t.expect(w.Notified[#w.Notified].UserIds).toEqual({ 1 })
		local state = w.Trip:GetState()
		t.expect(state.Active).toBe(true)
		t.expect(state.UserIds).toEqual({ 2 })
		w.Adapter:TeleportToPlace({ a }, 555, back("Quit")) -- the same player again: not on the trip any more
		t.expect(w.Events).toEqual({ "Notify:Return" })
		w.Adapter:TeleportToPlace({ b }, 555, back("Quit"))
		t.expect(w.Events).toEqual({ "Notify:Return", "StopReceiver", "Role:Lobby", "Notify:Return", "Resume" })
		t.expect(w.Notified[#w.Notified].UserIds).toEqual({ 2 })
		t.expect(w.Trip:GetState().Active).toBe(false)
	end)

	t.it("the trip ends when its last player leaves the server", function()
		local w = world()
		local _, code = w.Adapter:ReserveServer(777)
		local a, b = w.Players.Add(1), w.Players.Add(2)
		w.Adapter:TeleportToReserved({ a, b }, 777, code, hint("M1"))
		table.clear(w.Events)
		w.Trip:HandlePlayerRemoving(a)
		t.expect(w.Trip:GetState().Active).toBe(true)
		t.expect(w.Events).toEqual({})
		w.Trip:HandlePlayerRemoving(b)
		t.expect(w.Trip:GetState().Active).toBe(false)
		t.expect(w.Trip:GetState().LastReturn).toBe("Left")
		t.expect(w.Events).toEqual({ "StopReceiver", "Role:Lobby", "Notify:Return", "Resume" })
	end)

	t.it("every receiver failure that sends everyone back ends the trip", function()
		for _, reason in { "Aborted", "NoMatchRecord", "RecordUnavailable", "NobodyArrived", "StartFailed" } do
			local w = world()
			local _, code = w.Adapter:ReserveServer(777)
			local a = w.Players.Add(1)
			w.Adapter:TeleportToReserved({ a }, 777, code, hint("M1"))
			w.Adapter:TeleportToPlace({ a }, 555, { Kind = "Return", Reason = reason })
			t.expect(w.Trip:GetState().Active).toBe(false)
		end
	end)

	t.it("a failing mock teleport makes no trip; a non-match teleport neither; a manual Return ends a trip", function()
		local w = world()
		local _, code = w.Adapter:ReserveServer(777)
		local a = w.Players.Add(1)
		w.Adapter.FailTeleport = "nope"
		t.expect((w.Adapter:TeleportToReserved({ a }, 777, code, hint("M1")))).toBe(false)
		t.expect(w.Trip:GetState().Active).toBe(false)
		w.Adapter.FailTeleport = nil
		w.Adapter:TeleportToReserved({ a }, 777, code, { MatchId = "custom", Reconnect = true }) -- no Kind "Match"
		t.expect(w.Trip:GetState().Active).toBe(false)
		w.Adapter:TeleportToReserved({ a }, 777, code, hint("M1"))
		t.expect(w.Trip:Return("Manual")).toBe(true)
		t.expect(w.Trip:GetState().LastReturn).toBe("Manual")
		t.expect(w.Trip:Return("Manual")).toBe(false) -- nothing to end
	end)

	-- (2026-10-21, the lead's playtest: a queued Duels1v1 showed 8:40 a few seconds into ROUND 1, not 5:00)
	t.describe("the paused rotation's state", function()
		t.it("drops the lobby round and its clock and keeps the player's real Deployed", function()
			local paused = StudioTrip.pausedRotationState({
				Phase = "Round",
				MapId = "TidewaterPlaza",
				ModeId = "TeamDeathmatch",
				RoundEndsAt = 1520,
				Deployed = false,
			}, true)
			t.expect(paused.Phase).toBe("Loading")
			t.expect(paused.RoundEndsAt).toBeNil()
			t.expect(paused.Deployed).toBe(true)
			t.expect(paused.MapId).toBe("TidewaterPlaza")
			t.expect(StudioTrip.pausedRotationState({ Phase = "Loading", Deployed = false }, true).Phase).toBe("Loading")
		end)

		t.it("lets the match HUD count the trip match's own clock, not the paused lobby round's", function()
			local GameplayScreen =
				(require :: any)(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayScreen)
			local now = 1000
			local match = { Phase = "Playing", MatchEndsAt = now + 295 }
			local stale = { Phase = "Round", RoundEndsAt = now + 520, Deployed = true }
			t.expect(GameplayScreen.remaining({ Rotation = stale, Match = match }, now)).toBe(520) -- the bug: 8:40
			local paused = StudioTrip.pausedRotationState(stale, true)
			t.expect(GameplayScreen.remaining({ Rotation = paused, Match = match }, now)).toBe(295)
		end)
	end)

	t.describe("the real chain: receiver -> TeleportWatch -> the wrapped mock -> the trip", function()
		-- A trip whose receiver is the real MatchPlaceReceiver on a fake MatchService, sending players back through a real
		-- TeleportWatch over the wrapped mock (as MatchmakingService wires it in Studio).
		local function chain(): (World, any, () -> any)
			local w = world()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local fake = SocialFakes.matchService()
			local watch = TeleportWatch.new({
				Teleport = w.Adapter,
				Now = clock.Now,
				Delay = function(_seconds: number, fn: () -> ())
					fn()
				end,
				Spawn = function(fn: () -> ())
					fn()
				end,
				Log = SocialFakes.silentLog(),
			})
			local receiver: any = nil
			w.StartReceiver = function(privateServerId: string): any
				receiver = MatchPlaceReceiver.new({
					Store = store,
					PrivateServerId = privateServerId,
					Port = MatchPort.fromService(fake),
					Teleport = w.Adapter,
					LobbyPlaceId = 555,
					RosterWait = 5,
					Now = clock.Now,
					GetPlayers = w.Players.List,
					Wait = function(seconds: number)
						clock.Advance(seconds)
					end,
					Delay = function(_seconds: number, fn: () -> ())
						fn()
					end,
					SetAttribute = function() end,
					SetPlayerAttribute = function() end,
					SendToLobby = function(players: { Player }, data: any)
						watch:Send({ Kind = "ToLobby", Players = players, PlaceId = 555, Data = data })
					end,
					Log = SocialFakes.silentLog(),
				})
				local ok = receiver:Run()
				assert(ok, "the trip's receiver did not start the match")
				return receiver
			end
			local launcher = Launcher.reservedServer({
				Teleport = w.Adapter,
				Store = store,
				MatchPlaceId = 777,
				RecordTtl = 300,
				Now = clock.Now,
				Log = SocialFakes.silentLog(),
			})
			local a = w.Players.Add(68666864)
			local _, result = launcher:Launch({
				Kind = "Queue",
				MatchId = "M1",
				Settings = { ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", BotFill = true, TeamSize = 4, TeamAssignments = { [68666864] = 1 } } :: any,
				UserIds = { 68666864 },
				Players = {},
				QueueId = "QuickTeamDeathmatch",
				Seats = 8,
			})
			w.Adapter:TeleportToReserved({ a }, 777, (result :: any).AccessCode, hint("M1"))
			t.expect(#fake.Started).toBe(1) -- the trip's receiver started the recorded match
			return w, fake, function(): any
				return receiver
			end
		end

		t.it("QUIT MATCH: the receiver sends the quitter back, which ends the one-player trip", function()
			local w, _, receiver = chain()
			table.clear(w.Events)
			receiver():HandleParticipantLeft({ UserId = 68666864, Reason = "Quit" })
			t.expect(w.Events).toEqual({ "StopReceiver", "Role:Lobby", "Notify:Return", "Resume" })
			t.expect(w.Notified[#w.Notified].Hint).toEqual({ Kind = "Return", FromMatchId = "M1", Reason = "Quit" })
			t.expect(w.Trip:GetState().Active).toBe(false)
		end)

		t.it("the match's end (Resetting + ReturnDelay) sends everyone back, which ends the trip", function()
			local w, _, receiver = chain()
			table.clear(w.Events)
			receiver():HandlePhaseChanged("Resetting", "Results")
			t.expect(w.Events).toEqual({ "StopReceiver", "Role:Lobby", "Notify:Return", "Resume" })
			t.expect(w.Notified[#w.Notified].Hint.Reason).toBe("MatchEnded")
			t.expect(w.Trip:GetState().LastReturn).toBe("MatchEnded")
		end)
	end)
end
