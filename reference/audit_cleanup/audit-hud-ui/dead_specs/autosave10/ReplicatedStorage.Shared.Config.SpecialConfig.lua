--!strict
--[[
	SpecialConfig — every special-weapon number (balance lives here; SpecialService and the shared
	Shared/Weapons/Specials modules hold behaviour only). Gauge rules shared by every special live in
	PlayerConfig.Special (KeepOnDeath, ChargeRate).

	Values follow INKWAVE @ 53b9aa3 (Documentation/Reference/INKWAVE_Weapons.md §E.1-§E.3) converted
	at 4 studs per metre. Keys of `Specials` MUST equal the special ids of Shared/Config/ItemCatalog.
	The gauge cost is per WEAPON (WeaponConfig.Weapons.<Id>.SpecialPoints, INKWAVE specialCost);
	`DefaultPoints` is only the fallback for a weapon without one.
	Owner: Chat 11.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

local config = {
	Framework = {
		SimulationStep = 1 / 60, -- special motion, canisters and clouds step with this fixed step
		MaxStepsPerFrame = 30,
		MaxFutureSkew = 0.25, -- request ClientTime may lead the server clock by at most this (s)
		SteerSendInterval = 0.12, -- client: Tidal Slam steering updates at most this often (s)
		SteerMinDelta = 0.05, -- client: resend steering when the move vector changes this much
		MaxInheritSpeed = 60, -- studs/s cap on the thrower/slammer velocity the specials inherit
		RemoteFastForward = 0.5, -- seconds a client catches a remote canister/cloud up at most
	},

	-- (2026-10-07, user request: "the only way to unlock them is by waiting for the 5 seconds to be counted down")
	-- the special is locked for Seconds after every spawn and after every use (from the moment it ends), while a
	-- match is live; record attribute SpecialLockedUntil, the HUD's ability slot 1 counts it down
	-- (2026-10-16, GameplayHUDNew D9) Seconds is the spawn lock; UseSeconds the lock after a use (counted from the moment
	-- the special ends or is cut short): a 10 s cooldown per use. Rollback: UseSeconds = 5 (or nil: Seconds for both).
	-- (2026-11-03, weapon balance) a special's own `Cooldown` (Specials.<Id>.Cooldown, set in BalanceConfig) replaces
	-- UseSeconds after ITS uses (SpecialService lockSeconds; the HUD's X slot counts down from it); unset = UseSeconds.
	Lock = {
		Seconds = 5,
		UseSeconds = 10,
	},

	Specials = {
		------------------------------------------------------------------------------------------------
		-- Tidal Slam: leap + ground-pound shockwave. INKWAVE_Weapons.md §E.2 (actor.js:773-846).
		------------------------------------------------------------------------------------------------
		TidalSlam = {
			Id = "TidalSlam",
			DisplayName = "Tidal Slam",
			Kind = "Slam",
			DefaultPoints = 180,
			Rise = {
				Speed = 46, -- 11.5 m/s up at the start
				InheritHorizontal = 0.3, -- x the horizontal velocity at the start
				Time = 0.55,
				Gravity = 90, -- 0.9 x 25 m/s^2
				SteerSpeed = 10, -- 2.5 m/s toward the move input
				SteerDamping = 6, -- damp rate toward the steering velocity
			},
			Hang = {
				EntrySpeed = 2.4, -- 0.6 m/s up on the step the hang starts
				Speed = 1.6, -- 0.4 m/s up while hanging
				Time = 0.25,
			},
			Fall = {
				Speed = 136, -- 34 m/s straight down until grounded
				Timeout = 1.2, -- impact anyway after this
			},
			ArmorMultiplier = 0.25, -- damage taken x0.25 from activation to impact (Armored modifier)
			InvulnerableAfter = 0.3, -- Invulnerable modifier after the impact (GAMEPLAY Q5)
			-- Wave H (Chat 32): damage x2 for 200 HP (INKWAVE 180 / 55 at 100 HP), so the slam still splats
			-- inside KillRadius.
			Blast = {
				Radius = 20.8, -- 5.2 m, feet to feet (3D)
				KillRadius = 12.8, -- 3.2 m: DamageMax inside
				DamageMax = 360,
				DamageMin = 110, -- outside KillRadius: DamageMin + (Max - Min) * OuterScale * (1 - u)
				OuterScale = 0.3, -- 185 at KillRadius -> 110 at Radius
				LosHeight = 3.2, -- 0.8 m above both feet
			},
			Paint = {
				CenterRadius = 14.976, -- 0.72 x 5.2 m
				CenterLift = 1.2, -- 0.3 m
				RingSplats = 9,
				RingAngleJitter = 0.3, -- radians
				RingDistanceMin = 0.55, -- x Blast.Radius
				RingDistanceMax = 0.85,
				RingRadiusMin = 4.4, -- 1.1 m
				RingRadiusMax = 6.8, -- 1.7 m
				RingLift = 2.4, -- 0.6 m
			},
			Camera = { Shake = 1.0 },
			Bots = { Range = 18 }, -- use when an enemy is within 4.5 m
		},

		------------------------------------------------------------------------------------------------
		-- Ink Tempest: thrown rain cloud (damage-over-time zone). INKWAVE_Weapons.md §E.3
		-- (weapons.js:1019-1031, 1062-1086, 1302-1328; actor.js:778-799).
		------------------------------------------------------------------------------------------------
		InkTempest = {
			Id = "InkTempest",
			DisplayName = "Ink Tempest",
			Kind = "Storm",
			DefaultPoints = 180,
			Throw = {
				SpawnHeight = 5.8, -- 1.45 m above the feet
				Speed = 64, -- 16 m/s, same formula as the Ink Grenade
				PitchOffset = 0.28,
				MinPitch = -0.3,
				MaxPitch = 1.1,
				UpBoost = 6,
				InheritVelocity = 0.4,
			},
			Gravity = 96,
			CanisterLifetime = 1.1, -- the cloud forms on first contact or at this canister age (mid-air)
			CanisterSurfaceOffset = 0.84, -- a canister that hits a surface forms its cloud from here
			ThrowLock = 0.35, -- the thrower's body is locked this long (no weapon, speed decays)
			ThrowSpeedDecay = 6, -- horizontal speed x e^(-6 dt) while locked
			Cloud = {
				Height = 18.4, -- 4.6 m above the ground under the canister
				GroundProbeLift = 2, -- probe starts 0.5 m above the canister
				GroundProbeLength = 48, -- 12 m
				Duration = 6.5,
				GrowTime = 0.5, -- visual growth (the damage radius is never scaled)
				FadeTime = 0.6, -- visual fade at the end
				RainStopsBefore = 0.3, -- rain and damage while t < Duration - 0.3
				DriftSpeed = 4.4, -- 1.1 m/s along the horizontal throw direction, through walls
				Radius = 13.6, -- 3.4 m horizontal column
			},
			Rain = {
				Interval = 0.045, -- one splat every 0.045 s (~22/s)
				DropBelowCloud = 3.2, -- drops start 0.8 m under the cloud centre
				ProbeLength = 48, -- 12 m down
				RadiusMin = 1.8, -- 0.45 m
				RadiusMax = 3.2, -- 0.8 m
				SurfaceOffset = 0.4, -- 0.1 m off the surface hit
			},
			Damage = {
				PerSecond = 68, -- wave H (Chat 32): x2 for 200 HP (INKWAVE 34 at 100 HP: still ~2.9 s to splat)
				TickInterval = 0.1, -- server applies PerSecond * TickInterval per tick (INKWAVE: every frame)
				BodyHeight = 4.8, -- LOS from the victim's feet + 1.2 m ...
				CloudClearance = 2.4, -- ... to 0.6 m under the cloud centre
			},
			Bots = { Range = 64 }, -- use when an enemy is within 16 m
		},
	},
}

-- (2026-11-03, weapon balance; reference/weapon_balance) Shared.Config.BalanceConfig overrides the numbers above while
-- this module loads: one file for every weapon and ability. Its attribute Enabled = false restores these numbers.
local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
	(require :: any)(balanceApply).apply("SpecialConfig", config)
end
return Immutable.deepFreeze(config)
