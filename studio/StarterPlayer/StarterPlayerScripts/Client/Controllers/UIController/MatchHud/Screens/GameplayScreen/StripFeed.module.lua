--!strict
--[[
	StripFeed — (2026-10-19, user request: the "Trythis" HUD; reference/gameplay_hud_trythis/PLAN.md §6 K1-K6, D12-D16;
	build/feed/CHANGES.md) the kill feed as Figma strips; (2026-10-21, user request: the FinalGameplayHUD,
	reference/final_gameplay_hud/PLAN.md §11 F1-F5, D1-D5, D29; build/feed/CHANGES.md) the Figma Kill Feed strips (1189:471)
	bottom left, just above the HP bar. A child of Screens/GameplayScreen, used only where Screen.KillFeed has FeedStyle =
	"Strip" (StripFeed.enabled); without the attribute GameplayScreen keeps its pills and never builds this.

	Rows are built in code (no template row) inside Screen.KillFeed, in design px of the 1920 x 1080 frame placed by
	KillFeed's own design rect at bind (so they ride KillFeed when it moves), drawn at the plan's x0.92 about (41, 961) as
	the preview's renderFeed does: left edge x 41, the newest row's top y 933.2 (its bottom 961.5), 28.3 tall, the older
	rows 32.8 apart above it; 5 rows (the FeedModel queue GameplayScreen makes), each for 8 s. A row is the slanted strip
	(LeftArt: the import's 9-slices with their 10 px corners and 1 px black edge; the 10-19 strip picture until they
	exist) with "Attacker » Victim" in FredokaOne 19.3 px (D2): the » arrow, no gun picture (D5); an event row is the
	player and the event's words (#c8cad0, a size smaller): "OKKO TIDAL SLAM READY", "FROND TOOK YOUR FLAG"
	(FeedModel.eventLine; MatchHud -> GameplayScreen:OnFeedEvent; D15). Looks (D3): dark #08080b at 88 % with the names in
	their team inks lightened 25 % (the viewer's own name yellow, a cause such as "The sea" grey) and a cyan »; the
	viewer's splat a gold strip (#ffe36b -> #ffb31a) with dark names and », the viewer splatted a red one (#ff5d67 ->
	#d41f35) with white names and », both popping x1.08 about their left edge (FeedLook.pop). Motion F1-F3 (frame-stepped,
	full speed): the strip wipes in from its left edge (a clip, 0.2 s), the attacker slides in from 22 px left (+0.06 s),
	the » pops 0 -> 1.3 -> 1 (+0.12 s), the victim stamps 1.35 -> 1 (+0.18 s), an event's words slide in (+0.12 s) and
	shimmer once, one shine crosses the new row; the newest row lands at the bottom and the older rows step up on a
	critically damped spring; a row pushed out rises one more slot as it leaves; a row that leaves (8 s after it arrived,
	or pushed out) slides 40.5 px left and fades (0.3 s). On touch (D29) the rows ride Screen.KillFeed to its
	TouchPosition (GameplayScreen's device layouts; LeftFrame has the spot: top right, under the tag counter). K6: hidden
	while the big map is open. A UiScreens fade owns the transparencies while it runs (`still`): positions still move,
	the transparencies are written again when it ends. Reduced motion: rows appear and leave at once.
	(2026-10-29, old HUD cleanup stage 6: reference/final_gameplay_hud/build/cleanup/strip/stage6/NOTES.md) The 10-19
	top-right rows are gone (a KillFeed without FeedAnchor = "BottomLeft": only the deleted Trythis templates): their place
	(right edge x 1889.7, tops y 217 + 38.4 a row, KillFeed's LeadInset and its spring), the gun's sketch or pictogram and
	the splat in a row, their strips' looks (Looks, Names), the Barlow font switch (FontName, SetFont) and their pure
	helpers (rowTop, killLayout, eventLayout, gunWidth, shineKeys, fontFace, anchorOf). FeedAnchor is not read any more:
	every strip feed is this one, drawn at the same spot whatever the template (a KillFeed placed elsewhere, as the Trythis
	templates' top right, still gets its rows bottom left). Each row keeps the 10-19 row's unused parts (Gun, Pictogram,
	Splat, Shine: built hidden), so the runtime tree is as before.

	(2026-11-18, the FinalV5 build D7 / D19 / M15 / D29: reference/gameplay_ui_build/round/CHANGES.md; plan
	reference/gameplay_ui_plan/PLAN.md §5 M15) Screen.KillFeed's switches, read at bind (absent = the feed above):
	  Enter = "Slide"    the whole row slides 40 px in from the left while it fades in (0.3 s Cubic Out): no strip wipe, »
	                     pop, stamp, shine or shimmer; the older rows step up in 0.2 s Cubic Out; a row leaves 40.5 px to the
	                     left (Quad In) while it fades (Quad Out) over 0.3 s (on-screen px)
	  Rows = n           the rows shown (StripFeed.rowsFor: GameplayScreen's FeedModel queue; FinalV5 4)
	  YouStrips = false  your splats on the dark strip like every row, your name yellow (#FFDE36): no gold / red strip
	  RowsScale = s      the rows at s of their Figma size (the live x0.92 otherwise) with their bottom-left corner on the
	                     KillFeed frame's (FinalV5: 1, the frame's corner where the board draws the newest row, (33, 907.3))
	The rows' font is the template's own: its hidden Kill1 row's labels (FinalV5 Luckiest Guy, else FredokaOne).

	StripFeed.enabled(feedFrame?) -> boolean                 the switch (FeedStyle = "Strip")
	StripFeed.rowsFor(feedFrame?) -> number                  (2026-11-18) the rows shown (Rows, else StripFeed.Rows)
	StripFeed.fontOf(feedFrame?) -> (Font, string)           (2026-11-18) the rows' font and its name
	StripFeed.new({ Feed, Gui, Store, Root? }) -> StripFeed   rows built at once (Pool, hidden, zero-sized)
	feed:Layout(items, now, animate)                          the FeedModel queue's items, oldest first (kills + events)
	feed:Step(now, dt, still, mapOpen)
	feed:Inspect() -> { Rows (newest first, design px: a row's Left, Right, Top, Bottom, Arrow, ArrowColor, ScreenLeft /
	                  ScreenTop / ScreenBottom, ...), Font, Rect, MapHidden, Anchor = "BottomLeft", Scale, Frame =
	                  KillFeed's rect now }
	feed:Destroy()
	pure: textWidth, wipe, slide, splatPop, stamp, exit, sample, sampleColor, window, kindOf, leftRowTop, leftKillLayout,
	      leftEventLayout, slideLeft, bandKeys (+ textPixels, spring, designRect, leftArt)
]]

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
StripFeed.DesignWidth = 1920
StripFeed.DesignHeight = 1080
StripFeed.Rows = 5 -- the FeedModel queue GameplayScreen makes for a strip feed
StripFeed.Life = 8
StripFeed.Pool = 7 -- rows built at bind: five shown, two still leaving
StripFeed.NameSize = 23.4 -- a name label's size when built (the rows' sizes: BottomLeft; with WordsSize, the words' ratio)
StripFeed.WordsSize = 22.1
StripFeed.TextSlack = 1.2 -- a name's box is this much wider than its text (+ 6 px; the text is sized in px, left-aligned)
StripFeed.Outline = 1.5 -- a name's outline when built (BottomLeft.Outline once its row is)
StripFeed.ShadowTransparency = 0.55
-- (2026-10-29, old HUD cleanup stage 6) the 10-19 top-right rows' place and parts went with them (InsetAttribute, Right,
-- Top, Height, RowStep, Cut, NameY, GunY, GunHeight, GunMargin, PictogramSize, SplatBox, SplatCentre, ShadowDrop, Gap and
-- Motion's KillerAt, GunAt, SplatAt, VictimAt, WordsAt, ShineWidth, ExitSlide, InsetRate: the rows' own times and lengths
-- are BottomLeft's)
StripFeed.Motion = table.freeze({
	Wipe = 0.2,
	Slide = 24,
	SlideTime = 0.2,
	FadeIn = 0.12,
	SplatTime = 0.26,
	SplatPeak = 1.3,
	SplatTurn = -40,
	SplatTurnTime = 0.25,
	StampFrom = 1.35,
	StampTime = 0.14,
	StampFade = 0.06,
	ShimmerDelay = 0.15,
	ShimmerTime = 0.6,
	ShineDelay = 0.12,
	ShineTime = 0.55,
	ShineAlpha = 0.45,
	ExitTime = 0.3,
	ExitHide = 0.35,
	StepRate = 16, -- 1/s: the step spring (critically damped, the preview's k 260 / c 32)
	Settle = 1, -- s after its arrival every part of a row is at rest
})
-- (2026-11-18, FinalV5 M15) Enter = "Slide": on-screen design px and s (the preview's ui.killRow)
StripFeed.Slide = table.freeze({
	In = 40, -- the row comes in from this far left (Cubic Out, with its fade in)
	InTime = 0.3,
	Step = 0.2, -- an older row steps up a slot (Cubic Out)
	Out = 40.5, -- a leaving row goes this far left (Quad In) while it fades (Quad Out)
	OutTime = 0.3,
})

local function rgb(hex: string): Color3
	return Color3.fromHex(hex)
end

export type Look = "Normal" | "Mine" | "Died" | "Event"

-- (2026-10-29, old HUD cleanup stage 6) the 10-19 strips' looks (Looks, Names, NameTint, NameStrokeTransparency) went with
-- the top-right rows: the rows' looks are LeftLooks / LeftNames
StripFeed.NameLighten = 0.25 -- a team-ink name: the ink lightened (as the pills)
StripFeed.Cause = Color3.fromRGB(196, 196, 206) -- a splat nobody caused ("The sea"), as the pills
StripFeed.Gloss = 0.1 -- white at the strip's top, gone at half its height

-- (2026-10-21, FinalGameplayHUD §11) the Figma Kill Feed strips bottom left, in design px
-- (each Figma length x Scale about the anchor (41, 961), the preview's scaleCss("feed"))
StripFeed.BottomLeftAnchor = "BottomLeft" -- Inspect's Anchor (2026-10-29: KillFeed's FeedAnchor is not read any more)
local LEFT_SCALE = 0.92 -- (PLAN §2b) the feed's size in the reference screenshot
local function figma(length: number): number
	return length * LEFT_SCALE
end
StripFeed.BottomLeft = table.freeze({
	Scale = LEFT_SCALE,
	Left = 41, -- the rows' left edge (the preview's FEED_X, the anchor's x)
	Top = 961 + (930.8 - 961) * LEFT_SCALE, -- 933.216: the newest row's top (the preview's FEED_BOTTOM about y 961)
	Height = figma(30.72), -- 28.26: the newest row's bottom at 961.48, 12 px over the HP bar's top (973.5)
	RowStep = figma(35.7), -- 32.84: the older rows step up this much
	NameSize = figma(21),
	WordsSize = figma(21 * StripFeed.WordsSize / StripFeed.NameSize), -- an event's words, a size smaller (as today)
	NameY = figma(15.5), -- the names' line centre below the row's top (the preview's 27 px line from y 2)
	ArrowY = figma(15.35),
	ArrowSize = Vector2.new(figma(13.2), figma(7.7)),
	Outline = figma(1.5), -- the names' black outline (the preview's 3 px stroke under the fill)
	ShadowDrop = figma(2),
	Slide = figma(24), -- the attacker comes in from this far left
	ExitSlide = figma(44), -- a leaving row goes this far left
	ShineWidth = figma(70),
	Gap = table.freeze({
		Lead = figma(18), -- left of the attacker (and of an event's player)
		AfterKiller = figma(7),
		Arrow = figma(13.2),
		AfterArrow = figma(9),
		Tail = figma(18), -- right of the victim (and of an event's words)
		AfterName = figma(8),
	}),
	Motion = table.freeze({ -- s after the row arrived (the rest of StripFeed.Motion is shared)
		KillerAt = 0.06,
		ArrowAt = 0.12,
		VictimAt = 0.18,
		WordsAt = 0.12,
	}),
})
local LEFT_BOTTOM = StripFeed.BottomLeft.Top + StripFeed.BottomLeft.Height
-- Where the Final template puts Screen.KillFeed (today's 380 x 104, its UIAspectRatioConstraint kept): its bottom-left
-- corner on the rows' (41, 961.5); on touch (D29, its TouchPosition) top right under the tag counter, the phone still's
-- spot (a 19.5:9 phone is 2338 x 1080 HUD px: the frame's left edge 390 px from its right edge, its bottom at y 291.5)
StripFeed.LeftFrame = table.freeze({
	Size = Vector2.new(380, 104),
	Position = UDim2.fromScale((41 + 190) / 1920, (LEFT_BOTTOM - 52) / 1080),
	TouchPosition = UDim2.fromScale((2338 - 390 + 190) / 2338, (LEFT_BOTTOM - (961 - 291) - 52) / 1080),
})
-- The strips' gradients, solid along the whole strip as drawn (no clear end)
StripFeed.LeftLooks = table.freeze({
	Normal = table.freeze({
		Colors = { { 0, rgb("#08080b") }, { 1, rgb("#08080b") } },
		Alphas = { { 0, 0.88 }, { 1, 0.88 } },
	}),
	Mine = table.freeze({
		Colors = { { 0, rgb("#ffe36b") }, { 1, rgb("#ffb31a") } },
		Alphas = { { 0, 1 }, { 1, 1 } },
		Glow = Color3.fromRGB(255, 200, 60), -- drop-shadow(0 0 6px rgba(255, 200, 60, 0.7)), clipped to the row's box
		GlowAlpha = 0.7,
	}),
	Died = table.freeze({
		Colors = { { 0, rgb("#ff5d67") }, { 1, rgb("#d41f35") } },
		Alphas = { { 0, 1 }, { 1, 1 } },
	}),
})
-- The names on the gold / red strips and an event's words; the 2 px shadow everywhere but on gold (a smudge under the
-- dark names, as today's gold rows), no outline on gold
StripFeed.LeftNames = table.freeze({
	Mine = table.freeze({ Color = rgb("#1d1230"), Stroke = BLACK, StrokeTransparency = 1, Shadow = false }),
	Died = table.freeze({ Color = WHITE, Stroke = BLACK, StrokeTransparency = 0.45, Shadow = true }),
	Words = table.freeze({ Color = rgb("#c8cad0"), Stroke = BLACK, StrokeTransparency = 0.45, Shadow = true }),
})
StripFeed.LeftStrokeTransparency = 0.45 -- a team-ink name's black outline
StripFeed.You = rgb("#ffde36") -- (D3) the viewer's own name on a dark row
StripFeed.ArrowColors = table.freeze({ Normal = rgb("#38d9ff"), Mine = rgb("#1d1230"), Died = WHITE })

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
-- (2026-10-21) The bottom-left strip's pictures, all white and tinted here: the import piece's art of the Figma strip
-- (build/import/assets.json, art/out.json): Strip (its 1 px black edge baked in), Fill (the shape alone: the gloss and
-- the shine), Glow (the gold row's), Arrow (the »). Each has its Image, SliceCenter (png px), Px (png px per Figma px)
-- and Out: how far the picture reaches past the strip's box (the arrow's box), Figma px, negative = inside. An Image
-- of "" is not made yet: today's strip picture stands in for Strip and Fill, the glow is left out, a » glyph is drawn.
-- (The ids: KillStrip, KillStripFill, KillStripGlow, KillArrow in assets.json, 2026-10-21.)
StripFeed.LeftArt = table.freeze({
	Strip = table.freeze({
		Image = "rbxassetid://119077722066296",
		SliceCenter = Rect.new(32, 33, 503, 35),
		Px = 2,
		Out = table.freeze({ Left = -3.35, Right = -3.17, Top = 1.5, Bottom = 1.78 }),
	}),
	Fill = table.freeze({
		Image = "rbxassetid://73194968965359",
		SliceCenter = Rect.new(31, 32, 502, 34),
		Px = 2,
		Out = table.freeze({ Left = -3.85, Right = -3.67, Top = 1, Bottom = 1.28 }),
	}),
	Glow = table.freeze({
		Image = "rbxassetid://130899775950719",
		SliceCenter = Rect.new(55, 50, 516, 52),
		Px = 2,
		Out = table.freeze({ Left = 5.15, Right = 5.33, Top = 10, Bottom = 10.28 }),
	}),
	Arrow = table.freeze({
		Image = "rbxassetid://101934900068549",
		Out = table.freeze({ Left = 1, Right = 1.77, Top = 1, Bottom = 1.32 }),
	}),
})
local STAND_IN = table.freeze({ -- today's strip picture, stretched over the strip's box
	Image = StripFeed.Art.Strip,
	SliceCenter = STRIP_SLICE,
	Px = 135 / 30.72,
	Out = table.freeze({ Left = 0, Right = 0, Top = 0, Bottom = 0 }),
})
StripFeed.LeftClipPad = 2 -- design px the strip's clip reaches past the row's top and bottom (the pictures' edges)

-- (BottomLeft) The art a part draws with now: its own once it is made, else the stand-in (Strip, Fill) or nil (Glow,
-- Arrow).
function StripFeed.leftArt(part: string): { [string]: any }?
	local entry = (StripFeed.LeftArt :: any)[part]
	if entry ~= nil and entry.Image ~= "" then
		return entry
	end
	return if part == "Strip" or part == "Fill" then STAND_IN else nil
end

------------------------------------------------------------------------------------------------
-- Text widths (FredokaOne, the HUD's font: D2)
------------------------------------------------------------------------------------------------

-- (2026-10-29, old HUD cleanup stage 6) the Barlow ExtraBold Italic switch (D16: FontAsset, FontName, fontFace, SetFont
-- and Barlow's advance table) went with the top-right rows: the bottom-left feed was always FredokaOne
-- Advance widths at 100 px for ASCII 32 .. 126, measured in Studio (TextService:GetTextBoundsAsync, "H" .. c .. "H"
-- minus "HH", 2026-10-19): a name's width is their sum (within 2 % of the measured bounds; kerning left out).
local ADVANCE: { number } = {
	21, 22, 35.5, 62, 39.5, 69.5, 62, 17.5, 32, 32, 42, 44, 20, 36, 19.5, 43.5,
	50.5, 34, 50.5, 50.5, 49, 44, 46.5, 46.5, 48.5, 46.5, 20, 19.5, 52, 39.5, 52, 42.5,
	75.5, 63.5, 53.5, 56.5, 58.5, 53, 53, 59.5, 58, 21.5, 45.5, 53, 49, 72.5, 60, 64.5,
	52.5, 69, 52.5, 48.5, 60.5, 60.5, 65, 83, 61.5, 57, 53.5, 29, 44, 29, 43.5, 68.5,
	40, 49.5, 49, 43, 49.5, 47.5, 37.5, 48.5, 50.5, 21, 21, 44.5, 27, 70.5, 50.5, 50,
	48.5, 48.5, 38, 40.5, 37.5, 50.5, 53, 66, 47, 50, 48.5, 31.5, 18, 31.5, 54,
}
local AVERAGE = 51.5 -- a letter outside ASCII
-- (2026-11-18, FinalV5 D29) Luckiest Guy's, measured the same way (TextService:GetTextSize at 100 px, "H" .. 20 x c .. "H"
-- minus "HH", / 20); a name's sum is within ~1.5 % of its bounds
local ADVANCE_LG: { number } = {
	19.5, 28, 48, 61, 44, 73, 63.5, 23.5, 39, 38.6, 54.3, 46, 22.5, 38.5, 22.5, 39.9,
	63.5, 40, 51, 53, 54, 53.5, 57.5, 51, 57.5, 56, 25, 25, 45.5, 39.5, 45.5, 55.5,
	67, 63, 59.5, 51.5, 58.5, 48, 49, 63, 63, 30, 50, 61.5, 45.5, 79.5, 70.5, 64,
	60, 69.5, 61, 53, 55.5, 62.5, 61.5, 91, 59, 61, 49, 37, 50.8, 36.5, 49, 30.5,
	28.5, 63, 59.5, 51.5, 58.5, 58, 49, 63, 63, 29.5, 50, 60.5, 45.5, 90, 65.5, 64,
	60, 69.5, 61, 53, 55.5, 61.5, 61.5, 91.5, 60, 61, 50, 41, 29, 40.6, 58,
}
local AVERAGE_LG = 55

-- `text`'s width in design px at `size` (pure). (2026-11-18) `font` "LuckiestGuy" measures in its advances (else
-- FredokaOne's).
function StripFeed.textWidth(text: string, size: number, font: string?): number
	local advances = if font == "LuckiestGuy" then ADVANCE_LG else ADVANCE
	local average = if font == "LuckiestGuy" then AVERAGE_LG else AVERAGE
	local total = 0
	local ok = pcall(function()
		for _, code in utf8.codes(text) do
			total += if code >= 32 and code <= 126 then advances[code - 31] else average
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

-- (2026-10-29, old HUD cleanup stage 6) the top-right rows' killLayout / eventLayout / rowTop / gunWidth and the FeedAnchor
-- switch (anchorOf) went with them

-- (BottomLeft) The top of the row in `slot` (0 = the newest, at the bottom; the older ones above it).
function StripFeed.leftRowTop(slot: number): number
	local left = StripFeed.BottomLeft
	return left.Top - slot * left.RowStep
end

-- (BottomLeft) A kill row's width and parts (x from the strip's left end): lead | attacker | gap | » | gap | victim | tail.
function StripFeed.leftKillLayout(killerWidth: number, victimWidth: number): { [string]: number }
	local gap = StripFeed.BottomLeft.Gap
	local killerX = gap.Lead
	local arrowX = killerX + killerWidth + gap.AfterKiller
	local victimX = arrowX + gap.Arrow + gap.AfterArrow
	return { Width = victimX + victimWidth + gap.Tail, KillerX = killerX, ArrowX = arrowX, VictimX = victimX }
end

-- (BottomLeft) An event row's width and parts: lead | player | gap | words | tail.
function StripFeed.leftEventLayout(nameWidth: number, wordsWidth: number): { [string]: number }
	local gap = StripFeed.BottomLeft.Gap
	local nameX = gap.Lead
	local wordsX = nameX + nameWidth + gap.AfterName
	return { Width = wordsX + wordsWidth + gap.Tail, NameX = nameX, WordsX = wordsX }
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

-- How much of the strip shows (0 .. 1): the clip's share of it, from its left edge.
function StripFeed.wipe(t: number): number
	return outCubic(clamp01(t / StripFeed.Motion.Wipe))
end

-- A sliding part: its opacity and how far right of its place it still is (design px; slideLeft mirrors it).
function StripFeed.slide(t: number): (number, number)
	local m = StripFeed.Motion
	return clamp01(t / m.FadeIn), m.Slide * (1 - outCubic(clamp01(t / m.SlideTime)))
end

-- The » pop (the 10-19 splat icon's): its scale (0 -> 1.3 -> 1), its turn (-40 deg -> 0; unused) and whether it shows.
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

-- A leaving row: 0 .. 1 (it slides BottomLeft.ExitSlide px left and fades by this much).
function StripFeed.exit(t: number): number
	return outCubic(clamp01(t / StripFeed.Motion.ExitTime))
end

-- (BottomLeft) A part sliding in from the left: its opacity and how far left of its place it still is (design px, <= 0).
function StripFeed.slideLeft(t: number): (number, number)
	local alpha, offset = StripFeed.slide(t)
	return alpha, -offset * StripFeed.BottomLeft.Slide / StripFeed.Motion.Slide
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

-- (BottomLeft) The shine band at [left, left + width] over a picture as wide as the whole strip [0, total] at
-- `strength`: its transparency keypoints { t, value }: clear, the band's triangle, clear.
function StripFeed.bandKeys(left: number, width: number, total: number, strength: number): { { number } }
	local peak = StripFeed.Motion.ShineAlpha * strength
	local function at(x: number): number
		local u = clamp01((x - left) / width)
		return 1 - peak * (1 - math.abs(2 * u - 1))
	end
	local keys = { { 0, at(0) } }
	if total > 1e-6 then
		for _, x in { left, left + width / 2, left + width } do
			local t = x / total
			if t > keys[#keys][1] + 1e-4 and t < 1 - 1e-4 then
				table.insert(keys, { t, at(x) })
			end
		end
	end
	table.insert(keys, { 1, at(total) })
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
	-- (2026-10-29, old HUD cleanup stage 6) the 10-19 row's own parts, built and kept hidden (the runtime tree as before):
	-- the white shine frame, the gun's slot, its pictogram, the splat
	Shine: Frame,
	ShineGradient: UIGradient,
	Gun: Frame,
	Pictogram: Frame,
	PictogramIcon: Frame?,
	Splat: ImageLabel,
	SplatScale: UIScale,
	Killer: NameSet,
	Victim: NameSet,
	-- (2026-10-21, BottomLeft) a left row's own parts: the clip the strip wipes in through, the shine on the strip's
	-- fill, the » arrow (its picture, or a glyph until there is one)
	Clip: Frame?,
	Sheen: ImageLabel?,
	SheenGradient: UIGradient?,
	Arrow: Frame?,
	ArrowScale: UIScale?,
	ArrowMark: GuiObject?,
	-- what it shows
	ItemId: number?,
	Kind: "Kill" | "Event",
	Look: Look,
	Drawn: string,
	Width: number,
	Parts: { [string]: number },
	KillerWidth: number,
	VictimWidth: number,
	ModelId: string?,
	-- motion
	At: number, -- when its item arrived (-inf: drawn at rest)
	Slot: number,
	Y: number, -- its top (design px)
	VY: number,
	StepFrom: number, -- (2026-11-18, Enter = "Slide") its step up: from, since, to (design px, s)
	StepAt: number,
	StepTo: number,
	LeaveAt: number?,
	Resting: boolean, -- written at rest (skipped until something moves)
	AlphaDirty: boolean, -- transparencies to write again (a UiScreens fade held them)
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
		ModelId = nil,
		At = -math.huge,
		Slot = 0,
		Y = StripFeed.leftRowTop(0),
		VY = 0,
		StepFrom = StripFeed.leftRowTop(0),
		StepAt = -math.huge,
		StepTo = StripFeed.leftRowTop(0),
		LeaveAt = nil,
		Resting = false,
		AlphaDirty = true,
	}
end

-- (BottomLeft) A left row's 9-slice scales at `scale` screen px per design px (each picture at its own px per Figma px).
local function leftSlices(row: Row, scale: number)
	for _, pair in { { row.Body, "Strip" }, { row.Gloss, "Fill" }, { row.Sheen, "Fill" }, { row.Glow, "Glow" } } :: { { any } } do
		local image: ImageLabel? = pair[1]
		local art = StripFeed.leftArt(pair[2])
		if image ~= nil and art ~= nil then
			image.SliceScale = scale * LEFT_SCALE / art.Px
		end
	end
end

-- (2026-10-21, BottomLeft) A row's left-hand parts: its strip pictures move into a clip that wipes in from the left
-- (LeftArt's pictures), a shine on the strip's fill, the » arrow; the gun, its pictogram and the splat stay hidden (D5).
-- (2026-11-18) `zoom`: the rows' RowsScale over the live x0.92 (the names' outline grows with them)
local function buildLeftParts(row: Row, face: Font, zoom: number)
	local left = StripFeed.BottomLeft
	local strip = StripFeed.leftArt("Strip") :: { [string]: any }
	local fill = StripFeed.leftArt("Fill") :: { [string]: any }
	local glow = StripFeed.leftArt("Glow")
	local arrowArt = StripFeed.leftArt("Arrow")
	local clip = Instance.new("Frame")
	clip.Name = "Clip"
	clip.BackgroundTransparency = 1
	clip.BorderSizePixel = 0
	clip.AnchorPoint = Vector2.new(0, 0.5)
	clip.Position = UDim2.fromScale(0, 0.5)
	clip.Size = UDim2.fromScale(0, 1)
	clip.ClipsDescendants = true
	clip.ZIndex = 1
	clip.Visible = false
	clip.Parent = row.Frame
	row.Body.Image, row.Body.SliceCenter = strip.Image, strip.SliceCenter
	row.Gloss.Image, row.Gloss.SliceCenter = fill.Image, fill.SliceCenter
	row.Glow.Image = if glow ~= nil then glow.Image else ""
	if glow ~= nil then
		row.Glow.SliceCenter = glow.SliceCenter
	end
	local sheen, sheenGradient = stripImage("Sheen", fill.Image, fill.SliceCenter, 4, clip)
	sheen.Visible = false
	for _, picture in { row.Glow, row.Body, row.Gloss, sheen } do
		picture.Parent = clip
	end
	local arrow = Instance.new("Frame")
	arrow.Name = "Arrow"
	arrow.BackgroundTransparency = 1
	arrow.BorderSizePixel = 0
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.ZIndex = 5
	arrow.Visible = false
	arrow.Size = UDim2.fromScale(0, 0)
	local arrowScale = newScale(arrow, "Pop")
	local mark: GuiObject
	if arrowArt ~= nil then
		local image = Instance.new("ImageLabel")
		image.Name = "Art"
		image.BackgroundTransparency = 1
		image.Image = arrowArt.Image
		image.ScaleType = Enum.ScaleType.Fit
		image.Size = UDim2.fromScale(1, 1)
		mark = image
	else
		local glyph = Instance.new("TextLabel")
		glyph.Name = "Glyph"
		glyph.BackgroundTransparency = 1
		glyph.FontFace = face
		glyph.Text = "\u{00BB}"
		glyph.TextScaled = true
		glyph.TextColor3 = WHITE
		glyph.Size = UDim2.fromScale(1.6, 2.6) -- the glyph's chevrons about fill the arrow's box
		mark = glyph
	end
	mark.BorderSizePixel = 0
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Position = UDim2.fromScale(0.5, 0.5)
	mark.ZIndex = 5
	mark.Active = false
	mark.Parent = arrow
	arrow.Parent = row.Frame
	for _, set in { row.Killer, row.Victim } do
		for _, stroke in { set.Stroke, set.ShadowStroke } do
			stroke.Thickness = left.Outline * zoom
			stroke:SetAttribute("BaseThickness", left.Outline * zoom) -- UiScale keeps it at the screen's scale
		end
	end
	row.Clip, row.Sheen, row.SheenGradient = clip, sheen, sheenGradient
	row.Arrow, row.ArrowScale, row.ArrowMark = arrow, arrowScale, mark
	leftSlices(row, 1) -- at 1080 p; Step keeps them at the screen's scale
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
	_rect: { X: number, Y: number, W: number, H: number }, -- KillFeed's design rect (at bind)
	_rows: { Row },
	_font: string,
	_slice: number, -- the screen scale the 9-slices were last set for (leftSlices)
	_scale: number, -- screen px per design px (KillFeed's AbsoluteSize; UiScale's factor while it has none)
	_mapOpen: boolean,
	_destroyed: boolean,
	_hidden: { GuiObject }, -- the template rows (Kill1 / Kill2) kept hidden
	-- (2026-10-21) the screen's root and design size (Inspect's Frame: where KillFeed is now, e.g. at its touch place)
	_root: Instance,
	_design: Vector2,
	-- (2026-11-18, FinalV5) KillFeed's switches (read at bind): Enter = "Slide", Rows, YouStrips, RowsScale (as zoom: the
	-- rows' scale over the live x0.92; _rect is then the box that draws them there)
	_slide: boolean,
	_rowCount: number,
	_youStrips: boolean,
	_zoom: number,
}

export type StripFeed = typeof(setmetatable({} :: Fields, StripFeed))

-- The switch: Screen.KillFeed's FeedStyle is "Strip".
function StripFeed.enabled(feedFrame: Instance?): boolean
	return feedFrame ~= nil and feedFrame:GetAttribute("FeedStyle") == StripFeed.Style
end

-- (2026-11-18, FinalV5 D7) The rows shown: KillFeed's Rows (1 .. Pool), else StripFeed.Rows. GameplayScreen sizes its
-- FeedModel queue with it.
function StripFeed.rowsFor(feedFrame: Instance?): number
	local rows = if feedFrame ~= nil then feedFrame:GetAttribute("Rows") else nil
	if type(rows) == "number" and rows >= 1 and rows == math.floor(rows) then
		return math.min(rows, StripFeed.Pool)
	end
	return StripFeed.Rows
end

-- (2026-11-18, FinalV5 D29) The rows' font: the template's own, from the first label of its hidden Kill1 (or Kill2) row
-- (FinalV5 Luckiest Guy); FredokaOne without one. The name is the family's file ("LuckiestGuy", "FredokaOne").
function StripFeed.fontOf(feedFrame: Instance?): (Font, string)
	for _, rowName in { "Kill1", "Kill2" } do
		local row = if feedFrame ~= nil then feedFrame:FindFirstChild(rowName) else nil
		if row ~= nil then
			for _, node in row:GetDescendants() do
				if node:IsA("TextLabel") then
					local family = node.FontFace.Family
					local name = string.match(family, "([^/]+)%.json$")
					if name ~= nil and name ~= "" then
						return Font.new(family), name
					end
				end
			end
		end
	end
	return Font.fromName("FredokaOne"), "FredokaOne"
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
	-- (2026-11-18, FinalV5) RowsScale: the rows at that scale (of their Figma size) with their bottom-left corner on the
	-- frame's. The rows keep their live design px; the box they are laid out in is the one that draws them there
	-- (zoom = RowsScale / x0.92 about that corner), so the names, outlines and 9-slices grow with the screen scale.
	local zoom = 1
	local rowsScale = feedFrame:GetAttribute("RowsScale")
	if type(rowsScale) == "number" and rowsScale > 0 and rowsScale == rowsScale and rowsScale < math.huge then
		zoom = rowsScale / LEFT_SCALE
		rect = {
			X = StripFeed.BottomLeft.Left,
			Y = LEFT_BOTTOM - rect.H / zoom,
			W = rect.W / zoom,
			H = rect.H / zoom,
		}
	end
	-- (2026-10-29, old HUD cleanup stage 6) every strip feed is the bottom-left one: KillFeed's FeedAnchor is not read any
	-- more (the top-right rows went). (D2) Its names are FredokaOne, the HUD's font. (2026-11-18, D29) the template's own
	-- (StripFeed.fontOf: FinalV5 Luckiest Guy)
	local face, font = StripFeed.fontOf(feedFrame)
	local fields: Fields = {
		_feed = feedFrame,
		_gui = gui,
		_store = options.Store,
		_rect = rect,
		_rows = {},
		_font = font,
		_slice = 1, -- (leftSlices: each picture at its own px, written at 1080 p when built)
		_scale = UiScale.FactorOf(gui) * zoom,
		_mapOpen = false,
		_destroyed = false,
		_hidden = {},
		_root = root,
		_design = Vector2.new(width, height),
		_slide = feedFrame:GetAttribute("Enter") == "Slide",
		_rowCount = StripFeed.rowsFor(feedFrame),
		_youStrips = feedFrame:GetAttribute("YouStrips") ~= false,
		_zoom = zoom,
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
		local row = buildRow(index, feedFrame, face)
		buildLeftParts(row, face, zoom)
		table.insert(self._rows, row)
	end
	return self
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

local function setText(set: NameSet, text: string, size: number, width: number, drop: number)
	set.Text.Text = text
	set.Shadow.Text = text
	if set.Shimmer ~= nil then
		(set.Shimmer :: TextLabel).Text = text
	end
	set.Height = size
	set.Width = width * StripFeed.TextSlack + 6
	set.Shadow.Position = UDim2.fromScale(0.5, 0.5 + drop / size)
end

local function applyStroke(self: StripFeed, set: NameSet)
	local factor = UiScale.FactorOf(self._gui)
	UiScale.Apply(set.Stroke, factor)
	UiScale.Apply(set.ShadowStroke, factor)
end

-- (2026-10-21, BottomLeft) A left row's layout from its words as Roblox draws them (whole px at the screen's scale): a
-- label on screen measures itself (TextBounds), else the advance table at that size; so the » and the victim follow
-- the names at any screen size (measured again when the scale changes). The text sizes are set first (sizeText).
local function layoutLeft(self: StripFeed, row: Row)
	local left = StripFeed.BottomLeft
	local scale = if self._scale > 0 and self._scale == self._scale then self._scale else 1
	local function width(set: NameSet, size: number): number
		local px = StripFeed.textPixels(size, scale)
		local bounds = set.Text.TextBounds.X
		if bounds > 0 and set.Text.TextSize == px then
			return bounds / scale
		end
		return StripFeed.textWidth(set.Text.Text, px / scale, self._font)
	end
	local event = row.Kind == "Event"
	local first = width(row.Killer, left.NameSize)
	local second = width(row.Victim, if event then left.WordsSize else left.NameSize)
	row.Parts = if event then StripFeed.leftEventLayout(first, second) else StripFeed.leftKillLayout(first, second)
	row.KillerWidth, row.VictimWidth = first, second
	row.Killer.Width = first * StripFeed.TextSlack + 6
	row.Victim.Width = second * StripFeed.TextSlack + 6
	row.Width = row.Parts.Width
	row.Resting = false
end

-- (2026-10-21, BottomLeft) What a left row shows: "Attacker » Victim" (no gun, D5) or an event, its look (D3: the names
-- in their team inks with the viewer's own yellow, the gold / red strips) and its layout.
local function drawLeftRow(self: StripFeed, row: Row, item: { [string]: any })
	local store = self._store
	local localId = if store ~= nil and type(store.Player) == "table" then store.Player.CombatantId else nil
	local look = StripFeed.kindOf(item, localId)
	if not self._youStrips and (look == "Mine" or look == "Died") then
		look = "Normal" -- (2026-11-18, FinalV5 D19) your splats on the dark strip: the names in their inks, yours yellow
	end
	row.Look = look
	local left = StripFeed.BottomLeft
	local function inkName(set: NameSet, id: number?, teamId: number?, hasTeam: boolean)
		local known = hasTeam and teamId ~= nil and teamId > 0
		local color = if localId ~= nil and id == localId
			then StripFeed.You
			elseif known then lighten(teamInk(self, teamId :: number), StripFeed.NameLighten)
			else StripFeed.Cause
		setLook(set, color, BLACK, StripFeed.LeftStrokeTransparency, true)
	end
	local event = item.Event
	if event ~= nil then
		row.Kind = "Event"
		local name = tostring(item.KillerName or "")
		local words = tostring(event.Text or "")
		setText(row.Killer, name, left.NameSize, 0, left.ShadowDrop) -- (widths: layoutLeft)
		setText(row.Victim, words, left.WordsSize, 0, left.ShadowDrop)
		inkName(row.Killer, item.KillerId, item.KillerTeam, item.HasKiller ~= false)
		local wordsLook = StripFeed.LeftNames.Words
		setLook(row.Victim, wordsLook.Color, wordsLook.Stroke, wordsLook.StrokeTransparency, wordsLook.Shadow)
		row.Drawn = name .. " " .. words
	else
		row.Kind = "Kill"
		local killerName = tostring(item.KillerName or "")
		local victimName = tostring(item.VictimName or "")
		setText(row.Killer, killerName, left.NameSize, 0, left.ShadowDrop)
		setText(row.Victim, victimName, left.NameSize, 0, left.ShadowDrop)
		local names = (StripFeed.LeftNames :: any)[look]
		if names ~= nil then
			setLook(row.Killer, names.Color, names.Stroke, names.StrokeTransparency, names.Shadow)
			setLook(row.Victim, names.Color, names.Stroke, names.StrokeTransparency, names.Shadow)
		else
			inkName(row.Killer, item.KillerId, item.KillerTeam, item.HasKiller == true)
			inkName(row.Victim, item.VictimId, item.VictimTeam, true)
		end
		row.Drawn = string.format("%s \u{00BB} %s", killerName, victimName)
	end
	row.ModelId = nil
	WeaponIcon.Clear(row.Gun)
	row.Pictogram.Visible = false
	row.Splat.Visible = false
	local victimShimmer = row.Victim.Shimmer
	if victimShimmer ~= nil then
		victimShimmer.Visible = false
	end
	sizeText(row.Killer, self._scale)
	sizeText(row.Victim, self._scale)
	layoutLeft(self, row)
	-- the strip's colours along the whole strip (the clip wipes it in), the gold glow, the »'s colour
	local strip = (StripFeed.LeftLooks :: any)[if look == "Event" then "Normal" else look]
	row.BodyGradient.Color = colors(strip.Colors, 0, 1)
	row.BodyGradient.Transparency = alphas(strip.Alphas, 0, 1, 1)
	local glow = strip.Glow ~= nil and StripFeed.leftArt("Glow") ~= nil
	row.Glow.Visible = glow
	if glow then
		row.Glow.ImageColor3 = strip.Glow
		row.GlowGradient.Transparency = NumberSequence.new(1 - strip.GlowAlpha)
	end
	row.Frame.ZIndex = if strip.Glow ~= nil then 1 else 2
	local arrowColor = (StripFeed.ArrowColors :: any)[if look == "Mine" or look == "Died" then look else "Normal"]
	local mark = row.ArrowMark
	if mark ~= nil and mark:IsA("ImageLabel") then
		(mark :: ImageLabel).ImageColor3 = arrowColor
	elseif mark ~= nil and mark:IsA("TextLabel") then
		(mark :: TextLabel).TextColor3 = arrowColor
	end
	applyStroke(self, row.Killer)
	applyStroke(self, row.Victim)
	row.Resting = false
	row.AlphaDirty = true
end

local function hideRow(row: Row)
	row.ItemId = nil
	row.LeaveAt = nil
	row.Frame.Visible = false
	row.Frame.Size = UDim2.fromScale(0, 0)
	row.Resting = false
	row.Shine.Visible = false
	if row.Sheen ~= nil then
		(row.Sheen :: ImageLabel).Visible = false
	end
end

-- The rows for the queue's items (oldest first): the newest at the bottom; new items take a free row (a hidden one
-- first, so a row still leaving keeps leaving); rows whose item went (8 s, or pushed out) leave.
function StripFeed.Layout(self: StripFeed, items: { { [string]: any } }, now: number, animate: boolean)
	if self._destroyed then
		return
	end
	local reduced = UiFx.IsReducedMotion()
	local count = #items
	local used: { [Row]: boolean } = {}
	local added = 0
	-- (2026-11-18, FinalV5 D7) the newest Rows items (an older one leaves as if pushed out)
	local first = math.max(1, count - self._rowCount + 1)
	for order = count, first, -1 do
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
			added += 1
			drawLeftRow(self, fresh, item)
			fresh.At = if animate and not reduced and type(item.CreatedAt) == "number" then item.CreatedAt else -math.huge
			fresh.LeaveAt = nil
			fresh.Slot = slot
			fresh.Y, fresh.VY = StripFeed.leftRowTop(slot), 0 -- a new row lands at its slot (the others step on)
			fresh.StepFrom, fresh.StepAt, fresh.StepTo = fresh.Y, -math.huge, fresh.Y -- (2026-11-18) no step of its own
			fresh.Frame.Visible = true
		else
			(row :: Row).Slot = slot
			if reduced then
				(row :: Row).Y, (row :: Row).VY = StripFeed.leftRowTop(slot), 0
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
		-- (2026-10-21, BottomLeft) a leaving row keeps its place in the stack: each new row below pushes it up a slot (the
		-- preview's renderFeed), so a row pushed out rises past the top as it leaves
		if added > 0 and not used[row] and row.LeaveAt ~= nil then
			row.Slot += added
			row.Resting = false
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

-- (BottomLeft) A picture's box around the strip's [0, w] x [0, h] (or the »'s box), design px: grown by its art's Out
-- (Figma px at the feed's scale); the plain box without art.
local function artBox(art: { [string]: any }?, w: number, h: number): (number, number, number, number)
	if art == nil then
		return 0, w, 0, h
	end
	local out = art.Out
	return -out.Left * LEFT_SCALE, w + out.Right * LEFT_SCALE, -out.Top * LEFT_SCALE, h + out.Bottom * LEFT_SCALE
end

-- (BottomLeft) A part's box in a box `width` x `height` (design px): centre (x, y) and size (w, h) from its top-left.
local function placeIn(part: GuiObject, width: number, height: number, x: number, y: number, w: number, h: number)
	local position = UDim2.fromScale(x / width, y / height)
	local size = UDim2.fromScale(w / width, h / height)
	if part.Position ~= position then
		part.Position = position
	end
	if part.Size ~= size then
		part.Size = size
	end
end

-- (2026-10-21, BottomLeft) A left row, one frame (F1-F4): it wipes in from its left edge, steps up, leaves to the left.
-- Returns false once it has left (hidden).
local function stepLeftRow(self: StripFeed, row: Row, now: number, dt: number, still: boolean, reduced: boolean): boolean
	local m = StripFeed.Motion
	local left = StripFeed.BottomLeft
	local slide = self._slide -- (2026-11-18, FinalV5 M15) Enter = "Slide"
	local target = StripFeed.leftRowTop(row.Slot)
	local out = 0
	local exitSlide = 0 -- design px it has gone left (leaving)
	local leaveAlpha = 1
	if row.LeaveAt ~= nil then
		local age = now - (row.LeaveAt :: number)
		if reduced or age >= m.ExitHide then
			hideRow(row)
			return false
		end
		if slide then
			-- (FinalV5 M15) 40.5 px left (Quad In) while it fades (Quad Out)
			local u = clamp01(age / StripFeed.Slide.OutTime)
			exitSlide = StripFeed.Slide.Out / self._zoom * u * u
			leaveAlpha = (1 - u) * (1 - u)
			out = 1 - leaveAlpha
		else
			out = StripFeed.exit(age)
			exitSlide = left.ExitSlide * out
		end
	end
	local et = now - row.At
	local moving = row.Y ~= target or row.VY ~= 0
	if row.Resting and not moving and row.LeaveAt == nil and et > m.Settle and not (row.AlphaDirty and not still) then
		return true -- at rest: nothing changed
	end
	if moving then
		if reduced then
			row.Y, row.VY = target, 0
		elseif slide then
			-- (FinalV5 M15) a step up: from where it was to its new slot in Slide.Step (Cubic Out)
			if row.StepTo ~= target then
				row.StepFrom, row.StepAt, row.StepTo = row.Y, now, target
			end
			local u = clamp01((now - row.StepAt) / StripFeed.Slide.Step)
			row.Y = if u >= 1 then target else lerp(row.StepFrom, target, outCubic(u))
			row.VY = 0
		else
			row.Y, row.VY = spring(row.Y, row.VY, target, m.StepRate, dt)
			if math.abs(row.Y - target) < 1e-3 and math.abs(row.VY) < 1e-2 then
				row.Y, row.VY = target, 0
			end
		end
	end
	local w = row.Width
	local h = left.Height
	local rect = self._rect
	local pop = if row.Look == "Mine" or row.Look == "Died" then FeedLook.pop(et, row.Look, reduced) else 1
	setScale(row.Pop, pop)
	-- (FinalV5 M15) the whole row comes in from Slide.In px left while it fades in (Cubic Out)
	local inAlpha, enterSlide = 1, 0
	if slide then
		local e = outCubic(clamp01(et / StripFeed.Slide.InTime))
		inAlpha = e
		enterSlide = StripFeed.Slide.In / self._zoom * (1 - e)
	end
	-- the row's box: its left edge at Left (- the exit slide), scaled about that edge by the pop
	local cx = left.Left - exitSlide - enterSlide + pop * w / 2
	local cy = row.Y + h / 2
	local position = UDim2.fromScale((cx - rect.X) / rect.W, (cy - rect.Y) / rect.H)
	local size = UDim2.fromScale(w / rect.W, h / rect.H)
	if row.Frame.Position ~= position then
		row.Frame.Position = position
	end
	if row.Frame.Size ~= size then
		row.Frame.Size = size
	end
	-- the strip wipes in from its left edge: the clip shows [0, w x wipe] (and LeftClipPad above and below it, for the
	-- pictures' edges); the pictures in it keep their boxes around the whole strip
	local wipe = if et == math.huge or slide then 1 else StripFeed.wipe(et) -- (FinalV5: no wipe, the row slides in whole)
	local clip = row.Clip :: Frame
	local sheen = row.Sheen :: ImageLabel
	local shown = wipe > 1e-3
	setVisible(clip, shown)
	local shineOn = false
	if shown then
		local pad = StripFeed.LeftClipPad
		local clipSize = UDim2.fromScale(wipe, (h + 2 * pad) / h)
		if clip.Size ~= clipSize then
			clip.Size = clipSize
		end
		local seen, tall = w * wipe, h + 2 * pad
		local function art(image: GuiObject, part: string): (number, number)
			local x0, x1, y0, y1 = artBox(StripFeed.leftArt(part), w, h)
			placeIn(image, seen, tall, (x0 + x1) / 2, (y0 + y1) / 2 + pad, x1 - x0, y1 - y0)
			return x0, x1
		end
		art(row.Body, "Strip")
		art(row.Gloss, "Fill")
		if row.Glow.Visible then
			art(row.Glow, "Glow")
		end
		-- one shine across the new row, on the strip's fill
		local us = (et - m.ShineDelay) / m.ShineTime
		if us > 0 and us < 1 and not reduced and not slide then -- (FinalV5: no shine)
			shineOn = true
			local x0, x1 = art(sheen, "Fill")
			local band = lerp(-left.ShineWidth, w, us) - x0
			local keys = {}
			for _, key in StripFeed.bandKeys(band, left.ShineWidth, x1 - x0, math.sin(math.pi * us)) do
				table.insert(keys, NumberSequenceKeypoint.new(key[1], key[2]))
			end
			(row.SheenGradient :: UIGradient).Transparency = NumberSequence.new(keys)
		end
	end
	setVisible(sheen, shineOn)
	-- the parts
	local parts = row.Parts
	local motion = left.Motion
	local fade = if slide then inAlpha * leaveAlpha else 1 - out
	local stripTransparency = if slide then 1 - fade else out -- (FinalV5: the strip fades in and out with its words)
	local killerAlpha, victimAlpha, arrowAlpha = 1, 1, 0
	local arrow = row.Arrow :: Frame
	if row.Kind == "Kill" then
		local ka, kdx = StripFeed.slideLeft(et - motion.KillerAt)
		local scale, _, arrowShown = StripFeed.splatPop(et - motion.ArrowAt) -- the »: 0 -> 1.3 -> 1, no turn
		local va, stamp = StripFeed.stamp(et - motion.VictimAt)
		if et == math.huge or slide then -- (FinalV5: no slide of its own, » pop or stamp)
			ka, kdx, scale, arrowShown, va, stamp = 1, 0, 1, true, 1, 1
		end
		killerAlpha, victimAlpha, arrowAlpha = ka, va, if arrowShown then 1 else 0
		local killer = row.Killer
		placeIn(killer.Frame, w, h, parts.KillerX + kdx + killer.Width / 2, left.NameY, killer.Width, killer.Height)
		setScale(killer.Scale, 1)
		setVisible(arrow, arrowShown)
		if arrowShown then
			-- its box, or its picture's box around it (the picture reaches past the chevrons)
			local box = left.ArrowSize
			local a0, a1, b0, b1 = artBox(StripFeed.leftArt("Arrow"), box.X, box.Y)
			local x, y = parts.ArrowX, left.ArrowY - box.Y / 2
			placeIn(arrow, w, h, x + (a0 + a1) / 2, y + (b0 + b1) / 2, a1 - a0, b1 - b0)
			setScale(row.ArrowScale :: UIScale, scale)
		end
		local victim = row.Victim
		-- stamped about its left edge
		placeIn(victim.Frame, w, h, parts.VictimX + stamp * victim.Width / 2, left.NameY, victim.Width, victim.Height)
		setScale(victim.Scale, stamp)
	else
		local na, ndx = StripFeed.slideLeft(et - motion.KillerAt)
		local wa, wdx = StripFeed.slideLeft(et - motion.WordsAt)
		if et == math.huge or slide then
			na, ndx, wa, wdx = 1, 0, 1, 0
		end
		killerAlpha, victimAlpha = na, wa
		setVisible(arrow, false)
		local name = row.Killer
		placeIn(name.Frame, w, h, parts.NameX + ndx + name.Width / 2, left.NameY, name.Width, name.Height)
		setScale(name.Scale, 1)
		local words = row.Victim
		placeIn(words.Frame, w, h, parts.WordsX + wdx + words.Width / 2, left.NameY, words.Width, words.Height)
		setScale(words.Scale, 1)
		-- the words shimmer once
		local shimmer, gradient = words.Shimmer, words.ShimmerGradient
		if shimmer ~= nil and gradient ~= nil then
			local u = (et - motion.WordsAt - m.ShimmerDelay) / m.ShimmerTime
			local on = u > 0 and u < 1 and not reduced and not slide -- (FinalV5: no shimmer)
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
		imageAlpha(row.Body, stripTransparency)
		imageAlpha(row.Gloss, stripTransparency)
		imageAlpha(row.Glow, stripTransparency)
		imageAlpha(sheen, stripTransparency)
		nameAlpha(row.Killer, killerAlpha * fade)
		nameAlpha(row.Victim, victimAlpha * fade)
		local mark = row.ArrowMark
		local transparency = 1 - arrowAlpha * fade
		if mark ~= nil and mark:IsA("ImageLabel") then
			imageAlpha(mark :: ImageLabel, transparency)
		elseif mark ~= nil and mark:IsA("TextLabel") then
			local glyph = mark :: TextLabel
			if math.abs(glyph.TextTransparency - transparency) > 1e-3 then
				glyph.TextTransparency = transparency
			end
		end
		local shimmer = row.Victim.Shimmer
		if shimmer ~= nil and shimmer.Visible then
			local wordsTransparency = 1 - victimAlpha * fade
			if math.abs(shimmer.TextTransparency - wordsTransparency) > 1e-3 then
				shimmer.TextTransparency = wordsTransparency
			end
		end
	end
	row.Resting = et > m.Settle and not moving and row.LeaveAt == nil and not row.AlphaDirty
	return true
end

-- One frame: the rows, the 9-slice scale; hidden while the big map is open.
function StripFeed.Step(self: StripFeed, now: number, dt: number, still: boolean, mapOpen: boolean)
	if self._destroyed then
		return
	end
	local reduced = UiFx.IsReducedMotion()
	local step = math.max(if dt == dt then dt else 0, 0)
	-- (2026-10-29, old HUD cleanup stage 6) no LeadInset spring any more (the top-right rows' D7)
	-- the screen's scale (screen px per design px): the 9-slice corners (each picture at its own px), the names' px
	local absolute = self._feed.AbsoluteSize.Y
	local scale = if absolute > 0 then absolute / self._rect.H else UiScale.FactorOf(self._gui)
	if scale > 0 and math.abs(scale - self._scale) > 1e-4 then
		self._scale = scale
		for _, row in self._rows do
			sizeText(row.Killer, scale)
			sizeText(row.Victim, scale)
			if row.Frame.Visible then
				layoutLeft(self, row) -- the names measured at the size they are drawn at
			end
		end
	end
	local slice = self._scale
	if math.abs(slice - self._slice) > 1e-4 then
		self._slice = slice
		for _, row in self._rows do
			leftSlices(row, self._scale) -- each picture at its own px
		end
	end
	-- (K6) the open map hides the whole KillFeed (GameplayHUDNew writes its Visible, as today): noted for Inspect only
	self._mapOpen = mapOpen
	for _, row in self._rows do
		if row.Frame.Visible then
			stepLeftRow(self, row, now, step, still, reduced)
		end
	end
end

-- What the feed shows, newest first: per row its kind, look, words and box in design px, and where it is on the screen.
function StripFeed.Inspect(self: StripFeed): { [string]: any }
	local rows: { { [string]: any } } = {}
	-- where KillFeed is now (it moves to its TouchPosition on touch): the rows' place on the screen
	local frame = StripFeed.designRect(self._feed, self._root, self._design.X, self._design.Y)
	for _, row in self._rows do
		if row.ItemId ~= nil or row.LeaveAt ~= nil then
			local rect = self._rect
			local position, size = row.Frame.Position, row.Frame.Size
			local pop = row.Pop.Scale
			local width = size.X.Scale * rect.W
			local centreX = rect.X + position.X.Scale * rect.W
			local centreY = rect.Y + position.Y.Scale * rect.H
			local entry: { [string]: any } = {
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
				TargetTop = StripFeed.leftRowTop(row.Slot),
				Pop = pop,
				Killer = row.Killer.Text.Text,
				Victim = row.Victim.Text.Text,
				KillerColor = row.Killer.Text.TextColor3,
				VictimColor = row.Victim.Text.TextColor3,
				Gun = row.ModelId,
				Glow = row.Glow.Visible,
				Font = self._font,
				-- (2026-11-18, FinalV5) the strip's colour (its left end) and how see-through it is now
				Strip = row.BodyGradient.Color.Keypoints[1].Value,
				StripTransparency = row.Body.ImageTransparency,
				KillerAlpha = 1 - row.Killer.Text.TextTransparency,
			}
			local mark = row.ArrowMark
			entry.Left = centreX - pop * width / 2
			entry.Bottom = entry.Top + size.Y.Scale * rect.H
			entry.Arrow = row.Arrow ~= nil and (row.Arrow :: Frame).Visible
			entry.ArrowColor = if mark ~= nil and mark:IsA("ImageLabel")
				then (mark :: ImageLabel).ImageColor3
				elseif mark ~= nil and mark:IsA("TextLabel") then (mark :: TextLabel).TextColor3
				else nil
			entry.ScreenLeft = frame.X + (entry.Left - rect.X) * frame.W / rect.W
			entry.ScreenTop = frame.Y + (entry.Top - rect.Y) * frame.H / rect.H
			entry.ScreenBottom = frame.Y + (entry.Bottom - rect.Y) * frame.H / rect.H
			table.insert(rows, entry)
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
		Font = self._font,
		Rect = self._rect,
		MapHidden = self._mapOpen,
		Anchor = StripFeed.BottomLeftAnchor,
		Frame = frame,
		Scale = self._scale,
		-- (2026-11-18, FinalV5) KillFeed's switches as bound
		Enter = if self._slide then "Slide" else "Wipe",
		RowsShown = self._rowCount,
		YouStrips = self._youStrips,
		Zoom = self._zoom,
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
