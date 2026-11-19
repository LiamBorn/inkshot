#!/usr/bin/env python3
"""Draft R6D (round 5, ROUND5.md "audit-server" item 3): server_match #34, QUIT MATCH gets the same results row and
participation as a disconnect, behind a switch, default OFF (today).

findings/server_match.md #34: a player who presses QUIT MATCH (the HUD Lobby button) gets no results row and no reward; a
player who disconnects gets one ("decide on purpose, or tell the player"). MatchConfig.QuitResultsRow = false keeps
today's rule (Chat 27B: no row for quitters). true: _finishRows gives a benched quitter (Departed + Benched, still on the
server, a player) the same Left = true row a leaver gets (team, stats, score, played seconds, participation, headshots,
dominations, weapon kills), its info built like a leaver's (MatchMachine's own leaver record). What that row pays is
ProgressionService's existing rule for a Left row, unchanged. Spec Audit/Server/QuitResults on the Match harness (the
Match/RotationSupport pattern), both switch positions.

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r6d_quitrow.py
"""

NAME = "R6D"
S = "ServerScriptService.Server.Services."
NOTE = "(audit 2026-11-13, round 5: server_match#34)"

JOBS = [
    ("ReplicatedStorage.Shared.Config.MatchConfig", "after", [
        ("⇥MaxReasonLength: number,\n}\n",
         "⇥MaxReasonLength: number,\n"
         f"⇥QuitResultsRow: boolean?, -- {NOTE} a QUIT MATCH quitter's results row (see the value)\n"
         "}\n"),
        ("⇥MaxReasonLength = 64,\n}\n",
         "⇥MaxReasonLength = 64,\n\n"
         f"⇥-- {NOTE} true: a player who presses QUIT MATCH gets the same results row as one who\n"
         "⇥-- disconnects (Left = true: team, stats, score, played seconds, participation); what that row pays is\n"
         "⇥-- ProgressionService's rule for a Left row. false = no row for quitters (today; Chat 27B)\n"
         "⇥QuitResultsRow = false,\n"
         "}\n"),
    ]),
    (S + "MatchService.MatchMachine", "after", [
        ("⇥none (Chat 27B: no rewards for them) and neither do bots that were taken out (the rotation swaps bots\n",
         "⇥none (Chat 27B: no rewards for them; " + NOTE[1:-1] + ": with MatchConfig.QuitResultsRow they get the Left row a\n"
         "⇥leaver gets) and neither do bots that were taken out (the rotation swaps bots\n"),
        ("⇥⇥if not present[id] and not match.Benched[id] and combatant ~= nil and combatant.Kind == \"Player\" then\n"
         "⇥⇥⇥table.insert(leavers, id)\n"
         "⇥⇥end\n"
         "⇥end\n"
         "⇥table.sort(leavers)\n"
         "⇥for _, id in leavers do\n"
         "⇥⇥local info = match.Leavers[id]\n",
         "⇥⇥if not present[id] and not match.Benched[id] and combatant ~= nil and combatant.Kind == \"Player\" then\n"
         "⇥⇥⇥table.insert(leavers, id)\n"
         "⇥⇥end\n"
         "⇥end\n"
         f"⇥-- {NOTE} MatchConfig.QuitResultsRow: a QUIT MATCH quitter (benched, still on the server) gets\n"
         "⇥-- the same Left row as a player who disconnected; off (today) = no row (Chat 27B)\n"
         "⇥if self._config.QuitResultsRow == true then\n"
         "⇥⇥for id in match.Benched do\n"
         "⇥⇥⇥local combatant = match.Departed[id]\n"
         "⇥⇥⇥if not present[id] and match.Leavers[id] == nil and combatant ~= nil and combatant.Kind == \"Player\" then\n"
         "⇥⇥⇥⇥table.insert(leavers, id)\n"
         "⇥⇥⇥end\n"
         "⇥⇥end\n"
         "⇥end\n"
         "⇥table.sort(leavers)\n"
         "⇥for _, id in leavers do\n"
         "⇥⇥local quitter = match.Departed[id] :: Combatant -- every id here has one (the filters above)\n"
         "⇥⇥local info: LeaverInfo = match.Leavers[id]\n"
         "⇥⇥⇥or { TeamId = quitter.TeamId, Name = displayNameOf(quitter), AvatarUserId = avatarOf(quitter) } -- (#34) as a leaver's\n"),
    ]),
]

SPEC = '''--!strict
-- Audit/Server (2026-11-13, round 5: server_match#34): QUIT MATCH and the results rows, a rule option whose default keeps
-- today's behaviour. MatchConfig.QuitResultsRow = false (today): a quitter gets no row (Chat 27B). true: the quitter gets the
-- same Left row a player who disconnected gets (team, stats, score, participation). On the Match harness (MatchFakes).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local MatchFakes = require(script.Parent.Parent.Parent.Match.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant

local function phaseIs(h: MatchFakes.Harness, phase: string): () -> boolean
⇥return function(): boolean
⇥⇥return h:Phase() == phase
⇥end
end

-- A short Dummy match: 2 splats 1, 3 presses QUIT MATCH; returns the results rows by combatant id.
local function playWithQuitter(on: boolean): ({ [number]: any }, number)
⇥local players = { combatant(1), combatant(2), combatant(3), combatant(4, "Bot") }
⇥local h = MatchFakes.harness({
⇥⇥Combatants = players,
⇥⇥Configure = function(config: any)
⇥⇥⇥config.QuitResultsRow = on
⇥⇥end,
⇥})
⇥h.Machine:SetPhaseDurations({ Ended = 0.2 })
⇥h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", ScoreLimit = 10, Duration = 3 })
⇥assert(h:RunUntil(phaseIs(h, "Playing"), 10), "the match did not start")
⇥h.Fake:Eliminate(1, 3) -- the quitter-to-be splats 1
⇥local matchId = h.Machine:GetMatchId() :: string
⇥assert((h.Machine:LeaveMatch(3, matchId)), "QUIT MATCH was refused")
⇥assert(h:RunUntil(phaseIs(h, "Results"), 20), "the match did not end")
⇥local rows: { [number]: any } = {}
⇥for _, row in h.Ended[1].Combatants do
⇥⇥rows[row.CombatantId] = row
⇥end
⇥return rows, players[3].TeamId
end

return function(t: TestKit.Context)
⇥t.describe("QUIT MATCH results row (server_match#34)", function()
⇥⇥t.it("is off today", function()
⇥⇥⇥t.expect(MatchConfig.QuitResultsRow).toBe(false)
⇥⇥end)

⇥⇥t.it("off: the quitter gets no row (Chat 27B)", function()
⇥⇥⇥local rows = playWithQuitter(false)
⇥⇥⇥t.expect(rows[1]).never.toBeNil()
⇥⇥⇥t.expect(rows[3]).toBeNil()
⇥⇥end)

⇥⇥t.it("on: the quitter gets the Left row a leaver gets (team, stats, participation)", function()
⇥⇥⇥local rows, team = playWithQuitter(true)
⇥⇥⇥local quitter = rows[3]
⇥⇥⇥t.expect(quitter).never.toBeNil()
⇥⇥⇥t.expect(quitter.Left).toBe(true)
⇥⇥⇥t.expect(quitter.TeamId).toBe(team)
⇥⇥⇥t.expect(quitter.DisplayName).toBe("Combatant 3")
⇥⇥⇥t.expect(quitter.Kills).toBe(1)
⇥⇥⇥t.expect(type(quitter.PlayedSeconds)).toBe("number")
⇥⇥⇥t.expect(type(quitter.Participation)).toBe("number")
⇥⇥⇥t.expect(rows[4]).never.toBeNil() -- the bot still in the match keeps its row
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "QuitResults.spec", SPEC),
]
