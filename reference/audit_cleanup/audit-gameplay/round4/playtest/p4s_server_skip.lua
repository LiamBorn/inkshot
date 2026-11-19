-- Round 4 measurement playtest, Server: skip the local search's real-player wait
local svc = nil
for _, d in game:GetService("ServerScriptService"):GetDescendants() do
	if d.Name == "MatchmakingService" and d:IsA("ModuleScript") then svc = d break end
end
local bridge = svc and svc:FindFirstChild("DevBridge")
if bridge == nil then return "no MatchmakingService DevBridge" end
local ok, r = pcall(function() return bridge:Invoke("Skip", { Seconds = 20 }) end)
return "skip: " .. tostring(ok) .. " " .. tostring(r)
