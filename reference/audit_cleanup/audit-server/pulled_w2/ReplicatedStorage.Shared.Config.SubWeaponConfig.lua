--!strict
--[[
	SubWeaponConfig — every sub-weapon number (balance lives here; BombService and the shared
	Shared/Weapons/Subs modules hold behaviour only).

	Values follow INKWAVE @ 53b9aa3 (Documentation/Reference/INKWAVE_Weapons.md §D.1) converted at
	4 studs per metre (distances, speeds and accelerations x4; times, damage and ink unchanged).
	Keys of `Subs` MUST equal the sub-weapon ids of Shared/Config/ItemCatalog (Tests/Bombs checks it).
	The HUD reads `Subs.<Id>.InkCost` for the bomb chip (UIController Catalog.subInkCost).

	Throw formula (INKWAVE weapons.js:995-999), shared with the Ink Tempest canister:
		pitch = clamp(aimPitch + PitchOffset, MinPitch, MaxPitch)          (radians)
		velocity = flatAim * cos(pitch) * Speed + up * (sin(pitch) * Speed + UpBoost)
		           + InheritVelocity * thrower's horizontal velocity
	Owner: Chat 11.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

local config = {
	-- (2026-10-16, GameplayHUDNew D10) seconds after every accepted throw before the same combatant (player or bot) may
	-- throw a sub weapon again, while a match is live (BombService): replicated as the record attribute
	-- GrenadeLockedUntil (ServerTime), the HUD's G ability slot counts it down; an early throw is refused with
	-- "Cooldown". The ink cost and Validation.MinThrowInterval stay. Rollback: 0 (off).
	GrenadeCooldown = 10,

	Framework = {
		SimulationStep = 1 / 60, -- bombs integrate with the same fixed step as projectiles
		MaxStepsPerFrame = 30, -- per bomb per frame (catch-up after a hitch or a lag-compensated throw)
		KillPlaneY = -13.6, -- lost below this (INKWAVE waterY - 1.8 m), no blast
		MaxLifetime = 10, -- safety: a bomb that never arms is removed after this (not in INKWAVE)
		MaxActivePerOwner = 4, -- safety cap (ink already limits honest play to ~1 per 1.7 s)
		MaxInheritSpeed = 60, -- studs/s: the thrower velocity used for InheritVelocity is clamped to this
		-- A bomb that arms against a floor reports "Bounced" (with FuseEndsAt); later bounces are reported
		-- only when the normal speed reaches this (rolling contacts are silent), at most MaxBounceEvents.
		BounceEventMinSpeed = 16,
		MaxBounceEvents = 6,
		RemoteFastForward = 0.5, -- seconds a client catches a remote bomb up at most

		-- Server validation of RequestThrowBomb (NetworkConfig holds the transport bounds).
		Validation = {
			MinThrowInterval = 0.25, -- ClientTime spacing between accepted throws (s)
			MaxFutureSkew = 0.25, -- ClientTime may lead the server clock by at most this (s)
			MaxOriginOffset = 6, -- studs between the claimed origin and the server's spawn point (history)
			OriginHistoryWindow = 0.15, -- extra seconds of the thrower's history searched
			-- (2026-10-12, live fix: shots) a player's throw origin too far from the history is also judged against
			-- the newest chest carried along the server-observed velocity (the server's copy trails the client on jump
			-- pads, falls, ping) for one-way latency + OriginLeadSlack s, at most OriginLeadMax, at most
			-- OriginLeadMaxDistance studs; no carry through a wall, none for bots (WeaponConfig Validation has the same)
			OriginLeadSlack = 0.1,
			OriginLeadMax = 0.35,
			OriginLeadMaxDistance = 36,
			OriginLeadVelocitySpan = 0.1,
		},
	},

	Subs = {
		------------------------------------------------------------------------------------------------
		-- Ink Grenade (2026-10-03, replaced the Splat Bomb): the Splat Bomb's numbers (INKWAVE_Weapons.md
		-- §D.1), drawn as the Ivory arsenal grenade (Visual.Model).
		------------------------------------------------------------------------------------------------
		-- Wave H (Chat 32, WAVE_H.md §4.4): the utility-slot grenade, thrown from the ink tank (half of it since
		-- 2026-10-10, was 55 %), 140 at the centre falling off to 40 at 12 studs for 200-HP combatants.
		InkGrenade = {
			Id = "InkGrenade",
			DisplayName = "Ink Grenade",
			Kind = "Bomb",
			Slot = "Utility", -- wave H weapon slot (Shared/Weapons/WeaponSlots)
			-- (2026-10-10, user request: unlimited grenades, "when a user throws a grenade it'll use up 1/2 of the
			-- ink") was 55; paid on release; need >= 50 (half of PlayerConfig.Ink.Max)
			InkCost = 50,
			Throw = {
				SpawnHeight = 5.4, -- above the feet (1.35 m)
				-- (2026-10-10, user request: "increase the throwing range") was 54 (13.5 m/s): a level aim's first
				-- contact 32 -> 48.5 studs, the longest throw 40 -> 65 studs
				Speed = 72, -- 18 m/s
				PitchOffset = 0.28, -- radians added to the aim pitch (16.0 degrees)
				MinPitch = -0.3, -- radians (-17.2 degrees)
				MaxPitch = 1.1, -- radians (63.0 degrees)
				UpBoost = 6, -- 1.5 m/s
				InheritVelocity = 0.4, -- x the thrower's horizontal velocity
			},
			Gravity = 96, -- 24 m/s^2
			Bounce = {
				Restitution = 1.35, -- v += n * (-Restitution * v.n): 35 % of the normal speed comes back
				FloorDamping = 0.45, -- then v *= this on floors (normal.Y > FloorNormalY)
				WallDamping = 0.6, -- ... or this on walls
				FloorNormalY = 0.6, -- floor-like surfaces arm the fuse (slope < 53 degrees)
				SurfaceOffset = 0.84, -- re-placed this far off the surface (0.21 m)
			},
			Fuse = 0.95, -- seconds from the first floor contact; the bomb keeps rolling
			Blast = {
				Radius = 12, -- measured to the victim's feet + VictimHeight
				FullDamageRadius = 2, -- full damage inside
				DamageMax = 140,
				DamageMin = 40, -- dmg = lerp(DamageMin, DamageMax, k^2), k = 1 - clamp((d - Full)/(Radius - Full))
				VictimHeight = 2.8, -- 0.7 m above the feet
				LosHeight = 1.2, -- line of sight starts 0.3 m above the blast centre
			},
			Paint = {
				Radius = 10.8, -- 2.7 m centre splat (omnidirectional: floors and walls)
				Lift = 0.8, -- centre splat 0.2 m above the blast
				Satellites = 5,
				SatelliteDistanceMin = 0.6, -- x Radius from the centre
				SatelliteDistanceMax = 1.0,
				SatelliteRadiusMin = 2.8, -- 0.7 m
				SatelliteRadiusMax = 4.8, -- 1.2 m
				SatelliteLift = 2, -- 0.5 m
			},
			Telegraph = {
				BeepIntervalStart = 0.3, -- beeps every 0.3 -> 0.1 s while the fuse burns (cosmetic)
				BeepIntervalEnd = 0.1,
				Swell = 0.35, -- the bomb swells to x1.35
				DangerRing = true, -- ground ring of Blast.Radius filling with the fuse
			},
			Camera = {
				Shake = 0.6,
				RumbleRange = 56, -- 14 m
			},
			Visual = {
				Model = "InkGrenade", -- ReplicatedStorage.WeaponModels.<Model> (BombVisuals; an ink band shows the team)
				Diameter = 1.6, -- 0.2 m radius body
				ArcBeadEvery = 2, -- arc preview: one bead every 2 simulation steps (INKWAVE)
				ArcMaxBeads = 50, -- (2026-10-10) was 44: 1.67 s of flight, the steepest Speed 72 throw lands in 1.54 s
				ArcBeadSize = 0.35,
			},
			Bots = {
				-- (2026-10-10) with Speed 72 (was 20 / 56): explosions land within 1 stud from 24 to ~58 studs and
				-- within ~2.4 to 76 (BombAim.SolveBomb); 80 misses by ~6 (the old 56 missed by ~10)
				MinRange = 24, -- 6 m
				MaxRange = 80, -- 20 m
				MinInk = 58, -- InkCost + a reload's worth of margin (2026-10-10: was 63 with the 55 cost)
			},
		},
	},
}

-- (2026-11-03, weapon balance; reference/weapon_balance) Shared.Config.BalanceConfig overrides the numbers above while
-- this module loads: one file for every weapon and ability. Its attribute Enabled = false restores these numbers.
local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
	(require :: any)(balanceApply).apply("SubWeaponConfig", config)
end
return Immutable.deepFreeze(config)
