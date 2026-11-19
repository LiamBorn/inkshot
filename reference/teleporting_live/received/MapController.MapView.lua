--!strict
--[[
	MapView — the TAB tactical map overlay (INKWAVE 53b9aa3 src/ui/diorama.js; Reference/INKWAVE_Systems
	.md §8.2-8.3), a flat top-down Roblox adaptation of INKWAVE's diorama: a dimmed backdrop over the
	still-running game view, the turf raster panel (own base at the bottom), spawn pad discs, landing
	marks, the Super Jump pins (teammates 1-3 with name and respawn countdown / "↑", BASE 4, YOU with a
	facing arrow; enemies are never shown), the map cursor, the ink preview arc, the stage name and
	device-aware key hints. Pins are GuiButtons so touch taps pick them (MobileController ignores
	processed touches). Presentation only: MapController computes everything and calls Update.
	(Chat 41) While the designer StageMapScreen frames the map (ViewFrame.HintChrome set), the key hint leaves
	the bottom line, where the match HUD's loadout / health bar (bottom-left on PC and gamepad, bottom
	centre on touch) and the touch buttons are: it sits just above the panel, in the free band between the
	designer's StageTitle and PlayerList (or under them when that band is narrow), wrapped and scaled to fit
	(MapView.hintRect, pure).
	Owner: Chat 13 (private helper of MapController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local JumpMarkers = require(script.Parent.JumpMarkers)
local MapCursor = require(script.Parent.MapCursor)
local MapProjection = require(script.Parent.MapProjection)
local TargetPins = require(script.Parent.TargetPins)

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
		Name = "Pin" .. index,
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

--[[
	`onPinActivated(index)` fires when a pin is clicked or tapped (index 1-4).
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

	-- pins (screen space)
	local pins: { [number]: PinVisual } = {}
	for index = 1, TargetPins.BaseIndex do
		pins[index] = buildPin(overlay, index, onPinActivated)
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
			gui.Enabled = k > 0.002
			if not gui.Enabled then
				return
			end
			local eased = MapCursor.ease(k)
			local overlayFade, pinFade = MapCursor.fades(k)
			local viewport = frame.Viewport
			local scale = MapCursor.pixelScale(viewport.Y)
			local projection = frame.Projection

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
				visual.Key.Text = tostring(index)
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
			local target = if hover ~= nil then pins[hover] else nil
			local showArc = frame.ShowArc and target ~= nil and target.Visible and selfVisible
			for i, dot in arcDots do
				if not showArc then
					dot.Visible = false
					continue
				end
				local tx, ty = (target :: PinVisual).ScreenX, (target :: PinVisual).ScreenY
				local cx, cy = MapCursor.arcControl(selfX, selfY, tx, ty, scale)
				local t = i / (ARC_DOTS + 1)
				local x, y = MapCursor.bezier(selfX, selfY, cx, cy, tx, ty, t)
				dot.Position = UDim2.fromOffset(x, y)
				dot.BackgroundColor3 = if i % 2 == 0 then frame.TeamColor else WHITE
				dot.Size = UDim2.fromOffset(7 * scale, 7 * scale)
				dot.Visible = true
			end

			-- cursor
			local cursorPosition = frame.Cursor
			cursor.Visible = cursorPosition ~= nil and k > 0.3
			if cursorPosition ~= nil then
				cursor.Position = UDim2.fromOffset(cursorPosition.X, cursorPosition.Y)
				local snapped = hover ~= nil
				local size = (if snapped then 20 else 28) * scale
				cursor.Size = UDim2.fromOffset(size, size)
				cursorStroke.Color = if snapped then frame.TeamColor else WHITE
				cursorStroke.Transparency = 1 - overlayFade
			end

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
			local visual = pins[index]
			if visual ~= nil then
				visual.FlashAt = os.clock()
				visual.FlashOk = ok
			end
		end,

		Hide = function(_self: MapView)
			gui.Enabled = false
		end,

		Destroy = function(_self: MapView)
			gui:Destroy()
		end,
	}
	return view
end

return MapView
