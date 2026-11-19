-- path: ServerScriptService.Server.Services.MatchmakingService.MatchPlaceReceiver
-- server_match#3: at the match end only this match's reconnect records go (members only grows). After MatchPlaceReceiver.lua.
return {
	{ [==[⇥⇥reconnect:ForgetAsync(everyone)
⇥end]==], [==[⇥⇥-- (audit 2026-11-12, server_match#3) only records of this match: a member who left and was sent on to another
⇥⇥-- match keeps the record for that one
⇥⇥reconnect:ForgetAsync(everyone, (record :: MatchRecord).MatchId)
⇥end]==] },
}
