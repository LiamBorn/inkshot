--!strict
--[[
	CodeRegistry — which custom lobby codes are in use.

	* Local (phase 1): codes are unique within this server; everything is synchronous.
	* MemoryStore (phase 2): codes must be unique across every lobby server. Reserve() still claims
	  the code locally (synchronously, so CreateCustomLobby never yields); ConfirmAsync() then claims
	  it in the shared "LobbyCodes" map with an UpdateAsync that only succeeds when the code is free
	  or already ours. On a (rare) global collision the caller renames the lobby. LookupAsync lets
	  another server find which server hosts a code (future cross-server joins).
	Owner: Chat 21.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Utilities.Log)

export type CodeHost = { JobId: string, PlaceId: number }
-- (audit 2026-11-13, Lows: server_match#36) what a claim of a code in the shared map came to (ClaimAsync)
export type ClaimOutcome = "Claimed" | "Taken" | "Error"

export type CodeRegistry = {
	Kind: "Local" | "MemoryStore",
	IsTaken: (self: CodeRegistry, code: string) -> boolean,
	Reserve: (self: CodeRegistry, code: string) -> boolean,
	Release: (self: CodeRegistry, code: string) -> (),
	-- Yields for MemoryStore; true when the code is ours globally.
	ConfirmAsync: (self: CodeRegistry, code: string) -> boolean,
	-- (audit 2026-11-13, Lows: server_match#36) yields for MemoryStore: "Claimed" (ours), "Taken" (another server holds
	-- it: a collision) or "Error" (MemoryStore failed: no collision, nothing known). ConfirmAsync = ClaimAsync == "Claimed".
	ClaimAsync: (self: CodeRegistry, code: string) -> ClaimOutcome,
	ReleaseAsync: (self: CodeRegistry, code: string) -> (),
	LookupAsync: (self: CodeRegistry, code: string) -> CodeHost?,
}

export type MemoryStoreOptions = {
	Store: any,
	JobId: string,
	PlaceId: number,
	Ttl: number, -- seconds a reservation lives without refresh
	MapName: string?,
	Log: Log.Logger?,
}

local CodeRegistry = {}

-- (audit 2026-11-13, round 4: server_match#36) seconds a code's claim lives in the shared map unless claimed
-- again (it was 43200 = 12 h, set in MatchmakingService): a living lobby claims its code again every
-- CustomLobbyCore.CODE_REFRESH s (RefreshCodes, on MatchmakingService's tick) and a closing lobby or server
-- releases it, so the codes of a server that went away come free within this
CodeRegistry.CLAIM_TTL = 1200

function CodeRegistry.newLocal(): CodeRegistry
	local taken: { [string]: boolean } = {}
	local registry = { Kind = "Local" }

	function registry.IsTaken(_self: CodeRegistry, code: string): boolean
		return taken[code] == true
	end

	function registry.Reserve(_self: CodeRegistry, code: string): boolean
		if taken[code] then
			return false
		end
		taken[code] = true
		return true
	end

	function registry.Release(_self: CodeRegistry, code: string)
		taken[code] = nil
	end

	function registry.ConfirmAsync(_self: CodeRegistry, code: string): boolean
		return taken[code] == true
	end

	-- (audit 2026-11-13, Lows: server_match#36) this server is the whole registry: never an error
	function registry.ClaimAsync(_self: CodeRegistry, code: string): ClaimOutcome
		if taken[code] == true then
			return "Claimed"
		end
		return "Taken"
	end

	function registry.ReleaseAsync(self: CodeRegistry, code: string)
		registry.Release(self, code)
	end

	function registry.LookupAsync(_self: CodeRegistry, _code: string): CodeHost?
		return nil
	end

	return registry :: any
end

function CodeRegistry.newMemoryStore(options: MemoryStoreOptions): CodeRegistry
	assert(type(options) == "table" and options.Store ~= nil, "CodeRegistry.newMemoryStore: Store required")
	local localRegistry = CodeRegistry.newLocal()
	local log = options.Log or Log.new("CodeRegistry")
	local mapName = options.MapName or "Inkwave_LobbyCodes"
	local registry = { Kind = "MemoryStore" }

	local function map(): any
		return options.Store:GetSortedMap(mapName)
	end

	function registry.IsTaken(_self: CodeRegistry, code: string): boolean
		return localRegistry:IsTaken(code)
	end

	function registry.Reserve(_self: CodeRegistry, code: string): boolean
		return localRegistry:Reserve(code)
	end

	function registry.Release(_self: CodeRegistry, code: string)
		localRegistry:Release(code)
	end

	-- (audit 2026-11-13, Lows: server_match#36) three outcomes: a failed MemoryStore call is an "Error" (logged as one),
	-- never a collision ("Taken": another server holds the code, and the caller renames the lobby)
	function registry.ClaimAsync(_self: CodeRegistry, code: string): ClaimOutcome
		local ok, result = pcall(function()
			return map():UpdateAsync(code, function(value: any): any
				if type(value) == "table" and value.JobId ~= options.JobId then
					return nil -- another server owns it
				end
				return { JobId = options.JobId, PlaceId = options.PlaceId }
			end, options.Ttl)
		end)
		if not ok then
			log:Warn("lobby code %s could not be confirmed (a MemoryStore error, not a collision): %s", code, tostring(result))
			return "Error"
		end
		if type(result) == "table" and result.JobId == options.JobId then
			return "Claimed"
		end
		return "Taken"
	end

	-- (audit 2026-11-13, Lows: server_match#36) true only when the claim is ours: an error still confirms nothing
	function registry.ConfirmAsync(self: CodeRegistry, code: string): boolean
		return registry.ClaimAsync(self, code) == "Claimed"
	end

	function registry.ReleaseAsync(_self: CodeRegistry, code: string)
		localRegistry:Release(code)
		local ok, err = pcall(function()
			local value = map():GetAsync(code)
			if type(value) == "table" and value.JobId == options.JobId then
				map():RemoveAsync(code)
			end
		end)
		if not ok then
			log:Warn("lobby code %s could not be released: %s", code, tostring(err))
		end
	end

	function registry.LookupAsync(_self: CodeRegistry, code: string): CodeHost?
		local ok, value = pcall(function()
			return map():GetAsync(code)
		end)
		if ok and type(value) == "table" and type(value.JobId) == "string" and type(value.PlaceId) == "number" then
			return { JobId = value.JobId, PlaceId = value.PlaceId }
		end
		return nil
	end

	return registry :: any
end

return CodeRegistry
