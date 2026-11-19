local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerScriptService.Server.Services.MissionsService.MissionsRules", 24782510, 1410300245, {
	{ [==[⇥⇥stored.Track.Xp = addTrackXp(stored.Track, cfg.Xp.Special, cfg) -- (audit 2026-11-13, round 5: R5-17) never lowers a newer track
]==], [==[⇥⇥stored.Track.Xp = MissionsTrack.addXp(stored.Track.Xp, cfg.Xp.Special, cfg)
]==] },
	{ [==[⇥⇥stored.Track.Xp = addTrackXp(stored.Track, cfg.Xp.Daily, cfg) -- (audit 2026-11-13, round 5: R5-17) never lowers a newer track
]==], [==[⇥⇥stored.Track.Xp = MissionsTrack.addXp(stored.Track.Xp, cfg.Xp.Daily, cfg)
]==] },
	{ [==[⇥⇥local track = stored.Track
⇥⇥if trackAhead(track, cfg) then
⇥⇥⇥return false, "Error", nil -- (audit 2026-11-13, round 5: R5-17) another season's tiers: not claimable on this older server
⇥⇥end
⇥⇥if MissionsTrack.isClaimed(track, slot) then
]==], [==[⇥⇥local track = stored.Track
⇥⇥if MissionsTrack.isClaimed(track, slot) then
]==] },
	{ [==[⇥-- (audit 2026-11-13, round 5: R5-17) only forward: a missing, broken or earlier-season track becomes a fresh track of this
⇥-- season; a newer season's track (trackAhead) is kept as it is
⇥if type(missions.Track) ~= "table" or (missions.Track.Season ~= cfg.Track.Season and not trackAhead(missions.Track, cfg)) then
⇥⇥missions.Track = MissionsTrack.fresh(cfg)
]==], [==[⇥if type(missions.Track) ~= "table" or missions.Track.Season ~= cfg.Track.Season then
⇥⇥missions.Track = MissionsTrack.fresh(cfg)
]==] },
	{ [==[⇥-- (audit 2026-11-13, round 5: R5-17) a newer season's track is kept: no write for it
⇥if stored.Day ~= MissionsDay.dayOf(now, cfg) or (stored.Track.Season ~= cfg.Track.Season and not trackAhead(stored.Track, cfg)) then
]==], [==[⇥if stored.Day ~= MissionsDay.dayOf(now, cfg) or stored.Track.Season ~= cfg.Track.Season then
]==] },
	{ [==[local function isOpen(slot: any): boolean
⇥return slot.Claimed ~= true and whole(slot.Progress) < whole(slot.Target)
end

-- (audit 2026-11-13, round 5: R5-17) A stored track of a NEWER season than this server's config: the player came from an
-- updated server while this one still runs the old build. Only roll forward: such a track is never replaced here, its
-- tiers (another season's list) are not claimable here, and the XP this server adds never lowers it.
local function trackAhead(track: any, cfg: any): boolean
⇥local season = if type(track) == "table" then track.Season else nil
⇥return type(season) == "number" and season == season and season > cfg.Track.Season
end

-- (audit 2026-11-13, round 5: R5-17) The track XP a claim adds: capped at this season's top, as before; a newer season's track
-- gets the plain sum (its own server caps it), so an older server's lower cap never lowers it.
local function addTrackXp(track: any, amount: number, cfg: any): number
⇥if trackAhead(track, cfg) then
⇥⇥return whole(track.Xp) + whole(amount)
⇥end
⇥return MissionsTrack.addXp(track.Xp, amount, cfg)
end
]==], [==[local function isOpen(slot: any): boolean
⇥return slot.Claimed ~= true and whole(slot.Progress) < whole(slot.Target)
end
]==] },
	{ [==[⇥⇥    swapped and missing slots drawn again; a new Track.Season -> a fresh track. Returns whether it changed anything.
⇥⇥    (audit 2026-11-13, round 5: R5-17) only forward: a track of a NEWER season than this server's config (an old server on
⇥⇥    update day) is kept: never replaced, its tiers not claimable here, its XP never lowered by this server's cap.
]==], [==[⇥⇥    swapped and missing slots drawn again; a new Track.Season -> a fresh track. Returns whether it changed anything.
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
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "SeasonForward.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("SeasonForward.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
