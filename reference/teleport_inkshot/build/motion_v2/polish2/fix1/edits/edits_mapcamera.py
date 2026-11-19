"""Polish 2 fix round 1: MapCamera edit pairs (exact strings, multi_edit order). Base = polish fix round 2 (live)."""

EDITS = [
    # 1. header: the look-up handling
    (
        """\t    base no longer flips the view; a gameplay view looking up (Crane.UpFrom..UpTo) tips evenly. The roll goes from""",
        """\t    base no longer flips the view; a gameplay view looking up (Crane.UpFrom..UpTo) tips toward the stage early
\t    (Crane.TipBy) and hands back to the look-at pitch (Crane.TipBackFrom..TipBackTo), so it neither whips nor loses
\t    the stage (polish 2 fix round 1). The roll goes from""",
    ),
    # 2. the Crane knobs
    (
        """	-- a gameplay view pitched from UpFrom to UpTo radians (looking up) blends the pitch to craneWeight's even tip (the
	-- lens passing the look point's height swung it over 100 degrees in a few frames)
	UpFrom = math.rad(-15),
	UpTo = math.rad(30),
})""",
        """	-- a gameplay view pitched from UpFrom to UpTo radians (looking up) blends the pitch to the tip below (the lens passing
	-- the look point's height swung it over 100 degrees in a few frames)
	UpFrom = math.rad(-15),
	UpTo = math.rad(30),
	-- (polish 2 fix round 1) that tip: from the gameplay camera's pitch to the stage pose's by TipBy of open factor
	-- (smoothstep; a swing past TipSpan radians takes proportionally longer), handed back to the look-at pitch from
	-- TipBackFrom to TipBackTo x that open factor. The stage comes into view as the lens rises, as from a level view (polish
	-- 2's even tip over the whole crane lost it below the bottom edge from about 0 degrees up)
	TipBy = 0.45,
	TipSpan = math.rad(90),
	TipBackFrom = 0.7,
	TipBackTo = 1.2,
})""",
    ),
    # 3. the uneased open factor as a helper (craneWeight unchanged)
    (
        """function MapCamera.craneWeight(e: number): number
	local t = math.clamp(finite(e, 0), 0, 1)
	local k = if t < 0.5 then (t / 4) ^ (1 / 3) else 1 - (2 * (1 - t)) ^ (1 / 3) / 2
	return k * k * (3 - 2 * k)
end""",
        """-- (polish 2 fix round 1) the open factor behind MapCursor.ease's cubic (its inverse) at eased open factor `t` (0..1)
local function openOf(t: number): number
	return if t < 0.5 then (t / 4) ^ (1 / 3) else 1 - (2 * (1 - t)) ^ (1 / 3) / 2
end

function MapCamera.craneWeight(e: number): number
	local k = openOf(math.clamp(finite(e, 0), 0, 1))
	return k * k * (3 - 2 * k)
end""",
    ),
    # 4. framedBlend's comment
    (
        """	  * the pitch is the look direction's elevation; a gameplay view looking up (Crane.UpFrom..UpTo) blends it to
	    craneWeight's even tip;""",
        """	  * the pitch is the look direction's elevation; a gameplay view looking up (Crane.UpFrom..UpTo) blends it to a tip
	    from the gameplay camera's pitch to the stage pose's by Crane.TipBy of open factor, handed back to the elevation
	    from Crane.TipBackFrom to TipBackTo x that (polish 2 fix round 1: the even tip over the whole crane looked out
	    over the stage and tipped down late);""",
    ),
    # 5. the pitch
    (
        """	local up = smooth(CRANE.UpFrom, CRANE.UpTo, fromPitch)
	if up > 0 then
		pitch = lerp(pitch, lerp(fromPitch, toPitch, w), up) -- a gameplay view looking up tips evenly
	end""",
        """	local up = smooth(CRANE.UpFrom, CRANE.UpTo, fromPitch)
	if up > 0 then
		-- a gameplay view looking up tips toward the stage early, then hands back to the elevation (polish 2 fix round 1)
		local open = openOf(t)
		local by = CRANE.TipBy * math.max(1, math.abs(toPitch - fromPitch) / CRANE.TipSpan)
		local tip = lerp(fromPitch, toPitch, smooth(0, by, open))
		pitch = lerp(pitch, tip, up * (1 - smooth(CRANE.TipBackFrom * by, CRANE.TipBackTo * by, open)))
	end""",
    ),
]
