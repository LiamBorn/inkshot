--!strict
--[[
	WeaponsMotion — every time, easing and distance of the FinalWeapons Weapons screen in one place (PLAN.md §5
	M1-M13, §5a I1-I10, §5b E1-E12; every ★ pick applied 2026-11-04). The numbers are the approved preview's
	(reference/final_weapons/preview/finalweapons.js): where PLAN.md and the preview disagree, the preview wins
	(build/CONTRACT.md). Read by LobbyController.Screens.WeaponsScreenFinal. Owner: wf-screen
	(reference/final_weapons/build/screen/CHANGES.md). Nothing here runs by itself: no connections, no loops.

	Data
	  WeaponsMotion.T.<Moment>.<Part> = { Time, Style, Dir, Delay?, Stagger?, From?, To?, Peak? } (seconds; Style / Dir
	      are Enum.EasingStyle / EasingDirection names; "Back" "Out" is the preview's outBack, overshoot 1.2)
	  WeaponsMotion.Card   the card's inner boxes in card px from the slot's corner: Rest (175 x 198) / Sel (the user's
	                       Selected look, 200 x 217, 11 px left of its slot) — the preview's REST / SEL
	  WeaponsMotion.C      the design's colours          WeaponsMotion.Ink   { Size = 0.6, TimeScale (InkSplat's 4) }
	Switches (nil counts as on): InkFx, Textures, CornerSplats, RaritySheen, TestSplat ("Select" | "Rest"),
	  ClickSplatSide ("Left"), SelectSplat ("Click")
	Helpers
	  WeaponsMotion.info(spec, delay?) -> TweenInfo     WeaponsMotion.tween(object, spec, goal, delay?) -> Tween (played)
	  WeaponsMotion.ease(spec | name, alpha) -> number  WeaponsMotion.at(spec, elapsed, index?) -> 0..1
	  WeaponsMotion.bump(q) -> sin(pi q)                WeaponsMotion.delayOf(spec, index?) -> Delay + Stagger * (i - 1)
	  WeaponsMotion.easeName(spec) -> "outCubic" ...    WeaponsMotion.lerpColor(a, b, u)
	  WeaponsMotion.clock() -> Clock   the binder's own Step-driven clock (no TweenService: deterministic, it runs while
	      Studio isn't drawing, and specs finish everything with :Step(5)). The preview's K.val, value for value:
	      clock:val(v) -> Value   value:to(target, seconds, ease?, delay?)  (delay <= 0 replaces the queued tweens; a
	        delay queues after the ones starting earlier; a tween starts from the value it finds when it starts)
	        value:spec(target, spec, delay?)  value:set(v)  value:play(shape, seconds, delay?)  value.V  value:rest()
	      clock:after(seconds, fn) -> { Cancel }   clock:Step(dt)   clock:Busy()   clock:Clear()   clock.T
	  WeaponsMotion.fader(root, skip?) -> Fader   every transparency under root (backgrounds, text, images, viewports,
	      strokes) recorded once; fader:Apply(alpha) writes base + (1 - base) * (1 - alpha); :Recapture(); :Count()
	  WeaponsMotion.ink(layer, clock) -> Ink   the game's Client.UI.InkSplat kit at Size 0.6, ink at its TimeScale:
	      ink:Track(splat, restSize, restRotation)   a splat image this ink lands (Size scaled around its centre)
	      ink:Land(splat, color?, drops?)   it lands itself (the kit's Stamp, at the ink's pace) and stays
	      ink:Click(splat, color?, drops?, hold?)   I3: lands, holds `hold` s, dries 0.20 s
	      ink:Dry(splat, seconds?)   ink:Show(splat)   ink:Hide(splat)   ink:IsShown(splat)
	      ink:Spray(centre: Vector2, radius: number, count, color)   droplets (layer px; the preview's drops())
	      ink:Close(seconds?)   ink:SetFade(alpha)   ink:Step()   ink:Busy()   ink:Count()   ink:Inspect()   ink:Destroy()
]]

local TweenService = game:GetService("TweenService")

local InkSplat = require(script.Parent.Parent.Parent.UI.InkSplat) -- Client.UI.InkSplat

export type Spec = {
	Time: number,
	Style: string,
	Dir: string,
	Delay: number?,
	Stagger: number?,
	From: number?,
	To: number?,
	Peak: number?,
}

local function s(time: number, style: string, dir: string, extra: { [string]: any }?): Spec
	local spec: { [string]: any } = { Time = time, Style = style, Dir = dir }
	if extra ~= nil then
		for k, v in extra do
			spec[k] = v
		end
	end
	return spec :: any
end

local WeaponsMotion = {}

WeaponsMotion.T = {
	-- M1 open, from the SPAWN wipe's OnReveal (+0.05 for the title): ≈ 0.65 s, cards 35 ms apart
	Open = {
		Title = s(0.15, "Cubic", "Out", { Delay = 0.05, From = -14 }), -- Y px
		TitleFade = s(0.15, "Quad", "Out", { Delay = 0.05 }),
		Tabs = s(0.15, "Cubic", "Out", { Delay = 0.08, Stagger = 0.05, From = -24 }), -- X px
		TabsFade = s(0.15, "Quad", "Out", { Delay = 0.08, Stagger = 0.05 }),
		TabSplat = 0.12, -- the open tab's splat stamps this long after its tab starts
		Cards = s(0.15, "Cubic", "Out", { Delay = 0.20, Stagger = 0.035, From = -14 }),
		CardsFade = s(0.15, "Quad", "Out", { Delay = 0.20, Stagger = 0.035 }),
		SelectAfter = 0.04, -- after the last card has landed: the Selected look (M5)
		Name = s(0.16, "Cubic", "Out", { Delay = 0.15, From = -16 }),
		NameFade = s(0.16, "Quad", "Out", { Delay = 0.15 }),
		Kills = s(0.15, "Cubic", "Out", { Delay = 0.20, From = -10 }),
		KillsFade = s(0.15, "Quad", "Out", { Delay = 0.20 }),
		KillsCount = s(0.30, "Quad", "Out", { Delay = 0.22 }),
		Stage = s(0.24, "Back", "Out", { Delay = 0.18, From = 0.85 }), -- scale
		StageFade = s(0.12, "Quad", "Out", { Delay = 0.18 }),
		Test = s(0.18, "Back", "Out", { Delay = 0.30, From = 0.8 }),
		TestFade = s(0.12, "Quad", "Out", { Delay = 0.30 }),
		TestSplat = 0.34, -- TestSplat = "Rest" only: it stamps here
		Panels = s(0.18, "Cubic", "Out", { Delay = 0.22, Stagger = 0.05, From = 40 }), -- X px
		PanelsFade = s(0.18, "Quad", "Out", { Delay = 0.22, Stagger = 0.05 }),
		Ribbons = s(0.18, "Back", "Out", { Delay = 0.30, Stagger = 0.035, From = 0.6 }), -- scale
		RibbonsFade = s(0.12, "Quad", "Out", { Delay = 0.30, Stagger = 0.035 }),
		ValuesFade = s(0.12, "Quad", "Out", { Delay = 0.32, Stagger = 0.035 }),
		Values = s(0.30, "Quad", "Out", { Delay = 0.32, Stagger = 0.035 }), -- count up from 0
		Side = 0.26, -- then M6's pop
		Currency = s(0.16, "Cubic", "Out", { Delay = 0.10, Stagger = 0.05, From = -18 }), -- Y px
		CurrencyFade = s(0.16, "Quad", "Out", { Delay = 0.10, Stagger = 0.05 }),
		Back = s(0.15, "Cubic", "Out", { Delay = 0.30, From = -46 }), -- X px
		BackFade = s(0.15, "Quad", "Out", { Delay = 0.30 }),
	},
	-- M2 tab switch (click, tap, LB / RB)
	Tab = {
		Colour = s(0.12, "Quad", "Out"), -- panel 171513 <-> white, label white <-> black, the dark halftone with it
		SplatDry = s(0.20, "Quad", "In"),
		SplatDrops = 6,
		CardsOut = s(0.09, "Quad", "In", { Stagger = 0.015, To = 10 }), -- fade + Y +10
		CardsIn = s(0.15, "Cubic", "Out", { Stagger = 0.035, From = -14 }), -- after 0.10 + 0.015 n
		CardsInFade = s(0.15, "Quad", "Out", { Stagger = 0.035 }),
		InAfter = 0.10,
		SelectAfter = 0.06, -- after 0.035 n: the first card takes the Selected look
		Scroll = s(0.20, "Cubic", "Out"), -- the grid back to the top
	},
	-- M3 hover / pad focus (no ink, I9)
	Hover = {
		Card = s(0.10, "Quad", "Out", { Peak = 1.04 }),
		Lift = s(0.12, "Cubic", "Out", { To = 8 }), -- the card's gun lifts 8 px
		Leave = s(0.10, "Quad", "Out"),
		Button = s(0.10, "Quad", "Out", { Peak = 1.05 }),
	},
	-- M4 press (every button)
	Press = {
		Down = s(0.06, "Quad", "In", { To = 0.94 }),
		CardDown = s(0.06, "Quad", "In", { To = 0.96 }),
		Up = s(0.14, "Back", "Out"),
		SplatHold = 0.35, -- I3: the splat at the button's left end holds, then dries
		SplatDry = s(0.20, "Quad", "In"),
		Drops = 6,
		SplatSize = 1.43, -- x the button's height
		SplatInset = 0.075, -- its centre this far in from the left end (x the height)
		SplatTurn = 9, -- degrees
	},
	-- M5 select a card (click, tap, A)
	Select = {
		Grow = s(0.18, "Back", "Out"), -- the Selected look: 175 x 198 -> 200 x 217 + the white edge
		Shrink = s(0.14, "Cubic", "Out"), -- the old one back to rest
		Tag = s(0.24, "Back", "Out", { Delay = 0.06, From = 0 }), -- the name tag pops (scale)
		TagFade = s(0.10, "Quad", "Out", { Delay = 0.06 }),
		TagOut = s(0.12, "Cubic", "In", { To = 0.6 }),
		Drops = 6, -- I4: a click sprays the card's rarity colour
		Name = s(0.16, "Cubic", "Out"), -- the name rolls
		Kills = s(0.30, "Quad", "Out"),
		GunOut = s(0.10, "Quad", "In", { To = 0.9 }),
		GunIn = s(0.24, "Back", "Out", { Delay = 0.06, From = 0.85 }),
		GunFade = s(0.12, "Quad", "Out", { Delay = 0.06 }),
		StatStagger = 0.035,
		Count = s(0.30, "Quad", "Out"), -- numbers count
		Roll = s(0.18, "Cubic", "Out"), -- words roll
		Ribbon = s(0.16, "Quad", "Out", { Peak = 1.06 }), -- each ribbon bumps
		Sheen = s(0.45, "Linear", "In", { Delay = 0.12 }), -- E6: Epic / Legendary, one sweep
	},
	-- M6 side buttons (hidden until usable, D12)
	Side = {
		Out = s(0.16, "Cubic", "In", { To = 0.6 }),
		Pop = s(0.28, "Back", "Out", { Delay = 0.16, Stagger = 0.035, From = 0 }),
		PopFade = s(0.12, "Quad", "Out", { Delay = 0.16, Stagger = 0.035 }),
	},
	-- M7 BUY (one press, D8)
	Buy = {
		Drops = 10,
		SplatHold = 0.70,
		Coins = s(0.60, "Cubic", "Out"), -- the coins count down
		Minus = s(0.90, "Linear", "In", { To = -22 }), -- "-3,000" rises 22 px
		CoinBump = s(0.16, "Quad", "Out", { Peak = 1.18 }),
		LockPop = s(0.22, "Cubic", "Out", { To = 1.3, Rise = -20 }), -- the lock pops off
		ShadeLift = s(0.24, "Quad", "Out", { Delay = 0.06 }), -- the dark shade lifts
		UnlockDrops = 8, -- I7: in the card's colour
		Toast = 0.17, -- after the unlock (the preview: +0.42 after the press, the unlock at +0.25)
		Shake = s(0.25, "Linear", "In", { Amplitude = 7, Swings = 3 }), -- not enough coins
		DenyDrops = 3,
		Message = s(0.12, "Quad", "Out"),
		MessageHold = 1.6,
		MessageOut = s(0.20, "Quad", "In"),
		PlusBump = s(0.22, "Quad", "Out", { Peak = 1.08 }), -- the coins' "+" bumps twice
		PlusGap = 0.30,
	},
	-- M8 PASSIVES (the stand-in pop-up, D10 / D11)
	Passives = {
		Open = s(0.22, "Cubic", "Out", { From = 0.4 }), -- grows out of its button
		OpenFade = s(0.10, "Quad", "Out"),
		Rows = s(0.15, "Cubic", "Out", { Delay = 0.08, Stagger = 0.035, From = -10 }),
		RowsFade = s(0.15, "Quad", "Out", { Delay = 0.08, Stagger = 0.035 }),
		Close = s(0.16, "Cubic", "In", { To = 0.4 }),
		Drops = 4, -- I8: in the toggle's new colour
	},
	-- M9 SKINS (and back)
	Skins = {
		CardsOut = s(0.09, "Quad", "In", { Stagger = 0.015, To = 0.9 }), -- fade + scale
		CardsIn = s(0.18, "Back", "Out", { Stagger = 0.030, From = 0.9 }),
		CardsInFade = s(0.15, "Quad", "Out", { Stagger = 0.030 }),
		InAfter = 0.10, -- after 0.10 + 0.015 n
		SelectAfter = 0.06, -- after 0.030 min(9, n)
		Title = s(0.18, "Cubic", "Out"), -- "CUSTOMIZATION" -> "INK AK SKINS"
	},
	Scroll = s(0.45, "Cubic", "Out"), -- M10, one flick / a row
	-- M11 TEST
	Test = {
		Drops = 10,
		SplatHold = 0.90,
		HandOff = 0.15, -- then actions.Preview (the try-out's wipe covers)
	},
	-- M12 close (BACK, B, Backspace)
	Close = {
		Cards = s(0.09, "Quad", "In", { Stagger = 0.020, To = -10 }), -- bottom-first, fade + Y -10
		After = 0.04,
		Screen = s(0.20, "Cubic", "In", { To = 0.985 }),
		Background = s(0.22, "Cubic", "In"),
	},
	Focus = s(0.12, "Cubic", "Out", { Ring = 4, Pad = 8 }), -- M13 / E9
	Toast = {
		In = s(0.18, "Cubic", "Out", { From = 14 }), -- Y px
		InFade = s(0.18, "Quad", "Out"),
		Out = s(0.16, "Quad", "In"),
		Hold = 2.2,
		BoughtHold = 2.6,
		ShortHold = 1.6,
	},
	Title = s(0.18, "Cubic", "Out"),
	Return = s(0.20, "Quad", "Out"), -- back from the Test Range: the screen as it was
}

-- switches (nil counts as on)
WeaponsMotion.InkFx = true -- §5a: the ink splats and droplets
WeaponsMotion.Textures = true -- §5c: the bold halftone on the selected card, the open tab and TEST
WeaponsMotion.CornerSplats = true -- §5d: the white corner splats round the cards + the stat panel's border splat
WeaponsMotion.RaritySheen = true -- E6 / D25: one sheen when an Epic card is selected (Legendary too while LegendaryShine is off)
WeaponsMotion.LegendaryShine = true -- (2026-11-08, the user) Legendary cards: the lobby PLAY button's band flows through them all the time (UI.CardShine); reverses D25's "no idle loops" for Legendary only; false = back to E6
WeaponsMotion.TestSplat = "Select" -- D13: "Select" = TEST wears its splat while selected, lands it on a click; "Rest" = as drawn
WeaponsMotion.ClickSplatSide = "Left" -- I3: a button's splat lands at its left end
WeaponsMotion.SelectSplat = "Click" -- I9: hover / focus throw no ink (TEST is the exception)

WeaponsMotion.Ink = table.freeze({
	Size = 0.6, -- (Settings D26, kept since) droplets: count x (0.5 + 0.5 Size), radius x Size, smaller
	TimeScale = InkSplat.TimeScale, -- ink lands and dries at the kit's pace (1/4) while controls stay fast
	TabSplat = { Size = 110, OffsetX = -21.3, OffsetY = 0.6, Turn = 5.2, TabHeight = 46 }, -- I2 (board layouts)
	TouchTabSplat = { Size = 1.6, Inset = 0.075, Turn = 5.2 }, -- x the tab's height, at its left end (touch)
	-- (2026-11-10) the updated tabs' two splats (your Splat Left / Right pictures), px in the 146 x 48 tab button: Left from its
	-- left end, Right from its right end (x), both from its top (y); scaled by the tab's height on every layout
	TabSplats = table.freeze({
		Button = { 146, 48 },
		Left = { -64.96, -23.553, 102, 93 },
		Right = { -32.499, -23.576, 102, 93 },
	}),
	DropHold = 0.6, -- plan s a droplet sits (plus up to 0.2), then dries 0.3 (the preview's 0.25 + 0.35..0.55)
	DropFade = 0.3,
	DropSize = 10, -- 1080p px at full size (x (0.4 + 0.6 Size) x 0.6..1.4)
	DropGravity = 14,
	DropDrag = 14,
	Dry = 0.20,
	DryShrink = 0.15,
})

-- The card's inner boxes, card px from the slot's top-left corner (the preview's REST / SEL; sel 0 -> 1 is the
-- user's frame at both ends). Tag scales uniformly by its height. Name = the cyan name tag (Sel only).
WeaponsMotion.Card = table.freeze({
	-- (2026-11-08) the reworked frame's cards: 175 x 175; the Selected look = the same box, its own tilted pictures + a white edge
	Size = Vector2.new(175, 175),
	Rest = table.freeze({
		Plate = { 0, 0, 175, 175 },
		Face = { 5, 5, 165, 165 },
		Art = { 12.5, 22, 150, 100 },
		Tag = { 10, 10, 92, 29 },
	}),
	Sel = table.freeze({
		Plate = { 0, 0, 175, 175 },
		Face = { 5, 5, 165, 166 },
		Art = { 12.5, 22, 150, 100 },
		Tag = { 10, 10, 92, 29 },
		Name = { 46, 180, 172.4, 76.7 },
	}),
	TagBase = Vector2.new(91.9, 29.2),
	Texture = Vector2.new(143, 144.5), -- the white halftone at the face's top-right (Card Texture 1655:54)
	TextureAlpha = 0.25,
	Lift = 8, -- M3: the gun lifts this many px
	LockIcon = { 62.3, 57.5, 53.7, 62.7 }, -- the Locked card's lock (531.3 + 9 - 478, 347.5 - 290)
	LockPrice = { 0, 104, 175, 36 },
	NameFit = { Max = 28, Min = 17, Room = 146, Pad = 52, Shift = 0.15 }, -- the tag stretches for long names
})

-- the design's colours (Figma FinalWeapons; preview FW.C)
WeaponsMotion.C = table.freeze({
	Board = Color3.fromHex("2fdd78"),
	Tab = Color3.fromHex("171513"),
	Red = Color3.fromHex("ff3d5e"),
	Ribbon = Color3.fromHex("ef4a6b"),
	Panel = Color3.fromHex("151515"),
	Tag = Color3.fromHex("232323"),
	Name = Color3.fromHex("3adcd8"),
	Green = Color3.fromHex("49f365"),
	Gold = Color3.fromHex("fcc604"),
	Blue = Color3.fromHex("2e95fa"),
	Sub = Color3.fromHex("cfcfcf"),
	White = Color3.new(1, 1, 1),
	Black = Color3.new(0, 0, 0),
	Dark = Color3.fromHex("151515"),
	Grey = Color3.fromHex("9a9a9a"),
	Off = Color3.fromHex("3a3a3a"),
	Star = Color3.fromHex("ffd84a"),
	Price = Color3.fromHex("ffc25a"), -- (2026-11-10) your yellow price splat
})

------------------------------------------------------------------------------------------------
-- Easing (the preview's K.ease; Back = overshoot 1.2, as the approved videos)
------------------------------------------------------------------------------------------------

local EASES: { [string]: (number) -> number } = {
	linear = function(x: number): number
		return x
	end,
	outQuad = function(x: number): number
		return 1 - (1 - x) * (1 - x)
	end,
	inQuad = function(x: number): number
		return x * x
	end,
	inOutQuad = function(x: number): number
		return if x < 0.5 then 2 * x * x else 1 - (-2 * x + 2) ^ 2 / 2
	end,
	outCubic = function(x: number): number
		return 1 - (1 - x) ^ 3
	end,
	inCubic = function(x: number): number
		return x * x * x
	end,
	inOutCubic = function(x: number): number
		return if x < 0.5 then 4 * x * x * x else 1 - (-2 * x + 2) ^ 3 / 2
	end,
	outQuart = function(x: number): number
		return 1 - (1 - x) ^ 4
	end,
	inQuart = function(x: number): number
		return x ^ 4
	end,
	outBack = function(x: number): number
		return 1 + 2.2 * (x - 1) ^ 3 + 1.2 * (x - 1) ^ 2
	end,
	inBack = function(x: number): number
		return 2.2 * x ^ 3 - 1.2 * x ^ 2
	end,
	outSine = function(x: number): number
		return math.sin(x * math.pi / 2)
	end,
	inSine = function(x: number): number
		return 1 - math.cos(x * math.pi / 2)
	end,
	inOutSine = function(x: number): number
		return -(math.cos(math.pi * x) - 1) / 2
	end,
}
WeaponsMotion.Eases = EASES

function WeaponsMotion.easeName(spec: Spec): string
	if spec.Style == "Linear" then
		return "linear"
	end
	local dir = if spec.Dir == "InOut" then "inOut" elseif spec.Dir == "In" then "in" else "out"
	return dir .. spec.Style
end

local function easeOf(ease: any): (number) -> number
	if type(ease) == "function" then
		return ease
	elseif type(ease) == "table" then
		return EASES[WeaponsMotion.easeName(ease :: Spec)] or EASES.outCubic
	elseif type(ease) == "string" then
		return EASES[ease] or EASES.outCubic
	end
	return EASES.outCubic
end

function WeaponsMotion.ease(spec: Spec | string, alpha: number): number
	if alpha <= 0 then
		return 0
	elseif alpha >= 1 then
		return 1
	end
	return easeOf(spec)(alpha)
end

function WeaponsMotion.delayOf(spec: Spec, index: number?): number
	return (spec.Delay or 0) + (spec.Stagger or 0) * ((index or 1) - 1)
end

-- eased progress of part `index` (1-based) of a staggered moment, `elapsed` seconds after the moment began
function WeaponsMotion.at(spec: Spec, elapsed: number, index: number?): number
	return WeaponsMotion.ease(spec, (elapsed - WeaponsMotion.delayOf(spec, index)) / spec.Time)
end

-- 0 -> 1 -> 0 over q = 0..1 (pops: scale = 1 + (Peak - 1) * bump(q))
function WeaponsMotion.bump(q: number): number
	if q <= 0 or q >= 1 then
		return 0
	end
	return math.sin(math.pi * q)
end

function WeaponsMotion.info(spec: Spec, delayExtra: number?): TweenInfo
	return TweenInfo.new(spec.Time, (Enum.EasingStyle :: any)[spec.Style], (Enum.EasingDirection :: any)[spec.Dir], 0, false,
		(spec.Delay or 0) + (delayExtra or 0))
end

function WeaponsMotion.tween(object: Instance, spec: Spec, goal: { [string]: any }, delayExtra: number?): Tween
	local tween = TweenService:Create(object, WeaponsMotion.info(spec, delayExtra), goal)
	tween:Play()
	return tween
end

function WeaponsMotion.lerpColor(a: Color3, b: Color3, u: number): Color3
	return a:Lerp(b, math.clamp(u, 0, 1))
end

------------------------------------------------------------------------------------------------
-- The clock (the preview's K.val / K.at, stepped by the binder)
------------------------------------------------------------------------------------------------

type Seg = { T0: number, D: number, B: number, E: (number) -> number, A: number? }
type Shape = { Fn: (number) -> number, T0: number, D: number }

local Value = {}
Value.__index = Value

local Clock = {}
Clock.__index = Clock

export type Value = typeof(setmetatable({} :: {
	V: number,
	_x: number,
	_o: number,
	_segs: { Seg },
	_fx: Shape?,
	_clock: any,
}, Value))

function Value.to(self: Value, target: number, seconds: number?, ease: any?, delay: number?): Value
	local clock = self._clock
	local wait = delay or 0
	local t0 = clock.T + wait
	if wait <= 0 then
		self._segs = {}
	else
		local kept = {}
		for _, seg in self._segs do
			if seg.T0 < t0 then
				table.insert(kept, seg)
			end
		end
		self._segs = kept
	end
	table.insert(self._segs, { T0 = t0, D = math.max(0, seconds or 0.2), B = target, E = easeOf(ease), A = nil })
	clock._active[self] = true
	return self
end

-- a tween by a Spec: its Time and curve; `delay` (else the spec's Delay)
function Value.spec(self: Value, target: number, spec: Spec, delay: number?): Value
	return self:to(target, spec.Time, spec, if delay ~= nil then delay else spec.Delay)
end

function Value.set(self: Value, v: number): Value
	self._x = v
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) an empty list is kept (the Weapons grid's scroll value is set every
	-- frame); a value with tweens queued still drops them for a new list, as before
	if #self._segs > 0 then
		self._segs = {}
	end
	self.V = v + self._o
	if self._fx == nil then
		self._clock._active[self] = nil
	end
	return self
end

-- an offset shape fn(p) over `seconds` (p 0..1), e.g. a shake; the offset ends at 0
function Value.play(self: Value, shape: (number) -> number, seconds: number, delay: number?): Value
	local clock = self._clock
	self._fx = { Fn = shape, T0 = clock.T + (delay or 0), D = seconds }
	clock._active[self] = true
	return self
end

-- where it will rest
function Value.rest(self: Value): number
	local n = #self._segs
	return if n > 0 then self._segs[n].B else self._x
end

function Value.busy(self: Value): boolean
	return #self._segs > 0 or self._fx ~= nil
end

function Value._step(self: Value, t: number): boolean
	while #self._segs > 0 do
		local seg = self._segs[1]
		if t < seg.T0 then
			break
		end
		if seg.A == nil then
			seg.A = self._x
		end
		local p = if seg.D <= 0 then 1 else math.min(1, (t - seg.T0) / seg.D)
		self._x = (seg.A :: number) + (seg.B - (seg.A :: number)) * seg.E(p)
		local nextSeg = self._segs[2]
		if p >= 1 or (nextSeg ~= nil and t >= nextSeg.T0) then
			table.remove(self._segs, 1)
			continue
		end
		break
	end
	local fx = self._fx
	if fx ~= nil then
		local p = if fx.D <= 0 then 1 else (t - fx.T0) / fx.D
		if p >= 1 then
			self._o = 0
			self._fx = nil
		elseif p >= 0 then
			self._o = fx.Fn(p)
		end
	end
	self.V = self._x + self._o
	return #self._segs > 0 or self._fx ~= nil
end

export type Timer = { Cancel: (self: any) -> () }
type Event = { T: number, I: number, Fn: () -> (), Done: boolean }

export type Clock = typeof(setmetatable({} :: {
	T: number,
	_active: { [any]: boolean },
	_events: { Event },
	_serial: number,
}, Clock))

function WeaponsMotion.clock(): Clock
	return setmetatable({ T = 0, _active = {}, _events = {}, _serial = 0 }, Clock)
end

function Clock.val(self: Clock, v: number?): Value
	local start = v or 0
	return setmetatable({ V = start, _x = start, _o = 0, _segs = {}, _fx = nil, _clock = self }, Value)
end

function Clock.after(self: Clock, seconds: number, fn: () -> ()): Timer
	self._serial += 1
	local event: Event = { T = self.T + math.max(0, seconds), I = self._serial, Fn = fn, Done = false }
	table.insert(self._events, event)
	return {
		Cancel = function(_self: any)
			event.Done = true
		end,
	}
end

function Clock._stepValues(self: Clock, t: number)
	for value in self._active do
		if not (value :: any):_step(t) then
			self._active[value] = nil
		end
	end
end

function Clock.Step(self: Clock, dt: number)
	local target = self.T + math.max(0, if dt ~= dt then 0 else dt)
	local guard = 0
	while guard < 10000 do
		guard += 1
		local due: Event? = nil
		for _, event in self._events do
			if not event.Done and event.T <= target then
				local current = due
				if current == nil or event.T < current.T or (event.T == current.T and event.I < current.I) then
					due = event
				end
			end
		end
		if due == nil then
			break
		end
		local event = due :: Event
		event.Done = true
		if event.T > self.T then
			self.T = event.T
			self:_stepValues(self.T)
		end
		local ok, problem = pcall(event.Fn)
		if not ok then
			warn("[WeaponsMotion] " .. tostring(problem))
		end
	end
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the list is rebuilt only when an event ran or was cancelled (it was a
	-- new table every Step); the same events stay, in the same order
	local anyDone = false
	for _, event in self._events do
		if event.Done then
			anyDone = true
			break
		end
	end
	if anyDone then
		local live = {}
		for _, event in self._events do
			if not event.Done then
				table.insert(live, event)
			end
		end
		self._events = live
	end
	self.T = target
	self:_stepValues(target)
end

function Clock.Busy(self: Clock): boolean
	return next(self._active) ~= nil or #self._events > 0
end

function Clock.Clear(self: Clock)
	self._events = {}
	self._active = {}
end

------------------------------------------------------------------------------------------------
-- Fader: transparency of a whole subtree without CanvasGroups (text stays crisp)
------------------------------------------------------------------------------------------------

type Entry = { Instance: Instance, Property: string, Base: number }

local Fader = {}
Fader.__index = Fader

export type Fader = typeof(setmetatable({} :: {
	Root: Instance,
	_skip: ((Instance) -> boolean)?,
	_entries: { Entry },
	_last: number?,
}, Fader))

local function record(entries: { Entry }, instance: Instance)
	local function add(property: string)
		local ok, value = pcall(function(): any
			return (instance :: any)[property]
		end)
		if ok and type(value) == "number" then
			table.insert(entries, { Instance = instance, Property = property, Base = value })
		end
	end
	if instance:IsA("GuiObject") then
		add("BackgroundTransparency")
		if instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox") then
			add("TextTransparency")
			add("TextStrokeTransparency")
		elseif instance:IsA("ImageLabel") or instance:IsA("ImageButton") or instance:IsA("ViewportFrame") then
			add("ImageTransparency")
		end
	elseif instance:IsA("UIStroke") then
		add("Transparency")
	end
end

local function capture(fader: Fader)
	local entries: { Entry } = {}
	local skip = fader._skip
	local function walk(instance: Instance)
		if skip ~= nil and instance ~= fader.Root and skip(instance) then
			return
		end
		record(entries, instance)
		for _, child in instance:GetChildren() do
			walk(child)
		end
	end
	walk(fader.Root)
	fader._entries = entries
	fader._last = nil
end

-- `skip(instance)` true leaves that instance and its subtree out (another node's part, runtime ink, ...)
function WeaponsMotion.fader(root: Instance, skip: ((Instance) -> boolean)?): Fader
	local fader = setmetatable({ Root = root, _skip = skip, _entries = {}, _last = nil }, Fader)
	capture(fader)
	return fader
end

function Fader.Recapture(self: Fader)
	capture(self)
end

-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) one setter for every fader entry and ink splat write: pcall(setProperty,
-- ...) instead of a new closure per write (the same assignment, the same errors caught)
local function setProperty(instance: Instance, property: string, value: any)
	(instance :: any)[property] = value
end

-- alpha 1 = as authored, 0 = invisible
function Fader.Apply(self: Fader, alpha: number, force: boolean?)
	local a = math.clamp(alpha, 0, 1)
	if not force and self._last ~= nil and math.abs((self._last :: number) - a) < 1e-4 then
		return
	end
	self._last = a
	for _, entry in self._entries do
		local value = entry.Base + (1 - entry.Base) * (1 - a)
		pcall(setProperty, entry.Instance, entry.Property, value) -- (2026-11-13, round 4 perf, audit client_ui_lobby#33) no closure
	end
end

function Fader.Count(self: Fader): number
	return #self._entries
end

------------------------------------------------------------------------------------------------
-- Ink (§5a): splat images that land and dry, droplets that fly, the game's InkSplat curves
------------------------------------------------------------------------------------------------

type SplatState = {
	Image: GuiObject,
	RestSize: UDim2,
	RestRotation: number,
	BaseT: number,
	Shown: boolean,
	LandAt: number?,
	Sign: number,
	DryAt: number?,
	DryTime: number,
	Serial: number,
	-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) what Ink.Step last wrote (nil: it writes them again next Step)
	DrawnSize: UDim2?,
	DrawnScale: number?,
	DrawnRotation: number?,
	DrawnVisible: boolean?,
}

type Droplet = {
	Frame: Frame,
	Drop: InkSplat.Drop,
	Options: InkSplat.SprayOptions,
	Start: number,
	Centre: Vector2,
	Radius: number,
	Pixel: number,
	Ends: number,
}

local Ink = {}
Ink.__index = Ink

export type Ink = typeof(setmetatable({} :: {
	Layer: GuiObject,
	_clock: Clock,
	_splats: { [GuiObject]: SplatState },
	_drops: { Droplet },
	_pool: { Frame },
	_fade: number,
	_launches: number,
	_destroyed: boolean,
}, Ink))

function WeaponsMotion.ink(layer: GuiObject, clock: Clock): Ink
	return setmetatable({
		Layer = layer,
		_clock = clock,
		_splats = {},
		_drops = {},
		_pool = {},
		_fade = 1,
		_launches = 0,
		_destroyed = false,
	}, Ink)
end

local function inkOn(): boolean
	return WeaponsMotion.InkFx ~= false
end

-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the next Step writes the splat's Size, Rotation and Visible again (a
-- layout re-Tracks the splat after writing them; Land / Show bring it back from hidden)
local function redraw(state: SplatState)
	state.DrawnSize, state.DrawnScale, state.DrawnRotation, state.DrawnVisible = nil, nil, nil, nil
end

-- registers a splat image (or updates its rest size / rotation after a layout change)
function Ink.Track(self: Ink, image: GuiObject, restSize: UDim2?, restRotation: number?)
	local state = self._splats[image]
	local baseT = 0
	if image:IsA("ImageLabel") or image:IsA("ImageButton") then
		baseT = (image :: any).ImageTransparency
		if baseT >= 0.999 then
			baseT = 0 -- a hidden template splat: shown at full strength when it lands
		end
	end
	if state == nil then
		self._splats[image] = {
			Image = image,
			RestSize = restSize or image.Size,
			RestRotation = restRotation or image.Rotation,
			BaseT = baseT,
			Shown = false,
			LandAt = nil,
			Sign = 1,
			DryAt = nil,
			DryTime = WeaponsMotion.Ink.Dry,
			Serial = 0,
		}
	else
		state.RestSize = restSize or state.RestSize
		state.RestRotation = restRotation or state.RestRotation
		redraw(state) -- (2026-11-13, round 4 perf, audit client_ui_lobby#33)
	end
end

function Ink.Untrack(self: Ink, image: GuiObject)
	self._splats[image] = nil
end

local function centreOf(self: Ink, object: GuiObject): (Vector2, Vector2)
	local origin = self.Layer.AbsolutePosition
	local size = object.AbsoluteSize
	return object.AbsolutePosition + size / 2 - origin, size
end
Ink.CentreOf = centreOf

-- droplets (the preview's makeFx drops(): count x (0.5 + 0.5 Size), radius x Size, kit tier budget)
function Ink.Spray(self: Ink, centre: Vector2, radius: number, count: number, color: Color3)
	if self._destroyed or not inkOn() or count <= 0 then
		return
	end
	local size = WeaponsMotion.Ink.Size
	local full = math.max(2, math.floor(count * (0.5 + 0.5 * size) + 0.5))
	local n = InkSplat.dropletCount(full)
	if n <= 0 then
		return
	end
	self._launches += 1
	local now = self._clock.T
	local layerH = math.max(self.Layer.AbsoluteSize.Y, 1)
	local pixel = layerH / 1080
	local ds = WeaponsMotion.Ink.DropSize * (0.4 + 0.6 * size)
	local options: InkSplat.SprayOptions = {
		Count = n,
		Start = 0.9,
		Distance = { 0.15, 0.6 },
		Size = { ds * 0.6, ds * 1.4 },
		Hold = WeaponsMotion.Ink.DropHold,
		Fade = WeaponsMotion.Ink.DropFade,
		Drag = WeaponsMotion.Ink.DropDrag,
		Gravity = WeaponsMotion.Ink.DropGravity,
	}
	local seed = self._launches * 7919 + math.floor(now * 1000)
	local white = color.R > 0.95 and color.G > 0.95 and color.B > 0.95
	for _, drop in InkSplat.drops(n, options, seed) do
		local frame = table.remove(self._pool)
		if frame == nil then
			local made = Instance.new("Frame")
			made.Name = "Droplet"
			made.Archivable = false
			made.BorderSizePixel = 0
			made.AnchorPoint = Vector2.new(0.5, 0.5)
			made.Active = false
			made.Selectable = false
			made:SetAttribute("WFRuntime", true)
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = made
			made.Parent = self.Layer
			frame = made
		end
		local f = frame :: Frame
		f.BackgroundColor3 = color
		f.BackgroundTransparency = 1
		f.Visible = false
		local stroke = f:FindFirstChildOfClass("UIStroke")
		if white and stroke == nil then
			local made = Instance.new("UIStroke")
			made.Color = Color3.new(0, 0, 0)
			made.Transparency = 0.82 -- the preview's faint edge on white drops (white on the green board)
			made.Thickness = 1.5
			made.Parent = f
		elseif not white and stroke ~= nil then
			stroke:Destroy()
		end
		table.insert(self._drops, {
			Frame = f,
			Drop = drop,
			Options = options,
			Start = now,
			Centre = centre,
			Radius = radius * size,
			Pixel = pixel,
			Ends = now + InkSplat.dropEnd(drop, options),
		})
	end
end

-- a splat lands itself (the kit's Stamp at the ink's pace) and stays until Dry / Hide
function Ink.Land(self: Ink, image: GuiObject, color: Color3?, drops: number?): number
	local state = self._splats[image]
	if state == nil then
		self:Track(image)
		state = self._splats[image]
	end
	local st = state :: SplatState
	if color ~= nil then
		pcall(function()
			(image :: any).ImageColor3 = color
		end)
	end
	st.Serial += 1
	st.Shown = true
	st.LandAt = if inkOn() then self._clock.T else nil
	st.Sign = if math.random() < 0.5 then -1 else 1
	st.DryAt = nil
	redraw(st) -- (2026-11-13, round 4 perf, audit client_ui_lobby#33)
	if (drops or 0) > 0 then
		local centre, size = centreOf(self, image)
		local restScale = 1
		local current = image.Size
		if current.X.Scale > 0 and st.RestSize.X.Scale > 0 then
			restScale = st.RestSize.X.Scale / current.X.Scale
		end
		local paint = color or (if image:IsA("ImageLabel") or image:IsA("ImageButton") then (image :: any).ImageColor3 else Color3.new(1, 1, 1))
		self:Spray(centre, math.max(size.X, size.Y) * restScale * 0.32, drops :: number, paint) -- the preview's S.land
	end
	return st.Serial
end

-- I3: lands with its drops, holds, then dries (unless it landed again meanwhile)
function Ink.Click(self: Ink, image: GuiObject, color: Color3?, drops: number?, hold: number?)
	local serial = self:Land(image, color, drops)
	self._clock:after(hold or WeaponsMotion.T.Press.SplatHold, function()
		local state = self._splats[image]
		if state ~= nil and state.Serial == serial and state.Shown and state.DryAt == nil then
			self:Dry(image)
		end
	end)
end

function Ink.Dry(self: Ink, image: GuiObject, seconds: number?)
	local state = self._splats[image]
	if state == nil or not state.Shown then
		return
	end
	state.DryAt = self._clock.T
	state.DryTime = seconds or WeaponsMotion.Ink.Dry
end

-- at rest at once (no landing)
function Ink.Show(self: Ink, image: GuiObject)
	local state = self._splats[image]
	if state == nil then
		self:Track(image)
		state = self._splats[image]
	end
	local st = state :: SplatState
	st.Serial += 1
	st.Shown = true
	st.LandAt = nil
	st.DryAt = nil
	redraw(st) -- (2026-11-13, round 4 perf, audit client_ui_lobby#33)
end

function Ink.Hide(self: Ink, image: GuiObject)
	local state = self._splats[image]
	if state ~= nil then
		state.Serial += 1
		state.Shown = false
		state.LandAt = nil
		state.DryAt = nil
	end
	image.Visible = false
end

function Ink.IsShown(self: Ink, image: GuiObject): boolean
	local state = self._splats[image]
	return state ~= nil and state.Shown and state.DryAt == nil
end

-- I10: everything dries away within `seconds`
function Ink.Close(self: Ink, seconds: number?)
	for _, state in self._splats do
		if state.Shown and state.DryAt == nil then
			state.DryAt = self._clock.T
			state.DryTime = seconds or WeaponsMotion.Ink.Dry
		end
	end
end

-- the screen's own alpha (close, hand-off): splats and droplets fade with it
function Ink.SetFade(self: Ink, alpha: number)
	self._fade = math.clamp(alpha, 0, 1)
end

local function quadIn(u: number): number
	return u * u
end

function Ink.Step(self: Ink): boolean
	if self._destroyed then
		return false
	end
	local now = self._clock.T
	local fade = self._fade
	local busy = false
	local stamp = InkSplat.Presets.Stamp
	for image, state in self._splats do
		if image.Parent == nil then
			self._splats[image] = nil
			continue
		end
		if not state.Shown then
			if image.Visible then
				image.Visible = false
			end
			continue
		end
		local scale, turn, alpha = 1, 0, 1
		local landAt = state.LandAt
		if landAt ~= nil then
			local t = now - landAt
			local pose = InkSplat.land(t, stamp, state.Sign)
			scale, turn, alpha = pose.Scale, pose.Rotation, pose.Alpha
			if t < InkSplat.landEnd(stamp) then
				busy = true
			end
		end
		local dryAt = state.DryAt
		if dryAt ~= nil then
			local u = math.clamp((now - dryAt) / math.max(state.DryTime, 1e-3), 0, 1)
			local d = quadIn(u)
			scale *= 1 - WeaponsMotion.Ink.DryShrink * d
			alpha *= 1 - d
			if u >= 1 then
				state.Shown = false
				state.DryAt = nil
				image.Visible = false
				continue
			end
			busy = true
		end
		local rest = state.RestSize
		-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) a resting splat was rewritten every frame: Size, Rotation and Visible
		-- are written when they change (only Ink and the binder's layouts write them, and a layout re-Tracks the splat = redraw);
		-- ImageTransparency still every frame (UiScreens.Transitions writes back the transparencies it recorded when a screen
		-- fade ends), through setProperty (no closure per splat)
		if state.DrawnSize ~= rest or state.DrawnScale ~= scale then
			state.DrawnSize, state.DrawnScale = rest, scale
			image.Size = UDim2.new(rest.X.Scale * scale, rest.X.Offset * scale, rest.Y.Scale * scale, rest.Y.Offset * scale)
		end
		local rotation = state.RestRotation + turn
		if state.DrawnRotation ~= rotation then
			state.DrawnRotation = rotation
			image.Rotation = rotation
		end
		pcall(setProperty, image, "ImageTransparency", 1 - (1 - state.BaseT) * alpha * fade)
		local visible = alpha * fade > 0.001
		if state.DrawnVisible ~= visible then
			state.DrawnVisible = visible
			image.Visible = visible
		end
	end
	local list = self._drops
	for index = #list, 1, -1 do
		local item = list[index]
		local frame = item.Frame
		if now >= item.Ends then
			frame.Visible = false
			table.remove(list, index)
			table.insert(self._pool, frame)
			continue
		end
		busy = true
		local pose = InkSplat.drop(now - item.Start, item.Drop, item.Radius, item.Options, item.Pixel)
		if pose == nil then
			frame.Visible = false
			continue
		end
		frame.Position = UDim2.fromOffset(item.Centre.X + pose.X, item.Centre.Y + pose.Y)
		frame.Size = UDim2.fromOffset(math.max(1, pose.Width), math.max(1, pose.Height))
		frame.Rotation = pose.Rotation
		frame.BackgroundTransparency = 1 - pose.Alpha * fade
		local stroke = frame:FindFirstChildOfClass("UIStroke")
		if stroke ~= nil then
			stroke.Transparency = 1 - 0.18 * pose.Alpha * fade
		end
		frame.Visible = pose.Alpha * fade > 0.001
	end
	return busy
end

function Ink.Busy(self: Ink): boolean
	if #self._drops > 0 then
		return true
	end
	local now = self._clock.T
	for _, state in self._splats do
		if state.DryAt ~= nil then
			return true
		end
		if state.LandAt ~= nil and now - (state.LandAt :: number) < InkSplat.landEnd(InkSplat.Presets.Stamp) then
			return true
		end
	end
	return false
end

function Ink.Count(self: Ink): number
	return #self._drops
end

function Ink.Inspect(self: Ink): { [string]: any }
	local shown = {}
	for image, state in self._splats do
		if state.Shown then
			table.insert(shown, image.Name)
		end
	end
	table.sort(shown)
	return { Droplets = #self._drops, Splats = shown, Fade = self._fade }
end

function Ink.Clear(self: Ink)
	for _, item in self._drops do
		item.Frame.Visible = false
		table.insert(self._pool, item.Frame)
	end
	self._drops = {}
	for image, state in self._splats do
		state.Shown = false
		state.DryAt = nil
		state.LandAt = nil
		image.Visible = false
	end
end

function Ink.Destroy(self: Ink)
	if self._destroyed then
		return
	end
	self._destroyed = true
	for _, item in self._drops do
		item.Frame:Destroy()
	end
	for _, frame in self._pool do
		frame:Destroy()
	end
	self._drops = {}
	self._pool = {}
	self._splats = {}
end

return WeaponsMotion
