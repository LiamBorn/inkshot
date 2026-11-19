--!strict
--[[
	InkSplat — the "ink splat" UI motion kit (reference/ui_motion/PLAN.md §2). User request 2026-10-09: every gooey
	UI animation becomes an ink splat. Ink hits the screen fast, overshoots once, throws droplets and then sits
	still; it leaves by drying (a little smaller, fading). No wobbles, springs or breathing.

	(2026-10-09, user: "Everything will play in 1/4x speed") TimeScale = 4: the plan's numbers are the 1x values,
	and every curve here plays TimeScale times slower. It is the one number to change.

	Pure (t = real seconds since the motion started, <= 0 = not started; specs can sample any instant):
	  InkSplat.land(t, preset, sign?, from?, reduced?) -> Pose   a landing (Presets.Splat / Panel / Stamp / Dot / Wipe)
	  InkSplat.landEnd(preset) -> number                          real seconds until it is at rest
	  InkSplat.dry(t, reduced?) -> Pose                           leaving: shrinks to x0.85 while it fades
	  InkSplat.punch(t, peak?, reduced?) -> number                a reaction: 1 -> peak -> 1
	  InkSplat.burst(t, reduced?) -> Pose                         ink bursting behind a reacting part
	  InkSplat.scaled(planSeconds) -> number                      a plan time at the kit's speed
	  InkSplat.drops(count, options?, seed?) -> { Drop }          a spray's droplets (seeded)
	  InkSplat.drop(t, drop, radius, options?, pixel?) -> DropPose?
	Runtime:
	  InkSplat.layer(parent, name, zIndex) -> Frame               a full-size, see-through holder for droplets
	  InkSplat.Spray.new(layer)                                   :Launch(now, centre, radius, color, options?)
	                                                              :Step(now)  :Clear()  :Count()  :Destroy()
	  InkSplat.dropletCount(full) -> number                       High: all, Medium: 60 %, Low: none
	  InkSplat.Configure({ Tier = () -> string })                 where the graphics tier comes from
	  InkSplat.Art.Splats                                         the five white splats (InkSplatterScreen, Group 324)
	Pose = { Scale, Rotation (degrees to add to the part's own), Alpha (0 hidden .. 1 shown) }.
]]

local InkSplat = {}

InkSplat.TimeScale = 4 -- (2026-10-09, user) everything at 1/4 speed

export type Preset = { From: number, Peak: number, Hit: number, Settle: number, Turn: number }
export type Pose = { Scale: number, Rotation: number, Alpha: number }

-- Plan seconds (PLAN.md §2.2): it starts at From, reaches Peak at Hit, is at rest (1) at Hit + Settle, turning in
-- from Turn degrees.
InkSplat.Presets = {
	Splat = { From = 0.2, Peak = 1.12, Hit = 0.09, Settle = 0.14, Turn = 24 } :: Preset, -- ink art
	Panel = { From = 0.6, Peak = 1.04, Hit = 0.1, Settle = 0.14, Turn = 4 } :: Preset, -- frames that hold content
	Stamp = { From = 1.6, Peak = 0.96, Hit = 0.08, Settle = 0.1, Turn = 6 } :: Preset, -- titles, names, numbers
	Dot = { From = 0, Peak = 1.15, Hit = 0.06, Settle = 0.08, Turn = 0 } :: Preset, -- droplets, slots, small icons
	Wipe = { From = 0.3, Peak = 1.06, Hit = 0.1, Settle = 0.1, Turn = 16 } :: Preset, -- full-screen cover splats
}

-- The five white splats of InkSplatterScreen (Figma Group 324; tint them with ImageColor3).
InkSplat.Art = {
	Splats = {
		"rbxassetid://100490368720940",
		"rbxassetid://99892032649095",
		"rbxassetid://89322531316842",
		"rbxassetid://109015510302567",
		"rbxassetid://86700261523352",
	},
}

local ALPHA_IN = 0.04 -- plan s: a landing is fully opaque this soon
local REDUCED_FADE = 0.12 -- plan s: reduced motion fades instead of moving
local DRY_TIME, DRY_SHRINK = 0.16, 0.15
local PUNCH_PEAK, PUNCH_UP, PUNCH_DOWN = 1.12, 0.06, 0.16
local BURST_FROM, BURST_IN, BURST_FADE, BURST_GROW, BURST_ALPHA = 0.35, 0.08, 0.32, 1.12, 0.9
local DESIGN_HEIGHT = 1080 -- droplet sizes are 1080p pixels

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end

local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

-- A plan time (PLAN.md, 1x) at the kit's speed.
function InkSplat.scaled(planSeconds: number): number
	return planSeconds * InkSplat.TimeScale
end

-- A landing `t` real seconds after it starts: from `from` (default the preset's) to the preset's peak at Hit, then
-- at rest at Hit + Settle, turning in from Turn * `sign` degrees. Reduced motion: a plain fade in.
function InkSplat.land(t: number, preset: Preset, sign: number?, from: number?, reduced: boolean?): Pose
	local tp = t / InkSplat.TimeScale
	if reduced then
		return { Scale = 1, Rotation = 0, Alpha = math.clamp(tp / REDUCED_FADE, 0, 1) }
	end
	local start = if from ~= nil then from else preset.From
	local turn = -preset.Turn * (sign or 1)
	if tp <= 0 then
		return { Scale = start, Rotation = turn, Alpha = 0 }
	end
	local alpha = math.clamp(tp / ALPHA_IN, 0, 1)
	if tp < preset.Hit then
		local u = outQuart(tp / preset.Hit)
		return { Scale = lerp(start, preset.Peak, u), Rotation = turn * (1 - 0.85 * u), Alpha = alpha }
	end
	local u = outCubic(math.clamp((tp - preset.Hit) / preset.Settle, 0, 1))
	return { Scale = lerp(preset.Peak, 1, u), Rotation = turn * 0.15 * (1 - u), Alpha = alpha }
end

-- Real seconds until a landing is at rest.
function InkSplat.landEnd(preset: Preset, reduced: boolean?): number
	return (if reduced then REDUCED_FADE else preset.Hit + preset.Settle) * InkSplat.TimeScale
end

-- Leaving, `t` real seconds after it starts: shrinks to x0.85 while it fades out (reduced: a plain fade).
function InkSplat.dry(t: number, reduced: boolean?): Pose
	local tp = t / InkSplat.TimeScale
	if tp <= 0 then
		return { Scale = 1, Rotation = 0, Alpha = 1 }
	end
	if reduced then
		return { Scale = 1, Rotation = 0, Alpha = 1 - math.clamp(tp / REDUCED_FADE, 0, 1) }
	end
	local u = math.clamp(tp / DRY_TIME, 0, 1)
	u *= u
	return { Scale = 1 - DRY_SHRINK * u, Rotation = 0, Alpha = 1 - u }
end

function InkSplat.dryEnd(reduced: boolean?): number
	return (if reduced then REDUCED_FADE else DRY_TIME) * InkSplat.TimeScale
end

-- Something already on screen reacts (a score, a kill card), `t` real seconds after: 1 -> `peak` -> 1.
function InkSplat.punch(t: number, peak: number?, reduced: boolean?): number
	local tp = t / InkSplat.TimeScale
	if reduced or tp <= 0 or tp >= PUNCH_UP + PUNCH_DOWN then
		return 1
	end
	local top = peak or PUNCH_PEAK
	if tp < PUNCH_UP then
		return lerp(1, top, outQuart(tp / PUNCH_UP))
	end
	return lerp(top, 1, outCubic((tp - PUNCH_UP) / PUNCH_DOWN))
end

function InkSplat.punchEnd(): number
	return (PUNCH_UP + PUNCH_DOWN) * InkSplat.TimeScale
end

-- Ink bursting out behind a reacting part, `t` real seconds after: it lands (x0.35 -> x1), then spreads to x1.12
-- while it fades away. Alpha 0 outside it (reduced motion: a soft flash).
function InkSplat.burst(t: number, reduced: boolean?): Pose
	local tp = t / InkSplat.TimeScale
	if tp <= 0 or tp >= BURST_IN + BURST_FADE then
		return { Scale = 1, Rotation = 0, Alpha = 0 }
	end
	if reduced then
		return { Scale = 1, Rotation = 0, Alpha = 0.55 * (1 - math.clamp(tp / (BURST_IN + BURST_FADE), 0, 1)) }
	end
	if tp < BURST_IN then
		return { Scale = lerp(BURST_FROM, 1, outQuart(tp / BURST_IN)), Rotation = 0, Alpha = BURST_ALPHA * math.clamp(tp / 0.03, 0, 1) }
	end
	local u = math.clamp((tp - BURST_IN) / BURST_FADE, 0, 1)
	return { Scale = lerp(1, BURST_GROW, outCubic(u)), Rotation = 0, Alpha = BURST_ALPHA * (1 - u * u) }
end

function InkSplat.burstEnd(): number
	return (BURST_IN + BURST_FADE) * InkSplat.TimeScale
end

------------------------------------------------------------------------------------------------
-- Droplets
------------------------------------------------------------------------------------------------

export type SprayOptions = {
	Count: number?, -- droplets at full quality (default 8; see dropletCount)
	Arc: number?, -- radians the spray covers (default a full turn)
	Direction: number?, -- radians: the middle of the arc (0 = right, pi / 2 = down)
	Start: number?, -- where they start, in radii from the centre (default 0.9: the splat's edge)
	Distance: { number }?, -- how far they fly, in radii {min, max} (default {0.15, 0.55}; negative = inward)
	Size: { number }?, -- 1080p px {min, max} (default {12, 26})
	Squash: number?, -- vertical radius / horizontal radius (default 1: a circle)
	Hold: number?, -- plan s a droplet sits once landed (default 0.35, plus up to 0.2)
	Fade: number?, -- plan s it dries in (default 0.3)
	Drag: number?, -- per plan s (default 14: stopped in about 0.25 plan s)
	Gravity: number?, -- 1080p px per plan s^2 (default 0)
	Seed: number?,
}

export type Drop = { Angle: number, Distance: number, Size: number, Delay: number, Hold: number }

export type DropPose = { X: number, Y: number, Width: number, Height: number, Rotation: number, Alpha: number }

local function random(seed: number): () -> number
	local state = math.floor(seed) % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	return function(): number
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

-- A spray's droplets, spread around the arc with a little jitter (the same seed gives the same spray).
function InkSplat.drops(count: number, options: SprayOptions?, seed: number?): { Drop }
	local o = options or {}
	local nextUnit = random(seed or o.Seed or 1)
	local arc = o.Arc or 2 * math.pi
	local full = arc >= 2 * math.pi - 1e-6
	local span = arc / math.max(count, 1)
	local first = if full then nextUnit() * span else (o.Direction or 0) - arc / 2
	local distance = o.Distance or { 0.15, 0.55 }
	local size = o.Size or { 12, 26 }
	local hold = o.Hold or 0.35
	local list: { Drop } = {}
	for i = 1, count do
		table.insert(list, {
			Angle = first + span * (i - 0.5) + (nextUnit() - 0.5) * span * 0.7,
			Distance = lerp(distance[1], distance[2], nextUnit()),
			Size = lerp(size[1], size[2], nextUnit()),
			Delay = nextUnit() * 0.025,
			Hold = hold + nextUnit() * 0.2,
		})
	end
	return list
end

-- Real seconds until a droplet has dried away.
function InkSplat.dropEnd(drop: Drop, options: SprayOptions?): number
	local o = options or {}
	return (drop.Delay + drop.Hold + (o.Fade or 0.3)) * InkSplat.TimeScale
end

-- One droplet `t` real seconds after its spray launched, around a centre with `radius` px (nil: not out yet or
-- gone). It flies out fast, slows to a stop on its drag, stretching along its path while it is fast, sits, dries.
-- `pixel` = screen px per 1080p px. X / Y are px from the spray's centre.
function InkSplat.drop(t: number, drop: Drop, radius: number, options: SprayOptions?, pixel: number?): DropPose?
	local o = options or {}
	local tp = t / InkSplat.TimeScale - drop.Delay
	local fade = o.Fade or 0.3
	if tp <= 0 or tp >= drop.Hold + fade then
		return nil
	end
	local scale = pixel or 1
	local slow = math.exp(-(o.Drag or 14) * tp)
	local r = radius * ((o.Start or 0.9) + drop.Distance * (1 - slow))
	local stretch = 1 + 1.4 * slow
	local size = drop.Size * scale
	local grow = if tp < 0.05 then lerp(0.5, 1, tp / 0.05) else 1
	local alpha = 1
	if tp > drop.Hold then
		local u = math.clamp((tp - drop.Hold) / fade, 0, 1)
		alpha = 1 - u
		grow *= 1 - 0.5 * u
	end
	return {
		X = math.cos(drop.Angle) * r,
		Y = math.sin(drop.Angle) * r * (o.Squash or 1) + (o.Gravity or 0) * scale * tp * tp,
		Width = size * grow * stretch,
		Height = size * grow / math.sqrt(stretch),
		Rotation = math.deg(drop.Angle),
		Alpha = alpha,
	}
end

------------------------------------------------------------------------------------------------
-- Graphics quality
------------------------------------------------------------------------------------------------

local tierSource: (() -> string)? = nil

-- Where the graphics tier comes from (e.g. FXController:GetTier); default: Roblox's saved graphics level.
function InkSplat.Configure(options: { Tier: (() -> string)? })
	tierSource = options.Tier
end

local function tier(): string
	local source = tierSource
	if source ~= nil then
		local ok, value = pcall(source)
		if ok and (value == "Low" or value == "Medium" or value == "High") then
			return value
		end
	end
	local ok, level = pcall(function(): number
		return (UserSettings():GetService("UserGameSettings") :: any).SavedQualityLevel.Value
	end)
	if ok and type(level) == "number" and level >= 1 and level <= 10 then
		return if level <= 3 then "Low" elseif level <= 7 then "Medium" else "High"
	end
	return "Medium" -- Automatic (FXConfig.AutoQuality.Default)
end

-- How many of `full` droplets to throw on this device's graphics tier (High: all, Medium: 60 %, Low: none).
function InkSplat.dropletCount(full: number): number
	local current = tier()
	if current == "Low" or full <= 0 then
		return 0
	elseif current == "Medium" then
		return math.max(1, math.floor(full * 0.6 + 0.5))
	end
	return full
end

------------------------------------------------------------------------------------------------
-- Runtime: droplet layers and sprays
------------------------------------------------------------------------------------------------

-- A full-size, see-through, non-archivable holder for droplets under `parent` (found again by `name`).
function InkSplat.layer(parent: Instance, name: string, zIndex: number): Frame
	local existing = parent:FindFirstChild(name)
	if existing ~= nil and existing:IsA("Frame") then
		return existing
	end
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Archivable = false
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.AnchorPoint = Vector2.new(0, 0)
	frame.Position = UDim2.fromScale(0, 0)
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = zIndex
	frame.Active = false
	frame.Selectable = false
	frame:SetAttribute("InkSplatFx", true)
	frame.Parent = parent
	return frame
end

type Live = {
	Frame: Frame,
	Drop: Drop,
	Start: number,
	Centre: Vector2,
	Radius: number,
	Options: SprayOptions,
	Pixel: number,
	Ends: number,
}

type SprayFields = {
	_layer: GuiObject,
	_live: { Live },
	_pool: { Frame },
	_launches: number,
}

local Spray = {}
Spray.__index = Spray

export type Spray = typeof(setmetatable({} :: SprayFields, Spray))

function Spray.new(layer: GuiObject): Spray
	return setmetatable({ _layer = layer, _live = {}, _pool = {}, _launches = 0 } :: SprayFields, Spray)
end

local function takeFrame(self: Spray): Frame
	local frame = table.remove(self._pool)
	if frame ~= nil then
		return frame
	end
	local made = Instance.new("Frame")
	made.Name = "Droplet"
	made.Archivable = false
	made.BorderSizePixel = 0
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Active = false
	made.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = made
	made.Parent = self._layer
	return made
end

-- Throws a spray at real time `now` from `centre` (px, in the layer) around a splat of `radius` px, in `color`.
function Spray.Launch(self: Spray, now: number, centre: Vector2, radius: number, color: Color3, options: SprayOptions?, reduced: boolean?)
	local o = options or {}
	local count = if reduced then 0 else InkSplat.dropletCount(o.Count or 8)
	if count <= 0 then
		return
	end
	self._launches += 1
	local pixel = math.max(self._layer.AbsoluteSize.Y, 1) / DESIGN_HEIGHT
	local seed = o.Seed or (self._launches * 7919 + math.floor(now * 1000))
	for _, drop in InkSplat.drops(count, o, seed) do
		local frame = takeFrame(self)
		frame.BackgroundColor3 = color
		frame.BackgroundTransparency = 1
		frame.Visible = false
		table.insert(self._live, {
			Frame = frame,
			Drop = drop,
			Start = now,
			Centre = centre,
			Radius = radius,
			Options = o,
			Pixel = pixel,
			Ends = now + InkSplat.dropEnd(drop, o),
		})
	end
end

-- Moves every droplet to real time `now` (gone ones go back to the pool).
function Spray.Step(self: Spray, now: number)
	local live = self._live
	for index = #live, 1, -1 do
		local item = live[index]
		local frame = item.Frame
		if now >= item.Ends then
			frame.Visible = false
			table.remove(live, index)
			table.insert(self._pool, frame)
			continue
		end
		local pose = InkSplat.drop(now - item.Start, item.Drop, item.Radius, item.Options, item.Pixel)
		if pose == nil then
			frame.Visible = false
			continue
		end
		frame.Position = UDim2.fromOffset(item.Centre.X + pose.X, item.Centre.Y + pose.Y)
		frame.Size = UDim2.fromOffset(math.max(1, pose.Width), math.max(1, pose.Height))
		frame.Rotation = pose.Rotation
		frame.BackgroundTransparency = 1 - pose.Alpha
		frame.Visible = true
	end
end

-- Droplets in the air or sitting.
function Spray.Count(self: Spray): number
	return #self._live
end

function Spray.Clear(self: Spray)
	for _, item in self._live do
		item.Frame.Visible = false
		table.insert(self._pool, item.Frame)
	end
	table.clear(self._live)
end

function Spray.Destroy(self: Spray)
	self:Clear()
	for _, frame in self._pool do
		frame:Destroy()
	end
	table.clear(self._pool)
end

InkSplat.Spray = Spray

return InkSplat
