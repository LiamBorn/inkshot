-- path: ServerScriptService.Server.Services.RankedService.ResultResolver
-- server_match#15: abandon forgiveness only for teammates outside the abandoner's party.
-- server_match#16: a flagged player gains nothing but still takes a loss (no longer skipped as "Excluded").
return {
	{ [==[⇥  * players SecurityService put at an excluded level (Ignore/Kick) during the match get no
⇥    change; their team gains nothing and, if their team won, the other team loses nothing;
⇥  * abandoners were already rated (loss + penalty) when their grace ran out and are skipped;
⇥    their teammates' losses are reduced by Abandon.TeammateLossForgiveness.]==], [==[⇥  * players SecurityService put at an excluded level (Ignore/Kick) during the match gain nothing but
⇥    still take a full loss (audit 2026-11-12, server_match#16: raising one's own suspicion must not dodge
⇥    a defeat); their team gains nothing and, if their team won, the other team loses nothing;
⇥  * abandoners were already rated (loss + penalty) when their grace ran out and are skipped;
⇥    their teammates' losses are reduced by Abandon.TeammateLossForgiveness (audit 2026-11-12,
⇥    server_match#15: only teammates outside the abandoner's party: a premade can't rotate a quitter).]==] },
	{ [==[local function unrated(tracker: MatchTracker.MatchTracker, reason: string): Resolution]==], [==[-- (audit 2026-11-12, server_match#15) Whether `userId`'s loss is forgiven for an abandoning teammate: one of the
-- team's abandoners must be outside this player's party (no party on either side counts as outside).
local function forgiven(tracker: MatchTracker.MatchTracker, userId: number, teamId: number): boolean
⇥local party = tracker.Roster[userId].PartyId
⇥for _, otherId in tracker:GetUserIds() do
⇥⇥local other = tracker.Roster[otherId]
⇥⇥if otherId ~= userId and other.TeamId == teamId and tracker:GetPresence(otherId) == "Abandoned" then
⇥⇥⇥if party == nil or other.PartyId ~= party then
⇥⇥⇥⇥return true
⇥⇥⇥end
⇥⇥end
⇥end
⇥return false
end

local function unrated(tracker: MatchTracker.MatchTracker, reason: string): Resolution]==] },
	{ [==[⇥⇥if tracker.Flagged[userId] ~= nil then
⇥⇥⇥skipped[userId] = "Excluded"
⇥⇥⇥continue
⇥⇥end
⇥⇥local teamId = member.TeamId
⇥⇥local outcome: RankedRecord.Outcome = if winner.Kind == "Draw" then "Draw" elseif winnerTeam == teamId then "Win" else "Loss"
⇥⇥local ownMean, oppMean, oppRd = sides(tracker, teamId, bots, cfg)
⇥⇥local lossFactor = 1
⇥⇥if (tracker.AbandonTeams[teamId] or 0) > 0 then
⇥⇥⇥lossFactor = cfg.Abandon.TeammateLossForgiveness
⇥⇥end
⇥⇥if flaggedWinner and winnerTeam ~= teamId then
⇥⇥⇥lossFactor = 0
⇥⇥end]==], [==[⇥⇥-- (audit 2026-11-12, server_match#16) a flagged player is rated too: no gain (below), a full loss
⇥⇥local flaggedSelf = tracker.Flagged[userId] ~= nil
⇥⇥local teamId = member.TeamId
⇥⇥local outcome: RankedRecord.Outcome = if winner.Kind == "Draw" then "Draw" elseif winnerTeam == teamId then "Win" else "Loss"
⇥⇥local ownMean, oppMean, oppRd = sides(tracker, teamId, bots, cfg)
⇥⇥local lossFactor = 1
⇥⇥if (tracker.AbandonTeams[teamId] or 0) > 0 and forgiven(tracker, userId, teamId) then
⇥⇥⇥lossFactor = cfg.Abandon.TeammateLossForgiveness
⇥⇥end
⇥⇥if flaggedWinner and winnerTeam ~= teamId then
⇥⇥⇥lossFactor = 0
⇥⇥end
⇥⇥if flaggedSelf then
⇥⇥⇥lossFactor = 1
⇥⇥end]==] },
	{ [==[⇥⇥⇥GainFactor = if flaggedTeams[teamId] then 0 else 1,]==], [==[⇥⇥⇥GainFactor = if flaggedTeams[teamId] or flaggedSelf then 0 else 1,]==] },
}
