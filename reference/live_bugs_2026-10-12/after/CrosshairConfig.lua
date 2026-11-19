--!strict
--[[
	CrosshairConfig — the per-class crosshairs, their motion, the squid-mode tilt and the ink gauge beside them
	(2026-10-12, crosshair redesign: reference/crosshair_redesign/PLAN.md). Drawn by
	UIController.MatchHud.Screens.CrosshairRig inside GameplayHUDScreen.Screen.Crosshair.

	Units: HUD design px (the 1920 x 1080 design; the Crosshair box is 200 x 200 of it), degrees, seconds, 1/s rates
	for exponential approaches (value -> target at 1 - exp(-rate * dt)).
	The reference video (RIVALS, a 1440 x 900 window at 2x) was measured frame by frame: its physical px x 2/3 = design
	px, so on a 1440 x 900 screen (where the HUD draws at x0.75) the sizes here match the video exactly.

	Every part is white with a navy outline (LOOK.Outline) so it reads on white floors and on the team's own ink.
	Rollback: the template's Crosshair attribute CrosshairStyle = "Classic" brings back the old Reticle + InkTank.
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
		-- the charge fills; a ring of 16 ticks fills clockwise around the dot, flashing gold at full charge
		Sniper = { Kind = "Brackets", Label = "SNIPER", Height = 37, Sag = 4, Width = 2.8, Dot = 3.4, Rest = 97, Zoomed = 70, Charged = 24, Kick = 62, Ring = 11, RingWidth = 2.4, RingTicks = 16, Segments = 5, PerDeg = 0, Max = 0 },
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
		Outline = Color3.fromRGB(14, 22, 32), -- the HUD's navy, a little darker
		OutlineTransparency = 0.2,
		OutlineWidth = 1.4, -- each side
		Hostile = Color3.fromRGB(255, 76, 86), -- GameplayScreen's enemy-hover red
		Red = Color3.fromRGB(255, 58, 70),
		Gold = Color3.fromRGB(255, 208, 70),
	},

	-- Reduced motion (UiFx): no tilt, no shake; spread, kicks and colours stay.
	Reduced = {
		Tilt = 0,
	},
})
