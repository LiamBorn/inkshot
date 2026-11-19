-- Client: wait (<= 25 s) until the player is deployed, alive and the match is Playing
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local p = Players.LocalPlayer
local t0 = os.clock()
while os.clock() - t0 < 25 do
	local id = p:GetAttribute("CombatantId")
	local rec = if id ~= nil and RS:FindFirstChild("Combatants") then RS.Combatants:FindFirstChild(tostring(id)) else nil
	local phase = RS:GetAttribute("MatchPhase")
	if p:GetAttribute("Deployed") == true and rec ~= nil and rec:GetAttribute("Alive") == true and phase == "Playing" then
		return string.format("READY id=%s team=%s phase=%s after %.1f s", tostring(id), tostring(rec:GetAttribute("TeamId")), tostring(phase), os.clock() - t0)
	end
	task.wait(0.25)
end
return string.format("NOT YET deployed=%s id=%s phase=%s", tostring(p:GetAttribute("Deployed")), tostring(p:GetAttribute("CombatantId")), tostring(RS:GetAttribute("MatchPhase")))
