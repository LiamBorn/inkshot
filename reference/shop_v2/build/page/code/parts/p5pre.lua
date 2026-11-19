
----------------------------------------------------------------------------------------------------------- the open's end
-- M1's last moving part (the first screen; `lower`: GEM PACKS / COIN PACKS too, when they don't wait for M14)
local function introEnd(lower: boolean): number
	local O = T.Open
	local function e(spec: any, extra: number?, index: number?): number
		return (spec.Delay or 0) + (extra or 0) + (spec.Stagger or 0) * ((index or 1) - 1) + spec.Time
	end
	local last = 0
	local function take(v: number)
		if v > last then
			last = v
		end
	end
	take(e(O.FeaturedSlide))
	take(e(O.FeaturedFade))
	take(e(O.TagScale))
	take(e(O.TagScale, O.RarityDelay - (O.TagScale.Delay or 0)))
	for _, d in O.TextDelays do
		take(e(O.TextFade, d))
		take(e(O.TextRise, d))
	end
	take(e(O.OldTilt))
	take(e(O.Strike))
	take(e(O.PriceScale))
	take(e(O.StickerScale))
	take(e(O.SkinScale, nil, 2))
	take(e(O.FeaturedGiftScale))
	for _, def in SECTIONS do
		if def.Lower and not lower then
			continue
		end
		take(e(O.HeaderSlide, O.SectionHeaderDelays[def.Id] or 0.08))
		local base = O.SectionCardDelays[def.Id] or 0.12
		local n = if def.Lower then 5 else 3
		take(e(O.CardRise, base, n))
		local cardStart = base + O.CardFade.Stagger * (n - 1)
		for _, spec in { O.FaceSettle, O.ItemScale, O.CardTagScale, O.CardPriceScale, O.CountScale, O.CardGiftScale } do
			take(e(spec, cardStart))
		end
	end
	take(e(O.RefreshFade))
	take(e(O.CounterRise, O.CounterDelay, 2))
	take(e(O.BackSlide))
	take(e(O.FocusRing))
	take(e(O.Background))
	return last
end
local INTRO_END_FIRST = introEnd(false)
local INTRO_END_ALL = introEnd(true)
ShopPage.IntroEnd = table.freeze({ First = INTRO_END_FIRST, All = INTRO_END_ALL })
-- a card's own entrance (M1's card specs from 0): its last part
local CARD_IN_END = (function(): number
	local O = T.Open
	local last = 0
	for _, spec in { O.CardFade, O.CardRise, O.FaceSettle, O.ItemScale, O.CardTagScale, O.CardPriceScale, O.CountScale, O.CardGiftScale } do
		last = math.max(last, (spec.Delay or 0) + spec.Time)
	end
	return last + O.CardFade.Stagger * 4
end)()
