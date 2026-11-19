--!strict
-- Audit/Server (audit 2026-11-13, round 4, draft R4B) server_match#7: the two reserved-server flows behind
-- QueueConfig.Matchmaking.ReserveFlow.
--   "AccessCode" (the default, today's): TeleportAdapter reserves with ReserveServerAsync (the deprecated ReserveServer
--   only as its fallback) and teleports with TeleportOptions.ReservedServerAccessCode and the TeleportData as given; the
--   match record is keyed by the PrivateServerId and the match server never reads TeleportData for it.
--   "ReservedServerId": no reservation call; one GUID is the handle (where the access code stood), the record's key and
--   its ReservedServerId; every teleport there sets TeleportOptions.ReservedServerId to it and carries it in a copy of the
--   TeleportData. The match server finds its record under its PrivateServerId, else under an arrival's TeleportData key,
--   only for a record of that key naming that player and claimed once for its JobId; its arcade entry and its next match
--   follow that key. Late joiners (a reconnect record; an open-match seat sent through TeleportWatch) go with each flow's
--   field, and the Studio trip still starts its receiver on the record's key.
-- Edit mode: a fake TeleportService behind TeleportAdapter.real, the mock adapter, MockMemoryStore.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Services = ServerScriptService.Server.Services
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local Launcher = require(Services.MatchmakingService.Launcher)
local MatchPlaceReceiver = require(Services.MatchmakingService.MatchPlaceReceiver)
local MatchPort = require(Services.MatchmakingService.MatchPort)
local MatchReconnect = require(Services.MatchmakingService.MatchReconnect)
local MatchVote = require(Services.MatchmakingService.MatchVote)
local OpenMatches = require(Services.MatchmakingService.OpenMatches)
local StudioTrip = require(Services.MatchmakingService.StudioTrip)
local TeleportAdapter = require(Services.MatchmakingService.TeleportAdapter)
local TeleportWatch = require(Services.MatchmakingService.TeleportWatch)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Parent.Social.Fakes.SocialFakes)

local MATCH_PLACE = 777
local LOBBY_PLACE = 555
local CTF = "QuickCaptureTheFlag"
local TDM = "QuickTeamDeathmatch"
local MODES = { "CaptureTheFlag", "TeamDeathmatch", "FreeForAll" }
local TIDEWATER: MatchVote.Candidate = { MapId = "TidewaterPlaza", DisplayName = "Tidewater Plaza", Modes = table.clone(MODES) }

-- A TeleportService stand-in for TeleportAdapter.real: every call recorded, a TeleportAsync with what its TeleportOptions
-- held at the call (the access code, the ReservedServerId, the TeleportData). FailAsync / FailLegacy: that reservation
-- call throws this.
local function fakeService(): any
	local service: any = { Calls = {}, FailAsync = nil, FailLegacy = nil }
	function service.ReserveServerAsync(self: any, placeId: number): (string, string)
		table.insert(self.Calls, { Method = "ReserveServerAsync", PlaceId = placeId })
		if self.FailAsync ~= nil then
			error(self.FailAsync, 0)
		end
		return "code-async", "psid-async"
	end
	function service.ReserveServer(self: any, placeId: number): (string, string)
		table.insert(self.Calls, { Method = "ReserveServer", PlaceId = placeId })
		if self.FailLegacy ~= nil then
			error(self.FailLegacy, 0)
		end
		return "code-legacy", "psid-legacy"
	end
	function service.TeleportAsync(self: any, placeId: number, players: { any }, options: any)
		local function read(get: () -> any): any
			local ok, value = pcall(get)
			return if ok then value else "<unreadable>"
		end
		local userIds: { number } = {}
		for _, player in players do
			table.insert(userIds, player.UserId)
		end
		table.insert(self.Calls, {
			Method = "TeleportAsync",
			PlaceId = placeId,
			UserIds = userIds,
			AccessCode = read(function(): any
				return options.ReservedServerAccessCode
			end),
			ReservedServerId = read(function(): any
				return options.ReservedServerId
			end),
			Data = read(function(): any
				return options:GetTeleportData()
			end),
		})
	end
	return service
end

local function methods(service: any): { string }
	local list: { string } = {}
	for _, call in service.Calls do
		table.insert(list, call.Method)
	end
	return list
end

local function teleports(service: any): { any }
	local list: { any } = {}
	for _, call in service.Calls do
		if call.Method == "TeleportAsync" then
			table.insert(list, call)
		end
	end
	return list
end

-- A TeleportOptions string property nobody set.
local function unset(value: any): boolean
	return value == nil or value == ""
end

local function realAdapter(service: any, flow: TeleportAdapter.ReserveFlow?, guid: string?): TeleportAdapter.TeleportAdapter
	local overrides: TeleportAdapter.RealOptions = { Service = service, Flow = flow }
	if guid ~= nil then
		local fixed: string = guid
		overrides.NewGuid = function(): string
			return fixed
		end
	end
	return TeleportAdapter.real(SocialFakes.silentLog(), overrides)
end

local function settings(): any
	return { ModeId = "TurfWar", MapId = "SpecArena", BotFill = true, Ranked = false, TeamAssignments = { [1] = 1, [2] = 2 } }
end

local function queueRequest(matchId: string, userIds: { number }): { [string]: any }
	return { Kind = "Queue", MatchId = matchId, Settings = settings(), UserIds = userIds, Players = {} }
end

local function launchWith(store: any, adapter: any, clock: SocialFakes.Clock, request: { [string]: any }): Launcher.LaunchResult
	local ok, result, reason = Launcher.reservedServer({
		Teleport = adapter,
		Store = store,
		MatchPlaceId = MATCH_PLACE,
		RecordTtl = 600,
		Now = clock.Now,
		RecordRetryDelay = 0,
		Log = SocialFakes.silentLog(),
	}):Launch(request :: any)
	assert(ok and result ~= nil, "launch failed: " .. tostring(reason))
	return result :: Launcher.LaunchResult
end

type World = { Clock: SocialFakes.Clock, Store: any, Adapter: any, Players: SocialFakes.PlayerDirectory, Fake: any }

local function world(flow: TeleportAdapter.ReserveFlow): World
	local clock = SocialFakes.clock()
	return {
		Clock = clock,
		Store = MockMemoryStore.new(clock.Now),
		Adapter = TeleportAdapter.mock(flow),
		Players = SocialFakes.players(),
		Fake = SocialFakes.matchService(),
	}
end

local function launch(w: World, matchId: string, userIds: { number }): Launcher.LaunchResult
	return launchWith(w.Store, w.Adapter, w.Clock, queueRequest(matchId, userIds))
end

local function records(w: World): any
	return w.Store:GetSortedMap(Launcher.MATCH_RECORDS_MAP)
end

-- A match server's receiver on the world's store (its JobId "job-A"); `extra` names the flow and anything else.
local function receiver(w: World, serverId: string, extra: { [string]: any }?): MatchPlaceReceiver.MatchPlaceReceiver
	local base: any = {
		Store = w.Store,
		PrivateServerId = serverId,
		Port = MatchPort.fromService(w.Fake),
		Teleport = w.Adapter,
		LobbyPlaceId = LOBBY_PLACE,
		RosterWait = 5,
		Now = w.Clock.Now,
		GetPlayers = w.Players.List,
		Wait = function(seconds: number)
			w.Clock.Advance(seconds)
		end,
		Delay = function(_seconds: number, fn: () -> ())
			fn()
		end,
		SetAttribute = function(_name: string, _value: any) end,
		SetPlayerAttribute = function(_player: Player, _name: string, _value: any) end,
		JobId = "job-A",
		Log = SocialFakes.silentLog(),
	}
	for key, value in extra or {} do
		base[key] = value
	end
	return MatchPlaceReceiver.new(base)
end

-- ReservedKeyOf from a table: UserId -> the key in that player's TeleportData.
local function keysOf(keys: { [number]: string }): (player: Player) -> string?
	return function(player: Player): string?
		return keys[player.UserId]
	end
end

-- The late joiners of a match launched on the real adapter (fake service) in `flow`: a reconnect (the lobby's record,
-- looked up on rejoin and sent as MatchmakingService does) and an open-match seat (the lobby's entry under the launch's
-- ids, the lease holder's claim and ticket, the searcher's lobby sending it through TeleportWatch). Returns their two
-- TeleportAsync calls, the launch and the placements.
local function lateJoins(flow: TeleportAdapter.ReserveFlow): ({ any }, Launcher.LaunchResult, { OpenMatches.Placement })
	local clock = SocialFakes.clock()
	local store = MockMemoryStore.new(clock.Now)
	local service = fakeService()
	local adapter = realAdapter(service, flow, nil)
	local launched = launchWith(store, adapter, clock, queueRequest("M-LATE", { 1 }))
	local players = SocialFakes.players()
	local reconnect = MatchReconnect.new({ Store = store, Ttl = 900 })
	reconnect:RememberAsync({ 7 }, { MatchId = launched.MatchId, PlaceId = launched.PlaceId :: number, AccessCode = launched.AccessCode :: string })
	local info = reconnect:LookupAsync(7) :: MatchReconnect.ReconnectInfo
	adapter:TeleportToReserved({ players.Add(7) }, info.PlaceId, info.AccessCode, { Kind = "Match", MatchId = info.MatchId, Reconnect = true })
	local registry = OpenMatches.new({ Store = store, Now = clock.Now, Ttl = 30, AdmitTtl = 45, Log = SocialFakes.silentLog() })
	registry:Publish({
		MatchId = launched.MatchId,
		QueueId = CTF,
		PrivateServerId = launched.PrivateServerId :: string,
		PlaceId = MATCH_PLACE,
		AccessCode = launched.AccessCode :: string,
		ModeId = "CaptureTheFlag",
		MapId = "TidewaterPlaza",
		TeamSize = 4,
		MaxHumans = 4,
		Humans = { 1 },
		Admitted = {},
		Open = true,
		UpdatedAt = clock.Now(),
	})
	local tickets: { [number]: any } = {}
	local _, placements = OpenMatches.placeLate({
		Registry = registry,
		Pool = {
			Claim = function(_self: any, _queueId: string, _entryIds: { string }, _token: string): boolean
				return true
			end,
			Release = function(_self: any, _queueId: string, _entryIds: { string }, _token: string) end,
			Remove = function(_self: any, _queueId: string, _entryIds: { string }) end,
			PostTicket = function(_self: any, userId: number, ticket: any, _jobId: string?)
				tickets[userId] = ticket
			end,
		},
		QueueId = CTF,
		Entries = { { EntryId = "S:8", QueueId = CTF, LeaderUserId = 8, UserIds = { 8 }, EnqueuedAt = 0, SourceJobId = "lobby-B" } },
		Now = clock.Now(),
		AdmitTtl = 45,
		NewToken = function(): string
			return "T-8"
		end,
	})
	local ticket = tickets[8]
	assert(ticket ~= nil, "no late ticket")
	local watch = TeleportWatch.new({ Teleport = adapter, Now = clock.Now, Log = SocialFakes.silentLog() })
	local sent = watch:Send({
		Kind = "ToMatch",
		Players = { players.Add(8) },
		PlaceId = ticket.PlaceId,
		AccessCode = ticket.AccessCode,
		Data = { Kind = "Match", MatchId = ticket.MatchId, QueueId = CTF, Late = true },
		QueueId = CTF,
	})
	assert(sent, "the late join was not sent")
	return teleports(service), launched, placements
end

return function(t: TestKit.Context)
	t.describe("TeleportAdapter, the AccessCode flow (the default)", function()
		t.it("is the config's default: real() given no flow reserves through ReserveServerAsync", function()
			-- flip this pin with the switch, and only after the live two-server test
			t.expect((QueueConfig.Matchmaking :: any).ReserveFlow).toBe("AccessCode")
			local service = fakeService()
			local ok, code = realAdapter(service, nil, nil):ReserveServer(MATCH_PLACE)
			t.expect(ok).toBe(true)
			t.expect(code).toBe("code-async")
			t.expect(methods(service)).toEqual({ "ReserveServerAsync" })
		end)

		t.it("reserves with ReserveServerAsync and keeps the deprecated ReserveServer as its fallback, as before", function()
			local service = fakeService()
			local adapter = realAdapter(service, "AccessCode", nil)
			local ok, code, serverId, reservedId = adapter:ReserveServer(MATCH_PLACE)
			t.expect(ok).toBe(true)
			t.expect(code).toBe("code-async")
			t.expect(serverId).toBe("psid-async")
			t.expect(reservedId).toBeNil() -- no 4th value in this flow
			service.FailAsync = "throttled"
			local legacyOk, legacyCode, legacyId = adapter:ReserveServer(MATCH_PLACE)
			t.expect(legacyOk).toBe(true)
			t.expect(legacyCode).toBe("code-legacy")
			t.expect(legacyId).toBe("psid-legacy")
			service.FailLegacy = "removed"
			local failed, why = adapter:ReserveServer(MATCH_PLACE)
			t.expect(failed).toBe(false)
			t.expect(why).toBe("throttled")
			t.expect(methods(service)).toEqual({ "ReserveServerAsync", "ReserveServerAsync", "ReserveServer", "ReserveServerAsync", "ReserveServer" })
		end)

		t.it("teleports with TeleportOptions.ReservedServerAccessCode and the TeleportData as given", function()
			local service = fakeService()
			local adapter = realAdapter(service, "AccessCode", nil)
			local players = SocialFakes.players()
			t.expect((adapter:TeleportToReserved({ players.Add(1), players.Add(2) }, MATCH_PLACE, "code-async", { Kind = "Match", MatchId = "M1" }))).toBe(true)
			t.expect((adapter:TeleportToPlace({ players.Add(3) }, LOBBY_PLACE, { Kind = "Return" }))).toBe(true)
			local calls = teleports(service)
			t.expect(#calls).toBe(2)
			t.expect(calls[1].PlaceId).toBe(MATCH_PLACE)
			t.expect(calls[1].UserIds).toEqual({ 1, 2 })
			t.expect(calls[1].AccessCode).toBe("code-async")
			t.expect(unset(calls[1].ReservedServerId)).toBe(true)
			t.expect(calls[1].Data).toEqual({ Kind = "Match", MatchId = "M1" }) -- no key added
			t.expect(calls[2].PlaceId).toBe(LOBBY_PLACE)
			t.expect(calls[2].AccessCode).toBe("")
			t.expect(calls[2].Data).toEqual({ Kind = "Return" })
		end)
	end)

	t.describe("TeleportAdapter, the ReservedServerId flow", function()
		t.it("reserves nothing: one GUID is the handle, the private server id and the 4th value", function()
			local service = fakeService()
			local guid = HttpService:GenerateGUID(false)
			local ok, handle, serverId, reservedId = realAdapter(service, "ReservedServerId", guid):ReserveServer(MATCH_PLACE)
			t.expect(ok).toBe(true)
			t.expect(handle).toBe(guid)
			t.expect(serverId).toBe(guid)
			t.expect(reservedId).toBe(guid)
			local _, made = realAdapter(service, "ReservedServerId", nil):ReserveServer(MATCH_PLACE)
			t.expect(type(made) == "string" and #(made :: string) == 36 and made ~= guid).toBe(true) -- HttpService:GenerateGUID(false)
			t.expect(#service.Calls).toBe(0) -- neither ReserveServerAsync nor the deprecated ReserveServer
		end)

		t.it("teleports with TeleportOptions.ReservedServerId = the GUID; the TeleportData is a copy with the GUID", function()
			local service = fakeService()
			local guid = HttpService:GenerateGUID(false)
			local adapter = realAdapter(service, "ReservedServerId", guid)
			local players = SocialFakes.players()
			local data: { [string]: any } = { Kind = "Match", MatchId = "M1" }
			t.expect((adapter:TeleportToReserved({ players.Add(1) }, MATCH_PLACE, guid, data))).toBe(true)
			t.expect((adapter:TeleportToReserved({ players.Add(2) }, MATCH_PLACE, guid, nil))).toBe(true)
			t.expect((adapter:TeleportToPlace({ players.Add(3) }, LOBBY_PLACE, { Kind = "Return" }))).toBe(true)
			local calls = teleports(service)
			t.expect(#calls).toBe(3)
			t.expect(calls[1].ReservedServerId).toBe(guid)
			t.expect(calls[1].AccessCode).toBe("") -- no access code
			t.expect(calls[1].Data).toEqual({ Kind = "Match", MatchId = "M1", ReservedServerId = guid })
			t.expect(data.ReservedServerId).toBeNil() -- the caller's table is untouched (TeleportWatch resends it)
			t.expect(calls[2].Data).toEqual({ ReservedServerId = guid })
			t.expect(unset(calls[3].ReservedServerId)).toBe(true) -- the trip back carries no key
			t.expect(calls[3].Data).toEqual({ Kind = "Return" })
		end)

		t.it("the mock takes a flow only when told (specs stay put); default() hands it the config's", function()
			local players = SocialFakes.players()
			local mock = TeleportAdapter.mock("ReservedServerId")
			local ok, handle, serverId, reservedId = mock:ReserveServer(MATCH_PLACE)
			t.expect(ok).toBe(true)
			t.expect(handle).toBe("mock-reserved-1")
			t.expect(serverId).toBe(handle)
			t.expect(reservedId).toBe(handle)
			t.expect(mock.Reservations[1]).toEqual({ PlaceId = MATCH_PLACE, AccessCode = handle, PrivateServerId = handle, ReservedServerId = handle })
			local data: { [string]: any } = { Kind = "Match", MatchId = "M" }
			t.expect((mock:TeleportToReserved({ players.Add(1) }, MATCH_PLACE, handle :: string, data))).toBe(true)
			t.expect(mock.Teleports[1]).toEqual({
				Kind = "Reserved",
				UserIds = { 1 },
				PlaceId = MATCH_PLACE,
				ReservedServerId = handle,
				Data = { Kind = "Match", MatchId = "M", ReservedServerId = handle },
			})
			t.expect(data.ReservedServerId).toBeNil()
			local today = TeleportAdapter.mock()
			local _, code, server, none = today:ReserveServer(MATCH_PLACE)
			t.expect(code).toBe("mock-access-1")
			t.expect(server).toBe("mock-server-1")
			t.expect(none).toBeNil()
			today:TeleportToReserved({ players.Find(1) :: Player }, MATCH_PLACE, code :: string, data)
			t.expect(today.Teleports[1]).toEqual({ Kind = "Reserved", UserIds = { 1 }, PlaceId = MATCH_PLACE, AccessCode = "mock-access-1", Data = data })
			local studio = TeleportAdapter.default()
			if studio.IsMock then
				local _, studioCode = studio:ReserveServer(MATCH_PLACE)
				local flipped = (QueueConfig.Matchmaking :: any).ReserveFlow == "ReservedServerId"
				t.expect(studioCode).toBe(if flipped then "mock-reserved-1" else "mock-access-1")
			end
		end)
	end)

	t.describe("the match record (Launcher)", function()
		t.it("AccessCode: under the reserved server's PrivateServerId, no ReservedServerId anywhere, as today", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local launched = launchWith(store, TeleportAdapter.mock(), clock, queueRequest("M1", { 1, 2 }))
			t.expect(launched.AccessCode).toBe("mock-access-1")
			t.expect(launched.PrivateServerId).toBe("mock-server-1")
			t.expect(launched.ReservedServerId).toBeNil()
			local raw = store:GetSortedMap(Launcher.MATCH_RECORDS_MAP):GetAsync("mock-server-1")
			t.expect(raw).never.toBeNil()
			t.expect(raw.ReservedServerId).toBeNil()
			t.expect((MatchPlaceReceiver.parseRecord(raw) :: MatchPlaceReceiver.MatchRecord).ReservedServerId).toBeNil()
		end)

		t.it("ReservedServerId: under the GUID, which the record and the result name; a custom lobby goes there by it", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local service = fakeService()
			local guid = HttpService:GenerateGUID(false)
			local players = SocialFakes.players()
			local launched = launchWith(store, realAdapter(service, "ReservedServerId", guid), clock, {
				Kind = "Custom",
				MatchId = "M2",
				Settings = settings(),
				UserIds = { 1, 2 },
				Players = { players.Add(1), players.Add(2) },
			})
			t.expect(launched.AccessCode).toBe(guid)
			t.expect(launched.PrivateServerId).toBe(guid)
			t.expect(launched.ReservedServerId).toBe(guid)
			local raw = store:GetSortedMap(Launcher.MATCH_RECORDS_MAP):GetAsync(guid)
			t.expect(raw.ReservedServerId).toBe(guid)
			t.expect((MatchPlaceReceiver.parseRecord(raw) :: MatchPlaceReceiver.MatchRecord).ReservedServerId).toBe(guid)
			t.expect(methods(service)).toEqual({ "TeleportAsync" }) -- no reservation call before the teleport
			local call = service.Calls[1]
			t.expect(call.UserIds).toEqual({ 1, 2 })
			t.expect(call.ReservedServerId).toBe(guid)
			t.expect(call.Data).toEqual({ MatchId = "M2", ReservedServerId = guid })
		end)
	end)

	t.describe("the match server's lookup (MatchPlaceReceiver)", function()
		t.it("AccessCode: under its PrivateServerId; TeleportData is never read for it (no record = NoMatchRecord at once)", function()
			local w = world("AccessCode")
			local launched = launch(w, "M1", { 1 })
			-- a GUID-keyed record naming the player, and the player's TeleportData naming it
			local guid = launchWith(w.Store, TeleportAdapter.mock("ReservedServerId"), w.Clock, queueRequest("M2", { 1 })).ReservedServerId :: string
			w.Players.Add(1)
			local asked = 0
			local function spy(_player: Player): string?
				asked += 1
				return guid
			end
			local r = receiver(w, launched.PrivateServerId :: string, { ReserveFlow = "AccessCode", ReservedKeyOf = spy })
			t.expect((r:Run())).toBe(true)
			t.expect((r:GetRecord() :: MatchPlaceReceiver.MatchRecord).MatchId).toBe("M1")
			local before = w.Clock.Now()
			local _, reason = receiver(w, "ps-empty", { ReserveFlow = "AccessCode", ReservedKeyOf = spy }):Run()
			t.expect(reason).toBe("NoMatchRecord")
			t.expect(w.Clock.Now() - before).toBe(1) -- the two reads and their 1 s backoff, as today: no wait for a key
			t.expect(asked).toBe(0)
			t.expect(records(w):GetAsync(guid)).never.toBeNil() -- untouched
		end)

		t.it("ReservedServerId, its PrivateServerId is the GUID: found under it, no TeleportData needed", function()
			local w = world("ReservedServerId")
			local launched = launch(w, "M3", { 1 })
			local guid = launched.ReservedServerId :: string
			t.expect(launched.PrivateServerId).toBe(guid)
			w.Players.Add(1)
			local asked = 0
			local r = receiver(w, guid, {
				ReserveFlow = "ReservedServerId",
				ReservedKeyOf = function(_player: Player): string?
					asked += 1
					return guid
				end,
			})
			t.expect((r:Run())).toBe(true)
			t.expect(asked).toBe(0)
			t.expect((r:GetRecord() :: MatchPlaceReceiver.MatchRecord).ReservedServerId).toBe(guid)
			t.expect(records(w):GetAsync(guid)).toBeNil() -- read once (F3)
			-- a later instance of it: an arrival's key is its own PrivateServerId, so NoMatchRecord at once, as today
			local before = w.Clock.Now()
			local _, reason = receiver(w, guid, { ReserveFlow = "ReservedServerId", ReservedKeyOf = keysOf({ [1] = guid }) }):Run()
			t.expect(reason).toBe("NoMatchRecord")
			t.expect(w.Clock.Now() - before).toBe(1) -- the two reads and their 1 s backoff, no RosterWait
		end)

		t.it("ReservedServerId, its PrivateServerId is not the GUID: found under the first arrival's key, claimed, read once", function()
			local w = world("ReservedServerId")
			local launched = launch(w, "M4", { 1, 2 })
			local guid = launched.ReservedServerId :: string
			local keys: { [number]: string } = {}
			local arrivals = 0
			local r = receiver(w, "ps-not-the-guid", {
				ReserveFlow = "ReservedServerId",
				ReservedKeyOf = keysOf(keys),
				Wait = function(seconds: number)
					w.Clock.Advance(seconds)
					if arrivals < 2 then
						arrivals += 1
						keys[arrivals] = guid
						w.Players.Add(arrivals) -- one arrival per poll, the GUID in their TeleportData
					end
				end,
			})
			t.expect((r:Run())).toBe(true)
			local record = r:GetRecord() :: MatchPlaceReceiver.MatchRecord
			t.expect(record.MatchId).toBe("M4")
			t.expect(record.ReservedServerId).toBe(guid)
			t.expect(#w.Fake.Started).toBe(1)
			t.expect(r:GetState().Ready).toBe(2)
			t.expect(records(w):GetAsync(guid)).toBeNil() -- read once (F3): a later instance cannot replay it
			local again = receiver(w, "ps-later", { ReserveFlow = "ReservedServerId", ReservedKeyOf = keysOf(keys) })
			local ok, reason = again:Run()
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoMatchRecord")
			t.expect(#w.Fake.Started).toBe(1)
		end)

		t.it("a TeleportData key naming another player's match is refused (left unclaimed for its own server)", function()
			local w = world("ReservedServerId")
			local mine = launch(w, "MINE", { 1, 2 })
			local theirs = launch(w, "THEIRS", { 3 })
			local mineKey, theirKey = mine.ReservedServerId :: string, theirs.ReservedServerId :: string
			local keys: { [number]: string } = { [1] = theirKey } -- player 1's TeleportData names a match without them
			w.Players.Add(1)
			local polls = 0
			local r = receiver(w, "ps-mine", {
				ReserveFlow = "ReservedServerId",
				ReservedKeyOf = keysOf(keys),
				Wait = function(seconds: number)
					w.Clock.Advance(seconds)
					polls += 1
					if polls == 3 then
						keys[2] = mineKey
						w.Players.Add(2) -- the right key arrives with player 2
					end
				end,
			})
			t.expect((r:Run())).toBe(true)
			t.expect((r:GetRecord() :: MatchPlaceReceiver.MatchRecord).MatchId).toBe("MINE")
			local raw = records(w):GetAsync(theirKey)
			t.expect(raw).never.toBeNil() -- neither taken
			t.expect(raw.ClaimedBy).toBeNil() -- nor claimed
			w.Players.Add(3)
			local own = receiver(w, theirKey, { ReserveFlow = "ReservedServerId", JobId = "job-B" })
			t.expect((own:Run())).toBe(true) -- its own server still starts it
			t.expect((own:GetRecord() :: MatchPlaceReceiver.MatchRecord).MatchId).toBe("THEIRS")
		end)

		t.it("a record another server claimed first is refused; that server's own claim is honoured", function()
			local w = world("ReservedServerId")
			local guid = launch(w, "M5", { 1 }).ReservedServerId :: string
			local raw = records(w):GetAsync(guid)
			raw.ClaimedBy = "job-B" -- server B claimed it (and its removal failed)
			records(w):SetAsync(guid, raw, 300)
			w.Players.Add(1)
			local keys = keysOf({ [1] = guid })
			local _, reason = receiver(w, "ps-A", { ReserveFlow = "ReservedServerId", ReservedKeyOf = keys, JobId = "job-A" }):Run()
			t.expect(reason).toBe("NoMatchRecord")
			t.expect(records(w):GetAsync(guid).ClaimedBy).toBe("job-B") -- untouched
			local b = receiver(w, "ps-B", { ReserveFlow = "ReservedServerId", ReservedKeyOf = keys, JobId = "job-B" })
			t.expect((b:Run())).toBe(true)
			t.expect((b:GetRecord() :: MatchPlaceReceiver.MatchRecord).MatchId).toBe("M5")
		end)

		t.it("an arcade vote server reads and moves its open-match entry under the GUID; the next match keeps the GUID", function()
			local clock = SocialFakes.clock(1000)
			local store = MockMemoryStore.new(clock.Now)
			local adapter = TeleportAdapter.mock("ReservedServerId")
			local fake: any = SocialFakes.matchService()
			fake.SetPhaseDurations = function(_self: any, _overrides: any) end
			local launched = launchWith(store, adapter, clock, {
				Kind = "Queue",
				MatchId = "M-CTF",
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
				QueueId = CTF,
				Seats = 8,
			})
			local guid = launched.ReservedServerId :: string
			local registry = OpenMatches.new({ Store = store, Now = clock.Now, Ttl = 30, AdmitTtl = 45, Log = SocialFakes.silentLog() })
			-- the lobby lists it under the launch's PrivateServerId: the GUID in this flow (MatchmakingService.launchPlan)
			t.expect(registry:Publish({
				MatchId = "M-CTF",
				QueueId = CTF,
				PrivateServerId = launched.PrivateServerId :: string,
				PlaceId = MATCH_PLACE,
				AccessCode = launched.AccessCode :: string,
				ModeId = "CaptureTheFlag",
				MapId = "TidewaterPlaza",
				TeamSize = 4,
				MaxHumans = 4,
				Humans = { 1, 2 },
				Admitted = {},
				Open = true,
				UpdatedAt = clock.Now(),
			})).toBe(true)
			local players = SocialFakes.players()
			players.Add(1)
			players.Add(2)
			local vote: any = nil
			local r = MatchPlaceReceiver.new({
				Store = store,
				PrivateServerId = "ps-not-the-guid",
				Port = MatchPort.fromService(fake),
				Teleport = adapter :: any,
				LobbyPlaceId = LOBBY_PLACE,
				RosterWait = 5,
				Now = clock.Now,
				GetPlayers = players.List,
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
				Registry = registry,
				NewVote = function(live: MatchVote.LiveHooks): MatchVote.MatchVote?
					vote = MatchVote.new({
						Now = clock.Now,
						GetPlayers = live.GetPlayers,
						Send = function(_player: any, _state: any) end,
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
					return vote
				end,
				ReserveFlow = "ReservedServerId",
				ReservedKeyOf = function(_player: Player): string?
					return guid
				end,
				JobId = "job-A",
				Log = SocialFakes.silentLog(),
			})
			t.expect((r:Run())).toBe(true)
			t.expect(r:GetState().ListedAs).toBe(CTF) -- its entry, read under the GUID (nothing under ps-not-the-guid)
			-- the show, the vote (TDM), then the next match here
			fake.Phase = "Results"
			r:HandlePhaseChanged("Results", "Ended")
			clock.Advance(20.35)
			vote:Step()
			t.expect((vote:Request(players.Find(1), { OptionId = "TidewaterPlaza:TeamDeathmatch" }))).toBe(true)
			fake.Phase = "Resetting"
			r:HandlePhaseChanged("Resetting", "Results")
			fake.Phase = "Lobby"
			r:HandlePhaseChanged("Lobby", "Resetting")
			local nextRecord = r:GetRecord() :: MatchPlaceReceiver.MatchRecord
			t.expect(nextRecord.QueueId).toBe(TDM)
			t.expect(nextRecord.ReservedServerId).toBe(guid) -- MatchmakingService keys its registry calls by it
			t.expect(r:GetState().ListedAs).toBe(TDM)
			t.expect(registry:Get(TDM, guid)).never.toBeNil() -- moved, still under the GUID
			t.expect(registry:Get(CTF, guid)).toBeNil() -- closed under the GUID
		end)
	end)

	t.describe("late joiners go with each flow's field", function()
		t.it("AccessCode: a reconnect and an open-match seat (through TeleportWatch) go with the access code", function()
			local calls, launched, placements = lateJoins("AccessCode")
			t.expect(launched.AccessCode).toBe("code-async")
			t.expect(placements[1].PrivateServerId).toBe("psid-async") -- the seat claimed under the PrivateServerId
			t.expect(#calls).toBe(2)
			for _, call in calls do
				t.expect(call.AccessCode).toBe("code-async")
				t.expect(unset(call.ReservedServerId)).toBe(true)
				t.expect(call.Data.ReservedServerId).toBeNil()
			end
			t.expect(calls[1].Data).toEqual({ Kind = "Match", MatchId = "M-LATE", Reconnect = true })
			t.expect(calls[2].UserIds).toEqual({ 8 })
		end)

		t.it("ReservedServerId: both go with TeleportOptions.ReservedServerId = the GUID, in their TeleportData too", function()
			local calls, launched, placements = lateJoins("ReservedServerId")
			local guid = launched.ReservedServerId :: string
			t.expect(launched.AccessCode).toBe(guid) -- the handle tickets, reconnect records and entries carry
			t.expect(placements[1].PrivateServerId).toBe(guid) -- the seat claimed under the GUID
			t.expect(#calls).toBe(2)
			for _, call in calls do
				t.expect(call.ReservedServerId).toBe(guid)
				t.expect(call.AccessCode).toBe("")
				t.expect(call.Data.ReservedServerId).toBe(guid)
			end
			t.expect(calls[1].Data).toEqual({ Kind = "Match", MatchId = "M-LATE", Reconnect = true, ReservedServerId = guid })
			t.expect(calls[2].UserIds).toEqual({ 8 })
		end)

		t.it("the Studio trip starts its receiver on the GUID the record is keyed by", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local adapter: any = TeleportAdapter.mock("ReservedServerId")
			local started: { string } = {}
			StudioTrip.wrap(adapter, {
				Suspend = function(): () -> ()
					return function() end
				end,
				SetRole = function(_role: string) end,
				Notify = function(_players: { Player }, _data: { [string]: any }) end,
				StartReceiver = function(privateServerId: string): any
					table.insert(started, privateServerId)
					return nil
				end,
				StopReceiver = function() end,
				Spawn = function(fn: () -> ())
					fn()
				end,
				Defer = function(fn: () -> ())
					fn()
				end,
				Log = SocialFakes.silentLog(),
			})
			local launched = launchWith(store, adapter, clock, queueRequest("M-TRIP", { 1 }))
			local guid = launched.ReservedServerId :: string
			local players = SocialFakes.players()
			t.expect((adapter:TeleportToReserved({ players.Add(1) }, MATCH_PLACE, launched.AccessCode :: string, { Kind = "Match", MatchId = "M-TRIP" }))).toBe(true)
			t.expect(started).toEqual({ guid })
			t.expect(store:GetSortedMap(Launcher.MATCH_RECORDS_MAP):GetAsync(guid)).never.toBeNil() -- what that receiver reads
		end)
	end)
end
