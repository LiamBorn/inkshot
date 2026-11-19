#!/usr/bin/env python3
"""Draft R6H (round 5, ROUND5.md "audit-server" item 3): server_match #14, a match running when its server closes is
settled (results and rewards) inside BindToClose's shared budget, behind a switch, default OFF (today).

findings/server_match.md #14 (MatchService 230-239; Bootstrap 153): at a server close a running match is dropped with no
results and no MatchEnded ("Every shutdown or update loses that round's rewards for everyone"; "In Stop, build results
once for a live match and fire MatchEnded before DataService flushes").

Why not in MatchService:Stop: Stops run in reverse boot order, so ProgressionService / QuestService (booted after
MatchService) have already stopped when MatchService:Stop runs. Instead ShutdownChain (SaveFloor, R5E) gets a first step,
before any Stop: each unit's optional SettleForShutdown, in reverse boot order, in its own thread, waited for while
Config.SettleBudget (2) s of the shutdown last (that time counts toward BeforeSave, 4 s, so the profile saves still start
in time). "Sequential" (the rollback) runs none. MatchService:SettleForShutdown: with MatchConfig.SettleAtShutdown on and
a match in Playing / FinalPhase, MatchMachine:SettleNow ends it ("Server closing") and steps straight to Results (the end
show is skipped), so MatchEnded fires at once; nothing yields (Signal handlers run in their own threads). A round that
never started (Loading / Intro) is not settled (nothing played; EndMatch there would pay a full share), one already
judged (Results / Resetting) has paid. Off (default) = today: Stop drops it.

What it can't do (why the switch stays off until a live check): ProgressionService pays only players still on the server
(Players), and DataService saves + releases each profile at that player's PlayerRemoving. Whether the engine runs
BindToClose before it removes the players at a shutdown is the engine's order, not ours: players removed first keep
their Left row, which pays nothing, as today. Settling never pays twice and never blocks the saves.

Bases: MatchConfig / MatchMachine = staged_r6d/ (R6D first); MatchService = pull/ (re-check its live checksum in the
window); ShutdownChain = after/ (R5E).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r6h_settle.py
"""

NAME = "R6H"
S = "ServerScriptService.Server.Services."
NOTE = "(audit 2026-11-13, round 5: server_match#14)"
R6D_NOTE = "(audit 2026-11-13, round 5: server_match#34)"

JOBS = [
    ("ReplicatedStorage.Shared.Config.MatchConfig", "staged_r6d", [
        (f"⇥QuitResultsRow: boolean?, -- {R6D_NOTE} a QUIT MATCH quitter's results row (see the value)\n}}\n",
         f"⇥QuitResultsRow: boolean?, -- {R6D_NOTE} a QUIT MATCH quitter's results row (see the value)\n"
         f"⇥SettleAtShutdown: boolean?, -- {NOTE} a live match at a server close (see the value)\n"
         "}\n"),
        ("⇥QuitResultsRow = false,\n}\n",
         "⇥QuitResultsRow = false,\n\n"
         f"⇥-- {NOTE} true: a match still live (Playing / FinalPhase) when its server closes is\n"
         "⇥-- settled first, before any service stops (ShutdownChain -> MatchService:SettleForShutdown): it ends at once and\n"
         "⇥-- goes straight to its results, so MatchEnded pays the players still on the server before their profiles are saved\n"
         "⇥-- (a player the engine already removed keeps a Left row, which pays nothing, as today). false = the match is dropped\n"
         "⇥-- with no results and no rewards (today). Turn on only after a live check (a test server shut down mid-match).\n"
         "⇥SettleAtShutdown = false,\n"
         "}\n"),
    ]),
    (S + "MatchService.MatchMachine", "staged_r6d", [
        ("⇥phase now the way its timer would; SetTimeRemaining(seconds) moves the regulation clock; IsTransitioning().\n",
         "⇥phase now the way its timer would; SetTimeRemaining(seconds) moves the regulation clock; IsTransitioning().\n"
         f"⇥{NOTE} SettleNow(reason): a match in Playing / FinalPhase ends now and goes straight to\n"
         "⇥Results (MatchEnded fires), for MatchService:SettleForShutdown at a server close.\n"),
        ("-- (Chat 31) The lobby map after a match (MatchConfig.Map.UnloadOnReset), unless the policy keeps the map.\n",
         "--[[\n"
         f"⇥{NOTE} A server close (MatchService:SettleForShutdown, MatchConfig.SettleAtShutdown):\n"
         "⇥a match in Playing / FinalPhase ends now with `reason` (EndMatch) and its Ended phase is cut short, so this same call\n"
         "⇥enters Results: the results are built and MatchEnded fires (once, as every match end). A match already Ended goes\n"
         "⇥straight on the same way. Returns \"Settled\" (Results reached), \"NotSettled\", \"Idle\" (no match), \"NotStarted\"\n"
         "⇥(Loading / Intro: nothing was played, so nothing is paid), \"AlreadyJudged\" (Results / Resetting: it has paid) or\n"
         "⇥\"Busy\" (inside a phase transition, or not running). Never raises.\n"
         "]]\n"
         "function MatchMachine.SettleNow(self: MatchMachine, reason: string): string\n"
         "⇥if self._destroyed or not self._booted or self._busy > 0 then\n"
         "⇥⇥return \"Busy\"\n"
         "⇥end\n"
         "⇥local match = self._match\n"
         "⇥if match == nil then\n"
         "⇥⇥return \"Idle\"\n"
         "⇥end\n"
         "⇥local phase = self._phase\n"
         "⇥if MatchPhases.IsLive(phase) then\n"
         "⇥⇥local ok, problem = pcall(self.EndMatch, self, if isNonEmptyString(reason) then reason else \"Server closing\")\n"
         "⇥⇥if not ok then\n"
         "⇥⇥⇥self._log:Error(\"SettleNow: EndMatch failed: %s\", tostring(problem))\n"
         "⇥⇥end\n"
         "⇥elseif phase ~= \"Ended\" then\n"
         "⇥⇥return if phase == \"Results\" or phase == \"Resetting\" then \"AlreadyJudged\" else \"NotStarted\"\n"
         "⇥end\n"
         "⇥if self._phase == \"Ended\" then\n"
         "⇥⇥self._phaseEndsAt = self._env.Now() -- the end show is skipped: Results (and MatchEnded) on this step\n"
         "⇥⇥self:Step(0)\n"
         "⇥end\n"
         "⇥return if self._phase == \"Results\" and match.Results ~= nil then \"Settled\" else \"NotSettled\"\n"
         "end\n"
         "\n"
         "-- (Chat 31) The lobby map after a match (MatchConfig.Map.UnloadOnReset), unless the policy keeps the map.\n"),
    ]),
    (S + "MatchService", "pull", [
        ("⇥  IsClockPaused: the round clock stops and goes on where it was (ReplicatedStorage attribute MatchClockPaused).\n",
         "⇥  IsClockPaused: the round clock stops and goes on where it was (ReplicatedStorage attribute MatchClockPaused).\n"
         f"⇥* {NOTE} SettleForShutdown(): ShutdownChain's first step at a server close; with\n"
         "⇥  MatchConfig.SettleAtShutdown on, a live match is settled (MatchMachine:SettleNow) before any service stops.\n"),
        ("function MatchService:Stop()\n"
         "⇥for _, connection in connections do\n"
         "⇥⇥connection:Disconnect()\n"
         "⇥end\n"
         "⇥table.clear(connections)\n"
         "⇥local active = machine\n"
         "⇥if active ~= nil then\n"
         "⇥⇥active:Destroy()\n"
         "⇥end\n"
         "end\n",
         "function MatchService:Stop()\n"
         "⇥for _, connection in connections do\n"
         "⇥⇥connection:Disconnect()\n"
         "⇥end\n"
         "⇥table.clear(connections)\n"
         "⇥local active = machine\n"
         "⇥if active ~= nil then\n"
         "⇥⇥active:Destroy()\n"
         "⇥end\n"
         "end\n"
         "\n"
         "--[[\n"
         f"⇥{NOTE} ShutdownChain's first step at a server close (Bootstrap's BindToClose), before\n"
         "⇥any service stops (Stops run in reverse boot order: the reward services stop before this one). With\n"
         "⇥MatchConfig.SettleAtShutdown on, a match in Playing / FinalPhase ends at once (\"Server closing\") and goes straight to\n"
         "⇥Results (MatchMachine:SettleNow), so MatchEnded pays the players still on the server before DataService saves their\n"
         "⇥profiles; a player the engine already removed keeps a Left row, which pays nothing, as today. Nothing here yields (the\n"
         "⇥MatchEnded handlers run in their own threads). Off (the default, today): nothing, and Stop drops the match with no\n"
         "⇥results and no MatchEnded. Returns what it did (\"Off\", or MatchMachine:SettleNow's answer).\n"
         "]]\n"
         "function MatchService:SettleForShutdown(): string\n"
         "⇥if MatchConfig.SettleAtShutdown ~= true then\n"
         "⇥⇥return \"Off\"\n"
         "⇥end\n"
         "⇥local active = machine\n"
         "⇥if active == nil then\n"
         "⇥⇥return \"Idle\"\n"
         "⇥end\n"
         "⇥local outcome = active:SettleNow(\"Server closing\")\n"
         "⇥log:Info(\"server closing: the running match is settled first: %s\", outcome)\n"
         "⇥return outcome\n"
         "end\n"),
    ]),
    ("ServerScriptService.Server.ShutdownChain", "after", [
        ("⇥spawn, so with quick Stops nothing changes. \"Sequential\" = Core.Loader.Stop exactly.\n",
         "⇥spawn, so with quick Stops nothing changes. \"Sequential\" = Core.Loader.Stop exactly.\n"
         f"⇥{NOTE} SaveFloor first runs each unit's SettleForShutdown (reverse boot order, its\n"
         "⇥own thread, waited for while Config.SettleBudget s of the shutdown last; that time counts toward BeforeSave), before\n"
         "⇥any Stop: MatchService settles a live match there when MatchConfig.SettleAtShutdown is on. Result.Settled lists\n"
         "⇥\"<unit>: <what it did>\". \"Sequential\" runs none.\n"),
        ("⇥Deadline: number?,\n⇥Poll: number?,\n",
         "⇥Deadline: number?,\n⇥Poll: number?,\n"
         f"⇥SettleBudget: number?, -- {NOTE}\n"),
        ("export type Result = { Order: { string }, Late: { string }, Waited: number }\n",
         f"export type Result = {{ Order: {{ string }}, Late: {{ string }}, Waited: number, Settled: {{ string }} }} -- Settled: {NOTE}\n"),
        ("⇥Poll = 0.05, -- s between checks while waiting\n})\n",
         "⇥Poll = 0.05, -- s between checks while waiting\n"
         f"⇥-- {NOTE} s of the shutdown the SettleForShutdown steps may take before the Stops start anyway\n"
         "⇥SettleBudget = 2,\n"
         "})\n"),
        ("⇥local poll = o.Poll or config.Poll\n",
         "⇥local poll = o.Poll or config.Poll\n"
         f"⇥local settleBudget = o.SettleBudget or config.SettleBudget -- {NOTE}\n"),
        ("⇥local result: Result = { Order = {}, Late = {}, Waited = 0 }\n",
         "⇥local result: Result = { Order = {}, Late = {}, Waited = 0, Settled = {} }\n"),
        ("⇥local running: { [string]: boolean } = {}\n",
         f"⇥-- {NOTE} SaveFloor: every SettleForShutdown first, before any Stop (reverse boot\n"
         "⇥-- order, each in its own thread, waited for while SettleBudget s of the shutdown last; their time counts toward\n"
         "⇥-- BeforeSave). \"Sequential\" runs none (Core.Loader.Stop exactly).\n"
         "⇥if style == \"SaveFloor\" then\n"
         "⇥⇥for index = #units, 1, -1 do\n"
         "⇥⇥⇥local unit = units[index]\n"
         "⇥⇥⇥if type(unit.SettleForShutdown) ~= \"function\" then\n"
         "⇥⇥⇥⇥continue\n"
         "⇥⇥⇥end\n"
         "⇥⇥⇥local name = tostring(unit.Name)\n"
         "⇥⇥⇥local done = false\n"
         "⇥⇥⇥task.spawn(function()\n"
         "⇥⇥⇥⇥local ok, outcome = xpcall(unit.SettleForShutdown, debug.traceback, unit)\n"
         "⇥⇥⇥⇥if ok then\n"
         "⇥⇥⇥⇥⇥table.insert(result.Settled, name .. \": \" .. tostring(outcome))\n"
         "⇥⇥⇥⇥else\n"
         "⇥⇥⇥⇥⇥log(\"Warn\", string.format(\"[Loader:%s] %s:SettleForShutdown() failed: %s\", context, name, tostring(outcome)))\n"
         "⇥⇥⇥⇥end\n"
         "⇥⇥⇥⇥done = true\n"
         "⇥⇥⇥end)\n"
         "⇥⇥⇥while not done and clock() - started < settleBudget do\n"
         "⇥⇥⇥⇥wait(poll)\n"
         "⇥⇥⇥end\n"
         "⇥⇥⇥if not done then\n"
         "⇥⇥⇥⇥local line = \"[Loader:%s] %s:SettleForShutdown() is still running %.1f s into the shutdown: the Stops go on\"\n"
         "⇥⇥⇥⇥log(\"Warn\", string.format(line, context, name, clock() - started))\n"
         "⇥⇥⇥end\n"
         "⇥⇥end\n"
         "⇥end\n"
         "\n"
         "⇥local running: { [string]: boolean } = {}\n"),
    ]),
]

SPEC = '''--!strict
-- Audit/Server (2026-11-13, round 5: server_match#14): a match running when its server closes, a rule option whose default
-- keeps today's behaviour (MatchConfig.SettleAtShutdown = false: MatchService:Stop drops it with no results and no
-- MatchEnded). On: ShutdownChain runs every unit's SettleForShutdown first, before any Stop; MatchService's ends a live
-- match at once and goes straight to Results (MatchMachine:SettleNow), so MatchEnded fires while the players still on the
-- server are loaded. MatchMachine on the Match harness (MatchFakes); ShutdownChain on fake units.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local MatchFakes = require(script.Parent.Parent.Parent.Match.Support.MatchFakes)
local ShutdownChain = require(ServerScriptService.Server.ShutdownChain)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant

local function phaseIs(h: MatchFakes.Harness, phase: string): () -> boolean
⇥return function(): boolean
⇥⇥return h:Phase() == phase
⇥end
end

-- A Dummy match in Playing: 2 splatted 1.
local function liveMatch(): MatchFakes.Harness
⇥local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2), combatant(3), combatant(4, "Bot") } })
⇥h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", ScoreLimit = 10, Duration = 60 })
⇥assert(h:RunUntil(phaseIs(h, "Playing"), 10), "the match did not start")
⇥h.Fake:Eliminate(1, 2) -- (victim, killer): 2 splats 1
⇥return h
end

local function quiet(): (ShutdownChain.Logger, { string })
⇥local lines: { string } = {}
⇥return function(_level: "Info" | "Warn", message: string)
⇥⇥table.insert(lines, message)
⇥end, lines
end

-- A fake unit: its Stop (and SettleForShutdown, when `settle` is given) write to `calls`.
local function unit(calls: { string }, name: string, settle: (() -> string)?): any
⇥local made: any = { Name = name }
⇥made.Stop = function()
⇥⇥table.insert(calls, "Stop " .. name)
⇥end
⇥if settle ~= nil then
⇥⇥made.SettleForShutdown = function(): string
⇥⇥⇥table.insert(calls, "Settle " .. name)
⇥⇥⇥return settle()
⇥⇥end
⇥end
⇥return made
end

return function(t: TestKit.Context)
⇥t.describe("a match at a server close (server_match#14)", function()
⇥⇥t.it("is off today; the settle budget fits inside BeforeSave", function()
⇥⇥⇥t.expect(MatchConfig.SettleAtShutdown).toBe(false)
⇥⇥⇥local config = ShutdownChain.Config :: any
⇥⇥⇥t.expect(config.SettleBudget <= config.BeforeSave).toBe(true)
⇥⇥end)

⇥⇥t.it("SettleNow: a live match ends now and goes straight to Results; MatchEnded fires once, with its rows", function()
⇥⇥⇥local h = liveMatch()
⇥⇥⇥t.expect(#h.Ended).toBe(0)
⇥⇥⇥t.expect(h.Machine:SettleNow("Server closing")).toBe("Settled")
⇥⇥⇥t.expect(h:Phase()).toBe("Results")
⇥⇥⇥t.expect(#h.Ended).toBe(1)
⇥⇥⇥local rows: { [number]: any } = {}
⇥⇥⇥for _, row in h.Ended[1].Combatants do
⇥⇥⇥⇥rows[row.CombatantId] = row
⇥⇥⇥end
⇥⇥⇥t.expect(rows[2].Kills).toBe(1)
⇥⇥⇥t.expect(rows[1]).never.toBeNil()
⇥⇥⇥t.expect(rows[4]).never.toBeNil()
⇥⇥⇥-- once: a second settle finds the match judged
⇥⇥⇥t.expect(h.Machine:SettleNow("Server closing")).toBe("AlreadyJudged")
⇥⇥⇥t.expect(#h.Ended).toBe(1)
⇥⇥end)

⇥⇥t.it("SettleNow: an idle server has nothing to settle; a round that never started is not paid", function()
⇥⇥⇥local idle = MatchFakes.harness({ Combatants = { combatant(1) } })
⇥⇥⇥t.expect(idle.Machine:SettleNow("Server closing")).toBe("Idle")
⇥⇥⇥local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) } })
⇥⇥⇥h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", ScoreLimit = 10, Duration = 60 })
⇥⇥⇥t.expect(h:Phase()).toBe("Loading")
⇥⇥⇥t.expect(h.Machine:SettleNow("Server closing")).toBe("NotStarted")
⇥⇥⇥t.expect(#h.Ended).toBe(0)
⇥⇥end)

⇥⇥t.it("SettleNow: a match already Ended (its end show running) goes straight on to Results", function()
⇥⇥⇥local h = liveMatch()
⇥⇥⇥t.expect(h.Machine:EndMatch("Score")).toBe(true)
⇥⇥⇥t.expect(h:Phase()).toBe("Ended")
⇥⇥⇥t.expect(h.Machine:SettleNow("Server closing")).toBe("Settled")
⇥⇥⇥t.expect(#h.Ended).toBe(1)
⇥⇥end)

⇥⇥t.it("ShutdownChain: every SettleForShutdown first, before any Stop (SaveFloor); Sequential runs none", function()
⇥⇥⇥local calls: { string } = {}
⇥⇥⇥local function settled(): string
⇥⇥⇥⇥return "Settled"
⇥⇥⇥end
⇥⇥⇥local report = {
⇥⇥⇥⇥Context = "Spec",
⇥⇥⇥⇥Units = { unit(calls, "Base"), unit(calls, "DataService"), unit(calls, "Match", settled), unit(calls, "Rewards") },
⇥⇥⇥}
⇥⇥⇥local logger = quiet()
⇥⇥⇥local result = ShutdownChain.run(report, { Logger = logger })
⇥⇥⇥t.expect(calls).toEqual({ "Settle Match", "Stop Rewards", "Stop Match", "Stop DataService", "Stop Base" })
⇥⇥⇥t.expect(result.Settled).toEqual({ "Match: Settled" })
⇥⇥⇥table.clear(calls)
⇥⇥⇥local sequential = ShutdownChain.run(report, { Style = "Sequential", Logger = logger })
⇥⇥⇥t.expect(calls).toEqual({ "Stop Rewards", "Stop Match", "Stop DataService", "Stop Base" })
⇥⇥⇥t.expect(sequential.Settled).toEqual({})
⇥⇥end)

⇥⇥t.it("ShutdownChain: a settle that fails is logged, one that hangs is left after SettleBudget; the Stops run", function()
⇥⇥⇥local calls: { string } = {}
⇥⇥⇥local report = {
⇥⇥⇥⇥Context = "Spec",
⇥⇥⇥⇥Units = {
⇥⇥⇥⇥⇥unit(calls, "DataService"),
⇥⇥⇥⇥⇥unit(calls, "Hangs", function(): string
⇥⇥⇥⇥⇥⇥coroutine.yield() -- never resumed
⇥⇥⇥⇥⇥⇥return "never"
⇥⇥⇥⇥⇥end),
⇥⇥⇥⇥⇥unit(calls, "Fails", function(): string
⇥⇥⇥⇥⇥⇥error("settle failed")
⇥⇥⇥⇥⇥end),
⇥⇥⇥⇥},
⇥⇥⇥}
⇥⇥⇥local logger, lines = quiet()
⇥⇥⇥local result = ShutdownChain.run(report, { Logger = logger, SettleBudget = 0.2, Poll = 0.02 })
⇥⇥⇥t.expect(calls).toEqual({ "Settle Fails", "Settle Hangs", "Stop Fails", "Stop Hangs", "Stop DataService" })
⇥⇥⇥t.expect(result.Settled).toEqual({})
⇥⇥⇥local failed, hung = false, false
⇥⇥⇥for _, line in lines do
⇥⇥⇥⇥failed = failed or string.find(line, "Fails:SettleForShutdown() failed", 1, true) ~= nil
⇥⇥⇥⇥hung = hung or string.find(line, "Hangs:SettleForShutdown() is still running", 1, true) ~= nil
⇥⇥⇥end
⇥⇥⇥t.expect(failed).toBe(true)
⇥⇥⇥t.expect(hung).toBe(true)
⇥⇥⇥t.expect(result.Waited < 1).toBe(true)
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "SettleAtShutdown.spec", SPEC),
]
