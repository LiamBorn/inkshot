--!strict
--[[
	RateLimiter — token bucket per key (player, combatant id, message name, ...).

	Owner: Chat 01. Contract: Documentation/CONTRACTS.md §2 (RateLimiter).

		local limiter = RateLimiter.new(5, 2) -- burst of 5, refills 2 tokens per second
		if not limiter:Consume(player) then
			return -- over the limit: reject (and report)
		end

	* Each key starts with a full bucket of `burst` tokens. Tokens refill continuously at
	  `perSecond` (os.clock based) and never exceed `burst`. Consume(key, cost) spends `cost`
	  (default 1) only if the bucket holds at least that much; otherwise nothing is spent.
	* A tiny tolerance absorbs floating-point drift of accumulated refills, so N seconds at R/s
	  always buys N*R tokens.
	* Buckets live until Reset(key)/Clear(): owners reset per-player keys on PlayerRemoving.
	* The optional `clock` (seconds, monotonic) exists for deterministic tests. If it ever goes
	  backwards no tokens are added until it passes its previous value again.
]]

export type RateLimiter = {
	Burst: number,
	PerSecond: number,
	Consume: (self: RateLimiter, key: any, cost: number?) -> boolean,
	GetTokens: (self: RateLimiter, key: any) -> number,
	Reset: (self: RateLimiter, key: any) -> (),
	Clear: (self: RateLimiter) -> (),
}

type Bucket = { Tokens: number, Updated: number }

type LimiterState = {
	Burst: number,
	PerSecond: number,
	_clock: () -> number,
	_buckets: { [any]: Bucket },
}

-- Absorbs rounding in elapsed * rate so exact refill boundaries are honoured.
local TOLERANCE = 1e-9

local RateLimiter = {}

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- Tokens the bucket holds at `now`, without mutating it.
local function tokensAt(state: LimiterState, bucket: Bucket, now: number): number
	local elapsed = now - bucket.Updated
	if elapsed > 0 then
		return math.min(state.Burst, bucket.Tokens + elapsed * state.PerSecond)
	end
	return bucket.Tokens
end

local Methods = {}
Methods.__index = Methods

--[[
	Spends `cost` tokens (default 1) from `key`'s bucket. Returns false (spending nothing) when the
	bucket holds fewer than `cost` tokens.
]]
function Methods.Consume(self: LimiterState, key: any, cost: number?): boolean
	if key == nil then
		error("RateLimiter:Consume: key must not be nil", 2)
	end
	local amount = if cost == nil then 1 else cost
	if not isFinite(amount) or amount < 0 then
		error(string.format("RateLimiter:Consume: cost must be a finite number >= 0 (got %s)", tostring(cost)), 2)
	end
	local now = self._clock()
	local bucket = self._buckets[key]
	if bucket == nil then
		bucket = { Tokens = self.Burst, Updated = now }
		self._buckets[key] = bucket
	else
		bucket.Tokens = tokensAt(self, bucket, now)
		bucket.Updated = math.max(bucket.Updated, now)
	end
	if bucket.Tokens + TOLERANCE >= amount then
		bucket.Tokens = math.max(0, bucket.Tokens - amount)
		return true
	end
	return false
end

-- Tokens currently available for `key` (a fresh key has `Burst`). Does not spend anything.
function Methods.GetTokens(self: LimiterState, key: any): number
	local bucket = self._buckets[key]
	if bucket == nil then
		return self.Burst
	end
	return tokensAt(self, bucket, self._clock())
end

-- Forgets `key`: its next Consume starts from a full bucket.
function Methods.Reset(self: LimiterState, key: any)
	self._buckets[key] = nil
end

-- Forgets every key.
function Methods.Clear(self: LimiterState)
	table.clear(self._buckets)
end

--[[
	burst: bucket capacity (> 0). perSecond: refill rate (>= 0; 0 = a fixed budget).
	clock: optional time source in seconds (default os.clock), for tests.
]]
function RateLimiter.new(burst: number, perSecond: number, clock: (() -> number)?): RateLimiter
	if not isFinite(burst) or burst <= 0 then
		error(string.format("RateLimiter.new: burst must be a finite number > 0 (got %s)", tostring(burst)), 2)
	end
	if not isFinite(perSecond) or perSecond < 0 then
		error(string.format("RateLimiter.new: perSecond must be a finite number >= 0 (got %s)", tostring(perSecond)), 2)
	end
	if clock ~= nil and type(clock) ~= "function" then
		error("RateLimiter.new: clock must be a function or nil", 2)
	end
	local state: LimiterState = {
		Burst = burst,
		PerSecond = perSecond,
		_clock = clock or os.clock,
		_buckets = {},
	}
	return setmetatable(state :: any, Methods) :: any
end

return RateLimiter
