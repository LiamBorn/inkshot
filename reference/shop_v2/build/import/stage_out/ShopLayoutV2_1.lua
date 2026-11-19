local f = game.ServerStorage:FindFirstChild("ShopV2ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ShopV2ImportStage"; f.Archivable = false; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("ShopLayoutV2")
if not v then v = Instance.new("StringValue"); v.Name = "ShopLayoutV2"; v.Archivable = false; v.Parent = f end
v.Value = [====[--!strict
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

	Board modes (M13): the page scrolls vertically. Page.CanvasSize = (1, 0, 0, 2160 x the window's scale) — Offset,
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
]====]
return "ShopLayoutV2 part 1/4: " .. #v.Value
