--!strict
--[[
	Locker — the loadout screen: WEAPON / SUB WEAPON / SPECIAL tabs over a grid of cards from
	Shared/Config/ItemCatalog (owned, locked with the unlock level, or coming soon when the weapon's
	behaviour has not shipped), and a details panel with the player's own avatar
	(CharacterVisualController:CreateDisplayPuppet), stat bars, WeaponConfig numbers and the equip
	status. Picking a card sends RequestSetLoadout (validated first with the server's rules,
	Menus/Model/LoadoutModel); it only reads EQUIPPED once PlayerDataSync confirms it
	(InventoryService is the authority).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Create = require(script.Parent.Parent.Parent.UI.Create)
local Icons = require(script.Parent.Parent.Parent.UI.Icons)
local Common = require(script.Parent.Common)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Kit = require(script.Parent.Parent.Kit)
local LoadoutModel = require(script.Parent.Parent.Model.LoadoutModel)
local MenuIcons = require(script.Parent.Parent.MenuIcons)
local MenuTheme = require(script.Parent.Parent.MenuTheme)
local MenuTypes = require(script.Parent.Parent.MenuTypes)

type App = MenuTypes.App
type ItemView = LoadoutModel.ItemView
type Kind = LoadoutModel.Kind

local COLOR = MenuTheme.Color
local FONT = MenuTheme.Font

local TABS: { { Kind: Kind, Label: string, Icon: string } } = {
	{ Kind = "Weapon", Label = "WEAPON", Icon = "Shooter" },
	{ Kind = "SubWeapon", Label = "SUB WEAPON", Icon = "Bomb" },
	{ Kind = "Special", Label = "SPECIAL", Icon = "InkTempest" },
}

local CARD_W, CARD_H = 228, 206
local GRID_GAP = 16
local DETAILS_W = 620

type Card = {
	Button: Kit.Button,
	Id: string,
	Kind: Kind,
	Icon: Frame,
	Name: TextLabel,
	Badge: TextLabel,
	View: ItemView?,
}

export type Locker = MenuTypes.Screen & {
	_app: App,
	_header: Common.Header,
	_tabs: { Kit.Button },
	_active: number,
	_grid: Frame,
	_cards: { Card },
	_byRoot: { [GuiObject]: Card },
	_details: Frame,
	_refs: { [string]: Instance },
	_statRows: { { Label: TextLabel, Fill: Frame, Row: Frame } },
	_preview: string?,
	_viewport: ViewportFrame,
	_world: WorldModel,
	_avatar: any?,
	_framedAt: number,
	_hints: Common.HintRow,
	_connections: { any },
	_compact: boolean,
}

local Locker = {}

local function iconFor(kind: Kind, id: string): string
	if kind == "Weapon" then
		return Icons.forWeapon(id) -- its own pictogram (shotgun, burst rifle, RPG) or its archetype's
	elseif kind == "SubWeapon" then
		return "Bomb"
	end
	return if MenuIcons.exists(id) then id else "InkTempest"
end

local function currentItems(self: Locker): { ItemView }
	local app = self._app
	local profile: any = app.Profile or { Level = 1, OwnedWeapons = {}, OwnedCosmetics = {} }
	local kind: Kind = TABS[self._active].Kind
	return LoadoutModel.items(profile, kind, app.GetLoadout(), function(weaponId: string): boolean
		return app.IsWeaponReady(weaponId)
	end)
end

local function badgeFor(view: ItemView, pending: boolean): (string, Color3, Color3)
	if pending then
		return "EQUIPPING...", COLOR.Gold, COLOR.Ink
	elseif view.State == "Equipped" then
		return "EQUIPPED", COLOR.Accent, COLOR.Ink
	elseif view.State == "Locked" then
		return "LV " .. view.UnlockLevel, COLOR.InkSoft, COLOR.White
	elseif not view.Implemented then
		return "SOON", COLOR.Accent2, COLOR.White
	elseif not view.Fits then
		return "N/A", COLOR.InkSoft, COLOR.Muted
	end
	return "", COLOR.InkSoft, COLOR.White
end

local function showDetails(self: Locker, view: ItemView?)
	local refs = self._refs
	if view == nil then
		return
	end
	self._preview = view.Id
	local app = self._app
	;(refs.Name :: TextLabel).Text = view.Name
	local kindText = if view.Kind == "Weapon" then string.upper(view.Archetype or "Weapon") elseif view.Kind == "SubWeapon" then "SUB WEAPON" else "SPECIAL"
	;(refs.Kind :: TextLabel).Text = kindText
	;(refs.Description :: TextLabel).Text = view.Description
	MenuIcons.set(refs.Icon :: Frame, iconFor(view.Kind, view.Id), COLOR.Ink, COLOR.Accent)
	local tracker = app.Equip
	local pendingHere = tracker.Status == "Pending" and tracker.Pending ~= nil and (
		(tracker.Pending :: any).WeaponId == view.Id or (tracker.Pending :: any).SubWeaponId == view.Id or (tracker.Pending :: any).SpecialId == view.Id
	)
	local status: string
	local statusColor = COLOR.Muted
	if pendingHere then
		status = "Equipping..."
		statusColor = COLOR.Gold
	elseif view.State == "Equipped" then
		status = "Equipped"
		statusColor = COLOR.Accent
	elseif view.State == "Locked" then
		status = string.format("Unlocks at level %d", view.UnlockLevel)
	elseif not view.Implemented then
		status = "Coming soon: this weapon is still being built"
		statusColor = COLOR.Accent2
	elseif not view.Fits then
		status = "Doesn't fit your weapon"
	else
		status = if app.GetDevice() == "Touch" then "Tap to equip" else "Select to equip"
		statusColor = COLOR.White
	end
	;(refs.Status :: TextLabel).Text = status
	;(refs.Status :: TextLabel).TextColor3 = statusColor

	local isWeapon = view.Kind == "Weapon"
	local stats: { LoadoutModel.StatLine } = if isWeapon then LoadoutModel.stats(view.Id, app.GetWeaponConfig()) else {}
	for index, rowRefs in self._statRows do
		local line = stats[index]
		rowRefs.Row.Visible = line ~= nil
		if line ~= nil then
			rowRefs.Label.Text = line.Label
			Kit.setBar(rowRefs.Fill, line.Value)
		end
	end
	local facts: { LoadoutModel.Fact } = if isWeapon then LoadoutModel.facts(view.Id, app.GetWeaponConfig()) else {}
	local parts = {}
	for _, fact in facts do
		table.insert(parts, string.format('<font color="#%s">%s</font> %s', COLOR.Muted:ToHex(), fact.Label, fact.Value))
	end
	;(refs.Facts :: TextLabel).Text = table.concat(parts, "    ")
	;(refs.Facts :: TextLabel).Visible = #parts > 0
end

local function refreshCards(self: Locker)
	local items = currentItems(self)
	local app = self._app
	local tracker = app.Equip
	for index, card in self._cards do
		local view = items[index]
		card.View = view
		card.Button.Root.Visible = view ~= nil
		if view == nil then
			continue
		end
		card.Id = view.Id
		card.Kind = view.Kind
		card.Name.Text = view.Name
		MenuIcons.set(card.Icon, iconFor(view.Kind, view.Id), if view.State == "Locked" then COLOR.Dim else COLOR.White, COLOR.Ink)
		local pending = tracker.Status == "Pending"
			and tracker.Pending ~= nil
			and (tracker.Pending :: any)[if view.Kind == "Weapon" then "WeaponId" elseif view.Kind == "SubWeapon" then "SubWeaponId" else "SpecialId"] == view.Id
			and view.State ~= "Equipped"
		local text, color, textColor = badgeFor(view, pending)
		card.Badge.Text = text
		card.Badge.Visible = text ~= ""
		card.Badge.BackgroundColor3 = color
		card.Badge.TextColor3 = textColor
		card.Button:SetActive(view.State == "Equipped")
		card.Button:SetEnabled(view.State ~= "Locked")
	end
	-- Keep the details on the previewed item (or the equipped one).
	local preview: ItemView? = nil
	for _, view in items do
		if view.Id == self._preview then
			preview = view
		end
	end
	if preview == nil then
		for _, view in items do
			if view.State == "Equipped" then
				preview = view
			end
		end
	end
	showDetails(self, preview or items[1])
	-- Grid navigation: rows of `perRow` (the grid is laid out in design px before its UIScale).
	local perRow = math.max(1, math.floor((self._grid.Size.X.Offset + GRID_GAP) / (CARD_W + GRID_GAP)))
	local visibleRoots: { GuiObject } = {}
	for _, card in self._cards do
		if card.Button.Root.Visible then
			table.insert(visibleRoots, card.Button.Root)
		end
	end
	for index, rootObject in visibleRoots do
		rootObject.NextSelectionLeft = visibleRoots[index - 1] or rootObject
		rootObject.NextSelectionRight = visibleRoots[index + 1] or rootObject
		rootObject.NextSelectionUp = visibleRoots[index - perRow] or self._tabs[self._active].Root
		rootObject.NextSelectionDown = visibleRoots[index + perRow] or visibleRoots[#visibleRoots]
	end
	for _, tab in self._tabs do
		tab.Root.NextSelectionDown = visibleRoots[1]
	end
end

local function pick(self: Locker, card: Card)
	local app = self._app
	local view = card.View
	if view == nil then
		return
	end
	if view.State == "Equipped" then
		app.Cue("Select")
		return
	end
	if view.State == "Locked" then
		app.Cue("Error")
		app.Toast(string.format("%s unlocks at level %d", view.Name, view.UnlockLevel), "Error")
		return
	end
	if not view.Implemented then
		app.Cue("Error")
		app.Toast(view.Name .. " is coming soon", "Error")
		return
	end
	local nextLoadout = LoadoutModel.withItem(app.GetLoadout(), view.Id)
	if nextLoadout == nil then
		return
	end
	app.Cue("Select")
	app.RequestLoadout(nextLoadout)
	refreshCards(self)
end

local function selectTab(self: Locker, index: number)
	local count = #TABS
	self._active = ((index - 1) % count) + 1
	for tabIndex, tab in self._tabs do
		tab:SetActive(tabIndex == self._active)
	end
	self._preview = nil
	refreshCards(self)
end

local function buildDetails(self: Locker, parent: Frame)
	local refs = self._refs
	local panel = Kit.panel({ Name = "Details", Size = UDim2.fromOffset(DETAILS_W, 760), Parent = parent })
	self._details = panel
	-- The stage (colour + ink splat) sits behind a transparent viewport, so the avatar stands in
	-- front of the splat (2D children of a ViewportFrame would draw over the 3D content).
	local stage = Create.box(COLOR.InkSoft, {
		Name = "AvatarStage",
		Position = UDim2.fromOffset(20, 20),
		Size = UDim2.fromOffset(DETAILS_W - 40, 250),
		ClipsDescendants = true,
		Parent = panel,
	})
	Create.corner(18).Parent = stage
	Common.blob(stage, COLOR.Accent, UDim2.new(0.5, 0, 1, 10), 190, 0.35, 5)
	local viewport: ViewportFrame = Create.new("ViewportFrame", {
		Name = "Avatar",
		Position = UDim2.fromOffset(20, 20),
		Size = UDim2.fromOffset(DETAILS_W - 40, 250),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 210),
		LightColor = Color3.fromRGB(255, 255, 255),
		LightDirection = Vector3.new(-0.4, -1, -0.6),
		Parent = panel,
	})
	self._viewport = viewport
	self._world = Create.new("WorldModel", { Parent = viewport })
	local camera: Camera = Create.new("Camera", { FieldOfView = 30, Parent = viewport })
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 3.2, 15.5), Vector3.new(0, 3.2, 0))
	viewport.CurrentCamera = camera

	local iconPlate = Create.box(COLOR.Accent, { Position = UDim2.fromOffset(20, 292), Size = UDim2.fromOffset(88, 88), Parent = panel })
	Create.corner(18).Parent = iconPlate
	Create.stroke(4, COLOR.Outline, 0).Parent = iconPlate
	refs.Icon = MenuIcons.create(iconPlate, "Shooter", COLOR.Ink, COLOR.Accent, { Size = UDim2.fromOffset(64, 64) })
	refs.Name = Kit.display({
		Name = "ItemName",
		Position = UDim2.fromOffset(126, 292),
		Size = UDim2.fromOffset(DETAILS_W - 150, 50),
		TextSize = 42,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = panel,
	})
	refs.Kind = Create.label({
		Name = "Kind",
		Position = UDim2.fromOffset(126, 344),
		Size = UDim2.fromOffset(DETAILS_W - 150, 28),
		FontFace = FONT.BodyHeavy,
		TextSize = 20,
		TextColor3 = COLOR.Accent,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = panel,
	})
	refs.Description = Kit.body({
		Name = "Description",
		Position = UDim2.fromOffset(24, 394),
		Size = UDim2.fromOffset(DETAILS_W - 48, 56),
		TextSize = 21,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = panel,
	})
	local statsFrame = Create.frame({ Name = "Stats", Position = UDim2.fromOffset(24, 462), Size = UDim2.fromOffset(DETAILS_W - 48, 190), Parent = panel })
	Create.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = statsFrame })
	for index = 1, #LoadoutModel.StatLabels do
		local row = Create.frame({ Name = "Stat" .. index, Size = UDim2.new(1, 0, 0, 32), LayoutOrder = index, Parent = statsFrame })
		local label = Create.label({
			Size = UDim2.fromOffset(170, 32),
			FontFace = FONT.BodyHeavy,
			TextSize = 18,
			TextColor3 = COLOR.Muted,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = row,
		})
		local _track, fill = Kit.bar(row, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 176, 0.5, 0),
			Size = UDim2.new(1, -176, 0, 14),
		}, COLOR.Accent)
		table.insert(self._statRows, { Label = label, Fill = fill, Row = row })
	end
	refs.Facts = Create.label({
		Name = "Facts",
		Position = UDim2.fromOffset(24, 660),
		Size = UDim2.fromOffset(DETAILS_W - 48, 28),
		FontFace = FONT.BodyHeavy,
		TextSize = 19,
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = panel,
	})
	refs.Status = Kit.display({
		Name = "Status",
		Position = UDim2.fromOffset(24, 700),
		Size = UDim2.fromOffset(DETAILS_W - 48, 40),
		TextSize = 28,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = panel,
	})
end

function Locker.new(app: App, parent: Frame): Locker
	local root = Create.frame({ Name = "Locker", Size = UDim2.fromScale(1, 1), Visible = false, Parent = parent })
	local header = Common.header(app, root, "LOCKER")
	local tabBar = Create.frame({ Name = "Tabs", Size = UDim2.fromOffset(1000, 64), Parent = root })
	Create.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = tabBar,
	})
	local grid = Create.frame({ Name = "Grid", Size = UDim2.fromOffset(1000, 700), Parent = root })
	Create.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(CARD_W, CARD_H),
		CellPadding = UDim2.fromOffset(GRID_GAP, GRID_GAP),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})
	local side = Create.frame({ Name = "Side", AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(DETAILS_W, 760), Parent = root })

	local self: Locker
	self = {
		Id = "Locker",
		Root = root,
		Show = Locker.Show,
		Hide = Locker.Hide,
		Layout = Locker.Layout,
		Step = Locker.Step,
		DefaultFocus = Locker.DefaultFocus,
		HandleBack = nil,
		HandleAdjust = nil,
		HandleTab = function(self: Locker, direction: number): boolean
			selectTab(self, self._active + (if direction < 0 then -1 else 1))
			self._app.Cue("Toggle")
			return true
		end,
		Destroy = Locker.Destroy,
		_app = app,
		_header = header,
		_tabs = {},
		_active = 1,
		_grid = grid,
		_cards = {},
		_byRoot = {},
		_details = nil :: any,
		_refs = {},
		_statRows = {},
		_preview = nil,
		_viewport = nil :: any,
		_world = nil :: any,
		_avatar = nil,
		_framedAt = -math.huge,
		_hints = nil :: any,
		_connections = {},
		_compact = false,
	}

	for index, tabSpec in TABS do
		local tab = Kit.button({
			Name = tabSpec.Kind .. "Tab",
			Text = tabSpec.Label,
			Icon = tabSpec.Icon,
			Variant = "Tab",
			Size = UDim2.fromOffset(240, 60),
			TextSize = 21,
			LayoutOrder = index,
			Parent = tabBar,
			OnActivate = function()
				app.Cue("Toggle")
				selectTab(self, index)
			end,
		})
		local icon, label = tab.Icon, tab.Label
		if icon ~= nil and label ~= nil then
			icon.Position = UDim2.new(0, 18, 0.5, 0)
			icon.Size = UDim2.fromOffset(30, 30)
			label.Position = UDim2.new(0, 56, 0.5, 0)
			label.Size = UDim2.new(1, -64, 0, 28)
			label.TextXAlignment = Enum.TextXAlignment.Left
		end
		table.insert(self._tabs, tab)
	end
	local tabRoots: { GuiObject } = {}
	for _, tab in self._tabs do
		table.insert(tabRoots, tab.Root)
	end
	Kit.chain(tabRoots, true, true)

	-- Enough cards for the largest kind; each tab reuses them.
	local most = 0
	for _, tabSpec in TABS do
		local count = 0
		for _, entry in ItemCatalog.Items do
			if entry.Kind == tabSpec.Kind then
				count += 1
			end
		end
		most = math.max(most, count)
	end
	for index = 1, most do
		local card: Card
		local button = Kit.button({
			Name = "Card" .. index,
			Variant = "Card",
			Size = UDim2.fromOffset(CARD_W, CARD_H),
			LayoutOrder = index,
			Parent = grid,
			OnFocus = function()
				showDetails(self, card.View)
			end,
			OnActivate = function()
				pick(self, card)
			end,
		})
		local iconHolder = Create.frame({
			Name = "IconHolder",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 22),
			Size = UDim2.fromOffset(104, 104),
			ZIndex = 3,
			Parent = button.Content,
		})
		local icon = MenuIcons.create(iconHolder, "Shooter", COLOR.White, COLOR.Ink, { ZIndex = 3 })
		local name = Create.label({
			Name = "ItemName",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 134),
			Size = UDim2.new(1, -20, 0, 30),
			FontFace = FONT.Display,
			TextSize = 25,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 3,
			Parent = button.Content,
		})
		local badge = Common.chip(button.Content, "", COLOR.Accent, COLOR.Ink, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 166),
			TextSize = 17,
			Size = UDim2.fromOffset(0, 28),
			ZIndex = 4,
		})
		card = { Button = button, Id = "", Kind = "Weapon", Icon = icon, Name = name, Badge = badge, View = nil }
		table.insert(self._cards, card)
		self._byRoot[button.Root] = card
	end

	buildDetails(self, side)
	self._hints = Common.hintRow(app, root, {
		{ Action = "Confirm", Text = "Equip" },
		{ Key = if app.GetDevice() == "Gamepad" then "LB RB" else "Q E", Text = "Tabs" },
		{ Action = "Back", Text = "Back" },
	})
	table.insert(self._connections, app.ProfileChanged:Connect(function()
		if self.Root.Visible then
			refreshCards(self)
		end
	end))
	table.insert(self._connections, app.EquipChanged:Connect(function()
		if self.Root.Visible then
			refreshCards(self)
		end
	end))
	table.insert(self._connections, app.DeviceChanged:Connect(function()
		self._hints:SetHints({
			{ Action = "Confirm", Text = "Equip" },
			{ Key = if app.GetDevice() == "Gamepad" then "LB RB" else "Q E", Text = "Tabs" },
			{ Action = "Back", Text = "Back" },
		})
	end))
	selectTab(self, 1)
	return self
end

function Locker.Layout(self: Locker, size: Vector2, compact: boolean)
	self._compact = compact
	local margin = Common.margin(compact)
	self._header:Layout(size, compact)
	local top = if compact then margin * 0.6 + 96 else margin * 0.7 + 118
	local tabs = self.Root:FindFirstChild("Tabs") :: Frame
	Common.place(tabs, UDim2.fromOffset(margin, top))
	local tabHeight = if compact then 84 else 60
	for _, tab in self._tabs do
		tab.Root.Size = UDim2.fromOffset(if compact then 250 else 240, tabHeight)
		local label = tab.Label
		if label ~= nil then
			label.TextSize = if compact then 24 else 21
		end
	end
	local side = self.Root:FindFirstChild("Side") :: Frame
	local sideScale = if compact then math.min(0.78, (size.Y - margin - 20) / 760) else math.min(1, (size.Y - top - margin) / 760)
	local found = side:FindFirstChildOfClass("UIScale")
	local uiScale: UIScale = if found ~= nil then found else Create.new("UIScale", { Parent = side })
	uiScale.Scale = sideScale
	Common.place(side, UDim2.fromOffset(size.X - margin, if compact then margin * 0.5 else top))
	-- The grid keeps its design cell size and is scaled as a whole on compact canvases.
	local gridWidth = size.X - 2 * margin - DETAILS_W * sideScale - 30
	local cardScale = if compact then 0.72 else 1
	local gridFound = self._grid:FindFirstChildOfClass("UIScale")
	local gridScale: UIScale = if gridFound ~= nil then gridFound else Create.new("UIScale", { Parent = self._grid })
	gridScale.Scale = cardScale
	local gridTop = top + tabHeight + 20
	Common.place(self._grid, UDim2.fromOffset(margin, gridTop))
	self._grid.Size = UDim2.fromOffset(
		math.max(CARD_W, gridWidth / cardScale),
		math.max(CARD_H, (size.Y - gridTop - margin) / cardScale)
	)
	self._hints:Layout(size, compact)
end

local function spawnAvatar(self: Locker)
	if self._avatar ~= nil then
		return
	end
	local ok, puppet = pcall(self._app.CreateAvatar, self._world, CFrame.lookAt(Vector3.zero, Vector3.new(0, 0, 1)))
	if ok and puppet ~= nil then
		self._avatar = puppet
		self._framedAt = -math.huge
	end
end

-- Fits the camera to the avatar's bounds (avatars differ in height and accessories).
local function frameAvatar(self: Locker, now: number)
	local puppet = self._avatar
	if puppet == nil or now - self._framedAt < 0.5 then
		return
	end
	self._framedAt = now
	local model = puppet.Model
	if typeof(model) ~= "Instance" or not model:IsA("Model") then
		return
	end
	local ok, center, size = pcall(function()
		return model:GetBoundingBox()
	end)
	if not ok or typeof(size) ~= "Vector3" or size.Y < 2 or size.Y > 40 then
		return
	end
	local camera: Camera? = self._viewport.CurrentCamera
	if camera == nil then
		return
	end
	local halfFov = math.rad(camera.FieldOfView / 2)
	local distance = (size.Y * 0.56) / math.tan(halfFov) + size.Z / 2
	local focus = (center :: CFrame).Position
	camera.CFrame = CFrame.lookAt(focus + Vector3.new(0, size.Y * 0.04, distance), focus)
end

function Locker.Step(self: Locker, _dt: number, now: number)
	frameAvatar(self, now)
end

local function removeAvatar(self: Locker)
	local puppet = self._avatar
	self._avatar = nil
	if puppet ~= nil then
		pcall(function()
			puppet:Destroy()
		end)
	end
end

function Locker.Show(self: Locker)
	self.Root.Visible = true
	refreshCards(self)
	spawnAvatar(self)
	Common.enter(self._grid, Vector2.new(-60, 0))
	Common.enter(self.Root:FindFirstChild("Side") :: Frame, Vector2.new(80, 0))
end

function Locker.Hide(self: Locker)
	self.Root.Visible = false
	removeAvatar(self)
end

function Locker.DefaultFocus(self: Locker): GuiObject?
	for _, card in self._cards do
		local view = card.View
		if view ~= nil and view.State == "Equipped" and card.Button.Root.Visible then
			return card.Button.Root
		end
	end
	return self._cards[1].Button.Root
end

function Locker.Destroy(self: Locker)
	removeAvatar(self)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	self._hints:Destroy()
	self.Root:Destroy()
end

return Locker
