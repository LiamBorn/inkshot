#!/usr/bin/env python3
"""Draft R7A (decision R5-17; the lead 11-13 23:5xZ, under the user's standing "take the recommended fix"): Missions season
tracks only roll forward.

Found while drafting R6F (shared #43): MissionsRules.prepare replaced any stored track whose Season differed from this
server's config, a NEWER one included. On update day old and new servers run side by side: a player who moves from an
updated server (season N+1) to an old one (season N) had their season N+1 track replaced by a fresh season N track there
(XP and claims gone), the same data-loss class as the day fix (server_meta#40 Lows). The fix, no look change:
- prepare / needsPrepare: a track of a NEWER season (trackAhead) is kept as it is and needs no write; a missing, broken or
  EARLIER-season track is still replaced by a fresh track (the normal bump).
- What keeping it makes possible is closed too: its tiers are another season's list, so a Tier claim on the older server
  is refused ("Error": "Couldn't do that (nothing changed)"), and the track XP a daily / special claim adds there is the
  plain sum (its own server caps it), so the older server's lower cap never lowers it.
- R6F's season pay already never pays a track from a later season.
Base: the post-#37 MissionsRules (r5/after37, live 1410300245). Spec Audit/Server/SeasonForward (pure rules, plain tables).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r7a_forward.py
"""

NAME = "R7A"
NOTE = "(audit 2026-11-13, round 5: R5-17)"
PATH = "ServerScriptService.Server.Services.MissionsService.MissionsRules"

JOBS = [
    (PATH, "r5/after37", [
        ("⇥⇥    swapped and missing slots drawn again; a new Track.Season -> a fresh track. Returns whether it changed anything.\n",
         "⇥⇥    swapped and missing slots drawn again; a new Track.Season -> a fresh track. Returns whether it changed anything.\n"
         f"⇥⇥    {NOTE} only forward: a track of a NEWER season than this server's config (an old server on\n"
         "⇥⇥    update day) is kept: never replaced, its tiers not claimable here, its XP never lowered by this server's cap.\n"),
        ("local function isOpen(slot: any): boolean\n"
         "⇥return slot.Claimed ~= true and whole(slot.Progress) < whole(slot.Target)\n"
         "end\n",
         "local function isOpen(slot: any): boolean\n"
         "⇥return slot.Claimed ~= true and whole(slot.Progress) < whole(slot.Target)\n"
         "end\n"
         "\n"
         f"-- {NOTE} A stored track of a NEWER season than this server's config: the player came from an\n"
         "-- updated server while this one still runs the old build. Only roll forward: such a track is never replaced here, its\n"
         "-- tiers (another season's list) are not claimable here, and the XP this server adds never lowers it.\n"
         "local function trackAhead(track: any, cfg: any): boolean\n"
         "⇥local season = if type(track) == \"table\" then track.Season else nil\n"
         "⇥return type(season) == \"number\" and season == season and season > cfg.Track.Season\n"
         "end\n"
         "\n"
         f"-- {NOTE} The track XP a claim adds: capped at this season's top, as before; a newer season's track\n"
         "-- gets the plain sum (its own server caps it), so an older server's lower cap never lowers it.\n"
         "local function addTrackXp(track: any, amount: number, cfg: any): number\n"
         "⇥if trackAhead(track, cfg) then\n"
         "⇥⇥return whole(track.Xp) + whole(amount)\n"
         "⇥end\n"
         "⇥return MissionsTrack.addXp(track.Xp, amount, cfg)\n"
         "end\n"),
        ("⇥if stored.Day ~= MissionsDay.dayOf(now, cfg) or stored.Track.Season ~= cfg.Track.Season then\n",
         f"⇥-- {NOTE} a newer season's track is kept: no write for it\n"
         "⇥if stored.Day ~= MissionsDay.dayOf(now, cfg) or (stored.Track.Season ~= cfg.Track.Season and not trackAhead(stored.Track, cfg)) then\n"),
        ("⇥if type(missions.Track) ~= \"table\" or missions.Track.Season ~= cfg.Track.Season then\n"
         "⇥⇥missions.Track = MissionsTrack.fresh(cfg)\n",
         f"⇥-- {NOTE} only forward: a missing, broken or earlier-season track becomes a fresh track of this\n"
         "⇥-- season; a newer season's track (trackAhead) is kept as it is\n"
         "⇥if type(missions.Track) ~= \"table\" or (missions.Track.Season ~= cfg.Track.Season and not trackAhead(missions.Track, cfg)) then\n"
         "⇥⇥missions.Track = MissionsTrack.fresh(cfg)\n"),
        ("⇥⇥local track = stored.Track\n"
         "⇥⇥if MissionsTrack.isClaimed(track, slot) then\n",
         "⇥⇥local track = stored.Track\n"
         "⇥⇥if trackAhead(track, cfg) then\n"
         f"⇥⇥⇥return false, \"Error\", nil -- {NOTE} another season's tiers: not claimable on this older server\n"
         "⇥⇥end\n"
         "⇥⇥if MissionsTrack.isClaimed(track, slot) then\n"),
        ("⇥⇥stored.Track.Xp = MissionsTrack.addXp(stored.Track.Xp, cfg.Xp.Daily, cfg)\n",
         f"⇥⇥stored.Track.Xp = addTrackXp(stored.Track, cfg.Xp.Daily, cfg) -- {NOTE} never lowers a newer track\n"),
        ("⇥⇥stored.Track.Xp = MissionsTrack.addXp(stored.Track.Xp, cfg.Xp.Special, cfg)\n",
         f"⇥⇥stored.Track.Xp = addTrackXp(stored.Track, cfg.Xp.Special, cfg) -- {NOTE} never lowers a newer track\n"),
    ]),
]

SPEC = '''--!strict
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
⇥local slots: { any } = {}
⇥for _, template in { "Splats", "Turf", "HeadHits", "Damage", "CoinsEarned", "JumpPads" } do
⇥⇥table.insert(slots, MissionsDraw.makeSlot(template, nil) :: any)
⇥end
⇥slots[1].Progress = slots[1].Target
⇥slots[1].DoneAt = NOW
⇥return { Missions = MissionsStore.new(DAY, slots, {}, track) }
end

-- MissionsConfig one season on (the same list).
local function nextSeasonConfig(): any
⇥local config = table.clone(MissionsConfig) :: any
⇥local track = table.clone(MissionsConfig.Track) :: any
⇥track.Season = SEASON + 1
⇥config.Track = track
⇥return config
end

return function(t: TestKit.Context)
⇥t.describe("season tracks only roll forward (R5-17)", function()
⇥⇥t.it("a newer season's track survives prepare on an older server and needs no write", function()
⇥⇥⇥local profile = profileWith({ Season = SEASON + 1, Xp = 7 * TIER_XP, Claimed = { 1, 2 } })
⇥⇥⇥t.expect(MissionsRules.needsPrepare(profile.Missions, NOW, CONTEXT, MissionsConfig)).toBe(false)
⇥⇥⇥MissionsRules.prepare(profile, 9001, NOW, CONTEXT, MissionsConfig)
⇥⇥⇥t.expect(profile.Missions.Track).toEqual({ Season = SEASON + 1, Xp = 7 * TIER_XP, Claimed = { 1, 2 } })
⇥⇥end)

⇥⇥t.it("its tiers are not claimable there; a daily still pays and its XP never lowers the track", function()
⇥⇥⇥local top = MissionsConfig.Track.Tiers * TIER_XP -- this server's cap
⇥⇥⇥local profile = profileWith({ Season = SEASON + 1, Xp = top + 500, Claimed = {} })
⇥⇥⇥local ok, reason = MissionsRules.check(profile.Missions, nil, "Tier", 1, NOW, MissionsConfig)
⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥t.expect(reason).toBe("Error")
⇥⇥⇥local allowed = MissionsRules.check(profile.Missions, nil, "Daily", 1, NOW, MissionsConfig)
⇥⇥⇥t.expect(allowed).toBe(true)
⇥⇥⇥MissionsRules.mark(profile.Missions, "Daily", 1, NOW, MissionsConfig)
⇥⇥⇥t.expect(profile.Missions.Track.Xp).toBe(top + 500 + MissionsConfig.Xp.Daily)
⇥⇥⇥-- this season's own track keeps the cap, as before
⇥⇥⇥local own = profileWith({ Season = SEASON, Xp = top - 10, Claimed = {} })
⇥⇥⇥MissionsRules.mark(own.Missions, "Daily", 1, NOW, MissionsConfig)
⇥⇥⇥t.expect(own.Missions.Track.Xp).toBe(top)
⇥⇥end)

⇥⇥t.it("the normal bump still works: an earlier season's track becomes a fresh track of this season", function()
⇥⇥⇥local config = nextSeasonConfig()
⇥⇥⇥local old = profileWith({ Season = SEASON, Xp = 5 * TIER_XP, Claimed = { 1 } })
⇥⇥⇥t.expect(MissionsRules.needsPrepare(old.Missions, NOW, CONTEXT, config)).toBe(true)
⇥⇥⇥MissionsRules.prepare(old, 9001, NOW, CONTEXT, config)
⇥⇥⇥t.expect(old.Missions.Track).toEqual({ Season = SEASON + 1, Xp = 0, Claimed = {} })
⇥⇥⇥-- the same season stays as it is
⇥⇥⇥local same = profileWith({ Season = SEASON, Xp = 5 * TIER_XP, Claimed = { 1 } })
⇥⇥⇥MissionsRules.prepare(same, 9001, NOW, CONTEXT, MissionsConfig)
⇥⇥⇥t.expect(same.Missions.Track).toEqual({ Season = SEASON, Xp = 5 * TIER_XP, Claimed = { 1 } })
⇥⇥end)

⇥⇥t.it("a missing or broken track is still replaced by a fresh one", function()
⇥⇥⇥local missing = profileWith({ Season = SEASON, Xp = 0, Claimed = {} })
⇥⇥⇥missing.Missions.Track = nil
⇥⇥⇥MissionsRules.prepare(missing, 9001, NOW, CONTEXT, MissionsConfig)
⇥⇥⇥t.expect(missing.Missions.Track).toEqual({ Season = SEASON, Xp = 0, Claimed = {} })
⇥⇥⇥local broken = profileWith({ Season = SEASON, Xp = 0, Claimed = {} })
⇥⇥⇥broken.Missions.Track.Season = "x"
⇥⇥⇥MissionsRules.prepare(broken, 9001, NOW, CONTEXT, MissionsConfig)
⇥⇥⇥t.expect(broken.Missions.Track).toEqual({ Season = SEASON, Xp = 0, Claimed = {} })
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "SeasonForward.spec", SPEC),
]
