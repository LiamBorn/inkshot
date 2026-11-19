--!strict
--[[
	PanelView: builds and animates the admin command bar, the code-built ScreenGui "AdminPanel".
	Owner: client helper, admin panel 2026-10-08. CONTRACT.md §7, PLAN.md §2 (look) and §4 (tweens).

	Look (AdminUiConfig, 1920 x 1080 design px under one canvas UIScale):
	  * Bubble: a black pill (40 % see-through), 30 tall, 10 px side padding, at least 30 wide (a circle). It
	    shows the command so far (grey), the typed text (a TextBox) and the next prompt's name (dimmer).
	  * List, 10 px under it: a CanvasGroup with 12 px corners holding a ScrollingFrame (no scrollbar) of
	    centred white Builder Sans Medium rows, 36 tall, up to 10 rows; the selected row is a full-width white
	    bar with bold #111 text (the CanvasGroup clips it to the corners). Width = widest name + 48, 132..420.
	  * Feed: result pills under the bar (green / red dot), newest on top, at most 4; multi-line answers
	    show as a short rounded list. Where the bubble was once the bar closes.
	  * Column: banner, bar and feed stack top-centre, Layout.Top px below the safe area, or under the match
	    HUD's score bar and kill bar while that HUD is showing.
	  * Touch: a small round button top-right opens the bar (admins only).
	Motion (PLAN §4) goes through UiFx.Tween, which applies at once under reduced motion. Never UiScreens /
	Transitions (they restore transparencies at the end of a fade).

	API
	  PanelView.new(parent, options?) -> View          parent = PlayerGui (or a Folder in previews / specs)
	  view:EnsureBar()  view:Render(state, reason)  view:Open()  view:Close(instant?)  view:IsOpen()
	  view:Flash()  view:Collapse()  view:Shake()  view:PopRow(index)
	  view:ShowResult({ Ok, Text, Lines? })  view:SetTouchButton(visible)  view:GetBox()  view:Contains(pos)
	  view:FocusBox()  view:ReleaseFocus()  view:Relayout()  view:GetColumn()  view:Inspect()  view:Destroy()
	  Pure math: PanelView.listWidth(widest, cfg?)  PanelView.listHeight(rows, cfg?)  PanelView.bubbleWidth(
	  prefix, typed, hint, cfg?)  PanelView.scrollTo(index, canvasY, viewHeight, rowHeight)  PanelView.measure(
	  text, size, bold)
	Reasons for Render: "Open" | "Filter" | "Highlight" | "Hover" | "Prompt" | "Refresh".
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local AdminUiConfig = require(ReplicatedStorage.Shared.Config.AdminUiConfig)
local UiFx = require(script.Parent.Parent.Parent.UI.UiFx)
local UiScale = require(script.Parent.Parent.Parent.UI.UiScale)

type Config = typeof(AdminUiConfig)

export type RowState = { Label: string, Dim: boolean? }
export type ViewState = {
	Prefix: string,
	Input: string,
	Hint: string?,
	Preview: string?, -- shown grey in the empty box (the highlighted command)
	Rows: { RowState },
	Highlight: number,
	PromptKey: string,
}
export type Reason = "Open" | "Filter" | "Highlight" | "Hover" | "Prompt" | "Refresh"
export type ResultInfo = { Ok: boolean, Text: string, Lines: { string }? }

export type Options = {
	Config: Config?,
	OnText: ((text: string) -> ())?,
	OnFocusLost: ((enterPressed: boolean, input: InputObject?) -> ())?,
	OnRowActivated: ((index: number) -> ())?,
	OnRowHovered: ((index: number) -> ())?,
	OnTouchButton: (() -> ())?,
	-- Where the match HUD lives (PlayerGui); defaults to `parent`. HudBottom overrides the lookup (specs).
	HudRoot: Instance?,
	HudBottom: (() -> number?)?,
	Measure: ((text: string, size: number, bold: boolean) -> number)?,
}

export type View = {
	Gui: ScreenGui,
	EnsureBar: (self: View) -> (),
	Render: (self: View, state: ViewState, reason: Reason?) -> (),
	Open: (self: View) -> (),
	Close: (self: View, instant: boolean?) -> (),
	IsOpen: (self: View) -> boolean,
	Flash: (self: View) -> (),
	Collapse: (self: View) -> (),
	Shake: (self: View) -> (),
	PopRow: (self: View, index: number) -> (),
	ShowResult: (self: View, info: ResultInfo) -> (),
	SetTouchButton: (self: View, visible: boolean) -> (),
	GetBox: (self: View) -> TextBox?,
	GetColumn: (self: View) -> Frame,
	Contains: (self: View, position: Vector2) -> boolean,
	FocusBox: (self: View) -> (),
	ReleaseFocus: (self: View) -> (),
	Relayout: (self: View) -> (),
	Inspect: (self: View) -> { [string]: any },
	Destroy: (self: View) -> (),
}

local PanelView = {}

local COLUMN_WIDTH = 1400 -- design px; wide enough for every child, centred
local FONT_FAMILY = AdminUiConfig.Font.Family

local function fontOf(cfg: Config, bold: boolean): Font
	return Font.new(cfg.Font.Family, if bold then cfg.Font.Selected else cfg.Font.Regular)
end

------------------------------------------------------------------------------------------------
-- Pure math
------------------------------------------------------------------------------------------------

-- Text width in design px (TextService's legacy Builder Sans enums match the FontFace weights).
function PanelView.measure(text: string, size: number, bold: boolean): number
	if text == "" then
		return 0
	end
	local ok, bounds = pcall(function(): Vector2
		return TextService:GetTextSize(
			text,
			size,
			if bold then Enum.Font.BuilderSansBold else Enum.Font.BuilderSansMedium,
			Vector2.new(4096, 512)
		)
	end)
	if ok then
		return math.ceil(bounds.X)
	end
	return math.ceil(utf8.len(text) or #text) * math.ceil(size * 0.55)
end

function PanelView.listWidth(widest: number, cfg: Config?): number
	local list = (cfg or AdminUiConfig).List
	return math.clamp(math.ceil(widest) + list.SidePadding, list.MinWidth, list.MaxWidth)
end

function PanelView.listHeight(rows: number, cfg: Config?): number
	local list = (cfg or AdminUiConfig).List
	return math.min(math.max(rows, 0), list.MaxRows) * list.RowHeight
end

-- The bubble's width and its parts' x offsets from its left edge for the given text widths. A lone short
-- word gets the tight padding (the reference's circle around "fly"); longer content the roomier one.
function PanelView.bubbleWidth(prefix: number, typed: number, hint: number, cfg: Config?): (number, { Prefix: number, Box: number, Hint: number })
	local bubble = (cfg or AdminUiConfig).Bubble
	-- the caret needs a sliver even when nothing is typed, and a little room after the text
	local boxWidth = math.max(typed, 2) + 2
	local content = boxWidth
	if prefix > 0 then
		content += prefix + bubble.Gap
	end
	if hint > 0 then
		content += hint + (if typed > 0 then bubble.Gap else 0)
	end
	local pad = if content <= bubble.Height then bubble.TightPaddingX else bubble.PaddingX
	local x = pad
	local positions = { Prefix = x, Box = x, Hint = x }
	if prefix > 0 then
		x += prefix + bubble.Gap
	end
	positions.Box = x
	x += boxWidth
	if hint > 0 then
		x += if typed > 0 then bubble.Gap else 0
		positions.Hint = x
		x += hint
	else
		positions.Hint = x
	end
	x += pad
	return math.clamp(math.ceil(x), bubble.MinWidth, bubble.MaxWidth), positions
end

-- The CanvasPosition.Y that keeps row `index` in view (unchanged when it already is).
function PanelView.scrollTo(index: number, canvasY: number, viewHeight: number, rowHeight: number): number
	if index < 1 then
		return canvasY
	end
	local top = (index - 1) * rowHeight
	local bottom = top + rowHeight
	if top < canvasY then
		return top
	elseif bottom > canvasY + viewHeight then
		return bottom - viewHeight
	end
	return canvasY
end

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	if parent ~= nil then
		instance.Parent = parent
	end
	return instance
end

local function corner(parent: Instance, radius: UDim)
	make("UICorner", { CornerRadius = radius }, parent)
end

local function quad(time: number, direction: Enum.EasingDirection?, delay: number?): TweenInfo
	return TweenInfo.new(time, Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out, 0, false, delay or 0)
end

local function textLabel(name: string, cfg: Config, size: number, parent: Instance?): TextLabel
	return make("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = fontOf(cfg, false),
		TextSize = size,
		TextColor3 = Color3.new(1, 1, 1),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	}, parent)
end

-- The default HUD lookup: the lowest visible bottom (absolute px) of the configured HUD parts.
local function hudBottomIn(root: Instance?, cfg: Config): number?
	if root == nil then
		return nil
	end
	local follow = cfg.Layout.FollowHud
	local gui = root:FindFirstChild(follow.Gui)
	if gui == nil or not gui:IsA("ScreenGui") or not gui.Enabled then
		return nil
	end
	local lowest: number? = nil
	for _, path in follow.Paths do
		local node: Instance? = gui
		for _, name in path do
			node = if node ~= nil then node:FindFirstChild(name) else nil
		end
		if node ~= nil and node:IsA("GuiObject") then
			local shown = true
			local walk: Instance? = node
			while walk ~= nil and walk ~= gui do
				if walk:IsA("GuiObject") and not walk.Visible then
					shown = false
					break
				end
				walk = walk.Parent
			end
			if shown and node.AbsoluteSize.Y > 0 then
				local bottom = node.AbsolutePosition.Y + node.AbsoluteSize.Y
				lowest = if lowest == nil then bottom else math.max(lowest, bottom)
			end
		end
	end
	return lowest
end

------------------------------------------------------------------------------------------------
-- View
------------------------------------------------------------------------------------------------

type RowItem = { Button: TextButton, Key: string, Index: number, Dim: boolean }
type Pill = { Holder: Frame, Born: number, Gone: boolean }

function PanelView.new(parent: Instance, options: Options?): View
	local opts: Options = options or {}
	local cfg: Config = opts.Config or AdminUiConfig
	local measure = opts.Measure or PanelView.measure
	local hudRoot = opts.HudRoot or parent
	local T = cfg.Tweens

	local gui: ScreenGui = make("ScreenGui", {
		Name = cfg.Gui.Name,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		IgnoreGuiInset = false,
		DisplayOrder = cfg.Gui.DisplayOrder,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = true,
	})
	gui:SetAttribute("DesignWidth", cfg.Gui.DesignWidth)
	gui:SetAttribute("DesignHeight", cfg.Gui.DesignHeight)
	local canvas: Frame = make("Frame", {
		Name = "Canvas",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(cfg.Gui.DesignWidth, cfg.Gui.DesignHeight),
	}, gui)
	local canvasScale: UIScale = make("UIScale", { Name = "CanvasScale" }, canvas)
	local column: Frame = make("Frame", {
		Name = "Column",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, cfg.Layout.Top),
		Size = UDim2.fromOffset(COLUMN_WIDTH, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, canvas)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, cfg.Layout.ColumnGap),
	}, column)
	local feed: Frame = make("Frame", {
		Name = "Feed",
		LayoutOrder = 3,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(COLUMN_WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, column)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, cfg.Result.Gap),
	}, feed)
	gui.Parent = parent
	local attachment = UiScale.Attach(gui)

	local connections: { RBXScriptConnection } = {}
	local destroyed = false
	local factor = 1
	local currentTop = cfg.Layout.Top

	-- bar parts (built by EnsureBar, admins only)
	local bar: Frame? = nil
	local bubble: Frame? = nil
	local bubbleScale: UIScale? = nil
	local prefixLabel: TextLabel? = nil
	local box: TextBox? = nil
	local hintLabel: TextLabel? = nil
	local list: CanvasGroup? = nil
	local scroll: ScrollingFrame? = nil
	local highlight: Frame? = nil
	local touchButton: TextButton? = nil

	local open = false
	local openToken = 0
	local hovering = false
	-- the text the view itself last wrote into the box: its change event (immediate or deferred) is not typing
	local wroteText: string? = nil
	local rows: { RowItem } = {}
	local state: ViewState = { Prefix = "", Input = "", Rows = {}, Highlight = 0, PromptKey = "" }
	local bubbleW = cfg.Bubble.MinWidth
	local listW = cfg.List.MinWidth
	local listH = 0
	local collapsed = false
	local pills: { Pill } = {}
	local pillCount = 0
	local self = {} :: View
	self.Gui = gui

	local function bubbleHeight(): number
		return cfg.Bubble.Height
	end

	local function barHeight(withList: boolean): number
		if withList and listH > 0 then
			return bubbleHeight() + cfg.List.Gap + listH
		end
		return bubbleHeight()
	end

	local function computeTop(): number
		local bottom: number? = nil
		if opts.HudBottom ~= nil then
			bottom = opts.HudBottom()
		else
			bottom = hudBottomIn(hudRoot, cfg)
		end
		if bottom == nil then
			return cfg.Layout.Top
		end
		local origin = canvas.AbsolutePosition.Y
		local f = if factor > 0 then factor else 1
		local top = (bottom - origin) / f + cfg.Layout.FollowHud.Gap
		return math.clamp(math.floor(top + 0.5), cfg.Layout.MinTop, cfg.Layout.MaxTop)
	end

	local function relayout()
		if destroyed then
			return
		end
		factor = UiScale.FactorOf(gui)
		if not (factor > 0) then
			factor = 1
		end
		canvasScale.Scale = factor
		local size = gui.AbsoluteSize
		if size.X > 0 and size.Y > 0 then
			canvas.Size = UDim2.fromOffset(size.X / factor, size.Y / factor)
		else
			canvas.Size = UDim2.fromOffset(cfg.Gui.DesignWidth, cfg.Gui.DesignHeight)
		end
		currentTop = computeTop()
		column.Position = UDim2.new(0.5, 0, 0, currentTop)
		local button = touchButton
		if button ~= nil then
			local tb = cfg.TouchButton
			local side = math.max(tb.Size, tb.MinPhysical / factor)
			button.Size = UDim2.fromOffset(side, side)
			button.TextSize = math.floor(tb.TextSize * side / tb.Size)
		end
	end

	local function setBoxText(text: string)
		local b = box
		if b == nil or b.Text == text then
			return
		end
		wroteText = text
		b.Text = text
		b.CursorPosition = #text + 1
	end

	--------------------------------------------------------------------------------------------
	-- Rows
	--------------------------------------------------------------------------------------------

	local function rowTextTransparency(item: RowItem): number
		return if item.Dim then cfg.List.DimTransparency else 0
	end

	local function paintRow(item: RowItem, selected: boolean, animate: boolean)
		local button = item.Button
		local color = if selected then cfg.List.SelectedTextColor else cfg.List.TextColor
		button.FontFace = fontOf(cfg, selected)
		if animate then
			UiFx.Tween(button, T.Highlight, { TextColor3 = color })
		else
			button.TextColor3 = color
		end
	end

	local function newRow(label: string, index: number, dim: boolean, key: string): RowItem
		local holder = scroll :: ScrollingFrame
		local button: TextButton = make("TextButton", {
			Name = "Row" .. index,
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, cfg.List.RowHeight),
			Position = UDim2.fromOffset(0, (index - 1) * cfg.List.RowHeight),
			FontFace = fontOf(cfg, false),
			TextSize = cfg.List.TextSize,
			TextColor3 = cfg.List.TextColor,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = label,
			ZIndex = 2,
			Selectable = false,
		})
		make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, button)
		local item: RowItem = { Button = button, Key = key, Index = index, Dim = dim }
		-- (these die with the row: Destroy disconnects them)
		button.MouseEnter:Connect(function()
			if opts.OnRowHovered ~= nil and open then
				opts.OnRowHovered(item.Index)
			end
		end)
		button.Activated:Connect(function()
			if opts.OnRowActivated ~= nil and open then
				opts.OnRowActivated(item.Index)
			end
		end)
		button.Parent = holder
		return item
	end

	local function keysOf(list_: { RowState }): { string }
		local seen: { [string]: number } = {}
		local keys: { string } = {}
		for _, row in list_ do
			local n = (seen[row.Label] or 0) + 1
			seen[row.Label] = n
			table.insert(keys, row.Label .. "\0" .. n)
		end
		return keys
	end

	local function placeHighlight(animate: boolean)
		local bar_ = highlight
		if bar_ == nil then
			return
		end
		local index = state.Highlight
		if index < 1 or index > #rows then
			bar_.Visible = false
			return
		end
		local target = UDim2.fromOffset(0, (index - 1) * cfg.List.RowHeight)
		if animate and bar_.Visible then
			UiFx.Tween(bar_, T.Highlight, { Position = target })
		else
			bar_.Position = target
		end
		bar_.Visible = true
	end

	local function scrollToHighlight(animate: boolean)
		local s = scroll
		if s == nil then
			return
		end
		local target = PanelView.scrollTo(state.Highlight, s.CanvasPosition.Y, listH, cfg.List.RowHeight)
		local maxY = math.max(0, #rows * cfg.List.RowHeight - listH)
		target = math.clamp(target, 0, maxY)
		if target ~= s.CanvasPosition.Y then
			if animate then
				UiFx.Tween(s, T.Scroll, { CanvasPosition = Vector2.new(0, target) })
			else
				s.CanvasPosition = Vector2.new(0, target)
			end
		end
	end

	local function fadeOutGhosts()
		-- old rows slide up and fade (PLAN §4 "Next prompt"): text copies, so the real rows can be rebuilt
		local s = scroll
		if s == nil or UiFx.IsReducedMotion() then
			return
		end
		local top = s.CanvasPosition.Y
		for i, item in rows do
			local y = (i - 1) * cfg.List.RowHeight
			if y + cfg.List.RowHeight > top and y < top + listH then
				local ghost: TextLabel = make("TextLabel", {
					Name = "Ghost",
					BackgroundTransparency = 1,
					Size = item.Button.Size,
					Position = item.Button.Position,
					FontFace = item.Button.FontFace,
					TextSize = item.Button.TextSize,
					TextColor3 = cfg.List.TextColor,
					TextTransparency = rowTextTransparency(item),
					Text = item.Button.Text,
					ZIndex = 3,
				}, s)
				UiFx.Tween(ghost, quad(T.NextPrompt), {
					Position = item.Button.Position - UDim2.fromOffset(0, T.SlidePx),
					TextTransparency = 1,
				})
				task.delay(T.NextPrompt + 0.05, function()
					ghost:Destroy()
				end)
			end
		end
	end

	local function syncRows(reason: Reason)
		local s = scroll
		if s == nil then
			return
		end
		local wanted = state.Rows
		local keys = keysOf(wanted)
		local rebuild = reason == "Prompt" or reason == "Open"
		local old: { [string]: RowItem } = {}
		if rebuild then
			if reason == "Prompt" and open then
				fadeOutGhosts()
			end
			for _, item in rows do
				item.Button:Destroy()
			end
		else
			for _, item in rows do
				old[item.Key] = item
			end
		end
		local fresh: { RowItem } = {}
		local stagger = 0
		for i, row in wanted do
			local key = keys[i]
			local item = old[key]
			local y = (i - 1) * cfg.List.RowHeight
			if item ~= nil then
				old[key] = nil
				item.Index = i
				item.Button.Name = "Row" .. i
				item.Dim = row.Dim == true
				if item.Button.Position.Y.Offset ~= y then
					UiFx.Tween(item.Button, quad(T.Filter), { Position = UDim2.fromOffset(0, y) })
				end
				item.Button.TextTransparency = rowTextTransparency(item)
			else
				item = newRow(row.Label, i, row.Dim == true, key)
				local target = rowTextTransparency(item)
				local animateIn = open and not UiFx.IsReducedMotion() and reason ~= "Refresh"
				if animateIn then
					local delay = 0
					local duration = T.Filter
					if reason == "Open" then
						duration = T.OpenList
						if i <= T.StaggerRows then
							delay = (i - 1) * T.RowStagger
						end
					elseif reason == "Prompt" then
						duration = T.NextPrompt
					end
					stagger += 1
					item.Button.TextTransparency = 1
					item.Button.Position = UDim2.fromOffset(0, y + T.SlidePx)
					UiFx.Tween(item.Button, quad(duration, Enum.EasingDirection.Out, delay), {
						Position = UDim2.fromOffset(0, y),
						TextTransparency = target,
					})
				else
					item.Button.TextTransparency = target
				end
			end
			table.insert(fresh, item)
		end
		for _, item in old do
			item.Button:Destroy()
		end
		rows = fresh
		s.CanvasSize = UDim2.fromOffset(0, #rows * cfg.List.RowHeight)
		for i, item in rows do
			paintRow(item, i == state.Highlight, false)
		end
	end

	--------------------------------------------------------------------------------------------
	-- Bubble
	--------------------------------------------------------------------------------------------

	local function layoutBubble(animate: boolean)
		local b = bubble
		if b == nil then
			return
		end
		local size = cfg.Bubble.TextSize
		local prefix = state.Prefix
		local hint = state.Hint or ""
		local preview = if state.Input == "" then state.Preview or "" else ""
		local prefixW = measure(prefix, size, false)
		local typedW = measure(if preview ~= "" then preview else state.Input, size, false)
		-- the guillemets fall back to another font that TextService measures narrower
		local hintW = if hint ~= "" then measure(hint, size, false) + cfg.Bubble.HintSlack else 0
		local width, at = PanelView.bubbleWidth(prefixW, typedW, hintW, cfg)
		local p = prefixLabel :: TextLabel
		p.Text = prefix
		p.Visible = prefix ~= ""
		p.Position = UDim2.new(0, at.Prefix, 0.5, 0)
		p.Size = UDim2.new(0, prefixW + 2, 1, 0)
		local h = hintLabel :: TextLabel
		h.Text = hint
		h.Visible = hint ~= ""
		h.Position = UDim2.new(0, at.Hint, 0.5, 0)
		h.Size = UDim2.new(0, hintW + 2, 1, 0)
		local t = box :: TextBox
		setBoxText(state.Input)
		t.PlaceholderText = preview
		local boxW = math.max(typedW, 2) + 2
		t.Position = UDim2.new(0, at.Box, 0.5, 0)
		t.Size = UDim2.new(0, boxW, 1, 0)
		-- a lone short word sits centred in the circle
		if prefix == "" and hint == "" and width == cfg.Bubble.MinWidth then
			t.Position = UDim2.new(0.5, -boxW / 2, 0.5, 0)
		end
		if width ~= bubbleW then
			bubbleW = width
			if animate then
				UiFx.Tween(b, T.BubbleWidth, { Size = UDim2.fromOffset(width, bubbleHeight()) })
			else
				b.Size = UDim2.fromOffset(width, bubbleHeight())
			end
		end
	end

	local function layoutBar(animate: boolean, duration: number?, easing: TweenInfo?)
		local frame = bar
		local group = list
		if frame == nil or group == nil then
			return
		end
		local widest = 0
		for _, row in state.Rows do
			widest = math.max(widest, measure(row.Label, cfg.List.TextSize, true))
		end
		local count = #state.Rows
		local newW = PanelView.listWidth(widest, cfg)
		local newH = if collapsed then 0 else PanelView.listHeight(count, cfg)
		listW, listH = newW, newH
		local info = easing or quad(duration or T.Filter)
		local listSize = UDim2.fromOffset(newW, newH)
		local barSize = UDim2.fromOffset(math.max(newW, bubbleW), barHeight(true))
		if newH > 0 then
			group.Visible = true
		end
		if animate then
			if newH > 0 and group.GroupTransparency > 0 then
				UiFx.Tween(group, info, { Size = listSize, GroupTransparency = 0 })
			else
				UiFx.Tween(group, info, { Size = listSize })
			end
			UiFx.Tween(frame, info, { Size = barSize })
		else
			group.Size = listSize
			frame.Size = barSize
			if newH > 0 then
				group.GroupTransparency = 0
			end
		end
		if newH <= 0 then
			if animate and not UiFx.IsReducedMotion() then
				local mine = openToken
				task.delay(info.Time + info.DelayTime, function()
					if openToken == mine and listH <= 0 and list ~= nil then
						(list :: CanvasGroup).Visible = false
					end
				end)
			else
				group.Visible = false
			end
		end
	end

	--------------------------------------------------------------------------------------------
	-- Build
	--------------------------------------------------------------------------------------------

	function self.EnsureBar(_self: View)
		if bar ~= nil or destroyed then
			return
		end
		local frame: Frame = make("Frame", {
			Name = "Bar",
			LayoutOrder = 2,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(cfg.Bubble.MinWidth, bubbleHeight()),
			Visible = false,
		})
		local b: Frame = make("Frame", {
			Name = "Bubble",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 0),
			Size = UDim2.fromOffset(cfg.Bubble.MinWidth, bubbleHeight()),
			BackgroundColor3 = cfg.Bubble.Color,
			BackgroundTransparency = cfg.Bubble.Transparency,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, frame)
		corner(b, UDim.new(0.5, 0))
		local scale: UIScale = make("UIScale", { Name = "BubbleScale" }, b)
		local p = textLabel("Prefix", cfg, cfg.Bubble.TextSize, b)
		p.AnchorPoint = Vector2.new(0, 0.5)
		p.TextColor3 = cfg.Bubble.TextColor
		p.TextTransparency = cfg.Bubble.PrefixTransparency
		p.ZIndex = 3
		local t: TextBox = make("TextBox", {
			Name = "Input",
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			FontFace = fontOf(cfg, false),
			TextSize = cfg.Bubble.TextSize,
			TextColor3 = cfg.Bubble.TextColor,
			TextTransparency = cfg.Bubble.TypedTransparency,
			TextXAlignment = Enum.TextXAlignment.Left,
			ClearTextOnFocus = false,
			MultiLine = false,
			PlaceholderText = "",
			PlaceholderColor3 = cfg.Bubble.PreviewColor,
			Text = "",
			ZIndex = 3,
			Selectable = false,
		}, b)
		local h = textLabel("Hint", cfg, cfg.Bubble.TextSize, b)
		h.AnchorPoint = Vector2.new(0, 0.5)
		h.TextColor3 = cfg.Bubble.TextColor
		h.TextTransparency = cfg.Bubble.HintTransparency
		h.ZIndex = 3
		local group: CanvasGroup = make("CanvasGroup", {
			Name = "List",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, bubbleHeight() + cfg.List.Gap),
			Size = UDim2.fromOffset(cfg.List.MinWidth, 0),
			BackgroundColor3 = cfg.List.Color,
			BackgroundTransparency = cfg.List.Transparency,
			BorderSizePixel = 0,
			GroupTransparency = 0,
			Visible = false,
			ZIndex = 1,
		}, frame)
		corner(group, UDim.new(0, cfg.List.Corner))
		local s: ScrollingFrame = make("ScrollingFrame", {
			Name = "Scroll",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			CanvasSize = UDim2.new(),
			ScrollBarThickness = 0,
			ScrollBarImageTransparency = 1, -- a 0-thick bar still drew a 1 px line in the CanvasGroup
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ElasticBehavior = Enum.ElasticBehavior.Never,
			Selectable = false,
		}, group)
		local hl: Frame = make("Frame", {
			Name = "Highlight",
			BackgroundColor3 = cfg.List.SelectedColor,
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, cfg.List.RowHeight),
			Visible = false,
			ZIndex = 1,
		}, s)
		frame.Parent = column
		bar, bubble, bubbleScale, prefixLabel, box, hintLabel, list, scroll, highlight = frame, b, scale, p, t, h, group, s, hl
		bubbleW = cfg.Bubble.MinWidth

		table.insert(connections, t:GetPropertyChangedSignal("Text"):Connect(function()
			if wroteText ~= nil and t.Text == wroteText then
				wroteText = nil
				return
			end
			wroteText = nil
			if opts.OnText ~= nil then
				opts.OnText(t.Text)
			end
		end))
		table.insert(connections, t.FocusLost:Connect(function(enterPressed: boolean, input: InputObject?)
			if opts.OnFocusLost ~= nil then
				opts.OnFocusLost(enterPressed, input)
			end
		end))
		table.insert(connections, frame.MouseEnter:Connect(function()
			hovering = true
		end))
		table.insert(connections, frame.MouseLeave:Connect(function()
			hovering = false
		end))
	end

	--------------------------------------------------------------------------------------------
	-- Public
	--------------------------------------------------------------------------------------------

	function self.Render(_self: View, newState: ViewState, reason: Reason?)
		self:EnsureBar()
		local why: Reason = reason or "Refresh"
		local promptChanged = newState.PromptKey ~= state.PromptKey
		if why == "Filter" and promptChanged then
			why = "Prompt"
		end
		state = {
			Prefix = newState.Prefix,
			Input = newState.Input,
			Hint = newState.Hint,
			Preview = newState.Preview,
			Rows = newState.Rows,
			Highlight = newState.Highlight,
			PromptKey = newState.PromptKey,
		}
		if why ~= "Highlight" and why ~= "Hover" then
			collapsed = false
			syncRows(why)
			layoutBubble(open and why ~= "Open")
			layoutBar(open and why ~= "Open", if why == "Prompt" then T.NextPrompt else T.Filter)
			placeHighlight(false)
			scrollToHighlight(false)
		else
			for i, item in rows do
				paintRow(item, i == state.Highlight, open)
			end
			layoutBubble(open)
			placeHighlight(open)
			if why == "Highlight" then
				scrollToHighlight(open)
			end
		end
	end

	function self.Open(_self: View)
		self:EnsureBar()
		relayout()
		openToken += 1
		open = true
		collapsed = false
		local frame = bar :: Frame
		local b = bubble :: Frame
		local scale = bubbleScale :: UIScale
		local group = list :: CanvasGroup
		frame.Visible = true
		-- start from the closed pose, then tween to the open one
		syncRows("Open")
		layoutBubble(false)
		layoutBar(false)
		placeHighlight(false)
		scrollToHighlight(false)
		local reduced = UiFx.IsReducedMotion()
		if not reduced then
			scale.Scale = T.BubbleScaleFrom
			b.BackgroundTransparency = 1
			for _, label in { prefixLabel :: TextLabel, hintLabel :: TextLabel } do
				label.TextTransparency = 1
			end
			(box :: TextBox).TextTransparency = 1
			group.GroupTransparency = 1
			group.Size = UDim2.fromOffset(listW, 0)
			frame.Size = UDim2.fromOffset(math.max(listW, bubbleW), barHeight(false))
		end
		local back = TweenInfo.new(T.OpenBubble, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		UiFx.Tween(scale, back, { Scale = 1 })
		UiFx.Tween(b, quad(T.OpenBubble), { BackgroundTransparency = cfg.Bubble.Transparency })
		UiFx.Tween(prefixLabel :: TextLabel, quad(T.OpenBubble), { TextTransparency = cfg.Bubble.PrefixTransparency })
		UiFx.Tween(hintLabel :: TextLabel, quad(T.OpenBubble), { TextTransparency = cfg.Bubble.HintTransparency })
		UiFx.Tween(box :: TextBox, quad(T.OpenBubble), { TextTransparency = cfg.Bubble.TypedTransparency })
		local quint = TweenInfo.new(T.OpenList, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		UiFx.Tween(group, quint, { Size = UDim2.fromOffset(listW, listH), GroupTransparency = 0 })
		UiFx.Tween(frame, quint, { Size = UDim2.fromOffset(math.max(listW, bubbleW), barHeight(true)) })
	end

	function self.Close(_self: View, instant: boolean?)
		if not open then
			return
		end
		open = false
		hovering = false
		openToken += 1
		local mine = openToken
		local frame = bar
		if frame == nil then
			return
		end
		local b = bubble :: Frame
		local group = list :: CanvasGroup
		if instant or UiFx.IsReducedMotion() then
			frame.Visible = false
			return
		end
		local info = quad(T.Close, Enum.EasingDirection.In)
		UiFx.Tween(bubbleScale :: UIScale, info, { Scale = T.BubbleScaleFrom })
		UiFx.Tween(b, info, { BackgroundTransparency = 1 })
		UiFx.Tween(prefixLabel :: TextLabel, info, { TextTransparency = 1 })
		UiFx.Tween(hintLabel :: TextLabel, info, { TextTransparency = 1 })
		UiFx.Tween(box :: TextBox, info, { TextTransparency = 1 })
		UiFx.Tween(group, info, { Size = UDim2.fromOffset(listW, 0), GroupTransparency = 1 })
		UiFx.Tween(frame, info, { Size = UDim2.fromOffset(math.max(listW, bubbleW), 0) })
		task.delay(T.Close + 0.02, function()
			if openToken == mine and not open and bar ~= nil then
				(bar :: Frame).Visible = false
				-- back to the resting pose for the next open
				b.BackgroundTransparency = cfg.Bubble.Transparency;
				(bubbleScale :: UIScale).Scale = 1
			end
		end)
	end

	function self.IsOpen(_self: View): boolean
		return open
	end

	-- Run: the bubble flashes (0.4 -> 0.1 -> 0.4).
	function self.Flash(_self: View)
		local b = bubble
		if b == nil then
			return
		end
		if UiFx.IsReducedMotion() then
			return
		end
		-- one tween that reverses: two tweens on one property would cancel each other
		b.BackgroundTransparency = cfg.Bubble.Transparency
		UiFx.Tween(b, TweenInfo.new(T.Run / 2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true), {
			BackgroundTransparency = T.FlashTo,
		})
	end

	-- Run: the list collapses while the command is in flight (the bubble stays).
	function self.Collapse(_self: View)
		if bar == nil then
			return
		end
		collapsed = true
		layoutBar(open, T.Run)
		UiFx.Tween(list :: CanvasGroup, quad(T.Run), { GroupTransparency = 1 })
	end

	-- Refused: the bubble shakes x +-6, +-4, +-2 px over 0.25 s.
	function self.Shake(_self: View)
		local b = bubble
		if b == nil then
			return
		end
		UiFx.PlaySound(UiFx.Sounds.Error)
		if UiFx.IsReducedMotion() then
			b.Position = UDim2.new(0.5, 0, 0, 0)
			return
		end
		local offsets: { number } = {}
		for _, px in T.ShakePx do
			table.insert(offsets, px)
			table.insert(offsets, -px)
		end
		table.insert(offsets, 0)
		local step = T.Shake / #offsets
		task.spawn(function()
			for _, x in offsets do
				if destroyed then
					return
				end
				UiFx.Tween(b, TweenInfo.new(step, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
					Position = UDim2.new(0.5, x, 0, 0),
				})
				task.wait(step)
			end
			b.Position = UDim2.new(0.5, 0, 0, 0)
		end)
	end

	-- Next prompt: the taken row pops (UIScale 1 -> 1.06 -> 1); a copy, since the rows get rebuilt.
	function self.PopRow(_self: View, index: number)
		local item = rows[index]
		local s = scroll
		if item == nil or s == nil or UiFx.IsReducedMotion() then
			return
		end
		local ghost: TextLabel = make("TextLabel", {
			Name = "Pop",
			BackgroundColor3 = cfg.List.SelectedColor,
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			Size = item.Button.Size,
			Position = item.Button.Position,
			FontFace = fontOf(cfg, true),
			TextSize = item.Button.TextSize,
			TextColor3 = cfg.List.SelectedTextColor,
			Text = item.Button.Text,
			ZIndex = 4,
		}, s)
		local pop: UIScale = make("UIScale", {}, ghost)
		local half = T.NextPrompt / 2
		UiFx.Tween(pop, TweenInfo.new(half, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true), { Scale = T.Pop })
		UiFx.Tween(ghost, quad(half, Enum.EasingDirection.In, half), { BackgroundTransparency = 1, TextTransparency = 1 })
		task.delay(T.NextPrompt + 0.05, function()
			ghost:Destroy()
		end)
	end

	--------------------------------------------------------------------------------------------
	-- Results
	--------------------------------------------------------------------------------------------

	local function dropPill(pill: Pill, fade: number)
		if pill.Gone then
			return
		end
		pill.Gone = true
		local holder = pill.Holder
		local inner = holder:FindFirstChild("Pill")
		if inner ~= nil and inner:IsA("Frame") and fade > 0 and not UiFx.IsReducedMotion() then
			UiFx.Tween(inner, quad(fade), { BackgroundTransparency = 1 })
			for _, child in inner:GetDescendants() do
				if child:IsA("TextLabel") then
					UiFx.Tween(child, quad(fade), { TextTransparency = 1 })
				elseif child:IsA("Frame") then
					UiFx.Tween(child, quad(fade), { BackgroundTransparency = 1 })
				end
			end
			task.delay(fade + 0.02, function()
				holder:Destroy()
			end)
		else
			holder:Destroy()
		end
		local index = table.find(pills, pill)
		if index ~= nil then
			table.remove(pills, index)
		end
	end

	function self.ShowResult(_self: View, info: ResultInfo)
		if destroyed then
			return
		end
		relayout()
		local r = cfg.Result
		local lines: { string } = {}
		if type(info.Lines) == "table" then
			for i, line in info.Lines :: { string } do
				if i > r.MaxLines then
					break
				end
				table.insert(lines, tostring(line))
			end
		end
		local text = if info.Text ~= "" then info.Text else (if info.Ok then "Done" else "Refused")
		local textW = math.min(measure(text, r.TextSize, false), r.MaxWidth - 2 * r.PaddingX - r.Dot - r.DotGap)
		local width = 2 * r.PaddingX + r.Dot + r.DotGap + textW
		for _, line in lines do
			width = math.max(width, 2 * r.PaddingX + math.min(measure(line, r.TextSize, false), r.MaxWidth - 2 * r.PaddingX))
		end
		width = math.min(math.ceil(width), r.MaxWidth)
		local height = r.Height + (if #lines > 0 then #lines * r.LineHeight + 6 else 0)
		pillCount += 1
		local holder: Frame = make("Frame", {
			Name = "Result" .. pillCount,
			LayoutOrder = -pillCount,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(width, height),
		})
		local inner: Frame = make("Frame", {
			Name = "Pill",
			BackgroundColor3 = r.Color,
			BackgroundTransparency = r.Transparency,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
		}, holder)
		corner(inner, if #lines > 0 then UDim.new(0, cfg.List.Corner) else UDim.new(0.5, 0))
		inner:SetAttribute("Ok", info.Ok)
		local dot: Frame = make("Frame", {
			Name = "Dot",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, r.PaddingX, 0, r.Height / 2),
			Size = UDim2.fromOffset(r.Dot, r.Dot),
			BackgroundColor3 = if info.Ok then r.OkColor else r.RefusedColor,
			BorderSizePixel = 0,
		}, inner)
		corner(dot, UDim.new(0.5, 0))
		local label = textLabel("Text", cfg, r.TextSize, inner)
		label.AnchorPoint = Vector2.new(0, 0.5)
		label.Position = UDim2.new(0, r.PaddingX + r.Dot + r.DotGap, 0, r.Height / 2)
		label.Size = UDim2.new(0, textW + 2, 0, r.Height)
		label.TextColor3 = r.TextColor
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.Text = text
		for i, line in lines do
			local row = textLabel("Line" .. i, cfg, r.TextSize, inner)
			row.Position = UDim2.fromOffset(r.PaddingX, r.Height + (i - 1) * r.LineHeight)
			row.Size = UDim2.new(1, -2 * r.PaddingX, 0, r.LineHeight)
			row.TextColor3 = r.TextColor
			row.TextTransparency = 0.15
			row.TextTruncate = Enum.TextTruncate.AtEnd
			row.Text = line
		end
		holder.Parent = feed
		local pill: Pill = { Holder = holder, Born = os.clock(), Gone = false }
		table.insert(pills, 1, pill)
		while #pills > r.MaxPills do
			dropPill(pills[#pills], 0.15)
		end
		-- drops ResultDrop px and fades in
		if not UiFx.IsReducedMotion() then
			inner.Position = UDim2.fromOffset(0, -T.ResultDrop)
			inner.BackgroundTransparency = 1
			label.TextTransparency = 1
			dot.BackgroundTransparency = 1
			UiFx.Tween(inner, quad(T.ResultIn), { Position = UDim2.fromOffset(0, 0), BackgroundTransparency = r.Transparency })
			UiFx.Tween(label, quad(T.ResultIn), { TextTransparency = 0 })
			UiFx.Tween(dot, quad(T.ResultIn), { BackgroundTransparency = 0 })
			for _, child in inner:GetChildren() do
				if child:IsA("TextLabel") and child ~= label then
					child.TextTransparency = 1
					UiFx.Tween(child, quad(T.ResultIn), { TextTransparency = 0.15 })
				end
			end
		end
		local hold = if #lines > 0 then r.LinesHold else r.Hold
		task.delay(hold, function()
			dropPill(pill, T.ResultOut)
		end)
	end

	--------------------------------------------------------------------------------------------
	-- Touch button, focus, layout
	--------------------------------------------------------------------------------------------

	function self.SetTouchButton(_self: View, visible: boolean)
		if visible and touchButton == nil and not destroyed then
			local tb = cfg.TouchButton
			local button: TextButton = make("TextButton", {
				Name = "AdminButton",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -tb.Margin, 0, tb.Margin),
				Size = UDim2.fromOffset(tb.Size, tb.Size),
				BackgroundColor3 = cfg.Bubble.Color,
				BackgroundTransparency = cfg.Bubble.Transparency,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				FontFace = fontOf(cfg, true),
				TextSize = tb.TextSize,
				TextColor3 = cfg.Bubble.TextColor,
				Text = tb.Text,
				ZIndex = 5,
			}, canvas)
			corner(button, UDim.new(0.5, 0))
			table.insert(connections, button.Activated:Connect(function()
				if opts.OnTouchButton ~= nil then
					opts.OnTouchButton()
				end
			end))
			touchButton = button
			relayout()
		end
		if touchButton ~= nil then
			(touchButton :: TextButton).Visible = visible
		end
	end

	function self.GetBox(_self: View): TextBox?
		return box
	end

	function self.GetColumn(_self: View): Frame
		return column
	end

	-- Whether an absolute position (an InputObject's) is over the bubble, the list or the touch button.
	function self.Contains(_self: View, position: Vector2): boolean
		if not open then
			return false
		end
		if hovering then
			return true
		end
		for _, part in { bubble :: GuiObject?, list :: GuiObject?, touchButton :: GuiObject? } do
			if part ~= nil and part.Visible then
				local min = part.AbsolutePosition
				local max = min + part.AbsoluteSize
				if position.X >= min.X and position.X <= max.X and position.Y >= min.Y and position.Y <= max.Y then
					return true
				end
			end
		end
		return false
	end

	function self.FocusBox(_self: View)
		local b = box
		if b ~= nil and open and b:IsDescendantOf(game) then
			pcall(function()
				b:CaptureFocus()
				b.CursorPosition = #b.Text + 1
			end)
		end
	end

	function self.ReleaseFocus(_self: View)
		local b = box
		if b ~= nil and b:IsFocused() then
			b:ReleaseFocus(false)
		end
	end

	function self.Relayout(_self: View)
		relayout()
	end

	function self.Inspect(_self: View): { [string]: any }
		local rowInfo: { { [string]: any } } = {}
		for i, item in rows do
			table.insert(rowInfo, {
				Label = item.Button.Text,
				Selected = i == state.Highlight,
				Bold = item.Button.FontFace.Weight == cfg.Font.Selected,
				TextColor = string.lower(item.Button.TextColor3:ToHex()),
				Dim = item.Dim,
				Y = item.Button.Position.Y.Offset,
				Height = item.Button.Size.Y.Offset,
			})
		end
		local feedTexts: { { [string]: any } } = {}
		for _, pill in pills do
			local inner = pill.Holder:FindFirstChild("Pill")
			local label = if inner ~= nil then inner:FindFirstChild("Text") else nil
			table.insert(feedTexts, {
				Text = if label ~= nil and label:IsA("TextLabel") then label.Text else "",
				Ok = if inner ~= nil then inner:GetAttribute("Ok") else nil,
				Width = pill.Holder.Size.X.Offset,
				Height = pill.Holder.Size.Y.Offset,
			})
		end
		local hl = highlight
		return {
			Open = open,
			Built = bar ~= nil,
			Factor = factor,
			Top = currentTop,
			Bubble = {
				Width = bubbleW,
				Height = bubbleHeight(),
				Preview = if box ~= nil then (box :: TextBox).PlaceholderText else nil,
				Prefix = state.Prefix,
				Input = if box ~= nil then (box :: TextBox).Text else "",
				Hint = state.Hint,
				Color = string.lower(cfg.Bubble.Color:ToHex()),
				Transparency = cfg.Bubble.Transparency,
			},
			List = {
				Width = listW,
				Height = listH,
				Visible = list ~= nil and (list :: CanvasGroup).Visible,
				Corner = cfg.List.Corner,
				ScrollBarThickness = if scroll ~= nil then (scroll :: ScrollingFrame).ScrollBarThickness else nil,
				CanvasHeight = #rows * cfg.List.RowHeight,
				CanvasY = if scroll ~= nil then (scroll :: ScrollingFrame).CanvasPosition.Y else 0,
				HighlightY = if hl ~= nil and hl.Visible then hl.Position.Y.Offset else nil,
				HighlightColor = if hl ~= nil then string.lower(hl.BackgroundColor3:ToHex()) else nil,
			},
			Rows = rowInfo,
			Feed = feedTexts,
			TouchButton = touchButton ~= nil and (touchButton :: TextButton).Visible,
			Font = FONT_FAMILY,
		}
	end

	function self.Destroy(_self: View)
		if destroyed then
			return
		end
		destroyed = true
		open = false
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		attachment:Destroy()
		gui:Destroy()
	end

	table.insert(connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout))
	relayout()
	return self
end

return PanelView
