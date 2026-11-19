--!strict
--[[
	Placement — the first rated matches of a season show no rank. Placement.Matches (new players)
	or Placement.ReturningMatches (after a soft reset) rated matches later the rank is assigned from
	the hidden rating (Tiers.placeFromRating: the rating's division, capped at Placement.MaxTier).
	Abandons during placements count as played placement matches (a loss).
	Pure. Owner: Chat 22.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Tiers = require(ReplicatedStorage.Shared.Ranked.Tiers) -- (audit 2026-11-13, round 4: shared#37) server only

type Config = typeof(RankedConfig)

export type PlacementState = {
	Played: number,
	Required: number,
}

local Placement = {}

-- Placements for a player's first season (`returning` = they played a previous season).
function Placement.new(returning: boolean, config: Config?): PlacementState
	local cfg = config or RankedConfig
	return {
		Played = 0,
		Required = if returning then cfg.Placement.ReturningMatches else cfg.Placement.Matches,
	}
end

function Placement.isPlacing(state: PlacementState): boolean
	return state.Played < state.Required
end

function Placement.remaining(state: PlacementState): number
	return math.max(0, state.Required - state.Played)
end

--[[
	Records one rated match. Returns the new state and, when this match completed the placements,
	the visible rank placed from `ratingAfter` (else nil).
]]
function Placement.record(state: PlacementState, ratingAfter: number, config: Config?): (PlacementState, Tiers.Visible?)
	if not Placement.isPlacing(state) then
		return { Played = state.Played, Required = state.Required }, nil
	end
	local played = state.Played + 1
	local nextState = { Played = played, Required = state.Required }
	if played >= state.Required then
		return nextState, Tiers.placeFromRating(ratingAfter, config)
	end
	return nextState, nil
end

return table.freeze(Placement)
