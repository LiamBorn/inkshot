--!strict
--[[
	GameplayHUDNew.Final.Roster (2026-10-21, FinalGameplayHUD build, piece "roster"; plan
	reference/final_gameplay_hud/PLAN.md §5 R1-R9 with D6, D7, D29 and the §2b size; build record
	reference/final_gameplay_hud/build/roster/CHANGES.md; contract build/CONTRACT.md) — the top 10: one ranked row of
	ink splat cards across both teams, centred under the clock. Every pose is a function of time stamps (frame-stepped,
	no TweenService), ported from the plan's preview (preview/src/final.js: ranking, relayout, slotX, makeCard,
	renderRoster, sprayCard and the trophy), which every video was rendered from.

	Who is shown (D6): store:Participants() in KillBarModel order (kills, then fewer deaths, more assists, the name); the
	top 10 get cards. (Top10.YouOnLast = true, off since 2026-10-29) below 10th, the 10th card is you with your real
	place ("13th"). Phones (D29: frame.Device "Touch", unless the Screen says PhoneLayout = false): 6 cards.
	A card (Screen.Top10.CardTemplate cloned into Card_<CombatantId>): the splat in its player's team ink (InkTint grey
	pictures + a white Gloss, painted with Goo.teamInk), the player's round headshot on it (no dark well; a person icon
	tinted toward their ink when there's no headshot), the kill count in the team ink, "2nd" ... "10th" top left (the
	trophy rides the 1st card). Yours (D7): a yellow rank, and your card breathes over a pulsing gold glow.
	(2026-10-23, the user on the live row: "remove the black circle, have it just show the player icon. Remove the arrow
	right above the player that represents you (give a different animation)") the Well and the ▼ (YouMark) are gone;
	YouGlow (a soft gold halo, ring and faint disc under every card, so it never covers one) pulses alpha 0.25 <-> 0.6 in
	step with your card's breathe (x1.00 <-> x1.05, 1.6 s); reduced motion: a steady glow, no breathe.
	(2026-10-29, the user on the live row: "Remove the glow around the player list to represent you ... & remove the
	yellow ..., it should just be the regular color like everything else", "make the Player List a little bit bigger & it
	should also show however many players are in the server (If there is more than 10 players then it should just show
	the top 10 players") your card has no glow and a white rank like the others (it keeps its breathe, the 10-23
	animation); the row is x1.15 (Roster.Grow) about its centre line, under the Points splats; one card per
	player, at most the real top 10 (phones: the top 6). Switches on Screen.Top10 (bake writes both false):
	YouHighlight = true brings back the glow and the yellow rank, YouOnLast = true the 10th card as you below 10th.

	  R1  match start: the cards pop in from 1st outward (0 -> 1.18 -> 1, 0.28 s, 0.05 s apart), each rank label after
	      its card; the trophy drops onto the 1st card (outBack, +0.3 s)
	  R2  a splat: the killer's card punches x1.12, its kill count pops x1.35, 4 droplets spray in its ink (Goo Fx)
	  R3  a rank change: the cards slide on a spring (k 170, c 26); a card moving up hops 7 px; its rank flips (0.2 s)
	  R4  a new 1st: the trophy jumps over in an arc (0.45 s, a full turn), lands with a bump and two sparkles
	  R5  (YouOnLast) you below 10th: the 10th card is you with your place; climbing back, your card slides to its rank
	      and the real 10th takes the last card
	  R6  splatted: grey (0.2 s after a 0.12 s beat), x0.86, droops 7 deg, an ✕ stamps over the icon (1.7 -> 1)
	  R7  respawn: the colour comes back, the card pops 0.86 -> 1.16 -> 1 and an ink ring grows out of the icon
	  R8  joins / leaves: a new card pops in at its place; a leaving card dries away (shrinks 15 % and fades)
	  R9  phones: the top 6 (the top 5 + you with YouOnLast)
	Sizes (§2b): the frame's Leaderboard x0.85 toward (960, 176), its top 12 px under the scaled Points splats; x1.15
	since 2026-10-29 (Roster.Grow), about the cards' centre line (y 203.5). Hidden
	while the big map is open (the top bar's live rule). Sprays and sparkles follow the GooFx switch (D26). The icon
	flashes white when its player loses HP (the live cards' T5, without the shake; Roster.HitFlash).

	  Roster.new(ctx) -> Roster?     ctx { Root (the Screen), Store, Goo?, Lib { Ui?, KillBarModel }, Motion? (HudMotion:
	                                 the intro clock, key "Timer"; without it the row runs its entrance from its first fill) }
	  :OnEvent(name, payload, now)   CombatantEliminated: the killer's punch + spray, the victim's grey (the record's Alive
	                                 and Kills do the same when no event comes)
	  :Step(frame, info, entry)      frame { Dt, Now, Device }; info { MapOpen? }
	                                 (ctx.Reduced: () -> boolean, else UiFx.IsReducedMotion: your steady glow)
	  :Reset() / :Inspect() / :Destroy()
	Parts the template lacks are built at runtime (Top10, its CardTemplate, Trophy, YouGlow and the Fx layer), with the
	import's pictures (Roster.Art) or stand-ins until those exist. The module lays out each card's Rank and Kills itself
	(they move between the 1st card's look and the others'); the rest of a template's card keeps its authored layout.
	Pure (specs): Roster.slotX, toScreen, rankText, spring, filter
	(2026-11-18, the FinalV5 build piece E: reference/gameplay_ui_build/round/CHANGES.md) On a template with Screen.RoundEnd
	(FinalV5) this binder hosts GameplayHUDNew.RoundEnd (the Duel's ROUND WON / LOST / DRAW and MATCH POINT): it hands it
	every event first, steps it before the row and fades the whole row by its TopFade (D17: out in 0.15 s while the words
	show, back after). Runtime-built labels take the template's font (its CardTemplate's labels: FinalV5 Luckiest Guy, D29).
	Inspect().RoundEnd / TopFade.
]]

local Roster = {}
Roster.__index = Roster

local RUNTIME = "HudNewRuntime" -- GameplayHUDNew.Destroy removes what carries it
local POSE = "RosterPose"
local HALF = Vector2.new(0.5, 0.5)
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 222, 54) -- #FFDE36, yours (D7; Goo.Gold)
local OUTLINE = Color3.fromRGB(10, 10, 18) -- #0A0A12, the labels' edge
local SHADOW = Color3.fromRGB(10, 7, 18) -- #0A0712, their drop shadow and the ✕'s edge
local AVATAR_DEAD = Color3.fromRGB(110, 110, 120) -- a splatted headshot (as the live cards)
local FONT_DEFAULT = Font.fromEnum(Enum.Font.FredokaOne)
-- the font of the labels built here: (2026-11-18, FinalV5 D29) the template's own (Roster.new: its CardTemplate's labels)
local FONT = FONT_DEFAULT
local EVENT_GRACE = 1.5 -- s an elimination event waits for the record's Alive / Kills to follow it

-- (2026-11-18, FinalV5 piece E) the Duel round end (GameplayHUDNew.RoundEnd), when it is there
local RoundEndModule: any = (function(): any
	local final = script.Parent
	local folder = if final ~= nil then final.Parent else nil
	local module = if folder ~= nil then folder:FindFirstChild("RoundEnd") else nil
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			return result
		end
		warn("[GameplayHUDNew.Final.Roster] RoundEnd could not be loaded: " .. tostring(result))
	end
	return nil
end)()

-- the frame's Leaderboard (1189:353) as the preview draws it, in frame px before the §2b scale
Roster.Slots = 10
Roster.PhoneSlots = 6 -- (D29) the top 6 (the top 5 + you with Top10.YouOnLast)
Roster.CardY = 226.5 -- the cards' centre line
Roster.FirstX = 690 -- slot 1's centre as drawn (7 cards)
Roster.SecondX = 792 -- slot 2's
Roster.Pitch = 88.8
Roster.FirstSize = 136 -- the 1st card is bigger
Roster.CardSize = 118
-- (§2b) the row shrinks x0.85 toward (960, 176) and moves up so its top sits 12 px under the Points splats (those
-- shrink x0.9 toward (960, 10); their bottom is y 164 as drawn)
-- (2026-10-29, the user: "a little bit bigger") then x1.15 (Roster.Grow) about the cards' centre line, which stays at
-- y 203.5: a card 100.3 -> 115.3 px (the 1st 115.6 -> 132.9), its top 153.4 -> 145.9, its bottom 253.7 -> 261.2
Roster.Grow = 1.15
Roster.Scale = 0.85 * Roster.Grow
Roster.AnchorX = 960
Roster.AnchorY = 176
Roster.ShiftY = 10 + (164 - 10) * 0.9 + 12 - 176 - (Roster.CardY - 176) * (Roster.Scale - 0.85)
Roster.IntroLead = 0.35 -- (R1) s after the HUD's intro cue the 1st card pops
Roster.HitFlash = true
-- Top10's design rect when the template has none (screen design px): the row, the trophy's arc and your glow fit inside
Roster.DefaultRect = table.freeze({ X = 360, Y = 110, W = 1200, H = 190 })
-- the import piece's pictures (build/import: art/uploads.json, assets.json)
Roster.Art = {
	CardSplat = "rbxassetid://96231486063383", -- CardSplat_tint: the card splat, InkTint grey (Figma 1189:355)
	CardGloss = "rbxassetid://105910795754878", -- CardSplat_gloss: its white highlights
	Trophy = "rbxassetid://72810883155034", -- R36: the 1st card's trophy, its hard drop shadow baked in
	-- (2026-10-23) no headshot (a bot without AvatarUserId): the live cards' placeholder person icon (Trythis import R5)
	Glyph = "rbxassetid://127006283025520",
}
Roster.ArtScale = 138 / 136 -- the card pictures cover 138 design px around the 1st card's 136 (the outline's margin)
Roster.TrophySize = Vector2.new(42, 44) -- frame px: the trophy picture's box (84 x 88 px at 2 px a design px)
-- (D7, 2026-10-23) your card: a breathe and a gold glow under it, in step
Roster.Breathe = 0.05 -- x1.00 <-> x1.05
Roster.BreathePeriod = 1.6 -- s
Roster.GlowAlpha = { 0.25, 0.6 } -- the glow's ring and its soft halo; reduced motion: the top one, steady
Roster.GlowDisc = 0.25 -- the faint gold disc under the halo, as a share of that alpha
Roster.GlowSize = 1.08 -- the glow's diameter over the card's width
-- (2026-10-29) the switches on Screen.Top10, read every frame (Roster.bake writes both false): YouHighlight = true
-- brings back your glow and yellow rank (D7, 10-23); YouOnLast = true the 10th card as you below 10th (R5)
local YOU_HIGHLIGHT, YOU_ON_LAST = "YouHighlight", "YouOnLast"

-- the card's parts in card-relative scale (the preview's .rc rules: the headshot a third of the card, where the well was)
local ICON = 0.333
local ICON_X, ICON_Y = 0.333 + ICON / 2, 0.33 + ICON / 2
-- the person icon: its figure (28 x 30 of the 64 px picture, centred 7 px above the middle) 0.3 of the card wide on the icon
local GLYPH = 0.3 / (28 / 64)
local GLYPH_Y = ICON_Y + (32 - 25) / 64 * GLYPH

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
local function outBack(u: number): number
	local k = 1.70158
	return 1 + (k + 1) * (u - 1) ^ 3 + k * (u - 1) ^ 2
end
local function inOutSine(u: number): number
	return -(math.cos(math.pi * u) - 1) / 2
end
local function ordinal(n: number): string
	local v = n % 100
	local suffix = "th"
	if v < 11 or v > 13 then
		local d = n % 10
		suffix = if d == 1 then "st" elseif d == 2 then "nd" elseif d == 3 then "rd" else "th"
	end
	return tostring(n) .. suffix
end

-- (preview slotX) slot k's centre x in frame px with n cards: slot 1 as drawn, the rest a pitch apart, centred
function Roster.slotX(k: number, n: number): number
	local x = if k == 1 then Roster.FirstX else Roster.SecondX + (k - 2) * Roster.Pitch
	return x - (math.max(n, 1) - 7) * Roster.Pitch / 2
end

-- (§2b) a frame point in screen design px (1920 x 1080)
function Roster.toScreen(x: number, y: number): (number, number)
	return Roster.AnchorX + (x - Roster.AnchorX) * Roster.Scale,
		Roster.AnchorY + (y - Roster.AnchorY) * Roster.Scale + Roster.ShiftY
end

-- "1st" on the trophy's card, "2nd" ... "10th", or your real place on the last card ("13th")
function Roster.rankText(slot: number, place: number): string
	return if slot == 1 then "1st" else ordinal(place)
end

-- (preview Spring) semi-implicit Euler in 1/240 s steps, so a frame rate never changes the path
function Roster.spring(x: number, v: number, target: number, k: number, c: number, dt: number): (number, number)
	local r = dt
	while r > 1e-7 do
		local h = math.min(r, 1 / 240)
		v += (-k * (x - target) - c * v) * h
		x += v * h
		r -= h
	end
	return x, v
end

-- a splatted card's colours: CSS grayscale(0.9 u) then brightness(1 - 0.25 u), u = how splatted (0..1)
function Roster.filter(c: Color3, u: number): Color3
	if u <= 0 then
		return c
	end
	local l = 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
	local g = c:Lerp(Color3.new(l, l, l), 0.9 * u)
	local b = 1 - 0.25 * u
	return Color3.new(g.R * b, g.G * b, g.B * b)
end

------------------------------------------------------------------------------------------------
-- Instances
------------------------------------------------------------------------------------------------

local function mark(instance: Instance)
	instance:SetAttribute(RUNTIME, true)
	instance.Archivable = false
end

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	if parent ~= nil then
		instance.Parent = parent
	end
	return instance
end

-- an edge the HUD's Scaler keeps in proportion to the screen (BaseThickness, authored at 1080p)
local function stroke(parent: Instance, thickness: number, color: Color3, transparency: number?): UIStroke
	local s = make("UIStroke", {
		Thickness = thickness,
		Color = color,
		Transparency = transparency or 0,
		LineJoinMode = Enum.LineJoinMode.Round,
	})
	s:SetAttribute("BaseThickness", thickness)
	s.Parent = parent
	return s
end

local function round(parent: Instance)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, parent)
end

local function find(node: Instance?, name: string): Instance?
	return if node ~= nil then node:FindFirstChild(name, true) else nil
end

-- the TextLabels of a label part (a TextLabel, or a Frame { Shadow, Text })
local function labelsOf(node: Instance?): { TextLabel }
	local out: { TextLabel } = {}
	if node == nil then
		return out
	end
	if node:IsA("TextLabel") then
		table.insert(out, node)
		return out
	end
	for _, c in node:GetChildren() do
		if c:IsA("TextLabel") then
			table.insert(out, c)
		end
	end
	return out
end
local function mainLabel(node: Instance?): TextLabel?
	if node ~= nil and node:IsA("TextLabel") then
		return node
	end
	local text = if node ~= nil then node:FindFirstChild("Text") else nil
	return if text ~= nil and text:IsA("TextLabel") then text else nil
end

local function setVisible(g: GuiObject?, on: boolean)
	if g ~= nil and g.Visible ~= on then
		g.Visible = on
	end
end
local function setPos(g: GuiObject?, x: number, y: number)
	if g ~= nil then
		local p = g.Position
		if math.abs(p.X.Scale - x) > 1e-5 or math.abs(p.Y.Scale - y) > 1e-5 or p.X.Offset ~= 0 or p.Y.Offset ~= 0 then
			g.Position = UDim2.fromScale(x, y)
		end
	end
end
local function setSize(g: GuiObject?, w: number, h: number)
	if g ~= nil then
		local s = g.Size
		if math.abs(s.X.Scale - w) > 1e-5 or math.abs(s.Y.Scale - h) > 1e-5 or s.X.Offset ~= 0 or s.Y.Offset ~= 0 then
			g.Size = UDim2.fromScale(w, h)
		end
	end
end
local function setRot(g: GuiObject?, r: number)
	if g ~= nil and math.abs(g.Rotation - r) > 1e-3 then
		g.Rotation = r
	end
end
local function setScale(s: UIScale?, value: number)
	local v = math.max(value, 0.001)
	if s ~= nil and math.abs(s.Scale - v) > 1e-4 then
		s.Scale = v
	end
end
local function poseOf(g: Instance?, name: string): UIScale?
	if g == nil then
		return nil
	end
	local existing = g:FindFirstChild(name)
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	local s = make("UIScale", { Name = name })
	mark(s)
	s.Parent = g
	return s
end
local function setText(node: Instance?, text: string)
	for _, l in labelsOf(node) do
		if l.Text ~= text then
			l.Text = text
		end
	end
end
local function setTextColor(node: Instance?, color: Color3)
	local l = mainLabel(node)
	if l ~= nil and l.TextColor3 ~= color then
		l.TextColor3 = color
	end
end
local function setImageColor(img: ImageLabel?, color: Color3)
	if img ~= nil and img.ImageColor3 ~= color then
		img.ImageColor3 = color
	end
end

-- A card fades as a whole (alpha 0..1) from its parts' authored transparencies. Those come from the CardTemplate as it
-- was when the row bound (at rest), never from a fresh clone: a screen fade (UiScreens.Transitions) drives every part
-- of the screen it recorded, the hidden CardTemplate too, so a card cloned mid-fade copies a faded look (2026-10-21 live
-- bug: the cards made at the HUD's first fade-in kept ImageTransparency 1). Hit, Cross and Ring fade by their own code.
type Fader = { Items: { { Inst: Instance, Prop: string, Base: number } } }
type Authored = { [string]: number } -- "path/below/card|Property" -> its transparency at rest
local FADE_SKIP = { Hit = true, Cross = true, Ring = true }

-- every fadeable property under a card (or the template), with its path below it
local function fadeables(root: Instance, visit: (node: Instance, key: string, prop: string, value: number) -> ())
	local function walk(node: Instance, path: string)
		if node ~= root and FADE_SKIP[node.Name] then
			return
		end
		if node:IsA("GuiObject") then
			visit(node, path .. "|BackgroundTransparency", "BackgroundTransparency", node.BackgroundTransparency)
		end
		if node:IsA("ImageLabel") or node:IsA("ImageButton") then
			visit(node, path .. "|ImageTransparency", "ImageTransparency", (node :: ImageLabel).ImageTransparency)
		elseif node:IsA("TextLabel") then
			visit(node, path .. "|TextTransparency", "TextTransparency", node.TextTransparency)
		elseif node:IsA("UIStroke") then
			visit(node, path .. "|Transparency", "Transparency", node.Transparency)
		end
		for _, c in node:GetChildren() do
			walk(c, path .. "/" .. c.Name)
		end
	end
	walk(root, "")
end

local function authoredOf(template: Instance): Authored
	local out: Authored = {}
	fadeables(template, function(_node: Instance, key: string, _prop: string, value: number)
		out[key] = value
	end)
	return out
end

local function fader(card: Instance, authored: Authored): Fader
	local items = {}
	fadeables(card, function(node: Instance, key: string, prop: string, value: number)
		local base = authored[key]
		if base == nil then
			base = value
		end
		if base < 1 then
			table.insert(items, { Inst = node, Prop = prop, Base = base })
		end
	end)
	return { Items = items }
end

-- Writes what differs from the live values every frame (no cached alpha): a screen fade writes the values it recorded
-- back when it ends, which would otherwise freeze a card at the look it had then.
local function fadeTo(f: Fader, alpha: number)
	local a = clamp(alpha, 0, 1)
	for _, item in f.Items do
		local want = 1 - (1 - item.Base) * a
		local inst = item.Inst :: any
		if math.abs(inst[item.Prop] - want) > 1e-3 then
			inst[item.Prop] = want
		end
	end
end

-- the design rect (screen design px) of a part under the Screen, from its authored Position / Size / AnchorPoint
type Rect = { X: number, Y: number, W: number, H: number }
local function rectOf(g: Instance, root: Instance, dw: number, dh: number): Rect
	if g == root or not g:IsA("GuiObject") or g.Parent == nil then
		return { X = 0, Y = 0, W = dw, H = dh }
	end
	local gui = g :: GuiObject
	local p = rectOf(gui.Parent :: Instance, root, dw, dh)
	local w = gui.Size.X.Scale * p.W + gui.Size.X.Offset
	local h = gui.Size.Y.Scale * p.H + gui.Size.Y.Offset
	return {
		X = p.X + gui.Position.X.Scale * p.W + gui.Position.X.Offset - gui.AnchorPoint.X * w,
		Y = p.Y + gui.Position.Y.Scale * p.H + gui.Position.Y.Offset - gui.AnchorPoint.Y * h,
		W = math.max(w, 1),
		H = math.max(h, 1),
	}
end

------------------------------------------------------------------------------------------------
-- Building what the template lacks
------------------------------------------------------------------------------------------------

local function buildTop10(dw: number, dh: number, authored: boolean): Frame
	local r = Roster.DefaultRect
	local top = make("Frame", {
		Name = "Top10",
		AnchorPoint = HALF,
		Position = UDim2.fromScale((r.X + r.W / 2) / dw, (r.Y + r.H / 2) / dh),
		Size = UDim2.fromScale(r.W / dw, r.H / dh),
		BackgroundTransparency = 1,
		ZIndex = 4, -- over the Points splats (3): the preview draws the row after them
	})
	-- like every section of the HUD: aspect-locked, so the row keeps its shape on any screen
	make("UIAspectRatioConstraint", { AspectRatio = r.W / r.H }, top)
	if not authored then
		mark(top)
	end
	return top
end

-- a designer text: Frame { Shadow (dark, a little lower), Text (with an edge) }
local function textPart(name: string, parent: Instance, align: Enum.TextXAlignment, edge: number, drop: number, z: number): Frame
	local holder = make("Frame", { Name = name, AnchorPoint = HALF, BackgroundTransparency = 1, ZIndex = z })
	for i, part in { "Shadow", "Text" } do
		local shadow = part == "Shadow"
		local label = make("TextLabel", {
			Name = part,
			AnchorPoint = HALF,
			Position = UDim2.fromScale(0.5, if shadow then 0.5 + drop else 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			FontFace = FONT,
			Text = "",
			TextScaled = true,
			TextXAlignment = align,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextColor3 = if shadow then SHADOW else WHITE,
			TextTransparency = if shadow then 0.35 else 0,
			ZIndex = i,
		})
		stroke(label, edge, if shadow then SHADOW else OUTLINE, if shadow then 0.35 else 0)
		label.Parent = holder
	end
	holder.Parent = parent
	return holder
end

-- (preview makeCard + the .rc rules) a card's parts at the drawn proportions: the splat and its gloss, the well
-- (headshot and hit flash), the respawn ring, the ✕, the kill count (bottom right) and the rank (top left)
local function buildSplat(card: Instance)
	local splat = make("ImageLabel", {
		Name = "Splat",
		AnchorPoint = HALF,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(Roster.ArtScale, Roster.ArtScale),
		BackgroundTransparency = 1,
		Image = Roster.Art.CardSplat,
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 1,
	})
	splat:SetAttribute("InkTint", true)
	splat.Parent = card
end
local function buildGloss(card: Instance)
	make("ImageLabel", {
		Name = "Gloss",
		AnchorPoint = HALF,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(Roster.ArtScale, Roster.ArtScale),
		BackgroundTransparency = 1,
		Image = Roster.Art.CardGloss,
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 2,
	}, card)
end
-- (2026-10-23) the round headshot straight on the splat (no dark well), its hit flash on it
local function buildAvatar(card: Instance)
	local avatar = make("ImageLabel", {
		Name = "Avatar",
		AnchorPoint = HALF,
		Position = UDim2.fromScale(ICON_X, ICON_Y),
		Size = UDim2.fromScale(ICON, ICON),
		BackgroundTransparency = 1,
		Image = "",
		ZIndex = 3,
	})
	round(avatar)
	avatar.Parent = card
end
local function buildHit(avatar: Instance)
	local hit = make("Frame", {
		Name = "Hit",
		AnchorPoint = HALF,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 1,
		ZIndex = 2,
	})
	round(hit)
	hit.Parent = avatar
end
local function buildGlyph(card: Instance)
	make("ImageLabel", {
		Name = "Glyph",
		AnchorPoint = HALF,
		Position = UDim2.fromScale(ICON_X, GLYPH_Y),
		Size = UDim2.fromScale(GLYPH, GLYPH),
		BackgroundTransparency = 1,
		Image = Roster.Art.Glyph,
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 3,
	}, card)
end
local function buildRing(card: Instance)
	local ring = make("Frame", {
		Name = "Ring",
		AnchorPoint = HALF,
		Position = UDim2.fromScale(ICON_X, ICON_Y),
		Size = UDim2.fromScale(ICON * 1.4, ICON * 1.4),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 4,
	})
	round(ring)
	stroke(ring, 3.4, WHITE)
	ring.Parent = card
end
local function buildCross(card: Instance)
	local cross = make("TextLabel", {
		Name = "Cross",
		AnchorPoint = HALF,
		Position = UDim2.fromScale(ICON_X, 0.33 + 0.51 * ICON),
		Size = UDim2.fromScale(ICON + 0.068, 0.9 * ICON),
		BackgroundTransparency = 1,
		FontFace = FONT,
		Text = "X", -- (Fredoka One has no ✕ glyph; its X is the live cards' cross)
		TextScaled = true,
		TextColor3 = WHITE,
		TextTransparency = 1,
		Visible = false,
		ZIndex = 5,
	})
	stroke(cross, 2.55, SHADOW, 1)
	cross.Parent = card
end

-- a card has every part the motion needs: the template's own, the rest built here (they stay Archivable: the cards are
-- clones), marked as runtime parts unless `authored` (a template's own). True = every part was built here.
local function completeCard(card: Instance, authored: boolean): boolean
	local all = true
	local function made(part: Instance?)
		if part ~= nil and not authored then
			part:SetAttribute(RUNTIME, true)
		end
	end
	local function need(name: string, build: (Instance) -> (), parent: Instance?)
		if card:FindFirstChild(name, true) ~= nil then
			all = false
		elseif parent ~= nil then
			build(parent)
			made(parent:FindFirstChild(name))
		end
	end
	need("Splat", buildSplat, card)
	need("Gloss", buildGloss, card)
	need("Avatar", buildAvatar, card)
	need("Hit", buildHit, card:FindFirstChild("Avatar", true))
	need("Glyph", buildGlyph, card)
	need("Ring", buildRing, card)
	need("Cross", buildCross, card)
	if card:FindFirstChild("Kills", true) == nil then
		made(textPart("Kills", card, Enum.TextXAlignment.Right, 2.2, 0.065, 6))
	else
		all = false
	end
	if card:FindFirstChild("Rank", true) == nil then
		made(textPart("Rank", card, Enum.TextXAlignment.Left, 1.9, 0.08, 7))
	else
		all = false
	end
	return all
end

local function buildTrophy(authored: boolean): ImageLabel
	local trophy = make("ImageLabel", {
		Name = "Trophy",
		AnchorPoint = HALF,
		BackgroundTransparency = 1,
		Image = Roster.Art.Trophy,
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 20,
	})
	if not authored then
		mark(trophy)
	end
	return trophy
end

-- (D7, the user 10-23) your mark: a soft gold glow under the row (ZIndex 1 in Top10, below every card, so it never
-- covers one): a faint disc a little wider than the card, its ring, and a blurred gold halo (a UIShadow, the HUD's glow
-- look; the Scaler keeps its blur and spread in proportion); it breathes with your card
local function buildYouGlow(authored: boolean): Frame
	local glow = make("Frame", {
		Name = "YouGlow",
		AnchorPoint = HALF,
		BackgroundColor3 = GOLD,
		BackgroundTransparency = 1 - Roster.GlowAlpha[2] * Roster.GlowDisc,
		BorderSizePixel = 0,
		ZIndex = 1,
	})
	round(glow)
	stroke(glow, 3, GOLD, 1 - Roster.GlowAlpha[2])
	pcall(function()
		local halo = Instance.new("UIShadow") :: any
		halo.Name = "Halo"
		halo.Color = GOLD
		halo.Transparency = 1 - Roster.GlowAlpha[2]
		halo.BlurRadius = UDim.new(0, 14)
		halo.Spread = UDim2.fromOffset(8, 8)
		halo:SetAttribute("BaseBlur", 14)
		halo:SetAttribute("BaseSpread", 8)
		halo.Parent = glow
	end)
	if not authored then
		mark(glow)
	end
	return glow
end

-- Rank and Kills between the 1st card's look and the others' (preview .rank / .score), in card scale for a card F
-- frame px wide: the rank's box size and centre, the kill count's box size and centre
local function labelBoxes(F: number): (Vector2, Vector2, Vector2, Vector2)
	local firstU = clamp((F - Roster.CardSize) / (Roster.FirstSize - Roster.CardSize), 0, 1)
	-- the rank: left 0.175 F, top 0.125 F, 25.5 px at 120; a wide box, the text from its left
	local rh = 25.5 / 120
	-- the kill count: right lerp(0.2, 0.162) F, top lerp(0.54, 0.574) F, lerp(31.3 px at 120, 38.7 px); the text from its right
	local fs = lerp(31.3 * F / 120, 38.7, firstU) / F
	local right = 1 - lerp(0.2, 0.162, firstU)
	local top = lerp(0.54, 0.574, firstU)
	return Vector2.new(0.8, rh), Vector2.new(0.175 + 0.4, 0.125 + rh / 2), Vector2.new(0.8, fs), Vector2.new(right - 0.4, top + fs / 2)
end

-- the HUD's design size (the ScreenGui's DesignWidth / DesignHeight, else 1920 x 1080)
local function designSize(root: Instance): (number, number)
	local gui = root:FindFirstAncestorWhichIsA("ScreenGui")
	local dw = tonumber(if gui ~= nil then gui:GetAttribute("DesignWidth") else nil) or 1920
	local dh = tonumber(if gui ~= nil then gui:GetAttribute("DesignHeight") else nil) or 1080
	return dw, dh
end

-- (2026-10-21, the lead's template) Top10 as authored template parts (Archivable, no runtime mark, so the user can edit
-- them in Studio), made by the runtime's own builders and posed where the row draws them: the hidden CardTemplate as a
-- 2nd of 10, the Trophy on the 1st card's spot, YouGlow under the 10th. Returns the new Top10 (nil: the Screen has one).
function Roster.bake(root: Instance): Frame?
	if root:FindFirstChild("Top10") ~= nil then
		return nil
	end
	local dw, dh = designSize(root)
	local r = Roster.DefaultRect
	local function place(g: GuiObject, fx: number, fy: number, w: number, h: number)
		local sx, sy = Roster.toScreen(fx, fy)
		g.Position = UDim2.fromScale((sx - r.X) / r.W, (sy - r.Y) / r.H)
		g.Size = UDim2.fromScale(w * Roster.Scale / r.W, h * Roster.Scale / r.H)
	end
	local top = buildTop10(dw, dh, true)
	local card = make("Frame", { Name = "CardTemplate", AnchorPoint = HALF, BackgroundTransparency = 1, Visible = false, ZIndex = 2 })
	completeCard(card, true)
	place(card, Roster.slotX(2, Roster.Slots), Roster.CardY, Roster.CardSize, Roster.CardSize)
	local rankSize, rankHome, killsSize, killsHome = labelBoxes(Roster.CardSize)
	local rank = card:FindFirstChild("Rank") :: GuiObject
	rank.Position, rank.Size = UDim2.fromScale(rankHome.X, rankHome.Y), UDim2.fromScale(rankSize.X, rankSize.Y)
	local kills = card:FindFirstChild("Kills") :: GuiObject
	kills.Position, kills.Size = UDim2.fromScale(killsHome.X, killsHome.Y), UDim2.fromScale(killsSize.X, killsSize.Y)
	setText(rank, "2nd") -- (samples for editing; the row writes its own)
	setText(kills, "17")
	card.Parent = top
	local trophy = buildTrophy(true)
	place(trophy, Roster.slotX(1, Roster.Slots) - 32.5, Roster.CardY - 32, Roster.TrophySize.X, Roster.TrophySize.Y)
	trophy.Parent = top
	local glow = buildYouGlow(true)
	local glowSize = Roster.CardSize * Roster.GlowSize
	place(glow, Roster.slotX(Roster.Slots, Roster.Slots), Roster.CardY, glowSize, glowSize)
	glow.Visible = false -- (2026-10-29) shown only with YouHighlight
	glow.Parent = top
	top:SetAttribute(YOU_HIGHLIGHT, false)
	top:SetAttribute(YOU_ON_LAST, false)
	top.Parent = root
	return top
end

------------------------------------------------------------------------------------------------
-- Records
------------------------------------------------------------------------------------------------

type Card = {
	Id: number,
	Frame: GuiObject,
	Pose: UIScale?,
	Fade: Fader,
	Inks: { ImageLabel },
	Glosses: { ImageLabel },
	Avatar: ImageLabel?,
	Glyph: ImageLabel?, -- the person icon when there's no headshot
	Hit: GuiObject?,
	Cross: TextLabel?,
	CrossPose: UIScale?,
	Ring: GuiObject?,
	RingStroke: UIStroke?,
	RingPose: UIScale?,
	Rank: GuiObject?,
	RankPose: UIScale?,
	Kills: GuiObject?,
	KillsPose: UIScale?,
	LayoutAll: boolean, -- built here: every part at the drawn proportions (else only Rank and Kills)
	RankHome: Vector2?, -- the labels' centres in the card (scale), set by layoutCard
	KillsHome: Vector2?,
	Slot: number, -- 1..N, 0 = leaving
	PrevSlot: number,
	SlotAt: number?,
	X: number, -- the spring (frame px)
	V: number,
	Target: number,
	Size: number, -- the card's width (frame px), easing to 136 on 1st, 118 on the others
	SizeTarget: number,
	LaidOut: number,
	Hop: number, -- frame px up (R3)
	RankText: string,
	PrevRank: string,
	RankAt: number,
	ShownAt: number?,
	HideAt: number?,
	Place: number,
	Local: boolean,
	TeamId: number,
	Alive: boolean?, -- what the card shows (an elimination event greys it before the record follows)
	StoreAlive: boolean?,
	DeadAt: number,
	BackAt: number,
	KillAt: number,
	KillsSeen: number?,
	Pending: number, -- splats the events already showed that the record's Kills hasn't caught up with
	PendingAt: number,
	Unmatched: number, -- splats the record's Kills showed before their event came
	UnmatchedAt: number,
	HitAt: number,
	LastHp: number?,
	Avatar0: number,
	Ink: Color3,
	Grey: number,
	Shown: number, -- the pose scale now (Inspect)
	AlphaNow: number, -- its fade now (the entrance, a dry-away)
	Z: number,
	Warned: boolean,
}

type Fields = {
	_ctx: any,
	_root: Instance,
	_store: any,
	_goo: any,
	_lib: any,
	_motion: any?,
	_dw: number,
	_dh: number,
	_top10: GuiObject,
	_rect: Rect,
	_template: GuiObject,
	_templateBuilt: boolean,
	_authored: Authored?, -- the CardTemplate's transparencies at rest (nil until a Step with no fade running)
	_gui: LayerCollector?,
	_transitions: any?, -- UiScreens.Transitions: while the screen's own fade runs, the cards leave it their transparencies
	_fading: boolean,
	_trophy: GuiObject,
	_trophyPose: UIScale?,
	_glow: GuiObject, -- YouGlow
	_reduced: () -> boolean,
	_breath: number, -- your card's breathe this frame, 0..1 (-1: reduced motion, no breathe)
	_fxLayer: Frame,
	_fx: any,
	_built: { [string]: boolean },
	_cards: { [number]: Card },
	_fresh: boolean, -- the next fill places the cards at once (no slides, flips or pops)
	_introAt: number?, -- the row's own entrance clock when there is no HudMotion
	_firstId: number?,
	_firstAt: number,
	_trophyFrom: Vector2?,
	_trophyAt: number,
	_trophySparked: boolean,
	_slots: number,
	_n: number,
	_view: any?,
	_viewKey: string,
	_viewVersion: number?, -- (2026-11-12, audit client_ui_hud#1) the view's key, part by part (no string built every frame)
	_viewSlots: number?,
	_viewLocal: number?,
	_viewOnLast: boolean?,
	_now: number,
	_sprays: number,
	_sparkles: number,
	_hidden: boolean,
	_glowAlpha: number,
	_highlight: boolean, -- (2026-10-29) Top10.YouHighlight: your glow and yellow rank
	_onLast: boolean, -- Top10.YouOnLast: below 10th, the 10th card is you
	-- (2026-11-18, FinalV5 piece E) the Duel round end hosted here, and the row's share while its words show (D17)
	_roundEnd: any?,
	_roundEndErrors: number,
	_topFade: number,
	_trophyBase: number?, -- the trophy picture's transparency at rest (nil until a Step with no screen fade)
}

export type Roster = typeof(setmetatable({} :: Fields, Roster))

------------------------------------------------------------------------------------------------
-- Binding
------------------------------------------------------------------------------------------------

local function bindCard(self: Roster, id: number): Card
	local frame = (self._template :: Instance):Clone() :: GuiObject
	frame.Name = "Card_" .. tostring(id)
	frame.Visible = false
	mark(frame)
	frame:SetAttribute("CombatantId", id)
	-- square on any screen (Top10 is aspect-locked; a guard for a template that isn't)
	if frame:FindFirstChildOfClass("UIAspectRatioConstraint") == nil then
		make("UIAspectRatioConstraint", { AspectRatio = 1 }, frame)
	end
	local inks: { ImageLabel } = {}
	local glosses: { ImageLabel } = {}
	for _, d in frame:GetDescendants() do
		if d:IsA("ImageLabel") then
			if d:GetAttribute("InkTint") == true then
				table.insert(inks, d)
			elseif d.Name == "Gloss" then
				table.insert(glosses, d)
			end
		end
	end
	local splat = frame:FindFirstChild("Splat", true)
	if #inks == 0 and splat ~= nil and splat:IsA("ImageLabel") then
		table.insert(inks, splat)
	end
	local cross = find(frame, "Cross")
	local ring = find(frame, "Ring")
	local rank = find(frame, "Rank") :: GuiObject?
	local kills = find(frame, "Kills") :: GuiObject?
	local avatar = find(frame, "Avatar")
	local glyph = find(frame, "Glyph")
	local hit = find(frame, "Hit")
	local card: Card = {
		Id = id,
		Frame = frame,
		Pose = poseOf(frame, POSE),
		Fade = fader(frame, self._authored or {}),
		Inks = inks,
		Glosses = glosses,
		Avatar = if avatar ~= nil and avatar:IsA("ImageLabel") then avatar else nil,
		Glyph = if glyph ~= nil and glyph:IsA("ImageLabel") then glyph else nil,
		Hit = if hit ~= nil and hit:IsA("GuiObject") then hit else nil,
		Cross = if cross ~= nil and cross:IsA("TextLabel") then cross else nil,
		CrossPose = poseOf(cross, POSE),
		Ring = if ring ~= nil and ring:IsA("GuiObject") then ring else nil,
		RingStroke = if ring ~= nil then ring:FindFirstChildOfClass("UIStroke") else nil,
		RingPose = poseOf(ring, POSE),
		Rank = rank,
		RankPose = poseOf(rank, POSE),
		Kills = kills,
		KillsPose = poseOf(kills, POSE),
		LayoutAll = self._templateBuilt,
		RankHome = nil,
		KillsHome = nil,
		Slot = 0,
		PrevSlot = 0,
		SlotAt = nil,
		X = Roster.slotX(1, 1),
		V = 0,
		Target = Roster.slotX(1, 1),
		Size = Roster.CardSize,
		SizeTarget = Roster.CardSize,
		LaidOut = -1,
		Hop = 0,
		RankText = "",
		PrevRank = "",
		RankAt = -math.huge,
		ShownAt = nil,
		HideAt = nil,
		Place = 0,
		Local = false,
		TeamId = 0,
		Alive = nil,
		StoreAlive = nil,
		DeadAt = -math.huge,
		BackAt = -math.huge,
		KillAt = -math.huge,
		KillsSeen = nil,
		Pending = 0,
		PendingAt = -math.huge,
		Unmatched = 0,
		UnmatchedAt = -math.huge,
		HitAt = -math.huge,
		LastHp = nil,
		Avatar0 = -1,
		Ink = WHITE,
		Grey = 0,
		Shown = 0,
		AlphaNow = 0,
		Z = 0,
		Warned = false,
	}
	if card.Cross ~= nil then
		(card.Cross :: TextLabel).Visible = false
	end
	if card.Ring ~= nil then
		(card.Ring :: GuiObject).Visible = false
	end
	frame.Parent = self._top10
	return card
end

function Roster.new(ctx: any): Roster?
	local root: Instance? = if ctx ~= nil then (ctx.Root or ctx.Screen) else nil
	local store = if ctx ~= nil then (ctx.Store or ctx.store) else nil
	if root == nil or store == nil then
		return nil
	end
	local lib = ctx.Lib or {}
	local goo = ctx.Goo
	if goo == nil then
		local module = script.Parent:FindFirstChild("Goo")
		goo = if module ~= nil and module:IsA("ModuleScript") then require(module) :: any else nil
	end
	if goo == nil or lib.KillBarModel == nil then
		return nil
	end
	local dw, dh = designSize(root)
	local built: { [string]: boolean } = {}
	-- Top10 and its parts: the template's, else built here
	local top = root:FindFirstChild("Top10")
	if top == nil or not top:IsA("GuiObject") then
		top = buildTop10(dw, dh, false)
		top.Parent = root
		built.Top10 = true
	end
	local top10 = top :: GuiObject
	local template = top10:FindFirstChild("CardTemplate")
	-- an import's numbered cards (Card1, Card2 ...) are art, not players: hidden; Card1 serves when there's no CardTemplate
	for _, c in top10:GetChildren() do
		if c:IsA("GuiObject") and string.match(c.Name, "^Card%d+$") then
			c.Visible = false
		end
	end
	if template == nil then
		template = top10:FindFirstChild("Card1")
	end
	if template == nil or not template:IsA("GuiObject") then
		local card = make("Frame", { Name = "CardTemplate", AnchorPoint = HALF, BackgroundTransparency = 1, ZIndex = 2 })
		card:SetAttribute(RUNTIME, true) -- (kept Archivable: the cards are its clones)
		card.Parent = top10
		template = card
		built.CardTemplate = true
	end
	local cardTemplate = template :: GuiObject
	cardTemplate.Visible = false
	-- (2026-11-18, FinalV5 D29) the labels built here take the template card's own font (FredokaOne without one)
	FONT = FONT_DEFAULT
	for _, node in cardTemplate:GetDescendants() do
		if node:IsA("TextLabel") then
			local face = (node :: TextLabel).FontFace
			if face.Family ~= FONT_DEFAULT.Family then
				FONT = face
			end
			break
		end
	end
	-- what the template's card lacks is built at the drawn proportions (all of it on a card built here)
	local templateBuilt = completeCard(cardTemplate, false)
	-- the screen's show / hide fades (UiScreens.Transitions), so the cards can leave a running one their transparencies
	local gui = root:FindFirstAncestorWhichIsA("LayerCollector")
	local transitions: any = nil
	local controllers = script:FindFirstAncestor("Controllers")
	local uiScreens = if controllers ~= nil then controllers:FindFirstChild("UiScreens") else nil
	local transitionsModule = if uiScreens ~= nil then uiScreens:FindFirstChild("Transitions") else nil
	if transitionsModule ~= nil and transitionsModule:IsA("ModuleScript") then
		local ok, value = pcall(require, transitionsModule)
		if ok and type(value) == "table" and type((value :: any).IsRunning) == "function" then
			transitions = value
		end
	end
	-- the CardTemplate's look at rest (the row binds with the screen, before its fades; mid-fade, the first Step after it)
	local fadingNow = false
	if transitions ~= nil and gui ~= nil then
		local ok, value = pcall(transitions.IsRunning, gui)
		fadingNow = ok and value == true
	end
	local authored: Authored? = if fadingNow then nil else authoredOf(cardTemplate)
	local trophy = top10:FindFirstChild("Trophy")
	if trophy == nil or not trophy:IsA("GuiObject") then
		trophy = buildTrophy(false)
		trophy.Parent = top10
		built.Trophy = true
	end
	local glow = top10:FindFirstChild("YouGlow")
	if glow == nil or not glow:IsA("GuiObject") then
		glow = buildYouGlow(false)
		glow.Parent = top10
		built.YouGlow = true
	end
	-- an older template's ▼ (2026-10-21..23) stays hidden
	local oldMark = top10:FindFirstChild("YouMark")
	if oldMark ~= nil and oldMark:IsA("GuiObject") then
		oldMark.Visible = false
	end
	-- reduced motion (your glow holds still): the context's, else the UI kit's switch (ignored game-wide unless honoured)
	local reduced: () -> boolean = if type(ctx.Reduced) == "function"
		then ctx.Reduced
		else function(): boolean
			local ui = lib.Ui
			local fx = if ui ~= nil then ui.Fx else nil
			if fx == nil or type(fx.IsReducedMotion) ~= "function" then
				return false
			end
			local ok, value = pcall(fx.IsReducedMotion)
			return ok and value == true
		end
	-- the sprays and sparkles: a layer over the cards in Top10's design px
	local fxLayer = make("Frame", {
		Name = "RosterFx",
		AnchorPoint = HALF,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 30,
	})
	mark(fxLayer)
	fxLayer.Parent = top10
	local rect = rectOf(top10, root, dw, dh)
	local self = setmetatable({
		_ctx = ctx,
		_root = root,
		_store = store,
		_goo = goo,
		_lib = lib,
		_motion = ctx.Motion,
		_dw = dw,
		_dh = dh,
		_top10 = top10,
		_rect = rect,
		_template = cardTemplate,
		_templateBuilt = templateBuilt,
		_authored = authored,
		_gui = gui,
		_transitions = transitions,
		_fading = false,
		_trophy = trophy :: GuiObject,
		_trophyPose = poseOf(trophy, POSE),
		_glow = glow :: GuiObject,
		_reduced = reduced,
		_breath = 0,
		_fxLayer = fxLayer,
		_fx = goo.newFx(fxLayer, rect.W, rect.H),
		_built = built,
		_cards = {},
		_fresh = true,
		_introAt = nil,
		_firstId = nil,
		_firstAt = -math.huge,
		_trophyFrom = nil,
		_trophyAt = -math.huge,
		_trophySparked = true,
		_slots = Roster.Slots,
		_n = 0,
		_view = nil,
		_viewKey = "",
		_viewVersion = nil,
		_viewSlots = nil,
		_viewLocal = nil,
		_viewOnLast = nil,
		_now = 0,
		_sprays = 0,
		_sparkles = 0,
		_hidden = false,
		_glowAlpha = 0,
		_highlight = false,
		_onLast = false,
		_roundEnd = nil,
		_roundEndErrors = 0,
		_topFade = 1,
		_trophyBase = if not fadingNow and trophy:IsA("ImageLabel") then (trophy :: ImageLabel).ImageTransparency else nil,
	} :: Fields, Roster)
	;(trophy :: GuiObject).Visible = false
	;(glow :: GuiObject).Visible = false
	-- the trophy over every card (the cards take ZIndex 3-12 by place), your glow under them all
	;(trophy :: GuiObject).ZIndex = 20
	;(glow :: GuiObject).ZIndex = 1
	-- (2026-11-18, FinalV5 piece E) the Duel round end, on a template with Screen.RoundEnd (nil on any other)
	if RoundEndModule ~= nil then
		local ok, built = pcall(RoundEndModule.new, { Root = root, Gui = gui, Store = store })
		if ok then
			self._roundEnd = built
		else
			warn("[GameplayHUDNew.Final.Roster] RoundEnd.new: " .. tostring(built))
		end
	end
	return self
end

-- (2026-11-18, FinalV5 piece E) A call into the hosted RoundEnd (nil without one); one that keeps failing is dropped
-- after 5 errors (the row goes on without it).
local function roundEndCall(self: Roster, method: string, ...: any): any
	local roundEnd = self._roundEnd
	if roundEnd == nil then
		return nil
	end
	local fn = (roundEnd :: any)[method]
	if type(fn) ~= "function" then
		return nil
	end
	local ok, result = pcall(fn, roundEnd, ...)
	if ok then
		return result
	end
	self._roundEndErrors += 1
	warn(string.format("[GameplayHUDNew.Final.Roster] RoundEnd:%s failed (%d): %s", method, self._roundEndErrors, tostring(result)))
	if self._roundEndErrors >= 5 then
		self._roundEnd = nil
		pcall(function()
			(roundEnd :: any):Destroy()
		end)
	end
	return nil
end

------------------------------------------------------------------------------------------------
-- Steps
------------------------------------------------------------------------------------------------

-- seconds since the HUD's intro cue (HudMotion "Timer"), less the row's lead (R1); huge = at rest
local function introClock(self: Roster, now: number): number
	local motion = self._motion
	if motion ~= nil and type(motion.Since) == "function" then
		local ok, value = pcall(motion.Since, motion, "Timer", now)
		return if ok and type(value) == "number" then value - Roster.IntroLead else math.huge
	end
	-- no HudMotion: the row's own entrance from its first fill
	return if self._introAt ~= nil then now - (self._introAt :: number) else math.huge
end

local function toLocal(self: Roster, sx: number, sy: number): (number, number)
	local r = self._rect
	return sx - r.X, sy - r.Y
end

-- (R2, preview sprayCard) 4 droplets in the card's ink from just above its centre
local function spray(self: Roster, card: Card, now: number)
	if not self._goo.enabled(self._root) or card.Slot == 0 then
		return
	end
	local x, y = toLocal(self, Roster.toScreen(card.X, Roster.CardY - 6))
	self._fx:Spray(x, y, 4, card.Ink, { dist = { 0.8, 1.3 }, size = { 6, 10 }, radius = 46 * Roster.Scale, gravity = 600 }, now)
	self._sprays += 1
end

-- (R2) a splat the card's player made: the punch, the count's pop, the spray
local function noteKill(self: Roster, card: Card, now: number)
	card.KillAt = now
	spray(self, card, now)
end

-- (preview ranking + relayout) who holds which slot; slides, flips, pop-ins, dry-aways and the trophy's jump
local function relayout(self: Roster, view: any, now: number, it: number)
	local slots = view.Slots :: { any }
	local n = #slots
	local instant = self._fresh
	local seen: { [number]: boolean } = {}
	for k, slot in slots do
		local id = slot.Entry.Id :: number
		seen[id] = true
		local card = self._cards[id]
		if card == nil then
			card = bindCard(self, id)
			self._cards[id] = card
		end
		local c = card :: Card
		if c.Slot ~= k then
			if c.Slot == 0 then
				-- (R8) appearing: at its place at once; it pops in unless the entrance still brings it in
				c.HideAt = nil
				c.X, c.V = Roster.slotX(k, n), 0
				c.Size = if k == 1 then Roster.FirstSize else Roster.CardSize
				c.ShownAt = if instant or it - (k - 1) * 0.05 < 0.28 then nil else now
				c.PrevSlot = 0
			else
				c.PrevSlot = c.Slot
			end
			c.Slot = k
			c.SlotAt = now
		end
		c.Target = Roster.slotX(k, n)
		c.SizeTarget = if k == 1 then Roster.FirstSize else Roster.CardSize
		local text = Roster.rankText(k, slot.Rank)
		if text ~= c.RankText then
			c.PrevRank = c.RankText
			c.RankText = text
			c.RankAt = now
		end
		c.Place = slot.Rank
		c.Local = slot.IsLocal == true
		c.TeamId = slot.Entry.TeamId
		if instant then
			c.X, c.V = c.Target, 0
			c.Size = c.SizeTarget
			c.RankAt = -math.huge
			c.SlotAt = nil
			c.ShownAt = nil
		end
	end
	for id, card in self._cards do
		if not seen[id] and card.Slot > 0 then
			-- (R8) leaving: it dries away where it is
			card.PrevSlot = card.Slot
			card.Slot = 0
			card.SlotAt = now
			card.HideAt = now
		end
	end
	-- (R4) a new 1st: the trophy jumps over from the old leader's card
	local first = slots[1]
	local firstId: number? = if first ~= nil then first.Entry.Id else nil
	if firstId ~= self._firstId then
		local was = self._firstId
		self._firstId = firstId
		if was ~= nil and firstId ~= nil and not instant then
			local old = self._cards[was :: number]
			local fromX = if old ~= nil then old.X else Roster.slotX(1, n)
			self._trophyFrom = Vector2.new(fromX - 32.5, Roster.CardY - 32)
			self._trophyAt = now
			self._trophySparked = false
			self._firstAt = now
		end
	end
	if n > 0 then
		self._fresh = false
	end
	self._n = n
end

local function layoutCard(card: Card, F: number)
	local rankSize, rankHome, killsSize, killsHome = labelBoxes(F)
	if card.Rank ~= nil then
		setSize(card.Rank, rankSize.X, rankSize.Y)
		card.RankHome = rankHome
	end
	if card.Kills ~= nil then
		setSize(card.Kills, killsSize.X, killsSize.Y)
		card.KillsHome = killsHome
	end
	if card.LayoutAll and card.Cross ~= nil then
		-- the ✕ is the well's width + 8 px, 0.9 of it tall
		setSize(card.Cross, ICON + 8 / F, 0.9 * ICON)
	end
	card.LaidOut = F
end

-- a label's pop about a point of its text (CSS transform-origin): fx of the text's width, 0.6 of its height
local function placeLabel(node: GuiObject?, pose: UIScale?, home: Vector2?, s: number, fx: number)
	if node == nil then
		return
	end
	if home == nil then
		setScale(pose, s)
		return
	end
	local hx, hy = (home :: Vector2).X, (home :: Vector2).Y
	local label = mainLabel(node)
	local w, h = node.Size.X.Scale, node.Size.Y.Scale
	-- the text's span in the box (about 0.56 em a character in Fredoka One)
	local tw = math.min(w, 0.56 * h * #(if label ~= nil then label.Text else ""))
	local align = if label ~= nil then label.TextXAlignment else Enum.TextXAlignment.Center
	local left = if align == Enum.TextXAlignment.Left
		then hx - w / 2
		elseif align == Enum.TextXAlignment.Right then hx + w / 2 - tw
		else hx - tw / 2
	local ox, oy = left + fx * tw, hy - h / 2 + 0.6 * h
	setPos(node, ox + s * (hx - ox), oy + s * (hy - oy))
	setScale(pose, s)
end

local function stepCard(self: Roster, card: Card, now: number, dt: number, it: number, localTeam: number): boolean
	local goo = self._goo
	local frame = card.Frame
	local ht = if card.HideAt ~= nil then now - (card.HideAt :: number) else -1
	if card.Slot == 0 and ht > 0.4 then
		return false
	end
	local entry = self._store:Get(card.Id)
	if entry ~= nil then
		card.Ink = goo.teamInk(self._store, entry.TeamId, localTeam)
		-- (R6 / R7) splatted and back, from the record (an elimination event may have greyed the card first)
		local storeAlive = entry.Alive == true
		if card.StoreAlive == nil then
			card.StoreAlive = storeAlive
			if card.Alive == nil then
				card.Alive = storeAlive
			end
		elseif storeAlive ~= card.StoreAlive then
			card.StoreAlive = storeAlive
			if storeAlive and card.Alive == false then
				card.Alive = true
				card.BackAt = now
			elseif not storeAlive and card.Alive ~= false then
				card.Alive = false
				card.DeadAt = now
			end
		elseif storeAlive and card.Alive == false and now - card.DeadAt > EVENT_GRACE then
			-- an elimination event the record never followed
			card.Alive = true
			card.BackAt = now
		end
		-- (R2) a splat: the record's Kills (the events showed theirs already)
		local kills = entry.Kills
		if card.KillsSeen == nil then
			card.KillsSeen = kills
		elseif kills ~= card.KillsSeen then
			local gained = kills - (card.KillsSeen :: number)
			card.KillsSeen = kills
			if now - card.PendingAt > EVENT_GRACE then
				card.Pending = 0
			end
			if now - card.UnmatchedAt > EVENT_GRACE then
				card.Unmatched = 0
			end
			if gained > 0 then
				local covered = math.min(gained, card.Pending)
				card.Pending -= covered
				if gained > covered then
					-- before its event (or with none): the event that follows won't show it again
					card.Unmatched += gained - covered
					card.UnmatchedAt = now
					noteKill(self, card, now)
				end
			else
				card.Pending = 0
				card.Unmatched = 0
			end
		end
		-- the well flashes when its player loses HP
		if Roster.HitFlash and card.LastHp ~= nil and entry.HP < (card.LastHp :: number) and card.Alive ~= false then
			card.HitAt = now
		end
		card.LastHp = entry.HP
	end
	-- (R3) the slide and the size
	card.X, card.V = Roster.spring(card.X, card.V, card.Target, 170, 26, dt)
	card.Size += (card.SizeTarget - card.Size) * (1 - math.exp(-dt / (0.25 / 3)))
	if math.abs(card.SizeTarget - card.Size) < 1e-3 then
		card.Size = card.SizeTarget
	end
	local F = card.Size
	if math.abs(F - card.LaidOut) > 1e-3 then
		layoutCard(card, F)
	end
	local k = if card.Slot > 0 then card.Slot else card.PrevSlot
	-- (R1) the entrance from 1st outward, (R8) a new card's pop, a leaving card's dry-away
	local ci = it - (k - 1) * 0.05
	local s = goo.pop(ci, 0.28, 0, 1.18)
	if card.ShownAt ~= nil then
		s *= goo.pop(now - (card.ShownAt :: number), 0.3, 0, 1.18)
	end
	local alpha = if ci > 0 then 1 else 0
	if ht >= 0 then
		local ds, da = goo.dry(ht, 1.8)
		s *= ds
		alpha *= da
	end
	alpha *= self._topFade -- (2026-11-18, FinalV5 D17) out while the round-end words show
	-- (R2) the killer's punch
	s *= goo.bump(now - card.KillAt, 0.3, 1.12)
	-- (D7) yours breathes (not with reduced motion)
	if card.Local and card.Slot > 0 and self._breath >= 0 then
		s *= 1 + Roster.Breathe * self._breath
	end
	-- (R6 / R7) grey, shrink, droop; back: colour, pop
	local dead = card.Alive == false
	local dt2, bt = now - card.DeadAt, now - card.BackAt
	local back = bt < math.huge
	local deadU = if dead then outCubic(u01(dt2 - 0.12, 0.2)) elseif back then 1 - outCubic(u01(bt, 0.25)) else 0
	s *= lerp(1, 0.86, deadU)
	if not dead and back then
		s *= goo.pop(bt, 0.35, 1, 1.16)
	end
	local mine = card.TeamId == localTeam
	local droop = (if mine then -7 else 7) * deadU
	-- (R3) a card moving up hops
	local hop = 0
	if card.SlotAt ~= nil and card.Slot > 0 and card.PrevSlot > card.Slot then
		hop = math.sin(math.pi * u01(now - (card.SlotAt :: number), 0.35)) * 7
	end
	card.Hop = hop
	-- place it (frame px -> screen design px -> Top10 scale)
	local r = self._rect
	local sx, sy = Roster.toScreen(card.X, Roster.CardY - hop)
	local size = F * Roster.Scale
	setPos(frame, (sx - r.X) / r.W, (sy - r.Y) / r.H)
	setSize(frame, size / r.W, size / r.H)
	setRot(frame, droop)
	setScale(card.Pose, s)
	card.Shown = s
	card.AlphaNow = alpha
	local on = alpha > 0.001 and s > 0.002
	setVisible(frame, on)
	-- the higher place on top (a climber slides over the cards it passes)
	local z = 2 + Roster.Slots + 1 - k
	if card.Z ~= z then
		card.Z = z
		frame.ZIndex = z
	end
	if not self._fading then
		fadeTo(card.Fade, alpha)
	end
	-- colours: the team ink, filtered while splatted
	card.Grey = deadU
	local ink = Roster.filter(card.Ink, deadU)
	for _, part in card.Inks do
		setImageColor(part, ink)
	end
	local gloss = Roster.filter(WHITE, deadU)
	for _, part in card.Glosses do
		setImageColor(part, gloss)
	end
	if entry ~= nil and card.Avatar ~= nil then
		local photo = card.Avatar :: ImageLabel
		local avatar = if (entry.AvatarUserId or 0) > 0 then entry.AvatarUserId elseif (entry.UserId or 0) > 0 then entry.UserId else 0
		if avatar ~= card.Avatar0 then
			card.Avatar0 = avatar
			local ui = self._lib.Ui
			photo.Image = if avatar <= 0
				then ""
				elseif ui ~= nil and type(ui.headshot) == "function" then ui.headshot(avatar)
				else string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", math.floor(avatar))
		end
		setImageColor(photo, Roster.filter(WHITE:Lerp(AVATAR_DEAD, deadU), deadU))
	end
	-- no headshot: the person icon, tinted a little toward the ink
	local glyph = card.Glyph
	if glyph ~= nil then
		local none = card.Avatar0 <= 0
		setVisible(glyph, none)
		if none then
			setImageColor(glyph, Roster.filter(WHITE:Lerp(card.Ink, 0.3), deadU))
		end
	end
	-- the hit flash (on the icon)
	if card.Hit ~= nil then
		local flash = if now - card.HitAt < 0.12 then 0.2 else 1
		local t = 1 - (1 - flash) * alpha
		if math.abs((card.Hit :: GuiObject).BackgroundTransparency - t) > 1e-3 then
			(card.Hit :: GuiObject).BackgroundTransparency = t
		end
	end
	-- the ✕ stamps over the icon (1.7 -> 1) and fades with the grey
	local cross = card.Cross
	if cross ~= nil then
		local xa = deadU * alpha
		cross.Visible = xa > 0.001
		if cross.Visible then
			cross.TextTransparency = 1 - xa
			local edge = cross:FindFirstChildOfClass("UIStroke")
			if edge ~= nil then
				edge.Transparency = 1 - xa
			end
			local cs = if dead and dt2 - 0.12 < 0.2 then lerp(1.7, 1, outCubic(u01(dt2 - 0.12, 0.2))) else 1
			setScale(card.CrossPose, cs)
			local textColor = Roster.filter(WHITE, deadU)
			if cross.TextColor3 ~= textColor then
				cross.TextColor3 = textColor
			end
		end
	end
	-- (R7) the ink ring out of the well
	local ring = card.Ring
	if ring ~= nil then
		local ru = u01(bt, 0.4)
		local ringOn = back and not dead and ru < 1 and alpha > 0.001
		setVisible(ring, ringOn)
		if ringOn then
			setScale(card.RingPose, lerp(0.8, 1.45, outCubic(ru)))
			if card.RingStroke ~= nil then
				local edge = card.RingStroke :: UIStroke
				edge.Transparency = 1 - 0.9 * (1 - ru) * alpha
				local light = card.Ink:Lerp(WHITE, 0.5)
				if edge.Color ~= light then
					edge.Color = light
				end
			end
		end
	end
	-- the kill count in the team ink; it pops on a splat
	if entry ~= nil then
		setText(card.Kills, tostring(math.floor(entry.Kills)))
	end
	setTextColor(card.Kills, ink)
	placeLabel(card.Kills, card.KillsPose, card.KillsHome, goo.bump(now - card.KillAt, 0.32, 1.35), 0.7)
	-- the rank: none on 1st (the trophy), "2nd" ... "10th" / your place; white (yours yellow with YouHighlight); it
	-- flips to a new place
	local rt = now - card.RankAt
	local text = if card.Slot == 1 then "" else card.RankText
	if rt > 0 and rt < 0.1 and card.PrevRank ~= "" and card.PrevRank ~= "1st" then
		text = card.PrevRank
	end
	setText(card.Rank, text)
	setTextColor(card.Rank, Roster.filter(if card.Local and self._highlight then GOLD else WHITE, deadU))
	local flip = if rt > 0 and rt < 0.2 then math.abs(math.cos(math.pi * rt / 0.2)) else 1
	-- (Roblox text scales on both axes: the flip squashes the label whole)
	placeLabel(card.Rank, card.RankPose, card.RankHome, goo.pop(ci - 0.08, 0.25, 0, 1.25) * math.max(flip, 0.02), 0.3)
	local rankNode = card.Rank
	if rankNode ~= nil then
		setVisible(rankNode, ci - 0.08 > 0 and text ~= "")
	end
	return true
end

-- (R4, preview renderRoster) the trophy rides the 1st card; on a new 1st it jumps over in an arc and lands with a bump
-- and two sparkles. (R1) It drops onto the 1st card 0.3 s into the entrance.
local function stepTrophy(self: Roster, now: number, it: number)
	local goo = self._goo
	local trophy = self._trophy
	local first: Card? = nil
	for _, card in self._cards do
		if card.Slot == 1 then
			first = card
			break
		end
	end
	if first == nil then
		setVisible(trophy, false)
		return
	end
	local toX, toY = (first :: Card).X - 32.5, Roster.CardY - 32
	local x, y, rot = toX, toY, 0
	local s = goo.pop(it - 0.3, 0.3, 0, 1.25)
	local jt = now - self._trophyAt
	local from = self._trophyFrom
	if from ~= nil and jt >= 0 and jt < 0.45 then
		local u = jt / 0.45
		local e = inOutSine(u)
		x = lerp(from.X, toX, e)
		y = lerp(from.Y, toY, e) - 42 * math.sin(math.pi * u)
		rot = 360 * e
	end
	if from ~= nil and jt >= 0.45 then
		if not self._trophySparked then
			self._trophySparked = true
			if goo.enabled(self._root) then
				local ax, ay = toLocal(self, Roster.toScreen(toX + 20, toY - 2))
				local bx, by = toLocal(self, Roster.toScreen(toX - 6, toY + 18))
				self._fx:Sparkle(ax, ay, { size = 14 }, now)
				self._fx:Sparkle(bx, by, { delay = 0.08, size = 9 }, now)
				self._sparkles += 2
			end
		end
		s *= goo.bump(jt - 0.45, 0.25, 1.2)
	end
	local drop = if it - 0.3 <= 0 then -40 else -40 * (1 - outBack(u01(it - 0.3, 0.35)))
	-- it turns and grows about a point 60 % down its box (CSS transform-origin 50 % 60 %)
	local d = 0.1 * Roster.TrophySize.Y
	local cxFrame = x + s * d * math.sin(math.rad(rot))
	local cyFrame = y + drop + d - s * d * math.cos(math.rad(rot))
	local r = self._rect
	local sx, sy = Roster.toScreen(cxFrame, cyFrame)
	setPos(trophy, (sx - r.X) / r.W, (sy - r.Y) / r.H)
	setSize(trophy, Roster.TrophySize.X * Roster.Scale / r.W, Roster.TrophySize.Y * Roster.Scale / r.H)
	setRot(trophy, rot)
	setScale(self._trophyPose, s)
	-- (2026-11-18, FinalV5 D17) it fades with the row while the round-end words show (a screen fade owns it meanwhile)
	local fade = self._topFade
	local base = self._trophyBase
	if self._roundEnd ~= nil and base ~= nil and not self._fading and trophy:IsA("ImageLabel") then
		local value = 1 - (1 - base) * fade
		if math.abs((trophy :: ImageLabel).ImageTransparency - value) > 1e-3 then
			(trophy :: ImageLabel).ImageTransparency = value
		end
	end
	setVisible(trophy, it - 0.3 > 0 and s > 0.002 and not self._hidden and fade > 0.001)
end

-- (D7, the user 10-23) your card's mark: the gold glow under it, pulsing alpha 0.25 <-> 0.6 in step with its breathe;
-- reduced motion: steady at 0.6. It follows the card (its slide, hop, pop and dry-away) and greys with it.
local function stepGlow(self: Roster)
	local glow = self._glow
	local mine: Card? = nil
	for _, card in self._cards do
		if card.Local and card.Slot > 0 then
			mine = card
			break
		end
	end
	if mine == nil or not mine.Frame.Visible or not self._highlight then
		setVisible(glow, false)
		self._glowAlpha = 0
		return
	end
	local card = mine :: Card
	local u = self._breath
	local alpha = (if u < 0 then Roster.GlowAlpha[2] else lerp(Roster.GlowAlpha[1], Roster.GlowAlpha[2], u)) * card.AlphaNow
	self._glowAlpha = alpha
	local r = self._rect
	local sx, sy = Roster.toScreen(card.X, Roster.CardY - card.Hop)
	local size = card.Size * Roster.GlowSize * Roster.Scale * card.Shown
	setPos(glow, (sx - r.X) / r.W, (sy - r.Y) / r.H)
	setSize(glow, size / r.W, size / r.H)
	local color = Roster.filter(GOLD, card.Grey)
	if glow.BackgroundColor3 ~= color then
		glow.BackgroundColor3 = color
	end
	local edge = glow:FindFirstChildOfClass("UIStroke")
	if edge ~= nil and edge.Color ~= color then
		edge.Color = color
	end
	local halo = glow:FindFirstChild("Halo") :: any
	if halo ~= nil and halo.ClassName == "UIShadow" and halo.Color ~= color then
		halo.Color = color
	end
	-- (a running screen fade drives what it recorded; the next frame after it heals)
	if not self._fading then
		local disc = 1 - alpha * Roster.GlowDisc
		if math.abs(glow.BackgroundTransparency - disc) > 1e-3 then
			glow.BackgroundTransparency = disc
		end
		if edge ~= nil and math.abs(edge.Transparency - (1 - alpha)) > 1e-3 then
			edge.Transparency = 1 - alpha
		end
		if halo ~= nil and halo.ClassName == "UIShadow" and math.abs(halo.Transparency - (1 - alpha)) > 1e-3 then
			halo.Transparency = 1 - alpha
		end
	end
	setVisible(glow, alpha > 0.001)
end

function Roster.Step(self: Roster, frame: any, info: any, _entry: any)
	local now = frame.Now :: number
	local dt = math.clamp(frame.Dt or 0, 0, 0.1)
	self._now = now
	-- the screen's own show / hide fade running: it drives the transparencies it recorded (fadeTo heals after it)
	local fading = false
	local transitions = self._transitions
	if transitions ~= nil and self._gui ~= nil then
		local ok, value = pcall(transitions.IsRunning, self._gui)
		fading = ok and value == true
	end
	self._fading = fading
	if self._authored == nil and not fading then
		-- bound mid-fade: the template's look now that it rests, and the cards' fades from it
		local authored = authoredOf(self._template)
		self._authored = authored
		for _, card in self._cards do
			card.Fade = fader(card.Frame, authored)
		end
	end
	-- (2026-11-18, FinalV5 piece E) the round end first (its words fade the row: D17)
	if self._roundEnd ~= nil then
		local trophy = self._trophy
		if self._trophyBase == nil and not fading and trophy:IsA("ImageLabel") then
			self._trophyBase = (trophy :: ImageLabel).ImageTransparency -- bound mid-fade: its look at rest
		end
		roundEndCall(self, "Step", now, info)
		local share = roundEndCall(self, "TopFade", now)
		self._topFade = if type(share) == "number" and share == share then math.clamp(share, 0, 1) else 1
		setVisible(self._fxLayer, self._topFade > 0.001)
	else
		self._topFade = 1
	end
	-- under the open big map the top bar steps aside (live rule)
	local hidden = info ~= nil and info.MapOpen == true
	self._hidden = hidden
	setVisible(self._top10, not hidden)
	-- (D29) phones: 6 cards
	local phone = frame.Device == "Touch" and self._root:GetAttribute("PhoneLayout") ~= false
	local slots = if phone then Roster.PhoneSlots else Roster.Slots
	self._slots = slots
	local store = self._store
	local localId = if store.Player ~= nil then store.Player.CombatantId else nil
	local localTeam = 0
	pcall(function()
		localTeam = store:LocalTeam()
	end)
	-- (D6) the order: KillBarModel (kills, fewer deaths, more assists, the name); re-ranked when the roster changes
	local version = store.RosterVersion
	local top10 = self._top10
	self._highlight = top10:GetAttribute(YOU_HIGHLIGHT) == true
	local onLast = top10:GetAttribute(YOU_ON_LAST) == true
	self._onLast = onLast
	-- (2026-11-12, audit client_ui_hud#1) the key's parts compared one by one: no string built every frame
	if version == nil or self._view == nil or version ~= self._viewVersion or slots ~= self._viewSlots
		or localId ~= self._viewLocal or onLast ~= self._viewOnLast then
		local list = {}
		for _, entry in store:Participants() do
			table.insert(list, {
				Id = entry.Id,
				Name = store:Name(entry.Id),
				TeamId = entry.TeamId,
				Kills = entry.Kills,
				Deaths = entry.Deaths,
				Assists = entry.Assists,
			})
		end
		-- (2026-10-29) the real top N: one card per player, at most N; yours is marked where it is (YouOnLast: the
		-- last card is you below N, as before)
		local view = self._lib.KillBarModel.rank(list, if onLast then localId else nil, slots)
		if not onLast and localId ~= nil then
			for _, slot in view.Slots do
				slot.IsLocal = slot.Entry.Id == localId
			end
		end
		self._view = view
		self._viewVersion, self._viewSlots, self._viewLocal, self._viewOnLast = version, slots, localId, onLast
	end
	local view = self._view :: any
	-- no HudMotion: the entrance starts with the first fill
	if self._motion == nil and self._introAt == nil and #view.Slots > 0 then
		self._introAt = now
	end
	local it = introClock(self, now)
	-- (D7) your card's breathe this frame, shared with its glow (-1: reduced motion)
	self._breath = if self._reduced() then -1 else (1 - math.cos(2 * math.pi * now / Roster.BreathePeriod)) / 2
	relayout(self, view, now, it)
	local gone = {}
	for id, card in self._cards do
		local ok, keep = pcall(stepCard, self, card, now, dt, it, localTeam)
		if not ok then
			if not card.Warned then
				card.Warned = true
				warn("[GameplayHUDNew.Final.Roster] card " .. tostring(id) .. ": " .. tostring(keep))
			end
		elseif not keep then
			table.insert(gone, id)
		end
	end
	for _, id in gone do
		local card = self._cards[id]
		self._cards[id] = nil
		card.Frame:Destroy()
	end
	stepTrophy(self, now, it)
	stepGlow(self)
	self._fx:Step(now)
end

-- CombatantEliminated: the killer's card punches and sprays at once; the victim's greys (the record follows).
-- (2026-11-18, FinalV5 piece E) every event goes to the hosted RoundEnd first (the Duel's RoundOver / RoundStart banners).
function Roster.OnEvent(self: Roster, name: string, payload: any, now: number?)
	if self._roundEnd ~= nil then
		roundEndCall(self, "OnEvent", name, payload, now or self._now)
	end
	if name ~= "CombatantEliminated" or type(payload) ~= "table" then
		return
	end
	local at = now or self._now
	local victim = payload.VictimId
	if type(victim) == "number" then
		local card = self._cards[victim]
		if card ~= nil and card.Alive ~= false then
			card.Alive = false
			card.DeadAt = at
		end
	end
	local killer = payload.KillerId
	if type(killer) == "number" and killer ~= victim then
		local card = self._cards[killer]
		if card ~= nil and card.Slot > 0 then
			if card.Unmatched > 0 and at - card.UnmatchedAt < EVENT_GRACE then
				card.Unmatched -= 1 -- the record's Kills came first and showed it
			else
				card.Pending += 1
				card.PendingAt = at
				noteKill(self, card, at)
			end
		end
	end
end

function Roster.Reset(self: Roster)
	for _, card in self._cards do
		card.Frame:Destroy()
	end
	table.clear(self._cards)
	self._fx:Clear()
	self._fresh = true
	self._introAt = nil
	self._firstId = nil
	self._firstAt = -math.huge
	self._trophyFrom = nil
	self._trophyAt = -math.huge
	self._trophySparked = true
	self._view = nil
	self._viewKey = ""
	self._n = 0
	self._trophy.Visible = false
	self._glow.Visible = false
	-- (2026-11-18, FinalV5 piece E) no round-end words left over, the row back
	if self._roundEnd ~= nil then
		roundEndCall(self, "Reset")
	end
	self._topFade = 1
end

function Roster.Inspect(self: Roster): { [string]: any }
	local cards = {}
	local you = nil
	for _, card in self._cards do
		if card.Slot > 0 then
			local sx, sy = Roster.toScreen(card.X, Roster.CardY)
			cards[card.Slot] = {
				Id = card.Id,
				Place = card.Place,
				Rank = card.RankText,
				Kills = card.KillsSeen,
				Ink = card.Ink:ToHex(),
				Grey = math.floor(card.Grey * 100 + 0.5) / 100,
				Alive = card.Alive,
				Local = card.Local,
				X = math.floor(sx * 10 + 0.5) / 10,
				Y = math.floor(sy * 10 + 0.5) / 10,
				Size = math.floor(card.Size * Roster.Scale * 10 + 0.5) / 10,
				Scale = math.floor(card.Shown * 1000 + 0.5) / 1000,
				Rotation = math.floor(card.Frame.Rotation * 100 + 0.5) / 100,
				Visible = card.Frame.Visible,
				Name = card.Frame.Name,
				Glyph = card.Glyph ~= nil and (card.Glyph :: ImageLabel).Visible,
			}
			if card.Local then
				you = { Slot = card.Slot, Place = card.Place, Rank = card.RankText }
			end
		end
	end
	local leaving = 0
	for _, card in self._cards do
		if card.Slot == 0 then
			leaving += 1
		end
	end
	local trophy = self._trophy
	local r = self._rect
	return {
		Slots = self._slots,
		Count = self._n,
		Leaving = leaving,
		Cards = cards,
		You = you,
		YouHighlight = self._highlight,
		YouOnLast = self._onLast,
		YouGlow = {
			Shown = self._glow.Visible,
			Alpha = math.floor(self._glowAlpha * 1000 + 0.5) / 1000,
			Breath = math.floor(self._breath * 1000 + 0.5) / 1000,
			Size = math.floor(self._glow.Size.X.Scale * self._rect.W * 10 + 0.5) / 10,
		},
		FirstId = self._firstId,
		FirstAt = self._firstAt,
		Trophy = {
			Shown = trophy.Visible,
			X = math.floor((r.X + trophy.Position.X.Scale * r.W) * 10 + 0.5) / 10,
			Y = math.floor((r.Y + trophy.Position.Y.Scale * r.H) * 10 + 0.5) / 10,
			Rotation = math.floor(trophy.Rotation * 10 + 0.5) / 10,
			Jumping = self._trophyFrom ~= nil and self._now - self._trophyAt < 0.45,
		},
		Hidden = self._hidden,
		Fading = self._fading,
		Sprays = self._sprays,
		Sparkles = self._sparkles,
		Built = table.clone(self._built),
		Art = if Roster.Art.CardSplat ~= "" then "Import" else "StandIn",
		Rect = { X = r.X, Y = r.Y, W = r.W, H = r.H },
		-- (2026-11-18, FinalV5 piece E) the hosted round end (nil without Screen.RoundEnd) and the row's share (D17)
		RoundEnd = if self._roundEnd ~= nil then roundEndCall(self, "Inspect") else nil,
		TopFade = math.floor(self._topFade * 1000 + 0.5) / 1000,
	}
end

function Roster.Destroy(self: Roster)
	-- (2026-11-18, FinalV5 piece E) the round end's words and flash hidden, the band's attributes cleared
	if self._roundEnd ~= nil then
		roundEndCall(self, "Destroy")
		self._roundEnd = nil
	end
	for _, card in self._cards do
		card.Frame:Destroy()
	end
	table.clear(self._cards)
	self._fx:Destroy()
	self._fxLayer:Destroy()
	for _, part in { self._trophyPose } :: { Instance? } do
		if part ~= nil then
			part:Destroy()
		end
	end
	-- what was built here goes; the template's own parts stay
	if self._built.Top10 then
		self._top10:Destroy()
	else
		if self._built.CardTemplate then
			self._template:Destroy()
		else
			for _, d in self._template:GetDescendants() do
				if d:GetAttribute(RUNTIME) == true and d.Parent ~= nil then
					d:Destroy()
				end
			end
		end
		if self._built.Trophy then
			self._trophy:Destroy()
		end
		if self._built.YouGlow then
			self._glow:Destroy()
		end
	end
end

return Roster
