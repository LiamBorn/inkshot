--!strict
--[[
	TeamRating — Glicko-2 adapted to team matches (per-player updates from the team result).

	Every rated player is updated as if they played ONE game against a composite opponent:
	  opponent rating = own rating - (own team mean - opposing team mean)
	so the expected score only depends on how the two teams compare (a strong player is not
	punished for weak teammates beyond what the team means say), and
	  opponent RD = RMS of the opposing team's RDs.
	The outcome is the team's (1 win / 0.5 draw / 0 loss). The raw change is then scaled by
	GainFactor (positive changes) or LossFactor (negative changes) — margin, loss forgiveness —
	and capped at MaxDelta. RD and volatility come from Glicko-2 unscaled (a match always carries
	information), clamped to [MinRd, MaxRd]; the rating is clamped to [MinRating, MaxRating].
	Pure. Owner: Chat 22.
]]

local Glicko2 = require(script.Parent.Glicko2)

export type Member = { Rating: number, Rd: number }
export type Rating = Glicko2.Rating

export type RateOptions = {
	Tau: number,
	Scale: number?,
	Tolerance: number?,
	GainFactor: number, -- multiplies a positive rating change
	LossFactor: number, -- multiplies a negative rating change
	MaxDelta: number,
	MinRd: number,
	MaxRd: number,
	MinRating: number,
	MaxRating: number,
}

export type MarginConfig = {
	MinFactor: number,
	MaxFactor: number,
	DefaultFull: number,
	Full: { [string]: number },
}

local TeamRating = {}

function TeamRating.mean(members: { Member }): number
	if #members == 0 then
		return 0
	end
	local sum = 0
	for _, member in members do
		sum += member.Rating
	end
	return sum / #members
end

-- Root mean square of the members' RDs (0 for an empty team).
function TeamRating.rmsRd(members: { Member }): number
	if #members == 0 then
		return 0
	end
	local sum = 0
	for _, member in members do
		sum += member.Rd * member.Rd
	end
	return math.sqrt(sum / #members)
end

-- The composite opponent a player rated `rating` faces: (opponentRating, opponentRd).
function TeamRating.compositeOpponent(rating: number, ownMean: number, oppMean: number, oppRd: number): (number, number)
	return rating - (ownMean - oppMean), oppRd
end

--[[
	Normalised score margin 0..1 for a team match: Turf War uses ModeData.Margin (percentage
	points), other modes the relative score gap |a - b| / max(a, b). 0 for draws / missing data.
]]
function TeamRating.marginOf(results: any): number
	if type(results) ~= "table" then
		return 0
	end
	local modeData = results.ModeData
	if type(modeData) == "table" and type(modeData.Margin) == "number" and modeData.Margin == modeData.Margin then
		return math.clamp(math.abs(modeData.Margin) / 100, 0, 1)
	end
	local teams = results.Teams
	if type(teams) ~= "table" or #teams < 2 then
		return 0
	end
	local best, second = -math.huge, -math.huge
	for _, team in teams do
		local score = if type(team) == "table" and type(team.Score) == "number" then team.Score else 0
		if score > best then
			best, second = score, best
		elseif score > second then
			second = score
		end
	end
	if best <= 0 or second == -math.huge then
		return 0
	end
	return math.clamp((best - math.max(second, 0)) / best, 0, 1)
end

-- Margin 0..1 -> change factor in [MinFactor, MaxFactor]; `Full[modeId]` (or DefaultFull) is the max.
function TeamRating.marginFactor(margin: number, modeId: string?, config: MarginConfig): number
	local full = (modeId and config.Full[modeId]) or config.DefaultFull
	local t = if full > 0 then math.clamp(margin / full, 0, 1) else 1
	return config.MinFactor + (config.MaxFactor - config.MinFactor) * t
end

--[[
	Rates one player. `score` is the team outcome. Returns the new rating and the applied change.
]]
function TeamRating.rate(
	player: Rating,
	ownMean: number,
	oppMean: number,
	oppRd: number,
	score: number,
	options: RateOptions
): (Rating, number)
	local opponentRating, opponentRd = TeamRating.compositeOpponent(player.Rating, ownMean, oppMean, oppRd)
	local updated = Glicko2.update(
		player,
		{ { Rating = opponentRating, Rd = math.max(opponentRd, 1), Score = score } },
		{ Tau = options.Tau, Scale = options.Scale, Tolerance = options.Tolerance }
	)
	local delta = updated.Rating - player.Rating
	if delta > 0 then
		delta *= options.GainFactor
	else
		delta *= options.LossFactor
	end
	delta = math.clamp(delta, -options.MaxDelta, options.MaxDelta)
	local rating = math.clamp(player.Rating + delta, options.MinRating, options.MaxRating)
	return {
		Rating = rating,
		Rd = math.clamp(updated.Rd, options.MinRd, options.MaxRd),
		Volatility = updated.Volatility,
	},
		rating - player.Rating
end

return table.freeze(TeamRating)
