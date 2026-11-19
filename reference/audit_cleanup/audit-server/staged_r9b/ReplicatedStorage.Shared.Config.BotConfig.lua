--!strict
--[[
	BotConfig — bot tuning (BotService, Server/Bots). Values are INKWAVE @ 53b9aa3 src/game/bots.js and
	src/game/nav.js (Documentation/Reference/INKWAVE_Systems.md §6-§7, MIT), converted to studs
	(1 m = 4 studs) and seconds.

	GAMEPLAY Q9: INKWAVE rolls several per-frame probabilities that ignore frame time. Here every such
	chance is a RATE (events per second) applied as P = 1 - exp(-rate * dt) (Server/Bots/BotMath). The
	INKWAVE per-frame values are kept next to each rate as `*PerFrame60` (probability per 1/60 s frame,
	INKWAVE's reference frame) and converted with BotMath.RateFromPerFrame(p) = -ln(1 - p) * 60, so a
	60 fps INKWAVE bot and ours make the same choices on average at any tick rate.

	Difficulty names are the canonical list (Chill, Fresh, Fierce: INKWAVE easy / normal / hard) that
	MatchSettings.BotDifficulty, MatchConfig.Defaults and QueueConfig use.
	Owner: Chat 17.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type Range = { number } -- { min, max }

export type DifficultyProfile = {
	Name: string,
	-- Seconds from acquiring a target to the first allowed shot: Reaction * U(ReactionJitter) minus
	-- Perception.ReactionCredit (INKWAVE counts the first 0.2 off on the acquiring tick).
	Reaction: number,
	-- Radians: amplitude of the wandering aim error and of the first-look over/undershoot.
	AimError: number,
	-- 0..1: how long a hurt bot keeps duelling. The retreat rate is scaled by (1 - RiskTolerance)
	-- (INKWAVE fireDiscipline = 1 - RiskTolerance), and so is the bomb chance.
	RiskTolerance: number,
	-- Studs: farthest enemy the bot notices (INKWAVE awareness 16 / 21 / 26 m).
	Awareness: number,
	-- Aim spring in fights: stiffness (rad/s) and turn-rate cap (rad/s). Outside fights the idle
	-- values in Aim apply.
	AimOmega: number,
	AimTurnRate: number,
	-- Seconds: time constant of the bot's estimate of its target's velocity (lead). 0 = perfect.
	TrackingLag: number,
	-- Seconds between perception/decision ticks (uniform in [min, max]).
	DecisionInterval: Range,
}

-- (Chat 45) A mode tactic's tuning (Tactics.Profiles; see the comment there). Studs unless noted.
export type TacticProfile = {
	CampRadius: number, -- the enemy spawn zone around the enemy pad top (linger, engagement, super jump landing)
	AvoidRadius: number, -- no roam / hunt / retreat / refill goal this close to the enemy pad
	MaxLinger: number, -- seconds a bot may stay inside the zone before it leaves
	LeaveCooldown: number, -- seconds it then ignores enemies inside the zone
	SelfDefense: number, -- an enemy inside the zone closer than this is still engaged
	ReturnFireWindow: number, -- seconds after a hit in which an enemy inside the zone is still engaged
	InkWeight: number, -- roam goal: x (empty + Paint.GoalEnemyWeight x enemy) ink fractions around the goal
	FrontProgress: number, -- roam goal: the line held (0 own pad .. 1 enemy pad) ...
	FrontWidth: number, -- ... its bonus falls off to 0 this far from it ...
	FrontWeight: number, -- ... and is this much at the line
	HomeRadius: number, -- roam goal: this close to the own pad ...
	HomePenalty: number, -- ... loses this
	RegroupRadius: number, -- roam goal: this close to a teammate in a fight ...
	RegroupWeight: number, -- ... gains this
	DefendRadius: number, -- roam goal: this close to the own flag's home (Capture the Flag) ...
	DefendWeight: number, -- ... gains this
	HuntMemory: number, -- seconds the last sighting of a lost target stays the goal
	HuntArrive: number, -- the hunt ends this close to that sighting
	JumpFightingBonus: number, -- super jump: a teammate in a fight
	JumpFrontWeight: number, -- super jump: minus this x |teammate progress - FrontProgress|
	JumpCarrierBonus: number, -- super jump: the teammate carrying the enemy flag
}

local config = {
	DifficultyOrder = { "Chill", "Fresh", "Fierce" },
	DefaultDifficulty = "Fresh", -- INKWAVE default "normal"
	-- (audit 2026-11-14, round 6: server_match#46) true: bots read the server's grenade throw cooldown (no throw is
	-- planned or solved while BombService would refuse it), Turf War bots skip spawn-protected enemies (the mode
	-- tactics already do), and a Turf War bot standing inside a zone its paths may not enter can path out of it (the
	-- tactic modes already could). false = the bots as before (the rollback). It changes how bots play.
	-- (audit 2026-11-14, round 8: server_match#46) ON after the 10v10 bot A/B on TestingMap (audit-server CHANGES.md, Round 8; the user's
	-- go-ahead for what is left).
	QuirkFixes = true,

	-- INKWAVE config.js:192-194 DIFFICULTY (reaction, aimError, fireDiscipline, awareness) and
	-- bots.js:249-257 (aimOmega, aimTurn). DecisionInterval and TrackingLag are ours (INKWAVE thinks
	-- every 0.15-0.25 s at every difficulty and leads with the target's true velocity).
	Difficulties = {
		Chill = {
			Name = "Chill",
			Reaction = 0.55,
			AimError = 0.11,
			RiskTolerance = 0.45, -- fireDiscipline 0.55
			Awareness = 64,
			AimOmega = 9,
			AimTurnRate = 7,
			TrackingLag = 0.3,
			DecisionInterval = { 0.2, 0.32 },
		},
		Fresh = {
			Name = "Fresh",
			Reaction = 0.32,
			AimError = 0.06,
			RiskTolerance = 0.2, -- fireDiscipline 0.8
			Awareness = 84,
			AimOmega = 13,
			AimTurnRate = 10,
			TrackingLag = 0.15,
			DecisionInterval = { 0.15, 0.25 },
		},
		Fierce = {
			Name = "Fierce",
			Reaction = 0.17,
			AimError = 0.03,
			RiskTolerance = 0.05, -- fireDiscipline 0.95
			Awareness = 104,
			AimOmega = 18,
			AimTurnRate = 14,
			TrackingLag = 0.06,
			DecisionInterval = { 0.12, 0.2 },
		},
	} :: { [string]: DifficultyProfile },

	-- Fixed server tick for every bot (WorldConfig.ServerTickRate) and its CPU budget.
	Tick = {
		Rate = 30, -- Hz: brains and CharacterDrivers step together
		MaxDt = 1 / 15, -- a tick after a hitch simulates at most this ((2026-10-12) MovementCore steps it in 1/24 s pieces)
		BudgetMs = 4, -- all bots, per tick (ARCHITECTURE §13: <= 4 ms per 30 Hz tick for the server)
		-- Optional work (perception, look-ahead, path search) is deferred to the next tick once a tick
		-- has spent this share of the budget; driving, aiming and firing always run.
		OptionalWorkShare = 0.75,
		PathExpansionsPerTick = 900, -- A* node expansions shared by all bots per tick
		-- (Chat 37) of which this many are granted every tick whatever the tick already spent (with 15 bots
		-- the agents alone passed the optional-work share, so no search ever advanced: bots stood still)
		PathExpansionsMin = 300,
		-- (Chat 37) a bot's brain (perception, decisions, steering, aim) runs every BrainEvery ticks, staggered
		-- across the bots, with the time since its last update; its trigger and body run every tick with the
		-- last intent (one-shot requests are delivered once). 1 = every tick.
		BrainEvery = 2,
		StatsWindow = 300, -- ticks in the rolling CPU statistics (10 s)
	},

	-- Perception (INKWAVE bots.js:317-350). Heights are above the feet.
	Perception = {
		EyeHeight = 5.2, -- 1.3 m
		TargetHeightKid = 4, -- 1.0 m
		TargetHeightSquid = 1.2, -- 0.3 m
		SwimHiddenBeyond = 12, -- a submerged enemy is invisible farther than 3 m ...
		SwimFastSpeed = 28, -- ... unless it moves faster than 7 m/s ...
		SwimFastDistance = 36, -- ... within 9 m
		TargetStickiness = 16, -- 4 m bonus for the current target
		SeeMemory = 1.2, -- seconds a sighting keeps the target "visible" (seeTimer 1.2)
		LoseAfter = 2.5, -- seconds unseen before the target is dropped (lostTimer > 2.5)
		DropBeyondAwareness = 24, -- dropped at once beyond awareness + 6 m on a tick with no sighting
		ReactionJitter = { 0.7, 1.3 },
		ReactionCredit = 0.2, -- INKWAVE subtracts one 0.2 step on the acquiring tick
		-- Unseen targets are aimed at / chased at their last seen position, extrapolated this long.
		ExtrapolateMax = 0.4,
	},

	-- Aim model (INKWAVE bots.js:117-136, 247-266). Radians unless noted.
	Aim = {
		EyeHeight = 4.4, -- 1.1 m: aim angles are measured from here
		TargetHeightKid = 3.4, -- 0.85 m above the target's feet
		TargetHeightSquid = 1.2, -- 0.3 m
		IdleOmega = 8, -- aim spring outside fights
		IdleTurnRate = 6,
		PitchRateScale = 0.7, -- pitch turn-rate cap = yaw cap * this
		PitchMin = -1.1,
		PitchMax = 1.0,
		SpringStep = 1 / 60, -- sub-step of the spring (INKWAVE integrates per 60 fps frame)
		WanderWeight = 0.75,
		WanderYawRate = 1.7,
		WanderPitchRate = 2.1,
		PitchErrorScale = 0.6,
		AcquireYawWeight = 2.4,
		AcquirePitchWeight = 1.6,
		AcquireYawMagnitude = { 0.5, 1.0 }, -- random sign
		AcquirePitchSpread = 1.2, -- U(-0.6, 0.6)
		AcquireTauMin = 0.12,
		AcquireTauScale = 0.9, -- tau = max(TauMin, 0.9 * reaction)
		FireToleranceMin = 0.05,
		FireToleranceRadius = 2.2, -- atan2(0.55 m, dist)
		FireToleranceFiring = 2.4,
		FireToleranceIdle = 1.5,
		MinInkToFire = 0.02, -- fraction of the tank
		FightPitchIdle = -0.1, -- wanted pitch when moving without a target
		PaintAimDistance = 24, -- 6 m: the paint aim point along the aim ray (clamped to the feet level)
		RefillAimDistance = 6.4, -- 1.6 m
		SetAimInterval = 0.1, -- seconds between upper-body aim publications (WeaponService:SetAim)
		SetAimMinDelta = 0.02,
	},

	-- Mode selection (INKWAVE bots.js:78-92) as utilities (Server/Bots/UtilityAI).
	Modes = {
		RetreatHealth = 0.34, -- below this, recently hurt and not a roller ...
		RetreatHealthCritical = 0.2, -- ... or below this: may retreat
		RetreatDamageWindow = 0.8, -- seconds since the last damage
		RetreatChancePerFrame60 = 0.6, -- INKWAVE 0.6 * dt * 60 * fireDiscipline per frame
		RetreatDuration = { 2.2, 3.6 },
		RetreatEndHealth = 0.85,
		RetreatEndHealthNoTarget = 0.6,
		RefillInk = 0.12, -- fraction of the tank
		RefillDuelInk = 0.05, -- still duelling above this (not rollers)
		RefillUntil = { 0.85, 0.95 },
		-- Utilities (higher wins; the order reproduces INKWAVE's rule priority).
		RetreatUtility = 1.0,
		RefillUtility = 0.9,
		FightUtility = 0.6,
		FightVisibleBonus = 0.05,
		PaintUtility = 0.3,
		CommitmentBonus = 0.02, -- keeps the current mode on ties
	},

	-- Paint mode (INKWAVE bots.js:199-229, 364-388; HEAD goal re-check).
	Paint = {
		GoalSamples = 16,
		MarkerHintChance = 0.25, -- share of the draws taken from the map's BotNode hints (when it has any)
		GoalMaxDistance = 136, -- 34 m horizontally
		GoalRegionRadius = 14, -- 3.5 m
		GoalEmptyWeight = 12,
		GoalEnemyWeight = 1.25, -- enemy ink counts 1.25x empty
		GoalDistanceWeight = 0.18, -- per metre
		GoalProgressWeight = 4,
		GoalProgressMax = 0.8,
		GoalNoise = 2.5,
		TeammateGoalRadius = 28, -- 7 m
		TeammateGoalPenalty = 4,
		GoalTimer = { 4, 7 },
		GoalCheckInterval = 1, -- HEAD: re-pick when the goal area is already this own
		GoalDoneOwn = 0.85,
		SweepAmplitude = 0.55,
		SweepRate = 2.1, -- rad/s of the sweep phase (charger 0.8)
		SweepRateCharger = 0.8,
		Pitch = {
			Shooter = -0.42,
			Dualies = -0.42,
			Roller = -0.42,
			Charger = -0.12,
			Blaster = -0.28,
			Slosher = -0.16,
			Splatling = -0.3,
		} :: { [string]: number },
		NeedPaintAhead = 16, -- 4 m ahead of the bot along the wanted yaw
		NeedPaintRadius = 12, -- 3 m
		NeedPaintOwnBelow = 0.75,
		MinInkToPaint = 0.18,
		SwimTravelDistance = 20, -- 5 m: travel as a squid when the path end is farther
		SpecialChancePerFrame60 = 0.01,
		SpecialOwnBelow = 0.5,
		SpecialRegionRadius = 20, -- 5 m
	},

	-- Refill mode (INKWAVE bots.js:230-237, 390-403).
	Refill = {
		Samples = 14,
		MinRadius = 4, -- 1 m
		MaxRadius = 32, -- 8 m
		OwnRadius = 4.8, -- 1.2 m
		OwnFraction = 0.6,
		RepathInterval = 1.2,
		PuddleDistance = 6, -- 1.5 m from the path end with no own ink underfoot: paint a puddle
		PuddleMinInk = 0.03,
		PuddlePitch = -1.0,
		SquidPathDistance = 8, -- 2 m
	},

	-- Retreat mode (INKWAVE bots.js:294-308).
	Retreat = {
		Samples = 16,
		MinRadius = 12, -- 3 m
		MaxRadius = 44, -- 11 m
		OwnRadius = 5.6, -- 1.4 m
		OwnWeight = 6,
		AwayWeight = 0.8, -- per metre gained from the threat
		DistanceWeight = 0.15, -- per metre
		CoverBonus = 4, -- the point breaks line of sight to the threat
		RepathInterval = 1.0,
	},

	-- Fight mode (INKWAVE bots.js:137-194, 310-315). The preferred distance per weapon is Chat 12's
	-- BotUse.Profile(weaponId).PreferredRange (charger 0.8 x range, roller 2 studs, others 0.7 x range of the
	-- ranges before Chat 42: BotUse.PreferredShare 0.63 / 0.55 of today's x1.28 ranges, so the fight distances
	-- stay; the trigger range FireRange x Range grew with the guns: AK 69, Burst Rifle 83, Shotgun 39 studs).
	Fight = {
		RollerRange = 24, -- 6 m
		ChargerRangeScale = 0.9,
		ApproachSlack = 4.8, -- 1.2 m
		BackOffSlack = 6, -- 1.5 m
		StrafeInterval = { 0.6, 1.8 },
		StrafeAmplitude = { 0.5, 1.0 },
		StrafeEaseRate = 5,
		StrafeWeight = 0.9,
		RollerChargeDistance = 28, -- 7 m: rollers charge straight in
		FireRange = 1.08, -- x range (shooters)
		SwimInRange = 1.15, -- x range: swim in when farther and on own ink
		RepathInterval = { 0.8, 1.2 },
		DodgeWindow = 0.25, -- seconds after a hit
		DodgeChancePerFrame60 = 0.3,
		DodgeCooldown = { 2, 4.5 },
		DodgeInitialCooldown = { 1, 3 },
		DodgeWaterRadius = 6.4, -- 1.6 m
	},

	-- Archetype triggers (INKWAVE bots.js:150-188, 199-229); the requests follow Chat 12's BotUse.
	Weapons = {
		FireRange = { Slosher = 1.05, Splatling = 1.1 } :: { [string]: number }, -- x range; others Fight.FireRange
		RollerFireDistance = 22, -- 5.5 m: the roller holds its trigger (flick, then roll) ...
		RollerRollingFireDistance = 32, -- ... 8 m while already rolling
		RollerPaintMinInk = 0.08,
		ChargerRelease = { 0.95, 1.0 }, -- charge at which a bot releases in fights (per bot)
		ChargerPaintCharge = 0.7,
		ChargerPaintPause = { 0.3, 0.65 },
		ChargerPaintMinInk = 0.3,
		SplatlingRelease = { 0.95, 1.0 }, -- spin at which a bot releases beyond FarShare x range (per bot) ...
		SplatlingFarShare = 0.55,
		SplatlingNearBase = 0.55, -- ... else NearBase + NearScale x release
		SplatlingNearScale = 0.25,
		SplatlingPaintCharge = 0.6,
		SplatlingPaintPause = { 0.25, 0.55 },
		SplatlingPaintMinInk = 0.25,
		DualiesRollChancePerFrame60 = 0.08, -- while firing: hit < 0.3 s ago or an enemy within DodgeWhenCloserThan
		DualiesRollHitWindow = 0.3,
		DualiesRollCooldown = { 1.4, 3 },
		DualiesRollWaterRadius = 12.8, -- 3.2 m
		ReleaseGrace = 0.2, -- s a held trigger waits for the brain to ask again before EndPrimary
		SemiAutoClick = 0.21, -- s between a bot's trigger pulls with a semi-auto weapon (a fast human clicker)
		-- Wave H (Chat 32): magazines. An idle bot (nothing to shoot) reloads a magazine below this share;
		-- reload requests are retried at most every ReloadRetry seconds.
		TacticalReload = 0.5,
		ReloadRetry = 0.5,
		FlickMargin = 0.01, -- s after FlickWindup the flick leaves
	},

	-- Sub, special and super jump decisions (INKWAVE bots.js:30, 49-63, 172-175, 190-193). The bomb
	-- window (range, ink) and the special ranges are Chat 11's: SubWeaponConfig.Subs.<Id>.Bots and
	-- SpecialConfig.Specials.<Id>.Bots.Range.
	Actions = {
		BombChancePerFrame60 = 0.02, -- x (1 + fireDiscipline)
		BombCooldown = { 5, 11 },
		BombInitialCooldown = { 3, 7 },
		SlamSteerRamp = 4, -- Tidal Slam steering: full input toward the target beyond this distance
		SuperJumpChance = 0.5, -- once per respawn
		SuperJumpMinDistance = 72, -- 18 m from the bot
		SuperJumpWindow = 3, -- seconds after a respawn in which the jump starts once grounded
	},

	-- Steering and locomotion (INKWAVE bots.js:242-291, 405-508). Studs unless noted.
	Steering = {
		WaypointRadius = 2.4, -- 0.6 m
		WaypointAbove = 3.6, -- dy < 0.9 m
		WaypointBelow = 7.2, -- dy > -1.8 m
		LookAheadNodes = 6,
		LookAheadInterval = 0.1,
		LookAheadMaxRise = 1.6, -- |dy| <= 0.4 m against the bot's feet
		FatLosHeight = 1.8, -- 0.45 m above the feet
		-- INKWAVE 0.34 m; ours covers the kid capsule (radius 1.52): since Chat 06B's driver fix a head-on
		-- corner contact stops the body instead of sliding it past.
		FatLosHalfWidth = 1.7,
		DryLineStep = 1.8, -- 0.45 m
		JumpEdgeRise = 1.6, -- 0.4 m
		JumpEdgeDistance = 6.4, -- 1.6 m
		JumpCooldown = 0.6,
		SeparationRadius = 5.6, -- 1.4 m
		SeparationStrength = 0.7, -- per metre of overlap
		HeadingSlewRate = 11, -- rad/s
		MagnitudeEaseRate = 14,
		ReversalAngle = 2.1,
		ReversalKeep = 0.35,
		EdgeProbeNear = 1.8, -- 0.45 m
		EdgeProbeBase = 2.4, -- 0.6 m ...
		EdgeProbePerSpeed = 0.17, -- ... + 0.17 x horizontal speed
		EdgeTurnAngles = { 0.8, -0.8, 1.45, -1.45 },
		GroundProbeUp = 2.4, -- the water test takes ground no higher than 0.6 m above the feet
		GroundProbeLength = 64,
		StuckHop = 0.7,
		StuckSkip = 1.5,
		StuckReplan = 2.4,
		StuckHopCooldown = 1.0,
		-- (Chat 37) idle rescue: a bot outside a fight with neither a path nor a search for IdleRescue seconds picks
		-- its next goal regardless of the tick budget; when no nav node is near its feet (every request fails) it
		-- walks straight to the nearest node within RescueRings cells for up to RescueSeconds
		IdleRescue = 1.5,
		RescueRings = 12,
		RescueMaxUp = 12,
		RescueSeconds = 3,
		-- (Chat 37) a bot outside a fight still without a path after this many seconds of searching walks to the nav
		-- node nearest a point SearchRescueStuds away in a random direction (a new start for its next search)
		SearchRescue = 4,
		SearchRescueStuds = 12,
		ProgressEpsilon = 0.8, -- 0.2 m closer counts as progress
		LedgeReplanRise = 3.6, -- 0.9 m
		LedgeReplanDistance = 4.8, -- 1.2 m
		StuckWaterRadius = 4.8, -- 1.2 m
		ArriveSlowRadius = 0, -- INKWAVE never slows on arrival
	},

	-- Mode objectives (ours; INKWAVE has no flags). Utilities compete with the modes above (Retreat 1,
	-- Refill 0.9, Fight 0.6-0.65, Paint 0.3).
	--[[
		(Chat 45, CTF tuning) Before: attack 0.5 / hunt 0.55 / escort 0.45 lost to any fight (0.6-0.65), every bot hunted
		the own flag's carrier, a hurt carrier retreated (1.0 > 0.95) and half the bots attacked: bots-only 5 v 5 CTF
		captured 0-3 times per 3.5 minutes (0 in three samples once the bots stopped drifting to the enemy base).
		Now (with a mode tactic, BotBrain shoots a visible enemy while it follows an objective, so committing to one no
		longer means running past enemies unarmed): attack / hunt / return outrank fights, escorts fight what they see,
		a carrier never retreats (only a refill-free run home), 70 % attack, and attackers leave the own flag to the
		defenders unless both flags are out (then everyone hunts: a carrier waiting at home needs its own flag back).
		(2026-10-11, user request: "make it so that they are able to do this even if there flag is gone") A carrier now
		scores with its own flag away (FlagConfig.RequireOwnFlagHome = false): it never waits, and with both flags out
		the attackers escort their carrier while the defenders hunt. The wait / standoff hunt (Wait* below) return with
		RequireOwnFlagHome = true.
	]]
	Objectives = {
		CarryUtility = 1.05, -- carrying the enemy flag home (kid form; above Retreat 1.0: a hurt carrier runs home)
		ReturnUtility = 0.7, -- touching the own dropped flag returns it
		HuntUtility = 0.55, -- chase the own flag's carrier (defenders; everyone in a standoff); a visible fight comes first
		AttackUtility = 0.7, -- attackers go for the enemy flag (above Fight 0.6-0.65: shooting on the way)
		EscortUtility = 0.62, -- attackers follow the teammate carrying the enemy flag (a visible enemy is fought)
		AttackerShare = 0.7, -- share of bots that attack in a life (the rest defend; BotService keeps >= 1 attacker)
		RepathInterval = 1, -- at most this often for a moving target ...
		RepathMove = 8, -- ... that moved this far
		StaticRepathInterval = 3, -- (Chat 45) a resting target: re-planned this much later again (or when pathless)
		-- (Chat 45) a carrier at home while its own flag is away moves between spots WaitSpread studs around the base,
		-- a new one every WaitShuffle seconds, while it is within WaitRadius of it ((2026-10-11) classic rule only:
		-- FlagConfig.RequireOwnFlagHome = true)
		WaitRadius = 24,
		WaitSpread = { 6, 14 },
		WaitShuffle = { 1.5, 3 },
		ArriveMaxUp = 4.8,
	},

	--[[
		(Chat 45) Mode tactics: where bots position themselves in modes without turf to win. INKWAVE's brain is a
		Turf War brain: its paint goals score unpainted / enemy ink plus progress toward the enemy pad, and its
		respawn super jump picks the living teammate closest to the enemy pad. In Team Deathmatch / Capture the
		Flag that walked every bot to the enemy spawn and kept it there (users saw both teams camp each other's
		spawn; handoff 45 has the before / after numbers). A tactic replaces those choices for its modes; modes
		not in ByMode (Turf War, the off-rotation ones) keep INKWAVE's. Studs, horizontal, from the pad tops.
		  * the enemy SPAWN ZONE (CampRadius around the enemy pad): a bot never picks a goal near it (roam, hunt,
		    regroup, retreat, refill: AvoidRadius; super jump landing: CampRadius); a chase may cross into it for at most
		    MaxLinger seconds, then the bot leaves and ignores enemies inside the zone for LeaveCooldown seconds;
		    it only engages an enemy standing inside the zone that is closer than SelfDefense or hit it within
		    ReturnFireWindow seconds, and never a spawn-protected enemy (its shots would do nothing);
		  * roam goals (Paint mode utility sampling, the INKWAVE units: ink fractions x weight, metres x
		    Paint.GoalDistanceWeight, Paint.GoalNoise, Paint.TeammateGoalPenalty): less ink weight, a bonus for the
		    front line (FrontProgress: 0 at the own pad .. 1 at the enemy pad, falling off over FrontWidth), a
		    penalty near the own pad (HomeRadius), a bonus near a teammate in a fight (RegroupRadius) and, in
		    Capture the Flag, near the own flag's home (DefendRadius);
		  * hunting: the last sighting of a lost target stays the goal for HuntMemory seconds (until HuntArrive);
		  * super jump: the teammate nearest the action (fighting, near the front line, the enemy flag's carrier)
		    outside the enemy spawn zone, never the one closest to the enemy pad.
		Capture the Flag's objective plans (take / carry / return / hunt the carrier / escort) are unchanged:
		they may enter the zone, they are the mode. Its zone is the pad itself (SpecArena's flag stands 22 studs
		in front of the pad); its roam goals and super jumps avoid only that pad, so the base around the enemy flag
		stays contested.
	]]
	Tactics = {
		ByMode = { TeamDeathmatch = "Deathmatch", CaptureTheFlag = "Flag" } :: { [string]: string },
		Profiles = {
			Deathmatch = {
				-- the pad, its deck and ramps and the ground in front (Tidewater: deck front 16.8 studs ahead of
				-- the pad, ramps from 36 studs to the sides; an Ink AK at 40 studs still reaches the respawn ring)
				CampRadius = 40,
				AvoidRadius = 40,
				MaxLinger = 3,
				LeaveCooldown = 8,
				SelfDefense = 20,
				ReturnFireWindow = 1.5,
				InkWeight = 3, -- Turf War: Paint.GoalEmptyWeight 12
				FrontProgress = 0.5, -- the contested middle
				FrontWidth = 0.3,
				FrontWeight = 8,
				HomeRadius = 40,
				HomePenalty = 6,
				RegroupRadius = 48,
				RegroupWeight = 4,
				DefendRadius = 0,
				DefendWeight = 0,
				HuntMemory = 6,
				HuntArrive = 10,
				JumpFightingBonus = 1,
				JumpFrontWeight = 2, -- per unit of |progress - FrontProgress|
				JumpCarrierBonus = 0,
			},
			Flag = {
				CampRadius = 20, -- the pad (PlayerConfig.SpawnBarrierRadius 16.8 + slack); flags stand outside it
				-- roam goals stay off the pad only: pressure on the enemy flag (22 studs in front of SpecArena's pad) is CTF
				-- play (a first profile with 40 left the attackers alone there: no flag taken in 3.5 bots-only minutes)
				AvoidRadius = 24,
				MaxLinger = 3,
				LeaveCooldown = 8,
				SelfDefense = 12, -- SpecArena's flag is 22 studs from the pad: no shots at bots stepping off it
				ReturnFireWindow = 1.5,
				InkWeight = 3,
				-- the bots without an objective plan push past the middle (pressure on the enemy flag, own carriers covered;
				-- held at the middle (0.5) and near the own flag (DefendWeight 3) they stopped every carrier: 0 captures)
				FrontProgress = 0.6,
				FrontWidth = 0.3,
				FrontWeight = 6,
				HomeRadius = 24, -- the own pad itself (the own flag stands just outside it on SpecArena)
				HomePenalty = 6,
				RegroupRadius = 48,
				RegroupWeight = 4,
				DefendRadius = 48, -- near the own flag's home ...
				DefendWeight = 0, -- ... no bonus: the respawning bots guard the base
				HuntMemory = 6,
				HuntArrive = 10,
				JumpFightingBonus = 1,
				JumpFrontWeight = 2,
				JumpCarrierBonus = 3, -- escort the teammate carrying the enemy flag
			},
		} :: { [string]: TacticProfile },
	},

	-- Following a nav climb edge (INKWAVE HEAD bots.js:711-754): ink the wall from the lowest
	-- un-inked strip upward, standing back far enough to aim at it, then swim up it as a squid (the
	-- shared WallSwim rules: own ink only, ledge pop at the top). Give up after Timeout and avoid
	-- climb edges for Cooldown.
	Climb = {
		SampleStep = 1.2, -- studs between the wall ink samples (INKWAVE 0.45 m): a gap stops the climb (ink line)
		SampleStartHeight = 1.5, -- the first sample above the base
		-- The last sample this far below the top: WallSwim's ink-line probe looks 3.4 studs above the
		-- feet and caps the climb below un-inked wall, so the band up to the top edge must be own ink.
		SampleTopMargin = 0.4,
		AimAbove = 1.0, -- aim this far above the lowest gap (the splat covers it and reaches higher)
		PaintPitchMax = 0.9, -- rad: the pitch the standoff distance is sized for (aim clamp 1.0)
		StandoffMin = 3,
		StandoffMax = 16,
		StandoffSlack = 1.5,
		SampleDistance = 1.5, -- TurfGrid query distance for a wall sample
		Timeout = 10, -- INKWAVE HEAD gives up after 7 s; our inking needs a little longer on 4 m walls
		Cooldown = 12,
	},

	-- Navigation grid (INKWAVE nav.js; built from the map's collidable parts with Shared/Maps/MapGeometry).
	Nav = {
		CellSize = 4, -- 1 m
		HeightMerge = 0.6, -- walkable tops closer than this in one column are one node (keep the highest)
		ClearanceHeights = { 1.28, 3.2, 5.6 }, -- 0.32 / 0.8 / 1.4 m above the node
		ClearanceRing = 1.6, -- body radius 1.52 + slack
		FootProbe = 0.3, -- the point just above a top must be free (a floor under a ramp's low end is no node)
		WalkStep = 2, -- |dy| <= 0.5 m
		JumpMax = 5, -- 1.25 m
		-- (map bots 2026-10-09) a map Model attribute (studs) that replaces JumpMax for that map's graph (NavBuilder):
		-- a kid jumps ~5.7 studs plus PlayerConfig.Body.KidLedgeAssist 1.4; TestingMap sets 6.4 for the 6-stud step up
		-- to its flags (INKWAVE's 1.25 m stays the default)
		JumpMaxAttribute = "BotJumpMax",
		-- INKWAVE drops at most 3.4 m; ours allow 6 m so the perches bots climb (walls up to 5.5 m)
		-- have a way down (no fall damage; a hard landing only slows for a moment).
		DropMax = 24,
		JumpCost = 10, -- + 2.5 m
		DropCost = 3.2, -- + 0.8 m
		-- Climb edges (INKWAVE HEAD nav.js:250-282): an own-inkable, wall-swimmable face met head-on
		-- (facing dot <= -0.7, |normal.Y| <= 0.3) within ClimbReach of a node, whose block's top holds
		-- a node ClimbMinRise..ClimbMaxRise higher. Cost = horizontal + ClimbBaseCost + ClimbRiseCost * rise.
		ClimbReach = 5.2, -- 1.3 m
		ClimbProbeHeight = 1.2, -- the wall probe height (PlayerConfig.WallSwim.ProbeHeight)
		ClimbMinRise = 5.2, -- 1.3 m
		ClimbMaxRise = 22, -- 5.5 m
		ClimbBaseCost = 14, -- 3.5 m
		ClimbRiseCost = 1.5,
		ClimbFacing = 0.7,
		ClimbWallMaxNormalY = 0.3,
		-- A thin wall, a rail or a slab between two cells blocks the edge: the kid body spans 1.4 .. 5.8
		-- above the feet (a rail 1.5 .. 2 up, Chat 06B, sits between the old 1.28 / 2.4 probes).
		EdgeClearHeights = { 1.6, 2.4, 3.4, 4.6, 5.6 },
		SpawnZoneExtra = 2.4, -- zone radius = PlayerConfig.SpawnBarrierRadius + this
		SpawnZoneBelow = 4, -- nodes lower than pad top - this are not in the zone
		MaxIterations = 6000,
		NearestRings = 3,
		NearestDyWeight = 2.5,
		HeuristicDyWeight = 0.5,
		-- Ink-aware routing (ours; INKWAVE's A* ignores ink): a step onto enemy ink costs extra studs,
		-- a step through own ink costs less (squids swim at twice the run speed).
		EnemyInkCost = 12,
		OwnInkScale = 0.6,
		-- the build yields after this much work (never blocks a frame long). (Chat 37) 3 -> 8: at boot the server's
		-- frames are long (avatars, rigs), and TidewaterPlaza's 0.4 s of work took 13-15 s of wall time in 3 ms
		-- slices while the first round's bots had no graph; the rotation's next maps are prebuilt anyway
		BuildSliceMs = 8,
		PrebuildDelay = 3, -- (Chat 37) seconds after the boot before the rotation maps' graphs are prebuilt
		SyncBuildBootSeconds = 30, -- (Chat 37) a map loaded within this long after the boot builds its graph in one go
		MaxColumns = 250000,
		MarkerSnapDistance = 8, -- BotNode hints snap to a node within this
		InkBindPerTick = 40, -- nav nodes bound to their TurfGrid cell per tick after a map loads (optional work)
		InkNodesPerTick = 250, -- then: nav nodes whose ink owner is re-read per tick (optional work)
		PathChunk = 150, -- A* expansions per slice; slices continue while the tick budget allows
	},

	Fill = {
		-- Bot display names (a few per match; numbered when reused).
		Names = {
			"Marina", "Kelp", "Coral", "Squee", "Brine", "Tidal", "Nori", "Wasabi",
			"Sprout", "Dash", "Pebble", "Ripple", "Minnow", "Zest", "Fizz", "Pico",
		},
		BackfillDelay = 1, -- seconds before a leaver's slot is refilled
		-- Weapons a spawned bot picks from (uniformly; its catalog kit supplies sub and special). Modes
		-- that equip weapons themselves (Gun Game) override it through WeaponService.
		-- Wave H (Chat 32): the four primaries (the pick is the PRIMARY slot; secondary and utility are
		-- WeaponConfig.Framework.Slots.Defaults: Ink Pistol, Ink Grenade).
		Weapons = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper" },
	},
}

return Immutable.deepFreeze(config)
