--!strict
--[[
	CombatTextModel — the attacker's floating combat text (template StarterGui.UI.CombatTextScreen,
	Figma "Splatoon UI" Group 317) as pure functions of time, animated like the reference clip
	(screen recording 2026-10-02 10.36.30 PM):

	  * Damage number on every hit (CombatFeedback.Amount) at the victim's head, world-anchored: pops
	    0.45 -> ~1.1 -> 1 in 0.16 s, rises, fades out 0.55-0.7 s. Hits on one victim line up to the
	    right (4 slots; the row starts over after 0.75 s without hits); a hit within 0.06 s of the
	    victim's last number adds into it (pellets landing together).
	  * "Crit!" on a crit: a single hit of CritDamage (= the crosshair's heavy hit, 60) or more, i.e.
	    a full or high charger charge, a blaster direct hit or close splash, a roller roll or close
	    flick, a slosher head glob, a close bomb or a special (the game has no head shots). It springs
	    from the number to the template's Crit! offset growing 0.35 -> 1 with an overshoot, drifts on
	    up and fades (0.9 s). Crits less than 0.6 s apart fly to alternate sides.
	  * "Kill!" on the hit that splats: the same flight to the template's Kill! offset, a bigger pop,
	    1.1 s. Number -> Crit! -> Kill! is the design's staircase climbing to the upper right.
	  * Points popup "<victim> +100p" on every splat credited to the viewer: the name slams in at 2.2x,
	    holds 0.1 s and settles with a small undershoot by 0.26 s, the points pop in at 0.18 s, the line
	    holds 3.2 s and fades over 0.35 s. A new splat restarts it.

	Offsets are design px (1920x1080) and rotations Roblox degrees (clockwise); the widget scales them.
]]

local Easing = require(script.Parent.Easing)
local HitMarkerModel = require(script.Parent.HitMarkerModel)

export type WordKind = "Crit" | "Kill"

export type Pose = {
	Offset: Vector2, -- design px from the item's anchor (up is negative)
	Scale: number,
	Rotation: number,
	Alpha: number, -- 1 opaque .. 0 gone
	Done: boolean,
}

export type PopupPose = {
	NameScale: number,
	PointsScale: number, -- 0 = not shown yet
	Alpha: number,
	Done: boolean,
}

export type Rows = {
	-- (slot, x): the number's slot (0-based) and its centre in design px right of the victim
	Place: (self: Rows, victimId: number, now: number, width: number) -> (number, number),
	Reset: (self: Rows) -> (),
	_rows: { [number]: { Next: number, LastAt: number, Right: number } },
}

local CombatTextModel = {}

-- A crit is a hit the crosshair already calls heavy (INKWAVE_Systems.md §9).
CombatTextModel.CritDamage = HitMarkerModel.HeavyDamage

CombatTextModel.Number = table.freeze({
	PopFrom = 0.45,
	PopTime = 0.16,
	PopOvershoot = 2.6,
	Rise = 22, -- design px over the whole life
	FadeStart = 0.55,
	Life = 0.7,
	FadeRise = 26, -- extra rise while fading
	CritScale = 1.15, -- crit numbers are bigger (and take the Crit! colours)
	MergeWindow = 0.06,
	BumpTime = 0.12,
	BumpScale = 0.22,
	Slots = 4,
	RowGap = 12, -- design px between neighbours in a row
	CharWidth = 0.52, -- a FredokaOne digit is about half its line height wide
	SlotJitter = 6, -- design px, alternating up / down
	RowIdle = 0.75,
	Lift = 5, -- studs above the victim's feet (kid height 5.8)
})

CombatTextModel.Word = table.freeze({
	Crit = table.freeze({
		LaunchTime = 0.14,
		PopFrom = 0.35,
		Overshoot = 2,
		Drift = Vector2.new(36, -110), -- after reaching the rest offset: outward and up
		Grow = 0.08,
		FadeStart = 0.62,
		Life = 0.9,
	}),
	Kill = table.freeze({
		LaunchTime = 0.16,
		PopFrom = 0.3,
		Overshoot = 3,
		Drift = Vector2.new(30, -130),
		Grow = 0.1,
		FadeStart = 0.8,
		Life = 1.1,
	}),
	AlternateWindow = 0.6,
})

CombatTextModel.Popup = table.freeze({
	SlamScale = 2.2,
	SlamHold = 0.1,
	SettleTime = 0.16,
	SettleOvershoot = 1.4,
	PointsAt = 0.18,
	PointsTime = 0.16,
	PointsOvershoot = 2.4,
	Hold = 3.2,
	FadeTime = 0.35,
})

local NUMBER = CombatTextModel.Number
local WORD = CombatTextModel.Word
local POPUP = CombatTextModel.Popup

function CombatTextModel.isCrit(amount: number, blocked: boolean): boolean
	return not blocked and amount == amount and amount >= CombatTextModel.CritDamage
end

-- Whole damage, at least 1 (a confirmed hit that removed a fraction of a point still reads "1").
function CombatTextModel.amountText(amount: number): string
	if amount ~= amount then
		return "1"
	end
	return tostring(math.max(1, math.floor(amount + 0.5)))
end

-- Design px width of a number drawn `lineHeight` tall (digits are about half as wide as the line).
function CombatTextModel.textWidth(text: string, lineHeight: number): number
	return #text * NUMBER.CharWidth * lineHeight
end

-- A number's design px offset from the victim's head: `x` from Rows:Place, a small alternating lift.
function CombatTextModel.slotOffset(slot: number, x: number): Vector2
	local y = if slot == 0 then 0 elseif slot % 2 == 1 then -NUMBER.SlotJitter else NUMBER.SlotJitter
	return Vector2.new(x, y)
end

-- A hit this soon after the victim's last number adds into it instead of starting a new one.
function CombatTextModel.merges(lastSpawnAt: number, now: number): boolean
	return now - lastSpawnAt <= NUMBER.MergeWindow
end

-- `bumpAge` < 0 when nothing was added into the number since it spawned.
function CombatTextModel.numberPose(age: number, bumpAge: number): Pose
	local scale = 1
	if age < NUMBER.PopTime then
		scale = Easing.lerp(NUMBER.PopFrom, 1, Easing.outBack(age / NUMBER.PopTime, NUMBER.PopOvershoot))
	end
	if bumpAge >= 0 and bumpAge < NUMBER.BumpTime then
		scale *= 1 + NUMBER.BumpScale * (1 - bumpAge / NUMBER.BumpTime)
	end
	local fadeLength = NUMBER.Life - NUMBER.FadeStart
	local fading = Easing.progress(age, NUMBER.FadeStart, fadeLength)
	local rise = NUMBER.Rise * Easing.outCubic(age / NUMBER.Life) + NUMBER.FadeRise * Easing.inCubic(fading)
	return {
		Offset = Vector2.new(0, -rise),
		Scale = scale,
		Rotation = 0,
		Alpha = 1 - fading,
		Done = age >= NUMBER.Life,
	}
end

--[[
	A word's flight. `rest` is its design offset from the number on the right-hand side (the
	template's staircase), `side` +1 keeps it there and -1 mirrors it to the left, `baseRotation` is
	the template's tilt (mirrored with the side).
]]
function CombatTextModel.wordPose(kind: WordKind, age: number, rest: Vector2, side: number, baseRotation: number): Pose
	local spec = WORD[kind]
	local mirror = Vector2.new(side, 1)
	local target = rest * mirror
	local launch = Easing.progress(age, 0, spec.LaunchTime)
	local flight = Easing.progress(age, spec.LaunchTime, spec.Life - spec.LaunchTime)
	local offset = if age < spec.LaunchTime
		then target * Easing.outCubic(launch)
		else target + spec.Drift * mirror * Easing.outCubic(flight)
	local scale = Easing.lerp(spec.PopFrom, 1, Easing.outBack(launch, spec.Overshoot)) + spec.Grow * flight
	return {
		Offset = offset,
		Scale = scale,
		Rotation = baseRotation * side,
		Alpha = 1 - Easing.progress(age, spec.FadeStart, spec.Life - spec.FadeStart),
		Done = age >= spec.Life,
	}
end

-- The side a new crit flies to: the other one when the previous crit is still in the air.
function CombatTextModel.critSide(lastCritAt: number, lastSide: number, now: number): number
	if now - lastCritAt < WORD.AlternateWindow then
		return if lastSide > 0 then -1 else 1
	end
	return 1
end

function CombatTextModel.popupPose(age: number): PopupPose
	local name = POPUP.SlamScale
	if age >= POPUP.SlamHold then
		local settle = Easing.progress(age, POPUP.SlamHold, POPUP.SettleTime)
		name = Easing.lerp(POPUP.SlamScale, 1, Easing.outBack(settle, POPUP.SettleOvershoot))
	end
	local points = 0
	if age >= POPUP.PointsAt then
		points = Easing.outBack(Easing.progress(age, POPUP.PointsAt, POPUP.PointsTime), POPUP.PointsOvershoot)
	end
	return {
		NameScale = name,
		PointsScale = points,
		Alpha = 1 - Easing.progress(age, POPUP.Hold, POPUP.FadeTime),
		Done = age >= POPUP.Hold + POPUP.FadeTime,
	}
end

function CombatTextModel.popupDuration(): number
	return POPUP.Hold + POPUP.FadeTime
end

--[[
	Per-victim number rows, like the clip's "80 80": the first number sits on the victim, each next one
	starts RowGap after the previous one's right edge; after Slots numbers, or RowIdle without a hit,
	the row starts over on the victim.
]]
function CombatTextModel.newRows(): Rows
	return {
		Place = function(self: Rows, victimId: number, now: number, width: number): (number, number)
			local rows = self._rows
			local row = rows[victimId]
			if row == nil or now - row.LastAt > NUMBER.RowIdle or row.Next >= NUMBER.Slots then
				-- forget rows nobody hit for a while (one row per victim is all there ever is)
				for id, other in rows do
					if now - other.LastAt > 5 then
						rows[id] = nil
					end
				end
				local fresh = { Next = 0, LastAt = now, Right = -math.huge }
				rows[victimId] = fresh
				row = fresh
			end
			local current = row :: { Next: number, LastAt: number, Right: number }
			local x = if current.Next == 0 then 0 else current.Right + NUMBER.RowGap + width / 2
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

return CombatTextModel
