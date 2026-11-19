--!strict
--[[
	ArgWalk: which of a command's args are active, given the values filled in so far. Used by the server
	dispatcher (CONTRACT.md §4.3 step 3) and the client panel (PanelModel) alike, so both agree on the prompts.
	Owner: shared helper, admin panel 2026-10-08. CONTRACT.md §4.3, §5.

	ArgWalk.active(args, values) -> { ArgDef }
	  * `args`: the command's ArgDefs in order. `values`: positional, values[i] belongs to the i-th ACTIVE
	    arg (wire values or parsed values; may be shorter than the result).
	  * Args are added one at a time. An arg with `When = { Arg = name, Is = { ... } }` is active only when
	    the named EARLIER active arg's value is one of `Is`. A missing value falls back to that arg's
	    `Default`; still nil, or a name that is not an earlier active arg, means inactive.
	  * Matching is `==`; a parsed Item `{ Kind, Id, SkinId? }` also matches its wire form ("coins", "xp",
	    the skin id, else the item id). A malformed `When` makes the arg inactive (validate reports it).
	ArgWalk.span(raw, from) -> (string?, number)
	  * The Text `Options.Span` rule: joins raw[from], raw[from + 1], ... while they are strings, with no
	    separator. Returns the text and the last slot used, or (nil, from - 1) when raw[from] is not a string.
	ArgWalk.validate(args, types?) -> string?
	  * A problem with an Args list (for load-time checks and Catalog.spec), or nil when it is fine: unique
	    names, a Type (known to `types` when given), Needs = "Body" only, When naming an earlier arg, Span
	    only on a last Text arg, at most AdminProtocol.MaxArgs args.
]]

local AdminProtocol = require(script.Parent.AdminProtocol)

local ArgWalk = {}

export type When = { Arg: string, Is: { any } }

export type ArgDef = {
	Name: string,
	Type: string,
	Optional: boolean?,
	Default: any,
	Needs: string?,
	When: When?,
	Options: { [string]: any }?,
}

-- The wire form of a value for When matching: parsed Item results become their wire id.
local function wireOf(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local kind = value.Kind
	if kind == "Coins" then
		return "coins"
	elseif kind == "Xp" then
		return "xp"
	elseif kind == "Item" then
		if type(value.SkinId) == "string" then
			return value.SkinId
		end
		return value.Id
	end
	return nil
end

local function matches(value: any, is: { any }): boolean
	if value == nil then
		return false
	end
	local wire = wireOf(value)
	for _, candidate in is do
		if candidate == value or (wire ~= nil and candidate == wire) then
			return true
		end
	end
	return false
end

local function validWhen(when: any): boolean
	return type(when) == "table" and type(when.Arg) == "string" and type(when.Is) == "table" and #when.Is > 0
end

function ArgWalk.active(args: { ArgDef }, values: { any }?): { ArgDef }
	local list: { ArgDef } = {}
	local given: { any } = values or {}
	for _, def in args do
		local when = def.When
		if when ~= nil then
			if not validWhen(when) then
				continue
			end
			local found = false
			local value: any = nil
			for index, earlier in list do
				if earlier.Name == when.Arg then
					found = true
					value = given[index]
					if value == nil then
						value = earlier.Default
					end
					break
				end
			end
			if not found or not matches(value, when.Is) then
				continue
			end
		end
		table.insert(list, def)
	end
	return list
end

function ArgWalk.span(raw: { any }, from: number): (string?, number)
	if type(raw[from]) ~= "string" then
		return nil, from - 1
	end
	local parts: { string } = {}
	local last = from - 1
	local index = from
	while type(raw[index]) == "string" do
		table.insert(parts, raw[index])
		last = index
		index += 1
	end
	return table.concat(parts), last
end

function ArgWalk.validate(args: any, types: { [string]: any }?): string?
	if type(args) ~= "table" then
		return "Args must be a list"
	end
	local seen: { [string]: number } = {}
	local count = 0
	for index, def in args do
		count += 1
		if type(index) ~= "number" or index ~= count then
			return "Args must be a list"
		end
		if type(def) ~= "table" then
			return string.format("arg %d is not a table", index)
		end
		if type(def.Name) ~= "string" or def.Name == "" then
			return string.format("arg %d needs a Name", index)
		end
		if seen[def.Name] ~= nil then
			return string.format("arg %q is listed twice", def.Name)
		end
		if type(def.Type) ~= "string" then
			return string.format("arg %q needs a Type", def.Name)
		end
		if types ~= nil and types[def.Type] == nil then
			return string.format("arg %q has an unknown Type %q", def.Name, def.Type)
		end
		if def.Needs ~= nil and def.Needs ~= "Body" then
			return string.format("arg %q: Needs must be \"Body\"", def.Name)
		end
		if def.Options ~= nil and type(def.Options) ~= "table" then
			return string.format("arg %q: Options must be a table", def.Name)
		end
		if def.When ~= nil then
			if not validWhen(def.When) then
				return string.format("arg %q: When needs { Arg = name, Is = { values } }", def.Name)
			end
			if seen[def.When.Arg] == nil then
				return string.format("arg %q: When.Arg %q is not an earlier arg", def.Name, def.When.Arg)
			end
		end
		if type(def.Options) == "table" and def.Options.Span == true then
			if def.Type ~= "Text" then
				return string.format("arg %q: only Text args can Span", def.Name)
			end
			if args[index + 1] ~= nil then
				return string.format("arg %q: a Span arg must be the last arg", def.Name)
			end
		end
		seen[def.Name] = index
	end
	if count > AdminProtocol.MaxArgs then
		return string.format("%d args; the DebugCommand remote carries at most %d", count, AdminProtocol.MaxArgs)
	end
	return nil
end

return table.freeze(ArgWalk)
