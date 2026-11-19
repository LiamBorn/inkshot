--!strict
--[[
	Search — ranked queue search expansion (rating windows that widen with waiting time) and the
	rating a queue entry (solo or party) is matched at.

	* window(waited) = min(MaxWindow, InitialWindow + GrowthPerSecond * waited); math.huge from
	  UnboundedAfter on (small populations still get matches).
	* Two entries may share a match only when each lies inside the other's window (mutual
	  acceptance: a fresh high-rated entry is not dragged down by an old low-rated one).
	* teamGap(waited): largest allowed difference between the two teams' mean ratings, widening
	  the same way.
	* partyRating: mean + (max - mean) * MaxWeight + PremadeBonus * (size - 1) — parties are
	  matched a little above their mean (coordination, carried low members).
	Pure. Owner: Chat 22.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)

type Config = typeof(RankedConfig)

local Search = {}

function Search.window(waited: number, config: Config?): number
	local search = (config or RankedConfig).Search
	local seconds = math.max(0, waited)
	if seconds >= search.UnboundedAfter then
		return math.huge
	end
	return math.min(search.MaxWindow, search.InitialWindow + search.GrowthPerSecond * seconds)
end

function Search.teamGap(waited: number, config: Config?): number
	local search = (config or RankedConfig).Search
	local seconds = math.max(0, waited)
	if seconds >= search.UnboundedAfter then
		return math.huge
	end
	return math.min(search.MaxTeamGap, search.InitialTeamGap + search.TeamGapGrowthPerSecond * seconds)
end

-- True when entry A (rating, waited) and entry B accept each other.
function Search.compatible(ratingA: number, waitedA: number, ratingB: number, waitedB: number, config: Config?): boolean
	local gap = math.abs(ratingA - ratingB)
	return gap <= Search.window(waitedA, config) and gap <= Search.window(waitedB, config)
end

function Search.partyRating(ratings: { number }, config: Config?): number
	local party = (config or RankedConfig).Party
	local count = #ratings
	assert(count > 0, "Search.partyRating: at least one rating required")
	local sum, highest = 0, -math.huge
	for _, rating in ratings do
		sum += rating
		highest = math.max(highest, rating)
	end
	local mean = sum / count
	if count == 1 then
		return mean
	end
	return mean + (highest - mean) * party.MaxWeight + party.PremadeBonus * (count - 1)
end

return table.freeze(Search)
