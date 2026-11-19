--!strict
--[[
	ShopLayout — where every part of the FinalShop screen sits on each device (Shop build, 2026-11-04;
	reference/shop/build/CONTRACT.md §4.4; reference/shop/PLAN.md §6, M10, M11, E8). User request 2026-11-04: "Look at
	the entire plan and implement it into Studio ... make sure its scaled for all devices Mobile, Console, and PC".
	Every number is the plan preview's (reference/shop/preview/shop.js: BOARD and touchGeom), which the user approved
	in the videos (scaling.mp4, phone.mp4, console.mp4).

	Modes (ShopLayout.modeFor, pure):
	  Board    PC 16:9 and anything narrower: the importer's Board exactly (the 1920 x 1080 design centred,
	           scale = min(W / 1920, H / 1080))
	  Wide     wider than 16:9 (D13): the board stays centred; Left (BACK) pins to the left edge, Right (coins / gems)
	           to the top right
	  Console  a TV (ten-foot): the board x0.92 inside the title-safe area, a B glyph on BACK
	  Tablet   touch, >= 500 px tall: the touch row x1.3 on an 800-tall canvas (k = 800 / H; an iPad = 1067 x 800)
	  Phone    touch, < 500 px tall (D12): the touch row on a 507-tall canvas (k = 507 / H; 844 x 390 pt = 1097 x 507)
	The B glyph also shows on BACK in the board modes while a gamepad drives the screen (as FinalSettings' pad glyphs).

	Touch modes re-flow the template's own parts (nothing is copied) into one row that scrolls sideways: the Featured
	card, DAILY DEALS and CURRENCY PACKS (and the green splats behind them) move into a ScrollingFrame "Row" between
	the counters and BACK. Fingers scroll it natively (Roblox's touch momentum, as FinalSettings' list); every scroll
	the screen makes itself (ScrollTo: M8's scroll to the packs, focus) glides ShopMotion.T.Scroll (0.52 s Cubic Out,
	up to MaxTime 0.70 s for the longest). Soft ends (E8): EdgeLeft / EdgeRight, the background colour faded in by a
	UIGradient where the row hides cards; a thin ScrollBar under the row. Each "+" grows to a 44 pt hit box while its
	picture (its Art child) keeps its size; a "+" that draws its own picture gets an invisible TouchArea sibling
	instead (:TouchAreas() / opts.OnTouchArea). On a phone shorter than 390 pt the 18.2 px texts
	and the 58 px buttons grow just enough to stay >= 14 pt / >= 44 pt (PLAN §6's minimums). Roblox's top bar keeps
	the canvas' top-left 56 px (the row starts at 58).

	API (CONTRACT §4.4, plus helpers):
	  ShopLayout.modeFor(viewport: Vector2, device: string?, insets: Insets?) -> Mode        (pure; insets.TenFoot)
	  ShopLayout.touchGeom(W, H, kind) -> table    the preview's touchGeom in canvas px (kind "Phone" | "Tablet")
	  ShopLayout.canvasK(mode, viewport) -> number?  canvas px per GUI px on touch (507 / H, 800 / H)
	  ShopLayout.new(screen: Frame, opts?) -> Layout   opts: { Device?, GetDevice?, TenFoot?, Viewport?, Insets?,
	                                                   Motion?, OnTouchArea? }
	  layout:Apply(mode?) -> Mode      lays the screen out (mode forced; else the ScreenGui's ForceLayout; else modeFor)
	  layout:Mode() -> Mode
	  layout:Rest(part) -> (UDim2, UDim2)  the part's rest Position / Size in this mode: animate relative to it, and
	                                   read it again after every Apply
	  layout:Px() -> number            GUI px per layout px (the board's scale, x0.92 on a TV; 1 / k on touch): the
	                                   motion distances' unit
	  layout:Box(part) -> Box?         the part's rest box { x, y, w, h } in layout px (design px on the board modes,
	                                   canvas px on touch, the row unscrolled)
	  layout:ScrollTo(target, time?) -> number   target: canvas px | "Start" | "Featured" | "Deals" | "Packs" | "End" |
	                                   a GuiObject in the row (scrolled into view); returns the scroll it glides to
	  layout:Step(dt)                  the scroll glide, the soft ends and the bar (touch); nothing else moves here
	  layout:SetDevice(device)         "MouseKeyboard" | "Gamepad" | "Touch" | "Console" (nil = opts again); re-applies
	  layout:SetViewport(view?)        a preview size (nil = the screen's own)
	  layout:TouchAreas() -> { [GuiButton]: GuiButton }   each "+" TouchArea -> the PlusBtn it stands for
	  layout:Inspect() -> table        Mode, Device, View, K, Px, Canvas, Scroll, MaxScroll, Texts / Buttons (pt), ...
	  layout:Destroy()                 puts the template back (Board, authored boxes, parents) and removes its parts
	Every runtime part carries the attribute ShopLayoutPart = true and is not Archivable. After creating a part it never
	writes its transparency (the binder's fades own them): the soft ends fade through their UIGradient. FitLine labels
	it resizes get the new box as their "BaseSize" and UiScale.FitLine (UiScreens' FitLine watch would snap them back
	otherwise: the FinalSettings touch-header bug, 2026-11-02). It connects nothing but opts.OnTouchArea.
	Owner: Shop build, session shop-layout (reference/shop/build/layout/CHANGES.md).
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
-- Roblox's top bar (2026-11-04, the lead: LobbyLayout.spec's shop audit moves into Shop/ShopLayout): nothing but the
-- right half (the coins / gems, level with the bar in the user's Figma) sits under it. A layout whose content would
-- reach under the bar fits below it instead, as Common.fitTopbar's Root mode did for the old shop: the board fits in
-- the screen below the bar (its bottom edge stays); the touch row starts below the bar and the canvas scales to the
-- height left. 1080p, 21:9, 4K, TVs and tablets never need it; a phone does when the bar is taller than 44.6 pt
-- (the plan kept the canvas' top-left 56 px for it). The bar = opts.Insets.Top, else GuiService:GetGuiInset().Y.
-- ClearTopbar = false (or the gui attribute ClearTopbar = false) keeps the plan's layouts as approved.
ShopLayout.Topbar = 58 -- GUI px: the bar at its tallest (LobbyLayout.spec's TOPBAR), when the engine can't say
ShopLayout.ClearTopbar = true
ShopLayout.Attribute = "ShopLayoutPart"
ShopLayout.Modes = table.freeze({ "Board", "Console", "Wide", "Tablet", "Phone" })

local DW, DH = ShopLayout.DesignW, ShopLayout.DesignH
local FREDOKA_K = 1.155 -- a FredokaOne line box is 1.155 x the Figma size tall (PLAN §3; the importer)
local MONTSERRAT_K = 1.219
-- BOARD numbers the touch layout scales the template's own boxes from (reference/shop/preview/shop.js BOARD)
local BEHIND = { { 190, 190 }, { 104, 104 }, { 159, 150 } } -- Splats Behind 1613:47, design w x h
local BEHIND_NAMES = { "SplatTopLeft", "SplatTopRight", "SplatBottomRight" }
local ON_BORDER = 120 -- Splats On Border 1613:51 (the Featured card's border splat)
local CLOCK = 19.76 -- the timer's clock
local COUNT_FS = 30 -- the coins / gems number's Figma size
-- the counters' and the -30 % sticker's BOARD boxes (w, h): the touch spots scale each part's own board box by
-- touch / BOARD, centred, since the importer's boxes carry strokes and the gem's 15° turn (the preview's 61 = its turned box)
local COUNTER = {
	Coins = { Icon = { 49.5, 49.5 }, Holder = { 192.4, 42.9 }, PlusBtn = { 34.7, 34.7 } },
	Gems = { Icon = { 61, 61 }, Holder = { 193.3, 43.1 }, PlusBtn = { 34.4, 34.4 } },
}
local DISC = { 80, 32 }
local SECTIONS = { "SplatsBehind", "Featured", "DailyDeals", "CurrencyPacks" } -- what scrolls on touch

local function requireQuiet(module: Instance?): any
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	return if ok then result else nil
end

-- Client.UI.UiScale (its FitLine text fitter) and the sibling ShopMotion (T.Scroll, ease, colours); both optional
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

-- decoration that may run under the top bar by design: the green ink splats (Splats Behind / On Border), the price
-- splats, anything marked LayoutDecor (LobbyLayout.spec's rule), the soft ends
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

-- GUI px per design px on the board modes (the board fits the screen; x0.92 on a TV)
function ShopLayout.boardScale(mode: string, viewport: Vector2): number
	local s = math.min(viewport.X / DW, viewport.Y / DH)
	return if mode == "Console" then s * ShopLayout.ConsoleScale else s
end

--[[
	The preview's touchGeom (reference/shop/preview/shop.js lines 121-160), number for number: a W x H canvas, kind
	"Phone" (u = 1) or "Tablet" (u = 1.3). Boxes are { x, y, w, h }; text boxes add the size as [5]; splats are
	{ cx, cy, w, h, turn }. The Featured card's parts are relative to its box, a card's to its plate; everything else
	is canvas px, the row's content unscrolled. Extra fields: dx0 / px0 (the deals' / packs' left edges), blockW, fk.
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
	local fw, fh = 392 * u, 366 * u
	local fk = fw / 871.7
	local cw, ch = 220 * u, 300 * u
	local gap = 12 * u
	local fx0 = X(14)
	local dx0 = fx0 + fw + 26 * u
	local blockW = 3 * cw + 2 * gap
	local px0 = dx0 + blockW + 26 * u
	local contentW = px0 + blockW + 14 * u
	local cardsTop = Y(104)
	local function card(bx: number, i: number): any
		return { box = { bx + i * (cw + gap), cardsTop, cw, ch }, name = { 0, 183 * u, cw, 24 * u }, sub = { 0, 207 * u, cw, 21 * u }, tag = { 8 * u, 9 * u } }
	end
	local kx, ky = cw / 258.39, ch / 345.12
	local bs = (58 * u) / 51.5
	local fs2 = (58 * u) / 70
	local ok = (18.2 * u) / 20.6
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
		W = W,
		H = H,
		contentW = contentW,
		maxScroll = math.max(0, contentW - W),
		stripY = { Y(58), Y(434) },
		dx0 = dx0,
		px0 = px0,
		blockW = blockW,
		behind = {
			{ dx0 - 6 * u, Y(98), 110 * u, 110 * u, -18 },
			{ px0 + blockW - 4 * u, Y(118), 76 * u, 76 * u, 0 },
			{ px0 + blockW - 18 * u, Y(400), 100 * u, 94 * u, 10 },
		},
		F = {
			box = { fx0, Y(62), fw, fh },
			art = { -16 * fk, -6 * fk, 903 * fk, 846 * fk },
			fk = fk,
			tag = { box = { 12 * u, 16 * u, 132 * u, 30 * u }, fs = 18.2 * u },
			name = { 14 * u, 52 * u, 240 * u, 40 * u, 34 * u },
			sub = { 14 * u, 94 * u, 240 * u, 22 * u, 18.2 * u },
			rarity = { box = { 12 * u, 122 * u, 132 * u, 30 * u }, fs = 18.2 * u },
			incl = { 14 * u, 160 * u, 190 * u, 46 * u, 18.2 * u },
			timer = { pill = { 12 * u, 318 * u, 176 * u, 38 * u }, clock = { 24 * u, 328 * u, 18 * u }, lab = { 48 * u, 318 * u, 136 * u, 38 * u, 18.2 * u } },
			oldTag = { c = { 340 * u, 283 * u }, w = 62.4 * ok, h = 25 * ok, fs = 18.2 * u, k = ok },
			buy = { box = { 212 * u, 296 * u, 168 * u, 58 * u }, fs = 27 * u, k = fs2 },
			disc = { box = { 167 * u, 279.6 * u, 70 * u, 28 * u }, fs = 18.2 * u, lab = { 35 * u, 14 * u } },
			onBorder = { 844 * fk, 603 * fk - 40 * u, 120 * fk * 1.2, 120 * fk * 1.2, -40 },
		},
		heads = {
			deals = { box = { dx0, Y(62), 220 * u, 32 * u }, fs = 18.2 * u },
			packs = { box = { px0, Y(62), 220 * u, 32 * u }, fs = 18.2 * u },
		},
		refresh = { dx0 + blockW - 230 * u, Y(62), 230 * u, 32 * u, 18.2 * u },
		cards = { deals = { card(dx0, 0), card(dx0, 1), card(dx0, 2) }, packs = { card(px0, 0), card(px0, 1), card(px0, 2) } },
		card = {
			face = { 3.8 * kx, 4.1 * ky, 250.73 * kx, 336.88 * ky },
			item = { (cw - 141.48 * kx) / 2, 52 * u, 141.48 * kx, 149.34 * kx },
			buy = { box = { 22 * u, 228 * u, 176 * u, 58 * u }, k = bs },
			kx = kx,
			ky = ky,
		},
		nameFs = 19.5 * u,
		subFs = 18.2 * u,
		buyFs = 26 * u,
		tagFs = 18.2 * u,
		tagScale = 1.12 * u,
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
-- every part a mode moves, by its path under the Board (CONTRACT §3)
local PATHS: { string } = {
	"SplatsBehind", "SplatsBehind.SplatTopLeft", "SplatsBehind.SplatTopRight", "SplatsBehind.SplatBottomRight",
	"Featured", "Featured.SplatOnBorder", "Featured.FeaturedTag", "Featured.FeaturedTag.Label", "Featured.Title",
	"Featured.Subtitle", "Featured.RarityTag", "Featured.RarityTag.Label", "Featured.Includes", "Featured.Timer",
	"Featured.Timer.Pill", "Featured.Timer.Clock", "Featured.Timer.Label", "Featured.Price", "Featured.Price.BuyBtn",
	"Featured.Price.BuyBtn.Splat", "Featured.Price.BuyBtn.Label", "Featured.Price.OldPrice", "Featured.Price.Discount",
	"Featured.Price.Discount.Label",
	"DailyDeals", "DailyDeals.Header", "DailyDeals.Header.Label", "DailyDeals.Refresh",
	"CurrencyPacks", "CurrencyPacks.Header", "CurrencyPacks.Header.Label",
	"Left", "Left.BackBtn", "Left.BackBtn.Label",
	"Right", "Toast", "FlyLayer",
}
for _, section in { "DailyDeals", "CurrencyPacks" } do
	for i = 1, 3 do
		local c = section .. ".Card" .. i
		for _, sub in { "", ".Face", ".Face.Item", ".Tag", ".Tag.Label", ".Name", ".Sub", ".BuyBtn", ".BuyBtn.Splat", ".BuyBtn.Label" } do
			table.insert(PATHS, c .. sub)
		end
	end
end
for _, which in { "Coins", "Gems" } do
	for _, sub in { "", ".Icon", ".Holder", ".Count", ".PlusBtn", ".Gain" } do
		table.insert(PATHS, "Right." .. which .. sub)
	end
end
ShopLayout.Paths = table.freeze(PATHS)

type Rec = {
	Parent: Instance?,
	Position: UDim2,
	Size: UDim2,
	AnchorPoint: Vector2,
	ZIndex: number,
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

function ShopLayout.new(screen: GuiObject, opts: { [string]: any }?): any
	assert(typeof(screen) == "Instance" and screen:IsA("GuiObject"), "ShopLayout.new: screen must be the template's Screen frame")
	local board = screen:FindFirstChild("Board")
	assert(board ~= nil and board:IsA("GuiObject"), "ShopLayout.new: Screen.Board is missing")
	local o = opts or {}
	local self = setmetatable({}, ShopLayout) :: any
	self.Screen = screen
	self.Board = board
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
	self._scroll = 0
	self._written = nil
	self._glide = nil
	self._applied = 0
	self._destroyed = false
	self._auth = {} :: { [Instance]: Rec } -- the template's own boxes (taken once, here)
	self._design = {} :: { [Instance]: Box } -- each part's authored box in its parent, design px
	self._rest = {} :: { [Instance]: { UDim2 } } -- the current mode's rest of every part it placed
	self._touched = {} :: { [Instance]: boolean } -- parts written since the last restore
	self._p = {} :: { [string]: GuiObject } -- the named parts (PATHS), resolved once
	self._texts = {}
	self._buttons = {}
	self._missing = {}
	self._areas = {} :: { [GuiButton]: GuiButton }
	self._connections = {} :: { RBXScriptConnection }
	self._edgeA = { -1, -1 }
	self:_snapshot()
	self:_build()
	return self
end

-- the template's authored layout (once): every GuiObject's parent / box / ZIndex, FitLine BaseSize, the 16:9 lock
function ShopLayout._snapshot(self: any)
	for _, d in self.Screen:GetDescendants() do
		if d:IsA("GuiObject") and d:GetAttribute(ShopLayout.Attribute) ~= true then
			local base = d:GetAttribute("BaseSize")
			local fit = d:IsA("TextLabel") and (d:GetAttribute("FitLine") == true or typeof(base) == "UDim2")
			self._auth[d] = {
				Parent = d.Parent,
				Position = d.Position,
				Size = if fit and typeof(base) == "UDim2" then base else d.Size,
				AnchorPoint = d.AnchorPoint,
				ZIndex = d.ZIndex,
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
		BaseSize = nil,
		FitLine = false,
	}
	self._aspect = self.Board:FindFirstChildOfClass("UIAspectRatioConstraint")
	-- each part's box in its parent (design px); and the board's content top: the topmost part that draws, shows at
	-- rest and must stay clear of Roblox's top bar (not the coins / gems, not decor)
	local right = self.Board:FindFirstChild("Right")
	local top = math.huge
	local function walk(node: Instance, ay: number, pw: number, ph: number, counted: boolean)
		for _, child in node:GetChildren() do
			local rec = self._auth[child]
			if rec ~= nil then
				local b = boxOf(rec.Position, rec.Size, rec.AnchorPoint, pw, ph)
				self._design[child] = b
				local keep = counted and child ~= right and (child :: GuiObject).Visible and not ShopLayout.isDecor(child)
				if keep and draws(child) then
					top = math.min(top, ay + b.y)
				end
				walk(child, ay + b.y, b.w, b.h, keep)
			end
		end
	end
	walk(self.Board, 0, DW, DH, true)
	self._contentTop = if top < math.huge then top else 0
	for _, path in PATHS do
		local node: Instance? = self.Board
		for name in string.gmatch(path, "[^%.]+") do
			node = if node ~= nil then node:FindFirstChild(name) else nil
		end
		if node ~= nil and node:IsA("GuiObject") then
			self._p[path] = node
		end
	end
end

-- the parts the template doesn't have: the Row, the soft ends, the bar, the B glyph, the "+" touch areas
function ShopLayout._build(self: any)
	local board = self.Board
	local z = math.huge
	for _, name in SECTIONS do
		local part = self._p[name]
		if part ~= nil then
			z = math.min(z, part.ZIndex)
		end
	end
	if z == math.huge then
		z = 1
	end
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

	-- the thin bar under the row (white 50 % x 0.8, the preview's)
	local bar = frame("ScrollBar", board)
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

	-- a "+" that draws its own picture gets an invisible 44 pt touch area (touch only): a sibling just behind it, so a
	-- tap on the tile itself still reaches the PlusBtn; taps around it reach the area (the binder wires :TouchAreas())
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

-- every part back to the template's own parent / box / ZIndex; the 16:9 lock back; the runtime parts hidden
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
	table.clear(self._touched)
	table.clear(self._rest)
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

-- Board / Wide / Console: the importer's board (x0.92 on a TV); Wide pins Left / Right to the screen's edges (D13)
function ShopLayout._board(self: any, mode: string, view: Vector2)
	local board = self.Board
	self._k, self._G = nil, nil
	self._W, self._H = DW, DH
	self._scroll, self._glide = 0, nil
	-- the frame the 16:9 board fits in (GUI px): the screen (x0.92 on a TV); below Roblox's top bar when the board's
	-- content would reach under it, i.e. start less than half a px below the bar (the audit's rule: at 720p the
	-- Featured art starts at 58.9 px, under a 58 px bar, and stays put) (the frame's bottom edge stays)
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
	if mode == "Wide" then
		local shift = math.max(0, (view.X / (DW * px) - 1) / 2) -- the side margin, in board widths
		for name, sign in { Left = -1, Right = 1 } do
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
			local p, s = udims(glyph.AnchorPoint, box(bd.x + bd.w + 14, bd.y + 20, 44, 44), ld.w, ld.h)
			glyph.Position, glyph.Size = p, s
		end
		glyph.Visible = mode == "Console" or self._deviceKind == "Gamepad"
	end
end

-- Phone / Tablet: the preview's touchGeom; the sections move into the Row and every part takes its touch box
function ShopLayout._touch(self: any, mode: string, view: Vector2)
	local k = ShopLayout.canvasK(mode, view) :: number
	local H = if mode == "Phone" then ShopLayout.PhoneCanvasH else ShopLayout.TabletCanvasH
	-- the row's top (canvas px, the preview's Y(58)) clear of Roblox's top bar: else the canvas starts higher than
	-- the screen's top by what the bar needs and scales to the height left below it (the bottom edge stays)
	local rowTop = if mode == "Phone" then 58 else 118 - 4 * 1.3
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

	local function place(part: GuiObject?, b: Box, pw: number, ph: number)
		if part == nil then
			return
		end
		local p, s = udims(part.AnchorPoint, b, pw, ph)
		self:_set(part, p, s)
	end
	-- a one-line label (lines = 2: wrapped, top-aligned) of font fs (>= 14 pt) in the box b, aligned like the label;
	-- as the importer: the line box is the font's factor x fs tall and the box's width x 1.06 + 4
	-- (maxBottom: a grown text never runs into what sits under it: it moves up just enough; maxRight: the box ends there
	-- at most, so a long text shrinks to stay inside the shape it sits in, e.g. "ENDS IN 13D 09H" in its pill)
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
	-- a part centred on its touch spot b, its own board box scaled by touch / BOARD (wh = its BOARD w, h)
	local function scaled(part: GuiObject?, b: Box, wh: { number }): Box
		local d = if part ~= nil then D[part] else nil
		if d == nil then
			return b
		end
		return centred(b.x + b.w / 2, b.y + b.h / 2, d.w * b.w / wh[1], d.h * b.h / wh[2])
	end
	-- a price button: its box, its yellow splat (scaled with the button's height about its corner), its label
	local function buy(path: string, b: Box, pw: number, ph: number, fs: number)
		local btn = P[path]
		if btn == nil then
			self:_miss(path)
			return
		end
		place(btn, b, pw, ph)
		button(path, b)
		local d = D[btn]
		local splat = P[path .. ".Splat"]
		local sd = if splat ~= nil then D[splat] else nil
		if splat ~= nil and sd ~= nil and d ~= nil and d.h > 0 then
			local r = b.h / d.h
			place(splat, box(sd.x * r, sd.y * r, sd.w * r, sd.h * r), b.w, b.h)
		end
		text(P[path .. ".Label"], box(0, 0, b.w, b.h), fs, b.w, b.h, nil, path .. ".Label")
	end

	-- the Board is the whole canvas (no 16:9 lock), from `top` down to the screen's bottom
	local board = self.Board
	if self._aspect ~= nil then
		self._aspect.Parent = nil
	end
	do
		local p, s = udims(board.AnchorPoint, self._boardBox, view.X, view.Y)
		self:_set(board, p, s)
	end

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
	-- the row (live bug 2026-11-05: Y = 1 drew an 800-tall canvas in a 489-tall row, so the cards and the Featured card
	-- drew 1.64x too tall, their names / prices clipped, their texts grown past their tags)
	row.CanvasSize = UDim2.fromScale(CW / W, RH / H)
	row.ScrollingEnabled = G.maxScroll > 0
	row.Visible = true
	for _, name in SECTIONS do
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

	-- the green splats behind the cards: the whole row; each at its touch spot, sized from its board size
	local sb = P.SplatsBehind
	if sb ~= nil then
		place(sb, box(0, 0, CW, RH), CW, RH)
		for i, name in BEHIND_NAMES do
			local splat = P["SplatsBehind." .. name]
			local d = if splat ~= nil then D[splat] else nil
			if splat ~= nil and d ~= nil then
				local g = G.behind[i]
				place(splat, centred(g[1], g[2] - strip.y, d.w * g[3] / BEHIND[i][1], d.h * g[4] / BEHIND[i][2]), CW, RH)
			end
		end
	end

	-- the Featured card (its art scales with the card: the design x fk on both axes)
	local F = G.F
	local fb = arr(F.box)
	local fw, fh = fb.w, fb.h
	place(P.Featured, inRow(fb), CW, RH)
	do
		local splat = P["Featured.SplatOnBorder"]
		local d = if splat ~= nil then D[splat] else nil
		if splat ~= nil and d ~= nil then
			local r = F.onBorder[3] / ON_BORDER
			place(splat, centred(F.onBorder[1], F.onBorder[2], d.w * r, d.h * r), fw, fh)
		end
	end
	for _, t in { { "Featured.FeaturedTag", F.tag }, { "Featured.RarityTag", F.rarity } } do
		local tb = arr(t[2].box)
		place(P[t[1]], tb, fw, fh)
		text(P[t[1] .. ".Label"], box(0, 0, tb.w, tb.h), t[2].fs, tb.w, tb.h, nil, t[1] .. ".Label")
	end
	text(P["Featured.Title"], arr(F.name), F.name[5], fw, fh, nil, "Featured.Title")
	text(P["Featured.Subtitle"], arr(F.sub), F.sub[5], fw, fh, nil, "Featured.Subtitle")
	text(P["Featured.Includes"], arr(F.incl), F.incl[5], fw, fh, 2, "Featured.Includes")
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
	do -- the price block: R$ 2,500, the 3,600 tag on its top-right corner, the -30 % sticker on its top-left (11-04)
		local buyB = grow(arr(F.buy.box), "Top")
		local old = P["Featured.Price.OldPrice"]
		local od = if old ~= nil then D[old] else nil
		local oldB = if od ~= nil then centred(F.oldTag.c[1], F.oldTag.c[2], od.w * F.oldTag.k, od.h * F.oldTag.k) else buyB
		local discB = scaled(P["Featured.Price.Discount"], arr(F.disc.box), DISC)
		local U = union({ buyB, oldB, discB })
		place(P["Featured.Price"], U, fw, fh)
		buy("Featured.Price.BuyBtn", moved(buyB, -U.x, -U.y), U.w, U.h, F.buy.fs)
		if old ~= nil and od ~= nil then
			place(old, moved(oldB, -U.x, -U.y), U.w, U.h) -- its 3,600 and strike scale with it (the design x 18.2u / 20.6)
		end
		place(P["Featured.Price.Discount"], moved(discB, -U.x, -U.y), U.w, U.h)
		-- -30 % at the sticker's middle (the preview's lab = the middle of its 70 x 28 box)
		text(P["Featured.Price.Discount.Label"], box(0, discB.h / 2 - 13 * u, discB.w, 26 * u), F.disc.fs, discB.w, discB.h, nil, "Featured.Price.Discount.Label")
	end

	-- DAILY DEALS / CURRENCY PACKS: the header, REFRESH IN, three layered cards
	local function card(path: string, b: Box, pw: number, ph: number, slot: any)
		local c = P[path]
		if c == nil then
			self:_miss(path)
			return
		end
		place(c, b, pw, ph)
		local cd = D[c]
		local cw, ch = b.w, b.h
		-- the plate and the face (+ its art and shade) stretch with the card (touchGeom's face = the design x kx, ky);
		-- the item keeps its shape (x kx), centred, 52 px from the top
		local face = P[path .. ".Face"]
		local fd = if face ~= nil then D[face] else nil
		local item = P[path .. ".Face.Item"]
		local idd = if item ~= nil then D[item] else nil
		if face ~= nil and fd ~= nil and cd ~= nil and item ~= nil and idd ~= nil then
			local sx, sy = cw / cd.w, ch / cd.h
			local ft = box(fd.x * sx, fd.y * sy, fd.w * sx, fd.h * sy)
			local iw, ih = idd.w * sx, idd.h * sx
			place(item, box((cw - iw) / 2 - ft.x, G.card.item[2] - ft.y, iw, ih), ft.w, ft.h)
		end
		local tag = P[path .. ".Tag"]
		local td = if tag ~= nil then D[tag] else nil
		if tag ~= nil and td ~= nil then
			local tb = box(slot.tag[1], slot.tag[2], td.w * G.tagScale, td.h * G.tagScale)
			place(tag, tb, cw, ch)
			text(P[path .. ".Tag.Label"], box(0, 0, tb.w, tb.h), G.tagFs, tb.w, tb.h, nil, path .. ".Tag.Label")
		end
		-- the name and the sub line stay stacked above the price when the 14 pt / 44 pt floors grow them
		local buyB = grow(arr(G.card.buy.box), "Top")
		local subB = text(P[path .. ".Sub"], arr(slot.sub), G.subFs, cw, ch, nil, path .. ".Sub", buyB.y)
		text(P[path .. ".Name"], arr(slot.name), G.nameFs, cw, ch, nil, path .. ".Name", if subB ~= nil then subB.y else nil)
		buy(path .. ".BuyBtn", buyB, cw, ch, G.buyFs)
	end
	local function section(name: string, head: any, slots: { any }, refresh: { number }?)
		local sec = P[name]
		if sec == nil then
			self:_miss(name)
			return
		end
		local hb = arr(head.box)
		local list = { hb }
		for _, slot in slots do
			table.insert(list, arr(slot.box))
		end
		local rb = if refresh ~= nil then arr(refresh) else nil
		if rb ~= nil then
			table.insert(list, rb)
		end
		local U = union(list)
		place(sec, inRow(U), CW, RH)
		local hl = moved(hb, -U.x, -U.y)
		place(P[name .. ".Header"], hl, U.w, U.h)
		text(P[name .. ".Header.Label"], box(0, 0, hb.w, hb.h), head.fs, hb.w, hb.h, nil, name .. ".Header.Label")
		if rb ~= nil and refresh ~= nil then
			text(P[name .. ".Refresh"], moved(rb, -U.x, -U.y), refresh[5], U.w, U.h, nil, name .. ".Refresh")
		end
		for i, slot in slots do
			card(name .. ".Card" .. i, moved(arr(slot.box), -U.x, -U.y), U.w, U.h, slot)
		end
	end
	section("DailyDeals", G.heads.deals, G.cards.deals, G.refresh)
	section("CurrencyPacks", G.heads.packs, G.cards.packs, nil)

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
	-- hit box on the screen (its picture keeps its touch size), or keeps its size with a TouchArea behind it
	local groups: { [string]: any } = {}
	local all: { Box } = {}
	for _, pair in { { "Coins", G.cur.coin }, { "Gems", G.cur.gem } } do
		local name, cur = pair[1], pair[2]
		local base = "Right." .. name
		local ref = COUNTER[name]
		if P[base] ~= nil then
			local icon, holder, plus = P[base .. ".Icon"], P[base .. ".Holder"], P[base .. ".PlusBtn"]
			local ib, hb, nb = scaled(icon, arr(cur.icon), ref.Icon), scaled(holder, arr(cur.hold), ref.Holder), arr(cur.num)
			local vis = scaled(plus, arr(cur.plus), ref.PlusBtn) -- where the "+" picture sits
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
				-- the "+" is the 44 pt hit box; its Art keeps the touch size of the picture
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

	-- the toast: the bottom band right of BACK, its text >= 14 pt
	local toast = P.Toast
	if toast ~= nil then
		local d = D[toast]
		local x0 = bk.x + bk.w + 16 * u
		local cx, cy = (x0 + W - 14 * u) / 2, bk.y + bk.h / 2
		if d ~= nil and d.h > 0 then
			local f = math.max(0.663 * u, (FREDOKA_K * minText) / d.h)
			local w = math.min(d.w * f, W - x0 - 14 * u)
			place(toast, centred(cx, cy, w, d.h * f), W, H)
			local rec: Rec? = self._auth[toast]
			if rec ~= nil and rec.FitLine then
				self:_fit(toast, toast.Size)
			end
		end
	end
	place(P.FlyLayer, box(0, 0, W, H), W, H)

	-- the soft ends and the bar (their alpha / spot follow the scroll in Step)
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

------------------------------------------------------------------------------------------------------- scroll
function ShopLayout._writeCanvas(self: any)
	local row, k = self._row, self._k
	if k == nil then
		return
	end
	row.CanvasPosition = Vector2.new(self._scroll / k, 0)
	self._written = row.CanvasPosition.X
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

-- M11: scripted scrolls glide (T.Scroll, Cubic Out, 0.52 s .. MaxTime 0.70 s by distance); a finger takes over
function ShopLayout.ScrollTo(self: any, target: any, time: number?): number
	local G = self._G
	if G == nil or (self._mode ~= "Phone" and self._mode ~= "Tablet") then
		return 0
	end
	local max, u = G.maxScroll, G.u
	local to: number? = nil
	if type(target) == "number" then
		to = target
	elseif target == "Start" or target == "Featured" then
		to = 0
	elseif target == "Deals" then
		to = G.dx0 - 14 * u
	elseif target == "Packs" then
		to = G.px0 - 14 * u
	elseif target == "End" then
		to = max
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
	local spec = if type(self._motion) == "table" and type(self._motion.T) == "table" then self._motion.T.Scroll else nil
	local base = if type(spec) == "table" and type(spec.Time) == "number" then spec.Time else 0.52
	local longest = if type(spec) == "table" and type(spec.MaxTime) == "number" then spec.MaxTime else 0.70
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

function ShopLayout._ease(self: any, alpha: number): number
	local motion = self._motion
	if type(motion) == "table" and type(motion.ease) == "function" and type(motion.T) == "table" and type(motion.T.Scroll) == "table" then
		local ok, value = pcall(motion.ease, motion.T.Scroll, alpha)
		if ok and type(value) == "number" then
			return value
		end
	end
	return cubicOut(alpha)
end

function ShopLayout.Step(self: any, dt: number?)
	local d = if type(dt) == "number" and dt == dt and dt > 0 then math.min(dt, 0.25) else 0
	self._t += d
	local G, k = self._G, self._k
	if self._destroyed or G == nil or k == nil then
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
	if typeof(part) == "Instance" and part:IsA("GuiObject") then
		return part.Position, part.Size
	end
	return UDim2.new(), UDim2.new()
end

-- the part's rest box in layout px: design px on the board modes, canvas px on touch (the row unscrolled)
function ShopLayout.Box(self: any, part: Instance): Box?
	local chain: { GuiObject } = {}
	local node: Instance? = part
	while node ~= nil and node ~= self.Board do
		if node:IsA("GuiObject") then
			table.insert(chain, 1, node :: GuiObject)
		end
		node = node.Parent
	end
	if node ~= self.Board then
		return nil
	end
	local touch = self._mode == "Phone" or self._mode == "Tablet"
	local cur = box(0, 0, if touch then self._W else DW, if touch then self._H else DH)
	for _, n in chain do
		local parent = cur
		if n.Parent == self._row then
			parent = box(0, self._strip.y, self._CW, self._strip.h) -- the row's canvas, unscrolled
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
	return {
		Mode = self._mode,
		Device = self._deviceKind,
		View = { X = self._view.X, Y = self._view.Y },
		K = self._k,
		Px = self._px,
		Canvas = { W = self._W, H = self._H },
		-- the board / touch canvas on the screen (GUI px), the top bar's band and whether the layout moved below it
		BoardBox = if self._boardBox ~= nil then { x = self._boardBox.x, y = self._boardBox.y, w = self._boardBox.w, h = self._boardBox.h } else nil,
		Band = self._band or 0,
		Cleared = self._cleared == true,
		ContentTop = self._contentTop,
		Scroll = self._scroll,
		MaxScroll = if touch and G ~= nil then G.maxScroll else 0,
		ContentW = if touch and G ~= nil then G.contentW else nil,
		Strip = if touch then { Top = self._strip.y, Bottom = self._strip.y + self._strip.h } else nil,
		Gliding = self._glide ~= nil,
		Row = self._row.Visible,
		ScrollingEnabled = self._row.ScrollingEnabled,
		Edges = { Left = math.max(self._edgeA[1], 0), Right = math.max(self._edgeA[2], 0) },
		Glyph = self._glyph ~= nil and self._glyph.Visible,
		TouchAreas = areas,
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
	self:_restore() -- the sections come out of the row before it goes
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
	self._glyph = nil
	self._G, self._k = nil, nil
end

return ShopLayout
