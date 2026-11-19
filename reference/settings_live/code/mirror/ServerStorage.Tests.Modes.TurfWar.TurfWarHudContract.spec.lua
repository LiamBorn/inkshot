--!strict
-- Turf War results read through the HUD's own view models (Chat 14's JudgeModel; the results screen's
-- ResultsBoard since Chat 34): the judge reveal and the results show our fractions, winner, draw, decimals
-- and the MVP.

local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local TurfWarMode = require(ServerScriptService.Server.Modes.TurfWarMode)
local TurfWarFakes = require(script.Parent.Support.TurfWarFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local UIController = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local JudgeModel = require(UIController.ViewModels.JudgeModel)
local ResultsBoard = require(UIController.MatchHud.Models.ResultsBoard)

local TOTAL = 24192
local TEAM_NAMES = { "Tangerine", "Cobalt" }

local function teamName(teamId: number): string
	return TEAM_NAMES[teamId] or "?"
end

local function nameOf(id: number): string
	return "Kid" .. id
end

local function board(results: any, localId: number, localTeam: number): ResultsBoard.Board
	return ResultsBoard.build(results, localId, localTeam, nameOf, teamName)
end

-- Turf War results for a 4v4 where Alpha owns `alpha` cells and Bravo `bravo` cells.
local function turfResults(alpha: number, bravo: number): any
	local fake = TurfWarFakes.context(TurfWarMode, TurfWarFakes.lobby())
	fake:SetCoverage(TOTAL, { [0] = TOTAL - alpha - bravo, [1] = alpha, [2] = bravo })
	fake:SetStats(1, { TurfPoints = 500, Kills = 2, Deaths = 0 })
	fake:SetStats(2, { TurfPoints = 300, Kills = 1, Deaths = 1 })
	local _, results = TurfWarFakes.finish(TurfWarMode, fake)
	return results
end

return function(t: TestKit.Context)
	t.it("feeds the judge reveal: fractions per side and the winning team's stamp", function()
		local results = turfResults(5000, 6000)
		local alphaView = JudgeModel.fromResults(results, 1, teamName)
		t.expect(alphaView).never.toBeNil()
		if alphaView then
			t.expect(alphaView.TeamA).toBe(1)
			t.expect(alphaView.FractionA).toBeCloseTo(5000 / TOTAL, 1e-12)
			t.expect(alphaView.FractionB).toBeCloseTo(6000 / TOTAL, 1e-12)
			t.expect(alphaView.Winner).toBe("B")
			t.expect(JudgeModel.stampText(alphaView)).toBe("COBALT WINS!")
		end
		local bravoView = JudgeModel.fromResults(results, 2, teamName)
		t.expect(bravoView and bravoView.Winner).toBe("A")
		t.expect(bravoView and bravoView.FractionA).toBeCloseTo(6000 / TOTAL, 1e-12)
	end)

	t.it("shows an exact draw as IT'S A TIE! and a DRAW! results screen without a crown", function()
		local results = turfResults(5000, 5000)
		local judge = JudgeModel.fromResults(results, 1, teamName)
		t.expect(judge and judge.Winner).toBe("Draw")
		if judge then
			t.expect(JudgeModel.stampText(judge)).toBe("IT'S A TIE!")
		end
		local view = board(results, 1, 1)
		t.expect(view.Outcome).toBe("Draw")
		t.expect(view.Title).toBe("DRAW!")
		t.expect(view.Left.Won).toBe(false)
		t.expect(view.Right.Won).toBe(false)
	end)

	t.it("asks for the same decimals as the HUD's two-decimal rule (GAMEPLAY Q2)", function()
		for _, pair in { { 5001, 5000 }, { 6000, 5000 }, { 5000, 5000 } } do
			local results = turfResults(pair[1], pair[2])
			local fractionA, fractionB = results.Teams[1].TurfFraction, results.Teams[2].TurfFraction
			t.expect(results.ModeData.Decimals).toBe(JudgeModel.decimalsFor(fractionA, fractionB))
		end
		t.expect(turfResults(5001, 5000).ModeData.Decimals).toBe(2)
	end)

	t.it("puts the winner, the medals and the MVP row on the results screen", function()
		local results = turfResults(6000, 5000)
		local view = board(results, 1, 1)
		t.expect(view.Outcome).toBe("Win")
		t.expect(view.Title).toBe("VICTORY!")
		t.expect(view.Left.TeamId).toBe(1)
		t.expect(view.Left.Won).toBe(true)
		t.expect(view.Right.Won).toBe(false)
		local localRow = view.LocalRow
		t.expect(localRow and localRow.Medals).toEqual({ "MVP", "TurfKing", "TopSplatter", "Untouchable" })
		local mvpRows: { number } = {}
		for _, team in { view.Left, view.Right } do
			for _, row in team.Rows do
				if row.Mvp then
					table.insert(mvpRows, row.Id)
				end
			end
		end
		t.expect(mvpRows).toEqual({ 1 })
		t.expect(board(results, 2, 2).Outcome).toBe("Loss")
	end)
end
