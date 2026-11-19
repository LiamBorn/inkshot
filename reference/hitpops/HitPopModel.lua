--!strict
--[[
	HitPopModel — the attacker's hit pops, drawn in the HUD's "+N p" style (SpecialOrb's point pops)
	and animated like the reference clip (screen recording 2026-10-02 10.36.30 PM), as pure functions
	of time:

	  * Damage "+Np" on every hit (CombatFeedback.Amount) at the victim's head, world-anchored: pops
	    0.45 -> ~1.1 -> 1 in 0.16 s, rises, fades out 0.55-0.7 s. Hits on one victim line up to the
	    right like the clip's "80 80" (4 per row; the row starts over after 0.75 s without hits); a hit
	    within 0.06 s of the victim's last pop adds into it (pellets landing together).
	  * "Crit!" on a crit: a single hit of CritDamage (= the crosshair's heavy hit, 60) or more, i.e. a
	    full or high charger charge, a blaster direct hit or close splash, a roller roll or close
	    flick, a slosher head glob, a close bomb or a special (the game has no head shots). It springs
	    out of the hit growing 0.35 -> 1 with an overshoot, flies up and out tilted, then fades
	    (0.9 s). Crits less than 0.6 s apart fly to alternate sides, like the clip's pairs.
	  * "Kill!" on the hit that splats: a harder pop straight up from the hit, 1.1 s.

	Offsets are HUD design px (the canvas the "+N p" pops live on) and rotations Roblox degrees.
]]

local Easing = require(script.Parent.Easing)
local HitMarkerModel = require(script.Parent.HitMarkerModel)

export type WordKind = "Crit" | "Kill"

export type Pose = {
	Offset: Vector2, -- design px from the pop's anchor (up is negative)
	Scale: number,
	Rotation: number,
	Alpha: number, -- 1 opaque .. 0 gone
	Done: boolean,
}

export type Rows = {
	-- (slot, x): the pop's slot (0-based) and its centre in design px right of the victim
	Place: (self: Rows, victimId: number, now: number, width: number) -> (number, number),
	Reset: (self: Rows) -> (),
	_rows: { [number]: { Next: number, LastAt: number, Right: number } },
}

local HitPopModel = {}

-- A crit is a hit the crosshair already calls heavy (INKWAVE_Systems.md §9).
HitPopModel.CritDamage = HitMarkerModel.HeavyDamage

HitPopModel.Damage = table.freeze({
	PopFrom = 0.45,
	PopTime = 0.16,
	PopOvershoot = 2.6,
	Rise = 18, -- design px over the whole life
	FadeStart = 0.55,
	Life = 0.7,
	FadeRise = 20, -- extra rise while fading
	MergeWindow = 0.06,
	BumpTime = 0.12,
	BumpScale = 0.22,
	Slots = 4,
	RowGap = 6, -- design px between neighbours in a row
	SlotJitter = 4, -- design px, alternating up / down
	RowIdle = 0.75,
	Lift = 5, -- studs above the victim's feet (kid height 5.8)
})

HitPopModel.Word = table.freeze({
	Crit = table.freeze({
		Rest = Vector2.new(60, -150), -- where the launch lands (right side; mirrored to the left)
		Drift = Vector2.new(50, -160), -- then on up and out
		Tilt = 8,
		LaunchTime = 0.14,
		PopFrom = 0.35,
		Overshoot = 2,
		Grow = 0.08,
		FadeStart = 0.62,
		Life = 0.9,
	}),
	Kill = table.freeze({
		Rest = Vector2.new(8, -110),
		Drift = Vector2.new(6, -90),
		Tilt = 4,
		LaunchTime = 0.16,
		PopFrom = 0.3,
		Overshoot = 3,
		Grow = 0.1,
		FadeStart = 0.8,
		Life = 1.1,
	}),
	AlternateWindow = 0.6,
})

local DAMAGE = HitPopModel.Damage
local WORD = HitPopModel.Word

function HitPopModel.isCrit(amount: number, blocked: boolean): boolean
	return not blocked and amount == amount and amount >= HitPopModel.CritDamage
end

-- "+36p": whole damage, at least 1 (a confirmed hit that removed a fraction of a point still reads +1p).
function HitPopModel.damageText(amount: number): string
	local whole = if amount ~= amount then 1 else math.max(1, math.floor(amount + 0.5))
	return "+" .. tostring(whole) .. "p"
end

-- A pop's design px offset from the victim's head: `x` from Rows:Place, a small alternating lift.
function HitPopModel.slotOffset(slot: number, x: number): Vector2
	local y = if slot == 0 then 0 elseif slot % 2 == 1 then -DAMAGE.SlotJitter else DAMAGE.SlotJitter
	return Vector2.new(x, y)
end

-- A hit this soon after the victim's last pop adds into it instead of starting a new one.
function HitPopModel.merges(lastSpawnAt: number, now: number): boolean
	return now - lastSpawnAt <= DAMAGE.MergeWindow
end

-- `bumpAge` < 0 when nothing was added into the pop since it spawned.
function HitPopModel.damagePose(age: number, bumpAge: number): Pose
	local scale = 1
	if age < DAMAGE.PopTime then
		scale = Easing.lerp(DAMAGE.PopFrom, 1, Easing.outBack(age / DAMAGE.PopTime, DAMAGE.PopOvershoot))
	end
	if bumpAge >= 0 and bumpAge < DAMAGE.BumpTime then
		scale *= 1 + DAMAGE.BumpScale * (1 - bumpAge / DAMAGE.BumpTime)
	end
	local fading = Easing.progress(age, DAMAGE.FadeStart, DAMAGE.Life - DAMAGE.FadeStart)
	local rise = DAMAGE.Rise * Easing.outCubic(age / DAMAGE.Life) + DAMAGE.FadeRise * Easing.inCubic(fading)
	return {
		Offset = Vector2.new(0, -rise),
		Scale = scale,
		Rotation = 0,
		Alpha = 1 - fading,
		Done = age >= DAMAGE.Life,
	}
end

-- A word's flight; `side` +1 flies right, -1 mirrors it to the left (tilt included).
function HitPopModel.wordPose(kind: WordKind, age: number, side: number): Pose
	local spec = WORD[kind]
	local mirror = Vector2.new(side, 1)
	local target = spec.Rest * mirror
	local launch = Easing.progress(age, 0, spec.LaunchTime)
	local flight = Easing.progress(age, spec.LaunchTime, spec.Life - spec.LaunchTime)
	local offset = if age < spec.LaunchTime
		then target * Easing.outCubic(launch)
		else target + spec.Drift * mirror * Easing.outCubic(flight)
	return {
		Offset = offset,
		Scale = Easing.lerp(spec.PopFrom, 1, Easing.outBack(launch, spec.Overshoot)) + spec.Grow * flight,
		Rotation = spec.Tilt * side * Easing.outCubic(launch),
		Alpha = 1 - Easing.progress(age, spec.FadeStart, spec.Life - spec.FadeStart),
		Done = age >= spec.Life,
	}
end

-- The side a new crit flies to: the other one when the previous crit is still in the air.
function HitPopModel.critSide(lastCritAt: number, lastSide: number, now: number): number
	if now - lastCritAt < WORD.AlternateWindow then
		return if lastSide > 0 then -1 else 1
	end
	return 1
end

--[[
	Per-victim rows, like the clip's "80 80": the first pop sits on the victim, each next one starts
	RowGap after the previous one's right edge; after Slots pops, or RowIdle without a hit, the row
	starts over on the victim.
]]
function HitPopModel.newRows(): Rows
	return {
		Place = function(self: Rows, victimId: number, now: number, width: number): (number, number)
			local rows = self._rows
			local row = rows[victimId]
			if row == nil or now - row.LastAt > DAMAGE.RowIdle or row.Next >= DAMAGE.Slots then
				-- forget rows nobody hit for a while (one row per victim is all there ever is)
				for id, other in rows do
					if now - other.LastAt > 5 then
						rows[id] = nil
					end
				end
				local fresh = { Next = 0, LastAt = now, Right = 0 }
				rows[victimId] = fresh
				row = fresh
			end
			local current = row :: { Next: number, LastAt: number, Right: number }
			local x = if current.Next == 0 then 0 else current.Right + DAMAGE.RowGap + width / 2
			local slot = current.Next
			current.Next += 1
			current.Right = x + width / 2
			current.LastAt = now
			return slot, x
		end,
		Reset = function(self: Rows)
			table.clear(self._rows)
		end,
		_rows = {},
	}
end

return HitPopModel
