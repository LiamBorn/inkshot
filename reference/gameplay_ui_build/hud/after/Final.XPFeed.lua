--!strict
--[[
	GameplayHUDNew.Final.XPFeed (2026-10-27 polish, xpfeed piece; reference/final_gameplay_hud/PLAN.md §16 "XP Feed"
	XP1-XP9 with D31-D37 all recommended; build/polish/CONTRACT.md; record build/polish/xpfeed/CHANGES.md) — the Figma
	XP Feed (1244:2 in NewPolishedGameplay 1309:12, raised 60 px: D32) that replaces the orange coin line when the
	template's Screen.CoinFeed says Style = "XP" (D31; absent / "Goo" = the orange line, D42's rollback). One line per
	coin reward, "[+5 Coins] Kill" beside its off-white icon, every line centred on the ability row, newest at the
	bottom (D33), today's payouts (D34). The motion is the plan preview's (preview/src/final.js "XP FEED": xpPush /
	stepXp / renderXp; videos/polish_xp_feed.mp4), frame-stepped (no TweenService):
	  XP1  a pushed line takes the bottom slot Clear (0.1 s) later, once the older lines have stepped out of it: its icon
	       stamps in (x1.6 -> 0.96 -> 1 with a small turn, 0.18 s); its words wipe in left to right with a 14 px slide
	       (0.16 s from +0.05 s); the number counts up from 0 in gold #FFDE36 (0.28 s from +0.1 s, D36), then turns the
	       drawn white with a x1.18 punch (0.22 s); one glint crosses the words (0.4 s from +0.55 s)
	  XP2  a blot of your team's ink splats on under the icon (x0.2 -> 1.12 -> 1 with a small turn) and dries away by
	       0.6 s, throwing 4 droplets (Final.Goo Fx spray); no drips (D37); none of it with GooFx = false
	  XP3  one splat's lines arrive Stagger (0.18 s) apart, in their order (Splat, Headshot, Dominating)
	  XP4  Headshot: the target spins in a quarter turn and its dot pulses gold (+ a sparkle); Dominating: the crown
	       drops in 10 px and flashes gold (+ a sparkle); Assist: the + badge pops; Kill: the skull just stamps (D35)
	  XP5  older lines step up LineStep (35.5 px) on a spring (k 900, c 48)
	  XP6  Life (3 s) after the newest line shows, they leave oldest first, 0.08 s apart: fade, rise 10 px, shrink 6 %
	       (0.25 s); a new line keeps the others up
	  XP7  MaxLines (4): a 5th pushes the oldest out (a quick 0.15 s fade)
	  XP8  CoinOrigin: Final.Coins' flying coins leave the line's number (Final wires the two)
	  XP9  hidden while the big map is open; phones (frame.Device "Touch", Screen PhoneLayout not false): the newest
	       TouchMaxLines (2) lines, the whole feed TouchDY design px higher (riding up with the touch ability row)
	  XP10 (2026-10-28, the user: "Make the Kill Feed when an enemy gets eliminated have a similar effect like the video
	       reference, but make sure to keep it like an ink splat/gooey splat"; reference/hit_kill_fx, record
	       build/CHANGES.md) the kill streak: a Kill line gets the reference's light streak as goo. Templates.Line.Streak
	       (a goo smear in your ink) + StreakCore (its white glossy core) splat in behind the whole line (x0.3 -> 1.12 -> 1
	       wide, x1.5 -> 0.86 -> 1 high in 0.24 s), throwing StreakDrops droplets off each end; they hold, then dry away
	       from StreakDryAt (the core first; all gone by 0.62 s). Off with the feed's KillStreak = false (or GooFx off).
	  XP11 (2026-11-06, the user: "Make the kill feed a bit bigger"; reference/xp_feed_bigger/CHANGES.md) the whole feed
	       is drawn the feed's Grow (1.25) times bigger about the newest line's bottom edge (DesignX, DesignBottom + half a
	       line), so it grows upward and to both sides and nothing new sits under it: every part is posed in a design box
	       Grow times smaller (DrawBox), which the feed's frame draws Grow times bigger (words, icons, blots, the streak,
	       droplets, the steps between lines, the coins' start; the phone offset stays the same in screen px). Grow = 1 =
	       as drawn.
	Template (lead, CONTRACT.md): Screen.XPFeed (its design box; attributes DesignX, DesignBottom, LineStep, MaxLines,
	Life, Clear, Stagger, TouchMaxLines, TouchDY, IconGap, Icon_Kill / _Headshot / _Dominating / _Assist) > Templates
	(hidden) > Line > Blot, BlotRim, Icon, Words > Shadow + Text. Each line is a clone "Line_<n>" (marked
	HudNewRuntime) parented to XPFeed: every part placed in Scale of its parent from design px (1920 x 1080), so it
	scales with the screen like the rest of the Final HUD; the words, their shade and their glint drawn at the same
	whole text size (21.5 design px x the screen's scale: Roblox draws whole sizes) from the same RichText (the shade is
	renamed "Shade": UiScale would copy the gold-tagged words into a "Shadow"). The screen's own show / hide fade
	(UiScreens.Transitions) owns every transparency while it runs: Step writes none then, the template's authored looks
	are read at rest (at bind, else at the first Step after the fade) and every write compares with the live value (the
	Final.Coins rule).

	  XPFeed.new(ctx) -> XPFeed?        ctx = Final's child context { Screen / Root, Store, Gui?, Goo?, Transitions? };
	                                    nil unless Screen.XPFeed exists and Screen.CoinFeed has Style = "XP"
	  :OnReward(lines, now?)            KillRewards' Lines of one splat or assist ({ { Kind, Label?, Amount } })
	  :OnEvent(name, payload, now?)     (nothing needed: the words carry no names)
	  :Step(frame, info?, entry?)       frame { Now, Dt?, Device? } (or a number = now); info { MapOpen? }
	  :CoinOrigin(kind?, key?) -> Vector2?                   absolute screen px of the newest line's number (of that
	                                                         reward Kind, or the line `key`); nil with no line or
	                                                         nothing laid out
	  :CoinOriginDesign(kind?, key?) -> (Vector2?, number?)  the same point in the Screen's design px (the space of
	                                                         Final.Coins' flying coins) and the line's key, so the
	                                                         coins can follow that line until they leave
	  :Reset() / :Inspect() -> { Design = "XP", Lines = { newest first: Kind, Amount, Shown, Y, ... } } / :Destroy()
	Pure (specs): XPFeed.wordsFor(kind, amount, label?), XPFeed.textWidth(text, px), XPFeed.Defaults / Words
]]

local TextService = game:GetService("TextService")

local XPFeed = {}
XPFeed.__index = XPFeed

local RUNTIME = "HudNewRuntime" -- GameplayHUDNew.Destroy removes what carries it
local INF = math.huge
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 222, 54) -- #FFDE36 (Goo.Gold): the counting number, the gold flashes
local GOLD_HEX = "FFDE36"
local LIME = Color3.fromRGB(162, 240, 12)

-- the drawn look and the preview's motion (s, design px)
XPFeed.FontPx = 21.5 -- Fredoka 21.5 px
XPFeed.IconW = 34 -- the drawn icon's width: the words start IconW + IconGap from a line's left (the preview's XP_ICON)
XPFeed.SpringK = 900 -- (XP5)
XPFeed.SpringC = 48
XPFeed.LeaveGap = 0.08 -- (XP6)
XPFeed.LeaveTime = 0.25
XPFeed.PushOutTime = 0.15 -- (XP7) the line a 5th pushes out
XPFeed.Rise = 10
XPFeed.Shrink = 0.06
XPFeed.WipeAt = 0.05 -- (XP1)
XPFeed.WipeTime = 0.16
XPFeed.Slide = 14
XPFeed.CountAt = 0.1
XPFeed.CountTime = 0.28
XPFeed.PunchAt = 0.38
XPFeed.PunchTime = 0.22
XPFeed.Punch = 1.18
XPFeed.GlintAt = 0.55
XPFeed.GlintTime = 0.4
XPFeed.BlotDryAt = 0.3 -- (XP2) Goo.dry at ts 1.8 from here: gone by 0.59 s
XPFeed.SprayLead = 0.045 -- (XP2) the droplets' spray is dated this much before the line shows (see drawLine)
XPFeed.CoinDY = -4 -- the flying coins leave 4 px above the line's centre, on its number (the preview's)
-- (2026-10-28, XP10) the kill streak behind a Kill line (s, design px)
XPFeed.StreakIn = 0.14 -- the splat in: wide x0.3 -> 1.12 (outBack), high x1.5 -> 0.86
XPFeed.StreakSettle = 0.1 -- then to x1 both ways
XPFeed.StreakDryAt = 0.3 -- it dries from here: thinner (to x0.3 high), a little wider, fading out
XPFeed.StreakDryTime = 0.32
XPFeed.StreakCoreTime = 0.18 -- the white core fades first
XPFeed.StreakWide = 1.18 -- its width: the line's x this + StreakPad
XPFeed.StreakPad = 28
XPFeed.StreakHigh = 1.5 -- its height: the line's x this
XPFeed.StreakDrops = 3 -- droplets off each end

-- the template's attributes (CONTRACT.md) when one is missing
XPFeed.Defaults = table.freeze({
	DesignX = 945.65,
	DesignBottom = 809.8, -- (2026-10-27, lead) 8 px above the first spot: an ability's ready stamp clears it (device check P1)
	LineStep = 35.5,
	MaxLines = 4,
	Life = 3,
	Clear = 0.1,
	Stagger = 0.18,
	TouchMaxLines = 2,
	TouchDY = -98.8,
	IconGap = 10,
	Grow = 1.25, -- (2026-11-06, XP11) the whole feed this much bigger about the newest line's bottom edge; 1 = as drawn
})
-- (D34) a reward Kind's word; (D35) its icon attribute
XPFeed.Words = table.freeze({ Splat = "Kill", Headshot = "Headshot", Dominating = "Dominating", Assist = "Assist" })
local ICON_ATTRIBUTE: { [string]: string } = {
	Splat = "Icon_Kill",
	Headshot = "Icon_Headshot",
	Dominating = "Icon_Dominating",
	Assist = "Icon_Assist",
}

-- The uploaded icons (build/polish/import/assets_extra.json, 2x pngs): their size in png px (the Icon's ScaleType Fit
-- letterbox) and the part of each that moves on its own (XP4), a round crop of the same picture laid over its spot:
-- the headshot's dot (pulses gold) and the assist's + badge (pops); { centre x, centre y, radius } in png px, measured
-- on the pngs. Another picture just stamps.
type Art = { Px: Vector2, Dot: { number }?, Badge: { number }? }
local ART: { [string]: Art } = {
	["rbxassetid://78052185367506"] = { Px = Vector2.new(74, 70) },
	["rbxassetid://80477072316444"] = { Px = Vector2.new(70, 72), Dot = { 34.75, 34.75, 11.5 } },
	["rbxassetid://86754218727371"] = { Px = Vector2.new(70, 63) },
	["rbxassetid://80339633883974"] = { Px = Vector2.new(70, 65), Badge = { 54.9, 44.6, 14.4 } },
}

------------------------------------------------------------------------------------------------
-- Pure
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
local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end
local function outBack(u: number, s: number?): number
	local k = s or 1.70158
	return 1 + (k + 1) * (u - 1) ^ 3 + k * (u - 1) ^ 2
end
local function esc(text: string): string
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;"):gsub("'", "&apos;"))
end

-- FredokaOne advances at 100 px for ASCII 32 .. 126 (Final.Coins' table): the measure when TextService can't answer
local ADVANCE: { number } = {
	21, 22, 35.5, 62, 39.5, 69.5, 62, 17.5, 32, 32, 42, 44, 20, 36, 19.5, 43.5,
	50.5, 34, 50.5, 50.5, 49, 44, 46.5, 46.5, 48.5, 46.5, 20, 19.5, 52, 39.5, 52, 42.5,
	75.5, 63.5, 53.5, 56.5, 58.5, 53, 53, 59.5, 58, 21.5, 45.5, 53, 49, 72.5, 60, 64.5,
	52.5, 69, 52.5, 48.5, 60.5, 60.5, 65, 83, 61.5, 57, 53.5, 29, 44, 29, 43.5, 68.5,
	40, 49.5, 49, 43, 49.5, 47.5, 37.5, 48.5, 50.5, 21, 21, 44.5, 27, 70.5, 50.5, 50,
	48.5, 48.5, 38, 40.5, 37.5, 50.5, 53, 66, 47, 50, 48.5, 31.5, 18, 31.5, 54,
}
local function tableWidth(text: string): number
	local total = 0
	local ok = pcall(function()
		for _, code in utf8.codes(text) do
			total += if code >= 32 and code <= 126 then ADVANCE[code - 31] else 51.5
		end
	end)
	return if ok then total else #text * 51.5
end

local widths: { [string]: number } = {}
-- `text`'s width in px drawn at `px` px (FredokaOne, at the whole size a TextLabel draws: TextService, kerning in).
-- (2026-11-18, FinalV5) in `font` when given: the template line's own (XPFeed.fontOf; Luckiest Guy on FinalV5)
function XPFeed.textWidth(text: string, px: number, font: Enum.Font?): number
	if text == "" then
		return 0
	end
	local face = font or Enum.Font.FredokaOne
	local size = clamp(math.round(px), 1, 100)
	local key = tostring(size) .. "|" .. face.Name .. "|" .. text
	local known = widths[key]
	if known ~= nil then
		return known
	end
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, size, face, Vector2.new(100000, 1000))
	end)
	local width = if ok and typeof(bounds) == "Vector2" and bounds.X > 0 then bounds.X else tableWidth(text) * size / 100
	widths[key] = width
	return width
end
-- (2026-11-18, FinalV5) a label's font for measuring: its Enum.Font when it has one (Luckiest Guy on FinalV5), else FredokaOne
function XPFeed.fontOf(label: Instance?): Enum.Font
	if label ~= nil and label:IsA("TextLabel") and label.Font ~= Enum.Font.Unknown then
		return label.Font
	end
	return Enum.Font.FredokaOne
end

-- (D34) a line's words "[+5 Coins] Kill" around the number: "[+", "5", " Coins] Kill" (and the word)
function XPFeed.wordsFor(kind: string, amount: number, label: string?): (string, string, string, string)
	local word = (XPFeed.Words :: any)[kind]
	if type(word) ~= "string" then
		local text = if type(label) == "string" and label ~= "" then label else kind
		word = (string.gsub(text, "!+$", ""))
	end
	local num = string.format("%d", math.floor(amount + 0.5))
	return "[+", num, " Coins] " .. word, word
end

-- the words as RichText: the number in its own <font> (gold while it counts, a whole size while it punches)
-- (2026-10-28, XP10) the kill streak's pose `a` s after its line shows: its width and height factors, its alpha and
-- its white core's alpha (both 0 before it shows and once it has dried)
function XPFeed.streakPose(a: number): (number, number, number, number)
	if a < 0 then
		return 0.3, 1.5, 0, 0
	end
	local sx, sy
	if a < XPFeed.StreakIn then
		local u = a / XPFeed.StreakIn
		sx = lerp(0.3, 1.12, outBack(u, 1.4))
		sy = lerp(1.5, 0.86, outCubic(u))
	else
		local u = outCubic(u01(a - XPFeed.StreakIn, XPFeed.StreakSettle))
		sx = lerp(1.12, 1, u)
		sy = lerp(0.86, 1, u)
	end
	local alpha = u01(a, 0.04)
	local core = alpha
	local dry = a - XPFeed.StreakDryAt
	if dry > 0 then
		local du = u01(dry, XPFeed.StreakDryTime)
		alpha *= 1 - du * du
		sy *= lerp(1, 0.3, outCubic(du))
		sx *= lerp(1, 1.06, du)
		core *= 1 - outCubic(u01(dry, XPFeed.StreakCoreTime))
	end
	return sx, sy, alpha, core
end

local function markup(pre: string, num: string, post: string, color: string?, size: number?): string
	if color == nil and size == nil then
		return esc(pre) .. num .. esc(post)
	end
	local open = "<font"
	if color ~= nil then
		open ..= ' color="#' .. color .. '"'
	end
	if size ~= nil then
		open ..= ' size="' .. string.format("%d", size) .. '"'
	end
	return esc(pre) .. open .. ">" .. num .. "</font>" .. esc(post)
end

------------------------------------------------------------------------------------------------
-- Instances
------------------------------------------------------------------------------------------------

type Box = { X: number, Y: number, W: number, H: number }
-- a part's rect in its parent's design px: centre + size
type Rect = { CX: number, CY: number, W: number, H: number }

-- a child's rect in its parent's px (scale units: every template part uses scale)
local function boxIn(item: GuiObject, parent: Box): Box
	local p, s, a = item.Position, item.Size, item.AnchorPoint
	local w, h = s.X.Scale * parent.W, s.Y.Scale * parent.H
	return { X = parent.X + p.X.Scale * parent.W - a.X * w, Y = parent.Y + p.Y.Scale * parent.H - a.Y * h, W = w, H = h }
end
local function rectIn(item: GuiObject, parentW: number, parentH: number): Rect
	local b = boxIn(item, { X = 0, Y = 0, W = parentW, H = parentH })
	return { CX = b.X + b.W / 2, CY = b.Y + b.H / 2, W = b.W, H = b.H }
end

-- a part's design rect (the Screen's DW x DH px) from its scale units up to the Screen
local function designRect(item: GuiObject, screen: Instance, dw: number, dh: number): Box
	local chain: { GuiObject } = {}
	local node: Instance? = item
	while node ~= nil and node ~= screen do
		if node:IsA("GuiObject") then
			table.insert(chain, 1, node)
		end
		node = node.Parent
	end
	local box: Box = { X = 0, Y = 0, W = dw, H = dh }
	for _, part in chain do
		box = boxIn(part, box)
	end
	return box
end

-- a copy of a part, even a non-Archivable one
local function copyOf(source: Instance): Instance
	local archivable = source.Archivable
	source.Archivable = true
	local copy = source:Clone()
	source.Archivable = archivable
	return copy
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
local function setSize(label: TextLabel?, size: number)
	if label ~= nil and label.TextSize ~= size then
		label.TextSize = size
	end
end
local function setRotation(item: GuiObject?, r: number)
	if item ~= nil and math.abs(item.Rotation - r) > 1e-3 then
		item.Rotation = r
	end
end
local function setTint(item: ImageLabel?, color: Color3)
	if item ~= nil and item.ImageColor3 ~= color then
		item.ImageColor3 = color
	end
end

-- (cx, cy, w, h) in a space's px as AnchorPoint 0.5 scale units of that space
local function place(item: GuiObject?, cx: number, cy: number, w: number, h: number, spaceW: number, spaceH: number)
	if item == nil then
		return
	end
	local position = UDim2.fromScale(cx / spaceW, cy / spaceH)
	if item.Position ~= position then
		item.Position = position
	end
	local size = UDim2.fromScale(math.max(w, 0) / spaceW, math.max(h, 0) / spaceH)
	if item.Size ~= size then
		item.Size = size
	end
end

-- True for the frame being stepped while the screen's own show / hide fade (UiScreens.Transitions) runs: the fade owns
-- every transparency it recorded until it ends (it writes them back then), so no transparency is written
local suspended = false

local function fadeImage(item: ImageLabel?, alpha: number, base: number)
	if item == nil or suspended then
		return
	end
	local t = 1 - clamp(alpha, 0, 1) * (1 - base)
	if math.abs(item.ImageTransparency - t) > 1e-3 then
		item.ImageTransparency = t
	end
end
-- a label and its outline, each from its own authored look
local function fadeText(label: TextLabel?, alpha: number, base: number, strokeBase: number?)
	if label == nil or suspended then
		return
	end
	local a = clamp(alpha, 0, 1)
	local t = 1 - a * (1 - base)
	if math.abs(label.TextTransparency - t) > 1e-3 then
		label.TextTransparency = t
	end
	if strokeBase ~= nil then
		local stroke = label:FindFirstChildOfClass("UIStroke")
		local st = 1 - a * (1 - strokeBase)
		if stroke ~= nil and math.abs(stroke.Transparency - st) > 1e-3 then
			stroke.Transparency = st
		end
	end
end

-- a template label drawn at the size this module sets, from RichText (no TextScaled / FitLine: UiScale would re-fit it)
local function exact(label: TextLabel?)
	if label == nil then
		return
	end
	label.TextScaled = false
	label.TextWrapped = false
	label.RichText = true
	label.TextYAlignment = Enum.TextYAlignment.Center
	if label:GetAttribute("FitLine") ~= nil then
		label:SetAttribute("FitLine", nil)
	end
	local big = label:FindFirstChild("BigText")
	if big ~= nil and big:IsA("UIScale") then
		big:Destroy()
	end
end

-- a crop's spot in an icon box (design px) through ScaleType Fit: centre x, y and diameter
local function fitCrop(art: Art, crop: { number }, boxW: number, boxH: number): (number, number, number)
	local aw, ah = art.Px.X / 2, art.Px.Y / 2 -- 2x pngs
	local s = math.min(boxW / aw, boxH / ah)
	local ox, oy = (boxW - aw * s) / 2, (boxH - ah * s) / 2
	return ox + crop[1] / 2 * s, oy + crop[2] / 2 * s, crop[3] * s
end

-- Final.Goo (the sibling), when it carries what this module calls
local KIT_NEEDS = { "land", "dry", "bump", "pop", "teamInk", "newFx", "enabled" }
local function kitOk(goo: any): boolean
	if type(goo) ~= "table" or type(goo.Presets) ~= "table" then
		return false
	end
	for _, name in KIT_NEEDS do
		if type(goo[name]) ~= "function" then
			return false
		end
	end
	return true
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

-- UiScreens.Transitions (the screens' show / hide fades), found as Final.Coins finds it; nil in a bare copy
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
-- Construction
------------------------------------------------------------------------------------------------

local function number(node: Instance, name: string): number
	local value = node:GetAttribute(name)
	return if type(value) == "number" and value == value then value else (XPFeed.Defaults :: any)[name]
end

-- the template's authored looks (transparencies at full alpha), read at rest; the CONTRACT's values until then
local function takeLooks(self: any)
	self._looked = true
	local p = self._template
	local looks = self._looks
	local function image(part: ImageLabel?, fallback: number): number
		return if part ~= nil then part.ImageTransparency else fallback
	end
	local function text(label: TextLabel?, fallback: number, strokeFallback: number): (number, number)
		if label == nil then
			return fallback, strokeFallback
		end
		local stroke = label:FindFirstChildOfClass("UIStroke")
		return label.TextTransparency, if stroke ~= nil then stroke.Transparency else strokeFallback
	end
	looks.Blot = image(p.Blot, 0)
	looks.Rim = image(p.Rim, 0)
	looks.Streak = image(p.Streak, 0.06) -- (XP10)
	looks.StreakCore = image(p.StreakCore, 0.3)
	looks.Icon = image(p.Icon, 0)
	looks.Text, looks.TextStroke = text(p.Text, 0, 0.72)
	looks.Shade, looks.ShadeStroke = text(p.Shadow, 0.58, 0.58)
end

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

export type XPFeed = typeof(setmetatable({} :: { [string]: any }, XPFeed))

function XPFeed.new(ctx: any): XPFeed?
	local c: any = if type(ctx) == "table" then ctx else {}
	local screenGui = c.Gui or c.gui
	local screen = c.Screen or c.screen or c.Root
	if screen == nil and typeof(screenGui) == "Instance" then
		screen = screenGui:FindFirstChild("Screen") or screenGui
	end
	if typeof(screen) ~= "Instance" or not (screen :: Instance):IsA("GuiBase2d") then
		return nil
	end
	local root = screen :: Instance
	local xp = root:FindFirstChild("XPFeed")
	local coinFeed = root:FindFirstChild("CoinFeed")
	if xp == nil or not xp:IsA("GuiObject") or coinFeed == nil or coinFeed:GetAttribute("Style") ~= "XP" then
		return nil -- (D42) the orange coin line (Final.Coins) shows the coins
	end
	local goo = c.Goo or c.goo or SiblingGoo
	if not kitOk(goo) then
		warn("[Final.XPFeed] no Final.Goo kit: the XP Feed stays still")
		return nil
	end
	local templates = xp:FindFirstChild("Templates")
	local line = if templates ~= nil then templates:FindFirstChild("Line") else nil
	local icon = if line ~= nil then line:FindFirstChild("Icon") else nil
	local words = if line ~= nil then line:FindFirstChild("Words") else nil
	local text = if words ~= nil then words:FindFirstChild("Text") else nil
	if
		templates == nil
		or not templates:IsA("GuiObject")
		or line == nil
		or not line:IsA("GuiObject")
		or icon == nil
		or not icon:IsA("ImageLabel")
		or words == nil
		or not words:IsA("GuiObject")
		or text == nil
		or not text:IsA("TextLabel")
	then
		warn("[Final.XPFeed] Screen.XPFeed.Templates.Line lacks Icon / Words.Text: the XP Feed stays still")
		return nil
	end
	local feed = xp :: GuiObject
	local dw, dh = root:GetAttribute("DW"), root:GetAttribute("DH")
	local designW = if type(dw) == "number" and dw > 0 then dw else 1920
	local designH = if type(dh) == "number" and dh > 0 then dh else 1080
	local box = designRect(feed, root, designW, designH)
	-- the template line's geometry in its own design px (the line is placed per line, its parts in its scale)
	local lineBox = boxIn(line :: GuiObject, boxIn(templates :: GuiObject, { X = 0, Y = 0, W = box.W, H = box.H }))
	local lw, lh = math.max(lineBox.W, 1), math.max(lineBox.H, 1)
	-- (2026-11-06, XP11) the feed drawn Grow times bigger about the newest line's bottom edge: its parts are posed in a
	-- design box Grow times smaller about that point, which the frame then draws Grow times bigger
	local grow = clamp(number(feed, "Grow"), 0.25, 4)
	local ax, ay = number(feed, "DesignX"), number(feed, "DesignBottom") + lh / 2
	local drawBox: Box = { X = ax - (ax - box.X) / grow, Y = ay - (ay - box.Y) / grow, W = box.W / grow, H = box.H / grow }
	local blot = line:FindFirstChild("Blot")
	local rim = line:FindFirstChild("BlotRim")
	local streak = line:FindFirstChild("Streak") -- (XP10) the kill streak's parts, when the template has them
	local streakCore = line:FindFirstChild("StreakCore")
	local shadow = (words :: Instance):FindFirstChild("Shadow")
	local layer = if typeof(screenGui) == "Instance" and screenGui:IsA("LayerCollector") then screenGui else nil
	local icons: { [string]: string } = {}
	for kind, attribute in ICON_ATTRIBUTE do
		local value = feed:GetAttribute(attribute)
		icons[kind] = if type(value) == "string" and value ~= "" then value else (icon :: ImageLabel).Image
	end
	local iconGap = number(feed, "IconGap")
	local self = setmetatable({
		_screen = root,
		_gui = screenGui,
		_xp = feed,
		_xpVisible = feed.Visible,
		_store = c.Store or c.store,
		_kit = goo,
		_transitions = c.Transitions or c.transitions or transitionsModule(),
		_fadeGui = layer or root:FindFirstAncestorWhichIsA("LayerCollector"),
		_fading = false,
		_looked = false,
		_dw = designW,
		_dh = designH,
		_box = drawBox, -- (XP11) the box the parts are posed in (the design box when Grow is 1)
		_designBox = box,
		_grow = grow,
		_x = number(feed, "DesignX"),
		_bottom = number(feed, "DesignBottom"),
		_step = number(feed, "LineStep"),
		_max = math.max(1, math.floor(number(feed, "MaxLines"))),
		_life = number(feed, "Life"),
		_clear = number(feed, "Clear"),
		_stagger = number(feed, "Stagger"),
		_touchMax = math.max(1, math.floor(number(feed, "TouchMaxLines"))),
		_touchDY = number(feed, "TouchDY"),
		_wordsLeft = XPFeed.IconW + iconGap,
		_icons = icons,
		_template = {
			Line = line,
			Icon = icon,
			Words = words,
			Text = text,
			Shadow = if shadow ~= nil and shadow:IsA("TextLabel") then shadow else nil,
			Blot = if blot ~= nil and blot:IsA("ImageLabel") then blot else nil,
			Rim = if rim ~= nil and rim:IsA("ImageLabel") then rim else nil,
			Streak = if streak ~= nil and streak:IsA("ImageLabel") then streak else nil,
			StreakCore = if streakCore ~= nil and streakCore:IsA("ImageLabel") then streakCore else nil,
		},
		_geo = {
			W = lw,
			H = lh,
			Icon = rectIn(icon :: GuiObject, lw, lh),
			Blot = if blot ~= nil and blot:IsA("GuiObject") then rectIn(blot, lw, lh) else rectIn(icon :: GuiObject, lw, lh),
			Words = rectIn(words :: GuiObject, lw, lh),
		},
		_looks = { Blot = 0, Rim = 0, Icon = 0, Text = 0, TextStroke = 0.72, Shade = 0.58, ShadeStroke = 0.58, Streak = 0.06, StreakCore = 0.3 },
		_fx = goo.newFx(feed, drawBox.W, drawBox.H),
		_lines = {},
		_pending = {},
		_seq = 0,
		_lastAt = -INF,
		_now = 0,
		_last = nil :: number?,
		_k = 1,
		_textPx = clamp(math.round(XPFeed.FontPx), 1, 100),
		_font = XPFeed.fontOf(text), -- (2026-11-18, FinalV5) the lines' font for measuring
		_phone = false,
		_dy = 0,
		_mapOpen = false,
		_device = nil :: string?,
		_gooFx = true,
		-- (XP10) the kill streak: the template has its Streak and the feed doesn't switch it off
		_streakOn = streak ~= nil and streak:IsA("ImageLabel") and feed:GetAttribute("KillStreak") ~= false,
	}, XPFeed)
	local s: any = self
	s._fading = fadingNow(s)
	if not s._fading then
		takeLooks(s) -- at rest (bound with the screen, before its fades); else at the first Step after the fade
	end
	return self :: any
end

------------------------------------------------------------------------------------------------
-- Lines
------------------------------------------------------------------------------------------------

-- your ink: your team's (Goo.teamInk), your own paint in a free-for-all
local function inkOf(self: any): Color3
	local store = self._store
	if store == nil then
		return LIME
	end
	local okTeam, team = pcall(function()
		return store:LocalTeam()
	end)
	if okTeam and type(team) == "number" and team > 0 then
		return self._kit.teamInk(store, team, team)
	end
	local okInk, color = pcall(function()
		return store:InkColor(store.Player.CombatantId)
	end)
	return if okInk and typeof(color) == "Color3" then color else LIME
end

-- a clone of the template line for one reward (hidden until it shows), its parts found and made ready
local function newLine(self: any, entry: any, at: number): any
	self._seq += 1
	local p = self._template
	local geo = self._geo
	local gui = copyOf(p.Line) :: GuiObject
	gui.Name = "Line_" .. self._seq
	gui.Archivable = false
	gui:SetAttribute(RUNTIME, true)
	gui.AnchorPoint = Vector2.new(0.5, 0.5)
	gui.Visible = false
	local words = gui:FindFirstChild("Words") :: GuiObject
	local text = words:FindFirstChild("Text") :: TextLabel
	local shade = words:FindFirstChild("Shadow")
	if shade ~= nil and shade:IsA("TextLabel") then
		shade.Name = "Shade" -- UiScale keeps a "Shadow" equal to its "Text": the gold tags would colour the shade
	else
		shade = nil
	end
	exact(text)
	exact(shade :: TextLabel?)
	-- the glint (XP1): the words again, white, a band swept across them
	local glint = copyOf(text) :: TextLabel
	glint.Name = "Glint"
	for _, child in glint:GetChildren() do
		child:Destroy()
	end
	glint.TextColor3 = WHITE
	glint.ZIndex = text.ZIndex + 1
	glint.Visible = false
	local band = Instance.new("UIGradient")
	band.Rotation = 10 -- the preview's band leans (100deg)
	band.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.244, 1),
		NumberSequenceKeypoint.new(0.5, 0.05),
		NumberSequenceKeypoint.new(0.756, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	band.Offset = Vector2.new(-1.1, 0)
	band.Parent = glint
	glint.Parent = words
	-- the clip the words wipe in through (XP1)
	local clip = Instance.new("Frame")
	clip.Name = "Clip"
	clip.BackgroundTransparency = 1
	clip.BorderSizePixel = 0
	clip.AnchorPoint = Vector2.new(0.5, 0.5)
	clip.ZIndex = words.ZIndex
	clip.ClipsDescendants = true
	clip.Parent = gui
	words.Parent = clip
	words.AnchorPoint = Vector2.new(0.5, 0.5)
	-- the icon (D35) and, on the headshot / assist pictures, the round crop that moves on its own (XP4)
	local icon = gui:FindFirstChild("Icon") :: ImageLabel
	local image = self._icons[entry.Kind] or self._icons.Splat
	icon.Image = image
	local art = ART[image]
	local crop = if art ~= nil then (art.Dot or art.Badge) else nil
	local pulse: ImageLabel? = nil
	local pulseHome: Rect? = nil
	if art ~= nil and crop ~= nil then
		local made = Instance.new("ImageLabel")
		made.Name = "Pulse"
		made.BackgroundTransparency = 1
		made.BorderSizePixel = 0
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Image = image
		made.ImageRectOffset = Vector2.new(crop[1] - crop[3], crop[2] - crop[3])
		made.ImageRectSize = Vector2.new(crop[3] * 2, crop[3] * 2)
		made.ScaleType = Enum.ScaleType.Stretch
		made.ZIndex = icon.ZIndex
		made.Visible = false
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = made
		made.Parent = icon
		local cx, cy, d = fitCrop(art, crop, geo.Icon.W, geo.Icon.H)
		pulse = made
		pulseHome = { CX = cx, CY = cy, W = d, H = d }
	end
	-- the blot in your ink (XP2), its dark rim as drawn
	local blot = gui:FindFirstChild("Blot")
	local rim = gui:FindFirstChild("BlotRim")
	local ink = inkOf(self)
	if blot ~= nil and blot:IsA("ImageLabel") then
		blot.ImageColor3 = ink
		blot.Visible = false
	else
		blot = nil
	end
	if rim ~= nil and rim:IsA("ImageLabel") then
		rim.Visible = false
	else
		rim = nil
	end
	-- (XP10) a Kill line's streak in your ink under its white core; other lines drop theirs
	local withStreak = entry.Kind == "Splat" and self._streakOn
	local streak: ImageLabel? = nil
	local core: ImageLabel? = nil
	for _, name in { "Streak", "StreakCore" } do
		local part = gui:FindFirstChild(name)
		if part ~= nil and part:IsA("ImageLabel") then
			part.Visible = false
			if not withStreak then
				part:Destroy()
			elseif name == "Streak" then
				part.ImageColor3 = ink
				streak = part
			else
				core = part
			end
		end
	end
	local pre, num, post, word = XPFeed.wordsFor(entry.Kind, entry.Amount, entry.Label)
	local y = self._bottom
	gui.Parent = self._xp -- named and dressed first: UiScale adopts it as it is now
	return {
		Id = self._seq,
		Kind = entry.Kind,
		Amount = entry.Amount,
		Word = word,
		Pre = pre,
		Num = num,
		Post = post,
		Full = pre .. num .. post,
		Push = at,
		At = at + self._clear,
		Y = y,
		V = 0,
		Target = y,
		OutAt = nil :: number?,
		OutTime = XPFeed.LeaveTime,
		Ink = ink,
		Sprayed = false,
		Gui = gui,
		Clip = clip,
		Words = words,
		Text = text,
		Shade = shade,
		Glint = glint,
		Band = band,
		Icon = icon,
		Pulse = pulse,
		PulseHome = pulseHome,
		PulseKind = if art ~= nil and art.Dot ~= nil then "Dot" elseif art ~= nil and art.Badge ~= nil then "Badge" else nil,
		Blot = blot,
		Rim = rim,
		Streak = streak, -- (XP10)
		Core = core,
		StreakSprayed = false,
		Alpha = 0,
		Shown = 0,
		Counting = true,
		View = {},
	}
end

local function maxLines(self: any): number
	return if self._phone then self._touchMax else self._max
end

-- (XP5 / XP7) the newest line takes the bottom slot, the others step up a row; the ones past the limit leave quickly
local function restack(self: any, at: number)
	local max = maxLines(self)
	for i, l in self._lines do
		l.Target = self._bottom - (i - 1) * self._step
		if i > max and l.OutAt == nil then
			l.OutAt = at
			l.OutTime = XPFeed.PushOutTime
		end
	end
end

-- one line lands at `at`: it shows Clear later (XP1), and a new line keeps the others up (XP6)
local function push(self: any, entry: any, at: number)
	local line = newLine(self, entry, at)
	table.insert(self._lines, 1, line)
	restack(self, at)
	self._lastAt = at + self._clear
	for _, l in self._lines do
		if l.OutAt ~= nil and l.OutAt > at then
			l.OutAt = nil
			l.OutTime = XPFeed.LeaveTime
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
		push(self, entry, math.min(entry.Due, now))
	end
end

function XPFeed.OnReward(self: XPFeed, lines: { any }, now: number?)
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
		if not (amount > 0) then
			continue
		end
		index += 1
		local entry = {
			Kind = kind,
			Amount = amount,
			Label = if type(line) == "table" and type(line.Label) == "string" then line.Label else nil,
			Due = at + (index - 1) * s._stagger, -- (XP3)
		}
		if index == 1 then
			push(s, entry, at)
		else
			table.insert(s._pending, entry)
		end
	end
end

function XPFeed.OnEvent(_self: XPFeed, _name: string, _payload: any, _now: number?)
	-- the XP lines carry no names: nothing to keep
end

------------------------------------------------------------------------------------------------
-- Steps
------------------------------------------------------------------------------------------------

local function stepSpring(line: any, dt: number)
	local k, c = XPFeed.SpringK, XPFeed.SpringC
	local r = dt
	while r > 1e-7 do
		local h = math.min(r, 1 / 240)
		local acc = -k * (line.Y - line.Target) - c * line.V
		line.V += acc * h
		line.Y += line.V * h
		r -= h
	end
end

-- a line's widths in design px (the words at the whole size the labels draw): line, words, "[+", the number
local function layoutOf(self: any, line: any): (number, number, number, number)
	local px, k = self._textPx, self._k
	local textW = XPFeed.textWidth(line.Full, px, self._font) / k
	return self._wordsLeft + textW, textW, XPFeed.textWidth(line.Pre, px, self._font) / k, XPFeed.textWidth(line.Num, px, self._font) / k
end

local function state(self: any, now: number, dt: number)
	-- (XP3) the lines of a splat land Stagger apart, each at its own time
	if #self._pending > 0 then
		local keep = {}
		local due = {}
		for _, entry in self._pending do
			if entry.Due <= now then
				table.insert(due, entry)
			else
				table.insert(keep, entry)
			end
		end
		self._pending = keep
		for _, entry in due do
			push(self, entry, entry.Due)
		end
	end
	-- (XP9) a phone keeps the newest TouchMaxLines
	restack(self, now)
	-- (XP6) Life after the newest line shows, they leave oldest first, LeaveGap apart
	local lines = self._lines
	local n = #lines
	if n > 0 and now > self._lastAt + self._life then
		for i, l in lines do
			if l.OutAt == nil then
				l.OutAt = now + (n - i) * XPFeed.LeaveGap
				l.OutTime = XPFeed.LeaveTime
			end
		end
	end
	local keep = {}
	for _, l in lines do
		stepSpring(l, dt)
		if l.OutAt ~= nil and now - l.OutAt > l.OutTime + 0.05 then
			l.Gui:Destroy()
		else
			table.insert(keep, l)
		end
	end
	self._lines = keep
end

-- one line's pose at `now` (everything in design px, placed in Scale of its parent)
local function drawLine(self: any, line: any, now: number)
	local kit = self._kit
	local view = line.View
	local a = now - line.At
	local out = if line.OutAt ~= nil and now > line.OutAt then outCubic(u01(now - line.OutAt, line.OutTime)) else 0
	local alpha = 1 - out
	local shown = a >= 0 and alpha > 0.002
	setVisible(line.Gui, shown)
	line.Alpha = if shown then alpha else 0
	local w, textW, preW, numW = layoutOf(self, line)
	local box = self._box
	local geo = self._geo
	local lh = geo.H
	local cy = line.Y + self._dy - XPFeed.Rise * out
	view.Shown = shown
	view.Y = cy
	view.Left = self._x - w / 2
	view.Width = w
	view.Alpha = line.Alpha
	view.Leaving = line.OutAt ~= nil and now >= line.OutAt
	if not shown then
		return
	end
	-- (XP6) the line leaves: fade, rise 10 px, shrink 6 % (its parts scale with it)
	local s = 1 - XPFeed.Shrink * out
	place(line.Gui, self._x - box.X, cy - box.Y, w * s, lh * s, box.W, box.H)
	-- (XP2) the ink: droplets as it shows (+ a sparkle for a headshot / dominating, XP4)
	local left = self._x - w / 2
	local bx, by = left + geo.Blot.CX - box.X, cy - lh / 2 + geo.Blot.CY - box.Y
	if not line.Sprayed then
		line.Sprayed = true
		if self._gooFx then
			-- (Final.Goo's Fx drops a droplet whose own start delay, up to 0.025 s at ts 1.6, hasn't passed at its first
			-- Step: the spray is dated SprayLead earlier so all 4 are already under way when they're first drawn)
			self._fx:Spray(bx, by, 4, line.Ink, { dist = { 1.0, 1.6 }, size = { 4, 7 }, radius = 17, gravity = 520, hold = 0.16 }, line.At - XPFeed.SprayLead)
			if line.Kind == "Headshot" or line.Kind == "Dominating" then
				self._fx:Sparkle(bx + 13, by - 13, { size = 10 }, line.At)
			end
		end
	end
	local looks = self._looks
	-- (XP1 / XP4) the icon stamps in; the headshot's target spins in a quarter turn, the crown drops in 10 px, both flash
	-- gold
	local kind = line.Kind
	local is, ir, ia = kit.land(a, kit.Presets.Stamp, 1, 1)
	local spin = if kind == "Headshot" then -90 * (1 - outBack(u01(a, 0.3), 1.6)) else 0
	local drop = if kind == "Dominating" then -10 * (1 - outBack(u01(a, 0.26), 2)) else 0
	local gold = if kind == "Headshot" or kind == "Dominating" then 1 - u01(a - 0.12, 0.35) else 0
	local tint = WHITE:Lerp(GOLD, gold)
	local ic = geo.Icon
	place(line.Icon, ic.CX, ic.CY + drop, ic.W * is, ic.H * is, w, lh)
	setRotation(line.Icon, ir + spin)
	setTint(line.Icon, tint)
	fadeImage(line.Icon, ia * alpha, looks.Icon)
	view.IconScale = is
	view.IconRotation = ir + spin
	view.IconDrop = drop
	view.Gold = gold
	-- the headshot's dot pulses (x1.45, gold); the assist's badge pops (to x1.3): only above the drawn one
	local pulse = line.Pulse :: ImageLabel?
	if pulse ~= nil and line.PulseHome ~= nil then
		local k = if line.PulseKind == "Dot" then kit.bump(a - 0.12, 0.25, 1.45) else kit.pop(a - 0.1, 0.24, 0, 1.3)
		local on = k > 1.005
		setVisible(pulse, on)
		if on then
			local home = line.PulseHome
			place(pulse, home.CX, home.CY, home.W * k, home.H * k, ic.W, ic.H)
			setTint(pulse, tint)
			fadeImage(pulse, ia * alpha, looks.Icon)
		end
		view.Pulse = if on then k else 1
	end
	-- (XP2) the blot splats on under the icon, then dries away by 0.6 s
	local blot, rim = line.Blot :: ImageLabel?, line.Rim :: ImageLabel?
	local bs, br, ba = kit.land(a, kit.Presets.Splat, 1, 1)
	local ds, da = kit.dry(a - XPFeed.BlotDryAt, 1.8)
	local blotAlpha = if self._gooFx then ba * da * 0.95 * alpha else 0
	local blotOn = blotAlpha > 0.002
	local bg = geo.Blot
	for _, part in { blot, rim } do
		setVisible(part, blotOn)
		if part ~= nil and blotOn then
			place(part, bg.CX, bg.CY, bg.W * bs * ds, bg.H * bs * ds, w, lh)
			setRotation(part, br)
		end
	end
	if blotOn then
		fadeImage(blot, blotAlpha, looks.Blot)
		fadeImage(rim, blotAlpha, looks.Rim)
	end
	view.Blot = blotAlpha
	view.BlotScale = bs * ds
	-- (XP10) the kill streak: the reference's light streak as goo, behind the whole line
	local streak, core = line.Streak :: ImageLabel?, line.Core :: ImageLabel?
	if streak ~= nil then
		local sx, sy, sa, ca = XPFeed.streakPose(a)
		local on = self._gooFx and sa * alpha > 0.002
		local coreOn = on and core ~= nil and ca * alpha > 0.002
		setVisible(streak, on)
		setVisible(core, coreOn)
		local full = w * XPFeed.StreakWide + XPFeed.StreakPad
		if on then
			local sw, shh = full * sx, lh * XPFeed.StreakHigh * sy
			place(streak, w / 2, lh / 2, sw, shh, w, lh)
			fadeImage(streak, sa * alpha, looks.Streak)
			if coreOn then
				place(core, w / 2, lh * 0.46, sw * 0.9, shh * 0.42, w, lh)
				fadeImage(core, ca * alpha, looks.StreakCore)
			end
			if not line.StreakSprayed and a >= 0.02 then
				line.StreakSprayed = true
				local half = full / 2 - 8
				local drops = { dist = { 1.1, 1.8 }, size = { 3, 6 }, radius = 9, gravity = 480, hold = 0.12 }
				self._fx:Spray(self._x - half - box.X, cy - box.Y, XPFeed.StreakDrops, line.Ink, drops, line.At + 0.02)
				self._fx:Spray(self._x + half - box.X, cy - box.Y, XPFeed.StreakDrops, line.Ink, drops, line.At + 0.02)
			end
		end
		view.Streak = if on then sa * alpha else 0
		view.StreakCore = if coreOn then ca * alpha else 0
		view.StreakWide = sx
		view.StreakHigh = sy
	end
	-- (XP1) the words wipe in left to right through the clip with a 14 px slide
	local wu = outCubic(u01(a - XPFeed.WipeAt, XPFeed.WipeTime))
	local slide = -XPFeed.Slide * (1 - wu)
	local wl = self._wordsLeft
	local wg = geo.Words
	local ww = textW + 16
	local clipL = wl + slide - 8
	local clipR = wl + slide + wu * (textW + 6)
	local clipT, clipB = wg.CY - wg.H / 2 - 8, wg.CY + wg.H / 2 + 8
	local clip = line.Clip :: Frame
	place(clip, (clipL + clipR) / 2, (clipT + clipB) / 2, clipR - clipL, clipB - clipT, w, lh)
	local clipping = wu < 1
	if clip.ClipsDescendants ~= clipping then
		clip.ClipsDescendants = clipping
	end
	place(line.Words, wl + slide + ww / 2 - clipL, wg.CY - clipT, ww, wg.H, clipR - clipL, clipB - clipT)
	view.Wipe = wu
	view.Slide = slide
	-- (XP1, D36) the number counts up from 0 in gold, then turns the drawn white with a punch (a whole size: RichText
	-- takes whole sizes only)
	local cu = u01(a - XPFeed.CountAt, XPFeed.CountTime)
	local n = math.round(line.Amount * outCubic(cu))
	local counting = cu < 1
	local punch = kit.bump(a - XPFeed.PunchAt, XPFeed.PunchTime, XPFeed.Punch)
	local size = clamp(math.round(XPFeed.FontPx * self._k * s), 1, 100)
	local numSize = clamp(math.round(size * punch), 1, 100)
	local sizeTag = if numSize > size then numSize else nil
	-- (2026-11-12, audit client_ui_hud#1) the RichText only when the number, its gold or its punch size changed (it was
	-- rebuilt twice a frame per line, ~20 gsubs each); the three labels are this line's own clones, only this writes them
	if line.MarkN ~= n or line.MarkGold ~= counting or line.MarkSize ~= sizeTag then
		line.MarkN, line.MarkGold, line.MarkSize = n, counting, sizeTag
		local numText = string.format("%d", n)
		local plain = markup(line.Pre, numText, line.Post, nil, sizeTag)
		setText(line.Text, markup(line.Pre, numText, line.Post, if counting then GOLD_HEX else nil, sizeTag))
		setText(line.Shade, plain)
		setText(line.Glint, plain)
	end
	setSize(line.Text, size)
	setSize(line.Shade, size)
	setSize(line.Glint, size)
	fadeText(line.Text, alpha, looks.Text, looks.TextStroke)
	fadeText(line.Shade, alpha, looks.Shade, looks.ShadeStroke)
	line.Shown = n
	line.Counting = counting
	view.Number = n
	view.Counting = counting
	view.Punch = punch
	view.TextSize = size
	view.NumberSize = sizeTag
	-- (XP1) one glint crosses the words after the punch
	local gu = (a - XPFeed.GlintAt) / XPFeed.GlintTime
	local glintOn = gu > 0 and gu < 1
	setVisible(line.Glint, glintOn)
	if glintOn then
		local offset = Vector2.new(lerp(-1.1, 1.1, gu), 0)
		if line.Band.Offset ~= offset then
			line.Band.Offset = offset
		end
		fadeText(line.Glint, alpha, 0, nil)
	end
	view.Glint = if glintOn then gu else nil
	-- the number's spot, for the flying coins (XP8)
	view.NumberX = left + wl + preW + numW / 2
	view.TextW = textW
end

local function draw(self: any, now: number)
	setVisible(self._xp, not self._mapOpen) -- (XP9) the live rule: the player's own parts step aside under the big map
	for _, line in self._lines do
		drawLine(self, line, now)
	end
	self._fx:Step(now)
end

local function looks(self: any, _now: number)
	if not self._looked and not self._fading then
		takeLooks(self)
	end
end

function XPFeed.Step(self: XPFeed, frame: any, info: any?, _entry: any?)
	local s = self :: any
	local now = if type(frame) == "number" then frame elseif type(frame) == "table" and type(frame.Now) == "number" then frame.Now else s._now
	local last = s._last
	local dt = if last ~= nil then clamp(now - last, 0, 0.25) else 0
	if dt ~= dt then
		dt = 0
	end
	s._last = now
	s._now = now
	local device = if type(frame) == "table" then frame.Device else nil
	s._device = device
	s._phone = device == "Touch" and (s._screen :: Instance):GetAttribute("PhoneLayout") ~= false
	s._dy = if s._phone then s._touchDY else 0
	s._mapOpen = type(info) == "table" and info.MapOpen == true
	s._gooFx = s._kit.enabled(s._screen)
	-- screen px per design px (the feed keeps its design aspect); 1 while nothing is laid out (a spec); x Grow (XP11)
	local size = (s._xp :: GuiObject).AbsoluteSize
	s._k = if size.Y > 1 and size.X > 1 then size.Y / s._box.H else s._grow
	s._textPx = clamp(math.round(XPFeed.FontPx * s._k), 1, 100)
	-- (2026-10-27, lead; device check P3) the touch offset follows the Screen's height, as the touch ability row does
	-- (TouchAbilities is a Scale spot of the Screen): TouchDY is design px of a 1080-high Screen, turned into the feed's own
	-- scale, so on 4:3 / 16:10 touch screens the feed rises as far as the abilities (16:9 and wider: unchanged)
	if s._phone then
		local screen = s._screen :: Instance
		local screenH = if screen:IsA("GuiBase2d") then (screen :: GuiBase2d).AbsoluteSize.Y else 0
		if screenH > 1 and s._k > 0 then
			s._dy = s._touchDY * (screenH / s._dh) / s._k
		end
	end
	-- the screen's own show / hide fade owns the transparencies while it runs (poses and words go on); the authored
	-- looks are read once it rests
	s._fading = fadingNow(s)
	suspended = s._fading
	for _, stage in {
		{ "looks", looks },
		{ "state", function(me: any, at: number)
			state(me, at, dt)
		end },
		{ "draw", draw },
	} :: { any } do
		local ok, err = pcall(stage[2], s, now)
		if not ok then
			warn("[Final.XPFeed] " .. stage[1] .. ": " .. tostring(err))
		end
	end
	suspended = false
end

------------------------------------------------------------------------------------------------
-- The flying coins' start (XP8)
------------------------------------------------------------------------------------------------

-- the line the coins of a `kind` reward leave: the newest of that kind, else the newest; with a `key`, that line only
-- (nil once it's gone: the coins keep the spot they had)
local function lineFor(self: any, kind: string?, key: number?): any
	if key ~= nil then
		for _, line in self._lines do
			if line.Id == key then
				return line
			end
		end
		return nil
	end
	if kind ~= nil then
		for _, line in self._lines do
			if line.Kind == kind then
				return line
			end
		end
	end
	return self._lines[1]
end

-- a line's number in design px (its digits' middle, CoinDY above its centre)
local function numberPoint(self: any, line: any): (number, number)
	local w, _, preW, numW = layoutOf(self, line)
	return self._x - w / 2 + self._wordsLeft + preW + numW / 2, line.Y + self._dy + XPFeed.CoinDY
end

-- design px (the Screen's) -> absolute screen px through the feed's drawn box (it keeps the design aspect)
local function absolute(self: any, x: number, y: number): Vector2?
	local feed = self._xp :: GuiObject
	local size = feed.AbsoluteSize
	if size.X <= 1 or size.Y <= 1 then
		return nil
	end
	local box = self._box
	return feed.AbsolutePosition + Vector2.new((x - box.X) / box.W * size.X, (y - box.Y) / box.H * size.Y)
end

function XPFeed.CoinOrigin(self: XPFeed, kind: string?, key: number?): Vector2?
	local s = self :: any
	local line = lineFor(s, kind, key)
	if line == nil then
		return nil
	end
	local x, y = numberPoint(s, line)
	return absolute(s, x, y)
end

-- the same point in the Screen's design px (Final.Coins flies its coins in a scale-of-the-Screen space: on a screen
-- that isn't 16:9 the feed's drawn box differs from its design box, so the point goes through the drawn one)
function XPFeed.CoinOriginDesign(self: XPFeed, kind: string?, key: number?): (Vector2?, number?)
	local s = self :: any
	local line = lineFor(s, kind, key)
	if line == nil then
		return nil, nil
	end
	local x, y = numberPoint(s, line)
	local abs = absolute(s, x, y)
	local screen = s._screen :: Instance
	if abs ~= nil and screen:IsA("GuiBase2d") then
		local pos, size = (screen :: GuiBase2d).AbsolutePosition, (screen :: GuiBase2d).AbsoluteSize
		if size.X > 1 and size.Y > 1 then
			return Vector2.new((abs.X - pos.X) / size.X * s._dw, (abs.Y - pos.Y) / size.Y * s._dh), line.Id
		end
	end
	return Vector2.new(x, y), line.Id
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function XPFeed.Reset(self: XPFeed)
	local s = self :: any
	for _, line in s._lines do
		line.Gui:Destroy()
	end
	s._lines = {}
	s._pending = {}
	s._lastAt = -INF
	s._last = nil
	s._fx:Clear()
end

function XPFeed.Inspect(self: XPFeed): { [string]: any }
	local s = self :: any
	local lines = {}
	for _, line in s._lines do
		local view = table.clone(line.View)
		view.Id = line.Id
		view.Kind = line.Kind
		view.Amount = line.Amount
		view.Word = line.Word
		view.Words = line.Full
		view.Text = line.Pre .. string.format("%d", line.Shown) .. line.Post
		view.Name = line.Gui.Name
		view.Icon = line.Icon.Image
		view.Ink = line.Ink:ToHex()
		view.Push = line.Push
		view.At = line.At
		view.Target = line.Target + s._dy
		view.Spring = line.Y + s._dy
		view.Leaving = line.OutAt ~= nil and s._now >= line.OutAt
		table.insert(lines, view)
	end
	local origin = s:CoinOriginDesign()
	return {
		Design = "XP",
		Built = "Template",
		Lines = lines,
		Count = #s._lines,
		Pending = #s._pending,
		MaxLines = maxLines(s),
		Phone = s._phone,
		DY = s._dy,
		MapOpen = s._mapOpen,
		Visible = (s._xp :: GuiObject).Visible,
		Looked = s._looked,
		Fading = s._fading,
		GooFx = s._gooFx,
		KillStreak = s._streakOn, -- (XP10)
		Fx = #s._fx.Items,
		X = s._x,
		Bottom = s._bottom,
		LineStep = s._step,
		LastAt = s._lastAt,
		Scale = s._k,
		TextPx = s._textPx,
		Origin = origin,
		Box = table.clone(s._designBox),
		DrawBox = table.clone(s._box), -- (XP11)
		Grow = s._grow,
	}
end

function XPFeed.Destroy(self: XPFeed)
	local s = self :: any
	XPFeed.Reset(self)
	s._fx:Destroy()
	setVisible(s._xp, s._xpVisible)
end

return XPFeed
