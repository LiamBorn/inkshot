local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerScriptService.Server.Services.SecurityService.ValidationConfig", 2555863884, 269411899, {
	{ [==[⇥⇥MinThrowInterval = 0.25, -- ClientTime spacing between accepted throws (s)
⇥⇥-- (audit 2026-11-13, round 4: shared#16) and by the server's clock: a player's throw must ARRIVE at least this long after their last
⇥⇥-- accepted one (s; 0 = off, the ClientTime-only check above). Two ClientTimes stamped at opposite edges of the clock
⇥⇥-- window pass that check while arriving together. 0.15 s under MinThrowInterval for network jitter; BombService checks
⇥⇥-- it after the live-match GrenadeCooldown, so inside a match the cooldown still answers first
⇥⇥MinThrowArrival = 0.1,
]==], [==[⇥⇥MinThrowInterval = 0.25, -- ClientTime spacing between accepted throws (s)
]==] },
} },
{ "ServerScriptService.Server.Services.BombService", 2291232961, 2756854562, {
	{ [==[⇥⇥grenadeLocks[id] = nil -- (2026-10-16) its record leaves with it
⇥⇥lastArrival[id] = nil -- (audit 2026-11-13, round 4: shared#16)
]==], [==[⇥⇥grenadeLocks[id] = nil -- (2026-10-16) its record leaves with it
]==] },
	{ [==[⇥cooldownOverride = enforced
end

-- (audit 2026-11-13, round 4: shared#16) Specs only: Validation.MinThrowArrival instead of the config (0 = off; nil restores it).
function BombService:_SetMinThrowArrival(seconds: number?)
⇥assert(RunService:IsStudio(), "BombService:_SetMinThrowArrival is a spec hook (Studio only)")
⇥arrivalOverride = seconds
end
]==], [==[⇥cooldownOverride = enforced
end
]==] },
	{ [==[⇥RequestGate.CommitTime(entry, STREAM, throw.ClientTime)
⇥lastArrival[combatantId] = time -- (audit 2026-11-13, round 4: shared#16)
]==], [==[⇥RequestGate.CommitTime(entry, STREAM, throw.ClientTime)
]==] },
	{ [==[⇥⇥return reject(combatantId, "Cooldown")
⇥end
⇥-- (audit 2026-11-13, round 4: shared#16) the spacing above trusts ClientTime, which may sit anywhere in the clock window: a player's
⇥-- throw must also ARRIVE MinThrowArrival s after their last accepted one (bots' times are the server's)
⇥local arrivalGap = if arrivalOverride ~= nil then arrivalOverride else VALIDATION.MinThrowArrival
⇥local lastAt = lastArrival[combatantId]
⇥if player ~= nil and arrivalGap > 0 and lastAt ~= nil and time - lastAt < arrivalGap then
⇥⇥report(player, "Bomb.Rate", "Low", string.format("arrived %.3f s after the last accepted throw", time - lastAt))
⇥⇥return reject(combatantId, "Rate")
⇥end
]==], [==[⇥⇥return reject(combatantId, "Cooldown")
⇥end
]==] },
	{ [==[local cooldownOverride: boolean? = nil
-- (audit 2026-11-13, round 4: shared#16) when each combatant's last accepted throw ARRIVED (server clock), and the spec override of
-- Validation.MinThrowArrival
local lastArrival: { [CombatantId]: number } = {}
local arrivalOverride: number? = nil
]==], [==[local cooldownOverride: boolean? = nil
]==] },
	{ [==[⇥cooldown (Cooldown, no report) -> a player's arrival spacing by the server's clock (Rate, Bomb.Rate Low;
⇥Validation.MinThrowArrival, spec hook :_SetMinThrowArrival; audit 2026-11-13, round 4: shared#16) -> origin vs
⇥the thrower's history (Origin, Bomb.Origin; an origin
]==], [==[⇥cooldown (Cooldown, no report) -> origin vs the thrower's history (Origin, Bomb.Origin; an origin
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
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "ThrowArrival.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("ThrowArrival.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
