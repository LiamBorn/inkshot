--!strict
--[[
	JudgeScreen — the end-of-match judge (INKWAVE_Systems.md §4.3), drawn with the AUTHORED template
	StarterGui.UI.JudgingScreen (Figma "Splatoon UI" Group 314) and animated from JudgeModel.sample
	like the INKWAVE reference clip:

	* the screen dims and "JUDGING" pops in, its three dots bobbing in turn;
	* at 0.45 s the bar rises in with both teams' pills, their zeros and an ink blob at each end;
	* turf: the fills race from the ends toward the middle while the numbers shuffle, hide behind "??.?%"
	  (the blobs jostling), then count up as the fills overshoot to the real split and meet in a
	  splash that bursts the blobs; (Chat 43) score modes (TDM splats, CTF captures): the numbers count up
	  together while the fills race in with the drumroll and land on the split at the hit;
	* the winner's stamp ("<TEAM> WINS!" on a splat of their ink) pops under their side while the
	  loser's number and pill dim and the title fades; then the results screen opens and this fades out.

	Left = the viewer's team (template LeftTeam / LeftFill / LeftMarker), right = the other team.
	Every coloured part takes its team's ink; pill text is dark or white for contrast. Turf War shows turf
	percentages, the other team modes their final scores (JudgeModel.fromResults); free-for-all modes
	have no judge.

	Two ways to run it:
	* (Chat 43, wave H) JudgeScreen.attach(gui, { TeamColor }) drives the UiScreens clone of the screen
	  (MatchHud/RoundEnd shows / hides it and gives the time): :Prepare(data), :RenderEnding(e, text,
	  colour, frame) — the round's end callout ("TIME'S UP!" / "FINISH!" on the stamp, big at the centre,
	  the world dimmed) — and :RenderJudge(t, sample, options) on the round-end timeline.
	* (legacy, Chat 14) JudgeScreen.new(ctx, template?) clones the template into its own ScreenGui
	  (InkJudge) above the old HUD overlay and runs its own clock (:Start / :Step), as its spec does.
	Without the template there is no judge (warned once).
	Owner: Chat 14 (HUD); template-based rewrite 2026-10-02; wave H round end: Chat 43.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PortedBigText = require(script.Parent.Parent.Parent.Parent.UI.BigText)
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
local CALLOUT_SPOT = UDim2.fromScale(0.5, 0.56) -- (Chat 43) the end callout's stamp (judging frame scale)
local CALLOUT_ROTATION = -4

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
	Owned: boolean, -- the widget's own clone (legacy); false = the UiScreens clone (attach)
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
	StampText: string?, -- (Chat 43)
	Mode: string?, -- (Chat 43) "Ending" | "Judge" | "Idle"
}

-- (Chat 43) RenderJudge options: the end callout was on screen (the dim stays, its stamp shrinks away).
export type RenderOptions = {
	FromEnding: boolean?,
	CalloutAlpha: number?, -- the callout stamp leaving (ResultsTimeline.calloutOut)
	CalloutScale: number?,
}

export type AttachOptions = {
	TeamColor: (teamId: number) -> Color3,
}

type StampLook = { Mode: string, Text: string, Color: Color3, Position: UDim2, Rotation: number }

export type JudgeScreen = {
	Start: (self: JudgeScreen, data: JudgeModel.JudgeData, now: number) -> (),
	Prepare: (self: JudgeScreen, data: JudgeModel.JudgeData) -> (),
	Hide: (self: JudgeScreen) -> (),
	IsActive: (self: JudgeScreen) -> boolean,
	Elapsed: (self: JudgeScreen, now: number) -> number,
	SetFrozenAt: (self: JudgeScreen, t: number?) -> (),
	GetFrame: (self: JudgeScreen) -> JudgeModel.JudgeFrame?,
	Inspect: (self: JudgeScreen) -> Inspection,
	Step: (self: JudgeScreen, frame: FrameInfo) -> (),
	RenderEnding: (self: JudgeScreen, e: number, text: string, color: Color3, frame: { Alpha: number, Scale: number, Backdrop: number }) -> (),
	RenderJudge: (self: JudgeScreen, t: number, sample: JudgeModel.JudgeFrame, options: RenderOptions?) -> (),
	Destroy: (self: JudgeScreen) -> (),
	_ctx: Context?,
	_teamColor: ((teamId: number) -> Color3)?,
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
	_winnerStamp: StampLook?,
	_callout: StampLook?,
	_stampLook: string, -- the look the stamp shows ("" = none yet)
	_mode: string,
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
	-- (wave H, Chat 30) a running server moves StarterGui.UI to ReplicatedStorage.UITemplates at boot
	-- (UiTemplateService); Edit-mode specs still read StarterGui.UI.
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.UiTemplates) or StarterGui:FindFirstChild(TEMPLATE_FOLDER)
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

local function hostOf(ctx: Context?): Instance?
	if ctx == nil then
		return nil
	end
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
		if descendant:IsA("TextLabel") and descendant.Text ~= text then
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

-- The view over a ScreenGui with the template's layout (`owned`: the widget's own clone).
local function buildView(gui: ScreenGui, owned: boolean): View?
	local screen = gui:FindFirstChild("Screen")
	local judging = guiChild(screen, "Judging")
	if judging == nil then
		return nil
	end
	if owned then
		for _, descendant in gui:GetDescendants() do
			if descendant:IsA("BaseScript") then
				descendant:Destroy() -- the template's binder and stroke scaler: this widget does both
			end
		end
		-- (wave H, Chat 30) the digits are drawn by the client port of the template's BigText module
		-- (Client/UI/BigText, same glyphs and layout); the template copy of the module is not needed.
		local module = gui:FindFirstChild("BigText")
		if module ~= nil and module:IsA("ModuleScript") then
			module:Destroy()
		end
	end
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
		Owned = owned,
		BigText = PortedBigText,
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
	if owned then
		-- the UiScreens clone gets its strokes scaled by UiScale (Chat 30)
		for _, descendant in gui:GetDescendants() do
			if descendant:IsA("UIStroke") and type(descendant:GetAttribute("BaseThickness")) == "number" then
				table.insert(view.Strokes, descendant)
			end
		end
	end
	if view.Splash ~= nil then
		(view.Splash :: ImageLabel).Visible = false
	end
	if stamp ~= nil then
		stamp.Visible = false
	end
	return view
end

local function build(template: ScreenGui, host: Instance?): View?
	local gui = template:Clone()
	gui.Name = GUI_NAME
	gui.Enabled = false
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = Theme.DisplayOrder.Overlay + 1
	local view = buildView(gui, true)
	if view == nil then
		gui:Destroy()
		return nil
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
	if not view.Owned then
		return -- UiScale scales the UiScreens clone's strokes
	end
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

-- (Chat 43) Puts `look` on the stamp (text, ink, spot) when it is not there yet.
local function applyStamp(self: JudgeScreen, view: View, look: StampLook)
	if self._stampLook == look.Mode then
		return
	end
	self._stampLook = look.Mode
	local stamp = view.Stamp
	if stamp ~= nil then
		stamp.Position = look.Position
		stamp.Rotation = look.Rotation
	end
	if view.StampSplat ~= nil then
		(view.StampSplat :: ImageLabel).ImageColor3 = look.Color
	end
	setTexts(view.StampLabel, look.Text)
end

------------------------------------------------------------------------------------------------
-- Object
------------------------------------------------------------------------------------------------

local function newObject(ctx: Context?, template: (() -> ScreenGui?)?): JudgeScreen
	local self: JudgeScreen = {
		Start = JudgeScreenModule.Start,
		Prepare = JudgeScreenModule.Prepare,
		Hide = function(self: JudgeScreen)
			self._data = nil
			self._mode = "Idle"
			local view = self._view
			if view ~= nil and view.Owned then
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
		RenderEnding = JudgeScreenModule.RenderEnding,
		RenderJudge = JudgeScreenModule.RenderJudge,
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
				if view.Owned then
					view.Gui:Destroy()
				end
				self._view = nil
			end
			self._data = nil
		end,
		_ctx = ctx,
		_teamColor = nil,
		_template = template or defaultTemplate,
		_view = nil,
		_warned = false,
		_guard = if ctx ~= nil then guardCopies(hostOf(ctx)) else nil,
		_data = nil,
		_startedAt = 0,
		_frozenAt = nil,
		_seed = 1,
		_last = nil,
		_colorA = nil,
		_colorB = nil,
		_stampSide = "Left",
		_splitA = 0.5,
		_winnerStamp = nil,
		_callout = nil,
		_stampLook = "",
		_mode = "Idle",
	}
	return self
end

-- (legacy) `template` returns the authored ScreenGui (default StarterGui.UI.JudgingScreen; specs inject one).
function JudgeScreenModule.new(ctx: Context, template: (() -> ScreenGui?)?): JudgeScreen
	return newObject(ctx, template)
end

--[[
	(Chat 43) Drives an existing ScreenGui with the template's layout — the UiScreens clone of JudgingScreen
	(its scripts stripped, its strokes scaled by UiScale). The host shows / hides it; nil without the
	template's parts.
]]
function JudgeScreenModule.attach(gui: ScreenGui, options: AttachOptions): JudgeScreen?
	local view = buildView(gui, false)
	if view == nil then
		return nil
	end
	local self = newObject(nil, function(): ScreenGui?
		return nil
	end)
	self._teamColor = options.TeamColor
	self._view = view
	return self
end

local function teamColor(self: JudgeScreen, teamId: number): Color3
	local colorOf = self._teamColor
	if colorOf ~= nil then
		return colorOf(teamId)
	end
	local ctx = self._ctx
	if ctx ~= nil then
		return ctx.Directory:TeamColor(teamId)
	end
	return WHITE
end

-- Paints the judge for `data` (sides, names, the winner's stamp) without starting a clock.
function JudgeScreenModule.Prepare(self: JudgeScreen, data: JudgeModel.JudgeData)
	self._data = data
	self._last = nil
	local scoreA = if data.Kind == "Score" then data.ScoreA or 0 else data.FractionA * 1000
	local scoreB = if data.Kind == "Score" then data.ScoreB or 0 else data.FractionB * 7000
	self._seed = math.floor((scoreA * 13 + scoreB) % 9973) + 1
	self._splitA = (JudgeModel.split(data.FractionA, data.FractionB))
	local colorA = teamColor(self, data.TeamA)
	local colorB = teamColor(self, data.TeamB)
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
	local rest = view.StampRest
	local position: UDim2
	local rotation: number
	if self._stampSide == "Right" then
		position = UDim2.new(1 - rest.X.Scale, -rest.X.Offset, rest.Y.Scale, rest.Y.Offset)
		rotation = -view.StampRotation
	elseif self._stampSide == "Center" then
		position = UDim2.new(0.5, 0, rest.Y.Scale, rest.Y.Offset)
		rotation = view.StampRotation * 0.5
	else
		position = rest
		rotation = view.StampRotation
	end
	self._winnerStamp = {
		Mode = "Winner:" .. JudgeModel.stampText(data),
		Text = JudgeModel.stampText(data),
		Color = if data.Winner == "A" then colorA elseif data.Winner == "B" then colorB else DRAW_SPLAT,
		Position = position,
		Rotation = rotation,
	}
	self._stampLook = ""
	applyStamp(self, view, self._winnerStamp :: StampLook)
	table.clear(view.Fades)
end

-- (legacy) Prepare + the widget's own clock from `now`.
function JudgeScreenModule.Start(self: JudgeScreen, data: JudgeModel.JudgeData, now: number)
	-- A freeze set before the start (preview screenshots) is kept on purpose.
	self:Prepare(data)
	self._startedAt = now
	self._mode = "Judge"
end

function JudgeScreenModule.Inspect(self: JudgeScreen): Inspection
	local view = self._view
	local stampText: string? = nil
	if view ~= nil and view.StampLabel ~= nil then
		local label = (view.StampLabel :: GuiObject):FindFirstChildWhichIsA("TextLabel", true)
		stampText = if label ~= nil then label.Text else nil
	end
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
		StampText = stampText,
		Mode = self._mode,
	}
end

--[[
	(Chat 43) The round's end callout at `e` seconds: the world dims, the stamp pops in big at the centre
	with `text` on a splat of `color`; nothing else of the judge shows.
]]
function JudgeScreenModule.RenderEnding(self: JudgeScreen, e: number, text: string, color: Color3, frame: { Alpha: number, Scale: number, Backdrop: number })
	local view = self._view
	self._mode = "Ending"
	if view == nil then
		return
	end
	self._callout = { Mode = "Callout:" .. text .. ":" .. color:ToHex(), Text = text, Color = color, Position = CALLOUT_SPOT, Rotation = CALLOUT_ROTATION }
	fade(view, view.Backdrop, 1 - frame.Backdrop)
	fade(view, view.Title, 1)
	for _, group in view.Groups do
		if group ~= view.Backdrop and group ~= view.Title and group ~= view.Stamp then
			fade(view, group, 1)
		end
	end
	for _, side in { view.Left, view.Right } do
		setNumber(view, side, "", 1, WHITE)
		if side.Marker ~= nil then
			(side.Marker :: GuiObject).Visible = false
		end
		if side.Fill ~= nil then
			(side.Fill :: GuiObject).Visible = false
		end
	end
	if view.Splash ~= nil then
		(view.Splash :: ImageLabel).Visible = false
	end
	local stamp = view.Stamp
	if stamp ~= nil then
		applyStamp(self, view, self._callout :: StampLook)
		stamp.Visible = frame.Alpha > 0
		if view.StampScale ~= nil then
			view.StampScale.Scale = math.max(0.001, frame.Scale * 1.35)
		end
		fade(view, stamp, 1 - frame.Alpha)
	end
end

-- Draws one judge frame at time `t` (`alpha`: the screen's entrance / exit; `fromEnding`: the dim is up).
local function draw(self: JudgeScreen, view: View, t: number, sample: JudgeModel.JudgeFrame, options: RenderOptions?)
	local data = self._data :: JudgeModel.JudgeData
	local fromEnding = options ~= nil and options.FromEnding == true
	local alpha = if fromEnding then sample.Alpha else math.min(Easing.progress(t, 0, 0.3), sample.Alpha)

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

	-- Fills race in (score) or jostle and settle (turf), then sit on the split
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

	-- The stamp: (Chat 43) the end callout leaving, then the winner's stamp
	local stamp = view.Stamp
	if stamp ~= nil then
		local calloutAlpha = if options ~= nil and options.CalloutAlpha ~= nil then options.CalloutAlpha else 0
		local callout = self._callout
		if sample.ShowStamp and self._winnerStamp ~= nil then
			applyStamp(self, view, self._winnerStamp :: StampLook)
			stamp.Visible = true
			if view.StampScale ~= nil then
				view.StampScale.Scale = math.max(0.001, Easing.lerp(0.2, 1, Easing.outBack(sample.StampPop, 2.2)))
			end
			fade(view, stamp, 1 - alpha * math.clamp(sample.StampPop * 4, 0, 1))
		elseif calloutAlpha > 0 and callout ~= nil then
			applyStamp(self, view, callout)
			stamp.Visible = true
			if view.StampScale ~= nil then
				view.StampScale.Scale = math.max(0.001, 1.35 * (if options ~= nil and options.CalloutScale ~= nil then options.CalloutScale else 1))
			end
			fade(view, stamp, 1 - calloutAlpha)
		else
			stamp.Visible = false
		end
	end

	stepStrokes(view)
end

-- (legacy) The widget's own clock (Start): samples JudgeModel and draws; hides itself at the end.
function JudgeScreenModule.Step(self: JudgeScreen, frame: FrameInfo)
	local data = self._data
	local view = self._view
	if data == nil then
		if view ~= nil and view.Owned and view.Gui.Enabled then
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
	if view.Owned then
		view.Gui.Enabled = true
	end
	draw(self, view, t, sample, nil)
end

--[[
	(Chat 43) One judge frame at `t` on the round-end timeline (MatchHud/RoundEnd samples JudgeModel with
	ResultsTimeline.judgeTiming() and shows / hides the UiScreens clone itself).
]]
function JudgeScreenModule.RenderJudge(self: JudgeScreen, t: number, sample: JudgeModel.JudgeFrame, options: RenderOptions?)
	self._last = sample
	self._mode = "Judge"
	local view = self._view
	if view == nil or self._data == nil then
		return
	end
	draw(self, view, t, sample, options)
end

return JudgeScreenModule
