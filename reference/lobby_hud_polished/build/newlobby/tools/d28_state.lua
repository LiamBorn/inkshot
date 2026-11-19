-- d28_state.lua (Client, 2026-11-19, new lobby x TASKS D28): the lobby's quest rows with their TASKS task, and TASKS'
-- state (shown, phase, the selected card, the scroll). Read-only: the two controllers' DevBridges.
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local scripts = player:WaitForChild("PlayerScripts")
local lobby = scripts:FindFirstChild("LobbyController", true)
local pass = scripts:FindFirstChild("PassController", true)
local lobbyBridge = if lobby ~= nil then lobby:FindFirstChild("DevBridge") else nil
local passBridge = if pass ~= nil then pass:FindFirstChild("DevBridge") else nil
local out = {}
if lobbyBridge ~= nil then
	local ok, state = pcall(function()
		return lobbyBridge:Invoke("State")
	end)
	local m = if ok and type(state) == "table" and type(state.Lobby) == "table" then state.Lobby.Missions else nil
	if type(m) == "table" then
		for i, r in m.Rows or {} do
			table.insert(out, string.format("row %d  %s  | %s | %s", i, tostring(r.Task), tostring(r.Text), tostring(r.Count)))
		end
		local stats = m.Stats or {}
		table.insert(out, string.format("lobby: LastTask=%s Tasks=%s Clicks=%s", tostring(m.LastTask), tostring(stats.Tasks), tostring(stats.Clicks)))
	else
		table.insert(out, "lobby state: " .. tostring(state))
	end
else
	table.insert(out, "LobbyController DevBridge missing")
end
if passBridge ~= nil then
	local ok, res = pcall(function()
		return passBridge:Invoke("Missions", { Method = "Inspect" })
	end)
	local r = if ok and type(res) == "table" then res.Result else nil
	if type(r) == "table" then
		local picked = {}
		for _, row in r.Rows or {} do
			if row.Picked then
				table.insert(picked, tostring(row.Key) .. " (" .. tostring(row.Text) .. ")")
			end
		end
		table.insert(out, string.format("TASKS: design=%s shown=%s phase=%s selected=%s picked=%s scroll=%s / %s",
			tostring(r.Design), tostring(r.Shown), tostring(r.Phase), tostring(r.Selected), table.concat(picked, ", "),
			tostring(if type(r.Scroll) == "number" then math.floor(r.Scroll + 0.5) else r.Scroll),
			tostring(if type(r.MaxScroll) == "number" then math.floor(r.MaxScroll + 0.5) else r.MaxScroll)))
	else
		table.insert(out, "TASKS inspect: " .. tostring(ok) .. " " .. tostring(res))
	end
else
	table.insert(out, "PassController DevBridge missing")
end
local gui = player.PlayerGui:FindFirstChild("PassScreen")
table.insert(out, "PassScreen enabled=" .. tostring(gui ~= nil and (gui :: ScreenGui).Enabled))
return table.concat(out, "\n")
