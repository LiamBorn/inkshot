--!strict
--[[
	CrateOpenModel — the pure rules of the opener's crate frame (Lobby Minimal, 2026-10-29; plan
	reference/lobby_minimal/screens/crates/NOTES.md (C1-C16), build record reference/lobby_minimal/build/crates/CHANGES.md).
	No instances, no clock: the binder (CrateController.CrateOpenScreen) asks it what to show and when.

	  Model.items(data) -> { Item }          a CrateShow Data's items, lowest rarity first, best last (C6; drop order
	                                         breaks ties); each with its skin / gun names and the refund
	  Model.best(items) -> Item?             the last (best) item
	  Model.refund(items) -> number          coins from duplicates
	  Model.title(crateId, n) / Model.buildLine(crateId, n)   "Koi Crate ×5" / "Opening 5 Koi Crates"
	  Model.again(count, left) -> number     the "Open ×N" count (min(count, left)); 0 = no button (C10)
	  Model.summary(items, crateId, left, phone?) -> string    the summary line (RichText)
	  Model.plan(items) -> Plan              when everything happens, seconds from Begin (C5, C7, C8)
	  Model.layout(n, mode) -> Layout        boxes in the shell's Content design px ("Desktop" 1792 x 832, "Phone" 983 x 411)
	  Model.crateIcon(crateId) -> string     the crate picture (InventoryModel.CrateIcons ids, already in the place)
	  Model.gunName(itemId) -> string        "Ink AK"
	  Model.Timing, Model.Guard              the numbers (the kit's motions placed in time)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)

local Model = {}

-- seconds from Begin (the frame's open). Every motion is one of the kit's (K1 / K2 / K5 / K8 / K10).
Model.Timing = table.freeze({
	Thumps = table.freeze({ 0.25, 0.5, 0.75 }), -- C5: K5 on the crate picture
	Build = 1.0, -- the build-up's length; then the cards come in (K1, 30 ms apart)
	FirstFlip = 0.3, -- after the cards start coming in
	Step = 0.26, -- between reveals, 1-5 crates (C8)
	StepMany = 0.16, -- 6-10 crates
	Beat = 0.3, -- the still beat before a Legendary (C7)
	Tail = 0.24, -- last reveal -> summary
	TailLeg = 0.42, -- ... when the last one is Legendary+
	NextTail = 0.24, -- a tap during the reveals: every card at once, the summary this much later
	AllTail = 0.36, -- Skip / Back during the build-up: the cards in, every card at once, the summary
	Wait = 10, -- s the build-up holds for a CrateShow that hasn't arrived, then the "saved" notice
})
Model.Guard = 0.4 -- s after the summary appears: its buttons ignore presses (a skip tap can't land on Done / Open)
Model.LegendaryOrder = 5 -- tier order from which a reveal gets the beat (Legendary, Mythic)

-- The crate pictures the Inventory uses: (2026-11-13, audit Modular client_ui_meta#34) each crate's Icon in CrateConfig
-- (one owner; was a copy of InventoryModel.CrateIcons)
Model.CrateIcons = (function(): { [string]: string }
	local out: { [string]: string } = {}
	for _, crate in CrateConfig.List do
		if type((crate :: any).Icon) == "string" then
			out[crate.Id] = (crate :: any).Icon
		end
	end
	return table.freeze(out)
end)()

export type Item = {
	Index: number, -- drop order in Data.Items
	SkinId: string,
	ItemId: string,
	Rarity: string,
	Order: number, -- 1 Common .. 6 Mythic
	Name: string, -- the skin's name
	Gun: string, -- "Ink AK"
	Refund: number, -- coins for a duplicate, 0 = new
	Dupe: boolean,
}

export type Plan = {
	Thumps: { number },
	CardsIn: number,
	Flips: { number }, -- per item (Model.items order)
	Big: { boolean }, -- the Legendary beat + press
	Summary: number,
}

export type Box = { X: number, Y: number, W: number, H: number }
export type Dims = {
	Pad: number,
	Label: number, -- rarity label top
	PicTop: number,
	PicH: number,
	Name: number,
	NameSize: number,
	Gun: number,
	Status: number,
	StatusH: number,
}
export type Layout = {
	Mode: string,
	W: number,
	H: number,
	Cards: { Box },
	Dims: Dims,
	Crate: Box, -- the build-up picture
	CrateLine: Box,
	Line: Box, -- the summary line
	Row: Box, -- the action row (Skip, then Open again + Done)
	AgainW: number,
	DoneW: number,
	Gap: number,
}

local CONTENT = table.freeze({
	Desktop = Vector2.new(1792, 832),
	Phone = Vector2.new(983, 411),
})
Model.Content = CONTENT

function Model.gunName(itemId: string?): string
	if type(itemId) ~= "string" or itemId == "" then
		return "Gun"
	end
	return (string.gsub(itemId, "(%l)(%u)", "%1 %2"))
end

function Model.crateIcon(crateId: string?): string
	return if crateId ~= nil then (Model.CrateIcons :: any)[crateId] or "" else ""
end

local function crateOf(crateId: string?): any
	return if crateId ~= nil then CrateConfig.ById[crateId] else nil
end

local function crateName(crateId: string?): string
	local crate = crateOf(crateId)
	return if crate ~= nil then crate.DisplayName else "Crate"
end

local function plural(name: string, n: number): string
	return if n == 1 then name else name .. "s"
end

function Model.title(crateId: string?, n: number): string
	local name = crateName(crateId)
	return if n > 1 then string.format("%s ×%d", name, n) else name
end

function Model.buildLine(crateId: string?, n: number): string
	return string.format("Opening %d %s", n, plural(crateName(crateId), n))
end

function Model.again(count: number, left: number): number
	if type(count) ~= "number" or type(left) ~= "number" then
		return 0
	end
	return math.clamp(math.min(math.floor(count), math.floor(left)), 0, CrateConfig.MaxOpen)
end

-- A CrateShow Data's items, lowest rarity first (C6). Unknown / broken entries are skipped.
function Model.items(data: any): { Item }
	local out: { Item } = {}
	local list = if type(data) == "table" and type(data.Items) == "table" then data.Items else {}
	for index, raw in list do
		if type(raw) ~= "table" or type(raw.SkinId) ~= "string" then
			continue
		end
		local skin = CrateConfig.SkinById[raw.SkinId]
		local rarity = if type(raw.Rarity) == "string" then raw.Rarity elseif skin ~= nil then skin.Rarity else "Common"
		local itemId = if type(raw.ItemId) == "string" then raw.ItemId elseif skin ~= nil then skin.ItemId else ""
		local refund = if type(raw.Refund) == "number" and raw.Refund > 0 then math.floor(raw.Refund) else 0
		table.insert(out, {
			Index = index,
			SkinId = raw.SkinId,
			ItemId = itemId,
			Rarity = rarity,
			Order = CrateConfig.tierOrder(rarity),
			Name = if skin ~= nil then skin.Name else raw.SkinId,
			Gun = Model.gunName(itemId),
			Refund = refund,
			Dupe = refund > 0 or raw.Dupe == true,
		})
	end
	table.sort(out, function(a: Item, b: Item): boolean
		if a.Order ~= b.Order then
			return a.Order < b.Order
		end
		return a.Index < b.Index
	end)
	return out
end

function Model.best(items: { Item }): Item?
	return items[#items]
end

function Model.refund(items: { Item }): number
	local total = 0
	for _, item in items do
		total += item.Refund
	end
	return total
end

local function fmt(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local out = string.reverse((string.gsub(string.reverse(s), "(%d%d%d)", "%1,")))
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return out
end
Model.fmt = fmt

local T1 = "#F2F3F5"
local T3 = "#6B7080"
local COIN = "#FFC83D"
local function strong(s: string): string
	return string.format('<font color="%s"><b>%s</b></font>', T1, s)
end
local function coins(n: number): string
	return string.format('<font color="%s"><b>+%s coins</b></font>', COIN, fmt(n))
end
local SEP = string.format('<font color="%s">  ·  </font>', T3)

-- The summary line (RichText; the label's own colour is T2).
function Model.summary(items: { Item }, crateId: string?, left: number?, phone: boolean?): string
	local n = #items
	local parts = {}
	if n == 1 then
		local only = items[1]
		if only.Dupe then
			table.insert(parts, "Duplicate " .. coins(only.Refund))
		else
			table.insert(parts, strong("New skin") .. " for the " .. only.Gun)
			table.insert(parts, "pick it in Loadout")
		end
	elseif n > 1 then
		local fresh = 0
		for _, item in items do
			if not item.Dupe then
				fresh += 1
			end
		end
		local dupes = n - fresh
		table.insert(parts, strong(tostring(n)) .. " opened")
		if fresh > 0 then
			table.insert(parts, strong(tostring(fresh)) .. " new")
		end
		if dupes > 0 then
			table.insert(parts, strong(tostring(dupes)) .. " " .. plural("duplicate", dupes) .. " " .. coins(Model.refund(items)))
		end
		local best = Model.best(items)
		if best ~= nil and not (phone and n > 5) then
			table.insert(parts, "Best: " .. strong(best.Name))
		end
	end
	if left ~= nil and left <= 0 then
		table.insert(parts, "No " .. plural(crateName(crateId), 2) .. " left")
	end
	return table.concat(parts, SEP)
end

-- When everything happens, seconds from Begin (no skips).
function Model.plan(items: { Item }): Plan
	local T = Model.Timing
	local n = #items
	local step = if n > 5 then T.StepMany else T.Step
	local flips, big = {}, {}
	local t = T.Build + T.FirstFlip
	for i = 1, n do
		local isBig = items[i].Order >= Model.LegendaryOrder
		if isBig and i > 1 then
			t += T.Beat
		end
		flips[i] = t
		big[i] = isBig
		t += step
	end
	local last = if n > 0 then flips[n] else T.Build + T.FirstFlip
	local lastBig = n > 0 and big[n]
	return {
		Thumps = table.clone(T.Thumps) :: { number },
		CardsIn = T.Build,
		Flips = flips,
		Big = big,
		Summary = last + (if lastBig then T.TailLeg else T.Tail),
	}
end

-- Boxes in the shell's Content (design px). Mirrors screens/crates/crates.js layout() and NOTES §3.
function Model.layout(n: number, mode: string?): Layout
	local phone = mode == "Phone"
	local size = if phone then CONTENT.Phone else CONTENT.Desktop
	local W, H = size.X, size.Y
	local count = math.clamp(math.floor(n), 1, CrateConfig.MaxOpen)
	local w, h, gap, rowGap, perRow
	local dims: Dims
	if count == 1 then
		perRow, gap, rowGap = 1, 0, 0
		if phone then
			w, h = 300, 270
			dims = { Pad = 18, Label = 16, PicTop = 40, PicH = 120, Name = 172, NameSize = 22, Gun = 200, Status = 232, StatusH = 26 }
		else
			w, h = 420, 520
			dims = { Pad = 28, Label = 28, PicTop = 64, PicH = 260, Name = 348, NameSize = 28, Gun = 390, Status = 450, StatusH = 28 }
		end
	elseif count <= 5 then
		perRow, rowGap = count, 0
		if phone then
			w, h, gap = 183, 236, 17
			dims = { Pad = 14, Label = 14, PicTop = 36, PicH = 92, Name = 136, NameSize = 18, Gun = 162, Status = 196, StatusH = 26 }
		else
			w, h, gap = 296, 400, 24
			dims = { Pad = 24, Label = 24, PicTop = 56, PicH = 180, Name = 256, NameSize = 22, Gun = 290, Status = 350, StatusH = 26 }
		end
	else
		perRow = 5
		if phone then
			w, h, gap, rowGap = 183, 148, 17, 10 -- 2 rows + line + buttons = 410 of the 411 px content
			dims = { Pad = 12, Label = 10, PicTop = 28, PicH = 52, Name = 84, NameSize = 16, Gun = 104, Status = 122, StatusH = 22 }
		else
			w, h, gap, rowGap = 296, 300, 24, 20
			dims = { Pad = 20, Label = 20, PicTop = 46, PicH = 120, Name = 182, NameSize = 22, Gun = 214, Status = 254, StatusH = 26 }
		end
	end
	local rows = math.ceil(count / perRow)
	local cardsH = rows * h + (rows - 1) * rowGap
	local gapA, lineH, gapB = (if phone then 14 else 44), (if phone then 20 else 24), (if phone then 14 else 36)
	local top = math.floor((H - (cardsH + gapA + lineH + gapB + 56)) / 2 + 0.5)
	local cards: { Box } = {}
	for i = 1, count do
		local row = (i - 1) // perRow
		local inRow = math.min(perRow, count - row * perRow)
		local col = (i - 1) - row * perRow
		local rw = inRow * w + (inRow - 1) * gap
		cards[i] = { X = math.floor((W - rw) / 2 + 0.5) + col * (w + gap), Y = top + row * (h + rowGap), W = w, H = h }
	end
	local lineY = top + cardsH + gapA
	local rowY = lineY + lineH + gapB
	local crateW = if phone then 300 else 480
	local crateH = math.floor(crateW * 272 / 428 + 0.5) -- the Koi art's shape; ScaleType Fit keeps the others whole
	local crateY = math.floor(top + (cardsH - crateH) / 2 + 0.5) - (if phone then 10 else 24)
	return {
		Mode = if phone then "Phone" else "Desktop",
		W = W,
		H = H,
		Cards = cards,
		Dims = dims,
		Crate = { X = math.floor((W - crateW) / 2 + 0.5), Y = crateY, W = crateW, H = crateH },
		CrateLine = { X = 0, Y = crateY + crateH + (if phone then 14 else 32), W = W, H = 24 },
		Line = { X = 0, Y = lineY, W = W, H = lineH },
		Row = { X = 0, Y = rowY, W = W, H = 56 },
		AgainW = if phone then 196 else 220,
		DoneW = if phone then 180 else 240,
		Gap = 16,
	}
end

return table.freeze(Model)
