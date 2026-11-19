--!strict
--[[
	MissionsMotion — every time, easing and distance of the Missions screen in one place (reference/missions/PLAN.md §5,
	M1-M11, the ink I1-I11 of §5a and the effects E1-E10 of §5b). The numbers are the preview's
	(reference/missions/preview/missions.js, which the user approved in the videos); copy them from here, never re-derive.
	User request 2026-11-04: "Look at the entire plan and implement it into Studio ... Make sure all the features that
	are from the plan are working with Studio." Read by PassController.Missions (the binder), MissionsLayout and
	MissionsInk (ms-ink). Build contract: reference/missions/build/CONTRACT.md §5.

	Data: MissionsMotion.T.<Moment>.<Part> = { Time, Style, Dir, Delay?, Stagger?, From?, To?, Peak?, ... } (seconds,
	Enum.EasingStyle / EasingDirection names), as FinalSettings' SettingsMotion. Times are from the start of the moment.
	Helpers (pure; nothing here runs by itself: no connections, no loops):
	  MissionsMotion.info(spec, delayExtra?) -> TweenInfo
	  MissionsMotion.tween(object, spec, goal, delayExtra?) -> Tween     (created and played; the binder steps its own clock)
	  MissionsMotion.ease(spec, alpha) -> number                          (TweenService:GetValue, clamped 0..1)
	  MissionsMotion.at(spec, elapsed, index?) -> number 0..1             (eased progress of a staggered part)
	  MissionsMotion.bump(q) -> number                                    (sin(pi q): 0 -> 1 -> 0)
	  MissionsMotion.pop(spec, elapsed) -> number                         (1 + (Peak - 1) * bump(eased): UIScale pops)
	  MissionsMotion.press(elapsed) -> number                             (M3: 1 -> 0.94 -> 1)
	  MissionsMotion.shake(spec, elapsed) -> number                       (E5 / D16: px, Amplitude * sin(2 pi Swings p) * (1 - p))
	  MissionsMotion.complete(elapsed) -> CompletePose                    (M11 as one pose: what PopClaim plays)
	  MissionsMotion.claim(elapsed) -> ClaimPose                          (M6's CLAIM button as one pose)
	  MissionsMotion.flyPoint(a, b, k, u) -> (Vector2, scale)             (E6: one reward icon on its curve)
	  MissionsMotion.openEnd(cards) / closeLength(cards) -> number        (M1 / M9 lengths for a list of `cards` items)
	  MissionsMotion.Fade                                                 (UIController.UI.Fade when it loads; else nil)
	Switches / Colors: CONTRACT §5 (the user's 11-04 calls D22-D27 and the ★ picks D13-D15).
	Owner: ms-screen, "Missions build: screen binder + motion" (reference/missions/build/ms-screen/CHANGES.md).
]]

local TweenService = game:GetService("TweenService")

-- UIController.UI.Fade (capture / apply a subtree's transparencies; no CanvasGroups). Missions < PassController <
-- Controllers > UIController > UI > Fade. Optional: a missing Fade only leaves MissionsMotion.Fade nil.
local Fade: any = nil
do
	local ok, result = pcall(function(): any
		local controllers = script.Parent and script.Parent.Parent and script.Parent.Parent.Parent
		local ui = controllers and controllers:FindFirstChild("UIController")
		ui = ui and ui:FindFirstChild("UI")
		local module = ui and ui:FindFirstChild("Fade")
		return if module ~= nil and module:IsA("ModuleScript") then require(module :: ModuleScript) else nil
	end)
	Fade = if ok then result else nil
end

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
	return spec :: any
end

local MissionsMotion = {}

MissionsMotion.T = {
	-- M1 open: from the SPAWN wipe's OnReveal + RevealDelay (E1). The background, the corner splats and the panel
	-- art's colour arrive under the wipe's cover (no tween); everything below plays from that moment.
	Open = {
		RevealDelay = 0.05, -- s after the wipe's reveal (or after Shown when there is no wipe)
		Timeout = 3, -- s after Shown: the open plays even if no reveal was seen (PassController's EntranceTimeout)
		PanelSlide = s(0.22, "Cubic", "Out", { From = -70 }), -- the Reward Panel, px on X
		PanelFade = s(0.16, "Quad", "Out"),
		NextSlide = s(0.15, "Cubic", "Out", { Delay = 0.06, From = -10 }), -- NEXT REWARD + KOI CRATE, px on Y
		NextFade = s(0.15, "Quad", "Out", { Delay = 0.06 }),
		RingScale = s(0.22, "Back", "Out", { Delay = 0.10, From = 0.86 }),
		RingFade = s(0.18, "Quad", "Out", { Delay = 0.10 }),
		RingSweep = s(0.45, "Cubic", "Out", { Delay = 0.14 }), -- the arc 0 -> Tier / Tiers
		PillScale = s(0.18, "Back", "Out", { Delay = 0.22, From = 0.8 }), -- 18/19
		PillFade = s(0.12, "Quad", "Out", { Delay = 0.22 }),
		TagScale = s(0.20, "Back", "Out", { Delay = 0.27, From = 0.8 }), -- "2 Rewards Claimable!"
		TagFade = s(0.12, "Quad", "Out", { Delay = 0.27 }),
		DailySlide = s(0.15, "Cubic", "Out", { Delay = 0.16, From = -46 }), -- px on X
		DailyFade = s(0.15, "Quad", "Out", { Delay = 0.16 }),
		ResetSlide = s(0.15, "Cubic", "Out", { Delay = 0.21, From = -46 }),
		ResetFade = s(0.15, "Quad", "Out", { Delay = 0.21 }),
		BackSlide = s(0.15, "Cubic", "Out", { Delay = 0.30, From = -46 }),
		BackFade = s(0.15, "Quad", "Out", { Delay = 0.30 }),
		SubTabSlide = s(0.16, "Cubic", "Out", { Delay = 0.08, Stagger = 0.05, From = -18 }), -- REWARDS, CHALLENGES; px on Y
		SubTabFade = s(0.16, "Quad", "Out", { Delay = 0.08, Stagger = 0.05 }),
		TabSplatFade = s(0.16, "Quad", "Out", { Delay = 0.12 }), -- the sub-tab splat holder (its landing is I1 below)
		CurrencySlide = s(0.16, "Cubic", "Out", { Delay = 0.10, Stagger = 0.05, From = -18 }), -- coins, gems
		CurrencyFade = s(0.16, "Quad", "Out", { Delay = 0.10, Stagger = 0.05 }),
		CardSlide = s(0.15, "Cubic", "Out", { Delay = 0.18, Stagger = 0.035, From = -14 }), -- section tags + cards, list order
		CardFade = s(0.15, "Quad", "Out", { Delay = 0.18, Stagger = 0.035 }),
		BarFill = s(0.30, "Cubic", "Out", { Delay = 0.08 }), -- after ITS card's start: 0 -> value; the count counts with it
		Stripe = s(0.15, "Cubic", "Out", { Delay = 0.12, From = 0 }), -- after its card's start: ScaleY 0 -> 1 (finished bars)
		ClaimPop = s(0.28, "Back", "Out", { Delay = 0.16, From = 0 }), -- after its card's start: UIScale 0 -> 1 (11-04)
		-- I1: the panel flash (two splats 0.05 s apart behind the panel's slanted edge), then both selected-tab splats
		-- land (DAILY + the open sub tab) with 6 drops each. CLAIM's own splat does NOT land on open (D22, ClaimSplat "OnClick").
		PanelFlash = { Delay = 0.02, Gap = 0.05, Hold = 0.25, Fade = 0.40, Size = 1.12, SizeH = 1.04 },
		TabSplats = { Delay = 0.12, Drops = 6 },
	},
	-- M2 REWARDS <-> CHALLENGES
	Tab = {
		OldList = s(0.08, "Linear", "In"), -- the old list goes at once, as the reference does
		ArtFade = s(0.12, "Quad", "Out"), -- green / dark art cross-fade + the label grey <-> white
		Pop = s(0.16, "Quad", "Out", { Peak = 1.08 }), -- the new tab: UIScale 1 -> 1.08 -> 1
		CardSlide = s(0.15, "Cubic", "Out", { Delay = 0.06, Stagger = 0.035, From = -14 }),
		CardFade = s(0.15, "Quad", "Out", { Delay = 0.06, Stagger = 0.035 }),
		BarFill = s(0.30, "Cubic", "Out", { Delay = 0.14, Stagger = 0.035 }), -- the bars refill
		ClaimPop = s(0.28, "Back", "Out", { Delay = 0.22, Stagger = 0.035, From = 0 }),
		Splat = { Delay = 0.04, Drops = 6 }, -- I2: the sub-tab splat jumps to the new tab and lands (Stamp)
	},
	-- M3 press (every button; touch: from touch-down, M10)
	Press = {
		Down = s(0.06, "Quad", "In", { To = 0.94 }),
		Up = s(0.14, "Back", "Out", { Delay = 0.06 }),
		-- I3 (D23 / D24 / D26): the button's own splat at its LEFT end, in its colour: 1.43 x its height, 7.5 % of its
		-- height in, mid-height, -9 deg, behind its art; Stamp landing at the ink's quarter speed; holds, then dries.
		-- The "+" squares wear theirs centred (CentreSize x the height).
		Splat = { Size = 1.43, CentreSize = 1.6, Inset = 0.075, Rotation = -9, Drops = 6, Hold = 0.35 },
		SplatDry = s(0.20, "Quad", "In", { To = 0.85 }), -- UIScale x0.85 + ImageTransparency -> 1
	},
	-- M4 hover (mouse) / pad select: buttons grow 5 % and their glow brightens; cards lighten (they don't grow)
	Hover = s(0.10, "Quad", "Out", { Peak = 1.05, GlowFrom = 0.61, GlowTo = 0.21 }),
	CardHover = s(0.10, "Quad", "Out"), -- Card #282828 -> #343434
	-- D27: CLAIM's selected splat (mouse over / pad focus): lands (Stamp, 3 drops), stays, dries when let go
	SelectSplat = { Size = 1.43, Inset = 0.075, Rotation = -9, Drops = 3 },
	SelectDry = s(0.20, "Quad", "In", { To = 0.85 }),
	-- M5 RESET (★ D4): 1st press arms it (red, SURE?) for Window s; the 2nd flips the unfinished daily cards
	Reset = {
		Arm = s(0.12, "Quad", "Out"), -- art -> red, label -> SURE?
		ArmPop = s(0.18, "Quad", "Out", { Peak = 1.08 }),
		Window = 2, -- s: a second press inside it confirms; after it, it disarms
		Disarm = s(0.16, "Quad", "Out", { Delay = 0.12 }), -- after the confirm: back to its dark art
		Dim = s(0.20, "Quad", "Out", { Delay = 0.30, Alpha = 0.55 }), -- used: dimmed to 55 % until ResetsAt
		FlipOut = s(0.09, "Quad", "In", { Delay = 0.10, Stagger = 0.035, To = 0 }), -- each card ScaleY 1 -> 0
		FlipIn = s(0.16, "Back", "Out", { Delay = 0.19, Stagger = 0.035, From = 0 }), -- the new line 0 -> 1
		Dot = { Drops = 3, Size = 0.9 }, -- I8: a dot on each new line
		-- E5 deny (RESET already used): +-7 px, 3 swings, 0.25 s, + its own dark splat (#262626), 3 drops
		Deny = s(0.25, "Linear", "In", { Amplitude = 7, Swings = 3, Drops = 3 }),
	},
	-- M6 claim (★ D3): times from the CLAIM press; the server's answer (ClaimResult) is awaited for the +0.08 part
	Claim = {
		Splat = { Drops = 10 }, -- I5 / I11: the drawn CLAIM splat lands (hidden until this click, D22)
		Claimed = s(0.14, "Quad", "Out", { Delay = 0.08 }), -- CLAIM -> ✓ CLAIMED (dark #1B1B1B, grey text)
		Stripe = s(0.16, "Cubic", "In", { Delay = 0.08, To = 0 }), -- the ready stripe ScaleY 1 -> 0
		SplatDry = s(0.30, "Quad", "In", { Delay = 0.30, To = 0.85 }), -- takes CLAIMED's dark and dries
		Dim = s(0.14, "Quad", "Out", { Delay = 0.08, Alpha = 0.55 }), -- D17: the card stays in place, dimmed
		-- E6: each chip sends Count icons, Stagger apart (+ChipStagger per chip), on a curve to its counter
		Fly = s(0.52, "Cubic", "InOut", { Delay = 0.08, Count = 5, Stagger = 0.04, ChipStagger = 0.06, Peak = 1.35, Size = 30, Spread = 26, Lift = 60, Arc = 120 }),
		-- E7: each icon adds a fifth; the icon bumps x1.18, the number x1.08
		Count = s(0.16, "Quad", "Out"),
		IconBump = s(0.16, "Quad", "Out", { Peak = 1.18 }),
		NumberBump = s(0.16, "Quad", "Out", { Peak = 1.08 }),
		CounterDot = { Drops = 3, Size = 1.6 }, -- I7: the last icon of a chip lands a dot behind its counter
		-- the track: the ring sweeps to the next tier (+ I6), then the pill and tag change and pop (+ I9)
		RingSweep = s(0.30, "Cubic", "Out", { Delay = 0.75 }),
		RingSplat = { Delay = 0.75, Size = 1.05, Hold = 0.20, Fade = 0.35, Drops = 6 },
		PillPop = s(0.24, "Quad", "Out", { Delay = 1.0, Peak = 1.14 }),
		TagPop = s(0.26, "Quad", "Out", { Delay = 1.0, Peak = 1.12 }),
		TagSplat = { Size = 1.1, Hold = 0.20, Drops = 6 },
		Special = s(0.30, "Cubic", "Out", { Delay = 1.15 }), -- "Complete 3 daily challenges" counts the claim
		TierTag = s(0.26, "Quad", "Out", { Delay = 0.90, Peak = 1.12 }), -- a REWARDS tier: the claimable count - 1
		Timeout = 4, -- s: a claim the server never answers lets go (the splat dries, CLAIM stays)
		Deny = s(0.25, "Linear", "In", { Amplitude = 6, Swings = 3 }), -- a refused claim: CLAIM shakes, nothing is paid
	},
	-- M7 the DAILY / RESET timers roll each minute: old text up and out, the new one in from below
	Timer = s(0.18, "Cubic", "Out"),
	-- M8 scroll (touch lists): momentum ease, soft edges (E8) in px of the list window
	Scroll = s(0.45, "Cubic", "Out", { MaxTime = 0.70, EdgeTop = 18, EdgeBottom = 26, Thumb = 5, ThumbMin = 30 }),
	-- M9 close (BACK, B, Backspace): cards fold up bottom-first, then everything fades + shrinks, the ink dries
	Close = {
		CardFold = s(0.09, "Quad", "In", { Stagger = 0.02, To = -10 }), -- fade + Y -10
		Screen = s(0.20, "Cubic", "In", { Delay = 0.04, To = 0.985 }), -- Delay after the last fold starts
		Background = s(0.22, "Cubic", "In", { Delay = 0.04 }),
	},
	-- M11 a mission is done while the screen is open (11-04): PopClaim
	Complete = {
		Bar = s(0.30, "Cubic", "Out"), -- the bar fills to the end, the count counts up
		Chips = s(0.22, "Cubic", "Out", { Delay = 0.30 }), -- the chips slide left (OpenX -> ReadyX)
		Stripe = s(0.15, "Cubic", "Out", { Delay = 0.36, From = 0 }),
		ClaimPop = s(0.28, "Back", "Out", { Delay = 0.38, From = 0 }), -- Visible; UIScale 0 -> 1 (overshoots ~1.1)
		ClaimFade = s(0.12, "Quad", "Out", { Delay = 0.38 }),
	},
	-- E9 the gamepad focus ring: white 4 px + green glow, glides between targets
	Focus = s(0.12, "Cubic", "Out", { Ring = 4, Pad = 8, Fade = 0.12 }),
	-- D16 the "+" tiles: shake + today's "Soon!" bubble
	Soon = {
		Shake = s(0.25, "Linear", "In", { Amplitude = 4, Swings = 3 }),
		Pop = s(0.18, "Back", "Out", { From = 0.6 }),
		FadeIn = s(0.12, "Quad", "Out"),
		FadeOut = s(0.15, "Quad", "In", { Delay = 1.32 }),
		Hold = 1.2,
	},
	-- E8 / I-budget: droplets per quality (the kit's budget)
	Drops = { High = 10, Medium = 6, Low = 0 },
}

-- Switches (CONTRACT §5; nil counts as the value here). InkFx D13, InkSize / InkTimeScale = FinalSettings' ink,
-- Textures D14, CornerSplats D15, ClickSplatSide D23, SelectSplat + ClickBurst D24 / D26, ClaimSplat D22,
-- ClaimSelectSplat D27, ClaimReveal D25.
MissionsMotion.Switches = {
	InkFx = true,
	InkSize = 0.6,
	InkTimeScale = 4,
	Textures = true,
	CornerSplats = true,
	ClickSplatSide = "Left", -- "Center": a click's splat in the bar's middle (before 11-04)
	SelectSplat = "Click", -- "Hover": the button's splat while hovered / focused (earlier 11-04)
	ClickBurst = false, -- true: the 11-04 ink burst on top of the click splat
	ClaimSplat = "OnClick", -- "Rest": CLAIM's drawn splat sits on it at rest, landing with it (D22 before)
	ClaimSelectSplat = true, -- false: CLAIM is click-only like the rest
	ClaimReveal = "PopUp", -- "Dark": a dark CLAIM on unfinished bars (earlier 11-04)
}

-- The design's colours (Figma FinalChallanges 1598:407; preview MS.C / MS.BC / INK). CONTRACT §5 names first.
MissionsMotion.Colors = {
	Green = Color3.fromHex("49F365"), -- CLAIM, DAILY, the open tab; the splats; the ready stripe
	Red = Color3.fromHex("FF3D5E"), -- BACK, SURE?
	Dark = Color3.fromHex("262626"), -- RESET, a closed tab (their click splat)
	Coin = Color3.fromHex("FCC604"), -- the coins "+"
	Gem = Color3.fromHex("2E95FA"), -- the gems "+"
	Claimed = Color3.fromHex("1B1B1B"), -- ✓ CLAIMED's banner
	Pink = Color3.fromHex("F3496E"), -- the ring's ink (I6)
	CardHover = Color3.fromHex("343434"),
	-- more of the design
	Card = Color3.fromHex("282828"),
	Track = Color3.fromHex("151515"), -- bars' track, the Reward Panel
	Grey = Color3.fromHex("9A9A9A"), -- NEXT REWARD
	TabGrey = Color3.fromHex("C8C8C8"), -- a closed tab's / RESET's label
	ClaimedText = Color3.fromHex("8F8F8F"),
	InkDark = Color3.fromHex("1F9C3C"), -- the darker green under a flash (I1)
	Gold = Color3.fromHex("FFC24A"), -- SPECIAL / track tags' text
	GoldInk = Color3.fromHex("FFC83D"), -- I7 coins dot
	BlueInk = Color3.fromHex("3AA8FF"), -- I7 gems dot
	FillGreenTop = Color3.fromHex("AEFFBB"), -- every Challenges bar (Special too, 11-04)
	FillGreen = Color3.fromHex("49F365"),
	FillGoldTop = Color3.fromHex("FFDFA0"), -- the REWARDS stand-in's tiers (D6)
	FillGold = Color3.fromHex("FFC24A"),
	RingTop = Color3.fromHex("FF6A88"),
	RingBottom = Color3.fromHex("E8264E"),
	FocusGlow = Color3.fromHex("49F365"),
}

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

function MissionsMotion.info(spec: Spec, delayExtra: number?): TweenInfo
	return TweenInfo.new(spec.Time, (Enum.EasingStyle :: any)[spec.Style], (Enum.EasingDirection :: any)[spec.Dir], 0, false, (spec.Delay or 0) + (delayExtra or 0))
end

function MissionsMotion.tween(object: Instance, spec: Spec, goal: { [string]: any }, delayExtra: number?): Tween
	local tween = TweenService:Create(object, MissionsMotion.info(spec, delayExtra), goal)
	tween:Play()
	return tween
end

-- eased value of alpha 0..1 with the spec's curve (motion stepped by the binder's own clock)
function MissionsMotion.ease(spec: Spec, alpha: number): number
	if alpha ~= alpha or alpha <= 0 then
		return 0
	elseif alpha >= 1 then
		return 1
	end
	return TweenService:GetValue(alpha, (Enum.EasingStyle :: any)[spec.Style], (Enum.EasingDirection :: any)[spec.Dir])
end

-- eased progress of part `index` (1-based) of a staggered moment, `elapsed` s after the moment began
function MissionsMotion.at(spec: Spec, elapsed: number, index: number?): number
	local start = (spec.Delay or 0) + (spec.Stagger or 0) * ((index or 1) - 1)
	return MissionsMotion.ease(spec, (elapsed - start) / spec.Time)
end

-- the start (s after the moment began) of part `index`
function MissionsMotion.start(spec: Spec, index: number?): number
	return (spec.Delay or 0) + (spec.Stagger or 0) * ((index or 1) - 1)
end

-- 0 -> 1 -> 0 over q = 0..1
function MissionsMotion.bump(q: number): number
	if q ~= q or q <= 0 or q >= 1 then
		return 0
	end
	return math.sin(math.pi * q)
end

-- a pop: 1 -> Peak -> 1 (the preview's popIt: the pop value eases 0 -> 1, the scale is 1 + k * sin(pi * value))
function MissionsMotion.pop(spec: Spec, elapsed: number, index: number?): number
	local start = MissionsMotion.start(spec, index)
	local q = (elapsed - start) / spec.Time
	if q ~= q or q <= 0 or q >= 1 then
		return 1
	end
	return 1 + ((spec.Peak or 1.08) - 1) * MissionsMotion.bump(MissionsMotion.ease(spec, q))
end

-- M3: the press squash, `elapsed` s after the press: 1 -> 0.94 (0.06 Quad In) -> 1 (0.14 Back Out)
function MissionsMotion.press(elapsed: number): number
	local T = MissionsMotion.T.Press
	if elapsed ~= elapsed or elapsed < 0 then
		return 1
	end
	local low = T.Down.To or 0.94
	if elapsed < T.Down.Time then
		return 1 + (low - 1) * MissionsMotion.ease(T.Down, elapsed / T.Down.Time)
	end
	local up = (elapsed - (T.Up.Delay or T.Down.Time)) / T.Up.Time
	if up >= 1 then
		return 1
	end
	return low + (1 - low) * MissionsMotion.ease(T.Up, up)
end

-- E5 / D16: a sideways shake in px, `elapsed` s after it started (0 outside it)
function MissionsMotion.shake(spec: Spec, elapsed: number): number
	local p = (elapsed - (spec.Delay or 0)) / spec.Time
	if p ~= p or p <= 0 or p >= 1 then
		return 0
	end
	local amp = (spec :: any).Amplitude or 7
	local swings = (spec :: any).Swings or 3
	return amp * math.sin(p * math.pi * 2 * swings) * (1 - p)
end

export type CompletePose = {
	Fill: number, -- 0..1: the bar's progress from its old value to the end (and the count with it)
	Chips: number, -- 0..1: OpenX -> ReadyX
	Stripe: number, -- the ready stripe's ScaleY
	ClaimVisible: boolean,
	ClaimScale: number, -- CLAIM's UIScale (overshoots ~1.1)
	ClaimAlpha: number, -- 0..1 (transparency = 1 - alpha)
	Done: boolean,
}

-- M11 (PopClaim): a mission is done while the screen is open; `elapsed` s after that moment
function MissionsMotion.complete(elapsed: number): CompletePose
	local T = MissionsMotion.T.Complete
	local pop = MissionsMotion.at(T.ClaimPop, elapsed)
	local popStart = MissionsMotion.start(T.ClaimPop)
	return {
		Fill = MissionsMotion.at(T.Bar, elapsed),
		Chips = MissionsMotion.at(T.Chips, elapsed),
		Stripe = MissionsMotion.at(T.Stripe, elapsed),
		ClaimVisible = elapsed >= popStart,
		ClaimScale = if elapsed >= popStart then pop else 0,
		ClaimAlpha = MissionsMotion.at(T.ClaimFade, elapsed),
		Done = elapsed >= popStart + T.ClaimPop.Time,
	}
end

export type ClaimPose = {
	Scale: number, -- the press squash
	Claimed: number, -- 0..1: CLAIM -> ✓ CLAIMED cross-fade
	Stripe: number, -- the ready stripe's ScaleY (1 -> 0)
	SplatDry: number, -- 0..1: the drawn splat's dry (x0.85 + fade, colour -> Claimed)
	Dim: number, -- 0..1 of the card's dim (D17)
	Done: boolean,
}

-- M6: the CLAIM button, `elapsed` s after the server's answer is applied (the press squash runs from the click)
function MissionsMotion.claim(elapsed: number, pressAge: number?): ClaimPose
	local T = MissionsMotion.T.Claim
	local dryEnd = MissionsMotion.start(T.SplatDry) + T.SplatDry.Time
	return {
		Scale = MissionsMotion.press(if pressAge ~= nil then pressAge else elapsed),
		Claimed = MissionsMotion.at(T.Claimed, elapsed),
		Stripe = 1 - MissionsMotion.at(T.Stripe, elapsed),
		SplatDry = MissionsMotion.at(T.SplatDry, elapsed),
		Dim = MissionsMotion.at(T.Dim, elapsed),
		Done = elapsed >= dryEnd,
	}
end

-- E6: one reward icon on its quadratic curve from `a` to `b` (board px), icon k of 5 (0-based), u = eased 0..1.
-- Returns its centre and its scale (x Peak mid-flight).
function MissionsMotion.flyPoint(a: Vector2, b: Vector2, k: number, u: number): (Vector2, number)
	local F = MissionsMotion.T.Claim.Fly :: any
	local ox = (k - 2) * (F.Spread or 26)
	local oy = -(F.Lift or 60) - 20 * (k % 2)
	local ax = a.X + ox * math.sin(math.pi * u)
	local mx = (ax + b.X) / 2 + ox
	local my = math.min(a.Y, b.Y) + oy - (F.Arc or 120)
	local x = (1 - u) * (1 - u) * ax + 2 * (1 - u) * u * mx + u * u * b.X
	local y = (1 - u) * (1 - u) * a.Y + 2 * (1 - u) * u * my + u * u * b.Y
	return Vector2.new(x, y), 1 + ((F.Peak or 1.35) - 1) * math.sin(math.pi * math.clamp(u, 0, 1))
end

-- M1: s from the open's start until the last of `cards` list items (tags + cards) has filled its bar
function MissionsMotion.openEnd(cards: number): number
	local T = MissionsMotion.T.Open
	local lastCard = MissionsMotion.start(T.CardSlide, math.max(1, cards))
	return math.max(
		lastCard + (T.BarFill.Delay or 0) + T.BarFill.Time,
		lastCard + (T.ClaimPop.Delay or 0) + T.ClaimPop.Time,
		(T.RingSweep.Delay or 0) + T.RingSweep.Time,
		(T.BackSlide.Delay or 0) + T.BackSlide.Time
	)
end

-- M9: s from the close's start until the screen has faded (n = list items folding)
function MissionsMotion.closeLength(cards: number): number
	local T = MissionsMotion.T.Close
	local folds = (T.CardFold.Stagger or 0) * math.max(0, cards)
	return folds + math.max((T.Screen.Delay or 0) + T.Screen.Time, (T.Background.Delay or 0) + T.Background.Time)
end

MissionsMotion.Fade = Fade

return MissionsMotion
