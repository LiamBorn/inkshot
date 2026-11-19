--!strict
--[[
	Tiers — visible ranks: tiers, divisions, rank points, promotion / demotion, placement from a
	rating, the ladder score used by leaderboards, and display helpers.

	A visible rank is { Tier, Division, Points }:
	  * Tier 0 = unranked (placements); 1..#Tiers otherwise (RankedConfig.Tiers order).
	  * Division is the DISPLAYED number: 3 = III (lowest) -> 2 = II -> 1 = I (highest). A tier with
	    one division (the top tier) always has Division 1.
	  * Points 0..PerDivision-1; the top tier's points are open-ended.
	Ladder index k: 0 = the first tier's lowest division ... (#divisions - 1) = the top tier.
	Visible rating of a rank = Ladder.BaseRating + (k + Points / PerDivision) * RatingPerDivision
	(top tier: + Points * TopPointsRating). Rank points move toward the hidden rating.
	Pure. Owner: Chat 22.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)

type Config = typeof(RankedConfig)

export type Visible = {
	Tier: number,
	Division: number,
	Points: number,
}

export type Outcome = "Win" | "Loss" | "Draw"

export type PointsResult = {
	Visible: Visible,
	Protection: number,
	Promoted: boolean,
	Demoted: boolean,
	TierChanged: boolean,
	Protected: boolean, -- a demotion was prevented by protection
}

local Tiers = {}

local ROMAN = { "I", "II", "III", "IV", "V" }

function Tiers.unranked(): Visible
	return { Tier = 0, Division = 0, Points = 0 }
end

function Tiers.isRanked(visible: Visible): boolean
	return visible.Tier >= 1
end

function Tiers.count(config: Config?): number
	return #(config or RankedConfig).Tiers
end

-- Total number of divisions on the ladder.
function Tiers.divisionCount(config: Config?): number
	local total = 0
	for _, tier in (config or RankedConfig).Tiers do
		total += tier.Divisions
	end
	return total
end

function Tiers.isTop(tier: number, config: Config?): boolean
	return tier == Tiers.count(config)
end

-- Ladder index of a ranked (tier, division); nil for unranked or out-of-range values.
function Tiers.index(tier: number, division: number, config: Config?): number?
	local cfg = config or RankedConfig
	local def = cfg.Tiers[tier]
	if def == nil or division < 1 or division > def.Divisions then
		return nil
	end
	local index = 0
	for t = 1, tier - 1 do
		index += cfg.Tiers[t].Divisions
	end
	return index + (def.Divisions - division)
end

-- (tier, division) of a ladder index (clamped to the ladder).
function Tiers.fromIndex(index: number, config: Config?): (number, number)
	local cfg = config or RankedConfig
	local remaining = math.clamp(math.floor(index), 0, Tiers.divisionCount(cfg) - 1)
	for tier, def in cfg.Tiers do
		if remaining < def.Divisions then
			return tier, def.Divisions - remaining
		end
		remaining -= def.Divisions
	end
	local top = #cfg.Tiers
	return top, 1
end

-- The rating a visible rank stands for (nil when unranked).
function Tiers.visibleRating(visible: Visible, config: Config?): number?
	local cfg = config or RankedConfig
	local index = Tiers.index(visible.Tier, visible.Division, cfg)
	if index == nil then
		return nil
	end
	local ladder = cfg.Ladder
	local base = ladder.BaseRating + index * ladder.RatingPerDivision
	if Tiers.isTop(visible.Tier, cfg) then
		return base + visible.Points * ladder.TopPointsRating
	end
	return base + visible.Points / cfg.Points.PerDivision * ladder.RatingPerDivision
end

--[[
	The rank placements assign for `rating`: the division containing it, never above
	Placement.MaxTier's highest division nor below the first division; points = the position inside
	the division, at most Placement.MaxPoints.
]]
function Tiers.placeFromRating(rating: number, config: Config?): Visible
	local cfg = config or RankedConfig
	local ladder = cfg.Ladder
	local position = (rating - ladder.BaseRating) / ladder.RatingPerDivision
	local maxTier = math.clamp(cfg.Placement.MaxTier, 1, #cfg.Tiers)
	local maxIndex = (Tiers.index(maxTier, 1, cfg) :: number)
	local index = math.clamp(math.floor(position), 0, maxIndex)
	local tier, division = Tiers.fromIndex(index, cfg)
	local points = 0
	if position >= 0 then
		local fraction = math.clamp(position - index, 0, 0.99)
		points = math.clamp(math.floor(fraction * cfg.Points.PerDivision), 0, cfg.Placement.MaxPoints)
	end
	return { Tier = tier, Division = division, Points = points }
end

--[[
	Rank points for one rated match (negative on a loss). `rating` is the hidden rating AFTER the
	match; `marginFactor` scales wins and losses. `extraLoss` (abandons) is added to a loss.
]]
function Tiers.pointsDelta(visible: Visible, rating: number, outcome: Outcome, marginFactor: number, config: Config?, extraLoss: number?): number
	local cfg = config or RankedConfig
	local points = cfg.Points
	local anchor = Tiers.visibleRating(visible, cfg) or rating
	local diff = rating - anchor
	if outcome == "Win" then
		local factor = math.clamp(1 + diff / points.ConvergenceScale, points.MinFactor, points.MaxFactor)
		return math.max(1, math.floor(points.Win * factor * marginFactor + 0.5))
	elseif outcome == "Loss" then
		local factor = math.clamp(1 - diff / points.ConvergenceScale, points.MinFactor, points.MaxFactor)
		return -(math.max(1, math.floor(points.Loss * factor * marginFactor + 0.5)) + (extraLoss or 0))
	end
	local drift = math.clamp(diff / points.ConvergenceScale, -1, 1) * points.DrawDrift
	return if drift >= 0 then math.floor(drift + 0.5) else -math.floor(-drift + 0.5)
end

--[[
	Applies a points change: promotion at PerDivision (carrying at most PromotionCarryCap, granting
	PromotionProtection), demotion below 0 (to the division below at DemotionPoints) unless
	`protection` > 0 or the player is already on the lowest division. Protection counts down one
	per rated match; `ignoreProtection` (abandons) disables it for this match.
]]
function Tiers.applyPoints(visible: Visible, delta: number, protection: number, config: Config?, ignoreProtection: boolean?): PointsResult
	local cfg = config or RankedConfig
	local rules = cfg.Points
	local tier, division = visible.Tier, visible.Division
	local points = visible.Points + delta
	local promoted, demoted, protected = false, false, false
	local nextProtection = math.max(0, protection - 1)

	if Tiers.isTop(tier, cfg) then
		if points < 0 then
			if protection > 0 and not ignoreProtection then
				points, protected = 0, true
			else
				local index = (Tiers.index(tier, division, cfg) :: number) - 1
				tier, division = Tiers.fromIndex(index, cfg)
				points, demoted = rules.DemotionPoints, true
			end
		end
	elseif points >= rules.PerDivision then
		local index = (Tiers.index(tier, division, cfg) :: number) + 1
		tier, division = Tiers.fromIndex(index, cfg)
		points = math.min(points - rules.PerDivision, rules.PromotionCarryCap)
		promoted = true
		nextProtection = rules.PromotionProtection
	elseif points < 0 then
		local index = Tiers.index(tier, division, cfg) :: number
		if index == 0 then
			points = 0
		elseif protection > 0 and not ignoreProtection then
			points, protected = 0, true
		else
			tier, division = Tiers.fromIndex(index - 1, cfg)
			points, demoted = rules.DemotionPoints, true
			nextProtection = 0
		end
	end

	return {
		Visible = { Tier = tier, Division = division, Points = math.max(0, math.floor(points + 0.5)) },
		Protection = nextProtection,
		Promoted = promoted,
		Demoted = demoted,
		TierChanged = tier ~= visible.Tier,
		Protected = protected,
	}
end

--[[
	Integer ordering key for leaderboards (higher is better); nil when unranked. Divisioned tiers
	give index * PerDivision + points; the top tier adds its open-ended points.
]]
function Tiers.ladderScore(visible: Visible, config: Config?): number?
	local cfg = config or RankedConfig
	local index = Tiers.index(visible.Tier, visible.Division, cfg)
	if index == nil then
		return nil
	end
	return index * cfg.Points.PerDivision + math.max(0, math.floor(visible.Points))
end

-- Inverse of ladderScore.
function Tiers.fromLadderScore(score: number, config: Config?): Visible
	local cfg = config or RankedConfig
	local per = cfg.Points.PerDivision
	local topIndex = Tiers.divisionCount(cfg) - 1
	local value = math.max(0, math.floor(score))
	local index = math.min(math.floor(value / per), topIndex)
	local tier, division = Tiers.fromIndex(index, cfg)
	return { Tier = tier, Division = division, Points = value - index * per }
end

-- Display --------------------------------------------------------------------------------------

function Tiers.tierName(tier: number, config: Config?): string
	local def = (config or RankedConfig).Tiers[tier]
	return if def then def.Name else "Unranked"
end

function Tiers.tierColor(tier: number, config: Config?): Color3
	local def = (config or RankedConfig).Tiers[tier]
	return if def then def.Color else Color3.fromRGB(160, 160, 170)
end

function Tiers.divisionName(division: number): string
	return ROMAN[division] or ""
end

-- "Current II", "Leviathan 240", "Unranked".
function Tiers.displayName(visible: Visible, config: Config?): string
	local cfg = config or RankedConfig
	if not Tiers.isRanked(visible) then
		return "Unranked"
	end
	local name = Tiers.tierName(visible.Tier, cfg)
	if Tiers.isTop(visible.Tier, cfg) then
		return string.format("%s %d", name, visible.Points)
	end
	return string.format("%s %s", name, Tiers.divisionName(visible.Division))
end

return table.freeze(Tiers)
