--!strict
--[[
	DamageArcs — the damage-direction arcs of the in-match HUD (Chat 38, user request 2026-10-04). A runtime
	layer in the GameplayHUDScreen clone (never in the designer's template), built in code in the HUD's look:
	each arc is an ink crescent — beads of ink in the attacker's ink colour with the HUD's light-to-dark
	gradient, a dark outline (the HUD's 0a0712 strokes), a gloss highlight like the ink tank's and three ink
	drips running outward that point at the source — around the screen centre, outside the crosshair and its
	ink gauge.

	Sizes are scale-based inside a square layer of half the screen's shorter side (UiScale-like: the same look
	at every resolution, phone to 4K). Each arc is one CanvasGroup (faded as a whole: no seams where beads
	overlap) placed on the ring and rotated toward its source every frame (DamageArcModel.screenAngle from
	the camera: right for the turning third-person camera, kid or squid). Intensity (accumulated damage)
	scales the arc's size and opacity; a hit pops it. At most DamageArcModel.Max arcs (pooled instances).
	(2026-10-06, Figma Gameplay Polishing) options.Indicator: the designer's incoming-shot arrow (the
	GameplayHUDScreen's IncomingShot.Indicator, an ImageLabel drawn for the top of the ring, tip outward) is
	the arc instead of the ink crescent: one copy per source at its design size (its "DW" / "DH" attributes,
	design pixels of the 1080 p screen), centred on the ring and turned toward the source the same way, faded
	with its ImageTransparency. (User request, same day) It wears the attacking team's ink: the arrow art is
	white (ImageColor3 = the arc's colour) and its "Shine" child, the white highlights, stays untinted on top.
	(User request 2026-10-08) Arcs stay on screen after the hits (DamageArcModel.Linger, dimmed to LingerAlpha)
	and keep turning with the camera toward the source: the attacker's live position while they keep shooting
	(DamageArcModel.tracking), then where the shots came from. frame.Alive: an attacker splatted (false) is no
	threat: its arc fades out (DamageArcModel End).

	(2026-10-16, GameplayHUDNew: reference/gameplay_hud_new/PLAN.md M14, D21) Attributes on the Indicator, read when it
	binds (a template without them keeps everything above):
	  NoTint = true      the art is drawn as it is (the Figma pink jelly arc, "exactly as drawn, for every shooter"):
	                     never tinted with the attacker's ink (false / absent: today's tint)
	  JellyPop           a new arc pops 0.55 -> 1.08 -> 1 about the ring's centre (it comes out from the crosshair) with
	                     a light jelly wobble (x and y swap 7 %, dying away); a hit on an arc that shows re-pops it from
	                     0.9 (at most once per pop). On by default with NoTint = true; JellyPop = false turns it off,
	                     JellyPop = true turns it on for a tinted arrow too. Reduced motion: no pop
	  RingRadius         design px (1080p) from the screen's centre to the arrow's middle (the Figma frame: 67.5);
	                     absent: the ring above (Geometry.Radius, 216)
	The ring, the tracking, the 6 s linger at 80 % and the fade when the shooter is splatted are unchanged.

		DamageArcs.new(screenRoot, options?) -> Overlay   options = { Indicator: ImageLabel? }
		:OnDamage(attackerId?, source, color, amount, now)
		:Step(frame)   frame = { Now, Camera: Camera?, Origin: Vector3?, Locate: ((id) -> Vector3?)?,
		                         Alive: ((id) -> boolean?)?, Dt }
		:SetVisible(visible)   :Clear()   :Inspect()   :Destroy()
]]

local DamageArcModel = require(script.Parent.Parent.Models.DamageArcModel)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)

export type FrameInfo = {
	Now: number,
	Dt: number,
	Camera: Camera?,
	Origin: Vector3?, -- the local character (falls back to the camera position)
	Locate: ((combatantId: number) -> Vector3?)?, -- live positions of attackers
	Alive: ((combatantId: number) -> boolean?)?, -- (2026-10-08) false: the attacker is splatted (nil: unknown)
}

export type Options = {
	Indicator: ImageLabel?, -- (2026-10-06) the designer's arrow replaces the ink crescent
}

type Slot = {
	Group: GuiObject, -- the crescent's CanvasGroup, or the indicator copy (an ImageLabel)
	Size: UDim2?, -- (2026-10-16) the indicator copy's size at rest (the jelly pop stretches it)
	JellyAt: number, -- (2026-10-16) the jelly pop started (-inf: none)
	JellyFrom: number, -- from this scale
	Image: ImageLabel?, -- the indicator copy (faded with ImageTransparency, tinted with the arc's colour)
	Shine: ImageLabel?, -- its untinted highlights (faded with it)
	Scale: UIScale,
	Inks: { Frame },
	Gradients: { UIGradient },
	Arc: DamageArcModel.Arc?,
	Angle: number,
	ColorKey: string,
	PopAt: number,
	Hits: number,
}

export type Overlay = {
	Layer: Frame,
	OnDamage: (self: Overlay, attackerId: number?, source: Vector3, color: Color3, amount: number, now: number) -> (),
	Step: (self: Overlay, frame: FrameInfo) -> (),
	SetVisible: (self: Overlay, visible: boolean) -> (),
	Clear: (self: Overlay) -> (),
	Inspect: (self: Overlay) -> { [string]: any },
	Destroy: (self: Overlay) -> (),
}

local DamageArcs = {}

-- Geometry in layer units (the layer is a square of side 1 = half the screen's shorter side).
DamageArcs.Geometry = table.freeze({
	LayerScale = 0.5, -- layer side as a share of the screen's shorter side
	Radius = 0.4, -- bead centres (0.2 of the shorter side: well outside the crosshair and its ink gauge)
	Span = math.rad(54), -- the crescent's angle
	Beads = 23, -- close enough for one smooth ink stroke
	BeadMin = 0.016, -- bead diameters: thin tips, thick middle
	BeadMax = 0.054,
	Outline = 0.006, -- dark rim around the ink (the HUD's outline colour)
	DripLength = 0.05, -- one drip from the middle, pointing at the source
	DripWidth = 0.018,
	DropSize = 0.025,
	DripAngles = { 0 },
	SplashAngles = { math.rad(-11), math.rad(10) }, -- two loose ink dots beside the drip
	SplashSize = 0.013,
	Margin = 0.004,
})

local G = DamageArcs.Geometry
local OUTLINE = Color3.fromRGB(10, 7, 18) -- the HUD's stroke colour (0a0712)
local WHITE = Color3.new(1, 1, 1)
local POP_TIME = 0.22
local POP_SCALE = 0.16
-- (2026-10-16, GameplayHUDNew M14; the preview's hud.js) the jelly pop of the as-drawn arc
DamageArcs.JellyFrom = 0.55 -- a new arc pops from this ...
DamageArcs.JellyAgain = 0.9 -- ... a showing arc hit again re-pops from this
DamageArcs.JellyPeak = 1.08
local JELLY_UP, JELLY_SETTLE = 0.18, 0.2 -- s up to the peak (outQuart), then back to 1
local JELLY_WOBBLE, JELLY_RATE, JELLY_DECAY = 0.07, 20, 3 -- x / y swap 7 % at 20 rad/s, dying e^(-3 s)
local JELLY_FRESH = 0.5 -- an arc this faint (alpha) when hit pops like a new one
local JELLY_OVER = 4 -- s: the wobble is gone
local SOURCE_FOLLOW = 14 -- 1/s: how fast an arc's source follows its moving attacker

type Piece = { X: number, Y: number, Size: number, Rotation: number?, Length: number?, Kind: string }

-- The crescent's pieces in ring coordinates (origin = ring centre, y down; the arc sits at the top).
local function pieces(): ({ Piece }, { Piece }, { Piece })
	local beads: { Piece } = {}
	for index = 1, G.Beads do
		local t = (index - 1) / (G.Beads - 1) -- 0..1 along the arc
		local theta = (t - 0.5) * G.Span
		local profile = math.sin(math.pi * t) ^ 0.75
		local size = G.BeadMin + (G.BeadMax - G.BeadMin) * profile
		table.insert(beads, { X = G.Radius * math.sin(theta), Y = -G.Radius * math.cos(theta), Size = size, Kind = "Bead" })
	end
	local drips: { Piece } = {}
	for _, theta in G.DripAngles do
		local length = G.DripLength
		local base = G.Radius + G.BeadMax * 0.25
		local middle = base + length / 2
		table.insert(drips, {
			X = middle * math.sin(theta),
			Y = -middle * math.cos(theta),
			Size = G.DripWidth,
			Length = length,
			Rotation = math.deg(theta),
			Kind = "Drip",
		})
		local tip = base + length
		table.insert(drips, { X = tip * math.sin(theta), Y = -tip * math.cos(theta), Size = G.DropSize, Kind = "Drop" })
	end
	-- loose ink dots just outside the stroke (a splat, not legs)
	for _, theta in G.SplashAngles do
		local r = G.Radius + G.BeadMax * 0.5 + G.SplashSize * 0.9
		table.insert(drips, { X = r * math.sin(theta), Y = -r * math.cos(theta), Size = G.SplashSize, Kind = "Drop" })
	end
	local gloss: { Piece } = {}
	for _, degrees in { -9, -2, 5 } do
		local theta = math.rad(degrees)
		local r = G.Radius + G.BeadMax * 0.2
		table.insert(gloss, { X = r * math.sin(theta), Y = -r * math.cos(theta), Size = if degrees == -2 then 0.013 else 0.009, Kind = "Gloss" })
	end
	return beads, drips, gloss
end

-- The bounding box of all pieces (with the outline and a margin), in ring coordinates.
local function boxOf(groups: { { Piece } }): (number, number, number, number)
	local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
	for _, list in groups do
		for _, piece in list do
			local reach = (math.max(piece.Size, piece.Length or 0) / 2) + G.Outline + G.Margin
			left = math.min(left, piece.X - reach)
			right = math.max(right, piece.X + reach)
			top = math.min(top, piece.Y - reach)
			bottom = math.max(bottom, piece.Y + reach)
		end
	end
	return left, top, right, bottom
end

local function circle(parent: Instance, name: string, piece: Piece, box: { number }, grow: number, color: Color3, z: number, transparency: number?): Frame
	local width, height = box[3] - box[1], box[4] - box[2]
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency or 0
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale((piece.X - box[1]) / width, (piece.Y - box[2]) / height)
	local w = piece.Size + grow * 2
	local h = (if piece.Kind == "Drip" then (piece.Length :: number) else piece.Size) + grow * 2
	frame.Size = UDim2.fromScale(w / width, h / height)
	frame.Rotation = piece.Rotation or 0
	frame.ZIndex = z
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

local function buildSlot(layer: Frame, index: number, beads: { Piece }, drips: { Piece }, gloss: { Piece }, box: { number }): Slot
	local width, height = box[3] - box[1], box[4] - box[2]
	local group = Instance.new("CanvasGroup")
	group.Name = "Arc" .. index
	group.BackgroundTransparency = 1
	group.BorderSizePixel = 0
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.Size = UDim2.fromScale(width, height)
	group.Position = UDim2.fromScale(0.5, 0.5)
	group.GroupTransparency = 1
	group.Visible = false
	group.ZIndex = 1
	local scale = Instance.new("UIScale")
	scale.Parent = group
	local inks: { Frame } = {}
	local gradients: { UIGradient } = {}
	-- dark outline layer first, then the ink, then the gloss on top
	for _, list in { drips, beads } do
		for pieceIndex, piece in list do
			circle(group, "Rim" .. piece.Kind .. pieceIndex, piece, box, G.Outline, OUTLINE, 1)
		end
	end
	for _, list in { drips, beads } do
		for pieceIndex, piece in list do
			local ink = circle(group, piece.Kind .. pieceIndex, piece, box, 0, WHITE, 2)
			local gradient = Instance.new("UIGradient")
			-- light on the outer side, dark on the inner side (the HUD's shaded white art); for a drip the
			-- gradient runs along it
			local degrees = math.deg(math.atan2(piece.X, -piece.Y)) -- the piece's angle on the ring
			gradient.Rotation = if piece.Kind == "Drip" then 90 else 90 + degrees
			gradient.Parent = ink
			table.insert(inks, ink)
			table.insert(gradients, gradient)
		end
	end
	for pieceIndex, piece in gloss do
		circle(group, "Gloss" .. pieceIndex, piece, box, 0, WHITE, 3, 0.45)
	end
	group.Parent = layer
	return {
		Group = group,
		Image = nil,
		Shine = nil,
		Size = nil,
		JellyAt = -math.huge,
		JellyFrom = 1,
		Scale = scale,
		Inks = inks,
		Gradients = gradients,
		Arc = nil,
		Angle = 0,
		ColorKey = "",
		PopAt = -math.huge,
		Hits = 0,
	}
end

-- (2026-10-06) One copy of the designer's indicator, `size` in layer units (the layer's side is 1).
local function buildImageSlot(layer: Frame, index: number, indicator: ImageLabel, size: Vector2): Slot
	local image = Instance.new("ImageLabel")
	image.Name = "Arc" .. index
	image.BackgroundTransparency = 1
	image.BorderSizePixel = 0
	image.Image = indicator.Image
	image.ImageColor3 = indicator.ImageColor3
	image.ImageRectOffset = indicator.ImageRectOffset
	image.ImageRectSize = indicator.ImageRectSize
	image.ResampleMode = indicator.ResampleMode
	image.ScaleType = Enum.ScaleType.Stretch
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Size = UDim2.fromScale(size.X, size.Y)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.ImageTransparency = 1
	image.Visible = false
	image.ZIndex = 1
	local scale = Instance.new("UIScale")
	scale.Parent = image
	-- the designer's untinted highlights over the tinted arrow
	local shine: ImageLabel? = nil
	local source = indicator:FindFirstChild("Shine")
	if source ~= nil and source:IsA("ImageLabel") then
		local copy = source:Clone()
		copy.AnchorPoint = Vector2.new(0.5, 0.5)
		copy.Position = UDim2.fromScale(0.5, 0.5)
		copy.Size = UDim2.fromScale(1, 1)
		copy.ImageTransparency = 1
		copy.ZIndex = image.ZIndex + 1
		copy.Parent = image
		shine = copy
	end
	image.Parent = layer
	return {
		Group = image,
		Image = image,
		Shine = shine,
		Size = image.Size,
		JellyAt = -math.huge,
		JellyFrom = 1,
		Scale = scale,
		Inks = {},
		Gradients = {},
		Arc = nil,
		Angle = 0,
		ColorKey = "",
		PopAt = -math.huge,
		Hits = 0,
	}
end

-- The indicator's size in layer units: its design size ("DW" / "DH" attributes, 1080 p design pixels) over the
-- layer's side (LayerScale of the 1080 design height); the Figma arrow's 218.5 x 72 without them.
function DamageArcs.indicatorSize(indicator: Instance): Vector2
	local width = indicator:GetAttribute("DW")
	local height = indicator:GetAttribute("DH")
	local w = if type(width) == "number" and width > 0 then width else 218.5
	local h = if type(height) == "number" and height > 0 then height else 72
	local side = G.LayerScale * 1080
	return Vector2.new(w / side, h / side)
end

-- (2026-10-16) The jelly pop `age` s after it starts from `from`: its scale (0.55 -> 1.08 -> 1) and its wobble (x is
-- multiplied by it, y divided). 1, 1 outside it.
function DamageArcs.jelly(age: number, from: number?): (number, number)
	if age < 0 or age > JELLY_OVER then
		return 1, 1 -- (none yet, or long over: e^(-3 s) has died away)
	end
	local start = from or DamageArcs.JellyFrom
	local scale: number
	if age < JELLY_UP then
		local u = 1 - (1 - age / JELLY_UP) ^ 4
		scale = start + (DamageArcs.JellyPeak - start) * u
	else
		local u = math.clamp((age - JELLY_UP) / JELLY_SETTLE, 0, 1)
		scale = DamageArcs.JellyPeak + (1 - DamageArcs.JellyPeak) * u
	end
	local wobble = 1 + JELLY_WOBBLE * math.sin(age * JELLY_RATE) * math.exp(-age * JELLY_DECAY)
	return scale, wobble
end

-- (2026-10-16) The indicator's options from its attributes: tinted, jelly pop, ring radius (layer units).
function DamageArcs.indicatorStyle(indicator: Instance?): { Tint: boolean, Jelly: boolean, Radius: number }
	if indicator == nil then
		return { Tint = true, Jelly = false, Radius = G.Radius }
	end
	local noTint = indicator:GetAttribute("NoTint") == true
	local jelly = indicator:GetAttribute("JellyPop")
	local radius = indicator:GetAttribute("RingRadius")
	return {
		Tint = not noTint,
		Jelly = if type(jelly) == "boolean" then jelly else noTint,
		Radius = if type(radius) == "number" and radius > 0 then radius / (G.LayerScale * 1080) else G.Radius,
	}
end

local function lerpAngle(from: number, to: number, alpha: number): number
	local difference = (to - from + math.pi) % (2 * math.pi) - math.pi
	return from + difference * alpha
end

function DamageArcs.new(screenRoot: Instance, options: Options?): Overlay
	local layer = Instance.new("Frame")
	layer.Name = "DamageArcs"
	layer.BackgroundTransparency = 1
	layer.BorderSizePixel = 0
	layer.AnchorPoint = Vector2.new(0.5, 0.5)
	layer.Position = UDim2.fromScale(0.5, 0.5)
	layer.Size = UDim2.fromScale(G.LayerScale, G.LayerScale)
	layer.ZIndex = 0 -- under every designer HUD part
	layer.Active = false
	layer:SetAttribute("HudRuntime", true)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = layer

	local indicator = if options ~= nil then options.Indicator else nil
	local style = DamageArcs.indicatorStyle(indicator) -- (2026-10-16) NoTint / JellyPop / RingRadius
	local beads, drips, gloss = pieces()
	local left, top, right, bottom = boxOf({ beads, drips, gloss })
	local box = { left, top, right, bottom }
	-- the group's centre in ring coordinates (it turns about the ring centre with its arc); the indicator's
	-- centre sits on the ring itself
	local centreX, centreY = (left + right) / 2, (top + bottom) / 2
	if indicator ~= nil then
		centreX, centreY = 0, -style.Radius
		layer:SetAttribute("Indicator", indicator.Image)
	end

	local model = DamageArcModel.new()
	local slots: { Slot } = {}
	local indicatorSize = if indicator ~= nil then DamageArcs.indicatorSize(indicator) else nil
	for index = 1, DamageArcModel.Max do
		if indicator ~= nil and indicatorSize ~= nil then
			table.insert(slots, buildImageSlot(layer, index, indicator, indicatorSize))
		else
			table.insert(slots, buildSlot(layer, index, beads, drips, gloss, box))
		end
	end
	layer.Parent = screenRoot

	local visible = true
	local origin: Vector3? = nil
	local stepped: number? = nil -- (2026-10-08) the latest frame's clock (Inspect)
	local self = {} :: Overlay
	self.Layer = layer

	local function release(slot: Slot)
		slot.Arc = nil
		slot.Hits = 0
		slot.JellyAt = -math.huge
		if slot.Group.Visible then
			slot.Group.Visible = false
		end
	end

	function self.OnDamage(_self: Overlay, attackerId: number?, source: Vector3, color: Color3, amount: number, now: number)
		model:Add(attackerId, source, color, amount, now)
	end

	function self.Step(_self: Overlay, frame: FrameInfo)
		local now = frame.Now
		stepped = now
		-- (2026-10-08) an attacker splatted is no threat any more: their arc fades out
		local alive = frame.Alive
		if alive ~= nil then
			for _, arc in model:GetArcs() do
				local attackerId = arc.AttackerId
				if attackerId ~= nil and arc.EndedAt == nil then
					local ok, up = pcall(alive, attackerId)
					if ok and up == false then
						model:End(attackerId, now)
					end
				end
			end
		end
		model:Step(now)
		local arcs = model:GetArcs()
		-- slots keep their arc (no jumping between slots); free slots take new arcs
		local assigned: { [DamageArcModel.Arc]: Slot } = {}
		for _, slot in slots do
			local arc = slot.Arc
			if arc ~= nil and table.find(arcs, arc) ~= nil then
				assigned[arc] = slot
			elseif arc ~= nil then
				release(slot)
			end
		end
		for _, arc in arcs do
			if assigned[arc] == nil then
				for _, slot in slots do
					if slot.Arc == nil then
						slot.Arc = arc
						slot.ColorKey = ""
						slot.Hits = 0
						assigned[arc] = slot
						break
					end
				end
			end
		end
		local camera = frame.Camera
		local from = frame.Origin or (if camera ~= nil then camera.CFrame.Position else nil)
		origin = from
		local locate = frame.Locate
		local reduced = UiFx.IsReducedMotion()
		for _, slot in slots do
			local arc = slot.Arc
			if arc == nil then
				continue
			end
			-- the source follows a moving attacker (smoothly) while they keep shooting (DamageArcModel.Track);
			-- (2026-10-08) after that the lingering arc points where the shots came from
			if locate ~= nil and arc.AttackerId ~= nil and DamageArcModel.tracking(arc, now) then
				local live = locate(arc.AttackerId)
				if live ~= nil then
					arc.Source = arc.Source:Lerp(live, 1 - math.exp(-SOURCE_FOLLOW * math.max(frame.Dt, 0)))
				end
			end
			local angle = if camera ~= nil and from ~= nil then DamageArcModel.screenAngle(camera.CFrame, from, arc.Source) else nil
			local alpha = DamageArcModel.alpha(arc, now)
			if angle == nil or alpha <= 0 or not visible then
				if slot.Group.Visible then
					slot.Group.Visible = false
				end
				continue
			end
			if slot.Hits ~= arc.Hits then
				-- a new hit on this arc: pop
				slot.Hits = arc.Hits
				slot.PopAt = now
				local arrow = slot.Image
				if style.Jelly and arrow ~= nil then
					-- (2026-10-16) the jelly pop: a new (or faint) arc from 0.55, a showing one re-pops from 0.9 once
					-- its last pop is over
					local fresh = slot.ColorKey == "" or not slot.Group.Visible or arrow.ImageTransparency > 1 - JELLY_FRESH
					if fresh then
						slot.JellyAt, slot.JellyFrom = now, DamageArcs.JellyFrom
					elseif now - slot.JellyAt >= JELLY_UP + JELLY_SETTLE then
						slot.JellyAt, slot.JellyFrom = now, DamageArcs.JellyAgain
					end
				end
				if slot.ColorKey == "" then
					slot.Angle = angle -- a fresh arc appears where it points (no sweep)
				end
			end
			slot.Angle = lerpAngle(slot.Angle, angle, 1 - math.exp(-40 * math.max(frame.Dt, 0)))
			local key = arc.Color:ToHex()
			if key ~= slot.ColorKey then
				slot.ColorKey = key
				local arrow = slot.Image
				if arrow ~= nil and style.Tint then
					arrow.ImageColor3 = arc.Color -- the attacking team's ink ((2026-10-16) not with NoTint: as drawn)
				end
				if #slot.Gradients > 0 then
					local sequence = UiFx.ShadeSequence(arc.Color, 0.3)
					for _, gradient in slot.Gradients do
						gradient.Color = sequence
					end
				end
			end
			local group = slot.Group
			local a = slot.Angle
			local cos, sin = math.cos(a), math.sin(a)
			-- (2026-10-16) the jelly pop scales about the ring's centre: the arrow's distance (y) and its size
			local jellyScale, wobble = 1, 1
			if style.Jelly and slot.Image ~= nil and not reduced then
				jellyScale, wobble = DamageArcs.jelly(now - slot.JellyAt, slot.JellyFrom)
			end
			local cx, cy = centreX * jellyScale * wobble, centreY * jellyScale / wobble
			group.Position = UDim2.fromScale(0.5 + cx * cos - cy * sin, 0.5 + cx * sin + cy * cos)
			group.Rotation = math.deg(a)
			-- intensity: size and opacity; a hit pops it (not with reduced motion)
			local pop = if reduced then 0 else math.clamp(1 - (now - slot.PopAt) / POP_TIME, 0, 1)
			local transparency = 1 - alpha * (0.5 + 0.5 * arc.Intensity)
			local image = slot.Image
			if image ~= nil and style.Jelly then
				-- (2026-10-16) the as-drawn arc: its design size at mid strength, the jelly pop on its size (x * wobble,
				-- y / wobble) instead of the quick pop
				slot.Scale.Scale = 0.9 + 0.2 * arc.Intensity
				local rest = slot.Size or image.Size
				local size = UDim2.fromScale(rest.X.Scale * jellyScale * wobble, rest.Y.Scale * jellyScale / wobble)
				if image.Size ~= size then
					image.Size = size
				end
				image.ImageTransparency = transparency
				local shine = slot.Shine
				if shine ~= nil then
					shine.ImageTransparency = transparency
				end
			elseif image ~= nil then
				-- the designer's arrow keeps its design size at mid strength (0.96 .. 1.1, + the pop)
				slot.Scale.Scale = 0.9 + 0.2 * arc.Intensity + POP_SCALE * pop * pop
				image.ImageTransparency = transparency
				local shine = slot.Shine
				if shine ~= nil then
					shine.ImageTransparency = transparency
				end
			else
				slot.Scale.Scale = 0.82 + 0.3 * arc.Intensity + POP_SCALE * pop * pop;
				(group :: CanvasGroup).GroupTransparency = transparency
			end
			if not group.Visible then
				group.Visible = true
			end
		end
	end

	function self.SetVisible(_self: Overlay, shown: boolean)
		if visible == shown then
			return
		end
		visible = shown
		layer.Visible = shown
	end

	function self.Clear(_self: Overlay)
		model:Clear()
		for _, slot in slots do
			release(slot)
		end
	end

	function self.Inspect(_self: Overlay): { [string]: any }
		local rows = {}
		for _, slot in slots do
			local arc = slot.Arc
			if arc ~= nil and slot.Group.Visible then
				local image = slot.Image
				local transparency = if image ~= nil then image.ImageTransparency else (slot.Group :: CanvasGroup).GroupTransparency
				local since = (stepped or arc.HitAt) - arc.HitAt
				table.insert(rows, {
					Key = arc.Key,
					Angle = math.floor(math.deg(slot.Angle) + 0.5),
					Intensity = math.floor(arc.Intensity * 100 + 0.5) / 100,
					Transparency = math.floor(transparency * 100 + 0.5) / 100,
					Color = arc.Color:ToHex(),
					Image = if image ~= nil then image.Image else nil,
					-- (2026-10-08) s since its latest hit; still following its attacker; its attacker splatted
					Since = math.floor(since * 100 + 0.5) / 100,
					Tracking = DamageArcModel.tracking(arc, stepped or arc.HitAt),
					Ended = arc.EndedAt ~= nil,
					-- (2026-10-16) the arrow's tint (hex) and its jelly pop's scale now
					Tint = if image ~= nil then image.ImageColor3:ToHex() else nil,
					Jelly = if style.Jelly and image ~= nil and slot.Size ~= nil
						then math.floor(image.Size.X.Scale / math.max((slot.Size :: UDim2).X.Scale, 1e-6) * 1000 + 0.5) / 1000
						else nil,
				})
			end
		end
		return {
			Count = #rows,
			Arcs = rows,
			Visible = visible,
			Origin = if origin ~= nil then tostring(origin) else nil,
			Indicator = if indicator ~= nil then indicator.Image else nil,
			-- (2026-10-16) the indicator's style (NoTint / JellyPop / RingRadius)
			Tinted = style.Tint,
			JellyPop = style.Jelly,
			RingRadius = math.floor(style.Radius * G.LayerScale * 1080 * 10 + 0.5) / 10,
		}
	end

	function self.Destroy(_self: Overlay)
		layer:Destroy()
	end

	return self
end

return DamageArcs
