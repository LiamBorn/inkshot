-- Client: close the once-per-join bundle card if it is up, then queue Quick TDM (server s1_skip forms it at once)
local Players = game:GetService("Players")
local C = Players.LocalPlayer.PlayerScripts.Client.Controllers
local out = {}
pcall(function()
	local lb = C.LobbyController:FindFirstChild("DevBridge")
	if lb then
		table.insert(out, "bundle close: " .. tostring(lb:Invoke("Press", { Screen = "MonetizationPackScreen", Path = "Screen.Bundle.CloseBtn" })))
	end
end)
local bridge = C.MatchmakingController:FindFirstChild("DevBridge")
table.insert(out, "join: " .. tostring(bridge ~= nil and bridge:Invoke("Join", "QuickTeamDeathmatch")))
return table.concat(out, " | ")
