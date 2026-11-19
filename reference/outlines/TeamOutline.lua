--!strict
--[[
	TeamOutline — the red / green player outlines during a match (client only, visuals only). Puppet
	draws them on its one "Accent" Highlight:
	  * Enemy: red outline, drawn only where the enemy is in clear view (Occluded); a solid red fill
	    for a moment after each of the local player's hits on it (predicted LocalImpact or the
	    server's CombatFeedback).
	  * Ally: green outline seen through the map (AlwaysOnTop), outline only; a submerged teammate's
	    swim mound carries it.
	  * Self / None: the local player, and everyone outside the gameplay phases or with an unknown
	    team, keep the ink-coloured outline.
	Hostility matches CameraController.AimTargets (ARCHITECTURE §7): team 0 (free-for-all) is hostile
	to everyone, otherwise different teams.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)

export type Relation = "None" | "Self" | "Ally" | "Enemy"

local OUTLINE = CharacterVisualConfig.TeamOutline

local activePhases: { [string]: boolean } = {}
for _, phase in OUTLINE.Phases do
	activePhases[phase] = true
end

local TeamOutline = {}

-- True in the match phases that show team outlines (ReplicatedStorage attribute MatchPhase).
function TeamOutline.isActivePhase(phase: any): boolean
	return type(phase) == "string" and activePhases[phase] == true
end

-- A combatant's relation to the local player (teams are TeamId attributes; nil = unknown).
function TeamOutline.classify(isLocal: boolean, active: boolean, localTeam: any, team: any): Relation
	if isLocal then
		return "Self"
	end
	if not active or type(localTeam) ~= "number" or type(team) ~= "number" then
		return "None"
	end
	if localTeam == 0 or team == 0 or localTeam ~= team then
		return "Enemy"
	end
	return "Ally"
end

return TeamOutline
