--!strict
--[[
	Play — the playlists (Shared/Config/QueueConfig + ModeCatalog): a big Turf War card, the other
	quick-play / duel playlists as they register (a refused join marks a card SOON), Studio-only
	dev playlists (DevTurfWar: bot-filled Turf War) and the PRIVATE ROOM entry (Chat 21 custom
	lobbies). Picking a card sends RequestJoinQueue; picking the card you are searching on cancels.
	The global matchmaking panel (Overlays/QueuePanel) shows the search everywhere else.
	RANKED (Chat 27B): when RankedController lists ranked playlists, a third column hosts its panel
	(RankedController:CreatePanel: season, rank + points, placements, record, last result, lockout /
	block reason, ladder) in a menu panel with the menu fonts; its own small PLAY buttons are hidden
	because the ranked playlists are PLAY cards here (menu style, pad focus, touch size). A ranked
	card is locked while ranked cannot be queued, showing the lockout countdown
	(GetPenaltyRemaining) or the block reason (DescribeReason) — Model/RankedModel.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Create = require(script.Parent.Parent.Parent.UI.Create)
local Common = require(script.Parent.Common)
local Kit = require(script.Parent.Parent.Kit)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local MenuIcons = require(script.Parent.Parent.MenuIcons)
local MenuTheme = require(script.Parent.Parent.MenuTheme)
local MenuTypes = require(script.Parent.Parent.MenuTypes)
local PlaylistModel = require(script.Parent.Parent.Model.PlaylistModel)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local QueueModel = require(script.Parent.Parent.Model.QueueModel)
local RankedModel = require(script.Parent.Parent.Model.RankedModel)

type App = MenuTypes.App
type PlaylistView = PlaylistModel.PlaylistView

local COLOR = MenuTheme.Color
local FONT = MenuTheme.Font

local FEATURED_W, FEATURED_H = 700, 470
local CARD_W, CARD_H = 350, 138
-- The menu panel around RankedController's 360 x 470 panel, shown 1.2x so its small type stays
-- readable next to the cards.
local RANKED_PANEL_SCALE = 1.2
local RANKED_PAD = 15
local RANKED_W = math.ceil(360 * RANKED_PANEL_SCALE) + 2 * RANKED_PAD
local RANKED_H = math.ceil(470 * RANKED_PANEL_SCALE) + 2 * RANKED_PAD
local COLUMN_GAP = 30

type Card = {
	Id: string,
	Button: Kit.Button,
	State: TextLabel,
	Badge: TextLabel,
	View: PlaylistView,
}

export type Play = MenuTypes.Screen & {
	_app: App,
	_header: Common.Header,
	_featured: Card?,
	_cards: { Card },
	_byId: { [string]: Card },
	_grid: Frame,
	_room: Kit.Button,
	_hints: Common.HintRow,
	_connections: { any },
	_lastTick: number,
	_ranked: any?, -- (Chat 27B) RankedController, when ranked playlists exist
	_rankedColumn: Frame?,
	_rankedPanel: any?, -- RankedController:CreatePanel(...) { Frame, Refresh, Destroy }
	_rankedGate: RankedModel.Gate,
}

local Play = {}

local function durationLabel(seconds: number): string
	if seconds < 120 then
		return string.format("%d SEC", math.floor(seconds + 0.5))
	end
	return string.format("%d MIN", math.floor(seconds / 60 + 0.5))
end

local function chipsFor(view: PlaylistView): { string }
	local playlist = QueueConfig.Playlists[view.Id]
	local chips = { view.PlayersLabel }
	local duration = if playlist ~= nil and playlist.Duration ~= nil then playlist.Duration else MatchConfig.DefaultMatchDuration
	table.insert(chips, durationLabel(duration))
	if view.BotFill then
		table.insert(chips, "BOTS FILL IN")
	end
	return chips
end

local function refreshCard(self: Play, card: Card)
	local app = self._app
	local queue = app.Queue
	local availability = app.Availability[card.Id] or "Unknown"
	local searchingHere = queue.QueueId == card.Id and queue.Phase ~= "Idle"
	local state = ""
	local stateColor = COLOR.Muted
	local badge = ""
	local badgeColor = COLOR.Accent2
	if searchingHere then
		local view = QueueModel.view(queue, Workspace:GetServerTimeNow())
		if view.Phase == "Found" or view.Phase == "Joining" then
			state = "MATCH FOUND!"
			stateColor = COLOR.Accent
		elseif view.Phase == "Requesting" then
			state = "STARTING SEARCH..."
			stateColor = COLOR.Gold
		elseif view.Phase == "Cancelling" then
			state = "CANCELLING..."
		else
			state = "SEARCHING " .. view.ElapsedText .. "  ·  SELECT TO CANCEL"
			stateColor = COLOR.Gold
		end
		badge = "IN QUEUE"
		badgeColor = COLOR.Gold
	elseif availability == "Unavailable" then
		state = "NOT AVAILABLE YET"
		badge = "SOON"
	elseif RankedModel.isRanked(card.Id) then
		-- (Chat 27B) ranked: open, or locked with the countdown / block reason.
		local gate = self._rankedGate
		state = string.upper(gate.Text)
		stateColor = if gate.CanQueue then COLOR.Muted else COLOR.Danger
		badge = gate.Badge
		badgeColor = if gate.CanQueue then COLOR.Gold else COLOR.InkSoft
	elseif card.View.Dev then
		state = if card.View.BotFill then "STUDIO ONLY · STARTS AT ONCE WITH BOTS" else "STUDIO ONLY"
		badge = "DEV"
		badgeColor = COLOR.InkSoft
	end
	card.State.Text = state
	card.State.TextColor3 = stateColor
	card.Badge.Text = badge
	card.Badge.Visible = badge ~= ""
	card.Badge.BackgroundColor3 = badgeColor
	card.Badge.TextColor3 = if badgeColor == COLOR.Gold then COLOR.Ink else COLOR.White
	card.Button:SetActive(searchingHere)
	local rankedLocked = RankedModel.isRanked(card.Id) and not self._rankedGate.CanQueue and not searchingHere
	card.Button:SetEnabled(availability ~= "Unavailable" and not rankedLocked)
end

local function refresh(self: Play)
	self._rankedGate = RankedModel.gate(self._ranked)
	if self._featured ~= nil then
		refreshCard(self, self._featured)
	end
	for _, card in self._cards do
		refreshCard(self, card)
	end
end

local function pick(self: Play, card: Card)
	local app = self._app
	local queue = app.Queue
	if queue.QueueId == card.Id and (queue.Phase == "Searching" or queue.Phase == "Requesting") then
		app.Cue("Back")
		app.LeaveQueue()
		return
	end
	if (app.Availability[card.Id] or "Unknown") == "Unavailable" then
		app.Cue("Error")
		app.Toast(card.View.Name .. " isn't available yet", "Error")
		return
	end
	if RankedModel.isRanked(card.Id) then
		-- (Chat 27B) never send a ranked search the server would refuse: say why instead.
		local gate = RankedModel.gate(self._ranked)
		if not gate.CanQueue then
			app.Cue("Error")
			app.Toast(gate.Text, "Error")
			refresh(self)
			return
		end
	end
	app.Cue("Start")
	app.JoinQueue(card.Id)
	refresh(self)
end

--[[
	(Chat 27B) RankedController's panel restyled for the menus: the menu panel behind it draws the
	background, labels take the menu fonts, and its own queue buttons are hidden (the ranked PLAY cards
	are the focusable, touch-sized entry points). Only presentation changes; the panel keeps
	refreshing itself from RankedController.
]]
local function themeRankedPanel(frame: Frame)
	frame.BackgroundTransparency = 1
	for _, object in frame:GetDescendants() do
		if object:IsA("TextLabel") or object:IsA("TextButton") then
			local text = object :: any
			local heavy = text.Font == Enum.Font.GothamBold or text.Font == Enum.Font.GothamBlack
			text.FontFace = if heavy then FONT.BodyHeavy else FONT.Body
		end
	end
	local title = frame:FindFirstChild("Title")
	if title ~= nil and title:IsA("TextLabel") then
		title.FontFace = FONT.Display
		title.TextSize = 26
		title.TextColor3 = COLOR.Gold
	end
	local queue = frame:FindFirstChild("Queue")
	if queue ~= nil and queue:IsA("GuiObject") then
		queue.Visible = false
		for _, object in queue:GetDescendants() do
			if object:IsA("GuiButton") then
				object.Selectable = false
			end
		end
	end
end

local function buildRankedColumn(self: Play, root: Frame)
	local ranked = self._ranked
	if ranked == nil or not RankedModel.hasPlaylists(ranked) then
		return
	end
	local column = Kit.panel({ Name = "RankedColumn", Size = UDim2.fromOffset(RANKED_W, RANKED_H), Parent = root })
	local ok, panel = pcall(function()
		return ranked:CreatePanel({
			Parent = column,
			Position = UDim2.fromOffset(RANKED_PAD, RANKED_PAD),
		})
	end)
	if not ok or type(panel) ~= "table" or typeof(panel.Frame) ~= "Instance" then
		warn("[Menus] ranked panel failed: " .. tostring(panel))
		column:Destroy()
		return
	end
	themeRankedPanel(panel.Frame :: Frame)
	Create.new("UIScale", { Scale = RANKED_PANEL_SCALE, Parent = panel.Frame })
	self._rankedColumn = column
	self._rankedPanel = panel
	local changed = ranked.StatusChanged
	if type(changed) == "table" and type(changed.Connect) == "function" then
		table.insert(self._connections, changed:Connect(function()
			if root.Visible then
				refresh(self)
			end
		end))
	end
end

local function buildFeatured(self: Play, parent: Frame, view: PlaylistView): Card
	local card: Card
	local button = Kit.button({
		Name = view.Id,
		Variant = "Card",
		Size = UDim2.fromOffset(FEATURED_W, FEATURED_H),
		Accent = view.Accent,
		Parent = parent,
		OnActivate = function()
			pick(self, card)
		end,
	})
	local content = button.Content
	content.ClipsDescendants = true
	Common.blob(content, view.Accent, UDim2.new(1, -120, 0, 120), 300, 0, 21)
	Common.blob(content, COLOR.Accent2, UDim2.new(1, -40, 1, -30), 120, 0.1, 4)
	MenuIcons.create(content, "Shooter", COLOR.Ink, view.Accent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -120, 0, 120),
		Size = UDim2.fromOffset(150, 150),
		ZIndex = 3,
	})
	Common.chip(content, if view.Dev then "STUDIO" else "QUICK PLAY", view.Accent, COLOR.Ink, {
		Position = UDim2.fromOffset(34, 34),
		ZIndex = 3,
	})
	local title = Kit.title(content, string.upper(view.ModeName), 84, { Position = UDim2.fromOffset(32, 80), ZIndex = 3 })
	for _, child in title:GetChildren() do
		if child:IsA("GuiObject") then
			child.ZIndex = 4
		end
	end
	local chips = Create.frame({ Position = UDim2.fromOffset(34, 196), Size = UDim2.fromOffset(600, 34), ZIndex = 3, Parent = content })
	Create.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = chips,
	})
	for index, text in chipsFor(view) do
		Common.chip(chips, text, COLOR.InkSoft, COLOR.White, { LayoutOrder = index, ZIndex = 3 })
	end
	Kit.body({
		Position = UDim2.fromOffset(34, 248),
		Size = UDim2.fromOffset(FEATURED_W - 68, 90),
		TextSize = 24,
		TextWrapped = true,
		Text = view.Description,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 3,
		Parent = content,
	})
	local state = Create.label({
		Name = "State",
		Position = UDim2.fromOffset(34, FEATURED_H - 70),
		Size = UDim2.fromOffset(FEATURED_W - 300, 40),
		FontFace = FONT.BodyHeavy,
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
		Parent = content,
	})
	Kit.display({
		Name = "Go",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -34, 1, -22),
		Size = UDim2.fromOffset(240, 70),
		TextSize = 64,
		Text = "PLAY!",
		TextColor3 = view.Accent,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
		Parent = content,
	})
	local badge = Common.chip(content, "", COLOR.Accent2, COLOR.White, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -30, 0, 30),
		ZIndex = 5,
		Visible = false,
	})
	card = { Id = view.Id, Button = button, State = state, Badge = badge, View = view }
	return card
end

local function buildCard(self: Play, parent: Frame, view: PlaylistView, order: number): Card
	local card: Card
	local button = Kit.button({
		Name = view.Id,
		Variant = "Card",
		Size = UDim2.fromOffset(CARD_W, CARD_H),
		Accent = view.Accent,
		LayoutOrder = order,
		Parent = parent,
		OnActivate = function()
			pick(self, card)
		end,
	})
	local content = button.Content
	local stripe = Create.box(view.Accent, { Position = UDim2.fromOffset(14, 16), Size = UDim2.fromOffset(12, CARD_H - 32), ZIndex = 3, Parent = content })
	Create.corner().Parent = stripe
	Create.label({
		Name = "Name",
		Position = UDim2.fromOffset(42, 14),
		Size = UDim2.fromOffset(CARD_W - 60, 40),
		FontFace = FONT.Display,
		TextSize = 32,
		Text = string.upper(view.Name),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
		Parent = content,
	})
	Create.label({
		Name = "Players",
		Position = UDim2.fromOffset(42, 56),
		Size = UDim2.fromOffset(CARD_W - 60, 28),
		FontFace = FONT.BodyHeavy,
		TextSize = 20,
		TextColor3 = view.Accent,
		Text = table.concat(chipsFor(view), "  ·  "),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
		Parent = content,
	})
	local state = Create.label({
		Name = "State",
		Position = UDim2.fromOffset(42, 92),
		Size = UDim2.fromOffset(CARD_W - 60, 28),
		FontFace = FONT.BodyHeavy,
		TextSize = 18,
		TextColor3 = COLOR.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
		Parent = content,
	})
	local badge = Common.chip(content, "", COLOR.Accent2, COLOR.White, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, -12),
		TextSize = 17,
		Size = UDim2.fromOffset(0, 28),
		Rotation = 4,
		ZIndex = 5,
		Visible = false,
	})
	card = { Id = view.Id, Button = button, State = state, Badge = badge, View = view }
	return card
end

function Play.new(app: App, parent: Frame): Play
	local root = Create.frame({ Name = "Play", Size = UDim2.fromScale(1, 1), Visible = false, Parent = parent })
	local header = Common.header(app, root, "PLAY")
	local featuredHolder = Create.frame({ Name = "Featured", Size = UDim2.fromOffset(FEATURED_W, FEATURED_H), Parent = root })
	local grid = Create.frame({ Name = "Grid", Size = UDim2.fromOffset(2 * CARD_W + 16, 700), Parent = root })
	Create.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(CARD_W, CARD_H),
		CellPadding = UDim2.fromOffset(16, 16),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})

	local self: Play
	self = {
		Id = "Play",
		Root = root,
		Show = Play.Show,
		Hide = Play.Hide,
		Layout = Play.Layout,
		Step = Play.Step,
		DefaultFocus = Play.DefaultFocus,
		HandleBack = nil,
		HandleAdjust = nil,
		HandleTab = nil,
		Destroy = Play.Destroy,
		_app = app,
		_header = header,
		_featured = nil,
		_cards = {},
		_byId = {},
		_grid = grid,
		_room = nil :: any,
		_hints = nil :: any,
		_connections = {},
		_lastTick = 0,
		_ranked = nil,
		_rankedColumn = nil,
		_rankedPanel = nil,
		_rankedGate = RankedModel.gate(nil),
	}
	-- (Chat 27B) RankedController through the App (absent in older apps and in specs' fakes).
	local getRanked = (app :: any).GetRanked
	if type(getRanked) == "function" then
		local ok, ranked = pcall(getRanked)
		self._ranked = if ok then ranked else nil
	end

	local views = PlaylistModel.list(app.Studio, app.Availability)
	local order = 0
	for _, view in views do
		if view.Featured and self._featured == nil then
			local featured = buildFeatured(self, featuredHolder, view)
			self._featured = featured
			self._byId[view.Id] = featured
		else
			order += 1
			local card = buildCard(self, grid, view, order)
			table.insert(self._cards, card)
			self._byId[view.Id] = card
		end
	end
	-- PRIVATE ROOM entry (custom lobbies with a room code).
	self._room = Kit.button({
		Name = "PrivateRoom",
		Text = "PRIVATE ROOM",
		Sub = "Create a room or join one with a code",
		Icon = "Party",
		Variant = "Menu",
		Size = UDim2.fromOffset(CARD_W, CARD_H),
		TextSize = 30,
		LayoutOrder = 1000,
		Parent = grid,
		OnActivate = function()
			app.Cue("Select")
			app.Open("Room")
		end,
	})

	-- Navigation: featured <-> grid (two columns).
	local gridRoots: { GuiObject } = {}
	for _, card in self._cards do
		table.insert(gridRoots, card.Button.Root)
	end
	table.insert(gridRoots, self._room.Root)
	for index, object in gridRoots do
		local column = (index - 1) % 2
		object.NextSelectionLeft = if column == 1 then gridRoots[index - 1] else (if self._featured then self._featured.Button.Root else object)
		object.NextSelectionRight = if column == 0 then (gridRoots[index + 1] or object) else object
		object.NextSelectionUp = gridRoots[index - 2] or header.Back.Root
		object.NextSelectionDown = gridRoots[index + 2] or gridRoots[#gridRoots]
	end
	local featured = self._featured
	if featured ~= nil then
		featured.Button.Root.NextSelectionRight = gridRoots[1]
		featured.Button.Root.NextSelectionUp = header.Back.Root
		featured.Button.Root.NextSelectionDown = featured.Button.Root
		featured.Button.Root.NextSelectionLeft = featured.Button.Root
		header.Back.Root.NextSelectionDown = featured.Button.Root
	end

	self._hints = Common.hintRow(app, root, {
		{ Action = "Confirm", Text = "Search" },
		{ Action = "Back", Text = "Back" },
	})
	table.insert(self._connections, app.QueueChanged:Connect(function()
		if root.Visible then
			refresh(self)
		end
	end))
	buildRankedColumn(self, root)
	refresh(self)
	return self
end

function Play.Layout(self: Play, size: Vector2, compact: boolean)
	local margin = Common.margin(compact)
	self._header:Layout(size, compact)
	local top = if compact then margin * 0.6 + 76 else margin * 0.7 + 120
	local available = size.Y - top - margin * 1.2
	local featuredHolder = self.Root:FindFirstChild("Featured") :: Frame
	local rows = math.ceil((#self._cards + 1) / 2)
	local gridHeight = rows * CARD_H + (rows - 1) * 16
	local column = self._rankedColumn
	local gridWidth = 2 * CARD_W + 16
	-- (Chat 27B) the RANKED column is a third column when ranked playlists exist.
	local contentWidth = FEATURED_W + COLUMN_GAP + gridWidth + (if column ~= nil then COLUMN_GAP + RANKED_W else 0)
	local scale = math.min(
		1,
		available / math.max(FEATURED_H, gridHeight, if column ~= nil then RANKED_H else 0),
		(size.X - 2 * margin - 10) / contentWidth
	)
	local scaled: { GuiObject } = { featuredHolder, self._grid }
	if column ~= nil then
		table.insert(scaled, column)
	end
	for _, object in scaled do
		local found = object:FindFirstChildOfClass("UIScale")
		local uiScale: UIScale = if found ~= nil then found else Create.new("UIScale", { Parent = object })
		uiScale.Scale = scale
	end
	Common.place(featuredHolder, UDim2.fromOffset(margin, top))
	Common.place(self._grid, UDim2.fromOffset(margin + (FEATURED_W + COLUMN_GAP) * scale, top))
	if column ~= nil then
		Common.place(column, UDim2.fromOffset(margin + (FEATURED_W + COLUMN_GAP + gridWidth + COLUMN_GAP) * scale, top))
	end
	self._hints:Layout(size, compact)
end

function Play.Show(self: Play)
	self.Root.Visible = true
	-- Availability may have changed (a refused join marks SOON).
	refresh(self)
	local panel = self._rankedPanel
	if panel ~= nil then
		pcall(function()
			panel:Refresh()
		end)
	end
	Common.enter(self.Root:FindFirstChild("Featured") :: Frame, Vector2.new(-70, 0))
	Common.enter(self._grid, Vector2.new(70, 0))
	local column = self._rankedColumn
	if column ~= nil then
		Common.enter(column, Vector2.new(70, 0))
	end
end

function Play.Hide(self: Play)
	self.Root.Visible = false
end

function Play.Step(self: Play, _dt: number, now: number)
	-- The searching clock ticks once per second.
	if now - self._lastTick >= 0.5 then
		self._lastTick = now
		local queue = self._app.Queue
		-- (Chat 27B) the ranked lockout counts down on the ranked cards too.
		if queue.Phase ~= "Idle" or self._rankedGate.LockoutSeconds > 0 then
			refresh(self)
		end
	end
end

-- (Chat 27B) Specs / dev: the mounted ranked panel (nil without ranked playlists).
function Play.GetRankedPanel(self: Play): any?
	return self._rankedPanel
end

function Play.DefaultFocus(self: Play): GuiObject?
	local featured = self._featured
	if featured ~= nil then
		return featured.Button.Root
	end
	local first = self._cards[1]
	return if first ~= nil then first.Button.Root else self._room.Root
end

function Play.Destroy(self: Play)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	local panel = self._rankedPanel
	self._rankedPanel = nil
	if panel ~= nil then
		pcall(function()
			panel:Destroy()
		end)
	end
	self._hints:Destroy()
	self.Root:Destroy()
end

return Play
