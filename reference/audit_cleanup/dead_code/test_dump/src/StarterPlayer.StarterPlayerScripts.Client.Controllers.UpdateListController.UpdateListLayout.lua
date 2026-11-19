--!strict
--[[
	UpdateListController.UpdateListLayout — which layout the Update List gets on each device, and every rect of it
	(2026-11-11, Update List build, session ul-screen; reference/update_list/PLAN.md §6, the preview engine's UL.geom in
	preview/updatelist.js; build/CONTRACT.md §3). Pure: no services, no instances. Spec: Tests.UpdateList["UpdateListScreen.spec"].

	  UpdateListLayout.kind(device, viewH, tenFoot) -> "PC" | "TV" | "Tablet" | "Phone"
	      device "PC" | "Touch" | "Pad". Touch: a screen under PhoneHeight points tall is a phone (Party's rule). A pad on a
	      ten-foot screen is the TV. A pad on a PC keeps the PC board (with the ring and the pad glyphs).
	  UpdateListLayout.geom(kind, viewW, viewH) -> Geom      the layout in its board's units:
	      PC / TV   the Figma board, 1920 x 1080 (the template's 16:9 Board; the TV board x TvScale inside title-safe);
	                4 cards a page; Title / Pager / Close stay where the template has them.
	      Tablet    a touch board TabletHeight (800) units tall and as wide as the screen's aspect: cards x 0.9, 3 a page,
	                the description kept (≈ 14 pt), boxes 64 px, the opened card x 1.12.
	      Phone     a touch board PhoneBoardHeight (507) units tall: cards x 0.74, 3 a page, names only 25 % bigger,
	                boxes 58 px (44 pt), the opened card sideways (picture left, panel right, description at 22 px).
	      (The touch numbers are the preview's 1067 x 800 tablet and 1097 x 507 phone; a wider screen centres the row.)
	  UpdateListLayout.slotX(g, slot, count) -> number   a card's left edge on its page (slot 0-based); a short last
	                                                     page is centred (D9)
	  UpdateListLayout.unitPx(g, viewW, viewH) -> number  screen px per board unit
	  UpdateListLayout.Card / .FSK / .Panel             the card's design px (the template's Card1), the importer's text factor
]]

local UpdateListLayout = {}

export type Kind = "PC" | "TV" | "Tablet" | "Phone"

export type Box = { X: number, Y: number, F: number }

export type DetailGeom = {
	K: number, -- the opened card's scale (board units per card px)
	Cy: number, -- its centre's y
	BodyFs: number, -- the whole description's size (card px)
	BodyLh: number,
	PanelTop: number, -- the opened panel's top (card px)
	Side: { Px: number, Py: number, Pw: number }?, -- a phone: the panel beside the picture
}

export type Geom = {
	Kind: Kind,
	Touch: boolean,
	DW: number, -- the board in units
	DH: number,
	Board: number, -- the board's size inside the safe area (TV 0.92, else 1)
	K: number, -- card scale
	Per: number, -- cards a page
	Step: number, -- units between card left edges
	Slot0: number, -- the first slot's left edge
	CardY: number, -- the cards' top edge
	Pitch: number, -- units between pages
	C0: number, -- the first / last slot's centre and the edge-fade zone (E5)
	CN: number,
	ZW: number,
	Title: { Cx: number, Y: number, Fs: number },
	Pager: Box,
	Close: Box,
	Body: boolean, -- the description shows on the cards
	HeadBump: number, -- the name's size factor
	HeadW: number, -- the name's box width (card px)
	Detail: DetailGeom,
}

UpdateListLayout.PhoneHeight = 500 -- points: a touch screen shorter than this gets the phone layout (Party's rule)
UpdateListLayout.TvScale = 0.92 -- the board inside the title-safe area
UpdateListLayout.PhoneBoardHeight = 507 -- the preview's phone (1097 x 507)
UpdateListLayout.TabletHeight = 800 -- the preview's tablet (1067 x 800)
UpdateListLayout.FSK = 1.155 -- Figma Fredoka -> Roblox FredokaOne (the importer's factor, D5)

-- the card in its own design px (Figma News card 1993:42 = the template's Card1; PLAN §3 copy fixes)
UpdateListLayout.Card = table.freeze({
	W = 350,
	H = 459,
	ArtH = 336, -- the picture's box (its top ~53 px is the pop-out)
	PanelY = 307, -- the torn white panel (Figma)
	PanelH = 152,
	Head = table.freeze({ X = 23, Y = 25, W = 225, Fs = 21.9 }), -- in the panel; Fs = Figma px (x FSK in Roblox)
	Body = table.freeze({ X = 24, Y = 83, W = 273, Fs = 13.7 }),
	Tag = table.freeze({ Cx = 329, Bottom = 413.05, Len = 82, H = 15.8, Chars = 8 }), -- "UPDATE 5": its bottom end, D4 / item 5
	Gap = 0.4, -- px between the name's last line and the description (the preview's)
	Lines = table.freeze({ OneLine = 4, TwoLines = 3 }), -- D4: the description's lines under a one / two-line name
	MinShrink = 0.7, -- D4: a long name shrinks to 70 % at most
	ShrinkStep = 0.96,
})

-- the template's panel picture: 704 x 308 (2 x 352 x 154), drawn 1 px outside the Figma panel on every side
UpdateListLayout.Panel = table.freeze({
	Margin = 1,
	SliceCenter = Rect.new(40, 60, 664, 264), -- CONTRACT §2: the opened card's 9-slice
	ImageScale = 2, -- image px per card px
})

function UpdateListLayout.kind(device: string, viewH: number, tenFoot: boolean): Kind
	if device == "Touch" then
		return if viewH < UpdateListLayout.PhoneHeight then "Phone" else "Tablet"
	end
	if tenFoot then
		return "TV"
	end
	return "PC"
end

local function finish(g: any): Geom
	local w = UpdateListLayout.Card.W * g.K
	g.Pitch = g.Per * g.Step
	g.C0 = g.Slot0 + w / 2
	g.CN = g.Slot0 + (g.Per - 1) * g.Step + w / 2
	g.ZW = 0.6 * w
	return g :: Geom
end

local function board(kind: Kind): Geom
	return finish({
		Kind = kind,
		Touch = false,
		DW = 1920,
		DH = 1080,
		Board = if kind == "TV" then UpdateListLayout.TvScale else 1,
		K = 1,
		Per = 4,
		Step = 400,
		Slot0 = 183,
		CardY = 310,
		Title = { Cx = 960.5, Y = 113, Fs = 75 * UpdateListLayout.FSK },
		Pager = { X = 785, Y = 893, F = 1 },
		Close = { X = 1662, Y = 120, F = 1 },
		Body = true,
		HeadBump = 1,
		HeadW = UpdateListLayout.Card.Head.W,
		Detail = { K = 1.3, Cy = 566, BodyFs = 17.5, BodyLh = 20.5, PanelTop = 307 },
	})
end

-- a touch board: base units tall, as wide as the screen; too narrow a screen gets a taller board (content centred)
local function touchBoard(base: number, minW: number, viewW: number, viewH: number): (number, number, number)
	local aspect = if viewH > 0 and viewW > 0 then viewW / viewH else 16 / 9
	local dh = base
	local dw = dh * aspect
	if dw < minW then
		dw = minW
		dh = dw / aspect
	end
	return dw, dh, (dh - base) / 2
end

function UpdateListLayout.geom(kind: Kind, viewW: number, viewH: number): Geom
	if kind == "Phone" then
		local k, step = 0.74, 293
		local span = 2 * step + UpdateListLayout.Card.W * k
		local dw, dh, oy = touchBoard(UpdateListLayout.PhoneBoardHeight, span + 16, viewW, viewH)
		local f = 0.763
		return finish({
			Kind = kind,
			Touch = true,
			DW = dw,
			DH = dh,
			Board = 1,
			K = k,
			Per = 3,
			Step = step,
			Slot0 = (dw - span) / 2,
			CardY = 76 + oy,
			Title = { Cx = dw / 2, Y = 6 + oy, Fs = 50 },
			Pager = { X = (dw - 350 * f) / 2, Y = 438 + oy, F = f },
			Close = { X = dw - 18 - 75 * f, Y = 8 + oy, F = f },
			Body = false,
			HeadBump = 1.25,
			HeadW = 290,
			Detail = { K = 1, Cy = 276 + oy, BodyFs = 21.9, BodyLh = 25, PanelTop = 307, Side = { Px = 330, Py = 22, Pw = 430 } },
		})
	elseif kind == "Tablet" then
		local k, step = 0.9, 351
		local span = 2 * step + UpdateListLayout.Card.W * k
		local dw, dh, oy = touchBoard(UpdateListLayout.TabletHeight, span + 16, viewW, viewH)
		local f = 0.842
		return finish({
			Kind = kind,
			Touch = true,
			DW = dw,
			DH = dh,
			Board = 1,
			K = k,
			Per = 3,
			Step = step,
			Slot0 = (dw - span) / 2,
			CardY = 168 + oy,
			Title = { Cx = dw / 2, Y = 42 + oy, Fs = 72 },
			Pager = { X = (dw - 350 * f) / 2, Y = 650 + oy, F = f },
			Close = { X = dw - 25 - 75 * f, Y = 48 + oy, F = f },
			Body = true,
			HeadBump = 1,
			HeadW = UpdateListLayout.Card.Head.W,
			Detail = { K = 1.12, Cy = 420 + oy, BodyFs = 17.5, BodyLh = 20.5, PanelTop = 307 },
		})
	end
	return board(if kind == "TV" then "TV" else "PC")
end

-- a card's left edge on its page: the slots, or a short last page centred (D9)
function UpdateListLayout.slotX(g: Geom, slot: number, count: number): number
	if count >= g.Per then
		return g.Slot0 + slot * g.Step
	end
	local span = (count - 1) * g.Step + UpdateListLayout.Card.W * g.K
	return g.DW / 2 - span / 2 + slot * g.Step
end

-- screen px per board unit for a safe area of viewW x viewH px
function UpdateListLayout.unitPx(g: Geom, viewW: number, viewH: number): number
	if g.Touch then
		return if g.DH > 0 then viewH / g.DH else 0
	end
	return math.min(viewW / g.DW, viewH / g.DH) * g.Board
end

-- the length of the vertical "UPDATE N" box (card px) for its text: the template's 82 px fits "UPDATE 5"; a longer
-- number grows the box upward from its bottom end at the same text size (item 5)
function UpdateListLayout.tagLength(text: string): number
	local tag = UpdateListLayout.Card.Tag
	local n = #text
	if n <= tag.Chars then
		return tag.Len
	end
	return tag.Len * n / tag.Chars * 1.06
end

return UpdateListLayout
