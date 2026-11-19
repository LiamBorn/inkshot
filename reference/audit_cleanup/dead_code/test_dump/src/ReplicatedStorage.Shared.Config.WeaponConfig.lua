--!strict
--[[
	WeaponConfig — every main-weapon number (balance lives here; archetype modules hold behaviour only).

	Values follow INKWAVE @ 53b9aa3 (Documentation/Reference/INKWAVE_Weapons.md §A, §B) converted at
	4 studs per metre (distances, speeds and accelerations x4; times, damage and ink unchanged).
	Keys of `Weapons` MUST equal the weapon ids of Shared/Config/ItemCatalog (checked by
	Tests/Weapons/WeaponConfig.spec).

	`Framework` holds the shared rules (aim, muzzle, projectile integration, validation tolerances).
	`Weapons.<Id>` common fields are read by the framework (Shared/Weapons/WeaponData types them);
	archetype-specific blocks (Roller, Charger, Blaster, Dualies, Slosher, Splatling) are data only
	until their archetype modules exist (Chat 12 owns those entries and their behaviour).
	Owner: Chat 07 (framework + Spritzer); archetype entries: Chat 12.

	Ivory arsenal (2026-10-03): the Spritzer, Twinfin Dualies, Popper Blaster and Glint Charger were
	replaced by the Ink AK (Spritzer numbers), Ink Burst Rifle (Shooter + `Burst`), Ink Shotgun (Shooter +
	`Pellets`) and Ink Sniper (Glint Charger numbers); the Ink RPG (Blaster + `Blaster.Rocket`) and the Ink
	Pistol (Shooter + `SemiAuto`: one shot per trigger press) were added.
	Shooter variant blocks (Archetypes/Common/ShooterRules): `Burst = { Shots, ShotInterval }` fires
	Shots rounds ShotInterval apart, then FireInterval before the next burst; `Pellets = { Count, Cone,
	VerticalScale }` fires Count rounds per shot inside Cone degrees. `Sound` picks the shot cues
	(FXController/FeedbackMap; default: the archetype). Hand-held models: ReplicatedStorage.WeaponModels.

	Wave H (Chat 32, Documentation/WAVE_H.md §4.4; 200-HP combatants): every weapon has a `Slot`
	("Primary" | "Secondary" | "Utility", Shared/Weapons/WeaponSlots), the seven Ivory weapons a
	`Magazine = { Size, ReloadTime, InkPerRound }` (shots spend rounds, not ink; a reload draws
	InkPerRound x the missing rounds from the ink tank, partially when the tank is low:
	Shared/Weapons/Magazine + Arsenal). Direct hits (rounds and hitscans, never splash) are scaled by the
	victim's hit zone (Framework.HitZones; a weapon's `Zones` overrides multipliers). `Falloff = { Start,
	End, MinScale }` scales a round's damage by the distance it flew (the shotgun). `Retired` weapons
	(Swell Roller, Tidebucket Slosher, Gyre Splatling) keep working (Gun Game, specs) but leave the wave H
	loadouts (no magazine: they still spend ink per shot). Body damage numbers below; the
	head / limb numbers are x1.75 / x0.8 rounded (shotgun head x1.5).

	Range (Chat 42, the user's request of 2026-10-04 "the bullets should travel a bit further"): every wave H
	gun reaches ~28 % further and its rounds drop later (longer straight phase). Measured live from a kid
	standing on flat ground, level shot (Tests/Weapons/Playtest/RangeProbe; before -> after, studs from the
	feet): AK 51.6 -> 68.3 (drop starts 17.9 -> 31.0), Pistol 61.7 -> 65.8, Burst Rifle 65.7 -> 84.4, Shotgun
	40.7 -> 52.4 (mid-air at its lifetime), RPG 78 -> 100.6 (explodes mid-air), Sniper beam 108 -> 138;
	`Range` (ballistic solve window: rounds reach the crosshair point inside it, bots, aim assist) x1.28: AK 64,
	Pistol 59, Burst Rifle 77, Shotgun 36, RPG 98, Sniper 138. Identity kept: shotgun short, pistol < AK <
	burst rifle < sniper (the pistol used to out-reach the AK physically; it now stays below it). The server
	simulation, the client prediction / predicted ink, the renderer and the bots all read these blocks.

	Zoom (2026-10-07, the user's request: zoom in on a gun for a more accurate aim; Shared/Weapons/Zoom): every
	gun has a `Zoom = { FovKick, Boom, SpreadScale, PelletScale?, InTime, MoveSpeed }` block. Hold the right mouse
	button (pad: click the left stick; touch: the ZOOM button) and the camera moves in over the shoulder with a
	narrower FOV, the look slows to match, the walk slows to MoveSpeed and, over InTime, the spread cone shrinks
	to SpreadScale (the shotgun's pellet cone to PelletScale). The server tracks the zoom from RequestWeaponAction
	BeginZoom / EndZoom and resolves every shot's cone with it. The sniper (no spread) gets a stronger scope.
	Bots never zoom.

	Straight shots (2026-10-12, the user's request: "remove the ink drop, make it shoot straight, but add a little
	bit of a bullet drop", RIVALS reference video in reference/bullet_drop): every shooter round flies DEAD STRAIGHT
	(no gravity, no drag) across its gun's whole `Range` (StraightTime = Range / Speed), so it meets the crosshair
	point without the old upward lob (the ballistic solve now changes nothing inside Range). Past Range a light
	gravity (100 studs/s^2, drag 0.5) bends it down a little: a level shot from the chest (Tests/Weapons/WeaponRange,
	before -> after, studs from the feet) dips one stud at AK 89 / Pistol 81 / Burst Rifle 105 and lands at AK
	68 -> 109, Pistol 66 -> 100, Burst Rifle 84 -> 128 (was a 12-degree plunge at the end of the old reach, now
	10-11 degrees 40-50 studs further out). Shorter lifetimes end a round fired into the sky at ~124 / 112 / 135
	studs (below the sniper's 138). The shotgun's pellets fly straight across its 36-stud Range and still fade
	out mid-air around 52 studs. Speeds, Range (bots, aim assist, the solve window), damage and paint sizes are
	unchanged; a longer flight drips trail paint for longer (a level AK shot ~21 drips instead of ~14).
	Rollback: the previous numbers are in reference/bullet_drop/backup/WeaponConfig.lua.

	Balance (2026-11-03, the user's request "allow me to edit the balancing between all the Weapons & Abilities";
	reference/weapon_balance): Shared.Config.BalanceConfig overrides the numbers below while this module loads (one
	file for every weapon and ability, written by the Balance Editor page). The game runs BalanceConfig's numbers; these
	are the fallback (BalanceConfig's attribute Enabled = false). New: Framework.Magazine.TopUpDelay (was the constant
	Arsenal.TopUpDelay) and a weapon's `Cooldown` (s after each shot before it fires again; the Ink RPG, shown on the
	HUD's G slot through GrenadeLockedUntil; Shared/Weapons/Arsenal).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

local config = {
	Framework = {
		-- Projectiles (server and client) integrate with this fixed step so trajectories match everywhere.
		SimulationStep = 1 / 60,
		MaxStepsPerFrame = 12, -- per projectile per frame after a hitch (the rest waits for the next frame)
		KillPlaneY = -13.6, -- rounds below this die (INKWAVE waterY - 1.8 m)
		ActorBroadphase = 12, -- |dx| and |dz| window before the exact capsule test (INKWAVE 3 m)

		-- Aim (INKWAVE player.js:148-191, weapons.js:669-730).
		AimPointDistance = 280, -- crosshair ray length (70 m)
		MinConvergeDistance = 8, -- closer (or behind) aim points fire along the camera ray (2 m)
		ChestHeightKid = 4.2, -- chest above the feet (1.05 m); muzzle checks and fallbacks start here
		ChestHeightSquid = 1.6, -- 0.4 m
		-- Gameplay muzzle in the aim frame, from the chest (right, up, forward along the aim). Visual
		-- muzzles (CharacterVisualController:GetAttachment) are cosmetic only.
		MuzzleRight = 1.0,
		MuzzleUp = 0,
		MuzzleForward = 2.0,
		MuzzleFallbackForward = 1.2, -- chest + aim * 0.3 m when the muzzle is inside geometry
		BallisticSolve = {
			MinDistance = 6, -- horizontal distance window [1.5 m, weapon range]
			MaxPitch = 1.2, -- radians (68.8 degrees)
			Tolerance = 1, -- abandon when the residual exceeds 0.25 m
			MaxCorrection = 0.35, -- radians (20.1 degrees)
			Iterations = 8,
		},
		SpreadVerticalScale = 0.55, -- the spread cone is an ellipse, flatter vertically

		-- Firing feel (client).
		MaxShotsPerFrame = 3, -- cooldown accumulator cap (INKWAVE)
		FiringLinger = 0.35, -- firing move speed lingers this long after the trigger (firingT)
		FireFacingTime = 0.5, -- the body faces the aim this long after a shot
		EmptyClickInterval = 0.45, -- out-of-ink click repeat guard
		LowInkThreshold = 18, -- reticle LowInk (PlayerConfig.Ink.LowInkThreshold)

		-- Paint from projectiles (INKWAVE weapons.js:1172-1218).
		ImpactNormalOffset = 0.56, -- impact splat centre pushed out of the surface (0.14 m)
		TrailProbeDistance = 16, -- trail drips look this far down (4 m)

		-- Remote (cosmetic) shots.
		RemoteShotMaxCatchUp = 0.1, -- seconds a remote tracer is fast-forwarded at most
		RemoteShotMaxDistance = 600, -- studs: ShotFired only goes to players whose character is this close

		-- Server validation tolerances (NetworkConfig holds the transport bounds).
		Validation = {
			IntervalTolerance = 0.015, -- ClientTime spacing may undershoot the fire interval by this (s)
			BurstShots = 3, -- extra shots that may ARRIVE back to back (network bunching)
			-- (2026-10-12, live fix: shots) seconds of arrival gap (a network hiccup) the arrival budget may add on top
			-- of BurstShots, so every shot queued during it passes (= NetworkConfig.MaxClientTimeSkew: older shots fail
			-- ClockSkew anyway); ClientTime spacing still holds the fire rate. Was a fixed 4 intervals (0.26 s Splatling).
			BurstSeconds = 1,
			MaxFutureSkew = 0.25, -- ClientTime may lead the server clock by at most this (s)
			InterpolationDelay = 0.05, -- added to the measured latency when rewinding victims (s)
			MuzzleSlack = 2, -- studs on top of NetworkConfig.MaxMuzzleOffset
			MuzzleHistoryWindow = 0.15, -- extra seconds of the shooter's history searched for the chest
			-- (2026-10-12, live fix: shots) the server's copy of a moving player trails its client (jump pads ~89
			-- studs/s, falls up to 160, dolphin jumps, ping jitter): an origin too far from every chest in the history is
			-- also judged against the newest chest carried along the server-observed velocity (no carry through a wall)
			-- for one-way latency + OriginLeadSlack seconds, at most OriginLeadMax, the carry capped at
			-- OriginLeadMaxDistance studs. Bots have no lead (their positions are the server's).
			OriginLeadSlack = 0.1, -- s on top of the measured one-way latency
			OriginLeadMax = 0.35, -- s: the longest carry
			OriginLeadMaxDistance = 36, -- studs: the carry never reaches further (160 studs/s for 0.225 s)
			OriginLeadVelocitySpan = 0.1, -- s of hit history the carry velocity is measured over
			HistoryDuration = 1.0, -- seconds of hitbox history kept per combatant
		},

		-- Upper-body aim relay (AimUpdate -> AimSnapshots).
		Aim = {
			SendInterval = 0.05, -- client AimUpdate at most 20 Hz
			MinDelta = 0.01, -- radians of change before a new AimUpdate is sent
			KeepAlive = 0.5, -- resend at least this often while alive
			StaleAfter = 1.0, -- the relay stops broadcasting an aim older than this
			MaxEntriesPerSnapshot = 120, -- 6 bytes each; stays under NetworkConfig.UnreliableMaxBytes
		},

		-- Wave H (Chat 32): hit zones on the logical kid hurtbox (Shared/Weapons/HitZones). The zone is
		-- the height above the victim's feet where the shot's line passes closest to the hurtbox axis:
		-- Head from HeadMin, Limb below LimbMax, Body between; a squid (or any hurtbox shorter than the
		-- kid) is all Body. Direct hits only (rounds and hitscans); splash, blasts and ink never.
		HitZones = {
			HeadMin = 4.6,
			LimbMax = 2.4,
			Multipliers = { Head = 1.75, Body = 1, Limb = 0.8 },
			LineReach = 4, -- studs the hit segment is extended both ways to find the closest approach
		},

		-- Wave H (Chat 32): the three weapon slots (Shared/Weapons/WeaponSlots, Arsenal).
		Slots = {
			SwitchTime = 0.3, -- seconds from a switch until the new slot may fire / reload / throw
			-- The slots a combatant gets until its own loadout says otherwise (WAVE_H §4.4 / §4.5).
			Defaults = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade" },
			-- The skin id of a slot without one. Skins are plumbing for future variants: every skin renders
			-- WeaponModels.<Id> as authored (its Ivory and Dark MeshParts are the two halves of one gun).
			DefaultSkin = "Default",
			ReturnAfterThrow = true, -- client: a grenade thrown from the utility slot goes back to the previous slot
		},

		-- Wave H (Chat 32): magazines (Shared/Weapons/Magazine, Arsenal).
		Magazine = {
			AutoReloadDelay = 0.2, -- an emptied magazine starts reloading this long after its last shot
			-- (2026-11-03, weapon balance; was the constant Arsenal.TopUpDelay) the gun in hand starts filling back up this
			-- long after its last shot (the user's 2026-10-12 refill rule)
			TopUpDelay = 0.5,
			TimingSlack = 0.03, -- server: switch / reload / fire time comparisons tolerate this much (s)
		},

		-- Wave H (Chat 32): server-side semi-auto (`SemiAuto` weapons): every shot needs its own trigger
		-- press (RequestWeaponAction BeginPrimary after a release), at most Movement.FireBuffer + PressSlack
		-- seconds before the shot it arms (generous: both times are latency-bounded separately).
		SemiAuto = {
			PressSlack = 0.25,
		},

		-- Zoom (2026-10-07, Shared/Weapons/Zoom): the rules every gun's `Zoom` block shares (client side).
		Zoom = {
			-- The zoom goes in or out at most this often: every change is a RequestWeaponAction (rate limited
			-- to 20/s, shared with the pistol's trigger pulls). Leaving because zooming became impossible
			-- (squid form, a splat, a menu) never waits.
			MinChangeInterval = 0.1,
			FacingTime = 0.15, -- the body keeps facing the aim this long after every zoomed frame
		},
	},

	Weapons = {
		------------------------------------------------------------------------------------------------
		-- Ink AK (Shooter, primary): full auto at 10 rounds/s, 34 body / 60 head / 27 limb: six body hits
		-- splat (0.5 s), four heads. 30-round magazine; the Spritzer's paint (INKWAVE §B.1), a faster and
		-- flatter round since Chat 42 (was 136 studs/s, 0.13 s straight, Range 50: level shots landed 51.6
		-- studs away). Straight shots (2026-10-12): dead straight for its 64-stud Range, then a little drop.
		------------------------------------------------------------------------------------------------
		InkAK = {
			Id = "InkAK",
			DisplayName = "Ink AK",
			Archetype = "Shooter",
			Reticle = "Shooter",
			Slot = "Primary",
			SpecialId = "TidalSlam",
			SpecialPoints = 190,
			Range = 64, -- 16 m: ballistic solve window, bots, aim assist (Chat 42: was 50)
			FireInterval = 0.1, -- 10 shots/s
			Damage = 34, -- body; flat, no falloff
			InkCost = 0.95, -- ink per shot of a weapon without a magazine (unused: the magazine pays)
			Magazine = { Size = 30, ReloadTime = 1.6, InkPerRound = 1 }, -- a full reload: 30 ink
			MoveSpeedFiring = 18.4, -- 4.6 m/s while firing (and FiringLinger after)
			Recoil = 0, -- INKWAVE shooters send no camera recoil
			Projectile = {
				Speed = 160, -- 40 m/s (Chat 42: was 136)
				StraightTime = 0.4, -- no gravity/drag for the first 0.4 s = the 64-stud Range (2026-10-12: was 0.18 = 28.8)
				Gravity = 100, -- 25 m/s^2 after the straight phase: a little drop (2026-10-12: was 112)
				Drag = 0.5, -- multiplicative per second after the straight phase (2026-10-12: was 0.8)
				Lifetime = 0.8, -- a sky shot ends ~124 studs out (2026-10-12: was 1.2)
				Radius = 0.6, -- 0.15 m added to the victim's radius (hit at 2.04 studs from the axis)
				BallisticSolve = true, -- launch pitch re-solved through the aim point
			},
			Spread = {
				Ground = 5.5, -- degrees, full bloom
				Air = 11,
				FirstShotScale = 0.45, -- cone x lerp(0.45, 1, bloom): 2.48 degrees for a fresh shot
				BloomPerShot = 0.3,
				BloomRecoveryTime = 0.28, -- full bloom recovers in 0.28 s once shots stop
			},
			Paint = {
				ImpactRadius = 3.4, -- 0.85 m
				ImpactJitterMin = 0.85,
				ImpactJitterMax = 1.15,
				ImpactStretch = 0.7,
				TrailRadius = 1.76, -- 0.44 m
				TrailJitterMin = 0.8,
				TrailJitterMax = 1.2,
				TrailEvery = 4.2, -- a drip every 1.05 m of flight
				TrailFirst = 10, -- first drip after 2.5 m (never on the shooter's feet)
			},
			-- Zoomed: 52 -> 38 degrees of vertical FOV at the default setting (x1.4), the camera 7 studs closer;
			-- a fresh shot's cone 2.48 -> 0.99 degrees, full bloom 5.5 -> 2.2 (grounded).
			Zoom = { FovKick = -18, Boom = -7, SpreadScale = 0.4, InTime = 0.2, MoveSpeed = 15 },
		},

		------------------------------------------------------------------------------------------------
		-- Ink Pistol (Shooter + SemiAuto, secondary): one shot per trigger press, enforced by the server
		-- (Framework.SemiAuto; presses inside the fire buffer wait for the cooldown), at most one every
		-- 0.15 s; 32 body / 56 head: seven body hits or four heads. Paced shots stay accurate (bloom
		-- recovers between clicks); the fastest move speed while firing. 12-round magazine. Chat 42: Range
		-- 46 -> 59 and a later drop (154 studs/s, 0.18 s straight; was 150 / 0.16) — its level shots land a
		-- little short of the AK's (65.8 vs 68.3 studs; before, 61.7 out-reached the AK's 51.6).
		------------------------------------------------------------------------------------------------
		InkPistol = {
			Id = "InkPistol",
			DisplayName = "Ink Pistol",
			Archetype = "Shooter",
			Reticle = "Shooter",
			Slot = "Secondary",
			Sound = "Pistol",
			SpecialId = "InkTempest",
			SpecialPoints = 170,
			Range = 59,
			FireInterval = 0.15, -- the fastest trigger pulls are this far apart
			Damage = 32,
			InkCost = 1.4,
			Magazine = { Size = 12, ReloadTime = 1.1, InkPerRound = 1.5 }, -- a full reload: 18 ink
			MoveSpeedFiring = 21.6,
			Recoil = 0,
			SemiAuto = true,
			Projectile = {
				Speed = 154,
				StraightTime = 0.38, -- straight across its 59-stud Range (2026-10-12: was 0.18)
				Gravity = 100, -- 2026-10-12: was 112
				Drag = 0.5, -- 2026-10-12: was 0.8
				Lifetime = 0.75, -- 2026-10-12: was 1.0
				Radius = 0.6,
				BallisticSolve = true,
			},
			Spread = {
				Ground = 2,
				Air = 6,
				FirstShotScale = 0.5,
				BloomPerShot = 0.35,
				BloomRecoveryTime = 0.3,
			},
			Paint = {
				ImpactRadius = 3.4,
				ImpactJitterMin = 0.85,
				ImpactJitterMax = 1.15,
				ImpactStretch = 0.7,
				TrailRadius = 1.6,
				TrailJitterMin = 0.8,
				TrailJitterMax = 1.2,
				TrailEvery = 5,
				TrailFirst = 10,
			},
			-- Zoomed: a light zoom (x1.3) and a quick one; paced shots 1 -> 0.5 degrees.
			Zoom = { FovKick = -14, Boom = -6, SpreadScale = 0.5, InTime = 0.15, MoveSpeed = 17 },
		},

		------------------------------------------------------------------------------------------------
		-- The other six launch weapons: INKWAVE 53b9aa3 stats as data (behaviour: Chat 12).
		------------------------------------------------------------------------------------------------
		SwellRoller = {
			Id = "SwellRoller",
			DisplayName = "Swell Roller",
			Archetype = "Roller",
			Reticle = "Roller",
			Slot = "Primary",
			Retired = true, -- wave H: not offered in loadouts (Gun Game / specs still use it)
			SpecialId = "TidalSlam",
			SpecialPoints = 170,
			Range = 24, -- 6 m reticle in-range rule for rollers
			FireInterval = 0.62, -- flick interval
			Damage = 140, -- roll contact
			InkCost = 9, -- per flick (paid at press)
			MoveSpeedFiring = 17.6,
			Recoil = 0.007, -- flick
			-- Chat 12 (INKWAVE_Weapons.md §B.2; weapons.js:179-245, 894-913): a press flicks (paid at the
			-- press, FlickWindup, then 9 drops); keep holding to roll once the flick cooldown is <=
			-- RollStartFlickCooldown (0.37 s after the press). Grounded flicks are INKWAVE's horizontal
			-- fan ("Flick"); airborne flicks are our vertical flick ("FlickVertical", not in INKWAVE:
			-- a narrow column whose drops spread in depth and reach further — values below are ours).
			Roller = {
				RollSpeed = 17.6, -- 4.4 m/s, ramps from half over RollRampTime (smoothstep)
				RollRampTime = 0.45,
				RollStartFlickCooldown = 0.25, -- rolling starts once the flick cooldown is <= this
				RollMinInk = 0.5,
				RollRehitInterval = 0.5, -- same victim
				RollInkPerStud = 0.275, -- 1.1 per metre, charged every RollInkStep studs moved
				RollInkStep = 1.12,
				RollMinOwnSpeed = 4, -- the drum only hurts while moving faster than 1 m/s
				RollHitForwardMin = -0.8,
				RollHitForwardMax = 5.4,
				RollHitHalfWidth = 5.2, -- 0.95 + 0.35 m
				RollHitMaxDy = 4.8,
				RollWidth = 7.6,
				RollPaintRadius = 2.48, -- three straight-edged band ("Stripe") splats
				RollPaintLateral = 2.508, -- band centres at -1 / 0 / +1 x this across the drum
				RollPaintAhead = 3.0, -- band centres ahead of the feet (0.75 m)
				RollPaintHeight = 1.4, -- band centres above the feet (0.35 m)
				RollPaintHalfLength = 1.36,
				RollPaintHalfWidth = 1.52,
				FlickWindup = 0.22,
				FlickDrops = 9,
				FlickFanDegrees = 34,
				FlickYawJitter = 0.025, -- radians, +- (INKWAVE (U - 0.5) * 0.05)
				FlickDropSpeed = 68, -- x (0.82 + 0.28 (1 - |t|) + U(0, 0.08)) across the fan
				FlickLaunchUp = 5.2,
				FlickLaunchAhead = 2.4,
				FlickPitchMin = -0.2, -- radians: the aim pitch is clamped to [-0.2, 0.5] (-11.5..28.6 degrees)
				FlickPitchMax = 0.5,
				FlickPitchOffset = 0.32, -- radians added to the clamped aim pitch (18.3 degrees)
				FlickPitchJitter = 0.06, -- radians, +- on the horizontal component only (INKWAVE (U - 0.5) * 0.12)
				-- Vertical flick (ours): drops share the aim yaw (+- half this fan) and spread in speed.
				VerticalYawFanDegrees = 5,
				VerticalSpeedMin = 0.85, -- x FlickDropSpeed for the nearest drop
				VerticalSpeedMax = 1.35, -- ... and the furthest
				VerticalPitchOffset = 0.32, -- radians
				DropGravity = 104,
				DropDrag = 0.4,
				DropLifetime = 1.4,
				DropRadius = 0.6,
				DropDamageNear = 125, -- lerp(125, 30, distance from launch / DropFalloffDistance)
				DropDamageFar = 30,
				DropFalloffDistance = 28,
				DropHitsPerVictim = 9, -- GAMEPLAY open question (Chat 12): every drop of a flick counts, as in INKWAVE
				DropImpactRadius = 4, -- x U(0.85, 1.15) per drop, then the usual impact jitter
				DropImpactStretch = 0.7,
				DropTrailRadius = 1.8,
				DropTrailEvery = 7.2, -- first drip after one interval
				MoveSpeedRolling = 17.6,
				MoveSpeedWindupScale = 0.45,
				FlickRecoveryTime = 0.18,
				FlickRecoveryScale = 0.6,
				FlickFiringLinger = 0.25, -- firing move speed after a flick (INKWAVE firingT)
				PressWindowSlack = 0.6, -- s: a flick may leave up to windup + fire buffer + this after its press
				TimingTolerance = 0.03, -- s: wind-up checks
			},
		},

		-- Ink Sniper (Charger, primary): hold to charge (scoped zoom), hitscan on release. A full charge
		-- deals 120 body / 210 head (one-shot head) / 96 limb; partial charges never one-shot (at most
		-- 75 body). Bolt cycle: 0.35 s cooldown + 0.55 s charge = 0.9 s between full shots. 5 rounds. Chat 42:
		-- the beam reaches 56 -> 138 studs by charge (was 44 -> 108).
		InkSniper = {
			Id = "InkSniper",
			DisplayName = "Ink Sniper",
			Archetype = "Charger",
			Reticle = "Charger",
			Slot = "Primary",
			SpecialId = "InkTempest",
			SpecialPoints = 180,
			Range = 138, -- full-charge range (Chat 42: was 108)
			FireInterval = 0.35, -- cooldown after a shot (the bolt)
			Damage = 120, -- full charge, body
			InkCost = 18, -- full charge without a magazine; x max(MinCharge, charge) (unused: the magazine pays)
			Magazine = { Size = 5, ReloadTime = 2.4, InkPerRound = 6 }, -- a full reload: 30 ink
			MoveSpeedFiring = 7.2,
			Recoil = 0.005, -- + RecoilPerCharge * charge
			-- Chat 12 (INKWAVE_Weapons.md §B.3; weapons.js:142-174, 915-960, 1344-1372): hold to charge on
			-- the S-curve, fire on release (hitscan). Partial charges never one-shot (tap-fire lethality:
			-- GAMEPLAY §5 open question, decided by Chat 12 — INKWAVE's values kept: min charge 0.12,
			-- 0.28 s cooldown, 47.1 per tap). The server re-derives the charge from its own
			-- BeginPrimary -> shot clock (ChargeTolerance of slack) and caps the claimed charge by it.
			Charger = {
				ChargeTime = 0.55, -- wave H: a quicker scope-in (INKWAVE 1.0)
				TapPortion = 0.2, -- c = 1.25 t below 0.2, then 0.25 + 0.9375 (t - 0.2)
				TapCharge = 0.25, -- the charge at TapPortion
				MinCharge = 0.12,
				StartInkFraction = 0.2, -- charging needs 20 % of a full shot's ink (weapons without a magazine)
				RangeMin = 56, -- Chat 42: was 44
				RangeMax = 138, -- Chat 42: was 108
				DamageMin = 30, -- wave H body damage of partial charges (head x1.75: never a one-shot)
				DamagePartialMax = 75,
				FullChargeThreshold = 0.999,
				HitRadius = 2.08, -- from the victim's capsule axis (0.52 m)
				LinePaintEvery = 4.8,
				LinePaintEndMargin = 1.2,
				LinePaintProbe = 14,
				LinePaintRadius = 2.2, -- x (0.8 + 0.4 c)
				LinePaintStretch = 1.2,
				EndSplatRadius = 4.8, -- x (0.6 + 0.4 c)
				EndSplatStretch = 0.6,
				MoveSpeedChargingStart = 16.8,
				MoveSpeedCharging = 7.2,
				ChargeSpeedRamp = 3, -- charging speed reaches MoveSpeedCharging at c = 1 / 3
				RecoilPerCharge = 0.013,
				FovKickFull = -14, -- degrees at full charge (camera zoom)
				FovKickPerCharge = -6,
				FullZoomThreshold = 0.99,
				BoomPerCharge = -2.4, -- studs: the camera boom pulls in 0.6 m x c
				ChargeTolerance = 0.05, -- s of slack on the server's charge clock
				TelegraphInterval = 0.5, -- s between laser-sight telegraphs to other players (cosmetic ShotFired)
				TelegraphTtl = 1.2, -- a remote laser disappears this long after the last telegraph
				LaserWidthMin = 0.08, -- visual laser sight width (studs) at c = 0 ... (INKWAVE 0.012 m + 0.012 c)
				LaserWidthMax = 0.2, -- ... and at full charge (widened for Roblox readability)
				BeamWidth = 0.35, -- visual shot streak width at full charge
			},
			-- Zoomed: the scope. 52 -> 20 degrees of vertical FOV at the default setting (x2.8); a charge while
			-- zoomed keeps the scope (the deeper zoom wins, Zoom.Combine). The beam has no spread to tighten.
			Zoom = { FovKick = -40, Boom = -9, SpreadScale = 1, InTime = 0.25, MoveSpeed = 11 },
		},

		------------------------------------------------------------------------------------------------
		-- Ink Shotgun (Shooter + Pellets, primary): one pump = 8 pellets in a 7-degree cone, 16 body /
		-- 24 head per pellet within 13 studs, then falling off to 40 % at 36 studs. Two full pumps splat at
		-- close range (0.6 s). 6 shells. Chat 42: still the shortest gun, ~28 % further (pellets end 52 studs
		-- out, was 40.7; falloff 10 -> 28 became 13 -> 36; Range 28 -> 36).
		------------------------------------------------------------------------------------------------
		InkShotgun = {
			Id = "InkShotgun",
			DisplayName = "Ink Shotgun",
			Archetype = "Shooter",
			Reticle = "Blaster",
			Slot = "Primary",
			Sound = "Shotgun",
			SpecialId = "InkTempest",
			SpecialPoints = 180,
			Range = 36, -- bots and aim assist (the pellets fade out by ~52 studs)
			FireInterval = 0.6, -- pump action
			Damage = 16, -- per pellet, body
			InkCost = 8,
			Zones = { Head = 1.5 }, -- pellets: 24 on the head
			Falloff = { Start = 13, End = 36, MinScale = 0.4 }, -- by the distance a pellet flew
			Magazine = { Size = 6, ReloadTime = 2.2, InkPerRound = 5 }, -- a full reload: 30 ink
			MoveSpeedFiring = 17.6,
			Recoil = 0.014,
			Projectile = {
				Speed = 165, -- Chat 42: was 150
				StraightTime = 0.22, -- 36.3 studs straight (its Range), then heavy drag (2026-10-12: was 0.12 = 19.8)
				Gravity = 100, -- 2026-10-12: was 112
				Drag = 2.2,
				Lifetime = 0.31, -- pellets still fade out 52 studs away (2026-10-12: was 0.36; Chat 42: was 0.3)
				Radius = 0.5,
				BallisticSolve = false,
			},
			Spread = { -- the whole pattern's aim error (the pellets spread inside Pellets.Cone)
				Ground = 1,
				Air = 3,
				FirstShotScale = 1,
				BloomPerShot = 0,
				BloomRecoveryTime = 0.28,
			},
			Paint = {
				ImpactRadius = 2.6,
				ImpactJitterMin = 0.85,
				ImpactJitterMax = 1.15,
				ImpactStretch = 0.6,
				TrailRadius = 1.3,
				TrailJitterMin = 0.8,
				TrailJitterMax = 1.2,
				TrailEvery = 7,
				TrailFirst = 8,
			},
			Pellets = {
				Count = 8, -- the first flies along the shot direction
				Cone = 7, -- degrees
				VerticalScale = 0.7, -- the pattern is a slightly flattened disc
			},
			-- Zoomed: a slight zoom (x1.2); the pattern tightens 7 -> 4.9 degrees and the aim error 1 -> 0.5. Remote
			-- players draw the tighter pattern from ShotFired.Charge (the zoom factor of a pellet shot).
			Zoom = { FovKick = -10, Boom = -5, SpreadScale = 0.5, PelletScale = 0.7, InTime = 0.15, MoveSpeed = 17 },
		},

		------------------------------------------------------------------------------------------------
		-- Ink Burst Rifle (Shooter + Burst, primary): 3-round bursts (0.07 s apart), 0.3 s between
		-- bursts; 40 body / 70 head: five body hits splat (0.51 s: a burst and two rounds of the next).
		-- 24 rounds (8 bursts). Chat 42: the longest-reaching round after the sniper (184 studs/s, 0.2 s
		-- straight, Range 77; was 160 / 0.16 / 60: level shots land 84 studs away, was 65.7).
		------------------------------------------------------------------------------------------------
		InkBurstRifle = {
			Id = "InkBurstRifle",
			DisplayName = "Ink Burst Rifle",
			Archetype = "Shooter",
			Reticle = "Shooter",
			Slot = "Primary",
			Sound = "BurstRifle",
			SpecialId = "TidalSlam",
			SpecialPoints = 185,
			Range = 77,
			FireInterval = 0.3, -- after the last round of a burst
			Damage = 40,
			InkCost = 1.1,
			Magazine = { Size = 24, ReloadTime = 1.8, InkPerRound = 1.25 }, -- a full reload: 30 ink
			MoveSpeedFiring = 18,
			Recoil = 0,
			Projectile = {
				Speed = 184,
				StraightTime = 0.42, -- straight across its 77-stud Range (2026-10-12: was 0.2)
				Gravity = 100, -- 2026-10-12: was 112
				Drag = 0.5, -- 2026-10-12: was 0.8
				Lifetime = 0.74, -- a sky shot ends ~135 studs out, short of the sniper (2026-10-12: was 1.2)
				Radius = 0.6,
				BallisticSolve = true,
			},
			Spread = {
				Ground = 3.2,
				Air = 8,
				FirstShotScale = 0.5,
				BloomPerShot = 0.2,
				BloomRecoveryTime = 0.28,
			},
			Paint = {
				ImpactRadius = 3.2,
				ImpactJitterMin = 0.85,
				ImpactJitterMax = 1.15,
				ImpactStretch = 0.7,
				TrailRadius = 1.6,
				TrailJitterMin = 0.8,
				TrailJitterMax = 1.2,
				TrailEvery = 4.6,
				TrailFirst = 10,
			},
			Burst = {
				Shots = 3,
				ShotInterval = 0.07,
			},
			-- Zoomed: the rifle's scope, 52 -> 31 degrees (x1.7); a fresh burst 1.6 -> 0.56 degrees, full bloom 3.2 -> 1.12.
			Zoom = { FovKick = -26, Boom = -8, SpreadScale = 0.35, InTime = 0.22, MoveSpeed = 14 },
		},

		------------------------------------------------------------------------------------------------
		-- Ink RPG (Blaster + Rocket, utility): a slow rocket that explodes on a body, on geometry or at the
		-- end of its flight. A direct hit deals 150 (rockets ignore hit zones) AND the blast (DirectSplash):
		-- any direct hit splats; the blast alone deals lerp(90, 25, d / 10) with line of sight. One round,
		-- reloaded from the tank. Chat 42: flies 98 studs before it bursts mid-air (82 studs/s for 1.2 s;
		-- was 76 for 1.0 s), still slow enough to dodge.
		------------------------------------------------------------------------------------------------
		InkRPG = {
			Id = "InkRPG",
			DisplayName = "Ink RPG",
			Archetype = "Blaster",
			Reticle = "Blaster",
			Slot = "Utility",
			Sound = "Rocket",
			SpecialId = "InkTempest",
			SpecialPoints = 200,
			Range = 98, -- the rocket's flight (Speed x Lifetime; Chat 42: was 76)
			FireInterval = 1.4,
			Damage = 150, -- direct hit, body
			InkCost = 22,
			Magazine = { Size = 1, ReloadTime = 2.0, InkPerRound = 25 },
			Cooldown = 0, -- (2026-11-03, weapon balance) s after each rocket before the next (BalanceConfig sets it; 0 = none)
			MoveSpeedFiring = 12,
			Recoil = 0.03,
			Projectile = {
				Speed = 82, -- Chat 42: was 76
				StraightTime = math.huge, -- flies straight, no gravity or drag
				Gravity = 0,
				Drag = 0,
				Lifetime = 1.2, -- explodes mid-air after 98 studs (Chat 42: was 1.0 = 76)
				Radius = 1.2,
				BallisticSolve = false,
			},
			Spread = {
				Ground = 0.6,
				Air = 2.5,
				FirstShotScale = 1,
				BloomPerShot = 0,
				BloomRecoveryTime = 0.28,
			},
			Paint = {
				ImpactRadius = 8,
				ImpactJitterMin = 0.9,
				ImpactJitterMax = 1.1,
				ImpactStretch = 0.5,
				TrailRadius = 1.2,
				TrailJitterMin = 0.8,
				TrailJitterMax = 1.2,
				TrailEvery = 14,
				TrailFirst = 16,
			},
			Blaster = {
				SplashRadius = 10,
				SplashDamageNear = 90,
				SplashDamageFar = 25,
				DirectSplash = true, -- wave H: the direct victim takes the blast too (150 + ~85)
				SplashCentreOffset = 2.8,
				BurstPaintRadius = 11,
				BurstPaintProbe = 16,
				BurstPaintLift = 0.8,
				BurstLosLift = 0.5,
				ExplosionFxRadius = 12,
				-- Visuals (client only): the round is drawn as a rocket with a smoke trail and ends in a
				-- fireball explosion (ProjectileRenderer "Rocket" kind and PlayExplosion).
				Rocket = true,
			},
			-- Zoomed: x1.4, the rocket's cone 0.6 -> 0.18 degrees grounded (2.5 -> 0.75 in the air).
			Zoom = { FovKick = -16, Boom = -6, SpreadScale = 0.3, InTime = 0.25, MoveSpeed = 10 },
		},

		TidebucketSlosher = {
			Id = "TidebucketSlosher",
			DisplayName = "Tidebucket Slosher",
			Archetype = "Slosher",
			Reticle = "Slosher",
			Slot = "Primary",
			Retired = true, -- wave H: not offered in loadouts (Gun Game / specs still use it)
			SpecialId = "TidalSlam",
			SpecialPoints = 175,
			Range = 38,
			FireInterval = 0.62,
			Damage = 70, -- head glob
			InkCost = 7.5,
			MoveSpeedFiring = 16.8,
			Recoil = 0,
			-- Chat 12 (INKWAVE_Weapons.md §B.6; weapons.js:318-332, 804-872): press/hold -> a Windup heave
			-- (ink paid at its start) -> 8 globs along one lob whose head lands on the crosshair point
			-- (horizontal distance and height clamped below). The request carries the aim as Direction
			-- (towards the clamped aim point) + Charge (normalised horizontal distance) so the server
			-- rebuilds the exact lob.
			Slosher = {
				Windup = 0.13,
				EmptyRetry = 0.2,
				AimYawMinDistance = 1.2, -- closer aim points keep the camera yaw (0.3 m)
				AimMinDistance = 4.8,
				AimMaxDistance = 38,
				AimMinDy = -16,
				AimMaxDy = 20,
				HeavePitch = 0.32, -- radians (INKWAVE T0, 18.3 degrees): the heave angle while speed suffices
				MinSpeed = 22,
				MaxSpeed = 60,
				MaxPitch = 1.2, -- radians (68.8 degrees)
				Globs = 8,
				GlobSpeedFalloff = 0.18,
				GlobPitchStep = 0.04, -- radians lower per glob fraction k = i / 7 (2.29 degrees)
				GlobYawStep = 0.028, -- radians, alternating sides, x min(1, i / 3) (1.6 degrees)
				GlobLaunchDelay = 0.012,
				Gravity = 88,
				Drag = 0,
				Lifetime = 2.4,
				HeadRadius = 0.8,
				TailRadius = 0.56,
				TailDamage = 34,
				SplashDamage = 26,
				SplashRadius = 5.6,
				SplashCentreOffset = 2.4,
				HeadPaintRadius = 4.2,
				PaintScaleA = 0.78,
				PaintScaleB = 0.22,
				PaintImpactScale = 1.12,
				PaintStretch = 1.25,
				TrailRadius = 2,
				TrailEvery = 5.6,
				TrailFirst = 8.8,
				TrailGlobs = 3,
				SplashLosLift = 1.0, -- the splash line of sight starts 0.25 m above the landing
				MoveSpeedHeave = 11.76,
			},
		},

		GyreSplatling = {
			Id = "GyreSplatling",
			DisplayName = "Gyre Splatling",
			Archetype = "Splatling",
			Reticle = "Splatling",
			Slot = "Primary",
			Retired = true, -- wave H: not offered in loadouts (Gun Game / specs still use it)
			SpecialId = "InkTempest",
			SpecialPoints = 195,
			Range = 60,
			FireInterval = 0.066, -- stream rate
			Damage = 28,
			InkCost = 0.6, -- per streamed shot
			MoveSpeedFiring = 13.6, -- streaming
			Recoil = 0,
			Projectile = {
				Speed = 160,
				StraightTime = 0.375, -- straight across its 60-stud Range (2026-10-12: was 0.16)
				Gravity = 100, -- 2026-10-12: was 112
				Drag = 0.5, -- 2026-10-12: was 0.8
				Lifetime = 0.8, -- 2026-10-12: was 1.2
				Radius = 0.6,
				BallisticSolve = true,
			},
			Spread = {
				Ground = 3.2,
				Air = 7,
				FirstShotScale = 0.6,
				BloomPerShot = 0.05,
				BloomRecoveryTime = 0.28,
			},
			Paint = {
				ImpactRadius = 3.2,
				ImpactJitterMin = 0.85,
				ImpactJitterMax = 1.15,
				ImpactStretch = 0.7,
				TrailRadius = 1.68,
				TrailJitterMin = 0.8,
				TrailJitterMax = 1.2,
				TrailEvery = 4.8,
				TrailFirst = 10,
			},
			-- Chat 12 (INKWAVE_Weapons.md §B.7; weapons.js:337-383): hold to spin up (linear to full in
			-- ChargeTime), release -> a stream of lerp(BurstMin, BurstMax, c) seconds at FireInterval that
			-- cannot be cancelled (5 shots from a tap, 26 at full). Every stream shot carries the stream's
			-- charge; the server caps it by its own spin-up clock and bounds the stream by it.
			Splatling = {
				ChargeTime = 0.85,
				StartInk = 3.0,
				BurstMin = 0.3,
				BurstMax = 1.7,
				CooldownAfterStream = 0.22,
				MoveSpeedChargingStart = 18,
				MoveSpeedCharging = 9.6,
				ChargeRamp = 2.5,
				FovKickFull = -14,
				FovKickPerCharge = -6,
				FullZoomThreshold = 0.99,
				BoomPerCharge = -2.4, -- studs: the camera boom pulls in while spinning up (INKWAVE runner.charging)
				ChargeTolerance = 0.05, -- s of slack on the server's spin-up clock
				StreamTolerance = 0.03, -- s of slack on the stream window
				FirstShotDelay = 1 / 60, -- the first stream shot leaves one 60 Hz frame after the release (INKWAVE)
			},
		},
	},
}

-- (2026-11-03, weapon balance; reference/weapon_balance) Shared.Config.BalanceConfig overrides the numbers above while
-- this module loads: one file for every weapon and ability. Its attribute Enabled = false restores these numbers.
local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
	(require :: any)(balanceApply).apply("WeaponConfig", config)
end
return Immutable.deepFreeze(config)
