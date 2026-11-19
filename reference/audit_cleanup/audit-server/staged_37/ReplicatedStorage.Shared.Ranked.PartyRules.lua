--!strict
--[[
	PartyRules — who may queue ranked together.

	* At most Party.MaxSize members (and never more than the playlist's party size, checked by
	  QueueService); a party with a top-tier (Party.TopTierIndex) member at most TopTierMaxSize.
	* Placed members: highest and lowest ladder division at most MaxDivisionSpread apart.
	* Anyone still in placements: the rating spread of the whole party at most MaxRatingSpread
	  (their visible rank means nothing yet).
	Reasons: "PartyTooLarge", "RankSpread" (RankedConfig.Reasons).
	Pure. Owner: Chat 22.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Tiers = require(ReplicatedStorage.Shared.Ranked.Tiers) -- (audit 2026-11-13, round 4: shared#37) server only

type Config = typeof(RankedConfig)

export type MemberRank = {
	Placed: boolean,
	Tier: number,
	Division: number,
	Rating: number,
}

local PartyRules = {}

function PartyRules.check(members: { MemberRank }, config: Config?): (boolean, string?)
	local cfg = config or RankedConfig
	local rules = cfg.Party
	local count = #members
	if count <= 1 then
		return true, nil
	end
	if count > rules.MaxSize then
		return false, cfg.Reasons.PartyTooLarge
	end

	local anyPlacing = false
	local lowIndex, highIndex = math.huge, -math.huge
	local lowRating, highRating = math.huge, -math.huge
	local hasTopTier = false
	for _, member in members do
		lowRating = math.min(lowRating, member.Rating)
		highRating = math.max(highRating, member.Rating)
		local index = if member.Placed then Tiers.index(member.Tier, member.Division, cfg) else nil
		if index == nil then
			anyPlacing = true
		else
			lowIndex = math.min(lowIndex, index)
			highIndex = math.max(highIndex, index)
			if member.Tier >= rules.TopTierIndex then
				hasTopTier = true
			end
		end
	end

	if hasTopTier and count > rules.TopTierMaxSize then
		return false, cfg.Reasons.PartyTooLarge
	end
	if highIndex >= lowIndex and highIndex - lowIndex > rules.MaxDivisionSpread then
		return false, cfg.Reasons.RankSpread
	end
	if anyPlacing and highRating - lowRating > rules.MaxRatingSpread then
		return false, cfg.Reasons.RankSpread
	end
	return true, nil
end

return table.freeze(PartyRules)
