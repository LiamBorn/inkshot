"""Step 5 spec edits: python3 specs_s5.py (writes ../after/specs/*.s5.lua or the canonical names for first edits)."""
import os

HERE = os.path.dirname(os.path.abspath(__file__))


def edit(src, out, pairs):
    s = open(os.path.join(HERE, src), encoding="utf-8").read()
    for old, new in pairs:
        n = s.count(old)
        assert n == 1, (src, n, old[:100])
        s = s.replace(old, new)
    open(os.path.join(HERE, out), "w", encoding="utf-8").write(s)
    data = s.encode()
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    print(len(data), h, out)


# ---------------------------------------------------------------- Social/MemoryStore
edit("../before/specs/Social.MemoryStore.spec.lua", "../after/specs/Social.MemoryStore.spec.lua", [
    (
        """-- global lobby code uniqueness and reconnect records.
""",
        """-- global lobby code uniqueness and reconnect records.
-- (matchmaking 2026-10-20, BACKEND C7 / C8 / D4) + the mock's exclusive range bounds, tickets keyed by the player's
-- lobby server and read in one call, lease release, and the entries' re-arm (Refresh).
""",
    ),
    (
        """	t.describe("MemoryStoreQueuePool (two lobby servers)", function()
""",
        """	-- (matchmaking 2026-10-20)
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
""",
    ),
])

# ---------------------------------------------------------------- Social/QueueCore
edit("../before/specs/Social.QueueCore.spec.lua", "../after/specs/Social.QueueCore.spec.lua", [
    (
        """		t.it("shows Joining for teleports", function()
			local s = setup()
			s.Queue:Join(p(s, 1), "QuickTurfWar")
			local entry = s.Queue:GetEntryOf(1) :: QueueTypes.QueueEntry
			s.Queue:MarkFound({ entry.EntryId }, { MatchId = "M1", Teleporting = true })
			t.expect(state(s, 1)).toBe("Joining")
		end)""",
        """		-- (matchmaking 2026-10-20, BACKEND D3) Found (MATCH FOUND!) until the server calls the teleport, then Joining
		t.it("shows Found for a teleporting match until SetJoining, then Joining for the hold", function()
			local s = setup()
			s.Queue:Join(p(s, 1), "QuickTurfWar")
			local entry = s.Queue:GetEntryOf(1) :: QueueTypes.QueueEntry
			s.Queue:MarkFound({ entry.EntryId }, { MatchId = "M1", Teleporting = true, Hold = 33 })
			t.expect(state(s, 1)).toBe("Found")
			s.Clock.Advance(3)
			s.Queue:Sweep()
			t.expect(state(s, 1)).toBe("Found") -- the hold, not FoundHold
			s.Queue:SetJoining({ 1 }, 30)
			t.expect(state(s, 1)).toBe("Joining")
			t.expect(s.Statuses.Last(1).QueueId).toBe("QuickTurfWar")
			s.Queue:SetJoining({ 1 }, 30, "TeleportRetry")
			t.expect(s.Statuses.Last(1).Reason).toBe("TeleportRetry")
			s.Clock.Advance(29)
			s.Queue:Sweep()
			t.expect(state(s, 1)).toBe("Joining")
			s.Clock.Advance(1)
			s.Queue:Sweep()
			t.expect(state(s, 1)).toBe("Idle")
		end)

		t.it("a failed teleport searches again with the original start and says why", function()
			local s = setup()
			s.Queue:Join(p(s, 1), "QuickTurfWar")
			local entry = s.Queue:GetEntryOf(1) :: QueueTypes.QueueEntry
			local started = entry.EnqueuedAt
			s.Queue:MarkFound({ entry.EntryId }, { MatchId = "M1", Teleporting = true, Hold = 33 })
			t.expect((s.Queue:GetFound(1) :: any).EnqueuedAt).toBe(started)
			s.Clock.Advance(8)
			t.expect((s.Queue:Join(p(s, 1), "QuickTurfWar", { EnqueuedAt = started, Reason = "TeleportFailed" }))).toBe(true)
			local status = s.Statuses.Last(1)
			t.expect(status.State).toBe("Searching")
			t.expect(status.SearchStartedAt).toBe(started)
			t.expect(status.Reason).toBe("TeleportFailed")
			t.expect(s.Queue:GetFound(1)).toBeNil()
			t.expect(s.Pool:Snapshot("QuickTurfWar", 10)[1].EnqueuedAt).toBe(started)
		end)

		t.it("ClearFound ends a found record at once with the reason", function()
			local s = setup()
			s.Queue:Join(p(s, 1), "QuickTurfWar")
			local entry = s.Queue:GetEntryOf(1) :: QueueTypes.QueueEntry
			s.Queue:MarkFound({ entry.EntryId }, { MatchId = "M1", Teleporting = true, Hold = 33 })
			s.Queue:ClearFound(1, "TeleportFailed")
			t.expect(state(s, 1)).toBe("Idle")
			t.expect(s.Statuses.Last(1).Reason).toBe("TeleportFailed")
		end)""",
    ),
])

# ---------------------------------------------------------------- Social/Teleport (the end-to-end flow: D4 tickets)
edit("../after/specs/Social.Teleport.spec.lua", "../after/specs/Social.Teleport.spec.s5.lua", [
    (
        """			for _, userId in plan.UserIds do
				serverA.Pool:PostTicket(userId, {
					MatchId = "M9",
					QueueId = "Duels2v2",
					ModeId = matchSettings.ModeId,
					MapId = matchSettings.MapId,
					PlaceId = launched.PlaceId :: number,
					AccessCode = launched.AccessCode :: string,
					TeamId = plan.Assignments[userId],
					CreatedAt = clock.Now(),
				})
			end
			serverA.Pool:Remove("Duels2v2", plan.EntryIds)

			-- Each server polls tickets for its own searching players and teleports them.
			for _, lobbyServer in { serverA, serverB } do
				local group: { Player } = {}
				local entryIds: { string } = {}
				for _, userId in lobbyServer.Users do
					local searching = lobbyServer.Core:GetEntryOf(userId)
					if searching then
						local ticket = lobbyServer.Pool:TakeTicket(userId)
						if ticket then
							table.insert(group, players.Find(userId) :: Player)
							table.insert(entryIds, searching.EntryId)
							t.expect(ticket.AccessCode).toBe(launched.AccessCode)
						end
					end
				end""",
        """			-- (matchmaking 2026-10-20, D4) each ticket is addressed to its player's lobby server (the entry's SourceJobId)
			for _, planEntry in plan.Entries do
				for _, userId in planEntry.UserIds do
					serverA.Pool:PostTicket(userId, {
						MatchId = "M9",
						QueueId = "Duels2v2",
						ModeId = matchSettings.ModeId,
						MapId = matchSettings.MapId,
						PlaceId = launched.PlaceId :: number,
						AccessCode = launched.AccessCode :: string,
						TeamId = plan.Assignments[userId],
						CreatedAt = clock.Now(),
						TeamSize = matchSettings.TeamSize,
					}, planEntry.SourceJobId)
				end
			end
			serverA.Pool:Remove("Duels2v2", plan.EntryIds)

			-- Each server reads all of its tickets in one call and teleports its own searching players.
			for index, lobbyServer in { serverA, serverB } do
				local group: { Player } = {}
				local entryIds: { string } = {}
				local tickets = lobbyServer.Pool:TakeTickets(if index == 1 then "A" else "B")
				for _, userId in lobbyServer.Users do
					local searching = lobbyServer.Core:GetEntryOf(userId)
					local ticket = tickets[userId]
					if searching and ticket then
						table.insert(group, players.Find(userId) :: Player)
						table.insert(entryIds, searching.EntryId)
						t.expect(ticket.AccessCode).toBe(launched.AccessCode)
						t.expect(ticket.TeamSize).toBe(2)
					end
				end""",
    ),
])

# ---------------------------------------------------------------- Social/Solo: launched alone
edit("../after/specs/Social.Solo.spec.lua", "../after/specs/Social.Solo.spec.s5.lua", [
    (
        """local MatchFormer = require(Services.MatchmakingService.MatchFormer)
""",
        """local MatchFormer = require(Services.MatchmakingService.MatchFormer)
local Launcher = require(Services.MatchmakingService.Launcher)
local MatchPlaceReceiver = require(Services.MatchmakingService.MatchPlaceReceiver)
local TeleportAdapter = require(Services.MatchmakingService.TeleportAdapter)
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
""",
    ),
    (
        """		t.it("refuses a party (a solo match is one human vs bots)", function()""",
        """		t.it("launches alone: one human plus a bot seat, a reserved server whose record names the playlist", function()
			local s = setup()
			s.Queue:Join(p(s, 1), SOLO)
			s.Queue:Join(p(s, 2), SOLO)
			local playlist = QueueConfig.Playlists[SOLO]
			local entry = s.Queue:GetEntryOf(1) :: QueueTypes.QueueEntry
			-- the solo pass forms each search on its own: two solo players are never put together
			local plan = MatchFormer.Form(playlist, { entry }, s.Clock.Now()) :: MatchFormer.Plan
			t.expect(plan).never.toBeNil()
			t.expect(plan.UserIds).toEqual({ 1 })
			t.expect(plan.BotSlots).toBe(1)
			local settings = MatchFormer.BuildSettings(plan, "TidewaterPlaza", playlist, "Day")
			t.expect(settings.TeamSize).toBe(1)
			local store = MockMemoryStore.new(s.Clock.Now)
			local adapter = TeleportAdapter.mock()
			local launcher = Launcher.reservedServer({
				Teleport = adapter,
				Store = store,
				MatchPlaceId = 777,
				RecordTtl = 300,
				Now = s.Clock.Now,
				Log = SocialFakes.silentLog(),
			})
			local ok, result = launcher:Launch({
				Kind = "Solo",
				MatchId = "SOLO-1",
				Settings = settings,
				UserIds = { 1 },
				Players = { p(s, 1) },
				QueueId = SOLO,
				Seats = plan.MaxPlayers,
			})
			t.expect(ok).toBe(true)
			local launched = result :: Launcher.LaunchResult
			t.expect(launched.Teleporting).toBe(true)
			t.expect(#adapter.Teleports).toBe(0) -- MatchmakingService teleports it (Found -> TeleportDelay -> Joining)
			local record = MatchPlaceReceiver.parseRecord(
				(store:GetSortedMap(Launcher.MATCH_RECORDS_MAP):GetAsync(launched.PrivateServerId :: string))
			) :: MatchPlaceReceiver.MatchRecord
			t.expect(record.UserIds).toEqual({ 1 })
			t.expect(record.QueueId).toBe(SOLO)
			t.expect(record.Seats).toBe(2)
			t.expect(record.Settings.TeamSize).toBe(1)
			t.expect(record.Settings.Source).toBeNil() -- "Queue": rewards as any queue match (DC8)
		end)

		t.it("refuses a party (a solo match is one human vs bots)", function()""",
    ),
])

# ---------------------------------------------------------------- Data/SessionLock: the fast window (DC1)
edit("../before/specs/Data.SessionLock.spec.lua", "../after/specs/Data.SessionLock.spec.lua", [
    (
        """-- during a load, shutdown, future/corrupt records. Two ProfileManagers sharing one MockDataStore
-- play two servers (Chat 20).""",
        """-- during a load, shutdown, future/corrupt records. Two ProfileManagers sharing one MockDataStore
-- play two servers (Chat 20). (matchmaking 2026-10-20, DC1) + the fast retries of the first seconds of a wait (a
-- player arriving from another server of the place); the older timing cases opt out with LockRetryFastFor = 0.""",
    ),
    (
        """			local config = { LockWaitMax = 10, LockRetryInterval = 5, SessionLockTimeout = 180 }""",
        """			local config = { LockWaitMax = 10, LockRetryInterval = 5, SessionLockTimeout = 180, LockRetryFastFor = 0 }""",
    ),
    (
        """			local config = { LockWaitMax = 5, LockRetryInterval = 5 }""",
        """			local config = { LockWaitMax = 5, LockRetryInterval = 5, LockRetryFastFor = 0 }""",
    ),
    (
        """		t.it("steals a stale lock (dead server) immediately", function()""",
        """		-- (matchmaking 2026-10-20, DC1)
		t.it("retries a live lock every LockRetryFast s at first, then every LockRetryInterval", function()
			local store = MockDataStore.new("Shared")
			local config = {
				LockWaitMax = 12,
				LockRetryInterval = 5,
				LockRetryFast = 1,
				LockRetryFastFor = 3,
				SessionLockTimeout = 180,
			}
			local serverA = Support.harness({ Store = store, JobId = "job-A", Clock = Support.fakeClock(START), Config = config })
			local serverB = Support.harness({ Store = store, JobId = "job-B", Clock = Support.fakeClock(START), Config = config })
			Support.load(serverA, 24)
			Support.load(serverB, 24)
			t.expect(serverB.Clock.Waits).toEqual({ 1, 1, 1, 5, 5 })
			t.expect(hasLine(serverB.Logs, "stealing the lock")).toBe(true)
			t.expect(Support.config(nil).LockRetryFast).toBe(1) -- the live values
			t.expect(Support.config(nil).LockRetryFastFor).toBe(10)
		end)

		t.it("steals a stale lock (dead server) immediately", function()""",
    ),
])
