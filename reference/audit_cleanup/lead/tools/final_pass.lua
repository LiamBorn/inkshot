--!nocheck
-- Lead: final live pass after the audit batch (2026-11-12). One "-- == N (Client|Server) ==" block per execute_luau.
-- Needs Studio in FRONT with the display on, and both locks (.playtest_lock + audit .studio_lock).

-- == 1 (Client) boot: wait for the lobby, count fps ==
local player = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local frames = 0
local c = RunService.RenderStepped:Connect(function() frames += 1 end)
local t = os.clock()
while not (player.PlayerGui:FindFirstChild("LobbyScreen") and player.PlayerGui.LobbyScreen.Enabled) and os.clock() - t < 20 do task.wait(0.25) end
task.wait(1)
c:Disconnect()
return string.format("%.0f fps, LobbyScreen %s after %.1f s", frames / math.max(os.clock() - t, 0.01), tostring(player.PlayerGui:FindFirstChild("LobbyScreen") and player.PlayerGui.LobbyScreen.Enabled), os.clock() - t)

-- == 2 (Client) close pop-ups, start the lobby capture ("after") ==
local player = game:GetService("Players").LocalPlayer
local Controllers = player.PlayerScripts.Client.Controllers
pcall(function() Controllers.LobbyController.DevBridge:Invoke("Press", { Screen = "MonetizationPackScreen", Path = "Screen.Bundle.CloseBtn" }) end)
return tostring(Controllers.DiagnosticsController.DevBridge:Invoke("Begin", "hud-lobby-after"))

-- == 3 (Client) ~25 s later: finish; report the two HUD rows ==
local D = game:GetService("Players").LocalPlayer.PlayerScripts.Client.Controllers.DiagnosticsController.DevBridge
local r = D:Invoke("Finish")
local out = {}
for _, row in (r.Report and r.Report.Labels or {}) do
	if row.Label == "UIController.MatchHud" or row.Label == "UIController.Menus" then
		table.insert(out, string.format("%s %.3f ms/f, %.2f ms/s, max %.1f, calls %d", row.Label, row.AvgMsPerFrame, row.TotalMs / math.max(r.Report.Seconds or 1, 0.01), row.MaxMs, row.Calls))
	end
end
local text = type(r.Text) == "string" and string.match(r.Text, "^[^\n]*\n[^\n]*\n[^\n]*\n[^\n]*") or ""
return table.concat(out, " | ") .. "\n" .. text

-- == 4 (Client) join a bot duel ==
local Controllers = game:GetService("Players").LocalPlayer.PlayerScripts.Client.Controllers
local ok, result = pcall(function() return Controllers.MatchmakingController.DevBridge:Invoke("Join", "Duels1v1") end)
return "Join " .. tostring(ok) .. " " .. tostring(result)

-- == 5 (Server) skip the wait for a real player ==
return tostring(game.ServerScriptService.Server.Services.MatchmakingService.DevBridge:Invoke("Skip", { Seconds = 12 }))

-- == 6 (Client) wait for Playing, then start the match capture ==
local player = game:GetService("Players").LocalPlayer
local RS = game:GetService("ReplicatedStorage")
local t = os.clock()
while RS:GetAttribute("MatchPhase") ~= "Playing" and os.clock() - t < 22 do task.wait(0.25) end
task.wait(2)
local D = player.PlayerScripts.Client.Controllers.DiagnosticsController.DevBridge
return string.format("phase %s after %.1f s; begin %s", tostring(RS:GetAttribute("MatchPhase")), os.clock() - t, tostring(D:Invoke("Begin", "hud-match-after")))

-- == 7 (Client) ~20 s later: finish the match capture, UI + Droplet counts ==
local player = game:GetService("Players").LocalPlayer
local D = player.PlayerScripts.Client.Controllers.DiagnosticsController.DevBridge
local r = D:Invoke("Finish")
local out = {}
for _, row in (r.Report and r.Report.Labels or {}) do
	if row.Label == "UIController.MatchHud" or row.Label == "UIController.Menus" then
		table.insert(out, string.format("%s %.3f ms/f, max %.1f, calls %d", row.Label, row.AvgMsPerFrame, row.MaxMs, row.Calls))
	end
end
local droplets, ui = 0, 0
for _, d in player.PlayerGui:GetDescendants() do
	ui += 1
	if d.Name == "Droplet" then droplets += 1 end
end
local text = type(r.Text) == "string" and string.match(r.Text, "^[^\n]*\n[^\n]*\n[^\n]*\n[^\n]*") or ""
return table.concat(out, " | ") .. string.format("\nDroplets %d, PlayerGui %d\n", droplets, ui) .. text

-- == 8 (Client) count Droplet frames (run after each respawn / wipe) ==
local n = 0
for _, d in game:GetService("Players").LocalPlayer.PlayerGui:GetDescendants() do if d.Name == "Droplet" then n += 1 end end
return "Droplets " .. n
