--!strict
--[[
	ShopFinal — the binder of the FinalShop screen (Figma Splatoon UI › InkShot › FinalShop 1598:738; the template
	StarterGui.UI.WeaponShopScreen with Version = "ShopFinal", built as Drafts.WeaponShopScreen_Final; until it exists
	ShopFinal.StandIn builds the same tree in code). Shop build 2026-11-04, session "Shop build: screen binder + motion";
	the user: "Look at the entire plan and implement it into Studio ... make sure its scaled for all devices Mobile,
	Console, and PC ... Make sure all the features that are from the plan are working with Studio". Plan:
	reference/shop/PLAN.md (§5 motion, §5a ink, §5b effects, §6 scaling, §8 decisions); the preview engine
	reference/shop/preview/shop.js is the motion as code; the contract is reference/shop/build/CONTRACT.md §4.2.

	Picked by the dispatcher LobbyController.Screens.WeaponShopScreen; ShopFinal.new(gui, ctx, actions) returns a binder
	with the whole V1 API LobbyController calls:
	  Gui, Preview (nil), Design ("Final"), Open(view), Refresh(view), SelectTab / CycleTab / Select / SetInkColor (no-ops:
	  the Shop has no tabs, D20), CycleSkin() -> false, GetSelection() -> nil, Step(dt), Notice(text, kind) = the Toast,
	  GetDefault() = the Featured price (D14), Inspect(), Destroy()
	plus PlayIntro() (M1, from the open wipe's reveal), PlayClose(onDone) (M9, 0.40 s), HandleBack() -> boolean (Esc / B /
	Backspace / BACK: the controller's Studio prompt first, else M9 then actions.Back()), SetShop(view), SetCounters(coins,
	gems), Purchase(key, phase, info?), PointAtPacks(), SetDevice(device), Refit(), SetActions(actions).
	Motion it owns (every number from ShopMotion, ShopFinal.ShopMotion):
	  M1   open: the Featured card slides in, its tag / texts / old price / price / sticker stack in, the 3,600 tag tips
	       onto the price's corner (E13) and its strike draws across (E4); headers, REFRESH IN, the cards drop in 35 ms
	       apart, each face settles onto its plate, items / tags / prices pop; coins, gems, BACK; the pad ring at +0.36
	  M2   hover / pad focus: a card's face lifts off its plate (-3, -3), its item rises 6 px x1.04, its price +6 %
	  M3   press: the button squashes to 0.94 (0.06 s in, 0.14 s Back Out back), a card's face presses into its plate
	  D7   a click turns the price into its SelectedBuy look (-2.15 / -2, SelectedFace in, its Splat stamps via ShopInk),
	       held while the prompt is open (label at 45 %, M4), flat again on cancel
	  M4   granted: ✓ OWNED (items) or the gems fly to the counter (packs, E6 by ShopInk; the fifths, bumps and "+N" here)
	  M5   SOON: a press shakes the price +-7 px (3 swings, 0.25 s) with ShopInk's grey flick
	  M6   the timers roll (old text up and out, new from below, 0.18 s)
	  M7   a new day flips the deals (ScaleX 1 -> 0 -> 1, 60 ms apart) with a green dot on each name, tag and item pops
	  M8   PointAtPacks: CURRENCY PACKS' header pops with its splat (ShopInk I10), the pack prices bump 50 ms apart; touch
	       scrolls the row to the packs first
	  M9   close: the cards fold up bottom-first, the Featured last, then everything fades and shrinks to 0.985
	  M12  the gamepad focus ring glides 0.12 s; the PLAN §6 graph; A buys, Y inspects (D8), B = BACK
	  E7   counters count up, bump and float "+N"; the Toast for Notice()
	Device layouts are ShopFinal.ShopLayout's (every motion is relative to layout:Rest(part), in its Px units); ink is
	ShopFinal.ShopInk's (it owns every price's Splat, the FlyLayer and the corner splats' Visible). Both are required
	with pcall; without them no-op stand-ins keep the screen working. ShopController (Client.Controllers.ShopController)
	binds through ShopController:Bind(binder) as new's last step and gives the actions OnBuy / OnInspect / OnPlus /
	OnBack (true = it cancelled its Studio prompt); the binder never fires remotes.
	Time: one clock, advanced only by Step(dt) (LobbyController steps it while the Shop shows; specs step it). Fades go
	through a fader with the template's rest values taken at bind, written only while something fades; PlayIntro stops
	UiScreens' Pop when it still runs (no wipe: coming back from the Inspect room) so the two never write the same
	transparencies (CONTRACT, the lead 2026-11-04). Runtime parts carry LobbyRuntime and go in Destroy().
	Owner: Shop build, shop-screen session (reference/shop/build/screen/CHANGES.md).
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Screens = script.Parent
local LobbyModule = Screens.Parent
local Controllers = LobbyModule.Parent
local Client = Controllers.Parent

local ShopMotion = require(script.ShopMotion) :: any
local Common = require(LobbyModule.Common) :: any
local UiFx = require(Client.UI.UiFx) :: any

local T = ShopMotion.T
local C = ShopMotion.C

local RUNTIME = Common.RuntimeAttribute -- "LobbyRuntime": everything this binder adds to the clone
local DESIGN_W, DESIGN_H = 1920, 1080
local MAX_DT = 0.25
local PAD_ACTION = "ShopFinalPad"
local PAD_PRIORITY = 3101 -- one above the menus (3100) and LobbyController's InputRouting (3050), only while shown
local TAP_SLOP = 12 -- GUI px a touch may travel and still be a tap: a swipe of the touch row never buys or inspects
local STATE_TEXT_K = 0.72 -- the ✓ OWNED / SOON line: 0.72 x the price's text (the preview's "done" label)
local RING_PAD = 8 -- design px between the focus ring and the button it frames (the preview's ring box)
local OWNED_TEXT = "✓ OWNED"
local SOON_TEXT = "SOON"
local KEYS = { "Featured", "Deal1", "Deal2", "Deal3", "Pack1", "Pack2", "Pack3" }
local NOTICE_COLORS: { [string]: Color3 } = { Error = Color3.fromRGB(255, 120, 120), Good = Common.LobbyInk }
local DEVICES: { [string]: string } = {
	MouseKeyboard = "MouseKeyboard",
	KeyboardMouse = "MouseKeyboard",
	Keyboard = "MouseKeyboard",
	Mouse = "MouseKeyboard",
	Touch = "Touch",
	Gamepad = "Gamepad",
	Console = "Gamepad",
}

local ShopFinal = {}
ShopFinal.Design = "Final"
ShopFinal.Version = "ShopFinal"
ShopFinal.RuntimeAttribute = RUNTIME

local Binder = {}
Binder.__index = Binder

----------------------------------------------------------------------------------------------------------- small helpers
local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end
local function clamp01(x: number): number
	return if x < 0 then 0 elseif x > 1 then 1 else x
end
local function outCubic(u: number): number
	local v = 1 - clamp01(u)
	return 1 - v * v * v
end
local function at(spec: any, elapsed: number, index: number?, extra: number?): number
	return ShopMotion.at(spec, elapsed, index, extra)
end
local function pop(spec: any, elapsed: number, extra: number?): number
	return ShopMotion.pop(spec, elapsed, extra)
end
local function switch(gui: Instance, name: string): any
	return ShopMotion.switch(gui, name)
end
local function groups(n: number): string
	local whole = tostring(math.floor(math.abs(n) + 0.5))
	local out = string.reverse((string.gsub(string.reverse(whole), "(%d%d%d)", "%1,")))
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return (if n < 0 then "-" else "") .. out
end
local function mark(instance: Instance): Instance
	instance:SetAttribute(RUNTIME, true)
	return instance
end
local function find(root: Instance?, path: string): any
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		if node == nil then
			return nil
		end
		node = (node :: Instance):FindFirstChild(part)
	end
	return node
end
local function need(root: Instance, path: string): any
	local node = find(root, path)
	if node == nil then
		error("ShopFinal: the template has no " .. root.Name .. "." .. path, 3)
	end
	return node
end
local function gui(node: any): GuiObject?
	return if typeof(node) == "Instance" and node:IsA("GuiObject") then node else nil
end
local function textOf(node: any): TextLabel?
	return if typeof(node) == "Instance" and (node:IsA("TextLabel") or node:IsA("TextButton")) then node else nil
end
local function setText(label: Instance?, text: string?)
	if label == nil or type(text) ~= "string" then
		return
	end
	local current = Common.labelText(label)
	if current ~= text then
		Common.setLabel(label, text)
	end
end
-- a design part's visible transparency: hidden imports (1) count as shown (this binder fades them itself)
local function shownBase(value: number): number
	return if value >= 0.99 then 0 else value
end
local function safeCall(fn: any, ...: any): (boolean, any)
	if type(fn) ~= "function" then
		return false, nil
	end
	return pcall(fn, ...)
end

----------------------------------------------------------------------------------------------------------- eased values
-- A value easing to a target over a ShopMotion spec, a pure function of the clock (hover, select, dim, owned, the ring)
type Anim = { From: number, To: number, At: number, Spec: any }
local function anim(value: number): Anim
	return { From = value, To = value, At = -1e9, Spec = nil }
end
local function animGet(a: Anim, t: number): number
	local spec = a.Spec
	if spec == nil then
		return a.To
	end
	local time = spec.Time or 0
	local u = if time > 0 then (t - a.At - (spec.Delay or 0)) / time else 1
	if u <= 0 then
		return a.From
	elseif u >= 1 then
		return a.To
	end
	return lerp(a.From, a.To, ShopMotion.ease(spec, u))
end
local function animTo(a: Anim, value: number, t: number, spec: any)
	if a.To == value then
		return
	end
	a.From = animGet(a, t)
	a.To = value
	a.At = t
	a.Spec = spec
end
local function animSet(a: Anim, value: number)
	a.From, a.To, a.At, a.Spec = value, value, -1e9, nil
end
local function animBusy(a: Anim, t: number): boolean
	local spec = a.Spec
	return spec ~= nil and t < a.At + (spec.Delay or 0) + (spec.Time or 0)
end

-- M3: a press (held while the pointer is down; a pad / key / spec activation is a tap)
type Press = { DownAt: number, UpAt: number }
local function press(): Press
	return { DownAt = -1e9, UpAt = -1e9 }
end
local function pressAmount(p: Press, t: number, down: any, up: any): number
	if p.DownAt < -1e8 then
		return 0
	end
	local function downAt(time: number): number
		return ShopMotion.ease(down, (time - p.DownAt) / down.Time)
	end
	if p.UpAt < p.DownAt or t < p.UpAt then
		return downAt(t)
	end
	local u = (t - p.UpAt) / up.Time
	if u >= 1 then
		return 0
	end
	return downAt(p.UpAt) * (1 - ShopMotion.ease(up, u)) -- Back Out: a little past rest on the way back
end
local function tap(p: Press, t: number)
	p.DownAt = t
	p.UpAt = t + T.Press.Down.Time
end

----------------------------------------------------------------------------------------------------------- the fader
-- Fades whole branches without CanvasGroups: each node's transparencies = rest + (1 - rest) * (1 - alpha), alpha being
-- the node's alpha times its parents'. Rest values are taken at bind (the template clone at rest); a node is written
-- only when its alpha changed (or after dirtyAll), so at rest nothing is written and other writers are left alone.
type Prop = { Object: Instance, Name: string, Base: number, Last: number }
type FadeNode = { Name: string, Root: Instance, Parent: FadeNode?, Alpha: number, Eff: number, Props: { Prop }, Dirty: boolean }
type Fader = { Nodes: { FadeNode }, ByRoot: { [Instance]: FadeNode }, Skip: { [Instance]: boolean }, Known: { [Instance]: { [string]: boolean } } }

local function newFader(): Fader
	return { Nodes = {}, ByRoot = {}, Skip = {}, Known = {} }
end

local function addNode(F: Fader, name: string, root: Instance?, parent: FadeNode?): FadeNode?
	if root == nil then
		return nil
	end
	local existing = F.ByRoot[root]
	if existing ~= nil then
		return existing
	end
	local node: FadeNode = { Name = name, Root = root, Parent = parent, Alpha = 1, Eff = 1, Props = {}, Dirty = false }
	table.insert(F.Nodes, node) -- parents are always added first: one pass top-down computes every Eff
	F.ByRoot[root] = node
	return node
end

local function addProp(F: Fader, node: FadeNode, object: Instance, name: string)
	local known: any = F.Known[object]
	if known ~= nil and known[name] then
		return
	end
	local value = (object :: any)[name]
	if type(value) ~= "number" or value >= 0.999 then
		return -- invisible: it stays so
	end
	if known == nil then
		known = {}
		F.Known[object] = known
	end
	known[name] = true
	table.insert(node.Props, { Object = object, Name = name, Base = value, Last = value })
end

local function recordProps(F: Fader, node: FadeNode, object: Instance)
	if object:IsA("GuiObject") then
		addProp(F, node, object, "BackgroundTransparency")
		if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
			addProp(F, node, object, "TextTransparency")
			addProp(F, node, object, "TextStrokeTransparency")
		elseif object:IsA("ImageLabel") or object:IsA("ImageButton") then
			addProp(F, node, object, "ImageTransparency")
		end
	elseif object:IsA("UIStroke") then
		addProp(F, node, object, "Transparency")
	end
end

-- Walks the screen and takes the rest values of everything not taken yet (call only at rest). ShopInk's parts (not
-- Archivable, unmarked) are never faded here; ShopLayout's (ShopLayoutPart) are: the layout leaves their fades to us.
local function scan(F: Fader, object: Instance, owner: FadeNode?)
	if F.Skip[object] then
		return
	end
	if not object.Archivable and object:GetAttribute("ShopLayoutPart") ~= true and object:GetAttribute(RUNTIME) ~= true then
		if not object:IsA("LayerCollector") then
			return
		end
	end
	local node = F.ByRoot[object] or owner
	if node ~= nil then
		recordProps(F, node, object)
	end
	for _, child in object:GetChildren() do
		scan(F, child, node)
	end
end

local function fadeWrite(F: Fader)
	for _, node in F.Nodes do
		local parent = node.Parent
		local eff = node.Alpha * (if parent ~= nil then parent.Eff else 1)
		if eff < 0 then
			eff = 0
		elseif eff > 1 then
			eff = 1
		end
		if node.Dirty or math.abs(eff - node.Eff) > 1e-4 then
			node.Eff = eff
			node.Dirty = false
			local hidden = 1 - eff
			for _, p in node.Props do
				local value = if eff >= 0.9999 then p.Base else p.Base + (1 - p.Base) * hidden
				local object = p.Object
				if object.Parent ~= nil and math.abs(((object :: any)[p.Name] :: number) - value) > 1e-4 then
					(object :: any)[p.Name] = value
				end
				p.Last = value
			end
		end
	end
end

local function dirtyAll(F: Fader)
	for _, node in F.Nodes do
		node.Dirty = true
	end
end

local function atRest(F: Fader): boolean
	for _, node in F.Nodes do
		if node.Eff < 0.9999 or node.Alpha < 0.9999 then
			return false
		end
	end
	return true
end

-- A part this binder fades by itself (a price's faces and labels, the toast, the ring, rolling texts): its prop + strokes
type Look = { Object: Instance, Prop: string, Base: number, Strokes: { { Stroke: UIStroke, Base: number } }, Last: number }
local function lookOf(object: Instance?, prop: string, shown: boolean): Look?
	if object == nil then
		return nil
	end
	local value = (object :: any)[prop]
	local base = if shown then shownBase(value) else value
	local strokes = {}
	for _, child in object:GetChildren() do
		if child:IsA("UIStroke") then
			table.insert(strokes, { Stroke = child, Base = if shown then shownBase(child.Transparency) else child.Transparency })
		end
	end
	return { Object = object, Prop = prop, Base = base, Strokes = strokes, Last = -1 }
end
local function setLook(l: Look?, alpha: number)
	if l == nil then
		return
	end
	local a = clamp01(alpha)
	if math.abs(a - l.Last) < 1e-4 then
		return
	end
	l.Last = a
	local hidden = 1 - a
	;(l.Object :: any)[l.Prop] = l.Base + (1 - l.Base) * hidden
	for _, s in l.Strokes do
		s.Stroke.Transparency = s.Base + (1 - s.Base) * hidden
	end
end

----------------------------------------------------------------------------------------------------------- movers
-- A part the binder moves: design-px offsets (from rest, in ShopLayout's Px units), a Pose scale, a rotation, an X
-- squash. Accumulated every frame from every motion, written only when something differs from the last write.
type Mover = {
	Part: GuiObject,
	Pose: UIScale?,
	ParentW: number,
	ParentH: number,
	RestRot: number?,
	LeftEdge: boolean,
	Dx: number,
	Dy: number,
	S: number,
	Sx: number,
	Rot: number?,
	LastS: number,
	LastRot: number,
	Wrote: boolean,
}

local function isText(part: Instance): boolean
	return part:IsA("TextLabel") or part:IsA("TextButton") or part:IsA("TextBox")
end

-- the part's Pose UIScale; made when the template has none, except on texts (the import keeps texts Pose-free: a second
-- UIScale would fight the Scaler's BigText; shop-import README §2), which then move without scaling
local function poseOf(part: Instance): UIScale?
	local pose = part:FindFirstChild("Pose")
	if pose == nil or not pose:IsA("UIScale") then
		if isText(part) then
			return nil
		end
		local made = Instance.new("UIScale")
		made.Name = "Pose"
		made.Scale = 1
		mark(made)
		made.Parent = part
		pose = made
	end
	-- Roblox applies only the FIRST UIScale of an object (checked in Studio 2026-11-04): UiFx's UiFxScale goes after it
	local seen = false
	for _, child in part:GetChildren() do
		if child == pose then
			seen = true
		elseif not seen and child:IsA("UIScale") and child.Name == "UiFxScale" then
			child.Parent = nil
			child.Parent = part
		end
	end
	return pose :: UIScale
end

-- the design size (px of the 1920 x 1080 board) of a part, from the template's authored Scale sizes
local function designSize(part: Instance, board: Instance, cache: { [Instance]: Vector2 }): Vector2
	local cached = cache[part]
	if cached ~= nil then
		return cached
	end
	local result: Vector2
	if part == board or not part:IsA("GuiObject") then
		result = Vector2.new(DESIGN_W, DESIGN_H)
	else
		local parent = part.Parent
		local outer = if parent ~= nil and parent ~= board then designSize(parent, board, cache) else Vector2.new(DESIGN_W, DESIGN_H)
		local size = (part :: GuiObject).Size
		result = Vector2.new(size.X.Scale * outer.X + size.X.Offset, size.Y.Scale * outer.Y + size.Y.Offset)
	end
	cache[part] = result
	return result
end

----------------------------------------------------------------------------------------------------------- stand-ins
-- Used when ShopLayout / ShopInk are missing or fail: the screen still works on the board as designed.
local NoLayout = {}
NoLayout.__index = NoLayout
function NoLayout.new(board: GuiObject): any
	return setmetatable({ _board = board, _rest = {} }, NoLayout)
end
function NoLayout.Apply(_self: any, _mode: any): string
	return "Board"
end
function NoLayout.Mode(_self: any): string
	return "Board"
end
function NoLayout.Rest(self: any, part: Instance): (UDim2, UDim2)
	local r = self._rest[part]
	if r ~= nil then
		return r[1], r[2]
	end
	local object = part :: any
	return object.Position, object.Size
end
function NoLayout.Px(self: any): number
	local h = self._board.AbsoluteSize.Y
	return if h > 1 then h / DESIGN_H else 1
end
function NoLayout.ScrollTo(_self: any, _target: any, _time: any): number
	return 0
end
function NoLayout.Step(_self: any, _dt: any) end
function NoLayout.SetDevice(_self: any, _device: any) end
function NoLayout.Inspect(_self: any): { [string]: any }
	return { Mode = "Board", StandIn = true }
end
function NoLayout.Destroy(_self: any) end

local NoInk = {}
NoInk.__index = NoInk
function NoInk.new(): any
	return setmetatable({ Calls = {} }, NoInk)
end
for _, name in { "Open", "Press", "Stamp", "Dry", "Grant", "Dot", "Sticker", "Point", "Deny", "Close", "Clear", "Destroy" } do
	(NoInk :: any)[name] = function(self: any)
		self.Calls[name] = (self.Calls[name] or 0) + 1
	end
end
function NoInk.Gems(self: any, _from: any, _to: any, _count: any, _onEach: any)
	self.Calls.Gems = (self.Calls.Gems or 0) + 1
end
function NoInk.Step(_self: any, _dt: any): boolean
	return false
end
function NoInk.Inspect(self: any): { [string]: any }
	return { StandIn = true, Calls = table.clone(self.Calls) }
end

local function sibling(name: string): any
	local module = script:FindFirstChild(name)
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	if not ok then
		warn("[ShopFinal] " .. name .. " failed to load: " .. tostring(result))
		return nil
	end
	return result
end

----------------------------------------------------------------------------------------------------------- records
type PriceRec = {
	Key: string,
	Kind: string, -- "Featured" | "Deal" | "Pack"
	Button: GuiButton,
	Mover: Mover,
	Node: FadeNode,
	Card: any?,
	TurnTo: number,
	Face: Look?,
	SelectedFace: Look?,
	OwnedFace: Look?,
	Label: TextLabel?,
	LabelLook: Look?,
	StateLabel: TextLabel?,
	StateLook: Look?,
	State: string,
	PriceText: string?,
	StateText: string?,
	Gems: number?,
	Hot: boolean,
	Hover: Anim,
	Press: Press,
	Sel: Anim,
	SelFace: Anim,
	Dark: Anim,
	Wait: Anim,
	Stamped: boolean,
	ShakeAt: number,
	PopAt: number,
	PopExtra: number,
	GrantPending: boolean,
	Touch: { Pos: Vector3?, Canvas: Vector2?, Scroller: ScrollingFrame?, Dragged: boolean }?,
}

----------------------------------------------------------------------------------------------------------- new
function ShopFinal.new(screenGui: ScreenGui, ctx: any, actions: any): any
	assert(typeof(screenGui) == "Instance" and screenGui:IsA("LayerCollector"), "ShopFinal.new: a ScreenGui is needed")
	local o = if type(ctx) == "table" then ctx else {}
	local self = setmetatable({}, Binder) :: any
	self.Gui = screenGui
	self.Preview = nil
	self.Design = ShopFinal.Design
	self._ctx = o
	self._actions = if type(actions) == "table" then actions else {}
	self._ctl = {} -- ShopController's actions (OnBuy, OnInspect, OnPlus, OnBack)
	self._t = 0
	self._phase = "Hidden" -- Hidden | Shown | Opening | Closing | Closed
	self._serial = 0
	self._introAt = nil :: number?
	self._introSerial = 0
	self._noWipe = false
	self._closeAt = nil :: number?
	self._closeDone = nil :: (() -> ())?
	self._due = {} :: { { At: number, Fn: () -> () } }
	self._purchase = nil :: any
	self._focusOverride = nil :: GuiObject?
	self._device = DEVICES[tostring(o.Device or "")] or "MouseKeyboard"
	self._connections = {} :: { RBXScriptConnection }
	self._runtime = {} :: { Instance }
	self._failed = {} :: { [string]: boolean }
	self._calls = {} :: { [string]: number }
	self._destroyed = false
	self._padBound = false
	self._shopSet = false
	self._day = nil :: number?
	self._pointPending = false
	self._pointAt = nil :: number?
	self._headerPopAt = -1e9
	self._toastAt = nil :: number?
	self._toastText = nil :: string?

	self:_bindTemplate()
	self:_buildLayout()
	self:_buildRuntime()
	self:_buildFader()
	self:_buildInk()
	self:_wireButtons()
	self:_wireInput()
	self:_linkGraph()
	self:_detectDevice()
	self:_refit()
	self:_render(self._t)
	self:_bindController() -- ShopController:Bind: the actions back, then SetShop + SetCounters at once
	self:_render(self._t)
	return self
end

-- every part of CONTRACT §3 this binder reads (the price buttons and the main frames are required)
function Binder._bindTemplate(self: any)
	local root = self.Gui
	local p: { [string]: any } = {}
	p.Screen = need(root, "Screen")
	p.Board = need(p.Screen, "Board")
	p.Background = find(p.Screen, "Background")
	p.Templates = find(p.Screen, "Templates")
	p.SplatsBehind = find(p.Board, "SplatsBehind")
	p.Featured = need(p.Board, "Featured")
	p.FArt = find(p.Featured, "Art")
	p.FTag = find(p.Featured, "FeaturedTag")
	p.Title = find(p.Featured, "Title")
	p.Subtitle = find(p.Featured, "Subtitle")
	p.Rarity = find(p.Featured, "RarityTag")
	p.Includes = find(p.Featured, "Includes")
	p.Timer = find(p.Featured, "Timer")
	p.TimerLabel = find(p.Timer, "Label")
	p.Price = need(p.Featured, "Price")
	p.FBuy = need(p.Price, "BuyBtn")
	p.Old = find(p.Price, "OldPrice")
	p.OldLabel = find(p.Old, "Label")
	p.Strike = find(p.Old, "Strike")
	p.Discount = find(p.Price, "Discount")
	p.DealsFrame = need(p.Board, "DailyDeals")
	p.DealsHeader = find(p.DealsFrame, "Header")
	p.Refresh = find(p.DealsFrame, "Refresh")
	p.PacksFrame = need(p.Board, "CurrencyPacks")
	p.PacksHeader = find(p.PacksFrame, "Header")
	p.Left = find(p.Board, "Left")
	p.Back = need(p.Board, "Left.BackBtn")
	p.Right = find(p.Board, "Right")
	p.Toast = find(p.Board, "Toast")
	p.Fly = find(p.Board, "FlyLayer")
	p.Ring = find(p.Board, "FocusRing")
	self._p = p

	-- the cards (CONTRACT §3: Plate, Face { Art, Shade, Item }, Tag { Shape, Label }, Name, Sub, BuyBtn)
	local function card(frame: Instance, kind: string, index: number): any
		local key = (if kind == "Deal" then "Deal" else "Pack") .. index
		local face = find(frame, "Face")
		return {
			Key = key,
			Kind = kind,
			Index = index,
			Frame = frame,
			Face = face,
			Item = find(face, "Item"),
			Tag = find(frame, "Tag"),
			TagLabel = find(frame, "Tag.Label"),
			TagShape = find(frame, "Tag.Shape"),
			NameLabel = frame:FindFirstChild("Name"), -- a child named "Name" (never frame.Name: that's the string)
			Sub = find(frame, "Sub"),
			Button = need(frame, "BuyBtn"),
			PointerIn = false,
			Lift = anim(0),
			Press = press(),
			ItemPopAt = -1e9,
			ItemPop = T.Buy.ItemPop,
			TagPopAt = -1e9,
			FlipAt = nil,
			FlipView = nil,
			FlipSwapped = false,
		}
	end
	self._deals, self._packs, self._cards = {}, {}, {}
	for i = 1, 3 do
		local d = card(need(p.DealsFrame, "Card" .. i), "Deal", i)
		local k = card(need(p.PacksFrame, "Card" .. i), "Pack", i)
		self._deals[i], self._packs[i] = d, k
		self._cards[d.Key], self._cards[k.Key] = d, k
	end

	-- the counters (Right.Coins / Right.Gems: Icon, Holder, Count, PlusBtn, Gain)
	self._counters = {}
	for _, name in { "Coins", "Gems" } do
		local frame = find(p.Right, name)
		if frame ~= nil then
			self._counters[name] = {
				Name = name,
				Frame = frame,
				Icon = find(frame, "Icon"),
				Count = find(frame, "Count"),
				Plus = find(frame, "PlusBtn"),
				Gain = find(frame, "Gain"),
				From = nil :: number?,
				To = nil :: number?,
				At = -1e9,
				Spec = nil :: any,
				Shown = nil :: string?,
				BumpAt = -1e9,
				GainAt = -1e9,
				GainText = nil :: string?,
				Flying = nil :: any,
				Hold = nil :: number?,
				Hover = anim(0),
				Press = press(),
				Hot = false,
			}
		end
	end
	self._back = { Hover = anim(0), Press = press(), Hot = false }

	-- the tag looks (EPIC, NEW, POPULAR, BEST VALUE): Templates.Tags first (the import's library), then the cards' own;
	-- a new day's tag takes its look from them
	self._tagLooks = {}
	local function learn(label: Instance?, shape: Instance?, name: string?)
		local text = name or (if label ~= nil then Common.labelText(label) else nil)
		if type(text) ~= "string" or text == "" or self._tagLooks[text] ~= nil then
			return
		end
		local look: { [string]: any } = { TextColor3 = if textOf(label) then (label :: any).TextColor3 else nil }
		if shape ~= nil and (shape:IsA("ImageLabel") or shape:IsA("ImageButton")) then
			look.Image = shape.Image
			look.ImageColor3 = shape.ImageColor3
			look.ImageRectOffset = shape.ImageRectOffset
			look.ImageRectSize = shape.ImageRectSize
		end
		self._tagLooks[text] = look
	end
	local library = find(p.Templates, "Tags")
	if library ~= nil then
		for _, entry in library:GetChildren() do
			learn(entry:FindFirstChild("Label"), entry:FindFirstChild("Shape"), entry.Name)
		end
	end
	for _, c in self._cards do
		learn(c.TagLabel, c.TagShape, nil)
	end

	-- the movers' parents' design sizes are read now, from the authored template (before any layout)
	self._design = {}
	self._movers = {} :: { Mover }
	self._moverOf = {} :: { [Instance]: Mover }
end

function Binder._mover(self: any, part: any, restRot: number?, leftEdge: boolean?): Mover?
	local object = gui(part)
	if object == nil then
		return nil
	end
	local existing = self._moverOf[object]
	if existing ~= nil then
		return existing
	end
	local parent = object.Parent
	local size = if parent ~= nil then designSize(parent, self._p.Board, self._design) else Vector2.new(DESIGN_W, DESIGN_H)
	local m: Mover = {
		Part = object,
		Pose = poseOf(object),
		ParentW = math.max(size.X, 1e-3),
		ParentH = math.max(size.Y, 1e-3),
		RestRot = restRot,
		LeftEdge = leftEdge == true,
		Dx = 0,
		Dy = 0,
		S = 1,
		Sx = 1,
		Rot = restRot,
		LastS = 1,
		LastRot = if restRot ~= nil then restRot else object.Rotation,
		Wrote = false,
	}
	table.insert(self._movers, m)
	self._moverOf[object] = m
	return m
end

function Binder._buildLayout(self: any)
	local p = self._p
	-- every part that moves gets its mover (and so its Pose) before any layout or UiFx touches it
	local oldTilt = -(tonumber(switch(self.Gui, "OldPriceTilt")) or 8)
	self._mv = {
		Featured = self:_mover(p.Featured),
		FTag = self:_mover(p.FTag),
		Title = self:_mover(p.Title),
		Subtitle = self:_mover(p.Subtitle),
		Rarity = self:_mover(p.Rarity),
		Includes = self:_mover(p.Includes),
		Timer = self:_mover(p.Timer),
		Old = self:_mover(p.Old, oldTilt),
		Strike = self:_mover(p.Strike, nil, true),
		Discount = self:_mover(p.Discount),
		DealsHeader = self:_mover(p.DealsHeader),
		PacksHeader = self:_mover(p.PacksHeader),
		Refresh = self:_mover(p.Refresh),
		Back = self:_mover(p.Back),
		Board = self:_mover(p.Board),
		Toast = self:_mover(p.Toast),
	}
	for _, c in self._cards do
		c.Mover = self:_mover(c.Frame)
		c.FaceMover = self:_mover(c.Face)
		c.ItemMover = self:_mover(c.Item)
		c.TagMover = self:_mover(c.Tag)
	end
	for _, cn in self._counters do
		cn.Mover = self:_mover(cn.Frame)
		cn.IconMover = self:_mover(cn.Icon)
		cn.CountMover = self:_mover(cn.Count)
		cn.PlusMover = self:_mover(cn.Plus)
		cn.GainMover = self:_mover(cn.Gain)
	end
	-- the prices (the buttons rest flat: Rotation 0, D7)
	self._prices = {} :: { [string]: PriceRec }
	local function price(key: string, kind: string, button: GuiButton, c: any?)
		local rec: any = {
			Key = key,
			Kind = kind,
			Button = button,
			Mover = self:_mover(button, 0),
			Card = c,
			TurnTo = if kind == "Featured" then (T.Select.Turn.FeaturedTo or T.Select.Turn.To) else T.Select.Turn.To,
			State = "Buy",
			Hot = false,
			Hover = anim(0),
			Press = if c ~= nil then c.Press else press(), -- a card's price and face press together (D26)
			Sel = anim(0),
			SelFace = anim(0),
			Dark = anim(0),
			Wait = anim(0),
			Stamped = false,
			ShakeAt = -1e9,
			PopAt = -1e9,
			PopExtra = 0,
			GrantPending = false,
			Touch = nil,
		}
		self._prices[key] = rec
		if c ~= nil then
			c.Price = rec
		end
	end
	price("Featured", "Featured", p.FBuy, nil)
	for i = 1, 3 do
		price("Deal" .. i, "Deal", self._deals[i].Button, self._deals[i])
		price("Pack" .. i, "Pack", self._packs[i].Button, self._packs[i])
	end

	-- ShopLayout (device layouts) or the board as designed
	local Layout = if self._ctx.Layout == false then nil else (self._ctx.Layout or sibling("ShopLayout"))
	local layout: any = nil
	if type(Layout) == "table" and type(Layout.new) == "function" then
		local ok, result = pcall(Layout.new, p.Screen, {
			Motion = ShopMotion,
			Device = self._device,
			GetDevice = function(): string
				return self._device
			end,
			Viewport = self._ctx.Viewport,
			TenFoot = self._ctx.TenFoot,
			OnTouchArea = function(_plus: any, which: any)
				self:_activatePlus(if which == "Coins" or which == "Gems" then which else (if _plus ~= nil and _plus:FindFirstAncestor("Coins") then "Coins" else "Gems"), false)
			end,
		})
		if ok and type(result) == "table" then
			layout = result
		else
			warn("[ShopFinal] ShopLayout.new failed: " .. tostring(result))
		end
	end
	self._layoutReal = layout ~= nil
	if layout == nil then
		layout = NoLayout.new(p.Board)
		for _, m in self._movers do
			layout._rest[m.Part] = { m.Part.Position, m.Part.Size }
		end
	end
	self._layout = layout
end

-- the binder's own parts: the ✓ OWNED / SOON line of each price, the rolling texts' copies, the art hit areas, the
-- invisible selection image (the focus ring is ours)
function Binder._buildRuntime(self: any)
	local p = self._p
	local function keep(instance: Instance): Instance
		mark(instance)
		table.insert(self._runtime, instance)
		return instance
	end
	local blank = Instance.new("Frame")
	blank.Name = "ShopNoRing"
	blank.BackgroundTransparency = 1
	blank.BorderSizePixel = 0
	blank.Size = UDim2.fromScale(1, 1)
	keep(blank)
	blank.Parent = p.Templates or p.Screen
	self._blank = blank

	local function cleanCopy(label: TextLabel, name: string): TextLabel
		local copy = label:Clone()
		for _, child in copy:GetChildren() do
			if not (child:IsA("UIStroke") or child:IsA("UITextSizeConstraint") or child:IsA("UIGradient") or child:IsA("UIPadding")) then
				child:Destroy()
			end
		end
		copy.Name = name
		return copy
	end

	for _, rec in self._prices do
		local button = rec.Button
		local face = find(button, "Face")
		local selected = find(button, "SelectedFace")
		local owned = find(button, "OwnedFace")
		local label = textOf(find(button, "Label"))
		rec.Label = label
		if owned ~= nil and owned:IsA("GuiObject") then
			owned.Visible = true -- shown and hidden by its transparency from here
		end
		if selected ~= nil and selected:IsA("GuiObject") then
			selected.Visible = true
		end
		rec.Face = lookOf(face, "ImageTransparency", false)
		rec.SelectedFace = lookOf(selected, "ImageTransparency", true)
		rec.OwnedFace = lookOf(owned, "ImageTransparency", true)
		if label ~= nil then
			rec.PriceText = label.Text
			local state = cleanCopy(label, "StateLabel")
			state.Text = OWNED_TEXT
			state.TextColor3 = C.OwnedLabel
			state.ZIndex = label.ZIndex + 1
			state.Visible = true
			-- 0.72 x the price's text
			if state.TextScaled then
				local s = state.Size
				state.Size = UDim2.new(s.X.Scale, s.X.Offset, s.Y.Scale * STATE_TEXT_K, s.Y.Offset * STATE_TEXT_K)
				local limit = state:FindFirstChildOfClass("UITextSizeConstraint")
				if limit ~= nil then
					limit.MaxTextSize = math.max(1, math.floor(limit.MaxTextSize * STATE_TEXT_K + 0.5))
				end
			else
				state.TextSize = math.max(1, math.floor(state.TextSize * STATE_TEXT_K + 0.5))
			end
			for _, name in { "BaseTextSize", "BaseMaxTextSize" } do
				local base = state:GetAttribute(name)
				if type(base) == "number" then
					state:SetAttribute(name, base * STATE_TEXT_K)
				end
			end
			local baseSize = state:GetAttribute("BaseSize")
			if typeof(baseSize) == "UDim2" then
				state:SetAttribute("BaseSize", UDim2.new(baseSize.X.Scale, baseSize.X.Offset, baseSize.Y.Scale * STATE_TEXT_K, baseSize.Y.Offset * STATE_TEXT_K))
			end
			keep(state)
			state.Parent = label.Parent
			rec.StateLabel = state
			rec.LabelLook = lookOf(label, "TextTransparency", true)
			rec.StateLook = lookOf(state, "TextTransparency", true)
		end
	end

	-- M6: the rolling texts (ENDS IN on the Featured timer, REFRESH IN): two copies inside the label, clipped by it
	local function roll(label: any): any
		local text = textOf(label)
		if text == nil then
			return nil
		end
		text.ClipsDescendants = true
		local function copy(name: string): TextLabel
			local c = cleanCopy(text, name)
			for attr in c:GetAttributes() do
				c:SetAttribute(attr, nil)
			end
			c.AnchorPoint = Vector2.new(0.5, 0.5)
			c.Position = UDim2.fromScale(0.5, 0.5)
			c.Size = UDim2.fromScale(1, 1)
			c.Rotation = 0
			c.Visible = false
			c.ZIndex = text.ZIndex
			keep(c)
			c.Parent = text
			return c
		end
		local a, b = copy("RollOld"), copy("RollNew")
		return {
			Label = text,
			A = a,
			B = b,
			LookA = lookOf(a, "TextTransparency", true),
			LookB = lookOf(b, "TextTransparency", true),
			At = nil :: number?,
			To = text.Text,
			H = math.max(designSize(text, p.Board, self._design).Y, 1),
		}
	end
	self._rollEnds = roll(p.TimerLabel)
	self._rollRefresh = roll(p.Refresh)

	-- D8: the card art inspects (the Featured, the deals; packs have nothing to inspect)
	local function artHit(parent: any, key: string)
		if parent == nil then
			return
		end
		local hit = Instance.new("TextButton")
		hit.Name = "ArtHit"
		hit.AnchorPoint = Vector2.new(0.5, 0.5)
		hit.Position = UDim2.fromScale(0.5, 0.5)
		hit.Size = UDim2.fromScale(1, 1)
		hit.BackgroundTransparency = 1
		hit.BorderSizePixel = 0
		hit.Text = ""
		hit.AutoButtonColor = false
		hit.Selectable = false
		hit.ZIndex = 1
		hit:SetAttribute("Key", key)
		keep(hit)
		hit.Parent = parent
		self._artHits[key] = hit
	end
	self._artHits = {}
	artHit(p.FArt, "Featured")
	for _, c in self._deals do
		artHit(c.Face, c.Key)
	end

	-- the binder-faded parts that aren't prices
	self._toastLook = lookOf(p.Toast, "TextTransparency", true)
	self._toastBaseColor = if textOf(p.Toast) then (p.Toast :: any).TextColor3 else nil
	if gui(p.Toast) ~= nil then
		p.Toast.Visible = false
	end
	for _, cn in self._counters do
		cn.GainLook = lookOf(cn.Gain, "TextTransparency", true)
		if gui(cn.Gain) ~= nil then
			cn.Gain.Visible = false
		end
		cn.Shown = Common.labelText(cn.Count)
	end
	-- the focus ring: the ring frame and every part in it (the white UIStroke, the green Glow band: frames, pictures and
	-- their strokes), each faded from its authored look
	local ring = p.Ring
	self._ringLooks = {}
	if ring ~= nil then
		local parts: { Instance } = { ring }
		for _, child in ring:GetDescendants() do
			if child:IsA("GuiObject") then
				table.insert(parts, child)
			end
		end
		for _, part in parts do
			local prop = if part:IsA("ImageLabel") or part:IsA("ImageButton") then "ImageTransparency" else "BackgroundTransparency"
			local look = lookOf(part, prop, false) :: Look
			for _, s in look.Strokes do
				s.Base = shownBase(s.Stroke.Transparency)
			end
			table.insert(self._ringLooks, look)
		end
		ring.Visible = false
	end
	self._ringA = anim(0)
	self._ringTarget = nil :: GuiObject?
	self._ringFrom = nil :: { number }?
	self._ringAt = -1e9
	self._ringBox = nil :: { number }?
end

-- the fade branches (PLAN §5 M1 / M9): the background, the board, the Featured card and its parts, headers, REFRESH IN,
-- each card with its item / tag / price, the counters, BACK
function Binder._buildFader(self: any)
	local p = self._p
	local F = newFader()
	-- binder-owned (and ShopInk-owned) parts are never touched by the fader
	local function skip(object: Instance?)
		if object ~= nil then
			F.Skip[object] = true
		end
	end
	for _, rec in self._prices do
		skip(find(rec.Button, "Face"))
		skip(find(rec.Button, "SelectedFace"))
		skip(find(rec.Button, "OwnedFace"))
		skip(find(rec.Button, "Splat"))
		skip(rec.Label)
		skip(rec.StateLabel)
	end
	for _, r in { self._rollEnds, self._rollRefresh } do
		skip(r.A)
		skip(r.B)
	end
	for _, cn in self._counters do
		skip(cn.Gain)
	end
	skip(p.Toast)
	skip(p.Ring)
	skip(p.Fly)
	skip(p.Templates)
	skip(self._blank)
	local nodes: { [string]: FadeNode? } = {}
	nodes.Background = addNode(F, "Background", p.Background, nil)
	nodes.Board = addNode(F, "Board", p.Board, nil)
	nodes.Behind = addNode(F, "SplatsBehind", p.SplatsBehind, nodes.Board)
	nodes.Featured = addNode(F, "Featured", p.Featured, nodes.Board)
	for _, name in { "FTag", "Title", "Subtitle", "Rarity", "Includes", "Timer", "Old", "Discount" } do
		nodes[name] = addNode(F, name, p[name], nodes.Featured)
	end
	nodes.FBuy = addNode(F, "FBuy", p.FBuy, nodes.Featured)
	nodes.DealsHeader = addNode(F, "DealsHeader", p.DealsHeader, nodes.Board)
	nodes.PacksHeader = addNode(F, "PacksHeader", p.PacksHeader, nodes.Board)
	nodes.Refresh = addNode(F, "Refresh", p.Refresh, nodes.Board)
	for _, c in self._cards do
		c.Node = addNode(F, c.Key, c.Frame, nodes.Board)
		c.ItemNode = addNode(F, c.Key .. ".Item", c.Item, c.Node)
		c.TagNode = addNode(F, c.Key .. ".Tag", c.Tag, c.Node)
		c.Price.Node = addNode(F, c.Key .. ".Price", c.Button, c.Node)
	end
	self._prices.Featured.Node = nodes.FBuy :: any
	for _, cn in self._counters do
		cn.Node = addNode(F, cn.Name, cn.Frame, nodes.Board)
	end
	nodes.Back = addNode(F, "Back", p.Back, nodes.Board)
	self._nodes = nodes
	self._fader = F
	scan(F, self.Gui, nil)
end

function Binder._buildInk(self: any)
	local Ink = if self._ctx.Ink == false then nil else (self._ctx.Ink or sibling("ShopInk"))
	local ink: any = nil
	if type(Ink) == "table" and type(Ink.new) == "function" then
		local ok, result = pcall(Ink.new, self._p.Screen, ShopMotion, { Gui = self.Gui, Seed = self._ctx.Seed })
		if ok and type(result) == "table" then
			ink = result
		else
			warn("[ShopFinal] ShopInk.new failed: " .. tostring(result))
		end
	end
	self._inkReal = ink ~= nil
	self._ink = ink or NoInk.new()
end

----------------------------------------------------------------------------------------------------------- calls out
function Binder._note(self: any, name: string)
	self._calls[name] = (self._calls[name] or 0) + 1
end

-- a ShopInk / ShopLayout call: contained (a failing method warns once and the screen carries on)
function Binder._inkCall(self: any, method: string, ...: any): boolean
	local ink = self._ink
	local fn = ink[method]
	if type(fn) ~= "function" then
		return false
	end
	if method ~= "Step" then
		self:_note("Ink" .. method) -- Inspect().Calls.InkStamp etc. (specs)
	end
	local ok, problem = pcall(fn, ink, ...)
	if not ok and not self._failed["Ink" .. method] then
		self._failed["Ink" .. method] = true
		warn("[ShopFinal] ShopInk:" .. method .. " failed: " .. tostring(problem))
	end
	return ok
end

function Binder._layoutCall(self: any, method: string, ...: any): (boolean, any)
	local layout = self._layout
	local fn = layout[method]
	if type(fn) ~= "function" then
		return false, nil
	end
	local ok, result = pcall(fn, layout, ...)
	if not ok and not self._failed["Layout" .. method] then
		self._failed["Layout" .. method] = true
		warn("[ShopFinal] ShopLayout:" .. method .. " failed: " .. tostring(result))
	end
	return ok, result
end

-- a ShopController action (OnBuy, OnInspect, OnPlus, OnBack): contained; returns (called, result)
function Binder._ctlCall(self: any, name: string, ...: any): (boolean, any)
	local fn = self._ctl[name]
	if type(fn) ~= "function" then
		return false, nil
	end
	self:_note(name)
	local ok, result = pcall(fn, ...)
	if not ok then
		if not self._failed["Ctl" .. name] then
			self._failed["Ctl" .. name] = true
			warn("[ShopFinal] ShopController " .. name .. " failed: " .. tostring(result))
		end
		return true, nil
	end
	return true, result
end

function Binder._bindController(self: any)
	if self._ctlBound or self._destroyed then
		return
	end
	local controller = self._ctx.ShopController
	if controller == false then
		return
	end
	if controller == nil then
		local module = Controllers:FindFirstChild("ShopController")
		if module == nil or not module:IsA("ModuleScript") then
			return -- not in this place (yet): Open tries again
		end
		local ok, result = pcall(require, module)
		if not ok then
			if not self._failed.Controller then
				self._failed.Controller = true
				warn("[ShopFinal] ShopController failed to load: " .. tostring(result))
			end
			return
		end
		controller = result
	end
	if type(controller) ~= "table" or type(controller.Bind) ~= "function" then
		return
	end
	local ok, result = pcall(controller.Bind, controller, self)
	if not ok then
		-- (2026-11-12, audit client_ui_lobby#23) not bound: the next Open tries again (the flag used to be set first, so
		-- one Bind error left the shop selling nothing with frozen counters)
		if not self._failed.Bind then
			self._failed.Bind = true
			warn("[ShopFinal] ShopController:Bind failed: " .. tostring(result))
		end
		return
	end
	self._ctlBound = true
	if type(result) == "table" then
		self:SetActions(result)
	end
end

function Binder.SetActions(self: any, actions: any)
	if type(actions) ~= "table" then
		return
	end
	for _, name in { "OnBuy", "OnInspect", "OnPlus", "OnBack" } do
		if type(actions[name]) == "function" then
			self._ctl[name] = actions[name]
		end
	end
end

-- runs `fn` when the clock reaches `when` (Step order; Open / close / Destroy drop what is left)
function Binder._at(self: any, when: number, fn: () -> ())
	table.insert(self._due, { At = when, Fn = fn })
end

function Binder._runDue(self: any, t: number)
	local due = self._due
	if #due == 0 then
		return
	end
	local ready = {}
	local i = 1
	while i <= #due do
		if due[i].At <= t then
			table.insert(ready, table.remove(due, i))
		else
			i += 1
		end
	end
	table.sort(ready, function(a: any, b: any): boolean
		return a.At < b.At
	end)
	for _, item in ready do
		local ok, problem = pcall(item.Fn)
		if not ok then
			warn("[ShopFinal] a timed step failed: " .. tostring(problem))
		end
	end
end

----------------------------------------------------------------------------------------------------------- input
function Binder._wireButtons(self: any)
	local p = self._p
	local function wire(button: GuiButton?, options: { [string]: any }, onActivated: () -> (), onVisual: ((string) -> ())?)
		if button == nil then
			return
		end
		poseOf(button)
		local opts = { HoverScale = 1, PressScale = 1, SelectionRing = false, Drips = false }
		for k, v in options do
			(opts :: any)[k] = v
		end
		local ok, handle = pcall(UiFx.Button, button, opts)
		poseOf(button) -- UiFx's UiFxScale stays after the Pose
		button.SelectionImageObject = self._blank
		if not ok or handle == nil then
			warn("[ShopFinal] UiFx.Button failed on " .. button:GetFullName() .. ": " .. tostring(handle))
			table.insert(self._connections, (button :: any).Activated:Connect(onActivated))
			return
		end
		table.insert(self._connections, handle.Activated:Connect(onActivated))
		if onVisual ~= nil then
			table.insert(self._connections, handle.StateChanged:Connect(onVisual))
		end
	end
	-- the prices: hover / press from UiFx's states, a click = D7 + the buy
	for _, rec in self._prices do
		local button = rec.Button
		wire(button, {}, function()
			self:_onPriceActivated(rec)
		end, function(visual: string)
			self:_onPriceVisual(rec, visual)
		end)
		self:_touchGuard(rec, button)
	end
	-- the card art: hover the card, click / tap = Inspect (D8)
	for key, hit in self._artHits do
		table.insert(self._connections, hit.Activated:Connect(function()
			if self:_guardTap(hit) then
				self:_inspect(key)
			end
		end))
		self:_touchGuard(nil, hit)
	end
	for _, c in self._cards do
		local frame = gui(c.Frame)
		if frame ~= nil then
			table.insert(self._connections, frame.MouseEnter:Connect(function()
				c.PointerIn = self._device ~= "Touch"
			end))
			table.insert(self._connections, frame.MouseLeave:Connect(function()
				c.PointerIn = false
			end))
		end
	end
	-- BACK: the same path as Esc / B / Backspace
	wire(p.Back, { Sound = UiFx.Sounds.Back }, function()
		self:_activateBack()
	end, function(visual: string)
		self:_onSimpleVisual(self._back, visual)
	end)
	-- "+" (D11: CURRENCY PACKS)
	for name, cn in self._counters do
		wire(cn.Plus, {}, function()
			self:_activatePlus(name, true)
		end, function(visual: string)
			self:_onSimpleVisual(cn, visual)
		end)
	end
end

-- touch: remember where a finger went down; a drag (the touch row's scroll) is not a tap
function Binder._touchGuard(self: any, rec: any, button: GuiObject)
	local state = { Pos = nil :: Vector3?, Canvas = nil :: Vector2?, Scroller = nil :: ScrollingFrame?, Dragged = false }
	self._guards = self._guards or {}
	self._guards[button] = state
	if rec ~= nil then
		rec.Touch = state
	end
	table.insert(self._connections, button.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			state.Pos = input.Position
			state.Dragged = false
			local scroller = button:FindFirstAncestorWhichIsA("ScrollingFrame")
			state.Scroller = scroller
			state.Canvas = if scroller ~= nil then scroller.CanvasPosition else nil
		end
	end))
	table.insert(self._connections, button.InputChanged:Connect(function(input: InputObject)
		local start = state.Pos
		if input.UserInputType == Enum.UserInputType.Touch and start ~= nil then
			if (Vector2.new(input.Position.X, input.Position.Y) - Vector2.new(start.X, start.Y)).Magnitude > TAP_SLOP then
				state.Dragged = true
			end
		end
	end))
end

-- false when the activation ended a drag of the touch row (then nothing happens)
function Binder._guardTap(self: any, button: GuiObject): boolean
	local state = self._guards and self._guards[button]
	if state == nil or state.Pos == nil then
		return true
	end
	local dragged = state.Dragged
	local scroller, canvas = state.Scroller, state.Canvas
	if scroller ~= nil and canvas ~= nil and (scroller.CanvasPosition - canvas).Magnitude > 2 then
		dragged = true
	end
	state.Pos, state.Canvas, state.Scroller, state.Dragged = nil, nil, nil, false
	return not dragged
end

function Binder._onPriceVisual(self: any, rec: any, visual: string)
	local t = self._t
	local wasDown = rec.Press.DownAt > rec.Press.UpAt and rec.Press.DownAt > -1e8
	rec.Hot = (visual == "Hot" or visual == "Pressed") and self._device ~= "Touch"
	if visual == "Pressed" then
		if self:_interactive() then
			rec.Press.DownAt = t
			rec.Press.UpAt = -1e9
		end
	elseif wasDown then
		rec.Press.UpAt = t
	end
end

function Binder._onSimpleVisual(self: any, holder: any, visual: string)
	local t = self._t
	local p = holder.Press
	local wasDown = p.DownAt > p.UpAt and p.DownAt > -1e8
	holder.Hot = (visual == "Hot" or visual == "Pressed") and self._device ~= "Touch"
	if visual == "Pressed" then
		if self:_interactive() then
			p.DownAt = t
			p.UpAt = -1e9
		end
	elseif wasDown then
		p.UpAt = t
	end
end

-- a pointer press already animated this activation (held), else play a tap (pad A, keys, specs)
local function pressedRecently(p: Press, t: number): boolean
	return p.DownAt > -1e8 and t - p.DownAt < 1.5 and p.UpAt >= p.DownAt
end

function Binder._interactive(self: any): boolean
	return self._phase == "Shown" or self._phase == "Opening"
end

function Binder._live(self: any): boolean
	return self._phase == "Shown" or self._phase == "Opening"
end

function Binder._onPriceActivated(self: any, rec: any)
	if not self:_guardTap(rec.Button) then
		return
	end
	self:_activatePrice(rec, pressedRecently(rec.Press, self._t))
end

-- D7 + M3 + M4: the click on a price
function Binder._activatePrice(self: any, rec: any, fromPointer: boolean?)
	if not self:_interactive() then
		return
	end
	local t = self._t
	if not fromPointer then
		tap(rec.Press, t)
	end
	self:_note("Click:" .. rec.Key)
	local state = rec.State
	if state == "Owned" or state == "Soon" then
		-- (2026-11-12, audit client_ui_lobby#15) 0.3 s per price between these answers (no purchase guard covers them)
		if t - (rec.NoticeAt or -math.huge) < 0.3 then
			return
		end
		rec.NoticeAt = t
	end
	if state == "Owned" then
		self:_ctlCall("OnBuy", rec.Key) -- the controller says it is owned (a notice)
		return
	end
	if state == "Soon" then
		local called = self:_ctlCall("OnBuy", rec.Key) -- the controller answers Purchase(key, "Soon")
		if not called then
			self:_soon(rec)
		end
		return
	end
	local open = self._purchase
	if open ~= nil then
		return -- one purchase at a time (Roblox's prompt covers the screen anyway)
	end
	self:_inkCall("Press", rec.Button) -- I3: the yellow burst from the left end
	self:_select(rec)
	animTo(rec.Wait, 1, t, T.Buy.Dim)
	self._purchase = { Key = rec.Key, Phase = "Clicked", At = t }
	local called = self:_ctlCall("OnBuy", rec.Key)
	if not called then
		-- nothing sells in this place (no ShopController): back to flat once the prompt would have opened
		local key = rec.Key
		self:_at(t + T.Select.PromptDelay, function()
			local p = self._purchase
			if p ~= nil and p.Key == key and p.Phase == "Clicked" then
				self:Purchase(key, "Cancelled", { Reason = "NoController" })
			end
		end)
	end
end

-- the SelectedBuy look (D7): the turn, the halftone face, the price's own splat stamps (I14, ShopInk)
function Binder._select(self: any, rec: any)
	if tostring(switch(self.Gui, "SelectOn")) == "None" then
		return
	end
	local t = self._t
	animTo(rec.Sel, 1, t, T.Select.Turn)
	animTo(rec.SelFace, 1, t, T.Select.Face)
	if switch(self.Gui, "SelectSplat") ~= false and not rec.Stamped then
		rec.Stamped = true
		self:_inkCall("Stamp", rec.Button)
	end
end

-- back to flat (cancel, a pack bought, a flip): 0.10 s Quad Out; the splat dries (0.20 s, or `dry` seconds)
function Binder._unselect(self: any, rec: any, dry: number?, spec: any?)
	local t = self._t
	if switch(self.Gui, "RestSelected") == true and rec.State ~= "Owned" then
		return -- round 2's rule: every price rests selected
	end
	local s = spec or T.Select.Unturn
	animTo(rec.Sel, 0, t, s)
	animTo(rec.SelFace, 0, t, s)
	if rec.Stamped then
		rec.Stamped = false
		self:_inkCall("Dry", rec.Button, dry or T.Select.Dry.Time)
	end
end

-- M5: SOON shakes +-7 px (3 swings, 0.25 s) with ShopInk's grey flick (E5)
function Binder._soon(self: any, rec: any)
	rec.ShakeAt = self._t
	self:_inkCall("Deny", rec.Button, false)
	UiFx.PlaySound(UiFx.Sounds.Error)
end

function Binder._activateBack(self: any)
	if not self:_interactive() then
		return
	end
	local t = self._t
	local b = self._back
	if not pressedRecently(b.Press, t) then
		tap(b.Press, t)
	end
	self:_inkCall("Press", self._p.Back) -- I3: red from the left end
	self:HandleBack()
end

-- D11: "+" points at CURRENCY PACKS (the controller decides; alone, the binder points itself)
function Binder._activatePlus(self: any, which: string, fromButton: boolean?)
	if not self:_interactive() then
		return
	end
	local cn = self._counters[which]
	if cn == nil then
		return
	end
	local t = self._t
	if not (fromButton and pressedRecently(cn.Press, t)) then
		tap(cn.Press, t)
	end
	if cn.Plus ~= nil then
		self:_inkCall("Press", cn.Plus)
	end
	self._plusAt = t
	local called = self:_ctlCall("OnPlus", which)
	if not called then
		self:PointAtPacks()
	end
end

function Binder._inspect(self: any, key: string)
	if not self:_interactive() then
		return
	end
	UiFx.PlaySound(UiFx.Sounds.Click)
	self:_ctlCall("OnInspect", key)
end

-- M12: the gamepad graph (PLAN §6): ▶ from the Featured to DAILY DEALS, ◀ ▶ along a row, ▲ ▼ between the rows,
-- ◀ from a first card back to the Featured, ▲ from DAILY DEALS to the gem "+"
function Binder._linkGraph(self: any)
	local P = self._prices
	local F = P.Featured.Button
	local D = { P.Deal1.Button, P.Deal2.Button, P.Deal3.Button }
	local K = { P.Pack1.Button, P.Pack2.Button, P.Pack3.Button }
	local coins = self._counters.Coins and self._counters.Coins.Plus
	local gems = self._counters.Gems and self._counters.Gems.Plus
	local back = self._p.Back
	local function link(from: any, dir: string, to: any)
		if from ~= nil and to ~= nil then
			(from :: any)["NextSelection" .. dir] = to
		end
	end
	link(F, "Right", D[1])
	link(F, "Down", back)
	for i = 1, 3 do
		link(D[i], "Left", if i == 1 then F else D[i - 1])
		link(D[i], "Right", D[i + 1])
		link(D[i], "Down", K[i])
		link(D[i], "Up", gems)
		link(K[i], "Left", if i == 1 then F else K[i - 1])
		link(K[i], "Right", K[i + 1])
		link(K[i], "Up", D[i])
		link(K[i], "Down", back)
	end
	link(gems, "Down", D[3])
	link(gems, "Left", coins)
	link(coins, "Right", gems)
	link(coins, "Down", D[2])
	link(back, "Up", F)
	link(back, "Right", K[1])
	-- the keys of the selectable parts (the ring and the pad focus)
	self._focusKeys = { [F] = "Featured" }
	for i = 1, 3 do
		self._focusKeys[D[i]] = "Deal" .. i
		self._focusKeys[K[i]] = "Pack" .. i
	end
	if coins ~= nil then
		self._focusKeys[coins] = "Coins"
	end
	if gems ~= nil then
		self._focusKeys[gems] = "Gems"
	end
	self._focusKeys[back] = "Back"
end

function Binder._wireInput(self: any)
	table.insert(self._connections, GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		self._focusOverride = nil
	end))
	table.insert(self._connections, self.Gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not self.Gui.Enabled then
			self:_bindPad(false)
			self:_clearHover()
		end
	end))
	if self.Gui:IsA("ScreenGui") then
		table.insert(self._connections, (self.Gui :: any):GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if self._layoutReal then
				self:_refit()
			end
		end))
	end
end

function Binder._detectDevice(self: any)
	if self._ctx.Device ~= nil then
		return -- given (specs, previews): kept until SetDevice
	end
	local module = Controllers:FindFirstChild("InputController")
	if module == nil or not module:IsA("ModuleScript") or Players.LocalPlayer == nil then
		return
	end
	local ok, input = pcall(require, module)
	if not ok or type(input) ~= "table" then
		return
	end
	local okDevice, device = pcall(function(): any
		return input:GetDevice()
	end)
	if okDevice and type(device) == "string" then
		self._device = DEVICES[device] or self._device
	end
	local changed = input.DeviceChanged
	if changed ~= nil and type(changed.Connect) == "function" then
		local okConnect, connection = pcall(function(): any
			return changed:Connect(function(next: any)
				self:SetDevice(next)
			end)
		end)
		if okConnect and connection ~= nil then
			table.insert(self._connections, connection)
		end
	end
end

-- Y inspects the focused Featured / deal (D8); only while the Shop is up, and only with a player (not in specs)
function Binder._bindPad(self: any, on: boolean)
	if on == self._padBound or Players.LocalPlayer == nil then
		return
	end
	self._padBound = on
	if not on then
		ContextActionService:UnbindAction(PAD_ACTION)
		return
	end
	ContextActionService:BindActionAtPriority(PAD_ACTION, function(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin or not self:_interactive() then
			return Enum.ContextActionResult.Pass
		end
		local key = self:_focusKey()
		if key == "Featured" or (type(key) == "string" and string.sub(key, 1, 4) == "Deal") then
			self:_inspect(key :: string)
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, PAD_PRIORITY, Enum.KeyCode.ButtonY)
end

-- the focused button: a spec's override, else the engine's selection when it is one of ours
function Binder._focusButton(self: any): GuiObject?
	local override = self._focusOverride
	if override ~= nil then
		return override
	end
	local selected = GuiService.SelectedObject
	if selected ~= nil and self._focusKeys[selected] ~= nil then
		return selected
	end
	return nil
end

function Binder._focusKey(self: any): string?
	local button = self:_focusButton()
	return if button ~= nil then self._focusKeys[button] else nil
end

-- every look the binder fades itself is written again on the next render (UiScreens' transitions may have written theirs)
function Binder._dirtyLooks(self: any)
	local function dirty(l: Look?)
		if l ~= nil then
			l.Last = -1
		end
	end
	for _, rec in self._prices do
		dirty(rec.Face)
		dirty(rec.SelectedFace)
		dirty(rec.OwnedFace)
		dirty(rec.LabelLook)
		dirty(rec.StateLook)
	end
	for _, r in { self._rollEnds, self._rollRefresh } do
		dirty(r.LookA)
		dirty(r.LookB)
	end
	for _, cn in self._counters do
		dirty(cn.GainLook)
	end
	dirty(self._toastLook)
	for _, l in self._ringLooks do
		dirty(l)
	end
end

function Binder._clearHover(self: any)
	for _, rec in self._prices do
		rec.Hot = false
	end
	for _, c in self._cards do
		c.PointerIn = false
	end
	for _, cn in self._counters do
		cn.Hot = false
	end
	self._back.Hot = false
end

----------------------------------------------------------------------------------------------------------- layout
function Binder._refit(self: any)
	self:_layoutCall("Apply")
	if atRest(self._fader) then
		scan(self._fader, self.Gui, nil) -- parts a layout made since (the touch row's ends, the bar): theirs to fade too
	end
end

function Binder._px(self: any): number
	local ok, px = self:_layoutCall("Px")
	if ok and type(px) == "number" and px > 0 then
		return px
	end
	local h = self._p.Board.AbsoluteSize.Y
	return if h > 1 then h / DESIGN_H else 1
end

function Binder._rest(self: any, part: GuiObject): (UDim2, UDim2)
	local layout = self._layout
	local ok, position, size = pcall(layout.Rest, layout, part)
	if ok and typeof(position) == "UDim2" and typeof(size) == "UDim2" then
		return position, size
	end
	return part.Position, part.Size
end

function Binder._touchMode(self: any): boolean
	local ok, mode = self:_layoutCall("Mode")
	return ok and (mode == "Phone" or mode == "Tablet")
end

-- design px -> the parent's Scale (ShopLayout's Px: GUI px per layout px; the parent's drawn size); unlaid (a spec in
-- ServerStorage): the parent's authored design size
function Binder._offset(self: any, m: Mover, dx: number, dy: number): (number, number)
	if dx == 0 and dy == 0 then
		return 0, 0
	end
	local parent = m.Part.Parent
	local w, h = 0, 0
	if parent ~= nil and parent:IsA("ScrollingFrame") then
		local canvas = parent.AbsoluteCanvasSize
		w, h = canvas.X, canvas.Y
	elseif parent ~= nil and parent:IsA("GuiObject") then
		local size = parent.AbsoluteSize
		w, h = size.X, size.Y
	end
	if w > 1 and h > 1 then
		local px = self._pxNow or 1
		return dx * px / w, dy * px / h
	end
	return dx / m.ParentW, dy / m.ParentH
end

function Binder._commit(self: any, m: Mover)
	local part = m.Part
	local pose = m.Pose
	if pose ~= nil and math.abs(m.S - m.LastS) > 1e-4 then
		pose.Scale = m.S
		m.LastS = m.S
	end
	local rot = m.Rot
	if rot ~= nil and math.abs(rot - m.LastRot) > 1e-3 then
		part.Rotation = rot
		m.LastRot = rot
	end
	local moving = m.Dx ~= 0 or m.Dy ~= 0 or m.Sx ~= 1
	if not moving and not m.Wrote then
		return
	end
	local position, size = self:_rest(part)
	if moving then
		local ox, oy = self:_offset(m, m.Dx, m.Dy)
		if m.Sx ~= 1 then
			local rest = size
			size = UDim2.new(rest.X.Scale * m.Sx, rest.X.Offset * m.Sx, rest.Y.Scale, rest.Y.Offset)
			if m.LeftEdge then
				local ax = part.AnchorPoint.X
				ox -= ax * rest.X.Scale * (1 - m.Sx)
				position = position - UDim2.fromOffset(ax * rest.X.Offset * (1 - m.Sx), 0)
			end
		end
		position = position + UDim2.fromScale(ox, oy)
	end
	if part.Position ~= position then
		part.Position = position
	end
	if part.Size ~= size then
		part.Size = size
	end
	m.Wrote = moving
end

----------------------------------------------------------------------------------------------------------- API (V1)
function Binder.Open(self: any, view: any)
	self._serial += 1
	if self._phase ~= "Shown" and self._phase ~= "Opening" then
		self:_toRest()
	end
	self._phase = "Shown"
	self:_clearHover()
	self:_bindController()
	self:_refit()
	self:_dataCounters(view, false)
	self:_bindPad(true)
	self:_dirtyLooks()
	self:_render(self._t)
end

function Binder.Refresh(self: any, view: any)
	self:_dataCounters(view, true)
end

-- LobbyController's view: Data.Coins / Data.Gems feed the counters (E7)
function Binder._dataCounters(self: any, view: any, animate: boolean)
	-- (lead, 2026-11-05 live playtest) with ShopController bound, its SetCounters own the counters: they hold a pending
	-- purchase's gems until the flight lands (E6 / E7). LobbyController's Refresh on every profile change showed them at
	-- once, then the landing gems counted them again (1,070 -> 1,570 -> 1,884 -> 1,570).
	if animate and self._ctlBound == true then
		return
	end
	local data = if type(view) == "table" then view.Data else nil
	if type(data) ~= "table" then
		return
	end
	local coins = if type(data.Coins) == "number" then data.Coins else nil
	local gems = if type(data.Gems) == "number" then data.Gems else nil
	if animate then
		self:SetCounters(coins, gems)
	else
		self:_setCounter("Coins", coins, false)
		self:_setCounter("Gems", gems, false)
	end
end

function Binder.SelectTab(_self: any, _category: any) end
function Binder.CycleTab(_self: any, _direction: any) end
function Binder.CycleSkin(_self: any): boolean
	return false
end
function Binder.Select(_self: any, _itemId: any, _skinId: any) end
function Binder.GetSelection(_self: any): any
	return nil
end
function Binder.SetInkColor(_self: any, _color: any) end

function Binder.GetDefault(self: any): GuiObject?
	return self._prices.Featured.Button
end

-- everything back at rest at once (a new open after a close, Destroy)
function Binder._toRest(self: any)
	self._introAt = nil
	self._introSerial += 1
	self._closeAt = nil
	self._closeDone = nil
	table.clear(self._due)
	self._pointPending = false
	self._pointAt = nil
	self._headerPopAt = -1e9
	for _, node in self._fader.Nodes do
		node.Alpha = 1
	end
	dirtyAll(self._fader)
	for _, c in self._cards do
		if c.FlipAt ~= nil then
			if not c.FlipSwapped and c.FlipView ~= nil then
				self:_fillCard(c, c.FlipView, false)
			end
			c.FlipAt, c.FlipView, c.FlipSwapped = nil, nil, false
		end
		animSet(c.Lift, 0)
	end
	for _, rec in self._prices do
		animSet(rec.Hover, 0)
		rec.ShakeAt = -1e9
		rec.PopAt = -1e9
	end
	for _, r in { self._rollEnds, self._rollRefresh } do
		if r ~= nil and r.At ~= nil then
			r.At = nil
			setText(r.Label, r.To)
			r.A.Visible = false
			r.B.Visible = false
		end
	end
	animSet(self._ringA, 0)
	self._ringTarget = nil
	self:_inkCall("Clear")
end

----------------------------------------------------------------------------------------------------------- M1 / M9
function Binder.PlayIntro(self: any)
	if self._destroyed then
		return
	end
	local t = self._t
	if self._phase ~= "Shown" and self._phase ~= "Opening" then
		self:_toRest()
	end
	-- no wipe (coming back from the Inspect room): UiScreens' Pop still runs; stop it as a "None" show would, and the
	-- background fades in with M1 (T.Open.Background: "only when no wipe covers the open")
	local noWipe = false
	local transitions = self:_transitions()
	if transitions ~= nil then
		local ok, running = pcall(transitions.IsRunning, self.Gui)
		if ok and running == true then
			pcall(transitions.Cancel, self.Gui)
			pcall(transitions.SetVisibility, self.Gui, 1)
			noWipe = true
		end
	end
	self._noWipe = noWipe or self._ctx.NoWipe == true
	self._introSerial += 1
	local serial = self._introSerial
	self._introAt = t
	self._closeAt = nil
	self._phase = "Opening"
	self:_clearHover()
	animSet(self._ringA, 0)
	self._ringTarget = nil
	dirtyAll(self._fader)
	self:_dirtyLooks()
	local start = t + T.Open.Start
	self:_at(start, function()
		if self._introSerial == serial then
			self:_inkCall("Open") -- I1 (+ I12 when RestSelected); its delays count from here
		end
	end)
	if self._p.Discount ~= nil then
		self:_at(start + T.Open.StickerStamp, function()
			if self._introSerial == serial and self:_live() then
				self:_inkCall("Sticker", self._p.Discount) -- I9
			end
		end)
	end
	if switch(self.Gui, "RestSelected") == true then
		local spec = T.Open.RestSelect
		self:_at(start + (spec.FeaturedDelay or 0.36), function()
			if self._introSerial == serial then
				self:_restSelect(self._prices.Featured)
			end
		end)
		for _, c in self._cards do
			local base = if c.Kind == "Deal" then T.Open.CardDelays.DailyDeals else T.Open.CardDelays.CurrencyPacks
			local cardStart = base + T.Open.CardFade.Stagger * (c.Index - 1)
			self:_at(start + cardStart + (spec.Delay or 0.16), function()
				if self._introSerial == serial then
					self:_restSelect(c.Price)
				end
			end)
		end
	end
	self:_bindPad(true)
	self:_render(t) -- the closed pose this frame: never a frame of the rest look
	self:_note("PlayIntro")
end

-- RestSelected (round 2): the price turns in quietly; ShopInk's Open stamps its splat (I12)
function Binder._restSelect(self: any, rec: any)
	if rec.State == "Owned" then
		return
	end
	local t = self._t
	animTo(rec.Sel, 1, t, T.Open.RestSelect)
	animTo(rec.SelFace, 1, t, T.Select.Face)
	rec.Stamped = true
end

function Binder._transitions(self: any): any
	if self._transitionsModule ~= nil then
		return if self._transitionsModule == false then nil else self._transitionsModule
	end
	local screens = Controllers:FindFirstChild("UiScreens")
	local module = if screens ~= nil then screens:FindFirstChild("Transitions") else nil
	local result: any = false
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, loaded = pcall(require, module)
		if ok and type(loaded) == "table" then
			result = loaded
		end
	end
	self._transitionsModule = result
	return if result == false then nil else result
end

local function introEnd(): number
	local O = T.Open
	local function e(spec: any, extra: number?, index: number?): number
		return (spec.Delay or 0) + (extra or 0) + (spec.Stagger or 0) * ((index or 1) - 1) + spec.Time
	end
	local last = 0
	local function take(v: number)
		if v > last then
			last = v
		end
	end
	take(e(O.FeaturedSlide))
	take(e(O.FeaturedFade))
	take(e(O.TagScale))
	take(e(O.TagScale, O.RarityDelay - (O.TagScale.Delay or 0)))
	for _, d in O.TextDelays do
		take(e(O.TextFade, d))
		take(e(O.TextRise, d))
	end
	take(e(O.OldTilt))
	take(e(O.Strike))
	take(e(O.PriceScale))
	take(e(O.StickerScale))
	for _, d in O.HeaderDelays do
		take(e(O.HeaderSlide, d))
	end
	take(e(O.RefreshFade))
	for _, base in O.CardDelays do
		local cardStart = base + O.CardFade.Stagger * 2
		take(e(O.CardRise, base, 3))
		for _, spec in { O.FaceSettle, O.ItemScale, O.CardTagScale, O.CardPriceScale } do
			take(e(spec, cardStart))
		end
	end
	take(e(O.CounterRise, O.CounterDelay, 2))
	take(e(O.BackSlide))
	take(e(O.FocusRing))
	take(e(O.Background))
	return last
end
local INTRO_END = introEnd()

function Binder.PlayClose(self: any, onDone: (() -> ())?)
	if self._phase == "Closing" then
		return -- the first close's onDone stands
	end
	if self._phase ~= "Shown" and self._phase ~= "Opening" then
		if onDone ~= nil then
			task.defer(onDone)
		end
		return
	end
	local t = self._t
	self._introAt = nil -- an open still under way ends where it is: everything in, then the close
	self._introSerial += 1
	self._phase = "Closing"
	self._closeAt = t
	self._closeDone = onDone
	self._pointPending = false
	self:_clearHover()
	self:_inkCall("Close", T.Close.Total) -- I11: the ink dries with the screen
	self._serial += 1
	local serial = self._serial
	-- the clock is the screen's Step; a screen that stopped drawing still closes (no stuck Shop)
	task.delay(T.Close.Total + 0.5, function()
		if self._serial == serial and self._phase == "Closing" and not self._destroyed then
			self:_finishClose()
		end
	end)
	self:_note("PlayClose")
end

function Binder._finishClose(self: any)
	if self._phase ~= "Closing" then
		return
	end
	self._phase = "Closed"
	self:_bindPad(false)
	self:_inkCall("Clear") -- (2026-11-12, audit client_ui_lobby#35) nothing of the ink outlives the close
	local done = self._closeDone
	self._closeDone = nil
	if done ~= nil then
		task.defer(function()
			local ok, problem = pcall(done)
			if not ok then
				warn("[ShopFinal] the close's onDone failed: " .. tostring(problem))
			end
		end)
	end
end

-- Esc / B / Backspace / BACK: the controller's Studio prompt first, else M9 and then LobbyController's Back
function Binder.HandleBack(self: any): boolean
	if self._phase == "Closing" then
		return true
	end
	if self._phase ~= "Shown" and self._phase ~= "Opening" then
		return false
	end
	local called, handled = self:_ctlCall("OnBack")
	if called and handled == true then
		return true
	end
	self:PlayClose(function()
		local back = self._actions.Back
		if type(back) == "function" then
			back()
		end
	end)
	return true
end

----------------------------------------------------------------------------------------------------------- the data
function Binder.SetShop(self: any, view: any)
	if type(view) ~= "table" or self._destroyed then
		return
	end
	local live = self:_live() and self._shopSet
	self._shopSet = true
	local featured = view.Featured
	if type(featured) == "table" then
		self:_fillFeatured(featured, live)
	end
	if type(view.RefreshText) == "string" then
		self:_rollText(self._rollRefresh, view.RefreshText, live)
	end
	local dayChanged = live and type(view.Day) == "number" and self._day ~= nil and view.Day ~= self._day
	if type(view.Day) == "number" then
		self._day = view.Day
	end
	local deals = if type(view.Deals) == "table" then view.Deals else {}
	for i, c in self._deals do
		local d = deals[i]
		if type(d) == "table" then
			if dayChanged then
				self:_flip(c, d, i)
			elseif c.FlipAt ~= nil and not c.FlipSwapped then
				c.FlipView = d -- mid-flip: the newest content lands at the midpoint
			else
				self:_fillCard(c, d, live)
			end
		end
	end
	local packs = if type(view.Packs) == "table" then view.Packs else {}
	for i, c in self._packs do
		local d = packs[i]
		if type(d) == "table" then
			self:_fillCard(c, d, live)
		end
	end
	if type(view.Coins) == "number" or type(view.Gems) == "number" then
		self:SetCounters(view.Coins, view.Gems)
	end
	if not self:_live() then
		self:_render(self._t) -- hidden: the new looks are written now, not at the next open
	end
end

function Binder._fillFeatured(self: any, f: any, live: boolean)
	local p = self._p
	setText(p.Title, f.Title)
	setText(p.Subtitle, f.Subtitle)
	setText(find(p.Rarity, "Label"), f.Rarity)
	setText(p.Includes, f.Includes)
	setText(p.OldLabel, f.OldPrice)
	setText(find(p.Discount, "Label"), f.Discount)
	local art = p.FArt
	if type(f.Art) == "string" and f.Art ~= "" and art ~= nil and (art:IsA("ImageLabel") or art:IsA("ImageButton")) then
		art.Image = f.Art
	end
	if type(f.EndsText) == "string" then
		self:_rollText(self._rollEnds, f.EndsText, live)
	end
	if type(f.Price) == "table" then
		self:_setPrice(self._prices.Featured, f.Price, live)
	end
end

function Binder._fillCard(self: any, c: any, d: any, live: boolean)
	setText(c.NameLabel, d.Name)
	setText(c.Sub, d.Sub)
	self:_setTag(c, d.Tag)
	local item = c.Item
	if type(d.Item) == "string" and d.Item ~= "" and item ~= nil and (item:IsA("ImageLabel") or item:IsA("ImageButton")) then
		item.Image = d.Item -- D28: no picture = the template's placeholder art stays
	end
	if type(d.Gems) == "number" then
		c.Price.Gems = d.Gems
	end
	if type(d.Price) == "table" then
		self:_setPrice(c.Price, d.Price, live)
	end
end

function Binder._setTag(self: any, c: any, tag: any)
	local frame = gui(c.Tag)
	if frame == nil then
		return
	end
	if type(tag) ~= "string" or tag == "" then
		frame.Visible = false
		return
	end
	frame.Visible = true
	setText(c.TagLabel, tag)
	local look = self._tagLooks[tag]
	if look ~= nil then
		local label = textOf(c.TagLabel)
		if label ~= nil and look.TextColor3 ~= nil then
			label.TextColor3 = look.TextColor3
		end
		local shape = c.TagShape
		if shape ~= nil and look.Image ~= nil and (shape:IsA("ImageLabel") or shape:IsA("ImageButton")) then
			shape.Image = look.Image
			shape.ImageColor3 = look.ImageColor3
			shape.ImageRectOffset = look.ImageRectOffset
			shape.ImageRectSize = look.ImageRectSize
		end
	end
end

-- a PriceView { Text, State = "Buy" | "Owned" | "Soon" | "Wait" }: the label, the dark look (✓ OWNED / SOON), the dim
function Binder._setPrice(self: any, rec: any, pv: any, live: boolean)
	local t = self._t
	local state = if type(pv.State) == "string" then pv.State else "Buy"
	local text = if type(pv.Text) == "string" then pv.Text else nil
	local was = rec.State
	if state == "Buy" or state == "Wait" then
		if text ~= nil then
			rec.PriceText = text
			setText(rec.Label, text)
		end
		if was == "Owned" or was == "Soon" then
			if live then
				animTo(rec.Dark, 0, t, T.Buy.Owned)
			else
				animSet(rec.Dark, 0)
			end
		end
		local mine = self._purchase ~= nil and self._purchase.Key == rec.Key
		if state == "Wait" then
			if live then
				animTo(rec.Wait, 1, t, T.Buy.Dim)
			else
				animSet(rec.Wait, 1)
			end
		elseif not mine and rec.Wait.To ~= 0 then
			if live then
				animTo(rec.Wait, 0, t, T.Buy.Undim)
			else
				animSet(rec.Wait, 0)
			end
		end
	elseif state == "Owned" or state == "Soon" then
		local stateText = text or (if state == "Owned" then OWNED_TEXT else SOON_TEXT)
		rec.StateText = stateText
		setText(rec.StateLabel, stateText)
		local label = rec.StateLabel
		if label ~= nil then
			label.TextColor3 = if state == "Owned" then C.OwnedLabel else (C.SoonLabel or C.OwnedLabel)
		end
		if rec.GrantPending then
			rec.State = state -- the grant's own step (+0.08 s) turns it dark
			return
		end
		if live then
			animTo(rec.Dark, 1, t, T.Buy.Owned)
		else
			animSet(rec.Dark, 1)
		end
		if state == "Owned" and (rec.Sel.To ~= 0 or rec.Stamped) then
			animTo(rec.Sel, 0, t, T.Buy.OwnedUnturn)
			animTo(rec.SelFace, 0, t, T.Buy.OwnedUnturn)
			if rec.Stamped then
				rec.Stamped = false
				self:_inkCall("Dry", rec.Button, T.Buy.OwnedDry.Time)
			end
		end
		if rec.Wait.To ~= 0 then
			if live then
				animTo(rec.Wait, 0, t, T.Buy.Dim)
			else
				animSet(rec.Wait, 0)
			end
		end
	end
	rec.State = state
end

-- M6: a timer's text rolls (old up and out, new from below, 0.18 s Cubic Out); hidden or the first fill: at once
function Binder._rollText(self: any, r: any, text: string, live: boolean)
	if r == nil then
		return
	end
	if r.At ~= nil then
		-- a roll still under way ends now
		r.At = nil
		setText(r.Label, r.To)
		r.A.Visible = false
		r.B.Visible = false
	end
	local current = r.Label.Text
	if current == text then
		r.To = text
		return
	end
	if not live then
		r.To = text
		setText(r.Label, text)
		return
	end
	r.A.Text = current
	r.B.Text = text
	r.To = text
	r.At = self._t
	setText(r.Label, "")
	r.A.Visible = true
	r.B.Visible = true
	self:_note("Roll")
end

-- M7: a new day: each deal flips (ScaleX 1 -> 0, the new content, 0 -> 1), 60 ms apart
function Binder._flip(self: any, c: any, d: any, index: number)
	c.FlipAt = self._t + (T.Refresh.FlipOut.Stagger or 0.06) * (index - 1)
	c.FlipView = d
	c.FlipSwapped = false
	self:_note("Flip")
end

function Binder._flipMidpoint(self: any, c: any)
	c.FlipSwapped = true
	local view = c.FlipView
	local rec = c.Price
	if rec.Stamped or rec.Sel.To ~= 0 then
		rec.Stamped = false
		animSet(rec.Sel, 0)
		animSet(rec.SelFace, 0)
		self:_inkCall("Dry", rec.Button, T.Select.Dry.Time)
	end
	if view ~= nil then
		self:_fillCard(c, view, false)
	end
	local t = self._t
	if c.NameLabel ~= nil then
		self:_inkCall("Dot", c.NameLabel, C.Green, T.Refresh.DotDrops, 0.9) -- I8
	end
	c.TagPopAt = t
	c.ItemPopAt = t
	c.ItemPop = T.Refresh.ItemPop
	if switch(self.Gui, "RestSelected") == true then
		self:_at(t + (T.Open.RestSelect.Delay or 0.16), function()
			self:_restSelect(rec)
			self:_inkCall("Stamp", rec.Button)
		end)
	end
end

----------------------------------------------------------------------------------------------------------- counters (E7)
function Binder.SetCounters(self: any, coins: any, gems: any)
	if self._destroyed then
		return -- (audit client_ui_lobby#23) ShopController keeps the last binder: a dead one ignores it
	end
	self:_setCounter("Coins", coins, true)
	self:_setCounter("Gems", gems, true)
end

function Binder._counterValue(self: any, cn: any, t: number): number
	local to = cn.To or 0
	local spec = cn.Spec
	if spec == nil or cn.From == nil then
		return to
	end
	local u = (t - cn.At) / spec.Time
	if u >= 1 then
		return to
	end
	return math.floor(lerp(cn.From, to, ShopMotion.ease(spec, u)) + 0.5)
end

function Binder._countTo(self: any, cn: any, value: number, spec: any)
	local t = self._t
	cn.From = self:_counterValue(cn, t)
	cn.To = value
	cn.At = t
	cn.Spec = spec
end

function Binder._setCounter(self: any, name: string, value: any, animate: boolean)
	local cn = self._counters[name]
	if cn == nil or type(value) ~= "number" or value ~= value then
		return
	end
	local v = math.max(0, math.floor(value + 0.5))
	if cn.Flying ~= nil then
		cn.Hold = v -- a pack's gems are still flying: they count in; this lands with the last one
		return
	end
	if cn.To == nil or not animate or not self:_live() then
		cn.From, cn.To, cn.Spec = v, v, nil
		self:_writeCount(cn, v)
		return
	end
	if v == cn.To then
		return
	end
	local old = cn.To :: number
	self:_countTo(cn, v, T.Counter or T.Buy.CountStep)
	if v > old then
		local t = self._t
		cn.BumpAt = t
		cn.GainAt = t
		cn.GainText = "+" .. groups(v - old)
		setText(cn.Gain, cn.GainText)
	end
end

function Binder._writeCount(self: any, cn: any, value: number)
	local text = groups(value)
	if cn.Shown ~= text then
		cn.Shown = text
		setText(cn.Count, text)
	end
end

-- E6 / E7: a granted pack's gems fly from its item to the gem counter; each adds a fifth, bumps, the first floats "+N"
function Binder._flyGems(self: any, rec: any, info: any)
	local cn = self._counters.Gems
	if cn == nil then
		return
	end
	local amount = if type(info) == "table" and type(info.Gems) == "number" then info.Gems else rec.Gems
	local count = T.Buy.Gems.Count or 5
	local flight = cn.Flying
	if flight == nil then
		flight = { Total = amount, Count = count, Landed = 0, Base = cn.To or 0 }
		cn.Flying = flight
	end
	flight.Total = amount
	local card = rec.Card
	local from = (if card ~= nil then (card.Item or card.Face) else nil) or rec.Button
	local to = cn.Icon or cn.Frame
	local key = rec.Key
	local function onEach(i: number, n: number)
		self:_gemLanded(flight, i, n)
	end
	if self._inkReal then
		self:_inkCall("Gems", from, to, count, onEach)
	else
		local spec = T.Buy.Gems
		for i = 1, count do
			self:_at(self._t + (spec.Stagger or 0.04) * (i - 1) + spec.Time, function()
				onEach(i, count)
			end)
		end
	end
	self:_note("Gems:" .. key)
end

function Binder._gemLanded(self: any, flight: any, i: number, n: number)
	local cn = self._counters.Gems
	if cn == nil or cn.Flying ~= flight then
		return
	end
	local count = math.max(1, n or flight.Count)
	flight.Landed = math.max(flight.Landed, i)
	local total = flight.Total
	if type(total) ~= "number" or total <= 0 then
		total = if cn.Hold ~= nil then math.max(0, cn.Hold - flight.Base) else 0
		flight.Total = total
	end
	local target = flight.Base + math.floor(total * math.min(flight.Landed, count) / count + 0.5)
	self:_countTo(cn, target, T.Buy.CountStep)
	local t = self._t
	cn.BumpAt = t
	if i == 1 and total > 0 then
		cn.GainAt = t
		cn.GainText = "+" .. groups(total)
		setText(cn.Gain, cn.GainText)
	end
	if flight.Landed >= count then
		cn.Flying = nil
		local hold = cn.Hold
		cn.Hold = nil
		if hold ~= nil and hold ~= target then
			self:_countTo(cn, hold, T.Counter or T.Buy.CountStep)
		end
	end
end

----------------------------------------------------------------------------------------------------------- purchases
function Binder.Purchase(self: any, key: string, phase: string, info: any)
	local rec = self._prices[key]
	if rec == nil or self._destroyed then
		return
	end
	local t = self._t
	local data = if type(info) == "table" then info else {}
	self:_note("Purchase:" .. tostring(phase))
	local open = self._purchase
	if phase == "Prompt" then
		if open ~= nil and open.Key ~= key then
			local other = self._prices[open.Key]
			if other ~= nil then
				self:_unselect(other)
				animTo(other.Wait, 0, t, T.Buy.Undim)
			end
			open = nil
		end
		if open == nil then
			-- opened by the controller itself (its DevBridge, a re-prompt): the click's look now
			self:_select(rec)
			animTo(rec.Wait, 1, t, T.Buy.Dim)
			self._purchase = { Key = key, Phase = "Prompt", At = t }
		else
			open.Phase = "Prompt"
			open.At = t
			if rec.Sel.To ~= 1 then
				self:_select(rec)
			end
			animTo(rec.Wait, 1, t, T.Buy.Dim)
		end
		return
	end
	if open ~= nil and open.Key == key then
		self._purchase = nil
	end
	if phase == "Cancelled" then
		self:_unselect(rec)
		animTo(rec.Wait, 0, t, T.Buy.Undim)
	elseif phase == "Failed" then
		self:_unselect(rec)
		animTo(rec.Wait, 0, t, T.Buy.Undim)
		if type(data.Text) == "string" and data.Text ~= "" then
			self:Notice(data.Text, "Error")
		end
	elseif phase == "Soon" then
		self:_unselect(rec)
		animTo(rec.Wait, 0, t, T.Buy.Undim)
		self:_soon(rec)
	elseif phase == "Granted" then
		self:_grant(rec, data)
	end
end

-- M4 granted: I5, then (+0.08 s) ✓ OWNED for an item (D9), the gems' flight for a pack (back to flat: it sells again)
function Binder._grant(self: any, rec: any, info: any)
	local t = self._t
	self:_inkCall("Grant", rec.Button)
	animTo(rec.Wait, 0, t, T.Buy.Dim)
	UiFx.PlaySound(UiFx.Sounds.Confirm)
	if type(info.Text) == "string" and info.Text ~= "" then
		self:Notice(info.Text, "Good") -- e.g. owned meanwhile: refunded in gems
	end
	local card = rec.Card
	local isPack = rec.Kind == "Pack"
	local gemsOwed = isPack or (type(info.Gems) == "number" and info.Gems > 0)
	if gemsOwed then
		local cn = self._counters.Gems
		if cn ~= nil and cn.Flying == nil then
			cn.Flying = { Total = if type(info.Gems) == "number" then info.Gems else rec.Gems, Count = T.Buy.Gems.Count or 5, Landed = 0, Base = cn.To or 0 }
		end
	end
	if not isPack then
		rec.GrantPending = true
	end
	self:_at(t + T.Buy.After, function()
		local now = self._t
		if isPack then
			if card ~= nil then
				card.ItemPopAt = now
				card.ItemPop = T.Buy.PackItemPop
			end
			self:_flyGems(rec, info)
			self:_unselect(rec)
		else
			rec.GrantPending = false
			if card ~= nil then
				card.ItemPopAt = now
				card.ItemPop = T.Buy.ItemPop
			end
			rec.State = "Owned"
			rec.StateText = rec.StateText or OWNED_TEXT
			if rec.StateLabel ~= nil and (rec.StateLabel.Text == "" or rec.StateLabel.Text == SOON_TEXT) then
				setText(rec.StateLabel, OWNED_TEXT)
			end
			if rec.StateLabel ~= nil then
				rec.StateLabel.TextColor3 = C.OwnedLabel
			end
			animTo(rec.Dark, 1, now, T.Buy.Owned)
			animTo(rec.Sel, 0, now, T.Buy.OwnedUnturn)
			animTo(rec.SelFace, 0, now, T.Buy.OwnedUnturn)
			if rec.Stamped then
				rec.Stamped = false
				self:_inkCall("Dry", rec.Button, T.Buy.OwnedDry.Time)
			end
			if gemsOwed then
				self:_flyGems(rec, info)
			end
		end
	end)
end

function Binder._stepPurchase(self: any, t: number)
	local p = self._purchase
	if p ~= nil and t - p.At > (T.Buy.PromptTimeout or 60) then
		self:Purchase(p.Key, "Cancelled", { Reason = "Timeout" })
	end
end

----------------------------------------------------------------------------------------------------------- M8
function Binder.PointAtPacks(self: any)
	if self._destroyed then
		return
	end
	if self._phase == "Opening" then
		self._pointPending = true -- after the open (the controller waits 0.7 s anyway)
		return
	end
	if self._phase ~= "Shown" then
		return
	end
	local t = self._t
	local touch = self:_touchMode()
	if touch then
		self:_at(t + (T.Point.Scroll.Delay or 0.05), function()
			self:_layoutCall("ScrollTo", "Packs", T.Point.Scroll.Time)
		end)
	end
	local start = t + (if touch then T.Point.TouchLead else T.Point.Lead)
	self._pointAt = start
	self:_at(start, function()
		self._headerPopAt = self._t
		if self._p.PacksHeader ~= nil then
			self:_inkCall("Point", self._p.PacksHeader) -- I10 (its 2.2 s hold and dry are ShopInk's)
		end
	end)
	self:_note("Point")
end

----------------------------------------------------------------------------------------------------------- the toast
function Binder.Notice(self: any, text: any, kind: any)
	if self._destroyed then
		return -- (audit client_ui_lobby#23)
	end
	local toast = textOf(self._p.Toast)
	if toast == nil then
		return
	end
	if type(text) ~= "string" or text == "" then
		if self._toastAt ~= nil then
			-- fade out now
			local hold = T.Toast and T.Toast.Hold or 2.6
			local inTime = T.Toast and T.Toast.In.Time or 0.15
			self._toastAt = math.min(self._toastAt, self._t - inTime - hold)
		end
		return
	end
	toast.Text = text
	local tint = if type(kind) == "string" then NOTICE_COLORS[kind] else nil
	toast.TextColor3 = tint or self._toastBaseColor or C.White
	self._toastAt = self._t
	self._toastText = text
	self:_note("Notice")
end

----------------------------------------------------------------------------------------------------------- devices
function Binder.SetDevice(self: any, device: any)
	local d = DEVICES[tostring(device or "")]
	if d == nil or d == self._device then
		return
	end
	self._device = d
	if d == "Touch" then
		self:_clearHover()
	end
	self:_layoutCall("SetDevice", d) -- the layout lays itself out again
	if atRest(self._fader) then
		scan(self._fader, self.Gui, nil)
	end
end

function Binder.Refit(self: any)
	self:_refit()
end

----------------------------------------------------------------------------------------------------------- Step
function Binder.Step(self: any, dt: number?)
	if self._destroyed then
		return
	end
	local d = if type(dt) == "number" and dt == dt and dt > 0 then math.min(dt, MAX_DT) else 0
	local since = self._t -- the clock of every hover / focus / device change made since the last Step (events come between frames)
	self._t += d
	local t = self._t
	self:_runDue(t)
	self:_stepPurchase(t)
	self:_layoutCall("Step", d)
	self:_render(t, since)
	self:_inkCall("Step", d)
end

----------------------------------------------------------------------------------------------------------- render
-- `since`: the clock the state changes seen now were made at (from Step: the last Step's clock), so a hover, pad focus
-- or device change starts its anim at the event, not a frame later (M2 / M12 take their whole 0.10-0.12 s from it)
function Binder._render(self: any, t: number, since: number?)
	local t0 = if since ~= nil and since <= t then since else t
	local p = self._p
	local nodes = self._nodes
	local mv = self._mv
	self._pxNow = self:_px()
	for _, m in self._movers do
		m.Dx, m.Dy, m.S, m.Sx, m.Rot = 0, 0, 1, 1, m.RestRot
	end
	for _, node in self._fader.Nodes do
		node.Alpha = 1
	end
	local function alpha(node: FadeNode?, value: number)
		if node ~= nil then
			node.Alpha *= value
		end
	end
	local function move(m: Mover?, dx: number, dy: number)
		if m ~= nil then
			m.Dx += dx
			m.Dy += dy
		end
	end
	local function scale(m: Mover?, s: number)
		if m ~= nil then
			m.S *= s
		end
	end

	-- the open (M1)
	local O = T.Open
	local introAt = self._introAt
	local e = if introAt ~= nil then t - introAt - O.Start else math.huge
	if introAt ~= nil and e >= INTRO_END then
		self._introAt = nil
		e = math.huge
		if self._phase == "Opening" then
			self._phase = "Shown"
			dirtyAll(self._fader) -- one exact write of the rest values (whatever else wrote meanwhile)
			self:_dirtyLooks()
			if self._pointPending then
				self._pointPending = false
				self:PointAtPacks()
			end
		end
	end
	local opening = e < math.huge
	local ringGate = if opening then e >= (O.FocusRing.Delay or 0.36) else true
	if opening then
		alpha(nodes.Featured, at(O.FeaturedFade, e))
		move(self._mv.Featured, O.FeaturedSlide.From * (1 - at(O.FeaturedSlide, e)), 0)
		-- FEATURED, then LEGENDARY (the same three specs at RarityDelay)
		for _, which in { "FTag", "Rarity" } do
			local extra = if which == "Rarity" then O.RarityDelay - (O.TagFade.Delay or 0) else 0
			alpha(nodes[which], at(O.TagFade, e, 1, extra))
			move(mv[which], 0, O.TagRise.From * (1 - at(O.TagRise, e, 1, extra)))
			scale(mv[which], lerp(O.TagScale.From, 1, at(O.TagScale, e, 1, extra)))
		end
		for name, delay in O.TextDelays do
			local key = if name == "OldPrice" then "Old" else name
			alpha(nodes[key], at(O.TextFade, e, 1, delay))
			move(mv[key], 0, O.TextRise.From * (1 - at(O.TextRise, e, 1, delay)))
		end
		if mv.Old ~= nil then
			mv.Old.Rot = (mv.Old.RestRot or 0) * at(O.OldTilt, e) -- E13: 0 -> -OldPriceTilt, Back Out
		end
		if mv.Strike ~= nil then
			mv.Strike.Sx = math.max(at(O.Strike, e), 0) -- E4: draws across from the left
		end
		alpha(nodes.FBuy, at(O.PriceFade, e))
		scale(self._prices.Featured.Mover, lerp(O.PriceScale.From, 1, at(O.PriceScale, e)))
		alpha(nodes.Discount, at(O.StickerFade, e))
		scale(mv.Discount, lerp(O.StickerScale.From, 1, at(O.StickerScale, e)))
		alpha(nodes.DealsHeader, at(O.HeaderFade, e, 1, O.HeaderDelays.DailyDeals))
		move(mv.DealsHeader, O.HeaderSlide.From * (1 - at(O.HeaderSlide, e, 1, O.HeaderDelays.DailyDeals)), 0)
		alpha(nodes.PacksHeader, at(O.HeaderFade, e, 1, O.HeaderDelays.CurrencyPacks))
		move(mv.PacksHeader, O.HeaderSlide.From * (1 - at(O.HeaderSlide, e, 1, O.HeaderDelays.CurrencyPacks)), 0)
		alpha(nodes.Refresh, at(O.RefreshFade, e))
		for _, c in self._cards do
			local base = if c.Kind == "Deal" then O.CardDelays.DailyDeals else O.CardDelays.CurrencyPacks
			local cardStart = base + O.CardFade.Stagger * (c.Index - 1)
			alpha(c.Node, at(O.CardFade, e, c.Index, base))
			move(c.Mover, 0, O.CardRise.From * (1 - at(O.CardRise, e, c.Index, base)))
			local settle = O.FaceSettle.From * (1 - at(O.FaceSettle, e, 1, cardStart))
			move(c.FaceMover, settle, settle)
			alpha(c.ItemNode, at(O.ItemFade, e, 1, cardStart))
			scale(c.ItemMover, lerp(O.ItemScale.From, 1, at(O.ItemScale, e, 1, cardStart)))
			alpha(c.TagNode, at(O.CardTagFade, e, 1, cardStart))
			scale(c.TagMover, lerp(O.CardTagScale.From, 1, at(O.CardTagScale, e, 1, cardStart)))
			scale(c.Price.Mover, lerp(O.CardPriceScale.From, 1, at(O.CardPriceScale, e, 1, cardStart)))
		end
		local i = 0
		for _, name in { "Coins", "Gems" } do
			local cn = self._counters[name]
			i += 1
			if cn ~= nil then
				alpha(cn.Node, at(O.CounterFade, e, i, O.CounterDelay))
				move(cn.Mover, 0, O.CounterRise.From * (1 - at(O.CounterRise, e, i, O.CounterDelay)))
			end
		end
		alpha(nodes.Back, at(O.BackFade, e))
		move(mv.Back, O.BackSlide.From * (1 - at(O.BackSlide, e)), 0)
		if self._noWipe then
			alpha(nodes.Background, at(O.Background, e))
			alpha(nodes.Behind, at(O.Background, e))
		end
	end

	-- the close (M9): cards fold up bottom-first, the Featured last; then the screen fades and shrinks
	local K = T.Close
	local closeAt = self._closeAt
	if closeAt ~= nil and (self._phase == "Closing" or self._phase == "Closed") then
		local ec = if self._phase == "Closed" then K.Total + 1 else t - closeAt
		local folds = { self._packs[3], self._packs[2], self._packs[1], self._deals[3], self._deals[2], self._deals[1] }
		for index, c in folds do
			local u = at(K.Fold, ec, index)
			alpha(c.Node, 1 - u)
			move(c.Mover, 0, K.Fold.To * u)
		end
		local uf = at(K.Fold, ec, #folds + 1)
		alpha(nodes.Featured, 1 - uf)
		move(mv.Featured, 0, K.Fold.To * uf)
		local screenStart = K.Fold.Stagger * (#folds + 1) + K.Gap
		local us = at(K.Screen, ec, 1, screenStart)
		alpha(nodes.Board, 1 - us)
		scale(mv.Board, lerp(1, K.Screen.To, us))
		local ub = at(K.Background, ec, 1, screenStart)
		alpha(nodes.Background, 1 - ub)
		if self._phase == "Closing" and ec >= K.Total then
			self:_finishClose()
		end
	end

	-- hover / pad focus (M2), presses (M3), the click rule (D7), pops
	local live = self:_live()
	local touch = self._device == "Touch"
	local focusKey = if self._device == "Gamepad" then self:_focusKey() else nil
	local H, Pr = T.Hover, T.Press
	for _, rec in self._prices do
		local c = rec.Card
		local hot = live and not touch and (rec.Hot or (c ~= nil and c.PointerIn) or focusKey == rec.Key)
		local owned = rec.State == "Owned"
		local wantLift = hot and not owned
		animTo(rec.Hover, if wantLift then 1 else 0, t0, H.Price)
		if c ~= nil then
			animTo(c.Lift, if wantLift then 1 else 0, t0, if wantLift then H.Face else H.Leave)
		end
		local hov = animGet(rec.Hover, t)
		local pr = pressAmount(rec.Press, t, Pr.Down, Pr.Up)
		local s = 1 + (H.Price.Peak - 1) * hov - (1 - Pr.Down.To) * pr
		if rec.PopAt > -1e8 then
			s += pop(T.Point.Prices, t - rec.PopAt, rec.PopExtra) - 1
		end
		scale(rec.Mover, s)
		local dark = clamp01(animGet(rec.Dark, t))
		local sel = animGet(rec.Sel, t)
		rec.Mover.Rot = rec.TurnTo * sel * (1 - dark)
		local shake = (t - rec.ShakeAt) / T.Soon.Time
		if shake >= 0 and shake < 1 then
			move(rec.Mover, (T.Soon.Amplitude or 7) * math.sin(2 * math.pi * (T.Soon.Swings or 3) * shake) * (1 - shake), 0)
		end
	end
	-- M8: the pack prices bump 50 ms apart after the header
	local pointAt = self._pointAt
	if pointAt ~= nil then
		for i, c in self._packs do
			c.Price.PopAt = pointAt
			c.Price.PopExtra = (T.Point.Prices.Stagger or 0.05) * (i - 1)
		end
		if t - pointAt > (T.Point.Prices.Delay or 0) + (T.Point.Prices.Stagger or 0) * 2 + T.Point.Prices.Time then
			self._pointAt = nil
			for _, c in self._packs do
				c.Price.PopAt = -1e9
			end
		end
	end
	scale(mv.PacksHeader, pop(T.Point.Header, t - self._headerPopAt))

	-- the cards: the face lifts / presses (D25 / D26), the item rises and squashes, pops, the daily flip (M7)
	for _, c in self._cards do
		local lift = animGet(c.Lift, t)
		local liftOff = (H.Face.To or -3) * lift
		local pf = pressAmount(c.Press, t, Pr.Face, Pr.FaceUp)
		local faceOff = liftOff + ((Pr.Face.To or 3) - liftOff) * pf
		move(c.FaceMover, faceOff, faceOff)
		local pi = pressAmount(c.Press, t, Pr.Down, Pr.Up)
		move(c.ItemMover, 0, (H.Item.Rise or -6) * lift)
		local itemS = 1 + ((H.Item.Peak or 1.04) - 1) * lift - (1 - Pr.Down.To) * pi
		if c.ItemPopAt > -1e8 then
			itemS += pop(c.ItemPop or T.Buy.ItemPop, t - c.ItemPopAt) - 1
		end
		scale(c.ItemMover, itemS)
		if c.TagPopAt > -1e8 then
			scale(c.TagMover, pop(T.Refresh.TagPop, t - c.TagPopAt))
		end
		local flipAt = c.FlipAt
		if flipAt ~= nil then
			local ef = t - flipAt
			local out, back = T.Refresh.FlipOut, T.Refresh.FlipIn
			if ef >= 0 and ef < out.Time then
				c.Mover.Sx = 1 - ShopMotion.ease(out, ef / out.Time)
			elseif ef >= out.Time then
				if not c.FlipSwapped then
					self:_flipMidpoint(c)
				end
				local u = (ef - out.Time) / back.Time
				if u >= 1 then
					c.FlipAt, c.FlipView, c.FlipSwapped = nil, nil, false
				else
					c.Mover.Sx = math.max(ShopMotion.ease(back, u), 0)
				end
			end
		end
	end

	-- BACK and the "+" buttons: hover x1.05 and the press
	do
		local b = self._back
		animTo(b.Hover, if live and b.Hot and not touch or (focusKey == "Back") then 1 else 0, t0, H.Button)
		scale(mv.Back, 1 + (H.Button.Peak - 1) * animGet(b.Hover, t) - (1 - Pr.Down.To) * pressAmount(b.Press, t, Pr.Down, Pr.Up))
	end
	for name, cn in self._counters do
		animTo(cn.Hover, if live and cn.Hot and not touch or (focusKey == name) then 1 else 0, t0, H.Button)
		scale(cn.PlusMover, 1 + (H.Button.Peak - 1) * animGet(cn.Hover, t) - (1 - Pr.Down.To) * pressAmount(cn.Press, t, Pr.Down, Pr.Up))
		-- the number counts up / down (E7); nothing told yet: the template's number stays
		if cn.To ~= nil then
			self:_writeCount(cn, self:_counterValue(cn, t))
		end
		scale(cn.IconMover, pop(T.Buy.IconBump, t - cn.BumpAt))
		scale(cn.CountMover, pop(T.Buy.NumberBump, t - cn.BumpAt))
	end

	-- the timers' rolls (M6)
	for _, r in { self._rollEnds, self._rollRefresh } do
		if r ~= nil and r.At ~= nil then
			local u = at(T.Timer, t - r.At)
			local dist = (T.Timer.Distance or 26) / r.H
			r.A.Position = UDim2.fromScale(0.5, 0.5 - dist * u)
			r.B.Position = UDim2.fromScale(0.5, 0.5 + dist * (1 - u))
			local label = r.Label
			for _, copy in { r.A, r.B } do
				copy.TextSize = label.TextSize
				copy.TextScaled = label.TextScaled
				copy.TextColor3 = label.TextColor3
				copy.FontFace = label.FontFace
			end
			r.U = u
			if t - r.At >= T.Timer.Time then
				r.At = nil
				setText(label, r.To)
				r.A.Visible = false
				r.B.Visible = false
			end
		end
	end

	-- the movers, then the fades
	for _, m in self._movers do
		self:_commit(m)
	end
	fadeWrite(self._fader)

	-- the binder's own looks, each times its branch's alpha
	local textures = switch(self.Gui, "Textures") ~= false
	for _, rec in self._prices do
		local eff = if rec.Node ~= nil then rec.Node.Eff else 1
		local dark = clamp01(animGet(rec.Dark, t))
		local wait = clamp01(animGet(rec.Wait, t))
		local selFace = clamp01(animGet(rec.SelFace, t))
		setLook(rec.Face, eff * (1 - dark))
		setLook(rec.SelectedFace, eff * (if textures then selFace else 0) * (1 - dark))
		setLook(rec.OwnedFace, eff * dark)
		setLook(rec.LabelLook, eff * (1 - dark) * lerp(1, T.Buy.Dim.To, wait))
		setLook(rec.StateLook, eff * dark)
	end
	for _, r in { self._rollEnds, self._rollRefresh } do
		if r ~= nil and r.A.Visible then
			local owner = self._fader.ByRoot[r.Label] or (if r == self._rollEnds then nodes.Timer else nodes.Refresh)
			local eff = if owner ~= nil then owner.Eff else 1
			local u = r.U or 0
			setLook(r.LookA, eff * (1 - u))
			setLook(r.LookB, eff * u)
		end
	end
	local boardEff = if nodes.Board ~= nil then nodes.Board.Eff else 1
	for _, cn in self._counters do
		local gain = gui(cn.Gain)
		if gain ~= nil then
			local q = (t - cn.GainAt) / T.Buy.Gain.Time
			if q > 0 and q < 1 then
				-- the preview's "+N": in over the first sixth, out over the last 40 %, rising 22 px (Cubic Out)
				local a = math.min(1, q * 6) * (1 - math.max(0, (q - 0.6) / 0.4))
				gain.Visible = true
				setLook(cn.GainLook, a * (if cn.Node ~= nil then cn.Node.Eff else boardEff))
				if cn.GainMover ~= nil then
					cn.GainMover.Dy = (T.Buy.Gain.Rise or -22) * outCubic(q)
					self:_commit(cn.GainMover)
				end
			elseif gain.Visible then
				gain.Visible = false
				setLook(cn.GainLook, 0)
				if cn.GainMover ~= nil then
					cn.GainMover.Dy = 0
					self:_commit(cn.GainMover)
				end
			end
		end
	end
	self:_renderToast(t, boardEff)
	self:_renderRing(t, boardEff, ringGate and live, t0)
end

function Binder._renderToast(self: any, t: number, eff: number)
	local toast = gui(self._p.Toast)
	local at0 = self._toastAt
	if toast == nil then
		return
	end
	if at0 == nil then
		if toast.Visible then
			toast.Visible = false
			setLook(self._toastLook, 0)
		end
		return
	end
	local spec = T.Toast or { In = { Time = 0.15, Style = "Quad", Dir = "Out" }, Hold = 2.6, Out = { Time = 0.35, Style = "Quad", Dir = "In" } }
	local age = t - at0
	local a: number
	if age < spec.In.Time then
		a = ShopMotion.ease(spec.In, age / spec.In.Time)
	elseif age < spec.In.Time + spec.Hold then
		a = 1
	else
		local u = (age - spec.In.Time - spec.Hold) / spec.Out.Time
		if u >= 1 then
			self._toastAt = nil
			toast.Visible = false
			setLook(self._toastLook, 0)
			return
		end
		a = 1 - ShopMotion.ease(spec.Out, u)
	end
	toast.Visible = true
	setLook(self._toastLook, a * eff)
end

-- M12 / E9: the white ring + green glow glides 0.12 s to the focused button (gamepad only)
function Binder._renderRing(self: any, t: number, eff: number, allowed: boolean, since: number?)
	local t0 = since or t
	local ring = gui(self._p.Ring)
	local target = self:_focusButton()
	local show = allowed and target ~= nil and self._device == "Gamepad" and self._phase ~= "Closing" and self._phase ~= "Closed"
	animTo(self._ringA, if show then 1 else 0, t0, T.Focus)
	local a = clamp01(animGet(self._ringA, t))
	if target ~= self._ringTarget then
		self._ringFrom = if a > 0.05 then self._ringBox else nil
		self._ringAt = t0
		self._ringTarget = target
	end
	if ring == nil then
		return
	end
	local board = self._p.Board
	local bs = board.AbsoluteSize
	if target ~= nil and bs.X > 1 and bs.Y > 1 then
		local pose = target:FindFirstChild("Pose")
		local k = if pose ~= nil and pose:IsA("UIScale") and pose.Scale > 0 then pose.Scale else 1
		local size = target.AbsoluteSize / k
		local centre = target.AbsolutePosition + target.AbsoluteSize / 2
		local px = self._pxNow or 1
		local pad = RING_PAD * px
		local box = {
			(centre.X - board.AbsolutePosition.X) / bs.X,
			(centre.Y - board.AbsolutePosition.Y) / bs.Y,
			(size.X + 2 * pad) / bs.X,
			(size.Y + 2 * pad) / bs.Y,
		}
		local from = self._ringFrom
		local u = if from ~= nil then ShopMotion.ease(T.Focus, (t - self._ringAt) / T.Focus.Time) else 1
		local cur = if from ~= nil
			then { lerp(from[1], box[1], u), lerp(from[2], box[2], u), lerp(from[3], box[3], u), lerp(from[4], box[4], u) }
			else box
		self._ringBox = cur
		local position = UDim2.fromScale(cur[1], cur[2])
		local size2 = UDim2.fromScale(cur[3], cur[4])
		if ring.Position ~= position then
			ring.Position = position
		end
		if ring.Size ~= size2 then
			ring.Size = size2
		end
	end
	local visible = a > 0.001
	if ring.Visible ~= visible then
		ring.Visible = visible
	end
	for _, l in self._ringLooks do
		setLook(l, a * eff)
	end
end

----------------------------------------------------------------------------------------------------------- Inspect
function Binder.Inspect(self: any): { [string]: any }
	local t = self._t
	local prices: { [string]: string } = {}
	local looks: { [string]: any } = {}
	local selected: string? = nil
	for _, key in KEYS do
		local rec = self._prices[key]
		if rec ~= nil then
			prices[key] = rec.State
			local sel = animGet(rec.Sel, t)
			if rec.Sel.To > 0.5 and selected == nil then
				selected = key
			end
			looks[key] = {
				State = rec.State,
				Text = Common.labelText(rec.Label),
				StateText = Common.labelText(rec.StateLabel),
				Selected = rec.Sel.To > 0.5,
				Turn = rec.Button.Rotation,
				Sel = sel,
				SelectedFace = if rec.SelectedFace ~= nil then (rec.SelectedFace.Object :: any).ImageTransparency else nil,
				Dark = animGet(rec.Dark, t),
				Wait = animGet(rec.Wait, t),
				LabelTransparency = if rec.Label ~= nil then rec.Label.TextTransparency else nil,
				Scale = if rec.Mover.Pose ~= nil then rec.Mover.Pose.Scale else 1,
				Hover = animGet(rec.Hover, t),
				Stamped = rec.Stamped,
				Shaking = t - rec.ShakeAt < T.Soon.Time,
			}
		end
	end
	local function cardInfo(c: any): { [string]: any }
		return {
			Key = c.Key,
			Name = Common.labelText(c.NameLabel),
			Sub = Common.labelText(c.Sub),
			Tag = if gui(c.Tag) ~= nil and c.Tag.Visible then Common.labelText(c.TagLabel) else nil,
			Item = if c.Item ~= nil and c.Item:IsA("ImageLabel") then c.Item.Image else nil,
			Lift = animGet(c.Lift, t),
			Flipping = c.FlipAt ~= nil,
			Alpha = if c.Node ~= nil then c.Node.Eff else 1,
		}
	end
	local deals, packs = {}, {}
	for i = 1, 3 do
		deals[i] = cardInfo(self._deals[i])
		packs[i] = cardInfo(self._packs[i])
	end
	local counters = {}
	for name, cn in self._counters do
		counters[name] = {
			Text = Common.labelText(cn.Count),
			Target = cn.To,
			Flying = cn.Flying ~= nil,
			Hold = cn.Hold,
			Gain = if t - cn.GainAt >= 0 and t - cn.GainAt < T.Buy.Gain.Time then cn.GainText else nil, -- "+N" floating
		}
	end
	local p = self._p
	local nodes = self._nodes
	local purchase = self._purchase
	local okLayout, layoutInfo = self:_layoutCall("Inspect")
	local okInk = false
	local inkInfo: any = nil
	if type(self._ink.Inspect) == "function" then
		okInk, inkInfo = pcall(self._ink.Inspect, self._ink)
	end
	local runtime = 0
	for _, d in self.Gui:GetDescendants() do
		if d:GetAttribute(RUNTIME) == true then
			runtime += 1
		end
	end
	return {
		Design = ShopFinal.Design,
		Version = self.Gui:GetAttribute("Version"),
		StandIn = self.Gui:GetAttribute("StandIn") == true,
		Shown = self._phase == "Shown" or self._phase == "Opening",
		Phase = self._phase,
		Clock = t,
		Device = self._device,
		Selected = selected,
		Purchase = if purchase ~= nil then { Key = purchase.Key, Phase = purchase.Phase } else nil,
		Prices = prices,
		Looks = looks,
		Featured = {
			Title = Common.labelText(p.Title),
			Subtitle = Common.labelText(p.Subtitle),
			Rarity = Common.labelText(find(p.Rarity, "Label")),
			Includes = Common.labelText(p.Includes),
			Ends = if self._rollEnds ~= nil then self._rollEnds.To else Common.labelText(p.TimerLabel),
			OldPrice = Common.labelText(p.OldLabel),
			Discount = Common.labelText(find(p.Discount, "Label")),
			OldRotation = if gui(p.Old) ~= nil then p.Old.Rotation else nil,
			StrikeScale = if gui(p.Strike) ~= nil then p.Strike.Size.X.Scale else nil,
		},
		Deals = deals,
		Packs = packs,
		Day = self._day,
		Refresh = if self._rollRefresh ~= nil then self._rollRefresh.To else Common.labelText(p.Refresh),
		Rolling = {
			Ends = self._rollEnds ~= nil and self._rollEnds.At ~= nil,
			Refresh = self._rollRefresh ~= nil and self._rollRefresh.At ~= nil,
		},
		Counters = counters,
		Coins = counters.Coins and counters.Coins.Text,
		Gems = counters.Gems and counters.Gems.Text,
		Toast = if self._toastAt ~= nil then self._toastText else nil,
		Focus = self:_focusKey(),
		Ring = { Visible = gui(p.Ring) ~= nil and p.Ring.Visible, Alpha = animGet(self._ringA, t) },
		Intro = { Playing = self._introAt ~= nil, Elapsed = if self._introAt ~= nil then t - self._introAt - T.Open.Start else nil, End = INTRO_END, NoWipe = self._noWipe },
		Close = { Closing = self._phase == "Closing", Elapsed = if self._closeAt ~= nil then t - self._closeAt else nil, Total = T.Close.Total },
		Alphas = {
			Board = if nodes.Board ~= nil then nodes.Board.Eff else nil,
			Background = if nodes.Background ~= nil then nodes.Background.Eff else nil,
			Featured = if nodes.Featured ~= nil then nodes.Featured.Eff else nil,
		},
		BoardScale = if self._mv.Board ~= nil and self._mv.Board.Pose ~= nil then self._mv.Board.Pose.Scale else 1,
		PointPending = self._pointPending,
		Controller = self._ctlBound == true,
		Actions = (function(): { string }
			local names = {}
			for name in self._ctl do
				table.insert(names, name)
			end
			table.sort(names)
			return names
		end)(),
		Calls = table.clone(self._calls),
		Layout = if okLayout then layoutInfo else nil,
		LayoutReal = self._layoutReal,
		Ink = if okInk then inkInfo else nil,
		InkReal = self._inkReal,
		Runtime = runtime,
		Pad = self._padBound,
	}
end

----------------------------------------------------------------------------------------------------------- specs
-- Test hooks: the same functions a click, a focus move or a pad press reach (CONTRACT §4.2; the spec uses them)
function Binder._activate(self: any, key: string)
	local rec = self._prices[key]
	if rec ~= nil then
		self:_activatePrice(rec, false)
	elseif key == "Back" then
		self:_activateBack()
	elseif key == "Coins" or key == "Gems" then
		self:_activatePlus(key, false)
	end
end

function Binder._hover(self: any, key: string, on: boolean)
	local rec = self._prices[key]
	if rec ~= nil then
		rec.Hot = on
	end
end

function Binder._focus(self: any, target: any)
	if typeof(target) == "Instance" then
		self._focusOverride = target
		return
	end
	if target == nil then
		self._focusOverride = nil
		return
	end
	for button, key in self._focusKeys do
		if key == target then
			self._focusOverride = button
			return
		end
	end
end

-- follows the pad graph's NextSelection<dir> from the focused button (the D-pad), returns the new focus key
function Binder._move(self: any, dir: string): string?
	local from = self:_focusButton()
	if from == nil then
		return nil
	end
	local nextButton = (from :: any)["NextSelection" .. dir]
	if nextButton ~= nil then
		self._focusOverride = nextButton
	end
	return self:_focusKey()
end

function Binder._inspectArt(self: any, key: string)
	self:_inspect(key)
end

----------------------------------------------------------------------------------------------------------- Destroy
function Binder.Destroy(self: any)
	if self._destroyed then
		return
	end
	self:_bindPad(false)
	self._destroyed = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	table.clear(self._due)
	pcall(self._ink.Destroy, self._ink)
	-- everything back as authored: the fades' rest values, the poses, the rotations, the rest positions
	for _, node in self._fader.Nodes do
		node.Alpha = 1
	end
	dirtyAll(self._fader)
	fadeWrite(self._fader)
	for _, m in self._movers do
		if m.Pose ~= nil then
			m.Pose.Scale = 1
		end
		m.Dx, m.Dy, m.Sx = 0, 0, 1
		m.Wrote = true
		self:_commit(m)
		if m.RestRot ~= nil then
			m.Part.Rotation = m.RestRot
		end
	end
	pcall(self._layout.Destroy, self._layout)
	for _, instance in self._runtime do
		instance:Destroy()
	end
	table.clear(self._runtime)
	for _, d in self.Gui:GetDescendants() do
		if d:GetAttribute(RUNTIME) == true and not d:IsA("UIScale") then
			d:Destroy()
		end
	end
end

return table.freeze(ShopFinal)
