--!strict
--[[
	FireValidator — the per-combatant request bookkeeping behind WeaponService's checks (pure: the
	caller passes the clock, so specs drive it deterministically).

	Sequence (NETWORK §2.7): per stream ("Fire", "Action", "Dodge") Seq must strictly increase and
	jump by at most NetworkConfig.MaxSequenceJump. `contiguous` = Seq == last + 1: an honest client
	never skips, so only contiguous shots get the predictable spread seed (see WeaponService).
	Clock: |ClientTime - now| <= MaxClientTimeSkew and ClientTime <= now + Validation.MaxFutureSkew.
	Rate, two independent limits (both must pass):
	  * spacing — ClientTime >= previous accepted ClientTime + interval - IntervalTolerance
	    (bounds the long-run rate together with the future-skew bound);
	  * arrival budget — a token bucket in seconds refilled by the SERVER clock, capacity
	    interval * (1 + BurstShots), each shot costs one interval (bounds bursts of requests that
	    claim old ClientTimes).
	View delay (lag compensation) = clamp(now - ClientTime + InterpolationDelay, 0, MaxLagCompensation).
	Chat 24B (security, SECURITY.md §4): CheckRate says "FireRate" for a spacing violation (hard
	evidence) and "FireBurst" for an arrival-budget overflow (network bunching, W5); Anchor bounds a
	client time anchor by the measured latency: max(ClientTime, now - allowance) (W2 / W7 / W8).
	Owner: Chat 07.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

export type Stream = "Fire" | "Action" | "Dodge" | "Switch" | "Reload" -- wave H (Chat 32): Switch, Reload

export type Entry = {
	LastSeq: { [string]: number },
	LastShotTime: number?, -- ClientTime of the last accepted shot
	Budget: number, -- seconds of fire credit
	BudgetTime: number?, -- server time the budget was last updated
}

export type Limits = {
	MaxClientTimeSkew: number,
	MaxFutureSkew: number,
	MaxSequenceJump: number,
	IntervalTolerance: number,
	BurstShots: number,
	MaxLagCompensation: number,
	InterpolationDelay: number,
}

local VALIDATION = WeaponConfig.Framework.Validation

local DEFAULT_LIMITS: Limits = {
	MaxClientTimeSkew = NetworkConfig.MaxClientTimeSkew,
	MaxFutureSkew = VALIDATION.MaxFutureSkew,
	MaxSequenceJump = NetworkConfig.MaxSequenceJump,
	IntervalTolerance = VALIDATION.IntervalTolerance,
	BurstShots = VALIDATION.BurstShots,
	MaxLagCompensation = NetworkConfig.MaxLagCompensation,
	InterpolationDelay = VALIDATION.InterpolationDelay,
}

local FireValidator = {}

FireValidator.DefaultLimits = table.freeze(table.clone(DEFAULT_LIMITS))

function FireValidator.newEntry(): Entry
	return { LastSeq = {}, LastShotTime = nil, Budget = 0, BudgetTime = nil }
end

--[[
	Checks and COMMITS a sequence number. Returns (ok, reason?, contiguous).
	Reasons: "Duplicate" (seq <= last) or "SequenceJump".
]]
function FireValidator.CheckSequence(entry: Entry, stream: Stream, seq: number, limits: Limits?): (boolean, string?, boolean)
	local bounds = limits or DEFAULT_LIMITS
	local last = entry.LastSeq[stream] or 0
	if seq <= last then
		return false, "Duplicate", false
	end
	if seq - last > bounds.MaxSequenceJump then
		return false, "SequenceJump", false
	end
	entry.LastSeq[stream] = seq
	return true, nil, seq == last + 1
end

function FireValidator.CheckClock(clientTime: number, now: number, limits: Limits?): (boolean, string?)
	local bounds = limits or DEFAULT_LIMITS
	if clientTime ~= clientTime or math.abs(clientTime - now) > bounds.MaxClientTimeSkew then
		return false, "ClockSkew"
	end
	if clientTime > now + bounds.MaxFutureSkew then
		return false, "ClockSkew"
	end
	return true, nil
end

local function refilledBudget(entry: Entry, now: number, interval: number, bounds: Limits): number
	local capacity = interval * (1 + bounds.BurstShots)
	local since = entry.BudgetTime
	if since == nil then
		return capacity
	end
	return math.min(capacity, entry.Budget + math.max(0, now - since))
end

--[[
	Rate check for a shot at `clientTime` arriving at `now` (nothing is committed). Reasons: "FireRate"
	(closer than one interval to the previous shot's ClientTime) and "FireBurst" (Chat 24B, W5: more
	shots arrived back to back than the arrival budget holds; network bunching after a stall).
]]
function FireValidator.CheckRate(entry: Entry, clientTime: number, now: number, interval: number, limits: Limits?): (boolean, string?)
	local bounds = limits or DEFAULT_LIMITS
	local last = entry.LastShotTime
	if last ~= nil and clientTime < last + interval - bounds.IntervalTolerance then
		return false, "FireRate"
	end
	if refilledBudget(entry, now, interval, bounds) < interval - bounds.IntervalTolerance then
		return false, "FireBurst"
	end
	return true, nil
end

--[[
	Chat 24B (W2 / W7 / W8): how long before its arrival a request may claim to have happened: the
	measured one-way latency plus `slack`, at most `cap`.
]]
function FireValidator.Allowance(oneWayLatency: number, slack: number, cap: number): number
	local latency = if oneWayLatency == oneWayLatency and oneWayLatency > 0 then oneWayLatency else 0
	return math.clamp(latency + slack, 0, cap)
end

-- Chat 24B: a client time anchor moved up to `now - allowance` when it claims to be older.
function FireValidator.Anchor(clientTime: number, now: number, allowance: number): number
	return math.max(clientTime, now - allowance)
end

function FireValidator.CommitShot(entry: Entry, clientTime: number, now: number, interval: number, limits: Limits?)
	local bounds = limits or DEFAULT_LIMITS
	entry.Budget = refilledBudget(entry, now, interval, bounds) - interval
	entry.BudgetTime = now
	entry.LastShotTime = clientTime
end

-- Forget rate state (the sequences are kept: a client never restarts its Seq within a session).
function FireValidator.ResetRate(entry: Entry)
	entry.LastShotTime = nil
	entry.Budget = 0
	entry.BudgetTime = nil
end

function FireValidator.ViewDelay(clientTime: number, now: number, limits: Limits?): number
	local bounds = limits or DEFAULT_LIMITS
	return math.clamp(now - clientTime + bounds.InterpolationDelay, 0, bounds.MaxLagCompensation)
end

return table.freeze(FireValidator)
