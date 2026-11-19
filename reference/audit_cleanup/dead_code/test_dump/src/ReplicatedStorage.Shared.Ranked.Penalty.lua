--!strict
--[[
	Penalty — abandon penalties: an escalating ranked-queue lockout.

	Every abandon adds 1 to a "recent abandons" count that halves every Abandon.HalfLifeHours; the
	lockout for an abandon is Abandon.Cooldowns[n] where n = the recent count after adding this one
	(rounded to the nearest whole abandon, clamped to the list). A lockout never shortens an existing one. The rating loss
	of an abandon is applied separately (RankedRecord / TeamRating).
	Timestamps are unix seconds. Pure. Owner: Chat 22.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)

type Config = typeof(RankedConfig)

export type PenaltyState = {
	Until: number, -- queue lockout end (0 = none)
	Recent: number, -- decayed abandon count at LastAt
	LastAt: number, -- time of the last abandon (0 = never)
	Total: number, -- lifetime abandons
}

local Penalty = {}

function Penalty.new(): PenaltyState
	return { Until = 0, Recent = 0, LastAt = 0, Total = 0 }
end

-- The recent-abandon count decayed to `now`.
function Penalty.recent(state: PenaltyState, now: number, config: Config?): number
	local halfLife = (config or RankedConfig).Abandon.HalfLifeHours * 3600
	if state.Recent <= 0 or state.LastAt <= 0 then
		return 0
	end
	local elapsed = math.max(0, now - state.LastAt)
	return state.Recent * 0.5 ^ (elapsed / halfLife)
end

-- Records an abandon at `now`: returns the new state and the lockout it applied (seconds).
function Penalty.apply(state: PenaltyState, now: number, config: Config?): (PenaltyState, number)
	local cfg = config or RankedConfig
	local cooldowns = cfg.Abandon.Cooldowns
	local recent = Penalty.recent(state, now, cfg) + 1
	-- Rounded: an abandon still at least half remembered escalates the next lockout.
	local step = math.clamp(math.floor(recent + 0.5), 1, #cooldowns)
	local lockout = cooldowns[step]
	return {
		Until = math.max(state.Until, now + lockout),
		Recent = recent,
		LastAt = now,
		Total = state.Total + 1,
	},
		lockout
end

-- Seconds of lockout left at `now` (0 when free to queue).
function Penalty.remaining(state: PenaltyState, now: number): number
	return math.max(0, state.Until - now)
end

return table.freeze(Penalty)
