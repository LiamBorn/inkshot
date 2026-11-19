--!strict
--[[
	CameraConfig — third-person camera rig: placement, follow springs, collision probe, FOV, recoil,
	shake, mode blends, spectate (death cam; wave H values by Chat 40) / overview, aim ray and aim assist.
	Units: studs, degrees, seconds. Spring stiffness values (Omega) are rad/s, smoothing rates
	(Lambda / Smoothing / Rate) are 1/s for damp(a, b, lambda, dt) = lerp(a, b, 1 - exp(-lambda*dt)).

	Starting values are INKWAVE @ 53b9aa3 (src/game/cameraRig.js, src/game/physics.js,
	src/game/player.js) converted at 4 studs per metre, radians to degrees. Every number and its
	source line: Documentation/Reference/INKWAVE_Movement.md §14.
	Owner: Chat 02.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

return Immutable.deepFreeze({
	-- Boom = distance from the pivot back to the lens (cameraRig.js:54,370-383).
	Boom = {
		Kid = 18,
		Squid = 16.4,
		Submerged = 16.4, -- swimming or wall-swimming (still squid form)
		WantSmoothing = 6, -- damp lambda on the wanted length
		ChargeShorten = 2.4, -- per unit of weapon charge (callers: SetBoomModifier("Charge", -2.4 * charge))
		SwimExtra = 1.4, -- added while submerged, ramping with horizontal speed ...
		SwimExtraStartSpeed = 24, -- ... from this speed (studs/s)
		SwimExtraFullSpeed = 48, -- ... to this speed
		FlightExtra = 4.8, -- super-jump flight (SetFlightMode)
		Min = 1.8,
		InOmega = 22, -- pulling in: omega = InOmega + InOmegaDeep * deep
		InOmegaDeep = 26,
		DeepRange = 4, -- deep = clamp((boom - hard) / DeepRange, 0, 1)
		OutOmega = 3.6, -- easing back out
		-- INKWAVE lets the lens trail up to 6.4 studs past the centre-ray limit (hidden by its see-through
		-- dither). We keep the lens on the near side of the line of sight: it never clips through walls.
		MaxPastHard = 0,
	},

	Pivot = {
		KidHeight = 7.4, -- above the feet
		SquidHeight = 5.2,
		SubmergedHeight = 4.6,
		HeightOmega = 11,
		LensLift = 0.6, -- lens (and look target) sit this far above the pivot line
	},

	-- Over-the-shoulder slide when the boom is forced short (cameraRig.js:394-401).
	Shoulder = {
		MaxOffset = 2.2,
		StartBoom = 11.2, -- slide starts below this boom ...
		FullBoom = 4, -- ... and is complete at this boom (smoothstep)
		WallClearance = 1,
		Smoothing = 8,
	},

	-- (2026-11-11, user: "Raise the camera a little more" and "When the player wants to fire make it so that they can see the weapon of the gun";
	-- reference/camera_view_setting/build/CHANGES.md) The 3RD PERSON match view (SETTINGS > CONTROLS > CAMERA VIEW,
	-- MatchView "Third"): CameraController/ThirdFrame frames the follow camera over the right shoulder with the player
	-- higher on screen, left of the crosshair and above the HUD's ability cards; while the player fires or aims (Fire /
	-- Zoom held, or zoomed in) and FireHold seconds after, the camera comes in closer and further over the shoulder so
	-- the gun in their right hand shows. First person, the lobby and the 1ST PERSON players never use it.
	-- Enabled = false = the plain follow camera of 2026-11-10 (boom 18, pivot 7.4, centred).
	MatchThird = {
		Enabled = true,
		Shoulder = 2.8, -- studs the lens sits right of the player (over the right shoulder)
		Lower = 2.4, -- studs the look point sits lower in kid form (pivot 7.4 -> 5): the player stands higher on screen
		Boom = 2, -- studs added to the boom (18 -> 20): room for the whole player above the ability cards
		FireShoulder = 3.2, -- while firing / aiming: further over the shoulder ...
		FireBoom = -7, -- ... and this much closer (20 -> 13), so the gun is in full view
		FireHold = 0.8, -- s the fire view stays after the trigger / zoom is let go
		InRate = 10, -- 1/s easing in (the view, the fire view)
		OutRate = 4, -- 1/s easing out of the fire view
		-- (2026-11-11, third-person polish; reference/tps_polish/CHANGES.md) the fire view moves on a critically damped
		-- spring (rad/s in / out) in place of the two plain eases above: the same 7 studs with no snap at the start (the
		-- dolly's top acceleration was 363 studs/s^2). FireSpring = nil = the eases of the morning (InRate / OutRate).
		FireSpring = { In = 12, Out = 5 },
	},

	-- Pitch in degrees, positive looks up (player.js:88, cameraRig.js:51, main.js:462).
	Pitch = {
		Min = -60.160568,
		Max = 65.890146,
		Initial = -5.729578,
		Respawn = -6.875494,
	},

	-- Follow springs (cameraRig.js:300-348).
	Follow = {
		HorizontalOmega = 30,
		FlightHorizontalOmega = 20,
		FeedForward = 0.72, -- share of the spring lag cancelled by velocity feed-forward
		StrafeLookAheadTime = 0.045, -- seconds of lateral velocity
		StrafeLookAheadMax = 1.28,
		StrafeLookAheadOmega = 3.2,
		SnapDistance = 24, -- teleports (Manhattan XZ or vertical) snap the springs
		VerticalVelocitySmoothing = 30,
		VerticalVelocityClamp = 120,
		GroundedOmega = 13, -- grounded or wall swimming
		GroundedLead = 0.5,
		FlightOmega = 16, -- super-jump flight / specials
		FlightLead = 0.85,
		FallingOmega = 15, -- dropping below the take-off height
		FallingLead = 0.8,
		HopOmega = 7.5, -- ordinary jump: keeps the horizon calm
		HopLead = 0.25,
		FallBelowTakeoff = 1,
		-- Landing dip: an under-damped spring kicked on landings faster than MinSpeed (studs/s).
		DipMinSpeed = 16,
		DipImpulsePerSpeed = 0.045,
		DipMaxImpulse = 1.8,
		DipOmega = 13,
		DipZeta = 0.82,
		DipMin = -1.2,
		DipMax = 0.48,
		-- The camera's own ground probe under the subject (a spherecast; Roblox adaptation).
		GroundProbeRadius = 0.9,
		GroundProbeTolerance = 0.75,
		MaxFrameDt = 0.1, -- longer frames (hitches) are clamped
	},

	-- Soft cylinder probe of 15 rays parallel to the boom (physics.js:13-15,283-302).
	Collision = {
		ProbeRadius = 2.48,
		Padding = 1.2, -- each hit limits the boom to hitDistance - Padding
		InnerRingCount = 6,
		InnerRingScale = 0.5,
		InnerRingWeight = 0.75,
		OuterRingCount = 8,
		OuterRingScale = 1,
		OuterRingWeight = 0.4,
		OuterRingPhase = 22.345354, -- degrees (0.39 rad)
		FloorNormalY = 0.6, -- centre-ray hits steeper than this are floors: never go under them
		-- Roblox additions (not in INKWAVE): the pivot is pulled back to the subject if it would sit in
		-- geometry, and a final pivot -> lens segment test keeps the lens in front of any surface the
		-- probe rays missed (thin geometry, lens lift, shoulder slide).
		SafetyMargin = 0.5,
		ExclusionRefreshInterval = 0.25, -- seconds between rebuilds of the character exclusion list
		-- (2026-10-18, lobby camera) instances with this CollectionService tag (and their descendants) never stop the
		-- camera or the crosshair ray, like characters: LobbyWalk tags the lobby plate's invisible edge wall (client only)
		PassTag = "CameraPass",
		-- Keep the lens off floors just under it (cameraRig.js:387-391).
		LensFloorProbeAbove = 0.8,
		LensFloorProbeDepth = 1.2,
		LensFloorIgnoreBelowPivot = 2.4, -- only floors lower than pivot - this (not wall tops at head height)
		LensFloorClearance = 0.96,
		LensFloorRiseOmega = 34,
		LensFloorFallOmega = 7,
	},

	-- The FieldOfView setting (Shared/Config/SettingsConfig: default 82, 65..100) is the HORIZONTAL fov
	-- at a 16:9 reference ("Hor+"); Roblox FieldOfView is vertical:
	-- v = 2 * atan(tan(h / 2) / ReferenceAspect) (cameraRig.js:186-189).
	Fov = {
		ReferenceAspect = 16 / 9,
		KickToVertical = 0.8, -- kicks are in INKWAVE kick units; vertical degrees = kick * 0.8
		KickSmoothing = 5, -- positive kicks
		ZoomSmoothing = 8, -- negative kicks (zoom)
		SwimKickStartSpeed = 24, -- submerged: kick = clamp((speed - 24) * 0.275, 0, 7)
		SwimKickPerSpeed = 0.275,
		SwimKickMax = 7,
		FlightKick = 6,
		TakeoffKick = 1.2, -- airborne and rising faster than TakeoffMinVerticalSpeed
		TakeoffMinVerticalSpeed = 8,
		-- Charger zoom for callers (SetFovKick("Charge", -zoom)): zoom = charge * 6, 14 at full charge.
		ChargeZoomPerCharge = 6,
		ChargeZoomFull = 14,
		ChargeZoomFullThreshold = 0.99,
		SpectateKick = -6,
		SpectateKickSmoothing = 3,
		SpectateZoomSmoothing = 6,
		OverviewKick = -12,
		OverviewKickSmoothing = 2,
		MinVertical = 1, -- Roblox FieldOfView limits
		MaxVertical = 120,
	},

	-- Zoom (2026-10-07; WeaponController while a gun is aimed down the sights, Shared/Weapons/Zoom): the weapon's
	-- FOV kick and boom go through SetFovKick / SetBoomModifier like a charge, and look input is scaled by
	-- SetLookScale. GetZoomLookScale(kick) matches the narrower FOV: lerp(1, tan(zoomed / 2) / tan(fov / 2),
	-- LookMatch) of the vertical FOVs, so the crosshair keeps its on-screen speed while zoomed.
	Zoom = {
		LookMatch = 1, -- 1 = fully FOV-matched look, 0 = unchanged
		LookSmoothing = 8, -- damp lambda of the look scale (the zoom FOV eases with Fov.ZoomSmoothing = 8 too)
	},

	-- Visual recoil: pitch-only kick on an exact critically damped spring (cameraRig.js:100-102,403-410).
	Recoil = {
		ImpulseGain = 3151.267873, -- degrees/s of kick velocity per unit of AddRecoil (55 rad/s)
		MaxVelocity = 171.887339, -- degrees/s (3 rad/s)
		Omega = 22,
		MinKick = -0.572958, -- degrees (-0.01 rad)
		MaxKick = 2.005352, -- degrees (+0.035 rad)
	},

	-- Trauma shake (cameraRig.js:104-111,200-212).
	Shake = {
		FullRadius = 16, -- full strength within this distance of the camera ...
		FalloffRange = 88, -- ... fading to nothing over this distance
		InputScale = 0.75,
		FeedRate = 14, -- pending trauma fed in per second
		DecayRate = 2.1, -- per second
		NoiseRate = 13,
		Pitch = 0.802141, -- degrees at full intensity
		Yaw = 0.572958,
		Roll = 0.458366,
		Translation = 0.1, -- studs
		MinIntensity = 0.0005,
		Phase = 37.5, -- fixed noise phase (INKWAVE seeds it randomly; any value works)
	},

	-- Pose blends between modes, easeInOut cubic (cameraRig.js:154-165).
	Blend = {
		ToSpectate = 0.55,
		SpectateToFollow = 0.7,
		ScriptedToFollow = 0.6,
		ToOverview = 1.2,
		OtherToFollow = 0.45,
	},

	-- Death cam (wave H, Chat 40; replaces INKWAVE cameraRig.js:413-436): a short look at the splat spot (the
	-- cut-in), an eased swing behind the KILLER, then a smooth third-person follow behind and above them looking
	-- where they look, with the gameplay camera's collision probe. No killer (or a lost one): a slow orbit of
	-- the given spot. Spots are root positions (the splat point, a killer's last position).
	Spectate = {
		HoldTime = 0.7, -- seconds on the splat spot ...
		HoldLookRate = 7,
		SwingTime = 0.65, -- ... then an eased swing to the killer (or to the orbit), longer for far ones:
		SwingPerStud = 0.004, -- + this per stud between the camera and the killer ...
		SwingMax = 1.2, -- ... up to this
		LostSwingTime = 0.9, -- the killer was lost: eased swing from the follow pose to the orbit
		LookHeight = 2, -- the look point above a spot
		FollowBoom = 18, -- pivot -> lens (the probe shortens it near walls, as in the gameplay camera)
		-- pivot above the killer's feet: their chest sits mid-screen, clear of the death card at the bottom.
		-- (2026-10-21, DeathScreenFinal D12) 1.6 (was 2.6): the centred card's top is at 61 % of the screen height, so the
		-- killer's feet sit at about 60 %, above it (reference/deathscreen_final/PLAN.md §9, code_map/MAP.md D)
		FollowPivotHeight = 1.6,
		FollowPitch = -15, -- degrees: from above, looking down their aim
		FollowYawRate = 3.2, -- damp rate toward the killer's facing (smooth turns)
		FollowPlanarRate = 20, -- damp rate of the pivot's horizontal position (replication jitter)
		FollowHeightRate = 9, -- damp rate of the pivot height (jumps, swims, climbs)
		FollowSnapDistance = 40, -- a jump farther than this (super jump, respawn) snaps the pivot
		OrbitRadius = 20,
		Height = 10, -- orbit lens above the look point
		OrbitRate = 9, -- degrees/s: a slow orbit
		PositionRate = 3, -- orbit lens smoothing
		WatchLookRate = 4.5, -- orbit look smoothing
		OcclusionPullIn = 0.12, -- occluded: move the hit point this share toward the look point
		MinPlanarOffset = 0.4,
	},

	-- End-of-match crane (cameraRig.js:462-473; INKWAVE_Systems.md §3 "judge").
	Overview = {
		Offset = Vector3.new(0, 248, -72), -- from the map centre
		LookOffset = Vector3.new(0, 0, 12),
		Omega = 1.9,
	},

	-- Super-jump flight choreography (cameraRig.js:351-360).
	Flight = {
		YawRate = 3.5, -- dampAngle toward the landing direction ...
		MinTurnDistance = 4, -- ... when the landing is at least this far away horizontally
		PitchRate = 4,
		PitchStart = -17.188734, -- degrees (-0.3 rad) ...
		PitchEnd = -42.971835, -- ... to (-0.75 rad) as progress goes 0.35 -> 0.85
		PitchRampStart = 0.35,
		PitchRampLength = 0.5,
		LandSettleTime = 0.45,
		LandPitchThreshold = -11.459156, -- degrees (-0.2 rad): steeper views settle ...
		LandPitch = -9.167325, -- ... toward this (-0.16 rad)
		LandPitchRate = 7,
	},

	-- Aim ray, crosshair point and bullet magnetism (player.js:148-191).
	Aim = {
		RayLength = 280,
		StartHeight = 5.2, -- the ray starts level with feet + this, so nothing between camera and player blocks it
		OnTargetReach = 136,
		OnTargetMargin = 0.8, -- crosshair counts as on a body within hurtbox radius + this
		MagnetFeetMargin = 0.8,
		MagnetHeadMargin = 0.48,
	},

	-- Aim assist (player.js:117-146). Friction slows look near a target; tracking carries a share of
	-- the target's angular motion while the player engages. No snapping.
	-- (2026-10-11, user request: "Aim Assist to be actually working ... helps u aim while u aimed and u are close to a
	-- enemy ... slowly follow so it aims better but not too op ... only for console and Mobile Players. PC-users cannot
	-- use this") It runs only on a gamepad or touch (never mouse and keyboard, whatever the saved setting), only while
	-- the player is aimed (Aimed), and adds a slow, capped pull toward the target (Magnet*) to the friction and tracking.
	AimAssist = {
		-- Strength per active device (INKWAVE: pad = settings.aimAssist). Touch (INKWAVE has none): 0.8, decided by
		-- Chat 23 (drag aiming on glass is coarser than a stick). (2026-10-11) Mouse and keyboard: none, ever
		-- (AimSolver.deviceStrength; the old KeyboardMouseStrength = 0 key is gone).
		GamepadStrength = 1,
		TouchStrength = 0.8,
		-- (2026-10-11) "Aimed" per device (AimSolver.isAimed): Zoom = aiming down the sights (pad L3 / touch ZOOM
		-- toggled on), Fire = the fire trigger / touch FIRE held, Steer = the look input moving (right stick).
		Aimed = {
			Gamepad = { Zoom = true, Fire = true, Steer = true },
			Touch = { Zoom = true, Fire = true, Steer = false }, -- a plain look drag stays free (FIRE is hold-and-drag)
		},
		SteerMinSpeed = 3, -- degrees/s of look input that count as steering (the pad stick's low-pass tail does not)
		SteerGrace = 0.25, -- seconds the steering lasts after the input stops
		-- (2026-10-11) Magnetism (AimSolver.magnetism): the aim eases toward the target's aim point
		MagnetRate = 3, -- 1/s at full strength x closeness (a still enemy near the crosshair is reached in ~1 s)
		MagnetMaxSpeed = 10, -- degrees/s at most (x strength): a moving enemy still needs the player's own aim
		MagnetPitchScale = 0.5, -- share of the vertical error pulled (mostly sideways help)
		MagnetDeadZone = 0.4, -- studs round the body axis left alone: no lock onto the centre
		MagnetRampTime = 0.2, -- seconds on a new target before the pull is full
		MagnetAgainst = 0, -- share of the pull kept while the player steers away from the target (they always win)
		MagnetReferenceDistance = 30, -- studs, for a pick without a distance
		DefaultWeaponRange = 48, -- studs (12 m) until WeaponController sets SetAimAssistRange
		MaxRange = 128, -- min(MaxRange, weaponRange * RangeScale + RangeExtra)
		RangeScale = 1.15,
		RangeExtra = 8,
		CameraRangeExtra = 16, -- candidates farther than maxRange + this from the camera are skipped
		MinDistance = 2,
		KidAimHeight = 3.8, -- aim point above the feet
		SquidAimHeight = 1.2,
		ConeWidth = 4, -- cone = clamp(atan2(ConeWidth, distance), ConeMin, ConeMax): about one body width
		ConeMin = 2.5, -- degrees
		ConeMax = 10,
		ScorePerStud = 0.0025, -- score = angle / cone + distance * ScorePerStud
		ClosenessScale = 1.3,
		FrictionMin = 0.58, -- look speed x lerp(1, FrictionMin, closeness * strength)
		TrackingShare = 0.42, -- (2026-10-11) while aimed (it was: while looking, moving or firing; EngageMoveThreshold is gone)
		TrackingPitchScale = 0.7,
	},

	-- (2026-10-10, user request) The CameraView setting's first person (CameraController/FirstPerson): the lens
	-- at the kid's eyes; squid form, swimming, super-jump flights and these boom modifiers keep the third person.
	FirstPerson = {
		EyeHeight = 3.45, -- above the feet: the avatar kid's eyes (head centre measured at 3.33 in a playtest)
		EyeForward = 0.35, -- in front of the head centre (along the flat aim)
		Clearance = 0.6, -- the eye stays this far short of anything between the body and it (low ceilings)
		Omega = 40, -- horizontal eye springs (rad/s; critically damped, full velocity feed-forward)
		VerticalOmega = 26, -- vertical eye spring: steps, hops and landings ease
		FeedForward = 1, -- share of the spring lag cancelled by velocity feed-forward
		SnapDistance = 12, -- farther than this from the body (teleports, respawns): snap
		BlendRate = 9, -- 1/s, damp lambda of the 0..1 third -> first blend (~0.35 s)
		SnapBlend = 0.002, -- the blend snaps to 0 / 1 this close to it
		HideAt = 0.6, -- the local puppet is hidden while the blend is at least this
		-- (2026-11-03, user request: "when a player is in Squid mode, it stays in 1st person") squid form, swimming and wall
		-- swimming keep the first person: the eye drops to the squid's, no head bob, the own squid / mound / swim ghost are
		-- hidden from its camera and no gun or arms show (CharacterVisualController). false = squid form eases back to
		-- third person (the 2026-10-10 rule). Super Jump flights, emotes and the lobby stay third person.
		SquidFirstPerson = true,
		SquidEyeHeight = 1.7, -- above the feet: a dry squid's eyes (SquidRig.VisualHeight 2.48, Body.SquidHeight 2.2)
		SubmergedEyeHeight = 1.0, -- swimming / wall swimming: low, just over the ink
		-- (2026-10-11, user request: "The setting 1st Person or 3rd Person should only be visible while in Studio but Not
		-- inside the game") true: outside Studio the camera stays third person whatever CameraView says (the saved value
		-- is kept, FirstPerson.allowedView), and SETTINGS hides the Camera view row (SettingsLayout StudioOnly).
		-- (2026-11-03, user request, FPS template port: "Users will be able to switch from 3rd person to 1st person
		-- shooting") false: first person is open in live games (the P key, SETTINGS > CONTROLS > CAMERA VIEW). This
		-- reverses the 2026-10-11 pick; true again = the Studio-only rollback.
		StudioOnly = false,
		-- CameraController boom modifiers that force the third person. (2026-10-10, gun inspect, user: "make it so that
		-- the inspect can be done in 1st person as well") None now: "Inspect" was here; the inspect plays in first
		-- person on the view gun (ViewGun Inspect, InspectMotion Pose.View)
		-- (2026-10-14, GameplayNew emote session) "Emote": EmoteController sets it while the local player emotes, so the
		-- emote plays in third person and the view eases back to first person after it
		-- (2026-10-18, lobby camera) "Lobby": LobbyWalk sets it (0 studs) while the match camera follows the lobby walker,
		-- whose display puppet is not hidden in first person: the lobby is always third person
		ThirdPersonBoomKeys = { "Emote", "Lobby" } :: { string },
		-- (2026-11-06, user bug: "Remove the 3rd person entirely from the gameplay, it'll now only be 1st person";
		-- reference/bugfix_2026-11-06/fp_only/CHANGES.md) true: every match is first person, for every player and device.
		-- The saved CameraView is ignored (FirstPerson.allowedView answers "First"; the saved value is kept for the rollback),
		-- the P key does nothing (ViewToggle), SETTINGS lists neither CAMERA VIEW nor its key (SettingsLayout Unlisted,
		-- FinalLayout.unlistedBind), squid form stays first person whatever SquidFirstPerson says, Super Jump flights stay
		-- first person, entering a match cuts straight to the eyes, and the lobby's TEST range plays first person.
		-- Only ForcedThirdPersonKeys below still ease to third person (an emote, the lobby). Untouched: the lobby's own camera, the death cam
		-- (CameraController Spectate) and the match-end show (Scripted shots). false = the 2026-11-03 choice (P key + CAMERA
		-- VIEW row; flights and ThirdPersonBoomKeys in third person).
		ForceInMatch = true,
		-- While ForceInMatch, the CameraController boom keys that still ease to third person, and "Flight" for Super Jump
		-- flights (add it to fly Super Jumps in third person again). "Lobby": LobbyWalk's "Match" style rollback camera in
		-- the lobby. (2026-11-06, user pick: "3rd person while emoting") "Emote": EmoteController's key while the local
		-- player's emote plays, so the camera eases behind them for the emote and back to first person after it.
		ForcedThirdPersonKeys = { "Emote", "Lobby" } :: { string },
		-- (2026-11-10, user: "add to the settings to allow the player to be able to switch from 1st person to 3rd person";
		-- reference/camera_view_setting/build/CHANGES.md) true: while ForceInMatch, SETTINGS > CONTROLS lists CAMERA VIEW
		-- (the MatchView setting: 1ST PERSON, the default / 3RD PERSON). A player who picks 3RD PERSON plays matches and the
		-- TEST range in third person (FirstPerson.allowedView); 1ST PERSON keeps every ForceInMatch rule above. The P key
		-- stays off. false = the 2026-11-06 rule (first person only, no row).
		MatchViewChoice = true,
		-- (2026-10-10, the user's reference video: a wide, lively FPS view) CameraController/FirstPerson
		-- (2026-11-05, user: first person "a bit slow like the camera ... speed it up a little to match Rivals") 38 -> 30:
		-- the RIVALS reference clip measured ~80 degrees vertical (reference/fp_rework/analysis/REF.md §2); a narrower view
		-- moves more on screen per turn and per stud, so turning and running read faster. 38 (the 2026-10-10 pick from the
		-- user's reference video) = the rollback.
		FovExtra = 30, -- horizontal degrees added to the FieldOfView setting (82 -> 112, ~80 vertical at 16:9) ...
		FovMaxHorizontal = 125, -- ... up to this (a wider setting stays as set)
		-- (2026-11-05, same request) look input x this in first person, eased in with the blend (every device; SENSITIVITY
		-- still multiplies it): the camera turns half again as fast as in third person. 1 = the rollback.
		LookScale = 1.5,
		-- (2026-11-05, RIVALS feel) no roll into turns (it trailed every quick turn: a heavy, slow-feeling camera) and half
		-- the strafe lean; was 3 / 5 (2026-10-10)
		LeanStrafe = 1.5, -- degrees of roll into a strafe at BobSpeed
		LeanTurn = 0, -- degrees of roll into a turn at LeanTurnRate ...
		LeanTurnRate = 5, -- ... rad/s of yaw
		LeanMax = 8, -- degrees, both together
		LeanRate = 7, -- 1/s, damp lambda of the roll
		BobSpeed = 24, -- full head bob (and strafe lean) at this horizontal speed (the kid's top speed)
		BobFrequency = 0.125, -- steps per stud walked (8-stud strides: 3 steps/s at full speed)
		BobHeight = 0.08, -- studs the eye dips at each step
		BobSide = 0.04, -- studs side to side
		BobRoll = 0.5, -- degrees of roll with the sway
		BobRate = 7, -- 1/s, the bob fades in / out
		-- (2026-10-10, user request) the held gun in first person (CharacterVisualController/ViewGun): the local
		-- puppet's own gun model, its Grip placed in camera space (studs; X right, Y up, -Z forward)
		Gun = {
			Offset = Vector3.new(1.05, -1.15, -1.75), -- bottom right, close and big (the reference video's guns)
			ZoomOffset = Vector3.new(0, -1.25, -2.9), -- aiming down sights: centred, its top just under the crosshair
			HipAngles = Vector3.new(2, 6, 7), -- degrees: muzzle up, turned toward the crosshair, canted in (the reference's guns); 0 while aiming
			ZoomRate = 14, -- 1/s, damp lambda
			SwayRate = 16, -- 1/s: the gun's rotation follows the view this fast ...
			SwayMax = 6, -- ... and is never more than this many degrees behind
			-- (2026-10-11, walk anim polish; reference/walk_anim) the walk / run feel (ViewGun's header). The stride bob runs
			-- on the head bob's clock (FirstPerson.BobFrequency), so the gun's steps fall on the eye's.
			BobSpeed = 24, -- full stride bob (and run carry) at this horizontal speed: the kid's top speed
			BobAmount = Vector2.new(0.075, 0.05), -- studs: side to side, and the depth of the U
			BobAngles = Vector3.new(1.5, 1.5, 2.5), -- degrees with the swing: muzzle dip, yaw, roll
			BobLag = 30, -- degrees of the stride the gun trails the eye's head bob (weight)
			BobZoom = 0.15, -- share of the bob kept while aiming down sights
			BobRate = 8, -- 1/s, the bob fades in / out
			-- at a run the gun tucks lower, in and canted; shooting / holding aim / ADS bring it back up (RateOut)
			Run = {
				From = 0.55, -- share of BobSpeed where it starts (full at BobSpeed)
				RateIn = 5, -- 1/s
				RateOut = 12, -- 1/s
				Offset = Vector3.new(0.05, -0.06, 0.03), -- studs (camera space)
				Angles = Vector3.new(-5, 4, 5), -- degrees: muzzle down, turned in, canted in
			},
			-- the gun trails the body's velocity on an under-damped spring
			Inertia = {
				Omega = 11, -- rad/s
				Zeta = 0.5, -- a small swing past on a stop
				Scale = Vector3.new(0.0035, 0.0028, 0.0025), -- studs of lag per stud/s (strafe, rise, forward)
				Max = Vector3.new(0.1, 0.13, 0.08), -- studs
				StrafeRoll = 4, -- degrees rolled into a full-speed strafe
				RisePitch = 0.1, -- degrees of muzzle dip per stud/s of rise (up while falling) ...
				MaxPitch = 5, -- ... at most
				LandFrom = 20, -- landings faster than this (studs/s) kick the gun down ...
				Land = 0.025, -- ... by this many studs/s per stud/s over it ...
				LandMax = 1.2, -- ... at most
				LandPitch = 0.35, -- rad/s of muzzle dip per stud/s of that kick
				Zoom = 0.35, -- share kept while aiming down sights
			},
			LookShift = 0.45, -- studs per radian the gun slides toward the side it trails a turn on
			Breath = {
				Hz = 0.22, -- standing still: a slow figure eight ...
				Amount = Vector2.new(0.008, 0.006), -- ... this wide / tall (studs) ...
				Roll = 0.4, -- ... rolling this many degrees
			},
			ReloadDrop = 0.5, -- studs lower while reloading ...
			ReloadTilt = 30, -- ... muzzle up this many degrees ...
			ReloadRoll = 12, -- ... rolled this many
			ReloadRate = 9, -- 1/s
			WallGap = 0.25, -- the barrel stops this far short of a wall in front of the eye ...
			PullMax = 1.4, -- ... pulled back at most this far
			PullRate = 20, -- 1/s
		},
		-- (2026-11-03, user request: the FPS System template's first person in InkShot; CharacterVisualController
		-- FpsViewModel; reference/fps_template/CHANGES.md) The template's arms + gun rigs (ReplicatedStorage.FPSViewModels)
		-- carry the held gun in first person with the template's Idle / Equip / Shoot / Reload animations. FpsViewModel's
		-- attributes (Enabled, GunLook, Sounds, ShotSounds, CameraRecoil) override these switches live.
		ViewModel = {
			Enabled = true, -- false: ViewGun (the 2026-10-10 hands-free view gun) for every gun
			Folder = "FPSViewModels", -- the ReplicatedStorage child holding the rigs
			-- the rig each held model uses (none: ViewGun, e.g. the grenade); "Blaster" = the template's pistol rig,
			-- "AutoBlaster" = its rifle rig
			Rigs = {
				InkPistol = "Blaster",
				InkAK = "AutoBlaster",
				InkBurstRifle = "AutoBlaster",
				InkShotgun = "AutoBlaster",
				InkSniper = "AutoBlaster",
				InkRPG = "AutoBlaster",
			} :: { [string]: string },
			-- the held gun's Grip in the rig's gun Body frame (studs): in the template's right hand, its barrel near the
			-- template blaster's line
			Grip = {
				Blaster = CFrame.new(0, -0.35, 0.6),
				AutoBlaster = CFrame.new(0, -0.35, 0.85),
			} :: { [string]: CFrame },
			GripByWeapon = {} :: { [string]: CFrame }, -- per-gun overrides of Grip
			-- (2026-11-05, user: "turn the gun to face the same position as the middle of the curser ... totally aligned
			-- with the curser when its scoped & when not scoped") the held gun turned on its Grip so its barrel runs along
			-- the view (the arsenal meshes sit ShotVfxConfig.MuzzleShot.GunYaw = 16 degrees yawed: their barrels pointed
			-- that far left of the crosshair) and the sights centre the barrel line; false = the 2026-11-03 hold
			AimAtCrosshair = true,
			Offset = Vector3.new(0.9, -1.3, -1.3), -- the template's VIEW_MODEL_OFFSET: the rig's Root in camera space
			ReferenceFov = 70, -- the template's camera FOV (RECOIL_DEFAULT_FOV, vertical degrees) its rigs are framed for
			FovMatch = true, -- move the rig toward the eye at wider FOVs so it fills the screen as in the template
			FovScaleMin = 0.4,
			FovScaleMax = 1.6,
			ZoomGrip = Vector3.new(0, -1.05, -2.35), -- aiming down sights: the held gun's Grip in camera space
			ZoomRate = 14, -- 1/s, damp lambda
			BobSpeed = 0.4, -- the template's VIEW_MODEL_BOBBING_SPEED (radians of stride per stud walked)
			BobAmount = 0.05, -- VIEW_MODEL_BOBBING_AMOUNT (studs)
			BobTransition = 10, -- VIEW_MODEL_BOBBING_TRANSITION_SPEED (1/s)
			BobZoomCut = 0.85, -- share of the bob taken away while aiming down sights
			ReloadFade = 0.1, -- VIEW_MODEL_RELOAD_FADE_TIME (s)
			ReloadMin = 0.2, -- the Reload animation is stretched to the reload's length, clamped to these (s)
			ReloadMax = 6,
			GunLook = "Weapon", -- "Weapon": the held InkShot gun (its skin) in the hands; "Template": the template's blasters
			Sounds = true, -- the animations' "Sound" markers: Equip, MagOut, MagIn, Charger (AudioConfig Fps* cues)
			ShotSounds = false, -- the "RandomSound" Shoot marker: the template's laser shots (InkShot's own shot sounds play anyway)
			ShotVariants = 3, -- Shoot1 .. Shoot3
			CameraRecoil = false, -- the template's CameraRecoiler: the aim climbs per shot, in first person only
			RecoilStop = 10, -- RECOIL_STOP_SPEED (1/s)
			RecoilFovPunch = 1.25, -- the template's 1 degree FOV punch per shot, in CameraController FOV-kick units (x 0.8)
			RecoilFovReturn = 20, -- RECOIL_ZOOM_RETURN_SPEED (1/s)
			WarmDelay = 3, -- s after the client starts: both rigs are built so their animations load before the first draw
			-- (2026-11-10, weapon inspect build; reference/weapon_inspect/PLAN.md) the Showcase inspect's ARM SOLVER: each
			-- arm block's front end follows its hand point on the gun and the block points back at a shoulder below the
			-- screen (InspectConfig.Showcase), instead of the whole rig turning as one piece. false = the rigid turn. Live
			-- switch: FpsViewModel's attribute ArmSolver.
			ArmSolver = true,
			-- (2026-11-10, decision D12) the arms' look: "Glove" = the avatar's skin tone, a dark glove block round each
			-- front end and a team-ink cuff behind it; "Grey" = the template's grey blocks. Live: the attribute ArmLook.
			ArmLook = "Glove",
			Glove = {
				Size = Vector3.new(0.69, 0.69, 0.72), -- studs: the glove block (the arm is 0.6 x 0.6)
				Offset = 0.3, -- its centre, studs back from the arm's front end
				Color = Color3.fromRGB(48, 52, 63),
				CuffSize = Vector3.new(0.72, 0.72, 0.14),
				CuffOffset = 0.74,
				Skin = Color3.fromRGB(216, 164, 122), -- when the avatar's own arm colour is not known
			},
		},
	},
})
