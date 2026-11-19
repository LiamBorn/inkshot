--!strict
--[[
	DataService/RobloxDataStore — thin adapter over DataStoreService with the same shape as
	MockDataStore (GetAsync / UpdateAsync / GetRequestBudget). Every call yields and may raise; the
	ProfileManager wraps them in retries with backoff and budget checks.

	Budgets use the modern request types (StandardRead / StandardWrite; UpdateAsync consumes one read
	and, when it writes, one write), falling back to the legacy values on older engines. UpdateAsync
	associates the owner's UserId with the key (GDPR erasure tooling relies on it).
	Owner: Chat 20.
]]

local DataStoreService = game:GetService("DataStoreService")

local RequestMeter = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RequestMeter) -- (audit 2026-11-13, rules + scale) "Budgets"

export type RequestKind = "Get" | "Update"

local RobloxDataStore = {}
RobloxDataStore.__index = RobloxDataStore

type RobloxDataStoreFields = {
	Name: string,
	Kind: "DataStore",
	_store: DataStore,
}

export type RobloxDataStore = typeof(setmetatable({} :: RobloxDataStoreFields, RobloxDataStore))

local function requestType(name: string, legacy: Enum.DataStoreRequestType): Enum.DataStoreRequestType
	local ok, item = pcall(function()
		return (Enum.DataStoreRequestType :: any)[name]
	end)
	if ok and item ~= nil then
		return item
	end
	return legacy
end

local READ = requestType("StandardRead", Enum.DataStoreRequestType.GetAsync)
local WRITE = requestType("StandardWrite", Enum.DataStoreRequestType.SetIncrementAsync)

-- Raises when DataStores are unavailable (e.g. an unpublished place).
function RobloxDataStore.new(name: string): RobloxDataStore
	local self: RobloxDataStoreFields = {
		Name = name,
		Kind = "DataStore",
		_store = DataStoreService:GetDataStore(name),
	}
	return setmetatable(self, RobloxDataStore)
end

function RobloxDataStore.GetAsync(self: RobloxDataStore, key: string): any
	RequestMeter.count("DataStore.Read") -- (audit 2026-11-13, rules + scale)
	return (self._store:GetAsync(key))
end

-- `userIds` (optional) are associated with the key on every write.
function RobloxDataStore.UpdateAsync(self: RobloxDataStore, key: string, transform: (any) -> any, userIds: { number }?): any
	RequestMeter.count("DataStore.Read") -- (audit 2026-11-13, rules + scale) one read + one write
	RequestMeter.count("DataStore.Write")
	return (self._store:UpdateAsync(key, function(current: any): ...any
		local result = transform(current)
		if result == nil then
			return nil
		end
		return result, userIds
	end))
end

function RobloxDataStore.GetRequestBudget(_self: RobloxDataStore, kind: RequestKind): number
	local read = DataStoreService:GetRequestBudgetForRequestType(READ)
	if kind == "Get" then
		return read
	end
	return math.min(read, DataStoreService:GetRequestBudgetForRequestType(WRITE))
end

return RobloxDataStore
