--!strict
-- Audit/Server (audit 2026-11-14, round 8: Regions; ROUND8.md A3, the plan's "Regions" row): region-first matching behind
-- QueueConfig.Matchmaking.RegionFirst (default false = today). On: a search carries its leader's region bucket (QueueCore
-- RegionOf; QueueService looks each country up once in the background), MatchFormer.Form forms one region at a time until
-- the oldest search has waited RegionWidenAfter, then any region; an unknown region fits any group; both pools carry the
-- region and the MemoryStore pool drops a malformed one. Fake regions and clocks; the live two-region test is the user's.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Services = ServerScriptService.Server.Services
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local MatchFormer = require(Services.MatchmakingService.MatchFormer)
local LocalQueuePool = require(Services.QueueService.LocalQueuePool)
local MemoryStoreQueuePool = require(Services.QueueService.MemoryStoreQueuePool)
local QueueCore = require(Services.QueueService.QueueCore)
local QueueTypes = require(Services.QueueService.QueueTypes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Parent.Social.Fakes.SocialFakes)

type QueueEntry = QueueTypes.QueueEntry

local SETTINGS = QueueConfig.Matchmaking
local NOW = 1000
local RULES: MatchFormer.RegionRules = { WidenAfter = 6 }

-- a playlist like `base` with `changes` (the live ones are frozen; the clone is not)
local function variant(base: any, changes: { [string]: any }): any
	local copy = table.clone(base)
	for key, value in changes do
		copy[key] = value
	end
	copy.RealPlayerWait = nil -- no wait for a real opponent: the region rules alone decide
	copy.MaxHumans = nil
	return copy
end

-- 1v1: two humans start at once (humans only for 20 s)
local DUEL = variant(QueueConfig.Playlists.Duels1v1, {
	SearchExpansion = { { After = 0, MinHumansFraction = 1 }, { After = 20, MinHumansFraction = 0 } },
	BotFill = true,
})
-- free-for-all for 8 that starts with any 2 humans
local FFA = variant(QueueConfig.Playlists.QuickFreeForAll, {
	SearchExpansion = { { After = 0, MinHumansFraction = 0.25 } },
	BotFill = true,
	MaxPlayers = 8,
	MaxPartySize = 4,
})

local function entry(id: string, userId: number, enqueuedAt: number, region: string?): QueueEntry
	return {
		EntryId = id,
		QueueId = "Test",
		PartyId = nil,
		LeaderUserId = userId,
		UserIds = { userId },
		EnqueuedAt = enqueuedAt,
		SourceJobId = nil,
		Region = region,
	}
end

-- the plan's EntryIds, sorted ({} for no plan)
local function ids(plan: MatchFormer.Plan?): { string }
	local list: { string } = {}
	if plan ~= nil then
		for _, chosen in plan.Entries do
			table.insert(list, chosen.EntryId)
		end
		table.sort(list)
	end
	return list
end

local function sourceOf(instance: Instance): string?
	local ok, source = pcall(function(): any
		return (instance :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil
end

-- a QueueCore on fakes (no parties unless `parties`), with `regionOf` as its RegionOf
local function queueWith(regionOf: ((userId: number) -> string?)?, parties: any?): (QueueCore.QueueCore, QueueTypes.QueuePool, SocialFakes.PlayerDirectory)
	local players = SocialFakes.players()
	for userId = 1, 4 do
		players.Add(userId)
	end
	local clock = SocialFakes.clock()
	local statuses = SocialFakes.recorder()
	local pool = LocalQueuePool.new()
	local queue = QueueCore.new({
		Now = clock.Now,
		FindPlayer = players.Find,
		Publish = statuses.Publish,
		Parties = parties or {
			GetPartyIdOf = function(_userId: number): string?
				return nil
			end,
			GetLeaderUserId = function(_partyId: string): number?
				return nil
			end,
			GetMemberUserIds = function(_partyId: string): { number }?
				return nil
			end,
			AreAllReady = function(_partyId: string): boolean
				return true
			end,
		},
		Pool = pool,
		RequireReadyToQueue = false,
		Report = statuses.Report,
		Log = SocialFakes.silentLog(),
		RegionOf = regionOf,
	})
	return queue, pool, players
end

return function(t: TestKit.Context)
	t.describe("region-first matching (the plan's Regions row)", function()
		t.it("is off today; the wait comes before RealPlayerWait; every country is in one bucket; the pass wires it", function()
			t.expect(SETTINGS.RegionFirst).toBe(false)
			t.expect(SETTINGS.RegionWidenAfter > 0 and SETTINGS.RegionWidenAfter < SETTINGS.RealPlayerWait).toBe(true)
			local seen: { [string]: string } = {}
			local problems: { string } = {}
			for region, codes in SETTINGS.RegionCountries do
				if not QueueCore.IsRegion(region) then
					table.insert(problems, "bucket " .. tostring(region))
				end
				for code in string.gmatch(codes, "%S+") do
					if #code ~= 2 or string.match(code, "^%u%u$") == nil or seen[code] ~= nil then
						table.insert(problems, code)
					end
					seen[code] = region
				end
			end
			t.expect(problems).toEqual({})
			t.expect(QueueCore.RegionForCountry("US")).toBe("NA")
			t.expect(QueueCore.RegionForCountry("br")).toBe("SA")
			t.expect(QueueCore.RegionForCountry("DE")).toBe("EU")
			t.expect(QueueCore.RegionForCountry("JP")).toBe("AS")
			t.expect(QueueCore.RegionForCountry("AU")).toBe("OC")
			local unknowns: { any } = { "ZZ", "USA", "", 12, true }
			for _, unknown in unknowns do
				t.expect(QueueCore.RegionForCountry(unknown)).toBeNil()
			end
			t.expect(QueueCore.RegionForCountry(nil)).toBeNil()
			t.expect(QueueCore.RegionForCountry("FR", { EU = "FR DE" })).toBe("EU")
			t.expect(QueueCore.RegionForCountry("US", { EU = "FR DE" })).toBeNil()
			local matchmaking = Services:FindFirstChild("MatchmakingService")
			local source = if matchmaking ~= nil then sourceOf(matchmaking) else nil
			if source ~= nil then -- readable from Edit-mode runs only
				t.expect(string.find(source, "MatchFormer.Form(candidate.Playlist, entries, now, regionRules())", 1, true) ~= nil).toBe(true)
				t.expect(string.find(source, "if settings.RegionFirst ~= true then", 1, true) ~= nil).toBe(true)
			end
			local queueService = Services:FindFirstChild("QueueService")
			local wiring = if queueService ~= nil then sourceOf(queueService) else nil
			if wiring ~= nil then
				t.expect(string.find(wiring, "local REGION_FIRST = QueueConfig.Matchmaking.RegionFirst == true", 1, true) ~= nil).toBe(true)
			end
		end)

		t.it("off (no rules): regions are ignored, the same match as without any region", function()
			local mixed = { entry("A", 1, NOW, "NA"), entry("B", 2, NOW + 0.1, "EU") }
			local plain = { entry("A", 1, NOW, nil), entry("B", 2, NOW + 0.1, nil) }
			t.expect(ids(MatchFormer.Form(DUEL, mixed, NOW + 1))).toEqual({ "A", "B" })
			t.expect(ids(MatchFormer.Form(DUEL, mixed, NOW + 1, nil))).toEqual(ids(MatchFormer.Form(DUEL, plain, NOW + 1)))
			local four = { entry("A", 1, NOW, "NA"), entry("B", 2, NOW + 0.1, "EU"), entry("C", 3, NOW + 0.2, "NA"), entry("D", 4, NOW + 0.3, "AS") }
			t.expect(ids(MatchFormer.Form(FFA, four, NOW + 1))).toEqual({ "A", "B", "C", "D" })
		end)

		t.it("on: two regions do not meet before RegionWidenAfter, and do from then on", function()
			local list = { entry("A", 1, NOW, "NA"), entry("B", 2, NOW + 0.1, "EU") }
			t.expect(MatchFormer.Form(DUEL, list, NOW + 1, RULES)).toBeNil()
			t.expect(MatchFormer.Form(DUEL, list, NOW + 5.9, RULES)).toBeNil()
			t.expect(ids(MatchFormer.Form(DUEL, list, NOW + 6, RULES))).toEqual({ "A", "B" })
		end)

		t.it("on: the same region meets at once, the oldest search's region first; another region forms while it waits", function()
			local list = { entry("A", 1, NOW, "NA"), entry("B", 2, NOW + 0.1, "EU"), entry("C", 3, NOW + 0.2, "NA"), entry("D", 4, NOW + 0.3, "EU") }
			t.expect(ids(MatchFormer.Form(DUEL, list, NOW + 1, RULES))).toEqual({ "A", "C" })
			t.expect(ids(MatchFormer.Form(DUEL, list, NOW + 1))).toEqual({ "A", "B" }) -- today: the two oldest
			local waiting = { entry("A", 1, NOW, "NA"), entry("B", 2, NOW + 0.1, "EU"), entry("C", 3, NOW + 0.2, "EU") }
			t.expect(ids(MatchFormer.Form(DUEL, waiting, NOW + 1, RULES))).toEqual({ "B", "C" })
		end)

		t.it("on: an unknown region fits any group; a group without one keeps to the first region it selects", function()
			t.expect(ids(MatchFormer.Form(DUEL, { entry("A", 1, NOW, nil), entry("B", 2, NOW + 0.1, "EU") }, NOW + 1, RULES))).toEqual({ "A", "B" })
			t.expect(ids(MatchFormer.Form(DUEL, { entry("A", 1, NOW, "NA"), entry("B", 2, NOW + 0.1, nil) }, NOW + 1, RULES))).toEqual({ "A", "B" })
			local list = {
				entry("A", 1, NOW, nil),
				entry("B", 2, NOW + 0.1, "NA"),
				entry("C", 3, NOW + 0.2, "EU"),
				entry("D", 4, NOW + 0.3, "NA"),
				entry("E", 5, NOW + 0.4, nil),
			}
			t.expect(ids(MatchFormer.Form(FFA, list, NOW + 1, RULES))).toEqual({ "A", "B", "D", "E" })
			t.expect(ids(MatchFormer.Form(FFA, list, NOW + 6, RULES))).toEqual({ "A", "B", "C", "D", "E" })
		end)

		t.it("QueueCore: a search carries its leader's region from RegionOf; a bad answer is none; without RegionOf none (today)", function()
			local queue, pool, players = queueWith(function(userId: number): string?
				if userId == 1 then
					return "EU"
				elseif userId == 2 then
					return "na" -- not a bucket code
				elseif userId == 3 then
					error("lookup failed")
				end
				return nil
			end)
			t.expect((queue:Join(players.Find(1) :: Player, "QuickTurfWar"))).toBe(true)
			t.expect((queue:GetEntryOf(1) :: QueueEntry).Region).toBe("EU")
			t.expect((pool:Snapshot("QuickTurfWar", 10)[1] :: QueueEntry).Region).toBe("EU") -- the local pool keeps it
			for userId = 2, 4 do
				t.expect((queue:Join(players.Find(userId) :: Player, "QuickTurfWar"))).toBe(true)
				t.expect((queue:GetEntryOf(userId) :: QueueEntry).Region).toBeNil()
			end
			local plainQueue, _, plainPlayers = queueWith(nil)
			t.expect((plainQueue:Join(plainPlayers.Find(1) :: Player, "QuickTurfWar"))).toBe(true)
			t.expect((plainQueue:GetEntryOf(1) :: QueueEntry).Region).toBeNil()
			-- a party's search carries its leader's region (1 leads 2)
			local parties = {
				GetPartyIdOf = function(userId: number): string?
					return if userId == 1 or userId == 2 then "P1" else nil
				end,
				GetLeaderUserId = function(_partyId: string): number?
					return 1
				end,
				GetMemberUserIds = function(_partyId: string): { number }?
					return { 1, 2 }
				end,
				AreAllReady = function(_partyId: string): boolean
					return true
				end,
			}
			local partyQueue, _, partyPlayers = queueWith(function(userId: number): string?
				return if userId == 1 then "OC" else "AS"
			end, parties)
			t.expect((partyQueue:Join(partyPlayers.Find(1) :: Player, "QuickTurfWar"))).toBe(true)
			local partyEntry = partyQueue:GetEntryOf(2) :: QueueEntry
			t.expect(#partyEntry.UserIds).toBe(2)
			t.expect(partyEntry.Region).toBe("OC")
		end)

		t.it("the MemoryStore pool keeps a region and drops a malformed one (the search still counts, with no region)", function()
			local function stored(region: any): any
				return { Entry = { EntryId = "S:1:1", QueueId = "Test", LeaderUserId = 1, UserIds = { 1 }, EnqueuedAt = NOW, Region = region } }
			end
			t.expect((MemoryStoreQueuePool.parseEntry(stored("EU")) :: QueueEntry).Region).toBe("EU")
			t.expect((MemoryStoreQueuePool.parseEntry(stored(nil)) :: QueueEntry).Region).toBeNil()
			local bads: { any } = { 7, "eu", "N A", "TOOLONGREGION", "", true, { "EU" } }
			for _, bad in bads do
				local parsed = MemoryStoreQueuePool.parseEntry(stored(bad))
				t.expect(parsed ~= nil).toBe(true)
				t.expect((parsed :: QueueEntry).Region).toBeNil()
			end
			local clock = SocialFakes.clock()
			local pool = MemoryStoreQueuePool.new({
				Store = MockMemoryStore.new(clock.Now),
				JobId = "job-1",
				Now = clock.Now,
				EntryTtl = 60,
				LeaseDuration = 10,
				TicketTtl = 120,
				RetryDelay = 0,
				Log = SocialFakes.silentLog(),
			})
			t.expect((pool:Publish(entry("S:1:1", 1, NOW, "AS")))).toBe(true)
			t.expect((pool:Publish(entry("S:2:1", 2, NOW + 1, nil)))).toBe(true)
			local snapshot = pool:Snapshot("Test", 10)
			t.expect(#snapshot).toBe(2)
			t.expect(snapshot[1].Region).toBe("AS")
			t.expect(snapshot[2].Region).toBeNil()
		end)
	end)
end
