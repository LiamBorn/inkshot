--!strict
--[[
	EquipMotion — the Equip frame's curves and timings (reference/equip_frame/PLAN.md §6), pure.
	Entrances and exits use the InkSplat presets at the game's 1/4-speed look (InkSplat.TimeScale); anything that
	answers input runs at full speed (TimeScale 1 here). Every function takes seconds since its event (<= 0 = not
	started), so specs can sample any instant.

	  EquipMotion.land(t, preset, ts?, sign?, from?) -> Pose   (InkSplat.land with a time scale)
	  EquipMotion.dry(t, ts?) -> Pose       EquipMotion.punch(t, peak?, ts?) -> number
	  EquipMotion.press(t) -> number        EquipMotion.burst(t, ts?) -> Pose
	  EquipMotion.flip(t) -> (scaleX, swapped)   EquipMotion.fly(u, from, to, rise) -> (Vector2, rotation)
	  EquipMotion.ease(value, target, dt, inTime, outTime) -> number
	  EquipMotion.T                                      the timings table
	Pose = { Scale, Rotation, Alpha }
]]

local EquipMotion = {}

EquipMotion.TimeScale = 4 -- InkSplat.TimeScale: the user's 1/4-speed ink look for decoration

EquipMotion.Presets = table.freeze({
	Splat = table.freeze({ From = 0.2, Peak = 1.12, Hit = 0.09, Settle = 0.14, Turn = 24 }),
	Panel = table.freeze({ From = 0.6, Peak = 1.04, Hit = 0.1, Settle = 0.14, Turn = 4 }),
	Stamp = table.freeze({ From = 1.6, Peak = 0.96, Hit = 0.08, Settle = 0.1, Turn = 6 }),
	Dot = table.freeze({ From = 0, Peak = 1.15, Hit = 0.06, Settle = 0.08, Turn = 0 }),
})

-- stylua: ignore
EquipMotion.T = table.freeze({
	OpenDelay = 0.55,      -- respawn: after the splat (the killer-ink hit and the border slam come first)
	Interactive = 0.15,    -- clicks work this long after the open
	SlotStagger = 0.05, CardStagger = 0.06, TileStagger = 0.035,
	HoverIn = 0.1, HoverOut = 0.12, HoverScale = 1.1, HoverLift = 6, -- 1080p px
	Fly = 0.3, FlyRise = 150, FlyTurn = -10,
	LandPunch = 1.18, SkipPunch = 1.08, ReadyPunch = 1.07, CardPunch = 1.06,
	OutlineSlide = 0.16, OutlineFrom = 0.82,
	RowTimeScale = 1.5,    -- the next category's tiles
	Flip = 0.24, FlipStagger = 0.06, ReadyStagger = 0.07,
	SkipTag = 0.9, Saved = 1.1,
	CloseTimeScale = 1.5, CloseStagger = 0.012,
	Blur = 0.3, BlurRespawn = 6, BlurJoin = 14,
})

export type Pose = { Scale: number, Rotation: number, Alpha: number }

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end
local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end
local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end
EquipMotion.outCubic = outCubic
EquipMotion.outQuart = outQuart

function EquipMotion.land(t: number, preset: any, ts: number?, sign: number?, from: number?): Pose
	local tp = t / (ts or EquipMotion.TimeScale)
	local start = if from ~= nil then from else preset.From
	local turn = -preset.Turn * (sign or 1)
	if tp <= 0 then
		return { Scale = start, Rotation = turn, Alpha = 0 }
	end
	local alpha = clamp01(tp / 0.04)
	if tp < preset.Hit then
		local u = outQuart(tp / preset.Hit)
		return { Scale = lerp(start, preset.Peak, u), Rotation = turn * (1 - 0.85 * u), Alpha = alpha }
	end
	local u = outCubic(clamp01((tp - preset.Hit) / preset.Settle))
	return { Scale = lerp(preset.Peak, 1, u), Rotation = turn * 0.15 * (1 - u), Alpha = alpha }
end

function EquipMotion.landEnd(preset: any, ts: number?): number
	return (preset.Hit + preset.Settle) * (ts or EquipMotion.TimeScale)
end

function EquipMotion.dry(t: number, ts: number?): Pose
	local tp = t / (ts or EquipMotion.TimeScale)
	if tp <= 0 then
		return { Scale = 1, Rotation = 0, Alpha = 1 }
	end
	local u = clamp01(tp / 0.16)
	u *= u
	return { Scale = 1 - 0.15 * u, Rotation = 0, Alpha = 1 - u }
end

function EquipMotion.dryEnd(ts: number?): number
	return 0.16 * (ts or EquipMotion.TimeScale)
end

function EquipMotion.punch(t: number, peak: number?, ts: number?): number
	local tp = t / (ts or 1)
	local top = peak or 1.12
	if tp <= 0 or tp >= 0.22 then
		return 1
	end
	if tp < 0.06 then
		return lerp(1, top, outQuart(tp / 0.06))
	end
	return lerp(top, 1, outCubic((tp - 0.06) / 0.16))
end

-- HudMotion.press: 0.93 -> 1.06 -> 1 in 0.26 s.
function EquipMotion.press(t: number): number
	if t <= 0 or t >= 0.26 then
		return 1
	end
	if t < 0.05 then
		return lerp(1, 0.93, outQuart(t / 0.05))
	elseif t < 0.12 then
		return lerp(0.93, 1.06, outQuart((t - 0.05) / 0.07))
	end
	return lerp(1.06, 1, outCubic((t - 0.12) / 0.14))
end

function EquipMotion.burst(t: number, ts: number?): Pose
	local tp = t / (ts or 1)
	if tp <= 0 or tp >= 0.4 then
		return { Scale = 1, Rotation = 0, Alpha = 0 }
	end
	if tp < 0.08 then
		return { Scale = lerp(0.35, 1, outQuart(tp / 0.08)), Rotation = 0, Alpha = 0.9 * clamp01(tp / 0.03) }
	end
	local u = clamp01((tp - 0.08) / 0.32)
	return { Scale = lerp(1, 1.12, outCubic(u)), Rotation = 0, Alpha = 0.9 * (1 - u * u) }
end

-- A quick-loadout flip: scale X 1 -> 0 -> 1; `swapped` once the picture should be the new one.
function EquipMotion.flip(t: number): (number, boolean)
	local d = EquipMotion.T.Flip
	if t <= 0 then
		return 1, false
	end
	if t >= d then
		return 1, true
	end
	local u = t / d
	return math.abs(math.cos(math.pi * u)), u >= 0.5
end

-- The picture's flight tile -> slot: a quadratic arc `rise` px above the higher end, ending exactly on `to`.
function EquipMotion.fly(u: number, from: Vector2, to: Vector2, rise: number): (Vector2, number)
	local k = outCubic(clamp01(u))
	local control = Vector2.new((from.X + to.X) / 2, math.min(from.Y, to.Y) - rise)
	local a = (1 - k) * (1 - k)
	local b = 2 * (1 - k) * k
	local c = k * k
	return from * a + control * b + to * c, lerp(EquipMotion.T.FlyTurn, 0, k)
end

-- A look easing toward its target (hover / selection): fast in, a little slower out.
function EquipMotion.ease(value: number, target: number, dt: number, inTime: number, outTime: number): number
	local tau = (if target > value then inTime else outTime) / 3
	local next = value + (target - value) * (1 - math.exp(-dt / math.max(tau, 1e-4)))
	if math.abs(target - next) < 1e-3 then
		return target
	end
	return next
end

------------------------------------------------------------------------------------------------
-- (2026-10-17, LoadoutSelect: reference/loadout_select/PLAN.md §7 M1-M16, build/binder/CHANGES.md) EquipViewV3's
-- numbers and curves. ADD-ONLY: nothing above this line changed. Taken from the approved mock-up
-- (reference/loadout_select/preview/src/ls.js). Pure, seconds since each event as above; ts = the InkSplat time scale a
-- part plays at (the mock-up's numbers: feedback at 1-2.2, so the screen stays quick at every death).
------------------------------------------------------------------------------------------------

-- stylua: ignore
EquipMotion.LS = table.freeze({
	-- design px (Figma LoadoutSelect 1014:147; C1 centres the rows on x 960)
	Slot = 135, SlotStep = 146, Tile = 125, TileStepX = 142, TileStepY = 146, PerRow = 5,
	-- M1 open (s after Open)
	HeaderDrop = 34, HeaderDropTime = 0.32, HeaderTs = 2, HeadingAt = 0.08, HeadingTs = 2,
	ArrowsAt = 0.2, ArrowStagger = 0.04, ArrowTs = 2,
	SlotsAt = 0.14, SlotStagger = 0.05, SlotTs = 2.2,
	TilesAt = 0.3, TilesTs = 2, TileDelay = 0.04, TileStagger = 0.03, TileFrom = 0.82, TileRise = 26, TileRiseTime = 0.28,
	TileSweepAt = 0.12, TileSweep = 0.42,
	StrokeAt = 0.42, StrokeTs = 2,
	SpawnAt = 0.36, BackAt = 0.4, HintAt = 0.5, FooterTs = 2,
	Interactive = 0.2, -- clicks count this long after the open
	-- M2 hover / M3 press / M15 slot hover
	TileHover = 0.08, TileLift = 4, TileTilt = -4, NameHover = 0.1, HoverSweep = 0.34,
	SlotHover = 0.04, SlotLift = 3, ArrowHover = 0.08, ButtonHover = 0.05, ButtonLift = 2,
	-- M4 pick flight
	FlyDelay = 0.06, Fly = 0.28, FlyRise = 120, FlyTurn = -12, FlyLift = 4,
	-- M5 landing (slime 1: a splat in the item's rarity colour, 2 drips, droplets, a thin ring)
	LandPunch = 1.14, SplatSize = 280, SplatHold = 0.5, SplatDry = 0.35, SplatFrom = 0.3, SplatDrop = 6,
	LandDroplets = 7, LandRadius = 92, RingPad = 36, LandSweepAt = 0.05, LandSweep = 0.4,
	Drips = table.freeze({
		table.freeze({ X = -34, At = 0.06, Length = 30, Width = 13 }),
		table.freeze({ X = 22, At = 0.14, Length = 22, Width = 10 }),
	}),
	DripGrow = 0.42, DripPinch = 0.13, DripFall = 0.6, DripGravity = 900,
	-- M6 pass (single-choice and SOON slots)
	AdvanceAt = 0.14, PassStagger = 0.16, PassPunch = 1.07, Tag = 0.8, TagIn = 0.12, TagOut = 0.16, TagRise = 8, TagGap = 18,
	-- M7 the stroke (slime 3: a spring that stretches like goo)
	SpringK = 420, SpringC = 30, StretchX = 0.28, StretchXSpeed = 2600, StretchY = 0.1, StretchYSpeed = 7000,
	-- M8 list swap
	SwapTs = 1.5, DryTs = 1,
	-- M9 category turn (slime 2: the heading melts, the next one stamps in over a team-ink splash)
	TurnPulseAt = 0.05, TurnPulse = 0.06, TurnAfter = 0.24, TurnSettle = 0.55,
	Melt = 0.32, MeltStretch = 0.3, MeltShrink = 0.06, MeltSlide = 14,
	MeltDrips = table.freeze({
		table.freeze({ X = -90, At = 0.04, Length = 26 }),
		table.freeze({ X = 6, At = 0.09, Length = 32 }),
		table.freeze({ X = 104, At = 0.14, Length = 38 }),
	}),
	MeltDripWidth = 10, MeltDripY = 30,
	StampAt = 0.16, StampTs = 1.6, SplashAt = 0.14, SplashSize = 420, SplashSquash = 0.42, SplashHold = 0.6, SplashDrop = 6,
	SplashDroplets = 8, SplashRadius = 190,
	RowAt = 0.1, RowOut = 80, RowOutTime = 0.3, RowIn = 70, RowInTime = 0.3, RowStagger = 0.05, RowTs = 1.6,
	StrokeDrop = 0.32, TurnTilesAt = 0.18, TurnTagsAt = 0.45,
	-- M10 all set
	ReadyAfter = 0.05, ReadyAt = 0.04, ReadyStagger = 0.07, ReadyPunch = 1.07, SpawnPunchAt = 0.2, SpawnPunch = 1.1, SpawnSweep = 0.4,
	ReadyDim = 0.6, ReadyDimTime = 0.2,
	-- M11 close
	CloseTs = 1.4, CloseStagger = 0.012, CloseSlotsAt = 0.05, CloseSlotStagger = 0.03,
	-- M12 locked press / M15 SOON press
	Shake = 0.32, ShakePx = 7, ShakeRate = 52, Toast = 1.6, ToastIn = 0.15, ToastOut = 0.3,
	-- M13 rarity looks
	BarLow = 0.72, BarRate = 2.6, ShineTime = 0.7, EpicEvery = 3, LegendaryEvery = 2, SparkleCycle = 1.2, SparkleOn = 0.6,
	-- D9 the respawn fit: a 2nd list row scales the content about the top of the pill. (2026-10-17, InkShot death screen D14:
	-- reference/deathscreen_inkshot/build/CHANGES.md) x0.82 (was x0.86): the list then ends at y 631, above the new
	-- bottom-right killer card's avatar (y 648)
	Fit = 0.82, FitPivot = 100, FitRows = 2, FitTime = 0.2,
	-- D12 locked / C5 SOON looks
	LockedShade = 0.42, SoonShade = 0.45, SoonName = 0.55,
})

-- (M7) One step of the stroke's damped spring toward `target` (design px), in fixed 1/240 s sub-steps so every frame
-- rate moves it the same way. Returns the new position and speed.
function EquipMotion.spring(x: number, v: number, target: number, dt: number, k: number?, c: number?): (number, number)
	local stiffness = k or EquipMotion.LS.SpringK
	local damping = c or EquipMotion.LS.SpringC
	local left = math.clamp(dt, 0, 0.25)
	while left > 1e-7 do
		local h = math.min(left, 1 / 240)
		local a = -stiffness * (x - target) - damping * v
		v += a * h
		x += v * h
		left -= h
	end
	return x, v
end

-- (M7) The goo stretch at `speed` design px / s: wider (up to x1.28) and flatter (down to x0.9) the faster it goes.
function EquipMotion.stretch(speed: number): (number, number)
	local L = EquipMotion.LS
	local s = math.abs(speed)
	return 1 + math.min(L.StretchX, s / L.StretchXSpeed), 1 - math.min(L.StretchY, s / L.StretchYSpeed)
end

export type DripPose = { Width: number, Height: number, Y: number, Alpha: number }

-- (M5 / M9) A drip hanging from an edge `age` s after it starts: grows down (0.42 s), pinches (0.13 s), then drops and
-- falls away (0.6 s). Y = how far its top has fallen below the edge. nil before it starts and once it is gone.
function EquipMotion.drip(age: number, length: number, width: number): DripPose?
	local L = EquipMotion.LS
	if age < 0 or age >= L.DripGrow + L.DripPinch + L.DripFall then
		return nil
	end
	if age < L.DripGrow then
		return { Width = width, Height = length * outCubic(age / L.DripGrow), Y = 0, Alpha = 1 }
	end
	if age < L.DripGrow + L.DripPinch then
		local u = (age - L.DripGrow) / L.DripPinch
		return { Width = width * (1 - 0.18 * u), Height = length * (1 + 0.15 * u), Y = 0, Alpha = 1 }
	end
	local u = age - L.DripGrow - L.DripPinch
	return { Width = width * 0.92, Height = length * 0.7, Y = length * 0.45 + L.DripGravity * u * u, Alpha = 1 - clamp01(u / L.DripFall) }
end

function EquipMotion.dripEnd(): number
	local L = EquipMotion.LS
	return L.DripGrow + L.DripPinch + L.DripFall
end

-- (M5 / M9) A slime splat `age` s after it lands: the Splat landing at full speed from x0.3, held `hold` s, then dried
-- in `dry` s (it shrinks 12 % while it fades). Alpha 0 before it starts; nil once it is gone.
function EquipMotion.splat(age: number, hold: number, dry: number?): Pose?
	local L = EquipMotion.LS
	if age < 0 then
		return { Scale = L.SplatFrom, Rotation = 0, Alpha = 0 }
	end
	local fade = clamp01((age - hold) / (dry or L.SplatDry))
	if fade >= 1 then
		return nil
	end
	local l = EquipMotion.land(age, EquipMotion.Presets.Splat, 1, 1, L.SplatFrom)
	return { Scale = l.Scale * (1 - 0.12 * fade), Rotation = l.Rotation, Alpha = l.Alpha * (1 - fade) }
end

export type MeltPose = { ScaleX: number, ScaleY: number, Y: number, Alpha: number }

-- (M9) The old heading melting away `age` s after the turn: it stretches down x1.3 from its top edge, slides 14 px and
-- fades (0.32 s). nil once it is gone.
function EquipMotion.melt(age: number): MeltPose?
	local L = EquipMotion.LS
	if age < 0 then
		return { ScaleX = 1, ScaleY = 1, Y = 0, Alpha = 1 }
	end
	local u = clamp01(age / L.Melt)
	if u >= 1 then
		return nil
	end
	local k = outCubic(u)
	return { ScaleX = 1 - L.MeltShrink * k, ScaleY = 1 + L.MeltStretch * k, Y = L.MeltSlide * k, Alpha = 1 - k }
end

-- (M6) A pass tag `age` s after it shows: its alpha (in 0.12 s, held, out 0.16 s; 0.8 s in all) and how far below its
-- spot it still is (it rises 8 px as it fades in).
function EquipMotion.tag(age: number): (number, number)
	local L = EquipMotion.LS
	if age < 0 or age >= L.Tag then
		return 0, 0
	end
	local alpha = if age < L.TagIn then age / L.TagIn elseif age > L.Tag - L.TagOut then 1 - (age - (L.Tag - L.TagOut)) / L.TagOut else 1
	return clamp01(alpha), L.TagRise * (1 - outCubic(clamp01(age / L.TagIn)))
end

-- (M12 / M15) A refused press: px sideways, `age` s after it (±7 px fading over 0.32 s).
function EquipMotion.shake(age: number): number
	local L = EquipMotion.LS
	if age < 0 or age >= L.Shake then
		return 0
	end
	return math.sin(age * L.ShakeRate) * L.ShakePx * (1 - age / L.Shake)
end

function EquipMotion.inCubic(u: number): number
	local x = clamp01(u)
	return x * x * x
end

-- (M12) The toast's alpha `age` s after it shows.
function EquipMotion.toast(age: number): number
	local L = EquipMotion.LS
	if age < 0 then
		return 0
	end
	if age < L.ToastIn then
		return age / L.ToastIn
	end
	if age < L.Toast then
		return 1
	end
	return math.max(0, 1 - (age - L.Toast) / L.ToastOut)
end

-- The list cell of tile k (1-based) of n: 5 a row, each row centred. Design px from the first row's centre.
function EquipMotion.cell(k: number, n: number): (number, number)
	local L = EquipMotion.LS
	local row = math.floor((k - 1) / L.PerRow)
	local col = (k - 1) - row * L.PerRow
	local inRow = math.min(L.PerRow, n - row * L.PerRow)
	return (col - (inRow - 1) / 2) * L.TileStepX, row * L.TileStepY
end

function EquipMotion.rows(n: number): number
	return math.max(1, math.ceil(n / EquipMotion.LS.PerRow))
end

-- (M13) The rarity looks (rank 1 Common .. 5 Legendary) at scene time t: the blurred bar's alpha (Rare and up breathe
-- 72 % -> 100 %) ...
function EquipMotion.barAlpha(rank: number, t: number): number
	local L = EquipMotion.LS
	if rank < 3 then
		return 1
	end
	return L.BarLow + (1 - L.BarLow) * (0.5 + 0.5 * math.sin(t * L.BarRate))
end

-- ... the shine crossing the name (0 -> 1 over 0.7 s; nil between shines): Epic every 3 s, Legendary every 2 s ...
function EquipMotion.shine(rank: number, t: number, phase: number?): number?
	local L = EquipMotion.LS
	if rank < 4 then
		return nil
	end
	local every = if rank >= 5 then L.LegendaryEvery else L.EpicEvery
	local u = ((t + (phase or 0)) % every) / L.ShineTime
	return if u < 1 then u else nil
end

-- ... and Legendary's sparkle i (1-3): alpha and scale.
function EquipMotion.sparkle(t: number, i: number): (number, number)
	local L = EquipMotion.LS
	local u = ((t * 0.9 + (i - 1) * 0.37) % L.SparkleCycle) / L.SparkleOn
	local v = if u < 1 then math.sin(math.pi * u) else 0
	return v, 0.3 + 0.7 * v
end

return EquipMotion
