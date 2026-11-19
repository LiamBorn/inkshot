--!strict
-- GamemodesMotion: the Gamemode Selector's motion as data, plus a Step-driven value clock.
-- Every number is PLAN §5 / §5a / §5b of reference/gamemode_selector (the values the approved preview videos show;
-- preview/gamemode.js draws them). No TweenService: the binder steps one clock from its Step(dt), so specs and
-- frozen captures are deterministic.
-- Eases: "Back" = the videos' Back Out (overshoot 1.2, the preview kit's); "RobloxBack" = Roblox's Back (1.70158),
-- used only by the white-outline Selected pop (the user's Inventory numbers, 11-11).
-- Times are seconds. Delays are from the moment named in the table (the reveal of the SPAWN wipe for Open).
-- Owner: Gamemode Selector build, lead ("Gamemode Selector plan with animations"), 2026-11-13.

local Motion = {}

export type Spec = { T: number, S: string?, D: string?, Delay: number? }

-- ---------------------------------------------------------------- the numbers (PLAN §5)

Motion.T = {
	-- M1 open, all from the wipe's reveal (the gui is up under the ink at cover)
	Open = {
		Glow = { T = 0.30, S = "Quad", D = "Out", Delay = 0 }, -- E2: backdrop glow transparency 1 -> 0
		SplatFade = { T = 0.09, S = "Linear", D = "In", Delay = 0 }, -- E1: each corner splat fades in ...
		SplatPop = { T = 0.30, S = "Back", D = "Out", Delay = 0, From = 0.82, Stagger = 0.07 }, -- ... and grows 0.82 -> 1
		LabelFade = { T = 0.15, S = "Quad", D = "Out", Delay = 0 }, -- header label transparency 1 -> 0
		LabelDrop = { T = 0.18, S = "Cubic", D = "Out", Delay = 0, From = -10 }, -- header label Y -10 -> 0 (design px)
		StarPop = { T = 0.26, S = "Back", D = "Out", Delay = 0.04, From = 0 }, -- stars UIScale 0 -> 1
		StarSpin = { T = 0.26, S = "Cubic", D = "Out", Delay = 0.04, From = -120 }, -- stars Rotation -120 -> 0
		Lines = { T = 0.28, S = "Cubic", D = "Out", Delay = 0.06, From = 0 }, -- header lines draw outwards (Size X 0 -> full)
		-- cards: card j (0 = Capture the Flag) starts at CardDelay + j * CardStagger; the parts below are from that start
		CardDelay = 0.10,
		CardStagger = 0.06,
		CardFade = { T = 0.16, S = "Quad", D = "Out" }, -- card transparency 1 -> 0
		CardRise = { T = 0.26, S = "Cubic", D = "Out", From = 40 }, -- Y +40 -> 0 (design px)
		CardScale = { T = 0.26, S = "Cubic", D = "Out", From = 0.94 }, -- UIScale 0.94 -> 1
		Rays = { T = 0.42, S = "Cubic", D = "Out", From = -15 }, -- Rotation -15 -> 0
		LongGun = { T = 0.30, S = "Cubic", D = "Out", Delay = 0.04, From = -34 }, -- CTF: X -34 -> 0
		Pistol = { T = 0.26, S = "Cubic", D = "Out", Delay = 0.08, From = 14 }, -- CTF: Y +14 -> 0
		Pistol2 = { T = 0.26, S = "Cubic", D = "Out", Delay = 0.10, From = 14 }, -- CTF: Y +14 -> 0
		ArtSplats = { T = 0.26, S = "Back", D = "Out", Delay = 0.04, Stagger = 0.03, From = 0.5 }, -- TDM / FFA splats UIScale 0.5 -> 1
		Players = { T = 0.22, S = "Cubic", D = "Out", Delay = 0.08, Stagger = 0.04, From = 22 }, -- players Y +22 -> 0
		TitleFade = { T = 0.12, S = "Quad", D = "Out", Delay = 0.12 }, -- title transparency 1 -> 0
		TitleStamp = { T = 0.18, S = "Quad", D = "Out", Delay = 0.12, From = 1.18 }, -- title UIScale 1.18 -> 1
		Subtitle = { T = 0.15, S = "Quad", D = "Out", Delay = 0.17 }, -- subtitle transparency 1 -> 0
		Chip = { T = 0.20, S = "Back", D = "Out", Delay = 0.20, From = 0 }, -- ARCADE (or SEARCHING on the searched card) UIScale 0 -> 1
		-- party squares: square j starts at SquareDelay + j * SquareStagger
		SquareDelay = 0.34,
		SquareStagger = 0.05,
		SquareFade = { T = 0.15, S = "Quad", D = "Out" },
		SquareRise = { T = 0.22, S = "Cubic", D = "Out", From = 24 }, -- Y +24 -> 0
		CloseXFade = { T = 0.15, S = "Quad", D = "Out", Delay = 0.30 },
		CloseXSlide = { T = 0.20, S = "Cubic", D = "Out", Delay = 0.30, From = 30 }, -- X +30 -> 0 (px)
		-- E4: one shine across each card once everything has landed
		ShineDelay = 0.56,
		ShineStagger = 0.08,
		Shine = { T = 0.48, S = "Quad", D = "Out", From = -170, ToPastRight = 60 }, -- band X from -170 to card width + 60 (card px)
		FocusAfter = 0.45, -- a pad's first focus lands this long after the reveal
		Total = 0.62, -- the whole open after the reveal (for Inspect / specs)
	},

	-- M2 / M9 / §5b: hover or pad focus = the white-outline Selected look (HoverStyle "Outline", D23)
	Hover = {
		SelectedFrom = 0.85, -- the look's UIScale at rest
		SelectedPop = { T = 0.22, S = "RobloxBack", D = "Out" }, -- UIScale 0.85 -> 1
		SelectedFade = { T = 0.08, S = "Quad", D = "Out" }, -- the look's transparency 1 -> 0
		BodyFade = { T = 0.08, S = "Quad", D = "Out", Delay = 0.04 }, -- the flat card (Body) GroupTransparency 0 -> 1
		Grow = { T = 0.10, S = "Quad", D = "Out", To = 1.04 }, -- the card's UIScale x1.04
		RingAside = { T = 0.08, S = "Linear", D = "In" }, -- SearchGlow transparency -> 1 while the look shows
	},
	Leave = {
		SelectedFade = { T = 0.10, S = "Quad", D = "Out" }, -- the look's transparency -> 1
		SelectedShrink = { T = 0.10, S = "Quad", D = "In", To = 0.95 }, -- while it shrinks to 0.95
		BodyBack = { T = 0.08, S = "Quad", D = "Out" }, -- the flat card back
		Grow = { T = 0.10, S = "Quad", D = "Out", To = 1 },
		RingBack = { T = 0.12, S = "Quad", D = "Out", Delay = 0.06 }, -- SearchGlow back (searched card)
	},

	-- HoverStyle "Lift" (the first round's hover, kept as a rollback; archived in videos/v1_lift_hover)
	Lift = {
		Rise = { T = 0.14, S = "Quad", D = "Out", To = -8 }, -- Y -8 design px
		Grow = { T = 0.14, S = "Quad", D = "Out", To = 1.035 },
		Shadow = { T = 0.14, S = "Quad", D = "Out" }, -- 0 -> 1: shadow 6 -> 15 px lower, blur 10 -> 24, 45 % -> 57 %
		Shine = { T = 0.48, S = "Quad", D = "Out" }, -- E3, as Open.Shine
		RaysDegPerSec = 10, -- E5 while hovered
		RaysSettle = { T = 0.40, S = "Quad", D = "Out", By = 4 },
		LongGun = { T = 0.22, S = "Back", D = "Out", X = 10, Rotation = -2.5 }, -- D8 (leave: Quad Out)
		Pistols = { T = 0.22, S = "Back", D = "Out", Rotation = 7, Y = -4 }, -- Pistol +7, Pistol2 -7
		ArtSplats = { T = 0.24, S = "Back", D = "Out", Stagger = 0.03, Scale = 1.07, ScaleFFA = 1.12, RotationFFA = 10 },
		PlayersHop = { Up = { T = 0.11, S = "Quad", D = "Out", Y = -9 }, Down = { T = 0.15, S = "Quad", D = "In" }, Stagger = 0.04 },
	},

	-- M3 press (mouse down, touch down, pad A, Enter): UIScale x0.96 -> x1.05 -> x1
	Press = {
		Steps = {
			{ To = 0.96, T = 0.06, S = "Quad", D = "Out", Delay = 0 },
			{ To = 1.05, T = 0.10, S = "Quad", D = "Out", Delay = 0.06 },
			{ To = 1.00, T = 0.10, S = "Quad", D = "Out", Delay = 0.16 },
		},
		PickAfter = 0.12, -- M4: the search starts (actions.Queue / Cancel) this long after the press
	},

	-- E6: the click splat at the card's LEFT end, in its own colour, behind the cards (the user's 11-04 rule)
	Ink = {
		SizeOfHeight = 1.45, -- splat size = 1.45 x the card height
		InOfHeight = 0.10, -- centre 10 % of the height in from the card's left edge, at mid-height
		FadeIn = { T = 0.05, S = "Linear", D = "In" },
		Land = { T = 0.12, S = "Back", D = "Out", From = 0.35 }, -- UIScale 0.35 -> 1
		Hold = 0.35,
		Dry = { T = 0.42, S = "Quad", D = "In", To = 0.9 }, -- fades out while it shrinks to 0.9 (after Land + Hold)
		CloseOut = { T = 0.16, S = "Quad", D = "In" }, -- a close takes a splat away
		SquareSizeOfSize = 1.5, -- the squares' centred splat (#262626)
		SquareColor = Color3.fromRGB(38, 38, 38),
	},

	-- M6 the search on the card (D13)
	Search = {
		ChipOut = { T = 0.12, S = "Quad", D = "In" }, -- ARCADE (or SEARCHING) UIScale -> 0 ...
		ChipOutFade = { T = 0.12, S = "Linear", D = "In" }, -- ... and transparency -> 1
		ChipInFade = { T = 0.08, S = "Linear", D = "In", Delay = 0.12 }, -- the new chip appears ...
		ChipIn = { T = 0.20, S = "Back", D = "Out", Delay = 0.12, From = 0 }, -- ... popping 0 -> 1 (it grows from the right corner)
		RingIn = { T = 0.16, S = "Quad", D = "Out", Delay = 0.12 }, -- E9 the lime ring transparency 1 -> 0
		RingOut = { T = 0.12, S = "Linear", D = "In" },
		ClockTick = 0.25, -- the m:ss clock refresh (server time from the search start)
	},
	Found = {
		ChipIn = { T = 0.22, S = "Back", D = "Out", Delay = 0.12, From = 0 }, -- MATCH FOUND! pops (SEARCHING leaves as Search.ChipOut)
		BumpUp = { T = 0.10, S = "Quad", D = "Out", Delay = 0.12, To = 1.06 }, -- the card bumps 1.06 -> 1
		BumpDown = { T = 0.16, S = "Quad", D = "Out", Delay = 0.22, To = 1 },
		CloseAfter = 1.2, -- G5 (the controller's FoundHold closes the screen)
	},

	-- M7 close (Backspace / pad B / the touch X / a mouse click on the empty backdrop / 1.2 s after Match found)
	Close = {
		-- no search: the cards drop away right to left
		CardDrop = { T = 0.14, S = "Quad", D = "In", To = 24, Stagger = 0.03 }, -- Y -> +24 and transparency -> 1, same timing
		Header = { T = 0.14, S = "Quad", D = "In", Delay = 0.04 },
		Squares = { T = 0.14, S = "Quad", D = "In", Delay = 0.04 },
		CloseX = { T = 0.12, S = "Linear", D = "In", Delay = 0.04 },
		Inks = { T = 0.16, S = "Quad", D = "In", Delay = 0.04 },
		Backdrop = { T = 0.18, S = "Quad", D = "In", Delay = 0.10 },
		LobbyBackAt = 0.18, -- the lobby HUD comes back
		Total = 0.32,
		-- with a search running or found (E7): the searched card flies into the Matching Bar's card
		Fly = { T = 0.30, S = "Cubic", D = "In" }, -- position + UIScale to the bar card's rect
		FlyFade = { T = 0.08, S = "Linear", D = "In", Delay = 0.25 }, -- GroupTransparency -> 1 over its last 0.08 s (ends 0.33)
		FlyRingOut = { T = 0.12, S = "Linear", D = "In" },
		OthersDrop = { T = 0.16, S = "Quad", D = "In", To = 30, Stagger = 0.03 }, -- the other cards (left to right)
		BarLandAt = 0.04, -- the Matching Bar lands this long after the close starts (not the usual 0.17 s after a menu)
		BarFoundAt = 0.06,
		FlyLobbyBackAt = 0.12,
		FlyTotal = 0.42,
	},
	-- M8 the touch X press, then M7
	CloseXPress = {
		Steps = {
			{ To = 0.90, T = 0.06, S = "Quad", D = "Out", Delay = 0 },
			{ To = 1.00, T = 0.12, S = "Quad", D = "Out", Delay = 0.06 },
		},
	},

	-- M5 / E8 the party squares
	Squares = {
		-- hover / focus: the square's Selected look pops exactly like a card's (Hover / Leave above); the square grows 4 %
		Grow = { T = 0.10, S = "Quad", D = "Out", To = 1.04 },
		PlusTurn = { T = 0.20, S = "Back", D = "Out", To = 90 }, -- E8 "+" Rotation 0 -> 90 on hover
		PlusBack = { T = 0.20, S = "Quad", D = "Out", To = 0 },
		Press = {
			{ To = 0.92, T = 0.06, S = "Quad", D = "Out", Delay = 0 },
			{ To = 1.05, T = 0.10, S = "Quad", D = "Out", Delay = 0.06 },
			{ To = 1.00, T = 0.10, S = "Quad", D = "Out", Delay = 0.16 },
		},
	},
	-- M10 a party member joins / leaves
	Party = {
		HeadPop = { T = 0.28, S = "Back", D = "Out", From = 0 }, -- the new square UIScale 0 -> 1
		Recentre = { T = 0.20, S = "Cubic", D = "Out" }, -- the row glides to stay centred
		PlusHide = { T = 0.16, S = "Cubic", D = "In" }, -- "+" UIScale -> 0 and transparency -> 1 at 4 / 4
		CrownIn = { T = 0.25, S = "Back", D = "Out" },
		CrownInFade = { T = 0.08, S = "Linear", D = "In" },
		CrownOut = { T = 0.15, S = "Quad", D = "In" },
		CrownOutFade = { T = 0.12, S = "Linear", D = "In" },
	},
	-- M11 a party member (not the leader) presses a card
	LeaderBubble = { Text = "Your party leader starts the match", In = 0.18, Hold = 1.9, Out = 0.15 },
}

-- ---------------------------------------------------------------- easing

local function inCurve(style: string, x: number): number
	if style == "Linear" then
		return x
	elseif style == "Quad" then
		return x * x
	elseif style == "Cubic" then
		return x * x * x
	elseif style == "Sine" then
		return 1 - math.cos(x * math.pi / 2)
	elseif style == "Back" then
		local s = 1.2
		return x * x * ((s + 1) * x - s)
	elseif style == "RobloxBack" then
		local s = 1.70158
		return x * x * ((s + 1) * x - s)
	end
	return x * x
end

-- ease(style, dir, u): style "Linear" | "Quad" | "Cubic" | "Sine" | "Back" | "RobloxBack"; dir "In" | "Out" | "InOut"
function Motion.ease(style: string?, dir: string?, u: number): number
	local x = math.clamp(u, 0, 1)
	local st = style or "Quad"
	local d = dir or "Out"
	if d == "In" then
		return inCurve(st, x)
	elseif d == "InOut" then
		if x < 0.5 then
			return inCurve(st, 2 * x) / 2
		end
		return 1 - inCurve(st, 2 * (1 - x)) / 2
	end
	return 1 - inCurve(st, 1 - x)
end

-- TweenInfo for a spec (only if a TweenService tween is ever simpler; Roblox's Back overshoots more than "Back" here)
function Motion.info(spec: Spec, extraDelay: number?): TweenInfo
	local style = spec.S or "Quad"
	local enumStyle = Enum.EasingStyle.Quad
	if style == "Linear" then
		enumStyle = Enum.EasingStyle.Linear
	elseif style == "Cubic" then
		enumStyle = Enum.EasingStyle.Cubic
	elseif style == "Sine" then
		enumStyle = Enum.EasingStyle.Sine
	elseif style == "Back" or style == "RobloxBack" then
		enumStyle = Enum.EasingStyle.Back
	end
	local dir = spec.D or "Out"
	local enumDir = if dir == "In" then Enum.EasingDirection.In elseif dir == "InOut" then Enum.EasingDirection.InOut else Enum.EasingDirection.Out
	return TweenInfo.new(spec.T, enumStyle, enumDir, 0, false, (spec.Delay or 0) + (extraDelay or 0))
end

-- ---------------------------------------------------------------- the clock and its values
-- local clock = Motion.clock()
-- local a = clock:val(1)              -- a value; read a.v after clock:step(dt)
-- a:to(0, Motion.T.Hover.BodyFade)     -- spec.Delay (+ an extra delay) from now
-- a:tween(1.05, 0.10, "Quad", "Out", 0.06)
-- clock:after(0.12, function() ... end)
-- clock:step(dt)                       -- from the binder's Step
-- Semantics (= the preview kit's): a :to with no delay replaces every queued move; a delayed :to keeps the moves that
-- start before it and queues after them; a move starts from wherever the value is when it starts.

type Segment = { t0: number, d: number, b: number, style: string, dir: string, a: number? }

export type Val = {
	v: number,
	_x: number,
	_segs: { Segment },
	_clock: any,
	set: (Val, number) -> Val,
	to: (Val, number, Spec, number?) -> Val,
	tween: (Val, number, number, string?, string?, number?) -> Val,
	target: (Val) -> number,
	busy: (Val) -> boolean,
	step: (Val, number) -> (),
}

export type Clock = {
	now: number,
	_vals: { [Val]: boolean },
	_timers: { { at: number, fn: () -> (), id: number, n: number } },
	_nextId: number,
	val: (Clock, number?) -> Val,
	after: (Clock, number, () -> ()) -> number,
	cancel: (Clock, number) -> (),
	step: (Clock, number) -> (),
	clear: (Clock) -> (),
	busy: (Clock) -> boolean,
}

local ValMethods = {}
ValMethods.__index = ValMethods

function ValMethods.set(self: Val, x: number): Val
	self._x = x
	self.v = x
	table.clear(self._segs)
	self._clock._vals[self] = nil
	return self
end

local function queue(self: Val, target: number, t: number, style: string, dir: string, delay: number): Val
	local clock = self._clock
	local t0 = clock.now + delay
	if delay <= 0 then
		table.clear(self._segs)
	else
		local keep = {}
		for _, s in ipairs(self._segs) do
			if s.t0 < t0 then
				table.insert(keep, s)
			end
		end
		self._segs = keep
	end
	table.insert(self._segs, { t0 = t0, d = t, b = target, style = style, dir = dir, a = nil })
	clock._vals[self] = true
	return self
end

function ValMethods.to(self: Val, target: number, spec: Spec, extraDelay: number?): Val
	return queue(self, target, spec.T, spec.S or "Quad", spec.D or "Out", (spec.Delay or 0) + (extraDelay or 0))
end

function ValMethods.tween(self: Val, target: number, t: number, style: string?, dir: string?, delay: number?): Val
	return queue(self, target, t, style or "Quad", dir or "Out", delay or 0)
end

function ValMethods.target(self: Val): number
	local n = #self._segs
	if n > 0 then
		return self._segs[n].b
	end
	return self._x
end

function ValMethods.busy(self: Val): boolean
	return #self._segs > 0
end

-- steps this value's clock (meant for Motion.val's standalone values; values made by clock:val step with their clock)
function ValMethods.step(self: Val, dt: number)
	self._clock:step(dt)
end

local function stepVal(self: Val, now: number)
	local segs = self._segs
	while #segs > 0 do
		local s = segs[1]
		if now < s.t0 then
			break
		end
		if s.a == nil then
			s.a = self._x
		end
		local p = if s.d <= 0 then 1 else math.min(1, (now - s.t0) / s.d)
		local a = s.a :: number
		self._x = a + (s.b - a) * Motion.ease(s.style, s.dir, p)
		local nxt = segs[2]
		if p >= 1 or (nxt ~= nil and now >= nxt.t0) then
			table.remove(segs, 1)
			continue
		end
		break
	end
	self.v = self._x
end

local ClockMethods = {}
ClockMethods.__index = ClockMethods

function ClockMethods.val(self: Clock, v0: number?): Val
	local x = v0 or 0
	local v = setmetatable({ v = x, _x = x, _segs = {}, _clock = self }, ValMethods)
	return (v :: any) :: Val
end

function ClockMethods.after(self: Clock, delay: number, fn: () -> ()): number
	self._nextId += 1
	table.insert(self._timers, { at = self.now + math.max(0, delay), fn = fn, id = self._nextId, n = self._nextId })
	return self._nextId
end

function ClockMethods.cancel(self: Clock, id: number)
	for i = #self._timers, 1, -1 do
		if self._timers[i].id == id then
			table.remove(self._timers, i)
		end
	end
end

function ClockMethods.step(self: Clock, dt: number)
	self.now += math.max(0, dt)
	local now = self.now
	-- timers first, in time order (a timer may start new moves that this same step already advances)
	while true do
		local best: number? = nil
		for i, tm in ipairs(self._timers) do
			if tm.at <= now then
				local cur = if best then self._timers[best] else nil
				if cur == nil or tm.at < cur.at or (tm.at == cur.at and tm.n < cur.n) then
					best = i
				end
			end
		end
		if best == nil then
			break
		end
		local tm = table.remove(self._timers, best :: number)
		if tm then
			local ok, err = pcall(tm.fn)
			if not ok then
				warn("[GamemodesMotion] timer failed: " .. tostring(err))
			end
		end
	end
	for v in pairs(self._vals) do
		stepVal(v, now)
		if #v._segs == 0 then
			self._vals[v] = nil
		end
	end
end

function ClockMethods.clear(self: Clock)
	table.clear(self._timers)
	for v in pairs(self._vals) do
		table.clear(v._segs)
	end
	table.clear(self._vals)
end

function ClockMethods.busy(self: Clock): boolean
	return next(self._vals) ~= nil or #self._timers > 0
end

function Motion.clock(): Clock
	local c = setmetatable({ now = 0, _vals = {}, _timers = {}, _nextId = 0 }, ClockMethods)
	return (c :: any) :: Clock
end

-- a standalone value on its own clock: step it with v:step(dt) (prefer one clock:val per screen)
function Motion.val(v0: number?): Val
	return Motion.clock():val(v0)
end

-- Roblox's Back Out at s = 1.70158 (the Selected pop), exposed for specs
function Motion.robloxBackOut(u: number): number
	return Motion.ease("RobloxBack", "Out", u)
end

return table.freeze(Motion)
