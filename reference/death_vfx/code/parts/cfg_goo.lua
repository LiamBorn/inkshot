	-- (death goo, 2026-10-09) ShotVfx:GooBurst presets: strings of ink-mesh globs bursting out of something. Each
	-- string is a head glob carrying the round's ink trail (a Trails preset) and shedding goo drips (DripStyles), with
	-- beads strung out behind it: they all leave along the head's line at a share of its speed, so the string
	-- stretches out (big at the tip, small near the body), then drag slows them; they hang, droop and shrink away.
	-- From the user's death video (Screen Recording 2026-10-09 at 1.37.44 PM: ~10-12 strings, gone by ~0.8 s);
	-- reference/death_vfx/PLAN.md. Counts are High's (x the tier's Goo scales).
	GooBursts = {
		Death = {
			Strands = 12,
			Beads = 6, -- behind each head
			Speed = { 30, 45 }, -- studs/s of a head at scale 1 (x scale): with Drag, ~10 studs of reach (PLAN D3)
			BeadSpeed = { 0.25, 0.95 }, -- the beads' share of their head's speed: near the body .. next to the head
			Jitter = 2.5, -- degrees a bead leaves off its head's line (a little wobble; 5 scattered the strings)
			Drag = 3.5, -- 1/s: speed x e^(-Drag t)
			Gravity = 18, -- studs/s^2: a light droop
			Start = 0.4, -- studs out of the middle they start (x scale)
			HeadSize = { 0.7, 0.9 }, -- studs (x scale)
			BeadSize = { 0.65, 0.3 }, -- next to the head .. near the body (x scale)
			Stretch = 1.4, -- drawn this long along the flight at full speed, round once it hangs
			HeadLife = { 0.85, 1 },
			BeadLife = { 0.65, 0.9 }, -- the video's strings still hang at +0.75 s, gone by ~+0.85 s
			Shrink = 0.35, -- the share of the life spent shrinking away
			Cone = 105, -- degrees around the surface's normal the strings spread over (on a wall at most 90 - Jitter - 5)
			FloorProbe = 12, -- studs below the burst it looks for the floor (a string that reaches it ends there)
			AltShare = 1 / 3, -- strings in the second ink (the victim's own), when there is one (PLAN D1)
			Trail = "Goo", -- Trails preset on the heads (tiers with Goo.Trails)
			Drip = "JumpGoo", -- DripStyles shed by the heads (tiers with Goo.Drips)
			DripEvery = 0.3, -- seconds between two drips off a head (Edit preview: every 0.12 s left ~70 drips per death)
			DripWidth = 1,
			-- studs from the camera: everything / half the strings, no trails or drips / none (the burst's other
			-- lines still play)
			Lod = { Full = 70, Thin = 150, ThinShare = 0.5 },
			-- the victim's own view (PLAN D5): strings at least Angle degrees off the camera's way, bits within Near
			-- studs of the camera hidden
			CameraSafe = { Angle = 35, Near = 3 },
		},
	},
