--!strict
-- Ranked match tracking (MatchTracker: reconnect grace, abandons, remakes, flags) and result
-- resolution (ResultResolver: outcomes, anti-farming rules, forgiveness).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local RankedServiceFolder = ServerScriptService.Server.Services.RankedService
local MatchTracker = require(RankedServiceFolder.MatchTracker) :: any
local ResultResolver = require(RankedServiceFolder.ResultResolver) :: any

local GRACE = 10
local REMAKE = 30

local function tracker(dev: boolean?): any
	local roster = {}
	for userId = 1, 8 do
		table.insert(roster, {
			UserId = userId,
			TeamId = if userId <= 4 then 1 else 2,
			Rating = if userId <= 4 then 1600 else 1400,
			Rd = 100,
		})
	end
	return MatchTracker.new({
		MatchId = "M1",
		QueueId = "RankedTurfWar",
		ModeId = "TurfWar",
		SeasonId = 1,
		Dev = dev == true,
		Roster = roster,
		LaunchedAt = 0,
		ReconnectGrace = GRACE,
		RemakeWindow = REMAKE,
	})
end

local function results(winnerTeam: number?, extra: { [string]: any }?): any
	local base: { [string]: any } = {
		MatchId = "M1",
		ModeId = "TurfWar",
		MapId = "TidewaterPlaza",
		DurationPlayed = 180,
		Winner = if winnerTeam then { Kind = "Team", TeamId = winnerTeam, Reason = "Most turf" } else { Kind = "Draw", Reason = "Tie" },
		Teams = { { TeamId = 1, Score = 500 }, { TeamId = 2, Score = 400 } },
		Combatants = {},
		ModeData = { Margin = 12.5 },
	}
	local more: { [string]: any } = extra or {}
	for key, value in more do
		base[key] = value
	end
	return base
end

local NO_BOTS = { Bots = {} }

return function(t: TestKit.Context)
	t.describe("MatchTracker", function()
		t.it("keeps a player who rejoins within the grace window", function()
			local match = tracker()
			match:MarkPlaying(100)
			t.expect(match:Disconnected(3, 150)).toBe(true)
			t.expect(match:GetPresence(3)).toBe("Disconnected")
			t.expect(match:Reconnected(3, 150 + GRACE - 1)).toBe(true)
			t.expect(match:GetPresence(3)).toBe("Present")
			t.expect(#match:Expire(1000)).toBe(0)
		end)

		t.it("turns an expired grace into an abandon and marks the team", function()
			local match = tracker()
			match:MarkPlaying(100)
			match:Disconnected(3, 100 + REMAKE + 5)
			t.expect(#match:Expire(100 + REMAKE + 5 + GRACE - 1)).toBe(0)
			local abandoned = match:Expire(100 + REMAKE + 5 + GRACE + 1)
			t.expect(abandoned).toEqual({ 3 })
			t.expect(match:GetPresence(3)).toBe("Abandoned")
			t.expect(match.Remade).toBe(false)
			t.expect(match.AbandonTeams[1]).toBe(1)
			t.expect(match:Reconnected(3, 100 + REMAKE + 5 + GRACE + 2)).toBe(false)
		end)

		t.it("makes early abandons a remake", function()
			local early = tracker()
			early:Disconnected(6, 5) -- still loading
			early:Expire(5 + GRACE + 1)
			t.expect(early.Remade).toBe(true)
			local soon = tracker()
			soon:MarkPlaying(100)
			soon:Disconnected(6, 100 + REMAKE - 1)
			soon:Expire(100 + REMAKE - 1 + GRACE + 1)
			t.expect(soon.Remade).toBe(true)
		end)

		-- Chat 28: QUIT MATCH (MatchService.ParticipantLeft, Reason "Quit") is an abandon at once
		t.it("turns a quit into an abandon at once, without the reconnect grace", function()
			local match = tracker()
			match:MarkPlaying(100)
			t.expect(match:Quit(3, 100 + REMAKE + 5)).toBe(true)
			t.expect(match:GetPresence(3)).toBe("Abandoned")
			t.expect(match.Remade).toBe(false)
			t.expect(match.AbandonTeams[1]).toBe(1)
			-- no second abandon: not from a later grace expiry, a reconnect or another quit
			t.expect(#match:Expire(10000)).toBe(0)
			t.expect(match:Reconnected(3, 100 + REMAKE + 6)).toBe(false)
			t.expect(match:Quit(3, 100 + REMAKE + 7)).toBe(false)
			t.expect(match.AbandonTeams[1]).toBe(1)
			-- the quitter is skipped at the end; the teammates' losses are forgiven
			local resolution = ResultResolver.resolve(match, results(2), NO_BOTS)
			t.expect(resolution.Summaries[3]).toBeNil()
			t.expect(resolution.Summaries[1].LossFactor).toBe(RankedConfig.Abandon.TeammateLossForgiveness)
			local summary = ResultResolver.abandonSummary(match, 3)
			t.expect(summary.Abandon).toBe(true)
			t.expect(summary.Outcome).toBe("Loss")
		end)

		t.it("makes an early quit a remake and uses the leave time of a player inside the grace", function()
			local early = tracker()
			early:MarkPlaying(100)
			t.expect(early:Quit(6, 100 + REMAKE - 1)).toBe(true)
			t.expect(early.Remade).toBe(true)
			local loading = tracker()
			t.expect(loading:Quit(6, 5)).toBe(true) -- before Playing
			t.expect(loading.Remade).toBe(true)
			-- left the server inside the remake window, quit (via the match) after it: a remake
			local graced = tracker()
			graced:MarkPlaying(100)
			graced:Disconnected(2, 100 + REMAKE - 2)
			t.expect(graced:Quit(2, 100 + REMAKE + 20)).toBe(true)
			t.expect(graced:GetPresence(2)).toBe("Abandoned")
			t.expect(graced.Remade).toBe(true)
			t.expect(#graced:Expire(10000)).toBe(0)
		end)

		t.it("ignores quits after the end and from players outside the roster", function()
			local match = tracker()
			t.expect(match:Quit(99, 1)).toBe(false)
			match:End()
			t.expect(match:Quit(2, 1)).toBe(false)
			t.expect(match:GetPresence(2)).toBe("Present")
		end)

		t.it("ignores leaves after the end and players outside the roster", function()
			local match = tracker()
			t.expect(match:Disconnected(99, 1)).toBe(false)
			match:End()
			t.expect(match:Disconnected(2, 1)).toBe(false)
			match:Flag(99, "Ignore")
			t.expect(match.Flagged[99]).toBeNil()
		end)
	end)

	t.describe("ResultResolver", function()
		t.it("rates the winners up and the losers down with team means from the snapshot", function()
			local match = tracker()
			local resolution = ResultResolver.resolve(match, results(1), NO_BOTS)
			t.expect(resolution.Rated).toBe(true)
			local winner, loser = resolution.Summaries[1], resolution.Summaries[5]
			t.expect(winner.Outcome).toBe("Win")
			t.expect(loser.Outcome).toBe("Loss")
			t.expect(winner.OwnMean).toBe(1600)
			t.expect(winner.OppMean).toBe(1400)
			t.expect(loser.OwnMean).toBe(1400)
			t.expect(winner.MarginFactor).toBeCloseTo(1, 1e-9) -- 12.5 pp is half of TurfWar's full margin
			local draw = ResultResolver.resolve(tracker(), results(nil, { ModeData = { Margin = 0 } }), NO_BOTS)
			t.expect(draw.Summaries[2].Outcome).toBe("Draw")
			t.expect(draw.Summaries[2].MarginFactor).toBeCloseTo(RankedConfig.Margin.MinFactor, 1e-9)
		end)

		t.it("does not rate errors, remakes, short matches or matches with bots", function()
			t.expect(ResultResolver.resolve(tracker(), results(1, { Winner = { Kind = "Draw", Reason = "Error" } }), NO_BOTS).Reason).toBe("Error")
			local remade = tracker()
			remade.Remade = true
			local remake = ResultResolver.resolve(remade, results(1), NO_BOTS)
			t.expect(remake.Rated).toBe(false)
			t.expect(remake.Reason).toBe("Remake")
			t.expect(remake.Unrated[1]).toBe("Remake")
			t.expect(ResultResolver.resolve(tracker(), results(1, { DurationPlayed = 20 }), NO_BOTS).Reason).toBe("TooShort")
			t.expect(ResultResolver.resolve(tracker(), results(1), { Bots = { [2] = 1 } }).Reason).toBe("BotsPresent")
			t.expect(ResultResolver.resolve(tracker(), results(1, { MatchId = "other" }), NO_BOTS).Rated).toBe(false)
		end)

		t.it("lets Studio DevRanked matches count bots as opponents", function()
			local solo = MatchTracker.new({
				MatchId = "M1",
				QueueId = "RankedTurfWar",
				ModeId = "TurfWar",
				SeasonId = 1,
				Dev = true,
				Roster = { { UserId = 1, TeamId = 1, Rating = 1500, Rd = 350 } },
				LaunchedAt = 0,
			})
			local blocked = ResultResolver.resolve(solo, results(1, { DurationPlayed = 5 }), NO_BOTS)
			t.expect(blocked.Reason).toBe("NoOpponents")
			local resolution = ResultResolver.resolve(solo, results(1, { DurationPlayed = 5 }), { Bots = { [1] = 1, [2] = 2 } })
			t.expect(resolution.Rated).toBe(true)
			local summary = resolution.Summaries[1]
			t.expect(summary.Outcome).toBe("Win")
			t.expect(summary.OppMean).toBe(RankedConfig.Rating.BotRating.Rating)
			t.expect(summary.OppRd).toBe(RankedConfig.Rating.BotRating.Rd)
		end)

		t.it("rates flagged players without gains (a loss still counts), zeroes their team's gains and forgives their victims", function()
			local match = tracker()
			match:Flag(2, "Ignore")
			local resolution = ResultResolver.resolve(match, results(1), NO_BOTS)
			-- (audit 2026-11-12, server_match#16) the flagged player is rated, not skipped: a win gains nothing ...
			t.expect(resolution.Unrated[2]).toBeNil()
			t.expect(resolution.Summaries[2].Outcome).toBe("Win")
			t.expect(resolution.Summaries[2].GainFactor).toBe(0)
			t.expect(resolution.Summaries[1].GainFactor).toBe(0)
			t.expect(resolution.Summaries[5].LossFactor).toBe(0)
			local lost = ResultResolver.resolve(match, results(2), NO_BOTS)
			t.expect(lost.Summaries[5].GainFactor).toBe(1)
			t.expect(lost.Summaries[1].LossFactor).toBe(1)
			-- ... and a loss counts in full
			t.expect(lost.Summaries[2].Outcome).toBe("Loss")
			t.expect(lost.Summaries[2].LossFactor).toBe(1)
		end)

		t.it("skips abandoners and forgives their teammates' losses", function()
			local match = tracker()
			match:MarkPlaying(0)
			match:Disconnected(6, REMAKE + 1)
			match:Expire(REMAKE + 1 + GRACE + 1)
			local resolution = ResultResolver.resolve(match, results(1), NO_BOTS)
			t.expect(resolution.Summaries[6]).toBeNil()
			t.expect(resolution.Summaries[5].LossFactor).toBe(RankedConfig.Abandon.TeammateLossForgiveness)
			t.expect(resolution.Summaries[1].LossFactor).toBe(1)
			local abandon = ResultResolver.abandonSummary(match, 6)
			t.expect(abandon.Abandon).toBe(true)
			t.expect(abandon.Outcome).toBe("Loss")
			t.expect(abandon.OwnMean).toBe(1400)
			t.expect(abandon.OppMean).toBe(1600)
			t.expect(abandon.MarginFactor).toBe(RankedConfig.Margin.MaxFactor)
			t.expect(ResultResolver.abandonSummary(match, 99)).toBeNil()
		end)

		-- (audit 2026-11-12, server_match#15) a premade can't rotate a quitter to halve its losses
		t.it("forgives only teammates outside the abandoner's party", function()
			local roster = {}
			for userId = 1, 8 do
				table.insert(roster, {
					UserId = userId,
					TeamId = if userId <= 4 then 1 else 2,
					Rating = if userId <= 4 then 1600 else 1400,
					Rd = 100,
					PartyId = if userId == 5 or userId == 6 then "P1" else nil,
				})
			end
			local match = MatchTracker.new({
				MatchId = "M1",
				QueueId = "RankedTurfWar",
				ModeId = "TurfWar",
				SeasonId = 1,
				Dev = false,
				Roster = roster,
				LaunchedAt = 0,
				ReconnectGrace = GRACE,
				RemakeWindow = REMAKE,
			})
			match:MarkPlaying(0)
			t.expect(match:Quit(6, REMAKE + 5)).toBe(true)
			local resolution = ResultResolver.resolve(match, results(1), NO_BOTS)
			t.expect(resolution.Summaries[5].LossFactor).toBe(1) -- the quitter's party mate
			t.expect(resolution.Summaries[7].LossFactor).toBe(RankedConfig.Abandon.TeammateLossForgiveness)
			t.expect(resolution.Summaries[8].LossFactor).toBe(RankedConfig.Abandon.TeammateLossForgiveness)
		end)

		t.it("gives a player still inside the grace window their team's result", function()
			local match = tracker()
			match:MarkPlaying(0)
			match:Disconnected(4, 100)
			local resolution = ResultResolver.resolve(match, results(1), NO_BOTS)
			t.expect(resolution.Summaries[4].Outcome).toBe("Win")
		end)
	end)
end
