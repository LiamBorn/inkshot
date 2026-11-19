-- path: ServerScriptService.Server.Services.MatchmakingService.MatchPlaceReceiver
-- High #4 (server_match#1): sentBack / onTrip are cleared when the player leaves this server and when they arrive again.
return {
	{ [==[⇥⇥local userId = player.UserId
⇥⇥if not members[userId] then
⇥⇥⇥local admit = options.Admit]==], [==[⇥⇥local userId = player.UserId
⇥⇥-- (audit 2026-11-12, server_match#1) an arrival is not on its way out: a player sent back earlier who came back into
⇥⇥-- this match (searched again, seated in this open match) plays here again
⇥⇥sentBack[tostring(userId)] = nil
⇥⇥onTrip[userId] = nil
⇥⇥if not members[userId] then
⇥⇥⇥local admit = options.Admit]==] },
	{ [==[⇥⇥⇥if sentBack[tostring(player.UserId)] == nil then
⇥⇥⇥⇥dropOut(player.UserId)
⇥⇥⇥end
⇥⇥⇥local current = vote]==], [==[⇥⇥⇥if sentBack[tostring(player.UserId)] == nil then
⇥⇥⇥⇥dropOut(player.UserId)
⇥⇥⇥end
⇥⇥⇥-- (audit 2026-11-12, server_match#1) gone from this server: no longer "sent back" or "on a trip" here, so a player
⇥⇥⇥-- who searches again and lands in this same open match counts again (playing(), the vote, LOBBY, the next match)
⇥⇥⇥sentBack[tostring(player.UserId)] = nil
⇥⇥⇥onTrip[player.UserId] = nil
⇥⇥⇥local current = vote]==] },
}
