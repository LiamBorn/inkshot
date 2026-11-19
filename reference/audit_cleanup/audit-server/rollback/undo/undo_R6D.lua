local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ReplicatedStorage.Shared.Config.MatchConfig", 426803917, 1667121803, {
	{ [==[⇥MaxReasonLength = 64,

⇥-- (audit 2026-11-13, round 5: server_match#34) true: a player who presses QUIT MATCH gets the same results row as one who
⇥-- disconnects (Left = true: team, stats, score, played seconds, participation); what that row pays is
⇥-- ProgressionService's rule for a Left row. false = no row for quitters (today; Chat 27B)
⇥QuitResultsRow = false,
}
]==], [==[⇥MaxReasonLength = 64,
}
]==] },
	{ [==[⇥MaxReasonLength: number,
⇥QuitResultsRow: boolean?, -- (audit 2026-11-13, round 5: server_match#34) a QUIT MATCH quitter's results row (see the value)
}
]==], [==[⇥MaxReasonLength: number,
}
]==] },
} },
{ "ServerScriptService.Server.Services.MatchService.MatchMachine", 2291508799, 3537311669, {
	{ [==[⇥⇥if not present[id] and not match.Benched[id] and combatant ~= nil and combatant.Kind == "Player" then
⇥⇥⇥table.insert(leavers, id)
⇥⇥end
⇥end
⇥-- (audit 2026-11-13, round 5: server_match#34) MatchConfig.QuitResultsRow: a QUIT MATCH quitter (benched, still on the server) gets
⇥-- the same Left row as a player who disconnected; off (today) = no row (Chat 27B)
⇥if self._config.QuitResultsRow == true then
⇥⇥for id in match.Benched do
⇥⇥⇥local combatant = match.Departed[id]
⇥⇥⇥if not present[id] and match.Leavers[id] == nil and combatant ~= nil and combatant.Kind == "Player" then
⇥⇥⇥⇥table.insert(leavers, id)
⇥⇥⇥end
⇥⇥end
⇥end
⇥table.sort(leavers)
⇥for _, id in leavers do
⇥⇥local quitter = match.Departed[id] :: Combatant -- every id here has one (the filters above)
⇥⇥local info: LeaverInfo = match.Leavers[id]
⇥⇥⇥or { TeamId = quitter.TeamId, Name = displayNameOf(quitter), AvatarUserId = avatarOf(quitter) } -- (#34) as a leaver's
]==], [==[⇥⇥if not present[id] and not match.Benched[id] and combatant ~= nil and combatant.Kind == "Player" then
⇥⇥⇥table.insert(leavers, id)
⇥⇥end
⇥end
⇥table.sort(leavers)
⇥for _, id in leavers do
⇥⇥local info = match.Leavers[id]
]==] },
	{ [==[⇥none (Chat 27B: no rewards for them; audit 2026-11-13, round 5: server_match#34: with MatchConfig.QuitResultsRow they get the Left row a
⇥leaver gets) and neither do bots that were taken out (the rotation swaps bots
]==], [==[⇥none (Chat 27B: no rewards for them) and neither do bots that were taken out (the rotation swaps bots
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
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "QuitResults.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("QuitResults.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
