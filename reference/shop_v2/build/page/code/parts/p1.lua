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
