-- Round 4 perf pass: the lobby capture sequence (execute_luau, CLIENT datamodel, during a playtest). Runs in task.spawn and
-- returns at once; each capture's text goes to a LocalPlayer attribute R4P_<n> ("<label>\n<PerfCapture text>"), progress
-- on R4P_state. Screens open through LobbyController's own flow (DevBridge "Open" / "Back") so its apply() keeps them.
-- (the flow takes ROUTE names: Weapons, Shop, Inventory, Pass, Party, Gamemodes, UpdateList) TAG decides the labels: "before" / "after".
local TAG = "after"
local Players = game:GetService("Players")
local lp = Players.LocalPlayer
local controllers = lp:WaitForChild("PlayerScripts"):WaitForChild("Client"):WaitForChild("Controllers")
local diag = controllers:WaitForChild("DiagnosticsController"):WaitForChild("DevBridge", 10)
local lobby = controllers:WaitForChild("LobbyController"):WaitForChild("DevBridge", 10)
if diag == nil or lobby == nil then
	return "no DevBridge (diag " .. tostring(diag) .. ", lobby " .. tostring(lobby) .. ")"
end
local STEPS = {
	{ Label = "lobby-idle", Seconds = 20 },
	{ Label = "weapons", Open = "Weapons", Seconds = 10 },
	{ Label = "shop", Open = "Shop", Seconds = 10 },
	{ Label = "inventory", Open = "Inventory", Seconds = 10 },
	{ Label = "pass", Open = "Pass", Seconds = 10 },
	{ Label = "party", Open = "Party", Seconds = 10 },
	{ Label = "gamemodes", Open = "Gamemodes", Seconds = 10 },
	{ Label = "updatelist", Open = "UpdateList", Seconds = 10 },
}
for i = 1, #STEPS + 1 do
	lp:SetAttribute("R4P_" .. i, nil)
end
lp:SetAttribute("R4P_state", "running 0/" .. #STEPS)
task.spawn(function()
	for i, s in STEPS do
		local opened = "-"
		if s.Open ~= nil then
			local ok, res = pcall(function()
				return lobby:Invoke("Open", s.Open)
			end)
			task.wait(2.5) -- the open's wipe / pop settles
			local okS, state = pcall(function()
				return lobby:Invoke("State")
			end)
			local screen = if okS and type(state) == "table" and type(state.Presentation) == "table" then state.Presentation.Screen else nil
			opened = string.format("open ok=%s res=%s shown=%s", tostring(ok), tostring(res), tostring(screen))
		end
		local label = "r4-" .. TAG .. "-" .. s.Label
		local okB, errB = pcall(function()
			diag:Invoke("Begin", label)
		end)
		task.wait(s.Seconds)
		local okF, res = pcall(function()
			return diag:Invoke("Finish")
		end)
		local text = if okF and type(res) == "table" then tostring(res.Text) else ("FINISH FAILED " .. tostring(res) .. " / begin " .. tostring(okB) .. " " .. tostring(errB))
		lp:SetAttribute("R4P_" .. i, label .. "\n" .. opened .. "\n" .. text)
		if s.Open ~= nil then
			pcall(function()
				lobby:Invoke("Back")
			end)
			task.wait(2)
		end
		lp:SetAttribute("R4P_state", "running " .. i .. "/" .. #STEPS)
	end
	lp:SetAttribute("R4P_state", "done " .. #STEPS)
end)
return "started " .. #STEPS .. " captures (" .. TAG .. ")"
