--!strict
--[[
	Timeline — the pure timing of the InkSplatter transition (unit-tested; the driver only samples it).

	Phases (t = seconds since Play):
	  In     [0, InEnd)          splat i starts at Delays[i] (staggered), scales up from StartScale to its
	                             CoverScale with a slight overshoot, turns from StartRotation to EndRotation
	                             and fades in; the backdrop (a full-screen ink frame behind the splats) fades
	                             in from BackdropInStart, so at InEnd the screen is fully covered at ANY aspect
	                             ratio ("Covered").
	  Hold   [InEnd, HoldEnd)    everything still; HoldEnd = InEnd + Hold, or math.huge until Release.
	  Clear  [HoldEnd, ClearEnd) the backdrop fades out first while each splat (staggered) slides down
	                             (DripDistance screen heights, accelerating like a drip) and fades out.
	  Done   [ClearEnd, inf)     all transparent ("Done").
	Reduced motion: no scale, rotation or slide; the splats and backdrop only fade (ReducedIn / ReducedClear).
	Owner: Chat 30.
]]

export type Phase = "In" | "Hold" | "Clear" | "Done"

export type Params = {
	Count: number, -- splats (InkSplatterScreen has 5)
	Hold: number?, -- seconds fully covered (default Defaults.Hold)
	WaitForRelease: boolean?, -- hold until release() (after at least Hold)
	ReducedMotion: boolean?,
	Seed: number?, -- rotations (deterministic)
}

export type SplatSample = {
	Scale: number, -- UIScale of the splat
	Rotation: number, -- degrees added to the authored rotation
	Transparency: number, -- ImageTransparency (0 opaque .. 1 invisible)
	DropY: number, -- downward offset in screen heights
}

export type Timeline = {
	Count: number,
	Reduced: boolean,
	Delays: { number }, -- In start per splat
	ClearDelays: { number }, -- Clear start per splat (after HoldEnd)
	CoverScales: { number },
	StartRotations: { number },
	EndRotations: { number },
	InEnd: number,
	Hold: number,
	HoldEnd: number, -- math.huge while waiting for release()
	ClearDuration: number,
	Waiting: boolean,
}

-- stylua: ignore
local DEFAULTS = table.freeze({
	Stagger = 0.055,        -- s between splat starts
	SplatIn = 0.28,         -- s per splat scale-in
	StartScale = 0.2,
	CoverScale = 2.6,       -- splat UIScale when covering (index variation below)
	CoverVariation = 0.25,
	Overshoot = 1.4,        -- Back easing overshoot of the scale-in
	StartRotation = 22,     -- +- degrees at the start
	EndRotation = 5,        -- +- degrees once landed
	FadeInPortion = 0.45,   -- of SplatIn
	BackdropInStart = 0.12, -- s
	Hold = 0.25,            -- s
	ClearStagger = 0.045,
	SplatClear = 0.42,
	ClearFadeFrom = 0.25,   -- of SplatClear: the fade starts after the drip got going
	DripDistance = 0.55,    -- screen heights
	ShrinkOnClear = 0.08,
	BackdropOut = 0.3,
	ReducedIn = 0.22,
	ReducedClear = 0.28,
})

local Timeline = {}

Timeline.Defaults = DEFAULTS

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function quadOut(u: number): number
	return 1 - (1 - u) * (1 - u)
end

local function quadIn(u: number): number
	return u * u
end

local function backOut(u: number, s: number): number
	local v = u - 1
	return 1 + (s + 1) * v * v * v + s * v * v
end

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

function Timeline.new(params: Params): Timeline
	local count = math.max(0, math.floor(params.Count))
	local reduced = params.ReducedMotion == true
	local requested = params.Hold
	local hold = math.max(0, if type(requested) == "number" and requested == requested then requested else DEFAULTS.Hold)
	local random = Random.new(params.Seed or 0)
	local delays, clearDelays, covers, starts, ends = {}, {}, {}, {}, {}
	for i = 1, count do
		local sign = if random:NextNumber() < 0.5 then -1 else 1
		delays[i] = if reduced then 0 else (i - 1) * DEFAULTS.Stagger
		clearDelays[i] = if reduced then 0 else (i - 1) * DEFAULTS.ClearStagger
		covers[i] = if reduced
			then 1
			else DEFAULTS.CoverScale + DEFAULTS.CoverVariation * (2 * random:NextNumber() - 1)
		starts[i] = if reduced then 0 else sign * DEFAULTS.StartRotation * (0.6 + 0.4 * random:NextNumber())
		ends[i] = if reduced then 0 else -sign * DEFAULTS.EndRotation * random:NextNumber()
	end
	local inEnd = if reduced then DEFAULTS.ReducedIn else math.max(0, count - 1) * DEFAULTS.Stagger + DEFAULTS.SplatIn
	local clearDuration = if reduced
		then DEFAULTS.ReducedClear
		else math.max(DEFAULTS.BackdropOut, math.max(0, count - 1) * DEFAULTS.ClearStagger + DEFAULTS.SplatClear)
	local waiting = params.WaitForRelease == true
	return {
		Count = count,
		Reduced = reduced,
		Delays = delays,
		ClearDelays = clearDelays,
		CoverScales = covers,
		StartRotations = starts,
		EndRotations = ends,
		InEnd = inEnd,
		Hold = hold,
		HoldEnd = if waiting then math.huge else inEnd + hold,
		ClearDuration = clearDuration,
		Waiting = waiting,
	}
end

-- Ends a WaitForRelease hold at `t` (never before InEnd + Hold). Returns the new HoldEnd.
function Timeline.release(timeline: Timeline, t: number): number
	if timeline.Waiting then
		timeline.Waiting = false
		timeline.HoldEnd = math.max(t, timeline.InEnd + timeline.Hold)
	end
	return timeline.HoldEnd
end

function Timeline.clearEnd(timeline: Timeline): number
	return timeline.HoldEnd + timeline.ClearDuration
end

function Timeline.phase(timeline: Timeline, t: number): Phase
	if t < timeline.InEnd then
		return "In"
	elseif t < timeline.HoldEnd then
		return "Hold"
	elseif t < Timeline.clearEnd(timeline) then
		return "Clear"
	end
	return "Done"
end

function Timeline.sampleSplat(timeline: Timeline, index: number, t: number): SplatSample
	local cover = timeline.CoverScales[index] or 1
	local endRotation = timeline.EndRotations[index] or 0
	if t >= timeline.HoldEnd then
		-- Clear (and Done)
		if timeline.Reduced then
			local u = clamp01((t - timeline.HoldEnd) / DEFAULTS.ReducedClear)
			return { Scale = cover, Rotation = endRotation, Transparency = u, DropY = 0 }
		end
		local c = clamp01((t - timeline.HoldEnd - (timeline.ClearDelays[index] or 0)) / DEFAULTS.SplatClear)
		local fade = clamp01((c - DEFAULTS.ClearFadeFrom) / (1 - DEFAULTS.ClearFadeFrom))
		return {
			Scale = cover * (1 - DEFAULTS.ShrinkOnClear * c),
			Rotation = endRotation,
			Transparency = quadIn(fade),
			DropY = DEFAULTS.DripDistance * quadIn(c),
		}
	end
	if timeline.Reduced then
		local u = clamp01(t / DEFAULTS.ReducedIn)
		return { Scale = cover, Rotation = endRotation, Transparency = 1 - u, DropY = 0 }
	end
	local u = clamp01((t - (timeline.Delays[index] or 0)) / DEFAULTS.SplatIn)
	if u <= 0 then
		local start = timeline.StartRotations[index] or 0
		return { Scale = DEFAULTS.StartScale, Rotation = start, Transparency = 1, DropY = 0 }
	end
	return {
		Scale = lerp(DEFAULTS.StartScale, cover, backOut(u, DEFAULTS.Overshoot)),
		Rotation = lerp(timeline.StartRotations[index] or 0, endRotation, quadOut(u)),
		Transparency = 1 - quadOut(clamp01(u / DEFAULTS.FadeInPortion)),
		DropY = 0,
	}
end

-- Backdrop transparency (0 = the screen is covered by ink).
function Timeline.sampleBackdrop(timeline: Timeline, t: number): number
	if t >= timeline.HoldEnd then
		local out = if timeline.Reduced then DEFAULTS.ReducedClear else DEFAULTS.BackdropOut
		return quadOut(clamp01((t - timeline.HoldEnd) / out))
	end
	if t >= timeline.InEnd then
		return 0
	end
	local start = if timeline.Reduced then 0 else DEFAULTS.BackdropInStart
	if t <= start then
		return 1
	end
	return 1 - quadIn(clamp01((t - start) / (timeline.InEnd - start)))
end

return Timeline
