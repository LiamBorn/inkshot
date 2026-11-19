--!strict
--[[
	MatchPhases — what each match phase means for other systems (clients and services).

	MatchService replicates the phase as the ReplicatedStorage attribute Keys.MatchAttributes.MatchPhase
	and in MatchStateChanged. Systems that must react to it without depending on MatchService (input
	and movement locks on the client, WeaponService rejecting fire, bots idling) use these helpers on
	that attribute so every system agrees on the rules. See Documentation/MODE_API.md §1.
	Owner: Chat 09.
]]

local Match = require(script.Parent.Parent.Types.Match)

type MatchPhase = Match.MatchPhase

local ORDER: { MatchPhase } =
	{ "Waiting", "Lobby", "Loading", "Intro", "Playing", "FinalPhase", "Ended", "Results", "Resetting" }

local INDEX: { [string]: number } = {}
for index, phase in ORDER do
	INDEX[phase] = index
end

-- Combat, scoring, respawns and objectives run.
local LIVE: { [string]: boolean } = { Playing = true, FinalPhase = true }

-- A match exists (participants, scores, the match map).
local IN_MATCH: { [string]: boolean } =
	{ Loading = true, Intro = true, Playing = true, FinalPhase = true, Ended = true, Results = true }

-- Player input must not move characters or fire (map loading, fly-in, time's up, judging, reset).
local CONTROLS_LOCKED: { [string]: boolean } =
	{ Loading = true, Intro = true, Ended = true, Results = true, Resetting = true }

-- (audit 2026-11-12, Modular) The match is starting or running: from the map load to the end of play (the server's
-- join / leave / quit rules).
local UNDERWAY: { [string]: boolean } = { Loading = true, Intro = true, Playing = true, FinalPhase = true }

local MatchPhases = {}

MatchPhases.Order = table.freeze(ORDER)

function MatchPhases.IsValid(phase: any): boolean
	return type(phase) == "string" and INDEX[phase] ~= nil
end

-- Position in the phase order (1..9), or nil for an unknown value.
function MatchPhases.IndexOf(phase: string): number?
	return INDEX[phase]
end

function MatchPhases.IsLive(phase: string?): boolean
	return phase ~= nil and LIVE[phase] == true
end

function MatchPhases.IsInMatch(phase: string?): boolean
	return phase ~= nil and IN_MATCH[phase] == true
end

-- Waiting/Lobby/Playing/FinalPhase leave controls free; an absent phase (no MatchService yet) too.
function MatchPhases.ControlsLocked(phase: string?): boolean
	return phase ~= nil and CONTROLS_LOCKED[phase] == true
end

-- (audit 2026-11-12, Modular) Loading, Intro, Playing or FinalPhase.
function MatchPhases.IsUnderway(phase: string?): boolean
	return phase ~= nil and UNDERWAY[phase] == true
end

return table.freeze(MatchPhases)
