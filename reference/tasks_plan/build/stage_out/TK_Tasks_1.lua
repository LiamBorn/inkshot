local f = game.ServerStorage:FindFirstChild("ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("TK_Tasks")
if not v then v = Instance.new("StringValue"); v.Name = "TK_Tasks"; v.Archivable = true; v.Parent = f end
v.Value = [====[--!strict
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

function Binder._writeTexts(self: any, c: Card)
	local q, row = c.P, c.Row
	if q.Task ~= nil then
		setp(q.Task, "Text", row.Text)
		self:_fitText(q.Task, 31, 360)
	end
	if q.Count ~= nil then
		setp(q.Count, "Text", row.CountText or Layout.count(row.Progress, row.Target))
	end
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
]====]
return "TK_Tasks part 1/3: " .. #v.Value
