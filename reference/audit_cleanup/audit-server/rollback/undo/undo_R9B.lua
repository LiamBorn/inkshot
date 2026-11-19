local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ReplicatedStorage.Shared.Config.BotConfig", 1843745451, 1707721788, {
	{ [==[⇥-- tactic modes already could). false = the bots as before (the rollback). It changes how bots play.
⇥-- (audit 2026-11-14, round 8: server_match#46) ON after the 10v10 bot A/B on TestingMap (audit-server CHANGES.md, Round 8; the user's
⇥-- go-ahead for what is left).
⇥QuirkFixes = true,
]==], [==[⇥-- tactic modes already could). false (the default, today) = the bots as before. It changes how bots play.
⇥QuirkFixes = false,
]==] },
} },
{ "ServerStorage.Tests.Audit.Server.BotQuirks.spec", 237913740, 1759896333, {
	{ [==[⇥⇥-- (audit 2026-11-14, round 8: server_match#46) on since round 8 (the 10v10 A/B); false is the rollback
⇥⇥t.it("are on; BotService wires the switch (the throw gate, the brain's world flag)", function()
⇥⇥⇥t.expect(BotConfig.QuirkFixes).toBe(true)
]==], [==[⇥⇥t.it("are off today; BotService wires the switch (the throw gate, the brain's world flag)", function()
⇥⇥⇥t.expect(BotConfig.QuirkFixes).toBe(false)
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
return table.concat(out, "\n")
