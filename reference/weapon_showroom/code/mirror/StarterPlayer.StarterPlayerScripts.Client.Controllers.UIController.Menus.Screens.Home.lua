--!strict
--[[
	Home — the main menu (INKWAVE_Systems.md §10.1): the INKWAVE logo, a tilted column of chunky
	buttons (PLAY, LOCKER, SETTINGS, PROFILE, HOW TO PLAY, CREDITS, PRACTICE) with a one-line
	description of the focused one, and on the right the profile card (level, XP bar, currency,
	wins / matches) and the current loadout card (weapon, sub, special).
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
local ProfileModel = require(script.Parent.Parent.Model.ProfileModel)

type App = MenuTypes.App

local COLOR = MenuTheme.Color
local FONT = MenuTheme.Font
local SIZE = MenuTheme.Size

type Item = { Id: string, Text: string, Icon: string, Desc: string, Primary: boolean? }

local ITEMS: { Item } = {
	{ Id = "Play", Text = "PLAY", Icon = "Play", Desc = "Quick Turf War 4 v 4 with bots filling in, more modes as they open", Primary = true },
	{ Id = "Locker", Text = "LOCKER", Icon = "Shooter", Desc = "Pick your weapon, sub weapon and special" },
	{ Id = "Settings", Text = "SETTINGS", Icon = "Gear", Desc = "Controls, camera, audio, graphics and accessibility" },
	{ Id = "Profile", Text = "PROFILE", Icon = "Person", Desc = "Your level, XP, coins and match stats" },
	{ Id = "HowToPlay", Text = "HOW TO PLAY", Icon = "Question", Desc = "Every control in thirty seconds" },
	{ Id = "Credits", Text = "CREDITS", Icon = "Heart", Desc = "Who made Inkwave, and the game that inspired it" },
	{ Id = "Practice", Text = "PRACTICE", Icon = "Flag", Desc = "Close the menu and warm up in the lobby" },
}

export type Home = MenuTypes.Screen & {
	_app: App,
	_buttons: { Kit.Button },
	_byId: { [string]: Kit.Button },
	_desc: TextLabel,
	_logo: Frame,
	_profile: Frame,
	_kit: Frame,
	_hints: Common.HintRow,
	_hintTexts: { string }, -- (Chat 28) the texts of the hints last set (inspection / specs)
	_refs: { [string]: Instance },
	_connections: { any },
}

local Home = {}

--[[
	The bottom hint row. (Chat 28) While the player waits out a match they quit (benched), closing
	the menu has nowhere to go (PRACTICE toasts why), so "Close menu" is not offered.
]]
local function homeHints(self: Home): { any }
	local app = self._app
	local hints: { any } = { { Action = "Confirm", Text = "Select" } }
	local benched = app.IsBenched ~= nil and app.IsBenched()
	if not benched then
		table.insert(hints, { Key = if app.GetDevice() == "KeyboardMouse" then "P" else "", Text = "Close menu" })
	end
	local texts: { string } = {}
	for _, hint in hints do
		table.insert(texts, hint.Text)
	end
	self._hintTexts = texts
	return hints
end

local function refreshProfile(self: Home)
	local app = self._app
	local card = ProfileModel.card(app.Profile)
	local refs = self._refs
	;(refs.Name :: TextLabel).Text = app.DisplayName
	;(refs.Level :: TextLabel).Text = card.LevelText
	;(refs.XpText :: TextLabel).Text = card.XpText
	;(refs.Coins :: TextLabel).Text = card.Currency
	Kit.setBar(refs.XpFill :: Frame, card.XpFraction)
	local stats: { [string]: string } = {}
	for _, stat in card.Stats do
		stats[stat.Id] = stat.Value
	end
	;(refs.Wins :: TextLabel).Text = stats.Wins or "-"
	;(refs.Matches :: TextLabel).Text = stats.Matches or "-"

	local loadout = app.GetLoadout()
	local weaponName = LoadoutModel.name(loadout.WeaponId)
	;(refs.WeaponName :: TextLabel).Text = weaponName
	local archetype = "Shooter"
	local entry = ItemCatalog.Items[loadout.WeaponId]
	if entry ~= nil and entry.Archetype ~= nil then
		archetype = entry.Archetype
	end
	;(refs.WeaponKind :: TextLabel).Text = string.upper(archetype)
	local icon = Icons.forWeapon(loadout.WeaponId)
	MenuIcons.set(refs.WeaponIcon :: Frame, icon, COLOR.Ink, COLOR.Accent)
	;(refs.SubChip :: TextLabel).Text = LoadoutModel.name(loadout.SubWeaponId)
	;(refs.SpecialChip :: TextLabel).Text = LoadoutModel.name(loadout.SpecialId)
	local locker = self._byId.Locker
	if locker ~= nil then
		locker:SetIcon(icon)
	end
end

local function buildProfileCard(self: Home, parent: Frame)
	local refs = self._refs
	local card = Kit.panel({ Name = "ProfileCard", Size = UDim2.fromOffset(520, 250), Parent = parent })
	self._profile = card
	local avatar = Create.circle(112, COLOR.Accent2, { Position = UDim2.fromOffset(84, 84), Parent = card })
	Create.stroke(4, COLOR.Outline, 0).Parent = avatar
	MenuIcons.create(avatar, "Squid", COLOR.White, COLOR.Accent2, { Size = UDim2.fromOffset(70, 70) })
	refs.Name = Kit.display({
		Name = "PlayerName",
		Position = UDim2.fromOffset(160, 30),
		Size = UDim2.fromOffset(340, 44),
		TextSize = 38,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = card,
	})
	local levelBadge = Create.box(COLOR.White, { Position = UDim2.fromOffset(160, 84), Size = UDim2.fromOffset(84, 44), Parent = card })
	Create.corner(12).Parent = levelBadge
	Create.label({
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.fromOffset(30, 44),
		FontFace = FONT.BodyHeavy,
		TextSize = 18,
		TextColor3 = COLOR.Ink,
		Text = "LV",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = levelBadge,
	})
	refs.Level = Create.label({
		Name = "Level",
		Position = UDim2.fromOffset(34, 0),
		Size = UDim2.fromOffset(46, 44),
		FontFace = FONT.Display,
		TextSize = 32,
		TextColor3 = COLOR.Ink,
		Text = "1",
		Parent = levelBadge,
	})
	local _track, fill = Kit.bar(card, { Name = "XpBar", Position = UDim2.fromOffset(256, 96), Size = UDim2.fromOffset(240, 20) }, COLOR.Accent)
	refs.XpFill = fill
	refs.XpText = Create.label({
		Name = "XpText",
		Position = UDim2.fromOffset(256, 118),
		Size = UDim2.fromOffset(240, 24),
		FontFace = FONT.Body,
		TextSize = 18,
		TextColor3 = COLOR.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	})
	local statsRow = Create.frame({ Position = UDim2.fromOffset(24, 164), Size = UDim2.fromOffset(472, 70), Parent = card })
	local function stat(x: number, label: string, key: string, icon: string?)
		local box = Create.frame({ Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(150, 70), Parent = statsRow })
		local valueX = 0
		if icon ~= nil then
			MenuIcons.create(box, icon, COLOR.Gold, COLOR.Ink, { AnchorPoint = Vector2.zero, Position = UDim2.fromOffset(0, 4), Size = UDim2.fromOffset(34, 34) })
			valueX = 42
		end
		refs[key] = Create.label({
			Name = key,
			Position = UDim2.fromOffset(valueX, 0),
			Size = UDim2.fromOffset(150 - valueX, 42),
			FontFace = FONT.Display,
			TextSize = 34,
			Text = "-",
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = box,
		})
		Create.label({
			Position = UDim2.fromOffset(0, 42),
			Size = UDim2.fromOffset(150, 24),
			FontFace = FONT.BodyHeavy,
			TextSize = 17,
			TextColor3 = COLOR.Muted,
			Text = label,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = box,
		})
	end
	stat(0, "WINS", "Wins", nil)
	stat(160, "MATCHES", "Matches", nil)
	stat(320, "COINS", "Coins", "Coin")
end

local function buildLoadoutCard(self: Home, parent: Frame)
	local refs = self._refs
	local card = Kit.panel({ Name = "LoadoutCard", Size = UDim2.fromOffset(520, 196), Parent = parent })
	self._kit = card
	Create.label({
		Position = UDim2.fromOffset(24, 16),
		Size = UDim2.fromOffset(400, 24),
		FontFace = FONT.BodyHeavy,
		TextSize = 18,
		TextColor3 = COLOR.Muted,
		Text = "CURRENT LOADOUT",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	})
	local iconPlate = Create.box(COLOR.Accent, { Position = UDim2.fromOffset(24, 50), Size = UDim2.fromOffset(84, 84), Parent = card })
	Create.corner(18).Parent = iconPlate
	Create.stroke(4, COLOR.Outline, 0).Parent = iconPlate
	refs.WeaponIcon = MenuIcons.create(iconPlate, "Shooter", COLOR.Ink, COLOR.Accent, { Size = UDim2.fromOffset(62, 62) })
	refs.WeaponName = Kit.display({
		Name = "WeaponName",
		Position = UDim2.fromOffset(124, 52),
		Size = UDim2.fromOffset(380, 44),
		TextSize = 38,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = card,
	})
	refs.WeaponKind = Create.label({
		Name = "WeaponKind",
		Position = UDim2.fromOffset(124, 98),
		Size = UDim2.fromOffset(380, 26),
		FontFace = FONT.BodyHeavy,
		TextSize = 19,
		TextColor3 = COLOR.Accent,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	})
	local chips = Create.frame({ Position = UDim2.fromOffset(24, 146), Size = UDim2.fromOffset(472, 34), Parent = card })
	Create.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = chips,
	})
	refs.SubChip = Common.chip(chips, "Ink Grenade", COLOR.InkSoft, COLOR.White, { LayoutOrder = 1 })
	refs.SpecialChip = Common.chip(chips, "Tidal Slam", COLOR.InkSoft, COLOR.White, { LayoutOrder = 2 })
end

function Home.new(app: App, parent: Frame): Home
	local root = Create.frame({ Name = "Home", Size = UDim2.fromScale(1, 1), Visible = false, Parent = parent })

	-- Logo: INKWAVE over a lime ink splat.
	local logo = Create.frame({ Name = "Logo", Size = UDim2.fromOffset(640, 150), Parent = root })
	Common.blob(logo, COLOR.Accent, UDim2.fromOffset(92, 70), 150, 0, 11)
	Common.blob(logo, COLOR.Accent2, UDim2.fromOffset(470, 40), 56, 0, 3)
	Kit.title(logo, "INKWAVE", 124, { Position = UDim2.fromOffset(30, 6) })

	local nav = Create.frame({ Name = "Nav", Size = UDim2.fromOffset(560, 800), Parent = root })
	local desc = Kit.body({
		Name = "Description",
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromOffset(900, 32),
		TextSize = 22,
		TextColor3 = COLOR.Muted,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = root,
	})
	local side = Create.frame({ Name = "Side", AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(520, 470), Parent = root })

	local self: Home
	self = {
		Id = "Home",
		Root = root,
		Show = Home.Show,
		Hide = Home.Hide,
		Layout = Home.Layout,
		Step = function() end,
		DefaultFocus = Home.DefaultFocus,
		HandleBack = nil,
		HandleAdjust = nil,
		HandleTab = nil,
		Destroy = Home.Destroy,
		_app = app,
		_buttons = {},
		_byId = {},
		_desc = desc,
		_logo = logo,
		_profile = nil :: any,
		_kit = nil :: any,
		_hints = nil :: any,
		_hintTexts = {},
		_refs = {},
		_connections = {},
	}

	for index, item in ITEMS do
		local button = Kit.button({
			Name = item.Id .. "Button",
			Text = item.Text,
			Icon = item.Icon,
			Variant = if item.Primary then "Primary" else "Menu",
			Size = UDim2.fromOffset(SIZE.NavWidth, if item.Primary then SIZE.PrimaryHeight else SIZE.NavHeight),
			Tilt = MenuTheme.Tilts[((index - 1) % #MenuTheme.Tilts) + 1],
			LayoutOrder = index,
			Parent = nav,
			OnFocus = function()
				desc.Text = item.Desc
			end,
			OnActivate = function()
				app.Cue("Select")
				if item.Id == "Practice" then
					app.Close()
				else
					app.Open(item.Id)
				end
			end,
		})
		table.insert(self._buttons, button)
		self._byId[item.Id] = button
	end
	local roots: { GuiObject } = {}
	for _, button in self._buttons do
		table.insert(roots, button.Root)
	end
	Kit.chain(roots, false, true)

	buildProfileCard(self, side)
	buildLoadoutCard(self, side)
	self._hints = Common.hintRow(app, root, homeHints(self))
	table.insert(self._connections, app.ProfileChanged:Connect(function()
		refreshProfile(self)
	end))
	table.insert(self._connections, app.DeviceChanged:Connect(function()
		self._hints:SetHints(homeHints(self))
	end))
	-- (Chat 28) waiting out a quit match: "Close menu" does nothing, so it is not offered
	local benchChanged = app.BenchChanged
	if benchChanged ~= nil then
		table.insert(self._connections, benchChanged:Connect(function()
			self._hints:SetHints(homeHints(self))
		end))
	end
	desc.Text = ITEMS[1].Desc
	refreshProfile(self)
	return self
end

function Home.Layout(self: Home, size: Vector2, compact: boolean)
	local margin = Common.margin(compact)
	local logoScale = if compact then 0.62 else 1
	local found = self._logo:FindFirstChildOfClass("UIScale")
	local scale: UIScale = if found ~= nil then found else Create.new("UIScale", { Parent = self._logo })
	scale.Scale = logoScale
	self._logo.Position = UDim2.fromOffset(margin - 10, if compact then margin * 0.4 else margin * 0.5)

	-- Desktop: one tilted column. Compact (phones): PLAY across, then two columns of touch-sized
	-- buttons (88 design px = 45 pt on a 844x390 phone).
	local navTop = (if compact then margin * 0.4 + 104 else margin * 0.5 + 170)
	local navHeight = if compact then 88 else SIZE.NavHeight
	local primaryHeight = if compact then 104 else SIZE.PrimaryHeight
	local gap = if compact then 10 else SIZE.NavGap
	local width = if compact then 560 else SIZE.NavWidth
	local halfWidth = math.floor((width - gap) / 2)
	local y = 0
	local bottom = 0
	for index, button in self._buttons do
		local height = if index == 1 then primaryHeight else navHeight
		local x = 0
		local buttonWidth = width
		if compact and index > 1 then
			local slot = index - 2
			x = (slot % 2) * (halfWidth + gap)
			y = primaryHeight + gap + (slot // 2) * (navHeight + gap)
			buttonWidth = halfWidth
		end
		button.Root.Size = UDim2.fromOffset(buttonWidth, height)
		Common.place(button.Root, UDim2.fromOffset(x, y))
		local label = button.Label
		if label ~= nil then
			label.TextSize = if index == 1 then (if compact then 46 else 48) else (if compact then 30 else 36)
		end
		local icon = button.Icon
		if icon ~= nil then
			local iconSize = math.floor(math.min(height * 0.5, if compact then 40 else 56))
			icon.Size = UDim2.fromOffset(iconSize, iconSize)
			icon.Position = UDim2.new(0, if compact then 18 else 26, 0.5, 0)
			if label ~= nil then
				local left = (if compact then 18 else 26) + iconSize + (if compact then 12 else 18)
				label.Position = UDim2.new(0, left, 0.5, -1)
				label.Size = UDim2.new(1, -(left + 12), 0, label.TextSize + 8)
			end
		end
		bottom = math.max(bottom, y + height)
		if not compact then
			y += height + gap
		end
	end
	-- Pad / keyboard links: the desktop column wraps vertically; the compact grid navigates
	-- spatially (engine / Menus.navigate) with PLAY on top.
	local roots: { GuiObject } = {}
	for _, button in self._buttons do
		table.insert(roots, button.Root)
	end
	if compact then
		for _, rootObject in roots do
			rootObject.NextSelectionUp = nil :: any
			rootObject.NextSelectionDown = nil :: any
		end
	else
		Kit.chain(roots, false, true)
	end
	local nav = self.Root:FindFirstChild("Nav") :: Frame
	nav.Position = UDim2.fromOffset(margin, navTop)
	nav.Size = UDim2.fromOffset(width + 40, bottom)
	y = bottom + gap
	self._desc.Position = UDim2.fromOffset(margin, navTop + y + (if compact then 34 else 44))
	self._desc.Visible = not compact and navTop + y + 44 < size.Y - margin * 0.5 - 50
	self._desc.Size = UDim2.fromOffset(math.min(900, size.X * 0.5), 32)

	-- Right column: profile + loadout cards (scaled down on compact canvases).
	local side = self.Root:FindFirstChild("Side") :: Frame
	local sideScale = if compact then 0.95 else 1
	local sideFound = side:FindFirstChildOfClass("UIScale")
	local sideUIScale: UIScale = if sideFound ~= nil then sideFound else Create.new("UIScale", { Parent = side })
	sideUIScale.Scale = sideScale
	Common.place(side, UDim2.fromOffset(size.X - margin, if compact then margin * 0.5 else margin + 40))
	self._profile.Position = UDim2.fromOffset(0, 0)
	self._kit.Position = UDim2.fromOffset(0, 270)
	self._hints:Layout(size, compact)
end

function Home.Show(self: Home)
	self.Root.Visible = true
	refreshProfile(self)
	self._hints:SetHints(homeHints(self)) -- (Chat 28) benched or not, as of now
	local roots: { GuiObject } = {}
	for _, button in self._buttons do
		table.insert(roots, button.Root)
	end
	Common.stagger(roots, -90)
	Common.enter(self.Root:FindFirstChild("Side") :: Frame, Vector2.new(80, 0))
end

function Home.Hide(self: Home)
	self.Root.Visible = false
end

function Home.DefaultFocus(self: Home): GuiObject?
	return self._buttons[1].Root
end

-- (Chat 28) The texts of the hint row as last set (e.g. { "Select", "Close menu" }).
function Home.GetHintTexts(self: Home): { string }
	return table.clone(self._hintTexts)
end

function Home.Destroy(self: Home)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	self._hints:Destroy()
	self.Root:Destroy()
end

return Home
