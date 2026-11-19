--!strict
--[[
	SpecialGauge — the special meter's rules (INKWAVE actor.js:110-124, 186-192; GAMEPLAY Q1, Q12),
	pure so the server (SpecialService), bots and specs share them.

	* The gauge holds POINTS; the cost is the equipped weapon's WeaponConfig SpecialPoints
	  (INKWAVE specialCost), falling back to SpecialConfig.Specials.<Id>.DefaultPoints.
	* Painting charges it: newly claimed cells on any face (walls included) x PaintConfig.PointsPerCell
	  x PlayerConfig.Special.ChargeRate. Special-sourced paint never charges (Q12); paint without a
	  combatant never charges. Every other source charges (weapons, trails, rollers, bombs, the kill
	  burst credited to the killer, super-jump landings), as in INKWAVE 53b9aa3.
	* No overflow (clamped at the cost); no charge while the owner's special is active.
	* Ready = points >= cost and not active. Activation empties it.
	* Death keeps PlayerConfig.Special.KeepOnDeath (50 %) of the points, carried through the respawn (Q1).

	API:
		SpecialGauge.new(cost): Gauge
		SpecialGauge.CostFor(weaponId?, specialId?): number
		SpecialGauge.SetCost(gauge, cost)                     -- clamps the points to the new cost
		SpecialGauge.Fraction(gauge): number                  -- 0..1
		SpecialGauge.IsReady(gauge): boolean
		SpecialGauge.ChargesFrom(kind, combatantId?): boolean
		SpecialGauge.PointsForCells(cells): number
		SpecialGauge.AddPoints(gauge, points): (number, boolean)   -- (points added, became ready)
		SpecialGauge.SetFraction(gauge, fraction)
		SpecialGauge.Consume(gauge)                            -- activation: points -> 0
		SpecialGauge.ApplyDeath(gauge, keep?)                  -- points x keep
		SpecialGauge.Quantize(fraction, step?): number
		SpecialGauge.WriteNow(last?, charge, ready, now, nextWrite?): boolean  -- (Chat 28) paint throttle
	Owner: Chat 11.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

export type Gauge = {
	Points: number,
	Cost: number,
	Active: boolean,
}

local RULES = PlayerConfig.Special
local READY_EPSILON = 1e-6
local FALLBACK_COST = 180

local SpecialGauge = {}

function SpecialGauge.new(cost: number): Gauge
	assert(type(cost) == "number" and cost > 0, "SpecialGauge.new: cost must be > 0")
	return { Points = 0, Cost = cost, Active = false }
end

-- The gauge cost for a loadout: the weapon's SpecialPoints, else the special's DefaultPoints.
function SpecialGauge.CostFor(weaponId: string?, specialId: string?): number
	local weapons = WeaponConfig.Weapons :: any
	local weapon = if weaponId ~= nil then weapons[weaponId] else nil
	if type(weapon) == "table" and type(weapon.SpecialPoints) == "number" and weapon.SpecialPoints > 0 then
		return weapon.SpecialPoints
	end
	local specials = SpecialConfig.Specials :: any
	local special = if specialId ~= nil then specials[specialId] else nil
	if type(special) == "table" and type(special.DefaultPoints) == "number" and special.DefaultPoints > 0 then
		return special.DefaultPoints
	end
	return FALLBACK_COST
end

function SpecialGauge.SetCost(gauge: Gauge, cost: number)
	if type(cost) ~= "number" or not (cost > 0) then
		return
	end
	gauge.Cost = cost
	gauge.Points = math.min(gauge.Points, cost)
end

function SpecialGauge.Fraction(gauge: Gauge): number
	return math.clamp(gauge.Points / gauge.Cost, 0, 1)
end

function SpecialGauge.IsReady(gauge: Gauge): boolean
	return not gauge.Active and gauge.Points >= gauge.Cost - READY_EPSILON
end

-- Does paint of this source kind, credited to this combatant, charge a gauge? (GAMEPLAY Q12)
function SpecialGauge.ChargesFrom(kind: string, combatantId: number?): boolean
	return combatantId ~= nil and kind ~= "Special"
end

function SpecialGauge.PointsForCells(cells: number): number
	if cells ~= cells or cells <= 0 then
		return 0
	end
	return cells * PaintConfig.PointsPerCell * RULES.ChargeRate
end

-- Adds points (ignored while the special is active, clamped at the cost).
function SpecialGauge.AddPoints(gauge: Gauge, points: number): (number, boolean)
	if gauge.Active or points ~= points or points <= 0 then
		return 0, false
	end
	local wasReady = SpecialGauge.IsReady(gauge)
	local before = gauge.Points
	gauge.Points = math.min(gauge.Cost, before + points)
	return gauge.Points - before, not wasReady and SpecialGauge.IsReady(gauge)
end

function SpecialGauge.SetFraction(gauge: Gauge, fraction: number)
	if fraction ~= fraction then
		return
	end
	gauge.Points = math.clamp(fraction, 0, 1) * gauge.Cost
end

function SpecialGauge.Consume(gauge: Gauge)
	gauge.Points = 0
end

function SpecialGauge.ApplyDeath(gauge: Gauge, keep: number?)
	gauge.Points *= math.clamp(keep or RULES.KeepOnDeath, 0, 1)
end

function SpecialGauge.Quantize(fraction: number, step: number?): number
	local quantum = step or RULES.ReplicationStep
	local clamped = math.clamp(fraction, 0, 1)
	if clamped >= 1 then
		return 1
	end
	-- Never round a not-ready gauge up to 1 (the HUD would show a full orb without READY).
	return math.min(math.floor(clamped / quantum + 0.5) * quantum, 1 - quantum)
end

--[[
	(Chat 28, PERFORMANCE.md §7.2) Whether a paint-driven SpecialCharge change is written now: READY,
	the first value, a jump of at least RULES.ReplicationJump, or `now` past `nextWrite` (writes are at
	most RULES.ReplicationInterval apart); otherwise the server holds it back and flushes it later.
]]
function SpecialGauge.WriteNow(last: number?, charge: number, ready: boolean, now: number, nextWrite: number?): boolean
	if ready or last == nil or nextWrite == nil or now >= nextWrite then
		return true
	end
	return math.abs(charge - last) >= RULES.ReplicationJump
end

return table.freeze(SpecialGauge)
