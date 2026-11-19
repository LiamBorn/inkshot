--!strict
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
	return { started = os.clock(), events = {} }
end

local function mark(log: Log, name: string)
	table.insert(log.events, { Name = name, At = os.clock() - log.started })
end

local function at(log: Log, name: string): number?
	for _, event in log.events do
		if event.Name == name then
			return event.At
		end
	end
	return nil
end

-- A unit whose Stop marks "<name>" when it starts and "<name>.done" when it ends, yielding `yield` s between.
local function unit(log: Log, name: string, yield: number?): any
	return {
		Name = name,
		Stop = function()
			mark(log, name)
			if yield ~= nil then
				task.wait(yield)
			end
			mark(log, name .. ".done")
		end,
	}
end

local function quiet(): (ShutdownChain.Logger, { string })
	local lines: { string } = {}
	return function(_level: "Info" | "Warn", message: string)
		table.insert(lines, message)
	end, lines
end

return function(t: TestKit.Context)
	t.describe("ShutdownChain (shared#32)", function()
		t.it("the live settings: SaveFloor before DataService; its own 25 s wait still fits in BindToClose's 30 s", function()
			local config = ShutdownChain.Config
			t.expect(config.Style).toBe("SaveFloor")
			t.expect(config.SaveUnit).toBe("DataService")
			t.expect(config.BeforeSave + DataConfig.ShutdownTimeout <= config.Deadline).toBe(true)
			t.expect(config.Deadline < 30).toBe(true)
			-- the BindToClose uses it (a script's Source is readable from Edit-mode runs only)
			local readable, source = pcall(function(): string
				return (ServerScriptService.Server :: any).Bootstrap.Source
			end)
			if readable then
				t.expect(string.find(source, "chain.run, report", 1, true) ~= nil).toBe(true)
			end
		end)

		t.it("quick Stops: the same order and calls as Loader.Stop (reverse boot order, units without Stop skipped)", function()
			local log = newLog()
			local logger = quiet()
			local units = { unit(log, "Base"), unit(log, "DataService"), unit(log, "Quest"), { Name = "NoStop" }, unit(log, "Ranked") }
			local result = ShutdownChain.run({ Context = "Spec", Units = units }, { Logger = logger })
			t.expect(result.Order).toEqual({ "Ranked", "Quest", "DataService", "Base" })
			t.expect(result.Late).toEqual({})
			t.expect(result.Waited < 0.1).toBe(true)
		end)

		t.it("a slow Stop before the saves is left running after BeforeSave; the saves start; it is waited for at the end", function()
			local log = newLog()
			local logger, lines = quiet()
			local units = { unit(log, "Base"), unit(log, "DataService"), unit(log, "Slow", 0.5), unit(log, "Quick") }
			local result = ShutdownChain.run({ Context = "Spec", Units = units }, { Logger = logger, BeforeSave = 0.15, Deadline = 2, Poll = 0.02 })
			t.expect(result.Order).toEqual({ "Quick", "Slow", "DataService", "Base" })
			t.expect(result.Late).toEqual({ "Slow" })
			t.expect((at(log, "DataService") :: number) < 0.35).toBe(true) -- not after Slow's 0.5 s
			t.expect(at(log, "Slow.done")).never.toBeNil() -- finished before the chain returned
			t.expect((at(log, "Slow.done") :: number) > (at(log, "DataService") :: number)).toBe(true)
			t.expect(#lines).toBe(1)
			t.expect(string.find(lines[1], "[Loader:Spec] Slow:Stop() is still running", 1, true) ~= nil).toBe(true)
		end)

		t.it("the Stops still running are not waited for past Deadline", function()
			local log = newLog()
			local logger, lines = quiet()
			local units = { unit(log, "DataService"), unit(log, "Stuck", 1.2) }
			local result = ShutdownChain.run({ Context = "Spec", Units = units }, { Logger = logger, BeforeSave = 0.05, Deadline = 0.3, Poll = 0.02 })
			t.expect(result.Waited < 0.6).toBe(true)
			t.expect(at(log, "Stuck.done")).toBeNil()
			t.expect(#lines).toBe(2) -- still running at BeforeSave, then not finished by Deadline
			task.wait(1.1) -- let the stuck Stop end before the next spec
		end)

		t.it("\"Sequential\" is the old chain: every Stop waited for in turn", function()
			local log = newLog()
			local logger = quiet()
			local units = { unit(log, "DataService"), unit(log, "Slow", 0.25) }
			local result = ShutdownChain.run({ Context = "Spec", Units = units }, { Logger = logger, Style = "Sequential", BeforeSave = 0.05 })
			t.expect(result.Late).toEqual({})
			t.expect((at(log, "DataService") :: number) >= (at(log, "Slow.done") :: number)).toBe(true)
		end)

		t.it("a Stop that throws is logged and the others still stop", function()
			local log = newLog()
			local logger, lines = quiet()
			local bad = { Name = "Bad", Stop = function()
				error("boom")
			end }
			local units = { unit(log, "Base"), unit(log, "DataService"), bad, unit(log, "After") }
			local result = ShutdownChain.run({ Context = "Spec", Units = units }, { Logger = logger })
			t.expect(result.Order).toEqual({ "After", "Bad", "DataService", "Base" })
			t.expect(#lines).toBe(1)
			t.expect(string.find(lines[1], "[Loader:Spec] Bad:Stop() failed", 1, true) ~= nil).toBe(true)
		end)
	end)
end
