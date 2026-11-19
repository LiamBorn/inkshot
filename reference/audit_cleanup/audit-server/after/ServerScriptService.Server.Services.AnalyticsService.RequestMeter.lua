--!strict
--[[
	RequestMeter — (audit 2026-11-13, rules + scale "Budgets") this server's DataStore and MemoryStore requests in the last
	minute, read against Roblox's published limits by the admin command `budgets` (a load test reads it on each server).
	Counting only: no yields, no service requires (DataService/RobloxDataStore and PartyService/SocialKit/Deployment
	require it). MemoryStore: every sorted-map / queue / hash-map call counts 1 (Roblox bills request units by size, so
	this is a floor; its quota is experience-wide, so one server's count is its share). DataStore: GetAsync = 1 read,
	UpdateAsync = 1 read + 1 write. Limits (create.roblox.com, read 2026-11-13): DataStore per server per minute,
	Standard Read 60 + 40 x players and Standard Write 60 + 40 x players; MemoryStore per experience per minute
	1000 + 120 x concurrent users.
]]

local RequestMeter = {}

local WINDOW = 60 -- seconds

type Bucket = { Second: number, Count: number }

local buckets: { [string]: { [number]: Bucket } } = {}
local totals: { [string]: number } = {}

function RequestMeter.count(kind: string, n: number?)
	local add = n or 1
	local second = os.time()
	local ring = buckets[kind]
	if ring == nil then
		ring = {}
		buckets[kind] = ring
	end
	local slot = second % WINDOW
	local bucket = ring[slot]
	if bucket == nil or bucket.Second ~= second then
		bucket = { Second = second, Count = 0 }
		ring[slot] = bucket
	end
	bucket.Count += add
	totals[kind] = (totals[kind] or 0) + add
end

-- Requests of `kind` in the last minute.
function RequestMeter.perMinute(kind: string): number
	local second = os.time()
	local sum = 0
	for _, bucket in buckets[kind] or {} do
		if second - bucket.Second < WINDOW then
			sum += bucket.Count
		end
	end
	return sum
end

function RequestMeter.total(kind: string): number
	return totals[kind] or 0
end

-- Roblox's per-minute limits for `players` in this server (MemoryStore's counts every user in the experience: a floor).
function RequestMeter.limits(players: number): { [string]: number }
	return {
		["DataStore.Read"] = 60 + 40 * players,
		["DataStore.Write"] = 60 + 40 * players,
		MemoryStore = 1000 + 120 * players,
	}
end

-- The admin `budgets` lines (at most 8, each under 120 bytes).
function RequestMeter.report(players: number): { string }
	local limits = RequestMeter.limits(players)
	local lines = {}
	for _, kind in { "DataStore.Read", "DataStore.Write" } do
		table.insert(
			lines,
			string.format("%s: %d/min of %d per server (%d since start)", kind, RequestMeter.perMinute(kind), limits[kind], RequestMeter.total(kind))
		)
	end
	table.insert(
		lines,
		string.format("MemoryStore: %d/min here (%d since start); experience quota >= %d/min", RequestMeter.perMinute("MemoryStore"), RequestMeter.total("MemoryStore"), limits.MemoryStore)
	)
	return lines
end

local function counting(target: any, kind: string): any
	return setmetatable({}, {
		__index = function(_, key: any): any
			local value = target[key]
			if type(value) == "function" then
				return function(_self: any, ...: any): ...any
					RequestMeter.count(kind)
					return value(target, ...)
				end
			end
			return value
		end,
	})
end

local wrapped: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any

-- A MemoryStoreService (or the Studio mock) whose sorted maps, queues and hash maps count every call. Same methods.
function RequestMeter.wrapMemoryStore(store: any): any
	local existing = wrapped[store]
	if existing ~= nil then
		return existing
	end
	local wrapper = setmetatable({}, {
		__index = function(_, key: any): any
			local value = store[key]
			if type(value) ~= "function" then
				return value
			end
			if key == "GetSortedMap" or key == "GetQueue" or key == "GetHashMap" then
				return function(_self: any, ...: any): any
					return counting(value(store, ...), "MemoryStore")
				end
			end
			return function(_self: any, ...: any): ...any
				return value(store, ...)
			end
		end,
	})
	wrapped[store] = wrapper
	return wrapper
end

return table.freeze(RequestMeter)
