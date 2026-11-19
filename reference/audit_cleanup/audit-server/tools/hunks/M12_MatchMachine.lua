-- path: ServerScriptService.Server.Services.MatchService.MatchMachine
-- server_match#12: a kill, its assists and its streak bonus count only when the victim is on the roster.
return {
	{ [==[⇥local involved = match.Roster[victimId] ~= nil
⇥if match.Roster[victimId] ~= nil then
⇥⇥self:_addStat(match, victimId, "Deaths", 1)
⇥end
⇥if isInteger(killerId) and killerId ~= victimId and match.Roster[killerId :: number] ~= nil then
⇥⇥involved = true]==], [==[⇥local involved = match.Roster[victimId] ~= nil
⇥-- (audit 2026-11-12, server_match#12) a splat counts for the killer (stats, weapon kills, streak, assists, the mode)
⇥-- only when the victim is on the roster: never for someone outside the match (a stray bot)
⇥local victimListed = involved
⇥if match.Roster[victimId] ~= nil then
⇥⇥self:_addStat(match, victimId, "Deaths", 1)
⇥end
⇥if victimListed and isInteger(killerId) and killerId ~= victimId and match.Roster[killerId :: number] ~= nil then
⇥⇥involved = true]==] },
	{ [==[⇥self:_writeStreak(match, victimId, 0) -- (2026-10-21, FinalGameplayHUD D11) every client sees the streak end
⇥if isInteger(killerId) and killerId ~= victimId and match.Roster[killerId :: number] ~= nil then]==], [==[⇥self:_writeStreak(match, victimId, 0) -- (2026-10-21, FinalGameplayHUD D11) every client sees the streak end
⇥if victimListed and isInteger(killerId) and killerId ~= victimId and match.Roster[killerId :: number] ~= nil then]==] },
	{ [==[⇥⇥⇥⇥if match.Roster[assistId] ~= nil then
⇥⇥⇥⇥⇥self:_addStat(match, assistId, "Assists", 1)]==], [==[⇥⇥⇥⇥if victimListed and match.Roster[assistId] ~= nil then
⇥⇥⇥⇥⇥self:_addStat(match, assistId, "Assists", 1)]==] },
}
