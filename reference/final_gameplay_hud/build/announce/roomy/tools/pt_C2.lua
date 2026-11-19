local RS, Http = game:GetService("ReplicatedStorage"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local function J(v) local ok, s = pcall(Http.JSONEncode, Http, v) return if ok then s else "JSON error " .. tostring(s) end
local Lobby = CC:WaitForChild("LobbyController", 10):WaitForChild("DevBridge", 10)
local Modes = CC:WaitForChild("GamemodesController", 10):WaitForChild("DevBridge", 10)
task.spawn(function() Lobby:Invoke("Action", "Deploy") end) -- the lobby SPAWN: opens the Gamemodes screen (SpawnAction "Matchmaking")
local t0, st = os.clock(), nil
repeat
	task.wait(0.2)
	st = Modes:Invoke("State")
until (st.Shown and st.Bound) or os.clock() - t0 > 8
local how, answer = nil, nil
if st.Shown and st.Bound then
	how = "Press TeamDeathmatchCard"
	task.spawn(function() answer = Modes:Invoke("Press", "TeamDeathmatchCard") end)
else
	how = "Queue QuickTeamDeathmatch (the Gamemodes screen never showed)"
	task.spawn(function() answer = Modes:Invoke("Queue", "QuickTeamDeathmatch") end)
end
task.wait(0.6)
return J({
	How = how, GamemodesShown = st.Shown, Bound = st.Bound, WaitedS = os.clock() - t0,
	Answer = if type(answer) == "table" then { Ok = answer.Ok, Reason = answer.Reason } else "pending",
	Searching = st.Searching, Deployed = P:GetAttribute("Deployed"), ServerRole = RS:GetAttribute("ServerRole"),
})

