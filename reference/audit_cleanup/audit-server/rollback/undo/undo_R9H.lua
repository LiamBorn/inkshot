local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerScriptService.Server.Services.SecurityService.ValidationConfig", 3864009005, 82580827, {
	{ [==[⇥⇥-- (audit 2026-11-14, round 8b: the bot validation fast path) ON after the 10v10 bot A/B (MovementValidation 1.42 -> 0.62 ms per
⇥⇥-- frame, nothing visible changed: audit-server playtest_r8/RESULTS.md, row R8-9). false = the rollback.
⇥⇥BotFastPath = true,
]==], [==[⇥⇥BotFastPath = false,
]==] },
} },
{ "ServerStorage.Tests.Audit.Server.BotValidationFastPath.spec", 15794396, 289610013, {
	{ [==[⇥⇥-- (audit 2026-11-14, round 8b: the bot validation fast path) on since the round 8b A/B (row R8-9); false is the rollback
⇥⇥t.it("is on; a validator copies the switch; SetBotFastPath sets it and nil restores it; the service wires it", function()
⇥⇥⇥t.expect(V.BotFastPath).toBe(true)
⇥⇥⇥local validator: any = MovementValidator.new(function() end)
⇥⇥⇥t.expect(validator._botFastPath).toBe(true)
⇥⇥⇥validator:SetBotFastPath(false)
⇥⇥⇥t.expect(validator._botFastPath).toBe(false)
⇥⇥⇥validator:SetBotFastPath(nil)
⇥⇥⇥t.expect(validator._botFastPath).toBe(true)
]==], [==[⇥⇥t.it("is off today; a validator copies the switch; SetBotFastPath sets it and nil restores it; the service wires it", function()
⇥⇥⇥t.expect(V.BotFastPath).toBe(false)
⇥⇥⇥local validator: any = MovementValidator.new(function() end)
⇥⇥⇥t.expect(validator._botFastPath).toBe(false)
⇥⇥⇥validator:SetBotFastPath(true)
⇥⇥⇥t.expect(validator._botFastPath).toBe(true)
⇥⇥⇥validator:SetBotFastPath(nil)
⇥⇥⇥t.expect(validator._botFastPath).toBe(false)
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
