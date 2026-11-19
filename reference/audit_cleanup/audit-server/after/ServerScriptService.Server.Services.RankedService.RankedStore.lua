--!strict
--[[
	RankedStore — persistence of ranked records (one key per user) with DataStore request budgets,
	retries and a Studio-safe in-memory sandbox.

	* Writes are UpdateAsync transforms (RankedRecord functions): atomic per key, so a result can be
	  applied while the player is offline or on another server without overwriting anything, and a
	  MatchId is never applied twice (the transform checks RecentMatchIds).
	* Before every request the store waits until the request type's budget
	  (DataStoreService:GetRequestBudgetForRequestType) is above Storage.BudgetReserve, then retries
	  failures with exponential backoff (Storage.Attempts, Storage.RetryBaseDelay).
	* Studio uses the in-memory sandbox by default (Storage.StudioMode = "Mock"): nothing persists
	  between playtests and no live or Studio DataStore is touched. Keys carry Storage.KeyPrefix
	  (live) or Storage.StudioKeyPrefix (Studio), so Studio data can never collide with live data.
	All dependencies are injected so specs run on the mock. Owner: Chat 22.
	(audit 2026-11-13, decision 6) Kind "Profile" (RankedConfig.Storage.UseProfile): the backend is RankedService/RankedProfile's
	over the loaded profiles (DataService:Update; key = the UserId, KeyPrefix ""); no DataStore of its own.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

export type Kind = "Mock" | "DataStore" | "Profile" -- (audit 2026-11-13, decision 6) "Profile": RankedService/RankedProfile.newBackend
export type RequestKind = "Get" | "Update"

-- The subset of GlobalDataStore RankedStore uses (a real DataStore or the mock).
export type Backend = {
	GetAsync: (self: any, key: string) -> any,
	UpdateAsync: (self: any, key: string, transform: (old: any, keyInfo: any) -> (any, any)) -> any,
}

export type Deps = {
	Kind: Kind,
	Backend: Backend,
	KeyPrefix: string,
	Budget: ((kind: RequestKind) -> number)?, -- default: unlimited (mock)
	Sleep: ((seconds: number) -> ())?, -- default task.wait
	Attempts: number?,
	RetryBaseDelay: number?,
	BudgetReserve: number?,
	BudgetWait: number?,
	MaxBudgetWait: number?, -- give up waiting for budget after this long (default 30 s)
	Log: Log.Logger?,
}

local RankedStore = {}
RankedStore.__index = RankedStore

type StoreData = {
	Kind: Kind,
	_backend: Backend,
	_prefix: string,
	_budget: (kind: RequestKind) -> number,
	_sleep: (seconds: number) -> (),
	_attempts: number,
	_retryDelay: number,
	_reserve: number,
	_budgetWait: number,
	_maxBudgetWait: number,
	_log: Log.Logger,
	Requests: { [RequestKind]: number },
}

export type RankedStore = typeof(setmetatable({} :: StoreData, RankedStore))

local STORAGE = RankedConfig.Storage

------------------------------------------------------------------------------------------------
-- Mock backend (Studio sandbox and specs): copy semantics like a DataStore.
------------------------------------------------------------------------------------------------

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for key, item in value do
		out[key] = deepCopy(item)
	end
	return out
end

export type MockBackend = Backend & {
	Data: { [string]: any },
	FailNext: number, -- the next N requests error (specs)
	Calls: number,
}

function RankedStore.newMockBackend(): MockBackend
	local mock = {
		Data = {} :: { [string]: any },
		FailNext = 0,
		Calls = 0,
	}
	local function maybeFail(self: any)
		self.Calls += 1
		if self.FailNext > 0 then
			self.FailNext -= 1
			error("MockRankedStore: simulated failure", 0)
		end
	end
	function mock.GetAsync(self: any, key: string): any
		maybeFail(self)
		return deepCopy(self.Data[key])
	end
	function mock.UpdateAsync(self: any, key: string, transform: (any, any) -> (any, any)): any
		maybeFail(self)
		local result = transform(deepCopy(self.Data[key]), nil)
		if result == nil then
			return deepCopy(self.Data[key])
		end
		self.Data[key] = deepCopy(result)
		return deepCopy(result)
	end
	return (mock :: any) :: MockBackend
end

------------------------------------------------------------------------------------------------

function RankedStore.new(deps: Deps): RankedStore
	assert(type(deps) == "table", "RankedStore.new: deps required")
	assert(deps.Backend ~= nil, "RankedStore.new: deps.Backend required")
	assert(type(deps.KeyPrefix) == "string", "RankedStore.new: deps.KeyPrefix required")
	local self: StoreData = {
		Kind = deps.Kind,
		_backend = deps.Backend,
		_prefix = deps.KeyPrefix,
		_budget = deps.Budget or function(_kind: RequestKind): number
			return math.huge
		end,
		_sleep = deps.Sleep or function(seconds: number)
			task.wait(seconds)
		end,
		_attempts = deps.Attempts or STORAGE.Attempts,
		_retryDelay = deps.RetryBaseDelay or STORAGE.RetryBaseDelay,
		_reserve = deps.BudgetReserve or STORAGE.BudgetReserve,
		_budgetWait = deps.BudgetWait or STORAGE.BudgetWait,
		_maxBudgetWait = deps.MaxBudgetWait or 30,
		_log = deps.Log or Log.new("RankedStore"),
		Requests = { Get = 0, Update = 0 },
	}
	return setmetatable(self, RankedStore)
end

function RankedStore.KeyFor(self: RankedStore, userId: number): string
	return self._prefix .. tostring(userId)
end

-- Waits (yields) until `kind` has budget above the reserve. False when it never came.
function RankedStore._awaitBudget(self: RankedStore, kind: RequestKind): boolean
	local waited = 0
	while self._budget(kind) <= self._reserve do
		if waited >= self._maxBudgetWait then
			return false
		end
		self._sleep(self._budgetWait)
		waited += self._budgetWait
	end
	return true
end

function RankedStore._run(self: RankedStore, kind: RequestKind, label: string, call: () -> any): (boolean, any)
	local delay = self._retryDelay
	local lastError: any = "no attempt"
	for attempt = 1, self._attempts do
		if not self:_awaitBudget(kind) then
			return false, "BudgetExhausted"
		end
		self.Requests[kind] += 1
		local ok, result = pcall(call)
		if ok then
			return true, result
		end
		lastError = result
		self._log:Warn("%s failed (attempt %d/%d): %s", label, attempt, self._attempts, tostring(result))
		if attempt < self._attempts then
			self._sleep(delay)
			delay *= 2
		end
	end
	return false, lastError
end

-- The stored record table for `userId` (nil when the player never played ranked). Yields.
function RankedStore.LoadAsync(self: RankedStore, userId: number): (boolean, any)
	local key = self:KeyFor(userId)
	return self:_run("Get", "GetAsync " .. key, function(): any
		return self._backend:GetAsync(key)
	end)
end

--[[
	Atomically transforms the stored record: `transform(old)` returns the new table (or nil to
	cancel). It may run several times (DataStore conflicts) and must be pure. Yields.
	Returns (true, storedValue) or (false, error).
]]
function RankedStore.UpdateAsync(self: RankedStore, userId: number, transform: (old: any) -> any?): (boolean, any)
	local key = self:KeyFor(userId)
	return self:_run("Update", "UpdateAsync " .. key, function(): any
		return self._backend:UpdateAsync(key, function(old: any): (any, any)
			local new = transform(old)
			if new == nil then
				return nil, nil
			end
			return new, { userId }
		end)
	end)
end

return RankedStore
