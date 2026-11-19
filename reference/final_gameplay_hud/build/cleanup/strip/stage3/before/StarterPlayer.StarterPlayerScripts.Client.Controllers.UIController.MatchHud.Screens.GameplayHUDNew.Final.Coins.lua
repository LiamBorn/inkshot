--!strict
--[[
	GameplayHUDNew.Final.Coins (2026-10-21; plan reference/final_gameplay_hud/PLAN.md §8 M1-M7 + §9 B1-B5, names in
	build/CONTRACT.md, record build/coins/CHANGES.md) — the coin feed above the abilities and the currency pill on a
	GameplayHUDScreen template with Design = "Final". Final makes one and steps it every frame; MatchHud's coin lines reach
	it through GameplayHUDNew:OnReward and Final. The motion is the plan preview's (preview/src/final.js coinReward /
	stepCoins / renderCoins; videos/final_coins.mp4) with the user's 10-21 changes:
	  * no drips;
	  * the newest reward's line rides on its orange goo plate: both pop gently, wiggle a little as they land, pulse
	    together on a bonus and dry away together (Final.Goo.plateMotion); the droplets nudge out from under the plate,
	    the coin pops (no spin), the reason fades in (no slide), the amount counts up and punches x1.08;
	  * the splatted player's name in their team's ink (D30);
	  * phones show the main line only (D29).
	Every pose is a function of time stamps (frame-stepped, no TweenService), as the rest of the HUD.
	The screen's own show / hide fade (UiScreens.Transitions) owns every transparency while it runs: Step writes none then
	(poses and words go on), the authored looks the parts fade from are read at rest only (at bind, else at the first
	Step after the fade), and every write compares with the live value (nothing cached), so the next quiet Step heals
	whatever a fade left.

	Parts (under the clone's Screen, as the Figma import draws them: Drafts.FinalGameplayHUDScreen_Import; any that is
	missing is built at runtime from the import's pictures and carries HudNewRuntime):
	  CoinFeed        the Figma Points Feed (1189:446). Its parts are placed in feed px (the preview's design px, the feed
	                  raised 60 px: D15), calibrated on its plate (354 feed px wide, centred on (961, 640.5)), so the
	                  template may draw the box at any size; a built one sits x0.8 toward (961, 842) (§2b)
	    Unit          (M1) the newest reward, moving as one about its centre: Plate (its picture layers + Drop1-5), Coin,
	                  Amount (yellow, counts up), Reason (RichText), Smear (the white streak behind a counting amount)
	    Bonus1-4      (M2) its bonus lines, newest on top: Coin (spins in once), Amount, Reason; (M4) they fade bottom-up
	    Hist1-2       (M3) the two rewards before it, at 42 % / 22 % (a CanvasGroup fades as one)
	    Amount / Reason are TextLabels, or Frames holding Text (+ Shadow) as the import draws them. Their shades are
	    copies driven here: a template Shadow is hidden (UiScale mirrors its Text's RichText into it, tags and all).
	    A shade renders exactly like its label: RichText on both (the shade shows the plain words, escaped), the size
	    this module computes on both (no TextScaled), the same font and box. A FitLine label leaves UiScale's watch,
	    which would turn TextScaled back on at every size change of its box.
	  Currency        (B1-B5) the Figma Currency pill (Group 518 > Currency 1193:774): Panel, Gloss, CoinBack, Coin, Amount,
	                  Shine (a white copy of the Panel picture when missing). Calibrated on its coin (45 px, centred on
	                  (1649.5, 539.5)); off the right edge at rest; 120 px higher on phones (D29). Built x0.85 toward
	                  (1887, 540)
	  FlyingCoins     (M5, D20) the coins flying from a line to the pill
	The pill's number (D18) = store.Profile.Currency + the coins this round has earned so far: they are paid at match end,
	as today (a RewardGranted folds them into the profile). A grant mid-match (a quest, B5) shows the same way.
	(2026-10-27 polish, build/polish/CONTRACT.md, record build/polish/xpfeed/CHANGES.md) Screen.CoinFeed attribute Style =
	"XP": Final.XPFeed shows the coin lines, so the orange line (the plate, its line, the bonus and history rows) stays
	hidden; the pill and the flying coins work as before, the coins leaving the XP line's number (the origin Final sets
	with SetCoinOrigin, asked again as they leave; else the coin feed's centre), timed like the XP lines (Screen.XPFeed's
	Stagger apart, Clear + XPFlyAfter after their line lands: the preview's). Absent / "Goo" = the orange line, unchanged.

	  Coins.new(ctx) -> Coins?         ctx { Screen, Store, Gui?, Now?, Goo?, Transitions? } (screen / store / gui / now /
	                                   goo / transitions too; Transitions defaults to Controllers.UiScreens.Transitions,
	                                   asked IsRunning(Gui))
	  :OnReward(lines, now?, event?)   KillRewards' Lines of one splat or assist ({ { Kind, Label?, Amount } }), the lines
	                                   after the first 0.35 s apart; event = its CombatantEliminated event (the splatted
	                                   player's name), else the one :OnEvent saw at the same now
	  :OnEvent(name, payload, now?)    "CombatantEliminated" (kept 3 s for the names)
	  :Step(frame, info?)              frame { Dt?, Now, Device? } (or a number = now); info { Visible?, MapOpen? }
	  :SetCoinOrigin(fn?)              (2026-10-27 polish, Style = "XP") fn(kind?, key?) -> (Vector2? design px, key?):
	                                   where a line's coins leave (Final wires Final.XPFeed:CoinOriginDesign)
	  :Reset() / :Inspect() / :Destroy()
	Pure (specs): Coins.textWidth, rowLayout, reasonFor, coinCount, flight, pillSlide, shineBand, feedRect, pillRect
]]

local Coins = {}
Coins.__index = Coins

local RUNTIME = "HudNewRuntime" -- GameplayHUDNew.Destroy removes what carries it
local SLICE_PNG = "SlicePngHeight" -- a 9-slice picture's png height (px): its SliceScale follows its height
local INF = math.huge
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local GOLD = Color3.fromRGB(255, 222, 54) -- #FFDE36 (Goo.Gold)
local OUTLINE = Color3.fromRGB(10, 10, 18) -- #0A0A12
local FONT = Font.fromName("FredokaOne")

-- motion (s) and limits: the preview's numbers
Coins.Stagger = 0.35 -- the lines of one splat arrive this far apart, so the bonus lines drop in one by one (the video)
Coins.Join = 1.2 -- a bonus line joins the reward on show when its last line came this recently
Coins.Life = 3 -- (M4) a reward leaves this long after its last line
Coins.Count = 0.28 -- (M1) the line's amount counts up, from CountDelay after the line lands
Coins.CountDelay = 0.06
Coins.MaxBonus = 4 -- (M6)
Coins.MaxHistory = 2
Coins.Fly = 0.55 -- (M5) one coin's flight; a line's coins leave FlyDelay after it, FlyGap apart
Coins.FlyDelay = 0.15
Coins.FlyGap = 0.06
-- (2026-10-27 polish) Style = "XP": a line's coins leave this long after its XP line shows (the preview's XP_CLEAR + 0.32)
Coins.XPFlyAfter = 0.32
Coins.PillCount = 0.5 -- (B3) the pill's count-up
Coins.PillHold = 3.5 -- (B4) the pill leaves this long after its count ends (D19)
Coins.PillSlide = 320 -- (B2) design px it slides in from
Coins.PhoneRaise = 120 -- (D29) design px the pill rises on phones, clear of the touch buttons
Coins.PayoutWait = 3 -- s a RewardGranted waits for the profile that carries this round's coins (D18)
Coins.Room = 330 -- feed px of line the plate holds as drawn; a longer line stretches the plate from its middle (§2)
Coins.Names = 3 -- s an elimination is kept for the "Splatted <Name>!" line
Coins.BonusKinds = table.freeze({ Headshot = true, Dominating = true })
-- (D16) the words
Coins.Words = table.freeze({ Splat = "Splatted", Headshot = "Headshot!", Dominating = "Dominating!", Assist = "Assist!" })
-- The pictures a built part uses: build/import/assets.json (2026-10-21), each { name, image, centre x, centre y, width,
-- height (scale units of its parent: the plate / the Currency box), ZIndex } + Slice = { SliceCenter, the png's height }
-- for a 9-slice (SliceScale = its height / the png's: the fixed ends keep their aspect, the middle stretches), Color,
-- Transparency (the Figma look)
local INK_DARK = Color3.fromRGB(8, 8, 11) -- #08080B
Coins.Art = {
	Coin = "rbxassetid://125777967907277",
	Plate = { -- CoinFeed.Unit.Plate (the plate fills the unit): the goo plate alone, its splashy ends fixed
		{ "Body", "rbxassetid://74374829457671", 0.4901, 0.5551, 0.9859, 0.9326, 6, Slice = { Rect.new(250, 103, 650, 105), 208 } },
	},
	Drops = { -- under the plate (Z 1-5), where the import draws them
		{ "Drop1", "rbxassetid://82861791667539", 0.1559, 0.0955, 0.0621, 0.2135, 1 },
		{ "Drop2", "rbxassetid://99192177124592", 0.3056, 0.2169, 0.048, 0.1236, 2 },
		{ "Drop3", "rbxassetid://78665537462969", 0.3802, 0.8011, 0.0424, 0.1348, 3 },
		{ "Drop4", "rbxassetid://106375472555456", 0.7381, 0.2955, 0.0424, 0.1236, 4 },
		{ "Drop5", "rbxassetid://84958567114631", 0.9814, 0.5281, 0.048, 0.1461, 5 },
	},
	Pill = { -- Currency (the import's box, 265 x 52.8 at (1621.6, 513.7))
		{ "Panel", "rbxassetid://109031366073916", 0.5396, 0.5015, 0.8792, 1.0227, 1, Slice = { Rect.new(24, 53, 405, 55), 108 }, Color = INK_DARK, Transparency = 0.06 },
		{ "Gloss", "rbxassetid://97491832053878", 0.5713, 0.4981, 0.8604, 0.9848, 2, Slice = { Rect.new(4, 51, 422, 53), 104 }, Transparency = 0.9 },
		{ "CoinBack", "rbxassetid://87101936803049", 0.1075, 0.5004, 0.2226, 1.0417, 3, Color = INK_DARK },
		{ "Coin", "rbxassetid://125777967907277", 0.1053, 0.4886, 0.1698, 0.8523, 4 },
	},
	-- the arrival shine: the panel's shape without its edge (CurrencyFill), white, swept by a band
	Shine = { "Shine", "rbxassetid://107188296965533", 0.5396, 0.5015, 0.8755, 1.0038, 2, Slice = { Rect.new(23, 52, 404, 54), 106 }, Transparency = 1 },
	-- the number: the preview's box (1690-1846, 34.3 px text centred), sized for scaled text as the import draws it
	PillAmount = { 0.5525, 0.4631, 0.5887, 0.75, 5 },
}

-- Feed px: the plate (the unit) and the import's CoinFeed box, raised 60 px (D15); a built feed sits x0.8 toward its
-- bottom centre (961, 842)
local PLATE = { X = 784, Y = 596, W = 354, H = 89 }
local FEED = { X = 819.8, Y = 620.6, W = 288, H = 220.8 }
local FEED_ANCHOR = Vector2.new(961, 842)
Coins.FeedScale = 0.8 -- (§2b)
local ROW_H = 40
Coins.Main = table.freeze({ X = 952, Y = 638.5, Coin = 45, Amount = 38.7, Reason = 24.4, Gap = 22 })
Coins.Bonus = table.freeze({ X = 962, Y = 685, Step = 35.5, Coin = 32, Amount = 26.8, Reason = 16.4, Gap = 18 })
Coins.History = table.freeze({
	X = 962,
	Pad = 4,
	Step = 36,
	Coin = table.freeze({ 37, 34 }),
	Amount = table.freeze({ 30.4, 28.1 }),
	Reason = 17,
	Gap = 18,
	Alpha = table.freeze({ 0.42, 0.22 }),
})
-- feed px: the preview's 6 / 4 px strokes drawn under the fill, and its text shadows 3 / 2 px down (35 % black); a
-- template stroke with a BaseThickness keeps it (UiScale's 1080p px)
Coins.Stroke = table.freeze({ Amount = 3, Reason = 2 })
Coins.Shade = table.freeze({ Amount = 3, Reason = 2, Alpha = 0.35 })
-- Currency px (the Figma frame's): the pill's coin, and the import's Currency box; a built pill sits x0.85 toward
-- (1887, 540)
local PILL_COIN = { X = 1627, Y = 517, W = 45, H = 45 }
local PILL = { X = 1621.6, Y = 513.7, W = 265, H = 52.8 }
local PILL_ANCHOR = Vector2.new(1887, 540)
Coins.PillScale = 0.85 -- (§2b)
Coins.PillText = 34.3
Coins.FlySize = 30 -- design px
local SPRITES = 24
local WHOLE = { X = 0, Y = 0, W = 1, H = 1 }

export type Box = { X: number, Y: number, W: number, H: number }
export type Layout = {
	Left: number,
	Width: number,
	CoinX: number,
	AmountX: number,
	AmountW: number,
	ReasonX: number,
	ReasonW: number,
}
export type Context = { Screen: Instance?, Store: any?, Gui: Instance?, Now: number?, Goo: any?, Transitions: any? }

------------------------------------------------------------------------------------------------
-- Curves: Final.Goo's when it is there; this copy (the preview's) when it is not
------------------------------------------------------------------------------------------------

local function clamp(x: number, a: number, b: number): number
	return math.max(a, math.min(b, x))
end
local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end
local function u01(t: number, d: number): number
	return clamp(t / d, 0, 1)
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
local function inBack(u: number, s: number?): number
	local k = s or 1.70158
	return u * u * ((k + 1) * u - k)
end
local function inOutSine(u: number): number
	return -(math.cos(math.pi * u) - 1) / 2
end

local Kit = {} -- the part of Final.Goo this module uses
Kit.Gold = GOLD
function Kit.pop(t: number, dur: number?, from: number?, peak: number?): number
	local d, f, p = dur or 0.3, from or 0, peak or 1.15
	if t <= 0 then
		return f
	end
	local u = t / d
	if u >= 1 then
		return 1
	end
	if u < 0.55 then
		return lerp(f, p, outQuart(u / 0.55))
	end
	return lerp(p, 1, outCubic((u - 0.55) / 0.45))
end
function Kit.bump(t: number, dur: number?, peak: number?): number
	local d, p = dur or 0.28, peak or 1.15
	if t <= 0 or t >= d then
		return 1
	end
	local u = t / d
	if u < 0.3 then
		return lerp(1, p, outQuart(u / 0.3))
	end
	return lerp(p, 1, outCubic((u - 0.3) / 0.7))
end
-- the calmed plate pop (PlatePop x0.7 -> 1.04 -> 1 at ts 2.2, no turn) + the wiggle giggle from 0.18 s before it lands
-- (x1.02 / x0.96, 1.6 deg) + the dry-away (ts 1.6) once it started leaving xt s ago
function Kit.plateMotion(at: number, xt: number?): { sx: number, sy: number, rot: number, alpha: number }
	local tp = at / 2.2
	local s, a = 0.7, 0
	if tp > 0 then
		a = clamp(tp / 0.04, 0, 1)
		s = if tp < 0.08 then lerp(0.7, 1.04, outQuart(tp / 0.08)) else lerp(1.04, 1, outCubic(clamp((tp - 0.08) / 0.12, 0, 1)))
	end
	local ds, da = 1, 1
	if xt ~= nil and xt > 0 then
		local u = clamp(xt / 1.6 / 0.16, 0, 1)
		u *= u
		ds, da = 1 - 0.15 * u, 1 - u
	end
	local wt = at - 0.18
	local wx, wy, wr = 1, 1, 0
	if wt > 0 and wt <= 1 then
		local k = math.exp(-wt / 0.2)
		local w = math.sin(2 * math.pi * 4 * wt)
		wx, wy = 1 + 0.02 * k * w, 1 - 0.04 * k * w
		wr = 1.6 * math.exp(-wt / 0.24) * math.sin(2 * math.pi * 3 * wt)
	end
	return { sx = s * ds * wx, sy = s * ds * wy, rot = wr, alpha = a * da }
end
function Kit.dropNudge(i: number, at: number): (number, number)
	local dt = at - 0.08 - (i - 1) * 0.03
	if dt <= 0 then
		return 0, 1
	end
	return Kit.pop(dt, 0.22, 0, 1.1), 1 - outCubic(u01(dt, 0.22))
end
function Kit.teamInk(store: any, teamId: number?, myTeamId: number?): Color3
	if store ~= nil and teamId ~= nil then
		local ok, color = pcall(function()
			return store:TeamColor(teamId)
		end)
		if ok and typeof(color) == "Color3" then
			return color
		end
	end
	if teamId ~= nil and myTeamId ~= nil then
		return if teamId == myTeamId then Color3.fromRGB(162, 240, 12) else Color3.fromRGB(253, 58, 228)
	end
	return WHITE
end
function Kit.esc(text: string): string
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;"):gsub("'", "&apos;"))
end
function Kit.rich(text: string, color: Color3?): string
	if color == nil then
		return Kit.esc(text)
	end
	return string.format('<font color="#%s">%s</font>', color:ToHex(), Kit.esc(text))
end
function Kit.comma(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local negative = string.sub(s, 1, 1) == "-"
	if negative then
		s = string.sub(s, 2)
	end
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return (if negative then "-" else "") .. out
end
function Kit.enabled(screen: Instance?): boolean
	return screen == nil or screen:GetAttribute("GooFx") ~= false
end

-- Final.Goo (a sibling) when it loads with everything this module calls; else the copy above
local KIT_NEEDS = { "plateMotion", "dropNudge", "pop", "bump", "teamInk", "rich", "comma", "enabled" }
local function kitOf(goo: any): (any, string)
	if type(goo) ~= "table" or typeof(goo.Gold) ~= "Color3" then
		return Kit, "Local"
	end
	for _, name in KIT_NEEDS do
		if type(goo[name]) ~= "function" then
			return Kit, "Local"
		end
	end
	return goo, "Goo"
end
local function siblingGoo(): any
	local parent = script.Parent
	local node = if parent ~= nil then parent:FindFirstChild("Goo") else nil
	if node == nil or not node:IsA("ModuleScript") then
		return nil
	end
	local ok, value = pcall(require, node)
	return if ok then value else nil
end
local SiblingGoo: any = siblingGoo()

-- UiScreens.Transitions (the screens' show / hide fades), found as the top-10 row finds it; nil in a bare copy
local function transitionsModule(): any
	local controllers = script:FindFirstAncestor("Controllers")
	local uiScreens = if controllers ~= nil then controllers:FindFirstChild("UiScreens") else nil
	local module = if uiScreens ~= nil then uiScreens:FindFirstChild("Transitions") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, value = pcall(require, module)
	return if ok and type(value) == "table" and type((value :: any).IsRunning) == "function" then value else nil
end

------------------------------------------------------------------------------------------------
-- Pure
------------------------------------------------------------------------------------------------

-- FredokaOne advance widths at 100 px for ASCII 32 .. 126: StripFeed's table (measured in Studio with
-- TextService:GetTextBoundsAsync, 2026-10-19); kerning left out
local ADVANCE: { number } = {
	21, 22, 35.5, 62, 39.5, 69.5, 62, 17.5, 32, 32, 42, 44, 20, 36, 19.5, 43.5,
	50.5, 34, 50.5, 50.5, 49, 44, 46.5, 46.5, 48.5, 46.5, 20, 19.5, 52, 39.5, 52, 42.5,
	75.5, 63.5, 53.5, 56.5, 58.5, 53, 53, 59.5, 58, 21.5, 45.5, 53, 49, 72.5, 60, 64.5,
	52.5, 69, 52.5, 48.5, 60.5, 60.5, 65, 83, 61.5, 57, 53.5, 29, 44, 29, 43.5, 68.5,
	40, 49.5, 49, 43, 49.5, 47.5, 37.5, 48.5, 50.5, 21, 21, 44.5, 27, 70.5, 50.5, 50,
	48.5, 48.5, 38, 40.5, 37.5, 50.5, 53, 66, 47, 50, 48.5, 31.5, 18, 31.5, 54,
}
local AVERAGE = 51.5 -- a letter outside ASCII

-- `text`'s width in px at `size` px (FredokaOne)
function Coins.textWidth(text: string, size: number): number
	local total = 0
	local ok = pcall(function()
		for _, code in utf8.codes(text) do
			total += if code >= 32 and code <= 126 then ADVANCE[code - 31] else AVERAGE
		end
	end)
	if not ok then
		total = #text * AVERAGE
	end
	return total * size / 100
end

-- A line centred on x = cx (feed px): the coin, 3 px, the amount, `gap`, the reason (the preview's layoutRow)
function Coins.rowLayout(cx: number, coin: number, amountPx: number, reasonPx: number, amount: string, reason: string, gap: number): Layout
	local wa = Coins.textWidth(amount, amountPx)
	local wr = Coins.textWidth(reason, reasonPx)
	local width = coin + 3 + wa + gap + wr
	local left = cx - width / 2
	return {
		Left = left,
		Width = width,
		CoinX = left + coin / 2,
		AmountX = left + coin + 3,
		AmountW = wa,
		ReasonX = left + coin + 3 + wa + gap,
		ReasonW = wr,
	}
end

-- (D16, D30) A line's words as (RichText, plain): "Splatted <Name>!" with the name in its team's ink, "Headshot!",
-- "Dominating!", "Assist!"; another kind shows its label
function Coins.reasonFor(kind: string, name: string?, ink: Color3?, label: string?, rich: ((string, Color3?) -> string)?): (string, string)
	local paint = rich or Kit.rich
	if kind == "Splat" then
		local word = Coins.Words.Splat
		if name == nil or name == "" then
			return paint(word .. "!", nil), word .. "!"
		end
		return paint(word .. " ", nil) .. paint(name, ink) .. paint("!", nil), word .. " " .. name .. "!"
	end
	local word = (Coins.Words :: any)[kind]
	if type(word) ~= "string" then
		local text = if type(label) == "string" and label ~= "" then label else kind
		word = if string.sub(text, -1) == "!" then text else text .. "!"
	end
	return paint(word, nil), word
end

-- (M5) how many coins fly for an amount: 3 to 6
function Coins.coinCount(amount: number): number
	return math.clamp(math.round(amount / 4), 3, 6)
end

-- (M5) a flying coin at u (0..1 of its flight) from (x0, y0) to (x1, y1), design px: x, y, scale, flip (its width
-- factor as it spins), alpha. `index` (0-based) lifts every third coin's arc a little.
function Coins.flight(u: number, x0: number, y0: number, x1: number, y1: number, index: number): (number, number, number, number, number)
	local e = inOutSine(clamp(u, 0, 1))
	local x = lerp(x0, x1, e)
	local y = lerp(y0, y1, e) - 150 * math.sin(math.pi * u) - 10 * (index % 3)
	local flip = math.abs(math.cos(math.rad(u * 540)))
	return x, y, lerp(0.8, 1.3, u), flip, if u < 0.1 then u / 0.1 else 1
end

-- (B2 / B4) the pill's slide (design px right of its spot): in with outBack over 0.4 s, out with inBack over 0.35 s
function Coins.pillSlide(inAge: number?, outAge: number?): number
	local dx = Coins.PillSlide
	if inAge ~= nil then
		dx = Coins.PillSlide * (1 - outBack(u01(inAge, 0.4), 1.3))
	end
	if outAge ~= nil and outAge > 0 then
		dx = Coins.PillSlide * inBack(u01(outAge, 0.35), 1.4)
	end
	return dx
end

-- (B2) the shine crossing the pill's panel at sh (0..1): its alpha and its band's UIGradient offset (a 46 px band from
-- 60 px before the panel to 260 px into it, as the preview; the Figma panel is 237.12 px wide)
function Coins.shineBand(sh: number): (number, number)
	if not (sh > 0 and sh < 1) then
		return 0, -1
	end
	local centre = lerp(-60, 260, sh) + 23
	return 0.35 * math.sin(math.pi * sh), centre / 237.12 - 0.5
end

-- §2b: the design rects of a built CoinFeed / Currency (each shrinks toward its own anchor)
function Coins.feedRect(): Box
	local s = Coins.FeedScale
	return { X = FEED_ANCHOR.X + (FEED.X - FEED_ANCHOR.X) * s, Y = FEED_ANCHOR.Y + (FEED.Y - FEED_ANCHOR.Y) * s, W = FEED.W * s, H = FEED.H * s }
end
function Coins.pillRect(): Box
	local s = Coins.PillScale
	return { X = PILL_ANCHOR.X + (PILL.X - PILL_ANCHOR.X) * s, Y = PILL_ANCHOR.Y + (PILL.Y - PILL_ANCHOR.Y) * s, W = PILL.W * s, H = PILL.H * s }
end

------------------------------------------------------------------------------------------------
-- Instances
------------------------------------------------------------------------------------------------

-- a line's text: Box is what is placed (the label itself, or the frame holding it), Shade its driven shadow copy
type TextPart = {
	Box: GuiObject,
	Label: TextLabel,
	Shade: TextLabel?,
	ShadeBase: number, -- the shade's transparency at full alpha
	ShadeSource: TextLabel?, -- the template Shadow whose look the shade takes (read at rest: takeLooks)
	ShadeDrop: number?, -- inside a frame: the template shadow's offset, a fraction of the box height
	Wrapped: boolean,
}
type Line = {
	Holder: GuiObject?, -- the row's frame (nil on the unit: the main line's parts sit on it)
	Coin: GuiObject?,
	Amount: TextPart?,
	Reason: TextPart?,
}
-- Base = the authored transparency, read at rest (takeLooks): nil until then
type Layer = { Gui: GuiObject, Base: number? }
type Drop = { Gui: GuiObject, Home: UDim2, Size: UDim2, Base: number?, CX: number, CY: number }
type Home = { Position: UDim2, Size: UDim2, Anchor: Vector2 }

local function mark(self: any, instance: Instance): Instance
	instance:SetAttribute(RUNTIME, true)
	instance.Archivable = false
	table.insert(self._made, instance)
	return instance
end

-- a copy of a part, even one this module made (Clone gives nil for a non-Archivable instance)
local function copyOf(source: Instance): Instance
	local archivable = source.Archivable
	source.Archivable = true
	local copy = source:Clone()
	source.Archivable = archivable
	return copy
end

local function gui(parent: Instance?, name: string): GuiObject?
	local node = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if node ~= nil and node:IsA("GuiObject") then node else nil
end

-- a designer text: the TextLabel itself, or the one inside a Frame ("Text", else the first)
local function labelOf(node: Instance?): TextLabel?
	if node == nil then
		return nil
	end
	if node:IsA("TextLabel") then
		return node
	end
	local inner = node:FindFirstChild("Text")
	if inner ~= nil and inner:IsA("TextLabel") then
		return inner
	end
	return node:FindFirstChildWhichIsA("TextLabel", true) :: TextLabel?
end

local function newFrame(self: any, name: string, parent: Instance, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.ZIndex = z
	mark(self, f)
	f.Parent = parent
	return f
end

local function newImage(self: any, name: string, parent: Instance, z: number, image: string): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Name = name
	i.BackgroundTransparency = 1
	i.BorderSizePixel = 0
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.ZIndex = z
	i.Image = image
	i.ScaleType = Enum.ScaleType.Stretch
	mark(self, i)
	i.Parent = parent
	return i
end

-- a picture from Coins.Art ({ name, image, cx, cy, w, h, z, Slice?, Color?, Transparency? } in its parent's scale units)
local function artImage(self: any, parent: Instance, spec: { any }): ImageLabel
	local look: any = spec
	local image = newImage(self, spec[1], parent, spec[7], spec[2])
	image.Position = UDim2.fromScale(spec[3], spec[4])
	image.Size = UDim2.fromScale(spec[5], spec[6])
	if look.Slice ~= nil then
		image.ScaleType = Enum.ScaleType.Slice
		image.SliceCenter = look.Slice[1]
		image:SetAttribute(SLICE_PNG, look.Slice[2])
	end
	if look.Color ~= nil then
		image.ImageColor3 = look.Color
	end
	if look.Transparency ~= nil then
		image.ImageTransparency = look.Transparency
	end
	return image
end

-- a 9-slice picture's SliceScale = its height / its png's (assets.json's rule: the fixed ends keep the design aspect while
-- the part scales with the screen and the animation)
local function sliceFit(item: GuiObject?)
	if item == nil or not item:IsA("ImageLabel") or item.ScaleType ~= Enum.ScaleType.Slice then
		return
	end
	local png = item:GetAttribute(SLICE_PNG)
	local h = item.AbsoluteSize.Y
	if type(png) ~= "number" or png <= 0 or h <= 0 then
		return
	end
	local scale = h / png
	if math.abs(item.SliceScale - scale) > 1e-3 then
		item.SliceScale = scale
	end
end

local function newLabel(self: any, name: string, parent: Instance, z: number, color: Color3, rich: boolean): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.ZIndex = z
	l.FontFace = FONT
	l.TextColor3 = color
	l.TextScaled = false
	l.TextSize = 14
	l.TextWrapped = false
	l.RichText = rich
	l.Text = ""
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.TextYAlignment = Enum.TextYAlignment.Center
	local stroke = Instance.new("UIStroke")
	stroke.Color = OUTLINE
	stroke.Thickness = 1
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = l
	mark(self, l)
	l.Parent = parent
	return l
end

-- a label is drawn at the size this module computes, centred, from RichText (no TextScaled, no UiScale FitLine)
local function exact(label: TextLabel?)
	if label == nil then
		return
	end
	label.TextScaled = false
	label.TextWrapped = false
	label.RichText = true
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	local big = label:FindFirstChild("BigText") -- UiScale's enlargement of a tall FitLine label
	if big ~= nil and big:IsA("UIScale") then
		big:Destroy()
	end
	if label:GetAttribute("FitLine") == true then
		label:SetAttribute("FitLine", false)
		-- UiScale keeps re-fitting a FitLine label it watches (TextScaled back on at every size change of its box) and
		-- never reads the attribute again: the label leaves its parent and comes back, so UiScale forgets it
		local parent = label.Parent
		if parent ~= nil then
			label.Parent = nil
			label.Parent = parent
		end
	end
end

-- a shade lays its words out exactly like its label: the same font and line (its size, words and box are drawn with it)
local function sameType(shade: TextLabel, label: TextLabel)
	shade.FontFace = label.FontFace
	shade.LineHeight = label.LineHeight
	shade.TextTruncate = label.TextTruncate
	shade.MaxVisibleGraphemes = label.MaxVisibleGraphemes
end

local function unscaled(label: TextLabel?)
	if label ~= nil and label.TextScaled then
		label.TextScaled = false
	end
end

-- plain words for a RichText label (& < > " ' escaped)
local function richPlain(text: string): string
	if string.find(text, "[&<>\"']") == nil then
		return text
	end
	return Kit.esc(text)
end

local function strokeOf(label: Instance?): UIStroke?
	if label == nil then
		return nil
	end
	local stroke = label:FindFirstChildOfClass("UIStroke")
	return stroke
end

-- (cx, cy, w, h) in a space's px, as AnchorPoint 0.5 scale units of that space
local function place(item: GuiObject?, cx: number, cy: number, w: number, h: number, space: Box)
	if item == nil then
		return
	end
	local anchor = Vector2.new(0.5, 0.5)
	if item.AnchorPoint ~= anchor then
		item.AnchorPoint = anchor
	end
	local position = UDim2.fromScale((cx - space.X) / space.W, (cy - space.Y) / space.H)
	if item.Position ~= position then
		item.Position = position
	end
	local size = UDim2.fromScale(math.max(w, 0) / space.W, math.max(h, 0) / space.H)
	if item.Size ~= size then
		item.Size = size
	end
end

-- a child's rect in its parent's px (scale units; Offset is left out, as every template part uses scale)
local function boxIn(item: GuiObject, parent: Box): Box
	local p, s, a = item.Position, item.Size, item.AnchorPoint
	local w, h = s.X.Scale * parent.W, s.Y.Scale * parent.H
	return { X = parent.X + p.X.Scale * parent.W - a.X * w, Y = parent.Y + p.Y.Scale * parent.H - a.Y * h, W = w, H = h }
end

-- a part's design rect (1920 x 1080 px, or the Screen's DW / DH) from its scale units up to the Screen
local function designRect(item: GuiObject, screen: Instance): Box
	local chain: { GuiObject } = {}
	local node: Instance? = item
	while node ~= nil and node ~= screen do
		if node:IsA("GuiObject") then
			table.insert(chain, 1, node)
		end
		node = node.Parent
	end
	local dw, dh = screen:GetAttribute("DW"), screen:GetAttribute("DH")
	local box: Box = { X = 0, Y = 0, W = if type(dw) == "number" then dw else 1920, H = if type(dh) == "number" then dh else 1080 }
	for _, part in chain do
		box = boxIn(part, box)
	end
	return box
end

-- The px space of a box from one of its parts whose spot is known (`known` in px): the part's width sets the scale
-- (px are square: the box's design aspect sets its height) and its centre the origin
local function calibrate(box: GuiObject, partRel: Box, known: Box, screen: Instance): Box?
	if partRel.W <= 1e-6 then
		return nil
	end
	local design = designRect(box, screen)
	local w = known.W / partRel.W
	local h = if design.W > 0 then w * design.H / design.W else w
	return {
		X = known.X + known.W / 2 - (partRel.X + partRel.W / 2) * w,
		Y = known.Y + known.H / 2 - (partRel.Y + partRel.H / 2) * h,
		W = w,
		H = h,
	}
end

-- moves a part's anchor to its centre without moving it (the unit pops about its centre)
local function centreAnchor(item: GuiObject)
	local a = item.AnchorPoint
	if a == Vector2.new(0.5, 0.5) then
		return
	end
	local p, s = item.Position, item.Size
	item.AnchorPoint = Vector2.new(0.5, 0.5)
	item.Position = UDim2.new(
		p.X.Scale + (0.5 - a.X) * s.X.Scale,
		p.X.Offset + (0.5 - a.X) * s.X.Offset,
		p.Y.Scale + (0.5 - a.Y) * s.Y.Scale,
		p.Y.Offset + (0.5 - a.Y) * s.Y.Offset
	)
end

local function setVisible(item: GuiObject?, on: boolean)
	if item ~= nil and item.Visible ~= on then
		item.Visible = on
	end
end
local function setText(label: TextLabel?, text: string)
	if label ~= nil and label.Text ~= text then
		label.Text = text
	end
end
local function setColor(label: TextLabel?, color: Color3)
	if label ~= nil and label.TextColor3 ~= color then
		label.TextColor3 = color
	end
end
local function setSize(label: TextLabel?, size: number)
	local s = clamp(size, 1, 100)
	if label ~= nil and math.abs(label.TextSize - s) > 0.01 then
		label.TextSize = s
	end
end
-- a label's outline: a template stroke with a BaseThickness keeps it (UiScale's 1080p px x the screen's scale), else
-- `base` feed px; both grow with the animation's scale
local function setStroke(label: TextLabel?, base: number, k: number, screenK: number, anim: number)
	local stroke = strokeOf(label)
	if stroke == nil then
		return
	end
	local authored = stroke:GetAttribute("BaseThickness")
	local thickness = if type(authored) == "number" then authored * screenK * anim else base * k
	if math.abs(stroke.Thickness - thickness) > 0.01 then
		stroke.Thickness = thickness
	end
end

local function transparencyOf(item: GuiObject): number
	if item:IsA("ImageLabel") or item:IsA("ImageButton") then
		return (item :: any).ImageTransparency
	elseif item:IsA("TextLabel") then
		return item.TextTransparency
	end
	return item.BackgroundTransparency
end

-- True for the frame being stepped while the screen's own show / hide fade (UiScreens.Transitions) runs: the fade owns
-- every transparency it recorded until it ends (it writes them back then), so `fade` leaves them alone
local suspended = false

-- a driven part's alpha (0..1) over its full look (`base` = its transparency at full alpha): text + its strokes, a
-- picture, or a shape; written against the live values every frame (nothing cached), so a fade's write-back heals at the
-- next quiet Step
local function fade(item: GuiObject?, alpha: number, base: number?)
	if item == nil or suspended then
		return
	end
	local b = base or 0
	local t = 1 - clamp(alpha, 0, 1) * (1 - b)
	if item:IsA("TextLabel") then
		if math.abs(item.TextTransparency - t) > 1e-3 then
			item.TextTransparency = t
		end
	elseif item:IsA("ImageLabel") or item:IsA("ImageButton") then
		local image = item :: any
		if math.abs(image.ImageTransparency - t) > 1e-3 then
			image.ImageTransparency = t
		end
	elseif math.abs(item.BackgroundTransparency - t) > 1e-3 then
		item.BackgroundTransparency = t
	end
	for _, child in item:GetChildren() do
		if child:IsA("UIStroke") and math.abs(child.Transparency - t) > 1e-3 then
			child.Transparency = t
		end
	end
end

-- a part scaled about its home centre (sx, sy of its home size)
local function scaleAbout(item: GuiObject?, home: Home?, sx: number, sy: number)
	if item == nil or home == nil then
		return
	end
	local s = home.Size
	local size = UDim2.new(s.X.Scale * sx, s.X.Offset * sx, s.Y.Scale * sy, s.Y.Offset * sy)
	local a = home.Anchor
	local p = home.Position
	local position = UDim2.new(
		p.X.Scale + (0.5 - a.X) * (s.X.Scale - size.X.Scale),
		p.X.Offset + (0.5 - a.X) * (s.X.Offset - size.X.Offset),
		p.Y.Scale + (0.5 - a.Y) * (s.Y.Scale - size.Y.Scale),
		p.Y.Offset + (0.5 - a.Y) * (s.Y.Offset - size.Y.Offset)
	)
	if item.Size ~= size then
		item.Size = size
	end
	if item.Position ~= position then
		item.Position = position
	end
end

local function homeOf(item: GuiObject?): Home?
	if item == nil then
		return nil
	end
	return { Position = item.Position, Size = item.Size, Anchor = item.AnchorPoint }
end

------------------------------------------------------------------------------------------------
-- Binding (the template's parts by their CONTRACT names; any missing one is built)
------------------------------------------------------------------------------------------------

local function newShade(self: any, name: string, parent: Instance, z: number, font: Font): TextLabel
	local shade = newLabel(self, name, parent, z, BLACK, false)
	shade.FontFace = font
	local stroke = strokeOf(shade)
	if stroke ~= nil then
		stroke.Color = BLACK
	end
	return shade
end

-- a line's Amount / Reason: a TextLabel (its shade a sibling "<name>Shade"), or a Frame holding Text (+ Shadow) as the
-- import draws them (the Shadow is hidden and a copy "Shade" is driven: UiScale mirrors Text's RichText into a
-- "Shadow", tags and all); built when missing
local function bindText(self: any, holder: GuiObject, name: string, z: number, color: Color3): TextPart
	local base = 1 - Coins.Shade.Alpha
	local node = holder:FindFirstChild(name)
	if node ~= nil and node:IsA("TextLabel") then
		exact(node)
		local shade = holder:FindFirstChild(name .. "Shade")
		if shade == nil or not shade:IsA("TextLabel") then
			shade = newShade(self, name .. "Shade", holder, math.max(node.ZIndex - 1, 1), node.FontFace)
		end
		exact(shade :: TextLabel)
		sameType(shade :: TextLabel, node)
		setVisible(node, false)
		setVisible(shade :: TextLabel, false)
		return { Box = node, Label = node, Shade = shade :: TextLabel, ShadeBase = base, ShadeSource = nil, ShadeDrop = nil, Wrapped = false }
	end
	local label = if node ~= nil and node:IsA("GuiObject") then labelOf(node) else nil
	if node ~= nil and label ~= nil then
		local box = node :: GuiObject
		exact(label)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(1, 1)
		local shadow = box:FindFirstChild("Shadow")
		local shade: TextLabel
		local drop: number? = nil
		local source: TextLabel? = nil
		if shadow ~= nil and shadow:IsA("TextLabel") then
			source = shadow -- its transparency is read at rest (a screen fade may be driving it now)
			drop = shadow.Position.Y.Scale - 0.5
			shadow.Visible = false
			local copy = copyOf(shadow) :: TextLabel
			copy.Name = "Shade"
			if copy:GetAttribute("FitLine") ~= nil then
				copy:SetAttribute("FitLine", false) -- before it joins the screen: UiScale never watches it
			end
			for _, child in copy:GetChildren() do
				if not child:IsA("UIStroke") then
					child:Destroy()
				end
			end
			mark(self, copy)
			copy.Parent = box
			shade = copy
		else
			shade = newShade(self, "Shade", box, math.max(label.ZIndex - 1, 1), label.FontFace)
		end
		exact(shade)
		sameType(shade, label)
		setVisible(box, false)
		return { Box = box, Label = label, Shade = shade, ShadeBase = base, ShadeSource = source, ShadeDrop = drop, Wrapped = true }
	end
	local made = newLabel(self, name, holder, z, color, true)
	local shade = newShade(self, name .. "Shade", holder, math.max(z - 1, 1), FONT)
	exact(shade)
	sameType(shade, made)
	setVisible(made, false)
	setVisible(shade, false)
	return { Box = made, Label = made, Shade = shade, ShadeBase = base, ShadeSource = nil, ShadeDrop = nil, Wrapped = false }
end

-- a line's Coin, Amount and Reason in `holder`, built where missing
local function bindLine(self: any, holder: GuiObject, z: number, coinImage: string): Line
	local coin = gui(holder, "Coin")
	if coin == nil then
		coin = newImage(self, "Coin", holder, z + 2, coinImage)
	end
	setVisible(coin, false)
	return {
		Holder = holder,
		Coin = coin,
		Amount = bindText(self, holder, "Amount", z + 3, GOLD),
		Reason = bindText(self, holder, "Reason", z + 3, WHITE),
	}
end

-- a row (Bonus<i> / Hist<i>): the template's, else a copy of the template's row before it (its look), else a new frame
-- (a history line is a CanvasGroup, as the import draws it: it fades as one)
local function rowFrame(self: any, feed: GuiObject, name: string, index: number, z: number): GuiObject
	local existing = gui(feed, name .. index)
	if existing ~= nil then
		return existing
	end
	local source = gui(feed, name .. (index - 1))
	if source ~= nil and source:GetAttribute(RUNTIME) ~= true then
		local copy = copyOf(source) :: GuiObject
		copy.Name = name .. index
		mark(self, copy)
		copy.Parent = feed
		table.insert(self._twins, { Copy = copy, Source = source }) -- it takes the source's looks at rest (takeLooks)
		return copy
	end
	if name == "Hist" then
		local group = Instance.new("CanvasGroup")
		group.Name = name .. index
		group.BackgroundTransparency = 1
		group.BorderSizePixel = 0
		group.AnchorPoint = Vector2.new(0.5, 0.5)
		group.ZIndex = z
		mark(self, group)
		group.Parent = feed
		return group
	end
	return newFrame(self, name .. index, feed, z)
end

local function bindFeed(self: any)
	local screen = self._screen :: Instance
	local feed = gui(screen, "CoinFeed")
	if feed ~= nil and feed:FindFirstChild("Unit") == nil and feed:FindFirstChild("Line1") ~= nil then
		-- today's coin feed (Line1 / Line2 prototypes): GameplayHUDNew's; this one is built beside it
		feed = gui(screen, "CoinFeedFinal")
	end
	local built = feed == nil
	if feed == nil then
		local rect = Coins.feedRect()
		local made = newFrame(self, if screen:FindFirstChild("CoinFeed") ~= nil then "CoinFeedFinal" else "CoinFeed", screen, 4)
		made.Position = UDim2.fromScale((rect.X + rect.W / 2) / 1920, (rect.Y + rect.H / 2) / 1080)
		made.Size = UDim2.fromScale(rect.W / 1920, rect.H / 1080)
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = FEED.W / FEED.H
		ratio.Parent = made
		feed = made
	end
	local f = feed :: GuiObject
	self._feed = f
	self._built.CoinFeed = if built then "Runtime" else "Template"
	-- the rows, before anything is bound (a missing row copies the template's row before it)
	local bonusFrames, histFrames = {}, {}
	for i = 1, Coins.MaxBonus do
		bonusFrames[i] = rowFrame(self, f, "Bonus", i, 2)
	end
	for i = 1, Coins.MaxHistory do
		histFrames[i] = rowFrame(self, f, "Hist", i, 1)
	end
	-- the feed px of the box, calibrated on its plate
	local unit = gui(f, "Unit")
	local plate = if unit ~= nil then gui(unit, "Plate") else nil
	local space: Box? = nil
	if unit ~= nil and plate ~= nil then
		space = calibrate(f, boxIn(plate :: GuiObject, boxIn(unit :: GuiObject, WHOLE)), PLATE, screen)
	end
	self._feedPx = space or FEED
	local feedPx = self._feedPx :: Box
	-- the unit: the plate and the newest line, popping about its centre
	if unit == nil then
		unit = newFrame(self, "Unit", f, 3)
		place(unit, PLATE.X + PLATE.W / 2, PLATE.Y + PLATE.H / 2, PLATE.W, PLATE.H, feedPx)
	end
	local u = unit :: GuiObject
	centreAnchor(u)
	self._unit = u
	self._unitHome = u.Size
	self._unitRotation = u.Rotation
	self._unitBox = boxIn(u, feedPx)
	-- the plate: its picture layers (each fades from its own look) and five droplets
	if plate == nil then
		local made = newFrame(self, "Plate", u, 1)
		made.Position = UDim2.fromScale(0.5, 0.5)
		made.Size = UDim2.fromScale(1, 1)
		for _, spec in Coins.Art.Plate do
			artImage(self, made, spec)
		end
		plate = made
	end
	local p = plate :: GuiObject
	self._plate = p
	self._plateHome = homeOf(p)
	self._plateBox = boxIn(p, self._unitBox)
	local plateBox = self._plateBox :: Box
	self._plateCentre = Vector2.new(plateBox.X + plateBox.W / 2, plateBox.Y + plateBox.H / 2)
	local dropSet: { [Instance]: boolean } = {}
	self._drops = {}
	for i, spec in Coins.Art.Drops do
		local drop = gui(p, "Drop" .. i) or artImage(self, p, spec)
		dropSet[drop] = true
		local box = boxIn(drop, plateBox)
		table.insert(self._drops, {
			Gui = drop,
			Home = drop.Position,
			Size = drop.Size,
			Base = nil, -- read at rest (takeLooks)
			CX = box.X + box.W / 2,
			CY = box.Y + box.H / 2,
		})
		setVisible(drop, false)
	end
	self._layers = {}
	for _, d in p:GetDescendants() do
		if d:IsA("GuiObject") and not dropSet[d] then
			table.insert(self._layers, { Gui = d, Base = nil }) -- read at rest (takeLooks)
		end
	end
	-- the newest line, on the unit
	local coinImage = Coins.Art.Coin
	local mainCoin = gui(u, "Coin")
	if mainCoin ~= nil and (mainCoin:IsA("ImageLabel") or mainCoin:IsA("ImageButton")) then
		coinImage = (mainCoin :: any).Image
	end
	self._coinImage = coinImage
	self._main = bindLine(self, u, 2, coinImage)
	self._main.Holder = nil
	local smear = gui(u, "Smear")
	if smear == nil then
		local made = newFrame(self, "Smear", u, 3)
		made.BackgroundColor3 = WHITE
		made.BackgroundTransparency = 1
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = made
		local gradient = Instance.new("UIGradient")
		gradient.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.1) })
		gradient.Parent = made
		smear = made
	end
	self._smear = smear
	setVisible(smear, false)
	-- the bonus and history lines
	self._bonusRows = {}
	for i = 1, Coins.MaxBonus do
		table.insert(self._bonusRows, bindLine(self, bonusFrames[i], 1, coinImage))
	end
	self._histRows = {}
	for i = 1, Coins.MaxHistory do
		table.insert(self._histRows, bindLine(self, histFrames[i], 1, coinImage))
	end
	setVisible(u, false)
	for _, line in self._bonusRows do
		setVisible(line.Holder, false)
	end
	for _, line in self._histRows do
		setVisible(line.Holder, false)
	end
	self._feedBox = designRect(f, screen)
end

local function bindPill(self: any)
	local screen = self._screen :: Instance
	local cur = gui(screen, "Currency")
	local built = cur == nil
	if cur == nil then
		local rect = Coins.pillRect()
		local made = newFrame(self, "Currency", screen, 6)
		made.Position = UDim2.fromScale((rect.X + rect.W / 2) / 1920, (rect.Y + rect.H / 2) / 1080)
		made.Size = UDim2.fromScale(rect.W / 1920, rect.H / 1080)
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = PILL.W / PILL.H
		ratio.Parent = made
		cur = made
	end
	local c = cur :: GuiObject
	self._cur = c
	self._curHome = c.Position
	self._built.Currency = if built then "Runtime" else "Template"
	-- the pictures where missing (Panel, Gloss, CoinBack, Coin)
	for _, spec in Coins.Art.Pill do
		if c:FindFirstChild(spec[1]) == nil and not (spec[1] == "CoinBack" and c:FindFirstChild("Well") ~= nil) then
			artImage(self, c, spec)
		end
	end
	local coin = gui(c, "Coin") :: GuiObject
	self._curCoin = coin
	self._curCoinHome = homeOf(coin)
	-- the pill's px (the Figma frame's), calibrated on its coin
	self._curPx = calibrate(c, boxIn(coin, WHOLE), PILL_COIN, screen) or PILL
	local amount = labelOf(c:FindFirstChild("Amount"))
	if amount == nil then
		local spec = Coins.Art.PillAmount
		local made = newLabel(self, "Amount", c, spec[5], WHITE, false)
		local stroke = strokeOf(made)
		if stroke ~= nil then
			stroke:Destroy() -- the preview's pill number has no outline
		end
		made.Position = UDim2.fromScale(spec[1], spec[2])
		made.Size = UDim2.fromScale(spec[3], spec[4])
		amount = made
	end
	self._curAmount = amount
	self._curAmountHome = homeOf(amount)
	-- the shine: the panel's shape without its edge (assets.json CurrencyFill), white, so the band keeps to the slanted,
	-- rounded panel; swept by a band
	local shine = gui(c, "Shine") or artImage(self, c, Coins.Art.Shine)
	local s = shine :: GuiObject
	local band = s:FindFirstChildOfClass("UIGradient")
	if band == nil then
		local made = Instance.new("UIGradient")
		mark(self, made)
		made.Parent = s
		band = made
	end
	local g = band :: UIGradient
	g.Rotation = 24 -- the preview's band leans like its skewX(-24)
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5 - 23 / 237.12, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(0.5 + 23 / 237.12, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	self._shine = s
	self._shineBand = g
	setVisible(s, false)
	setVisible(c, false)
	self._pillSlices = {}
	for _, d in c:GetDescendants() do
		if d:IsA("ImageLabel") and d:GetAttribute(SLICE_PNG) ~= nil then
			table.insert(self._pillSlices, d)
		end
	end
	self._curBox = designRect(c, screen)
	local coinBox = designRect(coin, screen)
	self._pillTarget = Vector2.new(coinBox.X + coinBox.W / 2, coinBox.Y + coinBox.H / 2)
	-- the flying coins' holder
	local holder = gui(screen, "FlyingCoins")
	self._built.FlyingCoins = if holder == nil then "Runtime" else "Template"
	if holder == nil then
		local made = newFrame(self, "FlyingCoins", screen, 30)
		made.Position = UDim2.fromScale(0.5, 0.5)
		made.Size = UDim2.fromScale(1, 1)
		holder = made
	end
	self._flyHolder = holder
	self._flyBox = designRect(holder :: GuiObject, screen)
end

------------------------------------------------------------------------------------------------
-- Construction
------------------------------------------------------------------------------------------------

export type Coins = typeof(setmetatable({} :: { [string]: any }, Coins))

-- the screen's own show / hide fade is running: it owns the transparencies it recorded until it ends
local function fadingNow(self: any): boolean
	local transitions = self._transitions
	local screenGui = self._fadeGui
	if transitions == nil or screenGui == nil then
		return false
	end
	local ok, value = pcall(transitions.IsRunning, screenGui)
	return ok and value == true
end

-- a copy's transparencies set to its source's, part by part (the properties a screen fade drives)
local function matchLooks(copy: Instance, source: Instance)
	if copy.ClassName ~= source.ClassName then
		return
	end
	local c, s = copy :: any, source :: any
	if copy:IsA("GuiObject") then
		c.BackgroundTransparency = s.BackgroundTransparency
		if copy:IsA("TextLabel") or copy:IsA("TextButton") or copy:IsA("TextBox") then
			c.TextTransparency = s.TextTransparency
			c.TextStrokeTransparency = s.TextStrokeTransparency
		elseif copy:IsA("ImageLabel") or copy:IsA("ImageButton") then
			c.ImageTransparency = s.ImageTransparency
		end
	elseif copy:IsA("UIStroke") then
		c.Transparency = s.Transparency
	end
	local twins = source:GetChildren()
	for i, child in copy:GetChildren() do
		local twin = twins[i]
		if twin ~= nil and twin.Name == child.Name then
			matchLooks(child, twin)
		end
	end
end

-- The authored looks this module fades from, read at rest: a screen fade drives every part (a clone made mid-fade
-- copies its driven values) and writes the recorded ones back when it ends, so a value read during one would be ~1
-- for good. Read at bind when no fade runs, else at the first Step after it.
local function takeLooks(self: any)
	self._looked = true -- once (a failure is not retried every frame: the parts left unread fade from fully seen)
	-- a row copied during a fade carries its source's driven values, and the fade, which never recorded the copy,
	-- never writes them back: it takes the source's, now written back
	for _, twin in self._twins do
		matchLooks(twin.Copy, twin.Source)
	end
	for _, layer in self._layers :: { Layer } do
		layer.Base = transparencyOf(layer.Gui)
	end
	for _, drop in self._drops :: { Drop } do
		drop.Base = transparencyOf(drop.Gui)
	end
	local lines = { self._main }
	for _, line in self._bonusRows do
		table.insert(lines, line)
	end
	for _, line in self._histRows do
		table.insert(lines, line)
	end
	for _, line in lines :: { Line } do
		for _, part in { line.Amount, line.Reason } :: { TextPart? } do
			if part ~= nil and part.ShadeSource ~= nil then
				part.ShadeBase = (part.ShadeSource :: TextLabel).TextTransparency
			end
		end
	end
end

-- (Step) the authored looks, at the first Step at rest
local function looks(self: any)
	if not self._looked and not self._fading then
		takeLooks(self)
	end
end

function Coins.new(ctx: Context?): Coins?
	local c: any = if type(ctx) == "table" then ctx else {}
	local screenGui = c.Gui or c.gui
	local screen = c.Screen or c.screen
	if screen == nil and typeof(screenGui) == "Instance" then
		screen = screenGui:FindFirstChild("Screen") or screenGui
	end
	if typeof(screen) ~= "Instance" or not (screen :: Instance):IsA("GuiBase2d") then
		warn("[Final.Coins] no Screen to bind: the coin feed stays still")
		return nil
	end
	local kit, kitName = kitOf(c.Goo or c.goo or SiblingGoo)
	local store = c.Store or c.store
	local now = c.Now or c.now
	local layer = if typeof(screenGui) == "Instance" and screenGui:IsA("LayerCollector") then screenGui else nil
	local self = setmetatable({
		_screen = screen,
		_gui = screenGui,
		_store = store,
		_kit = kit,
		_kitName = kitName,
		_transitions = c.Transitions or c.transitions or transitionsModule(),
		_fadeGui = layer or (screen :: Instance):FindFirstAncestorWhichIsA("LayerCollector"),
		_fading = false,
		_looked = false,
		_twins = {},
		_now = if type(now) == "number" then now else os.clock(),
		_made = {},
		_built = {},
		_group = nil,
		_hist = {},
		_pending = {},
		_flying = {},
		_elims = {},
		_calls = 0,
		_earned = 0,
		_balance = nil,
		_shownFrom = 0,
		_countAt = -INF,
		_lastChange = -INF,
		_inAt = -INF,
		_outAt = -INF,
		_bumpAt = -INF,
		_lastProfile = nil,
		_reward = nil,
		_payout = nil,
		_matchId = nil,
		_phone = false,
		_mapOpen = false,
		_visible = true,
		_device = nil,
		_sprites = {},
		_inspect = {},
		_xp = false, -- (2026-10-27 polish) Style = "XP"
		_xpStagger = 0.18,
		_xpClear = 0.1,
		_origin = nil :: any,
	}, Coins)
	bindFeed(self)
	bindPill(self)
	-- (2026-10-27 polish) Style = "XP" on the template's coin feed: Final.XPFeed shows the lines (their timing from
	-- Screen.XPFeed: Stagger apart, each showing Clear after it lands)
	do
		local me: any = self
		local root = screen :: Instance
		local styled = root:FindFirstChild("CoinFeed")
		me._xp = styled ~= nil and styled:GetAttribute("Style") == "XP"
		local xpFeed = root:FindFirstChild("XPFeed")
		if xpFeed ~= nil then
			local stagger, clear = xpFeed:GetAttribute("Stagger"), xpFeed:GetAttribute("Clear")
			me._xpStagger = if type(stagger) == "number" then stagger else 0.18
			me._xpClear = if type(clear) == "number" then clear else 0.1
		end
	end
	self._fading = fadingNow(self)
	if not self._fading then
		takeLooks(self) -- at rest (bound with the screen, before its fades); else at the first Step after the fade
	end
	-- the round and the payout already there at bind are not news
	if type(store) == "table" then
		local match = store.Match
		self._matchId = if type(match) == "table" then match.MatchId else nil
		self._reward = store.Reward
	end
	return self :: any
end

------------------------------------------------------------------------------------------------
-- Rewards
------------------------------------------------------------------------------------------------

local function localId(self: any): number?
	local store = self._store
	local player = if type(store) == "table" then store.Player else nil
	local id = if type(player) == "table" then player.CombatantId else nil
	return if type(id) == "number" then id else nil
end

-- the splatted player's name and team ink from an elimination (MatchHud's rule: VictimName, else the store's name)
local function victimOf(self: any, event: any): (string?, Color3?)
	if type(event) ~= "table" then
		return nil, nil
	end
	local store = self._store
	local id = event.VictimId
	local name = if type(event.VictimName) == "string" and event.VictimName ~= "" then event.VictimName else nil
	if name == nil and type(id) == "number" and store ~= nil then
		local ok, value = pcall(function()
			return store:Name(id)
		end)
		if ok and type(value) == "string" and value ~= "" then
			name = value
		end
	end
	local ink: Color3? = nil
	if type(id) == "number" and store ~= nil then
		local okTeam, team = pcall(function()
			return store:TeamOf(id)
		end)
		local okMine, mine = pcall(function()
			return store:LocalTeam()
		end)
		if okTeam and type(team) == "number" and team > 0 then
			ink = self._kit.teamInk(store, team, if okMine and type(mine) == "number" then mine else nil)
		end
	end
	return name, ink
end

-- the elimination this splat line belongs to: OnEvent's at the same now, credited to the viewer
local function eventAt(self: any, at: number): any
	local me = localId(self)
	for i = #self._elims, 1, -1 do
		local seen = self._elims[i]
		local event = seen.Event
		if math.abs(seen.At - at) < 1e-3 and (me == nil or (event.KillerId == me and event.VictimId ~= me)) then
			return event
		end
	end
	return nil
end

-- a line's words; a splat whose elimination has not arrived yet keeps NeedsName (resolved at the next Step)
local function wordsFor(self: any, entry: any): (string, string, boolean)
	if entry.Kind ~= "Splat" then
		local rich, plain = Coins.reasonFor(entry.Kind, nil, nil, entry.Label, self._kit.rich)
		return rich, plain, false
	end
	local event = entry.Event or eventAt(self, entry.CalledAt)
	if event == nil then
		local rich, plain = Coins.reasonFor("Splat", nil, nil, nil, self._kit.rich)
		return rich, plain, true
	end
	local name, ink = victimOf(self, event)
	local rich, plain = Coins.reasonFor("Splat", name, ink, nil, self._kit.rich)
	return rich, plain, false
end

local function feedToHud(self: any, x: number, y: number): (number, number)
	local b = self._feedBox :: Box
	local px = self._feedPx :: Box
	return b.X + (x - px.X) / px.W * b.W, b.Y + (y - px.Y) / px.H * b.H
end

local function shownTotal(g: any, now: number): number
	return lerp(g.From, g.Total, outCubic(u01(now - g.CountAt, Coins.Count)))
end

-- (M5) a line's coins leave its coin for the pill (main: from the reward's own line, which a late name can widen)
local function launch(self: any, amount: number, x: number, y: number, at: number, group: any, main: boolean, kind: string?, key: any?)
	local n = Coins.coinCount(amount)
	-- (2026-10-27 polish) Style = "XP": they leave once their XP line has shown and counted up (Clear + XPFlyAfter)
	local delay = if self._xp then self._xpClear + Coins.XPFlyAfter else Coins.FlyDelay
	for i = 0, n - 1 do
		table.insert(self._flying, {
			At = at + delay + i * Coins.FlyGap,
			X = x,
			Y = y,
			Amount = if i == n - 1 then amount else 0, -- the last one carries the line's coins to the pill
			I = i,
			Landed = false,
			Group = group,
			Main = main,
			Kind = kind, -- (Style = "XP") the XP line they leave: asked again as they leave
			Key = key,
			Started = false,
		})
	end
end

-- (2026-10-27 polish) Style = "XP": where a line's coins leave: the XP Feed line's number (the origin Final sets), else
-- the coin feed's centre; design px, and the XP line's key
local function xpOrigin(self: any, kind: string?): (number, number, any?)
	local origin = self._origin
	if origin ~= nil then
		local ok, point, key = pcall(origin, kind, nil)
		if ok and typeof(point) == "Vector2" then
			return point.X, point.Y, key
		end
	end
	local box = self._feedBox :: Box
	return box.X + box.W / 2, box.Y + box.H / 2, nil
end

-- the main line's coin in design px, laid out with the reward's whole total
local function mainCoin(self: any, g: any): (number, number)
	local main = Coins.Main
	local layout = Coins.rowLayout(main.X, main.Coin, main.Amount, main.Reason, self._kit.comma(g.Total), g.Plain, main.Gap)
	return feedToHud(self, layout.CoinX, main.Y)
end

-- one line lands at `at`: a new reward (the one on show shrinks into history, M3), or a bonus on top of its stack (M2)
local function arrive(self: any, entry: any, at: number)
	local kit = self._kit
	local rich, plain, needsName = wordsFor(self, entry)
	local amount = entry.Amount
	local g = self._group
	if not entry.Bonus or g == nil or at - g.LastAt > Coins.Join then
		local stackFrom = 0
		if g ~= nil then
			stackFrom = #g.Bonuses
			local older = self._hist[1]
			table.insert(self._hist, 1, { Amount = g.Total, Reason = g.Reason, Plain = g.Plain, At = at, SlotFrom = 1, SlotAt = -INF })
			if older ~= nil then
				older.SlotFrom = 1
				older.SlotAt = at -- (refinement) it steps down to the second line instead of jumping
			end
			while #self._hist > Coins.MaxHistory do
				table.remove(self._hist)
			end
		end
		g = {
			At = at,
			Kind = entry.Kind,
			Reason = rich,
			Plain = plain,
			NeedsName = needsName,
			CalledAt = entry.CalledAt,
			Total = amount,
			From = 0,
			CountAt = at + Coins.CountDelay,
			Bonuses = {},
			LastAt = at,
			LeaveAt = at + Coins.Life,
			PulseAt = -INF,
			StackFrom = stackFrom,
			StackAt = at,
		}
		self._group = g
		if self._xp then
			local x, y, key = xpOrigin(self, entry.Kind)
			launch(self, amount, x, y, at, g, true, entry.Kind, key)
		else
			local x, y = mainCoin(self, g)
			launch(self, amount, x, y, at, g, true)
		end
	else
		local before = #g.Bonuses
		table.insert(g.Bonuses, 1, { Amount = amount, Reason = rich, Plain = plain, At = at })
		while #g.Bonuses > Coins.MaxBonus do
			table.remove(g.Bonuses)
		end
		g.StackFrom = before
		g.StackAt = at
		g.From = shownTotal(g, at)
		g.Total += amount
		g.CountAt = at
		g.LastAt = at
		g.LeaveAt = at + Coins.Life
		g.PulseAt = at
		if self._xp then -- (2026-10-27 polish) the XP line's number
			local x, y, key = xpOrigin(self, entry.Kind)
			launch(self, amount, x, y, at, g, false, entry.Kind, key)
		elseif self._phone then -- (D29) no bonus lines: the coins leave the main line's coin
			local x, y = mainCoin(self, g)
			launch(self, amount, x, y, at, g, true)
		else
			local bonus = Coins.Bonus
			local layout = Coins.rowLayout(bonus.X, bonus.Coin, bonus.Amount, bonus.Reason, kit.comma(amount), plain, bonus.Gap)
			local x, y = feedToHud(self, layout.CoinX, bonus.Y)
			launch(self, amount, x, y, at, g, false)
		end
	end
end

-- the lines of an earlier splat still waiting land now, in order (a quick second splat never mixes its lines in)
local function flush(self: any, now: number)
	local pending = self._pending
	if #pending == 0 then
		return
	end
	self._pending = {}
	for _, entry in pending do
		arrive(self, entry, math.min(entry.Due, now))
	end
end

function Coins.OnReward(self: Coins, lines: { any }, now: number?, event: any?)
	local s = self :: any
	if type(lines) ~= "table" then
		return
	end
	local at = if type(now) == "number" then now else s._now
	flush(s, at)
	s._calls += 1
	local index = 0
	for _, line in lines do
		local kind = if type(line) == "table" and type(line.Kind) == "string" then line.Kind else "Splat"
		local amount = if type(line) == "table" and type(line.Amount) == "number" then line.Amount else 0
		if amount <= 0 then
			continue
		end
		index += 1
		local entry = {
			Kind = kind,
			Label = if type(line) == "table" then line.Label else nil,
			Amount = amount,
			Bonus = index > 1 and Coins.BonusKinds[kind] == true,
			Due = at + (index - 1) * (if s._xp then s._xpStagger else Coins.Stagger), -- (2026-10-27 polish) XP: as its lines
			Call = s._calls,
			CalledAt = at,
			Event = if type(event) == "table" then event else nil,
		}
		if index == 1 then
			arrive(s, entry, at)
		else
			table.insert(s._pending, entry)
		end
	end
end

-- (2026-10-27 polish, XP8) where a Style = "XP" feed's flying coins leave: fn(kind?, key?) -> (Vector2?, key?) in design
-- px (Final wires Final.XPFeed:CoinOriginDesign); nil = the coin feed's centre
function Coins.SetCoinOrigin(self: Coins, fn: ((string?, any?) -> (Vector2?, any?))?)
	(self :: any)._origin = fn
end

function Coins.OnEvent(self: Coins, name: string, payload: any, now: number?)
	local s = self :: any
	if name ~= "CombatantEliminated" or type(payload) ~= "table" then
		return
	end
	local at = if type(now) == "number" then now else s._now
	table.insert(s._elims, { Event = payload, At = at })
	while #s._elims > 0 and at - s._elims[1].At > Coins.Names do
		table.remove(s._elims, 1)
	end
end

------------------------------------------------------------------------------------------------
-- Steps
------------------------------------------------------------------------------------------------

-- a splat line whose elimination arrived after it (OnEvent after OnReward): its name now, else "Splatted!" for good;
-- its coins not yet flying leave from where the wider line puts its coin
local function resolveNames(self: any, now: number)
	local g = self._group
	if g == nil or not g.NeedsName then
		return
	end
	g.NeedsName = false
	local event = eventAt(self, g.CalledAt)
	if event == nil then
		return
	end
	local name, ink = victimOf(self, event)
	g.Reason, g.Plain = Coins.reasonFor("Splat", name, ink, nil, self._kit.rich)
	if self._xp then
		return -- (2026-10-27 polish) the coins leave the XP line, which carries no name
	end
	local x, y = mainCoin(self, g)
	for _, flying in self._flying do
		if flying.Group == g and flying.Main and now < flying.At then
			flying.X = x
			flying.Y = y
		end
	end
end

local function profileCurrency(store: any): number?
	local profile = if type(store) == "table" then store.Profile else nil
	if type(profile) ~= "table" then
		return nil
	end
	local value = profile.Currency
	if type(value) == "number" and value == value then
		return value
	end
	local inventory = profile.Inventory -- ProfileAdapter: Inventory.Coins is the same number
	local coins = if type(inventory) == "table" then inventory.Coins else nil
	return if type(coins) == "number" and coins == coins then coins else nil
end

local function shownBalance(self: any, now: number): number
	return lerp(self._shownFrom, self._balance or 0, outCubic(u01(now - self._countAt, Coins.PillCount)))
end

-- (D18) the pill's number: the profile's coins + this round's; a RewardGranted folds the round's into the profile
local function trackBalance(self: any, now: number)
	local store = self._store
	local profile = profileCurrency(store)
	local match = if type(store) == "table" then store.Match else nil
	local matchId = if type(match) == "table" then match.MatchId else nil
	if matchId ~= self._matchId then
		self._matchId = matchId -- a new round's coins start over
		self._earned = 0
		self._payout = nil
	end
	local reward = if type(store) == "table" then store.Reward else nil
	if reward ~= self._reward then
		self._reward = reward
		if reward ~= nil and self._earned > 0 then
			self._payout = { At = now, Profile = profile }
		end
	end
	local payout = self._payout
	if payout ~= nil and (profile ~= payout.Profile or now - payout.At > Coins.PayoutWait) then
		self._earned = 0 -- the payout carries this round's coins (they were shown as they came)
		self._payout = nil
	end
	local known = self._lastProfile ~= nil
	if profile ~= nil then
		self._lastProfile = profile
	end
	local target = (self._lastProfile or 0) + self._earned
	local balance = self._balance
	if balance == nil then
		self._balance = target
		self._shownFrom = target
	elseif target ~= balance then
		if target > balance and known and self._visible then
			-- (B5) coins granted mid-match (a quest) count up like earned ones
			self._shownFrom = shownBalance(self, now)
			self._balance = target
			self._countAt = now
			self._lastChange = now
		else
			self._balance = target
			self._shownFrom = target
			self._countAt = -INF
		end
	end
end

local function step(self: any, now: number)
	-- the lines of a splat land 0.35 s apart
	if #self._pending > 0 then
		local keep = {}
		for _, entry in self._pending do
			if entry.Due <= now then
				arrive(self, entry, entry.Due)
			else
				table.insert(keep, entry)
			end
		end
		self._pending = keep
	end
	resolveNames(self, now)
	trackBalance(self, now)
	-- (2026-10-27 polish) Style = "XP": a coin leaves where its XP line's number is as it leaves (the line may have
	-- stepped up since it landed); a line already gone keeps the spot it had
	if self._xp and self._origin ~= nil then
		for _, flying in self._flying do
			if not flying.Started and now >= flying.At then
				flying.Started = true
				local ok, point = pcall(self._origin, flying.Kind, flying.Key)
				if ok and typeof(point) == "Vector2" then
					flying.X = point.X
					flying.Y = point.Y
				end
			end
		end
	end
	-- (M5 / B3) coins landing on the pill: the last of a line's adds its coins and the number counts up in yellow
	for _, flying in self._flying do
		if not flying.Landed and now - flying.At >= Coins.Fly then
			flying.Landed = true
			local landed = flying.At + Coins.Fly
			if flying.Amount > 0 then
				self._shownFrom = shownBalance(self, landed)
				self._earned += flying.Amount
				self._balance = (self._lastProfile or 0) + self._earned
				self._countAt = landed
				self._lastChange = landed
			end
			self._bumpAt = landed
			-- a landing re-arms the slide's last 0.1 s (the pill gives a little) and the shine (the preview's rule)
			if self._inAt == -INF or landed > self._outAt then
				if not (landed < self._outAt + 0.1 and landed > self._inAt) then
					self._inAt = landed - 0.3
				end
			end
		end
	end
	local alive = {}
	for _, flying in self._flying do
		if now - flying.At < Coins.Fly + 0.15 then
			table.insert(alive, flying)
		end
	end
	self._flying = alive
	-- (B2 / B4) the pill comes in with the first coins and leaves 3.5 s after its count ends
	local wantIn = #self._flying > 0 or now - self._lastChange < Coins.PillHold + Coins.PillCount
	if wantIn and (self._inAt == -INF or self._outAt > self._inAt) then
		self._inAt = now
		self._outAt = -INF
	end
	if not wantIn and self._inAt > -INF and self._outAt < self._inAt then
		self._outAt = now
	end
	-- (M4) the reward and its history are gone once everything has dried away
	local g = self._group
	if g ~= nil and now > g.LeaveAt + 0.9 then
		self._group = nil
		table.clear(self._hist)
	end
end

-- screen px per HUD design px (UiScale's factor)
local function screenK(self: any): number
	local screen = self._screen :: Instance
	local size = if screen:IsA("GuiBase2d") then (screen :: GuiBase2d).AbsoluteSize else Vector2.zero
	if size.X > 0 and size.Y > 0 then
		return math.min(size.X / 1920, size.Y / 1080)
	end
	return 1
end

-- screen px per feed px
local function feedK(self: any): number
	local size = (self._feed :: GuiObject).AbsoluteSize
	local px = self._feedPx :: Box
	if size.X > 0 then
		return size.X / px.W
	end
	return (self._feedBox :: Box).W / px.W -- not drawn (a spec): design px
end

-- one line of text (and its shade) centred on (cx, cy) of a space, `px` tall: k = screen px per space px (the
-- animation's scale `anim` included)
local function drawText(part: TextPart?, rich: string, plain: string, cx: number, cy: number, width: number, px: number, k: number, anim: number, sk: number, space: Box, alpha: number, stroke: number, drop: number)
	if part == nil then
		return
	end
	local on = alpha > 0.002
	local w, h = width * 1.1 + 6, px * 1.4
	place(part.Box, cx, cy, w, h, space)
	setVisible(part.Box, on)
	local label = part.Label
	unscaled(label)
	setText(label, rich)
	setSize(label, px * k)
	setStroke(label, stroke, k, sk, anim)
	fade(label, alpha)
	setVisible(label, on)
	local shade = part.Shade
	if shade == nil then
		return
	end
	if part.Wrapped then
		local dy = if part.ShadeDrop ~= nil then part.ShadeDrop else drop / h
		local anchor = Vector2.new(0.5, 0.5)
		if shade.AnchorPoint ~= anchor then
			shade.AnchorPoint = anchor
		end
		local position = UDim2.fromScale(0.5, 0.5 + dy)
		if shade.Position ~= position then
			shade.Position = position
		end
		local size = UDim2.fromScale(1, 1)
		if shade.Size ~= size then
			shade.Size = size
		end
	else
		place(shade, cx, cy + drop, w, h, space)
	end
	unscaled(shade)
	setText(shade, richPlain(plain)) -- its label's words without the colours, laid out by RichText as its label's are
	setSize(shade, px * k)
	setStroke(shade, stroke, k, sk, anim)
	fade(shade, alpha, part.ShadeBase)
	setVisible(shade, on)
end

-- a bonus / history line: its frame in feed px (scaled about its centre, lifted by dy), its parts in its own px; a
-- CanvasGroup row fades as one
local function drawRow(self: any, line: Line, layout: Layout, cy: number, dy: number, scale: number, alpha: number, flip: number, coinPx: number, amountPx: number, reasonPx: number, k: number, sk: number, amount: string, rich: string, plain: string)
	local holder = line.Holder
	local on = alpha > 0.002
	setVisible(holder, on)
	if holder == nil or not on then
		return
	end
	place(holder, layout.Left + layout.Width / 2, cy + dy, layout.Width * scale, ROW_H * scale, self._feedPx)
	local a = alpha
	if holder:IsA("CanvasGroup") then
		local group = holder :: CanvasGroup
		if math.abs(group.GroupTransparency - (1 - alpha)) > 1e-3 then
			group.GroupTransparency = 1 - alpha
		end
		a = 1
	end
	local space = { X = layout.Left, Y = cy - ROW_H / 2, W = layout.Width, H = ROW_H }
	place(line.Coin, layout.CoinX, cy, coinPx * flip, coinPx, space)
	fade(line.Coin, a)
	setVisible(line.Coin, true)
	local shade = Coins.Shade
	drawText(line.Amount, amount, amount, layout.AmountX + layout.AmountW / 2, cy - 0.02 * amountPx, layout.AmountW, amountPx, k * scale, scale, sk, space, a, Coins.Stroke.Amount, shade.Amount)
	drawText(line.Reason, rich, plain, layout.ReasonX + layout.ReasonW / 2, cy, layout.ReasonW, reasonPx, k * scale, scale, sk, space, a, Coins.Stroke.Reason, shade.Reason)
end

local function stepFeed(self: any, now: number)
	local feed = self._feed :: GuiObject
	-- (M7) the live rule: the player's own parts step aside under the open map; (2026-10-27 polish) Style = "XP": the XP
	-- Feed shows the lines, the orange line stays hidden
	setVisible(feed, not self._mapOpen and not self._xp)
	local kit = self._kit
	local g = if self._xp then nil else self._group
	local unit = self._unit :: GuiObject
	local inspect = self._inspect
	if g == nil then
		setVisible(unit, false)
		for _, line in self._bonusRows do
			setVisible(line.Holder, false)
		end
		for _, line in self._histRows do
			setVisible(line.Holder, false)
		end
		inspect.Main = nil
		inspect.Bonuses = {}
		inspect.History = {}
		return
	end
	local k = feedK(self)
	local sk = screenK(self)
	local at, lt = now - g.At, now - g.LeaveAt
	local total = math.round(shownTotal(g, now))
	local totalText = kit.comma(total)
	-- (M1) the plate and its line move as one: the calm pop, the wiggle as it lands; a bonus pulses both (M2); they dry
	-- away together 0.45 s into leaving, after the bonus lines (M4)
	local m = kit.plateMotion(at, lt - 0.45)
	local pulse = kit.bump(now - g.PulseAt, 0.24, 1.05)
	local sx, sy = m.sx * pulse, m.sy * pulse
	local home = self._unitHome :: UDim2
	local size = UDim2.new(home.X.Scale * sx, home.X.Offset * sx, home.Y.Scale * sy, home.Y.Offset * sy)
	if unit.Size ~= size then
		unit.Size = size
	end
	if math.abs(unit.Rotation - m.rot) > 1e-3 then
		unit.Rotation = m.rot
	end
	local alpha = m.alpha
	local ua = alpha
	if unit:IsA("CanvasGroup") then
		local group = unit :: CanvasGroup
		if math.abs(group.GroupTransparency - (1 - alpha)) > 1e-3 then
			group.GroupTransparency = 1 - alpha
		end
		ua = 1
	end
	setVisible(unit, alpha > 0.002)
	local s = math.sqrt(math.max(sx * sy, 0))
	local main = Coins.Main
	local layout = Coins.rowLayout(main.X, main.Coin, main.Amount, main.Reason, totalText, g.Plain, main.Gap)
	-- (§2) only the plate stretches for a long line, from its middle (its droplets stay round)
	local stretch = math.max(1, layout.Width / Coins.Room)
	scaleAbout(self._plate, self._plateHome, stretch, 1)
	for _, layer in self._layers :: { Layer } do
		fade(layer.Gui, ua, layer.Base)
		sliceFit(layer.Gui)
	end
	-- the droplets nudge out from under the plate (no drips; none at all with GooFx = false)
	local goo = kit.enabled(self._screen)
	local centre = self._plateCentre :: Vector2
	local plateBox = self._plateBox :: Box
	for i, drop in self._drops :: { Drop } do
		local scale, pull = kit.dropNudge(i, at)
		if not goo or scale <= 0.001 then
			setVisible(drop.Gui, false)
			continue
		end
		local dx = (centre.X - drop.CX) * pull * 0.3
		local dy = (centre.Y - drop.CY) * pull * 0.3
		local position = drop.Home + UDim2.fromScale(dx / (plateBox.W * stretch), dy / plateBox.H)
		if drop.Gui.Position ~= position then
			drop.Gui.Position = position
		end
		local dropSize = UDim2.new(drop.Size.X.Scale * scale / stretch, drop.Size.X.Offset * scale, drop.Size.Y.Scale * scale, drop.Size.Y.Offset * scale)
		if drop.Gui.Size ~= dropSize then
			drop.Gui.Size = dropSize
		end
		fade(drop.Gui, ua, drop.Base)
		setVisible(drop.Gui, true)
	end
	-- the line rides on the plate: it fades in, the coin pops (no spin), the reason fades in (no slide), the amount
	-- counts up from 0 with the smear behind it and punches x1.08
	local space = self._unitBox :: Box
	local line = self._main :: Line
	local it = at - 0.06
	local ia = u01(it, 0.1)
	local coinScale = kit.pop(it, 0.22, 0.85, 1.05)
	place(line.Coin, layout.CoinX, main.Y, main.Coin * coinScale, main.Coin * coinScale, space)
	fade(line.Coin, ia * ua)
	setVisible(line.Coin, ia * ua > 0.002)
	local ct = now - g.CountAt
	local punch = kit.bump(ct, 0.26, 1.08)
	local shade = Coins.Shade
	drawText(line.Amount, totalText, totalText, layout.AmountX + layout.AmountW / 2, main.Y - 0.02 * main.Amount, layout.AmountW * punch, main.Amount * punch, k * s, s * punch, sk, space, ia * ua, Coins.Stroke.Amount, shade.Amount)
	drawText(line.Reason, g.Reason, g.Plain, layout.ReasonX + layout.ReasonW / 2, main.Y, layout.ReasonW, main.Reason, k * s, s, sk, space, u01(it - 0.04, 0.12) * ia * ua, Coins.Stroke.Reason, shade.Reason)
	local smear = self._smear :: GuiObject
	local sm = if ct > 0 and ct < 0.3 then 1 - ct / 0.3 else 0
	local smearAlpha = sm * 0.85 * ia * ua
	place(smear, layout.AmountX - 70 + (layout.AmountW + 60) / 2, main.Y, layout.AmountW + 60, 16, space)
	fade(smear, smearAlpha)
	setVisible(smear, smearAlpha > 0.002)
	inspect.Main = {
		Amount = totalText,
		Total = g.Total,
		Reason = g.Plain,
		Rich = g.Reason,
		Alpha = alpha,
		Scale = Vector2.new(sx, sy),
		Rotation = m.rot,
		Stretch = stretch,
		Smear = smearAlpha,
	}
	-- (M2) bonus lines: the newest drops in on top (from -14 px, pop x1.15, its coin spins once), the older step down;
	-- (M4) bottom-up, 0.12 s apart, as the reward leaves. (D29) phones: the main line only
	local phone = self._phone
	local bonusLook = Coins.Bonus
	local nb = #g.Bonuses
	local bonuses = {}
	for i, row in self._bonusRows :: { Line } do
		local b = if phone then nil else g.Bonuses[i]
		if b == nil then
			setVisible(row.Holder, false)
			continue
		end
		local bt = now - b.At
		local rowY = bonusLook.Y + (i - 1) * bonusLook.Step
		local y = if i == 1
			then lerp(rowY - 14, rowY, outCubic(u01(bt, 0.22)))
			else lerp(rowY - bonusLook.Step, rowY, outCubic(u01(now - g.Bonuses[1].At, 0.25)))
		local amountText = kit.comma(b.Amount)
		local lineLayout = Coins.rowLayout(bonusLook.X, bonusLook.Coin, bonusLook.Amount, bonusLook.Reason, amountText, b.Plain, bonusLook.Gap)
		local leave = if lt > 0 then u01(lt - (nb - i) * 0.12, 0.15) else 0
		local a = u01(bt, 0.12) * (1 - leave)
		local scale = if i == 1 then kit.pop(bt, 0.26, 0.5, 1.15) else 1
		local flip = math.abs(math.cos(math.rad(360 * (1 - outCubic(u01(bt, 0.35))))))
		drawRow(self, row, lineLayout, y, 0, scale, a, flip, bonusLook.Coin, bonusLook.Amount, bonusLook.Reason, k, sk, amountText, b.Reason, b.Plain)
		table.insert(bonuses, { Amount = amountText, Reason = b.Plain, Alpha = a, Y = y })
	end
	inspect.Bonuses = bonuses
	-- (M3) the rewards before it, under the bonus stack, at 42 % / 22 %: the newest shrinks in (x1.4 -> 1, 30 px down);
	-- they leave 0.5 s after the reward starts leaving
	local hist = Coins.History
	local stack = lerp(g.StackFrom, nb, outCubic(u01(now - g.StackAt, 0.25)))
	local baseY = bonusLook.Y + stack * bonusLook.Step + hist.Pad
	local leave = if now > g.LeaveAt then u01(now - g.LeaveAt - 0.5, 0.4) else 0
	local history = {}
	for i, row in self._histRows :: { Line } do
		local h = if phone then nil else self._hist[i]
		if h == nil then
			setVisible(row.Holder, false)
			continue
		end
		local slot = if h.SlotAt > -INF then lerp(h.SlotFrom, i, outCubic(u01(now - h.SlotAt, 0.25))) else i
		local w = clamp(slot - 1, 0, 1)
		local coinPx = lerp(hist.Coin[1], hist.Coin[2], w)
		local amountPx = lerp(hist.Amount[1], hist.Amount[2], w)
		local enter = outCubic(u01(now - h.At, 0.25))
		local y = baseY + (slot - 1) * hist.Step
		local amountText = kit.comma(h.Amount)
		local lineLayout = Coins.rowLayout(hist.X, coinPx, amountPx, hist.Reason, amountText, h.Plain, hist.Gap)
		local a = lerp(1, lerp(hist.Alpha[1], hist.Alpha[2], w), enter) * (1 - leave)
		drawRow(self, row, lineLayout, y, lerp(-30, 0, enter), lerp(1.4, 1, enter), a, 1, coinPx, amountPx, hist.Reason, k, sk, amountText, h.Reason, h.Plain)
		table.insert(history, { Amount = amountText, Reason = h.Plain, Alpha = a, Y = y })
	end
	inspect.History = history
end

local function sprite(self: any, index: number): ImageLabel
	local existing = self._sprites[index]
	if existing ~= nil then
		return existing
	end
	local made = newImage(self, "Coin" .. index, self._flyHolder, 30, self._coinImage)
	made.ScaleType = Enum.ScaleType.Fit
	made.Visible = false
	self._sprites[index] = made
	return made
end

-- the pill's coin in design px (its spot, raised on phones), where the flying coins land
local function pillTarget(self: any): (number, number)
	local target = self._pillTarget :: Vector2
	return target.X, target.Y - (if self._phone then Coins.PhoneRaise else 0)
end

local function stepFlying(self: any, now: number)
	local holder = self._flyHolder :: GuiObject
	setVisible(holder, not self._mapOpen)
	local box = self._flyBox :: Box
	local k = screenK(self)
	local tx, ty = pillTarget(self)
	local used = 0
	for _, flying in self._flying do
		local u = (now - flying.At) / Coins.Fly
		if u < 0 or u >= 1 or used >= SPRITES then
			continue
		end
		used += 1
		local item = sprite(self, used)
		local x, y, scale, flip, alpha = Coins.flight(u, flying.X, flying.Y, tx, ty, flying.I)
		local position = UDim2.fromScale((x - box.X) / box.W, (y - box.Y) / box.H)
		if item.Position ~= position then
			item.Position = position
		end
		local px = Coins.FlySize * scale * k
		local size = UDim2.fromOffset(px * flip, px)
		if item.Size ~= size then
			item.Size = size
		end
		fade(item, alpha)
		setVisible(item, true)
	end
	for index = used + 1, #self._sprites do
		setVisible(self._sprites[index], false)
	end
	self._inspect.Flying = used
end

local function stepPill(self: any, now: number)
	local kit = self._kit
	local cur = self._cur :: GuiObject
	local inAge = if self._inAt > -INF then now - self._inAt else nil
	local outAge = if self._outAt > -INF then now - self._outAt else nil
	local dx = Coins.pillSlide(inAge, outAge)
	local shown = dx < Coins.PillSlide - 1e-3
	setVisible(cur, shown and not self._mapOpen)
	if shown then
		for _, image in self._pillSlices :: { ImageLabel } do
			sliceFit(image)
		end
	end
	local raise = if self._phone then -Coins.PhoneRaise / 1080 else 0
	local position = (self._curHome :: UDim2) + UDim2.new(0, dx * screenK(self), raise, 0)
	if cur.Position ~= position then
		cur.Position = position
	end
	-- (B3) the number counts up in yellow, then turns white with a x1.12 pop
	local value = shownBalance(self, now)
	local counting = now - self._countAt < Coins.PillCount
	local amount = self._curAmount :: TextLabel?
	local pop = kit.bump(now - self._countAt - Coins.PillCount, 0.25, 1.12)
	local text = kit.comma(value)
	setText(amount, text)
	setColor(amount, if counting then kit.Gold else WHITE)
	if amount ~= nil and amount.TextScaled then
		scaleAbout(amount, self._curAmountHome, pop, pop) -- the template's scaled text grows with its box
	else
		local px = self._curPx :: Box
		local k = if cur.AbsoluteSize.X > 0 then cur.AbsoluteSize.X / px.W else (self._curBox :: Box).W / px.W
		setSize(amount, Coins.PillText * k * pop)
	end
	-- the coin bumps x1.18 as each flying coin lands and spins while the number counts
	local bump = kit.bump(now - self._bumpAt, 0.22, 1.18)
	local flip = if counting then math.abs(math.cos(math.rad((now - self._countAt) * 720))) else 1
	scaleAbout(self._curCoin, self._curCoinHome, bump * flip, bump)
	-- (B2) a shine crosses the panel as it arrives (again as coins land)
	local shineAlpha, offset = Coins.shineBand((now - self._inAt - 0.25) / 0.45)
	local shine = self._shine :: GuiObject
	setVisible(shine, shineAlpha > 0.002)
	if shineAlpha > 0.002 then
		fade(shine, shineAlpha)
		local band = self._shineBand :: UIGradient
		local o = Vector2.new(offset, 0)
		if band.Offset ~= o then
			band.Offset = o
		end
	end
	self._inspect.Pill = {
		Shown = shown,
		Offset = dx,
		Text = text,
		Counting = counting,
		Gold = counting,
		Raised = self._phone,
		Shine = shineAlpha,
	}
end

function Coins.Step(self: Coins, frame: any, info: any?)
	local s = self :: any
	local now = if type(frame) == "number" then frame elseif type(frame) == "table" and type(frame.Now) == "number" then frame.Now else os.clock()
	s._now = now
	local device = if type(frame) == "table" then frame.Device else nil
	s._device = device
	s._visible = not (type(info) == "table" and info.Visible == false)
	s._mapOpen = type(info) == "table" and info.MapOpen == true
	s._phone = device == "Touch" and (s._screen :: Instance):GetAttribute("PhoneLayout") ~= false
	-- the screen's own show / hide fade owns the transparencies while it runs (positions, sizes and words go on); the
	-- authored looks are read once it rests
	s._fading = fadingNow(s)
	suspended = s._fading
	for _, stage in {
		{ "looks", looks },
		{ "state", step },
		{ "feed", stepFeed },
		{ "flying", stepFlying },
		{ "pill", stepPill },
	} :: { any } do
		local ok, err = pcall(stage[2], s, now)
		if not ok then
			warn("[Final.Coins] " .. stage[1] .. ": " .. tostring(err))
		end
	end
	suspended = false
end

function Coins.Reset(self: Coins)
	local s = self :: any
	s._group = nil
	table.clear(s._hist)
	s._pending = {}
	s._flying = {}
	table.clear(s._elims)
	s._earned = 0
	s._balance = nil
	s._shownFrom = 0
	s._countAt = -INF
	s._lastChange = -INF
	s._inAt = -INF
	s._outAt = -INF
	s._bumpAt = -INF
	s._lastProfile = nil
	s._payout = nil
	local store = s._store
	local match = if type(store) == "table" then store.Match else nil
	s._matchId = if type(match) == "table" then match.MatchId else nil
	s._reward = if type(store) == "table" then store.Reward else nil
	setVisible(s._unit, false)
	for _, line in s._bonusRows do
		setVisible(line.Holder, false)
	end
	for _, line in s._histRows do
		setVisible(line.Holder, false)
	end
	setVisible(s._cur, false)
	for _, item in s._sprites do
		setVisible(item, false)
	end
	table.clear(s._inspect)
end

function Coins.Inspect(self: Coins): { [string]: any }
	local s = self :: any
	local out = table.clone(s._inspect)
	out.Kit = s._kitName
	out.Built = table.clone(s._built)
	out.Pending = #s._pending
	out.InFlight = #s._flying
	out.Balance = s._balance
	out.Earned = s._earned
	out.Profile = s._lastProfile
	out.Phone = s._phone
	out.MapOpen = s._mapOpen
	out.Device = s._device
	out.Transitions = s._transitions ~= nil
	out.Fading = s._fading
	out.Looked = s._looked
	out.HasReward = s._group ~= nil
	out.Style = if s._xp then "XP" else "Goo" -- (2026-10-27 polish)
	out.CoinOrigin = s._origin ~= nil
	out.FeedPx = table.clone(s._feedPx)
	out.PillPx = table.clone(s._curPx)
	return out
end

function Coins.Destroy(self: Coins)
	local s = self :: any
	-- the template's parts back at their authored poses (a later bind calibrates on them)
	local unit = s._unit :: GuiObject?
	if unit ~= nil then
		unit.Size = s._unitHome
		unit.Rotation = s._unitRotation
	end
	scaleAbout(s._plate, s._plateHome, 1, 1)
	for _, drop in s._drops :: { Drop } do
		drop.Gui.Position = drop.Home
		drop.Gui.Size = drop.Size
	end
	-- and at their authored looks (a later bind reads them)
	for _, layer in s._layers :: { Layer } do
		if layer.Base ~= nil then
			fade(layer.Gui, 1, layer.Base)
		end
	end
	for _, drop in s._drops :: { Drop } do
		if drop.Base ~= nil then
			fade(drop.Gui, 1, drop.Base)
		end
	end
	if s._cur ~= nil then
		(s._cur :: GuiObject).Position = s._curHome
	end
	scaleAbout(s._curCoin, s._curCoinHome, 1, 1)
	local amount = s._curAmount :: TextLabel?
	if amount ~= nil and amount.TextScaled then
		scaleAbout(amount, s._curAmountHome, 1, 1)
	end
	for i = #s._made, 1, -1 do
		local instance = s._made[i]
		if instance.Parent ~= nil then
			instance:Destroy()
		end
	end
	table.clear(s._made)
	table.clear(s._sprites)
	s._group = nil
	table.clear(s._hist)
	s._pending = {}
	s._flying = {}
end

return Coins
