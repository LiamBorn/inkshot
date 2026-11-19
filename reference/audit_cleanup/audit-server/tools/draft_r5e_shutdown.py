#!/usr/bin/env python3
"""Draft R5E (round 4, handed over: shared#32): on shutdown every service Stop runs one after another in one BindToClose.

findings/shared.md #32 (Core.Loader 306-318 with Server.Bootstrap 153-155): a slow early Stop leaves less of the 30 s for
later ones; whether saves are at risk depends on DataService having its own BindToClose. Confirmed: it has NOT (its Stop,
called by Loader.Stop from Bootstrap's BindToClose, saves and releases every profile, waiting up to DataConfig.ShutdownTimeout
25 s), and since round 4 RankedService's Stop may wait up to RankedStop.WriteDeadline 6 s before it; AdminService's Stop
flushes its audit log to a DataStore. The audit's fix ("run the stops in parallel") would break the ORDER the units rely on
(QuestService writes the pending damage and the leaver counts into the profiles in its Stop, before DataService saves), so:
  * new ServerScriptService.Server.ShutdownChain: the same Stops in the same reverse boot order; each Stop before the save unit
    (DataService) runs in its own thread and the chain waits for it only while Config.BeforeSave (4 s, counted from the start
    of the shutdown) lasts, then goes on without waiting (logged); DataService therefore starts its saves at the latest 4 s in
    (+ 25 s = 29 s < 30). From DataService on, inline as before. At the end the Stops still running are waited for until
    Config.Deadline 29 s. A Stop that does not yield finishes inside its spawn: with today's Stops nothing changes.
    Config.Style "Sequential" = Core.Loader.Stop exactly (the rollback switch).
  * Bootstrap's BindToClose calls it (pcall: a chain that fails to load or run falls back to Loader.Stop).
  * new spec Audit/Server/ShutdownChain (fake units, real threads, small budgets).
Core.Loader (audit-gameplay's) is not touched.

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r5e_shutdown.py
"""

NAME = "R5E"
NOTE = "(audit 2026-11-13, round 4: shared#32)"

JOBS = [
    ("ServerScriptService.Server.Bootstrap", "after", [
        ("⇥Loader.Stop(report, loaderLogger)\nend)\n",
         f"⇥-- {NOTE} the same Stops in the same order, with a floor for DataService's profile saves: a slow\n"
         "⇥-- Stop before them is no longer waited for once ShutdownChain.Config.BeforeSave s of the shutdown have passed.\n"
         "⇥-- Style \"Sequential\", or a chain that fails to load or run, = Loader.Stop (the old chain)\n"
         "⇥local chained, chain = pcall(require, serverRoot:FindFirstChild(\"ShutdownChain\") :: any)\n"
         "⇥if chained and type(chain) == \"table\" and chain.Config.Style == \"SaveFloor\" then\n"
         "⇥⇥local ran, problem = pcall(chain.run, report, { Logger = loaderLogger })\n"
         "⇥⇥if not ran then\n"
         "⇥⇥⇥loaderLog:Warn(\"ShutdownChain failed (%s): the old chain stops the rest\", tostring(problem))\n"
         "⇥⇥⇥Loader.Stop(report, loaderLogger)\n"
         "⇥⇥end\n"
         "⇥else\n"
         "⇥⇥Loader.Stop(report, loaderLogger)\n"
         "⇥end\n"
         "end)\n"),
    ]),
]

MODULE = '''--!strict
--[[
	ShutdownChain — (audit 2026-11-13, round 4: shared#32; reference/audit_cleanup/audit-server/CHANGES.md) the server's
	shutdown: every service's Stop in reverse boot order, as Core.Loader.Stop, with a floor for the profile saves.

	Bootstrap's one BindToClose has 30 s in all. DataService saves and releases every profile in its own Stop (it has no
	BindToClose of its own), after every unit that depends on it: the units that write their last data into the profiles
	(QuestService's pending damage and leaver counts, ...) stop first, on purpose. But a slow Stop before it (RankedService
	waits up to RankedStop.WriteDeadline s for ranked result writes; AdminService flushes its audit log to a DataStore) used
	to eat the time the saves need.

	Style "SaveFloor" (Config.Style): the same Stops in the same order. Each Stop that comes before the save unit runs in its
	own thread and the chain waits for it only while Config.BeforeSave s (counted from the start of the shutdown) last; then
	it goes on without waiting (logged; the slow Stop keeps running beside the saves), so DataService starts at the latest
	BeforeSave s in (+ its ShutdownTimeout 25 s = 29 s). Every Stop from the save unit on runs inline, as before. At the end
	the chain waits for the Stops still running until Config.Deadline s. A Stop that does not yield finishes inside its
	spawn, so with quick Stops nothing changes. "Sequential" = Core.Loader.Stop exactly.

		ShutdownChain.run(report, options?) -> { Order: { string }, Late: { string }, Waited: number }
		ShutdownChain.Config  Style, SaveUnit, BeforeSave, Deadline, Poll
	report: the Loader's LoadReport (Context, Units in boot order). options (specs): Style, SaveUnit, BeforeSave, Deadline,
	Poll, Clock, Wait, Logger (Loader's logger shape; messages start "[Loader:<Context>] " like Loader.Stop's).
	Owner: audit-server.
]]

export type Logger = (level: "Info" | "Warn", message: string) -> ()
export type Options = {
⇥Style: ("SaveFloor" | "Sequential")?,
⇥SaveUnit: string?,
⇥BeforeSave: number?,
⇥Deadline: number?,
⇥Poll: number?,
⇥Clock: (() -> number)?,
⇥Wait: ((seconds: number) -> ())?,
⇥Logger: Logger?,
}
export type Result = { Order: { string }, Late: { string }, Waited: number }

local ShutdownChain = {}

ShutdownChain.Config = table.freeze({
⇥Style = "SaveFloor" :: "SaveFloor" | "Sequential", -- "Sequential" = Core.Loader.Stop (the old chain, the rollback)
⇥SaveUnit = "DataService", -- the unit whose Stop saves and releases the profiles
⇥BeforeSave = 4, -- s of the shutdown the Stops before the save unit may take, all together, before it starts anyway
⇥Deadline = 29, -- s: the Stops still running are waited for until then (BindToClose ends at 30)
⇥Poll = 0.05, -- s between checks while waiting
})

local function defaultLogger(level: "Info" | "Warn", message: string)
⇥if level == "Warn" then
⇥⇥warn(message)
⇥else
⇥⇥print(message)
⇥end
end

function ShutdownChain.run(report: any, options: Options?): Result
⇥local config = ShutdownChain.Config
⇥local o: Options = options or {}
⇥local style = o.Style or config.Style
⇥local saveUnit = o.SaveUnit or config.SaveUnit
⇥local beforeSave = o.BeforeSave or config.BeforeSave
⇥local deadline = o.Deadline or config.Deadline
⇥local poll = o.Poll or config.Poll
⇥local clock: () -> number = o.Clock or os.clock
⇥local wait: (seconds: number) -> () = o.Wait or function(seconds: number)
⇥⇥task.wait(seconds)
⇥end
⇥local log: Logger = o.Logger or defaultLogger
⇥local context = tostring(report.Context)
⇥local units: { any } = report.Units
⇥local started = clock()
⇥local result: Result = { Order = {}, Late = {}, Waited = 0 }

⇥local saveIndex: number? = nil
⇥for index, unit in units do
⇥⇥if unit.Name == saveUnit then
⇥⇥⇥saveIndex = index
⇥⇥⇥break
⇥⇥end
⇥end

⇥local function stopOne(unit: any)
⇥⇥table.insert(result.Order, tostring(unit.Name))
⇥⇥local ok, err = xpcall(unit.Stop, debug.traceback, unit)
⇥⇥if not ok then
⇥⇥⇥log("Warn", string.format("[Loader:%s] %s:Stop() failed: %s", context, tostring(unit.Name), tostring(err)))
⇥⇥end
⇥end

⇥local running: { [string]: boolean } = {}
⇥for index = #units, 1, -1 do
⇥⇥local unit = units[index]
⇥⇥if unit.Stop == nil then
⇥⇥⇥continue
⇥⇥end
⇥⇥if style ~= "SaveFloor" or saveIndex == nil or index <= (saveIndex :: number) then
⇥⇥⇥stopOne(unit) -- the save unit and every unit booted before it: inline, as Loader.Stop
⇥⇥⇥continue
⇥⇥end
⇥⇥local name = tostring(unit.Name)
⇥⇥running[name] = true
⇥⇥task.spawn(function()
⇥⇥⇥stopOne(unit)
⇥⇥⇥running[name] = nil
⇥⇥end)
⇥⇥while running[name] and clock() - started < beforeSave do
⇥⇥⇥wait(poll)
⇥⇥end
⇥⇥if running[name] then
⇥⇥⇥table.insert(result.Late, name)
⇥⇥⇥log(
⇥⇥⇥⇥"Warn",
⇥⇥⇥⇥string.format(
⇥⇥⇥⇥⇥"[Loader:%s] %s:Stop() is still running %.1f s into the shutdown: the next Stops and the profile saves go on beside it",
⇥⇥⇥⇥⇥context,
⇥⇥⇥⇥⇥name,
⇥⇥⇥⇥⇥clock() - started
⇥⇥⇥⇥)
⇥⇥⇥)
⇥⇥end
⇥end
⇥while next(running) ~= nil and clock() - started < deadline do
⇥⇥wait(poll)
⇥end
⇥for name in running do
⇥⇥log("Warn", string.format("[Loader:%s] %s:Stop() did not finish within %s s of the shutdown", context, name, tostring(deadline)))
⇥end
⇥result.Waited = clock() - started
⇥return result
end

return table.freeze(ShutdownChain)
'''

SPEC = '''--!strict
-- Audit/Server (2026-11-13, round 4: shared#32): the server's shutdown chain (ServerScriptService.Server.ShutdownChain).
-- The same Stops in the same reverse boot order as Core.Loader.Stop; a slow Stop before DataService (the save unit) is no
-- longer waited for once BeforeSave s of the shutdown have passed, so the profile saves always start in time; the Stops
-- still running are waited for at the end until Deadline. Fake units, real threads, small budgets.

local ServerScriptService = game:GetService("ServerScriptService")

local DataConfig = require(ServerScriptService.Server.Services.DataService.DataConfig)
local ShutdownChain = require(ServerScriptService.Server.ShutdownChain)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

type Log = { started: number, events: { { Name: string, At: number } } }

local function newLog(): Log
⇥return { started = os.clock(), events = {} }
end

local function mark(log: Log, name: string)
⇥table.insert(log.events, { Name = name, At = os.clock() - log.started })
end

local function at(log: Log, name: string): number?
⇥for _, event in log.events do
⇥⇥if event.Name == name then
⇥⇥⇥return event.At
⇥⇥end
⇥end
⇥return nil
end

-- A unit whose Stop marks "<name>" when it starts and "<name>.done" when it ends, yielding `yield` s between.
local function unit(log: Log, name: string, yield: number?): any
⇥return {
⇥⇥Name = name,
⇥⇥Stop = function()
⇥⇥⇥mark(log, name)
⇥⇥⇥if yield ~= nil then
⇥⇥⇥⇥task.wait(yield)
⇥⇥⇥end
⇥⇥⇥mark(log, name .. ".done")
⇥⇥end,
⇥}
end

local function quiet(): (ShutdownChain.Logger, { string })
⇥local lines: { string } = {}
⇥return function(_level: "Info" | "Warn", message: string)
⇥⇥table.insert(lines, message)
⇥end, lines
end

return function(t: TestKit.Context)
⇥t.describe("ShutdownChain (shared#32)", function()
⇥⇥t.it("the live settings: SaveFloor before DataService; its own 25 s wait still fits in BindToClose's 30 s", function()
⇥⇥⇥local config = ShutdownChain.Config
⇥⇥⇥t.expect(config.Style).toBe("SaveFloor")
⇥⇥⇥t.expect(config.SaveUnit).toBe("DataService")
⇥⇥⇥t.expect(config.BeforeSave + DataConfig.ShutdownTimeout <= config.Deadline).toBe(true)
⇥⇥⇥t.expect(config.Deadline < 30).toBe(true)
⇥⇥⇥-- the BindToClose uses it (a script's Source is readable from Edit-mode runs only)
⇥⇥⇥local readable, source = pcall(function(): string
⇥⇥⇥⇥return (ServerScriptService.Server :: any).Bootstrap.Source
⇥⇥⇥end)
⇥⇥⇥if readable then
⇥⇥⇥⇥t.expect(string.find(source, "chain.run, report", 1, true) ~= nil).toBe(true)
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("quick Stops: the same order and calls as Loader.Stop (reverse boot order, units without Stop skipped)", function()
⇥⇥⇥local log = newLog()
⇥⇥⇥local logger = quiet()
⇥⇥⇥local units = { unit(log, "Base"), unit(log, "DataService"), unit(log, "Quest"), { Name = "NoStop" }, unit(log, "Ranked") }
⇥⇥⇥local result = ShutdownChain.run({ Context = "Spec", Units = units }, { Logger = logger })
⇥⇥⇥t.expect(result.Order).toEqual({ "Ranked", "Quest", "DataService", "Base" })
⇥⇥⇥t.expect(result.Late).toEqual({})
⇥⇥⇥t.expect(result.Waited < 0.1).toBe(true)
⇥⇥end)

⇥⇥t.it("a slow Stop before the saves is left running after BeforeSave; the saves start; it is waited for at the end", function()
⇥⇥⇥local log = newLog()
⇥⇥⇥local logger, lines = quiet()
⇥⇥⇥local units = { unit(log, "Base"), unit(log, "DataService"), unit(log, "Slow", 0.5), unit(log, "Quick") }
⇥⇥⇥local result = ShutdownChain.run({ Context = "Spec", Units = units }, { Logger = logger, BeforeSave = 0.15, Deadline = 2, Poll = 0.02 })
⇥⇥⇥t.expect(result.Order).toEqual({ "Quick", "Slow", "DataService", "Base" })
⇥⇥⇥t.expect(result.Late).toEqual({ "Slow" })
⇥⇥⇥t.expect((at(log, "DataService") :: number) < 0.35).toBe(true) -- not after Slow's 0.5 s
⇥⇥⇥t.expect(at(log, "Slow.done")).never.toBeNil() -- finished before the chain returned
⇥⇥⇥t.expect((at(log, "Slow.done") :: number) > (at(log, "DataService") :: number)).toBe(true)
⇥⇥⇥t.expect(#lines).toBe(1)
⇥⇥⇥t.expect(string.find(lines[1], "[Loader:Spec] Slow:Stop() is still running", 1, true) ~= nil).toBe(true)
⇥⇥end)

⇥⇥t.it("the Stops still running are not waited for past Deadline", function()
⇥⇥⇥local log = newLog()
⇥⇥⇥local logger, lines = quiet()
⇥⇥⇥local units = { unit(log, "DataService"), unit(log, "Stuck", 1.2) }
⇥⇥⇥local result = ShutdownChain.run({ Context = "Spec", Units = units }, { Logger = logger, BeforeSave = 0.05, Deadline = 0.3, Poll = 0.02 })
⇥⇥⇥t.expect(result.Waited < 0.6).toBe(true)
⇥⇥⇥t.expect(at(log, "Stuck.done")).toBeNil()
⇥⇥⇥t.expect(#lines).toBe(2) -- still running at BeforeSave, then not finished by Deadline
⇥⇥⇥task.wait(1.1) -- let the stuck Stop end before the next spec
⇥⇥end)

⇥⇥t.it("\\"Sequential\\" is the old chain: every Stop waited for in turn", function()
⇥⇥⇥local log = newLog()
⇥⇥⇥local logger = quiet()
⇥⇥⇥local units = { unit(log, "DataService"), unit(log, "Slow", 0.25) }
⇥⇥⇥local result = ShutdownChain.run({ Context = "Spec", Units = units }, { Logger = logger, Style = "Sequential", BeforeSave = 0.05 })
⇥⇥⇥t.expect(result.Late).toEqual({})
⇥⇥⇥t.expect((at(log, "DataService") :: number) >= (at(log, "Slow.done") :: number)).toBe(true)
⇥⇥end)

⇥⇥t.it("a Stop that throws is logged and the others still stop", function()
⇥⇥⇥local log = newLog()
⇥⇥⇥local logger, lines = quiet()
⇥⇥⇥local bad = { Name = "Bad", Stop = function()
⇥⇥⇥⇥error("boom")
⇥⇥⇥end }
⇥⇥⇥local units = { unit(log, "Base"), unit(log, "DataService"), bad, unit(log, "After") }
⇥⇥⇥local result = ShutdownChain.run({ Context = "Spec", Units = units }, { Logger = logger })
⇥⇥⇥t.expect(result.Order).toEqual({ "After", "Bad", "DataService", "Base" })
⇥⇥⇥t.expect(#lines).toBe(1)
⇥⇥⇥t.expect(string.find(lines[1], "[Loader:Spec] Bad:Stop() failed", 1, true) ~= nil).toBe(true)
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerScriptService.Server", "ShutdownChain", MODULE),
    ("ServerStorage.Tests.Audit.Server", "ShutdownChain.spec", SPEC),
]
