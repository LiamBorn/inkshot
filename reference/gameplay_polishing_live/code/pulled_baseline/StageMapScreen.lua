--!strict
--[[
	StageMapScreen — the frame around the tactical map while the Map action is held (M / View / the touch
	MAP button). The map itself, its pins and super-jump picking stay MapController's (Chat 13); this
	screen adds the designer's chrome on top (Documentation/WAVE_H.md §5 Chat 34):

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

local TouchConfig = require(ReplicatedStorage.Shared.Config.TouchConfig)
local Catalog = require(script.Parent.Parent.Parent.Catalog)
local Layout = require(script.Parent.Parent.Parent.Layout)
local KeyHints = require(script.Parent.Parent.KeyHints)
local Store = require(script.Parent.Parent.Store)
local Ui = require(script.Parent.Parent.Ui)

type Store = Store.Store
type Device = KeyHints.Device

export type FrameInfo = { Now: number, ServerNow: number, Device: Device }

type Row = { Frame: GuiObject, A: GuiObject?, B: GuiObject? }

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
	}
	local self = setmetatable(fields, StageMapScreen)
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
		MapName = Ui.getText(self._mapName),
		Rows = rows,
		SpecialShown = special ~= nil and special.Visible,
		TitleShift = self._titleShift,
		TitleScale = self._titleScale,
	}
end

return StageMapScreen
