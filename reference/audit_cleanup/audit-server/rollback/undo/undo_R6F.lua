local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ReplicatedStorage.Shared.Config.MissionsConfig", 2136537396, 1490306824, {
	{ [==[⇥⇥} :: { Reward }),
⇥}),
⇥-- (audit 2026-11-13, round 5: shared#43) earlier seasons' tracks by season number, for PayTiersAtNewSeason: when you
⇥-- raise Track.Season, first copy the old Track table here (PastTracks = { [1] = <season 1's Track> }) so its
⇥-- reached, unclaimed tiers are paid what that season promised. A season not kept here is paid nothing (logged).
⇥PastTracks = table.freeze({} :: { [number]: any }),
]==], [==[⇥⇥} :: { Reward }),
⇥}),
]==] },
	{ [==[⇥AutoPayAtRollover = false,
⇥-- (audit 2026-11-13, round 5: shared#43) a new Track.Season starts a fresh track. false (the default, today) = the
⇥-- tiers the old track reached but never claimed are lost then; true = that new season's one profile write first
⇥-- pays each of them exactly what its claim would (its coins, gems, item, crate or title), from the old season's
⇥-- list kept in PastTracks (below). A product choice: the user's to make.
⇥PayTiersAtNewSeason = false,
]==], [==[⇥AutoPayAtRollover = false,
]==] },
	{ [==[⇥                  starts a fresh track (XP and claims reset; nothing else).
⇥                  (audit 2026-11-13, round 5: shared#43) PayTiersAtNewSeason (default false): true pays the old
⇥                  track's reached, unclaimed tiers first, from its season's list kept in PastTracks.
]==], [==[⇥                  starts a fresh track (XP and claims reset; nothing else).
]==] },
} },
{ "ServerScriptService.Server.Services.MissionsService.MissionsCore", 3560214518, 79944721, {
	{ [==[local function ownsTitle(profile: any, id: string): boolean
⇥return type(profile.OwnedCosmetics) == "table" and table.find(profile.OwnedCosmetics, id) ~= nil
end

--[[
⇥(audit 2026-11-13, round 5: shared#43) One tier of an old season's track, paid at the new season: Claim's rules for
⇥a "Tier" grant, mirrored (keep the two in step; the Audit/Server/SeasonTiers spec compares them). A title already
⇥owned (or no room for it, or not a title) pays DuplicateTitleCoins instead; a tier's item or crate that can't be
⇥added (unknown, or the player already at the most a player can own) and gems Gems refuses leave the tier unpaid
⇥with nothing changed. Then the claimed mark, the coins (up to CurrencyMax) and the item, crate or title. Inside the
⇥caller's Update. Returns (what was paid, nil) or (nil, why the tier was left unpaid).
]]
function MissionsCore._payTier(self: Core, profile: any, tier: number, grant: any, now: number, cfg: any): (string?, string?)
⇥local coins = grant.Coins
⇥local gems = grant.Gems
⇥local reward = grant.Reward
⇥local duplicate = false
⇥if reward ~= nil and reward.Kind == "Title" then
⇥⇥local titleId = reward.ItemId :: string
⇥⇥local cosmetics = profile.OwnedCosmetics
⇥⇥local room = type(cosmetics) == "table" and #cosmetics < (self._deps.MaxOwnedItems or math.huge)
⇥⇥if ownsTitle(profile, titleId) or not room or not TitleConfig.IsTitle(titleId) then
⇥⇥⇥duplicate = true
⇥⇥⇥coins += whole(cfg.DuplicateTitleCoins)
⇥⇥end
⇥end
⇥-- the two grants that can refuse go first, so a refusal changes nothing
⇥if reward ~= nil and reward.Kind ~= "Title" and reward.Kind ~= "Coins" and reward.Kind ~= "Gems" then
⇥⇥local rewardId = reward.ItemId
⇥⇥local itemRoom = 0
⇥⇥if reward.Kind == "Item" and ConsumableConfig.IsItem(rewardId) and type(profile.Consumables) == "table" then
⇥⇥⇥itemRoom = ConsumableConfig.MaxOwned - whole(profile.Consumables[rewardId])
⇥⇥elseif reward.Kind == "Crate" and CrateConfig.IsCrate(rewardId) and type(profile.Crates) == "table" then
⇥⇥⇥itemRoom = CrateConfig.MaxOwned - whole(profile.Crates[rewardId])
⇥⇥end
⇥⇥if itemRoom <= 0 then
⇥⇥⇥local why = "its %s %s can't be added (unknown, or already at the most a player can own)"
⇥⇥⇥return nil, string.format(why, tostring(reward.Kind), tostring(rewardId))
⇥⇥end
⇥end
⇥if gems > 0 then
⇥⇥-- the claim's Gems path; a refusal changes nothing (DataService/Gems)
⇥⇥local added, problem = self._deps.Gems.add(profile, gems)
⇥⇥if not added then
⇥⇥⇥return nil, "Gems refused: " .. tostring(problem)
⇥⇥end
⇥end
⇥-- everything below changes the profile; nothing below can refuse
⇥MissionsRules.mark(profile.Missions, "Tier", tier, now, cfg)
⇥if coins > 0 then
⇥⇥local cap = self._deps.CurrencyMax or 1e9
⇥⇥profile.Currency = math.clamp(math.floor(profile.Currency + coins), 0, cap)
⇥end
⇥local item = ""
⇥if reward ~= nil then
⇥⇥local id = reward.ItemId
⇥⇥local count = math.max(1, whole(reward.Amount))
⇥⇥if reward.Kind == "Title" and not duplicate and type(id) == "string" then
⇥⇥⇥table.insert(profile.OwnedCosmetics, id)
⇥⇥⇥item = ", title " .. id
⇥⇥elseif reward.Kind == "Item" and type(id) == "string" and type(profile.Consumables) == "table" then
⇥⇥⇥local have = whole(profile.Consumables[id])
⇥⇥⇥profile.Consumables[id] = math.min(have + count, ConsumableConfig.MaxOwned)
⇥⇥⇥item = string.format(", %s x%d", id, profile.Consumables[id] - have)
⇥⇥elseif reward.Kind == "Crate" and type(id) == "string" and type(profile.Crates) == "table" then
⇥⇥⇥local have = whole(profile.Crates[id])
⇥⇥⇥profile.Crates[id] = math.min(have + count, CrateConfig.MaxOwned)
⇥⇥⇥item = string.format(", %s x%d", id, profile.Crates[id] - have)
⇥⇥end
⇥end
⇥local line = string.format("tier %d: +%d coins, +%d gems%s", tier, coins, gems, item)
⇥return if duplicate then line .. " (a title already owned)" else line, nil
end

--[[
⇥(audit 2026-11-13, round 5: shared#43) MissionsConfig.PayTiersAtNewSeason. Off (the default, today): nothing, and
⇥the tiers a track reached but never claimed are lost when a new Track.Season replaces it (MissionsRules.prepare).
⇥On: runs inside _write's one Update before MissionsRules.prepare, and only for a stored track of an EARLIER season
⇥(one of a later season, a player coming from a newer server, is never paid). That season's list must be kept in
⇥MissionsConfig.PastTracks[season] (its Tiers, TierXp and Rewards): a season not kept there, or a list
⇥MissionsTrack.validate refuses, pays nothing (logged). Each tier that list's claim rule accepts (MissionsRules.check
⇥on it: reached, not claimed) is paid what its claim pays (_payTier) and listed in `paid`; a tier left unpaid is
⇥logged. prepare then replaces the track, so nothing is paid twice. Never throws (that would block the new season).
]]
function MissionsCore._payAtNewSeason(self: Core, player: any, profile: any, now: number, paid: { string })
⇥local cfg = self._config
⇥local missions = profile.Missions
⇥if cfg.PayTiersAtNewSeason ~= true or type(missions) ~= "table" or type(missions.Track) ~= "table" then
⇥⇥return
⇥end
⇥local track = missions.Track
⇥local season = track.Season
⇥if type(season) ~= "number" or season ~= season or season >= cfg.Track.Season then
⇥⇥return -- not a new season (or a track from a newer server: never paid)
⇥end
⇥if whole(track.Xp) <= 0 or type(track.Claimed) ~= "table" or type(missions.Daily) ~= "table" then
⇥⇥return -- no tier reached (or a broken track, which prepare replaces)
⇥end
⇥local name = tostring(player and player.Name)
⇥local kept = if type(cfg.PastTracks) == "table" then cfg.PastTracks[season] else nil
⇥if type(kept) ~= "table" or type(kept.Rewards) ~= "table" then
⇥⇥local line = "%s: the new season paid nothing for the season %s track (PayTiersAtNewSeason): MissionsConfig.PastTracks[%s] is not kept"
⇥⇥self:_log(true, line, name, tostring(season), tostring(season))
⇥⇥return
⇥end
⇥local pastCfg: any = setmetatable({
⇥⇥Track = { Season = season, Tiers = kept.Tiers, TierXp = kept.TierXp, Rewards = kept.Rewards },
⇥}, { __index = cfg })
⇥local checked, problems = pcall(MissionsTrack.validate, pastCfg)
⇥if not checked or #problems > 0 then
⇥⇥local line = "%s: the new season paid nothing for the season %s track (PayTiersAtNewSeason): PastTracks[%s] is not a valid track: %s"
⇥⇥local why = if checked then table.concat(problems, "; ") else tostring(problems)
⇥⇥self:_log(true, line, name, tostring(season), tostring(season), why)
⇥⇥return
⇥end
⇥for tier = 1, MissionsTrack.tierOf(track.Xp, pastCfg) do
⇥⇥local allowed, _, grant = MissionsRules.check(missions, profile.Quests, "Tier", tier, now, pastCfg)
⇥⇥if allowed and grant ~= nil then
⇥⇥⇥local ran, line, why = pcall(self._payTier, self, profile, tier, grant, now, pastCfg)
⇥⇥⇥if ran and line ~= nil then
⇥⇥⇥⇥table.insert(paid, line)
⇥⇥⇥else
⇥⇥⇥⇥local problem = if ran then why else line
⇥⇥⇥⇥self:_log(true, "%s: the new season left season %s's tier %d unpaid: %s", name, tostring(season), tier, tostring(problem))
⇥⇥⇥end
⇥⇥end
⇥end
end
]==], [==[local function ownsTitle(profile: any, id: string): boolean
⇥return type(profile.OwnedCosmetics) == "table" and table.find(profile.OwnedCosmetics, id) ~= nil
end
]==] },
	{ [==[⇥⇥⇥table.concat(autoPaid, "; ")
⇥⇥)
⇥end
⇥if #seasonPaid > 0 then
⇥⇥-- (audit 2026-11-13, round 5: shared#43) paid at the new season: saved soon, as a claim is
⇥⇥self._deps.Data.RequestSave(player)
⇥⇥self:_log(
⇥⇥⇥false,
⇥⇥⇥"%s (%s): the new season paid the old track's reached, unclaimed tiers (PayTiersAtNewSeason): %s",
⇥⇥⇥tostring(player and player.Name),
⇥⇥⇥tostring(player and player.UserId),
⇥⇥⇥table.concat(seasonPaid, "; ")
⇥⇥)
⇥end
⇥return true, nil
end
]==], [==[⇥⇥⇥table.concat(autoPaid, "; ")
⇥⇥)
⇥end
⇥return true, nil
end
]==] },
	{ [==[⇥local autoPaid: { string } = {} -- (audit 2026-11-13, round 4: server_meta#40) what the rollover paid
⇥local seasonPaid: { string } = {} -- (audit 2026-11-13, round 5: shared#43) what the new season paid
⇥local ok, why = self._deps.Data.Update(player, function(profile: any)
⇥⇥table.clear(autoPaid)
⇥⇥table.clear(seasonPaid)
⇥⇥-- (audit 2026-11-13, round 4: server_meta#40) AutoPayAtRollover: before prepare redraws the day
⇥⇥self:_payAtRollover(player, profile, now, autoPaid)
⇥⇥-- (audit 2026-11-13, round 5: shared#43) PayTiersAtNewSeason: before prepare replaces an earlier season's track,
⇥⇥-- after the rollover's pay (whose track XP counts toward its tiers)
⇥⇥self:_payAtNewSeason(player, profile, now, seasonPaid)
⇥⇥MissionsRules.prepare(profile, userId, now, context, self._config)
]==], [==[⇥local autoPaid: { string } = {} -- (audit 2026-11-13, round 4: server_meta#40) what the rollover paid
⇥local ok, why = self._deps.Data.Update(player, function(profile: any)
⇥⇥table.clear(autoPaid)
⇥⇥-- (audit 2026-11-13, round 4: server_meta#40) AutoPayAtRollover: before prepare redraws the day
⇥⇥self:_payAtRollover(player, profile, now, autoPaid)
⇥⇥MissionsRules.prepare(profile, userId, now, context, self._config)
]==] },
	{ [==[⇥(_payAtRollover) comes first in the same Update; once written, what it paid is logged and saved soon.
⇥(audit 2026-11-13, round 5: shared#43) With PayTiersAtNewSeason on, the new season's pay (_payAtNewSeason) comes next,
⇥the same way.
]]
]==], [==[⇥(_payAtRollover) comes first in the same Update; once written, what it paid is logged and saved soon.
]]
]==] },
	{ [==[⇥that same Update first pays the finished, unclaimed dailies of the day it rolls over (_payAtRollover).
⇥(audit 2026-11-13, round 5: shared#43) MissionsConfig.PayTiersAtNewSeason (default false): when on, that same Update
⇥then pays the reached, unclaimed tiers of a track a new Track.Season replaces (_payAtNewSeason; the old season's
⇥list from MissionsConfig.PastTracks).
]==], [==[⇥that same Update first pays the finished, unclaimed dailies of the day it rolls over (_payAtRollover).
]==] },
} },
}
for _, j in jobs do
	local r = H.splice(j[1], j[2], j[4], false)
	local want = "-> " .. tostring(j[3])
	assert(string.sub(r, -#want) == want, "unexpected: " .. r)
end
for _, j in jobs do
	table.insert(out, H.splice(j[1], j[2], j[4], true))
end
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "SeasonTiers.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("SeasonTiers.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
