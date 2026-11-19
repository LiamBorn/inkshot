"""2026-11-09 GameplayShowcase: the Frames cards with the Figma Weapon Cards 1905:136 art: sunburst + checker overlay, tier-tinted corner
accent, sparkles, and their effects. pull/Cards.lua -> code/Cards.lua"""
import sys; sys.path.insert(0, __file__.rsplit("/", 1)[0])
from hunks_lib import apply
HUNKS = [
("""	No CardLook (or "Classic"): the 2026-10-19 look, as before; the rollback template has none.
""", """	No CardLook (or "Classic"): the 2026-10-19 look, as before; the rollback template has none.

	(2026-11-09, user: "Look "GameplayShowcase" and reimport & implement 1. Weapon Cards", "Tween, Animate, and add effects to these
	frames"; record reference/gameplay_showcase/build/CHANGES.md) A Frames face that carries CornerBand wears the GameplayShowcase art
	(Figma Weapon Cards 1905:136): Texture = the sunburst + checker overlay, TextureShade = the darker rays only Common's light top
	gets, CornerBand / CornerTri = the corner accent in the tier's tints (Cards.Showcase.Tiers), Sparkle1-4 = soft glints. Same
	card, same sizes, every motion above. On top of them (stepFaceFx):
	  X1  selected: the overlay flashes (x2.8 of its drawn strength, 0.5 s), the corner accent grows out of the card's corner
	      (outBack 0.28 s), the sparkles burst (x2.2, 0.45 s)
	  X2  held: the overlay swells gently (+35 %, 2.6 s) and the sparkles twinkle; the other cards' sparkles twinkle faintly
	  X3  a finished reload flashes the overlay again
"""),
("""-- the look a GunSlots asks for: "Frames", else "Classic"
""", """-- (2026-11-09) the GameplayShowcase faces (Figma Weapon Cards 1905:136, Weapon Selectors · Rarities 1898:162): each tier's corner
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
-- the look a GunSlots asks for: "Frames", else "Classic"
"""),
("""type Card = {
	Index: number,
""", """-- (2026-11-09) a GameplayShowcase face's own parts and their rest boxes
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
"""),
("""local function bindCard(button: GuiButton, index: number, look: string): Card?
""", """-- (2026-11-09) a GameplayShowcase face's parts; nil on any other face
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
"""),
("""	local card: Card = {
		Index = index,
""", """	local sqFx, heldFx = faceFx(face), faceFx(held)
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
"""),
("""		SquareFade = fadeList(square, { Sheen = true, Flash = true }),
""", """		SquareFade = fadeList(square, sqSkip),
"""),
("""		HeldFade = fadeList(held, { Sheen = true, Flash = true, BandFill = true }),
""", """		HeldFade = fadeList(held, heldSkip),
"""),
("""			local stroke = label:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil then
				stroke.Color = back
			end
		end
		return
	end
	local p = Cards.paint(tier)
""", """			local stroke = label:FindFirstChildOfClass("UIStroke")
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
"""),
("""-- the gun's soft drop shadow: a dark copy of the mounted model in its own ViewportFrame, a few px down-right (behind the
""", """-- (2026-11-09, X1-X3) one GameplayShowcase face this frame: `alpha` how much of it shows (the cross-fade), `held` it's the held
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
"""),
("""		setScale(card.HeldPose, lerp(0.92, 1, a) * snap)
""", """		setScale(card.HeldPose, lerp(0.92, 1, a) * snap)
		-- (2026-11-09, X1-X3) the GameplayShowcase faces
		if card.SqFx ~= nil or card.HeldFx ~= nil then
			local flashAge = if isNew then st else math.huge
			if isNew and self._reloadDoneSlot == i and reloadEnd >= 0 and reloadEnd < flashAge then
				flashAge = reloadEnd
			end
			stepFaceFx(card.SqFx, now, 1 - a, false, i, math.huge, math.huge)
			stepFaceFx(card.HeldFx, now, a, true, i, flashAge, if isNew then st else math.huge)
		end
"""),
("""		Look = self._look, -- (2026-11-07)
""", """		Look = self._look, -- (2026-11-07)
		Showcase = self._cards[1] ~= nil and self._cards[1].SqFx ~= nil, -- (2026-11-09)
"""),
]
apply("Cards.lua", HUNKS)
