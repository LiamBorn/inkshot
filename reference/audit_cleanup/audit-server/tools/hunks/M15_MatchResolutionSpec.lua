-- path: ServerStorage.Tests.Ranked.MatchResolution.spec
-- server_match#16: flagged players are rated (no gain, full loss) instead of skipped; server_match#15: forgiveness only
-- for teammates outside the abandoner's party.
return {
	{ [==[⇥⇥t.it("excludes flagged players, zeroes their team's gains and forgives their victims", function()
⇥⇥⇥local match = tracker()
⇥⇥⇥match:Flag(2, "Ignore")
⇥⇥⇥local resolution = ResultResolver.resolve(match, results(1), NO_BOTS)
⇥⇥⇥t.expect(resolution.Summaries[2]).toBeNil()
⇥⇥⇥t.expect(resolution.Unrated[2]).toBe("Excluded")
⇥⇥⇥t.expect(resolution.Summaries[1].GainFactor).toBe(0)
⇥⇥⇥t.expect(resolution.Summaries[5].LossFactor).toBe(0)
⇥⇥⇥local lost = ResultResolver.resolve(match, results(2), NO_BOTS)
⇥⇥⇥t.expect(lost.Summaries[5].GainFactor).toBe(1)
⇥⇥⇥t.expect(lost.Summaries[1].LossFactor).toBe(1)
⇥⇥end)]==], [==[⇥⇥t.it("rates flagged players without gains (a loss still counts), zeroes their team's gains and forgives their victims", function()
⇥⇥⇥local match = tracker()
⇥⇥⇥match:Flag(2, "Ignore")
⇥⇥⇥local resolution = ResultResolver.resolve(match, results(1), NO_BOTS)
⇥⇥⇥-- (audit 2026-11-12, server_match#16) the flagged player is rated, not skipped: a win gains nothing ...
⇥⇥⇥t.expect(resolution.Unrated[2]).toBeNil()
⇥⇥⇥t.expect(resolution.Summaries[2].Outcome).toBe("Win")
⇥⇥⇥t.expect(resolution.Summaries[2].GainFactor).toBe(0)
⇥⇥⇥t.expect(resolution.Summaries[1].GainFactor).toBe(0)
⇥⇥⇥t.expect(resolution.Summaries[5].LossFactor).toBe(0)
⇥⇥⇥local lost = ResultResolver.resolve(match, results(2), NO_BOTS)
⇥⇥⇥t.expect(lost.Summaries[5].GainFactor).toBe(1)
⇥⇥⇥t.expect(lost.Summaries[1].LossFactor).toBe(1)
⇥⇥⇥-- ... and a loss counts in full
⇥⇥⇥t.expect(lost.Summaries[2].Outcome).toBe("Loss")
⇥⇥⇥t.expect(lost.Summaries[2].LossFactor).toBe(1)
⇥⇥end)]==] },
	{ [==[⇥⇥⇥t.expect(ResultResolver.abandonSummary(match, 99)).toBeNil()
⇥⇥end)
]==], [==[⇥⇥⇥t.expect(ResultResolver.abandonSummary(match, 99)).toBeNil()
⇥⇥end)

⇥⇥-- (audit 2026-11-12, server_match#15) a premade can't rotate a quitter to halve its losses
⇥⇥t.it("forgives only teammates outside the abandoner's party", function()
⇥⇥⇥local roster = {}
⇥⇥⇥for userId = 1, 8 do
⇥⇥⇥⇥table.insert(roster, {
⇥⇥⇥⇥⇥UserId = userId,
⇥⇥⇥⇥⇥TeamId = if userId <= 4 then 1 else 2,
⇥⇥⇥⇥⇥Rating = if userId <= 4 then 1600 else 1400,
⇥⇥⇥⇥⇥Rd = 100,
⇥⇥⇥⇥⇥PartyId = if userId == 5 or userId == 6 then "P1" else nil,
⇥⇥⇥⇥})
⇥⇥⇥end
⇥⇥⇥local match = MatchTracker.new({
⇥⇥⇥⇥MatchId = "M1",
⇥⇥⇥⇥QueueId = "RankedTurfWar",
⇥⇥⇥⇥ModeId = "TurfWar",
⇥⇥⇥⇥SeasonId = 1,
⇥⇥⇥⇥Dev = false,
⇥⇥⇥⇥Roster = roster,
⇥⇥⇥⇥LaunchedAt = 0,
⇥⇥⇥⇥ReconnectGrace = GRACE,
⇥⇥⇥⇥RemakeWindow = REMAKE,
⇥⇥⇥})
⇥⇥⇥match:MarkPlaying(0)
⇥⇥⇥t.expect(match:Quit(6, REMAKE + 5)).toBe(true)
⇥⇥⇥local resolution = ResultResolver.resolve(match, results(1), NO_BOTS)
⇥⇥⇥t.expect(resolution.Summaries[5].LossFactor).toBe(1) -- the quitter's party mate
⇥⇥⇥t.expect(resolution.Summaries[7].LossFactor).toBe(RankedConfig.Abandon.TeammateLossForgiveness)
⇥⇥⇥t.expect(resolution.Summaries[8].LossFactor).toBe(RankedConfig.Abandon.TeammateLossForgiveness)
⇥⇥end)
]==] },
}
