--!strict
--[[
	Catalog (server helper, admin panel 2026-10-08; CONTRACT §4.2 / §4.4, PLAN §8): every module in
	AdminService.Commands is a valid command — Name equals the module name, unique names and aliases,
	known arg types, ≤ 8 arg slots (confirm included), "Admin." .. Name ≤ 64 bytes, Run present — and
	the catalog the panel gets is plain data (no functions, Instances or cycles), by Order then Name.
	Also: no command may be called GiveCurrency or QaNoSuchCommand (the fuzz / exploit probes).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AdminServiceFolder = ServerScriptService.Server.Services.AdminService
local Registry = require(AdminServiceFolder.Registry) :: any
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local PROBES = { GiveCurrency = true, QaNoSuchCommand = true, givecurrency = true, qanosuchcommand = true }

local function sharedModule(name: string): any
	local folder = ReplicatedStorage.Shared:FindFirstChild("Admin")
	local module = if folder then folder:FindFirstChild(name) else nil
	if module == nil then
		return nil
	end
	local ok, value = pcall(require, module)
	return if ok then value else nil
end

local function plainProblem(value: any, path: string, seen: { [any]: boolean }): string?
	local kind = type(value)
	if kind == "string" or kind == "number" or kind == "boolean" or value == nil then
		return nil
	end
	if kind ~= "table" then
		return path .. " is a " .. typeof(value)
	end
	if seen[value] then
		return path .. " is a cycle"
	end
	seen[value] = true
	for key, child in value do
		local keyKind = type(key)
		if keyKind ~= "string" and keyKind ~= "number" then
			return path .. " has a " .. typeof(key) .. " key"
		end
		local problem = plainProblem(child, path .. "." .. tostring(key), seen)
		if problem ~= nil then
			return problem
		end
	end
	seen[value] = nil
	return nil
end

return function(t: TestKit.Context)
	local commandsFolder = AdminServiceFolder:FindFirstChild("Commands")
	local ArgTypes = sharedModule("ArgTypes")
	local ArgWalk = sharedModule("ArgWalk")

	local function modules(): { ModuleScript }
		local list: { ModuleScript } = {}
		if commandsFolder then
			for _, child in commandsFolder:GetChildren() do
				if child:IsA("ModuleScript") then
					table.insert(list, child)
				end
			end
		end
		table.sort(list, function(a, b)
			return a.Name < b.Name
		end)
		return list
	end

	t.it("has a Commands folder with the server commands", function()
		t.expect(commandsFolder).never.toBeNil()
		local names: { string } = {}
		for _, module in modules() do
			table.insert(names, module.Name)
		end
		for _, expected in { "help", "admins", "logs", "heal" } do
			t.expect(names).toContain(expected)
		end
	end)

	t.it("holds nothing but command modules", function()
		for _, child in (if commandsFolder then commandsFolder:GetChildren() else {}) do
			if not child:IsA("ModuleScript") then
				t.fail(child:GetFullName() .. " is not a ModuleScript")
			end
		end
	end)

	t.it("loads every module without yielding, and each one is a valid definition", function()
		for _, module in modules() do
			local def, problem = Registry.loadModule(module)
			if def == nil then
				t.fail(tostring(problem))
				continue
			end
			if def.Name ~= module.Name then
				t.fail(string.format("%s: Name is %s", module:GetFullName(), tostring(def.Name)))
			end
			local ok, why = Registry.validate(def, ArgTypes, 8, "Admin.")
			if not ok then
				t.fail(tostring(why))
			end
			if ArgWalk ~= nil and def.Args ~= nil then
				local walkProblem = ArgWalk.validate(def.Args, ArgTypes)
				if walkProblem ~= nil then
					t.fail(module.Name .. ": " .. walkProblem)
				end
			end
			t.expect(#("Admin." .. tostring(def.Name)) <= 64).toBe(true)
			t.expect(type(def.Run)).toBe("function")
			t.expect(PROBES[def.Name]).toBeNil()
		end
	end)

	if ArgTypes == nil then
		t.skip("uses only known arg types (needs Shared.Admin.ArgTypes)", function() end)
	else
		t.it("uses only known arg types", function()
			for _, module in modules() do
				local def = Registry.loadModule(module)
				for _, arg in (if type(def) == "table" then def.Args or {} else {}) do
					if ArgTypes[arg.Type] == nil then
						t.fail(string.format("%s: arg %s has the unknown type %s", module.Name, tostring(arg.Name), tostring(arg.Type)))
					end
				end
			end
		end)
	end

	t.it("keeps names and aliases unique across every command", function()
		local owner: { [string]: string } = {}
		for _, module in modules() do
			local def = Registry.loadModule(module)
			if type(def) ~= "table" then
				continue
			end
			local words = { def.Name }
			for _, alias in def.Aliases or {} do
				table.insert(words, alias)
			end
			for _, word in words do
				if owner[word] ~= nil then
					t.fail(string.format("%q is used by %s and %s", word, owner[word], def.Name))
				end
				owner[word] = def.Name
			end
		end
	end)

	t.it("builds a plain-data catalog by Order then Name, without Run or Guards", function()
		local registry = Registry.new({ ArgTypes = ArgTypes, MaxArgs = 8, Prefix = "Admin.", Version = 1 })
		for _, module in modules() do
			local def = Registry.loadModule(module)
			if def ~= nil then
				local ok, problem = registry:Add(def)
				if not ok then
					t.fail(tostring(problem))
				end
			end
		end
		local catalog = registry:Catalog()
		t.expect(catalog.Version).toBe(1)
		t.expect(#catalog.Commands).toBe(#modules())
		local problem = plainProblem(catalog, "catalog", {})
		if problem ~= nil then
			t.fail(problem)
		end
		local previous: any = nil
		for _, entry in catalog.Commands do
			t.expect(entry.Run).toBeNil()
			t.expect(entry.Guards).toBeNil()
			t.expect(type(entry.Description)).toBe("string")
			t.expect(type(entry.Args)).toBe("table")
			if previous ~= nil then
				local before = previous.Order < entry.Order or (previous.Order == entry.Order and previous.Name < entry.Name)
				t.expect(before).toBe(true)
			end
			previous = entry
		end
	end)

	t.it("the validator refuses the bad shapes", function()
		local function base(extra: { [string]: any }): any
			local def: { [string]: any } = { Name = "x", Group = "Tools", Description = "d", Run = function() end }
			for key, value in extra do
				def[key] = value
			end
			return def
		end
		local types = { Word = {} }
		local bad: { any } = {
			base({ Name = "X" }),
			base({ Name = "1x" }),
			base({ Name = string.rep("a", 60) }),
			base({ Name = "catalog" }),
			base({ Group = "Fun" }),
			base({ Description = "" }),
			base({ Description = "two\nlines" }),
			base({ Run = 5 }),
			base({ Guards = { 5 } }),
			base({ Aliases = { "X" } }),
			base({ Aliases = { "x" } }),
			base({ Confirm = "yes" }),
			base({ Args = { { Name = "a", Type = "Nope" } } }),
			base({ Args = { { Name = "a", Type = "Word" }, { Name = "a", Type = "Word" } } }),
			base({ Args = { { Name = "a", Type = "Word", Optional = true }, { Name = "b", Type = "Word" } } }),
			base({ Args = { { Name = "a", Type = "Word", When = { Arg = "b", Is = { 1 } } } } }),
			base({ Args = { { Name = "a", Type = "Word", Needs = "Soul" } } }),
			base({ Args = { { Name = "a", Type = "Word", Options = { F = function() end } } } }),
			base({
				Confirm = true,
				Args = {
					{ Name = "a", Type = "Word" },
					{ Name = "b", Type = "Word" },
					{ Name = "c", Type = "Word" },
					{ Name = "d", Type = "Word" },
					{ Name = "e", Type = "Word" },
					{ Name = "f", Type = "Word" },
					{ Name = "g", Type = "Word" },
					{ Name = "h", Type = "Word" },
				},
			}),
		}
		for index, def in bad do
			if (Registry.validate(def, types, 8, "Admin.")) then
				t.fail("bad definition " .. index .. " passed")
			end
		end
		t.expect((Registry.validate(base({ Args = { { Name = "a", Type = "Word" } } }), types, 8, "Admin."))).toBe(true)
	end)
end
