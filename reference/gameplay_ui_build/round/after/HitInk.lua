--!strict
--[[
	HitInk — (2026-10-16, user requests; GameplayHUDNew, reference/gameplay_hud_new/PLAN.md §7 "Incoming-damage border",
	D26) the incoming-damage goo on Screen.EnemyInkBorder, a child of Screens/GameplayScreen. GameplayScreen keeps the
	2026-10-07 in-ink border (it lands x1.3 -> x1, fades out growing to x1.05, tinted, faded per picture); this adds:
	  Hit      a shot that hits the viewer splashes the same goo in from the screen edge facing the shooter (the angle the
	           damage arcs use: DamageArcModel.screenAngle from the camera and the viewer's character; GameplayScreen
	           :OnDamaged): a runtime copy of the border ("HitInkBorder", drawn over it) in the shooter's ink, masked to
	           that side (a soft ellipse of MaskRadius design px around the edge point, opaque to MaskInner, gone at
	           MaskOuter, drawn as one axis-aligned UIGradient "HitMask" per picture), in 0.06 s at x1.12 -> x1, held
	           0.1 s, gone over 0.6 s; its opacity 55 % + damage / 90. FlingCount ink droplets fly in from that edge.
	           In enemy ink the border squeezes in (x0.97 punch, :Pulse / :Squeeze).
	  Drops    (user, 2026-10-16) while in enemy ink, about 3 drops a second stretch off the drip tips and fall (gravity
	           2400 px/s^2, gone after ~1.1 s); a hit sends 3-6 more (more for bigger hits) down / off the splashed side:
	           they run slowly down the side goo then fall, drop from the nearest top drips, or fall off the bottom goo.
	           Teardrops in the ink with a white gloss dot, from a pool of at most MaxDrops frames (layer "InkDrops").
	  Drips    with an EnemyInkBorder.Drips frame (DripNN pictures, the death screen's), the drips ooze down and back (x1 ..
	           x1.45 over 2.6 s) and the drops leave their tips; without one, the drops leave the goo's inner edge at the
	           9 drip places measured from the tile art (FALLBACK_DRIPS, 2026-10-16).
	  Breath   the in-ink border breathes +-0.6 % (:Pulse).
	Design px = the 1920 x 1080 screen (the border stretches with the screen); sizes in 1080 p px. Real time (feedback,
	not decoration). Reduced motion: no drops, droplets, squeeze, breathing, ooze or landing; the hit goo fades in place.
	Nothing shows while the map is open. Switches (attributes on Screen.EnemyInkBorder, read live, absent = on):
	HitGoo = false (no hit goo, droplets or squeeze; (2026-11-18) nor the drops a hit sends down the side it splashed),
	InkDrops = false (no drops, ooze or breathing).
	(2026-11-18, the FinalV5 build E1 / D4: reference/gameplay_ui_build/round/CHANGES.md; plan reference/gameplay_ui_plan/PLAN.md
	§5a E1) Flash: on a screen with Screen.HitFlash (FinalV5: the video's red edge flash, the white radial picture tinted
	#FF283C, over the whole HUD) every hit on the viewer (:Flash, from GameplayScreen:OnDamaged) takes it from where it is
	to full in 0.05 s Quad Out, holds 0.12 s and lets it go in 0.26 s Quad Out; a new hit starts it again. Hidden while the
	map is open; Clear hides it. The FinalV5 template turns the goo off (EnemyInkBorder HitGoo = false, D4): the damage
	arrows, the low-HP edges and the contrast pulse stay. Without Screen.HitFlash nothing changes.

	HitInk.new(border, options?) -> HitInk     options = { Seed: number? }
	  :Hit(now, angle, damage, ink, reduced?)   angle: radians, 0 = ahead (the top edge), + = clockwise
	  :Flash(now)                               (2026-11-18) the red edge flash (only with Screen.HitFlash)
	  :Step(state)                              state = { Now, InInk, BorderAlpha, MapOpen, Reduced, Ink }
	  :Pulse(now, inInk, reduced?) -> number    breath x squeeze (the Redesign border's size)
	  :Squeeze(now, reduced?) -> number         the squeeze alone (the classic border, which breathes on its own)
	  :Clear()  :Inspect()  :Destroy()
	Pure: angleOf, edgePoint, sideOf, mask, tileRamp, envelope, strength, landScale, squeeze, breath, ooze, dropPose,
	flingPose, dropCount, hitDrops, flashAlpha.
]]

local Players = game:GetService("Players")

local DamageArcModel = require(script.Parent.Parent.Parent.Models.DamageArcModel)

local HitInk = {}
HitInk.__index = HitInk

local DESIGN_W, DESIGN_H = 1920, 1080
local WHITE = Color3.new(1, 1, 1)

HitInk.MaskRadius = Vector2.new(1150, 900) -- design px: the hit's soft ellipse around the edge point
HitInk.MaskInner, HitInk.MaskOuter = 0.34, 0.76 -- opaque inside, gone outside (of the ellipse)
HitInk.In, HitInk.Hold, HitInk.Out = 0.06, 0.1, 0.6 -- s
HitInk.LandFrom, HitInk.LandTime = 1.12, 0.25
HitInk.Base, HitInk.PerDamage = 0.55, 1 / 90 -- opacity = Base + damage x PerDamage (at most 1)
HitInk.SqueezeTo, HitInk.SqueezeUp, HitInk.SqueezeDown = 0.97, 0.06, 0.16
HitInk.Breath, HitInk.BreathRate = 0.006, 4 -- +-0.6 %, rad / s
HitInk.OozeCycle, HitInk.OozeMax = 2.6, 1.45
HitInk.DripGap = 0.3 -- s between in-ink drops (about 3 a second)
HitInk.DripAlpha = 0.6 -- the border is this far in before drops fall
HitInk.Gravity = 2400 -- design px / s^2
HitInk.DropLife, HitInk.SlideLife = 1.1, 1.6 -- s
HitInk.BatchGap = 0.25 -- s: a hit's drops at most this often (fast guns hit 10 times a second)
HitInk.FlingCount, HitInk.FlingGap, HitInk.FlingLife = 8, 0.2, 0.85
HitInk.FlingRadius = 160 -- design px
HitInk.MaxDrops = 28
HitInk.RampSteps = 6
-- (2026-11-18, FinalV5 E1) the red edge flash: in (Quad Out), held, out (Quad Out), s
HitInk.FlashIn, HitInk.FlashHold, HitInk.FlashOut = 0.05, 0.12, 0.26

-- (2026-10-16, measured from the live tiles with EditableImage) the 9 drips of the border art: x and the goo's inner edge
-- below it in the border's own scale, and the drip's width: where drops leave the goo when the border has no Drips.
local FALLBACK_DRIPS: { { number } } = {
	{ 0.1087, 0.0815, 0.0333 },
	{ 0.1661, 0.0778, 0.0212 },
	{ 0.2455, 0.0951, 0.0465 },
	{ 0.2819, 0.0944, 0.0264 },
	{ 0.3583, 0.0531, 0.0278 },
	{ 0.6285, 0.0642, 0.0375 },
	{ 0.7564, 0.0667, 0.0212 },
	{ 0.8243, 0.0833, 0.0542 },
	{ 0.9182, 0.1185, 0.0253 },
}
HitInk.FallbackDrips = FALLBACK_DRIPS

export type State = {
	Now: number,
	InInk: boolean,
	BorderAlpha: number, -- 0 .. 1: how far the in-ink border is in
	MapOpen: boolean,
	Reduced: boolean,
	Ink: Color3, -- the in-ink border's tint
}

export type Placed = { Delay: number, X: number, Y: number, Size: number, Slide: boolean }
type Tip = { X: number, Top: number, Tip: number, Width: number } -- border scale

type Drop = {
	Frame: Frame,
	Gloss: Frame,
	Kind: string, -- "Drop" | "Slide" | "Fling"
	Start: number,
	X: number,
	Y: number,
	Size: number,
	DX: number, -- a fling's direction and distance
	DY: number,
}
type Masked = { Image: ImageLabel, Gradient: UIGradient, Base: number, Tint: boolean, Rect: { number }, Off: boolean }
type Drip = { Image: ImageLabel, Position: UDim2, Size: UDim2 }

type Fields = {
	_border: GuiObject,
	_home: UDim2,
	_copy: GuiObject,
	_masked: { Masked },
	_layer: Frame,
	_pool: { Drop },
	_live: { Drop },
	_made: number,
	_drips: { Drip },
	_tips: { Tip },
	_random: Random,
	_hitAt: number,
	_damage: number,
	_px: number,
	_py: number,
	_side: string?,
	_hits: number,
	_alpha: number,
	_dropAt: number,
	_batchAt: number,
	_flingAt: number,
	_inkSince: number?,
	_ooze: number,
	_oozing: boolean,
	_spawned: number,
	-- (2026-11-18, FinalV5 E1) Screen.HitFlash and its clock
	_flash: ImageLabel?,
	_flashAt: number,
	_flashFrom: number, -- its alpha when the latest hit restarted it
	_flashAlpha: number,
	_flashes: number,
}

export type HitInk = typeof(setmetatable({} :: Fields, HitInk))

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end

local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

local function inOutSine(u: number): number
	return -(math.cos(math.pi * u) - 1) / 2
end

------------------------------------------------------------------------------------------------
-- Pure
------------------------------------------------------------------------------------------------

-- The ring angle of a shooter at `source` (the damage arcs' own: 0 = ahead, + = clockwise), seen from `origin` (default
-- the viewer's character, else the camera). nil: no camera, or the shooter straight above / below.
function HitInk.angleOf(camera: Camera?, source: Vector3, origin: Vector3?): number?
	if camera == nil then
		return nil
	end
	local from = origin
	if from == nil then
		local player = Players.LocalPlayer
		local character = if player ~= nil then player.Character else nil
		local root = if character ~= nil then (character.PrimaryPart or character:FindFirstChild("HumanoidRootPart")) else nil
		from = if root ~= nil and root:IsA("BasePart") then root.Position else camera.CFrame.Position
	end
	return DamageArcModel.screenAngle(camera.CFrame, from :: Vector3, source)
end

-- Where a shot from `angle` meets the screen's edge (design px), as the preview finds it.
function HitInk.edgePoint(angle: number): (number, number)
	local dx, dy = math.sin(angle), -math.cos(angle)
	local k = math.min(1100 / math.max(math.abs(dx), 1e-3), 640 / math.max(math.abs(dy), 1e-3))
	return math.clamp(960 + dx * k, 0, DESIGN_W), math.clamp(540 + dy * k, 0, DESIGN_H)
end

-- The edge a point is on: "Right" / "Left" (the side goo), "Top", else "Bottom".
function HitInk.sideOf(px: number, py: number): string
	if px >= DESIGN_W - 20 then
		return "Right"
	elseif px <= 20 then
		return "Left"
	elseif py <= 20 then
		return "Top"
	end
	return "Bottom"
end

-- The hit's mask at (x, y) for the edge point (px, py): 1 near it .. 0 far (design px).
function HitInk.mask(px: number, py: number, x: number, y: number): number
	local r = HitInk.MaskRadius
	local d = math.sqrt(((x - px) / r.X) ^ 2 + ((y - py) / r.Y) ^ 2)
	return math.clamp((HitInk.MaskOuter - d) / (HitInk.MaskOuter - HitInk.MaskInner), 0, 1)
end

-- One picture's share of the mask as a UIGradient: the axis along which the mask changes most across its rect (design
-- px), sampled RampSteps times along the line through the rect's point nearest the edge point. (rotation 0 = left to
-- right, 90 = top to bottom; opacities 0..1 at evenly spaced stops)
function HitInk.tileRamp(left: number, top: number, width: number, height: number, px: number, py: number): (number, { number })
	local nx = math.clamp(px, left, left + width)
	local ny = math.clamp(py, top, top + height)
	local alongX = math.abs(HitInk.mask(px, py, left, ny) - HitInk.mask(px, py, left + width, ny))
	local alongY = math.abs(HitInk.mask(px, py, nx, top) - HitInk.mask(px, py, nx, top + height))
	local horizontal = alongX >= alongY
	local values: { number } = {}
	local steps = HitInk.RampSteps
	for k = 0, steps - 1 do
		local u = k / (steps - 1)
		values[k + 1] = if horizontal
			then HitInk.mask(px, py, left + u * width, ny)
			else HitInk.mask(px, py, nx, top + u * height)
	end
	return if horizontal then 0 else 90, values
end

-- The hit goo's envelope `age` s after the hit: in over In, held Hold, gone over Out.
function HitInk.envelope(age: number): number
	if age ~= age or age < 0 then
		return 0
	end
	if age < HitInk.In then
		return age / HitInk.In
	end
	if age < HitInk.In + HitInk.Hold then
		return 1
	end
	return 1 - math.clamp((age - HitInk.In - HitInk.Hold) / HitInk.Out, 0, 1)
end

-- (2026-11-18, FinalV5 E1) The red edge flash's alpha `age` s after a hit that found it at `from` (0 .. 1): up to full in
-- FlashIn (Quad Out), held FlashHold, gone over FlashOut (Quad Out).
function HitInk.flashAlpha(age: number, from: number?): number
	if age ~= age or age < 0 then
		return 0
	end
	local start = math.clamp(if from ~= nil and from == from then from else 0, 0, 1)
	if age < HitInk.FlashIn then
		local u = age / HitInk.FlashIn
		return start + (1 - start) * (1 - (1 - u) * (1 - u))
	end
	local out = age - HitInk.FlashIn - HitInk.FlashHold
	if out <= 0 then
		return 1
	end
	local u = math.clamp(out / HitInk.FlashOut, 0, 1)
	return 1 - (1 - (1 - u) * (1 - u))
end

-- How strong a hit's goo is: 55 % + damage / 90, at most 1.
function HitInk.strength(damage: number): number
	local amount = if damage == damage then math.max(damage, 0) else 0
	return math.min(1, HitInk.Base + amount * HitInk.PerDamage)
end

-- The hit goo's landing: x1.12 -> x1 over LandTime (reduced motion: x1).
function HitInk.landScale(age: number, reduced: boolean?): number
	if reduced then
		return 1
	end
	return lerp(HitInk.LandFrom, 1, outCubic(math.clamp(age / HitInk.LandTime, 0, 1)))
end

-- The in-ink border's squeeze `age` s after a hit: 1 -> 0.97 -> 1 (reduced motion: 1).
function HitInk.squeeze(age: number, reduced: boolean?): number
	local up, down = HitInk.SqueezeUp, HitInk.SqueezeDown
	if reduced or age ~= age or age <= 0 or age >= up + down then
		return 1
	end
	if age < up then
		return lerp(1, HitInk.SqueezeTo, outQuart(age / up))
	end
	return lerp(HitInk.SqueezeTo, 1, outCubic((age - up) / down))
end

-- The in-ink border's breathing at `now` (reduced motion: still).
function HitInk.breath(now: number, reduced: boolean?): number
	if reduced then
		return 1
	end
	return 1 + HitInk.Breath * math.sin(now * HitInk.BreathRate)
end

-- The drips' stretch at `phase` (0..1 of OozeCycle): down to x1.45, a pause, back up.
function HitInk.ooze(phase: number): number
	local p = phase % 1
	local most = HitInk.OozeMax
	if p < 0.45 then
		return lerp(1, most, inOutSine(p / 0.45))
	elseif p < 0.6 then
		return most
	end
	return lerp(most, 1, outCubic((p - 0.6) / 0.4))
end

-- A drop `age` s after it starts: (fall in design px, width scale, height scale, alpha), nil once it is gone. It
-- stretches off its tip for 0.16 s, then falls (a "slide" one runs slowly down the side goo first), stretching with
-- its speed, and fades out at the end of its life.
function HitInk.dropPose(age: number, slide: boolean): (number?, number, number, number)
	local life = if slide then HitInk.SlideLife else HitInk.DropLife
	if age ~= age or age < 0 or age > life then
		return nil, 1, 1, 0
	end
	local dy, sx, sy
	if age < 0.16 then
		local k = age / 0.16
		dy, sx, sy = 6 * k, 1 - 0.15 * k, 1 + 0.7 * k
	else
		local w = age - 0.16
		local v0 = if slide then 45 else 110
		local g = if slide then 700 + 2200 * math.max(0, w - 0.45) else HitInk.Gravity
		dy = 6 + v0 * w + 0.5 * g * w * w
		sx, sy = 0.88, 1.1 + math.min(0.8, (v0 + g * w) / 1800)
	end
	local alpha = math.min(1, age / 0.05) * (1 - math.clamp((age - life + 0.25) / 0.25, 0, 1))
	return dy, sx, sy, alpha
end

-- A flung droplet `age` s after it starts: (share of its flight 0..1, alpha, scale), nil once it is gone.
function HitInk.flingPose(age: number): (number?, number, number)
	if age ~= age or age < 0 or age > HitInk.FlingLife then
		return nil, 0, 1
	end
	local travel = outCubic(math.clamp(age / 0.25, 0, 1))
	local alpha = math.min(1, age / 0.04) * (1 - math.clamp((age - 0.55) / (HitInk.FlingLife - 0.55), 0, 1))
	return travel, alpha, 0.6 + 0.4 * travel
end

-- How many drops a hit sends: 3 + damage / 25 (rounded), at most 6.
function HitInk.dropCount(damage: number): number
	local amount = if damage == damage then math.max(damage, 0) else 0
	return 3 + math.floor(math.min(3, amount / 25) + 0.5)
end

-- A hit's drops (design px) for the edge point (px, py): down the right / left goo, from the top drips nearest the hit
-- (`tips`: their tips on screen, { X, Y, Width }), or off the bottom goo. `random` gives 0..1.
function HitInk.hitDrops(px: number, py: number, damage: number, random: () -> number, tips: { { number } }): { Placed }
	local out: { Placed } = {}
	for j = 0, HitInk.dropCount(damage) - 1 do
		local delay = 0.08 + j * 0.07 + random() * 0.05
		local size = 14 + random() * 14
		if px >= DESIGN_W - 20 then
			table.insert(out, { Delay = delay, X = 1880 - random() * 40, Y = math.clamp(py + (random() - 0.5) * 320, 170, 880), Size = size, Slide = true })
		elseif px <= 20 then
			table.insert(out, { Delay = delay, X = 40 + random() * 40, Y = math.clamp(py + (random() - 0.5) * 320, 170, 880), Size = size, Slide = true })
		elseif py <= 20 and #tips > 0 then
			local order: { { number } } = {}
			for index, tip in tips do
				table.insert(order, { math.abs(tip[1] - px) + random() * 120, index })
			end
			table.sort(order, function(a, b)
				return a[1] < b[1]
			end)
			local tip = tips[order[(j % math.min(4, #order)) + 1][2]]
			table.insert(out, { Delay = delay, X = tip[1], Y = tip[2] - 4, Size = math.clamp(tip[3] * 0.5, 14, 34), Slide = false })
		else
			table.insert(out, { Delay = delay, X = math.clamp(px + (random() - 0.5) * 600, 120, 1800), Y = 1000 + random() * 25, Size = size, Slide = false })
		end
	end
	return out
end

------------------------------------------------------------------------------------------------
-- Runtime
------------------------------------------------------------------------------------------------

-- A picture's rect in design px (scale units only: the pictures are laid out in scale; offsets are a pixel or two).
local function rectOf(gui: GuiObject, parent: { number }): { number }
	local position, size, anchor = gui.Position, gui.Size, gui.AnchorPoint
	local width, height = size.X.Scale * parent[3], size.Y.Scale * parent[4]
	return {
		parent[1] + position.X.Scale * parent[3] - anchor.X * width,
		parent[2] + position.Y.Scale * parent[4] - anchor.Y * height,
		width,
		height,
	}
end

local function collect(node: Instance, rect: { number }, out: { Masked })
	for _, child in node:GetChildren() do
		if child:IsA("GuiObject") then
			local childRect = rectOf(child, rect)
			if child:IsA("ImageLabel") then
				local gradient = Instance.new("UIGradient")
				gradient.Name = "HitMask"
				gradient.Parent = child
				table.insert(out, {
					Image = child,
					Gradient = gradient,
					Base = child.ImageTransparency,
					Tint = child:GetAttribute("NoTint") ~= true,
					Rect = childRect,
					Off = true,
				})
			end
			collect(child, childRect, out)
		end
	end
end

local function on(border: Instance, name: string): boolean
	return border:GetAttribute(name) ~= false
end

function HitInk.new(border: GuiObject, options: { Seed: number? }?): HitInk
	local parent = border.Parent
	local copy = border:Clone()
	copy.Name = "HitInkBorder"
	copy.Archivable = false
	copy.Visible = false
	local screen = { 0, 0, DESIGN_W, DESIGN_H }
	local masked: { Masked } = {}
	collect(copy, rectOf(copy, screen), masked)
	copy.Parent = parent
	-- the drops' layer, over the hit copy (same ZIndex: later siblings draw on top)
	local layer = Instance.new("Frame")
	layer.Name = "InkDrops"
	layer.Archivable = false
	layer.BackgroundTransparency = 1
	layer.BorderSizePixel = 0
	layer.AnchorPoint = Vector2.zero
	layer.Position = UDim2.fromScale(0, 0)
	layer.Size = UDim2.fromScale(1, 1)
	layer.ZIndex = border.ZIndex
	layer.Active = false
	layer.Parent = parent
	-- the border's drips (when it has them) and where the drops leave it
	local drips: { Drip } = {}
	local tips: { Tip } = {}
	local holder = border:FindFirstChild("Drips")
	if holder ~= nil then
		for _, image in holder:GetChildren() do
			if image:IsA("ImageLabel") then
				table.insert(drips, { Image = image, Position = image.Position, Size = image.Size })
				if image:GetAttribute("NoTint") ~= true then
					local y, h = image.Position.Y.Scale, image.Size.Y.Scale
					local top = y - image.AnchorPoint.Y * h
					table.insert(tips, { X = image.Position.X.Scale, Top = top, Tip = top + h, Width = image.Size.X.Scale })
				end
			end
		end
	end
	if #tips == 0 then
		for _, d in FALLBACK_DRIPS do
			table.insert(tips, { X = d[1], Top = d[2], Tip = d[2], Width = d[3] })
		end
	end
	local seed = if options ~= nil then options.Seed else nil
	-- (2026-11-18, FinalV5 E1) the red edge flash, when the screen has one (hidden until a hit)
	local found = if parent ~= nil then parent:FindFirstChild("HitFlash") else nil
	local flash: ImageLabel? = if found ~= nil and found:IsA("ImageLabel") then found else nil
	if flash ~= nil then
		flash.Visible = false
	end
	local fields: Fields = {
		_border = border,
		_home = border.Size,
		_copy = copy,
		_masked = masked,
		_layer = layer,
		_pool = {},
		_live = {},
		_made = 0,
		_drips = drips,
		_tips = tips,
		_random = if seed ~= nil then Random.new(seed) else Random.new(),
		_hitAt = -math.huge,
		_damage = 0,
		_px = 960,
		_py = 0,
		_side = nil,
		_hits = 0,
		_alpha = 0,
		_dropAt = -math.huge,
		_batchAt = -math.huge,
		_flingAt = -math.huge,
		_inkSince = nil,
		_ooze = 1,
		_oozing = false,
		_spawned = 0,
		_flash = flash,
		_flashAt = -math.huge,
		_flashFrom = 0,
		_flashAlpha = 0,
		_flashes = 0,
	}
	return setmetatable(fields, HitInk)
end

-- A free drop frame (made on demand, at most MaxDrops), or nil.
local function take(self: HitInk): Drop?
	local drop = table.remove(self._pool)
	if drop ~= nil then
		return drop
	end
	if self._made >= HitInk.MaxDrops then
		return nil
	end
	self._made += 1
	local frame = Instance.new("Frame")
	frame.Name = "Drop" .. self._made
	frame.BorderSizePixel = 0
	frame.BackgroundTransparency = 1
	frame.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	local shade = Instance.new("UIGradient") -- darker toward the bottom (multiplies the ink)
	shade.Rotation = 90
	shade.Color = ColorSequence.new(WHITE, Color3.fromRGB(196, 196, 196))
	shade.Parent = frame
	local gloss = Instance.new("Frame")
	gloss.Name = "Gloss"
	gloss.AnchorPoint = Vector2.new(0.5, 0.5)
	gloss.Position = UDim2.fromScale(0.36, 0.3)
	gloss.Size = UDim2.fromScale(0.28, 0.24)
	gloss.BackgroundColor3 = WHITE
	gloss.BackgroundTransparency = 1
	gloss.BorderSizePixel = 0
	corner:Clone().Parent = gloss
	gloss.Parent = frame
	frame.Parent = self._layer
	return { Frame = frame, Gloss = gloss, Kind = "Drop", Start = 0, X = 0, Y = 0, Size = 0, DX = 0, DY = 0 }
end

local function spawn(self: HitInk, kind: string, start: number, x: number, y: number, size: number, ink: Color3, dx: number?, dy: number?)
	local drop = take(self)
	if drop == nil then
		return
	end
	drop.Kind, drop.Start, drop.X, drop.Y, drop.Size = kind, start, x, y, size
	drop.DX, drop.DY = dx or 0, dy or 0
	drop.Frame.BackgroundColor3 = ink
	drop.Frame.AnchorPoint = if kind == "Fling" then Vector2.new(0.5, 0.5) else Vector2.new(0.5, 0)
	drop.Frame.Visible = false
	table.insert(self._live, drop)
	self._spawned += 1
end

local function release(self: HitInk, index: number)
	local drop = table.remove(self._live, index) :: Drop
	drop.Frame.Visible = false
	table.insert(self._pool, drop)
end

-- The drips' tips on screen now (design px): { X, Y, Width }.
local function tipsOnScreen(self: HitInk, ooze: number): { { number } }
	local size = self._border.Size
	local sx, sy = size.X.Scale, size.Y.Scale
	local out: { { number } } = {}
	for _, tip in self._tips do
		local y = tip.Top + (tip.Tip - tip.Top) * ooze
		table.insert(out, { 960 + (tip.X - 0.5) * sx * DESIGN_W, 540 + (y - 0.5) * sy * DESIGN_H, tip.Width * sx * DESIGN_W })
	end
	return out
end

-- A shot hit the viewer from `angle` (radians, the arcs' ring angle) for `damage`, by a shooter in `ink`.
function HitInk.Hit(self: HitInk, now: number, angle: number, damage: number, ink: Color3, reduced: boolean?)
	if angle ~= angle then
		return
	end
	local border = self._border
	local px, py = HitInk.edgePoint(angle)
	self._hits += 1
	if on(border, "HitGoo") then
		self._hitAt, self._damage, self._px, self._py = now, damage, px, py
		self._side = HitInk.sideOf(px, py)
		for _, item in self._masked do
			local rect = item.Rect
			local rotation, values = HitInk.tileRamp(rect[1], rect[2], rect[3], rect[4], px, py)
			local most = 0
			local keys: { NumberSequenceKeypoint } = {}
			for index, value in values do
				most = math.max(most, value)
				table.insert(keys, NumberSequenceKeypoint.new((index - 1) / (#values - 1), 1 - value))
			end
			item.Off = most < 0.01
			item.Gradient.Rotation = rotation
			item.Gradient.Transparency = NumberSequence.new(keys)
			if item.Tint then
				item.Image.ImageColor3 = ink
			end
		end
		-- droplets thrown in from that edge
		if not reduced and now - self._flingAt >= HitInk.FlingGap then
			self._flingAt = now
			local inward = math.atan2(540 - py, 960 - px)
			local random = self._random
			for _ = 1, HitInk.FlingCount do
				local a = inward + (random:NextNumber() - 0.5) * 1.5
				local startX = px + math.cos(a) * HitInk.FlingRadius * 0.9
				local startY = py + math.sin(a) * HitInk.FlingRadius * 0.9
				local distance = HitInk.FlingRadius * (0.35 + 0.65 * random:NextNumber())
				spawn(self, "Fling", now + random:NextNumber() * 0.04, startX, startY, 16 + random:NextNumber() * 14, ink, math.cos(a) * distance, math.sin(a) * distance)
			end
		end
	end
	-- drops run down / off the splashed side ((2026-11-18) only with the goo they run off: HitGoo off, none)
	if on(border, "HitGoo") and on(border, "InkDrops") and not reduced and now - self._batchAt >= HitInk.BatchGap then
		self._batchAt = now
		local random = self._random
		local placed = HitInk.hitDrops(px, py, damage, function(): number
			return random:NextNumber()
		end, tipsOnScreen(self, 1.25))
		for _, item in placed do
			spawn(self, if item.Slide then "Slide" else "Drop", now + item.Delay, item.X, item.Y, item.Size, ink)
		end
	end
end

-- (2026-11-18, FinalV5 E1) A hit on the viewer: the red edge flash starts again from where it is (nothing without
-- Screen.HitFlash).
function HitInk.Flash(self: HitInk, now: number)
	if self._flash == nil or now ~= now then
		return
	end
	self._flashFrom = HitInk.flashAlpha(now - self._flashAt, self._flashFrom)
	self._flashAt = now
	self._flashes += 1
end

-- The Redesign border's extra scale: it breathes while in ink (InkDrops) and squeezes in on a hit (HitGoo).
function HitInk.Pulse(self: HitInk, now: number, inInk: boolean, reduced: boolean?): number
	if reduced then
		return 1
	end
	local border = self._border
	local scale = 1
	if inInk and on(border, "InkDrops") then
		scale *= HitInk.breath(now)
	end
	if on(border, "HitGoo") then
		scale *= HitInk.squeeze(now - self._hitAt)
	end
	return scale
end

-- The squeeze alone (the classic border breathes on its own).
function HitInk.Squeeze(self: HitInk, now: number, reduced: boolean?): number
	if reduced or not on(self._border, "HitGoo") then
		return 1
	end
	return HitInk.squeeze(now - self._hitAt)
end

local function restoreDrips(self: HitInk)
	if not self._oozing then
		return
	end
	self._oozing = false
	self._ooze = 1
	for _, drip in self._drips do
		drip.Image.Position = drip.Position
		drip.Image.Size = drip.Size
	end
end

function HitInk.Step(self: HitInk, state: State)
	local now = state.Now
	local border = self._border
	-- (2026-11-18, FinalV5 E1) the red edge flash over the HUD (not under the open map)
	local flash = self._flash
	if flash ~= nil then
		local alpha = if state.MapOpen then 0 else HitInk.flashAlpha(now - self._flashAt, self._flashFrom)
		self._flashAlpha = alpha
		local shown = alpha > 0.002
		if shown and math.abs(flash.ImageTransparency - (1 - alpha)) > 1e-3 then
			flash.ImageTransparency = 1 - alpha
		end
		if flash.Visible ~= shown then
			flash.Visible = shown
		end
	end
	local hitOn, dropsOn = on(border, "HitGoo"), on(border, "InkDrops")
	local reduced = state.Reduced
	-- the hit goo
	local age = now - self._hitAt
	local alpha = if hitOn and not state.MapOpen then HitInk.envelope(age) * HitInk.strength(self._damage) else 0
	self._alpha = alpha
	local copy = self._copy
	local shown = alpha > 0.002
	if copy.Visible ~= shown then
		copy.Visible = shown
	end
	if shown then
		local scale = HitInk.landScale(age, reduced)
		local home = self._home
		copy.Size = UDim2.new(home.X.Scale * scale, home.X.Offset, home.Y.Scale * scale, home.Y.Offset)
		for _, item in self._masked do
			local value = if item.Off then 1 else 1 - (1 - item.Base) * alpha
			if math.abs(item.Image.ImageTransparency - value) > 1e-3 then
				item.Image.ImageTransparency = value
			end
		end
	end
	-- the drips ooze while the border shows (and the drops leave their tips at their longest)
	local inInk = state.InInk and not state.MapOpen
	if inInk then
		self._inkSince = self._inkSince or now
	else
		self._inkSince = nil
	end
	local ooze = 1
	if dropsOn and not reduced and border.Visible and #self._drips > 0 then
		local since = self._inkSince or now
		ooze = HitInk.ooze((now - since) / HitInk.OozeCycle)
		self._ooze, self._oozing = ooze, true
		for _, drip in self._drips do
			local position, size = drip.Position, drip.Size
			local top = position.Y.Scale - drip.Image.AnchorPoint.Y * size.Y.Scale
			local height = size.Y.Scale * ooze
			drip.Image.Size = UDim2.new(size.X.Scale, size.X.Offset, height, size.Y.Offset)
			drip.Image.Position = UDim2.new(position.X.Scale, position.X.Offset, top + drip.Image.AnchorPoint.Y * height, position.Y.Offset)
		end
	else
		restoreDrips(self)
	end
	-- about 3 drops a second fall off the drips while in enemy ink
	if dropsOn and inInk and not reduced and state.BorderAlpha > HitInk.DripAlpha and now - self._dropAt >= HitInk.DripGap then
		self._dropAt = now
		local tips = tipsOnScreen(self, ooze)
		if #tips > 0 then
			local tip = tips[self._random:NextInteger(1, #tips)]
			spawn(self, "Drop", now, tip[1], tip[2] - 4, math.clamp(tip[3] * 0.5, 14, 34), state.Ink)
		end
	end
	-- the drops and droplets
	local live = self._live
	if state.MapOpen or reduced then
		for index = #live, 1, -1 do
			release(self, index)
		end
		return
	end
	local pixel = self._layer.AbsoluteSize.Y / DESIGN_H
	if pixel <= 0 then
		pixel = 1
	end
	for index = #live, 1, -1 do
		local drop = live[index]
		local t = now - drop.Start
		if t < 0 then
			continue
		end
		local frame = drop.Frame
		local a: number
		if drop.Kind == "Fling" then
			local travel, flingAlpha, scale = HitInk.flingPose(t)
			if travel == nil then
				release(self, index)
				continue
			end
			local size = drop.Size * scale * pixel
			frame.Position = UDim2.fromScale((drop.X + drop.DX * travel) / DESIGN_W, (drop.Y + drop.DY * travel) / DESIGN_H)
			frame.Size = UDim2.fromOffset(size, size)
			a = flingAlpha
		else
			local dy, sx, sy, dropAlpha = HitInk.dropPose(t, drop.Kind == "Slide")
			if dy == nil or drop.Y + dy > DESIGN_H + 60 then
				release(self, index)
				continue
			end
			frame.Position = UDim2.fromScale(drop.X / DESIGN_W, (drop.Y - 0.35 * drop.Size + (dy :: number)) / DESIGN_H)
			frame.Size = UDim2.fromOffset(drop.Size * sx * pixel, drop.Size * 1.2 * sy * pixel)
			a = dropAlpha
		end
		frame.BackgroundTransparency = 1 - a
		drop.Gloss.BackgroundTransparency = 1 - 0.9 * a
		if not frame.Visible then
			frame.Visible = true
		end
	end
end

-- A new round / respawn: nothing showing, the drips at rest.
function HitInk.Clear(self: HitInk)
	self._hitAt = -math.huge
	self._alpha = 0
	self._copy.Visible = false
	-- (2026-11-18, FinalV5 E1) no flash left over
	self._flashAt = -math.huge
	self._flashFrom = 0
	self._flashAlpha = 0
	if self._flash ~= nil then
		(self._flash :: ImageLabel).Visible = false
	end
	self._inkSince = nil
	for index = #self._live, 1, -1 do
		release(self, index)
	end
	restoreDrips(self)
end

function HitInk.Inspect(self: HitInk): { [string]: any }
	local showing, pending = 0, 0
	for _, drop in self._live do
		if drop.Frame.Visible then
			showing += 1
		else
			pending += 1
		end
	end
	local lit = 0
	for _, item in self._masked do
		if not item.Off then
			lit += 1
		end
	end
	return {
		HitShown = self._copy.Visible,
		HitAlpha = self._alpha,
		HitSide = self._side,
		HitDamage = self._damage,
		Hits = self._hits,
		Lit = lit, -- pictures of the hit copy inside the mask
		Pictures = #self._masked,
		Drops = showing,
		Pending = pending,
		Spawned = self._spawned,
		Frames = self._made,
		Drips = #self._drips,
		Tips = #self._tips,
		Ooze = self._ooze,
		-- (2026-11-18, FinalV5 E1) the red edge flash: nil without Screen.HitFlash
		Flash = if self._flash ~= nil
			then {
				Shown = (self._flash :: ImageLabel).Visible,
				Alpha = math.floor(self._flashAlpha * 1000 + 0.5) / 1000,
				Count = self._flashes,
				At = self._flashAt,
			}
			else nil,
	}
end

function HitInk.Destroy(self: HitInk)
	if self._flash ~= nil then
		(self._flash :: ImageLabel).Visible = false -- (2026-11-18) the template's own part stays, hidden
	end
	self._copy:Destroy()
	self._layer:Destroy()
	table.clear(self._live)
	table.clear(self._pool)
	restoreDrips(self)
end

return HitInk
