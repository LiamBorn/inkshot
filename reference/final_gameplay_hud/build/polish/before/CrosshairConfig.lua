--!strict
--[[
	CrosshairConfig — the per-class crosshairs, their motion, the squid-mode tilt and the ink gauge beside them
	(2026-10-12, crosshair redesign: reference/crosshair_redesign/PLAN.md). Drawn by
	UIController.MatchHud.Screens.CrosshairRig inside GameplayHUDScreen.Screen.Crosshair.

	Units: HUD design px (the 1920 x 1080 design; the Crosshair box is 200 x 200 of it), degrees, seconds, 1/s rates
	for exponential approaches (value -> target at 1 - exp(-rate * dt)).
	The reference video (RIVALS, a 1440 x 900 window at 2x) was measured frame by frame: its physical px x 2/3 = design
	px, so on a 1440 x 900 screen (where the HUD draws at x0.75) the sizes here match the video exactly.

	(2026-10-16, GameplayHUDNew D23: reference/gameplay_hud_new/build/crosshair/CHANGES.md) Every part is pure white with
	only a faint soft edge, the reference video's look (Look.Outline at about 26 %, 0.7 px); the 10-12 navy outline is
	Look.Navy. On a hit the whole crosshair takes the hit's colour (HitTint, D22), and ink bubbles rise off the gauge while
	it refills (Bubbles, D24).
	Rollback: the template's Crosshair attribute CrosshairStyle = "Classic" brings back the old Reticle + InkTank.
	Switches (2026-10-16): Switches.SoftEdge / Bubbles / HitTint, or an attribute of the same name = false on
	MatchHud.Screens.CrosshairRig or on the Crosshair box (live).

	(2026-10-19, Trythis HUD: reference/gameplay_hud_trythis/build/arc/CHANGES.md) Arc: the Figma "Ink Arc" (1059:1993)
	that replaces the pill gauge when the Crosshair box has the attribute GaugeStyle = "Arc" (the Trythis template); with
	the attribute absent the pill is drawn exactly as before. GaugeStyle = "Pill" on MatchHud.Screens.CrosshairRig forces
	the pill everywhere (a live kill switch).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type StyleName = "Rifle" | "SMG" | "Sniper" | "Explosive" | "Shotgun" | "Pistol"

return Immutable.deepFreeze({
	-- The six crosshairs. Rest: distance of the parts from the centre with no bloom; PerDeg: px per degree of the gun's
	-- live spread above its first-shot cone (ReticleState.Spread - CrosshairRig.minSpread), up to Max; Kick: px per shot
	-- (decays at Motion.KickClose).
	Styles = {
		-- cross: 4 dashes + dot; arm centre 25 (reference grappler: 38 phys idle, 54 walking)
		Rifle = { Kind = "Cross", Label = "ASSAULT RIFLE", Len = 8, Width = 2.7, Dot = 2.7, Rest = 25, Kick = 5, PerDeg = 4, Max = 62 },
		-- four 48-degree arcs + dot; they shake while spraying
		SMG = { Kind = "Arcs", Label = "SMG", Radius = 17, Arc = 48, Width = 2.7, Dot = 2.7, Kick = 3, Jitter = 1.4, JitterTime = 0.12, PerDeg = 3.4, Max = 48, Segments = 4 },
		-- "( . )": brackets at +-97 (reference distortion: +-145 phys), +-70 zoomed (its aimed value), closing to +-24 as
		-- the charge fills; a ring of 16 ticks fills clockwise around the dot, flashing gold at full charge.
		-- (2026-10-16, D23) Width 3.8: the video's chunky "( )" (2.8 before: Look.Navy.SniperWidth with SoftEdge off)
		Sniper = { Kind = "Brackets", Label = "SNIPER", Height = 37, Sag = 4, Width = 3.8, Dot = 3.4, Rest = 97, Zoomed = 70, Charged = 24, Kick = 62, Ring = 11, RingWidth = 2.4, RingTicks = 16, Segments = 5, PerDeg = 0, Max = 0 },
		-- ring + 4 inward notches + dot; a dashed splash ring only while a rocket is loaded (re-arms with a 45-degree spin)
		Explosive = { Kind = "Blast", Label = "EXPLOSIVE", Radius = 19, Width = 2.6, Notch = 6, Outer = 34, Dashes = 8, DashArc = 18, DashWidth = 2, DashAlpha = 0.55, UnloadedAlpha = 0.45, Dot = 2.7, Kick = 0.6, PerDeg = 3, Max = 30, ArmTime = 0.3 },
		-- pellet ring + 4 outer ticks + dot
		Shotgun = { Kind = "Ring", Label = "SHOTGUN", Radius = 30, Width = 2.3, Tick = 7, TickGap = 3, Dot = 2.7, Kick = 0.24, PerDeg = 3, Max = 40 },
		-- compact cross; a semi-auto click kicks hard and snaps back
		Pistol = { Kind = "Cross", Label = "PISTOL", Len = 6, Width = 2.7, Dot = 2.7, Rest = 17, Kick = 13, PerDeg = 4, Max = 44 },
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
		-- weapon switch: the old one collapses, the new one swings in from wide
		SwitchOut = 0.08,
		SwitchOutScale = 0.45,
		SwitchIn = 0.22,
		SwitchSpread = 34, -- px wider at the start, back-out ease
		SwitchTurn = 30, -- degrees it swings in from (counter-clockwise)
		-- hits (the HUD redesign's pop stays; these are the tick marks)
		HitTicks = 0.16,
		KillTicks = 0.36,
		HitTickRadius = 12,
		HitTickGrow = 6,
		HitTickLen = 8,
		KillTickLen = 11,
		HitTickWidth = 2.6,
		KillTickWidth = 3.2,
		-- reload: arms at 50 %; done: a "ready" pop
		ReloadAlpha = 0.5,
		ReadyPop = 0.16,
		ReadyPopScale = 0.12,
		HostileRate = 25, -- 1/s toward the enemy-hover red
		FullFlash = 0.22, -- s: the sniper ring's gold flash at full charge
		FullFlashGrow = 0.35,
	},

	-- The ink gauge (item 2): the reference's recharge widget, same size and spot. Icon centre (+95.5, +94.5) phys, 46 px
	-- tall; bar 63 x 12 at (+95.5, +140) phys. Design px from the crosshair centre:
	Gauge = {
		IconX = 63.7,
		IconY = 63,
		IconHeight = 30.7,
		IconImage = "rbxassetid://109531835893317", -- white ink drop, 100 x 128 px (reference/crosshair_redesign/build/assets)
		IconPixels = Vector2.new(100, 128),
		-- the drop's navy border: the same drop as a ring, on a canvas 8 px wider each side (116 x 144)
		OutlineImage = "rbxassetid://92395542418214",
		OutlinePixels = Vector2.new(116, 144),
		BarX = 63.7,
		BarY = 93.3,
		BarWidth = 42,
		BarHeight = 8,
		TrackTransparency = 0.66, -- translucent white track
		GhostTransparency = 0.62, -- the drop's unfilled part
		OutlineTransparency = 0.45,
		LowPulseRate = 9, -- rad/s
	},

	Look = {
		White = Color3.new(1, 1, 1),
		-- (2026-10-16, D23) the reference video has no outline: a faint soft edge only, so white still reads on white
		-- floors. A dark back layer 0.7 px wider each side, drawn at Soft.Transparency (about 26 %).
		Outline = Color3.fromRGB(10, 14, 24),
		-- the Stroke Transparency setting's default (SettingsConfig CrosshairOutlineT): with SoftEdge on it draws as
		-- Soft.Transparency; 0 stays solid and 1 none (CrosshairRig.edgeTransparency)
		OutlineTransparency = 0.2,
		OutlineWidth = 0.7, -- each side
		Soft = {
			Transparency = 0.74, -- the default stroke: about 26 % dark
			TrackTransparency = 0.86, -- the gauge bar's edge (Gauge.OutlineTransparency with SoftEdge off)
			DropTransparency = 0.84, -- the drop's edge (OutlineTransparency with SoftEdge off)
		},
		-- SoftEdge off: the 10-12 navy outline and the sniper's 2.8 brackets
		Navy = {
			Outline = Color3.fromRGB(14, 22, 32), -- the HUD's navy, a little darker
			OutlineWidth = 1.4,
			SniperWidth = 2.8,
		},
		Hostile = Color3.fromRGB(255, 76, 86), -- GameplayScreen's enemy-hover red
		Red = Color3.fromRGB(255, 58, 70),
		Gold = Color3.fromRGB(255, 208, 70),
	},

	-- (2026-10-16, GameplayHUDNew D22) On the viewer's hits the whole crosshair (not just the ticks) takes the hit's
	-- colour for Hold s, then eases back over Fade s. A stronger colour (Priority) is never cut short by a weaker hit while
	-- it holds. The tick marks keep Look's white / gold / red. "head" = a headshot or 60+ damage (MatchHud.heavyHit).
	HitTint = {
		Hit = { Color = Color3.new(1, 1, 1), Hold = 0.1, Fade = 0.15, Priority = 1 }, -- a white flash
		Head = { Color = Color3.fromRGB(255, 210, 63), Hold = 0.25, Fade = 0.2, Priority = 2 }, -- #ffd23f
		Kill = { Color = Color3.fromRGB(255, 59, 59), Hold = 0.45, Fade = 0.25, Priority = 3 }, -- #ff3b3b, the splat
	},

	-- (2026-10-16, GameplayHUDNew D24) Recharge bubbles: while the gauge's fill rises (the gun topping up after it stops
	-- firing, a reload, the tank refilling while swimming) bubbles in the gauge's colour (the team's ink) rise off the
	-- bar's filled part and out of the drop, wobble, and pop in a tiny white ring. Design px from the crosshair's centre;
	-- they turn with the rig in squid form. None while full, with reduced motion or while a screen fade owns the HUD.
	Bubbles = {
		Rate = 15, -- per second
		Pool = 18, -- made up front (a bubble lives ~0.9 s)
		DropShare = 0.25, -- the share that rise out of the drop
		Radius = { 1.6, 3.4 }, -- px; a bubble grows from x0.6 to x1.2 as it rises
		Rise = { 10, 22 }, -- px off the bar
		DropRise = { 9, 14 }, -- px out of the drop
		Drift = 3.5, -- px sideways, at most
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
		SoftEdge = true, -- false: the 10-12 navy outline (Look.Navy), sniper brackets 2.8
		Bubbles = true, -- false: no recharge bubbles
		HitTint = true, -- false: only the tick marks colour on a hit
	},

	-- (2026-10-19, Trythis HUD: reference/gameplay_hud_trythis/build/arc/CHANGES.md; plan PLAN.md §5 I1-I7, every
	-- recommended pick) The ink arc: Figma Splatoon UI > InkShot > Trythis > "Ink Arc" (1059:1993), drawn by the rig in
	-- place of the pill when the Crosshair box has GaugeStyle = "Arc". It shows the pill's share (D12 A: the magazine,
	-- the ink tank on a slot without one) with the pill's fade (D13: in on use, out 2 s after full) and turns with the
	-- squid tilt (I7). Design px of the 1920 x 1080 frame; the crosshair's centre is Centre.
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
		-- I4: low (GameplayScreen's low flag): the fill pulses toward red at Gauge.LowPulseRate, up to Mix of the way
		Low = { Color = Color3.fromRGB(255, 75, 75), Mix = 0.6 },
		-- I5: a refused trigger or reload (CrosshairRig:Refused): the arc shakes +-Amplitude px (Rate Hz, Shake s) and
		-- its empty part flashes red Flashes times (Flash s on / off); a call inside Gap s of the last is ignored
		Refused = { Shake = 0.3, Amplitude = 3.2, Rate = 26, Flash = 0.125, Flashes = 2, Color = Color3.fromRGB(255, 75, 75), Opacity = 0.95, Gap = 0.5 },
	},

	-- Reduced motion (UiFx): no tilt, no shake; spread, kicks and colours stay.
	Reduced = {
		Tilt = 0,
	},
})
