--!strict
--[[
	MvpWinnerScreen — part 1 of the round-end show: the MVP banner over the MVP shot (reference/match_end/PLAN.md §5,
	CONTRACT.md §7.2). Binds the designer's MVPWinnerScreen (Figma "MVPWinner" 613:631, imported to
	StarterGui.UI.Drafts.MVPWinnerScreen; reference/mvpwinner_export/README.md):

	  Screen.MVP                  the tilted group (-3°, as in Figma)
	    Splash.Art                the orange jelly splash (one picture; coloured art, not tinted)
	    Title   "MVP: <name>"     Frame { Shadow, Text }, left-aligned (helper D widened it to the right for real names)
	    Score   "Score: <n>"      Frame { Shadow, Text }, left-aligned (widened for real scores: "Score: 12,450")

	m = seconds since the wipe opened on the MVP shot (MatchHud/RoundEnd's clock); the beats are MatchEndConfig.Mvp:
	  BannerAt   the splash brushes in left to right over BannerIn: a UIGradient transparency front sweeps along the
	             picture in the tilted group's own space, so it follows the stroke (rotated frames can't clip)
	  NameAt     "MVP: <name>" slams in: 1.3 -> 0.92 -> 1 over NamePop (ResultsTimeline.popCurve), and the splash takes
	             the hit (InkSplat.punch on a UIScale)
	  ScoreAt    "Score: 0" counts up to "Score: <n>" over ScoreCount (thousands separators); it punches as it lands
	Reduced motion: fades and the count only (no brush front, slam or punch).
	The two text frames scale by Size, not by a UIScale: UiScale's FitLine sizes a label from its parent's
	AbsoluteSize, which an ancestor UIScale inflates (the text would be drawn s² big, and flip into BigText mid-slam).
	Big screens: a label over 100 px is drawn at TextSize 100 and enlarged by UiScale's "BigText" UIScale (TextScaled
	off), so a long name would run out of its box; such labels get the TextSize that fits their box (fitText).

	The screen shows with no UiScreens transition, so every transparency is written here: each part's authored
	transparencies are captured once at bind time and alpha 0..1 goes on top. Render is pure in time (the same m
	gives the same look; previews freeze at an m). The binder never clones template parts; it adds one UIGradient
	("MvpBrush") and one UIScale ("MvpSeq", on Splash) at bind time.

	API (MatchHud/RoundEnd):
	  MvpWinnerScreen.new(gui) -> MvpWinnerScreen      binds the UiScreens clone; everything hidden
	  :Prepare({ Name, Score, Color? })                Title "MVP: <Name>", Score "Score: <Score>"
	  :Render(m, reduced)                              one frame of the banner
	  :Reset()                                         everything hidden (alpha 0), at rest
	  :Inspect() -> { [string]: any }                  (DevBridge, specs)
	  :Destroy()                                       the authored look back, the added instances removed
	Color: the MVP's ink. The splash is coloured art, so it is only used when Splash.Art has an "InkTint" attribute
	(white art of a later design: painted with ImageColor3).
	Owner: match end build, helper D, 2026-10-09.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local Format = require(script.Parent.Parent.Parent.ViewModels.Format)
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)
local ResultsTimeline = require(script.Parent.Parent.Models.ResultsTimeline)
local Ui = require(script.Parent.Parent.Ui)

export type PrepareInfo = {
	Name: string,
	Score: number,
	Color: Color3?,
}

-- A part's authored transparencies (captured once) and its current alpha (0 hidden .. 1 authored).
type FadeEntry = { Instance: Instance, Property: string, Base: number }
type FadeGroup = { Entries: { FadeEntry }, Alpha: number }

-- A text frame that scales by Size (its authored Size kept) and its labels fitted on big screens.
type Sized = { Frame: GuiObject, Base: UDim2, Scale: number }
type Fit = { Label: TextLabel, Key: string, Size: number }

type Fields = {
	_gui: ScreenGui,
	_root: Instance,
	_group: GuiObject?,
	_splash: GuiObject?,
	_art: ImageLabel?,
	_artColor: Color3,
	_brush: UIGradient?,
	_title: GuiObject?,
	_score: GuiObject?,
	_splashGroup: FadeGroup,
	_titleGroup: FadeGroup,
	_scoreGroup: FadeGroup,
	_splashScale: UIScale?,
	_titleSized: Sized?,
	_scoreSized: Sized?,
	_fits: { Fit },
	_added: { Instance },
	_connections: { RBXScriptConnection },
	_name: string,
	_points: number,
	_color: Color3?,
	_m: number?,
	_reduced: boolean,
	_destroyed: boolean,
}

local MvpWinnerScreen = {}
MvpWinnerScreen.__index = MvpWinnerScreen

export type MvpWinnerScreen = typeof(setmetatable({} :: Fields, MvpWinnerScreen))

local SCALE_NAME = "MvpSeq"
local BRUSH_NAME = "MvpBrush"
local BIG_TEXT = "BigText" -- UiScale's UIScale on a label over 100 px
local MAX_TEXT = 100
local FIT_FAMILY = "FredokaOne" -- TextService:GetTextSize takes an Enum.Font
local BRUSH_SOFT = 0.1 -- the brush front's soft edge, in picture widths
local BRUSH_REACH = 0.5 + BRUSH_SOFT / 2 + 0.01 -- gradient offset that puts the front just off the picture
local TITLE_FROM, TITLE_PEAK = 1.3, 0.92 -- the slam (popCurve)
local TITLE_FADE = 0.06 -- the title is fully opaque this soon after NameAt
local SCORE_FADE = 0.1
local SCORE_PUNCH = 1.12 -- the score's punch as the count lands (InkSplat.punch)
local SPLASH_PUNCH = 1.03 -- the splash taking the title's hit

MvpWinnerScreen.Beats = table.freeze({
	TitleFrom = TITLE_FROM,
	TitlePeak = TITLE_PEAK,
	TitleFade = TITLE_FADE,
	ScoreFade = SCORE_FADE,
})

------------------------------------------------------------------------------------------------
-- Curves (pure)
------------------------------------------------------------------------------------------------

local function progress(t: number, start: number, duration: number): number
	if t ~= t then
		return 0
	end
	if duration <= 0 then
		return if t >= start then 1 else 0
	end
	return math.clamp((t - start) / duration, 0, 1)
end

local function outCubic(u: number): number
	local v = 1 - u
	return 1 - v * v * v
end

-- The score shown at count progress u (0..1) of `points`.
function MvpWinnerScreen.countAt(points: number, u: number): number
	return math.floor(points * outCubic(math.clamp(u, 0, 1)) + 0.5)
end

function MvpWinnerScreen.scoreText(points: number): string
	return "Score: " .. Format.thousands(points)
end

function MvpWinnerScreen.titleText(name: string): string
	return "MVP: " .. name
end

-- The brush gradient's offset at sweep progress u: 0 = nothing shown, 1 = the whole picture.
function MvpWinnerScreen.brushOffset(u: number): number
	return -BRUSH_REACH + 2 * BRUSH_REACH * math.clamp(u, 0, 1)
end

------------------------------------------------------------------------------------------------
-- Fade groups, sizes, big text
------------------------------------------------------------------------------------------------

local function record(group: FadeGroup, instance: Instance, property: string, value: number)
	if value >= 1 then
		return -- invisible as authored: nothing to fade
	end
	table.insert(group.Entries, { Instance = instance, Property = property, Base = value })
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

local function fadeGroup(root: Instance?): FadeGroup
	local group: FadeGroup = { Entries = {}, Alpha = 1 }
	if root ~= nil then
		captureInto(group, root)
		for _, item in root:GetDescendants() do
			captureInto(group, item)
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

local function setScale(scale: UIScale?, value: number)
	if scale ~= nil and scale.Scale ~= value then
		scale.Scale = value
	end
end

local function sized(frame: GuiObject?): Sized?
	return if frame ~= nil then { Frame = frame, Base = frame.Size, Scale = 1 } else nil
end

local function setSized(item: Sized?, value: number)
	if item == nil or item.Scale == value then
		return
	end
	item.Scale = value
	local base = item.Base
	item.Frame.Size = UDim2.new(base.X.Scale * value, base.X.Offset * value, base.Y.Scale * value, base.Y.Offset * value)
end

-- The TextSize that fits a BigText label's text into its box (nil: not a BigText label, or no layout yet).
local function fitSize(fit: Fit): number?
	local label = fit.Label
	if label.TextScaled or label.Parent == nil then
		return nil
	end
	local big = label:FindFirstChild(BIG_TEXT)
	if big == nil or not big:IsA("UIScale") or not string.find(label.FontFace.Family, FIT_FAMILY, 1, true) then
		return nil
	end
	local size = label.AbsoluteSize
	if not (size.X > 0 and size.Y > 0) then
		return nil
	end
	-- the box in TextSize-100 units: UiScale.fitLine makes its unscaled height exactly 100 px (any UIScale above
	-- keeps the ratio)
	local box = MAX_TEXT * size.X / size.Y
	local key = label.Text .. "|" .. math.floor(box + 0.5)
	if fit.Key ~= key then
		fit.Key = key
		local function width(textSize: number): number
			return TextService:GetTextSize(label.Text, textSize, Enum.Font.FredokaOne, Vector2.new(1e5, 1e5)).X
		end
		local full = width(MAX_TEXT)
		local fitted = if full > box then math.max(1, math.floor(MAX_TEXT * box / full)) else MAX_TEXT
		while fitted > 1 and fitted < MAX_TEXT and width(fitted) > box do
			fitted -= 1 -- glyph widths don't scale exactly with the size
		end
		fit.Size = fitted
	end
	return fit.Size
end

local function applyFit(fit: Fit)
	local target = fitSize(fit)
	if target ~= nil and fit.Label.TextSize ~= target then
		fit.Label.TextSize = target
	end
end

------------------------------------------------------------------------------------------------
-- Construction
------------------------------------------------------------------------------------------------

local function brushSequence(): NumberSequence
	local half = BRUSH_SOFT / 2
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5 - half, 0),
		NumberSequenceKeypoint.new(0.5 + half, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
end

function MvpWinnerScreen.new(gui: ScreenGui): MvpWinnerScreen
	local root = gui:FindFirstChild("Screen") or gui
	local group = Ui.gui(root, "MVP")
	local splash = Ui.gui(group, "Splash")
	local art = Ui.image(splash, "Art")
	local title = Ui.gui(group, "Title")
	local score = Ui.gui(group, "Score")
	local added: { Instance } = {}
	local brush: UIGradient? = nil
	if art ~= nil then
		local existing = art:FindFirstChild(BRUSH_NAME)
		if existing ~= nil and existing:IsA("UIGradient") then
			brush = existing
		else
			local made = Instance.new("UIGradient")
			made.Name = BRUSH_NAME
			made.Archivable = false
			made.Rotation = 0 -- left to right in the tilted group's own space
			made.Color = ColorSequence.new(Color3.new(1, 1, 1))
			made.Transparency = brushSequence()
			made.Offset = Vector2.new(MvpWinnerScreen.brushOffset(1), 0)
			made.Parent = art
			brush = made
			table.insert(added, made)
		end
	end
	local splashScale: UIScale? = nil
	if splash ~= nil then
		local had = splash:FindFirstChild(SCALE_NAME)
		splashScale = Ui.scaleOf(splash, SCALE_NAME)
		if had == nil then
			(splashScale :: UIScale).Archivable = false
			table.insert(added, splashScale :: UIScale)
		end
	end
	local fits: { Fit } = {}
	for _, frame in { title, score } :: { GuiObject? } do
		if frame ~= nil then
			for _, child in frame:GetChildren() do
				if child:IsA("TextLabel") then
					table.insert(fits, { Label = child, Key = "", Size = MAX_TEXT })
				end
			end
		end
	end
	local fields: Fields = {
		_gui = gui,
		_root = root,
		_group = group,
		_splash = splash,
		_art = art,
		_artColor = if art ~= nil then art.ImageColor3 else Color3.new(1, 1, 1),
		_brush = brush,
		_title = title,
		_score = score,
		-- captured before anything is hidden: the authored look
		_splashGroup = fadeGroup(splash),
		_titleGroup = fadeGroup(title),
		_scoreGroup = fadeGroup(score),
		_splashScale = splashScale,
		_titleSized = sized(title),
		_scoreSized = sized(score),
		_fits = fits,
		_added = added,
		_connections = {},
		_name = "",
		_points = 0,
		_color = nil,
		_m = nil,
		_reduced = false,
		_destroyed = false,
	}
	local self = setmetatable(fields, MvpWinnerScreen)
	-- UiScale re-fits a FitLine label whenever its parent's size changes (TextSize back to 100): fit it again
	for _, fit in fits do
		table.insert(self._connections, fit.Label:GetPropertyChangedSignal("TextSize"):Connect(function()
			applyFit(fit)
		end))
	end
	self:Reset()
	return self
end

------------------------------------------------------------------------------------------------
-- Content
------------------------------------------------------------------------------------------------

function MvpWinnerScreen.Prepare(self: MvpWinnerScreen, info: PrepareInfo)
	local name = if type(info.Name) == "string" then info.Name else ""
	local points = if type(info.Score) == "number" and info.Score == info.Score then info.Score else 0
	self._name = name
	self._points = math.max(0, math.floor(points + 0.5))
	self._color = info.Color
	Ui.setText(self._title, MvpWinnerScreen.titleText(name))
	Ui.setText(self._score, MvpWinnerScreen.scoreText(self._points))
	local art = self._art
	if art ~= nil then
		local tint = art:GetAttribute("InkTint") == true and info.Color ~= nil
		art.ImageColor3 = if tint then info.Color :: Color3 else self._artColor
	end
	for _, fit in self._fits do
		applyFit(fit)
	end
end

------------------------------------------------------------------------------------------------
-- Frames
------------------------------------------------------------------------------------------------

-- Everything hidden and at rest (the next Render draws from scratch).
function MvpWinnerScreen.Reset(self: MvpWinnerScreen)
	self._m = nil
	setAlpha(self._splashGroup, 0, true)
	setAlpha(self._titleGroup, 0, true)
	setAlpha(self._scoreGroup, 0, true)
	setScale(self._splashScale, 1)
	setSized(self._titleSized, 1)
	setSized(self._scoreSized, 1)
	local brush = self._brush
	if brush ~= nil then
		brush.Offset = Vector2.new(MvpWinnerScreen.brushOffset(0), 0)
	end
end

-- One frame at m (seconds since the wipe opened on the MVP shot).
function MvpWinnerScreen.Render(self: MvpWinnerScreen, m: number, reduced: boolean)
	if self._destroyed then
		return
	end
	local beats = MatchEndConfig.Mvp
	local still = reduced == true
	self._m = m
	self._reduced = still
	-- the splash brushes in left to right (reduced: it fades in)
	local brushU = progress(m, beats.BannerAt, beats.BannerIn)
	local brush = self._brush
	if still then
		setAlpha(self._splashGroup, brushU)
		if brush ~= nil then
			brush.Offset = Vector2.new(MvpWinnerScreen.brushOffset(1), 0)
		end
	else
		setAlpha(self._splashGroup, if m >= beats.BannerAt then 1 else 0)
		if brush ~= nil then
			brush.Offset = Vector2.new(MvpWinnerScreen.brushOffset(outCubic(brushU)), 0)
		end
	end
	-- "MVP: <name>" slams in; the splash takes the hit
	local nameU = progress(m, beats.NameAt, beats.NamePop)
	if still then
		setAlpha(self._titleGroup, nameU)
		setSized(self._titleSized, 1)
		setScale(self._splashScale, 1)
	else
		setAlpha(self._titleGroup, progress(m, beats.NameAt, TITLE_FADE))
		setSized(self._titleSized, if m < beats.NameAt then 1 else ResultsTimeline.popCurve(nameU, TITLE_FROM, TITLE_PEAK))
		local hitAt = beats.NameAt + beats.NamePop * 0.55 -- the slam's lowest point
		setScale(self._splashScale, InkSplat.punch(m - hitAt, SPLASH_PUNCH, false))
	end
	-- "Score: 0" counts up to the score, then punches
	local countU = progress(m, beats.ScoreAt, beats.ScoreCount)
	setAlpha(self._scoreGroup, progress(m, beats.ScoreAt, if still then beats.ScoreCount * 0.5 else SCORE_FADE))
	Ui.setText(self._score, MvpWinnerScreen.scoreText(MvpWinnerScreen.countAt(self._points, countU)))
	setSized(self._scoreSized, InkSplat.punch(m - (beats.ScoreAt + beats.ScoreCount), SCORE_PUNCH, still))
	for _, fit in self._fits do
		applyFit(fit)
	end
end

function MvpWinnerScreen.Inspect(self: MvpWinnerScreen): { [string]: any }
	local brush = self._brush
	return {
		Built = self._group ~= nil and self._title ~= nil and self._score ~= nil,
		Title = Ui.getText(self._title),
		Score = Ui.getText(self._score),
		Name = self._name,
		Points = self._points,
		M = self._m,
		Reduced = self._reduced,
		SplashAlpha = self._splashGroup.Alpha,
		TitleAlpha = self._titleGroup.Alpha,
		ScoreAlpha = self._scoreGroup.Alpha,
		TitleScale = if self._titleSized ~= nil then (self._titleSized :: Sized).Scale else nil,
		ScoreScale = if self._scoreSized ~= nil then (self._scoreSized :: Sized).Scale else nil,
		SplashScale = if self._splashScale ~= nil then (self._splashScale :: UIScale).Scale else nil,
		Brush = if brush ~= nil then brush.Offset.X else nil,
	}
end

-- The authored look back (alpha 1, sizes as authored) and the added instances removed.
function MvpWinnerScreen.Destroy(self: MvpWinnerScreen)
	if self._destroyed then
		return
	end
	self._destroyed = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	setAlpha(self._splashGroup, 1, true)
	setAlpha(self._titleGroup, 1, true)
	setAlpha(self._scoreGroup, 1, true)
	setSized(self._titleSized, 1)
	setSized(self._scoreSized, 1)
	local art = self._art
	if art ~= nil then
		art.ImageColor3 = self._artColor
	end
	for _, item in self._added do
		item:Destroy()
	end
	table.clear(self._added)
end

return MvpWinnerScreen
