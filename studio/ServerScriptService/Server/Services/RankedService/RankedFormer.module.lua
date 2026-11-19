--!strict
--[[
	RankedFormer — forms one ranked match from held queue entries, rating-aware.

	For each anchor entry, oldest first:
	  1. candidates = the other entries that mutually accept the anchor (Shared/Ranked/Search:
	     both inside each other's rating window, which widens with waiting time);
	  2. fill up to MaxPlayers humans, closest rating first (parties never split);
	  3. a real ranked match needs a full lobby; Studio DevRanked may start once the anchor waited
	     Studio.BotFillAfter, bots filling the empty slots (counted at Rating.BotRating);
	  4. split the groups into two teams (every split of <= 8 groups is tried; exact TeamSize per
	     team without bots) minimising the difference of the team mean ratings;
	  5. accept when that difference is within Search.teamGap(anchor wait) (all-human lobbies; a
	     bot-filled DevRanked match cannot be balanced around fixed-rating bots and is not checked).
	Returns the plan (UserId -> TeamId assignments, team means) or nil. Pure. Owner: Chat 22.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Search = require(game:GetService("ServerScriptService").Server.Services.RankedService.Search) -- (audit 2026-11-13, round 4: shared#37) server only

type Config = typeof(RankedConfig)

export type Candidate = {
	EntryId: string,
	UserIds: { number },
	EnqueuedAt: number,
	Rating: number, -- the entry's matchmaking rating (Search.partyRating for parties)
	Ratings: { [number]: number }, -- UserId -> hidden rating (team means)
}

export type Shape = {
	QueueId: string,
	ModeId: string,
	TeamSize: number,
	MaxPlayers: number,
}

export type Options = {
	BotFill: boolean, -- Studio DevRanked
	BotFillAfter: number,
	BotRating: number,
}

export type Plan = {
	QueueId: string,
	ModeId: string,
	EntryIds: { string },
	UserIds: { number },
	Assignments: { [number]: number }, -- UserId -> TeamId (1 / 2)
	TeamMeans: { number },
	Gap: number,
	HumanCount: number,
	BotSlots: number,
	AnchorWait: number,
}

local RankedFormer = {}

local function byAge(a: Candidate, b: Candidate): boolean
	if a.EnqueuedAt ~= b.EnqueuedAt then
		return a.EnqueuedAt < b.EnqueuedAt
	end
	return a.EntryId < b.EntryId
end

type Split = { Mask: number, SizeA: number, SizeB: number, MeanA: number, MeanB: number, Gap: number }

-- Best two-team split of `groups` (group 1 always on team 1, so mirrored splits are not tried twice).
local function bestSplit(groups: { Candidate }, teamSize: number, botFill: boolean, botRating: number): Split?
	local count = #groups
	local best: Split? = nil
	for mask = 1, 2 ^ count - 1, 2 do
		local sizeA, sizeB, sumA, sumB = 0, 0, 0, 0
		for index, group in groups do
			local onA = bit32.btest(mask, 2 ^ (index - 1))
			for _, userId in group.UserIds do
				local rating = group.Ratings[userId] or group.Rating
				if onA then
					sizeA += 1
					sumA += rating
				else
					sizeB += 1
					sumB += rating
				end
			end
		end
		local valid = if botFill then sizeA <= teamSize and sizeB <= teamSize else sizeA == teamSize and sizeB == teamSize
		if valid then
			local meanA = (sumA + (teamSize - sizeA) * botRating) / teamSize
			local meanB = (sumB + (teamSize - sizeB) * botRating) / teamSize
			local gap = math.abs(meanA - meanB)
			local better = best == nil
				or gap < best.Gap - 1e-9
				or (math.abs(gap - best.Gap) <= 1e-9 and math.abs(sizeA - sizeB) < math.abs(best.SizeA - best.SizeB))
			if better then
				best = { Mask = mask, SizeA = sizeA, SizeB = sizeB, MeanA = meanA, MeanB = meanB, Gap = gap }
			end
		end
	end
	return best
end

function RankedFormer.Form(shape: Shape, entries: { Candidate }, now: number, options: Options, config: Config?): Plan?
	local cfg = config or RankedConfig
	local sorted = table.clone(entries)
	table.sort(sorted, byAge)
	local teamSize, maxPlayers = shape.TeamSize, shape.MaxPlayers

	for _, anchor in sorted do
		local anchorSize = #anchor.UserIds
		if anchorSize == 0 or anchorSize > teamSize then
			continue
		end
		local anchorWait = math.max(0, now - anchor.EnqueuedAt)
		local others: { Candidate } = {}
		for _, candidate in sorted do
			local size = #candidate.UserIds
			if candidate ~= anchor and size > 0 and size <= teamSize then
				if Search.compatible(anchor.Rating, anchorWait, candidate.Rating, now - candidate.EnqueuedAt, cfg) then
					table.insert(others, candidate)
				end
			end
		end
		table.sort(others, function(a: Candidate, b: Candidate): boolean
			local da, db = math.abs(a.Rating - anchor.Rating), math.abs(b.Rating - anchor.Rating)
			if da ~= db then
				return da < db
			end
			return byAge(a, b)
		end)

		local chosen: { Candidate } = { anchor }
		local total = anchorSize
		for _, candidate in others do
			if total >= maxPlayers then
				break
			end
			if total + #candidate.UserIds <= maxPlayers then
				table.insert(chosen, candidate)
				total += #candidate.UserIds
			end
		end

		local botFill = options.BotFill and anchorWait >= options.BotFillAfter
		if total < maxPlayers and not botFill then
			continue
		end
		if #chosen > 8 then
			continue -- more groups than the split search handles (cannot happen with 8 players)
		end
		local withBots = botFill and total < maxPlayers
		local split = bestSplit(chosen, teamSize, withBots, options.BotRating)
		-- bots have a fixed rating, so a bot-filled (Studio DevRanked) match cannot be balanced
		-- around a strong player: the team gap only applies to all-human lobbies
		if split == nil or (not withBots and split.Gap > Search.teamGap(anchorWait, cfg)) then
			continue
		end

		local assignments: { [number]: number } = {}
		local userIds: { number } = {}
		local entryIds: { string } = {}
		for index, group in chosen do
			local teamId = if bit32.btest(split.Mask, 2 ^ (index - 1)) then 1 else 2
			table.insert(entryIds, group.EntryId)
			for _, userId in group.UserIds do
				assignments[userId] = teamId
				table.insert(userIds, userId)
			end
		end
		return {
			QueueId = shape.QueueId,
			ModeId = shape.ModeId,
			EntryIds = entryIds,
			UserIds = userIds,
			Assignments = assignments,
			TeamMeans = { split.MeanA, split.MeanB },
			Gap = split.Gap,
			HumanCount = total,
			BotSlots = maxPlayers - total,
			AnchorWait = anchorWait,
		}
	end
	return nil
end

return table.freeze(RankedFormer)
