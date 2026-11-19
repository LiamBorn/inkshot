-- Server: cut the 12 s wait for a real player and form the match now
local mm = game:GetService("ServerScriptService").Server.Services.MatchmakingService
local bridge = mm:FindFirstChild("DevBridge")
if bridge == nil then return "no MatchmakingService.DevBridge" end
local ok, r = pcall(function() return bridge:Invoke("Skip", { Seconds = 15 }) end)
local ok2, r2 = pcall(function() return bridge:Invoke("Form") end)
return "skip " .. tostring(ok) .. " " .. tostring(r) .. " | form " .. tostring(ok2) .. " " .. tostring(r2)
