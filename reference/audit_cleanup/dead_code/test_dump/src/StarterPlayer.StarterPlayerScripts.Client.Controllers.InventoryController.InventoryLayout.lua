--!strict
--[[
	InventoryLayout — the FinalInventory screen's geometry for every device (PLAN.md §6):
	  PC       16:9, the Figma board at 100 % (1920 x 1080, scale = min(W / 1920, H / 1080))
	  Wide     wider than 16:9: edge pins (BACK + Roblox's top bar stick left, coins / gems right, the grid centred)
	  Console  a gamepad: the board x0.92 for the TV's title-safe area
	  Tablet   touch, short side >= 500 pt: the 2 x 5 grid x0.7 on a 1067 x 800 canvas, the pop-up x1.1
	  Phone    touch, short side < 500 pt: one row that scrolls sideways on a 1097 x 507 canvas (cards x0.9, the pop-up x1.14
	           centred, BACK 176 x 58)
	The numbers are the preview engine's (reference/final_inventory/preview/finalinventory.js: BOARD, touchGeom, rowLayout,
	the corner spots, the phone strip and its bar), which the user approved in the videos; when PLAN.md and the preview
	disagree, the preview wins. User request 2026-11-04: "Look at the entire plan and implement it into Studio ... make sure
	its scaled for all devices Mobile, Console, and PC". Build contract reference/final_inventory/build/CONTRACT.md §4.4;
	the API with every field: reference/final_inventory/build/layout/API.md.

	Pure functions: no instances, no services, no state. Units: every box is { X, Y, W, H } = the TOP-LEFT corner + size in
	canvas px (the Board's design px); centres are CX, CY; GX, GY are inside the Grid's scrolling content.
	  InventoryLayout.mode(viewport?, device?) -> Mode                 "PC" | "Wide" | "Console" | "Tablet" | "Phone"
	  InventoryLayout.geometry(mode, n, viewport?) -> Geo              everything the binder places (API.md)
	  InventoryLayout.popupRow(amounts, kind?, k?) -> Row              the pop-up's button row, in Box px
	  InventoryLayout.reflow(n, removedIndex) -> { Move }              M11: the cards that slide one place back
	  InventoryLayout.cardBox(geo, slot) -> CardBox                    any slot's box (slot = index - 1)
	  InventoryLayout.scrollFor(geo, index, current?) -> number        the scroll that shows card `index`
	  InventoryLayout.clampScroll(geo, scroll) -> number
	  InventoryLayout.bar(geo, scroll) -> Bar                          the thin scroll bar's thumb
	  InventoryLayout.hitBox(geo, box) -> Box                          grown to 44 pt on touch
	  InventoryLayout.pinned(geo, box, "Left" | "Right") -> Box        a Left / Right group box on screen (Wide pins)
	  InventoryLayout.udim(box, parentW, parentH, originX?, originY?) -> (UDim2, UDim2)   Position / Size, AnchorPoint 0.5
	Owner: inv-layout (reference/final_inventory/build/layout/CHANGES.md).
	(2026-11-11) pages / pagesPopupRow / pageOf / pageCount: the fourth look "Pages" (FinalInventory pages build, lead,
	reference/final_inventory_v2/build/lead/CHANGES.md); additive, everything above is unchanged.
]]

local InventoryLayout = {}

export type Mode = "PC" | "Wide" | "Console" | "Tablet" | "Phone"
export type Box = { X: number, Y: number, W: number, H: number }
export type Geo = { [string]: any }

-- ------------------------------------------------------------------------------------------------ the preview's numbers

local BOARD_W, BOARD_H = 1920, 1080
local CARD_W, CARD_H = 270, 335 -- the plate (Rectangle 10894) at k = 1
local BOX_W, BOX_H = 635.52, 308.16 -- the pop-up's Box (CrateOpening)
local PHONE_SHORT = 500 -- pt: a touch screen whose short side is under this gets the phone layout
local WIDE_ASPECT = 16 / 9 + 0.01
local CONSOLE_SAFE = 0.92
local MIN_TAP_PT = 44
local TOUCH_H: { [string]: number } = { Tablet = 800, Phone = 507 } -- the touch canvases' heights; W = H x the screen's aspect
local TOUCH_MIN_W: { [string]: number } = { Tablet = 1067, Phone = 900 } -- narrower screens letterbox (the grid / the pop-up's X must fit)
local REFERENCE: { [string]: Vector2 } = table.freeze({
	PC = Vector2.new(1920, 1080),
	Wide = Vector2.new(2520, 1080),
	Console = Vector2.new(1920, 1080),
	Tablet = Vector2.new(1067, 800),
	Phone = Vector2.new(1097, 507),
})
-- the count splat on a card's top-left corner (card px at k = 1: centre, size, Figma turn); it stamps in at x1.6 (I2)
local COUNT_SPLAT = { CX = 4.6, CY = 3.9, W = 87.17, H = 85.45, Turn = 10.41 }
local STAMP_PEAK = 1.6
local HOVER_GROW = 1.04 -- M2, about the card's centre
local HOVER_SHADOW = 20 -- card px under a hovered card (its shadow deepens to 0, 8, r 12)
-- the corner splats' offsets from their corner cards (the preview's OFF, card px x k): the top-right of the first row's
-- last card, the bottom-right of the last card, the bottom-left of the last row's first card (D31)
local CORNER_OFF = { { -6, 8 }, { -4, -8 }, { 2, -25 } }
local CORNER_NAMES = { "TopRight", "BottomRight", "BottomLeft" }
local SOFT_START, SOFT_END = 22, 30 -- the phone strip's soft ends (E8), px
local PHONE_SNAP = 12 -- a strip that would scroll less than this doesn't scroll (4 cards on 1097 px would scroll 9 px)
-- the pop-up's button row (rowLayout), Box px at k = 1
local ROW_Y, ROW_H = 229.48, 50
local CONTENTS_W, AMOUNT_W = 159, 75
local AFTER_CONTENTS, BETWEEN = 64, 24
local ROW_CENTRE = 304 -- Box x 304 = board x 960: where the user centred the row
local POP_TEXT = { Title = 40, Owned = 35, Button = 25, Tier = 20, Skins = 16, Pct = 20, Desc = 16 }

-- ------------------------------------------------------------------------------------------------------------- helpers

local function box(x: number, y: number, w: number, h: number): Box
	return { X = x, Y = y, W = w, H = h }
end

local function withSize(b: Box, size: number): { [string]: any }
	return { X = b.X, Y = b.Y, W = b.W, H = b.H, TextSize = size }
end

-- half the width / height of a w x h rectangle turned `deg` degrees (its axis-aligned bounds)
local function rotatedHalf(w: number, h: number, deg: number): (number, number)
	local r = math.rad(deg)
	local c, s = math.abs(math.cos(r)), math.abs(math.sin(r))
	return (w * c + h * s) / 2, (w * s + h * c) / 2
end

local function validSize(viewport: Vector2?): Vector2?
	if typeof(viewport) == "Vector2" and viewport.X > 1 and viewport.Y > 1 then
		return viewport
	end
	return nil
end

local MODES: { [string]: boolean } = { PC = true, Wide = true, Console = true, Tablet = true, Phone = true }

-- ------------------------------------------------------------------------------------------------- the layouts (the G)

-- BOARD: the Figma frame in px from its Base Color corner (PC, Wide, Console)
local function boardLayout(): { [string]: any }
	return {
		Board = true,
		Strip = false,
		K = 1,
		PerRow = 5,
		X0 = 260,
		Y0 = 205,
		StepX = 294,
		StepY = 381,
		Behind = { { 120, 120, 12 }, { 159, 150, 10 }, { 130, 130, -18 } }, -- w, h, Figma turn
		NameFs = 20.6,
		SubFs = 15.1,
		CntFs = 25,
		Pop = { X = 656, Y = 395, K = 1 },
		Cur = {
			Coins = {
				Hold = box(1439.6, 34.3, 192.4, 42.9),
				Plus = box(1593.3, 38.2, 34.7, 34.7),
				Num = box(1463.4, 34.3, 121.9, 42.8),
				NumFs = 30,
				Icon = box(1414, 31, 49.5, 49.5),
			},
			Gems = {
				Hold = box(1670.7, 33.1, 193.3, 43.1),
				Plus = box(1823.2, 36.9, 34.4, 34.4),
				Num = box(1705.2, 36.1, 101, 36),
				NumFs = 30,
				Icon = box(1640, 24, 61, 61),
			},
		},
		Back = box(17, 970, 265.29, 83.47),
		BackFs = 40,
		TopBar = box(0, 0, 240, 64),
		Empty = box(260, 420, 1446, 200),
	}
end

-- touchGeom(W, H, kind, n): the touch layouts re-flow the same art (phone: one row that scrolls; tablet: the 2 x 5 grid)
local function touchLayout(kind: string, W: number, H: number, n: number): { [string]: any }
	local phone = kind == "Phone"
	local u = if phone then 1 else 1.3
	local cs = (if phone then 36 else 44) / 43
	local curH = if phone then 36 else 44
	local gemR = W - 10 * u
	local gemL = gemR - 180 * cs
	local coinR = gemL - 30 * u
	local coinL = coinR - 236 * cs
	local cy0 = if phone then 8 else 12
	local cur = {
		Coins = {
			Hold = box(coinL + 24 * cs, cy0, 212 * cs, curH),
			Plus = box(coinR - 40 * cs, cy0 + 4 * cs, 35 * cs, 35 * cs),
			Num = box(coinL + 50 * cs, cy0, 236 * cs - 96 * cs, curH),
			NumFs = 26 * cs,
			Icon = box(coinL, cy0 - 2 * cs, 50 * cs, 50 * cs),
		},
		Gems = {
			Hold = box(gemL + 26 * cs, cy0, 154 * cs, curH),
			Plus = box(gemR - 40 * cs, cy0 + 4 * cs, 35 * cs, 35 * cs),
			Num = box(gemL + 50 * cs, cy0, 180 * cs - 96 * cs, curH),
			NumFs = 26 * cs,
			Icon = box(gemL - 12 * cs, cy0 - 10 * cs, 61 * cs, 61 * cs),
		},
	}
	if phone then
		local k = 0.9
		local step = CARD_W * k + 20
		local x0, y0 = 44, 106
		return {
			Board = false,
			Strip = true,
			K = k,
			PerRow = 999,
			X0 = x0,
			Y0 = y0,
			StepX = step,
			StepY = 0,
			StripY0 = 56,
			StripY1 = 432,
			-- the last card's right edge + 30 (the preview floors this at 4 cards; the strip here fits the cards you have,
			-- so a narrow phone with 1-3 cards doesn't scroll for nothing: identical on the 1097-wide canvas)
			ContentW = x0 + n * step - 20 + 30,
			Behind = { { 80, 80, 12 }, { 100, 94, 10 }, { 86, 86, -18 } },
			NameFs = 20,
			SubFs = 18.2,
			CntFs = 23,
			Pop = { K = 1.14, X = (W - BOX_W * 1.14) / 2, Y = 110 },
			Cur = cur,
			Back = box(14, H - 70, 176, 58),
			BackFs = 27.7,
			TopBar = box(0, 0, 192, 51.2),
			Empty = box(40, 170, W - 80, 160),
		}
	end
	local k = 0.7
	local sx, sy = 294 * k, 381 * k
	return {
		Board = false,
		Strip = false,
		K = k,
		PerRow = 5,
		X0 = (W - (4 * sx + CARD_W * k)) / 2,
		Y0 = 112,
		StepX = sx,
		StepY = sy,
		Behind = { { 90, 90, 12 }, { 118, 111, 10 }, { 98, 98, -18 } },
		NameFs = 15,
		SubFs = 14.6,
		CntFs = 18,
		Pop = { K = 1.1, X = (W - BOX_W * 1.1) / 2, Y = (H - BOX_H * 1.1) / 2 + 6 },
		Cur = cur,
		Back = box(14 * u, H - 70 * u, 176 * u, 58 * u),
		BackFs = 27.7 * u,
		TopBar = box(0, 0, 216, 57.6),
		Empty = box(60, 260, W - 120, 200),
	}
end

local function slotXY(L: { [string]: any }, slot: number): (number, number)
	local per = L.PerRow
	return L.X0 + L.StepX * (slot % per), L.Y0 + L.StepY * math.floor(slot / per)
end

-- the three corner splats' centres for n >= 1 cards (the preview's spots(n))
local function spots(L: { [string]: any }, n: number): { { number } }
	local k = L.K
	local cw, ch = CARD_W * k, CARD_H * k
	local per = L.PerRow
	local last = n - 1
	local r0 = per * math.floor(last / per)
	local trX, trY = slotXY(L, math.min(per - 1, last))
	local brX, brY = slotXY(L, last)
	local blX, blY = slotXY(L, r0)
	return {
		{ trX + cw + CORNER_OFF[1][1] * k, trY + CORNER_OFF[1][2] * k },
		{ brX + cw + CORNER_OFF[2][1] * k, brY + ch + CORNER_OFF[2][2] * k },
		{ blX + CORNER_OFF[3][1] * k, blY + ch + CORNER_OFF[3][2] * k },
	}
end

-- the grid's box on the board / tablet: two rows of five with room for the hover growth, the count splats at their
-- stamp size and the corner splats wherever they can sit (a full grid), so nothing the grid holds is clipped
local function gridBox(L: { [string]: any }): Box
	local k = L.K
	local cw, ch = CARD_W * k, CARD_H * k
	local per = L.PerRow
	local left, top = L.X0, L.Y0
	local right = L.X0 + L.StepX * (per - 1) + cw * (1 + (HOVER_GROW - 1) / 2)
	local bottom = L.Y0 + L.StepY + ch * (1 + (HOVER_GROW - 1) / 2) + HOVER_SHADOW * k
	local hx, hy = rotatedHalf(COUNT_SPLAT.W, COUNT_SPLAT.H, COUNT_SPLAT.Turn)
	left = math.min(left, L.X0 + k * (COUNT_SPLAT.CX - STAMP_PEAK * hx))
	top = math.min(top, L.Y0 + k * (COUNT_SPLAT.CY - STAMP_PEAK * hy))
	for j, c in spots(L, 2 * per) do
		local b = L.Behind[j]
		local ex, ey = rotatedHalf(b[1], b[2], b[3])
		left = math.min(left, c[1] - ex)
		right = math.max(right, c[1] + ex)
		top = math.min(top, c[2] - ey)
		bottom = math.max(bottom, c[2] + ey)
	end
	local x, y = math.floor(left), math.floor(top)
	return box(x, y, math.ceil(right) - x, math.ceil(bottom) - y)
end

-- -------------------------------------------------------------------------------------------------------------- mode

-- device "Touch": Phone when the short side < 500 pt, else Tablet; "Gamepad": Console; "Mouse" / nil: Wide past 16:9
-- (+0.01), else PC. A viewport of <= 1 px (Edit, ServerStorage) counts as 1920 x 1080.
function InventoryLayout.mode(viewport: Vector2?, device: string?): Mode
	local size = validSize(viewport) or REFERENCE.PC
	if device == "Touch" then
		return if math.min(size.X, size.Y) < PHONE_SHORT then "Phone" else "Tablet"
	elseif device == "Gamepad" then
		return "Console"
	end
	return if size.X / size.Y > WIDE_ASPECT then "Wide" else "PC"
end

-- ---------------------------------------------------------------------------------------------------------- geometry

function InventoryLayout.geometry(mode: string, n: number?, viewport: Vector2?): Geo
	local m: string = if MODES[mode] then mode else "PC"
	local count = math.max(0, math.floor(tonumber(n) or 0))
	local vp = validSize(viewport) or REFERENCE[m]
	local touch = m == "Tablet" or m == "Phone"

	-- the canvas and its scale
	local W, H = BOARD_W, BOARD_H
	if touch then
		H = TOUCH_H[m]
		W = math.max(H * vp.X / vp.Y, TOUCH_MIN_W[m])
	end
	local boardScale = if m == "Console" then CONSOLE_SAFE else 1
	local fit = math.min(vp.X / W, vp.Y / H)
	local scale = fit * boardScale
	local ext = 0
	if m == "Wide" then
		ext = math.max(0, (vp.X / fit - BOARD_W) / 2)
	end

	local L = if touch then touchLayout(m, W, H, count) else boardLayout()
	local k = L.K
	local cw, ch = CARD_W * k, CARD_H * k
	local per = L.PerRow
	local rows = if count == 0 then 0 else math.ceil(count / per)

	-- the grid (a ScrollingFrame) and its content
	local grid: { [string]: any }
	if L.Strip then
		local gb = box(0, L.StripY0, W, L.StripY1 - L.StripY0)
		local contentW = L.ContentW
		local maxScroll = math.max(0, contentW - W)
		if maxScroll <= PHONE_SNAP then
			maxScroll = 0
			contentW = W
		end
		grid = {
			X = gb.X,
			Y = gb.Y,
			W = gb.W,
			H = gb.H,
			ContentW = contentW,
			ContentH = gb.H,
			Axis = if maxScroll > 0 then "X" else "None",
			MaxScroll = maxScroll,
			Step = L.StepX,
			SoftStart = SOFT_START,
			SoftEnd = SOFT_END,
			Bar = box(10, L.StripY1 + 2, W - 20, 6),
		}
	else
		local gb = gridBox(L)
		local maxScroll = if rows > 2 then (rows - 2) * L.StepY else 0
		grid = {
			X = gb.X,
			Y = gb.Y,
			W = gb.W,
			H = gb.H,
			ContentW = gb.W,
			ContentH = gb.H + maxScroll,
			Axis = if maxScroll > 0 then "Y" else "None",
			MaxScroll = maxScroll,
			Step = L.StepY,
			SoftStart = if maxScroll > 0 then SOFT_START else 0,
			SoftEnd = if maxScroll > 0 then SOFT_END else 0,
			Bar = box(gb.X + gb.W - 12, L.Y0, 6, L.StepY + ch),
		}
	end

	-- the cards
	local cards = {}
	for i = 1, count do
		local slot = i - 1
		local x, y = slotXY(L, slot)
		cards[i] = {
			X = x,
			Y = y,
			W = cw,
			H = ch,
			K = k,
			GX = x - grid.X,
			GY = y - grid.Y,
			Slot = slot,
			Row = math.floor(slot / per),
			Col = slot % per,
		}
	end

	-- the three corner splats (D31: on the corner cards of this n; none when there is nothing to frame)
	local splats = {}
	if count > 0 then
		for j, c in spots(L, count) do
			local b = L.Behind[j]
			splats[j] = {
				Name = CORNER_NAMES[j],
				X = c[1] - b[1] / 2,
				Y = c[2] - b[2] / 2,
				W = b[1],
				H = b[2],
				CX = c[1],
				CY = c[2],
				GX = c[1] - grid.X,
				GY = c[2] - grid.Y,
				Rotation = -b[3],
				Turn = b[3],
			}
		end
	end

	-- the pop-up's Box
	local P = L.Pop
	local pw, ph = BOX_W * P.K, BOX_H * P.K
	local popup = { X = P.X, Y = P.Y, W = pw, H = ph, K = P.K, CX = P.X + pw / 2, CY = P.Y + ph / 2 }

	-- coins, gems (and the "+N" a refund raises)
	local function currency(c: { [string]: any }): { [string]: any }
		return {
			Hold = c.Hold,
			Plus = c.Plus,
			Amount = withSize(c.Num, c.NumFs),
			Icon = c.Icon,
			Gain = { X = c.Icon.X + c.Icon.W * 0.2, Y = c.Hold.Y + c.Hold.H + 6, TextSize = c.NumFs * 0.9 },
		}
	end

	-- the empty state (D13): its title, line and SHOP button
	local E = L.Empty
	local shopW = CONTENTS_W * (if L.Board then 1.25 else 1)
	local shopH = 50 * (if L.Board then 1.25 else 1.16)
	local empty = {
		X = E.X,
		Y = E.Y,
		W = E.W,
		H = E.H,
		Title = { X = E.X, Y = E.Y, W = E.W, H = E.H * 0.32, TextSize = if L.Board then 46 else 30 },
		Sub = { X = E.X, Y = E.Y + E.H * 0.34, W = E.W, H = E.H * 0.18, TextSize = if L.Board then 24 else 18.2 },
		Shop = { X = E.X + E.W / 2 - shopW / 2, Y = E.Y + E.H * 0.62, W = shopW, H = shopH, TextSize = 25 * shopH / 50 },
	}

	local text = {
		Name = L.NameFs,
		Sub = L.SubFs,
		Count = L.CntFs,
		Back = L.BackFs,
		Amount = L.Cur.Coins.NumFs,
		Gain = L.Cur.Coins.NumFs * 0.9,
		Title = POP_TEXT.Title * P.K,
		Owned = POP_TEXT.Owned * P.K,
		Button = POP_TEXT.Button * P.K,
		Tier = POP_TEXT.Tier * P.K,
		Skins = POP_TEXT.Skins * P.K,
		Pct = POP_TEXT.Pct * P.K,
		Desc = POP_TEXT.Desc * P.K,
		EmptyTitle = empty.Title.TextSize,
		EmptySub = empty.Sub.TextSize,
		Shop = empty.Shop.TextSize,
	}
	local textPt: { [string]: number } = {}
	for key, size in text do
		textPt[key] = size * scale
	end

	local back = withSize(L.Back, L.BackFs)
	return {
		Mode = m,
		Touch = touch,
		Count = count,
		Viewport = vp,
		Canvas = { W = W, H = H },
		Aspect = W / H,
		BoardScale = boardScale,
		Scale = scale,
		Pins = { Left = -ext, Right = ext },
		CardK = k,
		PerRow = per,
		Rows = rows,
		Cols = math.min(count, per),
		Slots = { X0 = L.X0, Y0 = L.Y0, StepX = L.StepX, StepY = L.StepY, PerRow = per },
		Cards = cards,
		Grid = grid,
		Splats = splats,
		Popup = popup,
		Back = back,
		TopBar = L.TopBar,
		Coins = currency(L.Cur.Coins),
		Gems = currency(L.Cur.Gems),
		Empty = empty,
		Text = text,
		TextPt = textPt,
		MinTap = if touch and scale > 0 then MIN_TAP_PT / scale else 0,
		-- Console: the B glyph beside BACK (the preview's 44 px red disc)
		Glyph = if m == "Console" then { B = box(back.X + back.W + 14, back.Y + 20, 44, 44) } else nil,
	}
end

-- ----------------------------------------------------------------------------------------------------- the pop-up row

-- The pop-up's buttons (the preview's rowLayout), in Box px from the Box's top-left (635.52 x 308.16 at k = 1): CONTENTS
-- (or a consumable's Desc in its slot), then the amounts, 64 px after CONTENTS and 24 between, the row centred on Box
-- x 304 (board x 960) where the user centred it. All four = the frame: 56 / 279 / 378 / 477.
function InventoryLayout.popupRow(amounts: { number }?, kind: string?, k: number?): { [string]: any }
	local list = if type(amounts) == "table" then amounts else {}
	local s = if type(k) == "number" and k > 0 then k else 1
	local n = #list
	local total = CONTENTS_W + (if n > 0 then AFTER_CONTENTS + n * AMOUNT_W + (n - 1) * BETWEEN else 0)
	local x0 = ROW_CENTRE - total / 2
	local first = box(x0 * s, ROW_Y * s, CONTENTS_W * s, ROW_H * s)
	local open = {}
	for j, amount in list do
		local x = (x0 + CONTENTS_W + AFTER_CONTENTS + (j - 1) * (AMOUNT_W + BETWEEN)) * s
		open[j] = { X = x, Y = ROW_Y * s, W = AMOUNT_W * s, H = ROW_H * s, Amount = amount, Label = "x" .. tostring(amount) }
	end
	local consumable = kind == "Consumable"
	return {
		Contents = if consumable then nil else first,
		Desc = if consumable then first else nil,
		Open = open,
		Centre = ROW_CENTRE * s,
	}
end

-- ------------------------------------------------------------------------------------------------------------ reflow

-- M11: card `removedIndex` (1-based) of `n` left; every card after it slides one place back (the first of a row up to
-- the end of the row above). Order = the stagger index: InventoryMotion.start(T.Leave.Slide, Order).
function InventoryLayout.reflow(n: number, removedIndex: number): { { From: number, To: number, Order: number } }
	local moves = {}
	local count = math.floor(tonumber(n) or 0)
	local gone = math.floor(tonumber(removedIndex) or 0)
	if gone < 1 or gone > count then
		return moves
	end
	for i = gone + 1, count do
		table.insert(moves, { From = i, To = i - 1, Order = i - gone })
	end
	return moves
end

-- ------------------------------------------------------------------------------------------------------------- helpers

-- any slot's card box (slot = index - 1), even past geo.Count (the card leaving in M11)
function InventoryLayout.cardBox(geo: Geo, slot: number): { [string]: any }
	local S = geo.Slots
	local per = S.PerRow
	local x = S.X0 + S.StepX * (slot % per)
	local y = S.Y0 + S.StepY * math.floor(slot / per)
	local k = geo.CardK
	return {
		X = x,
		Y = y,
		W = CARD_W * k,
		H = CARD_H * k,
		K = k,
		GX = x - geo.Grid.X,
		GY = y - geo.Grid.Y,
		Slot = slot,
		Row = math.floor(slot / per),
		Col = slot % per,
	}
end

function InventoryLayout.clampScroll(geo: Geo, scroll: number): number
	return math.clamp(tonumber(scroll) or 0, 0, geo.Grid.MaxScroll)
end

-- the scroll (canvas px on the grid's axis) that brings card `index` into view: whole rows on Y (D14: two rows show),
-- whole cards inside the soft ends on X (the phone row); `current` = the scroll now
function InventoryLayout.scrollFor(geo: Geo, index: number, current: number?): number
	local g = geo.Grid
	local now = InventoryLayout.clampScroll(geo, current or 0)
	if g.Axis == "None" or g.MaxScroll <= 0 then
		return 0
	end
	local c = InventoryLayout.cardBox(geo, math.max(1, math.floor(index)) - 1)
	if g.Axis == "Y" then
		local first = math.floor(now / g.Step + 0.5)
		local row = c.Row
		if row < first then
			first = row
		elseif row > first + 1 then
			first = row - 1
		end
		return InventoryLayout.clampScroll(geo, first * g.Step)
	end
	local margin = geo.Slots.X0 -- the first card's own margin
	if c.GX < now + g.SoftStart then
		return InventoryLayout.clampScroll(geo, c.GX - margin)
	elseif c.GX + c.W > now + g.W - g.SoftEnd then
		return InventoryLayout.clampScroll(geo, c.GX + c.W + g.SoftEnd - g.W)
	end
	return now
end

-- the thin bar's thumb (M14: under the phone row; beside the grid past two rows)
function InventoryLayout.bar(geo: Geo, scroll: number): { [string]: any }
	local g = geo.Grid
	local t = g.Bar
	local maxScroll = g.MaxScroll
	local s = InventoryLayout.clampScroll(geo, scroll)
	if g.Axis == "X" and maxScroll > 0 then
		local w = math.max(40, g.W * g.W / g.ContentW) - 20
		return { X = t.X + (s / maxScroll) * (t.W - w), Y = t.Y, W = w, H = t.H, Visible = true }
	elseif g.Axis == "Y" and maxScroll > 0 then
		local h = math.max(40, t.H * g.H / g.ContentH) - 20
		return { X = t.X, Y = t.Y + (s / maxScroll) * (t.H - h), W = t.W, H = h, Visible = true }
	end
	return { X = t.X, Y = t.Y, W = 0, H = 0, Visible = false }
end

-- a tap target grown to 44 pt around its centre (touch layouts; a copy of the box otherwise)
function InventoryLayout.hitBox(geo: Geo, b: Box): Box
	local min = geo.MinTap or 0
	local w, h = math.max(b.W, min), math.max(b.H, min)
	return box(b.X + (b.W - w) / 2, b.Y + (b.H - h) / 2, w, h)
end

-- a Left / Right group's box where it shows (Wide: the pins); the other boxes need nothing
function InventoryLayout.pinned(geo: Geo, b: Box, side: string): Box
	local dx = if side == "Left" then geo.Pins.Left elseif side == "Right" then geo.Pins.Right else 0
	return box(b.X + dx, b.Y, b.W, b.H)
end

-- Position / Size in Scale for an AnchorPoint 0.5 child placed at `b` inside a parent that is parentW x parentH canvas
-- px with its top-left at (originX, originY) (default 0, 0)
function InventoryLayout.udim(b: Box, parentW: number, parentH: number, originX: number?, originY: number?): (UDim2, UDim2)
	local ox, oy = originX or 0, originY or 0
	return UDim2.fromScale((b.X - ox + b.W / 2) / parentW, (b.Y - oy + b.H / 2) / parentH),
		UDim2.fromScale(b.W / parentW, b.H / parentH)
end

-- ------------------------------------------------------------------------------------------------------------ pages
-- (2026-11-11, FinalInventory PAGES build, lead; reference/final_inventory_v2/PLAN.md §6, contract
-- reference/final_inventory_v2/build/CONTRACT.md §4.4; record reference/final_inventory_v2/build/lead/CHANGES.md)
-- The fourth look "Pages": the user's 11-11 rarity cards (194.4 x 241.2) in pages that slide on a strip. The numbers are
-- the plan preview's BOARD / touchGeom (reference/final_inventory_v2/preview/finalinventory.js). Additive: geometry(),
-- popupRow() and everything above serve the 11-05 Final look unchanged.
--   InventoryLayout.pages(mode, viewport?) -> PagesGeo
--     Mode, Touch, Board, Canvas { W, H }, Scale, BoardScale, Pins { Left, Right }, K (card scale), Cols, Rows, PerPage,
--     Pitch (canvas px between two pages), Fade { L0, L1, R1, R0 } (card-centre x: 0 -> 1 -> 0, smoothstep), Slot(j) ->
--     (x, y) (slot j = 0-based on a page, the card's TOP-LEFT, canvas px), SlotCentre(j) -> (cx, cy), CardSize { W, H },
--     Band (box: the strip's area), Pager { X, Y, W, H, K } (top-left of the 350 x 76.16 group at K), Popup { X, Y, W, H, K,
--     CX, CY }, Back, TopBar, Coins, Gems (as geometry's), Empty { X, Y, W, S }, Text { Name, Sub, Count, Back, Amount }
--     (Figma px at canvas scale 1; Roblox TextSize = 1.155 x these), NameLines (1 | 2), Subtitles, Console, MinTap
--   InventoryLayout.pagesPopupRow(kind, amounts?) -> { [name] = Box }   the pop-up's buttons in Box px (k = 1):
--     "Crate": Open1..n centred on Box x 304, 24 apart (CONTENTS removed 11-11; with Contents = true use popupRow);
--     "Use": Desc then Open1..n (64 after it, 24 apart); "Skin" / "Title": Inspect, Equip (159 each, 64 apart)

local P_CARD_W, P_CARD_H = 194.4, 241.2 -- the 11-11 rarity card
local P_PAGER_W, P_PAGER_H = 350, 76.16 -- the Pager group (‹, the Page Count pill, ›)
local P_ROW = { Centre = 304, Amount = 75, Wide = 159, Gap = 24, AfterLead = 64, Y = ROW_Y, H = ROW_H }

local function pagesLayout(m: string, W: number, H: number): { [string]: any }
	if m == "Phone" or m == "Tablet" then
		local L = touchLayout(m, W, H, 0) -- coins / gems / BACK / top bar as today's touch layouts
		if m == "Phone" then
			local k = 0.95
			local px = 211.68 * k
			local x0 = (W - (P_CARD_W * k + 4 * px)) / 2
			local y0 = 96
			return {
				Board = false, K = k, Cols = 5, Rows = 1, StepX = px, StepY = 0, X0 = x0, Y0 = y0,
				Pitch = W + 63, Fade = { L0 = -60, L1 = 30, R1 = W - 30, R0 = W + 60 },
				Text = { Name = 18.4, Sub = 0, Count = 20.5 }, NameLines = 2, Subtitles = false,
				Pager = { X = (W - P_PAGER_W * 0.78) / 2, Y = y0 + P_CARD_H * k + 26, K = 0.78 },
				Pop = { K = 1.14, X = (W - BOX_W * 1.14) / 2, Y = 110 },
				Cur = L.Cur, Back = L.Back, BackFs = L.BackFs, TopBar = L.TopBar,
				Empty = { X = (W - 754 * 0.8) / 2, Y = 150, W = 754, S = 0.8 },
			}
		end
		local k = 0.9
		local px, py = 211.68 * k, 274.32 * k
		local x0 = (W - (P_CARD_W * k + 4 * px)) / 2
		local y0 = 112
		return {
			Board = false, K = k, Cols = 5, Rows = 2, StepX = px, StepY = py, X0 = x0, Y0 = y0,
			Pitch = W + 33, Fade = { L0 = -50, L1 = 40, R1 = W - 40, R0 = W + 50 },
			Text = { Name = 15.4, Sub = 0, Count = 19.4 }, NameLines = 2, Subtitles = false,
			Pager = { X = (W - P_PAGER_W * 0.85) / 2, Y = y0 + py + P_CARD_H * k + 34, K = 0.85 },
			Pop = { K = 1.1, X = (W - BOX_W * 1.1) / 2, Y = (H - BOX_H * 1.1) / 2 + 6 },
			Cur = L.Cur, Back = L.Back, BackFs = L.BackFs, TopBar = L.TopBar,
			Empty = { X = (W - 754) / 2, Y = 250, W = 754, S = 1 },
		}
	end
	local L = boardLayout()
	return {
		Board = true, K = 1, Cols = 5, Rows = 3, StepX = 211.68, StepY = 274.32, X0 = 439.4, Y0 = 148,
		-- a card pitch of 211.68 would put the next page's count splats on this page's last column: pages sit 1200 apart
		Pitch = 1200, Fade = { L0 = 360, L1 = 470, R1 = 1450, R0 = 1560 },
		Text = { Name = 14.832, Sub = 10.872, Count = 21.6 }, NameLines = 1, Subtitles = true,
		Pager = { X = 785, Y = 972, K = 1 },
		Pop = { K = 1, X = 656, Y = 395 },
		Cur = L.Cur, Back = L.Back, BackFs = L.BackFs, TopBar = L.TopBar,
		Empty = { X = 606, Y = 424, W = 754, S = 1 }, -- the user's Empty (state), centred at x 983
	}
end

function InventoryLayout.pages(mode: string, viewport: Vector2?): Geo
	local m: string = if MODES[mode] then mode else "PC"
	local vp = validSize(viewport) or REFERENCE[m]
	local touch = m == "Tablet" or m == "Phone"
	local W, H = BOARD_W, BOARD_H
	if touch then
		H = TOUCH_H[m]
		W = math.max(H * vp.X / vp.Y, TOUCH_MIN_W[m])
	end
	local boardScale = if m == "Console" then CONSOLE_SAFE else 1
	local fit = math.min(vp.X / W, vp.Y / H)
	local scale = fit * boardScale
	local ext = 0
	if m == "Wide" then
		ext = math.max(0, (vp.X / fit - BOARD_W) / 2)
	end
	local G = pagesLayout(m, W, H)
	local k = G.K
	local cw, ch = P_CARD_W * k, P_CARD_H * k
	local cols, rows = G.Cols, G.Rows
	local function slot(j: number): (number, number)
		return G.X0 + G.StepX * (j % cols), G.Y0 + G.StepY * math.floor(j / cols)
	end
	local function slotCentre(j: number): (number, number)
		local x, y = slot(j)
		return x + cw / 2, y + ch / 2
	end
	-- the strip's area: the fade zone across, the rows with room for the hover growth and the stamping count splats
	local bandTop = G.Y0 - 48 * k
	local bandBottom = G.Y0 + G.StepY * (rows - 1) + ch + 48 * k
	local band = box(G.Fade.L0, bandTop, G.Fade.R0 - G.Fade.L0, bandBottom - bandTop)
	local P = G.Pop
	local pw, ph = BOX_W * P.K, BOX_H * P.K
	local function currency(c: { [string]: any }): { [string]: any }
		return {
			Hold = c.Hold,
			Plus = c.Plus,
			Amount = withSize(c.Num, c.NumFs),
			Icon = c.Icon,
			Gain = { X = c.Icon.X + c.Icon.W * 0.2, Y = c.Hold.Y + c.Hold.H + 6, TextSize = c.NumFs * 0.9 },
		}
	end
	local back = withSize(G.Back, G.BackFs)
	return {
		Mode = m,
		Touch = touch,
		Board = G.Board,
		Viewport = vp,
		Canvas = { W = W, H = H },
		Aspect = W / H,
		BoardScale = boardScale,
		Scale = scale,
		Pins = { Left = -ext, Right = ext },
		K = k,
		Cols = cols,
		Rows = rows,
		PerPage = cols * rows,
		Pitch = G.Pitch,
		Fade = G.Fade,
		Slot = slot,
		SlotCentre = slotCentre,
		CardSize = { W = cw, H = ch },
		Band = band,
		Pager = { X = G.Pager.X, Y = G.Pager.Y, W = P_PAGER_W * G.Pager.K, H = P_PAGER_H * G.Pager.K, K = G.Pager.K },
		Popup = { X = P.X, Y = P.Y, W = pw, H = ph, K = P.K, CX = P.X + pw / 2, CY = P.Y + ph / 2 },
		Back = back,
		TopBar = G.TopBar,
		Coins = currency(G.Cur.Coins),
		Gems = currency(G.Cur.Gems),
		Empty = G.Empty,
		Text = {
			Name = G.Text.Name,
			Sub = G.Text.Sub,
			Count = G.Text.Count,
			Back = G.BackFs,
			Amount = G.Cur.Coins.NumFs,
		},
		NameLines = G.NameLines,
		Subtitles = G.Subtitles,
		Console = m == "Console",
		MinTap = if touch and scale > 0 then MIN_TAP_PT / scale else 0,
		Glyph = if m == "Console"
			then {
				B = box(back.X + back.W + 14, back.Y + 20, 44, 44),
				LB = box(G.Pager.X - 54, G.Pager.Y + 16, 44, 44),
				RB = box(G.Pager.X + P_PAGER_W * G.Pager.K + 10, G.Pager.Y + 16, 44, 44),
			}
			else nil,
	}
end

-- the pop-up's button row for the Pages look, Box px at k = 1 (scale by the pop-up's K yourself)
function InventoryLayout.pagesPopupRow(kind: string, amounts: { number }?): { [string]: Box }
	local out: { [string]: Box } = {}
	local n = if amounts ~= nil then #amounts else 0
	if kind == "Skin" or kind == "Title" then
		local x0 = P_ROW.Centre - (2 * P_ROW.Wide + P_ROW.AfterLead) / 2
		out.Inspect = box(x0, P_ROW.Y, P_ROW.Wide, P_ROW.H)
		out.Equip = box(x0 + P_ROW.Wide + P_ROW.AfterLead, P_ROW.Y, P_ROW.Wide, P_ROW.H)
		return out
	end
	local step = P_ROW.Amount + P_ROW.Gap
	if kind == "Use" then
		local total = P_ROW.Wide + (if n > 0 then P_ROW.AfterLead + n * P_ROW.Amount + (n - 1) * P_ROW.Gap else 0)
		local x0 = P_ROW.Centre - total / 2
		out.Desc = box(x0, P_ROW.Y, P_ROW.Wide, P_ROW.H)
		for j = 1, n do
			out["Open" .. j] = box(x0 + P_ROW.Wide + P_ROW.AfterLead + (j - 1) * step, P_ROW.Y, P_ROW.Amount, P_ROW.H)
		end
		return out
	end
	-- "Crate": only the amounts, centred (the user removed CONTENTS on 11-11)
	local total = if n > 0 then n * P_ROW.Amount + (n - 1) * P_ROW.Gap else 0
	local x0 = P_ROW.Centre - total / 2
	for j = 1, n do
		out["Open" .. j] = box(x0 + (j - 1) * step, P_ROW.Y, P_ROW.Amount, P_ROW.H)
	end
	return out
end

-- which page a 0-based card index lands on, and its slot there
function InventoryLayout.pageOf(index: number, perPage: number): (number, number)
	local per = math.max(1, perPage)
	return math.floor(index / per) + 1, index % per
end

function InventoryLayout.pageCount(n: number, perPage: number): number
	return math.max(1, math.ceil(math.max(0, n) / math.max(1, perPage)))
end

InventoryLayout.Constants = table.freeze({
	BoardW = BOARD_W,
	BoardH = BOARD_H,
	CardW = CARD_W,
	CardH = CARD_H,
	BoxW = BOX_W,
	BoxH = BOX_H,
	PhoneShort = PHONE_SHORT,
	WideAspect = WIDE_ASPECT,
	ConsoleSafe = CONSOLE_SAFE,
	MinTapPt = MIN_TAP_PT,
	Reference = REFERENCE,
	PageCardW = P_CARD_W,
	PageCardH = P_CARD_H,
	PagerW = P_PAGER_W,
	PagerH = P_PAGER_H,
})

return table.freeze(InventoryLayout)
