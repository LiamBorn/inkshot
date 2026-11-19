--!strict
--[[
	MarkerMotion — the Super Jump map's marker motion (Figma InkShot "Teleporting" 994:3551; plan
	reference/teleport_inkshot/PLAN.md §3 M6-M16 and §5 A3 / A8, all ★ picks). The curves are the approved preview's
	(reference/teleport_inkshot/preview/src/tp.js, render() markers / arc / cursor sections) ported to per-frame maths,
	so the motion keeps working at any frame rate and under the death screen (no TweenService). The landing, punch and
	burst curves are the game's InkSplat kit's, played at the preview's time scales.
	Pure: every curve takes the seconds since its event (<= 0 = not started), so specs can sample any instant. Lengths
	are design px of a 1920 x 1080 screen; MapView / MarkerFx turn them into screen px.
	  M6  open: each marker falls DropHeight onto its spot (gravity), squashes (spring), the stem draws down, the key
	      cap pops (InkSplat Dot), the name fades in; MarkerMotion.dropOrder / landDelay stagger them; the ground splat
	      lands under the foot and dries to a dot (MarkerMotion.splat).
	  M7  YOU pops in (Dot). M8 idle bob. M9 hover: grow, key cap / name lift, rings. M12 pick: the well floods over the
	      charge (floodLevel / surface / bubble), the others dim. M13 refused: shake, red key cap, toast. M14 respawn:
	      punch + burst. M15 in combat: a red pulse ring. M16 close: markers pop off one after another.
	  A3  the ink arc: lobControl (INKWAVE diorama.js lobCtl), drawn in over ArcDraw, marching white dots, a landing
	      ring, ink blobs running along it during the charge. A8 the ring cursor locking onto a well or the X.
	Owner: Teleporting build, mapview-motion stream (2026-10-16). Private helper of MapController.MapView.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local InkSplat = require(script.Parent.Parent.Parent.Parent.UI.InkSplat)

export type Pose = InkSplat.Pose

export type Drop = {
	Offset: number, -- design px from the foot (negative: up)
	Alpha: number,
	Stem: number, -- 0..1 of the stem drawn (from its top down)
	Key: number, -- the key cap's pop scale
	Name: number, -- the name's alpha
}

local MarkerMotion = {}

-- Every number of the motion (design px of a 1920 x 1080 screen, seconds).
MarkerMotion.Tuning = table.freeze({
	-- M6 markers drop (from DropStart after the open, DropStagger apart)
	DropStart = 0.34,
	DropStagger = 0.06,
	DropHeight = 150,
	FallTime = 0.22,
	FadeIn = 0.06,
	SquashFrom = 0.7,
	SquashK = 380,
	SquashC = 15,
	KeyDelay = 0.05,
	KeyScale = 2, -- InkSplat time scale of the key cap's pop
	NameDelay = 0.1,
	NameFade = 0.2,
	SplatScale = 2.2, -- the ground splat's landing time scale
	SplatDryAt = 0.55,
	SplatDryTime = 0.35,
	SplatDot = 0.42, -- what is left of the splat: the ground dot
	SplatAlpha = 0.9,
	SplatWidth = 60, -- marker design px (the preview's r 30 blob), x the marker's size like the marker
	SplatSquash = 0.55, -- lying on the ground
	-- M7 YOU
	YouAt = 0.3,
	YouScale = 2.4,
	-- M8 idle bob
	Bob = 3,
	BobSpeed = 2.2, -- rad/s
	BobPhase = 1.7, -- per pin index
	BobIn = 0.5, -- s to reach full height after landing
	-- M9 hover
	HoverIn = 0.1,
	HoverOut = 0.14,
	HoverGrow = 0.13,
	KeyLift = 7,
	NameLift = 5,
	RingSize = 122, -- the ring around the 100 px well (team ink on hover, red pulse in combat)
	RingWidth = 7,
	GroundRingHz = 1.2,
	GroundRingFrom = 28,
	GroundRingGrow = 22,
	GroundRingWidth = 5,
	-- M12 pick
	DimIn = 0.12,
	DimOut = 0.2,
	Dim = 0.55, -- the other markers keep 45 %
	PickKick = -7, -- squash spring velocity
	PlanKick = -6,
	FloodOver = 1.04, -- the liquid rises a little past the top
	WaveHeight = 0.04, -- of the well
	WaveRate = 9, -- rad/s
	WaveLength = 9, -- rad per well width
	FloodDrain = 0.25, -- s to drain after a refused / cancelled pick
	-- M13 refused
	Shake = 10,
	ShakeRate = 62,
	ShakeTime = 0.34,
	KeyFlash = 0.5,
	ToastTime = 1.3,
	ToastIn = 0.1,
	ToastOut = 0.3,
	ToastRise = 12,
	ToastLift = 250, -- above the foot, x the marker's size
	-- M14 respawn
	PopPeak = 1.2,
	PopScale = 1.4,
	BurstScale = 1.6,
	BurstGrow = 1.1,
	RespawnKick = -8,
	-- M15 in combat
	CombatHz = 1.4,
	-- M16 close
	CloseStagger = 0.03,
	ClosePop = 0.18,
	ClosePeak = 1.25,
	CloseUp = 0.35, -- of ClosePop: growing to ClosePeak, then shrinking away
	-- A3 arc
	ArcDraw = 0.22,
	ArcWidth = 10,
	ArcWidthPick = 8, -- added over the charge
	ArcOutline = 22,
	ArcOutlineAlpha = 0.55,
	DotSize = 8,
	DotSpacing = 20,
	DotSpeed = 70, -- px/s toward the target
	LobMax = 170,
	LobBase = 30,
	LobPerLength = 0.4,
	LandRingHz = 1.6,
	LandRing = 30,
	LandRingGrow = 16,
	LandRingWidth = 5,
	LandFill = 22,
	LandFillGrow = 20,
	LandSquash = 0.55,
	Blobs = 5,
	BlobDelay = 0.1,
	BlobGap = 0.1,
	BlobRun = 0.5,
	BlobSize = 9,
	BlobSwell = 5,
	-- A8 ring cursor
	CursorRadius = 24,
	CursorLock = 56, -- on a well
	CursorLockClose = 64, -- on the X
	CursorPull = 0.85, -- how far a lock pulls the ring onto its target
	CursorTurn = 60, -- deg/s of the dashed ring
	CursorOutline = 11,
	CursorWidth = 6,
	CursorDot = 7,
	CursorDashes = 12,
	TrailCount = 10,
	TrailSize = 11,
	TrailShrink = 0.9,
	TrailSpeed = 60, -- px per sample for a full streak
	TrailAlpha = 0.5,
	CloseReach = 1.24, -- the X locks within this many of its radius
})

local T = MarkerMotion.Tuning

MarkerMotion.ChargeTime = PlayerConfig.SuperJump.ChargeTime -- 0.75 s: the well floods over it
MarkerMotion.Presets = InkSplat.Presets
MarkerMotion.Splats = InkSplat.Art.Splats

local function clamp(x: number, a: number, b: number): number
	return if x < a then a elseif x > b then b else x
end

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

function MarkerMotion.outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

function MarkerMotion.inOutSine(u: number): number
	return -(math.cos(math.pi * u) - 1) / 2
end

local outCubic = MarkerMotion.outCubic
local inOutSine = MarkerMotion.inOutSine

-- InkSplat's landing at the preview's time scale `ts` (the kit plays at InkSplat.TimeScale).
function MarkerMotion.land(t: number, preset: InkSplat.Preset, ts: number): Pose
	return InkSplat.land(t * InkSplat.TimeScale / ts, preset)
end

function MarkerMotion.punch(t: number, peak: number, ts: number): number
	return InkSplat.punch(t * InkSplat.TimeScale / ts, peak)
end

function MarkerMotion.burst(t: number, ts: number): Pose
	return InkSplat.burst(t * InkSplat.TimeScale / ts)
end

-- A press: 0.93 -> 1.06 -> 1 (HudMotion.press), `ts` slower.
function MarkerMotion.press(t: number, ts: number): number
	local tp = t / ts
	if tp <= 0 or tp >= 0.26 then
		return 1
	end
	if tp < 0.05 then
		return lerp(1, 0.93, 1 - (1 - tp / 0.05) ^ 4)
	end
	if tp < 0.12 then
		return lerp(0.93, 1.06, 1 - (1 - (tp - 0.05) / 0.07) ^ 4)
	end
	return lerp(1.06, 1, outCubic((tp - 0.12) / 0.14))
end

-- A damped spring stepped in fixed 1/240 s sub-steps (the preview's Spring), so every frame rate lands alike.
function MarkerMotion.stepSpring(x: number, v: number, target: number, k: number, c: number, dt: number): (number, number)
	local left = clamp(dt, 0, 0.1)
	while left > 1e-7 do
		local h = math.min(left, 1 / 240)
		local a = -k * (x - target) - c * v
		v += a * h
		x += v * h
		left -= h
	end
	return x, v
end

-- A value easing toward `target`, in `inTime` going up and `outTime` going down (about 95 % there).
function MarkerMotion.stepEase(v: number, target: number, inTime: number, outTime: number, dt: number): number
	local tau = (if target > v then inTime else outTime) / 3
	v += (target - v) * (1 - math.exp(-math.max(dt, 0) / math.max(tau, 1e-4)))
	if math.abs(target - v) < 1e-4 then
		v = target
	end
	return v
end

-- The squash spring's height factor -> its width factor (the volume stays).
function MarkerMotion.squashWidth(height: number): number
	return 1 / math.sqrt(math.max(0.3, height))
end

-- M6: the drop order of pin `index` among `mates` teammates: teammates 1-3, the base, then 4, 5 ... (0 = first).
function MarkerMotion.dropOrder(index: number, mates: number): number
	if index == 0 then
		return math.min(3, mates)
	end
	return if index <= 3 then index - 1 else index
end

-- M6: seconds after the open when marker number `order` starts falling.
function MarkerMotion.landDelay(order: number): number
	return T.DropStart + order * T.DropStagger
end

-- M6: a marker `age` s after it started falling (math.huge: at rest).
function MarkerMotion.drop(age: number): Drop
	local fall = clamp(age / T.FallTime, 0, 1)
	return {
		Offset = -T.DropHeight * (1 - fall * fall),
		Alpha = clamp(age / T.FadeIn, 0, 1),
		Stem = clamp(fall * 1.2 - 0.2, 0, 1),
		Key = MarkerMotion.land(age - T.KeyDelay, InkSplat.Presets.Dot, T.KeyScale).Scale,
		Name = clamp((age - T.NameDelay) / T.NameFade, 0, 1),
	}
end

-- M6: the ground splat under a marker `age` s after its fall started: it lands, then dries to the ground dot.
-- Returns its scale (of SplatWidth), alpha and turn (degrees).
function MarkerMotion.splat(age: number): (number, number, number)
	if age < 0 then
		return 0, 0, 0
	end
	local pose = MarkerMotion.land(age, InkSplat.Presets.Splat, T.SplatScale)
	local dry = if age > T.SplatDryAt then lerp(1, T.SplatDot, outCubic(clamp((age - T.SplatDryAt) / T.SplatDryTime, 0, 1))) else 1
	return pose.Scale * dry, pose.Alpha * T.SplatAlpha, pose.Rotation
end

-- M7: the YOU marker `age` s after the open (scale, alpha).
function MarkerMotion.you(age: number): (number, number)
	local pose = MarkerMotion.land(age - T.YouAt, InkSplat.Presets.Dot, T.YouScale)
	return pose.Scale, pose.Alpha
end

-- M8: the idle bob (design px, up negative) of pin `index` at `now`, `since` s after it landed (it eases in).
function MarkerMotion.bob(now: number, index: number, since: number): number
	return T.Bob * math.sin(now * T.BobSpeed + index * T.BobPhase) * clamp(since / T.BobIn, 0, 1)
end

-- M9: the well ring while hovered (`hover` 0..1): scale, alpha.
function MarkerMotion.hoverRing(hover: number): (number, number)
	return 0.92 + 0.08 * hover, 0.95 * hover
end

-- M15: the red pulse ring while in combat: scale, alpha.
function MarkerMotion.combatRing(now: number): (number, number)
	local pulse = (now * T.CombatHz) % 1
	return 0.9 + 0.35 * pulse, 0.9 * (1 - pulse)
end

-- M9: the pulsing ground ring under a hovered marker: radius (design px, before the marker size), alpha.
function MarkerMotion.groundRing(now: number, hover: number): (number, number)
	local phase = (now * T.GroundRingHz) % 1
	return T.GroundRingFrom + T.GroundRingGrow * phase, hover * (1 - phase) * 0.9
end

-- M12: the pick's progress over the charge (0..1).
function MarkerMotion.pickProgress(age: number): number
	return clamp(age / MarkerMotion.ChargeTime, 0, 1)
end

-- M12: how full the well is (of its height, from the bottom) `age` s after the pick.
function MarkerMotion.floodLevel(age: number): number
	return T.FloodOver * inOutSine(MarkerMotion.pickProgress(age))
end

-- M12: the liquid's surface (of the well's height, from its top) at `x` (0..1 across) for a fill `level`.
function MarkerMotion.surface(level: number, x: number, now: number): number
	return 1 - level + T.WaveHeight * math.sin(now * T.WaveRate + x * T.WaveLength)
end

-- M12: bubble `k` (1..3) rising in the liquid: x, y (of the well), alpha (the ability cooldown's bubbles).
function MarkerMotion.bubble(now: number, k: number, level: number): (number, number, number)
	local phase = (now * (0.55 + 0.12 * k) + k * 0.37) % 1
	local x = 0.2 + 0.3 * (k - 1) + 0.06 * math.sin(now * 2 + k)
	local y = 1 - 0.08 - phase * math.max(0, level - 0.16)
	local alpha = if level > 0.22 then 0.9 * math.sin(phase * math.pi) else 0
	return x, y, alpha
end

-- M13: the refused pick's shake (design px) `age` s after it.
function MarkerMotion.shake(age: number): number
	if age < 0 or age >= T.ShakeTime then
		return 0
	end
	return T.Shake * math.sin(age * T.ShakeRate) * (1 - age / T.ShakeTime)
end

-- M13: the toast `age` s after a refusal: alpha, rise (design px).
function MarkerMotion.toast(age: number): (number, number)
	if age < 0 or age >= T.ToastTime then
		return 0, 0
	end
	local alpha = clamp(age / T.ToastIn, 0, 1) * (1 - clamp((age - (T.ToastTime - T.ToastOut)) / T.ToastOut, 0, 1))
	return alpha, T.ToastRise * outCubic(clamp(age / 0.25, 0, 1))
end

-- M13: what the toast says for a refused pin (nil: no toast). `status` is TargetPins' (respawn seconds, "X", "↑").
function MarkerMotion.toastText(alive: boolean, jumping: boolean, status: string): string?
	if not alive then
		local seconds = tonumber(status)
		return if seconds ~= nil then string.format("Respawning in %d", seconds) else "Splatted"
	end
	if jumping then
		return "Super jumping"
	end
	return nil
end

-- M14: a respawned marker `age` s after it came back: scale punch, and the burst under it (scale, alpha).
function MarkerMotion.respawn(age: number): (number, number, number)
	local burst = MarkerMotion.burst(age, T.BurstScale)
	return MarkerMotion.punch(age, T.PopPeak, T.PopScale), burst.Scale * T.BurstGrow, burst.Alpha
end

-- M16: seconds between two markers popping off, squeezed so `count` of them finish within `closeTime`.
function MarkerMotion.closeStagger(count: number, closeTime: number): number
	local room = math.max(0, closeTime - T.ClosePop - 0.02)
	return math.min(T.CloseStagger, room / math.max(1, count - 1))
end

-- M16: a marker `age` s after its pop-off started: x1.25, then gone (scale, alpha).
function MarkerMotion.popOff(age: number): (number, number)
	local u = clamp(age / T.ClosePop, 0, 1)
	if u <= 0 then
		return 1, 1
	end
	if u < T.CloseUp then
		return lerp(1, T.ClosePeak, outCubic(u / T.CloseUp)), 1
	end
	local v = (u - T.CloseUp) / (1 - T.CloseUp)
	return T.ClosePeak * (1 - v * v), 1 - v
end

-- A3: the arc's control point from (x0, y0) to (x1, y1) (INKWAVE src/ui/diorama.js lobCtl): a lob bowed out to
-- the side facing up the screen. `scale` = screen px per design px.
function MarkerMotion.lobControl(x0: number, y0: number, x1: number, y1: number, scale: number): (number, number)
	local dx, dy = x1 - x0, y1 - y0
	local length = math.sqrt(dx * dx + dy * dy)
	if length < 1e-6 then
		length = 1
	end
	local nx, ny = -dy / length, dx / length
	if ny > 0 or (ny == 0 and nx < 0) then
		nx, ny = -nx, -ny
	end
	local lift = math.min(T.LobMax * scale, length * T.LobPerLength + T.LobBase * scale)
	return (x0 + x1) / 2 + nx * lift, (y0 + y1) / 2 + ny * lift - lift * 0.25
end

-- A3: how much of the arc is drawn `age` s after its target changed (0..1).
function MarkerMotion.arcIn(age: number): number
	return outCubic(clamp(age / T.ArcDraw, 0, 1))
end

-- The quadratic Bezier (p0, c, p1) at t.
function MarkerMotion.bezier(x0: number, y0: number, cx: number, cy: number, x1: number, y1: number, t: number): (number, number)
	local u = 1 - t
	return u * u * x0 + 2 * u * t * cx + t * t * x1, u * u * y0 + 2 * u * t * cy + t * t * y1
end

-- A3: the part of the curve from 0 to `u` as its own quadratic: control point and end point.
function MarkerMotion.subCurve(x0: number, y0: number, cx: number, cy: number, x1: number, y1: number, u: number): (number, number, number, number)
	local ex, ey = MarkerMotion.bezier(x0, y0, cx, cy, x1, y1, u)
	return lerp(x0, cx, u), lerp(y0, cy, u), ex, ey
end

-- A3: the arc width (design px) at pick progress `pick` (it thickens over the charge).
function MarkerMotion.arcWidth(pick: number): number
	return T.ArcWidth + T.ArcWidthPick * pick
end

-- A3: the marching dots' distances along an arc `total` px long (`spacing` apart, moving `speed` px/s).
function MarkerMotion.dotDistances(total: number, spacing: number, speed: number, now: number, limit: number): { number }
	local list: { number } = {}
	if spacing <= 0 then
		return list
	end
	local distance = (now * speed) % spacing
	while distance < total and #list < limit do
		table.insert(list, distance)
		distance += spacing
	end
	return list
end

-- A3: the landing ring under the target: ring radius, ring alpha, fill radius, fill alpha (design px; drawn-in `u`,
-- pick progress `pick`).
function MarkerMotion.landRing(now: number, u: number, pick: number): (number, number, number, number)
	local phase = (now * T.LandRingHz) % 1
	return T.LandRing + T.LandRingGrow * phase, u * (1 - phase), T.LandFill + T.LandFillGrow * pick, u * (0.45 + 0.4 * pick)
end

-- A3 / M12: ink blob `i` (1..Blobs) running along the arc `age` s after the pick: where it is (0..1 along the arc)
-- and its radius (design px), or nil while it isn't on the arc.
function MarkerMotion.blob(age: number, i: number): (number?, number)
	local u = clamp((age - T.BlobDelay - (i - 1) * T.BlobGap) / T.BlobRun, 0, 1)
	if u <= 0 or u >= 1 then
		return nil, 0
	end
	return u, T.BlobSize + T.BlobSwell * math.sin(u * math.pi)
end

-- A8: the ring cursor's radius (design px) for a lock 0..1 (`onClose`: locked on the X) and a click `pressAge` s ago.
function MarkerMotion.cursorRadius(lock: number, onClose: boolean, pressAge: number): number
	return lerp(T.CursorRadius, if onClose then T.CursorLockClose else T.CursorLock, lock) * MarkerMotion.press(pressAge, 0.8)
end

-- A8: trail dot `i` (1..TrailCount): radius (design px) and alpha for a sample `speed` px from the cursor.
function MarkerMotion.trail(i: number, speed: number, lock: number): (number, number)
	local radius = T.TrailSize - (i - 1) * T.TrailShrink
	return radius, (1 - lock) * clamp(speed / T.TrailSpeed, 0, 1) * T.TrailAlpha * (1 - (i - 1) / T.TrailCount)
end

return table.freeze(MarkerMotion)
