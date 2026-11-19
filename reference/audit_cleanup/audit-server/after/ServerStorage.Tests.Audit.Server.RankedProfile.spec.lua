--!strict
-- Audit/Server (2026-11-13) decision 6, server_match#2 + shared#38 (the proper fix): the profile-backed ranked record.
-- Profile schema v15 (Migrations v14ToV15, a version-only bump) adds Ranked (RankedService/RankedRecord), absent until the
-- first ranked match: reconcile keeps it absent without a repair, normalises a stored record and drops garbage; validate
-- accepts it absent or as a record RankedRecord.reconcile keeps; the owner view never carries it. RankedService/
-- RankedProfile: the store choice (with today's RankedConfig, UseDataStores off, it is the in-memory sandbox and live
-- servers refuse ranked), the "Profile" RankedStore backend over a fake DataService (the loaded profile's Ranked through
-- Update; it fails, never nil, when the profile is not loaded or not saveable here) and the ranked inbox in the profile
-- store (one entry per MatchId; claimed once with RankedRecord.applyMatch, whose MatchId check is kept; saved before the
-- entries are removed).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig) :: any
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) :: any
local Services = ServerScriptService.Server.Services
local DataConfig = require(Services.DataService.DataConfig) :: any
local Migrations = require(Services.DataService.Migrations) :: any
local MockDataStore = require(Services.DataService.MockDataStore) :: any
local ProfileSchema = require(Services.DataService.ProfileSchema) :: any
local QueueRules = require(Services.MatchmakingService.QueueRules) :: any
local RankedProfile = require(Services.RankedService.RankedProfile) :: any
local RankedStore = require(Services.RankedService.RankedStore) :: any
local RankedStoreNames = require(Services.RankedService.RankedStoreNames) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local NOW = 1790000000
local SEASON = 1
local ALICE: any = { Name = "Alice", UserId = 2001 } -- in this server
local BOB: any = { Name = "Bob", UserId = 3001 } -- on another server
local PLAYERS: { [number]: any } = { [2001] = ALICE }

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in value do
		copy[key] = deepCopy(child)
	end
	return copy
end

local function quietLog(): any
	local noop = function() end
	return { Debug = noop, Info = noop, Warn = noop, Error = noop }
end

-- ResultResolver's summary of one rated match (an abandon is a loss flagged Abandon).
local function summary(matchId: string, abandon: boolean?): any
	return {
		MatchId = matchId,
		ModeId = "TurfWar",
		Outcome = if abandon then "Loss" else "Win",
		OwnMean = 1500,
		OppMean = 1500,
		OppRd = 200,
		MarginFactor = 1,
		GainFactor = 1,
		LossFactor = 1,
		Abandon = abandon == true,
	}
end

local function entry(matchId: string, abandon: boolean?): any
	return { At = NOW, Summary = summary(matchId, abandon) }
end

-- A stored record after one won match.
local function played(matchId: string): any
	return RankedProfile.normalize(RankedProfile.applyEntry(nil, entry(matchId, false), SEASON))
end

-- The transform RankedService writes one won match with (reconcile, prepare, applyMatch at NOW).
local function applying(matchId: string): (any) -> any
	return function(old: any): any
		return RankedProfile.applyEntry(old, entry(matchId, false), SEASON)
	end
end

-- A DataService-shaped fake: loaded profiles in memory; every Update runs on a copy that is kept only when
-- ProfileSchema.validate accepts it (as DataService:Update does); RequestSave / SaveAsync counted (SaveOk = false: fails).
local function newData(): any
	local data: any = { Profiles = {}, Info = {}, Released = {}, SaveRequests = 0, Saves = 0, SaveOk = true }
	function data.Load(self: any, player: any, profile: any)
		self.Profiles[player] = deepCopy(profile)
		self.Info[player] = { ReadOnly = false, Temporary = false }
	end
	function data.IsLoaded(self: any, player: any): boolean
		return self.Profiles[player] ~= nil
	end
	function data.GetProfileInfo(self: any, player: any): any
		return self.Info[player]
	end
	function data.GetProfileData(self: any, player: any): any
		return deepCopy(self.Profiles[player])
	end
	function data.Update(self: any, player: any, mutator: (any) -> ()): (boolean, string?)
		local profile = self.Profiles[player]
		if profile == nil then
			return false, "NotLoaded"
		end
		if self.Released[player] then
			return false, "Released"
		end
		local working = deepCopy(profile)
		local ok, err = pcall(mutator, working)
		if not ok then
			return false, "MutatorError: " .. tostring(err)
		end
		local valid, why = ProfileSchema.validate(working)
		if not valid then
			return false, "Invalid: " .. tostring(why)
		end
		self.Profiles[player] = working
		return true, nil
	end
	function data.RequestSave(self: any, _player: any)
		self.SaveRequests += 1
	end
	function data.SaveAsync(self: any, _player: any): boolean
		self.Saves += 1
		return self.SaveOk
	end
	return data
end

-- What RankedService hands RankedProfile: this server's players, the (fake) DataService and the profile store.
local function newAccess(data: any, store: any?): any
	return {
		GetPlayer = function(userId: number): any
			return PLAYERS[userId]
		end,
		Data = data,
		GetStore = function(): any
			return store
		end,
		InboxPrefix = RankedStoreNames.ProfileInboxPrefix,
		Wait = function() end,
		Now = function(): number
			return NOW
		end,
	}
end

-- The RankedStore RankedService builds for Kind "Profile".
local function profileStore(data: any): any
	return RankedStore.new({
		Kind = "Profile",
		Backend = RankedProfile.newBackend(newAccess(data, nil)),
		KeyPrefix = "",
		Attempts = 1,
		Sleep = function() end,
		Log = quietLog(),
	})
end

-- A phase 1 lobby on a live server (Audit/Server/RankedQueue's context): only the storage rule can refuse.
local function liveLobby(): any
	return {
		IsMatchServer = false,
		RotationRuns = false,
		LauncherKind = "InServer",
		IsStudio = false,
		PortAvailable = true,
		Catalog = {
			IsPlaylistAvailable = function(_playlist: any): (boolean, string?)
				return true, nil
			end,
		},
	}
end

return function(t: TestKit.Context)
	t.describe("profile-backed ranked record (decision 6)", function()
		t.it("is profile schema v15: Ranked is a known field, absent on a new profile, never in the owner view", function()
			t.expect(Migrations.CurrentVersion).toBe(15)
			t.expect(ProfileSchema.CurrentVersion).toBe(15)
			t.expect(table.find(ProfileSchema.knownFields(), "Ranked") ~= nil).toBe(true)
			local profile = ProfileSchema.new(NOW)
			t.expect(profile.Ranked).toBeNil()
			profile.Ranked = played("ranked-only-match")
			t.expect((ProfileSchema.validate(profile))).toBe(true)
			local view = ProfileSchema.toView(profile, { Exists = {} }) :: any
			t.expect(view.Ranked).toBeNil()
			t.expect((string.find(HttpService:JSONEncode(view), "ranked-only-match", 1, true))).toBeNil()
		end)

		t.it("v14 -> v15 only moves the version; a stored v14 profile loads without a record and without repairs", function()
			local before = ProfileSchema.new(NOW)
			before.SchemaVersion = 14
			local data = Migrations.Steps[14](deepCopy(before), { Now = NOW })
			local expected = deepCopy(before)
			expected.SchemaVersion = 15
			t.expect(data).toEqual(expected)
			local loaded = ProfileSchema.load(before, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.FromVersion).toBe(14)
			t.expect(loaded.Repairs).toEqual({})
			t.expect(loaded.Data.SchemaVersion).toBe(15)
			t.expect(loaded.Data.Ranked).toBeNil()
			t.expect((ProfileSchema.validate(loaded.Data))).toBe(true)
		end)

		t.it("reconcile keeps a stored record, normalises a broken one and drops garbage; validate is strict", function()
			local record = played("m-1")
			local profile = ProfileSchema.new(NOW)
			profile.Ranked = record
			local kept, keptRepairs = ProfileSchema.reconcile(profile, NOW)
			t.expect(kept.Ranked).toEqual(record)
			t.expect(keptRepairs).toEqual({})
			local broken = deepCopy(record)
			broken.Extra = true
			broken.Rating.Rating = 99999
			broken.RecentMatchIds = { "m-1", 42 }
			profile.Ranked = broken
			t.expect((ProfileSchema.validate(profile))).toBe(false)
			local fixed, fixes = ProfileSchema.reconcile(profile, NOW)
			t.expect(fixes).toEqual({ "Ranked" })
			t.expect(fixed.Ranked.Extra).toBeNil()
			t.expect(fixed.Ranked.Rating.Rating).toBe(RankedConfig.Rating.MaxRating)
			t.expect(fixed.Ranked.RecentMatchIds).toEqual({ "m-1" })
			t.expect((ProfileSchema.validate(fixed))).toBe(true)
			for _, garbage in { 42, "ranked", true } :: { any } do
				profile.Ranked = garbage
				t.expect((ProfileSchema.validate(profile))).toBe(false)
				local dropped, dropRepairs = ProfileSchema.reconcile(profile, NOW)
				t.expect(dropped.Ranked).toBeNil()
				t.expect(dropRepairs).toEqual({ "Ranked" })
			end
		end)

		t.it("today's RankedConfig keeps the in-memory sandbox (ranked closed on live servers); the profile store needs both switches", function()
			t.expect(RankedConfig.Storage.UseDataStores).toBe(false)
			t.expect(RankedConfig.Storage.UseProfile).toBe(true)
			t.expect(RankedProfile.storeKind(RankedConfig.Storage, false)).toBe("Mock")
			t.expect(RankedProfile.storeKind(RankedConfig.Storage, true)).toBe("Mock")
			local open = { UseDataStores = true, UseProfile = true, StudioMode = "Mock" }
			t.expect(RankedProfile.storeKind(open, false)).toBe("Profile")
			t.expect(RankedProfile.storeKind(open, true)).toBe("Mock") -- Studio keeps its sandbox (StudioMode)
			t.expect(RankedProfile.storeKind({ UseDataStores = true, UseProfile = true, StudioMode = "DataStore" }, true)).toBe("Profile")
			t.expect(RankedProfile.storeKind({ UseDataStores = true, UseProfile = false, StudioMode = "Mock" }, false)).toBe("DataStore")
			local ranked = 0
			for _, playlist in QueueConfig.Playlists do
				if playlist.Ranked == true and playlist.StudioOnly ~= true then
					ranked += 1
					local ok, reason = QueueRules.availability(playlist, liveLobby())
					t.expect(ok).toBe(false)
					t.expect(reason).toBe("PlaylistUnavailable")
				end
			end
			t.expect(ranked >= 1).toBe(true)
			t.expect(RankedStoreNames.ProfileInboxPrefix).toBe("RankedInbox_")
			t.expect(string.sub(RankedStoreNames.ProfileInboxPrefix, 1, #DataConfig.KeyPrefix) ~= DataConfig.KeyPrefix).toBe(true)
		end)

		t.it("the Profile backend reads and writes the loaded profile through Update; it fails, never nil, when that profile is not loaded or not saveable here", function()
			local data = newData()
			data:Load(ALICE, ProfileSchema.new(NOW))
			local store = profileStore(data)
			local read, value = store:LoadAsync(ALICE.UserId)
			t.expect(read).toBe(true)
			t.expect(value).toBeNil() -- loaded, never played ranked
			local wrote, record = store:UpdateAsync(ALICE.UserId, applying("m-1"))
			t.expect(wrote).toBe(true)
			t.expect(record.RecentMatchIds).toEqual({ "m-1" })
			t.expect(data.Profiles[ALICE].Ranked).toEqual(record)
			t.expect(data.SaveRequests).toBe(1)
			record.Career.Matches = 99 -- callers never alias the profile
			t.expect(data.Profiles[ALICE].Ranked.Career.Matches).toBe(1)
			local again, same = store:UpdateAsync(ALICE.UserId, applying("m-1"))
			t.expect(again).toBe(true)
			t.expect(same.Career.Matches).toBe(1) -- the MatchId check: a match counts once
			local reread, stored = store:LoadAsync(ALICE.UserId)
			t.expect(reread).toBe(true)
			t.expect(stored.RecentMatchIds).toEqual({ "m-1" })
			local missing, why = store:LoadAsync(BOB.UserId) -- Bob is not in this server
			t.expect(missing).toBe(false)
			t.expect(tostring(why)).toContain("not loaded")
			t.expect((store:UpdateAsync(BOB.UserId, applying("m-2")))).toBe(false)
			data.Info[ALICE] = { ReadOnly = false, Temporary = true } -- a fallback profile: never saved
			t.expect((store:LoadAsync(ALICE.UserId))).toBe(false)
			t.expect((store:UpdateAsync(ALICE.UserId, applying("m-2")))).toBe(false)
			data.Info[ALICE] = { ReadOnly = false, Temporary = false }
			data.Released[ALICE] = true -- leaving: DataService:Update refuses
			local refused, reason = store:UpdateAsync(ALICE.UserId, applying("m-2"))
			t.expect(refused).toBe(false)
			t.expect(tostring(reason)).toContain("Released")
			t.expect(data.Profiles[ALICE].Ranked.RecentMatchIds).toEqual({ "m-1" })
		end)

		t.it("the ranked inbox keeps one entry per MatchId and never overwrites what it cannot read", function()
			local inbox = MockDataStore.new("RankedProfileSpec")
			local access = newAccess(newData(), inbox)
			local key = RankedStoreNames.ProfileInboxPrefix .. tostring(BOB.UserId)
			local added, outcome = RankedProfile.addAsync(access, BOB.UserId, entry("m-1", true))
			t.expect(added).toBe(true)
			t.expect(outcome).toBe("Added")
			local again, present = RankedProfile.addAsync(access, BOB.UserId, entry("m-1", true))
			t.expect(again).toBe(true)
			t.expect(present).toBe("Present")
			t.expect((RankedProfile.addAsync(access, BOB.UserId, entry("m-2", false)))).toBe(true)
			local stored = inbox:Peek(key)
			t.expect(stored.Format).toBe(RankedProfile.InboxFormat)
			t.expect(#stored.Entries).toBe(2)
			t.expect(stored.Entries[1]).toEqual(entry("m-1", true))
			t.expect(inbox:GetUserIds(key)).toEqual({ BOB.UserId })
			for index = 3, RankedProfile.MaxInbox do
				RankedProfile.addAsync(access, BOB.UserId, entry("m-" .. index, true))
			end
			local full, fullWhy = RankedProfile.addAsync(access, BOB.UserId, entry("m-overflow", true))
			t.expect(full).toBe(false)
			t.expect(fullWhy).toBe("Full")
			local bad = entry("m-bad", true)
			bad.Summary.OwnMean = 0 / 0
			local refused, refusedWhy = RankedProfile.addAsync(access, BOB.UserId, bad)
			t.expect(refused).toBe(false)
			t.expect(refusedWhy).toBe("Unreadable")
			local newer = { Format = RankedProfile.InboxFormat + 1, Entries = {} }
			inbox:Seed(RankedStoreNames.ProfileInboxPrefix .. "77", newer)
			local kept, keptWhy = RankedProfile.addAsync(access, 77, entry("m-1", true))
			t.expect(kept).toBe(false)
			t.expect(keptWhy).toBe("Unreadable")
			t.expect(inbox:Peek(RankedStoreNames.ProfileInboxPrefix .. "77")).toEqual(newer)
			local clean = RankedProfile.normalizeInbox({ Format = 1, Entries = { entry("m-1", true), "x", entry("m-1", false), { At = NOW } }, UpdatedAt = NOW }, NOW)
			t.expect(clean.Entries).toEqual({ entry("m-1", true) })
			t.expect((RankedProfile.normalizeInbox("garbage", NOW))).toBeNil()
		end)

		t.it("a claim applies each waiting result once (applyMatch's MatchId check), saves the profile, then empties the inbox", function()
			local data = newData()
			local inbox = MockDataStore.new("RankedProfileClaim")
			local access = newAccess(data, inbox)
			local key = RankedStoreNames.ProfileInboxPrefix .. tostring(ALICE.UserId)
			-- Alice abandoned two ranked matches on a server that did not have her profile loaded
			RankedProfile.addAsync(access, ALICE.UserId, entry("m-1", true))
			RankedProfile.addAsync(access, ALICE.UserId, entry("m-2", true))
			t.expect(RankedProfile.claimAsync(access, ALICE.UserId, SEASON)).toBe(0) -- her profile is not loaded here yet
			data:Load(ALICE, ProfileSchema.new(NOW))
			data.SaveOk = false
			t.expect(RankedProfile.claimAsync(access, ALICE.UserId, SEASON)).toBe(0) -- applied, not saved: the inbox keeps them
			t.expect(#inbox:Peek(key).Entries).toBe(2)
			data.SaveOk = true
			t.expect(RankedProfile.claimAsync(access, ALICE.UserId, SEASON)).toBe(2)
			local ranked = data.Profiles[ALICE].Ranked
			t.expect(ranked.RecentMatchIds).toEqual({ "m-1", "m-2" })
			t.expect(ranked.Career.Matches).toBe(2) -- not 4: the second claim found both MatchIds applied
			t.expect(ranked.Career.Abandons).toBe(2)
			t.expect(ranked.Penalty.Total).toBe(2)
			t.expect(ranked.Penalty.Until > NOW).toBe(true) -- the lockout counts from the abandon
			t.expect(#inbox:Peek(key).Entries).toBe(0)
			t.expect(data.Saves).toBe(2)
			t.expect(RankedProfile.claimAsync(access, ALICE.UserId, SEASON)).toBe(0)
			t.expect(data.Saves).toBe(2)
			t.expect((ProfileSchema.validate(data.Profiles[ALICE]))).toBe(true)
		end)
	end)
end
