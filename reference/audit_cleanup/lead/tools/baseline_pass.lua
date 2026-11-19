--!nocheck
-- Lead: baseline playtest after the Studio restart (2026-11-12). One "-- == N (Client|Server) ==" block per execute_luau.
-- Needs Studio as the FRONT window and both locks (.playtest_lock + audit .studio_lock).

-- == 1 (Client) loading done? fps ==
local player = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local frames = 0
local c = RunService.RenderStepped:Connect(function() frames += 1 end)
local t = os.clock()
while player:GetAttribute("LoadingDoneAt") == nil and not (player.PlayerGui:FindFirstChild("LobbyScreen") and player.PlayerGui.LobbyScreen.Enabled) and os.clock() - t < 15 do task.wait(0.25) end
task.wait(1)
c:Disconnect()
return string.format("%.0f fps, LoadingDoneAt %s, LobbyScreen %s", frames / math.max(os.clock() - t, 0.01), tostring(player:GetAttribute("LoadingDoneAt")), tostring(player.PlayerGui:FindFirstChild("LobbyScreen") and player.PlayerGui.LobbyScreen.Enabled))

-- == 2 (Client) close pop-ups, start the lobby capture ==
local player = game:GetService("Players").LocalPlayer
local Controllers = player.PlayerScripts.Client.Controllers
pcall(function() Controllers.LobbyController.DevBridge:Invoke("Press", { Screen = "MonetizationPackScreen", Path = "Screen.Bundle.CloseBtn" }) end)
local D = Controllers.DiagnosticsController.DevBridge
return tostring(D:Invoke("Begin", "hud-lobby"))

-- == 3 (Client) ~20 s later: finish the lobby capture ==
local D = game:GetService("Players").LocalPlayer.PlayerScripts.Client.Controllers.DiagnosticsController.DevBridge
local r = D:Invoke("Finish")
return game:GetService("HttpService"):JSONEncode(r)

-- == 4 (Client) join a bot duel ==
local Controllers = game:GetService("Players").LocalPlayer.PlayerScripts.Client.Controllers
local ok, result = pcall(function() return Controllers.MatchmakingController.DevBridge:Invoke("Join", "Duels1v1") end)
return "Join " .. tostring(ok) .. " " .. tostring(result)

-- == 5 (Server) skip the 12 s wait for a real player ==
return tostring(game.ServerScriptService.Server.Services.MatchmakingService.DevBridge:Invoke("Skip", { Seconds = 12 }))

-- == 6 (Client) deployed -> start the match capture ==
local player = game:GetService("Players").LocalPlayer
local t = os.clock()
while player:GetAttribute("Deployed") ~= true and os.clock() - t < 20 do task.wait(0.25) end
task.wait(2)
local D = player.PlayerScripts.Client.Controllers.DiagnosticsController.DevBridge
return string.format("deployed %s after %.1f s; begin %s", tostring(player:GetAttribute("Deployed")), os.clock() - t, tostring(D:Invoke("Begin", "hud-match")))

-- == 7 (Client) ~20 s later: finish the match capture + UI counts ==
local player = game:GetService("Players").LocalPlayer
local D = player.PlayerScripts.Client.Controllers.DiagnosticsController.DevBridge
local r = D:Invoke("Finish")
local droplets, ui = 0, 0
for _, d in player.PlayerGui:GetDescendants() do
	ui += 1
	if d.Name == "Droplet" then droplets += 1 end
end
return game:GetService("HttpService"):JSONEncode({ report = r, droplets = droplets, uiInstances = ui })
