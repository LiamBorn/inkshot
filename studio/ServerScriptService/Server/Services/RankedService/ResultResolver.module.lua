--!strict
--[[
	ResultResolver — turns a tracked ranked match + its MatchResults into per-player rating
	summaries (RankedRecord.MatchSummary), applying the anti-farming rules:

	  * only matches RankedService launched from a ranked queue are ever resolved (the caller);
	  * Winner.Reason "Error" (mode failure), remakes, free-for-all results, too-short matches
	    (AntiFarm.MinDurationPlayed, waived for Studio DevRanked) and real-ranked matches with bots
	    in them are not rated;
	  * players SecurityService put at an excluded level (Ignore/Kick) during the match gain nothing but
	    still take a full loss (audit 2026-11-12, server_match#16: raising one's own suspicion must not dodge
	    a defeat); their team gains nothing and, if their team won, the other team loses nothing;
	  * abandoners were already rated (loss + penalty) when their grace ran out and are skipped;
	    their teammates' losses are reduced by Abandon.TeammateLossForgiveness (audit 2026-11-12,
	    server_match#15: only teammates outside the abandoner's party: a premade can't rotate a quitter).
	Team means use the ratings snapshot taken at launch (plus Rating.BotRating per bot in Studio
	DevRanked matches). Pure. Owner: Chat 22.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local TeamRating = require(game:GetService("ServerScriptService").Server.Services.RankedService.TeamRating) -- (audit 2026-11-13, round 4: shared#37) server only
local MatchTracker = require(script.Parent.MatchTracker)
local RankedRecord = require(script.Parent.RankedRecord)

type Config = typeof(RankedConfig)
type MatchSummary = RankedRecord.MatchSummary
type Member = TeamRating.Member

export type Composition = {
	Bots: { [number]: number }, -- TeamId -> bot combatants in the results
}

export type Resolution = {
	Rated: boolean,
	Reason: string?, -- why the match is not rated
	Summaries: { [number]: MatchSummary }, -- UserId -> summary (rated players)
	Unrated: { [number]: string }, -- UserId -> reason (rated roster members who get no change)
}

local ResultResolver = {}

local function teamMembers(tracker: MatchTracker.MatchTracker, teamId: number, bots: number, cfg: Config): { Member }
	local members: { Member } = {}
	for _, member in tracker:GetTeam(teamId) do
		table.insert(members, { Rating = member.Rating, Rd = member.Rd })
	end
	local bot = cfg.Rating.BotRating
	for _ = 1, bots do
		table.insert(members, { Rating = bot.Rating, Rd = bot.Rd })
	end
	return members
end

-- Own mean, opposing mean and opposing RMS RD for a member of `teamId` (two-team modes).
local function sides(tracker: MatchTracker.MatchTracker, teamId: number, bots: { [number]: number }, cfg: Config): (number, number, number, number)
	local otherId = if teamId == 1 then 2 else 1
	local own = teamMembers(tracker, teamId, if tracker.Dev then bots[teamId] or 0 else 0, cfg)
	local opp = teamMembers(tracker, otherId, if tracker.Dev then bots[otherId] or 0 else 0, cfg)
	return TeamRating.mean(own), TeamRating.mean(opp), TeamRating.rmsRd(opp), #opp
end

--[[
	The summary for a player whose grace ran out: a loss against the other team at the widest
	margin, flagged as an abandon (extra points, no demotion protection, penalty).
]]
function ResultResolver.abandonSummary(tracker: MatchTracker.MatchTracker, userId: number, bots: { [number]: number }?, config: Config?): MatchSummary?
	local cfg = config or RankedConfig
	local member = tracker.Roster[userId]
	if member == nil then
		return nil
	end
	local ownMean, oppMean, oppRd = sides(tracker, member.TeamId, bots or {}, cfg)
	return {
		MatchId = tracker.MatchId,
		ModeId = tracker.ModeId,
		Outcome = "Loss",
		OwnMean = ownMean,
		OppMean = oppMean,
		OppRd = oppRd,
		MarginFactor = cfg.Margin.MaxFactor,
		GainFactor = 1,
		LossFactor = 1,
		Abandon = true,
	}
end

-- (audit 2026-11-12, server_match#15) Whether `userId`'s loss is forgiven for an abandoning teammate: one of the
-- team's abandoners must be outside this player's party (no party on either side counts as outside).
local function forgiven(tracker: MatchTracker.MatchTracker, userId: number, teamId: number): boolean
	local party = tracker.Roster[userId].PartyId
	for _, otherId in tracker:GetUserIds() do
		local other = tracker.Roster[otherId]
		if otherId ~= userId and other.TeamId == teamId and tracker:GetPresence(otherId) == "Abandoned" then
			if party == nil or other.PartyId ~= party then
				return true
			end
		end
	end
	return false
end

local function unrated(tracker: MatchTracker.MatchTracker, reason: string): Resolution
	local list: { [number]: string } = {}
	for _, userId in tracker:GetUserIds() do
		if tracker:GetPresence(userId) ~= "Abandoned" then
			list[userId] = reason
		end
	end
	return { Rated = false, Reason = reason, Summaries = {}, Unrated = list }
end

function ResultResolver.resolve(tracker: MatchTracker.MatchTracker, results: any, composition: Composition, config: Config?): Resolution
	local cfg = config or RankedConfig
	if type(results) ~= "table" or results.MatchId ~= tracker.MatchId or type(results.Winner) ~= "table" then
		return unrated(tracker, "InvalidResults")
	end
	local winner = results.Winner
	if winner.Reason == "Error" then
		return unrated(tracker, "Error")
	end
	if tracker.Remade then
		return unrated(tracker, "Remake")
	end
	if winner.Kind ~= "Team" and winner.Kind ~= "Draw" then
		return unrated(tracker, "Unsupported")
	end
	local studioDev = tracker.Dev
	local minDuration = if studioDev and cfg.Studio.IgnoreMinDuration then 0 else cfg.AntiFarm.MinDurationPlayed
	if type(results.DurationPlayed) ~= "number" or results.DurationPlayed < minDuration then
		return unrated(tracker, "TooShort")
	end
	local bots = composition.Bots
	if not studioDev then
		for _, count in bots do
			if count > 0 then
				return unrated(tracker, "BotsPresent")
			end
		end
	end
	for teamId = 1, 2 do
		local _, _, _, opponents = sides(tracker, teamId, bots, cfg)
		if opponents == 0 then
			return unrated(tracker, "NoOpponents")
		end
	end

	local marginFactor = TeamRating.marginFactor(TeamRating.marginOf(results), tracker.ModeId, cfg.Margin)
	local flaggedTeams: { [number]: boolean } = {}
	for userId in tracker.Flagged do
		local member = tracker.Roster[userId]
		if member then
			flaggedTeams[member.TeamId] = true
		end
	end
	local winnerTeam = if winner.Kind == "Team" then winner.TeamId else nil
	local flaggedWinner = winnerTeam ~= nil and flaggedTeams[winnerTeam] == true

	local summaries: { [number]: MatchSummary } = {}
	local skipped: { [number]: string } = {}
	for _, userId in tracker:GetUserIds() do
		local member = tracker.Roster[userId]
		local presence = tracker:GetPresence(userId)
		if presence == "Abandoned" then
			continue
		end
		-- (audit 2026-11-12, server_match#16) a flagged player is rated too: no gain (below), a full loss
		local flaggedSelf = tracker.Flagged[userId] ~= nil
		local teamId = member.TeamId
		local outcome: RankedRecord.Outcome = if winner.Kind == "Draw" then "Draw" elseif winnerTeam == teamId then "Win" else "Loss"
		local ownMean, oppMean, oppRd = sides(tracker, teamId, bots, cfg)
		local lossFactor = 1
		if (tracker.AbandonTeams[teamId] or 0) > 0 and forgiven(tracker, userId, teamId) then
			lossFactor = cfg.Abandon.TeammateLossForgiveness
		end
		if flaggedWinner and winnerTeam ~= teamId then
			lossFactor = 0
		end
		if flaggedSelf then
			lossFactor = 1
		end
		summaries[userId] = {
			MatchId = tracker.MatchId,
			ModeId = tracker.ModeId,
			Outcome = outcome,
			OwnMean = ownMean,
			OppMean = oppMean,
			OppRd = oppRd,
			MarginFactor = marginFactor,
			GainFactor = if flaggedTeams[teamId] or flaggedSelf then 0 else 1,
			LossFactor = lossFactor,
			Abandon = false,
		}
	end
	return { Rated = true, Reason = nil, Summaries = summaries, Unrated = skipped }
end

return table.freeze(ResultResolver)
