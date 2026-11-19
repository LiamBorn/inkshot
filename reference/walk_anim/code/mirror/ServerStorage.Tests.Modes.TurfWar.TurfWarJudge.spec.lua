--!strict
-- Judging: DetermineWinner compares the two teams' scoreable cells from the (frozen) coverage; an
-- exact tie is a draw (GAMEPLAY.md Q2); the judge numbers land in ModeData with INKWAVE's tags.

local ServerScriptService = game:GetService("ServerScriptService")

local TurfWarMode = require(ServerScriptService.Server.Modes.TurfWarMode)
local TurfWarFakes = require(script.Parent.Support.TurfWarFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local function judged(total: number, byOwner: { [number]: any }): (any, any, TurfWarFakes.FakeContext)
	local fake = TurfWarFakes.context(TurfWarMode, TurfWarFakes.lobby())
	fake:SetCoverage(total, byOwner)
	local winner, results = TurfWarFakes.finish(TurfWarMode, fake)
	return winner, results, fake
end

return function(t: TestKit.Context)
	t.describe("winner", function()
		t.it("goes to the team with more scoreable cells", function()
			local alpha = judged(1000, { [0] = 450, [1] = 300, [2] = 250 })
			t.expect(alpha).toEqual({ Kind = "Team", TeamId = 1, Reason = "Most turf" })
			local bravo = judged(1000, { [0] = 450, [1] = 250, [2] = 300 })
			t.expect(bravo).toEqual({ Kind = "Team", TeamId = 2, Reason = "Most turf" })
		end)

		t.it("is a draw on exactly equal cell counts (no coin flip), while a one-cell lead still wins", function()
			t.expect((judged(1000, { [0] = 500, [1] = 250, [2] = 250 }))).toEqual({ Kind = "Draw", Reason = "Tie" })
			t.expect((judged(1000, { [0] = 1000 }))).toEqual({ Kind = "Draw", Reason = "Tie" })
			t.expect((judged(24192, { [1] = 12095, [2] = 12096 }))).toEqual({ Kind = "Team", TeamId = 2, Reason = "Most turf" })
			t.expect((judged(24192, { [1] = 12096, [2] = 12095 }))).toEqual({ Kind = "Team", TeamId = 1, Reason = "Most turf" })
		end)

		t.it("only compares the two teams: neutral cells and foreign owners never win", function()
			local winner, results = judged(1000, { [0] = 570, [1] = 10, [2] = 20, [7] = 400 })
			t.expect(winner).toEqual({ Kind = "Team", TeamId = 2, Reason = "Most turf" })
			t.expect(results.ModeData.TeamCells).toEqual({ 10, 20 })
			t.expect(results.ModeData.NeutralCells).toBe(570)
		end)

		t.it("treats a map without scoreable turf, or broken counts, as a 0 % draw", function()
			local empty, emptyResults = judged(0, {})
			t.expect(empty).toEqual({ Kind = "Draw", Reason = "Tie" })
			t.expect(emptyResults.Teams[1].TurfFraction).toBe(0)
			t.expect(emptyResults.Teams[2].TurfFraction).toBe(0)
			local broken, brokenResults = judged(0 / 0, { [1] = -5, [2] = 0 / 0 })
			t.expect(broken).toEqual({ Kind = "Draw", Reason = "Tie" })
			t.expect(brokenResults.Teams).toEqual({
				{ TeamId = 1, Score = 0, TurfFraction = 0 },
				{ TeamId = 2, Score = 0, TurfFraction = 0 },
			})
		end)

		t.it("keeps turf fractions within 0..1 even when the counts are inconsistent", function()
			local winner, results = judged(100, { [1] = 150, [2] = 20 })
			t.expect(winner.TeamId).toBe(1)
			t.expect(results.Teams[1].TurfFraction).toBe(1)
			t.expect(results.Teams[2].TurfFraction).toBeCloseTo(0.2, 1e-12)
		end)
	end)

	t.describe("score lock", function()
		t.it("reads the coverage once, when judging, and BuildResults reports that same count", function()
			local fake = TurfWarFakes.context(TurfWarMode, TurfWarFakes.lobby())
			fake:SetCoverage(1000, { [0] = 450, [1] = 300, [2] = 250 })
			t.expect(fake.CoverageReads).toBe(0)
			local winner = TurfWarMode.DetermineWinner(fake.Context)
			t.expect(fake.CoverageReads).toBe(1)
			-- Paint that lands after the judge must not change the published numbers.
			fake:SetCoverage(1000, { [0] = 100, [1] = 100, [2] = 800 })
			local results: any = TurfWarMode.BuildResults(fake.Context, winner)
			t.expect(fake.CoverageReads).toBe(1)
			t.expect(winner.TeamId).toBe(1)
			t.expect(results.Teams[1].Score).toBe(300)
			t.expect(results.Teams[2].Score).toBe(250)
			t.expect(results.ModeData.TeamCells).toEqual({ 300, 250 })
		end)

		t.it("judges on its own when BuildResults runs without a prior DetermineWinner", function()
			local fake = TurfWarFakes.context(TurfWarMode, TurfWarFakes.lobby())
			fake:SetCoverage(1000, { [1] = 40, [2] = 60 })
			local results: any = TurfWarMode.BuildResults(fake.Context, { Kind = "Team", TeamId = 2, Reason = "Most turf" })
			t.expect(results.Teams[1].Score).toBe(40)
			t.expect(results.Teams[2].Score).toBe(60)
		end)
	end)

	t.describe("judge data", function()
		t.it("carries the cells, percentages, margin and neutral remainder of the judged count", function()
			local _, results = judged(24192, { [0] = 13192, [1] = 6000, [2] = 5000 })
			local data = results.ModeData
			t.expect(data.TotalScoreableCells).toBe(24192)
			t.expect(data.NeutralCells).toBe(13192)
			t.expect(data.TeamCells).toEqual({ 6000, 5000 })
			t.expect(data.TurfPercents[1]).toBeCloseTo(6000 / 24192 * 100, 1e-9)
			t.expect(data.TurfPercents[2]).toBeCloseTo(5000 / 24192 * 100, 1e-9)
			t.expect(data.Margin).toBeCloseTo(1000 / 24192 * 100, 1e-9)
			t.expect(data.Decimals).toBe(1)
			t.expect(data.Tags).toEqual({})
		end)

		t.it("asks for two decimals only when different counts would print the same with one (Q2)", function()
			local winner, near = judged(20000, { [1] = 5001, [2] = 5000 })
			t.expect(winner.TeamId).toBe(1)
			t.expect(near.ModeData.Decimals).toBe(2)
			local _, clear = judged(20000, { [1] = 5100, [2] = 5000 })
			t.expect(clear.ModeData.Decimals).toBe(1)
			local _, draw = judged(20000, { [1] = 5000, [2] = 5000 })
			t.expect(draw.ModeData.Decimals).toBe(1)
		end)

		t.it("tags a photo finish below 3 points and a landslide from 20 points (INKWAVE match tags)", function()
			local function tags(alpha: number, bravo: number): { string }
				local _, results = judged(1000, { [1] = alpha, [2] = bravo })
				return results.ModeData.Tags
			end
			t.expect(tags(300, 300)).toEqual({ "PhotoFinish" })
			t.expect(tags(325, 300)).toEqual({ "PhotoFinish" })
			t.expect(tags(335, 300)).toEqual({})
			t.expect(tags(300, 495)).toEqual({})
			t.expect(tags(505, 300)).toEqual({ "Landslide" })
		end)
	end)
end
