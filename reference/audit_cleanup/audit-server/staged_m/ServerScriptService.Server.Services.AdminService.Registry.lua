--!strict
--[[
	Registry — validates command definitions, keeps them by exact name, and builds the catalog the
	panel shows (CONTRACT §4.2, §4.4, PLAN §5.3, §7b).

	Registry.new({ ArgTypes?, MaxArgs?, Prefix?, Version? }) -> Registry
		:Add(def) -> (ok, problem?)      validates, then stores a frozen deep copy (exact name, unique
		                                  name and aliases); the caller registers the remote handler
		:Remove(name)
		:Get(name) -> Definition?        exact name only, never an alias or a fuzzy match
		:List() -> { Definition }        by Order (default 1000), then Name
		:Catalog() -> CatalogData        { Version, Commands = { CatalogEntry } }, plain data only
	Registry.validate(def, argTypes?, maxArgs?) -> (ok, problem?)
	Registry.catalogEntry(def) -> CatalogEntry   the definition minus Run and Guards
	Registry.loadModule(module) -> (def?, problem?)   requires it without letting it yield

	Rules (Catalog.spec checks every module in Commands with them):
	  * Name: lowercase letters, digits or "_", starting with a letter; "Admin." .. Name ≤ 64 bytes;
	    not "catalog" (the internal Admin.catalog pull). Aliases follow the same rule.
	  * Names and aliases are unique across every command.
	  * Group: Movement | Players | Match | Data | Moderation | Tools. Description: one line.
	  * Args: ≤ MaxArgs slots counting the confirm flag; each has a unique Name and a known Type; a
	    When names an EARLIER arg and lists the values it is shown for; no required arg after an
	    Optional one; Needs is nil or "Body".
	  * Run is a function; Guards is a list of functions; nothing else holds a function, an Instance
	    or a cycle (the catalog is plain data).
	Owner: server helper, admin panel 2026-10-08.
]]

local Hooks = require(script.Parent.Hooks)

export type ArgDef = {
	Name: string,
	Type: string,
	Optional: boolean?,
	Default: any?,
	Needs: string?,
	When: { Arg: string, Is: { any } }?,
	Options: { [string]: any }?,
}

export type Definition = {
	Name: string,
	Aliases: { string }?,
	Group: string,
	Description: string,
	Order: number?,
	Confirm: boolean?,
	StudioDryRun: boolean?,
	Args: { ArgDef }?,
	Guards: { (ctx: any) -> string? }?,
	Run: (ctx: any, ...any) -> any,
}

export type CatalogData = { Version: number, Commands: { { [string]: any } } }

export type Options = {
	ArgTypes: { [string]: any }?,
	MaxArgs: number?,
	Prefix: string?,
	Version: number?,
}

export type Registry = {
	Add: (self: Registry, def: any) -> (boolean, string?),
	Remove: (self: Registry, name: string) -> (),
	Get: (self: Registry, name: string) -> Definition?,
	List: (self: Registry) -> { Definition },
	Catalog: (self: Registry) -> CatalogData,
	Count: (self: Registry) -> number,
}

local Registry = {}

-- (audit 2026-11-12, modular) the command groups in display order: the one list (Commands/help reads Registry.GroupOrder)
local GROUP_ORDER: { string } = { "Movement", "Players", "Match", "Data", "Moderation", "Tools" }
local GROUPS: { [string]: boolean } = {}
for _, group in GROUP_ORDER do
	GROUPS[group] = true
end
local RESERVED: { [string]: boolean } = { catalog = true }
local DEFAULT_ORDER = 1000
local DEFAULT_MAX_ARGS = 8
local DEFAULT_PREFIX = "Admin."
local MAX_COMMAND_BYTES = 64
local MAX_DESCRIPTION = 120

Registry.Groups = table.freeze(table.clone(GROUPS))
Registry.GroupOrder = table.freeze(table.clone(GROUP_ORDER)) -- (audit 2026-11-12, modular)
Registry.DefaultOrder = DEFAULT_ORDER

local function validName(name: any): boolean
	return type(name) == "string" and string.match(name, "^[a-z][a-z0-9_]*$") ~= nil
end

local function isArray(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for key in value do
		if type(key) ~= "number" then
			return false
		end
		count += 1
	end
	return count == #value
end

local function isPrimitive(value: any): boolean
	local kind = type(value)
	return kind == "string" or kind == "number" or kind == "boolean"
end

-- Plain data only: tables of strings / numbers / booleans, no functions, Instances or cycles.
local function plainProblem(value: any, path: string, seen: { [any]: boolean }): string?
	local kind = type(value)
	if kind == "string" or kind == "number" or kind == "boolean" or value == nil then
		return nil
	end
	if kind ~= "table" then
		return string.format("%s holds a %s (only plain data may go to the client)", path, typeof(value))
	end
	if seen[value] then
		return path .. " is a cycle"
	end
	seen[value] = true
	for key, child in value do
		if not isPrimitive(key) then
			return path .. " has a non-primitive key"
		end
		local problem = plainProblem(child, path .. "." .. tostring(key), seen)
		if problem ~= nil then
			return problem
		end
	end
	seen[value] = nil
	return nil
end

local function validateArg(arg: any, index: number, earlier: { [string]: boolean }, argTypes: { [string]: any }?): string?
	local where = string.format("Args[%d]", index)
	if type(arg) ~= "table" then
		return where .. " must be a table"
	end
	if type(arg.Name) ~= "string" or arg.Name == "" then
		return where .. ".Name must be a non-empty string"
	end
	where = string.format("Args[%d] (%s)", index, arg.Name)
	if earlier[arg.Name] then
		return where .. " repeats an arg name"
	end
	if type(arg.Type) ~= "string" or arg.Type == "" then
		return where .. ".Type must be a string"
	end
	if argTypes ~= nil and argTypes[arg.Type] == nil then
		return string.format("%s has an unknown Type %q", where, arg.Type)
	end
	if arg.Optional ~= nil and type(arg.Optional) ~= "boolean" then
		return where .. ".Optional must be a boolean"
	end
	if arg.Needs ~= nil and arg.Needs ~= "Body" then
		return where .. '.Needs must be nil or "Body"'
	end
	if arg.Options ~= nil and type(arg.Options) ~= "table" then
		return where .. ".Options must be a table"
	end
	if arg.When ~= nil then
		local when = arg.When
		if type(when) ~= "table" or type(when.Arg) ~= "string" or not earlier[when.Arg] then
			return where .. ".When.Arg must name an earlier arg"
		end
		if not isArray(when.Is) or #when.Is == 0 then
			return where .. ".When.Is must be a non-empty list"
		end
		for _, value in when.Is do
			if not isPrimitive(value) then
				return where .. ".When.Is may only hold strings, numbers or booleans"
			end
		end
	end
	return plainProblem(arg, where, {})
end

function Registry.validate(def: any, argTypes: { [string]: any }?, maxArgs: number?, prefix: string?): (boolean, string?)
	if type(def) ~= "table" then
		return false, "a command module must return a table"
	end
	local name = def.Name
	if not validName(name) then
		return false, "Name must be lowercase letters, digits or _ (starting with a letter)"
	end
	if RESERVED[name] then
		return false, string.format("%q is reserved", name)
	end
	if #((prefix or DEFAULT_PREFIX) .. name) > MAX_COMMAND_BYTES then
		return false, string.format("%s: the remote name would be longer than 64 bytes", name)
	end
	local function fail(problem: string): (boolean, string?)
		return false, string.format("%s: %s", name, problem)
	end
	if def.Aliases ~= nil then
		if not isArray(def.Aliases) then
			return fail("Aliases must be a list")
		end
		local seen: { [string]: boolean } = { [name] = true }
		for _, alias in def.Aliases do
			if not validName(alias) or RESERVED[alias] then
				return fail(string.format("alias %s must be lowercase letters, digits or _", tostring(alias)))
			end
			if seen[alias] then
				return fail(string.format("alias %q repeats a name", alias))
			end
			seen[alias] = true
		end
	end
	if type(def.Group) ~= "string" or not GROUPS[def.Group] then
		return fail("Group must be Movement, Players, Match, Data, Moderation or Tools")
	end
	if type(def.Description) ~= "string" or def.Description == "" or #def.Description > MAX_DESCRIPTION then
		return fail(string.format("Description must be one line of 1-%d bytes", MAX_DESCRIPTION))
	end
	if string.find(def.Description, "\n", 1, true) then
		return fail("Description must be one line")
	end
	if def.Order ~= nil and (type(def.Order) ~= "number" or def.Order ~= def.Order) then
		return fail("Order must be a number")
	end
	for _, flag in { "Confirm", "StudioDryRun" } do
		if def[flag] ~= nil and type(def[flag]) ~= "boolean" then
			return fail(flag .. " must be a boolean")
		end
	end
	if type(def.Run) ~= "function" then
		return fail("Run must be a function")
	end
	if def.Guards ~= nil then
		if not isArray(def.Guards) then
			return fail("Guards must be a list of functions")
		end
		for index, guard in def.Guards do
			if type(guard) ~= "function" then
				return fail(string.format("Guards[%d] must be a function", index))
			end
		end
	end
	local args = def.Args
	if args ~= nil and not isArray(args) then
		return fail("Args must be a list")
	end
	local list: { any } = args or {}
	local slots = #list + (if def.Confirm then 1 else 0)
	if slots > (maxArgs or DEFAULT_MAX_ARGS) then
		return fail(string.format("%d arg slots (at most %d, the confirm flag included)", slots, maxArgs or DEFAULT_MAX_ARGS))
	end
	local earlier: { [string]: boolean } = {}
	local sawOptional = false
	for index, arg in list do
		local problem = validateArg(arg, index, earlier, argTypes)
		if problem ~= nil then
			return fail(problem)
		end
		if arg.Optional then
			sawOptional = true
		elseif sawOptional and arg.When == nil then
			return fail(string.format("Args[%d] (%s) is required but follows an optional arg", index, arg.Name))
		end
		earlier[arg.Name] = true
	end
	for key, value in def do
		if key ~= "Run" and key ~= "Guards" and key ~= "Args" then
			local problem = plainProblem(value, tostring(key), {})
			if problem ~= nil then
				return fail(problem)
			end
		end
	end
	return true, nil
end

-- A deep copy that keeps functions (Run, Guards); cycle-safe.
local function deepCopy(value: any, seen: { [any]: any }): any
	if type(value) ~= "table" then
		return value
	end
	if seen[value] ~= nil then
		return seen[value]
	end
	local copy = {}
	seen[value] = copy
	for key, child in value do
		copy[deepCopy(key, seen)] = deepCopy(child, seen)
	end
	return copy
end

local function deepFreeze(value: any)
	if type(value) == "table" and not table.isfrozen(value) then
		table.freeze(value)
		for _, child in value do
			deepFreeze(child)
		end
	end
end

-- Plain-data copy (drops functions and anything else that is not data).
local function plainCopy(value: any): any
	local kind = type(value)
	if kind == "string" or kind == "number" or kind == "boolean" then
		return value
	end
	if kind ~= "table" then
		return nil
	end
	local copy = {}
	for key, child in value do
		if isPrimitive(key) then
			copy[key] = plainCopy(child)
		end
	end
	return copy
end

function Registry.catalogEntry(def: Definition): { [string]: any }
	local entry: { [string]: any } = {}
	for key, value in def :: any do
		if key ~= "Run" and key ~= "Guards" then
			entry[key] = plainCopy(value)
		end
	end
	entry.Order = if type(def.Order) == "number" then def.Order else DEFAULT_ORDER
	entry.Aliases = entry.Aliases or {}
	entry.Args = entry.Args or {}
	entry.Confirm = def.Confirm == true
	entry.StudioDryRun = def.StudioDryRun == true
	return entry
end

local function byOrderThenName(a: any, b: any): boolean
	local orderA = if type(a.Order) == "number" then a.Order else DEFAULT_ORDER
	local orderB = if type(b.Order) == "number" then b.Order else DEFAULT_ORDER
	if orderA ~= orderB then
		return orderA < orderB
	end
	return a.Name < b.Name
end

function Registry.loadModule(module: Instance): (any, string?)
	if not module:IsA("ModuleScript") then
		return nil, module:GetFullName() .. " is not a ModuleScript"
	end
	local status, value = Hooks.callNoYield(function(): any
		return (require :: any)(module)
	end)
	if status == "yield" then
		return nil, "require(" .. module:GetFullName() .. ") yielded"
	elseif status == "error" then
		return nil, "require(" .. module:GetFullName() .. ") failed: " .. tostring(value)
	end
	return value, nil
end

function Registry.new(options: Options?): Registry
	local opts: Options = options or {}
	local byName: { [string]: Definition } = {}
	local taken: { [string]: string } = {} -- name or alias -> owning command
	local catalog: CatalogData? = nil

	local registry = {} :: Registry

	function registry.Add(_self: Registry, def: any): (boolean, string?)
		local ok, problem = Registry.validate(def, opts.ArgTypes, opts.MaxArgs, opts.Prefix)
		if not ok then
			return false, problem
		end
		local words: { string } = { def.Name }
		for _, alias in def.Aliases or {} do
			table.insert(words, alias)
		end
		for _, word in words do
			local owner = taken[word]
			if owner ~= nil then
				return false, string.format("%s: %q is already used by %s", def.Name, word, owner)
			end
		end
		local copy = deepCopy(def, {})
		deepFreeze(copy)
		byName[def.Name] = copy
		for _, word in words do
			taken[word] = def.Name
		end
		catalog = nil
		return true, nil
	end

	function registry.Remove(_self: Registry, name: string)
		local def = byName[name]
		if def == nil then
			return
		end
		byName[name] = nil
		for word, owner in taken do
			if owner == name then
				taken[word] = nil
			end
		end
		catalog = nil
	end

	function registry.Get(_self: Registry, name: string): Definition?
		if type(name) ~= "string" then
			return nil
		end
		return byName[name]
	end

	function registry.List(_self: Registry): { Definition }
		local list: { Definition } = {}
		for _, def in byName do
			table.insert(list, def)
		end
		table.sort(list, byOrderThenName)
		return list
	end

	function registry.Catalog(self: Registry): CatalogData
		local cached = catalog
		if cached ~= nil then
			return cached
		end
		local commands = {}
		for _, def in self:List() do
			table.insert(commands, Registry.catalogEntry(def))
		end
		local built: CatalogData = { Version = opts.Version or 1, Commands = commands }
		catalog = built
		return built
	end

	function registry.Count(_self: Registry): number
		local count = 0
		for _ in byName do
			count += 1
		end
		return count
	end

	return table.freeze(registry)
end

return table.freeze(Registry)
