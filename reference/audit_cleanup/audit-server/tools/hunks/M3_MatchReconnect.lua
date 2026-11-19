-- path: ServerScriptService.Server.Services.MatchmakingService.MatchReconnect
-- server_match#3: ForgetAsync(userIds, matchId?) removes only records of that match when a matchId is given.
return {
	{ [==[⇥ForgetAsync: (self: MatchReconnect, userIds: { number }) -> (),]==], [==[⇥ForgetAsync: (self: MatchReconnect, userIds: { number }, matchId: string?) -> (),]==] },
	{ [==[⇥function registry.ForgetAsync(_self: MatchReconnect, userIds: { number })
⇥⇥for _, userId in userIds do
⇥⇥⇥pcall(function()
⇥⇥⇥⇥map():RemoveAsync(tostring(userId))
⇥⇥⇥end)
⇥⇥end
⇥end]==], [==[⇥function registry.ForgetAsync(_self: MatchReconnect, userIds: { number }, matchId: string?)
⇥⇥for _, userId in userIds do
⇥⇥⇥pcall(function()
⇥⇥⇥⇥-- (audit 2026-11-12, server_match#3) with a matchId only that match's record goes: a player who moved on to
⇥⇥⇥⇥-- another match keeps the record that sends them back to it
⇥⇥⇥⇥if matchId ~= nil then
⇥⇥⇥⇥⇥local value = map():GetAsync(tostring(userId))
⇥⇥⇥⇥⇥if type(value) ~= "table" or value.MatchId ~= matchId then
⇥⇥⇥⇥⇥⇥return
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥end
⇥⇥⇥⇥map():RemoveAsync(tostring(userId))
⇥⇥⇥end)
⇥⇥end
⇥end]==] },
}
