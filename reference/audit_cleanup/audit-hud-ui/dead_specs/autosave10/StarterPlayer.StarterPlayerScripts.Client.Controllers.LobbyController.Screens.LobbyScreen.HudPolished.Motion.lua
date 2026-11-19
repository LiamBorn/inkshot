--!strict
--[[
	LobbyScreen.HudPolished.Motion (2026-11-02, LobbyHUDNewPolished build; reference/lobby_hud_polished/PLAN.md §6
	M1-M16, build/CONTRACT.md §3.1) — the pure motion maths of the polished lobby HUD, ported number for number from the
	plan's preview engine (reference/lobby_hud_polished/preview/hud.js, the code that rendered the videos). Every value is
	a function of the time since its cue, so specs sample any instant. Splats land at the kit's 1/4 speed (InkSplat
	presets, the preview's ts 4; small dots ts 3; feedback rings and drops ts 1-1.8); hover, press and keys answer at full
	speed (the user's 10-09 rule).

	Easing: lerp, clamp, u01, outQuart, outCubic, inCubic, inOutSine, inOutCubic, outBack(u, s), ease(name, u)
	Curves: wob(t, amp, hz, decay), shake(t, dur, amp, hz), pop(t, dur, from, peak), quick(t) (M2),
	  land(t, preset, ts, sign, turn) -> (scale, rotation, alpha), dry(t, ts) -> (scale, alpha), punch(t, peak, ts),
	  burst(t, ts) -> (scale, alpha) (an ink ring), press(t) (0.93 -> 1.06 -> 1), drop(t, d, radius, o, ts) -> DropPose?
	Tweens without TweenService (deterministic): val(v), valAt(v, t), valTo(v, to, dur, t, ease?, delay?)
	The light (M4): glideX, glideStretch, glideSettle, weights(x, xs)
	SPAWN (M3, M6, M7): breath, bob, drip(c) -> (stretch, fallAge?), squash(t)
	Coins / gems (M9): coinFlip, plusFloat, twinkle; badges (M10): nudge
	Timings: Motion.Open (M1), Motion.Quick (M2), Motion.Exit (M15), Motion.Focus (M14), Motion.Light (M4), Motion.Spawn,
	  openingEnd(), exitEnd()
	Owner: lhp-hud (LobbyHUDNewPolished build), 2026-11-02.
]]

local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.Parent.UI.InkSplat) -- Client.UI

local Motion = {}

export type Preset = InkSplat.Preset
export type Val = { From: number, To: number, At: number, Dur: number, Ease: string, Delay: number }
export type DropPose = { X: number, Y: number, Width: number, Height: number, Rotation: number, Alpha: number }

Motion.Tabs = table.freeze({ "Loadout", "Inventory", "Shop", "Gamemodes", "Pass" }) -- left to right
Motion.Presets = InkSplat.Presets
Motion.Hidden = 0.001

-- ------------------------------------------------------------------ easing
local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end
local function clamp(x: number, a: number?, b: number?): number
	return math.max(a or 0, math.min(b or 1, x))
end
local function u01(t: number, d: number): number
	if d <= 0 then
		return if t >= 0 then 1 else 0
	end
	return clamp(t / d, 0, 1)
end
local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end
local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end
local function inCubic(u: number): number
	return u * u * u
end
local function inOutSine(u: number): number
	return -(math.cos(math.pi * u) - 1) / 2
end
local function inOutCubic(u: number): number
	return if u < 0.5 then 4 * u * u * u else 1 - (-2 * u + 2) ^ 3 / 2
end
local function outBack(u: number, s: number?): number
	local k = s or 1.70158
	return 1 + (k + 1) * (u - 1) ^ 3 + k * (u - 1) ^ 2
end

Motion.lerp = lerp
Motion.clamp = clamp
Motion.u01 = u01
Motion.outQuart = outQuart
Motion.outCubic = outCubic
Motion.inCubic = inCubic
Motion.inOutSine = inOutSine
Motion.inOutCubic = inOutCubic
Motion.outBack = outBack

function Motion.ease(name: string, u: number): number
	if name == "outCubic" then
		return outCubic(u)
	elseif name == "inCubic" then
		return inCubic(u)
	elseif name == "inOutCubic" then
		return inOutCubic(u)
	elseif name == "outQuart" then
		return outQuart(u)
	elseif name == "inOutSine" then
		return inOutSine(u)
	elseif name == "outBack" then
		return outBack(u, 1.4)
	end
	return u
end

-- ------------------------------------------------------------------ curves (hud.js)
function Motion.wob(t: number, amp: number, hz: number?, decay: number?): number
	if t <= 0 then
		return 0
	end
	return amp * math.exp(-(decay or 6) * t) * math.sin(2 * math.pi * (hz or 5) * t)
end

function Motion.shake(t: number, dur: number, amp: number, hz: number?): number
	if t <= 0 or t >= dur then
		return 0
	end
	return amp * (1 - t / dur) * math.sin(2 * math.pi * (hz or 13) * t)
end

-- 0 -> peak -> 1 (or from -> peak -> 1) over dur: 55 % to the peak (outQuart), the rest settles (outCubic)
function Motion.pop(t: number, dur: number?, from: number?, peak: number?): number
	local d = dur or 0.3
	local f = from or 0
	local p = peak or 1.15
	if t <= 0 then
		return f
	end
	local u = t / d
	if u >= 1 then
		return 1
	end
	if u < 0.55 then
		return lerp(f, p, outQuart(u / 0.55))
	end
	return lerp(p, 1, outCubic((u - 0.55) / 0.45))
end

-- (M2) back from a menu: x0.15 -> 1 in 0.26 s, outBack 1.6 (sits at x0.15 until its delay is over)
function Motion.quick(t: number): number
	if t <= 0 then
		return 0.15
	elseif t >= 0.26 then
		return 1
	end
	return lerp(0.15, 1, outBack(t / 0.26, 1.6))
end

-- An ink landing `t` real seconds after it starts, at `ts` times the plan's speed (4 = the kit's 1/4 speed): scale,
-- rotation (degrees to add), alpha.
function Motion.land(t: number, preset: Preset, ts: number?, sign: number?, turn: number?): (number, number, number)
	local tp = t / (ts or 4)
	local tr = -(if turn ~= nil then turn else preset.Turn) * (sign or 1)
	if tp <= 0 then
		return preset.From, tr, 0
	end
	local a = clamp(tp / 0.04)
	if tp < preset.Hit then
		local u = outQuart(tp / preset.Hit)
		return lerp(preset.From, preset.Peak, u), tr * (1 - 0.85 * u), a
	end
	local u = outCubic(clamp((tp - preset.Hit) / preset.Settle))
	return lerp(preset.Peak, 1, u), tr * 0.15 * (1 - u), a
end

function Motion.landEnd(preset: Preset, ts: number?): number
	return (preset.Hit + preset.Settle) * (ts or 4)
end

-- leaving: shrinks to x0.85 while it fades (0.16 plan s)
function Motion.dry(t: number, ts: number?): (number, number)
	local tp = t / (ts or 4)
	if tp <= 0 then
		return 1, 1
	end
	local u = clamp(tp / 0.16)
	u *= u
	return 1 - 0.15 * u, 1 - u
end

function Motion.dryEnd(ts: number?): number
	return 0.16 * (ts or 4)
end

-- a reaction: 1 -> peak -> 1 (0.06 + 0.16 plan s)
function Motion.punch(t: number, peak: number?, ts: number?): number
	local tp = t / (ts or 4)
	if tp <= 0 or tp >= 0.22 then
		return 1
	end
	local top = peak or 1.12
	if tp < 0.06 then
		return lerp(1, top, outQuart(tp / 0.06))
	end
	return lerp(top, 1, outCubic((tp - 0.06) / 0.16))
end

-- an ink ring: lands x0.35 -> 1, spreads to x1.12 while it fades (alpha 0 outside)
function Motion.burst(t: number, ts: number?): (number, number)
	local tp = t / (ts or 4)
	if tp <= 0 or tp >= 0.4 then
		return 1, 0
	end
	if tp < 0.08 then
		return lerp(0.35, 1, outQuart(tp / 0.08)), 0.9 * clamp(tp / 0.03)
	end
	local u = clamp((tp - 0.08) / 0.32)
	return lerp(1, 1.12, outCubic(u)), 0.9 * (1 - u * u)
end

function Motion.burstEnd(ts: number?): number
	return 0.4 * (ts or 4)
end

-- a press (M5, M8): 0.93 -> 1.06 -> 1 in 0.26 s
function Motion.press(t: number): number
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

-- One droplet of a spray `t` real seconds after it launched (nil: not out yet or gone), radius in design px.
function Motion.drop(t: number, d: InkSplat.Drop, radius: number, o: { [string]: any }?, ts: number?): DropPose?
	local opt = o or {}
	local tp = t / (ts or 4) - d.Delay
	local fade = opt.Fade or 0.3
	if tp <= 0 or tp >= d.Hold + fade then
		return nil
	end
	local slow = math.exp(-(opt.Drag or 14) * tp)
	local r = radius * ((if opt.Start ~= nil then opt.Start else 0.9) + d.Distance * (1 - slow))
	local stretch = 1 + 1.4 * slow
	local grow = if tp < 0.05 then lerp(0.5, 1, tp / 0.05) else 1
	local alpha = 1
	if tp > d.Hold then
		local u = clamp((tp - d.Hold) / fade)
		alpha = 1 - u
		grow *= 1 - 0.5 * u
	end
	return {
		X = math.cos(d.Angle) * r,
		Y = math.sin(d.Angle) * r * (opt.Squash or 1) + (opt.Gravity or 0) * tp * tp,
		Width = d.Size * grow * stretch,
		Height = d.Size * grow / math.sqrt(stretch),
		Rotation = math.deg(d.Angle),
		Alpha = alpha,
	}
end

function Motion.dropEnd(d: InkSplat.Drop, o: { [string]: any }?, ts: number?): number
	local opt = o or {}
	return (d.Delay + d.Hold + (opt.Fade or 0.3)) * (ts or 4)
end

-- ------------------------------------------------------------------ tweens without TweenService
function Motion.val(v: number): Val
	return { From = v, To = v, At = -1e9, Dur = 0, Ease = "linear", Delay = 0 }
end

function Motion.valAt(v: Val, t: number): number
	local age = t - v.At - v.Delay
	if age <= 0 then
		return v.From
	end
	if v.Dur <= 0 or age >= v.Dur then
		return v.To
	end
	return lerp(v.From, v.To, Motion.ease(v.Ease, age / v.Dur))
end

-- Starts a tween from the value `t` shows now (a change mid-tween continues smoothly).
function Motion.valTo(v: Val, to: number, dur: number, t: number, ease: string?, delay: number?)
	if v.To == to and t >= v.At then
		return
	end
	v.From = Motion.valAt(v, t)
	v.To = to
	v.At = t
	v.Dur = dur
	v.Ease = ease or "outCubic"
	v.Delay = delay or 0
end

function Motion.valSet(v: Val, value: number)
	v.From = value
	v.To = value
	v.At = -1e9
	v.Dur = 0
	v.Delay = 0
end

-- ------------------------------------------------------------------ timings
-- (M1) the full opening, seconds after PlayIntro (about 1.9 s)
Motion.Open = table.freeze({
	BarRise = 150, -- design px, 0.45 s outBack 1.3
	BarTime = 0.45,
	TabLand = table.freeze({ Shop = 0.1, Inventory = 0.18, Gamemodes = 0.18, Loadout = 0.26, Pass = 0.26 }),
	TabSign = table.freeze({ Loadout = -1, Inventory = 1, Shop = -1, Gamemodes = 1, Pass = -1 }),
	RingAfter = 0.27, -- s after a land: Splat.Hit x 4 x 0.75, the ink ring + drops
	LabelAfter = 0.25, -- s after its icon's land: the label fades in over 0.2 s
	LabelFade = 0.2,
	Light = 0.42, -- the lit splat lands (Dot x3), its glow fades in over 0.4 s from +0.05
	GlowFade = 0.4,
	Spawn = 0.42, -- SPAWN lands (Splat x4) + a lime ring (118 px) + 8 drops
	SpawnTitle = 0.86, -- SPAWN's title stamps x1.35 -> 0.95 -> 1 (0.3 s)
	Coins = 0.5, -- the rows slide in 90 px from the left (0.35 s outCubic)
	Gems = 0.58,
	RowSlide = 90,
	RowTime = 0.35,
	CountAfter = 0.2, -- s after a row starts, its number counts up from 0 (0.6 s outCubic)
	CountTime = 0.6,
	Me = 0.62, -- the party squares (Dot x3)
	Invite = 0.7,
	Badges = 1.1, -- + 0.06 per tab (Dot x3)
	BadgeStep = 0.06,
	Corner = 0.5, -- the top bar lands at +0.50, the status line +0.55, the players +0.60 (HudCorner)
	Shine = 2.0, -- SPAWN's first shine sweep
})

-- (M2) back from a menu: delays per group
Motion.Quick = table.freeze({ Hotbar = 0, Spawn = 0.04, Currency = 0.07, Party = 0.07, Corner = 0.09, Time = 0.26 })

-- (M15) the deploy exit: the tabs drop edges first, the bar follows, the coins slide out, the squares dry, SPAWN last
Motion.Exit = table.freeze({
	TabDelay = table.freeze({ Loadout = 0, Pass = 0, Inventory = 0.05, Gamemodes = 0.05, Shop = 0.1 }),
	TabDrop = 170, -- design px, 0.4 s inCubic
	TabTime = 0.4,
	BarDelay = 0.12, -- the bar follows: 160 px in 0.35 s inCubic
	BarDrop = 160,
	BarTime = 0.35,
	CurrencyDelay = 0.05, -- the coins slide out left (far enough to leave the screen: no fades without CanvasGroups)
	CurrencySlide = 320,
	CurrencyTime = 0.3,
	PartyDelay = 0.08, -- the squares dry (dry x2)
	SpawnDelay = 0.25, -- SPAWN dries last (dry x2: 0.32 s)
	DryTs = 2,
})

-- (M14) the focus step-back while the Equip frame is open over the lobby
Motion.Focus = table.freeze({
	In = 0.3, -- s, outCubic
	Out = 0.25,
	Sink = 170, -- design px the bar sinks (below the screen edge)
	Slide = 70, -- design px the coin rows slide left (and shrink away)
	Shrink = 0.25, -- the squares shrink by this much (and go)
	Pulse = 0.035, -- SPAWN pulses x1.035 ...
	PulsePeriod = 0.9, -- ... every 0.9 s: it confirms
	Scrim = 0.5, -- the scrim's strength
	Corner = 0.3, -- the top right fades to 30 % (HudCorner)
})

-- (M4) the lit splat
Motion.Light = table.freeze({
	Glide = 0.26, -- s, outBack 1.25
	Overshoot = 1.25,
	Stretch = 0.3, -- up to x1.3 wide on the way (x1 / 1.3^0.6 = x0.85 tall)
	StretchSpan = 115, -- design px of travel for the full stretch
	Settle = 0.07, -- +-7 % wobble, 6 Hz, decay 7
	SettleHz = 6,
	SettleDecay = 7,
	Back = 0.5, -- s off the bar before the light goes back to its rest tab (D1)
	Lift = 24.5, -- design px the lit icon rises
	Dim = 0.27, -- a dim icon's opacity
	Change = 0.16, -- s: icon / label lit <-> dim, outCubic
})

-- SPAWN (M3, M6, M7)
Motion.Spawn = table.freeze({
	HoverIn = 0.18,
	HoverOut = 0.16,
	HoverScale = 0.06,
	HoverLift = 4, -- design px
	Breath = 0.016, -- +-1.6 % ...
	BreathPeriod = 2.2, -- ... every 2.2 s
	QueuedBreath = 0.03,
	QueuedPeriod = 0.7,
	ShinePeriod = 2.0, -- a 0.8 s linear pass every 2 s
	ShinePass = 0.8,
	QueuedShinePeriod = 0.9,
	QueuedShinePass = 0.55,
	DripCycle = 1.4, -- s, the second drop half a cycle later
	DripStretch = 0.62, -- s down to x1.6 (it lets go)
	DripSnap = 0.12, -- s back up to x0.78
	DripGravity = 1100, -- design px / s^2
	DripSpeed = 30, -- design px / s when it lets go
	DripFall = 0.5, -- s a fallen drop is drawn
	BarTop = 960, -- design y: a falling drop goes behind the bar here
	SpawningFit = 0.72, -- "SPAWNING..." shrinks to fit
})

-- ------------------------------------------------------------------ the light (M4, D15)
-- The light's x (design px from its rest slot) gliding from `from` to `to` (outBack 1.25 over `dur`).
function Motion.glideX(from: number, to: number, at: number, dur: number, t: number): number
	if dur <= 0 then
		return to
	end
	return lerp(from, to, outBack(u01(t - at, dur), Motion.Light.Overshoot))
end

-- Taffy stretch while it travels: (x scale, y scale)
function Motion.glideStretch(from: number, to: number, at: number, dur: number, t: number): (number, number)
	if dur <= 0 then
		return 1, 1
	end
	local p = u01(t - at, dur)
	local stretch = 1 + Motion.Light.Stretch * math.sin(math.pi * p) * clamp(math.abs(to - from) / Motion.Light.StretchSpan)
	return stretch, 1 / stretch ^ 0.6
end

-- The settle wobble after the glide: (x factor, y factor)
function Motion.glideSettle(at: number, dur: number, t: number): (number, number)
	if dur <= 0 then
		return 1, 1
	end
	local w = Motion.wob(t - at - dur, Motion.Light.Settle, Motion.Light.SettleHz, Motion.Light.SettleDecay)
	return 1 + w, 1 - w
end

-- Ink weights by position: the two tabs either side of x share the light (sums to 1).
function Motion.weights(x: number, xs: { number }): { number }
	local out = table.create(#xs, 0)
	local n = #xs
	if n == 0 then
		return out
	end
	local cx = clamp(x, xs[1], xs[n])
	for i = 1, n - 1 do
		if cx >= xs[i] and cx <= xs[i + 1] then
			local span = xs[i + 1] - xs[i]
			local w = if span > 0 then (cx - xs[i]) / span else 0
			out[i] = 1 - w
			out[i + 1] = w
			return out
		end
	end
	out[if cx <= xs[1] then 1 else n] = 1
	return out
end

-- ------------------------------------------------------------------ SPAWN
function Motion.breath(t: number, queued: boolean?): number
	local s = Motion.Spawn
	if queued then
		return s.QueuedBreath * math.sin(2 * math.pi * t / s.QueuedPeriod)
	end
	return s.Breath * math.sin(2 * math.pi * t / s.BreathPeriod)
end

-- a bubble's bob (design px, vertical), bigger while hovered
function Motion.bob(index: number, t: number, hover: number): number
	return (1.4 + 1.6 * hover) * math.sin(t * (2.4 + 0.5 * index) + index * 1.9)
end

-- (M6) one drop `c` s into its drip cycle: its stretch (x1.6 from its top, snap to x0.78, wobble back) and, once it let
-- go, the falling droplet's age
function Motion.drip(c: number): (number, number?)
	local s = Motion.Spawn
	local ph = c % s.DripCycle
	local k
	if ph < s.DripStretch then
		k = 1 + 0.6 * inOutSine(ph / s.DripStretch)
	elseif ph < s.DripStretch + s.DripSnap then
		k = lerp(1.6, 0.78, outQuart((ph - s.DripStretch) / s.DripSnap))
	else
		local a = ph - s.DripStretch - s.DripSnap
		k = 1 - 0.22 * math.exp(-7 * a) * math.cos(2 * math.pi * 3.2 * a)
	end
	local fall = if ph >= s.DripStretch and ph - s.DripStretch < s.DripFall then ph - s.DripStretch else nil
	return k, fall
end

-- the fallen droplet: design px below where it let go
function Motion.dripFall(age: number): number
	local s = Motion.Spawn
	return s.DripSpeed * age + 0.5 * s.DripGravity * age * age
end

-- (M7) SPAWN's press: squash 1.1 x 0.86 in 0.07 s, then a damped wobble (4.2 Hz)
function Motion.squash(t: number): (number, number)
	if t <= 0 or t >= 0.6 then
		return 1, 1
	end
	if t < 0.07 then
		local u = outQuart(t / 0.07)
		return lerp(1, 1.1, u), lerp(1, 0.86, u)
	end
	local w = Motion.wob(t - 0.07, 1, 4.2, 7)
	return 1 + 0.1 * w, 1 - 0.14 * w
end

-- ------------------------------------------------------------------ coins, gems, badges
-- (M9) the coin flips twice in 0.7 s: its width
function Motion.coinFlip(t: number): number
	local u = u01(t, 0.7)
	if u <= 0 or u >= 1 then
		return 1
	end
	return math.max(0.06, math.abs(math.cos(2 * math.pi * 2 * outCubic(u))))
end

-- (M9) "+N" rises 30 px and fades over 1.3 s: (dy design px, alpha)
function Motion.plusFloat(t: number): (number, number)
	local u = u01(t, 1.3)
	if u <= 0 or u >= 1 then
		return 0, 0
	end
	local alpha = if u < 0.15 then u / 0.15 else 1 - math.max(0, (u - 0.55) / 0.45)
	return -30 * outCubic(u), alpha
end

-- (M9) the gem's four-point star (0.6 s): alpha, rotation, scale
function Motion.twinkle(t: number): (number, number, number)
	local u = u01(t, 0.6)
	if u <= 0 or u >= 1 then
		return 0, 0, 0.4
	end
	local s = math.sin(math.pi * u)
	return s, 90 * u, 0.4 + 0.8 * s
end

-- (M10) one badge nudge: (dy design px, rotation degrees)
function Motion.nudge(t: number): (number, number)
	return -5 * math.sin(math.pi * u01(t, 0.22)), Motion.wob(t, 9, 4.5, 4.5)
end

-- ------------------------------------------------------------------ ends
-- Real seconds until the full opening is at rest (the badges land last).
function Motion.openingEnd(): number
	local o = Motion.Open
	local p = InkSplat.Presets
	local ends = {
		o.BarTime,
		o.TabLand.Loadout + Motion.landEnd(p.Splat, 4),
		o.TabLand.Loadout + o.LabelAfter + o.LabelFade,
		o.Light + 0.05 + o.GlowFade,
		o.Spawn + Motion.landEnd(p.Splat, 4),
		o.SpawnTitle + 0.3,
		o.Gems + o.CountAfter + o.CountTime,
		o.Invite + Motion.landEnd(p.Dot, 3),
		o.Badges + o.BadgeStep * 4 + Motion.landEnd(p.Dot, 3),
	}
	local best = 0
	for _, e in ends do
		best = math.max(best, e)
	end
	return best
end

-- Real seconds until the deploy exit has finished (SPAWN's dry).
function Motion.exitEnd(): number
	local e = Motion.Exit
	return math.max(e.SpawnDelay + Motion.dryEnd(e.DryTs), e.BarDelay + e.BarTime, e.TabDelay.Shop + e.TabTime)
end

-- (2026-11-06, build/play/CHANGES.md) the PLAY button (gui SpawnDesign "Play"): a soft breath, hover / queued tints, a
-- light shine (the land, exit, hover lift / scale, press pop and focus pulse are SPAWN's own)
Motion.Play = table.freeze({
	Breath = 0.012, -- up to +1.2 % (even, about its centre) ...
	BreathPeriod = 2.2, -- ... every 2.2 s
	QueuedBreath = 0.03,
	QueuedPeriod = 0.7,
	Border = Color3.fromRGB(178, 240, 44), -- hover / a queued search: the white border turns lime (SPAWN's ink)
	Fill = Color3.fromRGB(34, 37, 46), -- hover: the dark fill lifts a little
	Shine = 0.28, -- the shine band's peak strength over the dark fill
})

return Motion
