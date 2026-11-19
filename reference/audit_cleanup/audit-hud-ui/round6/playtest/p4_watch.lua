-- Client (playtest 4, the leave queue): the client lock as a lobby server has it (ServerRole "Lobby"), every L press
-- logged with the card's state (LeaveProbe4), and a 0.5 s watcher from the death on (LeaveWatch4, 16 s)
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local p = Players.LocalPlayer
local gui = p.PlayerGui
local bridge = p.PlayerScripts.Client.Controllers.UIController.DevBridge
RS:SetAttribute("ServerRole", "Lobby")
local function line(tag)
	local ok, v = pcall(function()
		return bridge:Invoke("Inspect")
	end)
	if not ok or type(v) ~= "table" then
		return tag .. " inspect failed"
	end
	local card = v.Splatted and v.Splatted.View
	local lobby = card and card.Lobby or {}
	local h = v.History or {}
	local died = gui:GetAttribute("ProbeDiedAt")
	local rec = RS.Combatants:FindFirstChild(tostring(p:GetAttribute("CombatantId")))
	return string.format("%s +%.2f alive=%s lobby=%s key=%s queued=%s respawn=%s row=%s/%s last=%s", tag,
		if type(died) == "number" then workspace:GetServerTimeNow() - died else -1, tostring(rec and rec:GetAttribute("Alive")),
		tostring(lobby.State), tostring(lobby.Key), tostring(lobby.Queued), tostring(v.Respawn and v.Respawn.Phase),
		tostring(v.Lobby and v.Lobby.Stage), tostring(v.Lobby and v.Lobby.Reason), tostring(h[#h]))
end
gui:SetAttribute("LeaveProbe4", "")
gui:SetAttribute("LeaveWatch4", "")
gui:SetAttribute("ProbeDiedAt", nil)
if gui:GetAttribute("LeaveProbe4On") ~= true then
	gui:SetAttribute("LeaveProbe4On", true)
	UIS.InputBegan:Connect(function(io, processed)
		if io.KeyCode == Enum.KeyCode.L then
			gui:SetAttribute("LeaveProbe4", (gui:GetAttribute("LeaveProbe4") or "") .. "[L processed=" .. tostring(processed) .. "] " .. line("key") .. "\n")
		end
	end)
	task.spawn(function()
		local wasAlive = true
		while gui.Parent do
			local rec = RS.Combatants:FindFirstChild(tostring(p:GetAttribute("CombatantId")))
			local alive = rec and rec:GetAttribute("Alive")
			if wasAlive and alive == false then
				gui:SetAttribute("ProbeDiedAt", workspace:GetServerTimeNow())
				task.spawn(function()
					local log = {}
					for _ = 1, 32 do
						table.insert(log, line("w"))
						gui:SetAttribute("LeaveWatch4", table.concat(log, "\n"))
						task.wait(0.5)
					end
				end)
			end
			wasAlive = alive ~= false
			task.wait(0.05)
		end
	end)
end
return "watch on; role " .. tostring(RS:GetAttribute("ServerRole")) .. "; lock attr " .. tostring(RS:GetAttribute("QuitCombatLock"))
