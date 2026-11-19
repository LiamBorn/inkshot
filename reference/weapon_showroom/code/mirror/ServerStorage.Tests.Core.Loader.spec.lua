--!strict
-- Tests for Shared/Core/Loader (Chat 00).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loader = require(ReplicatedStorage.Shared.Core.Loader)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function unit(name: string, dependencies: { string }?, log: { string }?): any
	return {
		Name = name,
		Dependencies = dependencies,
		Init = function()
			if log then
				table.insert(log, "Init:" .. name)
			end
		end,
		Start = function()
			if log then
				table.insert(log, "Start:" .. name)
			end
		end,
	}
end

local function load(units: { any }): Loader.LoadReport
	return Loader.Load({ Context = "Test", Units = units, Quiet = true })
end

return function(t: TestKit.Context)
	t.describe("ordering", function()
		t.it("inits every unit before starting any, in dependency order", function()
			local log = {}
			load({ unit("C", { "B" }, log), unit("A", nil, log), unit("B", { "A" }, log) })
			t.expect(log).toEqual({ "Init:A", "Init:B", "Init:C", "Start:A", "Start:B", "Start:C" })
		end)

		t.it("breaks ties alphabetically so boots are deterministic", function()
			local report = load({ unit("Zeta"), unit("Alpha"), unit("Mid", { "Zeta" }) })
			t.expect(report.Order).toEqual({ "Alpha", "Zeta", "Mid" })
		end)

		t.it("tolerates duplicate entries in Dependencies", function()
			local report = load({ unit("A"), unit("B", { "A", "A" }) })
			t.expect(report.Order).toEqual({ "A", "B" })
		end)

		t.it("calls Stop in reverse boot order", function()
			local log = {}
			local a, b = unit("A"), unit("B", { "A" })
			a.Stop = function()
				table.insert(log, "Stop:A")
			end
			b.Stop = function()
				table.insert(log, "Stop:B")
			end
			Loader.Stop(load({ a, b }))
			t.expect(log).toEqual({ "Stop:B", "Stop:A" })
		end)

		t.it("keeps stopping other units when one Stop fails", function()
			local log = {}
			local a, b = unit("A"), unit("B", { "A" })
			a.Stop = function()
				table.insert(log, "Stop:A")
			end
			b.Stop = function()
				error("boom")
			end
			local warnings = {}
			Loader.Stop(load({ a, b }), function(_, message)
				table.insert(warnings, message)
			end)
			t.expect(log).toEqual({ "Stop:A" })
			t.expect(#warnings).toBe(1)
			t.expect(warnings[1]).toContain("B:Stop() failed")
		end)
	end)

	t.describe("validation", function()
		t.it("rejects unknown dependencies", function()
			t.expect(function()
				load({ unit("A", { "Missing" }) })
			end).toThrow('A depends on unknown unit "Missing"')
		end)

		t.it("rejects self dependencies", function()
			t.expect(function()
				load({ unit("A", { "A" }) })
			end).toThrow("A depends on itself")
		end)

		t.it("reports the cycle path", function()
			t.expect(function()
				load({ unit("A", { "C" }), unit("B", { "A" }), unit("C", { "B" }) })
			end).toThrow("dependency cycle: A -> C -> B -> A")
		end)

		t.it("rejects duplicate names", function()
			t.expect(function()
				load({ unit("A"), unit("A") })
			end).toThrow('duplicate unit name "A"')
		end)

		t.it("rejects malformed units", function()
			t.expect(function()
				load({ { Name = "" } })
			end).toThrow("Name must be a non-empty string")
			t.expect(function()
				load({ { Name = "A", Init = 5 } })
			end).toThrow("Init must be a function")
			t.expect(function()
				load({ { Name = "A", Dependencies = { Key = "B" } } })
			end).toThrow("Dependencies must be an array")
		end)

		t.it("prefixes errors with the context", function()
			t.expect(function()
				Loader.Load({ Context = "Ctx", Units = { unit("A", { "Nope" }) }, Quiet = true })
			end).toThrow("[Loader:Ctx]")
		end)
	end)

	t.describe("phase safety", function()
		t.it("fails when Init yields", function()
			local yielding = unit("Slow")
			yielding.Init = function()
				task.wait()
			end
			t.expect(function()
				load({ yielding })
			end).toThrow("Slow:Init() yielded")
		end)

		t.it("fails when Start yields", function()
			local yielding = unit("Slow")
			yielding.Start = function()
				task.wait()
			end
			t.expect(function()
				load({ yielding })
			end).toThrow("Slow:Start() yielded")
		end)

		t.it("surfaces Init errors with the unit name and message", function()
			local broken = unit("Broken")
			broken.Init = function()
				error("kaboom")
			end
			t.expect(function()
				load({ broken })
			end).toThrow("kaboom")
			t.expect(function()
				load({ broken })
			end).toThrow("Broken:Init() failed")
		end)

		t.it("never starts anything when an Init fails", function()
			local log = {}
			local broken = unit("B", { "A" }, log)
			broken.Init = function()
				error("no")
			end
			pcall(load, { unit("A", nil, log), broken })
			t.expect(log).toEqual({ "Init:A" })
		end)

		t.it("passes the unit as self", function()
			local seen = nil
			local u = unit("Self")
			u.Init = function(selfArg)
				seen = selfArg
			end
			load({ u })
			t.expect(seen).toBe(u)
		end)
	end)

	t.describe("folders", function()
		t.it("loads direct ModuleScript children and ignores sub-folders", function()
			local folder = Instance.new("Folder")
			local good = Instance.new("ModuleScript")
			good.Name = "Good"
			good.Source = 'return { Name = "Good" }'
			good.Parent = folder
			local helpers = Instance.new("Folder")
			helpers.Name = "Helpers"
			helpers.Parent = folder
			local helper = Instance.new("ModuleScript")
			helper.Name = "Helper"
			helper.Source = "error('helpers must not be loaded')"
			helper.Parent = helpers
			local folders: { Instance } = { folder }
			local ok, report = pcall(Loader.Load, { Context = "Test", Folders = folders, Quiet = true })
			folder:Destroy()
			t.expect(ok).toBe(true)
			t.expect((report :: Loader.LoadReport).Order).toEqual({ "Good" })
		end)

		t.it("requires the Name field to match the module name", function()
			local folder = Instance.new("Folder")
			local module = Instance.new("ModuleScript")
			module.Name = "Actual"
			module.Source = 'return { Name = "Declared" }'
			module.Parent = folder
			local folders: { Instance } = { folder }
			local ok, err = pcall(Loader.Load, { Context = "Test", Folders = folders, Quiet = true })
			folder:Destroy()
			t.expect(ok).toBe(false)
			t.expect(tostring(err)).toContain('Name is "Declared" but the module is named "Actual"')
		end)
	end)
end
