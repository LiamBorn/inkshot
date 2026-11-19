--[[
	Live watcher (2026-10-11, CTF capture with the own flag gone). Paste as a TEMPORARY Script
	(Archivable = false) under ServerScriptService on the SERVER datamodel at the start of a CTF
	round (bots only is fine). Every capture is logged with the state of the CAPTURER'S OWN flag at
	that moment; "own flag Carried / Dropped" lines prove a real carrier (bot or player) scored while
	its flag was gone. ServerStorage attribute "CtfCaptures" (one line per capture) + output lines.
]]

local ServerStorage = game:GetService("ServerStorage")
local Objectives = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService)

local lines = {}
local away = 0
Objectives.ObjectiveEvent:Connect(function(event: any)
	if event.Kind ~= "FlagCaptured" then
		return
	end
	local ownStatus = "?"
	for _, id in Objectives:GetObjectiveIds() do
		local state = Objectives:GetObjectiveState(id)
		if state ~= nil and state.TeamId == event.TeamId then
			ownStatus = tostring(state.Status)
		end
	end
	if ownStatus ~= "Home" then
		away += 1
	end
	local line = string.format(
		"%s capture by %s for team %s: own flag %s (captures with own flag away so far: %d)",
		os.date("%H:%M:%S"),
		tostring(event.CombatantId),
		tostring(event.TeamId),
		ownStatus,
		away
	)
	table.insert(lines, line)
	print("[CtfCaptures] " .. line)
	ServerStorage:SetAttribute("CtfCaptures", table.concat(lines, "\n"))
end)
print("[CtfCaptures] watching")
