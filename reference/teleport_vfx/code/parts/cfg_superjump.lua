	-- (teleport, 2026-10-09; the user: the trail "w/ little ink goo" when a player jumps to a teammate, "the impact
	-- when the user lands", and "an area vfx of where the teammate is going to land" redesigned with this VFX)
	-- Super Jump ink, drawn on every client by MapController's JumpMarkers. References: Screen Recording 2026-10-08
	-- at 8.41.14 PM (an enemy's view) and 8.43.00 PM (the jumper's view).
	SuperJump = {
		Lift = 1.2, -- studs above the jumper's feet point the trail and goo follow (the squid's body)
		Trail = "SuperJump", -- Trails preset seen by everyone else
		SelfTrail = "SuperJumpSelf", -- ... and by the jumper
		DropsEvery = 1.6, -- studs of flight between two puffs of TrailDrops (at most one a frame: the dotted arc)
		GooEvery = 6, -- studs of flight between two ink-mesh goo drops (DripStyles.JumpGoo)
		GooWidth = 1.5, -- their size scale
		Range = 420, -- studs from the camera the flight's and the marker's ink still show within (jumps cross the map)
		LaunchScale = 1.1, -- the launch's splash pointing up (muzzle splash bank scale)
		RippleScale = 1.8, -- the flat swirl ripple of the launch and the landing (bank scale: ~9.6 studs across)
		LandSize = 6.5, -- PlayImpact size of the landing (>= Impact.BigSize: the big splat with swirl, specks, sparks)
		LandWait = 0.3, -- seconds the landing waits at most for the visible jumper to come down
		LandNear = 3.5, -- studs: the visible jumper this close to the landing spot has come down
		PulseEvery = { Charge = 0.55, Launch = 0.3 }, -- seconds between two swirl ripples on the landing marker
		PulseScale = 1.8, -- their bank scale (the swirl ring just inside the marker's ring)
		Field = "JumpMarker", -- Fields preset under the landing marker
		MaxFlightSpeed = 600, -- studs/s: a bigger move between two frames is a snap (no ink laid along it)
	},
	-- Ink-mesh drip looks other than a round's (ShotVfx:Drip's `style`; sizes x the width given).
	DripStyles = {
		-- (teleport) goo shaken off a super jumper: bigger drops that hang a moment, then fall
		JumpGoo = {
			Size = { 0.3, 0.55 },
			Stretch = 1.5,
			Carry = 0.05, -- of the jumper's velocity
			Drop = { 0, 3 }, -- studs/s down at the start
			Jitter = 3,
			Gravity = 46,
			Life = { 0.6, 0.95 },
			Shrink = 0.35,
		},
	},
	-- Areas of rising ink (ShotVfx:Field), refreshed every frame while they show.
	Fields = {
		-- (teleport) the Super Jump landing marker: an ink column (two beams in the trail's style) with teardrops and
		-- specks climbing it from a ring
		JumpMarker = {
			Points = 8, -- emission points around the ring (+ one in the middle)
			RingAt = 0.45, -- x the radius
			Emitters = { -- particles per second per point (x the tier's CountScale)
				{ Name = "RiseDrops", Rate = 2.2 },
				{ Name = "RiseSpecs", Rate = 0.7 },
			},
			Scale = 1, -- emitter size scale
			Column = {
				Height = 70,
				-- the trail's lighting: mostly unlit, so the ink keeps its colour in sun and shade
				Brightness = 1,
				LightEmission = 0.1,
				LightInfluence = 0.15,
				Pulse = 0.08, -- +- width
				PulseRate = 7, -- rad/s
				FadeTime = 0.3, -- seconds the column fades out once the marker goes
				Beams = {
					-- a faint wide glow, a soft body, then a brighter core (stacked flat beams read as a soft round
					-- column; one alone looked like a plank up close, Edit preview 2026-10-09); White = mix toward
					-- white, Width = { base, top }
					{ Width = { 6.6, 5 }, White = 0.05, Transparency = { { 0, 0.8 }, { 0.3, 0.88 }, { 1, 1 } } },
					{ Width = { 3.6, 2.6 }, White = 0.1, Transparency = { { 0, 0.55 }, { 0.35, 0.72 }, { 1, 1 } } },
					{ Width = { 1.1, 0.6 }, White = 0.3, Transparency = { { 0, 0.2 }, { 0.5, 0.6 }, { 1, 1 } } },
				},
			},
		},
	},
