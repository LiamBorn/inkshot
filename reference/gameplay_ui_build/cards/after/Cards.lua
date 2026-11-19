--!strict
--[[
	GameplayHUDNew.Cards (2026-10-19; plan reference/gameplay_hud_trythis/PLAN.md §7b W1-W9 / D23-D30, build record
	reference/gameplay_hud_trythis/build/weapons/CHANGES.md) — the Figma WeaponSlots gun row (Splatoon UI › InkShot ›
	Trythis › WeaponSlots 1098:2766) on a GameplayHUDScreen template whose GunSlots has SlotStyle = "Cards"
	(build/weapons/template_cards.lua). GameplayHUDNew makes one and steps it instead of its plate row. Every pose is a
	function of time stamps (frame-stepped, no TweenService), as the rest of the HUD.

	Parts (GunSlots.Slot1-3, each an ImageButton the size of its card):
	  Square.Face            the 100 px face: white Frame + UIGradient (the tier's light colours), UIShadow, clipping
	                         Bottom / Pattern / Band (white pictures painted by UIGradient / ImageColor3), Shine, Sheen,
	                         Flash
	  Held                   the 125 px held face: Frame (the white frame, its shadows baked), Fill / Bottom / Pattern /
	                         Band / Shine on the tilted panel, BandFill, Sheen, Flash
	  Render                 the gun: the live 3D model with its skin (LobbyController.WeaponModels.icon; WeaponIcon if
	                         that can't load), leaning as drawn. (user, 2026-10-19: "make the weapon icon look more
	                         clear, make it bigger", the reference video's shop cards) it fills the card along its
	                         diagonal, lit brighter, over a soft drop shadow (GunShadow: a dark copy 2-5 % down-right).
	                         (user 2026-10-20) the guns of the cards that aren't held are half see-through
	                         (Cards.IdleGunFade); the cards are x1.15 of the Figma (115 / 144 px)
	  Title (Shadow + Text)  (D24) the skin's name, else the gun's, in capitals; outlined in the tier's dark colour.
	                         (user, 2026-10-19: "remove the name within the weapon slot") hidden: Cards.ShowTitles =
	                         false; GunSlots attribute ShowTitles = true brings it back
	  Badge (Gloss + Key)    the slot's key: 1 / 2 / 3, the d-pad arrows on a gamepad (W9), hidden on touch
	  GunSlots.WeaponName    the live name states, look untouched (user, 2026-10-19); kept 8 px left of Slot1
	(D23) a card wears its gun's rarity (ItemRarity, the name's tier): Common grey, Uncommon green, Rare blue as drawn,
	Epic purple and Legendary gold in the same layers (Cards.Tiers).

	Motion (PLAN.md §7b, the values of preview/src/weapons.js):
	  W1  the HUD's Weapons beat (HudMotion:Since): each card rises 36 px and pops 0 -> 1.12 -> 1 (0.28 s, 0.07 s apart,
	      left to right); the held frame snaps x0.9 -> 1.04 -> 1; badges pop 0 -> 1.2 -> 1 0.1 s after their card; the
	      name stamps x1.5 -> 1 (0.2 s) 0.42 s after the beat and its glow bar sweeps on from the left (0.3 s)
	  W2  a switch: sizes 100 / 125 on the live critically damped spring, the row's right edge fixed; the new held card
	      pops x1.06, its square face cross-fades into the framed one in 0.12 s while the frame unfolds from x0.92, the
	      gun hops 6 px / 8 deg (outBack 0.3 s), a shine sweeps its panel (0.35 s), the badge sinks 2 px and pops x1.2;
	      the old held card folds back the same way; the old name drops 8 px and fades (0.08 s), the new one stamps
	      x1.25 -> 1 (0.18 s) with the glow sweep (0.3 s)
	  W3  shooting: nothing (D29)
	  W4  reload (the store's Reloading / ReloadEndsAt): a white fill runs along the held card's band over the reload,
	      the gun dips 3 px; at the end the band flashes (0.2 s), the gun springs back, the card pops x1.04
	  W5  a slot's gun or skin changes while shown: the card flips (width |cos|, 0.3 s), swaps at half way, pops x1.08
	  W6  a refused switch (an empty slot, or not alive): the card shakes +-3 px (0.3 s), flashes red (0.35 s), the
	      badge flashes, the error sound
	  W7  the respawn (Reland cue): W1 at 0.6x, the name only stamps if the held gun changed
	  W8  (D28) Epic and Legendary faces: a soft sheen every 3 s (0.6 s). The name stays still (user: keep its look)
	  W9  gamepad: each badge flips (0.22 s) to its d-pad arrow and back; touch: the row at TouchSlots, badges and name
	      hidden, a tap on a card picks it

	(2026-11-07, user: "change the current Weapon Frames, Names of the Weapons ... to match the new design"; record
	reference/weapons_frame_settings/build/CHANGES.md) GunSlots attribute CardLook = "Frames" draws the Figma "Weapons Frame
	& Settings" cards (1785:38): each face is Back (the tier's darker ring) + MainShadow + Main (the tier's colour) + Shade
	(dark to the bottom) + Texture (halftone), white pictures painted per tier (Cards.Frames.Tiers); the held face adds the
	white Outline. Every motion above is unchanged (same parts: Square.Face / Held, Sheen, Flash, BandFill, Render, Title,
	Badge). Only the paint, the badge (the Figma's black plate inside the top-right corner, sized with the card; Badge.Plate
	flashes red from its own colour) and BandFill's place (a strip near the held card's bottom: there is no band) differ.
	No CardLook (or "Classic"): the 2026-10-19 look, as before; the rollback template has none.

	(2026-11-09, user: "Look "GameplayShowcase" and reimport & implement 1. Weapon Cards", "Tween, Animate, and add effects to these
	frames"; record reference/gameplay_showcase/build/CHANGES.md) A Frames face that carries CornerBand wears the GameplayShowcase art
	(Figma Weapon Cards 1905:136): Texture = the sunburst + checker overlay, TextureShade = the darker rays only Common's light top
	gets, CornerBand / CornerTri = the corner accent in the tier's tints (Cards.Showcase.Tiers), Sparkle1-4 = soft glints. Same
	card, same sizes, every motion above. On top of them (stepFaceFx):
	  X1  selected: the overlay flashes (x2.8 of its drawn strength, 0.5 s), the corner accent grows out of the card's corner
	      (outBack 0.28 s), the sparkles burst (x2.2, 0.45 s)
	  X2  held: the overlay swells gently (+35 %, 2.6 s) and the sparkles twinkle; the other cards' sparkles twinkle faintly
	  X3  a finished reload flashes the overlay again

	(2026-11-18, FinalV5: reference/gameplay_ui_build/cards/CHANGES.md) GunSlots CardLook = "Showcase" is the
	GameplayShowcase weapon panel (Figma NewInkShot 2214:2339 · Weapon Panel 2352:101): its own binder (PanelRow, the
	same API; the "Showcase" section at the end of this module). The looks above are untouched by it.

	  Cards.new(ctx) -> Cards?   nil unless ctx.Root (GunSlots) has SlotStyle = "Cards" and three Slot cards
	  :Step(frame, now, entry)   entry = the viewer's store entry (nil: the row stays as it was)
	  :Pressed(index, now)       a slot key / tap: W6 when the game can't switch to it
	  :Refused(index, now)       W6 now
	  :Reset() / :Inspect() / :Destroy()
	Pure (specs): Cards.layout, pop, bump, shake, badgeText, titleOf, reveal, paint, Cards.Tiers
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cards = {}
Cards.__index = Cards

local RUNTIME = "HudNewRuntime" -- GameplayHUDNew.Destroy removes what carries it
local WHITE = Color3.new(1, 1, 1)
local RED = Color3.fromRGB(255, 75, 75)

Cards.W, Cards.H = 553, 134 -- GunSlots in design px (the Figma group, at 1338, 882)
Cards.Right = 545 -- the row's right edge (x 1883 in the 1920 frame)
Cards.Bottom = 134 -- the cards' bottom line (y 1016)
-- (user 2026-10-20: "make the slots a little bit bigger, so you can see more of the detail within the slots") x1.15 of
-- the Figma's 100 / 125; the row keeps its right edge and bottom, the faces, gun, badge and name scale with it
Cards.Idle = 115
Cards.HeldSize = 144
Cards.Gap = 20
Cards.NameGap = 8 -- px between the name's last letter and Slot1
Cards.SpringK = 420 -- the live SlotSpring (critically damped)
Cards.FaceFade = 0.12 -- (W2) s
Cards.Rise = 36 -- (W1) px
Cards.PopLength = 0.28
Cards.Stagger = 0.07
Cards.NameAt = 0.42 -- (W1) s after the beat
Cards.RelandScale = 0.6 -- (W7)
Cards.ShineLength = 0.35 -- (W2)
Cards.SheenEvery = 3 -- (W8)
Cards.SheenLength = 0.6
Cards.FlipLength = 0.3 -- (W5)
Cards.ShakeLength = 0.3 -- (W6)
Cards.FlashLength = 0.35
Cards.PadFlip = 0.22 -- (W9)
Cards.BandFlash = 0.2 -- (W4)
-- the gun's box in each face (design px of that face: cx, cy, w, h) and its lean (degrees, negative = barrel up);
-- GunSlots attributes GunSquare / GunHeld (Vector3 cx, cy, rotation) and GunSquareSize / GunHeldSize (Vector2) win.
-- History (playtests / previews 2026-10-19/20): 98 x 40 boxes drew short guns tiny; 2:1 boxes 10 px higher made the
-- square guns poke 3-17 px out of the top and the held ones 5-19 px. (user, after the titles went: "make the weapon icon
-- look more clear, make it bigger", the reference video's cards) the gun now lies along the card's diagonal (-42 deg)
-- and fills it: a long gun spans corner to corner and pokes out of the top right, a short one fills the card's height
Cards.GunSquare = { 50, 46, 132, 60, -42 }
Cards.GunHeld = { 64, 56, 160, 72, -42 }
Cards.GunAmbient = Color3.fromRGB(165, 165, 172) -- WeaponModels.icon's 120 / 120 / 132 read grey on the light faces
Cards.GunLight = Color3.fromRGB(255, 255, 255)
Cards.ShadowOffset = Vector2.new(0.02, 0.05) -- the drop shadow's offset in the gun box's scale (about 3 px at 1080p)
Cards.ShadowTransparency = 0.62
Cards.ShowTitles = false -- (user 2026-10-19) no name inside the card; GunSlots attribute ShowTitles = true shows it
-- (user 2026-10-20: "fade out the weapons that aren't equipped") the gun on a card that isn't held is this see-through
-- (its shadow with it); it comes back in step with the face's cross-fade on a switch
Cards.IdleGunFade = 0.5

-- (D23) each tier's face (PLAN.md §7b; Common / Uncommon / Rare as drawn, Epic / Legendary new)
Cards.Tiers = {
	Common = { Light = { "#ffffff", "#d2d2d2" }, Bottom = { "#dddddd", "#a6a6a6", "#505050" }, Mid = 0.45, Band = "#737373", Pattern = { "#cacaca", "#b9b9b9" }, PatternAlpha = 0.32, Stroke = "#565656" },
	Uncommon = { Light = { "#bdf6c2", "#a8eea6" }, Bottom = { "#55eca0", "#2ee16d", "#02c914" }, Mid = 0.45, Band = "#02c70e", Pattern = { "#5dc872", "#5dc872" }, PatternAlpha = 0.32, Stroke = "#0b7a22" },
	Rare = { Light = { "#34d4ff", "#1fb2f8" }, Bottom = { "#2c9bf2", "#30aefa", "#2ecafc" }, Mid = 0.5, Band = "#38d2ff", Pattern = { "#0a6fd8", "#0a6fd8" }, PatternAlpha = 0.5, Stroke = "#0b5bb4" },
	Epic = { Light = { "#f1c4ff", "#d991ff" }, Bottom = { "#c77dff", "#a64dff", "#7a1fe0" }, Mid = 0.45, Band = "#b65cff", Pattern = { "#7b2fd6", "#7b2fd6" }, PatternAlpha = 0.4, Stroke = "#5a1499" },
	Legendary = { Light = { "#ffd76a", "#ffa81f" }, Bottom = { "#ff9a1a", "#f07800", "#c25400" }, Mid = 0.45, Band = "#ffcf3a", Pattern = { "#b85f00", "#b85f00" }, PatternAlpha = 0.42, Stroke = "#8a3f00" },
}
local SHEEN_TIERS = { Epic = true, Legendary = true }
-- (2026-11-07) the "Frames" look (Figma 1785:38): each tier's Back (RaritiesBackground) and Main (RaritiesMain) colours, as
-- drawn; the badge's box in each face (centre x, centre y, width, height, in that face's size: 110 square, 120 held)
Cards.Frames = {
	Tiers = {
		Common = { Back = "#4d4d4d", Main = "#e9e9e9" },
		Uncommon = { Back = "#44be5a", Main = "#01f511" },
		Rare = { Back = "#4467be", Main = "#0192f5" },
		Epic = { Back = "#7844be", Main = "#bc01f5" },
		Legendary = { Back = "#c58c3c", Main = "#f58f01" },
	},
	BadgeSquare = { 97.5 / 110, 12.7 / 110, 19 / 110, 19.4 / 110 },
	BadgeHeld = { 106.4 / 120, 14.4 / 120, 21.4 / 120, 22.5 / 120 },
}
-- (2026-11-09) the GameplayShowcase faces (Figma Weapon Cards 1905:136, Weapon Selectors · Rarities 1898:162): each tier's corner
-- accent, as drawn; the overlay's picture has its alpha x4 and shows at TextureRest, so it can flash brighter
Cards.Showcase = {
	Tiers = {
		Common = { Band = "#cecece", Tri = "#d1d1d1" },
		Uncommon = { Band = "#a9f2ae", Tri = "#b1f1b5" },
		Rare = { Band = "#a9d4f2", Tri = "#b1d7f1" },
		Epic = { Band = "#e1a9f2", Tri = "#e2b1f1" },
		Legendary = { Band = "#f2d4a9", Tri = "#f1d6b1" },
	},
	TextureRest = 0.75,
	RaysFlash = 2.8, -- (X1, X3) x the drawn strength at the start of the flash
	RaysFlashLength = 0.5,
	RaysBreathe = 0.35, -- (X2)
	RaysPeriod = 2.6,
	AccentIn = 0.28, -- (X1) s
	AccentFrom = 0.4,
	SparkleAlpha = { 0.28, 0.28, 0.22, 0.2 }, -- as drawn
	SparklePeriod = { 1.7, 2.3, 1.9, 2.6 },
	SparkleHeld = 0.62, -- (X2) the held card's sparkles at their brightest
	SparkleBurst = 0.45, -- (X1) s
}
-- the look a GunSlots asks for: "Frames", (2026-11-18) "Showcase", else "Classic"
function Cards.lookOf(root: Instance?): string
	local look = if root ~= nil then root:GetAttribute("CardLook") else nil
	return if look == "Frames" or look == "Showcase" then look else "Classic"
end
-- the title and the badge in each face (design px of that face: cx, cy, w, h)
local SQ_TITLE, HELD_TITLE = { 50.5, 91.3, 92, 12.86 }, { 63.8, 108.1, 100, 10.91 }
local SQ_BADGE, HELD_BADGE = { 99.5, -0.1 }, { 120.5, 3.5 }
local BADGE_PX = 29 -- the Figma's 25, x1.15 with the cards (user 2026-10-20)
local ARROWS: { [string]: string } = { LEFT = "\u{25C0}", UP = "\u{25B2}", RIGHT = "\u{25B6}", DOWN = "\u{25BC}" }

export type FrameInfo = { Dt: number, Now: number, ServerNow: number, Device: string, Camera: Camera? }
export type Context = {
	Root: GuiObject, -- GunSlots
	Name: GuiObject?, -- GunSlots.WeaponName
	Motion: any?,
	Input: any?,
	Lib: any, -- { Ui, HudMotion, WeaponIcon, TierOf, ItemName, KeyText, SlotWeapon, ShowName, Sound, Button, Act, TouchSlots }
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
local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end
local function outBack(u: number, s: number?): number
	local k = s or 1.70158
	local v = u - 1
	return 1 + (k + 1) * v * v * v + k * v * v
end

-- a pop: from -> peak -> 1 over dur (from before it starts)
function Cards.pop(t: number, dur: number, from: number, peak: number): number
	if t <= 0 then
		return from
	end
	local u = t / dur
	if u >= 1 then
		return 1
	end
	return if u < 0.55 then lerp(from, peak, outQuart(u / 0.55)) else lerp(peak, 1, outCubic((u - 0.55) / 0.45))
end
-- a bump: 1 -> peak -> 1 over dur
function Cards.bump(t: number, dur: number, peak: number): number
	if t <= 0 or t >= dur then
		return 1
	end
	local u = t / dur
	return if u < 0.3 then lerp(1, peak, outQuart(u / 0.3)) else lerp(peak, 1, outCubic((u - 0.3) / 0.7))
end
-- a dying shake: amp px at hz
function Cards.shake(t: number, dur: number, amp: number, hz: number?): number
	if t <= 0 or t >= dur then
		return 0
	end
	return amp * (1 - t / dur) * math.sin(2 * math.pi * (hz or 26) * t)
end
-- (W2) the three cards' boxes from their current sizes: the row's right edge and bottom fixed, Gap apart
function Cards.layout(sizes: { number }): { { X: number, Y: number, W: number } }
	local out = {}
	local x = Cards.Right
	for index = #sizes, 1, -1 do
		local w = sizes[index]
		out[index] = { X = x - w, Y = Cards.Bottom - w, W = w }
		x -= w + Cards.Gap
	end
	return out
end
-- (W9) a key's text for the 25 px badge: the d-pad words become arrows
function Cards.badgeText(text: string): string
	return ARROWS[string.upper(text)] or text
end
-- (D24) a card's title: the equipped skin's name, else the gun's; capitals
function Cards.titleOf(itemName: string, skinName: string?): string
	local name = if skinName ~= nil and skinName ~= "" then skinName else itemName
	return string.upper(name)
end
-- a left-to-right reveal (0 nothing .. 1 all) with a soft edge, as a transparency sequence
function Cards.reveal(p: number, soft: number?): NumberSequence
	local e = soft or 0.12
	if p >= 1 then
		return NumberSequence.new(0)
	end
	if p <= 0 then
		return NumberSequence.new(1)
	end
	local a, b = p - e, p
	local keys = { NumberSequenceKeypoint.new(0, if a > 0 then 0 else clamp(-a / e, 0, 1)) }
	if a > 0 then
		table.insert(keys, NumberSequenceKeypoint.new(a, 0))
	end
	table.insert(keys, NumberSequenceKeypoint.new(clamp(b, 0.001, 0.999), 1))
	table.insert(keys, NumberSequenceKeypoint.new(1, 1))
	return NumberSequence.new(keys)
end
-- one face's paint for a tier: { Light, Bottom, Pattern = { Color, Transparency }, Band, Stroke }
function Cards.paint(tier: string): { [string]: any }
	local T = Cards.Tiers[tier] or Cards.Tiers.Common
	local hex = Color3.fromHex
	local l0, l1 = hex(T.Light[1]), hex(T.Light[2])
	local p0, p1 = hex(T.Pattern[1]), hex(T.Pattern[2])
	local pa = 1 - T.PatternAlpha
	return {
		Light = ColorSequence.new({ ColorSequenceKeypoint.new(0, l0), ColorSequenceKeypoint.new(0.6, l1), ColorSequenceKeypoint.new(1, l1) }),
		Bottom = ColorSequence.new({
			ColorSequenceKeypoint.new(0, hex(T.Bottom[1])),
			ColorSequenceKeypoint.new(T.Mid, hex(T.Bottom[2])),
			ColorSequenceKeypoint.new(1, hex(T.Bottom[3])),
		}),
		PatternColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, p0),
			ColorSequenceKeypoint.new(0.6, p1),
			ColorSequenceKeypoint.new(0.66, WHITE),
			ColorSequenceKeypoint.new(1, WHITE),
		}),
		PatternAlpha = NumberSequence.new({
			NumberSequenceKeypoint.new(0, pa),
			NumberSequenceKeypoint.new(0.6, pa),
			NumberSequenceKeypoint.new(0.66, 0.86),
			NumberSequenceKeypoint.new(1, 0.9),
		}),
		Band = hex(T.Band),
		Stroke = hex(T.Stroke),
	}
end

------------------------------------------------------------------------------------------------
-- Instances
------------------------------------------------------------------------------------------------

local function mark(instance: Instance): Instance
	instance:SetAttribute(RUNTIME, true)
	instance.Archivable = false
	return instance
end
local function uiScale(part: Instance, name: string): UIScale
	local existing = part:FindFirstChild(name)
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = name
	mark(scale)
	scale.Parent = part
	return scale
end
local function setScale(scale: UIScale?, value: number)
	if scale ~= nil and math.abs(scale.Scale - value) > 1e-4 then
		scale.Scale = math.max(value, 0.001)
	end
end
local function setVisible(gui: GuiObject?, on: boolean)
	if gui ~= nil and gui.Visible ~= on then
		gui.Visible = on
	end
end
local function setPos(gui: GuiObject, x: number, y: number)
	local p = gui.Position
	if math.abs(p.X.Scale - x) > 1e-5 or math.abs(p.Y.Scale - y) > 1e-5 or p.X.Offset ~= 0 or p.Y.Offset ~= 0 then
		gui.Position = UDim2.fromScale(x, y)
	end
end
local function setSize(gui: GuiObject, x: number, y: number)
	local s = gui.Size
	if math.abs(s.X.Scale - x) > 1e-5 or math.abs(s.Y.Scale - y) > 1e-5 or s.X.Offset ~= 0 or s.Y.Offset ~= 0 then
		gui.Size = UDim2.fromScale(x, y)
	end
end
local function setRotation(gui: GuiObject, r: number)
	if math.abs(gui.Rotation - r) > 1e-3 then
		gui.Rotation = r
	end
end

-- a face's parts with their authored transparencies, faded together
type Fade = { Part: Instance, Prop: string, Base: number }
local function fadeList(root: Instance, skip: { [string]: boolean }): { Fade }
	local out: { Fade } = {}
	local function add(part: Instance)
		if skip[part.Name] then
			return
		end
		if part:IsA("ImageLabel") then
			table.insert(out, { Part = part, Prop = "ImageTransparency", Base = part.ImageTransparency })
		elseif part:IsA("Frame") and part.BackgroundTransparency < 1 then
			table.insert(out, { Part = part, Prop = "BackgroundTransparency", Base = part.BackgroundTransparency })
		elseif part:IsA("UIShadow") then
			table.insert(out, { Part = part, Prop = "Transparency", Base = (part :: any).Transparency })
		end
		for _, child in part:GetChildren() do
			add(child)
		end
	end
	add(root)
	return out
end
local function fade(list: { Fade }, alpha: number)
	for _, f in list do
		local t = 1 - (1 - f.Base) * alpha
		local part: any = f.Part
		if math.abs(part[f.Prop] - t) > 1e-3 then
			part[f.Prop] = t
		end
	end
end

-- (2026-11-09) a GameplayShowcase face's own parts and their rest boxes
type FxBox = { Part: GuiObject, X: number, Y: number, W: number, H: number }
type FaceFx = {
	Texture: ImageLabel?,
	Shade: ImageLabel?,
	Band: FxBox?,
	Tri: FxBox?,
	Sparkles: { FxBox },
}

type Card = {
	SqFx: FaceFx?, -- (2026-11-09)
	HeldFx: FaceFx?,
	Index: number,
	Button: GuiButton,
	Pose: UIScale,
	Square: GuiObject,
	Face: GuiObject?,
	SquareFade: { Fade },
	Held: GuiObject,
	HeldPose: UIScale,
	HeldFade: { Fade },
	Paint: { [string]: Instance? }, -- Light / Bottom / Pattern gradients and Band of both faces
	SqSheen: GuiObject?,
	SqSheenG: UIGradient?,
	SqFlash: GuiObject?,
	HeldSheen: ImageLabel?,
	HeldSheenG: UIGradient?,
	HeldFlash: ImageLabel?,
	BandFill: ImageLabel?,
	BandFillG: UIGradient?,
	Render: ImageLabel?,
	Title: GuiObject?,
	TitleLabels: { TextLabel },
	Badge: GuiObject?,
	BadgePose: UIScale?,
	Key: TextLabel?,
	Gloss: ImageLabel?,
	GlossRest: Color3, -- (2026-11-07) the badge picture's own colour, flashed toward red on a refusal
	Look: string, -- (2026-11-07) "Classic" / "Frames"
	Size: number,
	Vel: number,
	Blend: number, -- 0 the square face .. 1 the held face
	Item: string?, -- what the card shows
	Skin: string?,
	Tier: string,
	TitleText: string,
	Drawn: boolean, -- something has been drawn once (later changes flip)
	FlipAt: number,
	FlipNext: { Item: string?, Skin: string? }?,
	RefusedAt: number,
	BadgeText: string,
	GunKey: string,
	GunView: ViewportFrame?, -- the mounted 3D gun and its drop shadow (the shadow's camera follows the gun's)
	ShadowView: ViewportFrame?,
	ShadowCam: Camera?,
}

------------------------------------------------------------------------------------------------
-- Construction
------------------------------------------------------------------------------------------------

type Fields = {
	_root: GuiObject,
	_look: string, -- (2026-11-07) "Classic" / "Frames"
	_home: UDim2,
	_name: GuiObject?,
	_nameHome: UDim2?,
	_nameW: number, -- px (design) of the name frame
	_nameH: number,
	_nameRight: number, -- the text's right edge, in name widths from its left
	_bars: { UIGradient },
	_motion: any?,
	_input: any?,
	_lib: any,
	_cards: { Card },
	_connections: { any },
	_entry: any?,
	_now: number,
	_held: number?,
	_selAt: number,
	_label: { Text: string, Tier: string },
	_prevLabel: { Text: string, Tier: string }?,
	_nameAt: number,
	_nameShown: string,
	_sweepShown: number,
	_rowLeft: number, -- the row's left edge (design px), for the touch spot
	_device: string?,
	_pad: boolean,
	_padAt: number,
	_reload: { Slot: number, Seen: number, Ends: number, At: number }?,
	_reloadDoneAt: number,
	_reloadDoneSlot: number?,
	_inspect: { [string]: any },
}
export type Cards = typeof(setmetatable({} :: Fields, Cards))

-- LobbyController.WeaponModels (the skinned 3D render, as the death screen uses it), loaded on first use: a missing lobby
-- must not break the HUD
local modelsTried, models: any = false, nil
local function weaponModels(): any
	if not modelsTried then
		modelsTried = true
		local here: Instance? = script
		while here ~= nil and here.Name ~= "Controllers" do
			here = here.Parent
		end
		local lobby = if here ~= nil then here:FindFirstChild("LobbyController") else nil
		local module = if lobby ~= nil then lobby:FindFirstChild("WeaponModels") else nil
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, value = pcall(require, module)
			models = if ok then value else nil
		end
	end
	return models
end

local ItemCatalog: any = nil
local function skinName(skin: string?): string?
	if skin == nil or skin == "" or skin == "Default" then
		return nil
	end
	if ItemCatalog == nil then
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local config = if shared ~= nil then shared:FindFirstChild("Config") else nil
		local module = if config ~= nil then config:FindFirstChild("ItemCatalog") else nil
		local ok, value = false, nil
		if module ~= nil and module:IsA("ModuleScript") then
			ok, value = pcall(require, module)
		end
		ItemCatalog = if ok and type(value) == "table" then value else false
	end
	if ItemCatalog == false or type(ItemCatalog.Skins) ~= "table" then
		return nil
	end
	local row = ItemCatalog.Skins[skin]
	return if type(row) == "table" and type(row.DisplayName) == "string" and row.DisplayName ~= "" then row.DisplayName else nil
end

-- (2026-11-09) a GameplayShowcase face's parts; nil on any other face
local function faceFx(face: Instance?): FaceFx?
	if face == nil or face:FindFirstChild("CornerBand") == nil then
		return nil
	end
	local function fxBox(name: string): FxBox?
		local part = face:FindFirstChild(name)
		if part == nil or not part:IsA("GuiObject") then
			return nil
		end
		return { Part = part, X = part.Position.X.Scale, Y = part.Position.Y.Scale, W = part.Size.X.Scale, H = part.Size.Y.Scale }
	end
	local sparkles: { FxBox } = {}
	for i = 1, 4 do
		local box = fxBox("Sparkle" .. i)
		if box ~= nil then
			table.insert(sparkles, box)
		end
	end
	return {
		Texture = face:FindFirstChild("Texture") :: ImageLabel?,
		Shade = face:FindFirstChild("TextureShade") :: ImageLabel?,
		Band = fxBox("CornerBand"),
		Tri = fxBox("CornerTri"),
		Sparkles = sparkles,
	}
end
-- (the parts stepFaceFx fades itself)
local FX_OWN = { "Texture", "TextureShade", "Sparkle1", "Sparkle2", "Sparkle3", "Sparkle4" }

local function bindCard(button: GuiButton, index: number, look: string): Card?
	local square = button:FindFirstChild("Square") :: GuiObject?
	local held = button:FindFirstChild("Held") :: GuiObject?
	if square == nil or held == nil then
		return nil
	end
	local face = square:FindFirstChild("Face") :: GuiObject?
	local title = button:FindFirstChild("Title") :: GuiObject?
	local badge = button:FindFirstChild("Badge") :: GuiObject?
	local labels: { TextLabel } = {}
	if title ~= nil then
		for _, child in title:GetChildren() do
			if child:IsA("TextLabel") then
				table.insert(labels, child)
			end
		end
	end
	local function find(parent: Instance?, name: string): Instance?
		return if parent ~= nil then parent:FindFirstChild(name) else nil
	end
	local function grad(parent: Instance?): UIGradient?
		local g = if parent ~= nil then parent:FindFirstChildOfClass("UIGradient") else nil
		return g
	end
	local sqSheen = find(face, "Sheen") :: GuiObject?
	local heldSheen = find(held, "Sheen") :: ImageLabel?
	local bandFill = find(held, "BandFill") :: ImageLabel?
	-- (2026-11-07) the Frames badge picture is Badge.Plate (black); the classic one Badge.Gloss (white)
	local gloss = (find(badge, "Gloss") or find(badge, "Plate")) :: ImageLabel?
	local paint: { [string]: Instance? } = if look == "Frames"
		then {
			SqBack = find(face, "Back"),
			SqMain = find(face, "Main"),
			HeldBack = find(held, "Back"),
			HeldMain = find(held, "Main"),
		}
		else {
			SqLight = grad(face),
			SqBottom = grad(find(face, "Bottom")),
			SqPattern = grad(find(face, "Pattern")),
			SqBand = find(face, "Band"),
			HeldLight = grad(find(held, "Fill")),
			HeldBottom = grad(find(held, "Bottom")),
			HeldPattern = grad(find(held, "Pattern")),
			HeldBand = find(held, "Band"),
		}
	local sqFx, heldFx = faceFx(face), faceFx(held)
	local sqSkip: { [string]: boolean } = { Sheen = true, Flash = true }
	local heldSkip: { [string]: boolean } = { Sheen = true, Flash = true, BandFill = true }
	if sqFx ~= nil then
		for _, name in FX_OWN do
			sqSkip[name] = true
		end
	end
	if heldFx ~= nil then
		for _, name in FX_OWN do
			heldSkip[name] = true
		end
	end
	local card: Card = {
		SqFx = sqFx,
		HeldFx = heldFx,
		Index = index,
		Button = button,
		Pose = uiScale(button, "CardPose"),
		Square = square,
		Face = face,
		SquareFade = fadeList(square, sqSkip),
		Held = held,
		HeldPose = uiScale(held, "CardPose"),
		HeldFade = fadeList(held, heldSkip),
		Paint = paint,
		SqSheen = sqSheen,
		SqSheenG = grad(sqSheen),
		SqFlash = find(face, "Flash") :: GuiObject?,
		HeldSheen = heldSheen,
		HeldSheenG = grad(heldSheen),
		HeldFlash = find(held, "Flash") :: ImageLabel?,
		BandFill = bandFill,
		BandFillG = grad(bandFill),
		Render = button:FindFirstChild("Render") :: ImageLabel?,
		Title = title,
		TitleLabels = labels,
		Badge = badge,
		BadgePose = if badge ~= nil then uiScale(badge, "CardPose") else nil,
		Key = find(badge, "Key") :: TextLabel?,
		Gloss = gloss,
		GlossRest = if gloss ~= nil then gloss.ImageColor3 else WHITE,
		Look = look,
		Size = Cards.Idle,
		Vel = 0,
		Blend = 0,
		Item = nil,
		Skin = nil,
		Tier = "",
		TitleText = "",
		Drawn = false,
		FlipAt = -math.huge,
		FlipNext = nil,
		RefusedAt = -math.huge,
		BadgeText = "",
		GunKey = "",
		GunView = nil,
		ShadowView = nil,
		ShadowCam = nil,
	}
	return card
end

function Cards.new(ctx: Context): Cards?
	local root = ctx.Root
	if root == nil or root:GetAttribute("SlotStyle") ~= "Cards" then
		return nil
	end
	-- (2026-11-18, FinalV5) CardLook = "Showcase": the GameplayShowcase weapon panel's own binder (the same API)
	if Cards.lookOf(root) == "Showcase" then
		return Cards._panelNew(ctx)
	end
	local cards: { Card } = {}
	local look = Cards.lookOf(root)
	for index = 1, 3 do
		local button = root:FindFirstChild("Slot" .. index)
		if button == nil or not button:IsA("GuiButton") then
			return nil
		end
		local card = bindCard(button, index, look)
		if card == nil then
			return nil
		end
		table.insert(cards, card)
	end
	local name = ctx.Name
	local self = setmetatable({
		_root = root,
		_look = look,
		_home = root.Position,
		_name = name,
		_nameHome = if name ~= nil then name.Position else nil,
		_nameW = if name ~= nil then name.Size.X.Scale * Cards.W else 0,
		_nameH = if name ~= nil then name.Size.Y.Scale * Cards.H else 0,
		_nameRight = 1,
		_bars = {},
		_motion = ctx.Motion,
		_input = ctx.Input,
		_lib = ctx.Lib,
		_cards = cards,
		_connections = {},
		_entry = nil,
		_now = 0,
		_held = nil,
		_selAt = -math.huge,
		_label = { Text = "", Tier = "" },
		_prevLabel = nil,
		_nameAt = -math.huge,
		_nameShown = "",
		_sweepShown = -1,
		_rowLeft = Cards.Right - 2 * Cards.Gap - 2 * Cards.Idle - Cards.HeldSize,
		_device = nil,
		_pad = false,
		_padAt = -math.huge,
		_reload = nil,
		_reloadDoneAt = -math.huge,
		_reloadDoneSlot = nil,
		_inspect = {},
	} :: Fields, Cards)
	-- the name: where its text ends (the states' Text frames are alike) and a sweep gradient on each glow Bar
	if name ~= nil then
		local state = name:FindFirstChild("Legendary")
		local text = if state ~= nil then state:FindFirstChild("Text") else nil
		if text ~= nil and text:IsA("GuiObject") then
			self._nameRight = text.Position.X.Scale + text.Size.X.Scale / 2
		end
		for _, s in name:GetChildren() do
			local bar = s:FindFirstChild("Bar")
			if bar ~= nil and bar:IsA("ImageLabel") then
				local g = bar:FindFirstChild("HudSweep")
				if g == nil then
					g = Instance.new("UIGradient")
					g.Name = "HudSweep"
					mark(g)
					g.Parent = bar
				end
				table.insert(self._bars, g :: UIGradient)
			end
		end
	end
	-- every card starts square; the template's drawn faces are only the Edit view
	for _, card in cards do
		card.Square.Visible = true
		card.Held.Visible = false
		fade(card.HeldFade, 0)
		local lib = self._lib
		if lib ~= nil and type(lib.Button) == "function" then
			lib.Button(card.Button, function()
				if lib.Act ~= nil then
					lib.Act("Slot", card.Index)
				end
				self:Pressed(card.Index, self._now)
			end)
		end
	end
	-- (W6) slot keys: an empty slot or a dead player can't switch (WeaponController.selectSlot's refusals)
	local input = self._input
	local signal = if input ~= nil then (input :: any).SlotPressed else nil
	if signal ~= nil and type(signal) == "table" and type(signal.Connect) == "function" then
		local ok, connection = pcall(function()
			return signal:Connect(function(index: number)
				self:Pressed(index, self._now)
			end)
		end)
		if ok and connection ~= nil then
			table.insert(self._connections, connection)
		end
	end
	return self
end

------------------------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------------------------

local function paintCard(card: Card, tier: string)
	if card.Tier == tier then
		return
	end
	card.Tier = tier
	local P = card.Paint
	if card.Look == "Frames" then
		-- (2026-11-07) the white Back / Main pictures of both faces in the tier's colours; the (hidden) title outline in Back's
		local F = Cards.Frames.Tiers[tier] or Cards.Frames.Tiers.Common
		local back, main = Color3.fromHex(F.Back), Color3.fromHex(F.Main)
		for key, color in { SqBack = back, HeldBack = back, SqMain = main, HeldMain = main } :: { [string]: Color3 } do
			local image = P[key]
			if image ~= nil and image:IsA("ImageLabel") then
				image.ImageColor3 = color
			end
		end
		for _, label in card.TitleLabels do
			if label.Name == "Shadow" then
				label.TextColor3 = back
			end
			local stroke = label:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil then
				stroke.Color = back
			end
		end
		-- (2026-11-09) the corner accent in the tier's tints; only Common's light top gets the darker rays
		local S = Cards.Showcase.Tiers[tier] or Cards.Showcase.Tiers.Common
		for _, fx in { card.SqFx, card.HeldFx } :: { any } do
			if fx ~= nil then
				if fx.Band ~= nil then
					(fx.Band.Part :: ImageLabel).ImageColor3 = Color3.fromHex(S.Band)
				end
				if fx.Tri ~= nil then
					(fx.Tri.Part :: ImageLabel).ImageColor3 = Color3.fromHex(S.Tri)
				end
				if fx.Shade ~= nil then
					fx.Shade.Visible = tier == "Common"
				end
			end
		end
		return
	end
	local p = Cards.paint(tier)
	for _, key in { "SqLight", "HeldLight" } do
		local g = P[key] :: UIGradient?
		if g ~= nil then
			g.Color = p.Light
		end
	end
	for _, key in { "SqBottom", "HeldBottom" } do
		local g = P[key] :: UIGradient?
		if g ~= nil then
			g.Color = p.Bottom
		end
	end
	for _, key in { "SqPattern", "HeldPattern" } do
		local g = P[key] :: UIGradient?
		if g ~= nil then
			g.Color = p.PatternColor
			g.Transparency = p.PatternAlpha
		end
	end
	for _, key in { "SqBand", "HeldBand" } do
		local band = P[key]
		if band ~= nil and band:IsA("ImageLabel") then
			band.ImageColor3 = p.Band
		end
	end
	for _, label in card.TitleLabels do
		if label.Name == "Shadow" then
			label.TextColor3 = p.Stroke
		end
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke ~= nil then
			stroke.Color = p.Stroke
		end
	end
end

local function setTitle(card: Card, text: string)
	if card.TitleText == text then
		return
	end
	card.TitleText = text
	for _, label in card.TitleLabels do
		label.Text = text
	end
end

-- (2026-11-09, X1-X3) one GameplayShowcase face this frame: `alpha` how much of it shows (the cross-fade), `held` it's the held
-- card's framed face, `flashAge` s since the overlay's last flash (huge: none), `selAge` s since this card was selected.
local function stepFaceFx(fx: FaceFx?, now: number, alpha: number, held: boolean, index: number, flashAge: number, selAge: number)
	if fx == nil or alpha <= 0.002 then
		return
	end
	local S = Cards.Showcase
	local boost = 1
	if flashAge >= 0 and flashAge < S.RaysFlashLength then
		boost = lerp(S.RaysFlash, 1, outCubic(flashAge / S.RaysFlashLength))
	elseif held then
		boost = 1 + S.RaysBreathe * (0.5 + 0.5 * math.sin(now * 2 * math.pi / S.RaysPeriod + index))
	end
	local rays = clamp(1 - (1 - S.TextureRest) * boost * alpha, 0, 1)
	for _, part in { fx.Texture, fx.Shade } :: { any } do
		if part ~= nil and math.abs(part.ImageTransparency - rays) > 1e-3 then
			part.ImageTransparency = rays
		end
	end
	-- the accent grows out of the card's bottom right corner
	local k = 1
	if held and selAge >= 0 and selAge < S.AccentIn then
		k = lerp(S.AccentFrom, 1, outBack(selAge / S.AccentIn, 1.7))
	end
	for _, box in { fx.Band, fx.Tri } :: { any } do
		if box ~= nil then
			setPos(box.Part, 0.97 + (box.X - 0.97) * k, 0.97 + (box.Y - 0.97) * k)
			setSize(box.Part, box.W * k, box.H * k)
		end
	end
	local burst = if held and selAge >= 0 and selAge < S.SparkleBurst then (1 - selAge / S.SparkleBurst) ^ 2 else 0
	for i, box in fx.Sparkles do
		local rest = S.SparkleAlpha[i] or 0.25
		local wave = 0.5 + 0.5 * math.sin(now * 2 * math.pi / (S.SparklePeriod[i] or 2) + index * 1.3 + i * 2.1)
		wave *= wave
		local strength, grow = rest * (0.6 + 0.8 * wave), 1 + 0.15 * wave
		if held then
			strength, grow = rest + (S.SparkleHeld - rest) * wave, 1 + 0.45 * wave
		end
		strength = lerp(strength, 0.95, burst)
		grow *= 1 + 1.2 * burst
		setSize(box.Part, box.W * grow, box.H * grow)
		local t = clamp(1 - strength * alpha, 0, 1)
		local image = box.Part :: ImageLabel
		if math.abs(image.ImageTransparency - t) > 1e-3 then
			image.ImageTransparency = t
		end
	end
end

-- the gun's soft drop shadow: a dark copy of the mounted model in its own ViewportFrame, a few px down-right (behind the
-- gun: both are the Render's children, the shadow one ZIndex lower); its camera follows the gun's each Step
local function castShadow(render: ImageLabel, view: ViewportFrame?): (ViewportFrame?, Camera?)
	local old = render:FindFirstChild("GunShadow")
	if old ~= nil then
		old:Destroy()
	end
	local model = if view ~= nil then view:FindFirstChildWhichIsA("Model") else nil
	if view == nil or model == nil then
		return nil, nil
	end
	local shadow = Instance.new("ViewportFrame")
	shadow.Name = "GunShadow"
	shadow.BackgroundTransparency = 1
	shadow.BorderSizePixel = 0
	shadow.AnchorPoint = view.AnchorPoint
	shadow.Size = view.Size
	shadow.Position = view.Position + UDim2.fromScale(Cards.ShadowOffset.X, Cards.ShadowOffset.Y)
	shadow.ZIndex = view.ZIndex - 1
	shadow.Ambient = WHITE
	shadow.LightColor = Color3.new(0, 0, 0)
	shadow.ImageColor3 = Color3.fromRGB(8, 14, 32)
	shadow.ImageTransparency = Cards.ShadowTransparency
	shadow.Active = false
	local camera = Instance.new("Camera")
	local main = view.CurrentCamera
	camera.FieldOfView = if main ~= nil then main.FieldOfView else 30
	if main ~= nil then
		camera.CFrame = main.CFrame
	end
	camera.Parent = shadow
	shadow.CurrentCamera = camera
	model:Clone().Parent = shadow
	mark(shadow)
	shadow.Parent = render
	return shadow, camera
end

-- the gun: the 3D model with its skin; WeaponIcon (no skin) when the lobby renderer can't load
function Cards._gun(self: Cards, card: Card, item: string?, skin: string?)
	local render = card.Render
	if render == nil then
		return
	end
	local key = (item or "") .. "/" .. (skin or "")
	if card.GunKey == key then
		return
	end
	card.GunKey = key
	render.Image = ""
	local lib = self._lib
	local models = weaponModels()
	local shown = false
	if models ~= nil and type(models.icon) == "function" then
		local ok, view = pcall(models.icon, render, item, if skin ~= nil and skin ~= "" and skin ~= "Default" then skin else nil, 0)
		if ok and view ~= nil then
			mark(view)
			shown = true
			-- (user 2026-10-19: "more clear") brighter than the lobby's look, over a soft shadow
			view.Ambient = Cards.GunAmbient
			view.LightColor = Cards.GunLight
			card.GunView = view
			card.ShadowView, card.ShadowCam = castShadow(render, view)
		end
	end
	if not shown then
		card.GunView, card.ShadowView, card.ShadowCam = nil, nil, nil
		local old = render:FindFirstChild("GunShadow")
		if old ~= nil then
			old:Destroy()
		end
	end
	local icon = if lib ~= nil then lib.WeaponIcon else nil
	if icon ~= nil then
		if shown or item == nil then
			pcall(icon.Clear, render)
		else
			local ok, drawn = pcall(icon.Set, render, item, Vector2.new(1, 1), "Model")
			shown = ok and drawn == true
		end
	end
end

-- what a card shows: its gun, title and rarity
function Cards._show(self: Cards, card: Card, item: string?, skin: string?)
	local lib = self._lib
	card.Item = item
	card.Skin = skin
	local tier = if item ~= nil and lib.TierOf ~= nil then lib.TierOf(item) else "Common"
	paintCard(card, if Cards.Tiers[tier] ~= nil then tier else "Common")
	local itemName = if item ~= nil and lib.ItemName ~= nil then lib.ItemName(item) else ""
	setTitle(card, if item ~= nil then Cards.titleOf(itemName, skinName(skin)) else "")
	self:_gun(card, item, skin)
end

------------------------------------------------------------------------------------------------
-- Steps
------------------------------------------------------------------------------------------------

-- the HUD's Weapons beat: seconds since the row's landing started (math.huge: none) and the length factor
function Cards._beat(self: Cards, now: number): (number, number, boolean)
	local motion = self._motion
	if motion == nil then
		return math.huge, 1, false
	end
	local ok, since = pcall(motion.Since, motion, "Weapons", now)
	if not ok or type(since) ~= "number" then
		return math.huge, 1, false
	end
	local okInfo, info = pcall(motion.Inspect, motion)
	local reland = okInfo and type(info) == "table" and info.RelandAt ~= nil and info.RelandLength ~= nil and now - info.RelandAt < info.RelandLength
	return since, if reland then Cards.RelandScale else 1, reland == true
end

local function gunBox(root: Instance, held: boolean): { number }
	local base = if held then Cards.GunHeld else Cards.GunSquare
	local box = { base[1], base[2], base[3], base[4], base[5] }
	local at = root:GetAttribute(if held then "GunHeld" else "GunSquare")
	if typeof(at) == "Vector3" then
		box[1], box[2], box[5] = at.X, at.Y, at.Z
	end
	local size = root:GetAttribute(if held then "GunHeldSize" else "GunSquareSize")
	if typeof(size) == "Vector2" then
		box[3], box[4] = size.X, size.Y
	end
	return box
end

function Cards.Step(self: Cards, frame: FrameInfo, now: number, entry: any)
	self._now = now
	local lib = self._lib
	local device = frame.Device
	local touch = device == "Touch"
	local root = self._root
	-- the row's spot: its own on keyboard / gamepad; on touch the live bottom-centre spot (TouchSlots), shifted so the cards
	-- themselves are centred (they fill the box's right part, x 180-545 of 553: the box alone left them 86 px right)
	local spot = self._home
	if touch and lib.TouchSlots ~= nil then
		local t = lib.TouchSlots :: UDim2
		local shift = ((self._rowLeft + Cards.Right) / 2 / Cards.W - 0.5) * root.AbsoluteSize.X
		spot = UDim2.new(t.X.Scale, t.X.Offset - math.floor(shift + 0.5), t.Y.Scale, t.Y.Offset)
	end
	if root.Position ~= spot then
		root.Position = spot
	end
	if entry == nil then
		return
	end
	self._entry = entry
	-- (W9) the badges flip when the gamepad comes or goes
	local pad = device == "Gamepad"
	if self._device ~= nil and pad ~= self._pad then
		self._padAt = now
	end
	self._pad = pad
	self._device = device
	local held = entry.ActiveSlot or 1
	if held ~= self._held then
		if self._held ~= nil then
			self._selAt = now
		end
		self._held = held
	end
	-- (W4) the held gun's reload, from the store (server times)
	local serverNow = frame.ServerNow
	local ends = entry.ReloadEndsAt
	if entry.Reloading and type(ends) == "number" then
		local r = self._reload
		if r == nil or r.Ends ~= ends or r.Slot ~= held then
			self._reload = { Slot = held, Seen = serverNow, Ends = ends, At = now }
		end
	elseif self._reload ~= nil then
		local r = self._reload :: { Slot: number, Seen: number, Ends: number, At: number }
		if r.Slot == held and serverNow >= r.Ends - 0.15 then
			self._reloadDoneAt = now
			self._reloadDoneSlot = held
		end
		self._reload = nil
	end
	local beat, L, reland = self:_beat(now)
	local dt = math.clamp(if frame.Dt == frame.Dt then frame.Dt else 0, 0, 0.25)
	local titleAttr = root:GetAttribute("ShowTitles")
	local showTitles = if type(titleAttr) == "boolean" then titleAttr else Cards.ShowTitles
	-- (W2) sizes on the live critically damped spring; the faces cross-fade
	local sizes = {}
	local w0 = math.sqrt(Cards.SpringK)
	for _, card in self._cards do
		local target = if card.Index == held then Cards.HeldSize else Cards.Idle
		local d = card.Size - target
		local e = math.exp(-w0 * dt)
		local k = (card.Vel + w0 * d) * dt
		card.Size = target + (d + k) * e
		card.Vel = (card.Vel - w0 * k) * e
		if card.Size ~= card.Size or math.abs(card.Size - target) > 200 then
			card.Size, card.Vel = target, 0
		end
		if math.abs(target - card.Size) < 0.01 and math.abs(card.Vel) < 0.01 then
			card.Size, card.Vel = target, 0
		end
		card.Blend = clamp(card.Blend + (if card.Index == held then 1 else -1) * dt / Cards.FaceFade, 0, 1)
		sizes[card.Index] = card.Size
	end
	local boxes = Cards.layout(sizes)
	self._rowLeft = boxes[1].X
	local st = now - self._selAt
	local W, H = Cards.W, Cards.H
	local weapons, skins, tiers, titles, badges = {}, {}, {}, {}, {}
	local sq, hd = gunBox(root, false), gunBox(root, true) -- (2026-11-12, audit client_ui_hud#1) once a frame, not per card
	for _, card in self._cards do
		local i = card.Index
		local item = lib.SlotWeapon(entry, i)
		local skin = if type(entry.Skins) == "table" then entry.Skins[i] else nil
		if skin == "" then
			skin = nil
		end
		-- (W1 / W7) this card's landing
		local ci = beat - (i - 1) * Cards.Stagger * L
		local landed = ci >= Cards.PopLength * L
		-- (W5) a new gun or skin flips a shown card; a hidden one just changes
		if not card.Drawn then
			card.Drawn = true
			self:_show(card, item, skin)
		elseif (item ~= card.Item or skin ~= card.Skin) and card.FlipNext == nil then
			if landed then
				card.FlipAt = now
				card.FlipNext = { Item = item, Skin = skin }
			else
				self:_show(card, item, skin)
			end
		end
		local fl = now - card.FlipAt
		if card.FlipNext ~= nil and fl >= Cards.FlipLength / 2 then
			-- (Edit preview 2026-10-19) the swap shows THIS frame's gun and skin, not the ones that started the flip: a skin
			-- landing a frame after its gun showed the old skin on the new gun and flipped the card a second time
			card.FlipNext = nil
			self:_show(card, item, skin)
		end
		weapons[i], skins[i], tiers[i], titles[i] = card.Item, card.Skin, card.Tier, card.TitleText
		local isNew = i == held
		local a = card.Blend
		local intro = Cards.pop(ci, Cards.PopLength * L, 0, 1.12)
		local rise = if ci <= 0 then Cards.Rise else Cards.Rise * (1 - outCubic(u01(ci, Cards.PopLength * L)))
		-- the card's scale: its landing, the selection pop, the end-of-reload pop, the flip's pop
		local s = intro * (if isNew then Cards.bump(st, 0.25, 1.06) else 1)
		local reloadEnd = now - self._reloadDoneAt
		if isNew and self._reloadDoneSlot == i then
			s *= Cards.bump(reloadEnd, 0.2, 1.04)
		end
		if fl >= Cards.FlipLength then
			s *= Cards.bump(fl - Cards.FlipLength, 0.25, 1.08)
		end
		local flipX = if fl >= 0 and fl < Cards.FlipLength then math.abs(math.cos(math.pi * fl / Cards.FlipLength)) else 1
		local rf = now - card.RefusedAt
		local dx = Cards.shake(rf, Cards.ShakeLength, 3)
		-- the box: its size on the spring, the bottom on the line (the scale grows up from it), rising in, shaking
		local b = boxes[i]
		local w = b.W
		setVisible(card.Button, ci > 0)
		setScale(card.Pose, s)
		setSize(card.Button, w * math.max(flipX, 0.02) / W, w / H)
		setPos(card.Button, (b.X + w / 2 + dx) / W, (Cards.Bottom + rise - s * w / 2) / H)
		-- the faces: the square one fades into the framed one (the frame unfolds from x0.92 and snaps on as it lands)
		local snap = if isNew and beat < 0.6 * L then Cards.pop(ci - 0.12 * L, 0.25 * L, 0.9, 1.04) else 1
		setVisible(card.Square, a < 1)
		setVisible(card.Held, a > 0)
		fade(card.SquareFade, 1 - a)
		fade(card.HeldFade, a)
		setScale(card.HeldPose, lerp(0.92, 1, a) * snap)
		-- (2026-11-09, X1-X3) the GameplayShowcase faces
		if card.SqFx ~= nil or card.HeldFx ~= nil then
			local flashAge = if isNew then st else math.huge
			if isNew and self._reloadDoneSlot == i and reloadEnd >= 0 and reloadEnd < flashAge then
				flashAge = reloadEnd
			end
			stepFaceFx(card.SqFx, now, 1 - a, false, i, math.huge, math.huge)
			stepFaceFx(card.HeldFx, now, a, true, i, flashAge, if isNew then st else math.huge)
		end
		-- the gun: as drawn in each face; it hops on selection and dips while reloading
		local render = card.Render
		if render ~= nil then
			-- (the gun boxes sq / hd are read once a frame, above the loop)
			local hop = if isNew and st >= 0 and st < 0.3 then 1 - outBack(st / 0.3, 1.6) else 0
			local r = self._reload
			local reloading = isNew and r ~= nil and r.Slot == i
			local dip = 0
			if reloading then
				dip = 3 * outCubic(u01(now - (r :: any).At, 0.2))
			elseif isNew and self._reloadDoneSlot == i and reloadEnd >= 0 and reloadEnd < 0.25 then
				dip = 3 * (1 - outBack(reloadEnd / 0.25, 2))
			end
			local cx = lerp(sq[1] / 100, hd[1] / 125, a)
			local cy = lerp(sq[2] / 100, hd[2] / 125, a) + (-6 * hop + dip) / w
			setPos(render, cx, cy)
			setSize(render, lerp(sq[3] / 100, hd[3] / 125, a), lerp(sq[4] / 100, hd[4] / 125, a))
			setRotation(render, lerp(sq[5], hd[5], a) + 8 * hop)
			setVisible(render, card.Item ~= nil)
			-- (user 2026-10-20) the guns that aren't equipped fade out; the held one is solid
			local fadeOut = Cards.IdleGunFade * (1 - a)
			local view = card.GunView
			if view ~= nil and math.abs(view.ImageTransparency - fadeOut) > 1e-3 then
				view.ImageTransparency = fadeOut
			end
			local shadow = card.ShadowView
			if shadow ~= nil then
				local t = 1 - (1 - Cards.ShadowTransparency) * (1 - fadeOut)
				if math.abs(shadow.ImageTransparency - t) > 1e-3 then
					shadow.ImageTransparency = t
				end
			end
		end
		-- the shadow's camera follows the gun's (WeaponModels refits it when the box resizes)
		local gunCam = if card.GunView ~= nil then (card.GunView :: ViewportFrame).CurrentCamera else nil
		if gunCam ~= nil and card.ShadowCam ~= nil and (card.ShadowCam :: Camera).CFrame ~= gunCam.CFrame then
			(card.ShadowCam :: Camera).CFrame = gunCam.CFrame
		end
		-- the title (hidden unless GunSlots.ShowTitles: user 2026-10-19)
		local title = card.Title
		setVisible(title, showTitles)
		if title ~= nil and showTitles then
			setPos(title, lerp(SQ_TITLE[1] / 100, HELD_TITLE[1] / 125, a), lerp(SQ_TITLE[2] / 100, HELD_TITLE[2] / 125, a))
			setSize(title, lerp(SQ_TITLE[3] / 100, HELD_TITLE[3] / 125, a), lerp(SQ_TITLE[4] / 100, HELD_TITLE[4] / 125, a))
		end
		-- the badge: the face's top-right corner, 25 px; sinks and pops on its key; flips to the d-pad arrow (W9)
		local badge = card.Badge
		if badge ~= nil then
			local key = lib.KeyText("Slot" .. i, device)
			local pf = now - self._padAt
			local flipping = pf >= 0 and pf < Cards.PadFlip
			-- mid-flip the old text shows until half way
			local show = if flipping and pf < Cards.PadFlip / 2 then lib.KeyText("Slot" .. i, if pad then "KeyboardMouse" else "Gamepad") else key
			local text = Cards.badgeText(show)
			if text ~= card.BadgeText then
				card.BadgeText = text
				if card.Key ~= nil then
					card.Key.Text = text
				end
			end
			badges[i] = text
			local bflip = if flipping then math.abs(math.cos(math.pi * pf / Cards.PadFlip)) else 1
			local sink = if isNew and st >= 0 and st < 0.04 then 2 else 0
			local bs = (if ci <= 0.1 * L then 0 else Cards.pop(ci - 0.1 * L, 0.25 * L, 0, 1.2)) * (if isNew then Cards.bump(st - 0.04, 0.25, 1.2) else 1)
			setVisible(badge, not touch and key ~= "")
			setScale(card.BadgePose, bs)
			if card.Look == "Frames" then
				-- (2026-11-07) inside the face's top-right corner, its size a share of the card's (Figma 19 of 110 / 21.4 of 120)
				local sq, hd = Cards.Frames.BadgeSquare, Cards.Frames.BadgeHeld
				setPos(badge, lerp(sq[1], hd[1], a), lerp(sq[2], hd[2], a) + sink / w)
				setSize(badge, lerp(sq[3], hd[3], a), lerp(sq[4], hd[4], a) * math.max(bflip, 0.02))
			else
				local bx = lerp(SQ_BADGE[1] / 100, HELD_BADGE[1] / 125, a)
				local by = lerp(SQ_BADGE[2] / 100, HELD_BADGE[2] / 125, a) + sink / w
				setPos(badge, bx, by)
				setSize(badge, BADGE_PX / w, BADGE_PX * math.max(bflip, 0.02) / w)
			end
			if card.Gloss ~= nil then
				local k = if rf > 0 and rf < Cards.FlashLength then 0.8 * (1 - rf / Cards.FlashLength) else 0
				local c = card.GlossRest:Lerp(RED, k)
				if card.Gloss.ImageColor3 ~= c then
					card.Gloss.ImageColor3 = c
				end
			end
		end
		-- effects: the selection shine, (W8) the rarity sheen, (W6) the red flash, (W4) the band fill
		local sh = if isNew and st >= 0 and st < Cards.ShineLength then st / Cards.ShineLength else nil
		local sp = if SHEEN_TIERS[card.Tier] and beat > 1 then ((now + i * 0.9) % Cards.SheenEvery) / Cards.SheenLength else 2
		local sweep = if sh ~= nil then sh elseif sp < 1 then sp else nil
		local strength = if sh ~= nil then 1 else 0.55
		local flash = if rf > 0 and rf < Cards.FlashLength then 0.55 * (1 - rf / Cards.FlashLength) else 0
		for _, faceKind in { "Square", "Held" } do
			local alpha = if faceKind == "Held" then a else 1 - a
			local sheen: GuiObject? = if faceKind == "Held" then card.HeldSheen else card.SqSheen
			local sheenG = if faceKind == "Held" then card.HeldSheenG else card.SqSheenG
			if sheen ~= nil then
				local on = sweep ~= nil and alpha > 0.01
				setVisible(sheen, on)
				if on then
					local t = 1 - strength * alpha
					if sheen:IsA("ImageLabel") then
						(sheen :: ImageLabel).ImageTransparency = t
					else
						sheen.BackgroundTransparency = t
					end
					if sheenG ~= nil then
						sheenG.Offset = Vector2.new(lerp(-0.75, 0.75, sweep :: number), 0)
					end
				end
			end
			local red: GuiObject? = if faceKind == "Held" then card.HeldFlash else card.SqFlash
			if red ~= nil then
				local t = 1 - flash * alpha
				if red:IsA("ImageLabel") then
					if math.abs((red :: ImageLabel).ImageTransparency - t) > 1e-3 then
						(red :: ImageLabel).ImageTransparency = t
					end
				elseif math.abs(red.BackgroundTransparency - t) > 1e-3 then
					red.BackgroundTransparency = t
				end
			end
		end
		local fill, fillG = card.BandFill, card.BandFillG
		if fill ~= nil then
			local r = self._reload
			local t, p = 1, 0
			if isNew and r ~= nil and r.Slot == i then
				p = clamp((serverNow - r.Seen) / math.max(r.Ends - r.Seen, 1e-3), 0, 1)
				t = 1 - 0.95 * a
			elseif isNew and self._reloadDoneSlot == i and reloadEnd >= 0 and reloadEnd < Cards.BandFlash then
				p = 1
				t = 1 - (1 - reloadEnd / Cards.BandFlash) * a
			end
			if math.abs(fill.ImageTransparency - t) > 1e-3 then
				fill.ImageTransparency = t
			end
			if fillG ~= nil and t < 1 then
				fillG.Transparency = Cards.reveal(p, 0.08)
			end
		end
	end
	-- the name: right-aligned 8 px left of Slot1; the old one drops and fades, the new one stamps, the glow sweeps
	self:_stepName(now, held, boxes, beat, L, reland, touch)
	self._inspect = {
		Style = "Cards",
		Look = self._look, -- (2026-11-07)
		Showcase = self._cards[1] ~= nil and self._cards[1].SqFx ~= nil, -- (2026-11-09)
		Held = held,
		Weapons = weapons,
		Skins = skins,
		Tiers = tiers,
		Titles = titles,
		Badges = badges,
		Sizes = sizes,
		Name = self._label.Text,
		Tier = self._label.Tier,
		Reloading = self._reload ~= nil,
		Beat = beat,
	}
end

function Cards._stepName(self: Cards, now: number, held: number, boxes: { { X: number, Y: number, W: number } }, beat: number, L: number, reland: boolean, touch: boolean)
	local name = self._name
	local lib = self._lib
	if name == nil then
		return
	end
	local card = self._cards[held]
	local item = if card ~= nil then card.Item else nil
	local text = if item ~= nil then lib.ItemName(item) else ""
	local tier = if item ~= nil then lib.TierOf(item) else "Common"
	if text ~= self._label.Text or tier ~= self._label.Tier then
		if self._label.Text ~= "" then
			self._prevLabel = self._label
			self._nameAt = now
		end
		self._label = { Text = text, Tier = tier }
	end
	local label = self._label
	local stamp, alpha, drop, sweep = 1, 1, 0, 1
	local nt = now - self._nameAt
	if nt >= 0 and nt < 0.08 and self._prevLabel ~= nil then
		label = self._prevLabel :: { Text: string, Tier: string }
		alpha = 1 - nt / 0.08
		drop = 8 * nt / 0.08
	elseif nt >= 0.08 and nt < 0.5 then
		local u = nt - 0.08
		stamp = if u < 0.18 then lerp(1.25, 1, outCubic(u / 0.18)) else 1
		alpha = math.min(1, u / 0.05)
		sweep = outCubic(u01(u, 0.3))
	end
	-- (W1) the name lands after the cards; (W7) not again on a respawn
	local ni = beat - Cards.NameAt * L
	if not reland and ni < 0.2 then
		stamp = if ni <= 0 then 1.5 else lerp(1.5, 1, outCubic(ni / 0.2))
		alpha = if ni <= 0 then 0 else math.min(1, ni / 0.08)
		sweep = outCubic(u01(ni, 0.3))
	end
	lib.ShowName(label.Text, label.Tier, alpha)
	setVisible(name, not touch)
	-- the stamp grows from the text's right end (60 % down), as in the video
	local scale = uiScale(name, "CardPose")
	setScale(scale, stamp)
	local W, H = Cards.W, Cards.H
	local nw, nh = self._nameW, self._nameH
	local right = boxes[1].X - Cards.NameGap -- the text's right edge (design px of GunSlots)
	local cx = right - self._nameRight * nw + nw / 2
	local cy = Cards.Bottom - nh / 2
	cx += (1 - stamp) * (self._nameRight - 0.5) * nw
	cy += (1 - stamp) * 0.1 * nh + drop
	setPos(name, cx / W, cy / H)
	-- the glow bar sweeps on from the left
	if sweep ~= self._sweepShown then
		self._sweepShown = sweep
		local seq = Cards.reveal(sweep, 0.15)
		for _, g in self._bars do
			g.Transparency = seq
		end
	end
	self._nameShown = label.Text
end

------------------------------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------------------------------

-- a slot key or a tap: refused (W6) when the game can't switch to it (WeaponController.selectSlot: an empty slot or a
-- dead player); the held slot itself does nothing
function Cards.Pressed(self: Cards, index: number, now: number?)
	local entry = self._entry
	if entry == nil or type(index) ~= "number" then
		return
	end
	if index == (entry.ActiveSlot or 1) then
		return
	end
	local lib = self._lib
	local item = lib.SlotWeapon(entry, index)
	if item == nil or entry.Alive == false then
		self:Refused(index, now)
	end
end

function Cards.Refused(self: Cards, index: number, now: number?)
	local card = self._cards[index]
	if card == nil then
		return
	end
	card.RefusedAt = now or self._now
	local lib = self._lib
	if lib.Sound ~= nil then
		pcall(lib.Sound, "Error")
	end
end

function Cards.Reset(self: Cards)
	for _, card in self._cards do
		card.Drawn = false
		card.FlipNext = nil
		card.FlipAt = -math.huge
		card.RefusedAt = -math.huge
		card.Tier = ""
		card.TitleText = ""
	end
	self._held = nil
	self._selAt = -math.huge
	self._label = { Text = "", Tier = "" }
	self._prevLabel = nil
	self._nameAt = -math.huge
	self._reload = nil
	self._reloadDoneAt = -math.huge
	self._reloadDoneSlot = nil
	self._entry = nil
end

function Cards.Inspect(self: Cards): { [string]: any }
	return table.clone(self._inspect)
end

function Cards.Destroy(self: Cards)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	local lib = self._lib
	for _, card in self._cards do
		local render = card.Render
		if render ~= nil then
			local loaded = weaponModels()
			if loaded ~= nil and type(loaded.icon) == "function" then
				pcall(loaded.icon, render, nil)
			end
			if lib ~= nil and lib.WeaponIcon ~= nil then
				pcall(lib.WeaponIcon.Clear, render)
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- (2026-11-18, FinalV5) CardLook = "Showcase": the GameplayShowcase weapon panel
------------------------------------------------------------------------------------------------

--[[
	(2026-11-18; plan reference/gameplay_ui_plan/PLAN.md §5 M7-M10 + round 3, D8 / D11 / D12; build record
	reference/gameplay_ui_build/cards/CHANGES.md; template cards/code/template_cards.lua) The FinalV5 template's GunSlots
	says CardLook = "Showcase": Figma NewInkShot GameplayShowcase 2214:2339 · Weapon Panel 2352:101 (506 x 165 design px
	over the board's x 1360-1866, y 873-1038). It has its own binder (PanelRow, the same API as Cards); the Classic and
	Frames looks above are untouched (FinalV4 is the rollback).
	  WeaponName          (D11) the held gun's class in capitals (ASSAULT RIFLE, PISTOL, ...), white @ 80 %, right edge
	                      x 1492.5; it changes at once on a switch (M10); hidden on touch. No tier states (no ShowName)
	  Bracket             the selection bracket (static); hidden on touch with the name
	  Slot1-3             121 px boxes (the taps) at x 1579.5 / 1697.9 / 1816.4, y 944.5
	    Card + CardPose   UIScale 1 held / 0.82 not (M10: 0.12 s Quad Out); the W1 landing at the HUD's Weapons beat
	      SlotFrame, Loaded  the held look (the white frame + glow, the light loaded face), cross-fading with
	      Face (+ Strip)  the idle look (gradient #F5F6F5 -> #C6C5C6, white bottom strip) in 0.08 s Quad Out (M10)
	      Empty (Cut)     (M7) the dark card, at once, while the held gun is empty or reloading; (M8) it recedes from the
	                      bottom up over the reload (the store's ReloadEndsAt, linear); (D8) a switch cancels the reload,
	                      so an empty gun's card stays dark in the holster and reloads once it is back in hand
	      Flash           (W6) a refused switch flashes it red (and shakes the card)
	      Render          (D12) the live 3-D gun with its skin over the live soft shadow; (M7) grey while the card is dark
	                      (GunGhost: a lit white copy, 45 % see-through, instead of the gun); (M9) when the reload ends a
	                      flat grey silhouette holds 0.12 s, then fades in 0.5 s Quad Out over the gun
	    Badge (Key)       the slot's key under the card, not scaled with it: 1 / 2 / 3, the d-pad arrows on a gamepad
	                      (W9 flip); hidden on touch, where a tap on a card picks it
	No ammo count and no badge numbers (round 3: the ammo is the crosshair bar).
]]

local BLACK = Color3.new(0, 0, 0)

Cards.Panel = {
	W = 506, -- GunSlots, design px
	H = 165,
	Card = 121, -- a card's box
	IdleScale = 0.82, -- (M10) a card that isn't held
	ScaleTime = 0.12, -- (M10) s, Quad Out
	FadeTime = 0.08, -- (M10) the held look's cross-fade, Quad Out
	NameAlpha = 0.8, -- the name: white @ 80 %
	GreyAlpha = 0.45, -- (M7) the grey gun's see-through
	GreyAmbient = Color3.fromRGB(196, 198, 204), -- (M7) the grey copy's ambient light (a light, shaded gun)
	GhostHold = 0.12, -- (M9) s
	GhostFade = 0.5, -- (M9) s, Quad Out
	-- (M9) the silhouette: the video (2:07.2) draws it as a flat mid grey over the light card
	GhostColor = Color3.fromRGB(146, 146, 146),
	DoneSlack = 0.15, -- s: a reload that stops this close to ReloadEndsAt has finished (the live W4 rule)
	StaleCount = 0.4, -- s after a finished reload while Ammo 0 is still the old count (GameplayScreen's 0.4 s)
	CutTop = 0.02, -- the dark card's drawn top and bottom in its picture (rows 4 / 195 of 200)
	CutBottom = 0.975,
	-- (D12) the gun's box on a card (px of the 121 card): cx, cy, w, h, rotation. GunSlots attributes GunPanel (Vector3
	-- cx, cy, rotation) and GunPanelSize (Vector2 w, h) win
	Gun = { 60.5, 52, 108, 74, -6 },
	Shadow = true, -- the live cards' soft drop shadow under the gun
	IdleGunFade = 0, -- the guns of the cards that aren't held stay solid (the board)
	BadgeColor = Color3.fromHex("#2b3348"),
	FlashAlpha = 0.55, -- (W6) the red flash at its strongest
	HeldZ = 4, -- the held card draws over its neighbours (its glow)
	-- (D11) the class names; the lobby's WeaponsModel.Classes wins when it loads
	Classes = {
		InkAK = "Assault Rifle",
		InkBurstRifle = "Burst Rifle",
		InkShotgun = "Shotgun",
		InkSniper = "Sniper",
		InkPistol = "Pistol",
		InkGrenade = "Grenade",
		InkRPG = "Launcher",
	} :: { [string]: string },
}

-- the lobby's class table (LobbyController.WeaponsModel.Classes), loaded on first use; false = not there
local classTable: any = nil
local function classes(): any
	if classTable == nil then
		classTable = false
		local here: Instance? = script
		while here ~= nil and here.Name ~= "Controllers" do
			here = here.Parent
		end
		local lobby = if here ~= nil then here:FindFirstChild("LobbyController") else nil
		local module = if lobby ~= nil then lobby:FindFirstChild("WeaponsModel") else nil
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, value = pcall(require, module)
			if ok and type(value) == "table" and type(value.Classes) == "table" then
				classTable = value.Classes
			end
		end
	end
	return classTable
end

-- (D11) a gun's name on the panel: its class in capitals ("ASSAULT RIFLE"), else its item name in capitals
function Cards.className(itemId: string?, itemName: string?): string
	if itemId == nil or itemId == "" then
		return ""
	end
	local found = classes()
	local class = if found then found[itemId] else nil
	if type(class) ~= "string" or class == "" or class == "Special" then
		class = Cards.Panel.Classes[itemId]
	end
	if type(class) == "string" and class ~= "" then
		return string.upper(class)
	end
	return string.upper(if itemName ~= nil and itemName ~= "" then itemName else itemId)
end
-- (M8) where the dark card is cut (0 its box's top .. 1 its bottom) at reload progress p: 0 all of it .. 1 none
function Cards.panelCut(p: number): number
	local P = Cards.Panel
	return P.CutTop + (P.CutBottom - P.CutTop) * (1 - clamp(p, 0, 1))
end
-- the Cut gradient for a cut at e (Rotation 90: 0 is the top): opaque above it, clear below
function Cards.cutSequence(e: number): NumberSequence
	local at = clamp(e, 0.002, 0.998)
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(at - 0.001, 0),
		NumberSequenceKeypoint.new(at, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
end
-- Quad Out from `from` to `to` over dur s, t s in
function Cards.quadOut(t: number, dur: number, from: number, to: number): number
	local u = clamp(t / math.max(dur, 1e-6), 0, 1)
	return from + (to - from) * (1 - (1 - u) * (1 - u))
end
-- (M9) the reload-done silhouette's transparency `age` s after the reload ended (1: not shown)
function Cards.ghostAlpha(age: number): number
	local P = Cards.Panel
	if age < 0 or age >= P.GhostHold + P.GhostFade then
		return 1
	end
	if age < P.GhostHold then
		return 0
	end
	return Cards.quadOut(age - P.GhostHold, P.GhostFade, 0, 1)
end

-- a value easing (Quad Out) toward its target; a new target starts from where it is
type Tween = { From: number, To: number, At: number, Time: number }
local function tweenValue(tw: Tween, now: number): number
	return Cards.quadOut(now - tw.At, tw.Time, tw.From, tw.To)
end
local function tweenTo(tw: Tween, to: number, now: number, snap: boolean)
	if snap then
		tw.From, tw.To, tw.At = to, to, -math.huge
	elseif tw.To ~= to then
		tw.From, tw.To, tw.At = tweenValue(tw, now), to, now
	end
end
-- a look's parts shown at `alpha` (hidden when it is gone)
local function showFade(list: { Fade }, alpha: number)
	for _, f in list do
		setVisible(f.Part :: GuiObject, alpha > 0.002)
	end
	if alpha > 0.002 then
		fade(list, alpha)
	end
end

type PanelCard = {
	Index: number,
	Button: GuiButton,
	Card: GuiObject,
	Home: UDim2,
	Pose: UIScale,
	HeldLook: { Fade }, -- SlotFrame + Loaded
	IdleLook: { Fade }, -- Face + Strip
	Empty: ImageLabel?,
	Cut: UIGradient?,
	CutShown: number,
	Flash: GuiObject?,
	Render: ImageLabel?,
	Badge: GuiObject?,
	BadgeSize: Vector2,
	BadgePose: UIScale?,
	Key: TextLabel?,
	BadgeText: string,
	BadgeK: number, -- (W6) the red share last painted on it
	Scale: Tween,
	Blend: Tween, -- 0 the idle look .. 1 the held look
	Drawn: boolean,
	Item: string?,
	Skin: string?,
	GunKey: string,
	GunView: ViewportFrame?,
	ShadowView: ViewportFrame?,
	ShadowCam: Camera?,
	Ghost: ViewportFrame?,
	GhostCam: Camera?,
	GhostFlat: boolean?,
	Dark: boolean, -- (M7 / D8) the dark card + the grey gun
	Ammo: number?, -- its magazine as last seen in hand
	Mag: number?,
	DoneAt: number, -- (M9)
	RefusedAt: number, -- (W6)
}

-- (M7 / M9) a white copy of the mounted gun in its own view (GunGhost) over it: lit grey while the card is dark, a flat
-- silhouette when the reload ends; its camera follows the gun's
local GHOST_DROP = { "SurfaceAppearance", "Decal", "Highlight", "ParticleEmitter", "Beam", "Trail", "Light", "Fire", "Smoke", "Sparkles" }
local function ghostOf(render: ImageLabel, view: ViewportFrame?): (ViewportFrame?, Camera?)
	local old = render:FindFirstChild("GunGhost")
	if old ~= nil then
		old:Destroy()
	end
	local model = if view ~= nil then view:FindFirstChildWhichIsA("Model") else nil
	if view == nil or model == nil then
		return nil, nil
	end
	local ghost = Instance.new("ViewportFrame")
	ghost.Name = "GunGhost"
	ghost.BackgroundTransparency = 1
	ghost.BorderSizePixel = 0
	ghost.AnchorPoint = view.AnchorPoint
	ghost.Size = view.Size
	ghost.Position = view.Position
	ghost.ZIndex = view.ZIndex + 1
	ghost.LightDirection = view.LightDirection
	ghost.ImageTransparency = 1
	ghost.Visible = false
	ghost.Active = false
	local camera = Instance.new("Camera")
	local main = view.CurrentCamera
	camera.FieldOfView = if main ~= nil then main.FieldOfView else 30
	if main ~= nil then
		camera.CFrame = main.CFrame
	end
	camera.Parent = ghost
	ghost.CurrentCamera = camera
	local copy = model:Clone()
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			d.Color = WHITE
			d.Material = Enum.Material.SmoothPlastic
			d.Reflectance = 0
			if d:IsA("MeshPart") then
				pcall(function()
					(d :: MeshPart).TextureID = ""
				end)
			end
		elseif d:IsA("SpecialMesh") then
			d.TextureId = ""
			d.VertexColor = Vector3.one
		else
			for _, class in GHOST_DROP do
				if d:IsA(class) then
					d:Destroy()
					break
				end
			end
		end
	end
	copy.Parent = ghost
	mark(ghost)
	ghost.Parent = render
	return ghost, camera
end

-- the gun's box on a card (card px), the attributes winning
local function panelGunBox(root: Instance): { number }
	local base = Cards.Panel.Gun
	local box = { base[1], base[2], base[3], base[4], base[5] }
	local at = root:GetAttribute("GunPanel")
	if typeof(at) == "Vector3" then
		box[1], box[2], box[5] = at.X, at.Y, at.Z
	end
	local size = root:GetAttribute("GunPanelSize")
	if typeof(size) == "Vector2" then
		box[3], box[4] = size.X, size.Y
	end
	return box
end

local function panelCard(button: GuiButton, index: number): PanelCard?
	local card = button:FindFirstChild("Card")
	if card == nil or not card:IsA("GuiObject") then
		return nil
	end
	-- the looks' parts are drawn opaque: their rest transparency is 0 (not read back: a bind during a fade reads ~1)
	local heldLook: { Fade } = {}
	for _, name in { "SlotFrame", "Loaded" } do
		local part = card:FindFirstChild(name)
		if part ~= nil and part:IsA("ImageLabel") then
			table.insert(heldLook, { Part = part, Prop = "ImageTransparency", Base = 0 })
		end
	end
	local idleLook: { Fade } = {}
	local face = card:FindFirstChild("Face")
	if face ~= nil and face:IsA("GuiObject") then
		table.insert(idleLook, { Part = face, Prop = "BackgroundTransparency", Base = 0 })
		local strip = face:FindFirstChild("Strip")
		if strip ~= nil and strip:IsA("GuiObject") then
			table.insert(idleLook, { Part = strip, Prop = "BackgroundTransparency", Base = 0 })
		end
	end
	local empty = card:FindFirstChild("Empty")
	local cut = if empty ~= nil then empty:FindFirstChild("Cut") else nil
	local flash = card:FindFirstChild("Flash")
	local render = card:FindFirstChild("Render")
	local badge = button:FindFirstChild("Badge")
	local key = if badge ~= nil then badge:FindFirstChild("Key") else nil
	local badgeGui: GuiObject? = if badge ~= nil and badge:IsA("GuiObject") then badge else nil
	return {
		Index = index,
		Button = button,
		Card = card,
		Home = card.Position,
		Pose = uiScale(card, "CardPose"),
		HeldLook = heldLook,
		IdleLook = idleLook,
		Empty = if empty ~= nil and empty:IsA("ImageLabel") then empty else nil,
		Cut = if cut ~= nil and cut:IsA("UIGradient") then cut else nil,
		CutShown = -1,
		Flash = if flash ~= nil and flash:IsA("GuiObject") then flash else nil,
		Render = if render ~= nil and render:IsA("ImageLabel") then render else nil,
		Badge = badgeGui,
		BadgeSize = if badgeGui ~= nil then Vector2.new(badgeGui.Size.X.Scale, badgeGui.Size.Y.Scale) else Vector2.zero,
		BadgePose = if badgeGui ~= nil then uiScale(badgeGui, "CardPose") else nil,
		Key = if key ~= nil and key:IsA("TextLabel") then key else nil,
		BadgeText = "",
		BadgeK = -1,
		Scale = { From = 1, To = 1, At = -math.huge, Time = Cards.Panel.ScaleTime },
		Blend = { From = 0, To = 0, At = -math.huge, Time = Cards.Panel.FadeTime },
		Drawn = false,
		Item = nil,
		Skin = nil,
		GunKey = "",
		GunView = nil,
		ShadowView = nil,
		ShadowCam = nil,
		Ghost = nil,
		GhostCam = nil,
		GhostFlat = nil,
		Dark = false,
		Ammo = nil,
		Mag = nil,
		DoneAt = -math.huge,
		RefusedAt = -math.huge,
	}
end

local PanelRow = {}
PanelRow.__index = PanelRow

-- Cards.new's answer on a GunSlots with CardLook = "Showcase": nil without three Slot cards that have a Card
function Cards._panelNew(ctx: Context): any
	local root = ctx.Root
	local cards: { PanelCard } = {}
	for index = 1, 3 do
		local button = root:FindFirstChild("Slot" .. index)
		if button == nil or not button:IsA("GuiButton") then
			return nil
		end
		local card = panelCard(button, index)
		if card == nil then
			return nil
		end
		table.insert(cards, card)
	end
	local name = ctx.Name
	local bracket = root:FindFirstChild("Bracket")
	local self: any = setmetatable({
		_root = root,
		_home = root.Position,
		_name = if name ~= nil and name:IsA("TextLabel") then name else nil,
		_bracket = if bracket ~= nil and bracket:IsA("GuiObject") then bracket else nil,
		-- the cards' centre across the box (scale): on touch it goes on TouchSlots
		_centre = (cards[1].Button.Position.X.Scale + cards[3].Button.Position.X.Scale) / 2,
		_motion = ctx.Motion,
		_input = ctx.Input,
		_lib = ctx.Lib,
		_cards = cards,
		_connections = {},
		_entry = nil,
		_now = 0,
		_held = nil,
		_reload = nil,
		_device = nil,
		_pad = false,
		_padAt = -math.huge,
		_nameText = "",
		_inspect = {},
	}, PanelRow)
	-- a tap on a card asks the game for its slot (W6 when it can't switch)
	local lib = self._lib
	for _, card in cards do
		if lib ~= nil and type(lib.Button) == "function" then
			lib.Button(card.Button, function()
				if lib.Act ~= nil then
					lib.Act("Slot", card.Index)
				end
				self:Pressed(card.Index, self._now)
			end)
		end
	end
	-- (W6) the slot keys
	local input = self._input
	local signal = if input ~= nil then (input :: any).SlotPressed else nil
	if signal ~= nil and type(signal) == "table" and type(signal.Connect) == "function" then
		local ok, connection = pcall(function()
			return signal:Connect(function(index: number)
				self:Pressed(index, self._now)
			end)
		end)
		if ok and connection ~= nil then
			table.insert(self._connections, connection)
		end
	end
	return self
end

-- (D12) the slot's gun with its skin (Cards._gun: the 3-D render over its shadow, WeaponIcon without the lobby), and the
-- GunGhost copy for M7 / M9
function PanelRow._gun(self: any, card: PanelCard, item: string?, skin: string?)
	local before = card.GunKey
	local mount: any = Cards._gun
	mount(self, card, item, skin)
	local render = card.Render
	if card.GunKey == before or render == nil then
		return
	end
	if not Cards.Panel.Shadow and card.ShadowView ~= nil then
		(card.ShadowView :: ViewportFrame):Destroy()
		card.ShadowView, card.ShadowCam = nil, nil
	end
	card.Ghost, card.GhostCam = ghostOf(render, card.GunView)
	card.GhostFlat = nil
end

-- the state behind the looks: the held card (M10), each slot's gun, the held gun's count and reload (M7-M9, D8)
function PanelRow._track(self: any, entry: any, now: number, serverNow: number)
	local P = Cards.Panel
	local lib = self._lib
	local cards: { PanelCard } = self._cards
	-- splatted: every gun comes back full at the respawn
	local alive = entry.Alive ~= false
	if not alive then
		for _, card in cards do
			card.Dark, card.Ammo, card.Mag = false, nil, nil
		end
		self._reload = nil
	end
	-- (M10) the held slot: the new card grows and takes the held look, the old one shrinks. (D8) the switch cancelled
	-- the old gun's reload: its card stays dark only if its magazine is empty
	local held = entry.ActiveSlot or 1
	if held ~= self._held then
		local first = self._held == nil
		local old: PanelCard? = if self._held ~= nil then cards[self._held] else nil
		if old ~= nil then
			local mag, ammo = old.Mag, old.Ammo
			old.Dark = mag ~= nil and ammo ~= nil and mag > 0 and ammo <= 0
		end
		self._held = held
		self._reload = nil
		for _, card in cards do
			local on = card.Index == held
			tweenTo(card.Scale, if on then 1 else P.IdleScale, now, first)
			tweenTo(card.Blend, if on then 1 else 0, now, first)
		end
	end
	-- each slot's gun and skin; another gun in a slot is a full one
	for _, card in cards do
		local item = lib.SlotWeapon(entry, card.Index)
		local skin = if type(entry.Skins) == "table" then entry.Skins[card.Index] else nil
		if skin == "" then
			skin = nil
		end
		if not card.Drawn or item ~= card.Item or skin ~= card.Skin then
			if card.Drawn and item ~= card.Item then
				card.Dark, card.Ammo, card.Mag = false, nil, nil
			end
			card.Drawn = true
			card.Item, card.Skin = item, skin
			self:_gun(card, item, skin)
		end
	end
	local card: PanelCard? = cards[held]
	if card == nil or not alive then
		return
	end
	-- (M8 / M9) the held gun's reload, from the store (server times); done when it stops at ReloadEndsAt
	local ends = entry.ReloadEndsAt
	local reloading = entry.Reloading == true and type(ends) == "number"
	if reloading then
		local r = self._reload
		if r == nil or r.Ends ~= ends or r.Slot ~= held then
			self._reload = { Slot = held, Seen = serverNow, Ends = ends }
		end
	elseif self._reload ~= nil then
		local r = self._reload
		if r.Slot == held and serverNow >= r.Ends - P.DoneSlack then
			card.DoneAt = now
			card.Ammo = nil -- the full count is on its way
		end
		self._reload = nil
	end
	-- (M7) its count: an empty magazine darkens the card at once (a 0 just after a finished reload is the old count)
	local mag, ammo = entry.MagSize, entry.Ammo
	local magazine = type(mag) == "number" and mag > 0 and type(ammo) == "number"
	local stale = now - card.DoneAt < P.StaleCount
	local empty = false
	if magazine then
		if ammo > 0 or not stale then
			card.Mag, card.Ammo = mag, ammo
		end
		empty = ammo <= 0 and not stale
	end
	card.Dark = reloading or empty
end

-- (D12, M7, M9) a card's gun this frame; returns the GunGhost's transparency (1: not shown)
function PanelRow._drawGun(self: any, card: PanelCard, box: { number }, now: number): number
	local P = Cards.Panel
	local render = card.Render
	if render == nil then
		return 1
	end
	setPos(render, box[1] / P.Card, box[2] / P.Card)
	setSize(render, box[3] / P.Card, box[4] / P.Card)
	setRotation(render, box[5])
	setVisible(render, card.Item ~= nil)
	local grey = card.Dark
	local ghostT = if grey then P.GreyAlpha else Cards.ghostAlpha(now - card.DoneAt)
	local view = card.GunView
	if view ~= nil then
		local idle = P.IdleGunFade * (1 - tweenValue(card.Blend, now))
		local t = if grey then 1 else idle
		if math.abs(view.ImageTransparency - t) > 1e-3 then
			view.ImageTransparency = t
		end
		local shadow = card.ShadowView
		if shadow ~= nil then
			local st = if grey then 1 else 1 - (1 - Cards.ShadowTransparency) * (1 - idle)
			if math.abs(shadow.ImageTransparency - st) > 1e-3 then
				shadow.ImageTransparency = st
			end
		end
		-- the shadow's and the ghost's cameras follow the gun's (WeaponModels refits it when the box resizes)
		local cam = view.CurrentCamera
		if cam ~= nil then
			local sc, gc = card.ShadowCam, card.GhostCam
			if sc ~= nil and sc.CFrame ~= cam.CFrame then
				sc.CFrame = cam.CFrame
			end
			if gc ~= nil and gc.CFrame ~= cam.CFrame then
				gc.CFrame = cam.CFrame
			end
		end
	elseif render.Image ~= "" then
		-- a flat WeaponIcon picture (no 3-D renderer): only see-through while the card is dark
		local t = if grey then P.GreyAlpha else 0
		if math.abs(render.ImageTransparency - t) > 1e-3 then
			render.ImageTransparency = t
		end
	end
	local ghost = card.Ghost
	if ghost ~= nil then
		local on = ghostT < 0.999 and card.Item ~= nil
		setVisible(ghost, on)
		if on then
			local flat = not grey
			if card.GhostFlat ~= flat then
				card.GhostFlat = flat
				ghost.Ambient = if flat then WHITE else P.GreyAmbient
				ghost.LightColor = if flat then BLACK else WHITE
				ghost.ImageColor3 = if flat then P.GhostColor else WHITE
			end
			if math.abs(ghost.ImageTransparency - ghostT) > 1e-3 then
				ghost.ImageTransparency = ghostT
			end
		end
	end
	return ghostT
end

-- a card's key badge this frame (W1 pop, W9 flip, W6 red); returns its text
function PanelRow._drawBadge(self: any, card: PanelCard, ci: number, L: number, now: number, device: string, touch: boolean): string
	local badge = card.Badge
	if badge == nil then
		return ""
	end
	local lib = self._lib
	local i = card.Index
	local key = lib.KeyText("Slot" .. i, device)
	local pf = now - self._padAt
	local flipping = pf >= 0 and pf < Cards.PadFlip
	-- mid-flip the old text shows until half way
	local show = if flipping and pf < Cards.PadFlip / 2 then lib.KeyText("Slot" .. i, if self._pad then "KeyboardMouse" else "Gamepad") else key
	local text = Cards.badgeText(show)
	if text ~= card.BadgeText then
		card.BadgeText = text
		if card.Key ~= nil then
			card.Key.Text = text
		end
	end
	setVisible(badge, not touch and key ~= "")
	setScale(card.BadgePose, if ci <= 0.1 * L then 0 else Cards.pop(ci - 0.1 * L, 0.25 * L, 0, 1.2))
	local bflip = if flipping then math.abs(math.cos(math.pi * pf / Cards.PadFlip)) else 1
	setSize(badge, card.BadgeSize.X, card.BadgeSize.Y * math.max(bflip, 0.02))
	local rf = now - card.RefusedAt
	local k = if rf > 0 and rf < Cards.FlashLength then 0.8 * (1 - rf / Cards.FlashLength) else 0
	if k ~= card.BadgeK then
		card.BadgeK = k
		badge.BackgroundColor3 = Cards.Panel.BadgeColor:Lerp(RED, k)
	end
	return text
end

-- (D11, M10) the name: the held gun's class, changed at once; (W1) it comes in after the cards (not again on a respawn).
-- The bracket comes with it; both are hidden on touch
function PanelRow._drawName(self: any, beat: number, L: number, reland: boolean, touch: boolean)
	local lib = self._lib
	local card: PanelCard? = self._cards[self._held]
	local item = if card ~= nil then card.Item else nil
	local text = if item ~= nil then Cards.className(item, lib.ItemName(item)) else ""
	self._nameText = text
	local ni = beat - Cards.NameAt * L
	local alpha = if reland or ni >= 0.08 then 1 elseif ni <= 0 then 0 else ni / 0.08
	local name = self._name
	if name ~= nil then
		if name.Text ~= text then
			name.Text = text
		end
		setVisible(name, not touch and text ~= "")
		local t = 1 - Cards.Panel.NameAlpha * alpha
		if math.abs(name.TextTransparency - t) > 1e-3 then
			name.TextTransparency = t
		end
	end
	local bracket = self._bracket
	if bracket ~= nil then
		setVisible(bracket, not touch and alpha > 0)
		if bracket:IsA("ImageLabel") and math.abs(bracket.ImageTransparency - (1 - alpha)) > 1e-3 then
			bracket.ImageTransparency = 1 - alpha
		end
	end
end

function PanelRow.Step(self: any, frame: FrameInfo, now: number, entry: any)
	self._now = now
	local P = Cards.Panel
	local lib = self._lib
	local device = frame.Device
	local touch = device == "Touch"
	local root = self._root
	-- the panel's spot: its own; on touch the live bottom-centre row (TouchSlots), the cards themselves centred on it
	local spot = self._home
	if touch and lib.TouchSlots ~= nil then
		local t = lib.TouchSlots :: UDim2
		local shift = (self._centre - 0.5) * root.AbsoluteSize.X
		spot = UDim2.new(t.X.Scale, t.X.Offset - math.floor(shift + 0.5), t.Y.Scale, t.Y.Offset)
	end
	if root.Position ~= spot then
		root.Position = spot
	end
	if entry == nil then
		return
	end
	self._entry = entry
	-- (W9) the badges flip when the gamepad comes or goes
	local pad = device == "Gamepad"
	if self._device ~= nil and pad ~= self._pad then
		self._padAt = now
	end
	self._pad = pad
	self._device = device
	local serverNow = frame.ServerNow
	self:_track(entry, now, serverNow)
	local beat, L, reland = Cards._beat(self, now)
	local held = self._held
	local r = self._reload
	local box = panelGunBox(root)
	local weapons, skins, scales, blends, darks, recede, ghosts, badges = {}, {}, {}, {}, {}, {}, {}, {}
	for _, card in self._cards :: { PanelCard } do
		local i = card.Index
		local isHeld = i == held
		-- (W1 / W7) its landing at the HUD's Weapons beat
		local ci = beat - (i - 1) * Cards.Stagger * L
		local intro = Cards.pop(ci, Cards.PopLength * L, 0, 1.12)
		local rise = if ci <= 0 then Cards.Rise else Cards.Rise * (1 - outCubic(u01(ci, Cards.PopLength * L)))
		setVisible(card.Button, ci > 0)
		-- (M10) its size and its look; (W6) the shake
		local s = tweenValue(card.Scale, now)
		local a = tweenValue(card.Blend, now)
		setScale(card.Pose, s * intro)
		local rf = now - card.RefusedAt
		local dx = Cards.shake(rf, Cards.ShakeLength, 3)
		setPos(card.Card, card.Home.X.Scale + dx / P.Card, card.Home.Y.Scale + rise / P.Card)
		local z = if isHeld then P.HeldZ else i
		if card.Button.ZIndex ~= z then
			card.Button.ZIndex = z
		end
		showFade(card.HeldLook, a)
		showFade(card.IdleLook, 1 - a)
		local flash = card.Flash
		if flash ~= nil then
			local k = if rf > 0 and rf < Cards.FlashLength then P.FlashAlpha * (1 - rf / Cards.FlashLength) else 0
			setVisible(flash, k > 0)
			if k > 0 and math.abs(flash.BackgroundTransparency - (1 - k)) > 1e-3 then
				flash.BackgroundTransparency = 1 - k
			end
		end
		-- (M7 / M8 / D8) the dark card, receding while the held gun reloads
		local p = 0
		local empty = card.Empty
		if empty ~= nil then
			setVisible(empty, card.Dark)
			if card.Dark then
				if isHeld and r ~= nil and r.Slot == i then
					p = clamp((serverNow - r.Seen) / math.max(r.Ends - r.Seen, 1e-3), 0, 1)
				end
				local e = Cards.panelCut(p)
				local cut = card.Cut
				if cut ~= nil and math.abs(card.CutShown - e) > 1e-4 then
					card.CutShown = e
					cut.Transparency = Cards.cutSequence(e)
				end
				if empty.ImageTransparency ~= 0 then
					empty.ImageTransparency = 0
				end
			end
		end
		ghosts[i] = self:_drawGun(card, box, now)
		badges[i] = self:_drawBadge(card, ci, L, now, device, touch)
		weapons[i], skins[i], scales[i], blends[i], darks[i], recede[i] = card.Item, card.Skin, s, a, card.Dark, p
	end
	self:_drawName(beat, L, reland, touch)
	self._inspect = {
		Style = "Cards",
		Look = "Showcase",
		Held = held,
		Weapons = weapons,
		Skins = skins,
		Scales = scales,
		Blends = blends,
		Dark = darks,
		Recede = recede,
		Ghost = ghosts,
		Badges = badges,
		Name = self._nameText,
		Reloading = r ~= nil,
		Beat = beat,
	}
end

-- a slot key or a tap: refused (W6) when the game can't switch to it (an empty slot, or splatted)
function PanelRow.Pressed(self: any, index: number, now: number?)
	local entry = self._entry
	if entry == nil or type(index) ~= "number" then
		return
	end
	if index == (entry.ActiveSlot or 1) then
		return
	end
	local item = self._lib.SlotWeapon(entry, index)
	if item == nil or entry.Alive == false then
		self:Refused(index, now)
	end
end

function PanelRow.Refused(self: any, index: number, now: number?)
	local card: PanelCard? = self._cards[index]
	if card == nil then
		return
	end
	card.RefusedAt = now or self._now
	local lib = self._lib
	if lib.Sound ~= nil then
		pcall(lib.Sound, "Error")
	end
end

function PanelRow.Reset(self: any)
	for _, card in self._cards :: { PanelCard } do
		card.Drawn = false
		card.Dark, card.Ammo, card.Mag = false, nil, nil
		card.DoneAt, card.RefusedAt = -math.huge, -math.huge
	end
	self._held = nil
	self._reload = nil
	self._entry = nil
end

function PanelRow.Inspect(self: any): { [string]: any }
	return table.clone(self._inspect)
end

function PanelRow.Destroy(self: any)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	local lib = self._lib
	local loaded = weaponModels()
	for _, card in self._cards :: { PanelCard } do
		local render = card.Render
		if render ~= nil then
			if loaded ~= nil and type(loaded.icon) == "function" then
				pcall(loaded.icon, render, nil)
			end
			if lib ~= nil and lib.WeaponIcon ~= nil then
				pcall(lib.WeaponIcon.Clear, render)
			end
			for _, name in { "GunShadow", "GunGhost" } do
				local extra = render:FindFirstChild(name)
				if extra ~= nil then
					extra:Destroy()
				end
			end
		end
		card.GunView, card.ShadowView, card.ShadowCam, card.Ghost, card.GhostCam = nil, nil, nil, nil, nil
		card.GunKey = ""
	end
end

return Cards
