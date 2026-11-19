--!strict
--[[
	MockMemoryStore — an in-memory stand-in for MemoryStoreService sorted maps, API compatible with
	the subset the social services use: GetSortedMap(name) -> map with GetAsync, SetAsync,
	UpdateAsync, RemoveAsync, GetRangeAsync, GetSizeAsync.

	Used in Studio (QueueConfig.Deployment.UseMocksInStudio) and by specs. It mirrors the real
	service's contract closely enough to catch mistakes: keys are 1..128 characters, expirations are
	1..3,888,000 s and enforced, values are deep-copied (JSON-like data only), UpdateAsync cancels
	when the transform returns nil, ranges are ordered by sort key then key ((matchmaking 2026-10-20) and honour the
	exclusive { key?, sortKey? } bounds like the real service: a lobby server reads all its tickets in one call).
	`SetFailureHook` makes
	chosen calls throw (throttling / outage tests). Two "servers" sharing one mock behave like two
	servers sharing one MemoryStore.
	Owner: Chat 21.
]]

export type RangeItem = { key: string, value: any, sortKey: any }

export type MockSortedMap = {
	GetAsync: (self: MockSortedMap, key: string) -> (any, any),
	SetAsync: (self: MockSortedMap, key: string, value: any, expiration: number, sortKey: any?) -> boolean,
	UpdateAsync: (self: MockSortedMap, key: string, transform: (any, any) -> (any, any), expiration: number) -> any,
	RemoveAsync: (self: MockSortedMap, key: string) -> (),
	GetRangeAsync: (self: MockSortedMap, direction: Enum.SortDirection, count: number, lower: any?, upper: any?) -> { RangeItem },
	GetSizeAsync: (self: MockSortedMap) -> number,
}

export type FailureHook = (operation: string, mapName: string, key: string?) -> string?

export type MockStore = {
	GetSortedMap: (self: MockStore, name: string) -> MockSortedMap,
	SetFailureHook: (self: MockStore, hook: FailureHook?) -> (),
	GetCallCount: (self: MockStore) -> number,
}

type Item = { Value: any, SortKey: any, ExpiresAt: number }

local MAX_KEY_LENGTH = 128
local MAX_EXPIRATION = 3888000
local MAX_RANGE = 200

local MockMemoryStore = {}

local function deepCopy(value: any, depth: number): any
	if depth > 32 then
		error("MockMemoryStore: value nested too deeply", 0)
	end
	local kind = type(value)
	if kind == "table" then
		-- Like the real (JSON) serialisation: a table is either an array with keys 1..n or a
		-- dictionary with string keys. Sparse numeric keys (e.g. UserId -> TeamId) are rejected.
		local copy = {}
		local count, numeric, text = 0, 0, 0
		for key, child in value do
			count += 1
			if type(key) == "number" then
				numeric += 1
			elseif type(key) == "string" then
				text += 1
			else
				error("MockMemoryStore: table keys must be strings or array indices", 0)
			end
			copy[key] = deepCopy(child, depth + 1)
		end
		if numeric > 0 and (text > 0 or #value ~= count) then
			error("MockMemoryStore: tables must be arrays (1..n) or string-keyed dictionaries", 0)
		end
		return copy
	elseif kind == "string" or kind == "number" or kind == "boolean" or kind == "nil" then
		return value
	end
	error("MockMemoryStore: value of type " .. typeof(value) .. " cannot be stored", 0)
end

local function checkKey(key: any)
	if type(key) ~= "string" or #key == 0 or #key > MAX_KEY_LENGTH then
		error("MockMemoryStore: key must be a string of 1.." .. MAX_KEY_LENGTH .. " characters", 0)
	end
end

local function checkExpiration(expiration: any)
	if type(expiration) ~= "number" or expiration <= 0 or expiration > MAX_EXPIRATION then
		error("MockMemoryStore: expiration must be in (0, " .. MAX_EXPIRATION .. "]", 0)
	end
end

local function checkSortKey(sortKey: any)
	if sortKey ~= nil and type(sortKey) ~= "number" and type(sortKey) ~= "string" then
		error("MockMemoryStore: sortKey must be a number or a string", 0)
	end
end

-- nil sort keys first, then numbers, then strings; ties by key.
local function sortRank(sortKey: any): number
	if sortKey == nil then
		return 0
	elseif type(sortKey) == "number" then
		return 1
	end
	return 2
end

local function lessThan(a: RangeItem, b: RangeItem): boolean
	local rankA, rankB = sortRank(a.sortKey), sortRank(b.sortKey)
	if rankA ~= rankB then
		return rankA < rankB
	end
	if a.sortKey ~= b.sortKey and a.sortKey ~= nil then
		return a.sortKey < b.sortKey
	end
	return a.key < b.key
end

function MockMemoryStore.new(now: (() -> number)?): MockStore
	local clock: () -> number = now or os.clock
	local maps: { [string]: MockSortedMap } = {}
	local failureHook: FailureHook? = nil
	local calls = 0
	local store = {}

	local function gate(operation: string, mapName: string, key: string?)
		calls += 1
		local hook = failureHook
		if hook then
			local message = hook(operation, mapName, key)
			if message ~= nil then
				error(message, 0)
			end
		end
	end

	local function newMap(name: string): MockSortedMap
		local items: { [string]: Item } = {}
		local map = {}

		local function live(key: string): Item?
			local item = items[key]
			if item and item.ExpiresAt <= clock() then
				items[key] = nil
				return nil
			end
			return item
		end

		function map.GetAsync(_self: MockSortedMap, key: string): (any, any)
			checkKey(key)
			gate("GetAsync", name, key)
			local item = live(key)
			if item == nil then
				return nil, nil
			end
			return deepCopy(item.Value, 0), item.SortKey
		end

		function map.SetAsync(_self: MockSortedMap, key: string, value: any, expiration: number, sortKey: any?): boolean
			checkKey(key)
			checkExpiration(expiration)
			checkSortKey(sortKey)
			if value == nil then
				error("MockMemoryStore: SetAsync value cannot be nil", 0)
			end
			gate("SetAsync", name, key)
			local isNew = live(key) == nil
			items[key] = { Value = deepCopy(value, 0), SortKey = sortKey, ExpiresAt = clock() + expiration }
			return isNew
		end

		function map.UpdateAsync(_self: MockSortedMap, key: string, transform: (any, any) -> (any, any), expiration: number): any
			checkKey(key)
			checkExpiration(expiration)
			if type(transform) ~= "function" then
				error("MockMemoryStore: UpdateAsync expects a transform function", 0)
			end
			gate("UpdateAsync", name, key)
			local item = live(key)
			local currentValue = if item then deepCopy(item.Value, 0) else nil
			local currentSortKey = if item then item.SortKey else nil
			local newValue, newSortKey = transform(currentValue, currentSortKey)
			if newValue == nil then
				return nil -- cancelled
			end
			checkSortKey(newSortKey)
			items[key] = { Value = deepCopy(newValue, 0), SortKey = newSortKey, ExpiresAt = clock() + expiration }
			return deepCopy(newValue, 0)
		end

		function map.RemoveAsync(_self: MockSortedMap, key: string)
			checkKey(key)
			gate("RemoveAsync", name, key)
			items[key] = nil
		end

		function map.GetRangeAsync(
			_self: MockSortedMap,
			direction: Enum.SortDirection,
			count: number,
			lower: any?,
			upper: any?
		): { RangeItem }
			if type(count) ~= "number" or count < 1 or count > MAX_RANGE or count % 1 ~= 0 then
				error("MockMemoryStore: GetRangeAsync count must be an integer in 1.." .. MAX_RANGE, 0)
			end
			if (lower ~= nil and type(lower) ~= "table") or (upper ~= nil and type(upper) ~= "table") then
				error("MockMemoryStore: GetRangeAsync bounds must be { key?, sortKey? } tables", 0)
			end
			gate("GetRangeAsync", name, nil)
			-- (matchmaking 2026-10-20) exclusive bounds, ordered like the items (sort key, then key)
			local lowerItem: RangeItem? = if lower ~= nil
				then { key = if type(lower.key) == "string" then lower.key else "", value = nil, sortKey = lower.sortKey }
				else nil
			local upperItem: RangeItem? = if upper ~= nil
				then {
					key = if type(upper.key) == "string" then upper.key else string.rep("\255", MAX_KEY_LENGTH),
					value = nil,
					sortKey = upper.sortKey,
				}
				else nil
			local list: { RangeItem } = {}
			for key in items do
				local item = live(key)
				if item then
					local entry: RangeItem = { key = key, value = deepCopy(item.Value, 0), sortKey = item.SortKey }
					local above = lowerItem == nil or lessThan(lowerItem, entry)
					local below = upperItem == nil or lessThan(entry, upperItem)
					if above and below then
						table.insert(list, entry)
					end
				end
			end
			table.sort(list, lessThan)
			if direction == Enum.SortDirection.Descending then
				local reversed: { RangeItem } = {}
				for index = #list, 1, -1 do
					table.insert(reversed, list[index])
				end
				list = reversed
			end
			while #list > count do
				table.remove(list)
			end
			return list
		end

		function map.GetSizeAsync(_self: MockSortedMap): number
			gate("GetSizeAsync", name, nil)
			local size = 0
			for key in items do
				if live(key) then
					size += 1
				end
			end
			return size
		end

		return map :: any
	end

	function store.GetSortedMap(_self: MockStore, name: string): MockSortedMap
		assert(type(name) == "string" and #name > 0, "MockMemoryStore: map name required")
		local map = maps[name]
		if map == nil then
			map = newMap(name)
			maps[name] = map
		end
		return map
	end

	function store.SetFailureHook(_self: MockStore, hook: FailureHook?)
		failureHook = hook
	end

	function store.GetCallCount(_self: MockStore): number
		return calls
	end

	return store :: any
end

local sharedStore: MockStore? = nil

-- One mock per server session so every social service shares the same fake "cloud" in Studio.
function MockMemoryStore.shared(): MockStore
	local store = sharedStore
	if store == nil then
		store = MockMemoryStore.new(function(): number
			return workspace:GetServerTimeNow()
		end)
		sharedStore = store
	end
	return store :: MockStore
end

return MockMemoryStore
