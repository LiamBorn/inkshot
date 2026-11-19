--!strict
-- Structural checks for the foundation modules (Chat 01): every module in Shared/Utilities and
-- Shared/Networking loads in its own fresh module graph (FreshRequire raises on any cyclic require),
-- returns a value without yielding, and never references Server or Client code.
-- Needs loadstring and Source access, i.e. Edit mode via FreshRequire (skipped elsewhere).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local FOUNDATION_FOLDERS: { Instance } = {
	ReplicatedStorage.Shared.Utilities,
	ReplicatedStorage.Shared.Networking,
}

local FORBIDDEN_REFERENCES = { "ServerScriptService", "StarterPlayerScripts", "ServerStorage", "LocalPlayer" }

local function foundationModules(): { ModuleScript }
	local modules: { ModuleScript } = {}
	for _, folder in FOUNDATION_FOLDERS do
		for _, descendant in folder:GetDescendants() do
			if descendant:IsA("ModuleScript") then
				table.insert(modules, descendant)
			end
		end
	end
	table.sort(modules, function(a, b)
		return a:GetFullName() < b:GetFullName()
	end)
	return modules
end

return function(t: TestKit.Context)
	local FreshRequire: any = nil
	local canLoadFresh = pcall(function()
		FreshRequire = (require :: any)(ServerStorage.DevTools.FreshRequire)
		FreshRequire.new():Require(ReplicatedStorage.Shared.Core.Immutable)
	end)
	local canReadSource = pcall(function()
		return (ReplicatedStorage.Shared.Utilities :: any).Signal.Source
	end)

	t.it("finds every foundation module", function()
		local names: { string } = {}
		for _, module in foundationModules() do
			table.insert(names, module.Name)
		end
		for _, expected in {
			"Assert",
			"Log",
			"Maid",
			"MathUtil",
			"Net",
			"PlayerUtil",
			"RateLimiter",
			"Remotes",
			"Schema",
			"Signal",
			"Spring",
			"TableUtil",
		} do
			t.expect(names).toContain(expected)
		end
	end)

	if canLoadFresh then
		t.it("loads each module in an isolated graph without cycles or yields", function()
			for _, module in foundationModules() do
				local loader = FreshRequire.new()
				local ok, result = false, nil
				local thread = coroutine.create(function()
					ok, result = pcall(loader.Require, loader, module)
				end)
				coroutine.resume(thread)
				if coroutine.status(thread) ~= "dead" then
					pcall(task.cancel, thread)
					t.fail(module:GetFullName() .. " yielded while being required")
				end
				if not ok then
					t.fail(module:GetFullName() .. " failed to load: " .. tostring(result))
				end
				t.expect(result).never.toBeNil()
			end
		end)
	else
		t.skip("loads each module in an isolated graph without cycles or yields (needs loadstring)", function() end)
	end

	if canReadSource then
		t.it("never references Server or Client code from shared foundation modules", function()
			for _, module in foundationModules() do
				local source = (module :: any).Source :: string
				for _, forbidden in FORBIDDEN_REFERENCES do
					if string.find(source, forbidden, 1, true) then
						t.fail(string.format("%s references %s", module:GetFullName(), forbidden))
					end
				end
			end
		end)
	else
		t.skip("never references Server or Client code from shared foundation modules (needs Source)", function() end)
	end
end
