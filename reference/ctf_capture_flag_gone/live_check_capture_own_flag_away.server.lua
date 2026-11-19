--[[
	Live check (2026-10-11, CTF capture with the own flag gone). Paste as a TEMPORARY Script
	(Archivable = false) under ServerScriptService on the SERVER datamodel, during a live CTF round
	with the Studio player DEPLOYED (in the match roster). Not for Edit mode.

	It feeds the LIVE ObjectiveService two fake touches through its test hook
	(SetEnvironmentOverrides.GetParticipants) for ~1.5 s, then restores the live participants:
	  1. you stand on the ENEMY stand, an enemy stands on YOUR stand -> both flags taken
	  2. the enemy runs to the middle with your flag (VARIANT "Carried") or is "splatted" there so
	     your flag lies dropped (VARIANT "Dropped")
	  3. you reach YOUR stand with the enemy flag -> FlagCaptured, +1 for your team (HUD top bar,
	     "FLAG CAPTURED!" banner), while your own flag stays Carried / Dropped.
	Result: ServerStorage attribute "CtfGoneCheck" and an output line "[CtfGoneCheck] ...".
]]

local VARIANT = "Carried" -- or "Dropped"

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Services = game:GetService("ServerScriptService").Server.Services
local Objectives = require(Services.ObjectiveService)
local Character = require(Services.CharacterService)
local Team = require(Services.TeamService)

local function report(text: string)
	ServerStorage:SetAttribute("CtfGoneCheck", text)
	print("[CtfGoneCheck] " .. text)
end

local player = Players:GetPlayers()[1]
local me = if player ~= nil then Character:GetCombatantByPlayer(player) else nil
if me == nil then
	report("no player combatant (deploy into the round first)")
	return
end
local myTeam = Team:GetTeam(me.Id)
local enemyTeam = if myTeam == 1 then 2 else 1
local ownId, enemyId
for _, id in Objectives:GetObjectiveIds() do
	local state = Objectives:GetObjectiveState(id)
	if state ~= nil and state.TeamId == myTeam then
		ownId = id
	elseif state ~= nil and state.TeamId == enemyTeam then
		enemyId = id
	end
end
if ownId == nil or enemyId == nil then
	report("no flags: is a Capture the Flag round live? (team " .. tostring(myTeam) .. ")")
	return
end
local botId
for _, combatant in Character:GetCombatants() do
	if combatant.Id ~= me.Id and Team:GetTeam(combatant.Id) == enemyTeam then
		botId = combatant.Id
		break
	end
end
if botId == nil then
	report("no enemy combatant")
	return
end

local up = Vector3.new(0, 3, 0)
local ownHome = Objectives:GetObjectiveState(ownId).HomePosition
local enemyHome = Objectives:GetObjectiveState(enemyId).HomePosition
local position = { [me.Id] = enemyHome + up, [botId] = ownHome + up }
local botAlive = true
local events = {}
local connection = Objectives.ObjectiveEvent:Connect(function(event: any)
	table.insert(events, event.Kind .. ":" .. tostring(event.CombatantId))
end)
Objectives:SetEnvironmentOverrides({
	GetParticipants = function()
		return {
			{ Id = me.Id, TeamId = myTeam, Position = position[me.Id], Alive = true, CanCarry = true },
			{ Id = botId, TeamId = enemyTeam, Position = position[botId], Alive = botAlive, CanCarry = botAlive },
		}
	end,
})
local ownAtCapture = "?"
local ok, problem = pcall(function()
	task.wait(0.5) -- 1. both flags taken
	position[botId] = (ownHome + enemyHome) / 2 + up -- 2. the enemy leaves with my flag ...
	task.wait(0.3)
	if VARIANT == "Dropped" then
		botAlive = false -- ... and drops it there (splat)
		task.wait(0.3)
	end
	local before = Objectives:GetObjectiveState(ownId)
	position[me.Id] = ownHome + up -- 3. I reach my stand
	task.wait(0.5)
	local after = Objectives:GetObjectiveState(ownId)
	ownAtCapture = string.format("own flag before %s, after %s (carrier %s)", before.Status, after.Status, tostring(after.CarrierId))
end)
Objectives:SetEnvironmentOverrides(nil)
connection:Disconnect()
local captured = table.find(events, "FlagCaptured:" .. tostring(me.Id)) ~= nil
report(string.format(
	"%s variant %s | me %d team %d, enemy %d | captured=%s | %s | events %s%s",
	if captured then "PASS" else "FAIL",
	VARIANT,
	me.Id,
	myTeam,
	botId,
	tostring(captured),
	ownAtCapture,
	table.concat(events, ", "),
	if ok then "" else (" | error " .. tostring(problem))
))
