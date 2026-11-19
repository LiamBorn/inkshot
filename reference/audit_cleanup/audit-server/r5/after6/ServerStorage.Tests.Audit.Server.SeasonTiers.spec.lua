--!strict
-- Audit/Server (2026-11-13, round 5: shared#43): a new track season and the tiers the old track reached but never
-- claimed, a rule option whose default keeps today's behaviour (MissionsConfig.PayTiersAtNewSeason = false: they are lost
-- when the fresh track replaces it). On: that write first pays each of them exactly what its claim would, from the old
-- season's list kept in MissionsConfig.PastTracks; a season not kept there pays nothing; a track of a later season (a
-- player from a newer server) is never paid. MissionsCore on Data.Support's ProfileManager, wired as the Missions spec.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ConsumableConfig = require(ReplicatedStorage.Shared.Config.ConsumableConfig)
local MissionsConfig = require(ReplicatedStorage.Shared.Config.MissionsConfig)
local MissionsTrack = require(ReplicatedStorage.Shared.Missions.MissionsTrack)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local Services = ServerScriptService.Server.Services
local Gems = require(Services.DataService.Gems)
local MissionsCore = require(Services.MissionsService.MissionsCore)
local MissionsDraw = require(Services.MissionsService.MissionsDraw)
local MissionsStore = require(Services.MissionsService.MissionsStore)
local Support = require(script.Parent.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local DAY0 = 1793750400 -- 2026-11-04 00:00 UTC (the Missions spec's day)
local DAY = 20761
local SEASON = MissionsConfig.Track.Season
local TIER_XP = MissionsConfig.Track.TierXp

type Env = { Server: Support.Harness, Core: MissionsCore.Core, Lines: { string } }

-- MissionsCore as the Missions spec wires it. nextSeason: the config's track is one season on (the same list);
-- pay / past: PayTiersAtNewSeason / PastTracks (nil = the live config's).
local function newEnv(nextSeason: boolean, pay: boolean?, past: { [number]: any }?): Env
	local clock = Support.fakeClock(DAY0 + 5 * 3600)
	local server = Support.harness({ Clock = clock })
	local config = table.clone(MissionsConfig) :: any
	if nextSeason then
		local track = table.clone(MissionsConfig.Track) :: any
		track.Season = SEASON + 1
		config.Track = track
	end
	if pay ~= nil then
		config.PayTiersAtNewSeason = pay
	end
	if past ~= nil then
		config.PastTracks = past
	end
	local lines: { string } = {}
	local core = MissionsCore.new({
		Data = Support.dataAdapter(server.Manager, nil, {}),
		Now = clock.Now,
		Rotation = function(): any
			return { Modes = { TeamDeathmatch = true, CaptureTheFlag = true }, JumpPads = true }
		end,
		Gems = { check = Gems.check, add = Gems.add },
		Config = config,
		Log = Support.recordingLogger(lines),
		MaxOwnedItems = 500,
		CurrencyMax = ProgressionConfig.CurrencyMax,
	})
	return { Server = server, Core = core, Lines = lines }
end

local function data(env: Env, player: any): any
	return env.Server.Manager:GetData(player)
end

-- A player whose stored track is of `season` with `tiers` tiers reached and `claimed` claimed; today's six challenges.
local function join(env: Env, season: number, tiers: number, claimed: { number }): any
	local player = Support.load(env.Server, 6001)
	local slots: { any } = {}
	for _, template in { "Splats", "Turf", "HeadHits", "Damage", "CoinsEarned", "JumpPads" } do
		table.insert(slots, MissionsDraw.makeSlot(template, nil) :: any)
	end
	local track = { Season = season, Xp = tiers * TIER_XP, Claimed = table.clone(claimed) }
	Support.set(env.Server, player, { Missions = MissionsStore.new(DAY, slots, {}, track) })
	return player
end

local function ownTitle(env: Env, player: any, id: string)
	local owned = table.clone(data(env, player).OwnedCosmetics)
	table.insert(owned, id)
	Support.set(env.Server, player, { OwnedCosmetics = owned })
end

local function range(from: number, to: number): { number }
	local list: { number } = {}
	for n = from, to do
		table.insert(list, n)
	end
	return list
end

local function found(lines: { string }, text: string): boolean
	for _, line in lines do
		if string.find(line, text, 1, true) ~= nil then
			return true
		end
	end
	return false
end

-- What a profile gained between two copies: coins, gems, consumables, crates, titles.
local function gained(before: any, after: any): any
	local function counts(was: any, now: any): { [string]: number }
		local out: { [string]: number } = {}
		for id, n in now or {} do
			local change = (tonumber(n) or 0) - (tonumber((was or {})[id]) or 0)
			if change ~= 0 then
				out[id] = change
			end
		end
		return out
	end
	local titles: { string } = {}
	for _, id in after.OwnedCosmetics do
		if table.find(before.OwnedCosmetics, id) == nil then
			table.insert(titles, id)
		end
	end
	table.sort(titles)
	return {
		Coins = after.Currency - before.Currency,
		Gems = Gems.get(after) - Gems.get(before),
		Consumables = counts(before.Consumables, after.Consumables),
		Crates = counts(before.Crates, after.Crates),
		Titles = titles,
	}
end

local NOTHING = { Coins = 0, Gems = 0, Consumables = {}, Crates = {}, Titles = {} }

return function(t: TestKit.Context)
	t.describe("a new season and the old track's reached, unclaimed tiers (shared#43)", function()
		t.it("is off today; every season PastTracks keeps is an earlier, valid track", function()
			t.expect(MissionsConfig.PayTiersAtNewSeason).toBe(false)
			t.expect(type(MissionsConfig.PastTracks)).toBe("table")
			for season, kept in MissionsConfig.PastTracks do
				t.expect(season < SEASON).toBe(true)
				local track = { Season = season, Tiers = kept.Tiers, TierXp = kept.TierXp, Rewards = kept.Rewards }
				t.expect(table.concat(MissionsTrack.validate({ Track = track }), "; ")).toBe("")
			end
		end)

		t.it("off: the fresh track drops the reached, unclaimed tiers (today)", function()
			local env = newEnv(true, false, { [SEASON] = MissionsConfig.Track })
			local player = join(env, SEASON, 12, { 1, 2, 3 })
			local before = data(env, player)
			t.expect((env.Core:Ensure(player))).toBe(true)
			local after = data(env, player)
			t.expect(after.Missions.Track).toEqual({ Season = SEASON + 1, Xp = 0, Claimed = {} })
			t.expect(gained(before, after)).toEqual(NOTHING)
		end)

		t.it("on: each reached, unclaimed tier is paid exactly what its claim pays, once", function()
			-- tiers 10-16 claimed in the old season: a title, coins, a crate, coins, an item, gems, a title already owned
			local claimEnv = newEnv(false)
			local claimer = join(claimEnv, SEASON, 16, range(1, 9))
			ownTitle(claimEnv, claimer, "TidalWave")
			local claimBefore = data(claimEnv, claimer)
			for tier = 10, 16 do
				local ok, result = claimEnv.Core:Claim(claimer, "Tier", tier)
				if not ok then
					t.fail(string.format("tier %d refused: %s", tier, tostring(result.Reason)))
				end
			end
			local claimedGain = gained(claimBefore, data(claimEnv, claimer))
			-- the same track left unclaimed when the next season starts, with the switch on and season 1's list kept
			local env = newEnv(true, true, { [SEASON] = MissionsConfig.Track })
			local player = join(env, SEASON, 16, range(1, 9))
			ownTitle(env, player, "TidalWave")
			local before = data(env, player)
			t.expect((env.Core:Ensure(player))).toBe(true)
			local after = data(env, player)
			t.expect(gained(before, after)).toEqual(claimedGain)
			t.expect(claimedGain.Titles).toEqual({ "FreshInk" })
			t.expect(claimedGain.Coins).toBe(250 + 300 + MissionsConfig.DuplicateTitleCoins)
			t.expect(after.Missions.Track).toEqual({ Season = SEASON + 1, Xp = 0, Claimed = {} })
			t.expect(found(env.Lines, "PayTiersAtNewSeason")).toBe(true)
			-- once: the next write finds the new season's track and pays nothing more
			t.expect((env.Core:Ensure(player))).toBe(true)
			t.expect(gained(after, data(env, player))).toEqual(NOTHING)
		end)

		t.it("on: a tier whose item can't be added is left unpaid (logged); the others are paid", function()
			local env = newEnv(true, true, { [SEASON] = MissionsConfig.Track })
			local player = join(env, SEASON, 14, range(1, 12)) -- 13 (300 coins) and 14 (a coin boost) unclaimed
			local consumables = table.clone(data(env, player).Consumables)
			consumables.CoinBoost = ConsumableConfig.MaxOwned
			Support.set(env.Server, player, { Consumables = consumables })
			local before = data(env, player)
			t.expect((env.Core:Ensure(player))).toBe(true)
			local after = data(env, player)
			t.expect(after.Currency).toBe(before.Currency + 300)
			t.expect(after.Consumables.CoinBoost).toBe(ConsumableConfig.MaxOwned)
			t.expect(found(env.Lines, "tier 14 unpaid")).toBe(true)
			t.expect(after.Missions.Track.Season).toBe(SEASON + 1)
		end)

		t.it("on: a season PastTracks does not keep pays nothing (logged); a later season's track is never paid", function()
			local env = newEnv(true, true, {})
			local player = join(env, SEASON, 12, {})
			local before = data(env, player)
			t.expect((env.Core:Ensure(player))).toBe(true)
			t.expect(gained(before, data(env, player))).toEqual(NOTHING)
			t.expect(found(env.Lines, "is not kept")).toBe(true)
			t.expect(data(env, player).Missions.Track.Season).toBe(SEASON + 1)
			-- a server a season behind (the player came from a newer one): never paid, even with that list kept
			local older = newEnv(false, true, { [SEASON + 1] = MissionsConfig.Track })
			local traveller = join(older, SEASON + 1, 12, {})
			local was = data(older, traveller)
			t.expect((older.Core:Ensure(traveller))).toBe(true)
			t.expect(gained(was, data(older, traveller))).toEqual(NOTHING)
			t.expect(found(older.Lines, "PayTiersAtNewSeason")).toBe(false)
		end)
	end)
end
