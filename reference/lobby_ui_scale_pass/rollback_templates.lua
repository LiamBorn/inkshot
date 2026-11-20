-- Lobby UI scale pass (2026-11-20): undo the template / attribute changes (the code changes have their own
-- push_r*_rollback.lua; order in CHANGES.md "Rollback"). DRY = true only reports. Run in Edit (execute_luau / command bar).
local DRY = true
local out = {}
local function act(what, fn)
	table.insert(out, (if DRY then "DRY " else "") .. what)
	if not DRY then
		fn()
	end
end
local tasks = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Tasks
act("PassController.Tasks SafeInsets " .. tostring(tasks:GetAttribute("SafeInsets")) .. " -> nil (TASKS lays out on the whole screen again)", function()
	tasks:SetAttribute("SafeInsets", nil)
end)
local lobby = game.StarterGui.UI.LobbyScreen
local q = lobby:GetAttribute("QuestsPhoneSizeBefore")
if q ~= nil then
	act("LobbyScreen QuestsPhoneSize " .. tostring(lobby:GetAttribute("QuestsPhoneSize")) .. " -> " .. tostring(q), function()
		lobby:SetAttribute("QuestsPhoneSize", q)
		lobby:SetAttribute("QuestsPhoneSizeBefore", nil)
	end)
end
for _, name in { "Hotbar", "SpawnBtn" } do
	local part = lobby.Screen:FindFirstChild(name)
	local x = part and part:GetAttribute("PositionXBefore")
	if x ~= nil then
		act("LobbyScreen.Screen." .. name .. " X " .. part.Position.X.Scale .. " -> " .. x, function()
			local p = part.Position
			part.Position = UDim2.new(x, p.X.Offset, p.Y.Scale, p.Y.Offset)
			part:SetAttribute("PositionXBefore", nil)
		end)
	end
end
return table.concat(out, "\n")
