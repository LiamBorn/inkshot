--!strict
--[[
	MarkerFx — the runtime pieces of the Super Jump map's InkShot motion (Figma "Teleporting" 994:3551; plan
	reference/teleport_inkshot/PLAN.md §3 M6-M16, §5 A3 / A8; MarkerMotion has the curves). MapView owns the markers'
	layout and looks and calls, per frame:
	  MarkerFx.attach(body, overlay, name, index, isSelf) -> Motion
	      a marker's motion state, its canvas parts' authored homes (Body, Pin stem, Keycap, Username), a flood in the
	      well (AvatarClip) and, beside its CanvasGroup in the overlay, the well ring and the ground splat (never
	      clipped by the group, and their motion never redraws it)
	  MarkerFx.step(motion, input) -> Pose      one frame: drop / squash / bob / hover / dim / shake / respawn punch /
	      pop-off, the flood, the ring and the splat; returns the group's position, scale and alpha
	  MarkerFx.restart(motion, landAt, now)  MarkerFx.kick(motion, velocity)  MarkerFx.rest(motion)  MarkerFx.hide(motion)
	  MarkerFx.destroy(motion)
	  MarkerFx.Arc.new(parent)          A3 the ink arc: outline + ink line + marching white dots, the landing ring and
	                                    fill at the target, ink blobs running along it over the charge
	  MarkerFx.Cursor.new(parent)       A8 the ring cursor and its short ink streak; locks (dashed, turning, team ink)
	  MarkerFx.Toast.new(parent)        M13 "Respawning in N" above a refused marker
	  MarkerFx.GroundRing.new(parent)   M9 the ring pulsing on the ground under the hovered marker
	Canvas content (inside a marker's CanvasGroup) is written only when it changes: a CanvasGroup redraws whenever its
	content does. Lines and ellipses are chains of round-capped Frames; the see-through ones are drawn opaque inside a
	small CanvasGroup that carries the alpha (no darker beads where the caps overlap).
	Owner: Teleporting build, mapview-motion stream (2026-10-16). Private helper of MapController.MapView.
]]

local MarkerMotion = require(script.Parent.MarkerMotion)

local T = MarkerMotion.Tuning

local OUTLINE = Color3.fromRGB(10, 7, 18) -- #0a0712, the designer's outlines
local WHITE = Color3.new(1, 1, 1)
local RED = Color3.fromRGB(255, 75, 75)
local KEY_RED = ColorSequence.new(Color3.fromRGB(255, 138, 138), Color3.fromRGB(224, 72, 72))
local TOAST_BACK = Color3.fromRGB(28, 23, 51)
local TOAST_TEXT = Color3.fromRGB(255, 216, 74)
local DISPLAY = Font.fromEnum(Enum.Font.FredokaOne)
local MARKER_HEIGHT = 213 -- design px: the authored marker (key cap / name lifts are fractions of it)
local FLOOD_STRIPS = 20
local BUBBLES = 3
local ARC_SEGMENTS = 20
local ELLIPSE_SEGMENTS = 24
local FILL_STRIPS = 10
local MAX_DOTS = 48
local SPLAT_TURNS = { 0, 47, 113, 199, 281 } -- each pin's own turn of its splat art

export type Motion = {
	Index: number,
	Self: boolean,
	-- state
	LandAt: number, -- its fall starts (-math.huge: standing since before the open)
	ShownAt: number, -- when it last came on screen (the bob eases in after it stands)
	Kicked: boolean, -- the squash started for this fall
	Squash: number, -- the body's height factor (spring)
	SquashV: number,
	Hover: number, -- eased 0..1
	Dim: number, -- eased 0..1 (another marker is picked)
	Flood: number, -- the well's liquid level (0..1+)
	ShakeAt: number, -- refused
	PopAt: number, -- respawned
	WasAlive: boolean?,
	LastNow: number,
	-- canvas parts and their authored homes
	Body: GuiObject,
	BodySize: Vector2, -- its scale size at rest
	Aspect: UIAspectRatioConstraint?,
	AspectHome: number,
	Stem: GuiObject?,
	StemPosition: UDim2,
	StemSize: UDim2,
	Keycap: GuiObject?,
	KeycapPosition: UDim2,
	KeyScale: UIScale?,
	KeyGradient: UIGradient?,
	KeyColors: ColorSequence?,
	Username: TextLabel?,
	UsernamePosition: UDim2,
	UsernameFade: number, -- its authored TextTransparency
	UsernameStrokes: { { Stroke: UIStroke, Home: number } },
	FloodFrame: Frame?,
	Strips: { Frame },
	Shine: Frame?,
	Bubbles: { Frame },
	-- overlay parts
	Ring: Frame?,
	RingStroke: UIStroke?,
	Splat: ImageLabel?,
	-- last written canvas values
	Written: { [string]: any },
}

export type StepInput = {
	Now: number,
	Index: number, -- the pin index (bob phase)
	Factor: number, -- screen px per marker design px (the marker's size factor)
	Design: number, -- screen px per design px of the screen (motion offsets)
	Size: number, -- the marker's size (1, or the YOU marker's)
	FootX: number, -- where it stands (with its crowd offset)
	FootY: number,
	GroundX: number, -- its ground point
	GroundY: number,
	Grab: number, -- design px from the foot up to the well's centre
	ZIndex: number,
	Hovered: boolean,
	Dimmed: boolean,
	PickAge: number?, -- seconds since this marker was picked (the charge runs), nil = not picked
	Alive: boolean,
	InCombat: boolean,
	Base: boolean,
	Team: Color3,
	Closing: number?, -- seconds since its pop-off started, nil while open
	YouAge: number, -- the YOU marker: seconds since the open (math.huge: no entrance)
	Presence: number, -- 0..1: the overlay pieces' share of the open fade
}

export type Pose = { X: number, Y: number, Scale: number, Alpha: number, WellX: number, WellY: number, WellRadius: number }

local MarkerFx = {}

local function new(className: string, props: { [string]: any }): any
	local instance = Instance.new(className)
	local parent = props.Parent
	for key, value in props do
		if key ~= "Parent" then
			(instance :: any)[key] = value
		end
	end
	if parent ~= nil then
		instance.Parent = parent
	end
	return instance
end

local function corner(parent: Instance, radius: UDim?)
	new("UICorner", { CornerRadius = radius or UDim.new(0.5, 0), Parent = parent })
end

local function round3(x: number): number
	return math.round(x * 1000) / 1000
end

-- Writes `value` into `object[key]` only when it differs from the last write (canvas content).
local function write(m: Motion, tag: string, object: Instance, key: string, value: any)
	if m.Written[tag] ~= value then
		m.Written[tag] = value;
		(object :: any)[key] = value
	end
end

--------------------------------------------------------------------------------------------------
-- Lines: chains of round-capped Frames
--------------------------------------------------------------------------------------------------

type Line = { Holder: GuiObject, Canvas: CanvasGroup?, Segments: { Frame } }

local function newLine(parent: Instance, name: string, count: number, zIndex: number, canvas: boolean): Line
	local holder: GuiObject
	if canvas then
		holder = new("CanvasGroup", {
			Name = name,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = zIndex,
			Visible = false,
			Parent = parent,
		})
	else
		holder = new("Frame", {
			Name = name,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(0, 0),
			ZIndex = zIndex,
			Visible = false,
			Parent = parent,
		})
	end
	local segments: { Frame } = {}
	for i = 1, count do
		local segment = new("Frame", {
			Name = "S" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = zIndex,
			Parent = holder,
		}) :: Frame
		corner(segment)
		table.insert(segments, segment)
	end
	return { Holder = holder, Canvas = if canvas then holder :: CanvasGroup else nil, Segments = segments }
end

-- Draws `points` (screen px) as a round-capped line `width` px wide (`closed`: back to the first point too).
local function drawLine(line: Line, points: { Vector2 }, closed: boolean, width: number, color: Color3, alpha: number)
	local count = #points - (if closed then 0 else 1)
	local originX, originY = 0, 0
	local canvas = line.Canvas
	if canvas ~= nil then
		local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
		for _, point in points do
			minX, minY = math.min(minX, point.X), math.min(minY, point.Y)
			maxX, maxY = math.max(maxX, point.X), math.max(maxY, point.Y)
		end
		originX, originY = math.floor(minX - width), math.floor(minY - width)
		canvas.Position = UDim2.fromOffset(originX, originY)
		canvas.Size = UDim2.fromOffset(math.ceil(maxX + width) - originX, math.ceil(maxY + width) - originY)
		canvas.GroupTransparency = 1 - alpha
	end
	for i, segment in line.Segments do
		if i > count then
			segment.Visible = false
			continue
		end
		local a, b = points[i], points[i % #points + 1]
		local d = b - a
		segment.Position = UDim2.fromOffset((a.X + b.X) / 2 - originX, (a.Y + b.Y) / 2 - originY)
		segment.Size = UDim2.fromOffset(d.Magnitude + width, width)
		segment.Rotation = math.deg(math.atan2(d.Y, d.X))
		segment.BackgroundColor3 = color
		segment.BackgroundTransparency = if canvas ~= nil then 0 else 1 - alpha
		segment.Visible = true
	end
	line.Holder.Visible = count > 0 and alpha > 0.002
end

local function ellipsePoints(x: number, y: number, rx: number, ry: number, count: number): { Vector2 }
	local points: { Vector2 } = {}
	for i = 0, count - 1 do
		local angle = i / count * 2 * math.pi
		table.insert(points, Vector2.new(x + rx * math.cos(angle), y + ry * math.sin(angle)))
	end
	return points
end

-- A filled ellipse: round-capped strips inside a CanvasGroup (it carries the alpha).
type Fill = { Canvas: CanvasGroup, Strips: { Frame } }

local function newFill(parent: Instance, name: string, zIndex: number): Fill
	local canvas = new("CanvasGroup", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = zIndex,
		Visible = false,
		Parent = parent,
	}) :: CanvasGroup
	local strips: { Frame } = {}
	for i = 1, FILL_STRIPS do
		local strip = new("Frame", {
			Name = "S" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BorderSizePixel = 0,
			Parent = canvas,
		}) :: Frame
		corner(strip)
		table.insert(strips, strip)
	end
	return { Canvas = canvas, Strips = strips }
end

local function drawFill(fill: Fill, x: number, y: number, rx: number, ry: number, color: Color3, alpha: number)
	local canvas = fill.Canvas
	canvas.Visible = alpha > 0.002 and rx > 0.5 and ry > 0.5
	if not canvas.Visible then
		return
	end
	canvas.Position = UDim2.fromOffset(x, y)
	canvas.Size = UDim2.fromOffset(math.ceil(rx * 2 + 2), math.ceil(ry * 2 + 2))
	canvas.GroupTransparency = 1 - alpha
	local band = 2 * ry / FILL_STRIPS
	for i, strip in fill.Strips do
		local yc = -ry + (i - 0.5) * band
		local half = rx * math.sqrt(math.max(0, 1 - (yc / ry) ^ 2))
		strip.Position = UDim2.new(0.5, 0, 0.5, yc)
		strip.Size = UDim2.fromOffset(half * 2, band * 1.35)
		strip.BackgroundColor3 = color
	end
end

--------------------------------------------------------------------------------------------------
-- Markers
--------------------------------------------------------------------------------------------------

local function homeOf(object: GuiObject?): (UDim2, UDim2)
	if object == nil then
		return UDim2.new(), UDim2.new()
	end
	return object.Position, object.Size
end

--[[
	A marker's motion: `body` is the marker clone in its CanvasGroup (MapView sized it 1 / GROUP_WIDTH wide and
	1 / (1 + GROUP_HEAD) tall); `overlay` gets the well ring and the ground splat named `name` .. "Ring" / "Splat".
	YOU (`isSelf`) has neither, nor a flood.
]]
function MarkerFx.attach(body: GuiObject, overlay: Instance, name: string, index: number, isSelf: boolean): Motion
	-- the body stands on the group's bottom centre, so a squash keeps the foot on the ground
	local bodySize = Vector2.new(body.Size.X.Scale, body.Size.Y.Scale)
	body.AnchorPoint = Vector2.new(0.5, 1)
	body.Position = UDim2.fromScale(0.5, 1)
	local aspect = body:FindFirstChildOfClass("UIAspectRatioConstraint")
	local stemNode = body:FindFirstChild("Pin")
	local stem: GuiObject? = if stemNode ~= nil and stemNode:IsA("GuiObject") then stemNode else nil
	local keycapNode = body:FindFirstChild("Keycap")
	local keycap: GuiObject? = if keycapNode ~= nil and keycapNode:IsA("GuiObject") then keycapNode else nil
	local usernameNode = body:FindFirstChild("Username")
	local username: TextLabel? = if usernameNode ~= nil and usernameNode:IsA("TextLabel") then usernameNode else nil
	local keyScale: UIScale? = nil
	local keyGradient: UIGradient? = nil
	if keycap ~= nil then
		keyScale = new("UIScale", { Name = "PopScale", Parent = keycap })
		keyGradient = keycap:FindFirstChildOfClass("UIGradient")
	end
	local usernameStrokes: { { Stroke: UIStroke, Home: number } } = {}
	if username ~= nil then
		for _, child in username:GetChildren() do
			if child:IsA("UIStroke") then
				table.insert(usernameStrokes, { Stroke = child, Home = child.Transparency })
			end
		end
	end
	local stemPosition, stemSize = homeOf(stem)
	local motion: Motion = {
		Index = index,
		Self = isSelf,
		LandAt = -math.huge,
		ShownAt = -math.huge,
		Kicked = true,
		Squash = 1,
		SquashV = 0,
		Hover = 0,
		Dim = 0,
		Flood = 0,
		ShakeAt = -math.huge,
		PopAt = -math.huge,
		WasAlive = nil,
		LastNow = -math.huge,
		Body = body,
		BodySize = bodySize,
		Aspect = aspect,
		AspectHome = if aspect ~= nil then aspect.AspectRatio else 1,
		Stem = stem,
		StemPosition = stemPosition,
		StemSize = stemSize,
		Keycap = keycap,
		KeycapPosition = if keycap ~= nil then keycap.Position else UDim2.new(),
		KeyScale = keyScale,
		KeyGradient = keyGradient,
		KeyColors = if keyGradient ~= nil then keyGradient.Color else nil,
		Username = username,
		UsernamePosition = if username ~= nil then username.Position else UDim2.new(),
		UsernameFade = if username ~= nil then username.TextTransparency else 0,
		UsernameStrokes = usernameStrokes,
		FloodFrame = nil,
		Strips = {},
		Shine = nil,
		Bubbles = {},
		Ring = nil,
		RingStroke = nil,
		Splat = nil,
		Written = {},
	}
	if isSelf then
		return motion
	end
	-- M12: the flood, clipped round by the well's AvatarClip (a CanvasGroup with a UICorner) when it has one
	local well = body:FindFirstChild("Well")
	local clip = if well ~= nil then well:FindFirstChild("AvatarClip") or well else nil
	if clip ~= nil then
		local flood = new("Frame", {
			Name = "Flood",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 4,
			Parent = clip,
		}) :: Frame
		for i = 1, FLOOD_STRIPS do
			table.insert(motion.Strips, new("Frame", {
				Name = "S" .. i,
				BorderSizePixel = 0,
				BackgroundTransparency = 0.08,
				ZIndex = 4,
				Parent = flood,
			}))
		end
		local shine = new("Frame", {
			Name = "Shine",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromScale(0.16, 0.04),
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			ZIndex = 5,
			Parent = flood,
		}) :: Frame
		corner(shine)
		motion.Shine = shine
		for i = 1, BUBBLES do
			local bubble = new("Frame", {
				Name = "Bubble" .. i,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromScale(0.07, 0.07),
				BackgroundColor3 = WHITE,
				BorderSizePixel = 0,
				ZIndex = 5,
				Parent = flood,
			}) :: Frame
			corner(bubble)
			table.insert(motion.Bubbles, bubble)
		end
		motion.FloodFrame = flood
	end
	-- M9 / M15: the ring around the well; M6 / M14: the ground splat (beside the CanvasGroup)
	local ring = new("Frame", {
		Name = name .. "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 30,
		Parent = overlay,
	}) :: Frame
	corner(ring)
	motion.Ring = ring
	motion.RingStroke = new("UIStroke", { Color = WHITE, Thickness = 1, Parent = ring })
	motion.Splat = new("ImageLabel", {
		Name = name .. "Splat",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = MarkerMotion.Splats[index % #MarkerMotion.Splats + 1],
		ScaleType = Enum.ScaleType.Stretch,
		Visible = false,
		ZIndex = 21, -- under the arc (22-26), leader lines (27), ground dots (28) and YOU (29)
		Parent = overlay,
	})
	return motion
end

-- A fresh entrance: the marker falls from `landAt` (math.huge / -math.huge: standing), seen from `now`.
function MarkerFx.restart(m: Motion, landAt: number, now: number)
	m.LandAt = landAt
	m.ShownAt = now
	m.Kicked = landAt == -math.huge
	m.Squash, m.SquashV = 1, 0
end

function MarkerFx.hide(m: Motion)
	local ring, splat = m.Ring, m.Splat
	if ring ~= nil then
		ring.Visible = false
	end
	if splat ~= nil then
		splat.Visible = false
	end
end

function MarkerFx.destroy(m: Motion)
	local ring, splat = m.Ring, m.Splat
	if ring ~= nil then
		ring:Destroy()
	end
	if splat ~= nil then
		splat:Destroy()
	end
end

-- Puts a marker's canvas parts back to their authored look and hides its pieces (the classic motion took over).
function MarkerFx.rest(m: Motion)
	MarkerFx.hide(m)
	if next(m.Written) == nil then
		return
	end
	table.clear(m.Written)
	m.Squash, m.SquashV, m.Flood = 1, 0, 0
	m.Body.Size = UDim2.fromScale(m.BodySize.X, m.BodySize.Y)
	local aspect = m.Aspect
	if aspect ~= nil then
		aspect.AspectRatio = m.AspectHome
	end
	local stem = m.Stem
	if stem ~= nil then
		stem.Position, stem.Size, stem.Visible = m.StemPosition, m.StemSize, true
	end
	local keycap, keyScale, gradient, colors = m.Keycap, m.KeyScale, m.KeyGradient, m.KeyColors
	if keycap ~= nil then
		keycap.Position = m.KeycapPosition
	end
	if keyScale ~= nil then
		keyScale.Scale = 1
	end
	if gradient ~= nil and colors ~= nil then
		gradient.Color = colors
	end
	local username = m.Username
	if username ~= nil then
		username.Position = m.UsernamePosition
		username.TextTransparency = m.UsernameFade
		for _, entry in m.UsernameStrokes do
			entry.Stroke.Transparency = entry.Home
		end
	end
	local flood = m.FloodFrame
	if flood ~= nil then
		flood.Visible = false
	end
end

-- Kicks the squash spring (a pick, a plan, a respawn).
function MarkerFx.kick(m: Motion, velocity: number)
	m.SquashV = velocity
end

local function stepFlood(m: Motion, input: StepInput, dt: number)
	local flood = m.FloodFrame
	if flood == nil then
		return
	end
	local pickAge = input.PickAge
	if pickAge ~= nil then
		m.Flood = MarkerMotion.floodLevel(pickAge)
	else
		m.Flood = math.max(0, m.Flood - dt / T.FloodDrain)
	end
	local level = m.Flood
	write(m, "flood", flood, "Visible", level > 0.001)
	if level <= 0.001 then
		return
	end
	local now = input.Now
	local count = #m.Strips
	for i, strip in m.Strips do
		local x = (i - 0.5) / count
		local half = math.sqrt(math.max(0, 0.25 - (x - 0.5) ^ 2)) -- the well's round edge at x
		local top = math.max(MarkerMotion.surface(level, x, now), 0.5 - half)
		local bottom = 0.5 + half
		strip.Visible = top < bottom
		strip.Position = UDim2.fromScale((i - 1) / count, top)
		strip.Size = UDim2.fromScale(1 / count + 0.004, bottom - top)
		strip.BackgroundColor3 = input.Team
	end
	local shine = m.Shine
	if shine ~= nil then
		local y = MarkerMotion.surface(level, 0.3, now) + 0.12
		shine.Visible = level > 0.15 and y < 0.9
		shine.Position = UDim2.fromScale(0.3, y)
	end
	for k, bubble in m.Bubbles do
		local x, y, alpha = MarkerMotion.bubble(now, k, level)
		bubble.Position = UDim2.fromScale(x, y)
		bubble.BackgroundTransparency = 1 - alpha
		bubble.Visible = alpha > 0.01
	end
end

-- One frame of a marker's motion (see StepInput); returns where its CanvasGroup goes, its scale and its alpha.
function MarkerFx.step(m: Motion, input: StepInput): Pose
	local now = input.Now
	local dt = if m.LastNow > -math.huge then math.clamp(now - m.LastNow, 0, 0.1) else 0
	m.LastNow = now

	-- M6 drop (YOU: M7 pop)
	local landAge = now - m.LandAt
	local drop = MarkerMotion.drop(landAge)
	if not m.Kicked and landAge >= 0 then
		m.Kicked = true
		if landAge < 0.1 then
			m.Squash, m.SquashV = T.SquashFrom, 0
		end
	end
	m.Squash, m.SquashV = MarkerMotion.stepSpring(m.Squash, m.SquashV, 1, T.SquashK, T.SquashC, dt)
	if math.abs(m.Squash - 1) < 0.002 and math.abs(m.SquashV) < 0.01 then
		m.Squash, m.SquashV = 1, 0
	end
	-- M9 hover, M12 dim
	m.Hover = MarkerMotion.stepEase(m.Hover, if input.Hovered then 1 else 0, T.HoverIn, T.HoverOut, dt)
	m.Dim = MarkerMotion.stepEase(m.Dim, if input.Dimmed then 1 else 0, T.DimIn, T.DimOut, dt)
	local hover = m.Hover

	-- M8 bob, M13 shake, M14 punch, M16 pop-off
	local standing = now - math.max(m.LandAt + T.FallTime, m.ShownAt)
	local bob = if m.Self then 0 else MarkerMotion.bob(now, input.Index, standing) * (1 - hover)
	local shake = MarkerMotion.shake(now - m.ShakeAt)
	local punch, burstScale, burstAlpha = MarkerMotion.respawn(now - m.PopAt)
	local offScale, offAlpha = 1, 1
	local closing = input.Closing
	if closing ~= nil then
		offScale, offAlpha = MarkerMotion.popOff(closing)
	end
	local scale = input.Size * (1 + T.HoverGrow * hover) * punch * offScale
	local alpha = drop.Alpha * offAlpha * (1 - T.Dim * m.Dim)
	if m.Self then
		local youScale, youAlpha = MarkerMotion.you(input.YouAge)
		scale *= youScale
		alpha = youAlpha * offAlpha
	end
	local x = input.FootX + shake * input.Design
	local y = input.FootY + (drop.Offset + bob) * input.Design

	-- canvas content: the squash, the stem drawing down, the key cap's pop / lift / red flash, the name
	local squashY = m.Squash
	local squashX = MarkerMotion.squashWidth(squashY)
	if squashY == 1 then
		squashX = 1
	end
	local squashTag = round3(squashY)
	if m.Written.squash ~= squashTag then
		m.Written.squash = squashTag
		m.Body.Size = UDim2.fromScale(m.BodySize.X * squashX, m.BodySize.Y * squashY)
		local aspect = m.Aspect
		if aspect ~= nil then
			aspect.AspectRatio = m.AspectHome * squashX / squashY
		end
	end
	local stem = m.Stem
	if stem ~= nil then
		local drawn = round3(drop.Stem)
		if m.Written.stem ~= drawn then
			m.Written.stem = drawn
			local home, size = m.StemPosition, m.StemSize
			local anchor = stem.AnchorPoint.Y
			local top = home.Y.Scale - anchor * size.Y.Scale
			stem.Size = UDim2.new(size.X.Scale, size.X.Offset, size.Y.Scale * drawn, size.Y.Offset * drawn)
			stem.Position = UDim2.new(home.X.Scale, home.X.Offset, top + anchor * size.Y.Scale * drawn, home.Y.Offset)
			stem.Visible = drawn > 0
		end
	end
	local keycap, keyScale = m.Keycap, m.KeyScale
	if keycap ~= nil and keyScale ~= nil then
		write(m, "key", keyScale, "Scale", round3(drop.Key))
		local home = m.KeycapPosition
		write(m, "keyLift", keycap, "Position", UDim2.new(home.X.Scale, home.X.Offset, home.Y.Scale - T.KeyLift * round3(hover) / MARKER_HEIGHT, home.Y.Offset))
		local gradient, colors = m.KeyGradient, m.KeyColors
		if gradient ~= nil and colors ~= nil then
			write(m, "keyRed", gradient, "Color", if now - m.ShakeAt < T.KeyFlash then KEY_RED else colors)
		end
	end
	local username = m.Username
	if username ~= nil and not m.Self then
		local shown = round3(drop.Name)
		write(m, "name", username, "TextTransparency", 1 - (1 - m.UsernameFade) * shown)
		if m.Written.nameStroke ~= shown then
			m.Written.nameStroke = shown
			for _, entry in m.UsernameStrokes do
				entry.Stroke.Transparency = 1 - (1 - entry.Home) * shown
			end
		end
		local home = m.UsernamePosition
		write(m, "nameLift", username, "Position", UDim2.new(home.X.Scale, home.X.Offset, home.Y.Scale - T.NameLift * round3(hover) / MARKER_HEIGHT, home.Y.Offset))
	end
	if not m.Self then
		stepFlood(m, input, dt)
	end

	-- the well's centre on the screen (the body squashes from the foot)
	local factor = input.Factor * scale
	local wellX, wellY = x, y - input.Grab * factor * squashY
	local wellRadius = 50 * factor

	-- M9 / M15 the ring around the well
	local ring, ringStroke = m.Ring, m.RingStroke
	if ring ~= nil and ringStroke ~= nil then
		local ringScale, ringAlpha, color = 1, 0, input.Team
		if input.InCombat and input.Alive then
			ringScale, ringAlpha = MarkerMotion.combatRing(now)
			color = RED
		elseif hover > 0.01 then
			ringScale, ringAlpha = MarkerMotion.hoverRing(hover)
		end
		ringAlpha *= alpha
		ring.Visible = ringAlpha > 0.01
		if ring.Visible then
			local width = math.max(1, T.RingWidth * factor)
			local diameter = T.RingSize * factor * ringScale
			ring.Position = UDim2.fromOffset(wellX, wellY)
			ring.Size = UDim2.fromOffset(diameter, diameter)
			ring.ZIndex = input.ZIndex
			ringStroke.Thickness = width
			ringStroke.Color = color
			ringStroke.Transparency = 1 - ringAlpha
		end
	end

	-- M6 / M14 / M16 the ground splat: lands with the fall, dries to the ground dot, bursts on a respawn
	local splat = m.Splat
	if splat ~= nil then
		local splatScale, splatAlpha, turn = MarkerMotion.splat(landAge)
		if closing ~= nil then
			local u = math.clamp(closing / T.ClosePop, 0, 1)
			splatScale, splatAlpha = splatScale * (1 - u), splatAlpha * (1 - u)
		end
		if burstAlpha > 0 then
			splatScale, splatAlpha = math.max(splatScale, burstScale), math.max(splatAlpha, burstAlpha)
		end
		splatAlpha *= input.Presence
		splat.Visible = splatAlpha > 0.01 and splatScale > 0.01
		if splat.Visible then
			local width = T.SplatWidth * splatScale * input.Factor
			splat.Position = UDim2.fromOffset(input.GroundX, input.GroundY)
			splat.Size = UDim2.fromOffset(width, width * T.SplatSquash)
			splat.Rotation = turn + SPLAT_TURNS[m.Index % #SPLAT_TURNS + 1]
			splat.ImageColor3 = if input.Base then WHITE else input.Team
			splat.ImageTransparency = 1 - splatAlpha
		end
	end

	return { X = x, Y = y, Scale = scale, Alpha = alpha, WellX = wellX, WellY = wellY, WellRadius = wellRadius }
end

--------------------------------------------------------------------------------------------------
-- A3 the ink arc
--------------------------------------------------------------------------------------------------

export type ArcSpec = {
	Now: number,
	Design: number, -- screen px per design px
	FromX: number,
	FromY: number,
	ToX: number,
	ToY: number,
	Drawn: number, -- 0..1 drawn in (MarkerMotion.arcIn)
	Pick: number, -- 0..1 charge progress (0: just hovering)
	PickAge: number?, -- seconds since the pick (the blobs), nil = none
	Color: Color3, -- team ink, red toward a teammate in combat
	Alpha: number,
}

export type Arc = {
	Draw: (self: Arc, spec: ArcSpec) -> (),
	Hide: (self: Arc) -> (),
}

local Arc = {}

function Arc.new(parent: Instance): Arc
	local outline = newLine(parent, "ArcOutline", ARC_SEGMENTS, 23, true)
	local ink = newLine(parent, "ArcInk", ARC_SEGMENTS, 24, false)
	local dotHolder = new("Frame", { Name = "ArcDots", BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0), ZIndex = 25, Visible = false, Parent = parent })
	local dots: { Frame } = {}
	for i = 1, MAX_DOTS do
		local dot = new("Frame", { Name = "D" .. i, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = WHITE, BorderSizePixel = 0, Visible = false, ZIndex = 25, Parent = dotHolder }) :: Frame
		corner(dot)
		table.insert(dots, dot)
	end
	local landFill = newFill(parent, "LandFill", 22)
	local landRing = newLine(parent, "LandRing", ELLIPSE_SEGMENTS, 23, true)
	local blobHolder = new("Frame", { Name = "ArcBlobs", BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0), ZIndex = 26, Visible = false, Parent = parent })
	local blobs: { { Frame: Frame, Stroke: UIStroke } } = {}
	for i = 1, T.Blobs do
		local blob = new("Frame", { Name = "B" .. i, AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, Visible = false, ZIndex = 26, Parent = blobHolder }) :: Frame
		corner(blob)
		table.insert(blobs, { Frame = blob, Stroke = new("UIStroke", { Color = OUTLINE, Thickness = 3, Parent = blob }) })
	end

	local arc = {} :: Arc
	function arc.Hide(_self: Arc)
		outline.Holder.Visible = false
		ink.Holder.Visible = false
		dotHolder.Visible = false
		landFill.Canvas.Visible = false
		landRing.Holder.Visible = false
		blobHolder.Visible = false
	end
	function arc.Draw(_self: Arc, spec: ArcSpec)
		local s = spec.Design
		local x0, y0, x1, y1 = spec.FromX, spec.FromY, spec.ToX, spec.ToY
		local cx, cy = MarkerMotion.lobControl(x0, y0, x1, y1, s)
		local scx, scy, ex, ey = MarkerMotion.subCurve(x0, y0, cx, cy, x1, y1, spec.Drawn)
		local points: { Vector2 } = {}
		for i = 0, ARC_SEGMENTS do
			local px, py = MarkerMotion.bezier(x0, y0, scx, scy, ex, ey, i / ARC_SEGMENTS)
			table.insert(points, Vector2.new(px, py))
		end
		drawLine(outline, points, false, T.ArcOutline * s, OUTLINE, T.ArcOutlineAlpha * spec.Alpha)
		drawLine(ink, points, false, MarkerMotion.arcWidth(spec.Pick) * s, spec.Color, spec.Alpha)
		-- marching white dots (they fade out over the charge)
		local lengths: { number } = { 0 }
		for i = 2, #points do
			lengths[i] = lengths[i - 1] + (points[i] - points[i - 1]).Magnitude
		end
		local total = lengths[#lengths]
		local distances = MarkerMotion.dotDistances(total, T.DotSpacing * s, T.DotSpeed * s, spec.Now, MAX_DOTS)
		local dotAlpha = spec.Alpha * (1 - spec.Pick)
		local segment = 2
		for i, dot in dots do
			local distance = distances[i]
			if distance == nil or dotAlpha <= 0.01 then
				dot.Visible = false
				continue
			end
			while segment < #points and lengths[segment] < distance do
				segment += 1
			end
			local a, b = points[segment - 1], points[segment]
			local span = lengths[segment] - lengths[segment - 1]
			local u = if span > 1e-6 then (distance - lengths[segment - 1]) / span else 0
			local p = a:Lerp(b, math.clamp(u, 0, 1))
			dot.Position = UDim2.fromOffset(p.X, p.Y)
			dot.Size = UDim2.fromOffset(T.DotSize * s, T.DotSize * s)
			dot.BackgroundTransparency = 1 - dotAlpha
			dot.Visible = true
		end
		dotHolder.Visible = true
		-- the landing ring and fill at the target
		local ringRadius, ringAlpha, fillRadius, fillAlpha = MarkerMotion.landRing(spec.Now, spec.Drawn, spec.Pick)
		drawFill(landFill, x1, y1, fillRadius * s, fillRadius * T.LandSquash * s, spec.Color, fillAlpha * spec.Alpha)
		drawLine(landRing, ellipsePoints(x1, y1, ringRadius * s, ringRadius * T.LandSquash * s, ELLIPSE_SEGMENTS), true, T.LandRingWidth * s, WHITE, ringAlpha * spec.Alpha)
		-- ink blobs running down the arc over the charge
		local pickAge = spec.PickAge
		local anyBlob = false
		for i, blob in blobs do
			local u, radius = nil, 0
			if pickAge ~= nil then
				u, radius = MarkerMotion.blob(pickAge, i)
			end
			if u == nil then
				blob.Frame.Visible = false
				continue
			end
			local bx, by = MarkerMotion.bezier(x0, y0, cx, cy, x1, y1, u)
			blob.Frame.Position = UDim2.fromOffset(bx, by)
			blob.Frame.Size = UDim2.fromOffset(radius * 2 * s, radius * 2 * s)
			blob.Frame.BackgroundColor3 = spec.Color
			blob.Stroke.Thickness = math.max(1, 3 * s)
			blob.Frame.Visible = true
			anyBlob = true
		end
		blobHolder.Visible = anyBlob
	end
	return arc
end

MarkerFx.Arc = Arc

--------------------------------------------------------------------------------------------------
-- M9 the ground ring under the hovered marker
--------------------------------------------------------------------------------------------------

export type GroundRing = {
	Draw: (self: GroundRing, now: number, x: number, y: number, hover: number, factor: number, color: Color3) -> (),
	Hide: (self: GroundRing) -> (),
}

local GroundRing = {}

function GroundRing.new(parent: Instance): GroundRing
	local line = newLine(parent, "GroundRing", ELLIPSE_SEGMENTS, 22, true)
	local ring = {} :: GroundRing
	function ring.Hide(_self: GroundRing)
		line.Holder.Visible = false
	end
	function ring.Draw(_self: GroundRing, now: number, x: number, y: number, hover: number, factor: number, color: Color3)
		local radius, alpha = MarkerMotion.groundRing(now, hover)
		if alpha <= 0.01 then
			line.Holder.Visible = false
			return
		end
		drawLine(line, ellipsePoints(x, y, radius * factor * 1.2, radius * factor * 0.66, ELLIPSE_SEGMENTS), true, math.max(1, T.GroundRingWidth * factor), color, alpha)
	end
	return ring
end

MarkerFx.GroundRing = GroundRing

--------------------------------------------------------------------------------------------------
-- A8 the ring cursor
--------------------------------------------------------------------------------------------------

export type CursorSpec = {
	Now: number,
	Design: number,
	X: number, -- the pointer
	Y: number,
	Lock: number, -- 0..1 locked onto (LockX, LockY)
	LockX: number,
	LockY: number,
	OnClose: boolean, -- the lock is the X
	PressAge: number, -- seconds since the last click / pick
	Color: Color3,
	Alpha: number,
}

export type Cursor = {
	Draw: (self: Cursor, spec: CursorSpec) -> (),
	Hide: (self: Cursor) -> (),
}

local Cursor = {}

local function ringFrame(parent: Instance, name: string, zIndex: number, color: Color3): (Frame, UIStroke)
	local frame = new("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = zIndex, Parent = parent }) :: Frame
	corner(frame)
	return frame, new("UIStroke", { Color = color, Thickness = 1, Parent = frame })
end

function Cursor.new(parent: Instance): Cursor
	local holder = new("Frame", { Name = "InkCursor", BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0), ZIndex = 40, Visible = false, Parent = parent }) :: Frame
	local trail: { Frame } = {}
	for i = 1, T.TrailCount do
		local dot = new("Frame", { Name = "Trail" .. i, AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, ZIndex = 40, Parent = holder }) :: Frame
		corner(dot)
		table.insert(trail, dot)
	end
	local outline, outlineStroke = ringFrame(holder, "Outline", 41, OUTLINE)
	local ring, ringStroke = ringFrame(holder, "Ring", 42, WHITE)
	local dashes: { Frame } = {}
	for i = 1, T.CursorDashes do
		local dash = new("Frame", { Name = "Dash" .. i, AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, ZIndex = 43, Parent = holder }) :: Frame
		corner(dash)
		table.insert(dashes, dash)
	end
	local dot, dotStroke = ringFrame(holder, "Dot", 44, OUTLINE)
	local samples: { Vector2 } = {}
	local sampledAt = -math.huge

	local cursor = {} :: Cursor
	function cursor.Hide(_self: Cursor)
		holder.Visible = false
		table.clear(samples)
	end
	function cursor.Draw(_self: Cursor, spec: CursorSpec)
		local s, alpha, lock = spec.Design, spec.Alpha, spec.Lock
		holder.Visible = alpha > 0.01
		if not holder.Visible then
			return
		end
		local pointer = Vector2.new(spec.X, spec.Y)
		-- the streak: the pointer's last positions, sampled at 60 Hz
		if spec.Now - sampledAt >= 1 / 60 then
			sampledAt = spec.Now
			table.insert(samples, 1, pointer)
			if #samples > T.TrailCount then
				table.remove(samples)
			end
		end
		local trailColor = spec.Color:Lerp(WHITE, 0.55)
		for i, sample in trail do
			local at = samples[i]
			if at == nil then
				sample.Visible = false
				continue
			end
			local radius, trailAlpha = MarkerMotion.trail(i, (at - pointer).Magnitude / s, lock)
			trailAlpha *= alpha
			sample.Visible = trailAlpha > 0.01
			sample.Position = UDim2.fromOffset(at.X, at.Y)
			sample.Size = UDim2.fromOffset(radius * 2 * s, radius * 2 * s)
			sample.BackgroundColor3 = trailColor
			sample.BackgroundTransparency = 1 - trailAlpha
		end
		-- the ring, pulled onto its lock
		local pull = lock * T.CursorPull
		local x, y = spec.X + (spec.LockX - spec.X) * pull, spec.Y + (spec.LockY - spec.Y) * pull
		local radius = MarkerMotion.cursorRadius(lock, spec.OnClose, spec.PressAge) * s
		local function place(frame: Frame, stroke: UIStroke, width: number, transparency: number)
			-- UIStroke draws outside the frame: the frame is the ring's inside
			local inner = math.max(1, radius * 2 - width)
			frame.Position = UDim2.fromOffset(x, y)
			frame.Size = UDim2.fromOffset(inner, inner)
			stroke.Thickness = width
			stroke.Transparency = transparency
		end
		place(outline, outlineStroke, T.CursorOutline * s, 1 - alpha * (1 - lock * 0.6))
		place(ring, ringStroke, T.CursorWidth * s, 1 - alpha * (1 - lock))
		-- the dashed team-ink ring, turning
		local turn = math.rad(spec.Now * T.CursorTurn)
		local dashLength = 2 * math.pi * radius / T.CursorDashes * 0.58
		for i, dash in dashes do
			local angle = turn + (i - 1) / T.CursorDashes * 2 * math.pi
			dash.Position = UDim2.fromOffset(x + radius * math.cos(angle), y + radius * math.sin(angle))
			dash.Size = UDim2.fromOffset(dashLength, T.CursorWidth * s)
			dash.Rotation = math.deg(angle) + 90
			dash.BackgroundColor3 = spec.Color
			dash.BackgroundTransparency = 1 - alpha * lock
			dash.Visible = lock > 0.01
		end
		local dotSize = T.CursorDot * 2 * s
		dot.Position = UDim2.fromOffset(spec.X, spec.Y)
		dot.Size = UDim2.fromOffset(dotSize, dotSize)
		dot.BackgroundColor3 = spec.Color
		dot.BackgroundTransparency = 1 - alpha * (1 - lock)
		dotStroke.Thickness = math.max(1, 3 * s)
		dotStroke.Transparency = 1 - alpha * (1 - lock)
	end
	return cursor
end

MarkerFx.Cursor = Cursor

--------------------------------------------------------------------------------------------------
-- M13 the toast over a refused marker
--------------------------------------------------------------------------------------------------

export type Toast = {
	Draw: (self: Toast, text: string, x: number, y: number, age: number, design: number) -> (),
	Hide: (self: Toast) -> (),
	Label: TextLabel,
}

local Toast = {}

function Toast.new(parent: Instance): Toast
	local label = new("TextLabel", {
		Name = "MapToast",
		AnchorPoint = Vector2.new(0.5, 0.5),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = TOAST_BACK,
		BorderSizePixel = 0,
		FontFace = DISPLAY,
		TextColor3 = TOAST_TEXT,
		Text = "",
		Visible = false,
		ZIndex = 90,
		Parent = parent,
	}) :: TextLabel
	new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = label })
	local padding = new("UIPadding", { Parent = label }) :: UIPadding
	local stroke = new("UIStroke", { Color = OUTLINE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = label }) :: UIStroke
	local toast = {} :: Toast
	toast.Label = label
	function toast.Hide(_self: Toast)
		label.Visible = false
	end
	function toast.Draw(_self: Toast, text: string, x: number, y: number, age: number, design: number)
		local alpha, rise = MarkerMotion.toast(age)
		label.Visible = alpha > 0.01
		if not label.Visible then
			return
		end
		label.Text = text
		label.TextSize = math.max(8, math.round(30 * design))
		label.Size = UDim2.fromOffset(0, math.round(42 * design))
		padding.PaddingLeft = UDim.new(0, math.round(18 * design))
		padding.PaddingRight = UDim.new(0, math.round(18 * design))
		label.Position = UDim2.fromOffset(x, y - rise * design)
		label.BackgroundTransparency = 1 - alpha
		label.TextTransparency = 1 - alpha
		stroke.Thickness = math.max(1, 3 * design)
		stroke.Transparency = 1 - alpha
	end
	return toast
end

MarkerFx.Toast = Toast

return table.freeze(MarkerFx)
