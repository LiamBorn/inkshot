--!strict
--[[
	RankedRecord — the stored ranked record of one player and the pure transforms applied to it
	(inside DataStore UpdateAsync, so they must be deterministic and must not yield).

	Stored per user (RankedStore key <prefix><UserId>):
	  Version, SeasonId (0 = never initialised), Rating { Rating, Rd, Volatility },
	  Visible { Tier, Division, Points } (Tier 0 while placing), Protection,
	  Placement { Played, Required }, Season stats, Career stats, Penalty (Shared/Ranked/Penalty),
	  RecentMatchIds (idempotency), History (archived seasons), PendingRewards (season reward hook),
	  LastMatchAt, UpdatedAt (unix seconds).

	* reconcile(data) repairs anything malformed field by field (unknown fields are dropped).
	* prepare(record, season) rolls a record into the current season (soft reset, archive, reward).
	* applyMatch(record, summary) applies one rated result or abandon exactly once per MatchId:
	  inactivity RD growth, Glicko-2 team update (TeamRating), placements or rank points
	  (Tiers), stats, penalty on abandon.
	Pure (no services). Owner: Chat 22.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Glicko2 = require(game:GetService("ServerScriptService").Server.Services.RankedService.Glicko2) -- (audit 2026-11-13, round 4: shared#37) server only
local Penalty = require(game:GetService("ServerScriptService").Server.Services.RankedService.Penalty) -- (audit 2026-11-13, round 4: shared#37) server only
local Placement = require(game:GetService("ServerScriptService").Server.Services.RankedService.Placement) -- (audit 2026-11-13, round 4: shared#37) server only
local Season = require(game:GetService("ServerScriptService").Server.Services.RankedService.Season) -- (audit 2026-11-13, round 4: shared#37) server only
local TeamRating = require(game:GetService("ServerScriptService").Server.Services.RankedService.TeamRating) -- (audit 2026-11-13, round 4: shared#37) server only
local Tiers = require(ReplicatedStorage.Shared.Ranked.Tiers)

type Config = typeof(RankedConfig)

export type Rating = Glicko2.Rating
export type Visible = Tiers.Visible
export type Outcome = Tiers.Outcome

export type SeasonStats = {
	Matches: number,
	Wins: number,
	Losses: number,
	Draws: number,
	Abandons: number,
	PeakLadder: number, -- best Tiers.ladderScore this season (-1 = never placed)
}

export type CareerStats = {
	Matches: number,
	Wins: number,
	Losses: number,
	Draws: number,
	Abandons: number,
}

export type SeasonSummary = {
	SeasonId: number,
	Matches: number,
	Wins: number,
	Final: Visible,
	PeakLadder: number,
}

export type SeasonReward = {
	SeasonId: number,
	Tier: number, -- peak tier reached that season
}

export type Record = {
	Version: number,
	SeasonId: number,
	Rating: Rating,
	Visible: Visible,
	Protection: number,
	Placement: Placement.PlacementState,
	Season: SeasonStats,
	Career: CareerStats,
	Penalty: Penalty.PenaltyState,
	RecentMatchIds: { string },
	History: { SeasonSummary },
	PendingRewards: { SeasonReward },
	LastMatchAt: number,
	UpdatedAt: number,
}

-- What the service knows about one rated player's match (built by ResultResolver).
export type MatchSummary = {
	MatchId: string,
	ModeId: string,
	Outcome: Outcome,
	OwnMean: number, -- own team's mean rating at match start
	OppMean: number,
	OppRd: number, -- RMS RD of the opposing team
	MarginFactor: number,
	GainFactor: number?, -- default 1 (0 = no gains, e.g. a flagged teammate)
	LossFactor: number?, -- default 1 (forgiveness)
	Abandon: boolean?,
}

export type MatchChange = {
	MatchId: string,
	Outcome: Outcome,
	Abandon: boolean,
	RatingBefore: number,
	RatingAfter: number,
	Before: Visible,
	After: Visible,
	PointsDelta: number,
	Promoted: boolean,
	Demoted: boolean,
	TierChanged: boolean,
	Protected: boolean,
	Placement: Placement.PlacementState,
	JustPlaced: boolean,
	LossForgiven: boolean,
	PenaltySeconds: number,
}

export type PrepareInfo = {
	RolledOver: boolean,
	Reward: SeasonReward?,
	Changed: boolean,
}

local RankedRecord = {}

RankedRecord.Version = 1

local function finite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function number(value: any, fallback: number, low: number?, high: number?): number
	if not finite(value) then
		return fallback
	end
	local result = value :: number
	if low ~= nil and result < low then
		result = low
	end
	if high ~= nil and result > high then
		result = high
	end
	return result
end

local function whole(value: any, fallback: number, low: number?, high: number?): number
	return math.floor(number(value, fallback, low, high))
end

local function emptySeason(): SeasonStats
	return { Matches = 0, Wins = 0, Losses = 0, Draws = 0, Abandons = 0, PeakLadder = -1 }
end

local function emptyCareer(): CareerStats
	return { Matches = 0, Wins = 0, Losses = 0, Draws = 0, Abandons = 0 }
end

local function copyVisible(visible: Visible): Visible
	return { Tier = visible.Tier, Division = visible.Division, Points = visible.Points }
end

function RankedRecord.new(seasonId: number, now: number, config: Config?): Record
	local cfg = config or RankedConfig
	local initial = cfg.Rating.Initial
	return {
		Version = RankedRecord.Version,
		SeasonId = seasonId,
		Rating = { Rating = initial.Rating, Rd = initial.Rd, Volatility = initial.Volatility },
		Visible = Tiers.unranked(),
		Protection = 0,
		Placement = Placement.new(false, cfg),
		Season = emptySeason(),
		Career = emptyCareer(),
		Penalty = Penalty.new(),
		RecentMatchIds = {},
		History = {},
		PendingRewards = {},
		LastMatchAt = 0,
		UpdatedAt = now,
	}
end

-- A deep copy (records are plain data).
function RankedRecord.copy(record: Record): Record
	local function deep(value: any): any
		if type(value) ~= "table" then
			return value
		end
		local out = {}
		for key, item in value do
			out[key] = deep(item)
		end
		return out
	end
	return deep(record)
end

local function reconcileVisible(data: any, cfg: Config): Visible
	if type(data) ~= "table" then
		return Tiers.unranked()
	end
	local tier = whole(data.Tier, 0, 0, #cfg.Tiers)
	if tier == 0 then
		return Tiers.unranked()
	end
	local divisions = cfg.Tiers[tier].Divisions
	local division = whole(data.Division, divisions, 1, divisions)
	local maxPoints = if Tiers.isTop(tier, cfg) then math.huge else cfg.Points.PerDivision - 1
	return { Tier = tier, Division = division, Points = whole(data.Points, 0, 0, maxPoints) }
end

--[[
	Repairs stored data into a valid Record (nil / garbage -> a fresh record for `seasonId`).
	Returns the record and whether anything had to be repaired or created.
]]
function RankedRecord.reconcile(data: any, seasonId: number, now: number, config: Config?): (Record, boolean)
	local cfg = config or RankedConfig
	local fresh = RankedRecord.new(seasonId, now, cfg)
	if type(data) ~= "table" then
		return fresh, true
	end
	local rating = cfg.Rating
	local out = fresh
	out.SeasonId = whole(data.SeasonId, seasonId, 0)
	local storedRating = if type(data.Rating) == "table" then data.Rating else {}
	out.Rating = {
		Rating = number(storedRating.Rating, rating.Initial.Rating, rating.MinRating, rating.MaxRating),
		Rd = number(storedRating.Rd, rating.Initial.Rd, rating.MinRd, rating.MaxRd),
		Volatility = number(storedRating.Volatility, rating.Initial.Volatility, 0.001, 1),
	}
	out.Visible = reconcileVisible(data.Visible, cfg)
	out.Protection = whole(data.Protection, 0, 0, cfg.Points.PromotionProtection)
	local placement = if type(data.Placement) == "table" then data.Placement else {}
	out.Placement = {
		Played = whole(placement.Played, 0, 0, 1000),
		Required = whole(placement.Required, cfg.Placement.Matches, 0, 100),
	}
	if out.Visible.Tier == 0 and not Placement.isPlacing(out.Placement) then
		-- placed without a rank (corrupt): place again from the rating on the next match
		out.Placement = { Played = 0, Required = cfg.Placement.ReturningMatches }
	end
	local season = if type(data.Season) == "table" then data.Season else {}
	out.Season = {
		Matches = whole(season.Matches, 0, 0),
		Wins = whole(season.Wins, 0, 0),
		Losses = whole(season.Losses, 0, 0),
		Draws = whole(season.Draws, 0, 0),
		Abandons = whole(season.Abandons, 0, 0),
		PeakLadder = whole(season.PeakLadder, -1, -1),
	}
	local career = if type(data.Career) == "table" then data.Career else {}
	out.Career = {
		Matches = whole(career.Matches, 0, 0),
		Wins = whole(career.Wins, 0, 0),
		Losses = whole(career.Losses, 0, 0),
		Draws = whole(career.Draws, 0, 0),
		Abandons = whole(career.Abandons, 0, 0),
	}
	local penalty = if type(data.Penalty) == "table" then data.Penalty else {}
	out.Penalty = {
		Until = number(penalty.Until, 0, 0),
		Recent = number(penalty.Recent, 0, 0, 100),
		LastAt = number(penalty.LastAt, 0, 0),
		Total = whole(penalty.Total, 0, 0),
	}
	if type(data.RecentMatchIds) == "table" then
		for _, id in data.RecentMatchIds do
			if type(id) == "string" and #id > 0 and #id <= 64 and #out.RecentMatchIds < cfg.AntiFarm.RecentMatchMemory then
				table.insert(out.RecentMatchIds, id)
			end
		end
	end
	if type(data.History) == "table" then
		for _, entry in data.History do
			if type(entry) == "table" and finite(entry.SeasonId) then
				table.insert(out.History, {
					SeasonId = whole(entry.SeasonId, 0, 0),
					Matches = whole(entry.Matches, 0, 0),
					Wins = whole(entry.Wins, 0, 0),
					Final = reconcileVisible(entry.Final, cfg),
					PeakLadder = whole(entry.PeakLadder, -1, -1),
				})
			end
		end
		while #out.History > cfg.SoftReset.HistorySeasons do
			table.remove(out.History, 1)
		end
	end
	if type(data.PendingRewards) == "table" then
		for _, reward in data.PendingRewards do
			if type(reward) == "table" and finite(reward.SeasonId) and finite(reward.Tier) then
				table.insert(out.PendingRewards, {
					SeasonId = whole(reward.SeasonId, 0, 0),
					Tier = whole(reward.Tier, 1, 1, #cfg.Tiers),
				})
			end
		end
	end
	out.LastMatchAt = number(data.LastMatchAt, 0, 0)
	out.UpdatedAt = number(data.UpdatedAt, now, 0)
	return out, false
end

--[[
	Rolls the record into `seasonId` if it belongs to another season: archives the old season,
	queues its reward (peak tier, if the player placed), soft-resets the rating, clears the rank
	and restarts placements. A record with SeasonId 0 is simply stamped. Returns a new record.
]]
function RankedRecord.prepare(record: Record, seasonId: number, now: number, config: Config?): (Record, PrepareInfo)
	local cfg = config or RankedConfig
	local out = RankedRecord.copy(record)
	if out.SeasonId == seasonId then
		return out, { RolledOver = false, Reward = nil, Changed = false }
	end
	if out.SeasonId == 0 then
		out.SeasonId = seasonId
		out.UpdatedAt = now
		return out, { RolledOver = false, Reward = nil, Changed = true }
	end

	local played = out.Season.Matches > 0
	local reward: SeasonReward? = nil
	if played then
		table.insert(out.History, {
			SeasonId = out.SeasonId,
			Matches = out.Season.Matches,
			Wins = out.Season.Wins,
			Final = copyVisible(out.Visible),
			PeakLadder = out.Season.PeakLadder,
		})
		while #out.History > cfg.SoftReset.HistorySeasons do
			table.remove(out.History, 1)
		end
		if out.Season.PeakLadder >= 0 then
			local earned: SeasonReward = { SeasonId = out.SeasonId, Tier = Tiers.fromLadderScore(out.Season.PeakLadder, cfg).Tier }
			table.insert(out.PendingRewards, earned)
			reward = earned
		end
		out.Rating = Season.resetRating(out.Rating, cfg)
	end
	out.Visible = Tiers.unranked()
	out.Protection = 0
	out.Placement = Placement.new(played or out.Career.Matches > 0, cfg)
	out.Season = emptySeason()
	out.SeasonId = seasonId
	out.UpdatedAt = now
	return out, { RolledOver = true, Reward = reward, Changed = true }
end

-- Removes pending season rewards the hook accepted (by SeasonId).
function RankedRecord.claimRewards(record: Record, seasonIds: { number }): Record
	local out = RankedRecord.copy(record)
	local kept: { SeasonReward } = {}
	for _, reward in out.PendingRewards do
		if table.find(seasonIds, reward.SeasonId) == nil then
			table.insert(kept, reward)
		end
	end
	out.PendingRewards = kept
	return out
end

function RankedRecord.hasMatch(record: Record, matchId: string): boolean
	return table.find(record.RecentMatchIds, matchId) ~= nil
end

local function score(outcome: Outcome): number
	if outcome == "Win" then
		return 1
	elseif outcome == "Draw" then
		return 0.5
	end
	return 0
end

--[[
	Applies one rated match (or an abandon) at `now`. Returns the new record and the change, or
	(copy, nil) when this MatchId was already applied. The record must already be prepared for the
	current season.
]]
function RankedRecord.applyMatch(record: Record, summary: MatchSummary, now: number, config: Config?): (Record, MatchChange?)
	local cfg = config or RankedConfig
	local out = RankedRecord.copy(record)
	if RankedRecord.hasMatch(out, summary.MatchId) then
		return out, nil
	end
	local rules = cfg.Rating
	local abandon = summary.Abandon == true
	local outcome: Outcome = if abandon then "Loss" else summary.Outcome
	local gainFactor = math.max(0, summary.GainFactor or 1)
	local lossFactor = math.max(0, summary.LossFactor or 1)
	local margin = summary.MarginFactor
	if abandon then
		gainFactor, lossFactor, margin = 1, 1, cfg.Margin.MaxFactor
	end

	-- Inactivity: every idle period grows the deviation (Glicko-2 empty rating periods).
	local before = out.Rating
	if out.LastMatchAt > 0 then
		local periods = math.floor((now - out.LastMatchAt) / (rules.InactivityPeriodDays * 86400))
		if periods > 0 then
			before = Glicko2.decay(before, periods, rules.MaxRd, rules.Scale)
		end
	end

	local placing = Placement.isPlacing(out.Placement)
	local rated, _ = TeamRating.rate(before, summary.OwnMean, summary.OppMean, summary.OppRd, score(outcome), {
		Tau = rules.Tau,
		Scale = rules.Scale,
		Tolerance = rules.Tolerance,
		GainFactor = margin * gainFactor,
		LossFactor = margin * lossFactor,
		MaxDelta = if placing then rules.PlacementMaxDelta else rules.MaxDelta,
		MinRd = rules.MinRd,
		MaxRd = rules.MaxRd,
		MinRating = rules.MinRating,
		MaxRating = rules.MaxRating,
	})
	out.Rating = rated

	local visibleBefore = copyVisible(out.Visible)
	local pointsDelta = 0
	local promoted, demoted, tierChanged, protected, justPlaced = false, false, false, false, false
	if placing then
		local state, placed = Placement.record(out.Placement, rated.Rating, cfg)
		out.Placement = state
		if placed then
			out.Visible = placed
			out.Protection = cfg.Points.PromotionProtection
			justPlaced = true
			tierChanged = true
		end
	else
		local raw = Tiers.pointsDelta(out.Visible, rated.Rating, outcome, margin, cfg)
		if raw > 0 then
			raw = math.floor(raw * gainFactor + 0.5)
		elseif raw < 0 then
			raw = -math.floor(-raw * lossFactor + 0.5)
		end
		if abandon then
			raw -= cfg.Points.AbandonExtra
		end
		pointsDelta = raw
		local applied = Tiers.applyPoints(out.Visible, raw, out.Protection, cfg, abandon)
		out.Visible = applied.Visible
		out.Protection = applied.Protection
		promoted, demoted, tierChanged, protected = applied.Promoted, applied.Demoted, applied.TierChanged, applied.Protected
	end

	local season, career = out.Season, out.Career
	season.Matches += 1
	career.Matches += 1
	if outcome == "Win" then
		season.Wins += 1
		career.Wins += 1
	elseif outcome == "Draw" then
		season.Draws += 1
		career.Draws += 1
	else
		season.Losses += 1
		career.Losses += 1
	end
	local penaltySeconds = 0
	if abandon then
		season.Abandons += 1
		career.Abandons += 1
		out.Penalty, penaltySeconds = Penalty.apply(out.Penalty, now, cfg)
	end
	local ladder = Tiers.ladderScore(out.Visible, cfg)
	if ladder ~= nil and ladder > season.PeakLadder then
		season.PeakLadder = ladder
	end

	table.insert(out.RecentMatchIds, summary.MatchId)
	while #out.RecentMatchIds > cfg.AntiFarm.RecentMatchMemory do
		table.remove(out.RecentMatchIds, 1)
	end
	out.LastMatchAt = now
	out.UpdatedAt = now

	return out,
		{
			MatchId = summary.MatchId,
			Outcome = outcome,
			Abandon = abandon,
			RatingBefore = record.Rating.Rating,
			RatingAfter = rated.Rating,
			Before = visibleBefore,
			After = copyVisible(out.Visible),
			PointsDelta = pointsDelta,
			Promoted = promoted,
			Demoted = demoted,
			TierChanged = tierChanged,
			Protected = protected,
			Placement = { Played = out.Placement.Played, Required = out.Placement.Required },
			JustPlaced = justPlaced,
			LossForgiven = outcome == "Loss" and lossFactor < 1,
			PenaltySeconds = penaltySeconds,
		}
end

return table.freeze(RankedRecord)
