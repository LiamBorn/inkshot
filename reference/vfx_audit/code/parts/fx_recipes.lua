		-- (VFX audit, 2026-10-09) every ink moment below plays the new ink look (the user's commSplats2 pack through
		-- ProjectileRenderer / ShotVfx: `Ink` lines, ShotVfxConfig.Sets); `Lines` keep only soft mists. A big splat
		-- (bombs, specials, rockets, full-charge charger ends): the pack's big splat; one already drawn there by the
		-- renderer (a bomb's / special's own) is not drawn twice (ProjectileRenderer dedupes big impacts)
		PaintImpactBig = {
			Lines = {
				{ Style = "Mist", Count = 1, Speed = { 1, 2 }, Spread = 40, MinQuality = 2 },
			},
			Ink = {
				{ Kind = "Splat", Size = 0, SizePerRadius = 1 },
			},
		},
		-- Ink smacking a body (every hit near the camera; attacker's colour): the burst's small splat + teardrops.
		HitSplash = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Hit", Scale = 0.4, Direction = "Forward" },
			},
		},
		-- The local player's confirmed hit (CombatFeedback) at the hit point: the pack's glowing sparks + teardrops.
		HitSpark = {
			Critical = true,
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Sparks", Scale = 0.62, Direction = "Back" },
				{ Kind = "Set", Set = "Drops", Scale = 0.4, Direction = "Back" },
			},
		},
		-- Hit on a protected target (CombatFeedback.Blocked): the same sparks in dull grey (data.Color), no ink.
		ImmuneSpark = {
			Critical = true,
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Sparks", Scale = 0.62, Direction = "Back" },
			},
		},
		-- A character bursting into the killer's ink (CharacterVisualController.Burst): the burst Part at full size
		-- (swirl, splat, sparks, specks), ink globs thrown up, a swirl ripple and a ring of globs on the ground.
		DeathBurst = {
			Critical = true,
			Sound = "SplatBig",
			SoundVolume = 1,
			Lines = {
				{ Style = "Mist", Count = 3, Speed = { 2, 5 }, Spread = 80, Direction = "Up", MinQuality = 2 },
			},
			Ink = {
				{ Kind = "Set", Set = "Body", Scale = 1.8, Direction = "Up" },
				{ Kind = "Globs", Count = 9, Speed = { 10, 20 }, Spread = 75, Direction = "Up", Scale = 1.3 },
				{ Kind = "Set", Set = "JumpRipple", Scale = 1.8, Direction = "Up", Ground = true },
				{ Kind = "Ring", Radius = 5, Direction = "Up", Ground = true, MinQuality = 2 },
			},
		},
		-- Kid <-> squid swap (form pop) at the character: a small splash up + a ripple on the ground.
		FormSplash = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Muzzle", Scale = 0.62, Direction = "Up" },
				{ Kind = "Set", Set = "JumpRipple", Scale = 0.62, Direction = "Up", Ground = true },
			},
		},
		-- Diving into / popping out of own ink (local player: MovementController Dived / Emerged).
		DiveSplash = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Muzzle", Scale = 0.4, Direction = "Up" },
				{ Kind = "Set", Set = "JumpRipple", Scale = 0.62, Direction = "Up", Ground = true },
			},
		},
		-- Respawn pop on the spawn pad under the dropping character (AnimationEvent "Spawned" after a death): a big
		-- swirl ripple, a splash up and shiny specks.
		RespawnPop = {
			Critical = true,
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "JumpRipple", Scale = 1.8, Direction = "Up", Ground = true },
				{ Kind = "Set", Set = "Muzzle", Scale = 1.1, Direction = "Up", Ground = true },
				{ Kind = "Set", Set = "Glint", Scale = 1.1, Direction = "Up", Ground = true, MinQuality = 2 },
			},
		},
		-- SpecialReady false -> true on a combatant record: shiny specks + a swirl ripple.
		SpecialReady = {
			Critical = true,
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Glint", Scale = 1.1, Direction = "Up" },
				{ Kind = "Set", Set = "JumpRipple", Scale = 1.1, Direction = "Up", Ground = true },
			},
		},
		-- Trickle while a combatant's special is ready (per-frame, rate = tier GlowRate): a rising speck.
		SpecialGlow = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Shimmer", Scale = 1.1, Direction = "Up" },
			},
		},
		-- Swim / wall-swim wake: little teardrops kicked up behind the squid.
		SwimWake = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Wake", Scale = 1.1, Direction = "Back" },
			},
		},
		WallDrip = {
			Lines = {},
			Ink = {
				{ Kind = "Drip", Count = 1, Width = 0.6, Speed = { 1, 3 }, Direction = "Down" },
			},
		},
		-- The kid comes up wet: ink-mesh drips (the rounds' drips).
		InkDrip = {
			Lines = {},
			Ink = {
				{ Kind = "Drip", Count = 1, Width = 0.6, Speed = { 0.5, 2 }, Direction = "Down" },
			},
		},
		LandSplash = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Drops", Scale = 0.4, Direction = "Up", Ground = true },
				{ Kind = "Set", Set = "JumpRipple", Scale = 0.62, Direction = "Up", Ground = true },
			},
		},
		JumpSplash = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Drops", Scale = 0.4, Direction = "Up", Ground = true },
			},
		},
		-- Bombs, slams (Chat 11 / 12): data { Position, Color, Radius? }. The ink itself (the pack's big splat, the
		-- slam's glob ring and swirl ripple) is drawn by SubSpecialController's BombVisuals / SpecialVisuals; this
		-- keeps the sound, the shake, the blur and a soft mist.
		Explosion = {
			Critical = true,
			Sound = "BombExplode",
			Shake = 0.6,
			Blur = 0.8,
			Lines = {
				{ Style = "Mist", Count = 4, Speed = { 2, 6 }, Spread = 90, Direction = "Up", MinQuality = 2 },
			},
		},
		-- Weapon muzzle puff (Chat 07 / 12): data { Position, Direction, Color }. The splash itself is the renderer's
		-- (ShotVfx Muzzle, for every round it spawns); this keeps a soft mist on High.
		MuzzleSplash = {
			Lines = {
				{ Style = "Mist", Count = 1, Speed = { 1, 2 }, Spread = 20, Direction = "Forward", MinQuality = 3 },
			},
		},
		-- Empty trigger (Chat 07): a dry sputter of grey teardrops at the muzzle + the EmptyClick cue.
		DryFire = {
			Critical = true,
			Sound = "EmptyClick",
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Sputter", Scale = 0.4, Direction = "Forward" },
			},
		},
