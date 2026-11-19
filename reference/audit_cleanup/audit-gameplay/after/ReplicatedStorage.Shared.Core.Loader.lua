--!strict
--[[
	Loader — boots Services (server) and Controllers (client) with one strict, deterministic lifecycle.
	Owner: Chat 00 (Core). Contract: Documentation/ARCHITECTURE.md §4, Types/Core.LifecycleUnit.

	Boot sequence (fail fast: any problem aborts the whole boot with a descriptive error):
	  1. require every ModuleScript that is a DIRECT child of the given folders. Sub-folders are
	     private helpers of their unit and are never loaded here. Requiring must not yield.
	  2. validate every unit (Name equals the module name, Dependencies name known units, no cycles)
	  3. sort topologically by Dependencies; ties are broken alphabetically, so the order is stable
	  4. call Init() on every unit in that order. Init must not yield.
	  5. call Start() on every unit in that order. Start must not yield (spawn threads for loops).
	Loader.Stop calls Stop() in reverse order (server shutdown). Stop may yield briefly.
	(audit 2026-11-12, client_gameplay#11) options.ContinueOnStartError (the client's Bootstrap): a Start that throws or
	yields is logged (Warn) and listed in report.StartErrors, and the later units still start. require and Init stay
	fail fast; the server's boot is unchanged.
]]

local Types = require(script.Parent.Parent.Types.Core)

type LifecycleUnit = Types.LifecycleUnit

export type LogLevel = "Info" | "Warn"
export type Logger = (level: LogLevel, message: string) -> ()

export type LoadOptions = {
	Context: string, -- "Server", "Client" or a test label; used in every message
	Folders: { Instance }?, -- direct ModuleScript children become units
	Units: { any }?, -- explicit unit tables (tests)
	Logger: Logger?,
	Quiet: boolean?, -- suppress the success summary line
	ContinueOnStartError: boolean?, -- (audit 2026-11-12) a failing Start is logged and the boot goes on
}

export type LoadReport = {
	Context: string,
	Order: { string },
	Units: { LifecycleUnit },
	InitMs: { [string]: number },
	StartMs: { [string]: number },
	TotalMs: number,
	StartErrors: { string }, -- (audit 2026-11-12) units whose Start failed (ContinueOnStartError only)
}

local Loader = {}

local PHASES = { "Init", "Start" }
local HOOKS = { "Init", "Start", "Stop" }

local function defaultLogger(level: LogLevel, message: string)
	if level == "Warn" then
		warn(message)
	else
		print(message)
	end
end

type Packed = { n: number, [number]: any }

--[[
	Calls fn(...) and returns its results. Raises if fn errors (with the thread's traceback) or if
	fn yields — the yielded thread is cancelled so it cannot resume later behind our back.
]]
local function callNoYield(label: string, fn: (...any) -> ...any, ...: any): ...any
	local args = table.pack(...)
	local results: Packed? = nil
	local thread = coroutine.create(function()
		local packed = table.pack(xpcall(fn, debug.traceback, table.unpack(args, 1, args.n)))
		if not packed[1] then
			error(packed[2], 0)
		end
		results = table.pack(table.unpack(packed, 2, packed.n))
	end)
	local ok, err = coroutine.resume(thread)
	if not ok then
		error(string.format("%s failed:\n%s", label, tostring(err)), 0)
	end
	if coroutine.status(thread) ~= "dead" then
		pcall(task.cancel, thread)
		error(
			string.format(
				"%s yielded. require/Init/Start must not yield; spawn a thread (task.spawn/task.defer) for asynchronous work.",
				label
			),
			0
		)
	end
	local packed = results :: Packed
	return table.unpack(packed, 1, packed.n)
end

local function validateUnit(unit: any, source: string): LifecycleUnit
	if type(unit) ~= "table" then
		error(string.format("%s must return a table (got %s)", source, typeof(unit)), 0)
	end
	if type(unit.Name) ~= "string" or unit.Name == "" then
		error(string.format("%s: Name must be a non-empty string", source), 0)
	end
	local dependencies = unit.Dependencies
	if dependencies ~= nil then
		if type(dependencies) ~= "table" then
			error(string.format("%s: Dependencies must be an array of unit names", source), 0)
		end
		for key, dependency in dependencies do
			if type(key) ~= "number" or type(dependency) ~= "string" then
				error(string.format("%s: Dependencies must be an array of unit names", source), 0)
			end
		end
	end
	for _, hook in HOOKS do
		local fn = unit[hook]
		if fn ~= nil and type(fn) ~= "function" then
			error(string.format("%s: %s must be a function when present (got %s)", source, hook, typeof(fn)), 0)
		end
	end
	return unit :: LifecycleUnit
end

local function collectFromFolders(folders: { Instance }): { LifecycleUnit }
	local units = {}
	for _, folder in folders do
		for _, child in folder:GetChildren() do
			if child:IsA("ModuleScript") then
				local fullName = child:GetFullName()
				local loaded = callNoYield("require(" .. fullName .. ")", function()
					return (require :: any)(child)
				end)
				local unit = validateUnit(loaded, fullName)
				if unit.Name ~= child.Name then
					error(string.format("%s: Name is %q but the module is named %q", fullName, unit.Name, child.Name), 0)
				end
				table.insert(units, unit)
			end
		end
	end
	return units
end

local function describeCycle(byName: { [string]: LifecycleUnit }, remaining: { [string]: boolean }): string
	local names = {}
	for name in remaining do
		table.insert(names, name)
	end
	table.sort(names)
	-- Every remaining unit still waits on another remaining unit, so walking dependencies must loop.
	local visitedAt: { [string]: number } = {}
	local path: { string } = {}
	local current: string? = names[1]
	while current ~= nil and visitedAt[current] == nil do
		visitedAt[current] = #path + 1
		table.insert(path, current)
		local nextName: string? = nil
		local dependencies: { string } = byName[current].Dependencies or {}
		for _, dependency in dependencies do
			if remaining[dependency] then
				nextName = dependency
				break
			end
		end
		current = nextName
	end
	if current ~= nil then
		local cycle = table.move(path, visitedAt[current], #path, 1, {})
		table.insert(cycle, current)
		return table.concat(cycle, " -> ")
	end
	return table.concat(path, ", ")
end

local function sortUnits(units: { LifecycleUnit }): { LifecycleUnit }
	local byName: { [string]: LifecycleUnit } = {}
	for _, unit in units do
		if byName[unit.Name] ~= nil then
			error(string.format("duplicate unit name %q", unit.Name), 0)
		end
		byName[unit.Name] = unit
	end

	local waitingOn: { [string]: number } = {}
	local dependents: { [string]: { string } } = {}
	for _, unit in units do
		local unique: { [string]: boolean } = {}
		local dependencies: { string } = unit.Dependencies or {}
		waitingOn[unit.Name] = 0
		for _, dependency in dependencies do
			if dependency == unit.Name then
				error(string.format("%s depends on itself", unit.Name), 0)
			end
			if byName[dependency] == nil then
				error(string.format("%s depends on unknown unit %q", unit.Name, dependency), 0)
			end
			if not unique[dependency] then
				unique[dependency] = true
				waitingOn[unit.Name] += 1
				local list = dependents[dependency]
				if list == nil then
					list = {}
					dependents[dependency] = list
				end
				table.insert(list, unit.Name)
			end
		end
	end

	local ready: { string } = {}
	for name, count in waitingOn do
		if count == 0 then
			table.insert(ready, name)
		end
	end
	table.sort(ready)

	local ordered: { LifecycleUnit } = {}
	while #ready > 0 do
		local name = table.remove(ready, 1) :: string
		table.insert(ordered, byName[name])
		local waiting: { string } = dependents[name] or {}
		for _, dependent in waiting do
			waitingOn[dependent] -= 1
			if waitingOn[dependent] == 0 then
				table.insert(ready, dependent)
			end
		end
		table.sort(ready)
	end

	if #ordered ~= #units then
		local remaining: { [string]: boolean } = {}
		for name, count in waitingOn do
			if count > 0 then
				remaining[name] = true
			end
		end
		error("dependency cycle: " .. describeCycle(byName, remaining), 0)
	end
	return ordered
end

local function load(options: LoadOptions): LoadReport
	local started = os.clock()
	local units: { LifecycleUnit } = {}
	local explicitUnits: { any } = options.Units or {}
	for index, unit in explicitUnits do
		table.insert(units, validateUnit(unit, "Units[" .. index .. "]"))
	end
	if options.Folders then
		for _, unit in collectFromFolders(options.Folders) do
			table.insert(units, unit)
		end
	end

	local ordered = sortUnits(units)
	local report: LoadReport = {
		Context = options.Context,
		Order = {},
		Units = ordered,
		InitMs = {},
		StartMs = {},
		TotalMs = 0,
		StartErrors = {},
	}
	for _, unit in ordered do
		table.insert(report.Order, unit.Name)
	end

	for _, phase in PHASES do
		local timings = if phase == "Init" then report.InitMs else report.StartMs
		for _, unit in ordered do
			local hook = (unit :: any)[phase]
			if hook ~= nil then
				local phaseStarted = os.clock()
				local label = string.format("%s:%s()", unit.Name, phase)
				if phase == "Start" and options.ContinueOnStartError == true then
					-- (audit 2026-11-12, client_gameplay#11) this unit stays off; the rest of the boot goes on
					local ok, problem = pcall(callNoYield, label, hook, unit)
					if not ok then
						table.insert(report.StartErrors, unit.Name)
						local log: Logger = options.Logger or defaultLogger
						log("Warn", string.format("[Loader:%s] %s (the boot goes on)", options.Context, tostring(problem)))
					end
				else
					callNoYield(label, hook, unit)
				end
				timings[unit.Name] = (os.clock() - phaseStarted) * 1000
			end
		end
	end

	report.TotalMs = (os.clock() - started) * 1000
	return report
end

--[[
	Boots the units described by `options` and returns a report. Raises "[Loader:<Context>] ..." on
	any failure; nothing after the failing step runs.
]]
function Loader.Load(options: LoadOptions): LoadReport
	assert(type(options) == "table" and type(options.Context) == "string", "Loader.Load: options.Context is required")
	local ok, result = pcall(load, options)
	if not ok then
		error(string.format("[Loader:%s] %s", options.Context, tostring(result)), 0)
	end
	local report = result :: LoadReport
	if not options.Quiet then
		local log: Logger = options.Logger or defaultLogger
		log(
			"Info",
			string.format(
				"[Loader:%s] booted %d unit(s) in %.1f ms: %s",
				report.Context,
				#report.Order,
				report.TotalMs,
				table.concat(report.Order, ", ")
			)
		)
	end
	return report
end

--[[
	Calls Stop() on every unit in reverse boot order. A failing Stop is logged and the rest still run.
]]
function Loader.Stop(report: LoadReport, logger: Logger?)
	local log: Logger = logger or defaultLogger
	for index = #report.Units, 1, -1 do
		local unit = report.Units[index]
		local stop = (unit :: any).Stop
		if stop ~= nil then
			local ok, err = xpcall(stop, debug.traceback, unit)
			if not ok then
				log("Warn", string.format("[Loader:%s] %s:Stop() failed: %s", report.Context, unit.Name, tostring(err)))
			end
		end
	end
end

return Loader
