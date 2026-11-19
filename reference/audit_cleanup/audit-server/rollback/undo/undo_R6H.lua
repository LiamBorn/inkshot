local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ReplicatedStorage.Shared.Config.MatchConfig", 4154318922, 426803917, {
	{ [==[⇥QuitResultsRow = false,

⇥-- (audit 2026-11-13, round 5: server_match#14) true: a match still live (Playing / FinalPhase) when its server closes is
⇥-- settled first, before any service stops (ShutdownChain -> MatchService:SettleForShutdown): it ends at once and
⇥-- goes straight to its results, so MatchEnded pays the players still on the server before their profiles are saved
⇥-- (a player the engine already removed keeps a Left row, which pays nothing, as today). false = the match is dropped
⇥-- with no results and no rewards (today). Turn on only after a live check (a test server shut down mid-match).
⇥SettleAtShutdown = false,
}
]==], [==[⇥QuitResultsRow = false,
}
]==] },
	{ [==[⇥QuitResultsRow: boolean?, -- (audit 2026-11-13, round 5: server_match#34) a QUIT MATCH quitter's results row (see the value)
⇥SettleAtShutdown: boolean?, -- (audit 2026-11-13, round 5: server_match#14) a live match at a server close (see the value)
}
]==], [==[⇥QuitResultsRow: boolean?, -- (audit 2026-11-13, round 5: server_match#34) a QUIT MATCH quitter's results row (see the value)
}
]==] },
} },
{ "ServerScriptService.Server.Services.MatchService.MatchMachine", 1565827525, 2291508799, {
	{ [==[--[[
⇥(audit 2026-11-13, round 5: server_match#14) A server close (MatchService:SettleForShutdown, MatchConfig.SettleAtShutdown):
⇥a match in Playing / FinalPhase ends now with `reason` (EndMatch) and its Ended phase is cut short, so this same call
⇥enters Results: the results are built and MatchEnded fires (once, as every match end). A match already Ended goes
⇥straight on the same way. Returns "Settled" (Results reached), "NotSettled", "Idle" (no match), "NotStarted"
⇥(Loading / Intro: nothing was played, so nothing is paid), "AlreadyJudged" (Results / Resetting: it has paid) or
⇥"Busy" (inside a phase transition, or not running). Never raises.
]]
function MatchMachine.SettleNow(self: MatchMachine, reason: string): string
⇥if self._destroyed or not self._booted or self._busy > 0 then
⇥⇥return "Busy"
⇥end
⇥local match = self._match
⇥if match == nil then
⇥⇥return "Idle"
⇥end
⇥local phase = self._phase
⇥if MatchPhases.IsLive(phase) then
⇥⇥local ok, problem = pcall(self.EndMatch, self, if isNonEmptyString(reason) then reason else "Server closing")
⇥⇥if not ok then
⇥⇥⇥self._log:Error("SettleNow: EndMatch failed: %s", tostring(problem))
⇥⇥end
⇥elseif phase ~= "Ended" then
⇥⇥return if phase == "Results" or phase == "Resetting" then "AlreadyJudged" else "NotStarted"
⇥end
⇥if self._phase == "Ended" then
⇥⇥self._phaseEndsAt = self._env.Now() -- the end show is skipped: Results (and MatchEnded) on this step
⇥⇥self:Step(0)
⇥end
⇥return if self._phase == "Results" and match.Results ~= nil then "Settled" else "NotSettled"
end

-- (Chat 31) The lobby map after a match (MatchConfig.Map.UnloadOnReset), unless the policy keeps the map.
]==], [==[-- (Chat 31) The lobby map after a match (MatchConfig.Map.UnloadOnReset), unless the policy keeps the map.
]==] },
	{ [==[⇥phase now the way its timer would; SetTimeRemaining(seconds) moves the regulation clock; IsTransitioning().
⇥(audit 2026-11-13, round 5: server_match#14) SettleNow(reason): a match in Playing / FinalPhase ends now and goes straight to
⇥Results (MatchEnded fires), for MatchService:SettleForShutdown at a server close.
]==], [==[⇥phase now the way its timer would; SetTimeRemaining(seconds) moves the regulation clock; IsTransitioning().
]==] },
} },
{ "ServerScriptService.Server.Services.MatchService", 481128614, 1119049915, {
	{ [==[function MatchService:Stop()
⇥for _, connection in connections do
⇥⇥connection:Disconnect()
⇥end
⇥table.clear(connections)
⇥local active = machine
⇥if active ~= nil then
⇥⇥active:Destroy()
⇥end
end

--[[
⇥(audit 2026-11-13, round 5: server_match#14) ShutdownChain's first step at a server close (Bootstrap's BindToClose), before
⇥any service stops (Stops run in reverse boot order: the reward services stop before this one). With
⇥MatchConfig.SettleAtShutdown on, a match in Playing / FinalPhase ends at once ("Server closing") and goes straight to
⇥Results (MatchMachine:SettleNow), so MatchEnded pays the players still on the server before DataService saves their
⇥profiles; a player the engine already removed keeps a Left row, which pays nothing, as today. Nothing here yields (the
⇥MatchEnded handlers run in their own threads). Off (the default, today): nothing, and Stop drops the match with no
⇥results and no MatchEnded. Returns what it did ("Off", or MatchMachine:SettleNow's answer).
]]
function MatchService:SettleForShutdown(): string
⇥if MatchConfig.SettleAtShutdown ~= true then
⇥⇥return "Off"
⇥end
⇥local active = machine
⇥if active == nil then
⇥⇥return "Idle"
⇥end
⇥local outcome = active:SettleNow("Server closing")
⇥log:Info("server closing: the running match is settled first: %s", outcome)
⇥return outcome
end
]==], [==[function MatchService:Stop()
⇥for _, connection in connections do
⇥⇥connection:Disconnect()
⇥end
⇥table.clear(connections)
⇥local active = machine
⇥if active ~= nil then
⇥⇥active:Destroy()
⇥end
end
]==] },
	{ [==[⇥  IsClockPaused: the round clock stops and goes on where it was (ReplicatedStorage attribute MatchClockPaused).
⇥* (audit 2026-11-13, round 5: server_match#14) SettleForShutdown(): ShutdownChain's first step at a server close; with
⇥  MatchConfig.SettleAtShutdown on, a live match is settled (MatchMachine:SettleNow) before any service stops.
]==], [==[⇥  IsClockPaused: the round clock stops and goes on where it was (ReplicatedStorage attribute MatchClockPaused).
]==] },
} },
{ "ServerScriptService.Server.ShutdownChain", 1327057262, 1017060289, {
	{ [==[⇥-- (audit 2026-11-13, round 5: server_match#14) SaveFloor: every SettleForShutdown first, before any Stop (reverse boot
⇥-- order, each in its own thread, waited for while SettleBudget s of the shutdown last; their time counts toward
⇥-- BeforeSave). "Sequential" runs none (Core.Loader.Stop exactly).
⇥if style == "SaveFloor" then
⇥⇥for index = #units, 1, -1 do
⇥⇥⇥local unit = units[index]
⇥⇥⇥if type(unit.SettleForShutdown) ~= "function" then
⇥⇥⇥⇥continue
⇥⇥⇥end
⇥⇥⇥local name = tostring(unit.Name)
⇥⇥⇥local done = false
⇥⇥⇥task.spawn(function()
⇥⇥⇥⇥local ok, outcome = xpcall(unit.SettleForShutdown, debug.traceback, unit)
⇥⇥⇥⇥if ok then
⇥⇥⇥⇥⇥table.insert(result.Settled, name .. ": " .. tostring(outcome))
⇥⇥⇥⇥else
⇥⇥⇥⇥⇥log("Warn", string.format("[Loader:%s] %s:SettleForShutdown() failed: %s", context, name, tostring(outcome)))
⇥⇥⇥⇥end
⇥⇥⇥⇥done = true
⇥⇥⇥end)
⇥⇥⇥while not done and clock() - started < settleBudget do
⇥⇥⇥⇥wait(poll)
⇥⇥⇥end
⇥⇥⇥if not done then
⇥⇥⇥⇥local line = "[Loader:%s] %s:SettleForShutdown() is still running %.1f s into the shutdown: the Stops go on"
⇥⇥⇥⇥log("Warn", string.format(line, context, name, clock() - started))
⇥⇥⇥end
⇥⇥end
⇥end

⇥local running: { [string]: boolean } = {}
]==], [==[⇥local running: { [string]: boolean } = {}
]==] },
	{ [==[⇥local result: Result = { Order = {}, Late = {}, Waited = 0, Settled = {} }
]==], [==[⇥local result: Result = { Order = {}, Late = {}, Waited = 0 }
]==] },
	{ [==[⇥local poll = o.Poll or config.Poll
⇥local settleBudget = o.SettleBudget or config.SettleBudget -- (audit 2026-11-13, round 5: server_match#14)
]==], [==[⇥local poll = o.Poll or config.Poll
]==] },
	{ [==[⇥Poll = 0.05, -- s between checks while waiting
⇥-- (audit 2026-11-13, round 5: server_match#14) s of the shutdown the SettleForShutdown steps may take before the Stops start anyway
⇥SettleBudget = 2,
})
]==], [==[⇥Poll = 0.05, -- s between checks while waiting
})
]==] },
	{ [==[export type Result = { Order: { string }, Late: { string }, Waited: number, Settled: { string } } -- Settled: (audit 2026-11-13, round 5: server_match#14)
]==], [==[export type Result = { Order: { string }, Late: { string }, Waited: number }
]==] },
	{ [==[⇥Deadline: number?,
⇥Poll: number?,
⇥SettleBudget: number?, -- (audit 2026-11-13, round 5: server_match#14)
]==], [==[⇥Deadline: number?,
⇥Poll: number?,
]==] },
	{ [==[⇥spawn, so with quick Stops nothing changes. "Sequential" = Core.Loader.Stop exactly.
⇥(audit 2026-11-13, round 5: server_match#14) SaveFloor first runs each unit's SettleForShutdown (reverse boot order, its
⇥own thread, waited for while Config.SettleBudget s of the shutdown last; that time counts toward BeforeSave), before
⇥any Stop: MatchService settles a live match there when MatchConfig.SettleAtShutdown is on. Result.Settled lists
⇥"<unit>: <what it did>". "Sequential" runs none.
]==], [==[⇥spawn, so with quick Stops nothing changes. "Sequential" = Core.Loader.Stop exactly.
]==] },
} },
}
for _, j in jobs do
	local r = H.splice(j[1], j[2], j[4], false)
	local want = "-> " .. tostring(j[3])
	assert(string.sub(r, -#want) == want, "unexpected: " .. r)
end
for _, j in jobs do
	table.insert(out, H.splice(j[1], j[2], j[4], true))
end
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "SettleAtShutdown.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("SettleAtShutdown.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
