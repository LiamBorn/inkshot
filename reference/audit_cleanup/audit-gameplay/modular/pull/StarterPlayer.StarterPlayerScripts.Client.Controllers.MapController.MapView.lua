--!strict
--[[
	MapView — the TAB tactical map overlay (INKWAVE 53b9aa3 src/ui/diorama.js; Reference/INKWAVE_Systems
	.md §8.2-8.3), a flat top-down Roblox adaptation of INKWAVE's diorama: a dimmed backdrop over the
	still-running game view, the turf raster panel (own base at the bottom), spawn pad discs, landing
	marks, the Super Jump pins (every teammate with name and respawn countdown / "↑", BASE, YOU with a
	facing arrow; enemies are never shown), the map cursor, the ink preview arc, the stage name and
	device-aware key hints. Pins are GuiButtons so touch taps pick them (MobileController ignores
	processed touches). Presentation only: MapController computes everything and calls Update.
	(Chat 41) While the designer StageMapScreen frames the map (ViewFrame.HintChrome set), the key hint leaves
	the bottom line, where the match HUD's loadout / health bar (bottom-left on PC and gamepad, bottom
	centre on touch) and the touch buttons are: it sits just above the panel, in the free band between the
	designer's StageTitle and PlayerList (or under them when that band is narrow), wrapped and scaled to fit
	(MapView.hintRect, pure).
	(2026-10-06, Figma "Teleporting") Diorama mode (SetDiorama with the designer's teammate marker, Screen.Marker1 of
	the StageMapScreen template; Update with ViewFrame.Project): the stage itself is the map. MapController swoops
	the rendered camera up over the whole stage (MapCamera), so the turf panel, pad discs, mark rings, backdrop dim,
	stage title and key hint stay hidden (the designer screen shows the map name, the mode and the key bar) and
	every pin is a clone of the designer's marker standing on its ground point through that camera: teammates
	with their name, key cap and avatar headshot (respawn countdown / "↑" in the well, greyed while they can't
	be picked, ON RESPAWN while planned), BASE with a land-here icon, YOU with a facing arrow. Clones sit in
	CanvasGroups (fade and grey tint), sized from the authored 1920 x 1080 marker like the designer screens'
	Scaler (outlines and shadows too), nearer ones in front; a hit button on each picks it.
	(2026-10-11, user request: "if there is multiple bots like 10 vs 10 u should see them all") Every teammate has a
	pin (TargetPins: 1, 2, 3 ...; the base is pin 0). The classic pins and the diorama markers are built on demand per
	pin index (markers from an unparented copy of the designer's marker). Key caps come from ViewFrame.KeyText (""
	hides one: touch, teammates 4-9 on a pad, teammates after 9). Crowds stay readable: with many pins the markers
	shrink a little (MapView.crowdScale), and a marker whose box would cover one placed before it (the base first, then
	by key) moves to the nearest free slot beside or above its ground point (PinSpread), eased there, with a thin leader
	line and a dot down to the point. The cursor grabs a marker where it is drawn; the preview arc ends on the point.
	(2026-10-16, Figma InkShot "Teleporting" 994:3551, reference/teleport_inkshot/PLAN.md §3 / §5, all ★) The diorama's
	InkShot motion (MarkerMotion has the curves, MarkerFx the pieces; still per-frame maths, no TweenService): when the
	map opens the markers drop onto their teammates with a squash, the stem drawing down, the key cap popping and a
	team-ink splat drying to the ground dot (M6; YOU pops, M7); they bob (M8); hover grows the well with a team-ink ring,
	lifts the key cap and name, pulses a ring on the ground (M9); the ink arc (A3) draws from YOU with marching dots and
	a landing ring; a pick floods the well over the charge while the others dim and ink blobs run down the arc (M12); a
	refusal shakes, flashes the key cap red and toasts "Respawning in N" (M13); a respawn punches with an ink burst
	(M14); a teammate in combat (TargetPins Pin.InCombat) pulses red (M15); closing pops the markers off (M16). The
	ring cursor with its ink streak locks onto the hovered well or the X (A8). A first frame already open (K >= 0.5)
	has no entrance. Rollback: attribute Motion = "Classic" on this ModuleScript brings the 2026-10-11 motion back.
	Owner: Chat 13 (private helper of MapController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local JumpMarkers = require(script.Parent.JumpMarkers)
local MapCursor = require(script.Parent.MapCursor)
local MapProjection = require(script.Parent.MapProjection)
local PinSpread = require(script.Parent.PinSpread)
local TargetPins = require(script.Parent.TargetPins)
local MarkerFx = require(script.MarkerFx) -- (2026-10-16) the InkShot motion's pieces
local MarkerMotion = require(script.MarkerMotion) -- (2026-10-16) and its curves

type Projection = MapProjection.Projection
type Pin = TargetPins.Pin
type Mark = JumpMarkers.Mark

local INK = Color3.fromRGB(24, 20, 34)
local WHITE = Color3.new(1, 1, 1)
local GREY = Color3.fromRGB(128, 128, 140)
local DISPLAY = Font.fromEnum(Enum.Font.FredokaOne)
local BODY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local DISPLAY_ORDER = 20 -- above the HUD layers (4/6), below results/menus (30+)
local ARC_DOTS = 18
local MAX_MARKS = 8
local PAD_DISC_FACTOR = 0.62 -- INKWAVE: pad disc radius = spawn barrier x 0.62
local PANEL_MAX_WIDTH = 0.9
local PANEL_MAX_HEIGHT = 0.72
local PANEL_CENTER_Y = 0.53
-- (Chat 41) the hint above the panel (pixel sizes x MapCursor.pixelScale)
local HINT_GAP = 10 -- from the panel's top and from the designer chrome beside it
local HINT_MAX_WIDTH = 760
local HINT_MIN_WIDTH = 220 -- narrower than this beside the title: the hint goes below the chrome
local HINT_LINE = 22 -- one line of 18 px text
local HINT_LINES = 4 -- room for narrow bands (portrait phones); the text sits at the bottom
local HINT_TEXT = 18
local HINT_MIN_TEXT = 9
local HINT_TOP = 0.015 -- of the screen height: the box never starts above this
-- (2026-10-06) diorama markers: the designer's 160 x 213 marker authored on a 1920 x 1080 screen
local DESIGN = Vector2.new(1920, 1080)
local MARKER_SIZE = Vector2.new(160, 213)
local MARKER_SCALE = 0.8 -- of the authored size
local SELF_SCALE = 0.85 -- the YOU marker, of a pin's size (it is no pick)
local MARKER_GRAB = 97 -- design px from the marker's foot up to its well's centre (the snap / grab point)
local GROUP_WIDTH = 3 -- the marker's CanvasGroup is this many markers wide (long names stay inside it)
local GROUP_HEAD = 0.3 -- and this many marker heights taller (the ON RESPAWN tag above the name)
local NAME_MIN = 173.6 -- design px: the authored Username box
local NAME_TEXT = 40.4 -- design px: its line
local SELF_INDEX = -1 -- the YOU marker's index ((2026-10-11) 0 is the base's pin now)
local GREY_TINT = Color3.fromRGB(150, 148, 166)
local LONG_NAME_FONT = Enum.Font.FredokaOne
-- (2026-10-11) crowded pins (PinSpread): a marker's box (design px: the well and key cap, or its name when wider; the
-- authored height), the gap between two boxes, the easing rate toward a slot, the leader line and its ground dot
local BOX_WIDTH = 150
local SPREAD_GAP = 8
local SPREAD_RATE = 14 -- 1/s
local LEADER_MIN = 4 -- px: a marker this close to its ground point draws no leader
local LEADER_WIDTH = 4 -- design px
local LEADER_DOT = 14 -- design px
local CROWD_FROM = 5 -- pins: from this many on the markers shrink ...
local CROWD_FULL = 10 -- ... down to CROWD_MIN at this many (10 v 10: 9 teammates + the base)
local CROWD_MIN = 0.85
-- (2026-10-16) the InkShot motion: a pick charges until the pins read pickable again after PICK_GRACE (refused,
-- cancelled, landed) or PICK_TIMEOUT after the charge; the in-combat red
local PICK_GRACE = 0.25
local PICK_TIMEOUT = 3
local COMBAT_RED = Color3.fromRGB(255, 75, 75)
local MOTION = MarkerMotion.Tuning

export type PadInfo = { Position: Vector3, Color: Color3 }

-- (Chat 41) the designer StageMapScreen chrome the hint keeps clear of (screen pixels)
export type HintChrome = { Title: Rect, List: Rect }

export type ViewFrame = {
	K: number, -- raw open factor 0..1
	Viewport: Vector2,
	Projection: Projection,
	Pins: { Pin },
	PinWorld: { [number]: Vector3 }, -- pin index -> world feet point
	SelfWorld: Vector3?,
	SelfFacing: Vector3?,
	Hover: number?,
	Cursor: Vector2?, -- nil = no cursor (touch)
	ShowArc: boolean,
	TeamColor: Color3,
	Marks: { Mark },
	Pads: { PadInfo },
	Title: string,
	Hint: string,
	-- (Chat 39) false: no "STAGE MAP" kicker / title (the designer StageMapScreen shows its own); nil = shown
	ShowHeader: boolean?,
	-- (Chat 41) the designer StageMapScreen's title and player list (screen pixels): the hint goes beside or
	-- below them, above the panel (MapView.hintRect); nil = the classic bottom line
	HintChrome: HintChrome?,
	Planning: boolean,
	PlannedIndex: number?,
	ServerNow: number,
	-- (2026-10-06) diorama mode (with SetDiorama's marker): screen pixels of a world point through the rendered
	-- overhead camera, false behind it; nil = the flat turf panel
	Project: ((Vector3) -> (number, number, boolean))?,
	PinAvatar: { [number]: number }?, -- pin index -> avatar user id for the headshot (0 / nil: the person icon)
	KeyText: { [number]: string }?, -- pin index -> its key cap ("" or none hides it: touch, no binding)
	Clock: number?, -- (2026-10-16) the motion's clock (specs, previews); nil = os.clock()
}

-- (2026-10-06) a designer marker clone (diorama mode)
type Marker = {
	Index: number, -- the pin index (the base 0), SELF_INDEX for YOU
	Group: CanvasGroup,
	Scale: UIScale,
	Body: GuiObject,
	WellStroke: UIStroke?,
	WellStrokeColor: Color3,
	Avatar: ImageLabel?,
	AvatarHome: { Image: string, Position: UDim2, Size: UDim2 }?,
	Keycap: GuiObject?,
	Key: TextLabel?,
	Username: TextLabel?,
	Status: TextLabel?,
	Arrow: GuiObject?,
	Tag: TextLabel?,
	Strokes: { { Stroke: UIStroke, Base: number, Boost: number } },
	WellEntry: { Stroke: UIStroke, Base: number, Boost: number }?, -- the well's outline among Strokes
	Shadows: { { Shadow: Instance, Blur: number?, Offset: Vector2?, Spread: number? } },
	FlashAt: number,
	FlashOk: boolean,
	ScreenX: number,
	ScreenY: number,
	Visible: boolean,
	Look: string, -- the last applied look (only changes touch the CanvasGroup's content)
	Size: Vector2, -- the last applied group size (px)
	-- (2026-10-11) crowded pins: the ground point (screen px), the eased foot offset from it (toward PinSpread's slot),
	-- the leader line and the dot on the ground point (none for YOU)
	GroundX: number,
	GroundY: number,
	Spread: Vector2,
	Leader: Frame?,
	LeaderStroke: UIStroke?,
	GroundDot: Frame?,
	GroundStroke: UIStroke?,
	-- (2026-10-16) the InkShot motion (MarkerFx) and where its well was drawn last frame (the cursor locks onto it)
	Motion: MarkerFx.Motion,
	WellX: number,
	WellY: number,
	Landed: boolean, -- (2026-10-16) down on its spot: the cursor may grab it
}

-- (2026-10-16) one frame of the InkShot motion's timeline (MapView.Update -> updateMarkers)
type MotionFrame = {
	Now: number,
	Opened: boolean, -- the map opened this frame (every marker starts its entrance)
	Animated: boolean, -- the open has an entrance (it rose from closed)
	OpenAt: number,
	Closing: number?, -- seconds since the close started
	Stagger: number, -- seconds between two markers popping off
	Design: number, -- screen px per design px
	Presence: number, -- the overlay's open fade
	PickIndex: number?, -- the charging pick
	PickAt: number,
}

type PinVisual = {
	Index: number,
	Root: Frame,
	Badge: TextButton,
	BadgeStroke: UIStroke,
	Key: TextLabel,
	Name: TextLabel,
	Status: TextLabel,
	Stem: Frame,
	Dot: Frame,
	Scale: UIScale,
	FlashAt: number,
	FlashOk: boolean,
	ScreenX: number,
	ScreenY: number,
	Visible: boolean,
}

export type MapView = {
	Gui: ScreenGui,
	SetRaster: (self: MapView, content: GuiObject?) -> (),
	Update: (self: MapView, frame: ViewFrame) -> (),
	GetPinScreen: (self: MapView, index: number) -> (number, number, boolean),
	GetSelfScreen: (self: MapView) -> (number, number, boolean),
	Flash: (self: MapView, index: number, ok: boolean) -> (),
	Hide: (self: MapView) -> (),
	Destroy: (self: MapView) -> (),
	-- (2026-10-06) diorama mode: pins from clones of the designer's `marker` (nil: the classic pins)
	SetDiorama: (self: MapView, marker: GuiObject?) -> (),
	IsDiorama: (self: MapView) -> boolean,
	-- the grab point's height above a pin's ground point (px) while the diorama shows; nil = MapCursor's own
	GetGrabLift: (self: MapView) -> number?,
}

local MapView = {}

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
	new("UICorner", { CornerRadius = radius or UDim.new(1, 0), Parent = parent })
end

local function label(props: { [string]: any }): TextLabel
	local defaults: { [string]: any } = {
		BackgroundTransparency = 1,
		TextColor3 = WHITE,
		FontFace = BODY,
		TextScaled = false,
		TextStrokeTransparency = 1,
	}
	for key, value in props do
		defaults[key] = value
	end
	return new("TextLabel", defaults)
end

local function buildPin(parent: Instance, index: number, onActivated: (number) -> ()): PinVisual
	local root = new("Frame", {
		Name = if index == TargetPins.BaseIndex then "PinBase" else "Pin" .. index,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(0, 0),
		ZIndex = 20,
		Parent = parent,
	}) :: Frame
	local scale = new("UIScale", { Parent = root }) :: UIScale
	local dot = new("Frame", {
		Name = "Ground",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(10, 10),
		BackgroundColor3 = WHITE,
		ZIndex = 21,
		Parent = root,
	}) :: Frame
	corner(dot)
	new("UIStroke", { Color = INK, Thickness = 2, Parent = dot })
	local stem = new("Frame", {
		Name = "Stem",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(3, PlayerConfig.SuperJump.Map.PinAnchorLift - 18),
		Position = UDim2.fromOffset(0, -4),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		ZIndex = 21,
		Parent = root,
	}) :: Frame
	local badge = new("TextButton", {
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(0, -PlayerConfig.SuperJump.Map.PinAnchorLift),
		Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = GREY,
		AutoButtonColor = false,
		Text = if index == TargetPins.BaseIndex then "⌂" else tostring(index),
		FontFace = DISPLAY,
		TextSize = 24,
		TextColor3 = WHITE,
		ZIndex = 23,
		Parent = root,
	}) :: TextButton
	corner(badge)
	local badgeStroke = new("UIStroke", {
		Color = WHITE,
		Thickness = 3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = badge,
	}) :: UIStroke
	local key = label({
		Name = "Key",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, 2, 0, 2),
		Size = UDim2.fromOffset(18, 18),
		BackgroundTransparency = 0,
		BackgroundColor3 = WHITE,
		TextColor3 = INK,
		FontFace = DISPLAY,
		TextSize = 13,
		Text = tostring(index),
		ZIndex = 25,
		Parent = badge,
	})
	corner(key, UDim.new(0, 5))
	local name = label({
		Name = "Name",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -4),
		Size = UDim2.fromOffset(140, 20),
		FontFace = DISPLAY,
		TextSize = 17,
		TextStrokeTransparency = 0.35,
		TextStrokeColor3 = INK,
		ZIndex = 24,
		Parent = badge,
	})
	local status = label({
		Name = "Status",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 3),
		Size = UDim2.fromOffset(120, 18),
		FontFace = DISPLAY,
		TextSize = 15,
		TextStrokeTransparency = 0.35,
		TextStrokeColor3 = INK,
		ZIndex = 24,
		Parent = badge,
	})
	badge.Activated:Connect(function()
		onActivated(index)
	end)
	return {
		Index = index,
		Root = root,
		Badge = badge,
		BadgeStroke = badgeStroke,
		Key = key,
		Name = name,
		Status = status,
		Stem = stem,
		Dot = dot,
		Scale = scale,
		FlashAt = -math.huge,
		FlashOk = true,
		ScreenX = 0,
		ScreenY = 0,
		Visible = false,
	}
end

--------------------------------------------------------------------------------------------------
-- (2026-10-06) Diorama markers: clones of the designer's teammate marker
--------------------------------------------------------------------------------------------------

-- A "^" chevron (two rounded white arms with an ink outline, the YOU arrow's shape) in `parent`; points up at
-- Rotation 0. `size` is a fraction of the parent.
local function chevron(parent: Instance, name: string, position: UDim2, size: number, rotation: number, zIndex: number): Frame
	local frame = new("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromScale(size, size),
		Rotation = rotation,
		BackgroundTransparency = 1,
		ZIndex = zIndex,
		Parent = parent,
	}) :: Frame
	new("UIAspectRatioConstraint", { AspectRatio = 1, Parent = frame })
	for _, side in { -1, 1 } do
		local arm = new("Frame", {
			Name = if side < 0 then "ArmLeft" else "ArmRight",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5 + side * 6 / 34, 3 / 34),
			Size = UDim2.fromScale(7 / 34, 26 / 34),
			Rotation = -side * 28,
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
			ZIndex = zIndex + 1,
			Parent = frame,
		})
		corner(arm, UDim.new(0.5, 0))
		local stroke = new("UIStroke", { Thickness = 2, Color = INK, Parent = arm })
		stroke:SetAttribute("BaseThickness", 2.5)
	end
	return frame
end

-- INKWAVE's base icon (land here): a down arrow into a flat ring, in the well.
local function homeIcon(well: Instance, zIndex: number)
	local ring = new("Frame", {
		Name = "HomeRing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.71),
		Size = UDim2.fromScale(0.6, 0.2),
		BackgroundTransparency = 1,
		ZIndex = zIndex,
		Parent = well,
	})
	corner(ring)
	local ringStroke = new("UIStroke", { Thickness = 3, Color = WHITE, Parent = ring })
	ringStroke:SetAttribute("BaseThickness", 4)
	local stem = new("Frame", {
		Name = "HomeStem",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.17),
		Size = UDim2.fromScale(0.085, 0.42),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		ZIndex = zIndex + 1,
		Parent = well,
	})
	corner(stem, UDim.new(0.5, 0))
	local stemStroke = new("UIStroke", { Thickness = 2, Color = INK, Parent = stem })
	stemStroke:SetAttribute("BaseThickness", 2.5)
	chevron(well, "HomeArrow", UDim2.fromScale(0.5, 0.5), 0.36, 180, zIndex + 1)
end

local nameWidths: { [string]: number } = {}

-- The Username box (design px) that fits `text` on one line at its authored size, at least the authored box.
local function nameWidth(text: string): number
	local cached = nameWidths[text]
	if cached ~= nil then
		return cached
	end
	local ok, bounds = pcall(TextService.GetTextSize, TextService, text, 100, LONG_NAME_FONT, Vector2.new(10000, 1000))
	local width = if ok then bounds.X * NAME_TEXT / 100 + 10 else NAME_MIN
	width = math.clamp(width, NAME_MIN, MARKER_SIZE.X * GROUP_WIDTH - 12)
	nameWidths[text] = width
	return width
end

local function buildMarker(parent: Instance, prototype: GuiObject, index: number, onActivated: ((number) -> ())?): Marker
	local group = new("CanvasGroup", {
		Name = if index == SELF_INDEX then "MarkerYou" elseif index == TargetPins.BaseIndex then "MarkerBase" else "Marker" .. index,
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(0, 0),
		Visible = false,
		ZIndex = 30,
		Parent = parent,
	}) :: CanvasGroup
	local scale = new("UIScale", { Parent = group }) :: UIScale
	local body = prototype:Clone()
	body.Name = "Body"
	body.AnchorPoint = Vector2.new(0.5, 0.5)
	body.Size = UDim2.fromScale(1 / GROUP_WIDTH, 1 / (1 + GROUP_HEAD))
	body.Position = UDim2.fromScale(0.5, 1 - 0.5 / (1 + GROUP_HEAD))
	body.Rotation = 0
	body.Visible = true
	body.Parent = group

	local well = body:FindFirstChild("Well")
	local wellStroke = if well ~= nil then well:FindFirstChildOfClass("UIStroke") else nil
	local avatarNode = body:FindFirstChild("Avatar", true)
	local avatar: ImageLabel? = if avatarNode ~= nil and avatarNode:IsA("ImageLabel") then avatarNode else nil
	local keycapNode = body:FindFirstChild("Keycap")
	local keycap: GuiObject? = if keycapNode ~= nil and keycapNode:IsA("GuiObject") then keycapNode else nil
	local keyNode = if keycap ~= nil then keycap:FindFirstChild("Key") else nil
	local usernameNode = body:FindFirstChild("Username")
	local status: TextLabel? = nil
	local arrow: GuiObject? = nil
	if well ~= nil and well:IsA("GuiObject") then
		if index == SELF_INDEX then
			arrow = chevron(well, "Arrow", UDim2.fromScale(0.5, 0.5), 0.62, 0, 6)
		elseif index == TargetPins.BaseIndex then
			homeIcon(well, 6)
		end
		if index ~= SELF_INDEX then
			local created = label({
				Name = "Status",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.72, 0.62),
				FontFace = DISPLAY,
				TextScaled = true,
				Text = "",
				ZIndex = 8,
				Parent = well,
			})
			local stroke = new("UIStroke", { Thickness = 3, Color = INK, Parent = created })
			stroke:SetAttribute("BaseThickness", 4)
			status = created
		end
	end
	if avatar ~= nil and (index == SELF_INDEX or index == TargetPins.BaseIndex) then
		avatar.Visible = false
	end
	if keycap ~= nil and index == SELF_INDEX then
		keycap.Visible = false
	end
	local tag = label({
		Name = "Tag",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, -0.01),
		Size = UDim2.fromScale(1.7, 0.13),
		FontFace = DISPLAY,
		TextScaled = true,
		Text = "ON RESPAWN",
		Visible = false,
		ZIndex = 9,
		Parent = body,
	})
	local tagStroke = new("UIStroke", { Thickness = 2, Color = INK, Parent = tag })
	tagStroke:SetAttribute("BaseThickness", 3)
	if onActivated ~= nil then
		local hit = new("TextButton", {
			Name = "Hit",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.42),
			Size = UDim2.fromScale(1, 0.84),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Selectable = false,
			Text = "",
			ZIndex = 30,
			Parent = body,
		}) :: TextButton
		-- (audit 2026-11-12, client_gameplay#32) the tap target never shrinks under 44 x 44 px (a phone's crowded map);
		-- at 1080p the marker is far bigger, so nothing changes there
		new("UISizeConstraint", { MinSize = Vector2.new(44, 44), Parent = hit })
		hit.Activated:Connect(function()
			onActivated(index)
		end)
	end

	-- (2026-10-11) the leader line and ground dot of a pin moved aside in a crowd (PinSpread), beside its group
	local leader: Frame? = nil
	local leaderStroke: UIStroke? = nil
	local groundDot: Frame? = nil
	local groundStroke: UIStroke? = nil
	if onActivated ~= nil then
		leader = new("Frame", {
			Name = group.Name .. "Leader",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 27,
			Parent = parent,
		})
		leaderStroke = new("UIStroke", { Thickness = 1.5, Color = INK, Parent = leader })
		local dot = new("Frame", {
			Name = group.Name .. "Ground",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 28,
			Parent = parent,
		})
		corner(dot)
		groundStroke = new("UIStroke", { Thickness = 2, Color = INK, Parent = dot })
		groundDot = dot
	end

	-- outlines and shadows are authored at 1920 x 1080 (the designer screens' Scaler attributes)
	local strokes: { { Stroke: UIStroke, Base: number, Boost: number } } = {}
	local shadows: { { Shadow: Instance, Blur: number?, Offset: Vector2?, Spread: number? } } = {}
	for _, node in body:GetDescendants() do
		if node:IsA("UIStroke") then
			local base = node:GetAttribute("BaseThickness")
			if type(base) == "number" then
				table.insert(strokes, { Stroke = node, Base = base, Boost = 1 })
			end
		elseif node.ClassName == "UIShadow" then
			local blur, offset, spread = node:GetAttribute("BaseBlur"), node:GetAttribute("BaseOffset"), node:GetAttribute("BaseSpread")
			table.insert(shadows, {
				Shadow = node,
				Blur = if type(blur) == "number" then blur else nil,
				Offset = if typeof(offset) == "Vector2" then offset else nil,
				Spread = if type(spread) == "number" then spread else nil,
			})
		end
	end
	local wellEntry = nil
	for _, entry in strokes do
		if entry.Stroke == wellStroke then
			wellEntry = entry
		end
	end
	return {
		Index = index,
		Group = group,
		Scale = scale,
		Body = body,
		WellStroke = wellStroke,
		WellStrokeColor = if wellStroke ~= nil then wellStroke.Color else INK,
		Avatar = avatar,
		AvatarHome = if avatar ~= nil then { Image = avatar.Image, Position = avatar.Position, Size = avatar.Size } else nil,
		Keycap = keycap,
		Key = if keyNode ~= nil and keyNode:IsA("TextLabel") then keyNode else nil,
		Username = if usernameNode ~= nil and usernameNode:IsA("TextLabel") then usernameNode else nil,
		Status = status,
		Arrow = arrow,
		Tag = tag,
		Strokes = strokes,
		WellEntry = wellEntry,
		Shadows = shadows,
		FlashAt = -math.huge,
		FlashOk = true,
		ScreenX = 0,
		ScreenY = 0,
		Visible = false,
		Look = "",
		Size = Vector2.zero,
		GroundX = 0,
		GroundY = 0,
		Spread = Vector2.zero,
		Leader = leader,
		LeaderStroke = leaderStroke,
		GroundDot = groundDot,
		GroundStroke = groundStroke,
		Motion = MarkerFx.attach(body, parent, group.Name, index, index == SELF_INDEX),
		WellX = 0,
		WellY = 0,
		Landed = true,
	}
end

-- Sizes a marker for `factor` (design px -> screen px): its group, outlines (x Boost) and shadows.
local function sizeMarker(marker: Marker, factor: number)
	local size = Vector2.new(MARKER_SIZE.X * GROUP_WIDTH, MARKER_SIZE.Y * (1 + GROUP_HEAD)) * factor
	if (size - marker.Size).Magnitude > 0.01 then
		marker.Size = size
		marker.Group.Size = UDim2.fromOffset(size.X, size.Y)
		for _, entry in marker.Shadows do
			local shadow: any = entry.Shadow
			if entry.Blur ~= nil then
				shadow.BlurRadius = UDim.new(0, math.round(entry.Blur * factor))
			end
			local offset = entry.Offset
			if offset ~= nil then
				shadow.Offset = UDim2.fromOffset(math.round(offset.X * factor), math.round(offset.Y * factor))
			end
			if entry.Spread ~= nil then
				local spread = math.round(entry.Spread * factor)
				shadow.Spread = UDim2.fromOffset(spread, spread)
			end
		end
	end
	for _, entry in marker.Strokes do
		local thickness = math.max(entry.Base * factor * entry.Boost, if entry.Base > 0 then 0.75 else 0)
		if math.abs(entry.Stroke.Thickness - thickness) > 1e-3 then
			entry.Stroke.Thickness = thickness
		end
	end
end

-- The turf panel's size on a `viewport` for a raster of `aspect` (width / height), before the open
-- animation's scale: as large as PANEL_MAX_WIDTH x PANEL_MAX_HEIGHT of the screen allows.
function MapView.panelSize(viewport: Vector2, aspect: number): Vector2
	local maxWidth, maxHeight = viewport.X * PANEL_MAX_WIDTH, viewport.Y * PANEL_MAX_HEIGHT
	local width = math.min(maxWidth, maxHeight * aspect)
	return Vector2.new(width, width / aspect)
end

-- The panel's top edge (screen y) at full size: it is centred PANEL_CENTER_Y down the screen.
function MapView.panelTop(viewport: Vector2, aspect: number): number
	return viewport.Y * PANEL_CENTER_Y - MapView.panelSize(viewport, aspect).Y / 2
end

-- A box in [left, right] x [top, bottom]: as wide as allowed (at most HINT_MAX_WIDTH x scale) and centred,
-- bottom-aligned, at most HINT_LINES lines tall; an empty range collapses to a point (never turns inside out).
local function hintBox(left: number, right: number, top: number, bottom: number, scale: number): Rect
	if right < left then
		local middle = (left + right) / 2
		left, right = middle, middle
	end
	local width = math.min(right - left, HINT_MAX_WIDTH * scale)
	local centre = (left + right) / 2
	local boxTop = math.max(top, bottom - HINT_LINE * HINT_LINES * scale)
	return Rect.new(centre - width / 2, math.min(boxTop, bottom), centre + width / 2, bottom)
end

--[[
	(Chat 41) The key hint's box while the designer StageMapScreen frames the map (`chrome` = its StageTitle and
	PlayerList rects, screen pixels), always above the panel (`panelTop`, HINT_GAP clear of it):
	  * beside: centred in the band between the title and the list, from HINT_TOP of the screen down;
	  * below: when that band is narrower than HINT_MIN_WIDTH (a portrait phone, a touch screen where the title
	    moved right of the touch MAP column), the band under both, from the title's left edge (whatever is left
	    of it stays clear) to the screen's right edge, if one line fits there.
	At most HINT_MAX_WIDTH wide and HINT_LINES lines tall, bottom-aligned. Sizes in pixels x `scale`
	(MapCursor.pixelScale). Pure.
]]
function MapView.hintRect(viewport: Vector2, panelTop: number, chrome: HintChrome, scale: number): Rect
	local gap = HINT_GAP * scale
	local bottom = panelTop - gap
	local left = math.max(chrome.Title.Max.X + gap, gap)
	local right = math.min(chrome.List.Min.X - gap, viewport.X - gap)
	if right - left >= HINT_MIN_WIDTH * scale then
		return hintBox(left, right, viewport.Y * HINT_TOP, bottom, scale)
	end
	local belowTop = math.max(chrome.Title.Max.Y, chrome.List.Max.Y) + gap
	if bottom - belowTop >= HINT_LINE * scale then
		return hintBox(math.max(chrome.Title.Min.X, gap), viewport.X - gap, belowTop, bottom, scale)
	end
	return hintBox(left, right, viewport.Y * HINT_TOP, bottom, scale)
end

-- (2026-10-11) The diorama markers' size factor for `count` pins on the map: 1 up to CROWD_FROM pins, down to CROWD_MIN
-- at CROWD_FULL and more (10 v 10: 9 teammates + the base). Pure.
function MapView.crowdScale(count: number): number
	local t = math.clamp((count - CROWD_FROM) / (CROWD_FULL - CROWD_FROM), 0, 1)
	return 1 - (1 - CROWD_MIN) * t
end

--[[
	`onPinActivated(index)` fires when a pin is clicked or tapped (index: a teammate's 1, 2, 3 ..., the base's 0).
]]
function MapView.new(parent: Instance, onPinActivated: (number) -> ()): MapView
	local gui = new("ScreenGui", {
		Name = "InkTacticalMap",
		DisplayOrder = DISPLAY_ORDER,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
		Parent = parent,
	}) :: ScreenGui
	local backdrop = new("Frame", {
		Name = "Backdrop",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(8, 10, 18),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = gui,
	}) :: Frame
	local function band(name: string, anchorY: number, height: number, rotation: number): Frame
		local frame = new("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0, anchorY),
			Position = UDim2.fromScale(0, anchorY),
			Size = UDim2.fromScale(1, height),
			BackgroundColor3 = Color3.fromRGB(8, 10, 18),
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = gui,
		}) :: Frame
		new("UIGradient", {
			Rotation = rotation,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
			Parent = frame,
		})
		return frame
	end
	local topBand = band("TiltTop", 0, 0.28, 90)
	local bottomBand = band("TiltBottom", 1, 0.22, -90)

	local panel = new("Frame", {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = INK,
		BackgroundTransparency = 0.2,
		ClipsDescendants = true,
		ZIndex = 5,
		Parent = gui,
	}) :: Frame
	corner(panel, UDim.new(0, 18))
	local panelStroke = new("UIStroke", { Color = WHITE, Thickness = 4, Parent = panel }) :: UIStroke
	local panelScale = new("UIScale", { Parent = panel }) :: UIScale
	local rasterHolder = new("Frame", {
		Name = "Turf",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Parent = panel,
	}) :: Frame
	local marksLayer = new("Frame", {
		Name = "Marks",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = panel,
	}) :: Frame
	local overlay = new("Frame", {
		Name = "Overlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 15,
		Parent = gui,
	}) :: Frame

	-- spawn pad discs and landing marks (panel space)
	local padDiscs: { Frame } = {}
	for i = 1, 4 do
		local disc = new("Frame", {
			Name = "Pad" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 0.45,
			Visible = false,
			ZIndex = 11,
			Parent = marksLayer,
		}) :: Frame
		corner(disc)
		table.insert(padDiscs, disc)
	end
	local markRings: { Frame } = {}
	for i = 1, MAX_MARKS do
		local ring = new("Frame", {
			Name = "Mark" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 12,
			Parent = marksLayer,
		}) :: Frame
		corner(ring)
		new("UIStroke", { Thickness = 3, Color = WHITE, Parent = ring })
		table.insert(markRings, ring)
	end

	-- preview arc (screen space)
	local arcDots: { Frame } = {}
	for i = 1, ARC_DOTS do
		local dot = new("Frame", {
			Name = "Arc" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(7, 7),
			BackgroundColor3 = WHITE,
			Visible = false,
			ZIndex = 16,
			Parent = overlay,
		}) :: Frame
		corner(dot)
		new("UIStroke", { Thickness = 2, Color = INK, Transparency = 0.2, Parent = dot })
		table.insert(arcDots, dot)
	end

	-- pins (screen space); (2026-10-11) built on demand, one per pin index (every teammate has one)
	local pins: { [number]: PinVisual } = {}
	local function ensurePin(index: number): PinVisual
		local existing = pins[index]
		if existing ~= nil then
			return existing
		end
		local built = buildPin(overlay, index, onPinActivated)
		pins[index] = built
		return built
	end
	local selfRoot = new("Frame", {
		Name = "You",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(0, 0),
		ZIndex = 26,
		Parent = overlay,
	}) :: Frame
	local selfScale = new("UIScale", { Parent = selfRoot }) :: UIScale
	local selfArrow = new("Frame", {
		Name = "Arrow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(34, 34),
		BackgroundTransparency = 1,
		ZIndex = 27,
		Parent = selfRoot,
	}) :: Frame
	for _, side in { -1, 1 } do
		local arm = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, side * 6, 0, 3),
			Size = UDim2.fromOffset(7, 26),
			Rotation = -side * 28, -- "/\": the arrow points up at Rotation 0
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
			ZIndex = 28,
			Parent = selfArrow,
		})
		corner(arm, UDim.new(0, 3))
		new("UIStroke", { Thickness = 2, Color = INK, Parent = arm })
	end
	local selfName = label({
		Name = "Label",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(0, 18),
		Size = UDim2.fromOffset(60, 18),
		FontFace = DISPLAY,
		TextSize = 15,
		Text = "YOU",
		TextStrokeTransparency = 0.35,
		TextStrokeColor3 = INK,
		ZIndex = 27,
		Parent = selfRoot,
	})

	local cursor = new("Frame", {
		Name = "Cursor",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(28, 28),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 40,
		Parent = gui,
	}) :: Frame
	corner(cursor)
	local cursorStroke = new("UIStroke", { Thickness = 3, Color = WHITE, Parent = cursor }) :: UIStroke
	-- (2026-10-16) the InkShot motion's ring cursor, ink arc, ground ring and toast (diorama only)
	local inkCursor = MarkerFx.Cursor.new(gui)
	local inkArc = MarkerFx.Arc.new(overlay)
	local groundRing = MarkerFx.GroundRing.new(overlay)
	local toast = MarkerFx.Toast.new(overlay)
	local function hideInk()
		inkCursor:Hide()
		inkArc:Hide()
		groundRing:Hide()
		toast:Hide()
	end

	local kicker = label({
		Name = "Kicker",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 18),
		Size = UDim2.fromOffset(300, 18),
		TextSize = 16,
		Text = "STAGE MAP",
		TextTransparency = 0.2,
		ZIndex = 30,
		Parent = gui,
	})
	local title = label({
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 36),
		Size = UDim2.fromOffset(600, 40),
		FontFace = DISPLAY,
		TextSize = 34,
		Text = "",
		TextStrokeTransparency = 0.4,
		TextStrokeColor3 = INK,
		ZIndex = 30,
		Parent = gui,
	})
	local hint = label({
		Name = "Hint",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18),
		Size = UDim2.new(0.9, 0, 0, 24),
		TextSize = HINT_TEXT,
		Text = "",
		TextStrokeTransparency = 0.5,
		TextStrokeColor3 = INK,
		ZIndex = 30,
		Parent = gui,
	})
	-- (Chat 41) above the panel (HintChrome): wrapped and scaled into its box
	local hintSize = new("UITextSizeConstraint", { MaxTextSize = HINT_TEXT, MinTextSize = HINT_MIN_TEXT, Parent = hint }) :: UITextSizeConstraint
	local hintBanded: boolean? = nil

	local selfX, selfY, selfVisible = 0, 0, false

	-- preview arc from (fromX, fromY) to the hovered pin's ground point
	local function drawArc(frame: ViewFrame, scale: number, fromX: number, fromY: number, fromVisible: boolean, target: { ScreenX: number, ScreenY: number, Visible: boolean }?)
		local showArc = frame.ShowArc and target ~= nil and target.Visible and fromVisible
		for i, dot in arcDots do
			if not showArc or target == nil then
				dot.Visible = false
				continue
			end
			local tx, ty = target.ScreenX, target.ScreenY
			local cx, cy = MapCursor.arcControl(fromX, fromY, tx, ty, scale)
			local t = i / (ARC_DOTS + 1)
			local x, y = MapCursor.bezier(fromX, fromY, cx, cy, tx, ty, t)
			dot.Position = UDim2.fromOffset(x, y)
			dot.BackgroundColor3 = if i % 2 == 0 then frame.TeamColor else WHITE
			dot.Size = UDim2.fromOffset(7 * scale, 7 * scale)
			dot.Visible = true
		end
	end

	local function drawCursor(frame: ViewFrame, k: number, scale: number, overlayFade: number)
		local cursorPosition = frame.Cursor
		cursor.Visible = cursorPosition ~= nil and k > 0.3
		if cursorPosition ~= nil then
			cursor.Position = UDim2.fromOffset(cursorPosition.X, cursorPosition.Y)
			local snapped = frame.Hover ~= nil
			local size = (if snapped then 20 else 28) * scale
			cursor.Size = UDim2.fromOffset(size, size)
			cursorStroke.Color = if snapped then frame.TeamColor else WHITE
			cursorStroke.Transparency = 1 - overlayFade
		end
	end

	-- (2026-10-06) diorama mode: the designer's markers (SetDiorama) instead of the panel and its pins
	local markers: { [number]: Marker } = {}
	local youMarker: Marker? = nil
	local dioramaShown = false
	local markerFactor = 0
	-- (2026-10-11) the unparented copy of the designer's marker the pins are cloned from as they appear, PinSpread's
	-- slots last frame, and the clock of the last marker frame (easing toward the slots)
	local markerProto: GuiObject? = nil
	local spreadSlots: { [number]: Vector2 } = {}
	local lastMarkersAt = -math.huge
	-- (2026-10-16) the InkShot motion: its clock (ViewFrame.Clock, else os.clock()), the open's timeline (openAt
	-- -math.huge: no entrance; closeAt while K falls, from closeFrom), the charging pick, the arc's target, the last
	-- click, the toast, the X's hover, last frame's pins by index and whether they were respawn plans
	local clock, clockGiven = os.clock(), false
	local lastK, lastInkAt = 0, -math.huge
	local openAt, closeAt, closeFrom = -math.huge, nil :: number?, 1
	local livePick: { Index: number, At: number }? = nil
	local arcTarget: number? = nil
	local arcSince = -math.huge
	local pressAt = -math.huge
	local toastIndex: number?, toastAt, toastDead = nil, -math.huge, false
	local closeHover = 0
	local closeLookup: { At: number, Screen: Instance?, Button: GuiObject? } = { At = -math.huge, Screen = nil, Button = nil }
	local pinsByIndex: { [number]: Pin } = {}
	local planningNow = false
	local function inkMotion(): boolean
		return script:GetAttribute("Motion") ~= "Classic"
	end
	local function clockNow(): number
		return if clockGiven then clock else os.clock()
	end

	-- (2026-10-11) The marker of pin `index`, cloned from the designer's marker the first time the pin shows.
	local function ensureMarker(index: number): Marker?
		local existing = markers[index]
		if existing ~= nil then
			return existing
		end
		local proto = markerProto
		if proto == nil then
			return nil
		end
		local built = buildMarker(overlay, proto, index, onPinActivated)
		markers[index] = built
		return built
	end

	local function hideMarker(marker: Marker)
		marker.Group.Visible = false
		marker.Visible = false
		MarkerFx.hide(marker.Motion)
		local leader, dot = marker.Leader, marker.GroundDot
		if leader ~= nil then
			leader.Visible = false
		end
		if dot ~= nil then
			dot.Visible = false
		end
	end

	local function destroyMarker(marker: Marker)
		marker.Group:Destroy()
		MarkerFx.destroy(marker.Motion)
		local leader, dot = marker.Leader, marker.GroundDot
		if leader ~= nil then
			leader:Destroy()
		end
		if dot ~= nil then
			dot:Destroy()
		end
	end

	local function showDiorama(on: boolean)
		if on == dioramaShown then
			return
		end
		dioramaShown = on
		panel.Visible = not on
		hint.Visible = not on
		if on then
			kicker.Visible = false
			title.Visible = false
			selfRoot.Visible = false
			for _, visual in pins do
				visual.Root.Visible = false
				visual.Visible = false
			end
		else
			for _, marker in markers do
				hideMarker(marker)
			end
			if youMarker ~= nil then
				hideMarker(youMarker)
			end
			hideInk()
		end
	end

	local function applyLook(marker: Marker, name: string, keyText: string, avatarId: number, statusText: string, planned: boolean, pickable: boolean, hovered: boolean, team: Color3)
		local username = marker.Username
		if username ~= nil then
			username.Text = name
			username.Size = UDim2.new(nameWidth(name) / MARKER_SIZE.X, 0, username.Size.Y.Scale, username.Size.Y.Offset)
		end
		local keycap, key = marker.Keycap, marker.Key
		if keycap ~= nil and marker.Index ~= SELF_INDEX then
			keycap.Visible = keyText ~= ""
			if key ~= nil and keyText ~= "" then
				key.Text = keyText
			end
		end
		local avatar, home = marker.Avatar, marker.AvatarHome
		if avatar ~= nil and home ~= nil and marker.Index ~= TargetPins.BaseIndex and marker.Index ~= SELF_INDEX then
			if avatarId > 0 then
				avatar.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", avatarId)
				avatar.Position = UDim2.fromScale(0.5, 0.5)
				avatar.Size = UDim2.fromScale(1, 1)
			else
				avatar.Image = home.Image
				avatar.Position = home.Position
				avatar.Size = home.Size
			end
			avatar.ImageTransparency = if statusText ~= "" then 0.6 else 0
		end
		local status = marker.Status
		if status ~= nil then
			status.Text = statusText
			status.Visible = statusText ~= ""
		end
		local tag = marker.Tag
		if tag ~= nil then
			tag.Visible = planned
			tag.TextColor3 = team:Lerp(WHITE, 0.25)
		end
		local ringed = hovered or planned or marker.Index == SELF_INDEX
		local wellStroke = marker.WellStroke
		if wellStroke ~= nil then
			wellStroke.Color = if ringed then team else marker.WellStrokeColor
		end
		local wellEntry = marker.WellEntry
		if wellEntry ~= nil then
			wellEntry.Boost = if ringed then 1.8 else 1
		end
		marker.Group.GroupColor3 = if pickable then WHITE else GREY_TINT
	end

	-- Puts a marker's foot on the screen point (`x`, `y`). `size` scales it, `zIndex` overrides its depth order (nearer,
	-- i.e. lower on the screen, in front; the hovered one above all). (2026-10-11) The caller projects the ground point
	-- (and moves it aside in a crowd).
	-- (2026-10-16) `motion` given: the InkShot motion (MarkerFx) moves, scales and fades it. Returns its alpha.
	local function placeMarker(marker: Marker, x: number, y: number, pinFade: number, hovered: boolean, viewport: Vector2, now: number, size: number, zIndex: number?, motion: MarkerFx.StepInput?): number
		marker.ScreenX, marker.ScreenY = x, y
		marker.Visible = true
		marker.Group.Visible = true
		marker.Group.ZIndex = zIndex or (if hovered then 80 else 30 + math.clamp(math.floor(y / math.max(1, viewport.Y) * 40), 0, 40))
		if motion ~= nil then
			motion.FootX, motion.FootY, motion.ZIndex = x, y, marker.Group.ZIndex
			local pose = MarkerFx.step(marker.Motion, motion)
			marker.Group.Position = UDim2.fromOffset(pose.X, pose.Y)
			marker.Scale.Scale = pose.Scale
			marker.WellX, marker.WellY = pose.WellX, pose.WellY
			marker.Landed = now - marker.Motion.LandAt >= MOTION.FallTime * 0.7
			return pose.Alpha
		end
		MarkerFx.rest(marker.Motion) -- (2026-10-16) the classic motion: the authored parts, no InkShot pieces
		local flashAge = now - marker.FlashAt
		local flash = if flashAge < 0.3 then 1 - flashAge / 0.3 else 0
		local shake = if not marker.FlashOk and flash > 0 then math.sin(flashAge * 60) * 5 * flash * MapCursor.pixelScale(viewport.Y) else 0
		marker.Group.Position = UDim2.fromOffset(x + shake, y)
		marker.Scale.Scale = size * (0.6 + 0.4 * pinFade) * (if hovered then 1.12 else 1) * (1 + (if marker.FlashOk then 0.2 else 0) * flash)
		marker.Landed = true
		return pinFade
	end

	-- (2026-10-11) A marker PinSpread moved off its ground point: a thin line from its foot down to the point and a dot
	-- on the point (faded and greyed like the marker); hidden while it stands on the point.
	local function drawLeader(marker: Marker, pinFade: number, pickable: boolean)
		local leader, dot = marker.Leader, marker.GroundDot
		if leader == nil or dot == nil then
			return
		end
		local dx, dy = marker.ScreenX - marker.GroundX, marker.ScreenY - marker.GroundY
		local length = math.sqrt(dx * dx + dy * dy)
		if not marker.Visible or length < LEADER_MIN then
			leader.Visible = false
			dot.Visible = false
			return
		end
		local color = if pickable then WHITE else GREY_TINT
		local transparency = 1 - pinFade * (if pickable then 1 else 0.85)
		local width = math.max(2, LEADER_WIDTH * markerFactor)
		local size = math.max(6, LEADER_DOT * markerFactor)
		leader.Position = UDim2.fromOffset((marker.ScreenX + marker.GroundX) / 2, (marker.ScreenY + marker.GroundY) / 2)
		leader.Size = UDim2.fromOffset(length, width)
		leader.Rotation = math.deg(math.atan2(dy, dx))
		leader.BackgroundColor3 = color
		leader.BackgroundTransparency = transparency
		leader.Visible = true
		dot.Position = UDim2.fromOffset(marker.GroundX, marker.GroundY)
		dot.Size = UDim2.fromOffset(size, size)
		dot.BackgroundColor3 = color
		dot.BackgroundTransparency = transparency
		dot.Visible = true
		local leaderStroke, groundStroke = marker.LeaderStroke, marker.GroundStroke
		if leaderStroke ~= nil then
			leaderStroke.Transparency = transparency
		end
		if groundStroke ~= nil then
			groundStroke.Transparency = transparency
		end
	end

	-- (2026-10-16) `motion`: one frame of the InkShot motion (nil: the classic motion)
	local function updateMarkers(frame: ViewFrame, project: (Vector3) -> (number, number, boolean), pinFade: number, motion: MotionFrame?)
		local viewport = frame.Viewport
		-- (2026-10-11) a little smaller with many pins (10 v 10), so a crowd still fits
		markerFactor = math.min(viewport.X / DESIGN.X, viewport.Y / DESIGN.Y) * MARKER_SCALE * MapView.crowdScale(#frame.Pins)
		local now = clock
		local ease = 1 - math.exp(-SPREAD_RATE * math.clamp(now - lastMarkersAt, 0, 0.25))
		lastMarkersAt = now
		local shown: { [number]: Pin } = {}
		local order: { Pin } = {}
		local mates = 0
		for _, pin in frame.Pins do
			shown[pin.Index] = pin
			table.insert(order, pin)
			ensureMarker(pin.Index)
			if pin.Kind ~= "Spawn" then
				mates += 1
			end
		end
		pinsByIndex = shown
		-- (2026-10-11) each foot on its ground point, or beside it when markers placed before it (the base first, then by
		-- key) already stand there (PinSpread)
		table.sort(order, function(a: Pin, b: Pin): boolean
			return a.Index < b.Index
		end)
		local ground: { [number]: Vector2 } = {}
		local items: { PinSpread.Item } = {}
		for _, pin in order do
			local world = frame.PinWorld[pin.Index]
			-- (2026-10-16) the InkShot motion shows them for the whole open and close (the drop and pop-off fade them)
			if world == nil or (motion == nil and pinFade <= 0.01) then
				continue
			end
			local x, y, inFront = project(world)
			if not inFront then
				continue
			end
			ground[pin.Index] = Vector2.new(x, y)
			local label = if pin.Kind == "Spawn" then "Base" else pin.Label
			table.insert(items, {
				Key = pin.Index,
				X = x,
				Y = y,
				Width = math.max(BOX_WIDTH, nameWidth(label)) * markerFactor,
				Height = MARKER_SIZE.Y * markerFactor,
			})
		end
		local slots = PinSpread.place(items, spreadSlots, viewport, SPREAD_GAP * markerFactor)
		spreadSlots = slots
		for index, marker in markers do
			local pin = shown[index]
			local point = ground[index]
			if pin == nil or point == nil then
				hideMarker(marker)
				continue
			end
			local hovered = frame.Hover == index
			-- eased toward its slot; a marker coming into view starts on it
			local slot = slots[index] or Vector2.zero
			local wasVisible = marker.Visible
			marker.Spread = if marker.Visible then marker.Spread:Lerp(slot, ease) else slot
			marker.GroundX, marker.GroundY = point.X, point.Y
			local planned = frame.PlannedIndex == index
			local pickable = pin.Valid or planned
			local alpha = pinFade
			if motion ~= nil then
				-- (2026-10-16) the InkShot motion: the entrance on the open; a marker showing up later drops in then (back
				-- from a splat it pops instead); a respawn punches; while a pick charges the others keep their looks, dimmed
				local m = marker.Motion
				local dropOrder = MarkerMotion.dropOrder(index, mates)
				local scheduled = motion.OpenAt + MarkerMotion.landDelay(dropOrder)
				if motion.Opened then
					MarkerFx.restart(m, if motion.Animated then scheduled else -math.huge, now)
					m.Flood, m.Dim, m.WasAlive = 0, 0, nil
				elseif not wasVisible then
					MarkerFx.restart(m, if m.WasAlive == false and pin.Alive then -math.huge else math.max(now, scheduled), now)
				end
				if m.WasAlive == false and pin.Alive then
					m.PopAt = now
					MarkerFx.kick(m, MOTION.RespawnKick)
				end
				m.WasAlive = pin.Alive
				local picked = motion.PickIndex == index
				if motion.PickIndex ~= nil and pin.Alive and not pin.Jumping then
					pickable = true
				end
				local closing = motion.Closing
				alpha = placeMarker(marker, point.X + marker.Spread.X, point.Y + marker.Spread.Y, pinFade, hovered or picked, viewport, now, 1, nil, {
					Now = now,
					Index = index,
					Factor = markerFactor,
					Design = motion.Design,
					Size = 1,
					FootX = 0,
					FootY = 0,
					GroundX = point.X,
					GroundY = point.Y,
					Grab = MARKER_GRAB,
					ZIndex = 0,
					Hovered = hovered or picked,
					Dimmed = motion.PickIndex ~= nil and not picked,
					PickAge = if picked then now - motion.PickAt else nil,
					Alive = pin.Alive,
					InCombat = pin.InCombat == true,
					Base = pin.Kind == "Spawn",
					Team = frame.TeamColor,
					Closing = if closing ~= nil then closing - dropOrder * motion.Stagger else nil,
					YouAge = math.huge,
					Presence = motion.Presence,
				})
			else
				placeMarker(marker, point.X + marker.Spread.X, point.Y + marker.Spread.Y, pinFade, hovered, viewport, now, 1, nil)
			end
			local keyText = if frame.KeyText ~= nil then frame.KeyText[index] or "" else tostring(index)
			local avatarId = if frame.PinAvatar ~= nil then frame.PinAvatar[index] or 0 else 0
			local name = if pin.Kind == "Spawn" then "Base" else pin.Label
			local statusText = if planned then "" else pin.Status
			local look = string.format("%s|%s|%d|%s|%s|%s|%s|%s", name, keyText, avatarId, statusText, tostring(planned), tostring(pickable), tostring(hovered), tostring(frame.TeamColor))
			if look ~= marker.Look then
				marker.Look = look
				applyLook(marker, name, keyText, avatarId, statusText, planned, pickable, hovered, frame.TeamColor)
			end
			sizeMarker(marker, markerFactor)
			marker.Group.GroupTransparency = 1 - alpha * (if pickable then 1 else 0.85)
			drawLeader(marker, alpha, pickable)
		end
		local you = youMarker
		if you == nil then
			selfVisible = false
			return
		end
		local selfWorld = frame.SelfWorld
		local selfScreenX, selfScreenY, selfInFront = 0, 0, false
		if selfWorld ~= nil and (motion ~= nil or pinFade > 0.01) then
			selfScreenX, selfScreenY, selfInFront = project(selfWorld)
		end
		-- under the pins (they are the picks), a little smaller
		if selfInFront and selfWorld ~= nil then
			local selfAlpha = pinFade
			if motion ~= nil then
				-- (2026-10-16) M7: it pops in with the open, and off first when it closes
				if motion.Opened or not you.Visible then
					MarkerFx.restart(you.Motion, -math.huge, now)
				end
				selfAlpha = placeMarker(you, selfScreenX, selfScreenY, pinFade, false, viewport, now, SELF_SCALE, 29, {
					Now = now,
					Index = SELF_INDEX,
					Factor = markerFactor,
					Design = motion.Design,
					Size = SELF_SCALE,
					FootX = 0,
					FootY = 0,
					GroundX = selfScreenX,
					GroundY = selfScreenY,
					Grab = MARKER_GRAB,
					ZIndex = 29,
					Hovered = false,
					Dimmed = false,
					PickAge = nil,
					Alive = true,
					InCombat = false,
					Base = false,
					Team = frame.TeamColor,
					Closing = motion.Closing,
					YouAge = if motion.Animated then now - motion.OpenAt else math.huge,
					Presence = motion.Presence,
				})
			else
				placeMarker(you, selfScreenX, selfScreenY, pinFade, false, viewport, now, SELF_SCALE, 29)
			end
			-- its YOU label steps aside while a pin stands about where you are (at the base after a respawn)
			local nearest = math.huge
			for _, other in markers do
				if other.Visible then
					nearest = math.min(nearest, math.sqrt((other.ScreenX - you.ScreenX) ^ 2 + (other.ScreenY - you.ScreenY) ^ 2))
				end
			end
			local crowded = nearest < MARKER_SIZE.X * markerFactor * 0.75
			local look = "YOU|" .. tostring(frame.TeamColor) .. "|" .. tostring(crowded)
			if look ~= you.Look then
				you.Look = look
				applyLook(you, "YOU", "", 0, "", false, true, false, frame.TeamColor)
				if you.Username ~= nil then
					you.Username.Visible = not crowded
				end
			end
			sizeMarker(you, markerFactor)
			you.Group.GroupTransparency = 1 - selfAlpha
			-- the facing arrow: the screen direction of a point 12 studs ahead (INKWAVE: 3 m)
			local facing = frame.SelfFacing
			local arrow = you.Arrow
			if facing ~= nil and arrow ~= nil then
				local ax, ay, ahead = project(selfWorld + Vector3.new(facing.X, 0, facing.Z) * 12)
				if ahead and (ax - you.ScreenX) ^ 2 + (ay - you.ScreenY) ^ 2 > 1e-4 then
					local rotation = math.deg(math.atan2(ax - you.ScreenX, -(ay - you.ScreenY)))
					if math.abs(rotation - arrow.Rotation) > 0.5 then
						arrow.Rotation = rotation
					end
				end
			end
		else
			hideMarker(you)
		end
		selfX, selfY, selfVisible = you.ScreenX, you.ScreenY, you.Visible
	end

	-- (2026-10-16) The InkShot motion's timeline for this frame: it opened when K rose from closed (a first frame already
	-- half open or more has no entrance) or rose again while closing, it closes while K falls; a charging pick ends
	-- once the pins read pickable again (refused, cancelled, landed), when planning, or long after the charge.
	local function stepTimeline(frame: ViewFrame, k: number, previousK: number, overlayFade: number): MotionFrame
		local now = clock
		local opened = false
		local openTime = PlayerConfig.SuperJump.Map.OpenTime
		if previousK <= 0.002 then
			opened = true
			openAt = if k < 0.5 then now - k * openTime else -math.huge
			closeAt = nil
		elseif k < previousK - 1e-6 then
			if closeAt == nil then
				closeAt, closeFrom = now, previousK
			end
		elseif k > previousK + 1e-6 and closeAt ~= nil then
			opened = true
			openAt = now - k * openTime
			closeAt = nil
		end
		if opened then
			livePick = nil
			toastIndex = nil
			arcTarget = nil
		end
		local pick = livePick
		if pick ~= nil then
			local age = now - pick.At
			local free = false
			if age > PICK_GRACE then
				for _, pin in frame.Pins do
					if pin.Valid then
						free = true
						break
					end
				end
			end
			if free or frame.Planning or age > MarkerMotion.ChargeTime + PICK_TIMEOUT or markers[pick.Index] == nil then
				livePick = nil
			end
		end
		planningNow = frame.Planning
		local viewport = frame.Viewport
		local closing = closeAt
		local current = livePick
		return {
			Now = now,
			Opened = opened,
			Animated = openAt > -math.huge,
			OpenAt = openAt,
			Closing = if closing ~= nil then now - closing else nil,
			Stagger = MarkerMotion.closeStagger(#frame.Pins + 1, PlayerConfig.SuperJump.Map.CloseTime * closeFrom),
			Design = math.min(viewport.X / DESIGN.X, viewport.Y / DESIGN.Y),
			Presence = overlayFade,
			PickIndex = if current ~= nil then current.Index else nil,
			PickAt = if current ~= nil then current.At else 0,
		}
	end

	-- (2026-10-16) A8: the StageMapScreen's X (Screen.Close, the InkShot template) on this gui's pixels, if it shows.
	local function closeTarget(now: number): (Vector2?, number)
		local cached = closeLookup.Button
		if now - closeLookup.At > 1 or (cached ~= nil and cached.Parent == nil) then
			closeLookup.At = now
			local holder = gui.Parent
			local screen = if holder ~= nil then holder:FindFirstChild("StageMapScreen") else nil
			local inner = if screen ~= nil then screen:FindFirstChild("Screen") else nil
			local button = if inner ~= nil then inner:FindFirstChild("Close") else nil
			closeLookup.Screen = screen
			closeLookup.Button = if button ~= nil and button:IsA("GuiObject") then button else nil
		end
		local button, screen = closeLookup.Button, closeLookup.Screen
		if button == nil or not button.Visible or (screen ~= nil and screen:IsA("LayerCollector") and not screen.Enabled) then
			return nil, 0
		end
		local size = button.AbsoluteSize
		if size.X < 1 or size.Y < 1 then
			return nil, 0
		end
		return button.AbsolutePosition + size / 2 - overlay.AbsolutePosition, math.min(size.X, size.Y) / 2
	end

	-- (2026-10-16) The InkShot motion's arc (A3), ground ring (M9), ring cursor (A8) and toast (M13).
	local function drawInk(frame: ViewFrame, k: number, overlayFade: number, motion: MotionFrame)
		local now, design = motion.Now, motion.Design
		local dt = math.clamp(now - lastInkAt, 0, 0.1)
		lastInkAt = now
		cursor.Visible = false
		for _, dot in arcDots do
			dot.Visible = false
		end
		-- the arc: from YOU to the charging pick or the hovered pickable pin (none while planning or closing)
		local current = livePick
		local target = if current ~= nil then current.Index elseif frame.ShowArc then frame.Hover else nil
		if target ~= arcTarget then
			arcTarget, arcSince = target, now
		end
		local goal = if target ~= nil then markers[target] else nil
		local goalPin = if target ~= nil then pinsByIndex[target] else nil
		if goal ~= nil and goal.Visible and selfVisible and motion.Closing == nil and not frame.Planning then
			local pickAge = if current ~= nil then now - current.At else nil
			inkArc:Draw({
				Now = now,
				Design = design,
				FromX = selfX,
				FromY = selfY,
				ToX = goal.GroundX,
				ToY = goal.GroundY,
				Drawn = MarkerMotion.arcIn(now - arcSince),
				Pick = if pickAge ~= nil then MarkerMotion.pickProgress(pickAge) else 0,
				PickAge = pickAge,
				Color = if goalPin ~= nil and goalPin.InCombat == true and goalPin.Alive then COMBAT_RED else frame.TeamColor,
				Alpha = overlayFade,
			})
		else
			inkArc:Hide()
		end
		-- the ground ring under the most hovered marker
		local ringed: Marker? = nil
		for _, marker in markers do
			if marker.Visible and marker.Motion.Hover > 0.01 and (ringed == nil or marker.Motion.Hover > ringed.Motion.Hover) then
				ringed = marker
			end
		end
		if ringed ~= nil then
			groundRing:Draw(now, ringed.GroundX, ringed.GroundY, ringed.Motion.Hover * overlayFade, markerFactor, frame.TeamColor)
		else
			groundRing:Hide()
		end
		-- the ring cursor: locks onto the hovered marker's well, or the X
		local pointer = frame.Cursor
		if pointer ~= nil and k > 0.3 then
			local hovered = if frame.Hover ~= nil then markers[frame.Hover] else nil
			local lock = if hovered ~= nil and hovered.Visible then hovered.Motion.Hover else 0
			local lockX = if hovered ~= nil then hovered.WellX else pointer.X
			local lockY = if hovered ~= nil then hovered.WellY else pointer.Y
			local closeCentre, closeRadius = closeTarget(now)
			local onX = closeCentre ~= nil and frame.Hover == nil and (pointer - closeCentre).Magnitude < closeRadius * MOTION.CloseReach
			closeHover = MarkerMotion.stepEase(closeHover, if onX then 1 else 0, MOTION.HoverIn, MOTION.HoverOut, dt)
			local onClose = false
			if closeCentre ~= nil and closeHover > lock then
				lock, lockX, lockY, onClose = closeHover, closeCentre.X, closeCentre.Y, true
			end
			inkCursor:Draw({
				Now = now,
				Design = design,
				X = pointer.X,
				Y = pointer.Y,
				Lock = lock,
				LockX = lockX,
				LockY = lockY,
				OnClose = onClose,
				PressAge = now - pressAt,
				Color = frame.TeamColor,
				Alpha = overlayFade,
			})
		else
			closeHover = 0
			inkCursor:Hide()
		end
		-- the toast over a refused marker (it follows the countdown; "Back in!" once that teammate is back)
		local toasted = toastIndex
		if toasted ~= nil then
			local marker = markers[toasted]
			local pin = pinsByIndex[toasted]
			local age = now - toastAt
			local text = if pin ~= nil then MarkerMotion.toastText(pin.Alive, pin.Jumping, pin.Status) else nil
			if text == nil and toastDead and pin ~= nil and pin.Alive then
				text = "Back in!"
			end
			if marker == nil or not marker.Visible or text == nil or age >= MOTION.ToastTime or motion.Closing ~= nil then
				toastIndex = nil
				toast:Hide()
			else
				toast:Draw(text, marker.ScreenX, marker.ScreenY - MOTION.ToastLift * markerFactor, age, design)
			end
		else
			toast:Hide()
		end
	end

	local view: MapView
	view = {
		Gui = gui,
		SetRaster = function(_self: MapView, content: GuiObject?)
			for _, child in rasterHolder:GetChildren() do
				child.Parent = nil
			end
			if content ~= nil then
				content.Size = UDim2.fromScale(1, 1)
				content.Position = UDim2.fromScale(0, 0)
				content.ZIndex = 7
				content.Parent = rasterHolder
			end
		end,

		Update = function(_self: MapView, frame: ViewFrame)
			local k = frame.K
			-- (2026-10-16) the InkShot motion's clock, and K last frame (its open / close timeline)
			local previousK = lastK
			lastK = k
			clockGiven = frame.Clock ~= nil
			clock = frame.Clock or os.clock()
			gui.Enabled = k > 0.002
			if not gui.Enabled then
				return
			end
			local eased = MapCursor.ease(k)
			local overlayFade, pinFade = MapCursor.fades(k)
			local viewport = frame.Viewport
			local scale = MapCursor.pixelScale(viewport.Y)
			local projection = frame.Projection

			-- (2026-10-06) diorama: the rendered stage is the map; markers through its camera
			local project = frame.Project
			showDiorama(project ~= nil and markerProto ~= nil)
			if dioramaShown and project ~= nil then
				backdrop.BackgroundTransparency = 1
				topBand.BackgroundTransparency = 1 - overlayFade
				bottomBand.BackgroundTransparency = 1 - overlayFade
				-- (2026-10-16) the InkShot motion (attribute Motion = "Classic": the 2026-10-11 motion)
				if inkMotion() then
					local motion = stepTimeline(frame, k, previousK, overlayFade)
					updateMarkers(frame, project, pinFade, motion)
					drawInk(frame, k, overlayFade, motion)
					return
				end
				hideInk()
				updateMarkers(frame, project, pinFade, nil)
				-- (2026-10-11) the arc ends on the hovered pin's ground point (its marker may stand aside in a crowd)
				local hovered = frame.Hover
				local target = if hovered ~= nil then markers[hovered] else nil
				drawArc(frame, scale, selfX, selfY, selfVisible, if target ~= nil then { ScreenX = target.GroundX, ScreenY = target.GroundY, Visible = target.Visible } else nil)
				drawCursor(frame, k, scale, overlayFade)
				return
			end

			backdrop.BackgroundTransparency = 1 - 0.55 * overlayFade
			topBand.BackgroundTransparency = 1 - overlayFade
			bottomBand.BackgroundTransparency = 1 - overlayFade

			-- panel: fit the raster aspect inside the screen, eased in
			local aspect = projection.Width / projection.Height
			local fitted = MapView.panelSize(viewport, aspect)
			local panelWidth, panelHeight = fitted.X, fitted.Y
			panel.Size = UDim2.fromOffset(panelWidth, panelHeight)
			panel.Position = UDim2.fromOffset(viewport.X / 2, viewport.Y * PANEL_CENTER_Y)
			panelScale.Scale = 0.9 + 0.1 * eased
			panel.BackgroundTransparency = 1 - 0.8 * overlayFade
			panelStroke.Transparency = 1 - overlayFade
			for _, child in rasterHolder:GetChildren() do
				if child:IsA("ImageLabel") then
					child.ImageTransparency = 1 - overlayFade
				elseif child:IsA("Frame") then
					child.Visible = overlayFade > 0.05
				end
			end
			-- screen position of the (scaled) panel's top-left
			local shownWidth, shownHeight = panelWidth * panelScale.Scale, panelHeight * panelScale.Scale
			local originX = viewport.X / 2 - shownWidth / 2
			local originY = viewport.Y * PANEL_CENTER_Y - shownHeight / 2
			local function toScreen(world: Vector3): (number, number)
				local u, v = MapProjection.worldToUv(projection, world)
				return originX + u * shownWidth, originY + v * shownHeight
			end
			local pxPerStud = shownWidth / (projection.Width / projection.PixelsPerStud)

			-- spawn pads
			for i, disc in padDiscs do
				local pad = frame.Pads[i]
				if pad == nil then
					disc.Visible = false
					continue
				end
				local u, v = MapProjection.worldToUv(projection, pad.Position)
				local radius = PlayerConfig.SpawnBarrierRadius * PAD_DISC_FACTOR * (pxPerStud / panelScale.Scale)
				disc.Position = UDim2.fromScale(u, v)
				disc.Size = UDim2.fromOffset(radius * 2, radius * 2)
				disc.BackgroundColor3 = pad.Color
				disc.BackgroundTransparency = 1 - 0.55 * overlayFade
				disc.Visible = true
			end

			-- landing marks
			for i, ring in markRings do
				local mark = frame.Marks[i]
				if mark == nil then
					ring.Visible = false
					continue
				end
				local u, v = MapProjection.worldToUv(projection, mark.Position)
				local pulse = 0.5 + 0.5 * math.sin((frame.ServerNow - mark.StartTime) * 10)
				local radius = PlayerConfig.SuperJump.MarkerRadius * (pxPerStud / panelScale.Scale) * (0.8 + 0.4 * pulse)
				ring.Position = UDim2.fromScale(u, v)
				ring.Size = UDim2.fromOffset(radius * 2, radius * 2)
				local stroke = ring:FindFirstChildOfClass("UIStroke")
				if stroke ~= nil then
					stroke.Color = mark.Color
					stroke.Transparency = 1 - overlayFade
				end
				ring.Visible = true
			end

			-- self marker
			local selfWorld = frame.SelfWorld
			selfVisible = selfWorld ~= nil and pinFade > 0.01
			selfRoot.Visible = selfVisible
			if selfWorld ~= nil then
				selfX, selfY = toScreen(selfWorld)
				selfRoot.Position = UDim2.fromOffset(selfX, selfY)
				selfScale.Scale = scale * (0.6 + 0.4 * pinFade)
				local facing = frame.SelfFacing
				if facing ~= nil then
					selfArrow.Rotation = math.deg(MapProjection.directionAngle(projection, facing))
				end
				selfName.TextTransparency = 1 - pinFade
			end

			-- pins
			local shown: { [number]: Pin } = {}
			for _, pin in frame.Pins do
				shown[pin.Index] = pin
				ensurePin(pin.Index)
			end
			local now = os.clock()
			for index, visual in pins do
				local pin = shown[index]
				local world: Vector3? = frame.PinWorld[index]
				if pin == nil or not world or pinFade <= 0.01 then
					visual.Root.Visible = false
					visual.Visible = false
					continue
				end
				local x, y = toScreen(world :: Vector3)
				visual.ScreenX, visual.ScreenY = x, y
				visual.Visible = true
				visual.Root.Visible = true
				visual.Root.Position = UDim2.fromOffset(x, y)
				local hovered = frame.Hover == index
				local flashAge = now - visual.FlashAt
				local flash = if flashAge < 0.3 then 1 - flashAge / 0.3 else 0
				local shake = if not visual.FlashOk and flash > 0 then math.sin(flashAge * 60) * 5 * flash else 0
				visual.Badge.Position = UDim2.fromOffset(shake, -PlayerConfig.SuperJump.Map.PinAnchorLift)
				visual.Scale.Scale = scale * (0.6 + 0.4 * pinFade) * (if hovered then 1.18 else 1) * (1 + (if visual.FlashOk then 0.25 else 0) * flash)
				local planned = frame.PlannedIndex == index
				local color = if pin.Valid or planned then frame.TeamColor else GREY
				visual.Badge.BackgroundColor3 = color
				visual.Badge.BackgroundTransparency = if pin.Valid or planned then 0 else 0.25
				visual.BadgeStroke.Color = if hovered then WHITE else INK
				visual.BadgeStroke.Thickness = if hovered then 4 else 3
				-- (2026-10-11) the key cap from KeyText ("" hides it)
				local keyText = if frame.KeyText ~= nil then frame.KeyText[index] or "" else tostring(index)
				visual.Key.Text = keyText
				visual.Key.Visible = keyText ~= ""
				visual.Name.Text = string.upper(pin.Label)
				visual.Status.Text = if planned then "PLANNED" else pin.Status
				visual.Status.TextColor3 = if pin.Jumping then frame.TeamColor else WHITE
				visual.Dot.BackgroundColor3 = color
				visual.Stem.BackgroundTransparency = if pin.Alive then 0 else 0.5
				local textFade = 1 - pinFade
				visual.Badge.TextTransparency = textFade
				visual.Name.TextTransparency = textFade
				visual.Status.TextTransparency = textFade
				visual.Key.TextTransparency = textFade
			end

			-- preview arc from you to the hovered pin
			local hover = frame.Hover
			drawArc(frame, scale, selfX, selfY, selfVisible, if hover ~= nil then pins[hover] else nil)

			-- cursor
			drawCursor(frame, k, scale, overlayFade)

			local header = frame.ShowHeader ~= false
			kicker.Visible = header
			title.Visible = header
			kicker.TextTransparency = 1 - 0.8 * overlayFade
			title.Text = frame.Title
			title.TextTransparency = 1 - overlayFade
			hint.Text = frame.Hint
			hint.TextTransparency = 1 - overlayFade
			-- (Chat 41) above the panel between the designer chrome, or the classic bottom line
			local chrome = frame.HintChrome
			if chrome ~= nil then
				local box = MapView.hintRect(viewport, viewport.Y * PANEL_CENTER_Y - panelHeight / 2, chrome, scale)
				hint.AnchorPoint = Vector2.zero
				hint.Position = UDim2.fromOffset(box.Min.X, box.Min.Y)
				hint.Size = UDim2.fromOffset(box.Width, box.Height)
				hintSize.MaxTextSize = math.max(HINT_MIN_TEXT, math.floor(HINT_TEXT * scale + 0.5))
				if hintBanded ~= true then
					hintBanded = true
					hint.TextWrapped = true
					hint.TextScaled = true
					hint.TextYAlignment = Enum.TextYAlignment.Bottom
				end
			elseif hintBanded ~= false then
				hintBanded = false
				hint.AnchorPoint = Vector2.new(0.5, 1)
				hint.Position = UDim2.new(0.5, 0, 1, -18)
				hint.Size = UDim2.new(0.9, 0, 0, 24)
				hint.TextWrapped = false
				hint.TextScaled = false
				hint.TextYAlignment = Enum.TextYAlignment.Center
				hintSize.MaxTextSize = HINT_TEXT
			end
		end,

		GetPinScreen = function(_self: MapView, index: number): (number, number, boolean)
			if dioramaShown then
				-- (2026-10-16) a marker still dropping in can't be grabbed yet
				local marker = markers[index]
				if marker == nil then
					return 0, 0, false
				end
				return marker.ScreenX, marker.ScreenY, marker.Visible and marker.Landed
			end
			local visual = pins[index]
			if visual == nil then
				return 0, 0, false
			end
			return visual.ScreenX, visual.ScreenY, visual.Visible
		end,

		GetSelfScreen = function(_self: MapView): (number, number, boolean)
			return selfX, selfY, selfVisible
		end,

		Flash = function(_self: MapView, index: number, ok: boolean)
			local now = clockNow()
			local visual = pins[index]
			if visual ~= nil then
				visual.FlashAt = now
				visual.FlashOk = ok
			end
			local marker = markers[index]
			if marker ~= nil then
				marker.FlashAt = now
				marker.FlashOk = ok
				-- (2026-10-16) the InkShot motion: a pick charges (a respawn plan just squashes); a refusal shakes, flashes
				-- the key cap red and says why
				pressAt = now
				local m = marker.Motion
				if ok then
					if planningNow then
						MarkerFx.kick(m, MOTION.PlanKick)
					else
						livePick = { Index = index, At = now }
						MarkerFx.kick(m, MOTION.PickKick)
					end
				else
					m.ShakeAt = now
					local pin = pinsByIndex[index]
					if pin ~= nil and MarkerMotion.toastText(pin.Alive, pin.Jumping, pin.Status) ~= nil then
						toastIndex, toastAt, toastDead = index, now, not pin.Alive
					end
				end
			end
		end,

		Hide = function(_self: MapView)
			gui.Enabled = false
			lastK = 0 -- (2026-10-16) the next Update opens afresh
		end,

		Destroy = function(_self: MapView)
			gui:Destroy()
		end,

		SetDiorama = function(_self: MapView, marker: GuiObject?)
			showDiorama(false)
			for _, built in markers do
				destroyMarker(built)
			end
			table.clear(markers)
			table.clear(spreadSlots)
			if youMarker ~= nil then
				destroyMarker(youMarker)
				youMarker = nil
			end
			local oldProto = markerProto
			if oldProto ~= nil then
				oldProto:Destroy()
				markerProto = nil
			end
			if marker == nil then
				return
			end
			-- (2026-10-11) an unparented copy: each pin's marker is cloned from it when the pin first shows (ensureMarker)
			markerProto = marker:Clone()
			youMarker = buildMarker(overlay, marker, SELF_INDEX, nil)
		end,

		IsDiorama = function(_self: MapView): boolean
			return markerProto ~= nil
		end,

		GetGrabLift = function(_self: MapView): number?
			return if dioramaShown and markerFactor > 0 then MARKER_GRAB * markerFactor else nil
		end,
	}
	return view
end

return MapView
