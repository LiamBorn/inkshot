-- Round 4 measurement playtest, Client: queue a bot duel (the Server call p4s skips the 12 s real-player wait)
local P = game:GetService("Players").LocalPlayer
local mm = P.PlayerScripts.Client.Controllers.MatchmakingController:FindFirstChild("DevBridge") :: BindableFunction
local ok, r = pcall(function() return mm:Invoke("Join", "Duels1v1") end)
return "join: " .. tostring(ok) .. " " .. tostring(r)
