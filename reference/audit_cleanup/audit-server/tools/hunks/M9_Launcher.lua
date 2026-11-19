-- path: ServerScriptService.Server.Services.MatchmakingService.Launcher
-- server_match#9: the launch yields (reserve, record) after the room's player list was taken: only players still in the
-- game are teleported (one who left in that window would fail the whole group teleport).
return {
	{ [==[⇥⇥if request.Kind == "Custom" and #request.Players > 0 then
⇥⇥⇥local teleported = options.Teleport:TeleportToReserved(request.Players, placeId, accessCode :: string, {]==], [==[⇥⇥if request.Kind == "Custom" and #request.Players > 0 then
⇥⇥⇥-- (audit 2026-11-12, server_match#9) only players still in the game (a real Player leaves the DataModel when it
⇥⇥⇥-- disconnects; spec fakes are plain tables): one who left while the launch yielded would fail the group teleport
⇥⇥⇥local present: { Player } = {}
⇥⇥⇥for _, player in request.Players do
⇥⇥⇥⇥if typeof(player) ~= "Instance" or player.Parent ~= nil then
⇥⇥⇥⇥⇥table.insert(present, player)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥if #present == 0 then
⇥⇥⇥⇥return false, nil, "TeleportFailed"
⇥⇥⇥end
⇥⇥⇥local teleported = options.Teleport:TeleportToReserved(present, placeId, accessCode :: string, {]==] },
}
