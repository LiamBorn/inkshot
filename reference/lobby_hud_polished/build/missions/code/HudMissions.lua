--!strict
--[[
	LobbyScreen.HudMissions (2026-11-12, Missions Panel build; reference/lobby_hud_polished/PLAN.md §14, build/missions/
	CHANGES.md) — the lobby's Missions Panel (Figma "Splatoon UI" › InkShot › LobbyHUDNewPolished1 copy 2062:38 ›
	"Missions Panel" 2062:140 + the user's [Arrow] 2079:337). HudPolished hosts it like HudCorner when the template has
	Screen.Missions (Layout / Step / PlayIntro / QuickPop / PlayExit / SetFocus / Inspect / Destroy, pcall-guarded).
	The user's picks (★ D28-D42, chosen 2026-11-12):
	  * DAILY ranks the 6 daily challenges + "COMPLETE 3 DAILY CHALLENGES"; WEEKLY the 3 weekly quests + "COMPLETE ALL
	    3 WEEKLY QUESTS". The 3 most complete of each show (D28): % done, finished first (unclaimed before claimed), ties
	    = fewest left, then the page's order (D29). The ring shows the % done (D30); the text is the mission's own, in
	    capitals, 2 lines then "…" (D31). MissionsSize (gui, 1.25 = D32; 1 = Figma's 300 x 448).
	  * Rows are not buttons (D33). VIEW ALL MISSIONS opens the Missions page (actions.Open("Pass") = PassScreen,
	    Version Missions, which opens on CHALLENGES; D34); hover lifts it 2 px, x1.04 and one shine passes, the pink stays
	    (D35); a press pops it and splats its LEFT end in its own pink (the user's 11-04 rule, E17).
	  * Progress since your last look (D36): rings fill from what was last drawn; a mission that finished meanwhile plays
	    M22 once the row lands. Live changes in the lobby: M21 (progress), M22 (finish), M23 (the top 3 change), M24 (the
	    daily reset: a new Day).
	  * The arrow (M26): ◀ tucks the panel off the left edge (0.42 s Cubic InOut) and rides to the edge as ▶; ▶ brings it
	    back (Cubic Out). Remembered with the player's settings (D42: SettingsController "MissionsPanel" = "Open" |
	    "Tucked"; the session only when that field isn't there). Phones (D37) start tucked away; ▶ opens a x
	    gui MissionsPhoneSize (1.75) drawer over a 45 % dim, clipped at the safe edge; ◀, a tap on the dim or a menu
	    closes it (not saved).
	  * Pad (D38): ◀ from PLAY reaches VIEW ALL (the arrow when tucked away); from VIEW ALL ▶ PLAY, ▼ the coins' +, ▲ the
	    arrow.
	  * Calm at rest: nothing moves unless the data, the opening or the player moves it. Transparencies are written only
	    on this module's own effects (the dim, the glow, the splat, the drops), never on template parts while the screen
	    fades (Step's alphaOk).
	Pure (specs): HudMissions.pct(m) / .top(list, n) / .candidates(missionsView, questsView) / .ringOffset(p) /
	.place(info, size, phoneSize, coinsTop) / .Motion (PLAN §14.6 numbers).
	Binder: HudMissions.new(screen, { Actions, Clock, Gui, Data?: () -> (missionsView?, questsView?), Settings?:
	{ Get: () -> string?, Set: (string) -> () } }) -> binder | nil (no Screen.Missions).
	Owner: Missions Panel build (2026-11-12).
]]

local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)

local HudMissions = {}

HudMissions.Design = "MissionsPanel"
HudMissions.SettingKey = "MissionsPanel" -- "Open" | "Tucked" (D42)
HudMissions.Count = 3 -- rows per section (D28)
HudMissions.TouchTarget = 44
HudMissions.CoinsGap = 24 -- px kept above the coins
HudMissions.TopClear = 64 -- px under Roblox's own buttons

local DW, DH = 1920, 1080
local ORIGIN = Vector2.new(28, 312) -- Panel's top-left in the Figma frame (design px)
local PANEL = Vector2.new(345, 464)
local PANEL_CENTRE = Vector2.new(28 + 345 / 2, 312 + 464 / 2) -- (200.5, 544)
local BACK_TOP, BACK_BOTTOM = 316, 764 -- the backing (the drawn panel), centred on y 540
local SLOTS = {
	Daily = { 363, 415, 468 },
	Weekly = { 564, 617, 669 },
}
local ROW_H = 48
local ROW_CX = 39 + 147 -- design x of a row's centre

HudMissions.Motion = table.freeze({
	Open = { Delay = 0.55, Slide = 0.30, From = -380, Head = 0.16, HeadFrom = 1.12, FirstRow = 0.18, RowGap = 0.035, Row = 0.16, RowDrop = 10, RowFrom = 0.85, Ring = 0.40, RingDelay = 0.10, Stripe = 0.20, Check = 0.22 },
	Quick = { From = 0.15, Time = 0.26 },
	Exit = { Time = 0.22, To = -380 },
	Progress = { Time = 0.45, Flash = 0.30, Pop = 1.2, PopTime = 0.20 },
	Complete = { Fill = 0.30, PopAt = 0.30, PopTime = 0.15, FloodAt = 0.40, Flood = 0.30, StripeAt = 0.62, Stripe = 0.22, CheckAt = 0.74, Check = 0.25, PunchAt = 0.95, Punch = 0.20, Grow = 1.04, Drops = 8, Settle = 1.25 },
	Reorder = { Glide = 0.38, Out = 0.22, InDelay = 0.18, SlideOut = -40 },
	Reset = { Dry = 0.22, Gap = 0.04, Shrink = 0.9, NewAt = 0.40 },
	View = { HoverIn = 0.18, HoverOut = 0.16, Grow = 1.04, Lift = 2, Shine = 0.35, Splat = 26, SplatHold = 0.9, SplatDry = 0.4 },
	Toggle = { Time = 0.42, Slide = -380, ArrowTo = 10, FlipFrom = 0.55, Hover = 1.12, HoverTime = 0.12 },
	Dim = 0.45,
})
local M = HudMissions.Motion

HudMissions.Colors = table.freeze({
	Daily = Color3.fromRGB(0x3F, 0xE0, 0xDC),
	Weekly = Color3.fromRGB(0xC9, 0x52, 0xF8),
	View = Color3.fromRGB(0xF2, 0x5A, 0x7A),
})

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
HudMissions.Ease = EASE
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
local function pop(t: number): number -- PLAY's press pop: 0.93 -> 1.06 -> 1 in 0.26 s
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
export type Mission = { Id: string, Text: string, Done: number, Goal: number, Claimed: boolean, Finished: boolean, Order: number }

local function num(x: any): number
	return if type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge then x else 0
end

function HudMissions.pct(m: Mission): number
	if m.Finished then
		return 1
	end
	return if m.Goal > 0 then clamp01(m.Done / m.Goal) else 0
end

-- (D28 / D29) the `n` most complete: finished first (unclaimed before claimed), then the highest %, the fewest left,
-- the page's order
function HudMissions.top(list: { Mission }, n: number?): { Mission }
	local sorted = table.clone(list)
	table.sort(sorted, function(a: Mission, b: Mission): boolean
		local pa, pb = HudMissions.pct(a), HudMissions.pct(b)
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
	local out = {}
	for i = 1, math.min(n or HudMissions.Count, #sorted) do
		out[i] = sorted[i]
	end
	return out
end

local function row(id: string, text: any, progress: any, target: any, claimed: boolean, finished: boolean, order: number): Mission
	local goal = math.max(0, num(target))
	local done = math.max(0, num(progress))
	return {
		Id = id,
		Text = string.upper(if type(text) == "string" then text else ""),
		Done = done,
		Goal = goal,
		Claimed = claimed,
		Finished = finished or (goal > 0 and done >= goal),
		Order = order,
	}
end

-- The candidates from ProfileView.Missions (MissionsView) and the profile's weekly Quests (QuestController:GetQuests()).
function HudMissions.candidates(view: any, quests: any): { Daily: { Mission }, Weekly: { Mission }, Day: number? }
	local daily, weekly = {}, {}
	local special = if type(view) == "table" and type(view.Special) == "table" then view.Special else {}
	if type(view) == "table" and type(view.Daily) == "table" then
		for i, r in view.Daily do
			if type(r) == "table" then
				table.insert(daily, row("D" .. tostring(r.Slot or i) .. ":" .. tostring(r.Id), r.Title, r.Progress, r.Target, r.Claimed == true, r.Done == true, i))
			end
		end
		local d3 = special[1]
		if type(d3) == "table" then
			table.insert(daily, row("S:" .. tostring(d3.Id or "Daily3"), d3.Title, d3.Progress, d3.Target, d3.Claimed == true, d3.Done == true, 100))
		end
	end
	if type(quests) == "table" and type(quests.Slots) == "table" then
		for i, s in quests.Slots do
			if type(s) == "table" then
				local finished = s.Done == true or s.Paid == true
				-- weekly quests pay on completion: a finished one is never waiting for a claim
				table.insert(weekly, row("W" .. tostring(i) .. ":" .. tostring(s.Template or s.Text), s.Text, s.Progress, s.Target, finished, finished, i))
			end
		end
	end
	local w3 = special[2]
	if type(w3) == "table" then
		table.insert(weekly, row("S:" .. tostring(w3.Id or "Weekly3"), w3.Title, w3.Progress, w3.Target, w3.Claimed == true, w3.Done == true, 100))
	end
	return { Daily = daily, Weekly = weekly, Day = if type(view) == "table" and type(view.Day) == "number" then view.Day else nil }
end

-- the ring sprite's frame for `p` (0..1): 101 frames of 64 px, 11 a row
function HudMissions.ringOffset(p: number): Vector2
	local i = math.clamp(math.floor(clamp01(p) * 100 + 1e-6), 0, 100)
	return Vector2.new(64 * (i % 11), 64 * math.floor(i / 11))
end

-- Where the panel goes on a layout: { Scale (px per design px), Centre (the Panel frame's centre, px), Phone, Top, Bottom }
function HudMissions.place(info: any, size: number, phoneSize: number, coinsTop: number?): { [string]: any }
	local view: Vector2 = info.ViewSize
	local ins = info.Insets
	local phone = info.Device == "Phone"
	local s = info.Unit * info.Factor * (if phone then phoneSize else size)
	local band0 = ins.T + HudMissions.TopClear * math.max(1, info.Unit)
	local band1 = if phone or coinsTop == nil then view.Y - ins.B - 8 else coinsTop - HudMissions.CoinsGap * info.Unit
	local need = (BACK_BOTTOM - BACK_TOP) * s
	if band1 - band0 > 0 and need > band1 - band0 then
		s = (band1 - band0) / (BACK_BOTTOM - BACK_TOP)
		need = band1 - band0
	end
	local mid = ins.T + (view.Y - ins.T - ins.B) / 2
	local cy = math.clamp(mid, band0 + need / 2, math.max(band0 + need / 2, band1 - need / 2)) -- the backing's centre (design y 540)
	return {
		Scale = s,
		Centre = Vector2.new(ins.L + PANEL_CENTRE.X * s, cy + (PANEL_CENTRE.Y - 540) * s),
		Phone = phone,
		Top = cy - need / 2,
		Bottom = cy + need / 2,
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
local function designToPanel(x: number, y: number): Vector2
	return Vector2.new(x - ORIGIN.X, y - ORIGIN.Y)
end

function HudMissions.new(screen: Instance, options: { [string]: any }?): any
	local opts = options or {}
	local host = screen:FindFirstChild("Missions")
	if host == nil or not host:IsA("GuiObject") then
		return nil
	end
	local actions = opts.Actions or {}
	local gui: Instance = opts.Gui or screen:FindFirstAncestorOfClass("ScreenGui") or screen
	local clock: () -> number = if type(opts.Clock) == "function" then opts.Clock else os.clock
	local P = {
		Host = host :: GuiObject,
		Dim = find(host, "Dim"),
		Clip = find(host, "Clip"),
		Panel = find(host, "Clip.Panel"),
		Scale = find(host, "Clip.Panel.Scale"),
		Body = find(host, "Clip.Panel.Body"),
		Heads = { Daily = find(host, "Clip.Panel.Body.Daily.Header"), Weekly = find(host, "Clip.Panel.Body.Weekly.Header") },
		Rows = { Daily = find(host, "Clip.Panel.Body.Daily.Rows"), Weekly = find(host, "Clip.Panel.Body.Weekly.Rows") },
		View = find(host, "Clip.Panel.Body.ViewAll"),
		ViewBar = find(host, "Clip.Panel.Body.ViewAll.Bar") or find(host, "Clip.Panel.Body.ViewAll.ViewAllBtn"), -- (2026-11-13) Bar = a picture
		Splat = find(host, "Clip.Panel.Body.ViewAll.Splat"),
		Band = find(host, "Clip.Panel.Body.ViewAll.Shine.Band"),
		Fx = find(host, "Clip.Panel.Body.Fx"),
		Arrow = find(host, "Clip.Panel.ArrowBtn"),
		Templates = { Daily = find(host, "Templates.DailyRow"), Weekly = find(host, "Templates.WeeklyRow") },
	}
	for key, part in { Clip = P.Clip, Panel = P.Panel, Body = P.Body, View = P.View, Arrow = P.Arrow } do
		if part == nil then
			error("HudMissions: Screen.Missions has no " .. key)
		end
	end
	local function pose(inst: Instance?): UIScale?
		return if inst ~= nil then inst:FindFirstChild("Pose") :: UIScale? else nil
	end
	-- the arrow's parts re-centred in Scale, so its touch area can grow without moving them
	do
		local shape, shadow = P.Arrow:FindFirstChild("Shape") :: GuiObject?, P.Arrow:FindFirstChild("Shadow") :: GuiObject?
		if shape ~= nil then
			shape.Position = UDim2.fromScale(0.5, 0.5)
		end
		if shadow ~= nil then
			shadow.Position = UDim2.new(0.5, 0, 0.5, 3.35)
		end
	end
	-- VIEW ALL's input: an invisible hit button over the bar (>= 44 pt on touch); the bar picture stays a picture
	local viewHit = Instance.new("TextButton")
	viewHit.Name = "Hit"
	viewHit.Text = ""
	viewHit.BackgroundTransparency = 1
	viewHit.AutoButtonColor = false
	viewHit.AnchorPoint = Vector2.new(0.5, 0.5)
	viewHit.Position = UDim2.fromOffset(147, 20)
	viewHit.Size = UDim2.fromOffset(294, 40)
	viewHit.ZIndex = 5
	viewHit:SetAttribute("Note", "HudMissions: VIEW ALL MISSIONS' input (>= 44 pt on touch)")
	viewHit.Parent = P.View
	if P.ViewBar ~= nil then
		(P.ViewBar :: any).Active = false;
		(P.ViewBar :: any).Selectable = false
	end

	local S: { [string]: any } = {
		Info = nil,
		Place = nil,
		Pad = {},
		Open = true, -- the player's choice (M26 / D42); phones: the drawer
		Out = val(0), -- 0 open .. 1 tucked away
		Slide = val(0), -- panel slide (design px): opening / exit
		Pop = val(1), -- quick pop scale
		ViewHover = val(0),
		ArrowHover = val(0),
		ArrowPressAt = -1e9,
		HoverAt = -1e9,
		PressAt = -1e9,
		SplatAt = -1e9,
		SplatLeave = 1e9,
		Dim = val(0),
		Opened = false, -- the first opening ran
		ViewIn = -1e9,
		Data = nil,
		Views = {},
		Day = nil,
		Seen = {}, -- id -> the % the player last saw drawn (D36)
		SyncAt = {}, -- section -> when to re-sort after an animation
		Stats = { Opens = 0, Quick = 0, Exits = 0, Toggles = 0, ViewAll = 0, Progress = 0, Completes = 0, Reorders = 0, Resets = 0 },
		Exit = false,
		Focus = false,
		Saved = nil,
	}
	local rows: { [string]: { [string]: any } } = { Daily = {}, Weekly = {} }
	local dying: { any } = {}
	local fx: { any } = {}
	local connections: { RBXScriptConnection } = {}
	local heads = {
		Daily = { At = -1e9 },
		Weekly = { At = -1e9 },
	}

	local function attr(name: string): any
		return gui:GetAttribute(name)
	end
	local function number(name: string, fallback: number, lo: number, hi: number): number
		local v = attr(name)
		return if type(v) == "number" and v == v then math.clamp(v, lo, hi) else fallback
	end
	local function phone(): boolean
		return S.Place ~= nil and S.Place.Phone == true
	end

	-- ---------------- settings (D42)
	local settings = opts.Settings
	if settings == nil then
		settings = {
			Get = function(): string?
				local controllers = script:FindFirstAncestor("Controllers")
				local module = if controllers ~= nil then controllers:FindFirstChild("SettingsController") else nil
				if module == nil or not module:IsA("ModuleScript") then
					return nil
				end
				local ok, value = pcall(function()
					return (require(module) :: any):GetValue(HudMissions.SettingKey)
				end)
				return if ok and type(value) == "string" then value else nil
			end,
			Set = function(value: string)
				local controllers = script:FindFirstAncestor("Controllers")
				local module = if controllers ~= nil then controllers:FindFirstChild("SettingsController") else nil
				if module ~= nil and module:IsA("ModuleScript") then
					pcall(function()
						(require(module) :: any):Set(HudMissions.SettingKey, value)
					end)
				end
			end,
		}
	end
	local function savedOpen(): boolean?
		local ok, value = pcall(settings.Get)
		if ok and value == "Tucked" then
			return false
		elseif ok and value == "Open" then
			return true
		end
		return nil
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
	local function slotY(sec: string, s: number): number
		local list = SLOTS[sec]
		local i = math.clamp(math.floor(s), 1, 3)
		local j = math.clamp(i + 1, 1, 3)
		return lerp(list[i], list[j], clamp01(s - i)) + ROW_H / 2
	end
	local function setText(r: any, s: string)
		for _, label in { r.Text, r.FloodText } do
			if label ~= nil then
				label.Text = s
			end
		end
	end
	local function makeRow(sec: string, m: Mission, slot: number): any
		local template = P.Templates[sec]
		local frame = template:Clone()
		frame.Name = "Row_" .. m.Id
		local r = {
			Sec = sec,
			M = m,
			Frame = frame,
			Pose = pose(frame),
			Text = find(frame, "Text"),
			FloodText = find(frame, "Flood.Text"),
			Ring = find(frame, "Ring"),
			RingPose = find(frame, "Ring.Pose"),
			Arc = find(frame, "Ring.Arc"),
			Glow = find(frame, "Ring.Glow"),
			Count = find(frame, "Ring.Count"),
			CountPose = find(frame, "Ring.Count.Pose"),
			Flood = find(frame, "Flood"),
			Stripe = find(frame, "StripeClip.Stripe"),
			Check = find(frame, "Check"),
			Draw = find(frame, "Check.Draw"),
			Slot = val(slot),
			P = val(HudMissions.pct(m)),
			InAt = -1e9,
			OutAt = nil,
			DryAt = nil,
			FlashAt = -1e9,
			DoneAt = -1e9,
			DoneMode = if HudMissions.pct(m) >= 1 then "Full" else nil,
			Burst = false,
			Shown = -1,
		}
		setText(r, m.Text)
		frame.Visible = false
		frame.Parent = P.Rows[sec]
		return r
	end
	local function burst(sec: string, y: number, t: number)
		local fxHost = P.Fx :: Instance?
		if fxHost == nil then
			return
		end
		local colour = HudMissions.Colors[sec]
		local centre = designToPanel(303, y)
		local ring = Instance.new("Frame")
		ring.Name = "Ring"
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.BackgroundTransparency = 1
		ring.Position = UDim2.fromOffset(centre.X, centre.Y)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = ring
		local stroke = Instance.new("UIStroke")
		stroke.Color = colour
		stroke.Parent = ring
		ring.Parent = fxHost
		local drops = {}
		local seed = math.floor(y * 7 + t * 13) % 997 + 1
		local rnd = Random.new(seed)
		for i = 1, M.Complete.Drops do
			local d = Instance.new("Frame")
			d.Name = "Drop"
			d.AnchorPoint = Vector2.new(0.5, 0.5)
			d.BorderSizePixel = 0
			d.BackgroundColor3 = colour
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.5, 0)
			c.Parent = d
			d.Parent = fxHost
			local span = 2 * math.pi / M.Complete.Drops
			table.insert(drops, { Frame = d, Angle = span * (i - 0.5) + (rnd:NextNumber() - 0.5) * span * 0.6, Dist = lerp(0.8, 1.6, rnd:NextNumber()), Size = lerp(4, 9, rnd:NextNumber()), Hold = 0.25 + rnd:NextNumber() * 0.2 })
		end
		table.insert(fx, { At = t, Centre = centre, Ring = ring, Stroke = stroke, Drops = drops })
	end
	local function stepFx(t: number)
		for i = #fx, 1, -1 do
			local f = fx[i]
			local lt = t - f.At
			if lt > 0.8 then
				f.Ring:Destroy()
				for _, d in f.Drops do
					d.Frame:Destroy()
				end
				table.remove(fx, i)
				continue
			end
			local ru = u01(lt, 0.35)
			local r = 10 + 30 * EASE.outCubic(ru)
			f.Ring.Size = UDim2.fromOffset(2 * r, 2 * r)
			f.Stroke.Thickness = 6 * (1 - ru) + 0.5
			f.Stroke.Transparency = 1 - 0.9 * (1 - ru)
			f.Ring.Visible = ru < 1
			for _, d in f.Drops do
				local tt = lt
				if tt < 0 or tt > d.Hold + 0.25 then
					d.Frame.Visible = false
					continue
				end
				local slow = math.exp(-14 * tt)
				local rad = 26 * (0.5 + d.Dist * (1 - slow))
				local st = 1 + 1.4 * slow
				local a, g = 1, if tt < 0.05 then lerp(0.5, 1, tt / 0.05) else 1
				if tt > d.Hold then
					local q = clamp01((tt - d.Hold) / 0.25)
					a = 1 - q
					g *= 1 - 0.5 * q
				end
				d.Frame.Visible = true
				d.Frame.Position = UDim2.fromOffset(f.Centre.X + math.cos(d.Angle) * rad, f.Centre.Y + math.sin(d.Angle) * rad)
				d.Frame.Size = UDim2.fromOffset(d.Size * g * st, d.Size * g / math.sqrt(st))
				d.Frame.Rotation = math.deg(d.Angle)
				d.Frame.BackgroundTransparency = 1 - a
			end
		end
	end

	local function renderRow(r: any, t: number, alphaOk: boolean): boolean -- false = gone
		local O, Cm = M.Open, M.Complete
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
		-- the done look: Full (drawn done), Land (done already: stripe + check arrive after the row lands), Complete (M22)
		local flood, ringA, ringS, stripeU, checkU = 0, 1, 1, 0, 0
		local dt = t - r.DoneAt
		if r.DoneMode == "Full" then
			flood, ringA, stripeU, checkU = 1, 0, 1, 1
		elseif r.DoneMode == "Land" then
			flood, ringA = 1, 0
			stripeU = EASE.outCubic(u01(dt, O.Stripe))
			checkU = EASE.outCubic(u01(dt - 0.08, O.Check))
		elseif r.DoneMode == "Complete" then
			local q = u01(dt - Cm.PopAt, Cm.PopTime)
			ringA, ringS = 1 - q, 1 + 0.25 * EASE.outCubic(q)
			flood = EASE.inOutCubic(u01(dt - Cm.FloodAt, Cm.Flood))
			stripeU = EASE.outCubic(u01(dt - Cm.StripeAt, Cm.Stripe))
			checkU = EASE.outCubic(u01(dt - Cm.CheckAt, Cm.Check))
			local pt = dt - Cm.PunchAt
			if pt >= 0 and pt < Cm.Punch then
				sc *= lerp(Cm.Grow, 1, EASE.outCubic(pt / Cm.Punch))
			end
			if pt >= 0 and not r.Burst then
				r.Burst = true
				burst(r.Sec, slotY(r.Sec, valAt(r.Slot, t)), t)
			end
			if dt > Cm.Settle + 0.1 then
				r.DoneMode = "Full"
			end
		end
		local y = slotY(r.Sec, valAt(r.Slot, t))
		local c = designToPanel(ROW_CX, y)
		r.Frame.Visible = true
		r.Frame.Position = UDim2.fromOffset(c.X + dx, c.Y + dy)
		if r.Pose ~= nil then
			r.Pose.Scale = math.max(sc, 0.001)
		end
		-- the ring: the % done (sprite frame), its flash and the number's pop
		local p = clamp01(valAt(r.P, t))
		if r.Ring ~= nil then
			r.Ring.Visible = ringA > 0.001
			if r.RingPose ~= nil then
				r.RingPose.Scale = ringS
			end
		end
		if r.Arc ~= nil then
			r.Arc.ImageRectOffset = HudMissions.ringOffset(p)
			r.Arc.Visible = p > 0.004
		end
		local ft = t - r.FlashAt
		local fl = if ft >= 0 and ft < M.Progress.Flash then 1 - ft / M.Progress.Flash else 0
		if r.Glow ~= nil and alphaOk then
			r.Glow.ImageTransparency = 1 - 0.7 * fl
		end
		local n = math.floor(p * 100 + 1e-6)
		if r.Count ~= nil and r.Shown ~= n then
			r.Shown = n
			r.Count.Text = tostring(n)
		end
		if r.CountPose ~= nil then
			r.CountPose.Scale = if ft >= 0 and ft < M.Progress.PopTime then lerp(M.Progress.Pop, 1, EASE.outCubic(ft / M.Progress.PopTime)) else 1
		end
		-- the flood grows from the row's left edge (its dark copy stays put)
		if r.Flood ~= nil then
			local w = 294 * flood
			r.Flood.Visible = flood > 0.001
			r.Flood.Size = UDim2.fromOffset(w, ROW_H)
			r.Flood.Position = UDim2.fromOffset(w / 2, ROW_H / 2)
		end
		if r.Stripe ~= nil then
			local wS = (r.Stripe.Size :: UDim2).X.Offset
			r.Stripe.Position = UDim2.fromOffset(wS / 2 + (1 - stripeU) * wS, ROW_H / 2)
			r.Stripe.Visible = stripeU > 0.001
		end
		if r.Check ~= nil then
			r.Check.Visible = checkU > 0.001
			if r.Draw ~= nil then
				r.Draw.Offset = Vector2.new(-0.5 + checkU, 0)
			end
		end
		return true
	end
	-- the flood's dark copy sits at the row's own offsets: the flood frame starts at the row's left edge
	local function fixFlood(r: any)
		if r.Flood == nil then
			return
		end
		r.Flood.AnchorPoint = Vector2.new(0.5, 0.5)
	end

	-- lay a section's top 3 out with no motion (rows already in place)
	local function placeRows(sec: string, list: { Mission })
		local want = HudMissions.top(list)
		local keep: { [string]: boolean } = {}
		for i, m in want do
			keep[m.Id] = true
			local r = rows[sec][m.Id]
			if r == nil then
				r = makeRow(sec, m, i)
				fixFlood(r)
				rows[sec][m.Id] = r
			end
			r.M = m
			setText(r, m.Text)
			valSet(r.Slot, i)
			valSet(r.P, HudMissions.pct(m))
			r.InAt = -1e9
			r.DoneMode = if HudMissions.pct(m) >= 1 then "Full" else nil
		end
		for id, r in rows[sec] do
			if not keep[id] then
				r.Frame:Destroy()
				rows[sec][id] = nil
			end
		end
	end
	-- (M23) the top 3 changed: rows glide, a row that drops out slides away, a new one drops in
	local function sync(sec: string, t: number)
		local list = if S.Data ~= nil then S.Data[sec] else {}
		local want = HudMissions.top(list)
		local keep: { [string]: boolean } = {}
		for _, m in want do
			keep[m.Id] = true
		end
		local left = false
		for id, r in rows[sec] do
			if not keep[id] then
				r.OutAt = t
				left = true
				rows[sec][id] = nil
				table.insert(dying, r)
			end
		end
		local moved = left
		for i, m in want do
			local r = rows[sec][m.Id]
			if r ~= nil then
				r.M = m
				if math.abs(r.Slot.To - i) > 1e-6 then
					valTo(r.Slot, i, M.Reorder.Glide, t, "outCubic")
					moved = true
				end
			else
				r = makeRow(sec, m, i)
				fixFlood(r)
				rows[sec][m.Id] = r
				local at = t + (if left then M.Reorder.InDelay else 0)
				r.InAt = at
				local p = HudMissions.pct(m)
				if p >= 1 then
					r.DoneMode, r.DoneAt = "Land", at + M.Open.Row
				else
					valSet(r.P, 0)
					valTo(r.P, p, M.Open.Ring, at, "outCubic", M.Open.RingDelay)
				end
				S.Seen[m.Id] = p
				moved = true
			end
		end
		if moved then
			S.Stats.Reorders += 1
		end
	end
	-- a section's data changed while it shows: M21 / M22 on its rows, then M23
	local function update(sec: string, list: { Mission }, t: number)
		local byId: { [string]: Mission } = {}
		for _, m in list do
			byId[m.Id] = m
		end
		local wait = 0
		for id, r in rows[sec] do
			local m = byId[id]
			if m ~= nil then
				r.M = m
				setText(r, m.Text)
				local old, new = S.Seen[id] or valAt(r.P, t), HudMissions.pct(m)
				if new >= 1 and old < 1 then
					valTo(r.P, 1, M.Complete.Fill, t, "inOutCubic")
					r.DoneMode, r.DoneAt, r.Burst = "Complete", t, false
					S.Stats.Completes += 1
					wait = math.max(wait, M.Complete.Settle)
				elseif new < 1 and math.abs(new - old) > 1e-6 then
					valTo(r.P, new, M.Progress.Time, t, "outCubic")
					r.FlashAt = t
					r.DoneMode = nil
					S.Stats.Progress += 1
					wait = math.max(wait, M.Progress.Time + 0.05)
				elseif new >= 1 and r.DoneMode == nil then
					r.DoneMode = "Full"
				end
				S.Seen[id] = new
			end
		end
		S.SyncAt[sec] = t + wait
	end
	-- (M24) a new day: the daily rows dry, the new ones drop in with empty rings
	local function reset(sec: string, t: number)
		local i = 0
		for id, r in rows[sec] do
			r.DryAt = t + i * M.Reset.Gap
			i += 1
			rows[sec][id] = nil
			table.insert(dying, r)
		end
		heads[sec].At = t + M.Reset.NewAt
		local want = HudMissions.top(S.Data[sec])
		for k, m in want do
			local r = makeRow(sec, m, k)
			fixFlood(r)
			rows[sec][m.Id] = r
			local at = t + M.Reset.NewAt + 0.06 + (k - 1) * M.Open.RowGap
			r.InAt = at
			valSet(r.P, 0)
			valTo(r.P, HudMissions.pct(m), M.Open.Ring, at, "outCubic", M.Open.RingDelay)
			r.DoneMode = nil
			S.Seen[m.Id] = HudMissions.pct(m)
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
		local data = HudMissions.candidates(view, quests)
		local oldDay = S.Day
		S.Data = data
		S.Day = data.Day
		if not animate then
			placeRows("Daily", data.Daily)
			placeRows("Weekly", data.Weekly)
			return
		end
		if oldDay ~= nil and data.Day ~= nil and data.Day ~= oldDay then
			reset("Daily", t)
		else
			update("Daily", data.Daily, t)
		end
		update("Weekly", data.Weekly, t)
	end

	-- ---------------- the panel's place (Layout) and the pad links
	local function relink()
		local pad = S.Pad
		local play, coinsAdd = pad.Play :: any, pad.CoinsAdd :: any
		local arrow = P.Arrow :: any
		local open = S.Open
		viewHit.Selectable = open
		if play ~= nil then
			play.NextSelectionLeft = if open then viewHit else arrow
		end
		viewHit.NextSelectionRight = play
		viewHit.NextSelectionDown = coinsAdd
		viewHit.NextSelectionUp = arrow
		arrow.NextSelectionRight = play
		arrow.NextSelectionDown = if open then viewHit else coinsAdd
		if coinsAdd ~= nil then
			coinsAdd.NextSelectionUp = if open then viewHit else arrow
		end
	end
	local function layout(info: any, extra: { [string]: any }?)
		S.Info = info
		local e = extra or {}
		S.Pad = { Play = e.Play, CoinsAdd = e.CoinsAdd }
		if not info.Measured then
			return
		end
		local place = HudMissions.place(info, number("MissionsSize", 1.25, 0.5, 2), number("MissionsPhoneSize", 1.75, 1, 3), e.CoinsTop)
		local wasPhone = phone()
		S.Place = place
		local clip = P.Clip :: Frame
		clip.ClipsDescendants = place.Phone
		P.Panel.Position = UDim2.fromOffset(place.Centre.X, place.Centre.Y)
		-- touch: >= 44 pt targets
		local s = place.Scale
		local need = if info.Touch then math.ceil(HudMissions.TouchTarget / math.max(s, 1e-3)) else 0 -- (UDim2 offsets are whole px)
		P.Arrow.Size = UDim2.fromOffset(math.max(34, need), math.max(34, need))
		viewHit.Size = UDim2.fromOffset(294, math.max(40, need))
		-- phones start tucked away (D37), the desktop keeps the player's choice
		if place.Phone and not wasPhone then
			S.Open = false
			valSet(S.Out, 1)
		elseif not place.Phone and wasPhone then
			local saved = savedOpen()
			S.Open = if saved == nil then true else saved
			valSet(S.Out, if S.Open then 0 else 1)
			valSet(S.Dim, 0)
		end
		relink()
	end

	-- ---------------- input
	local function openPage()
		local has = actions.Has
		if has ~= nil then
			local ok, exists = pcall(has, "Pass")
			if ok and exists == false then
				return
			end
		end
		if actions.Open ~= nil then
			actions.Open("Pass")
		end
	end
	local function setOpen(open: boolean, t: number, save: boolean)
		if open == S.Open then
			return
		end
		S.Open = open
		S.Stats.Toggles += 1
		local T = M.Toggle
		valTo(S.Out, if open then 0 else 1, T.Time, t, if open then "outCubic" else "inOutCubic")
		S.ArrowPressAt = t
		if phone() then
			valTo(S.Dim, if open then 1 else 0, 0.2, t, "linear")
		elseif save then
			pcall(settings.Set, if open then "Open" else "Tucked")
		end
		relink()
	end
	local function hoverHandle(handle: any, v: Val, inTime: number, outTime: number, onHot: (() -> ())?)
		table.insert(connections, handle.StateChanged:Connect(function(visual: string)
			local t = clock()
			local hot = visual == "Hot" or visual == "Pressed"
			if hot and v.To < 1 then
				valTo(v, 1, inTime, t, "outCubic")
				if onHot ~= nil then
					onHot()
				end
			elseif not hot and v.To > 0 then
				valTo(v, 0, outTime, t, "outCubic")
			end
		end))
	end
	do
		local viewHandle = UiFx.Button(viewHit, { HoverScale = 1, PressScale = 1, SelectionRing = true, MinTouchSize = 0 })
		hoverHandle(viewHandle, S.ViewHover, M.View.HoverIn, M.View.HoverOut, function()
			S.HoverAt = clock()
		end)
		table.insert(connections, viewHandle.Activated:Connect(function()
			local t = clock()
			S.PressAt, S.SplatAt, S.SplatLeave = t, t, t + M.View.SplatHold
			S.Stats.ViewAll += 1
			if phone() then
				setOpen(false, t, false)
			end
			openPage()
		end))
		local arrowHandle = UiFx.Button(P.Arrow, { HoverScale = 1, PressScale = 1, SelectionRing = true, MinTouchSize = 0 })
		hoverHandle(arrowHandle, S.ArrowHover, M.Toggle.HoverTime, M.Toggle.HoverTime, nil)
		table.insert(connections, arrowHandle.Activated:Connect(function()
			setOpen(not S.Open, clock(), true)
		end))
		if P.Dim ~= nil then
			table.insert(connections, (P.Dim :: TextButton).Activated:Connect(function()
				if phone() and S.Open then
					setOpen(false, clock(), false)
				end
			end))
		end
	end

	-- ---------------- render
	local function render(t: number, alphaOk: boolean)
		local place = S.Place
		if place == nil then
			return
		end
		local s = place.Scale
		local T = M.Toggle
		local out = valAt(S.Out, t)
		local slide = valAt(S.Slide, t)
		local popS = valAt(S.Pop, t)
		if P.Scale ~= nil then
			(P.Scale :: UIScale).Scale = math.max(s * popS, 0.001)
		end
		P.Panel.Position = UDim2.fromOffset(place.Centre.X + slide * s, place.Centre.Y)
		P.Panel.Visible = slide > M.Open.From + 1 -- parked off the left edge (before the opening, after an exit): not drawn
		P.Body.Position = UDim2.fromOffset(PANEL.X / 2 + T.Slide * out, PANEL.Y / 2)
		P.Body.Visible = out < 0.999
		-- the arrow rides to the edge and turns (◀ open, ▶ tucked away) over the last 45 %
		local flip = clamp01((out - T.FlipFrom) / (1 - T.FlipFrom))
		local arrowHome = designToPanel(354.5, 338)
		P.Arrow.Position = UDim2.fromOffset(arrowHome.X + (T.ArrowTo - 354.5 + 17) * out, arrowHome.Y)
		local rot = 180 - 180 * flip
		for _, name in { "Shape", "Shadow" } do
			local part = P.Arrow:FindFirstChild(name) :: GuiObject?
			if part ~= nil then
				part.Rotation = rot
			end
		end
		local ap = pose(P.Arrow)
		if ap ~= nil then
			ap.Scale = (1 + (T.Hover - 1) * valAt(S.ArrowHover, t)) * pop(t - S.ArrowPressAt)
		end
		-- the phone's dim
		if P.Dim ~= nil then
			local dim = valAt(S.Dim, t)
			P.Dim.Visible = place.Phone and dim > 0.001
			if alphaOk then
				P.Dim.BackgroundTransparency = 1 - M.Dim * dim
			end
		end
		-- headers stamp
		for sec, h in heads do
			local head = P.Heads[sec]
			if head ~= nil then
				local ht = t - h.At
				head.Visible = ht >= 0
				local hp = pose(head)
				if hp ~= nil then
					hp.Scale = if ht < 0 then 0.001 else lerp(M.Open.HeadFrom, 1, EASE.outBack(u01(ht, M.Open.Head)))
				end
			end
		end
		-- rows
		for _, sec in { "Daily", "Weekly" } do
			for id, r in rows[sec] do
				if not renderRow(r, t, alphaOk) then
					r.Frame:Destroy()
					rows[sec][id] = nil
				end
			end
		end
		for i = #dying, 1, -1 do
			if not renderRow(dying[i], t, alphaOk) then
				dying[i].Frame:Destroy()
				table.remove(dying, i)
			end
		end
		stepFx(t)
		-- VIEW ALL: drops in, hover lift + grow, the press pop, one shine pass, the splat at its left end
		local vt = t - S.ViewIn
		local va = if vt < 0 then 0 else EASE.outCubic(u01(vt, M.Open.Row))
		P.View.Visible = vt >= 0
		local h = valAt(S.ViewHover, t)
		local vp = pose(P.View)
		if vp ~= nil then
			vp.Scale = math.max(lerp(M.Open.RowFrom, 1, va) * (1 + (M.View.Grow - 1) * h) * pop(t - S.PressAt), 0.001)
		end
		local viewHome = designToPanel(39 + 147, 721 + 42.91 / 2)
		P.View.Position = UDim2.fromOffset(viewHome.X, viewHome.Y - M.Open.RowDrop * (1 - va) - M.View.Lift * h)
		if P.Band ~= nil then
			local st = t - S.HoverAt
			local su = u01(st, M.View.Shine)
			P.Band.Visible = st >= 0 and su < 1
			P.Band.Position = UDim2.fromOffset(lerp(-47, 353, EASE.outQuad(su)), 20)
		end
		if P.Splat ~= nil then
			local lt = t - S.SplatAt
			local shown = lt >= 0 and lt < M.View.SplatHold + M.View.SplatDry
			P.Splat.Visible = shown
			if shown then
				local k = if lt < 0.08 then lerp(0, 1.15, EASE.outQuart(lt / 0.08)) elseif lt < 0.18 then lerp(1.15, 1, EASE.outCubic((lt - 0.08) / 0.1)) else 1
				local a = 1
				local lv = t - S.SplatLeave
				if lv > 0 then
					a = 1 - u01(lv, M.View.SplatDry)
					k *= 1 - 0.15 * u01(lv, M.View.SplatDry)
				end
				local d = 2 * M.View.Splat * k
				P.Splat.Size = UDim2.fromOffset(d, d)
				P.Splat.Rotation = -18
				if alphaOk then
					P.Splat.ImageTransparency = 1 - a
				end
			end
		end
	end

	-- ---------------- lifecycle
	local self: { [string]: any } = {}

	function self.Layout(_self: any, info: any, extra: { [string]: any }?)
		layout(info, extra)
	end

	-- M18: the panel lands with the lobby's full opening (rings fill from what was last drawn: D36)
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
		if not phone() then
			local saved = savedOpen()
			if saved ~= nil and saved ~= S.Open then
				S.Open = saved
				valSet(S.Out, if saved then 0 else 1)
				relink()
			end
		end
		local i = 0
		for _, sec in { "Daily", "Weekly" } do
			heads[sec].At = t0 + O.FirstRow - 0.06 + i * O.RowGap
			local list = {}
			for _, r in rows[sec] do
				table.insert(list, r)
			end
			table.sort(list, function(a, b)
				return a.Slot.To < b.Slot.To
			end)
			for _, r in list do
				local at = t0 + O.FirstRow + i * O.RowGap
				r.InAt = at
				local from = S.Seen[r.M.Id] or 0
				local p = HudMissions.pct(r.M)
				if p >= 1 and from >= 1 then
					r.DoneMode, r.DoneAt = "Land", at + O.Row
				elseif p >= 1 then
					-- finished since the last look: the ring fills, then M22 once the row has landed
					valSet(r.P, from)
					r.DoneMode, r.DoneAt, r.Burst = "Complete", at + O.Row, false
					valTo(r.P, 1, M.Complete.Fill, at + O.Row, "inOutCubic")
				else
					r.DoneMode = nil
					valSet(r.P, from)
					valTo(r.P, p, O.Ring, at, "outCubic", O.RingDelay)
				end
				S.Seen[r.M.Id] = p
				i += 1
			end
		end
		S.ViewIn = t0 + O.FirstRow + i * O.RowGap
		S.Opened = true
		render(now, false)
	end

	-- M19: back from a menu: the whole panel pops back (rows as they were)
	function self.QuickPop(_self: any, t: number?)
		local now = t or clock()
		S.Exit = false
		S.Stats.Quick += 1
		valSet(S.Slide, 0)
		valSet(S.Pop, M.Quick.From)
		valTo(S.Pop, 1, M.Quick.Time, now, "outBack")
		if not S.Opened then
			self:PlayIntro(now)
			return
		end
		readData(now, true)
		render(now, false)
	end

	-- M20: it leaves with the HUD
	function self.PlayExit(_self: any, t: number?)
		local now = t or clock()
		S.Exit = true
		S.Stats.Exits += 1
		valTo(S.Slide, M.Exit.To, M.Exit.Time, now, "inCubic")
		if phone() and S.Open then
			setOpen(false, now, false)
		end
		S.SplatAt = -1e9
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
			for sec, at in S.SyncAt do
				if t >= at then
					S.SyncAt[sec] = nil
					sync(sec, t)
				end
			end
		end
		render(t, alphaOk ~= false)
	end

	-- specs / previews
	function self.SetOpen(_self: any, open: boolean, t: number?)
		setOpen(open, t or clock(), true)
	end
	function self.PressViewAll(_self: any)
		UiFx.Activate(viewHit)
	end
	function self.GetParts(_self: any): { [string]: any }
		return { ViewAll = viewHit, Arrow = P.Arrow, Dim = P.Dim, Panel = P.Panel, Body = P.Body }
	end

	function self.Inspect(_self: any): { [string]: any }
		local t = clock()
		local function list(sec: string): { any }
			local out = {}
			for _, r in rows[sec] do
				table.insert(out, {
					Id = r.M.Id,
					Text = r.M.Text,
					Pct = HudMissions.pct(r.M),
					Shown = r.Shown,
					Slot = valAt(r.Slot, t),
					Done = r.DoneMode,
					Visible = r.Frame.Visible,
				})
			end
			table.sort(out, function(a, b)
				return a.Slot < b.Slot
			end)
			return out
		end
		local place = S.Place
		return {
			Design = HudMissions.Design,
			Open = S.Open,
			Out = valAt(S.Out, t),
			Phone = phone(),
			Scale = if place ~= nil then place.Scale else nil,
			Centre = if place ~= nil then place.Centre else nil,
			Top = if place ~= nil then place.Top else nil,
			Bottom = if place ~= nil then place.Bottom else nil,
			Daily = list("Daily"),
			Weekly = list("Weekly"),
			ViewHover = valAt(S.ViewHover, t),
			SplatShown = P.Splat ~= nil and P.Splat.Visible,
			ArrowRotation = (P.Arrow:FindFirstChild("Shape") :: any).Rotation,
			ArrowSize = P.Arrow.Size,
			ViewHitSize = viewHit.Size,
			Dim = valAt(S.Dim, t),
			Stats = table.clone(S.Stats),
			PadLeftOfPlay = if S.Pad.Play ~= nil and (S.Pad.Play :: any).NextSelectionLeft ~= nil then ((S.Pad.Play :: any).NextSelectionLeft :: Instance).Name else nil,
		}
	end

	function self.Destroy(_self: any)
		for _, c in connections do
			c:Disconnect()
		end
		table.clear(connections)
		for _, sec in { "Daily", "Weekly" } do
			for _, r in rows[sec] do
				r.Frame:Destroy()
			end
			table.clear(rows[sec])
		end
		for _, r in dying do
			r.Frame:Destroy()
		end
		table.clear(dying)
		for _, f in fx do
			f.Ring:Destroy()
			for _, d in f.Drops do
				d.Frame:Destroy()
			end
		end
		table.clear(fx)
		viewHit:Destroy()
	end

	-- the first look: nothing shows until the lobby's opening
	valSet(S.Slide, M.Open.From)
	for _, sec in { "Daily", "Weekly" } do
		heads[sec].At = 1e9
	end
	S.ViewIn = 1e9
	local saved = savedOpen()
	if saved == false then
		S.Open = false
		valSet(S.Out, 1)
	end
	return self
end

return HudMissions
