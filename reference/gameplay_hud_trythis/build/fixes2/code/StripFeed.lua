--!strict
--[[
	StripFeed — (2026-10-19, user request: the "Trythis" HUD; reference/gameplay_hud_trythis/PLAN.md §6 K1-K6, D12-D16;
	build/feed/CHANGES.md) the kill feed as the Figma strips (Kill 1 / Kill 2 / Special Ready, 1071:2181 / 2198 / 2215).
	A child of Screens/GameplayScreen, used only where Screen.KillFeed has FeedStyle = "Strip" (StripFeed.enabled);
	without the attribute GameplayScreen keeps today's pills and never builds this.

	Rows are built in code (no template row), in design px of the 1920 x 1080 frame, inside Screen.KillFeed (placed by
	KillFeed's own design rect, so they follow its place and scale): the right edge at x 1889.7, the newest row's top at
	y 217, 33.6 tall, 38.4 apart, plus Screen.KillFeed's LeadInset (design px; GameplayHUDNew writes 52 while the
	right-side Leading! badge shows, else 0; the rows follow it on a critically damped spring). A row:
	  the strip    a white 9-slice picture with its bottom-right corner cut (M0 0 H w V 24.96 L w-8.64 33.6 H0 Z),
	               coloured by a UIGradient (clear -> #2a2c34 @ 0.8 at 0.35 -> #1e2026 @ 0.92), a white 10 % gloss on its
	               top half (the same picture, a vertical UIGradient)
	  a kill       killer · the gun's white sketch (WeaponIcon "Sketch"; a UI/Icons pictogram when there is no model) ·
	               the splat (a 26 x 19 star in the killer's ink, a soft glow) · victim; content right-aligned 15 px from
	               the right edge, the strip starting 89 px left of the killer (its clear end fades in)
	  an event     player · the event words (#c8cad0, 22.1 px), the strip starting 77 px left of the player: "OKKO TIDAL
	               SLAM READY", "FROND TOOK YOUR FLAG" (FeedModel.eventLine; MatchHud -> GameplayScreen:OnFeedEvent)
	Names: FredokaOne 23.4 px since 2026-10-19 (user: the kill feed in the HUD's font; StripFeed.FontName = "Barlow" brings
	back the Figma's Barlow ExtraBold Italic, the Creator Store family 12187372847), their team ink lightened 25 % (a
	cause, "The sea", in grey), a 1.5 px outline in a dark tint of it (UiScale BaseThickness) and a soft shadow 2 px down.
	Looks (D12, the live FeedLook colours): the viewer's splat = a gold strip (#ffe36b -> #ffb31a), dark #1d1230 names and
	gun, a gold glow; the viewer splatted = a red strip (#ff5d67 -> #d41f35), white names; both pop x1.08 (FeedLook.pop,
	about the row's right edge). Screen.KillFeed FeedColors = false (the pills' yellow outline) reads as Normal here.
	Motion (frame-stepped, full speed; the preview's renderFeed): K1 the strip wipes in from the right edge (0.2 s); the
	killer and the gun slide 24 px and fade in (+0.06 / +0.1 s); the splat pops 0 -> 1.3 -> 1 turning from -40 deg
	(0.26 s, +0.14 s); the victim stamps 1.35 -> 1 about its left edge (0.14 s, +0.2 s); an event's words slide (+0.12 s)
	and shimmer once (0.6 s, from +0.27 s); one white shine crosses every new row 0.12 s after it arrives (0.55 s).
	K2 the newest row on top, the others step down 38.4 px on a critically damped spring; a sixth pushes the oldest out.
	K3 a row that leaves (8 s after it arrived, or pushed out) slides 44 px right and fades (0.3 s). K6 hidden while the big
	map is open. A UiScreens fade owns the transparencies while it runs (`still`): positions still move, the
	transparencies are written again when it ends. Reduced motion: rows appear and leave at once.

	StripFeed.enabled(feedFrame?) -> boolean                 the switch (FeedStyle = "Strip")
	StripFeed.new({ Feed, Gui, Store, Root? }) -> StripFeed   rows built at once (Pool, hidden, zero-sized)
	feed:Layout(items, now, animate)                          the FeedModel queue's items, oldest first (kills + events)
	feed:Step(now, dt, still, mapOpen)
	feed:Inspect() -> { Rows (newest first, design px), Inset, InsetTarget, Font, Rect }
	feed:Destroy()
	pure: textWidth, killLayout, eventLayout, rowTop, gunWidth, wipe, slide, splatPop, stamp, exit, sample, sampleColor,
	      window, shineKeys, kindOf
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FeedLook = require(script.Parent.FeedLook)
local WeaponIcon = require(script.Parent.Parent.Parent.WeaponIcon)
local Icons = require(script.Parent.Parent.Parent.Parent.UI.Icons)
local UiScale = require(script.Parent.Parent.Parent.Parent.Parent.Parent.UI.UiScale)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.Parent.UI.UiFx)

local StripFeed = {}
StripFeed.__index = StripFeed

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

------------------------------------------------------------------------------------------------
-- The design (px of the 1920 x 1080 frame)
------------------------------------------------------------------------------------------------

StripFeed.Style = "Strip" -- Screen.KillFeed's FeedStyle
StripFeed.InsetAttribute = "LeadInset" -- Screen.KillFeed's attribute (design px), written by GameplayHUDNew
StripFeed.DesignWidth = 1920
StripFeed.DesignHeight = 1080
StripFeed.Right = 1889.7
StripFeed.Top = 217
StripFeed.Height = 33.6
StripFeed.RowStep = 38.4 -- (not "Step": that is the frame method)
StripFeed.Cut = 8.64
StripFeed.Rows = 5 -- the FeedModel queue GameplayScreen makes for a strip feed
StripFeed.Life = 8
StripFeed.Pool = 7 -- rows built at bind: five shown, two still leaving
StripFeed.NameSize = 23.4
StripFeed.WordsSize = 22.1
StripFeed.NameY = 14.5 -- the names' line centre below the row's top (caps centred like the Figma / preview, measured)
StripFeed.GunY = 16.5
StripFeed.GunHeight = 21
StripFeed.GunMargin = 1.12 -- WeaponIcon frames the model at 1 / 1.12 of its box: the box is 1.12 x the drawn gun
StripFeed.PictogramSize = 23.1 -- a pictogram's square slot (1.1 x the gun's height, as the pills)
StripFeed.SplatBox = Vector2.new(42, 34) -- the splat picture (the preview's 28.8 x 21.6 box + room for its glow)
StripFeed.SplatCentre = Vector2.new(14.4, 16.6) -- from the splat slot's left / the row's top
StripFeed.TextSlack = 1.2 -- a name's box is this much wider than its text (+ 6 px; the text is sized in px, left-aligned)
StripFeed.Outline = 1.5
StripFeed.ShadowDrop = 2
StripFeed.ShadowTransparency = 0.55
StripFeed.Gap = table.freeze({
	Lead = 89, -- the strip's clear end, left of the killer
	AfterKiller = 6.5,
	AfterGun = 8.7,
	Splat = 28.8,
	AfterSplat = 7.5,
	Tail = 15, -- right of the victim
	EventLead = 77,
	AfterName = 8,
	EventTail = 14,
})
StripFeed.Motion = table.freeze({
	Wipe = 0.2,
	Slide = 24,
	SlideTime = 0.2,
	FadeIn = 0.12,
	KillerAt = 0.06,
	GunAt = 0.1,
	SplatAt = 0.14,
	SplatTime = 0.26,
	SplatPeak = 1.3,
	SplatTurn = -40,
	SplatTurnTime = 0.25,
	VictimAt = 0.2,
	StampFrom = 1.35,
	StampTime = 0.14,
	StampFade = 0.06,
	WordsAt = 0.12,
	ShimmerDelay = 0.15,
	ShimmerTime = 0.6,
	ShineDelay = 0.12,
	ShineTime = 0.55,
	ShineWidth = 70,
	ShineAlpha = 0.45,
	ExitSlide = 44,
	ExitTime = 0.3,
	ExitHide = 0.35,
	StepRate = 16, -- 1/s: the step-down spring (critically damped, the preview's k 260 / c 32)
	InsetRate = 13, -- 1/s: the LeadInset spring (the preview's k 170 / c 26)
	Settle = 1, -- s after its arrival every part of a row is at rest
})

local function rgb(hex: string): Color3
	return Color3.fromHex(hex)
end

export type Look = "Normal" | "Mine" | "Died" | "Event"

-- The strips' gradients: { position along the strip, value } (positions are fractions of the row's width).
StripFeed.Looks = table.freeze({
	Normal = table.freeze({
		Colors = { { 0, rgb("#2a2c34") }, { 0.35, rgb("#2a2c34") }, { 1, rgb("#1e2026") } },
		Alphas = { { 0, 0 }, { 0.35, 0.8 }, { 1, 0.92 } },
	}),
	Mine = table.freeze({
		Colors = { { 0, rgb("#ffe36b") }, { 0.35, rgb("#ffe36b") }, { 1, rgb("#ffb31a") } },
		Alphas = { { 0, 0 }, { 0.35, 0.95 }, { 1, 1 } },
		Glow = Color3.fromRGB(255, 200, 60), -- drop-shadow(0 0 6px rgba(255, 200, 60, 0.7))
		GlowAlpha = 0.7,
	}),
	Died = table.freeze({
		Colors = { { 0, rgb("#ff5d67") }, { 0.35, rgb("#ff5d67") }, { 1, rgb("#d41f35") } },
		Alphas = { { 0, 0 }, { 0.35, 0.95 }, { 1, 1 } },
	}),
})
-- The names' looks on the gold / red strips and the event words (team-ink names: StripFeed.nameLook)
StripFeed.Names = table.freeze({
	Mine = table.freeze({ Color = rgb("#1d1230"), Stroke = Color3.fromRGB(255, 240, 190), StrokeTransparency = 0.45, Shadow = false }),
	Died = table.freeze({ Color = WHITE, Stroke = Color3.fromRGB(60, 4, 12), StrokeTransparency = 0.4, Shadow = true }),
	Words = table.freeze({ Color = rgb("#c8cad0"), Stroke = Color3.fromRGB(10, 10, 16), StrokeTransparency = 0.45, Shadow = true }),
})
StripFeed.NameLighten = 0.25 -- a team-ink name: the ink lightened (as the pills)
StripFeed.NameTint = 0.78 -- its outline: the ink darkened this much
StripFeed.NameStrokeTransparency = 0.45
StripFeed.Cause = Color3.fromRGB(196, 196, 206) -- a splat nobody caused ("The sea"), as the pills
StripFeed.Gloss = 0.1 -- white at the strip's top, gone at half its height

-- (2026-10-19) uploaded from build/feed/art (render_art.py): all white, tinted here
StripFeed.Art = table.freeze({
	Strip = "rbxassetid://119307115892048", -- 64 x 135: the strip (9-slice: the right 40 px column holds the cut corner)
	Glow = "rbxassetid://75578812110403", -- 104 x 215: its glow (blur 3 design px; no left end)
	Splat = "rbxassetid://114522311361704", -- 168 x 136: the star splat + two dots, its glow at half alpha
})
local SRC = 135 / 33.6 -- strip / glow picture px per design px
-- 9-slice centres: the cut corner sits in a CORNER region (bottom right). (2026-10-19, measured in Studio) Roblox draws
-- an edge region without the shape it has along its stretch axis: with the centre spanning the full height the corner
-- came out square.
local STRIP_SLICE = Rect.new(0, 0, 24, 99)
local GLOW_SLICE = Rect.new(0, 40, 24, 140)
local GLOW_MARGIN = 40 / SRC -- design px of glow around the strip (right, top, bottom)

------------------------------------------------------------------------------------------------
-- Fonts (D16) and text widths
------------------------------------------------------------------------------------------------

StripFeed.FontAsset = "rbxassetid://12187372847" -- Barlow (Creator Store font family by Roblox; native ExtraBold Italic)
-- (user 2026-10-19: "change the font of the kill feed to match the font on all the other fonts on the HUD") FredokaOne,
-- the HUD's font; "Barlow" (the Figma's ExtraBold Italic) still works here
StripFeed.FontName = "FredokaOne" -- the font new feeds start with

-- Advance widths at 100 px for ASCII 32 .. 126, measured in Studio (TextService:GetTextBoundsAsync, "H" .. c .. "H"
-- minus "HH", 2026-10-19): a name's width is their sum (within 2 % of the measured bounds; kerning left out).
local ADVANCE: { [string]: { number } } = {
	Barlow = {
		16.5, 28.5, 32, 56.5, 47, 66.5, 58.5, 14.5, 30.5, 30.5, 32.5, 39, 21.5, 33.5, 21.5, 40.5,
		46.5, 29, 46, 44.5, 50.5, 44.5, 44.5, 41, 44.5, 43.5, 30.5, 26, 39, 39, 39, 44,
		66.5, 56.5, 50, 49.5, 50, 47, 45, 49.5, 50.5, 21.5, 47.5, 51.5, 46.5, 58, 54, 50.5,
		48.5, 48.5, 50, 48.5, 48, 50.5, 51.5, 73.5, 52.5, 51.5, 45.5, 35, 40.5, 35, 39, 43.5,
		20, 46.5, 46.5, 44, 46.5, 44.5, 32.5, 45.5, 44.5, 20.5, 21, 44, 20.5, 68.5, 44.5, 45.5,
		46.5, 46.5, 31.5, 41.5, 31.5, 44.5, 43.5, 65.5, 45.5, 42, 38, 32.5, 17.5, 32.5, 44.5,
	},
	FredokaOne = {
		21, 22, 35.5, 62, 39.5, 69.5, 62, 17.5, 32, 32, 42, 44, 20, 36, 19.5, 43.5,
		50.5, 34, 50.5, 50.5, 49, 44, 46.5, 46.5, 48.5, 46.5, 20, 19.5, 52, 39.5, 52, 42.5,
		75.5, 63.5, 53.5, 56.5, 58.5, 53, 53, 59.5, 58, 21.5, 45.5, 53, 49, 72.5, 60, 64.5,
		52.5, 69, 52.5, 48.5, 60.5, 60.5, 65, 83, 61.5, 57, 53.5, 29, 44, 29, 43.5, 68.5,
		40, 49.5, 49, 43, 49.5, 47.5, 37.5, 48.5, 50.5, 21, 21, 44.5, 27, 70.5, 50.5, 50,
		48.5, 48.5, 38, 40.5, 37.5, 50.5, 53, 66, 47, 50, 48.5, 31.5, 18, 31.5, 54,
	},
}
local AVERAGE: { [string]: number } = { Barlow = 46, FredokaOne = 51.5 } -- a letter outside ASCII

function StripFeed.fontFace(name: string?): Font
	if name == "FredokaOne" then
		return Font.fromName("FredokaOne")
	end
	return Font.new(StripFeed.FontAsset, Enum.FontWeight.ExtraBold, Enum.FontStyle.Italic)
end

-- `text`'s width in design px at `size` (pure).
function StripFeed.textWidth(text: string, size: number, font: string?): number
	local name = if font == "FredokaOne" then "FredokaOne" else "Barlow"
	local advance = ADVANCE[name]
	local average = AVERAGE[name]
	local total = 0
	local ok = pcall(function()
		for _, code in utf8.codes(text) do
			total += if code >= 32 and code <= 126 then advance[code - 31] else average
		end
	end)
	if not ok then
		total = #text * average
	end
	return total * size / 100
end

------------------------------------------------------------------------------------------------
-- Layout (pure)
------------------------------------------------------------------------------------------------

-- A kill row's width and parts from the names' and the gun's widths (design px; x from the strip's left end).
function StripFeed.killLayout(killerWidth: number, gunWidth: number, victimWidth: number): { [string]: number }
	local gap = StripFeed.Gap
	local killerX = gap.Lead
	local gunX = killerX + killerWidth + gap.AfterKiller
	local splatX = gunX + gunWidth + gap.AfterGun
	local victimX = splatX + gap.Splat + gap.AfterSplat
	return {
		Width = victimX + victimWidth + gap.Tail,
		KillerX = killerX,
		GunX = gunX,
		SplatX = splatX,
		VictimX = victimX,
	}
end

-- An event row's width and parts from the player's and the words' widths.
function StripFeed.eventLayout(nameWidth: number, wordsWidth: number): { [string]: number }
	local gap = StripFeed.Gap
	local nameX = gap.EventLead
	local wordsX = nameX + nameWidth + gap.AfterName
	return { Width = wordsX + wordsWidth + gap.EventTail, NameX = nameX, WordsX = wordsX }
end

-- The top of the row in `slot` (0 = the newest) with the feed `inset` design px lower.
function StripFeed.rowTop(slot: number, inset: number?): number
	return StripFeed.Top + slot * StripFeed.RowStep + (inset or 0)
end

local ratios: { [string]: number } = {}

-- The gun's slot width: the model's side view (its bounding box's length / height, ReplicatedStorage.WeaponModels) at
-- GunHeight; nil without a model.
function StripFeed.gunWidth(modelId: string?): number?
	if modelId == nil or modelId == "" or not WeaponIcon.HasModel(modelId) then
		return nil
	end
	local ratio = ratios[modelId :: string]
	if ratio == nil then
		local folder = ReplicatedStorage:FindFirstChild("WeaponModels")
		local model = if folder ~= nil then folder:FindFirstChild(modelId :: string) else nil
		ratio = 2
		if model ~= nil and model:IsA("Model") then
			local ok, _, size = pcall(function()
				return (model :: Model):GetBoundingBox()
			end)
			if ok and typeof(size) == "Vector3" and size.Y > 0 then
				ratio = math.clamp(size.Z / size.Y, 0.5, 3.4)
			end
		end
		ratios[modelId :: string] = ratio
	end
	return StripFeed.GunHeight * (ratio :: number)
end

-- A feed item's look: an event row is Normal-looking ("Event"); a kill takes FeedLook's kind (Off reads as Normal).
function StripFeed.kindOf(item: { [string]: any }, localId: number?): Look
	if item.Event ~= nil then
		return "Event"
	end
	local kind = FeedLook.kindOf(item, localId, true)
	return if kind == "Mine" or kind == "Died" then kind else "Normal"
end

------------------------------------------------------------------------------------------------
-- Curves (pure; t = seconds since the part's start)
------------------------------------------------------------------------------------------------

local function clamp01(x: number): number
	if x ~= x then
		return 0
	end
	return math.clamp(x, 0, 1)
end

local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

-- How much of the strip shows, from its right edge (0 .. 1).
function StripFeed.wipe(t: number): number
	return outCubic(clamp01(t / StripFeed.Motion.Wipe))
end

-- A sliding part: its opacity and how far right of its place it still is (design px).
function StripFeed.slide(t: number): (number, number)
	local m = StripFeed.Motion
	return clamp01(t / m.FadeIn), m.Slide * (1 - outCubic(clamp01(t / m.SlideTime)))
end

-- The splat icon: its scale (0 -> 1.3 -> 1), its turn (-40 deg -> 0) and whether it shows.
function StripFeed.splatPop(t: number): (number, number, boolean)
	local m = StripFeed.Motion
	if not (t > 0) then
		return 0, m.SplatTurn, false
	end
	local u = t / m.SplatTime
	local scale: number
	if u >= 1 then
		scale = 1
	elseif u < 0.55 then
		scale = lerp(0, m.SplatPeak, outQuart(u / 0.55))
	else
		scale = lerp(m.SplatPeak, 1, outCubic((u - 0.55) / 0.45))
	end
	return scale, m.SplatTurn * (1 - outCubic(clamp01(t / m.SplatTurnTime))), true
end

-- The victim's stamp: its opacity and scale (1.35 -> 1).
function StripFeed.stamp(t: number): (number, number)
	local m = StripFeed.Motion
	if not (t > 0) then
		return 0, m.StampFrom
	end
	return clamp01(t / m.StampFade), lerp(m.StampFrom, 1, outCubic(clamp01(t / m.StampTime)))
end

-- A leaving row: 0 .. 1 (it slides ExitSlide px right and fades by this much).
function StripFeed.exit(t: number): number
	return outCubic(clamp01(t / StripFeed.Motion.ExitTime))
end

-- One critically damped spring step toward `target` (exact for any dt; no overshoot). Same as GameplayScreen.feedSpring.
local function spring(x: number, v: number, target: number, rate: number, dt: number): (number, number)
	local delta = x - target
	local decay = math.exp(-rate * dt)
	local push = (v + rate * delta) * dt
	return target + (delta + push) * decay, (v - rate * push) * decay
end
StripFeed.spring = spring

------------------------------------------------------------------------------------------------
-- Gradients (pure)
------------------------------------------------------------------------------------------------

-- The stops' value at `u` (linear between them; the end values outside).
function StripFeed.sample(stops: { { any } }, u: number): number
	local first = stops[1]
	if u <= first[1] then
		return first[2]
	end
	for index = 2, #stops do
		local a, b = stops[index - 1], stops[index]
		if u <= b[1] then
			local span = b[1] - a[1]
			return a[2] + (b[2] - a[2]) * (if span > 0 then (u - a[1]) / span else 1)
		end
	end
	return stops[#stops][2]
end

function StripFeed.sampleColor(stops: { { any } }, u: number): Color3
	local first = stops[1]
	if u <= first[1] then
		return first[2]
	end
	for index = 2, #stops do
		local a, b = stops[index - 1], stops[index]
		if u <= b[1] then
			local span = b[1] - a[1]
			local k = if span > 0 then (u - a[1]) / span else 1
			if k >= 1 - 1e-9 then
				return b[2] -- a stop's own colour exactly (no Lerp rounding)
			end
			return (a[2] :: Color3):Lerp(b[2] :: Color3, k)
		end
	end
	return stops[#stops][2]
end

-- Where to put keypoints when the stops are seen through the window [a, b] of the strip: 0, the stops inside, 1.
function StripFeed.window(stops: { { any } }, a: number, b: number): { number }
	local points = { 0 }
	if b - a > 1e-6 then
		for _, stop in stops do
			local t = (stop[1] - a) / (b - a)
			if t > 1e-3 and t < 1 - 1e-3 then
				table.insert(points, t)
			end
		end
	end
	table.insert(points, 1)
	return points
end

local function colors(stops: { { any } }, a: number, b: number): ColorSequence
	local keys = {}
	for _, t in StripFeed.window(stops, a, b) do
		table.insert(keys, ColorSequenceKeypoint.new(t, StripFeed.sampleColor(stops, a + t * (b - a))))
	end
	return ColorSequence.new(keys)
end

local function alphas(stops: { { any } }, a: number, b: number, gain: number): NumberSequence
	local keys = {}
	for _, t in StripFeed.window(stops, a, b) do
		table.insert(keys, NumberSequenceKeypoint.new(t, 1 - clamp01(StripFeed.sample(stops, a + t * (b - a)) * gain)))
	end
	return NumberSequence.new(keys)
end

-- The shine band seen through [a, b] (row px) while it sits at [left, left + width] at `strength` (0 .. 1): its
-- transparency keypoints over the visible part (a triangle: clear -> ShineAlpha white at its middle -> clear).
function StripFeed.shineKeys(left: number, width: number, a: number, b: number, strength: number): { { number } }
	local peak = StripFeed.Motion.ShineAlpha * strength
	local function at(x: number): number
		local u = clamp01((x - left) / width)
		return 1 - peak * (1 - math.abs(2 * u - 1))
	end
	local keys = { { 0, at(a) } }
	local middle = left + width / 2
	if b - a > 1e-6 then
		local t = (middle - a) / (b - a)
		if t > 1e-3 and t < 1 - 1e-3 then
			table.insert(keys, { t, at(middle) })
		end
	end
	table.insert(keys, { 1, at(b) })
	return keys
end

------------------------------------------------------------------------------------------------
-- Building
------------------------------------------------------------------------------------------------

type NameSet = {
	Frame: Frame,
	Text: TextLabel,
	Shadow: TextLabel,
	Stroke: UIStroke,
	ShadowStroke: UIStroke,
	Scale: UIScale,
	Shimmer: TextLabel?,
	ShimmerGradient: UIGradient?,
	-- the look last given
	StrokeBase: number,
	ShadowOn: boolean,
	Width: number, -- the box (design px)
	Height: number,
}

type Row = {
	Index: number,
	Frame: Frame,
	Pop: UIScale,
	Glow: ImageLabel,
	GlowGradient: UIGradient,
	Body: ImageLabel,
	BodyGradient: UIGradient,
	Gloss: ImageLabel,
	Shine: Frame,
	ShineGradient: UIGradient,
	Gun: Frame,
	Pictogram: Frame,
	PictogramIcon: Frame?,
	Splat: ImageLabel,
	SplatScale: UIScale,
	Killer: NameSet,
	Victim: NameSet,
	-- what it shows
	ItemId: number?,
	Kind: "Kill" | "Event",
	Look: Look,
	Drawn: string,
	Width: number,
	Parts: { [string]: number },
	KillerWidth: number,
	VictimWidth: number,
	GunWidth: number,
	ModelId: string?,
	IconColor: Color3,
	IconTransparency: number,
	-- motion
	At: number, -- when its item arrived (-inf: drawn at rest)
	Slot: number,
	Y: number, -- its top without the inset (design px)
	VY: number,
	LeaveAt: number?,
	Resting: boolean, -- written at rest (skipped until something moves)
	AlphaDirty: boolean, -- transparencies to write again (a UiScreens fade held them)
	GradientX: number, -- the wipe edge the strip's gradients were last written for (design px; -1: write them)
}

local function newScale(parent: Instance, name: string): UIScale
	local scale = Instance.new("UIScale")
	scale.Name = name
	scale.Parent = parent
	return scale
end

local function stripImage(name: string, image: string, slice: Rect, z: number, parent: Instance): (ImageLabel, UIGradient)
	local label = Instance.new("ImageLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Image = image
	label.ScaleType = Enum.ScaleType.Slice
	label.SliceCenter = slice
	label.SliceScale = 1 / SRC -- at 1080 p; Step keeps it at the screen's scale
	label.ZIndex = z
	label.Active = false
	label.Size = UDim2.fromScale(0, 0)
	local gradient = Instance.new("UIGradient")
	gradient.Parent = label
	label.Parent = parent
	return label, gradient
end

local function nameSet(name: string, z: number, parent: Instance, face: Font, shimmer: boolean): NameSet
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.ZIndex = z
	frame.Size = UDim2.fromScale(0, 0)
	local labels: { TextLabel } = {}
	local strokes: { UIStroke } = {}
	for index, labelName in { "Shadow", "Text" } do
		local label = Instance.new("TextLabel")
		label.Name = labelName
		label.BackgroundTransparency = 1
		label.BorderSizePixel = 0
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Size = UDim2.fromScale(1, 1)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.FontFace = face
		label.Text = ""
		label.TextSize = StripFeed.NameSize -- px: StripFeed keeps it at the design size x the screen's scale
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextYAlignment = Enum.TextYAlignment.Center
		label.TextColor3 = if index == 1 then BLACK else WHITE
		label.ZIndex = index
		label.Active = false
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		stroke.LineJoinMode = Enum.LineJoinMode.Round
		stroke.Thickness = StripFeed.Outline
		stroke:SetAttribute("BaseThickness", StripFeed.Outline) -- UiScale keeps it at the screen's scale
		stroke.Color = BLACK
		stroke.Parent = label
		label.Parent = frame
		table.insert(labels, label)
		table.insert(strokes, stroke)
	end
	local shimmerLabel: TextLabel? = nil
	local shimmerGradient: UIGradient? = nil
	if shimmer then
		local label = Instance.new("TextLabel")
		label.Name = "Shimmer"
		label.BackgroundTransparency = 1
		label.BorderSizePixel = 0
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Size = UDim2.fromScale(1, 1)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.FontFace = face
		label.Text = ""
		label.TextSize = StripFeed.NameSize
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextYAlignment = Enum.TextYAlignment.Center
		label.TextColor3 = WHITE
		label.ZIndex = 3
		label.Visible = false
		label.Active = false
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 10 -- the preview's 100 deg mask: a band leaning a little
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(0.8, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Offset = Vector2.new(-1, 0)
		gradient.Parent = label
		label.Parent = frame
		shimmerLabel, shimmerGradient = label, gradient
	end
	frame.Parent = parent
	return {
		Frame = frame,
		Shadow = labels[1],
		Text = labels[2],
		ShadowStroke = strokes[1],
		Stroke = strokes[2],
		Scale = newScale(frame, "Stamp"),
		Shimmer = shimmerLabel,
		ShimmerGradient = shimmerGradient,
		StrokeBase = 0,
		ShadowOn = true,
		Width = 0,
		Height = StripFeed.NameSize,
	}
end

local function buildRow(index: number, parent: Instance, face: Font): Row
	local frame = Instance.new("Frame")
	frame.Name = "Strip" .. index
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromScale(0, 0) -- unused rows take no room (HudGeometry, the touch layout's checks)
	frame.Visible = false
	frame.ZIndex = 2
	local pop = newScale(frame, "FeedPop")
	local glow, glowGradient = stripImage("Glow", StripFeed.Art.Glow, GLOW_SLICE, 1, frame)
	glow.Visible = false
	local body, bodyGradient = stripImage("Body", StripFeed.Art.Strip, STRIP_SLICE, 2, frame)
	local gloss, glossGradient = stripImage("Gloss", StripFeed.Art.Strip, STRIP_SLICE, 3, frame)
	glossGradient.Rotation = 90
	glossGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1 - StripFeed.Gloss),
		NumberSequenceKeypoint.new(0.5, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.BackgroundColor3 = WHITE
	shine.BackgroundTransparency = 0
	shine.BorderSizePixel = 0
	shine.AnchorPoint = Vector2.new(0.5, 0.5)
	shine.ZIndex = 4
	shine.Visible = false
	shine.Size = UDim2.fromScale(0, 0)
	local shineGradient = Instance.new("UIGradient")
	shineGradient.Parent = shine
	shine.Parent = frame
	local gun = Instance.new("Frame")
	gun.Name = "Gun"
	gun.BackgroundTransparency = 1
	gun.BorderSizePixel = 0
	gun.AnchorPoint = Vector2.new(0.5, 0.5)
	gun.ZIndex = 5
	gun.Size = UDim2.fromScale(0, 0)
	gun.Parent = frame
	local pictogram = Instance.new("Frame")
	pictogram.Name = "Pictogram"
	pictogram.BackgroundTransparency = 1
	pictogram.BorderSizePixel = 0
	pictogram.AnchorPoint = Vector2.new(0.5, 0.5)
	pictogram.ZIndex = 5
	pictogram.Visible = false
	pictogram.Size = UDim2.fromScale(0, 0)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1
	ratio.Parent = pictogram
	local icon: Frame? = nil
	local ok, made = pcall(Icons.create, pictogram, "Skull", WHITE, rgb("#1e2026"), { ZIndex = 5 } :: any)
	if ok then
		icon = made
	end
	pictogram.Parent = frame
	local splat = Instance.new("ImageLabel")
	splat.Name = "Splat"
	splat.BackgroundTransparency = 1
	splat.BorderSizePixel = 0
	splat.AnchorPoint = Vector2.new(0.5, 0.5)
	splat.Image = StripFeed.Art.Splat
	splat.ZIndex = 5
	splat.Visible = false
	splat.Active = false
	splat.Size = UDim2.fromScale(0, 0)
	local splatScale = newScale(splat, "Pop")
	splat.Parent = frame
	local killer = nameSet("Killer", 6, frame, face, false)
	local victim = nameSet("Victim", 6, frame, face, true)
	frame.Parent = parent
	return {
		Index = index,
		Frame = frame,
		Pop = pop,
		Glow = glow,
		GlowGradient = glowGradient,
		Body = body,
		BodyGradient = bodyGradient,
		Gloss = gloss,
		Shine = shine,
		ShineGradient = shineGradient,
		Gun = gun,
		Pictogram = pictogram,
		PictogramIcon = icon,
		Splat = splat,
		SplatScale = splatScale,
		Killer = killer,
		Victim = victim,
		ItemId = nil,
		Kind = "Kill",
		Look = "Normal",
		Drawn = "",
		Width = 0,
		Parts = {},
		KillerWidth = 0,
		VictimWidth = 0,
		GunWidth = 0,
		ModelId = nil,
		IconColor = WHITE,
		IconTransparency = 0,
		At = -math.huge,
		Slot = 0,
		Y = StripFeed.Top,
		VY = 0,
		LeaveAt = nil,
		Resting = false,
		AlphaDirty = true,
		GradientX = -1,
	}
end

------------------------------------------------------------------------------------------------
-- The feed
------------------------------------------------------------------------------------------------

export type Options = {
	Feed: GuiObject, -- Screen.KillFeed (FeedStyle = "Strip")
	Gui: ScreenGui,
	Store: any, -- MatchHud's Store (TeamColor, Player.CombatantId)
	Root: Instance?, -- the screen's root (Screen); default Gui.Screen
}

type Fields = {
	_feed: GuiObject,
	_gui: ScreenGui,
	_store: any,
	_rect: { X: number, Y: number, W: number, H: number }, -- KillFeed's design rect
	_rows: { Row },
	_font: string,
	_face: Font,
	_inset: number,
	_insetV: number,
	_insetTarget: number,
	_slice: number, -- the SliceScale written
	_scale: number, -- screen px per design px (KillFeed's AbsoluteSize; UiScale's factor while it has none)
	_mapOpen: boolean,
	_destroyed: boolean,
	_hidden: { GuiObject }, -- the template rows (Kill1 / Kill2) kept hidden
}

export type StripFeed = typeof(setmetatable({} :: Fields, StripFeed))

-- The switch: Screen.KillFeed's FeedStyle is "Strip".
function StripFeed.enabled(feedFrame: Instance?): boolean
	return feedFrame ~= nil and feedFrame:GetAttribute("FeedStyle") == StripFeed.Style
end

local function axis(dim: UDim, parent: number): number
	return dim.Scale * parent + dim.Offset
end

-- `part`'s rect in design px: its Scale / Offset sizes down from the screen's root (DesignWidth x DesignHeight).
function StripFeed.designRect(part: GuiObject, root: Instance, width: number, height: number): { X: number, Y: number, W: number, H: number }
	local chain: { GuiObject } = {}
	local node: Instance? = part
	while node ~= nil and node ~= root and node:IsA("GuiObject") do
		table.insert(chain, 1, node :: GuiObject)
		node = (node :: Instance).Parent
	end
	local x, y, w, h = 0, 0, width, height
	for _, link in chain do
		local sw, sh = axis(link.Size.X, w), axis(link.Size.Y, h)
		x, y = x + axis(link.Position.X, w) - link.AnchorPoint.X * sw, y + axis(link.Position.Y, h) - link.AnchorPoint.Y * sh
		w, h = sw, sh
	end
	return { X = x, Y = y, W = w, H = h }
end

function StripFeed.new(options: Options): StripFeed
	local feedFrame = options.Feed
	local gui = options.Gui
	local root = options.Root or gui:FindFirstChild("Screen") or gui
	local dw = gui:GetAttribute("DesignWidth")
	local dh = gui:GetAttribute("DesignHeight")
	local width = if type(dw) == "number" and dw > 0 then dw else StripFeed.DesignWidth
	local height = if type(dh) == "number" and dh > 0 then dh else StripFeed.DesignHeight
	local rect = StripFeed.designRect(feedFrame, root, width, height)
	if not (rect.W > 1 and rect.H > 1) then
		rect = { X = 0, Y = 0, W = width, H = height } -- a degenerate box: rows placed as if it were the frame
	end
	local font = StripFeed.FontName
	local face = StripFeed.fontFace(font)
	local fields: Fields = {
		_feed = feedFrame,
		_gui = gui,
		_store = options.Store,
		_rect = rect,
		_rows = {},
		_font = font,
		_face = face,
		_inset = 0,
		_insetV = 0,
		_insetTarget = 0,
		_slice = 1 / SRC,
		_scale = UiScale.FactorOf(gui),
		_mapOpen = false,
		_destroyed = false,
		_hidden = {},
	}
	local self = setmetatable(fields, StripFeed)
	-- the template rows of the pills (a template that kept them) stay hidden: rows are built here
	for _, name in { "Kill1", "Kill2" } do
		local old = feedFrame:FindFirstChild(name)
		if old ~= nil and old:IsA("GuiObject") then
			old.Visible = false
			table.insert(self._hidden, old)
		end
	end
	for index = 1, StripFeed.Pool do
		table.insert(self._rows, buildRow(index, feedFrame, face))
	end
	local initial = feedFrame:GetAttribute(StripFeed.InsetAttribute)
	if type(initial) == "number" and initial == initial then
		self._inset, self._insetTarget = initial, initial
	end
	-- (D16) Barlow ExtraBold Italic when Roblox can load it (the check also loads it); else FredokaOne
	task.spawn(function()
		local ok = pcall(function()
			local params = Instance.new("GetTextBoundsParams")
			params.Text = "VEXA"
			params.Font = face
			params.Size = StripFeed.NameSize
			params.Width = 1000
			game:GetService("TextService"):GetTextBoundsAsync(params)
		end)
		if not ok and not self._destroyed and self._font == "Barlow" then
			self:SetFont("FredokaOne")
		end
	end)
	return self
end

-- The names' font ("Barlow" / "FredokaOne"); rows drawn from now on are laid out for it.
function StripFeed.SetFont(self: StripFeed, font: string)
	self._font = if font == "FredokaOne" then "FredokaOne" else "Barlow"
	self._face = StripFeed.fontFace(self._font)
	for _, row in self._rows do
		for _, set in { row.Killer, row.Victim } do
			set.Text.FontFace = self._face
			set.Shadow.FontFace = self._face
			if set.Shimmer ~= nil then
				(set.Shimmer :: TextLabel).FontFace = self._face
			end
		end
	end
end

local function rowFor(self: StripFeed, itemId: number): Row?
	for _, row in self._rows do
		if row.ItemId == itemId then
			return row
		end
	end
	return nil
end

local function lighten(color: Color3, amount: number): Color3
	return color:Lerp(WHITE, amount)
end

local function teamInk(self: StripFeed, teamId: number): Color3
	local store = self._store
	if store ~= nil and type(store.TeamColor) == "function" then
		local ok, color = pcall(store.TeamColor, store, teamId)
		if ok and typeof(color) == "Color3" then
			return color
		end
	end
	return StripFeed.Cause
end

-- A name's look: its text, outline and shadow.
local function setLook(set: NameSet, color: Color3, stroke: Color3, strokeTransparency: number, shadow: boolean)
	set.Text.TextColor3 = color
	set.Stroke.Color = stroke
	set.StrokeBase = strokeTransparency
	set.ShadowOn = shadow
	set.Shadow.Visible = shadow
end

-- The team-ink look of a name (nil team: a cause, in grey).
local function inkLook(self: StripFeed, set: NameSet, teamId: number?, hasTeam: boolean)
	local ink = if hasTeam and teamId ~= nil and teamId > 0 then teamInk(self, teamId) else StripFeed.Cause
	local color = if hasTeam and teamId ~= nil and teamId > 0 then lighten(ink, StripFeed.NameLighten) else StripFeed.Cause
	setLook(set, color, ink:Lerp(BLACK, StripFeed.NameTint), StripFeed.NameStrokeTransparency, true)
end

-- A name's text size in screen px: its design size x the screen's scale (Roblox draws at most 100 px).
function StripFeed.textPixels(size: number, scale: number): number
	return math.clamp(math.round(size * (if scale > 0 and scale == scale then scale else 1)), 1, 100)
end

local function sizeText(set: NameSet, scale: number)
	local px = StripFeed.textPixels(set.Height, scale)
	if set.Text.TextSize ~= px then
		set.Text.TextSize = px
		set.Shadow.TextSize = px
		if set.Shimmer ~= nil then
			(set.Shimmer :: TextLabel).TextSize = px
		end
	end
end

local function setText(set: NameSet, text: string, size: number, width: number)
	set.Text.Text = text
	set.Shadow.Text = text
	if set.Shimmer ~= nil then
		(set.Shimmer :: TextLabel).Text = text
	end
	set.Height = size
	set.Width = width * StripFeed.TextSlack + 6
	set.Shadow.Position = UDim2.fromScale(0.5, 0.5 + StripFeed.ShadowDrop / size)
end

local function applyStroke(self: StripFeed, set: NameSet)
	local factor = UiScale.FactorOf(self._gui)
	UiScale.Apply(set.Stroke, factor)
	UiScale.Apply(set.ShadowStroke, factor)
end

-- What a row shows (a kill or an event), its look and its layout.
local function drawRow(self: StripFeed, row: Row, item: { [string]: any })
	local store = self._store
	local localId = if store ~= nil and type(store.Player) == "table" then store.Player.CombatantId else nil
	local look = StripFeed.kindOf(item, localId)
	row.Look = look
	local font = self._font
	local event = item.Event
	if event ~= nil then
		row.Kind = "Event"
		local name = tostring(item.KillerName or "")
		local words = tostring(event.Text or "")
		local nameWidth = StripFeed.textWidth(name, StripFeed.NameSize, font)
		local wordsWidth = StripFeed.textWidth(words, StripFeed.WordsSize, font)
		row.Parts = StripFeed.eventLayout(nameWidth, wordsWidth)
		row.KillerWidth, row.VictimWidth, row.GunWidth = nameWidth, wordsWidth, 0
		setText(row.Killer, name, StripFeed.NameSize, nameWidth)
		setText(row.Victim, words, StripFeed.WordsSize, wordsWidth)
		inkLook(self, row.Killer, item.KillerTeam, item.HasKiller ~= false)
		local wordsLook = StripFeed.Names.Words
		setLook(row.Victim, wordsLook.Color, wordsLook.Stroke, wordsLook.StrokeTransparency, wordsLook.Shadow)
		row.ModelId = nil
		WeaponIcon.Clear(row.Gun)
		row.Pictogram.Visible = false
		row.Splat.Visible = false
		row.Drawn = name .. " " .. words
	else
		row.Kind = "Kill"
		local killerName = tostring(item.KillerName or "")
		local victimName = tostring(item.VictimName or "")
		local killerWidth = StripFeed.textWidth(killerName, StripFeed.NameSize, font)
		local victimWidth = StripFeed.textWidth(victimName, StripFeed.NameSize, font)
		local modelId: string? = item.ModelId
		local gunWidth = StripFeed.gunWidth(modelId)
		local iconColor, iconTransparency = FeedLook.iconColor(if look == "Mine" then "Mine" else "Normal")
		row.IconColor, row.IconTransparency = iconColor, iconTransparency
		local strip = (StripFeed.Looks :: any)[if look == "Event" then "Normal" else look]
		local hole = StripFeed.sampleColor(strip.Colors, 1)
		local iconKey: string
		if gunWidth ~= nil and WeaponIcon.Set(row.Gun, modelId, Vector2.one, "Sketch") then
			row.ModelId = modelId
			WeaponIcon.SetTint(row.Gun, iconColor, 1)
			row.Pictogram.Visible = false
			iconKey = modelId :: string
		else
			gunWidth = StripFeed.PictogramSize
			row.ModelId = nil
			WeaponIcon.Clear(row.Gun)
			local icon = row.PictogramIcon
			local pictogram = tostring(item.Pictogram or "Skull")
			if icon ~= nil then
				pcall(Icons.set, icon, pictogram, iconColor, hole)
			end
			iconKey = "[" .. pictogram .. "]"
		end
		row.Parts = StripFeed.killLayout(killerWidth, gunWidth :: number, victimWidth)
		row.KillerWidth, row.VictimWidth, row.GunWidth = killerWidth, victimWidth, gunWidth :: number
		setText(row.Killer, killerName, StripFeed.NameSize, killerWidth)
		setText(row.Victim, victimName, StripFeed.NameSize, victimWidth)
		local names = (StripFeed.Names :: any)[look]
		if names ~= nil then
			setLook(row.Killer, names.Color, names.Stroke, names.StrokeTransparency, names.Shadow)
			setLook(row.Victim, names.Color, names.Stroke, names.StrokeTransparency, names.Shadow)
		else
			inkLook(self, row.Killer, item.KillerTeam, item.HasKiller == true)
			inkLook(self, row.Victim, item.VictimTeam, true)
		end
		row.Splat.ImageColor3 = if item.HasKiller == true then teamInk(self, item.KillerTeam) else StripFeed.Cause
		row.Drawn = string.format("%s > %s > %s", killerName, iconKey, victimName)
	end
	local victimShimmer = row.Victim.Shimmer
	if victimShimmer ~= nil then
		victimShimmer.Visible = false
	end
	row.Width = row.Parts.Width
	-- the strip's colours (the window follows the wipe in Step); the gold glow
	local strip = (StripFeed.Looks :: any)[if look == "Event" then "Normal" else look]
	row.BodyGradient.Color = colors(strip.Colors, 0, 1)
	row.BodyGradient.Transparency = alphas(strip.Alphas, 0, 1, 1)
	row.Glow.Visible = strip.Glow ~= nil
	if strip.Glow ~= nil then
		row.Glow.ImageColor3 = strip.Glow
	end
	row.Frame.ZIndex = if strip.Glow ~= nil then 1 else 2 -- a gold glow goes under its neighbours
	applyStroke(self, row.Killer)
	applyStroke(self, row.Victim)
	sizeText(row.Killer, self._scale)
	sizeText(row.Victim, self._scale)
	row.Resting = false
	row.AlphaDirty = true
	row.GradientX = -1
end

local function hideRow(row: Row)
	row.ItemId = nil
	row.LeaveAt = nil
	row.Frame.Visible = false
	row.Frame.Size = UDim2.fromScale(0, 0)
	row.Resting = false
	row.Shine.Visible = false
end

-- The rows for the queue's items (oldest first): the newest on top; new items take a free row (a hidden one first,
-- so a row still leaving keeps leaving); rows whose item went (8 s, or pushed out) leave.
function StripFeed.Layout(self: StripFeed, items: { { [string]: any } }, now: number, animate: boolean)
	if self._destroyed then
		return
	end
	local reduced = UiFx.IsReducedMotion()
	local count = #items
	local used: { [Row]: boolean } = {}
	for order = count, 1, -1 do
		local item = items[order]
		local slot = count - order
		local row = rowFor(self, item.Id)
		if row == nil then
			for pass = 1, 2 do
				for _, candidate in self._rows do
					if candidate.ItemId == nil and not used[candidate] and (pass == 2 or not candidate.Frame.Visible) then
						row = candidate
						break
					end
				end
				if row ~= nil then
					break
				end
			end
			if row == nil then
				continue
			end
			local fresh = row :: Row
			fresh.ItemId = item.Id
			drawRow(self, fresh, item)
			fresh.At = if animate and not reduced and type(item.CreatedAt) == "number" then item.CreatedAt else -math.huge
			fresh.LeaveAt = nil
			fresh.Slot = slot
			fresh.Y, fresh.VY = StripFeed.rowTop(slot), 0 -- a new row lands at its slot (the others step down)
			fresh.Frame.Visible = true
		else
			(row :: Row).Slot = slot
			if reduced then
				(row :: Row).Y, (row :: Row).VY = StripFeed.rowTop(slot), 0
			end
			(row :: Row).Resting = false
		end
		used[row :: Row] = true
	end
	for _, row in self._rows do
		if not used[row] and row.ItemId ~= nil then
			row.ItemId = nil
			if animate and not reduced then
				row.LeaveAt = now
				row.Resting = false
			else
				hideRow(row)
			end
		end
	end
end

local function setScale(scale: UIScale, value: number)
	if math.abs(scale.Scale - value) > 1e-5 then
		scale.Scale = value
	end
end

local function setVisible(part: GuiObject, visible: boolean)
	if part.Visible ~= visible then
		part.Visible = visible
	end
end

-- A part's box in the row: centre (x, y) and size (w, h) in design px from the row's top-left.
local function place(part: GuiObject, row: Row, x: number, y: number, w: number, h: number)
	local width = row.Width
	local position = UDim2.fromScale(x / width, y / StripFeed.Height)
	local size = UDim2.fromScale(w / width, h / StripFeed.Height)
	if part.Position ~= position then
		part.Position = position
	end
	if part.Size ~= size then
		part.Size = size
	end
end

local function nameAlpha(set: NameSet, alpha: number)
	local text = 1 - alpha
	if math.abs(set.Text.TextTransparency - text) > 1e-3 then
		set.Text.TextTransparency = text
	end
	local stroke = 1 - (1 - set.StrokeBase) * alpha
	if math.abs(set.Stroke.Transparency - stroke) > 1e-3 then
		set.Stroke.Transparency = stroke
	end
	if set.ShadowOn then
		local shadow = 1 - (1 - StripFeed.ShadowTransparency) * alpha
		if math.abs(set.Shadow.TextTransparency - shadow) > 1e-3 then
			set.Shadow.TextTransparency = shadow
		end
		if math.abs(set.ShadowStroke.Transparency - shadow) > 1e-3 then
			set.ShadowStroke.Transparency = shadow
		end
	end
end

local function imageAlpha(image: ImageLabel, transparency: number)
	if math.abs(image.ImageTransparency - transparency) > 1e-3 then
		image.ImageTransparency = transparency
	end
end

-- One row, one frame. Returns false once it has left (hidden).
local function stepRow(self: StripFeed, row: Row, now: number, dt: number, still: boolean, reduced: boolean, insetMoving: boolean): boolean
	local m = StripFeed.Motion
	local target = StripFeed.rowTop(row.Slot)
	local out = 0
	if row.LeaveAt ~= nil then
		local age = now - (row.LeaveAt :: number)
		if reduced or age >= m.ExitHide then
			hideRow(row)
			return false
		end
		out = StripFeed.exit(age)
	end
	local et = now - row.At
	local moving = row.Y ~= target or row.VY ~= 0
	if row.Resting and not moving and not insetMoving and row.LeaveAt == nil and et > m.Settle and not (row.AlphaDirty and not still) then
		return true -- at rest: nothing changed
	end
	if moving then
		if reduced then
			row.Y, row.VY = target, 0
		else
			row.Y, row.VY = spring(row.Y, row.VY, target, m.StepRate, dt)
			if math.abs(row.Y - target) < 1e-3 and math.abs(row.VY) < 1e-2 then
				row.Y, row.VY = target, 0
			end
		end
	end
	local w = row.Width
	local h = StripFeed.Height
	local rect = self._rect
	local pop = if row.Look == "Mine" or row.Look == "Died" then FeedLook.pop(et, row.Look, reduced) else 1
	setScale(row.Pop, pop)
	-- the row's box: its right edge at Right (+ the exit slide), scaled about that edge by the pop
	local right = StripFeed.Right + m.ExitSlide * out
	local cx = right - pop * w / 2
	local cy = row.Y + self._inset + h / 2
	local position = UDim2.fromScale((cx - rect.X) / rect.W, (cy - rect.Y) / rect.H)
	local size = UDim2.fromScale(w / rect.W, h / rect.H)
	if row.Frame.Position ~= position then
		row.Frame.Position = position
	end
	if row.Frame.Size ~= size then
		row.Frame.Size = size
	end
	-- the strip wipes in from its right edge: the pictures cover [x0, w], their gradients stay put along the strip
	local wipe = if et == math.huge then 1 else StripFeed.wipe(et)
	local x0 = w * (1 - wipe)
	local look = (StripFeed.Looks :: any)[if row.Look == "Event" then "Normal" else row.Look]
	local shown = wipe > 1e-3
	setVisible(row.Body, shown)
	setVisible(row.Gloss, shown)
	local regrade = math.abs(x0 - row.GradientX) > 0.01
	if shown then
		place(row.Body, row, (x0 + w) / 2, h / 2, w - x0, h)
		place(row.Gloss, row, (x0 + w) / 2, h / 2, w - x0, h)
		if regrade then
			row.BodyGradient.Color = colors(look.Colors, x0 / w, 1)
			row.BodyGradient.Transparency = alphas(look.Alphas, x0 / w, 1, 1)
		end
	end
	if look.Glow ~= nil then
		local margin = GLOW_MARGIN
		setVisible(row.Glow, shown)
		if shown then
			place(row.Glow, row, (x0 + w + margin) / 2, h / 2, w + margin - x0, h + 2 * margin)
			if regrade then
				row.GlowGradient.Transparency = alphas(look.Alphas, x0 / w, (w + margin) / w, look.GlowAlpha)
			end
		end
	end
	if shown and regrade then
		row.GradientX = x0
	end
	-- one shine across the new row
	local us = (et - m.ShineDelay) / m.ShineTime
	local shineOn = false
	if us > 0 and us < 1 and not reduced then
		local left = lerp(-m.ShineWidth, w, us)
		local a = math.max(left, x0, 0)
		local b = math.min(left + m.ShineWidth, w)
		if b - a > 0.5 then
			shineOn = true
			place(row.Shine, row, (a + b) / 2, h / 2, b - a, h)
			local keys = {}
			for _, key in StripFeed.shineKeys(left, m.ShineWidth, a, b, math.sin(math.pi * us)) do
				table.insert(keys, NumberSequenceKeypoint.new(key[1], key[2]))
			end
			row.ShineGradient.Transparency = NumberSequence.new(keys)
		end
	end
	setVisible(row.Shine, shineOn)
	-- the parts
	local parts = row.Parts
	local fade = 1 - out
	local killerAlpha, victimAlpha, gunAlpha = 1, 1, 1
	if row.Kind == "Kill" then
		local ka, kdx = StripFeed.slide(et - m.KillerAt)
		local ga, gdx = StripFeed.slide(et - m.GunAt)
		local scale, turn, splatShown = StripFeed.splatPop(et - m.SplatAt)
		local va, stamp = StripFeed.stamp(et - m.VictimAt)
		if et == math.huge then
			ka, kdx, ga, gdx, scale, turn, splatShown, va, stamp = 1, 0, 1, 0, 1, 0, true, 1, 1
		end
		killerAlpha, gunAlpha, victimAlpha = ka, ga, va
		local killer = row.Killer
		place(killer.Frame, row, parts.KillerX + kdx + killer.Width / 2, StripFeed.NameY, killer.Width, killer.Height)
		setScale(killer.Scale, 1)
		local gunCentre = parts.GunX + row.GunWidth / 2 + gdx
		if row.ModelId ~= nil then
			local gunHeight = StripFeed.GunHeight * StripFeed.GunMargin
			place(row.Gun, row, gunCentre, StripFeed.GunY, row.GunWidth * StripFeed.GunMargin, gunHeight)
		else
			place(row.Pictogram, row, gunCentre, StripFeed.GunY, StripFeed.PictogramSize, StripFeed.PictogramSize)
			setVisible(row.Pictogram, ga > 0.02 and fade > 0.5) -- (a pictogram is frames: it shows or not)
		end
		setVisible(row.Splat, splatShown)
		if splatShown then
			place(row.Splat, row, parts.SplatX + StripFeed.SplatCentre.X, StripFeed.SplatCentre.Y, StripFeed.SplatBox.X, StripFeed.SplatBox.Y)
			setScale(row.SplatScale, scale)
			if math.abs(row.Splat.Rotation - turn) > 1e-3 then
				row.Splat.Rotation = turn
			end
		end
		local victim = row.Victim
		-- stamped about its left edge
		place(victim.Frame, row, parts.VictimX + stamp * victim.Width / 2, StripFeed.NameY, victim.Width, victim.Height)
		setScale(victim.Scale, stamp)
	else
		local na, ndx = StripFeed.slide(et - m.KillerAt)
		local wa, wdx = StripFeed.slide(et - m.WordsAt)
		if et == math.huge then
			na, ndx, wa, wdx = 1, 0, 1, 0
		end
		killerAlpha, victimAlpha = na, wa
		local name = row.Killer
		place(name.Frame, row, parts.NameX + ndx + name.Width / 2, StripFeed.NameY, name.Width, name.Height)
		setScale(name.Scale, 1)
		local words = row.Victim
		place(words.Frame, row, parts.WordsX + wdx + words.Width / 2, StripFeed.NameY, words.Width, words.Height)
		setScale(words.Scale, 1)
		-- the words shimmer once
		local shimmer, gradient = words.Shimmer, words.ShimmerGradient
		if shimmer ~= nil and gradient ~= nil then
			local u = (et - m.WordsAt - m.ShimmerDelay) / m.ShimmerTime
			local on = u > 0 and u < 1 and not reduced
			setVisible(shimmer, on)
			if on then
				gradient.Offset = Vector2.new(lerp(-1, 1, u), 0)
			end
		end
	end
	-- transparencies (a UiScreens fade owns them while it runs)
	if still then
		row.AlphaDirty = true
	else
		row.AlphaDirty = false
		local strip = out
		imageAlpha(row.Body, strip)
		imageAlpha(row.Gloss, strip)
		imageAlpha(row.Glow, strip)
		nameAlpha(row.Killer, killerAlpha * fade)
		nameAlpha(row.Victim, victimAlpha * fade)
		if row.Kind == "Kill" then
			if row.ModelId ~= nil then
				WeaponIcon.SetTint(row.Gun, row.IconColor, 1 - (1 - row.IconTransparency) * gunAlpha * fade)
			end
			imageAlpha(row.Splat, 1 - fade)
		end
		local shimmer = row.Victim.Shimmer
		if shimmer ~= nil and shimmer.Visible then
			local transparency = 1 - victimAlpha * fade
			if math.abs(shimmer.TextTransparency - transparency) > 1e-3 then
				shimmer.TextTransparency = transparency
			end
		end
	end
	row.Resting = et > m.Settle and not moving and row.LeaveAt == nil and not row.AlphaDirty
	return true
end

-- One frame: the inset spring, the rows, the 9-slice scale; hidden while the big map is open.
function StripFeed.Step(self: StripFeed, now: number, dt: number, still: boolean, mapOpen: boolean)
	if self._destroyed then
		return
	end
	local m = StripFeed.Motion
	local reduced = UiFx.IsReducedMotion()
	local step = math.max(if dt == dt then dt else 0, 0)
	-- (D7) GameplayHUDNew writes LeadInset every frame: the rows follow it on a spring
	local wanted = self._feed:GetAttribute(StripFeed.InsetAttribute)
	local target = if type(wanted) == "number" and wanted == wanted and math.abs(wanted) < 1000 then wanted else 0
	self._insetTarget = target
	local insetMoving = self._inset ~= target or self._insetV ~= 0
	if insetMoving then
		if reduced or step <= 0 then
			self._inset, self._insetV = if reduced then target else self._inset, if reduced then 0 else self._insetV
		else
			self._inset, self._insetV = spring(self._inset, self._insetV, target, m.InsetRate, step)
			if math.abs(self._inset - target) < 1e-3 and math.abs(self._insetV) < 1e-2 then
				self._inset, self._insetV = target, 0
			end
		end
	end
	-- the screen's scale (screen px per design px): the 9-slice corners (/ the pictures' px per design px), the names' px
	local absolute = self._feed.AbsoluteSize.Y
	local scale = if absolute > 0 then absolute / self._rect.H else UiScale.FactorOf(self._gui)
	if scale > 0 and math.abs(scale - self._scale) > 1e-4 then
		self._scale = scale
		for _, row in self._rows do
			sizeText(row.Killer, scale)
			sizeText(row.Victim, scale)
		end
	end
	local slice = self._scale / SRC
	if math.abs(slice - self._slice) > 1e-4 then
		self._slice = slice
		for _, row in self._rows do
			row.Body.SliceScale = slice
			row.Gloss.SliceScale = slice
			row.Glow.SliceScale = slice
		end
	end
	-- (K6) the open map hides the whole KillFeed (GameplayHUDNew writes its Visible, as today): noted for Inspect only
	self._mapOpen = mapOpen
	for _, row in self._rows do
		if row.Frame.Visible then
			stepRow(self, row, now, step, still, reduced, insetMoving)
		end
	end
end

-- What the feed shows, newest first: per row its kind, look, words and box in design px.
function StripFeed.Inspect(self: StripFeed): { [string]: any }
	local rows: { { [string]: any } } = {}
	for _, row in self._rows do
		if row.ItemId ~= nil or row.LeaveAt ~= nil then
			local rect = self._rect
			local position, size = row.Frame.Position, row.Frame.Size
			local pop = row.Pop.Scale
			local width = size.X.Scale * rect.W
			local centreX = rect.X + position.X.Scale * rect.W
			local centreY = rect.Y + position.Y.Scale * rect.H
			table.insert(rows, {
				Name = row.Frame.Name,
				ItemId = row.ItemId,
				Kind = row.Kind,
				Look = row.Look,
				Drawn = row.Drawn,
				Slot = row.Slot,
				Leaving = row.LeaveAt ~= nil,
				Visible = row.Frame.Visible,
				Width = row.Width,
				BoxWidth = width,
				Right = centreX + pop * width / 2,
				Top = centreY - size.Y.Scale * rect.H / 2,
				TargetTop = StripFeed.rowTop(row.Slot, self._insetTarget),
				Pop = pop,
				Killer = row.Killer.Text.Text,
				Victim = row.Victim.Text.Text,
				KillerColor = row.Killer.Text.TextColor3,
				VictimColor = row.Victim.Text.TextColor3,
				Gun = row.ModelId,
				Glow = row.Glow.Visible,
				Font = self._font,
			})
		end
	end
	table.sort(rows, function(a: { [string]: any }, b: { [string]: any }): boolean
		if a.Leaving ~= b.Leaving then
			return not a.Leaving
		end
		return a.Slot < b.Slot
	end)
	return {
		Rows = rows,
		Inset = self._inset,
		InsetTarget = self._insetTarget,
		Font = self._font,
		Rect = self._rect,
		MapHidden = self._mapOpen,
	}
end

-- The rows go with the screen (the template rows it hid come back).
function StripFeed.Destroy(self: StripFeed)
	if self._destroyed then
		return
	end
	self._destroyed = true
	for _, row in self._rows do
		WeaponIcon.Clear(row.Gun)
		row.Frame:Destroy()
	end
	table.clear(self._rows)
end

return StripFeed
