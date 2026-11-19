--!strict
--[[
	LeaderboardScreen — the in-match leaderboard (2026-10-10, user request: "make this live in the gameplay. To open
	this click Tab. Make sure to make all look at the Leaderboard and fill out all the information going down the
	list"; reference/leaderboard_live/CHANGES.md). Binds the designer's LeaderboardQuestsScreen (Figma
	"Leaderbord&Quests" 668:146; reference/leaderboard_quests_export/README.md):

	  Screen.Leaderboard.Header          the column titles (Player, Score, Kills, Deaths, Assists): not touched
	  Screen.Leaderboard.Panel.List      a ScrollingFrame with two templates (hidden in the clone, cloned per entry):
	    TeamHeader                       a team's bar, painted in its ink: the team's name and its totals in the
	                                     same columns (Bar.Player / Score / Kills / Deaths / Assists)
	    Row                              one player: Bar { Outline, Highlight, Player, Score, Kills, Deaths, Assists }
	  Screen.Quests, Screen.Weapons      not touched here (the weekly quests session fills Quests)

	The list: every player of the round (Store:Participants: bots too, leavers dropped), one section per team (the
	user's answer: "show everyone, with list scrolls but show the 2 different teams"): the viewer's team first, then
	the others by TeamId; a team mode always shows both teams, even an empty one. Free-for-all modes
	(ModeCatalog TeamCount 0) are one list without team bars. Inside a section: best first by the round's match score
	(Shared.Modes.MatchScore: the same score and order as the MVP and the top-5 line-up at the end; Capture the
	Flag's captures are the mode's per-combatant score). Score is "1,203"-style. The viewer's row shows its Highlight
	(an inner ring in their ink) and their name in their ink toward white; every row's Outline takes its team's ink.

	Layout: the binder places each entry itself (no UIListLayout): heights from the templates (a template's
	Size.Y.Scale is its share of the canvas; the authored canvas is the window), gaps from the List's attributes in
	design px (PadTop, PadBottom, RowGap, HeaderGap, SectionGap; defaults below). The canvas is as tall as the content
	(at least the window); every entry is placed in canvas scale, so it scales with the screen like the rest of the
	design. A ScrollingFrame's CanvasSize scale is measured on its PARENT (the panel), so the canvas is written as the
	List's own Size times the heights. When the board opens, the list scrolls just far enough to show the viewer.

	Never writes a transparency (UiScreens' fade records and restores them): only text, colours, Visible, sizes.
	The rows are rebuilt only when the roster changes (Store RosterVersion / ColorVersion, the viewer, the mode; in
	Capture the Flag also the scores), also while the board is hidden, so it opens complete.

	API (MatchHud):
	  LeaderboardScreen.new(gui, store) -> LeaderboardScreen
	  :Step(shown)    redraws on roster changes; `shown` = the board is on screen (opening scrolls to the viewer)
	  :Reset()  :Inspect() -> table  :Destroy()
	  LeaderboardScreen.sections(store) -> { Section }    pure: the list's content
	  LeaderboardScreen.layout(sections, metrics) -> ({ Slot }, contentHeight)   pure: where each entry goes
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchScore = require(ReplicatedStorage.Shared.Modes.MatchScore)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local Format = require(script.Parent.Parent.Parent.ViewModels.Format)
local Store = require(script.Parent.Parent.Store)
local Ui = require(script.Parent.Parent.Ui)

-- (titles build, helper B2, 2026-10-12; reference/titles/build/CONTRACT.md §5) the rows' titles: a board from
-- Client.Controllers.TitleController when it is there (nil: the plain names, as before)
local function rowTitles(): any
	local controllers = script.Parent.Parent.Parent.Parent
	local module = if controllers ~= nil then controllers:FindFirstChild("TitleController") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, board = pcall(function(): any
		return (require :: any)(module):RowBoard()
	end)
	return if ok then board else nil
end

type Store = Store.Store

export type RowInfo = {
	Id: number,
	Name: string,
	TeamId: number,
	Score: number,
	Kills: number,
	Deaths: number,
	Assists: number,
	Captures: number,
	You: boolean,
}

export type Totals = { Score: number, Kills: number, Deaths: number, Assists: number }

export type Section = {
	TeamId: number, -- 0: free-for-all (no team bar)
	Name: string?, -- the team's name (nil: no team bar)
	Color: Color3,
	Rows: { RowInfo },
	Totals: Totals,
}

export type Metrics = {
	RowHeight: number,
	HeaderHeight: number,
	PadTop: number,
	PadBottom: number,
	RowGap: number,
	HeaderGap: number,
	SectionGap: number,
}

export type Slot = {
	Kind: "Header" | "Row",
	Section: number,
	Row: number?,
	Top: number,
	Height: number,
}

-- The list's gaps in design px (1080p) when the List has no attribute: the design's row pitch is 71 (50 + 21).
local DEFAULT_GAPS = {
	PadTop = 6,
	PadBottom = 8,
	RowGap = 21,
	HeaderGap = 10,
	SectionGap = 26,
}
local CTF_MODE = "CaptureTheFlag"
local NAME_TOWARD_WHITE = 0.35 -- the viewer's name: their ink toward white (contrast on the dark bar)
local WHITE = Color3.new(1, 1, 1)

local LeaderboardScreen = {}
LeaderboardScreen.__index = LeaderboardScreen
LeaderboardScreen.DefaultGaps = DEFAULT_GAPS

local function whole(value: any): number
	if type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then
		return math.max(0, math.floor(value))
	end
	return 0
end

--[[
	The list's content: one Section per team (the viewer's first, then by TeamId; a team mode lists every team of
	its catalog entry even when empty), or one Section without a team bar in a free-for-all mode. Rows best first
	(MatchScore.better). Pure over the store.
]]
function LeaderboardScreen.sections(store: Store): { Section }
	local match = store.Match
	local modeId = match.ModeId
	local mode = if modeId ~= nil then ModeCatalog.Get(modeId) else nil
	local freeForAll = mode ~= nil and mode.TeamCount == 0
	local localId = store.Player.CombatantId
	local ctf = modeId == CTF_MODE
	local byTeam: { [number]: { RowInfo } } = {}
	for _, entry in store:Participants() do
		local captures = if ctf then whole(match.CombatantScores[entry.Id]) else 0
		local stats = { Kills = whole(entry.Kills), Deaths = whole(entry.Deaths), Assists = whole(entry.Assists), Captures = captures }
		local row: RowInfo = {
			Id = entry.Id,
			Name = store:Name(entry.Id),
			TeamId = entry.TeamId,
			Score = MatchScore.score(stats),
			Kills = stats.Kills,
			Deaths = stats.Deaths,
			Assists = stats.Assists,
			Captures = captures,
			You = localId ~= nil and entry.Id == localId,
		}
		local key = if freeForAll then 0 else entry.TeamId
		local list = byTeam[key]
		if list == nil then
			list = {}
			byTeam[key] = list
		end
		table.insert(list :: { RowInfo }, row)
	end
	local function ranked(rows: { RowInfo }): { RowInfo }
		table.sort(rows, function(a: RowInfo, b: RowInfo): boolean
			return MatchScore.better({ CombatantId = a.Id, Kills = a.Kills, Deaths = a.Deaths, Assists = a.Assists, Captures = a.Captures, Score = a.Score }, {
				CombatantId = b.Id,
				Kills = b.Kills,
				Deaths = b.Deaths,
				Assists = b.Assists,
				Captures = b.Captures,
				Score = b.Score,
			})
		end)
		return rows
	end
	local function totals(rows: { RowInfo }): Totals
		local sum: Totals = { Score = 0, Kills = 0, Deaths = 0, Assists = 0 }
		for _, row in rows do
			sum.Score += row.Score
			sum.Kills += row.Kills
			sum.Deaths += row.Deaths
			sum.Assists += row.Assists
		end
		return sum
	end
	if freeForAll then
		local rows = ranked(byTeam[0] or {})
		local entry = store:Local()
		return {
			{
				TeamId = 0,
				Name = nil,
				Color = store:InkColor(if entry ~= nil then entry.Id else nil),
				Rows = rows,
				Totals = totals(rows),
			},
		}
	end
	local teams: { number } = {}
	local seen: { [number]: boolean } = {}
	local count = if mode ~= nil and mode.TeamCount > 0 then mode.TeamCount else 2
	for teamId = 1, count do
		seen[teamId] = true
		table.insert(teams, teamId)
	end
	for teamId in byTeam do
		if not seen[teamId] then
			seen[teamId] = true
			table.insert(teams, teamId)
		end
	end
	local own = store:LocalTeam()
	table.sort(teams, function(a: number, b: number): boolean
		if (a == own) ~= (b == own) then
			return a == own
		end
		return a < b
	end)
	local sections: { Section } = {}
	for _, teamId in teams do
		local rows = ranked(byTeam[teamId] or {})
		table.insert(sections, {
			TeamId = teamId,
			Name = store:TeamName(teamId),
			Color = store:TeamColor(teamId),
			Rows = rows,
			Totals = totals(rows),
		})
	end
	return sections
end

--[[
	Where each entry goes, top to bottom, in the same unit as `metrics`: a section's team bar (when it has a name),
	then its rows. Gaps: HeaderGap after a team bar, RowGap between rows, SectionGap before the next team's bar;
	PadTop above the first entry, PadBottom under the last. Returns the slots and the content's height. Pure.
]]
function LeaderboardScreen.layout(sections: { Section }, metrics: Metrics): ({ Slot }, number)
	local slots: { Slot } = {}
	local y = metrics.PadTop
	local previous: string? = nil
	local function place(kind: "Header" | "Row", section: number, row: number?, height: number)
		if previous ~= nil then
			if kind == "Header" then
				y += metrics.SectionGap
			elseif previous == "Header" then
				y += metrics.HeaderGap
			else
				y += metrics.RowGap
			end
		end
		table.insert(slots, { Kind = kind, Section = section, Row = row, Top = y, Height = height })
		y += height
		previous = kind
	end
	for index, section in sections do
		if section.Name ~= nil then
			place("Header", index, nil, metrics.HeaderHeight)
		end
		for rowIndex in section.Rows do
			place("Row", index, rowIndex, metrics.RowHeight)
		end
	end
	return slots, y + metrics.PadBottom
end

type Fields = {
	_gui: ScreenGui,
	_store: Store,
	_list: ScrollingFrame?,
	_rowTemplate: GuiObject?,
	_headerTemplate: GuiObject?,
	_nameColor: Color3, -- the Row template's authored name colour
	_designHeight: number, -- the List's height in design px (1080p)
	_metrics: Metrics?, -- in List heights (the window = 1)
	_rows: { [number]: GuiObject }, -- by CombatantId
	_headers: { [number]: GuiObject }, -- by TeamId
	_sections: { Section },
	_slots: { Slot },
	_canvas: number, -- the canvas height in List heights (>= 1)
	_key: string?,
	_keyParts: { any }, -- (2026-11-12, audit client_ui_hud#22) the key's parts at the last rebuild (compared one by one)
	_shown: boolean,
	_scrollPending: boolean,
	_destroyed: boolean,
	_titles: any, -- (titles build, 2026-10-12) TitleController's RowTitles board (nil: plain names)
}

export type LeaderboardScreen = typeof(setmetatable({} :: Fields, LeaderboardScreen))

-- The List's height in design px: its Size.Y.Scale chain up to the screen root, times the ScreenGui's DesignHeight.
local function designHeight(gui: ScreenGui, list: GuiObject): number
	local height = 1
	local node: Instance? = list
	while node ~= nil and node ~= gui and node:IsA("GuiObject") do
		height *= (node :: GuiObject).Size.Y.Scale
		node = node.Parent
	end
	local design = gui:GetAttribute("DesignHeight")
	return height * (if type(design) == "number" and design > 0 then design else 1080)
end

-- The CanvasSize that makes the canvas as wide as the List and `heights` List heights tall (CanvasSize's scale is
-- measured on the List's parent, like Size).
local function canvasSize(list: ScrollingFrame, heights: number): UDim2
	local size = list.Size
	return UDim2.new(size.X.Scale, size.X.Offset, size.Y.Scale * heights, size.Y.Offset * heights)
end

-- The authored canvas's height in List heights (1 when it is the window).
local function canvasHeights(list: ScrollingFrame): number
	local size, canvas = list.Size.Y, list.CanvasSize.Y
	if size.Scale > 0 and canvas.Scale > 0 then
		return canvas.Scale / size.Scale
	end
	return 1
end

local function gapOf(list: Instance, name: string): number
	local value = list:GetAttribute(name)
	if type(value) == "number" and value == value and value >= 0 then
		return value
	end
	return (DEFAULT_GAPS :: any)[name]
end

function LeaderboardScreen.new(gui: ScreenGui, store: Store): LeaderboardScreen
	local root = gui:FindFirstChild("Screen") or gui
	local found = Ui.find(root, "Leaderboard.Panel.List")
	local list: ScrollingFrame? = if found ~= nil and found:IsA("ScrollingFrame") then found else nil
	local self = setmetatable({
		_gui = gui,
		_store = store,
		_list = list,
		_rowTemplate = nil,
		_headerTemplate = nil,
		_nameColor = WHITE,
		_designHeight = 0,
		_metrics = nil,
		_rows = {},
		_headers = {},
		_sections = {},
		_slots = {},
		_canvas = 1,
		_key = nil,
		_keyParts = {},
		_shown = false,
		_scrollPending = false,
		_destroyed = false,
		_titles = rowTitles(),
	} :: Fields, LeaderboardScreen)
	if list == nil then
		warn("[LeaderboardScreen] the screen has no Screen.Leaderboard.Panel.List (ScrollingFrame); the board stays empty")
		return self
	end
	local row = Ui.gui(list, "Row")
	local header = Ui.gui(list, "TeamHeader")
	self._rowTemplate = row
	self._headerTemplate = header
	if row == nil then
		warn("[LeaderboardScreen] List has no Row template; the board stays empty")
		return self
	end
	-- the templates' heights in List heights (a template's Size.Y.Scale is its share of the authored canvas)
	local canvasScale = canvasHeights(list)
	local height = designHeight(gui, list)
	self._designHeight = height
	local function share(px: number): number
		return if height > 0 then px / height else 0
	end
	local rowHeight = (row :: GuiObject).Size.Y.Scale * canvasScale
	self._metrics = {
		RowHeight = rowHeight,
		HeaderHeight = if header ~= nil then header.Size.Y.Scale * canvasScale else rowHeight,
		PadTop = share(gapOf(list, "PadTop")),
		PadBottom = share(gapOf(list, "PadBottom")),
		RowGap = share(gapOf(list, "RowGap")),
		HeaderGap = share(gapOf(list, "HeaderGap")),
		SectionGap = share(gapOf(list, "SectionGap")),
	}
	local name = Ui.textLabel(Ui.find(row, "Bar.Player"))
	if name ~= nil then
		self._nameColor = name.TextColor3
	end
	row.Visible = false
	if header ~= nil then
		header.Visible = false
	end
	list.CanvasPosition = Vector2.zero
	return self
end

-- What changes the list: the roster (names, teams, presence, K/D/A), colours, the viewer, the mode; in Capture the
-- Flag also the scores (captures).
local function keyOf(store: Store): string
	local match = store.Match
	local extra = if match.ModeId == CTF_MODE then ((store :: any).ScoresVersion or store.Version) else 0 -- (2026-11-12, audit #22)
	return string.format(
		"%d|%d|%s|%s|%d",
		store.RosterVersion,
		store.ColorVersion,
		tostring(store.Player.CombatantId),
		tostring(match.ModeId),
		extra
	)
end

local function setTexts(frame: Instance, values: { [string]: string })
	for part, text in values do
		Ui.setText(Ui.find(frame, "Bar." .. part), text)
	end
end

-- The stroke of a template part (Bar.Outline's / Bar.Highlight's UIStroke).
local function strokeOf(frame: Instance, path: string): UIStroke?
	local part = Ui.find(frame, path)
	local stroke = if part ~= nil then part:FindFirstChildOfClass("UIStroke") else nil
	return stroke
end

function LeaderboardScreen._entry(self: LeaderboardScreen, pool: { [number]: GuiObject }, key: number, template: GuiObject, name: string): GuiObject
	local frame = pool[key]
	if frame == nil or frame.Parent == nil then
		local clone = template:Clone()
		clone.Name = name
		clone.Visible = true
		clone:SetAttribute("Note", nil)
		clone.Parent = self._list
		pool[key] = clone
		frame = clone
	end
	return frame :: GuiObject
end

function LeaderboardScreen._rebuild(self: LeaderboardScreen)
	local list = self._list
	local rowTemplate = self._rowTemplate
	local metrics = self._metrics
	if list == nil or rowTemplate == nil or metrics == nil then
		return
	end
	local store = self._store
	local sections = LeaderboardScreen.sections(store)
	local slots, content = LeaderboardScreen.layout(sections, metrics)
	local canvas = math.max(1, content)
	self._sections = sections
	self._slots = slots
	self._canvas = canvas
	list.CanvasSize = canvasSize(list, canvas)
	local usedRows: { [number]: boolean } = {}
	local usedHeaders: { [number]: boolean } = {}
	for _, slot in slots do
		local section = sections[slot.Section]
		local template: GuiObject
		local frame: GuiObject
		if slot.Kind == "Header" then
			template = self._headerTemplate or rowTemplate
			frame = self:_entry(self._headers, section.TeamId, template, "Team" .. section.TeamId)
			usedHeaders[section.TeamId] = true
			local totals = section.Totals
			setTexts(frame, {
				Player = string.upper(section.Name or ""),
				Score = Format.thousands(totals.Score),
				Kills = tostring(totals.Kills),
				Deaths = tostring(totals.Deaths),
				Assists = tostring(totals.Assists),
			})
			local bar = Ui.gui(frame, "Bar")
			if bar ~= nil then
				bar.BackgroundColor3 = section.Color
			end
		else
			template = rowTemplate
			local row = section.Rows[slot.Row :: number]
			frame = self:_entry(self._rows, row.Id, template, "Player" .. row.Id)
			usedRows[row.Id] = true
			setTexts(frame, {
				Player = row.Name,
				Score = Format.thousands(row.Score),
				Kills = tostring(row.Kills),
				Deaths = tostring(row.Deaths),
				Assists = tostring(row.Assists),
			})
			local ink = store:TeamColor(row.TeamId)
			if section.TeamId == 0 then
				ink = store:InkColor(row.Id)
			end
			local outline = strokeOf(frame, "Bar.Outline")
			if outline ~= nil then
				outline.Color = ink
			end
			local highlight = Ui.gui(frame, "Bar.Highlight")
			if highlight ~= nil then
				highlight.Visible = row.You
				local ring = highlight:FindFirstChildOfClass("UIStroke")
				if ring ~= nil then
					ring.Color = ink:Lerp(WHITE, NAME_TOWARD_WHITE)
				end
			end
			Ui.setTextColor(Ui.find(frame, "Bar.Player"), if row.You then ink:Lerp(WHITE, NAME_TOWARD_WHITE) else self._nameColor)
			frame:SetAttribute("CombatantId", row.Id)
			frame:SetAttribute("You", row.You)
			local titles = self._titles
			if titles ~= nil then
				-- (titles build, 2026-10-12) the row's title in its name cell (TitleController.RowTitles)
				local entry = store:Get(row.Id)
				titles:Restyle(row.Id, frame, if entry ~= nil then entry.TitleId else nil, row.Name, ink)
			end
		end
		local position, size = template.Position, template.Size
		frame.Position = UDim2.new(position.X.Scale, position.X.Offset, (slot.Top + slot.Height / 2) / canvas, 0)
		frame.Size = UDim2.new(size.X.Scale, size.X.Offset, slot.Height / canvas, 0)
	end
	for id, frame in self._rows do
		if not usedRows[id] then
			frame:Destroy()
			self._rows[id] = nil
		end
	end
	if self._titles ~= nil then
		self._titles:Prune(usedRows) -- (titles build, 2026-10-12)
	end
	for teamId, frame in self._headers do
		if not usedHeaders[teamId] then
			frame:Destroy()
			self._headers[teamId] = nil
		end
	end
end

-- Scrolls just far enough to show the viewer's row (the top when it is already in view); false = not laid out yet.
function LeaderboardScreen._scrollToYou(self: LeaderboardScreen): boolean
	local list = self._list
	if list == nil then
		return true
	end
	local window = list.AbsoluteSize.Y
	if window <= 0 then
		return false
	end
	local target = 0
	for _, slot in self._slots do
		if slot.Kind == "Row" then
			local row = self._sections[slot.Section].Rows[slot.Row :: number]
			if row ~= nil and row.You then
				local metrics = self._metrics :: Metrics
				local bottom = (slot.Top + slot.Height + metrics.PadBottom) * window
				target = math.max(0, bottom - window)
				break
			end
		end
	end
	list.CanvasPosition = Vector2.new(0, target)
	return true
end

function LeaderboardScreen.Step(self: LeaderboardScreen, shown: boolean)
	if self._destroyed then
		return
	end
	-- (2026-11-12, audit client_ui_hud#22 / #1) the key's parts compared one by one (no string built every frame); in
	-- Capture the Flag the captures' own counter (Store.ScoresVersion) instead of every store change (HP, ink ...)
	local store = self._store
	local match = store.Match
	local parts = self._keyParts
	local extra = if match.ModeId == CTF_MODE then ((store :: any).ScoresVersion or store.Version) else 0
	if self._key == nil or parts[1] ~= store.RosterVersion or parts[2] ~= store.ColorVersion
		or parts[3] ~= store.Player.CombatantId or parts[4] ~= match.ModeId or parts[5] ~= extra then
		parts[1], parts[2], parts[3], parts[4], parts[5] = store.RosterVersion, store.ColorVersion, store.Player.CombatantId, match.ModeId, extra
		self._key = keyOf(store)
		self:_rebuild()
	end
	if shown and not self._shown then
		self._scrollPending = true
	end
	self._shown = shown
	if self._titles ~= nil then
		self._titles:SetShown(shown) -- (titles build, 2026-10-12) the rows' titles animate only while the board shows
	end
	if shown and self._scrollPending and self:_scrollToYou() then
		self._scrollPending = false
	end
end

-- A new source (MatchHud:SetSource): the list is rebuilt from the next Step.
function LeaderboardScreen.Reset(self: LeaderboardScreen)
	self._key = nil
	self._shown = false
	self._scrollPending = false
	if self._titles ~= nil then
		self._titles:Clear() -- (titles build, 2026-10-12)
	end
	for _, frame in self._rows do
		frame:Destroy()
	end
	for _, frame in self._headers do
		frame:Destroy()
	end
	table.clear(self._rows)
	table.clear(self._headers)
	self._sections = {}
	self._slots = {}
	self._canvas = 1
	local list = self._list
	if list ~= nil then
		list.CanvasSize = canvasSize(list, 1)
		list.CanvasPosition = Vector2.zero
	end
end

function LeaderboardScreen.Inspect(self: LeaderboardScreen): { [string]: any }
	local sections = {}
	for _, section in self._sections do
		local rows = {}
		for _, row in section.Rows do
			table.insert(rows, {
				Id = row.Id,
				Name = row.Name,
				Score = row.Score,
				Kills = row.Kills,
				Deaths = row.Deaths,
				Assists = row.Assists,
				You = row.You,
			})
		end
		table.insert(sections, { TeamId = section.TeamId, Name = section.Name, Totals = table.clone(section.Totals), Rows = rows })
	end
	local frames = 0
	for _ in self._rows do
		frames += 1
	end
	for _ in self._headers do
		frames += 1
	end
	local list = self._list
	return {
		Bound = list ~= nil and self._rowTemplate ~= nil,
		Shown = self._shown,
		Sections = sections,
		Slots = #self._slots,
		Frames = frames,
		Canvas = self._canvas,
		DesignHeight = self._designHeight,
		CanvasY = if list ~= nil then list.CanvasPosition.Y else 0,
		Titles = if self._titles ~= nil then self._titles:Inspect() else nil, -- (titles build, 2026-10-12)
	}
end

function LeaderboardScreen.Destroy(self: LeaderboardScreen)
	if self._destroyed then
		return
	end
	self:Reset()
	if self._titles ~= nil then
		self._titles:Destroy() -- (titles build, 2026-10-12)
		self._titles = nil
	end
	self._destroyed = true
end

return LeaderboardScreen
