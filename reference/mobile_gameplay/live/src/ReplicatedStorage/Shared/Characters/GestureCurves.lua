--!strict
--[[
	GestureCurves — the cosmetic kid <-> squid transform gesture (pure maths).

	Owner: Chat 18. Gameplay switches form instantly (CharacterState); only these visuals animate.
	Timings follow INKWAVE @ 53b9aa3 `character.js:383-386,1338-1368` (Reference/INKWAVE_Movement.md §17):

	  Kid -> squid: the kid dips and flattens, then shrinks to nothing between 0.07 and 0.10 s; the
	  squid grows in between 0.045 and 0.08 s, stretches to 1.3x height at 0.13 s and wobbles
	  until 0.38 s.
	  Squid -> kid: the squid crouches and shoots up; the kid pops in between 0.045 and 0.1 s,
	  rising from -0.3 m (swim), -0.12 m (dry squid) or -0.05 m (climb). It is stretched 1.36x tall
	  at 0.045 s, squashes to 0.88 at 0.16 s and settles by 0.42 s.
	  Re-toggling mid-gesture starts the new gesture from the current shape (no pops).

	`Presence` is an overall scale 0..1 (0 = hidden). `ScaleY` is the vertical stretch; the
	horizontal scale preserves volume (1/sqrt(ScaleY)). `OffsetY` is a vertical offset in studs.
	All times come from `Timing` (CharacterVisualConfig.Gesture) so they stay tunable.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local AnimMath = require(script.Parent.AnimMath)

export type Kind = "ToSquid" | "ToKid"

export type Timing = {
	KidDipEnd: number, -- kid -> squid: dip/flatten until
	KidShrinkEnd: number, -- kid gone at
	KidDip: number, -- studs the kid sinks while flattening
	KidFlatten: number, -- ScaleY at the end of the dip
	SquidGrowStart: number,
	SquidGrowEnd: number,
	SquidStretchPeak: number, -- time of the 1.3x stretch
	SquidStretch: number,
	SquidSettle: number,
	SquidWobbleCycles: number,
	SquidCrouchEnd: number, -- squid -> kid: squid crouch until
	SquidCrouch: number, -- ScaleY at the end of the crouch
	SquidShrinkEnd: number,
	KidPopStart: number,
	KidPopEnd: number,
	KidStretch: number, -- ScaleY at KidPopStart
	KidSquashTime: number,
	KidSquash: number, -- ScaleY at KidSquashTime
	KidSettle: number,
	KidWobbleCycles: number,
	BlendIn: number, -- seconds over which a re-toggle blends from the current shape
}

-- Where the kid rises from (studs below the ground), chosen from the squid state it left.
export type RiseOrigin = "Swim" | "Dry" | "Wall"

-- Shape of both forms at the moment a gesture starts (for re-toggles mid-gesture).
export type StartShape = {
	KidPresence: number,
	KidScaleY: number,
	KidOffsetY: number,
	SquidPresence: number,
	SquidScaleY: number,
	SquidOffsetY: number,
}

export type Frame = {
	KidPresence: number,
	KidScaleY: number,
	KidOffsetY: number,
	SquidPresence: number,
	SquidScaleY: number,
	SquidOffsetY: number,
	Done: boolean,
}

local GestureCurves = {}

-- Rest shape of a form that is fully shown (1) or hidden (0).
function GestureCurves.restShape(kidShown: boolean): StartShape
	return {
		KidPresence = if kidShown then 1 else 0,
		KidScaleY = 1,
		KidOffsetY = 0,
		SquidPresence = if kidShown then 0 else 1,
		SquidScaleY = 1,
		SquidOffsetY = 0,
	}
end

-- Squid stretch curve for kid -> squid (1 before the grow, 1.3 at the peak, wobbling back to 1).
function GestureCurves.squidScaleY(t: number, timing: Timing): number
	if t <= timing.SquidGrowStart then
		return 1
	elseif t <= timing.SquidStretchPeak then
		local s = MathUtil.smoothstep(timing.SquidGrowStart, timing.SquidStretchPeak, t)
		return 1 + (timing.SquidStretch - 1) * s
	elseif t < timing.SquidSettle then
		local local_t = t - timing.SquidStretchPeak
		local duration = timing.SquidSettle - timing.SquidStretchPeak
		return 1 + (timing.SquidStretch - 1) * AnimMath.wobble(local_t, duration, timing.SquidWobbleCycles)
	end
	return 1
end

-- Kid stretch curve for squid -> kid (1.36 at the pop, 0.88 at the squash, settled by KidSettle).
function GestureCurves.kidScaleY(t: number, timing: Timing): number
	if t <= timing.KidPopStart then
		return timing.KidStretch
	elseif t <= timing.KidSquashTime then
		local s = MathUtil.smoothstep(timing.KidPopStart, timing.KidSquashTime, t)
		return timing.KidStretch + (timing.KidSquash - timing.KidStretch) * s
	elseif t < timing.KidSettle then
		local local_t = t - timing.KidSquashTime
		local duration = timing.KidSettle - timing.KidSquashTime
		-- Starts at KidSquash (wobble = 1 means full squash) and settles at 1.
		return 1 + (timing.KidSquash - 1) * AnimMath.wobble(local_t, duration, timing.KidWobbleCycles)
	end
	return 1
end

-- Studs the kid starts below its feet when emerging from a given squid state.
function GestureCurves.riseDepth(origin: RiseOrigin, depths: { Swim: number, Dry: number, Wall: number }): number
	if origin == "Swim" then
		return depths.Swim
	elseif origin == "Wall" then
		return depths.Wall
	end
	return depths.Dry
end

--[[
	Evaluates a gesture `t` seconds after it started from `start`.
	`rise` (studs) is only used by "ToKid" (the kid rises from -rise to 0 by KidSquashTime).
]]
function GestureCurves.evaluate(kind: Kind, t: number, start: StartShape, timing: Timing, rise: number?): Frame
	-- Shapes follow their curve plus the start mismatch (start - curve(0)) fading out over BlendIn,
	-- so a re-toggle mid-gesture continues from the current shape (no pop) while a gesture from
	-- rest matches the curve exactly. A form that was hidden has no shape to keep.
	local fade = 1 - MathUtil.smoothstep(0, timing.BlendIn, t)
	local kidFade = if start.KidPresence < 0.01 then 0 else fade
	local squidFade = if start.SquidPresence < 0.01 then 0 else fade
	if kind == "ToSquid" then
		-- Kid: dip + flatten, then shrink away from whatever presence it had.
		local dip = MathUtil.smoothstep(0, timing.KidDipEnd, t)
		local kidShrink = 1 - MathUtil.smoothstep(timing.KidDipEnd, timing.KidShrinkEnd, t)
		local kidScaleTarget = 1 + (timing.KidFlatten - 1) * dip
		local kidOffsetTarget = -timing.KidDip * dip
		-- Squid: grow from its current presence to 1.
		local grow = AnimMath.easeOut((t - timing.SquidGrowStart) / (timing.SquidGrowEnd - timing.SquidGrowStart))
		if t <= timing.SquidGrowStart then
			grow = 0
		end
		return {
			KidPresence = start.KidPresence * kidShrink,
			KidScaleY = kidScaleTarget + (start.KidScaleY - 1) * kidFade,
			KidOffsetY = kidOffsetTarget + start.KidOffsetY * kidFade,
			SquidPresence = MathUtil.lerp(start.SquidPresence, 1, grow),
			SquidScaleY = GestureCurves.squidScaleY(t, timing) + (start.SquidScaleY - 1) * squidFade,
			SquidOffsetY = start.SquidOffsetY * squidFade,
			Done = t >= math.max(timing.SquidSettle, timing.KidShrinkEnd),
		}
	end

	-- "ToKid": squid crouches then shrinks; the kid pops in stretched, rising from below.
	local crouch = MathUtil.smoothstep(0, timing.SquidCrouchEnd, t)
	local squidShrink = 1 - MathUtil.smoothstep(timing.SquidCrouchEnd, timing.SquidShrinkEnd, t)
	local squidScaleTarget = 1 + (timing.SquidCrouch - 1) * crouch
	local pop = AnimMath.easeOut((t - timing.KidPopStart) / (timing.KidPopEnd - timing.KidPopStart))
	if t <= timing.KidPopStart then
		pop = 0
	end
	local riseProgress = AnimMath.easeOut((t - timing.KidPopStart) / (timing.KidSquashTime - timing.KidPopStart))
	if t <= timing.KidPopStart then
		riseProgress = 0
	end
	local depth = rise or 0
	local kidOffsetTarget = -depth * (1 - riseProgress)
	return {
		KidPresence = MathUtil.lerp(start.KidPresence, 1, pop),
		KidScaleY = GestureCurves.kidScaleY(t, timing) + (start.KidScaleY - timing.KidStretch) * kidFade,
		KidOffsetY = kidOffsetTarget + (start.KidOffsetY + depth) * kidFade,
		SquidPresence = start.SquidPresence * squidShrink,
		SquidScaleY = squidScaleTarget + (start.SquidScaleY - 1) * squidFade,
		SquidOffsetY = start.SquidOffsetY * squidFade,
		Done = t >= math.max(timing.KidSettle, timing.SquidShrinkEnd),
	}
end

-- Volume-preserving horizontal scale for a vertical stretch.
function GestureCurves.horizontalScale(scaleY: number): number
	return 1 / math.sqrt(math.max(scaleY, 0.05))
end

return table.freeze(GestureCurves)
