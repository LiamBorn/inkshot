--!strict
--[[
	BalanceConfig - every weapon and ability balance number of InkShot in one place.
	Written by the Balance Editor page (reference/weapon_balance), Plan values, 2026-11-03.
	Edit a number, then press Play. Each value overrides the number at its path in WeaponConfig,
	SubWeaponConfig, SpecialConfig, PlayerConfig, MeleeConfig, SlideConfig, PassiveConfig or ItemCatalog
	(the map lives in BalanceConfig.Paths). Worked out on load, never typed here: a shooter's
	Projectile.StraightTime = Range / Speed and its Lifetime keeps its drop tail; the RPG's Range = Speed x Lifetime;
	the Sniper's Range = RangeMax; the Slide's server cooldown = Cooldown - 0.3; passive texts from the numbers.
	Rollback: set this ModuleScript's attribute Enabled = false (every config keeps its own numbers).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable) -- (audit 2026-11-13, Round 5, shared#42) deep-frozen

return Immutable.deepFreeze({
	Version = 1,
	Source = "Plan 2026-11-03",

	-- Match rules: Health, headshots, ink and the numbers every weapon shares.
	Rules = {
		HP = 200, -- Health of every player and bot (HP)
		HeadMult = 1.75, -- Headshot multiplier (x)
		LimbMult = 0.8, -- Leg-shot multiplier (x)
		RegenDelay = 1.3, -- Regen starts after (no damage) (s)
		RegenRate = 44, -- Regen speed (HP/s)
		RegenSwim = 120, -- Regen speed while swimming in your ink (HP/s)
		SwitchTime = 0.3, -- Weapon switch time (s)
		AutoReload = 0.2, -- Auto reload starts after the last round (s)
		TopUpDelay = 0.5, -- Gun refills by itself after you stop firing (s) [new: needs the build's code change]
		InkMax = 100, -- Ink tank size (ink)
		InkSwim = 42, -- Ink refill while swimming (ink/s)
		InkKid = 9, -- Ink refill standing up (ink/s)
		InkKidDelay = 0.9, -- Standing refill waits after ink use (s)
		EnemyInkDPS = 40, -- Damage per second on enemy ink (HP/s)
		SpawnProtection = 1.6, -- Spawn protection (s)
		AssistWindow = 4, -- Assist window (s)
	},

	-- Ink AK: The all-rounder and the yardstick: everything else is tuned against it.
	InkAK = {
		Damage = 34, -- Damage per hit (body) (HP)
		-- HeadMult = nil, -- Headshot multiplier (this gun) (x); unset = the shared value
		FireInterval = 0.1, -- Time between shots (s)
		MagSize = 30, -- Magazine (rounds)
		Reload = 1.6, -- Reload time (s)
		InkPerRound = 1, -- Ink per round reloaded (ink)
		Range = 64, -- Straight-shot range (studs)
		Speed = 160, -- Round speed (studs/s)
		SpreadGround = 5.5, -- Spread at full bloom (on the ground) (deg)
		SpreadAir = 11, -- Spread in the air (deg)
		FirstShot = 0.45, -- First-shot spread share (x)
		BloomPerShot = 0.3, -- Bloom per shot (x)
		BloomRecovery = 0.28, -- Bloom recovers in (s)
		MoveFiring = 18.4, -- Move speed while firing (studs/s)
		ZoomSpread = 0.4, -- Zoomed spread share (x)
		ZoomIn = 0.2, -- Zoom-in time (s)
		ZoomMove = 15, -- Move speed while zoomed (studs/s)
	},

	-- Ink Burst Rifle: Three-round bursts; the mid-to-long-range precision rifle.
	InkBurstRifle = {
		Damage = 36, -- Damage per hit (body) (HP), today 40
		-- HeadMult = nil, -- Headshot multiplier (this gun) (x); unset = the shared value
		FireInterval = 0.3, -- Time between shots (s)
		BurstShots = 3, -- Rounds per burst (rounds)
		BurstGap = 0.07, -- Time between rounds in a burst (s)
		MagSize = 24, -- Magazine (rounds)
		Reload = 1.8, -- Reload time (s)
		InkPerRound = 1.25, -- Ink per round reloaded (ink)
		Range = 77, -- Straight-shot range (studs)
		Speed = 184, -- Round speed (studs/s)
		SpreadGround = 3.2, -- Spread at full bloom (on the ground) (deg)
		SpreadAir = 8, -- Spread in the air (deg)
		FirstShot = 0.5, -- First-shot spread share (x)
		BloomPerShot = 0.2, -- Bloom per shot (x)
		BloomRecovery = 0.28, -- Bloom recovers in (s)
		MoveFiring = 18, -- Move speed while firing (studs/s)
		ZoomSpread = 0.35, -- Zoomed spread share (x)
		ZoomIn = 0.22, -- Zoom-in time (s)
		ZoomMove = 14, -- Move speed while zoomed (studs/s)
	},

	-- Ink Shotgun: Eight pellets per pump; owns close range.
	InkShotgun = {
		Damage = 21, -- Damage per pellet (body) (HP), today 16
		HeadMult = 1.2, -- Headshot multiplier (this gun) (x), today 1.5
		FireInterval = 0.45, -- Time between shots (s), today 0.6
		Pellets = 8, -- Pellets per pump (pellets)
		Cone = 7, -- Pellet cone (deg)
		FalloffStart = 13, -- Full damage up to (studs)
		FalloffEnd = 36, -- Weakest at (studs)
		FalloffMin = 0.4, -- Weakest damage share (x)
		MagSize = 6, -- Magazine (rounds)
		Reload = 2.2, -- Reload time (s)
		InkPerRound = 5, -- Ink per round reloaded (ink)
		Range = 36, -- Straight-shot range (studs)
		Speed = 165, -- Round speed (studs/s)
		SpreadGround = 1, -- Spread at full bloom (on the ground) (deg)
		SpreadAir = 3, -- Spread in the air (deg)
		FirstShot = 1, -- First-shot spread share (x)
		BloomPerShot = 0, -- Bloom per shot (x)
		BloomRecovery = 0.28, -- Bloom recovers in (s)
		MoveFiring = 20, -- Move speed while firing (studs/s), today 17.6
		ZoomSpread = 0.5, -- Zoomed spread share (x)
		ZoomPellets = 0.7, -- Zoomed pellet cone share (x)
		ZoomIn = 0.15, -- Zoom-in time (s)
		ZoomMove = 17, -- Move speed while zoomed (studs/s)
	},

	-- Ink Sniper: Hold to charge, hitscan on release; one-shot headshots.
	InkSniper = {
		Damage = 120, -- Full-charge damage (body) (HP)
		-- HeadMult = nil, -- Headshot multiplier (this gun) (x); unset = the shared value
		ChargeTime = 0.65, -- Charge time to full (s), today 0.55
		Bolt = 0.35, -- Bolt time after a shot (s)
		PartialMin = 30, -- Quick-shot damage (no charge) (HP)
		PartialMax = 75, -- Quick-shot damage (almost full) (HP)
		RangeMin = 56, -- Range of a tap (studs)
		RangeMax = 138, -- Range at full charge (studs)
		MagSize = 5, -- Magazine (rounds)
		Reload = 2.4, -- Reload time (s)
		InkPerRound = 6, -- Ink per round reloaded (ink)
		MoveCharging = 7.2, -- Move speed while charged (studs/s)
		ZoomIn = 0.25, -- Scope-in time (s)
		ZoomMove = 11, -- Move speed while scoped (studs/s)
	},

	-- Ink Pistol: Semi-auto sidearm: one shot per click.
	InkPistol = {
		Damage = 35, -- Damage per hit (body) (HP), today 32
		-- HeadMult = nil, -- Headshot multiplier (this gun) (x); unset = the shared value
		FireInterval = 0.15, -- Time between shots (s)
		MagSize = 12, -- Magazine (rounds)
		Reload = 1.1, -- Reload time (s)
		InkPerRound = 1.5, -- Ink per round reloaded (ink)
		Range = 59, -- Straight-shot range (studs)
		Speed = 154, -- Round speed (studs/s)
		SpreadGround = 2, -- Spread at full bloom (on the ground) (deg)
		SpreadAir = 6, -- Spread in the air (deg)
		FirstShot = 0.5, -- First-shot spread share (x)
		BloomPerShot = 0.35, -- Bloom per shot (x)
		BloomRecovery = 0.3, -- Bloom recovers in (s)
		MoveFiring = 21.6, -- Move speed while firing (studs/s)
		ZoomSpread = 0.5, -- Zoomed spread share (x)
		ZoomIn = 0.15, -- Zoom-in time (s)
		ZoomMove = 17, -- Move speed while zoomed (studs/s)
	},

	-- Ink RPG: A slow rocket: direct hits splat, the blast softens.
	InkRPG = {
		Damage = 140, -- Direct-hit damage (HP), today 150
		SplashNear = 80, -- Blast damage at the centre (HP), today 90
		SplashFar = 25, -- Blast damage at the edge (HP)
		SplashRadius = 10, -- Blast radius (studs)
		Cooldown = 8, -- Cooldown after each rocket (like the grenade's) (s), today 0 [new: needs the build's code change]
		Speed = 82, -- Rocket speed (studs/s)
		Lifetime = 1.2, -- Rocket flight time (s)
		Reload = 2, -- Reload time (s)
		InkPerRound = 25, -- Ink per rocket (ink)
		FireInterval = 1.4, -- Time between rockets (s)
		MoveFiring = 12, -- Move speed while firing (studs/s)
		Spread = 0.6, -- Aim error (on the ground) (deg)
		ZoomIn = 0.25, -- Zoom-in time (s)
	},

	-- Ink Grenade: Thrown from the ink tank on G, with a cooldown.
	InkGrenade = {
		InkCost = 50, -- Ink per throw (ink)
		Cooldown = 10, -- Cooldown after each throw (s)
		ThrowSpeed = 72, -- Throw speed (range) (studs/s)
		Fuse = 0.95, -- Fuse after it lands (s)
		Radius = 12, -- Blast radius (studs)
		FullRadius = 2, -- Full damage inside (studs)
		Max = 140, -- Damage at the centre (HP)
		Min = 40, -- Damage at the edge (HP)
	},

	-- Specials (shared): The lock after a spawn and after each use (the X ability).
	Specials = {
		SpawnLock = 5, -- Locked after every spawn (s)
		Cooldown = 10, -- Locked after every use (both specials) (s)
	},

	-- Tidal Slam: Leap and ground-pound shockwave, armoured while airborne.
	TidalSlam = {
		Cooldown = 20, -- Cooldown after a Slam (overrides the shared one) (s), today 10 [new: needs the build's code change]
		KillRadius = 8, -- Splats everyone inside (studs), today 12.8
		Max = 220, -- Damage inside the kill radius (HP), today 360
		Radius = 16, -- Shockwave radius (studs), today 20.8
		Min = 60, -- Damage at the shockwave edge (HP), today 110
		OuterScale = 0.5, -- Ring damage curve (x), today 0.3
		Armor = 0.5, -- Damage taken while leaping (x), today 0.25
		Invulnerable = 0.15, -- Untouchable after landing (s), today 0.3
		BotRange = 9, -- Bots slam when an enemy is within (studs), today 18
	},

	-- Ink Tempest: A thrown rain cloud that drips damage on whoever stands under it.
	InkTempest = {
		Cooldown = 16, -- Cooldown after a Tempest (overrides the shared one) (s), today 10 [new: needs the build's code change]
		DPS = 76, -- Damage per second under the cloud (HP/s), today 68
		Duration = 6.5, -- Cloud lasts (s)
		Radius = 13.6, -- Cloud radius (studs)
		Drift = 4.4, -- Cloud drift speed (studs/s)
		ThrowSpeed = 64, -- Throw speed (studs/s)
	},

	-- Quick Melee: F: swing the gun butt at whoever is right in front of you.
	Melee = {
		Damage = 70, -- Damage per swing (HP)
		Range = 2.6, -- Reach (studs)
		HalfAngle = 60, -- Cone (each side of the aim) (deg)
		WindUp = 0.25, -- Wind-up before the hit (s)
		Cooldown = 0.9, -- Time between swings (s)
	},

	-- Slide: C: a short speed burst along the ground.
	Slide = {
		Duration = 0.45, -- Slide length (s)
		Peak = 1.6, -- Speed boost at the start (x)
		Cooldown = 1.6, -- Cooldown (s)
	},

	-- Passives: Unlocked by kills with a weapon, two equipped per weapon.
	Passives = {
		InkAK = {
			QuickMag = 0.85, -- AK: Quick Mag (x)
			SteadyGrip = 0.75, -- AK: Steady Grip (x)
			DeepMag = 6, -- AK: Deep Mag (+)
		},
		InkBurstRifle = {
			SnapBurst = 0.9, -- Burst Rifle: Snap Burst (x)
			TightGroup = {
				Ground = 0.75, -- Burst Rifle: Tight Group (Ground) (x)
				Air = 0.75, -- Burst Rifle: Tight Group (Air) (x)
			},
			QuickScope = 0.6, -- Burst Rifle: Quick Scope (x)
		},
		InkShotgun = {
			Choke = 0.85, -- Shotgun: Choke (x)
			SlugReach = 4, -- Shotgun: Slug Reach (+)
			FastPump = 0.85, -- Shotgun: Fast Pump (x)
		},
		InkSniper = {
			HairTrigger = 0.9, -- Sniper: Hair Trigger (x)
			FastScope = 0.6, -- Sniper: Fast Scope (x)
			BoltOil = 0.85, -- Sniper: Bolt Oil (x)
		},
		InkPistol = {
			QuickDraw = 0.5, -- Pistol: Quick Draw (x)
			ExtendedClip = 4, -- Pistol: Extended Clip (+)
			SteadyAim = {
				Ground = 0.7, -- Pistol: Steady Aim (Ground) (x)
				Air = 0.7, -- Pistol: Steady Aim (Air) (x)
			},
		},
		InkGrenade = {
			LongThrow = 1.12, -- Grenade: Long Throw (x)
			ShortFuse = 0.75, -- Grenade: Short Fuse (x)
			BigSplash = 1.1, -- Grenade: Big Splash (x)
		},
		InkRPG = {
			BigBang = 1.12, -- RPG: Big Bang (x)
			HotLoader = 0.85, -- RPG: Hot Loader (x)
			LongFlight = {
				Lifetime = 1.2, -- RPG: Long Flight (Lifetime) (x)
				Range = 1.2, -- RPG: Long Flight (Range) (x)
			},
		},
		Unlock1 = 10, -- Kills to unlock tier I (kills)
		Unlock2 = 50, -- Kills to unlock tier II (kills)
		Unlock3 = 150, -- Kills to unlock tier III (kills)
		Slots = 2, -- Passives equipped per weapon (slots)
	},

	-- Shop prices: Coins to buy each weapon (wins pay ~200, splats 5 each).
	Shop = {
		InkBurstRifle = 1500, -- Burst Rifle price (coins)
		InkShotgun = 2000, -- Shotgun price (coins)
		InkSniper = 3000, -- Sniper price (coins)
		InkRPG = 3500, -- RPG price (coins)
	},
})
