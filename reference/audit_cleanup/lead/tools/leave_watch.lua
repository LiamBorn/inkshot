-- Lead: the death screen's LOBBY state every 0.5 s for 30 s (from audit-hud-ui, 11-14). Run in a playtest CLIENT
-- execute_luau right before the splat; read back PlayerGui attribute LeaveWatch.
-- Fields: Splatted.View.Lobby.State / .Key (the key line), Respawn.Phase, Lobby.Stage / .Reason (the row), the last
-- History entry (the HUD's event log).
local p = game.Players.LocalPlayer
local bridge = p.PlayerScripts.Client.Controllers.UIController.DevBridge
p.PlayerGui:SetAttribute("LeaveWatch", "")
task.spawn(function()
	local log = {}
	for _ = 1, 60 do
		local ok, v = pcall(function() return bridge:Invoke("Inspect") end)
		if ok and type(v) == "table" then
			local card = v.Splatted and v.Splatted.View
			local lobby = card and card.Lobby or {}
			local h = v.History or {}
			table.insert(log, string.format("%.2f lobby=%s key=%s respawn=%s row=%s/%s last=%s", workspace:GetServerTimeNow(),
				tostring(lobby.State), tostring(lobby.Key), tostring(v.Respawn and v.Respawn.Phase),
				tostring(v.Lobby and v.Lobby.Stage), tostring(v.Lobby and v.Lobby.Reason), tostring(h[#h])))
			p.PlayerGui:SetAttribute("LeaveWatch", table.concat(log, "\n"))
		end
		task.wait(0.5)
	end
end)
return "leave watch started"
