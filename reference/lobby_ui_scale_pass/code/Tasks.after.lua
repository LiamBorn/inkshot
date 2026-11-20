--!strict
--[[
	PassController.Tasks — the TASKS screen's binder (TASKS build, 2026-11-19; reference/tasks_plan/PLAN.md, build/CHANGES.md).
	The new look of the lobby's Missions page: the Figma frame "Teleporting" 2226:2698 (Splatoon UI › NewInkShot), rebuilt by
	the user in Luckiest Guy on 2026-11-18, with every ★ decision of the plan (D1–D28). PassController binds it instead of
	PassController.Missions when PassScreen's gui attribute Version is "Tasks" (one branch in bindMissions); the old binder and
	its template (parked as Drafts.PassScreen_Missions) are the rollback.

	Template (build/code/template_tasks.lua): PassScreen > Missions > Scrim, Board { Fit } > Overlay { Cover } > Squares,
	List > Panel, Clip > Content, EdgeTop, EdgeBottom, ScrollBar, Banner; Detail > Panel, Divider, Body, ActionBtn, Banner;
	Close > CloseBtn; FlyLayer; Templates > Card, Timer, Header, Divider, Fly.

	API (the Missions binder's, so PassController needs no new calls):
	  Tasks.bind(gui, actions) -> Binder
	    actions: Back(), Claim(kind, slot) -> (sent, reason), Reset() -> (sent, reason), Sound(cue), Revealed() -> boolean,
	             ServerNow() -> number, Input()? -> { Touch, TenFoot, Gamepad }, Plus(kind)? (unused: no counters, D14),
	             (2026-11-19, Tasks) Quests() -> QuestsView?, Skip(slot) -> (sent, reason), SkipState() -> (pendingItemId?, lastUse?),
	             Rerolls() -> number
	  :SetData(view, coins, gems, serverNow)  :ClaimResult(result)  :ResetResult(result)  :Shown()  :Hidden()  :Step(dt)
	  :GetDefault() -> GuiObject?  :CycleTab(dir) -> boolean (M14 section jump)  :HandleBack() -> boolean (M12 first)
	  :Press(name) -> boolean ("Close" / "Back", "Refresh", "Action", "Card.<Key>", "Claim.<Key>")  :Hover(name, on)
	  :Select(key) -> boolean  :Focus(kind, slot) (D28: open on that task)  :SetDevice(kind?)  :Inspect()  :Destroy()

	The user's rules it keeps: no ink on this screen (D13); hover keeps the frame's colours (motion only); hidden until usable
	(CLAIM until a task is done, Refresh after today's reset, SKIP TASK with no Quest Reroll left); calm at rest (only the
	countdowns change); the SPAWN wipe opens it (UiScreens, Speed 3), no wipe on close; Reduce Motion ignored game-wide.
	Everything moves on this binder's own clock (Step), so specs see every pose.
	(2026-11-19, the user: "Yes, fix them") Long quest names wrap instead of shrinking: a card name that would shrink below 27 px
	takes two lines (<= 26 px) and its count moves beside the bar (the bar ends 14 px before it); the task card's title takes two
	lines (<= 46 px) below 49 px. Short names keep the frame's layout. (68 of the game's 98 names shrank to 51-97 % on one line.)
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Layout = require(script.TasksLayout)
local Motion = require(script.TasksMotion)

local Tasks = {}
Tasks.Version = "Tasks"
Tasks.RuntimeAttribute = "TasksRuntime"
Tasks.PadAction = "TasksPad"
Tasks.PadPriority = 3101
Tasks.BlurName = "TasksBlur"
Tasks.Stub = false

local ICONS = {
	Coins = "rbxassetid://93848657319439", -- the lobby's coin (Currency.Coins.Icon)
	Gems = "rbxassetid://79625077946047", -- the lobby's gem
	Xp = "rbxassetid://104655338190166", -- the frame's XP book (PASS XP)
}
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local C = Motion.Colors

------------------------------------------------------------------------------------------------
-- Helpers (pure)
------------------------------------------------------------------------------------------------

local function clamp01(x: number): number
	return if x ~= x then 0 elseif x < 0 then 0 elseif x > 1 then 1 else x
end

local function easeIn(style: string, u: number): number
	if style == "Quad" then
		return u * u
	elseif style == "Cubic" then
		return u * u * u
	elseif style == "Back" then
		local c1 = 1.70158
		return (c1 + 1) * u * u * u - c1 * u * u
	elseif style == "Sine" then
		return 1 - math.cos(u * math.pi / 2)
	end
	return u
end

local function ease(style: string, dir: string, u: number): number
	u = clamp01(u)
	if style == "Linear" then
		return u
	elseif dir == "In" then
		return easeIn(style, u)
	elseif dir == "InOut" then
		return if u < 0.5 then easeIn(style, 2 * u) / 2 else 1 - easeIn(style, 2 - 2 * u) / 2
	end
	return 1 - easeIn(style, 1 - u)
end

local function bump(u: number): number
	return math.sin(math.pi * clamp01(u))
end

local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end

local function mix(a: Color3, b: Color3, k: number): Color3
	return a:Lerp(b, clamp01(k))
end

-- one animated number: { From, To, At, Dur, Style, Dir }
type Tw = { From: number, To: number, At: number, Dur: number, Style: string, Dir: string }
type Anim = { V: { [string]: Tw }, Until: number }

local function newAnim(): Anim
	return { V = {}, Until = -math.huge }
end

local function aget(a: Anim, key: string, default: number, t: number): number
	local tw = a.V[key]
	if tw == nil then
		return default
	end
	if t <= tw.At or tw.Dur <= 0 then
		return if t < tw.At then tw.From else tw.To
	end
	local u = (t - tw.At) / tw.Dur
	if u >= 1 then
		return tw.To
	end
	return tw.From + (tw.To - tw.From) * ease(tw.Style, tw.Dir, u)
end

local function aset(a: Anim, key: string, value: number)
	a.V[key] = { From = value, To = value, At = -math.huge, Dur = 0, Style = "Linear", Dir = "Out" }
end

-- spec = { time, style, direction, delay? }; from = the current value unless given
local function ato(a: Anim, key: string, target: number, spec: { any }, t: number, delay: number?, from: number?)
	local start = if from ~= nil then from else aget(a, key, target, t)
	local at = t + ((spec[4] :: number?) or 0) + (delay or 0)
	local dur = spec[1] :: number
	a.V[key] = { From = start, To = target, At = at, Dur = dur, Style = spec[2] :: string, Dir = spec[3] :: string }
	a.Until = math.max(a.Until, at + dur)
end

local function busy(a: Anim, t: number): boolean
	return t <= a.Until + 0.05
end

local function wake(a: Anim, t: number, length: number)
	a.Until = math.max(a.Until, t + length)
end

local function setp(inst: Instance?, prop: string, value: any)
	if inst ~= nil and (inst :: any)[prop] ~= value then
		(inst :: any)[prop] = value
	end
end

-- a fade set: every transparency under some parts, from its authored value (1 - (1 - base) * alpha)
type FadeEntry = { Inst: Instance, Prop: string, Base: number }
local function fadeSet(roots: { Instance? }, skip: { [Instance]: boolean }?): { FadeEntry }
	local out: { FadeEntry } = {}
	local function add(inst: Instance)
		if skip ~= nil and skip[inst] then
			return
		end
		if inst:IsA("GuiObject") then
			table.insert(out, { Inst = inst, Prop = "BackgroundTransparency", Base = inst.BackgroundTransparency })
		end
		if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
			table.insert(out, { Inst = inst, Prop = "ImageTransparency", Base = (inst :: any).ImageTransparency })
		end
		if inst:IsA("TextLabel") or inst:IsA("TextButton") then
			table.insert(out, { Inst = inst, Prop = "TextTransparency", Base = (inst :: any).TextTransparency })
		end
		if inst:IsA("UIStroke") then
			table.insert(out, { Inst = inst, Prop = "Transparency", Base = inst.Transparency })
		end
	end
	for _, root in roots do
		if root ~= nil then
			add(root)
			for _, d in root:GetDescendants() do
				add(d)
			end
		end
	end
	return out
end

local function applyFade(set: { FadeEntry }, alpha: number)
	local a = clamp01(alpha)
	for _, e in set do
		local v = if e.Base >= 0.999 then 1 else 1 - (1 - e.Base) * a
		if (e.Inst :: any)[e.Prop] ~= v then
			(e.Inst :: any)[e.Prop] = v
		end
	end
end

local function whole(n: any): number
	return if type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge then math.floor(n) else 0
end

------------------------------------------------------------------------------------------------
-- Lazy modules (pcall-guarded: a missing one never stops the screen)
------------------------------------------------------------------------------------------------

local modules: { [string]: any } = {}
local looked: { [string]: boolean } = {}
local function lazy(key: string, find: () -> Instance?): any
	if looked[key] then
		return modules[key]
	end
	looked[key] = true
	local ok, inst = pcall(find)
	if ok and inst ~= nil and inst:IsA("ModuleScript") then
		local loaded, result = pcall(require, inst)
		if loaded then
			modules[key] = result
		end
	end
	return modules[key]
end

local function uiModule(name: string): any
	return lazy("UI." .. name, function(): Instance?
		-- script = Client.Controllers.PassController.Tasks; Client.UI holds UiFx / CardShine
		local client = script.Parent and script.Parent.Parent and script.Parent.Parent.Parent
		local ui = if client ~= nil then client:FindFirstChild("UI") else nil
		return if ui ~= nil then ui:FindFirstChild(name) else nil
	end)
end

local function configModule(name: string): any
	return lazy("Config." .. name, function(): Instance?
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local config = if shared ~= nil then shared:FindFirstChild("Config") else nil
		return if config ~= nil then config:FindFirstChild(name) else nil
	end)
end

-- the names / icons / XP the rows need (Shared configs; specs can pass their own as actions.Config)
local function liveConfig(): any
	local missions = configModule("MissionsConfig")
	local consumables = configModule("ConsumableConfig")
	local crates = configModule("CrateConfig")
	local titles = configModule("TitleConfig")
	return {
		Xp = if missions ~= nil and type(missions.Xp) == "table" then missions.Xp else { Daily = 50, Special = 100 },
		QuestRewards = if consumables ~= nil then consumables.QuestRewards else nil,
		Items = if consumables ~= nil then consumables.Items else nil,
		Crates = if crates ~= nil then (crates.ById or crates.Crates) else nil,
		Titles = if titles ~= nil then titles.ById else nil,
	}
end

-- UiScreens binds every button of a live screen (UiFx.BindAll), the templates' too: a clone carries their UiFx parts
-- (UiFxScale, UiFxHitArea, rings, shines, drips). Drop them before wiring (UiFx makes its own for the clone).
local function stripFx(root: Instance)
	for _, d in root:GetDescendants() do
		if string.sub(d.Name, 1, 4) == "UiFx" then
			d:Destroy()
		end
	end
end

-- outlines follow the drawn scale of their group (a UIScale leaves UIStroke alone); TASKS marks its own "TasksStroke"
local function scaleStrokes(root: Instance, k: number)
	for _, d in root:GetDescendants() do
		if d:IsA("UIStroke") then
			local base = d:GetAttribute("TasksStroke")
			if type(base) == "number" then
				local v = math.max(0.75, base * k)
				if math.abs(d.Thickness - v) > 0.01 then
					d.Thickness = v
				end
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- Records
------------------------------------------------------------------------------------------------

type Row = Layout.Row
type Card = {
	Key: string,
	Row: Row,
	Item: Layout.Item,
	Frame: Frame,
	Pose: UIScale,
	Hit: ImageButton,
	P: { [string]: any },
	A: Anim,
	Top: number,
	Over: boolean,
	Focus: boolean,
	Shown: { [string]: any }, -- what is drawn (state, text, progress) to diff new data against
	SwapAt: number?, -- a fold's middle (M6 / M7): the new task goes in
	-- (2026-11-19) long names: the name's lines, the count's size / reference size / grow shift, a shorter bar beside the count
	Lines: number?, CountFs: number?, CountRef: number?, CountShift: number?, Bar: { [string]: number }?,
}
type Plain = { Key: string, Kind: string, Item: Layout.Item, Frame: Frame, A: Anim, Fade: { FadeEntry }, Top: number, P: { [string]: any } }

local Binder = {}
Binder.__index = Binder

------------------------------------------------------------------------------------------------
-- Bind
------------------------------------------------------------------------------------------------

local function need(root: Instance, path: string): Instance
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	assert(node ~= nil, "Tasks: the template has no " .. path)
	return node :: Instance
end

function Tasks.bind(gui: ScreenGui, actions: { [string]: any }): any
	local root = need(gui, "Missions") :: Frame
	local board = need(root, "Board") :: Frame
	local self = setmetatable({}, Binder) :: any
	self.Gui = gui
	-- (2026-11-20, lobby UI scale pass T1) the bound copy lays out inside a phone's safe area (notch, home bar) like
	-- every other lobby screen; the template keeps ScreenInsets None (switch: this module's SafeInsets attribute)
	if script:GetAttribute("SafeInsets") == true and gui:IsA("ScreenGui") then
		gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	end
	self.Root = root
	self.Board = board
	self.Actions = actions or {}
	self._t = 0
	self._conns = {} :: { RBXScriptConnection }
	self._made = {} :: { Instance }
	self._sounds = {} :: { string }
	self._notes = {} :: { string }
	self._shown = false
	self._phase = "rest" -- rest | waiting | opening | open | closing
	self._view = nil
	self._quests = nil
	self._rerolls = 0
	self._cfg = nil
	self._rows = {} :: { Row }
	self._list = nil
	self._cards = {} :: { [string]: Card }
	self._cardOrder = {} :: { Card }
	self._plain = {} :: { [string]: Plain }
	self._sel = nil :: string?
	self._scroll = 0
	self._scrollA = newAnim()
	self._device = nil :: string?
	self._override = nil :: string?
	self._place = nil
	self._pending = { Claim = nil :: any, Reset = nil :: any, Skip = nil :: any }
	self._sure = { Refresh = -math.huge, Action = -math.huge }
	self._flies = {} :: { any }
	self._focusAsk = nil :: any
	self._pollAt = 0
	self._lastUse = nil
	self._P = {} :: { [string]: any }
	local P = self._P
	P.Scrim = need(root, "Scrim")
	P.Fit = need(board, "Fit")
	P.Overlay = need(board, "Overlay")
	P.Cover = need(board, "Overlay.Cover")
	P.Squares = need(board, "Overlay.Squares")
	P.List = need(board, "List")
	P.Panel = need(board, "List.Panel")
	P.Clip = need(board, "List.Clip")
	P.Content = need(board, "List.Clip.Content")
	P.EdgeTop = need(board, "List.EdgeTop")
	P.EdgeBottom = need(board, "List.EdgeBottom")
	P.ScrollBar = need(board, "List.ScrollBar")
	P.Banner = need(board, "List.Banner")
	P.Stripes = need(board, "List.Banner.StripesClip.Stripes")
	P.Title = need(board, "List.Banner.Title")
	P.Detail = need(board, "Detail")
	P.DPanel = need(board, "Detail.Panel")
	P.DDivider = need(board, "Detail.Divider")
	P.DBody = need(board, "Detail.Body")
	P.DTitle = need(board, "Detail.Body.Title")
	P.DTitleShadow = board.Detail.Body:FindFirstChild("TitleShadow")
	P.DPays = need(board, "Detail.Body.Pays")
	P.DCount = need(board, "Detail.Body.Count")
	P.DBar = need(board, "Detail.Body.Bar")
	P.DFillClip = need(board, "Detail.Body.Bar.FillClip")
	P.DFill = need(board, "Detail.Body.Bar.FillClip.Fill")
	P.DCap = need(board, "Detail.Body.Bar.Cap")
	P.Action = need(board, "Detail.ActionBtn")
	P.ActionLook = need(board, "Detail.ActionBtn.Look")
	P.ActionLabel = need(board, "Detail.ActionBtn.Look.Label")
	P.ActionSure = need(board, "Detail.ActionBtn.Look.Sure")
	P.DBanner = need(board, "Detail.Banner")
	P.DStripes = need(board, "Detail.Banner.StripesClip.Stripes")
	P.DKind = need(board, "Detail.Banner.Kind")
	P.DKindShadow = board.Detail.Banner:FindFirstChild("KindShadow")
	P.DTime = need(board, "Detail.Banner.Time")
	P.DTimeShadow = board.Detail.Banner:FindFirstChild("TimeShadow")
	P.Close = need(board, "Close")
	P.CloseBtn = need(board, "Close.CloseBtn")
	P.CloseLook = need(board, "Close.CloseBtn.Look")
	P.Fly = need(board, "FlyLayer")
	P.Templates = need(board, "Templates")
	P.TCard = need(board, "Templates.Card")
	P.TTimer = need(board, "Templates.Timer")
	P.THeader = need(board, "Templates.Header")
	P.TDivider = need(board, "Templates.Divider")
	P.TFly = need(board, "Templates.Fly")
	;(P.Templates :: GuiObject).Visible = false
	-- the Detail's authored boxes (to slide / lift) and its fade sets
	self._base = {
		DBody = (P.DBody :: GuiObject).Position,
		Stripes = (P.Stripes :: GuiObject).Position,
		DStripes = (P.DStripes :: GuiObject).Position,
		DFill = (P.DFillClip :: GuiObject).Size,
		DCount = (P.DCount :: GuiObject).Position,
	}
	self._fade = {
		ListShell = fadeSet({ P.Panel, P.Banner }),
		DetailShell = fadeSet({ P.DPanel, P.DDivider, P.DBanner }),
		DetailBody = fadeSet({ P.DBody }),
		Action = fadeSet({ P.Action }, { [P.ActionSure] = true }),
		Close = fadeSet({ P.CloseBtn }),
	}
	self._anim = newAnim() -- the screen-wide values (Bg, Overlay, List, Detail, Close, Action, Body ...)
	self._detailKind = nil
	self:_makeRuntime()
	self:_wire()
	self:_layout()
	self:_restAll()
	return self
end

function Binder._mark(self: any, inst: Instance): Instance
	inst:SetAttribute(Tasks.RuntimeAttribute, true)
	table.insert(self._made, inst)
	return inst
end

function Binder._note(self: any, text: string)
	table.insert(self._notes, string.format("%.2f %s", self._t, text))
	if #self._notes > 40 then
		table.remove(self._notes, 1)
	end
end

function Binder._sound(self: any, cue: string)
	table.insert(self._sounds, cue)
	if #self._sounds > 24 then
		table.remove(self._sounds, 1)
	end
	local fn = self.Actions.Sound
	if type(fn) == "function" then
		pcall(fn, cue)
	end
end

------------------------------------------------------------------------------------------------
-- Runtime parts (not in the template): group scales, poses, the blank selection image, glyphs, focus rings, touch areas
------------------------------------------------------------------------------------------------

local function uiScale(parent: Instance, name: string): UIScale
	local s = parent:FindFirstChild(name)
	if s ~= nil and s:IsA("UIScale") then
		return s
	end
	local made = Instance.new("UIScale")
	made.Name = name
	made.Parent = parent
	return made
end

function Binder._makeRuntime(self: any)
	local P = self._P
	for _, g in { "List", "Detail", "Close" } do
		local s = uiScale(P[g], "Place")
		if s:GetAttribute(Tasks.RuntimeAttribute) == nil then
			self:_mark(s)
		end
		P[g .. "Place"] = s
	end
	P.ClosePose = self:_mark(uiScale(P.CloseLook, "Pose"))
	P.ActionPose = self:_mark(uiScale(P.ActionLook, "Pose"))
	P.DBannerPose = self:_mark(uiScale(P.DBanner, "Pose"))
	local blank = Instance.new("Frame")
	blank.Name = "NoSelectionImage"
	blank.BackgroundTransparency = 1
	blank.AnchorPoint = Vector2.new(0.5, 0.5)
	blank.Size = UDim2.fromScale(0, 0)
	self._blank = self:_mark(blank)
	-- pad focus rings (buttons; cards use their white outline)
	local function ring(button: GuiObject): Frame
		local f = Instance.new("Frame")
		f.Name = "FocusRing"
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.new(1, 12, 1, 12)
		f.BackgroundTransparency = 1
		f.ZIndex = 30
		f.Visible = false
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10)
		corner.Parent = f
		local st = Instance.new("UIStroke")
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Color = WHITE
		st.Thickness = 4
		st:SetAttribute("TasksStroke", 4)
		st.Parent = f
		f.Parent = button
		self:_mark(f)
		return f
	end
	P.CloseRing = ring(P.CloseBtn)
	P.ActionRing = ring(P.Action)
	-- pad glyphs (console): B on the X, Y on SKIP TASK, LB / RB on the TASKS banner (X on Refresh: per header)
	self._glyphs = {} :: { GuiObject }
	P.GlyphB = self:_glyph("B", C.GlyphB, P.CloseBtn, UDim2.fromScale(0.08, 0.92), false)
	P.GlyphY = self:_glyph("Y", C.GlyphY, P.Action, UDim2.fromScale(1.04, 0.5), false)
	P.GlyphLB = self:_glyph("LB", C.GlyphLR, P.Banner, UDim2.fromScale(0.83, 0.42), true)
	P.GlyphRB = self:_glyph("RB", C.GlyphLR, P.Banner, UDim2.fromScale(0.905, 0.42), true)
	-- invisible touch areas (>= 44 pt) on the small buttons, shown on touch layouts
	P.ActionTouch = self:_touchArea(P.Action, "Action")
	P.CloseTouch = self:_touchArea(P.CloseBtn, "Close")
end

function Binder._glyph(self: any, text: string, color: Color3, parent: Instance, pos: UDim2, wide: boolean): Frame
	local g = Instance.new("Frame")
	g.Name = "Glyph" .. text
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.Position = pos
	g.Size = if wide then UDim2.fromOffset(52, 38) else UDim2.fromOffset(38, 38)
	g.BackgroundColor3 = color
	g.BorderSizePixel = 0
	g.ZIndex = 40
	g.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = if wide then UDim.new(0, 8) else UDim.new(0.5, 0)
	corner.Parent = g
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.56)
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
	label.TextSize = if wide then 22 else 24
	label.TextColor3 = WHITE
	label.Text = text
	label.ZIndex = 41
	label.Parent = g
	g.Parent = parent
	self:_mark(g)
	table.insert(self._glyphs, g)
	return g
end

function Binder._touchArea(self: any, button: GuiObject, name: string): ImageButton
	local t = Instance.new("ImageButton")
	t.Name = "TouchArea"
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.5)
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Image = ""
	t.ZIndex = 35
	t.Visible = false
	t.Selectable = false
	t.AutoButtonColor = false
	t.Parent = button
	self:_mark(t)
	self:_fxButton(t, function()
		self:_press(name)
	end)
	return t
end

------------------------------------------------------------------------------------------------
-- Buttons and input
------------------------------------------------------------------------------------------------

function Binder._fxButton(self: any, button: GuiButton, onActivate: () -> ())
	local fx = uiModule("UiFx")
	local handle: any = nil
	if fx ~= nil and type(fx.Button) == "function" then
		local ok, made = pcall(fx.Button, button, { HoverScale = 1, PressScale = 1, SelectionRing = false, Sound = false, HoverSound = false, DisabledSound = false, Drips = false })
		handle = if ok then made else nil
	end
	button.SelectionImageObject = self._blank
	button.AutoButtonColor = false
	if handle ~= nil and handle.Activated ~= nil then
		table.insert(self._conns, handle.Activated:Connect(onActivate))
	else
		table.insert(self._conns, button.Activated:Connect(onActivate))
	end
end

function Binder._wire(self: any)
	local P = self._P
	self._btn = { Close = newAnim(), Action = newAnim() }
	self:_fxButton(P.CloseBtn, function()
		self:_press("Close")
	end)
	self:_fxButton(P.Action, function()
		self:_press("Action")
	end)
	for name, b in { Close = P.CloseBtn, Action = P.Action } do
		local button = b :: GuiButton
		table.insert(self._conns, button.MouseEnter:Connect(function()
			if not self:_touching() then
				self:_hoverButton(name, true)
			end
		end))
		table.insert(self._conns, button.MouseLeave:Connect(function()
			self:_hoverButton(name, false)
		end))
		table.insert(self._conns, button.SelectionGained:Connect(function()
			self:_hoverButton(name, true)
			setp(if name == "Close" then P.CloseRing else P.ActionRing, "Visible", true)
		end))
		table.insert(self._conns, button.SelectionLost:Connect(function()
			self:_hoverButton(name, false)
			setp(if name == "Close" then P.CloseRing else P.ActionRing, "Visible", false)
		end))
	end
	-- the wheel over the list (UserInputService: CAS never gets it over an Active button)
	table.insert(self._conns, UserInputService.InputChanged:Connect(function(input: InputObject)
		if not self._shown or self._phase == "closing" then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseWheel and self:_overClip(input.Position) then
			self:_scrollBy(-input.Position.Z * Motion.Scroll.Step)
		elseif self._drag ~= nil and input == self._drag.Input then
			self:_dragMove(input)
		end
	end))
	table.insert(self._conns, (P.Clip :: GuiObject).InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch and self._shown then
			self._drag = { Input = input, Y = input.Position.Y, From = self._scroll, Moved = false }
		end
	end))
	table.insert(self._conns, UserInputService.InputEnded:Connect(function(input: InputObject)
		if self._drag ~= nil and input == self._drag.Input then
			self:_dragEnd()
		end
	end))
	table.insert(self._conns, self.Gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_layout()
	end))
end

function Binder._touching(self: any): boolean
	local device = self._device
	return device == "Phone" or device == "Tablet"
end

function Binder._overClip(self: any, pos: Vector3): boolean
	local clip = self._P.Clip :: GuiObject
	local p, s = clip.AbsolutePosition, clip.AbsoluteSize
	return s.X > 1 and pos.X >= p.X and pos.X <= p.X + s.X and pos.Y >= p.Y and pos.Y <= p.Y + s.Y
end

function Binder._hoverButton(self: any, name: string, on: boolean)
	local a: Anim? = self._btn[name]
	if a == nil and name == "Refresh" then
		local header = self._plain["Header.Daily"]
		a = if header ~= nil then header.A else nil
	end
	if a ~= nil then
		ato(a, "Hover", if on then 1 else 0, Motion.Hover, self._t)
	end
end

------------------------------------------------------------------------------------------------
-- Data
------------------------------------------------------------------------------------------------

function Binder._config(self: any): any
	local given = self.Actions.Config
	if type(given) == "table" then
		return given
	end
	if self._cfg == nil then
		self._cfg = liveConfig()
	end
	return self._cfg
end

function Binder._pollQuests(self: any)
	local fn = self.Actions.Quests
	if type(fn) == "function" then
		local ok, v = pcall(fn)
		if ok and v ~= self._quests then
			self._quests = v
			self._dirtyData = true
		end
	end
	local rf = self.Actions.Rerolls
	if type(rf) == "function" then
		local ok, n = pcall(rf)
		if ok and type(n) == "number" and n ~= self._rerolls then
			self._rerolls = n
			self._dirtyData = true
		end
	end
end

function Binder.SetData(self: any, view: any, _coins: number?, _gems: number?, _serverNow: number?)
	if view ~= self._view then
		self._view = view
		self._dirtyData = true
	end
	self:_pollQuests()
	if self._dirtyData then
		self:_refresh()
	end
end

function Binder._serverNow(self: any): number
	local fn = self.Actions.ServerNow
	if type(fn) == "function" then
		local ok, v = pcall(fn)
		if ok and type(v) == "number" then
			return v
		end
	end
	return os.time()
end

-- the rows from the views (+ the plan's switches: WeeklyCards, PassSection)
function Binder._buildRows(self: any): { Row }
	local rows = Layout.rows(self._view, self._quests, self:_config())
	local out: { Row } = {}
	local weekly = 0
	for _, r in rows do
		if r.Section == "Weekly" then
			weekly += 1
			if weekly <= Motion.WeeklyCards then
				table.insert(out, r)
			end
		elseif r.Section == "Track" then
			if Motion.PassSection then
				table.insert(out, r)
			end
		else
			table.insert(out, r)
		end
	end
	return out
end

-- rebuild / update the list after new data
function Binder._refresh(self: any)
	self._dirtyData = false
	self._foldStagger = 0 -- M6: the redrawn dailies fold 40 ms apart
	local rows = self:_buildRows()
	local list = Layout.list(rows)
	local keys = {}
	for _, it in list.Items do
		table.insert(keys, it.Key)
	end
	local sig = table.concat(keys, "|")
	if sig ~= self._sig then
		self._sig = sig
		self:_rebuildItems(list)
	else
		self._list = list
		for _, it in list.Items do
			if it.Kind == "Card" and it.Row ~= nil then
				local c = self._cards[it.Key]
				if c ~= nil then
					self:_updateCard(c, it.Row :: Row)
				end
			end
		end
	end
	self._rows = rows
	-- the selection survives a refresh; else the first weekly (D3), else the first card
	if self._sel == nil or self._cards[self._sel] == nil then
		local first = self._cardOrder[1]
		self:_setSel(if first ~= nil then first.Key else nil, false)
	else
		self:_fillDetail(false)
	end
	self:_refreshButtons()
	self:_relink()
	self:_layoutList()
end

------------------------------------------------------------------------------------------------
-- The list's items (cloned from Templates; Content holds them in board px)
------------------------------------------------------------------------------------------------

function Binder._rebuildItems(self: any, list: any)
	local P = self._P
	local keep: { [string]: boolean } = {}
	for _, it in list.Items do
		keep[it.Key] = true
	end
	for key, c in self._cards do
		if not keep[key] then
			c.Frame:Destroy()
			self._cards[key] = nil
		end
	end
	for key, p in self._plain do
		if not keep[key] then
			p.Frame:Destroy()
			self._plain[key] = nil
		end
	end
	self._list = list
	self._cardOrder = {}
	for _, it in list.Items do
		if it.Kind == "Card" then
			local c = self._cards[it.Key]
			if c == nil then
				c = self:_newCard(it)
				self._cards[it.Key] = c
			else
				c.Item = it
				c.Top = it.Top
			end
			self:_updateCard(c, it.Row :: Row)
			table.insert(self._cardOrder, c)
		else
			local p = self._plain[it.Key]
			if p == nil then
				p = self:_newPlain(it)
				self._plain[it.Key] = p
			else
				p.Item = it
				p.Top = it.Top
			end
		end
	end
	-- Content: tall enough for the list (board px)
	local h = math.max(Layout.Clip.Bottom, list.EndY + 200)
	self._contentH = h
	;(P.Content :: GuiObject).Size = UDim2.fromOffset(1920, h)
	self:_placeContent()
	scaleStrokes(P.Content, self:_drawnScale("List"))
	if self._place ~= nil then
		for _, c in self._cardOrder do
			if c.P.ClaimTouch ~= nil then
				c.P.ClaimTouch.Visible = self._place.Touch
			end
		end
		local header = self._plain["Header.Daily"]
		if header ~= nil and header.P.Touch ~= nil then
			header.P.Touch.Visible = self._place.Touch
		end
		for _, g in self._glyphs do
			g.Visible = self._place.Glyphs
		end
		self:_touchSizes()
	end
end

-- a card row's box in Content (board px) from its frame top
local function cardBox(top: number): (number, number, number, number)
	local b = Layout.CardBox
	return b.X, top + b.DY, b.W, b.H
end

function Binder._newCard(self: any, it: any): Card
	local P = self._P
	local frame = (P.TCard :: Frame):Clone()
	stripFx(frame)
	frame.Name = "Card_" .. it.Key
	frame.Visible = true
	local x, y, w, h = cardBox(it.Top)
	frame.Size = UDim2.fromOffset(w, h)
	frame.Position = UDim2.fromOffset(x + w / 2, y + h / 2)
	frame.Parent = P.Content
	self:_mark(frame)
	local pose = uiScale(frame, "Pose")
	local q: { [string]: any } = {}
	for _, name in { "Base", "HoverLook", "PickedLook", "Body", "Icon", "Ring", "RingNum", "Task", "Count", "Track", "FillClip", "Cap", "ClaimBtn", "Done", "Shine", "Amount1", "Amount2", "Tile1", "Tile2" } do
		q[name] = frame:FindFirstChild(name)
	end
	q.Fill = q.FillClip and q.FillClip:FindFirstChild("Fill")
	q.FillGrad = q.Fill and q.Fill:FindFirstChildOfClass("UIGradient")
	q.RingStroke = q.Ring and q.Ring:FindFirstChildOfClass("UIStroke")
	q.DoneWord = q.Done and q.Done:FindFirstChild("Word")
	q.DoneCheck = q.Done and q.Done:FindFirstChild("Check")
	q.ClaimLook = q.ClaimBtn and q.ClaimBtn:FindFirstChild("Look")
	q.ClaimLabel = q.ClaimLook and q.ClaimLook:FindFirstChild("Label")
	q.ClaimPose = if q.ClaimLook ~= nil then uiScale(q.ClaimLook, "Pose") else nil
	q.DonePose = if q.Done ~= nil then uiScale(q.Done, "Pose") else nil
	q.Tiles = {}
	for j = 1, 2 do
		local tile = q["Tile" .. j]
		q.Tiles[j] = {
			Tile = tile, Grad = tile and tile:FindFirstChildOfClass("UIGradient"), Icon = tile and tile:FindFirstChild("Icon"),
			Word = tile and tile:FindFirstChild("Word"), Amount = q["Amount" .. j],
			AmountStroke = q["Amount" .. j] and q["Amount" .. j]:FindFirstChildOfClass("UIStroke"),
		}
	end
	-- the texts that grow on touch / console keep their ink top (their authored spots)
	q.CountBase = if q.Count ~= nil then q.Count.Position else nil
	for j = 1, 2 do
		local am = q["Amount" .. j]
		q.Tiles[j].AmountBase = if am ~= nil then am.Position else nil
	end
	-- E5: CardShine's band on the white silhouette
	local shine = uiModule("CardShine")
	if q.Shine ~= nil then
		if shine ~= nil and type(shine.attach) == "function" then
			pcall(shine.attach, q.Shine)
		end
		q.ShineBand = q.Shine:FindFirstChildOfClass("UIGradient")
	end
	-- the hit area: the card frame (select; pad focus)
	local hit = Instance.new("ImageButton")
	hit.Name = "Hit"
	hit.AnchorPoint = Vector2.new(0.5, 0.5)
	local bx, by, bw, bh = 168.22, 0, 732.86, 104.75 -- the frame (Base) relative to the frame top
	hit.Position = UDim2.fromScale((bx + bw / 2 - Layout.CardBox.X) / Layout.CardBox.W, (by + bh / 2 - Layout.CardBox.DY) / Layout.CardBox.H)
	hit.Size = UDim2.fromScale(bw / Layout.CardBox.W, bh / Layout.CardBox.H)
	hit.BackgroundTransparency = 1
	hit.Image = ""
	hit.ZIndex = 9
	hit.Selectable = true
	hit.Parent = frame
	local c: Card = {
		Key = it.Key, Row = it.Row, Item = it, Frame = frame, Pose = pose, Hit = hit, P = q, A = newAnim(), Top = it.Top,
		Over = false, Focus = false, Shown = {},
	}
	self:_fxButton(hit, function()
		self:_press("Card." .. c.Key)
	end)
	if q.ClaimBtn ~= nil then
		(q.ClaimBtn :: GuiButton).Selectable = false
		self:_fxButton(q.ClaimBtn, function()
			self:_press("Claim." .. c.Key)
		end)
		local area = Instance.new("ImageButton")
		area.Name = "TouchArea"
		area.AnchorPoint = Vector2.new(0.5, 0.5)
		area.Position = UDim2.fromScale(0.5, 0.5)
		area.Size = UDim2.fromScale(1, 1)
		area.BackgroundTransparency = 1
		area.Image = ""
		area.ZIndex = 16
		area.Visible = false
		area.Selectable = false
		area.Parent = q.ClaimBtn
		q.ClaimTouch = area
		self:_fxButton(area, function()
			self:_press("Claim." .. c.Key)
		end)
	end
	table.insert(self._conns, hit.MouseEnter:Connect(function()
		if not self:_touching() then
			c.Over = true
			ato(c.A, "Hover", 1, Motion.CardHover, self._t)
		end
	end))
	table.insert(self._conns, hit.MouseLeave:Connect(function()
		c.Over = false
		if not c.Focus then
			ato(c.A, "Hover", 0, Motion.CardHover, self._t)
		end
	end))
	table.insert(self._conns, hit.SelectionGained:Connect(function()
		c.Focus = true
		ato(c.A, "Hover", 1, Motion.CardHover, self._t)
		self:_ensureVisible(c)
	end))
	table.insert(self._conns, hit.SelectionLost:Connect(function()
		c.Focus = false
		if not c.Over then
			ato(c.A, "Hover", 0, Motion.CardHover, self._t)
		end
	end))
	-- rest values
	aset(c.A, "Alpha", 1)
	aset(c.A, "Hover", 0)
	aset(c.A, "Sel", 0)
	aset(c.A, "Fold", 1)
	aset(c.A, "Dx", 0)
	return c
end

function Binder._newPlain(self: any, it: any): Plain
	local P = self._P
	local template = if it.Kind == "Timer" then P.TTimer elseif it.Kind == "Header" then P.THeader else P.TDivider
	local frame = (template :: Frame):Clone()
	stripFx(frame)
	frame.Name = it.Kind .. "_" .. it.Key
	frame.Visible = true
	frame.Parent = P.Content
	self:_mark(frame)
	local q: { [string]: any } = {}
	local p: Plain = { Key = it.Key, Kind = it.Kind, Item = it, Frame = frame, A = newAnim(), Fade = {}, Top = it.Top, P = q }
	if it.Kind == "Timer" then
		q.Time = frame:FindFirstChild("Time")
		q.TimeShadow = frame:FindFirstChild("TimeShadow")
		q.Icon = frame:FindFirstChild("Icon")
		if it.Key == "Timer.Week" and q.Time ~= nil then
			-- the week's timer: "5 DAYS 8 HOURS" at 38 (2408:1832), its stopwatch 1.5 % bigger (2408:1816)
			local b = Layout.TimerBox
			local function rel(x: number, dy: number, w: number, h: number): (UDim2, UDim2)
				return UDim2.fromScale((x + w / 2 - b.X) / b.W, (dy + h / 2 - b.DY) / b.H), UDim2.fromScale(w / b.W, h / b.H)
			end
			local pos, size = rel(264.04, 48.98 - 0.703 * 38, 300, 38)
			for _, lab in { q.Time, q.TimeShadow } do
				if lab ~= nil then
					lab.TextSize = 38
					lab:SetAttribute("BaseTextSize", 38)
					lab.Size = size
					lab.Position = if lab == q.TimeShadow then pos + UDim2.fromScale(0, 2 / b.H) else pos
				end
			end
			local ipos, isize = rel(184.22, -2.0, 68.8, 73.91)
			if q.Icon ~= nil then
				q.Icon.Position = ipos
				q.Icon.Size = isize
			end
		end
	elseif it.Kind == "Header" then
		q.Label = frame:FindFirstChild("Label")
		q.LabelShadow = frame:FindFirstChild("LabelShadow")
		q.Info = frame:FindFirstChild("Info")
		q.InfoShadow = frame:FindFirstChild("InfoShadow")
		q.Refresh = frame:FindFirstChild("RefreshBtn")
		for _, lab in { q.Label, q.LabelShadow } do
			if lab ~= nil then
				lab.Text = it.Label or ""
			end
		end
		q.LabelPose = if q.Label ~= nil then uiScale(q.Label, "Pose") else nil
		if it.Key == "Header.Track" then
			for _, lab in { q.Info, q.InfoShadow } do
				if lab ~= nil then
					lab.Visible = true
				end
			end
		end
		if q.Refresh ~= nil then
			if it.Key == "Header.Daily" then
				q.RefreshLook = q.Refresh:FindFirstChild("Look")
				q.RefreshSure = q.RefreshLook and q.RefreshLook:FindFirstChild("Sure")
				q.RefreshLabel = q.RefreshLook and q.RefreshLook:FindFirstChild("Label")
				q.RefreshStroke = q.RefreshLabel and q.RefreshLabel:FindFirstChildOfClass("UIStroke")
				q.RefreshPose = uiScale(q.RefreshLook, "Pose")
				self:_fxButton(q.Refresh, function()
					self:_press("Refresh")
				end)
				table.insert(self._conns, q.Refresh.MouseEnter:Connect(function()
					if not self:_touching() then
						ato(p.A, "Hover", 1, Motion.Hover, self._t)
					end
				end))
				table.insert(self._conns, q.Refresh.MouseLeave:Connect(function()
					ato(p.A, "Hover", 0, Motion.Hover, self._t)
				end))
				-- pad X glyph + focus ring + touch area
				local glyph = self:_glyph("X", C.GlyphX, q.Refresh, UDim2.fromScale(1.08, 0.5), false)
				q.Glyph = glyph
				q.Touch = self:_touchArea(q.Refresh, "Refresh")
				q.Refresh.Selectable = false
				q.FadeSkip = if q.RefreshSure ~= nil then { [q.RefreshSure] = true } else nil
			else
				q.Refresh:Destroy()
				q.Refresh = nil
			end
		end
	end
	p.Fade = fadeSet({ frame }, q.FadeSkip)
	aset(p.A, "Alpha", 1)
	aset(p.A, "Dx", 0)
	return p
end

-- a card's row data in, with the M8 / M9 transitions when the screen shows
function Binder._updateCard(self: any, c: Card, row: Row)
	local before = c.Shown
	local t = self._t
	local live = self._shown and (self._phase == "open" or self._phase == "opening")
	c.Row = row
	local q = c.P
	local isTier = row.Tier ~= nil
	-- icon: the stopwatch, or the tier number in its ring (PASS rows)
	setp(q.Icon, "Visible", not isTier)
	setp(q.Ring, "Visible", isTier)
	setp(q.RingNum, "Visible", isTier)
	if isTier and q.RingNum ~= nil then
		setp(q.RingNum, "Text", tostring(row.Tier))
	end
	-- tiles: the first two rewards (one takes the right slot)
	local tiles = row.Tiles
	local shownTiles = math.min(#tiles, 2)
	for j = 1, 2 do
		local slot = q.Tiles[j]
		local td = if shownTiles == 1 then (if j == 2 then tiles[1] else nil) else tiles[j]
		local on = td ~= nil
		setp(slot.Tile, "Visible", on)
		setp(slot.Amount, "Visible", on)
		if td ~= nil then
			self:_paintTile(slot, td :: any, j)
		end
	end
	local textChanged = before.Text ~= nil and before.Text ~= row.Text
	local stateBefore = before.State
	local progBefore = before.Progress
	local state = row.State
	local f = math.min(1, row.Progress / math.max(1, row.Target))
	if live and textChanged then
		-- M6 / M7: the card folds (40 ms after the one before), takes its new task at the middle, unfolds, its bar refills
		local stagger = 0
		if row.Kind == "Daily" then
			stagger = (self._foldStagger or 0) * Motion.Fold.Stagger
			self._foldStagger = (self._foldStagger or 0) + 1
		end
		self:_fold(c, stagger)
	elseif not live or stateBefore == nil then
		self:_writeTexts(c)
		self:_restState(c)
	else
		self:_writeTexts(c)
		if progBefore ~= nil and row.Progress > progBefore then
			-- M8: the count pops, the bar fills
			ato(c.A, "CountPop", 1, { Motion.Done.CountPop, "Quad", "Out" }, t, 0, 0)
			ato(c.A, "Prog", f, Motion.Done.Bar, t)
		end
		if stateBefore == "Open" and state == "Done" then
			if row.Kind == "Weekly" then
				-- a weekly quest pays the moment it finishes: COMPLETE, the card greys, what it paid rises (E6)
				ato(c.A, "Dim", 1, Motion.Claim.Grey, t, 0.3)
				ato(c.A, "DoneA", 1, { 0.16, "Quad", "Out", 0.3 }, t)
				ato(c.A, "DoneS", 1, Motion.Claim.Claimed, t, 0.3, 0.6)
				ato(c.A, "Pop", 1, { 0.22, "Quad", "Out", 0.3 }, t, 0, 0)
				self:_payout(c, nil, 0.3)
			else
				-- CLAIM pops up over the bar (the 11-04 Missions rule)
				ato(c.A, "ClaimA", 1, { Motion.Done.ClaimFade, "Quad", "Out", Motion.Done.Claim[4] }, t)
				ato(c.A, "ClaimS", 1, Motion.Done.Claim, t, 0, 0)
				ato(c.A, "Pop", 1, { 0.22, "Quad", "Out", 0.3 }, t, 0, 0)
			end
		elseif stateBefore == "Done" and state == "Claimed" then
			if not before.ClaimAnimated then
				self:_claimedLook(c, 0)
			end
		elseif state ~= stateBefore then
			self:_restState(c)
		end
	end
	c.Shown = { Text = row.Text, State = state, Progress = row.Progress, ClaimAnimated = before.ClaimAnimated == true and state == "Claimed" }
	wake(c.A, t, 0.1)
	if self._sel == c.Key and live then
		self:_fillDetail(false, true)
	end
end

-- a card's state at rest (no motion)
function Binder._restState(self: any, c: Card)
	local row = c.Row
	local state = row.State
	local claimable = state == "Done" and row.Kind ~= "Weekly"
	local finished = state == "Claimed" or (row.Kind == "Weekly" and state == "Done")
	aset(c.A, "ClaimA", if claimable then 1 else 0)
	aset(c.A, "ClaimS", if claimable then 1 else 0)
	aset(c.A, "DoneA", if finished then 1 else 0)
	aset(c.A, "DoneS", 1)
	aset(c.A, "Dim", if finished or state == "Locked" then 1 else 0)
	aset(c.A, "Prog", math.min(1, row.Progress / math.max(1, row.Target)))
	wake(c.A, self._t, 0.05)
end

function Binder._claimedLook(self: any, c: Card, delay: number)
	local t = self._t
	ato(c.A, "ClaimA", 0, { 0.12, "Quad", "In" }, t, delay)
	ato(c.A, "ClaimS", 0.7, { 0.12, "Quad", "In" }, t, delay)
	ato(c.A, "Dim", 1, Motion.Claim.Grey, t, delay)
	ato(c.A, "DoneA", 1, { 0.16, "Quad", "Out" }, t, delay + 0.1)
	ato(c.A, "DoneS", 1, Motion.Claim.Claimed, t, delay + 0.1, 0.6)
	c.Shown.ClaimAnimated = true
end

-- (2026-11-19, "Yes, fix them") long names: two lines instead of a deep shrink. Sizes are the frame's px (31 / 58 = the
-- one-line sizes); the card's spots are px below its frame top (the card box starts 11.92 above it).
local LONG = {
	CardMinOne = 27, CardTwo = 26, CardTwoMin = 18, CardRoom = 360, CardRight = 664.56, CardInkTop = 15.2,
	BarLeft = 301.62, BarTop = 64.83, BarH = 20.26, BarW = 312.08, BarGap = 14, BarMinW = 160, ClaimDrop = 3.5,
	TitleMinOne = 49, TitleTwo = 46, TitleTwoMin = 32, TitleRoom = 513, TitleRoomTwo = 495, TitleInkMid = 732, BodyTop = 639.76, BodyH = 339.23,
}
local function textBounds(s: string, size: number, room: number): Vector2
	local ok, b = pcall(function(): Vector2
		return game:GetService("TextService"):GetTextSize(s, size, Enum.Font.LuckiestGuy, Vector2.new(room, 10000))
	end)
	return if ok then b else Vector2.zero
end
-- the two lines with the narrowest longer line (no lone last word): "line 1\nline 2" and that width
local function balance(s: string, size: number): (string, number)
	local words = string.split(s, " ")
	if #words < 2 then
		return s, textBounds(s, size, 100000).X
	end
	local best, bestW = s, math.huge
	for i = 1, #words - 1 do
		local a = table.concat(words, " ", 1, i)
		local b = table.concat(words, " ", i + 1)
		local m = math.max(textBounds(a, size, 100000).X, textBounds(b, size, 100000).X)
		if m < bestW then
			best, bestW = a .. "\n" .. b, m
		end
	end
	return best, bestW
end
-- one line at `size` (shrunk down to minOne), else two balanced lines at the largest size <= two (>= twoMin) that fits;
-- returns the lines, the size and the text to show (roomTwo: the two lines' room, default room)
local function lineFit(s: string, size: number, room: number, minOne: number, two: number, twoMin: number, roomTwo: number?): (number, number, string)
	local w = textBounds(s, size, 100000).X
	if w <= room then
		return 1, size, s
	end
	local one = math.floor(size * room / w)
	if one >= minOne then
		return 1, one, s
	end
	local fs = two
	local text, m = balance(s, fs)
	while fs > twoMin and m > (roomTwo or room) - 2 do
		fs -= 1
		text, m = balance(s, fs)
	end
	return 2, fs, text
end

-- the card's name: one line on the frame's spot, or two (long names) from the body's top; then the count's spot
function Binder._taskLayout(self: any, c: Card)
	local q = c.P
	local task = q.Task :: TextLabel?
	if task == nil then
		c.Lines = 1
		self:_countLayout(c)
		return
	end
	if q.TaskHome == nil then
		q.TaskHome = { Position = task.Position, Size = task.Size }
	end
	local lines, fs, text = lineFit(tostring(c.Row.Text or ""), 31, LONG.CardRoom, LONG.CardMinOne, LONG.CardTwo, LONG.CardTwoMin)
	c.Lines = lines
	setp(task, "Text", text)
	setp(task, "TextSize", fs)
	setp(task, "TextWrapped", lines == 2)
	if lines == 2 then
		local H = Layout.CardBox.H
		local top = LONG.CardInkTop + 11.92 + 0.008 * fs -- the box top that puts the caps' ink top at CardInkTop
		setp(task, "Size", UDim2.fromScale(q.TaskHome.Size.X.Scale, 2 * fs / H))
		setp(task, "Position", UDim2.fromScale(q.TaskHome.Position.X.Scale, (top + fs) / H))
	else
		setp(task, "Size", q.TaskHome.Size)
		setp(task, "Position", q.TaskHome.Position)
	end
	self:_countLayout(c)
end

-- the count: above the bar (the frame's spot; a grown count keeps its ink top) or, on a two-line card, beside the bar
-- (right-aligned at the name's right edge, its ink centred on the bar, the bar ending BarGap before it)
function Binder._countLayout(self: any, c: Card)
	local q = c.P
	local count = q.Count :: TextLabel?
	if count == nil then
		return
	end
	if q.CountHome == nil then
		q.CountHome = { Position = q.CountBase or count.Position, Size = count.Size }
		q.TrackHome = if q.Track ~= nil then { Position = q.Track.Position, Size = q.Track.Size } else nil
	end
	local base = 22 * (if self._place ~= nil then self._place.Count else 1)
	local H, W, X = Layout.CardBox.H, Layout.CardBox.W, Layout.CardBox.X
	if c.Lines == 2 then
		local fs = base
		local w = textBounds(count.Text, fs, 100000).X
		local maxW = LONG.CardRight - LONG.BarGap - (LONG.BarLeft + LONG.BarMinW)
		if w > maxW then
			fs = math.max(14, math.floor(fs * maxW / w))
			w = textBounds(count.Text, fs, 100000).X
		end
		c.CountFs, c.CountRef, c.CountShift = fs, fs, 0.1525 -- a pop keeps the ink centre
		local boxW = 300
		local mid = LONG.BarTop + LONG.BarH / 2 + 11.92 + 0.1525 * fs
		setp(count, "TextXAlignment", Enum.TextXAlignment.Right)
		setp(count, "Size", UDim2.fromScale(boxW / W, fs / H))
		q.CountBase = UDim2.fromScale((LONG.CardRight - boxW / 2 - X) / W, mid / H)
		local trackW = math.clamp(LONG.CardRight - w - LONG.BarGap - LONG.BarLeft, LONG.BarMinW, LONG.BarW) -- never longer than the frame's bar
		local bar = Layout.CardBar
		c.Bar = { Left = bar.Left, Full = trackW - (LONG.BarW - bar.Full), Min = bar.Min, Slant = bar.Slant, ClipLeft = bar.ClipLeft }
		if q.Track ~= nil and q.TrackHome ~= nil then
			setp(q.Track, "Size", UDim2.fromScale(trackW / W, q.TrackHome.Size.Y.Scale))
			setp(q.Track, "Position", UDim2.fromScale((LONG.BarLeft + trackW / 2 - X) / W, q.TrackHome.Position.Y.Scale))
		end
	else
		c.CountFs, c.CountRef, c.CountShift = base, 22, 0.508 -- a grown count keeps its ink top
		c.Bar = nil
		setp(count, "TextXAlignment", Enum.TextXAlignment.Left)
		setp(count, "Size", q.CountHome.Size)
		q.CountBase = q.CountHome.Position
		if q.Track ~= nil and q.TrackHome ~= nil then
			setp(q.Track, "Size", q.TrackHome.Size)
			setp(q.Track, "Position", q.TrackHome.Position)
		end
	end
	-- CLAIM pops up over the bar: on a two-line card it sits ClaimDrop lower, clear of the second line
	local claim = q.ClaimBtn :: GuiObject?
	if claim ~= nil then
		if q.ClaimHome == nil then
			q.ClaimHome = claim.Position
		end
		setp(claim, "Position", if c.Lines == 2 then q.ClaimHome + UDim2.fromScale(0, LONG.ClaimDrop / H) else q.ClaimHome)
	end
	local cs = math.floor(c.CountFs + 0.5)
	setp(count, "TextSize", cs)
	setp(count, "Position", q.CountBase + UDim2.fromScale(0, c.CountShift * (cs - c.CountRef) / H))
end

-- the task card's title: one line (58 px, shrunk down to 49) or two (<= 46 px), the two lines' ink centred on the zone
-- between the banner and the divider
function Binder._titleLayout(self: any, s: string)
	local P = self._P
	local lab = P.DTitle :: TextLabel?
	if lab == nil then
		return
	end
	if P.DTitleHome == nil then
		P.DTitleHome = { Position = lab.Position, Size = lab.Size }
		P.DTitleShadowHome = if P.DTitleShadow ~= nil then { Position = P.DTitleShadow.Position, Size = P.DTitleShadow.Size } else nil
	end
	local lines, fs, text = lineFit(s, 58, LONG.TitleRoom, LONG.TitleMinOne, LONG.TitleTwo, LONG.TitleTwoMin, LONG.TitleRoomTwo)
	self._titleLines, self._titleSize = lines, fs
	local shadow = P.DTitleShadow :: TextLabel?
	for _, l in { lab, shadow } do
		if l ~= nil then
			setp(l, "Text", text)
			setp(l, "TextSize", fs)
			setp(l, "TextWrapped", lines == 2)
		end
	end
	local size, pos = P.DTitleHome.Size, P.DTitleHome.Position
	if lines == 2 then
		size = UDim2.fromScale(P.DTitleHome.Size.X.Scale, 2 * fs / LONG.BodyH)
		-- two lines centre on the panel (like the divider, bar and button); one line keeps the frame's spot (20 px left)
		pos = UDim2.fromScale(0.5, (LONG.TitleInkMid + 0.1525 * fs - LONG.BodyTop) / LONG.BodyH)
	end
	setp(lab, "Size", size)
	setp(lab, "Position", pos)
	if shadow ~= nil and P.DTitleShadowHome ~= nil then
		setp(shadow, "Size", size)
		setp(shadow, "Position", pos + (P.DTitleShadowHome.Position - P.DTitleHome.Position))
	end
end

function Binder._writeTexts(self: any, c: Card)
	local q, row = c.P, c.Row
	if q.Count ~= nil then
		setp(q.Count, "Text", row.CountText or Layout.count(row.Progress, row.Target))
	end
	self:_taskLayout(c) -- (2026-11-19) the name on one line or two; the count above the bar or beside it
	if q.DoneWord ~= nil then
		setp(q.DoneWord, "Text", if row.Kind == "Weekly" then "COMPLETE" else "CLAIMED")
	end
end

-- a long task shrinks to fit its room (TextSize = the frame's size, never bigger)
function Binder._fitText(self: any, label: TextLabel, size: number, room: number)
	local fs = size
	local ok, bounds = pcall(function(): Vector2
		return game:GetService("TextService"):GetTextSize(label.Text, size, Enum.Font.LuckiestGuy, Vector2.new(10000, 1000))
	end)
	if ok and bounds.X > room then
		fs = math.max(10, math.floor(size * room / bounds.X))
	end
	setp(label, "TextSize", fs)
end

-- a reward tile: its colours, picture and amount (PLAN D6)
function Binder._paintTile(self: any, slot: any, td: any, j: number)
	local colors = Layout.TileColors[td.Kind] or Layout.TileColors.Item
	slot.Colors = { Color3.fromHex(colors[1]), Color3.fromHex(colors[2]) }
	if slot.Grad ~= nil then
		setp(slot.Grad, "Color", ColorSequence.new(slot.Colors[1], slot.Colors[2]))
	end
	local tile = Layout.Tiles[j]
	local icon = slot.Icon :: ImageLabel?
	local image = ""
	local pad = 0.08
	if td.Kind == "Coins" or td.Kind == "Gems" then
		image = ICONS[td.Kind]
		pad = 0.18
	elseif td.Kind == "Xp" then
		image = ICONS.Xp
		pad = 0.06
	elseif td.Kind == "Item" then
		local cfg = self:_config()
		local item = if type(cfg.Items) == "table" then cfg.Items[td.ItemId] else nil
		image = if type(item) == "table" and type(item.Icon) == "string" then item.Icon else ""
	elseif td.Kind == "Crate" then
		local cfg = self:_config()
		local crate = if type(cfg.Crates) == "table" then cfg.Crates[td.ItemId] else nil
		image = if type(crate) == "table" and type(crate.Icon) == "string" then crate.Icon else ""
	end
	if icon ~= nil then
		setp(icon, "Image", image)
		setp(icon, "Visible", image ~= "")
		-- the picture inside its tile (Scale of the tile): coins / gems inset 18 %, items 8 %, a little high (the amount)
		local w, h = tile.W, tile.H
		local px = pad * w
		setp(icon, "Size", UDim2.fromScale((w - 2 * px) / w, (h - 2 * px) / h))
		setp(icon, "Position", UDim2.fromScale(0.5, (0.7 * px + (h - 2 * px) / 2) / h))
	end
	setp(slot.Word, "Visible", td.Kind == "Title")
	if slot.Amount ~= nil then
		local bumpK = if self._place ~= nil then self._place.Amount else 1
		local size = math.floor(25 * bumpK + 0.5)
		setp(slot.Amount, "TextSize", size)
		setp(slot.Amount, "Text", Layout.amount(td.Amount, size))
		if slot.AmountBase ~= nil then
			setp(slot.Amount, "Position", slot.AmountBase + UDim2.fromScale(0, 0.508 * (size - 25) / Layout.CardBox.H))
		end
	end
	slot.Def = td
end

------------------------------------------------------------------------------------------------
-- Selection and the task card (M3)
------------------------------------------------------------------------------------------------

function Binder._card(self: any, key: string?): Card?
	return if key ~= nil then self._cards[key] else nil
end

function Binder._setSel(self: any, key: string?, animate: boolean)
	local t = self._t
	local old = self:_card(self._sel)
	local new = self:_card(key)
	if old == new and old ~= nil then
		return
	end
	if old ~= nil then
		if animate then
			ato(old.A, "Sel", 0, { 0.12, "Quad", "Out" }, t)
		else
			aset(old.A, "Sel", 0)
			wake(old.A, t, 0.05)
		end
	end
	self._sel = key
	if new == nil then
		self:_fillDetail(false)
		return
	end
	if animate then
		ato(new.A, "Sel", 1, Motion.Select.Outline, t, 0, 0)
		ato(new.A, "Pop", 1, { Motion.Select.Pop, "Quad", "Out" }, t, 0, 0)
		if Motion.Shine then
			self:_shine(new, Motion.Select.Shine)
		end
		-- the task card: words out (0.12) and in (0.18 at 0.13), the bar refills, its banner pops when the kind changes
		local a = self._anim
		local prevKind = self._detailKind
		local hadBtn = self._actionKind ~= nil
		ato(a, "BodyA", 0, Motion.Select.WordsOut, t)
		ato(a, "BodyDy", -Motion.Select.WordsRise, Motion.Select.WordsOut, t)
		if hadBtn then
			ato(a, "ActA", 0, { 0.10, "Quad", "In" }, t)
			ato(a, "ActS", 0.8, { 0.10, "Quad", "In" }, t)
		end
		self._swapAt = t + 0.13
		self._swapPrevKind = prevKind
		wake(a, t, 0.8)
	else
		aset(new.A, "Sel", 1)
		wake(new.A, t, 0.05)
		self:_fillDetail(false)
	end
	self:_relink()
end

function Binder._shine(self: any, c: Card, spec: { any })
	ato(c.A, "Shine", 1, spec, self._t, 0, -1)
	wake(c.A, self._t, 0.6)
end

local KIND_TEXT = { Weekly = "WEEKLY", Daily = "DAILY", Special = "SPECIAL", Track = "PASS" }

-- the task card's words, bar and button from the selected row (animate: the bar refills from 0)
function Binder._fillDetail(self: any, animate: boolean, keepBar: boolean?)
	local P = self._P
	local c = self:_card(self._sel)
	local a = self._anim
	local t = self._t
	if c == nil then
		setp(P.DTitle, "Text", "")
		setp(P.DTitleShadow, "Text", "")
		setp(P.DPays, "Text", "")
		setp(P.DCount, "Text", "")
		self._actionKind = nil
		aset(a, "DProg", 0)
		return
	end
	local row = c.Row
	local kind = KIND_TEXT[row.Section] or "WEEKLY"
	self._detailKind = row.Section
	for _, lab in { P.DKind, P.DKindShadow } do
		setp(lab, "Text", kind)
	end
	self:_titleLayout(tostring(row.Text or "")) -- (2026-11-19) the title (and its shadow) on one line or two
	setp(P.DPays, "Text", if row.Section == "Track" then "+" .. row.Text else Layout.pays(row, self:_config()))
	self:_fitText(P.DPays, 29, 513)
	setp(P.DCount, "Text", row.CountText or Layout.count(row.Progress, row.Target))
	local f = if row.NoBar then 0 else math.min(1, row.Progress / math.max(1, row.Target))
	if animate then
		ato(a, "DProg", f, Motion.Select.Bar, t, 0, 0)
	elseif keepBar then
		ato(a, "DProg", f, Motion.Done.Bar, t)
	else
		aset(a, "DProg", f)
	end
	self:_setAction(Layout.actionFor(row, self._rerolls), animate)
	self:_writeDetailTime()
	wake(a, t, 0.1)
end

-- the task card's button: SKIP TASK / CLAIM / hidden (pops in 0.24 Back Out)
function Binder._setAction(self: any, kind: string?, animate: boolean)
	local P = self._P
	local a = self._anim
	local t = self._t
	local was = self._actionKind
	self._actionKind = kind
	if kind == was and not animate then
		self:_relink()
		return
	end
	if kind ~= nil then
		setp(P.ActionLabel, "Text", if kind == "Claim" then "CLAIM" else "SKIP TASK")
	end
	if kind ~= was or animate then
		self._sure.Action = -math.huge
		if kind == nil then
			if animate or self._shown then
				ato(a, "ActA", 0, Motion.Hide, t)
				ato(a, "ActS", 0.8, Motion.Hide, t)
			else
				aset(a, "ActA", 0)
				aset(a, "ActS", 0)
			end
		elseif animate or (self._shown and self._phase == "open") then
			ato(a, "ActA", 1, { 0.12, "Quad", "Out" }, t, 0.04, 0)
			ato(a, "ActS", 1, Motion.Select.Action, t, 0.04, 0.6)
		else
			aset(a, "ActA", 1)
			aset(a, "ActS", 1)
		end
		wake(a, t, 0.5)
	end
	self:_relink()
end

function Binder._writeDetailTime(self: any)
	local P = self._P
	local c = self:_card(self._sel)
	if c == nil then
		return
	end
	local row = c.Row
	local text: string
	if row.Section == "Track" then
		local tiers = 19
		local view = self._view
		if type(view) == "table" and type(view.Track) == "table" then
			tiers = math.max(1, whole(view.Track.Tiers))
		end
		text = string.format("TIER %d/%d", row.Tier or 0, tiers)
	else
		local left = self:_left(if row.Per == "Week" then "Week" else "Day")
		text = Layout.hms(left)
	end
	for _, lab in { P.DTime, P.DTimeShadow } do
		setp(lab, "Text", text)
	end
end

-- seconds to the next reset: "Day" = the dailies (00:00 UTC), "Week" = the weekly quests (Monday 00:00 UTC)
function Binder._left(self: any, which: string): number
	local now = self:_serverNow()
	if which == "Week" then
		local q = self._quests
		local at = if type(q) == "table" then whole(q.ResetsAt) else 0
		return if at > 0 then at - now else 0
	end
	local v = self._view
	local at = if type(v) == "table" then whole(v.ResetsAt) else 0
	return if at > 0 then at - now else 0
end

------------------------------------------------------------------------------------------------
-- Presses
------------------------------------------------------------------------------------------------

function Binder._press(self: any, name: string): boolean
	if not self._shown or self._phase == "closing" or self._phase == "waiting" then
		return false
	end
	local t = self._t
	self:_note("press " .. name)
	if name == "Close" or name == "Back" then
		ato(self._btn.Close, "Press", 1, { Motion.Press.Down, "Quad", "In" }, t, 0, 0)
		wake(self._btn.Close, t, 0.25)
		self:_sound("UiBack")
		self:_beginClose()
		return true
	elseif name == "Refresh" then
		return self:_pressRefresh()
	elseif name == "Action" then
		return self:_pressAction()
	end
	local cardKey = string.match(name, "^Card%.(.+)$")
	if cardKey ~= nil then
		local c = self._cards[cardKey]
		if c == nil or (self._drag ~= nil and self._drag.Moved) or (self._dragEndAt ~= nil and t - self._dragEndAt < 0.2) then
			return false
		end
		ato(c.A, "Press", 1, { 0.06, "Quad", "In" }, t, 0, 0)
		wake(c.A, t, 0.25)
		if self._sel ~= cardKey then
			self:_sound("UiClick")
			self:_setSel(cardKey, true)
		end
		return true
	end
	local claimKey = string.match(name, "^Claim%.(.+)$")
	if claimKey ~= nil then
		local c = self._cards[claimKey]
		if c == nil or c.Row.State ~= "Done" or c.Row.Kind == "Weekly" then
			return false
		end
		return self:_claim(c)
	end
	return false
end

function Binder._claim(self: any, c: Card): boolean
	local t = self._t
	if self._pending.Claim ~= nil then
		return false
	end
	ato(c.A, "ClaimPress", 1, { Motion.Press.Down, "Quad", "In" }, t, 0, 0)
	wake(c.A, t, 0.25)
	local fn = self.Actions.Claim
	local sent, reason = false, "NoAction"
	if type(fn) == "function" then
		local ok, s, r = pcall(fn, c.Row.Kind, c.Row.Slot)
		sent, reason = ok and s == true, if ok then r else tostring(s)
	end
	if not sent then
		self:_deny(c.A, "ClaimShake")
		self:_note("claim refused " .. tostring(reason))
		return false
	end
	self:_sound("UiConfirm")
	self._pending.Claim = { Key = c.Key, Kind = c.Row.Kind, Slot = c.Row.Slot, At = t }
	return true
end

function Binder._deny(self: any, a: Anim, key: string)
	ato(a, key, 1, { Motion.Shake[1], "Linear", "Out" }, self._t, 0, 0)
	self:_sound("UiError")
end

function Binder._pressRefresh(self: any): boolean
	local p = self._plain["Header.Daily"]
	local q = if p ~= nil then p.P else nil
	if q == nil or q.Refresh == nil or not self._refreshOn then
		return false
	end
	local t = self._t
	ato(p.A, "Press", 1, { Motion.Press.Down, "Quad", "In" }, t, 0, 0)
	wake(p.A, t, 0.25)
	if self._pending.Reset ~= nil then
		return false
	end
	if t > self._sure.Refresh then
		-- first press: SURE? for 2 s (E10)
		self._sure.Refresh = t + Motion.SureTime
		ato(p.A, "Sure", 1, Motion.Sure, t)
		setp(q.RefreshLabel, "Text", "SURE?")
		self:_sound("UiClick")
		return true
	end
	self._sure.Refresh = -math.huge
	ato(p.A, "Sure", 0, Motion.Sure, t)
	setp(q.RefreshLabel, "Text", "Refresh")
	local fn = self.Actions.Reset
	local sent, reason = false, "NoAction"
	if type(fn) == "function" then
		local ok, s, r = pcall(fn)
		sent, reason = ok and s == true, if ok then r else tostring(s)
	end
	if not sent then
		self:_deny(p.A, "Shake")
		self:_note("reset refused " .. tostring(reason))
		return false
	end
	self:_sound("UiConfirm")
	self._pending.Reset = { At = t }
	return true
end

function Binder._pressAction(self: any): boolean
	local kind = self._actionKind
	local c = self:_card(self._sel)
	if kind == nil or c == nil then
		return false
	end
	local t = self._t
	ato(self._btn.Action, "Press", 1, { Motion.Press.Down, "Quad", "In" }, t, 0, 0)
	wake(self._btn.Action, t, 0.25)
	if kind == "Claim" then
		return self:_claim(c)
	end
	-- SKIP TASK: SURE? first (2 s), then one Quest Reroll on this quest (M7)
	if self._pending.Skip ~= nil then
		return false
	end
	if t > self._sure.Action then
		self._sure.Action = t + Motion.SureTime
		ato(self._anim, "Sure", 1, Motion.Sure, t)
		setp(self._P.ActionLabel, "Text", "SURE?")
		self:_sound("UiClick")
		return true
	end
	self._sure.Action = -math.huge
	ato(self._anim, "Sure", 0, Motion.Sure, t)
	setp(self._P.ActionLabel, "Text", "SKIP TASK")
	-- the last answer before this one (InventoryController's LastUse), to tell the new one apart
	local baseUse: any = nil
	local stateFn = self.Actions.SkipState
	if type(stateFn) == "function" then
		local okState, _pendingId, last = pcall(stateFn)
		baseUse = if okState then last else nil
	end
	local fn = self.Actions.Skip
	local sent, reason = false, "NoAction"
	if type(fn) == "function" then
		local ok, s, r = pcall(fn, c.Row.Slot)
		sent, reason = ok and s == true, if ok then r else tostring(s)
	end
	if not sent then
		self:_deny(self._btn.Action, "Shake")
		self:_note("skip refused " .. tostring(reason))
		return false
	end
	self:_sound("UiConfirm")
	self._pending.Skip = { Key = c.Key, Slot = c.Row.Slot, At = t, Text = c.Row.Text, Use = baseUse }
	return true
end

------------------------------------------------------------------------------------------------
-- The server's answers
------------------------------------------------------------------------------------------------

function Binder.ClaimResult(self: any, result: any)
	local pending = self._pending.Claim
	if pending == nil or type(result) ~= "table" then
		return
	end
	if result.Kind ~= nil and (result.Kind ~= pending.Kind or whole(result.Slot) ~= pending.Slot) then
		return
	end
	self._pending.Claim = nil
	local c = self._cards[pending.Key]
	if c == nil then
		return
	end
	if result.Ok == true then
		-- M9: what it paid rises from its tiles, CLAIM goes, CLAIMED pops in, the card greys
		self:_payout(c, result, 0.16)
		self:_claimedLook(c, 0.16)
		if self._sel == c.Key then
			self:_setAction(nil, true)
		end
		self:_note("claimed " .. c.Key)
	else
		self:_deny(c.A, "ClaimShake")
		self:_note("claim answer refused " .. tostring(result.Reason))
	end
end

function Binder.ResetResult(self: any, result: any)
	local pending = self._pending.Reset
	if pending == nil or type(result) ~= "table" then
		return
	end
	self._pending.Reset = nil
	local p = self._plain["Header.Daily"]
	if result.Ok == true then
		self._resetFoldUntil = self._t + 3 -- the redrawn dailies fold in, 40 ms apart, when their new view arrives
		self._foldStagger = 0
		self:_note("reset ok")
	elseif p ~= nil then
		self:_deny(p.A, "Shake")
		self:_note("reset refused " .. tostring(result.Reason))
	end
end

-- the Quest Reroll's answer (InventoryController's LastUse, polled)
function Binder._pollSkip(self: any)
	local pending = self._pending.Skip
	local fn = self.Actions.SkipState
	if type(fn) ~= "function" then
		if pending ~= nil and self._t - pending.At > Motion.SendTimeout then
			self._pending.Skip = nil
		end
		return
	end
	if pending == nil then
		return
	end
	local ok, pendingId, lastUse = pcall(fn)
	if not ok then
		return
	end
	if pendingId == nil and lastUse ~= nil and lastUse ~= pending.Use then
		self._lastUse = lastUse
		self._pending.Skip = nil
		if type(lastUse) == "table" and lastUse.Ok == true then
			self._skipFoldUntil = self._t + Motion.SkipWait -- the new quest folds in when its view arrives
			self:_note("skip ok " .. tostring(pending.Slot))
		else
			self:_deny(self._btn.Action, "Shake")
			self:_note("skip refused " .. tostring(type(lastUse) == "table" and lastUse.Reason or "?"))
		end
	elseif self._t - pending.At > Motion.SendTimeout then
		self._pending.Skip = nil
	end
end

------------------------------------------------------------------------------------------------
-- Motions: fold (M6 / M7), payout (E6)
------------------------------------------------------------------------------------------------

function Binder._fold(self: any, c: Card, delay: number)
	local t = self._t
	ato(c.A, "Fold", 0, Motion.Fold.Out, t, delay)
	c.SwapAt = t + delay + Motion.Fold.Out[1] + 0.01
end

-- the fold's middle: the new words in, the bar from 0, then unfold (0.20 Back Out); the shine crosses the selected card
function Binder._foldSwap(self: any, c: Card)
	c.SwapAt = nil
	local t = self._t
	self:_writeTexts(c)
	self:_restState(c)
	local f = math.min(1, c.Row.Progress / math.max(1, c.Row.Target))
	ato(c.A, "Prog", f, Motion.Select.Bar, t, 0.12, 0)
	ato(c.A, "Fold", 1, Motion.Fold.In, t, 0, 0)
	if self._sel == c.Key then
		self:_fillDetail(true)
		if Motion.Shine then
			self:_shine(c, { 0.45, "Cubic", "InOut", 0.12 })
		end
	end
end

-- E6: each reward rises from its tile, 34 px above the last and 0.12 s later; PASS XP last
function Binder._payout(self: any, c: Card, result: any?, delay: number)
	local words: { { Text: string, Color: Color3, Size: number, Icon: string?, Tile: number } } = {}
	local tiles = c.Row.Tiles
	local function tileFor(kind: string): number
		for j, slot in c.P.Tiles do
			if slot.Def ~= nil and slot.Def.Kind == kind and slot.Tile ~= nil and slot.Tile.Visible then
				return j
			end
		end
		return 2
	end
	if type(result) == "table" then
		if whole(result.Coins) > 0 then
			table.insert(words, { Text = "+" .. Layout.comma(result.Coins), Color = C.Coins, Size = 32, Icon = ICONS.Coins, Tile = tileFor("Coins") })
		end
		if whole(result.Gems) > 0 then
			table.insert(words, { Text = "+" .. Layout.comma(result.Gems), Color = C.Gems, Size = 32, Icon = ICONS.Gems, Tile = tileFor("Gems") })
		end
		if type(result.ItemId) == "string" then
			local kind = if c.Row.Tiles[1] ~= nil then c.Row.Tiles[1].Kind else "Item"
			table.insert(words, { Text = "+" .. Layout.itemName(kind, result.ItemId, self:_config()), Color = C.Item, Size = 26, Tile = tileFor(kind) })
		end
		if whole(result.Xp) > 0 then
			table.insert(words, { Text = "+" .. whole(result.Xp) .. " PASS XP", Color = C.Xp, Size = 24, Tile = 2 })
		end
	else
		for j, td in tiles do
			if j > 2 then
				break
			end
			if td.Kind == "Coins" then
				table.insert(words, { Text = "+" .. Layout.comma(td.Amount), Color = C.Coins, Size = 32, Icon = ICONS.Coins, Tile = tileFor("Coins") })
			elseif td.Kind == "Gems" then
				table.insert(words, { Text = "+" .. Layout.comma(td.Amount), Color = C.Gems, Size = 32, Icon = ICONS.Gems, Tile = tileFor("Gems") })
			elseif td.Kind ~= "Xp" then
				table.insert(words, { Text = "+" .. Layout.itemName(td.Kind, td.ItemId, self:_config()), Color = C.Item, Size = 26, Tile = tileFor(td.Kind) })
			end
		end
	end
	for n, w in words do
		self:_fly(c, w, delay + Motion.Claim.Stagger * (n - 1), -Motion.Claim.Gap * (n - 1))
	end
end

function Binder._fly(self: any, c: Card, w: any, delay: number, dy: number)
	local P = self._P
	local tile = Layout.Tiles[w.Tile] or Layout.Tiles[2]
	local x = tile.X + tile.W / 2 - (if w.Icon == nil then 40 else 0)
	local y = c.Top + tile.DY + tile.H / 2 - self._scroll + dy
	local place = self._place
	local g = if place ~= nil then place.List else { X = 960, Y = 540, Scale = 1 }
	local bx = g.X + (x - 960) * g.Scale
	local by = g.Y + (y - 540) * g.Scale
	local f = (P.TFly :: Frame):Clone()
	f.Name = "Fly"
	f.Visible = true
	local word = f:FindFirstChild("Word") :: TextLabel?
	local icon = f:FindFirstChild("Icon") :: ImageLabel?
	if word ~= nil then
		word.Text = w.Text
		word.TextColor3 = w.Color
		word.TextSize = w.Size
	end
	if icon ~= nil then
		icon.Image = w.Icon or ""
		icon.Visible = w.Icon ~= nil
	end
	f.Size = UDim2.fromOffset(420, 40)
	f.Position = UDim2.fromOffset(bx + 210 - 20, by)
	local pose = uiScale(f, "Pose")
	pose.Scale = 0
	f.Parent = P.Fly
	self:_mark(f)
	scaleStrokes(f, (if place ~= nil then place.Fit else 1) * g.Scale) -- drawn at the board's Fit x the list's scale
	local fade = fadeSet({ f })
	applyFade(fade, 0)
	table.insert(self._flies, { Frame = f, Pose = pose, Fade = fade, At = self._t + delay, X = bx + 190, Y = by, S = g.Scale })
end

function Binder._stepFlies(self: any)
	local t = self._t
	local keep = {}
	for _, fl in self._flies do
		local u = (t - fl.At) / Motion.Claim.Rise
		if u >= 1 then
			fl.Frame:Destroy()
		else
			table.insert(keep, fl)
			if u < 0 then
				applyFade(fl.Fade, 0)
			else
				local rise = Motion.Claim.Distance * ease("Cubic", "Out", u)
				fl.Frame.Position = UDim2.fromOffset(fl.X, fl.Y - 20 - rise)
				local pop = ease("Back", "Out", math.min(1, (t - fl.At) / Motion.Claim.PopIn))
				fl.Pose.Scale = fl.S * (0.6 + 0.4 * pop)
				applyFade(fl.Fade, if u < Motion.Claim.FadeFrom then 1 else 1 - (u - Motion.Claim.FadeFrom) / (1 - Motion.Claim.FadeFrom))
			end
		end
	end
	self._flies = keep
end

------------------------------------------------------------------------------------------------
-- Scrolling (M10) and section jumps (M14)
------------------------------------------------------------------------------------------------

function Binder._listBottom(self: any): number
	return if self._place ~= nil then self._place.ListBottom else Layout.Clip.Bottom
end

function Binder._maxScroll(self: any): number
	local list = self._list
	return if list ~= nil then Layout.maxScroll(list, self:_listBottom()) else 0
end

function Binder._scrollTo(self: any, y: number, spec: { any }?)
	local target = math.clamp(y, 0, self:_maxScroll())
	self._scrollTarget = target
	ato(self._scrollA, "Y", target, spec or Motion.Scroll, self._t, 0, self._scroll)
	self._barUntil = self._t + (spec or Motion.Scroll)[1] + Motion.Scroll.BarHold
end

function Binder._scrollBy(self: any, dy: number)
	local from = self._scrollTarget or self._scroll
	self:_scrollTo(from + dy)
end

function Binder._dragMove(self: any, input: InputObject)
	local d = self._drag
	if d == nil then
		return
	end
	local scale = self:_drawnScale("List")
	local dy = (input.Position.Y - d.Y) / math.max(0.05, scale)
	if math.abs(dy) > 10 then
		d.Moved = true
	end
	if d.Moved then
		local max = self:_maxScroll()
		local y = d.From - dy
		if y < 0 then
			y = y * 0.35
		elseif y > max then
			y = max + (y - max) * 0.35
		end
		aset(self._scrollA, "Y", y)
		self._scrollTarget = y
		self._barUntil = self._t + Motion.Scroll.BarHold
	end
end

function Binder._dragEnd(self: any)
	local d = self._drag
	self._drag = nil
	if d ~= nil and d.Moved then
		self._dragEndAt = self._t -- the release that ends a scroll is not a tap
		self:_scrollTo(self._scroll) -- settles inside the list in 0.3 s
	end
end

-- keep a card in view (pad focus)
function Binder._ensureVisible(self: any, c: Card)
	local top, bottom = c.Top - 12, c.Top + 116
	local viewTop = Layout.Clip.Top + self._scroll + 30
	local viewBottom = self:_listBottom() + self._scroll - 30
	if top < viewTop then
		self:_scrollTo(top - Layout.Clip.Top - 30)
	elseif bottom > viewBottom then
		self:_scrollTo(bottom - self:_listBottom() + 30)
	end
end

-- the section whose header the list shows at its top (the scroll + the 36 px gap)
function Binder._sectionAt(self: any): number
	local list = self._list
	if list == nil then
		return 1
	end
	local y = self._scrollTarget or self._scroll
	local best = 1
	for i, name in list.Order do
		local s = Layout.sectionScroll(list, name, self:_listBottom())
		if s ~= nil and s <= y + 1 then
			best = i
		end
	end
	return best
end

function Binder.CycleTab(self: any, dir: number): boolean
	if not self._shown or self._phase == "closing" or self._phase == "waiting" or self._list == nil then
		return false
	end
	local list = self._list
	local i = self:_sectionAt()
	local j = math.clamp(i + (if dir < 0 then -1 else 1), 1, #list.Order)
	local name = list.Order[j]
	local y = if name == "Weekly" then 0 else Layout.sectionScroll(list, name, self:_listBottom())
	if y == nil then
		return false
	end
	local spec = { Motion.Jump[1], Motion.Jump[2], Motion.Jump[3] }
	self:_scrollTo(y, spec)
	local header = self._plain["Header." .. name]
	if header ~= nil then
		ato(header.A, "Pop", 1, { Motion.Jump.PopTime, "Quad", "Out", Motion.Jump[1] * 0.6 }, self._t, 0, 0)
	end
	self:_sound("UiClick")
	self:_note("jump " .. name)
	return true
end

------------------------------------------------------------------------------------------------
-- Open (M1), close (M12)
------------------------------------------------------------------------------------------------

function Binder.Shown(self: any)
	self._shown = true
	self._phase = "waiting"
	self._waitUntil = self._t + Motion.RevealTimeout
	self._closedBack = false
	self:_pollQuests()
	self:_refresh()
	self:_layout()
	-- every open starts at the top (D27), on the first weekly (D3), or on the task asked for (D28)
	local ask = self._focusAsk
	self._focusAsk = nil
	local target: Card? = nil
	if ask ~= nil then
		for _, c in self._cardOrder do
			if c.Row.Kind == ask.Kind and c.Row.Slot == ask.Slot then
				target = c
			end
		end
	end
	local first = self._cardOrder[1]
	self:_setSel(if target ~= nil then target.Key elseif first ~= nil then first.Key else nil, false)
	self._scrollTarget = nil
	aset(self._scrollA, "Y", 0)
	self._scroll = 0
	if target ~= nil then
		local y = math.clamp(target.Top + 52 - (Layout.Clip.Top + self:_listBottom()) / 2, 0, self:_maxScroll())
		aset(self._scrollA, "Y", y)
		self._scroll = y
	end
	self:_placeContent()
	self._sure.Refresh = -math.huge
	self._sure.Action = -math.huge
	self._lastSecond = nil
	self:_writeTimers()
	self:_poseClosed()
	self:_bindPad(true)
	self:_note("shown")
end

-- everything hidden under the wipe, waiting for the reveal
function Binder._poseClosed(self: any)
	local a = self._anim
	for _, k in { "Bg", "Overlay", "ListA", "DetailA", "CloseA", "BodyA", "ActA" } do
		aset(a, k, 0)
	end
	aset(a, "ListDx", 0)
	aset(a, "DetailDx", 0)
	aset(a, "CloseS", 1)
	aset(a, "ActS", if self._actionKind ~= nil then 1 else 0)
	aset(a, "Stripes", 0)
	aset(a, "DStripes", 0)
	aset(a, "OvX", 0)
	aset(a, "OvY", 0)
	aset(a, "BodyDy", 0)
	for _, c in self._cardOrder do
		aset(c.A, "Alpha", 0)
	end
	for _, p in self._plain do
		aset(p.A, "Alpha", 0)
	end
	wake(a, self._t, 0.1)
	self:_renderAll(true)
end

function Binder._beginOpen(self: any)
	local t = self._t
	local O = Motion.Open
	local a = self._anim
	local t0 = t + Motion.RevealDelay
	self._phase = "opening"
	self._openAt = t0
	self._openEnd = t0 + 1.0
	local d = t0 - t
	ato(a, "Bg", 1, O.Blur, t, d, 0)
	if Motion.Overlay then
		ato(a, "Overlay", 1, O.OverlayFade, t, d, 0)
		ato(a, "OvX", 0, O.OverlaySlide, t, d, O.OverlayFrom.X)
		ato(a, "OvY", 0, O.OverlaySlide, t, d, O.OverlayFrom.Y)
	end
	ato(a, "ListA", 1, O.ListFade, t, d, 0)
	ato(a, "ListDx", 0, O.ListSlide, t, d, O.ListFrom)
	ato(a, "Stripes", 0, O.Stripes, t, d, O.StripesFrom)
	-- the rows in view: fade + 24 px from the right, 40 ms apart; their bars fill
	local n = 0
	local items = if self._list ~= nil then self._list.Items else {}
	local viewTop, viewBottom = Layout.Clip.Top + self._scroll - 20, self:_listBottom() + self._scroll + 20
	for _, it in items do
		local obj: any = if it.Kind == "Card" then self._cards[it.Key] else self._plain[it.Key]
		if obj ~= nil then
			local top = if it.Kind == "Card" then it.Top - 12 else it.Top
			local inView = top + 100 > viewTop and top < viewBottom
			if inView then
				local delay = d + O.RowDelay + O.RowStagger * n
				ato(obj.A, "Alpha", 1, O.Row, t, delay, 0)
				ato(obj.A, "Dx", 0, O.Row, t, delay, O.RowFrom)
				if it.Kind == "Card" then
					local c = obj :: Card
					local f = if c.Row.NoBar then 0 else math.min(1, c.Row.Progress / math.max(1, c.Row.Target))
					ato(c.A, "Prog", f, O.Bar, t, d + O.BarDelay + O.RowStagger * n, 0)
				end
				n += 1
			else
				aset(obj.A, "Alpha", 1)
				aset(obj.A, "Dx", 0)
			end
		end
	end
	-- the task card
	local dd = d + O.Detail
	ato(a, "DetailA", 1, O.DetailFade, t, dd, 0)
	ato(a, "DetailDx", 0, O.DetailSlide, t, dd, O.DetailFrom)
	ato(a, "DStripes", 0, O.Stripes, t, dd, O.StripesFrom)
	ato(a, "BodyA", 1, O.Words, t, dd, 0)
	ato(a, "BodyDy", 0, O.Words, t, dd, O.WordsFrom)
	local c = self:_card(self._sel)
	local f = if c ~= nil and not c.Row.NoBar then math.min(1, c.Row.Progress / math.max(1, c.Row.Target)) else 0
	ato(a, "DProg", f, O.DetailBar, t, dd, 0)
	if self._actionKind ~= nil then
		ato(a, "ActA", 1, { O.ActionFade, "Quad", "Out", O.Action[4] }, t, dd, 0)
		ato(a, "ActS", 1, O.Action, t, dd, O.ActionFrom)
	else
		aset(a, "ActA", 0)
	end
	ato(a, "CloseA", 1, { 0.12, "Quad", "Out", O.Close[4] }, t, d, 0)
	ato(a, "CloseS", 1, O.Close, t, d, O.CloseFrom)
	if Motion.Shine and c ~= nil then
		ato(c.A, "Shine", 1, O.Shine, t, d, -1)
	end
	wake(a, t, 1.2)
	self:_note("open")
end

function Binder._beginClose(self: any)
	if self._phase == "closing" then
		return
	end
	local t = self._t
	local Cl = Motion.Close
	local a = self._anim
	self._phase = "closing"
	self._closeEnd = t + math.max(Cl[1], Cl.Blur[1])
	local spec = { Cl[1], Cl[2], Cl[3] }
	ato(a, "ListA", 0, spec, t)
	ato(a, "ListDx", -Cl.Slide, spec, t)
	ato(a, "DetailA", 0, spec, t)
	ato(a, "DetailDx", Cl.Slide, spec, t)
	ato(a, "CloseA", 0, { Cl.X, "Cubic", "In" }, t)
	ato(a, "CloseS", 0.8, { Cl.X, "Cubic", "In" }, t)
	ato(a, "Overlay", 0, spec, t)
	ato(a, "Bg", 0, Cl.Blur, t)
	for _, fl in self._flies do
		fl.Frame:Destroy()
	end
	self._flies = {}
	wake(a, t, 0.5)
	self:_note("close")
end

function Binder.HandleBack(self: any): boolean
	if not self._shown then
		return false
	end
	if self._phase ~= "closing" then
		self:_sound("UiBack")
		self:_beginClose()
	end
	return true
end

function Binder.Hidden(self: any)
	self._shown = false
	self._phase = "rest"
	self:_bindPad(false)
	self._pending.Claim = nil
	self._pending.Skip = nil
	self._pending.Reset = nil
	for _, fl in self._flies do
		fl.Frame:Destroy()
	end
	self._flies = {}
	self:_setBlur(0)
	self:_restAll()
	self:_note("hidden")
end

-- the authored look, at rest (after hide and at bind)
function Binder._restAll(self: any)
	local a = self._anim
	for _, k in { "Bg", "Overlay", "ListA", "DetailA", "CloseA", "BodyA" } do
		aset(a, k, 1)
	end
	aset(a, "ActA", if self._actionKind ~= nil then 1 else 0)
	aset(a, "ActS", if self._actionKind ~= nil then 1 else 0)
	for _, k in { "ListDx", "DetailDx", "Stripes", "DStripes", "OvX", "OvY", "BodyDy", "Sure" } do
		aset(a, k, 0)
	end
	aset(a, "CloseS", 1)
	for _, c in self._cardOrder do
		aset(c.A, "Alpha", 1)
		aset(c.A, "Dx", 0)
		aset(c.A, "Fold", 1)
		aset(c.A, "Shine", -2)
		self:_restState(c)
	end
	for _, p in self._plain do
		aset(p.A, "Alpha", 1)
		aset(p.A, "Dx", 0)
	end
	wake(a, self._t, 0.1)
	self:_renderAll(true)
end

------------------------------------------------------------------------------------------------
-- Pad (X = Refresh, Y = SKIP TASK; LB / RB, B come through LobbyController)
------------------------------------------------------------------------------------------------

function Binder._bindPad(self: any, on: boolean)
	if on == self._padBound or Players.LocalPlayer == nil or not RunService:IsRunning() then
		return
	end
	self._padBound = on
	if not on then
		pcall(function()
			ContextActionService:UnbindAction(Tasks.PadAction)
		end)
		return
	end
	pcall(function()
		ContextActionService:BindActionAtPriority(Tasks.PadAction, function(_n: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
			if state ~= Enum.UserInputState.Begin or not self._shown or self._phase == "closing" or self._phase == "waiting" then
				return Enum.ContextActionResult.Pass
			end
			if input.KeyCode == Enum.KeyCode.ButtonX then
				self:_press("Refresh")
				return Enum.ContextActionResult.Sink
			elseif input.KeyCode == Enum.KeyCode.ButtonY then
				if self._actionKind == "Skip" then
					self:_press("Action")
				end
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end, false, Tasks.PadPriority, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY)
	end)
end

-- the pad graph: the cards in list order (up / down), right to the task card's button, left back
function Binder._relink(self: any)
	local P = self._P
	local order = self._cardOrder
	local actionOn = self._actionKind ~= nil
	local selCard = self:_card(self._sel)
	for i, c in order do
		local up = order[i - 1]
		local down = order[i + 1]
		c.Hit.NextSelectionUp = if up ~= nil then up.Hit else nil
		c.Hit.NextSelectionDown = if down ~= nil then down.Hit else nil
		c.Hit.NextSelectionRight = if actionOn then P.Action else P.CloseBtn
		c.Hit.NextSelectionLeft = nil
	end
	local back = if selCard ~= nil then selCard.Hit else nil
	;(P.Action :: GuiObject).Selectable = actionOn
	;(P.Action :: GuiObject).NextSelectionLeft = back
	;(P.Action :: GuiObject).NextSelectionUp = P.CloseBtn
	;(P.CloseBtn :: GuiObject).NextSelectionLeft = back
	;(P.CloseBtn :: GuiObject).NextSelectionDown = if actionOn then P.Action else back
end

function Binder.GetDefault(self: any): GuiObject?
	-- the first live CLAIM's card (selected), else the selected task (the live rule)
	for _, c in self._cardOrder do
		if c.Row.State == "Done" and c.Row.Kind ~= "Weekly" then
			if self._sel ~= c.Key then
				self:_setSel(c.Key, false)
			end
			return c.Hit
		end
	end
	local c = self:_card(self._sel)
	return if c ~= nil then c.Hit else self._P.CloseBtn
end

------------------------------------------------------------------------------------------------
-- Layout (PLAN §6)
------------------------------------------------------------------------------------------------

-- (2026-11-20, lobby UI scale pass) Roblox's own top-bar buttons in this gui's px: (their right edge, the band's height),
-- or nil. They take the band above GuiService.TopbarInset.Max.Y left of TopbarInset.Min.X (208 x 58 measured on PC).
-- The gui attribute TopbarBand (a Vector2, same meaning) stands in for them in specs / previews (Edit has no top bar).
function Binder._topBand(self: any): Vector2?
	local o = self.Gui:GetAttribute("TopbarBand")
	if typeof(o) == "Vector2" then
		return if o.Y > 0 then o else nil
	end
	local ok, inset = pcall(function(): Rect
		return GuiService.TopbarInset
	end)
	if not ok or inset.Max.Y <= 0 then
		return nil
	end
	return Vector2.new(inset.Min.X - self.Gui.AbsolutePosition.X, inset.Max.Y)
end

function Binder._screenSize(self: any): Vector2
	local s = self.Gui.AbsoluteSize
	if s.X > 1 and s.Y > 1 then
		return s
	end
	local preview = self.Gui:GetAttribute("PreviewSize")
	if typeof(preview) == "Vector2" then
		return preview
	end
	return Vector2.new(1920, 1080)
end

function Binder._inputNow(self: any): any
	local fn = self.Actions.Input
	if type(fn) == "function" then
		local ok, v = pcall(fn)
		if ok and type(v) == "table" then
			return v
		end
	end
	local input: any = { Touch = false, TenFoot = false, Gamepad = false }
	pcall(function()
		input.TenFoot = GuiService:IsTenFootInterface()
		local last = UserInputService:GetLastInputType()
		input.Gamepad = last.Name:sub(1, 7) == "Gamepad"
		input.Touch = last == Enum.UserInputType.Touch or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and not UserInputService.MouseEnabled)
	end)
	return input
end

function Binder.SetDevice(self: any, kind: string?)
	self._override = kind
	self:_layout()
end

function Binder._layout(self: any)
	local P = self._P
	local size = self:_screenSize()
	local device = Layout.device(self:_inputNow(), size.X, size.Y, self._override)
	local place = Layout.place(device, size.X, size.Y, self:_topBand()) -- (2026-11-20, scale pass T2)
	self._device = device
	self._place = place
	local board = self.Board :: Frame
	board.Size = UDim2.fromOffset(place.BoardSize.X, place.BoardSize.Y)
	;(P.Fit :: UIScale).Scale = place.Fit
	;(P.Cover :: UIScale).Scale = place.Cover
	local overlay = P.Overlay :: GuiObject
	overlay.Size = UDim2.fromOffset(1920, 1080)
	overlay.Position = UDim2.fromScale(0.5, 0.5)
	for _, g in { "List", "Detail", "Close" } do
		local spot = place[g]
		local frame = P[g] :: GuiObject
		frame.Size = UDim2.fromOffset(1920, 1080)
		frame.Position = UDim2.fromOffset(spot.X, spot.Y)
		;(P[g .. "Place"] :: UIScale).Scale = spot.Scale
	end
	for _, name in { "Fly", "Templates" } do
		local f = P[name] :: GuiObject
		f.Size = UDim2.fromScale(1, 1)
		f.Position = UDim2.fromScale(0.5, 0.5)
	end
	-- the list panel reaches the screen's bottom on phones
	local bottom = place.ListBottom
	local function box(inst: GuiObject, x: number, y: number, w: number, h: number)
		inst.Position = UDim2.fromScale((x + w / 2) / 1920, (y + h / 2) / 1080)
		inst.Size = UDim2.fromScale(w / 1920, h / 1080)
	end
	box(P.Panel, Layout.Clip.X, Layout.PanelTop, Layout.Clip.W, bottom - Layout.PanelTop)
	box(P.Clip, Layout.Clip.X, Layout.Clip.Top, Layout.Clip.W, bottom - Layout.Clip.Top)
	box(P.EdgeBottom, Layout.Clip.X, bottom - Layout.Edge, Layout.Clip.W, Layout.Edge)
	-- glyphs, touch areas, text bumps
	for _, g in self._glyphs do
		g.Visible = place.Glyphs
	end
	for _, t in { P.ActionTouch, P.CloseTouch } do
		(t :: GuiObject).Visible = place.Touch
	end
	local header = self._plain["Header.Daily"]
	if header ~= nil and header.P.Touch ~= nil then
		header.P.Touch.Visible = place.Touch
	end
	for _, c in self._cardOrder do
		if c.P.ClaimTouch ~= nil then
			c.P.ClaimTouch.Visible = place.Touch
		end
		if c.P.Count ~= nil then
			self:_countLayout(c) -- (2026-11-19) the count's size and spot (beside the bar on a two-line card)
		end
		for j, slot in c.P.Tiles do
			if slot.Def ~= nil then
				self:_paintTile(slot, slot.Def, j)
			end
		end
	end
	local dcs = math.floor(24 * place.DetailCount + 0.5)
	setp(P.DCount, "TextSize", dcs)
	setp(P.DCount, "Position", self._base.DCount + UDim2.fromScale(0, 0.508 * (dcs - 24) / 339.23))
	self:_touchSizes()
	self._strokesAt = self._t -- strokes follow the drawn scale (next step, once the sizes settle)
	self:_strokes()
	self:_placeContent()
end

-- touch areas >= 44 pt tall (Scale of their button)
function Binder._touchSizes(self: any)
	local place = self._place
	if place == nil or not place.Touch then
		return
	end
	local P = self._P
	local function grow(area: GuiObject?, designH: number, group: string)
		if area == nil then
			return
		end
		local drawn = place.Fit * place[group].Scale
		local k = math.max(1, 44 / math.max(1, designH * drawn))
		area.Size = UDim2.fromScale(math.max(1, k * 0.6), k)
	end
	grow(P.ActionTouch, 51.89, "Detail")
	grow(P.CloseTouch, 110.51, "Close")
	local header = self._plain["Header.Daily"]
	if header ~= nil then
		grow(header.P.Touch, 43.24, "List")
	end
	for _, c in self._cardOrder do
		grow(c.P.ClaimTouch, 36.6, "List")
	end
end

-- the drawn scale of a group (UIScale leaves UIStroke alone: strokes follow it)
function Binder._drawnScale(self: any, group: string): number
	local frame = self._P[group] :: GuiObject?
	if frame ~= nil and frame.AbsoluteSize.X > 1 then
		return frame.AbsoluteSize.X / 1920
	end
	local place = self._place
	return if place ~= nil then place.Fit * place[group].Scale else 1
end

function Binder._strokes(self: any)
	local P = self._P
	for _, g in { "List", "Detail", "Close" } do
		scaleStrokes(P[g], self:_drawnScale(g))
	end
	scaleStrokes(P.Fly, self:_drawnScale("List"))
	self._strokeScale = self:_drawnScale("List")
end

-- Content follows the scroll (board px; Clip's top-left = board (149.02, 290.92))
function Binder._placeContent(self: any)
	local h = self._contentH or Layout.Clip.Bottom
	;(self._P.Content :: GuiObject).Position = UDim2.fromOffset(960 - Layout.Clip.X, h / 2 - Layout.Clip.Top - self._scroll)
end

function Binder._layoutList(self: any)
	self:_placeContent()
end

------------------------------------------------------------------------------------------------
-- Buttons that hide until usable: Refresh (today's RESET), the task card's button
------------------------------------------------------------------------------------------------

function Binder._refreshButtons(self: any)
	local view = self._view
	local usable = false
	if type(view) == "table" and view.ResetUsed ~= true then
		for _, c in self._cardOrder do
			if c.Row.Kind == "Daily" and c.Row.State == "Open" then
				usable = true
			end
		end
	end
	local p = self._plain["Header.Daily"]
	if p ~= nil and usable ~= self._refreshOn then
		if self._shown and self._phase ~= "waiting" then
			ato(p.A, "Hide", if usable then 1 else 0, if usable then { 0.24, "Back", "Out" } else Motion.Hide, self._t, if usable then 0 else 0.22)
		else
			aset(p.A, "Hide", if usable then 1 else 0)
			wake(p.A, self._t, 0.05)
		end
	end
	self._refreshOn = usable
	local c = self:_card(self._sel)
	local kind = if c ~= nil then Layout.actionFor(c.Row, self._rerolls) else nil
	if kind ~= self._actionKind then
		self:_setAction(kind, false)
	end
end

------------------------------------------------------------------------------------------------
-- Step: the clock, the data poll, every motion
------------------------------------------------------------------------------------------------

function Binder.Step(self: any, dt: number)
	local d = if dt == dt then math.clamp(dt, 0, 0.25) else 0
	self._t += d
	local t = self._t
	if self._shown then
		if t >= self._pollAt then
			self._pollAt = t + 0.25
			self:_pollQuests()
			self:_pollSkip()
			if self._dirtyData then
				self:_refresh()
			end
		end
		if self._phase == "waiting" then
			local revealed = false
			local fn = self.Actions.Revealed
			if type(fn) == "function" then
				local ok, v = pcall(fn)
				revealed = ok and v == true
			else
				revealed = true
			end
			if revealed or t >= (self._waitUntil or 0) then
				self:_beginOpen()
			end
		elseif self._phase == "opening" and t >= (self._openEnd or 0) then
			self._phase = "open"
		elseif self._phase == "closing" and t >= (self._closeEnd or 0) and not self._closedBack then
			self._closedBack = true
			local back = self.Actions.Back
			if type(back) == "function" then
				pcall(back)
			end
		end
		-- SURE? lets go after 2 s
		if self._sure.Refresh > -math.huge and t > self._sure.Refresh then
			self._sure.Refresh = -math.huge
			local p = self._plain["Header.Daily"]
			if p ~= nil then
				ato(p.A, "Sure", 0, Motion.Sure, t)
				setp(p.P.RefreshLabel, "Text", "Refresh")
			end
		end
		if self._sure.Action > -math.huge and t > self._sure.Action then
			self._sure.Action = -math.huge
			ato(self._anim, "Sure", 0, Motion.Sure, t)
			setp(self._P.ActionLabel, "Text", if self._actionKind == "Claim" then "CLAIM" else "SKIP TASK")
		end
		-- lost answers let the screen go
		local pc = self._pending.Claim
		if pc ~= nil and t - pc.At > Motion.SendTimeout then
			self._pending.Claim = nil
		end
		local pr = self._pending.Reset
		if pr ~= nil and t - pr.At > Motion.SendTimeout then
			self._pending.Reset = nil
		end
		-- the M3 swap's middle: the task card takes the new task
		if self._swapAt ~= nil and t >= self._swapAt then
			self._swapAt = nil
			local a = self._anim
			self:_fillDetail(true)
			aset(a, "BodyDy", Motion.Select.WordsRise)
			ato(a, "BodyA", 1, { Motion.Select.WordsIn[1], "Cubic", "Out" }, t, 0, 0)
			ato(a, "BodyDy", 0, { Motion.Select.WordsIn[1], "Cubic", "Out" }, t)
			if self._swapPrevKind ~= self._detailKind then
				ato(a, "BanPop", 1, { Motion.Select.BannerPopTime, "Quad", "Out" }, t, 0, 0)
			end
		end
		-- folds reaching their middle
		for _, c in self._cardOrder do
			if c.SwapAt ~= nil and t >= c.SwapAt then
				self:_foldSwap(c)
			end
		end
		self:_stepFlies()
		-- the countdowns (once a second: a TextLabel's text, no motion)
		local second = math.floor(self:_serverNow())
		if second ~= self._lastSecond then
			self._lastSecond = second
			self:_writeTimers()
		end
		if self._strokesAt ~= nil and t > self._strokesAt then
			self._strokesAt = nil
			self:_strokes()
		end
	end
	-- the scroll value
	local y = aget(self._scrollA, "Y", self._scroll, t)
	if math.abs(y - self._scroll) > 0.001 then
		self._scroll = y
		self:_placeContent()
	end
	self:_renderAll(false)
end

function Binder._writeTimers(self: any)
	local dayLeft = self:_left("Day")
	local weekLeft = self:_left("Week")
	local dayText = Layout.hms(dayLeft)
	local warn = Motion.TimerWarn and Layout.underHour(dayLeft)
	for key, p in self._plain do
		if p.Kind == "Timer" then
			local text = if key == "Timer.Week" then Layout.days(weekLeft) else dayText
			for _, lab in { p.P.Time, p.P.TimeShadow } do
				setp(lab, "Text", text)
			end
			if key ~= "Timer.Week" then
				setp(p.P.Time, "TextColor3", if warn then C.Warn else C.White)
			end
		end
	end
	self:_writeDetailTime()
	local header = self._plain["Header.Track"]
	local view = self._view
	if header ~= nil and type(view) == "table" and type(view.Track) == "table" then
		local text = string.format("TIER %d/%d", whole(view.Track.Tier), math.max(1, whole(view.Track.Tiers)))
		for _, lab in { header.P.Info, header.P.InfoShadow } do
			setp(lab, "Text", text)
		end
	end
end

------------------------------------------------------------------------------------------------
-- Rendering (property writes only while something moves)
------------------------------------------------------------------------------------------------

function Binder._setBlur(self: any, size: number)
	-- live only: never in Edit / specs (it would blur the place)
	if not RunService:IsRunning() or Players.LocalPlayer == nil then
		return
	end
	local blur = self._blur
	if blur == nil or blur.Parent ~= Lighting then
		if size <= 0 then
			return
		end
		local found = Lighting:FindFirstChild(Tasks.BlurName)
		if found ~= nil and found:IsA("BlurEffect") then
			blur = found
		else
			local made = Instance.new("BlurEffect")
			made.Name = Tasks.BlurName
			made.Size = 0
			made.Parent = Lighting
			blur = made
		end
		self._blur = blur
	end
	local b = blur :: BlurEffect
	if math.abs(b.Size - size) > 0.01 then
		b.Size = size
	end
	b.Enabled = size > 0.01
end

function Binder._renderAll(self: any, force: boolean)
	local t = self._t
	local a = self._anim
	local P = self._P
	local O = Motion.Open
	local screenBusy = force or busy(a, t)
	if screenBusy then
		local bg = aget(a, "Bg", 1, t)
		setp(P.Scrim, "BackgroundTransparency", 1 - 0.22 * bg)
		if self._shown then
			self:_setBlur(O.BlurSize * bg)
		end
		local ov = if Motion.Overlay then aget(a, "Overlay", 1, t) else 0
		setp(P.Squares, "ImageTransparency", 1 - ov)
		setp(P.Squares, "Visible", ov > 0.001)
		local ox, oy = aget(a, "OvX", 0, t), aget(a, "OvY", 0, t)
		setp(P.Overlay, "Position", UDim2.new(0.5, ox, 0.5, oy))
		-- the TASKS panel
		local place = self._place
		local listA = aget(a, "ListA", 1, t)
		self._listA = listA
		applyFade(self._fade.ListShell, listA)
		if place ~= nil then
			local g = place.List
			setp(P.List, "Position", UDim2.fromOffset(g.X + aget(a, "ListDx", 0, t) * g.Scale, g.Y))
			local dg = place.Detail
			setp(P.Detail, "Position", UDim2.fromOffset(dg.X + aget(a, "DetailDx", 0, t) * dg.Scale, dg.Y))
		end
		local st = aget(a, "Stripes", 0, t)
		setp(P.Stripes, "Position", self._base.Stripes + UDim2.fromScale(st / 812.16, 0))
		local dst = aget(a, "DStripes", 0, t)
		setp(P.DStripes, "Position", self._base.DStripes + UDim2.fromScale(dst / 564.48, 0))
		-- the task card
		local detA = aget(a, "DetailA", 1, t)
		applyFade(self._fade.DetailShell, detA)
		local bodyA = aget(a, "BodyA", 1, t)
		applyFade(self._fade.DetailBody, detA * bodyA)
		local dy = aget(a, "BodyDy", 0, t)
		setp(P.DBody, "Position", self._base.DBody + UDim2.fromScale(0, dy / 1080))
		setp(P.DBannerPose, "Scale", 1 + Motion.Select.BannerPop * bump(aget(a, "BanPop", 0, t)))
		-- the task card's bar (its slanted end: a cap)
		local f = aget(a, "DProg", 0, t)
		local w = Layout.fillWidth(Layout.DetailBar, f)
		self:_bar(P.DFillClip, P.DFill, P.DCap, Layout.DetailBar, w, 330.36, 1334.58, detA * bodyA)
		-- the action button
		local actA = aget(a, "ActA", 0, t)
		applyFade(self._fade.Action, detA * actA)
		setp(P.Action, "Visible", actA > 0.01 and detA > 0.01)
		local sure = aget(a, "Sure", 0, t)
		setp(P.ActionSure, "ImageTransparency", 1 - sure * detA * actA)
		local lstroke = (P.ActionLabel :: Instance):FindFirstChildOfClass("UIStroke")
		setp(lstroke, "Color", mix(C.GreenStroke, C.SureStroke, sure))
		-- the X
		applyFade(self._fade.Close, aget(a, "CloseA", 1, t))
		setp(P.CloseBtn, "Visible", aget(a, "CloseA", 1, t) > 0.01)
	end
	-- buttons' hover / press / shake poses
	self:_renderButton(self._btn.Close, P.ClosePose, aget(a, "CloseS", 1, t), Motion.Hover.CloseGrow, nil, 121.25)
	self:_renderButton(self._btn.Action, P.ActionPose, aget(a, "ActS", 1, t), Motion.Hover.Grow, P.ActionLook, 206.4)
	-- the scroll bar and the edge fades (E8)
	self:_renderScrollBits()
	-- rows (all of them while the list's own fade moves; else only those that move)
	local listA = self._listA or 1
	local listMoved = force or listA ~= self._listDrawn
	self._listDrawn = listA
	for _, c in self._cardOrder do
		if listMoved or busy(c.A, t) then
			self:_renderCard(c, listA)
		end
	end
	for _, p in self._plain do
		if listMoved or busy(p.A, t) then
			self:_renderPlain(p, listA)
		end
	end
end

-- M4: 0.94 in 0.06 s (Quad In), back in 0.14 s (Back Out); 0..1 of the squash
local function pressOf(a: Anim, key: string, t: number): number
	local tw = a.V[key]
	if tw == nil then
		return 0
	end
	local age = t - tw.At
	if age >= 0 and age < Motion.Press.Down then
		return ease("Quad", "In", age / Motion.Press.Down)
	elseif age >= Motion.Press.Down and age < Motion.Press.Down + Motion.Press.Up then
		return 1 - ease("Back", "Out", (age - Motion.Press.Down) / Motion.Press.Up)
	end
	return 0
end

-- a refusal: the Look shakes sideways 7 px for 0.25 s (board px of a `width` px button)
local function shakeOf(a: Anim, key: string, t: number): number
	local sh = a.V[key]
	if sh == nil then
		return 0
	end
	local u = (t - sh.At) / Motion.Shake[1]
	return if u >= 0 and u < 1 then Motion.Shake.Amplitude * math.sin(u * math.pi * 6) * (1 - u) else 0
end

function Binder._renderButton(self: any, a: Anim, pose: UIScale, base: number, grow: number, look: GuiObject?, width: number)
	local t = self._t
	if not busy(a, t) and not busy(self._anim, t) then
		return
	end
	local hover = aget(a, "Hover", 0, t)
	local p = pressOf(a, "Press", t)
	setp(pose, "Scale", base * (1 + grow * hover - (1 - Motion.Press.Scale) * p))
	if look ~= nil then
		setp(look, "Position", UDim2.fromScale(0.5 + shakeOf(a, "Shake", t) / width, 0.5))
	end
end

function Binder._renderScrollBits(self: any)
	local P = self._P
	local t = self._t
	local max = self:_maxScroll()
	local y = self._scroll
	local edges = Motion.EdgeFade and max > 0
	setp(P.EdgeTop, "Visible", edges and y > 2 and (self._listA or 1) > 0.5)
	setp(P.EdgeBottom, "Visible", edges and y < max - 2 and (self._listA or 1) > 0.5)
	-- the 6 px bar while it moves (0.12 in, 0.40 out after 0.7 s)
	local on = self._barUntil ~= nil and t < self._barUntil and max > 0
	local want = if on then 0.1 else 1
	if self._barWant ~= want then
		self._barWant = want
		ato(self._scrollA, "Bar", if on then 1 else 0, if on then { Motion.Scroll.BarIn, "Quad", "Out" } else { Motion.Scroll.BarOut, "Quad", "Out" }, t)
	end
	local barA = aget(self._scrollA, "Bar", 0, t)
	setp(P.ScrollBar, "BackgroundTransparency", 1 - 0.9 * barA)
	if barA > 0.001 then
		local viewH = self:_listBottom() - Layout.Clip.Top
		local trackH = viewH - 12
		local barH = math.max(40, trackH * viewH / (viewH + max))
		local top = Layout.Clip.Top + 6 + (if max > 0 then (trackH - barH) * y / max else 0)
		setp(P.ScrollBar, "Size", UDim2.fromScale(6 / 1920, barH / 1080))
		setp(P.ScrollBar, "Position", UDim2.fromScale((Layout.Clip.X + Layout.Clip.W - 9) / 1920, (top + barH / 2) / 1080))
	end
end

-- a bar's fill: the clip shows `w` px of the fixed fill picture, the cap draws its slanted end
function Binder._bar(self: any, clip: GuiObject, fill: ImageLabel, cap: ImageLabel, bar: any, w: number, boxW: number, boxX: number, alpha: number)
	local visible = w > 0.01 and alpha > 0.01
	setp(clip, "Visible", visible)
	setp(cap, "Visible", visible)
	if not visible then
		return
	end
	-- the clip's box: from ClipLeft to the fill's bottom-right corner (Scale of the bar box)
	local clipW = (bar.Left - bar.ClipLeft) + w
	local parentW = boxW
	local left = bar.ClipLeft - boxX
	setp(clip, "Size", UDim2.new(clipW / parentW, 0, (clip :: GuiObject).Size.Y.Scale, 0))
	setp(clip, "Position", UDim2.new((left + clipW / 2) / parentW, 0, (clip :: GuiObject).Position.Y.Scale, 0))
	local capX = bar.Left - boxX + w
	setp(cap, "Position", UDim2.new((capX + bar.Slant / 2) / parentW, 0, (cap :: GuiObject).Position.Y.Scale, 0))
	setp(fill, "ImageTransparency", 1 - alpha)
	setp(cap, "ImageTransparency", 1 - alpha)
	-- the gradient spans what shows (fill0 -> fill1)
	local fullPx = (fill :: GuiObject).Size.X.Offset
	local k = math.clamp((w + (bar.Left - bar.ClipLeft)) / math.max(1, fullPx), 0.02, 1)
	local grad = fill:FindFirstChildOfClass("UIGradient")
	if grad ~= nil and math.abs((grad:GetAttribute("K") or -1) - k) > 0.002 then
		grad:SetAttribute("K", k)
		grad.Color = if k >= 0.999 then ColorSequence.new(C.Fill0, C.Fill1) else ColorSequence.new({
			ColorSequenceKeypoint.new(0, C.Fill0), ColorSequenceKeypoint.new(k, C.Fill1), ColorSequenceKeypoint.new(1, C.Fill1),
		})
	end
end

function Binder._renderCard(self: any, c: Card, listA: number)
	local t = self._t
	local a = c.A
	local q = c.P
	local row = c.Row
	local alpha = aget(a, "Alpha", 1, t) * listA
	local fold = aget(a, "Fold", 1, t)
	local hover = aget(a, "Hover", 0, t)
	local sel = aget(a, "Sel", 0, t)
	local dim = aget(a, "Dim", 0, t)
	local dx = aget(a, "Dx", 0, t)
	-- the row's box: the fold squashes it around its middle (images squash, words fade)
	local x, y, w, h = cardBox(c.Top)
	setp(c.Frame, "Position", UDim2.fromOffset(x + w / 2 + dx, y + h / 2))
	setp(c.Frame, "Size", UDim2.fromOffset(w, h * math.max(0.001, fold)))
	-- M2 / M3 / M4 poses
	local pop = 0
	local popTw = a.V.Pop
	if popTw ~= nil and t >= popTw.At and t < popTw.At + popTw.Dur then
		pop = bump((t - popTw.At) / popTw.Dur)
	end
	setp(c.Pose, "Scale", 1 + Motion.CardGrow * hover + Motion.Select.PopScale * pop - 0.03 * pressOf(a, "Press", t))
	local wordsA = alpha * fold
	setp(q.Base, "ImageTransparency", 1 - alpha)
	setp(q.HoverLook, "ImageTransparency", 1 - alpha * hover * (1 - sel))
	setp(q.PickedLook, "ImageTransparency", 1 - alpha * sel)
	setp(q.Body, "ImageTransparency", 1 - alpha)
	setp(q.Body, "ImageColor3", mix(WHITE, C.BodyDone, dim))
	setp(q.Icon, "ImageTransparency", 1 - alpha)
	if row.Tier ~= nil then
		setp(q.RingStroke, "Transparency", 1 - alpha)
		setp(q.RingNum, "TextTransparency", 1 - wordsA)
	end
	setp(q.Task, "TextTransparency", 1 - wordsA)
	setp(q.Task, "TextColor3", mix(C.Task, C.TaskDone, dim))
	-- the count + bar fade on a finished card (COMPLETE / CLAIMED takes their place); a locked tier has no bar
	local finished = row.State == "Claimed" or (row.Kind == "Weekly" and row.State == "Done")
	local barA = if row.NoBar or row.State == "Locked" then 0 elseif finished then 1 - dim else 1
	local countA = if finished then 1 - dim else 1
	setp(q.Count, "TextTransparency", 1 - wordsA * countA)
	local countPop = 0
	local cp = a.V.CountPop
	if cp ~= nil and t >= cp.At and t < cp.At + cp.Dur then
		countPop = bump((t - cp.At) / cp.Dur)
	end
	local countFs = c.CountFs or 22 * (if self._place ~= nil then self._place.Count else 1)
	local cs = math.floor(countFs * (1 + Motion.Done.CountScale * countPop) + 0.5)
	setp(q.Count, "TextSize", cs)
	if q.CountBase ~= nil then
		setp(q.Count, "Position", q.CountBase + UDim2.fromScale(0, (c.CountShift or 0.508) * (cs - (c.CountRef or 22)) / Layout.CardBox.H))
	end
	setp(q.Track, "ImageTransparency", 1 - alpha * barA)
	local prog = aget(a, "Prog", 0, t)
	local cardBar = c.Bar or Layout.CardBar -- (2026-11-19) shorter beside a two-line card's count
	self:_bar(q.FillClip, q.Fill, q.Cap, cardBar, if barA > 0 then Layout.fillWidth(cardBar, prog) else 0, Layout.CardBox.W, Layout.CardBox.X, alpha * barA)
	-- tiles (greyed with the card: their colours toward grey)
	for _, slot in q.Tiles do
		if slot.Tile ~= nil and slot.Tile.Visible then
			setp(slot.Tile, "BackgroundTransparency", 1 - alpha)
			if slot.Grad ~= nil and slot.Colors ~= nil then
				local grey = Color3.fromRGB(150, 150, 150)
				local k = 0.65 * dim
				local want = ColorSequence.new(mix(slot.Colors[1], grey, k), mix(slot.Colors[2], grey, k))
				if slot.LastDim ~= k then
					slot.LastDim = k
					slot.Grad.Color = want
				end
			end
			setp(slot.Icon, "ImageTransparency", 1 - alpha)
			setp(slot.Icon, "ImageColor3", mix(WHITE, Color3.fromRGB(200, 200, 200), dim))
			setp(slot.Word, "TextTransparency", 1 - alpha)
		end
		if slot.Amount ~= nil and slot.Amount.Visible then
			setp(slot.Amount, "TextTransparency", 1 - wordsA)
			setp(slot.AmountStroke, "Transparency", 1 - wordsA)
		end
	end
	-- CLAIM (pops up over the bar) and CLAIMED / COMPLETE
	local claimA = aget(a, "ClaimA", 0, t)
	local claimS = aget(a, "ClaimS", 0, t)
	local claimOn = claimA > 0.01 and alpha > 0.01
	setp(q.ClaimBtn, "Visible", claimOn)
	if claimOn and q.ClaimLook ~= nil then
		local ca = alpha * claimA
		for _, part in (q.ClaimLook :: Instance):GetChildren() do
			if part:IsA("ImageLabel") then
				setp(part, "ImageTransparency", if part.Name == "Shadow" then 1 - 0.25 * ca else 1 - ca)
			elseif part:IsA("TextLabel") then
				setp(part, "TextTransparency", 1 - ca)
				setp(part:FindFirstChildOfClass("UIStroke"), "Transparency", 1 - ca)
			end
		end
		setp(q.ClaimPose, "Scale", claimS * (1 - (1 - Motion.Press.Scale) * pressOf(a, "ClaimPress", t)))
		setp(q.ClaimLook, "Position", UDim2.fromScale(0.5 + shakeOf(a, "ClaimShake", t) / 199.76, 0.5))
	end
	local doneA = aget(a, "DoneA", 0, t)
	local doneOn = doneA > 0.01 and alpha > 0.01
	setp(q.Done, "Visible", doneOn)
	if doneOn then
		setp(q.DoneCheck, "ImageTransparency", 1 - alpha * doneA)
		setp(q.DoneWord, "TextTransparency", 1 - wordsA * doneA)
		setp(q.DonePose, "Scale", aget(a, "DoneS", 1, t))
	end
	-- E5: the shine band crosses once
	local sh = aget(a, "Shine", -2, t)
	local shineOn = sh > -1 and sh < 1 and alpha > 0.01
	setp(q.Shine, "Visible", shineOn)
	if shineOn and q.ShineBand ~= nil then
		q.ShineBand.Offset = Vector2.new(sh, 0)
	end
end

function Binder._renderPlain(self: any, p: Plain, listA: number)
	local t = self._t
	local a = p.A
	local alpha = aget(a, "Alpha", 1, t) * listA
	local dx = aget(a, "Dx", 0, t)
	local frame = p.Frame
	local b = if p.Kind == "Timer" then Layout.TimerBox elseif p.Kind == "Header" then Layout.HeaderBox else Layout.DividerBox
	setp(frame, "Size", UDim2.fromOffset(b.W, b.H))
	setp(frame, "Position", UDim2.fromOffset(b.X + b.W / 2 + dx, p.Top + b.DY + b.H / 2))
	applyFade(p.Fade, alpha)
	if p.Kind == "Header" then
		local q = p.P
		local pop = 0
		local tw = a.V.Pop
		if tw ~= nil and t >= tw.At and t < tw.At + tw.Dur then
			pop = bump((t - tw.At) / tw.Dur)
		end
		setp(q.LabelPose, "Scale", 1 + Motion.Jump.Pop * pop)
		if q.Refresh ~= nil then
			local hide = aget(a, "Hide", 1, t)
			setp(q.Refresh, "Visible", hide > 0.01 and alpha > 0.01)
			local sure = aget(a, "Sure", 0, t)
			setp(q.RefreshSure, "ImageTransparency", 1 - sure * alpha * hide)
			setp(q.RefreshStroke, "Color", mix(C.RefreshStroke, C.SureStroke, sure))
			-- hover 5 %, press 0.94, the hide shrink (0.16 Quad In)
			local hover = aget(a, "Hover", 0, t)
			setp(q.RefreshPose, "Scale", (0.6 + 0.4 * hide) * (1 + Motion.Hover.Grow * hover - (1 - Motion.Press.Scale) * pressOf(a, "Press", t)))
			setp(q.RefreshLook, "Position", UDim2.fromScale(0.5 + shakeOf(a, "Shake", t) / 164.16, 0.5))
			-- hidden parts keep transparency 1 (the fade set leaves them)
			if hide < 0.999 then
				for _, part in (q.Refresh :: Instance):GetDescendants() do
					if part:IsA("ImageLabel") and part.Name ~= "Sure" then
						setp(part, "ImageTransparency", 1 - alpha * hide)
					elseif part:IsA("TextLabel") then
						setp(part, "TextTransparency", 1 - alpha * hide)
					elseif part:IsA("UIStroke") then
						setp(part, "Transparency", 1 - alpha * hide)
					end
				end
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- Public extras
------------------------------------------------------------------------------------------------

-- D28: the lobby's quest row opens TASKS on that quest ("Weekly", slot); while shown it selects + scrolls now
function Binder.Focus(self: any, kind: string, slot: number): boolean
	if not self._shown then
		self._focusAsk = { Kind = kind, Slot = slot }
		return true
	end
	for _, c in self._cardOrder do
		if c.Row.Kind == kind and c.Row.Slot == slot then
			self:_setSel(c.Key, true)
			self:_ensureVisible(c)
			return true
		end
	end
	return false
end

function Binder.Select(self: any, key: string): boolean
	if self._cards[key] == nil then
		return false
	end
	self:_setSel(key, self._shown)
	return true
end

function Binder.Hover(self: any, name: string, on: boolean)
	local key = string.match(name, "^Card%.(.+)$")
	if key ~= nil then
		local c = self._cards[key]
		if c ~= nil then
			c.Over = on
			ato(c.A, "Hover", if on then 1 else 0, Motion.CardHover, self._t)
		end
		return
	end
	self:_hoverButton(name, on)
end

function Binder.Press(self: any, name: string): boolean
	return self:_press(name)
end

function Binder.Inspect(self: any): { [string]: any }
	local P = self._P
	local t = self._t
	local rows = {}
	for _, c in self._cardOrder do
		local q = c.P
		table.insert(rows, {
			Key = c.Key, Section = c.Row.Section, Text = q.Task and (string.gsub(q.Task.Text, "\n", " ")), Count = q.Count and q.Count.Text,
			Lines = c.Lines or 1, TaskSize = q.Task and q.Task.TextSize, CountSize = c.CountFs, BarFull = (c.Bar or Layout.CardBar).Full,
			State = c.Row.State, Claim = q.ClaimBtn ~= nil and q.ClaimBtn.Visible, Done = q.Done ~= nil and q.Done.Visible,
			DoneWord = q.DoneWord and q.DoneWord.Text, Top = c.Top, Picked = aget(c.A, "Sel", 0, t) > 0.5,
			Hover = aget(c.A, "Hover", 0, t) > 0.5, Tier = c.Row.Tier, Prog = aget(c.A, "Prog", 0, t),
			Tiles = (function()
				local out = {}
				for j, slot in q.Tiles do
					if slot.Tile ~= nil and slot.Tile.Visible and slot.Def ~= nil then
						table.insert(out, { Slot = j, Kind = slot.Def.Kind, Amount = slot.Def.Amount, ItemId = slot.Def.ItemId, Image = slot.Icon and slot.Icon.Image })
					end
				end
				return out
			end)(),
		})
	end
	local timers = {}
	for key, p in self._plain do
		if p.Kind == "Timer" and p.P.Time ~= nil then
			timers[key] = { Text = p.P.Time.Text, Warn = p.P.Time.TextColor3 == C.Warn }
		end
	end
	local header = self._plain["Header.Daily"]
	return {
		Design = "Tasks",
		Device = self._device,
		Shown = self._shown,
		Phase = self._phase,
		Selected = self._sel,
		Rows = rows,
		Sections = if self._list ~= nil then self._list.Order else {},
		Scroll = self._scroll,
		MaxScroll = self:_maxScroll(),
		Timers = timers,
		Detail = {
			Kind = P.DKind.Text, Title = (string.gsub(P.DTitle.Text, "\n", " ")), Pays = P.DPays.Text, Count = P.DCount.Text, Time = P.DTime.Text,
			TitleLines = self._titleLines or 1, TitleSize = P.DTitle.TextSize,
			Action = self._actionKind, ActionVisible = P.Action.Visible, ActionLabel = P.ActionLabel.Text,
			Prog = aget(self._anim, "DProg", 0, t),
		},
		Refresh = {
			Usable = self._refreshOn == true,
			Visible = header ~= nil and header.P.Refresh ~= nil and header.P.Refresh.Visible,
			Label = header ~= nil and header.P.RefreshLabel ~= nil and header.P.RefreshLabel.Text or nil,
		},
		Rerolls = self._rerolls,
		Pending = { Claim = self._pending.Claim ~= nil, Reset = self._pending.Reset ~= nil, Skip = self._pending.Skip ~= nil },
		Flies = #self._flies,
		Glyphs = #self._glyphs > 0 and self._glyphs[1].Visible,
		Place = if self._place ~= nil then { Fit = self._place.Fit, List = self._place.List.Scale, Detail = self._place.Detail.Scale, Board = self._place.BoardSize } else nil,
		Blur = if self._blur ~= nil then self._blur.Size else 0,
		Sounds = table.clone(self._sounds),
		Notes = table.clone(self._notes),
		Clock = t,
		StrokeScale = self._strokeScale,
		Switches = { Shine = Motion.Shine, Overlay = Motion.Overlay, TimerWarn = Motion.TimerWarn, EdgeFade = Motion.EdgeFade, PassSection = Motion.PassSection, WeeklyCards = Motion.WeeklyCards },
	}
end

function Binder.Destroy(self: any)
	self:_bindPad(false)
	for _, conn in self._conns do
		conn:Disconnect()
	end
	table.clear(self._conns)
	for _, fl in self._flies do
		fl.Frame:Destroy()
	end
	self._flies = {}
	for _, inst in self._made do
		inst:Destroy()
	end
	table.clear(self._made)
	self._cards = {}
	self._plain = {}
	self._cardOrder = {}
	if self._blur ~= nil then
		self._blur.Enabled = false
		self._blur.Size = 0
	end
	self._shown = false
end

return table.freeze(Tasks)
