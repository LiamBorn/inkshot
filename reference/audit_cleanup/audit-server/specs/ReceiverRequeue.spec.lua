--!strict
-- Audit/Server (2026-11-12) server_match#1, MatchmakingService/MatchPlaceReceiver on an arcade vote server: a player who
-- quit, searched again and was seated in the same open match plays on (playing(): the vote, LOBBY, the next match).
-- Before the fix the receiver never cleared sentBack / onTrip, so the returning player was left out for good.
-- server_match#3: at the match end the receiver removes only this match's reconnect records (members only grows, so a
-- member who left and was sent on to another match used to lose the record for that one).
-- server_match#40: a ballot counts only from the match's players.

local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local Launcher = require(Services.MatchmakingService.Launcher)
local MatchPlaceReceiver = require(Services.MatchmakingService.MatchPlaceReceiver)
local MatchPort = require(Services.MatchmakingService.MatchPort)
local MatchReconnect = require(Services.MatchmakingService.MatchReconnect)
local MatchVote = require(Services.MatchmakingService.MatchVote)
local TeleportAdapter = require(Services.MatchmakingService.TeleportAdapter)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Parent.Social.Fakes.SocialFakes)

local MODES = { "CaptureTheFlag", "TeamDeathmatch", "FreeForAll" }
local TIDEWATER: MatchVote.Candidate = { MapId = "TidewaterPlaza", DisplayName = "Tidewater Plaza", Modes = table.clone(MODES) }
local TDM = "TidewaterPlaza:TeamDeathmatch"

-- An arcade CTF match server for users 1 and 2 (MatchVote.spec's receiver world, trimmed); with reconnect records when asked.
local function world(withReconnect: boolean?): any
	local clock = SocialFakes.clock(1000)
	local w: any = {
		Clock = clock,
		Store = MockMemoryStore.new(clock.Now),
		Adapter = TeleportAdapter.mock(),
		Players = SocialFakes.players(),
		Fake = SocialFakes.matchService(),
		States = {},
	}
	w.Fake.SetPhaseDurations = function(_self: any, _overrides: any) end
	local launcher = Launcher.reservedServer({
		Teleport = w.Adapter,
		Store = w.Store,
		MatchPlaceId = 777,
		RecordTtl = 600,
		Now = clock.Now,
		Log = SocialFakes.silentLog(),
	})
	assert(launcher:Launch({
		Kind = "Queue",
		MatchId = "M-REQUEUE",
		Settings = {
			ModeId = "CaptureTheFlag",
			MapId = "TidewaterPlaza",
			BotFill = true,
			BotDifficulty = "Fresh",
			TimeOfDay = "Day",
			Ranked = false,
			TeamAssignments = { [1] = 1, [2] = 2 },
			TeamSize = 4,
		},
		UserIds = { 1, 2 },
		Players = {},
		QueueId = "QuickCaptureTheFlag",
		Seats = 8,
	}), "launch failed")
	w.Players.Add(1)
	w.Players.Add(2)
	w.Reconnect = if withReconnect then MatchReconnect.new({ Store = w.Store, Ttl = 900 }) else nil
	w.Receiver = MatchPlaceReceiver.new({
		Store = w.Store,
		Reconnect = w.Reconnect,
		PrivateServerId = "mock-server-1",
		Port = MatchPort.fromService(w.Fake),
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
		SetAttribute = function(_name: string, _value: any) end,
		SetPlayerAttribute = function(_player: Player, _name: string, _value: any) end,
		Notify = function(_player: Player, _payload: any) end,
		IsActive = function(): boolean
			return true
		end,
		NewVote = function(live: MatchVote.LiveHooks): MatchVote.MatchVote?
			local vote = MatchVote.new({
				Now = clock.Now,
				GetPlayers = live.GetPlayers,
				Send = function(player: any, state: any)
					local list = w.States[player.UserId] or {}
					table.insert(list, state)
					w.States[player.UserId] = list
				end,
				Notify = function(_player: any, _payload: any) end,
				GetCandidates = function(_modes: { string }): { MatchVote.Candidate }
					return { TIDEWATER }
				end,
				Leave = live.Leave,
				OnStop = live.OnStop,
				Random = Random.new(3),
				Log = SocialFakes.silentLog(),
				Rules = {},
				ShowLength = 20.35,
				VoteDuration = 10,
				VoteModes = table.clone(MODES),
				Replay = true,
			})
			w.Vote = vote
			return vote
		end,
		Log = SocialFakes.silentLog(),
	})
	return w
end

-- Results (the show), then the vote opens.
local function toVote(w: any)
	w.Fake.Phase = "Results"
	w.Receiver:HandlePhaseChanged("Results", "Ended")
	w.Clock.Advance(20.35)
	w.Vote:Step()
end

-- Results end (the lock), MatchService idle: the next match starts on this server.
local function toNext(w: any)
	w.Fake.Phase = "Resetting"
	w.Receiver:HandlePhaseChanged("Resetting", "Results")
	w.Fake.Phase = "Lobby"
	w.Receiver:HandlePhaseChanged("Lobby", "Resetting")
end

local function statesOf(w: any, userId: number): number
	local list = w.States[userId]
	return if list ~= nil then #list else 0
end

return function(t: TestKit.Context)
	t.describe("a player back in the same open match (server_match#1)", function()
		t.it("quit, left, searched again, landed here: gets the vote and a seat in the next match", function()
			local w = world()
			local r = w.Receiver
			t.expect((r:Run())).toBe(true)
			w.Fake.Phase = "Playing"
			local bob = w.Players.Find(2) :: Player
			r:HandleParticipantLeft({ UserId = 2, Reason = "Quit" }) -- QUIT MATCH: back to a lobby
			t.expect(r:GetState().SentBack["2"]).toBe("Quit")
			w.Players.Remove(2)
			r:HandlePlayerRemoving(bob)
			t.expect(r:GetState().SentBack["2"]).toBeNil()
			local back = w.Players.Add(2) -- the lobby seated him in this same open match
			r:HandlePlayerAdded(back)
			local seen = statesOf(w, 2)
			toVote(w)
			t.expect(statesOf(w, 2) > seen).toBe(true) -- the vote reaches him
			t.expect(((w.Vote :: any):Request(back, { OptionId = TDM }))).toBe(true) -- his ballot counts
			toNext(w)
			t.expect((r:GetRecord() :: MatchPlaceReceiver.MatchRecord).UserIds).toEqual({ 1, 2 }) -- seated
		end)

		t.it("an arrival clears a send-back mark this receiver never saw leave", function()
			local w = world()
			local r = w.Receiver
			r:Run()
			w.Fake.Phase = "Playing"
			r:HandleParticipantLeft({ UserId = 2, Reason = "Quit" })
			t.expect(r:GetState().SentBack["2"]).toBe("Quit")
			w.Players.Remove(2) -- he left while this receiver was not listening (no HandlePlayerRemoving)
			r:HandlePlayerAdded(w.Players.Add(2))
			t.expect(r:GetState().SentBack["2"]).toBeNil()
		end)
	end)

	t.describe("reconnect records at the match end (server_match#3)", function()
		t.it("only this match's go: a member who moved on to another match keeps that one's record", function()
			local w = world(true)
			local r = w.Receiver
			t.expect((r:Run())).toBe(true)
			w.Fake.Phase = "Playing"
			w.Reconnect:RememberAsync({ 1 }, { MatchId = "M-REQUEUE", PlaceId = 777, AccessCode = "code-1" })
			-- 2 left this match and was sent on to another one: his record points there now
			local other = { MatchId = "M-OTHER", PlaceId = 777, AccessCode = "code-2" }
			w.Reconnect:RememberAsync({ 2 }, other)
			r:HandleMatchEnded("M-REQUEUE")
			t.expect(w.Reconnect:LookupAsync(1)).toBeNil()
			t.expect(w.Reconnect:LookupAsync(2)).toEqual(other)
			-- a server closing mid-match (HandleMatchEnded(nil)) also removes only this match's records
			w.Reconnect:RememberAsync({ 1 }, { MatchId = "M-REQUEUE", PlaceId = 777, AccessCode = "code-1" })
			r:HandleMatchEnded(nil)
			t.expect(w.Reconnect:LookupAsync(1)).toBeNil()
			t.expect(w.Reconnect:LookupAsync(2)).toEqual(other)
		end)
	end)

	t.describe("ballots (server_match#40)", function()
		t.it("count only from the match's players, not from anyone else on the server", function()
			local w = world()
			local r = w.Receiver
			t.expect((r:Run())).toBe(true)
			w.Fake.Phase = "Playing"
			local stranger = w.Players.Add(9) -- on this server, not in the match
			toVote(w)
			local ok, reason = (w.Vote :: any):Request(stranger, { OptionId = TDM })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotInMatch")
			t.expect(((w.Vote :: any):Request(w.Players.Find(1), { OptionId = TDM }))).toBe(true)
		end)
	end)
end
