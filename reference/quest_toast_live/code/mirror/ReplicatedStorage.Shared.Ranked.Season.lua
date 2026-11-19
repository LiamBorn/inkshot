--!strict
--[[
	Season — which season is running and the soft reset between seasons.

	* current(now): the season whose [StartsAt, EndsAt) contains `now`; after the last configured
	  season it keeps running as "extended" (ranked never shuts off because the schedule ran out);
	  before the first one the first season is "preseason". Seasons are sorted by StartsAt.
	* resetRating: rating' = Mean + (rating - Mean) * Carry; RD' = min(MaxRd, sqrt(RD^2 + RdBoost^2));
	  volatility unchanged. Placements restart (Placement.ReturningMatches) and the visible rank
	  is cleared; the previous season is archived and its reward (the peak tier reached, if the
	  player placed) is queued for the reward hook (RankedService.SeasonRewardEarned).
	Pure. Owner: Chat 22.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)

type Config = typeof(RankedConfig)
type SeasonDef = RankedConfig.SeasonDef

export type Rating = { Rating: number, Rd: number, Volatility: number }

export type CurrentSeason = {
	Id: number,
	Name: string,
	StartsAt: number,
	EndsAt: number,
	State: "Active" | "Extended" | "Preseason",
}

local Season = {}

local function sorted(seasons: { SeasonDef }): { SeasonDef }
	local list = table.clone(seasons)
	table.sort(list, function(a, b)
		return a.StartsAt < b.StartsAt
	end)
	return list
end

function Season.current(now: number, config: Config?): CurrentSeason
	local list = sorted((config or RankedConfig).Seasons)
	assert(#list > 0, "Season.current: no seasons configured")
	for _, season in list do
		if now >= season.StartsAt and now < season.EndsAt then
			return { Id = season.Id, Name = season.Name, StartsAt = season.StartsAt, EndsAt = season.EndsAt, State = "Active" }
		end
	end
	local first = list[1]
	if now < first.StartsAt then
		return { Id = first.Id, Name = first.Name, StartsAt = first.StartsAt, EndsAt = first.EndsAt, State = "Preseason" }
	end
	local latest = first
	for _, season in list do
		if season.StartsAt <= now then
			latest = season
		end
	end
	return { Id = latest.Id, Name = latest.Name, StartsAt = latest.StartsAt, EndsAt = latest.EndsAt, State = "Extended" }
end

function Season.get(id: number, config: Config?): SeasonDef?
	for _, season in (config or RankedConfig).Seasons do
		if season.Id == id then
			return season
		end
	end
	return nil
end

-- The soft-reset rating for a player carried into a new season.
function Season.resetRating(rating: Rating, config: Config?): Rating
	local cfg = config or RankedConfig
	local reset = cfg.SoftReset
	local r = reset.Mean + (rating.Rating - reset.Mean) * reset.Carry
	local rd = math.sqrt(rating.Rd * rating.Rd + reset.RdBoost * reset.RdBoost)
	return {
		Rating = math.clamp(r, cfg.Rating.MinRating, cfg.Rating.MaxRating),
		Rd = math.clamp(rd, cfg.Rating.MinRd, cfg.Rating.MaxRd),
		Volatility = rating.Volatility,
	}
end

return table.freeze(Season)
