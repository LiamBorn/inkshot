--!strict
-- Phase 2 MemoryStore layer (Chat 21) against MockMemoryStore: the mock's contract, the shared
-- MemoryStoreQueuePool across two simulated lobby servers (claims, leases, tickets, retries),
-- global lobby code uniqueness and reconnect records.
-- (matchmaking 2026-10-20, BACKEND C7 / C8 / D4) + the mock's exclusive range bounds, tickets keyed by the player's
-- lobby server and read in one call, lease release, and the entries' re-arm (Refresh).

local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local Catalog = require(Services.MatchmakingService.Catalog)
local CodeRegistry = require(Services.MatchmakingService.CodeRegistry)
local CustomLobbyCore = require(Services.MatchmakingService.CustomLobbyCore)
local MatchReconnect = require(Services.MatchmakingService.MatchReconnect)
local MemoryStoreQueuePool = require(Services.QueueService.MemoryStoreQueuePool)
local QueueTypes = require(Services.QueueService.QueueTypes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Fakes.SocialFakes)

type QueueEntry = QueueTypes.QueueEntry

local function entry(id: string, userIds: { number }, enqueuedAt: number): QueueEntry
	return {
		EntryId = id,
		QueueId = "QuickTurfWar",
		PartyId = nil,
		LeaderUserId = userIds[1],
		UserIds = userIds,
		EnqueuedAt = enqueuedAt,
		SourceJobId = nil,
	}
end

local function pool(store: any, jobId: string, clock: SocialFakes.Clock): QueueTypes.QueuePool
	return MemoryStoreQueuePool.new({
		Store = store,
		JobId = jobId,
		Now = clock.Now,
		EntryTtl = 600,
		LeaseDuration = 10,
		TicketTtl = 60,
		Retries = 3,
		RetryDelay = 0,
		Log = SocialFakes.silentLog(),
	})
end

local function ids(list: { QueueEntry }): { string }
	local out: { string } = {}
	for _, item in list do
		table.insert(out, item.EntryId)
	end
	return out
end

return function(t: TestKit.Context)
	t.describe("MockMemoryStore", function()
		t.it("stores copies and reports new vs overwritten keys", function()
			local store = MockMemoryStore.new()
			local map = store:GetSortedMap("A")
			local value = { N = 1, List = { 1, 2 } }
			t.expect(map:SetAsync("k", value, 60)).toBe(true)
			t.expect(map:SetAsync("k", value, 60)).toBe(false)
			value.N = 99
			local stored = map:GetAsync("k")
			t.expect(stored.N).toBe(1)
			stored.N = 50
			t.expect((map:GetAsync("k")).N).toBe(1)
			map:RemoveAsync("k")
			t.expect((map:GetAsync("k"))).toBeNil()
			t.expect(store:GetSortedMap("A")).toBe(map)
		end)

		t.it("expires items", function()
			local clock = SocialFakes.clock()
			local map = MockMemoryStore.new(clock.Now):GetSortedMap("A")
			map:SetAsync("k", "v", 10)
			clock.Advance(9.9)
			t.expect((map:GetAsync("k"))).toBe("v")
			clock.Advance(0.2)
			t.expect((map:GetAsync("k"))).toBeNil()
			t.expect(map:GetSizeAsync()).toBe(0)
		end)

		t.it("validates keys, expirations and values like the real service", function()
			local map = MockMemoryStore.new():GetSortedMap("A")
			t.expect(function()
				map:SetAsync("", 1, 10)
			end).toThrow("key")
			t.expect(function()
				map:SetAsync(string.rep("k", 129), 1, 10)
			end).toThrow("key")
			t.expect(function()
				map:SetAsync("k", 1, 0)
			end).toThrow("expiration")
			t.expect(function()
				map:SetAsync("k", 1, 4000000)
			end).toThrow("expiration")
			t.expect(function()
				map:SetAsync("k", { [5] = true }, 10)
			end).toThrow("arrays")
			t.expect(function()
				map:SetAsync("k", { 1, 2, Name = "x" }, 10)
			end).toThrow("arrays")
			t.expect(function()
				map:SetAsync("k", function() end, 10)
			end).toThrow("cannot be stored")
			t.expect(function()
				map:SetAsync("k", nil, 10)
			end).toThrow("nil")
		end)

		t.it("UpdateAsync sees the current value and cancels on nil", function()
			local map = MockMemoryStore.new():GetSortedMap("A")
			map:SetAsync("k", { Count = 1 }, 60, 5)
			local seenSortKey: any = nil
			local result = map:UpdateAsync("k", function(value: any, sortKey: any): (any, any)
				seenSortKey = sortKey
				value.Count += 1
				return value, sortKey
			end, 60)
			t.expect(seenSortKey).toBe(5)
			t.expect(result.Count).toBe(2)
			t.expect(map:UpdateAsync("k", function(): any
				return nil
			end, 60)).toBeNil()
			t.expect((map:GetAsync("k")).Count).toBe(2)
		end)

		t.it("orders ranges by sort key then key, both directions, bounded count", function()
			local map = MockMemoryStore.new():GetSortedMap("A")
			map:SetAsync("c", 3, 60, 30)
			map:SetAsync("a", 1, 60, 10)
			map:SetAsync("b", 2, 60, 10)
			map:SetAsync("z", 0, 60)
			local ascending = map:GetRangeAsync(Enum.SortDirection.Ascending, 10)
			local keys: { string } = {}
			for _, item in ascending do
				table.insert(keys, item.key)
			end
			t.expect(keys).toEqual({ "z", "a", "b", "c" })
			local descending = map:GetRangeAsync(Enum.SortDirection.Descending, 2)
			t.expect(#descending).toBe(2)
			t.expect(descending[1].key).toBe("c")
			t.expect(function()
				map:GetRangeAsync(Enum.SortDirection.Ascending, 0)
			end).toThrow("count")
		end)

		t.it("can simulate outages", function()
			local store = MockMemoryStore.new()
			local map = store:GetSortedMap("A")
			store:SetFailureHook(function(operation: string): string?
				return if operation == "SetAsync" then "throttled" else nil
			end)
			t.expect(function()
				map:SetAsync("k", 1, 10)
			end).toThrow("throttled")
			store:SetFailureHook(nil)
			t.expect(map:SetAsync("k", 1, 10)).toBe(true)
			t.expect(store:GetCallCount()).toBeGreaterThan(0)
		end)
	end)

	-- (matchmaking 2026-10-20)
	t.describe("matchmaking additions", function()
		t.it("honours exclusive { key } range bounds like the real service", function()
			local map = MockMemoryStore.new():GetSortedMap("Tickets")
			for _, key in { "A|1", "A|22", "AB|3", "B|4", "A}", "A|" } do
				map:SetAsync(key, key, 60)
			end
			local inside = map:GetRangeAsync(Enum.SortDirection.Ascending, 200, { key = "A|" }, { key = "A}" })
			local keys: { string } = {}
			for _, item in inside do
				table.insert(keys, item.key)
			end
			t.expect(keys).toEqual({ "A|1", "A|22" })
			t.expect(#map:GetRangeAsync(Enum.SortDirection.Ascending, 200, { key = "B|" })).toBe(1)
			t.expect(function()
				map:GetRangeAsync(Enum.SortDirection.Ascending, 10, "A|" :: any)
			end).toThrow("bounds")
		end)

		t.it("addresses tickets to the player's lobby server and hands it all of them in one read", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local serverA, serverB = pool(store, "A", clock), pool(store, "B", clock)
			local function ticket(teamId: number): QueueTypes.MatchTicket
				return {
					MatchId = "M1",
					QueueId = "Duels2v2",
					ModeId = "Duel",
					MapId = "Starter2v2",
					PlaceId = 123,
					AccessCode = "code",
					TeamId = teamId,
					CreatedAt = 1,
					TeamSize = 2,
				}
			end
			t.expect(serverA:PostTicket(1, ticket(1), "A")).toBe(true)
			t.expect(serverA:PostTicket(2, ticket(2), "A")).toBe(true)
			t.expect(serverA:PostTicket(3, ticket(1), "B")).toBe(true)
			local before = store:GetCallCount()
			local mine = serverA:TakeTickets("A")
			t.expect(mine[1].TeamId).toBe(1)
			t.expect(mine[2].TeamId).toBe(2)
			t.expect(mine[2].TeamSize).toBe(2)
			t.expect(mine[3]).toBeNil()
			t.expect(store:GetCallCount() - before).toBe(3) -- one ranged read + one remove per ticket
			t.expect(next(serverA:TakeTickets("A"))).toBeNil() -- taken once
			t.expect(serverB:TakeTickets("B")[3].AccessCode).toBe("code")
			before = store:GetCallCount()
			t.expect(next(serverB:TakeTickets("B"))).toBeNil()
			t.expect(store:GetCallCount() - before).toBe(1) -- nothing waiting: one call
		end)

		t.it("gives a lease up so the next server takes it at once; another server's lease is left alone", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local serverA, serverB = pool(store, "A", clock), pool(store, "B", clock)
			t.expect(serverA:AcquireLease("Duels1v1")).toBe(true)
			serverB:ReleaseLease("Duels1v1") -- not B's
			t.expect(serverB:AcquireLease("Duels1v1")).toBe(false)
			serverA:ReleaseLease("Duels1v1")
			t.expect(serverB:AcquireLease("Duels1v1")).toBe(true)
		end)

		t.it("re-arms its own entries (a claim is kept) and never re-creates a gone one", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local server = MemoryStoreQueuePool.new({
				Store = store,
				JobId = "A",
				Now = clock.Now,
				EntryTtl = 60,
				LeaseDuration = 10,
				TicketTtl = 60,
				RetryDelay = 0,
				Log = SocialFakes.silentLog(),
			})
			local one, two = entry("S:1", { 1 }, 1), entry("S:2", { 2 }, 2)
			server:Publish(one)
			server:Publish(two)
			clock.Advance(50)
			t.expect(server:Refresh({ one, two })).toEqual({})
			clock.Advance(50) -- 100 s after the publish (EntryTtl 60), 50 after the re-arm: both still there
			t.expect(ids(server:Snapshot("QuickTurfWar", 10))).toEqual({ "S:1", "S:2" })
			server:Claim("QuickTurfWar", { "S:2" }, "M1")
			t.expect(server:Refresh({ two })).toEqual({})
			t.expect(ids(server:Snapshot("QuickTurfWar", 10))).toEqual({ "S:1" }) -- the claim was kept
			server:Remove("QuickTurfWar", { "S:1" })
			t.expect(server:Refresh({ one })).toEqual({ "S:1" })
			t.expect(#server:Snapshot("QuickTurfWar", 10)).toBe(0) -- not re-created
			clock.Advance(61)
			t.expect(server:Refresh({ two })).toEqual({ "S:2" }) -- expired without a re-arm
		end)
	end)

	t.describe("MemoryStoreQueuePool (two lobby servers)", function()
		t.it("publishes entries from every server, oldest first", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local serverA, serverB = pool(store, "A", clock), pool(store, "B", clock)
			t.expect(serverA.Kind).toBe("MemoryStore")
			t.expect((serverA:Publish(entry("S:1:1", { 1 }, 100)))).toBe(true)
			t.expect((serverB:Publish(entry("S:2:1", { 2 }, 50)))).toBe(true)
			local snapshot = serverA:Snapshot("QuickTurfWar", 10)
			t.expect(ids(snapshot)).toEqual({ "S:2:1", "S:1:1" })
			t.expect(snapshot[1].SourceJobId).toBe("B")
			t.expect(snapshot[2].SourceJobId).toBe("A")
			serverB:Unpublish("QuickTurfWar", "S:2:1")
			t.expect(ids(serverA:Snapshot("QuickTurfWar", 10))).toEqual({ "S:1:1" })
		end)

		t.it("claims all-or-nothing, so two matchmakers never take the same group", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local serverA, serverB = pool(store, "A", clock), pool(store, "B", clock)
			for index = 1, 3 do
				serverA:Publish(entry("S:" .. index, { index }, index))
			end
			t.expect(serverA:Claim("QuickTurfWar", { "S:1", "S:2" }, "MA")).toBe(true)
			t.expect(serverB:Claim("QuickTurfWar", { "S:3", "S:2" }, "MB")).toBe(false)
			-- B's partial claim of S:3 was rolled back.
			t.expect(ids(serverB:Snapshot("QuickTurfWar", 10))).toEqual({ "S:3" })
			t.expect(serverB:Claim("QuickTurfWar", { "S:3" }, "MB")).toBe(true)
			t.expect(#serverA:Snapshot("QuickTurfWar", 10)).toBe(0)
			t.expect(serverA:Claim("QuickTurfWar", { "S:missing" }, "MC")).toBe(false)
		end)

		t.it("release returns entries in their original order; remove deletes them", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local server = pool(store, "A", clock)
			server:Publish(entry("S:1", { 1 }, 1))
			server:Publish(entry("S:2", { 2 }, 2))
			server:Claim("QuickTurfWar", { "S:1" }, "M1")
			server:Release("QuickTurfWar", { "S:1" }, "WRONG") -- only the claimer may release
			t.expect(ids(server:Snapshot("QuickTurfWar", 10))).toEqual({ "S:2" })
			server:Release("QuickTurfWar", { "S:1" }, "M1")
			t.expect(ids(server:Snapshot("QuickTurfWar", 10))).toEqual({ "S:1", "S:2" })
			server:Remove("QuickTurfWar", { "S:1", "S:2" })
			t.expect(#server:Snapshot("QuickTurfWar", 10)).toBe(0)
		end)

		t.it("treats claims of a vanished matchmaker as abandoned after the timeout", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local server = pool(store, "A", clock)
			server:Publish(entry("S:1", { 1 }, 1))
			server:Claim("QuickTurfWar", { "S:1" }, "M1")
			t.expect(#server:Snapshot("QuickTurfWar", 10)).toBe(0)
			clock.Advance(31) -- ClaimTimeout = LeaseDuration * 3
			t.expect(ids(server:Snapshot("QuickTurfWar", 10))).toEqual({ "S:1" })
		end)

		t.it("elects one matchmaker per playlist with renewable leases", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local serverA, serverB = pool(store, "A", clock), pool(store, "B", clock)
			t.expect(serverA:AcquireLease("QuickTurfWar")).toBe(true)
			t.expect(serverB:AcquireLease("QuickTurfWar")).toBe(false)
			t.expect(serverB:AcquireLease("Duels1v1")).toBe(true)
			clock.Advance(5)
			t.expect(serverA:AcquireLease("QuickTurfWar")).toBe(true) -- renewal
			clock.Advance(11)
			t.expect(serverB:AcquireLease("QuickTurfWar")).toBe(true) -- A stopped renewing
		end)

		t.it("delivers each match ticket once", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local serverA, serverB = pool(store, "A", clock), pool(store, "B", clock)
			local ticket: QueueTypes.MatchTicket = {
				MatchId = "M1",
				QueueId = "QuickTurfWar",
				ModeId = "TurfWar",
				MapId = "SpecArena",
				PlaceId = 123,
				AccessCode = "code",
				TeamId = 2,
				CreatedAt = 1,
			}
			t.expect(serverA:PostTicket(7, ticket)).toBe(true)
			t.expect(serverB:TakeTicket(7)).toEqual(ticket)
			t.expect(serverB:TakeTicket(7)).toBeNil()
			store:GetSortedMap("Inkwave_Tickets"):SetAsync("8", { MatchId = 5 }, 60)
			t.expect(serverB:TakeTicket(8)).toBeNil()
		end)

		t.it("retries transient failures and reports persistent ones", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local server = pool(store, "A", clock)
			local failures = 1
			store:SetFailureHook(function(operation: string): string?
				if operation == "SetAsync" and failures > 0 then
					failures -= 1
					return "throttled"
				end
				return nil
			end)
			t.expect((server:Publish(entry("S:1", { 1 }, 1)))).toBe(true)
			store:SetFailureHook(function(): string?
				return "down"
			end)
			local ok, err = server:Publish(entry("S:2", { 2 }, 2))
			t.expect(ok).toBe(false)
			t.expect(err).toContain("down")
			t.expect(#server:Snapshot("QuickTurfWar", 10)).toBe(0)
			t.expect(server:AcquireLease("QuickTurfWar")).toBe(false)
		end)

		t.it("ignores malformed records", function()
			t.expect(MemoryStoreQueuePool.parseEntry({ Entry = { EntryId = "x" } })).toBeNil()
			t.expect(MemoryStoreQueuePool.parseEntry({
				Entry = { EntryId = "x", QueueId = "Q", LeaderUserId = 1, UserIds = {}, EnqueuedAt = 1 },
			})).toBeNil()
			t.expect(MemoryStoreQueuePool.parseEntry({
				Entry = { EntryId = "x", QueueId = "Q", LeaderUserId = 1, UserIds = { 1 }, EnqueuedAt = 0 / 0 },
			})).toBeNil()
			t.expect(MemoryStoreQueuePool.parseEntry({
				Entry = { EntryId = "x", QueueId = "Q", LeaderUserId = 1, UserIds = { 1 }, EnqueuedAt = 1 },
			})).never.toBeNil()
		end)
	end)

	t.describe("global lobby codes", function()
		t.it("keeps a code unique across servers until it is released or expires", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local serverA = CodeRegistry.newMemoryStore({ Store = store, JobId = "A", PlaceId = 1, Ttl = 100 })
			local serverB = CodeRegistry.newMemoryStore({ Store = store, JobId = "B", PlaceId = 1, Ttl = 100 })
			t.expect(serverA.Kind).toBe("MemoryStore")
			t.expect(serverA:Reserve("BCEFG")).toBe(true)
			t.expect(serverA:ConfirmAsync("BCEFG")).toBe(true)
			t.expect(serverB:Reserve("BCEFG")).toBe(true) -- B cannot know locally...
			t.expect(serverB:ConfirmAsync("BCEFG")).toBe(false) -- ...but the global claim fails
			t.expect(serverB:LookupAsync("BCEFG")).toEqual({ JobId = "A", PlaceId = 1 })
			serverA:ReleaseAsync("BCEFG")
			t.expect(serverA:IsTaken("BCEFG")).toBe(false)
			t.expect(serverB:ConfirmAsync("BCEFG")).toBe(true)
			clock.Advance(101)
			t.expect(serverA:ConfirmAsync("BCEFG")).toBe(true)
		end)

		t.it("renames a lobby whose code another server already holds", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local players = SocialFakes.players()
			local function server(jobId: string): CustomLobbyCore.CustomLobbyCore
				return CustomLobbyCore.new({
					Now = clock.Now,
					Rng = Random.new(11), -- same seed: both servers draw the same first code
					Catalog = Catalog.static({
						Modes = { TurfWar = { TeamCount = 2, MaxPerTeam = 4, MaxPlayers = 8 } },
						Maps = { TurfWar = { "SpecArena" } },
						Weapons = {},
					}),
					Codes = CodeRegistry.newMemoryStore({ Store = store, JobId = jobId, PlaceId = 1, Ttl = 100 }),
					Publish = function() end,
					Launch = function(): (boolean, string?, boolean?)
						return false, "unused", nil
					end,
				})
			end
			local serverA, serverB = server("A"), server("B")
			local codeA = serverA:Create(players.Add(1)) :: string
			t.expect(serverA:ConfirmCodeAsync(codeA)).toBe(codeA)
			local codeB = serverB:Create(players.Add(2)) :: string
			t.expect(codeB).toBe(codeA) -- B's local view cannot know A's code
			local confirmed = serverB:ConfirmCodeAsync(codeB) :: string
			t.expect(confirmed).never.toBeNil()
			t.expect(confirmed).never.toBe(codeA)
			t.expect(serverB:GetLobby(confirmed)).never.toBeNil()
			t.expect(serverB:GetLobby(codeA)).toBeNil()
			t.expect(serverA:GetLobby(codeA)).never.toBeNil()
			serverB:Close(players.Find(2) :: Player)
			t.expect(serverB:ConfirmCodeAsync(confirmed)).toBeNil()
		end)

		t.it("fails closed when MemoryStore is down", function()
			local store = MockMemoryStore.new()
			store:SetFailureHook(function(): string?
				return "down"
			end)
			local registry = CodeRegistry.newMemoryStore({ Store = store, JobId = "A", PlaceId = 1, Ttl = 100, Log = SocialFakes.silentLog() })
			t.expect(registry:ConfirmAsync("BCEFG")).toBe(false)
			t.expect(registry:LookupAsync("BCEFG")).toBeNil()
		end)
	end)

	t.describe("reconnect records", function()
		t.it("remembers, finds and forgets a player's match", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			local registry = MatchReconnect.new({ Store = store, Ttl = 60 })
			local info = { MatchId = "M1", PlaceId = 42, AccessCode = "code" }
			t.expect(registry:RememberAsync({ 1, 2 }, info)).toBe(true)
			t.expect(registry:LookupAsync(2)).toEqual(info)
			registry:ForgetAsync({ 2 })
			t.expect(registry:LookupAsync(2)).toBeNil()
			clock.Advance(61)
			t.expect(registry:LookupAsync(1)).toBeNil()
		end)
	end)
end
