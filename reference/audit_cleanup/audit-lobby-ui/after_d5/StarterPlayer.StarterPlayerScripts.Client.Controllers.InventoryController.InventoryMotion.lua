--!strict
--[[
	InventoryMotion — every time, easing and distance of the FinalInventory screen in one place (PLAN.md §5 M1-M15, §5a
	I1-I10, §5b E1-E12, §6; the numbers are the preview's, reference/final_inventory/preview/finalinventory.js, which the
	user approved in the videos; when PLAN.md and the preview disagree, the preview wins).
	User request 2026-11-04: "Look at the entire plan and implement it into Studio ... Make sure all the features that are
	from the plan are working with Studio". Read by InventoryScreenFinal (the binder), InventoryInk / InventoryFx (ink and
	effects) and InventoryPad (the ring). Build contract: reference/final_inventory/build/CONTRACT.md §5.

	Data: InventoryMotion.T.<Moment>.<Part> = { Time, Style, Dir, Delay?, Stagger?, From?, To?, Peak?, ... } (seconds,
	Enum.EasingStyle / EasingDirection names; From / To are px offsets, scales or turns as each line says). Helpers:
	  InventoryMotion.info(spec, delayExtra?) -> TweenInfo
	  InventoryMotion.tween(object, spec, goal, delayExtra?) -> Tween      (created and played; cosmetic extras only)
	  InventoryMotion.ease(spec, alpha) -> number                           (Step-driven motion: TweenService:GetValue)
	  InventoryMotion.at(spec, elapsed, index?) -> number 0..1              (eased progress of a staggered part)
	  InventoryMotion.start(spec, index?) -> number                         (when part `index` starts: Delay + Stagger * (i - 1))
	  InventoryMotion.bump(q) -> number                                     (sin(pi q): 0 -> 1 -> 0, for pops)
	  InventoryMotion.lerp(a, b, u) -> number
	Switches (nil counts as the default below): InkFx, Textures, CornerSplats, ClickSplatSide, SelectSplat, PopFrom,
	HideUnusable, PopupDim. Colours: InventoryMotion.C, the five card colours InventoryMotion.Card.
	The switches can be flipped at runtime (previews, specs); InventoryMotion.T is frozen.
	Nothing here runs by itself: no connections, no loops, no requires.
	Owner: the FinalInventory build's lead (reference/final_inventory/build/lead/CHANGES.md).
	(2026-11-11) InventoryMotion.Pages: the fourth look "Pages" (FinalInventory pages build, reference/final_inventory_v2/
	build/lead/CHANGES.md); additive, the Final look's numbers above are unchanged.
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

local InventoryMotion = {}

-- stylua: ignore
InventoryMotion.T = table.freeze({
	-- M1 open (at the SPAWN wipe's OnReveal, i.e. the binder's PlayEntrance; the last of 7 cards is in at ~0.46 s)
	Open = table.freeze({
		CardFade   = s(0.15, "Quad",  "Out", { Delay = 0.10, Stagger = 0.035 }),
		CardDrop   = s(0.15, "Cubic", "Out", { Delay = 0.10, Stagger = 0.035, From = -14 }),   -- px on Y
		CountSplat = { After = 0.08 },                                                         -- s after its card starts: lands (Stamp, no drops), I2
		CountFade  = s(0.10, "Quad",  "Out", { After = 0.10 }),                                -- s after its card starts
		CountPop   = s(0.18, "Back",  "Out", { After = 0.10, From = 0.6 }),                    -- UIScale 0.6 -> 1
		EmptyFade  = s(0.18, "Quad",  "Out", { Delay = 0.12 }),
		EmptyDrop  = s(0.18, "Cubic", "Out", { Delay = 0.12, From = -14 }),
		CurFade    = s(0.16, "Quad",  "Out", { Delay = 0.10, Stagger = 0.05 }),                -- coins, then gems
		CurDrop    = s(0.16, "Cubic", "Out", { Delay = 0.10, Stagger = 0.05, From = -18 }),
		BackFade   = s(0.15, "Quad",  "Out", { Delay = 0.30 }),
		BackSlide  = s(0.15, "Cubic", "Out", { Delay = 0.30, From = -46 }),                    -- px on X
		-- the corner splats and Roblox's top bar don't move: they arrive with the background
	}),
	-- M2 hover / pad focus on a card (no ink)
	Hover = table.freeze({
		Grow     = s(0.10, "Quad",  "Out", { Peak = 1.04 }),     -- the card's Pose UIScale 1 -> 1.04
		Lift     = s(0.12, "Cubic", "Out", { To = -8 }),         -- the item picture, px on Y
		LiftBack = s(0.10, "Quad",  "Out"),
		Texture  = s(0.10, "Quad",  "Out", { To = 0.75 }),       -- the Selected halftone: ImageTransparency 1 -> 0.75 (25 %)
		Leave    = s(0.10, "Quad",  "Out"),
	}),
	-- M3 press (every button; cards squash to 0.96)
	Press = table.freeze({
		Down     = s(0.06, "Quad", "In",  { To = 0.94 }),
		Up       = s(0.14, "Back", "Out", { Delay = 0.06 }),
		CardTo   = 0.96,
		Hold     = 0.35,                                            -- the click splat holds, then dries (I3)
		Dry      = s(0.20, "Quad", "In"),
		Drops    = 6,
	}),
	-- M5 a crate (any card) is clicked: its pop-up grows out of it (PopFrom "Card"), or drops in at the centre ("Centre")
	Popup = table.freeze({
		Grow       = s(0.24, "Cubic", "Out", { From = 0.4 }),       -- UIScale 0.4 -> 1 + position from the card's centre
		Fade       = s(0.10, "Quad",  "Out"),
		CentreDrop = s(0.22, "Cubic", "Out", { From = -14, Scale = 0.94 }),
		TitleFade  = s(0.15, "Quad",  "Out", { Delay = 0.10 }),
		TitleDrop  = s(0.15, "Cubic", "Out", { Delay = 0.10, From = -10 }),
		OwnedFade  = s(0.15, "Quad",  "Out", { Delay = 0.16 }),
		OwnedDrop  = s(0.15, "Cubic", "Out", { Delay = 0.16, From = -10 }),
		ArtFade    = s(0.12, "Quad",  "Out", { Delay = 0.13 }),
		ArtPop     = s(0.20, "Back",  "Out", { Delay = 0.13, From = 0.9 }),
		DescFade   = s(0.12, "Quad",  "Out", { Delay = 0.20 }),     -- a consumable's description (where CONTENTS is)
		DescPop    = s(0.18, "Back",  "Out", { Delay = 0.20, From = 0.8 }),
		BtnFade    = s(0.12, "Quad",  "Out", { Delay = 0.20, Stagger = 0.035 }),   -- CONTENTS / Desc first, then the amounts
		BtnPop     = s(0.18, "Back",  "Out", { Delay = 0.20, Stagger = 0.035, From = 0.8 }),
		FlashDelay = 0.02,                                          -- I1: the plate-colour splat, then the face colour
		FlashGap   = 0.05,                                          -- x InkSplat TimeScale (4) = 0.20 s later
		FlashW     = 0.6,                                           -- the flash is (1 + FlashW x Size) x (1 + FlashH x Size) of the Box
		FlashH     = 0.8,
		FlashInner = 0.94,                                          -- the second splat's share of the first, turned 180 deg
		FlashHold  = 0.25,
		FlashFade  = 0.40,
		XStamp     = { Delay = 0.12, Drops = 4 },                   -- I5: the X splat stamps in
		Dim        = s(0.20, "Quad", "Out", { To = 0.35 }),         -- only when PopupDim = true (D28: off)
	}),
	-- M6 select a pop-up button (hover / pad focus) = the user's SelectedBuy, no ink
	Select = table.freeze({
		Turn      = s(0.14, "Back", "Out", { To = -2 }),            -- Roblox Rotation (Figma +2 deg)
		TurnBack  = s(0.10, "Quad", "Out"),
		Grow      = s(0.10, "Quad", "Out", { Peak = 1.05 }),
		Texture   = s(0.10, "Quad", "Out", { To = 0.75 }),          -- the button's halftone, with the turn
	}),
	-- M7 CONTENTS, a toggle: the crate gives way to the odds list; again = back
	Contents = table.freeze({
		ArtOut   = s(0.08, "Linear", "In"),
		RowFade  = s(0.15, "Quad",   "Out", { Delay = 0.06, Stagger = 0.035 }),
		RowDrop  = s(0.15, "Cubic",  "Out", { Delay = 0.06, Stagger = 0.035, From = -14 }),
		Fill     = s(0.30, "Cubic",  "Out", { Delay = 0.14, Stagger = 0.035 }),            -- each bar's Size.X 0 -> its share
		RowsOut  = s(0.08, "Linear", "In"),
		ArtBack  = s(0.12, "Quad",   "Out", { Delay = 0.06 }),
		ArtPop   = s(0.20, "Back",   "Out", { Delay = 0.06, From = 0.9 }),
	}),
	-- M8 close the pop-up (X, B, Backspace, a tap outside)
	Close = table.freeze({
		XDrops     = 6,                                            -- the X squashes (M3) and its splat lands again
		After      = 0.06,                                         -- s after the X press (0 without the X)
		Shrink     = s(0.18, "Cubic", "In", { To = 0.4 }),          -- back to the card's centre
		Fade       = s(0.18, "Cubic", "In"),
		CentreUp   = s(0.16, "Cubic", "In", { To = -10, Scale = 0.96 }),   -- PopFrom "Centre"
		FlashDry   = s(0.20, "Quad",  "In"),
		CardLook   = s(0.10, "Quad",  "Out"),                       -- its Selected look fades unless the pointer is on it
	}),
	-- M9 open xN
	OpenN = table.freeze({
		Drops      = 10,                                           -- I6: the amount's green splat lands with 10 drops
		Hold       = 1.2,                                          -- and holds (the preview's 1.2 s; through the hand-off)
		SpinnerIn  = s(0.12, "Quad", "Out", { Delay = 0.06 }),      -- the label fades, the ring shows
		SpinRate   = 540,                                          -- deg / s
		HandOff    = s(0.20, "Cubic", "In", { To = 0.985 }),        -- the whole screen fades + UIScale (UiScreens' fade owns transparency)
		HandOffBg  = s(0.22, "Cubic", "In"),
		Timeout    = 4,                                            -- s: a press with no answer frees the buttons (today's SendTimeout)
	}),
	-- E5 deny (a refused opening / use)
	Deny = table.freeze({ Px = 7, Swings = 3, Time = 0.25, Flick = 0.15, NoticeFor = 3 }),
	-- M10 back from the crate frame (Done): no wipe; the pop-up is still on that crate
	Return = table.freeze({
		Fade      = s(0.20, "Quad",  "Out"),
		Scale     = s(0.22, "Cubic", "Out", { From = 0.985 }),
		Bg        = s(0.20, "Quad",  "Out"),
		CountsAt  = 0.25,                                          -- s: the counts roll, the buttons re-lay
		OwnedPop  = s(0.20, "Quad", "Out", { Peak = 1.12 }),        -- the pop-up's "xN" pops (the preview's popK 0.12)
		CoinsAfter = 0.10,                                         -- s after CountsAt: a refund counts up
		EmptyClose = 0.75,                                         -- none left: the pop-up closes (no X ink) ...
		EmptyLeave = 0.98,                                         -- ... and the card leaves (M11)
	}),
	-- M11 a stack runs out
	Leave = table.freeze({
		Card       = s(0.18, "Cubic", "In", { To = 0.85 }),         -- UIScale 1 -> 0.85 + fade
		SplatDry   = s(0.30, "Quad",  "In", { To = 0.85 }),         -- I8: the count splat x0.85 + fade
		CountFade  = s(0.15, "Quad",  "In"),
		Slide      = s(0.22, "Cubic", "Out", { Delay = 0.12, Stagger = 0.03 }),   -- the cards after it, one place back each
		Corners    = s(0.22, "Cubic", "Out", { Delay = 0.12 }),     -- + Stagger x (slid - 1): the corner splats follow (D31)
	}),
	-- M12 crates arrive (a reward, a purchase) and the pop-up's buttons re-lay
	Arrive = table.freeze({
		Roll       = s(0.18, "Cubic", "Out"),                       -- E6: the old number slides up and out, the new one in
		RollSwap   = 0.20,                                         -- s: the new text settles in the main label
		Bump       = s(0.20, "Quad",  "Out", { Peak = 1.15 }),      -- the count splat bumps
		Drops      = 3,                                            -- I7: a green dot behind the count
		Slide      = s(0.22, "Cubic", "Out"),                       -- the button row slides to its new centre
		Shrink     = s(0.16, "Cubic", "In", { To = 0.6 }),          -- a button you can no longer use shrinks out + fades
		PopDelay   = 0.16,                                         -- a new one pops up (the Missions M11 pattern) ...
		Pop        = s(0.28, "Back",  "Out", { From = 0 }),         -- ... UIScale 0 -> 1
		PopFade    = s(0.12, "Quad",  "Out"),
		OwnedPop   = s(0.20, "Quad",  "Out", { Peak = 1.12 }),      -- an open pop-up's "xN" pops (as Return.OwnedPop)
	}),
	-- E7 a refund: coins count up, "+N" rises, the icon bumps twice, a gold dot (I9)
	Coins = table.freeze({
		CountUp    = s(0.60, "Cubic",  "Out"),
		Gain       = s(0.90, "Linear", "In", { Rise = 22 }),        -- px
		IconBump   = s(0.16, "Quad",   "Out", { Peak = 1.18, Again = 0.45 }),
		NumberBump = 1.08,
		Drops      = 3,
	}),
	-- M13 close the screen (BACK, B, Backspace): cards fold up bottom-first, then everything fades
	CloseScreen = table.freeze({
		CardFold   = s(0.09, "Quad",  "In", { Stagger = 0.02, To = -10 }),
		AllAfter   = 0.04,                                          -- the whole fade starts at CardFold.Stagger x n + AllAfter (n folding cards)
		All        = s(0.20, "Cubic", "In", { To = 0.985 }),
		Bg         = s(0.22, "Cubic", "In"),
	}),
	-- M14 scroll (phone; any device past 10 stacks): momentum ease, soft ends (E8), a thin bar
	Scroll = s(0.52, "Cubic", "Out", { Min = 0.45, Max = 0.75, BarAlpha = 0.8 }),
	-- M15 the gamepad focus ring (E9): glides
	Ring = s(0.12, "Cubic", "Out", { Fade = 0.12, Pad = 8, Stroke = 4 }),
	-- M4 touch: no hover, the press starts on touch-down, a tap outside the pop-up closes it (D32)
	-- E3 pops: scale = 1 + (Peak - 1) x bump(q)
	Pop = s(0.22, "Quad", "Out", { Peak = 1.08 }),
})

-- the plan's ink (PLAN §5a; the game's Client.UI.InkSplat kit runs ink at its own TimeScale 4)
InventoryMotion.Ink = table.freeze({
	Size = 0.6, -- D18: the FinalSettings / Missions / Shop size knob
	TimeScale = 4,
	DropsHigh = 10,
	DropsMedium = 6,
	DropsLow = 0,
})

-- switches (read by the binder; nil counts as the default here)
InventoryMotion.InkFx = true -- D18 ink splats
InventoryMotion.Textures = true -- D19 the bold halftone on the selected card / button
InventoryMotion.CornerSplats = true -- §5d / D31 the green corner splats round the grid (they follow its corner cards)
InventoryMotion.ClickSplatSide = "Left" -- D26 the user's 11-04 rule: a button's splat lands at its LEFT end
InventoryMotion.SelectSplat = "Click" -- D7 "Click": the splat only on a click; "Hover" = also while selected
InventoryMotion.PopFrom = "Card" -- D6 "Card" | "Centre"
InventoryMotion.HideUnusable = true -- D8 only the amounts you can open (false = x1 x5 x10, the unusable ones dark)
InventoryMotion.PopupDim = false -- D28 no dim behind the pop-up

-- the design's colours (Figma FInalInventory + the preview's C)
InventoryMotion.C = table.freeze({
	Background = Color3.fromHex("ff5c5c"),
	Box = Color3.fromHex("212121"),
	Contents = Color3.fromHex("5ab2ff"),
	Buy = Color3.fromHex("49f365"),
	Back = Color3.fromHex("ff3d5e"),
	X = Color3.fromHex("f34949"),
	Sub = Color3.fromHex("cfcfcf"), -- subtitles, the pop-up's "xN"
	Green = Color3.fromHex("49f365"), -- count splats, corner splats, the border splat
	Dark = Color3.fromHex("1f9c3c"), -- ink under a flash
	Gold = Color3.fromHex("fcc604"), -- the coin "+", a refund's dot
	Blue = Color3.fromHex("2e95fa"), -- the gem "+"
	Track = Color3.fromHex("2e2e2e"), -- the contents list's bar track, the consumable description panel
	Owned = Color3.fromHex("1b1b1b"), -- a dark (unusable) amount when HideUnusable = false
	Shade = Color3.fromHex("151515"),
	Deny = Color3.fromHex("9a9a9a"), -- E5's grey flick
})

-- the frame's five card colours (Rectangle 10895 face / Rectangle 10894 plate); the contents list uses the same five (D4, D20)
InventoryMotion.Card = table.freeze({
	Grey = table.freeze({ Face = Color3.fromHex("e9e9e9"), Plate = Color3.fromHex("4d4d4d") }),
	Green = table.freeze({ Face = Color3.fromHex("01f511"), Plate = Color3.fromHex("44be5a") }),
	Blue = table.freeze({ Face = Color3.fromHex("0192f5"), Plate = Color3.fromHex("4467be") }),
	Purple = table.freeze({ Face = Color3.fromHex("bc01f5"), Plate = Color3.fromHex("7844be") }),
	Orange = table.freeze({ Face = Color3.fromHex("f58f01"), Plate = Color3.fromHex("c58c3c") }),
})

function InventoryMotion.info(spec: Spec, delayExtra: number?): TweenInfo
	return TweenInfo.new(
		spec.Time,
		(Enum.EasingStyle :: any)[spec.Style],
		(Enum.EasingDirection :: any)[spec.Dir],
		0,
		false,
		(spec.Delay or 0) + (delayExtra or 0)
	)
end

function InventoryMotion.tween(object: Instance, spec: Spec, goal: { [string]: any }, delayExtra: number?): Tween
	local tween = TweenService:Create(object, InventoryMotion.info(spec, delayExtra), goal)
	tween:Play()
	return tween
end

-- eased value of alpha 0..1 with the spec's curve (for motion stepped by the binder's own clock)
function InventoryMotion.ease(spec: Spec, alpha: number): number
	if alpha <= 0 then
		return 0
	elseif alpha >= 1 then
		return 1
	end
	return TweenService:GetValue(alpha, (Enum.EasingStyle :: any)[spec.Style], (Enum.EasingDirection :: any)[spec.Dir])
end

-- when part `index` (1-based) of a staggered moment starts, in s after the moment began
function InventoryMotion.start(spec: Spec, index: number?): number
	return (spec.Delay or 0) + (spec.Stagger or 0) * ((index or 1) - 1)
end

-- eased progress of part `index` (1-based) of a staggered moment, `elapsed` seconds after the moment began
function InventoryMotion.at(spec: Spec, elapsed: number, index: number?): number
	return InventoryMotion.ease(spec, (elapsed - InventoryMotion.start(spec, index)) / spec.Time)
end

-- 0 -> 1 -> 0 over q = 0..1 (pops: scale = 1 + (Peak - 1) * bump(q))
function InventoryMotion.bump(q: number): number
	if q <= 0 or q >= 1 then
		return 0
	end
	return math.sin(math.pi * q)
end

function InventoryMotion.lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

------------------------------------------------------------------------------------------------------------------------
-- (2026-11-11, FinalInventory PAGES build, lead "FinalInventory frame design plan"; plan reference/final_inventory_v2/
-- PLAN.md §5 M1-M22, §5a I1-I11, §5b E13-E15, §6; build contract reference/final_inventory_v2/build/CONTRACT.md §5;
-- record reference/final_inventory_v2/build/lead/CHANGES.md). User request 2026-11-11: "Build this plan within Studio
-- under WIP place". The fourth look "Pages" (rarity cards on a paged strip) reads InventoryMotion.Pages; the 11-05
-- Final look keeps reading everything above, unchanged. Numbers are the plan preview's
-- (reference/final_inventory_v2/preview/finalinventory.js); moments not listed here (M3 press, M5 pop-up, M6 select,
-- M8 close, M9 open xN, M10 return, M13 close, M15 ring, E5 deny, E7 coins) keep InventoryMotion.T's numbers.
------------------------------------------------------------------------------------------------------------------------

local Pages: { [string]: any } = {}

-- stylua: ignore
Pages.T = table.freeze({
	-- M1 open (PlayEntrance at the SPAWN wipe's reveal): the SHOWN page's cards in slot order (the 15th is in at ~0.74 s);
	-- every card's count splat stamps in (I2, CountOnAll); coins, gems, BACK and the pager as below
	Open = table.freeze({
		CardFade   = s(0.15, "Quad",  "Out", { Delay = 0.10, Stagger = 0.035 }),
		CardDrop   = s(0.15, "Cubic", "Out", { Delay = 0.10, Stagger = 0.035, From = -14 }),   -- px on Y
		CountSplat = { After = 0.08 },                                                         -- s after its card starts (Stamp, I2)
		CountFade  = s(0.10, "Quad",  "Out", { After = 0.10 }),
		CountPop   = s(0.18, "Back",  "Out", { After = 0.10, From = 0.6 }),                    -- UIScale 0.6 -> 1
		CurFade    = s(0.16, "Quad",  "Out", { Delay = 0.10, Stagger = 0.05 }),                -- coins, then gems
		CurDrop    = s(0.16, "Cubic", "Out", { Delay = 0.10, Stagger = 0.05, From = -18 }),
		BackFade   = s(0.15, "Quad",  "Out", { Delay = 0.30 }),
		BackSlide  = s(0.15, "Cubic", "Out", { Delay = 0.30, From = -46 }),                    -- px on X
		PagerFade  = s(0.15, "Quad",  "Out", { Delay = 0.30 }),                                -- to its 35 % look
		PagerRise  = s(0.15, "Cubic", "Out", { Delay = 0.30, From = 18 }),                     -- px on Y (+18 -> 0)
		EmptyFade  = s(0.18, "Quad",  "Out", { Delay = 0.12 }),
		EmptyDrop  = s(0.18, "Cubic", "Out", { Delay = 0.12, From = -14 }),
		-- the wells and Roblox's top bar don't move: they arrive with the background
	}),
	-- M2 hover / pad focus on a card (no ink)
	Hover = table.freeze({
		Grow     = s(0.10, "Quad",  "Out", { Peak = 1.04 }),      -- the card's Pose UIScale 1 -> 1.04
		Lift     = s(0.12, "Cubic", "Out", { To = -8 }),          -- the item (Item / ItemWide), px on Y
		LiftBack = s(0.10, "Quad",  "Out"),
		Leave    = s(0.10, "Quad",  "Out"),
	}),
	-- M2 / E15 the user's 11-11 call: the Selected picture (leaning card + white outline) POPS UP over the card.
	-- SelPose UIScale 0.85 -> 1 in 0.22 s Back Out (Roblox's Back = the 1.70158 overshoot, ~1.5 % past at +0.12 s),
	-- ImageTransparency 1 -> 0 in 0.08 s; leaving: fade 0.10 s while it shrinks to 0.95. A card whose pop-up is open pops
	-- once and keeps it. Pages.SelectPop = false -> the 0.10 s cross-fade (CrossFade) of this plan's first version.
	SelectPop = table.freeze({
		Pop       = s(0.22, "Back", "Out", { From = 0.85, Overshoot = 1.70158 }),
		FadeIn    = s(0.08, "Quad", "Out"),
		FadeOut   = s(0.10, "Quad", "Out"),
		Shrink    = s(0.10, "Quad", "In",  { To = 0.95 }),
		CrossFade = s(0.10, "Quad", "Out"),
	}),
	-- M16 turn a page (the strip slides one pitch; cards fade by their centre x in the layout's Fade zone, smoothstep)
	Turn     = s(0.30, "Cubic", "Out"),
	-- M15 the ring rides a page turn (instead of InventoryMotion.T.Ring's 0.12 s)
	RingTurn = s(0.30, "Cubic", "Out"),
	-- M18 a swipe let go: past Threshold of a page (or a flick) turns from where it is; else springs back
	Flick    = s(0.26, "Cubic", "Out"),
	SpringBack = s(0.22, "Cubic", "Out"),
	-- M16 / I11 the pager's arrows
	Arrow = table.freeze({
		Hover     = s(0.10, "Quad", "Out", { Peak = 1.06 }),       -- lights to full (from the pager's 35 %) and grows 6 %
		LightUp   = s(0.08, "Quad", "Out"),                       -- a key / bumper / wheel turn lights that arrow ...
		LightDown = s(0.16, "Quad", "In"),                        -- ... and lets it go again
		LightHold = 0.22,                                         -- s, from the start of LightUp to the start of LightDown
		Splat     = { Size = 108, Turn = 14, Hold = 0.35, Drops = 6 },   -- I11: centred on the square, its own pink
	}),
	-- M20 the page count changes (and the pager's label on every turn)
	Count = table.freeze({
		Roll      = s(0.18, "Cubic", "Out"),                       -- E6: up for next, down for previous
		RollSwap  = 0.20,
		PillBump  = s(0.20, "Quad",  "Out", { Peak = 1.10 }),      -- only when the number of PAGES changes
		ArrowsIn  = s(0.28, "Back",  "Out", { From = 0, Stagger = 0.04 }),   -- page 2 opened: the arrows pop in
		ArrowsInFade = s(0.12, "Quad", "Out", { Stagger = 0.04 }),
		ArrowsOut = s(0.16, "Cubic", "In",  { To = 0.6 }),         -- one page left: they shrink out + fade
		ReturnAfter = 0.40,                                       -- s after a return (M10) when a page was added
		LeaveAfter  = 0.30,                                       -- s after a stack ran out (M11) when a page emptied
	}),
	-- M11 a stack runs out, across pages: the cards after it move back one slot; the next page's first card slides in
	-- from the band's right edge into the last slot (the card part keeps InventoryMotion.T.Leave)
	Reflow = table.freeze({
		Slide = s(0.22, "Cubic", "Out", { Delay = 0.12, Stagger = 0.03 }),
	}),
	-- M12 a new skin / title arrives: it slides in at its place, later cards move one slot
	Arrive = table.freeze({
		Slide   = s(0.22, "Cubic", "Out", { Stagger = 0.03 }),
		Pop     = s(0.28, "Back",  "Out", { From = 0 }),           -- the new card itself (UIScale 0 -> 1)
		PopFade = s(0.12, "Quad",  "Out"),
	}),
	-- M19 EQUIP (skins, titles): M3 + its green splat at its left end; the label rolls to EQUIPPED while it darkens
	Equip = table.freeze({
		Roll   = s(0.18, "Cubic", "Out"),
		Darken = s(0.18, "Quad",  "Out", { Delay = 0.12 }),
		Undo   = s(0.18, "Quad",  "Out"),                          -- a refusal rolls it back (+ E5 deny)
	}),
	-- a title's PREVIEW (client only): the pop-up's ArtView shows the title's Overhead look bigger for a moment
	Preview = table.freeze({
		In    = s(0.18, "Back", "Out", { From = 0.85 }),
		Out   = s(0.12, "Quad", "In"),
		Hold  = 3,                                                 -- s
		Scale = 1.3,
	}),
	-- M21 / M22 the CardShine band (UI.CardShine): a NEW card once (80 ms apart, the first time it is on the shown page
	-- with no pop-up over it); Legendary cards every 2 s (live since 11-08)
	Shine = table.freeze({ Time = 0.8, Gap = 0.08, Angle = 20, Alpha = 0.9, Every = 2, AfterTurn = 0.04 }),
})

Pages.Turn = table.freeze({ Time = 0.30, Style = "Cubic", Dir = "Out", Wrap = true })         -- D10 / D11
Pages.Wheel = table.freeze({ Gap = 0.18 })                                                    -- D12: one page per notch, at most one per 0.18 s
Pages.Swipe = table.freeze({ Threshold = 0.18, Flick = 600, Slop = 10, Time = 0.26, Back = 0.22 })   -- share of the pitch; px/s; px before a drag starts
Pages.ArrowLight = table.freeze({ Up = 0.08, Down = 0.16, Hold = 0.22 })
Pages.PagerAlpha = 0.35 -- D8: the pager at rest, as drawn (each part's own transparency = 1 - 0.35)
Pages.PopupRow = table.freeze({ Centre = 304, AmountGap = 24, AfterLead = 64, WideGap = 64, Wide = 159 })   -- Box px

-- switches (read by InventoryScreenPages; flip them at runtime for previews / specs)
Pages.Enabled = true -- false: the dispatcher's "Pages" look still binds, but nothing here changes; use Look = "Final" to roll back
Pages.Wrap = true -- D11 past the last page -> page 1 (and back)
Pages.PagerArrows = true -- D9 the arrows (hidden on one page either way)
Pages.NewShine = true -- D16 a new thing shines once
Pages.CountOnAll = true -- D5 (the user, 11-11): the green count splat on EVERY card; false = only on stacks
Pages.SelectPop = true -- the user, 11-11: the Selected look pops up; false = the 0.10 s cross-fade
-- (2026-11-12, audit D5: the user's decision via the audit lead) CONTENTS is back on a crate's pop-up with each skin's
-- odds (InventoryModel.finalTiers from CrateConfig.finalOdds): this reverses the user's 11-11 removal on purpose.
-- false = the 11-11 look again (CONTENTS removed); true = the 11-04 toggle (needs Popup.List)
Pages.Contents = true
Pages.InkFx = true -- D24 ink on (InkFx Size 0.6, TimeScale 4); pager arrows get their centred pink splat (I11)
Pages.Textures = true -- the bold halftone on the selected pop-up button only

-- the look's colours (Figma FInalInventory, the preview's C)
Pages.C = table.freeze({
	Pager = Color3.fromHex("f4b4b4"), -- the arrows' squares, the Page Count pill, their click splat (I11)
	PagerText = Color3.fromHex("7a3a3a"),
	Inspect = Color3.fromHex("5ab2ff"), -- INSPECT / PREVIEW
	Equip = Color3.fromHex("49f365"), -- EQUIP, the amounts
	Equipped = Color3.fromHex("2e2e2e"), -- EQUIPPED (no press)
	EquippedText = Color3.fromHex("49f365"), -- a card's "Equipped" subtitle
	Sub = Color3.fromHex("cfcfcf"),
	Count = Color3.fromHex("49f365"), -- the count splat on every card
	Well = Color3.fromHex("000000"),
	WellAlpha = 0.84, -- the Empty Slot silhouette at 16 %
})

-- the five card rarities (D4): face / plate pairs = InventoryMotion.Card's colours
Pages.Rarities = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary" })
Pages.RarityColor = table.freeze({
	Common = InventoryMotion.Card.Grey,
	Uncommon = InventoryMotion.Card.Green,
	Rare = InventoryMotion.Card.Blue,
	Epic = InventoryMotion.Card.Purple,
	Legendary = InventoryMotion.Card.Orange,
})

-- Roblox's Back Out (s = 1.70158), the curve TweenService uses for EasingStyle.Back / Out
function Pages.robloxBackOut(x: number): number
	local s0 = 1.70158
	local u = x - 1
	return 1 + (s0 + 1) * u * u * u + s0 * u * u
end

-- where page p sits, in pages from the strip position `pos` (fractional while sliding); wraps when there are 2+ pages
function Pages.relPage(p: number, pos: number, n: number, wrap: boolean?): number
	local r = p - pos
	if n > 1 and wrap ~= false then
		r = r % n
		if r >= n / 2 then
			r -= n
		end
	end
	return r
end

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- a card's (or well's) visibility 0..1 from its centre x on the canvas and the layout's fade zone { L0, L1, R1, R0 }
function Pages.fade(cx: number, zone: { [string]: number }): number
	local l0, l1, r1, r0 = zone.L0, zone.L1, zone.R1, zone.R0
	if cx <= l0 or cx >= r0 then
		return 0
	elseif cx < l1 then
		return smooth((cx - l0) / (l1 - l0))
	elseif cx > r1 then
		return smooth((r0 - cx) / (r0 - r1))
	end
	return 1
end

InventoryMotion.Pages = Pages


return InventoryMotion
