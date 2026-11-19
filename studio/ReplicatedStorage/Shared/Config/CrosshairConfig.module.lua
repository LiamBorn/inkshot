--!strict
--[[
	CrosshairConfig — the crosshair (New: the Figma NewCrossHair), the weapon classes behind its motion (Styles), the
	squid-mode tilt and the ink gauge beside it (2026-10-12, crosshair redesign: reference/crosshair_redesign/PLAN.md).
	Drawn by UIController.MatchHud.Screens.CrosshairRig inside GameplayHUDScreen.Screen.Crosshair.

	Units: HUD design px (the 1920 x 1080 design; the Crosshair box is 200 x 200 of it), degrees, seconds, 1/s rates
	for exponential approaches (value -> target at 1 - exp(-rate * dt)).
	The reference video (RIVALS, a 1440 x 900 window at 2x) was measured frame by frame: its physical px x 2/3 = design
	px, so on a 1440 x 900 screen (where the HUD draws at x0.75) the sizes here match the video exactly.

	(2026-10-16, GameplayHUDNew D23: reference/gameplay_hud_new/build/crosshair/CHANGES.md) Every part is pure white with
	only a faint soft edge, the reference video's look (Look.Outline at about 26 %, 0.7 px; 2026-10-28: NewCrossHair's
	charge ticks, its pictures have the edge baked); the 10-12 navy outline is Look.Navy. On a hit the whole crosshair
	takes the hit's colour (HitTint, D22), and ink bubbles rise off the gauge while it refills (Bubbles, D24).
	Rollback: the template's Crosshair attribute CrosshairStyle = "Classic" brings back the old Reticle + InkTank.
	Switches (2026-10-16): Switches.SoftEdge / Bubbles / HitTint, or an attribute of the same name = false on
	MatchHud.Screens.CrosshairRig or on the Crosshair box (live).

	(2026-10-19, Trythis HUD: reference/gameplay_hud_trythis/build/arc/CHANGES.md) Arc: the Figma "Ink Arc" (1059:1993),
	the ink gauge. (2026-10-28, old HUD cleanup stage 1: reference/final_gameplay_hud/build/cleanup) It is the only one:
	the pill gauge (a drop over a bar: Gauge, its edges' Look.Soft values, the bubbles' DropShare / DropRise / Drift) and
	its switches are gone, so every Crosshair box draws the arc whatever its GaugeStyle attribute says. The low pulse's
	rate moved from Gauge.LowPulseRate to Arc.Low.PulseRate.

	(2026-10-27, polish: reference/final_gameplay_hud/build/polish/crosshair/CHANGES.md; PLAN.md §16 H1-H11, D38-D42)
	New: the Figma "NewCrossHair" (1308:2), drawn for every gun (D38).
	(2026-10-28, old HUD cleanup stage 3: reference/final_gameplay_hud/build/cleanup) It is the only crosshair: the six
	per-class drawings' numbers (Styles' sizes and labels, Motion's switch swing-in and hit-marker ticks,
	Look.Navy.SniperWidth) and the NewStyle kill switch are gone, and every Crosshair box draws NewCrossHair whatever
	its CrosshairStyle says ("New", "Rig" or none; GameplayScreen still builds no rig for "Classic"). Styles keeps
	each class's bloom and kick (the Sim) and the rocket's ring numbers.

	(2026-11-18, FinalV5: reference/gameplay_ui_build/crosshair/CHANGES.md; reference/gameplay_ui_plan/PLAN.md round 3
	point 2) AmmoBar: the ammo bar CrosshairRig draws in place of the ink arc on a Crosshair box with ArcLook = "Ticks"
	(the FinalV5 template; every other box keeps the arc): one white tick per round on the board's quarter ring, the
	solid ring for a reload's rise and the grenade's ink. Box attributes: ArcAlways = false (the arc's fade back),
	AmmoBarLook = "Video" (the user's video: dark spent ticks and a dark track).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type StyleName = "Rifle" | "SMG" | "Sniper" | "Explosive" | "Shotgun" | "Pistol"

return Immutable.deepFreeze({
	-- The six weapon classes (CrosshairRig.styleFor picks one per gun). (2026-10-28, old HUD cleanup stage 3) Their
	-- drawings are gone, every class draws NewCrossHair (New below): only what the Sim and NewCrossHair read is left.
	-- PerDeg: px of bloom per degree of the gun's live spread above its first-shot cone (ReticleState.Spread -
	-- CrosshairRig.minSpread), up to Max (NewCrossHair: + New.Classes Grow at Max); Kick: per shot, decaying at
	-- Motion.KickClose (NewCrossHair: + New.Classes Kick per Kick's worth); Kind: "Brackets" (the sniper) sets its kick
	-- on a shot, closing at Motion.SniperKickClose, and its charge fills NewCrossHair's ring with ticks; "Blast" (the
	-- rocket) re-arms that ring; "Ring" / "Blast" kick a ratio of Radius (Inspect().Arms reads it in px).
	Styles = {
		Rifle = { Kind = "Cross", Kick = 5, PerDeg = 4, Max = 62 },
		SMG = { Kind = "Arcs", Kick = 3, PerDeg = 3.4, Max = 48 },
		Sniper = { Kind = "Brackets", Kick = 62, PerDeg = 0, Max = 0 },
		-- UnloadedAlpha: NewCrossHair's ring while no rocket is loaded; ArmTime: s its ticks take to refill it after one
		Explosive = { Kind = "Blast", Radius = 19, UnloadedAlpha = 0.45, Kick = 0.6, PerDeg = 3, Max = 30, ArmTime = 0.3 },
		Shotgun = { Kind = "Ring", Radius = 30, Kick = 0.24, PerDeg = 3, Max = 40 },
		-- a semi-auto click kicks hard and snaps back
		Pistol = { Kind = "Cross", Kick = 13, PerDeg = 4, Max = 44 },
	},

	-- Weapon -> style. A gun not listed falls back on its WeaponConfig Reticle kind (ByReticle), then Default.
	Weapons = {
		InkAK = "Rifle",
		InkBurstRifle = "Rifle",
		InkPistol = "Pistol",
		InkSniper = "Sniper",
		InkRPG = "Explosive",
		InkShotgun = "Shotgun",
	},
	ByReticle = {
		Shooter = "Rifle",
		Charger = "Sniper",
		Blaster = "Explosive",
		Splatling = "SMG",
		Dualies = "SMG",
		Roller = "Rifle",
		Slosher = "Rifle",
	},
	Default = "Rifle",

	Motion = {
		BloomOpen = 30, -- 1/s: ~0.06 s to 85 % (reference: 38 -> 54 px in 2 frames)
		BloomClose = 14, -- 1/s: ~0.13 s to 85 % (reference: 54 -> 38 in ~0.11 s)
		KickClose = 14,
		SniperKickClose = 9, -- reference brackets: 145 -> 241 -> 189 -> 147 over ~0.3 s
		-- Squid mode (item 1; user follow-up: toward the way the player moves). The whole rig (crosshair + gauge) turns
		-- about the screen centre; the centre never moves.
		Tilt = 20, -- degrees: right = clockwise, left = counter-clockwise (reference: 20.0 every time)
		TiltIn = 0.05, -- s ease-out to the side (the reference snaps in one frame); a side switch snaps the same way
		TiltOutTau = 0.075, -- s: exponential settle back upright, 95 % in ~0.22 s (reference: 20 -> 14 -> 10 -> 4 -> 0)
		SquidPop = 27, -- px: the arms burst open on the dive (reference: +40 phys)
		SquidHold = 12, -- px at full swim speed
		SquidSettle = 4, -- 1/s: pop -> hold
		SideDead = 0.3, -- camera-relative sideways movement (-1..1) that picks or changes the side
		-- (2026-10-12, user: "Crosshair shifting right and left when in squid mode") SideTurn (45 deg/s of camera turn
		-- picking the side while moving straight) is gone: steering with the mouse flipped the tilt on every turn.
		SidePop = 10, -- px: the arms open a little again on a side switch
		-- (2026-10-28, old HUD cleanup stage 3) the per-class switch swing-in (SwitchOut / SwitchOutScale / SwitchIn /
		-- SwitchSpread / SwitchTurn) and hit-marker ticks (HitTicks ... KillTickWidth) went with their drawings:
		-- NewCrossHair's switch is New.Switch and it draws no hit ticks
		-- reload: NewCrossHair's lines at 50 %; done: a "ready" pop of its ring
		ReloadAlpha = 0.5,
		ReadyPop = 0.16,
		ReadyPopScale = 0.12,
		HostileRate = 25, -- 1/s toward the enemy-hover red
		FullFlash = 0.22, -- s: the sniper's charge ticks' gold flash at full charge
		FullFlashGrow = 0.35,
	},

	Look = {
		White = Color3.new(1, 1, 1),
		-- (2026-10-16, D23) the reference video has no outline: a faint soft edge only, so white still reads on white
		-- floors. A dark back layer 0.7 px wider each side, drawn at Soft.Transparency (about 26 %). (2026-10-28)
		-- NewCrossHair's charge ticks; its pictures have their edge baked.
		Outline = Color3.fromRGB(10, 14, 24),
		-- the Stroke Transparency setting's default (SettingsConfig CrosshairOutlineT): with SoftEdge on it draws as
		-- Soft.Transparency; 0 stays solid and 1 none (CrosshairRig.edgeTransparency)
		OutlineTransparency = 0.2,
		OutlineWidth = 0.7, -- each side
		Soft = {
			Transparency = 0.74, -- the default stroke: about 26 % dark
		},
		-- SoftEdge off: the 10-12 navy outline (2026-10-28: the charge ticks'; the sniper's 2.8 brackets are gone)
		Navy = {
			Outline = Color3.fromRGB(14, 22, 32), -- the HUD's navy, a little darker
			OutlineWidth = 1.4,
		},
		Hostile = Color3.fromRGB(255, 76, 86), -- GameplayScreen's enemy-hover red
		Red = Color3.fromRGB(255, 58, 70),
		Gold = Color3.fromRGB(255, 208, 70),
	},

	-- (2026-10-16, GameplayHUDNew D22) On the viewer's hits the whole crosshair takes the hit's colour for Hold s, then
	-- eases back over Fade s. A stronger colour (Priority) is never cut short by a weaker hit while it holds. "head" = a
	-- headshot or 60+ damage (MatchHud.heavyHit). (2026-10-28) NewCrossHair draws no hit ticks: the Head gold is what
	-- marks a headshot on the crosshair.
	HitTint = {
		Hit = { Color = Color3.new(1, 1, 1), Hold = 0.1, Fade = 0.15, Priority = 1 }, -- a white flash
		Head = { Color = Color3.fromRGB(255, 210, 63), Hold = 0.25, Fade = 0.2, Priority = 2 }, -- #ffd23f
		Kill = { Color = Color3.fromRGB(255, 59, 59), Hold = 0.45, Fade = 0.25, Priority = 3 }, -- #ff3b3b, the splat
	},

	-- (2026-10-16, GameplayHUDNew D24) Recharge bubbles: while the gauge's fill rises (the gun topping up after it stops
	-- firing, a reload, the tank refilling while swimming) bubbles in the gauge's colour (the team's ink) rise off the
	-- ink arc's outer side (Arc.Bubbles; 2026-10-28: the pill's bar and drop are gone), wobble, and pop in a tiny white
	-- ring. Design px from the crosshair's centre; they turn with the rig in squid form. None while full, with reduced
	-- motion or while a screen fade owns the HUD.
	Bubbles = {
		Rate = 15, -- per second
		Pool = 18, -- made up front (a bubble lives ~0.9 s)
		Radius = { 1.6, 3.4 }, -- px; a bubble grows from x0.6 to x1.2 as it rises
		Rise = { 10, 22 }, -- px out off the arc
		Wobble = 1.1, -- px
		WobbleRate = 9, -- radians over a life
		Life = { 0.5, 0.8 }, -- s
		FadeIn = 0.15, -- share of the life
		Pop = 0.12, -- s: the white ring
		PopFrom = 1.2, -- the ring's radius from x1.2 to x2 the bubble's
		PopGrow = 0.8,
		RimWidth = 0.7,
		RingWidth = 0.8,
		BodyOpacity = 0.9,
		RimOpacity = 0.85,
		Shine = 0.3, -- the highlight's radius, x the bubble's, up-left of its centre
		ShineOffset = 0.35,
		MinRise = 0.02, -- share per second the fill must rise for it to count as refilling
		RiseHold = 0.2, -- s it still counts after the fill last rose
		Full = 0.995, -- no new bubbles from here
		MinGauge = 0.3, -- the gauge must be at least this shown
		SwitchQuiet = 0.35, -- s with no new bubbles after a gun switch (the fill eases to the new gun's)
	},

	-- (2026-10-16, GameplayHUDNew) Rollback switches. An attribute of the same name = false on
	-- MatchHud.Screens.CrosshairRig or on the Crosshair box turns one off live.
	Switches = {
		SoftEdge = true, -- false: the 10-12 navy outline (Look.Navy) on the charge ticks
		Bubbles = true, -- false: no recharge bubbles
		HitTint = true, -- false: no hit colour (2026-10-28: NewCrossHair has no tick marks to colour instead)
	},

	-- (2026-10-19, Trythis HUD: reference/gameplay_hud_trythis/build/arc/CHANGES.md; plan PLAN.md §5 I1-I7, every
	-- recommended pick) The ink arc: Figma Splatoon UI > InkShot > Trythis > "Ink Arc" (1059:1993), the rig's ink gauge
	-- (2026-10-28: the only one, on every Crosshair box). It shows the gauge's share (D12 A: the magazine, the ink tank on
	-- a slot without one) with its fade (D13: in on use, out 2 s after full) and turns with the squid tilt (I7). Design
	-- px of the 1920 x 1080 frame; the crosshair's centre is Centre.
	Arc = {
		Centre = Vector2.new(960, 540),
		-- the path, top end to bottom end: two cubics (start, control, control, end); it fills from the bottom end up
		Path = {
			{ Vector2.new(981.2, 497.2), Vector2.new(988.881, 509.029), Vector2.new(992.969, 522.831), Vector2.new(992.969, 536.934) },
			{ Vector2.new(992.969, 536.934), Vector2.new(992.969, 551.038), Vector2.new(988.881, 564.84), Vector2.new(981.2, 576.669) },
		},
		Steps = 64, -- polyline points per cubic in the rig's length table
		-- every arc picture shares this box (design px from the centre), rendered at 4x (120 x 392 px, round caps) by
		-- reference/gameplay_hud_trythis/build/arc/art/render_arc.py
		Box = { X = 12, Y = -52, Width = 30, Height = 98 },
		Pivot = Vector2.new(27, -3), -- the full pop's centre: the arc's middle (Figma (987, 537))
		TrackImage = "rbxassetid://127902056739413", -- outline #0A0712 11.52 px under the track #2A2440 6.72 px (baked)
		StrokeImage = "rbxassetid://135340527120985", -- white 6.72 px: the fill, the ghost and the red flash (tinted)
		ShineImage = "rbxassetid://91332740625779", -- white 7.6 px: the shine when it fills
		HighlightImage = "rbxassetid://107459641280816", -- white 2.11 px: the light line (moved (1.4, 0.6), 2.5 px in from each end)
		DotImage = "rbxassetid://84401350923897", -- a white disc: the round ends at the crop lines, the meniscus
		TrackColor = Color3.fromRGB(42, 36, 64), -- #2A2440: the ghost and the red flash are drawn solid, pre-mixed over it
		Width = 6.72, -- the fill's stroke (its round end's diameter)
		HighlightWidth = 2.11,
		HighlightOffset = Vector2.new(1.4, 0.6), -- toward the outer side
		HighlightInset = 2.5, -- px along the arc: the light line stops this short of the fill's ends
		HighlightMin = 0.06, -- no light line under this share
		HighlightLighten = 0.42, -- the light line's colour: the ink this far toward white (pink #fd3ae4 -> ~#ff8df2)
		Edge = 0.5, -- px: the crops' soft edge
		EmptyShare = 0.002, -- no fill under this share
		FullShare = 0.999, -- full from here (no crop: the picture's own round end)
		-- I1: a pale "spent" ghost over the fill: holds Hold s after a shot, then drains at Drain / s, never more than Max
		-- over the fill; none while a gun switch eases the share (SwitchQuiet s)
		Ghost = { Hold = 0.18, Drain = 1.6, Max = 0.14, Lighten = 0.7, Opacity = 0.9, Drop = 0.002, SwitchQuiet = 0.5 },
		-- I2: while the share rises, a bright meniscus pulses on the fill's top end and the rig's ink bubbles (Bubbles
		-- above: rate, sizes, rise, life, pop) rise off the arc's outer side, from the top Behind of the fill
		Meniscus = { Radius = 2.6, Opacity = 0.65, Pulse = 0.3, Period = 0.25, MinFill = 0.02 },
		Bubbles = { Behind = 0.3, From = 0.02, Up = 8, InnerShare = 0 }, -- (the preview sent 0.25 inward; the plan: outer side)
		-- I3: on reaching full a white shine runs up the arc (Shine s, a Length px band Lead px behind its front) and the
		-- arc pops x PopScale about Pivot; not for a gun switch's ease to a fuller gun (Quiet s after the switch)
		Full = { Shine = 0.3, Length = 14, Lead = 8, Feather = 3, Opacity = 0.95, Pop = 0.3, PopScale = 1.1, Quiet = 0.7 },
		-- I4: low (GameplayScreen's low flag): the fill pulses toward red at PulseRate rad/s, up to Mix of the way
		-- (2026-10-28, old HUD cleanup stage 1: PulseRate was the pill's Gauge.LowPulseRate)
		Low = { Color = Color3.fromRGB(255, 75, 75), Mix = 0.6, PulseRate = 9 },
		-- I5: a refused trigger or reload (CrosshairRig:Refused): the arc shakes +-Amplitude px (Rate Hz, Shake s) and
		-- its empty part flashes red Flashes times (Flash s on / off); a call inside Gap s of the last is ignored
		Refused = { Shake = 0.3, Amplitude = 3.2, Rate = 26, Flash = 0.125, Flashes = 2, Color = Color3.fromRGB(255, 75, 75), Opacity = 0.95, Gap = 0.5 },
	},

	-- (2026-10-27, polish: reference/final_gameplay_hud/build/polish/crosshair/CHANGES.md; PLAN.md §16 "NewCrossHair"
	-- H1-H11, every recommended pick D38-D42) The Figma NewCrossHair (Splatoon UI > InkShot > NewPolishedGameplay >
	-- NewCrossHair 1308:2), drawn by the rig for EVERY gun (D38; 2026-10-28: on every Crosshair box, the only
	-- crosshair). Design px from the crosshair's centre; the motion numbers are the plan preview's (preview/src/final.js
	-- "NEWCROSSHAIR").
	New = {
		-- the pictures (2x, white with the drawn glows baked; tinted with the rig's colour: build/polish/CONTRACT.md)
		RingImage = "rbxassetid://71385350160873", -- 138 px = a 69 px box: the 58.4 px ring (2 px, white at 48 %)
		DotImage = "rbxassetid://101600187796117", -- 38 px = a 19 px box: the 8.4 px dot
		LineImages = {
			TL = "rbxassetid://90526589149233", -- rising (lower left to upper right)
			TR = "rbxassetid://82634968309458", -- falling (upper left to lower right)
			BR = "rbxassetid://93523841522781", -- rising
			BL = "rbxassetid://126226550603299", -- falling
		},
		RingBox = 69,
		DotBox = 19,
		LineBox = 31,
		RingRadius = 29.2, -- the ring stroke's centre line
		RingOpacity = 0.48, -- the ring art's own; a native ring over it (2 px) adds the rest (hostile, the hit flashes)
		RingWidth = 2,
		LineHalf = 12.5 / math.sqrt(2), -- px: each line runs this far each way in x and y from its centre (5 px round caps)
		LineCap = 2.5,
		-- the pictures' centres as the import draws them (their baked dark edges sit a little down-right) and the ring
		-- stroke's centre (StarterGui.UI.Drafts.NewPolishedHUDScreen_Import, 0.00 px)
		RingArt = Vector2.new(0.25, 0.25),
		DotArt = Vector2.new(0.25, 0.25),
		LineArt = Vector2.new(0.15, 0.15),
		RingCentre = Vector2.new(-0.05, -0.05),
		Spread = Vector2.new(177, 56), -- the line centres at rest: the drawing is the rifle's rest (H3)
		Diamond = 52, -- the splat diamond's line centres (+-52, +-52): it frames the ring and the ink arc (H5)
		MinSpread = 0.45, -- the spread factor's floor: the lines' inner ends stay clear of the ink arc (H11)
		-- per class (D38, H3): Rest = the spread factor at rest; Kick = added per shot's worth of the style's kick (Sim
		-- Kick / Styles[class].Kick, closing at Motion.KickClose); Grow = added at the style's full bloom (Gap / Max)
		Classes = {
			Rifle = { Rest = 1, Kick = 0.05, Grow = 0.14 },
			Pistol = { Rest = 0.85, Kick = 0.14, Grow = 0.05 },
			SMG = { Rest = 1.1, Kick = 0.04, Grow = 0.18 },
			Shotgun = { Rest = 1.3, Kick = 0.34, Grow = 0 },
			Sniper = { Rest = 1, Kick = 0.45, Grow = 0 },
			Explosive = { Rest = 1, Kick = 0.2, Grow = 0 },
		},
		-- H1: the land (first show, the HUD's reticle entrance at match start / a respawn, Reset): the ring draws itself
		-- clockwise from 12 o'clock (cubic out), the dot pops 0 -> 1.3 -> 1 from DotDelay, the lines fly in from x1.6 (back
		-- out 1.4), Stagger s apart (TL, TR, BR, BL), fading in over LineFade. An entrance = the HUD's reticle pose shows
		-- again or its scale drops under Entering.
		Land = { Ring = 0.3, DotDelay = 0.1, Dot = 0.2, DotPeak = 1.3, LineFrom = 1.6, LineTime = 0.32, LineBack = 1.4, Stagger = 0.04, LineFade = 0.1, Entering = 0.5 },
		-- H2: a shot bumps the dot x1.25 (0.08 s) and the ring x1.03 (0.1 s); the lines kick by the class's Kick
		Shot = { Dot = 1.25, DotTime = 0.08, Ring = 1.03, RingTime = 0.1 },
		-- H4: a hit pinches the lines in 14 % (In s quart out, back over Out s); a headshot pops the dot x1.7 (0.22 s)
		Hit = { Pinch = 0.14, In = 0.05, Out = 0.11, HeadDot = 1.7, HeadDotTime = 0.22 },
		-- the ring's flash to full opacity: held Hold s, then down over Fade s
		Flash = {
			Hit = { Hold = 0, Fade = 0.16 },
			Head = { Hold = 0.1, Fade = 0.2 },
			Kill = { Hold = 0.25, Fade = 0.2 },
		},
		-- H5: a splat closes the lines into the diamond (In s quart out), holds until Hold s, springs back out over Back s
		-- (back out with Overshoot); the ring pops x1.3 (0.3 s), the dot x1.4 (0.3 s), the native ring widens RingWiden px
		Splat = { In = 0.09, Hold = 0.22, Back = 0.33, Overshoot = 1.8, Ring = 1.3, RingTime = 0.3, Dot = 1.4, DotTime = 0.3, RingWiden = 1 },
		-- H5: a ring of the team's ink (the gauge's colour) bursts from r From to To over Time s (cubic out), Width -> Width x
		-- (1 - Thin), fading from Opacity; it starts outside the ink arc's farthest point (r 62.96)
		Burst = { From = 68, To = 118, Time = 0.42, Width = 6, Thin = 0.6, Opacity = 0.95, Pool = 2 },
		-- H5: PerLine droplets off each line's diamond spot within +-Arc/2 degrees of its outward diagonal (InkSplat.drops /
		-- drop at TimeScale, Radius px, Gravity px/s^2 screen-down), round frames in the ink with a thin dark stroke. A
		-- droplet fades out over Clear px before it could reach the ink arc (H11: nothing crosses it).
		Drops = {
			PerLine = 2,
			Arc = 60,
			Distance = { 0.9, 1.6 },
			Size = { 6, 9 },
			Radius = 22,
			Start = 0.3,
			Drag = 9,
			Gravity = 420,
			Hold = 0.22,
			HoldJitter = 0.2,
			Delay = 0.025,
			Fade = 0.25,
			TimeScale = 1.6,
			Stroke = 1.4,
			StrokeColor = Color3.fromRGB(10, 7, 18), -- #0A0712
			Clear = 4,
			Pool = 16,
		},
		-- H3: a gun switch shrinks the lines where they are to Length (Out s, cubic out) and fades them, then grows them
		-- back (In s, back out with Back) while the spread eases to the new class's rest (Motion.BloomOpen / BloomClose)
		Switch = { Out = 0.08, In = 0.22, Length = 0.2, Back = 1.6 },
		-- H7: aiming (the weapon's zoom, eased over Time s) brings the lines in to x Lines and the ring to x Ring
		Aim = { Lines = 0.5, Ring = 0.85, Time = 0.15 },
		-- H8: Ink Form dims the lines, the ring and the dot to Alpha (tau s); the ink arc keeps its strength
		Squid = { Alpha = 0.3, Tau = 0.04 },
		Hostile = { Ring = 0.75 }, -- H6: an enemy under the aim: the ring at 75 % (and everything red)
		-- H9: the sniper's charge and the rocket's re-arm fill the ring with Count ticks clockwise from the top
		-- (Motion.FullFlash: a gold flash at full charge); a re-armed rocket pops the ring x ArmPop
		Ticks = { Count = 16, Width = 2.4, ArmPop = 1.15, ArmPopTime = 0.22 },
		-- H11: the ink arc's drawn spot: Arc.Path (the 10-21 spot) moved by ArcOffset; its outline is ArcHalf each side
		ArcOffset = Vector2.new(19.91, 3.11),
		ArcHalf = 11.52 / 2,
	},

	-- (2026-11-18, FinalV5: reference/gameplay_ui_build/crosshair/CHANGES.md; reference/gameplay_ui_plan/PLAN.md round 3
	-- point 2, D24 / D25, §5 M6-M9 / M14) The ammo bar, drawn by CrosshairRig in place of the ink arc on a Crosshair box
	-- with ArcLook = "Ticks" (the FinalV5 template): one tick per round of the gun in hand on the board's quarter ring
	-- (Figma GameplayShowcase 2214:2339, "Ammo Bar" 2396:32), lit from its bottom end, and the drawn solid ring (2352:167,
	-- the AmmoRing picture) for a reload's rise and the grenade's ink. Design px from the crosshair's centre; angles in
	-- degrees clockwise from screen right (90 = straight down). The motion numbers are the plan preview's
	-- (preview/gameplayui.js buildTicks, setArc, ui._empty, ui._reload).
	AmmoBar = {
		Centre = Vector2.new(3, 1), -- the ring's centre (board 963, 541)
		Inner = 56.4,
		Outer = 64.8,
		From = 90, -- the bottom end: the first round, where the ticks light from
		To = 0, -- the top-right end
		RingImage = "rbxassetid://89660530223561", -- AmmoRing: the white quarter ring r 56.4-64.8, its centre the top-left
		RingBox = 64.8, -- the picture's box (its top-left corner on Centre)
		-- a tick's share of its step: Share, ShareFew with Few rounds or fewer (the board's 30 ticks)
		Share = 0.7,
		ShareFew = 0.8,
		Few = 12,
		Pool = 64, -- tick Frames made at the bind; a bigger magazine draws the solid ring as its share
		Lit = { Color = Color3.new(1, 1, 1), Opacity = 0.95 }, -- white, not team ink
		-- the spent ticks and the track under the solid ring, by the box's AmmoBarLook: "Plan" (the default: white 22 %,
		-- no track) or "Video" (the user's video, measured 2026-11-18: black about 62 % for both)
		Looks = {
			Plan = { Spent = { Color = Color3.new(1, 1, 1), Opacity = 0.22 }, Track = { Color = Color3.new(1, 1, 1), Opacity = 0 } },
			Video = { Spent = { Color = Color3.new(0, 0, 0), Opacity = 0.62 }, Track = { Color = Color3.new(0, 0, 0), Opacity = 0.62 } },
		},
		Empty = { Color = Color3.fromRGB(244, 52, 118), Opacity = 0.82, Time = 0.45 }, -- M7: #F43476, one flash (quad out)
		Hide = 0.08, -- M8: s the ticks take to hide when a reload starts (quad out)
		Pop = { Scale = 1.06, Time = 0.22 }, -- M9: a landed reload pops the bar 1.06 -> 1 (quad out) about Centre
		Predict = 0.5, -- s a shot's tick stays dim before the record's Ammo takes it (else it lights again)
		Landed = 0.4, -- s a landed reload shows full while the record's Ammo hasn't arrived
		EndSlack = 0.3, -- s: a reload that stops earlier than this before its end was cut short (no pop)
		ReloadTime = 1.6, -- s: a reload's length when neither ReloadEndsAt nor the gun's Magazine gives one
		Edge = 0.6, -- px: the solid ring's soft front
		MinShare = 0.002, -- no solid ring under this share
		FullShare = 0.999, -- uncut from here
	},

	-- Reduced motion (UiFx): no tilt, no shake; spread, kicks and colours stay.
	Reduced = {
		Tilt = 0,
	},
})
