--!strict
-- MatchVote (map voting 2026-10-22, mv-match; reference/map_voting/build/CONTRACT.md "Match servers", PLAN.md §2 / §5 /
-- §14 C12-C13, D1 / D5 / D18 / D22): an arcade match server votes the next mode + map after the round-end show and
-- plays it on the same server. The config (who votes, the 30.35 s Results), the options over the arcade pool (three
-- cards on Tidewater, REPLAY on the mode just played), ballots (one per player, changeable, leavers dropped, only
-- players' requests count), the lock (Results end / EndsAt, ties, no votes), the state (Source "Match", Voting ->
-- Loading -> Round), the requests (Notify MapVote answers, the reserved "Lobby" = leave now), and MatchPlaceReceiver's
-- next match here (bots refill, teams, the record and the open-match entry follow the mode; Duels and "no vote
-- possible" go back as before; nobody left = nothing starts).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local Services = ServerScriptService.Server.Services
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local Launcher = require(Services.MatchmakingService.Launcher)
local MatchPlaceReceiver = require(Services.MatchmakingService.MatchPlaceReceiver)
local MatchPort = require(Services.MatchmakingService.MatchPort)
local MatchVote = require(Services.MatchmakingService.MatchVote)
local OpenMatches = require(Services.MatchmakingService.OpenMatches)
local TeleportAdapter = require(Services.MatchmakingService.TeleportAdapter)
local RotationRules = require(Services.RotationService.RotationRules)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Fakes.SocialFakes)

local MODES = { "CaptureTheFlag", "TeamDeathmatch", "FreeForAll" }
local TIDEWATER: MatchVote.Candidate = { MapId = "TidewaterPlaza", DisplayName = "Tidewater Plaza", Modes = table.clone(MODES) }
local CTF = "TidewaterPlaza:CaptureTheFlag"
local TDM = "TidewaterPlaza:TeamDeathmatch"
local FFA = "TidewaterPlaza:FreeForAll"
local MATCH_PLACE = 777
local LOBBY_PLACE = 555

type VoteWorld = {
	Clock: SocialFakes.Clock,
	Players: SocialFakes.PlayerDirectory,
	Vote: MatchVote.MatchVote,
	States: { [number]: { any } },
	Notes: { [number]: { any } },
	Reports: { { UserId: number, Reason: string? } },
	Left: { number },
	LeaveAnswer: { any },
}

local function voteWorld(extra: { [string]: any }?): VoteWorld
	local clock = SocialFakes.clock(1000)
	local players = SocialFakes.players()
	local w: any = { Clock = clock, Players = players, States = {}, Notes = {}, Reports = {}, Left = {}, LeaveAnswer = { true } }
	local hooks: any = {
		Now = clock.Now,
		GetPlayers = players.List,
		Send = function(player: any, state: any)
			local list = w.States[player.UserId] or {}
			table.insert(list, state)
			w.States[player.UserId] = list
		end,
		Notify = function(player: any, payload: any)
			local list = w.Notes[player.UserId] or {}
			table.insert(list, payload)
			w.Notes[player.UserId] = list
		end,
		Report = function(player: any, reason: string?)
			table.insert(w.Reports, { UserId = player.UserId, Reason = reason })
		end,
		GetCandidates = function(_modes: { string }): { MatchVote.Candidate }
			return { TIDEWATER }
		end,
		Leave = function(player: any): (boolean, string?)
			table.insert(w.Left, player.UserId)
			return w.LeaveAnswer[1], w.LeaveAnswer[2]
		end,
		Random = Random.new(7),
		Log = SocialFakes.silentLog(),
		Rules = {}, -- the local copies of the rules (RotationRules' are checked separately)
		ShowLength = 20.35,
		VoteDuration = 10,
		VoteModes = table.clone(MODES),
		Replay = true,
	}
	for key, value in extra or {} do
		hooks[key] = value
	end
	w.Vote = MatchVote.new(hooks)
	return w :: VoteWorld
end

local function lastState(w: VoteWorld, userId: number): any
	local list = w.States[userId]
	return if list ~= nil then list[#list] else nil
end

local function lastNote(w: VoteWorld, userId: number): any
	local list = w.Notes[userId]
	return if list ~= nil then list[#list] else nil
end

-- Opens the vote: the match (TDM on Tidewater) reached Results, the show ran.
local function openVote(w: VoteWorld, modeId: string?)
	w.Vote:BeginResults({ MapId = "TidewaterPlaza", ModeId = modeId or "TeamDeathmatch" })
	w.Clock.Advance(20.35)
	w.Vote:Step()
end

local function optionIds(options: { any }): { string }
	local ids: { string } = {}
	for _, option in options do
		table.insert(ids, option.Id)
	end
	return ids
end

------------------------------------------------------------------------------------------------
-- The receiver's world (Teleport.spec's, plus the vote)
------------------------------------------------------------------------------------------------

type ReceiverWorld = {
	Clock: SocialFakes.Clock,
	Store: any,
	Adapter: any,
	Players: SocialFakes.PlayerDirectory,
	Fake: any,
	Durations: { any },
	Attributes: { [string]: any },
	PlayerAttributes: { [number]: { [string]: any } },
	Notes: { [number]: { any } },
	States: { [number]: { any } },
	Vote: MatchVote.MatchVote?,
	Receiver: MatchPlaceReceiver.MatchPlaceReceiver,
}

local function arcadeSettings(modeId: string): any
	return {
		ModeId = modeId,
		MapId = "TidewaterPlaza",
		BotFill = true,
		BotDifficulty = "Fresh",
		TimeOfDay = "Day",
		Ranked = false,
		TeamAssignments = if modeId == "FreeForAll" then nil else { [1] = 1, [2] = 2 },
		TeamSize = if modeId == "FreeForAll" then nil else 4,
	}
end

local function receiverWorld(queueId: string, settings: any, extra: { [string]: any }?): ReceiverWorld
	local clock = SocialFakes.clock(1000)
	local w: any = {
		Clock = clock,
		Store = MockMemoryStore.new(clock.Now),
		Adapter = TeleportAdapter.mock(),
		Players = SocialFakes.players(),
		Fake = SocialFakes.matchService(),
		Durations = {},
		Attributes = {},
		PlayerAttributes = {},
		Notes = {},
		States = {},
	}
	w.Fake.SetPhaseDurations = function(_self: any, overrides: any)
		table.insert(w.Durations, overrides)
	end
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
		MatchId = "M-ARCADE",
		Settings = settings,
		UserIds = { 1, 2 },
		Players = {},
		QueueId = queueId,
		Seats = 8,
	})
	assert(ok, "launch failed")
	w.Players.Add(1)
	w.Players.Add(2)
	local options: any = {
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
		Delay = function(_seconds: number, fn: () -> ())
			fn()
		end,
		SetAttribute = function(name: string, value: any)
			w.Attributes[name] = value
		end,
		SetPlayerAttribute = function(player: Player, name: string, value: any)
			local bag = w.PlayerAttributes[player.UserId] or {}
			bag[name] = value
			w.PlayerAttributes[player.UserId] = bag
		end,
		Notify = function(player: Player, payload: any)
			local list = w.Notes[player.UserId] or {}
			table.insert(list, payload)
			w.Notes[player.UserId] = list
		end,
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
				Notify = function(player: any, payload: any)
					local list = w.Notes[player.UserId] or {}
					table.insert(list, payload)
					w.Notes[player.UserId] = list
				end,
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
	}
	for key, value in extra or {} do
		options[key] = value
	end
	w.Receiver = MatchPlaceReceiver.new(options)
	return w :: ReceiverWorld
end

local function lastTeleport(w: ReceiverWorld): any
	return w.Adapter.Teleports[#w.Adapter.Teleports]
end

-- The first match runs to its Results; the show plays; the vote opens.
local function toVote(w: ReceiverWorld)
	local r = w.Receiver
	w.Fake.Phase = "Results"
	r:HandlePhaseChanged("Results", "Ended")
	w.Clock.Advance(20.35)
	local vote = w.Vote :: MatchVote.MatchVote
	vote:Step()
end

-- Results end (Resetting, the lock), then MatchService idle: the next match starts here.
local function toNext(w: ReceiverWorld)
	local r = w.Receiver
	w.Fake.Phase = "Resetting"
	r:HandlePhaseChanged("Resetting", "Results")
	w.Fake.Phase = "Lobby"
	r:HandlePhaseChanged("Lobby", "Resetting")
end

return function(t: TestKit.Context)
	t.describe("config", function()
		t.it("arcade servers vote: the switch, the modes in order, Results = the show + the vote", function()
			local arcade = (QueueConfig :: any).Arcade
			t.expect(arcade.NextMatchVote).toBe(true)
			t.expect(arcade.VoteModes).toEqual(MODES)
			t.expect(arcade.VoteReplay).toBe(true)
			t.expect(arcade.LeaveLead).toBe(1.6)
			t.expect(MatchVote.voteModes()).toEqual(MODES)
			local timeline = MatchEndConfig.Timeline
			t.expect(MatchVote.showLength()).toBeCloseTo(timeline.MvpLength + timeline.JudgeLength + timeline.LineupLength, 1e-6)
			t.expect(MatchVote.showLength()).toBeCloseTo(MatchConfig.PhaseDurations.Results, 1e-6)
			t.expect(MatchVote.showLength({ Enabled = false }, nil)).toBe(MatchConfig.PhaseDurations.Results)
			t.expect(MatchVote.voteDuration()).toBe(RotationConfig.VoteDuration)
			t.expect(MatchVote.resultsLength()).toBeCloseTo(20.35 + RotationConfig.VoteDuration, 1e-6)
		end)

		t.it("only the arcade playlists vote: Duels, Turf War, ranked, dev and custom matches never", function()
			t.expect(MatchVote.arcadePlaylistFor("CaptureTheFlag")).toBe("QuickCaptureTheFlag")
			t.expect(MatchVote.arcadePlaylistFor("TeamDeathmatch")).toBe("QuickTeamDeathmatch")
			t.expect(MatchVote.arcadePlaylistFor("FreeForAll")).toBe("QuickFreeForAll")
			t.expect(MatchVote.arcadePlaylistFor("Duel")).toBeNil()
			for _, id in { "QuickCaptureTheFlag", "QuickTeamDeathmatch", "QuickFreeForAll" } do
				t.expect(MatchVote.votesAfter(id)).toBe(true)
			end
			for _, id in { "Duels1v1", "Duels2v2", "Duels3v3", "Duels4v4", "DevSolo", "DevDummy", "QuickTurfWar", "QuickGunGame", "RankedTurfWar", "Custom" } do
				t.expect(MatchVote.votesAfter(id)).toBe(false)
			end
			t.expect(MatchVote.votesAfter(nil)).toBe(false)
		end)

		t.it("NextMatchVote = false (or no vote mode): no arcade server votes", function()
			t.expect(MatchVote.votesAfter("QuickTeamDeathmatch", { NextMatchVote = false, VoteModes = MODES })).toBe(false)
			t.expect(MatchVote.votesAfter("QuickTeamDeathmatch", { NextMatchVote = true, VoteModes = {} })).toBe(false)
			t.expect(MatchVote.votesAfter("QuickTeamDeathmatch", { NextMatchVote = true, VoteModes = { "Duel", "TurfWar" } })).toBe(false)
			t.expect(MatchVote.voteModes({ VoteModes = { "FreeForAll", "Duel", "FreeForAll", "CaptureTheFlag" } })).toEqual({ "FreeForAll", "CaptureTheFlag" })
		end)
	end)

	t.describe("options over the arcade pool", function()
		t.it("Tidewater only: three cards on one map, CTF · TDM · FFA, REPLAY on the mode just played", function()
			for _, rules in { {}, RotationRules } do
				local options = MatchVote.pickOptions({ TIDEWATER }, MODES, { MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch" }, Random.new(1), true, rules)
				t.expect(optionIds(options)).toEqual({ CTF, TDM, FFA })
				t.expect(options[1].Replay).toBe(false)
				t.expect(options[2].Replay).toBe(true)
				t.expect(options[3].Replay).toBe(false)
				t.expect(options[2].DisplayName).toBe("Tidewater Plaza")
				t.expect(options[3].ModeId).toBe("FreeForAll")
			end
		end)

		t.it("a second map: the replay keeps its map, the other modes avoid the map just played", function()
			local coral: MatchVote.Candidate = { MapId = "CoralDocks", DisplayName = "Coral Docks", Modes = { "CaptureTheFlag", "FreeForAll" } }
			for _, rules in { {}, RotationRules } do
				for seed = 1, 5 do
					local options = MatchVote.pickOptions({ TIDEWATER, coral }, MODES, { MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch" }, Random.new(seed), true, rules)
					t.expect(optionIds(options)).toEqual({ "CoralDocks:CaptureTheFlag", TDM, "CoralDocks:FreeForAll" })
					t.expect(options[2].Replay).toBe(true)
					t.expect(options[1].DisplayName).toBe("Coral Docks")
				end
			end
			-- replay off: TDM's only host is the map just played, so it still comes up there (tagged by chance)
			local off = MatchVote.pickOptions({ TIDEWATER, coral }, MODES, { MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch" }, Random.new(2), false, {})
			t.expect(off[2].Id).toBe(TDM)
		end)

		t.it("a mode no map hosts drops out; no pool, no options", function()
			local only: MatchVote.Candidate = { MapId = "Box", Modes = { "TeamDeathmatch" } }
			local options = MatchVote.pickOptions({ only }, MODES, nil, Random.new(1), true, {})
			t.expect(optionIds(options)).toEqual({ "Box:TeamDeathmatch" })
			t.expect(options[1].DisplayName).toBe("Box")
			t.expect(#MatchVote.pickOptions({}, MODES, nil, Random.new(1), true, {})).toBe(0)
		end)

		t.it("the arcade pool: per vote mode the maps the configs list that the place has (audit 2026-11-12, fix 10)", function()
			local catalog = {
				IsModeAllowed = function(modeId: string): boolean
					return modeId ~= "FreeForAll"
				end,
				GetMapsForMode = function(modeId: string): { string }
					return if modeId == "CaptureTheFlag" then { "TidewaterPlaza" } else { "TidewaterPlaza", "CoralDocks" }
				end,
			}
			local maps = {
				GetMapInfo = function(_self: any, mapId: string): any
					return if mapId == "TidewaterPlaza" then { DisplayName = "Tidewater Plaza" } else nil
				end,
			}
			local pool = MatchVote.arcadeCandidates(catalog, maps, MODES)
			-- CoralDocks is in the place but in no config's map list: never offered (Audit/Server/VoteMaps)
			t.expect(#pool).toBe(1)
			t.expect(pool[1].MapId).toBe("TidewaterPlaza")
			t.expect(pool[1].Modes).toEqual({ "CaptureTheFlag", "TeamDeathmatch" })
			t.expect(pool[1].DisplayName).toBe("Tidewater Plaza")
		end)
	end)

	t.describe("the vote", function()
		t.it("opens after the show (Voting, Source Match), takes one changeable ballot per player, in vote order", function()
			local w = voteWorld()
			local alice, bob = w.Players.Add(1), w.Players.Add(2)
			w.Vote:BeginResults({ MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch" })
			w.Clock.Advance(20)
			w.Vote:Step()
			t.expect(lastState(w, 1)).toBeNil() -- the show still runs: nothing sent
			t.expect(w.Vote:SubmitVote(alice, CTF)).toBe(false)
			w.Clock.Advance(0.5) -- past the show's 20.35 s: the next Step opens it (at 1020.5)
			w.Vote:Step()
			local state = lastState(w, 1)
			t.expect(state.Phase).toBe("Voting")
			t.expect(state.Source).toBe("Match")
			t.expect(state.Deployed).toBe(true)
			t.expect(state.RoundEndsAt).toBeNil()
			t.expect(state.MapId).toBe("TidewaterPlaza")
			t.expect(state.ModeId).toBe("TeamDeathmatch")
			t.expect(optionIds(state.Vote.Options)).toEqual({ CTF, TDM, FFA })
			t.expect(state.Vote.Options[2].Replay).toBe(true)
			t.expect(state.Vote.Options[1].Replay).toBeNil()
			t.expect(state.Vote.EndsAt).toBeCloseTo(1030.5, 1e-6)
			t.expect(state.Vote.Options[1].DisplayName).toBe("Tidewater Plaza")
			t.expect((w.Vote:SubmitVote(alice, CTF))).toBe(true)
			t.expect((w.Vote:SubmitVote(bob, CTF))).toBe(true)
			t.expect((w.Vote:SubmitVote(alice, FFA))).toBe(true) -- changed: alice is now FFA's newest voter
			t.expect((w.Vote:SubmitVote(alice, FFA))).toBe(true) -- the same ballot again: nothing changes
			w.Vote:Step() -- ballots go out at the next Step (coalesced)
			local mine = lastState(w, 1).Vote
			t.expect(mine.MyVote).toBe(FFA)
			t.expect(lastState(w, 2).Vote.MyVote).toBe(CTF)
			t.expect(mine.Options[1].Votes).toBe(1)
			t.expect(mine.Options[1].Voters).toEqual({ 2 })
			t.expect(mine.Options[3].Voters).toEqual({ 1 })
			t.expect(mine.Options[2].Votes).toBe(0)
			t.expect(mine.Options[2].Voters).toEqual({})
		end)

		t.it("refuses a ballot before the vote, for an unknown card and after the lock", function()
			local w = voteWorld()
			local alice = w.Players.Add(1)
			local ok, reason = w.Vote:SubmitVote(alice, CTF)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotVoting")
			openVote(w)
			ok, reason = w.Vote:SubmitVote(alice, "TidewaterPlaza:Duel")
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotAnOption")
			w.Vote:Lock()
			ok, reason = w.Vote:SubmitVote(alice, CTF)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotVoting")
		end)

		t.it("a leaver's ballot goes; only players' requests count (bots never vote)", function()
			local w = voteWorld()
			local alice, bob = w.Players.Add(1), w.Players.Add(2)
			openVote(w)
			w.Vote:SubmitVote(alice, TDM)
			w.Vote:SubmitVote(bob, TDM)
			w.Players.Remove(2)
			w.Vote:HandlePlayerRemoving(bob)
			w.Vote:Step()
			local view = lastState(w, 1).Vote
			t.expect(view.Options[2].Votes).toBe(1)
			t.expect(view.Options[2].Voters).toEqual({ 1 })
			local total = 0
			for _, option in view.Options do
				total += option.Votes
				t.expect(#option.Voters).toBe(option.Votes)
			end
			t.expect(total).toBe(1)
		end)

		t.it("locks at the vote's end: the most votes win (Loading, WinnerOptionId, the winner's map + mode)", function()
			local w = voteWorld()
			local a, b, c = w.Players.Add(1), w.Players.Add(2), w.Players.Add(3)
			openVote(w)
			w.Vote:SubmitVote(a, FFA)
			w.Vote:SubmitVote(b, FFA)
			w.Vote:SubmitVote(c, CTF)
			w.Clock.Advance(9.9)
			w.Vote:Step()
			t.expect(w.Vote:GetPhase()).toBe("Voting")
			w.Clock.Advance(0.2)
			w.Vote:Step()
			t.expect(w.Vote:GetPhase()).toBe("Loading")
			local state = lastState(w, 3)
			t.expect(state.Phase).toBe("Loading")
			t.expect(state.Vote.WinnerOptionId).toBe(FFA)
			t.expect(state.Vote.WinnerMapId).toBe("TidewaterPlaza")
			t.expect(state.ModeId).toBe("FreeForAll")
			t.expect(state.Vote.MyVote).toBe(CTF)
			t.expect((w.Vote:GetWinner() :: MatchVote.Option).Id).toBe(FFA)
			t.expect((w.Vote:Lock() :: MatchVote.Option).Id).toBe(FFA) -- Resetting after the lock: the same winner
		end)

		t.it("MatchService's Results end (Resetting) locks before EndsAt", function()
			local w = voteWorld()
			local a = w.Players.Add(1)
			openVote(w)
			w.Vote:SubmitVote(a, CTF)
			w.Clock.Advance(4)
			local winner = w.Vote:Lock() :: MatchVote.Option
			t.expect(winner.Id).toBe(CTF)
			t.expect(lastState(w, 1).Vote.WinnerOptionId).toBe(CTF)
		end)

		t.it("a tie goes to a random one of the tied; no votes to a random card", function()
			for seed = 1, 6 do
				local w = voteWorld({ Random = Random.new(seed) })
				local a, b = w.Players.Add(1), w.Players.Add(2)
				openVote(w)
				w.Vote:SubmitVote(a, CTF)
				w.Vote:SubmitVote(b, FFA)
				local id = (w.Vote:Lock() :: MatchVote.Option).Id
				t.expect(id == CTF or id == FFA).toBe(true)
				local quiet = voteWorld({ Random = Random.new(seed) })
				quiet.Players.Add(1)
				openVote(quiet)
				local picked = (quiet.Vote:Lock() :: MatchVote.Option).Id
				t.expect(table.find({ CTF, TDM, FFA }, picked)).never.toBeNil()
			end
		end)

		t.it("no vote ran (the show cut short): another mode at random, nothing sent", function()
			for seed = 1, 6 do
				local w = voteWorld({ Random = Random.new(seed) })
				w.Players.Add(1)
				w.Vote:BeginResults({ MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch" })
				w.Clock.Advance(3)
				local winner = w.Vote:Lock() :: MatchVote.Option
				t.expect(winner.ModeId).never.toBe("TeamDeathmatch")
				t.expect(lastState(w, 1)).toBeNil()
			end
		end)

		t.it("the next match's Intro clears it: Phase Round without a Vote, sent once", function()
			local w = voteWorld()
			w.Players.Add(1)
			openVote(w)
			w.Vote:Lock()
			local sent = #w.States[1]
			w.Vote:Clear()
			t.expect(#w.States[1]).toBe(sent + 1)
			local state = lastState(w, 1)
			t.expect(state.Phase).toBe("Round")
			t.expect(state.Vote).toBeNil()
			t.expect(state.Source).toBe("Match")
			w.Vote:Clear()
			t.expect(#w.States[1]).toBe(sent + 1)
		end)

		t.it("a player arriving while it shows gets it at once; nothing before or after", function()
			local w = voteWorld()
			local late = w.Players.Add(5)
			w.Vote:SendState(late)
			t.expect(lastState(w, 5)).toBeNil()
			openVote(w)
			local count = #w.States[5]
			w.Vote:SendState(late)
			t.expect(#w.States[5]).toBe(count + 1)
			t.expect(lastState(w, 5).Phase).toBe("Voting")
		end)
	end)

	t.describe("requests (RotationService's delegate)", function()
		t.it("answers every ballot with Notify MapVote, the V1 { MapId } = the first card on that map", function()
			local w = voteWorld()
			local alice = w.Players.Add(1)
			t.expect(w.Vote:HandleRequest(alice, { OptionId = CTF })).toBe(true)
			local note = lastNote(w, 1)
			t.expect(note.Kind).toBe("MapVote")
			t.expect(note.Data.Ok).toBe(false)
			t.expect(note.Data.Reason).toBe("NotVoting")
			t.expect(#w.Reports).toBe(1)
			openVote(w)
			t.expect(w.Vote:HandleRequest(alice, { OptionId = TDM })).toBe(true)
			t.expect(lastNote(w, 1).Data).toEqual({ Ok = true, OptionId = TDM, MapId = "TidewaterPlaza" })
			t.expect(w.Vote:HandleRequest(alice, { MapId = "TidewaterPlaza" })).toBe(true)
			t.expect(lastNote(w, 1).Data.OptionId).toBe(CTF) -- the first card on the map
			w.Vote:Step()
			t.expect(lastState(w, 1).Vote.MyVote).toBe(CTF)
			t.expect(w.Vote:HandleRequest(alice, { OptionId = "Nope:Mode" })).toBe(true)
			t.expect(lastNote(w, 1).Data.Reason).toBe("NotAnOption")
			t.expect(w.Reports[#w.Reports].Reason).toBe("NotAnOption")
		end)

		t.it("the reserved Lobby option leaves now through the receiver; a refusal is told, never reported", function()
			local w = voteWorld()
			local alice, bob = w.Players.Add(1), w.Players.Add(2)
			openVote(w)
			w.Vote:SubmitVote(alice, CTF)
			t.expect(w.Vote:HandleRequest(alice, { OptionId = MatchVote.LEAVE })).toBe(true)
			t.expect(w.Left).toEqual({ 1 })
			t.expect(lastNote(w, 1)).toBeNil() -- the receiver's Leave notice is its own (no MapVote answer)
			w.Vote:Step()
			t.expect(lastState(w, 2).Vote.Options[1].Votes).toBe(0) -- the leaver's ballot went with them
			local ok, reason = w.Vote:SubmitVote(alice, TDM)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Leaving")
			w.LeaveAnswer = { false, "MatchLive" }
			local reports = #w.Reports
			w.Vote:HandleRequest(bob, { OptionId = MatchVote.LEAVE })
			t.expect(lastNote(w, 2)).toEqual({ Kind = "MatchTrip", Data = { Phase = "LeaveRefused", Reason = "MatchLive" } })
			t.expect(#w.Reports).toBe(reports)
		end)

		t.it("a stopped vote hands every request back (the lobby rotation answers) and sends nothing", function()
			local w = voteWorld()
			local alice = w.Players.Add(1)
			openVote(w)
			local sent = #w.States[1]
			w.Vote:Stop("ServerRole")
			t.expect(w.Vote:IsStopped()).toBe(true)
			t.expect(w.Vote:HandleRequest(alice, { OptionId = CTF })).toBe(false)
			w.Vote:Step()
			w.Vote:Clear()
			t.expect(#w.States[1]).toBe(sent)
			t.expect(w.Vote:Lock()).toBeNil()
		end)

		t.it("RotationRules' shared rules resolve requests and ids when they exist", function()
			local rules: any = RotationRules
			local options = MatchVote.pickOptions({ TIDEWATER }, MODES, nil, Random.new(1), true, rules)
			t.expect(MatchVote.resolve(options, nil, "TidewaterPlaza", rules)).toBe(CTF)
			t.expect(MatchVote.resolve(options, FFA, nil, rules)).toBe(FFA)
			t.expect(MatchVote.resolve(options, "x", nil, rules)).toBeNil()
			t.expect(MatchVote.optionId("TidewaterPlaza", "FreeForAll", rules)).toBe(FFA)
			t.expect(MatchVote.tally({ CTF, TDM }, { a = TDM }, Random.new(1), rules)).toBe(TDM)
		end)
	end)

	t.describe("the receiver: the next match on this server", function()
		t.it("an arcade server stretches Results to show + vote, flags the clients and starts the winner here", function()
			local w = receiverWorld("QuickCaptureTheFlag", arcadeSettings("CaptureTheFlag"))
			local r = w.Receiver
			t.expect((r:Run())).toBe(true)
			t.expect(#w.Fake.Started).toBe(1)
			t.expect(w.Durations[1].Results).toBeCloseTo(MatchVote.resultsLength(), 1e-6)
			t.expect(w.Attributes.MatchNextVote).toBe(true)
			t.expect(r:GetState().Voting).toBe(true)
			t.expect(r:GetState().Matches).toBe(1)
			toVote(w)
			local alice, bob = w.Players.Find(1) :: Player, w.Players.Find(2) :: Player
			local vote = w.Vote :: MatchVote.MatchVote
			t.expect(vote:GetPhase()).toBe("Voting")
			local state = w.States[1][#w.States[1]]
			t.expect(state.ModeId).toBe("CaptureTheFlag")
			t.expect(state.Vote.Options[1].Replay).toBe(true) -- CTF was just played
			vote:HandleRequest(alice, { OptionId = TDM })
			vote:HandleRequest(bob, { OptionId = TDM })
			toNext(w)
			-- nobody went back: the next match started here with the winner
			t.expect(#w.Adapter.Teleports).toBe(0)
			t.expect(#w.Fake.Started).toBe(2)
			local nextSettings = w.Fake.Started[2]
			t.expect(nextSettings.ModeId).toBe("TeamDeathmatch")
			t.expect(nextSettings.MapId).toBe("TidewaterPlaza")
			t.expect(nextSettings.BotFill).toBe(true) -- bots refill the rest of the 4v4
			t.expect(nextSettings.TeamSize).toBe(4)
			t.expect(nextSettings.TeamAssignments).toEqual({ [1] = 1, [2] = 2 })
			t.expect(w.Durations[2]).toEqual({ Results = MatchVote.resultsLength() })
			local nextRecord = r:GetRecord() :: MatchPlaceReceiver.MatchRecord
			t.expect(nextRecord.QueueId).toBe("QuickTeamDeathmatch")
			t.expect(nextRecord.MatchId).toBe("FAKE-MATCH-2")
			t.expect(w.Attributes.MatchQueueId).toBe("QuickTeamDeathmatch")
			t.expect(w.Attributes.MatchSize).toBe(8)
			t.expect(w.Attributes.MatchBots).toBe(6)
			t.expect(w.PlayerAttributes[2].MatchTeamId).toBe(2)
			t.expect(r:GetState().Matches).toBe(2)
			t.expect(r:GetState().Phase).toBe("Started")
			-- its Intro clears the vote
			r:HandlePhaseChanged("Intro", "Loading")
			local cleared = w.States[1][#w.States[1]]
			t.expect(cleared.Phase).toBe("Round")
			t.expect(cleared.Vote).toBeNil()
			-- and the next Results vote again (FFA, a team mode -> free-for-all: no teams)
			toVote(w)
			vote:HandleRequest(alice, { OptionId = FFA })
			toNext(w)
			t.expect(#w.Fake.Started).toBe(3)
			t.expect(w.Fake.Started[3].ModeId).toBe("FreeForAll")
			t.expect(w.Fake.Started[3].TeamAssignments).toBeNil()
			t.expect(w.Fake.Started[3].TeamSize).toBeNil()
			t.expect((r:GetRecord() :: MatchPlaceReceiver.MatchRecord).QueueId).toBe("QuickFreeForAll")
			t.expect(#w.Adapter.Teleports).toBe(0)
		end)

		t.it("Duels play one match and everyone goes back after the show, as before", function()
			local w = receiverWorld("Duels2v2", { ModeId = "Duel", MapId = "Starter2v2", BotFill = true, Ranked = false, TeamSize = 2, TeamAssignments = { [1] = 1, [2] = 2 } })
			local r = w.Receiver
			t.expect((r:Run())).toBe(true)
			t.expect(r:GetVote()).toBeNil()
			t.expect(w.Vote).toBeNil()
			t.expect(w.Attributes.MatchNextVote).toBeNil()
			t.expect(#w.Durations).toBe(0)
			r:HandlePhaseChanged("Results", "Ended")
			r:HandlePhaseChanged("Resetting", "Results")
			t.expect(lastTeleport(w).UserIds).toEqual({ 1, 2 })
			t.expect(lastTeleport(w).Data.Reason).toBe("MatchEnded")
		end)

		t.it("no vote possible (no RequestMapVote delegate): the arcade server goes back as before", function()
			local w = receiverWorld("QuickTeamDeathmatch", arcadeSettings("TeamDeathmatch"), {
				NewVote = function(_live: any): any
					return nil
				end,
			})
			local r = w.Receiver
			t.expect((r:Run())).toBe(true)
			t.expect(w.Attributes.MatchNextVote).toBeNil()
			t.expect(#w.Durations).toBe(0)
			r:HandlePhaseChanged("Resetting", "Results")
			t.expect(lastTeleport(w).Data.Reason).toBe("MatchEnded")
		end)

		t.it("nobody left after the vote: nothing starts, nobody is teleported (the server closes)", function()
			local w = receiverWorld("QuickCaptureTheFlag", arcadeSettings("CaptureTheFlag"))
			local r = w.Receiver
			r:Run()
			toVote(w)
			for _, userId in { 1, 2 } do
				local player = w.Players.Find(userId) :: Player
				w.Players.Remove(userId)
				r:HandlePlayerRemoving(player)
			end
			toNext(w)
			t.expect(#w.Fake.Started).toBe(1)
			t.expect(#w.Adapter.Teleports).toBe(0)
			t.expect((w.Vote :: MatchVote.MatchVote):IsStopped()).toBe(true)
			t.expect(w.Attributes.MatchNextVote).toBeNil()
		end)

		t.it("the winner cannot start: the match just played starts instead; both fail: everyone back", function()
			local w = receiverWorld("QuickCaptureTheFlag", arcadeSettings("CaptureTheFlag"))
			local r = w.Receiver
			r:Run()
			local start = w.Fake.StartMatch
			w.Fake.StartMatch = function(self: any, settings: any): string
				if settings.ModeId == "TeamDeathmatch" then
					error("no TDM here", 0)
				end
				return start(self, settings)
			end
			toVote(w)
			local vote = w.Vote :: MatchVote.MatchVote
			vote:HandleRequest(w.Players.Find(1) :: Player, { OptionId = TDM })
			toNext(w)
			t.expect(#w.Fake.Started).toBe(2)
			t.expect(w.Fake.Started[2].ModeId).toBe("CaptureTheFlag")
			t.expect(#w.Adapter.Teleports).toBe(0)
			w.Fake.FailWith = "broken"
			toVote(w)
			vote:HandleRequest(w.Players.Find(1) :: Player, { OptionId = FFA })
			toNext(w)
			t.expect(lastTeleport(w).UserIds).toEqual({ 1, 2 })
			t.expect(lastTeleport(w).Data.Reason).toBe("StartFailed")
			t.expect(w.Notes[1][#w.Notes[1]].Data.Phase).toBe("Leave") -- RETURNING TO LOBBY first
			t.expect(vote:IsStopped()).toBe(true)
		end)

		t.it("leave now from the show / vote: RETURNING TO LOBBY, then the trip back; refused while a match is live", function()
			local w = receiverWorld("QuickCaptureTheFlag", arcadeSettings("CaptureTheFlag"))
			local r = w.Receiver
			r:Run()
			w.Fake.Phase = "Playing"
			local bob = w.Players.Find(2) :: Player
			local ok, reason = r:Leave(bob)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("MatchLive")
			toVote(w)
			local vote = w.Vote :: MatchVote.MatchVote
			vote:HandleRequest(bob, { OptionId = TDM })
			t.expect(vote:HandleRequest(bob, { OptionId = MatchVote.LEAVE })).toBe(true)
			local notice = w.Notes[2][#w.Notes[2]]
			t.expect(notice.Kind).toBe("MatchTrip")
			t.expect(notice.Data.Phase).toBe("Leave")
			t.expect(notice.Data.Hint).toEqual({ Kind = "Return", FromMatchId = "M-ARCADE", Reason = "Quit" })
			t.expect(lastTeleport(w).UserIds).toEqual({ 2 })
			t.expect(lastTeleport(w).Data.Reason).toBe("Quit")
			-- the others play the next match; the leaver is not in it (his TDM ballot left with him: no votes, a random card)
			toNext(w)
			t.expect(#w.Fake.Started).toBe(2)
			t.expect((r:GetRecord() :: MatchPlaceReceiver.MatchRecord).UserIds).toEqual({ 1 })
			t.expect(table.find(MODES, w.Fake.Started[2].ModeId)).never.toBeNil()
			t.expect(#w.Adapter.Teleports).toBe(1)
		end)

		t.it("the server's open-match entry follows the winning mode (D22)", function()
			local w = receiverWorld("QuickCaptureTheFlag", arcadeSettings("CaptureTheFlag"))
			local registry = OpenMatches.new({ Store = w.Store, Now = w.Clock.Now, Ttl = 30, AdmitTtl = 45, Log = SocialFakes.silentLog() })
			-- the lobby server that launched it listed it under CTF (with the access code only the registry knows)
			registry:Publish({
				MatchId = "M-ARCADE",
				QueueId = "QuickCaptureTheFlag",
				PrivateServerId = "mock-server-1",
				PlaceId = MATCH_PLACE,
				AccessCode = "mock-access-1",
				ModeId = "CaptureTheFlag",
				MapId = "TidewaterPlaza",
				TeamSize = 4,
				MaxHumans = 4,
				Humans = { 1, 2 },
				Admitted = {},
				Open = true,
				UpdatedAt = w.Clock.Now(),
			})
			local r = w.Receiver
			r:Run()
			t.expect(r:GetState().ListedAs).toBe("QuickCaptureTheFlag")
			registry:Close("QuickCaptureTheFlag", "mock-server-1") -- the keeper closes it at Ended: nobody joins the vote
			toVote(w)
			local vote = w.Vote :: MatchVote.MatchVote
			vote:HandleRequest(w.Players.Find(1) :: Player, { OptionId = TDM })
			toNext(w)
			t.expect(#registry:List("QuickCaptureTheFlag")).toBe(0) -- CTF searchers no longer find it
			local listed = registry:List("QuickTeamDeathmatch")
			t.expect(#listed).toBe(1) -- TDM searchers do
			local entry = listed[1]
			t.expect(entry.ModeId).toBe("TeamDeathmatch")
			t.expect(entry.MatchId).toBe("FAKE-MATCH-2")
			t.expect(entry.AccessCode).toBe("mock-access-1")
			t.expect(entry.PlaceId).toBe(MATCH_PLACE)
			t.expect(entry.Humans).toEqual({ 1, 2 })
			t.expect(entry.Open).toBe(true)
			t.expect(entry.Admitted).toEqual({})
			t.expect(r:GetState().ListedAs).toBe("QuickTeamDeathmatch")
			-- a TDM late joiner claims a seat, and the receiver (now on the TDM record) lets them in through Admit
			t.expect(registry:Claim("QuickTeamDeathmatch", "mock-server-1", { 9 })).never.toBeNil()
			t.expect(registry:IsAdmitted("QuickTeamDeathmatch", "mock-server-1", 9)).toBe(true)
			t.expect((r:GetRecord() :: MatchPlaceReceiver.MatchRecord).QueueId).toBe("QuickTeamDeathmatch")
		end)

		t.it("the next match's teams: kept where they exist, newcomers to the smaller team, never more than one apart", function()
			t.expect(MatchPlaceReceiver.nextTeams({ 1, 2, 3 }, { [1] = 1, [2] = 2 }, 2)).toEqual({ [1] = 1, [2] = 2, [3] = 1 })
			t.expect(MatchPlaceReceiver.nextTeams({ 1, 2, 3, 4 }, { [1] = 1, [2] = 1, [3] = 1, [4] = 1 }, 2)).toEqual({ [1] = 1, [2] = 1, [3] = 2, [4] = 2 })
			t.expect(MatchPlaceReceiver.nextTeams({ 4, 3 }, nil, 2)).toEqual({ [3] = 1, [4] = 2 })
			t.expect(MatchPlaceReceiver.nextTeams({ 1, 2 }, { [1] = 1 }, 0)).toEqual({})
		end)
	end)
end
