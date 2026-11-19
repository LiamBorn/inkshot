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
	(2026-10-12, Koi Crate, PLAN §14) every function takes an optional crateId; a crate whose CrateConfig Style is
	"Koi" uses the Koi timings (heavier fall, longer charge, an Unlock step before Open, longer hold, Slam + Sink)
	and its own scale / wider arcs. Without a crateId (or Style "Default") everything is exactly as before.
	  CrateMath.styleOf(crateId?) -> "Default" | "Koi"
	  CrateMath.scaleOf(crateId?, count) -> number     model scale for a show (Default 1)
	  CrateMath.footprint(crateId?, count) -> number   studs a crate covers across (placement spacing)
	  Times also has Unlock (= Open for Default), Slam and Sink (nil for Default).
]]

local CrateConfig = require(script.Parent.Parent.Config.CrateConfig)

local CrateMath = {}

export type Times = {
	Drops: { number },
	Falls: { number },
	Lands: { number },
	Charge: number,
	Thumps: { number },
	Unlock: number,
	Open: number,
	Reveal: number,
	Collect: number,
	Melt: number,
	Slam: number?,
	Sink: number?,
	End: number,
}

local T = CrateConfig.Timing

CrateMath.Front = 9 -- studs, first arc
CrateMath.Back = 14.5 -- studs, second arc (5+ crates)
CrateMath.Bias = math.rad(18) -- the whole group leans toward the opener's right
CrateMath.SingleAngle = math.rad(28)
CrateMath.SingleRadius = 9.5

-- (2026-10-12) the Koi Crate's timings (PLAN §14.2); every other crate uses CrateConfig.Timing
CrateMath.Koi = table.freeze({
	Stagger = 0.12,
	Lead = 0.1,
	Fall = 0.65,
	Settle = 0.6,
	Charge = 2.0,
	Thumps = table.freeze({ 0.35, 0.95, 1.5 }),
	Unlock = 0.2,
	Hold = 3.6,
	HoldBig = 4.6,
	SlamDelay = 0.15, -- after Collect starts
	Slam = 0.28,
	SinkDelay = 0.25, -- after the slam
	Sink = 0.8,
	Tail = 0.3,
	Width = 8.26, -- the model's body width at scale 1 (studs)
})

function CrateMath.styleOf(crateId: string?): string
	local crate = if crateId ~= nil then CrateConfig.ById[crateId] else nil
	return if crate ~= nil and (crate :: any).Style == "Koi" then "Koi" else "Default"
end

function CrateMath.scaleOf(crateId: string?, count: number): number
	if CrateMath.styleOf(crateId) ~= "Koi" then
		return 1
	end
	return if count <= 1 then 0.78 elseif count <= 3 then 0.62 else 0.55
end

-- Default crates: CrateShow's own sizes (3.4 / 3.2 / 2.9 studs by count).
function CrateMath.footprint(crateId: string?, count: number): number
	if CrateMath.styleOf(crateId) == "Koi" then
		return CrateMath.Koi.Width * CrateMath.scaleOf(crateId, count)
	end
	return if count <= 1 then 3.4 elseif count <= 4 then 3.2 else 2.9
end

local function koiTimes(count: number, bestOrder: number): Times
	local K = CrateMath.Koi
	local drops, falls, lands = {}, {}, {}
	for k = 1, count do
		drops[k] = (k - 1) * K.Stagger
		falls[k] = drops[k] + K.Lead
		lands[k] = falls[k] + K.Fall
	end
	local charge = lands[count] + K.Settle
	local unlock = charge + K.Charge
	local open = unlock + K.Unlock
	local collect = open + (if bestOrder >= 5 then K.HoldBig else K.Hold)
	local slam = collect + K.SlamDelay
	local sink = slam + K.Slam + K.SinkDelay
	local thumps = {}
	for i, at in K.Thumps do
		thumps[i] = charge + at
	end
	return {
		Drops = drops,
		Falls = falls,
		Lands = lands,
		Charge = charge,
		Thumps = thumps,
		Unlock = unlock,
		Open = open,
		Reveal = open + 0.12,
		Collect = collect,
		Melt = sink,
		Slam = slam,
		Sink = sink,
		End = sink + K.Sink + K.Tail,
	}
end

function CrateMath.times(count: number, bestOrder: number, crateId: string?): Times
	count = math.clamp(math.floor(count), 1, CrateConfig.MaxOpen)
	if CrateMath.styleOf(crateId) == "Koi" then
		return koiTimes(count, bestOrder)
	end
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
		Unlock = open,
		Open = open,
		Reveal = open + 0.08,
		Collect = collect,
		Melt = melt,
		End = finish,
	}
end

function CrateMath.duration(count: number, bestOrder: number, crateId: string?): number
	return CrateMath.times(count, bestOrder, crateId).End
end

local function arc(out: { Vector3 }, count: number, radius: number, step: number)
	for i = 1, count do
		local a = CrateMath.Bias + (if count == 1 then 0 else (i - (count + 1) / 2) * step)
		table.insert(out, Vector3.new(math.sin(a) * radius, 0, math.cos(a) * radius))
	end
end

function CrateMath.layout(count: number, crateId: string?): { Vector3 }
	count = math.clamp(math.floor(count), 1, CrateConfig.MaxOpen)
	local out: { Vector3 } = {}
	if CrateMath.styleOf(crateId) == "Koi" then
		-- the Koi Crate is long: the same slots, pushed out (single 0.9x closer, groups 1.35x wider)
		local spread = if count == 1 then 0.9 else 1.35
		for _, offset in CrateMath.layout(count) do
			table.insert(out, offset * spread)
		end
		return out
	end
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

function CrateMath.dropOrder(count: number, _crateId: string?): { number }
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
