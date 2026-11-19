		-- Swim wake (FXController picks one). On floor ink (squid VFX, 2026-10-08, the reference video): now and then a
		-- pale swirl ring on the ink and a little ink glob hopping out behind the squid.
		SwimWake = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "DiveRipple", Scale = 0.4, Ground = true, Offset = 0.08, Chance = 0.3 },
				{ Kind = "Globs", Count = 1, Speed = { 4, 8 }, Spread = 45, Scale = 0.8, Ground = true, Land = true, Chance = 0.4 },
			},
		},
		-- Wall-swim wake: little teardrops kicked up behind the squid.
		WallWake = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Wake", Scale = 1.1, Direction = "Back" },
			},
		},
