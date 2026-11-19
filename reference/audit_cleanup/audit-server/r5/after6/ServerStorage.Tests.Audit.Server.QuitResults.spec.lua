--!strict
-- Audit/Server (2026-11-13, round 5: server_match#34): QUIT MATCH and the results rows, a rule option whose default keeps
-- today's behaviour. MatchConfig.QuitResultsRow = false (today): a quitter gets no row (Chat 27B). true: the quitter gets the
-- same Left row a player who disconnected gets (team, stats, score, participation). On the Match harness (MatchFakes).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local MatchFakes = require(script.Parent.Parent.Parent.Match.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant

local function phaseIs(h: MatchFakes.Harness, phase: string): () -> boolean
	return function(): boolean
		return h:Phase() == phase
	end
end

-- A short Dummy match: 2 splats 1, 3 presses QUIT MATCH; returns the results rows by combatant id.
local function playWithQuitter(on: boolean): ({ [number]: any }, number)
	local players = { combatant(1), combatant(2), combatant(3), combatant(4, "Bot") }
	local h = MatchFakes.harness({
		Combatants = players,
		Configure = function(config: any)
			config.QuitResultsRow = on
		end,
	})
	h.Machine:SetPhaseDurations({ Ended = 0.2 })
	h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", ScoreLimit = 10, Duration = 3 })
	assert(h:RunUntil(phaseIs(h, "Playing"), 10), "the match did not start")
	h.Fake:Eliminate(1, 3) -- the quitter-to-be splats 1
	local matchId = h.Machine:GetMatchId() :: string
	assert((h.Machine:LeaveMatch(3, matchId)), "QUIT MATCH was refused")
	assert(h:RunUntil(phaseIs(h, "Results"), 20), "the match did not end")
	local rows: { [number]: any } = {}
	for _, row in h.Ended[1].Combatants do
		rows[row.CombatantId] = row
	end
	return rows, players[3].TeamId
end

return function(t: TestKit.Context)
	t.describe("QUIT MATCH results row (server_match#34)", function()
		t.it("is off today", function()
			t.expect(MatchConfig.QuitResultsRow).toBe(false)
		end)

		t.it("off: the quitter gets no row (Chat 27B)", function()
			local rows = playWithQuitter(false)
			t.expect(rows[1]).never.toBeNil()
			t.expect(rows[3]).toBeNil()
		end)

		t.it("on: the quitter gets the Left row a leaver gets (team, stats, participation)", function()
			local rows, team = playWithQuitter(true)
			local quitter = rows[3]
			t.expect(quitter).never.toBeNil()
			t.expect(quitter.Left).toBe(true)
			t.expect(quitter.TeamId).toBe(team)
			t.expect(quitter.DisplayName).toBe("Combatant 3")
			t.expect(quitter.Kills).toBe(1)
			t.expect(type(quitter.PlayedSeconds)).toBe("number")
			t.expect(type(quitter.Participation)).toBe("number")
			t.expect(rows[4]).never.toBeNil() -- the bot still in the match keeps its row
		end)
	end)
end
