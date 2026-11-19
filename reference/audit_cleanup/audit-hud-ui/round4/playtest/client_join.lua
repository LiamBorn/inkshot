-- Client: join a bot duel (the server Skip below cuts the 12 s wait for a real player)
local C = game:GetService("Players").LocalPlayer.PlayerScripts.Client.Controllers
local bridge = C.MatchmakingController:FindFirstChild("DevBridge")
return tostring(bridge ~= nil and bridge:Invoke("Join", "Duels1v1"))
