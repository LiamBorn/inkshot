--!strict
--[[
	InspectConfig — the mid-match gun inspect (gun inspect build, 2026-10-10; reference/gun_inspect/PLAN.md and
	WORKPLAN.md). Press V / D-pad down / the touch INSPECT button and the character lifts the held gun, shows one
	side, flips it over, turns it slowly to show the other side and swings it back into the hold, timed on the
	user's reference video. Cosmetic only: an inspect never blocks, eats or delays an input.

	Units: seconds, studs, degrees. Owner: the lead of the gun inspect build (a contract shared by streams A-D:
	ask the lead before changing a value).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

return Immutable.deepFreeze({
	-- The whole motion. The server's InspectEndsAt = start + Duration (ServerTime); another client plays a remote
	-- inspect from elapsed = Duration - (InspectEndsAt - Workspace:GetServerTimeNow()).
	Duration = 3.0,

	-- The beats (seconds from the start; PLAN.md §3.3). InspectMotion's keys sit on these times. (2026-10-10, smoother)
	-- The lift is 0.40 s (was 0.30) and the flip 0.30 s (was 0.15 s, which peaked at about 2000 deg/s: a pop).
	Beats = {
		FirstSide = 0.40, -- lifted, the first side toward the camera (held with a slow drift)
		Flip = 1.38, -- the flip starts ...
		SecondSide = 1.68, -- ... and ends: the second side, turned slowly
		Return = 2.55, -- the swing back into the hold starts (the camera push-in eases out from here)
		Settle = 2.92, -- back in the hold; Duration ends the settle
	},

	-- (decision I4 = A) a press during an inspect restarts it, at most once per this many seconds
	RestartSpacing = 0.5,

	-- A cancelled inspect fades back into the hold over this long. Fire and Zoom snap back on the same frame.
	CancelBlend = 0.12,

	-- (decision I1 = A) the camera push-in: CameraController keyed modifiers under Camera.Key while inspecting
	Camera = {
		Key = "Inspect",
		BoomModifier = -9, -- studs added to the boom (kid boom 18 -> 9; below 11.2 the camera slides over the shoulder)
		FovKick = -3, -- degrees (negative = narrower)
		-- (2026-10-10, smoother) the push-in eases in over EaseIn s from the start and out over EaseOut s from
		-- Beats.Return (smoothstep), instead of switching on and off; a cut-short inspect lets go at once
		EaseIn = 0.45,
		EaseOut = 0.4,
	},

	-- (decision I2 = A) everyone sees it: RequestWeaponAction "BeginInspect" / "EndInspect" (Types.Combat) and the
	-- record attribute InspectEndsAt (Types.Keys), cleared on EndInspect, a shot, a reload, a slot switch, BeginZoom
	-- or death
	Server = {
		MinSpacing = 0.5, -- BeginInspect at most once per this many seconds per combatant
	},

	-- (decision I6 = A) soft handling clicks, heard only by the inspecting player (existing weapon sounds)
	Sounds = {
		Enabled = true,
		Volume = 0.35, -- relative to the cue's own volume
	},

	--[[
		(2026-11-10, weapon inspect build; reference/weapon_inspect/PLAN.md and build/lead/CHANGES.md; the user: "animating
		the players humanoid to allow them to be able to turn the gun in all different angles ... make sure all the
		animations are smooth") The SHOWCASE inspect: the gun comes up and shows its left side, top, right side and
		underside, then goes back to the hip. Its keys are Shared/Characters/InspectShow (one preset per kind of gun);
		the first-person arms follow their hand points (CharacterVisualController.FpsViewModel's arm solver).
		Style = "Classic" is the 3.0 s inspect above, untouched. Live switch: the attribute Style on this ModuleScript
		("Classic" | "Showcase") wins over this value on every client and the server.
	]]
	Style = "Showcase",
	Showcase = {
		CancelBlend = 0.16, -- a blended cancel: a reload, a swap, the grenade, a special, ink form, the map, a hit
		FastReturn = 0.10, -- first person: the gun's way back after a snap (fire, charge, zoom); the shot is not delayed
		RestartGlide = 0.28, -- first person: a restart glides from the pose on screen
		Engage = 0.3, -- the hands move from the rig's hold to their inspect points (and back) over this long
		Bob = 0.4, -- how much of the walk bob the gun keeps while it is up
		-- (2026-11-12) first person, a wall in front of the eye: the pose backs off by its own reach, the deeper end of
		-- the gun plus WallGirth studs for its thickness there (FpsViewModel.showReach), and by at most WallPullMax studs:
		-- nearer than that the far end may dip into the wall, which reads better than a gun 2x and more its size. (It
		-- used to borrow the hip's whole pull, up to 1.4 studs: a long gun filled the screen 3 studs from a wall.)
		WallGirth = 0.15,
		WallPullMax = 0.7,
		FovKick = -4, -- the camera's push-in (Camera.FovKick is the Classic one)
		Vignette = 0.16, -- edge darkening while the gun is up (WeaponController.InspectVignette); 0 = none
		ReferenceFov = 80, -- the vertical field of view the key positions were set at (they scale like the hip does)
		-- hold V: after After s the clock eases to a stop over Ease s; a slow sway carries on; Max s in all per inspect
		Hold = { After = 0.22, Ease = 0.15, Max = 8, SwayYaw = 3.2, SwayTilt = 4.5, SwayTip = 1.6 },
		-- a drift that is always on (degrees), so the gun never stops dead on a key
		Life = { Tip = 1.6, Tilt = 2.2, Yaw = 1.2 },
		Settle = { Time = 0.34, Dip = 0.03, Nod = 1.2 }, -- landing in the hip hold: studs, degrees
		-- the arm solver (camera space, studs): each arm points back at its shoulder
		ShoulderRight = Vector3.new(1.35, -2.75, 2.1),
		ShoulderLeft = Vector3.new(-1.05, -2.7, 1.7),
		ArmRoll = 0.35, -- how much an arm's top follows the gun's top
		-- hand points in the gun's BARREL frame at its Grip (X is measured from the barrel line, -Z along the barrel)
		GripHand = Vector3.new(0, -0.36, 0.14), -- the right arm's front end: around the grip
		SupportDrop = 0.2, -- the left arm's front end sits this far under the gun's support point
		SpinPivot = Vector3.new(0, 0.02, -0.2), -- the trigger guard: the pistol's finger spin turns about it
		Pump = { Travel = 0.24, Time = 0.5, Before = 0.62 }, -- the shotgun's rack: studs, s, s before the right-side look ends
		-- third person: the grip held in front of the chest (UpperTorso frame, studs), the head tipped down (radians)
		Chest = { Side = 0.4, Height = 0.15, Front = 1.0, HeadTip = 0.28, AimPitch = 0.1, AimYaw = 0.15, In = 0.35, Out = 0.4 },
		--[[
			(2026-11-11, the user: "build the Weapon Inspect for players that are in 3rd person also"; reference/weapon_inspect/
			build/third/CHANGES.md) A player in the 3RD PERSON match view (SETTINGS > CONTROLS > CAMERA VIEW) sees their own
			inspect: while they stand still their character turns round to the camera and shows the gun (the chest hold
			above), and the camera comes in close with the gun in the middle of the screen. Both go back as the gun returns
			(the Return beat), at once on a snap. Moving turns the body back and lets the camera out until they stand again.
			Only the player's own view changes: everyone else sees the chest hold on the body's real facing.
			(2026-11-12, seen live) It needs room behind the player: with a wall or a crate there the lens sat 1.8 studs from
			the head. Under MinRoom studs of boom it does not happen (the plain 3RD PERSON view, the body on its real facing);
			once it plays it lets go under LetGoRoom and comes back from MinRoom (CameraController:GetCloseUpRoom).
			Enabled = false = 2026-11-10 (no turn, no close-up). Live switch: the attribute ThirdShow (boolean) on this
			ModuleScript wins over Enabled (WeaponController.InspectThird).
		]]
		Third = {
			Enabled = true,
			Boom = -13, -- studs added to the boom (the 3RD PERSON view's 20 -> 7: the lens about 5 studs from the gun)
			-- studs the camera's pivot sits lower again (MatchThird.Lower already took 2.4): the gun at mid-screen. (2026-11-12,
			-- seen live) 2.0 left every gun low, the pistol's grip behind the ability cards; 2.9 puts the pistol, the sniper and
			-- the rocket launcher on the crosshair's height at the camera's usual pitch
			Lower = 2.9,
			Center = 1, -- 0..1 how far the lens comes back from over the shoulder (1 = right behind the aim line)
			CameraIn = 0.5, -- s the close-up takes to ease in (smoothstep) ...
			CameraOut = 0.45, -- ... and out from the Return beat (a cut-short inspect: CancelBlend / FastReturn)
			FaceOffset = 0.3, -- radians the body turns past facing the lens: a three-quarter view, the gun hand nearer
			TurnIn = 0.45, -- s the body takes to turn round to the camera (smoothstep) ...
			TurnOut = 0.5, -- ... and back to its facing
			MoveSpeed = 3, -- studs/s: faster than this is moving (the body turns back, the camera lets go)
			StopSpeed = 1.2, -- studs/s: slower than this for StopTime s is standing again
			StopTime = 0.12,
			MinRoom = 5, -- (2026-11-12) studs of boom the close-up needs behind the player to start (it asks for 7)
			LetGoRoom = 4.2, -- ... and under this it lets go (the player looked round into a wall)
		},
		DefaultPreset = "Rifle",
		-- per gun: its preset and where the left hand cradles it under the receiver (barrel frame at the Grip; the
		-- handguard point is Puppet's own support point). A gun that is not listed plays DefaultPreset.
		Guns = {
			InkAK = { Preset = "Rifle", Under = Vector3.new(0, -0.44, -0.52) },
			InkBurstRifle = { Preset = "Rifle", Under = Vector3.new(0, -0.51, -0.4) },
			InkShotgun = { Preset = "Rifle", Under = Vector3.new(0, -0.32, -0.47), Pump = true },
			InkSniper = { Preset = "Long", Under = Vector3.new(0, -0.33, -0.66) },
			InkRPG = { Preset = "Heavy", Under = Vector3.new(0, -0.4, -0.51) },
			InkPistol = { Preset = "Pistol" },
		},
	},
})
