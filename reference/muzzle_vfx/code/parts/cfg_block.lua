
	-- (muzzle shot, 2026-10-11; the user: "a small muzzle shot coming out of the guns showing a player a little extra
	-- shooting detail", from the game's impact, trail and mesh) Every gun's shot plays a muzzle shot on the shooter's
	-- VISIBLE barrel: FXController hints each shot with its puppet's Muzzle attachment (the held gun's tip; in first
	-- person the view gun's). It replaces the splash above for those shots; the splash stays for shots without a barrel
	-- (the showroom, a hidden puppet) and the other splashes (Super Jump launch, squid form). A pooled rig follows the
	-- barrel while it shows (its emitters LockedToPart): the Sets.MuzzleShot flash, spikes and ring, a streak in the
	-- round trail's look from the tip to the shot's path (the round's own line starts at the gameplay muzzle, off the
	-- gun), an ink-mesh glob, and now and then a drip off the barrel (DripStyles.Muzzle).
	MuzzleShot = {
		Scale = 1, -- a rifle / pistol shot (the emitters' sizes are studs at 1)
		PerExtraRound = 0.06, -- + scale per extra round of the shot (a shotgun's pellets), up to MaxScale
		MaxScale = 1.4,
		Big = 1.5, -- the charger's shot and the rocket
		Near = { Distance = 5, Scale = 0.7 }, -- a barrel this close to the camera (first person) draws smaller
		FlashAhead = 0.25, -- studs ahead of the tip the flash and ring start (x scale)
		MaxGap = 6, -- studs: a hinted barrel further than this from the shot's origin isn't its own (the splash plays)
		-- The arsenal guns sit yawed GunYaw inside their models (the barrel toward the grip's -X side; measured by the
		-- weapon showroom, reference/weapon_showroom/A_NOTES.md) and their Grip.Muzzle is 0.26-0.48 studs beside the
		-- barrel's tip. The tips in grip space, measured 2026-10-11 by raycasting each WeaponModels gun's meshes along its
		-- barrel (the centre of the frontmost hits; the AK and pistol match the showroom's measured tips within 0.004).
		-- A gun not listed uses its Muzzle attachment and the shot's way.
		GunYaw = math.rad(16),
		Tips = {
			InkAK = Vector3.new(-0.367, 0.437, -2.048),
			InkBurstRifle = Vector3.new(-0.31, 0.397, -1.8),
			InkShotgun = Vector3.new(-0.335, 0.51, -1.892),
			InkSniper = Vector3.new(-0.476, 0.463, -2.61),
			InkRPG = Vector3.new(-0.361, 0.582, -2.302),
			InkPistol = Vector3.new(-0.256, 0.56, -1.569),
		},
		HintRadius = 1.5, -- studs: a hint goes with the frame's shot leaving within this of its origin
		Streak = {
			Reach = 3.5, -- studs along the shot's path past the tip it reaches to (x scale)
			MinLength = 1.5, -- studs (x scale)
			Width = 0.4, -- at the tip (x scale); the far end x TailWidth
			TailWidth = 0.45,
			Life = 0.08, -- seconds
			Thin = 0.5, -- width lost over the fade
		},
		Globs = 1, -- ink-mesh globs spat along the shot (+1 per 3 extra rounds)
		BigGlobs = 2,
		GlobSpeed = { 12, 20 },
		GlobSize = { 0.16, 0.26 },
		Spread = 18, -- degrees
		DribbleEvery = 0.35, -- seconds: at most one drip off a barrel this often (each shot's chance: the tier's)
		DribbleSpeed = 8, -- studs/s along the shot given to the drip (DripStyles.Muzzle keeps its Carry share)
		DribbleWidth = 1,
		Hold = 0.25, -- seconds a rig follows its barrel after a shot (longer than its particles' and streak's lives)
		MaxRigs = 24, -- barrels showing at once (more: the least recently fired one's rig is taken)
	},
