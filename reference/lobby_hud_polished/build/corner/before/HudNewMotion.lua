--!strict
--[[
	LobbyScreen.HudNew.Motion (2026-10-19, LobbyHUDNew build; reference/lobby_hud_new/PLAN.md §4 M1-M15) — the pure
	motion maths of the LobbyHUDNew lobby screen. It is today's LobyHUD motion (LobbyScreen.Hud.Motion, kept unchanged
	for the parked design) re-fitted to the new frame: no Players list, a party row and a version line, the bar rising
	from below, buttons that drop on a deploy, plus the plan's new goo: the goo trail (M5), SPAWN's squash (M8), the
	queued breath (M8) and the focus step-back (M13). Every value is a function of the time since its cue, so specs
	sample any instant. Entrances and events play at the InkSplat kit's speed (TimeScale 4, the user's 10-09 pick);
	hover, press and keys answer at full speed.

	Opening (Motion.Opening: real seconds after the cue; Motion.openingPose(key, age, reduced) -> Pose), PLAN M1:
	  Plate, Btn<Name>.Blob / .Bubble<k> / .Icon / .Title / .Badge, Spawn.Blob / .Bubble<k> / .Title / .Keycap,
	  Coins / Gems (+ .Icon / .Counter / .Add), Gear, Party.Me, Party.Invite, Version
	  Motion.openingSlide(key, age, reduced) -> design px still to travel (Plate rises 170 px, rows slide 60 px)
	  Motion.openingEnd() -> number
	Sections ("Hotbar", "Spawn", "Currency", "Party", "Gear", "Version"):
	  Motion.quick(section, age, reduced) -> scale             back from a menu (M2)
	  Motion.exit(section, age, reduced) -> (scale, dx, dy)    SPAWN pressed (M9): the coins slide out left, the
	                                                           party / gear / version dry, SPAWN dries last
	  Motion.drop(index, age, reduced) -> dy                   M9: a hotbar button falls (edges first); index 0 = the bar
	Feedback (full speed): hover, press, wobble, keySink, squash (SPAWN's press, M8)
	SPAWN's drops: Drip, dripCurve, dripPose, dripFalls, dripFall (as LobyHUD's, PLAN M6)
	Idle: breathe(now) (M3), queuedBreathe(now) (M8), bob(index, now)
	Goo trail (M5): Motion.Goo + Motion.spring2(x, v, target, k, c, dt) -> (x, v) and Motion.gooShape(lead, tail)
	Focus step-back (M13): Motion.Focus + Motion.focusEase(u)
	Coins (M11): Motion.coinFlip(age) -> x scale (two flips in 0.7 s), Motion.floatUp(age) -> (dy, alpha) the "+N"
	Owner: LobbyHUDNew build (lead), 2026-10-19.
]]

local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.Parent.UI.InkSplat) -- Client.UI

local Motion = {}

export type Pose = { Scale: number, Rotation: number, Shown: boolean }
export type Step = { Delay: number, Preset: InkSplat.Preset, Sign: number, From: number? }

local P = InkSplat.Presets
local HIDDEN = 0.001
local PANEL_FROM = 0.15 -- sections grow from almost nothing (no fades without CanvasGroups)

Motion.Buttons = table.freeze({ "Loadout", "Inventory", "Shop", "Gamemodes", "Pass" }) -- left to right
Motion.Sections = table.freeze({ "Hotbar", "Spawn", "Currency", "Party", "Gear", "Version" })

local function step(delay: number, preset: InkSplat.Preset, sign: number?, from: number?): Step
	return { Delay = delay, Preset = preset, Sign = sign or 1, From = from }
end

-- (PLAN M1) the bar rises, the jellies land from the middle out (each with its bubbles, icon, title and badge), SPAWN,
-- the coin rows, the gear, SPAWN's title, the party slots, the version line
local OPENING: { [string]: Step } = {
	Plate = step(0, P.Panel, 1, 0.6),
	["Spawn.Blob"] = step(0.46, P.Splat, 1),
	["Spawn.Title"] = step(0.86, P.Stamp, 1),
	["Spawn.Keycap"] = step(1.05, P.Dot, 1),
	Coins = step(0.56, P.Panel, 1, PANEL_FROM),
	Gems = step(0.66, P.Panel, 1, PANEL_FROM),
	Gear = step(0.8, P.Dot, 1),
	["Party.Me"] = step(1.0, P.Dot, 1),
	["Party.Invite"] = step(1.08, P.Dot, 1),
	Version = step(1.4, P.Panel, 1, 0.6),
}
for k = 1, 6 do
	OPENING["Spawn.Bubble" .. k] = step(0.8 + 0.06 * k, P.Dot, 1)
end
for _, row in { "Coins", "Gems" } do
	local d = OPENING[row].Delay
	OPENING[row .. ".Icon"] = step(d + 0.2, P.Dot, 1)
	OPENING[row .. ".Counter"] = step(d + 0.28, P.Stamp, 1)
	OPENING[row .. ".Add"] = step(d + 0.34, P.Dot, 1)
end
local BUTTON_START = { Shop = 0.12, Inventory = 0.22, Gamemodes = 0.22, Loadout = 0.32, Pass = 0.32 }
local BUTTON_SIGN = { Loadout = -1, Inventory = 1, Shop = -1, Gamemodes = 1, Pass = -1 }
for _, name in Motion.Buttons do
	local b0 = BUTTON_START[name]
	OPENING["Btn" .. name .. ".Blob"] = step(b0, P.Splat, BUTTON_SIGN[name])
	for k = 1, 4 do
		OPENING["Btn" .. name .. ".Bubble" .. k] = step(b0 + 0.3 + 0.05 * k, P.Dot, 1)
	end
	OPENING["Btn" .. name .. ".Icon"] = step(b0 + 0.18, P.Dot, 1)
	OPENING["Btn" .. name .. ".Title"] = step(b0 + 0.3, P.Stamp, 1)
	OPENING["Btn" .. name .. ".Badge"] = step(b0 + 0.62, P.Dot, 1)
end
Motion.Opening = OPENING
Motion.ButtonStart = table.freeze(BUTTON_START)
Motion.PlateRise = 170 -- design px (M1)
Motion.PlateRiseTime = 0.5 -- s, outBack
Motion.RowSlide = 60 -- design px from the left (M1)
Motion.CountFrom = 0.28 -- s after a row's delay its number starts counting up (0.6 s)

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end

local function inOutSine(u: number): number
	return -(math.cos(math.pi * u) - 1) / 2
end

local function outBack(u: number, s: number?): number
	local k = s or 1.70158
	return 1 + (k + 1) * (u - 1) ^ 3 + k * (u - 1) ^ 2
end

Motion.outCubic = outCubic
Motion.outBack = outBack

local OPENING_END = Motion.PlateRiseTime
for _, s in OPENING do
	OPENING_END = math.max(OPENING_END, s.Delay + InkSplat.landEnd(s.Preset))
end

function Motion.openingEnd(): number
	return OPENING_END
end

-- One part's opening pose `age` real seconds after the cue (an unknown key = at rest).
function Motion.openingPose(key: string, age: number, reduced: boolean?): Pose
	local s = OPENING[key]
	if s == nil or reduced then
		return { Scale = 1, Rotation = 0, Shown = true }
	end
	local t = age - s.Delay
	if t <= 0 then
		return { Scale = HIDDEN, Rotation = 0, Shown = false }
	end
	local pose = InkSplat.land(t, s.Preset, s.Sign, s.From)
	return { Scale = math.max(HIDDEN, pose.Scale), Rotation = pose.Rotation, Shown = true }
end

-- How far (design px, + = down / right) a part still travels in the opening: the bar rises 170 px (outBack 0.5 s),
-- the coin / gem rows slide 60 px in from the left.
function Motion.openingSlide(key: string, age: number, reduced: boolean?): number
	local s = OPENING[key]
	if s == nil or reduced then
		return 0
	end
	if key == "Plate" then
		local u = math.clamp((age - s.Delay) / Motion.PlateRiseTime, 0, 1)
		return Motion.PlateRise * (1 - outBack(u, 1.4))
	elseif key == "Coins" or key == "Gems" then
		local u = math.clamp((age - s.Delay) / InkSplat.scaled(0.24), 0, 1)
		return -Motion.RowSlide * (1 - outCubic(u))
	end
	return 0
end

-- (M2) sections pop back quickly after a menu (full speed), staggered
Motion.QuickDelay = table.freeze({ Hotbar = 0, Spawn = 0.04, Currency = 0.07, Party = 0.09, Gear = 0.1, Version = 0.1 } :: { [string]: number })
Motion.QuickTime = 0.26

function Motion.quick(section: string, age: number, reduced: boolean?): number
	if reduced then
		return 1
	end
	local u = math.clamp((age - (Motion.QuickDelay[section] or 0)) / Motion.QuickTime, 0, 1)
	if u <= 0 then
		return HIDDEN
	end
	return math.max(HIDDEN, lerp(PANEL_FROM, 1, outBack(u, 2)))
end

-- (M9) SPAWN pressed: the buttons drop (edges first), the bar follows, the coins slide out left, the party / gear /
-- version dry away, SPAWN dries last
Motion.ExitDelay = table.freeze({ Hotbar = 0.12, Currency = 0.16, Party = 0.16, Gear = 0.16, Version = 0.16, Spawn = 0.32 } :: { [string]: number })
Motion.ExitMove = table.freeze({ Currency = Vector2.new(-300, 0) } :: { [string]: Vector2 })
Motion.DropDistance = 190 -- design px
Motion.DropTime = 0.42 -- s
Motion.DropDelays = table.freeze({ [1] = 0, [2] = 0.05, [3] = 0.1, [4] = 0.05, [5] = 0 } :: { [number]: number }) -- edges first

function Motion.exit(section: string, age: number, reduced: boolean?): (number, number, number)
	local t = age - (Motion.ExitDelay[section] or 0)
	if t <= 0 then
		return 1, 0, 0
	end
	local dryEnd = InkSplat.dryEnd(reduced)
	local u = math.clamp(t / dryEnd, 0, 1)
	if section == "Hotbar" then
		return 1, 0, 0 -- its buttons and bar drop (Motion.drop); the section keeps its size
	end
	local move = Motion.ExitMove[section]
	if move ~= nil then
		-- slides out (it keeps its size: it leaves the screen)
		local m = if reduced then (if u >= 1 then 1 else 0) else u * u
		return (if reduced and u >= 1 then HIDDEN else 1), move.X * m, move.Y * m
	end
	-- the kit's dry shrinks to x0.85 while it fades; without fades it keeps shrinking to nothing
	local scale = if reduced then (if u >= 1 then HIDDEN else 1) else math.max(HIDDEN, 1 - u * u)
	return scale, 0, 0
end

-- (M9) a hotbar button (index 1-5) or the bar (index 0) falling `age` s after the exit cue: design px down
function Motion.drop(index: number, age: number, reduced: boolean?): number
	local delay = if index == 0 then Motion.ExitDelay.Hotbar else (Motion.DropDelays[index] or 0)
	local u = math.clamp((age - delay) / Motion.DropTime, 0, 1)
	if reduced then
		return if u >= 1 then Motion.DropDistance else 0
	end
	return Motion.DropDistance * u * u
end

function Motion.exitEnd(): number
	return math.max(
		(Motion.ExitDelay.Spawn :: number) + InkSplat.dryEnd(),
		(Motion.ExitDelay.Hotbar :: number) + Motion.DropTime
	)
end

-- hover / gamepad selection: 0 .. ~1.1 (in with a little overshoot in 0.18 s, out in 0.15 s)
function Motion.hover(hot: boolean, since: number, leftAt: number, now: number): number
	if hot then
		return outBack(math.clamp((now - since) / 0.18, 0, 1), 2.2)
	end
	local reached = outBack(math.clamp((leftAt - since) / 0.18, 0, 1), 2.2)
	return reached * (1 - outCubic(math.clamp((now - leftAt) / 0.15, 0, 1)))
end

-- a press: 0.93 -> 1.06 -> 1 in 0.26 s (M7)
function Motion.press(age: number): number
	if age <= 0 or age >= 0.26 then
		return 1
	end
	if age < 0.05 then
		return lerp(1, 0.93, outQuart(age / 0.05))
	elseif age < 0.12 then
		return lerp(0.93, 1.06, outQuart((age - 0.05) / 0.07))
	end
	return lerp(1.06, 1, outCubic((age - 0.12) / 0.14))
end

-- (M8) SPAWN's press: squashes to 1.1 x 0.86 in 0.07 s, then a damped wobble back
function Motion.squash(age: number): (number, number)
	if age <= 0 or age >= 0.75 then
		return 1, 1
	end
	if age < 0.07 then
		local u = outQuart(age / 0.07)
		return lerp(1, 1.1, u), lerp(1, 0.86, u)
	end
	local a = age - 0.07
	local w = math.exp(-6.5 * a) * math.cos(2 * math.pi * 3.2 * a)
	return 1 + 0.1 * w, 1 - 0.14 * w
end

function Motion.wobble(age: number, amount: number, freq: number, damp: number): number
	if age <= 0 then
		return 0
	end
	return amount * math.exp(-damp * age) * math.sin(2 * math.pi * freq * age)
end

-- a key cap held down: sinks in 0.04 s, comes back over 0.14 s (from a tap at age 0)
function Motion.keySink(age: number): number
	if age < 0 or age >= 0.22 then
		return 0
	end
	if age < 0.08 then
		return 1
	end
	return 1 - (age - 0.08) / 0.14
end

-- SPAWN's drops (M6): the user's 10-12 pick, unchanged
Motion.Drip = table.freeze({
	Period = 1.4, -- s a cycle
	Stretch = 0.55, -- s down to x1.6 (the droplet lets go here)
	Snap = 0.62, -- s back up to x0.78
	Settle = 1.0, -- s the wobble has settled; it swells a little until the next cycle
	Delay = table.freeze({ [6] = 0.1, [5] = 0.8 } :: { [number]: number }), -- the left drop first, the right one half a cycle later
	Fall = 0.7, -- s a droplet is drawn
	Gravity = 1100, -- design px / s^2
	Speed = 30, -- design px / s when it lets go
	Length = 1.6, -- the stretched drop, in its own heights
})

function Motion.dripCurve(c: number): (number, number)
	local d = Motion.Drip
	if c < d.Stretch then
		local u = inOutSine(c / d.Stretch)
		return 1 - 0.16 * u, 1 + 0.6 * u
	elseif c < d.Snap then
		local u = outQuart((c - d.Stretch) / (d.Snap - d.Stretch))
		return lerp(0.84, 1.12, u), lerp(1.6, 0.78, u)
	elseif c < d.Settle then
		local a = c - d.Snap
		local w = math.exp(-7 * a) * math.cos(2 * math.pi * 3 * a)
		return 1 + 0.12 * w, 1 - 0.22 * w
	end
	local u = (c - d.Settle) / (d.Period - d.Settle)
	return 1 + 0.02 * math.sin(math.pi * u), 1 + 0.05 * math.sin(math.pi * u)
end

-- A drop's squash `now`, for a hover that started at `hotSince` (and ended at `leftAt`, nil while still hot). The cycle
-- under way when the hover ends finishes (PLAN M6), then the drop eases back to rest.
function Motion.dripPose(bubble: number, hotSince: number?, leftAt: number?, now: number): (number?, number?)
	local d = Motion.Drip
	local delay = d.Delay[bubble]
	if delay == nil or hotSince == nil then
		return nil, nil
	end
	local function at(t: number): (number, number)
		local a = t - hotSince - delay
		if a < 0 then
			return 1, 1
		end
		return Motion.dripCurve(a % d.Period)
	end
	if leftAt == nil or now < leftAt then
		return at(now)
	end
	-- the cycle that was running when the hover ended plays to its end
	local started = leftAt - hotSince - delay
	if started > 0 then
		local cycleEnd = hotSince + delay + (math.floor(started / d.Period) + 1) * d.Period
		if now < cycleEnd then
			return at(now)
		end
		leftAt = cycleEnd
	end
	local u = outCubic(math.clamp((now - (leftAt :: number)) / 0.3, 0, 1))
	if u >= 1 then
		return nil, nil
	end
	local sx, sy = at(leftAt :: number)
	return lerp(sx, 1, u), lerp(sy, 1, u)
end

-- The droplets this drop has let go during that hover (plus the finishing cycle) still in the air (their ages).
function Motion.dripFalls(bubble: number, hotSince: number?, leftAt: number?, now: number): { number }
	local out = {}
	local d = Motion.Drip
	local delay = d.Delay[bubble]
	if delay == nil or hotSince == nil then
		return out
	end
	local stop = now
	if leftAt ~= nil then
		local started = leftAt - hotSince - delay
		local cycleEnd = if started > 0 then hotSince + delay + (math.floor(started / d.Period) + 1) * d.Period else leftAt
		stop = math.min(now, cycleEnd)
	end
	local n = math.max(0, math.floor((now - d.Fall - hotSince - delay - d.Stretch) / d.Period))
	while true do
		local t0 = hotSince + delay + n * d.Period + d.Stretch
		if t0 >= stop then
			break
		end
		if now - t0 < d.Fall and now >= t0 then
			table.insert(out, now - t0)
		end
		n += 1
	end
	return out
end

-- the falling droplet (design px below the stretched drop's tip, its alpha)
function Motion.dripFall(age: number): (number, number)
	local d = Motion.Drip
	local y = d.Speed * age + 0.5 * d.Gravity * age * age
	local alpha = 1 - math.clamp((age - 0.32) / 0.3, 0, 1)
	return y, alpha
end

-- idle (M3): SPAWN breathes (a 1.6 % squish every 2.2 s); queued between rounds (M8) it breathes harder and faster
function Motion.breathe(now: number): number
	return 0.016 * math.sin(2 * math.pi * now / 2.2)
end

function Motion.queuedBreathe(now: number): number
	return 0.03 * math.sin(2 * math.pi * now / 0.7)
end

function Motion.bob(index: number, now: number): (number, number)
	local period = 1.7 + 0.27 * index
	local phase = index * 1.3
	return 1.2 * math.cos(2 * math.pi * now / (period * 1.3) + phase), 1.4 * math.sin(2 * math.pi * now / period + phase)
end

-- (M5) the goo trail: a puddle of the hovered button's ink on the bar; two springs (lead, tail) stretch it like taffy
Motion.Goo = table.freeze({
	LeadK = 520,
	LeadC = 34,
	TailK = 150,
	TailC = 20,
	In = 0.12, -- s to show
	Out = 0.2, -- s to go
	Width = 116, -- design px at rest
	Height = 66,
	Thin = 26, -- design px it thins by at most while stretched
	ThinRate = 0.08, -- of the stretch
	Alpha = 0.9,
	GlossAlpha = 0.45,
	MaxStep = 1 / 30, -- s: longer frames integrate in pieces
})

-- One semi-implicit Euler step of a damped spring (x towards target, stiffness k, damping c).
function Motion.spring2(x: number, v: number, target: number, k: number, c: number, dt: number): (number, number)
	local steps = math.max(1, math.ceil(dt / Motion.Goo.MaxStep))
	local h = dt / steps
	for _ = 1, steps do
		v += (k * (target - x) - c * v) * h
		x += v * h
	end
	return x, v
end

-- The puddle between the two spring ends (design px along the bar): its centre, width and height.
function Motion.gooShape(lead: number, tail: number): (number, number, number)
	local g = Motion.Goo
	local lo, hi = math.min(lead, tail), math.max(lead, tail)
	local stretch = hi - lo
	return (lo + hi) / 2, stretch + g.Width, g.Height - math.min(g.Thin, stretch * g.ThinRate)
end

-- (M13) the focus step-back while the Equip frame is open over the lobby
Motion.Focus = table.freeze({
	In = 0.3, -- s
	Out = 0.25, -- s (the frame closed without a deploy: everything comes back)
	Sink = 200, -- design px the bar sinks
	Slide = 70, -- design px the coin rows slide left
	Shrink = 0.25, -- party / version shrink by this much (then dry away)
	Pulse = 0.035, -- SPAWN pulses x1.035 ...
	PulsePeriod = 0.9, -- ... every 0.9 s: it is the confirm button
	Scrim = 0.5, -- the scrim's strength
})

function Motion.focusEase(u: number): number
	return inOutSine(math.clamp(u, 0, 1))
end

-- (M11) the coin flips twice in 0.7 s (its width), the "+N" floats up 34 px and fades over 1.3 s
function Motion.coinFlip(age: number): number
	if age <= 0 or age >= 0.7 then
		return 1
	end
	return math.max(0.08, math.abs(math.cos(2 * math.pi * age / 0.7)))
end

function Motion.floatUp(age: number): (number, number)
	if age < 0 then
		return 0, 0
	end
	local u = math.clamp(age / 1.3, 0, 1)
	local alpha = if u < 0.75 then 1 else 1 - (u - 0.75) / 0.25
	return -34 * outCubic(u), math.clamp(alpha, 0, 1)
end

-- a small part popping in (kit Dot), `age` real seconds after it started
function Motion.dot(age: number): number
	if age <= 0 then
		return HIDDEN
	end
	return math.max(HIDDEN, InkSplat.land(age, P.Dot, 1).Scale)
end

function Motion.stamp(age: number): number
	return InkSplat.land(age, P.Stamp, 1).Scale
end

function Motion.punch(age: number, peak: number?): number
	return InkSplat.punch(age, peak)
end

function Motion.dry(age: number): number
	local pose = InkSplat.dry(age)
	return if pose.Alpha <= 0 then HIDDEN else pose.Scale * (0.35 + 0.65 * pose.Alpha)
end

Motion.Hidden = HIDDEN
Motion.BadgePunch = 1.32 -- (M10)

return Motion
