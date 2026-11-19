local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerScriptService.Server.Services.CrateService.CrateCore", 400624631, 1656282736, {
	{ [==[⇥⇥result.End = outcome.StartAt + CrateMath.duration(#outcome.Items, outcome.Best, outcome.CrateId)
⇥⇥-- (audit 2026-11-14, round 6: client_ui_meta#32) the coins after the open (the open's one write has landed)
⇥⇥local after = self._deps.Data.GetData(player)
⇥⇥if type(after) == "table" and type(after.Currency) == "number" then
⇥⇥⇥result.Balance = after.Currency
⇥⇥end
]==], [==[⇥⇥result.End = outcome.StartAt + CrateMath.duration(#outcome.Items, outcome.Best, outcome.CrateId)
]==] },
	{ [==[⇥      broadcast itself is unchanged (it goes out first).
⇥      (audit 2026-11-14, round 6: client_ui_meta#32) Balance (a successful open only): the opener's coins after the open, its
⇥      duplicate refunds included, so the crate show's coin chip shows the real balance, not a client-side sum.
]==], [==[⇥      broadcast itself is unchanged (it goes out first).
]==] },
	{ [==[⇥      opener; result = { Ok, Reason?, CrateId?, Count?, SessionId?, StartAt?, End?, Balance? } where StartAt / End are server
]==], [==[⇥      opener; result = { Ok, Reason?, CrateId?, Count?, SessionId?, StartAt?, End? } where StartAt / End are server
]==] },
} },
{ "ServerScriptService.Server.Services.CrateService", 2158420350, 903765179, {
	{ [==[⇥{ Kind = "CrateResult", Text, Data = { Ok, Reason?, CrateId, Count, SessionId?, StartAt?, End?, Balance? } } to the opener
⇥(audit 2026-11-14, round 6: client_ui_meta#32) Balance: the opener's coins after a successful open (duplicate refunds included).
]==], [==[⇥{ Kind = "CrateResult", Text, Data = { Ok, Reason?, CrateId, Count, SessionId?, StartAt?, End? } } to the opener
]==] },
} },
{ "ServerStorage.Tests.Inventory.RequestOpenCrate.spec", 3767057619, 3688294393, { -- (window E8) rebased: the live spec was 3688294393, not my old copy
	{ [==[⇥⇥⇥t.expect(w.Profiles[w.A].Crates.StreetPaint).toBe(7)
⇥⇥⇥-- (audit 2026-11-14, round 6: client_ui_meta#32) the balance is the stored coins after the open, duplicate refunds included
⇥⇥⇥t.expect(result.Balance).toBe(w.Profiles[w.A].Currency)
⇥⇥⇥t.expect(result.Balance >= 100).toBe(true)
]==], [==[⇥⇥⇥t.expect(w.Profiles[w.A].Crates.StreetPaint).toBe(7)
]==] },
	{ [==[⇥⇥⇥-- (audit 2026-11-14, round 6: client_ui_meta#32) Balance: the coins after the open
⇥⇥⇥t.expect(keysOf(result)).toEqual({ "Balance", "Count", "CrateId", "End", "Ok", "SessionId", "StartAt" })
]==], [==[⇥⇥⇥t.expect(keysOf(result)).toEqual({ "Count", "CrateId", "End", "Ok", "SessionId", "StartAt" })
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
