--!strict
--[[
	ShopPage — the binder of the reworked two-screen FinalShop (Figma Splatoon UI › InkShot › FinalShop 1598:738, a 1920 x 2160
	page since 2026-11-11; the template StarterGui.UI.Drafts.WeaponShopScreen_Page with Version = "ShopPage", built by session
	shop2-import; until it exists ShopPage.StandIn builds the same tree in code). Shop v2 build 2026-11-11, session shop2-page;
	the user: "Build it" (the Shop v2 plan), then "Open up multiple chats/worktrees to speed up the process". Plan:
	reference/shop_v2/PLAN.md (§5 M1-M17, §5a I1-I18, §5b E1-E19, §6 scaling and the pad graph, §8 D30-D49 all ★); the
	preview engine reference/shop_v2/preview/shopv2.js is the approved motion as code; the contract is
	reference/shop_v2/build/CONTRACT.md §4.2 (this binder), §3 (the template), §5.2 (the PageView it draws).

	Picked by the dispatcher LobbyController.Screens.WeaponShopScreen for Version "ShopPage" (the 11-05 "ShopFinal" design and
	its binder stay untouched as the rollback). ShopPage.new(gui, ctx, actions) returns a binder with the whole ShopFinal API
	LobbyController calls:
	  Gui, Preview (nil), Design ("Page"), Open(view), Refresh(view), SelectTab / Select / SetInkColor (no-ops),
	  CycleTab(dir) (RB / LB: the next / previous section), CycleSkin() -> false, GetSelection() -> nil, Step(dt),
	  Notice(text, kind) (= a Toast), GetDefault() = the Featured price (D14), Inspect(), Destroy(), PlayIntro() (M1),
	  PlayClose(onDone) (M9), HandleBack() -> boolean (a pop-up first, then the controller's Studio prompt, else M9 + Back),
	  SetShop(view: PageView), SetCounters(coins, gems), Purchase(key, phase, info?), PointAtPacks(), SetDevice(device),
	  Refit(), SetActions(actions)
	plus ConfirmGems(key, info), NotEnough(key, need), PointAt(section), OpenGiftPicker(key, picker),
	UpdateGiftPicker(picker), CloseGiftPicker(), GiftSent(key, info), Toast(view), ScrollTo(target).
	Actions (ShopController:Bind's; a missing one is a no-op): OnBuy, OnGift, OnInspect, OnPlus, OnBack, OnConfirm,
	OnGiftSearch, OnGiftPick, OnGiftCancel, OnToastAction. The binder never fires remotes or reads profile data.
	What it draws (every number from ShopMotion, ShopPage.ShopMotion):
	  sections  each SectionView's cards are clones of Templates.Card / CardWide in the section's slots from the left (fewer
	            cards = no gaps, the rest hidden), coloured by Rarity (Templates.Rarities), tag, count splat, item (picture,
	            pile, template item or a weapon ViewportFrame), price (Robux or gems with the GemIcon), gift square
	            (shown only while Gift.State == "Ready": the 11-04 hide-until-usable rule), CardShine (Shine, D38)
	  M1   open (the 11-05 numbers + the Koi skins, gift squares, count splats, the four sections)
	  M2/M3 hover / press; D7 the click rule (prices rest flat; SelectedBuy, splats only on click, from the LEFT end, in
	       the button's own colour); M4 Robux buys (✓ OWNED, gems / coins fly: E6 / E15); M5 SOON; M6 timers; M7 the flip
	  M8   PointAt(section): the page scrolls there, the header pops with its splat (I10), its prices bump 50 ms apart
	  M9   close: the cards on screen fold bottom-first, then everything fades and shrinks
	  M12  the gamepad ring and the 17-card graph (D43), RB / LB section jumps, A buy, X gift, Y inspect, B back; the page
	       follows the ring (ShopLayout:Follow); PageDown / PageUp jump a section on a keyboard
	  M13  the page scroll is ShopLayout's (wheel, bar, drag); M14 GEM PACKS / COIN PACKS drop in the first time each
	       comes into view (once per open, RevealOnView); M15 gift (picker, sent: I15 / I16, E18); M16 buy with gems
	       (confirm with odds, the spend: E16 / I17, the toast E17); M17 not enough gems (shake, I18, bubble, M8)
	Device layouts are ShopPage.ShopLayout's (shop2-import's; every motion is relative to layout:Rest(part), in its Px
	units; a missing method degrades); ink is ShopPage.ShopInk's. Both are required with pcall; without them no-op stand-ins
	keep the screen working. Time: one clock, advanced only by Step(dt) (specs step it). Fades go through a fader with the
	rest values taken at bind (and at each card's clone), written only while something fades. Runtime parts carry
	LobbyRuntime and go in Destroy().
	Owner: Shop v2 build, session shop2-page (reference/shop_v2/build/page/CHANGES.md).
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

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
local PAGE_H = 2160 -- the page's design height (the gui's PageHeight attribute wins)
local MAX_DT = 0.25
local PAD_ACTION = "ShopPagePad"
local KEY_ACTION = "ShopPageKeys"
local PAD_PRIORITY = 3101 -- one above the menus (3100) and LobbyController's InputRouting (3050), only while shown
local TAP_SLOP = 12 -- GUI px a touch may travel and still be a tap: a swipe of the touch row never buys or inspects
local STATE_TEXT_K = 0.72 -- the ✓ OWNED / SOON line: 0.72 x the price's text (the preview's "done" label)
local RING_PAD = 8 -- design px between the focus ring and the button it frames (the preview's ring box)
local OWNED_TEXT = "✓ OWNED"
local SOON_TEXT = "SOON"
local ODDS_FULL = 52 -- the percent that fills an odds bar (the preview: 200 px at 52 %)
local ROW_GAP = 12 -- design px between the gift picker's rows (the preview: 74 tall, 86 apart)
local PICKER_ROW_H = 74
local TOAST_DY = 30 -- E17: the toast rises from this many design px below
local DIM_PAD = 2 -- design px a shine's white fallback sits inside a card's face
-- the label beside the gem icon on a gem price (Figma 43.4, 9.6, 116.3 x 33 inside the 163.2 x 51.5 price)
local GEM_LABEL_POSITION = UDim2.fromScale((43.4 + 116.3 / 2) / 163.2, (9.6 + 33 / 2) / 51.5)
local GEM_LABEL_SIZE = UDim2.fromScale(116.3 / 163.2, 33 / 51.5)
-- a weapon render's box on a deal's face (the frame's three skins: x 6.4..244.4, y 53..203 of the 250.73 x 336.88 face)
local WEAPON_BOX = { 125.4 / 250.73, 128 / 336.88, 238 / 250.73, 150 / 336.88 }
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
-- CONTRACT §5.1: the page's sections in order, their template frames, card kinds and key prefixes; Row / first column
-- feed the pad graph (D43: the board's six columns; the Featured card holds columns 1-3 of the first two rows)
local SECTIONS = {
	{ Id = "Deals", Frame = "DailyDeals", Kind = "Deal", Prefix = "Deal", Row = 1, Col = 4, Lower = false },
	{ Id = "Offers", Frame = "CratesBoosts", Kind = "Offer", Prefix = "Offer", Row = 2, Col = 4, Lower = false },
	{ Id = "GemPacks", Frame = "GemPacks", Kind = "GemPack", Prefix = "GemPack", Row = 3, Col = 1, Lower = true },
	{ Id = "CoinPacks", Frame = "CoinPacks", Kind = "CoinPack", Prefix = "CoinPack", Row = 4, Col = 1, Lower = true },
}
local SECTION_ORDER = { "Featured", "Deals", "Offers", "GemPacks", "CoinPacks" }
local FEATURED_COL = 2 -- the Featured price's column (its middle, x 655 of the board)

local ShopPage = {}
ShopPage.Design = "Page"
ShopPage.Version = "ShopPage"
ShopPage.RuntimeAttribute = RUNTIME
ShopPage.Sections = SECTIONS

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
		error("ShopPage: the template has no " .. root.Name .. "." .. path, 3)
	end
	return node
end
-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) an instance's class never changes: each IsA answer is asked of
-- the engine once per instance (Step checks the same parts every frame); anything not an Instance is asked as before
local classOf: { [Instance]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
local function isA(object: any, className: string): boolean
	if typeof(object) ~= "Instance" then
		return object:IsA(className)
	end
	local known = classOf[object]
	if known == nil then
		known = {}
		classOf[object] = known
	end
	local answer = known[className]
	if answer == nil then
		answer = object:IsA(className)
		known[className] = answer
	end
	return answer
end
local function gui(node: any): GuiObject?
	return if typeof(node) == "Instance" and isA(node, "GuiObject") then node else nil
end
local function textOf(node: any): TextLabel?
	return if typeof(node) == "Instance" and (isA(node, "TextLabel") or isA(node, "TextButton")) then node else nil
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
-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) the press's eased depth at `time`, at module scope (pressAmount
-- made it as a closure on every call: every frame for every button pressed once)
local function pressDown(p: Press, down: any, time: number): number
	return ShopMotion.ease(down, (time - p.DownAt) / down.Time)
end
local function pressAmount(p: Press, t: number, down: any, up: any): number
	if p.DownAt < -1e8 then
		return 0
	end
	if p.UpAt < p.DownAt or t < p.UpAt then
		return pressDown(p, down, t)
	end
	local u = (t - p.UpAt) / up.Time
	if u >= 1 then
		return 0
	end
	return pressDown(p, down, p.UpAt) * (1 - ShopMotion.ease(up, u)) -- Back Out: a little past rest on the way back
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
		elseif object:IsA("ImageLabel") or object:IsA("ImageButton") or object:IsA("ViewportFrame") then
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

-- drops the fade branches rooted at (or under) `roots` and every prop of an object that left the screen (a card or a
-- pop-up row the binder destroyed)
local function forgetNodes(F: Fader, roots: { [Instance]: boolean })
	local keep: { FadeNode } = {}
	local gone: { [FadeNode]: boolean } = {}
	for _, node in F.Nodes do
		local parent = node.Parent
		if roots[node.Root] or (parent ~= nil and gone[parent]) then
			gone[node] = true
			F.ByRoot[node.Root] = nil
			for _, p in node.Props do
				F.Known[p.Object] = nil
			end
		else
			table.insert(keep, node)
		end
	end
	F.Nodes = keep
end

local function pruneProps(F: Fader)
	for _, node in F.Nodes do
		local props = node.Props
		for i = #props, 1, -1 do
			local object = props[i].Object
			if object.Parent == nil then
				F.Known[object] = nil
				table.remove(props, i)
			end
		end
	end
	for object in F.Skip do
		if object.Parent == nil then
			F.Skip[object] = nil
		end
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
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) a part only this binder moves (a card, its Face, Tag, CountSplat:
	-- _makeCard): _commit compares with its last write (LastP / LastSize) instead of reading the part back every frame
	Own: boolean,
	LastP: UDim2?,
	LastSize: UDim2?,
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

-- the design size (px of the 1920 x 1080 board) of a part, from the template's authored Scale sizes; the page's canvas
-- (the children of the Page ScrollingFrame) is DESIGN_W x the PageHeight (CONTRACT §3: Content is 1920 x 2160)
local function designSize(part: Instance, board: Instance, cache: { [Instance]: Vector2 }, pageH: number): Vector2
	local cached = cache[part]
	if cached ~= nil then
		return cached
	end
	local result: Vector2
	if part == board or not part:IsA("GuiObject") then
		result = Vector2.new(DESIGN_W, DESIGN_H)
	else
		local parent = part.Parent
		local outer: Vector2
		if parent == nil or parent == board or not parent:IsA("GuiObject") then
			outer = Vector2.new(DESIGN_W, DESIGN_H)
		elseif parent:IsA("ScrollingFrame") then
			local window = designSize(parent, board, cache, pageH)
			outer = if parent.Name == "Page" then Vector2.new(window.X, pageH) else window
		else
			outer = designSize(parent, board, cache, pageH)
		end
		local size = (part :: GuiObject).Size
		result = Vector2.new(size.X.Scale * outer.X + size.X.Offset, size.Y.Scale * outer.Y + size.Y.Offset)
	end
	cache[part] = result
	return result
end

----------------------------------------------------------------------------------------------------------- stand-ins
-- Used when ShopLayout / ShopInk are missing or fail: the screen still works on the board as designed (no page scroll).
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
for _, name in { "Open", "Press", "Stamp", "Dry", "Grant", "Dot", "Sticker", "Point", "Deny", "Close", "Clear", "Destroy", "Gift", "GiftSent", "Land", "Flick" } do
	(NoInk :: any)[name] = function(self: any)
		self.Calls[name] = (self.Calls[name] or 0) + 1
	end
end
for _, name in { "Gems", "Coins", "Spend" } do
	(NoInk :: any)[name] = function(self: any, _from: any, _to: any, _count: any, _onEach: any)
		self.Calls[name] = (self.Calls[name] or 0) + 1
	end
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
		warn("[ShopPage] " .. name .. " failed to load: " .. tostring(result))
		return nil
	end
	return result
end

-- a lazily required client module (CardShine, WeaponModels); false once it failed (never retried)
local lazyCache: { [string]: any } = {}
local function lazy(name: string, find: () -> Instance?): any
	local cached = lazyCache[name]
	if cached ~= nil then
		return if cached == false then nil else cached
	end
	local ok, result = pcall(function(): any
		local module = find()
		return if module ~= nil and module:IsA("ModuleScript") then require(module) :: any else nil
	end)
	lazyCache[name] = if ok and result ~= nil then result else false
	return if ok then result else nil
end
local function cardShine(): any
	return lazy("CardShine", function(): Instance?
		local ui = Client:FindFirstChild("UI")
		return if ui ~= nil then ui:FindFirstChild("CardShine") else nil
	end)
end
local function weaponModels(): any
	return lazy("WeaponModels", function(): Instance?
		return LobbyModule:FindFirstChild("WeaponModels")
	end)
end

----------------------------------------------------------------------------------------------------------- pictures
local PICTURE_PROPS = { "Image", "ImageColor3", "ImageRectOffset", "ImageRectSize", "ScaleType", "SliceCenter", "SliceScale", "ResampleMode" }

-- a picture's look (everything but its transparency, which the fader owns)
local function pictureOf(source: Instance?): { [string]: any }?
	if source == nil or not (source:IsA("ImageLabel") or source:IsA("ImageButton")) then
		return nil
	end
	local look: { [string]: any } = {}
	for _, name in PICTURE_PROPS do
		local ok, value = pcall(function(): any
			return (source :: any)[name]
		end)
		if ok then
			look[name] = value
		end
	end
	return look
end

local function paint(target: Instance?, look: { [string]: any }?)
	if target == nil or look == nil or not (target:IsA("ImageLabel") or target:IsA("ImageButton")) then
		return
	end
	for name, value in look do
		if (target :: any)[name] ~= value then
			pcall(function()
				(target :: any)[name] = value
			end)
		end
	end
end

local function setVisible(object: Instance?, on: boolean)
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) the class from isA's cache (Step checks the same parts every frame)
	local g: any = object
	if g ~= nil and isA(g, "GuiObject") and g.Visible ~= on then
		g.Visible = on
	end
end

-- a source picture's box (Position / Size in Scale of a card's Face) moved into Scale of `item` (a box of that Face too):
-- the picture becomes item's child and moves / pops with it
local function boxInItem(item: GuiObject, position: UDim2, size: UDim2): (UDim2, UDim2)
	local ip, is = item.Position, item.Size
	local iw, ih = math.max(is.X.Scale, 1e-4), math.max(is.Y.Scale, 1e-4)
	return UDim2.fromScale(0.5 + (position.X.Scale - ip.X.Scale) / iw, 0.5 + (position.Y.Scale - ip.Y.Scale) / ih),
		UDim2.fromScale(size.X.Scale / iw, size.Y.Scale / ih)
end

----------------------------------------------------------------------------------------------------------- records
type PriceRec = {
	Key: string,
	Kind: string, -- "Featured" | "Deal" | "Offer" | "GemPack" | "CoinPack"
	Button: GuiButton,
	Mover: Mover,
	Node: FadeNode?,
	Card: any?,
	TurnTo: number,
	Face: Look?,
	SelectedFace: Look?,
	OwnedFace: Look?,
	Label: TextLabel?,
	LabelLook: Look?,
	LabelRest: { UDim2 }?,
	GemIcon: GuiObject?,
	GemLook: Look?,
	StateLabel: TextLabel?,
	StateLook: Look?,
	State: string,
	Currency: string,
	PriceText: string?,
	StateText: string?,
	Gems: number?,
	Amount: number?,
	Hot: boolean,
	Hover: Anim,
	Press: Press,
	Sel: Anim,
	SelFace: Anim,
	Dark: Anim,
	Wait: Anim,
	Stamped: boolean,
	ShakeAt: number,
	ShakeSpec: any,
	PopAt: number,
	PopExtra: number,
	GrantPending: boolean,
	Touch: { Pos: Vector3?, Canvas: Vector2?, Scroller: ScrollingFrame?, Dragged: boolean }?,
}

----------------------------------------------------------------------------------------------------------- new
function ShopPage.new(screenGui: ScreenGui, ctx: any, actions: any): any
	assert(typeof(screenGui) == "Instance" and screenGui:IsA("LayerCollector"), "ShopPage.new: a ScreenGui is needed")
	local o = if type(ctx) == "table" then ctx else {}
	local self = setmetatable({}, Binder) :: any
	self.Gui = screenGui
	self.Preview = nil
	self.Design = ShopPage.Design
	self._ctx = o
	self._actions = if type(actions) == "table" then actions else {}
	self._ctl = {} -- ShopController's actions
	self._t = 0
	self._phase = "Hidden" -- Hidden | Shown | Opening | Closing | Closed
	self._serial = 0
	self._introAt = nil :: number?
	self._introSerial = 0
	self._introLower = false -- this open plays GEM PACKS / COIN PACKS too (touch rows, RevealOnView off)
	self._introEnd = 0
	self._noWipe = false
	self._closeAt = nil :: number?
	self._closeDone = nil :: (() -> ())?
	self._closePlan = nil :: any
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
	self._restricted = false
	self._pointPending = nil :: string?
	self._pointAt = nil :: number?
	self._pointSection = nil :: string?
	self._headerPopAt = {} :: { [string]: number }
	self._revealed = {} :: { [string]: number } -- M14: when each lower section dropped in (once per open)
	self._revealPlanned = {} :: { [string]: boolean }
	self._toast = nil :: any
	self._bubble = nil :: any
	self._pop = nil :: any
	self._spendAt = -1e9
	self._shineT0 = 0
	self._denied = nil :: string?
	self._plusAt = -1e9
	self._followed = nil :: GuiObject?
	self._lastSection = "Featured"
	local pageH = screenGui:GetAttribute("PageHeight")
	self._pageH = if type(pageH) == "number" and pageH > 0 then pageH else PAGE_H
	self._own = {} :: { [Instance]: { Position: UDim2, Size: UDim2, Adopted: boolean } }
	self._cards = {} :: { [string]: any }
	self._sections = {} :: { [string]: any }
	self._prices = {} :: { [string]: PriceRec }
	self._gifts = {} :: { [string]: any }
	self._clones = {} :: { [Instance]: boolean }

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

-- every part of CONTRACT §3 this binder reads (the frames, the Featured price, the sections and Templates.Card are required)
function Binder._bindTemplate(self: any)
	local root = self.Gui
	local p: { [string]: any } = {}
	p.Screen = need(root, "Screen")
	p.Board = need(p.Screen, "Board")
	p.Background = find(p.Screen, "Background")
	p.Templates = need(p.Screen, "Templates")
	p.Page = find(p.Board, "Page")
	p.Content = find(p.Page, "Content")
	local content = p.Content or p.Page or p.Board
	p.ContentRoot = content
	p.SplatsBehind = find(content, "SplatsBehind")
	p.Featured = need(content, "Featured")
	p.FBase = find(p.Featured, "Base")
	p.FPanel = find(p.Featured, "Panel")
	p.FShine = find(p.Featured, "PanelShine") or find(p.FPanel, "Shine")
	p.KoiAK = find(p.Featured, "KoiAK")
	p.KoiPistol = find(p.Featured, "KoiPistol")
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
	p.FGift = find(p.Featured, "GiftBtn") or find(p.Price, "GiftBtn")
	p.Left = find(p.Board, "Left")
	p.Back = need(p.Board, "Left.BackBtn")
	p.Right = find(p.Board, "Right")
	p.ScrollBar = find(p.Board, "ScrollBar")
	p.Fly = find(p.Board, "FlyLayer")
	p.Pop = find(p.Board, "Pop")
	p.Dim = find(p.Pop, "Dim")
	p.Confirm = find(p.Pop, "GemConfirm")
	p.Picker = find(p.Pop, "GiftPicker")
	p.Toast = find(p.Pop, "Toast")
	p.Bubble = find(p.Pop, "Bubble")
	p.Ring = find(p.Board, "FocusRing")
	p.TCard = need(p.Templates, "Card")
	p.TCardWide = find(p.Templates, "CardWide") or p.TCard
	p.TRarities = find(p.Templates, "Rarities")
	p.TTags = find(p.Templates, "Tags")
	p.TPiles = find(p.Templates, "Piles")
	p.TItems = find(p.Templates, "Items")
	p.TOddsRow = find(p.Templates, "OddsRow")
	p.TPlayerRow = find(p.Templates, "PlayerRow")
	self._p = p

	-- the sections (CONTRACT §3: Header, Refresh (deals), Cards.Slot1..n; a slot's Wide attribute = the wide box)
	for order, def in SECTIONS do
		local frame = need(content, def.Frame)
		local holder = find(frame, "Cards") or frame
		local slots: { GuiObject } = {}
		local i = 1
		while true do
			local slot = holder:FindFirstChild("Slot" .. i)
			if slot == nil or not slot:IsA("GuiObject") then
				break
			end
			slots[i] = slot
			i += 1
		end
		if #slots == 0 then
			error("ShopPage: the template has no " .. def.Frame .. ".Cards.Slot1", 2)
		end
		self._sections[def.Id] = {
			Def = def,
			Id = def.Id,
			Order = order,
			Frame = frame,
			Header = find(frame, "Header"),
			HeaderLabel = find(frame, "Header.Label"),
			Refresh = find(frame, "Refresh"),
			Holder = holder,
			Slots = slots,
			Cards = {} :: { any }, -- in slot order (left-packed)
			Lower = def.Lower,
		}
	end

	-- the counters (Right.Coins / Right.Gems: Icon, Holder, Count, PlusBtn, Gain)
	self._counters = {}
	for _, name in { "Coins", "Gems" } do
		local frame = find(p.Right, name)
		if frame ~= nil then
			local gain = find(frame, "Gain")
			self._counters[name] = {
				Name = name,
				Frame = frame,
				Icon = find(frame, "Icon"),
				Count = find(frame, "Count"),
				Plus = find(frame, "PlusBtn"),
				Gain = gain,
				GainColor = if textOf(gain) then (gain :: any).TextColor3 else nil,
				From = nil :: number?,
				To = nil :: number?,
				At = -1e9,
				Spec = nil :: any,
				Shown = nil :: string?,
				BumpAt = -1e9,
				GainAt = -1e9,
				GainText = nil :: string?,
				GainSpec = T.Buy.Gain,
				Flying = nil :: any,
				Hold = nil :: number?,
				Hover = anim(0),
				Press = press(),
				Hot = false,
			}
		end
	end
	self._back = { Hover = anim(0), Press = press(), Hot = false }

	-- the tag looks (EPIC, LEGENDARY, NEW, POPULAR, BEST VALUE): Templates.Tags, then the card templates' own
	self._tagLooks = {}
	local function learn(label: Instance?, shape: Instance?, name: string?)
		local text = name or (if label ~= nil then Common.labelText(label) else nil)
		if type(text) ~= "string" or text == "" or self._tagLooks[text] ~= nil then
			return
		end
		self._tagLooks[text] = {
			TextColor3 = if textOf(label) then (label :: any).TextColor3 else nil,
			Picture = pictureOf(shape),
		}
	end
	if p.TTags ~= nil then
		for _, entry in p.TTags:GetChildren() do
			learn(entry:FindFirstChild("Label"), entry:FindFirstChild("Shape"), entry.Name)
		end
	end
	for _, card in { p.TCard, p.TCardWide } do
		learn(find(card, "Tag.Label"), find(card, "Tag.Shape"), nil)
	end

	-- the rarity looks (D47): Templates.Rarities.<Rarity> { Plate, Face, PlateWide, FaceWide, Shine?, ShineWide? }
	self._rarities = {}
	if p.TRarities ~= nil then
		for _, entry in p.TRarities:GetChildren() do
			self._rarities[entry.Name] = {
				Plate = pictureOf(entry:FindFirstChild("Plate")),
				Face = pictureOf(entry:FindFirstChild("Face")),
				PlateWide = pictureOf(entry:FindFirstChild("PlateWide")),
				FaceWide = pictureOf(entry:FindFirstChild("FaceWide")),
				Shine = entry:FindFirstChild("Shine"),
				ShineWide = entry:FindFirstChild("ShineWide"),
			}
		end
	end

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
	local size = if parent ~= nil then designSize(parent, self._p.Board, self._design, self._pageH) else Vector2.new(DESIGN_W, DESIGN_H)
	if parent ~= nil and parent:IsA("ScrollingFrame") then
		size = Vector2.new(size.X, if parent.Name == "Page" then self._pageH else size.Y)
	end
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
		Own = false, -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) _makeCard marks a card's own parts
		LastP = nil,
		LastSize = nil,
	}
	table.insert(self._movers, m)
	self._moverOf[object] = m
	return m
end

-- a mover that leaves (its card is gone): its part keeps whatever it shows; nothing writes it again
function Binder._dropMover(self: any, part: Instance?)
	if part == nil then
		return
	end
	local m = self._moverOf[part]
	if m == nil then
		return
	end
	self._moverOf[part] = nil
	local index = table.find(self._movers, m)
	if index ~= nil then
		table.remove(self._movers, index)
	end
end

function Binder._newPrice(self: any, key: string, kind: string, button: GuiButton, card: any?): PriceRec
	local rec: any = {
		Key = key,
		Kind = kind,
		Button = button,
		Mover = self:_mover(button, 0),
		Card = card,
		TurnTo = if kind == "Featured" then (T.Select.Turn.FeaturedTo or T.Select.Turn.To) else T.Select.Turn.To,
		State = "Buy",
		Currency = "Robux",
		Hot = false,
		Hover = anim(0),
		Press = if card ~= nil then card.Press else press(), -- a card's price and face press together (D26)
		Sel = anim(0),
		SelFace = anim(0),
		Dark = anim(0),
		Wait = anim(0),
		Stamped = false,
		ShakeAt = -1e9,
		ShakeSpec = T.Soon,
		PopAt = -1e9,
		PopExtra = 0,
		GrantPending = false,
		Touch = nil,
	}
	self._prices[key] = rec
	if card ~= nil then
		card.Price = rec
	end
	return rec
end

function Binder._newGift(self: any, key: string, button: Instance?, card: any?): any
	if button == nil or not button:IsA("GuiButton") then
		return nil
	end
	button.Selectable = false -- the pad gifts with X (D43); the ring stays on the prices
	local g = {
		Key = key,
		Button = button,
		Mover = self:_mover(button),
		Card = card,
		State = "Hidden",
		Shown = false,
		AppearAt = -1e9,
		SentAt = -1e9,
		Hover = anim(0),
		Press = press(),
		Hot = false,
		Node = nil :: FadeNode?,
	}
	button.Visible = false
	self._gifts[key] = g
	if card ~= nil then
		card.Gift = g
	end
	return g
end

function Binder._buildLayout(self: any)
	local p = self._p
	-- every template part that moves gets its mover (and so its Pose) before any layout or UiFx touches it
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
		KoiAK = self:_mover(p.KoiAK),
		KoiPistol = self:_mover(p.KoiPistol),
		Back = self:_mover(p.Back),
		Board = self:_mover(p.Board),
		Confirm = self:_mover(p.Confirm),
		Picker = self:_mover(p.Picker),
		Toast = self:_mover(p.Toast),
		Bubble = self:_mover(p.Bubble),
	}
	for _, sec in self._sections do
		sec.HeaderMover = self:_mover(sec.Header)
		sec.RefreshMover = self:_mover(sec.Refresh)
	end
	for _, cn in self._counters do
		cn.Mover = self:_mover(cn.Frame)
		cn.IconMover = self:_mover(cn.Icon)
		cn.CountMover = self:_mover(cn.Count)
		cn.PlusMover = self:_mover(cn.Plus)
		cn.GainMover = self:_mover(cn.Gain)
	end
	self:_newPrice("Featured", "Featured", p.FBuy, nil)
	self:_newGift("Featured", p.FGift, nil)

	-- ShopLayout (device layouts + the page scroll) or the board as designed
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
			-- (2026-11-12, audit client_ui_lobby#38) no page scroll while Roblox's purchase prompt is up
			WheelBlocked = function(): boolean
				local open = self._purchase
				return open ~= nil and open.Phase == "Prompt"
			end,
			OnTouchArea = function(plus: any, which: any)
				self:_activatePlus(if which == "Coins" or which == "Gems" then which else (if plus ~= nil and plus:FindFirstAncestor("Coins") then "Coins" else "Gems"), false)
			end,
		})
		if ok and type(result) == "table" then
			layout = result
		else
			warn("[ShopPage] ShopLayout.new failed: " .. tostring(result))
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

-- a price's own parts: the faces' looks, the label (and its gem-price box), the GemIcon, the ✓ OWNED / SOON line
function Binder._priceParts(self: any, rec: PriceRec)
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
	local gem = find(button, "GemIcon")
	if gem ~= nil and gem:IsA("GuiObject") then
		rec.GemIcon = gem
		rec.GemLook = lookOf(gem, if gem:IsA("ImageLabel") or gem:IsA("ImageButton") then "ImageTransparency" else "BackgroundTransparency", true)
		gem.Visible = false
	end
	if label ~= nil then
		rec.PriceText = label.Text
		rec.LabelRest = { label.Position, label.Size }
		local state = cleanCopy(label, "StateLabel")
		state.Text = OWNED_TEXT
		state.TextColor3 = C.OwnedLabel
		state.ZIndex = label.ZIndex + 1
		state.Visible = true
		state.Position = label.Position
		state.Size = label.Size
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
		mark(state)
		if rec.Card == nil then
			table.insert(self._runtime, state)
		end
		state.Parent = label.Parent
		rec.StateLabel = state
		rec.LabelLook = lookOf(label, "TextTransparency", true)
		rec.StateLook = lookOf(state, "TextTransparency", true)
	end
end

-- the parts of a price the binder fades itself (never the fader's)
local function skipPrice(F: Fader, rec: PriceRec)
	local button = rec.Button
	for _, name in { "Face", "SelectedFace", "OwnedFace", "Splat", "GemIcon" } do
		local part = button:FindFirstChild(name)
		if part ~= nil then
			F.Skip[part] = true
		end
	end
	if rec.Label ~= nil then
		F.Skip[rec.Label] = true
	end
	if rec.StateLabel ~= nil then
		F.Skip[rec.StateLabel] = true
	end
end

-- a transparent hit area over a card's art (D8: inspect)
function Binder._artHit(self: any, parent: Instance?, key: string, owned: boolean): TextButton?
	if parent == nil then
		return nil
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
	mark(hit)
	if owned then
		table.insert(self._runtime, hit)
	end
	hit.Parent = parent
	return hit
end

-- the binder's own template parts: the Featured price's state line, the rolling texts' copies, the Featured art hit area,
-- the invisible selection image (the focus ring is ours), the pop-ups' looks
function Binder._buildRuntime(self: any)
	local p = self._p
	local blank = Instance.new("Frame")
	blank.Name = "ShopNoRing"
	blank.BackgroundTransparency = 1
	blank.BorderSizePixel = 0
	blank.Size = UDim2.fromScale(1, 1)
	mark(blank)
	table.insert(self._runtime, blank)
	blank.Parent = p.Templates
	self._blank = blank

	self:_priceParts(self._prices.Featured)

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
			mark(c)
			table.insert(self._runtime, c)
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
			H = math.max(designSize(text, p.Board, self._design, self._pageH).Y, 1),
		}
	end
	self._rollEnds = roll(p.TimerLabel)
	self._rollRefresh = roll(self._sections.Deals.Refresh)
	self._rolls = { self._rollEnds, self._rollRefresh } -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) made once

	-- D8: the Featured art inspects (the panel with the two Koi skins)
	self._artHits = {}
	self._artHits.Featured = self:_artHit(p.FPanel or p.FBase, "Featured", true)

	-- the counters' "+N" and the toast / bubble / pop-ups start hidden
	for _, cn in self._counters do
		cn.GainLook = lookOf(cn.Gain, "TextTransparency", true)
		setVisible(cn.Gain, false)
		cn.Shown = Common.labelText(cn.Count)
	end
	setVisible(p.Pop, false)
	for _, part in { p.Confirm, p.Picker, p.Toast, p.Bubble } do
		setVisible(part, false)
	end
	if p.Dim ~= nil and p.Dim:IsA("GuiObject") then
		p.Dim.Visible = false
		p.Dim.BackgroundTransparency = 1
		p.Dim.Active = true -- a click on the dim cancels (a pop-up's CANCEL); it also keeps clicks off the page
	end
	-- the pop-ups' parts the binder fills
	local cf = p.Confirm
	self._confirmParts = if cf ~= nil
		then {
			Tile = find(cf, "Tile"),
			Plate = find(cf, "Tile.Plate"),
			Face = find(cf, "Tile.Face"),
			Item = find(cf, "Tile.Item"),
			Name = find(cf, "Name"),
			Sub = find(cf, "Sub"),
			PriceLabel = find(cf, "Price.Label"),
			Odds = find(cf, "Odds"),
			OddsList = find(cf, "Odds.List"),
			Cancel = find(cf, "CancelBtn"),
			Buy = find(cf, "BuyBtn"),
			BuyLabel = find(cf, "BuyBtn.Label"),
			Panel = find(cf, "Panel"),
		}
		else {}
	local cp = self._confirmParts
	-- the template's BUY button: "BUY 600" (the stand-in) or the number beside its GemIcon (Figma 2037:83: "600")
	local authoredBuy = Common.labelText(cp.BuyLabel)
	cp.BuyPrefix = if type(authoredBuy) == "string" and string.find(string.upper(authoredBuy), "BUY", 1, true) ~= nil then "BUY " else ""
	cp.Rest = {}
	for _, name in { "Panel", "Cancel", "Buy" } do
		local part = cp[name]
		if part ~= nil and part:IsA("GuiObject") then
			cp.Rest[name] = { part.Position, part.Size }
		end
	end
	if cf ~= nil and cf:IsA("GuiObject") then
		cp.Rest.Self = { cf.Position, cf.Size }
	end
	local pk = p.Picker
	self._pickerParts = if pk ~= nil
		then {
			Box = find(pk, "Search.Box"),
			List = find(pk, "List"),
			Status = find(pk, "Status"),
			Cancel = find(pk, "CancelBtn"),
			Title = find(pk, "Title"),
			Sub = find(pk, "Sub"),
		}
		else {}
	setVisible(self._pickerParts.Status, false)
	local ts = p.Toast
	self._toastParts = if ts ~= nil
		then {
			Icon = find(ts, "Icon"),
			Line1 = find(ts, "Line1"),
			Line2 = find(ts, "Line2"),
			Action = find(ts, "ActionBtn"),
			ActionLabel = find(ts, "ActionBtn.Label"),
			Line1Color = if textOf(find(ts, "Line1")) then (find(ts, "Line1") :: any).TextColor3 else nil,
		}
		else {}
	self._bubbleLabel = find(p.Bubble, "Label")

	-- the focus ring: the ring frame and every part in it, each faded from its authored look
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
			if isText(part) then
				table.insert(self._ringLooks, lookOf(part, "TextTransparency", false) :: Look) -- the glyphs' A / X / Y
			end
		end
		ring.Visible = false
	end
	-- the ring's button glyphs (D43): A on every price; X only where a gift square shows; Y only where Y inspects
	self._ringGlyphs = {}
	for _, letter in { "A", "X", "Y" } do
		local glyph = if ring ~= nil then ring:FindFirstChild("Glyph" .. letter, true) else nil
		if glyph ~= nil and glyph:IsA("GuiObject") then
			self._ringGlyphs[letter] = glyph
		end
	end
	self._ringA = anim(0)
	self._ringTarget = nil :: GuiObject?
	self._ringFrom = nil :: { number }?
	self._ringAt = -1e9
	self._ringBox = nil :: { number }?
	-- the Featured panel's shine (E14): its white silhouette picture, when the template has one
	local cs = cardShine()
	if p.FShine ~= nil and p.FShine:IsA("GuiObject") and cs ~= nil then
		if p.FShine:FindFirstChildOfClass("UIGradient") == nil then
			pcall(cs.attach, p.FShine)
		end
		p.FShine.Visible = false
		self._featuredShine = p.FShine
	end
end

-- the template's fade branches (PLAN §5 M1 / M9): the background, the board, the Featured card and its parts, headers,
-- REFRESH IN, the counters, BACK, the pop-ups; each card adds its own branch when it is cloned
function Binder._buildFader(self: any)
	local p = self._p
	local F = newFader()
	local function skip(object: Instance?)
		if object ~= nil then
			F.Skip[object] = true
		end
	end
	skipPrice(F, self._prices.Featured)
	for _, r in { self._rollEnds, self._rollRefresh } do
		if r ~= nil then
			skip(r.A)
			skip(r.B)
		end
	end
	for _, cn in self._counters do
		skip(cn.Gain)
	end
	skip(p.Ring)
	skip(p.Fly)
	skip(p.Templates)
	skip(self._blank)
	skip(p.Dim)
	skip(self._featuredShine)
	local nodes: { [string]: FadeNode? } = {}
	nodes.Background = addNode(F, "Background", p.Background, nil)
	nodes.Board = addNode(F, "Board", p.Board, nil)
	nodes.Behind = addNode(F, "SplatsBehind", p.SplatsBehind, nodes.Board)
	nodes.Featured = addNode(F, "Featured", p.Featured, nodes.Board)
	for _, name in { "FTag", "Title", "Subtitle", "Rarity", "Includes", "Timer", "Old", "Discount", "KoiAK", "KoiPistol" } do
		nodes[name] = addNode(F, name, p[name], nodes.Featured)
	end
	nodes.FBuy = addNode(F, "FBuy", p.FBuy, nodes.Featured)
	self._prices.Featured.Node = nodes.FBuy
	local fg = self._gifts.Featured
	if fg ~= nil then
		fg.Node = addNode(F, "FGift", fg.Button, nodes.Featured)
	end
	for id, sec in self._sections do
		sec.HeaderNode = addNode(F, "Header:" .. id, sec.Header, nodes.Board)
		sec.RefreshNode = addNode(F, "Refresh:" .. id, sec.Refresh, nodes.Board)
	end
	for _, cn in self._counters do
		cn.Node = addNode(F, cn.Name, cn.Frame, nodes.Board)
	end
	nodes.Back = addNode(F, "Back", p.Back, nodes.Board)
	nodes.Pop = addNode(F, "Pop", p.Pop, nodes.Board)
	nodes.Confirm = addNode(F, "GemConfirm", p.Confirm, nodes.Pop)
	nodes.Picker = addNode(F, "GiftPicker", p.Picker, nodes.Pop)
	nodes.Toast = addNode(F, "Toast", p.Toast, nodes.Pop)
	nodes.Bubble = addNode(F, "Bubble", p.Bubble, nodes.Pop)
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
			warn("[ShopPage] ShopInk.new failed: " .. tostring(result))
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
		warn("[ShopPage] ShopInk:" .. method .. " failed: " .. tostring(problem))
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
		warn("[ShopPage] ShopLayout:" .. method .. " failed: " .. tostring(result))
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
			warn("[ShopPage] ShopController " .. name .. " failed: " .. tostring(result))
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
				warn("[ShopPage] ShopController failed to load: " .. tostring(result))
			end
			return
		end
		controller = result
	end
	if type(controller) ~= "table" or type(controller.Bind) ~= "function" then
		return
	end
	self._ctlBound = true
	local ok, result = pcall(controller.Bind, controller, self)
	if not ok then
		warn("[ShopPage] ShopController:Bind failed: " .. tostring(result))
	elseif type(result) == "table" then
		self:SetActions(result)
	end
end

-- CONTRACT §4.2: the actions the binder calls (ShopController:Bind gives them; a missing one is a no-op)
local ACTION_NAMES = { "OnBuy", "OnGift", "OnInspect", "OnPlus", "OnBack", "OnConfirm", "OnGiftSearch", "OnGiftPick", "OnGiftCancel", "OnToastAction" }
ShopPage.Actions = ACTION_NAMES

function Binder.SetActions(self: any, actions: any)
	if type(actions) ~= "table" then
		return
	end
	for _, name in ACTION_NAMES do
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
			warn("[ShopPage] a timed step failed: " .. tostring(problem))
		end
	end
end

----------------------------------------------------------------------------------------------------------- the cards
-- a part's rest: a clone's authored box until the layout adopts its card (then the layout's), else the layout's
function Binder._rest(self: any, part: GuiObject): (UDim2, UDim2)
	local own = self._own[part]
	if own ~= nil and not own.Adopted then
		return own.Position, own.Size
	end
	local layout = self._layout
	local ok, position, size = pcall(layout.Rest, layout, part)
	if ok and typeof(position) == "UDim2" and typeof(size) == "UDim2" then
		return position, size
	end
	if own ~= nil then
		return own.Position, own.Size
	end
	return part.Position, part.Size
end

-- CONTRACT §4.2: a card is a clone of Templates.Card / CardWide in its section's slot, named Card_<Key> (attributes
-- ShopCard, Key, Wide); a wide card in a small slot (or the reverse) keeps its own shape from the slot's left edge
function Binder._makeCard(self: any, sec: any, index: number, wide: boolean, key: string): any
	local p = self._p
	local slot = sec.Slots[index]
	local source = if wide then p.TCardWide else p.TCard
	local frame = source:Clone() :: GuiObject
	frame.Name = "Card_" .. key
	frame.Visible = true
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	local slotWide = slot:GetAttribute("Wide") == true
	if wide == slotWide or source == p.TCardWide and p.TCardWide == p.TCard then
		frame.Position = UDim2.fromScale(0.5, 0.5)
		frame.Size = UDim2.fromScale(1, 1)
	else
		local k = if wide then 552.4 / 258.39 else 258.39 / 552.4
		frame.Size = UDim2.fromScale(k, 1)
		frame.Position = UDim2.fromScale(k / 2, 0.5)
	end
	frame.Rotation = 0
	for _, d in frame:GetDescendants() do
		if d.Name == "UiFxHitArea" then
			d:Destroy() -- UiFx makes its own
		end
	end
	mark(frame)
	frame:SetAttribute("ShopCard", true)
	frame:SetAttribute("Key", key)
	frame:SetAttribute("Wide", wide)
	self._own[frame] = { Position = frame.Position, Size = frame.Size, Adopted = false }
	for _, d in frame:GetDescendants() do
		if d:IsA("GuiObject") then
			self._own[d] = { Position = d.Position, Size = d.Size, Adopted = false }
		end
	end
	frame.Parent = slot
	setVisible(slot, true)
	self._clones[frame] = true

	local face = find(frame, "Face")
	local c: any = {
		Key = key,
		Kind = sec.Def.Kind,
		Id = nil,
		Section = sec,
		Index = index,
		Slot = slot,
		Wide = wide,
		Frame = frame,
		Face = face,
		FaceArt = find(face, "Art"),
		Plate = find(frame, "Plate"),
		Item = find(face, "Item"),
		Tag = find(frame, "Tag"),
		TagShape = find(frame, "Tag.Shape"),
		TagLabel = find(frame, "Tag.Label"),
		NameLabel = frame:FindFirstChild("Name"), -- a child named "Name" (never frame.Name: that's the string)
		Sub = find(frame, "Sub"),
		Button = need(frame, "BuyBtn"),
		Count = find(frame, "CountSplat"),
		CountLabel = find(frame, "CountSplat.Label"),
		PointerIn = false,
		Lift = anim(0),
		Press = press(),
		ItemPopAt = -1e9,
		ItemPop = T.Buy.ItemPop,
		TagPopAt = -1e9,
		CountPopAt = -1e9,
		FlipAt = nil,
		FlipView = nil,
		FlipSwapped = false,
		BornAt = nil :: number?,
		ItemKey = nil :: string?,
		ItemExtra = nil :: Instance?,
		Rarity = nil :: string?,
		Shine = false,
		ShineObj = nil :: GuiObject?,
		ShineIx = 0,
		View = nil :: any,
		Ident = nil :: string?,
	}
	setVisible(c.Tag, false)
	setVisible(c.Count, false)
	c.Mover = self:_mover(frame)
	c.FaceMover = self:_mover(face)
	c.ItemMover = self:_mover(c.Item)
	c.TagMover = self:_mover(c.Tag)
	c.CountMover = self:_mover(c.Count)
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) the card itself, its Face, Tag and CountSplat: only this binder
	-- writes their Position / Size (ShopLayout lays out a card's Name, Sub, Item, BuyBtn, GiftBtn and their insides, never
	-- these; ShopInk, UiFx and UiScale write only their own parts / TextLabels), so _commit keeps its last write instead
	for _, name in { "Mover", "FaceMover", "TagMover", "CountMover" } do
		local m: Mover? = c[name]
		if m ~= nil then
			m.Own = true
			m.LastP, m.LastSize = m.Part.Position, m.Part.Size
		end
	end
	-- the template's Tag.LeftWithCount (card design px): with the count splat shown the tag starts there, clear of the splat
	local leftWithCount = if c.Tag ~= nil then c.Tag:GetAttribute("LeftWithCount") else nil
	if type(leftWithCount) == "number" and c.Tag:IsA("GuiObject") then
		local tag = c.Tag :: GuiObject
		local cardW = designSize(frame, p.Board, self._design, self._pageH).X
		local left = (tag.Position.X.Scale - tag.AnchorPoint.X * tag.Size.X.Scale) * cardW + tag.Position.X.Offset - tag.AnchorPoint.X * tag.Size.X.Offset
		c.TagShift = leftWithCount - left
		c.DesignW = cardW
	end
	local rec = self:_newPrice(key, c.Kind, c.Button, c)
	self:_priceParts(rec)
	self:_newGift(key, find(frame, "GiftBtn"), c)
	if c.Kind == "Deal" then
		c.ArtHit = self:_artHit(face, key, false)
		self._artHits[key] = c.ArtHit
	end
	-- its fade branch (taken at rest: a fresh clone)
	local F = self._fader
	skipPrice(F, rec)
	c.Node = addNode(F, key, frame, self._nodes.Board)
	c.ItemNode = addNode(F, key .. ".Item", c.Item, c.Node)
	c.TagNode = addNode(F, key .. ".Tag", c.Tag, c.Node)
	c.CountNode = addNode(F, key .. ".Count", c.Count, c.Node)
	rec.Node = addNode(F, key .. ".Price", c.Button, c.Node)
	if c.Gift ~= nil then
		c.Gift.Node = addNode(F, key .. ".Gift", c.Gift.Button, c.Node)
	end
	scan(F, frame, c.Node)
	for _, node in F.Nodes do
		node.Dirty = true
	end
	self._cards[key] = c
	self:_wireCard(c)
	-- the layout places it for the device (touch rows) and owns its rest from now (CONTRACT §4.4, shop2-import)
	local layout = self._layout
	if type(layout.Adopt) == "function" then
		local ok, problem = pcall(layout.Adopt, layout, frame)
		if ok then
			-- the card's parts only: the layout lays out what is inside a card, never the card itself (its slot holds
			-- it), so its Rest(frame) is the live box, and the card's mover then added its offset up every frame (lifted
			-- cards, waiting pack cards gone off the page: live playtest 2026-11-12); the frame keeps the binder's box
			for part, own in self._own do
				if part:IsDescendantOf(frame) then
					own.Adopted = true
				end
			end
		elseif not self._failed.LayoutAdopt then
			self._failed.LayoutAdopt = true
			warn("[ShopPage] ShopLayout:Adopt failed: " .. tostring(problem))
		end
	end
	self:_note("Card")
	return c
end

-- a card that leaves (fewer cards, another shape): its layout, movers, fade branch, price, gift and clone go
function Binder._dropCard(self: any, c: any)
	local frame = c.Frame
	if self._cards[c.Key] == c then
		self._cards[c.Key] = nil
	end
	local layout = self._layout
	if type(layout.Release) == "function" then
		pcall(layout.Release, layout, frame)
	end
	for _, part in { frame, c.Face, c.Item, c.Tag, c.Count, c.Button, if c.Gift ~= nil then c.Gift.Button else nil } do
		self:_dropMover(part)
	end
	forgetNodes(self._fader, { [frame] = true })
	if self._prices[c.Key] == c.Price then
		self._prices[c.Key] = nil
	end
	if c.Gift ~= nil and self._gifts[c.Key] == c.Gift then
		self._gifts[c.Key] = nil
	end
	if self._artHits[c.Key] == c.ArtHit then
		self._artHits[c.Key] = nil
	end
	local open = self._purchase
	if open ~= nil and open.Key == c.Key then
		self._purchase = nil
	end
	for part in self._own do
		if part == frame or part:IsDescendantOf(frame) then
			self._own[part] = nil
		end
	end
	if self._guards ~= nil then
		for button in self._guards do
			if button:IsDescendantOf(frame) then
				self._guards[button] = nil
			end
		end
	end
	self._clones[frame] = nil
	frame:Destroy()
	pruneProps(self._fader)
	self:_note("Drop")
end

-- one section from its SectionView: cards into the slots from the left (diff by Key .. Id; a new Day flips the deals)
function Binder._syncSection(self: any, sec: any, sv: any, live: boolean, dayChanged: boolean): boolean
	local views = if type(sv) == "table" and type(sv.Cards) == "table" then sv.Cards else {}
	if type(sv) == "table" and type(sv.Title) == "string" then
		setText(sec.HeaderLabel, sv.Title)
	end
	if sec.Id == "Deals" and type(sv) == "table" and type(sv.Refresh) == "string" then
		self:_rollText(self._rollRefresh, sv.Refresh, live)
	end
	local changed = false
	local used: { [number]: boolean } = {}
	local slotIndex = 1
	for _, d in views do
		if type(d) ~= "table" or type(d.Key) ~= "string" then
			continue
		end
		local slot = sec.Slots[slotIndex]
		if slot == nil then
			break -- more cards than slots: the rest isn't drawn
		end
		local wide = d.Wide == true
		local c = sec.Cards[slotIndex]
		if c ~= nil and (c.Wide ~= wide or c.Key ~= d.Key) then
			self:_dropCard(c)
			sec.Cards[slotIndex] = nil
			c = nil
		end
		local fresh = false
		if c == nil then
			c = self:_makeCard(sec, slotIndex, wide, d.Key)
			sec.Cards[slotIndex] = c
			fresh = true
			changed = true
			if live then
				c.BornAt = self._t -- arriving while shown: it drops in on its own
			end
		end
		used[slotIndex] = true
		local ident = d.Key .. "|" .. tostring(d.Id)
		if not fresh and dayChanged and sec.Id == "Deals" and c.Ident ~= ident then
			self:_flip(c, d, slotIndex)
		elseif not fresh and c.FlipAt ~= nil and not c.FlipSwapped then
			c.FlipView = d -- mid-flip: the newest content lands at the midpoint
		else
			self:_fillCard(c, d, live and not fresh and c.Ident == ident)
		end
		-- a wide card in a small slot covers the next one too
		local span = if wide and slot:GetAttribute("Wide") ~= true then 2 else 1
		for k = 1, span - 1 do
			used[slotIndex + k] = true
			local covered = sec.Cards[slotIndex + k]
			if covered ~= nil then
				self:_dropCard(covered)
				sec.Cards[slotIndex + k] = nil
			end
			setVisible(sec.Slots[slotIndex + k], false)
		end
		slotIndex += span
	end
	for index, c in sec.Cards do
		if not used[index] or c.Slot ~= sec.Slots[index] then
			self:_dropCard(c)
			sec.Cards[index] = nil
			changed = true
		end
	end
	for index, slot in sec.Slots do
		if sec.Cards[index] == nil then
			setVisible(slot, false)
		end
	end
	return changed
end

function Binder._fillCard(self: any, c: any, d: any, live: boolean)
	c.View = d
	c.Id = d.Id
	c.Ident = tostring(d.Key) .. "|" .. tostring(d.Id)
	if type(d.Kind) == "string" then
		c.Kind = d.Kind
		c.Price.Kind = d.Kind
	end
	self:_setRarity(c, d.Rarity)
	self:_setTag(c, d.Tag)
	setText(c.NameLabel, d.Name)
	setText(c.Sub, d.Sub)
	self:_setItem(c, d.Item)
	local count = if type(d.Count) == "string" and d.Count ~= "" then d.Count elseif type(d.Count) == "number" then "x" .. tostring(d.Count) else nil
	setVisible(c.Count, count ~= nil)
	if count ~= nil then
		setText(c.CountLabel, count)
	end
	c.CountText = count
	if type(d.Amount) == "number" then
		c.Price.Amount = d.Amount
	end
	if type(d.Price) == "table" then
		self:_setPrice(c.Price, d.Price, live)
	end
	self:_setGift(c.Gift, d.Gift, live)
	c.Shine = d.Shine == true
	self:_setShine(c)
	c.Frame:SetAttribute("Id", if d.Id ~= nil then tostring(d.Id) else nil)
end

-- D47: the card's colour by rarity (Templates.Rarities' pictures; without them the five colour pairs tint the template)
function Binder._setRarity(self: any, c: any, rarity: any)
	local r = if type(rarity) == "string" and rarity ~= "" then rarity else "Common"
	if c.Rarity == r then
		return
	end
	c.Rarity = r
	c.Frame:SetAttribute("Rarity", r)
	local look = self._rarities[r]
	if look ~= nil and (look.Plate ~= nil or look.Face ~= nil) then
		paint(c.Plate, if c.Wide then (look.PlateWide or look.Plate) else look.Plate)
		paint(c.FaceArt, if c.Wide then (look.FaceWide or look.Face) else look.Face)
		return
	end
	local pair = C.Rarity[r] or C.Rarity.Common
	for _, part in { c.Plate, c.FaceArt } do
		if part ~= nil and (part:IsA("ImageLabel") or part:IsA("ImageButton")) then
			(part :: any).ImageColor3 = if part == c.Plate then pair.Back else pair.Main
		end
	end
end

function Binder._setTag(self: any, c: any, tag: any)
	local frame = gui(c.Tag)
	if frame == nil then
		return
	end
	if type(tag) ~= "string" or tag == "" then
		frame.Visible = false
		c.TagText = nil
		return
	end
	frame.Visible = true
	c.TagText = tag
	setText(c.TagLabel, tag)
	local look = self._tagLooks[tag]
	if look ~= nil then
		local label = textOf(c.TagLabel)
		if label ~= nil and look.TextColor3 ~= nil then
			label.TextColor3 = look.TextColor3
		end
		paint(c.TagShape, look.Picture)
	end
end

-- a picture in the card's Item: an image, a pile / item from Templates (with its own box on the face when the picture has
-- FaceBox = true), or a weapon skin rendered in a ViewportFrame (WeaponModels.icon); nothing = the template's own look
function Binder._setItem(self: any, c: any, item: any)
	local holder = c.Item
	if holder == nil or not holder:IsA("GuiObject") then
		return
	end
	local p = self._p
	local it = if type(item) == "table" then item else {}
	local kind, key, source = "None", "", nil :: Instance?
	if type(it.WeaponId) == "string" and it.WeaponId ~= "" then
		kind, key = "Weapon", it.WeaponId .. "/" .. tostring(it.SkinId)
	elseif type(it.Pile) == "string" and find(p.TPiles, it.Pile) ~= nil then
		kind, key, source = "Pile", it.Pile, find(p.TPiles, it.Pile)
	elseif type(it.Template) == "string" and find(p.TItems, it.Template) ~= nil then
		kind, key, source = "Template", it.Template, find(p.TItems, it.Template)
	elseif type(it.Image) == "string" and it.Image ~= "" then
		kind, key = "Image", it.Image
	end
	local id = kind .. ":" .. key
	if c.ItemKey == id then
		return
	end
	c.ItemKey = id
	if c.ItemExtra ~= nil then
		c.ItemExtra:Destroy()
		c.ItemExtra = nil
		pruneProps(self._fader)
	end
	local isPicture = holder:IsA("ImageLabel") or holder:IsA("ImageButton")
	if isPicture and c.ItemBase == nil then
		c.ItemBase = pictureOf(holder) -- the template's own placeholder look
	end
	local function child(className: string, name: string, position: UDim2, size: UDim2): any
		local made = Instance.new(className) :: any
		made.Name = name
		made.BackgroundTransparency = 1
		made.BorderSizePixel = 0
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Position = position
		made.Size = size
		made.ZIndex = holder.ZIndex
		made.Active = false
		mark(made)
		made.Parent = holder
		c.ItemExtra = made
		return made
	end
	if kind == "Image" then
		if isPicture then
			paint(holder, c.ItemBase);
			(holder :: any).Image = key
		end
	elseif (kind == "Pile" or kind == "Template") and source ~= nil then
		local look = pictureOf(source)
		if source:GetAttribute("FaceBox") == true and source:IsA("GuiObject") then
			if isPicture then
				(holder :: any).Image = ""
			end
			local position, size = boxInItem(holder, source.Position, source.Size)
			local pic = child("ImageLabel", "ItemPicture", position, size)
			paint(pic, look)
			pic.Rotation = source.Rotation
		elseif isPicture then
			paint(holder, look)
		end
	elseif kind == "Weapon" then
		if isPicture then
			(holder :: any).Image = ""
		end
		local position, size = boxInItem(holder, UDim2.fromScale(WEAPON_BOX[1], WEAPON_BOX[2]), UDim2.fromScale(WEAPON_BOX[3], WEAPON_BOX[4]))
		local box = child("Frame", "ItemRender", position, size)
		local wm = weaponModels()
		if wm ~= nil and type(wm.icon) == "function" then
			local ok, problem = pcall(wm.icon, box, it.WeaponId, it.SkinId)
			if not ok and not self._failed.WeaponIcon then
				self._failed.WeaponIcon = true
				warn("[ShopPage] WeaponModels.icon failed: " .. tostring(problem))
			end
		end
	elseif isPicture then
		paint(holder, c.ItemBase) -- a placeholder deal ({}): the template's art stays (D28)
	end
	if c.ItemExtra ~= nil and c.ItemNode ~= nil then
		scan(self._fader, c.ItemExtra, c.ItemNode)
		c.ItemNode.Dirty = true
	end
end

-- E14 / D38: a card with Shine wears CardShine's band (Templates.Rarities.Legendary's white Shine silhouette, else a
-- white panel just inside its face)
function Binder._setShine(self: any, c: any)
	local on = c.Shine == true and switch(self.Gui, "CardShine") ~= false
	if not on then
		if c.ShineObj ~= nil then
			c.ShineObj.Visible = false
		end
		return
	end
	if c.ShineObj ~= nil then
		return
	end
	local cs = cardShine()
	local face = c.Face
	if cs == nil or face == nil then
		return
	end
	local look = self._rarities.Legendary or {}
	local silhouette = if c.Wide then (look.ShineWide or look.Shine) else look.Shine
	local art = c.FaceArt
	local obj: GuiObject
	if silhouette ~= nil and silhouette:IsA("GuiObject") then
		obj = silhouette:Clone()
		obj.Name = "Shine"
		for _, d in obj:GetChildren() do
			if d:IsA("UIGradient") then
				d:Destroy()
			end
		end
	else
		local white = Instance.new("Frame")
		white.Name = "Shine"
		white.BackgroundColor3 = Color3.new(1, 1, 1)
		white.BackgroundTransparency = 1 - ((cs :: any).Strength or 0.9)
		white.BorderSizePixel = 0
		obj = white
	end
	obj.AnchorPoint = Vector2.new(0.5, 0.5)
	if art ~= nil and art:IsA("GuiObject") then
		local fd = designSize(face, self._p.Board, self._design, self._pageH)
		local px, py = DIM_PAD / math.max(fd.X, 1), DIM_PAD / math.max(fd.Y, 1)
		obj.Position = art.Position
		obj.Size = UDim2.new(art.Size.X.Scale - (if silhouette ~= nil then 0 else 2 * px), art.Size.X.Offset, art.Size.Y.Scale - (if silhouette ~= nil then 0 else 2 * py), art.Size.Y.Offset)
		obj.ZIndex = art.ZIndex + 1
	else
		obj.Position = UDim2.fromScale(0.5, 0.5)
		obj.Size = UDim2.fromScale(1, 1)
	end
	obj.Visible = false
	mark(obj)
	pcall(cs.attach, obj)
	obj.Parent = face
	c.ShineObj = obj
	if c.Node ~= nil then
		scan(self._fader, obj, c.Node)
		c.Node.Dirty = true
	end
end

-- D34 + the 11-04 rule: a gift square shows only while its item can be gifted (pops in when it becomes giftable)
function Binder._setGift(self: any, g: any, gv: any, live: boolean)
	if g == nil then
		return
	end
	local want = type(gv) == "table" and gv.State == "Ready" and switch(self.Gui, "Gifts") ~= false
	g.State = if want then "Ready" else "Hidden"
	if want == g.Shown then
		return
	end
	g.Shown = want
	g.Button.Visible = want
	g.AppearAt = if want and live then self._t else -1e9
	if not want then
		g.Hot = false
		animSet(g.Hover, 0)
	end
end

-- a PriceView { Text, State = "Buy" | "Owned" | "Soon" | "Wait", Currency = "Robux" | "Gems", Gems? }
function Binder._setPrice(self: any, rec: any, pv: any, live: boolean)
	local t = self._t
	local currency = if pv.Currency == "Gems" then "Gems" else "Robux"
	if currency ~= rec.Currency then
		rec.Currency = currency
		self:_priceCurrency(rec)
	end
	if type(pv.Gems) == "number" then
		rec.Gems = pv.Gems
	end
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

-- a gem price (D31): the GemIcon shows and the number sits right of it (the Label's GemPosition / GemSize attributes,
-- else the frame's box); a Robux price: the label's own box
function Binder._priceCurrency(self: any, rec: any)
	local gems = rec.Currency == "Gems"
	setVisible(rec.GemIcon, gems)
	local label = rec.Label
	if label == nil or rec.LabelRest == nil then
		return
	end
	if gems and rec.GemIcon ~= nil then
		local position = label:GetAttribute("GemPosition")
		local size = label:GetAttribute("GemSize")
		label.Position = if typeof(position) == "UDim2" then position else GEM_LABEL_POSITION
		label.Size = if typeof(size) == "UDim2" then size else GEM_LABEL_SIZE
	else
		label.Position = rec.LabelRest[1]
		label.Size = rec.LabelRest[2]
	end
	if rec.LabelLook ~= nil then
		rec.LabelLook.Last = -1
	end
	if rec.GemLook ~= nil then
		rec.GemLook.Last = -1
	end
	rec.LookIn = nil -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) _render writes this price's looks again
end

-- M6: a timer's text rolls (old up and out, new from below, 0.18 s Cubic Out); hidden or the first fill: at once
function Binder._rollText(self: any, r: any, text: string, live: boolean)
	if r == nil then
		return
	end
	if r.At ~= nil then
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
end

----------------------------------------------------------------------------------------------------------- the data
-- CONTRACT §5.2: the PageView. Diff-aware: a changed Day flips the deals (M7), a changed timer rolls (M6), a price's
-- state changes its look; cards come and go by Key .. Id
function Binder.SetShop(self: any, view: any)
	if type(view) ~= "table" or self._destroyed then
		return
	end
	local live = self:_live() and self._shopSet
	self._shopSet = true
	self._restricted = view.Restricted == true
	if type(view.Featured) == "table" then
		self:_fillFeatured(view.Featured, live)
	end
	if type(view.RefreshText) == "string" then
		self:_rollText(self._rollRefresh, view.RefreshText, live)
	end
	local dayChanged = live and type(view.Day) == "number" and self._day ~= nil and view.Day ~= self._day
	if type(view.Day) == "number" then
		self._day = view.Day
	end
	local byId: { [string]: any } = {}
	if type(view.Sections) == "table" then
		for _, sv in view.Sections do
			if type(sv) == "table" and type(sv.Id) == "string" then
				byId[sv.Id] = sv
			end
		end
	end
	local changed = false
	for _, def in SECTIONS do
		local sv = byId[def.Id]
		if sv ~= nil then
			if self:_syncSection(self._sections[def.Id], sv, live, dayChanged) then
				changed = true
			end
		end
	end
	-- the shine's stagger: the shining cards in page order
	local ix = 0
	for _, def in SECTIONS do
		local sec = self._sections[def.Id]
		for index = 1, #sec.Slots do
			local c = sec.Cards[index]
			if c ~= nil and c.Shine then
				c.ShineIx = ix
				ix += 1
			end
		end
	end
	if changed then
		self:_linkGraph()
		self:_refit()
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
	if type(f.EndsText) == "string" then
		self:_rollText(self._rollEnds, f.EndsText, live)
	end
	if type(f.Price) == "table" then
		self:_setPrice(self._prices.Featured, f.Price, live)
	end
	self:_setGift(self._gifts.Featured, f.Gift, live)
end

----------------------------------------------------------------------------------------------------------- input
-- a pointer press already animated this activation (held), else play a tap (pad A, keys, specs)
local function pressedRecently(p: Press, t: number): boolean
	return p.DownAt > -1e8 and t - p.DownAt < 1.5 and p.UpAt >= p.DownAt
end

-- UiFx's button (hover / press states, the click sound), the binder's Pose first; `list` keeps the connections
function Binder._wire(self: any, button: GuiButton?, options: { [string]: any }, onActivated: () -> (), onVisual: ((string) -> ())?, list: { RBXScriptConnection }?)
	if button == nil then
		return
	end
	local into = list or self._connections
	poseOf(button)
	local opts = { HoverScale = 1, PressScale = 1, SelectionRing = false, Drips = false }
	for k, v in options do
		(opts :: any)[k] = v
	end
	local ok, handle = pcall(UiFx.Button, button, opts)
	poseOf(button) -- UiFx's UiFxScale stays after the Pose
	button.SelectionImageObject = self._blank
	if not ok or handle == nil then
		warn("[ShopPage] UiFx.Button failed on " .. button:GetFullName() .. ": " .. tostring(handle))
		table.insert(into, (button :: any).Activated:Connect(onActivated))
		return
	end
	table.insert(into, handle.Activated:Connect(onActivated))
	if onVisual ~= nil then
		table.insert(into, handle.StateChanged:Connect(onVisual))
	end
end

function Binder._wirePrice(self: any, rec: any, list: { RBXScriptConnection }?)
	self:_wire(rec.Button, {}, function()
		self:_onPriceActivated(rec)
	end, function(visual: string)
		self:_onPriceVisual(rec, visual)
	end, list)
	self:_touchGuard(rec, rec.Button, list)
end

function Binder._wireGift(self: any, g: any, list: { RBXScriptConnection }?)
	if g == nil then
		return
	end
	self:_wire(g.Button, {}, function()
		if self:_guardTap(g.Button) then
			self:_activateGift(g, pressedRecently(g.Press, self._t))
		end
	end, function(visual: string)
		self:_onSimpleVisual(g, visual)
	end, list)
	self:_touchGuard(nil, g.Button, list)
end

function Binder._wireArt(self: any, key: string, hit: GuiButton?, list: { RBXScriptConnection }?)
	if hit == nil then
		return
	end
	local into = list or self._connections
	table.insert(into, hit.Activated:Connect(function()
		if self:_guardTap(hit) then
			self:_inspect(key)
		end
	end))
	self:_touchGuard(nil, hit, list)
end

-- a card's own connections (they go with the card)
function Binder._wireCard(self: any, c: any)
	local list: { RBXScriptConnection } = {}
	c.Connections = list
	self:_wirePrice(c.Price, list)
	self:_wireGift(c.Gift, list)
	self:_wireArt(c.Key, c.ArtHit, list)
	local frame = gui(c.Frame)
	if frame ~= nil then
		table.insert(list, frame.MouseEnter:Connect(function()
			c.PointerIn = self._device ~= "Touch"
		end))
		table.insert(list, frame.MouseLeave:Connect(function()
			c.PointerIn = false
		end))
	end
end

function Binder._wireButtons(self: any)
	local p = self._p
	self:_wirePrice(self._prices.Featured)
	self:_wireGift(self._gifts.Featured)
	self:_wireArt("Featured", self._artHits.Featured)
	-- BACK: the same path as Esc / B / Backspace
	self:_wire(p.Back, { Sound = UiFx.Sounds.Back }, function()
		self:_activateBack()
	end, function(visual: string)
		self:_onSimpleVisual(self._back, visual)
	end)
	-- "+" (D44: coins -> COIN PACKS, gems -> GEM PACKS; the controller decides)
	for name, cn in self._counters do
		self:_wire(cn.Plus, {}, function()
			self:_activatePlus(name, true)
		end, function(visual: string)
			self:_onSimpleVisual(cn, visual)
		end)
	end
	-- the pop-ups (CONTRACT §3 Pop): BUY / CANCEL, the picker's CANCEL and search, the toast's action, the dim
	local cp = self._confirmParts
	self:_wire(gui(cp.Buy) :: any, {}, function()
		self:_closeConfirm(true)
	end, nil)
	self:_wire(gui(cp.Cancel) :: any, { Sound = UiFx.Sounds.Back }, function()
		self:_closeConfirm(false)
	end, nil)
	local pp = self._pickerParts
	self:_wire(gui(pp.Cancel) :: any, { Sound = UiFx.Sounds.Back }, function()
		self:_cancelPicker()
	end, nil)
	local box = pp.Box
	if box ~= nil and box:IsA("TextBox") then
		table.insert(self._connections, box:GetPropertyChangedSignal("Text"):Connect(function()
			self:_onSearchText(box.Text)
		end))
	end
	local tp = self._toastParts
	if tp.Action ~= nil and tp.Action:IsA("GuiButton") then
		tp.Action.Selectable = false
		self:_wire(tp.Action, {}, function()
			self:_toastAction()
		end, nil)
	end
	local dim = p.Dim
	if dim ~= nil and dim:IsA("GuiObject") then
		table.insert(self._connections, dim.InputBegan:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				self:_dimClicked()
			end
		end))
	end
end

-- touch: remember where a finger went down; a drag (the touch row's scroll) is not a tap
function Binder._touchGuard(self: any, rec: any, button: GuiObject, list: { RBXScriptConnection }?)
	local into = list or self._connections
	local state = { Pos = nil :: Vector3?, Canvas = nil :: Vector2?, Scroller = nil :: ScrollingFrame?, Dragged = false }
	self._guards = self._guards or {}
	self._guards[button] = state
	if rec ~= nil then
		rec.Touch = state
	end
	table.insert(into, button.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			state.Pos = input.Position
			state.Dragged = false
			local scroller = button:FindFirstAncestorWhichIsA("ScrollingFrame")
			state.Scroller = scroller
			state.Canvas = if scroller ~= nil then scroller.CanvasPosition else nil
		end
	end))
	table.insert(into, button.InputChanged:Connect(function(input: InputObject)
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

function Binder._interactive(self: any): boolean
	return (self._phase == "Shown" or self._phase == "Opening") and not self:_popUp()
end

function Binder._live(self: any): boolean
	return self._phase == "Shown" or self._phase == "Opening"
end

-- a pop-up (GemConfirm, GiftPicker) is up and has the input
function Binder._popUp(self: any): boolean
	local pop = self._pop
	return pop ~= nil and pop.CloseAt == nil
end

function Binder._onPriceActivated(self: any, rec: any)
	if not self:_guardTap(rec.Button) then
		return
	end
	self:_activatePrice(rec, pressedRecently(rec.Press, self._t))
end

-- D7 + M3 + M4 / M16: the click on a price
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
	if self._purchase ~= nil then
		return -- one purchase at a time
	end
	local key = rec.Key
	if rec.Currency == "Gems" then
		-- M16 / M17: the controller answers at once (ConfirmGems keeps the click's look; NotEnough plays M17 instead,
		-- without the yellow splat: the price never turns)
		self._denied = nil
		self._purchase = { Key = key, Phase = "Clicked", At = t, Gems = true }
		local called = self:_ctlCall("OnBuy", key)
		if self._denied == key then
			self._denied = nil
			return
		end
		local open = self._purchase
		if open == nil or open.Key ~= key then
			return
		end
		self:_inkCall("Press", rec.Button) -- I3: the yellow burst from the left end
		self:_select(rec)
		if not called then
			self:_at(t + T.Select.PromptDelay, function()
				local p = self._purchase
				if p ~= nil and p.Key == key and p.Phase == "Clicked" then
					self:Purchase(key, "Cancelled", { Reason = "NoController" })
				end
			end)
		end
		return
	end
	self:_inkCall("Press", rec.Button) -- I3: the yellow burst from the left end
	self:_select(rec)
	animTo(rec.Wait, 1, t, T.Buy.Dim)
	self._purchase = { Key = key, Phase = "Clicked", At = t }
	local called = self:_ctlCall("OnBuy", key)
	if not called then
		-- nothing sells in this place (no ShopController): back to flat once the prompt would have opened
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

-- back to flat (cancel, a pack bought, a spend): 0.10 s Quad Out; the splat dries (0.20 s, or `dry` seconds)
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
	rec.ShakeSpec = T.Soon
	self:_inkCall("Deny", rec.Button, false)
	UiFx.PlaySound(UiFx.Sounds.Error)
end

-- M15: the gift square (shown only while giftable): its purple burst (I15), then the controller's check -> the picker
function Binder._activateGift(self: any, g: any, fromPointer: boolean?)
	if not self:_interactive() or not g.Shown then
		return
	end
	local t = self._t
	if not fromPointer then
		tap(g.Press, t)
	end
	self:_inkCall("Gift", g.Button)
	self._giftFrom = g.Button
	self:_note("Gift:" .. g.Key)
	self:_ctlCall("OnGift", g.Key)
end

function Binder._activateBack(self: any)
	if self._phase ~= "Shown" and self._phase ~= "Opening" then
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

-- D44: "+" points at its own row (the controller decides; alone, the binder points itself)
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
		self:PointAt(if which == "Coins" then "CoinPacks" else "GemPacks")
	end
end

function Binder._inspect(self: any, key: string)
	if not self:_interactive() then
		return
	end
	UiFx.PlaySound(UiFx.Sounds.Click)
	self:_ctlCall("OnInspect", key)
end

----------------------------------------------------------------------------------------------------------- the pad graph
-- D43: the 17 prices on the board's six columns. ◀ ▶ along a row; ▲ ▼ between rows by column (the wide card catches
-- columns 5-6; the Featured card holds columns 1-3 of the first two rows); ▲ from DAILY DEALS to the gem "+"; ▼ from
-- COIN PACKS to BACK. RB / LB (CycleTab) jump sections; the page follows the ring (Step: ShopLayout:Follow).
function Binder._linkGraph(self: any)
	local P = self._prices
	local F = P.Featured.Button
	local coins = self._counters.Coins and self._counters.Coins.Plus
	local gems = self._counters.Gems and self._counters.Gems.Plus
	local back = self._p.Back
	local rows: { { any } } = {}
	for _, def in SECTIONS do
		local sec = self._sections[def.Id]
		local row = {}
		for index = 1, #sec.Slots do
			local c = sec.Cards[index]
			if c ~= nil then
				local first = def.Col + index - 1
				local span = if c.Wide then 2 else 1
				table.insert(row, { Button = c.Button, Key = c.Key, From = first, To = first + span - 1 })
			end
		end
		rows[def.Row] = row
	end
	local all: { GuiObject } = { F }
	for r = 1, 4 do
		for _, cell in rows[r] do
			table.insert(all, cell.Button)
		end
	end
	for _, button in all do
		for _, dir in { "Left", "Right", "Up", "Down" } do
			(button :: any)["NextSelection" .. dir] = nil
		end
	end
	local function link(from: any, dir: string, to: any)
		if from ~= nil and to ~= nil then
			(from :: any)["NextSelection" .. dir] = to
		end
	end
	-- the cell of `row` covering `col` (else the nearest)
	local function at(row: { any }, col: number): any
		local best, dist = nil, math.huge
		for _, cell in row do
			if col >= cell.From and col <= cell.To then
				return cell
			end
			local d = math.min(math.abs(col - cell.From), math.abs(col - cell.To))
			if d < dist then
				best, dist = cell, d
			end
		end
		return best
	end
	local function rowBelow(r: number): { any }?
		for k = r + 1, 4 do
			if #rows[k] > 0 then
				return rows[k]
			end
		end
		return nil
	end
	for r = 1, 4 do
		local row = rows[r]
		for i, cell in row do
			local b = cell.Button
			link(b, "Left", if i == 1 then (if r <= 2 then F else nil) else row[i - 1].Button)
			link(b, "Right", if row[i + 1] ~= nil then row[i + 1].Button else nil)
			local below = rowBelow(r)
			if below ~= nil then
				link(b, "Down", at(below, cell.From).Button)
			else
				link(b, "Down", back)
			end
			-- up: the row above by column; the Featured card holds columns 1-3 of rows 1-2; ▲ from the first row: the gem "+"
			local up: any = nil
			for k = r - 1, 1, -1 do
				if cell.From <= 3 and k <= 2 then
					up = F
					break
				end
				if #rows[k] > 0 then
					up = at(rows[k], cell.From).Button
					break
				end
			end
			if up == nil and r == 1 then
				up = gems
			elseif up == nil and cell.From <= 3 then
				up = F
			end
			link(b, "Up", up)
		end
	end
	local first = rows[1][1] or rows[2][1]
	link(F, "Right", if first ~= nil then first.Button else nil)
	local belowF = rowBelow(2)
	link(F, "Down", if belowF ~= nil then at(belowF, FEATURED_COL).Button else back)
	local deals = rows[1]
	link(gems, "Down", if #deals > 0 then deals[#deals].Button else F)
	link(gems, "Left", coins)
	link(coins, "Right", gems)
	link(coins, "Down", if #deals > 1 then deals[2].Button elseif #deals > 0 then deals[1].Button else F)
	link(back, "Up", F)
	-- the keys of the selectable parts (the ring and the pad focus)
	self._focusKeys = { [F] = "Featured" }
	for r = 1, 4 do
		for _, cell in rows[r] do
			self._focusKeys[cell.Button] = cell.Key
		end
	end
	if coins ~= nil then
		self._focusKeys[coins] = "Coins"
	end
	if gems ~= nil then
		self._focusKeys[gems] = "Gems"
	end
	self._focusKeys[back] = "Back"
	self._rows = rows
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

-- the keys the Shop takes while it shows (only with a player, not in specs): Y inspects (D8), X gifts (D43), PageDown /
-- PageUp jump a section (keyboard, PLAN §6)
function Binder._bindPad(self: any, on: boolean)
	if on == self._padBound or Players.LocalPlayer == nil then
		return
	end
	self._padBound = on
	if not on then
		ContextActionService:UnbindAction(PAD_ACTION)
		return
	end
	ContextActionService:BindActionAtPriority(PAD_ACTION, function(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		return if self:_padKey(input.KeyCode) then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
	end, false, PAD_PRIORITY, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonX, Enum.KeyCode.PageDown, Enum.KeyCode.PageUp)
end

-- one key (also the specs' way in): true when the Shop used it
function Binder._padKey(self: any, code: Enum.KeyCode): boolean
	if not self:_interactive() then
		return false
	end
	if code == Enum.KeyCode.ButtonY then
		local key = self:_focusKey()
		if key == "Featured" or (key ~= nil and self._cards[key] ~= nil and self._cards[key].Kind == "Deal") then
			self:_inspect(key :: string)
			return true
		end
	elseif code == Enum.KeyCode.ButtonX then
		local key = self:_focusKey()
		local g = if key ~= nil then self._gifts[key] else nil
		if g ~= nil and g.Shown then
			self:_activateGift(g, false)
			return true
		end
	elseif code == Enum.KeyCode.PageDown or code == Enum.KeyCode.PageUp then
		return self:_jumpSection(if code == Enum.KeyCode.PageDown then 1 else -1, false)
	end
	return false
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

-- moves the pad focus (the engine's selection with a player, the override in specs)
function Binder._setFocus(self: any, button: GuiObject?)
	if button == nil then
		return
	end
	if Players.LocalPlayer ~= nil and self._device == "Gamepad" then
		local ok = pcall(function()
			GuiService.SelectedObject = button
		end)
		if ok and GuiService.SelectedObject == button then
			self._focusOverride = nil
			return
		end
	end
	self._focusOverride = button
end

----------------------------------------------------------------------------------------------------------- sections
function Binder._sectionHasCards(self: any, id: string): boolean
	if id == "Featured" then
		return true
	end
	local sec = self._sections[id]
	return sec ~= nil and next(sec.Cards) ~= nil
end

function Binder._firstCard(self: any, id: string): any
	local sec = self._sections[id]
	if sec == nil then
		return nil
	end
	for index = 1, #sec.Slots do
		local c = sec.Cards[index]
		if c ~= nil then
			return c
		end
	end
	return nil
end

function Binder._currentSection(self: any): string
	local key = if self._device == "Gamepad" then self:_focusKey() else nil
	if key == "Featured" then
		return "Featured"
	end
	local c = if key ~= nil then self._cards[key] else nil
	if c ~= nil then
		return c.Section.Id
	end
	local ok, id = self:_layoutCall("SectionAt")
	if ok and type(id) == "string" and table.find(SECTION_ORDER, id) ~= nil then
		return id
	end
	return self._lastSection or "Featured"
end

-- RB / LB (D43) and PageDown / PageUp: the next / previous section with cards; the pad's ring moves to its first price
function Binder._jumpSection(self: any, dir: number, moveFocus: boolean): boolean
	if not self:_interactive() then
		return false
	end
	local index = table.find(SECTION_ORDER, self:_currentSection()) or 1
	local nextIndex = index
	repeat
		nextIndex += dir
	until nextIndex < 1 or nextIndex > #SECTION_ORDER or self:_sectionHasCards(SECTION_ORDER[nextIndex])
	if nextIndex < 1 or nextIndex > #SECTION_ORDER then
		return false
	end
	local id = SECTION_ORDER[nextIndex]
	self._lastSection = id
	self:_scrollSection(id, T.PageScroll.Section.Time, "Section", self._t)
	if moveFocus and self._device == "Gamepad" then
		local first = self:_firstCard(id)
		self:_setFocus(if id == "Featured" or first == nil then self._prices.Featured.Button else first.Button)
	end
	self:_note("Jump:" .. id)
	return true
end

-- the section's top-left Y on the page (design px of Content, from the rests); nil when it isn't on the page
function Binder._designTop(self: any, part: Instance?): number?
	local content = self._p.ContentRoot
	if part == nil or content == nil then
		return nil
	end
	local y = 0
	local node: Instance = part
	while node ~= content do
		if not node:IsA("GuiObject") then
			return nil
		end
		local parent = node.Parent
		if parent == nil then
			return nil
		end
		local ph = designSize(parent, self._p.Board, self._design, self._pageH).Y
		local position, size = self:_rest(node)
		local h = size.Y.Scale * ph + size.Y.Offset
		y += position.Y.Scale * ph + position.Y.Offset - node.AnchorPoint.Y * h
		node = parent
	end
	return y
end

-- M14 drops in on the board modes (the touch row shows every section with the open)
function Binder._revealMode(self: any): boolean
	return not self:_touchMode() and switch(self.Gui, "RevealOnView") ~= false and switch(self.Gui, "PageScroll") ~= false
end

-- the page scrolls to a section (M8, RB / LB, PageDown / PageUp); the lower sections the scroll brings in drop in (M14),
-- at the preview's beats for that kind of scroll ("Point": +0.24, then +0.12; "Section": +0.10, then +0.15)
function Binder._scrollSection(self: any, id: string, time: number, why: string, start: number)
	local ok, y = self:_layoutCall("ScrollTo", id, time)
	if not self:_revealMode() then
		return
	end
	local R = T.Reveal
	local delay = if why == "Point" then (R.PointDelay or 0.24) else (R.SectionDelay or 0.10)
	local stagger = if why == "Point" then (R.PointStagger or 0.12) else (R.SectionStagger or 0.15)
	local target = if ok and type(y) == "number" then y else nil
	local j = 0
	for _, def in SECTIONS do
		if not def.Lower or self._revealed[def.Id] ~= nil or self._revealPlanned[def.Id] then
			continue
		end
		local sec = self._sections[def.Id]
		local top = self:_designTop(sec.Header)
		local comes: boolean
		if target ~= nil and top ~= nil then
			comes = top >= target and top < target + 1000
		else
			local wanted = self._sections[id]
			comes = wanted ~= nil and wanted.Lower == true
		end
		if comes then
			self._revealPlanned[def.Id] = true
			local serial = self._introSerial
			local sectionId = def.Id
			self:_at(start + delay + stagger * j, function()
				if self._introSerial == serial and self._revealed[sectionId] == nil then
					self:_reveal(sectionId)
				end
			end)
			j += 1
		end
	end
end

function Binder._reveal(self: any, id: string)
	if self._revealed[id] ~= nil then
		return
	end
	self._revealed[id] = self._t
	self._revealPlanned[id] = nil
	self:_note("Reveal:" .. id)
end

-- is `part` on screen with `margin` board px to spare above the view's bottom edge (ShopLayout:InView, else drawn boxes)
function Binder._inView(self: any, part: Instance?, margin: number): boolean?
	if part == nil or not part:IsA("GuiObject") then
		return false
	end
	local layout = self._layout
	if type(layout.InView) == "function" then
		local ok, result = pcall(layout.InView, layout, part, margin)
		if ok and type(result) == "boolean" then
			return result
		end
	end
	local board = self._p.Board
	local bs = board.AbsoluteSize
	if bs.Y > 1 and part.AbsoluteSize.Y > 0 then
		local px = self._pxNow or 1
		local top = part.AbsolutePosition.Y
		return top < board.AbsolutePosition.Y + bs.Y - margin * px and top + part.AbsoluteSize.Y > board.AbsolutePosition.Y
	end
	return nil -- unknown (not drawn, no layout method)
end

function Binder._checkReveal(self: any)
	if not self:_revealMode() or not self:_live() then
		return
	end
	for _, def in SECTIONS do
		if def.Lower and self._revealed[def.Id] == nil and not self._revealPlanned[def.Id] then
			if self:_inView(self._sections[def.Id].Header, T.Reveal.Margin or 200) == true then
				self:_reveal(def.Id)
			end
		end
	end
end

-- the ring moved (the pad): the page follows it (scroll just enough that its row is in view, 0.32 s)
function Binder._follow(self: any)
	if self._device ~= "Gamepad" or not self:_live() then
		self._followed = nil
		return
	end
	local focus = self:_focusButton()
	if focus == self._followed then
		return
	end
	self._followed = focus
	if focus == nil then
		return
	end
	local key = self._focusKeys[focus]
	local c = if key ~= nil then self._cards[key] else nil
	if c ~= nil then
		self._lastSection = c.Section.Id
	elseif key == "Featured" then
		self._lastSection = "Featured"
	end
	if key == "Coins" or key == "Gems" or key == "Back" or key == nil then
		return
	end
	local ok, y = self:_layoutCall("Follow", if c ~= nil then c.Frame else focus, T.PageScroll.Section.Time)
	if ok and type(y) == "number" and self:_revealMode() then
		-- a known destination: the lower sections it brings in drop in at the console video's beats
		local j = 0
		for _, def in SECTIONS do
			if def.Lower and self._revealed[def.Id] == nil and not self._revealPlanned[def.Id] then
				local top = self:_designTop(self._sections[def.Id].Header)
				if top ~= nil and top >= y and top < y + 1000 then
					self._revealPlanned[def.Id] = true
					local id = def.Id
					local serial = self._introSerial
					self:_at(self._t + (T.Reveal.SectionDelay or 0.10) + (T.Reveal.SectionStagger or 0.15) * j, function()
						if self._introSerial == serial then
							self:_reveal(id)
						end
					end)
					j += 1
				end
			end
		end
	end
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
		dirty(rec.GemLook)
		rec.LookIn = nil -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) _render's look memo too
	end
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) the gift picker rows' Hot lights are written again too
	local pop = self._pop
	if pop ~= nil then
		for _, row in pop.Rows do
			row.LastH = nil
		end
	end
	for _, r in { self._rollEnds, self._rollRefresh } do
		if r ~= nil then
			dirty(r.LookA)
			dirty(r.LookB)
		end
	end
	for _, cn in self._counters do
		dirty(cn.GainLook)
	end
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
	for _, g in self._gifts do
		g.Hot = false
	end
	for _, cn in self._counters do
		cn.Hot = false
	end
	self._back.Hot = false
end

----------------------------------------------------------------------------------------------------------- the open's end
-- M1's last moving part (the first screen; `lower`: GEM PACKS / COIN PACKS too, when they don't wait for M14)
local function introEnd(lower: boolean): number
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
	take(e(O.SkinScale, nil, 2))
	take(e(O.FeaturedGiftScale))
	for _, def in SECTIONS do
		if def.Lower and not lower then
			continue
		end
		take(e(O.HeaderSlide, O.SectionHeaderDelays[def.Id] or 0.08))
		local base = O.SectionCardDelays[def.Id] or 0.12
		local n = if def.Lower then 5 else 3
		take(e(O.CardRise, base, n))
		local cardStart = base + O.CardFade.Stagger * (n - 1)
		for _, spec in { O.FaceSettle, O.ItemScale, O.CardTagScale, O.CardPriceScale, O.CountScale, O.CardGiftScale } do
			take(e(spec, cardStart))
		end
	end
	take(e(O.RefreshFade))
	take(e(O.CounterRise, O.CounterDelay, 2))
	take(e(O.BackSlide))
	take(e(O.FocusRing))
	take(e(O.Background))
	return last
end
local INTRO_END_FIRST = introEnd(false)
local INTRO_END_ALL = introEnd(true)
ShopPage.IntroEnd = table.freeze({ First = INTRO_END_FIRST, All = INTRO_END_ALL })
-- a card's own entrance (M1's card specs from 0): its last part
local CARD_IN_END = (function(): number
	local O = T.Open
	local last = 0
	for _, spec in { O.CardFade, O.CardRise, O.FaceSettle, O.ItemScale, O.CardTagScale, O.CardPriceScale, O.CountScale, O.CardGiftScale } do
		last = math.max(last, (spec.Delay or 0) + spec.Time)
	end
	return last + O.CardFade.Stagger * 4
end)()

----------------------------------------------------------------------------------------------------------- layout
function Binder._refit(self: any)
	self:_layoutCall("Apply")
	if atRest(self._fader) then
		scan(self._fader, self.Gui, nil) -- parts a layout made since (the touch row's ends, the bar): theirs to fade too
	end
	self:_pickerRowSizes()
end

function Binder._px(self: any): number
	local ok, px = self:_layoutCall("Px")
	if ok and type(px) == "number" and px > 0 then
		return px
	end
	local h = self._p.Board.AbsoluteSize.Y
	return if h > 1 then h / DESIGN_H else 1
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
	local parent: any = m.Part.Parent
	local w, h = 0, 0
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) the parent's class from isA's cache (each moving part, each frame)
	if parent ~= nil and isA(parent, "ScrollingFrame") then
		local canvas = parent.AbsoluteCanvasSize
		w, h = canvas.X, canvas.Y
	elseif parent ~= nil and isA(parent, "GuiObject") then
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
	if m.Own then
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) a part only this binder writes (_makeCard): it holds the
		-- last write, so that is compared instead of reading Position / Size back every frame
		if m.LastP ~= position then
			part.Position = position
			m.LastP = position
		end
		if m.LastSize ~= size then
			part.Size = size
			m.LastSize = size
		end
	else
		if part.Position ~= position then
			part.Position = position
		end
		if part.Size ~= size then
			part.Size = size
		end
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

-- LobbyController's view: Data.Coins / Data.Gems feed the counters (E7); with ShopController bound its SetCounters own
-- them (they hold a pending purchase's gems / coins until the flight lands: the 11-05 double count fix)
function Binder._dataCounters(self: any, view: any, animate: boolean)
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
-- RB / LB (D43): the next / previous section; true when the page moved
function Binder.CycleTab(self: any, direction: any): boolean
	local dir = if (tonumber(direction) or 1) < 0 then -1 else 1
	return self:_jumpSection(dir, true)
end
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
	self._closePlan = nil
	table.clear(self._due)
	self._pointPending = nil
	self._pointAt = nil
	table.clear(self._headerPopAt)
	self._revealArmed = false
	table.clear(self._revealed)
	table.clear(self._revealPlanned)
	self:_closePopNow()
	self._toast = nil
	self._bubble = nil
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
		c.BornAt = nil
		animSet(c.Lift, 0)
	end
	for _, rec in self._prices do
		animSet(rec.Hover, 0)
		rec.ShakeAt = -1e9
		rec.PopAt = -1e9
	end
	for _, g in self._gifts do
		g.AppearAt = -1e9
		g.SentAt = -1e9
		animSet(g.Hover, 0)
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
	self._closePlan = nil
	self._phase = "Opening"
	self:_closePopNow()
	self._toast = nil
	self._bubble = nil
	self:_clearHover()
	animSet(self._ringA, 0)
	self._ringTarget = nil
	self._followed = nil
	self._lastSection = "Featured"
	-- M14 (★ D33): on the board modes GEM PACKS / COIN PACKS wait to be scrolled into view; the touch row plays them now
	table.clear(self._revealed)
	table.clear(self._revealPlanned)
	self._revealArmed = self:_revealMode()
	self._introLower = not self._revealArmed
	self._introEnd = if self._introLower then INTRO_END_ALL else INTRO_END_FIRST
	self._shineT0 = t + T.Open.Start
	self:_layoutCall("ScrollTo", "Top", 0) -- every open starts at the top of the page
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
			local base = T.Open.SectionCardDelays[c.Section.Id] or 0.12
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

-- the cards on screen fold bottom-first, the Featured last (when it shows), then the screen fades 20 ms x n + 40 ms in
function Binder._planClose(self: any): any
	local folds: { any } = {}
	local unknown = false
	for _, def in SECTIONS do
		local sec = self._sections[def.Id]
		for index = 1, #sec.Slots do
			local c = sec.Cards[index]
			if c ~= nil and (c.Node == nil or c.Node.Eff > 0.5) then
				local seen = self:_inView(c.Frame, 0)
				if seen == nil then
					unknown = true
					seen = not def.Lower -- not drawn, no layout answer: the first screen, as the 11-05 close
				end
				if seen then
					table.insert(folds, c)
				end
			end
		end
	end
	local reversed: { any } = {}
	for i = #folds, 1, -1 do
		table.insert(reversed, folds[i])
	end
	local cap = T.Close.FoldMax or 12
	while #reversed > cap do
		table.remove(reversed, 1)
	end
	local featured = self:_inView(self._p.Featured, 0)
	local withFeatured = featured ~= false
	local K = T.Close
	local count = #reversed + (if withFeatured then 1 else 0)
	local screenStart = K.Fold.Stagger * math.max(count, 1) + K.Gap
	return {
		Folds = reversed,
		Featured = withFeatured,
		ScreenStart = screenStart,
		Total = screenStart + math.max(K.Screen.Time, K.Background.Time),
		Unknown = unknown,
	}
end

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
	self._pointPending = nil
	self:_closePopNow()
	self:_clearHover()
	local plan = self:_planClose()
	self._closePlan = plan
	self:_inkCall("Close", plan.Total) -- I11: the ink dries with the screen
	self._serial += 1
	local serial = self._serial
	-- the clock is the screen's Step; a screen that stopped drawing still closes (no stuck Shop)
	task.delay(plan.Total + 0.5, function()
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
				warn("[ShopPage] the close's onDone failed: " .. tostring(problem))
			end
		end)
	end
end

-- Esc / B / Backspace / BACK: a pop-up closes first (its CANCEL), then the controller's Studio prompt, else M9 and Back
function Binder.HandleBack(self: any): boolean
	if self._phase == "Closing" then
		return true
	end
	if self._phase ~= "Shown" and self._phase ~= "Opening" then
		return false
	end
	local pop = self._pop
	if pop ~= nil and pop.CloseAt == nil then
		if pop.Kind == "GemConfirm" then
			self:_closeConfirm(false)
		else
			self:_cancelPicker()
		end
		return true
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

----------------------------------------------------------------------------------------------------------- counters (E7)
function Binder.SetCounters(self: any, coins: any, gems: any)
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

function Binder._gain(self: any, cn: any, text: string, spec: any, tint: Color3?)
	local t = self._t
	cn.GainAt = t
	cn.GainText = text
	cn.GainSpec = spec
	cn.GainTint = tint
	setText(cn.Gain, text)
end

function Binder._setCounter(self: any, name: string, value: any, animate: boolean)
	local cn = self._counters[name]
	if cn == nil or type(value) ~= "number" or value ~= value then
		return
	end
	local v = math.max(0, math.floor(value + 0.5))
	if cn.Flying ~= nil then
		cn.Hold = v -- a pack's gems / coins are still flying: they count in; this lands with the last one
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
		cn.BumpAt = self._t
		self:_gain(cn, "+" .. groups(v - old), T.Buy.Gain, nil)
	end
end

function Binder._writeCount(self: any, cn: any, value: number)
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) _render calls this every frame: the number formatted last time
	-- shows already (only this sets cn.Shown after the bind), so the same number makes no new string
	if value == cn.ShownValue then
		return
	end
	local text = groups(value)
	cn.ShownValue = value
	if cn.Shown ~= text then
		cn.Shown = text
		setText(cn.Count, text)
	end
end

-- E6 / E15: a granted pack's gems / coins fly from its item to the counter; each adds a fifth, bumps, the first floats "+N"
function Binder._fly(self: any, rec: any, which: string, amount: number?)
	local cn = self._counters[which]
	if cn == nil then
		return
	end
	local spec = if which == "Coins" then (T.Buy.Coins or T.Buy.Gems) else T.Buy.Gems
	local count = spec.Count or 5
	local flight = cn.Flying
	if flight == nil then
		flight = { Total = amount, Count = count, Landed = 0, Base = cn.To or 0 }
		cn.Flying = flight
	end
	flight.Total = amount
	local card = rec.Card
	local from = (if card ~= nil then (card.Item or card.Face) else nil) or rec.Button
	local to = cn.Icon or cn.Frame
	local function onEach(i: number, n: number)
		self:_landed(cn, flight, i, n)
	end
	if self._inkReal then
		self:_inkCall(if which == "Coins" then "Coins" else "Gems", from, to, count, onEach)
	else
		for i = 1, count do
			self:_at(self._t + (spec.Stagger or 0.04) * (i - 1) + spec.Time, function()
				onEach(i, count)
			end)
		end
	end
	self:_note(which .. ":" .. rec.Key)
end

function Binder._landed(self: any, cn: any, flight: any, i: number, n: number)
	if cn.Flying ~= flight then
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
	cn.BumpAt = self._t
	if i == 1 and total > 0 then
		self:_gain(cn, "+" .. groups(total), T.Buy.Gain, nil)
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

-- M16 (★ D36): the gems leave the counter for the item: it counts down over 0.4 s with "-600", 5 gems fly counter ->
-- item (E16), the last one lands: the item pops + I17; the price goes flat after 0.75 s (the "x5" splat pops)
function Binder._spend(self: any, rec: any, info: any)
	local t = self._t
	local cost = math.abs(info.Gems)
	local cn = self._counters.Gems
	self._spendAt = t
	animTo(rec.Wait, 0, t, T.Buy.Dim)
	UiFx.PlaySound(UiFx.Sounds.Confirm)
	if cn ~= nil then
		local balance = if type(info.Balance) == "number" then info.Balance else math.max(0, (cn.To or 0) - cost)
		cn.Flying = nil
		cn.Hold = nil
		self:_countTo(cn, math.max(0, math.floor(balance + 0.5)), T.GemSpend.CountDown)
		cn.BumpAt = t
		self:_gain(cn, "−" .. groups(cost), T.GemSpend.Minus, C.Minus)
	end
	local card = rec.Card
	local target = (if card ~= nil then (card.Item or card.Face) else nil) or rec.Button
	local from = if cn ~= nil then (cn.Icon or cn.Frame) else nil
	local spec = T.GemSpend.Fly
	local count = spec.Count or 5
	local function onEach(i: number, n: number)
		if i >= n then
			if card ~= nil then
				card.ItemPopAt = self._t
				card.ItemPop = T.GemSpend.ItemPop
			end
			self:_inkCall("Land", target) -- I17
		end
	end
	if self._inkReal and from ~= nil then
		self:_inkCall("Spend", from, target, count, onEach)
	else
		for i = 1, count do
			self:_at(t + (spec.Stagger or 0.04) * (i - 1) + spec.Time, function()
				onEach(i, count)
			end)
		end
	end
	self:_at(t + (T.GemSpend.Flat or 0.75), function()
		self:_unselect(rec)
		if card ~= nil and card.CountText ~= nil then
			card.CountPopAt = self._t
		end
	end)
	self:_note("Spend:" .. rec.Key)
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
			-- opened by the controller itself (its DevBridge, a re-prompt, a gift's prompt): the click's look now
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

-- M4 granted: I5, then (+0.08 s) ✓ OWNED for an item (D9), the gems' / coins' flight for a pack (back to flat: it sells
-- again); a gem offer (Gems < 0) is M16's spend
function Binder._grant(self: any, rec: any, info: any)
	if type(info.Gems) == "number" and info.Gems < 0 then
		self:_spend(rec, info)
		return
	end
	local t = self._t
	self:_inkCall("Grant", rec.Button)
	animTo(rec.Wait, 0, t, T.Buy.Dim)
	UiFx.PlaySound(UiFx.Sounds.Confirm)
	if type(info.Text) == "string" and info.Text ~= "" then
		self:Notice(info.Text, "Good") -- e.g. owned meanwhile: refunded in gems
	end
	local card = rec.Card
	local kind = rec.Kind
	local isPack = kind == "GemPack" or kind == "CoinPack"
	local gems = if type(info.Gems) == "number" and info.Gems > 0 then info.Gems elseif kind == "GemPack" then rec.Amount else nil
	local coins = if type(info.Coins) == "number" and info.Coins > 0 then info.Coins elseif kind == "CoinPack" then rec.Amount else nil
	local gemsOwed = kind == "GemPack" or gems ~= nil
	local coinsOwed = kind == "CoinPack" or coins ~= nil
	-- the counters hold from now: their flights count the grant in (the 11-05 double count fix)
	for which, owed in { Gems = gemsOwed, Coins = coinsOwed } do
		local cn = self._counters[which]
		if owed and cn ~= nil and cn.Flying == nil then
			local spec = if which == "Coins" then (T.Buy.Coins or T.Buy.Gems) else T.Buy.Gems
			cn.Flying = { Total = if which == "Coins" then coins else gems, Count = spec.Count or 5, Landed = 0, Base = cn.To or 0 }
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
			if gemsOwed then
				self:_fly(rec, "Gems", gems)
			end
			if coinsOwed then
				self:_fly(rec, "Coins", coins)
			end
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
				self:_fly(rec, "Gems", gems)
			end
			if coinsOwed then
				self:_fly(rec, "Coins", coins)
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
-- the page scrolls to the section (board 0.52 Cubic Out; touch 0.56), its header pops with its splat (I10), its prices
-- bump 50 ms apart; "+" (D44) starts the scroll 0.08 s after its press
function Binder.PointAt(self: any, section: any)
	if self._destroyed then
		return
	end
	local id = if section == "Packs" then "GemPacks" else section
	local sec = if type(id) == "string" then self._sections[id] else nil
	if sec == nil then
		return
	end
	if self._phase == "Opening" then
		self._pointPending = id -- after the open (the controller waits 0.7 s anyway)
		return
	end
	if self._phase ~= "Shown" then
		return
	end
	local t = self._t
	local touch = self:_touchMode()
	local start = if t - self._plusAt < 0.1 then math.max(t, self._plusAt + (T.Point.PlusDelay or 0.08)) else t
	local time = if touch then (T.Point.PageTouchLead or 0.56) else T.PageScroll.Point.Time
	local serial = self._introSerial
	self:_at(start, function()
		if self._introSerial == serial and self:_live() then
			self:_scrollSection(id, time, "Point", self._t)
		end
	end)
	self._lastSection = id
	self._pointSection = id
	local popAt = start + (if touch then (T.Point.PageTouchLead or 0.56) else (T.Point.PageLead or 0.50))
	self._pointAt = popAt
	self:_at(popAt, function()
		if self._introSerial ~= serial then
			return
		end
		self._headerPopAt[id] = self._t
		if sec.Header ~= nil then
			self:_inkCall("Point", sec.Header) -- I10 (its 2.2 s hold and dry are ShopInk's)
		end
	end)
	self:_note("Point:" .. id)
end

function Binder.PointAtPacks(self: any)
	self:PointAt("GemPacks")
end

-- CONTRACT §4.2: forwards to ShopLayout (a section id, "Top", "End", or a GuiObject); a section brings its reveal along
function Binder.ScrollTo(self: any, target: any, time: number?): any
	if type(target) == "string" and self._sections[target] ~= nil then
		self:_scrollSection(target, time or T.PageScroll.Section.Time, "Section", self._t)
		return nil
	end
	local ok, result = self:_layoutCall("ScrollTo", target, time)
	return if ok then result else nil
end

----------------------------------------------------------------------------------------------------------- pop-ups
-- the game's own pop-ups (CONTRACT §3 Pop): one at a time; the Dim covers the page (a click on it = CANCEL); the pad's
-- ring moves into it and comes back to the button that opened it
function Binder._openPop(self: any, kind: string, key: string, frame: GuiObject)
	self:_closePopNow()
	local p = self._p
	local rec = self._prices[key]
	local back = if kind == "GiftPicker" then (self._giftFrom or (if self._gifts[key] ~= nil then self._gifts[key].Button else nil)) else nil
	self._pop = {
		Kind = kind,
		Key = key,
		Frame = frame,
		OpenAt = self._t,
		CloseAt = nil :: number?,
		Return = self:_focusButton() or (if rec ~= nil then rec.Button else back),
		Rows = {} :: { any },
		Hot = nil :: number?,
		Search = "",
		SearchAt = nil :: number?,
	}
	setVisible(p.Pop, true)
	setVisible(frame, true)
	setVisible(p.Dim, true)
	local node = if kind == "GemConfirm" then self._nodes.Confirm else self._nodes.Picker
	if node ~= nil then
		node.Dirty = true
	end
	self:_clearHover()
	self:_note("Pop:" .. kind)
end

function Binder._popButtons(self: any): { GuiObject }
	local pop = self._pop
	local list: { GuiObject } = {}
	if pop == nil then
		return list
	end
	if pop.Kind == "GemConfirm" then
		for _, name in { "Cancel", "Buy" } do
			local b = gui(self._confirmParts[name])
			if b ~= nil then
				table.insert(list, b)
			end
		end
	else
		for _, row in pop.Rows do
			if not row.Owned then
				table.insert(list, row.Button)
			end
		end
		local cancel = gui(self._pickerParts.Cancel)
		if cancel ~= nil then
			table.insert(list, cancel)
		end
	end
	return list
end

-- the pad inside a pop-up: ◀ ▶ between CANCEL / BUY, ▲ ▼ through the rows to CANCEL; nothing leads out of it
function Binder._popPad(self: any)
	local pop = self._pop
	if pop == nil then
		return
	end
	local buttons = self:_popButtons()
	for i, b in buttons do
		local prev, nextB = buttons[i - 1], buttons[i + 1]
		if pop.Kind == "GemConfirm" then
			(b :: any).NextSelectionLeft = prev or b;
			(b :: any).NextSelectionRight = nextB or b;
			(b :: any).NextSelectionUp = b;
			(b :: any).NextSelectionDown = b
		else
			(b :: any).NextSelectionUp = prev or b;
			(b :: any).NextSelectionDown = nextB or b;
			(b :: any).NextSelectionLeft = b;
			(b :: any).NextSelectionRight = b
		end
		self._focusKeys[b] = "Pop:" .. (if pop.Kind == "GemConfirm" then b.Name else (if b.Name == "CancelBtn" then "CancelBtn" else "Row" .. i))
	end
	if self._device == "Gamepad" then
		local first = if pop.Kind == "GemConfirm" then gui(self._confirmParts.Buy) else buttons[1]
		self:_setFocus(first)
	end
end

function Binder._closePop(self: any)
	local pop = self._pop
	if pop == nil or pop.CloseAt ~= nil then
		return
	end
	pop.CloseAt = self._t
	for _, b in self:_popButtons() do
		self._focusKeys[b] = nil
	end
	if self._device == "Gamepad" and pop.Return ~= nil and pop.Return.Parent ~= nil then
		self:_setFocus(pop.Return)
	elseif self._focusOverride ~= nil and self._focusKeys[self._focusOverride] == nil then
		self._focusOverride = nil
	end
end

-- at once (a new pop-up, the close, Destroy): hidden, its rows gone
function Binder._closePopNow(self: any)
	local pop = self._pop
	if pop == nil then
		return
	end
	self._pop = nil
	for _, b in self:_popButtonsOf(pop) do
		self._focusKeys[b] = nil
	end
	self:_clearRows(pop)
	local p = self._p
	setVisible(pop.Frame, false)
	setVisible(p.Dim, false)
	if p.Dim ~= nil and p.Dim:IsA("GuiObject") then
		p.Dim.BackgroundTransparency = 1
	end
	if self._focusOverride ~= nil and self._focusKeys[self._focusOverride] == nil then
		self._focusOverride = nil
	end
end

function Binder._popButtonsOf(self: any, pop: any): { GuiObject }
	local saved = self._pop
	self._pop = pop
	local list = self:_popButtons()
	self._pop = saved
	return list
end

function Binder._clearRows(self: any, pop: any)
	if #pop.Rows == 0 then
		return
	end
	local roots: { [Instance]: boolean } = {}
	for _, row in pop.Rows do
		roots[row.Button] = true
		if row.Connections ~= nil then
			for _, connection in row.Connections do
				connection:Disconnect()
			end
		end
		row.Button:Destroy()
	end
	table.clear(pop.Rows)
	forgetNodes(self._fader, roots)
	pruneProps(self._fader)
end

function Binder._dimClicked(self: any)
	local pop = self._pop
	if pop == nil or pop.CloseAt ~= nil then
		return
	end
	if pop.Kind == "GemConfirm" then
		self:_closeConfirm(false)
	else
		self:_cancelPicker()
	end
end

-- the item picture of a view (CONTRACT §5.2 + the lead's rule: Template wins over Image; a Pile is a Templates.Piles one)
function Binder._itemPicture(self: any, view: any): { [string]: any }?
	if type(view) ~= "table" then
		return nil
	end
	local p = self._p
	local item = if type(view.Item) == "table" then view.Item else view
	if type(item.Template) == "string" and find(p.TItems, item.Template) ~= nil then
		return pictureOf(find(p.TItems, item.Template))
	end
	if type(view.Template) == "string" and find(p.TItems, view.Template) ~= nil then
		return pictureOf(find(p.TItems, view.Template))
	end
	if type(item.Pile) == "string" and find(p.TPiles, item.Pile) ~= nil then
		return pictureOf(find(p.TPiles, item.Pile))
	end
	local image = if type(item.Image) == "string" and item.Image ~= "" then item.Image elseif type(view.Image) == "string" then view.Image elseif type(view.Icon) == "string" then view.Icon else nil
	if image ~= nil and image ~= "" then
		return { Image = image }
	end
	return nil
end

-- M16 (★ D36): BUY WITH GEMS: the item on its rarity tile, the price, the odds (crates), CANCEL / BUY <price>
function Binder.ConfirmGems(self: any, key: string, info: any)
	local rec = self._prices[key]
	if rec == nil or self._destroyed or type(info) ~= "table" then
		return
	end
	local frame = gui(self._p.Confirm)
	if switch(self.Gui, "GemConfirm") == false or frame == nil then
		-- no confirm (switch off): one tap buys
		local open = self._purchase
		if open ~= nil and open.Key == key then
			open.Phase = "Sent"
			open.At = self._t
		end
		animTo(rec.Wait, 1, self._t, T.Buy.Dim)
		self:_ctlCall("OnConfirm", key, true)
		return
	end
	self:_openPop("GemConfirm", key, frame)
	self:_fillConfirm(info)
	self:_popPad()
	self:_note("ConfirmGems")
end

function Binder._fillConfirm(self: any, info: any)
	local cp = self._confirmParts
	local pop = self._pop
	local rarity = if type(info.Rarity) == "string" then info.Rarity else "Common"
	local pair = C.Rarity[rarity] or C.Rarity.Common
	-- the tile: a plate + face pair (the stand-in's pictures: Back / Main), or the template's rounded Frame in the rarity
	-- colour under a clear Face (Figma 2037:83)
	local face = cp.Face
	local clearFace = face ~= nil and face:IsA("GuiObject") and not (face:IsA("ImageLabel") or face:IsA("ImageButton")) and face.BackgroundTransparency >= 0.99
	for name, color in { Plate = if clearFace then pair.Main else pair.Back, Face = pair.Main } do
		local part = cp[name]
		if part ~= nil and (part:IsA("ImageLabel") or part:IsA("ImageButton")) then
			(part :: any).ImageColor3 = color
		elseif part ~= nil and part:IsA("GuiObject") then
			(part :: any).BackgroundColor3 = color
		end
	end
	paint(cp.Item, self:_itemPicture(info))
	local count = if type(info.Count) == "string" then tonumber(string.match(info.Count, "%d+")) elseif type(info.Count) == "number" then info.Count else nil
	local name = tostring(info.Name or "")
	setText(cp.Name, if count ~= nil and count > 1 then tostring(count) .. " × " .. name else name)
	-- the line under it (the template's Sub): "Epic · Weapon Skin Crate" (the rarity and the card's own sub-line)
	local card = self._cards[pop.Key]
	local cardSub = if card ~= nil and type(card.View) == "table" and type(card.View.Sub) == "string" then card.View.Sub else nil
	local subText = if type(info.Sub) == "string" then info.Sub elseif cardSub ~= nil then rarity .. " · " .. cardSub else rarity
	-- (2026-11-12, audit D5) the duplicate refund once, on the sub-line ("Epic · Weapon Skin Crate · duplicate +750 coins")
	local refund = tonumber(info.Refund)
	if refund ~= nil and refund > 0 then
		subText ..= " · duplicate +" .. groups(refund) .. " coins"
	end
	setText(cp.Sub, subText)
	local price = if type(info.Price) == "number" then info.Price else 0
	setText(cp.PriceLabel, groups(price))
	setText(cp.BuyLabel, (cp.BuyPrefix or "BUY ") .. groups(price))
	pop.Price = price
	pop.Name = name
	-- (2026-11-12, audit D5) a percent with at most 2 places ("8.75%", "28%"); a tier row from the roll's table reads its
	-- skins ("Common ×4") and each skin's chance in the % column; rows without them read as before
	local function pctText(n: number): string
		local text = string.format("%.2f", math.floor(n * 100 + 0.5) / 100)
		text = string.gsub(text, "0+$", "")
		text = string.gsub(text, "%.$", "")
		return text .. "%"
	end
	-- the odds rows (crates only): Templates.OddsRow per rarity, top-down in Odds.List
	local odds = if type(info.Odds) == "table" then info.Odds else {}
	local list = cp.OddsList
	local template = self._p.TOddsRow
	local shown = #odds > 0 and list ~= nil and template ~= nil
	setVisible(cp.Odds, shown)
	self:_confirmCompact(not shown)
	if shown then
		local laid = list:FindFirstChildWhichIsA("UIGridStyleLayout") ~= nil
		local n = math.max(#odds, 5)
		-- the template's row metrics (Odds.List attributes RowHeight / RowPitch, design px), else the list split evenly
		local rowH, pitch = list:GetAttribute("RowHeight"), list:GetAttribute("RowPitch")
		local listH = designSize(list, self._p.Board, self._design, self._pageH).Y
		local metric = type(rowH) == "number" and type(pitch) == "number" and listH > 1
		for i, entry in odds do
			local row = template:Clone() :: GuiObject
			row.Name = "Odds" .. i
			row.Visible = true
			row.AnchorPoint = Vector2.new(0.5, 0.5)
			if laid then
				row.LayoutOrder = i
			elseif metric then
				row.Position = UDim2.fromScale(0.5, ((i - 1) * pitch + rowH / 2) / listH)
				row.Size = UDim2.fromScale(1, rowH / listH)
			else
				row.Position = UDim2.fromScale(0.5, (i - 0.5) / n)
				row.Size = UDim2.fromScale(1, 1 / n)
			end
			mark(row)
			local r = tostring(entry.Rarity or "Common")
			local percent = tonumber(entry.Percent) or 0
			local dot = row:FindFirstChild("Dot")
			if dot ~= nil and dot:IsA("GuiObject") then
				local color = (C.Rarity[r] or C.Rarity.Common).Main
				if dot:IsA("ImageLabel") then
					dot.ImageColor3 = color
				else
					dot.BackgroundColor3 = color
				end
			end
			-- (audit D5) "Common ×4" and each skin's chance; the bar stays the tier's share
			local skins, each = tonumber(entry.Skins), tonumber(entry.Each)
			setText(row:FindFirstChild("Rarity"), if skins ~= nil and skins >= 1 then r .. " ×" .. skins else r)
			setText(row:FindFirstChild("Percent"), pctText(if each ~= nil then each else percent))
			local fill = find(row, "Bar.Fill")
			if fill ~= nil and fill:IsA("GuiObject") then
				local k = math.clamp(percent / ODDS_FULL, 0, 1)
				fill.AnchorPoint = Vector2.new(0, 0.5)
				fill.Position = UDim2.fromScale(0, 0.5)
				fill.Size = UDim2.fromScale(k, 1)
				fill.BackgroundColor3 = (C.Rarity[r] or C.Rarity.Common).Main
			end
			row.Parent = list
			table.insert(pop.Rows, { Button = row, Owned = true, Odds = true, Rarity = r, Percent = percent })
		end
		local roots: { [Instance]: boolean } = {}
		for _, row in pop.Rows do
			roots[row.Button] = true
			scan(self._fader, row.Button, self._nodes.Confirm)
		end
		if self._nodes.Confirm ~= nil then
			self._nodes.Confirm.Dirty = true
		end
	end
end

-- without odds the confirm is shorter (the preview: 430 instead of 560): the buttons move up by the odds' height, the
-- panel shrinks from below, and the whole stays centred
function Binder._confirmCompact(self: any, compact: boolean)
	local cp = self._confirmParts
	local frame = gui(self._p.Confirm)
	local odds = gui(cp.Odds)
	if frame == nil or odds == nil or cp.Rest == nil then
		return
	end
	local k = if compact then odds.Size.Y.Scale else 0
	for _, name in { "Cancel", "Buy" } do
		local part, rest = gui(cp[name]), cp.Rest[name]
		if part ~= nil and rest ~= nil then
			part.Position = rest[1] - UDim2.fromScale(0, k)
		end
	end
	local panel, rest = gui(cp.Panel), cp.Rest.Panel
	if panel ~= nil and rest ~= nil then
		panel.Size = rest[2] - UDim2.fromScale(0, k)
		panel.Position = rest[1] - UDim2.fromScale(0, k / 2)
	end
	local own = cp.Rest.Self
	if own ~= nil then
		-- re-centred: the confirm (and its mover's rest) moves down by half what it lost
		local position = own[1] + UDim2.fromScale(0, k / 2 * own[2].Y.Scale)
		self._own[frame] = { Position = position, Size = own[2], Adopted = false }
		frame.Position = position
	end
	cp.Compact = compact
end

function Binder._closeConfirm(self: any, ok: boolean)
	local pop = self._pop
	if pop == nil or pop.Kind ~= "GemConfirm" or pop.CloseAt ~= nil then
		return
	end
	local key = pop.Key
	local rec = self._prices[key]
	self:_closePop()
	local t = self._t
	local open = self._purchase
	if ok then
		if open ~= nil and open.Key == key then
			open.Phase = "Sent"
			open.At = t
		end
		if rec ~= nil then
			animTo(rec.Wait, 1, t, T.Buy.Dim)
		end
		self:_ctlCall("OnConfirm", key, true)
	else
		if open ~= nil and open.Key == key then
			self._purchase = nil
		end
		if rec ~= nil then
			self:_unselect(rec)
			animTo(rec.Wait, 0, t, T.Buy.Undim)
		end
		self:_ctlCall("OnConfirm", key, false)
	end
	self:_note("Confirm:" .. tostring(ok))
end

-- M17 (★ D40): the price squashes and shakes +-7 px with a grey flick from its left end (I18), a bubble says how many
-- gems are missing (1.4 s), then the page scrolls to GEM PACKS (M8)
function Binder.NotEnough(self: any, key: string, need: any)
	local rec = self._prices[key]
	if rec == nil or self._destroyed then
		return
	end
	local t = self._t
	self._denied = key
	local open = self._purchase
	if open ~= nil and open.Key == key then
		self._purchase = nil
	end
	if rec.Sel.To ~= 0 or rec.Stamped then
		self:_unselect(rec, 0.1)
	end
	animTo(rec.Wait, 0, t, T.Buy.Undim)
	tap(rec.Press, t)
	rec.ShakeAt = t
	rec.ShakeSpec = T.Deny.Shake
	self:_inkCall("Flick", rec.Button) -- I18
	UiFx.PlaySound(UiFx.Sounds.Error)
	local n = tonumber(need)
	local text = if n ~= nil then "Need " .. groups(n) .. " more gems" else "Need more gems"
	setText(self._bubbleLabel, text)
	self._bubble = { Key = key, At = t + (T.Deny.BubbleDelay or 0.05), Text = text, Target = rec.Button }
	self:_placeBubble(rec.Button)
	setVisible(self._p.Pop, true)
	local serial = self._introSerial
	self:_at(t + (T.Deny.PointDelay or 0.9), function()
		if self._introSerial == serial and self._phase == "Shown" then
			self:PointAt("GemPacks")
		end
	end)
	self:_note("NotEnough:" .. key)
end

-- the bubble over the price (its middle T.Deny.Rise board px above the price's top edge); not drawn: the template's spot
function Binder._placeBubble(self: any, button: GuiObject)
	local bubble = gui(self._p.Bubble)
	local pop = gui(self._p.Pop)
	if bubble == nil or pop == nil then
		return
	end
	local ps = pop.AbsoluteSize
	if ps.X <= 1 or ps.Y <= 1 or button.AbsoluteSize.X <= 0 then
		return
	end
	local px = self._pxNow or self:_px()
	local cx = button.AbsolutePosition.X + button.AbsoluteSize.X / 2
	local top = button.AbsolutePosition.Y
	local y = top - (T.Deny.Rise or 37) * px
	local _, size = self:_rest(bubble)
	local position = UDim2.fromScale((cx - pop.AbsolutePosition.X) / ps.X, (y - pop.AbsolutePosition.Y) / ps.Y)
	self._own[bubble] = { Position = position, Size = size, Adopted = false }
	bubble.Position = position
end

-- M15 (★ D37): the picker: players in this server + a username search; a row that owns it reads OWNED, dimmed, not
-- selectable (D41); a pick closes it (0.12 s) and the controller opens Roblox's prompt
function Binder.OpenGiftPicker(self: any, key: string, picker: any)
	if self._destroyed or type(picker) ~= "table" then
		return
	end
	local frame = gui(self._p.Picker)
	if frame == nil or not self:_live() then
		return
	end
	self:_openPop("GiftPicker", key, frame)
	local box = self._pickerParts.Box
	if box ~= nil and box:IsA("TextBox") and box.Text ~= "" then
		box.Text = ""
	end
	-- the line under the title (the template's Sub): what is being gifted and its price, "Lotus · R$ 279"
	local rec = self._prices[key]
	local card = self._cards[key]
	local itemName = if type(picker.Item) == "string" then picker.Item
		elseif card ~= nil and type(card.View) == "table" and type(card.View.Name) == "string" then card.View.Name
		elseif key == "Featured" then Common.labelText(self._p.Title)
		else nil
	local priceText = if rec ~= nil then rec.PriceText else nil
	setText(self._pickerParts.Sub, if itemName ~= nil and priceText ~= nil then itemName .. " · " .. priceText else itemName or "")
	self:_fillPicker(picker)
	self:_note("OpenGiftPicker")
end

function Binder.UpdateGiftPicker(self: any, picker: any)
	local pop = self._pop
	if pop == nil or pop.Kind ~= "GiftPicker" or pop.CloseAt ~= nil or type(picker) ~= "table" then
		return
	end
	self:_fillPicker(picker)
	self:_note("UpdateGiftPicker")
end

function Binder.CloseGiftPicker(self: any)
	local pop = self._pop
	if pop ~= nil and pop.Kind == "GiftPicker" then
		self:_closePop()
	end
end

function Binder._fillPicker(self: any, picker: any)
	local pop = self._pop
	local pp = self._pickerParts
	local list = pp.List
	local template = self._p.TPlayerRow
	local hotKey = if pop.Hot ~= nil and pop.Rows[pop.Hot] ~= nil then pop.Rows[pop.Hot].UserId else nil
	for _, b in self:_popButtons() do
		self._focusKeys[b] = nil
	end
	self:_clearRows(pop)
	pop.Hot = nil
	local status = if type(picker.Status) == "string" and picker.Status ~= "" then picker.Status else nil
	setText(pp.Status, status or "")
	setVisible(pp.Status, status ~= nil)
	if list ~= nil and template ~= nil then
		if list:IsA("ScrollingFrame") then
			list.AutomaticCanvasSize = Enum.AutomaticSize.Y
			list.CanvasSize = UDim2.new()
		end
		if list:FindFirstChildWhichIsA("UIGridStyleLayout") == nil then
			local layout = Instance.new("UIListLayout")
			layout.Name = "Rows"
			layout.SortOrder = Enum.SortOrder.LayoutOrder
			layout.FillDirection = Enum.FillDirection.Vertical
			mark(layout)
			layout.Parent = list
		end
		local rows = if type(picker.Rows) == "table" then picker.Rows else {}
		for i, r in rows do
			if type(r) ~= "table" then
				continue
			end
			local b = template:Clone() :: GuiObject
			b.Name = "Row" .. i
			b.Visible = true
			b.LayoutOrder = i
			mark(b)
			for _, d in b:GetDescendants() do
				if d.Name == "UiFxHitArea" then
					d:Destroy()
				end
			end
			local owned = r.Owned == true
			local display = tostring(r.DisplayName or r.Name or "")
			setText(b:FindFirstChild("Name"), display)
			setText(b:FindFirstChild("Handle"), "@" .. tostring(r.Name or ""))
			setVisible(b:FindFirstChild("GiftPill"), not owned) -- the template's GIFT pill on the rows that can be picked
			local headshot = b:FindFirstChild("Headshot")
			if headshot ~= nil and headshot:IsA("ImageLabel") and type(r.Headshot) == "string" then
				headshot.Image = r.Headshot
			end
			setVisible(b:FindFirstChild("Owned"), owned)
			-- the hovered row's light (binder-owned)
			local hot = Instance.new("Frame")
			hot.Name = "Hot"
			hot.AnchorPoint = Vector2.new(0.5, 0.5)
			hot.Position = UDim2.fromScale(0.5, 0.5)
			hot.Size = UDim2.fromScale(1, 1)
			hot.BackgroundColor3 = C.HotRow
			hot.BackgroundTransparency = 1
			hot.BorderSizePixel = 0
			hot.ZIndex = b.ZIndex
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 12)
			corner.Parent = hot
			local stroke = Instance.new("UIStroke")
			stroke.Color = C.HotRow
			stroke.Thickness = 2
			stroke.Transparency = 1
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Parent = hot
			mark(hot)
			hot.Parent = b
			local row = { Button = b, UserId = r.UserId, Name = r.Name, Display = display, Owned = owned, Hot = hot, Stroke = stroke, HotA = anim(0), Connections = {} :: { RBXScriptConnection } }
			if b:IsA("GuiButton") then
				b.AutoButtonColor = false
				b.Selectable = not owned
				if not owned then
					local index = #pop.Rows + 1
					self:_wire(b, {}, function()
						self:_pick(index)
					end, function(visual: string)
						if visual == "Hot" or visual == "Pressed" then
							pop.Hot = index
						elseif pop.Hot == index then
							pop.Hot = nil
						end
					end, row.Connections)
				end
			end
			b.Parent = list
			table.insert(pop.Rows, row)
			if hotKey ~= nil and r.UserId == hotKey and not owned then
				pop.Hot = #pop.Rows
			end
		end
		local F = self._fader
		for _, row in pop.Rows do
			F.Skip[row.Hot] = true
			row.Node = addNode(F, row.Button.Name, row.Button, self._nodes.Picker)
			scan(F, row.Button, row.Node)
			if row.Node ~= nil then
				row.Node.Dirty = true
			end
		end
	end
	self:_pickerRowSizes()
	self:_popPad()
end

-- the rows' height in GUI px (74 design px, 12 apart) at the screen's scale; again on every refit
function Binder._pickerRowSizes(self: any)
	local pop = self._pop
	if pop == nil or pop.Kind ~= "GiftPicker" then
		return
	end
	local px = self._pxNow or self:_px()
	local list = self._pickerParts.List
	-- the template's List attributes (RowHeight / RowGap, design px) win over the preview's 74 / 12
	local rowH = if list ~= nil then list:GetAttribute("RowHeight") else nil
	local gap = if list ~= nil then list:GetAttribute("RowGap") else nil
	local h = if type(rowH) == "number" and rowH > 0 then rowH else PICKER_ROW_H
	local g = if type(gap) == "number" and gap >= 0 then gap else ROW_GAP
	for _, row in pop.Rows do
		row.Button.Size = UDim2.new(1, 0, 0, math.max(1, math.floor(h * px + 0.5)))
	end
	local layout = if list ~= nil then list:FindFirstChild("Rows") else nil
	if layout ~= nil and layout:IsA("UIListLayout") then
		layout.Padding = UDim.new(0, math.floor(g * px + 0.5))
	end
end

function Binder._pick(self: any, index: number)
	local pop = self._pop
	if pop == nil or pop.Kind ~= "GiftPicker" or pop.CloseAt ~= nil then
		return
	end
	local row = pop.Rows[index]
	if row == nil or row.Owned then
		return -- D41: they own it, they can't be picked
	end
	local key = pop.Key
	self:_closePop()
	self:_ctlCall("OnGiftPick", key, row.UserId)
	self:_note("Pick")
end

function Binder._cancelPicker(self: any)
	local pop = self._pop
	if pop == nil or pop.Kind ~= "GiftPicker" or pop.CloseAt ~= nil then
		return
	end
	local key = pop.Key
	self:_closePop()
	self:_ctlCall("OnGiftCancel", key)
end

-- typing in the search: OnGiftSearch after 0.4 s of quiet, from 3 letters (an emptied box asks for the list again)
function Binder._onSearchText(self: any, text: string)
	local pop = self._pop
	if pop == nil or pop.Kind ~= "GiftPicker" or pop.CloseAt ~= nil or text == pop.Search then
		return
	end
	pop.Search = text
	pop.SearchAt = self._t + ((T.Gift.Search and T.Gift.Search.Debounce) or 0.4)
end

function Binder._stepSearch(self: any, t: number)
	local pop = self._pop
	if pop == nil or pop.Kind ~= "GiftPicker" or pop.SearchAt == nil or t < pop.SearchAt then
		return
	end
	pop.SearchAt = nil
	local text = pop.Search
	local min = (T.Gift.Search and T.Gift.Search.MinChars) or 3
	if #text >= min or text == "" then
		self:_ctlCall("OnGiftSearch", pop.Key, text)
	end
end

-- M15's end (E18): the gift square pops (0.26) with a bigger purple burst + a yellow dot (I16) and a toast
function Binder.GiftSent(self: any, key: string, info: any)
	if self._destroyed then
		return
	end
	local t = self._t
	local g = self._gifts[key]
	if g ~= nil then
		g.SentAt = t
		self:_inkCall("GiftSent", g.Button)
	end
	self:CloseGiftPicker()
	local name = if type(info) == "table" and info.Name ~= nil then tostring(info.Name) else "them"
	self:_at(t + (T.Gift.ToastDelay or 0.1), function()
		if self:_live() then
			self:_showToast({ Gift = true, Line1 = "Gift sent to " .. name .. "!", Line2 = "if they're offline, it waits in their gift inbox", Hold = T.Gift.ToastHold })
		end
	end)
	self:_note("GiftSent")
end

-- E17: { Icon, Line1, Line2, Action = "OPEN" | "USE" | nil, ActionKey, Template?, Hold? }; after a gem spend it waits for
-- the spend's beat (its start + 0.70 s, the buy video)
function Binder.Toast(self: any, view: any)
	if type(view) ~= "table" or self._destroyed then
		return
	end
	local due = self._spendAt + (T.GemSpend.ToastDelay or 0.7)
	if self._t < due then
		self:_at(due, function()
			self:_showToast(view)
		end)
		return
	end
	self:_showToast(view)
end

function Binder._showToast(self: any, view: any)
	local tp = self._toastParts
	local frame = gui(self._p.Toast)
	if frame == nil then
		return
	end
	local icon = tp.Icon
	if icon ~= nil then
		local glyph = icon:FindFirstChild("GiftGlyph")
		if glyph ~= nil then
			glyph:Destroy()
		end
		if view.Gift == true then
			local g = self._gifts.Featured
			local face = if g ~= nil then find(g.Button, "Face") else nil
			local mark2 = if g ~= nil then find(g.Button, "Icon") else nil
			paint(icon, pictureOf(face) or { Image = "" })
			if mark2 ~= nil and mark2:IsA("ImageLabel") then
				local copy = mark2:Clone()
				copy.Name = "GiftGlyph"
				copy.AnchorPoint = Vector2.new(0.5, 0.5)
				copy.Position = UDim2.fromScale(0.5, 0.5)
				mark(copy)
				copy.Parent = icon
			end
		else
			paint(icon, self:_itemPicture(view) or { Image = "" })
		end
	end
	setText(tp.Line1, tostring(view.Line1 or ""))
	setText(tp.Line2, tostring(view.Line2 or ""))
	setVisible(tp.Line2, view.Line2 ~= nil and view.Line2 ~= "")
	local line1 = textOf(tp.Line1)
	if line1 ~= nil then
		local tint = if type(view.Kind) == "string" then NOTICE_COLORS[view.Kind] else nil
		line1.TextColor3 = tint or tp.Line1Color or C.White
	end
	local action = if type(view.Action) == "string" and view.Action ~= "" then view.Action else nil
	setVisible(tp.Action, action ~= nil)
	if action ~= nil then
		setText(tp.ActionLabel, action)
	end
	self._toast = { View = view, At = self._t, Hold = if type(view.Hold) == "number" then view.Hold else T.Toast.Hold, LeaveAt = nil :: number? }
	setVisible(self._p.Pop, true)
	setVisible(frame, true)
	if self._nodes.Toast ~= nil then
		self._nodes.Toast.Dirty = true
	end
	if icon ~= nil and icon:FindFirstChild("GiftGlyph") ~= nil then
		scan(self._fader, icon, self._nodes.Toast)
	end
	self:_note("Toast")
end

function Binder._toastAction(self: any)
	local toast = self._toast
	if toast == nil or toast.LeaveAt ~= nil then
		return
	end
	local view = toast.View
	toast.LeaveAt = self._t
	if type(view.Action) == "string" then
		self:_ctlCall("OnToastAction", view.ActionKey)
	end
end

-- the 11-05 Notice (a line of text): now the toast card (E17); an empty text sends it out
function Binder.Notice(self: any, text: any, kind: any)
	if type(text) ~= "string" or text == "" then
		local toast = self._toast
		if toast ~= nil and toast.LeaveAt == nil then
			toast.LeaveAt = self._t
		end
		return
	end
	self:_showToast({ Line1 = text, Line2 = "", Kind = kind })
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
	if self._revealArmed and not self:_revealMode() then
		for _, def in SECTIONS do
			if def.Lower then
				self:_reveal(def.Id) -- the touch row shows every section: what waited drops in now
			end
		end
	end
	if atRest(self._fader) then
		scan(self._fader, self.Gui, nil)
	end
	self:_pickerRowSizes()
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
	local since = self._t -- the clock of every hover / focus / device change made since the last Step
	self._t += d
	local t = self._t
	self:_runDue(t)
	self:_stepPurchase(t)
	self:_stepSearch(t)
	self:_layoutCall("Step", d)
	self:_checkReveal()
	self:_follow()
	self:_render(t, since)
	self:_inkCall("Step", d)
end

----------------------------------------------------------------------------------------------------------- render
-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) _render's helpers at module scope: no closures made per frame
-- (they read only their arguments, T and the module's own helpers); the lists _renderRing walks, made once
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
-- a card's entrance `e` s after its section's start: fade + rise 35 ms apart, the face settles, its parts pop in. Its
-- values (pure functions of e, base and the card's index) are kept on the card: a call with the same e and base (a
-- lower section waiting for M14 passes e = -1 every frame) applies them again without evaluating the eleven curves
local function cardIn(c: any, e: number, base: number)
	local v = c.InValues
	if v == nil or v.E ~= e or v.Base ~= base or v.Index ~= c.Index then
		local O = T.Open
		local index = c.Index
		local cardStart = base + O.CardFade.Stagger * (index - 1)
		v = v or {}
		v.E, v.Base, v.Index = e, base, index
		v.Fade = at(O.CardFade, e, index, base)
		v.Rise = O.CardRise.From * (1 - at(O.CardRise, e, index, base))
		v.Settle = O.FaceSettle.From * (1 - at(O.FaceSettle, e, 1, cardStart))
		v.ItemFade = at(O.ItemFade, e, 1, cardStart)
		v.ItemScale = lerp(O.ItemScale.From, 1, at(O.ItemScale, e, 1, cardStart))
		v.TagFade = at(O.CardTagFade, e, 1, cardStart)
		v.TagScale = lerp(O.CardTagScale.From, 1, at(O.CardTagScale, e, 1, cardStart))
		v.CountFade = at(O.CountFade, e, 1, cardStart)
		v.CountScale = lerp(O.CountScale.From, 1, at(O.CountScale, e, 1, cardStart))
		v.PriceScale = lerp(O.CardPriceScale.From, 1, at(O.CardPriceScale, e, 1, cardStart))
		v.GiftScale = lerp(O.CardGiftScale.From, 1, at(O.CardGiftScale, e, 1, cardStart))
		c.InValues = v
	end
	alpha(c.Node, v.Fade)
	move(c.Mover, 0, v.Rise)
	move(c.FaceMover, v.Settle, v.Settle)
	alpha(c.ItemNode, v.ItemFade)
	scale(c.ItemMover, v.ItemScale)
	alpha(c.TagNode, v.TagFade)
	scale(c.TagMover, v.TagScale)
	alpha(c.CountNode, v.CountFade)
	scale(c.CountMover, v.CountScale)
	scale(c.Price.Mover, v.PriceScale)
	if c.Gift ~= nil then
		scale(c.Gift.Mover, v.GiftScale)
	end
end
local GLYPH_LETTERS = table.freeze({ "A", "X", "Y" })
local CENTRE = Vector2.new(0.5, 0.5)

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
	local O = T.Open -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) alpha / move / scale / cardIn: module scope, above

	-- the open (M1)
	local introAt = self._introAt
	local e = if introAt ~= nil then t - introAt - O.Start else math.huge
	if introAt ~= nil and e >= self._introEnd then
		self._introAt = nil
		e = math.huge
		if self._phase == "Opening" then
			self._phase = "Shown"
			dirtyAll(self._fader) -- one exact write of the rest values (whatever else wrote meanwhile)
			self:_dirtyLooks()
			local pending = self._pointPending
			if pending ~= nil then
				self._pointPending = nil
				self:PointAt(pending)
			end
		end
	end
	local opening = e < math.huge
	local ringGate = if opening then e >= (O.FocusRing.Delay or 0.36) else true
	if opening then
		alpha(nodes.Featured, at(O.FeaturedFade, e))
		move(mv.Featured, O.FeaturedSlide.From * (1 - at(O.FeaturedSlide, e)), 0)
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
		-- the two Koi skins pop (+0.12 / +0.18: 0.85 -> 1, 0.26 Back Out, with a 0.14 fade)
		for i, name in { "KoiAK", "KoiPistol" } do
			alpha(nodes[name], at(O.SkinFade, e, i))
			scale(mv[name], lerp(O.SkinScale.From, 1, at(O.SkinScale, e, i)))
		end
		local fg = self._gifts.Featured
		if fg ~= nil then
			alpha(fg.Node, at(O.FeaturedGiftFade, e))
			scale(fg.Mover, lerp(O.FeaturedGiftScale.From, 1, at(O.FeaturedGiftScale, e)))
		end
		-- the sections: headers slide in, the cards drop in 35 ms apart (the lower two only where they don't wait, M14)
		for _, def in SECTIONS do
			if def.Lower and not self._introLower then
				continue
			end
			local sec = self._sections[def.Id]
			local hd = O.SectionHeaderDelays[def.Id] or 0.08
			alpha(sec.HeaderNode, at(O.HeaderFade, e, 1, hd))
			move(sec.HeaderMover, O.HeaderSlide.From * (1 - at(O.HeaderSlide, e, 1, hd)), 0)
			local base = O.SectionCardDelays[def.Id] or 0.12
			for _, c in sec.Cards do
				cardIn(c, e, base)
			end
		end
		alpha(self._sections.Deals.RefreshNode, at(O.RefreshFade, e))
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

	-- M14 (★ D33): on the board modes GEM PACKS / COIN PACKS wait for their first time in view, then drop in
	if self._revealArmed and not (opening and self._introLower) then
		local R = T.Reveal
		for _, def in SECTIONS do
			if not def.Lower then
				continue
			end
			local sec = self._sections[def.Id]
			local revealedAt = self._revealed[def.Id]
			local er = if revealedAt ~= nil then t - revealedAt else -1
			if er < 0 or er < (R.CardDelay or 0.06) + CARD_IN_END then
				alpha(sec.HeaderNode, at(R.HeaderFade, er))
				move(sec.HeaderMover, R.HeaderSlide.From * (1 - at(R.HeaderSlide, er)), 0)
				for _, c in sec.Cards do
					cardIn(c, er, R.CardDelay or 0.06)
				end
			end
		end
	end
	-- a card that arrived while the Shop shows drops in on its own
	for _, c in self._cards do
		local born = c.BornAt
		if born ~= nil then
			local eb = t - born
			if eb >= CARD_IN_END then
				c.BornAt = nil
			else
				cardIn(c, eb, 0)
			end
		end
	end

	-- the close (M9): the cards on screen fold up bottom-first, the Featured last; then the screen fades and shrinks
	local K = T.Close
	local closeAt = self._closeAt
	local plan = self._closePlan
	if closeAt ~= nil and plan ~= nil and (self._phase == "Closing" or self._phase == "Closed") then
		local ec = if self._phase == "Closed" then plan.Total + 1 else t - closeAt
		for index, c in plan.Folds do
			local u = at(K.Fold, ec, index)
			alpha(c.Node, 1 - u)
			move(c.Mover, 0, K.Fold.To * u)
		end
		if plan.Featured then
			local uf = at(K.Fold, ec, #plan.Folds + 1)
			alpha(nodes.Featured, 1 - uf)
			move(mv.Featured, 0, K.Fold.To * uf)
		end
		local us = at(K.Screen, ec, 1, plan.ScreenStart)
		alpha(nodes.Board, 1 - us)
		scale(mv.Board, lerp(1, K.Screen.To, us))
		local ub = at(K.Background, ec, 1, plan.ScreenStart)
		alpha(nodes.Background, 1 - ub)
		if self._phase == "Closing" and ec >= plan.Total then
			self:_finishClose()
		end
	end

	-- hover / pad focus (M2), presses (M3), the click rule (D7), shakes (M5 / M17), pops
	local live = self:_live()
	local popUp = self:_popUp()
	local touch = self._device == "Touch"
	local focusKey = if self._device == "Gamepad" then self:_focusKey() else nil
	local H, Pr = T.Hover, T.Press
	for _, rec in self._prices do
		local c = rec.Card
		local hot = live and not popUp and not touch and (rec.Hot or (c ~= nil and c.PointerIn) or focusKey == rec.Key)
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
		local spec = rec.ShakeSpec or T.Soon
		local shake = (t - rec.ShakeAt) / spec.Time
		if shake >= 0 and shake < 1 then
			move(rec.Mover, (spec.Amplitude or 7) * math.sin(2 * math.pi * (spec.Swings or 3) * shake) * (1 - shake), 0)
		end
	end
	-- M8: the pointed section's prices bump 50 ms apart after its header
	local pointAt = self._pointAt
	local pointSec = if self._pointSection ~= nil then self._sections[self._pointSection] else nil
	if pointAt ~= nil and pointSec ~= nil then
		local n = 0
		for index = 1, #pointSec.Slots do
			local c = pointSec.Cards[index]
			if c ~= nil then
				n += 1
				c.Price.PopAt = pointAt
				c.Price.PopExtra = (T.Point.Prices.Stagger or 0.05) * (n - 1)
			end
		end
		if t - pointAt > (T.Point.Prices.Delay or 0) + (T.Point.Prices.Stagger or 0) * math.max(n - 1, 0) + T.Point.Prices.Time then
			self._pointAt = nil
			for _, c in pointSec.Cards do
				c.Price.PopAt = -1e9
			end
		end
	end
	for id, sec in self._sections do
		local popAt = self._headerPopAt[id]
		if popAt ~= nil then
			scale(sec.HeaderMover, pop(T.Point.Header, t - popAt))
		end
	end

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
		if c.TagShift ~= nil and c.CountText ~= nil then
			-- in layout px that land on exactly TagShift card design px, whatever size the layout draws the card at
			local fw = c.Frame.AbsoluteSize.X
			local k = if fw > 1 and c.DesignW > 0 then (fw / c.DesignW) / math.max(self._pxNow or 1, 1e-6) else 1
			move(c.TagMover, c.TagShift * k, 0)
		end
		if c.CountPopAt > -1e8 then
			scale(c.CountMover, pop(T.GemSpend.CountPop, t - c.CountPopAt))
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
	-- the gift squares (M2 x1.08, M3, the hide-until-usable pop-in, M15's sent pop)
	for _, g in self._gifts do
		if g.Shown then
			local hot = live and not popUp and not touch and g.Hot
			animTo(g.Hover, if hot then 1 else 0, t0, H.Gift or H.Button)
			local s = 1 + (((H.Gift or H.Button).Peak or 1.08) - 1) * animGet(g.Hover, t) - (1 - Pr.Down.To) * pressAmount(g.Press, t, Pr.Down, Pr.Up)
			if g.AppearAt > -1e8 then
				s *= lerp(T.Gift.Appear.From or 0, 1, at(T.Gift.Appear, t - g.AppearAt))
			end
			if g.SentAt > -1e8 then
				s *= pop(T.Gift.Sent, t - g.SentAt)
			end
			scale(g.Mover, s)
		end
	end

	-- BACK and the "+" buttons: hover x1.05 and the press
	do
		local b = self._back
		animTo(b.Hover, if live and not popUp and (b.Hot and not touch or focusKey == "Back") then 1 else 0, t0, H.Button)
		scale(mv.Back, 1 + (H.Button.Peak - 1) * animGet(b.Hover, t) - (1 - Pr.Down.To) * pressAmount(b.Press, t, Pr.Down, Pr.Up))
	end
	for name, cn in self._counters do
		animTo(cn.Hover, if live and not popUp and (cn.Hot and not touch or focusKey == name) then 1 else 0, t0, H.Button)
		scale(cn.PlusMover, 1 + (H.Button.Peak - 1) * animGet(cn.Hover, t) - (1 - Pr.Down.To) * pressAmount(cn.Press, t, Pr.Down, Pr.Up))
		if cn.To ~= nil then
			self:_writeCount(cn, self:_counterValue(cn, t))
		end
		scale(cn.IconMover, pop(T.Buy.IconBump, t - cn.BumpAt))
		scale(cn.CountMover, pop(T.Buy.NumberBump, t - cn.BumpAt))
	end

	-- the timers' rolls (M6)
	for _, r in self._rolls do -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) made once at bind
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

	-- the game's pop-ups (T.Pop: fade 0.14 + UIScale 0.9 -> 1 Back Out; close 0.12 Quad In), the dim, the picker's rows
	local P = T.Pop
	local open = self._pop
	if open ~= nil then
		local a: number
		local s: number
		local shownFor = (open.CloseAt or t) - open.OpenAt
		if open.CloseAt ~= nil then
			local u = at(P.Close, t - open.CloseAt)
			a = at(P.Fade, shownFor) * (1 - u)
			s = lerp(lerp(P.Open.From or 0.9, 1, at(P.Open, shownFor)), P.Close.To or 0.96, u)
		else
			a = at(P.Fade, shownFor)
			s = lerp(P.Open.From or 0.9, 1, at(P.Open, shownFor))
		end
		local node = if open.Kind == "GemConfirm" then nodes.Confirm else nodes.Picker
		alpha(node, a)
		scale(if open.Kind == "GemConfirm" then mv.Confirm else mv.Picker, s)
		local dim = p.Dim
		if dim ~= nil and dim:IsA("GuiObject") then
			local shown = dim:GetAttribute("ShowTransparency") -- the template's own (0.55), else T.Pop.Dim's 45 %
			local opacity = if type(shown) == "number" then 1 - shown else (P.Dim or 0.45)
			local value = 1 - opacity * a * (if nodes.Board ~= nil then nodes.Board.Alpha else 1)
			if math.abs(dim.BackgroundTransparency - value) > 1e-4 then
				dim.BackgroundTransparency = value
			end
		end
		if open.Kind == "GiftPicker" then
			for index, row in open.Rows do
				animTo(row.HotA, if open.Hot == index and open.CloseAt == nil and not row.Owned then 1 else 0, t0, T.Gift.RowHot)
				local h = animGet(row.HotA, t) * a
				-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) written when it changes, as setLook does for the binder's
				-- other looks: a row's Hot light and its stroke are made in _fillPicker (skipped by the fader); only a screen
				-- transition also writes them, and _dirtyLooks has them written again after one
				if row.LastH ~= h then
					row.Hot.BackgroundTransparency = 1 - 0.16 * h
					row.Stroke.Transparency = 1 - 0.7 * h
					row.LastH = h
				end
				if row.Owned then
					alpha(row.Node, 0.5) -- D41: dimmed
				end
			end
		end
		if open.CloseAt ~= nil and t - open.CloseAt >= P.Close.Time then
			self:_closePopNow()
		end
	end
	-- the toast (E17 / E18): rises 30 px (0.22 Back Out) over a 0.16 fade, holds, leaves 16 px down (0.20 Quad In)
	local toast = self._toast
	local tf = gui(p.Toast)
	if tf ~= nil then
		if toast ~= nil then
			local Tt = T.Toast
			local leaveAt = toast.LeaveAt or (toast.At + toast.Hold)
			local a: number
			local dy: number
			if t < leaveAt then
				local age = t - toast.At
				a = at(Tt.Fade, age)
				dy = (Tt.Rise.From or TOAST_DY) * (1 - at(Tt.Rise, age))
			else
				local u = at(Tt.Leave, t - leaveAt)
				a = at(Tt.Fade, leaveAt - toast.At) * (1 - u)
				dy = (Tt.Leave.To or 16) * u
				if u >= 1 then
					self._toast = nil
					a = 0
					tf.Visible = false
				end
			end
			alpha(nodes.Toast, a)
			move(mv.Toast, 0, dy)
		elseif tf.Visible then
			tf.Visible = false
		end
	end
	-- the bubble (M17): pops 0.20 Back Out from 0.8, holds 1.4 s, fades 0.16
	local bubble = self._bubble
	local bf = gui(p.Bubble)
	if bf ~= nil then
		if bubble ~= nil then
			local D = T.Deny
			local age = t - bubble.At
			local a, s = 0, D.Bubble.From or 0.8
			if age >= 0 and age < D.Hold then
				a = at(D.BubbleFade, age)
				s = lerp(D.Bubble.From or 0.8, 1, at(D.Bubble, age))
			elseif age >= D.Hold then
				local u = at(D.BubbleOut, age - D.Hold)
				a, s = 1 - u, 1
				if u >= 1 then
					self._bubble = nil
				end
			end
			setVisible(bf, self._bubble ~= nil and age >= 0)
			alpha(nodes.Bubble, a)
			scale(mv.Bubble, s)
		elseif bf.Visible then
			bf.Visible = false
		end
	end
	setVisible(p.Pop, self._pop ~= nil or self._toast ~= nil or self._bubble ~= nil)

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
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) the same inputs as this price's last pass and no look made
		-- dirty since (_dirtyLooks and _priceCurrency forget LookIn): each setLook below would leave its look as it is
		local was = rec.LookIn
		if was ~= nil and was.Eff == eff and was.Dark == dark and was.Wait == wait and was.SelFace == selFace and was.Textures == textures and was.Currency == rec.Currency then
			continue
		end
		local labelA = eff * (1 - dark) * lerp(1, T.Buy.Dim.To, wait)
		setLook(rec.Face, eff * (1 - dark))
		setLook(rec.SelectedFace, eff * (if textures then selFace else 0) * (1 - dark))
		setLook(rec.OwnedFace, eff * dark)
		setLook(rec.LabelLook, labelA)
		setLook(rec.GemLook, if rec.Currency == "Gems" then labelA else 0)
		setLook(rec.StateLook, eff * dark)
		if was == nil then
			was = {}
			rec.LookIn = was
		end
		was.Eff, was.Dark, was.Wait, was.SelFace, was.Textures, was.Currency = eff, dark, wait, selFace, textures, rec.Currency
	end
	for _, r in self._rolls do -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) made once at bind
		if r ~= nil and r.A.Visible then
			local owner = self._fader.ByRoot[r.Label] or (if r == self._rollEnds then nodes.Timer else self._sections.Deals.RefreshNode)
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
			local spec = cn.GainSpec or T.Buy.Gain
			local q = (t - cn.GainAt) / spec.Time
			if q > 0 and q < 1 then
				-- the preview's "+N" / "-N": in over the first sixth, out over the last 40 %, rising 22 px (Cubic Out)
				local a = math.min(1, q * 6) * (1 - math.max(0, (q - 0.6) / 0.4))
				gain.Visible = true
				local label = textOf(gain)
				local tint = cn.GainTint or cn.GainColor
				if label ~= nil and tint ~= nil and label.TextColor3 ~= tint then
					label.TextColor3 = tint
				end
				setLook(cn.GainLook, a * (if cn.Node ~= nil then cn.Node.Eff else boardEff))
				if cn.GainMover ~= nil then
					cn.GainMover.Dy = (spec.Rise or -22) * outCubic(q)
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
	-- E14 (★ D38): the Legendary shine on the orange cards and the Featured panel, staggered 0.12 s
	local cs = cardShine()
	if cs ~= nil then
		local on = live and switch(self.Gui, "CardShine") ~= false
		local base = t - self._shineT0
		for _, c in self._cards do
			if c.ShineObj ~= nil then
				local shown = on and c.Shine and (c.Node == nil or c.Node.Eff > 0.05)
				pcall(cs.step, c.ShineObj, base - (T.Shine.Stagger or 0.12) * c.ShineIx, shown)
			end
		end
		local fs = self._featuredShine
		if fs ~= nil then
			pcall(cs.step, fs, base - (T.Shine.FeaturedPhase or 0.3), on and (nodes.Featured == nil or nodes.Featured.Eff > 0.05))
		end
	end
	self:_renderRing(t, boardEff, ringGate and live, t0)
end

-- M12 / E9: the white ring + glow glides 0.12 s to the focused button (gamepad only)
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
	-- the glyphs: A on everything the ring frames; X / Y only on a price that gifts / inspects (never in a pop-up). Each
	-- 40 x 40 design px, centred on the ring's height, packed left from 30 px right of its right edge, 48 px apart
	-- (shop2-import, Figma); when that row would leave the board, it packs leftwards from the ring's left edge instead
	local glyphs = self._ringGlyphs
	if glyphs ~= nil and next(glyphs) ~= nil then
		local key = if target ~= nil then self._focusKeys[target] else nil
		local onPrice = key ~= nil and self._prices[key] ~= nil and not self:_popUp()
		local g = if onPrice then self._gifts[key :: string] else nil
		local c = if onPrice then self._cards[key :: string] else nil
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) one `want` table refilled each frame; the letters made once
		local want = self._ringWant
		if want == nil then
			want = {}
			self._ringWant = want
		end
		want.A = true
		want.X = g ~= nil and g.Shown
		want.Y = onPrice and (key == "Featured" or (c ~= nil and c.Kind == "Deal"))
		local px = self._pxNow or 1
		local n = 0
		for _, letter in GLYPH_LETTERS do
			if glyphs[letter] ~= nil and want[letter] then
				n += 1
			end
		end
		local box = self._ringBox
		local left = false
		if box ~= nil and bs.X > 1 and n > 0 then
			local right = (box[1] + box[3] / 2) * bs.X
			left = right + (30 + 48 * (n - 1) + 20) * px > bs.X
		end
		local k = 0
		for _, letter in GLYPH_LETTERS do -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) made once
			local glyph = glyphs[letter]
			if glyph ~= nil then
				local on = want[letter] == true
				setVisible(glyph, on)
				if on then
					local dx = math.floor((30 + 48 * k) * px + 0.5)
					local position = if left then UDim2.new(0, -dx, 0.5, 0) else UDim2.new(1, dx, 0.5, 0)
					local side = math.max(1, math.floor(40 * px + 0.5))
					local size = UDim2.fromOffset(side, side)
					if glyph.AnchorPoint ~= CENTRE then -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) made once
						glyph.AnchorPoint = CENTRE
					end
					if glyph.Position ~= position then
						glyph.Position = position
					end
					if glyph.Size ~= size then
						glyph.Size = size
					end
					k += 1
				end
			end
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
	local gifts: { [string]: boolean } = {}
	local selected: string? = nil
	for key, rec in self._prices do
		prices[key] = rec.State
		local sel = animGet(rec.Sel, t)
		if rec.Sel.To > 0.5 and (selected == nil or key < selected) then
			selected = key
		end
		looks[key] = {
			State = rec.State,
			Currency = rec.Currency,
			Text = Common.labelText(rec.Label),
			StateText = Common.labelText(rec.StateLabel),
			GemIcon = rec.GemIcon ~= nil and rec.GemIcon.Visible,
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
			Shaking = t - rec.ShakeAt < (rec.ShakeSpec or T.Soon).Time,
		}
	end
	for key, g in self._gifts do
		gifts[key] = g.Shown and g.Button.Visible
	end
	local cards: { [string]: any } = {}
	local sections: { [string]: any } = {}
	for _, def in SECTIONS do
		local sec = self._sections[def.Id]
		local keys: { string } = {}
		local shownSlots = 0
		for index, slot in sec.Slots do
			if slot.Visible then
				shownSlots += 1
			end
			local c = sec.Cards[index]
			if c ~= nil then
				table.insert(keys, c.Key)
				local item = c.Item
				cards[c.Key] = {
					Key = c.Key,
					Kind = c.Kind,
					Id = c.Id,
					Section = def.Id,
					Slot = index,
					Wide = c.Wide,
					Name = Common.labelText(c.NameLabel),
					Sub = Common.labelText(c.Sub),
					Tag = if gui(c.Tag) ~= nil and c.Tag.Visible then Common.labelText(c.TagLabel) else nil,
					Rarity = c.Rarity,
					Count = if gui(c.Count) ~= nil and c.Count.Visible then Common.labelText(c.CountLabel) else nil,
					Item = c.ItemKey,
					ItemImage = if item ~= nil and item:IsA("ImageLabel") then item.Image else nil,
					Render = c.ItemExtra ~= nil and c.ItemExtra.Name == "ItemRender",
					Shine = c.Shine,
					Shining = c.ShineObj ~= nil,
					Gift = c.Gift ~= nil and c.Gift.Shown,
					Price = c.Price.State,
					Text = Common.labelText(c.Price.Label),
					Alpha = if c.Node ~= nil then c.Node.Eff else 1,
					Lift = animGet(c.Lift, t),
					Flipping = c.FlipAt ~= nil,
					Born = c.BornAt ~= nil,
					TagShifted = c.TagShift ~= nil and c.CountText ~= nil,
					Frame = c.Frame,
				}
			end
		end
		sections[def.Id] = {
			Cards = #keys,
			Keys = keys,
			Slots = #sec.Slots,
			SlotsShown = shownSlots,
			Title = Common.labelText(sec.HeaderLabel),
			Revealed = not def.Lower or not self._revealArmed or self._revealed[def.Id] ~= nil,
			HeaderAlpha = if sec.HeaderNode ~= nil then sec.HeaderNode.Eff else 1,
		}
	end
	local counters = {}
	for name, cn in self._counters do
		local spec = cn.GainSpec or T.Buy.Gain
		counters[name] = {
			Text = Common.labelText(cn.Count),
			Target = cn.To,
			Flying = cn.Flying ~= nil,
			Hold = cn.Hold,
			Gain = if t - cn.GainAt >= 0 and t - cn.GainAt < spec.Time then cn.GainText else nil,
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
	local pop = self._pop
	local popInfo: any = nil
	if pop ~= nil then
		local rows = {}
		for index, row in pop.Rows do
			table.insert(rows, if row.Odds then { Rarity = row.Rarity, Percent = row.Percent } else {
				Name = row.Name,
				Display = row.Display,
				UserId = row.UserId,
				Owned = row.Owned,
				Selectable = row.Button:IsA("GuiObject") and (row.Button :: any).Selectable,
				Hot = pop.Hot == index,
				Alpha = if row.Node ~= nil then row.Node.Eff else nil,
				Pill = (function(): boolean?
					local pill = row.Button:FindFirstChild("GiftPill")
					return if pill ~= nil and pill:IsA("GuiObject") then pill.Visible else nil
				end)(),
			})
		end
		local cp = self._confirmParts
		popInfo = {
			Kind = pop.Kind,
			Key = pop.Key,
			Closing = pop.CloseAt ~= nil,
			Rows = rows,
			Name = if pop.Kind == "GemConfirm" then Common.labelText(cp.Name) else nil,
			Price = if pop.Kind == "GemConfirm" then Common.labelText(cp.PriceLabel) else nil,
			Buy = if pop.Kind == "GemConfirm" then Common.labelText(cp.BuyLabel) else nil,
			Odds = if pop.Kind == "GemConfirm" then (gui(cp.Odds) ~= nil and cp.Odds.Visible) else nil,
			Compact = if pop.Kind == "GemConfirm" then cp.Compact == true else nil,
			Sub = Common.labelText(if pop.Kind == "GemConfirm" then cp.Sub else self._pickerParts.Sub),
			Status = if pop.Kind == "GiftPicker" and gui(self._pickerParts.Status) ~= nil and self._pickerParts.Status.Visible then Common.labelText(self._pickerParts.Status) else nil,
			Search = pop.Search,
			Alpha = (function(): number?
				local node = if pop.Kind == "GemConfirm" then nodes.Confirm else nodes.Picker
				return if node ~= nil then node.Eff else nil
			end)(),
			Dim = if gui(p.Dim) ~= nil then p.Dim.BackgroundTransparency else nil,
		}
	end
	local toast = self._toast
	local tp = self._toastParts
	local scroll: any = nil
	if okLayout and type(layoutInfo) == "table" and type(layoutInfo.Scroll) == "table" then
		scroll = table.clone(layoutInfo.Scroll)
	elseif okLayout and type(layoutInfo) == "table" and type(layoutInfo.Scroll) == "number" then
		scroll = { Y = layoutInfo.Scroll, Max = layoutInfo.MaxScroll }
	else
		scroll = {}
	end
	scroll.Section = self:_currentSection()
	local revealed: { [string]: boolean } = {}
	for _, def in SECTIONS do
		if def.Lower then
			revealed[def.Id] = not self._revealArmed or self._revealed[def.Id] ~= nil
		end
	end
	local plan = self._closePlan
	return {
		Design = ShopPage.Design,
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
		Gifts = gifts,
		Cards = cards,
		Sections = sections,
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
			Gift = gifts.Featured == true,
			Shine = self._featuredShine ~= nil,
		},
		Day = self._day,
		Restricted = self._restricted,
		Refresh = if self._rollRefresh ~= nil then self._rollRefresh.To else nil,
		Rolling = {
			Ends = self._rollEnds ~= nil and self._rollEnds.At ~= nil,
			Refresh = self._rollRefresh ~= nil and self._rollRefresh.At ~= nil,
		},
		Counters = counters,
		Coins = counters.Coins and counters.Coins.Text,
		Gems = counters.Gems and counters.Gems.Text,
		Toast = if toast ~= nil then Common.labelText(tp.Line1) else nil,
		ToastView = if toast ~= nil
			then {
				Line1 = Common.labelText(tp.Line1),
				Line2 = Common.labelText(tp.Line2),
				Action = if gui(tp.Action) ~= nil and tp.Action.Visible then Common.labelText(tp.ActionLabel) else nil,
				Icon = if tp.Icon ~= nil and tp.Icon:IsA("ImageLabel") then tp.Icon.Image else nil,
				Leaving = toast.LeaveAt ~= nil or t >= toast.At + toast.Hold,
				Alpha = if nodes.Toast ~= nil then nodes.Toast.Eff else nil,
			}
			else nil,
		Bubble = if self._bubble ~= nil then { Key = self._bubble.Key, Text = Common.labelText(self._bubbleLabel), Shown = gui(p.Bubble) ~= nil and p.Bubble.Visible } else nil,
		Pop = if pop ~= nil and pop.CloseAt == nil then pop.Kind else nil,
		PopView = popInfo,
		Scroll = scroll,
		Focus = self:_focusKey(),
		Ring = {
			Visible = gui(p.Ring) ~= nil and p.Ring.Visible,
			Alpha = animGet(self._ringA, t),
			Glyphs = (function(): { [string]: boolean }
				local out: { [string]: boolean } = {}
				for letter, glyph in self._ringGlyphs or {} do
					out[letter] = glyph.Visible
				end
				return out
			end)(),
		},
		Intro = {
			Playing = self._introAt ~= nil,
			Elapsed = if self._introAt ~= nil then t - self._introAt - T.Open.Start else nil,
			End = self._introEnd,
			NoWipe = self._noWipe,
			Lower = self._introLower,
		},
		Reveal = { Armed = self._revealArmed == true, Revealed = revealed, Mode = self:_revealMode() },
		Close = {
			Closing = self._phase == "Closing",
			Elapsed = if self._closeAt ~= nil then t - self._closeAt else nil,
			Total = if plan ~= nil then plan.Total else T.Close.Total,
			Folds = if plan ~= nil then #plan.Folds else nil,
		},
		Alphas = {
			Board = if nodes.Board ~= nil then nodes.Board.Eff else nil,
			Background = if nodes.Background ~= nil then nodes.Background.Eff else nil,
			Featured = if nodes.Featured ~= nil then nodes.Featured.Eff else nil,
		},
		BoardScale = if self._mv.Board ~= nil and self._mv.Board.Pose ~= nil then self._mv.Board.Pose.Scale else 1,
		PointPending = self._pointPending,
		Point = { Section = self._pointSection, At = self._pointAt },
		Spend = { At = self._spendAt },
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
-- Test hooks: the same functions a click, a focus move, a key or a pad press reach (the specs use them)
function Binder._activate(self: any, key: string)
	local rec = self._prices[key]
	if rec ~= nil then
		self:_activatePrice(rec, false)
	elseif key == "Back" then
		self:_activateBack()
	elseif key == "Coins" or key == "Gems" then
		self:_activatePlus(key, false)
	elseif string.sub(key, 1, 5) == "Gift:" then
		local g = self._gifts[string.sub(key, 6)]
		if g ~= nil then
			self:_activateGift(g, false)
		end
	end
end

function Binder._hover(self: any, key: string, on: boolean)
	if string.sub(key, 1, 5) == "Gift:" then
		local g = self._gifts[string.sub(key, 6)]
		if g ~= nil then
			g.Hot = on
		end
		return
	end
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

function Binder._key(self: any, code: Enum.KeyCode): boolean
	return self:_padKey(code)
end

function Binder._confirm(self: any, ok: boolean)
	self:_closeConfirm(ok)
end

function Binder._search(self: any, text: string)
	self:_onSearchText(text)
end

function Binder._hot(self: any, index: number?)
	local pop = self._pop
	if pop ~= nil then
		pop.Hot = index
	end
end

----------------------------------------------------------------------------------------------------------- Destroy
function Binder.Destroy(self: any)
	if self._destroyed then
		return
	end
	self:_bindPad(false)
	self:_closePopNow()
	self._destroyed = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, c in self._cards do
		for _, connection in c.Connections or {} do
			connection:Disconnect()
		end
	end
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
	local featured = self._prices.Featured
	if featured ~= nil and featured.Label ~= nil and featured.LabelRest ~= nil then
		featured.Label.Position = featured.LabelRest[1]
		featured.Label.Size = featured.LabelRest[2]
	end
	pcall(self._layout.Destroy, self._layout)
	for frame in self._clones do
		frame:Destroy()
	end
	table.clear(self._clones)
	for _, instance in self._runtime do
		instance:Destroy()
	end
	table.clear(self._runtime)
	for _, d in self.Gui:GetDescendants() do
		if d:GetAttribute(RUNTIME) == true and not d:IsA("UIScale") then
			d:Destroy()
		end
	end
	for _, sec in self._sections do
		for _, slot in sec.Slots do
			slot.Visible = true
		end
	end
end

return table.freeze(ShopPage)
