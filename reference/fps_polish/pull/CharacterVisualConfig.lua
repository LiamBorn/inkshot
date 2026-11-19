--!strict
--[[
	CharacterVisualConfig — every tunable of the client-side character puppets (Chat 18; avatar kid
	form: Chat 18B, see also AvatarConfig).

	Visual only: nothing here may change gameplay. Units: studs, seconds, radians (unless noted).
	Timings marked INKWAVE come from Documentation/Reference/INKWAVE_Movement.md §4.1, §4.5, §17
	(INKWAVE @ 53b9aa3 converted at 4 studs per metre).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)
local PlayerConfig = require(script.Parent.PlayerConfig)

local rgb = Color3.fromRGB

return Immutable.deepFreeze({
	Colors = {
		Dark = rgb(34, 30, 42), -- squid eye rims
		EyeWhite = rgb(252, 252, 252),
		Pupil = rgb(24, 22, 30),
		Glass = rgb(214, 236, 246),
		Metal = rgb(176, 182, 194),
		MetalDark = rgb(62, 64, 76),
		-- Ink colour when ReplicatedStorage.PaintOwners.<PaintOwnerId> does not exist (yet).
		-- Index = PaintOwnerId; owner 0 (neutral / not assigned) uses Neutral.
		FallbackInks = {
			rgb(170, 230, 24), -- 1: lime (team Alpha default)
			rgb(226, 34, 196), -- 2: magenta (team Bravo default)
			rgb(255, 140, 26), -- 3: orange
			rgb(40, 150, 255), -- 4: blue
			rgb(130, 70, 230), -- 5: purple
			rgb(250, 220, 40), -- 6: yellow
			rgb(30, 210, 190), -- 7: turquoise
			rgb(255, 90, 120), -- 8: coral
		},
		Neutral = rgb(186, 190, 204),
		InkDarkFactor = 0.8, -- InkDark = ink * factor (squid tentacles)
		InkLightMix = 0.22, -- InkLight = ink lerped toward white (ghost outline, special glow)
		MoundLightMix = 0.18,
		FlashColor = rgb(255, 255, 255),
	},

	-- The kid form is the combatant's own R15 avatar (Chat 18B).
	Avatar = {
		-- Presence < 1 (transform gesture, spawn pop) sinks a grounded avatar into the ground by
		-- (1 - presence) * BodyHeight * SinkDepth instead of shrinking it (avatars are never
		-- mesh-scaled); airborne avatars are simply hidden below AirHidePresence.
		SinkDepth = 1.05,
		AirHidePresence = 0.5,
		-- Dodge-roll tumble pivot above the feet, as a fraction of the avatar's body height.
		RollPivot = 0.42,
		-- HeadTop attachment: this far above the highest point of the head and its accessories.
		HeadTopMargin = 0.3,
		-- Team outline + special-ready glow + spawn flash share one Highlight per puppet (Roblox caps
		-- visible Highlights per client at 31: one per combatant plus the local swim ghost fits).
		Outline = true,
		OutlineTransparency = 0.35,
		GlowHz = 1.6,
		GlowTransparency = { Min = 0.55, Max = 0.82 },
		-- Clones of released avatars kept for fast re-binding (respawns, bots streaming back in), across all
		-- templates. (Chat 48) At least 2 x RotationConfig.MinTeamSize + 2 (a round's bots, the player, spares;
		-- a spec checks it); they wait hidden in Workspace.CharacterVisuals.<Prewarm.Folder>: moving a clone
		-- between Workspace folders costs ~0.3 ms, entering or leaving the Workspace 10-18 ms (Studio).
		CacheSize = 12,
		-- (Chat 48) Pre-warm of the next round's bots: AvatarService's prebuilt looks (templates named
		-- <Prefix><n>, complete during the results and the vote; the server's STAGED_PREFIX) are cloned ahead,
		-- at most one new clone per Interval seconds (~3-5 ms each), and enter the Workspace a few instances per
		-- frame (FrameBudgetMs of work per frame), parked at Park until a bot's puppet takes one: at its Intro the
		-- bot's avatar is a move, not a clone + a Workspace entry. Clones of templates that leave the Avatars
		-- folder leave the Workspace the same way (spread). WarmSize: clones built ahead at most (never evicted
		-- by released ones); at least 2 x MinTeamSize + 2.
		Prewarm = {
			Enabled = true,
			Prefix = "Staged",
			WarmSize = 12,
			Interval = 0.1,
			FrameBudgetMs = 2,
			Folder = "Parked",
			Park = CFrame.new(0, 4000, 0),
		},
	},

	-- Team outlines during a match (client only; CharacterVisualController/TeamOutline), drawn on the
	-- same Accent highlight (the look of Workspace.OutlinePreview): enemies red and only where in view
	-- (Occluded), teammates a green outline ONLY while hidden behind the map (AlwaysOnTop), a brief solid
	-- red fill on an enemy the local player hits; the local player none. (wave H rules: Chat 36)
	TeamOutline = {
		Phases = { "Intro", "Playing", "FinalPhase", "Ended" }, -- MatchPhase values that show them
		EnemyColor = rgb(255, 36, 36),
		AllyColor = rgb(52, 235, 74),
		OutlineTransparency = 0,
		-- Each hit on an enemy (predicted or confirmed): the solid fill is held, then faded out
		-- (0.2 s in all).
		HitColor = rgb(255, 28, 28),
		HitFillTransparency = 0,
		HitHold = 0.05,
		HitFade = 0.15,
		-- Roblox draws at most 31 Highlights at once: puppets use at most this many (nearest first;
		-- TeamOutline/Budget), leaving room for the local swim ghost and other highlights.
		MaxHighlights = 27,
		-- Is a teammate hidden? (TeamOutline/Tracker + Visibility) Rays from the camera to body points.
		Visibility = {
			Rate = 10, -- samples per second
			HideSamples = 2, -- samples in a row with every point blocked: hidden (outline on)
			ShowSamples = 2, -- samples in a row with ClearPoints points in view: visible (outline off)
			ClearPoints = 2, -- points in view that make a teammate "clearly visible" (all, if fewer)
			KidPoints = { 2.7, 4.7, 0.8 }, -- heights above the feet: chest, head, lower legs
			SquidPoints = { 0.6, 1.4 }, -- along the squid's up axis
			MoundLift = 0.6, -- above a submerged teammate's swim mound
			SeeThrough = 0.6, -- parts at least this transparent hide nobody
			MaxPierces = 3, -- see-through parts one ray may pass
		},
	},

	-- Kid <-> squid gesture (INKWAVE timings; see Shared/Characters/GestureCurves).
	Gesture = {
		KidDipEnd = 0.07,
		KidShrinkEnd = 0.10,
		KidDip = 0.35,
		KidFlatten = 0.72,
		SquidGrowStart = 0.045,
		SquidGrowEnd = 0.08,
		SquidStretchPeak = 0.13,
		SquidStretch = 1.3,
		SquidSettle = 0.38,
		SquidWobbleCycles = 1.5,
		SquidCrouchEnd = 0.045,
		SquidCrouch = 0.75,
		SquidShrinkEnd = 0.09,
		KidPopStart = 0.045,
		KidPopEnd = 0.10,
		KidStretch = 1.36,
		KidSquashTime = 0.16,
		KidSquash = 0.88,
		KidSettle = 0.42,
		KidWobbleCycles = 1,
		BlendIn = 0.06,
		-- The kid rises from this many studs below the feet (INKWAVE 0.3 m / 0.12 m / 0.05 m).
		RiseDepth = { Swim = 1.2, Dry = 0.48, Wall = 0.2 },
	},

	-- Kid run cycle (Shared/Characters/Gait).
	Gait = {
		RunSpeed = PlayerConfig.Movement.Run.TopSpeed,
		MinCycleLength = 3.4, -- studs per full cycle (two steps) when barely moving
		-- at run speed: ~3.2 cycles/s. (2026-11-05) scaled with the run speed (7.6 at 24), so the faster run takes longer
		-- strides at the same cadence instead of quicker legs
		MaxCycleLength = PlayerConfig.Movement.Run.TopSpeed * (7.6 / 24),
		ThighSwingMin = 0.3,
		ThighSwingMax = 0.95,
		KneeSwingMin = 0.55,
		KneeSwingMax = 1.55,
		KneeStance = 0.12,
		ArmSwingMin = 0.25,
		ArmSwingMax = 0.8,
		BobMin = 0.03,
		BobMax = 0.14,
	},

	Kid = {
		BreathHz = 0.45,
		MoveWeightSpeed = 0.35, -- speed01 at which the run cycle fully replaces idle
		LeanPerSpeed = 0.14, -- forward lean at run speed
		LeanPerAccel = 0.0016, -- extra forward lean per stud/s^2 of forward acceleration
		MaxLean = 0.3,
		BankPerTurn = 0.0065, -- bank (roll) per (rad/s x stud/s) of turning
		MaxBank = 0.22,
		LeanLambda = 10,
		AirRiseSpeed = 30, -- |vy| that maps to a full tuck / full fall pose
		CrouchDrop = 0.62, -- studs the pelvis sinks at a full landing squash
		-- Whole-body squash/stretch as a pose (KidPoser layer 5): squash -> extra planted-feet crouch of
		-- SquashDrop studs per unit (capped), stretch -> straight legs, pointed toes and StretchLift
		-- studs of lift per unit, fully developed at StretchFull.
		SquashDrop = 3.2,
		MaxSquashDrop = 0.75,
		StretchFull = 0.3,
		StretchLift = 0.9,
		CrouchOmega = 11, -- recovery of the landing crouch (critically damped)
		SquashOmega = 15, -- whole-body squash/stretch spring
		SquashZeta = 0.32,
		JumpStretchImpulse = 2.2, -- squash spring velocity added by a jump (stretch)
		LandSquashImpulse = -2.4, -- ... by a full-amplitude landing (squash)
		LandCrouch = 0.85, -- crouch added by a full-amplitude landing
		LandFxSpeed = PlayerConfig.Movement.LandFxSpeed, -- landings faster than this get the full squash
		JumpMinVy = 6, -- upward speed that confirms a jump
		JumpWindow = 0.25, -- seconds after entering an air state in which a jump can be confirmed
		GroundedSettleVy = -4, -- a grounded state waits until the root stops falling faster than this
		GroundedSettleMax = 0.25,
		-- (2026-10-11, walk anim polish; reference/walk_anim) the carried weapon (KidPoser weaponArms) while not aiming:
		-- the arm angles of the hip carry (was 0.5 + 0.3 x the run's arm swing and 1.0), a dip of CarryBob radians at
		-- a run once per step, CarryBobLag of a gait cycle after each foot plants, and the free hand on the weapon on
		-- the move (CarrySupport 0..1; 0 = the old free arm swing) in CarrySupportPose (radians, KidRig channels)
		CarryShoulder = 0.5,
		CarryElbow = 1.0,
		CarryBob = 0.06,
		CarryBobLag = 0.06,
		CarrySupport = 1,
		CarrySupportPose = { Shoulder = 0.62, Yaw = -0.62, Roll = 0.1, Elbow = 1.05 },
		-- the free hand's reach onto the held gun (Puppet -> AvatarRig.reachArm, weight KidPoser.supportWeight): the
		-- hand's centre goes to a point in the gun model's Grip frame (X right, Y up, -Z barrel): the Grip's "Support"
		-- attachment when the model has one, else Points[weaponId], else from the muzzle: Side studs across, Height of
		-- its height and Reach of its distance ahead (under the handguard); guns whose muzzle is less than MinBarrel
		-- ahead of the grip (the grenade) get none. The elbow bends toward Pole (UpperTorso space: out left and down).
		-- the carry on the move (Puppet; weight KidPoser.carryWeight): the gun across the chest, muzzle forward-left (a
		-- sprint carry: on a 2-stud-wide torso with 1.8-stud arms nothing lower or straighter lets the left hand reach
		-- the handguard), the gun's grip held at this anchor in
		-- the UpperTorso's frame (scaled by the avatar's torso: Side x its width to the right, Height x its height
		-- (below the centre when < 0), Front studs ahead of its front face), the barrel Yaw degrees to the left
		-- (across the body), Pitch degrees up (< 0: down) and Roll degrees canted; the right arm reaches the hand onto
		-- it, the elbow toward RightPole (UpperTorso space: out right and down)
		CarryAnchor = { Side = 0, Height = -0.15, Front = 0.45, Yaw = 48, Pitch = 5, Roll = 0 },
		RightPole = Vector3.new(0.6, -0.8, 0.1),
		Support = {
			Side = -0.05,
			Height = 0.1,
			Reach = 0.32,
			MinBarrel = 0.6,
			Points = { InkPistol = Vector3.new(-0.05, -0.15, -0.3) } :: { [string]: Vector3 },
			Pole = Vector3.new(-0.6, -0.8, 0.1),
		},
		AimHold = 0.5, -- INKWAVE fireFacing after each shot
		AimLambda = 16,
		RecoilImpulse = 7,
		RecoilOmega = 22,
		RecoilZeta = 0.45,
		ThrowDuration = 0.42,
		ThrowRelease = 0.14,
		ThrowFollow = 0.22,
		ThrowWindupTimeout = 2.5,
		FlinchPerDamage = 1 / 35,
		FlinchImpulse = 5,
		FlinchOmega = 16,
		FlinchZeta = 0.4,
		RollDuration = 0.3, -- INKWAVE dualies roll (2.8 m in 0.3 s)
		-- (Chat 28) weapon / special puppet actions and footstep events
		RollerLean = 0.16, -- "Roll": extra forward lean while pushing the roller drum
		SpinCrouch = 0.22, -- "Spin": splatling brace (crouch amount while spinning / streaming)
		SpecialLeapHold = 1.2, -- "SpecialLeap": the rise pose lasts at most this long
		SpecialSlamHold = 0.9, -- "SpecialSlam": the dive pose lasts at most this long
		SpecialActionGrace = 0.2, -- an action may arrive this long before the SpecialLocked state
		FootstepMinSpeed = 2, -- "Footstep" events only above this horizontal speed (studs/s)
		FootSpacing = 0.45, -- studs from the body centre to a foot (FootPosition)
		TankOmega = 18,
		TankZeta = 0.3,
		TankJumpKick = -0.9,
		TankLandKick = -1.8,
		LookWeight = 0.55, -- head follows the aim this much when not aiming
		-- smoothY (INKWAVE visual step smoothing): spring back from grounded height pops.
		SmoothYOmega = 24,
		SmoothYClamp = 2.8,
		SmoothYThreshold = 0.24,
	},

	Squid = {
		DrySpeed = PlayerConfig.Movement.DrySquid.TopSpeed,
		SwimSpeed = PlayerConfig.Movement.Swim.TopSpeed,
		HopLength = 2.88, -- INKWAVE: phase rate speed / 0.72 m
		HopHeight = 0.56, -- INKWAVE 0.14 m
		HopSquashIn = 0.8,
		HopStretch = 1.12,
		HopSquashOut = 0.78,
		MoveSpeed = 0.8, -- below this the squid idles
		UndulationSpeed = 44, -- INKWAVE: swim undulation scales with speed / 11 m/s
		UndulationHzMin = 2.2,
		UndulationHzMax = 5,
		SwimDepth = 0.82, -- INKWAVE: posed just under the surface (-0.085 m, then -0.12 m)
		SwimPitch = 0.08, -- nose slightly down while swimming
		AirAlignSpeed = 6, -- above this speed the body axis follows the velocity (dolphin arc)
		AirAlignRange = 20,
		AirAlignMax = 0.92,
		AirStretch = 0.1,
		WallInset = 0.62, -- fraction of the body depth sunk into the wall (INKWAVE: body inset)
		WallWiggleHz = 3.2,
		WallProbeDistance = 4.5,
		PoseLambda = 26, -- INKWAVE squid pose smoothing rate
		ChargeShake = 0.07,
		TravelStretch = 1.25,
	},

	Visibility = {
		-- Local swim ghost: an AlwaysOnTop Highlight over the (floor-occluded) squid; INKWAVE ghost
		-- opacity 0.42 -> fill transparency 0.58.
		GhostFillTransparency = 0.58,
		GhostOutlineTransparency = 0.2,
		MoundWidth = 1.5,
		MoundHeight = 0.3,
		MoundBaseLength = 1.3,
		MoundLengthPerSpeed = 0.07,
		MoundMaxLength = 5,
		MoundLift = 0.04,
		MoundTransparency = 0.12,
		MoundReflectance = 0.2,
	},

	Spawn = {
		PopTime = 0.16,
		PopOvershoot = 1.6,
		FlashHz = 6, -- INKWAVE spawn-protection flash
		FlashDuration = PlayerConfig.Respawn.SpawnProtection,
		FlashFillTransparency = 0.35,
		-- (2026-11-07, user request for FFA: "a 3 second force field so they can't get spawn killed"; pick: "Roblox force
		-- field bubble") In these modes a SpawnProtected combatant shows a force-field bubble instead of the flash: other
		-- combatants get a ball of Roblox's ForceField material around them (CharacterVisualController.applySpawnProtection,
		-- moved with the body every frame), and your own first-person arms a ForceField-material coat
		-- (FpsViewModel.SetShield). A Roblox ForceField INSTANCE draws nothing on these puppets / arms (they are not
		-- Humanoid characters: checked live 2026-11-07), so the material is used. Enabled = false: the flash everywhere again.
		ForceField = {
			Enabled = true,
			Modes = { FreeForAll = true },
			Color = Color3.fromRGB(120, 200, 255), -- the ForceField material's tint (Roblox's classic light blue)
			BubbleSize = 7.5, -- studs across the ball
			BubbleLift = 0, -- studs from the gameplay root (about the body's middle) to the ball's centre
			ArmCoat = 1.08, -- the first-person coat's size against the arm parts it covers
		},
	},
	-- (death goo, 2026-10-09) a splatted character puffs up this much (x its size) for SwellTime seconds, then pops
	-- into its death burst (PuppetAnimator; reference/death_vfx/PLAN.md D2)
	Death = {
		SwellTime = 0.1,
		Swell = 0.18,
	},

	Emote = {
		VictoryHopHz = 1.8,
		VictoryHopHeight = 0.45,
		VictoryWaveHz = 2.2,
		DefeatSwayHz = 0.2,
	},

	Follow = {
		-- The feet are CharacterRig.GetFeetOffset() below the centre of a Ball gameplay root (the hover
		-- collider, ARCHITECTURE §9) or the bottom face of any other root, plus this offset (studs).
		RootBottomOffset = 0,
		VelocityLambda = 14,
		VerticalLambda = 30, -- vertical speed for air poses
		FastVerticalLambda = 90, -- vertical speed for jump/landing detection (reacts within ~2 frames)
		TeleportDistance = 14, -- a larger jump in one frame is a teleport (no smoothing, no events)
		MaxDt = 0.1, -- INKWAVE character-animation dt clamp
	},

	Lod = {
		NearDistance = 45, -- full rate, all detail
		MidDistance = 110, -- pose every MidInterval frames, detail parts hidden
		FarDistance = 220, -- pose every FarInterval frames
		MidInterval = 2,
		FarInterval = 4,
		CullDistance = 800, -- beyond this the puppet is hidden
		QualityScale = { Low = 0.6, Medium = 1, High = 1.5 },
		-- (Chat 37) puppets outside the camera's view cone (widened by OffscreenRadius around a point OffscreenHeight
		-- above the feet; never within OffscreenNear of the camera) are posed every OffscreenInterval frames and
		-- at once when they come back into view
		OffscreenInterval = 8,
		OffscreenNear = 10,
		OffscreenRadius = 5,
		OffscreenHeight = 2.5,
		OffscreenMarginRadians = 0.15,
		-- (Chat 37) with more than CrowdThreshold puppets the distances above are scaled by CrowdScale as well and
		-- mid-distance puppets are posed every CrowdMidInterval frames (20 Hz at 60 fps)
		CrowdThreshold = 8,
		CrowdScale = 0.6,
		CrowdMidInterval = 3,
	},

	Pool = {
		-- (Chat 48) puppets built ahead after Start, one per frame, and parked hidden in the Workspace with the
		-- idle avatars (Avatar.Prewarm.Folder): a bind moves a parked puppet instead of building one / parenting
		-- it into the Workspace (2-9 ms each in Studio). Released puppets are parked there too.
		Prewarm = 12,
		MaxPooled = 12,
	},

	-- (Chat 28) INKWAVE 53b9aa3 actor.js:744: the super-jump flight shows the kid form from this
	-- fraction of the flight (Launch StartTime / LandTime from SuperJumpEvent).
	SuperJump = {
		KidFormAt = 0.82,
	},

	-- Wave H (Chat 32): held weapon models and the ink backpack.
	-- WeaponModels.<ItemId> (ReplicatedStorage, place-only, never modified: cloned) are held whole: their
	-- `Ivory` and `Dark` MeshParts are the two halves of ONE gun (one texture atlas), the invisible `Grip`
	-- is the attach point and `Grip.Muzzle` the barrel tip. They are authored at hand size: each model's
	-- `Scale` attribute records the factor already applied to its Ivory_Arsenal_Library mesh (the bounding
	-- boxes are the round target lengths, e.g. the AK 2.7 studs), so the puppet holds them 1:1. Skins
	-- (record Skin<Slot>, default "Default") are plumbing for future variants: every skin renders the
	-- model as authored today.
	-- The backpack: the server clones Workspace.InkBackpack (place-only, authored ~29 studs tall) into
	-- ReplicatedStorage.<Template> at boot (runtime only: the Workspace copy may not stream to clients and
	-- is unanchored); each kid puppet wears a copy scaled to Height on its back instead of the code-built
	-- ink tank, all four parts as authored (Canister_Ivory + Canister_Dark halves, glass, liquid); the
	-- Liquid part is tinted with the ink colour and its height shows the tank level. Without the template:
	-- the old tank.
	Backpack = {
		Source = "InkBackpack", -- Workspace.<Source>
		Template = "InkBackpack", -- ReplicatedStorage.<Template> (runtime clone)
		Liquid = "Canister_Liquid",
		Height = 2.7, -- studs: the clone's bounding-box height on a kid
		Gap = 0.08, -- studs between the UpperTorso's back and the backpack
		Lift = -0.15, -- studs: the pack's centre relative to the UpperTorso centre
		Yaw = math.pi, -- radians: the authored model's window faces -Z; turn it to face backwards
		LiquidMinFill = 0.04, -- the liquid never vanishes completely (reads as "empty" but present)
		LiquidMaterial = Enum.Material.SmoothPlastic,
	},
})
