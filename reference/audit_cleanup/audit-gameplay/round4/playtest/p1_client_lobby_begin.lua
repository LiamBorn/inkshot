-- Round 4 measurement playtest, Client: wait for the boot, then start the lobby capture (PerfCapture + PaintRenderer measure + SplatGenerator profile)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local P = Players.LocalPlayer
local t0 = os.clock()
while os.clock() - t0 < 20 do
	if P:GetAttribute("LoadingDoneAt") ~= nil or (P:FindFirstChild("PlayerGui") and P.PlayerGui:GetAttribute("LoadingDoneAt") ~= nil) then break end
	task.wait(0.5)
end
local root = P:WaitForChild("PlayerScripts"):WaitForChild("Client")
local function bridge(path: string): BindableFunction
	local cur: Instance = root
	for _, seg in string.split(path, "/") do cur = cur:WaitForChild(seg, 10) :: Instance end
	return cur:WaitForChild("DevBridge", 10) :: BindableFunction
end
local diag = bridge("Controllers/DiagnosticsController")
local paint = bridge("Rendering/PaintRenderer")
diag:Invoke("Begin", "r4-lobby")
paint:Invoke("BeginMeasure")
paint:Invoke("Profile", true)
local combatants = RS:FindFirstChild("Combatants")
return string.format("lobby capture started %s (waited %.1f s) phase=%s map=%s mode=%s combatants=%d deployed=%s loadingDone=%s",
	os.date("!%H:%M:%S"), os.clock() - t0, tostring(RS:GetAttribute("MatchPhase")), tostring(RS:GetAttribute("MapId") or RS:GetAttribute("ActiveMapId")),
	tostring(RS:GetAttribute("ModeId")), if combatants then #combatants:GetChildren() else -1, tostring(P:GetAttribute("Deployed")), tostring(P:GetAttribute("LoadingDoneAt")))
