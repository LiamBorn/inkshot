--!strict
--[[
	InventoryController.Motion — the Inventory screen's motion curves (InkShot Inventory build, helper C1, 2026-10-13;
	PLAN.md §5, ported from the preview: reference/inventory/preview/src/inventory.js + scenes.js + engine.js). Pure: every
	pose is a function of the seconds since its moment started, so the binder (InventoryScreen) only writes properties
	and the specs (Tests/Inventory/InventoryMotion.spec) can sample any instant.

	Entrances run on the InkSplat kit at its TimeScale (4: the user's 1/4 speed); feedback (hover, press, the pop-up,
	views, use) runs at full speed, as the preview does (Kit curves fed age * 4, or the pop-up's age * 2).
	  Motion.land(t, preset, sign?, from?) -> Pose        InkSplat.land with a preset name (Splat/Panel/Stamp/Dot/Wipe)
	  Motion.Entrance                                      the screen's delays (title 0, tabs 0.1 + 0.05 i, panel 0.04,
	                                                       currency 0.16, back 0.24, sections 0.12, footer 0.5 + 0.3 fade)
	  Motion.tileDelay(col, row, section) / wellDelay(col, row)   the tile wave: 0.14 + 0.035 (col + row) (+0.07 for the
	                                                       second section); wells 0.16 + 0.03 (col + row)
	  Motion.TabSwitch                                     a new grid lands 0.12 s after the press at 0.6x delays; the old
	                                                       one dries at 2x (0.32 s): Motion.gridDry(age)
	  Motion.hoverIn(age) / hoverOut(age, from)            0 -> ~1.1 (outBack 2.2, 0.18 s), back in 0.15 s
	  Motion.press(age)                                    0.93 -> 1.06 -> 1 in 0.26 s
	  Motion.wobble(age, amp, freq, damp)                  a damped sine (NEW sticker 9 deg / 2.4 Hz every 3 s; locked
	                                                       OPEN shake 12 px / 7 Hz: lockShake)
	  Motion.newShine(since) / hoverShine(age) / shineOffset(u)   the tile's light band (UIGradient offset)
	  Motion.iconHover(age, amount) -> (bob px, tilt deg)  the hovered tile's icon
	  Motion.countPunch(age) / iconPunch(age, peak?)       x1.35 / x1.2 punches (0.44 s)
	  Motion.popup(age, closeAge?) -> PopupPose            grows from the tile (Panel at 2x from x0.5, position outCubic
	                                                       0.3 s, dim 0 -> 62 % in 0.18 s), dries at 2.2x (dim out 0.2 s)
	  Motion.cardPart(age, delay, preset, sign?, from?)    the card's contents at 2x (header stamps, item splats, rows
	                                                       pop, buttons stamp left to right: Motion.Card delays)
	  Motion.cardFade / oddsFill / bob / raysTurn / glow / sparkle   the card's showcase and odds
	  Motion.throw(k) / cardShake(k) / throwDuration()     OPEN accepted: squash 0.12 s, leap 360 px, card shakes, dries
	  Motion.viewSlide(age, sign) / rowIn(age, index)      VIEW / back: spring 14/s, rows 0.04 s apart
	  Motion.stamp(used) / statusFill(since)               USE: the ACTIVE! stamp (-10 deg), the bar fills in 0.6 s
	  Motion.countTo(from, to, age)                        coins ticking to a new value
	  Motion.Sprays / Motion.Bursts                        droplet and ink-burst settings per moment
	Owner: InkShot Inventory build, helper C1 (reference/inventory/build/C1/CHANGES.md).
]]

local InkSplat = require(script.Parent.Parent.Parent.UI.InkSplat)

export type Pose = InkSplat.Pose
export type PopupPose = { Scale: number, Alpha: number, Move: number, Dim: number, Done: boolean }
export type Spark = { Scale: number, Rotation: number, Alpha: number }
export type Throw = { Scale: number, Lift: number, Bob: boolean }
export type RowPose = { Scale: number, Alpha: number, Slide: number }

local Motion = {}

Motion.Kit = InkSplat

-- The screen's entrance (real seconds after the wipe's reveal; PLAN §5).
Motion.Entrance = table.freeze({
	Title = 0,
	Tabs = 0.1,
	TabStep = 0.05,
	Panel = 0.04,
	Currency = 0.16,
	Back = 0.24,
	Footer = 0.5,
	FooterFade = 0.3,
	Section = 0.12,
	TileBase = 0.14,
	TileStep = 0.035,
	SectionExtra = 0.07,
	WellBase = 0.16,
	WellStep = 0.03,
	Count = 0.16, -- after its tile
	New = 0.12, -- after its count
})

Motion.TabSwitch = table.freeze({ Lead = 0.12, DelayScale = 0.6, DrySpeed = 2 })

-- The pop-up card (full-speed feedback; the kit at 2x).
Motion.Card = table.freeze({
	Lead = 0.08, -- a tile press -> the card starts growing
	Speed = 2,
	Move = 0.3,
	DimIn = 0.18,
	DimOut = 0.2,
	Dim = 0.62,
	DrySpeed = 2.2,
	Title = 0.04,
	Sub = 0.1,
	SubFade = 0.2,
	Item = 0.08,
	Own = 0.2,
	OddsBase = 0.12,
	OddsStep = 0.05,
	FillBase = 0.25,
	FillStep = 0.06,
	FillLength = 0.5,
	Refund = 0.5,
	RefundFade = 0.3,
	Buttons = table.freeze({ 0.16, 0.2, 0.24, 0.28 }),
	Use = 0.2,
	Close = 0.1,
	ContentsTitle = 0.02,
	BackPill = 0.06,
	Turn = 0.5, -- rad/s: the showcase model's slow turn
	UseCloseAfter = 1.54, -- USE: the card closes itself (the preview: 1.6 s after the press)
	NoticeFor = 3,
})

Motion.Throw = table.freeze({ Squash = 0.12, Leap = 0.3, Lift = 360, CloseAfter = 0.32 })

Motion.Hover = table.freeze({
	Lift = 8, -- design px
	Scale = 0.02, -- on top of UiFx's hover 1.04 (the preview: x1.06)
	IconScale = 0.05,
	Shine = 0.55,
	ShineWidth = 0.2,
	ShineStrength = 0.55,
})

Motion.NewShine = table.freeze({ Period = 3, After = 1, Length = 0.6, Width = 0.18, Strength = 0.45 })

-- Droplet sprays (InkSplat.Spray; Radius / Size in 1080p px) and ink bursts (InkSplat.Art.Splats index, size px).
Motion.Sprays = table.freeze({
	Tile = table.freeze({ Count = 6, Radius = 110, Size = { 10, 20 }, Delay = 0.06 }),
	Tab = table.freeze({ Count = 4, Radius = 40, Size = { 7, 13 }, Delay = 0.05 }),
	Button = table.freeze({ Count = 7, Radius = 90, Size = { 9, 18 }, Delay = 0.05 }),
	Use = table.freeze({ Count = 7, Radius = 100, Size = { 9, 18 }, Delay = 0.05 }),
})
Motion.Bursts = table.freeze({
	Tile = table.freeze({ Art = 2, Size = 330 }),
	Button = table.freeze({ Art = 1, Size = 260 }),
	Use = table.freeze({ Art = 1, Size = 300 }),
})

------------------------------------------------------------------------------------------------
-- Easing
------------------------------------------------------------------------------------------------

local function clamp01(x: number): number
	if x ~= x or x < 0 then
		return 0
	elseif x > 1 then
		return 1
	end
	return x
end

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end

local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

local function outBack(u: number, s: number?): number
	local k = s or 1.70158
	return 1 + (k + 1) * (u - 1) ^ 3 + k * (u - 1) ^ 2
end

local function inOutSine(u: number): number
	return -(math.cos(math.pi * u) - 1) / 2
end

Motion.clamp01 = clamp01
Motion.lerp = lerp
Motion.outCubic = outCubic
Motion.outBack = outBack
Motion.inOutSine = inOutSine

------------------------------------------------------------------------------------------------
-- Entrance
------------------------------------------------------------------------------------------------

local REST: Pose = table.freeze({ Scale = 1, Rotation = 0, Alpha = 1 })
Motion.Rest = REST

function Motion.land(t: number, preset: string, sign: number?, from: number?): Pose
	local p = (InkSplat.Presets :: any)[preset]
	if p == nil then
		return REST
	end
	return InkSplat.land(t, p, sign, from)
end

-- Real seconds until a landing of `preset` rests.
function Motion.landEnd(preset: string): number
	local p = (InkSplat.Presets :: any)[preset]
	return if p ~= nil then InkSplat.landEnd(p) else 0
end

function Motion.tileDelay(col: number, row: number, section: number?): number
	local E = Motion.Entrance
	return E.TileBase + E.TileStep * (col + row) + E.SectionExtra * math.max(0, (section or 1) - 1)
end

function Motion.wellDelay(col: number, row: number): number
	local E = Motion.Entrance
	return E.WellBase + E.WellStep * (col + row)
end

function Motion.tabDelay(index: number): number
	return Motion.Entrance.Tabs + Motion.Entrance.TabStep * (index - 1)
end

function Motion.footerAlpha(t: number): number
	return clamp01((t - Motion.Entrance.Footer) / Motion.Entrance.FooterFade)
end

-- The old grid of a tab switch: dries at 2x.
function Motion.gridDry(age: number): Pose
	return InkSplat.dry(age * Motion.TabSwitch.DrySpeed)
end

function Motion.gridDryEnd(): number
	return InkSplat.dryEnd() / Motion.TabSwitch.DrySpeed
end

------------------------------------------------------------------------------------------------
-- Feedback (full speed)
------------------------------------------------------------------------------------------------

function Motion.hoverIn(age: number): number
	return outBack(clamp01(age / 0.18), 2.2)
end

function Motion.hoverOut(age: number, from: number): number
	return from * (1 - outCubic(clamp01(age / 0.15)))
end

Motion.HoverOutEnd = 0.15

function Motion.press(age: number): number
	if age <= 0 or age >= 0.26 then
		return 1
	elseif age < 0.05 then
		return lerp(1, 0.93, outQuart(age / 0.05))
	elseif age < 0.12 then
		return lerp(0.93, 1.06, outQuart((age - 0.05) / 0.07))
	end
	return lerp(1.06, 1, outCubic((age - 0.12) / 0.14))
end

Motion.PressEnd = 0.26

function Motion.wobble(age: number, amp: number, freq: number, damp: number): number
	if age <= 0 then
		return 0
	end
	return amp * math.exp(-damp * age) * math.sin(2 * math.pi * freq * age)
end

-- The NEW sticker's tilt (degrees, added to its -12): a wobble every 3 s after it stamped in.
function Motion.newWobble(since: number): number
	if since <= 0 then
		return 0
	end
	return Motion.wobble(since % Motion.NewShine.Period, 9, 2.4, 3)
end

-- A locked OPEN / a refused press: a damped sideways shake (design px).
function Motion.lockShake(age: number): number
	return Motion.wobble(age, 12, 7, 6)
end

Motion.ShakeEnd = 0.9

-- 0..1 progress of a NEW tile's periodic shine (nil between sweeps): every 3 s, from 1 s after its count stamped.
function Motion.newShine(since: number): number?
	local S = Motion.NewShine
	if since <= S.After then
		return nil
	end
	local k = (since - S.After) % S.Period
	if k > 0 and k < S.Length then
		return k / S.Length
	end
	return nil
end

-- 0..1 progress of the one sweep on hover-enter (nil after it).
function Motion.hoverShine(age: number): number?
	if age < 0 or age >= Motion.Hover.Shine then
		return nil
	end
	return age / Motion.Hover.Shine
end

-- A sweep's progress as a UIGradient X offset (the band crosses from left of the card to right of it).
function Motion.shineOffset(u: number): number
	return lerp(-1.1, 1.1, inOutSine(clamp01(u)))
end

-- The hovered tile's icon: (bob up in design px, tilt in degrees).
function Motion.iconHover(age: number, amount: number): (number, number)
	local k = math.min(1, math.max(0, amount))
	return math.sin(age * math.pi * 2 * 1.1) * 5 * k, math.sin(age * math.pi * 2 * 0.8) * 4 * k
end

function Motion.countPunch(age: number): number
	return InkSplat.punch(age * 2, 1.35)
end

function Motion.iconPunch(age: number, peak: number?): number
	return InkSplat.punch(age * 2, peak or 1.2)
end

function Motion.punchEnd(): number
	return InkSplat.punchEnd() / 2
end

-- A NEW sticker going away (opened / seen): shrinks out in 0.25 s.
function Motion.seenScale(age: number): number
	return 1 - clamp01(age / 0.25)
end

function Motion.burst(age: number): Pose
	return InkSplat.burst(age)
end

function Motion.burstEnd(): number
	return InkSplat.burstEnd()
end

------------------------------------------------------------------------------------------------
-- The pop-up card
------------------------------------------------------------------------------------------------

function Motion.closeEnd(): number
	return math.max(InkSplat.dryEnd() / Motion.Card.DrySpeed, Motion.Card.DimOut)
end

function Motion.popup(age: number, closeAge: number?): PopupPose
	local C = Motion.Card
	local l = InkSplat.land(age * C.Speed, InkSplat.Presets.Panel, 1, 0.5)
	local scale, alpha = l.Scale, l.Alpha
	local dim = clamp01(age / C.DimIn) * C.Dim
	local done = false
	if closeAge ~= nil and closeAge >= 0 then
		local d = InkSplat.dry(closeAge * C.DrySpeed)
		scale *= d.Scale
		alpha *= d.Alpha
		dim = (1 - clamp01(closeAge / C.DimOut)) * C.Dim
		done = closeAge >= Motion.closeEnd()
	end
	return { Scale = scale, Alpha = alpha, Move = outCubic(clamp01(age / C.Move)), Dim = dim, Done = done }
end

-- A part of the card's body, `age` seconds after the view opened: the kit at 2x, `delay` in those 2x seconds.
function Motion.cardPart(age: number, delay: number, preset: string, sign: number?, from: number?): Pose
	return Motion.land(age * Motion.Card.Speed - delay, preset, sign, from)
end

function Motion.cardFade(age: number, delay: number, length: number): number
	return clamp01((age * Motion.Card.Speed - delay) / length)
end

-- The odds bar `index` (1 = Common): 0..1 of its full width.
function Motion.oddsFill(age: number, index: number): number
	local C = Motion.Card
	return outCubic(clamp01((age * C.Speed - C.FillBase - (index - 1) * C.FillStep) / C.FillLength))
end

-- The showcase's idles (t = any running clock).
function Motion.bob(t: number): number
	return math.sin(t * math.pi * 2 * 0.55) * 7
end

function Motion.raysTurn(t: number): number
	return math.deg(t * 0.25)
end

function Motion.glow(t: number): number
	return 0.55 + 0.15 * math.sin(t * 3)
end

function Motion.sparkle(t: number, index: number): Spark
	local phase = (t * 0.7 + (index - 1) * 0.37) % 1
	local a = math.sin(phase * math.pi)
	return { Scale = 0.4 + 0.6 * a, Rotation = phase * 90, Alpha = 0.9 * a }
end

-- OPEN accepted, `k` seconds after: the crate squashes, then leaps up out of the card (Lift in design px).
function Motion.throw(k: number): Throw
	local T = Motion.Throw
	if k <= 0 then
		return { Scale = 1, Lift = 0, Bob = true }
	elseif k < T.Squash then
		return { Scale = 1 - 0.12 * math.sin(math.pi * k / T.Squash), Lift = 0, Bob = true }
	end
	local u = clamp01((k - T.Squash) / T.Leap)
	return { Scale = 1 + 0.3 * u, Lift = T.Lift * outCubic(u), Bob = false }
end

-- The card's sideways shake as the opening goes (design px).
function Motion.cardShake(k: number): number
	if k <= 0 then
		return 0
	end
	return math.sin(k * 90) * 6 * math.max(0, 1 - k / 0.25)
end

function Motion.throwDuration(): number
	return Motion.Throw.CloseAfter + Motion.closeEnd()
end

-- VIEW / back: the new view slides in on a critically damped spring (design px; sign 1 = from the right).
function Motion.viewSlide(age: number, sign: number): number
	if age <= 0 then
		return sign * 120
	end
	return sign * 120 * math.exp(-14 * age) * (1 + 14 * age)
end

-- A contents row `age` seconds after the view opened (index 1-based; only the first 9 are staggered).
function Motion.rowIn(age: number, index: number): RowPose
	local k = age * Motion.Card.Speed - 0.1 - math.min(index - 1, 8) * 0.04
	local l = Motion.land(k, "Dot", 1, 0.6)
	return { Scale = l.Scale, Alpha = l.Alpha, Slide = (1 - outCubic(clamp01(k / 0.3))) * 60 }
end

-- USE: the ACTIVE! / REROLLED! stamp `used` seconds after (rotation includes the stamp's -10 deg).
function Motion.stamp(used: number): Pose
	local l = Motion.land(used * Motion.Card.Speed, "Stamp", -1)
	local fade = 1 - clamp01((used - 1.1) / 0.3)
	return { Scale = l.Scale, Rotation = -10 + l.Rotation, Alpha = l.Alpha * fade }
end

function Motion.statusFill(since: number): number
	return clamp01(since / 0.6)
end

function Motion.countTo(from: number, to: number, age: number, length: number?): number
	return from + (to - from) * outCubic(clamp01(age / (length or 0.6)))
end

return table.freeze(Motion)
