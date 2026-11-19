--!strict
--[[
	JudgeScreen — the end-of-match judge (INKWAVE_Systems.md §4.3), drawn with the AUTHORED template
	StarterGui.UI.JudgingScreen (Figma "Splatoon UI" Group 314) and animated from JudgeModel.sample
	like the INKWAVE reference clip:

	* the screen dims and "JUDGING" pops in, its three dots bobbing in turn;
	* at 0.45 s the bar rises in with both teams' pills, their zeros and an ink blob at each end;
	* the fills race from the ends toward the middle while the numbers shuffle, hide behind "??.?%"
	  (the blobs jostling), then count up as the fills overshoot to the real split and meet in a
	  splash that bursts the blobs;
	* the winner's stamp ("<TEAM> WINS!" on a splat of their ink) pops under their side while the
	  loser's number and pill dim and the title fades; at 5.1 s the results screen (victory / defeat)
	  opens and this fades out over it.

	Left = the viewer's team (template LeftTeam / LeftFill / LeftMarker), right = the other team.
	Every coloured part takes its team's ink (Directory:TeamColor); pill text is dark or white for
	contrast. Turf War shows turf percentages, the other team modes their final scores
	(JudgeModel.fromResults); free-for-all modes have no judge.
	The template stays editable in Studio; it is cloned into its own ScreenGui (InkJudge) just above
	the HUD overlay, so the results screen opens under it. Character spawns also copy StarterGui into
	PlayerGui: that static copy is switched off. Without the template there is no judge (warned once)
	and the results screen still opens on time.
	Owner: Chat 14 (HUD); template-based rewrite 2026-10-02.
]]

local StarterGui = game:GetService("StarterGui")

local Easing = require(script.Parent.Parent.ViewModels.Easing)
local Fade = require(script.Parent.Parent.UI.Fade)
local HudTypes = require(script.Parent.Parent.HudTypes)
local JudgeModel = require(script.Parent.Parent.ViewModels.JudgeModel)
local Theme = require(script.Parent.Parent.Theme)

type Context = HudTypes.Context
type FrameInfo = HudTypes.FrameInfo

local COLOR = Theme.Color
local WHITE = Color3.new(1, 1, 1)
local DIM_NUMBER = Color3.fromRGB(150, 150, 158) -- the loser's number
local DIM_PILL = Color3.fromRGB(70, 66, 82) -- the loser's pill blends toward this
local DRAW_SPLAT = Color3.fromRGB(196, 196, 206)
local DESIGN_W, DESIGN_H = 1920, 1080

local TEMPLATE_FOLDER = "UI"
local TEMPLATE_NAME = "JudgingScreen"
local GUI_NAME = "InkJudge"

local TITLE_IN, TITLE_TIME = 0.2, 0.35
local MARKER_IN, MARKER_TIME = 0.5, 0.3
local SLIDE = 0.06 -- the bar group rises this fraction of the judging frame's height as it enters
local JITTER = 0.008 -- track fraction the fronts jostle during "??.?%"
local SPLASH_GROW, SPLASH_TIME = 0.25, 0.45
local BURST_TIME = 0.12 -- the blobs burst as the fills meet

type Side = {
	Team: GuiObject?,
	TeamRest: UDim2,
	Percent: GuiObject?,
	Pill: GuiObject?,
	PillText: TextLabel?,
	Fill: GuiObject?,
	Ink: ImageLabel?,
	Marker: GuiObject?,
	MarkerRest: UDim2,
	MarkerScale: UIScale?,
	Text: string,
	NumberFade: number,
	NumberColor: Color3,
}

type View = {
	Gui: ScreenGui,
	BigText: any,
	Judging: GuiObject,
	Backdrop: GuiObject?,
	Title: GuiObject?,
	TitleScale: UIScale?,
	Dots: { UIScale },
	Bar: GuiObject?,
	BarRest: UDim2,
	TrackX0: number, -- the track inside the bar (bar scale units)
	TrackW: number,
	Left: Side,
	Right: Side,
	Splash: ImageLabel?,
	SplashScale: UIScale?,
	Stamp: GuiObject?,
	StampRest: UDim2,
	StampRotation: number,
	StampScale: UIScale?,
	StampSplat: ImageLabel?,
	StampLabel: GuiObject?,
	Groups: { GuiObject }, -- Fade groups (captured once)
	Fades: { [Instance]: number },
	Strokes: { UIStroke },
	StrokeFactor: number,
}

export type Inspection = {
	Built: boolean,
	Visible: boolean,
	LeftText: string,
	RightText: string,
	LeftColor: Color3?,
	RightColor: Color3?,
	StampVisible: boolean,
	StampSide: string, -- "Left" | "Right" | "Center"
	SplashVisible: boolean,
}

export type JudgeScreen = {
	Start: (self: JudgeScreen, data: JudgeModel.JudgeData, now: number) -> (),
	Hide: (self: JudgeScreen) -> (),
	IsActive: (self: JudgeScreen) -> boolean,
	Elapsed: (self: JudgeScreen, now: number) -> number,
	SetFrozenAt: (self: JudgeScreen, t: number?) -> (),
	GetFrame: (self: JudgeScreen) -> JudgeModel.JudgeFrame?,
	Inspect: (self: JudgeScreen) -> Inspection,
	Step: (self: JudgeScreen, frame: FrameInfo) -> (),
	Destroy: (self: JudgeScreen) -> (),
	_ctx: Context,
	_template: () -> ScreenGui?,
	_view: View?,
	_warned: boolean,
	_guard: RBXScriptConnection?,
	_data: JudgeModel.JudgeData?,
	_startedAt: number,
	_frozenAt: number?,
	_seed: number,
	_last: JudgeModel.JudgeFrame?,
	_colorA: Color3?,
	_colorB: Color3?,
	_stampSide: string,
	_splitA: number,
}

local JudgeScreenModule = {}

-- Pill text that reads on `color`: dark ink on light colours (lime, lemon), white on dark ones.
function JudgeScreenModule.textOn(color: Color3): Color3
	local function linear(c: number): number
		return if c <= 0.04045 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
	end
	local luminance = 0.2126 * linear(color.R) + 0.7152 * linear(color.G) + 0.0722 * linear(color.B)
	return if luminance > 0.4 then COLOR.Ink else WHITE
end

------------------------------------------------------------------------------------------------
-- Template plumbing
------------------------------------------------------------------------------------------------

local function defaultTemplate(): ScreenGui?
	local folder = StarterGui:FindFirstChild(TEMPLATE_FOLDER)
	local template = if folder ~= nil then folder:FindFirstChild(TEMPLATE_NAME) else nil
	if template ~= nil and template:IsA("ScreenGui") then
		return template
	end
	return nil
end

-- A character spawn copies StarterGui into PlayerGui: keep that static copy of the template off.
local function silenceCopy(instance: Instance)
	local parent = instance.Parent
	if instance:IsA("ScreenGui") and instance.Name == TEMPLATE_NAME and parent ~= nil and parent.Name == TEMPLATE_FOLDER then
		instance.Enabled = false
	end
end

local function guardCopies(host: Instance?): RBXScriptConnection?
	if host == nil or not host:IsA("PlayerGui") then
		return nil
	end
	for _, descendant in host:GetDescendants() do
		silenceCopy(descendant)
	end
	return host.DescendantAdded:Connect(silenceCopy)
end

local function hostOf(ctx: Context): Instance?
	local overlay = ctx.Layers.Overlay.Parent
	return if overlay ~= nil then overlay.Parent else nil
end

local function guiChild(parent: Instance?, name: string): GuiObject?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

local function uiScale(parent: Instance, name: string): UIScale
	local existing = parent:FindFirstChild(name)
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = name
	scale.Parent = parent
	return scale
end

local function setTexts(container: Instance?, text: string)
	if container == nil then
		return
	end
	for _, descendant in container:GetDescendants() do
		if descendant:IsA("TextLabel") then
			descendant.Text = text
		end
	end
end

local function makeSide(judging: GuiObject, bar: GuiObject?, track: GuiObject?, prefix: string): Side
	local team = guiChild(judging, prefix .. "Team")
	local pill = guiChild(team, "Pill")
	local pillLabel = guiChild(pill, "Label")
	local pillText = if pillLabel ~= nil then pillLabel:FindFirstChild("Text") else nil
	local fill = guiChild(track, prefix .. "Fill")
	local ink = if fill ~= nil then fill:FindFirstChild("Ink") else nil
	local marker = guiChild(bar, prefix .. "Marker")
	return {
		Team = team,
		TeamRest = if team ~= nil then team.Position else UDim2.new(),
		Percent = guiChild(team, "Percent"),
		Pill = pill,
		PillText = if pillText ~= nil and pillText:IsA("TextLabel") then pillText else nil,
		Fill = fill,
		Ink = if ink ~= nil and ink:IsA("ImageLabel") then ink else nil,
		Marker = marker,
		MarkerRest = if marker ~= nil then marker.Position else UDim2.new(),
		MarkerScale = if marker ~= nil then uiScale(marker, "PopScale") else nil,
		Text = "",
		NumberFade = -1,
		NumberColor = WHITE,
	}
end

local function build(template: ScreenGui, host: Instance?): View?
	local gui = template:Clone()
	gui.Name = GUI_NAME
	gui.Enabled = false
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = Theme.DisplayOrder.Overlay + 1
	for _, descendant in gui:GetDescendants() do
		if descendant:IsA("BaseScript") then
			descendant:Destroy() -- the template's binder and stroke scaler: this widget does both
		end
	end
	local screen = gui:FindFirstChild("Screen")
	local judging = guiChild(screen, "Judging")
	local module = gui:FindFirstChild("BigText")
	if judging == nil or module == nil or not module:IsA("ModuleScript") then
		gui:Destroy()
		return nil
	end
	local BigText = (require :: any)(module)
	local bar = guiChild(judging, "Bar")
	local track = guiChild(bar, "Track")
	local title = guiChild(judging, "Title")
	local dots: { UIScale } = {}
	local dotHolder = if title ~= nil then title:FindFirstChild("Dots") else nil
	for index = 1, 3 do
		local dot = guiChild(dotHolder, "Dot" .. index)
		if dot ~= nil then
			table.insert(dots, uiScale(dot, "Bob"))
		end
	end
	local splash = guiChild(bar, "Splash")
	local stamp = guiChild(judging, "Stamp")
	local stampSplat = guiChild(stamp, "Splat")
	local view: View = {
		Gui = gui,
		BigText = BigText,
		Judging = judging,
		Backdrop = guiChild(screen, "Backdrop"),
		Title = title,
		TitleScale = if title ~= nil then uiScale(title, "PopScale") else nil,
		Dots = dots,
		Bar = bar,
		BarRest = if bar ~= nil then bar.Position else UDim2.new(),
		TrackX0 = if track ~= nil then track.Position.X.Scale - track.Size.X.Scale * track.AnchorPoint.X else 0,
		TrackW = if track ~= nil then track.Size.X.Scale else 1,
		Left = makeSide(judging, bar, track, "Left"),
		Right = makeSide(judging, bar, track, "Right"),
		Splash = if splash ~= nil and splash:IsA("ImageLabel") then splash else nil,
		SplashScale = if splash ~= nil then uiScale(splash, "BurstScale") else nil,
		Stamp = stamp,
		StampRest = if stamp ~= nil then stamp.Position else UDim2.fromScale(0.3, 1.2),
		StampRotation = if stamp ~= nil then stamp.Rotation else -6,
		StampScale = if stamp ~= nil then uiScale(stamp, "PopScale") else nil,
		StampSplat = if stampSplat ~= nil and stampSplat:IsA("ImageLabel") then stampSplat else nil,
		StampLabel = guiChild(stamp, "Label"),
		Groups = {},
		Fades = {},
		Strokes = {},
		StrokeFactor = -1,
	}
	-- Fade groups: each animates on its own; the numbers fade through BigText (they rebuild).
	local groups: { GuiObject? } = { view.Backdrop, title, view.Left.Pill, view.Right.Pill, view.Left.Marker, view.Right.Marker, stamp }
	if bar ~= nil then
		for _, part in bar:GetChildren() do
			if part:IsA("GuiObject") and part ~= view.Left.Marker and part ~= view.Right.Marker and part ~= splash then
				table.insert(groups, part)
			end
		end
	end
	for _, group in groups do
		if group ~= nil then
			Fade.capture(group)
			table.insert(view.Groups, group)
		end
	end
	for _, side in { view.Left, view.Right } do
		if side.Percent ~= nil then
			Fade.forget(side.Percent :: GuiObject)
		end
	end
	for _, descendant in gui:GetDescendants() do
		if descendant:IsA("UIStroke") and type(descendant:GetAttribute("BaseThickness")) == "number" then
			table.insert(view.Strokes, descendant)
		end
	end
	if view.Splash ~= nil then
		(view.Splash :: ImageLabel).Visible = false
	end
	if stamp ~= nil then
		stamp.Visible = false
	end
	gui.Parent = host
	return view
end

------------------------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------------------------

local function fade(view: View, root: GuiObject?, amount: number)
	if root == nil then
		return
	end
	local value = math.clamp(amount, 0, 1)
	if view.Fades[root] == value then
		return
	end
	view.Fades[root] = value
	Fade.apply(root, value)
end

local function paintSide(side: Side, color: Color3)
	if side.Ink ~= nil then
		(side.Ink :: ImageLabel).ImageColor3 = color
	end
	if side.Marker ~= nil and side.Marker:IsA("ImageLabel") then
		side.Marker.ImageColor3 = color
	end
	if side.Pill ~= nil then
		(side.Pill :: GuiObject).BackgroundColor3 = color
	end
	if side.PillText ~= nil then
		(side.PillText :: TextLabel).TextColor3 = JudgeScreenModule.textOn(color)
	end
end

local function setFill(view: View, side: Side, fraction: number, fromRight: boolean)
	local fill = side.Fill
	if fill ~= nil then
		local f = math.clamp(fraction, 0, 1)
		fill.Visible = f > 0.002
		if fill.Visible then
			fill.Size = UDim2.fromScale(f, 1)
			if side.Ink ~= nil then
				(side.Ink :: ImageLabel).Size = UDim2.fromScale(1 / f, 1)
			end
		end
	end
	local marker = side.Marker
	if marker ~= nil then
		local front = if fromRight then 1 - fraction else fraction
		marker.Position = UDim2.new(view.TrackX0 + math.clamp(front, 0, 1) * view.TrackW, 0, side.MarkerRest.Y.Scale, side.MarkerRest.Y.Offset)
	end
end

local function setNumber(view: View, side: Side, text: string, transparency: number, color: Color3)
	local container = side.Percent
	if container == nil then
		return
	end
	local changed = false
	if color ~= side.NumberColor then
		side.NumberColor = color
		container:SetAttribute("FillColor", color)
		changed = true
	end
	if text ~= side.Text then
		side.Text = text
		view.BigText.Set(container, text)
		changed = true
	elseif changed then
		view.BigText.SetColors(container, color, nil)
	end
	if changed or transparency ~= side.NumberFade then
		side.NumberFade = transparency
		view.BigText.SetTransparency(container, math.clamp(transparency, 0, 1))
	end
end

local function stepStrokes(view: View)
	local size = view.Gui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local factor = math.min(size.X / DESIGN_W, size.Y / DESIGN_H)
	if math.abs(factor - view.StrokeFactor) < 0.001 then
		return
	end
	view.StrokeFactor = factor
	for _, stroke in view.Strokes do
		local base = stroke:GetAttribute("BaseThickness")
		if type(base) == "number" then
			stroke.Thickness = math.max(base * factor, 0.75)
		end
	end
end

local function ensureView(self: JudgeScreen): View?
	if self._view ~= nil then
		return self._view
	end
	local template = self._template()
	if template == nil then
		if not self._warned then
			self._warned = true
			warn(string.format("[UIController] JudgeScreen: no StarterGui.%s.%s template; the judge is off", TEMPLATE_FOLDER, TEMPLATE_NAME))
		end
		return nil
	end
	local ok, built = pcall(build, template, hostOf(self._ctx))
	if not ok or built == nil then
		if not self._warned then
			self._warned = true
			warn("[UIController] JudgeScreen: the template could not be used: " .. tostring(built))
		end
		return nil
	end
	self._view = built
	return built
end

------------------------------------------------------------------------------------------------
-- Object
------------------------------------------------------------------------------------------------

-- `template` returns the authored ScreenGui (default StarterGui.UI.JudgingScreen; specs inject one).
function JudgeScreenModule.new(ctx: Context, template: (() -> ScreenGui?)?): JudgeScreen
	local self: JudgeScreen = {
		Start = JudgeScreenModule.Start,
		Hide = function(self: JudgeScreen)
			self._data = nil
			local view = self._view
			if view ~= nil then
				view.Gui.Enabled = false
			end
		end,
		IsActive = function(self: JudgeScreen): boolean
			return self._data ~= nil
		end,
		Elapsed = function(self: JudgeScreen, now: number): number
			return self._frozenAt or (now - self._startedAt)
		end,
		SetFrozenAt = function(self: JudgeScreen, t: number?)
			self._frozenAt = t
		end,
		GetFrame = function(self: JudgeScreen): JudgeModel.JudgeFrame?
			return self._last
		end,
		Inspect = JudgeScreenModule.Inspect,
		Step = JudgeScreenModule.Step,
		Destroy = function(self: JudgeScreen)
			if self._guard ~= nil then
				self._guard:Disconnect()
				self._guard = nil
			end
			local view = self._view
			if view ~= nil then
				for _, group in view.Groups do
					Fade.forget(group)
				end
				view.Gui:Destroy()
				self._view = nil
			end
			self._data = nil
		end,
		_ctx = ctx,
		_template = template or defaultTemplate,
		_view = nil,
		_warned = false,
		_guard = guardCopies(hostOf(ctx)),
		_data = nil,
		_startedAt = 0,
		_frozenAt = nil,
		_seed = 1,
		_last = nil,
		_colorA = nil,
		_colorB = nil,
		_stampSide = "Left",
		_splitA = 0.5,
	}
	return self
end

function JudgeScreenModule.Start(self: JudgeScreen, data: JudgeModel.JudgeData, now: number)
	-- A freeze set before the start (preview screenshots) is kept on purpose.
	self._data = data
	self._startedAt = now
	self._last = nil
	local scoreA = if data.Kind == "Score" then data.ScoreA or 0 else data.FractionA * 1000
	local scoreB = if data.Kind == "Score" then data.ScoreB or 0 else data.FractionB * 7000
	self._seed = math.floor((scoreA * 13 + scoreB) % 9973) + 1
	self._splitA = (JudgeModel.split(data.FractionA, data.FractionB))
	local directory = self._ctx.Directory
	local colorA = directory:TeamColor(data.TeamA)
	local colorB = directory:TeamColor(data.TeamB)
	self._colorA, self._colorB = colorA, colorB
	self._stampSide = if data.Winner == "A" then "Left" elseif data.Winner == "B" then "Right" else "Center"
	local view = ensureView(self)
	if view == nil then
		return
	end
	paintSide(view.Left, colorA)
	paintSide(view.Right, colorB)
	for _, side in { view.Left, view.Right } do
		side.Text = ""
		side.NumberFade = -1
		side.NumberColor = Color3.new(0, 0, 0) -- forces the first paint
	end
	if view.Left.PillText ~= nil then
		(view.Left.PillText :: TextLabel).Text = string.upper(data.NameA)
	end
	if view.Right.PillText ~= nil then
		(view.Right.PillText :: TextLabel).Text = string.upper(data.NameB)
	end
	local stamp = view.Stamp
	if stamp ~= nil then
		local rest = view.StampRest
		if self._stampSide == "Right" then
			stamp.Position = UDim2.new(1 - rest.X.Scale, -rest.X.Offset, rest.Y.Scale, rest.Y.Offset)
			stamp.Rotation = -view.StampRotation
		elseif self._stampSide == "Center" then
			stamp.Position = UDim2.new(0.5, 0, rest.Y.Scale, rest.Y.Offset)
			stamp.Rotation = view.StampRotation * 0.5
		else
			stamp.Position = rest
			stamp.Rotation = view.StampRotation
		end
		if view.StampSplat ~= nil then
			(view.StampSplat :: ImageLabel).ImageColor3 = if data.Winner == "A" then colorA elseif data.Winner == "B" then colorB else DRAW_SPLAT
		end
		setTexts(view.StampLabel, JudgeModel.stampText(data))
	end
	table.clear(view.Fades)
end

function JudgeScreenModule.Inspect(self: JudgeScreen): Inspection
	local view = self._view
	return {
		Built = view ~= nil,
		Visible = view ~= nil and view.Gui.Enabled,
		LeftText = if view ~= nil then view.Left.Text else "",
		RightText = if view ~= nil then view.Right.Text else "",
		LeftColor = self._colorA,
		RightColor = self._colorB,
		StampVisible = view ~= nil and view.Stamp ~= nil and (view.Stamp :: GuiObject).Visible,
		StampSide = self._stampSide,
		SplashVisible = view ~= nil and view.Splash ~= nil and (view.Splash :: ImageLabel).Visible,
	}
end

function JudgeScreenModule.Step(self: JudgeScreen, frame: FrameInfo)
	local data = self._data
	local view = self._view
	if data == nil then
		if view ~= nil and view.Gui.Enabled then
			view.Gui.Enabled = false
		end
		return
	end
	local t = self:Elapsed(frame.Now)
	local sample = JudgeModel.sample(t, data, self._seed)
	self._last = sample
	if sample.Finished then
		self:Hide()
		return
	end
	if view == nil then
		return
	end
	view.Gui.Enabled = true
	local alpha = math.min(Easing.progress(t, 0, 0.3), sample.Alpha)

	-- Backdrop and title
	fade(view, view.Backdrop, 1 - alpha)
	local titleIn = Easing.progress(t, TITLE_IN, TITLE_TIME)
	fade(view, view.Title, 1 - alpha * math.clamp(titleIn * 2, 0, 1) * sample.TitleAlpha)
	if view.TitleScale ~= nil then
		view.TitleScale.Scale = Easing.lerp(0.6, 1, Easing.outBack(titleIn, 2.2))
	end
	for index, dot in view.Dots do
		local wave = math.sin((t * 1.6 - (index - 1) / 3) * 2 * math.pi)
		dot.Scale = 1 + 0.45 * math.max(0, wave) ^ 2
	end

	-- Bar group entrance (rises into place with the pills and zeros)
	local barIn = sample.BarIn
	local barAlpha = alpha * barIn
	local lift = (1 - barIn) * SLIDE
	if view.Bar ~= nil then
		(view.Bar :: GuiObject).Position = view.BarRest + UDim2.fromScale(0, lift)
	end
	for _, side in { view.Left, view.Right } do
		if side.Team ~= nil then
			(side.Team :: GuiObject).Position = side.TeamRest + UDim2.fromScale(0, lift)
		end
	end
	for _, group in view.Groups do
		if group ~= view.Backdrop and group ~= view.Title and group ~= view.Stamp and group ~= view.Left.Marker and group ~= view.Right.Marker then
			fade(view, group, 1 - barAlpha)
		end
	end

	-- Fills race in, jostle, then settle on the split
	local jitterA = sample.Jitter * JITTER * math.sin(t * 53)
	local jitterB = sample.Jitter * JITTER * math.sin(t * 47 + 1.3)
	setFill(view, view.Left, sample.BarA + jitterA, false)
	setFill(view, view.Right, sample.BarB + jitterB, true)

	-- Blobs: pop in at the ends, ride the fronts, burst when the fills meet
	local pop = Easing.outBack(Easing.progress(t, MARKER_IN, MARKER_TIME), 2.4)
	local burst = if sample.SplashAge >= 0 then Easing.progress(sample.SplashAge, 0, BURST_TIME) else 0
	for _, side in { view.Left, view.Right } do
		if side.MarkerScale ~= nil then
			side.MarkerScale.Scale = math.max(0.001, pop * (1 + 0.35 * burst))
		end
		if side.Marker ~= nil then
			(side.Marker :: GuiObject).Visible = burst < 1
			fade(view, side.Marker, 1 - alpha * barIn * (1 - burst))
		end
	end

	-- Numbers (the loser's dims once the winner is stamped)
	local dimA = if data.Winner == "B" then sample.Dim else 0
	local dimB = if data.Winner == "A" then sample.Dim else 0
	setNumber(view, view.Left, sample.TextA, 1 - barAlpha * (1 - 0.25 * dimA), WHITE:Lerp(DIM_NUMBER, dimA))
	setNumber(view, view.Right, sample.TextB, 1 - barAlpha * (1 - 0.25 * dimB), WHITE:Lerp(DIM_NUMBER, dimB))
	local colorA, colorB = self._colorA, self._colorB
	if colorA ~= nil and view.Left.Pill ~= nil then
		(view.Left.Pill :: GuiObject).BackgroundColor3 = colorA:Lerp(DIM_PILL, 0.6 * dimA)
	end
	if colorB ~= nil and view.Right.Pill ~= nil then
		(view.Right.Pill :: GuiObject).BackgroundColor3 = colorB:Lerp(DIM_PILL, 0.6 * dimB)
	end

	-- Splash where the fills meet
	local splash = view.Splash
	if splash ~= nil then
		local age = sample.SplashAge
		local live = age >= 0 and age < SPLASH_TIME
		splash.Visible = live and alpha > 0
		if live then
			splash.Position = UDim2.fromScale(view.TrackX0 + self._splitA * view.TrackW, 0.5)
			if view.SplashScale ~= nil then
				view.SplashScale.Scale = Easing.lerp(0.3, 1.25, Easing.outCubic(age / SPLASH_GROW))
			end
			splash.ImageTransparency = math.max(1 - alpha, Easing.progress(age, 0.12, SPLASH_TIME - 0.12))
		end
	end

	-- Winner stamp
	local stamp = view.Stamp
	if stamp ~= nil then
		stamp.Visible = sample.ShowStamp
		if sample.ShowStamp then
			if view.StampScale ~= nil then
				view.StampScale.Scale = math.max(0.001, Easing.lerp(0.2, 1, Easing.outBack(sample.StampPop, 2.2)))
			end
			fade(view, stamp, 1 - alpha * math.clamp(sample.StampPop * 4, 0, 1))
		end
	end

	stepStrokes(view)
end

return JudgeScreenModule
