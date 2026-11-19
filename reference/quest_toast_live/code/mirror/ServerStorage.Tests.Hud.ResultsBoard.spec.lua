--!strict
-- Hud/ResultsBoard — the results screen's rows after a round (WAVE_H §3.4): both teams with leavers kept
-- (Left), kills / assists / deaths / score, MVP and medals, the viewer's team left, titles per outcome and
-- the team score share.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local ResultsBoard = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Models.ResultsBoard)

local NAMES: { [number]: string } = { [1] = "You", [2] = "Ann", [3] = "Bo", [4] = "Cy", [5] = "Di" }

local function nameOf(id: number): string
	return NAMES[id] or ("Player " .. id)
end

local function teamName(teamId: number): string
	return if teamId == 1 then "Lime" else "Magenta"
end

local function result(id: number, team: number, score: number, kills: number, deaths: number, assists: number, extra: { [string]: any }?): any
	local row: { [string]: any } = {
		CombatantId = id,
		TeamId = team,
		Score = score,
		Kills = kills,
		Deaths = deaths,
		Assists = assists,
		TurfPoints = 0,
		Medals = {},
	}
	local more: { [string]: any } = extra or {}
	for key, value in more do
		row[key] = value
	end
	return row
end

local function results(winnerTeam: number?): any
	return {
		MatchId = "m1",
		ModeId = "TeamDeathmatch",
		MapId = "TidewaterPlaza",
		DurationPlayed = 600,
		Winner = if winnerTeam ~= nil
			then { Kind = "Team", TeamId = winnerTeam, Reason = "Score limit" }
			else { Kind = "Draw", Reason = "Time" },
		Teams = { { TeamId = 1, Score = 300 }, { TeamId = 2, Score = 100 } },
		Combatants = {
			result(1, 1, 5, 5, 2, 1),
			result(3, 1, 9, 9, 4, 0, { Medals = { "MVP", "TopSplatter" } }),
			result(5, 1, 5, 5, 1, 3),
			result(2, 2, 7, 7, 3, 2),
			result(4, 2, 2, 2, 6, 0, { Left = true }),
			result(40, 2, 1, 1, 0, 0, { Left = true, DisplayName = "Gone" }),
		},
	}
end

local function names(rows: { ResultsBoard.Row }): { string }
	local list: { string } = {}
	for _, row in rows do
		table.insert(list, row.Name)
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("ResultsBoard", function()
		t.it("keeps every row of both teams, leavers included and marked", function()
			local board = ResultsBoard.build(results(1), 1, 1, nameOf, teamName)
			t.expect(board.Left.TeamId).toBe(1)
			t.expect(board.Right.TeamId).toBe(2)
			t.expect(#board.Left.Rows).toBe(3)
			t.expect(#board.Right.Rows).toBe(3)
			t.expect(names(board.Right.Rows)).toEqual({ "Ann", "Cy", "Gone" })
			t.expect(board.Right.Rows[2].Left).toBe(true)
			t.expect(board.Right.Rows[3].Left).toBe(true)
			t.expect(board.Right.Rows[3].Name).toBe("Gone") -- the result's own name (the client never saw them)
			t.expect(board.Right.Rows[1].Left).toBe(false)
		end)

		t.it("sorts by score, then kills, fewer deaths, assists; the MVP and the viewer are flagged", function()
			local board = ResultsBoard.build(results(1), 1, 1, nameOf, teamName)
			-- Bo 9; then You and Di both 5 / 5 kills: Di has fewer deaths
			t.expect(names(board.Left.Rows)).toEqual({ "Bo", "Di", "You" })
			t.expect(board.Left.Rows[1].Mvp).toBe(true)
			t.expect(board.Left.Rows[1].Medals).toEqual({ "MVP", "TopSplatter" })
			t.expect(board.Left.Rows[3].IsLocal).toBe(true)
			t.expect(board.LocalRow and board.LocalRow.Id).toBe(1)
			t.expect(board.Left.Rows[1].ScoreRatio).toBe(1)
			t.expect(board.Left.Rows[3].ScoreRatio).toBeCloseTo(5 / 9, 1e-9)
			t.expect(board.Left.Rows[1].Kills).toBe(9)
			t.expect(board.Left.Rows[2].Assists).toBe(3)
		end)

		t.it("titles the outcome for the viewer and puts the viewer's team left", function()
			local win = ResultsBoard.build(results(1), 1, 1, nameOf, teamName)
			t.expect(win.Outcome).toBe("Win")
			t.expect(win.Title).toBe("VICTORY!")
			t.expect(win.Left.Won).toBe(true)
			t.expect(win.ScoreShare).toBeCloseTo(0.75, 1e-9)
			local loss = ResultsBoard.build(results(1), 2, 2, nameOf, teamName)
			t.expect(loss.Outcome).toBe("Loss")
			t.expect(loss.Title).toBe("DEFEAT")
			t.expect(loss.Left.TeamId).toBe(2)
			t.expect(loss.Right.Won).toBe(true)
			t.expect(loss.ScoreShare).toBeCloseTo(0.25, 1e-9)
			local draw = ResultsBoard.build(results(nil), 1, 1, nameOf, teamName)
			t.expect(draw.Outcome).toBe("Draw")
			t.expect(draw.Title).toBe("DRAW!")
		end)

		t.it("gives spectators the winner's name and finds the viewer's team from the results", function()
			local spectator = ResultsBoard.build(results(2), nil, 0, nameOf, teamName)
			t.expect(spectator.Outcome).toBe("None")
			t.expect(spectator.Title).toBe("MAGENTA WINS!")
			t.expect(spectator.Left.TeamId).toBe(1)
			local found = ResultsBoard.build(results(2), 2, 0, nameOf, teamName)
			t.expect(found.Left.TeamId).toBe(2) -- the viewer's row says team 2
			t.expect(found.Outcome).toBe("Win")
			local drawSpectator = ResultsBoard.build(results(nil), nil, 0, nameOf, teamName)
			t.expect(drawSpectator.Title).toBe("DRAW!")
		end)

		t.it("(Chat 43) a lobby player whose record keeps an old team is a spectator, not a loser", function()
			-- id 77 has no row (they waited in the lobby); their record still says team 2
			local lobby = ResultsBoard.build(results(1), 77, 2, nameOf, teamName)
			t.expect(lobby.Outcome).toBe("None")
			t.expect(lobby.Title).toBe("LIME WINS!")
			t.expect(lobby.Left.TeamId).toBe(1)
			t.expect(lobby.LocalRow).toBeNil()
			local lobbyDraw = ResultsBoard.build(results(nil), 77, 2, nameOf, teamName)
			t.expect(lobbyDraw.Outcome).toBe("None")
			t.expect(lobbyDraw.Title).toBe("DRAW!")
		end)

		t.it("survives missing numbers and a zero-score round", function()
			local raw = results(1)
			raw.Teams = { { TeamId = 1, Score = 0 }, { TeamId = 2, Score = 0 } }
			raw.Combatants = { { CombatantId = 1, TeamId = 1, Score = 0 / 0, Medals = "bad" } :: any }
			local board = ResultsBoard.build(raw, 1, 1, nameOf, teamName)
			t.expect(board.ScoreShare).toBe(0.5)
			t.expect(board.Left.Rows[1].Score).toBe(0)
			t.expect(board.Left.Rows[1].Kills).toBe(0)
			t.expect(board.Left.Rows[1].ScoreRatio).toBe(0)
			t.expect(#board.Left.Rows[1].Medals).toBe(0)
			t.expect(#board.Right.Rows).toBe(0)
		end)
	end)
end
