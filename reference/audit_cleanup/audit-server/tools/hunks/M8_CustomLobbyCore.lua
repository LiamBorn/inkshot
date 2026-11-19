-- path: ServerScriptService.Server.Services.MatchmakingService.CustomLobbyCore
-- server_match#8: one player opens at most one room per CREATE_COOLDOWN seconds (each Create / Close claims and releases
-- the code across servers in MemoryStore). server_match#9: no kick while the match is starting (the launch already took
-- the player list). Chained after the D4 reader hunk.
return {
	{ [==[local CustomLobbyCore = {}
CustomLobbyCore.__index = CustomLobbyCore
]==], [==[local CustomLobbyCore = {}
CustomLobbyCore.__index = CustomLobbyCore

-- (audit 2026-11-12, server_match#8) seconds between two rooms one player opens: every Create and Close claims or
-- releases the code across servers (about 3 MemoryStore calls), and the experience shares one MemoryStore budget
local CREATE_COOLDOWN = 5
]==] },
	{ [==[⇥_reconnect: { [number]: ReconnectRecord },
]==], [==[⇥_reconnect: { [number]: ReconnectRecord },
⇥_lastCreate: { [number]: number }, -- (audit 2026-11-12, server_match#8) UserId -> when they last opened a room
]==] },
	{ [==[⇥⇥_reconnect = {},
]==], [==[⇥⇥_reconnect = {},
⇥⇥_lastCreate = {},
]==] },
	{ [==[⇥if self._lobbyOf[host.UserId] ~= nil then
⇥⇥return nil, "AlreadyInLobby", nil
⇥end
⇥local code = self:_generateCode()]==], [==[⇥if self._lobbyOf[host.UserId] ~= nil then
⇥⇥return nil, "AlreadyInLobby", nil
⇥end
⇥-- (audit 2026-11-12, server_match#8) Create / Close spam can't burn the shared MemoryStore budget (a local code
⇥-- registry costs nothing: no cooldown there)
⇥local lastCreate = self._lastCreate[host.UserId]
⇥if self._codes.Kind == "MemoryStore" and lastCreate ~= nil and self._now() - lastCreate < CREATE_COOLDOWN then
⇥⇥return nil, "CreateCooldown", nil
⇥end
⇥local code = self:_generateCode()]==] },
	{ [==[⇥self._lobbies[code] = lobby
⇥self._lobbyOf[host.UserId] = code
]==], [==[⇥self._lobbies[code] = lobby
⇥self._lobbyOf[host.UserId] = code
⇥self._lastCreate[host.UserId] = self._now()
]==] },
	{ [==[⇥if targetUserId == host.UserId then
⇥⇥return false, "TargetIsSelf"
⇥end
]==], [==[⇥if targetUserId == host.UserId then
⇥⇥return false, "TargetIsSelf"
⇥end
⇥if lobby.State == "Starting" then
⇥⇥return false, "MatchInProgress" -- (audit 2026-11-12, server_match#9) the launch already took the player list
⇥end
]==] },
	{ [==[⇥self._attempts:Reset(userId)
end
]==], [==[⇥self._attempts:Reset(userId)
⇥self._lastCreate[userId] = nil
end
]==] },
}
