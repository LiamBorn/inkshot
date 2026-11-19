--!strict
--[[
	TableUtil — table helpers.

	Owner: Chat 01. Contract: Documentation/CONTRACTS.md §2 (TableUtil).

	* copy: shallow copy (same metatable, never frozen even if the source is).
	* deepCopy: copies every nested table reached through values (keys are shared); cycles and
	  shared sub-tables keep their shape; metatables are kept; copies are never frozen.
	* keys: array of the keys (order unspecified). count: number of entries (not #t).
	* shuffle: a NEW array with the elements in a random order drawn from `rng` (a Random, so it is
	  deterministic for a seed); the input is not modified.
	Every function raises (at the caller) when given something that is not a table.
]]

local TableUtil = {}

local function notATable(fnName: string, value: any): string
	return string.format("TableUtil.%s: expected a table (got %s)", fnName, typeof(value))
end

function TableUtil.copy<T>(source: T): T
	if type(source) ~= "table" then
		error(notATable("copy", source), 2)
	end
	return table.clone(source :: any) :: any
end

local function deepCopyInto(source: { [any]: any }, seen: { [any]: any }): { [any]: any }
	local existing = seen[source]
	if existing ~= nil then
		return existing
	end
	local result = {}
	seen[source] = result
	for key, value in source do
		result[key] = if type(value) == "table" then deepCopyInto(value, seen) else value
	end
	local metatable = getmetatable(source :: any)
	if type(metatable) == "table" then
		setmetatable(result, metatable)
	end
	return result
end

function TableUtil.deepCopy<T>(source: T): T
	if type(source) ~= "table" then
		error(notATable("deepCopy", source), 2)
	end
	return deepCopyInto(source :: any, {}) :: any
end

function TableUtil.keys<K, V>(source: { [K]: V }): { K }
	if type(source) ~= "table" then
		error(notATable("keys", source), 2)
	end
	local result = {}
	for key in source do
		table.insert(result, key)
	end
	return result
end

function TableUtil.count(source: { [any]: any }): number
	if type(source) ~= "table" then
		error(notATable("count", source), 2)
	end
	local total = 0
	for _ in source do
		total += 1
	end
	return total
end

function TableUtil.shuffle<T>(list: { T }, rng: Random): { T }
	if type(list) ~= "table" then
		error(notATable("shuffle", list), 2)
	end
	if typeof(rng) ~= "Random" then
		error(string.format("TableUtil.shuffle: rng must be a Random (got %s)", typeof(rng)), 2)
	end
	local result = table.clone(list)
	for index = #result, 2, -1 do
		local swap = rng:NextInteger(1, index)
		result[index], result[swap] = result[swap], result[index]
	end
	return result
end

return TableUtil
