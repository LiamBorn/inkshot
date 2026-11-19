--!strict
--[[
	WeaponsFinalLayout — the FinalWeapons screen on every device (FinalWeapons build, wf-layout, 2026-11-04; plan
	reference/final_weapons/PLAN.md §6 + D14-D16; every number is the preview's: preview/finalweapons.js BOARD + touchGeom;
	API reference/final_weapons/build/layout/API.md; record build/layout/CHANGES.md).
	User (2026-11-04): "make sure its scaled for all devices Mobile, Console, and PC".

	Modes: "Desktop" | "Wide" | "Console" | "Tablet" | "Phone".
	  Desktop  your frame exactly (the 1920 x 1080 board, scale min(W / 1920, H / 1080)).
	  Wide     Desktop past 2 : 1. Edge pins (D16) from 16:9 on: BackBtn moves left, Coins / Gems right, by Pin board px,
	           so they keep their authored margins from the screen's edges; the board stays centred.
	  Console  the board x 0.92 (title-safe), no pins; pad glyph spots (Layout.glyphs).
	  Tablet / Phone  touch (D15): three columns on a touch canvas = the safe area / Unit (pt per canvas px): the cards
	           (3 across, they scroll), the gun + TEST + the side buttons in a row, the stats x 0.6 with short labels; the
	           phone drops the CUSTOMIZATION title. Phone Unit = min(H / 507, W / 901) (844 x 390 -> the plan's 1097 x 507),
	           Tablet Unit = min(H / 800, W / 1067) (1024 x 768 -> the plan's 1067 x 800). Phones narrower than 1097 canvas
	           px shrink the stats (x 0.5), the tabs and the side buttons a little instead of the text.
	"Layout px" = board px on the board modes, canvas px on touch.

	Pure (no instances): Layout.mode(viewport, input) · Layout.plan(mode, viewport?, opts?) · Layout.grid(mode, viewport?, opts?)
	  · Layout.inGrid(grid, min, size) · Layout.card(grid, index, selected?, scroll?) · Layout.spot(grid, index)
	  · Layout.scrollMax(grid, count) · Layout.cornerSplats(mode, count, viewport?, opts?) · Layout.glyphs(mode)
	  · Layout.glyphSize(mode, name) · Layout.toBoard(plan, box) · Layout.tabSplat(mode, viewport?) · Layout.testSplat(mode,
	  viewport?) · Layout.problems(plan).
	Instances: Layout.apply(final, mode, opts?) -> plan · Layout.restore(final) · Layout.input().
	apply() moves / sizes the Board's sections only (never texts, colours, ink, the binder's card looks; Visible only for
	Title on Phone and Stats.BorderSplat on touch). Each part it moves keeps its authored values in attributes (WFL_P
	Position, WFL_S Size or BaseSize, WFL_V / WFL_H Visible, WFL_M MaxTextSize, WFL_X TextXAlignment), written the first
	time; every apply starts from them, so it is idempotent and a board mode puts the frame back exactly. FitLine labels get
	BaseSize with their Size and are re-fitted through Client.UI.UiScale.FitLine (UiScreens' UiScale.Attach re-fits them from
	BaseSize on every resize: the FinalSettings touch lesson). In Edit, apply() refuses a `final` that would be saved
	(every ancestor Archivable) unless opts.AllowTemplate: preview on non-Archivable copies.
	(2026-11-04b, the lead: phone text >= 14 pt wins) Phone tabs are as wide as SECONDARY needs at 15.5 pt and 44 pt tall, so
	the name / kills / gun column starts under them; the cards' "Lvl" tags grow by plan.TagScale; Total Kills, the side
	buttons, TEST and BACK keep >= 14 pt text / >= 44 pt height on every phone.
	Owner: FinalWeapons build, wf-layout session (2026-11-04).
]]

local Layout = {}

export type Mode = "Desktop" | "Wide" | "Console" | "Tablet" | "Phone"
export type Box = { x: number, y: number, w: number, h: number }
export type Splat = { Center: Vector2, Size: Vector2, Rotation: number }
export type Grid = {
	Spots: { Vector2 },
	Card: Vector2,
	Selected: { Offset: Vector2, Size: Vector2 },
	RowStep: number,
	PerRow: number,
	View: Rect,
	Rows: number,
	Scale: number,
	Behind: { { number } },
	TagReach: number,
}
export type Plan = {
	Mode: Mode,
	Viewport: Vector2,
	Canvas: Vector2,
	Unit: number,
	BoardScale: number,
	Aspect: number,
	Pin: number,
	Touch: boolean,
	TitleShown: boolean,
	ShortLabels: boolean,
	Boxes: { [string]: Box },
	Text: { [string]: number },
	Grid: Grid,
	TopbarShift: number,
	TagScale: number,
	MinCardText: number,
	Skipped: boolean?,
}
export type PlanOptions = { Topbar: Vector2? }
export type ApplyOptions = {
	Viewport: Vector2?,
	Topbar: Vector2?,
	Insets: { Left: number, Top: number, Right: number, Bottom: number }?,
	AllowTemplate: boolean?,
}

Layout.Version = "2026-11-04c"
Layout.Modes = table.freeze({ "Desktop", "Wide", "Console", "Tablet", "Phone" })
Layout.BoardSize = Vector2.new(1920, 1080)
Layout.ConsoleScale = 0.92 -- PLAN §6: title-safe
Layout.PhoneHeight = 500 -- pt: a touch screen shorter than this is a phone
Layout.WideAspect = 2 -- Wide = Desktop past 2 : 1 (the pins start at 16:9)
Layout.TextFactor = 1.155 -- FredokaOne in Roblox = 1.155 x the preview's / Figma's size (PLAN §3)
Layout.PhoneCanvas = Vector2.new(1097, 507) -- the plan's phone (844 x 390 pt)
Layout.PhoneMinWidth = 901 -- the narrowest phone canvas before the whole canvas shrinks (iPhone SE 667 x 375)
Layout.TabletCanvas = Vector2.new(1067, 800) -- the plan's tablet (1024 x 768 pt)
Layout.TagReach = 245 -- card px: the right end of the widest Selected name tag from its slot corner (long names stretch it)
-- (2026-11-04, the lead's call on wf-specs' phone check: the plan's rule wins) touch text >= 14 pt, touch targets >= 44 pt
Layout.MinText = 14 -- pt
Layout.MinTouch = 44 -- pt
Layout.TabText = 15.5 -- pt: the phone tabs are made wide enough for SECONDARY at this size
local SECONDARY_EM = 5.075 -- FredokaOne's width of "SECONDARY" per px of TextSize (TextService, 2026-11-04)
local CARD_TAG_TEXT = 23.1 -- card px: the cards' "Lvl" tag text (the template's Tag.Label)
local KILLS_TEXT = 23.1 -- board px: Kills.Caption ("Total Kills:")
-- The size each mode is drawn for when no viewport is given.
Layout.DesignViewport = table.freeze({
	Desktop = Vector2.new(1920, 1080),
	Wide = Vector2.new(2560, 1080),
	Console = Vector2.new(1920, 1080),
	Tablet = Vector2.new(1024, 768),
	Phone = Vector2.new(844, 390),
})

local ATTR = table.freeze({
	P = "WFL_P",
	S = "WFL_S",
	V = "WFL_V",
	H = "WFL_H",
	M = "WFL_M",
	X = "WFL_X",
	AR = "WFL_AR",
})
local MAX_NAME = "WFL_Max" -- the UITextSizeConstraint apply() adds on touch (removed by a board mode)
local FIT_LINE = "FitLine"
local BASE_SIZE = "BaseSize"

local function R(x: number, y: number, w: number, h: number): Box
	return { x = x, y = y, w = w, h = h }
end

local function A(a: { number }): Box
	return { x = a[1], y = a[2], w = a[3], h = a[4] }
end

------------------------------------------------------------------------------------------------
-- The board (your Figma frame in board px from Base Color's corner; preview BOARD)
------------------------------------------------------------------------------------------------

local B = {
	-- (2026-11-08) your reworked grid: 175 x 175 cards, rows 203 apart from y 287; (2026-11-10) columns at x 72 / 272 / 472
	slots = {
		{ 72, 287 }, { 272, 287 }, { 472, 287 },
		{ 72, 490 }, { 272, 490 }, { 472, 490 },
		{ 72, 693 }, { 272, 693 }, { 472, 693 },
	},
	rowStep = 203,
	view = { 40, 268, 687, 690 }, -- the preview's gridClip (40, 268, 640, 690), widened to x 727 for the corner splats
	title = { 51, 136, 383, 62 }, -- (2026-11-10) y 136
	tabs = { { 72, 218 }, { 270, 218 }, { 431, 218 }, { 592, 218 } }, -- (2026-11-10) your updated spacing (room for the open tab's splats)
	tabSize = { 144, 46 },
	tabsBox = { 72, 217, 664, 47 },
	tabSplat = { 50.7, 241.6, 110, 5.2 }, -- centre, size, turn (your PRIMARY splat, Splats On Border 1646:3258)
	name = { 736, 74, 448, 91 }, -- (2026-11-08) the centre column is centred on the board now
	kills = { 835, 166, 250, 50 },
	art = { 710, 330, 500, 472 },
	test = { 1083, 970, 225, 80 }, -- PREVIEW
	testSplat = { 1045.3, 1010, 150, 5.2 }, -- behind the row: EDIT covers the part over it
	side = { 613, 970, 460, 80 }, -- FAVORITE | EDIT; (2026-11-10) the price splat (BUY) sits by the gun, outside this box
	stats = { 1366, 667, 498.2, 386 }, -- Panel Left + Panel Right
	statsAnchor = { 1864.2, 667 }, -- Panel Right's top-right corner (touch: at W - 14, py)
	coins = { 1414, 31, 218, 49.5 },
	coinsHold = { 1439.6, 34.3, 192.4, 42.9 },
	gems = { 1640, 24, 224, 61 },
	gemsHold = { 1670.7, 33.1, 193.3, 43.1 },
	back = { 17, 970, 265.29, 83.47 },
	toast = { 620, 892, 680, 58 }, -- (2026-11-10) under the price splat, above the bottom row
	passives = { 1350, 648, 526, 414 },
	-- your corner splats (Splats Behind 1655:47): w, h, turn, offset x, y in card px from the corner card
	behind = { { 110, 110, 12, 15, 11 }, { 159, 150, 10, -22, 38 }, { 130, 130, -18, 16, 22 } },
	-- console glyphs (preview): left, top, size in board px
	glyphs = {
		LB = { 20, 220, 42 },
		RB = { 745, 220, 42 }, -- (2026-11-10) right of ABILITY's new spot
		B = { 296.29, 990, 44 },
		Y = { 1282, 952, 40 },
		X = { 828, 954, 34 },
	},
}

local TOUCH_BEHIND = { { 70, 70, 12, -4, 5 }, { 92, 87, 10, -22, 30 }, { 80, 80, -18, 10, 14 } }
-- board px the stat panels' pictures reach past B.stats (left, top, right, bottom: the template's PanelLeft 1351.6, 663.2,
-- 307 x 412 and PanelRight 1619.7, 660.2, 259 x 400 include their shadows)
local STATS_PAD = { 14.4, 6.8, 14.5, 22.2 }
local SPOT_COUNT = 30 -- 10 rows (the Ink AK's 14 skins take 5)

------------------------------------------------------------------------------------------------
-- Modes
------------------------------------------------------------------------------------------------

local MODE_OF: { [string]: Mode } = {
	desktop = "Desktop",
	wide = "Wide",
	console = "Console",
	tablet = "Tablet",
	phone = "Phone",
}

local function normalize(mode: any): Mode
	local m = if type(mode) == "string" then MODE_OF[string.lower(mode)] else nil
	return m or "Desktop"
end
Layout.normalize = normalize

local function isTouch(mode: Mode): boolean
	return mode == "Tablet" or mode == "Phone"
end

-- The layout for a screen of `viewport` (the ScreenGui's AbsoluteSize: the safe area; pt on phones) and an input:
-- "Touch" -> Phone under 500 tall, else Tablet; "Gamepad" / "TenFoot" (/ "Console", "Pad") -> Console;
-- anything else ("KeyboardMouse", "Keyboard", "Mouse", nil) -> Wide past 2 : 1, else Desktop. Case-insensitive.
function Layout.mode(viewport: Vector2, input: string?): Mode
	local w, h = viewport.X, viewport.Y
	local i = if type(input) == "string" then string.lower(input) else ""
	if i == "touch" then
		return if h > 0 and h < Layout.PhoneHeight then "Phone" else "Tablet"
	elseif i == "gamepad" or i == "tenfoot" or i == "console" or i == "pad" or i == "controller" then
		return "Console"
	end
	if h > 0 and w / h > Layout.WideAspect then
		return "Wide"
	end
	return "Desktop"
end

-- The device right now, in Layout.mode's words (InputController's GetDevice() gives the same, minus TenFoot).
function Layout.input(): string
	local GuiService = game:GetService("GuiService")
	local UserInputService = game:GetService("UserInputService")
	local okTen, ten = pcall(function(): boolean
		return GuiService:IsTenFootInterface()
	end)
	if okTen and ten then
		return "TenFoot"
	end
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return "Touch"
	end
	if string.find(last.Name, "Gamepad") ~= nil then
		return "Gamepad"
	end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and not UserInputService.MouseEnabled then
		return "Touch"
	end
	return "KeyboardMouse"
end

------------------------------------------------------------------------------------------------
-- Grids
------------------------------------------------------------------------------------------------

local function boardGrid(): Grid
	local spots: { Vector2 } = {}
	for i = 1, SPOT_COUNT do
		if i <= #B.slots then
			spots[i] = Vector2.new(B.slots[i][1], B.slots[i][2])
		else
			-- past your nine: row 0's slots, a row step lower per row (the preview's slotOf)
			local s = B.slots[((i - 1) % 3) + 1]
			spots[i] = Vector2.new(s[1], s[2] + math.floor((i - 1) / 3) * B.rowStep)
		end
	end
	local v = B.view
	return {
		Spots = spots,
		Card = Vector2.new(175, 175),
		Selected = { Offset = Vector2.new(0, 0), Size = Vector2.new(175, 175) },
		RowStep = B.rowStep,
		PerRow = 3,
		View = Rect.new(v[1], v[2], v[1] + v[3], v[2] + v[4]),
		Rows = 3,
		Scale = 1,
		Behind = B.behind,
		TagReach = Layout.TagReach,
	}
end

------------------------------------------------------------------------------------------------
-- Plans
------------------------------------------------------------------------------------------------

local function emptyText(): { [string]: number }
	return {}
end

local function boardPlan(mode: Mode, viewport: Vector2): Plan
	local bs = math.min(viewport.X / 1920, viewport.Y / 1080)
	local console = mode == "Console"
	local scale = if console then Layout.ConsoleScale else 1
	local pin = 0
	if not console and bs > 0 then
		pin = math.max(0, (viewport.X / bs - 1920) / 2)
	end
	local boxes: { [string]: Box } = {
		Title = A(B.title),
		Tabs = A(B.tabsBox),
		Grid = A(B.view),
		ItemName = A(B.name),
		Kills = A(B.kills),
		Stage = A(B.art),
		TestBtn = A(B.test),
		Side = A(B.side),
		FavoriteBtn = R(0, 0, 225, 80),
		SkinsBtn = R(235, 0, 225, 80), -- EDIT
		PassivesBtn = R(0, 0, 225, 80), -- in FAVORITE's place in the skins view
		BuyBtn = R(426.911, -230.156, 183.371, 107.52), -- (2026-11-10) your yellow price splat by the gun (its tilted panel's bounds)
		Message = R(385.5, -78, 265, 26), -- under the price splat
		Stats = A(B.stats),
		StatsArt = R(
			B.stats[1] - STATS_PAD[1],
			B.stats[2] - STATS_PAD[2],
			B.stats[3] + STATS_PAD[1] + STATS_PAD[3],
			B.stats[4] + STATS_PAD[2] + STATS_PAD[4]
		),
		Coins = R(B.coins[1] + pin, B.coins[2], B.coins[3], B.coins[4]),
		Gems = R(B.gems[1] + pin, B.gems[2], B.gems[3], B.gems[4]),
		BackBtn = R(B.back[1] - pin, B.back[2], B.back[3], B.back[4]),
		Toast = A(B.toast),
		Passives = A(B.passives),
	}
	for i = 1, 4 do
		local t = B.tabs[i]
		boxes["Tab" .. i] = R(t[1] - B.tabsBox[1], t[2] - B.tabsBox[2], B.tabSize[1], B.tabSize[2])
	end
	return {
		Mode = mode,
		Viewport = viewport,
		Canvas = Layout.BoardSize,
		Unit = bs * scale,
		BoardScale = scale,
		Aspect = 16 / 9,
		Pin = pin,
		Touch = false,
		TitleShown = true,
		ShortLabels = false,
		Boxes = boxes,
		Text = emptyText(),
		Grid = boardGrid(),
		TopbarShift = 0,
		TagScale = 1,
		MinCardText = 0,
	}
end

local function touchPlan(mode: Mode, viewport: Vector2, opts: PlanOptions?): Plan
	local ph = mode == "Phone"
	local unit = if ph
		then math.min(viewport.Y / Layout.PhoneCanvas.Y, viewport.X / Layout.PhoneMinWidth)
		else math.min(viewport.Y / Layout.TabletCanvas.Y, viewport.X / Layout.TabletCanvas.X)
	if not (unit > 0) then
		unit = 1
	end
	local W, H = viewport.X / unit, viewport.Y / unit
	local pt = 1 / unit -- canvas px per pt
	-- phones narrower than the plan's canvas: the stats and the side buttons give a little room (t = 0 at 901 px)
	local t = if ph then math.clamp((W - Layout.PhoneMinWidth) / (Layout.PhoneCanvas.X - Layout.PhoneMinWidth), 0, 1) else 1
	local k = if ph then 0.6 else 0.72 -- cards
	local sk = if ph then 0.5 + 0.1 * t else 0.6 -- the stat panels
	local minText, minTouch = Layout.MinText + 0.5, Layout.MinTouch
	-- the tabs: wide enough for SECONDARY at TabText pt and at least 44 pt tall (the plan's 98 x 44 px were 12 / 34 pt)
	local tW = math.max(if ph then 98 else 104, SECONDARY_EM * Layout.TabText * 1.03 * pt + 14)
	local th = math.max(if ph then 44 else 46, minTouch * pt)
	local sideW = if ph then 120 + 25 * t else 145
	local sideH = math.max(56, minTouch * pt)
	local backH = math.max(58, minTouch * pt)
	local testH = math.max(64, minTouch * pt)
	local x0 = 20
	local cw, ch = 175 * k, 175 * k
	local gx, gy = if ph then 12 else 14, if ph then 12 else 16

	-- Roblox's top bar (its buttons at the top-left): the left column moves down until the tabs / title clear it
	local titleY, tabsY = 50, if ph then 62 else 108
	local first = if ph then tabsY else titleY
	local shift = 0
	local tb = opts and opts.Topbar
	if tb ~= nil and tb.X > 0 and tb.Y > 0 then
		local need = tb.Y / unit + 4
		if x0 < tb.X / unit + 4 and first < need then
			shift = need - first
		end
	end
	local tabsTop = tabsY + shift
	local tabsBottom = tabsTop + th
	local tabsRight = x0 + 4 * tW + 3 * 6

	-- the cards under the tabs: 3 across, as many rows as fit above BACK (the plan's 2 on a phone, 3 on a tablet); they scroll
	local back = R(14, H - (if ph then 12 else 16) - backH, 176, backH)
	local clipTop = tabsBottom + (if ph then 0 else 6)
	local y0 = clipTop + 16
	local rowStep = ch + gy
	local room = back.y - 6 - clipTop
	local rows = math.clamp(math.floor((room - 16) / rowStep), 1, 4)
	local pad = math.clamp(room - rows * rowStep, 16, 30)
	local spots: { Vector2 } = {}
	for i = 1, SPOT_COUNT do
		local c, r = (i - 1) % 3, math.floor((i - 1) / 3)
		spots[i] = Vector2.new(x0 + c * (cw + gx), y0 + r * rowStep + 4)
	end
	local slot3x = spots[3].X
	local reach = slot3x + cw -- (2026-11-08) no name tag past the card any more
	local viewRight = math.max(6 + x0 + 3 * cw + 2 * gx + 30, reach + 4)
	local view = R(6, clipTop, viewRight - 6, rows * rowStep + pad)

	-- the right column: your two stat panels x sk, Panel Right's top-right corner at (W - 14, py)
	local py = if ph then 140 else 200
	local stats = R(
		W - 14 - (B.statsAnchor[1] - B.stats[1]) * sk,
		py + (B.stats[2] - B.statsAnchor[2]) * sk,
		B.stats[3] * sk,
		B.stats[4] * sk
	)

	-- what the stat panels draw (with their shadows), and the top-right corner splat round the first row's last card
	local statsArt = R(
		stats.x - STATS_PAD[1] * sk,
		stats.y - STATS_PAD[2] * sk,
		stats.w + (STATS_PAD[1] + STATS_PAD[3]) * sk,
		stats.h + (STATS_PAD[2] + STATS_PAD[4]) * sk
	)
	local trW, trH = TOUCH_BEHIND[1][1], TOUCH_BEHIND[1][2]
	local trX = spots[3].X + cw + TOUCH_BEHIND[1][4] * k
	local trY = spots[3].Y + TOUCH_BEHIND[1][5] * k
	local splatTR = R(trX - trW / 2, trY - trH / 2, trW, trH)

	-- the centre column, between the cards (and the widest Selected name tag) and the stats; on a phone it starts under
	-- the tabs (they are wider than the plan's, so the name no longer fits beside them)
	local lc = reach + 8
	local rc = statsArt.x - 9
	local aw = math.max(120, math.min(if ph then 330 else 290, rc - lc))
	local cx0 = (if ph then 610 else 585) + (W - (if ph then Layout.PhoneCanvas.X else Layout.TabletCanvas.X)) / 2
	local lo = lc + aw / 2
	local cx = math.clamp(cx0, lo, math.max(lo, rc - aw / 2))
	-- Total Kills: its caption at least 14 pt, as far as the centre column allows (between the cards and the stats)
	local ks = math.max(0.8, minText / (KILLS_TEXT * unit))
	ks = math.max(0.5, math.min(ks, (cx - (view.x + view.w + 4)) / 125, (statsArt.x - 4 - cx) / 125))
	-- the name sits beside the tabs when it has room there (the plan's tablet), else the column starts under the tabs
	local besideTabs = cx - (tabsRight + 8) >= math.max(150, 125 * ks)
	local nameY = if besideTabs then (if ph then 66 else 110) else tabsBottom + 4
	local nameLeft, nameRight = 6, W - 14
	if nameY < tabsBottom then
		nameLeft = math.max(nameLeft, tabsRight + 8)
	end
	if nameY + 50 > clipTop then
		nameLeft = math.max(nameLeft, view.x + view.w + 4)
	end
	if nameY < splatTR.y + splatTR.h and nameY + 50 > splatTR.y then
		nameLeft = math.max(nameLeft, splatTR.x + splatTR.w + 4)
	end
	if nameY + 50 > statsArt.y then
		nameRight = math.min(nameRight, statsArt.x - 4)
	end
	local half = math.max(60, math.min(200, cx - nameLeft, nameRight - cx))
	local kills = R(cx - 125 * ks, nameY + (if ph then 52 else 58), 250 * ks, 50 * ks)
	local stageY = math.max(if ph then 160 else 216, kills.y + kills.h + 2)
	-- TEST and the side row under the gun, kept on the screen (the side row: its buttons, 6 px, the 26 px message line)
	local testY = math.max(if ph then 392 else 560, stageY + 130 + 8)
	testY = math.min(testY, H - 8 - (4 + sideH + 6 + 26))
	local stageH = math.max(100, math.min(if ph then 220 else 300, testY - 8 - stageY))

	-- (2026-11-08) the row as on PC: FAVORITE | EDIT under the gun (the coin pill across both on a locked item), PREVIEW at the right
	-- edge; "Not enough coins" under them
	local total = 2 * sideW + 10
	local side = R(cx - 105 - 10, testY + 4, total + 20, sideH + 6 + 26)

	-- coins and gems at the top right, your Figma groups x cs, holders on one line
	local cs = (if ph then 36 else 40) / 43
	local holdMid = (if ph then 8 else 12) + (if ph then 36 else 40) / 2
	local gems = R(
		W - 10 - B.gems[3] * cs,
		holdMid - (B.gemsHold[2] + B.gemsHold[4] / 2 - B.gems[2]) * cs,
		B.gems[3] * cs,
		B.gems[4] * cs
	)
	local coins = R(
		gems.x - 12 - B.coins[3] * cs,
		holdMid - (B.coinsHold[2] + B.coinsHold[4] / 2 - B.coins[2]) * cs,
		B.coins[3] * cs,
		B.coins[4] * cs
	)

	local toastW = 560
	local toastX = math.clamp(cx - toastW / 2, back.x + back.w + 10, math.max(back.x + back.w + 10, W - 6 - toastW))
	local boxes: { [string]: Box } = {
		Tabs = R(x0, tabsTop, tabsRight - x0, th),
		Grid = view,
		ItemName = R(cx - half, nameY, 2 * half, 50),
		Kills = kills,
		Stage = R(cx - aw / 2, stageY, aw, stageH),
		TestBtn = R(W - 14 - 210, testY, 210, testH),
		Side = side,
		FavoriteBtn = R(10, 0, sideW, sideH),
		SkinsBtn = R(20 + sideW, 0, sideW, sideH),
		PassivesBtn = R(10, 0, sideW, sideH),
		BuyBtn = R(10, 0, total, sideH),
		Message = R(0, sideH + 6, total + 20, 26),
		Stats = stats,
		StatsArt = statsArt,
		Coins = coins,
		Gems = gems,
		BackBtn = back,
		Toast = R(toastX, back.y + (back.h - 56) / 2, toastW, 56),
		TabSplat = R(math.max(0.075 * th, 0.8 * th - (x0 - 2)) - 0.8 * th, th / 2 - 0.8 * th, 1.6 * th, 1.6 * th),
		Passives = R(W - 14 - 380, if ph then 120 else 190, 380, 260),
	}
	if not ph then
		boxes.Title = R(20, titleY + shift, 420, 44)
	end
	for i = 1, 4 do
		boxes["Tab" .. i] = R((i - 1) * (tW + 6), 0, tW, th)
	end
	local f = Layout.TextFactor * unit
	local text: { [string]: number } = {
		-- every tab at one size: the plan's, or the size SECONDARY fits its tab at
		Tab = math.min((if ph then 18.5 else 19) * f, (tW - 14) * unit / (SECONDARY_EM * 1.03)),
		Title = 40 * f,
		Name = (if ph then 40 else 46) * f,
		Side = 21 * f,
		Buy = 30 * f,
		StatLabel = 18.5 * f,
		Message = 17 * f,
	}
	local grid: Grid = {
		Spots = spots,
		Card = Vector2.new(cw, ch),
		Selected = { Offset = Vector2.new(0, 0), Size = Vector2.new(175 * k, 175 * k) },
		RowStep = rowStep,
		PerRow = 3,
		View = Rect.new(view.x, view.y, view.x + view.w, view.y + view.h),
		Rows = rows,
		Scale = k,
		Behind = TOUCH_BEHIND,
		TagReach = Layout.TagReach,
	}
	return {
		Mode = mode,
		Viewport = viewport,
		Canvas = Vector2.new(W, H),
		Unit = unit,
		BoardScale = 1,
		Aspect = viewport.X / viewport.Y,
		Pin = 0,
		Touch = true,
		TitleShown = not ph,
		ShortLabels = true,
		Boxes = boxes,
		Text = text,
		Grid = grid,
		TopbarShift = shift,
		-- the cards' "Lvl" tags grow from their top-left corner by TagScale so their text is >= 14 pt; card text the binder
		-- fits (the Selected name tag) stays at least MinCardText card px (stretch the tag instead)
		TagScale = math.max(1, minText / (CARD_TAG_TEXT * k * unit)),
		MinCardText = minText / (k * unit),
	}
end

-- The whole layout of `mode` on a screen of `viewport` (default: the mode's design size) as data.
-- opts.Topbar = Vector2(width, height) of Roblox's top-left buttons in GUI px (touch only; nil / 0 = none).
function Layout.plan(mode: string, viewport: Vector2?, opts: PlanOptions?): Plan
	local m = normalize(mode)
	local vp = viewport or Layout.DesignViewport[m]
	if not (vp.X > 1 and vp.Y > 1) then
		vp = Layout.DesignViewport[m]
	end
	if isTouch(m) then
		return touchPlan(m, vp, opts)
	end
	return boardPlan(m, vp)
end

function Layout.grid(mode: string, viewport: Vector2?, opts: PlanOptions?): Grid
	return Layout.plan(mode, viewport, opts).Grid
end

-- Spot `index` (1-based) of a grid; past its list the rows keep their step.
function Layout.spot(grid: Grid, index: number): Vector2
	local spots = grid.Spots
	if index >= 1 and index <= #spots then
		return spots[index]
	end
	local base = spots[((index - 1) % grid.PerRow) + 1]
	return Vector2.new(base.X, base.Y + math.floor((index - 1) / grid.PerRow) * grid.RowStep)
end

-- A layout-px box as a child of the Grid frame (its box = grid.View after apply): centre position + size, Scale only.
function Layout.inGrid(grid: Grid, min: Vector2, size: Vector2): (UDim2, UDim2)
	local v = grid.View
	local w, h = math.max(v.Width, 1), math.max(v.Height, 1)
	return UDim2.fromScale((min.X - v.Min.X + size.X / 2) / w, (min.Y - v.Min.Y + size.Y / 2) / h),
		UDim2.fromScale(size.X / w, size.Y / h)
end

-- Card `index` inside the Grid: the rest card, or the Selected look (bigger, 11 px left of its slot); `scroll` = layout
-- px the grid has scrolled down.
function Layout.card(grid: Grid, index: number, selected: boolean?, scroll: number?): (UDim2, UDim2)
	local s = Layout.spot(grid, index)
	local min, size = s, grid.Card
	if selected then
		min, size = s + grid.Selected.Offset, grid.Selected.Size
	end
	return Layout.inGrid(grid, Vector2.new(min.X, min.Y - (scroll or 0)), size)
end

-- How far the grid can scroll for `count` cards (0 when every row shows).
function Layout.scrollMax(grid: Grid, count: number): number
	local rows = math.ceil(math.max(count, 0) / grid.PerRow)
	return math.max(0, (rows - grid.Rows) * grid.RowStep)
end

-- Your three corner splats round `count` cards of `grid` (PLAN §5d: they keep their offsets from the grid's corner cards),
-- layout px; {} for no cards.
function Layout.cornerSplatsOf(grid: Grid, count: number): { [string]: Splat }
	local out: { [string]: Splat } = {}
	if count < 1 then
		return out
	end
	local k, per = grid.Scale, grid.PerRow
	local cw, ch = grid.Card.X, grid.Card.Y
	local tr = Layout.spot(grid, math.min(per, count))
	local br = Layout.spot(grid, per * math.floor((count - 1) / per) + 2) -- (2026-11-08) your BR splat: under the last row's 2nd column
	local bl = Layout.spot(grid, per * math.floor((count - 1) / per) + 1)
	local O = grid.Behind
	out.TR = {
		Center = Vector2.new(tr.X + cw + O[1][4] * k, tr.Y + O[1][5] * k),
		Size = Vector2.new(O[1][1], O[1][2]),
		Rotation = O[1][3],
	}
	out.BR = {
		Center = Vector2.new(br.X + O[2][4] * k, br.Y + ch + O[2][5] * k),
		Size = Vector2.new(O[2][1], O[2][2]),
		Rotation = O[2][3],
	}
	out.BL = {
		Center = Vector2.new(bl.X + O[3][4] * k, bl.Y + ch + O[3][5] * k),
		Size = Vector2.new(O[3][1], O[3][2]),
		Rotation = O[3][3],
	}
	-- none past the left edge (the touch BL splat would start 7 px off the screen)
	for _, splat in out do
		local minX = splat.Size.X / 2 + 2
		if splat.Center.X < minX then
			splat.Center = Vector2.new(minX, splat.Center.Y)
		end
	end
	return out
end

function Layout.cornerSplats(mode: string, count: number, viewport: Vector2?, opts: PlanOptions?): { [string]: Splat }
	return Layout.cornerSplatsOf(Layout.grid(mode, viewport, opts), count)
end

-- Console pad glyph centres in Board Scale (AnchorPoint 0.5, 0.5): LB / RB beside the tabs, Y on TEST, X on SKINS,
-- B right of BACK. {} in every other mode.
function Layout.glyphs(mode: string): { [string]: UDim2 }
	local out: { [string]: UDim2 } = {}
	if normalize(mode) ~= "Console" then
		return out
	end
	for name, g in B.glyphs do
		out[name] = UDim2.fromScale((g[1] + g[3] / 2) / 1920, (g[2] + g[3] / 2) / 1080)
	end
	return out
end

function Layout.glyphSize(mode: string, name: string): UDim2
	local g = (B.glyphs :: any)[name]
	if normalize(mode) ~= "Console" or g == nil then
		return UDim2.new()
	end
	return UDim2.fromScale(g[3] / 1920, g[3] / 1080)
end

-- A layout-px box as a child of the Board: centre position + size (Scale).
function Layout.toBoard(plan: Plan, box: Box): (UDim2, UDim2)
	local c = plan.Canvas
	return UDim2.fromScale((box.x + box.w / 2) / c.X, (box.y + box.h / 2) / c.Y), UDim2.fromScale(box.w / c.X, box.h / c.Y)
end

-- The open tab's white splat inside its tab button: (centre, size, turn) in the button's Scale.
function Layout.tabSplat(mode: string | Plan, viewport: Vector2?): (UDim2, UDim2, number)
	local plan: Plan = if type(mode) == "table" then mode else Layout.plan(mode, viewport)
	if not plan.Touch then
		local s, t = B.tabSplat, B.tabs[1]
		local tw, th = B.tabSize[1], B.tabSize[2]
		return UDim2.fromScale((s[1] - t[1]) / tw, (s[2] - t[2]) / th), UDim2.fromScale(s[3] / tw, s[3] / th), s[4]
	end
	local tab, sp = plan.Boxes.Tab1, plan.Boxes.TabSplat
	return UDim2.fromScale((sp.x + sp.w / 2) / tab.w, (sp.y + sp.h / 2) / tab.h), UDim2.fromScale(sp.w / tab.w, sp.h / tab.h), 5.2
end

-- TEST's white splat inside TEST (your spot on the board; 140 px, 15 px in from its left end on touch).
function Layout.testSplat(mode: string | Plan, viewport: Vector2?): (UDim2, UDim2, number)
	local plan: Plan = if type(mode) == "table" then mode else Layout.plan(mode, viewport)
	if not plan.Touch then
		local s, t = B.testSplat, B.test
		return UDim2.fromScale((s[1] - t[1]) / t[3], (s[2] - t[2]) / t[4]), UDim2.fromScale(s[3] / t[3], s[3] / t[4]), s[4]
	end
	local t = plan.Boxes.TestBtn
	return UDim2.fromScale(-15 / t.w, 0.5), UDim2.fromScale(140 / t.w, 140 / t.h), 5.2
end

-- What is wrong with a plan's top-level boxes: a box off the canvas, or two that overlap (empty = none).
local SECTIONS = { "Title", "Tabs", "Grid", "ItemName", "Kills", "Stage", "TestBtn", "Side", "Stats", "StatsArt", "Coins", "Gems", "BackBtn" }
function Layout.problems(plan: Plan): { string }
	local out: { string } = {}
	local c = plan.Canvas
	-- on the board, the pins may take BACK / coins / gems past the board's edges: the screen is wider there
	local extra = plan.Pin
	local present: { string } = {}
	for _, name in SECTIONS do
		local b = plan.Boxes[name]
		if b ~= nil then
			table.insert(present, name)
			if b.x < -extra - 0.5 or b.y < -0.5 or b.x + b.w > c.X + extra + 0.5 or b.y + b.h > c.Y + 0.5 then
				table.insert(out, string.format("%s off the screen (%.1f, %.1f, %.1f, %.1f)", name, b.x, b.y, b.w, b.h))
			end
		end
	end
	for i = 1, #present do
		for j = i + 1, #present do
			local a, b = plan.Boxes[present[i]], plan.Boxes[present[j]]
			local pair = present[i] .. present[j]
			if pair ~= "StatsStatsArt" and a.x < b.x + b.w - 0.5 and b.x < a.x + a.w - 0.5 and a.y < b.y + b.h - 0.5 and b.y < a.y + a.h - 0.5 then
				table.insert(out, present[i] .. " overlaps " .. present[j])
			end
		end
	end
	return out
end

------------------------------------------------------------------------------------------------
-- Instances
------------------------------------------------------------------------------------------------

local uiScale: any = nil
local function fitLine(label: TextLabel)
	if uiScale == nil then
		local ok, module = pcall(function(): any
			local client = script.Parent and script.Parent.Parent and script.Parent.Parent.Parent
			local ui = client and client:FindFirstChild("UI")
			local source = ui and ui:FindFirstChild("UiScale")
			return if source ~= nil then require(source :: ModuleScript) :: any else nil
		end)
		uiScale = if ok and type(module) == "table" then module else false
	end
	if uiScale and type(uiScale.FitLine) == "function" then
		pcall(uiScale.FitLine, label)
	end
end

local function isFitLine(inst: Instance): boolean
	return inst:IsA("TextLabel") and inst:GetAttribute(FIT_LINE) == true
end

local function setSize(inst: GuiObject, size: UDim2)
	if isFitLine(inst) then
		inst:SetAttribute(BASE_SIZE, size)
		inst.Size = size
		fitLine(inst :: TextLabel)
	else
		inst.Size = size
	end
end

local function authoredPosition(inst: GuiObject): UDim2
	local p = inst:GetAttribute(ATTR.P)
	return if typeof(p) == "UDim2" then p else inst.Position
end

local function authoredSize(inst: GuiObject): UDim2
	local s = inst:GetAttribute(ATTR.S)
	if typeof(s) == "UDim2" then
		return s
	end
	if isFitLine(inst) then
		local base = inst:GetAttribute(BASE_SIZE)
		if typeof(base) == "UDim2" then
			return base
		end
	end
	return inst.Size
end

local function record(inst: GuiObject)
	if inst:GetAttribute(ATTR.P) == nil then
		inst:SetAttribute(ATTR.P, inst.Position)
	end
	if inst:GetAttribute(ATTR.S) == nil then
		inst:SetAttribute(ATTR.S, authoredSize(inst))
	end
end

-- An instance's authored box in board px (the template = your frame), composed from the Board down.
local function authoredBox(inst: GuiObject, board: Instance): Box
	local chain: { GuiObject } = {}
	local node: Instance? = inst
	while node ~= nil and node ~= board do
		if node:IsA("GuiObject") then
			table.insert(chain, 1, node)
		end
		node = node.Parent
	end
	local x, y, w, h = 0, 0, 1920, 1080
	for _, n in chain do
		local p, s = authoredPosition(n), authoredSize(n)
		local nw = s.X.Scale * w + s.X.Offset
		local nh = s.Y.Scale * h + s.Y.Offset
		local px = x + p.X.Scale * w + p.X.Offset
		local py = y + p.Y.Scale * h + p.Y.Offset
		x, y, w, h = px - n.AnchorPoint.X * nw, py - n.AnchorPoint.Y * nh, nw, nh
	end
	return R(x, y, w, h)
end

-- Places `inst` at layout-px box `b` inside a parent whose box is `parent` (same px).
local function place(inst: GuiObject?, b: Box?, parent: Box)
	if inst == nil or b == nil then
		return
	end
	record(inst)
	local a = inst.AnchorPoint
	local pw, ph = math.max(parent.w, 1e-6), math.max(parent.h, 1e-6)
	inst.Position = UDim2.fromScale((b.x - parent.x + a.X * b.w) / pw, (b.y - parent.y + a.Y * b.h) / ph)
	setSize(inst, UDim2.fromScale(b.w / pw, b.h / ph))
end

local function hide(inst: GuiObject?)
	if inst == nil or inst:GetAttribute(ATTR.H) == true then
		return
	end
	inst:SetAttribute(ATTR.V, inst.Visible)
	inst:SetAttribute(ATTR.H, true)
	inst.Visible = false
end

local function labelsOf(inst: Instance?): { TextLabel }
	local out: { TextLabel } = {}
	if inst == nil then
		return out
	end
	if inst:IsA("TextLabel") then
		table.insert(out, inst)
	else
		for _, c in inst:GetChildren() do
			if c:IsA("TextLabel") and (c.Name == "Text" or c.Name == "Shadow" or c.Name == "Label") then
				table.insert(out, c)
			end
		end
	end
	return out
end

-- The largest text a label may draw (GUI px): its own UITextSizeConstraint, or one named WFL_Max.
local function maxText(inst: Instance?, size: number?)
	if size == nil then
		return
	end
	for _, label in labelsOf(inst) do
		local own: UITextSizeConstraint? = nil
		for _, c in label:GetChildren() do
			if c:IsA("UITextSizeConstraint") and c.Name ~= MAX_NAME then
				own = c
				break
			end
		end
		local value = math.clamp(math.floor(size + 0.5), 1, 100)
		if own ~= nil then
			if label:GetAttribute(ATTR.M) == nil then
				label:SetAttribute(ATTR.M, own.MaxTextSize)
			end
			own.MaxTextSize = value
		else
			local mine = label:FindFirstChild(MAX_NAME)
			if mine == nil then
				local created = Instance.new("UITextSizeConstraint")
				created.Name = MAX_NAME
				created.MinTextSize = 1
				created.Parent = label
				mine = created
			end
			(mine :: UITextSizeConstraint).MaxTextSize = value
		end
	end
end

local function alignX(label: Instance?, alignment: Enum.TextXAlignment)
	for _, l in labelsOf(label) do
		if l:GetAttribute(ATTR.X) == nil then
			l:SetAttribute(ATTR.X, l.TextXAlignment.Name)
		end
		l.TextXAlignment = alignment
	end
end

type Parts = {
	Final: Instance,
	Board: GuiObject,
	Aspect: UIAspectRatioConstraint?,
	Background: GuiObject?,
	Titles: { GuiObject },
	Names: { GuiObject },
	[string]: any,
}

local function child(parent: Instance?, name: string): GuiObject?
	if parent == nil then
		return nil
	end
	local c = parent:FindFirstChild(name)
	return if c ~= nil and c:IsA("GuiObject") then c else nil
end

local TAB_NAMES = { "PrimaryTab", "SecondaryTab", "UtilityTab", "AbilityTab" }

local function partsOf(final: Instance): Parts
	local board = child(final, "Board")
	if board == nil then
		error("WeaponsFinalLayout: no Board in " .. final:GetFullName(), 3)
	end
	local p: Parts = {
		Final = final,
		Board = board,
		Aspect = board:FindFirstChildOfClass("UIAspectRatioConstraint"),
		Background = child(final, "Background"),
		Titles = {},
		Names = {},
	}
	for _, c in board:GetChildren() do
		if c:IsA("GuiObject") then
			if string.sub(c.Name, 1, 5) == "Title" then
				table.insert(p.Titles, c)
			elseif string.sub(c.Name, 1, 8) == "ItemName" then
				table.insert(p.Names, c)
			end
		end
	end
	for _, name in { "Tabs", "Grid", "Kills", "Stage", "TestBtn", "Side", "Stats", "Coins", "Gems", "BackBtn", "TopBarGap" } do
		p[name] = child(board, name)
	end
	p.Tab = {}
	for i, name in TAB_NAMES do
		local tab = child(p.Tabs, name)
		p.Tab[i] = tab
	end
	p.Skins, p.Passives, p.Buy, p.Message, p.Favorite =
		child(p.Side, "SkinsBtn"), child(p.Side, "PassivesBtn"), child(p.Side, "BuyBtn"), child(p.Side, "Message"), child(p.Side, "FavoriteBtn")
	p.Stat = {}
	for i = 1, 6 do
		p.Stat[i] = child(p.Stats, "Stat" .. i)
	end
	p.BorderSplat = child(p.Stats, "BorderSplat")
	p.Fade, p.SplatsBehind = child(p.Grid, "Fade"), child(p.Grid, "SplatsBehind")
	p.Cards = {}
	for i = 1, 4 do
		p.Cards[i] = child(p.Grid, "Card" .. i)
	end
	return p
end

-- Every part apply() may move, parents before children.
local function managed(p: Parts): { GuiObject }
	local list: { GuiObject } = {}
	local function add(inst: GuiObject?)
		if inst ~= nil then
			table.insert(list, inst)
		end
	end
	add(p.Background)
	add(p.Board)
	for _, t in p.Titles do
		add(t)
	end
	for _, n in p.Names do
		add(n)
	end
	for _, name in { "Tabs", "Grid", "Kills", "Stage", "TestBtn", "Side", "Stats", "Coins", "Gems", "BackBtn", "TopBarGap" } do
		add(p[name])
	end
	for i = 1, 4 do
		local tab = p.Tab[i]
		add(tab)
		add(child(tab, "Label"))
		add(child(tab, "Texture"))
		add(child(tab, "Splat"))
	end
	add(p.Skins)
	add(child(p.Skins, "Label"))
	add(p.Passives)
	add(child(p.Passives, "Label"))
	add(p.Favorite)
	add(child(p.Favorite, "Label"))
	add(p.Buy)
	add(child(p.Buy, "Label"))
	add(child(p.Buy, "Coin"))
	add(p.Message)
	add(child(p.TestBtn, "Splat"))
	for i = 1, 6 do
		add(child(p.Stat[i], "Label"))
	end
	add(p.BorderSplat)
	add(p.Fade)
	add(p.SplatsBehind)
	for _, name in { "SplatTR", "SplatBR", "SplatBL" } do
		add(child(p.SplatsBehind, name))
	end
	for i = 1, 4 do
		add(p.Cards[i])
		add(child(p.Cards[i], "Tag"))
		add(child(child(p.Cards[i], "Lock"), "LockName"))
		add(child(p.Cards[i], "Name")) -- (2026-11-10) every card's name
	end
	return list
end

local function restoreOne(inst: GuiObject)
	local p = inst:GetAttribute(ATTR.P)
	if typeof(p) == "UDim2" then
		inst.Position = p
	end
	local s = inst:GetAttribute(ATTR.S)
	if typeof(s) == "UDim2" then
		setSize(inst, s)
	end
	if inst:GetAttribute(ATTR.H) == true then
		local v = inst:GetAttribute(ATTR.V)
		inst.Visible = if type(v) == "boolean" then v else true
		inst:SetAttribute(ATTR.H, nil)
		inst:SetAttribute(ATTR.V, nil)
	end
	for _, label in labelsOf(inst) do
		local m = label:GetAttribute(ATTR.M)
		if type(m) == "number" then
			for _, c in label:GetChildren() do
				if c:IsA("UITextSizeConstraint") and c.Name ~= MAX_NAME then
					c.MaxTextSize = m
					break
				end
			end
		end
		local mine = label:FindFirstChild(MAX_NAME)
		if mine ~= nil then
			mine:Destroy()
		end
		local x = label:GetAttribute(ATTR.X)
		if type(x) == "string" then
			local ok, value = pcall(function(): any
				return (Enum.TextXAlignment :: any)[x]
			end)
			if ok and value ~= nil then
				label.TextXAlignment = value
			end
		end
	end
end

local function restoreParts(p: Parts)
	for _, inst in managed(p) do
		restoreOne(inst)
	end
	local aspect = p.Aspect
	if aspect ~= nil then
		local ar = aspect:GetAttribute(ATTR.AR)
		if type(ar) == "number" then
			aspect.AspectRatio = ar
		end
	end
end

local function setBoard(p: Parts, plan: Plan)
	local board = p.Board
	record(board)
	local s = plan.BoardScale
	board.Size = UDim2.fromScale(s, s)
	board.Position = UDim2.fromScale(0.5, 0.5)
	local aspect = p.Aspect
	if aspect ~= nil then
		if aspect:GetAttribute(ATTR.AR) == nil then
			aspect:SetAttribute(ATTR.AR, aspect.AspectRatio)
		end
		aspect.AspectRatio = plan.Aspect
	end
end

-- The Grid frame takes the View box; its own parts keep their spots (board) or move to the touch grid.
local function placeGrid(p: Parts, plan: Plan)
	local grid = p.Grid
	if grid == nil then
		return
	end
	local board = p.Board
	local canvas = R(0, 0, plan.Canvas.X, plan.Canvas.Y)
	local view = plan.Boxes.Grid
	local g = plan.Grid
	-- the authored boxes first (board px), before the Grid moves
	local kids: { [GuiObject]: Box } = {}
	local function note(inst: GuiObject?)
		if inst ~= nil then
			kids[inst] = authoredBox(inst, board)
		end
	end
	note(p.Fade)
	note(p.SplatsBehind)
	for i = 1, 4 do
		note(p.Cards[i])
	end
	local splats: { [string]: GuiObject } = {}
	for _, name in { "TR", "BR", "BL" } do
		local s = child(p.SplatsBehind, "Splat" .. name)
		if s ~= nil then
			splats[name] = s
		end
	end
	place(grid, view, canvas)
	if not plan.Touch then
		for inst, b in kids do
			place(inst, b, view)
		end
		return
	end
	-- touch: the cards on the touch spots (Card1 = your Selected card), the rest follows the first card
	local first = Vector2.new(B.slots[1][1], B.slots[1][2])
	local s1 = g.Spots[1]
	local k = g.Scale
	local function follow(b: Box): Box
		return R(s1.X + (b.x - first.X) * k, s1.Y + (b.y - first.Y) * k, b.w * k, b.h * k)
	end
	for i = 1, 4 do
		local card = p.Cards[i]
		if card ~= nil then
			local s = g.Spots[i]
			if i == 1 then
				local o, z = g.Selected.Offset, g.Selected.Size
				place(card, R(s.X + o.X, s.Y + o.Y, z.X, z.Y), view)
			else
				place(card, R(s.X, s.Y, g.Card.X, g.Card.Y), view)
			end
		end
	end
	if p.Fade ~= nil then
		place(p.Fade, follow(kids[p.Fade]), view)
	end
	local holder = p.SplatsBehind
	if holder ~= nil then
		if next(splats) ~= nil then
			place(holder, view, view)
			local spots = Layout.cornerSplatsOf(g, 4)
			for name, inst in splats do
				local c = spots[name]
				if c ~= nil then
					place(inst, R(c.Center.X - c.Size.X / 2, c.Center.Y - c.Size.Y / 2, c.Size.X, c.Size.Y), view)
				end
			end
		else
			place(holder, follow(kids[holder]), view)
		end
	end
end

local function local01(inst: GuiObject?, b: Box, w: number, h: number)
	place(inst, b, R(0, 0, w, h))
end

local function applyBoard(p: Parts, plan: Plan)
	setBoard(p, plan)
	placeGrid(p, plan)
	if plan.Pin > 0 then
		local d = plan.Pin / 1920
		local function nudge(inst: GuiObject?, dx: number)
			if inst ~= nil then
				record(inst)
				local pos = inst.Position
				inst.Position = UDim2.new(pos.X.Scale + dx, pos.X.Offset, pos.Y.Scale, pos.Y.Offset)
			end
		end
		nudge(p.BackBtn, -d)
		nudge(p.TopBarGap, -d)
		nudge(p.Coins, d)
		nudge(p.Gems, d)
	end
end

local function applyTouch(p: Parts, plan: Plan)
	setBoard(p, plan)
	local board = p.Board
	local canvas = R(0, 0, plan.Canvas.X, plan.Canvas.Y)
	local X = plan.Boxes
	local T = plan.Text
	-- a section: its authored box through the map that takes your frame's box `ref` to the touch box (nil = exactly it)
	local function put(inst: GuiObject?, ref: { number }?, target: Box?)
		if inst == nil or target == nil then
			return
		end
		local b = target
		if ref ~= nil then
			local a = authoredBox(inst, board)
			local sx, sy = target.w / ref[3], target.h / ref[4]
			b = R(target.x + (a.x - ref[1]) * sx, target.y + (a.y - ref[2]) * sy, a.w * sx, a.h * sy)
		end
		place(inst, b, canvas)
	end

	-- title (tablet) / none (phone, D15); the item's name
	for _, title in p.Titles do
		if plan.TitleShown then
			put(title, nil, X.Title)
			maxText(title, T.Title)
		else
			hide(title)
		end
	end
	for _, name in p.Names do
		put(name, nil, X.ItemName)
		maxText(name, T.Name)
	end

	-- the tabs: four in a row; each label fills its tab (less 7 px each side) up to the plan's size
	put(p.Tabs, nil, X.Tabs)
	for i = 1, 4 do
		local tab: GuiObject? = p.Tab[i]
		if tab ~= nil then
			local a = authoredBox(tab, board)
			local tb = X["Tab" .. i]
			local tw, th = tb.w, tb.h
			local texture = child(tab, "Texture")
			local textureBox = if texture ~= nil then authoredBox(texture, board) else nil
			local splat = child(tab, "Splat")
			local01(tab, tb, X.Tabs.w, X.Tabs.h)
			local label = child(tab, "Label")
			if label ~= nil then
				local01(label, R(7, 0, tw - 14, th), tw, th)
				maxText(label, T.Tab)
			end
			-- the dark halftone keeps its shape at the tab's right end (scaled by the tab's height)
			if texture ~= nil and textureBox ~= nil and textureBox.w < 0.9 * a.w then
				local f = th / math.max(a.h, 1)
				local right = a.x + a.w - textureBox.x
				local01(texture, R(tw - right * f, (textureBox.y - a.y) * f, textureBox.w * f, textureBox.h * f), tw, th)
			end
			if splat ~= nil and X.TabSplat ~= nil then
				local01(splat, X.TabSplat, tw, th)
			end
		end
	end

	put(p.Kills, B.kills, X.Kills)
	put(p.Stage, B.art, X.Stage)
	put(p.TestBtn, B.test, X.TestBtn)
	local testSplat = child(p.TestBtn, "Splat")
	if testSplat ~= nil then
		local t = X.TestBtn
		local01(testSplat, R(-15 - 70, t.h / 2 - 70, 140, 140), t.w, t.h)
	end
	put(p.BackBtn, B.back, X.BackBtn)
	put(p.Coins, B.coins, X.Coins)
	put(p.Gems, B.gems, X.Gems)

	-- the side buttons in a row (BUY across both); labels fill their buttons up to the plan's size
	put(p.Side, nil, X.Side)
	local side = X.Side
	local function sideButton(button: GuiObject?, box: Box)
		if button ~= nil then
			local01(button, box, side.w, side.h)
			local label = child(button, "Label")
			if label ~= nil then
				local01(label, R(8, 0, box.w - 16, box.h), box.w, box.h)
				maxText(label, T.Side)
			end
		end
	end
	sideButton(p.Skins, X.SkinsBtn)
	sideButton(p.Passives, X.PassivesBtn)
	sideButton(p.Favorite, X.FavoriteBtn)
	local buy = p.Buy
	if buy ~= nil then
		local box = X.BuyBtn
		if child(buy, "Splat") ~= nil then
			-- (2026-11-10) your yellow price splat keeps its own tilted coin and price; fitted by height into the row, 1.25 x tall
			local bh = box.h * 1.25
			local bw = bh * (183.371 / 107.52)
			box = R(box.x + (box.w - bw) / 2, box.y + (box.h - bh) / 2, bw, bh)
		end
		local01(buy, box, side.w, side.h)
		local coin, label = child(buy, "Coin"), child(buy, "Label")
		if child(buy, "Splat") ~= nil then
			coin = nil
			if label ~= nil then
				maxText(label, T.Buy)
			end
			label = nil
		end
		local icon = 0.68 * box.h
		if coin ~= nil then
			local01(coin, R(box.w / 2 - 34 - icon, (box.h - icon) / 2, icon, icon), box.w, box.h)
		end
		if label ~= nil then
			local01(label, R(box.w / 2 - 26, 0, box.w / 2 + 16, box.h), box.w, box.h)
			if coin ~= nil then
				alignX(label, Enum.TextXAlignment.Left)
			end
			maxText(label, T.Buy)
		end
	end
	if p.Message ~= nil then
		local01(p.Message, X.Message, side.w, side.h)
		maxText(p.Message, T.Message)
	end

	-- the stats: your panels x sk at the right edge; the short labels fill their ribbons up to the plan's size
	put(p.Stats, B.stats, X.Stats)
	for i = 1, 6 do
		local stat: GuiObject? = p.Stat[i]
		local label = child(stat, "Label")
		local ribbon = child(stat, "Ribbon")
		if stat ~= nil and label ~= nil and ribbon ~= nil then
			local s = authoredBox(stat, board)
			local r = authoredBox(ribbon, board)
			local01(label, R(r.x - s.x + r.w * 0.03, r.y - s.y + r.h * 0.1, r.w * 0.94, r.h * 0.8), s.w, s.h)
			maxText(label, T.StatLabel)
		end
	end
	hide(p.BorderSplat) -- the preview has no border splat on touch (it would poke past the screen's right edge)

	placeGrid(p, plan)
	-- (2026-11-08) the locked cards' names stay >= 14 pt on touch (the binder does the same on its own cards)
	local nameHeight = math.max(24, plan.MinCardText * 1.1)
	for i = 1, 4 do
		for _, label in { child(child(p.Cards[i], "Lock"), "LockName"), child(p.Cards[i], "Name") } do
			-- (2026-11-10) the card's full width on touch (every card has a name now; BURST RIFLE needs it for 14 pt)
			local01(label, R(0, 125 - nameHeight / 2, 175, nameHeight), 175, 175)
		end
	end
	-- the template's cards: their "Lvl" tags grow from the top-left corner (the binder applies plan.TagScale to its own)
	local ts = plan.TagScale
	if ts > 1.001 then
		for i = 1, 4 do
			local card = p.Cards[i]
			local tag = child(card, "Tag")
			if card ~= nil and tag ~= nil then
				local c = authoredBox(card, board)
				local a = authoredBox(tag, board)
				local01(tag, R(a.x - c.x, a.y - c.y, a.w * ts, a.h * ts), c.w, c.h)
			end
		end
	end
end

local function isRunning(): boolean
	local ok, running = pcall(function(): boolean
		return game:GetService("RunService"):IsRunning()
	end)
	return ok and running == true
end

-- True when `inst` would be saved with the place (every ancestor Archivable, inside the DataModel).
local function savable(inst: Instance): boolean
	local node: Instance? = inst
	while node ~= nil do
		if not node.Archivable then
			return false
		end
		if node == game then
			return true
		end
		node = node.Parent
	end
	return false
end

local function screenOf(final: Instance): LayerCollector?
	return final:FindFirstAncestorWhichIsA("LayerCollector")
end

-- Roblox's top-left buttons in the ScreenGui's own px (run time only): Vector2(width, height), or nil.
local function runtimeTopbar(final: Instance): Vector2?
	if not isRunning() then
		return nil
	end
	local gui = screenOf(final)
	local ok, inset = pcall(function(): Rect
		return game:GetService("GuiService").TopbarInset
	end)
	if not ok or typeof(inset) ~= "Rect" or gui == nil then
		return nil
	end
	local origin = gui.AbsolutePosition
	local w, h = inset.Min.X - origin.X, inset.Max.Y - origin.Y
	if w <= 0 or h <= 0 then
		return nil
	end
	return Vector2.new(w, h)
end

-- The device's safe insets around the ScreenGui (run time only): how far the Background reaches past it.
local function runtimeInsets(final: Instance): { Left: number, Top: number, Right: number, Bottom: number }?
	if not isRunning() then
		return nil
	end
	local gui = screenOf(final)
	local camera = workspace.CurrentCamera
	if gui == nil or camera == nil then
		return nil
	end
	local vp = camera.ViewportSize
	local pos, size = gui.AbsolutePosition, gui.AbsoluteSize
	if vp.X <= 1 or size.X <= 1 then
		return nil
	end
	return {
		Left = math.max(0, pos.X),
		Top = math.max(0, pos.Y),
		Right = math.max(0, vp.X - pos.X - size.X),
		Bottom = math.max(0, vp.Y - pos.Y - size.Y),
	}
end

local function coverScreen(background: GuiObject?, insets: { Left: number, Top: number, Right: number, Bottom: number }?)
	if background == nil or insets == nil then
		return
	end
	local l, t, r, b = insets.Left, insets.Top, insets.Right, insets.Bottom
	if l + t + r + b <= 0 then
		return
	end
	record(background)
	local p, s = authoredPosition(background), authoredSize(background)
	local a = background.AnchorPoint
	background.Size = UDim2.new(s.X.Scale, s.X.Offset + l + r, s.Y.Scale, s.Y.Offset + t + b)
	background.Position = UDim2.new(
		p.X.Scale,
		p.X.Offset - l + a.X * (l + r),
		p.Y.Scale,
		p.Y.Offset - t + a.Y * (t + b)
	)
end

--[[
	Lays `final` (the template's Final frame, or a copy) out for `mode` and returns the plan it used.
	opts.Viewport: the screen (default final.AbsoluteSize); opts.Topbar: Vector2(width, height) of Roblox's top-left
	buttons in GUI px (default GuiService.TopbarInset at run time); opts.Insets: the device safe insets (default from the
	camera at run time); opts.AllowTemplate: also lay out a `final` that would be saved (Edit).
]]
function Layout.apply(final: Instance, mode: string, opts: ApplyOptions?): Plan
	local o: ApplyOptions = opts or {}
	local m = normalize(mode)
	local vp = o.Viewport
	if vp == nil then
		vp = if final:IsA("GuiBase2d") then final.AbsoluteSize else Vector2.zero
	end
	if not ((vp :: Vector2).X > 1 and (vp :: Vector2).Y > 1) then
		vp = Layout.DesignViewport[m]
	end
	local topbar = o.Topbar
	if topbar == nil and isTouch(m) then
		topbar = runtimeTopbar(final)
	end
	local plan = Layout.plan(m, vp, { Topbar = topbar })
	if not o.AllowTemplate and not isRunning() and savable(final) then
		warn("[WeaponsFinalLayout] apply skipped: " .. final:GetFullName()
			.. " would be saved with the layout in it (lay out a non-Archivable copy, or pass AllowTemplate)")
		plan.Skipped = true
		return plan
	end
	local p = partsOf(final)
	restoreParts(p)
	if plan.Touch then
		applyTouch(p, plan)
	else
		applyBoard(p, plan)
	end
	coverScreen(p.Background, o.Insets or runtimeInsets(final))
	return plan
end

-- Puts every part apply() moved back as authored (the binder's Destroy, specs).
function Layout.restore(final: Instance)
	local board = child(final, "Board")
	if board == nil then
		return
	end
	restoreParts(partsOf(final))
end

return table.freeze(Layout)
