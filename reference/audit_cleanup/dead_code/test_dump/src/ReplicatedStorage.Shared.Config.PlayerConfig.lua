--!strict
--[[
	PlayerConfig — every tunable player value. Units: studs, seconds, degrees (unless noted).

	Starting values are INKWAVE @ 53b9aa3 converted at 4 studs per metre (see
	Documentation/Reference/INKWAVE_Movement.md for the source line of every number). They are
	starting points for tuning, not sacred.

	Section owners (edit only your section; ask the integrator for others):
	  Health, Respawn ........ Chat 08      Movement, Body, Facing .. Chat 03
	  Ink, EnemyInk, WallSwim, Squid ..... Chat 06      SuperJump ........ Chat 13
	  Special ................ Chat 11      Hurtbox, SeaDeath ....... Chat 08
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

local config = {
	-- Wave H (Chat 32, WAVE_H.md §4.4): every combatant has 200 HP in every mode; regeneration and
	-- enemy-ink damage scale with it (INKWAVE's 100 HP values x2).
	Health = {
		Max = 200,
		RegenDelay = 1.3, -- seconds since the last damage
		RegenRate = 44, -- HP/s
		RegenRateSubmerged = 120, -- HP/s while swimming in own ink on the ground (Submerged + Grounded; wall swimming heals at RegenRate, as in INKWAVE)
		AssistWindow = 4, -- seconds: hostile damage this recent earns an assist when someone else splats the victim
		ReplicationInterval = 0.1, -- seconds between HP attribute writes for continuous changes (regen, enemy ink)
	},

	Ink = {
		Max = 100,
		RefillSubmerged = 42, -- /s while swimming or wall swimming
		RefillKid = 9, -- /s in kid form once RefillKidDelay has passed since the last ink use
		RefillKidDelay = 0.9,
		RefillSquidExposed = 4.5, -- /s as a squid that is not submerged (dry, enemy ink, air); no delay
		LowInkThreshold = 18, -- HUD low-ink warning
		SwimHintThreshold = 25, -- "hold squid to refill" hint in kid form
	},

	EnemyInk = {
		DamagePerSecond = 40, -- wave H: x2 for 200 HP
		DamageCapPerExposure = 80, -- total ink damage before stepping off resets the budget (x2)
		ExposureDecayPerSecond = 60, -- the budget recovers at this rate while off enemy ink (x2)
		MinHealth = 1, -- enemy ink alone can never splat
		SpeedCap = 7.6, -- kid and squid
		Accel = 120,
		Brake = 120,
		ReverseBrakeMultiplier = 0.5,
		JumpMultiplier = 0.72,
		RegenBlockTime = 0.4, -- time-since-damage is held at most this while on enemy ink
	},

	Body = {
		Radius = 1.52,
		KidHeight = 5.8,
		SquidHeight = 2.2,
		KidBodyLift = 1.4, -- body capsule bottom above the feet (= step height)
		SquidBodyLift = 0.64,
		FootProbeRadius = 0.96, -- 9-ray ground probe ring radius
		KidStepUp = 1.4,
		SquidStepUp = 0.96,
		StepDown = 1.8,
		KidLedgeAssist = 1.4,
		SquidLedgeAssist = 0.96,
		WalkableNormalY = 0.68, -- about 47 degrees
		ClearStepThreshold = 0.48,
		GroundFollowMinNormalY = 0.35,
		PushSeparation = 2.58, -- soft combatant-vs-combatant separation
		PushVerticalWindow = 4.8,
		-- Physical collider (Chat 03, ARCHITECTURE §9): the HumanoidRootPart becomes a Ball of diameter
		-- 2 * Radius whose bottom sits KidBodyLift above the feet, so the root centre is
		-- KidBodyLift + Radius above the feet. Steps up to the step height pass under it; the round
		-- bottom fits every walkable slope and slides off ledge edges like INKWAVE's capsule.
		ColliderDensity = 1,
		ColliderFriction = 0, -- walls never grab the collider
		ColliderElasticity = 0,
		-- Form colliders (Chat 06B, INKWAVE §4.1: the collider changes with the form in the same frame).
		-- Kid: the capsule from KidBodyLift to KidHeight (root ball + waist cylinder + top ball). Squid:
		-- the capsule from SquidBodyLift to SquidHeight; it is shorter than 2 * Radius, so its radius is
		-- clamped to half its height (a ball of radius (SquidHeight - SquidBodyLift) / 2 = 0.78).
		-- Squid -> kid needs room: the kid capsule is fitted with a horizontal push-out of at most
		-- FormFitMaxPush (INKWAVE's grounded push-out, 0.45 m per contact), keeping FormFitSkin from
		-- walls; with a ceiling in the way (a low gap, a grate overhead) the character stays a squid
		-- and retries every FormFitRetryInterval.
		FormFitSkin = 0.05,
		FormFitMaxPush = 1.8,
		FormFitRetryInterval = 0.05,
		-- While grounded the driver holds the vertical velocity with a constraint this strong (studs/s^2
		-- times the assembly mass): edges above the step height push back like walls instead of
		-- sliding the round collider up and over them (INKWAVE: grounded push-outs are horizontal).
		GroundHoldMaxAcceleration = 20000,
		-- Rails (INKWAVE actor.js:498-529): kid feet snap to a rail top the footprint circle overlaps and
		-- are eased back onto its centre line at this speed unless the input pushes off.
		RailEaseSpeed = 4.4,
	},

	Movement = {
		-- Ground profiles: S-curve acceleration, eased braking, heading slew (TurnRate in degrees/s).
		Run = {
			-- (2026-11-05, user: "the movement feels slow, speed it up a little to match Rivals") +10%: 24 -> 26.4 studs/s,
			-- and the acceleration with it (280 -> 308: the same time to top speed). Everything derived from TopSpeed follows
			-- (anti-cheat caps, the slide burst, the air target, the gait, bots); firing / zoom move speeds are their own
			-- numbers (unchanged), squid swim stays 47.2. Same in first and third person. 24 / 280 = the rollback.
			TopSpeed = 26.4,
			Accel = 308,
			AccelIn = 0.5,
			InKnee = 6.4,
			OutKnee = 0.28, -- fraction of top speed
			Brake = 232,
			BrakeMin = 0.4,
			BrakeKnee = 8.8,
			TurnRate = 859.4,
		},
		DrySquid = {
			TopSpeed = 11.6,
			Accel = 136,
			AccelIn = 0.6,
			InKnee = 4,
			OutKnee = 0.3,
			Brake = 104,
			BrakeMin = 0.5,
			BrakeKnee = 8,
			TurnRate = 744.8,
		},
		Swim = {
			TopSpeed = 47.2,
			Accel = 256,
			AccelIn = 0.75,
			InKnee = 12,
			OutKnee = 0.22,
			Brake = 168,
			BrakeMin = 0.5,
			BrakeKnee = 16,
			TurnRate = 630.3,
		},
		MinAccelFactor = 0.22, -- ease-out floor for every profile
		SlowTurnBoost = 1.5, -- heading slew multiplier at standstill is (1 + SlowTurnBoost)
		ReverseBrake = 312, -- plant-and-reverse vector brake
		ReverseAngle = 126.05, -- degrees between velocity and input that trigger plant-and-reverse
		ReverseMinSpeed = 2,
		Air = {
			KidAccel = 80,
			KidDecel = 16,
			KidMinTargetSpeed = 18.4,
			SquidAccel = 56,
			SquidDecel = 12,
			SquidMinTargetSpeed = 11.6, -- squids keep max(this, current speed) in the air
		},
		Gravity = 100,
		FallGravityMultiplier = 1.2,
		ApexGravityMultiplier = 0.82,
		ApexBand = 6.4, -- |vy| below this counts as the apex
		TerminalVelocity = 160,
		JumpVelocity = 33.6,
		SwimJumpVelocity = 37.6,
		JumpBuffer = 0.13,
		CoyoteTime = 0.12,
		FireBuffer = 0.16,
		EmergeDelay = 0.07, -- squid -> kid before the first shot may leave (buffered, never lost)
		HardLanding = {
			SpeedThreshold = 46, -- landing speed (studs/s) that starts a hard landing
			WeightBase = 0.5,
			WeightRange = 24, -- weight = clamp((speed - threshold)/range + base, 0, 1)
			SlowFactor = 0.28, -- kid top speed x (1 - SlowFactor * weight)
			RecoveryPerWeight = 0.16, -- seconds to recover per unit of weight
			IgnoreRespawnDrop = true, -- design fix: INKWAVE hard-landed every respawn
			IgnoreSuperJumpLanding = true,
		},
		LandFxSpeed = 12,
		NoInputThreshold = 0.01, -- |move| below this brakes instead of steering
		LandingMaxRiseSpeed = 2, -- the landing probe runs while vertical speed <= this (0.5 m/s)
		LandingTolerance = 0.08, -- landing probe reach below the feet and touchdown band (2 cm)
		RollPeakFactor = 1.5, -- dodge roll speed = RollPeakFactor * distance / time * (1 - u^2): integrates to distance

		-- Visual step smoothing (INKWAVE smoothY). Applied to visuals/camera only, never to the collider.
		Visual = {
			SmoothOmega = 24, -- critically damped spring, rad/s
			SmoothClamp = 2.8,
			GroundedSnapThreshold = 0.24, -- grounded snaps larger than this are smoothed (curbs, steps)
			LandingPopThreshold = 0.14, -- landing pop-ups larger than this are smoothed
		},

		-- Client prediction of locomotion states (MovementController).
		Prediction = {
			ResyncInterval = 0.25, -- re-send the predicted state while the server still disagrees
			CorrectionBackoff = 0.3, -- after a correction, wait this long before requesting that state again
		},

		-- Roblox assembly driver (Shared/Movement/CharacterDriver).
		Driver = {
			ContactEpsilon = 0.05, -- studs/s between written and simulated velocity that counts as a contact
			ResyncDistance = 1.5, -- studs between body and motor beyond which the motor adopts the body
			HeadOnCutoff = 0.26, -- a wall contact keeping less than this share of the speed (within ~15
			-- degrees of head-on) stops the character instead of sliding it along the wall
		},

		-- Server sanity checks on client-owned movement (MovementValidationService). Reports only.
		Validation = {
			HistorySeconds = 2.5, -- position samples kept per combatant (2026-10-12: was 1.5; must cover SustainWindow)
			SpeedWindow = 0.5, -- average speed is measured over this window
			SpeedTolerance = 1.3, -- allowed = cap * tolerance + slack
			SpeedSlack = 6, -- studs/s
			SpeedStrikes = 2, -- consecutive over-envelope windows before a report
			RecentStateWindow = 1.5, -- momentum from faster states stays allowed this long
			MaxRiseSpeed = 48, -- studs/s upward (swim jump 37.6, ledge pop, slopes)
			TeleportSlack = 16, -- studs added to the per-tick displacement allowance
			TeleportHighFactor = 3, -- displacement beyond this many allowances is a High report
			-- (2026-10-12, live fix: lag stalls; reference/live_fix_movement) seconds of motion a root that froze while
			-- moving (a replication stall) may catch up with at once (was 1: a 1.6 s stall while swimming was pulled
			-- back and dropped a carried flag); longer stalls do not grow the allowance further
			MaxStall = 3,
			TrustedStall = 1, -- the allowance of a root that stood still; a catch-up past it is distrusted (no flag touches)
			StallMoveSpeed = 4, -- studs/s (horizontal): a root that froze slower than this stood still (TrustedStall)
			DropRepeatWindow = 10, -- seconds: a 2nd Medium speed / rise report within it drops a carried flag
			-- (2026-10-12, sustained over-speed) the average horizontal speed over SustainWindow above the window's
			-- fastest envelope (at least the run speed) x SustainTolerance is pulled back (Movement.Speed no longer
			-- promotes to evidence, so a steady speed hack was only logged)
			SustainWindow = 2,
			SustainTolerance = 1.3,
			RollMaxSpeed = 64, -- dodge roll peak (dualies 56)
			HoverTime = 1.5, -- airborne this long without falling HoverMaxDrop is flight
			HoverMinHeight = 3, -- studs above the ground before hover time counts
			HoverMaxDrop = 1,
			GroundedTolerance = 1.2, -- ground within this below the feet counts as grounded
			GroundedStateLeniency = 6, -- grounded-state requests are accepted within this height (latency)
			RecentGroundedWindow = 0.5, -- ...or when grounded this recently
			ProbeLength = 64, -- height-above-ground probe
			SpawnGrace = 1.5, -- seconds without checks after a (re)spawn or server teleport
			-- Chat 06 (latency fix): a falling character that the server sees this close (in time) to
			-- touchdown may already claim a grounded state; the replicated position lags the landing.
			GroundContactTime = 0.35,
			-- Chat 06: the spawn grace lasts until the server first sees the character grounded (+ tail),
			-- at most this long: on a join the replicated character can hang at the spawn height for
			-- seconds while the client loads, although the client already landed.
			SpawnGraceMax = 8,
			SpawnGraceTail = 0.3,
		},
	},

	Facing = { -- body yaw springs (rates in degrees/s, accelerations in degrees/s^2)
		KidOmega = 20,
		KidMaxRate = 716.2,
		KidMaxAccel = 9740,
		SquidOmega = 26,
		SquidMaxRate = 974,
		SwimMaxRate = 802.1,
		SquidMaxAccel = 14897,
		AimOmega = 36,
		AimMaxRate = 1375,
		AimMaxAccel = 21772,
		ClimbOmega = 26,
		ClimbMaxRate = 1031,
		FireFacingAfterShot = 0.5,
		FireFacingWhileCharging = 0.4,
		FireFacingWhileAimingSub = 0.3,
		MinMoveInput = 0.2, -- face the move input above this magnitude...
		MinSpeed = 2.4, -- ...else the velocity heading above this speed (0.6 m/s), else keep turning out
		FeedForwardMaxStep = 6.88, -- target moves larger than this per step disable rate feed-forward
	},

	Squid = {
		ToggleDefault = false, -- hold to stay squid (INKWAVE); toggle is an accessibility option
		-- Gameplay form switches are instant; only the visual gesture is animated.
		VisualTransformTime = 0.12,
		-- "Most recent press wins" (INKWAVE actor.js:252-255): fire beats squid while it is held or was
		-- pressed within Movement.FireBuffer, if it was pressed after squid. Emerge delay: Movement.EmergeDelay.
		DiveFxFormGrace = 0.2, -- Dived is not signalled this soon after a form change (the transform covers it)
		WakeInterval = 0.1, -- MovementController.SwimWake period while swimming or wall swimming
		WakeMinSpeed = 4, -- studs/s; slower swimmers leave no wake

		-- Server validation of squid states (MovementValidationService). Latency tolerant, never trusting.
		Validation = {
			InkRecentWindow = 0.4, -- friendly ink the server saw under the character this recently still counts
			-- Look-ahead (the replicated position trails the client): continuous checks search ahead along
			-- the observed motion for InkLookahead seconds at the observed speed; request checks search as
			-- far as the fastest locomotion could have gone (along the motion, or the facing when still).
			InkLookahead = 0.3,
			InkLookaheadSamples = 6,
			LookaheadMinSpeed = 1, -- studs/s of observed horizontal motion that gives a direction
			InkProbeDepth = 6, -- inked ground this far below the feet counts (deeper: if the fall reaches it in GroundContactTime)
			WallReach = 1.5, -- studs added to the wall probe on the server (the replicated position lags)
			WallProbeDirections = 8, -- compass directions probed for a wall (plus the body facing)
			StateTimeout = 0.75, -- a squid/ink state the server cannot support for this long is demoted
		},
	},

	WallSwim = {
		ClimbSpeed = 30,
		ClimbAccel = 184,
		ClimbBrakeMultiplier = 1.6,
		SideSpeed = 20.8,
		HugSpeed = 4.8,
		AttachDot = 0.5, -- input must be within 60 degrees of "into the wall"
		DetachDot = -0.45, -- pushing away beyond ~117 degrees hops off
		MinMoveInput = 0.2,
		WallMaxNormalY = 0.5, -- steeper than 60 degrees counts as a wall
		ProbeHeight = 1.2,
		ProbeLength = 2.92,
		-- Roblox adaptation: instead of INKWAVE's physical press into the wall, the climber closes the
		-- gap to the wall at HugSpeed and stops this far from it (collider radius + WallGap), so the
		-- solver never has to push the collider back out of the wall.
		WallGap = 0.06,
		InkLineProbeHeight = 3.4,
		InkLineProbeLength = 3.32,
		LedgePop = {
			Clearance = 1.68,
			ForwardCarry = 10,
			ProbeForward = 2.8,
			ProbeStartHeight = 5.6,
			ProbeLength = 8,
			MinRise = 1,
			MaxCarriedClimbSpeed = 26,
			Gravity = 82, -- gravity used to size the pop velocity
		},
		HopOffOutSpeed = 12.8,
		HopOffUpSpeed = 12.8,
		InkRanOutMaxUpSpeed = 6,
		InkRanOutPushSpeed = 4.8,
		ReattachLockoutInkRanOut = 0.2,
		ReattachLockoutHopOff = 0.3,
		ReattachLockoutLedgePop = 0.3,
	},

	Respawn = {
		Time = 5.5, -- default delay from elimination to respawn (modes override it through RespawnService:SetDelay)
		SpawnProtection = 1.6, -- SpawnProtected seconds after every spawn (a match uses its RespawnRules.SpawnProtection)
		DropHeight = 18, -- studs above the pad top (a match uses its SpawnRules.DropHeight)
		RingRadius = 4.4, -- spawn ring around the pad centre
		RingSlots = 4, -- ring positions; a combatant's slot is its index among its team's members (by Id)
		RingAngleOffset = 34.3775, -- degrees (INKWAVE 0.6 rad); slot k sits at k/RingSlots turns + this,
		-- measured in the pad's frame from its LookVector toward its RightVector
		InitialFallSpeed = 16,
		VictimBurstRadius = 6.8, -- the splatted player bursts into the attacker's ink
		RetryDelay = 1, -- seconds before a failed spawn is retried
		CharacterTimeout = 10, -- seconds to wait for a character SpawnCharacter delivers asynchronously
		BarrierFloorOffset = 4, -- the enemy spawn barrier acts above (pad top - this) (INKWAVE pad.y - 1 m)
		-- (2026-11-07, user request for FFA on Testing Map: "multiple different spawn points in and around the map, so it'll
		-- be random everytime & when they join for the first time") SpawnRules.Strategy "Random" (FreeForAllMode): every
		-- spawn (the first deploy and each respawn) picks a random point among the map's free-for-all spawn points, the
		-- BaseParts in <map>.Spawns.<Folder> (untagged, invisible, no collision; their top face is the floor point and
		-- their LookVector the facing). Points with a living enemy within AvoidRadius studs are skipped, and so is the
		-- point the combatant used last (a new spot every time) while another point is free; when every point is taken
		-- the one farthest from the nearest enemy wins. A map without points falls back to its pads, picked the same way.
		RandomSpawn = {
			Folder = "FreeForAll",
			AvoidRadius = 30,
			AvoidRepeat = true,
		},
		-- RESPAWN NOW on the splatted screen (UIController MatchHud SplattedScreen -> RequestRespawnNow ->
		-- MatchService RespawnNowRules). (2026-10-11, user request: "it should auto respawn you when you didn't click
		-- respawn after the timer reached 0 seconds ... after 5 seconds") The respawn delay (the mode's
		-- RespawnRules.Delay, else Time) is the death screen's countdown: when it reaches 0 the button turns ready and
		-- the server allows the request from exactly then (the record's RespawnReadyAt). A PLAYER who does not press it
		-- is respawned automatically AutoGrace seconds later (RespawnAt = RespawnReadyAt + AutoGrace; RespawnService
		-- Adapter.autoGrace); bots, and everyone while Enabled is false, respawn at the ready time. A request with at
		-- most MinRemaining seconds left before the automatic respawn is refused (it happens anyway). (Chat 40's early
		-- window, usable from MinDelay = 2.5 s into the 5 s timer, is gone: the countdown now ends when you may go.)
		RespawnNow = {
			Enabled = true,
			AutoGrace = 5,
			MinRemaining = 0.3,
		},
		-- (Chat 46, user report 2026-10-04: a friend who had just joined fell into the sea right after deploying.)
		-- With StreamingEnabled a human's spawn (deploy, respawn, re-spawn) first gets the spawn area to its client
		-- (RespawnService/ClientArea): a just-joined player waits for its Workspace.PersistentLoaded (the persistent
		-- map sent); a spawn within MapSettle seconds of a new round's map being parented waits for the rest of it
		-- (the engine reports nothing for a map added later; Studio: 0.55 s for TidewaterPlaza); both at most MapWait,
		-- once per player and map; then Player:RequestStreamAroundAsync around the spawn point (StreamTimeout).
		-- (2026-10-12, live fix: slow devices; reference/live_fix_mapready) A client that confirms its maps (MapReady,
		-- sent by its PaintController once a new ActiveMap is bound) is held until it confirmed the new map instead of
		-- MapSettle (still at most MapWait); MapAck = false: MapSettle for everyone again (the old timers).
		ClientArea = {
			MapWait = 6,
			MapSettle = 2, -- SPAWN opens ~1 s after a new map (MatchConfig Loading): an immediate deploy waits <= 1 s
			StreamTimeout = 2,
			MapAck = true,
		},
		-- (Chat 46) Safety net: a HUMAN's sea / kill-volume death right after a spawn is a fall through a floor its
		-- client did not have yet, not a splat: no event, no kill feed row, no score, no death; the player is put
		-- back on its spawn (a re-spawn through the normal flow). "Right after" = within Grace seconds of the
		-- completed spawn (or put-back), or within UnlandedGrace while the player has not landed since. At most
		-- MaxPutBacks per life, then the sea splats as usual. Bots (server-simulated) are never guarded. Studio: a fall
		-- through a missing floor reaches the sea ~0.9 s after the spawn; one put-back cycle takes ~0.95 s, so 5 cover
		-- a map that arrives up to ~5 s late.
		FallGuard = {
			Grace = 2,
			UnlandedGrace = 6,
			MaxPutBacks = 5,
		},
	},

	-- INKWAVE 53b9aa3 src/game/actor.js:690-761 (Reference/INKWAVE_Movement.md §11). Positions are FEET points.
	SuperJump = {
		ChargeTime = 0.75, -- squid, frozen in place, VULNERABLE; the target is checked when it ends
		FlightBase = 1.15, -- flight seconds = FlightBase + min(FlightExtraMax, distance * FlightPerStud)
		FlightPerStud = 1 / 320,
		FlightExtraMax = 0.6,
		ApexBase = 44, -- apex studs above the from->to line = ApexBase + ApexPerStud * distance
		ApexPerStud = 0.08,
		ArcExponent = 0.86, -- lift = sin(pi * k^ArcExponent) * apex: quick launch, steeper drop
		InvulnerableAfterFlight = 0.2, -- Invulnerable modifier = flight + this (GAMEPLAY Q5: not SpawnProtected)
		KidFormAtProgress = 0.82,
		TeammateOffset = 4.4, -- land this far short of the teammate, on the jumper's side
		LandingProbeHeight = 2.4, -- the landing probe starts this far above the offset point
		LandingProbeLength = 10,
		LandingMinNormalY = 0.6, -- the probed spot must be walkable
		LandingClearanceLift = 2, -- ... and free of geometry this far above the hit (INKWAVE 0.5 m)
		LandingClearanceRadius = 1.2, -- (INKWAVE 0.3 m)
		LandingVelocity = 48, -- downward speed handed to the landing (INKWAVE 12 m/s); GAMEPLAY Q3: no hard landing
		LandingSplatRadius = 5.6,
		LandingSplatLift = 1.2, -- the landing splat is centred this far above the feet (INKWAVE 0.3 m)
		LandingGrace = 1, -- movement-validation grace after the server hands the body back
		MarkerRadius = 6.4, -- landing warning ring, visible to everyone
		MarkerPeriod = 0.12,
		MarkerLife = 0.5,
		MarkerLinger = 0.35, -- map marks stay this long after the landing
		AllowPlayerCancel = false, -- INKWAVE: a started jump cannot be aborted by input (RequestCancelSuperJump is refused)
		RespawnPlanWindow = 4, -- seconds after a respawn for a planned jump to find a state that may super jump

		-- Tactical map (INKWAVE 53b9aa3 src/ui/diorama.js, src/game/cameraRig.js:221, src/game/minimap.js).
		Map = {
			OpenTime = 0.42, -- open factor k += dt / OpenTime (cubic ease)
			CloseTime = 0.34,
			OverlayFadeStart = 0.3, -- overlay opacity = smooth(start, end, k)
			OverlayFadeEnd = 0.95,
			PinsFadeStart = 0.62, -- pins appear at smooth(start, 1, k)
			InteractiveAt = 0.7, -- clicks and the hover sound need k above this
			CursorStartX = 0.5, -- cursor start (fraction of the screen)
			CursorStartY = 0.62,
			CursorStickSpeed = 0.75, -- screen fractions per second at full right-stick deflection
			CursorStickDeadZone = 0.15,
			SnapRadius = 72, -- px (1080p reference): the cursor snaps to the nearest pin within this
			PinAnchorLift = 34, -- px: a pin's grab point sits this far above its ground point
			ArcLiftBase = 40, -- preview arc control point lift = min(max, base + perLength * length) px
			ArcLiftPerLength = 0.55,
			ArcLiftMax = 220,
			PixelsPerStud = 1, -- turf raster resolution (1 px per 1-stud gameplay cell)
			InkRefreshInterval = 0.15, -- seconds between ink raster refreshes (only when the grid changed)
			InkRefreshBands = 3, -- a refresh is spread over this many frames
			FreshInkFlashTime = 0.45, -- newly claimed pixels flash white and fade over this
		},
	},

	Special = {
		KeepOnDeath = 0.5, -- fraction of the gauge kept when splatted, carried through the respawn (GAMEPLAY Q1)
		ChargeRate = 1, -- gauge points per turf point (INKWAVE 53b9aa3: 1 point per m^2 claimed; HEAD 0.8)
		ReplicationStep = 0.001, -- SpecialCharge attribute quantum (0..1)
		-- (Chat 28, PERFORMANCE.md §7.2) paint-driven SpecialCharge writes: at most one per this many
		-- seconds per combatant (5 Hz); READY and jumps >= ReplicationJump are written at once.
		ReplicationInterval = 0.2,
		ReplicationJump = 0.05,
		ResetOnMatchStart = true, -- gauges start empty when a match begins loading
	},

	Hurtbox = {
		Radius = 1.52,
		KidHeight = 5.8,
		SquidHeight = 2.2,
		ProjectileRadiusScale = 0.95, -- hit when distance < Radius * scale + projectile radius
		SubmergedHittable = true, -- swimmers are hidden from aim assist, but shots still hit them
	},

	SeaDeath = {
		Height = -5.8, -- feet below this with no ground underneath = splatted by water
		GroundCheckWindow = 2.4, -- the ground probe starts this far above the feet (INKWAVE 0.6 m)
		GroundProbeLength = 512, -- studs probed below that start; any solid map part means "dry pit", not sea
		KillCreditWindow = 4, -- last attacker within this many seconds gets the splat (sea, kill volumes)
	},

	SpawnBarrierRadius = 16.8, -- enemies are pushed out of this radius around a team's spawn pad
}

-- (2026-11-03, weapon balance; reference/weapon_balance) Shared.Config.BalanceConfig overrides the numbers above while
-- this module loads: one file for every weapon and ability. Its attribute Enabled = false restores these numbers.
local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
	(require :: any)(balanceApply).apply("PlayerConfig", config)
end
return Immutable.deepFreeze(config)
