--!strict
--[[
	MatchResults — checks what a mode returns from DetermineWinner/BuildResults and builds the
	generic results MatchService falls back to when a mode failed (Documentation/MODE_API.md §2).
	Pure functions: no services, no instances.

	MatchService stays authoritative for the identity fields: MatchId, ModeId, MapId,
	DurationPlayed and Winner in the final results are always its own values.
	Owner: Chat 09.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local Match = require(ReplicatedStorage.Shared.Types.Match)

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type TeamId = Core.TeamId
type WinnerResult = Match.WinnerResult
type MatchResults = Match.MatchResults
type TeamResult = Match.TeamResult
type CombatantResult = Match.CombatantResult

export type Stats = { Kills: number, Deaths: number, Assists: number, TurfPoints: number }

export type ResultsInput = {
	MatchId: string,
	ModeId: string,
	MapId: string,
	DurationPlayed: number,
	TeamType: Match.TeamType,
	TeamCount: number,
	Combatants: { Combatant }, -- present participants, ordered by Id
	KnownIds: { [CombatantId]: boolean }, -- everyone who took part (present or departed)
	TeamScores: { [TeamId]: number },
	CombatantScores: { [CombatantId]: number },
	Stats: { [CombatantId]: Stats },
}

local MAX_REASON_LENGTH = 64
local MAX_MEDALS = 16

local MatchResultsModule = {}

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isInteger(value: any): boolean
	return isFiniteNumber(value) and value % 1 == 0
end

local function isArray(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for key in value do
		if type(key) ~= "number" then
			return false
		end
		count += 1
	end
	return count == #value
end

-- A draw with the given reason (also the safe result for failed modes: Reason = "Error").
function MatchResultsModule.Draw(reason: string): WinnerResult
	return { Kind = "Draw", Reason = reason }
end

--[[
	Validates a mode's WinnerResult and returns a clean copy, or (nil, problem).
	Team winners must name a team of the match; combatant winners must have taken part.
]]
function MatchResultsModule.ValidateWinner(
	winner: any,
	teamType: Match.TeamType,
	teamCount: number,
	knownIds: { [CombatantId]: boolean }
): (WinnerResult?, string?)
	if type(winner) ~= "table" then
		return nil, "WinnerResult must be a table (got " .. typeof(winner) .. ")"
	end
	local reason = winner.Reason
	if type(reason) ~= "string" or string.find(reason, "%S") == nil then
		return nil, "WinnerResult.Reason must be a non-empty string"
	end
	reason = string.sub(reason, 1, MAX_REASON_LENGTH)
	local kind = winner.Kind
	if kind == "Draw" then
		return { Kind = "Draw", Reason = reason }, nil
	elseif kind == "Team" then
		if teamType ~= "Teams" then
			return nil, "a free-for-all match cannot have a Team winner"
		end
		local teamId = winner.TeamId
		if not isInteger(teamId) or teamId < 1 or teamId > teamCount then
			return nil, string.format("WinnerResult.TeamId must be 1..%d (got %s)", teamCount, tostring(teamId))
		end
		return { Kind = "Team", TeamId = teamId, Reason = reason }, nil
	elseif kind == "Combatant" then
		local combatantId = winner.CombatantId
		if not isInteger(combatantId) or not knownIds[combatantId] then
			return nil, "WinnerResult.CombatantId must be a combatant of this match (got " .. tostring(combatantId) .. ")"
		end
		return { Kind = "Combatant", CombatantId = combatantId, Reason = reason }, nil
	end
	return nil, 'WinnerResult.Kind must be "Team", "Combatant" or "Draw" (got ' .. tostring(kind) .. ")"
end

local function sanitizeTeam(entry: any, index: number): (TeamResult?, string?)
	if type(entry) ~= "table" then
		return nil, string.format("Teams[%d] must be a table", index)
	end
	if not isInteger(entry.TeamId) or entry.TeamId < 0 then
		return nil, string.format("Teams[%d].TeamId must be an integer >= 0", index)
	end
	if not isFiniteNumber(entry.Score) then
		return nil, string.format("Teams[%d].Score must be a finite number", index)
	end
	local fraction = entry.TurfFraction
	if fraction ~= nil and (not isFiniteNumber(fraction) or fraction < 0 or fraction > 1) then
		return nil, string.format("Teams[%d].TurfFraction must be nil or within 0..1", index)
	end
	return { TeamId = entry.TeamId, Score = entry.Score, TurfFraction = fraction }, nil
end

local function sanitizeCombatant(entry: any, index: number): (CombatantResult?, string?)
	if type(entry) ~= "table" then
		return nil, string.format("Combatants[%d] must be a table", index)
	end
	if not isInteger(entry.CombatantId) then
		return nil, string.format("Combatants[%d].CombatantId must be an integer", index)
	end
	if not isInteger(entry.TeamId) or entry.TeamId < 0 then
		return nil, string.format("Combatants[%d].TeamId must be an integer >= 0", index)
	end
	for _, field in { "Score", "Kills", "Deaths", "Assists", "TurfPoints" } do
		if not isFiniteNumber(entry[field]) then
			return nil, string.format("Combatants[%d].%s must be a finite number", index, field)
		end
	end
	local medals: { string } = {}
	if entry.Medals ~= nil then
		if not isArray(entry.Medals) then
			return nil, string.format("Combatants[%d].Medals must be an array of strings", index)
		end
		for _, medal in entry.Medals do
			if type(medal) ~= "string" then
				return nil, string.format("Combatants[%d].Medals must be an array of strings", index)
			end
			if #medals < MAX_MEDALS then
				table.insert(medals, medal)
			end
		end
	end
	return {
		CombatantId = entry.CombatantId,
		TeamId = entry.TeamId,
		Score = entry.Score,
		Kills = entry.Kills,
		Deaths = entry.Deaths,
		Assists = entry.Assists,
		TurfPoints = entry.TurfPoints,
		Medals = medals,
	},
		nil
end

--[[
	Validates a mode's MatchResults and returns a clean copy with MatchService's identity fields and
	winner, or (nil, problem). ModeData is passed through (it must be a table when present).
]]
function MatchResultsModule.Sanitize(results: any, winner: WinnerResult, input: ResultsInput): (MatchResults?, string?)
	if type(results) ~= "table" then
		return nil, "MatchResults must be a table (got " .. typeof(results) .. ")"
	end
	if not isArray(results.Teams) then
		return nil, "MatchResults.Teams must be an array"
	end
	if not isArray(results.Combatants) then
		return nil, "MatchResults.Combatants must be an array"
	end
	if results.ModeData ~= nil and type(results.ModeData) ~= "table" then
		return nil, "MatchResults.ModeData must be a table when present"
	end
	local teams: { TeamResult } = {}
	for index, entry in results.Teams do
		local team, problem = sanitizeTeam(entry, index)
		if team == nil then
			return nil, problem
		end
		table.insert(teams, team)
	end
	local combatants: { CombatantResult } = {}
	for index, entry in results.Combatants do
		local combatant, problem = sanitizeCombatant(entry, index)
		if combatant == nil then
			return nil, problem
		end
		table.insert(combatants, combatant)
	end
	return {
		MatchId = input.MatchId,
		ModeId = input.ModeId,
		MapId = input.MapId,
		DurationPlayed = input.DurationPlayed,
		Winner = winner,
		Teams = teams,
		Combatants = combatants,
		ModeData = results.ModeData,
	},
		nil
end

-- Mode-agnostic results from MatchService's own bookkeeping (used when a mode failed).
function MatchResultsModule.BuildDefault(input: ResultsInput, winner: WinnerResult): MatchResults
	local teams: { TeamResult } = {}
	if input.TeamType == "Teams" then
		for teamId = 1, input.TeamCount do
			table.insert(teams, { TeamId = teamId, Score = input.TeamScores[teamId] or 0 })
		end
	end
	local combatants: { CombatantResult } = {}
	for _, combatant in input.Combatants do
		local stats = input.Stats[combatant.Id]
		table.insert(combatants, {
			CombatantId = combatant.Id,
			TeamId = combatant.TeamId,
			Score = input.CombatantScores[combatant.Id] or 0,
			Kills = if stats then stats.Kills else 0,
			Deaths = if stats then stats.Deaths else 0,
			Assists = if stats then stats.Assists else 0,
			TurfPoints = if stats then stats.TurfPoints else 0,
			Medals = {},
		})
	end
	return {
		MatchId = input.MatchId,
		ModeId = input.ModeId,
		MapId = input.MapId,
		DurationPlayed = input.DurationPlayed,
		Winner = winner,
		Teams = teams,
		Combatants = combatants,
		ModeData = nil,
	}
end

return table.freeze(MatchResultsModule)
