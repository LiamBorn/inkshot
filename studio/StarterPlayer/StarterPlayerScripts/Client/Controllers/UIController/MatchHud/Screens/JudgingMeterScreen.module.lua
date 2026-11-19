--!strict
--[[
	JudgingMeterScreen — part 2 of the round-end show, "the bars" (reference/match_end/PLAN.md §6, CONTRACT.md §7.1),
	drawn on the designer's JudgingMeterScreen (Figma "Judging" 645:1653; reference/judging_meter_export/README.md).
	MatchHud/RoundEnd samples ViewModels.JudgeModel on the round-end clock (JudgeModel.sample(j, data, 1,
	ResultsTimeline.judgeTiming())) and hands every frame to Render: this module only draws. Once prepared, the look
	is a pure function of (j, frame): the same j twice draws the same picture (previews freeze at a j).

	The look (j = the judge clock, 0 when its wipe starts to open):
	  * Screen.Backdrop dims the world (MatchEndConfig.Judge.Backdrop) from j 0.
	  * Top.Title.Label "Judging" slams in (InkSplat's Stamp shape) and Dot1-3 bob in turn. On the hit the label
	    becomes frame.StampText ("<TEAM> WINS!" / "IT'S A TIE!"), centred over the bar and slamming in again on
	    frame.StampPop (shrunk to fit a long name; a text box never narrower than its text, so the FitLine labels
	    never wrap); the dots go.
	  * The bar shell (Bar.ArtLeft / ArtRight), the meter, the team pills (LeftTeam / RightTeam: the team's ink,
	    contrasting text from Widgets/JudgeScreen.textOn, data.NameA / NameB) and the numbers rise in with
	    frame.BarIn.
	  * Meter.LeftMeter / RightMeter: each Fill spans its own end of the track to frame.BarA / BarB of the track
	    (the left one grows from the left end; its art is the authored picture turned 180°); the white fill art
	    and the markers are painted with the team inks; each Marker rides its fill's front (it pops in with the
	    bar; the markers are lifted into Meter at bind so both draw above both fills); frame.Jitter shakes the
	    fronts during "??"; when the fills crash (frame.SplashAge) the markers pop and burst and a white splat
	    (Meter.Splash, InkSplat's burst) splashes where they met.
	  * Top.Scores.LeftScore / RightScore: Value = frame.TextA / TextB (shrunk to fit beside the pill; with the
	    unit "%" the number drops its own "%"), Unit = info.Unit under it ("KILLS", "FLAGS", "ROUNDS", "%"); the
	    winner's number punches on the hit; the loser's number, unit, totals and pill dim with frame.Dim.
	  * Screen.Totals (when the template has it and both teams' totals are given): each team's other totals
	    ("9 ASSISTS  ·  21 DEATHS") fade in with the stamp.
	  * frame.Alpha fades everything out (the judge's Resolve / Fade beats).
	The screen shows with no UiScreens transition: every part's authored transparencies are captured once at bind
	and alpha is written on top of them; Reset hides everything. Reduced motion: no slides, pops, turns, bobbing,
	jitter or punch (fades, the race and the counting stay).

	API (CONTRACT.md §7.1):
	  JudgingMeterScreen.new(gui) -> JudgingMeterScreen     binds the UiScreens clone once (never clones parts)
	  :Prepare(data: JudgeModel.JudgeData, info: Info)      inks, names, unit, totals; nothing shows yet
	  :Render(j, frame: JudgeModel.JudgeFrame, reduced)     one frame
	  :Reset()   every part hidden (alpha 0); stops nothing else
	  :Inspect() -> { [string]: any }   (DevBridge, specs)   :Destroy()
	Owner: match end build, helper B (bars), 2026-10-09.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)

local Easing = require(script.Parent.Parent.Parent.ViewModels.Easing)
local JudgeModel = require(script.Parent.Parent.Parent.ViewModels.JudgeModel)
local JudgeScreen = require(script.Parent.Parent.Parent.Widgets.JudgeScreen)
local Ui = require(script.Parent.Parent.Ui)
-- Client/UI (the ink-splat motion kit): Screens -> MatchHud -> UIController -> Controllers -> Client.
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)

type JudgeData = JudgeModel.JudgeData
type JudgeFrame = JudgeModel.JudgeFrame
type Pose = InkSplat.Pose
type Preset = InkSplat.Preset

-- A team's totals for the optional strip (Types.Match ShowcaseTeam carries these fields).
export type Totals = { Kills: number?, Assists: number?, Deaths: number?, Captures: number? }

export type Info = {
	Unit: string?, -- MatchEndConfig.Judge.Units[modeId]; nil = none
	ColorA: Color3, -- left = the viewer's team (data.TeamA)
	ColorB: Color3,
	TotalsA: Totals?,
	TotalsB: Totals?,
}

-- A part's authored transparencies (captured once at bind) and its current alpha (0 hidden .. 1 authored).
type FadeEntry = { Instance: Instance, Property: string, Base: number }
type FadeGroup = { Entries: { FadeEntry }, Alpha: number }

-- A box in the meter's scale (the meter is 1 x 1).
type Box = { Left: number, Width: number, Top: number, Height: number }

type Dot = { Object: GuiObject, Home: UDim2, Bob: UIScale }

type Side = {
	Key: string, -- "Left" | "Right"
	Outer: number, -- the fill's outer end (meter scale)
	Pill: GuiObject?,
	PillLabel: TextLabel?,
	PillHome: UDim2,
	PillGroup: FadeGroup,
	Score: GuiObject?,
	Value: GuiObject?,
	ValueScale: UIScale?, -- fit x punch
	ValueSize: UDim2, -- authored
	ValueWidth: number, -- design px
	ValueHeight: number,
	Unit: GuiObject?,
	NumberGroup: FadeGroup,
	Fill: GuiObject?,
	FillBox: Box, -- the fill's parent in meter scale
	FillY: number, -- the fill's authored centre / height in its parent's scale
	FillH: number,
	Art: ImageLabel?,
	SliceHeight: number?, -- the art's pixel height (Slice art keeps its rounded end at any length)
	FillGroup: FadeGroup,
	Marker: GuiObject?,
	MarkerY: number, -- meter scale
	MarkerPop: UIScale?,
	MarkerGroup: FadeGroup,
	FillHome: { [string]: any }?, -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) authored, put back by Destroy
	MarkerHome: { [string]: any }?,
	Totals: GuiObject?,
	TotalsGroup: FadeGroup,
	Ink: Color3,
	Name: string,
	Text: string, -- the number as drawn
	Share: number, -- the fill as drawn, fraction of the track
	Front: number, -- the fill's front as drawn (meter scale)
}

type Fields = {
	_gui: ScreenGui,
	_designW: number,
	_designH: number,
	_backdrop: GuiObject?,
	_backdropGroup: FadeGroup,
	_label: GuiObject?,
	_labelHome: UDim2,
	_labelSize: UDim2,
	_labelRotation: number,
	_labelPop: UIScale?,
	_labelWidth: number, -- design px
	_labelHeight: number,
	_titleText: string,
	_titleGroup: FadeGroup,
	_dots: { Dot },
	_dotsGroup: FadeGroup,
	_scores: GuiObject?,
	_scoresHome: UDim2,
	_topHeight: number,
	_bar: GuiObject?,
	_barHome: UDim2,
	_barGroup: FadeGroup,
	_meter: GuiObject?,
	_meterHome: UDim2,
	_splash: ImageLabel?,
	_splashY: UDim,
	_splashBurst: UIScale?,
	_splashGroup: FadeGroup,
	_totals: GuiObject?,
	_left: Side,
	_right: Side,
	_trackX0: number,
	_trackX1: number,
	_groups: { FadeGroup },
	_data: JudgeData?,
	_info: Info?,
	_unit: string?,
	_split: number,
	_j: number?,
	_stamped: boolean,
	_destroyed: boolean,
}

local JudgingMeterScreen = {}
JudgingMeterScreen.__index = JudgingMeterScreen

export type JudgingMeterScreen = typeof(setmetatable({} :: Fields, JudgingMeterScreen))

local WHITE = Color3.new(1, 1, 1)
local DIM_NUMBER = Color3.fromRGB(150, 150, 158) -- the loser's number, unit and totals (as Widgets/JudgeScreen)
local DIM_PILL = Color3.fromRGB(70, 66, 82) -- the loser's pill blends toward this
local DIM_PILL_AMOUNT = 0.6
local DIM_FADE = 0.25 -- the loser's number also loses this much opacity
local FONT = Enum.Font.FredokaOne

local TITLE_IN, TITLE_TIME = 0.2, 0.35 -- "Judging" slams in (j)
local MARKER_IN, MARKER_TIME = 0.5, 0.3 -- the markers pop in with the bar (j)
local SLIDE = 0.04 -- the bar group rises this fraction of the screen's height as it enters
local JITTER = 0.008 -- track fraction the fronts jostle during "??" (as Widgets/JudgeScreen)
local BOB_RATE = 1.6 -- dot bobs per second (each dot a third of a bob after the previous one)
local BOB_LIFT = 0.08 -- of the title's height
local BOB_GROW = 0.3
local BURST_TIME, BURST_GROW = 0.12, 0.35 -- the markers burst as the fills meet
local SPLASH_TIME = 0.55 -- the white splat where the fills met (InkSplat.burst, played over this)
local PUNCH_TIME, PUNCH_PEAK = 0.35, 1.15 -- the winner's number on the hit (InkSplat.punch)
local TOTALS_FROM = 0.4 -- of frame.StampPop: the totals fade in over the rest of the stamp's pop
local NUMBER_MAX_WIDTH = 340 -- design px a number may take (the pill is beside it)
local TITLE_MAX_WIDTH = 1500 -- design px the stamp may take
local MIN_FILL = 0.002 -- of the meter: a shorter fill hides (it sits under its marker anyway)
local WIDEN_MARGIN = 1.06 -- a text box is at least this much wider than its text (no wrapping)
local SCALE_NAME = "JudgeMeter" -- the UIScales this module adds at bind
local RUNTIME = "JudgeMeterRuntime" -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) on those scales (Destroy removes them)

local PRESET_STAMP: Preset = InkSplat.Presets.Stamp
local PRESET_DOT: Preset = InkSplat.Presets.Dot

local STAT_WORDS: { [string]: { string } } = {
	Kills = { "KILL", "KILLS" },
	Assists = { "ASSIST", "ASSISTS" },
	Captures = { "FLAG", "FLAGS" },
	Deaths = { "DEATH", "DEATHS" },
}
local STAT_ORDER = { "Kills", "Assists", "Captures", "Deaths" }
local UNIT_STAT: { [string]: string } = { KILLS = "Kills", FLAGS = "Captures" } -- the unit's own stat is not repeated
local TOTALS_JOIN = "  ·  "
local TOTALS_COUNT = 2

------------------------------------------------------------------------------------------------
-- Fade groups (the ResultsScreen pattern)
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

local function fadeGroup(roots: { Instance? }, exclude: { Instance }?): FadeGroup
	local group: FadeGroup = { Entries = {}, Alpha = 1 }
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

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function scaleOf(object: Instance?): UIScale?
	if object == nil then
		return nil
	end
	local had = object:FindFirstChild(SCALE_NAME)
	local scale = Ui.scaleOf(object, SCALE_NAME)
	if had == nil then
		scale:SetAttribute(RUNTIME, true)
	end
	return scale
end

local function setScale(scale: UIScale?, value: number)
	if scale == nil then
		return
	end
	local v = if value ~= value then 1 else math.max(0.001, value)
	if math.abs(scale.Scale - v) > 1e-4 then
		scale.Scale = v
	end
end

local function place(object: GuiObject?, home: UDim2, lift: number)
	if object == nil then
		return
	end
	local target = UDim2.new(home.X.Scale, home.X.Offset, home.Y.Scale + lift, home.Y.Offset)
	if object.Position ~= target then
		object.Position = target
	end
end

local function setVisible(object: GuiObject?, visible: boolean)
	if object ~= nil and object.Visible ~= visible then
		object.Visible = visible
	end
end

-- A landing of the ink-splat kit played over u = 0..1 (the judge keeps its own timing; the kit gives the shape).
local function landed(u: number, preset: Preset, reduced: boolean): Pose
	return InkSplat.land(Ui.clamp01(u) * InkSplat.landEnd(preset, reduced), preset, 1, nil, reduced)
end

-- A GuiObject's authored size in design px (the scale sizes down from the design screen).
local function designSize(object: Instance?, designW: number, designH: number): Vector2
	local sx, sy = 1, 1
	local current = object
	while current ~= nil and current:IsA("GuiObject") do
		local gui = current :: GuiObject
		sx *= gui.Size.X.Scale
		sy *= gui.Size.Y.Scale
		current = gui.Parent
	end
	return Vector2.new(sx * designW, sy * designH)
end

-- Text width / text size of FredokaOne (cached): a one-line label of height h draws `text` this * h wide.
local widths: { [string]: number } = {}
local widthCount = 0
local function widthPerHeight(text: string): number
	local known = widths[text]
	if known ~= nil then
		return known
	end
	local ok, size = pcall(function(): Vector2
		return TextService:GetTextSize(text, 100, FONT, Vector2.new(100000, 100000))
	end)
	local ratio = if ok and size.X > 0 then size.X / 100 else 0.62 * (utf8.len(text) or #text)
	if widthCount >= 512 then
		table.clear(widths)
		widthCount = 0
	end
	widths[text] = ratio
	widthCount += 1
	return ratio
end

-- The scale that keeps `text` (drawn `height` design px tall) within `maxWidth` design px.
local function fitFor(text: string, height: number, maxWidth: number): number
	if text == "" or height <= 0 then
		return 1
	end
	local width = widthPerHeight(text) * height
	return if width > maxWidth then maxWidth / width else 1
end

-- Widens a text frame (X only, about its centre) while `text`, drawn `height` design px tall, is wider than the
-- frame's authored `homeWidth` design px: the FitLine labels inside fill the frame, so a long text never wraps
-- (the fit scale then shrinks it to its room). Pure: the authored size otherwise.
local function widen(frame: GuiObject?, homeSize: UDim2, homeWidth: number, text: string, height: number)
	if frame == nil or homeWidth <= 0 then
		return
	end
	local need = if text == "" then 0 else widthPerHeight(text) * height * WIDEN_MARGIN
	local size = homeSize
	if need > homeWidth then
		size = UDim2.new(homeSize.X.Scale * need / homeWidth, homeSize.X.Offset, homeSize.Y.Scale, homeSize.Y.Offset)
	end
	if frame.Size ~= size then
		frame.Size = size
	end
end

-- The box of a meter child (LeftMeter / RightMeter) in the meter's scale; the meter itself is the unit box.
local function boxOf(meter: GuiObject?, parent: Instance?): Box
	if meter == nil or parent == nil or parent == meter or not parent:IsA("GuiObject") then
		return { Left = 0, Width = 1, Top = 0, Height = 1 }
	end
	local p = parent :: GuiObject
	return {
		Left = p.Position.X.Scale - p.AnchorPoint.X * p.Size.X.Scale,
		Width = math.max(p.Size.X.Scale, 1e-6),
		Top = p.Position.Y.Scale - p.AnchorPoint.Y * p.Size.Y.Scale,
		Height = math.max(p.Size.Y.Scale, 1e-6),
	}
end

-- One team's totals line: the stats the unit does not show, at most TOTALS_COUNT ("9 ASSISTS  ·  21 DEATHS").
local function totalsLine(totals: Totals, unit: string?, withFlags: boolean): string
	local skip = if unit ~= nil then UNIT_STAT[unit] else nil
	local parts: { string } = {}
	for _, key in STAT_ORDER do
		if key ~= skip and (key ~= "Captures" or withFlags) then
			local raw = (totals :: any)[key]
			local n = if type(raw) == "number" and raw == raw then math.max(0, math.floor(raw)) else 0
			local words = STAT_WORDS[key]
			table.insert(parts, string.format("%d %s", n, if n == 1 then words[1] else words[2]))
			if #parts >= TOTALS_COUNT then
				break
			end
		end
	end
	return table.concat(parts, TOTALS_JOIN)
end

------------------------------------------------------------------------------------------------
-- Bind
------------------------------------------------------------------------------------------------

local function buildSide(key: string, screen: Instance, top: Instance?, meter: GuiObject?, markerZ: number, designW: number, designH: number): Side
	local pill = Ui.gui(screen, key .. "Team")
	local pillLabel = Ui.textLabel(if pill ~= nil then pill:FindFirstChild("Label") else nil)
	local score = Ui.gui(top, "Scores." .. key .. "Score")
	local value = Ui.gui(score, "Value")
	local unit = Ui.gui(score, "Unit")
	local half = Ui.gui(meter, key .. "Meter")
	local fill = Ui.gui(half, "Fill")
	local art = Ui.image(fill, "Art")
	local marker = Ui.gui(half, "Marker") or Ui.gui(meter, key .. "Marker")
	local totals = Ui.gui(screen, "Totals." .. key .. "Totals")

	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) the fill's and the marker's authored places, put back by
	-- Destroy (this bind re-anchors the fill and lifts the marker into the meter; a later bind reads them again)
	local fillHome = if fill ~= nil then { AnchorPoint = fill.AnchorPoint, Position = fill.Position, Size = fill.Size, Visible = fill.Visible } else nil
	local markerHome = if marker ~= nil
		then { Parent = marker.Parent, Name = marker.Name, AnchorPoint = marker.AnchorPoint, Size = marker.Size, Position = marker.Position, ZIndex = marker.ZIndex, Visible = marker.Visible }
		else nil

	-- the fill: its span along the track (meter scale); the rotation does not change its box
	local fillBox = boxOf(meter, if fill ~= nil then fill.Parent else nil)
	local outer = if key == "Left" then 0 else 1
	local fillY, fillH = 0.5, 0.5
	if fill ~= nil then
		local left = fillBox.Left + (fill.Position.X.Scale - fill.AnchorPoint.X * fill.Size.X.Scale) * fillBox.Width
		local right = left + fill.Size.X.Scale * fillBox.Width
		outer = if key == "Left" then left else right
		fillY = fill.Position.Y.Scale + (0.5 - fill.AnchorPoint.Y) * fill.Size.Y.Scale
		fillH = fill.Size.Y.Scale
		fill.AnchorPoint = Vector2.new(0.5, 0.5)
	end
	local sliceHeight: number? = nil
	if art ~= nil then
		local attribute = art:GetAttribute("SliceHeight")
		sliceHeight = if type(attribute) == "number" and attribute > 0 then attribute else nil
	end

	-- the marker: lifted into the meter (above both fills: each fill would otherwise draw over the other
	-- side's marker), keeping its authored size and height
	local markerY = 0.5
	if marker ~= nil and meter ~= nil then
		if marker.Parent ~= meter then
			local box = boxOf(meter, marker.Parent)
			local cx = box.Left + (marker.Position.X.Scale + (0.5 - marker.AnchorPoint.X) * marker.Size.X.Scale) * box.Width
			local cy = box.Top + (marker.Position.Y.Scale + (0.5 - marker.AnchorPoint.Y) * marker.Size.Y.Scale) * box.Height
			marker.AnchorPoint = Vector2.new(0.5, 0.5)
			marker.Size = UDim2.fromScale(marker.Size.X.Scale * box.Width, marker.Size.Y.Scale * box.Height)
			marker.Position = UDim2.fromScale(cx, cy)
			marker.Name = key .. "Marker"
			marker.Parent = meter
		end
		marker.ZIndex = markerZ
		markerY = marker.Position.Y.Scale + (0.5 - marker.AnchorPoint.Y) * marker.Size.Y.Scale
	end

	return {
		Key = key,
		Outer = outer,
		Pill = pill,
		PillLabel = pillLabel,
		PillHome = if pill ~= nil then pill.Position else UDim2.new(),
		PillGroup = fadeGroup({ pill }),
		Score = score,
		Value = value,
		ValueScale = scaleOf(value),
		ValueSize = if value ~= nil then value.Size else UDim2.new(),
		ValueWidth = if value ~= nil then designSize(value, designW, designH).X else 0,
		ValueHeight = if value ~= nil then designSize(value, designW, designH).Y else 0,
		Unit = unit,
		NumberGroup = fadeGroup({ score }),
		Fill = fill,
		FillBox = fillBox,
		FillY = fillY,
		FillH = fillH,
		Art = art,
		SliceHeight = sliceHeight,
		FillGroup = fadeGroup({ fill }),
		Marker = marker,
		MarkerY = markerY,
		MarkerPop = scaleOf(marker),
		MarkerGroup = fadeGroup({ marker }),
		FillHome = fillHome,
		MarkerHome = markerHome,
		Totals = totals,
		TotalsGroup = fadeGroup({ totals }),
		Ink = WHITE,
		Name = "",
		Text = "",
		Share = 0,
		Front = outer,
	}
end

function JudgingMeterScreen.new(gui: ScreenGui): JudgingMeterScreen
	local screen: Instance = gui:FindFirstChild("Screen") or gui
	local designW = gui:GetAttribute("DesignWidth")
	local designH = gui:GetAttribute("DesignHeight")
	local dw = if type(designW) == "number" and designW > 0 then designW else 1920
	local dh = if type(designH) == "number" and designH > 0 then designH else 1080

	local top = Ui.gui(screen, "Top")
	local title = Ui.gui(top, "Title")
	local label = Ui.gui(title, "Label")
	local dots: { Dot } = {}
	local dotObjects: { Instance? } = {}
	for index = 1, 3 do
		local dot = Ui.gui(title, "Dot" .. index)
		if dot ~= nil then
			table.insert(dots, { Object = dot, Home = dot.Position, Bob = scaleOf(dot) :: UIScale })
			table.insert(dotObjects, dot)
		end
	end
	local scores = Ui.gui(top, "Scores")
	local bar = Ui.gui(screen, "Bar")
	local meter = Ui.gui(screen, "Meter")
	local backdrop = Ui.gui(screen, "Backdrop")
	local splashFound = Ui.find(meter, "Splash")
	local splash: ImageLabel? = if splashFound ~= nil and splashFound:IsA("ImageLabel") then splashFound else nil
	local totals = Ui.gui(screen, "Totals")

	-- the backdrop's look comes from MatchEndConfig.Judge.Backdrop (its base for the fades)
	local judgeConfig = (MatchEndConfig :: any).Judge
	local look = if type(judgeConfig) == "table" then judgeConfig.Backdrop else nil
	if backdrop ~= nil and type(look) == "table" then
		if typeof(look.Color) == "Color3" then
			backdrop.BackgroundColor3 = look.Color
		end
		if type(look.Transparency) == "number" then
			backdrop.BackgroundTransparency = math.clamp(look.Transparency, 0, 1)
		end
	end

	-- the markers draw above both meter halves, the splash above the markers
	local markerZ = 1
	if meter ~= nil then
		for _, child in meter:GetChildren() do
			if child:IsA("GuiObject") and child.Name ~= "Splash" then
				markerZ = math.max(markerZ, child.ZIndex + 1)
			end
		end
	end
	local left = buildSide("Left", screen, top, meter, markerZ, dw, dh)
	local right = buildSide("Right", screen, top, meter, markerZ + 1, dw, dh)
	if splash ~= nil then
		splash.ZIndex = math.max(splash.ZIndex, markerZ + 2)
	end

	local labelSize = designSize(label, dw, dh)
	local fields: Fields = {
		_gui = gui,
		_designW = dw,
		_designH = dh,
		_backdrop = backdrop,
		_backdropGroup = fadeGroup({ backdrop }),
		_label = label,
		_labelHome = if label ~= nil then label.Position else UDim2.new(),
		_labelSize = if label ~= nil then label.Size else UDim2.new(),
		_labelRotation = if label ~= nil then label.Rotation else 0,
		_labelPop = scaleOf(label),
		_labelWidth = labelSize.X,
		_labelHeight = labelSize.Y,
		_titleText = if label ~= nil then Ui.getText(label) else "Judging",
		_titleGroup = fadeGroup({ label }),
		_dots = dots,
		_dotsGroup = fadeGroup(dotObjects),
		_scores = scores,
		_scoresHome = if scores ~= nil then scores.Position else UDim2.new(),
		_topHeight = if top ~= nil and top.Size.Y.Scale > 0 then top.Size.Y.Scale else 1,
		_bar = bar,
		_barHome = if bar ~= nil then bar.Position else UDim2.new(),
		_barGroup = fadeGroup({ bar }),
		_meter = meter,
		_meterHome = if meter ~= nil then meter.Position else UDim2.new(),
		_splash = splash,
		_splashY = if splash ~= nil then splash.Position.Y else UDim.new(0.5, 0),
		_splashBurst = scaleOf(splash),
		_splashGroup = fadeGroup({ splash }),
		_totals = totals,
		_left = left,
		_right = right,
		_trackX0 = left.Outer,
		_trackX1 = right.Outer,
		_groups = {},
		_data = nil,
		_info = nil,
		_unit = nil,
		_split = 0.5,
		_j = nil,
		_stamped = false,
		_destroyed = false,
	}
	if fields._trackX1 - fields._trackX0 < 0.05 then
		fields._trackX0, fields._trackX1 = 0, 1 -- a template without both fills: the whole meter is the track
	end
	fields._groups = {
		fields._backdropGroup,
		fields._titleGroup,
		fields._dotsGroup,
		fields._barGroup,
		fields._splashGroup,
		left.PillGroup,
		right.PillGroup,
		left.NumberGroup,
		right.NumberGroup,
		left.FillGroup,
		right.FillGroup,
		left.MarkerGroup,
		right.MarkerGroup,
		left.TotalsGroup,
		right.TotalsGroup,
	}
	local self = setmetatable(fields, JudgingMeterScreen)
	self:Reset()
	return self
end

------------------------------------------------------------------------------------------------
-- Prepare
------------------------------------------------------------------------------------------------

local function paint(side: Side, ink: Color3, name: string, unit: string?)
	side.Ink = ink
	side.Name = string.upper(name)
	if side.Pill ~= nil then
		(side.Pill :: GuiObject).BackgroundColor3 = ink
	end
	local pillLabel = side.PillLabel
	if pillLabel ~= nil then
		Ui.setText(pillLabel, side.Name)
		pillLabel.TextColor3 = JudgeScreen.textOn(ink)
	end
	if side.Art ~= nil then
		(side.Art :: ImageLabel).ImageColor3 = ink
	end
	local marker = side.Marker
	if marker ~= nil and marker:IsA("ImageLabel") then
		marker.ImageColor3 = ink
	end
	setVisible(side.Unit, unit ~= nil)
	Ui.setText(side.Unit, unit or "")
end

function JudgingMeterScreen.Prepare(self: JudgingMeterScreen, data: JudgeData, info: Info)
	self._data = data
	self._info = info
	local unit = if type(info.Unit) == "string" and info.Unit ~= "" then info.Unit else nil
	self._unit = unit
	self._split = (JudgeModel.split(data.FractionA, data.FractionB))
	paint(self._left, info.ColorA, data.NameA, unit)
	paint(self._right, info.ColorB, data.NameB, unit)
	local totalsA, totalsB = info.TotalsA, info.TotalsB
	local hasTotals = totalsA ~= nil and totalsB ~= nil
	setVisible(self._totals, hasTotals)
	if totalsA ~= nil and totalsB ~= nil then
		local flags = (tonumber(totalsA.Captures) or 0) + (tonumber(totalsB.Captures) or 0) > 0
		Ui.setText(self._left.Totals, totalsLine(totalsA, unit, flags))
		Ui.setText(self._right.Totals, totalsLine(totalsB, unit, flags))
	else
		Ui.setText(self._left.Totals, "")
		Ui.setText(self._right.Totals, "")
	end
	local splash = self._splash
	if splash ~= nil then
		splash.ImageColor3 = WHITE
	end
end

------------------------------------------------------------------------------------------------
-- Render
------------------------------------------------------------------------------------------------

-- The number as drawn: with the unit "%" the number drops its own "%" ("48.2%" -> "48.2" over "%").
function JudgingMeterScreen._numberText(self: JudgingMeterScreen, raw: string): string
	if self._unit == "%" then
		return (string.gsub(raw, "%%$", ""))
	end
	return raw
end

-- A fill from `from` to `to` along the track (meter scale), drawn in its parent's scale.
local function drawFill(side: Side, from: number, to: number)
	local fill = side.Fill
	if fill == nil then
		return
	end
	local length = to - from
	local visible = length > MIN_FILL
	setVisible(fill, visible)
	if not visible then
		return
	end
	local box = side.FillBox
	local position = UDim2.fromScale(((from + to) / 2 - box.Left) / box.Width, side.FillY)
	local size = UDim2.fromScale(length / box.Width, side.FillH)
	if fill.Position ~= position then
		fill.Position = position
	end
	if fill.Size ~= size then
		fill.Size = size
	end
	-- Slice art keeps its rounded end round at any length: its corner pixels follow the drawn height
	local art = side.Art
	local height = side.SliceHeight
	if art ~= nil and height ~= nil and art.ScaleType == Enum.ScaleType.Slice then
		local px = art.AbsoluteSize.Y
		if px > 0 then
			local sliceScale = px / height
			if math.abs(art.SliceScale - sliceScale) > 1e-3 then
				art.SliceScale = sliceScale
			end
		end
	end
end

local function drawNumber(self: JudgingMeterScreen, side: Side, raw: string, dim: number, punch: number, alpha: number)
	local shown = self:_numberText(raw)
	side.Text = shown
	Ui.setText(side.Value, shown)
	widen(side.Value, side.ValueSize, side.ValueWidth, shown, side.ValueHeight)
	setScale(side.ValueScale, fitFor(shown, side.ValueHeight, NUMBER_MAX_WIDTH) * punch)
	local color = WHITE:Lerp(DIM_NUMBER, dim)
	Ui.setTextColor(side.Value, color)
	Ui.setTextColor(side.Unit, color)
	setAlpha(side.NumberGroup, alpha * (1 - DIM_FADE * dim))
end

function JudgingMeterScreen.Render(self: JudgingMeterScreen, j: number, frame: JudgeFrame, reduced: boolean)
	local data = self._data
	if data == nil or self._destroyed then
		self:Reset()
		return
	end
	local t = if j == j then math.max(0, j) else 0
	self._j = t
	local motion = not reduced
	local alpha = Ui.clamp01(frame.Alpha)
	local left, right = self._left, self._right

	-- the dim
	setAlpha(self._backdropGroup, alpha)

	-- the title: "Judging" slams in; on the hit it becomes the stamp, centred over the bar
	local stamped = frame.ShowStamp == true
	self._stamped = stamped
	local titleIn = landed(Easing.progress(t, TITLE_IN, TITLE_TIME), PRESET_STAMP, reduced)
	local pose = if stamped then landed(frame.StampPop, PRESET_STAMP, reduced) else titleIn
	local label = self._label
	if label ~= nil then
		local text = if stamped then frame.StampText else self._titleText
		Ui.setText(label, text)
		widen(label, self._labelSize, self._labelWidth, text, self._labelHeight)
		local home = self._labelHome
		local position = if stamped then UDim2.new(0.5, 0, home.Y.Scale, home.Y.Offset) else home
		if label.Position ~= position then
			label.Position = position
		end
		local rotation = self._labelRotation + (if motion then pose.Rotation else 0)
		if label.Rotation ~= rotation then
			label.Rotation = rotation
		end
		local fit = if stamped then fitFor(text, self._labelHeight, TITLE_MAX_WIDTH) else 1
		setScale(self._labelPop, pose.Scale * fit)
	end
	setAlpha(self._titleGroup, alpha * pose.Alpha)

	-- the dots bob in turn while judging; they go with the stamp
	for index, dot in self._dots do
		local wave = 0
		if motion and not stamped then
			wave = math.max(0, math.sin((t * BOB_RATE - (index - 1) / 3) * 2 * math.pi)) ^ 2
		end
		place(dot.Object, dot.Home, -BOB_LIFT * wave)
		setScale(dot.Bob, 1 + BOB_GROW * wave)
	end
	setAlpha(self._dotsGroup, if stamped then 0 else alpha * titleIn.Alpha * Ui.clamp01(frame.TitleAlpha))

	-- the bar group rises in with frame.BarIn (shell, meter, pills, numbers)
	local barIn = Ui.clamp01(frame.BarIn)
	local barAlpha = alpha * barIn
	local lift = if motion then (1 - barIn) * SLIDE else 0
	place(self._bar, self._barHome, lift)
	place(self._meter, self._meterHome, lift)
	place(left.Pill, left.PillHome, lift)
	place(right.Pill, right.PillHome, lift)
	place(self._scores, self._scoresHome, lift / self._topHeight)
	setAlpha(self._barGroup, barAlpha)

	-- the fills: each from its end of the track to its share, the fronts jostling while hidden
	local x0, x1 = self._trackX0, self._trackX1
	local width = x1 - x0
	local jitterA = if motion then (frame.Jitter or 0) * JITTER * math.sin(t * 53) else 0
	local jitterB = if motion then (frame.Jitter or 0) * JITTER * math.sin(t * 47 + 1.3) else 0
	local shareA = math.clamp(frame.BarA + jitterA, 0, 1)
	local shareB = math.clamp(frame.BarB + jitterB, 0, 1)
	local frontA = x0 + shareA * width
	local frontB = x1 - shareB * width
	left.Share, right.Share = shareA, shareB
	left.Front, right.Front = frontA, frontB
	drawFill(left, x0, frontA)
	drawFill(right, frontB, x1)
	setAlpha(left.FillGroup, barAlpha)
	setAlpha(right.FillGroup, barAlpha)

	-- the markers pop in with the bar, ride the fronts and burst when the fills meet
	local markerIn = landed(Easing.progress(t, MARKER_IN, MARKER_TIME), PRESET_DOT, reduced)
	local age = frame.SplashAge
	local burst = if age >= 0 then Easing.progress(age, 0, BURST_TIME) else 0
	for _, side in { left, right } do
		local marker = side.Marker
		if marker ~= nil then
			setVisible(marker, burst < 1 and barAlpha > 0)
			local position = UDim2.fromScale(side.Front, side.MarkerY)
			if marker.Position ~= position then
				marker.Position = position
			end
			setScale(side.MarkerPop, markerIn.Scale * (1 + (if motion then BURST_GROW * burst else 0)))
		end
		setAlpha(side.MarkerGroup, barAlpha * markerIn.Alpha * (1 - burst))
	end

	-- the splash where they met
	local splash = self._splash
	if splash ~= nil then
		local live = age >= 0 and age < SPLASH_TIME and alpha > 0
		setVisible(splash, live)
		if live then
			local burstPose = InkSplat.burst(age / SPLASH_TIME * InkSplat.burstEnd(), reduced)
			local position = UDim2.new(x0 + self._split * width, 0, self._splashY.Scale, self._splashY.Offset)
			if splash.Position ~= position then
				splash.Position = position
			end
			setScale(self._splashBurst, burstPose.Scale)
			setAlpha(self._splashGroup, alpha * burstPose.Alpha)
		else
			setAlpha(self._splashGroup, 0)
		end
	end

	-- the numbers (the winner's punches on the hit; the loser's dims with its pill)
	local winner = data.Winner
	local dim = Ui.clamp01(frame.Dim)
	local dimA = if winner == "B" then dim else 0
	local dimB = if winner == "A" then dim else 0
	local punch = 1
	if motion and age >= 0 then
		punch = InkSplat.punch(age / PUNCH_TIME * InkSplat.punchEnd(), PUNCH_PEAK, reduced)
	end
	drawNumber(self, left, frame.TextA, dimA, if winner ~= "B" then punch else 1, barAlpha)
	drawNumber(self, right, frame.TextB, dimB, if winner ~= "A" then punch else 1, barAlpha)
	for _, pair in { { left, dimA }, { right, dimB } } :: { { any } } do
		local side: Side = pair[1]
		local amount: number = pair[2]
		local pill = side.Pill
		if pill ~= nil then
			local color = side.Ink:Lerp(DIM_PILL, DIM_PILL_AMOUNT * amount)
			if pill.BackgroundColor3 ~= color then
				pill.BackgroundColor3 = color
			end
		end
		setAlpha(side.PillGroup, barAlpha)
	end

	-- the totals fade in with the stamp
	local totalsIn = if stamped then Ui.clamp01((frame.StampPop - TOTALS_FROM) / (1 - TOTALS_FROM)) else 0
	Ui.setTextColor(left.Totals, WHITE:Lerp(DIM_NUMBER, dimA))
	Ui.setTextColor(right.Totals, WHITE:Lerp(DIM_NUMBER, dimB))
	setAlpha(left.TotalsGroup, alpha * totalsIn * (1 - DIM_FADE * dimA))
	setAlpha(right.TotalsGroup, alpha * totalsIn * (1 - DIM_FADE * dimB))
end

------------------------------------------------------------------------------------------------
-- Reset / Inspect / Destroy
------------------------------------------------------------------------------------------------

function JudgingMeterScreen.Reset(self: JudgingMeterScreen)
	for _, group in self._groups do
		setAlpha(group, 0, true)
	end
	setVisible(self._left.Marker, false)
	setVisible(self._right.Marker, false)
	setVisible(self._splash, false)
	self._j = nil
	self._stamped = false
end

function JudgingMeterScreen.Inspect(self: JudgingMeterScreen): { [string]: any }
	local data = self._data
	local x0, x1 = self._trackX0, self._trackX1
	local function side(s: Side): { [string]: any }
		local fill = s.Fill
		local fillWidth = 0
		if fill ~= nil and fill.Visible then
			fillWidth = fill.Size.X.Scale * s.FillBox.Width / math.max(x1 - x0, 1e-6)
		end
		local marker = s.Marker
		return {
			Name = if s.PillLabel ~= nil then (s.PillLabel :: TextLabel).Text else nil,
			Text = Ui.getText(s.Value),
			Unit = if s.Unit ~= nil and (s.Unit :: GuiObject).Visible then Ui.getText(s.Unit) else nil,
			Totals = if s.Totals ~= nil then Ui.getText(s.Totals) else nil,
			Ink = s.Ink,
			Pill = if s.Pill ~= nil then (s.Pill :: GuiObject).BackgroundColor3 else nil,
			PillText = if s.PillLabel ~= nil then (s.PillLabel :: TextLabel).TextColor3 else nil,
			FillColor = if s.Art ~= nil then (s.Art :: ImageLabel).ImageColor3 else nil,
			Share = s.Share,
			FillWidth = fillWidth, -- the drawn fill, fraction of the track
			Front = s.Front,
			MarkerX = if marker ~= nil then marker.Position.X.Scale else nil,
			MarkerShown = marker ~= nil and marker.Visible and s.MarkerGroup.Alpha > 0,
			NumberAlpha = s.NumberGroup.Alpha,
			NumberColor = if s.Value ~= nil and Ui.textLabel(s.Value) ~= nil then (Ui.textLabel(s.Value) :: TextLabel).TextColor3 else nil,
			NumberScale = if s.ValueScale ~= nil then (s.ValueScale :: UIScale).Scale else nil,
			PillAlpha = s.PillGroup.Alpha,
			TotalsAlpha = s.TotalsGroup.Alpha,
		}
	end
	local label = self._label
	return {
		Prepared = data ~= nil,
		J = self._j,
		Winner = if data ~= nil then data.Winner else nil,
		Title = Ui.getText(label),
		TitleCentered = label ~= nil and math.abs(label.Position.X.Scale - 0.5) < 1e-6,
		TitleScale = if self._labelPop ~= nil then (self._labelPop :: UIScale).Scale else nil,
		Stamped = self._stamped,
		Unit = self._unit,
		Track = { x0, x1 },
		Left = side(self._left),
		Right = side(self._right),
		Splash = self._splash ~= nil and (self._splash :: ImageLabel).Visible and self._splashGroup.Alpha > 0,
		SplashX = if self._splash ~= nil then (self._splash :: ImageLabel).Position.X.Scale else nil,
		Alpha = {
			Backdrop = self._backdropGroup.Alpha,
			Title = self._titleGroup.Alpha,
			Dots = self._dotsGroup.Alpha,
			Bar = self._barGroup.Alpha,
			Splash = self._splashGroup.Alpha,
		},
	}
end

function JudgingMeterScreen.Destroy(self: JudgingMeterScreen)
	self._destroyed = true
	self._data = nil
	self._info = nil
	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) the template as authored again, so a later bind on the
	-- same ScreenGui draws: this bind faded every part out (Reset) and a new bind took those faded values for the
	-- authored ones (nothing left to fade in: it drew nothing); the fills and markers go back to their places and
	-- parents, the moved parts to their homes; the scales this module added go
	for _, group in self._groups do
		setAlpha(group, 1, true)
	end
	local function put(object: Instance?, values: { [string]: any }?)
		if object == nil or values == nil then
			return
		end
		local target: any = object
		if values.Parent ~= nil and target.Parent ~= values.Parent then
			pcall(function()
				target.Parent = values.Parent
			end)
		end
		for property, value in values do
			if property ~= "Parent" then
				pcall(function()
					target[property] = value
				end)
			end
		end
	end
	for _, side in { self._left, self._right } do
		put(side.Fill, side.FillHome)
		put(side.Marker, side.MarkerHome)
		put(side.Pill, { Position = side.PillHome })
		put(side.Value, { Size = side.ValueSize })
	end
	put(self._label, { Position = self._labelHome, Size = self._labelSize, Rotation = self._labelRotation })
	for _, dot in self._dots do
		put(dot.Object, { Position = dot.Home })
	end
	put(self._scores, { Position = self._scoresHome })
	put(self._bar, { Position = self._barHome })
	put(self._meter, { Position = self._meterHome })
	local splash = self._splash
	if splash ~= nil then
		put(splash, { Position = UDim2.new(splash.Position.X, self._splashY) })
	end
	for _, descendant in self._gui:GetDescendants() do
		if descendant.Parent ~= nil and descendant:GetAttribute(RUNTIME) == true then
			descendant:Destroy()
		end
	end
end

return JudgingMeterScreen
