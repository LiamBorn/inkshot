--!strict
--[[
	StageMapScreen — the designer's screen while the Map action is held (M / TAB / View / the touch MAP button). The
	map itself, its pins and super-jump picking stay MapController's (Chat 13).

	(2026-10-06) The live template is Figma "Teleporting" (feature detected: Screen.MapName). MapController shows the
	stage itself from above (its diorama mode) and stands clones of this template's Marker1 on it as the pins; this
	screen adds:
	  MapName       the map's name in the authored tilted title, sized to the name from the authored text's left end
	                (a long name shrinks to TITLE_MAX)
	  Description   the mode's name, the same way
	  SuperJumpBar  how to use the map on this device, built from the designer's key caps and labels
	                (StageMapScreen.barSegments; the Map key as the HUD's map card shows it, GameplayScreen.mapKeyText):
	                  keyboard [1] [2] [3] Super Jump to a teammate [0] Base · Point + click a pin · [M] Release
	                  gamepad  [←] [↑] [→] Super Jump to a teammate [↓] Base · Right stick + [A] to pick · [VIEW] Release
	                  touch    Tap a teammate or Base to Super Jump · Tap MAP to close
	                (2026-10-11, user request: "if there is multiple bots like 10 vs 10 u should see them all") the map
	                pins every teammate: with four or more one key cap names the range, [1-9] (keys 1 to the count, at
	                most 9), and the base is on 0 (it was 4); the d-pad keeps teammates 1-3, the right stick picks the rest
	                splatted, the teammate keys plan the respawn's Super Jump (no Base); without teammates their part
	                drops out. The pill fits its content (a wider one shrinks to BAR_MAX) and moves up just clear of the
	                HUD's health bar / loadout where it would reach them (GameplayScreen:SetMapOpen hides the touch
	                loadout row, which sits under it there)
	  (2026-10-07) splatted, the death screen steps aside while the map is open (MatchHud) and Description counts
	  down to the respawn instead ("Respawn in 4")
	  Marker1-3, Weapons   hidden: the authored examples (the live pins are MapController's)
	  On touch the title and the description start right of MobileController's MAP / SETTINGS column (Chat 41).

	The previous design (Figma Group 311, Drafts.StageMapScreen_Group311) still binds as Chat 34 / 41 left it:
	  StageTitle   "STAGE MAP" + the map's name; (Chat 41) on touch it starts right of MobileController's MAP /
	               SETTINGS column (top-left; it covered the MAP button that closes the map) and shrinks where it
	               would reach MapController's turf panel (read from PlayerGui.InkTacticalMap.Panel)
	  PlayerList   rows of teammates (two per row; the viewer excluded), splatted ones dimmed with their
	               respawn seconds, in the team ink
	  Special      hidden (Chat 41): the designer put it at the bottom centre, where MapController's map panel
	               is, so it covered the map and the YOU pin; it only repeated the HUD's own special button
	               (GameplayHUDScreen Loadout.SpecialBtn, same state and key cap), which stays on screen
	               while the map is open (GameplayScreen:SetMapOpen keeps the loadout)
	  Emotes       hidden (the game has no emotes)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local TouchConfig = require(ReplicatedStorage.Shared.Config.TouchConfig)
local Catalog = require(script.Parent.Parent.Parent.Catalog)
local Layout = require(script.Parent.Parent.Parent.Layout)
local KeyHints = require(script.Parent.Parent.KeyHints)
local Store = require(script.Parent.Parent.Store)
local Ui = require(script.Parent.Parent.Ui)
local GameplayScreen = require(script.Parent.GameplayScreen)
-- (2026-10-16) the InkShot design's motion and version line
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)
local Players = game:GetService("Players")
local LocalizationService = game:GetService("LocalizationService")

type Store = Store.Store
type Device = KeyHints.Device

export type FrameInfo = { Now: number, ServerNow: number, Device: Device }

-- (2026-10-06) one piece of the key bar: a key cap or a label
export type Segment = { Kind: "Key" | "Label", Text: string }
-- a segment placed along the bar (design px: X = its centre from the bar's left, Width; Text width inside it)
export type Placed = { Kind: "Key" | "Label", Text: string, X: number, Width: number, TextWidth: number }

type Row = { Frame: GuiObject, A: GuiObject?, B: GuiObject? }

-- (2026-10-06) a one-line designer text sized to its text (MapName, Description), in design px
type Line = {
	Object: GuiObject,
	Aspect: UIAspectRatioConstraint?,
	Center: Vector2, -- authored centre
	Height: number, -- authored line height
	Rotation: number, -- degrees
	Left: number, -- the authored text's left end along the line, from the centre (negative)
	Text: string,
	Scale: number,
}

type Fields = {
	_gui: ScreenGui,
	_store: Store,
	_root: Instance,
	_mapName: GuiObject?,
	_rows: { Row },
	_device: Device?,
	_names: { string },
	_title: GuiObject?, -- (Chat 41)
	_titleHome: UDim2?,
	_titleKey: string,
	_titleShift: number,
	_titleScale: number,
	-- (2026-10-06) the Teleporting design
	_teleporting: boolean,
	_lines: { [string]: Line },
	_bar: GuiObject?,
	_barRow: GuiObject?,
	_barAspect: UIAspectRatioConstraint?,
	_barHome: UDim2?,
	_keyProto: GuiObject?,
	_labelProto: GuiObject?,
	_segments: { Instance },
	_barKey: string,
	_barText: string,
	_barWidth: number,
	_barScale: number,
	_barLift: number,
	_placeKey: string,
	-- (2026-10-16) the InkShot design: the X well (+ key badge, rim, drips), the version line, the entrance
	_close: GuiButton?,
	_closePose: UIScale?,
	_closeRim: Frame?,
	_closeDrips: { Frame },
	_badge: GuiObject?,
	_badgeKey: TextLabel?,
	_version: TextLabel?,
	_versionAt: number,
	_country: string?,
	_titlePose: UIScale?,
	_hover: number,
	_hovered: boolean,
	_pressAt: number,
	_openAt: number,
	_lastNow: number,
}

local StageMapScreen = {}
StageMapScreen.__index = StageMapScreen

export type StageMapScreen = typeof(setmetatable({} :: Fields, StageMapScreen))

local WHITE = Color3.new(1, 1, 1)
local DIM = Color3.fromRGB(128, 126, 140)
local TITLE_GAP = 14 -- (Chat 41) HUD design px between the touch MAP column and the stage title
local TITLE_PANEL_GAP = 10 -- (Chat 41) HUD design px between the touch stage title and the map panel
local TITLE_MIN_SCALE = 0.5
local TITLE_SCALE_NAME = "TouchFit" -- (Chat 41) the UIScale this screen puts on its title clone
local MAP_GUI_NAME = "InkTacticalMap" -- MapController's map (read only: its turf panel's laid-out box)
-- (2026-10-06) the Teleporting design, authored on 1920 x 1080
local DESIGN = Vector2.new(1920, 1080)
local TITLE_MAX = 660 -- design px: the widest map name line (longer names shrink)
local DESCRIPTION_MAX = 700
local LINE_PAD = 0.06 -- of the line height, around a fitted text
local BAR_HEIGHT = 100 -- design px
local BAR_PAD = 34 -- from the pill's ends to the first / last segment
local KEY_GAP = 22 -- between two key caps
local GAP = 18 -- between any other two segments
local KEY_MIN = 50 -- a key cap is at least square
local KEY_HEIGHT = 50
local KEY_PAD = 15 -- a key cap's text to its edges (both sides together)
local TEXT_HEIGHT = 40.4 -- the bar's text line (labels and key caps)
local BAR_MAX = 1240 -- design px: a wider bar shrinks
local BAR_HUD_GAP = 12 -- px between the key bar and the HUD's loadout / health bar under it
local PAD_ARROWS: { [string]: string } = { LEFT = "←", UP = "↑", RIGHT = "→", DOWN = "↓" }
-- (2026-10-11) teammates with a number key (InputConfig SuperJump1..SuperJump9; the base is SuperJump0), and from how
-- many keys on the bar shows them as one range cap ("1-9")
local KEYED_MATES = 9
local KEY_RANGE_FROM = 4
local TELEPORTING_HIDDEN = { "Marker1", "Marker2", "Marker3", "Weapons" }
local BAR_PROTOTYPES = { "Keys.Key1", "Keys.Key2", "Keys.Key3", "Keys.Key4", "Keys.KeyTab", "Keys.BaseLabel", "Keys.ReleaseLabel", "JumpLabel" }

--[[
	(Chat 41) The right edge (screen px) of MobileController's touch MAP / SETTINGS column on a screen of `screen`
	(the same placement as its TouchLayout: the compact minimap slot's x and width in the HUD's touch scale; the
	SETTINGS gear below MAP on landscape screens, beside it on portrait ones).
]]
function StageMapScreen.touchColumnRight(screen: Vector2): number
	local hudScale = Layout.computeScale(screen, true)
	local map, settings = TouchConfig.Map, TouchConfig.Settings
	local width = if screen.Y > screen.X
		then map.Size.X + settings.Gap + settings.Size
		else math.max(map.Size.X, settings.Size)
	return screen.X * map.Anchor.X + (map.Offset.X + width) * hudScale
end

-- (Chat 41) How far right the stage title moves on touch so it starts TITLE_GAP (HUD design px) right of the touch
-- column; 0 when its authored left edge `titleLeft` (px) already does.
function StageMapScreen.touchTitleShift(screen: Vector2, titleLeft: number): number
	local hudScale = Layout.computeScale(screen, true)
	return math.max(0, StageMapScreen.touchColumnRight(screen) + TITLE_GAP * hudScale - titleLeft)
end

--[[
	(Chat 41) The stage title's unscaled box on a screen of `screen`: its frame (Size and UIAspectRatioConstraint, as
	Roblox fits it) widened to its children's right / bottom edges (the map name runs past the frame; the
	designer placed them in Scale only).
]]
function StageMapScreen.titleExtent(title: GuiObject, screen: Vector2): Vector2
	local size = Vector2.new(
		title.Size.X.Scale * screen.X + title.Size.X.Offset,
		title.Size.Y.Scale * screen.Y + title.Size.Y.Offset
	)
	local aspect = title:FindFirstChildOfClass("UIAspectRatioConstraint")
	if aspect ~= nil and aspect.AspectRatio > 0 and size.Y > 0 then
		local ratio = aspect.AspectRatio
		size = if size.X / size.Y > ratio then Vector2.new(size.Y * ratio, size.Y) else Vector2.new(size.X, size.X / ratio)
	end
	local right, bottom = 1, 1
	for _, child in title:GetChildren() do
		if child:IsA("GuiObject") then
			right = math.max(right, child.Position.X.Scale + child.Size.X.Scale * (1 - child.AnchorPoint.X))
			bottom = math.max(bottom, child.Position.Y.Scale + child.Size.Y.Scale * (1 - child.AnchorPoint.Y))
		end
	end
	return Vector2.new(size.X * right, size.Y * bottom)
end

--[[
	(Chat 41) The touch stage title's scale (about its top-left corner): 1 when its box (`left`, `top`, `extent`)
	stays `gap` px clear of the map `panel`; else as large as keeps it left of the panel or above it, at least
	TITLE_MIN_SCALE. Pure.
]]
function StageMapScreen.touchTitleScale(left: number, top: number, extent: Vector2, panel: Rect?, gap: number): number
	if panel == nil or extent.X <= 0 or extent.Y <= 0 then
		return 1
	end
	if left + extent.X <= panel.Min.X - gap or top + extent.Y <= panel.Min.Y - gap or left >= panel.Max.X + gap then
		return 1
	end
	local byWidth = (panel.Min.X - gap - left) / extent.X
	local byHeight = (panel.Min.Y - gap - top) / extent.Y
	return math.clamp(math.max(byWidth, byHeight), TITLE_MIN_SCALE, 1)
end

-- (Chat 41) MapController's turf panel as laid out at full size (MapView writes offsets: centre + size), in
-- screen px; nil before it is.
local function mapPanel(gui: ScreenGui): Rect?
	local playerGui = gui.Parent
	local map = if playerGui ~= nil then playerGui:FindFirstChild(MAP_GUI_NAME) else nil
	local panel = if map ~= nil then map:FindFirstChild("Panel") else nil
	if panel == nil or not panel:IsA("GuiObject") then
		return nil
	end
	local size, position = panel.Size, panel.Position
	if size.X.Offset <= 0 or size.Y.Offset <= 0 then
		return nil
	end
	local min = Vector2.new(
		position.X.Offset - size.X.Offset * panel.AnchorPoint.X,
		position.Y.Offset - size.Y.Offset * panel.AnchorPoint.Y
	)
	return Rect.new(min, min + Vector2.new(size.X.Offset, size.Y.Offset))
end

--------------------------------------------------------------------------------------------------
-- (2026-10-06) The Teleporting design: title lines and the key bar
--------------------------------------------------------------------------------------------------

local widths: { [string]: Vector2 } = {}

-- The one-line width (design px) of `text` in the designer's font when its line is `height` design px tall (the
-- designer's FitLine labels fill their line: TextScaled, or the Scaler's BigText at 100 px).
function StageMapScreen.textWidth(text: string, height: number): number
	local bounds = widths[text]
	if bounds == nil then
		local ok, measured = pcall(TextService.GetTextSize, TextService, text, 100, Enum.Font.FredokaOne, Vector2.new(100000, 1000))
		bounds = if ok and measured.Y > 0 then measured else Vector2.new(#text * 55, 100)
		widths[text] = bounds
	end
	local measured = bounds :: Vector2
	return measured.X * height / measured.Y
end

-- The Map action's key cap as the HUD's map card shows it (GameplayScreen.mapKeyText: TAB on keyboard).
local function mapKey(device: Device): string
	local fn = (GameplayScreen :: any).mapKeyText
	if type(fn) == "function" then
		local ok, text = pcall(fn, device)
		if ok and type(text) == "string" and text ~= "" then
			return text
		end
	end
	return KeyHints.text("Map", device)
end

--[[
	The key bar's segments on `device` (pure apart from the key lookups through `keyOf(action)`): `planning` = the
	viewer is splatted (teammate picks plan the respawn's Super Jump; the base can't be planned), `mates` = how many
	teammate pins there are (0 drops the teammate keys).
]]
function StageMapScreen.barSegments(device: Device, planning: boolean, mates: number, keyOf: (action: string) -> string): { Segment }
	local list: { Segment } = {}
	local function key(text: string)
		table.insert(list, { Kind = "Key", Text = text })
	end
	local function text(value: string)
		table.insert(list, { Kind = "Label", Text = value })
	end
	local count = math.clamp(mates, 0, KEYED_MATES)
	if device == "Touch" then
		if planning then
			text(if count > 0 then "Tap a teammate: you Super Jump there after respawning" else "No teammate to Super Jump to")
		else
			text(if count > 0 then "Tap a teammate or Base to Super Jump" else "Tap Base to Super Jump")
		end
		text("·")
		text("Tap MAP to close")
		return list
	end
	-- "" when the device has no key for it ((2026-10-11) teammates 4-9 on a pad)
	local function jumpKey(index: number): string
		local value = keyOf("SuperJump" .. index)
		if device == "Gamepad" then
			value = PAD_ARROWS[string.upper(value)] or value
		end
		return value
	end
	-- (2026-10-11) the teammates this device picks with a key: keyboard 1..count (up to 9), the d-pad 1-3
	local keyed = 0
	for index = 1, count do
		if jumpKey(index) == "" then
			break
		end
		keyed = index
	end
	if count > 0 then
		if keyed >= KEY_RANGE_FROM then
			key(jumpKey(1) .. "-" .. jumpKey(keyed))
		else
			for index = 1, keyed do
				key(jumpKey(index))
			end
		end
		if planning then
			text("Plan your Super Jump for the respawn")
		else
			text(if count == 1 then "Super Jump to your teammate" else "Super Jump to a teammate")
		end
	end
	if not planning then
		local base = jumpKey(0) -- (2026-10-11) SuperJump0: key 0 / d-pad down (it was SuperJump4)
		key(if base ~= "" then base else "0")
		text("Base")
	end
	text("·")
	if device == "Gamepad" then
		local pick = keyOf("Jump")
		text("Right stick +")
		key(if pick ~= "" then pick else "A")
		text("to pick")
	else
		text("Point + click a pin")
	end
	text("·")
	local close = keyOf("Map")
	if close ~= "" then
		key(close)
	end
	text("Release")
	return list
end

--[[
	The segments placed along the bar, design px (`measure(text, height)` = a text's width): key caps at least
	KEY_MIN wide (their text + KEY_PAD), labels their text's width, KEY_GAP between two caps and GAP elsewhere,
	BAR_PAD at both ends. Returns the placed segments and the bar's width. Pure.
]]
function StageMapScreen.barLayout(segments: { Segment }, measure: (text: string, height: number) -> number): ({ Placed }, number)
	local placed: { Placed } = {}
	local x = BAR_PAD
	local previous: Segment? = nil
	for _, segment in segments do
		local textWidth = measure(segment.Text, TEXT_HEIGHT)
		local width = if segment.Kind == "Key" then math.max(KEY_MIN, textWidth + KEY_PAD) else textWidth
		if previous ~= nil then
			x += if previous.Kind == "Key" and segment.Kind == "Key" then KEY_GAP else GAP
		end
		table.insert(placed, { Kind = segment.Kind, Text = segment.Text, X = x + width / 2, Width = width, TextWidth = textWidth })
		x += width
		previous = segment
	end
	return placed, x + BAR_PAD
end

-- (2026-10-07) The description line while splatted: the seconds left to the respawn ("Respawning..." at 0).
function StageMapScreen.respawnLine(seconds: number): string
	local whole = math.ceil(seconds)
	return if whole > 0 then string.format("Respawn in %d", whole) else "Respawning..."
end

-- (2026-10-11, respawn grace) Once the countdown has ended (RESPAWN NOW is ready on the death screen behind the map):
-- the seconds left to the automatic respawn ("Respawning..." at 0).
function StageMapScreen.autoRespawnLine(seconds: number): string
	local whole = math.ceil(seconds)
	return if whole > 0 then string.format("Auto respawn in %d", whole) else "Respawning..."
end

--[[
	(2026-10-11, respawn grace) The splatted viewer's description line: counts to the ready time (RespawnReadyAt, the
	death screen's countdown), then to the automatic respawn (RespawnAt) when a grace follows; nil without a pending
	respawn.
]]
function StageMapScreen.splattedLine(respawnAt: number?, readyAt: number?, serverNow: number): string?
	if respawnAt == nil then
		return nil
	end
	if readyAt ~= nil and readyAt < respawnAt and serverNow >= readyAt then
		return StageMapScreen.autoRespawnLine(respawnAt - serverNow)
	end
	local target = if readyAt ~= nil and readyAt <= respawnAt then readyAt else respawnAt
	return StageMapScreen.respawnLine(target - serverNow)
end

-- What the bar's segments depend on (a change rebuilds them).
local function barKeyOf(device: Device, planning: boolean, mates: number, closeKey: string): string
	return string.format("%s|%s|%d|%s", device, tostring(planning), math.clamp(mates, 0, KEYED_MATES), closeKey)
end

-- The bar as text ("[1] [2] Super Jump to a teammate ..."), for Inspect.
function StageMapScreen.barText(segments: { Segment }): string
	local parts: { string } = {}
	for _, segment in segments do
		table.insert(parts, if segment.Kind == "Key" then "[" .. segment.Text .. "]" else segment.Text)
	end
	return table.concat(parts, " ")
end

local function readLine(object: GuiObject?): Line?
	if object == nil then
		return nil
	end
	local center = Vector2.new(object.Position.X.Scale * DESIGN.X, object.Position.Y.Scale * DESIGN.Y)
	local height = object.Size.Y.Scale * DESIGN.Y
	if height <= 0 then
		return nil
	end
	local authored = Ui.getText(object)
	return {
		Object = object,
		Aspect = object:FindFirstChildOfClass("UIAspectRatioConstraint"),
		Center = center,
		Height = height,
		Rotation = object.Rotation,
		Left = -StageMapScreen.textWidth(authored, height) / 2,
		Text = authored,
		Scale = 1,
	}
end

--[[
	Sizes a title line to `text`: the frame is the text's width (plus LINE_PAD) at the authored line height, at most
	`max` wide (then the line shrinks), and the text's left end stays where the authored text's left end was along
	the (tilted) line; `shift` px moves it right (touch).
]]
local function fitLine(line: Line, text: string, max: number, shift: number)
	local natural = StageMapScreen.textWidth(text, line.Height) + line.Height * LINE_PAD
	local scale = math.min(1, max / natural)
	local width, height = natural * scale, line.Height * scale
	local angle = math.rad(line.Rotation)
	local along = Vector2.new(math.cos(angle), math.sin(angle))
	local center = line.Center + along * (line.Left + width / 2)
	local object = line.Object
	object.Size = UDim2.fromScale(width / DESIGN.X, height / DESIGN.Y)
	object.Position = UDim2.new(center.X / DESIGN.X, shift, center.Y / DESIGN.Y, 0)
	local aspect = line.Aspect
	if aspect ~= nil then
		aspect.AspectRatio = width / height
	end
	line.Text = text
	line.Scale = scale
end

function StageMapScreen.new(gui: ScreenGui, store: Store): StageMapScreen
	local root = gui:FindFirstChild("Screen") or gui
	local title = Ui.gui(root, "StageTitle")
	local fields: Fields = {
		_gui = gui,
		_store = store,
		_root = root,
		_mapName = Ui.gui(root, "StageTitle.MapName"),
		_rows = {},
		_device = nil,
		_names = {},
		_title = title,
		_titleHome = if title ~= nil then title.Position else nil,
		_titleKey = "",
		_titleShift = 0,
		_titleScale = 1,
		_teleporting = Ui.gui(root, "MapName") ~= nil and title == nil,
		_lines = {},
		_bar = nil,
		_barRow = nil,
		_barAspect = nil,
		_barHome = nil,
		_keyProto = nil,
		_labelProto = nil,
		_segments = {},
		_barKey = "",
		_barText = "",
		_barWidth = 0,
		_barScale = 1,
		_barLift = 0,
		_placeKey = "",
		_close = nil,
		_closePose = nil,
		_closeRim = nil,
		_closeDrips = {},
		_badge = nil,
		_badgeKey = nil,
		_version = nil,
		_versionAt = -math.huge,
		_country = nil,
		_titlePose = nil,
		_hover = 0,
		_hovered = false,
		_pressAt = -math.huge,
		_openAt = 0,
		_lastNow = 0,
	}
	local self = setmetatable(fields, StageMapScreen)
	if self._teleporting then
		self:_bindTeleporting()
		return self
	end
	Ui.setText(Ui.find(root, "StageTitle.Heading"), "STAGE MAP")
	for index = 1, 4 do
		local frame = Ui.gui(root, "PlayerList.Row" .. index)
		if frame ~= nil then
			table.insert(self._rows, { Frame = frame, A = Ui.gui(frame, "TeamAName"), B = Ui.gui(frame, "TeamBName") })
		end
	end
	local emotes = Ui.gui(root, "Emotes")
	if emotes ~= nil then
		emotes.Visible = false
	end
	-- (Chat 41) the designer's Special sat over the map's bottom centre (the YOU pin) and repeated the HUD's
	-- special button, which stays visible with the map open: hidden
	local special = Ui.gui(root, "Special")
	if special ~= nil then
		special.Visible = false
	end
	return self
end

-- (2026-10-06) The Teleporting design: hide the authored examples, keep the bar's key cap and label as prototypes.
function StageMapScreen._bindTeleporting(self: StageMapScreen)
	local root = self._root
	for _, name in TELEPORTING_HIDDEN do
		local object = Ui.gui(root, name)
		if object ~= nil then
			object.Visible = false
		end
	end
	self._mapName = Ui.gui(root, "MapName")
	for name, object in { Title = Ui.gui(root, "MapName"), Description = Ui.gui(root, "Description") } do
		local line = readLine(object)
		if line ~= nil then
			self._lines[name] = line
		end
	end
	local bar = Ui.gui(root, "SuperJumpBar")
	if bar ~= nil then
		self._bar = bar
		self._barHome = bar.Position
		self._barRow = Ui.gui(bar, "Keys")
		self._barAspect = bar:FindFirstChildOfClass("UIAspectRatioConstraint")
		-- untouched copies kept outside the screen: its fade transitions write every transparency inside it while
		-- they run (and back when they end), so a bar rebuilt mid-fade would copy a faded-out key cap
		local keyProto = Ui.gui(bar, "Keys.Key1")
		local labelProto = Ui.gui(bar, "Keys.BaseLabel") or Ui.gui(bar, "JumpLabel")
		self._keyProto = if keyProto ~= nil then keyProto:Clone() else nil
		self._labelProto = if labelProto ~= nil then labelProto:Clone() else nil
		for _, path in BAR_PROTOTYPES do
			local object = Ui.gui(bar, path)
			if object ~= nil then
				object.Visible = false
			end
		end
	end
	-- the keyboard bar right away (the first open shows a full bar while the screen pops in)
	local closeKey = mapKey("KeyboardMouse")
	self._barKey = barKeyOf("KeyboardMouse", false, 3, closeKey)
	self:_layoutBar(StageMapScreen.barSegments("KeyboardMouse", false, 3, function(action: string): string
		return if action == "Map" then closeKey else KeyHints.text(action, "KeyboardMouse")
	end))
	self:_bindInkShot()
end

--[[
	(2026-10-16) The InkShot design (Figma Splatoon UI › InkShot › Teleporting 994:3551; reference/teleport_inkshot,
	PLAN.md + build/CHANGES.md): no key bar (the keys are on the markers), an X well that closes the map
	(MapController connects Screen.Close.Activated) with a key badge (M / VIEW; none on touch), and the version line
	(LoadoutModel.version, once a second). Motion (PLAN.md §3), all per-frame maths from Step: the title stamps in
	(M3), the description slides up (M4), the X pops (M5); hovering the X gives it a team-ink rim, a tilt and two ooze
	drips, pressing it squashes it (M11). The screen's Pop transition still fades it in and out.
]]
local INK_OPEN_GAP = 0.25 -- s without a Step = the map was closed: the next Step replays the entrance
local VERSION_EVERY = 1 -- s
local BADGE_WIDE = 0.13 -- of the X well, per extra badge character ("VIEW")
local loadoutModelCache: any = nil

local function loadoutModel(): any
	if loadoutModelCache == nil then
		local controllers = script.Parent.Parent.Parent.Parent
		local lobby = controllers:FindFirstChild("LobbyController")
		local module = if lobby ~= nil then lobby:FindFirstChild("LoadoutModel") else nil
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			loadoutModelCache = if ok then result else false
		else
			loadoutModelCache = false
		end
	end
	return if loadoutModelCache then loadoutModelCache else nil
end

-- A button press: 0.93 -> 1.06 -> 1 over 0.26 s (HudMotion.press). Pure.
function StageMapScreen.pressScale(t: number): number
	if t <= 0 or t >= 0.26 then
		return 1
	end
	if t < 0.05 then
		return 1 - 0.07 * (1 - (1 - t / 0.05) ^ 4)
	end
	if t < 0.12 then
		return 0.93 + 0.13 * (1 - (1 - (t - 0.05) / 0.07) ^ 4)
	end
	return 1.06 - 0.06 * (1 - (1 - (t - 0.12) / 0.14) ^ 3)
end

-- The X well's badge: the key that closes the map on `device` ("" hides it: touch closes with the X itself). Pure.
function StageMapScreen.closeBadge(device: Device, closeKey: string): string
	if device == "Touch" then
		return ""
	end
	return closeKey
end

function StageMapScreen._bindInkShot(self: StageMapScreen)
	local close = Ui.gui(self._root, "Close")
	if close == nil or not close:IsA("GuiButton") then
		return
	end
	self._close = close
	local pose = close:FindFirstChild("Pose")
	self._closePose = if pose ~= nil and pose:IsA("UIScale") then pose else nil
	self._badge = Ui.gui(close, "Badge")
	local key = Ui.find(close, "Badge.Key")
	self._badgeKey = if key ~= nil and key:IsA("TextLabel") then key else nil
	local version = Ui.gui(self._root, "Version")
	self._version = if version ~= nil and version:IsA("TextLabel") then version else nil
	-- the ink rim and the two drips sit behind the well (made here, not authored)
	local rim = Instance.new("Frame")
	rim.Name = "Rim"
	rim.AnchorPoint = Vector2.new(0.5, 0.5)
	rim.Position = UDim2.fromScale(0.5, 0.5)
	rim.Size = UDim2.fromScale(1, 1)
	rim.BorderSizePixel = 0
	rim.BackgroundTransparency = 1
	rim.ZIndex = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = rim
	rim.Parent = close
	self._closeRim = rim
	for index, x in { 0.365, 0.67 } do
		local drip = Instance.new("Frame")
		drip.Name = "Drip" .. index
		drip.AnchorPoint = Vector2.new(0.5, 0.5)
		drip.BorderSizePixel = 0
		drip.BackgroundTransparency = 1
		drip.ZIndex = 1
		drip.Position = UDim2.fromScale(x, 0.9)
		drip.Size = UDim2.fromScale(0.15, 0.18)
		drip:SetAttribute("X", x)
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = drip
		drip.Parent = close
		table.insert(self._closeDrips, drip)
	end
	close.MouseEnter:Connect(function()
		self._hovered = true
	end)
	close.MouseLeave:Connect(function()
		self._hovered = false
	end)
	close.SelectionGained:Connect(function()
		self._hovered = true
	end)
	close.SelectionLost:Connect(function()
		self._hovered = false
	end)
	close.Activated:Connect(function()
		self._pressAt = os.clock()
	end)
	local title = self._lines.Title
	if title ~= nil then
		local titlePose = Instance.new("UIScale")
		titlePose.Name = "Pose"
		titlePose.Parent = title.Object
		self._titlePose = titlePose
	end
	task.spawn(function()
		local player = Players.LocalPlayer
		if player == nil then
			return
		end
		local ok, code = pcall(function()
			return LocalizationService:GetCountryRegionForPlayerAsync(player)
		end)
		if ok and type(code) == "string" then
			self._country = code
		end
	end)
end

function StageMapScreen._stepInkShot(self: StageMapScreen, frame: FrameInfo, device: Device, closeKey: string)
	local close = self._close
	if close == nil then
		return
	end
	local now = frame.Now
	local dt = if self._lastNow > 0 then math.clamp(now - self._lastNow, 0, 0.1) else 0
	if now - self._lastNow > INK_OPEN_GAP then
		self._openAt = now
		self._hover = 0
	end
	self._lastNow = now
	local age = now - self._openAt
	-- M3: the title stamps in; M4: the description slides up 16 design px
	local title = self._lines.Title
	if title ~= nil then
		local pose = InkSplat.land(age - 0.12, InkSplat.Presets.Stamp)
		local titlePose = self._titlePose
		if titlePose ~= nil then
			titlePose.Scale = pose.Scale
		end
		title.Object.Rotation = title.Rotation + pose.Rotation
	end
	local description = self._lines.Description
	if description ~= nil then
		local u = math.clamp((age - 0.3) / 0.28, 0, 1)
		local eased = 1 - (1 - u) ^ 3
		local object = description.Object
		local position = object.Position
		local px = self._gui.AbsoluteSize.Y / DESIGN.Y
		object.Position = UDim2.new(position.X.Scale, position.X.Offset, position.Y.Scale, math.round(16 * (1 - eased) * px))
	end
	-- M5: the X pops in; M11: hover = ink rim, tilt, two ooze drips; a press squashes it
	local target = if self._hovered and device ~= "Touch" then 1 else 0
	local tau = (if target > self._hover then 0.1 else 0.14) / 3
	if dt > 0 then
		self._hover += (target - self._hover) * (1 - math.exp(-dt / tau))
	end
	local h = self._hover
	local pop = InkSplat.land(age - 0.24, InkSplat.Presets.Dot)
	local closePose = self._closePose
	if closePose ~= nil then
		closePose.Scale = pop.Scale * (1 + 0.08 * h) * StageMapScreen.pressScale(os.clock() - self._pressAt)
	end
	close.Rotation = -8 * h
	local store = self._store
	local ink = store:TeamColor(store:LocalTeam())
	local rim = self._closeRim
	if rim ~= nil then
		rim.BackgroundColor3 = ink
		rim.BackgroundTransparency = 1 - h
		rim.Size = UDim2.fromScale(1 + 0.18 * h, 1 + 0.18 * h)
	end
	for index, drip in self._closeDrips do
		local x = (drip:GetAttribute("X") :: number?) or 0.5
		local width = if index == 1 then 0.17 else 0.14
		local length = 0.18 + h * (if index == 1 then 0.36 else 0.24) * (0.85 + 0.15 * math.sin(now * 5 + index * 2))
		drip.BackgroundColor3 = ink
		drip.BackgroundTransparency = if h > 0.02 then 0 else 1
		drip.Size = UDim2.fromScale(width, length)
		drip.Position = UDim2.fromScale(x, 0.82 + length / 2)
	end
	-- the badge: the key that closes the map here
	local badgeText = StageMapScreen.closeBadge(device, closeKey)
	local badge, key = self._badge, self._badgeKey
	if badge ~= nil then
		badge.Visible = badgeText ~= ""
		if key ~= nil and badgeText ~= "" and key.Text ~= badgeText then
			key.Text = badgeText
			local width = 0.31 + BADGE_WIDE * math.max(0, (utf8.len(badgeText) or 1) - 1)
			badge.Size = UDim2.fromScale(width, 0.31)
			badge.Position = UDim2.fromScale(0.97 - width / 2, 0.795)
			key.Size = UDim2.fromScale(if width > 0.31 then 0.8 else 0.6, key.Size.Y.Scale)
		end
	end
	-- the version line, once a second
	local version = self._version
	if version ~= nil and now - self._versionAt >= VERSION_EVERY then
		self._versionAt = now
		local model = loadoutModel()
		if model ~= nil then
			local player = Players.LocalPlayer
			local ping = if player ~= nil then player:GetNetworkPing() * 1000 else nil
			Ui.setText(version, model.version(game.PlaceVersion, self._country, ping))
		end
	end
end

-- Rebuilds the bar's segments from the prototypes and fits the pill around them.
function StageMapScreen._layoutBar(self: StageMapScreen, segments: { Segment })
	local bar, row, keyProto, labelProto = self._bar, self._barRow, self._keyProto, self._labelProto
	self._barText = StageMapScreen.barText(segments)
	if bar == nil or row == nil or keyProto == nil or labelProto == nil then
		return
	end
	for _, old in self._segments do
		old:Destroy()
	end
	table.clear(self._segments)
	local placed, width = StageMapScreen.barLayout(segments, StageMapScreen.textWidth)
	local scale = math.min(1, BAR_MAX / width)
	self._barWidth = width
	self._barScale = scale
	bar.Size = UDim2.fromScale(width * scale / DESIGN.X, BAR_HEIGHT * scale / DESIGN.Y)
	local aspect = self._barAspect
	if aspect ~= nil then
		aspect.AspectRatio = width / BAR_HEIGHT
	end
	for index, item in placed do
		local isKey = item.Kind == "Key"
		local clone = (if isKey then keyProto else labelProto):Clone()
		clone.Name = "Segment" .. index
		clone.Visible = true
		clone.AnchorPoint = Vector2.new(0.5, 0.5)
		clone.Position = UDim2.fromScale(item.X / width, 0.5)
		clone.Size = UDim2.fromScale(item.Width / width, (if isKey then KEY_HEIGHT else TEXT_HEIGHT) / BAR_HEIGHT)
		if isKey then
			local key = Ui.find(clone, "Keycap.Key")
			if key ~= nil and key:IsA("TextLabel") then
				key.Text = item.Text
				key.Size = UDim2.fromScale(math.min(1, item.TextWidth / item.Width), key.Size.Y.Scale)
			end
		else
			for _, child in clone:GetDescendants() do
				if child:IsA("TextLabel") then
					child.Text = item.Text
				end
			end
			if clone:IsA("TextLabel") then
				clone.Text = item.Text
			end
		end
		clone.Parent = row -- last: the designer screen's Scaler sizes it as it arrives
		table.insert(self._segments, clone)
	end
end

-- The HUD's loadout and health bar boxes (AbsolutePosition space, which every ScreenGui shares) while they show, for
-- the key bar to stay clear of, and their names (what the bar's placement depends on: a health bar's damage pop must
-- not move it). (2026-10-07) The death screen no longer shows under the open map (MatchHud hides it).
local function hudObstacles(gui: ScreenGui): ({ Rect }, string)
	local list: { Rect } = {}
	local names: { string } = {}
	local playerGui = gui.Parent
	local hud = if playerGui ~= nil then playerGui:FindFirstChild("GameplayHUDScreen") else nil
	local function add(screen: Instance, name: string)
		local part = (screen:FindFirstChild("Screen") or screen):FindFirstChild(name)
		if part ~= nil and part:IsA("GuiObject") and part.Visible and part.AbsoluteSize.Y > 0 then
			local min = part.AbsolutePosition
			table.insert(list, Rect.new(min, min + part.AbsoluteSize))
			table.insert(names, name)
		end
	end
	if hud ~= nil and hud:IsA("ScreenGui") and hud.Enabled then
		for _, name in { "Loadout", "HealthBar" } do
			add(hud, name)
		end
	end
	return list, table.concat(names, ",")
end

--[[
	How far (px) the key bar, centred at (`x`, `y`) with `size`, moves up to stay BAR_HUD_GAP above every HUD box
	it would reach (one it overlaps left to right whose top is within its reach); 0 when clear. Pure.
]]
function StageMapScreen.barLift(x: number, y: number, size: Vector2, obstacles: { Rect }): number
	local lift = 0
	for _, box in obstacles do
		local overlapsX = x + size.X / 2 > box.Min.X and x - size.X / 2 < box.Max.X
		local bottom = y + size.Y / 2
		if overlapsX and bottom > box.Min.Y - BAR_HUD_GAP and y - size.Y / 2 < box.Max.Y then
			lift = math.max(lift, bottom - (box.Min.Y - BAR_HUD_GAP))
		end
	end
	return lift
end

-- (2026-10-06) Title lines, the touch shift and the bar's spot for this device and screen.
function StageMapScreen._placeTeleporting(self: StageMapScreen, device: Device, mapName: string, modeName: string)
	local screen = self._gui.AbsoluteSize
	local touch = device == "Touch" and screen.X > 0 and screen.Y > 0
	local obstacles, shown = hudObstacles(self._gui)
	-- the bar's parent as laid out: the screen's pop-in scales it while the map opens, so the bar is placed again
	-- once that settles
	local barParent = if self._bar ~= nil then self._bar.Parent else nil
	local area = if barParent ~= nil and barParent:IsA("GuiObject") then barParent.AbsoluteSize else Vector2.zero
	local key = string.format("%s|%d|%d|%s|%s|%s|%d,%d", device, screen.X, screen.Y, mapName, modeName, shown, math.round(area.X), math.round(area.Y))
	if key == self._placeKey then
		return
	end
	self._placeKey = key
	local title, description = self._lines.Title, self._lines.Description
	-- on touch: right of the MAP / SETTINGS column (both lines move together)
	local shift = 0
	if touch then
		local left = math.huge
		for _, line in { title, description } do
			if line ~= nil then
				local scaleX = screen.X / DESIGN.X
				left = math.min(left, (line.Center.X + line.Left) * scaleX)
			end
		end
		if left < math.huge then
			shift = StageMapScreen.touchTitleShift(screen, left)
		end
	end
	self._titleShift = shift
	if title ~= nil then
		fitLine(title, mapName, TITLE_MAX, shift)
		Ui.setText(title.Object, mapName)
	end
	if description ~= nil then
		fitLine(description, modeName, DESCRIPTION_MAX, shift)
		Ui.setText(description.Object, modeName)
	end
	-- the bar: as authored, moved up just clear of the HUD's loadout / health bar where it would reach them (the
	-- health bar bottom left; on touch the loadout row at the bottom centre while it shows)
	local bar, home = self._bar, self._barHome
	if bar ~= nil and home ~= nil then
		local lift = 0
		local parent = bar.Parent
		if parent ~= nil and parent:IsA("GuiObject") and parent.AbsoluteSize.X > 0 and parent.AbsoluteSize.Y > 0 then
			-- the pill as Roblox fits it in its parent (AbsolutePosition space, like the HUD boxes): its scale box
			-- inside the UIAspectRatioConstraint (FitWithinMaxSize)
			local area, origin = parent.AbsoluteSize, parent.AbsolutePosition
			local width = self._barWidth * self._barScale / DESIGN.X * area.X
			local height = BAR_HEIGHT * self._barScale / DESIGN.Y * area.Y
			local ratio = if self._barWidth > 0 then self._barWidth / BAR_HEIGHT else 0
			if ratio > 0 and height > 0 then
				if width / height > ratio then
					width = height * ratio
				else
					height = width / ratio
				end
			end
			local x = origin.X + home.X.Scale * area.X + home.X.Offset
			local y = origin.Y + home.Y.Scale * area.Y + home.Y.Offset
			lift = StageMapScreen.barLift(x, y, Vector2.new(width, height), obstacles)
		end
		self._barLift = lift
		bar.Position = UDim2.new(home.X.Scale, home.X.Offset, home.Y.Scale, home.Y.Offset - lift)
	end
end

function StageMapScreen._stepTeleporting(self: StageMapScreen, frame: FrameInfo)
	local store = self._store
	local match = store.Match
	local rotation = store.Rotation
	local mapId = match.MapId or (if rotation ~= nil then rotation.MapId else nil)
	local modeId = match.ModeId or (if rotation ~= nil then (rotation :: any).ModeId else nil)
	local device = frame.Device
	local me = store:Local()
	local planning = me ~= nil and not me.Alive
	local mates = #StageMapScreen.teammates(store)
	local closeKey = mapKey(device)
	local barKey = barKeyOf(device, planning, mates, closeKey)
	if barKey ~= self._barKey then
		self._barKey = barKey
		self._placeKey = "" -- the bar's size may change: place it again
		self:_layoutBar(StageMapScreen.barSegments(device, planning, mates, function(action: string): string
			return if action == "Map" then closeKey else KeyHints.text(action, device)
		end))
	end
	-- (2026-10-07) splatted: the death screen steps aside while the map is open (MatchHud), so the description
	-- counts down to the respawn instead of naming the mode (INKWAVE's map shows the respawn countdown)
	local description = Catalog.modeName(if type(modeId) == "string" then modeId else nil)
	local respawnAt = if planning and me ~= nil then me.RespawnAt else nil
	if respawnAt ~= nil and me ~= nil then
		-- (2026-10-11, respawn grace) the countdown, then the automatic respawn's
		description = StageMapScreen.splattedLine(respawnAt, me.RespawnReadyAt, frame.ServerNow) or description
	end
	self:_placeTeleporting(device, Catalog.mapName(mapId), description)
	self:_stepInkShot(frame, device, closeKey)
end

-- Teammates of the viewer (present, same team, not the viewer), in first-seen order.
function StageMapScreen.teammates(store: Store): { Store.Combatant }
	local team = store:LocalTeam()
	local list: { Store.Combatant } = {}
	if team == 0 then
		return list
	end
	for _, entry in store:Participants() do
		if entry.TeamId == team and entry.Id ~= store.Player.CombatantId then
			table.insert(list, entry)
		end
	end
	return list
end

local function nameLine(store: Store, entry: Store.Combatant, serverNow: number): string
	local name = store:Name(entry.Id)
	if not entry.Alive then
		local respawnAt = entry.RespawnAt
		if respawnAt ~= nil then
			return string.format("%s  %ds", name, math.max(0, math.ceil(respawnAt - serverNow)))
		end
	end
	return name
end

--[[
	(Chat 41) On touch the title starts right of the touch MAP / SETTINGS column (it covered the MAP button that
	closes the map) and shrinks (UIScale) where it would run into the map panel; elsewhere it is as authored.
]]
function StageMapScreen._placeTitle(self: StageMapScreen, device: Device)
	local title, home = self._title, self._titleHome
	if title == nil or home == nil then
		return
	end
	local screen = self._gui.AbsoluteSize
	local touch = device == "Touch" and screen.X > 0 and screen.Y > 0
	local panel = if touch then mapPanel(self._gui) else nil
	local key = string.format("%s|%d|%d|%s", device, screen.X, screen.Y, if panel ~= nil then tostring(panel) else "-")
	if key == self._titleKey then
		return
	end
	self._titleKey = key
	local shift, scale = 0, 1
	if touch then
		local extent = StageMapScreen.titleExtent(title, screen)
		local left = home.X.Scale * screen.X + home.X.Offset - title.AnchorPoint.X * extent.X
		local top = home.Y.Scale * screen.Y + home.Y.Offset
		shift = StageMapScreen.touchTitleShift(screen, left)
		local gap = TITLE_PANEL_GAP * Layout.computeScale(screen, true)
		scale = StageMapScreen.touchTitleScale(left + shift, top, extent, panel, gap)
	end
	self._titleShift = shift
	self._titleScale = scale
	title.Position = UDim2.new(home.X.Scale, home.X.Offset + shift, home.Y.Scale, home.Y.Offset)
	local fit = title:FindFirstChild(TITLE_SCALE_NAME)
	if fit == nil and scale ~= 1 then
		local created = Instance.new("UIScale")
		created.Name = TITLE_SCALE_NAME
		created.Parent = title
		fit = created
	end
	if fit ~= nil and fit:IsA("UIScale") then
		fit.Scale = scale
	end
end

function StageMapScreen.Step(self: StageMapScreen, frame: FrameInfo)
	if self._teleporting then
		self:_stepTeleporting(frame)
		return
	end
	self:_placeTitle(frame.Device)
	local store = self._store
	local match = store.Match
	local rotation = store.Rotation
	local mapId = match.MapId or (if rotation ~= nil then rotation.MapId else nil)
	Ui.setText(self._mapName, string.upper(Catalog.mapName(mapId)))
	local mates = StageMapScreen.teammates(store)
	local color = store:TeamColor(store:LocalTeam())
	for index, row in self._rows do
		local a = mates[index * 2 - 1]
		local b = mates[index * 2]
		row.Frame.Visible = a ~= nil
		for _, pair in { { row.A, a }, { row.B, b } } :: { { any } } do
			local label: GuiObject? = pair[1]
			local entry: Store.Combatant? = pair[2]
			if label ~= nil then
				label.Visible = entry ~= nil
				if entry ~= nil then
					Ui.setText(label, nameLine(store, entry, frame.ServerNow))
					Ui.setTextColor(label, if entry.Alive then color:Lerp(WHITE, 0.55) else DIM)
				end
			end
		end
	end
end

function StageMapScreen.Inspect(self: StageMapScreen): { [string]: any }
	if self._teleporting then
		local shown = false
		for _, name in TELEPORTING_HIDDEN do
			local object = Ui.gui(self._root, name)
			shown = shown or (object ~= nil and object.Visible)
		end
		local title, description = self._lines.Title, self._lines.Description
		return {
			Design = if self._close ~= nil then "TeleportingInkShot" else "Teleporting",
			MapName = Ui.getText(self._mapName),
			Description = if description ~= nil then Ui.getText(description.Object) else "",
			TitleScale = if title ~= nil then title.Scale else 1,
			Bar = self._barText,
			BarSegments = #self._segments,
			BarWidth = self._barWidth,
			BarScale = self._barScale,
			BarLift = self._barLift,
			ExamplesShown = shown,
			TitleShift = self._titleShift,
			-- (2026-10-16) the InkShot design
			Close = self._close ~= nil,
			Badge = if self._badge ~= nil and self._badge.Visible and self._badgeKey ~= nil then self._badgeKey.Text else "",
			Version = if self._version ~= nil then self._version.Text else "",
			CloseHover = self._hover,
		}
	end
	local rows: { string } = {}
	for _, row in self._rows do
		if row.Frame.Visible then
			local a = if row.A ~= nil and (row.A :: GuiObject).Visible then Ui.getText(row.A) else ""
			local b = if row.B ~= nil and (row.B :: GuiObject).Visible then Ui.getText(row.B) else ""
			table.insert(rows, a .. " | " .. b)
		end
	end
	local special = Ui.gui(self._root, "Special")
	return {
		Design = "Group311",
		MapName = Ui.getText(self._mapName),
		Rows = rows,
		SpecialShown = special ~= nil and special.Visible,
		TitleShift = self._titleShift,
		TitleScale = self._titleScale,
	}
end

return StageMapScreen
