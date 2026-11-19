local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ReplicatedStorage.Shared.Config.BotConfig", 1707721788, 585552970, {
	{ [==[⇥DefaultDifficulty = "Fresh", -- INKWAVE default "normal"
⇥-- (audit 2026-11-14, round 6: server_match#46) true: bots read the server's grenade throw cooldown (no throw is
⇥-- planned or solved while BombService would refuse it), Turf War bots skip spawn-protected enemies (the mode
⇥-- tactics already do), and a Turf War bot standing inside a zone its paths may not enter can path out of it (the
⇥-- tactic modes already could). false (the default, today) = the bots as before. It changes how bots play.
⇥QuirkFixes = false,
]==], [==[⇥DefaultDifficulty = "Fresh", -- INKWAVE default "normal"
]==] },
} },
{ "ServerScriptService.Server.Bots.BotActions", 842943935, 2583505220, {
	{ [==[-- (audit 2026-11-14, round 6: server_match#46) The server's throw cooldown still runs for `id` (BombService:GetGrenadeLockedUntil,
-- ServerTime, against ServerNow: BombService's own test), so a throw now would be refused ("Cooldown"). False when
-- the service has no such getter (spec fakes).
function BotActionsModule.BombLocked(actions: BotActions, id: number): boolean
⇥local services = actions._services
⇥local bombs = services.BombService
⇥if bombs == nil or type(bombs.GetGrenadeLockedUntil) ~= "function" then
⇥⇥return false
⇥end
⇥local lockedUntil = bombs:GetGrenadeLockedUntil(id)
⇥return type(lockedUntil) == "number" and services.ServerNow() < lockedUntil
end

-- Throws the sub weapon so it lands on `target`. `velocity` is the thrower's (inherited like the server).
]==], [==[-- Throws the sub weapon so it lands on `target`. `velocity` is the thrower's (inherited like the server).
]==] },
} },
{ "ServerScriptService.Server.Bots.BotBrain", 1353820217, 147722990, {
	{ [==[⇥⇥⇥⇥Tactics.Leaving(brain.Zone, now)
⇥⇥⇥)
⇥⇥elseif world.QuirkFixes == true then
⇥⇥⇥-- (audit 2026-11-14, round 6: server_match#46) Turf War too: never a spawn-protected enemy (shots would do nothing)
⇥⇥⇥candidates = withoutProtected(brain.Engageable, world.Enemies)
⇥⇥end
⇥⇥if Perception.Think(perception, profile, me.Feet, candidates, world.LineOfSight, world.Lookup, now, rng) then
]==], [==[⇥⇥⇥⇥Tactics.Leaving(brain.Zone, now)
⇥⇥⇥)
⇥⇥end
⇥⇥if Perception.Think(perception, profile, me.Feet, candidates, world.LineOfSight, world.Lookup, now, rng) then
]==] },
	{ [==[⇥⇥AllowClimb = allowClimb == true,
⇥}
end

-- (audit 2026-11-14, round 6: server_match#46) Specs: the options a bot's path searches use (blocked zone, ink costs, climbs).
BotBrain.PathOptions = pathOptions
]==], [==[⇥⇥AllowClimb = allowClimb == true,
⇥}
end
]==] },
	{ [==[⇥-- (audit 2026-11-14, round 6: server_match#46) with BotConfig.QuirkFixes (world.QuirkFixes) a Turf War bot may path out too
⇥if blocked ~= 0 and graph ~= nil and (Tactics.Profile(world.Tactic) ~= nil or world.QuirkFixes == true) then
]==], [==[⇥if blocked ~= 0 and graph ~= nil and Tactics.Profile(world.Tactic) ~= nil then
]==] },
	{ [==[-- (audit 2026-11-14, round 6: server_match#46) BotConfig.QuirkFixes in Turf War (no tactic): the enemies without the
-- spawn-protected ones (shots would do nothing), written into `out` (cleared first; the caller reuses it).
local function withoutProtected(out: { Candidate }, candidates: { Candidate }): { Candidate }
⇥table.clear(out)
⇥for _, candidate in candidates do
⇥⇥if candidate.Protected ~= true then
⇥⇥⇥table.insert(out, candidate)
⇥⇥end
⇥end
⇥return out
end

-- Path options: the enemy's spawn zone is blocked, ink-aware costs, climb edges only when allowed.
]==], [==[-- Path options: the enemy's spawn zone is blocked, ink-aware costs, climb edges only when allowed.
]==] },
	{ [==[⇥-- (Chat 45) the running mode's tactic (Tactics.ForMode: "Deathmatch", "Flag"); nil / "Turf" = INKWAVE's Turf War
⇥Tactic: string?,
⇥QuirkFixes: boolean?, -- (audit 2026-11-14, round 6: server_match#46) BotConfig.QuirkFixes (BotService copies it every tick)
}
]==], [==[⇥-- (Chat 45) the running mode's tactic (Tactics.ForMode: "Deathmatch", "Flag"); nil / "Turf" = INKWAVE's Turf War
⇥Tactic: string?,
}
]==] },
	{ [==[⇥the action. Turf War (no tactic) keeps every INKWAVE path below unchanged.
⇥(audit 2026-11-14, round 6: server_match#46) With BotConfig.QuirkFixes (WorldView.QuirkFixes; default off) Turf War also
⇥skips spawn-protected enemies, and a bot inside the zone its paths may not enter may path out of it.
]==], [==[⇥the action. Turf War (no tactic) keeps every INKWAVE path below unchanged.
]==] },
} },
{ "ServerScriptService.Server.Services.BotService", 1685925386, 118444804, {
	{ [==[⇥world.Tactic = context.Tactic
⇥world.QuirkFixes = BotConfig.QuirkFixes == true -- (audit 2026-11-14, round 6: server_match#46) the brain's Turf War fixes
end
]==], [==[⇥world.Tactic = context.Tactic
end
]==] },
	{ [==[⇥me.BombRules = if me.SubWeaponId ~= "" then BotActions.BombRules(me.SubWeaponId) else nil
⇥-- (audit 2026-11-14, round 6: server_match#46) BotConfig.QuirkFixes: no throw rules while the server's throw cooldown runs
⇥-- (BombService:GetGrenadeLockedUntil), so the brain neither plans nor solves a throw BombService would refuse
⇥if me.BombRules ~= nil and BotConfig.QuirkFixes == true and BotActions.BombLocked(actions, id) then
⇥⇥me.BombRules = nil
⇥end
]==], [==[⇥me.BombRules = if me.SubWeaponId ~= "" then BotActions.BombRules(me.SubWeaponId) else nil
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
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "BotQuirks.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("BotQuirks.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
