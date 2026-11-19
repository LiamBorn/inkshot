--!strict
--[[
	UpdateListController.UpdateListMotion — every time, easing, distance and pure paging rule of the Update List screen
	(2026-11-11, Update List build, session ul-screen; reference/update_list/PLAN.md §5 M1-M14, §5a I1-I5, §5b E1-E10,
	build/CONTRACT.md §5). The numbers are the preview engine's (reference/update_list/preview/updatelist.js), which the
	user approved in the plan's videos; the easing names are Roblox's. Read by UpdateListScreen (the binder) and its spec.

	Data: UpdateListMotion.T.<Moment>.<Part> = Spec { Time, Style, Dir, Delay?, Stagger?, From?, To? } (seconds,
	Enum.EasingStyle / Enum.EasingDirection names). Delays count from the moment's start (M1: the open wipe's reveal +
	T.Open.Start). Distances are design px of the layout's board (UpdateListLayout: 1920 x 1080 on PC / TV, the touch
	boards' own units on a tablet / phone), multiplied by the card scale k where the preview does.
	Pure helpers (no instances, no services, no connections; a spec can drive them with any clock):
	  UpdateListMotion.ease(style, dir, x) -> number       Roblox's curves (Back: overshoot 1.70158, as Roblox)
	  UpdateListMotion.Val.new(v) -> Val                   a value tweened on a clock the caller owns (the preview's K.val):
	      :set(v)  :to(now, target, time, style?, dir?, delay?)  :spec(now, target, spec, extraDelay?)
	      :step(now) -> number   :goal() -> number (where it will rest)   :busy() -> boolean
	      A tween without a delay replaces the queued ones and starts from where the value is (a retarget: no jump, no
	      queue); a delayed one queues after the tweens that start before it.
	  UpdateListMotion.relPage(p, pos, n, wrap) -> number  where page p sits, in pages from the position shown; with the
	                                                       wrap (D11) and 2+ pages never more than n / 2 away
	  UpdateListMotion.edge(cx, c0, cN, zw) -> number      a card's edge fade (E5): 1 between the first and last slot
	                                                       centres, 0 once its centre is zw outside them
	  UpdateListMotion.swipeTarget(base, drag, flick, n, wrap) -> number   the page a released swipe settles on (M5)
	  UpdateListMotion.wheelOk(lastAt, now) -> boolean     the wheel's one-page-per-notch gate (M4)
	  UpdateListMotion.countText(page, pages) -> string    "p/n"
	  UpdateListMotion.pageCount(cards, perPage) -> number at least 1
	  UpdateListMotion.place(index, perPage) -> (page, slot)   0-based page and slot of the index-th card (1-based)
	Nothing here runs by itself.
]]

export type Spec = {
	Time: number,
	Style: string,
	Dir: string,
	Delay: number?,
	Stagger: number?,
	From: number?,
	To: number?,
	[string]: any,
}

local function s(time: number, style: string, dir: string, extra: { [string]: any }?): Spec
	local spec: { [string]: any } = { Time = time, Style = style, Dir = dir }
	if extra ~= nil then
		for k, v in extra do
			spec[k] = v
		end
	end
	return table.freeze(spec) :: any
end

local UpdateListMotion = {}

UpdateListMotion.T = {
	-- M1 open: at the SPAWN wipe's reveal + Start (the preview's revealAt + 0.05); ≈ 0.55 s in all
	Open = table.freeze({
		Start = 0.05,
		TitleRise = s(0.15, "Cubic", "Out", { From = -14 }), -- px on Y
		TitleFade = s(0.15, "Quad", "Out"),
		CardRise = s(0.18, "Cubic", "Out", { Delay = 0.10, Stagger = 0.05, From = -14 }), -- left to right
		CardFade = s(0.15, "Quad", "Out", { Delay = 0.10, Stagger = 0.05 }),
		ArtPop = s(0.22, "Back", "Out", { Delay = 0.06, From = 0.9 }), -- after its card: from its bottom centre (E4)
		TagFade = s(0.12, "Quad", "Out", { Delay = 0.12 }), -- after its card
		PagerRise = s(0.15, "Cubic", "Out", { Delay = 0.30, From = 18 }), -- px on Y (x the pager's scale)
		PagerFade = s(0.15, "Quad", "Out", { Delay = 0.30 }),
		CloseSlide = s(0.15, "Cubic", "Out", { Delay = 0.30, From = 20 }), -- px on X (x the ✕'s scale)
		CloseFade = s(0.15, "Quad", "Out", { Delay = 0.30 }),
		Shine = 0.45, -- M12: new cards shine from here, Shine.Gap apart
		Focus = 0.45, -- M9: a pad's ring arrives on the newest card
	}),
	-- M14 the join's pop: no wipe; the black fades in, then M1 starts JoinStart later
	Join = table.freeze({
		Scrim = s(0.20, "Quad", "Out"),
		Start = 0.12,
	}),
	-- M3 a page turn (‹ ›, Q / E, LB / RB, the wheel, ▶ past the last card): the strip slides one pitch
	Turn = s(0.30, "Cubic", "Out", { Shine = 0.34 }),
	-- the count rolls (E6): up for next, down for back; a second turn mid-roll restarts it
	Roll = s(0.18, "Cubic", "Out", { Rise = 30, Settle = 0.19 }), -- Rise: px of the pager's 76.2
	-- a box clicked (M3 / M11): it squashes and lights up; a key / bumper / wheel / pad lights it only
	Press = table.freeze({
		Down = s(0.06, "Quad", "In", { To = 0.94 }),
		Up = s(0.14, "Back", "Out", { Delay = 0.06 }),
	}),
	Lit = table.freeze({
		Up = s(0.08, "Quad", "Out"),
		Down = s(0.16, "Quad", "Out"),
		HoldClick = 0.30, -- a click / tap keeps the box lit over its white splat
		HoldKey = 0.08,
	}),
	-- M11 hover on the pager boxes and the ✕: 35 % -> 100 % and 6 % bigger
	Hover = table.freeze({
		On = s(0.10, "Quad", "Out"),
		Off = s(0.12, "Quad", "Out"),
		Rest = 0.35, -- the pager / ✕ at rest (the Figma group's 35 %)
		Grow = 0.06,
	}),
	-- Wrap = false: a turn past an end bumps the strip and comes back
	Bounce = table.freeze({
		Out = s(0.09, "Quad", "Out", { To = 0.04 }), -- pages
		Back = s(0.16, "Quad", "Out", { Delay = 0.09 }),
	}),
	Wheel = table.freeze({ Gap = 0.18 }), -- M4: one page per notch, at most one per Gap
	-- M5: the strip follows the finger 1 : 1; past Threshold of a page or a flick turns it (Time), less settles back (Back)
	Swipe = table.freeze({
		Threshold = 0.18,
		Time = 0.26,
		Back = 0.22,
		Style = "Cubic",
		Dir = "Out",
		Slop = 12, -- px before a touch counts as a drag (ShopFinal's TAP_SLOP)
		Flick = 1.2, -- pages / s at the release
		Shine = 0.30,
	}),
	-- M6 hover / pad focus on a card: x 1.04, its picture lifts 8 px; no ink
	Card = table.freeze({
		Hover = s(0.10, "Quad", "Out"),
		Grow = 0.04,
		Lift = 8,
	}),
	-- M7 a card grows into the whole update (D8)
	Detail = table.freeze({
		PressDown = s(0.06, "Quad", "In", { To = 0.96 }),
		PressUp = s(0.14, "Back", "Out", { Delay = 0.06 }),
		Start = 0.09, -- the opened card leaves its slot
		Grow = s(0.24, "Cubic", "Out"), -- Position + scale to the middle
		Panel = s(0.24, "Cubic", "Out", { Delay = 0.06 }), -- the 9-slice panel opens to the whole description
		Text = s(0.16, "Quad", "Out", { Delay = 0.14 }), -- the description + "Update N · date"
		Ink = 0.20, -- I2: after it leaves its slot (0.29 s after the click), as it arrives
		Dim = s(0.15, "Quad", "Out", { To = 0.3 }), -- D21: the other cards
		PagerOut = s(0.12, "Quad", "In"),
		RingOut = s(0.10, "Linear", "In"),
		-- closing it (✕, Backspace, B, a click outside)
		TextOut = s(0.08, "Quad", "In"),
		PanelIn = s(0.16, "Cubic", "In"),
		Shrink = s(0.18, "Cubic", "In", { Delay = 0.04 }),
		Undim = s(0.15, "Quad", "Out", { Delay = 0.08 }),
		PagerIn = s(0.15, "Quad", "Out", { Delay = 0.12 }),
		Done = 0.225,
		ThenClose = 0.20, -- M8 waits this long when a card was open
	}),
	-- M8 close the screen: the cards fold up right to left, then everything fades; no wipe
	Close = table.freeze({
		Card = s(0.09, "Quad", "In", { Stagger = 0.02, Drop = -10 }),
		After = 0.06, -- the title / pager / ✕ / board / black start this long after the last card's start
		Fade = s(0.20, "Cubic", "In"),
		Zoom = s(0.20, "Cubic", "In", { To = 0.985 }), -- the board's UIScale
		Scrim = s(0.22, "Quad", "In"),
		Ring = s(0.12, "Linear", "In"),
		Lobby = 0.12, -- the lobby comes back this long after the fade starts (0.15 s, its own entrance)
		Done = 0.24, -- after the fade starts: the screen is gone
	}),
	-- M9 the gamepad ring: glides 0.12 s, 0.30 s when it rides a page turn
	Focus = table.freeze({
		Glide = s(0.12, "Cubic", "Out"),
		Ride = s(0.30, "Cubic", "Out"),
		Show = s(0.12, "Linear", "Out"),
		Pad = 10, -- px around the hovered card
		Stroke = 4, -- px, white
		Corner = 10, -- px
		Glow = 8, -- px of green glow
	}),
	-- M10 the arrows pop in once there is a page 2; out when it goes
	Arrows = table.freeze({
		In = s(0.28, "Back", "Out", { Stagger = 0.04 }),
		Out = s(0.16, "Cubic", "In"),
	}),
	Pill = s(0.10, "Quad", "Out", { Peak = 1.1 }), -- M10 the pill bumps when the page count changes
	-- M12 a new update shines once (UI.CardShine's band: 0.8 s linear, 20°, 90 % white)
	Shine = table.freeze({ Pass = 0.8, Gap = 0.08, Strength = 0.9, Top = 50 }),
	-- §5a ink (InkFx): the game's white splats (InkSplat.Art), land / hold / dry, only on a click (I4: none on hover)
	Ink = table.freeze({
		Box = 108, -- px, centred on a pager box (I1) or the ✕ (I3)
		Turn = 14, -- ± degrees (I1: + for ›, - for ‹)
		CloseTurn = -10, -- I3
		Land = s(0.12, "Back", "Out", { From = 0.35 }),
		Appear = s(0.05, "Linear", "Out"),
		Hold = 0.35,
		Dry = s(0.42, "Quad", "In", { To = 0.9 }),
		Left = table.freeze({ In = 0.1, Size = 1.45 }), -- I2: 10 % of the panel's height in, 1.45 x its height
		Fade = s(0.20, "Cubic", "In"), -- I5: the ink fades with the screen
	}),
	Blur = table.freeze({ Size = 6, Time = 0.15 }), -- E3 (switch Blur)
	Scrim = 0.8, -- D19: black 80 %
}

-- ------------------------------------------------------------------ easing (Roblox's curves)
local C1 = 1.70158
local C3 = C1 + 1

local function easeIn(style: string, u: number): number
	if style == "Quad" then
		return u * u
	elseif style == "Cubic" then
		return u * u * u
	elseif style == "Quart" then
		return u * u * u * u
	elseif style == "Quint" then
		return u * u * u * u * u
	elseif style == "Sine" then
		return 1 - math.cos(u * math.pi / 2)
	elseif style == "Back" then
		return C3 * u * u * u - C1 * u * u
	elseif style == "Exponential" then
		return if u <= 0 then 0 else 2 ^ (10 * u - 10)
	elseif style == "Circular" then
		return 1 - math.sqrt(math.max(0, 1 - u * u))
	end
	return u -- Linear
end

function UpdateListMotion.ease(style: string, dir: string, x: number): number
	if x <= 0 then
		return 0
	elseif x >= 1 then
		return 1
	end
	if style == "Linear" then
		return x
	end
	if dir == "In" then
		return easeIn(style, x)
	elseif dir == "InOut" then
		return if x < 0.5 then easeIn(style, 2 * x) / 2 else 1 - easeIn(style, 2 - 2 * x) / 2
	end
	return 1 - easeIn(style, 1 - x) -- Out
end
local ease = UpdateListMotion.ease

-- ------------------------------------------------------------------ Val: a value tweened on the caller's clock
type Seg = { T0: number, D: number, B: number, Style: string, Dir: string, A: number? }

export type Val = {
	X: number,
	Segs: { Seg },
	set: (self: Val, x: number) -> Val,
	to: (self: Val, now: number, target: number, time: number, style: string?, dir: string?, delay: number?) -> Val,
	spec: (self: Val, now: number, target: number, spec: Spec, extraDelay: number?) -> Val,
	step: (self: Val, now: number) -> number,
	goal: (self: Val) -> number,
	busy: (self: Val) -> boolean,
}

local ValMethods: any = {}
ValMethods.__index = ValMethods

function ValMethods.set(self: Val, x: number): Val
	self.X = x
	table.clear(self.Segs)
	return self
end

function ValMethods.step(self: Val, now: number): number
	local segs = self.Segs
	while #segs > 0 do
		local seg = segs[1]
		if now < seg.T0 then
			break
		end
		if seg.A == nil then
			seg.A = self.X
		end
		local from = seg.A :: number
		local p = if seg.D <= 0 then 1 else math.min(1, (now - seg.T0) / seg.D)
		self.X = from + (seg.B - from) * ease(seg.Style, seg.Dir, p)
		local nxt = segs[2]
		if p >= 1 or (nxt ~= nil and now >= nxt.T0) then
			table.remove(segs, 1)
			continue
		end
		break
	end
	return self.X
end

function ValMethods.to(self: Val, now: number, target: number, time: number, style: string?, dir: string?, delay: number?): Val
	self:step(now)
	local d = delay or 0
	local t0 = now + d
	local segs = self.Segs
	if d <= 0 then
		table.clear(segs)
	else
		for i = #segs, 1, -1 do
			if segs[i].T0 >= t0 then
				table.remove(segs, i)
			end
		end
	end
	table.insert(segs, { T0 = t0, D = time, B = target, Style = style or "Cubic", Dir = dir or "Out", A = nil })
	return self
end

function ValMethods.spec(self: Val, now: number, target: number, spec: Spec, extraDelay: number?): Val
	return self:to(now, target, spec.Time, spec.Style, spec.Dir, (spec.Delay or 0) + (extraDelay or 0))
end

function ValMethods.goal(self: Val): number
	local segs = self.Segs
	return if #segs > 0 then segs[#segs].B else self.X
end

function ValMethods.busy(self: Val): boolean
	return #self.Segs > 0
end

UpdateListMotion.Val = {
	new = function(x: number?): Val
		return setmetatable({ X = x or 0, Segs = {} }, ValMethods) :: any
	end,
}

-- ------------------------------------------------------------------ paging rules (pure)
-- where page p sits, in pages from `pos` (the page shown, fractional while the strip moves); with the wrap and 2+ pages
-- the nearer way round (D11: ‹ on page 1 shows the last page coming from the left)
function UpdateListMotion.relPage(p: number, pos: number, n: number, wrap: boolean): number
	local r = p - pos
	if wrap and n > 1 then
		r = r % n
		if r > n / 2 then
			r -= n
		end
	end
	return r
end

-- a card's edge fade: centre cx against the first / last slot centres c0 / cN and the fade zone zw (E5)
function UpdateListMotion.edge(cx: number, c0: number, cN: number, zw: number): number
	if zw <= 0 then
		return if cx >= c0 and cx <= cN then 1 else 0
	end
	local a = math.clamp((cx - (c0 - zw)) / zw, 0, 1)
	local b = math.clamp((cN + zw - cx) / zw, 0, 1)
	return a * b
end

-- the page a released swipe settles on: base = the page it started on, drag = pages dragged (> 0: towards the next)
function UpdateListMotion.swipeTarget(base: number, drag: number, flick: boolean, n: number, wrap: boolean): number
	local target = base
	if n > 1 and (math.abs(drag) > UpdateListMotion.T.Swipe.Threshold or (flick and drag ~= 0)) then
		target = base + (if drag > 0 then 1 else -1)
	end
	if not wrap then
		target = math.clamp(target, 0, math.max(n - 1, 0))
	end
	return target
end

function UpdateListMotion.wheelOk(lastAt: number, now: number): boolean
	return now - lastAt >= UpdateListMotion.T.Wheel.Gap - 1e-6 -- (a whole gap counts despite float noise)
end

function UpdateListMotion.countText(page: number, pages: number): string
	return string.format("%d/%d", page, pages)
end

function UpdateListMotion.pageCount(cards: number, perPage: number): number
	local per = math.max(1, math.floor(perPage))
	return math.max(1, math.ceil(cards / per))
end

function UpdateListMotion.place(index: number, perPage: number): (number, number)
	local per = math.max(1, math.floor(perPage))
	return (index - 1) // per, (index - 1) % per
end

return UpdateListMotion
