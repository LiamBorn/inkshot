-- Round 4 measurement playtest, Client: wait until deployed in the duel, then start the match capture
local RS = game:GetService("ReplicatedStorage")
local P = game:GetService("Players").LocalPlayer
local t0 = os.clock()
while os.clock() - t0 < 22 and P:GetAttribute("Deployed") ~= true do task.wait(0.5) end
if P:GetAttribute("Deployed") ~= true then return "not deployed yet after 22 s; phase=" .. tostring(RS:GetAttribute("MatchPhase")) end
task.wait(2)
local root = P.PlayerScripts.Client
local diag = root.Controllers.DiagnosticsController:FindFirstChild("DevBridge") :: BindableFunction
local paint = root.Rendering.PaintRenderer:FindFirstChild("DevBridge") :: BindableFunction
diag:Invoke("Begin", "r4-match")
paint:Invoke("BeginMeasure")
paint:Invoke("Profile", true)
local combatants = RS:FindFirstChild("Combatants")
return string.format("match capture started %s phase=%s mode=%s queue=%s size=%s combatants=%d", os.date("!%H:%M:%S"), tostring(RS:GetAttribute("MatchPhase")),
	tostring(RS:GetAttribute("ModeId")), tostring(RS:GetAttribute("MatchQueueId")), tostring(RS:GetAttribute("MatchSize")), if combatants then #combatants:GetChildren() else -1)
