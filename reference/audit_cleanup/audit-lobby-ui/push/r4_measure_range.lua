-- Round 4 perf (execute_luau, CLIENT datamodel, during a measurement playtest): the Test Range capture. Opens the Weapons
-- screen through LobbyController's flow, presses its TEST button (DevBridge "Press"), waits for the range, captures 10 s
-- (PerfProbe labels "Showroom.Range", "Showroom", ...), then closes the room and goes Back. Result on LocalPlayer
-- attribute R4R_<TAG> ("<state>\n<capture text>").
local TAG = "before"
local lp = game:GetService("Players").LocalPlayer
local controllers = lp.PlayerScripts.Client.Controllers
local diag = controllers.DiagnosticsController:FindFirstChild("DevBridge")
local lobby = controllers.LobbyController:FindFirstChild("DevBridge")
lp:SetAttribute("R4R_" .. TAG, "running")
task.spawn(function()
	local notes = {}
	local ok1, r1 = pcall(function()
		return lobby:Invoke("Open", "Weapons")
	end)
	table.insert(notes, "open " .. tostring(ok1) .. " " .. tostring(r1))
	task.wait(2.5)
	local ok2, r2 = pcall(function()
		return lobby:Invoke("Press", { Screen = "WeaponsScreen", Path = "Final.Board.TestBtn" })
	end)
	table.insert(notes, "press TEST " .. tostring(ok2) .. " " .. tostring(r2))
	task.wait(6)
	local okS, state = pcall(function()
		return lobby:Invoke("Showroom.State")
	end)
	local stateText = "?"
	if okS and type(state) == "table" then
		local parts = {}
		for k, v in state do
			if type(v) ~= "table" then
				table.insert(parts, tostring(k) .. "=" .. tostring(v))
			end
		end
		table.sort(parts)
		stateText = table.concat(parts, " ")
	end
	table.insert(notes, "showroom " .. stateText)
	pcall(function()
		diag:Invoke("Begin", "r4-" .. TAG .. "-range")
	end)
	task.wait(10)
	local okF, fin = pcall(function()
		return diag:Invoke("Finish")
	end)
	pcall(function()
		lobby:Invoke("CloseRoom", false)
	end)
	task.wait(3)
	pcall(function()
		lobby:Invoke("Back")
	end)
	lp:SetAttribute("R4R_" .. TAG, table.concat(notes, "\n") .. "\n" .. (if okF and type(fin) == "table" then tostring(fin.Text) else "FINISH FAILED " .. tostring(fin)))
end)
return "range capture started (" .. TAG .. ")"
