--!strict
--[[
	ShopLayout v2 — where every part of the Shop page sits on each device (Shop v2 build, session shop2-import,
	2026-11-11; reference/shop_v2/build/CONTRACT.md §4.4; reference/shop_v2/PLAN.md §6, M11, M13, D32, D35, D42, D43, E19).
	The user, 2026-11-11: "Build it" (the Shop v2 plan). v1 (the one-board 11-05 FinalShop) lives on unchanged as
	LobbyController.Screens.ShopFinal.ShopLayout (the rollback); this module started as its byte copy.

	The template (CONTRACT §3, Drafts.WeaponShopScreen_Page): Screen.Board is the 1920 x 1080 window (16:9) holding
	Page (a vertical ScrollingFrame) > Content (the 1920 x 2160 page: SplatsBehind, Featured, DailyDeals, CratesBoosts,
	GemPacks, CoinPacks; each card section holds Cards > Slot1..N, the binder clones Templates.Card / CardWide into them)
	and the fixed parts Left (BACK), Right (coins, gems), ScrollBar (Track, Thumb), FlyLayer, Pop, FocusRing.
	Background (fixed, D32) and Templates sit on Screen; the layout never touches them.

	Modes (ShopLayout.modeFor, pure; as v1):
	  Board    PC 16:9 and anything narrower: the window centred, scale = min(W / 1920, H / 1080); the page scrolls
	  Wide     wider than 16:9 (D13): the window centred; Left (BACK) pins to the left edge, Right (coins / gems) and the
	           ScrollBar to the right edge
	  Console  a TV (ten-foot): the window x0.92 inside the title-safe area, a B glyph right of BACK
	  Tablet   touch, >= 500 px tall: the D42 row x1.3 on an 800-tall canvas (k = 800 / H)
	  Phone    touch, < 500 px tall (D42 = the user's D12): one row that scrolls sideways, a 507-tall canvas (k = 507 / H)
	The B glyph also shows on BACK in the board modes while a gamepad drives the screen.

	Board modes (M13): the page scrolls vertically. Page.CanvasSize = (1, 0, 0, ceil(2160 x the window's scale)) — Offset,
	set on every Apply; the layout drives CanvasPosition itself (ScrollingEnabled off, so Roblox's own wheel never
	doubles a step). A mouse-wheel notch glides T.PageScroll.Wheel (180 design px, 0.18 s Cubic Out); notches that
	arrive during a glide add up (the next target = the last target + 180). Dragging the bar's thumb scrolls 1:1 with
	the pointer (the thumb follows the pointer; the page moves (2160 - 1080) / (938 - 469) px per thumb px). ScrollTo /
	ScrollBy / Follow glide T.PageScroll.Section (0.32 s Cubic Out) unless given a time (PointAt passes Point 0.52).
	The thumb follows the page (the 938 px track, the 469 px thumb = 1080 / 2160 of it). ScrollTo(section) puts that
	section's top HeadClear (56) design px under the window's top.

	Touch modes (D42): v1's row (E8 soft ends, Roblox's touch momentum, the thin bar under the row, M11 glides), now
	with all five sections in order — Featured, DAILY DEALS, CRATES & BOOSTS, GEM PACKS, COIN PACKS — at the preview's
	touchGeom (reference/shop_v2/preview/shopv2.js): phone Featured 392 x 366, cards 224.6 x 300 (the wide one
	480.2 x 300: the board card x k = 300 / 345.12), prices 58 px with a 58 px gift square beside them, names 19.5 px,
	sub lines 18.2 px (>= 14 pt), the Page hidden (its corner splats and bar are board-only). Cards keep the board card's
	art (uniform k); :Card(card) gives a card its touch layout inside (name, sub, price, gift, the item 26 px up) and
	Apply does it for every card in a slot; the board look comes back on the next board Apply, except where the binder
	changed a part since (the layout only undoes its own writes). The CanvasSize-is-relative-to-the-parent fix (v1,
	2026-11-05) is kept. Pop's children (GemConfirm, GiftPicker, Toast, Bubble) are scaled to fit the canvas.

	Section ids (everywhere): "Featured", "Deals" (DailyDeals), "Offers" (CratesBoosts), "GemPacks", "CoinPacks".

	API (CONTRACT §4.4; v1's plus the page scroll):
	  ShopLayout.modeFor(viewport, device?, insets?) -> Mode   ShopLayout.touchGeom(W, H, kind) -> table (pure)
	  ShopLayout.canvasK(mode, viewport) -> number?            ShopLayout.boardScale(mode, viewport) -> number
	  ShopLayout.new(screen, opts?) -> Layout   opts: { Device?, GetDevice?, TenFoot?, Viewport?, Insets?, Motion?,
	                                            OnTouchArea?, NoInput? (no wheel / bar-drag connections: specs) }
	  layout:Apply(mode?) -> Mode       layout:Mode()      layout:Px()      layout:Rest(part) -> (UDim2, UDim2)
	  layout:Box(part) -> Box?          design px on the board modes (the page unscrolled), canvas px on touch (the row
	                                    unscrolled)
	  layout:ScrollTo(target, time?) -> number   target: a number (design px on the board, canvas px on touch) |
	                                    "Top" | "Start" | "End" | a section id ("Packs" = "GemPacks") | a GuiObject
	                                    (scrolled just into view); returns the scroll it glides to
	  layout:ScrollBy(px, time?) -> number        from the current target (design px on the board, canvas px on touch)
	  layout:Follow(gui, time?) -> number         the board: scroll just enough that gui's row (its section's Cards, else
	                                    gui) is fully in view (T.PageScroll.Section); touch: as ScrollTo(gui)
	  layout:Wheel(notches) -> number   board modes: + = down; queued notches add up (the wheel input calls it)
	  layout:Drag(phase, y)             the bar's thumb: "Begin" | "Move" | "End", y = the pointer's GUI y
	  layout:SectionAt() -> id          the section whose top is nearest the window's top (+ HeadClear)
	  layout:InView(gui, margin?) -> boolean   any part of gui inside the window (shrunk by margin layout px)
	  layout:Adopt(card)                a card the binder cloned into a slot: its boxes are snapshot (Rest(part) then
	                                    returns the mode's rest for its parts) and it is laid out for the current mode
	  layout:Release(card)              before the binder destroys a card: its records go
	  layout:Card(card)                 lays one card out for the current mode (Adopt does it; Apply does every slot)
	  layout:Step(dt)                   the glides, the thumb, the soft ends and the touch bar
	  layout:SetDevice(device?)  layout:SetViewport(view?)  layout:TouchAreas()  layout:Inspect()  layout:Destroy()
	Every runtime part carries the attribute ShopLayoutPart = true and is not Archivable. It never writes a
	transparency (the binder's fades own them). FitLine labels it resizes get the new box as their "BaseSize" and
	UiScale.FitLine. It connects the wheel, the thumb drag and opts.OnTouchArea (none with opts.NoInput).
	Owner: Shop v2 build, session shop2-import (reference/shop_v2/build/import/CHANGES.md).
]]

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

export type Mode = "Board" | "Console" | "Wide" | "Tablet" | "Phone"
export type Insets = { Top: number?, Bottom: number?, Left: number?, Right: number?, TenFoot: boolean? }
export type Box = { x: number, y: number, w: number, h: number }

local ShopLayout = {}
ShopLayout.__index = ShopLayout

ShopLayout.DesignW = 1920
ShopLayout.DesignH = 1080
ShopLayout.PageH = 2160 -- the page (CONTRACT §3 PageHeight): two screens
ShopLayout.PhoneHeight = 500 -- GUI px: a touch screen shorter than this is a phone (PLAN §6; HudPolished, FinalSettings)
ShopLayout.PhoneCanvasH = 507 -- the phone canvas height (844 x 390 pt = 1097 x 507 px, the plan's phone)
ShopLayout.TabletCanvasH = 800 -- the tablet canvas height (an iPad's 1024 x 768 pt = 1067 x 800 px)
ShopLayout.ConsoleScale = 0.92 -- the board inside a TV's title-safe area
ShopLayout.WideAspect = 16 / 9 + 0.02 -- wider than this is Wide (the edge pins, D13)
ShopLayout.MinTextPt = 14 -- touch texts never smaller (18.2 px = 14 pt on the plan's phone)
ShopLayout.MinTouchPt = 44 -- touch buttons / touch areas never smaller
ShopLayout.EdgeLeft = 22 -- E8: the soft ends' widths in canvas px (the preview's mask)
ShopLayout.EdgeRight = 30
ShopLayout.GlyphColor = Color3.fromHex("d8344e") -- the preview's B glyph (console.mp4)
ShopLayout.HeadClear = 56 -- design px between the window's top and a section's top after ScrollTo(section)
ShopLayout.FollowBottom = 24 -- design px kept under a followed row
ShopLayout.WheelStep = 180 -- design px a wheel notch (T.PageScroll.Wheel.Step wins)
-- Roblox's top bar (v1, the lead's 11-04 audit): a layout whose content would reach under the bar fits below it instead
-- (the board's bottom edge stays; the touch canvas scales to the height left). ClearTopbar = false (or the gui
-- attribute ClearTopbar = false) keeps the plan's layouts as approved.
ShopLayout.Topbar = 58 -- GUI px: the bar at its tallest, when the engine can't say
ShopLayout.ClearTopbar = true
ShopLayout.Attribute = "ShopLayoutPart"
ShopLayout.Modes = table.freeze({ "Board", "Console", "Wide", "Tablet", "Phone" })
ShopLayout.Sections = table.freeze({ "Featured", "Deals", "Offers", "GemPacks", "CoinPacks" })

local DW, DH, PH = ShopLayout.DesignW, ShopLayout.DesignH, ShopLayout.PageH
local FREDOKA_K = 1.155 -- a FredokaOne line box is 1.155 x the Figma size tall (PLAN §3; the importer)
local MONTSERRAT_K = 1.219
local CARD_W, CARD_WW, CARD_H = 258.39, 552.4, 345.12 -- a card's plate box (design px): small, wide
local FACE_H = 336.88
local BTN_W, BTN_H = 163.2, 51.5 -- a card's price button (design px)
-- the card sections in page order: frame, id, slots, the last slot wide (the Best Value pack)
local SECTION_LIST = {
	{ Frame = "DailyDeals", Id = "Deals", Count = 3, Wide = false },
	{ Frame = "CratesBoosts", Id = "Offers", Count = 3, Wide = false },
	{ Frame = "GemPacks", Id = "GemPacks", Count = 5, Wide = true },
	{ Frame = "CoinPacks", Id = "CoinPacks", Count = 5, Wide = true },
}
local FRAME_OF: { [string]: string } = { Featured = "Featured", Packs = "GemPacks" }
for _, s in SECTION_LIST do
	FRAME_OF[s.Id] = s.Frame
end
local ROW_SECTIONS = { "Featured", "DailyDeals", "CratesBoosts", "GemPacks", "CoinPacks" } -- what scrolls on touch
-- the counters' and the -30 % sticker's board boxes (w, h): the touch spots scale each part's own board box by
-- touch / board, centred (the importer's boxes carry strokes and the gem's 15° turn)
local COUNTER = {
	Coins = { Icon = { 49.5, 49.5 }, Holder = { 192.4, 42.9 }, PlusBtn = { 34.7, 34.7 } },
	Gems = { Icon = { 61, 61 }, Holder = { 193.3, 43.1 }, PlusBtn = { 34.4, 34.4 } },
}
local COUNT_FS = 30 -- the coins / gems number's Figma size
local CLOCK = 19.76 -- the timer's clock
local DISC = { 80, 32 }
local POP = { GemConfirm = { 640, 560 }, GiftPicker = { 620, 660 }, Toast = { 760, 86 }, Bubble = { 300, 50 } }

local function requireQuiet(module: Instance?): any
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	return if ok then result else nil
end

-- Client.UI.UiScale (its FitLine text fitter) and the sibling ShopMotion (T.PageScroll, T.Scroll, ease); both optional
local UiScale: any = nil
do
	local node: Instance? = script
	while node ~= nil and node.Name ~= "Client" do
		node = node.Parent
	end
	local ui = if node ~= nil then node:FindFirstChild("UI") else nil
	UiScale = requireQuiet(if ui ~= nil then ui:FindFirstChild("UiScale") else nil)
end
local DefaultMotion: any = requireQuiet(if script.Parent ~= nil then script.Parent:FindFirstChild("ShopMotion") else nil)

------------------------------------------------------------------------------------------------------- geometry helpers
local function box(x: number, y: number, w: number, h: number): Box
	return { x = x, y = y, w = w, h = h }
end

local function arr(t: { number }): Box
	return { x = t[1], y = t[2], w = t[3], h = t[4] }
end

local function centred(cx: number, cy: number, w: number, h: number): Box
	return { x = cx - w / 2, y = cy - h / 2, w = w, h = h }
end

local function moved(b: Box, dx: number, dy: number): Box
	return { x = b.x + dx, y = b.y + dy, w = b.w, h = b.h }
end

local function union(list: { Box }): Box
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for _, b in list do
		x0 = math.min(x0, b.x)
		y0 = math.min(y0, b.y)
		x1 = math.max(x1, b.x + b.w)
		y1 = math.max(y1, b.y + b.h)
	end
	if x0 > x1 or y0 > y1 then
		return box(0, 0, 1, 1)
	end
	return box(x0, y0, x1 - x0, y1 - y0)
end

-- the box a Position / Size draws in a parent of pw x ph (AnchorPoint honoured)
local function boxOf(position: UDim2, size: UDim2, anchor: Vector2, pw: number, ph: number): Box
	local w = size.X.Scale * pw + size.X.Offset
	local h = size.Y.Scale * ph + size.Y.Offset
	return box(position.X.Scale * pw + position.X.Offset - anchor.X * w, position.Y.Scale * ph + position.Y.Offset - anchor.Y * h, w, h)
end
ShopLayout.boxOf = boxOf

-- the Position / Size (scale units) that draw box b in a parent of pw x ph
local function udims(anchor: Vector2, b: Box, pw: number, ph: number): (UDim2, UDim2)
	local sw = if pw ~= 0 then pw else 1
	local sh = if ph ~= 0 then ph else 1
	return UDim2.fromScale((b.x + anchor.X * b.w) / sw, (b.y + anchor.Y * b.h) / sh), UDim2.fromScale(b.w / sw, b.h / sh)
end

local function fontFactor(label: TextLabel): number
	local ok, family = pcall(function(): string
		return string.lower(label.FontFace.Family)
	end)
	if ok and string.find(family, "montserrat", 1, true) ~= nil then
		return MONTSERRAT_K
	end
	return FREDOKA_K
end

local function mark(inst: Instance)
	inst.Archivable = false
	inst:SetAttribute(ShopLayout.Attribute, true)
end

local function frame(name: string, parent: Instance?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	mark(f)
	f.Parent = parent
	return f
end

local function corner(parent: Instance)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	mark(c)
	c.Parent = parent
end

-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) an instance's class never changes: Box / InView ask the engine
-- IsA("GuiObject") once per part (the binder calls InView every frame while GEM / COIN PACKS wait for M14)
local guiClass: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function isGuiObject(object: Instance): boolean
	local known = guiClass[object]
	if known == nil then
		known = object:IsA("GuiObject")
		guiClass[object] = known
	end
	return known
end

-- a part that draws something: text, a picture or a fill
local function draws(g: Instance): boolean
	if not g:IsA("GuiObject") then
		return false
	end
	local o = g :: any
	if g:IsA("TextLabel") or g:IsA("TextButton") or g:IsA("TextBox") then
		return (o.Text ~= "" and o.TextTransparency < 1) or o.BackgroundTransparency < 1
	elseif g:IsA("ImageLabel") or g:IsA("ImageButton") then
		return (o.Image ~= "" and o.ImageTransparency < 1) or o.BackgroundTransparency < 1
	end
	return o.BackgroundTransparency < 1
end
ShopLayout.draws = draws

-- decoration that may run under the top bar by design: the green ink splats, the price splats, LayoutDecor, the soft ends
function ShopLayout.isDecor(part: Instance): boolean
	local node: Instance? = part
	while node ~= nil and not node:IsA("LayerCollector") do
		local name = node.Name
		if node:GetAttribute("LayoutDecor") == true or name == "SplatsBehind" or name == "SplatOnBorder" or name == "EdgeLeft" or name == "EdgeRight" then
			return true
		end
		if name == "Splat" and node.Parent ~= nil and node.Parent.Name == "BuyBtn" then
			return true
		end
		node = node.Parent
	end
	return false
end

-- a "+" that is a see-through hit area with its picture in an Art child (the import's) can grow itself to 44 pt
local function growsItself(plus: Instance?): boolean
	if plus == nil or not plus:IsA("ImageButton") then
		return false
	end
	local art = plus:FindFirstChild("Art")
	return art ~= nil and art:IsA("GuiObject") and (plus.Image == "" or plus.ImageTransparency >= 1)
end

------------------------------------------------------------------------------------------------------- pure rules
local DEVICES: { [string]: string } = {
	MouseKeyboard = "MouseKeyboard", KeyboardMouse = "MouseKeyboard", Keyboard = "MouseKeyboard", Mouse = "MouseKeyboard",
	PC = "MouseKeyboard", Desktop = "MouseKeyboard",
	Gamepad = "Gamepad", Pad = "Gamepad", Controller = "Gamepad",
	Touch = "Touch", Phone = "Touch", Tablet = "Touch", Mobile = "Touch",
	Console = "Console", TV = "Console", TenFoot = "Console",
}

-- "MouseKeyboard" | "Gamepad" | "Touch" | "Console" (a gamepad on a ten-foot screen) for any of the game's names
function ShopLayout.device(device: any): string
	return (if type(device) == "string" then DEVICES[device] else nil) or "MouseKeyboard"
end

-- The device rule (PLAN §6): touch -> Phone (< 500 px tall) / Tablet; a TV -> Console; wider than 16:9 -> Wide.
function ShopLayout.modeFor(viewport: Vector2, device: string?, insets: Insets?): Mode
	local kind = ShopLayout.device(device)
	if kind == "Touch" then
		local h = viewport.Y
		return if h > 0 and h < ShopLayout.PhoneHeight then "Phone" else "Tablet"
	end
	if kind == "Console" or (insets ~= nil and insets.TenFoot == true) then
		return "Console"
	end
	local aspect = if viewport.Y > 0 then viewport.X / viewport.Y else 16 / 9
	return if aspect > ShopLayout.WideAspect then "Wide" else "Board"
end

-- canvas px per GUI px on the touch modes (nil on the board modes)
function ShopLayout.canvasK(mode: string, viewport: Vector2): number?
	if mode == "Phone" then
		return ShopLayout.PhoneCanvasH / math.max(viewport.Y, 1)
	elseif mode == "Tablet" then
		return ShopLayout.TabletCanvasH / math.max(viewport.Y, 1)
	end
	return nil
end

-- GUI px per design px on the board modes (the window fits the screen; x0.92 on a TV)
function ShopLayout.boardScale(mode: string, viewport: Vector2): number
	local s = math.min(viewport.X / DW, viewport.Y / DH)
	return if mode == "Console" then s * ShopLayout.ConsoleScale else s
end

--[[
	The v2 preview's touchGeom (reference/shop_v2/preview/shopv2.js lines 119-155), number for number: a W x H canvas,
	kind "Phone" (u = 1) or "Tablet" (u = 1.3). Boxes are { x, y, w, h } canvas px; text boxes add the size as [5].
	ft = the Featured card's parts relative to its box; card = a card's touch layout in BOARD units inside the card
	(the card is the board card scaled by k = 300u / 345.12); heads / slots are canvas px, the row unscrolled.
]]
function ShopLayout.touchGeom(W: number, H: number, kind: string): any
	local ph = kind == "Phone" or kind == "phone"
	local u = if ph then 1 else 1.3
	local y0 = if ph then 62 else 118
	local function X(v: number): number
		return v * u
	end
	local function Y(v: number): number
		return y0 + (v - 62) * u
	end
	local fw, fh, ch = 392 * u, 366 * u, 300 * u
	local k = ch / CARD_H
	local gap, sgap = 12 * u, 30 * u
	local fx0, cardsTop = X(14), Y(104)
	local x = fx0 + fw + sgap
	local heads: { [string]: { number } } = {}
	local slots: { [string]: { { number } } } = {}
	for _, s in SECTION_LIST do
		local x0 = x
		local list = {}
		for i = 1, s.Count do
			local w = (if s.Wide and i == s.Count then CARD_WW else CARD_W) * k
			table.insert(list, { x, cardsTop, w, ch })
			x += w + gap
		end
		slots[s.Id] = list
		heads[s.Id] = { x0, Y(62), 236 * u, 32 * u, 18.2 * u }
		x += sgap - gap
	end
	local contentW = x + 14 * u
	local cs = (if ph then 36 else 44) / 43
	local curH = if ph then 36 else 44
	local gemR = W - 10 * u
	local gemL = gemR - 180 * cs
	local coinR = gemL - 30 * u
	local coinL = coinR - 236 * cs
	local cy0 = if ph then 8 else 12
	return {
		board = false,
		kind = if ph then "Phone" else "Tablet",
		u = u,
		k = k,
		W = W,
		H = H,
		contentW = contentW,
		maxScroll = math.max(0, contentW - W),
		stripY = { Y(52), Y(418) },
		heads = heads,
		slots = slots,
		refresh = { heads.Deals[1] + 3 * 224.6 * u - 236 * u, Y(62), 236 * u, 32 * u, 18.2 * u },
		ft = {
			box = { fx0, Y(62), fw, fh },
			fk = fw / 871.7,
			tag = { 12 * u, 16 * u, 132 * u, 30 * u, 18.2 * u },
			name = { 14 * u, 52 * u, 240 * u, 40 * u, 34 * u },
			sub = { 14 * u, 94 * u, 240 * u, 22 * u, 18.2 * u },
			rarity = { 12 * u, 122 * u, 132 * u, 30 * u, 18.2 * u },
			incl = { 14 * u, 158 * u, 128 * u, 70 * u, 18.2 * u },
			timer = { pill = { 12 * u, 318 * u, 168 * u, 38 * u }, clock = { 24 * u, 328 * u, 18 * u }, lab = { 48 * u, 318 * u, 130 * u, 38 * u, 18.2 * u } },
			buy = { box = { 190 * u, 296 * u, 132 * u, 58 * u }, fs = 27 * u },
			gift = { 328 * u, 296 * u, 58 * u },
			oldTag = { c = { 330 * u, 282 * u }, k = 0.9 * u, fs = 18.6 * u },
			disc = { box = { 160 * u, 280 * u, 70 * u, 28 * u }, fs = 18.2 * u },
		},
		card = {
			itemDy = -26,
			name = { 3.8, 190, 250.7, 28 },
			sub = { 3.8, 219, 250.7, 25 },
			nameFs = 19.5 / k,
			subFs = 18.2 / k,
			buy = { box = { 6.4, 252, 172, 66.7 }, fs = 26 * u / k },
			gift = { 185.4, 252, 66.7 },
			wide = { name = { 293.8, 140, 260, 41 }, sub = { 323.8, 186, 200, 27 }, nameFs = 34, subFs = 22, buy = { 301, 252 }, gift = { 480, 252 } },
		},
		pk = math.min(W / DW, H / DH) * (if ph then 1.55 else 1.15), -- the pop-ups' scale (the preview's openPop)
		cur = {
			cs = cs,
			coin = {
				hold = { coinL + 24 * cs, cy0, 212 * cs, curH },
				plus = { coinR - 40 * cs, cy0 + 4 * cs, 35 * cs, 35 * cs },
				num = { coinL + 50 * cs, cy0, 236 * cs - 96 * cs, curH, 26 * cs },
				icon = { coinL, cy0 - 2 * cs, 50 * cs, 50 * cs },
			},
			gem = {
				hold = { gemL + 26 * cs, cy0, 154 * cs, curH },
				plus = { gemR - 40 * cs, cy0 + 4 * cs, 35 * cs, 35 * cs },
				num = { gemL + 50 * cs, cy0, 180 * cs - 96 * cs, curH, 26 * cs },
				icon = { gemL - 12 * cs, cy0 - 10 * cs, 61 * cs, 61 * cs },
			},
		},
		back = { box = { X(14), H - 70 * u, 176 * u, 58 * u }, fs = 27.7 * u },
	}
end

------------------------------------------------------------------------------------------------------- the layout object
-- every part a mode moves, by its path: board parts under the Board, the page's under Page.Content (CONTRACT §3)
local BOARD_PATHS: { string } = { "Page", "Page.Content", "Left", "Left.BackBtn", "Left.BackBtn.Label", "Right", "ScrollBar",
	"ScrollBar.Track", "ScrollBar.Thumb", "FlyLayer", "Pop", "Pop.GemConfirm", "Pop.GiftPicker", "Pop.Toast", "Pop.Bubble", "FocusRing" }
for _, which in { "Coins", "Gems" } do
	for _, sub in { "", ".Icon", ".Holder", ".Count", ".PlusBtn", ".Gain" } do
		table.insert(BOARD_PATHS, "Right." .. which .. sub)
	end
end
local CONTENT_PATHS: { string } = { "SplatsBehind", "Featured", "Featured.FeaturedTag", "Featured.FeaturedTag.Label",
	"Featured.Title", "Featured.Subtitle", "Featured.RarityTag", "Featured.RarityTag.Label", "Featured.Includes",
	"Featured.Timer", "Featured.Timer.Pill", "Featured.Timer.Clock", "Featured.Timer.Label", "Featured.Price",
	"Featured.Price.BuyBtn", "Featured.Price.BuyBtn.Splat", "Featured.Price.BuyBtn.Label", "Featured.Price.OldPrice",
	"Featured.Price.Discount", "Featured.Price.Discount.Label", "Featured.GiftBtn", "DailyDeals.Refresh" }
for _, s in SECTION_LIST do
	for _, sub in { "", ".Header", ".Header.Label", ".Cards" } do
		table.insert(CONTENT_PATHS, s.Frame .. sub)
	end
	for i = 1, s.Count do
		table.insert(CONTENT_PATHS, s.Frame .. ".Cards.Slot" .. i)
	end
end
local PATHS: { string } = {}
for _, p in BOARD_PATHS do
	table.insert(PATHS, p)
end
for _, p in CONTENT_PATHS do
	table.insert(PATHS, p)
end
ShopLayout.Paths = table.freeze(PATHS)

type Rec = {
	Parent: Instance?,
	Position: UDim2,
	Size: UDim2,
	AnchorPoint: Vector2,
	ZIndex: number,
	Visible: boolean,
	BaseSize: UDim2?,
	FitLine: boolean,
}

local function backgroundColor(screen: Instance, motion: any): Color3
	local bg = screen:FindFirstChild("Background")
	if bg ~= nil and bg:IsA("GuiObject") and bg.BackgroundTransparency < 0.5 then
		return bg.BackgroundColor3
	end
	local c = if type(motion) == "table" and type(motion.C) == "table" then motion.C.Purple else nil
	return if typeof(c) == "Color3" then c else Color3.fromHex("c05cff")
end

local function cubicOut(a: number): number
	local q = 1 - math.clamp(a, 0, 1)
	return 1 - q * q * q
end

local function spec(motion: any, group: string, name: string?): any
	local T = if type(motion) == "table" then motion.T else nil
	local g = if type(T) == "table" then T[group] else nil
	if name == nil then
		return if type(g) == "table" then g else nil
	end
	return if type(g) == "table" and type(g[name]) == "table" then g[name] else nil
end

function ShopLayout.new(screen: GuiObject, opts: { [string]: any }?): any
	assert(typeof(screen) == "Instance" and screen:IsA("GuiObject"), "ShopLayout.new: screen must be the template's Screen frame")
	local board = screen:FindFirstChild("Board")
	assert(board ~= nil and board:IsA("GuiObject"), "ShopLayout.new: Screen.Board is missing")
	local page = board:FindFirstChild("Page")
	assert(page ~= nil and page:IsA("ScrollingFrame"), "ShopLayout.new: Screen.Board.Page (ScrollingFrame) is missing")
	local o = opts or {}
	local self = setmetatable({}, ShopLayout) :: any
	self.Screen = screen
	self.Board = board
	self.Page = page
	self.Content = page:FindFirstChild("Content")
	self.Gui = screen:FindFirstAncestorWhichIsA("LayerCollector")
	self._opts = o
	self._motion = o.Motion or DefaultMotion
	self._forcedDevice = nil
	self._viewOverride = if typeof(o.Viewport) == "Vector2" then o.Viewport else nil
	self._mode = "Board"
	self._deviceKind = "MouseKeyboard"
	self._view = Vector2.new(DW, DH)
	self._px = 1
	self._k = nil
	self._G = nil
	self._W, self._H = DW, DH
	self._strip = box(0, 0, DW, DH)
	self._CW = DW
	self._t = 0
	self._scroll = 0 -- touch: the row's scroll, canvas px
	self._written = nil
	self._glide = nil
	self._sy = 0 -- board: the page's scroll, design px
	self._gy = nil -- board: the page glide { From, To, T0, Time, Spec }
	self._maxY = PH - DH
	self._drag = nil
	self._applied = 0
	self._destroyed = false
	self._auth = {} :: { [Instance]: Rec } -- the template's own boxes (taken once, here)
	self._design = {} :: { [Instance]: Box } -- each part's authored box in its parent, design px
	self._rest = {} :: { [Instance]: { UDim2 } } -- the current mode's rest of every part it placed
	self._touched = {} :: { [Instance]: boolean } -- parts written since the last restore
	self._hidden = {} :: { [Instance]: boolean } -- parts hidden by the current mode (their Visible comes back)
	self._cardRec = setmetatable({}, { __mode = "k" }) :: any -- card parts: the binder's box and the layout's last write
	self._cardAuth = setmetatable({}, { __mode = "k" }) :: any -- adopted cards' parts: their boxes when adopted
	self._cards = setmetatable({}, { __mode = "k" }) :: any -- adopted cards
	self._p = {} :: { [string]: GuiObject } -- the named parts (PATHS), resolved once
	self._texts = {}
	self._buttons = {}
	self._missing = {}
	self._areas = {} :: { [GuiButton]: GuiButton }
	self._connections = {} :: { RBXScriptConnection }
	self._edgeA = { -1, -1 }
	self._page0 = { CanvasSize = page.CanvasSize, ScrollingEnabled = page.ScrollingEnabled, CanvasPosition = page.CanvasPosition }
	self:_snapshot()
	self:_build()
	if o.NoInput ~= true then
		self:_connectInput()
	end
	return self
end

-- the template's authored layout (once): every GuiObject's parent / box / ZIndex / Visible, FitLine BaseSize, the 16:9
-- lock; Templates and the binder's card clones are not the layout's (cards are handled by :Card)
function ShopLayout._snapshot(self: any)
	local templates = self.Screen:FindFirstChild("Templates")
	for _, d in self.Screen:GetDescendants() do
		if d:IsA("GuiObject") and d:GetAttribute(ShopLayout.Attribute) ~= true and not (templates ~= nil and d:IsDescendantOf(templates)) and d ~= templates then
			local base = d:GetAttribute("BaseSize")
			local fit = d:IsA("TextLabel") and (d:GetAttribute("FitLine") == true or typeof(base) == "UDim2")
			self._auth[d] = {
				Parent = d.Parent,
				Position = d.Position,
				Size = if fit and typeof(base) == "UDim2" then base else d.Size,
				AnchorPoint = d.AnchorPoint,
				ZIndex = d.ZIndex,
				Visible = d.Visible,
				BaseSize = if typeof(base) == "UDim2" then base else nil,
				FitLine = fit,
			}
		end
	end
	self._auth[self.Board] = self._auth[self.Board] or {
		Parent = self.Board.Parent,
		Position = self.Board.Position,
		Size = self.Board.Size,
		AnchorPoint = self.Board.AnchorPoint,
		ZIndex = self.Board.ZIndex,
		Visible = self.Board.Visible,
		BaseSize = nil,
		FitLine = false,
	}
	self._aspect = self.Board:FindFirstChildOfClass("UIAspectRatioConstraint")
	-- each part's box in its parent (design px; the page's children in the 1920 x 2160 canvas); and the board's content
	-- top at rest: the topmost part that draws, shows and must stay clear of Roblox's top bar (not the coins / gems, decor)
	local right = self.Board:FindFirstChild("Right")
	local top = math.huge
	local function walk(node: Instance, ay: number, pw: number, ph: number, counted: boolean)
		for _, child in node:GetChildren() do
			local rec = self._auth[child]
			if rec ~= nil then
				local b = boxOf(rec.Position, rec.Size, rec.AnchorPoint, pw, ph)
				self._design[child] = b
				local keep = counted and child ~= right and rec.Visible and not ShopLayout.isDecor(child)
				if keep and draws(child) then
					top = math.min(top, ay + b.y)
				end
				if child:IsA("ScrollingFrame") then
					walk(child, ay + b.y, DW, PH, keep) -- the page's canvas (CONTRACT §3: 1920 x 2160)
				else
					walk(child, ay + b.y, b.w, b.h, keep)
				end
			end
		end
	end
	walk(self.Board, 0, DW, DH, true)
	self._contentTop = if top < math.huge then top else 0
	local function resolve(root: Instance?, path: string)
		local node: Instance? = root
		for name in string.gmatch(path, "[^%.]+") do
			node = if node ~= nil then node:FindFirstChild(name) else nil
		end
		if node ~= nil and node:IsA("GuiObject") then
			self._p[path] = node
		end
	end
	for _, path in BOARD_PATHS do
		resolve(self.Board, path)
	end
	for _, path in CONTENT_PATHS do
		resolve(self.Content, path)
	end
end

-- the parts the template doesn't have: the Row, the soft ends, the row's bar, the B glyph, the "+" touch areas
function ShopLayout._build(self: any)
	local board = self.Board
	local z = self.Page.ZIndex
	local row = Instance.new("ScrollingFrame")
	row.Name = "Row"
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Position = UDim2.fromScale(0.5, 0.5)
	row.Size = UDim2.fromScale(1, 1)
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.ScrollBarThickness = 0
	row.ScrollingDirection = Enum.ScrollingDirection.X
	row.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
	row.AutomaticCanvasSize = Enum.AutomaticSize.None
	row.CanvasSize = UDim2.fromScale(1, 1)
	row.Selectable = false
	row.ZIndex = z
	row.Visible = false
	mark(row)
	row.Parent = board
	self._row = row
	self._rowZ = z

	-- E8 soft ends: the background colour, faded in by a UIGradient where the row hides cards
	local color = backgroundColor(self.Screen, self._motion)
	local function edge(name: string): Frame
		local f = frame(name, board)
		f.BackgroundTransparency = 0
		f.BackgroundColor3 = color
		f.ZIndex = z + 1
		f.Visible = false
		local g = Instance.new("UIGradient")
		g.Name = "Fade"
		g.Transparency = NumberSequence.new(1)
		mark(g)
		g.Parent = f
		return f
	end
	self._edgeL = edge("EdgeLeft")
	self._edgeR = edge("EdgeRight")

	-- the thin bar under the row (white 50 % x 0.8, the preview's): "RowBar" (the page's own bar is "ScrollBar")
	local bar = frame("RowBar", board)
	bar.BackgroundColor3 = Color3.new(1, 1, 1)
	bar.BackgroundTransparency = 0.6
	bar.ZIndex = z + 1
	bar.Visible = false
	corner(bar)
	self._bar = bar

	-- the B glyph right of BACK (console.mp4: 44 px, 14 px right of BACK, 20 px down; #d8344e; a 3 px drop)
	local left = self._p.Left
	if left ~= nil then
		local back = self._p["Left.BackBtn"]
		local gz = (if back ~= nil then back.ZIndex else left.ZIndex) + 1
		local g = frame("Glyph", left)
		g.ZIndex = gz
		g.Visible = false
		local shadow = frame("Shadow", g)
		shadow.BackgroundTransparency = 0.55
		shadow.BackgroundColor3 = Color3.new(0, 0, 0)
		shadow.Position = UDim2.fromScale(0.5, 0.5 + 3 / 44)
		shadow.ZIndex = gz
		corner(shadow)
		local face = frame("Face", g)
		face.BackgroundTransparency = 0
		face.BackgroundColor3 = ShopLayout.GlyphColor
		face.ZIndex = gz + 1
		corner(face)
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(0.8, 0.56)
		label.BackgroundTransparency = 1
		label.Text = "B"
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextScaled = true
		label.Font = Enum.Font.FredokaOne
		pcall(function()
			label.FontFace = Font.fromName("BuilderSans", Enum.FontWeight.ExtraBold)
		end)
		label.ZIndex = gz + 2
		mark(label)
		label.Parent = face
		self._glyph = g
	end

	-- a "+" that draws its own picture gets an invisible 44 pt touch area (touch only), as v1
	for _, which in { "Coins", "Gems" } do
		local plus = self._p["Right." .. which .. ".PlusBtn"]
		if plus ~= nil and plus.Parent ~= nil and plus:IsA("GuiButton") and not growsItself(plus) then
			local area = Instance.new("TextButton")
			area.Name = "TouchArea"
			area.AnchorPoint = Vector2.new(0.5, 0.5)
			area.Position = plus.Position
			area.Size = plus.Size
			area.BackgroundTransparency = 1
			area.BorderSizePixel = 0
			area.Text = ""
			area.AutoButtonColor = false
			area.Selectable = false
			area.ZIndex = plus.ZIndex
			area.Visible = false
			mark(area)
			area:SetAttribute("For", which)
			area.Parent = plus.Parent
			self._areas[area] = plus
			local callback = self._opts.OnTouchArea
			if type(callback) == "function" then
				table.insert(self._connections, area.Activated:Connect(function()
					callback(plus, which)
				end))
			end
		end
	end
end

-- the mouse wheel and the bar's thumb (board modes); nothing else is connected
function ShopLayout._connectInput(self: any)
	local thumb = self._p["ScrollBar.Thumb"]
	if thumb ~= nil then
		table.insert(self._connections, thumb.InputBegan:Connect(function(input: InputObject)
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				self:Drag("Begin", input.Position.Y)
			end
		end))
	end
	table.insert(self._connections, UserInputService.InputChanged:Connect(function(input: InputObject)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseWheel then
			if self:_wheelOk() then
				self:Wheel(if input.Position.Z > 0 then -1 elseif input.Position.Z < 0 then 1 else 0)
			end
		elseif self._drag ~= nil and (t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch) then
			self:Drag("Move", input.Position.Y)
		end
	end))
	table.insert(self._connections, UserInputService.InputEnded:Connect(function(input: InputObject)
		local t = input.UserInputType
		if self._drag ~= nil and (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch) then
			self:Drag("End")
		end
	end))
end

-- the wheel scrolls the page only while the shop is up, on a board mode, with no pop-up open and no text box typing
function ShopLayout._wheelOk(self: any): boolean
	if self._destroyed or self._G ~= nil then
		return false
	end
	local gui = self.Gui
	if gui ~= nil and gui:IsA("ScreenGui") and not gui.Enabled then
		return false
	end
	if not self.Screen.Visible or not self.Board.Visible then
		return false
	end
	local pop = self._p.Pop
	if pop ~= nil and pop.Visible then
		return false
	end
	-- (2026-11-12, audit client_ui_lobby#38) not under Roblox's purchase prompt (the binder's WheelBlocked option)
	local blocked = self._opts.WheelBlocked
	if type(blocked) == "function" and blocked() == true then
		return false
	end
	local ok, focused = pcall(function(): TextBox?
		return UserInputService:GetFocusedTextBox()
	end)
	return not (ok and focused ~= nil)
end

------------------------------------------------------------------------------------------------------- state readers
function ShopLayout._tenFoot(self: any): boolean
	if self._opts.TenFoot ~= nil then
		return self._opts.TenFoot == true
	end
	local ok, tv = pcall(function(): boolean
		return GuiService:IsTenFootInterface()
	end)
	return ok and tv == true
end

function ShopLayout._insets(self: any): Insets
	local out: { [string]: any } = {}
	local given = self._opts.Insets
	if type(given) == "table" then
		for k, v in given do
			out[k] = v
		end
	end
	if out.TenFoot == nil then
		out.TenFoot = self:_tenFoot()
	end
	return out :: any
end

function ShopLayout._deviceNow(self: any): string
	if self._forcedDevice ~= nil then
		return self._forcedDevice
	end
	local get = self._opts.GetDevice
	if type(get) == "function" then
		local ok, device = pcall(get)
		if ok and type(device) == "string" then
			return ShopLayout.device(device)
		end
	end
	if self._opts.Device ~= nil then
		return ShopLayout.device(self._opts.Device)
	end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "Touch"
	end
	return "MouseKeyboard"
end

-- the band Roblox's top bar keeps, GUI px from the screen's top (0 when ClearTopbar is off)
function ShopLayout._topband(self: any): number
	local on = ShopLayout.ClearTopbar
	local attr = if self.Gui ~= nil then self.Gui:GetAttribute("ClearTopbar") else nil
	if type(attr) == "boolean" then
		on = attr
	end
	if not on then
		return 0
	end
	local given = self._opts.Insets
	if type(given) == "table" and type(given.Top) == "number" then
		return if given.Top > 0 then given.Top + 1 else 0
	end
	local ok, inset = pcall(function(): Vector2
		return (GuiService:GetGuiInset())
	end)
	local bar = if ok and typeof(inset) == "Vector2" and inset.Y > 0 then inset.Y else ShopLayout.Topbar
	return bar + 1 -- 1 px clear of it
end

-- the size the layout fills, GUI px: a preview override, else the Screen's own, the ScreenGui's, the camera's
function ShopLayout._viewport(self: any): Vector2
	local view = self._viewOverride
	if typeof(view) == "Vector2" and view.X > 1 and view.Y > 1 then
		return view
	end
	local own = self.Screen.AbsoluteSize
	if own.X > 1 and own.Y > 1 then
		return own
	end
	local gui = self.Gui
	if gui ~= nil and gui:IsA("GuiBase2d") then
		local size = (gui :: GuiBase2d).AbsoluteSize
		if size.X > 1 and size.Y > 1 then
			return size
		end
	end
	local camera = Workspace.CurrentCamera
	if camera ~= nil and camera.ViewportSize.X > 1 and camera.ViewportSize.Y > 1 then
		return camera.ViewportSize
	end
	return Vector2.new(DW, DH)
end

------------------------------------------------------------------------------------------------------- writers
function ShopLayout._set(self: any, part: GuiObject, position: UDim2, size: UDim2)
	part.Position = position
	part.Size = size
	self._rest[part] = { position, size }
	self._touched[part] = true
end

function ShopLayout._hide(self: any, part: GuiObject?)
	if part ~= nil and part.Visible then
		part.Visible = false
		self._hidden[part] = true
	end
end

-- a FitLine label's box is its BaseSize: UiScreens' UiScale watch re-fits from it on every resize / show
function ShopLayout._fit(self: any, label: Instance, size: UDim2)
	if not label:IsA("TextLabel") then
		return
	end
	label:SetAttribute("BaseSize", size)
	if UiScale ~= nil and type(UiScale.FitLine) == "function" then
		pcall(UiScale.FitLine, label)
	end
end

function ShopLayout._miss(self: any, path: string)
	if table.find(self._missing, path) == nil then
		table.insert(self._missing, path)
	end
end

-- a part inside a card (the binder's clone): remember the box the binder (or the template) gave it the first time the
-- layout writes it, or again whenever it holds something else than the layout's last write (the binder changed it)
function ShopLayout._cardWrite(self: any, part: GuiObject?, position: UDim2, size: UDim2)
	if part == nil then
		return
	end
	local rec = self._cardRec[part]
	local auth = self._cardAuth[part]
	local base = part:GetAttribute("BaseSize")
	if auth ~= nil then
		rec = rec or {}
		rec.BP, rec.BS, rec.BB = auth.Position, auth.Size, auth.BaseSize
		self._cardRec[part] = rec
	elseif rec == nil or part.Position ~= rec.WP or part.Size ~= rec.WS then
		rec = { BP = part.Position, BS = part.Size, BB = if typeof(base) == "UDim2" then base else nil }
		self._cardRec[part] = rec
	end
	part.Position, part.Size = position, size
	rec.WP, rec.WS = position, size
	self._rest[part] = { position, size }
	if part:IsA("TextLabel") and part:GetAttribute("FitLine") == true then
		self:_fit(part, size)
	end
end

-- the base box of a card part (the binder's / the template's), whether or not the layout moved it since
function ShopLayout._cardBase(self: any, part: GuiObject): (UDim2, UDim2)
	local auth = self._cardAuth[part]
	if auth ~= nil then
		return auth.Position, auth.Size
	end
	local rec = self._cardRec[part]
	if rec ~= nil and part.Position == rec.WP and part.Size == rec.WS then
		return rec.BP, rec.BS
	end
	return part.Position, part.Size
end

-- the cards' parts back to the binder's boxes (only where they still hold the layout's last write)
function ShopLayout._cardRestore(self: any)
	for part, rec in self._cardRec do
		if part.Parent ~= nil and part.Position == rec.WP and part.Size == rec.WS then
			part.Position, part.Size = rec.BP, rec.BS
			if part:IsA("TextLabel") and part:GetAttribute("FitLine") == true then
				self:_fit(part, rec.BB or rec.BS)
			end
		end
	end
	table.clear(self._cardRec)
end

-- every part back to the template's own parent / box / ZIndex / Visible; the 16:9 lock back; the runtime parts hidden
function ShopLayout._restore(self: any)
	-- parents first (the sections come back out of the row), then the boxes
	for part in self._touched do
		local rec: Rec? = self._auth[part]
		if rec ~= nil and rec.Parent ~= nil and part.Parent ~= nil and part.Parent ~= rec.Parent then
			part.Parent = rec.Parent
		end
	end
	for part in self._touched do
		local rec: Rec? = self._auth[part]
		if rec ~= nil and part.Parent ~= nil then
			part.Position = rec.Position
			part.Size = rec.Size
			part.ZIndex = rec.ZIndex
			if rec.FitLine then
				self:_fit(part, rec.BaseSize or rec.Size)
			end
		end
	end
	for part in self._hidden do
		local rec: Rec? = self._auth[part]
		if part.Parent ~= nil then
			part.Visible = if rec ~= nil then rec.Visible else true
		end
	end
	table.clear(self._hidden)
	table.clear(self._touched)
	table.clear(self._rest)
	self:_cardRestore()
	if self._aspect ~= nil and self._aspect.Parent ~= self.Board then
		self._aspect.Parent = self.Board
	end
	self._row.Visible = false
	self._edgeL.Visible = false
	self._edgeR.Visible = false
	self._bar.Visible = false
	for area in self._areas do
		area.Visible = false
	end
	if self._glyph ~= nil then
		self._glyph.Visible = false
	end
end

------------------------------------------------------------------------------------------------------- Apply
function ShopLayout.Apply(self: any, forced: string?): string
	if self._destroyed then
		return self._mode
	end
	local view = self:_viewport()
	local device = self:_deviceNow()
	local mode: string? = if forced ~= nil and table.find(ShopLayout.Modes, forced) ~= nil then forced else nil
	if mode == nil then
		local attr = if self.Gui ~= nil then self.Gui:GetAttribute("ForceLayout") else nil
		mode = if type(attr) == "string" and table.find(ShopLayout.Modes, attr) ~= nil then attr else ShopLayout.modeFor(view, device, self:_insets())
	end
	self._view = view
	self._deviceKind = device
	table.clear(self._texts)
	table.clear(self._buttons)
	table.clear(self._missing)
	self:_restore()
	self._mode = mode
	if mode == "Phone" or mode == "Tablet" then
		self:_touch(mode :: string, view)
	else
		self:_board(mode :: string, view)
	end
	self._applied += 1
	self:Step(0)
	return mode :: string
end

-- Board / Wide / Console: the window (x0.92 on a TV); Wide pins Left / Right / the ScrollBar to the screen's edges (D13);
-- the page scrolls (M13)
function ShopLayout._board(self: any, mode: string, view: Vector2)
	local board = self.Board
	self._k, self._G = nil, nil
	self._W, self._H = DW, DH
	self._scroll, self._glide = 0, nil
	-- the frame the 16:9 window fits in (GUI px): the screen (x0.92 on a TV); below Roblox's top bar when the content
	-- would reach under it (the frame's bottom edge stays) (v1's rule)
	local s = if mode == "Console" then ShopLayout.ConsoleScale else 1
	local fx, fw = view.X * (1 - s) / 2, view.X * s
	local fy, fh = view.Y * (1 - s) / 2, view.Y * s
	local px = math.min(fw / DW, fh / DH)
	local band = self:_topband()
	self._band, self._cleared = band, false
	if band > 0 and fy + (fh - DH * px) / 2 + self._contentTop * px < band - 0.5 then
		local bottom = fy + fh
		fy = math.max(fy, band)
		fh = math.max(1, bottom - fy)
		px = math.min(fw / DW, fh / DH)
		self._cleared = true
	end
	self._px = px
	self._boardBox = box(fx + (fw - DW * px) / 2, fy + (fh - DH * px) / 2, DW * px, DH * px)
	if mode == "Console" or self._cleared then
		local p, sz = udims(board.AnchorPoint, box(fx, fy, fw, fh), view.X, view.Y)
		self:_set(board, p, sz)
	end
	-- the page: a 2160-tall canvas (Offset: 2160 x the window's scale), driven by the layout, never by Roblox's wheel
	local page = self.Page
	page.CanvasSize = UDim2.new(1, 0, 0, math.ceil(PH * px - 1e-6)) -- Offset is a whole number (Roblox truncates): never short
	page.ScrollingEnabled = false
	self._maxY = PH - DH
	self._sy = math.clamp(self._sy, 0, self._maxY)
	if self._gy ~= nil then
		self._gy.To = math.clamp(self._gy.To, 0, self._maxY)
	end
	if mode == "Wide" then
		local shift = math.max(0, (view.X / (DW * px) - 1) / 2) -- the side margin, in window widths
		for name, sign in { Left = -1, Right = 1, ScrollBar = 1 } do
			local part = self._p[name]
			local r: Rec? = if part ~= nil then self._auth[part] else nil
			if part ~= nil and r ~= nil then
				self:_set(part, r.Position + UDim2.fromScale(sign * shift, 0), r.Size)
			end
		end
	end
	-- the B glyph: on a TV, and whenever a gamepad drives the screen
	local glyph = self._glyph
	if glyph ~= nil then
		local left, back = self._p.Left, self._p["Left.BackBtn"]
		local ld = if left ~= nil then self._design[left] else nil
		local bd = if back ~= nil then self._design[back] else nil
		if ld ~= nil and bd ~= nil then
			local p, sz = udims(glyph.AnchorPoint, box(bd.x + bd.w + 14, bd.y + 20, 44, 44), ld.w, ld.h)
			glyph.Position, glyph.Size = p, sz
		end
		glyph.Visible = mode == "Console" or self._deviceKind == "Gamepad"
	end
	self:_writeY()
end

-- Phone / Tablet (D42): the preview's touchGeom; the five sections move into the Row and every part takes its touch box
function ShopLayout._touch(self: any, mode: string, view: Vector2)
	local k = ShopLayout.canvasK(mode, view) :: number
	local H = if mode == "Phone" then ShopLayout.PhoneCanvasH else ShopLayout.TabletCanvasH
	-- the row's top (canvas px, the preview's Y(52)) clear of Roblox's top bar: else the canvas starts higher than the
	-- screen's top by what the bar needs and scales to the height left below it (the bottom edge stays) (v1's rule)
	local rowTop = if mode == "Phone" then 52 else 118 - 10 * 1.3
	local top = 0
	local band = self:_topband()
	self._band, self._cleared = band, false
	if band > 0 and rowTop / k < band - 0.5 then
		k = (H - rowTop) / math.max(view.Y - band, 1)
		top = band - rowTop / k
		self._cleared = true
	end
	local W = view.X * k
	self._boardBox = box(0, top, view.X, H / k)
	local G = ShopLayout.touchGeom(W, H, mode)
	local u = G.u
	local P, D = self._p, self._design
	local minText = ShopLayout.MinTextPt * k
	local minTouch = ShopLayout.MinTouchPt * k
	self._k, self._G, self._W, self._H = k, G, W, H
	self._px = 1 / k
	self._gy = nil
	self._drag = nil

	local function place(part: GuiObject?, b: Box, pw: number, ph: number)
		if part == nil then
			return
		end
		local p, s = udims(part.AnchorPoint, b, pw, ph)
		self:_set(part, p, s)
	end
	-- a one-line label (lines > 1: wrapped, top-aligned) of font fs (>= 14 pt) in the box b, aligned like the label; as
	-- the importer: the line box is the font's factor x fs tall and the box's width x 1.06 + 4 (maxBottom: a grown text
	-- moves up to stay above what sits under it; maxRight: the box ends there at most)
	local function text(label: GuiObject?, b: Box, fs: number, pw: number, ph: number, lines: number?, path: string?, maxBottom: number?, maxRight: number?): Box?
		if label == nil or not label:IsA("TextLabel") then
			if path ~= nil then
				self:_miss(path)
			end
			return nil
		end
		local size = math.max(fs, minText)
		local n = lines or 1
		local h = fontFactor(label :: TextLabel) * size * n
		local w = b.w * 1.06 + 4
		local align = (label :: TextLabel).TextXAlignment
		local x = if align == Enum.TextXAlignment.Left then b.x elseif align == Enum.TextXAlignment.Right then b.x + b.w - w else b.x + (b.w - w) / 2
		local y = if n > 1 then b.y else b.y + b.h / 2 - h / 2
		if maxBottom ~= nil and y + h > maxBottom + 0.5 then
			y = maxBottom - h
		end
		if maxRight ~= nil and x + w > maxRight + 0.5 then
			w = math.max(1, maxRight - x)
		end
		local tb = box(x, y, w, h)
		local p, s = udims(label.AnchorPoint, tb, pw, ph)
		self:_set(label, p, s)
		local rec: Rec? = self._auth[label]
		if rec ~= nil and rec.FitLine then
			self:_fit(label, s)
		end
		table.insert(self._texts, { Path = path or label.Name, Px = size, Pt = size / k, Lines = n })
		return tb
	end
	-- a touch button never under 44 pt (keep = "Top" grows it downwards, else about its centre)
	local function grow(b: Box, keep: string?): Box
		local w, h = math.max(b.w, minTouch), math.max(b.h, minTouch)
		return box(b.x - (w - b.w) / 2, if keep == "Top" then b.y else b.y - (h - b.h) / 2, w, h)
	end
	local function button(path: string, b: Box)
		table.insert(self._buttons, { Path = path, W = b.w / k, H = b.h / k })
	end
	-- a part centred on its touch spot b, its own board box scaled by touch / board (wh = its board w, h)
	local function scaled(part: GuiObject?, b: Box, wh: { number }): Box
		local d = if part ~= nil then D[part] else nil
		if d == nil then
			return b
		end
		return centred(b.x + b.w / 2, b.y + b.h / 2, d.w * b.w / wh[1], d.h * b.h / wh[2])
	end

	-- the Board is the whole canvas (no 16:9 lock), from `top` down to the screen's bottom; the page hides (its corner
	-- splats and its bar are board-only) and the five sections move into the Row
	local board = self.Board
	if self._aspect ~= nil then
		self._aspect.Parent = nil
	end
	do
		local p, s = udims(board.AnchorPoint, self._boardBox, view.X, view.Y)
		self:_set(board, p, s)
	end
	self:_hide(self.Page)
	self:_hide(P.ScrollBar)

	-- the Row: the strip between the counters and BACK (M11)
	local strip = box(0, G.stripY[1], W, G.stripY[2] - G.stripY[1])
	local CW = math.max(G.contentW, W)
	local RH = strip.h
	self._strip, self._CW = strip, CW
	local row = self._row
	do
		local p, s = udims(row.AnchorPoint, strip, W, H)
		row.Position, row.Size = p, s
		self._rest[row] = { p, s }
	end
	-- the canvas is CW x RH canvas px. CanvasSize's Scale counts in the row's PARENT (the Board: W x H canvas px), not
	-- the row (v1's live bug 2026-11-05: Y = 1 drew an 800-tall canvas in a 489-tall row)
	row.CanvasSize = UDim2.fromScale(CW / W, RH / H)
	row.ScrollingEnabled = G.maxScroll > 0
	row.Visible = true
	for _, name in ROW_SECTIONS do
		local part = P[name]
		if part ~= nil then
			part.Parent = row
			self._touched[part] = true
		else
			self:_miss(name)
		end
	end
	local function inRow(b: Box): Box
		return moved(b, 0, -strip.y)
	end

	-- the Featured card: its art scales with the card (x fk on both axes); texts, timer, price and gift take their
	-- touch boxes (the v2 preview's ft)
	local F = G.ft
	local fb = arr(F.box)
	local fw, fh = fb.w, fb.h
	place(P.Featured, inRow(fb), CW, RH)
	for _, t in { { "Featured.FeaturedTag", F.tag }, { "Featured.RarityTag", F.rarity } } do
		local tb = arr(t[2])
		place(P[t[1]], tb, fw, fh)
		text(P[t[1] .. ".Label"], box(0, 0, tb.w, tb.h), t[2][5], tb.w, tb.h, nil, t[1] .. ".Label")
	end
	text(P["Featured.Title"], arr(F.name), F.name[5], fw, fh, nil, "Featured.Title")
	text(P["Featured.Subtitle"], arr(F.sub), F.sub[5], fw, fh, nil, "Featured.Subtitle")
	text(P["Featured.Includes"], arr(F.incl), F.incl[5], fw, fh, 3, "Featured.Includes")
	do -- the timer pill, its clock, ENDS IN
		local pill = arr(F.timer.pill)
		place(P["Featured.Timer"], pill, fw, fh)
		place(P["Featured.Timer.Pill"], box(0, 0, pill.w, pill.h), pill.w, pill.h)
		local clock = P["Featured.Timer.Clock"]
		local d = if clock ~= nil then D[clock] else nil
		if clock ~= nil and d ~= nil then
			local c = F.timer.clock
			local r = c[3] / CLOCK
			place(clock, centred(c[1] + c[3] / 2 - pill.x, c[2] + c[3] / 2 - pill.y, d.w * r, d.h * r), pill.w, pill.h)
		end
		local lab = F.timer.lab
		text(P["Featured.Timer.Label"], box(lab[1] - pill.x, lab[2] - pill.y, lab[3], lab[4]), lab[5], pill.w, pill.h, nil, "Featured.Timer.Label", nil, pill.w)
	end
	do -- the price block: the price, the 1,149 tag on its top-right corner (turned 8°), the -30 % sticker on its top-left
		local buyB = grow(arr(F.buy.box), "Top")
		local old = P["Featured.Price.OldPrice"]
		local od = if old ~= nil then D[old] else nil
		local oldB = if od ~= nil then centred(F.oldTag.c[1], F.oldTag.c[2], od.w * F.oldTag.k, od.h * F.oldTag.k) else buyB
		local discB = scaled(P["Featured.Price.Discount"], arr(F.disc.box), DISC)
		local U = union({ buyB, oldB, discB })
		place(P["Featured.Price"], U, fw, fh)
		local btn = P["Featured.Price.BuyBtn"]
		if btn ~= nil then
			local lb = moved(buyB, -U.x, -U.y)
			place(btn, lb, U.w, U.h)
			button("Featured.Price.BuyBtn", buyB)
			local d = D[btn]
			local splat = P["Featured.Price.BuyBtn.Splat"]
			local sd = if splat ~= nil then D[splat] else nil
			if splat ~= nil and sd ~= nil and d ~= nil and d.h > 0 then
				local r = buyB.h / d.h
				place(splat, box(sd.x * r, sd.y * r, sd.w * r, sd.h * r), buyB.w, buyB.h)
			end
			text(P["Featured.Price.BuyBtn.Label"], box(0, 0, buyB.w, buyB.h), F.buy.fs, buyB.w, buyB.h, nil, "Featured.Price.BuyBtn.Label")
		else
			self:_miss("Featured.Price.BuyBtn")
		end
		if old ~= nil and od ~= nil then
			place(old, moved(oldB, -U.x, -U.y), U.w, U.h) -- its 1,149 and strike scale with it
		end
		place(P["Featured.Price.Discount"], moved(discB, -U.x, -U.y), U.w, U.h)
		text(P["Featured.Price.Discount.Label"], box(0, discB.h / 2 - 13 * u, discB.w, 26 * u), F.disc.fs, discB.w, discB.h, nil, "Featured.Price.Discount.Label")
		local gift = P["Featured.GiftBtn"]
		if gift ~= nil then
			local gb = grow(box(F.gift[1], F.gift[2], F.gift[3], F.gift[3]), "Top") -- >= 44 pt, as the price beside it
			place(gift, gb, fw, fh)
			button("Featured.GiftBtn", gb)
		end
	end

	-- the card sections: header, REFRESH IN (deals), the slots; each slot's card gets its touch layout
	for _, sdef in SECTION_LIST do
		local name = sdef.Frame
		local sec = P[name]
		if sec == nil then
			self:_miss(name)
			continue
		end
		local hd = G.heads[sdef.Id]
		local hb = arr(hd)
		local slots = G.slots[sdef.Id]
		local list = { hb }
		for _, sb in slots do
			table.insert(list, arr(sb))
		end
		local rb = if name == "DailyDeals" then arr(G.refresh) else nil
		if rb ~= nil then
			table.insert(list, rb)
		end
		local U = union(list)
		place(sec, inRow(U), CW, RH)
		place(P[name .. ".Header"], moved(hb, -U.x, -U.y), U.w, U.h)
		text(P[name .. ".Header.Label"], box(0, 0, hb.w, hb.h), hd[5], hb.w, hb.h, nil, name .. ".Header.Label")
		if rb ~= nil then
			text(P[name .. ".Refresh"], moved(rb, -U.x, -U.y), G.refresh[5], U.w, U.h, nil, name .. ".Refresh")
		end
		local cards: { Box } = {}
		for _, sb in slots do
			table.insert(cards, arr(sb))
		end
		local CU = union(cards)
		local cardsFrame = P[name .. ".Cards"]
		place(cardsFrame, moved(CU, -U.x, -U.y), U.w, U.h)
		for i, sb in slots do
			local slot = P[name .. ".Cards.Slot" .. i]
			if slot ~= nil then
				place(slot, moved(arr(sb), -CU.x, -CU.y), CU.w, CU.h)
				for _, child in slot:GetChildren() do
					if child:IsA("GuiObject") and child:GetAttribute(ShopLayout.Attribute) ~= true then
						self:_cardTouch(child, slot:GetAttribute("Wide") == true or i == sdef.Count and sdef.Wide, minText, minTouch, name .. ".Slot" .. i)
					end
				end
			else
				self:_miss(name .. ".Cards.Slot" .. i)
			end
		end
	end

	-- BACK (176 x 58 at the bottom-left)
	local bk = grow(arr(G.back.box), "Centre")
	if P.Left ~= nil then
		place(P.Left, bk, W, H)
		if P["Left.BackBtn"] ~= nil then
			place(P["Left.BackBtn"], box(0, 0, bk.w, bk.h), bk.w, bk.h)
			button("Left.BackBtn", bk)
			text(P["Left.BackBtn.Label"], box(0, 0, bk.w, bk.h), G.back.fs, bk.w, bk.h, nil, "Left.BackBtn.Label")
		end
	else
		self:_miss("Left")
	end

	-- the coins and gems (top right): each part on its touch spot, sized from its own board box; each "+" is a 44 pt
	-- hit box on the screen (its picture keeps its touch size), or keeps its size with a TouchArea behind it (v1)
	local groups: { [string]: any } = {}
	local all: { Box } = {}
	for _, pair in { { "Coins", G.cur.coin }, { "Gems", G.cur.gem } } do
		local name, cur = pair[1], pair[2]
		local base = "Right." .. name
		local ref = COUNTER[name]
		if P[base] ~= nil then
			local icon, holder, plus = P[base .. ".Icon"], P[base .. ".Holder"], P[base .. ".PlusBtn"]
			local ib, hb, nb = scaled(icon, arr(cur.icon), ref.Icon), scaled(holder, arr(cur.hold), ref.Holder), arr(cur.num)
			local vis = scaled(plus, arr(cur.plus), ref.PlusBtn)
			local side = math.max(vis.w, vis.h, minTouch)
			local hit = centred(vis.x + vis.w / 2, vis.y + vis.h / 2, side, side)
			hit.x = math.clamp(hit.x, 0, math.max(0, W - side))
			hit.y = math.clamp(hit.y, 0, math.max(0, H - side))
			local grows = growsItself(plus)
			local boxes = { Icon = ib, Holder = hb, PlusBtn = if grows then hit else vis, Count = nb }
			local gain = P[base .. ".Gain"]
			local gd = if gain ~= nil then D[gain] else nil
			local id = if icon ~= nil then D[icon] else nil
			local hd = if holder ~= nil then D[holder] else nil
			if gd ~= nil and id ~= nil and hd ~= nil and id.w > 0 then
				local r = cur.num[5] / COUNT_FS
				boxes.Gain = box(ib.x + (gd.x - id.x) * ib.w / id.w, hb.y + hb.h + (gd.y - (hd.y + hd.h)) * r, gd.w * r, gd.h * r)
			end
			local list = { ib, hb, nb, vis, hit }
			if boxes.Gain ~= nil then
				table.insert(list, boxes.Gain)
			end
			local U = union(list)
			groups[name] = { Boxes = boxes, U = U, Cur = cur, Plus = plus, Vis = vis, Hit = hit, Grows = grows }
			table.insert(all, U)
		else
			self:_miss(base)
		end
	end
	if P.Right ~= nil and #all > 0 then
		local R = union(all)
		place(P.Right, R, W, H)
		for name, g in groups do
			local base = "Right." .. name
			local U = g.U
			place(P[base], moved(U, -R.x, -R.y), R.w, R.h)
			for child, b in g.Boxes do
				local part = P[base .. "." .. child]
				local lb = moved(b, -U.x, -U.y)
				if child == "Count" then
					text(part, lb, g.Cur.num[5], U.w, U.h, nil, base .. ".Count")
				elseif child == "Gain" then
					text(part, lb, g.Cur.num[5] * 0.9, U.w, U.h, nil, base .. ".Gain")
				else
					place(part, lb, U.w, U.h)
				end
			end
			local plus, hit = g.Plus, g.Hit
			if plus ~= nil and g.Grows then
				local art = plus:FindFirstChild("Art") :: GuiObject
				local ad, pd, v = D[art], D[plus], g.Vis
				if ad ~= nil and pd ~= nil and pd.w > 0 and pd.h > 0 then
					local sx, sy = v.w / pd.w, v.h / pd.h
					place(art, box(v.x + ad.x * sx - hit.x, v.y + ad.y * sy - hit.y, ad.w * sx, ad.h * sy), hit.w, hit.h)
				end
				table.insert(self._buttons, { Path = base .. ".PlusBtn", W = hit.w / k, H = hit.h / k })
			elseif plus ~= nil then
				for area, owner in self._areas do
					if owner == plus then
						local p, s = udims(area.AnchorPoint, moved(hit, -U.x, -U.y), U.w, U.h)
						area.Position, area.Size = p, s
						area.ZIndex = plus.ZIndex
						area.Visible = true
						plus.ZIndex = (self._auth[plus] and self._auth[plus].ZIndex or plus.ZIndex) + 1
						self._touched[plus] = true
						table.insert(self._buttons, { Path = base .. ".TouchArea", W = hit.w / k, H = hit.h / k })
					end
				end
			end
		end
	end

	-- the pop-ups (the preview's openPop: x pk) on the whole canvas; the toast in the bottom band right of BACK
	local pop = P.Pop
	if pop ~= nil then
		place(pop, box(0, 0, W, H), W, H)
		local pk = G.pk
		for name, wh in POP do
			local part = P["Pop." .. name]
			if part ~= nil then
				local w, h = wh[1] * pk, wh[2] * pk
				if name == "Toast" then
					local x0 = bk.x + bk.w + 16 * u
					local room = W - 14 * u - x0
					if w > room and room > 0 then
						h *= room / w
						w = room
					end
					place(part, centred((x0 + W - 14 * u) / 2, bk.y + bk.h / 2, w, h), W, H)
				else
					place(part, centred(W / 2, H / 2, w, h), W, H)
				end
			end
		end
	end
	place(P.FlyLayer, box(0, 0, W, H), W, H)

	-- the soft ends and the row's bar (their alpha / spot follow the scroll in Step)
	local e = self._edgeL
	local p, s = udims(e.AnchorPoint, box(0, strip.y, ShopLayout.EdgeLeft, strip.h), W, H)
	e.Position, e.Size = p, s
	e.Visible = G.maxScroll > 0
	e = self._edgeR
	p, s = udims(e.AnchorPoint, box(W - ShopLayout.EdgeRight, strip.y, ShopLayout.EdgeRight, strip.h), W, H)
	e.Position, e.Size = p, s
	e.Visible = G.maxScroll > 0
	self._bar.Visible = G.maxScroll > 0
	self._edgeA = { -1, -1 }

	self._glide = nil
	self._scroll = math.clamp(self._scroll, 0, G.maxScroll)
	self:_writeCanvas()
end

-- one card's touch layout (in the card's own board units; the card is the board card x k): name, sub, price (+ its
-- splat, gem icon, label), gift square, the item 26 px up; plate / face art / tag / count splat scale with the card
function ShopLayout._cardTouch(self: any, card: GuiObject, wide: boolean, minText: number, minTouch: number, path: string)
	local G = self._G
	if G == nil then
		return
	end
	local T = G.card
	local k = G.k -- canvas px per card unit
	local cw = if wide then CARD_WW else CARD_W
	local ch = CARD_H
	local function cardText(label: GuiObject?, b: { number }, fs: number, pw: number, ph: number, name: string)
		if label == nil or not label:IsA("TextLabel") then
			return
		end
		local size = math.max(fs, minText / k)
		local h = fontFactor(label :: TextLabel) * size
		local tb = box(b[1], b[2] + b[4] / 2 - h / 2, b[3], h)
		local pos, sz = udims(label.AnchorPoint, tb, pw, ph)
		self:_cardWrite(label, pos, sz)
		table.insert(self._texts, { Path = path .. "." .. name, Px = size * k, Pt = size * k / self._k, Lines = 1 })
	end
	cardText(card:FindFirstChild("Name") :: GuiObject?, if wide then T.wide.name else T.name, if wide then T.wide.nameFs else T.nameFs, cw, ch, "Name")
	cardText(card:FindFirstChild("Sub") :: GuiObject?, if wide then T.wide.sub else T.sub, if wide then T.wide.subFs else T.subFs, cw, ch, "Sub")
	-- the item: up itemDy (in the Face's units: the face is the card's 336.88 tall face)
	local face = card:FindFirstChild("Face")
	local item = if face ~= nil then face:FindFirstChild("Item") else nil
	if item ~= nil and item:IsA("GuiObject") then
		local bp, bs = self:_cardBase(item)
		self:_cardWrite(item, bp + UDim2.fromScale(0, T.itemDy / FACE_H), bs)
	end
	-- the price button: 172 x 66.7 at (6.4, 252) (wide (301, 252)); its splat scaled with its height about its corner, the
	-- gem icon kept square (x1.12, the preview's), the label at the touch font
	local buy = card:FindFirstChild("BuyBtn")
	local bb = T.buy.box
	local bx = if wide then T.wide.buy[1] else bb[1]
	local by = if wide then T.wide.buy[2] else bb[2]
	local bw, bh = bb[3], math.max(bb[4], minTouch / k)
	if buy ~= nil and buy:IsA("GuiObject") then
		local pos, sz = udims(buy.AnchorPoint, box(bx, by, bw, bh), cw, ch)
		self:_cardWrite(buy, pos, sz)
		table.insert(self._buttons, { Path = path .. ".BuyBtn", W = bw * k / self._k, H = bh * k / self._k })
		local wk, kk = bw / BTN_W, bh / BTN_H
		local splat = buy:FindFirstChild("Splat")
		if splat ~= nil and splat:IsA("GuiObject") then
			local p0, s0 = self:_cardBase(splat)
			local sb = boxOf(p0, s0, splat.AnchorPoint, BTN_W, BTN_H)
			local pos2, sz2 = udims(splat.AnchorPoint, box(sb.x * kk, sb.y * kk, sb.w * kk, sb.h * kk), bw, bh)
			self:_cardWrite(splat, pos2, sz2)
		end
		local gem = buy:FindFirstChild("GemIcon")
		local gemOn = gem ~= nil and gem:IsA("GuiObject") and gem.Visible
		if gem ~= nil and gem:IsA("GuiObject") then
			local p0, s0 = self:_cardBase(gem)
			local gb = boxOf(p0, s0, gem.AnchorPoint, BTN_W, BTN_H)
			local side = gb.h * kk * 1.12
			local pos2, sz2 = udims(gem.AnchorPoint, box((gb.x - 2) * wk, (gb.y - 2) * kk, side, side), bw, bh)
			self:_cardWrite(gem, pos2, sz2)
		end
		local label = buy:FindFirstChild("Label")
		if label ~= nil and label:IsA("TextLabel") then
			local size = math.max(T.buy.fs, minText / k)
			local h = fontFactor(label) * size
			local lb = if gemOn then box(43.4 * wk, bh / 2 - h / 2, 116.3 * wk, h) else box(0, bh / 2 - h / 2, bw, h)
			local pos2, sz2 = udims(label.AnchorPoint, lb, bw, bh)
			self:_cardWrite(label, pos2, sz2)
			table.insert(self._texts, { Path = path .. ".BuyBtn.Label", Px = size * k, Pt = size * k / self._k, Lines = 1 })
		end
	end
	-- the gift square: 66.7 at (185.4, 252) (wide (480, 252)) = 58 px on the phone
	local gift = card:FindFirstChild("GiftBtn")
	if gift ~= nil and gift:IsA("GuiObject") then
		local gs = math.max(T.gift[3], minTouch / k)
		local gx = if wide then T.wide.gift[1] else T.gift[1]
		local gy = if wide then T.wide.gift[2] else T.gift[2]
		local pos, sz = udims(gift.AnchorPoint, box(gx, gy, gs, gs), cw, ch)
		self:_cardWrite(gift, pos, sz)
		table.insert(self._buttons, { Path = path .. ".GiftBtn", W = gs * k / self._k, H = gs * k / self._k })
	end
end

-- lay one card out for the current mode (the binder calls it after cloning a card into a slot; Apply does every slot)
function ShopLayout.Card(self: any, card: GuiObject)
	if self._destroyed or typeof(card) ~= "Instance" or not card:IsA("GuiObject") then
		return
	end
	if self._G == nil then
		-- board: the binder's own boxes (only where they still hold the layout's last touch write)
		for part, rec in self._cardRec do
			if part:IsDescendantOf(card) and part.Parent ~= nil and part.Position == rec.WP and part.Size == rec.WS then
				part.Position, part.Size = rec.BP, rec.BS
				if part:IsA("TextLabel") and part:GetAttribute("FitLine") == true then
					self:_fit(part, rec.BB or rec.BS)
				end
				self._cardRec[part] = nil
				self._rest[part] = nil
			end
		end
		return
	end
	local slot = card.Parent
	local wide = card.Name == "CardWide" or (slot ~= nil and slot:GetAttribute("Wide") == true)
	local k = self._k :: number
	self:_cardTouch(card, wide, ShopLayout.MinTextPt * k, ShopLayout.MinTouchPt * k, if slot ~= nil then slot.Name else card.Name)
end

-- a card the binder cloned into a slot: snapshot its boxes (the board look the binder gave it), then lay it out
function ShopLayout.Adopt(self: any, card: GuiObject)
	if self._destroyed or typeof(card) ~= "Instance" or not card:IsA("GuiObject") then
		return
	end
	self._cards[card] = true
	for _, d in card:GetDescendants() do
		if d:IsA("GuiObject") and d:GetAttribute(ShopLayout.Attribute) ~= true then
			local rec = self._cardRec[d]
			if rec ~= nil and d.Position == rec.WP and d.Size == rec.WS then
				-- still the layout's touch write: its base is the box the layout remembered (adopting mid-touch)
				if self._cardAuth[d] == nil then
					self._cardAuth[d] = { Position = rec.BP, Size = rec.BS, BaseSize = rec.BB }
				end
			else
				local base = d:GetAttribute("BaseSize")
				self._cardAuth[d] = { Position = d.Position, Size = d.Size, BaseSize = if typeof(base) == "UDim2" then base else nil }
			end
		end
	end
	self:Card(card)
end

-- before the binder destroys a card: forget its records
function ShopLayout.Release(self: any, card: GuiObject)
	if typeof(card) ~= "Instance" then
		return
	end
	self._cards[card] = nil
	for part in self._cardAuth do
		if part == card or part:IsDescendantOf(card) then
			self._cardAuth[part] = nil
		end
	end
	for part in self._cardRec do
		if part == card or part:IsDescendantOf(card) then
			self._cardRec[part] = nil
			self._rest[part] = nil
		end
	end
end

------------------------------------------------------------------------------------------------------- scroll
function ShopLayout._writeCanvas(self: any)
	local row, k = self._row, self._k
	if k == nil then
		return
	end
	row.CanvasPosition = Vector2.new(self._scroll / k, 0)
	self._written = row.CanvasPosition.X
end

-- the board page's scroll: CanvasPosition (GUI px) and the thumb (the 938 px track, the 469 px thumb)
function ShopLayout._writeY(self: any)
	if self._G ~= nil then
		return
	end
	local page = self.Page
	page.CanvasPosition = Vector2.new(0, self._sy * self._px)
	local thumb = self._p["ScrollBar.Thumb"]
	local rec: Rec? = if thumb ~= nil then self._auth[thumb] else nil
	if thumb ~= nil and rec ~= nil then
		local f = if self._maxY > 0 then self._sy / self._maxY else 0
		local h = rec.Size.Y.Scale
		local p = UDim2.new(rec.Position.X.Scale, rec.Position.X.Offset, thumb.AnchorPoint.Y * h + f * (1 - h), 0)
		if thumb.Position ~= p then
			thumb.Position = p
		end
		self._rest[thumb] = { p, rec.Size }
		self._touched[thumb] = true
	end
end

local function setFade(edge: Frame, alpha: number, left: boolean)
	local g = edge:FindFirstChild("Fade")
	if g == nil or not g:IsA("UIGradient") then
		return
	end
	local a = 1 - math.clamp(alpha, 0, 1)
	g.Transparency = if left
		then NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, 1) })
		else NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, a) })
end

-- the board page's glide to `to` (design px) over `time` with `spec`'s easing (Cubic Out by default)
function ShopLayout._glideY(self: any, to: number, time: number, s: any): number
	local goal = math.clamp(to, 0, self._maxY)
	local from = self._sy
	self._drag = nil
	if time <= 0 or math.abs(goal - from) < 0.5 then
		self._gy = nil
		self._sy = goal
		self:_writeY()
		return goal
	end
	self._gy = { From = from, To = goal, T0 = self._t, Time = time, Spec = s }
	return goal
end

-- design px between the window's top and a section's top after ScrollTo(section): T.PageScroll.Margin, else HeadClear
function ShopLayout._margin(self: any): number
	local g = spec(self._motion, "PageScroll")
	return if g ~= nil and type(g.Margin) == "number" then g.Margin else ShopLayout.HeadClear
end

-- the section's top (design px on the page)
function ShopLayout._sectionTop(self: any, id: string): number?
	local frameName = FRAME_OF[id]
	if frameName == nil then
		return nil
	end
	local part = self._p[frameName]
	if part == nil then
		return nil
	end
	local d = self._design[part]
	return if d ~= nil then d.y else nil
end

-- M13 / M11: scripted scrolls (board: T.PageScroll.Section 0.32 s; touch: T.Scroll 0.52 .. 0.70 s by distance)
function ShopLayout.ScrollTo(self: any, target: any, time: number?): number
	if self._destroyed then
		return 0
	end
	local G = self._G
	if G == nil then
		local to: number? = nil
		if type(target) == "number" then
			to = target
		elseif target == "Top" or target == "Start" then
			to = 0
		elseif target == "End" then
			to = self._maxY
		elseif type(target) == "string" then
			local y = self:_sectionTop(target)
			if y ~= nil then
				to = if target == "Featured" then 0 else y - self:_margin()
			end
		elseif typeof(target) == "Instance" and target:IsA("GuiObject") then
			return self:Follow(target, time)
		end
		if to == nil then
			return self._sy
		end
		local s = spec(self._motion, "PageScroll", "Section")
		local t = if type(time) == "number" then time else if s ~= nil and type(s.Time) == "number" then s.Time else 0.32
		return self:_glideY(to :: number, t, s)
	end
	if self._mode ~= "Phone" and self._mode ~= "Tablet" then
		return 0
	end
	local max, u = G.maxScroll, G.u
	local to: number? = nil
	if type(target) == "number" then
		to = target
	elseif target == "Start" or target == "Top" or target == "Featured" then
		to = 0
	elseif target == "End" then
		to = max
	elseif type(target) == "string" then
		local id = if target == "Packs" then "GemPacks" else target
		local hd = G.heads[id]
		if hd ~= nil then
			to = hd[1] - 14 * u
		end
	elseif typeof(target) == "Instance" and target:IsA("GuiObject") then
		local b = self:Box(target)
		if b ~= nil then
			local lo, hi = self._scroll, self._scroll + self._W
			if b.x < lo + ShopLayout.EdgeLeft then
				to = b.x - 14 * u
			elseif b.x + b.w > hi - ShopLayout.EdgeRight then
				to = b.x + b.w + 14 * u - self._W
			else
				to = self._scroll
			end
		end
	end
	if to == nil then
		return self._scroll
	end
	local goal = math.clamp(to :: number, 0, max)
	local from = self._scroll
	local s = spec(self._motion, "Scroll")
	local base = if s ~= nil and type(s.Time) == "number" then s.Time else 0.52
	local longest = if s ~= nil and type(s.MaxTime) == "number" then s.MaxTime else 0.70
	local duration = if type(time) == "number" then time else base + (longest - base) * math.clamp(math.abs(goal - from) / math.max(self._W, 1), 0, 1)
	if math.abs(goal - from) < 0.5 or duration <= 0 then
		self._glide = nil
		self._scroll = goal
		self:_writeCanvas()
		self:Step(0)
		return goal
	end
	self._glide = { From = from, To = goal, T0 = self._t, Time = duration }
	return goal
end

-- scroll by px from the current target (board: design px, T.PageScroll.Section; touch: canvas px)
function ShopLayout.ScrollBy(self: any, px: number, time: number?): number
	if self._G == nil then
		local base = if self._gy ~= nil then self._gy.To else self._sy
		return self:ScrollTo(base + (tonumber(px) or 0), time)
	end
	local base = if self._glide ~= nil then self._glide.To else self._scroll
	return self:ScrollTo(base + (tonumber(px) or 0), time)
end

-- a mouse-wheel notch (+ = down): T.PageScroll.Wheel (180 px, 0.18 s); notches during a glide add up
function ShopLayout.Wheel(self: any, notches: number): number
	if self._destroyed or self._G ~= nil or type(notches) ~= "number" or notches == 0 then
		return if self._gy ~= nil then self._gy.To else self._sy
	end
	local s = spec(self._motion, "PageScroll", "Wheel")
	local step = if s ~= nil and type(s.Step) == "number" then s.Step else ShopLayout.WheelStep
	local t = if s ~= nil and type(s.Time) == "number" then s.Time else 0.18
	local base = if self._gy ~= nil then self._gy.To else self._sy
	return self:_glideY(base + notches * step, t, s)
end

-- the board: scroll just enough that gui's row (the Cards of its section, else gui) is fully in view; touch: ScrollTo
function ShopLayout.Follow(self: any, gui: Instance, time: number?): number
	if self._destroyed or typeof(gui) ~= "Instance" or not gui:IsA("GuiObject") then
		return if self._G == nil then self._sy else self._scroll
	end
	if self._G ~= nil then
		return self:ScrollTo(gui, time)
	end
	local target: Instance = gui
	local node: Instance? = gui
	while node ~= nil and node ~= self.Content do
		if node.Name == "Cards" and node.Parent ~= nil and node.Parent.Parent == self.Content then
			target = node
			break
		end
		node = node.Parent
	end
	local b = self:Box(target)
	if b == nil or not gui:IsDescendantOf(self.Page) then
		return self._sy
	end
	local base = if self._gy ~= nil then self._gy.To else self._sy
	local to = base
	local margin = self:_margin()
	if b.y < base + margin then
		to = b.y - margin
	elseif b.y + b.h > base + DH - ShopLayout.FollowBottom then
		to = b.y + b.h - (DH - ShopLayout.FollowBottom)
	end
	local s = spec(self._motion, "PageScroll", "Section")
	local t = if type(time) == "number" then time else if s ~= nil and type(s.Time) == "number" then s.Time else 0.32
	return self:_glideY(to, t, s)
end

-- the bar's thumb (board modes): Begin at the pointer's GUI y, Move with it (1:1), End
function ShopLayout.Drag(self: any, phase: string, y: number?)
	if self._destroyed or self._G ~= nil then
		self._drag = nil
		return
	end
	if phase == "Begin" and type(y) == "number" then
		self._gy = nil
		self._drag = { Y = y, Sy = self._sy }
	elseif phase == "Move" and type(y) == "number" and self._drag ~= nil then
		local track, thumb = self._p["ScrollBar.Track"], self._p["ScrollBar.Thumb"]
		local td = if track ~= nil then self._design[track] else nil
		local hd = if thumb ~= nil then self._design[thumb] else nil
		local travel = if td ~= nil and hd ~= nil then td.h - hd.h else 469
		local per = self._maxY / math.max(travel, 1) -- page px per thumb px (design)
		self._sy = math.clamp(self._drag.Sy + (y - self._drag.Y) / self._px * per, 0, self._maxY)
		self:_writeY()
	elseif phase == "End" then
		self._drag = nil
	end
end

-- the section whose top is nearest the window's top (+ HeadClear on the board; + 14u on touch)
function ShopLayout.SectionAt(self: any): string
	local best, bestD = "Featured", math.huge
	if self._G == nil then
		local ref = self._sy + self:_margin()
		for _, id in ShopLayout.Sections do
			local y = self:_sectionTop(id)
			if y ~= nil then
				local d = math.abs(y - ref)
				if d < bestD - 1e-6 then
					best, bestD = id, d
				end
			end
		end
		return best
	end
	local G = self._G
	local ref = self._scroll + 14 * G.u
	local fx = G.ft.box[1]
	bestD = math.abs(fx - ref)
	for _, s in SECTION_LIST do
		local d = math.abs(G.heads[s.Id][1] - ref)
		if d < bestD - 1e-6 then
			best, bestD = s.Id, d
		end
	end
	return best
end

-- whether any part of gui is inside the window (shrunk by margin layout px); fixed parts are always in view
function ShopLayout.InView(self: any, gui: Instance, margin: number?): boolean
	if typeof(gui) ~= "Instance" or not isGuiObject(gui) then -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) cached
		return false
	end
	local m = if type(margin) == "number" then margin else 0
	local b = self:Box(gui)
	if b == nil then
		return false
	end
	if self._G == nil then
		if not gui:IsDescendantOf(self.Page) then
			return true
		end
		return b.y < self._sy + DH - m and b.y + b.h > self._sy + m
	end
	if not gui:IsDescendantOf(self._row) then
		return true
	end
	return b.x < self._scroll + self._W - m and b.x + b.w > self._scroll + m
end

function ShopLayout._ease(self: any, alpha: number, s: any?): number
	local motion = self._motion
	local sp = s or spec(motion, "Scroll")
	if type(motion) == "table" and type(motion.ease) == "function" and sp ~= nil then
		local ok, value = pcall(motion.ease, sp, alpha)
		if ok and type(value) == "number" then
			return value
		end
	end
	return cubicOut(alpha)
end

function ShopLayout.Step(self: any, dt: number?)
	local d = if type(dt) == "number" and dt == dt and dt > 0 then math.min(dt, 0.25) else 0
	self._t += d
	if self._destroyed then
		return
	end
	local G, k = self._G, self._k
	if G == nil or k == nil then
		-- the board page's glide (M13)
		local gy = self._gy
		if gy ~= nil then
			local a = (self._t - gy.T0) / gy.Time
			if a >= 1 then
				self._gy = nil
				self._sy = gy.To
			else
				self._sy = gy.From + (gy.To - gy.From) * self:_ease(a, gy.Spec)
			end
			self:_writeY()
		end
		return
	end
	local row = self._row
	local max = G.maxScroll
	-- the row is drawn (a live screen): read the finger's scroll; Edit previews keep the layout's own value
	local live = row.AbsoluteWindowSize.X > 1
	local glide = self._glide
	if glide ~= nil then
		if live and self._written ~= nil and math.abs(row.CanvasPosition.X - self._written) > 1.5 then
			self._glide = nil -- a finger took over
			self._scroll = math.clamp(row.CanvasPosition.X * k, 0, max)
		else
			local a = (self._t - glide.T0) / glide.Time
			if a >= 1 then
				self._glide = nil
				self._scroll = glide.To
			else
				self._scroll = glide.From + (glide.To - glide.From) * self:_ease(a)
			end
			self:_writeCanvas()
		end
	elseif live then
		self._scroll = math.clamp(row.CanvasPosition.X * k, 0, max)
	end
	-- E8 soft ends: fade in where the row hides cards
	local aL = math.clamp(self._scroll / ShopLayout.EdgeLeft, 0, 1)
	local aR = math.clamp((max - self._scroll) / ShopLayout.EdgeRight, 0, 1)
	if aL ~= self._edgeA[1] and (math.abs(aL - self._edgeA[1]) > 1e-3 or aL == 0 or aL == 1) then
		setFade(self._edgeL, aL, true)
		self._edgeA[1] = aL
	end
	if aR ~= self._edgeA[2] and (math.abs(aR - self._edgeA[2]) > 1e-3 or aR == 0 or aR == 1) then
		setFade(self._edgeR, aR, false)
		self._edgeA[2] = aR
	end
	-- the thin bar under the row (the preview's: 10 px in, max(40, W² / content) - 20 wide, 6u tall)
	if max > 0 then
		local W = self._W
		local ww = math.max(40, W * W / G.contentW) - 20
		local x = 10 + (self._scroll / max) * (W - ww - 20)
		local bar = self._bar
		local p, s = udims(bar.AnchorPoint, box(x, self._strip.y + self._strip.h + 2, ww, 6 * G.u), W, self._H)
		if bar.Position ~= p then
			bar.Position = p
		end
		if bar.Size ~= s then
			bar.Size = s
		end
		self._rest[bar] = { p, s }
	end
end

------------------------------------------------------------------------------------------------------- readers
function ShopLayout.Mode(self: any): string
	return self._mode
end

function ShopLayout.Px(self: any): number
	return self._px
end

function ShopLayout.Rest(self: any, part: Instance): (UDim2, UDim2)
	local r = self._rest[part]
	if r ~= nil then
		return r[1], r[2]
	end
	local a: Rec? = self._auth[part]
	if a ~= nil then
		return a.Position, a.Size
	end
	local c = self._cardAuth[part]
	if c ~= nil then
		return c.Position, c.Size
	end
	if typeof(part) == "Instance" and part:IsA("GuiObject") then
		return part.Position, part.Size
	end
	return UDim2.new(), UDim2.new()
end

-- the part's rest box in layout px: design px on the board modes (the page unscrolled: its canvas is 1920 x 2160),
-- canvas px on touch (the row unscrolled)
function ShopLayout.Box(self: any, part: Instance): Box?
	local chain: { GuiObject } = {}
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) each chain part's parent as the walk read it (one read, not
	-- three) and its class from the cache: the binder's InView asks for a box every frame
	local ups: { Instance? } = {}
	local node: Instance? = part
	while node ~= nil and node ~= self.Board do
		local up = node.Parent
		if isGuiObject(node) then
			table.insert(chain, 1, node :: GuiObject)
			table.insert(ups, 1, up)
		end
		node = up
	end
	if node ~= self.Board then
		return nil
	end
	local touch = self._mode == "Phone" or self._mode == "Tablet"
	local cur = box(0, 0, if touch then self._W else DW, if touch then self._H else DH)
	for i, n in chain do
		local parent = cur
		local up = ups[i]
		if up == self._row then
			parent = box(0, self._strip.y, self._CW, self._strip.h) -- the row's canvas, unscrolled
		elseif up == self.Page then
			parent = box(cur.x, cur.y, DW, PH) -- the page's canvas (design px), unscrolled
		end
		local p, s = self:Rest(n)
		local b = boxOf(p, s, n.AnchorPoint, parent.w, parent.h)
		cur = box(parent.x + b.x, parent.y + b.y, b.w, b.h)
	end
	return cur
end

function ShopLayout.TouchAreas(self: any): { [GuiButton]: GuiButton }
	local out = {}
	for area, plus in self._areas do
		out[area] = plus
	end
	return out
end

function ShopLayout.SetDevice(self: any, device: string?)
	self._forcedDevice = if device ~= nil then ShopLayout.device(device) else nil
	if self._applied > 0 then
		self:Apply()
	end
end

function ShopLayout.SetViewport(self: any, view: Vector2?)
	self._viewOverride = if typeof(view) == "Vector2" then view else nil
	if self._applied > 0 then
		self:Apply()
	end
end

function ShopLayout.Inspect(self: any): { [string]: any }
	local touch = self._mode == "Phone" or self._mode == "Tablet"
	local G = self._G
	local function copy(list: { any }): { any }
		local out = {}
		for i, v in list do
			out[i] = v
		end
		return out
	end
	local areas = 0
	for _ in self._areas do
		areas += 1
	end
	local placed = 0
	for _ in self._rest do
		placed += 1
	end
	local cards = 0
	for _ in self._cardRec do
		cards += 1
	end
	local adopted = 0
	for _ in self._cards do
		adopted += 1
	end
	local scroll = if touch
		then { Axis = "X", Y = self._scroll, Max = if G ~= nil then G.maxScroll else 0, Section = self:SectionAt(), Queue = if self._glide ~= nil then self._glide.To - self._scroll else 0 }
		else { Axis = "Y", Y = self._sy, Max = self._maxY, Section = self:SectionAt(), Queue = if self._gy ~= nil then self._gy.To - self._sy else 0, Dragging = self._drag ~= nil }
	return {
		Mode = self._mode,
		Device = self._deviceKind,
		View = { X = self._view.X, Y = self._view.Y },
		K = self._k,
		Px = self._px,
		Canvas = { W = self._W, H = self._H },
		-- the window / touch canvas on the screen (GUI px), the top bar's band and whether the layout moved below it
		BoardBox = if self._boardBox ~= nil then { x = self._boardBox.x, y = self._boardBox.y, w = self._boardBox.w, h = self._boardBox.h } else nil,
		Band = self._band or 0,
		Cleared = self._cleared == true,
		ContentTop = self._contentTop,
		Scroll = scroll,
		MaxScroll = if touch and G ~= nil then G.maxScroll else 0,
		ContentW = if touch and G ~= nil then G.contentW else nil,
		Strip = if touch then { Top = self._strip.y, Bottom = self._strip.y + self._strip.h } else nil,
		Page = { CanvasH = if touch then 0 else PH * self._px, ScrollingEnabled = self.Page.ScrollingEnabled, Visible = self.Page.Visible },
		Gliding = self._glide ~= nil or self._gy ~= nil,
		Row = self._row.Visible,
		ScrollingEnabled = self._row.ScrollingEnabled,
		Edges = { Left = math.max(self._edgeA[1], 0), Right = math.max(self._edgeA[2], 0) },
		Glyph = self._glyph ~= nil and self._glyph.Visible,
		TouchAreas = areas,
		CardParts = cards,
		Adopted = adopted,
		Texts = copy(self._texts),
		Buttons = copy(self._buttons),
		Missing = copy(self._missing),
		Placed = placed,
		Applied = self._applied,
		Destroyed = self._destroyed,
	}
end

function ShopLayout.Destroy(self: any)
	if self._destroyed then
		return
	end
	self:_restore() -- the sections come out of the row (and the cards get the binder's boxes) before it goes
	self._destroyed = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for area in self._areas do
		area:Destroy()
	end
	table.clear(self._areas)
	for _, part in { self._row, self._edgeL, self._edgeR, self._bar, self._glyph } do
		if part ~= nil then
			part:Destroy()
		end
	end
	local page, p0 = self.Page, self._page0
	if page.Parent ~= nil then
		page.CanvasSize = p0.CanvasSize
		page.ScrollingEnabled = p0.ScrollingEnabled
		page.CanvasPosition = p0.CanvasPosition
	end
	self._glyph = nil
	self._G, self._k = nil, nil
	self._gy, self._drag = nil, nil
end

return ShopLayout
