--!strict
--[[
	HowToPlay — the control tips (Menus/Model/Onboarding): shoot ink, swim, jump, bomb, special,
	map / Super Jump, each with the key cap of the player's device (Shared/Input/Glyphs; touch
	wording on phones). The same screen is the first-time onboarding: it then reads "WELCOME TO
	INKWAVE!" and ends with LET'S GO!, which marks the tips as seen.
]]

local Create = require(script.Parent.Parent.Parent.UI.Create)
local Common = require(script.Parent.Common)
local Kit = require(script.Parent.Parent.Kit)
local MenuIcons = require(script.Parent.Parent.MenuIcons)
local MenuTheme = require(script.Parent.Parent.MenuTheme)
local MenuTypes = require(script.Parent.Parent.MenuTypes)
local Onboarding = require(script.Parent.Parent.Model.Onboarding)

type App = MenuTypes.App

local COLOR = MenuTheme.Color

local CARD_W, CARD_H = 560, 250
local ACCENTS = { MenuTheme.Color.Accent, MenuTheme.Color.Accent2, Color3.fromRGB(88, 214, 255), MenuTheme.Color.Gold }

type TipCard = { Root: Frame, Title: TextLabel, Body: TextLabel, Cap: Frame, IconPlate: Frame, Icon: Frame }

export type HowToPlay = MenuTypes.Screen & {
	_app: App,
	_header: Common.Header,
	_grid: Frame,
	_cards: { TipCard },
	_done: Kit.Button,
	_hints: Common.HintRow,
	_connections: { any },
	_onboarding: boolean,
	_isOnboarding: () -> boolean,
}

local HowToPlay = {}

local function richBody(tip: Onboarding.Tip): string
	if tip.Key == "" then
		return tip.Body
	end
	local key = string.format('<font color="#%s"><b>%s</b></font>', COLOR.Accent:ToHex(), tip.Key)
	return (string.gsub(tip.Body, "{key}", key))
end

local function refresh(self: HowToPlay)
	local app = self._app
	local tips = Onboarding.tips(app.GetDevice(), app.GetPadStyle())
	for index, card in self._cards do
		local tip = tips[index]
		card.Root.Visible = tip ~= nil
		if tip ~= nil then
			card.Title.Text = tip.Title
			card.Body.Text = richBody(tip)
			Kit.setKeycap(card.Cap, tip.Key)
			MenuIcons.set(card.Icon, tip.Icon, COLOR.Ink, card.IconPlate.BackgroundColor3)
		end
	end
	local onboarding = self._isOnboarding()
	self._onboarding = onboarding
	self._header:SetTitle(if onboarding then "WELCOME TO INKWAVE!" else "HOW TO PLAY")
	self._header.Back.Root.Visible = not onboarding
	self._done:SetText(if onboarding then "LET'S GO!" else "GOT IT")
end

function HowToPlay.new(app: App, parent: Frame, isOnboarding: () -> boolean): HowToPlay
	local root = Create.frame({ Name = "HowToPlay", Size = UDim2.fromScale(1, 1), Visible = false, Parent = parent })
	local header = Common.header(app, root, "HOW TO PLAY")
	local grid = Create.frame({ Name = "Grid", Size = UDim2.fromOffset(3 * CARD_W + 40, 2 * CARD_H + 20), Parent = root })
	Create.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(CARD_W, CARD_H),
		CellPadding = UDim2.fromOffset(20, 20),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})
	local cards: { TipCard } = {}
	for index = 1, 6 do
		local card = Kit.panel({ Name = "Tip" .. index, Size = UDim2.fromOffset(CARD_W, CARD_H), LayoutOrder = index, Parent = grid })
		local accent = ACCENTS[((index - 1) % #ACCENTS) + 1]
		local plate = Create.box(accent, { Position = UDim2.fromOffset(24, 24), Size = UDim2.fromOffset(96, 96), Rotation = if index % 2 == 0 then 3 else -3, Parent = card })
		Create.corner(22).Parent = plate
		Create.stroke(4, COLOR.Outline, 0).Parent = plate
		-- The icon sits in an unrotated holder so clipped pictograms render correctly.
		local iconHolder = Create.frame({ Position = UDim2.fromOffset(34, 34), Size = UDim2.fromOffset(76, 76), Parent = card })
		local icon = MenuIcons.create(iconHolder, "Shooter", COLOR.Ink, accent)
		Kit.display({
			Position = UDim2.fromOffset(CARD_W - 70, 18),
			Size = UDim2.fromOffset(50, 40),
			TextSize = 32,
			TextColor3 = accent,
			Text = tostring(index),
			Parent = card,
		})
		local title = Kit.display({
			Name = "Title",
			Position = UDim2.fromOffset(140, 26),
			Size = UDim2.fromOffset(CARD_W - 220, 40),
			TextSize = 30,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = card,
		})
		local capHolder = Create.frame({ Position = UDim2.fromOffset(140, 74), Size = UDim2.fromOffset(300, 40), Parent = card })
		Create.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Parent = capHolder })
		local cap = Kit.keycap(capHolder, "", 40)
		local body = Kit.body({
			Name = "Body",
			Position = UDim2.fromOffset(24, 138),
			Size = UDim2.fromOffset(CARD_W - 48, 96),
			TextSize = 22,
			TextWrapped = true,
			RichText = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			Parent = card,
		})
		table.insert(cards, { Root = card, Title = title, Body = body, Cap = cap, IconPlate = plate, Icon = icon })
	end

	local self: HowToPlay
	local done = Kit.button({
		Name = "DoneButton",
		Text = "GOT IT",
		Icon = "Check",
		Variant = "Primary",
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(380, 96),
		Parent = root,
		OnActivate = function()
			app.Cue("Start")
			if self._onboarding then
				app.FinishOnboarding()
			else
				app.Back()
			end
		end,
	})
	self = {
		Id = "HowToPlay",
		Root = root,
		Show = HowToPlay.Show,
		Hide = HowToPlay.Hide,
		Layout = HowToPlay.Layout,
		Step = function() end,
		DefaultFocus = function(self: HowToPlay): GuiObject?
			return self._done.Root
		end,
		HandleBack = function(self: HowToPlay): boolean
			if self._onboarding then
				self._app.FinishOnboarding()
				return true
			end
			return false
		end,
		HandleAdjust = nil,
		HandleTab = nil,
		Destroy = HowToPlay.Destroy,
		_app = app,
		_header = header,
		_grid = grid,
		_cards = cards,
		_done = done,
		_hints = Common.hintRow(app, root, { { Action = "Confirm", Text = "Continue" } }),
		_connections = {},
		_onboarding = false,
		_isOnboarding = isOnboarding,
	}
	done.Root.NextSelectionUp = header.Back.Root
	header.Back.Root.NextSelectionDown = done.Root
	table.insert(self._connections, app.DeviceChanged:Connect(function()
		if root.Visible then
			refresh(self)
		end
	end))
	refresh(self)
	return self
end

function HowToPlay.Layout(self: HowToPlay, size: Vector2, compact: boolean)
	local margin = Common.margin(compact)
	self._header:Layout(size, compact)
	local top = if compact then margin * 0.6 + 76 else margin * 0.7 + 124
	local bottomReserve = if compact then 96 else 150
	local gridW, gridH = 3 * CARD_W + 40, 2 * CARD_H + 20
	local scale = math.min(1, (size.X - 2 * margin) / gridW, (size.Y - top - bottomReserve) / gridH)
	local found = self._grid:FindFirstChildOfClass("UIScale")
	local uiScale: UIScale = if found ~= nil then found else Create.new("UIScale", { Parent = self._grid })
	uiScale.Scale = scale
	Common.place(self._grid, UDim2.fromOffset(math.floor((size.X - gridW * scale) / 2), top))
	local doneScale = if compact then 0.72 else 1
	self._done.Root.Size = UDim2.fromOffset(380 * doneScale, 96 * doneScale)
	local label = self._done.Label
	if label ~= nil then
		label.TextSize = if compact then 34 else 44
	end
	Common.place(self._done.Root, UDim2.fromOffset(size.X - margin, size.Y - (if compact then margin * 0.5 else margin * 0.9) - 40))
	self._hints:Layout(size, compact)
	self._hints.Root.Visible = false -- the big button says it all
end

function HowToPlay.Show(self: HowToPlay)
	self.Root.Visible = true
	refresh(self)
	Common.enter(self._grid, Vector2.new(0, 40))
end

function HowToPlay.Hide(self: HowToPlay)
	self.Root.Visible = false
end

function HowToPlay.Destroy(self: HowToPlay)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	self._hints:Destroy()
	self.Root:Destroy()
end

return HowToPlay
