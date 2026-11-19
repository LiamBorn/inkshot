--!strict
--[[
	CrateMath — pure timing and layout math for a crate opening (skin crates build, lead, 2026-10-12;
	reference/skin_crates/PLAN.md §5, build/CONTRACT.md §3). Shared by CrateService (busy lock, Slot hold) and
	the client show (CrateShow), so both agree on every time. No instances, no yields.

	All times are seconds from the payload's StartAt (server time). Index k = drop order (1 = drops first).

	  CrateMath.times(count, bestOrder) -> Times
	      Drops[k] marker appears, Falls[k] fall starts, Lands[k] lands, Charge, Thumps {3}, Open, Reveal,
	      Collect (gun flies to the opener), Melt, End (all parts gone)
	  CrateMath.duration(count, bestOrder) -> number   = times(...).End
	  CrateMath.layout(count) -> { Vector3 }           slot offsets in the OPENER's frame (X = opener's right,
	                                                   Z = opener's forward, studs), slot index order
	  CrateMath.dropOrder(count) -> { number }         slot indices in drop order (middle and front first)
	  CrateMath.seedRandom(seed) -> Random             per-crate tumble randomness (same on every client)
	  CrateMath.tierShown(t, times, finalOrder) -> number   seam-glow tier during the charge: thump 1 Common,
	                                                   thump 2 min(final, Rare), thump 3 final (D6)
]]

local CrateConfig = require(script.Parent.Parent.Config.CrateConfig)

local CrateMath = {}

export type Times = {
	Drops: { number },
	Falls: { number },
	Lands: { number },
	Charge: number,
	Thumps: { number },
	Open: number,
	Reveal: number,
	Collect: number,
	Melt: number,
	End: number,
}

local T = CrateConfig.Timing

CrateMath.Front = 9 -- studs, first arc
CrateMath.Back = 14.5 -- studs, second arc (5+ crates)
CrateMath.Bias = math.rad(18) -- the whole group leans toward the opener's right
CrateMath.SingleAngle = math.rad(28)
CrateMath.SingleRadius = 9.5

function CrateMath.times(count: number, bestOrder: number): Times
	count = math.clamp(math.floor(count), 1, CrateConfig.MaxOpen)
	local drops, falls, lands = {}, {}, {}
	for k = 1, count do
		drops[k] = (k - 1) * T.Stagger
		falls[k] = drops[k] + T.Lead
		lands[k] = falls[k] + T.Fall
	end
	local charge = lands[count] + T.Settle
	local open = charge + T.Charge
	local hold = if bestOrder >= 5 then T.HoldBig else T.Hold
	local collect = open + hold
	local melt = collect + T.Collect * 0.4
	local finish = melt + T.Melt + T.Tail
	local thumps = {}
	for i, at in T.Thumps do
		thumps[i] = charge + at
	end
	return {
		Drops = drops,
		Falls = falls,
		Lands = lands,
		Charge = charge,
		Thumps = thumps,
		Open = open,
		Reveal = open + 0.08,
		Collect = collect,
		Melt = melt,
		End = finish,
	}
end

function CrateMath.duration(count: number, bestOrder: number): number
	return CrateMath.times(count, bestOrder).End
end

local function arc(out: { Vector3 }, count: number, radius: number, step: number)
	for i = 1, count do
		local a = CrateMath.Bias + (if count == 1 then 0 else (i - (count + 1) / 2) * step)
		table.insert(out, Vector3.new(math.sin(a) * radius, 0, math.cos(a) * radius))
	end
end

function CrateMath.layout(count: number): { Vector3 }
	count = math.clamp(math.floor(count), 1, CrateConfig.MaxOpen)
	local out: { Vector3 } = {}
	if count == 1 then
		local a = CrateMath.SingleAngle
		table.insert(out, Vector3.new(math.sin(a) * CrateMath.SingleRadius, 0, math.cos(a) * CrateMath.SingleRadius))
	elseif count <= 4 then
		arc(out, count, CrateMath.Front, math.rad(26))
	else
		local front = math.ceil(count / 2) - 1
		arc(out, front, CrateMath.Front, math.rad(24))
		arc(out, count - front, CrateMath.Back, math.rad(20))
	end
	return out
end

function CrateMath.dropOrder(count: number): { number }
	local slots = CrateMath.layout(count)
	local order = {}
	for i = 1, #slots do
		order[i] = i
	end
	local function key(i: number): (number, number)
		local p = slots[i]
		local angle = math.abs(math.atan2(p.X, p.Z) - CrateMath.Bias)
		return angle, -p.Magnitude
	end
	table.sort(order, function(a: number, b: number): boolean
		local aa, ar = key(a)
		local ba, br = key(b)
		if math.abs(aa - ba) > 1e-3 then
			return aa < ba
		end
		return ar < br
	end)
	return order
end

function CrateMath.seedRandom(seed: number): Random
	return Random.new(math.floor(seed) % 2147483647)
end

function CrateMath.tierShown(t: number, times: Times, finalOrder: number): number
	if t >= times.Thumps[3] then
		return finalOrder
	elseif t >= times.Thumps[2] then
		return math.min(finalOrder, 3)
	end
	return 1
end

return table.freeze(CrateMath)
