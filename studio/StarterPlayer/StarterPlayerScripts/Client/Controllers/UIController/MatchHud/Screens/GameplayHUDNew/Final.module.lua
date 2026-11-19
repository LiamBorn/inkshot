--!strict
--[[
	GameplayHUDNew.Final (2026-10-21, FinalGameplayHUD build, lead; reference/final_gameplay_hud/build/CONTRACT.md,
	PLAN.md §3-§6, every decision D1-D30 chosen): the binder for a Design = "Final" template. GameplayHUDNew binds it
	beside Trythis (which then binds only the round map and the key hints) and keeps the guns, abilities, HP bar and
	version line it always had.

	Its own parts (motion ported from the plan's preview, preview/src/final.js, that every video shows):
	  Timer        C1-C6  drops in, the digits that change roll, yellow from 1:00, red from 0:10 with a kick each
	                      second, the panel's edge pulses red, the mode under it ("TDM" / "CTF" / "FFA" + target icon),
	                      OVERTIME counting up from +0:00 (D21 "01:51", D22, D24)
	  PointsL / R  S1-S5  your team on the left in your ink (D28); slide out from the clock and splat on; the number
	                      rolls, punches x1.38 with a wobble; the splat jelly-squashes and flashes, throws ink and drips
	                      (GooFx, D26); the leader swells and breathes (D8: no Leading! badge); a tie puts both back
	  TagCounter   K1-K6  your kills + "N Streak": slides in, the icon kicks a quarter turn on each splat, the numbers roll
	                      and pop; every 5th in a row the streak flashes gold, a shine crosses, two sparkles (no drips:
	                      user, 10-21); a splat on you sinks the streak away (no drips), then "0 Streak" at half strength
	Children (sessions, CONTRACT.md): Roster (the top 10), Announce (the announcement plate + ability banner), Coins (the
	coin feed + currency pill), XPFeed (2026-10-27 polish, build/polish/CONTRACT.md: the XP Feed lines that replace the
	orange coin line on a Screen.CoinFeed with Style = "XP"; Coins' flying coins then leave its lines, wired in new()).
	Each is optional: a missing or failing child leaves the others running.
	Phones (D29): the children read frame.Device == "Touch".
	(2026-11-18, FinalV5 D2; reference/gameplay_ui_build/hud/CHANGES.md) Timer attribute ClockRoll = false: on each tick the
	clock's text changes at once (no C2 roll); the colours, the last-10-s kick and overtime stay.
]]

local Goo = require(script.Goo)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function optional(node: Instance?): any
	if node == nil or not node:IsA("ModuleScript") then
		return nil
	end
	local ok, value = pcall(require, node)
	if not ok then
		warn("[GameplayHUDNew.Final] " .. node.Name .. ": " .. tostring(value))
		return nil
	end
	return value
end

local Roster: any = optional(script:FindFirstChild("Roster"))
local Announce: any = optional(script:FindFirstChild("Announce"))
local Coins: any = optional(script:FindFirstChild("Coins"))
-- (2026-10-27 polish) the XP Feed (Final.XPFeed): it binds only on a Style = "XP" coin feed
local XPFeed: any = optional(script:FindFirstChild("XPFeed"))
-- the clock's RichText outline and digit roll (Trythis.strokeText / clockSplit, pure)
local TrythisLib: any = optional(script.Parent:FindFirstChild("Trythis"))

local Final = {}
Final.__index = Final

local RUNTIME = "HudNewRuntime"
local DESIGN_W, DESIGN_H = 1920, 1080
local WHITE = Color3.new(1, 1, 1)
local YELLOW = Color3.fromRGB(255, 226, 64)
local CLOCK_RED = Color3.fromRGB(255, 75, 75)
local OUTLINE = Goo.Outline
local clamp, lerp, outCubic, outBack, u01 = Goo.clamp, Goo.lerp, Goo.outCubic, Goo.outBack, Goo.u01

-- the HUD's intro beats (seconds after the Timer pose starts): the plan's preview timing
local TIMER_AT = 0
local POINTS_AT = 0.12
local TAG_AT = 0.2

------------------------------------------------------------------------------------------------
-- Pure
------------------------------------------------------------------------------------------------

-- "01:51" (D21): whole seconds, rounded up, two-digit minutes
function Final.mmss(seconds: number): string
	local s = math.max(0, math.ceil(seconds - 1e-6))
	return string.format("%02d:%02d", math.floor(s / 60), s % 60)
end

-- "+0:12" (D22): the sudden death counting up
function Final.overtimeText(elapsed: number): string
	local s = math.max(0, math.floor(elapsed))
	return string.format("+%d:%02d", math.floor(s / 60), s % 60)
end

-- the clock's colour: yellow from 1:00, red in the last 10 s, white in overtime
function Final.clockColor(remaining: number?, overtime: boolean): Color3
	if overtime or remaining == nil or remaining <= 0 then
		return WHITE
	end
	if remaining <= 10.0001 then
		return CLOCK_RED
	end
	if remaining <= 60.0001 then
		return YELLOW
	end
	return WHITE
end

-- a mode's short name (ModeCatalog ShortName; "TDM" / "CTF" / "FFA" …)
local SHORT = { TeamDeathmatch = "TDM", CaptureTheFlag = "CTF", FreeForAll = "FFA", TurfWar = "TURF", GunGame = "GUN GAME", Duel = "DUEL" }
local ModeCatalog: any = nil
do
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local modes = if shared ~= nil then shared:FindFirstChild("Modes") else nil
	ModeCatalog = optional(if modes ~= nil then modes:FindFirstChild("ModeCatalog") else nil)
end
function Final.modeShort(modeId: string?): string
	if modeId == nil or modeId == "" then
		return ""
	end
	if ModeCatalog ~= nil then
		local ok, entry = pcall(function()
			local catalog: any = ModeCatalog
			if type(catalog.get) == "function" then
				return catalog.get(modeId)
			end
			if type(catalog.Get) == "function" then
				return catalog.Get(modeId)
			end
			if type(catalog.Modes) == "table" then
				return catalog.Modes[modeId]
			end
			return catalog[modeId]
		end)
		if ok and type(entry) == "table" and type(entry.ShortName) == "string" and entry.ShortName ~= "" then
			return string.upper(entry.ShortName)
		end
	end
	return SHORT[modeId] or string.upper(modeId)
end

-- which team sits left (yours, D28) and right
function Final.sides(store: any): (number, number)
	local ok, mine = pcall(function()
		return store:LocalTeam()
	end)
	local left = if ok and type(mine) == "number" and mine == 2 then 2 else 1
	return left, if left == 1 then 2 else 1
end

local function teamScore(store: any, teamId: number): number
	local scores = if store ~= nil and store.Match ~= nil then store.Match.TeamScores else nil
	return if type(scores) == "table" then math.floor(tonumber(scores[teamId]) or 0) else 0
end

-- true when the match has two scoring teams (the Points splats hide in FFA)
local function twoTeams(store: any): boolean
	local scores = if store ~= nil and store.Match ~= nil then store.Match.TeamScores else nil
	if type(scores) ~= "table" then
		return false
	end
	local ok, mine = pcall(function()
		return store:LocalTeam()
	end)
	return ok and type(mine) == "number" and mine > 0
end

------------------------------------------------------------------------------------------------
-- Instance helpers
------------------------------------------------------------------------------------------------

local function child(node: Instance?, path: string): Instance?
	local at = node
	for name in string.gmatch(path, "[^%.]+") do
		if at == nil then
			return nil
		end
		at = at:FindFirstChild(name)
	end
	return at
end
local function gui(node: Instance?, path: string): GuiObject?
	local found = child(node, path)
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end
local function label(node: Instance?, path: string): TextLabel?
	local found = child(node, path)
	return if found ~= nil and found:IsA("TextLabel") then found else nil
end
local function image(node: Instance?, path: string): ImageLabel?
	local found = child(node, path)
	return if found ~= nil and found:IsA("ImageLabel") then found else nil
end
local function setVisible(g: GuiObject?, on: boolean)
	if g ~= nil and g.Visible ~= on then
		g.Visible = on
	end
end
local function setText(l: TextLabel?, text: string)
	if l ~= nil and l.Text ~= text then
		l.Text = text
	end
end
local function setTextAlpha(l: TextLabel?, alpha: number)
	if l == nil then
		return
	end
	local t = 1 - clamp(alpha, 0, 1)
	if math.abs(l.TextTransparency - t) > 1e-3 then
		l.TextTransparency = t
	end
	local stroke = l:FindFirstChildOfClass("UIStroke")
	if stroke ~= nil and math.abs(stroke.Transparency - t) > 1e-3 then
		stroke.Transparency = t
	end
end
local function setColor(l: TextLabel?, c: Color3)
	if l ~= nil and l.TextColor3 ~= c then
		l.TextColor3 = c
	end
end

-- a part's design home: its Position and Size as authored (the motion is applied around them)
type Home = { Part: GuiObject, Pos: UDim2, Size: UDim2, Rot: number }
local function home(part: GuiObject?): Home?
	if part == nil then
		return nil
	end
	return { Part = part, Pos = part.Position, Size = part.Size, Rot = part.Rotation }
end
-- place a part: offset (design px, relative to its parent's design size) + scale (sx, sy) + rotation
local function pose(h: Home?, dx: number, dy: number, sx: number, sy: number, rot: number, parentW: number, parentH: number)
	if h == nil then
		return
	end
	local p, s = h.Pos, h.Size
	local pos = UDim2.new(p.X.Scale + dx / parentW, p.X.Offset, p.Y.Scale + dy / parentH, p.Y.Offset)
	local size = UDim2.new(s.X.Scale * sx, s.X.Offset * sx, s.Y.Scale * sy, s.Y.Offset * sy)
	local part = h.Part
	if part.Position ~= pos then
		part.Position = pos
	end
	if part.Size ~= size then
		part.Size = size
	end
	local r = h.Rot + rot
	if math.abs(part.Rotation - r) > 1e-3 then
		part.Rotation = r
	end
end
------------------------------------------------------------------------------------------------
-- Construction
------------------------------------------------------------------------------------------------

export type Context = {
	Gui: ScreenGui,
	Root: Instance,
	Store: any,
	Motion: any?,
	Feats: any?,
	Lib: any?, -- { Ui, TimerModel, KillBarModel, Remaining, TierOf }
	Refuse: (() -> ())?,
}

type PointsSide = {
	Side: number, -- -1 left (yours), 1 right
	Frame: GuiObject,
	Home: Home,
	Splat: ImageLabel?,
	SplatColor: Color3?,
	Gloss: ImageLabel?,
	Drops: { ImageLabel }, -- Drop1-Drop4: InkTint droplets painted with the splat (a Gloss child each)
	Label: TextLabel?,
	LabelHome: Home?,
	Score: TextLabel?,
	ScoreHome: Home?,
	Old: TextLabel?,
	OldHome: Home?,
	Fx: any,
	W: number,
	H: number,
	TeamId: number,
	Shown: number,
	Prev: number,
	At: number,
	Lead: number, -- eased 0..1
	Ink: Color3,
}

function Final.new(ctx: Context): any
	local root = ctx.Root
	local self = setmetatable({
		_ctx = ctx,
		_gui = ctx.Gui,
		_root = root,
		_store = ctx.Store,
		_lib = ctx.Lib or {},
		_now = 0,
		_device = "KeyboardMouse",
		_children = {},
		_inspect = {} :: { [string]: any },
		-- clock
		_timer = gui(root, "Timer"),
		_timerHome = nil :: Home?,
		_time = label(root, "Timer.Time"),
		_rollOld = label(root, "Timer.RollOld"),
		_rollNew = label(root, "Timer.RollNew"),
		_timeHome = nil :: Home?,
		_glow = image(root, "Timer.Glow"),
		_mode = label(root, "Timer.Mode"),
		_modeHome = nil :: Home?,
		_modeIcon = gui(root, "Timer.ModeIcon"),
		_modeIconHome = nil :: Home?,
		_clockText = "",
		_clockPrev = "",
		_clockAt = -math.huge,
		_clockWhole = true,
		_sec = nil :: number?,
		_secAt = -math.huge,
		_overtimeAt = -math.huge,
		_wasOvertime = false,
		-- points
		_points = {} :: { PointsSide },
		-- tag counter
		_tag = gui(root, "TagCounter"),
		_tagHome = nil :: Home?,
		_tagIcon = gui(root, "TagCounter.Icon"),
		_tagIconHome = nil :: Home?,
		_kills = label(root, "TagCounter.Kills"),
		_killsHome = nil :: Home?,
		_killsOld = label(root, "TagCounter.KillsOld"),
		_killsOldHome = nil :: Home?,
		_streak = label(root, "TagCounter.Streak"),
		_streakHome = nil :: Home?,
		_streakOld = label(root, "TagCounter.StreakOld"),
		_streakOldHome = nil :: Home?,
		_shine = image(root, "TagCounter.Shine"),
		_tagFx = nil :: any,
		_tagKills = -1,
		_tagKillsPrev = 0,
		_tagKillAt = -math.huge,
		_tagStreak = -1,
		_tagStreakPrev = 0,
		_tagStreakAt = -math.huge,
		_tagMileAt = -math.huge,
		_tagLostAt = -math.huge,
		_tagLostFrom = 0,
	}, Final)
	local s: any = self
	-- clock homes
	s._timerHome = home(s._timer)
	s._clockRoll = s._timer == nil or (s._timer :: GuiObject):GetAttribute("ClockRoll") ~= false -- (2026-11-18, FinalV5 D2)
	s._timeHome = home(s._time)
	s._modeHome = home(s._mode)
	s._modeIconHome = home(s._modeIcon)
	if s._glow ~= nil then
		s._glow.ImageTransparency = 1
	end
	setVisible(s._rollOld, false)
	setVisible(s._rollNew, false)
	-- the Points splats (PointsL = yours, PointsR = theirs)
	for index, name in { "PointsL", "PointsR" } do
		local frame = gui(root, name)
		if frame ~= nil then
			local splat = image(frame, "Splat")
			local drops: { ImageLabel } = {}
			for i = 1, 6 do
				local drop = image(frame, "Drop" .. i)
				if drop ~= nil then
					table.insert(drops, drop)
				end
			end
			local w = math.max(1, (tonumber(frame:GetAttribute("DesignW")) or 214.7))
			local h = math.max(1, (tonumber(frame:GetAttribute("DesignH")) or 148))
			local side: PointsSide = {
				Side = if index == 1 then -1 else 1,
				Frame = frame,
				Home = home(frame) :: Home,
				Splat = splat,
				SplatColor = if splat ~= nil then splat.ImageColor3 else nil,
				Gloss = image(frame, "Gloss"),
				Drops = drops,
				Label = label(frame, "Label"),
				LabelHome = home(label(frame, "Label")),
				Score = label(frame, "Score"),
				ScoreHome = home(label(frame, "Score")),
				Old = label(frame, "ScoreOld"),
				OldHome = home(label(frame, "ScoreOld")),
				Fx = Goo.newFx(frame, w, h),
				W = w,
				H = h,
				TeamId = index,
				Shown = -1,
				Prev = 0,
				At = -math.huge,
				Lead = 0,
				Ink = WHITE,
			}
			setVisible(side.Old, false)
			table.insert(s._points, side)
		end
	end
	-- the tag counter
	s._tagHome = home(s._tag)
	s._tagIconHome = home(s._tagIcon)
	s._killsHome = home(s._kills)
	s._killsOldHome = home(s._killsOld)
	s._streakHome = home(s._streak)
	s._streakOldHome = home(s._streakOld)
	setVisible(s._killsOld, false)
	setVisible(s._streakOld, false)
	if s._shine ~= nil then
		s._shine.ImageTransparency = 1
	end
	if s._tag ~= nil then
		s._tagFx = Goo.newFx(s._tag, tonumber(s._tag:GetAttribute("DesignW")) or 216, tonumber(s._tag:GetAttribute("DesignH")) or 70)
	end
	-- the children (sessions): one context with both spellings the briefs used
	local childCtx = {
		Gui = ctx.Gui,
		gui = ctx.Gui,
		Root = root,
		screen = root,
		Screen = root,
		Store = ctx.Store,
		store = ctx.Store,
		Feats = ctx.Feats,
		feats = ctx.Feats,
		Motion = ctx.Motion,
		Goo = Goo,
		Lib = ctx.Lib,
		Refuse = ctx.Refuse,
		now = 0,
	}
	-- (2026-10-27 polish) XPFeed before Coins: it takes each reward line and steps first, so a line's coins find it
	for _, entry in { { "Roster", Roster }, { "Announce", Announce }, { "XPFeed", XPFeed }, { "Coins", Coins } } do
		local name, module = entry[1] :: string, entry[2]
		if module ~= nil and type(module.new) == "function" then
			local ok, built = pcall(module.new, childCtx)
			if ok and built ~= nil then
				table.insert(s._children, { Name = name, Binder = built })
			elseif not ok then
				warn("[GameplayHUDNew.Final] " .. name .. ".new: " .. tostring(built))
			end
		end
	end
	-- (2026-10-27 polish, XP8) the flying coins leave the XP Feed line's number (design px); without an XP Feed they
	-- keep the coin feed's spots
	local xpFeed, coinFeed = nil, nil
	for _, c in s._children do
		if c.Name == "XPFeed" then
			xpFeed = c.Binder
		elseif c.Name == "Coins" then
			coinFeed = c.Binder
		end
	end
	if xpFeed ~= nil and coinFeed ~= nil and type(coinFeed.SetCoinOrigin) == "function" and type(xpFeed.CoinOriginDesign) == "function" then
		local feed: any = xpFeed
		local ok, err = pcall(coinFeed.SetCoinOrigin, coinFeed, function(kind: string?, key: any?): (Vector2?, any?)
			return feed:CoinOriginDesign(kind, key)
		end)
		if not ok then
			warn("[GameplayHUDNew.Final] Coins:SetCoinOrigin: " .. tostring(err))
		end
	end
	return self
end

------------------------------------------------------------------------------------------------
-- Children
------------------------------------------------------------------------------------------------

local function each(self: any, method: string, ...: any)
	for _, c in self._children do
		local fn = c.Binder[method]
		if type(fn) == "function" then
			local ok, err = pcall(fn, c.Binder, ...)
			if not ok then
				warn("[GameplayHUDNew.Final] " .. c.Name .. ":" .. method .. ": " .. tostring(err))
			end
		end
	end
end

local function childNamed(self: any, name: string): any
	for _, c in self._children do
		if c.Name == name then
			return c.Binder
		end
	end
	return nil
end

function Final.OnEvent(self: any, name: string, payload: any, now: number?, extra: any)
	each(self, "OnEvent", name, payload, now or self._now, extra)
end

-- the coins the viewer earned: (2026-10-27 polish) the XP Feed's lines first, then the coin feed (its line or, on an XP
-- feed, only its flying coins and the pill)
function Final.OnReward(self: any, lines: { any }, now: number?)
	for _, name in { "XPFeed", "Coins" } do
		local child = childNamed(self, name)
		if child ~= nil and type(child.OnReward) == "function" then
			local ok, err = pcall(child.OnReward, child, lines, now or self._now)
			if not ok then
				warn("[GameplayHUDNew.Final] " .. name .. ":OnReward: " .. tostring(err))
			end
		end
	end
end

-- a lock ending (GameplayHUDNew.stepAbilities' ReadyAt edge): the ready banner (Announce lane B)
function Final.AbilityReady(self: any, key: string, item: string, tier: string?, now: number?)
	local announce = childNamed(self, "Announce")
	if announce ~= nil and type(announce.AbilityReady) == "function" then
		local ok, err = pcall(announce.AbilityReady, announce, key, item, tier, now or self._now)
		if not ok then
			warn("[GameplayHUDNew.Final] Announce:AbilityReady: " .. tostring(err))
		end
	end
end

------------------------------------------------------------------------------------------------
-- Steps
------------------------------------------------------------------------------------------------

local function since(self: any, key: string, now: number): number
	local motion = self._ctx.Motion
	if motion == nil or type(motion.Since) ~= "function" then
		return math.huge
	end
	local ok, value = pcall(motion.Since, motion, key, now)
	return if ok and type(value) == "number" then value else math.huge
end

-- the clock's outline in px: StrokeBase (design px) x the label's on-screen size over its design height
local function strokeOf(l: TextLabel): number
	local base = tonumber(l:GetAttribute("StrokeBase")) or 5
	local designH = tonumber(l:GetAttribute("DesignH"))
	local absH = l.AbsoluteSize.Y
	if designH ~= nil and designH > 0 and absH > 1 then
		return base * absH / designH
	end
	return base
end

local function strokeText(shown: string, hidden: string?, hiddenFirst: boolean, alpha: number, thickness: number): string
	if TrythisLib ~= nil and type(TrythisLib.strokeText) == "function" then
		return TrythisLib.strokeText(shown, hidden, hiddenFirst, thickness, 1 - alpha)
	end
	local esc = Goo.esc
	local body = string.format('<stroke color="#%s" thickness="%.2f" transparency="%.2f">%s</stroke>', OUTLINE:ToHex(), thickness, 1 - alpha, esc(shown))
	if hidden == nil or hidden == "" then
		return body
	end
	local ghost = '<font transparency="1">' .. esc(hidden) .. "</font>"
	return if hiddenFirst then ghost .. body else body .. ghost
end

local function clockLabel(l: TextLabel?, shown: string, hidden: string?, hiddenFirst: boolean, alpha: number, color: Color3)
	if l == nil then
		return
	end
	if not l.RichText then
		l.RichText = true
	end
	setText(l, strokeText(shown, hidden, hiddenFirst, alpha, strokeOf(l)))
	local t = 1 - clamp(alpha, 0, 1)
	if math.abs(l.TextTransparency - t) > 1e-3 then
		l.TextTransparency = t
	end
	setColor(l, color)
end

-- C1-C6
local function stepClock(self: any, frame: any, now: number, it: number)
	local timer = self._timer :: GuiObject?
	if timer == nil then
		return
	end
	local store = self._store
	local lib = self._lib
	local overtime = store.Match ~= nil and store.Match.Overtime == true
	local remaining: number? = nil
	if type(lib.Remaining) == "function" then
		pcall(function()
			remaining = lib.Remaining(store, frame.ServerNow)
		end)
	end
	local text: string
	if overtime then
		local started = if store.Match ~= nil then tonumber(store.Match.OvertimeStartedAt) else nil
		text = Final.overtimeText(if started ~= nil then frame.ServerNow - started else 0)
		if not self._wasOvertime then
			self._overtimeAt = now
		end
	else
		text = if remaining ~= nil then Final.mmss(remaining :: number) else "--:--"
	end
	self._wasOvertime = overtime
	if text ~= self._clockText then
		local first = self._clockText == ""
		local prefixNow = string.sub(text, 1, #text - 1)
		local prefixOld = string.sub(self._clockText, 1, #self._clockText - 1)
		self._clockWhole = first or prefixNow ~= prefixOld
		self._clockPrev = if first then text else self._clockText
		self._clockText = text
		self._clockAt = if first then -math.huge else now
	end
	local whole = if remaining ~= nil then math.ceil((remaining :: number) - 1e-6) else nil
	if whole ~= self._sec then
		if self._sec ~= nil and whole ~= nil and whole > 0 and (whole <= 10 or whole == 60 or whole == 30) and not overtime then
			self._secAt = now
		end
		self._sec = whole
	end
	local lastTen = not overtime and remaining ~= nil and (remaining :: number) <= 10.0001 and (remaining :: number) > 0
	local color = Final.clockColor(remaining, overtime)
	-- C1: the panel drops in (150 px, outBack 0.45 s)
	local ti = it - TIMER_AT
	local drop = if ti <= 0 then -150 elseif ti < 0.45 then -150 * (1 - outBack(ti / 0.45, 1.3)) else 0
	setVisible(timer, ti > 0)
	pose(self._timerHome, 0, drop, 1, 1, 0, DESIGN_W, DESIGN_H)
	-- C4: the live x1.22 kick at 60 / 30 / 10…1 (the clock's text)
	local kick = Goo.bump(now - self._secAt, 0.28, 1.22)
	-- C2: only the digits that change roll (out up, in from below, 0.2 s); the whole text when more than the last changed
	-- (2026-11-18, FinalV5 D2) no roll with ClockRoll = false: the new text at once
	local roll = if self._clockAt == -math.huge or self._clockRoll == false then 1 else outCubic(u01(now - self._clockAt, 0.2))
	local textNow, prev = self._clockText, self._clockPrev
	local th = self._timeHome :: Home?
	if th ~= nil then
		-- (playtest 10-21) 22 px, and the old digits fade by (1 - roll)^2, so they're gone before they rise past the
		-- panel's top edge (at 34 px with a linear fade the last digit floated over the panel: "08:1" + a loose 8)
		local dy = 22
		local fade = (1 - roll) * (1 - roll)
		if roll >= 1 then
			clockLabel(self._time, textNow, nil, false, 1, color)
			setVisible(self._time, true)
			setVisible(self._rollOld, false)
			setVisible(self._rollNew, false)
		elseif self._clockWhole then
			setVisible(self._time, false)
			clockLabel(self._rollOld, prev, nil, false, fade, color)
			clockLabel(self._rollNew, textNow, nil, false, roll, color)
			setVisible(self._rollOld, true)
			setVisible(self._rollNew, true)
		else
			local prefix, last = string.sub(textNow, 1, #textNow - 1), string.sub(textNow, -1)
			setVisible(self._time, true)
			clockLabel(self._time, prefix, last, false, 1, color)
			clockLabel(self._rollOld, string.sub(prev, -1), string.sub(prev, 1, #prev - 1), true, fade, color)
			clockLabel(self._rollNew, last, prefix, true, roll, color)
			setVisible(self._rollOld, true)
			setVisible(self._rollNew, true)
		end
		local parentH = tonumber((self._timer :: GuiObject):GetAttribute("DesignH")) or 110.6
		pose(th, 0, 0, kick, kick, 0, 1, parentH)
		local rollOld, rollNew = self._rollOld :: TextLabel?, self._rollNew :: TextLabel?
		if rollOld ~= nil then
			rollOld.Position = UDim2.new(th.Pos.X.Scale, th.Pos.X.Offset, th.Pos.Y.Scale - (dy * roll) / parentH, th.Pos.Y.Offset)
			rollOld.Size = th.Size
		end
		if rollNew ~= nil then
			rollNew.Position = UDim2.new(th.Pos.X.Scale, th.Pos.X.Offset, th.Pos.Y.Scale + (dy * (1 - roll)) / parentH, th.Pos.Y.Offset)
			rollNew.Size = th.Size
		end
	end
	-- C4: in the last 10 s the panel's edge pulses red each second
	if self._glow ~= nil then
		local u = if lastTen then 1 - (math.ceil(remaining :: number) - (remaining :: number)) else 0
		local a = if lastTen then 0.85 * u * u else 0
		local glow = self._glow :: ImageLabel
		if math.abs(glow.ImageTransparency - (1 - a)) > 1e-3 then
			glow.ImageTransparency = 1 - a
		end
	end
	-- C3: the mode stamps in under the clock; the icon spins once; C5: OVERTIME flips in (yellow), icon hidden
	local mt = ti - 0.25
	local stamp = if mt <= 0 then 1.6 else lerp(1.6, 1, outCubic(u01(mt, 0.18)))
	local ot = now - self._overtimeAt
	local flip = if overtime and ot < 0.22 then math.abs(math.cos(math.pi * ot / 0.22)) else 1
	local modeText = if overtime and ot >= 0.11 then "OVERTIME" else Final.modeShort(if store.Match ~= nil then store.Match.ModeId else nil)
	local mode = self._mode :: TextLabel?
	if mode ~= nil then
		setText(mode, modeText)
		setColor(mode, if modeText == "OVERTIME" then YELLOW else WHITE)
		setTextAlpha(mode, if mt > 0 then 1 else 0)
		pose(self._modeHome, 0, 0, stamp, stamp * math.max(flip, 0.02), 0, 1, 1)
	end
	local icon = self._modeIcon :: GuiObject?
	if icon ~= nil then
		local wob = if lastTen then 14 * math.sin(2 * math.pi * now / 0.4) else 0
		local spin = 360 * (1 - outCubic(u01(mt, 0.5)))
		local show = mt > 0 and modeText ~= "OVERTIME"
		setVisible(icon, show)
		local k = math.max(flip, 0.02)
		pose(self._modeIconHome, 0, 0, k, k, spin + wob, 1, 1)
	end
	self._inspect.Time = textNow
	self._inspect.ClockColor = color:ToHex()
	self._inspect.Mode = modeText
end

-- S1-S5
local function stepPoints(self: any, frame: any, now: number, it: number, mapOpen: boolean)
	local store = self._store
	local leftId, rightId = Final.sides(store)
	local both = twoTeams(store)
	local scores = { teamScore(store, leftId), teamScore(store, rightId) }
	local goo = Goo.enabled(self._root)
	local lead = if scores[1] == scores[2] then 0 elseif scores[1] > scores[2] then 1 else 2
	for index, p in self._points :: { PointsSide } do
		local teamId = if index == 1 then leftId else rightId
		p.TeamId = teamId
		local frameVisible = both and not mapOpen
		setVisible(p.Frame, frameVisible)
		if not frameVisible then
			continue
		end
		local ink = Goo.teamInk(store, teamId)
		p.Ink = ink
		local score = scores[index]
		if p.Shown < 0 then
			p.Shown = score
			p.Prev = score
		elseif score ~= p.Shown then
			p.Prev = p.Shown
			p.Shown = score
			p.At = now
			if goo and score > p.Prev then
				-- S2: it throws ink drops and sprays droplets, and 3 drips slide off its bottom
				local cx, cy = p.W * 0.5, p.H * 0.48
				p.Fx:Spray(cx, cy, 4, ink, { dist = { 0.9, 1.4 }, size = { 13, 20 }, radius = 70, gravity = 380, hold = 0.3 }, now)
				p.Fx:Spray(cx, cy, 8, ink:Lerp(WHITE, 0.45), { dist = { 1.3, 2.0 }, size = { 5, 9 }, radius = 70, gravity = 700, hold = 0.25 }, now)
				for i, x in { 0.36, 0.56, 0.74 } do
					p.Fx:Drip(p.W * x, p.H * (0.9 - i * 0.02), ink, { delay = 0.12 + (i - 1) * 0.07, len = 9 + 4 * (i - 1) }, now)
				end
			end
		end
		-- S1: slides out from under the clock and splats on (Splat preset at 1/2.4 speed)
		local pi = it - POINTS_AT
		local scale, rot, alpha = Goo.land(pi, Goo.Presets.Splat, 2.4, p.Side)
		local slide = if pi <= 0 then 120 else 120 * (1 - outCubic(u01(pi, 0.35)))
		-- S2: the jelly squash; S3/S4: the leader swells and breathes, a tie puts both back
		local st = now - p.At
		local jx, jy = Goo.jelly(st)
		local target = if lead == index then 1 else 0
		p.Lead += (target - p.Lead) * (1 - math.exp(-(frame.Dt or 1 / 60) / 0.25))
		local breathe = p.Lead * 0.02 * math.sin(2 * math.pi * now / 2.4)
		local sx = scale * (1 + 0.06 * p.Lead + breathe) * jx
		local sy = scale * (1 + 0.06 * p.Lead - breathe) * jy
		pose(p.Home, -p.Side * slide, 0, sx, sy, rot, DESIGN_W, DESIGN_H)
		-- the flash: the splat lightens for 0.18 s
		if p.Splat ~= nil then
			local flash = if st > 0 and st < 0.18 then 0.7 * (1 - st / 0.18) else 0
			local base = ink
			local color = base:Lerp(WHITE, flash * 0.6)
			if (p.Splat :: ImageLabel).ImageColor3 ~= color then
				(p.Splat :: ImageLabel).ImageColor3 = color
			end
			local a = 1 - alpha
			if math.abs((p.Splat :: ImageLabel).ImageTransparency - a) > 1e-3 then
				(p.Splat :: ImageLabel).ImageTransparency = a
			end
		end
		if p.Gloss ~= nil then
			local a = 1 - alpha
			if math.abs((p.Gloss :: ImageLabel).ImageTransparency - a) > 1e-3 then
				(p.Gloss :: ImageLabel).ImageTransparency = a
			end
		end
		-- the droplets around the splat: its ink, fading with it (their white glosses fade only)
		for _, drop in p.Drops do
			if drop.ImageColor3 ~= ink then
				drop.ImageColor3 = ink
			end
			local a = 1 - alpha
			if math.abs(drop.ImageTransparency - a) > 1e-3 then
				drop.ImageTransparency = a
			end
			local gloss = drop:FindFirstChild("Gloss")
			if gloss ~= nil and gloss:IsA("ImageLabel") and math.abs(gloss.ImageTransparency - a) > 1e-3 then
				gloss.ImageTransparency = a
			end
		end
		-- "Points" stamps in
		local lt = pi - 0.3
		if p.Label ~= nil then
			setTextAlpha(p.Label, u01(lt, 0.1))
			local ls = if lt <= 0 then 1.5 else lerp(1.5, 1, outCubic(u01(lt, 0.18)))
			pose(p.LabelHome, 0, 0, ls, ls, 0, 1, 1)
		end
		-- the number: counts up on the intro, rolls on a change, punches x1.38 with a wobble
		local nt = pi - 0.4
		local shown = if nt < 0.5 then math.floor(score * outCubic(u01(nt, 0.5)) + 0.5) else score
		setText(p.Score, tostring(shown))
		setText(p.Old, tostring(p.Prev))
		local roll = st > 0 and st < 0.18
		local ru = u01(st, 0.18)
		local punch = Goo.bump(st - 0.15, 0.36, 1.38)
		local wob = if st > 0.15 and st < 0.7 then 4 * math.sin(2 * math.pi * (st - 0.15) / 0.18) * (1 - (st - 0.15) / 0.55) else 0
		local h = p.H
		pose(p.ScoreHome, 0, if roll then 30 * (1 - outCubic(ru)) else 0, punch, punch, wob, 1, h)
		setTextAlpha(p.Score, (if roll then ru else 1) * (if nt > 0 then 1 else 0))
		if p.Old ~= nil then
			setVisible(p.Old, roll)
			pose(p.OldHome, 0, if roll then -30 * outCubic(ru) else 0, 1, 1, 0, 1, h)
			setTextAlpha(p.Old, if roll then 1 - ru else 0)
		end
		p.Fx:Step(now)
	end
	self._inspect.Scores = scores
	self._inspect.Lead = lead
end

-- K1-K6
local function stepTag(self: any, frame: any, now: number, it: number, entry: any, mapOpen: boolean)
	local tag = self._tag :: GuiObject?
	if tag == nil then
		return
	end
	local kills = if entry ~= nil then math.floor(tonumber(entry.Kills) or 0) else 0
	local streak = 0
	if entry ~= nil then
		streak = math.floor(tonumber(entry.Streak) or 0)
		local feats = self._ctx.Feats
		if (entry.Streak == nil) and feats ~= nil and type(feats.Streak) == "function" then
			local ok, value = pcall(feats.Streak, feats, entry.Id)
			streak = if ok and type(value) == "number" then value else 0
		end
	end
	if self._tagKills < 0 then
		self._tagKills, self._tagKillsPrev = kills, kills
		self._tagStreak, self._tagStreakPrev = streak, streak
	end
	if kills ~= self._tagKills then
		self._tagKillsPrev = self._tagKills
		self._tagKills = kills
		if kills > self._tagKillsPrev then
			self._tagKillAt = now
		end
	end
	if streak ~= self._tagStreak then
		if streak < self._tagStreak then
			-- K4: splatted (the streak ends)
			if self._tagStreak > 0 then
				self._tagLostAt = now
				self._tagLostFrom = self._tagStreak
			end
		else
			self._tagStreakAt = now
			if streak > 0 and streak % 5 == 0 then
				self._tagMileAt = now -- K3
			end
		end
		self._tagStreakPrev = self._tagStreak
		self._tagStreak = streak
	end
	-- K1: slides in from the right edge (300 px, outBack 0.4 s); the icon spins in
	local ti = it - TAG_AT
	local dx = if ti <= 0 then 300 else 300 * (1 - outBack(u01(ti, 0.4), 1.2))
	setVisible(tag, ti > 0 and not mapOpen)
	pose(self._tagHome, dx, 0, 1, 1, 0, DESIGN_W, DESIGN_H)
	-- K2: the icon kicks a quarter turn and pops on each splat
	local kt = now - self._tagKillAt
	local kick = if kt > 0 and kt < 0.4 then 90 * outBack(u01(kt, 0.35), 2) else 0
	local spin = -180 * (1 - outCubic(u01(ti, 0.45)))
	local ip = Goo.bump(kt, 0.3, 1.2)
	pose(self._tagIconHome, 0, 0, ip, ip, spin + kick, 1, 1)
	-- the kills: count up on the intro, roll + punch on each splat
	local introCount = if ti < 0.6 then math.floor(kills * outCubic(u01(ti - 0.15, 0.45)) + 0.5) else kills
	local roll = kt > 0 and kt < 0.2
	local ru = u01(kt, 0.2)
	local hostH = tonumber(tag:GetAttribute("DesignH")) or 70
	setText(self._kills, tostring(introCount))
	setText(self._killsOld, tostring(self._tagKillsPrev))
	local punch = Goo.bump(kt - 0.15, 0.3, 1.3)
	pose(self._killsHome, 0, if roll then 30 * (1 - outCubic(ru)) else 0, punch, punch, 0, 1, hostH)
	setTextAlpha(self._kills, if roll then ru else 1)
	setVisible(self._killsOld, roll)
	if roll then
		pose(self._killsOldHome, 0, -30 * outCubic(ru), 1, 1, 0, 1, hostH)
		setTextAlpha(self._killsOld, 1 - ru)
	end
	-- the streak line: rolls + pops; a milestone flashes white -> gold; a splat sinks it away (no drips)
	local sT = now - self._tagStreakAt
	local sroll = sT > 0 and sT < 0.2
	local sr = u01(sT, 0.2)
	local lt = now - self._tagLostAt
	local lost = lt >= 0 and lt < 0.55
	local mt = now - self._tagMileAt
	local mile = mt >= 0 and mt < 0.6
	setText(self._streak, (if lost then tostring(self._tagLostFrom) else tostring(self._tagStreak)) .. " Streak")
	setText(self._streakOld, tostring(self._tagStreakPrev) .. " Streak")
	local dim = if self._tagStreak == 0 and not lost then 0.5 else 1
	local color = if mile then WHITE:Lerp(Color3.fromRGB(255, 179, 26), u01(mt, 0.5)) else Goo.Gold
	setColor(self._streak, color)
	local sAlpha = if lost then 1 - u01(lt - 0.15, 0.35) else (if sroll then sr else 1) * dim
	setTextAlpha(self._streak, sAlpha)
	local sDy = if lost then 8 * outCubic(u01(lt, 0.5)) elseif sroll then 22 * (1 - outCubic(sr)) else 0
	local sPop = Goo.bump(sT - 0.12, 0.28, 1.25) * (if mile then Goo.bump(mt, 0.4, 1.35) else 1)
	pose(self._streakHome, 0, sDy, sPop, sPop, 0, 1, hostH)
	setVisible(self._streakOld, sroll and not lost)
	if sroll and not lost then
		pose(self._streakOldHome, 0, -22 * outCubic(sr), 1, 1, 0, 1, hostH)
		setTextAlpha(self._streakOld, 1 - sr)
	end
	-- K3: a shine crosses the panel and two sparkles twinkle (no drips or droplets, user 10-21)
	local shine = self._shine :: ImageLabel?
	if shine ~= nil then
		local u = if mile then mt / 0.45 else -1
		local gradient = shine:FindFirstChildOfClass("UIGradient")
		if u > 0 and u < 1 then
			shine.ImageTransparency = 1 - 0.45 * math.sin(math.pi * u)
			if gradient ~= nil then
				gradient.Offset = Vector2.new(lerp(-1, 1, u), 0)
			end
		elseif shine.ImageTransparency < 1 then
			shine.ImageTransparency = 1
		end
	end
	local fx = self._tagFx
	if fx ~= nil then
		if mile and mt < (frame.Dt or 1 / 60) + 1e-3 then
			local w = tonumber(tag:GetAttribute("DesignW")) or 216
			fx:Sparkle(w * 0.72, hostH * 0.25, {}, now)
			fx:Sparkle(w * 0.3, hostH * 0.75, { delay = 0.1, size = 10 }, now)
		end
		fx:Step(now)
	end
	self._inspect.Kills = kills
	self._inspect.Streak = self._tagStreak
end

function Final.Step(self: any, frame: any, info: any, entry: any)
	local now = frame.Now
	self._now = now
	self._device = frame.Device
	local mapOpen = info ~= nil and info.MapOpen == true
	local it = since(self, "Timer", now)
	if it == math.huge then
		it = 99
	end
	for _, stage in {
		{ "clock", function() stepClock(self, frame, now, it) end },
		{ "points", function() stepPoints(self, frame, now, it, mapOpen) end },
		{ "tag", function() stepTag(self, frame, now, it, entry, mapOpen) end },
	} :: { any } do
		local ok, err = pcall(stage[2])
		if not ok then
			warn("[GameplayHUDNew.Final] " .. stage[1] .. ": " .. tostring(err))
		end
	end
	each(self, "Step", frame, info, entry)
end

function Final.Reset(self: any)
	self._clockText = ""
	self._clockPrev = ""
	self._sec = nil
	self._wasOvertime = false
	for _, p in self._points :: { PointsSide } do
		p.Shown = -1
		p.Lead = 0
		p.At = -math.huge
		p.Fx:Clear()
	end
	self._tagKills = -1
	self._tagStreak = -1
	self._tagKillAt, self._tagStreakAt, self._tagMileAt, self._tagLostAt = -math.huge, -math.huge, -math.huge, -math.huge
	if self._tagFx ~= nil then
		self._tagFx:Clear()
	end
	each(self, "Reset")
end

function Final.Inspect(self: any): { [string]: any }
	local out = table.clone(self._inspect)
	out.Design = "Final"
	out.ClockRoll = self._clockRoll ~= false -- (2026-11-18, FinalV5 D2)
	out.Children = {}
	for _, c in self._children do
		local fn = c.Binder.Inspect
		local ok, value = true, nil
		if type(fn) == "function" then
			ok, value = pcall(fn, c.Binder)
		end
		out.Children[c.Name] = if ok then (value or true) else ("error: " .. tostring(value))
	end
	out.Parts = {
		Timer = self._timer ~= nil,
		Points = #self._points,
		TagCounter = self._tag ~= nil,
	}
	return out
end

function Final.Destroy(self: any)
	each(self, "Destroy")
	for _, p in self._points :: { PointsSide } do
		p.Fx:Destroy()
	end
	if self._tagFx ~= nil then
		self._tagFx:Destroy()
	end
	table.clear(self._children)
end

return Final
