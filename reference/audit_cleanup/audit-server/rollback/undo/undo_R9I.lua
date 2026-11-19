local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerStorage.Tests.Audit.Server.MovementPullBacks.spec", 2641977662, 2145092419, {
	{ [==[⇥⇥⇥local bot, botReports = setup()
⇥⇥⇥bot:SetServerDriven(ID, true, 0)
⇥⇥⇥bot:SetBotFastPath(false) -- (audit 2026-11-14, round 8b: the bot validation fast path) the validator as before it
⇥⇥⇥local botAt, botTime = run(bot, Id.KidGround, 10, 1, Vector3.zero, 0)
⇥⇥⇥t.expect((hover(bot, botAt, botTime, 5))).toBeNil()
⇥⇥⇥t.expect(count(botReports, "Movement.Flight")).toBeGreaterThanOrEqual(2)
⇥⇥⇥-- (audit 2026-11-14, round 8b: the bot validation fast path) on since round 8b: a bot's hover is neither reported nor pulled back
⇥⇥⇥local fastBot, fastReports = setup()
⇥⇥⇥fastBot:SetServerDriven(ID, true, 0)
⇥⇥⇥fastBot:SetBotFastPath(true)
⇥⇥⇥local fastAt, fastTime = run(fastBot, Id.KidGround, 10, 1, Vector3.zero, 0)
⇥⇥⇥t.expect((hover(fastBot, fastAt, fastTime, 5))).toBeNil()
⇥⇥⇥t.expect(count(fastReports, "Movement.Flight")).toBe(0)
⇥⇥end)
]==], [==[⇥⇥⇥local bot, botReports = setup()
⇥⇥⇥bot:SetServerDriven(ID, true, 0)
⇥⇥⇥local botAt, botTime = run(bot, Id.KidGround, 10, 1, Vector3.zero, 0)
⇥⇥⇥t.expect((hover(bot, botAt, botTime, 5))).toBeNil()
⇥⇥⇥t.expect(count(botReports, "Movement.Flight")).toBeGreaterThanOrEqual(2)
⇥⇥end)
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
