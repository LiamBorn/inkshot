--!strict
--[[
	Social/PartyMatch (PartyUI r2, 2026-11-08; reference/party_ui/build/r2/CONTRACT.md "Match side", D9 / D10): a party on
	a match server. The record names a queue match's parties (parseRecord: at most 16, every member on the roster, a bad
	party dropped, not the match); the open-match registry stores the party that claimed seats (Claim, IsAdmitted, Keep
	prunes, placeLate names it); a party dropping in lands on one team (MatchPlaceReceiver.lateTeam: a member already
	placed, else the fewest humans, ties the lower score; MatchMachine.AssignLateTeam: a fresh frozen copy of the match's
	TeamAssignments, a player already in moves, a bot gives up room); the next match keeps parties together (nextTeams
	groups: solos move first, a party never splits); the trip back (the receiver's Leave / ReturnAll): the leader's LOBBY
	takes every member here along, ReturnAll sends each party in its own call with ReturnData.Party after a PartyTrips
	record, a member leaving alone drops out and leadership passes on; KeepParties off = as before.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Services = ServerScriptService.Server.Services
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local Launcher = require(Services.MatchmakingService.Launcher)
local MatchPlaceReceiver = require(Services.MatchmakingService.MatchPlaceReceiver)
local MatchPort = require(Services.MatchmakingService.MatchPort)
local OpenMatches = require(Services.MatchmakingService.OpenMatches)
local TeleportAdapter = require(Services.MatchmakingService.TeleportAdapter)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Fakes.SocialFakes)
local MatchFakes = require(script.Parent.Parent.Match.Support.MatchFakes)

local combatant = MatchFakes.combatant

local QUEUE = "QuickTeamDeathmatch"
local MATCH_PLACE = 777
local LOBBY_PLACE = 555

-- A stored match record (Launcher's shape; `extra` overrides fields).
local function record(extra: { [string]: any }?): any
	local value: { [string]: any } = {
		MatchId = "M1",
		Settings = {
			ModeId = "TeamDeathmatch",
			MapId = "TidewaterPlaza",
			TeamAssignments = { ["1"] = 1, ["2"] = 2, ["3"] = 1, ["4"] = 2 },
		},
		UserIds = { 1, 2, 3, 4 },
		CreatedAt = 100,
		QueueId = QUEUE,
		Seats = 8,
	}
	for key, item in extra or {} do
		value[key] = item
	end
	return value
end

-- An open-match entry (OpenMatches.spec's shape).
local function entry(id: string, humans: { number }, extra: { [string]: any }?): any
	local value: { [string]: any } = {
		MatchId = "M-" .. id,
		QueueId = QUEUE,
		PrivateServerId = "ps-" .. id,
		PlaceId = MATCH_PLACE,
		AccessCode = "code-" .. id,
		ModeId = "TeamDeathmatch",
		MapId = "TidewaterPlaza",
		TeamSize = 4,
		MaxHumans = 4,
		Humans = humans,
		Admitted = {},
		Open = true,
		UpdatedAt = 0,
	}
	for key, item in extra or {} do
		value[key] = item
	end
	return value
end

local function registry(store: any, clock: any): OpenMatches.OpenMatchesRegistry
	return OpenMatches.new({ Store = store, Now = clock.Now, Ttl = 30, AdmitTtl = 45, Log = SocialFakes.silentLog() })
end

-- The receiver of a queue match with `parties` on a recording world: Delay collects, SendToLobby / PartyTrips record.
local function world(parties: { any }?, extra: { [string]: any }?): any
	local clock = SocialFakes.clock(1000)
	local w: any = {
		Clock = clock,
		Store = MockMemoryStore.new(clock.Now),
		Adapter = TeleportAdapter.mock(),
		Players = SocialFakes.players(),
		Fake = SocialFakes.matchService(),
		Notes = {},
		Delayed = {},
		Sent = {},
		Trips = {},
		Order = {},
		TripWrites = true,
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
		MatchId = "M-PARTY",
		Settings = {
			ModeId = "TeamDeathmatch",
			MapId = "TidewaterPlaza",
			BotFill = true,
			Ranked = false,
			TeamSize = 4,
			TeamAssignments = { [1] = 1, [2] = 1, [3] = 2, [4] = 2, [5] = 1 },
		},
		UserIds = { 1, 2, 3, 4, 5 },
		Players = {},
		QueueId = "Duels4v4",
		Seats = 8,
		Parties = parties,
	} :: any)
	assert(ok, "launch failed")
	local options: { [string]: any } = {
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
		Notify = function(player: any, payload: any)
			local list = w.Notes[player.UserId] or {}
			table.insert(list, payload)
			w.Notes[player.UserId] = list
		end,
		IsActive = function(): boolean
			return false
		end,
		SendToLobby = function(players: { Player }, data: any)
			local ids: { number } = {}
			for _, player in players do
				table.insert(ids, player.UserId)
			end
			table.sort(ids)
			table.insert(w.Sent, { UserIds = ids, Data = data })
			table.insert(w.Order, "send")
		end,
		PartyTrips = {
			write = function(store: any, trip: any, ttl: number): boolean
				table.insert(w.Trips, { Store = store, Trip = trip, Ttl = ttl })
				table.insert(w.Order, "trip")
				local during = w.DuringWrite -- runs in the window a real SetAsync yields in
				if during ~= nil then
					w.DuringWrite = nil
					during()
				end
				return w.TripWrites
			end,
		},
		KeepParties = true,
		TripTtl = 600,
		PartyTeams = true,
		LeaveLead = 1.6,
		Log = SocialFakes.silentLog(),
	}
	local absent = extra and extra.Absent
	for key, item in extra or {} do
		if key ~= "Absent" and key ~= "RealTrips" then
			options[key] = item
		end
	end
	if extra ~= nil and extra.RealTrips then
		options.PartyTrips = nil -- the receiver's default: the real SocialKit.PartyTrips on this store
	end
	for userId = 1, 5 do
		if absent == nil or table.find(absent, userId) == nil then
			w.Players.Add(userId)
		end
	end
	w.Receiver = MatchPlaceReceiver.new(options :: any)
	return w
end

-- The match starts, runs, and is over (the show's LOBBY is allowed).
local function played(w: any): any
	local r = w.Receiver
	local ok, reason = r:Run()
	assert(ok, "Run failed: " .. tostring(reason))
	w.Fake.Phase = "Results"
	return r
end

local function runDue(w: any, seconds: number)
	w.Clock.Advance(seconds)
	local now = w.Clock.Now()
	local i = 1
	while i <= #w.Delayed do
		local item = w.Delayed[i]
		if item.At <= now + 1e-9 then
			table.remove(w.Delayed, i)
			item.Fn()
		else
			i += 1
		end
	end
end

local function lastNote(w: any, userId: number): any
	local list = w.Notes[userId]
	return if list ~= nil then list[#list] else nil
end

-- The party `id` of the receiver's state, or nil.
local function partyState(r: any, id: string): any
	for _, party in r:GetState().Parties do
		if party.Id == id then
			return party
		end
	end
	return nil
end

return function(t: TestKit.Context)
	t.describe("the record's parties (parseRecord)", function()
		t.it("keeps the parties named by the record", function()
			local parsed = MatchPlaceReceiver.parseRecord(record({ Parties = { { Id = "P1", Leader = 1, Members = { 1, 2 } } } })) :: any
			t.expect(parsed.Parties).toEqual({ { Id = "P1", Leader = 1, Members = { 1, 2 } } })
		end)

		t.it("no Parties, or nothing valid in them: nil (the match itself stays valid)", function()
			local plain = MatchPlaceReceiver.parseRecord(record()) :: any
			t.expect(plain).never.toBeNil()
			t.expect(plain.Parties).toBeNil()
			local bad = MatchPlaceReceiver.parseRecord(record({ Parties = "nope" })) :: any
			t.expect(bad).never.toBeNil()
			t.expect(bad.Parties).toBeNil()
		end)

		t.it("a bad party is dropped: leader not a member, a member off the roster, a junk row", function()
			local parsed = MatchPlaceReceiver.parseRecord(record({
				Parties = {
					{ Id = "P1", Leader = 9, Members = { 1, 2 } },
					{ Id = "P2", Leader = 1, Members = { 1, 77 } },
					{ Id = "P3", Leader = 3, Members = { 3, 4 } },
					"junk",
				},
			})) :: any
			t.expect(parsed.Parties).toEqual({ { Id = "P3", Leader = 3, Members = { 3, 4 } } })
		end)

		t.it("more than 16 parties: none of them", function()
			local many = {}
			for i = 1, 17 do
				table.insert(many, { Id = "P" .. i, Leader = 1, Members = { 1, 2 } })
			end
			local parsed = MatchPlaceReceiver.parseRecord(record({ Parties = many })) :: any
			t.expect(parsed.Parties).toBeNil()
		end)
	end)

	t.describe("the next match's teams keep a party together (nextTeams groups)", function()
		t.it("a party keeps its team; solos are moved first when the teams are uneven", function()
			t.expect(MatchPlaceReceiver.nextTeams({ 1, 2, 3, 4 }, { [1] = 1, [2] = 1, [3] = 1, [4] = 2 }, 2, { { 1, 2 } })).toEqual({
				[1] = 1,
				[2] = 1,
				[3] = 2,
				[4] = 2,
			})
		end)

		t.it("a party split between teams goes to its lowest UserId's team", function()
			t.expect(MatchPlaceReceiver.nextTeams({ 1, 2 }, { [1] = 2, [2] = 1 }, 2, { { 1, 2 } })).toEqual({ [1] = 2, [2] = 2 })
		end)

		t.it("a party with no previous team joins whole, on the smallest team", function()
			t.expect(MatchPlaceReceiver.nextTeams({ 1, 2, 5, 6 }, { [5] = 1, [6] = 2 }, 2, { { 1, 2 } })).toEqual({
				[1] = 1,
				[2] = 1,
				[5] = 2,
				[6] = 2,
			})
		end)

		t.it("a party is never split, even if the teams stay uneven", function()
			t.expect(MatchPlaceReceiver.nextTeams({ 1, 2, 3, 4 }, { [1] = 1, [2] = 1, [3] = 1, [4] = 1 }, 2, { { 1, 2, 3, 4 } })).toEqual({
				[1] = 1,
				[2] = 1,
				[3] = 1,
				[4] = 1,
			})
		end)

		t.it("a whole party moves when that brings the teams closer", function()
			local previous = { [1] = 1, [2] = 1, [3] = 1, [4] = 1, [5] = 1, [6] = 1 }
			t.expect(MatchPlaceReceiver.nextTeams({ 1, 2, 3, 4, 5, 6 }, previous, 2, { { 1, 2 }, { 3, 4, 5, 6 } })).toEqual({
				[1] = 1,
				[2] = 1,
				[3] = 2,
				[4] = 2,
				[5] = 2,
				[6] = 2,
			})
		end)

		t.it("a member who left is not in the group; a group of one is a solo", function()
			t.expect(MatchPlaceReceiver.nextTeams({ 1, 2, 3 }, { [1] = 1, [2] = 1, [3] = 1 }, 2, { { 1, 99 } })).toEqual({
				[1] = 1,
				[2] = 1,
				[3] = 2,
			})
		end)

		t.it("without groups, as before; free-for-all: no teams", function()
			t.expect(MatchPlaceReceiver.nextTeams({ 1, 2, 3 }, { [1] = 1, [2] = 2 }, 2)).toEqual({ [1] = 1, [2] = 2, [3] = 1 })
			t.expect(MatchPlaceReceiver.nextTeams({ 1, 2 }, nil, 0, { { 1, 2 } })).toEqual({})
		end)

		t.it("nextSettings hands the groups on", function()
			local previous = MatchPlaceReceiver.parseRecord(record()) :: any
			local settings = MatchPlaceReceiver.nextSettings(
				previous,
				{ MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch" },
				QueueConfig.Playlists.QuickTeamDeathmatch,
				{ 1, 2, 3, 4 },
				{ { 1, 2 } }
			) :: any
			t.expect(settings.TeamAssignments[1]).toBe(1)
			t.expect(settings.TeamAssignments[2]).toBe(1)
		end)
	end)

	t.describe("the team a dropping-in party lands on (lateTeam)", function()
		local function row(teamId: number, humans: { number }, score: number?): any
			return { TeamId = teamId, Humans = humans, Score = score }
		end

		t.it("the fewest humans; ties: the lower score, then the lower team", function()
			local teams = { row(1, { 1, 2 }, 5), row(2, { 3 }, 9) }
			t.expect(MatchPlaceReceiver.lateTeam({ 10, 11 }, teams, nil)).toBe(2)
			t.expect(MatchPlaceReceiver.lateTeam({ 10 }, { row(1, { 1 }, 9), row(2, { 2 }, 3) }, nil)).toBe(2)
			t.expect(MatchPlaceReceiver.lateTeam({ 10 }, { row(1, { 1 }, 3), row(2, { 2 }, 3) }, nil)).toBe(1)
			t.expect(MatchPlaceReceiver.lateTeam({ 10 }, { row(1, { 1 }), row(2, {}) }, nil)).toBe(2)
		end)

		t.it("a member already placed on purpose decides (TeamAssignments)", function()
			local teams = { row(1, {}, 0), row(2, { 3, 4 }, 0) }
			t.expect(MatchPlaceReceiver.lateTeam({ 10, 11 }, teams, { [11] = 2 })).toBe(2)
			-- a team that does not exist in this match is ignored
			t.expect(MatchPlaceReceiver.lateTeam({ 10, 11 }, teams, { [10] = 5 })).toBe(1)
		end)

		t.it("the party's own members do not count (a member the balancer just admitted)", function()
			local teams = { row(1, { 1 }, 0), row(2, { 10 }, 0) }
			t.expect(MatchPlaceReceiver.lateTeam({ 10, 11 }, teams, nil)).toBe(2)
		end)

		t.it("no teams: nil", function()
			t.expect(MatchPlaceReceiver.lateTeam({ 10 }, {}, nil)).toBeNil()
		end)

		t.it("lateRows: a no-show party stops counting once the registry drops it", function()
			local assignments = { [1] = 1, [10] = 2, [11] = 2 }
			local function here(userId: number): boolean
				return userId == 1
			end
			local claimed = { p9 = { Leader = 10, Members = { 10, 11 } } }
			local rows = MatchPlaceReceiver.lateRows(2, { [1] = { 1 } }, { [1] = 3 }, assignments, claimed, here)
			table.sort(rows[2].Humans)
			t.expect(rows[1].Humans).toEqual({ 1 })
			t.expect(rows[1].Score).toBe(3)
			t.expect(rows[2].Humans).toEqual({ 10, 11 })
			t.expect(rows[2].Score).toBe(0)
			t.expect(MatchPlaceReceiver.lateTeam({ 20, 21 }, rows, assignments)).toBe(1) -- 10 and 11 are still on their way
			-- Keep dropped the party (nobody came within the seat hold): its assignments alone no longer count
			rows = MatchPlaceReceiver.lateRows(2, { [1] = { 1 } }, { [1] = 3 }, assignments, nil, here)
			t.expect(rows[2].Humans).toEqual({})
			t.expect(MatchPlaceReceiver.lateTeam({ 20, 21 }, rows, assignments)).toBe(2)
		end)

		t.it("lateRows: someone on the roster counts once; here and loading counts; no assignments: the roster only", function()
			local assignments = { [1] = 1, [2] = 2 }
			local rows = MatchPlaceReceiver.lateRows(2, { [1] = { 1 } }, {}, assignments, nil, function(userId: number): boolean
				return userId == 2
			end)
			t.expect(rows[1].Humans).toEqual({ 1 })
			t.expect(rows[2].Humans).toEqual({ 2 })
			rows = MatchPlaceReceiver.lateRows(2, { [2] = { 7 } }, {}, nil, nil, function(): boolean
				return false
			end)
			t.expect(rows[1].Humans).toEqual({})
			t.expect(rows[2].Humans).toEqual({ 7 })
		end)
	end)

	t.describe("the registry stores the party that claimed seats", function()
		local function setup(humans: { number }): (any, any, any)
			local clock = SocialFakes.clock(1000)
			local store = MockMemoryStore.new(clock.Now)
			local reg = registry(store, clock)
			reg:Publish(entry("1", humans))
			return reg, clock, store
		end

		local P = { Id = "p9", Leader = 10, Members = { 10, 11 } }

		t.it("Claim stores it; IsAdmitted hands it over for every member; a solo seat has none", function()
			local reg = setup({ 1 })
			local claimed = reg:Claim(QUEUE, "ps-1", { 10, 11 }, P) :: any
			t.expect(claimed.Parties).toEqual({ p9 = { Leader = 10, Members = { 10, 11 } } })
			t.expect(reg:Claim(QUEUE, "ps-1", { 12 })).never.toBeNil()
			local admitted, party = reg:IsAdmitted(QUEUE, "ps-1", 11)
			t.expect(admitted).toBe(true)
			t.expect(party).toEqual(P)
			local _, solo = reg:IsAdmitted(QUEUE, "ps-1", 12)
			t.expect(solo).toBeNil()
			t.expect((reg:IsAdmitted(QUEUE, "ps-1", 99))).toBe(false)
		end)

		t.it("Keep drops a party only when nobody of it is on the way or here", function()
			local reg, clock = setup({ 1 })
			reg:Claim(QUEUE, "ps-1", { 10, 11 }, P)
			local kept = reg:Keep(QUEUE, "ps-1", { Humans = { 1, 10 }, Open = true }) :: any
			t.expect(kept.Parties).toEqual({ p9 = { Leader = 10, Members = { 10, 11 } } })
			clock.Advance(25)
			reg:Keep(QUEUE, "ps-1", { Humans = { 1, 10 }, Open = true })
			clock.Advance(25) -- 50 s after the claim: 11's seat hold ran out; 10 is here
			kept = reg:Keep(QUEUE, "ps-1", { Humans = { 1, 10 }, Open = true }) :: any
			t.expect(kept.Parties).never.toBeNil()
			kept = reg:Keep(QUEUE, "ps-1", { Humans = { 1 }, Open = true }) :: any
			t.expect(kept.Parties).toBeNil()
		end)

		t.it("a party still on its way keeps its seats' party", function()
			local reg, clock = setup({ 1 })
			reg:Claim(QUEUE, "ps-1", { 10, 11 }, P)
			clock.Advance(10)
			local kept = reg:Keep(QUEUE, "ps-1", { Humans = { 1 }, Open = true }) :: any
			t.expect(kept.Parties).toEqual({ p9 = { Leader = 10, Members = { 10, 11 } } })
			clock.Advance(20)
			reg:Keep(QUEUE, "ps-1", { Humans = { 1 }, Open = true })
			clock.Advance(20) -- 50 s: past the 45 s seat hold, nobody arrived
			kept = reg:Keep(QUEUE, "ps-1", { Humans = { 1 }, Open = true }) :: any
			t.expect(kept.Parties).toBeNil()
		end)

		t.it("parse drops a malformed party, not the entry", function()
			local parsed = OpenMatches.parse(entry("1", { 1 }, {
				Parties = {
					bad = { Leader = "x", Members = { 1 } },
					members = { Leader = 1, Members = "nope" },
					notMember = { Leader = 5, Members = { 1, 2 } },
					good = { Leader = 1, Members = { 1, 2 } },
				},
			})) :: any
			t.expect(parsed.Parties).toEqual({ good = { Leader = 1, Members = { 1, 2 } } })
			t.expect((OpenMatches.parse(entry("2", { 1 }, { Parties = 5 })) :: any).Parties).toBeNil()
		end)

		t.it("placeLate names a party entry's party (a solo search: none)", function()
			local reg, clock = setup({ 1 })
			local tickets: { any } = {}
			local pool = {
				Claim = function(): boolean
					return true
				end,
				Release = function() end,
				Remove = function() end,
				PostTicket = function(_self: any, userId: number, ticket: any, _job: any)
					table.insert(tickets, { UserId = userId, Ticket = ticket })
				end,
			}
			local remaining, placements = OpenMatches.placeLate({
				Registry = reg,
				Pool = pool,
				QueueId = QUEUE,
				Entries = {
					{ EntryId = "P:p9:1", QueueId = QUEUE, PartyId = "p9", LeaderUserId = 20, UserIds = { 20, 21 }, EnqueuedAt = 0, SourceJobId = "job" },
					{ EntryId = "S:30:1", QueueId = QUEUE, LeaderUserId = 30, UserIds = { 30 }, EnqueuedAt = 0, SourceJobId = "job" },
				},
				Now = clock.Now(),
				AdmitTtl = 45,
				NewToken = function(): string
					return "T"
				end,
			})
			t.expect(#remaining).toBe(0)
			t.expect(#placements).toBe(2)
			t.expect(#tickets).toBe(3)
			t.expect(tickets[1].Ticket.Late).toBe(true)
			t.expect(tickets[1].Ticket.TeamId).toBe(0)
			local _, party = reg:IsAdmitted(QUEUE, "ps-1", 21)
			t.expect(party).toEqual({ Id = "p9", Leader = 20, Members = { 20, 21 } })
			local _, solo = reg:IsAdmitted(QUEUE, "ps-1", 30)
			t.expect(solo).toBeNil()
		end)
	end)

	t.describe("the trip back of a party (the receiver)", function()
		local P1 = { Id = "P1", Leader = 1, Members = { 1, 2, 3 } }

		t.it("the record carries the parties: the receiver knows them after Run", function()
			local w = world({ P1 })
			local r = played(w)
			t.expect(partyState(r, "P1")).toEqual(P1)
		end)

		t.it("the leader's LOBBY takes every member here along: notices, one trip after the lead, the record first", function()
			local w = world({ P1 })
			local r = played(w)
			local ok, reason = r:Leave(w.Players.Find(1))
			t.expect(ok).toBe(true)
			t.expect(reason).toBeNil()
			for _, userId in { 1, 2, 3 } do
				t.expect(lastNote(w, userId).Data.Phase).toBe("Leave")
				t.expect(lastNote(w, userId).Data.Hint.Reason).toBe("Quit")
			end
			t.expect(lastNote(w, 4)).toBeNil()
			t.expect(#w.Sent).toBe(0)
			t.expect(#w.Trips).toBe(0)
			runDue(w, 1.6)
			t.expect(#w.Sent).toBe(1)
			t.expect(w.Sent[1].UserIds).toEqual({ 1, 2, 3 })
			t.expect(w.Sent[1].Data.Party).toEqual({ Id = "P1" })
			t.expect(w.Sent[1].Data.Reason).toBe("Quit")
			t.expect(w.Order).toEqual({ "trip", "send" })
			local saved = w.Trips[1]
			t.expect(saved.Store).toBe(w.Store)
			t.expect(saved.Ttl).toBe(600)
			t.expect(saved.Trip.Id).toBe("P1")
			t.expect(saved.Trip.Leader).toBe(1)
			t.expect(saved.Trip.Members).toEqual({ 1, 2, 3 })
			t.expect(saved.Trip.MatchId).toBe("M-PARTY")
			t.expect(saved.Trip.At).toBe(w.Clock.Now())
			t.expect(partyState(r, "P1")).toBeNil() -- it re-forms in the lobby
		end)

		t.it("a member's LOBBY goes alone and drops out; the leader then takes the others", function()
			local w = world({ P1 })
			local r = played(w)
			r:Leave(w.Players.Find(2))
			t.expect(lastNote(w, 2).Data.Phase).toBe("Leave")
			t.expect(lastNote(w, 1)).toBeNil()
			runDue(w, 1.6)
			t.expect(#w.Sent).toBe(1)
			t.expect(w.Sent[1].UserIds).toEqual({ 2 })
			t.expect(w.Sent[1].Data.Party).toBeNil()
			t.expect(#w.Trips).toBe(0)
			t.expect(partyState(r, "P1").Members).toEqual({ 1, 3 })
			r:Leave(w.Players.Find(1))
			runDue(w, 1.6)
			t.expect(#w.Sent).toBe(2)
			t.expect(w.Sent[2].UserIds).toEqual({ 1, 3 })
			t.expect(w.Sent[2].Data.Party).toEqual({ Id = "P1" })
			t.expect(w.Trips[1].Trip.Members).toEqual({ 1, 3 })
		end)

		t.it("a leader who never arrived: the first member here leads", function()
			local w = world({ { Id = "P1", Leader = 3, Members = { 3, 1, 2 } } }, { Absent = { 3 } })
			local r = played(w)
			r:Leave(w.Players.Find(1))
			runDue(w, 1.6)
			t.expect(w.Sent[1].UserIds).toEqual({ 1, 2 })
			t.expect(w.Sent[1].Data.Party).toEqual({ Id = "P1" })
			t.expect(w.Trips[1].Trip.Leader).toBe(1)
		end)

		t.it("a leader's QUIT MATCH: goes alone, the next member leads", function()
			local w = world({ P1 })
			local r = played(w)
			r:HandleParticipantLeft({ UserId = 1, Reason = "Quit" })
			t.expect(w.Sent[1].UserIds).toEqual({ 1 })
			t.expect(w.Sent[1].Data.Party).toBeNil()
			local party = partyState(r, "P1")
			t.expect(party.Leader).toBe(2)
			t.expect(party.Members).toEqual({ 2, 3 })
			r:ReturnAll("MatchEnded")
			t.expect(w.Sent[2].UserIds).toEqual({ 2, 3 })
			t.expect(w.Sent[2].Data.Party).toEqual({ Id = "P1" })
			t.expect(w.Trips[1].Trip.Leader).toBe(2)
			t.expect(w.Sent[3].UserIds).toEqual({ 1, 4, 5 })
		end)

		t.it("a disconnect drops out; a disconnected leader hands over", function()
			local w = world({ P1 })
			local r = played(w)
			local gone = w.Players.Find(2)
			w.Players.Remove(2)
			r:HandlePlayerRemoving(gone)
			t.expect(partyState(r, "P1").Members).toEqual({ 1, 3 })
			local leader = w.Players.Find(1)
			w.Players.Remove(1)
			r:HandlePlayerRemoving(leader)
			t.expect(partyState(r, "P1").Leader).toBe(3)
			t.expect(partyState(r, "P1").Members).toEqual({ 3 })
			-- one member left: a solo trip back, no party
			r:ReturnAll("MatchEnded")
			t.expect(#w.Trips).toBe(0)
			t.expect(w.Sent[1].Data.Party).toBeNil()
		end)

		t.it("ReturnAll: each party in its own call with its record, everyone else in one call", function()
			local w = world({ { Id = "P1", Leader = 1, Members = { 1, 2 } }, { Id = "P2", Leader = 3, Members = { 3, 4 } } })
			local r = played(w)
			r:ReturnAll("MatchEnded")
			t.expect(#w.Sent).toBe(3)
			local byParty: { [string]: any } = {}
			for _, sent in w.Sent do
				if sent.Data.Party ~= nil then
					byParty[sent.Data.Party.Id] = sent
				end
			end
			t.expect(byParty.P1.UserIds).toEqual({ 1, 2 })
			t.expect(byParty.P2.UserIds).toEqual({ 3, 4 })
			t.expect(w.Sent[3].UserIds).toEqual({ 5 })
			t.expect(w.Sent[3].Data.Party).toBeNil()
			t.expect(#w.Trips).toBe(2)
			t.expect(w.Sent[1].Data.Reason).toBe("MatchEnded")
		end)

		t.it("a trip that means your match is not here stays one call (no party, no record)", function()
			local w = world({ P1 })
			local r = played(w)
			r:ReturnAll("StartFailed")
			t.expect(#w.Sent).toBe(1)
			t.expect(w.Sent[1].UserIds).toEqual({ 1, 2, 3, 4, 5 })
			t.expect(w.Sent[1].Data.Party).toBeNil()
			t.expect(#w.Trips).toBe(0)
		end)

		t.it("a trip record that cannot be written: the party still goes, without ReturnData.Party", function()
			local w = world({ P1 })
			local r = played(w)
			w.TripWrites = false
			r:ReturnAll("MatchEnded")
			t.expect(w.Sent[1].Data.Party).toBeNil()
			t.expect(w.Sent[1].UserIds).toEqual({ 1, 2, 3 })
		end)

		t.it("by default the real SocialKit.PartyTrips writes the record the lobby reads back", function()
			local PartyTrips = require(Services.PartyService.SocialKit.PartyTrips) :: any
			local w = world({ { Id = "P1", Leader = 1, Members = { 1, 2 } } }, { RealTrips = true })
			local r = played(w)
			r:ReturnAll("MatchEnded")
			t.expect(w.Sent[1].Data.Party).toEqual({ Id = "P1" })
			local trip = PartyTrips.read(w.Store, "P1")
			t.expect(trip).never.toBeNil()
			t.expect(trip.Leader).toBe(1)
			t.expect(trip.Members).toEqual({ 1, 2 })
			t.expect(trip.MatchId).toBe("M-PARTY")
			t.expect(PartyTrips.partyIdOf(w.Sent[1].Data)).toBe("P1")
		end)

		t.it("a ReturnAll during the record write sends nobody twice: the travellers are already marked, the party already gone", function()
			local w = world({ P1 })
			local r = played(w)
			local markedDuring: any = nil
			local partyDuring: any = "unset"
			w.DuringWrite = function()
				markedDuring = r:GetState().SentBack["2"]
				partyDuring = partyState(r, "P1")
				r:ReturnAll("MatchEnded")
			end
			r:Leave(w.Players.Find(1))
			runDue(w, 1.6)
			t.expect(markedDuring).toBe("Quit") -- so playing() (startNext's list) no longer counts them
			t.expect(partyDuring).toBeNil()
			t.expect(#w.Trips).toBe(1)
			local sends: { [number]: number } = {}
			for _, sent in w.Sent do
				for _, userId in sent.UserIds do
					sends[userId] = (sends[userId] or 0) + 1
				end
			end
			t.expect(sends).toEqual({ [1] = 1, [2] = 1, [3] = 1, [4] = 1, [5] = 1 })
		end)

		t.it("a leader's trip with one traveller left ends the party here (no ghost for the team counts)", function()
			local w = world({ { Id = "P1", Leader = 3, Members = { 3, 1, 2 } } }, { Absent = { 3 } })
			local r = played(w)
			r:Leave(w.Players.Find(1)) -- 3 never arrived: 1 leads and takes 2 along
			r:HandleParticipantLeft({ UserId = 2, Reason = "Quit" }) -- 2 goes first, during the lead
			runDue(w, 1.6)
			t.expect(partyState(r, "P1")).toBeNil()
			t.expect(#w.Trips).toBe(0)
			t.expect(w.Sent[2].UserIds).toEqual({ 1 })
			t.expect(w.Sent[2].Data.Party).toBeNil()
		end)

		t.it("a late party (AddParty) goes back together too; a known party is not re-added", function()
			local w = world({})
			local r = played(w)
			w.Players.Add(6)
			w.Players.Add(7)
			r:AddMember(6)
			r:AddMember(7)
			r:AddParty({ Id = "L1", Leader = 6, Members = { 6, 7 } })
			r:AddParty({ Id = "L1", Leader = 7, Members = { 6, 7 } }) -- ignored
			t.expect(partyState(r, "L1").Leader).toBe(6)
			r:ReturnAll("MatchEnded")
			t.expect(#w.Trips).toBe(1)
			t.expect(w.Trips[1].Trip.Id).toBe("L1")
			t.expect(w.Sent[1].UserIds).toEqual({ 6, 7 })
		end)

		t.it("AssignLateTeam writes the record's TeamAssignments", function()
			local w = world({})
			local r = played(w)
			r:AssignLateTeam({ 6, 7 }, 2)
			local settings = r:GetRecord().Settings :: any
			t.expect(settings.TeamAssignments[6]).toBe(2)
			t.expect(settings.TeamAssignments[7]).toBe(2)
			t.expect(settings.TeamAssignments[1]).toBe(1) -- the rest untouched
		end)

		t.it("KeepParties off: each player leaves alone, one call back, no records", function()
			local w = world({ P1 }, { KeepParties = false })
			local r = played(w)
			r:Leave(w.Players.Find(1))
			t.expect(lastNote(w, 2)).toBeNil()
			runDue(w, 1.6)
			t.expect(w.Sent[1].UserIds).toEqual({ 1 })
			r:ReturnAll("MatchEnded")
			t.expect(#w.Sent).toBe(2)
			t.expect(w.Sent[2].UserIds).toEqual({ 1, 2, 3, 4, 5 })
			t.expect(w.Sent[2].Data.Party).toBeNil()
			t.expect(#w.Trips).toBe(0)
		end)
	end)

	t.describe("a party dropping into a running match (MatchMachine.AssignLateTeam)", function()
		local function teamMode(): any
			return MatchFakes.validMode({ Id = "PartyTeams", MaxPlayers = 8 })
		end

		local function playing(h: MatchFakes.Harness): boolean
			return h:RunUntil(function(): boolean
				return h:Phase() == "Playing"
			end, 10)
		end

		local function countCalls(h: MatchFakes.Harness, name: string, argument: any?): number
			local count = 0
			for _, args in h.Fake:CallsNamed(name) do
				if argument == nil or args[1] == argument then
					count += 1
				end
			end
			return count
		end

		t.it("stores the team in a fresh frozen copy: a late joiner lands there, not on the smaller team", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1, "Bot"), combatant(2, "Bot"), combatant(3, "Bot") }, Modes = { teamMode() } })
			h.Machine:StartMatch({ ModeId = "PartyTeams", MapId = "TestMap", TeamAssignments = { [55] = 1 } })
			t.expect(playing(h)).toBe(true)
			local before = h.Machine:GetMatchSettings() :: any
			t.expect(table.isfrozen(before)).toBe(true) -- deep-frozen by ModeRegistry
			local roster = h.Machine:GetRoster()
			local bigger = if #(roster[1] or {}) >= #(roster[2] or {}) then 1 else 2
			local smaller = if bigger == 1 then 2 else 1
			local ok, reason = h.Machine:AssignLateTeam({ 1005, 1006 }, bigger)
			t.expect(ok).toBe(true)
			t.expect(reason).toBeNil()
			local after = h.Machine:GetMatchSettings() :: any
			t.expect(after == before).toBe(false)
			t.expect(table.isfrozen(after)).toBe(true)
			t.expect(table.isfrozen(after.TeamAssignments)).toBe(true)
			t.expect(after.TeamAssignments[1005]).toBe(bigger)
			t.expect(after.TeamAssignments[1006]).toBe(bigger)
			t.expect(after.TeamAssignments[55]).toBe(1) -- the earlier assignments stay
			t.expect(before.TeamAssignments[1005]).toBeNil() -- the old copy is untouched
			local joiner = combatant(5, "Player", 1005)
			h.Fake:AddCombatant(joiner, true)
			t.expect(h.Machine:IsInMatch(5)).toBe(true)
			t.expect(joiner.TeamId).toBe(bigger) -- the balancer would have picked `smaller`
			t.expect(smaller ~= bigger).toBe(true)
		end)

		t.it("a listed player already in the match moves there and spawns again; a bot makes room over TeamSize", function()
			local h = MatchFakes.harness({
				Combatants = { combatant(1, "Bot"), combatant(2, "Bot"), combatant(3, "Bot") },
				Modes = { teamMode() },
			})
			h.Machine:StartMatch({ ModeId = "PartyTeams", MapId = "TestMap", TeamSize = 2 })
			t.expect(playing(h)).toBe(true)
			local joiner = combatant(6, "Player", 1006)
			h.Fake:AddCombatant(joiner, true) -- joins on its own (the balancer's team)
			t.expect(h.Machine:IsInMatch(6)).toBe(true)
			local spawnsBefore = countCalls(h, "SpawnNow", 6)
			local target = if joiner.TeamId == 1 then 2 else 1
			local ok = h.Machine:AssignLateTeam({ 1006 }, target)
			t.expect(ok).toBe(true)
			t.expect(joiner.TeamId).toBe(target)
			t.expect(countCalls(h, "SpawnNow", 6)).toBe(spawnsBefore + 1)
			-- the team was full (2 bots, TeamSize 2): a bot moved off it, the human stays
			local roster = h.Machine:GetRoster()
			t.expect(#roster[1]).toBe(2)
			t.expect(#roster[2]).toBe(2)
		end)

		t.it("a player already on the team is left alone (no second spawn)", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1, "Bot"), combatant(2, "Bot") }, Modes = { teamMode() } })
			h.Machine:StartMatch({ ModeId = "PartyTeams", MapId = "TestMap" })
			t.expect(playing(h)).toBe(true)
			local joiner = combatant(7, "Player", 1007)
			h.Fake:AddCombatant(joiner, true)
			local spawnsBefore = countCalls(h, "SpawnNow", 7)
			t.expect((h.Machine:AssignLateTeam({ 1007 }, joiner.TeamId))).toBe(true)
			t.expect(countCalls(h, "SpawnNow", 7)).toBe(spawnsBefore)
		end)

		t.it("refuses without a match, a bad team or users, in free-for-all and after the end", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1, "Bot"), combatant(2, "Bot") }, Modes = { teamMode() } })
			t.expect(select(2, h.Machine:AssignLateTeam({ 1 }, 1))).toBe("NoMatch")
			h.Machine:StartMatch({ ModeId = "PartyTeams", MapId = "TestMap" })
			t.expect(playing(h)).toBe(true)
			t.expect(select(2, h.Machine:AssignLateTeam({ 1 }, 3))).toBe("BadTeam")
			t.expect(select(2, h.Machine:AssignLateTeam({}, 1))).toBe("BadUsers")
			t.expect(select(2, h.Machine:AssignLateTeam({ "x" } :: any, 1))).toBe("BadUsers")
			t.expect(h.Machine:EndMatch("Test")).toBe(true)
			t.expect(select(2, h.Machine:AssignLateTeam({ 1 }, 1))).toBe("NotJoinable")
			local crowd = MatchFakes.validMode({ Id = "Crowd", TeamType = "FreeForAll", TeamCount = 0, MaxPlayers = 8 })
			local ffa = MatchFakes.harness({ Combatants = { combatant(1, "Bot") }, Modes = { crowd } })
			ffa.Machine:StartMatch({ ModeId = "Crowd", MapId = "TestMap" })
			t.expect(select(2, ffa.Machine:AssignLateTeam({ 1 }, 1))).toBe("NotTeams")
		end)
	end)
end
