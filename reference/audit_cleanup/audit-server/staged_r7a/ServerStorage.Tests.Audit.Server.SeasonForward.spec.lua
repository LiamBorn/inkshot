--!strict
-- Audit/Server (2026-11-13, round 5: R5-17): Missions season tracks only roll forward. A stored track of a NEWER season than
-- this server's config (an older server on update day) survives prepare and needs no write; its tiers are not claimable
-- there and a claim's track XP never lowers it. The normal bump still works: an earlier season's (or a missing) track
-- becomes a fresh track of this season. Pure rules on plain tables (MissionsRules, MissionsStore, MissionsDraw).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local MissionsConfig = require(ReplicatedStorage.Shared.Config.MissionsConfig)
local Missions = ServerScriptService.Server.Services.MissionsService
local MissionsDraw = require(Missions.MissionsDraw)
local MissionsRules = require(Missions.MissionsRules)
local MissionsStore = require(Missions.MissionsStore)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local DAY0 = 1793750400 -- 2026-11-04 00:00 UTC (the Missions spec's day)
local DAY = 20761
local NOW = DAY0 + 5 * 3600
local SEASON = MissionsConfig.Track.Season
local TIER_XP = MissionsConfig.Track.TierXp
local CONTEXT: any = { Owned = {}, Modes = { TeamDeathmatch = true, CaptureTheFlag = true }, JumpPads = true }

-- A profile on day DAY with the Missions spec's six challenges (the first one finished) and the given track.
local function profileWith(track: any): any
	local slots: { any } = {}
	for _, template in { "Splats", "Turf", "HeadHits", "Damage", "CoinsEarned", "JumpPads" } do
		table.insert(slots, MissionsDraw.makeSlot(template, nil) :: any)
	end
	slots[1].Progress = slots[1].Target
	slots[1].DoneAt = NOW
	return { Missions = MissionsStore.new(DAY, slots, {}, track) }
end

-- MissionsConfig one season on (the same list).
local function nextSeasonConfig(): any
	local config = table.clone(MissionsConfig) :: any
	local track = table.clone(MissionsConfig.Track) :: any
	track.Season = SEASON + 1
	config.Track = track
	return config
end

return function(t: TestKit.Context)
	t.describe("season tracks only roll forward (R5-17)", function()
		t.it("a newer season's track survives prepare on an older server and needs no write", function()
			local profile = profileWith({ Season = SEASON + 1, Xp = 7 * TIER_XP, Claimed = { 1, 2 } })
			t.expect(MissionsRules.needsPrepare(profile.Missions, NOW, CONTEXT, MissionsConfig)).toBe(false)
			MissionsRules.prepare(profile, 9001, NOW, CONTEXT, MissionsConfig)
			t.expect(profile.Missions.Track).toEqual({ Season = SEASON + 1, Xp = 7 * TIER_XP, Claimed = { 1, 2 } })
		end)

		t.it("its tiers are not claimable there; a daily still pays and its XP never lowers the track", function()
			local top = MissionsConfig.Track.Tiers * TIER_XP -- this server's cap
			local profile = profileWith({ Season = SEASON + 1, Xp = top + 500, Claimed = {} })
			local ok, reason = MissionsRules.check(profile.Missions, nil, "Tier", 1, NOW, MissionsConfig)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Error")
			local allowed = MissionsRules.check(profile.Missions, nil, "Daily", 1, NOW, MissionsConfig)
			t.expect(allowed).toBe(true)
			MissionsRules.mark(profile.Missions, "Daily", 1, NOW, MissionsConfig)
			t.expect(profile.Missions.Track.Xp).toBe(top + 500 + MissionsConfig.Xp.Daily)
			-- this season's own track keeps the cap, as before
			local own = profileWith({ Season = SEASON, Xp = top - 10, Claimed = {} })
			MissionsRules.mark(own.Missions, "Daily", 1, NOW, MissionsConfig)
			t.expect(own.Missions.Track.Xp).toBe(top)
		end)

		t.it("the normal bump still works: an earlier season's track becomes a fresh track of this season", function()
			local config = nextSeasonConfig()
			local old = profileWith({ Season = SEASON, Xp = 5 * TIER_XP, Claimed = { 1 } })
			t.expect(MissionsRules.needsPrepare(old.Missions, NOW, CONTEXT, config)).toBe(true)
			MissionsRules.prepare(old, 9001, NOW, CONTEXT, config)
			t.expect(old.Missions.Track).toEqual({ Season = SEASON + 1, Xp = 0, Claimed = {} })
			-- the same season stays as it is
			local same = profileWith({ Season = SEASON, Xp = 5 * TIER_XP, Claimed = { 1 } })
			MissionsRules.prepare(same, 9001, NOW, CONTEXT, MissionsConfig)
			t.expect(same.Missions.Track).toEqual({ Season = SEASON, Xp = 5 * TIER_XP, Claimed = { 1 } })
		end)

		t.it("a missing or broken track is still replaced by a fresh one", function()
			local missing = profileWith({ Season = SEASON, Xp = 0, Claimed = {} })
			missing.Missions.Track = nil
			MissionsRules.prepare(missing, 9001, NOW, CONTEXT, MissionsConfig)
			t.expect(missing.Missions.Track).toEqual({ Season = SEASON, Xp = 0, Claimed = {} })
			local broken = profileWith({ Season = SEASON, Xp = 0, Claimed = {} })
			broken.Missions.Track.Season = "x"
			MissionsRules.prepare(broken, 9001, NOW, CONTEXT, MissionsConfig)
			t.expect(broken.Missions.Track).toEqual({ Season = SEASON, Xp = 0, Claimed = {} })
		end)
	end)
end
