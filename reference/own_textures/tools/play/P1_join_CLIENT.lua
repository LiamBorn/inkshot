-- own-textures playtest (round 8): Client. Waits for the lobby, closes the bundle card, freezes the bots (before the
-- duel forms: a bot frozen mid-run slides into the sea), joins Duels 1v1. (From fps_polish/tools/live2/A_join.lua.)
local lp = game.Players.LocalPlayer
local C = lp.PlayerScripts.Client.Controllers
local RS = game:GetService("ReplicatedStorage")
local function bridge(name) local m = C:FindFirstChild(name) return m and m:FindFirstChild("DevBridge") end
local ab = bridge("AdminController")
local function admin(text) ab:Invoke("Open") task.wait(0.15) ab:Invoke("Type", text) task.wait(0.15) ab:Invoke("Run") task.wait(0.45) pcall(function() ab:Invoke("Close") end) end
local t0 = os.clock()
local function lobbyUp() local g = lp.PlayerGui:FindFirstChild("LobbyScreen") return g ~= nil and g.Enabled end
while not lobbyUp() and os.clock() - t0 < 60 do task.wait(0.5) end
task.wait(1.0)
local okC = pcall(function() return bridge("LobbyController"):Invoke("Press", { Screen = "MonetizationPackScreen", Path = "Screen.Bundle.CloseBtn" }) end)
task.wait(0.5)
admin("freezebots on")
local okJ, rJ = pcall(function() return bridge("MatchmakingController"):Invoke("Join", "Duels1v1") end)
return string.format("lobby after %.1fs | bundle closed %s | BotsFrozen=%s | join %s %s", os.clock() - t0, tostring(okC), tostring(RS:GetAttribute("BotsFrozen")), tostring(okJ), tostring(rJ))
