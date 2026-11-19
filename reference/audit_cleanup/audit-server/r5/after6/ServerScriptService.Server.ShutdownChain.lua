--!strict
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
	(audit 2026-11-13, round 5: server_match#14) SaveFloor first runs each unit's SettleForShutdown (reverse boot order, its
	own thread, waited for while Config.SettleBudget s of the shutdown last; that time counts toward BeforeSave), before
	any Stop: MatchService settles a live match there when MatchConfig.SettleAtShutdown is on. Result.Settled lists
	"<unit>: <what it did>". "Sequential" runs none.

		ShutdownChain.run(report, options?) -> { Order: { string }, Late: { string }, Waited: number }
		ShutdownChain.Config  Style, SaveUnit, BeforeSave, Deadline, Poll
	report: the Loader's LoadReport (Context, Units in boot order). options (specs): Style, SaveUnit, BeforeSave, Deadline,
	Poll, Clock, Wait, Logger (Loader's logger shape; messages start "[Loader:<Context>] " like Loader.Stop's).
	Owner: audit-server.
]]

export type Logger = (level: "Info" | "Warn", message: string) -> ()
export type Options = {
	Style: ("SaveFloor" | "Sequential")?,
	SaveUnit: string?,
	BeforeSave: number?,
	Deadline: number?,
	Poll: number?,
	SettleBudget: number?, -- (audit 2026-11-13, round 5: server_match#14)
	Clock: (() -> number)?,
	Wait: ((seconds: number) -> ())?,
	Logger: Logger?,
}
export type Result = { Order: { string }, Late: { string }, Waited: number, Settled: { string } } -- Settled: (audit 2026-11-13, round 5: server_match#14)

local ShutdownChain = {}

ShutdownChain.Config = table.freeze({
	Style = "SaveFloor" :: "SaveFloor" | "Sequential", -- "Sequential" = Core.Loader.Stop (the old chain, the rollback)
	SaveUnit = "DataService", -- the unit whose Stop saves and releases the profiles
	BeforeSave = 4, -- s of the shutdown the Stops before the save unit may take, all together, before it starts anyway
	Deadline = 29, -- s: the Stops still running are waited for until then (BindToClose ends at 30)
	Poll = 0.05, -- s between checks while waiting
	-- (audit 2026-11-13, round 5: server_match#14) s of the shutdown the SettleForShutdown steps may take before the Stops start anyway
	SettleBudget = 2,
})

local function defaultLogger(level: "Info" | "Warn", message: string)
	if level == "Warn" then
		warn(message)
	else
		print(message)
	end
end

function ShutdownChain.run(report: any, options: Options?): Result
	local config = ShutdownChain.Config
	local o: Options = options or {}
	local style = o.Style or config.Style
	local saveUnit = o.SaveUnit or config.SaveUnit
	local beforeSave = o.BeforeSave or config.BeforeSave
	local deadline = o.Deadline or config.Deadline
	local poll = o.Poll or config.Poll
	local settleBudget = o.SettleBudget or config.SettleBudget -- (audit 2026-11-13, round 5: server_match#14)
	local clock: () -> number = o.Clock or os.clock
	local wait: (seconds: number) -> () = o.Wait or function(seconds: number)
		task.wait(seconds)
	end
	local log: Logger = o.Logger or defaultLogger
	local context = tostring(report.Context)
	local units: { any } = report.Units
	local started = clock()
	local result: Result = { Order = {}, Late = {}, Waited = 0, Settled = {} }

	local saveIndex: number? = nil
	for index, unit in units do
		if unit.Name == saveUnit then
			saveIndex = index
			break
		end
	end

	local function stopOne(unit: any)
		table.insert(result.Order, tostring(unit.Name))
		local ok, err = xpcall(unit.Stop, debug.traceback, unit)
		if not ok then
			log("Warn", string.format("[Loader:%s] %s:Stop() failed: %s", context, tostring(unit.Name), tostring(err)))
		end
	end

	-- (audit 2026-11-13, round 5: server_match#14) SaveFloor: every SettleForShutdown first, before any Stop (reverse boot
	-- order, each in its own thread, waited for while SettleBudget s of the shutdown last; their time counts toward
	-- BeforeSave). "Sequential" runs none (Core.Loader.Stop exactly).
	if style == "SaveFloor" then
		for index = #units, 1, -1 do
			local unit = units[index]
			if type(unit.SettleForShutdown) ~= "function" then
				continue
			end
			local name = tostring(unit.Name)
			local done = false
			task.spawn(function()
				local ok, outcome = xpcall(unit.SettleForShutdown, debug.traceback, unit)
				if ok then
					table.insert(result.Settled, name .. ": " .. tostring(outcome))
				else
					log("Warn", string.format("[Loader:%s] %s:SettleForShutdown() failed: %s", context, name, tostring(outcome)))
				end
				done = true
			end)
			while not done and clock() - started < settleBudget do
				wait(poll)
			end
			if not done then
				local line = "[Loader:%s] %s:SettleForShutdown() is still running %.1f s into the shutdown: the Stops go on"
				log("Warn", string.format(line, context, name, clock() - started))
			end
		end
	end

	local running: { [string]: boolean } = {}
	for index = #units, 1, -1 do
		local unit = units[index]
		if unit.Stop == nil then
			continue
		end
		if style ~= "SaveFloor" or saveIndex == nil or index <= (saveIndex :: number) then
			stopOne(unit) -- the save unit and every unit booted before it: inline, as Loader.Stop
			continue
		end
		local name = tostring(unit.Name)
		running[name] = true
		task.spawn(function()
			stopOne(unit)
			running[name] = nil
		end)
		while running[name] and clock() - started < beforeSave do
			wait(poll)
		end
		if running[name] then
			table.insert(result.Late, name)
			log(
				"Warn",
				string.format(
					"[Loader:%s] %s:Stop() is still running %.1f s into the shutdown: the next Stops and the profile saves go on beside it",
					context,
					name,
					clock() - started
				)
			)
		end
	end
	while next(running) ~= nil and clock() - started < deadline do
		wait(poll)
	end
	for name in running do
		log("Warn", string.format("[Loader:%s] %s:Stop() did not finish within %s s of the shutdown", context, name, tostring(deadline)))
	end
	result.Waited = clock() - started
	return result
end

return table.freeze(ShutdownChain)
