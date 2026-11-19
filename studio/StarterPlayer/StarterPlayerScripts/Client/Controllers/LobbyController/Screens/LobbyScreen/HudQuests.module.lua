--!strict
--[[
	LobbyScreen.HudQuests (2026-11-18, New lobby build; reference/lobby_hud_polished/build/newlobby/CHANGES.md) — the new
	lobby's Quest Progress (Figma "Splatoon UI" › NewInkShot › LobbyHUDNewPolished1 copy 2214:2094 › "Quest Progress"
	2336:38): three dark rows with a pink glow (DAILY, DAILY, WEEKLY), each with the quest's text, a cyan progress bar and
	"done / goal", and the gift icon on the first row's corner. It replaces the Missions Panel (HudMissions) when the
	template has Screen.Quests (the user, 2026-11-18: "Redesign the HUD matching the new lobby design"); HudPolished hosts
	it the same way (Layout / Step / PlayIntro / QuickPop / PlayExit / SetFocus / Inspect / Destroy, pcall-guarded).
	  * Which quests (the Missions Panel's picks, D28 / D29): the 2 most complete dailies (the 6 daily challenges + COMPLETE
	    3 DAILY CHALLENGES) and the most complete weekly (the 3 weekly quests + COMPLETE ALL 3 WEEKLY QUESTS): finished first
	    (unclaimed before claimed), then the highest %, the fewest left, the page's order. A side with too few fills from
	    the other. Dailies on top, the weekly last (Figma's order).
	  * The text is the quest's own, in its own case (Luckiest Guy draws lowercase as small capitals, as your frame's "Get
	    15 wins"; one line: it shrinks to fit, then "…"); the count is done / goal
	    ("1,250/2,500", "12.5K/20K"); the bar is the % done. A longer count pushes the bar's end left (8.8 px apart, as
	    Figma).
	  * A row is a button (no VIEW ALL in this design): a click opens the quests page (D28 below) after the press pop and
	    a pink splat at the row's LEFT end (the user's 11-04 rule:
	    left end, on click only, the button's own colour = the row's glow #FF4FA3). Hover / pad focus: up 2 px, x1.03 and
	    one white shine pass through the row's shape; the colours stay Figma's.
	  * (2026-11-19, TASKS D28 ★, "Yes, do it here") the quests page is TASKS (PassScreen Version Tasks) and it opens with
	    the clicked quest selected and scrolled into view. Each quest carries its TASKS task by TasksLayout.rows' own rule
	    (TaskKind "Daily" / "Special": the view row's Slot, else its place; "Weekly": its place in Slots). A click calls
	    actions.OpenTask(kind, slot) when the lobby gives one (specs), else Controllers.PassController:OpenTask(kind, slot)
	    in a running game: LobbyController:OpenScreen("Pass"), the same route and SPAWN wipe as actions.Open("Pass"). Not
	    taken (Edit, no hook, an error): actions.Open("Pass") as before. The Missions page (TASKS' rollback) just opens.
	  * Motion (same pace as the Missions Panel): Q1 the opening (the panel slides in, the rows drop in 35 ms apart, the
	    gift pops, the bars fill from what you last saw), Q2 the quick pop back from a menu, Q3 the exit, Q4 progress (the
	    bar grows, the count pops, a flash), Q5 a finish (the bar fills, the row flashes and punches, 8 cyan drops, the gift
	    wiggles), Q6 the top 3 change (glide / slide away / drop in), Q7 the daily reset. Calm at rest: nothing moves unless
	    the data, the opening or the player moves it.
	  * Devices: gui QuestsSize (1.25) x the device factor (TV x1.12, the UI Scale setting); phones gui QuestsPhoneSize
	    (1.45); touch rows >= 44 pt. Kept above the coins and under Roblox's own buttons (shrinks if it must).
	  * Pad: ◀ from PLAY reaches the bottom row; rows ▲ / ▼; ▶ PLAY; ▼ from the bottom row the coins' +.
	Transparencies are written only on this module's own effects (shine, flash, splat, drops) and only between the
	screen's fades (Step's alphaOk).
	Pure (specs): HudQuests.pick(missionsView, questsView) / .countText(done, goal) / .barLayout(countWidth) /
	.fitText(text) / .place(info, size, phoneSize, coinsTop) / .Motion.
	Binder: HudQuests.new(screen, { Actions, Clock, Gui, Data?: () -> (missionsView?, questsView?) }) -> binder | nil (no
	Screen.Quests).
	Owner: New lobby build (2026-11-18).
]]

local TextService = game:GetService("TextService")
local RunService = game:GetService("RunService") -- (2026-11-19, D28) the live PassController only in a running game

local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)

local HudQuests = {}

HudQuests.Design = "QuestProgress"
HudQuests.Count = 3 -- rows (Figma: DAILY, DAILY, WEEKLY)
HudQuests.Dailies = 2
HudQuests.TouchTarget = 44
HudQuests.CoinsGap = 24 -- px kept above the coins (x unit)
HudQuests.TopClear = 64 -- px under Roblox's own buttons
HudQuests.Font = Enum.Font.LuckiestGuy
HudQuests.TextSize = 19.53 -- Figma "Get 15 wins"
HudQuests.TextMin = 13
HudQuests.CountSize = 16.09
HudQuests.Colors = table.freeze({
	Glow = Color3.fromRGB(0xFF, 0x4F, 0xA3), -- the row's own colour (the splat)
	Bar = Color3.fromRGB(0x7B, 0xE7, 0xF2), -- the fill's cyan (the finish drops)
	Tag = Color3.fromRGB(0xAA, 0xA4, 0xAB),
})

-- Figma geometry (design px of the 1920 x 1080 frame)
local ORIGIN = Vector2.new(14, 382) -- the Panel frame's top-left: the first card's glow (x 14) and the gift's top (y 382)
local PANEL = Vector2.new(372, 342)
local PANEL_CENTRE = ORIGIN + PANEL / 2 -- (200, 553)
local ROW = Vector2.new(315.84, 85.44) -- the card's shape (Outline)
local ROW_CX = 42 + ROW.X / 2 -- 199.92
local SLOTS = { 417.5 + ROW.Y / 2, 515 + ROW.Y / 2, 612 + ROW.Y / 2 } -- row centres
local BLOCK_TOP, BLOCK_BOTTOM = 382, 710 -- the gift's top .. the last row + a little glow
local TEXT_LEFT, TEXT_RIGHT = 35, 290 -- row px: the text's room (the card's slanted edge is ~300 there)
local TRACK_LEFT, TRACK_H = 37, 8.6
local COUNT_LEFT, COUNT_RIGHT, COUNT_GAP = 258, 292, 8.8 -- Figma's count left; the room's right; the bar-count gap
HudQuests.Geometry = table.freeze({ Origin = ORIGIN, Panel = PANEL, Row = ROW, Slots = table.freeze(table.clone(SLOTS)) })

HudQuests.Motion = table.freeze({
	Open = { Delay = 0.55, Slide = 0.30, From = -400, FirstRow = 0.18, RowGap = 0.035, Row = 0.16, RowDrop = 10, RowFrom = 0.85, Bar = 0.40, BarDelay = 0.10, Gift = 0.24, GiftAt = 0.10 },
	Quick = { From = 0.15, Time = 0.26 },
	Exit = { Time = 0.22, To = -400 },
	Progress = { Time = 0.45, Flash = 0.30, Pop = 1.2, PopTime = 0.20 },
	Complete = { Fill = 0.30, FlashAt = 0.30, Flash = 0.40, PunchAt = 0.30, Punch = 0.20, Grow = 1.04, Drops = 8, Settle = 0.9, Wiggle = 8, WiggleTime = 0.45 },
	Reorder = { Glide = 0.38, Out = 0.22, InDelay = 0.18, SlideOut = -40 },
	Reset = { Dry = 0.22, Gap = 0.04, Shrink = 0.9, NewAt = 0.40 },
	Hover = { In = 0.18, Out = 0.16, Grow = 1.03, Lift = 2, Shine = 0.35 },
	Splat = { Size = 26, Hold = 0.9, Dry = 0.4 },
	Flash = 0.45, -- the flash's peak (1 - ImageTransparency)
})
local M = HudQuests.Motion

-- ------------------------------------------------------------------ easing
local function clamp01(x: number): number
	return if x < 0 then 0 elseif x > 1 then 1 else x
end
local function u01(x: number, d: number): number
	return if d <= 0 then 1 else clamp01(x / d)
end
local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end
local EASE: { [string]: (number) -> number } = {
	linear = function(x)
		return x
	end,
	outQuad = function(x)
		return 1 - (1 - x) * (1 - x)
	end,
	outCubic = function(x)
		return 1 - (1 - x) ^ 3
	end,
	inCubic = function(x)
		return x * x * x
	end,
	inOutCubic = function(x)
		return if x < 0.5 then 4 * x * x * x else 1 - (-2 * x + 2) ^ 3 / 2
	end,
	outQuart = function(x)
		return 1 - (1 - x) ^ 4
	end,
	outBack = function(x)
		local c = 1.70158
		return 1 + (c + 1) * (x - 1) ^ 3 + c * (x - 1) ^ 2
	end,
}
HudQuests.Ease = EASE
type Val = { From: number, To: number, At: number, Dur: number, Ease: string }
local function val(x: number): Val
	return { From = x, To = x, At = -1e9, Dur = 0, Ease = "linear" }
end
local function valAt(v: Val, t: number): number
	if v.Dur <= 0 or t >= v.At + v.Dur then
		return if t >= v.At then v.To else v.From
	end
	if t < v.At then
		return v.From
	end
	return lerp(v.From, v.To, EASE[v.Ease](u01(t - v.At, v.Dur)))
end
local function valTo(v: Val, to: number, dur: number, t: number, ease: string, delay: number?)
	local at = t + (delay or 0)
	v.From = valAt(v, at)
	v.To = to
	v.At = at
	v.Dur = dur
	v.Ease = ease
end
local function valSet(v: Val, x: number)
	v.From, v.To, v.At, v.Dur = x, x, -1e9, 0
end
local function pop(t: number): number -- the press pop: 0.93 -> 1.06 -> 1 in 0.26 s (PLAY's)
	if t <= 0 or t >= 0.26 then
		return 1
	end
	if t < 0.05 then
		return lerp(1, 0.93, EASE.outQuart(t / 0.05))
	elseif t < 0.12 then
		return lerp(0.93, 1.06, EASE.outQuart((t - 0.05) / 0.07))
	end
	return lerp(1.06, 1, EASE.outCubic((t - 0.12) / 0.14))
end

-- ------------------------------------------------------------------ pure: the data
export type Quest = { Id: string, Kind: string, Text: string, Done: number, Goal: number, Claimed: boolean, Finished: boolean, Order: number, TaskKind: string?, TaskSlot: number? }

local function num(x: any): number
	return if type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge then x else 0
end

function HudQuests.pct(q: Quest): number
	if q.Finished then
		return 1
	end
	return if q.Goal > 0 then clamp01(q.Done / q.Goal) else 0
end

-- (D28 / D29, the Missions Panel's rule) finished first (unclaimed before claimed), then the highest %, the fewest left,
-- the page's order
function HudQuests.rank(list: { Quest }): { Quest }
	local sorted = table.clone(list)
	table.sort(sorted, function(a: Quest, b: Quest): boolean
		local pa, pb = HudQuests.pct(a), HudQuests.pct(b)
		if pa ~= pb then
			return pa > pb
		end
		if pa >= 1 and a.Claimed ~= b.Claimed then
			return not a.Claimed
		end
		local la, lb = math.max(0, a.Goal - a.Done), math.max(0, b.Goal - b.Done)
		if la ~= lb then
			return la < lb
		end
		return a.Order < b.Order
	end)
	return sorted
end

local function quest(kind: string, id: string, text: any, progress: any, target: any, claimed: boolean, finished: boolean, order: number): Quest
	local goal = math.max(0, num(target))
	local done = math.max(0, num(progress))
	return {
		Id = id,
		Kind = kind,
		-- (2026-11-18) the quest's own case: Luckiest Guy draws lowercase as small capitals (your frame's "Get 15 wins")
		Text = if type(text) == "string" then text else "",
		Done = done,
		Goal = goal,
		Claimed = claimed,
		Finished = finished or (goal > 0 and done >= goal),
		Order = order,
	}
end

-- (2026-11-19, TASKS D28) the quest's row on the TASKS page, by TasksLayout.rows' own rule: "Daily" / "Special" = the
-- view row's Slot (a whole number > 0, else its place), "Weekly" = its place in Slots
local function slotOr(x: any, fallback: number): number
	local n = math.floor(num(x))
	return if n > 0 then n else fallback
end
local function withTask(q: Quest, kind: string, slot: number): Quest
	q.TaskKind = kind
	q.TaskSlot = slot
	return q
end

-- every candidate from ProfileView.Missions (MissionsView) and the weekly Quests (QuestController:GetQuests())
function HudQuests.candidates(view: any, quests: any): { Daily: { Quest }, Weekly: { Quest }, Day: number? }
	local daily, weekly = {}, {}
	local special = if type(view) == "table" and type(view.Special) == "table" then view.Special else {}
	if type(view) == "table" and type(view.Daily) == "table" then
		for i, r in view.Daily do
			if type(r) == "table" then
				table.insert(daily, withTask(quest("Daily", "D" .. tostring(r.Slot or i) .. ":" .. tostring(r.Id), r.Title, r.Progress, r.Target, r.Claimed == true, r.Done == true, i), "Daily", slotOr(r.Slot, i)))
			end
		end
		local d3 = special[1]
		if type(d3) == "table" then
			table.insert(daily, withTask(quest("Daily", "S:" .. tostring(d3.Id or "Daily3"), d3.Title, d3.Progress, d3.Target, d3.Claimed == true, d3.Done == true, 100), "Special", slotOr(d3.Slot, 1)))
		end
	end
	if type(quests) == "table" and type(quests.Slots) == "table" then
		for i, s in quests.Slots do
			if type(s) == "table" then
				local finished = s.Done == true or s.Paid == true
				-- weekly quests pay on completion: a finished one is never waiting for a claim
				table.insert(weekly, withTask(quest("Weekly", "W" .. tostring(i) .. ":" .. tostring(s.Template or s.Text), s.Text, s.Progress, s.Target, finished, finished, i), "Weekly", i))
			end
		end
	end
	local w3 = special[2]
	if type(w3) == "table" then
		table.insert(weekly, withTask(quest("Weekly", "S:" .. tostring(w3.Id or "Weekly3"), w3.Title, w3.Progress, w3.Target, w3.Claimed == true, w3.Done == true, 100), "Special", slotOr(w3.Slot, 2)))
	end
	return { Daily = daily, Weekly = weekly, Day = if type(view) == "table" and type(view.Day) == "number" then view.Day else nil }
end

-- the three rows: the 2 best dailies, then the best weekly; a side with too few fills from the other (dailies first)
function HudQuests.pick(view: any, quests: any): ({ Quest }, number?)
	local data = HudQuests.candidates(view, quests)
	local d, w = HudQuests.rank(data.Daily), HudQuests.rank(data.Weekly)
	local nd = math.min(HudQuests.Dailies, #d)
	local nw = math.min(HudQuests.Count - nd, #w)
	nd = math.min(HudQuests.Count - nw, #d)
	local out: { Quest } = {}
	for i = 1, nd do
		table.insert(out, d[i])
	end
	for i = 1, nw do
		table.insert(out, w[i])
	end
	return out, data.Day
end

-- "1/15", "1,250/2,500", "12.5K/20K", "1.2M/2M" (a finished one shows goal / goal)
local function short(n: number): string
	n = math.max(0, math.floor(n + 1e-6))
	if n >= 1e6 then
		local s = string.format("%.1f", n / 1e6)
		return (string.gsub(s, "%.0$", "")) .. "M"
	elseif n >= 1e4 then
		local s = string.format("%.1f", n / 1e3)
		return (string.gsub(s, "%.0$", "")) .. "K"
	end
	local s = tostring(n)
	local k
	repeat
		s, k = string.gsub(s, "^(%d+)(%d%d%d)", "%1,%2")
	until k == 0
	return s
end
function HudQuests.countText(done: number, goal: number): string
	goal = math.max(0, num(goal))
	done = math.clamp(num(done), 0, if goal > 0 then goal else math.huge)
	return short(done) .. "/" .. short(goal)
end

local function width(text: string, size: number): number
	local ok, v = pcall(function(): Vector2
		return TextService:GetTextSize(text, size, HudQuests.Font, Vector2.new(1e4, 1e3))
	end)
	return if ok then v.X else #text * size * 0.62
end
HudQuests.width = width

-- the count's left and the bar's width (row px) for a count `w` px wide: Figma's place while it fits, else it pushes
-- the bar's end left (never past the bar's start + 40)
function HudQuests.barLayout(w: number): (number, number)
	local left = math.min(COUNT_LEFT, COUNT_RIGHT - w)
	local track = math.max(40, left - COUNT_GAP - TRACK_LEFT)
	return left, track
end

-- the text's size (one line in its room: Figma's 19.53 px, shrinking to 13; past that "…" cuts it)
function HudQuests.fitText(text: string): (number, boolean)
	local room = TEXT_RIGHT - TEXT_LEFT
	local w = width(text, HudQuests.TextSize)
	if w <= room then
		return HudQuests.TextSize, true
	end
	local size = math.max(HudQuests.TextMin, math.floor(HudQuests.TextSize * room / w * 100) / 100)
	return size, width(text, size) <= room
end

-- Where the panel goes on a layout: { Scale (px per design px), Centre (the Panel frame's centre, px), Phone, Top, Bottom }
function HudQuests.place(info: any, size: number, phoneSize: number, coinsTop: number?): { [string]: any }
	local view: Vector2 = info.ViewSize
	local ins = info.Insets
	local phone = info.Device == "Phone"
	local s = info.Unit * info.Factor * (if phone then phoneSize else size)
	if info.Touch then
		s = math.max(s, HudQuests.TouchTarget / ROW.Y) -- every row >= 44 pt
	end
	local band0 = ins.T + HudQuests.TopClear * math.max(1, info.Unit)
	local band1 = if coinsTop == nil then view.Y - ins.B - 8 else coinsTop - HudQuests.CoinsGap * info.Unit
	local need = (BLOCK_BOTTOM - BLOCK_TOP) * s
	if band1 - band0 > 0 and need > band1 - band0 then
		s = (band1 - band0) / (BLOCK_BOTTOM - BLOCK_TOP)
		need = band1 - band0
	end
	local mid = ins.T + (view.Y - ins.T - ins.B) / 2
	local top = mid + (BLOCK_TOP - 540) * s -- Figma's place against the frame's middle
	top = math.clamp(top, band0, math.max(band0, band1 - need))
	return {
		Scale = s,
		Centre = Vector2.new(ins.L + PANEL_CENTRE.X * s, top + (PANEL_CENTRE.Y - BLOCK_TOP) * s),
		Phone = phone,
		Top = top,
		Bottom = top + need,
	}
end

-- ------------------------------------------------------------------ the binder
local function find(root: Instance, path: string): any
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end
local function toPanel(x: number, y: number): Vector2
	return Vector2.new(x - ORIGIN.X, y - ORIGIN.Y)
end
local function pose(inst: Instance?): UIScale?
	return if inst ~= nil then inst:FindFirstChild("Pose") :: UIScale? else nil
end

function HudQuests.new(screen: Instance, options: { [string]: any }?): any
	local opts = options or {}
	local host = screen:FindFirstChild("Quests")
	if host == nil or not host:IsA("GuiObject") then
		return nil
	end
	local actions = opts.Actions or {}
	local gui: Instance = opts.Gui or screen:FindFirstAncestorOfClass("ScreenGui") or screen
	local clock: () -> number = if type(opts.Clock) == "function" then opts.Clock else os.clock
	local P = {
		Host = host :: GuiObject,
		Panel = find(host, "Panel"),
		Scale = find(host, "Panel.Scale"),
		Rows = find(host, "Panel.Rows"),
		Gift = find(host, "Panel.Gift"),
		Fx = find(host, "Panel.Fx"),
		Template = find(host, "Templates.Row"),
	}
	for key, part in { Panel = P.Panel, Rows = P.Rows, Template = P.Template } do
		if part == nil then
			error("HudQuests: Screen.Quests has no " .. key)
		end
	end

	-- the three slots' input: invisible buttons over the rows (>= 44 pt on touch); the rows stay pictures
	local hitHost = Instance.new("Frame")
	hitHost.Name = "Hits"
	hitHost.BackgroundTransparency = 1
	hitHost.AnchorPoint = Vector2.new(0.5, 0.5)
	hitHost.Position = UDim2.fromScale(0.5, 0.5)
	hitHost.Size = UDim2.fromScale(1, 1)
	hitHost.ZIndex = 6
	hitHost:SetAttribute("Note", "HudQuests: the rows' input (runtime)")
	hitHost.Parent = P.Panel
	local hits: { TextButton } = {}
	for i = 1, HudQuests.Count do
		local b = Instance.new("TextButton")
		b.Name = "Slot" .. i
		b.Text = ""
		b.BackgroundTransparency = 1
		b.AutoButtonColor = false
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		local c = toPanel(ROW_CX, SLOTS[i])
		b.Position = UDim2.fromOffset(c.X, c.Y)
		b.Size = UDim2.fromOffset(ROW.X, ROW.Y)
		b.ZIndex = 6
		b.Visible = false
		b.Parent = hitHost
		hits[i] = b
	end

	local S: { [string]: any } = {
		Info = nil,
		Place = nil,
		Pad = {},
		Slide = val(0), -- panel slide (design px): opening / exit
		Pop = val(1), -- quick pop scale
		GiftAt = -1e9,
		WiggleAt = -1e9,
		Opened = false,
		Views = {},
		Data = nil, -- the rows' quests (pick)
		Day = nil,
		Seen = {}, -- id -> the % last drawn (since your last look)
		SyncAt = nil,
		Hover = { val(0), val(0), val(0) },
		HoverAt = { -1e9, -1e9, -1e9 },
		PressAt = { -1e9, -1e9, -1e9 },
		Stats = { Opens = 0, Quick = 0, Exits = 0, Clicks = 0, Progress = 0, Completes = 0, Reorders = 0, Resets = 0, Tasks = 0 },
		LastTask = nil, -- (2026-11-19, D28) "Daily.3": the task the last row click opened TASKS on
		TaskWarned = false,
		Exit = false,
		Focus = false,
	}
	local rows: { [string]: any } = {}
	local dying: { any } = {}
	local fx: { any } = {}
	local connections: { RBXScriptConnection } = {}
	local relinkLater = false -- the shown slots changed: the pad links follow on the next Step

	local function attr(name: string): any
		return gui:GetAttribute(name)
	end
	local function number(name: string, fallback: number, lo: number, hi: number): number
		local v = attr(name)
		return if type(v) == "number" and v == v then math.clamp(v, lo, hi) else fallback
	end

	-- ---------------- data
	local dataSource = opts.Data
	if dataSource == nil then
		dataSource = function(): (any, any)
			local controllers = script:FindFirstAncestor("Controllers")
			if controllers == nil then
				return nil, nil
			end
			local view, quests = nil, nil
			local m = controllers:FindFirstChild("MissionsController")
			if m ~= nil and m:IsA("ModuleScript") then
				local ok, v = pcall(function()
					return (require(m) :: any):GetView()
				end)
				view = if ok then v else nil
			end
			local q = controllers:FindFirstChild("QuestController")
			if q ~= nil and q:IsA("ModuleScript") then
				local ok, v = pcall(function()
					return (require(q) :: any):GetQuests()
				end)
				quests = if ok then v else nil
			end
			return view, quests
		end
	end

	-- ---------------- rows
	local function slotY(s: number): number
		local i = math.clamp(math.floor(s), 1, 3)
		local j = math.clamp(i + 1, 1, 3)
		return lerp(SLOTS[i], SLOTS[j], clamp01(s - i))
	end
	local function setTexts(r: any, q: Quest)
		if r.Text ~= nil then
			local size, fits = HudQuests.fitText(q.Text)
			r.Text.Text = q.Text
			r.Text.TextSize = size
			r.Text.TextTruncate = if fits then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd
		end
		if r.Tag ~= nil then
			r.Tag.Text = if q.Kind == "Weekly" then "WEEKLY" else "DAILY"
		end
		local count = HudQuests.countText(if q.Finished then q.Goal else q.Done, q.Goal)
		if r.Count ~= nil and r.CountText ~= count then
			r.CountText = count
			r.Count.Text = count
			local w = width(count, HudQuests.CountSize)
			local left, track = HudQuests.barLayout(w)
			r.Count.Size = UDim2.fromOffset(math.ceil(w) + 2, 16)
			r.Count.Position = UDim2.fromOffset(left + (math.ceil(w) + 2) / 2, 58.8)
			r.TrackW = track
			if r.Track ~= nil then
				r.Track.Size = UDim2.fromOffset(track, TRACK_H)
				r.Track.Position = UDim2.fromOffset(TRACK_LEFT + track / 2, 49.9 + TRACK_H / 2)
			end
		end
	end
	local function makeRow(q: Quest, slot: number): any
		local frame = (P.Template :: Instance):Clone() :: GuiObject
		frame.Name = "Row_" .. q.Id
		local r = {
			Q = q,
			Frame = frame,
			Pose = pose(frame),
			Text = find(frame, "Text"),
			Tag = find(frame, "Tag"),
			Track = find(frame, "Track"),
			Fill = find(frame, "Track.Fill"),
			Count = find(frame, "Count"),
			CountPose = find(frame, "Count.Pose"),
			Shine = find(frame, "Shine"),
			ShineGrad = find(frame, "Shine.Band"),
			Flash = find(frame, "Flash"),
			Splat = find(frame, "Splat"),
			Slot = val(slot),
			P = val(HudQuests.pct(q)),
			TrackW = 212.2,
			CountText = nil,
			InAt = -1e9,
			OutAt = nil,
			DryAt = nil,
			FlashAt = -1e9,
			DoneAt = -1e9,
			Done = HudQuests.pct(q) >= 1,
			Completing = false,
			Burst = true,
			SplatAt = -1e9,
		}
		setTexts(r, q)
		frame.Visible = false
		frame.Parent = P.Rows
		return r
	end
	local function burst(y: number, x: number, t: number)
		local fxHost = P.Fx :: Instance?
		if fxHost == nil then
			return
		end
		local colour = HudQuests.Colors.Bar
		local centre = toPanel(x, y)
		local drops = {}
		local rnd = Random.new(math.floor(y * 7 + t * 13) % 997 + 1)
		for i = 1, M.Complete.Drops do
			local d = Instance.new("Frame")
			d.Name = "Drop"
			d.AnchorPoint = Vector2.new(0.5, 0.5)
			d.BorderSizePixel = 0
			d.BackgroundColor3 = colour
			d.Visible = false
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.5, 0)
			c.Parent = d
			d.Parent = fxHost
			local span = 2 * math.pi / M.Complete.Drops
			table.insert(drops, { Frame = d, Angle = span * (i - 0.5) + (rnd:NextNumber() - 0.5) * span * 0.6, Dist = lerp(0.8, 1.6, rnd:NextNumber()), Size = lerp(4, 9, rnd:NextNumber()), Hold = 0.25 + rnd:NextNumber() * 0.2 })
		end
		table.insert(fx, { At = t, Centre = centre, Drops = drops })
	end
	local function stepFx(t: number, alphaOk: boolean)
		for i = #fx, 1, -1 do
			local f = fx[i]
			local lt = t - f.At
			if lt > 0.8 then
				for _, d in f.Drops do
					d.Frame:Destroy()
				end
				table.remove(fx, i)
				continue
			end
			for _, d in f.Drops do
				if lt < 0 or lt > d.Hold + 0.25 then
					d.Frame.Visible = false
					continue
				end
				local slow = math.exp(-14 * lt)
				local rad = 22 * (0.5 + d.Dist * (1 - slow))
				local st = 1 + 1.4 * slow
				local a, g = 1, if lt < 0.05 then lerp(0.5, 1, lt / 0.05) else 1
				if lt > d.Hold then
					local q = clamp01((lt - d.Hold) / 0.25)
					a = 1 - q
					g *= 1 - 0.5 * q
				end
				d.Frame.Visible = true
				d.Frame.Position = UDim2.fromOffset(f.Centre.X + math.cos(d.Angle) * rad, f.Centre.Y + math.sin(d.Angle) * rad)
				d.Frame.Size = UDim2.fromOffset(d.Size * g * st, d.Size * g / math.sqrt(st))
				d.Frame.Rotation = math.deg(d.Angle)
				if alphaOk then
					d.Frame.BackgroundTransparency = 1 - a
				end
			end
		end
	end

	local function slotOf(r: any): number
		return math.clamp(math.floor(r.Slot.To + 0.5), 1, HudQuests.Count)
	end

	local function renderRow(r: any, t: number, alphaOk: boolean): boolean -- false = gone
		local O, Cm, H = M.Open, M.Complete, M.Hover
		local it = t - r.InAt
		if it < 0 then
			r.Frame.Visible = false
			return true
		end
		local sc, dx, dy = 1, 0, 0
		local ia = EASE.outCubic(u01(it, O.Row))
		sc *= lerp(O.RowFrom, 1, ia)
		dy -= O.RowDrop * (1 - ia)
		if r.OutAt ~= nil then
			local q = u01(t - r.OutAt, M.Reorder.Out)
			if q >= 1 then
				return false
			end
			dx += M.Reorder.SlideOut * EASE.inCubic(q)
			sc *= lerp(1, 0.6, EASE.inCubic(q))
		end
		if r.DryAt ~= nil and t >= r.DryAt then
			local q = u01(t - r.DryAt, M.Reset.Dry)
			if q >= 1 then
				return false
			end
			sc *= lerp(1, M.Reset.Shrink, q) * (1 - 0.9 * EASE.inCubic(q))
		end
		-- hover / pad focus and the press (the slot's input belongs to the row resting there)
		local slot = slotOf(r)
		local h = if r.OutAt == nil and r.DryAt == nil then valAt(S.Hover[slot], t) else 0
		sc *= (1 + (H.Grow - 1) * h) * pop(t - S.PressAt[slot])
		dy -= H.Lift * h
		-- a finish: the punch after the bar fills
		local flash = 0
		local ft = t - r.FlashAt
		if ft >= 0 and ft < M.Progress.Flash then
			flash = 0.5 * (1 - ft / M.Progress.Flash)
		end
		if r.Completing then
			local dt = t - r.DoneAt
			local pt = dt - Cm.PunchAt
			if pt >= 0 and pt < Cm.Punch then
				sc *= lerp(Cm.Grow, 1, EASE.outCubic(pt / Cm.Punch))
			end
			local fl = dt - Cm.FlashAt
			if fl >= 0 and fl < Cm.Flash then
				flash = math.max(flash, 1 - fl / Cm.Flash)
			end
			if pt >= 0 and not r.Burst then
				r.Burst = true
				S.WiggleAt = t
				local trackEnd = 42 + TRACK_LEFT + r.TrackW
				burst(slotY(valAt(r.Slot, t)) + 54.2 - ROW.Y / 2, trackEnd, t)
			end
			if dt > Cm.Settle then
				r.Completing = false
			end
		end
		local y = slotY(valAt(r.Slot, t))
		local c = toPanel(ROW_CX, y)
		r.Frame.Visible = true
		r.Frame.Position = UDim2.fromOffset(c.X + dx, c.Y + dy)
		if r.Pose ~= nil then
			r.Pose.Scale = math.max(sc, 0.001)
		end
		-- the bar: the % done; the count pops on progress
		local p = clamp01(valAt(r.P, t))
		if r.Fill ~= nil then
			local w = r.TrackW * p
			r.Fill.Visible = w > 0.3
			r.Fill.Size = UDim2.fromOffset(math.max(w, 0.3), TRACK_H)
			r.Fill.Position = UDim2.fromOffset(w / 2, TRACK_H / 2)
		end
		if r.CountPose ~= nil then
			r.CountPose.Scale = if ft >= 0 and ft < M.Progress.PopTime then lerp(M.Progress.Pop, 1, EASE.outCubic(ft / M.Progress.PopTime)) else 1
		end
		-- the shine: one pass per hover (through the row's own shape)
		if r.Shine ~= nil then
			local st = t - S.HoverAt[slot]
			local su = u01(st, H.Shine)
			local on = h > 0 and st >= 0 and su < 1
			r.Shine.Visible = on
			if on and r.ShineGrad ~= nil then
				r.ShineGrad.Offset = Vector2.new(-1 + 2 * EASE.outQuad(su), 0)
			end
		end
		if r.Flash ~= nil then
			r.Flash.Visible = flash > 0.001
			if alphaOk and flash > 0.001 then
				r.Flash.ImageTransparency = 1 - M.Flash * flash
			end
		end
		-- the click splat at the row's LEFT end (its own pink), behind the card
		if r.Splat ~= nil then
			local lt = t - r.SplatAt
			local shown = lt >= 0 and lt < M.Splat.Hold + M.Splat.Dry
			r.Splat.Visible = shown
			if shown then
				local k = if lt < 0.08 then lerp(0, 1.15, EASE.outQuart(lt / 0.08)) elseif lt < 0.18 then lerp(1.15, 1, EASE.outCubic((lt - 0.08) / 0.1)) else 1
				local a = 1
				if lt > M.Splat.Hold then
					local q = u01(lt - M.Splat.Hold, M.Splat.Dry)
					a = 1 - q
					k *= 1 - 0.15 * q
				end
				local d = 2 * M.Splat.Size * k
				r.Splat.Size = UDim2.fromOffset(d, d)
				if alphaOk then
					r.Splat.ImageTransparency = 1 - a
				end
			end
		end
		return true
	end

	-- lay the rows out with no motion
	local function placeRows(list: { Quest })
		local keep: { [string]: boolean } = {}
		for i, q in list do
			keep[q.Id] = true
			local r = rows[q.Id]
			if r == nil then
				r = makeRow(q, i)
				rows[q.Id] = r
			end
			r.Q = q
			setTexts(r, q)
			valSet(r.Slot, i)
			valSet(r.P, HudQuests.pct(q))
			r.InAt = -1e9
			r.Done = HudQuests.pct(q) >= 1
		end
		for id, r in rows do
			if not keep[id] then
				r.Frame:Destroy()
				rows[id] = nil
			end
		end
	end
	-- (Q6) the three changed: rows glide, one that drops out slides away, a new one drops in
	local function sync(t: number)
		local want = S.Data or {}
		local keep: { [string]: boolean } = {}
		for _, q in want do
			keep[q.Id] = true
		end
		local left = false
		for id, r in rows do
			if not keep[id] then
				r.OutAt = t
				left = true
				rows[id] = nil
				table.insert(dying, r)
			end
		end
		local moved = left
		for i, q in want do
			local r = rows[q.Id]
			if r ~= nil then
				r.Q = q
				if math.abs(r.Slot.To - i) > 1e-6 then
					valTo(r.Slot, i, M.Reorder.Glide, t, "outCubic")
					moved = true
				end
			else
				r = makeRow(q, i)
				rows[q.Id] = r
				local at = t + (if left then M.Reorder.InDelay else 0)
				r.InAt = at
				valSet(r.P, 0)
				valTo(r.P, HudQuests.pct(q), M.Open.Bar, at, "outCubic", M.Open.BarDelay)
				S.Seen[q.Id] = HudQuests.pct(q)
				moved = true
			end
		end
		if moved then
			S.Stats.Reorders += 1
		end
	end
	-- the data changed while it shows: Q4 / Q5 on the rows, then Q6
	local function update(list: { Quest }, all: { [string]: Quest }, t: number)
		local wait = 0
		for id, r in rows do
			local q = all[id]
			if q ~= nil then
				r.Q = q
				setTexts(r, q)
				local old, new = S.Seen[id] or valAt(r.P, t), HudQuests.pct(q)
				if new >= 1 and old < 1 then
					valTo(r.P, 1, M.Complete.Fill, t, "inOutCubic")
					r.Done, r.Completing, r.DoneAt, r.Burst = true, true, t, false
					S.Stats.Completes += 1
					wait = math.max(wait, M.Complete.Settle)
				elseif new < 1 and math.abs(new - old) > 1e-6 then
					valTo(r.P, new, M.Progress.Time, t, "outCubic")
					r.FlashAt = t
					r.Done = false
					S.Stats.Progress += 1
					wait = math.max(wait, M.Progress.Time + 0.05)
				end
				S.Seen[id] = new
			end
		end
		S.SyncAt = t + wait
	end
	-- (Q7) a new day: the dailies dry, the new ones drop in with empty bars
	local function reset(list: { Quest }, t: number)
		local i = 0
		for id, r in rows do
			if r.Q.Kind == "Daily" then
				r.DryAt = t + i * M.Reset.Gap
				i += 1
				rows[id] = nil
				table.insert(dying, r)
			end
		end
		for k, q in list do
			local r = rows[q.Id]
			if r ~= nil then
				valTo(r.Slot, k, M.Reorder.Glide, t + M.Reset.NewAt, "outCubic")
				continue
			end
			r = makeRow(q, k)
			rows[q.Id] = r
			local at = t + M.Reset.NewAt + 0.06 + (k - 1) * M.Open.RowGap
			r.InAt = at
			valSet(r.P, 0)
			valTo(r.P, HudQuests.pct(q), M.Open.Bar, at, "outCubic", M.Open.BarDelay)
			S.Seen[q.Id] = HudQuests.pct(q)
		end
		S.Stats.Resets += 1
	end

	local function readData(t: number, animate: boolean)
		local okData, view, quests = pcall(dataSource)
		if not okData then
			return
		end
		if S.Views[1] == view and S.Views[2] == quests and S.Data ~= nil then
			return
		end
		S.Views = { view, quests }
		local list, day = HudQuests.pick(view, quests)
		local oldDay = S.Day
		S.Data = list
		S.Day = day
		local changed = false
		for i, b in hits do
			if b.Visible ~= (list[i] ~= nil) then
				b.Visible = list[i] ~= nil
				changed = true
			end
		end
		if changed then
			relinkLater = true
		end
		if not animate then
			placeRows(list)
			return
		end
		if oldDay ~= nil and day ~= nil and day ~= oldDay then
			reset(list, t)
			return
		end
		local all: { [string]: Quest } = {}
		local cands = HudQuests.candidates(view, quests)
		for _, q in cands.Daily do
			all[q.Id] = q
		end
		for _, q in cands.Weekly do
			all[q.Id] = q
		end
		update(list, all, t)
	end

	-- ---------------- the panel's place (Layout) and the pad links
	local function relink()
		local pad = S.Pad
		local play, coinsAdd = pad.Play :: any, pad.CoinsAdd :: any
		local shown: { TextButton } = {}
		for _, b in hits do
			if b.Visible then
				table.insert(shown, b)
			end
		end
		for i, b in shown do
			b.NextSelectionUp = shown[i - 1]
			b.NextSelectionDown = if i < #shown then shown[i + 1] else coinsAdd
			b.NextSelectionRight = play
		end
		local bottom = shown[#shown]
		if play ~= nil and bottom ~= nil then
			play.NextSelectionLeft = bottom
		end
		if coinsAdd ~= nil and bottom ~= nil then
			coinsAdd.NextSelectionUp = bottom
		end
	end
	local function layout(info: any, extra: { [string]: any }?)
		S.Info = info
		local e = extra or {}
		S.Pad = { Play = e.Play, CoinsAdd = e.CoinsAdd }
		if not info.Measured then
			relink()
			return
		end
		local place = HudQuests.place(info, number("QuestsSize", 1.25, 0.5, 2), number("QuestsPhoneSize", 1.45, 1, 3), e.CoinsTop)
		S.Place = place
		local s = place.Scale
		local need = if info.Touch then math.ceil(HudQuests.TouchTarget / math.max(s, 1e-3)) else 0 -- (whole px)
		for _, b in hits do
			b.Size = UDim2.fromOffset(ROW.X, math.max(ROW.Y, need))
		end
		relink()
	end

	-- ---------------- input
	-- (2026-11-19, TASKS D28) TASKS opens with the clicked quest selected: actions.OpenTask(kind, slot) when the lobby
	-- gives one (specs), else Controllers.PassController:OpenTask in a running game (its LobbyController:OpenScreen("Pass")
	-- is the route actions.Open("Pass") takes, the SPAWN wipe included). false = not taken (Edit, no hook, an error)
	local function openTask(q: Quest?): boolean
		if q == nil or q.TaskKind == nil or q.TaskSlot == nil then
			return false
		end
		local kind, slot = q.TaskKind :: string, q.TaskSlot :: number
		local hook = actions.OpenTask
		local ok, taken = pcall(function(): boolean
			if hook ~= nil then
				hook(kind, slot)
				return true
			end
			if not RunService:IsRunning() then
				return false -- Edit (specs, previews): never the live PassController
			end
			local controllers = script:FindFirstAncestor("Controllers")
			local module = if controllers ~= nil then controllers:FindFirstChild("PassController") else nil
			if module == nil or not module:IsA("ModuleScript") then
				return false
			end
			local pass = require(module) :: any
			if type(pass.OpenTask) ~= "function" then
				return false
			end
			pass:OpenTask(kind, slot)
			return true
		end)
		if ok and taken == true then
			S.Stats.Tasks += 1
			S.LastTask = kind .. "." .. tostring(slot)
			return true
		end
		if not ok and not S.TaskWarned then
			S.TaskWarned = true
			warn("[LobbyScreen.HudQuests] OpenTask failed, opening the page at the top: " .. tostring(taken))
		end
		return false
	end
	local function openPage(q: Quest?)
		local has = actions.Has
		if has ~= nil then
			local ok, exists = pcall(has, "Pass")
			if ok and exists == false then
				return
			end
		end
		if openTask(q) then
			return
		end
		if actions.Open ~= nil then
			actions.Open("Pass")
		end
	end
	local function rowAt(slot: number): any
		for _, r in rows do
			if slotOf(r) == slot and r.OutAt == nil and r.DryAt == nil then
				return r
			end
		end
		return nil
	end
	for i, b in hits do
		local handle = UiFx.Button(b, { HoverScale = 1, PressScale = 1, SelectionRing = true, MinTouchSize = 0 })
		table.insert(connections, handle.StateChanged:Connect(function(visual: string)
			local t = clock()
			local hot = visual == "Hot" or visual == "Pressed"
			local v = S.Hover[i]
			if hot and v.To < 1 then
				valTo(v, 1, M.Hover.In, t, "outCubic")
				S.HoverAt[i] = t
			elseif not hot and v.To > 0 then
				valTo(v, 0, M.Hover.Out, t, "outCubic")
			end
		end))
		table.insert(connections, handle.Activated:Connect(function()
			local t = clock()
			S.PressAt[i] = t
			S.Stats.Clicks += 1
			local r = rowAt(i)
			if r ~= nil then
				r.SplatAt = t
			end
			openPage(if r ~= nil then r.Q else nil)
		end))
	end

	-- ---------------- render
	local function render(t: number, alphaOk: boolean)
		local place = S.Place
		if place == nil then
			return
		end
		local s = place.Scale
		local slide = valAt(S.Slide, t)
		local popS = valAt(S.Pop, t)
		if P.Scale ~= nil then
			(P.Scale :: UIScale).Scale = math.max(s * popS, 0.001)
		end
		P.Panel.Position = UDim2.fromOffset(place.Centre.X + slide * s, place.Centre.Y)
		P.Panel.Visible = slide > M.Open.From + 1 -- parked off the left edge (before the opening, after an exit): not drawn
		for id, r in rows do
			if not renderRow(r, t, alphaOk) then
				r.Frame:Destroy()
				rows[id] = nil
			end
		end
		for i = #dying, 1, -1 do
			if not renderRow(dying[i], t, alphaOk) then
				dying[i].Frame:Destroy()
				table.remove(dying, i)
			end
		end
		stepFx(t, alphaOk)
		-- the gift: pops in after the first row, wiggles on a finish; hidden with no rows
		if P.Gift ~= nil then
			local gt = t - S.GiftAt
			local hasRows = next(rows) ~= nil
			P.Gift.Visible = hasRows and gt >= 0
			local gp = pose(P.Gift)
			if gp ~= nil then
				gp.Scale = if gt < 0 then 0.001 else math.max(EASE.outBack(u01(gt, M.Open.Gift)), 0.001)
			end
			local wt = t - S.WiggleAt
			local rot = 0
			if wt >= 0 and wt < M.Complete.WiggleTime then
				local q = wt / M.Complete.WiggleTime
				rot = math.floor(M.Complete.Wiggle * math.sin(q * math.pi * 4) * (1 - q) * 100 + 0.5) / 100
			end
			if P.Gift.Rotation ~= rot then
				P.Gift.Rotation = rot
			end
		end
	end

	-- ---------------- lifecycle
	local self: { [string]: any } = {}

	function self.Layout(_self: any, info: any, extra: { [string]: any }?)
		layout(info, extra)
	end

	-- Q1: the panel lands with the lobby's full opening (bars fill from what was last drawn)
	function self.PlayIntro(_self: any, t: number?)
		local now = t or clock()
		S.Exit = false
		S.Stats.Opens += 1
		readData(now, false)
		local O = M.Open
		local t0 = now + O.Delay
		valSet(S.Slide, O.From)
		valTo(S.Slide, 0, O.Slide, now, "outQuart", O.Delay)
		valSet(S.Pop, 1)
		local list = {}
		for _, r in rows do
			table.insert(list, r)
		end
		table.sort(list, function(a, b)
			return a.Slot.To < b.Slot.To
		end)
		for i, r in list do
			local at = t0 + O.FirstRow + (i - 1) * O.RowGap
			r.InAt = at
			local from = S.Seen[r.Q.Id] or 0
			local p = HudQuests.pct(r.Q)
			valSet(r.P, math.min(from, p))
			if p >= 1 and from < 1 then
				-- finished since the last look: the bar fills, then Q5 once the row has landed
				r.Done, r.Completing, r.DoneAt, r.Burst = true, true, at + O.Row, false
				valTo(r.P, 1, M.Complete.Fill, at + O.Row, "inOutCubic")
			else
				r.Completing = false
				r.Burst = true
				valTo(r.P, p, O.Bar, at, "outCubic", O.BarDelay)
			end
			S.Seen[r.Q.Id] = p
		end
		S.GiftAt = t0 + O.FirstRow + O.GiftAt
		S.Opened = true
		relink()
		render(now, false)
	end

	-- Q2: back from a menu: the whole panel pops back (rows as they were)
	function self.QuickPop(_self: any, t: number?)
		local now = t or clock()
		S.Exit = false
		S.Stats.Quick += 1
		if not S.Opened then
			self:PlayIntro(now)
			return
		end
		valSet(S.Slide, 0)
		valSet(S.Pop, M.Quick.From)
		valTo(S.Pop, 1, M.Quick.Time, now, "outBack")
		readData(now, true)
		relink()
		render(now, false)
	end

	-- Q3: it leaves with the HUD
	function self.PlayExit(_self: any, t: number?)
		local now = t or clock()
		S.Exit = true
		S.Stats.Exits += 1
		valTo(S.Slide, M.Exit.To, M.Exit.Time, now, "inCubic")
		for _, r in rows do
			r.SplatAt = -1e9
		end
	end

	-- the Equip frame over the lobby (HudPolished's focus step-back): the panel steps aside, then pops back
	function self.SetFocus(_self: any, want: boolean, t: number?)
		local now = t or clock()
		if want == S.Focus then
			return
		end
		S.Focus = want
		if want then
			valTo(S.Slide, M.Exit.To, M.Exit.Time, now, "inCubic")
		elseif not S.Exit then
			valSet(S.Slide, 0)
			valSet(S.Pop, M.Quick.From)
			valTo(S.Pop, 1, M.Quick.Time, now, "outBack")
		end
	end

	function self.Step(_self: any, t: number, _dt: number?, alphaOk: boolean?)
		if S.Opened then
			readData(t, true)
			if S.SyncAt ~= nil and t >= S.SyncAt then
				S.SyncAt = nil
				sync(t)
			end
		end
		if relinkLater then
			relinkLater = false
			relink()
		end
		render(t, alphaOk ~= false)
	end

	-- specs / previews
	function self.Press(_self: any, slot: number)
		local b = hits[slot]
		if b ~= nil then
			UiFx.Activate(b)
		end
	end
	function self.GetParts(_self: any): { [string]: any }
		return { Hits = table.clone(hits), Panel = P.Panel, Gift = P.Gift }
	end

	function self.Inspect(_self: any): { [string]: any }
		local t = clock()
		local list = {}
		for _, r in rows do
			table.insert(list, {
				Id = r.Q.Id,
				Kind = r.Q.Kind,
				Task = if r.Q.TaskKind ~= nil then r.Q.TaskKind .. "." .. tostring(r.Q.TaskSlot) else nil, -- (D28)
				Text = r.Q.Text,
				Tag = if r.Tag ~= nil then r.Tag.Text else nil,
				Count = r.CountText,
				TextSize = if r.Text ~= nil then r.Text.TextSize else nil,
				Pct = HudQuests.pct(r.Q),
				Shown = clamp01(valAt(r.P, t)),
				FillWidth = if r.Fill ~= nil then (r.Fill.Size :: UDim2).X.Offset else nil,
				TrackWidth = r.TrackW,
				Slot = valAt(r.Slot, t),
				Completing = r.Completing,
				Visible = r.Frame.Visible,
				Splat = r.Splat ~= nil and r.Splat.Visible,
				Shine = r.Shine ~= nil and r.Shine.Visible,
				Scale = if r.Pose ~= nil then r.Pose.Scale else nil,
			})
		end
		table.sort(list, function(a, b)
			return a.Slot < b.Slot
		end)
		local place = S.Place
		return {
			Design = HudQuests.Design,
			Phone = place ~= nil and place.Phone == true,
			Scale = if place ~= nil then place.Scale else nil,
			Centre = if place ~= nil then place.Centre else nil,
			Top = if place ~= nil then place.Top else nil,
			Bottom = if place ~= nil then place.Bottom else nil,
			Rows = list,
			Hover = { valAt(S.Hover[1], t), valAt(S.Hover[2], t), valAt(S.Hover[3], t) },
			HitSize = hits[1].Size,
			GiftShown = P.Gift ~= nil and P.Gift.Visible,
			Stats = table.clone(S.Stats),
			LastTask = S.LastTask, -- (D28)
			PadLeftOfPlay = if S.Pad.Play ~= nil and (S.Pad.Play :: any).NextSelectionLeft ~= nil then ((S.Pad.Play :: any).NextSelectionLeft :: Instance).Name else nil,
		}
	end

	function self.Destroy(_self: any)
		for _, c in connections do
			c:Disconnect()
		end
		table.clear(connections)
		for _, r in rows do
			r.Frame:Destroy()
		end
		table.clear(rows)
		for _, r in dying do
			r.Frame:Destroy()
		end
		table.clear(dying)
		for _, f in fx do
			for _, d in f.Drops do
				d.Frame:Destroy()
			end
		end
		table.clear(fx)
		hitHost:Destroy()
	end

	return self
end

return HudQuests
