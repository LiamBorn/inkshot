-- Client (playtest 2): log EVERY L / pad Y press with the gates at the key and 0.6 s later (LeaveProbe3), numbered
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RS = game:GetService("ReplicatedStorage")
local p = Players.LocalPlayer
local gui = p.PlayerGui
local C = p.PlayerScripts.Client.Controllers
local function snap(tag)
	local ok, v = pcall(function()
		return C.UIController.DevBridge:Invoke("Inspect")
	end)
	if not ok or type(v) ~= "table" then
		return tag .. " inspect failed"
	end
	local sp = v.Splatted
	local lobby = if sp and sp.View then sp.View.Lobby else nil
	local hist = v.History or {}
	local tail = {}
	for i = math.max(1, #hist - 3), #hist do
		table.insert(tail, tostring(hist[i]))
	end
	local function en(name)
		local g = gui:FindFirstChild(name)
		return if g and g:IsA("ScreenGui") then tostring(g.Enabled) else "none"
	end
	local rec = RS.Combatants:FindFirstChild(tostring(p:GetAttribute("CombatantId")))
	local died = gui:GetAttribute("ProbeDiedAt")
	return string.format("%s +%.2f alive=%s HudAllowed=%s Showing=%s Lobby=%s Respawn=%s Equip=%s Row=%s/%s hist=[%s]",
		tag, if type(died) == "number" then workspace:GetServerTimeNow() - died else -1, tostring(rec and rec:GetAttribute("Alive")), tostring(v.HudAllowed),
		tostring(sp and sp.Showing), tostring(lobby and lobby.State), tostring(v.Respawn and v.Respawn.Phase), en("EquipScreen"),
		tostring(v.Lobby and v.Lobby.Stage), tostring(v.Lobby and v.Lobby.Reason), table.concat(tail, " ; "))
end
gui:SetAttribute("LeaveProbe3", "")
gui:SetAttribute("ProbeN", 0)
if gui:GetAttribute("LeaveProbe3On") ~= true then
	gui:SetAttribute("LeaveProbe3On", true)
	-- the death moment, for the +s column
	task.spawn(function()
		local wasAlive = true
		while gui.Parent do
			local rec = RS.Combatants:FindFirstChild(tostring(p:GetAttribute("CombatantId")))
			local alive = rec and rec:GetAttribute("Alive")
			if wasAlive and alive == false then
				gui:SetAttribute("ProbeDiedAt", workspace:GetServerTimeNow())
			end
			wasAlive = alive ~= false
			task.wait(0.05)
		end
	end)
	UIS.InputBegan:Connect(function(io, processed)
		if io.KeyCode ~= Enum.KeyCode.L and io.KeyCode ~= Enum.KeyCode.ButtonY then
			return
		end
		local n = (gui:GetAttribute("ProbeN") or 0) + 1
		gui:SetAttribute("ProbeN", n)
		local line = string.format("#%d %s processed=%s ", n, io.KeyCode.Name, tostring(processed)) .. snap("key")
		gui:SetAttribute("LeaveProbe3", (gui:GetAttribute("LeaveProbe3") or "") .. line .. "\n")
		task.delay(0.6, function()
			gui:SetAttribute("LeaveProbe3", (gui:GetAttribute("LeaveProbe3") or "") .. string.format("  #%d ", n) .. snap("+0.6") .. "\n")
		end)
	end)
end
return "recorder 3 on"
