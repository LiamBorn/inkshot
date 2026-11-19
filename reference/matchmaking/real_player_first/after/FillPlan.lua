--!strict
--[[
	FillPlan — how many bots a match needs and what they are called (pure).

	Capacity: the mode's MaxPlayers, limited by MatchSettings.TeamSize x TeamCount for team modes and by
	the map's MaxPlayers. MatchService builds the roster from every combatant, humans first, up to the
	mode's MaxPlayers, and TeamService balances it (humans before bots, smallest team first), so the
	fill only has to bring the total up to the capacity.
	Difficulty names: BotConfig.DifficultyOrder (Chill, Fresh, Fierce); INKWAVE's easy/normal/hard are
	accepted as aliases.
	Owner: Chat 17.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)

export type ModeLike = { TeamType: string, TeamCount: number, MaxPlayers: number }

local ALIASES: { [string]: string } = {
	chill = "Chill",
	easy = "Chill",
	fresh = "Fresh",
	normal = "Fresh",
	fierce = "Fierce",
	hard = "Fierce",
}

local FillPlan = {}

-- Canonical difficulty name for `name` (default: BotConfig.DefaultDifficulty).
function FillPlan.ResolveDifficulty(name: any): string
	if type(name) == "string" then
		if BotConfig.Difficulties[name] ~= nil then
			return name
		end
		local alias = ALIASES[string.lower(name)]
		if alias ~= nil then
			return alias
		end
	end
	return BotConfig.DefaultDifficulty
end

function FillPlan.IsDifficulty(name: any): boolean
	return type(name) == "string" and BotConfig.Difficulties[name] ~= nil
end

-- Participants a match can hold.
function FillPlan.Capacity(mode: ModeLike, teamSize: number?, mapMaxPlayers: number?): number
	local capacity = mode.MaxPlayers
	if mode.TeamType == "Teams" and mode.TeamCount > 0 and teamSize ~= nil and teamSize > 0 then
		capacity = math.min(capacity, teamSize * mode.TeamCount)
	end
	if mapMaxPlayers ~= nil and mapMaxPlayers > 0 then
		capacity = math.min(capacity, mapMaxPlayers)
	end
	return math.max(0, math.floor(capacity))
end

-- Bots to add so humans + bots reach the capacity (humans beyond it do not count twice).
function FillPlan.BotsNeeded(capacity: number, humans: number, bots: number): number
	return math.max(0, capacity - math.min(humans, capacity) - bots)
end

-- Per-team fill for FillTeams: bots to add (positive) or remove (negative) per team.
function FillPlan.TeamDelta(perTeam: number, members: number, botsOnTeam: number): number
	if members < perTeam then
		return perTeam - members
	end
	return -math.min(botsOnTeam, members - perTeam)
end

export type SeatBot = { Id: number, TeamId: number }

--[[
	(real players first 2026-11-06, reference/matchmaking/real_player_first) Which match bot gives up its seat when a
	human joins a full match: one on the largest team (keeps the teams even); ties: the team that is behind (the lowest
	score in `scores`, TeamId -> score), so the joiner fills the losing side; then the highest id. nil without bots.
	Free-for-all bots all stand on TeamId 0: the highest id, as before.
]]
function FillPlan.SeatToFree(bots: { SeatBot }, counts: { [number]: number }, scores: { [number]: number }?): number?
	local best: number? = nil
	local bestSize, bestScore = -1, math.huge
	for _, bot in bots do
		local size = counts[bot.TeamId] or 0
		local score = if scores ~= nil then scores[bot.TeamId] or 0 else 0
		local better = size > bestSize
			or (size == bestSize and score < bestScore)
			or (size == bestSize and score == bestScore and best ~= nil and bot.Id > (best :: number))
		if better then
			best, bestSize, bestScore = bot.Id, size, score
		end
	end
	return best
end

-- Display name of the n-th bot of the session.
function FillPlan.Name(n: number): string
	local names = BotConfig.Fill.Names
	local index = (n - 1) % #names + 1
	local round = (n - 1) // #names
	return if round == 0 then names[index] else string.format("%s %d", names[index], round + 1)
end

return table.freeze(FillPlan)
