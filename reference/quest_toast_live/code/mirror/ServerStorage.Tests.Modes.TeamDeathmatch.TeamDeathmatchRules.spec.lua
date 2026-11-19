--!strict
-- TeamDeathmatchMode on a fake MatchContext: which splats score, the splat limit, sudden-death
-- overtime, winner / draw, and the results (MODE_API §6 Results conventions).

local ServerScriptService = game:GetService("ServerScriptService")

local TeamDeathmatchMode = require(ServerScriptService.Server.Modes.TeamDeathmatchMode)
local ModeFakes = require(script.Parent.Support.ModeFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local mode = TeamDeathmatchMode

return function(t: TestKit.Context)
	t.describe("scoring", function()
		t.it("scores an enemy splat for the killer's team and the killer", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(2)) -- 1,3 on team 1; 2,4 on team 2
			ModeFakes.kill(mode, fake, 2, 1)
			ModeFakes.kill(mode, fake, 4, 1)
			ModeFakes.kill(mode, fake, 1, 2)
			t.expect(fake.TeamScores).toEqual({ [1] = 2, [2] = 1 })
			t.expect(fake.CombatantScores).toEqual({ [1] = 2, [2] = 1 })
		end)

		t.it("ignores self-splats, friendly fire, non-participants and malformed killer ids", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(2))
			ModeFakes.kill(mode, fake, 1, nil, "Environment") -- fell into the sea, nobody credited
			ModeFakes.kill(mode, fake, 3, 3) -- own bomb
			ModeFakes.kill(mode, fake, 3, 1) -- friendly fire (lobby FriendlyFire on)
			ModeFakes.kill(mode, fake, 2, 99) -- killer is not in the match
			ModeFakes.kill(mode, fake, 99, 1) -- victim is not in the match
			mode.OnPlayerKilled(fake.Context, { VictimId = 2, KillerId = 1.5, AssistIds = {}, SourceKind = "Weapon" } :: any)
			mode.OnPlayerKilled(fake.Context, { VictimId = 2, KillerId = "1", AssistIds = {}, SourceKind = "Weapon" } :: any)
			t.expect(fake.TeamScores).toEqual({})
			t.expect(fake.CombatantScores).toEqual({})
		end)

		t.it("counts a sea splat DamageService credits to the last attacker", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(1))
			ModeFakes.kill(mode, fake, 2, 1, "Environment")
			t.expect(fake.TeamScores[1]).toBe(1)
		end)
	end)

	t.describe("end conditions", function()
		t.it("ends at once when a team reaches the splat limit (lobby override honoured)", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(2), { Settings = { ScoreLimit = 3 } })
			ModeFakes.kill(mode, fake, 2, 1)
			ModeFakes.kill(mode, fake, 4, 3)
			t.expect(mode.CheckEndCondition(fake.Context)).toBeNil()
			ModeFakes.kill(mode, fake, 2, 3)
			t.expect(mode.CheckEndCondition(fake.Context)).toBe("Score limit")
			local winner, results = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Score limit" })
			t.expect(results.ModeData.ScoreLimit).toBe(3)
		end)

		t.it("plays to time without a limit, and the team with more splats wins", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(2), { Settings = { ScoreLimit = 100 } })
			ModeFakes.kill(mode, fake, 1, 2)
			ModeFakes.kill(mode, fake, 3, 4)
			ModeFakes.kill(mode, fake, 2, 1)
			t.expect(mode.CheckEndCondition(fake.Context)).toBeNil()
			t.expect(mode.ShouldEnterOvertime(fake.Context)).toBe(false)
			local winner = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Team", TeamId = 2, Reason = "Most splats" })
		end)

		t.it("goes to sudden-death overtime on a tie at time; the next team splat wins", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(2))
			ModeFakes.kill(mode, fake, 1, 2)
			ModeFakes.kill(mode, fake, 2, 1)
			t.expect(mode.ShouldEnterOvertime(fake.Context)).toBe(true)
			fake.Overtime = true
			t.expect(mode.CheckEndCondition(fake.Context)).toBeNil()
			ModeFakes.kill(mode, fake, 1, 1) -- a self-splat in overtime changes nothing
			t.expect(mode.CheckEndCondition(fake.Context)).toBeNil()
			ModeFakes.kill(mode, fake, 3, 4)
			t.expect(mode.CheckEndCondition(fake.Context)).toBe("Sudden death")
			local winner = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Team", TeamId = 2, Reason = "Sudden death" })
		end)

		t.it("calls a 0-0 match overtime too, and a tie when the overtime cap runs out is a draw", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(2))
			t.expect(mode.ShouldEnterOvertime(fake.Context)).toBe(true)
			fake.Overtime = true
			ModeFakes.kill(mode, fake, 2, 1)
			ModeFakes.kill(mode, fake, 1, 2)
			local winner, results = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Draw", Reason = "Tie" })
			t.expect(results.ModeData.Overtime).toBe(true)
			t.expect(results.ModeData.Margin).toBe(0)
		end)
	end)

	t.describe("results", function()
		t.it("reports team splats, per-combatant splats, MatchService stats, whole turf points and medals", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(2), { Elapsed = 187.5 })
			fake:SetStats(1, { TurfPoints = 120.6, Assists = 1 })
			fake:SetStats(2, { TurfPoints = 44.4 })
			fake:SetStats(3, { TurfPoints = 0 })
			fake:SetStats(4, { TurfPoints = 12 })
			ModeFakes.kill(mode, fake, 2, 1)
			ModeFakes.kill(mode, fake, 4, 1)
			ModeFakes.kill(mode, fake, 2, 3)
			ModeFakes.kill(mode, fake, 1, 4)
			local winner, results = ModeFakes.finish(mode, fake)
			t.expect(winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Most splats" })
			t.expect(results.MatchId).toBe("match-chat15")
			t.expect(results.ModeId).toBe("TeamDeathmatch")
			t.expect(results.DurationPlayed).toBe(187.5)
			t.expect(results.Teams).toEqual({ { TeamId = 1, Score = 3 }, { TeamId = 2, Score = 1 } })
			t.expect(results.ModeData).toEqual({ ScoreLimit = 30, TeamSplats = { 3, 1 }, Margin = 2, Overtime = false })
			local rows = ModeFakes.rowsById(results)
			t.expect(#results.Combatants).toBe(4)
			t.expect(rows[1]).toEqual({
				CombatantId = 1,
				TeamId = 1,
				Score = 2,
				Kills = 2,
				Deaths = 1,
				Assists = 1,
				TurfPoints = 121,
				Medals = { "MVP", "TurfKing", "TopSplatter" },
			})
			t.expect(rows[2].Score).toBe(0)
			t.expect(rows[2].Deaths).toBe(2)
			t.expect(rows[2].TurfPoints).toBe(44)
			-- Bravo's best painter without the crown, top-3 turf without a splat.
			t.expect(rows[2].Medals).toEqual({ "TopInker", "PurePainter" })
			t.expect(rows[3].Score).toBe(1)
			t.expect(rows[3].Medals).toEqual({ "Untouchable" }) -- the only active player never splatted
			t.expect(rows[4].Score).toBe(1)
			t.expect(rows[4].Medals).toEqual({})
			-- The revealed scores equal the results.
			t.expect(fake.TeamScores).toEqual({ [1] = 3, [2] = 1 })
			t.expect(fake.CombatantScores).toEqual({ [1] = 2, [2] = 0, [3] = 1, [4] = 1 })
		end)

		t.it("ranks the MVP by splats first (MVP_SPLATS), only on the winning team", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(2))
			fake:SetStats(1, { TurfPoints = 400 }) -- big painter, one splat
			fake:SetStats(3, { TurfPoints = 50 }) -- three splats
			fake:SetStats(2, { TurfPoints = 10 })
			ModeFakes.kill(mode, fake, 2, 1)
			ModeFakes.kill(mode, fake, 2, 3)
			ModeFakes.kill(mode, fake, 4, 3)
			ModeFakes.kill(mode, fake, 2, 3)
			local _, results = ModeFakes.finish(mode, fake)
			local rows = ModeFakes.rowsById(results)
			t.expect(rows[3].Medals).toContain("MVP")
			t.expect(rows[1].Medals).never.toContain("MVP")
		end)

		t.it("sanitises broken stats and survives an empty roster", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(1))
			fake:SetStats(1, { TurfPoints = 0 / 0, Kills = math.huge, Deaths = -3, Assists = "x" })
			local _, results = ModeFakes.finish(mode, fake)
			local row = ModeFakes.rowsById(results)[1]
			t.expect(row.TurfPoints).toBe(0)
			t.expect(row.Kills).toBe(0)
			t.expect(row.Deaths).toBe(0)
			t.expect(row.Assists).toBe(0)

			local empty = ModeFakes.context(mode, {})
			local winner, emptyResults = ModeFakes.finish(mode, empty)
			t.expect(winner).toEqual({ Kind = "Draw", Reason = "Tie" })
			t.expect(emptyResults.Combatants).toEqual({})
			t.expect(#emptyResults.Teams).toBe(2)
		end)

		t.it("judges once: BuildResults reuses the frozen judge even if scores change afterwards", function()
			local fake = ModeFakes.context(mode, ModeFakes.teams(1))
			ModeFakes.kill(mode, fake, 2, 1)
			fake.Frozen = true
			fake.Finalizing = true
			local winner = mode.DetermineWinner(fake.Context)
			fake.TeamScores[2] = 9 -- a late write that slipped through must not change the results
			local results = mode.BuildResults(fake.Context, winner)
			t.expect(results.Teams).toEqual({ { TeamId = 1, Score = 1 }, { TeamId = 2, Score = 0 } })
		end)
	end)
end
