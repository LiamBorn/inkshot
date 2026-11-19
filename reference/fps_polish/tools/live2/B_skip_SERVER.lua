-- fps_polish live pass 2: Server datamodel.
local RS = game:GetService("ReplicatedStorage")
local b = game.ServerScriptService.Server.Services.MatchmakingService.DevBridge
local ok, r = pcall(function() return b:Invoke("Skip", { Seconds = 12 }) end)
local t0 = os.clock()
while RS:GetAttribute("MatchPhase") ~= "Playing" and os.clock() - t0 < 45 do task.wait(0.5) end
local p = game.Players:GetPlayers()[1]
return string.format("skip %s | phase %s after %.1fs | Deployed %s", tostring(ok), tostring(RS:GetAttribute("MatchPhase")), os.clock() - t0, tostring(p and p:GetAttribute("Deployed")))
