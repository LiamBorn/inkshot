--!strict
--[[
	ShopMotion — every time, easing, distance and switch of the FinalShop screen in one place (reference/shop/PLAN.md §5,
	M1-M12, E1-E13, I1-I14; the numbers are the preview's, reference/shop/preview/shop.js, which the user approved in the
	videos). User request 2026-11-04: "Look at the entire plan and implement it into Studio ... Make sure all the features
	that are from the plan are working with Studio". Read by ShopFinal (the binder), ShopLayout and ShopInk.

	Data: ShopMotion.T.<Moment>.<Part> = { Time, Style, Dir, Delay?, Stagger?, From?, To?, Peak?, ... } (seconds,
	Enum.EasingStyle / EasingDirection names). Delays count from the moment's start; M1's start is the open wipe's
	OnReveal + T.Open.Start. Distances are design px of the 1920 x 1080 board (multiply by the board's scale).
	Helpers (as SettingsMotion):
	  ShopMotion.info(spec, delayExtra?) -> TweenInfo
	  ShopMotion.tween(object, spec, goal, delayExtra?) -> Tween      (created and played)
	  ShopMotion.ease(spec, alpha) -> number                           (Step-driven motion: TweenService:GetValue)
	  ShopMotion.at(spec, elapsed, index?, delayExtra?) -> number 0..1 (eased progress of a staggered part)
	  ShopMotion.bump(q) -> number                                     (sin(pi q): 0 -> 1 -> 0, for pops)
	  ShopMotion.pop(spec, elapsed, delayExtra?) -> number             (the UIScale of a pop: 1 + (Peak - 1) * bump)
	  ShopMotion.switch(gui, name) -> any                              (the gui attribute, else the module default)
	  ShopMotion.Fade                                                  (UIController.UI.Fade, nil if it can't be found)
	  ShopMotion.C                                                     (the design's colours)
	Nothing here runs by itself: no connections, no loops.
	Owner: lead session "Detailed Shop Plan with videos" (reference/shop/build/lead/CHANGES.md).
]]

local TweenService = game:GetService("TweenService")

export type Spec = {
	Time: number,
	Style: string,
	Dir: string,
	Delay: number?,
	Stagger: number?,
	From: number?,
	To: number?,
	Peak: number?,
	[string]: any,
}

local function s(time: number, style: string, dir: string, extra: { [string]: any }?): Spec
	local spec: { [string]: any } = { Time = time, Style = style, Dir = dir }
	if extra ~= nil then
		for k, v in extra do
			spec[k] = v
		end
	end
	return table.freeze(spec) :: any
end

local ShopMotion = {}

ShopMotion.T = {
	-- M1 open (PLAN §5 M1): starts at the SPAWN wipe's OnReveal + Start; ~0.75 s in all; the Mamba pace (35-50 ms steps)
	Open = {
		Start = 0.05,
		Background = s(0.15, "Quad", "Out"), -- only when no wipe covers the open
		FeaturedSlide = s(0.22, "Cubic", "Out", { From = -70 }), -- px on X
		FeaturedFade = s(0.16, "Quad", "Out"),
		TagFade = s(0.12, "Quad", "Out", { Delay = 0.10 }), -- FEATURED
		TagRise = s(0.15, "Cubic", "Out", { Delay = 0.10, From = -10 }), -- px on Y
		TagScale = s(0.18, "Back", "Out", { Delay = 0.10, From = 0.8 }),
		RarityDelay = 0.19, -- LEGENDARY: the FEATURED tag's three specs with this delay
		TextFade = s(0.15, "Quad", "Out"),
		TextRise = s(0.15, "Cubic", "Out", { From = -10 }),
		TextDelays = table.freeze({ Title = 0.13, Subtitle = 0.16, Includes = 0.22, Timer = 0.25, OldPrice = 0.28 }),
		OldTilt = s(0.22, "Back", "Out", { Delay = 0.28 }), -- E13: Rotation 0 -> -OldPriceTilt (the 3,600 tag tips onto the corner)
		Strike = s(0.18, "Cubic", "Out", { Delay = 0.33 }), -- E4: the strike's Size.X 0 -> 1 from the left
		PriceFade = s(0.12, "Quad", "Out", { Delay = 0.30 }), -- the Featured price
		PriceScale = s(0.22, "Back", "Out", { Delay = 0.30, From = 0.8 }),
		StickerFade = s(0.10, "Quad", "Out", { Delay = 0.38 }), -- -30 %
		StickerScale = s(0.22, "Back", "Out", { Delay = 0.38, From = 0.6 }),
		StickerStamp = 0.44, -- I9 (pink Stamp, size 1.2, hold 0.15, fade 0.30, 5 drops)
		InkPanel = table.freeze({ Delay = 0.02, Gap = 0.05, FitW = 1.07, FitH = 1.06, Hold = 0.25, Fade = 0.40 }), -- I1
		HeaderFade = s(0.15, "Quad", "Out"),
		HeaderSlide = s(0.15, "Cubic", "Out", { From = -30 }), -- px on X
		HeaderDelays = table.freeze({ DailyDeals = 0.08, CurrencyPacks = 0.20 }),
		RefreshFade = s(0.15, "Quad", "Out", { Delay = 0.20 }),
		CardFade = s(0.15, "Quad", "Out", { Stagger = 0.035 }),
		CardRise = s(0.15, "Cubic", "Out", { Stagger = 0.035, From = -14 }), -- px on Y
		CardDelays = table.freeze({ DailyDeals = 0.12, CurrencyPacks = 0.24 }),
		-- the layered card's parts, delays after their card's own start
		FaceSettle = s(0.16, "Cubic", "Out", { Delay = 0.04, From = -4 }), -- the face (-4, -4) -> (0, 0) onto its plate
		ItemFade = s(0.12, "Quad", "Out", { Delay = 0.08 }),
		ItemScale = s(0.20, "Back", "Out", { Delay = 0.08, From = 0.8 }),
		CardTagFade = s(0.10, "Quad", "Out", { Delay = 0.10 }),
		CardTagScale = s(0.18, "Back", "Out", { Delay = 0.10, From = 0.8 }),
		CardPriceScale = s(0.18, "Back", "Out", { Delay = 0.12, From = 0.8 }),
		-- RestSelected only (D7 round 2; off since the user's click rule): the price turns into SelectedBuy on open
		RestSelect = s(0.14, "Back", "Out", { Delay = 0.16, FeaturedDelay = 0.36 }),
		CounterFade = s(0.16, "Quad", "Out", { Stagger = 0.05 }),
		CounterRise = s(0.16, "Cubic", "Out", { Stagger = 0.05, From = -18 }),
		CounterDelay = 0.10, -- coins at +0.10, gems at +0.15
		BackFade = s(0.15, "Quad", "Out", { Delay = 0.30 }),
		BackSlide = s(0.15, "Cubic", "Out", { Delay = 0.30, From = -46 }),
		FocusRing = s(0.12, "Cubic", "Out", { Delay = 0.36 }), -- pad: the ring appears on the Featured price (D14)
	},
	-- M2 hover / pad focus (D25): prices rest flat (D7), so only the card lifts and the price grows
	Hover = {
		Face = s(0.12, "Quad", "Out", { To = -3 }), -- the face lifts off its plate (-3, -3)
		Item = s(0.12, "Quad", "Out", { Rise = -6, Peak = 1.04 }), -- px on Y, UIScale
		Price = s(0.10, "Quad", "Out", { Peak = 1.06 }), -- the price's UIScale
		Button = s(0.10, "Quad", "Out", { Peak = 1.05 }), -- BACK, "+"
		Leave = s(0.12, "Quad", "Out"),
		SelectedTexture = table.freeze({ From = 0.25, To = 0.40 }), -- a selected price's halftone while hovered (I13)
	},
	-- M3 press (every button; touch: on touch-down, M10)
	Press = {
		Down = s(0.06, "Quad", "In", { To = 0.94 }),
		Up = s(0.14, "Back", "Out"),
		Face = s(0.06, "Quad", "In", { To = 3 }), -- D26: the face presses into its plate (+3, +3)
		FaceUp = s(0.14, "Back", "Out"),
		Splat = table.freeze({ Inset = 0.12, Size = 1.7, Drops = 7, PlusSize = 2.2, PlusDrops = 6 }), -- I3 from the left end
	},
	-- the click rule (D7, the user 11-04): the price turns into its SelectedBuy look and stays while Roblox's prompt is open
	Select = {
		Turn = s(0.14, "Back", "Out", { To = -2.15, FeaturedTo = -2 }), -- Rotation (Roblox's sign; Figma +2.15 / +2)
		Face = s(0.10, "Quad", "Out"), -- SelectedFace (halftone baked) cross-fades in
		Unturn = s(0.10, "Quad", "Out"), -- cancel: back to flat
		Dry = s(0.20, "Quad", "In", { To = 0.85 }), -- the price splat dries (UIScale x0.85 + fade)
		PromptDelay = 0.12, -- Roblox's prompt opens this long after the click
		StampDrops = 3,
	},
	-- M4 buy
	Buy = {
		Dim = s(0.12, "Quad", "Out", { To = 0.45 }), -- the label's opacity while the prompt is open
		Undim = s(0.15, "Quad", "Out", { Delay = 0.15 }), -- cancel
		Grant = table.freeze({ Size = 1.8, Drops = 10, DotDrops = 4, DotSize = 1.4 }), -- I5
		After = 0.08, -- what follows the grant starts this long after it
		Owned = s(0.14, "Quad", "Out"), -- D9: the dark face + "✓ OWNED" (#8F8F8F)
		OwnedUnturn = s(0.12, "Quad", "Out"),
		OwnedDry = s(0.30, "Quad", "In"),
		ItemPop = s(0.26, "Quad", "Out", { Peak = 1.10 }), -- a deal's item when it is owned (packs: 0.24)
		PackItemPop = s(0.24, "Quad", "Out", { Peak = 1.10 }),
		Gems = s(0.52, "Cubic", "InOut", { Count = 5, Stagger = 0.04, Peak = 1.35, Lift = 120, Spread = 30, Size = 34 }), -- E6
		CountStep = s(0.16, "Quad", "Out"), -- each gem adds a fifth
		IconBump = s(0.16, "Quad", "Out", { Peak = 1.18 }),
		NumberBump = s(0.16, "Quad", "Out", { Peak = 1.08 }),
		Gain = s(0.90, "Linear", "In", { Rise = -22 }), -- "+500" rises and fades
		PromptTimeout = 60, -- StoreConfig.PromptTimeout: a prompt with no answer is a cancel after this
	},
	-- M5 SOON (a product without an id, D10)
	Soon = s(0.25, "Linear", "In", { Amplitude = 7, Swings = 3 }), -- E5 + a grey flick
	-- M6 timer roll (REFRESH IN each minute, ENDS IN each hour)
	Timer = s(0.18, "Cubic", "Out", { Distance = 26 }),
	-- M7 daily refresh (REFRESH IN reaches 0): each deal flips, 60 ms apart
	Refresh = {
		FlipOut = s(0.09, "Quad", "In", { Stagger = 0.06 }), -- ScaleX 1 -> 0
		FlipIn = s(0.16, "Back", "Out"), -- 0 -> 1 with the new item
		TagPop = s(0.20, "Quad", "Out", { Peak = 1.12 }),
		ItemPop = s(0.24, "Quad", "Out", { Peak = 1.10 }),
		DotDrops = 3, -- I8 (green, size 0.9)
	},
	-- M8 "+" points at CURRENCY PACKS (D11)
	Point = {
		Lead = 0.12, -- board: the header pops this long after the press (touch: Scroll first, then TouchLead)
		TouchLead = 0.50,
		Header = s(0.24, "Quad", "Out", { Peak = 1.10 }),
		HeaderDrops = 6, -- I10
		Prices = s(0.24, "Quad", "Out", { Delay = 0.10, Stagger = 0.05, Peak = 1.08 }),
		Hold = 2.2,
		Dry = s(0.30, "Quad", "In"),
		Scroll = s(0.52, "Cubic", "Out", { Delay = 0.05 }),
	},
	-- M9 close (BACK, B, Backspace): the cards fold up bottom-first, the Featured card last, then the screen fades + shrinks
	Close = {
		Fold = s(0.09, "Quad", "In", { Stagger = 0.02, To = -10 }), -- fade + px on Y
		Gap = 0.04, -- the screen fade starts at Stagger x 7 folds (6 cards + the Featured) + Gap = 0.18 s (the preview's 20 n + 40 ms)
		Screen = s(0.20, "Cubic", "In", { To = 0.985 }), -- fade + UIScale
		Background = s(0.22, "Cubic", "In"),
		Total = 0.40,
	},
	-- M11 touch scroll (momentum; soft ends E8; a thin bar under the row)
	Scroll = s(0.52, "Cubic", "Out", { MaxTime = 0.70 }),
	-- M12 the focus ring (gamepad)
	Focus = s(0.12, "Cubic", "Out", { Ring = 4 }),
	-- E7 a counter's plain count-up (SetCounters outside a gem flight), as HudPolished's SetCurrency
	Counter = s(0.6, "Cubic", "Out"),
	-- the Notice() toast (Common.notice's numbers)
	Toast = { In = s(0.15, "Quad", "Out"), Hold = 2.6, Out = s(0.35, "Quad", "In") },
	-- generic pops (a node's UIScale bump): the preview's popK per part
	Pop = table.freeze({ Default = 1.08, Tag = 1.12, Item = 1.10, Header = 1.10, OldPrice = 1.14, Sticker = 1.14, Time = 0.22 }),
}

-- Switches (PLAN §5a-§5d, D7, D15-D17, D23, D27, D29). A gui attribute of the same name overrides each default.
ShopMotion.InkFx = true -- D15: the ink splats (ShopInk)
ShopMotion.InkSize = 0.6 -- D15: the InkFx size knob (as Settings and Missions)
ShopMotion.InkTimeScale = 4 -- ink runs at a quarter speed; controls stay fast
ShopMotion.Textures = true -- D16: the selected prices' halftone (SelectedFace); false keeps the flat face when selected
ShopMotion.CornerSplats = true -- §5d: the green splats behind and on the frame
ShopMotion.ClickSplatSide = "Left" -- D23: click splats start at the button's left end ("Centre" = the middle)
ShopMotion.SelectSplat = true -- D27: a selected price wears (stamps) its yellow splat
ShopMotion.RestSelected = false -- D7 (the user 11-04): prices rest flat; true = every price rests in SelectedBuy (round 2)
ShopMotion.SelectOn = "Click" -- D7: "Click" = the SelectedBuy look appears on click / tap / A and stays while the prompt is open
ShopMotion.OldPriceTilt = 8 -- D29: the 3,600 tag's turn in Figma degrees (+ = anticlockwise; Roblox Rotation = -OldPriceTilt)
ShopMotion.TagTexture = false -- the FEATURED tag's splat + halftone: removed by the user (11-04); never on unless asked

-- the design's colours (Figma FinalShop 1598:738 + the plan's ink)
ShopMotion.C = table.freeze({
	Purple = Color3.fromHex("c05cff"), -- Base Color
	Yellow = Color3.fromHex("ffc25a"), -- price buttons + the price splat
	Pink = Color3.fromHex("f3496e"), -- FEATURED, -30 %
	Legend = Color3.fromHex("ffc12a"),
	Header = Color3.fromHex("191919"),
	HeaderLabel = Color3.fromHex("ffc24a"),
	Refresh = Color3.fromHex("e2ccff"),
	Sub = Color3.fromHex("cfcfcf"),
	Includes = Color3.fromHex("b4b4b4"),
	Old = Color3.fromHex("8a8a8a"), -- 3,600 + its strike
	Epic = Color3.fromHex("e81ad8"),
	TagYellow = Color3.fromHex("ffc24a"),
	Owned = Color3.fromHex("1b1b1b"),
	OwnedLabel = Color3.fromHex("8f8f8f"),
	SoonLabel = Color3.fromHex("8f8f8f"),
	Black = Color3.fromHex("000000"),
	White = Color3.fromHex("ffffff"),
	-- ink (PLAN §5a)
	Green = Color3.fromHex("49f365"), -- D17
	Dark = Color3.fromHex("1f9c3c"), -- the darker green under the open flash (I1)
	Red = Color3.fromHex("ff3d5e"), -- BACK
	Gold = Color3.fromHex("ffc83d"), -- coins
	Blue = Color3.fromHex("3aa8ff"), -- gems
	InkPink = Color3.fromHex("f3496e"), -- the -30 % stamp (I9)
	InkYellow = Color3.fromHex("ffc25a"), -- presses on yellow buttons, the price splats
	Grey = Color3.fromHex("8f8f8f"), -- SOON's flick (E5)
	-- the layered cards, left to right in both rows: plate (the darker back), face
	Plates = table.freeze({ Color3.fromHex("44be5a"), Color3.fromHex("4467be"), Color3.fromHex("7844be") }),
	Faces = table.freeze({ Color3.fromHex("01f511"), Color3.fromHex("0192f5"), Color3.fromHex("bc01f5") }),
})

function ShopMotion.info(spec: Spec, delayExtra: number?): TweenInfo
	return TweenInfo.new(spec.Time, (Enum.EasingStyle :: any)[spec.Style], (Enum.EasingDirection :: any)[spec.Dir], 0, false, (spec.Delay or 0) + (delayExtra or 0))
end

function ShopMotion.tween(object: Instance, spec: Spec, goal: { [string]: any }, delayExtra: number?): Tween
	local tween = TweenService:Create(object, ShopMotion.info(spec, delayExtra), goal)
	tween:Play()
	return tween
end

-- eased value of alpha 0..1 with the spec's curve (for motion stepped by the screen's own clock)
function ShopMotion.ease(spec: Spec, alpha: number): number
	if alpha <= 0 then
		return 0
	elseif alpha >= 1 then
		return 1
	end
	return TweenService:GetValue(alpha, (Enum.EasingStyle :: any)[spec.Style], (Enum.EasingDirection :: any)[spec.Dir])
end

-- eased progress of part `index` (1-based) of a staggered moment, `elapsed` seconds after the moment began
function ShopMotion.at(spec: Spec, elapsed: number, index: number?, delayExtra: number?): number
	local start = (spec.Delay or 0) + (delayExtra or 0) + (spec.Stagger or 0) * ((index or 1) - 1)
	return ShopMotion.ease(spec, (elapsed - start) / spec.Time)
end

-- 0 -> 1 -> 0 over q = 0..1 (pops: scale = 1 + (Peak - 1) * bump(q))
function ShopMotion.bump(q: number): number
	if q <= 0 or q >= 1 then
		return 0
	end
	return math.sin(math.pi * q)
end

-- the UIScale of a pop `elapsed` seconds after it began (1 outside it)
function ShopMotion.pop(spec: Spec, elapsed: number, delayExtra: number?): number
	local q = (elapsed - (spec.Delay or 0) - (delayExtra or 0)) / spec.Time
	return 1 + ((spec.Peak or ShopMotion.T.Pop.Default) - 1) * ShopMotion.bump(ShopMotion.ease(spec, q))
end

-- a switch: the gui attribute of that name when it is set, else this module's default
function ShopMotion.switch(gui: Instance?, name: string): any
	if gui ~= nil then
		local value = gui:GetAttribute(name)
		if value ~= nil then
			return value
		end
	end
	return (ShopMotion :: any)[name]
end

-- UIController.UI.Fade (capture / apply transparencies), as SettingsMotion uses it; nil when it can't be found
do
	local ok, fade = pcall(function(): any
		-- ShopMotion < ShopFinal < Screens < LobbyController < Controllers > UIController > UI > Fade
		local controllers = script.Parent.Parent.Parent.Parent
		local module = controllers:FindFirstChild("UIController")
		module = module and module:FindFirstChild("UI")
		module = module and module:FindFirstChild("Fade")
		return if module ~= nil and module:IsA("ModuleScript") then require(module) :: any else nil
	end)
	ShopMotion.Fade = if ok then fade else nil
end

return ShopMotion
