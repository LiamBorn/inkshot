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

return EquipMotion
