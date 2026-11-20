--!strict
--[[
	TasksLayout — the TASKS screen's numbers and pure helpers (TASKS build, 2026-11-19; reference/tasks_plan/PLAN.md §3 / §6,
	build/CHANGES.md). Child of PassController.Tasks. Nothing here touches an Instance.

	Board px = the Figma frame "Teleporting" 2226:2698 (1920 x 1080). The frame's rows were drawn from a 2000 x 1301 capture,
	so the list's rhythm is kept in capture px and mapped (MX / MY, the preview's own mapping): a card's frame top
	TasksLayout.cardTop(yb), a timer / header row's top TasksLayout.rowTop(y), a divider's line MY(y).

	  TasksLayout.list(rows, figmaCut?) -> List          the list's items (timers, cards, dividers, headers) in board px
	  TasksLayout.device(input, w, h, override?) -> "PC" | "Wide" | "Console" | "Tablet" | "Phone"
	  TasksLayout.place(device, w, h) -> Place           the board size + Fit, each group's spot and scale, text bumps
	  TasksLayout.rows(view, quests, rerolls, cfg?) -> { Row }   the screen's rows from the live views (PLAN §4)
	  TasksLayout.pays(row) -> string                    "+250 coins · +10 gems · +50 PASS XP" (the task card, D5)
	  TasksLayout.hms(seconds) / days(seconds) / count(a, b) / amount(n)   "8:22:47", "5 DAYS 8 HOURS", "6/15", "x1,000"
	  TasksLayout.actionFor(row, rerolls) -> "Skip" | "Claim" | nil   the task card's button (hide-until-usable)
]]

local TasksLayout = {}

-- ---------- the board and the capture mapping ----------
TasksLayout.Board = Vector2.new(1920, 1080)
TasksLayout.PhoneCanvas = Vector2.new(1097, 507) -- the plan's phone canvas (844 x 390 pt at 1.3)
TasksLayout.PhoneHeight = 500 -- a touch screen shorter than this is a phone (MissionsLayout's rule)
TasksLayout.TopBarGap = 4 -- (2026-11-20, scale pass T2) px kept under Roblox's top-bar buttons on a phone
TasksLayout.SafeScale = 0.92 -- console / TV title-safe board
local K = 1010 / 1051
local function MX(x: number): number
	return x * 0.96
end
local function MY(y: number): number
	return (y - 161) * K + 35
end
TasksLayout.MX = MX
TasksLayout.MY = MY
function TasksLayout.cardTop(yb: number): number
	return MY(yb - 10.5) + 0.3 -- 369.24 / 656.58 / 839.17 in the frame
end
function TasksLayout.rowTop(y: number): number
	return MY(y) + 0.31 -- 301.5 / 545.6 / 593.63 / 776.22 in the frame
end

-- the list's window (Panel 2408:1806, List Mask 2408:1811)
TasksLayout.Clip = { X = 149.02, Top = 290.92, W = 772.8, Bottom = 977.07 }
TasksLayout.PanelTop = 226.54
TasksLayout.HeaderGap = 36 -- M14: a section's header lands this far under the list's top edge (clear of the 28 px fade)
TasksLayout.Edge = 28

-- the templates' own anchors (template_tasks.lua builds them at these spots)
TasksLayout.CardTemplateTop = 369.24 -- Card: frame top; its box = (155.92, top - 11.92, 757.56, 128.59)
TasksLayout.CardBox = { X = 155.92, DY = -11.92, W = 757.56, H = 128.59 }
TasksLayout.TimerTemplateTop = 301.49 -- Timer: row top; box (184.22, top - 2, 330, 73.91)
TasksLayout.TimerBox = { X = 184.22, DY = -2.0, W = 330, H = 73.91 }
TasksLayout.HeaderTemplateTop = 545.6 -- Header: row top; box (174.92, top - 10, 740, 63.3)
TasksLayout.HeaderBox = { X = 174.92, DY = -10, W = 740, H = 63.3 }
TasksLayout.DividerTemplateY = 499.94 -- Divider: line y; box (171.1, y - 2.9, 738.24, 5.8)
TasksLayout.DividerBox = { X = 171.1, DY = -2.9, W = 738.24, H = 5.8 }

-- the bars (card: Fill 2408:1856 at x 300.7, 312 wide with its 3.84 px slant; the task card: Fill 2408:2038)
TasksLayout.CardBar = { Left = 300.7, Full = 308.16, Min = 13.44, Slant = 3.84, ClipLeft = 299.7 }
TasksLayout.DetailBar = { Left = 1338.46, Full = 321.6, Min = 11.52, Slant = 2.88, ClipLeft = 1337.46 }
function TasksLayout.fillWidth(bar: any, f: number): number
	if f ~= f or f <= 0.0005 then
		return 0
	end
	return math.max(bar.Min, math.min(1, f) * bar.Full)
end

-- the reward tiles (Tile 2408:1858 / 2408:1867): slot 1 / 2 boxes relative to the card's frame top
TasksLayout.Tiles = {
	{ X = 674.14, DY = 12.98, W = 80.64, H = 80.72, AmountRight = 764.5 },
	{ X = 781.66, DY = 12.98, W = 82.56, H = 80.72, AmountRight = 872.6 },
}
TasksLayout.TileColors = {
	Coins = { "FFA53A", "E4741A" },
	Gems = { "F646FF", "E23AF2" }, -- the frame's own pink tile
	Xp = { "4EDFFF", "2FCDF5" }, -- the frame's own cyan tile (+ its XP book)
	Item = { "C08CFF", "7D3FE0" },
	Crate = { "C08CFF", "7D3FE0" },
	Title = { "8A93A3", "4A5262" },
}

-- ---------- formats ----------
local function whole(n: any): number
	return if type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge then math.floor(n) else 0
end
function TasksLayout.comma(n: number): string
	local s = tostring(math.abs(whole(n)))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (if n < 0 then "-" else "") .. out
end
-- "8:22:47" (the frame's day timers): ceil'd seconds, so it reads 0:59:59 one hour before
function TasksLayout.hms(seconds: number): string
	local s = math.max(0, math.ceil((if seconds == seconds then seconds else 0) - 1e-6))
	local h, m = math.floor(s / 3600), math.floor((s % 3600) / 60)
	return string.format("%d:%02d:%02d", h, m, s % 60)
end
-- "5 DAYS 8 HOURS" (the weekly timer), "1 DAY 1 HOUR"; under a day the clock
function TasksLayout.days(seconds: number): string
	local s = math.max(0, math.ceil((if seconds == seconds then seconds else 0) - 1e-6))
	local d, h = math.floor(s / 86400), math.floor((s % 86400) / 3600)
	if d <= 0 then
		return TasksLayout.hms(s)
	end
	return string.format("%d DAY%s %d HOUR%s", d, if d == 1 then "" else "S", h, if h == 1 then "" else "S")
end
function TasksLayout.count(a: number, b: number): string
	return TasksLayout.comma(a) .. "/" .. TasksLayout.comma(b)
end
-- "x250" with the x at 72 % (RichText; the frame's x is 18 px beside 25 px digits)
function TasksLayout.amount(n: number, size: number?): string
	return string.format('<font size="%d">x</font>%s', math.floor((size or 25) * 0.72 + 0.5), TasksLayout.comma(n))
end
-- seconds left on a day timer that turns orange (E7): as it reads 0:59:59
function TasksLayout.underHour(seconds: number): boolean
	return math.ceil((if seconds == seconds then seconds else 0) - 1e-6) < 3600
end

-- ---------- the rows (PLAN §4: the live views) ----------
export type Tile = { Kind: string, Amount: number, ItemId: string? }
export type Row = {
	Key: string, -- "Weekly.1", "Daily.3", "Special.2", "Tier.5"
	Section: string, -- "Weekly" | "Daily" | "Special" | "Track"
	Kind: string, -- the CLAIM kind: "Weekly" (never claimed) | "Daily" | "Special" | "Tier"
	Slot: number,
	Text: string, -- in its own case (Luckiest Guy draws lowercase as small capitals)
	Progress: number,
	Target: number,
	CountText: string?, -- tiers: "TIER 5 · 120/200 XP" | "TIER 5"
	Tiles: { Tile }, -- what it pays (the card shows the first two)
	Xp: number?, -- PASS XP a CLAIM adds (daily 50, special 100)
	State: string, -- "Open" | "Done" (a weekly: paid; else claimable) | "Claimed" | "Locked" (a tier not reached)
	NoBar: boolean?, -- tiers other than the next one
	Tier: number?,
	Per: string?, -- "Day" | "Week": which timer the task card shows
}

local function names(cfg: any): any
	return if type(cfg) == "table" then cfg else {}
end
-- an item's / crate's / title's display name
function TasksLayout.itemName(kind: string, id: string?, cfg: any?): string
	local c = names(cfg)
	if kind == "Item" and id ~= nil and type(c.Items) == "table" and type(c.Items[id]) == "table" then
		return tostring(c.Items[id].Name)
	elseif kind == "Crate" and id ~= nil and type(c.Crates) == "table" and type(c.Crates[id]) == "table" then
		return tostring(c.Crates[id].DisplayName)
	elseif kind == "Title" and id ~= nil and type(c.Titles) == "table" and type(c.Titles[id]) == "table" then
		return tostring(c.Titles[id].DisplayName) .. " title"
	end
	return id or kind
end
local function tierName(reward: any, cfg: any?): string
	local kind = tostring(reward.Kind)
	local n = whole(reward.Amount)
	if kind == "Coins" then
		return TasksLayout.comma(n) .. " coins"
	elseif kind == "Gems" then
		return TasksLayout.comma(n) .. " gems"
	end
	return TasksLayout.itemName(kind, reward.ItemId, cfg)
end
-- the special rows' words in their own case (the view's Title is upper case)
local SPECIAL_TEXT = { Daily3 = "Complete %d daily challenges", Weekly3 = "Complete all %d weekly quests" }

-- view = MissionsController:GetView() (nil before the first draw); quests = QuestController:GetQuests();
-- cfg = { Xp = MissionsConfig.Xp, QuestRewards = ConsumableConfig.QuestRewards, Items, Crates, Titles, Track = rewards }
function TasksLayout.rows(view: any, quests: any, cfg: any?): { Row }
	local c = names(cfg)
	local xp = if type(c.Xp) == "table" then c.Xp else { Daily = 50, Special = 100 }
	local rows: { Row } = {}
	-- weekly quests (QuestService: slot 1 / 2 / 3 = Easy / Medium / Hard; paid the moment they finish)
	if type(quests) == "table" and quests.Enabled ~= false and type(quests.Slots) == "table" then
		for i, s in quests.Slots do
			if type(s) == "table" then
				local target = math.max(1, whole(s.Target))
				local progress = math.min(whole(s.Progress), target)
				local tiles: { Tile } = {}
				if type(s.Reward) == "table" and whole(s.Reward.Amount) > 0 then
					table.insert(tiles, { Kind = tostring(s.Reward.Kind or "Coins"), Amount = whole(s.Reward.Amount) })
				end
				local item = if type(c.QuestRewards) == "table" then c.QuestRewards[i] else nil
				if type(item) == "string" then
					table.insert(tiles, { Kind = "Item", Amount = 1, ItemId = item })
				end
				table.insert(rows, {
					Key = "Weekly." .. i, Section = "Weekly", Kind = "Weekly", Slot = i,
					Text = tostring(s.Text or ""), Progress = progress, Target = target, Tiles = tiles,
					State = if s.Done == true or progress >= target then "Done" else "Open", Per = "Week",
				})
			end
		end
	end
	if type(view) ~= "table" then
		return rows
	end
	-- dailies (MissionsService: 250 coins + 10 gems + 50 PASS XP, paid on CLAIM)
	for i, d in (if type(view.Daily) == "table" then view.Daily else {}) do
		if type(d) == "table" then
			local tiles: { Tile } = {}
			if whole(d.Coins) > 0 then
				table.insert(tiles, { Kind = "Coins", Amount = whole(d.Coins) })
			end
			if whole(d.Gems) > 0 then
				table.insert(tiles, { Kind = "Gems", Amount = whole(d.Gems) })
			end
			local text = if type(d.Text) == "string" and d.Text ~= "" then d.Text else tostring(d.Title or "")
			table.insert(rows, {
				Key = "Daily." .. i, Section = "Daily", Kind = "Daily", Slot = if whole(d.Slot) > 0 then whole(d.Slot) else i,
				Text = text, Progress = whole(d.Progress), Target = math.max(1, whole(d.Target)), Tiles = tiles,
				Xp = whole(xp.Daily), State = if d.Claimed == true then "Claimed" elseif d.Done == true then "Done" else "Open",
				Per = "Day",
			})
		end
	end
	-- specials (Daily3: 500 coins + 100 XP; Weekly3: 1,000 coins + 25 gems + 100 XP; CLAIM)
	for i, s in (if type(view.Special) == "table" then view.Special else {}) do
		if type(s) == "table" then
			local tiles: { Tile } = {}
			if whole(s.Coins) > 0 then
				table.insert(tiles, { Kind = "Coins", Amount = whole(s.Coins) })
			end
			if whole(s.Gems) > 0 then
				table.insert(tiles, { Kind = "Gems", Amount = whole(s.Gems) })
			elseif whole(xp.Special) > 0 then
				table.insert(tiles, { Kind = "Xp", Amount = whole(xp.Special) })
			end
			local fmt = SPECIAL_TEXT[tostring(s.Id)]
			local text = if fmt ~= nil then string.format(fmt, math.max(1, whole(s.Target))) else tostring(s.Title or "")
			table.insert(rows, {
				Key = "Special." .. i, Section = "Special", Kind = "Special", Slot = if whole(s.Slot) > 0 then whole(s.Slot) else i,
				Text = text, Progress = whole(s.Progress), Target = math.max(1, whole(s.Target)), Tiles = tiles,
				Xp = whole(xp.Special), State = if s.Claimed == true then "Claimed" elseif s.Done == true then "Done" else "Open",
				Per = if tostring(s.Id) == "Weekly3" then "Week" else "Day",
			})
		end
	end
	-- the season's tiers (D12 ★ 11-18: the list's last section; CLAIM on reached tiers, the next tier's XP bar)
	local track = view.Track
	if type(track) == "table" and type(track.Rows) == "table" then
		local tier, tierXp, xpNow = whole(track.Tier), math.max(1, whole(track.TierXp)), whole(track.Xp)
		for _, r in track.Rows do
			if type(r) == "table" then
				local n = whole(r.Tier)
				local nextUp = n == tier + 1
				local reward = { Kind = tostring(r.Kind or "Coins"), Amount = whole(r.Amount), ItemId = r.ItemId }
				table.insert(rows, {
					Key = "Tier." .. n, Section = "Track", Kind = "Tier", Slot = n, Tier = n,
					Text = tierName(reward, cfg), Progress = if nextUp then xpNow else 1, Target = if nextUp then tierXp else 1,
					CountText = if nextUp then string.format("TIER %d · %d/%d XP", n, xpNow, tierXp) else string.format("TIER %d", n),
					Tiles = { { Kind = reward.Kind, Amount = math.max(1, reward.Amount), ItemId = reward.ItemId } },
					State = if r.Claimed == true then "Claimed" elseif r.Reached == true then "Done" elseif nextUp then "Open" else "Locked",
					NoBar = not nextUp and r.Reached ~= true, Per = "Tier",
				})
			end
		end
	end
	return rows
end

-- what a task pays, in words (the task card's line under its title, D5)
function TasksLayout.pays(row: Row, cfg: any?): string
	local parts = {}
	for _, t in row.Tiles do
		if t.Kind == "Coins" then
			table.insert(parts, "+" .. TasksLayout.comma(t.Amount) .. " coins")
		elseif t.Kind == "Gems" then
			table.insert(parts, "+" .. TasksLayout.comma(t.Amount) .. " gems")
		elseif t.Kind ~= "Xp" then
			table.insert(parts, "+" .. TasksLayout.itemName(t.Kind, t.ItemId, cfg))
		end
	end
	local xp = row.Xp
	if xp == nil then
		for _, t in row.Tiles do
			if t.Kind == "Xp" then
				xp = t.Amount
			end
		end
	end
	if xp ~= nil and xp > 0 then
		table.insert(parts, "+" .. xp .. " PASS XP")
	end
	return table.concat(parts, " · ")
end

-- the task card's button: SKIP TASK on an unfinished weekly while a Quest Reroll is owned; CLAIM on a finished daily,
-- special or reached tier; nothing otherwise (hidden, not greyed: the 11-04 rule)
function TasksLayout.actionFor(row: Row?, rerolls: number): string?
	if row == nil then
		return nil
	end
	if row.Kind == "Weekly" then
		return if row.State == "Open" and rerolls > 0 then "Skip" else nil
	end
	return if row.State == "Done" then "Claim" else nil
end

-- ---------- the list (the frame's rhythm, capture px; PLAN §3) ----------
-- weekly: timer row 438, cards every 123 from 519; a divider 125.5 below a section's last card; a header 47.5 below it;
-- a daily = its timer (+50) and its card (+76 below the timer), every 190; SPECIAL and PASS: cards every 123 from +76
export type Item = { Kind: string, Key: string, Top: number, Section: string?, Row: Row?, Label: string? }
export type List = { Items: { Item }, Sections: { [string]: number }, Order: { string }, EndY: number, Cards: { Item } }

function TasksLayout.list(rows: { Row }): List
	local by: { [string]: { Row } } = { Weekly = {}, Daily = {}, Special = {}, Track = {} }
	for _, r in rows do
		local list = by[r.Section]
		if list ~= nil then
			table.insert(list, r)
		end
	end
	local items: { Item } = {}
	local sections: { [string]: number } = {}
	local order: { string } = {}
	local cards: { Item } = {}
	local function card(r: Row, yb: number)
		local it: Item = { Kind = "Card", Key = r.Key, Top = TasksLayout.cardTop(yb), Section = r.Section, Row = r }
		table.insert(items, it)
		table.insert(cards, it)
	end
	local lastYb = 519 - 123
	-- WEEKLY: the week's timer and the quests
	sections.Weekly = TasksLayout.rowTop(438)
	table.insert(order, "Weekly")
	table.insert(items, { Kind = "Timer", Key = "Timer.Week", Top = TasksLayout.rowTop(438), Section = "Weekly" })
	for i, r in by.Weekly do
		lastYb = 519 + 123 * (i - 1)
		card(r, lastYb)
	end
	local endY = lastYb + 125
	local function head(name: string, label: string): number
		local dv = lastYb + 125.5
		table.insert(items, { Kind = "Divider", Key = "Divider." .. name, Top = MY(dv) })
		local st = dv + 47.5
		sections[name] = TasksLayout.rowTop(st)
		table.insert(order, name)
		table.insert(items, { Kind = "Header", Key = "Header." .. name, Top = TasksLayout.rowTop(st), Section = name, Label = label })
		return st
	end
	if #by.Daily > 0 then
		local st = head("Daily", "DAILY")
		for i, r in by.Daily do
			local ty = st + 50 + 190 * (i - 1)
			table.insert(items, { Kind = "Timer", Key = "Timer.Daily." .. i, Top = TasksLayout.rowTop(ty), Section = "Daily" })
			lastYb = ty + 76
			card(r, lastYb)
		end
		endY = st + 50 + 190 * #by.Daily
	end
	for _, s in { { "Special", "SPECIAL" }, { "Track", "PASS" } } do
		local list = by[s[1]]
		if #list > 0 then
			local st = head(s[1], s[2])
			for i, r in list do
				lastYb = st + 76 + 123 * (i - 1)
				card(r, lastYb)
			end
			endY = lastYb + 125
		end
	end
	return { Items = items, Sections = sections, Order = order, EndY = MY(endY), Cards = cards }
end

-- the most the list scrolls (board px) for a window from Clip.Top to `bottom`
function TasksLayout.maxScroll(list: List, bottom: number): number
	return math.max(0, list.EndY - bottom)
end
-- M14: the scroll that puts a section's header HeaderGap px under the top edge
function TasksLayout.sectionScroll(list: List, name: string, bottom: number): number?
	local y = list.Sections[name]
	if y == nil then
		return nil
	end
	return math.clamp(y - TasksLayout.HeaderGap - TasksLayout.Clip.Top, 0, TasksLayout.maxScroll(list, bottom))
end

-- ---------- devices (PLAN §6) ----------
function TasksLayout.device(input: any, w: number, h: number, override: string?): string
	if override == "PC" or override == "Wide" or override == "Console" or override == "Tablet" or override == "Phone" then
		return override
	elseif override == "Gamepad" then
		return "Console"
	elseif override == "Touch" then
		return if h > 1 and h < TasksLayout.PhoneHeight then "Phone" else "Tablet"
	end
	local i = if type(input) == "table" then input else {}
	if i.Touch == true and i.Gamepad ~= true then
		return if h > 1 and h < TasksLayout.PhoneHeight then "Phone" else "Tablet"
	elseif i.TenFoot == true then
		return "Console"
	end
	return if w > 1 and h > 1 and w / h > 16 / 9 + 0.01 then "Wide" else "PC"
end

export type GroupPlace = { X: number, Y: number, Scale: number } -- the group's centre in the board + its scale
export type Place = {
	Device: string,
	BoardSize: Vector2, -- the Board's own size (1920 x 1080; the phone canvas on phones)
	Fit: number, -- the Board's UIScale
	Cover: number, -- the overlay's UIScale (fills the screen)
	List: GroupPlace, Detail: GroupPlace, Close: GroupPlace,
	ListBottom: number, -- the list panel's bottom (board px of the List group)
	Count: number, Amount: number, DetailCount: number, -- text bumps
	Glyphs: boolean, Touch: boolean,
}

-- a group drawn at scale s whose board point (bx, by) lands on (x, y) of the board / canvas
local function at(s: number, bx: number, by: number, x: number, y: number): GroupPlace
	return { X = x - (bx - 960) * s, Y = y - (by - 540) * s, Scale = s }
end

-- band (optional) = Roblox's top-bar buttons in screen px (right edge, band height): Binder._topBand
function TasksLayout.place(device: string, w: number, h: number, band: Vector2?): Place
	local W = if w > 1 then w else 1920
	local H = if h > 1 then h else 1080
	if device == "Phone" then
		local cw, ch = TasksLayout.PhoneCanvas.X, TasksLayout.PhoneCanvas.Y
		local fit = math.min(W / cw, H / ch)
		local lx, ly = MX(139), MY(302)
		-- (2026-11-20, lobby UI scale pass T2) the list's TASKS banner sat under Roblox's top-bar buttons: when they
		-- cover its left end it starts TopBarGap px below their band (the list still ends 10 px above the bottom)
		local top = 8
		if band ~= nil and band.Y > 0 and band.X > 44 * fit then
			top = math.max(top, (band.Y + TasksLayout.TopBarGap) / fit)
		end
		return {
			Device = device, BoardSize = TasksLayout.PhoneCanvas, Fit = fit,
			Cover = math.max(W / 1920, H / 1080) / fit,
			List = at(0.6, lx, ly, 44, top),
			Detail = at(0.8, 1210, 579, 556, 92),
			Close = at(0.62, MX(1828), MY(274), cw - 18, 10),
			ListBottom = (ch - 10 - top) / 0.6 + ly,
			Count = 1.35, Amount = 1.3, DetailCount = 1.25, Glyphs = false, Touch = true,
		}
	end
	local safe = if device == "Console" then TasksLayout.SafeScale else 1
	local fit = math.min(W / 1920, H / 1080) * safe
	local mid: GroupPlace = { X = 960, Y = 540, Scale = 1 }
	local bump = if device == "Tablet" then { 1.2, 1.15, 1.15 } elseif device == "Console" then { 1.15, 1.1, 1.1 } else { 1, 1, 1 }
	return {
		Device = device, BoardSize = TasksLayout.Board, Fit = fit, Cover = math.max(W / 1920, H / 1080) / fit,
		List = mid, Detail = mid, Close = mid, ListBottom = TasksLayout.Clip.Bottom,
		Count = bump[1], Amount = bump[2], DetailCount = bump[3],
		Glyphs = device == "Console", Touch = device == "Tablet",
	}
end

return table.freeze(TasksLayout)
