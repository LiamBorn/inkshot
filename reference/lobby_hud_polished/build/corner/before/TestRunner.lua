--!strict
--[[
	TestRunner — discovers and runs every "*.spec" ModuleScript under ServerStorage.Tests.

	Edit mode (preferred for unit tests; always fresh code after an InkSync):
		local DevTools = game:GetService("ServerStorage").DevTools
		local FreshRequire = loadstring(DevTools.FreshRequire.Source)()
		return FreshRequire.new():Require(DevTools.TestRunner).Run({ Filter = "Paint" })

	Play mode (Server datamodel, for tests that need running services):
		return require(game:GetService("ServerStorage").DevTools.TestRunner).Run({ Filter = "Integration" })

	Options:
		Filter    string?  only run tests whose "<SpecPath> > <describe> > <it>" contains this text
		Roots     {Instance}?  where to look for specs (default ServerStorage.Tests)
		Verbose   boolean? list passing tests too
	Returns the report as a string (also printed). A spec that fails to load counts as a failure.
	(2026-10-18, Test Arena removed; reference/remove_test_arena) Every run holds the specs' arena,
	ServerStorage.Maps.SpecArena (DevTools/MapBuilders/SpecArena): built at the start unless another run holds it,
	removed after the last holder.
	Owner: Chat 00 (tooling).
]]

local ServerStorage = game:GetService("ServerStorage")

local TestKit = require(script.Parent.TestKit)
local SpecArena = require(script.Parent.MapBuilders.SpecArena)

export type RunOptions = {
	Filter: string?,
	Roots: { Instance }?,
	Verbose: boolean?,
}

export type Failure = { Name: string, Message: string }

export type Summary = {
	Passed: number,
	Failed: number,
	Skipped: number,
	Failures: { Failure },
	DurationMs: number,
	Report: string,
}

local TestRunner = {}

local function specLabel(module: ModuleScript, root: Instance): string
	local parts = {}
	local current: Instance? = module
	while current and current ~= root do
		table.insert(parts, 1, (string.gsub(current.Name, "%.spec$", "")))
		current = current.Parent
	end
	return table.concat(parts, "/")
end

local function findSpecs(roots: { Instance }): { { Module: ModuleScript, Label: string } }
	local specs = {}
	for _, root in roots do
		for _, descendant in root:GetDescendants() do
			if descendant:IsA("ModuleScript") and string.sub(descendant.Name, -5) == ".spec" then
				table.insert(specs, { Module = descendant, Label = specLabel(descendant, root) })
			end
		end
	end
	table.sort(specs, function(a, b)
		return a.Label < b.Label
	end)
	return specs
end

local function runHooks(hooks: { () -> () })
	for _, hook in hooks do
		hook()
	end
end

function TestRunner.RunDetailed(options: RunOptions?): Summary
	local opts: RunOptions = options or {}
	local started = os.clock()
	local roots = opts.Roots or { ServerStorage:WaitForChild("Tests") }
	local filter = opts.Filter
	local passed, failed, skipped = 0, 0, 0
	local failures: { Failure } = {}
	local passedNames: { string } = {}
	-- (2026-10-18) the specs' arena for the run (every spec and every case already runs protected below)
	local releaseArena = SpecArena.Hold()

	for _, spec in findSpecs(roots) do
		local loadedOk, specFnOrError = pcall(function()
			return (require :: any)(spec.Module)
		end)
		local cases: { TestKit.TestCase } = {}
		if loadedOk and type(specFnOrError) == "function" then
			local collectedOk, collected = xpcall(function()
				return TestKit.collect(specFnOrError)
			end, debug.traceback)
			if collectedOk then
				cases = collected
			else
				loadedOk, specFnOrError = false, collected
			end
		elseif loadedOk then
			loadedOk, specFnOrError = false, "spec module must return function(t)"
		end

		if not loadedOk then
			if filter == nil or string.find(spec.Label, filter, 1, true) then
				failed += 1
				table.insert(failures, { Name = spec.Label .. " (load)", Message = tostring(specFnOrError) })
			end
			continue
		end

		for _, case in cases do
			local name = spec.Label .. " > " .. case.Name
			if filter ~= nil and not string.find(name, filter, 1, true) then
				continue
			end
			if case.Skipped then
				skipped += 1
				continue
			end
			local ok, err = xpcall(function()
				runHooks(case.Before)
				local outcome = table.pack(xpcall(case.Body, debug.traceback))
				runHooks(case.After)
				if not outcome[1] then
					error(outcome[2], 0)
				end
			end, debug.traceback)
			if ok then
				passed += 1
				table.insert(passedNames, name)
			else
				failed += 1
				table.insert(failures, { Name = name, Message = tostring(err) })
			end
		end
	end

	releaseArena()
	local durationMs = (os.clock() - started) * 1000
	local lines = {
		string.format(
			"TESTS %s: %d passed, %d failed, %d skipped (%.0f ms)%s",
			failed == 0 and "PASSED" or "FAILED",
			passed,
			failed,
			skipped,
			durationMs,
			filter and (" [filter: " .. filter .. "]") or ""
		),
	}
	for _, failure in failures do
		table.insert(lines, "FAIL " .. failure.Name)
		for _, line in string.split(failure.Message, "\n") do
			if line ~= "" then
				table.insert(lines, "    " .. line)
			end
		end
	end
	if opts.Verbose then
		for _, name in passedNames do
			table.insert(lines, "ok   " .. name)
		end
	end
	local report = table.concat(lines, "\n")
	print(report)
	return {
		Passed = passed,
		Failed = failed,
		Skipped = skipped,
		Failures = failures,
		DurationMs = durationMs,
		Report = report,
	}
end

function TestRunner.Run(options: RunOptions?): string
	return TestRunner.RunDetailed(options).Report
end

return TestRunner
