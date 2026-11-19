--!strict
--[[
	CrosshairRig (2026-10-12, crosshair redesign: reference/crosshair_redesign/PLAN.md) — the per-class crosshair and the
	ink gauge drawn inside GameplayHUDScreen.Screen.Crosshair. They replace the Reticle image and the vertical InkTank
	(GameplayScreen hides those; the template's Crosshair attribute CrosshairStyle = "Classic" keeps the old ones).

	  * Six crosshairs (CrosshairConfig.Styles), picked per weapon (styleFor): Rifle (cross + dot), SMG (four arcs),
	    Sniper (brackets that close as the charge fills, a ring of ticks, gold at full), Explosive (ring + notches, a dashed
	    splash ring while a rocket is loaded), Shotgun (pellet ring + ticks), Pistol (compact cross).
	  * Bloom from ReticleState.Spread above the gun's first-shot cone; kicks per shot; hit-marker ticks (white, gold for
	    a heavy hit, red for a splat); the enemy-hover red; arms at 50 % while reloading and a "ready" pop after.
	  * Squid form (the user's request, measured from their reference video): the whole rig, gauge included, snaps 20
	    degrees toward the way the player moves (right = clockwise, left = counter-clockwise) in 0.05 s, snaps across on
	    a direction change, and eases back upright when they pop out (tau 0.075 s). The centre never moves.
	  * The ink gauge: a drop icon over a pill bar at the reference's recharge-widget spot; the share (fill) and the
	    fade come from GameplayScreen's existing gauge logic (SetGauge / SetGaugeAlpha).

	Drawing: every part is a pair of Frames, a navy one behind a white one (no UIStroke on the strokes, so joints don't
	get dark seams), positioned in design px about the Crosshair box's centre; the tilt is applied to each part's
	position and Rotation (the root itself never rotates). Rings are two Frames with UIStrokes. The root's UIScale
	carries the box's size (AbsoluteSize / 200) x the HUD's entrance pose x the feedback kick x the ready pop.
	Transparencies are only written while no UiScreens fade owns the screen (Render's `still`).

	CrosshairRig.Sim is the pure state (specs step it directly).
	Owner: crosshair redesign session (2026-10-12).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrosshairConfig = require(ReplicatedStorage.Shared.Config.CrosshairConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

local STYLES: any = CrosshairConfig.Styles
local MOTION: any = CrosshairConfig.Motion
local GAUGE: any = CrosshairConfig.Gauge
local LOOK: any = CrosshairConfig.Look
local DESIGN = 200 -- the Crosshair box in design px
local NEVER = -math.huge
local STYLE_ORDER = { "Rifle", "SMG", "Sniper", "Explosive", "Shotgun", "Pistol" }

export type StepInput = {
	WeaponId: string?,
	Spread: number?, -- ReticleState.Spread (degrees); the rig subtracts the gun's first-shot cone
	Charge: number?, -- 0..1
	Zoom: number?, -- 0..1
	Hostile: boolean?,
	Squid: boolean?,
	Swim: number?, -- 0..1
	Lateral: number?, -- -1..1, camera-relative sideways movement, right +
	YawRate: number?, -- degrees/s of camera turn, right + (2026-10-12: no longer picks the squid tilt's side)
	Reloading: boolean?,
	Ammo: number?,
	Reduced: boolean?,
}

------------------------------------------------------------------------------------------------
-- Maths
------------------------------------------------------------------------------------------------

local function clamp(x: number, a: number, b: number): number
	return if x < a then a elseif x > b then b else x
end
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end
local function smooth(t: number): number
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function easeOut(t: number): number
	return 1 - (1 - clamp(t, 0, 1)) ^ 3
end
local function backOut(t: number): number
	t = clamp(t, 0, 1)
	local c = 1.9
	return 1 + (c + 1) * (t - 1) ^ 3 + c * (t - 1) ^ 2
end
local function approach(value: number, target: number, rate: number, dt: number): number
	return target + (value - target) * math.exp(-rate * dt)
end
local function hash(n: number): number
	local s = math.sin(n * 127.1 + 311.7) * 43758.5453
	return s - math.floor(s)
end
local function sign(x: number): number
	return if x < 0 then -1 else 1
end

------------------------------------------------------------------------------------------------
-- Sim: the pure state
------------------------------------------------------------------------------------------------

local Sim = {}

export type SimState = {
	Now: number,
	Style: string,
	WeaponId: string?,
	PrevStyle: string?,
	PrevGap: number,
	PrevLoaded: boolean,
	SwitchAt: number,
	Gap: number, -- bloom, px
	Kick: number, -- px (cross / arcs / brackets) or a ratio of the radius (rings)
	Shots: number,
	ShotAt: number,
	Squid: boolean,
	SquidAt: number, -- the last dive or side switch (the snap's start)
	SurfaceAt: number,
	Tilt: number, -- degrees, + = clockwise (right)
	TiltFrom: number,
	Side: number, -- 1 right, -1 left
	Pop: number, -- px: the squid pop / hold
	Charge: number,
	FullAt: number,
	Zoom: number,
	Hostile: number, -- 0..1
	HitAt: number,
	HitKind: string,
	Reloading: boolean,
	ReadyAt: number,
	Loaded: boolean,
	ArmedAt: number,
	Reduced: boolean,
}

function Sim.new(style: string?): SimState
	return {
		Now = 0,
		Style = style or CrosshairConfig.Default,
		WeaponId = nil,
		PrevStyle = nil,
		PrevGap = 0,
		PrevLoaded = true,
		SwitchAt = NEVER,
		Gap = 0,
		Kick = 0,
		Shots = 0,
		ShotAt = NEVER,
		Squid = false,
		SquidAt = NEVER,
		SurfaceAt = NEVER,
		Tilt = 0,
		TiltFrom = 0,
		Side = 1,
		Pop = 0,
		Charge = 0,
		FullAt = NEVER,
		Zoom = 0,
		Hostile = 0,
		HitAt = NEVER,
		HitKind = "hit",
		Reloading = false,
		ReadyAt = NEVER,
		Loaded = true,
		ArmedAt = NEVER,
		Reduced = false,
	}
end

-- The style a weapon draws: CrosshairConfig.Weapons, then its WeaponConfig Reticle kind (ByReticle), then Default.
local function styleFor(weaponId: string?): string
	if weaponId ~= nil and weaponId ~= "" then
		local mapped = (CrosshairConfig.Weapons :: any)[weaponId]
		if mapped ~= nil and STYLES[mapped] ~= nil then
			return mapped
		end
		local def = (WeaponConfig.Weapons :: any)[weaponId]
		if type(def) == "table" and type(def.Reticle) == "string" then
			local byKind = (CrosshairConfig.ByReticle :: any)[def.Reticle]
			if byKind ~= nil and STYLES[byKind] ~= nil then
				return byKind
			end
		end
	end
	return CrosshairConfig.Default
end

-- The gun's first-shot cone in degrees (WeaponConfig Spread.Ground x FirstShotScale): no bloom at rest.
local function minSpread(weaponId: string?): number
	local def = if weaponId ~= nil then (WeaponConfig.Weapons :: any)[weaponId] else nil
	local spread = if type(def) == "table" then def.Spread else nil
	if type(spread) ~= "table" or type(spread.Ground) ~= "number" then
		return 0
	end
	return spread.Ground * (if type(spread.FirstShotScale) == "number" then spread.FirstShotScale else 1)
end

-- Advances the state to `now` (dt seconds since the last step).
function Sim.step(s: SimState, now: number, dt: number, input: StepInput)
	s.Now = now
	-- the weapon and its style: a new gun swings in (the old style collapses when the style changes)
	local weaponId = input.WeaponId
	local style = styleFor(weaponId)
	if weaponId ~= s.WeaponId then
		if s.WeaponId ~= nil then
			s.SwitchAt = now
			s.PrevStyle = if style ~= s.Style then s.Style else nil
			s.PrevGap = s.Gap
			s.PrevLoaded = s.Loaded
			s.Kick = 0
			s.Charge = 0
		end
		s.WeaponId = weaponId
		s.Style = style
	elseif style ~= s.Style then
		s.Style = style
	end
	local st = STYLES[s.Style]
	-- bloom: the live spread above the first-shot cone
	local over = math.max(0, (input.Spread or 0) - minSpread(weaponId))
	local target = math.min(st.Max or 0, over * (st.PerDeg or 0))
	s.Gap = approach(s.Gap, target, if target > s.Gap then MOTION.BloomOpen else MOTION.BloomClose, dt)
	s.Kick = approach(s.Kick, 0, if st.Kind == "Brackets" then MOTION.SniperKickClose else MOTION.KickClose, dt)
	-- squid tilt: toward the way the player moves sideways, else the last side. (2026-10-12, user: "Crosshair shifting
	-- right and left when in squid mode") The camera's turn no longer picks the side: steering with the mouse while
	-- swimming straight flipped the tilt across (+-20 degrees) on every change of turn direction.
	local reduced = input.Reduced == true
	s.Reduced = reduced
	local squid = input.Squid == true
	local lateral = input.Lateral or 0
	local side = s.Side
	if math.abs(lateral) > MOTION.SideDead then
		side = sign(lateral)
	end
	if squid and not s.Squid then
		s.Side = side
		s.SquidAt = now
		s.TiltFrom = s.Tilt
		s.Pop = math.max(s.Pop, MOTION.SquidPop)
	elseif squid and side ~= s.Side then
		s.Side = side
		s.SquidAt = now
		s.TiltFrom = s.Tilt
		s.Pop = math.min(MOTION.SquidPop, s.Pop + MOTION.SidePop) -- the arms open a little more on a side switch
	elseif not squid then
		s.Side = side
	end
	if not squid and s.Squid then
		s.SurfaceAt = now
	end
	s.Squid = squid
	local tiltTo = (if reduced then CrosshairConfig.Reduced.Tilt else MOTION.Tilt) * s.Side
	if squid then
		local p = (now - s.SquidAt) / MOTION.TiltIn
		s.Tilt = if p < 1 then lerp(s.TiltFrom, tiltTo, easeOut(p)) else tiltTo
		s.Pop = approach(s.Pop, MOTION.SquidHold * clamp(input.Swim or 1, 0, 1), MOTION.SquidSettle, dt)
	else
		s.Tilt *= math.exp(-dt / MOTION.TiltOutTau)
		if math.abs(s.Tilt) < 1e-3 then
			s.Tilt = 0
		end
		s.Pop = approach(s.Pop, 0, MOTION.BloomClose, dt)
	end
	if reduced then
		s.Tilt = 0
	end
	-- sniper charge (gold flash when it fills), zoom, enemy-hover red
	local was = s.Charge
	s.Charge = clamp(input.Charge or 0, 0, 1)
	if s.Charge >= 0.999 and was < 0.999 then
		s.FullAt = now
	end
	s.Zoom = clamp(input.Zoom or 0, 0, 1)
	s.Hostile = approach(s.Hostile, if input.Hostile then 1 else 0, MOTION.HostileRate, dt)
	-- reloads: a "ready" pop when one ends; the rocket re-arms
	local reloading = input.Reloading == true
	if s.Reloading and not reloading then
		s.ReadyAt = now
	end
	s.Reloading = reloading
	local loaded = not reloading and (input.Ammo == nil or input.Ammo > 0)
	if loaded and not s.Loaded then
		s.ArmedAt = now
	end
	s.Loaded = loaded
end

-- The local player fired: the class's kick (the sniper's brackets jump out; the rings punch).
function Sim.shot(s: SimState, now: number)
	local st = STYLES[s.Style]
	s.Shots += 1
	s.ShotAt = now
	if st.Kind == "Brackets" then
		s.Kick = st.Kick
	else
		s.Kick += st.Kick
	end
end

function Sim.hit(s: SimState, now: number, kind: string)
	s.HitAt = now
	s.HitKind = if kind == "kill" or kind == "head" then kind else "hit"
end

-- px the parts sit beyond the style's rest (bloom + kick + squid pop).
function Sim.arms(s: SimState): number
	local st = STYLES[s.Style]
	local kick = if st.Kind == "Ring" or st.Kind == "Blast" then s.Kick * (st.Radius or 0) else s.Kick
	return s.Gap + s.Pop + kick
end

------------------------------------------------------------------------------------------------
-- Drawing primitives
------------------------------------------------------------------------------------------------

type Part = {
	Frame: GuiObject,
	Used: number,
	X: number,
	Y: number,
	W: number,
	H: number,
	R: number,
	T: number,
	C: Color3?,
}

type Seg = { Back: Part, Front: Part }

local function newFrame(parent: Instance, name: string, z: number, color: Color3, round: boolean): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Archivable = false
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 0
	f.ZIndex = z
	f.Visible = false
	f.Active = false
	if round then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = f
	end
	f.Parent = parent
	return f
end

local function newPart(frame: GuiObject): Part
	return { Frame = frame, Used = -1, X = math.huge, Y = math.huge, W = -1, H = -1, R = math.huge, T = -1, C = nil }
end

-- Writes a part: centre (x, y) in design px from the rig's centre, size, rotation, transparency, colour.
local function put(part: Part, frameId: number, x: number, y: number, w: number, h: number, r: number, transparency: number, color: Color3?, still: boolean)
	part.Used = frameId
	local f = part.Frame
	if not f.Visible then
		f.Visible = true
	end
	if math.abs(part.X - x) > 0.01 or math.abs(part.Y - y) > 0.01 then
		part.X, part.Y = x, y
		f.Position = UDim2.new(0.5, x, 0.5, y)
	end
	if math.abs(part.W - w) > 0.01 or math.abs(part.H - h) > 0.01 then
		part.W, part.H = w, h
		f.Size = UDim2.fromOffset(w, h)
	end
	if math.abs(part.R - r) > 0.05 then
		part.R = r
		f.Rotation = r
	end
	if color ~= nil and part.C ~= color then
		part.C = color
		if f:IsA("ImageLabel") then
			(f :: ImageLabel).ImageColor3 = color
		else
			f.BackgroundColor3 = color
		end
	end
	if not still and math.abs(part.T - transparency) > 0.004 then
		part.T = transparency
		if f:IsA("ImageLabel") then
			(f :: ImageLabel).ImageTransparency = transparency
		else
			f.BackgroundTransparency = transparency
		end
	end
end

------------------------------------------------------------------------------------------------
-- The rig
------------------------------------------------------------------------------------------------

local CrosshairRig = {}
CrosshairRig.__index = CrosshairRig
CrosshairRig.Sim = Sim
CrosshairRig.styleFor = styleFor
CrosshairRig.minSpread = minSpread

type RigData = {
	_crosshair: GuiObject,
	_root: Frame,
	_scale: UIScale,
	_s: SimState,
	_frameId: number,
	_all: { Part },
	_segs: { [string]: { Seg } }, -- per style, plus "Ticks"
	_rings: { [string]: { Back: Frame, Front: Frame, BackStroke: UIStroke, FrontStroke: UIStroke, Part: Part, BackPart: Part } },
	_gauge: { Track: Seg, Fill: Part, Outline: Part, Ghost: Part, Solid: Part },
	_poseScale: number,
	_poseShown: boolean,
	_kick: number,
	_red: number,
	_gaugeFraction: number,
	_gaugeShow: number,
	_gaugeLow: boolean,
	_gaugeColor: Color3, -- (2026-10-12, user request) the player's team ink (white without one)
	_now: number,
	_visible: boolean,
	_destroyed: boolean,
}

export type Rig = typeof(setmetatable({} :: RigData, CrosshairRig))

local function newSeg(self: RigData, name: string, z: number): Seg
	local back = newFrame(self._root, name .. "Back", z, LOOK.Outline, true)
	local front = newFrame(self._root, name, z + 1, LOOK.White, true)
	local seg = { Back = newPart(back), Front = newPart(front) }
	table.insert(self._all, seg.Back)
	table.insert(self._all, seg.Front)
	return seg
end

local function newRing(self: RigData, name: string, z: number)
	local function make(suffix: string, zz: number, color: Color3): (Frame, UIStroke)
		local f = newFrame(self._root, name .. suffix, zz, color, true)
		f.BackgroundTransparency = 1
		local stroke = Instance.new("UIStroke")
		stroke.Color = color
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.LineJoinMode = Enum.LineJoinMode.Round
		stroke.Parent = f
		return f, stroke
	end
	local back, backStroke = make("Back", z, LOOK.Outline)
	local front, frontStroke = make("", z + 1, LOOK.White)
	local ring = { Back = back, Front = front, BackStroke = backStroke, FrontStroke = frontStroke, Part = newPart(front), BackPart = newPart(back) }
	ring.Part.T = 1
	ring.BackPart.T = 1
	table.insert(self._all, ring.Part)
	table.insert(self._all, ring.BackPart)
	return ring
end

local function newImage(self: RigData, name: string, z: number, color: Color3, asset: string?): Part
	local image = Instance.new("ImageLabel")
	image.Name = name
	image.Archivable = false
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.BackgroundTransparency = 1
	image.BorderSizePixel = 0
	image.Image = asset or GAUGE.IconImage
	image.ImageColor3 = color
	image.ScaleType = Enum.ScaleType.Stretch
	image.ZIndex = z
	image.Visible = false
	image.Active = false
	image.Parent = self._root
	local part = newPart(image)
	table.insert(self._all, part)
	return part
end

function CrosshairRig.new(crosshair: GuiObject): Rig
	local root = Instance.new("Frame")
	root.Name = "CrosshairRig"
	root.Archivable = false
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(DESIGN, DESIGN)
	root.ZIndex = crosshair.ZIndex
	root.Active = false
	local scale = Instance.new("UIScale")
	scale.Name = "RigScale"
	scale.Parent = root
	root:SetAttribute("Note", "Runtime crosshair (CrosshairRig, 2026-10-12): per-class parts + the ink gauge")
	local data: RigData = {
		_crosshair = crosshair,
		_root = root,
		_scale = scale,
		_s = Sim.new(),
		_frameId = 0,
		_all = {},
		_segs = {},
		_rings = {},
		_gauge = nil :: any,
		_poseScale = 1,
		_poseShown = true,
		_kick = 1,
		_red = 0,
		_gaugeFraction = 1,
		_gaugeShow = 0,
		_gaugeLow = false,
		_gaugeColor = LOOK.White,
		_now = 0,
		_visible = true,
		_destroyed = false,
	}
	local z = crosshair.ZIndex + 1
	-- every style's parts exist from the start (a screen fade records them; switching only shows / hides)
	local counts: { [string]: number } = {
		Rifle = 5,
		Pistol = 5,
		SMG = 4 * STYLES.SMG.Segments + 1,
		Sniper = 2 * STYLES.Sniper.Segments + STYLES.Sniper.RingTicks + 1,
		Explosive = 4 + STYLES.Explosive.Dashes + 1,
		Shotgun = 4 + 1,
		Ticks = 4,
	}
	for name, count in counts do
		local list = {}
		for index = 1, count do
			table.insert(list, newSeg(data, name .. index, z + (if name == "Ticks" then 4 else 0)))
		end
		data._segs[name] = list
	end
	data._rings.Explosive = newRing(data, "ExplosiveRing", z)
	data._rings.Shotgun = newRing(data, "ShotgunRing", z)
	-- the gauge: track (navy + white), fill, the drop's outline, ghost and solid (the solid is cropped to the share)
	data._gauge = {
		Track = newSeg(data, "GaugeTrack", z),
		Fill = newPart(newFrame(root, "GaugeFill", z + 2, LOOK.White, true)),
		Outline = newImage(data, "GaugeDropOutline", z, LOOK.Outline, GAUGE.OutlineImage),
		Ghost = newImage(data, "GaugeDrop", z + 1, LOOK.White),
		Solid = newImage(data, "GaugeDropFill", z + 2, LOOK.White),
	}
	table.insert(data._all, data._gauge.Fill)
	root.Parent = crosshair
	return setmetatable(data, CrosshairRig) :: any
end

function CrosshairRig.Step(self: Rig, now: number, dt: number, input: StepInput)
	self._now = now
	Sim.step(self._s, now, math.max(dt, 0), input)
end

function CrosshairRig.Shot(self: Rig, now: number)
	Sim.shot(self._s, now)
end

function CrosshairRig.Hit(self: Rig, now: number, kind: string)
	Sim.hit(self._s, now, kind)
end

-- `color` (2026-10-12, user request): the ink the gauge fills with, the player's team ink (white when nil).
function CrosshairRig.SetGauge(self: Rig, fraction: number, low: boolean, color: Color3?)
	self._gaugeFraction = clamp(if fraction == fraction then fraction else 0, 0, 1)
	self._gaugeLow = low == true
	self._gaugeColor = if typeof(color) == "Color3" then color else LOOK.White
end

function CrosshairRig.SetGaugeAlpha(self: Rig, show: number)
	self._gaugeShow = clamp(show, 0, 1)
end

function CrosshairRig.SetPose(self: Rig, scale: number, shown: boolean, kick: number, red: number)
	self._poseScale = scale
	self._poseShown = shown
	self._kick = kick
	self._red = clamp(red, 0, 1)
end

------------------------------------------------------------------------------------------------
-- Render
------------------------------------------------------------------------------------------------

type Draw = {
	Frame: number,
	Still: boolean,
	Tilt: number, -- degrees: the whole rig's turn
	K: number, -- geometry scale (the old style's collapse)
	Alpha: number,
	ArmAlpha: number,
	Color: Color3,
}

local function rotate(x: number, y: number, degrees: number): (number, number)
	if degrees == 0 then
		return x, y
	end
	local a = math.rad(degrees)
	local c, s = math.cos(a), math.sin(a)
	return x * c - y * s, x * s + y * c
end

-- A stroke from its centre (x, y), along `angle` degrees, `len` long (end caps included) and `w` wide.
local function stroke(seg: Seg, d: Draw, x: number, y: number, len: number, w: number, angle: number, alpha: number, color: Color3?)
	local k = d.K
	local px, py = rotate(x * k, y * k, d.Tilt)
	local ow = LOOK.OutlineWidth
	local L, W = math.max(len * k, w * k), w * k
	local a = d.Alpha * alpha
	put(seg.Back, d.Frame, px, py, L + 2 * ow, W + 2 * ow, angle + d.Tilt, 1 - (1 - LOOK.OutlineTransparency) * a, nil, d.Still)
	put(seg.Front, d.Frame, px, py, L, W, angle + d.Tilt, 1 - a, color or d.Color, d.Still)
end

local function dot(seg: Seg, d: Draw, size: number, alpha: number)
	stroke(seg, d, 0, 0, size, size, 0, alpha)
end

-- A full ring of centre-line radius r and width w (UIStrokes draw outside a Frame's edge).
local function ring(self: RigData, key: string, d: Draw, r: number, w: number, alpha: number)
	local ringData = self._rings[key]
	local k = d.K
	local ow = LOOK.OutlineWidth
	local inner = math.max(0, r * k - w * k / 2)
	local a = d.Alpha * alpha
	local frontPart, backPart = ringData.Part, ringData.BackPart
	frontPart.Used, backPart.Used = d.Frame, d.Frame
	if not ringData.Front.Visible then
		ringData.Front.Visible = true
		ringData.Back.Visible = true
	end
	if math.abs(frontPart.W - inner) > 0.01 then
		frontPart.W = inner
		ringData.Front.Size = UDim2.fromOffset(inner * 2, inner * 2)
		ringData.Front.Position = UDim2.fromScale(0.5, 0.5)
		local backInner = math.max(0, inner - ow)
		ringData.Back.Size = UDim2.fromOffset(backInner * 2, backInner * 2)
		ringData.Back.Position = UDim2.fromScale(0.5, 0.5)
	end
	if math.abs(frontPart.H - w * k) > 0.01 then
		frontPart.H = w * k
		ringData.FrontStroke.Thickness = w * k
		ringData.BackStroke.Thickness = w * k + 2 * ow
	end
	if frontPart.C ~= d.Color then
		frontPart.C = d.Color
		ringData.FrontStroke.Color = d.Color
	end
	if not d.Still and math.abs(frontPart.T - (1 - a)) > 0.004 then
		frontPart.T = 1 - a
		ringData.FrontStroke.Transparency = 1 - a
		ringData.BackStroke.Transparency = 1 - (1 - LOOK.OutlineTransparency) * a
	end
end

-- An arc of radius r about (cx, cy) from a0 to a1 degrees, drawn as `n` strokes from `segs`, starting at `first`.
local function arc(segs: { Seg }, first: number, n: number, d: Draw, cx: number, cy: number, r: number, a0: number, a1: number, w: number, alpha: number, color: Color3?): number
	local step = (a1 - a0) / n
	local half = math.rad(step / 2)
	local chord = 2 * r * math.sin(math.abs(half))
	for i = 0, n - 1 do
		local am = a0 + step * (i + 0.5)
		local rad = math.rad(am)
		local rr = r * math.cos(half)
		stroke(segs[first + i], d, cx + math.cos(rad) * rr, cy + math.sin(rad) * rr, chord + w, w, am + 90, alpha, color)
	end
	return first + n
end

local function drawStyle(self: RigData, name: string, d: Draw, spread: number, kick: number)
	local s = self._s
	local st = STYLES[name]
	local segs = self._segs[name]
	local kind = st.Kind
	if kind == "Cross" then
		local dist = st.Rest + spread + kick
		for q = 0, 3 do
			local a = math.rad(q * 90)
			stroke(segs[q + 1], d, math.cos(a) * dist, math.sin(a) * dist, st.Len, st.Width, q * 90, d.ArmAlpha)
		end
		dot(segs[5], d, st.Dot, 1)
	elseif kind == "Arcs" then
		local jitter = if s.Now - s.ShotAt < st.JitterTime and not s.Reduced then st.Jitter else 0
		local base = st.Radius + spread + kick
		local index = 1
		for q = 0, 3 do
			local r = base + (hash(s.Shots * 4 + q) - 0.5) * 2 * jitter
			local mid = 45 + q * 90
			index = arc(segs, index, st.Segments, d, 0, 0, r, mid - st.Arc / 2, mid + st.Arc / 2, st.Width, d.ArmAlpha)
		end
		dot(segs[index], d, st.Dot, 1)
	elseif kind == "Brackets" then
		local charge = easeOut(s.Charge)
		local rest = lerp(st.Rest, st.Zoomed, s.Zoom)
		local gap = lerp(rest, st.Charged, charge) + kick + spread
		local R = st.Height * st.Height / (8 * st.Sag) + st.Sag / 2
		local half = math.deg(math.asin(clamp(st.Height / 2 / R, 0, 1)))
		local index = 1
		for _, side in { -1, 1 } do
			local base = if side > 0 then 0 else 180
			index = arc(segs, index, st.Segments, d, side * (gap - R), 0, R, base - half, base + half, st.Width, d.ArmAlpha)
		end
		-- the charge ring: ticks fill clockwise from the top; gold flash at full
		local full = if s.FullAt > NEVER then math.max(0, 1 - (s.Now - s.FullAt) / MOTION.FullFlash) else 0
		local count = st.RingTicks
		local shown = if s.Charge > 0.001 then math.floor(s.Charge * count + 1e-4) else 0
		local rr = st.Ring * (1 + MOTION.FullFlashGrow * full)
		local tickColor = d.Color:Lerp(LOOK.Gold, full)
		local tickLen = 2 * rr * math.sin(math.pi / count) * 0.6 + st.RingWidth * 0.5
		for i = 0, shown - 1 do
			local a = -90 + (i + 0.5) * 360 / count
			local rad = math.rad(a)
			stroke(segs[index + i], d, math.cos(rad) * rr, math.sin(rad) * rr, tickLen, st.RingWidth, a + 90, 1, tickColor)
		end
		dot(segs[index + count], d, st.Dot, 1)
	elseif kind == "Blast" then
		local r = st.Radius * (1 + kick) + spread * 0.5
		local ringAlpha = (if s.Loaded then 1 else st.UnloadedAlpha) * d.ArmAlpha
		ring(self, "Explosive", d, r, st.Width, ringAlpha)
		for q = 0, 3 do
			local a = 45 + q * 90
			local rad = math.rad(a)
			local c = r - st.Notch / 2
			stroke(segs[q + 1], d, math.cos(rad) * c, math.sin(rad) * c, st.Notch + st.Width, st.Width, a, ringAlpha)
		end
		if s.Loaded then
			local armed = if s.ArmedAt > NEVER then clamp((s.Now - s.ArmedAt) / st.ArmTime, 0, 1) else 1
			if s.Reduced then
				armed = 1
			end
			local ro = st.Outer * lerp(0.6, 1, backOut(armed))
			local spin = (1 - easeOut(armed)) * 45
			local halfArc = math.rad(st.DashArc / 2)
			for q = 0, st.Dashes - 1 do
				local m = q * (360 / st.Dashes) + spin + 22.5
				local rad = math.rad(m)
				local c = ro * math.cos(halfArc)
				stroke(segs[5 + q], d, math.cos(rad) * c, math.sin(rad) * c, 2 * ro * math.sin(halfArc) + st.DashWidth, st.DashWidth, m + 90, st.DashAlpha * smooth(armed * 1.5))
			end
		end
		dot(segs[5 + st.Dashes], d, st.Dot, 1)
	elseif kind == "Ring" then
		local r = st.Radius * (1 + kick) + spread
		ring(self, "Shotgun", d, r, st.Width, d.ArmAlpha)
		for q = 0, 3 do
			local a = q * 90
			local rad = math.rad(a)
			local c = r + st.TickGap + st.Tick / 2
			stroke(segs[q + 1], d, math.cos(rad) * c, math.sin(rad) * c, st.Tick + st.Width, st.Width, a, d.ArmAlpha)
		end
		dot(segs[5], d, st.Dot, 1)
	end
end

local function drawTicks(self: RigData, d: Draw)
	local s = self._s
	local kill = s.HitKind == "kill"
	local p = (s.Now - s.HitAt) / (if kill then MOTION.KillTicks else MOTION.HitTicks)
	if p < 0 or p >= 1 then
		return
	end
	local color = if kill then LOOK.Red elseif s.HitKind == "head" then LOOK.Gold else LOOK.White
	local r0 = MOTION.HitTickRadius + MOTION.HitTickGrow * easeOut(p) + (if kill then 4 else 0)
	local len = if kill then MOTION.KillTickLen else MOTION.HitTickLen
	local w = if kill then MOTION.KillTickWidth else MOTION.HitTickWidth
	local segs = self._segs.Ticks
	local tickDraw = table.clone(d)
	tickDraw.K = 1
	for q = 0, 3 do
		local a = 45 + q * 90
		local rad = math.rad(a)
		local c = r0 + len / 2
		stroke(segs[q + 1], tickDraw, math.cos(rad) * c, math.sin(rad) * c, len + w, w, a, 1 - smooth(p), color)
	end
end

local function drawGauge(self: RigData, d: Draw)
	local alpha = smooth(self._gaugeShow) * d.Alpha
	if alpha <= 0.002 then
		return
	end
	local g = self._gauge
	local frac = self._gaugeFraction
	local low = self._gaugeLow
	local pulse = if low then 0.5 + 0.5 * math.sin(self._now * GAUGE.LowPulseRate) else 0
	local gd = table.clone(d)
	gd.K = 1
	gd.Alpha = alpha
	-- the track: translucent white over the navy outline
	local tx, ty = rotate(GAUGE.BarX, GAUGE.BarY, d.Tilt)
	local ow = LOOK.OutlineWidth
	put(g.Track.Back, d.Frame, tx, ty, GAUGE.BarWidth + 2 * ow, GAUGE.BarHeight + 2 * ow, d.Tilt, 1 - (1 - GAUGE.OutlineTransparency) * alpha, nil, d.Still)
	put(g.Track.Front, d.Frame, tx, ty, GAUGE.BarWidth, GAUGE.BarHeight, d.Tilt, 1 - (1 - GAUGE.TrackTransparency) * alpha, LOOK.White, d.Still)
	-- the fill from the left: the right end recedes as it drains (the reference)
	if frac > 0.001 then
		local len = math.max(GAUGE.BarHeight, GAUGE.BarWidth * frac)
		local fx, fy = rotate(GAUGE.BarX - GAUGE.BarWidth / 2 + len / 2, GAUGE.BarY, d.Tilt)
		local ink = self._gaugeColor -- (2026-10-12, user request) the team's ink
		local fillColor = if low then ink:Lerp(LOOK.Red, 0.5 + 0.5 * pulse) else ink
		put(g.Fill, d.Frame, fx, fy, len, GAUGE.BarHeight, d.Tilt, 1 - alpha, fillColor, d.Still)
	end
	-- the drop: ghost white, its filled share solid (cropped from the left, in step with the bar)
	local pixels: Vector2 = GAUGE.IconPixels
	local h = GAUGE.IconHeight
	local w = h * pixels.X / pixels.Y
	local ix, iy = rotate(GAUGE.IconX, GAUGE.IconY, d.Tilt)
	local outlinePixels: Vector2 = GAUGE.OutlinePixels
	put(g.Outline, d.Frame, ix, iy, w * outlinePixels.X / pixels.X, h * outlinePixels.Y / pixels.Y, d.Tilt, 1 - (1 - LOOK.OutlineTransparency) * alpha, LOOK.Outline, d.Still)
	put(g.Ghost, d.Frame, ix, iy, w, h, d.Tilt, 1 - (1 - GAUGE.GhostTransparency) * alpha, LOOK.White, d.Still)
	if frac > 0.01 then
		local sw = w * frac
		local sx, sy = rotate(GAUGE.IconX - w / 2 + sw / 2, GAUGE.IconY, d.Tilt)
		local solidColor = if low then self._gaugeColor:Lerp(LOOK.Red, 0.55 * pulse) else self._gaugeColor
		put(g.Solid, d.Frame, sx, sy, sw, h, d.Tilt, 1 - alpha, solidColor, d.Still)
		local solid = g.Solid.Frame :: ImageLabel
		local rect = Vector2.new(pixels.X * frac, pixels.Y)
		if (solid.ImageRectSize - rect).Magnitude > 0.05 then
			solid.ImageRectOffset = Vector2.zero
			solid.ImageRectSize = rect
		end
	end
end

-- Writes the instances for this frame. `still`: a UiScreens fade owns the transparencies (they aren't written).
function CrosshairRig.Render(self: Rig, now: number, still: boolean)
	if self._destroyed then
		return
	end
	local root = self._root
	local s = self._s
	s.Now = now
	local visible = self._poseShown and self._visible
	if root.Visible ~= visible then
		root.Visible = visible
	end
	if not visible then
		return
	end
	-- the box's size x the HUD's entrance pose x the feedback kick x the ready pop
	local box = self._crosshair.AbsoluteSize.X
	local base = if box > 0 then box / DESIGN else 1
	local ready = (now - s.ReadyAt) / MOTION.ReadyPop
	local readyPop = if ready >= 0 and ready < 1 and not s.Reduced then 1 + MOTION.ReadyPopScale * math.sin(math.pi * ready) else 1
	local scale = base * self._poseScale * self._kick * readyPop
	if math.abs(self._scale.Scale - scale) > 1e-4 then
		self._scale.Scale = scale
	end
	self._frameId += 1
	local frameId = self._frameId
	local color = LOOK.White:Lerp(LOOK.Hostile, s.Hostile)
	if self._red > 0 then
		color = color:Lerp(LOOK.Red:Lerp(LOOK.White, 0.2), self._red)
	end
	local d: Draw = {
		Frame = frameId,
		Still = still,
		Tilt = s.Tilt,
		K = 1,
		Alpha = 1,
		ArmAlpha = if s.Reloading then MOTION.ReloadAlpha else 1,
		Color = color,
	}
	local spread = s.Gap + s.Pop
	-- a weapon switch: the old style collapses, the new one swings in from wide
	local since = now - s.SwitchAt
	if s.PrevStyle ~= nil and since >= 0 and since < MOTION.SwitchOut then
		local p = since / MOTION.SwitchOut
		local old = table.clone(d)
		old.K = lerp(1, MOTION.SwitchOutScale, p)
		old.Alpha = 1 - p
		local wasLoaded = s.Loaded
		s.Loaded = s.PrevLoaded
		drawStyle(self, s.PrevStyle :: string, old, s.PrevGap, 0)
		s.Loaded = wasLoaded
	end
	local styleDraw = d
	local extra = 0
	local intro = since - MOTION.SwitchOut * 0.5
	if since >= 0 and intro < MOTION.SwitchIn and not s.Reduced then
		local p = clamp(intro / MOTION.SwitchIn, 0, 1)
		styleDraw = table.clone(d)
		styleDraw.Alpha = smooth(p * 1.6)
		styleDraw.Tilt = d.Tilt - MOTION.SwitchTurn * (1 - easeOut(p))
		extra = MOTION.SwitchSpread * (1 - backOut(p))
	end
	drawStyle(self, s.Style, styleDraw, spread + extra, s.Kick)
	drawTicks(self, d)
	drawGauge(self, d)
	-- hide what this frame didn't draw
	for _, part in self._all do
		if part.Used ~= frameId and part.Frame.Visible then
			part.Frame.Visible = false
		end
	end
end

function CrosshairRig.SetVisible(self: Rig, visible: boolean)
	self._visible = visible
end

-- A new round: the state starts over (the style follows the next Step).
function CrosshairRig.Reset(self: Rig)
	local style = self._s.Style
	self._s = Sim.new(style)
	self._gaugeShow = 0
	self._gaugeFraction = 1
	self._gaugeLow = false
	self._red = 0
	self._kick = 1
end

function CrosshairRig.Inspect(self: Rig): { [string]: any }
	local s = self._s
	return {
		Style = s.Style,
		WeaponId = s.WeaponId,
		Tilt = s.Tilt,
		Side = s.Side,
		Squid = s.Squid,
		Arms = Sim.arms(s),
		Charge = s.Charge,
		Hostile = s.Hostile,
		Loaded = s.Loaded,
		Visible = self._poseShown and self._visible and not self._destroyed,
		Scale = self._scale.Scale,
		Gauge = {
			Color = self._gaugeColor,
			Fraction = self._gaugeFraction,
			Alpha = smooth(self._gaugeShow),
			Low = self._gaugeLow,
			Shown = self._gaugeShow > 0.001,
		},
		Root = self._root,
	}
end

function CrosshairRig.Destroy(self: Rig)
	if self._destroyed then
		return
	end
	self._destroyed = true
	self._root:Destroy()
end

return CrosshairRig
