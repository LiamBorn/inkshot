		-- (squid VFX, 2026-10-08, the user's reference video) Into squid form (FormSplash; back to kid form x0.6) and into
		-- / out of own ink (DiveSplash; out x0.7): a crown of ink-mesh globs bursting out of the ink and falling back in,
		-- two pale swirl rings on it and little bubble rings popping. FXController plays both on the ink under the squid,
		-- or on the wall it swims on (PlayOptions.Surface; the lines face that surface's normal).
		FormSplash = {
			Lines = {},
			Ink = {
				{ Kind = "Globs", Count = 22, Speed = { 10, 16 }, Spread = 50, Scale = 1.3, Ground = true, Land = true },
				{ Kind = "Set", Set = "DiveRipple", Scale = 0.62, Ground = true, Offset = 0.08 },
				{ Kind = "Set", Set = "DiveRipple", Scale = 1.1, Ground = true, Offset = 0.08, MinQuality = 2 },
				{ Kind = "Set", Set = "Bubbles", Scale = 1.1, Ground = true, Offset = 0.2, MinQuality = 2 },
			},
		},
		DiveSplash = {
			Lines = {},
			Ink = {
				{ Kind = "Globs", Count = 22, Speed = { 10, 16 }, Spread = 50, Scale = 1.3, Ground = true, Land = true },
				{ Kind = "Set", Set = "DiveRipple", Scale = 0.62, Ground = true, Offset = 0.08 },
				{ Kind = "Set", Set = "DiveRipple", Scale = 1.1, Ground = true, Offset = 0.08, MinQuality = 2 },
				{ Kind = "Set", Set = "Bubbles", Scale = 1.1, Ground = true, Offset = 0.2, MinQuality = 2 },
			},
		},
