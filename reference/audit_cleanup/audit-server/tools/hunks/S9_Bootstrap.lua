-- path: ServerScriptService.Server.Bootstrap
-- shared#9: a server whose boot failed doesn't keep players half-served: on a live server everyone here and everyone
-- who joins is kicked with a clear message (Studio keeps them, to debug the failure).
return {
	{ [==[if not ok then
⇥serverRoot:SetAttribute(BOOT.BootState, "Failed")
⇥serverRoot:SetAttribute(BOOT.BootError, tostring(result))
⇥ReplicatedStorage:SetAttribute(BOOT.ServerBootState, "Failed")
⇥error(result, 0)
end]==], [==[if not ok then
⇥serverRoot:SetAttribute(BOOT.BootState, "Failed")
⇥serverRoot:SetAttribute(BOOT.BootError, tostring(result))
⇥ReplicatedStorage:SetAttribute(BOOT.ServerBootState, "Failed")
⇥-- (audit 2026-11-12, shared#9) the services that did start keep running, so a failed boot would keep players on a
⇥-- half-working server (data loads, matches never start): on a live server everyone is sent off to rejoin a new one.
⇥-- Studio keeps them, to debug the failure.
⇥if not RunService:IsStudio() then
⇥⇥local Players = game:GetService("Players")
⇥⇥local message = "This server failed to start. Please rejoin to get a new server."
⇥⇥Players.PlayerAdded:Connect(function(player: Player)
⇥⇥⇥player:Kick(message)
⇥⇥end)
⇥⇥for _, player in Players:GetPlayers() do
⇥⇥⇥player:Kick(message)
⇥⇥end
⇥end
⇥error(result, 0)
end]==] },
}
