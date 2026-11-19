-- shadow_runner.lua (helper S): runs specs with the STAGED HOLD-file sources swapped in, without touching the live
-- scripts. Loaded in Studio Edit mode with loadstring(HttpGet(".../shadow_runner.lua"))()(opts).
-- opts = { Base = "http://127.0.0.1:8897/", Overrides = { [fullName] = fileName }, Specs = { root Instance },
--          Filter = string?, FixtureV10 = fileName }
local Http = game:GetService("HttpService")
return function(opts)
	local base = opts.Base
	local overrideSource = {}
	for fullName, file in opts.Overrides do
		overrideSource[fullName] = Http:GetAsync(base .. file, true)
	end
	local fixtureSource = Http:GetAsync(base .. opts.FixtureV10, true)
	local baseEnv = getfenv(1)
	local cache, loading = {}, {}
	local loader
	local function compile(source, name, scriptRef)
		local chunk, err = loadstring(source, "=" .. name)
		if chunk == nil then
			error("compile " .. name .. ": " .. tostring(err), 0)
		end
		setfenv(chunk, setmetatable({
			script = scriptRef,
			require = function(target)
				if typeof(target) == "Instance" and target:IsA("ModuleScript") then
					return loader(target)
				end
				return require(target)
			end,
		}, { __index = baseEnv }))
		return chunk
	end
	-- the v10 fixture: required by the staged Migrations.spec as script.Parent.Fixtures.ProfileV10 (rewritten below)
	local fixtures = game.ServerStorage.Tests.Data.Fixtures
	local fixtureValue = nil
	local function fixtureV10()
		if fixtureValue == nil then
			fixtureValue = compile(fixtureSource, "Fixtures.ProfileV10(staged)", fixtures:FindFirstChild("ProfileV9"))()
		end
		return fixtureValue
	end
	loader = function(module)
		if cache[module] ~= nil then
			return cache[module]
		end
		if loading[module] then
			error("cyclic require " .. module:GetFullName(), 0)
		end
		local name = module:GetFullName()
		local source = overrideSource[name] or module.Source
		source = string.gsub(source, "require%(script%.Parent%.Fixtures%.ProfileV10%)", "__FIXTURE_V10()")
		local chunk = compile(source, name .. (overrideSource[name] and "(staged)" or ""), module)
		getfenv(chunk).__FIXTURE_V10 = fixtureV10
		loading[module] = true
		local ok, result = xpcall(chunk, debug.traceback)
		loading[module] = nil
		if not ok then
			error("error running " .. name .. ":\n" .. tostring(result), 0)
		end
		cache[module] = result
		return result
	end
	local TestKit = loader(game.ServerStorage.DevTools.TestKit)
	local passed, failed, skipped = 0, 0, 0
	local failures = {}
	local specs = {}
	for _, root in opts.Specs do
		local list = if root:IsA("ModuleScript") then { root } else root:GetDescendants()
		for _, m in list do
			if m:IsA("ModuleScript") and string.sub(m.Name, -5) == ".spec" then
				table.insert(specs, m)
			end
		end
	end
	for _, spec in specs do
		local label = spec:GetFullName()
		local okLoad, fnOrErr = pcall(loader, spec)
		if not okLoad or type(fnOrErr) ~= "function" then
			failed += 1
			table.insert(failures, label .. " (load): " .. string.sub(tostring(fnOrErr), 1, 600))
			continue
		end
		local okCollect, cases = xpcall(function()
			return TestKit.collect(fnOrErr)
		end, debug.traceback)
		if not okCollect then
			failed += 1
			table.insert(failures, label .. " (collect): " .. string.sub(tostring(cases), 1, 600))
			continue
		end
		for _, case in cases do
			local name = label .. " > " .. case.Name
			if opts.Filter ~= nil and not string.find(name, opts.Filter, 1, true) then
				continue
			end
			if case.Skipped then
				skipped += 1
				continue
			end
			local ok, err = xpcall(function()
				for _, hook in case.Before do
					hook()
				end
				local outcome = table.pack(xpcall(case.Body, debug.traceback))
				for _, hook in case.After do
					hook()
				end
				if not outcome[1] then
					error(outcome[2], 0)
				end
			end, debug.traceback)
			if ok then
				passed += 1
			else
				failed += 1
				table.insert(failures, name .. ": " .. string.sub(tostring(err), 1, 500))
			end
		end
	end
	return { Passed = passed, Failed = failed, Skipped = skipped, Failures = failures }
end
