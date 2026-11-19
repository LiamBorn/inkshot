--!strict
--[[
	TeamOutline — the red / green player outlines during a match (client only, visuals only; wave H
	rules, Documentation/WAVE_H.md §1, Chat 36; the first version came with the 2026-10-03 Studio
	snapshot). Puppet draws them on its one "Accent" Highlight; Workspace.OutlinePreview in the place
	shows the intended look.
	  * Enemy: red outline, Occluded depth — drawn only where the enemy is in view, never through
	    walls; a brief solid red fill that fades after each of the local player's hits on it (predicted
	    LocalImpact or the server's CombatFeedback).
	  * Ally: a green outline ONLY while the teammate is hidden behind something (AlwaysOnTop, outline
	    only, no fills through walls); nothing while they are clearly visible. Hidden = every body point
	    blocked from the camera (TeamOutline/Tracker: rays at Visibility.Rate Hz with hysteresis,
	    TeamOutline/Visibility); the same rules for the squid form and a submerged teammate's mound.
	  * Self: no outline (the special-ready glow and spawn flash fills stay).
	  * None (outside the gameplay phases, unknown team): the ink-coloured outline as before.
	  * Muted (Chat 38, user rule 2026-10-04): no outline at all — every display puppet (the lobby avatar,
	    podiums), and every puppet while the local player is not deployed in a live round (lobby, results,
	    voting, loading: TeamOutline.shown). They come back on deploy.
	Hostility matches CameraController.AimTargets (ARCHITECTURE §7): team 0 (free-for-all) is hostile
	to everyone, otherwise different teams.
	Colours: CharacterVisualConfig.TeamOutline; with the ColorblindInks setting on, the colour-blind
	palette (TeamConfig.ColorblindPalette: allies Sun = the local player's ink colour there, enemies
	and the hit fill Sea), so outline colours always match what the inks mean on that client.
	Highlights are budgeted: TeamOutline/Budget gives puppets at most TeamOutline.MaxHighlights, nearest first.
	(audit 2026-11-12, client_gameplay#40) The budget came from a 31-Highlight limit; Roblox's docs now say 255 and that
	disabled Highlights count too. The budget stays (it also caps the cost).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig)

export type Relation = "None" | "Self" | "Ally" | "Enemy" | "Muted"
-- How the Accent highlight draws a puppet's outline: Ink (ink colour, occluded), Off (no outline),
-- Ally (green, through the map), Enemy (red, occluded).
export type Style = "Ink" | "Off" | "Ally" | "Enemy"
export type Palette = { Ally: Color3, Enemy: Color3, Hit: Color3 }

local OUTLINE = CharacterVisualConfig.TeamOutline

local activePhases: { [string]: boolean } = {}
for _, phase in OUTLINE.Phases do
	activePhases[phase] = true
end

local NORMAL: Palette = table.freeze({ Ally = OUTLINE.AllyColor, Enemy = OUTLINE.EnemyColor, Hit = OUTLINE.HitColor })
local COLORBLIND: Palette = table.freeze({
	Ally = TeamConfig.ColorblindPalette.Colors[1],
	Enemy = TeamConfig.ColorblindPalette.Colors[2],
	Hit = TeamConfig.ColorblindPalette.Colors[2],
})

local TeamOutline = {}

-- Highlights puppets may use at once (Roblox renders at most 31; the rest is left to the local swim
-- ghost and other highlights).
TeamOutline.MaxHighlights = OUTLINE.MaxHighlights

-- True in the match phases that show team outlines (ReplicatedStorage attribute MatchPhase).
function TeamOutline.isActivePhase(phase: any): boolean
	return type(phase) == "string" and activePhases[phase] == true
end

--[[
	(Chat 38) Whether this client draws outlines at all: only while the local player plays in a live round.
	`deployed` = the Player attribute Deployed (Chat 31: false in the lobby while the rotation runs, true in
	the round, true for everyone with the rotation off), `phaseActive` = TeamOutline.isActivePhase(MatchPhase)
	(false during results / voting / loading). Without the attribute (older servers, specs) only the phase
	rule of classify applies.
]]
function TeamOutline.shown(deployed: any, phaseActive: boolean): boolean
	if type(deployed) == "boolean" then
		return deployed and phaseActive
	end
	return true
end

-- A combatant's relation to the local player (teams are TeamId attributes; nil = unknown). `shown` =
-- TeamOutline.shown (false: "Muted", no outline at all; nil / true: the rules below).
function TeamOutline.classify(isLocal: boolean, active: boolean, localTeam: any, team: any, shown: boolean?): Relation
	if shown == false then
		return "Muted"
	end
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

-- The outline style for a relation; a teammate is outlined only while hidden from the camera.
function TeamOutline.style(relation: string, allyHidden: boolean): Style
	if relation == "Enemy" then
		return "Enemy"
	elseif relation == "Ally" then
		return if allyHidden then "Ally" else "Off"
	elseif relation == "Self" or relation == "Muted" then
		return "Off"
	end
	return "Ink"
end

-- Outline colours: the configured red / green, or the colour-blind palette (ColorblindInks setting).
function TeamOutline.palette(colorblind: boolean): Palette
	return if colorblind then COLORBLIND else NORMAL
end

return table.freeze(TeamOutline)
