--!strict
--[[
	LobbyScreen.Hud.Motion (2026-10-12, the Lobby HUD plan: reference/lobby_hud_motion/PLAN.md §2) — the pure motion
	maths of the LobyHUD lobby screen, on the InkSplat kit (its presets, at its TimeScale: entrances and events play at
	the kit's 1/4 speed; hover, press and keys answer at full speed). Every value is a function of the time since its
	cue, so specs sample any instant.

	Opening (Motion.Opening: real seconds after the cue; Motion.openingPose(key, age, reduced) -> Pose):
	  Plate, Btn<Name>.Blob / .Bubble<k> / .Icon / .Title / .Badge (Name = Loadout | Inventory | Shop | Gamemodes | Pass),
	  Spawn.Blob / .Bubble<k> / .Title / .Keycap, Gems / Coins (+ .Icon / .Counter / .Add), Heading, Trophy, Row<k>, Gear
	  Motion.openingEnd() -> number     real seconds until everything is at rest
	Sections (whole groups; they can't fade without CanvasGroups, so they grow from / shrink to almost nothing):
	  Motion.quick(section, age, reduced) -> scale              back from a menu: a quick pop (full speed)
	  Motion.exit(section, age, reduced) -> (scale, dx, dy)     SPAWN pressed: dries away (kit dry), sinks / slides
	  Motion.QuickDelay / ExitDelay / ExitMove                  per section ("Hotbar", "Spawn", "Currency", "Players", "Gear")
	Feedback (full speed):
	  Motion.hover(hot, since, leftAt, now) -> number            0..~1.1 (eases in with a small overshoot, out in 0.15 s)
	  Motion.press(age) -> number                                0.93 -> 1.06 -> 1 (PLAN.md "Press")
	  Motion.wobble(age, amount, freq, damp) -> number           a damped jelly squish / tilt
	  Motion.keySink(age) -> number                              0..1: a key cap sunk into its shadow
	SPAWN's drops (your request, 2026-10-12): while SPAWN is hovered / selected the two drops under it drip the whole
	time: stretch down out of the jelly (top tucked under the body), let a droplet go, snap back, wobble, swell, again.
	  Motion.Drip = { Period, Stretch, Snap, Settle, Delay = { [bubble]: s }, Fall, Gravity, Speed }
	  Motion.dripCurve(c) -> (sx, sy)                            c = seconds into a cycle
	  Motion.dripPose(bubble, hotSince, leftAt, now) -> (sx, sy)?   nil = at rest
	  Motion.dripFalls(bubble, hotSince, leftAt, now) -> { age }    the droplets in the air (ages in s)
	Idle (only SPAWN moves at rest, PLAN.md R5):
	  Motion.breathe(now) -> number          the jelly's squish (x and y in opposite phase)
	  Motion.bob(index, now) -> (dx, dy)     a bubble's float, design px
	Other:
	  Motion.spring(age, from, rate?) -> number      a critically damped slide to 0 (rows spring in)
	  Motion.slot(from, to, age) -> number           a row sliding to its new slot (0.35 s)
	  Motion.stamp(age) / punch(age, peak?) / dry(age)   the kit's reactions, here for one place to read them
	Owner: the Lobby HUD build (2026-10-12).
]]

local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.Parent.UI.InkSplat) -- Client.UI

local Motion = {}

export type Pose = { Scale: number, Rotation: number, Shown: boolean }
export type Step = { Delay: number, Preset: InkSplat.Preset, Sign: number, From: number? }

local P = InkSplat.Presets
local HIDDEN = 0.001
local PANEL_FROM = 0.15 -- panels grow from almost nothing (no fades without CanvasGroups)

Motion.Buttons = table.freeze({ "Loadout", "Inventory", "Shop", "Gamemodes", "Pass" }) -- left to right

local function step(delay: number, preset: InkSplat.Preset, sign: number?, from: number?): Step
	return { Delay = delay, Preset = preset, Sign = sign or 1, From = from }
end

-- (PLAN.md §2 "Sequences") the opening: the hotbar plate, the jellies from the middle out (each with its bubbles,
-- icon, title and badge), SPAWN, the coin bars, the list, the gear
local OPENING: { [string]: Step } = {
	Plate = step(0.04, P.Panel, 1, PANEL_FROM),
	["Spawn.Blob"] = step(0.46, P.Splat, 1),
	["Spawn.Title"] = step(0.86, P.Stamp, 1),
	["Spawn.Keycap"] = step(1.05, P.Dot, 1),
	Gems = step(0.56, P.Panel, 1, PANEL_FROM),
	Coins = step(0.66, P.Panel, 1, PANEL_FROM),
	Heading = step(0.62, P.Panel, -1, PANEL_FROM),
	Trophy = step(0.86, P.Dot, 1),
	Gear = step(0.8, P.Dot, 1),
}
for k = 1, 6 do
	OPENING["Spawn.Bubble" .. k] = step(0.8 + 0.06 * k, P.Dot, 1)
end
for _, row in { "Gems", "Coins" } do
	local d = OPENING[row].Delay
	OPENING[row .. ".Icon"] = step(d + 0.2, P.Dot, 1)
	OPENING[row .. ".Counter"] = step(d + 0.28, P.Stamp, 1)
	OPENING[row .. ".Add"] = step(d + 0.34, P.Dot, 1)
end
for k = 1, 6 do
	OPENING["Row" .. k] = step(0.72 + 0.06 * (k - 1), P.Dot, 1, 1) -- rows slide in (Motion.spring); the step times it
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

local OPENING_END = 0
for _, s in OPENING do
	OPENING_END = math.max(OPENING_END, s.Delay + InkSplat.landEnd(s.Preset))
end

function Motion.openingEnd(): number
	return OPENING_END
end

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

-- One part's opening pose `age` real seconds after the cue (nil key = at rest).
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

-- how far (design px) the plate still rises, a coin bar still slides in from the left, the heading from the right
function Motion.openingSlide(key: string, age: number, reduced: boolean?): number
	local s = OPENING[key]
	if s == nil or reduced then
		return 0
	end
	local distance = if key == "Plate" then 50 elseif key == "Heading" then 60 else -60
	local u = math.clamp((age - s.Delay) / (InkSplat.scaled(0.24)), 0, 1)
	return distance * (1 - outCubic(u))
end

-- sections pop back quickly after a menu (full speed), staggered
Motion.QuickDelay = table.freeze({ Hotbar = 0, Spawn = 0.04, Currency = 0.07, Players = 0.09, Gear = 0.1 } :: { [string]: number })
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

-- SPAWN pressed: the HUD dries away (hotbar first, the sides, SPAWN last) and moves off a little
Motion.ExitDelay = table.freeze({ Hotbar = 0.1, Currency = 0.16, Players = 0.16, Gear = 0.16, Spawn = 0.32 } :: { [string]: number })
Motion.ExitMove = table.freeze({ Hotbar = Vector2.new(0, 36), Currency = Vector2.new(-36, 0), Players = Vector2.new(36, 0) } :: { [string]: Vector2 })

function Motion.exit(section: string, age: number, reduced: boolean?): (number, number, number)
	local t = age - (Motion.ExitDelay[section] or 0)
	if t <= 0 then
		return 1, 0, 0
	end
	local dryEnd = InkSplat.dryEnd(reduced)
	local u = math.clamp(t / dryEnd, 0, 1)
	local move = Motion.ExitMove[section] or Vector2.zero
	-- the kit's dry shrinks to x0.85 while it fades; without fades it keeps shrinking to nothing
	local scale = if reduced then (if u >= 1 then HIDDEN else 1) else math.max(HIDDEN, 1 - u * u)
	return scale, move.X * outCubic(u), move.Y * outCubic(u)
end

function Motion.exitEnd(): number
	return (Motion.ExitDelay.Spawn :: number) + InkSplat.dryEnd()
end

-- hover / gamepad selection: 0 .. ~1.1 (in with a little overshoot in 0.18 s, out in 0.15 s)
function Motion.hover(hot: boolean, since: number, leftAt: number, now: number): number
	if hot then
		return outBack(math.clamp((now - since) / 0.18, 0, 1), 2.2)
	end
	local reached = outBack(math.clamp((leftAt - since) / 0.18, 0, 1), 2.2)
	return reached * (1 - outCubic(math.clamp((now - leftAt) / 0.15, 0, 1)))
end

-- a press: 0.93 -> 1.06 -> 1 in 0.26 s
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

-- SPAWN's drops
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

-- A drop's squash `now`, for a hover that started at `hotSince` (and ended at `leftAt`, nil while still hot).
function Motion.dripPose(bubble: number, hotSince: number?, leftAt: number?, now: number): (number?, number?)
	local delay = Motion.Drip.Delay[bubble]
	if delay == nil or hotSince == nil then
		return nil, nil
	end
	local function at(t: number): (number, number)
		local a = t - hotSince - delay
		if a < 0 then
			return 1, 1
		end
		return Motion.dripCurve(a % Motion.Drip.Period)
	end
	if leftAt == nil or now < leftAt then
		return at(now)
	end
	local u = outCubic(math.clamp((now - leftAt) / 0.3, 0, 1))
	if u >= 1 then
		return nil, nil
	end
	local sx, sy = at(leftAt)
	return lerp(sx, 1, u), lerp(sy, 1, u)
end

-- The droplets this drop has let go during that hover and that are still in the air (their ages).
function Motion.dripFalls(bubble: number, hotSince: number?, leftAt: number?, now: number): { number }
	local out = {}
	local d = Motion.Drip
	local delay = d.Delay[bubble]
	if delay == nil or hotSince == nil then
		return out
	end
	local stop = if leftAt ~= nil then math.min(now, leftAt) else now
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

-- idle: SPAWN breathes (a 1.6 % squish every 2.2 s); its bubbles float on their own clocks
function Motion.breathe(now: number): number
	return 0.016 * math.sin(2 * math.pi * now / 2.2)
end

function Motion.bob(index: number, now: number): (number, number)
	local period = 1.7 + 0.27 * index
	local phase = index * 1.3
	return 1.2 * math.cos(2 * math.pi * now / (period * 1.3) + phase), 3.2 * math.sin(2 * math.pi * now / period + phase)
end

-- rows spring in from the right (critically damped)
function Motion.spring(age: number, from: number, rate: number?): number
	if age <= 0 then
		return from
	end
	local w = rate or 9
	return from * (1 + w * age) * math.exp(-w * age)
end

function Motion.slot(from: number, to: number, age: number): number
	return lerp(from, to, outCubic(math.clamp(age / 0.35, 0, 1)))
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

return Motion
