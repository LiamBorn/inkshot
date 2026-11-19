#!/usr/bin/env python3
"""Draft R6F (round 5, ROUND5.md "audit-server" item 3): shared #43, a new track season pays the tiers the old track
reached but never claimed, behind a switch, default OFF (today), like MissionsConfig.AutoPayAtRollover.

findings/shared.md #43 (Missions.MissionsRules 120-123): a new Track.Season replaces the whole track, including tiers
reached but not claimed ("Pay or queue unclaimed tiers before the reset, or tell players they expire").
MissionsConfig.PayTiersAtNewSeason = false keeps today's rule (they are lost). true: the write that starts the new season
(MissionsCore._write's one Update, before MissionsRules.prepare replaces the track, after the rollover's pay whose XP
counts) first pays each reached, unclaimed tier of the old track exactly what its claim pays. The old season's reward
list comes from the new MissionsConfig.PastTracks[season] (the user keeps the old Track there when raising the season;
the config only holds the current list): a season not kept there, or a kept list MissionsTrack.validate refuses, pays
nothing (logged), so a wrong list can never be paid. A stored track of a LATER season (a player coming from a newer
server) is never paid. The pay mirrors Claim's tier rules (_payTier: title already owned -> DuplicateTitleCoins; an item /
crate that can't be added or gems Gems refuses leave that tier unpaid, logged); Claim itself is not touched. The spec
Audit/Server/SeasonTiers compares the two (the same tiers claimed vs paid at the new season: the same coins, gems,
items, crates and titles). Logged + RequestSave, like the rollover's pay; no Notify, no Claimed signal (as the rollover).
Bases: MissionsConfig = after/ (round 4); MissionsCore = staged_37/ (its MissionsRules require moved by #37).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r6f_seasontiers.py
"""

NAME = "R6F"
S = "ServerScriptService.Server.Services."
NOTE = "(audit 2026-11-13, round 5: shared#43)"

JOBS = [
    ("ReplicatedStorage.Shared.Config.MissionsConfig", "after", [
        ("⇥                  starts a fresh track (XP and claims reset; nothing else).\n",
         "⇥                  starts a fresh track (XP and claims reset; nothing else).\n"
         f"⇥                  {NOTE} PayTiersAtNewSeason (default false): true pays the old\n"
         "⇥                  track's reached, unclaimed tiers first, from its season's list kept in PastTracks.\n"),
        ("⇥AutoPayAtRollover = false,\n",
         "⇥AutoPayAtRollover = false,\n"
         f"⇥-- {NOTE} a new Track.Season starts a fresh track. false (the default, today) = the\n"
         "⇥-- tiers the old track reached but never claimed are lost then; true = that new season's one profile write first\n"
         "⇥-- pays each of them exactly what its claim would (its coins, gems, item, crate or title), from the old season's\n"
         "⇥-- list kept in PastTracks (below). A product choice: the user's to make.\n"
         "⇥PayTiersAtNewSeason = false,\n"),
        ("⇥⇥} :: { Reward }),\n⇥}),\n",
         "⇥⇥} :: { Reward }),\n⇥}),\n"
         f"⇥-- {NOTE} earlier seasons' tracks by season number, for PayTiersAtNewSeason: when you\n"
         "⇥-- raise Track.Season, first copy the old Track table here (PastTracks = { [1] = <season 1's Track> }) so its\n"
         "⇥-- reached, unclaimed tiers are paid what that season promised. A season not kept here is paid nothing (logged).\n"
         "⇥PastTracks = table.freeze({} :: { [number]: any }),\n"),
    ]),
    (S + "MissionsService.MissionsCore", "staged_37", [
        ("⇥that same Update first pays the finished, unclaimed dailies of the day it rolls over (_payAtRollover).\n",
         "⇥that same Update first pays the finished, unclaimed dailies of the day it rolls over (_payAtRollover).\n"
         f"⇥{NOTE} MissionsConfig.PayTiersAtNewSeason (default false): when on, that same Update\n"
         "⇥then pays the reached, unclaimed tiers of a track a new Track.Season replaces (_payAtNewSeason; the old season's\n"
         "⇥list from MissionsConfig.PastTracks).\n"),
        ("⇥(_payAtRollover) comes first in the same Update; once written, what it paid is logged and saved soon.\n]]\n",
         "⇥(_payAtRollover) comes first in the same Update; once written, what it paid is logged and saved soon.\n"
         f"⇥{NOTE} With PayTiersAtNewSeason on, the new season's pay (_payAtNewSeason) comes next,\n"
         "⇥the same way.\n"
         "]]\n"),
        ("⇥local autoPaid: { string } = {} -- (audit 2026-11-13, round 4: server_meta#40) what the rollover paid\n"
         "⇥local ok, why = self._deps.Data.Update(player, function(profile: any)\n"
         "⇥⇥table.clear(autoPaid)\n"
         "⇥⇥-- (audit 2026-11-13, round 4: server_meta#40) AutoPayAtRollover: before prepare redraws the day\n"
         "⇥⇥self:_payAtRollover(player, profile, now, autoPaid)\n"
         "⇥⇥MissionsRules.prepare(profile, userId, now, context, self._config)\n",
         "⇥local autoPaid: { string } = {} -- (audit 2026-11-13, round 4: server_meta#40) what the rollover paid\n"
         f"⇥local seasonPaid: {{ string }} = {{}} -- {NOTE} what the new season paid\n"
         "⇥local ok, why = self._deps.Data.Update(player, function(profile: any)\n"
         "⇥⇥table.clear(autoPaid)\n"
         "⇥⇥table.clear(seasonPaid)\n"
         "⇥⇥-- (audit 2026-11-13, round 4: server_meta#40) AutoPayAtRollover: before prepare redraws the day\n"
         "⇥⇥self:_payAtRollover(player, profile, now, autoPaid)\n"
         f"⇥⇥-- {NOTE} PayTiersAtNewSeason: before prepare replaces an earlier season's track,\n"
         "⇥⇥-- after the rollover's pay (whose track XP counts toward its tiers)\n"
         "⇥⇥self:_payAtNewSeason(player, profile, now, seasonPaid)\n"
         "⇥⇥MissionsRules.prepare(profile, userId, now, context, self._config)\n"),
        ("⇥⇥⇥table.concat(autoPaid, \"; \")\n⇥⇥)\n⇥end\n⇥return true, nil\nend\n",
         "⇥⇥⇥table.concat(autoPaid, \"; \")\n⇥⇥)\n⇥end\n"
         "⇥if #seasonPaid > 0 then\n"
         f"⇥⇥-- {NOTE} paid at the new season: saved soon, as a claim is\n"
         "⇥⇥self._deps.Data.RequestSave(player)\n"
         "⇥⇥self:_log(\n"
         "⇥⇥⇥false,\n"
         "⇥⇥⇥\"%s (%s): the new season paid the old track's reached, unclaimed tiers (PayTiersAtNewSeason): %s\",\n"
         "⇥⇥⇥tostring(player and player.Name),\n"
         "⇥⇥⇥tostring(player and player.UserId),\n"
         "⇥⇥⇥table.concat(seasonPaid, \"; \")\n"
         "⇥⇥)\n"
         "⇥end\n"
         "⇥return true, nil\nend\n"),
        ("local function ownsTitle(profile: any, id: string): boolean\n"
         "⇥return type(profile.OwnedCosmetics) == \"table\" and table.find(profile.OwnedCosmetics, id) ~= nil\n"
         "end\n",
         "local function ownsTitle(profile: any, id: string): boolean\n"
         "⇥return type(profile.OwnedCosmetics) == \"table\" and table.find(profile.OwnedCosmetics, id) ~= nil\n"
         "end\n"
         "\n"
         "--[[\n"
         f"⇥{NOTE} One tier of an old season's track, paid at the new season: Claim's rules for\n"
         "⇥a \"Tier\" grant, mirrored (keep the two in step; the Audit/Server/SeasonTiers spec compares them). A title already\n"
         "⇥owned (or no room for it, or not a title) pays DuplicateTitleCoins instead; a tier's item or crate that can't be\n"
         "⇥added (unknown, or the player already at the most a player can own) and gems Gems refuses leave the tier unpaid\n"
         "⇥with nothing changed. Then the claimed mark, the coins (up to CurrencyMax) and the item, crate or title. Inside the\n"
         "⇥caller's Update. Returns (what was paid, nil) or (nil, why the tier was left unpaid).\n"
         "]]\n"
         "function MissionsCore._payTier(self: Core, profile: any, tier: number, grant: any, now: number, cfg: any): (string?, string?)\n"
         "⇥local coins = grant.Coins\n"
         "⇥local gems = grant.Gems\n"
         "⇥local reward = grant.Reward\n"
         "⇥local duplicate = false\n"
         "⇥if reward ~= nil and reward.Kind == \"Title\" then\n"
         "⇥⇥local titleId = reward.ItemId :: string\n"
         "⇥⇥local cosmetics = profile.OwnedCosmetics\n"
         "⇥⇥local room = type(cosmetics) == \"table\" and #cosmetics < (self._deps.MaxOwnedItems or math.huge)\n"
         "⇥⇥if ownsTitle(profile, titleId) or not room or not TitleConfig.IsTitle(titleId) then\n"
         "⇥⇥⇥duplicate = true\n"
         "⇥⇥⇥coins += whole(cfg.DuplicateTitleCoins)\n"
         "⇥⇥end\n"
         "⇥end\n"
         "⇥-- the two grants that can refuse go first, so a refusal changes nothing\n"
         "⇥if reward ~= nil and reward.Kind ~= \"Title\" and reward.Kind ~= \"Coins\" and reward.Kind ~= \"Gems\" then\n"
         "⇥⇥local rewardId = reward.ItemId\n"
         "⇥⇥local itemRoom = 0\n"
         "⇥⇥if reward.Kind == \"Item\" and ConsumableConfig.IsItem(rewardId) and type(profile.Consumables) == \"table\" then\n"
         "⇥⇥⇥itemRoom = ConsumableConfig.MaxOwned - whole(profile.Consumables[rewardId])\n"
         "⇥⇥elseif reward.Kind == \"Crate\" and CrateConfig.IsCrate(rewardId) and type(profile.Crates) == \"table\" then\n"
         "⇥⇥⇥itemRoom = CrateConfig.MaxOwned - whole(profile.Crates[rewardId])\n"
         "⇥⇥end\n"
         "⇥⇥if itemRoom <= 0 then\n"
         "⇥⇥⇥local why = \"its %s %s can't be added (unknown, or already at the most a player can own)\"\n"
         "⇥⇥⇥return nil, string.format(why, tostring(reward.Kind), tostring(rewardId))\n"
         "⇥⇥end\n"
         "⇥end\n"
         "⇥if gems > 0 then\n"
         "⇥⇥-- the claim's Gems path; a refusal changes nothing (DataService/Gems)\n"
         "⇥⇥local added, problem = self._deps.Gems.add(profile, gems)\n"
         "⇥⇥if not added then\n"
         "⇥⇥⇥return nil, \"Gems refused: \" .. tostring(problem)\n"
         "⇥⇥end\n"
         "⇥end\n"
         "⇥-- everything below changes the profile; nothing below can refuse\n"
         "⇥MissionsRules.mark(profile.Missions, \"Tier\", tier, now, cfg)\n"
         "⇥if coins > 0 then\n"
         "⇥⇥local cap = self._deps.CurrencyMax or 1e9\n"
         "⇥⇥profile.Currency = math.clamp(math.floor(profile.Currency + coins), 0, cap)\n"
         "⇥end\n"
         "⇥local item = \"\"\n"
         "⇥if reward ~= nil then\n"
         "⇥⇥local id = reward.ItemId\n"
         "⇥⇥local count = math.max(1, whole(reward.Amount))\n"
         "⇥⇥if reward.Kind == \"Title\" and not duplicate and type(id) == \"string\" then\n"
         "⇥⇥⇥table.insert(profile.OwnedCosmetics, id)\n"
         "⇥⇥⇥item = \", title \" .. id\n"
         "⇥⇥elseif reward.Kind == \"Item\" and type(id) == \"string\" and type(profile.Consumables) == \"table\" then\n"
         "⇥⇥⇥local have = whole(profile.Consumables[id])\n"
         "⇥⇥⇥profile.Consumables[id] = math.min(have + count, ConsumableConfig.MaxOwned)\n"
         "⇥⇥⇥item = string.format(\", %s x%d\", id, profile.Consumables[id] - have)\n"
         "⇥⇥elseif reward.Kind == \"Crate\" and type(id) == \"string\" and type(profile.Crates) == \"table\" then\n"
         "⇥⇥⇥local have = whole(profile.Crates[id])\n"
         "⇥⇥⇥profile.Crates[id] = math.min(have + count, CrateConfig.MaxOwned)\n"
         "⇥⇥⇥item = string.format(\", %s x%d\", id, profile.Crates[id] - have)\n"
         "⇥⇥end\n"
         "⇥end\n"
         "⇥local line = string.format(\"tier %d: +%d coins, +%d gems%s\", tier, coins, gems, item)\n"
         "⇥return if duplicate then line .. \" (a title already owned)\" else line, nil\n"
         "end\n"
         "\n"
         "--[[\n"
         f"⇥{NOTE} MissionsConfig.PayTiersAtNewSeason. Off (the default, today): nothing, and\n"
         "⇥the tiers a track reached but never claimed are lost when a new Track.Season replaces it (MissionsRules.prepare).\n"
         "⇥On: runs inside _write's one Update before MissionsRules.prepare, and only for a stored track of an EARLIER season\n"
         "⇥(one of a later season, a player coming from a newer server, is never paid). That season's list must be kept in\n"
         "⇥MissionsConfig.PastTracks[season] (its Tiers, TierXp and Rewards): a season not kept there, or a list\n"
         "⇥MissionsTrack.validate refuses, pays nothing (logged). Each tier that list's claim rule accepts (MissionsRules.check\n"
         "⇥on it: reached, not claimed) is paid what its claim pays (_payTier) and listed in `paid`; a tier left unpaid is\n"
         "⇥logged. prepare then replaces the track, so nothing is paid twice. Never throws (that would block the new season).\n"
         "]]\n"
         "function MissionsCore._payAtNewSeason(self: Core, player: any, profile: any, now: number, paid: { string })\n"
         "⇥local cfg = self._config\n"
         "⇥local missions = profile.Missions\n"
         "⇥if cfg.PayTiersAtNewSeason ~= true or type(missions) ~= \"table\" or type(missions.Track) ~= \"table\" then\n"
         "⇥⇥return\n"
         "⇥end\n"
         "⇥local track = missions.Track\n"
         "⇥local season = track.Season\n"
         "⇥if type(season) ~= \"number\" or season ~= season or season >= cfg.Track.Season then\n"
         "⇥⇥return -- not a new season (or a track from a newer server: never paid)\n"
         "⇥end\n"
         "⇥if whole(track.Xp) <= 0 or type(track.Claimed) ~= \"table\" or type(missions.Daily) ~= \"table\" then\n"
         "⇥⇥return -- no tier reached (or a broken track, which prepare replaces)\n"
         "⇥end\n"
         "⇥local name = tostring(player and player.Name)\n"
         "⇥local kept = if type(cfg.PastTracks) == \"table\" then cfg.PastTracks[season] else nil\n"
         "⇥if type(kept) ~= \"table\" or type(kept.Rewards) ~= \"table\" then\n"
         "⇥⇥local line = \"%s: the new season paid nothing for the season %s track (PayTiersAtNewSeason): MissionsConfig.PastTracks[%s] is not kept\"\n"
         "⇥⇥self:_log(true, line, name, tostring(season), tostring(season))\n"
         "⇥⇥return\n"
         "⇥end\n"
         "⇥local pastCfg: any = setmetatable({\n"
         "⇥⇥Track = { Season = season, Tiers = kept.Tiers, TierXp = kept.TierXp, Rewards = kept.Rewards },\n"
         "⇥}, { __index = cfg })\n"
         "⇥local checked, problems = pcall(MissionsTrack.validate, pastCfg)\n"
         "⇥if not checked or #problems > 0 then\n"
         "⇥⇥local line = \"%s: the new season paid nothing for the season %s track (PayTiersAtNewSeason): PastTracks[%s] is not a valid track: %s\"\n"
         "⇥⇥local why = if checked then table.concat(problems, \"; \") else tostring(problems)\n"
         "⇥⇥self:_log(true, line, name, tostring(season), tostring(season), why)\n"
         "⇥⇥return\n"
         "⇥end\n"
         "⇥for tier = 1, MissionsTrack.tierOf(track.Xp, pastCfg) do\n"
         "⇥⇥local allowed, _, grant = MissionsRules.check(missions, profile.Quests, \"Tier\", tier, now, pastCfg)\n"
         "⇥⇥if allowed and grant ~= nil then\n"
         "⇥⇥⇥local ran, line, why = pcall(self._payTier, self, profile, tier, grant, now, pastCfg)\n"
         "⇥⇥⇥if ran and line ~= nil then\n"
         "⇥⇥⇥⇥table.insert(paid, line)\n"
         "⇥⇥⇥else\n"
         "⇥⇥⇥⇥local problem = if ran then why else line\n"
         "⇥⇥⇥⇥self:_log(true, \"%s: the new season left season %s's tier %d unpaid: %s\", name, tostring(season), tier, tostring(problem))\n"
         "⇥⇥⇥end\n"
         "⇥⇥end\n"
         "⇥end\n"
         "end\n"),
    ]),
]

SPEC = '''--!strict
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
⇥local clock = Support.fakeClock(DAY0 + 5 * 3600)
⇥local server = Support.harness({ Clock = clock })
⇥local config = table.clone(MissionsConfig) :: any
⇥if nextSeason then
⇥⇥local track = table.clone(MissionsConfig.Track) :: any
⇥⇥track.Season = SEASON + 1
⇥⇥config.Track = track
⇥end
⇥if pay ~= nil then
⇥⇥config.PayTiersAtNewSeason = pay
⇥end
⇥if past ~= nil then
⇥⇥config.PastTracks = past
⇥end
⇥local lines: { string } = {}
⇥local core = MissionsCore.new({
⇥⇥Data = Support.dataAdapter(server.Manager, nil, {}),
⇥⇥Now = clock.Now,
⇥⇥Rotation = function(): any
⇥⇥⇥return { Modes = { TeamDeathmatch = true, CaptureTheFlag = true }, JumpPads = true }
⇥⇥end,
⇥⇥Gems = { check = Gems.check, add = Gems.add },
⇥⇥Config = config,
⇥⇥Log = Support.recordingLogger(lines),
⇥⇥MaxOwnedItems = 500,
⇥⇥CurrencyMax = ProgressionConfig.CurrencyMax,
⇥})
⇥return { Server = server, Core = core, Lines = lines }
end

local function data(env: Env, player: any): any
⇥return env.Server.Manager:GetData(player)
end

-- A player whose stored track is of `season` with `tiers` tiers reached and `claimed` claimed; today's six challenges.
local function join(env: Env, season: number, tiers: number, claimed: { number }): any
⇥local player = Support.load(env.Server, 6001)
⇥local slots: { any } = {}
⇥for _, template in { "Splats", "Turf", "HeadHits", "Damage", "CoinsEarned", "JumpPads" } do
⇥⇥table.insert(slots, MissionsDraw.makeSlot(template, nil) :: any)
⇥end
⇥local track = { Season = season, Xp = tiers * TIER_XP, Claimed = table.clone(claimed) }
⇥Support.set(env.Server, player, { Missions = MissionsStore.new(DAY, slots, {}, track) })
⇥return player
end

local function ownTitle(env: Env, player: any, id: string)
⇥local owned = table.clone(data(env, player).OwnedCosmetics)
⇥table.insert(owned, id)
⇥Support.set(env.Server, player, { OwnedCosmetics = owned })
end

local function range(from: number, to: number): { number }
⇥local list: { number } = {}
⇥for n = from, to do
⇥⇥table.insert(list, n)
⇥end
⇥return list
end

local function found(lines: { string }, text: string): boolean
⇥for _, line in lines do
⇥⇥if string.find(line, text, 1, true) ~= nil then
⇥⇥⇥return true
⇥⇥end
⇥end
⇥return false
end

-- What a profile gained between two copies: coins, gems, consumables, crates, titles.
local function gained(before: any, after: any): any
⇥local function counts(was: any, now: any): { [string]: number }
⇥⇥local out: { [string]: number } = {}
⇥⇥for id, n in now or {} do
⇥⇥⇥local change = (tonumber(n) or 0) - (tonumber((was or {})[id]) or 0)
⇥⇥⇥if change ~= 0 then
⇥⇥⇥⇥out[id] = change
⇥⇥⇥end
⇥⇥end
⇥⇥return out
⇥end
⇥local titles: { string } = {}
⇥for _, id in after.OwnedCosmetics do
⇥⇥if table.find(before.OwnedCosmetics, id) == nil then
⇥⇥⇥table.insert(titles, id)
⇥⇥end
⇥end
⇥table.sort(titles)
⇥return {
⇥⇥Coins = after.Currency - before.Currency,
⇥⇥Gems = Gems.get(after) - Gems.get(before),
⇥⇥Consumables = counts(before.Consumables, after.Consumables),
⇥⇥Crates = counts(before.Crates, after.Crates),
⇥⇥Titles = titles,
⇥}
end

local NOTHING = { Coins = 0, Gems = 0, Consumables = {}, Crates = {}, Titles = {} }

return function(t: TestKit.Context)
⇥t.describe("a new season and the old track's reached, unclaimed tiers (shared#43)", function()
⇥⇥t.it("is off today; every season PastTracks keeps is an earlier, valid track", function()
⇥⇥⇥t.expect(MissionsConfig.PayTiersAtNewSeason).toBe(false)
⇥⇥⇥t.expect(type(MissionsConfig.PastTracks)).toBe("table")
⇥⇥⇥for season, kept in MissionsConfig.PastTracks do
⇥⇥⇥⇥t.expect(season < SEASON).toBe(true)
⇥⇥⇥⇥local track = { Season = season, Tiers = kept.Tiers, TierXp = kept.TierXp, Rewards = kept.Rewards }
⇥⇥⇥⇥t.expect(table.concat(MissionsTrack.validate({ Track = track }), "; ")).toBe("")
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("off: the fresh track drops the reached, unclaimed tiers (today)", function()
⇥⇥⇥local env = newEnv(true, false, { [SEASON] = MissionsConfig.Track })
⇥⇥⇥local player = join(env, SEASON, 12, { 1, 2, 3 })
⇥⇥⇥local before = data(env, player)
⇥⇥⇥t.expect((env.Core:Ensure(player))).toBe(true)
⇥⇥⇥local after = data(env, player)
⇥⇥⇥t.expect(after.Missions.Track).toEqual({ Season = SEASON + 1, Xp = 0, Claimed = {} })
⇥⇥⇥t.expect(gained(before, after)).toEqual(NOTHING)
⇥⇥end)

⇥⇥t.it("on: each reached, unclaimed tier is paid exactly what its claim pays, once", function()
⇥⇥⇥-- tiers 10-16 claimed in the old season: a title, coins, a crate, coins, an item, gems, a title already owned
⇥⇥⇥local claimEnv = newEnv(false)
⇥⇥⇥local claimer = join(claimEnv, SEASON, 16, range(1, 9))
⇥⇥⇥ownTitle(claimEnv, claimer, "TidalWave")
⇥⇥⇥local claimBefore = data(claimEnv, claimer)
⇥⇥⇥for tier = 10, 16 do
⇥⇥⇥⇥local ok, result = claimEnv.Core:Claim(claimer, "Tier", tier)
⇥⇥⇥⇥if not ok then
⇥⇥⇥⇥⇥t.fail(string.format("tier %d refused: %s", tier, tostring(result.Reason)))
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥local claimedGain = gained(claimBefore, data(claimEnv, claimer))
⇥⇥⇥-- the same track left unclaimed when the next season starts, with the switch on and season 1's list kept
⇥⇥⇥local env = newEnv(true, true, { [SEASON] = MissionsConfig.Track })
⇥⇥⇥local player = join(env, SEASON, 16, range(1, 9))
⇥⇥⇥ownTitle(env, player, "TidalWave")
⇥⇥⇥local before = data(env, player)
⇥⇥⇥t.expect((env.Core:Ensure(player))).toBe(true)
⇥⇥⇥local after = data(env, player)
⇥⇥⇥t.expect(gained(before, after)).toEqual(claimedGain)
⇥⇥⇥t.expect(claimedGain.Titles).toEqual({ "FreshInk" })
⇥⇥⇥t.expect(claimedGain.Coins).toBe(250 + 300 + MissionsConfig.DuplicateTitleCoins)
⇥⇥⇥t.expect(after.Missions.Track).toEqual({ Season = SEASON + 1, Xp = 0, Claimed = {} })
⇥⇥⇥t.expect(found(env.Lines, "PayTiersAtNewSeason")).toBe(true)
⇥⇥⇥-- once: the next write finds the new season's track and pays nothing more
⇥⇥⇥t.expect((env.Core:Ensure(player))).toBe(true)
⇥⇥⇥t.expect(gained(after, data(env, player))).toEqual(NOTHING)
⇥⇥end)

⇥⇥t.it("on: a tier whose item can't be added is left unpaid (logged); the others are paid", function()
⇥⇥⇥local env = newEnv(true, true, { [SEASON] = MissionsConfig.Track })
⇥⇥⇥local player = join(env, SEASON, 14, range(1, 12)) -- 13 (300 coins) and 14 (a coin boost) unclaimed
⇥⇥⇥local consumables = table.clone(data(env, player).Consumables)
⇥⇥⇥consumables.CoinBoost = ConsumableConfig.MaxOwned
⇥⇥⇥Support.set(env.Server, player, { Consumables = consumables })
⇥⇥⇥local before = data(env, player)
⇥⇥⇥t.expect((env.Core:Ensure(player))).toBe(true)
⇥⇥⇥local after = data(env, player)
⇥⇥⇥t.expect(after.Currency).toBe(before.Currency + 300)
⇥⇥⇥t.expect(after.Consumables.CoinBoost).toBe(ConsumableConfig.MaxOwned)
⇥⇥⇥t.expect(found(env.Lines, "tier 14 unpaid")).toBe(true)
⇥⇥⇥t.expect(after.Missions.Track.Season).toBe(SEASON + 1)
⇥⇥end)

⇥⇥t.it("on: a season PastTracks does not keep pays nothing (logged); a later season's track is never paid", function()
⇥⇥⇥local env = newEnv(true, true, {})
⇥⇥⇥local player = join(env, SEASON, 12, {})
⇥⇥⇥local before = data(env, player)
⇥⇥⇥t.expect((env.Core:Ensure(player))).toBe(true)
⇥⇥⇥t.expect(gained(before, data(env, player))).toEqual(NOTHING)
⇥⇥⇥t.expect(found(env.Lines, "is not kept")).toBe(true)
⇥⇥⇥t.expect(data(env, player).Missions.Track.Season).toBe(SEASON + 1)
⇥⇥⇥-- a server a season behind (the player came from a newer one): never paid, even with that list kept
⇥⇥⇥local older = newEnv(false, true, { [SEASON + 1] = MissionsConfig.Track })
⇥⇥⇥local traveller = join(older, SEASON + 1, 12, {})
⇥⇥⇥local was = data(older, traveller)
⇥⇥⇥t.expect((older.Core:Ensure(traveller))).toBe(true)
⇥⇥⇥t.expect(gained(was, data(older, traveller))).toEqual(NOTHING)
⇥⇥⇥t.expect(found(older.Lines, "PayTiersAtNewSeason")).toBe(false)
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "SeasonTiers.spec", SPEC),
]
