--!strict
--[[
	Showroom.Range.Dummies — the Test Range's dummies (FinalWeapons PLAN §5f R4, R5, R8, D23; wf-range 2026-11-04).
	Client-only blocky figures with a target on the chest at 12, 25 and 50 studs plus one strafing at 35 (±5 studs,
	1.3 rad/s). Each has a player's 200 HP and the match's kid hurtbox (PlayerConfig.Hurtbox: height 5.8, radius 1.52):
	the figure is drawn to the hit zones (legs below 2.4 = Limb, torso + arms = Body, head from 4.6 = Head), so where a
	shot lands on screen is the zone it scores. Damage follows the match: Shared/Weapons/HitZones (head x1.75, limbs x0.8
	from BalanceConfig, a gun's own Zones override, the shotgun's falloff).
	  * a hit: the figure flashes (0.12 s), its HP bar drains (0.20 Quad Out), a red Ink number (the match's InkHit look)
	    pops beside its screen-left shoulder (x1.35 -> 1 in 0.25 s, +26 px, headshots 64 px, bodies 48 px) and shows the
	    running total of the hits within 2 s (the 10-28 / 10-29 rule); an ink mark stays on it;
	  * 0 HP (R5): the goo burst (effects.Goo), the figure sinks into a 3.2-stud puddle (0.30 s); the number stays;
	  * Reset (R8): HP back to 200, splatted figures rise out of their puddles (0.45 Cubic Out), the marks fade (0.35 s).
	Nothing here touches the network or the profile: range kills never count (D22).

	  Dummies.new(options?) -> Field      options = { Parent: Instance?, Origin: CFrame?, Spots: { Spot }?,
	                                                  Effects: Effects?, Ink: Color3?, Now: (() -> number)? }
	  Parent nil = built but never parented (detached, specs). Origin = the spawn pad's floor point, facing the lanes.
	  field:Hit(id, amount, zone?) -> HitResult?          amount = the final damage (already zoned)
	  field:Shot(def, id, base, p0, p1, distance?) -> HitResult?   a direct hit: zone from the segment, damage zoned
	  field:Damage(id, amount) -> HitResult?              area damage, no zone (slam ring, rain ticks)
	  field:Blast(center, radius, max, min, full?) -> { HitResult }   grenade / rocket splash by distance
	  field:HitSegment(p0, p1, radius?) -> (id?, fraction?)
	  field:Targets() -> { HitTarget }   field:IdOf(combatantId) -> id?
	  field:Step(dt)   field:Reset()   field:SetInk(color)   field:Get(id)   field:List()   field:Destroy()
	Pure: Dummies.damageFor, Dummies.blastDamage, Dummies.strafeX, Dummies.zoneOf, Dummies.hpColor, Dummies.numberPose.
	Owner: wf-range (FinalWeapons build).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local HitZones = require(ReplicatedStorage.Shared.Weapons.HitZones)
local Hurtbox = require(ReplicatedStorage.Shared.Weapons.Hurtbox)

export type Spot = { Id: string, Distance: number, Lane: number, Strafe: number? }

export type Effects = {
	Goo: ((position: Vector3, color: Color3) -> ())?, -- the splat's goo burst (ProjectileRenderer:PlayInkGoo "Death")
	Spray: ((position: Vector3, normal: Vector3, color: Color3, count: number) -> ())?, -- hit droplets
	Sound: ((cue: string, position: Vector3?) -> ())?,
}

export type HitResult = {
	Id: string,
	Damage: number,
	Zone: string?,
	Head: boolean,
	Hp: number,
	Splatted: boolean,
	Total: number,
}

export type DummyState = {
	Id: string,
	Hp: number,
	Alive: boolean,
	Feet: Vector3,
	Distance: number,
	Lane: number,
	Total: number,
	Model: Model?,
}

export type HitTarget = { Feet: Vector3, Height: number, CombatantId: number }

export type Field = {
	Hit: (self: Field, id: string, amount: number, zone: string?) -> HitResult?,
	Shot: (self: Field, def: any, id: string, base: number, p0: Vector3, p1: Vector3, distance: number?) -> HitResult?,
	Damage: (self: Field, id: string, amount: number) -> HitResult?,
	Blast: (self: Field, center: Vector3, radius: number, max: number, min: number, full: number?) -> { HitResult },
	HitSegment: (self: Field, p0: Vector3, p1: Vector3, radius: number?) -> (string?, number?),
	Targets: (self: Field) -> { HitTarget },
	IdOf: (self: Field, combatantId: number) -> string?,
	Step: (self: Field, dt: number) -> (),
	Reset: (self: Field) -> (),
	SetInk: (self: Field, color: Color3) -> (),
	Get: (self: Field, id: string) -> DummyState?,
	List: (self: Field) -> { DummyState },
	Destroy: (self: Field) -> (),
}

local Dummies = {}

Dummies.MaxHp = PlayerConfig.Health.Max -- 200 (BalanceConfig Rules.HP)
Dummies.Height = PlayerConfig.Hurtbox.KidHeight -- 5.8
Dummies.Radius = PlayerConfig.Hurtbox.Radius -- 1.52
Dummies.Spots = table.freeze({
	table.freeze({ Id = "Near", Distance = 12, Lane = -5 }),
	table.freeze({ Id = "Mid", Distance = 25, Lane = 4 }),
	table.freeze({ Id = "Mover", Distance = 35, Lane = 13, Strafe = 5 }),
	table.freeze({ Id = "Far", Distance = 50, Lane = -2 }),
} :: { Spot })
Dummies.StrafeSpeed = 1.3 -- rad/s
Dummies.FlashTime = 0.12
Dummies.BarTime = 0.2
Dummies.HoldTotal = 2 -- s: the running total of the hit number
Dummies.SinkTime = 0.3
Dummies.RiseTime = 0.45
Dummies.PuddleSize = 3.2
Dummies.MarkFade = 0.35
Dummies.MaxMarks = 24 -- ink marks kept per dummy
Dummies.NumberSize = table.freeze({ Head = 64, Body = 48 })
Dummies.NumberRise = 26 -- px
Dummies.HitDrops = 6
Dummies.BurstDrops = 14
Dummies.DefaultInk = Color3.fromRGB(52, 211, 238) -- the preview's ink (#34d3ee) when no ink is given

local COLORS = {
	Body = Color3.fromHex("E8EBF1"),
	Limb = Color3.fromHex("C9CED8"),
	Base = Color3.fromHex("151515"),
	Red = Color3.fromHex("FF3D5E"),
	White = Color3.fromHex("FFFFFF"),
	Face = Color3.fromHex("151515"),
	Flash = Color3.fromHex("BFF6FF"),
	BarBack = Color3.fromHex("151515"),
}
-- the match HUD's health colours (GameplayScreen HEALTH_STOPS)
local HP_STOPS = {
	{ 1, Color3.fromRGB(73, 243, 101) },
	{ 0.8, Color3.fromRGB(178, 240, 44) },
	{ 0.6, Color3.fromRGB(255, 221, 0) },
	{ 0.4, Color3.fromRGB(255, 150, 30) },
	{ 0.2, Color3.fromRGB(255, 90, 40) },
	{ 0, Color3.fromRGB(255, 45, 60) },
}
-- the InkHit number (CombatTextScreen DamageNumbers.InkHit, 10-28): white text, red gradient, dark wine stroke
local INK_TEXT = table.freeze({
	Gradient = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("FF6A6A")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("FF2E2E")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("D10F1F")),
	}),
	Stroke = Color3.fromHex("4A0712"),
	Shadow = Color3.fromHex("14040A"),
})
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Regular)

-- the parts, in figure space (feet at the origin, facing -Z), sized to the kid hurtbox's zones
local BODY_PARTS = table.freeze({
	{ Name = "LegL", Size = Vector3.new(0.95, 2.4, 1), At = Vector3.new(-0.5, 1.2, 0), Color = "Limb" },
	{ Name = "LegR", Size = Vector3.new(0.95, 2.4, 1), At = Vector3.new(0.5, 1.2, 0), Color = "Limb" },
	{ Name = "Torso", Size = Vector3.new(2, 2.2, 1), At = Vector3.new(0, 3.5, 0), Color = "Body" },
	{ Name = "ArmL", Size = Vector3.new(0.7, 2.1, 0.9), At = Vector3.new(-1.36, 3.5, 0), Color = "Limb" },
	{ Name = "ArmR", Size = Vector3.new(0.7, 2.1, 0.9), At = Vector3.new(1.36, 3.5, 0), Color = "Limb" },
	{ Name = "Head", Size = Vector3.new(1.2, 1.2, 1.2), At = Vector3.new(0, 5.2, 0), Color = "Body" },
})

------------------------------------------------------------------------------------------------
-- Pure helpers
------------------------------------------------------------------------------------------------

-- A direct hit's damage like the match: base x the falloff by flight distance, x the zone (rounded, HitZones.Apply).
function Dummies.damageFor(def: any, zone: string?, base: number, distance: number?): number
	if type(base) ~= "number" or base ~= base or base <= 0 then
		return 0
	end
	local scaled = base * HitZones.Falloff(def, distance or 0)
	return HitZones.Apply(scaled, zone, def)
end

-- Splash damage: `max` inside `full`, falling linearly to `min` at `radius`, 0 beyond.
function Dummies.blastDamage(distance: number, radius: number, max: number, min: number, full: number?): number
	if distance ~= distance or distance > radius then
		return 0
	end
	local inner = math.clamp(full or 0, 0, radius)
	if distance <= inner or radius - inner <= 1e-6 then
		return max
	end
	local t = (distance - inner) / (radius - inner)
	return math.floor(max + (min - max) * t + 0.5)
end

-- The strafing dummy's sideways position (studs right of the lane centre line) at time t.
function Dummies.strafeX(t: number, lane: number, amplitude: number?, speed: number?): number
	local a = amplitude or 0
	if a == 0 then
		return lane
	end
	return lane + a * math.sin(t * (speed or Dummies.StrafeSpeed))
end

-- The zone a shot line p0 -> p1 scores on a kid standing on `feet` (HitZones.ForSegment).
function Dummies.zoneOf(p0: Vector3, p1: Vector3, feet: Vector3): (string, number)
	return HitZones.ForSegment(p0, p1, feet, Dummies.Height)
end

-- The HP bar's colour at fraction 0..1 (the match HUD's stops).
function Dummies.hpColor(fraction: number): Color3
	local f = math.clamp(fraction, 0, 1)
	for index = 1, #HP_STOPS - 1 do
		local hi, lo = HP_STOPS[index], HP_STOPS[index + 1]
		if f >= lo[1] then
			local t = (f - lo[1]) / math.max(hi[1] - lo[1], 1e-6)
			return (lo[2] :: Color3):Lerp(hi[2] :: Color3, t)
		end
	end
	return HP_STOPS[#HP_STOPS][2] :: Color3
end

-- The hit number at `age` seconds after its latest hit (preview/range.js): scale punch, rise in px, opacity.
function Dummies.numberPose(age: number): (number, number, number)
	local u = math.clamp(age / Dummies.HoldTotal, 0, 1)
	local scale = 1 + 0.35 * math.max(0, 1 - u * 8)
	local rise = Dummies.NumberRise * math.min(1, u * 4)
	local alpha = if u <= 0 or u >= 1 then 0 else math.min(1, u * 12) * (if u > 0.8 then (1 - u) / 0.2 else 1)
	return scale, rise, alpha
end

------------------------------------------------------------------------------------------------
-- Building one figure
------------------------------------------------------------------------------------------------

local function newPart(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false -- hits come from the hurtbox test, never from the parts
	p.CanTouch = false
	p.Parent = parent
	return p
end

local function disc(parent: Instance, radius: number, color: Color3)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(radius, radius)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = f
	f.Parent = parent
end

local function decorate(torso: Part, head: Part)
	-- the target on the chest (red / white rings, the preview's 100 / 72 / 44 / 18 of 256)
	local target = Instance.new("SurfaceGui")
	target.Name = "Target"
	target.Face = Enum.NormalId.Front
	target.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	target.PixelsPerStud = 64
	target.LightInfluence = 0.6
	target.Parent = torso
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = target
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = holder
	disc(holder, 0.78, COLORS.Red)
	disc(holder, 0.56, COLORS.White)
	disc(holder, 0.34, COLORS.Red)
	disc(holder, 0.14, COLORS.White)
	-- the face
	local face = Instance.new("SurfaceGui")
	face.Name = "Face"
	face.Face = Enum.NormalId.Front
	face.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	face.PixelsPerStud = 100
	face.LightInfluence = 0.6
	face.Parent = head
	for _, spec in { { 0.28, 0.38, 0.11, 0.17 }, { 0.61, 0.38, 0.11, 0.17 }, { 0.34, 0.7, 0.32, 0.06 } } do
		local f = Instance.new("Frame")
		f.BackgroundColor3 = COLORS.Face
		f.BorderSizePixel = 0
		f.Position = UDim2.fromScale(spec[1], spec[2])
		f.Size = UDim2.fromScale(spec[3], spec[4])
		f.Parent = face
	end
end

type Figure = {
	Model: Model,
	Body: Model,
	Anchor: Part,
	Parts: { BasePart },
	Base: BasePart,
	Puddle: BasePart,
	Marks: Folder,
	Highlight: Highlight,
	Bar: BillboardGui,
	Fill: Frame,
	Number: BillboardGui,
	NumberHolder: Frame,
	NumberText: TextLabel,
	NumberShadow: TextLabel,
	NumberScale: UIScale,
}

local function inkLabel(name: string, parent: Instance, shadow: boolean): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(1, 0.5)
	t.Position = if shadow then UDim2.new(1, 1, 0.5, 4) else UDim2.fromScale(1, 0.5)
	t.Size = UDim2.fromScale(1, 1)
	t.FontFace = FONT
	t.TextSize = Dummies.NumberSize.Body
	t.TextXAlignment = Enum.TextXAlignment.Right
	t.Text = ""
	t.TextColor3 = if shadow then INK_TEXT.Shadow else COLORS.White
	t.TextTransparency = if shadow then 0.12 else 0
	t.ZIndex = if shadow then 1 else 2
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK_TEXT.Stroke
	stroke.Thickness = 4.2
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = t
	if not shadow then
		local gradient = Instance.new("UIGradient")
		gradient.Color = INK_TEXT.Gradient
		gradient.Rotation = 90
		gradient.Parent = t
	end
	t.Parent = parent
	return t
end

local function buildFigure(spot: Spot): Figure
	local model = Instance.new("Model")
	model.Name = "Dummy_" .. spot.Id
	local anchor = newPart("Anchor", Vector3.new(0.2, 0.2, 0.2), COLORS.Base, model)
	anchor.Transparency = 1
	local base = Instance.new("Part")
	base.Name = "Base"
	base.Shape = Enum.PartType.Cylinder
	base.Size = Vector3.new(0.25, 3.5, 3.5)
	base.Color = COLORS.Base
	base.Material = Enum.Material.SmoothPlastic
	base.Anchored, base.CanCollide, base.CanQuery, base.CanTouch = true, false, false, false
	base.Parent = model
	local body = Instance.new("Model")
	body.Name = "Body"
	body.Parent = model
	local parts: { BasePart } = {}
	local torso: Part? = nil
	local head: Part? = nil
	for _, spec in BODY_PARTS do
		local p = newPart(spec.Name, spec.Size, (COLORS :: any)[spec.Color], body)
		p.CastShadow = true
		p:SetAttribute("At", spec.At)
		table.insert(parts, p)
		if spec.Name == "Torso" then
			torso = p
		elseif spec.Name == "Head" then
			head = p
		end
	end
	decorate(torso :: Part, head :: Part)
	local marks = Instance.new("Folder")
	marks.Name = "Marks"
	marks.Parent = body
	local puddle = Instance.new("Part")
	puddle.Name = "Puddle"
	puddle.Shape = Enum.PartType.Cylinder
	puddle.Size = Vector3.new(0.06, Dummies.PuddleSize, Dummies.PuddleSize)
	puddle.Material = Enum.Material.SmoothPlastic
	puddle.Anchored, puddle.CanCollide, puddle.CanQuery, puddle.CanTouch = true, false, false, false
	puddle.Transparency = 1
	puddle.Parent = model
	local highlight = Instance.new("Highlight")
	highlight.Name = "Flash"
	highlight.Adornee = body
	highlight.FillColor = COLORS.Flash
	highlight.FillTransparency = 0.35
	highlight.OutlineTransparency = 1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Enabled = false
	highlight.Parent = model
	-- the HP bar over the head
	local bar = Instance.new("BillboardGui")
	bar.Name = "Bar"
	bar.Adornee = anchor
	bar.Size = UDim2.new(4.2, 0, 0.48, 0)
	bar.StudsOffsetWorldSpace = Vector3.new(0, 6.6, 0)
	bar.LightInfluence = 0
	bar.MaxDistance = 400
	bar.Parent = anchor
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = COLORS.BarBack
	back.BackgroundTransparency = 0.25
	back.BorderSizePixel = 0
	back.Parent = bar
	local backCorner = Instance.new("UICorner")
	backCorner.CornerRadius = UDim.new(0.5, 0)
	backCorner.Parent = back
	local backStroke = Instance.new("UIStroke")
	backStroke.Color = COLORS.White
	backStroke.Thickness = 2
	backStroke.Transparency = 0.15
	backStroke.Parent = back
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Dummies.hpColor(1)
	fill.BorderSizePixel = 0
	fill.Parent = back
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0.5, 0)
	fillCorner.Parent = fill
	-- the red Ink hit number beside the screen-left shoulder (pinned to the anchor: it stays where a splat lands)
	local number = Instance.new("BillboardGui")
	number.Name = "Number"
	number.Adornee = anchor
	number.Size = UDim2.fromOffset(240, 100)
	number.StudsOffsetWorldSpace = Vector3.new(0, 4.4, 0)
	number.StudsOffset = Vector3.new(-1.25, 0, 0)
	number.AlwaysOnTop = true
	number.LightInfluence = 0
	number.MaxDistance = 600
	number.Enabled = false
	number.Parent = anchor
	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(1, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(200, 80)
	holder.Parent = number
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local shadow = inkLabel("Shadow", holder, true)
	local text = inkLabel("Text", holder, false)
	return {
		Model = model,
		Body = body,
		Anchor = anchor,
		Parts = parts,
		Base = base,
		Puddle = puddle,
		Marks = marks,
		Highlight = highlight,
		Bar = bar,
		Fill = fill,
		Number = number,
		NumberHolder = holder,
		NumberText = text,
		NumberShadow = shadow,
		NumberScale = scale,
	}
end

------------------------------------------------------------------------------------------------
-- The field
------------------------------------------------------------------------------------------------

type Dummy = {
	Spot: Spot,
	Index: number,
	Hp: number,
	Alive: boolean,
	X: number, -- current lane offset (strafe)
	Feet: Vector3,
	Figure: Figure,
	FlashAt: number,
	DeadAt: number?,
	RiseAt: number?,
	Total: number,
	LastHitAt: number,
	Head: boolean,
	BarTween: Tween?,
	MarkCount: number,
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) what place() last put down
	PlacedFeet: Vector3?,
	PlacedSink: number?,
	PlacedScale: number?,
	PlacedMarks: number?,
}

function Dummies.new(options: { Parent: Instance?, Origin: CFrame?, Spots: { Spot }?, Effects: Effects?, Ink: Color3?, Now: (() -> number)? }?): Field
	local opts = options or {}
	local origin = opts.Origin or CFrame.identity
	local flat = CFrame.new(origin.Position) * CFrame.fromOrientation(0, select(2, origin:ToOrientation()), 0)
	local spots = opts.Spots or Dummies.Spots
	local effects: Effects = opts.Effects or {}
	local ink = opts.Ink or Dummies.DefaultInk
	local now: () -> number = opts.Now or os.clock
	local startedAt = now()
	local folder = Instance.new("Folder")
	folder.Name = "RangeDummies"
	local list: { Dummy } = {}
	local byId: { [string]: Dummy } = {}
	local destroyed = false

	local self = {} :: Field

	local function feetAt(spot: Spot, x: number): Vector3
		return flat:PointToWorldSpace(Vector3.new(x, 0, -spot.Distance))
	end

	-- facing back up the lanes (toward the spawn pad)
	local function standAt(feet: Vector3): CFrame
		local toward = flat.LookVector * -1
		return CFrame.lookAt(feet, feet + toward)
	end

	local function place(dummy: Dummy)
		local figure = dummy.Figure
		-- the body: its parts at their figure offsets, sunk / scaled while splatted or rising
		local sink, scale = 0, 1
		local t = now()
		if not dummy.Alive and dummy.DeadAt ~= nil then
			local u = math.clamp((t - (dummy.DeadAt :: number)) / Dummies.SinkTime, 0, 1)
			scale = 1 - 0.9 * u
			sink = -1.5 * u
		elseif dummy.RiseAt ~= nil then
			local u = math.clamp((t - (dummy.RiseAt :: number)) / Dummies.RiseTime, 0, 1)
			local e = 1 - (1 - u) ^ 3
			scale = 0.1 + 0.9 * e
			sink = -1.5 * (1 - u)
			if u >= 1 then
				dummy.RiseAt = nil
			end
		end
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) placed again only when it moved: the same feet, sink,
		-- scale and marks as last time give the same CFrames, sizes and transparencies, and nothing else writes them.
		-- The strafer, a sinking or rising dummy and one with a new mark still go every frame (all 4 went every frame
		-- before).
		local still = dummy.PlacedFeet == dummy.Feet and dummy.PlacedSink == sink and dummy.PlacedScale == scale
		if still and dummy.PlacedMarks == dummy.MarkCount then
			return
		end
		dummy.PlacedFeet, dummy.PlacedSink, dummy.PlacedScale, dummy.PlacedMarks = dummy.Feet, sink, scale, dummy.MarkCount
		local stand = standAt(dummy.Feet)
		figure.Anchor.CFrame = stand
		figure.Base.CFrame = stand * CFrame.new(0, 0.125, 0) * CFrame.Angles(0, 0, math.rad(90))
		figure.Puddle.CFrame = stand * CFrame.new(0, 0.04, 0) * CFrame.Angles(0, 0, math.rad(90))
		for _, p in figure.Parts do
			local at = p:GetAttribute("At") :: Vector3
			local size = BODY_PARTS[table.find(figure.Parts, p) :: number].Size
			p.Size = size * scale
			p.CFrame = stand * CFrame.new(at.X * scale, at.Y * scale + sink, at.Z * scale)
		end
		local visible = scale > 0.12
		for _, p in figure.Parts do
			p.Transparency = if visible then 0 else 1
		end
		for _, mark in figure.Marks:GetChildren() do
			if mark:IsA("BasePart") then
				local offset = mark:GetAttribute("Offset")
				if typeof(offset) == "CFrame" then
					mark.CFrame = stand * CFrame.new(0, sink, 0) * CFrame.new(offset.Position * scale) * offset.Rotation
				end
			end
		end
	end

	for index, spot in spots do
		local figure = buildFigure(spot)
		local dummy: Dummy = {
			Spot = spot,
			Index = index,
			Hp = Dummies.MaxHp,
			Alive = true,
			X = spot.Lane,
			Feet = feetAt(spot, spot.Lane),
			Figure = figure,
			FlashAt = -math.huge,
			DeadAt = nil,
			RiseAt = nil,
			Total = 0,
			LastHitAt = -math.huge,
			Head = false,
			BarTween = nil,
			MarkCount = 0,
		}
		figure.Model:SetAttribute("DummyId", spot.Id)
		figure.Puddle.Color = ink
		place(dummy)
		figure.Model.Parent = folder
		table.insert(list, dummy)
		byId[spot.Id] = dummy
	end
	if opts.Parent ~= nil then
		folder.Parent = opts.Parent
	end

	local function setBar(dummy: Dummy, instant: boolean)
		local fill = dummy.Figure.Fill
		local fraction = math.clamp(dummy.Hp / Dummies.MaxHp, 0, 1)
		local running = dummy.BarTween
		if running ~= nil then
			running:Cancel()
			dummy.BarTween = nil
		end
		local goal = { Size = UDim2.fromScale(fraction, 1), BackgroundColor3 = Dummies.hpColor(fraction) }
		if instant then
			fill.Size = goal.Size
			fill.BackgroundColor3 = goal.BackgroundColor3
		else
			local tween = TweenService:Create(fill, TweenInfo.new(Dummies.BarTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
			dummy.BarTween = tween
			tween:Play()
		end
		dummy.Figure.Bar.Enabled = dummy.Alive
	end

	local function addMark(dummy: Dummy, at: Vector3, head: boolean)
		local figure = dummy.Figure
		local stand = standAt(dummy.Feet)
		local localPoint = stand:PointToObjectSpace(at)
		-- onto the figure's surface: toward the viewer's side of the box the point is in
		local height = math.clamp(localPoint.Y, 0.2, Dummies.Height - 0.1)
		local halfDepth = if height >= 4.6 then 0.6 else 0.5
		local z = if localPoint.Z <= 0 then -halfDepth - 0.03 else halfDepth + 0.03
		local x = math.clamp(localPoint.X, -1.6, 1.6)
		local size = if head then 0.55 else 0.75
		local mark = Instance.new("Part")
		mark.Name = "Mark"
		mark.Shape = Enum.PartType.Cylinder
		mark.Size = Vector3.new(0.05, size, size)
		mark.Color = ink
		mark.Material = Enum.Material.SmoothPlastic
		mark.Anchored, mark.CanCollide, mark.CanQuery, mark.CanTouch = true, false, false, false
		mark.CastShadow = false
		-- the cylinder's axis (X) along the figure's Z: the disc lies on the front / back face
		local offset = CFrame.new(x, height, z) * CFrame.Angles(0, math.rad(90), 0)
		mark:SetAttribute("Offset", offset)
		mark.CFrame = stand * offset
		mark.Parent = figure.Marks
		dummy.MarkCount += 1
		local children = figure.Marks:GetChildren()
		if #children > Dummies.MaxMarks then
			children[1]:Destroy()
		end
	end

	local function showNumber(dummy: Dummy)
		local figure = dummy.Figure
		local size = if dummy.Head then Dummies.NumberSize.Head else Dummies.NumberSize.Body
		local text = tostring(math.floor(dummy.Total + 0.5))
		figure.NumberText.Text = text
		figure.NumberShadow.Text = text
		figure.NumberText.TextSize = size
		figure.NumberShadow.TextSize = size
		figure.NumberHolder.Rotation = if dummy.Head then -6 else -3
		figure.Number.Enabled = true
	end

	local function splat(dummy: Dummy)
		dummy.Alive = false
		dummy.DeadAt = now()
		dummy.RiseAt = nil
		local figure = dummy.Figure
		figure.Bar.Enabled = false
		local chest = dummy.Feet + Vector3.new(0, 3, 0)
		local goo = effects.Goo
		if goo ~= nil then
			pcall(goo, chest, ink)
		end
		local spray = effects.Spray
		if spray ~= nil then
			pcall(spray, chest, Vector3.yAxis, ink, Dummies.BurstDrops)
		end
		local sound = effects.Sound
		if sound ~= nil then
			pcall(sound, "Splat", chest)
		end
		-- the puddle spreads under it
		local puddle = figure.Puddle
		puddle.Color = ink
		puddle.Transparency = 0.05
		puddle.Size = Vector3.new(0.06, Dummies.PuddleSize * 0.3, Dummies.PuddleSize * 0.3)
		TweenService:Create(puddle, TweenInfo.new(0.12, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out, 0, false, 0.08), {
			Size = Vector3.new(0.06, Dummies.PuddleSize, Dummies.PuddleSize),
		}):Play()
	end

	local function apply(dummy: Dummy, amount: number, zone: string?, at: Vector3?): HitResult?
		if destroyed or not dummy.Alive or type(amount) ~= "number" or amount ~= amount or amount <= 0 then
			return nil
		end
		local t = now()
		local head = zone == "Head"
		local damage = math.floor(amount + 0.5)
		dummy.Hp = math.max(0, dummy.Hp - damage)
		if t - dummy.LastHitAt <= Dummies.HoldTotal then
			dummy.Total += damage
			dummy.Head = dummy.Head or head
		else
			dummy.Total = damage
			dummy.Head = head
		end
		dummy.LastHitAt = t
		dummy.FlashAt = t
		dummy.Figure.Highlight.Enabled = true
		showNumber(dummy)
		if at ~= nil then
			addMark(dummy, at, head)
			local spray = effects.Spray
			if spray ~= nil then
				local outward = at - (dummy.Feet + Vector3.new(0, at.Y - dummy.Feet.Y, 0))
				pcall(spray, at, if outward.Magnitude > 1e-3 then outward.Unit else Vector3.yAxis, ink, Dummies.HitDrops)
			end
		end
		local splatted = dummy.Hp <= 0
		if splatted then
			splat(dummy)
		end
		setBar(dummy, false)
		return {
			Id = dummy.Spot.Id,
			Damage = damage,
			Zone = zone,
			Head = head,
			Hp = dummy.Hp,
			Splatted = splatted,
			Total = dummy.Total,
		}
	end

	function self.Hit(_self: Field, id: string, amount: number, zone: string?): HitResult?
		local dummy = byId[id]
		if dummy == nil then
			return nil
		end
		local at = if zone == "Head" then dummy.Feet + Vector3.new(0, 5.2, 0) elseif zone == "Limb" then dummy.Feet + Vector3.new(0, 1.2, 0) else dummy.Feet + Vector3.new(0, 3.5, 0)
		return apply(dummy, amount, zone, at + (standAt(dummy.Feet).LookVector * -0.6))
	end

	function self.Shot(_self: Field, def: any, id: string, base: number, p0: Vector3, p1: Vector3, distance: number?): HitResult?
		local dummy = byId[id]
		if dummy == nil or not dummy.Alive then
			return nil
		end
		local zone, height = Dummies.zoneOf(p0, p1, dummy.Feet)
		local damage = Dummies.damageFor(def, zone, base, distance)
		-- the mark: where the line passes the figure at that height
		local direction = p1 - p0
		local at = p1
		if direction.Magnitude > 1e-4 and math.abs(direction.Y) < direction.Magnitude * 0.999 then
			local y = dummy.Feet.Y + height
			local t = if math.abs(direction.Y) > 1e-6 then (y - p0.Y) / direction.Y else 0
			at = if math.abs(direction.Y) > 1e-6 then p0 + direction * math.clamp(t, -4, 4) else Vector3.new(p1.X, y, p1.Z)
			at = Vector3.new(at.X, y, at.Z)
		end
		return apply(dummy, damage, zone, at)
	end

	function self.Damage(_self: Field, id: string, amount: number): HitResult?
		local dummy = byId[id]
		if dummy == nil then
			return nil
		end
		return apply(dummy, amount, nil, nil)
	end

	function self.Blast(_self: Field, center: Vector3, radius: number, max: number, min: number, full: number?): { HitResult }
		local results: { HitResult } = {}
		for _, dummy in list do
			if not dummy.Alive then
				continue
			end
			local bottom, top = Hurtbox.GetAxis(dummy.Feet, Dummies.Height)
			local axis = top - bottom
			local s = if axis.Magnitude > 1e-6 then math.clamp((center - bottom):Dot(axis) / axis:Dot(axis), 0, 1) else 0
			local closest = bottom + axis * s
			local distance = math.max(0, (center - closest).Magnitude - Dummies.Radius)
			local damage = Dummies.blastDamage(distance, radius, max, min, full)
			if damage > 0 then
				local result = apply(dummy, damage, nil, nil)
				if result ~= nil then
					table.insert(results, result)
				end
			end
		end
		return results
	end

	function self.HitSegment(_self: Field, p0: Vector3, p1: Vector3, radius: number?): (string?, number?)
		local bestId: string? = nil
		local best = math.huge
		for _, dummy in list do
			if dummy.Alive then
				local fraction = Hurtbox.TestSegment(p0, p1, dummy.Feet, Dummies.Height, radius or 0)
				if fraction ~= nil and fraction < best then
					best = fraction
					bestId = dummy.Spot.Id
				end
			end
		end
		return bestId, if bestId ~= nil then best else nil
	end

	function self.Targets(_self: Field): { HitTarget }
		local targets: { HitTarget } = {}
		for _, dummy in list do
			if dummy.Alive then
				table.insert(targets, { Feet = dummy.Feet, Height = Dummies.Height, CombatantId = -dummy.Index })
			end
		end
		return targets
	end

	function self.IdOf(_self: Field, combatantId: number): string?
		local dummy = list[-combatantId]
		return if dummy ~= nil then dummy.Spot.Id else nil
	end

	function self.Step(_self: Field, _dt: number)
		if destroyed then
			return
		end
		local t = now()
		for _, dummy in list do
			local spot = dummy.Spot
			if spot.Strafe ~= nil and spot.Strafe ~= 0 then
				dummy.X = Dummies.strafeX(t - startedAt, spot.Lane, spot.Strafe, Dummies.StrafeSpeed)
				dummy.Feet = feetAt(spot, dummy.X)
			end
			if dummy.Figure.Highlight.Enabled and t - dummy.FlashAt >= Dummies.FlashTime then
				dummy.Figure.Highlight.Enabled = false
			end
			place(dummy)
			-- the hit number
			local figure = dummy.Figure
			if figure.Number.Enabled then
				local scale, rise, alpha = Dummies.numberPose(t - dummy.LastHitAt)
				if alpha <= 0 and t - dummy.LastHitAt >= Dummies.HoldTotal then
					figure.Number.Enabled = false
				else
					figure.NumberScale.Scale = scale
					figure.NumberHolder.Position = UDim2.new(0.5, 0, 0.5, -rise)
					figure.NumberText.TextTransparency = 1 - alpha
					figure.NumberShadow.TextTransparency = 1 - alpha * 0.88
					local strokes = { figure.NumberText:FindFirstChildOfClass("UIStroke"), figure.NumberShadow:FindFirstChildOfClass("UIStroke") }
					for _, stroke in strokes do
						if stroke ~= nil then
							stroke.Transparency = 1 - alpha
						end
					end
				end
			end
		end
	end

	function self.Reset(_self: Field)
		if destroyed then
			return
		end
		local t = now()
		for _, dummy in list do
			local wasDead = not dummy.Alive
			dummy.Hp = Dummies.MaxHp
			dummy.Alive = true
			dummy.Total = 0
			dummy.Head = false
			dummy.LastHitAt = -math.huge
			dummy.Figure.Number.Enabled = false
			if wasDead then
				dummy.DeadAt = nil
				dummy.RiseAt = t
			end
			-- the HP refills (0.30 Quad Out)
			local fill = dummy.Figure.Fill
			local running = dummy.BarTween
			if running ~= nil then
				running:Cancel()
			end
			dummy.Figure.Bar.Enabled = true
			local tween = TweenService:Create(fill, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Dummies.hpColor(1),
			})
			dummy.BarTween = tween
			tween:Play()
			-- the ink fades: marks and the puddle (0.35 s)
			local fade = TweenInfo.new(Dummies.MarkFade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			for _, mark in dummy.Figure.Marks:GetChildren() do
				if mark:IsA("BasePart") then
					TweenService:Create(mark, fade, { Transparency = 1 }):Play()
					local doomed = mark
					task.delay(Dummies.MarkFade + 0.05, function()
						doomed:Destroy()
					end)
				end
			end
			if dummy.Figure.Puddle.Transparency < 1 then
				TweenService:Create(dummy.Figure.Puddle, fade, { Transparency = 1 }):Play()
			end
		end
	end

	function self.SetInk(_self: Field, color: Color3)
		ink = color
	end

	local function stateOf(dummy: Dummy): DummyState
		return {
			Id = dummy.Spot.Id,
			Hp = dummy.Hp,
			Alive = dummy.Alive,
			Feet = dummy.Feet,
			Distance = dummy.Spot.Distance,
			Lane = dummy.X,
			Total = dummy.Total,
			Model = dummy.Figure.Model,
		}
	end

	function self.Get(_self: Field, id: string): DummyState?
		local dummy = byId[id]
		return if dummy ~= nil then stateOf(dummy) else nil
	end

	function self.List(_self: Field): { DummyState }
		local out: { DummyState } = {}
		for _, dummy in list do
			table.insert(out, stateOf(dummy))
		end
		return out
	end

	function self.Destroy(_self: Field)
		if destroyed then
			return
		end
		destroyed = true
		for _, dummy in list do
			local running = dummy.BarTween
			if running ~= nil then
				running:Cancel()
			end
		end
		folder:Destroy()
	end

	return self
end

return table.freeze(Dummies)
