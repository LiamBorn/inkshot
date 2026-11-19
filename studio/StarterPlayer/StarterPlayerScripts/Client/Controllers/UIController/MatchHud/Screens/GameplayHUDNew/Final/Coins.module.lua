--!strict
--[[
	GameplayHUDNew.Final.Coins (2026-10-21; plan reference/final_gameplay_hud/PLAN.md §8 M5 / M7 + §9 B1-B5, names in
	build/CONTRACT.md, record build/coins/CHANGES.md) — the currency pill and the coins flying to it on a GameplayHUDScreen
	template with Design = "Final". Final makes one and steps it every frame, after Final.XPFeed (which shows the coin
	lines); MatchHud's coin lines reach it through GameplayHUDNew:OnReward and Final. The motion is the plan preview's
	(preview/src/final.js coinReward / stepCoins / renderCoins; videos/final_coins.mp4).
	Every pose is a function of time stamps (frame-stepped, no TweenService), as the rest of the HUD.
	The screen's own show / hide fade (UiScreens.Transitions) owns every transparency while it runs: Step writes none then
	(poses and words go on), and every write compares with the live value (nothing cached), so the next quiet Step heals
	whatever a fade left.
	(2026-10-27 polish, build/polish/CONTRACT.md, record build/polish/xpfeed/CHANGES.md) a line's coins leave the XP line's
	number (the origin Final sets with SetCoinOrigin, asked again as they leave; else the coin feed's centre), timed like
	the XP lines (Screen.XPFeed's Stagger apart, Clear + XPFlyAfter after their line lands: the preview's).
	(2026-10-28, old HUD cleanup stage 3, build/cleanup/strip/stage3/NOTES_COINS.md) the orange "Goo" coin line is gone:
	its plate (Unit), bonus and history lines (Bonus1-4, Hist1-2), their motion, words and names, and the Final.Goo plate
	hookup. A Screen.CoinFeed with Style = "XP" has hidden it since 10-27 (Final.XPFeed shows the lines); every template
	now gets that. One without Style = "XP" (absent / "Goo", the old rollback) shows no coin line at all (Final.XPFeed
	binds only on "XP"); its coins leave the coin feed's centre (an origin when Final sets one), timed like the XP lines,
	and the pill is as before. The template's orange parts stay in it, untouched and hidden.

	Parts (under the clone's Screen, as the Figma import draws them: Drafts.FinalGameplayHUDScreen_Import; any that is
	missing is built at runtime from the import's pictures and carries HudNewRuntime):
	  CoinFeed        the Figma Points Feed box (1189:446): only its centre (where the coins leave without an origin) and
	                  its Unit.Coin's picture (the flying coins') are read. It stays hidden: at bind with every part in it,
	                  and at every Step (GameplayHUDNew shows it each frame the map is closed). A built one is an empty box
	                  x0.8 toward (961, 842) (§2b); beside today's Line1 / Line2 feed it is CoinFeedFinal
	  Currency        (B1-B5) the Figma Currency pill (Group 518 > Currency 1193:774): Panel, Gloss, CoinBack, Coin, Amount,
	                  Shine (a white copy of the Panel picture when missing). Calibrated on its coin (45 px, centred on
	                  (1649.5, 539.5)); off the right edge at rest; 120 px higher on phones (D29). Built x0.85 toward
	                  (1887, 540)
	  FlyingCoins     (M5, D20) the coins flying from a line to the pill
	The pill's number (D18) = store.Profile.Currency + the coins this round has earned so far: they are paid at match end,
	as today (a RewardGranted folds them into the profile). A grant mid-match (a quest, B5) shows the same way.

	  Coins.new(ctx) -> Coins?         ctx { Screen, Store, Gui?, Now?, Goo?, Transitions? } (screen / store / gui / now /
	                                   goo / transitions too; Transitions defaults to Controllers.UiScreens.Transitions,
	                                   asked IsRunning(Gui))
	  :OnReward(lines, now?, event?)   KillRewards' Lines of one splat or assist ({ { Kind, Label?, Amount } }), the lines
	                                   after the first Stagger apart (event: not read since 2026-10-28)
	  :OnEvent(name, payload, now?)    (nothing needed since 2026-10-28: the coins carry no names)
	  :Step(frame, info?)              frame { Dt?, Now, Device? } (or a number = now); info { Visible?, MapOpen? }
	  :SetCoinOrigin(fn?)              (2026-10-27 polish) fn(kind?, key?) -> (Vector2? design px, key?): where a line's
	                                   coins leave (Final wires Final.XPFeed:CoinOriginDesign)
	  :Reset() / :Inspect() / :Destroy()
	Pure (specs): Coins.coinCount, flight, pillSlide, shineBand, feedRect, pillRect
]]

local Coins = {}
Coins.__index = Coins

local RUNTIME = "HudNewRuntime" -- GameplayHUDNew.Destroy removes what carries it
local SLICE_PNG = "SlicePngHeight" -- a 9-slice picture's png height (px): its SliceScale follows its height
local INF = math.huge
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 222, 54) -- #FFDE36 (Goo.Gold)
local FONT = Font.fromName("FredokaOne")
-- (2026-11-18, FinalV5 D29; reference/gameplay_ui_build/hud/CHANGES.md) a label made here (the pill's number when the
-- template has none) takes the template's own text font, its screen's first label's (Luckiest Guy on FinalV5), else FONT
local function fontLike(node: Instance): Font
	local screen = node:FindFirstAncestor("Screen") or node
	local sample = screen:FindFirstChildWhichIsA("TextLabel", true)
	return if sample ~= nil then sample.FontFace else FONT
end

-- motion (s): the preview's numbers
Coins.Fly = 0.55 -- (M5) one coin's flight; a line's coins leave FlyGap apart (the first Clear + XPFlyAfter after the line)
Coins.FlyGap = 0.06
-- (2026-10-27 polish) a line's coins leave this long after its XP line shows (the preview's XP_CLEAR + 0.32)
Coins.XPFlyAfter = 0.32
Coins.PillCount = 0.5 -- (B3) the pill's count-up
Coins.PillHold = 3.5 -- (B4) the pill leaves this long after its count ends (D19)
Coins.PillSlide = 320 -- (B2) design px it slides in from
Coins.PhoneRaise = 120 -- (D29) design px the pill rises on phones, clear of the touch buttons
Coins.PayoutWait = 3 -- s a RewardGranted waits for the profile that carries this round's coins (D18)
-- (2026-10-28, old HUD cleanup stage 3) the coin line's numbers went with it: Stagger (0.35; the coins keep the XP
-- lines' Stagger), Join, Life, Count, CountDelay, MaxBonus, MaxHistory, FlyDelay (0.15; Clear + XPFlyAfter instead),
-- Room, Names, BonusKinds and Words (D16)

-- The pictures a built part uses: build/import/assets.json (2026-10-21), each { name, image, centre x, centre y, width,
-- height (scale units of its parent: the Currency box), ZIndex } + Slice = { SliceCenter, the png's height }
-- for a 9-slice (SliceScale = its height / the png's: the fixed ends keep their aspect, the middle stretches), Color,
-- Transparency (the Figma look). (2026-10-28, old HUD cleanup stage 3) Plate and Drops (the coin line's) are gone.
local INK_DARK = Color3.fromRGB(8, 8, 11) -- #08080B
Coins.Art = {
	Coin = "rbxassetid://125777967907277", -- the flying coins' picture when the template's CoinFeed.Unit.Coin has none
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

-- The import's CoinFeed box, raised 60 px (D15; the preview's px); a built one sits x0.8 toward its bottom centre
-- (961, 842). (2026-10-28, old HUD cleanup stage 3) the plate's spot (PLATE) and the line's layouts (ROW_H, Main, Bonus,
-- History, Stroke, Shade) are gone.
local FEED = { X = 819.8, Y = 620.6, W = 288, H = 220.8 }
local FEED_ANCHOR = Vector2.new(961, 842)
Coins.FeedScale = 0.8 -- (§2b)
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

-- Final.Goo (a sibling) when it loads with everything this module calls; else the copy above. (2026-10-28, old HUD
-- cleanup stage 3) the pill's bump and number only: the coin line's plate motion, droplets, pops, names and GooFx are gone
local KIT_NEEDS = { "bump", "comma" }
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

-- (2026-10-28, old HUD cleanup stage 3) the coin line's text measure and layout (ADVANCE, textWidth, rowLayout) and its
-- words (reasonFor) are gone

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

type Home = { Position: UDim2, Size: UDim2, Anchor: Vector2 }

local function mark(self: any, instance: Instance): Instance
	instance:SetAttribute(RUNTIME, true)
	instance.Archivable = false
	table.insert(self._made, instance)
	return instance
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

-- the pill's number when the template has none. (2026-10-28, old HUD cleanup stage 3) no outline: the one this made was
-- for the coin line's labels, and the pill's number destroyed it at once
local function newLabel(self: any, name: string, parent: Instance, z: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.ZIndex = z
	l.FontFace = fontLike(parent) -- (2026-11-18, FinalV5) the template's own font
	l.TextColor3 = color
	l.TextScaled = false
	l.TextSize = 14
	l.TextWrapped = false
	l.RichText = false
	l.Text = ""
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.TextYAlignment = Enum.TextYAlignment.Center
	mark(self, l)
	l.Parent = parent
	return l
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

-- (2026-10-28, old HUD cleanup stage 3) the coin feed is only a box now (no coin line is drawn in it): the template's
-- CoinFeed, its parts as authored, else an empty box built at the §2b spot. Its centre is where the coins leave without
-- an origin, and its main coin's picture is the flying coins'. It stays hidden, and so does every part in it.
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
	-- the flying coins show the template's main coin picture
	local unit = gui(f, "Unit")
	local mainCoin = if unit ~= nil then gui(unit, "Coin") else nil
	local coinImage = Coins.Art.Coin
	if mainCoin ~= nil and (mainCoin:IsA("ImageLabel") or mainCoin:IsA("ImageButton")) then
		coinImage = (mainCoin :: any).Image
	end
	self._coinImage = coinImage
	-- hidden: the box and every part in it (the box again at every Step: stepFeed)
	for _, child in f:GetChildren() do
		if child:IsA("GuiObject") then
			setVisible(child, false)
		end
	end
	setVisible(f, false)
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
		local made = newLabel(self, "Amount", c, spec[5], WHITE) -- the preview's pill number has no outline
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
		_now = if type(now) == "number" then now else os.clock(),
		_made = {},
		_built = {},
		_pending = {},
		_flying = {},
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
		_xpStagger = 0.18, -- (2026-10-27 polish) the XP lines' timing (Screen.XPFeed's Stagger / Clear)
		_xpClear = 0.1,
		_origin = nil :: any,
	}, Coins)
	bindFeed(self)
	bindPill(self)
	-- (2026-10-27 polish) the coins keep the XP lines' timing (Screen.XPFeed: Stagger apart, each showing Clear after it
	-- lands). (2026-10-28, old HUD cleanup stage 3) whatever Screen.CoinFeed's Style says: there is no coin line here
	do
		local me: any = self
		local xpFeed = (screen :: Instance):FindFirstChild("XPFeed")
		if xpFeed ~= nil then
			local stagger, clear = xpFeed:GetAttribute("Stagger"), xpFeed:GetAttribute("Clear")
			me._xpStagger = if type(stagger) == "number" then stagger else 0.18
			me._xpClear = if type(clear) == "number" then clear else 0.1
		end
	end
	self._fading = fadingNow(self)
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

-- (M5) a line's coins fly from (x, y) to the pill, FlyGap apart; (2026-10-27 polish) they leave once their XP line has
-- shown and counted up (Clear + XPFlyAfter after it lands), the line's Kind and key asking the origin again as they go
local function launch(self: any, amount: number, x: number, y: number, at: number, kind: string?, key: any?)
	local n = Coins.coinCount(amount)
	local delay = self._xpClear + Coins.XPFlyAfter
	for i = 0, n - 1 do
		table.insert(self._flying, {
			At = at + delay + i * Coins.FlyGap,
			X = x,
			Y = y,
			Amount = if i == n - 1 then amount else 0, -- the last one carries the line's coins to the pill
			I = i,
			Landed = false,
			Kind = kind, -- the XP line they leave: asked again as they leave
			Key = key,
			Started = false,
		})
	end
end

-- (2026-10-27 polish) where a line's coins leave: the XP Feed line's number (the origin Final sets), else the coin feed's
-- centre; design px, and the XP line's key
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

-- one line lands at `at`: its coins leave the XP line's number, else the coin feed's centre. (2026-10-28, old HUD cleanup
-- stage 3) on every template; the coin line's reward, bonus and history rows it also kept are gone
local function arrive(self: any, entry: any, at: number)
	local x, y, key = xpOrigin(self, entry.Kind)
	launch(self, entry.Amount, x, y, at, entry.Kind, key)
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

-- (2026-10-28, old HUD cleanup stage 3) `event` named the splatted player on the coin line: no longer read
function Coins.OnReward(self: Coins, lines: { any }, now: number?, _event: any?)
	local s = self :: any
	if type(lines) ~= "table" then
		return
	end
	local at = if type(now) == "number" then now else s._now
	flush(s, at)
	local index = 0
	for _, line in lines do
		local kind = if type(line) == "table" and type(line.Kind) == "string" then line.Kind else "Splat"
		local amount = if type(line) == "table" and type(line.Amount) == "number" then line.Amount else 0
		if amount <= 0 then
			continue
		end
		index += 1
		-- (2026-10-27 polish) Stagger apart, as the XP lines
		local entry = { Kind = kind, Amount = amount, Due = at + (index - 1) * s._xpStagger }
		if index == 1 then
			arrive(s, entry, at)
		else
			table.insert(s._pending, entry)
		end
	end
end

-- (2026-10-27 polish, XP8) where the flying coins leave: fn(kind?, key?) -> (Vector2?, key?) in design px (Final wires
-- Final.XPFeed:CoinOriginDesign); nil = the coin feed's centre
function Coins.SetCoinOrigin(self: Coins, fn: ((string?, any?) -> (Vector2?, any?))?)
	(self :: any)._origin = fn
end

function Coins.OnEvent(_self: Coins, _name: string, _payload: any, _now: number?)
	-- the coins carry no names (2026-10-28, old HUD cleanup stage 3: the coin line that named the splatted player is
	-- gone): nothing to keep
end

------------------------------------------------------------------------------------------------
-- Steps
------------------------------------------------------------------------------------------------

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
		if reward ~= nil then
			-- (2026-11-13, audit client_ui_hud#13) the payout carries every coin of the round, also the ones still flying or
			-- waiting to leave: they finish their flight but add nothing (no count on top of the profile that has them)
			for _, flying in self._flying do
				flying.Amount = 0
			end
			for _, entry in self._pending do
				entry.Amount = 0
			end
		end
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
	-- the lines of a splat land Stagger apart (the XP lines')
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
	trackBalance(self, now)
	-- (2026-10-27 polish) a coin leaves where its XP line's number is as it leaves (the line may have stepped up since it
	-- landed); a line already gone keeps the spot it had
	if self._origin ~= nil then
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

-- (2026-10-28, old HUD cleanup stage 3) no coin line: the coin feed's box just stays hidden, as Style = "XP" had it since
-- 10-27. GameplayHUDNew shows it each frame the map is closed (its map rule) and Final steps this after that, so it is
-- hidden again here at every Step
local function stepFeed(self: any, _now: number)
	setVisible(self._feed, false)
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
	-- the screen's own show / hide fade owns the transparencies while it runs (positions, sizes and words go on)
	s._fading = fadingNow(s)
	suspended = s._fading
	for _, stage in {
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
	s._pending = {}
	s._flying = {}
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
	-- (2026-10-27 polish) the XP style; (2026-10-28, old HUD cleanup stage 3) on every template, and the coin line's
	-- Main / Bonuses / History / HasReward / FeedPx / Looked are gone
	out.Style = "XP"
	out.CoinOrigin = s._origin ~= nil
	out.PillPx = table.clone(s._curPx)
	return out
end

function Coins.Destroy(self: Coins)
	local s = self :: any
	-- the template's pill back at its authored pose (a later bind calibrates on it)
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
	s._pending = {}
	s._flying = {}
end

return Coins
