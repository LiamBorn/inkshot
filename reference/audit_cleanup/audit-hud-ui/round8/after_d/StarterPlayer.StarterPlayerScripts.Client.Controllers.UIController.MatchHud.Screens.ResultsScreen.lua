--!strict
--[[
	ResultsScreen — the round's results board (designer ResultsScreen; Documentation/WAVE_H.md §3.4), the last
	part of the round end (Chat 43): MatchHud/RoundEnd opens it after the judge (JudgingScreen) and renders it
	frame by frame from Models/ResultsTimeline.board, on the same clock as the results cues:

	  b 0     the board fades / slides in with the team bar at the final split; the banner (Title + Splat +
	          Drop1-3) stamps in: VICTORY! / DEFEAT / DRAW! ("<TEAM> WINS!" for players who were not in the
	          round) on a splat in the winner's ink (the jingle plays on the same frame)
	  b 0.15  the WIN crown pops on the winner's side, the loser's name and number dim
	  b 0.35  the rows slide in, best first, both teams together (copies of Row5 past five, compressed; column
	          headers; YOU / MVP / LEFT tags; leavers keep their row)
	  ~1.4    the XP panel (players in the round: "+120 XP  +40 COINS" counting up, the level bar filling from
	          before the round, the level badge; a previous round's reward never shows) and LOBBY fade in
	(Chat 41) the stat columns from Models/ResultsColumns. Everything recolours when the inks change.

	Motion without CanvasGroups: every animated part has a fade group (its authored transparencies, captured
	once at bind time; the screen shows with no UiScreens transition, so only this module writes them);
	positions move by offsets from the parts' homes; pops are UIScales ("ResultsSeq"). A redraw (a leaver's
	record gone, new inks, the reward arriving) never restarts the board.

	API (MatchHud / RoundEnd):
	  ResultsScreen.new(gui, store, onLobby?)    :GetButtons()
	  :Refresh() -> Board?     rebuilds the board from the store when the results / roster / inks / reward changed
	  :Begin()                 a new board: every part hidden, ready for b = 0
	  :Render(frame, info, device?)   one board frame (ResultsTimeline.board)
	  :NoteResults()           MatchResults arrived: a reward already in the store is a previous round's
	  :GetXp() -> XpData       :GetBoard() -> Board?
	  :Step()                  (specs) the settled board at once     :Inspect()   :Destroy()
]]

local GuiService = game:GetService("GuiService")

local Format = require(script.Parent.Parent.Parent.ViewModels.Format)
local ResultsBoard = require(script.Parent.Parent.Models.ResultsBoard)
local ResultsColumns = require(script.Parent.Parent.Models.ResultsColumns)
local ResultsTimeline = require(script.Parent.Parent.Models.ResultsTimeline)
local Store = require(script.Parent.Parent.Store)
local Ui = require(script.Parent.Parent.Ui)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)

type Store = Store.Store
type Board = ResultsBoard.Board
type Row = ResultsBoard.Row

-- A part's authored transparencies (captured once) and its current alpha (0 hidden .. 1 authored).
type FadeEntry = { Instance: Instance, Property: string, Base: number }
type FadeGroup = { Entries: { FadeEntry }, ByInstance: { [Instance]: { [string]: FadeEntry } }, Alpha: number }

type RowView = {
	Frame: GuiObject,
	Name: GuiObject?,
	Kills: GuiObject?,
	Assists: GuiObject?,
	Deaths: GuiObject?,
	Score: GuiObject?,
	Unit: GuiObject?,
	Fill: GuiObject?,
	FillHeight: UDim,
	Highlight: UIStroke?,
	HighlightBase: { Color: Color3, Transparency: number }?,
	You: GuiObject?,
	Tag: GuiObject?,
	Group: FadeGroup,
	Home: UDim2,
}

type TeamView = {
	Frame: GuiObject?,
	Rows: { RowView },
	Template: GuiObject?,
	Homes: { { Position: UDim2, Size: UDim2, Visible: boolean } }, -- (2026-11-14) + Visible: Destroy puts the rows back
	Header: GuiObject?,
	HeaderGroup: FadeGroup?,
	Shown: number,
	Side: number, -- -1 the left team (slides in from the left), 1 the right team
}

type BannerPart = { Object: GuiObject, Scale: UIScale, Drop: boolean }

export type XpData = {
	Fresh: boolean, -- a reward of this round is known
	Gained: number,
	Coins: number,
	Level: number?,
	ToNext: number,
	From: number, -- the bar's fraction before the round's XP
	To: number, -- the bar's fraction now
	LeveledUp: boolean,
}

type Fields = {
	_gui: ScreenGui,
	_store: Store,
	_root: Instance,
	_board: Board?,
	_boardKey: string,
	_colorVersion: number,
	_title: GuiObject?,
	_splat: ImageLabel?,
	_drops: { ImageLabel },
	_banner: { BannerPart },
	_bannerGroup: FadeGroup,
	_coverage: GuiObject?,
	_coverageHome: UDim2,
	_barGroup: FadeGroup,
	_leftName: GuiObject?,
	_rightName: GuiObject?,
	_leftScore: GuiObject?,
	_rightScore: GuiObject?,
	_scoreColor: Color3,
	_leftFill: GuiObject?,
	_rightFill: GuiObject?,
	_winBadge: GuiObject?,
	_crownGroup: FadeGroup,
	_crownScale: UIScale?,
	_left: TeamView,
	_right: TeamView,
	_xp: GuiObject?,
	_xpGroup: FadeGroup,
	_xpData: XpData?,
	_levelBadge: GuiObject?,
	_lobby: GuiButton?,
	_lobbyGroup: FadeGroup,
	_onLobby: (() -> ())?,
	_connections: { RBXScriptConnection },
	_staleReward: any?,
	_frame: ResultsTimeline.BoardFrame?,
	_lobbyShown: boolean,
	_levelPopped: boolean,
}

local ResultsScreen = {}
ResultsScreen.__index = ResultsScreen

export type ResultsScreen = typeof(setmetatable({} :: Fields, ResultsScreen))

local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 206, 46)
local GREY = Color3.fromRGB(150, 148, 160)
local NEUTRAL = Color3.fromRGB(170, 168, 184) -- no winner: the splat of a draw
local DIM_TO = Color3.fromRGB(96, 94, 110)
local DIM_AMOUNT = 0.55
local LEFT_TEXT = Color3.fromRGB(196, 194, 206)
local ROW_GAP = 0.21 -- authored row spacing (5 rows)
local ROW_HEIGHT = 0.16
local MAX_ROWS = 12
local SCALE_NAME = "ResultsSeq"
-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) RUNTIME marks what this binder makes on the screen (Destroy
-- removes them); ownScale is Ui.scaleOf that marks a scale it had to add
local RUNTIME = "ResultsRuntime"
local function mark(instance: any): any
	instance:SetAttribute(RUNTIME, true)
	return instance
end
local function ownScale(object: Instance, name: string): UIScale
	local had = object:FindFirstChild(name)
	local scale = Ui.scaleOf(object, name)
	if had == nil then
		mark(scale)
	end
	return scale
end

------------------------------------------------------------------------------------------------
-- Fade groups
------------------------------------------------------------------------------------------------

local function record(group: FadeGroup, instance: Instance, property: string, value: number)
	if value >= 1 then
		return -- invisible as authored: nothing to fade
	end
	local entry: FadeEntry = { Instance = instance, Property = property, Base = value }
	table.insert(group.Entries, entry)
	local map = group.ByInstance[instance]
	if map == nil then
		map = {}
		group.ByInstance[instance] = map
	end
	(map :: { [string]: FadeEntry })[property] = entry
end

local function captureInto(group: FadeGroup, item: Instance)
	if item:IsA("GuiObject") then
		record(group, item, "BackgroundTransparency", item.BackgroundTransparency)
		if item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox") then
			local text = item :: any
			record(group, item, "TextTransparency", text.TextTransparency)
			record(group, item, "TextStrokeTransparency", text.TextStrokeTransparency)
		elseif item:IsA("ImageLabel") or item:IsA("ImageButton") then
			record(group, item, "ImageTransparency", (item :: any).ImageTransparency)
		end
	elseif item:IsA("UIStroke") then
		record(group, item, "Transparency", item.Transparency)
	elseif item.ClassName == "UIShadow" then
		local ok, value = pcall(function(): any
			return (item :: any).Transparency
		end)
		if ok and type(value) == "number" then
			record(group, item, "Transparency", value)
		end
	end
end

local function fadeGroup(roots: { any }, exclude: { any }?): FadeGroup
	local group: FadeGroup = { Entries = {}, ByInstance = {}, Alpha = 1 }
	local function skipped(item: Instance): boolean
		if exclude == nil then
			return false
		end
		for _, root in exclude do
			if item == root or item:IsDescendantOf(root) then
				return true
			end
		end
		return false
	end
	for _, root in roots do
		if root ~= nil and not skipped(root) then
			captureInto(group, root)
			for _, item in root:GetDescendants() do
				if not skipped(item) then
					captureInto(group, item)
				end
			end
		end
	end
	return group
end

local function setAlpha(group: FadeGroup, alpha: number, force: boolean?)
	local value = if alpha ~= alpha then 0 else math.clamp(alpha, 0, 1)
	if not force and group.Alpha == value then
		return
	end
	group.Alpha = value
	local hidden = 1 - value
	for _, entry in group.Entries do
		if entry.Instance.Parent ~= nil then
			(entry.Instance :: any)[entry.Property] = entry.Base + (1 - entry.Base) * hidden
		end
	end
end

-- A value the screen sets itself (the YOU row's highlight): the group fades it from the new base.
local function setBase(group: FadeGroup, instance: Instance, property: string, value: number)
	local map = group.ByInstance[instance]
	local entry = if map ~= nil then map[property] else nil
	if entry ~= nil then
		entry.Base = value
	elseif value < 1 then
		record(group, instance, property, value)
	end
	(instance :: any)[property] = value + (1 - value) * (1 - group.Alpha)
end

------------------------------------------------------------------------------------------------
-- Rows (Chat 34 / 41 layout)
------------------------------------------------------------------------------------------------

local function rowView(frame: GuiObject): RowView
	local bg = Ui.find(frame, "Background_Frame") or frame
	local fill = Ui.gui(bg, "TurfBar.TurfFill")
	local middle = Ui.find(bg, "MiddleBar_Frame")
	local stroke = if middle ~= nil then middle:FindFirstChildOfClass("UIStroke") else nil
	return {
		Frame = frame,
		Name = Ui.gui(bg, "PlayerName"),
		Kills = Ui.gui(bg, "Splats"),
		Assists = Ui.gui(bg, "Assists"),
		Deaths = Ui.gui(bg, "Deaths"),
		Score = Ui.gui(bg, "Turf"),
		Unit = Ui.gui(bg, "TurfUnit"),
		Fill = fill,
		FillHeight = if fill ~= nil then fill.Size.Y else UDim.new(1, 0),
		Highlight = stroke,
		HighlightBase = if stroke ~= nil then { Color = stroke.Color, Transparency = stroke.Transparency } else nil,
		You = Ui.gui(frame, "YouBadge"),
		Tag = Ui.gui(frame, "TagBadge"),
		Group = { Entries = {}, ByInstance = {}, Alpha = 1 }, -- captured once the row is complete
		Home = frame.Position,
	}
end

-- (Chat 41) Puts a row element on its ResultsColumns column (x only; the designer's height and line stay).
local function placeColumn(object: GuiObject?, entry: ResultsColumns.Column)
	if object == nil then
		return
	end
	object.AnchorPoint = Vector2.new(0.5, object.AnchorPoint.Y)
	object.Position = UDim2.new(entry.Center, 0, object.Position.Y.Scale, object.Position.Y.Offset)
	object.Size = UDim2.new(entry.Width, 0, object.Size.Y.Scale, object.Size.Y.Offset)
end

-- Adds the assists column and the YOU / tag badges to a row frame (once) and lays the stat columns out.
local function prepareRow(frame: GuiObject, youTemplate: GuiObject?)
	local bg = Ui.find(frame, "Background_Frame") or frame
	local kills = Ui.gui(bg, "Splats")
	local deaths = Ui.gui(bg, "Deaths")
	if kills ~= nil and Ui.find(bg, "Assists") == nil then
		local assists = kills:Clone()
		assists.Name = "Assists"
		mark(assists)
		assists.Parent = bg
	end
	-- (Chat 41) SCORE "P" | K | A | D with clear gaps (Chat 34's assists column had pushed K against the "P")
	local columns = ResultsColumns.layout()
	local score = Ui.gui(bg, "Turf")
	placeColumn(score, columns.Score)
	if score ~= nil and score:IsA("TextLabel") then
		score.TextXAlignment = Enum.TextXAlignment.Right
	end
	placeColumn(Ui.gui(bg, "TurfUnit"), columns.Unit)
	placeColumn(Ui.gui(bg, "TurfBar"), columns.Bar)
	placeColumn(kills, columns.Kills)
	placeColumn(Ui.gui(bg, "Assists"), columns.Assists)
	placeColumn(deaths, columns.Deaths)
	if youTemplate ~= nil and Ui.find(frame, "YouBadge") == nil then
		local you = youTemplate:Clone()
		mark(you)
		you.Parent = frame
	end
	local you = Ui.gui(frame, "YouBadge")
	if you ~= nil and Ui.find(frame, "TagBadge") == nil then
		local tag = you:Clone()
		tag.Name = "TagBadge"
		mark(tag)
		tag.Parent = frame
	end
end

local function teamView(frame: GuiObject?, youTemplate: GuiObject?, side: number): TeamView
	local view: TeamView =
		{ Frame = frame, Rows = {}, Template = nil, Homes = {}, Header = nil, HeaderGroup = nil, Shown = 0, Side = side }
	if frame == nil then
		return view
	end
	for index = 1, 5 do
		local row = Ui.gui(frame, "Row" .. index)
		if row ~= nil then
			prepareRow(row, youTemplate)
			table.insert(view.Rows, rowView(row))
			table.insert(view.Homes, { Position = row.Position, Size = row.Size, Visible = row.Visible })
		end
	end
	local last = view.Rows[#view.Rows]
	view.Template = if last ~= nil then last.Frame else nil
	-- Every row up front: copies made while the screen animates would copy transient transparencies.
	if last ~= nil then
		while #view.Rows < MAX_ROWS do
			local copy = last.Frame:Clone()
			copy.Name = "Row" .. (#view.Rows + 1)
			copy.Visible = false
			mark(copy)
			copy.Parent = frame
			table.insert(view.Rows, rowView(copy))
		end
	end
	-- Column headers: copies of the stat labels above the first row.
	local first = view.Rows[1]
	if first ~= nil then
		local header = first.Frame:Clone()
		header.Name = "Header"
		for _, child in header:GetDescendants() do
			if child:IsA("GuiObject") and child.Name ~= "Background_Frame" then
				local keep = child.Name == "Splats" or child.Name == "Assists" or child.Name == "Deaths" or child.Name == "Turf"
				if not keep then
					child.Visible = false
				end
			end
			if child:IsA("UIStroke") and child.Parent ~= nil and (child.Parent.Name == "BarHolder_Image" or child.Parent.Name == "MiddleBar_Frame") then
				child.Enabled = false
			end
		end
		local bg = Ui.find(header, "Background_Frame")
		local holder = Ui.gui(bg, "BarHolder_Image")
		if holder ~= nil then
			holder.BackgroundTransparency = 1
		end
		for name, text in { Splats = "K", Assists = "A", Deaths = "D", Turf = "SCORE" } :: { [string]: string } do
			local label = Ui.find(bg, name)
			if label ~= nil and label:IsA("TextLabel") then
				label.Text = text
				label.TextColor3 = Color3.fromRGB(200, 198, 214)
				label.Position = UDim2.new(label.Position.X.Scale, 0, 0.5, 0)
			end
		end
		header.Position = UDim2.new(first.Frame.Position.X.Scale, 0, -0.05, 0)
		header.Size = UDim2.new(first.Frame.Size.X.Scale, 0, 0.09, 0)
		mark(header)
		header.Parent = frame
		view.Header = header
		view.HeaderGroup = fadeGroup({ header })
	end
	for _, row in view.Rows do
		row.Group = fadeGroup({ row.Frame })
	end
	return view
end

------------------------------------------------------------------------------------------------
-- Construction
------------------------------------------------------------------------------------------------

function ResultsScreen.new(gui: ScreenGui, store: Store, onLobby: (() -> ())?): ResultsScreen
	local root = gui:FindFirstChild("Screen") or gui
	local board = Ui.find(root, "Board")
	local youTemplate = Ui.gui(board, "LeftTeam.Row2.YouBadge") or Ui.gui(board, "RightTeam.Row2.YouBadge")
	local drops: { ImageLabel } = {}
	for _, name in { "Drop1", "Drop2", "Drop3" } do
		local drop = Ui.image(board, name)
		if drop ~= nil then
			table.insert(drops, drop)
		end
	end
	local title = Ui.gui(board, "Title")
	local splat = Ui.image(board, "Splat")
	local banner: { BannerPart } = {}
	for _, part in { title, splat } :: { GuiObject? } do
		if part ~= nil then
			table.insert(banner, { Object = part, Scale = ownScale(part, SCALE_NAME), Drop = false })
		end
	end
	for _, drop in drops do
		table.insert(banner, { Object = drop :: GuiObject, Scale = ownScale(drop, SCALE_NAME), Drop = true })
	end
	local coverage = Ui.gui(board, "Coverage")
	local winBadge = Ui.gui(board, "Coverage.WinBadge")
	local leftScore = Ui.gui(board, "Coverage.LeftPercent")
	local scoreLabel = Ui.textLabel(leftScore)
	local xp = Ui.gui(board, "Xp")
	local lobbyFound = Ui.find(board, "LobbyBtn")
	local lobby: GuiButton? = if lobbyFound ~= nil and lobbyFound:IsA("GuiButton") then lobbyFound else nil
	local fields: Fields = {
		_gui = gui,
		_store = store,
		_root = root,
		_board = nil,
		_boardKey = "",
		_colorVersion = -1,
		_title = title,
		_splat = splat,
		_drops = drops,
		_banner = banner,
		_bannerGroup = fadeGroup({ title, splat, drops[1], drops[2], drops[3] }),
		_coverage = coverage,
		_coverageHome = if coverage ~= nil then coverage.Position else UDim2.new(),
		_barGroup = fadeGroup({ coverage }, if winBadge ~= nil then { winBadge } else nil),
		_leftName = Ui.gui(board, "Coverage.LeftName"),
		_rightName = Ui.gui(board, "Coverage.Background_Frame.RightName"),
		_leftScore = leftScore,
		_rightScore = Ui.gui(board, "Coverage.Background_Frame.RightPercent"),
		_scoreColor = if scoreLabel ~= nil then scoreLabel.TextColor3 else WHITE,
		_leftFill = Ui.gui(board, "Coverage.Background_Frame.LeftFill"),
		_rightFill = Ui.gui(board, "Coverage.Background_Frame.RightFill"),
		_winBadge = winBadge,
		_crownGroup = fadeGroup({ winBadge }),
		_crownScale = if winBadge ~= nil then ownScale(winBadge, SCALE_NAME) else nil,
		_left = teamView(Ui.gui(board, "LeftTeam"), youTemplate, -1),
		_right = teamView(Ui.gui(board, "RightTeam"), youTemplate, 1),
		_xp = xp,
		_xpGroup = fadeGroup({ xp }),
		_xpData = nil,
		_levelBadge = Ui.gui(xp, "LevelBadge"),
		_lobby = lobby,
		_lobbyGroup = fadeGroup({ lobby }),
		_onLobby = onLobby,
		_connections = {},
		_staleReward = nil,
		_frame = nil,
		_lobbyShown = false,
		_levelPopped = false,
	}
	local self = setmetatable(fields, ResultsScreen)
	if lobby ~= nil then
		local hadScale = lobby:FindFirstChild("UiFxScale")
		local handle = UiFx.Button(lobby, { Sound = UiFx.Sounds.Confirm })
		-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) the scale UiFx adds to the button is this bind's: Destroy removes it
		local madeScale = if hadScale == nil then lobby:FindFirstChild("UiFxScale") else nil
		if madeScale ~= nil then
			mark(madeScale)
		end
		table.insert(
			self._connections,
			(handle.Activated :: any):Connect(function()
				local callback = self._onLobby
				if callback ~= nil then
					callback()
				end
			end)
		)
	end
	return self
end

function ResultsScreen.GetButtons(self: ResultsScreen): { GuiButton }
	return if self._lobby ~= nil then { self._lobby :: GuiButton } else {}
end

function ResultsScreen.GetBoard(self: ResultsScreen): Board?
	return self._board
end

------------------------------------------------------------------------------------------------
-- Static content (redrawn when the results, the roster, the inks or the reward change)
------------------------------------------------------------------------------------------------

-- Rows for `count` participants: authored rows, then copies of the last one; compressed past five.
local function ensureRows(team: TeamView, count: number)
	local frame = team.Frame
	local template = team.Template
	if frame == nil or template == nil then
		return
	end
	while #team.Rows < math.min(count, MAX_ROWS) do
		local copy = (template :: GuiObject):Clone()
		copy.Name = "Row" .. (#team.Rows + 1)
		mark(copy)
		copy.Parent = frame
		local view = rowView(copy)
		view.Group = fadeGroup({ copy })
		table.insert(team.Rows, view)
	end
	local shown = math.min(count, #team.Rows)
	team.Shown = shown
	local gap = if shown > 5 then 1 / shown else ROW_GAP
	local height = if shown > 5 then gap * (ROW_HEIGHT / ROW_GAP) else ROW_HEIGHT
	local first = team.Homes[1]
	for index, row in team.Rows do
		row.Frame.Visible = index <= shown
		if index <= shown then
			local x = if first ~= nil then first.Position.X.Scale else 0.5
			local y = if shown > 5 then (index - 0.5) * gap else (if team.Homes[index] ~= nil then team.Homes[index].Position.Y.Scale else (index - 0.5) * gap)
			row.Home = UDim2.new(x, 0, y, 0)
			row.Frame.Position = row.Home
			row.Frame.Size = UDim2.new(if first ~= nil then first.Size.X.Scale else 1, 0, height, 0)
		end
	end
end

local function badge(target: GuiObject?, text: string?, color: Color3?)
	if target == nil then
		return
	end
	target.Visible = text ~= nil
	if text ~= nil then
		local label = target:FindFirstChildWhichIsA("TextLabel", true)
		if label ~= nil then
			label.Text = text
		end
		if color ~= nil then
			target.BackgroundColor3 = color
		end
	end
end

local function drawRow(view: RowView, row: Row, color: Color3)
	Ui.setText(view.Name, row.Name)
	Ui.setText(view.Kills, Format.thousands(row.Kills))
	Ui.setText(view.Assists, Format.thousands(row.Assists))
	Ui.setText(view.Deaths, Format.thousands(row.Deaths))
	Ui.setText(view.Score, Format.thousands(row.Score))
	local textColor = if row.Left then LEFT_TEXT elseif row.IsLocal then Color3.fromRGB(255, 236, 120) else WHITE
	for _, label in { view.Name, view.Kills, view.Assists, view.Deaths, view.Score, view.Unit } :: { GuiObject? } do
		Ui.setTextColor(label, textColor)
	end
	local fill = view.Fill
	if fill ~= nil then
		fill.BackgroundColor3 = if row.Left then GREY else color
		fill.AnchorPoint = Vector2.new(0, 0.5)
		fill.Position = UDim2.fromScale(0, 0.5)
		fill.Size = UDim2.new(math.max(0.02, row.ScoreRatio), 0, view.FillHeight.Scale, view.FillHeight.Offset)
	end
	local stroke = view.Highlight
	local base = view.HighlightBase
	if stroke ~= nil and base ~= nil then
		stroke.Color = if row.IsLocal then color:Lerp(WHITE, 0.4) else base.Color
		setBase(view.Group, stroke, "Transparency", if row.IsLocal then 0 else base.Transparency)
	end
	badge(view.You, if row.IsLocal then "YOU" else nil, WHITE)
	local tag: string? = if row.Left then "LEFT" elseif row.Mvp then "MVP" else nil
	badge(view.Tag, tag, if row.Left then GREY else GOLD)
	if view.Tag ~= nil and view.You ~= nil then
		local you = view.You :: GuiObject
		local home = you:GetAttribute("HudHome")
		if typeof(home) ~= "UDim2" then
			-- clear of the name column (long names reach the authored badge spot)
			home = you.Position + UDim2.fromScale(0.02, 0)
			you:SetAttribute("HudHome", home)
			you.Position = home :: UDim2
		end
		-- both tags: the second sits right of YOU
		(view.Tag :: GuiObject).Position = if row.IsLocal and tag ~= nil
			then (home :: UDim2) + UDim2.fromScale(you.Size.X.Scale * 1.1, 0)
			else home :: UDim2
	end
end

local function drawTeam(team: TeamView, rows: { Row }, color: Color3)
	ensureRows(team, #rows)
	for index, view in team.Rows do
		local row = rows[index]
		if row ~= nil and view.Frame.Visible then
			drawRow(view, row, color)
		end
	end
end

function ResultsScreen._winnerColor(self: ResultsScreen, board: Board): Color3
	if board.Left.Won then
		return self._store:TeamColor(board.Left.TeamId)
	elseif board.Right.Won then
		return self._store:TeamColor(board.Right.TeamId)
	end
	return NEUTRAL
end

-- Writes `board`'s static content: texts, colours, the final team bar, rows. The animated parts follow
-- the board frames (Render).
function ResultsScreen.Draw(self: ResultsScreen, board: Board)
	local store = self._store
	self._board = board
	self._colorVersion = store.ColorVersion
	local leftColor = store:TeamColor(board.Left.TeamId)
	local rightColor = store:TeamColor(board.Right.TeamId)
	Ui.setText(self._title, board.Title)
	local winnerColor = self:_winnerColor(board)
	local splat = self._splat
	if splat ~= nil then
		splat.ImageColor3 = winnerColor
	end
	for _, drop in self._drops do
		drop.ImageColor3 = winnerColor
	end
	Ui.setText(self._leftName, string.upper(board.Left.Name))
	Ui.setText(self._rightName, string.upper(board.Right.Name))
	Ui.setText(self._leftScore, Format.thousands(board.Left.Score))
	Ui.setText(self._rightScore, Format.thousands(board.Right.Score))
	local share = math.clamp(board.ScoreShare, 0, 1)
	local leftFill, rightFill = self._leftFill, self._rightFill
	if leftFill ~= nil and rightFill ~= nil then
		leftFill.AnchorPoint = Vector2.new(0, 0.5)
		rightFill.AnchorPoint = Vector2.new(1, 0.5)
		leftFill.Position = UDim2.new(0, 0, leftFill.Position.Y.Scale, 0)
		rightFill.Position = UDim2.new(1, 0, rightFill.Position.Y.Scale, 0)
		leftFill.BackgroundColor3 = leftColor
		rightFill.BackgroundColor3 = rightColor
		leftFill.Size = UDim2.new(share, 0, leftFill.Size.Y.Scale, leftFill.Size.Y.Offset)
		rightFill.Size = UDim2.new(1 - share, 0, rightFill.Size.Y.Scale, rightFill.Size.Y.Offset)
	end
	local win = self._winBadge
	if win ~= nil then
		win.Visible = board.Left.Won or board.Right.Won
		win.Position = UDim2.new(if board.Right.Won then 0.741 else 0.259, 0, win.Position.Y.Scale, 0)
	end
	drawTeam(self._left, board.Left.Rows, leftColor)
	drawTeam(self._right, board.Right.Rows, rightColor)
	self:_drawXp()
end

local function numberOf(value: any): number?
	return if type(value) == "number" and value == value then value else nil
end

-- The XP panel's numbers: this round's reward (never a previous round's) and the profile's level bar.
-- (2026-11-13, audit client_ui_hud#9) RewardGranted names its match: when the reward and the results both carry a
-- MatchId, the reward counts exactly when they match, whichever arrived first; else the old rule (NoteResults).
function ResultsScreen.GetXp(self: ResultsScreen): XpData
	local store = self._store
	local reward: any = store.Reward
	local results: any = store.Results
	local rewardMatch = if reward ~= nil then reward.MatchId else nil
	local resultsMatch = if results ~= nil then results.MatchId else nil
	local fresh = if type(rewardMatch) == "string" and type(resultsMatch) == "string"
		then rewardMatch == resultsMatch
		else reward ~= nil and reward ~= self._staleReward
	local profile = store.Profile
	local gained = if fresh then math.max(0, numberOf(reward.Xp) or 0) else 0
	local coins = if fresh then math.max(0, numberOf(reward.Currency) or 0) else 0
	local level = if profile ~= nil then numberOf(profile.Level) else nil
	local inLevel = if profile ~= nil then math.max(0, numberOf(profile.Xp) or 0) else 0
	local toNext = if profile ~= nil then math.max(0, numberOf(profile.XpToNextLevel) or 0) else 0
	local leveledUp = fresh and reward.LeveledUp == true
	local to = if toNext > 0 then math.clamp(inLevel / toNext, 0, 1) else 0
	local from = if leveledUp then 0 elseif toNext > 0 then math.clamp((inLevel - gained) / toNext, 0, 1) else 0
	return {
		Fresh = fresh,
		Gained = gained,
		Coins = coins,
		Level = level,
		ToNext = math.max(0, toNext - inLevel),
		From = from,
		To = to,
		LeveledUp = leveledUp,
	}
end

function ResultsScreen._drawXp(self: ResultsScreen)
	local xp = self._xp
	local data = self:GetXp()
	self._xpData = data
	if xp == nil then
		return
	end
	Ui.setText(Ui.find(xp, "LevelBadge.Level"), if data.Level ~= nil then tostring(math.floor(data.Level :: number)) else "?")
	Ui.setText(
		Ui.find(xp, "Background_Frame.XpToNext"),
		if self._store.Profile ~= nil and data.ToNext > 0 then Format.thousands(data.ToNext) .. " XP To Next Level!" else ""
	)
	local fill = Ui.gui(xp, "Background_Frame.XpBar.XpFill")
	if fill ~= nil then
		fill.AnchorPoint = Vector2.new(0, 0.5)
		fill.Position = UDim2.new(0, 0, fill.Position.Y.Scale, 0)
		fill.BackgroundColor3 = self._store:TeamColor(self._store:LocalTeam())
	end
end

-- The XP panel at count progress `count` (0..1): "+N XP  +M COINS" counting up, the bar filling.
function ResultsScreen._writeXpCount(self: ResultsScreen, count: number)
	local xp = self._xp
	local data = self._xpData
	if xp == nil or data == nil then
		return
	end
	local u = math.clamp(count, 0, 1)
	local eased = 1 - (1 - u) * (1 - u) * (1 - u)
	local gained = "+" .. Format.thousands(math.floor(data.Gained * eased + 0.5)) .. " XP"
	if data.Coins > 0 then
		gained ..= "   +" .. Format.thousands(math.floor(data.Coins * eased + 0.5)) .. " COINS"
	end
	Ui.setText(Ui.find(xp, "Background_Frame.XpGained"), gained)
	local fill = Ui.gui(xp, "Background_Frame.XpBar.XpFill")
	if fill ~= nil then
		local fraction = data.From + (data.To - data.From) * eased
		fill.Size = UDim2.new(fraction, 0, fill.Size.Y.Scale, fill.Size.Y.Offset)
	end
end

-- Rebuilds the board when the results (or the roster, the inks, the reward) changed; the current board.
function ResultsScreen.Refresh(self: ResultsScreen): Board?
	local store = self._store
	local results = store.Results
	if results == nil then
		return self._board
	end
	local key = results.MatchId .. "|" .. tostring(store.RosterVersion)
	if key ~= self._boardKey or store.ColorVersion ~= self._colorVersion then
		self._boardKey = key
		local board = ResultsBoard.build(results, store.Player.CombatantId, store:LocalTeam(), function(id: number): string
			return store:Name(id)
		end, function(teamId: number): string
			return store:TeamName(teamId)
		end)
		self:Draw(board)
		self._frame = nil -- the next Render writes everything again
	else
		local data = self._xpData
		local now = self:GetXp()
		if data == nil or data.Fresh ~= now.Fresh or data.Gained ~= now.Gained or data.Level ~= now.Level or data.To ~= now.To then
			self:_drawXp()
			self._frame = nil
		end
	end
	return self._board
end

-- MatchResults arrived: the reward in the store (if any) belongs to an earlier round.
function ResultsScreen.NoteResults(self: ResultsScreen)
	self._staleReward = self._store.Reward
end

------------------------------------------------------------------------------------------------
-- Board frames
------------------------------------------------------------------------------------------------

-- A new board: every part hidden, ready for b = 0.
function ResultsScreen.Begin(self: ResultsScreen)
	self._frame = nil
	self._lobbyShown = false
	self._levelPopped = false
	setAlpha(self._bannerGroup, 0, true)
	setAlpha(self._barGroup, 0, true)
	setAlpha(self._crownGroup, 0, true)
	setAlpha(self._xpGroup, 0, true)
	setAlpha(self._lobbyGroup, 0, true)
	for _, team in { self._left, self._right } do
		if team.HeaderGroup ~= nil then
			setAlpha(team.HeaderGroup :: FadeGroup, 0, true)
		end
		for _, row in team.Rows do
			setAlpha(row.Group, 0, true)
		end
	end
	local lobby = self._lobby
	if lobby ~= nil then
		if GuiService.SelectedObject == lobby then
			GuiService.SelectedObject = nil
		end
		lobby.Visible = false
	end
end

local function dimmed(base: Color3, amount: number): Color3
	return if amount <= 0 then base else base:Lerp(DIM_TO, DIM_AMOUNT * amount)
end

-- One board frame (ResultsTimeline.board). `device` "Gamepad": LOBBY takes the selection when it appears.
function ResultsScreen.Render(self: ResultsScreen, frame: ResultsTimeline.BoardFrame, info: ResultsTimeline.Info, device: string?)
	local board = self._board
	if board == nil then
		return
	end
	local previous = self._frame
	self._frame = frame
	if previous ~= nil and previous.Settled and frame.Settled then
		return -- nothing moves once settled (a redraw clears _frame)
	end
	local store = self._store
	-- the banner stamps in
	for _, part in self._banner do
		part.Scale.Scale = if part.Drop then frame.DropsScale else frame.BannerScale
	end
	setAlpha(self._bannerGroup, frame.BannerAlpha)
	-- the team bar (final values) slides in; the crown pops, the loser dims
	local coverage = self._coverage
	if coverage ~= nil then
		local home = self._coverageHome
		coverage.Position = UDim2.new(home.X.Scale, home.X.Offset, home.Y.Scale + frame.Offset, home.Y.Offset)
	end
	setAlpha(self._barGroup, frame.Alpha)
	setAlpha(self._crownGroup, frame.CrownAlpha)
	if self._crownScale ~= nil then
		(self._crownScale :: UIScale).Scale = frame.CrownScale
	end
	local leftColor = store:TeamColor(board.Left.TeamId):Lerp(WHITE, 0.35)
	local rightColor = store:TeamColor(board.Right.TeamId):Lerp(WHITE, 0.35)
	Ui.setTextColor(self._leftName, dimmed(leftColor, frame.DimA))
	Ui.setTextColor(self._rightName, dimmed(rightColor, frame.DimB))
	Ui.setTextColor(self._leftScore, dimmed(self._scoreColor, frame.DimA))
	Ui.setTextColor(self._rightScore, dimmed(self._scoreColor, frame.DimB))
	-- rows: best first, both teams together, sliding in from their side
	for _, team in { self._left, self._right } do
		if team.HeaderGroup ~= nil then
			setAlpha(team.HeaderGroup :: FadeGroup, frame.HeaderAlpha)
		end
		for index, row in team.Rows do
			if index <= team.Shown then
				local alpha, offset = ResultsTimeline.row(frame.B, index, info.Rows, info.Reduced)
				setAlpha(row.Group, alpha)
				local home = row.Home
				row.Frame.Position = UDim2.new(home.X.Scale + offset * team.Side, home.X.Offset, home.Y.Scale, home.Y.Offset)
			end
		end
	end
	-- XP (players in the round) and LOBBY
	local data = self._xpData
	local xp = self._xp
	if xp ~= nil then
		local visible = info.Participant and data ~= nil and (data.Fresh or store.Profile ~= nil)
		if xp.Visible ~= visible then
			xp.Visible = visible
		end
	end
	setAlpha(self._xpGroup, frame.XpAlpha)
	self:_writeXpCount(frame.XpCount)
	if data ~= nil and data.LeveledUp and frame.XpCount >= 1 and not self._levelPopped then
		self._levelPopped = true
		local level = self._levelBadge
		if level ~= nil and not info.Reduced then
			Ui.pop(level, 1.35, 0.35, SCALE_NAME)
		end
	end
	setAlpha(self._lobbyGroup, frame.LobbyAlpha)
	local lobby = self._lobby
	if lobby ~= nil then
		local visible = frame.LobbyAlpha > 0.01
		if lobby.Visible ~= visible then
			lobby.Visible = visible
		end
		if visible and not self._lobbyShown then
			self._lobbyShown = true
			if device == "Gamepad" then
				UiFx.Select(lobby)
			end
		end
	end
end

-- The info of the current board for the timeline (the RoundEnd player adds the reward's arrival).
function ResultsScreen.InfoFor(self: ResultsScreen, board: Board, xpKnownAt: number?, reduced: boolean): ResultsTimeline.Info
	local data = self._xpData or self:GetXp()
	local winner: ResultsTimeline.Winner = if board.Left.Won then "A" elseif board.Right.Won then "B" else "None"
	local results = self._store.Results
	if winner == "None" and results ~= nil and results.Winner.Kind == "Draw" then
		winner = "Draw"
	end
	return {
		ScoreA = board.Left.Score,
		ScoreB = board.Right.Score,
		Winner = winner,
		Outcome = board.Outcome,
		Rows = math.max(self._left.Shown, self._right.Shown),
		Xp = if data.Fresh then data.Gained else nil,
		LeveledUp = data.LeveledUp,
		XpKnownAt = xpKnownAt,
		Participant = board.LocalRow ~= nil,
		Reduced = reduced,
	}
end

-- (specs, previews) The settled board at once.
function ResultsScreen.Step(self: ResultsScreen)
	local board = self:Refresh()
	if board == nil then
		return
	end
	local info = self:InfoFor(board, nil, UiFx.IsReducedMotion())
	self:Begin()
	self:Render(ResultsTimeline.final(info), info, nil)
end

function ResultsScreen.Inspect(self: ResultsScreen): { [string]: any }
	local board = self._board
	if board == nil then
		return { Shown = false }
	end
	local function rows(team: TeamView): { string }
		local list: { string } = {}
		for _, view in team.Rows do
			if view.Frame.Visible then
				local tags = ""
				if view.You ~= nil and (view.You :: GuiObject).Visible then
					tags ..= " [YOU]"
				end
				if view.Tag ~= nil and (view.Tag :: GuiObject).Visible then
					local label = (view.Tag :: GuiObject):FindFirstChildWhichIsA("TextLabel", true)
					tags ..= " [" .. (if label ~= nil then label.Text else "?") .. "]"
				end
				table.insert(
					list,
					string.format(
						"%s %s/%s/%s %s%s",
						Ui.getText(view.Name),
						Ui.getText(view.Kills),
						Ui.getText(view.Assists),
						Ui.getText(view.Deaths),
						Ui.getText(view.Score),
						tags
					)
				)
			end
		end
		return list
	end
	local frame = self._frame
	local xp = self._xp
	return {
		Title = Ui.getText(self._title),
		Left = { Name = Ui.getText(self._leftName), Score = Ui.getText(self._leftScore), Rows = rows(self._left) },
		Right = { Name = Ui.getText(self._rightName), Score = Ui.getText(self._rightScore), Rows = rows(self._right) },
		Xp = if xp ~= nil and (xp :: GuiObject).Visible then Ui.getText(Ui.find(xp, "Background_Frame.XpGained")) else nil,
		Outcome = board.Outcome,
		Crown = self._crownGroup.Alpha,
		Banner = self._bannerGroup.Alpha,
		RowsAlpha = if self._left.Rows[1] ~= nil then self._left.Rows[1].Group.Alpha else nil,
		Lobby = if self._lobby ~= nil then (self._lobby :: GuiButton).Visible else nil,
		B = if frame ~= nil then frame.B else nil,
		Settled = if frame ~= nil then frame.Settled else nil,
	}
end

function ResultsScreen.Destroy(self: ResultsScreen)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) a later bind on the same ScreenGui starts from the template:
	-- the LOBBY button's UiFx handle goes; every part is back at its authored transparency (a fade cut short would be
	-- the next bind's authored look); the authored rows are back at their homes; the copies this binder made go
	local lobby = self._lobby
	local handle = if lobby ~= nil then UiFx.Get(lobby) else nil
	if handle ~= nil then
		handle:Destroy()
	end
	for _, group in { self._bannerGroup, self._barGroup, self._crownGroup, self._xpGroup, self._lobbyGroup } do
		setAlpha(group, 1, true)
	end
	for _, team in { self._left, self._right } do
		if team.HeaderGroup ~= nil then
			setAlpha(team.HeaderGroup :: FadeGroup, 1, true)
		end
		for index, row in team.Rows do
			setAlpha(row.Group, 1, true)
			local home = team.Homes[index]
			if home ~= nil then
				row.Frame.Position = home.Position
				row.Frame.Size = home.Size
				row.Frame.Visible = home.Visible
			end
			local highlight, base = row.Highlight, row.HighlightBase
			if highlight ~= nil and base ~= nil then
				highlight.Color = base.Color
				highlight.Transparency = base.Transparency
			end
		end
	end
	for _, descendant in self._gui:GetDescendants() do
		if descendant.Parent ~= nil and descendant:GetAttribute(RUNTIME) == true then
			descendant:Destroy()
		end
	end
end

return ResultsScreen
