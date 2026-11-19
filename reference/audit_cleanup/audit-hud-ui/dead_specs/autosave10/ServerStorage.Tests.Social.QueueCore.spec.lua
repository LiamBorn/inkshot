--!strict
-- QueueCore (Chat 21): join/leave per playlist, party rules and sizes, eligibility, party changes,
-- disconnects, Found/timeout/status, payload validation. Uses the real PartyCore and LocalQueuePool.

local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local PartyCore = require(Services.PartyService.PartyCore)
local LocalQueuePool = require(Services.QueueService.LocalQueuePool)
local QueueCore = require(Services.QueueService.QueueCore)
local QueueTypes = require(Services.QueueService.QueueTypes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Fakes.SocialFakes)

type Setup = {
	Queue: QueueCore.QueueCore,
	Parties: PartyCore.PartyCore,
	Pool: QueueTypes.QueuePool,
	Players: SocialFakes.PlayerDirectory,
	Clock: SocialFakes.Clock,
	Statuses: SocialFakes.Recorder,
	Changed: { string },
}

type Options = { RequireReady: boolean?, Pool: QueueTypes.QueuePool? }

local SETTINGS = { MaxSearchTime = 100, StatusRefreshInterval = 5, EntryTtl = 1200 }

local function setup(options: Options?): Setup
	local players = SocialFakes.players()
	for userId = 1, 8 do
		players.Add(userId)
	end
	local clock = SocialFakes.clock()
	local statuses = SocialFakes.recorder()
	local partyUpdates = SocialFakes.recorder()
	local changed: { string } = {}
	local queue: QueueCore.QueueCore? = nil
	local parties = PartyCore.new({
		Now = clock.Now,
		FindPlayer = players.Find,
		Publish = partyUpdates.Publish,
		Changed = function(partyId: string)
			if queue then
				queue:OnPartyChanged(partyId)
			end
		end,
	})
	local pool = if options and options.Pool then options.Pool else LocalQueuePool.new()
	local requireReady = true
	if options and options.RequireReady ~= nil then
		requireReady = options.RequireReady :: boolean
	end
	local core = QueueCore.new({
		Now = clock.Now,
		FindPlayer = players.Find,
		Publish = statuses.Publish,
		Parties = {
			GetPartyIdOf = function(userId: number): string?
				return parties:GetPartyIdOf(userId)
			end,
			GetLeaderUserId = function(partyId: string): number?
				return parties:GetLeaderUserId(partyId)
			end,
			GetMemberUserIds = function(partyId: string): { number }?
				return parties:GetMemberUserIds(partyId)
			end,
			AreAllReady = function(partyId: string): boolean
				return parties:AreAllReady(partyId)
			end,
		},
		Pool = pool,
		Settings = SETTINGS :: any,
		RequireReadyToQueue = requireReady,
		FoundHold = 3,
		Report = statuses.Report,
		Changed = function(queueId: string)
			table.insert(changed, queueId)
		end,
		Log = SocialFakes.silentLog(),
	})
	queue = core
	return {
		Queue = core,
		Parties = parties,
		Pool = pool,
		Players = players,
		Clock = clock,
		Statuses = statuses,
		Changed = changed,
	}
end

local function p(s: Setup, userId: number): Player
	return s.Players.Find(userId) :: Player
end

-- Party led by 1 with members 2..count; everyone ready.
local function readyParty(s: Setup, count: number): string
	s.Parties:Create(p(s, 1))
	for userId = 2, count do
		s.Parties:Invite(p(s, 1), userId)
		s.Clock.Advance(0.01)
		s.Parties:Accept(p(s, userId), nil, 1)
		s.Parties:SetReady(p(s, userId), true)
	end
	return s.Parties:GetPartyIdOf(1) :: string
end

local function state(s: Setup, userId: number): string?
	local status = s.Statuses.Last(userId)
	return if status then status.State else nil
end

return function(t: TestKit.Context)
	t.describe("join and leave", function()
		t.it("queues a solo player, publishes Searching and mirrors the entry into the pool", function()
			local s = setup()
			t.expect((s.Queue:Join(p(s, 1), "QuickTurfWar"))).toBe(true)
			local status = s.Statuses.Last(1)
			t.expect(status.State).toBe("Searching")
			t.expect(status.QueueId).toBe("QuickTurfWar")
			t.expect(status.SearchStartedAt).toBe(s.Clock.Now())
			local pooled = s.Pool:Snapshot("QuickTurfWar", 10)
			t.expect(#pooled).toBe(1)
			t.expect(pooled[1].UserIds).toEqual({ 1 })
			t.expect(s.Changed).toEqual({ "QuickTurfWar" })
		end)

		t.it("leave cancels the search and clears the pool", function()
			local s = setup()
			s.Queue:Join(p(s, 1), "QuickTurfWar")
			t.expect((s.Queue:Leave(p(s, 1)))).toBe(true)
			t.expect(state(s, 1)).toBe("Idle")
			t.expect(#s.Pool:Snapshot("QuickTurfWar", 10)).toBe(0)
			local ok, reason = s.Queue:Leave(p(s, 1))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotQueued")
		end)

		t.it("rejects unknown, non-queueable and malformed queue ids", function()
			local s = setup()
			local cases = { { "Nope", "UnknownQueue" }, { "Custom", "NotQueueable" }, { "bad id!", "InvalidQueue" }, { "", "InvalidQueue" } }
			for _, case in cases do
				local ok, reason = s.Queue:Join(p(s, 1), case[1])
				t.expect(ok).toBe(false)
				t.expect(reason).toBe(case[2])
			end
			t.expect(s.Queue:IsSearching(1)).toBe(false)
		end)

		t.it("refuses a duplicate join and replaces the search when switching playlists", function()
			local s = setup()
			s.Queue:Join(p(s, 1), "QuickTurfWar")
			local ok, reason = s.Queue:Join(p(s, 1), "QuickTurfWar")
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("AlreadyQueued")
			t.expect((s.Queue:Join(p(s, 1), "Duels1v1"))).toBe(true)
			t.expect((s.Queue:GetEntryOf(1) :: QueueTypes.QueueEntry).QueueId).toBe("Duels1v1")
			t.expect(#s.Pool:Snapshot("QuickTurfWar", 10)).toBe(0)
			t.expect(#s.Pool:Snapshot("Duels1v1", 10)).toBe(1)
		end)

		t.it("honours the playlist availability check", function()
			local s = setup()
			s.Queue:SetPlaylistAvailability(function(playlist): (boolean, string?)
				if playlist.Id == "QuickGunGame" then
					return false, "ModeUnavailable"
				end
				return true, nil
			end)
			local ok, reason = s.Queue:Join(p(s, 1), "QuickGunGame")
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("ModeUnavailable")
			t.expect((s.Queue:Join(p(s, 1), "QuickTurfWar"))).toBe(true)
		end)

		-- Chat 28 (handoff 22 §7): a playlist-aware join filter refuses before the search starts.
		t.it("a join filter refuses before anything changes and sees the playlist and the whole group", function()
			local s = setup()
			t.expect((s.Queue:Join(p(s, 1), "QuickTurfWar"))).toBe(true)
			local seen: { any } = {}
			s.Queue:SetJoinFilter(function(player: Player, playlist: any, userIds: { number }): (boolean, string?)
				table.insert(seen, { UserId = player.UserId, QueueId = playlist.Id, Group = userIds })
				if playlist.Id == "Duels1v1" then
					return false, "RankedPenalty"
				end
				return true, nil
			end)
			local changedBefore = #s.Changed
			local ok, reason = s.Queue:HandleJoin(p(s, 1), { QueueId = "Duels1v1" })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("RankedPenalty")
			t.expect(seen[1]).toEqual({ UserId = 1, QueueId = "Duels1v1", Group = { 1 } })
			t.expect(s.Statuses.Last(1).Reason).toBe("RankedPenalty")
			-- the running search is untouched and nothing reached the pool
			t.expect((s.Queue:GetEntryOf(1) :: QueueTypes.QueueEntry).QueueId).toBe("QuickTurfWar")
			t.expect(#s.Pool:Snapshot("Duels1v1", 10)).toBe(0)
			t.expect(#s.Changed).toBe(changedBefore)

			-- a party is checked as one group, leader first
			local party = setup()
			readyParty(party, 2)
			local group: { number }? = nil
			party.Queue:SetJoinFilter(function(_player: Player, _playlist: any, userIds: { number }): (boolean, string?)
				group = userIds
				return true, nil
			end)
			t.expect((party.Queue:Join(p(party, 1), "QuickTurfWar"))).toBe(true)
			t.expect(group).toEqual({ 1, 2 })
		end)

		t.it("a failing join filter refuses the search (fail closed); nil clears the filter", function()
			local s = setup()
			s.Queue:SetJoinFilter(function(): (boolean, string?)
				error("boom")
			end)
			local ok, reason = s.Queue:Join(p(s, 1), "QuickTurfWar")
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("JoinCheckFailed")
			t.expect(s.Queue:IsSearching(1)).toBe(false)
			s.Queue:SetJoinFilter(nil)
			t.expect((s.Queue:Join(p(s, 1), "QuickTurfWar"))).toBe(true)
		end)
	end)

	t.describe("parties", function()
		t.it("the leader queues the whole party once every member is ready", function()
			local s = setup()
			s.Parties:Create(p(s, 1))
			for userId = 2, 3 do
				s.Parties:Invite(p(s, 1), userId)
				s.Parties:Accept(p(s, userId), nil, 1)
			end
			local ok, reason = s.Queue:Join(p(s, 1), "QuickTurfWar")
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("PartyNotReady")
			s.Parties:SetReady(p(s, 2), true)
			s.Parties:SetReady(p(s, 3), true)
			t.expect((s.Queue:Join(p(s, 1), "QuickTurfWar"))).toBe(true)
			local entry = s.Queue:GetEntryOf(3) :: QueueTypes.QueueEntry
			t.expect(entry.UserIds).toEqual({ 1, 2, 3 })
			t.expect(entry.PartyId).toBe(s.Parties:GetPartyIdOf(1))
			for userId = 1, 3 do
				t.expect(state(s, userId)).toBe("Searching")
			end
		end)

		t.it("does not require ready when configured off", function()
			local s = setup({ RequireReady = false })
			s.Parties:Create(p(s, 1))
			s.Parties:Invite(p(s, 1), 2)
			s.Parties:Accept(p(s, 2), nil, 1)
			t.expect((s.Queue:Join(p(s, 1), "QuickTurfWar"))).toBe(true)
		end)

		t.it("members cannot queue their party", function()
			local s = setup()
			readyParty(s, 2)
			local ok, reason = s.Queue:Join(p(s, 2), "QuickTurfWar")
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotLeader")
		end)

		t.it("applies each playlist's party size", function()
			local s = setup()
			readyParty(s, 2)
			local ok, reason = s.Queue:Join(p(s, 1), "Duels1v1")
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("PartyTooLarge")
			t.expect((s.Queue:Join(p(s, 1), "Duels2v2"))).toBe(true)
			-- (2026-11-08, PartyUI D8) Free-for-all takes parties now (the same match, everyone for themselves)
			local ffa = setup()
			readyParty(ffa, 2)
			t.expect((ffa.Queue:Join(p(ffa, 1), "QuickFreeForAll"))).toBe(true)

			local s2 = setup()
			readyParty(s2, 3)
			ok, reason = s2.Queue:Join(p(s2, 1), "Duels2v2")
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("PartyTooLarge")
			t.expect((s2.Queue:Join(p(s2, 1), "QuickTurfWar"))).toBe(true)
		end)

		t.it("any member may cancel the party's search", function()
			local s = setup()
			readyParty(s, 3)
			s.Queue:Join(p(s, 1), "QuickTurfWar")
			t.expect((s.Queue:Leave(p(s, 2)))).toBe(true)
			for userId = 1, 3 do
				t.expect(state(s, userId)).toBe("Idle")
			end
		end)

		t.it("cancels the search when the party's members or leader change", function()
			local s = setup()
			readyParty(s, 3)
			s.Queue:Join(p(s, 1), "QuickTurfWar")
			s.Parties:Leave(p(s, 3))
			t.expect(s.Queue:IsSearching(1)).toBe(false)
			t.expect(state(s, 2)).toBe("Idle")

			local s2 = setup()
			readyParty(s2, 2)
			s2.Queue:Join(p(s2, 1), "QuickTurfWar")
			s2.Parties:Promote(p(s2, 1), 2)
			t.expect(s2.Queue:IsSearching(2)).toBe(false)
		end)

		t.it("a player joining a party loses their solo search", function()
			local s = setup()
			s.Queue:Join(p(s, 2), "QuickTurfWar")
			s.Parties:Invite(p(s, 1), 2)
			s.Parties:Accept(p(s, 2), nil, 1)
			t.expect(s.Queue:IsSearching(2)).toBe(false)
			t.expect(state(s, 2)).toBe("Idle")
		end)

		t.it("ready changes do not cancel a running search", function()
			local s = setup()
			local partyId = readyParty(s, 2)
			s.Queue:Join(p(s, 1), "QuickTurfWar")
			s.Parties:SetReady(p(s, 2), false)
			t.expect(s.Queue:IsSearching(2)).toBe(true)
			t.expect(s.Parties:AreAllReady(partyId)).toBe(false)
		end)
	end)

	t.describe("eligibility and disconnects", function()
		t.it("refuses players the eligibility check rejects, alone or in a party", function()
			local s = setup()
			s.Queue:SetEligibility(function(player: Player): (boolean, string?)
				if player.UserId == 2 then
					return false, "InCustomLobby"
				end
				return true, nil
			end)
			local ok, reason = s.Queue:Join(p(s, 2), "QuickTurfWar")
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("InCustomLobby")
			readyParty(s, 2)
			ok, reason = s.Queue:Join(p(s, 1), "QuickTurfWar")
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("InCustomLobby")
		end)

		t.it("refuses a party with a member who is not on the server", function()
			local s = setup()
			readyParty(s, 2)
			s.Players.Remove(2)
			local ok, reason = s.Queue:Join(p(s, 1), "QuickTurfWar")
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("MemberUnavailable")
		end)

		t.it("a disconnect cancels the whole group's search", function()
			local s = setup()
			readyParty(s, 3)
			s.Queue:Join(p(s, 1), "QuickTurfWar")
			s.Queue:RemoveUser(2)
			t.expect(s.Queue:IsSearching(1)).toBe(false)
			t.expect(s.Queue:IsSearching(3)).toBe(false)
			t.expect(#s.Pool:Snapshot("QuickTurfWar", 10)).toBe(0)
		end)

		t.it("cancels the search when the pool cannot store it", function()
			local failing = LocalQueuePool.new() :: any
			failing.Publish = function(): (boolean, string?)
				return false, "MemoryStore down"
			end
			local s = setup({ Pool = failing })
			s.Queue:Join(p(s, 1), "QuickTurfWar")
			t.expect(s.Queue:IsSearching(1)).toBe(false)
			t.expect(state(s, 1)).toBe("Idle")
		end)
	end)

	t.describe("found, timeouts and status", function()
		t.it("MarkFound stops the search and shows Found until the hold expires", function()
			local s = setup()
			s.Queue:Join(p(s, 1), "QuickTurfWar")
			local entry = s.Queue:GetEntryOf(1) :: QueueTypes.QueueEntry
			local removed = s.Queue:MarkFound({ entry.EntryId }, { MatchId = "M1", Teleporting = false })
			t.expect(#removed).toBe(1)
			t.expect(state(s, 1)).toBe("Found")
			t.expect(s.Statuses.Last(1).QueueId).toBe("QuickTurfWar")
			s.Clock.Advance(3)
			s.Queue:Sweep()
			t.expect(state(s, 1)).toBe("Idle")
		end)

		-- (matchmaking 2026-10-20, BACKEND D3) Found (MATCH FOUND!) until the server calls the teleport, then Joining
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
		end)

		t.it("times out searches after MaxSearchTime", function()
			local s = setup()
			s.Queue:Join(p(s, 1), "QuickTurfWar")
			s.Clock.Advance(SETTINGS.MaxSearchTime - 1)
			s.Queue:Sweep()
			t.expect(s.Queue:IsSearching(1)).toBe(true)
			s.Clock.Advance(1)
			s.Queue:Sweep()
			t.expect(s.Queue:IsSearching(1)).toBe(false)
			t.expect(state(s, 1)).toBe("Idle")
		end)

		t.it("reports the wait estimate and ignores broken estimators", function()
			local s = setup()
			s.Queue:SetWaitEstimator(function(): number?
				return 12
			end)
			s.Queue:Join(p(s, 1), "QuickTurfWar")
			t.expect(s.Statuses.Last(1).EstimatedWait).toBe(12)
			s.Queue:SetWaitEstimator(function(): number?
				error("boom")
			end)
			t.expect(s.Queue:BuildStatus(1).EstimatedWait).toBeNil()
			s.Queue:SetWaitEstimator(function(): number?
				return 0 / 0
			end)
			t.expect(s.Queue:BuildStatus(1).EstimatedWait).toBeNil()
		end)

		t.it("refreshes searching players' status periodically", function()
			local s = setup()
			s.Queue:Join(p(s, 1), "QuickTurfWar")
			local before = s.Statuses.Count(1)
			s.Clock.Advance(SETTINGS.StatusRefreshInterval)
			s.Queue:Sweep()
			t.expect(s.Statuses.Count(1)).toBe(before + 1)
		end)

		t.it("counts humans per playlist", function()
			local s = setup()
			readyParty(s, 3)
			s.Queue:Join(p(s, 1), "QuickTurfWar")
			s.Queue:Join(p(s, 5), "QuickTurfWar")
			t.expect(s.Queue:CountHumans("QuickTurfWar")).toBe(4)
			t.expect(#s.Queue:GetEntries("QuickTurfWar")).toBe(2)
		end)
	end)

	t.describe("client payloads", function()
		t.it("drops malformed join payloads and reports them", function()
			local s = setup()
			local bad: { any } = {
				"QuickTurfWar",
				{ QueueId = 5 },
				{ QueueId = string.rep("Q", 65) },
				{ QueueId = "QuickTurfWar", A = 1, B = 2, C = 3, D = 4 },
			}
			for _, payload in bad do
				t.expect((s.Queue:HandleJoin(p(s, 1), payload))).toBe(false)
			end
			t.expect(s.Queue:IsSearching(1)).toBe(false)
			t.expect(s.Statuses.ReportCount("Queue.Payload")).toBe(#bad)
			t.expect(state(s, 1)).toBe("Idle") -- resynced
		end)

		t.it("reports members trying to queue their party", function()
			local s = setup()
			readyParty(s, 2)
			t.expect((s.Queue:HandleJoin(p(s, 2), { QueueId = "QuickTurfWar" }))).toBe(false)
			t.expect(s.Statuses.ReportCount("Queue.NotLeader")).toBe(1)
		end)

		t.it("handles leave payloads", function()
			local s = setup()
			t.expect((s.Queue:HandleLeave(p(s, 1), 7))).toBe(false)
			t.expect(s.Statuses.ReportCount("Queue.Payload")).toBe(1)
			t.expect((s.Queue:HandleLeave(p(s, 1), {}))).toBe(false)
			t.expect(s.Statuses.ReportCount("Queue.Rejected")).toBe(1)
			t.expect((s.Queue:HandleJoin(p(s, 1), { QueueId = "QuickTurfWar" }))).toBe(true)
			t.expect((s.Queue:HandleLeave(p(s, 1), {}))).toBe(true)
		end)
	end)
end
