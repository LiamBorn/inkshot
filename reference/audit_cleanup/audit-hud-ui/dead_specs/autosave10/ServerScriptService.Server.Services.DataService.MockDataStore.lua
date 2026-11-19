--!strict
--[[
	DataService/MockDataStore — in-memory stand-in for a GlobalDataStore, used automatically in Studio
	when DataStore access is unavailable, and by the specs.

	Behaves like the real store where it matters: values are copied on every read and write (no shared
	references), only DataStore-storable data is accepted (errors use Roblox's "104:" code), the
	UpdateAsync transform receives the stored value and a nil return cancels the write. Fault
	injection for tests: FailNext, SetBudget, SetLatency. Data lives only as long as this object.
	Owner: Chat 20.
]]

local HttpService = game:GetService("HttpService")

local Util = require(script.Parent.Util)

local MAX_VALUE_BYTES = 4194304 -- DataStore limit per key (4 MB)

export type RequestKind = "Get" | "Update"

local MockDataStore = {}
MockDataStore.__index = MockDataStore

type MockDataStoreFields = {
	Name: string,
	Kind: "Mock",
	_data: { [string]: any },
	_userIds: { [string]: { number } },
	_failures: { string },
	_budget: number,
	_latency: number,
	_calls: number,
	_writes: number,
}

export type MockDataStore = typeof(setmetatable({} :: MockDataStoreFields, MockDataStore))

function MockDataStore.new(name: string?): MockDataStore
	local self: MockDataStoreFields = {
		Name = name or "Mock",
		Kind = "Mock",
		_data = {},
		_userIds = {},
		_failures = {},
		_budget = math.huge,
		_latency = 0,
		_calls = 0,
		_writes = 0,
	}
	return setmetatable(self, MockDataStore)
end

local function storedCopy(value: any): any
	local ok, why = Util.checkStorable(value)
	if not ok then
		error("104: Cannot store value in data store (" .. tostring(why) .. ")", 0)
	end
	local copy = Util.deepCopy(value)
	if type(copy) == "table" and #HttpService:JSONEncode(copy) > MAX_VALUE_BYTES then
		error("105: Serialized value exceeds 4MB limit.", 0)
	end
	return copy
end

function MockDataStore._beginRequest(self: MockDataStore)
	self._calls += 1
	if self._latency > 0 then
		task.wait(self._latency)
	end
	local failure = table.remove(self._failures, 1)
	if failure ~= nil then
		error(failure, 0)
	end
end

function MockDataStore.GetAsync(self: MockDataStore, key: string): any
	self:_beginRequest()
	return Util.deepCopy(self._data[key])
end

--[[
	Calls transform(currentValueCopy). A nil result cancels the write and returns nil; otherwise the
	result is validated, stored and a copy returned. Errors raised by transform propagate.
	`userIds` are recorded per key like DataStoreKeyInfo:GetUserIds().
]]
function MockDataStore.UpdateAsync(self: MockDataStore, key: string, transform: (any) -> any, userIds: { number }?): any
	self:_beginRequest()
	local result = transform(Util.deepCopy(self._data[key]))
	if result == nil then
		return nil
	end
	local copy = storedCopy(result)
	self._data[key] = copy
	self._userIds[key] = if userIds then table.clone(userIds) else {}
	self._writes += 1
	return Util.deepCopy(copy)
end

-- The UserIds associated with a key by its last write.
function MockDataStore.GetUserIds(self: MockDataStore, key: string): { number }
	return table.clone(self._userIds[key] or {})
end

function MockDataStore.GetRequestBudget(self: MockDataStore, _kind: RequestKind): number
	return self._budget
end

-- Test helpers -------------------------------------------------------------------------------

-- The next `count` requests raise `message` (default a retryable 503-style error).
function MockDataStore.FailNext(self: MockDataStore, count: number, message: string?)
	for _ = 1, count do
		table.insert(self._failures, message or "503: DataStore service unavailable (mock)")
	end
end

function MockDataStore.SetBudget(self: MockDataStore, budget: number)
	self._budget = budget
end

function MockDataStore.SetLatency(self: MockDataStore, seconds: number)
	self._latency = seconds
end

-- Direct write that bypasses budgets and failures (fixtures).
function MockDataStore.Seed(self: MockDataStore, key: string, value: any)
	self._data[key] = storedCopy(value)
end

function MockDataStore.Peek(self: MockDataStore, key: string): any
	return Util.deepCopy(self._data[key])
end

function MockDataStore.GetStats(self: MockDataStore): { Calls: number, Writes: number }
	return { Calls = self._calls, Writes = self._writes }
end

return MockDataStore
