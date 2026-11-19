--!strict
--[[
	BotBrain — one bot's decisions, ported from INKWAVE @ 53b9aa3 src/game/bots.js BotBrain.update and
	_tail (Reference/INKWAVE_Systems.md §6) onto our systems:

	  perception (Perception: awareness, LOS, swim concealment, reaction) -> mode (UtilityAI: Retreat >
	  Refill > Fight > Paint) -> navigation goal (paint goal utility sampling, refill / retreat points,
	  the target) -> steering (Navigator) -> actions:
	    Fight   keep ~0.7 x range, eased strafing, fire when the ACTUAL aim is on the body and the
	            reaction has passed, swim in when out of range on own ink, dodge-hop after a hit,
	            bombs in the 5-14 m window, specials when useful;
	    Retreat swim away through own ink keeping eyes on the threat;
	    Paint   sweep the ground ahead (yaw 0.55 sin(2.1 t), pitch per archetype) while the area 4 m
	            ahead is < 75 % own; travel as a squid through own ink; a ready special where the
	            area is not ours yet;
	    Refill  swim in own ink; with none underfoot near the path end, paint a puddle (pitch -1);
	  -> aim spring (AimModel) -> smoothed move command, edge guard, stuck recovery (hop, skip a
	  waypoint, replan) and jump edges.
	After a respawn the bot may super jump (50 %) to the living teammate closest to the enemy spawn
	that is > 18 m away. All chances are rates (GAMEPLAY Q9).
	(Chat 45) Modes with a tactic (WorldView.Tactic: Team Deathmatch, Capture the Flag; see Tactics) replace the
	Turf War choices: roam goals at the contested front / with teammates in a fight / near the own flag instead
	of paint goals up to the enemy pad, the last sighting of a lost target is hunted, nothing is ever a goal in
	the enemy spawn zone, a chase leaves it after Tactics MaxLinger seconds, enemies inside it are engaged only in
	self-defence or return fire, spawn-protected enemies never, and the super jump goes to the teammate nearest
	the action. Turf War (no tactic) keeps every INKWAVE path below unchanged.
	(audit 2026-11-14, round 6: server_match#46) With BotConfig.QuirkFixes (WorldView.QuirkFixes; default off) Turf War also
	skips spawn-protected enemies, and a bot inside the zone its paths may not enter may path out of it.

	The brain only reads a snapshot of itself (SelfView) and of the world (WorldView) and writes an
	Intent: BotBody moves, BotWeapon fires, BotService applies bombs/specials/super jumps through the
	same service requests players use. Deterministic for a seeded Random (specs drive it with fakes).
	Owner: Chat 17.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local AimModel = require(script.Parent.AimModel)
local BotMath = require(script.Parent.BotMath)
local NavGrid = require(script.Parent.NavGrid)
local NavInk = require(script.Parent.NavInk)
local Navigator = require(script.Parent.Navigator)
local PathFinder = require(script.Parent.PathFinder)
local Perception = require(script.Parent.Perception)
local Tactics = require(script.Parent.Tactics)
local UtilityAI = require(script.Parent.UtilityAI)

local AIM = BotConfig.Aim
local PAINT = BotConfig.Paint
local REFILL = BotConfig.Refill
local RETREAT = BotConfig.Retreat
local FIGHT = BotConfig.Fight
local ACTIONS = BotConfig.Actions
local WEAPONS = BotConfig.Weapons
local STEER = BotConfig.Steering
local CLIMB = BotConfig.Climb
local OBJECTIVES = BotConfig.Objectives
local WALL_SWIM = PlayerConfig.WallSwim
local START_MAX_UP = 4.8 -- (Chat 45) as Navigator: the nav node under the bot's feet is at most 1.2 m above them

export type Profile = BotConfig.DifficultyProfile
export type Candidate = Perception.Candidate
export type RegionStats = UtilityAI.RegionStats

export type SelfView = {
	Id: number,
	TeamId: number,
	OwnerId: number, -- PaintOwnerId
	Feet: Vector3,
	Velocity: Vector3,
	Grounded: boolean,
	OnOwnInk: boolean,
	OnGrate: boolean, -- standing on a grate or rail (kid only there)
	ClimbCapped: boolean, -- wall swimming, held below wall that is not own ink (WallSwim's ink line)
	Ink: number, -- 0..1
	InkAmount: number, -- absolute
	Health: number, -- 0..1
	LastDamageAt: number,
	Alive: boolean,
	Active: boolean, -- may act (the match is live and the bot takes part, or free roam)
	Scripted: boolean, -- a server-owned scripted state (super jump, special) drives the body
	BodyYaw: number,
	Archetype: string,
	Range: number, -- effective weapon range (studs)
	PreferredRange: number, -- fight distance (BotUse.Profile: charger 0.8 x range, roller 2, others 0.7 x range)
	DodgeDistance: number?, -- dualies: roll when an enemy is closer (BotUse.Profile.DodgeWhenCloserThan)
	ProjectileSpeed: number?,
	WeaponBusy: boolean,
	Held: boolean, -- the trigger is held (charging, spinning, rolling)
	Rolling: boolean, -- a roller's drum is down
	Streaming: boolean, -- a splatling stream is running
	SpecialId: string,
	SpecialReady: boolean,
	SpecialRange: number, -- use the special against enemies closer than this (SpecialConfig Bots.Range; 0 = never)
	ActiveSpecial: string?, -- the special running now (Tidal Slam: steer)
	SubWeaponId: string,
	BombRules: UtilityAI.BombRules?, -- the sub weapon's throw rules (nil: nothing to throw)
	CanSuperJump: boolean,
}

-- (Chat 45) Fighting: a bot teammate whose brain is in Fight mode (regroup goals, super jump target); nil = unknown.
export type Teammate = { Id: number, Feet: Vector3, Alive: boolean, Available: boolean, Fighting: boolean? }

export type WorldView = {
	Graph: NavGrid.Graph?,
	Ink: NavInk.NavInk?,
	LineOfSight: (from: Vector3, to: Vector3) -> boolean,
	RegionStats: (position: Vector3, radius: number, ownerId: number) -> RegionStats,
	Enemies: { Candidate }, -- hostile, living, in the match
	Lookup: (id: number) -> Candidate?,
	Others: { Vector3 }, -- feet of every other living combatant (separation)
	Teammates: { Teammate },
	TeammateGoals: { Vector3 },
	OwnPad: Vector3?,
	EnemyPad: Vector3?,
	EnemyZone: number, -- spawn zone the paths may not enter (0 = none)
	CanAffordOptional: () -> boolean, -- the tick's CPU budget still allows optional work
	OwnerAt: (position: Vector3, normal: Vector3) -> number, -- ink owner of the surface at a point (0 = none)
	Objectives: { UtilityAI.ObjectiveView }, -- mode objectives (Capture the Flag flags), empty otherwise
	-- (Chat 45) the running mode's tactic (Tactics.ForMode: "Deathmatch", "Flag"); nil / "Turf" = INKWAVE's Turf War
	Tactic: string?,
	QuirkFixes: boolean?, -- (audit 2026-11-14, round 6: server_match#46) BotConfig.QuirkFixes (BotService copies it every tick)
}

export type Intent = {
	Move: Vector3,
	Jump: boolean,
	Squid: boolean,
	Fire: boolean, -- a shot / flick / release may leave now (the aim is on target)
	Hold: boolean, -- keep the trigger held (charge, spin, roll, stream) even while the aim is off
	Painting: boolean, -- painting: chargers and splatlings stop at their paint charge, then pause
	Repress: boolean, -- roller: flick again rather than roll (inking a wall)
	TargetDistance: number?, -- the fight target's distance
	Dodge: Vector3?, -- dualies: roll this way
	FaceAim: boolean,
	AimYaw: number,
	AimPitch: number,
	AimPoint: Vector3,
	Bomb: Vector3?, -- throw at this point
	Special: boolean,
	SpecialTarget: Vector3?,
	Steer: Vector3?, -- Tidal Slam: steer toward the target (world move vector)
	SuperJumpTo: number?,
}

export type Brain = {
	Profile: Profile,
	Rng: Random,
	Utility: UtilityAI.State,
	Perception: Perception.State,
	Aim: AimModel.SpringState,
	AimError: AimModel.ErrorState,
	Nav: Navigator.Navigator,
	Intent: Intent,
	GoalPosition: Vector3?,
	VelocityEstimate: Vector3,
	WasDead: boolean,
	Firing: boolean,
	Sweep: number,
	Strafe: number,
	StrafeAmplitude: number,
	StrafeSmooth: number,
	NextThinkAt: number,
	RepathAt: number,
	GoalUntil: number,
	GoalCheckAt: number,
	NeedPaintAt: number,
	NeedPaint: boolean,
	JumpReadyAt: number,
	BombReadyAt: number,
	DodgeReadyAt: number,
	StrafeUntil: number,
	SuperJumpUntil: number, -- a super jump is wanted until then (after a respawn)
	Attacker: boolean, -- this life goes for the enemy flag (Capture the Flag)
	Plan: UtilityAI.ObjectivePlan?, -- the current mode objective
	ObjectiveTarget: Vector3?, -- where the last objective path was requested to
	ObjectiveRepathAt: number,
	ClimbEdge: number, -- the climb edge being worked on (0 = none)
	ClimbStartedAt: number,
	ClimbLowest: number?, -- diagnostics: the lowest un-inked wall sample (nil = inked to the top)
	ClimbFromWall: number,
	NoClimbUntil: number, -- a failed climb: no climb edges in paths until then
	ForcedGoal: Vector3?, -- dev/test hook: the next paint goal
	ForcedHold: number,
	Counters: { [string]: number },
	StuckSpots: { { Feet: Vector3, Mode: string, Squid: boolean } }, -- diagnostics: the last stuck hops
	-- (Chat 37) idle rescue: since when the bot has had no path (-1 = it has one), and a point it walks to
	-- straight when no nav node is near its feet or its searches keep ending without a path
	IdleSince: number,
	RescueTarget: Vector3?,
	RescueUntil: number,
	-- (Chat 45) mode tactics: the enemy spawn zone linger state, the last sighting of a lost target (hunted until
	-- HuntUntil; Hunting while it is the goal) and scratch lists reused every pick
	Zone: Tactics.ZoneState,
	HuntPoint: Vector3?,
	HuntUntil: number,
	Hunting: boolean,
	Engageable: { Candidate },
	Fights: { Vector3 },
	WaitShuffleAt: number, -- (Chat 45) a waiting flag carrier picks its next spot near home then
}

local BotBrain = {}

function BotBrain.new(profile: Profile, seed: number, now: number): Brain
	local rng = Random.new(seed)
	local brain: Brain = {
		Profile = profile,
		Rng = rng,
		Utility = UtilityAI.newState(now),
		Perception = Perception.new(),
		Aim = AimModel.newSpring(0, 0),
		AimError = AimModel.newError(rng),
		Nav = Navigator.new(),
		Intent = {
			Move = Vector3.zero,
			Jump = false,
			Squid = false,
			Fire = false,
			Hold = false,
			Painting = false,
			Repress = false,
			TargetDistance = nil,
			Dodge = nil,
			FaceAim = false,
			AimYaw = 0,
			AimPitch = 0,
			AimPoint = Vector3.zero,
			Bomb = nil,
			Special = false,
			SpecialTarget = nil,
			Steer = nil,
			SuperJumpTo = nil,
		},
		GoalPosition = nil,
		VelocityEstimate = Vector3.zero,
		WasDead = true,
		Firing = false,
		Sweep = rng:NextNumber() * 10,
		Strafe = BotMath.RandomSign(rng),
		StrafeAmplitude = 1,
		StrafeSmooth = 0,
		NextThinkAt = now + rng:NextNumber() * 0.2,
		RepathAt = now,
		GoalUntil = now,
		GoalCheckAt = now,
		NeedPaintAt = now,
		NeedPaint = true,
		JumpReadyAt = now,
		BombReadyAt = now + BotMath.Uniform(rng, ACTIONS.BombInitialCooldown),
		DodgeReadyAt = now + BotMath.Uniform(rng, FIGHT.DodgeInitialCooldown),
		StrafeUntil = now,
		SuperJumpUntil = -math.huge,
		Attacker = rng:NextNumber() < BotConfig.Objectives.AttackerShare,
		Plan = nil,
		ObjectiveTarget = nil,
		ObjectiveRepathAt = now,
		ClimbEdge = 0,
		ClimbStartedAt = now,
		ClimbLowest = nil,
		ClimbFromWall = 0,
		NoClimbUntil = -math.huge,
		ForcedGoal = nil,
		ForcedHold = 0,
		Counters = {},
		StuckSpots = {},
		IdleSince = -1,
		RescueTarget = nil,
		RescueUntil = -math.huge,
		Zone = Tactics.NewZoneState(),
		HuntPoint = nil,
		HuntUntil = -math.huge,
		Hunting = false,
		Engageable = {},
		Fights = {},
		WaitShuffleAt = -math.huge,
	}
	return brain
end

local function count(brain: Brain, key: string)
	brain.Counters[key] = (brain.Counters[key] or 0) + 1
end

local function clearIntent(intent: Intent)
	intent.Move = Vector3.zero
	intent.Jump = false
	intent.Squid = false
	intent.Fire = false
	intent.Hold = false
	intent.Painting = false
	intent.Repress = false
	intent.TargetDistance = nil
	intent.Dodge = nil
	intent.FaceAim = false
	intent.Bomb = nil
	intent.Special = false
	intent.SpecialTarget = nil
	intent.Steer = nil
	intent.SuperJumpTo = nil
end

-- (audit 2026-11-14, round 6: server_match#46) BotConfig.QuirkFixes in Turf War (no tactic): the enemies without the
-- spawn-protected ones (shots would do nothing), written into `out` (cleared first; the caller reuses it).
local function withoutProtected(out: { Candidate }, candidates: { Candidate }): { Candidate }
	table.clear(out)
	for _, candidate in candidates do
		if candidate.Protected ~= true then
			table.insert(out, candidate)
		end
	end
	return out
end

-- Path options: the enemy's spawn zone is blocked, ink-aware costs, climb edges only when allowed.
local function pathOptions(me: SelfView, world: WorldView, allowClimb: boolean?): PathFinder.Options
	local ink = world.Ink
	local blocked = world.EnemyZone
	local graph = world.Graph
	-- (audit 2026-11-14, round 6: server_match#46) with BotConfig.QuirkFixes (world.QuirkFixes) a Turf War bot may path out too
	if blocked ~= 0 and graph ~= nil and (Tactics.Profile(world.Tactic) ~= nil or world.QuirkFixes == true) then
		-- (Chat 45) A bot standing inside the blocked zone (a fight's strafe or a knock-back took it in) may path
		-- through it: A* skips blocked nodes, so its search could never leave and the bot would stand there.
		local start = NavGrid.Nearest(graph, me.Feet, START_MAX_UP)
		if start ~= 0 and graph.Zone[start] == blocked then
			blocked = 0
		end
	end
	return {
		BlockedZone = blocked,
		EdgeCost = if ink ~= nil then NavInk.EdgeCost(ink, me.OwnerId) else nil,
		AllowClimb = allowClimb == true,
	}
end

-- (audit 2026-11-14, round 6: server_match#46) Specs: the options a bot's path searches use (blocked zone, ink costs, climbs).
BotBrain.PathOptions = pathOptions

--------------------------------------------------------------------------------------------------
-- Goal selection
--------------------------------------------------------------------------------------------------

-- (Chat 45) The roam goal context of a mode tactic: teammates in a fight, the own flag's home.
local function goalContext(brain: Brain, me: SelfView, world: WorldView): Tactics.GoalContext
	local fights = brain.Fights
	table.clear(fights)
	for _, mate in world.Teammates do
		if mate.Id ~= me.Id and mate.Alive and mate.Fighting == true then
			table.insert(fights, mate.Feet)
		end
	end
	local defend: Vector3? = nil
	for _, objective in world.Objectives do
		if objective.Kind == "Flag" and objective.TeamId == me.TeamId then
			defend = objective.HomePosition
		end
	end
	return { OwnPad = world.OwnPad, EnemyPad = world.EnemyPad, Fights = fights, Defend = defend }
end

-- INKWAVE _pickPaintGoal: utility sampling over random field nodes. (Chat 37) `force`: every sample is scored
-- even when the tick's optional budget is spent (an idle bot's rescue). (Chat 45) In a mode with a tactic the
-- samples are scored by Tactics.GoalScore (the front, teammates, the own flag; never the enemy spawn zone).
local function pickPaintGoal(brain: Brain, me: SelfView, world: WorldView, now: number, force: boolean?)
	brain.GoalUntil = now + BotMath.Uniform(brain.Rng, PAINT.GoalTimer)
	brain.Hunting = false
	local graph = world.Graph
	if graph == nil then
		return
	end
	local rng = brain.Rng
	local best, bestScore = 0, -math.huge
	local maxDistance = PAINT.GoalMaxDistance
	local crowdRadius2 = PAINT.TeammateGoalRadius * PAINT.TeammateGoalRadius
	local tactic = Tactics.Profile(world.Tactic)
	local context = if tactic ~= nil then goalContext(brain, me, world) else nil
	for _ = 1, PAINT.GoalSamples do
		-- Map authors' BotNode hints (spawn fronts, lanes, perches) join the draw when present.
		local markers = graph.Markers
		local id = NavGrid.RandomFieldNode(graph, rng)
		if #markers > 0 and rng:NextNumber() < PAINT.MarkerHintChance then
			local hinted = markers[rng:NextInteger(1, #markers)].Node
			if graph.Zone[hinted] == 0 then
				id = hinted
			end
		end
		if id == 0 then
			break
		end
		local position = NavGrid.Position(graph, id)
		local distance = BotMath.HorizontalDistance(position, me.Feet)
		if distance > maxDistance then
			continue -- discarded, not redrawn (INKWAVE)
		end
		if tactic ~= nil and Tactics.Avoided(tactic, world.EnemyPad, position) then
			continue -- (Chat 45) never a goal in the enemy spawn zone (no region query spent on it)
		end
		local stats = world.RegionStats(position, PAINT.GoalRegionRadius, me.OwnerId)
		if stats.Samples == 0 then
			continue
		end
		local progress = 0.5
		local ownPad, enemyPad = world.OwnPad, world.EnemyPad
		if ownPad ~= nil and enemyPad ~= nil then
			progress = UtilityAI.Progress(position, ownPad, enemyPad)
		end
		local crowding = 0
		for _, goal in world.TeammateGoals do
			local dx, dz = goal.X - position.X, goal.Z - position.Z
			if dx * dx + dz * dz < crowdRadius2 then
				crowding += 1
			end
		end
		local score: number
		if tactic ~= nil and context ~= nil then
			score = Tactics.GoalScore(tactic, context, position, distance, stats, rng:NextNumber(), crowding) or -math.huge
		else
			score = UtilityAI.PaintGoalScore(stats, distance, progress, rng:NextNumber(), crowding)
		end
		if score > bestScore then
			best, bestScore = id, score
		end
		if not force and not world.CanAffordOptional() then
			break -- the tick's budget is spent: go with the best so far
		end
	end
	if best == 0 then
		return
	end
	local goal = NavGrid.Position(graph, best)
	brain.GoalPosition = goal
	brain.GoalCheckAt = now + PAINT.GoalCheckInterval
	Navigator.Request(brain.Nav, me.Feet, goal, 1.2, pathOptions(me, world, now >= brain.NoClimbUntil))
	count(brain, "PaintGoals")
end

-- INKWAVE _pickRefill: the nearest sampled point with mostly own ink.
local function pickRefill(brain: Brain, me: SelfView, world: WorldView)
	local rng = brain.Rng
	local best: Vector3? = nil
	local bestRadius = math.huge
	local tactic = Tactics.Profile(world.Tactic)
	for _ = 1, REFILL.Samples do
		local angle = rng:NextNumber() * math.pi * 2
		local radius = REFILL.MinRadius + rng:NextNumber() * (REFILL.MaxRadius - REFILL.MinRadius)
		local point = me.Feet + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		if tactic ~= nil and Tactics.Avoided(tactic, world.EnemyPad, point) then
			continue -- (Chat 45) no refill spot in the enemy spawn zone
		end
		local stats = world.RegionStats(point, REFILL.OwnRadius, me.OwnerId)
		if stats.Samples > 0 and stats.Own > REFILL.OwnFraction and radius < bestRadius then
			best, bestRadius = point, radius
		end
		if not world.CanAffordOptional() then
			break
		end
	end
	if best ~= nil then
		Navigator.Request(brain.Nav, me.Feet, best, 1.6, pathOptions(me, world))
	else
		Navigator.Clear(brain.Nav)
	end
end

-- INKWAVE _pickRetreat: own ink away from the threat, preferably out of its sight.
local function pickRetreat(brain: Brain, me: SelfView, world: WorldView, threat: Vector3?)
	local rng = brain.Rng
	local best: Vector3? = nil
	local bestScore = -math.huge
	local tactic = Tactics.Profile(world.Tactic)
	for _ = 1, RETREAT.Samples do
		local angle = rng:NextNumber() * math.pi * 2
		local radius = RETREAT.MinRadius + rng:NextNumber() * (RETREAT.MaxRadius - RETREAT.MinRadius)
		local point = me.Feet + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		if tactic ~= nil and Tactics.Avoided(tactic, world.EnemyPad, point) then
			continue -- (Chat 45) no retreat into the enemy spawn zone
		end
		local stats = world.RegionStats(point, RETREAT.OwnRadius, me.OwnerId)
		if stats.Samples == 0 then
			continue
		end
		local gained, breaksSight = 0, false
		if threat ~= nil then
			gained = BotMath.HorizontalDistance(point, threat) - BotMath.HorizontalDistance(me.Feet, threat)
			breaksSight = not world.LineOfSight(point + Vector3.new(0, 4, 0), threat + Vector3.new(0, 4, 0))
		end
		local score = UtilityAI.RetreatPointScore(stats.Own, gained, radius, breaksSight)
		if score > bestScore then
			best, bestScore = point, score
		end
		if not world.CanAffordOptional() then
			break
		end
	end
	if best ~= nil then
		Navigator.Request(brain.Nav, me.Feet, best, 2, pathOptions(me, world))
	else
		Navigator.Clear(brain.Nav)
	end
end

--[[
	(Chat 45) A hunt: walk to where a lost target was last seen (brain.HuntPoint, used once: a failed or finished
	hunt falls back to a roam goal). The goal holds until HuntUntil (no "already ours" re-pick). Returns whether a
	path was requested.
]]
local function pickHunt(brain: Brain, me: SelfView, world: WorldView): boolean
	local point = brain.HuntPoint
	brain.HuntPoint = nil
	if point == nil or not Navigator.Request(brain.Nav, me.Feet, point, 2.4, pathOptions(me, world)) then
		return false
	end
	brain.GoalPosition = point
	brain.GoalUntil = brain.HuntUntil
	brain.GoalCheckAt = brain.HuntUntil
	brain.Hunting = true
	count(brain, "Hunts")
	return true
end

-- INKWAVE (respawn): the living teammate closest to the enemy spawn that is far enough away. (Chat 45) In a mode
-- with a tactic: the teammate nearest the action, never one in the enemy spawn zone (Tactics.PickSuperJump).
local function pickSuperJump(me: SelfView, world: WorldView): number?
	local tactic = Tactics.Profile(world.Tactic)
	if tactic ~= nil then
		local carrierId: number? = nil
		for _, objective in world.Objectives do
			if objective.Kind == "Flag" and objective.TeamId ~= me.TeamId and objective.Status == "Carried" then
				carrierId = objective.CarrierId
			end
		end
		return Tactics.PickSuperJump(
			tactic,
			me.Id,
			me.Feet,
			world.Teammates,
			world.OwnPad,
			world.EnemyPad,
			carrierId,
			ACTIONS.SuperJumpMinDistance
		)
	end
	local enemyPad = world.EnemyPad
	if enemyPad == nil then
		return nil
	end
	local best: number? = nil
	local bestDistance = math.huge
	for _, mate in world.Teammates do
		if mate.Id == me.Id or not mate.Alive or not mate.Available then
			continue
		end
		local d = (mate.Feet - enemyPad).Magnitude
		if d < bestDistance and (mate.Feet - me.Feet).Magnitude > ACTIONS.SuperJumpMinDistance then
			best, bestDistance = mate.Id, d
		end
	end
	return best
end

-- Whether the trigger is pulled at a target `distance` away (INKWAVE bots.js:150-166): rollers
-- within 5.5 m (8 m while rolling), sloshers 1.05 x range, splatlings 1.1 x, others 1.08 x.
local function fightTrigger(me: SelfView, distance: number): boolean
	local archetype = me.Archetype
	if archetype == "Roller" then
		return distance < (if me.Rolling then WEAPONS.RollerRollingFireDistance else WEAPONS.RollerFireDistance)
	end
	return distance < me.Range * (WEAPONS.FireRange[archetype] or FIGHT.FireRange)
end

-- Charge-and-release weapons keep charging while the target blinks out of sight (INKWAVE).
local function chargesUp(archetype: string): boolean
	return archetype == "Charger" or archetype == "Splatling"
end

--------------------------------------------------------------------------------------------------
-- Update
--------------------------------------------------------------------------------------------------

--[[
	One tick of decisions. `now` is the bot clock (os.clock). Returns the brain's Intent (reused).
]]
function BotBrain.Update(brain: Brain, dt: number, me: SelfView, world: WorldView, now: number): Intent
	local intent = brain.Intent
	clearIntent(intent)
	local nav = brain.Nav
	Navigator.SetGraph(nav, world.Graph) -- a new map drops the old path (its node ids are stale)
	local profile = brain.Profile
	local rng = brain.Rng
	local tactic = Tactics.Profile(world.Tactic) -- (Chat 45) nil: Turf War (INKWAVE)

	if not me.Alive then
		Navigator.Clear(nav)
		Perception.Clear(brain.Perception)
		brain.WasDead = true
		nav.MoveMagnitude = 0
		brain.Firing = false
		return intent
	end
	if brain.WasDead and me.Active then
		-- Just (re)spawned: face the way the body faces; half the time (INKWAVE) super jump up the
		-- field as soon as the respawn drop lands (a jump starts from a CanSuperJump state).
		brain.WasDead = false
		AimModel.ResetSpring(brain.Aim, me.BodyYaw, 0)
		Navigator.ResetSmoothing(nav, me.BodyYaw)
		brain.GoalUntil = now
		brain.Attacker = rng:NextNumber() < BotConfig.Objectives.AttackerShare
		brain.SuperJumpUntil = if me.CanSuperJump and rng:NextNumber() < ACTIONS.SuperJumpChance
			then now + ACTIONS.SuperJumpWindow
			else -math.huge
		Tactics.ResetZone(brain.Zone)
		brain.HuntPoint = nil
		brain.Hunting = false
	end
	if now < brain.SuperJumpUntil and me.Grounded and not me.Scripted and me.Active then
		brain.SuperJumpUntil = -math.huge
		local target = pickSuperJump(me, world)
		if target ~= nil then
			intent.SuperJumpTo = target
			count(brain, "SuperJumpTries")
		end
	end
	intent.AimYaw, intent.AimPitch = brain.Aim.Yaw, brain.Aim.Pitch
	if me.Scripted or not me.Active then
		if me.Scripted then
			Navigator.Clear(nav) -- a super jump moves the body far away: replan after it
			brain.GoalUntil = now
			if me.ActiveSpecial == "TidalSlam" then
				-- Steer the rise toward the target (the players' move input during the slam).
				local target = Perception.Believed(brain.Perception, world.Lookup, now)
				if target ~= nil then
					local flat = Vector3.new(target.X - me.Feet.X, 0, target.Z - me.Feet.Z)
					local distance = flat.Magnitude
					intent.Steer = if distance > 0.5 then flat.Unit * math.min(1, distance / ACTIONS.SlamSteerRamp) else Vector3.zero
				end
			end
		end
		nav.MoveMagnitude = 0
		brain.Firing = false
		return intent
	end

	-- Perception (every decision interval; optional work under the tick budget).
	local perception = brain.Perception
	if now >= brain.NextThinkAt and world.CanAffordOptional() then
		brain.NextThinkAt = now + BotMath.Uniform(rng, profile.DecisionInterval)
		local candidates = world.Enemies
		if tactic ~= nil then
			-- (Chat 45) never a spawn-protected enemy; one inside its spawn zone only in self-defence / return fire
			candidates = Tactics.Filter(
				brain.Engageable,
				tactic,
				world.EnemyPad,
				me.Feet,
				world.Enemies,
				now - me.LastDamageAt,
				Tactics.Leaving(brain.Zone, now)
			)
		elseif world.QuirkFixes == true then
			-- (audit 2026-11-14, round 6: server_match#46) Turf War too: never a spawn-protected enemy (shots would do nothing)
			candidates = withoutProtected(brain.Engageable, world.Enemies)
		end
		if Perception.Think(perception, profile, me.Feet, candidates, world.LineOfSight, world.Lookup, now, rng) then
			AimModel.Acquire(brain.AimError, rng, now)
			brain.RepathAt = now
			count(brain, "Acquired")
		end
	end
	Perception.Validate(perception, world.Lookup)
	if tactic ~= nil then
		-- (Chat 45) The linger rule: inside the enemy spawn zone for more than MaxLinger seconds, the bot leaves (a new
		-- goal outside it at once) and ignores enemies inside the zone for LeaveCooldown seconds. A Capture the Flag
		-- objective plan is exempt (the flags are the mode).
		local inZone = Tactics.InZone(tactic, world.EnemyPad, me.Feet)
		if Tactics.StepZone(brain.Zone, tactic, inZone, brain.Utility.Mode == "Objective", now) then
			count(brain, "ZoneLeaves")
			brain.HuntPoint = nil
			brain.Hunting = false
			Navigator.Clear(nav)
			brain.GoalUntil = now
			brain.RepathAt = now
		end
		if perception.TargetId ~= nil and Tactics.Leaving(brain.Zone, now) then
			local believed = Perception.Believed(perception, world.Lookup, now)
			if believed ~= nil and Tactics.InZone(tactic, world.EnemyPad, believed) then
				Perception.Clear(perception)
			end
		end
	end
	local targetId = perception.TargetId
	local visible = Perception.IsVisible(perception, now)

	-- Mode objectives (Capture the Flag), then the mode (utility selection).
	local plan = if #world.Objectives > 0 then UtilityAI.FlagObjective(world.Objectives, me.Id, me.TeamId, brain.Attacker) else nil
	brain.Plan = plan
	local previousMode = brain.Utility.Mode
	local mode, changed = UtilityAI.Decide(brain.Utility, {
		Now = now,
		Ink = me.Ink,
		Health = me.Health,
		HasTarget = targetId ~= nil,
		TargetVisible = visible,
		LastDamageAge = now - me.LastDamageAt,
		Melee = me.Archetype == "Roller",
		Objective = if plan ~= nil then plan.Utility else 0,
	}, profile, rng, dt)
	if changed then
		count(brain, "Mode" .. mode)
		if mode == "Retreat" then
			brain.RepathAt = now
		elseif previousMode == "Retreat" or previousMode == "Objective" then
			Navigator.Clear(nav)
			brain.GoalUntil = now
		elseif previousMode == "Fight" and tactic ~= nil then
			brain.GoalUntil = now -- (Chat 45) a lost target: hunt its last sighting / pick a roam goal at once
		end
		if mode == "Refill" then
			brain.RepathAt = now
		end
		if mode == "Objective" then
			brain.ObjectiveTarget = nil -- request a path at once
		end
	end

	-- Navigation goal.
	local threatFeet, threatVelocity, threatSquid = Perception.Believed(perception, world.Lookup, now)
	local idle = not Navigator.HasPath(nav) and not Navigator.IsSearching(nav)
	if tactic ~= nil and targetId ~= nil and visible and threatFeet ~= nil then
		-- (Chat 45) remember where the target was last seen: hunted for HuntMemory seconds once it is lost
		brain.HuntPoint = threatFeet
		brain.HuntUntil = now + tactic.HuntMemory
	end
	if mode == "Fight" and targetId ~= nil and threatFeet ~= nil then
		if now >= brain.RepathAt and world.CanAffordOptional() then
			if tactic ~= nil and Tactics.InZone(tactic, world.EnemyPad, threatFeet) then
				-- (Chat 45) never follow a target into the enemy spawn zone: fight it from where the bot stands
				Navigator.Clear(nav)
			else
				Navigator.Request(nav, me.Feet, threatFeet, 2.4, pathOptions(me, world))
			end
			brain.RepathAt = now + BotMath.Uniform(rng, FIGHT.RepathInterval)
		end
	elseif mode == "Refill" then
		if (now >= brain.RepathAt or idle) and world.CanAffordOptional() then
			pickRefill(brain, me, world)
			brain.RepathAt = now + REFILL.RepathInterval
		end
	elseif mode == "Retreat" then
		if (now >= brain.RepathAt or idle) and world.CanAffordOptional() then
			pickRetreat(brain, me, world, threatFeet)
			brain.RepathAt = now + RETREAT.RepathInterval
		end
	elseif mode == "Objective" and plan ~= nil then
		local last = brain.ObjectiveTarget
		-- (Chat 45, CTF tuning) A moving target (a carrier, an escorted teammate) is re-planned when it moved
		-- RepathMove studs, at most every RepathInterval; a resting one (a flag at home or on the ground) only every
		-- StaticRepathInterval or when the bot has no path: every request restarts an A* search, and on
		-- TidewaterPlaza (250 studs between the flags) the old 1 s / 8 stud rule spent 2.6 ms of every bot tick
		-- on path searches (BotService tick 5.2 ms avg) while bots waited for their paths.
		local moved = last == nil or (plan.Target - last).Magnitude > OBJECTIVES.RepathMove
		local due = if moved then now >= brain.ObjectiveRepathAt else now >= brain.ObjectiveRepathAt + OBJECTIVES.StaticRepathInterval
		if due and not moved and Navigator.IsSearching(nav) then
			-- (map bots 2026-10-09) the search toward a target that has not moved is left to finish: on TestingMap
			-- (12 000 nav nodes, 19 bots) the re-plan restarted it every 4 s before it ended, so no attacker got a path
			due = false
		end
		local home = plan.Target
		if
			plan.Kind == "Carry"
			and plan.Waiting == true
			and BotMath.HorizontalDistance(home, me.Feet) < OBJECTIVES.WaitRadius
			and (now >= brain.WaitShuffleAt or idle)
			and world.CanAffordOptional()
		then
			-- (Chat 45, CTF tuning) A carrier home while its own flag is away cannot capture: instead of standing on
			-- the base (measured: carriers still for up to 64 s, easy targets) it keeps moving between points around it
			-- (it captures on the base as soon as its flag is back: the plan then stops waiting).
			-- (2026-10-11) Only under the classic rule (FlagConfig.RequireOwnFlagHome = true): by default a carrier
			-- scores with its own flag away, UtilityAI.FlagObjective never sets Waiting and it runs onto its stand.
			brain.WaitShuffleAt = now + BotMath.Uniform(rng, OBJECTIVES.WaitShuffle)
			local angle = rng:NextNumber() * math.pi * 2
			local radius = BotMath.Uniform(rng, OBJECTIVES.WaitSpread)
			local spot = home + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			brain.ObjectiveTarget = nil -- the flag back home: a path to the base at once
			brain.ObjectiveRepathAt = now + OBJECTIVES.RepathInterval
			Navigator.Request(nav, me.Feet, spot, OBJECTIVES.ArriveMaxUp, pathOptions(me, world))
			count(brain, "CarrierShuffles")
		elseif plan.Kind == "Carry" and plan.Waiting == true and BotMath.HorizontalDistance(home, me.Feet) < OBJECTIVES.WaitRadius then
			-- (between shuffles: keep the current little path)
		elseif (last == nil or due or idle) and world.CanAffordOptional() then
			brain.ObjectiveTarget = plan.Target
			brain.ObjectiveRepathAt = now + OBJECTIVES.RepathInterval
			local options = pathOptions(me, world)
			local graph = world.Graph
			if graph ~= nil then
				-- An objective inside the enemy's spawn zone (a flag base close to its pad) is still a goal.
				local goalNode = NavGrid.Nearest(graph, plan.Target, OBJECTIVES.ArriveMaxUp)
				if goalNode ~= 0 and graph.Zone[goalNode] == world.EnemyZone then
					options.BlockedZone = 0
				end
			end
			Navigator.Request(nav, me.Feet, plan.Target, OBJECTIVES.ArriveMaxUp, options)
		end
	else
		local goal = brain.GoalPosition
		if goal ~= nil and now >= brain.GoalCheckAt and tactic == nil then
			-- HEAD: the goal area is already ours: pick another. (Chat 45) Turf War only: a tactic's roam goal is a
			-- position, often in own ink, and re-picking it every second restarted the bot's path search before it
			-- finished on a loaded server (a full Integration run: "Paint, no path, searching" for 10 s).
			brain.GoalCheckAt = now + PAINT.GoalCheckInterval
			if world.RegionStats(goal, PAINT.GoalRegionRadius, me.OwnerId).Own > PAINT.GoalDoneOwn then
				brain.GoalUntil = now
			end
		end
		if brain.Hunting and tactic ~= nil then
			-- (Chat 45) a hunt ends at the sighting or when it is too old
			if goal == nil or now >= brain.HuntUntil or BotMath.HorizontalDistance(goal, me.Feet) <= tactic.HuntArrive then
				brain.Hunting = false
				brain.GoalUntil = now
			end
		end
		local forced = brain.ForcedGoal
		if forced ~= nil then
			-- Dev/test hook (BotService:_SetGoal): go to this point (climbs allowed), then paint on.
			brain.ForcedGoal = nil
			brain.GoalPosition = forced
			brain.GoalUntil = now + brain.ForcedHold
			brain.GoalCheckAt = now + brain.ForcedHold
			brain.Hunting = false
			Navigator.Request(nav, me.Feet, forced, 1.2, pathOptions(me, world, true))
		elseif
			nav.Climb == nil
			and (idle or (now >= brain.GoalUntil and not (tactic ~= nil and Navigator.IsSearching(nav))))
			and world.CanAffordOptional()
		then
			-- (never mid-climb: a new path would drop the bot off the wall it is inking or swimming up)
			-- (Chat 45) with a tactic, a goal whose path search is still running is not replaced when its timer runs
			-- out (the restart threw the search away: roam goals are farther than INKWAVE's paint goals, and a loaded
			-- server finishes them later); a fresh sighting of a lost target comes first (hunt), else a roam goal
			local hunted = tactic ~= nil
				and Tactics.HuntValid(tactic, world.EnemyPad, me.Feet, brain.HuntPoint, brain.HuntUntil, now)
				and pickHunt(brain, me, world)
			if not hunted then
				pickPaintGoal(brain, me, world, now)
			end
		end
	end
	if nav.ReplanRequested then
		nav.ReplanRequested = false
		brain.RepathAt = now
		brain.GoalUntil = now
	end

	-- (Chat 37) Idle rescue: outside a fight, a bot with neither a path nor a search for IdleRescue seconds (its
	-- goal picks starved by the tick budget, or no nav node near its feet so every request fails) picks a goal
	-- regardless of the budget; if that still gives it nothing to follow it walks straight to the nearest nav
	-- node further out. Measured before: bots idle 10-111 s ("Paint, no path, not searching"). A bot still without a
	-- path after SearchRescue seconds of searching (its searches failing one after the other, measured once: 13 s
	-- "Paint, no path, searching") walks to a nav node SearchRescueStuds away in a random direction while the
	-- searches go on: a new start node for the next one.
	local pathless = not Navigator.HasPath(nav) and nav.Climb == nil
	local searching = Navigator.IsSearching(nav)
	if pathless and not (mode == "Fight" and targetId ~= nil) and world.Graph ~= nil then
		if brain.IdleSince < 0 then
			brain.IdleSince = now
		elseif searching then
			if now - brain.IdleSince > STEER.SearchRescue and brain.RescueTarget == nil then
				brain.IdleSince = now
				count(brain, "SearchRescues")
				local graph = world.Graph :: NavGrid.Graph
				local angle = brain.Rng:NextNumber() * math.pi * 2
				local away = me.Feet + Vector3.new(math.cos(angle), 0, math.sin(angle)) * STEER.SearchRescueStuds
				-- (map bots 2026-10-09) a walk-core node: a wall top up to RescueMaxUp above is no place to walk to
				local node = NavGrid.Nearest(graph, away, STEER.RescueMaxUp, STEER.RescueRings, graph.WalkCore)
				if node ~= 0 then
					brain.RescueTarget = NavGrid.Position(graph, node)
					brain.RescueUntil = now + STEER.RescueSeconds
					count(brain, "RescueWalks")
				end
			end
		elseif now - brain.IdleSince > STEER.IdleRescue then
			brain.IdleSince = now
			count(brain, "IdleRescues")
			if mode == "Refill" then
				pickRefill(brain, me, world)
			elseif mode == "Retreat" then
				pickRetreat(brain, me, world, threatFeet)
			elseif mode == "Objective" and plan ~= nil then
				brain.ObjectiveTarget = plan.Target
				brain.ObjectiveRepathAt = now + OBJECTIVES.RepathInterval
				Navigator.Request(nav, me.Feet, plan.Target, OBJECTIVES.ArriveMaxUp, pathOptions(me, world))
			else
				pickPaintGoal(brain, me, world, now, true)
			end
			if not Navigator.HasPath(nav) and not Navigator.IsSearching(nav) then
				local graph = world.Graph :: NavGrid.Graph
				local node = NavGrid.Nearest(graph, me.Feet, STEER.RescueMaxUp, STEER.RescueRings, graph.WalkCore)
				if node ~= 0 then
					brain.RescueTarget = NavGrid.Position(graph, node)
					brain.RescueUntil = now + STEER.RescueSeconds
					count(brain, "RescueWalks")
				end
			end
		end
	else
		brain.IdleSince = -1
	end

	-- Steering along the path.
	local move = Navigator.Steer(nav, dt, me.Feet, me.Grounded, world.Others, world.LineOfSight)
	local rescue = brain.RescueTarget
	if rescue ~= nil then
		if Navigator.HasPath(nav) or now > brain.RescueUntil then
			brain.RescueTarget = nil
		else
			-- (Chat 37) the rescue walk: straight at its nav node (the edge guard below still applies)
			local flat = Vector3.new(rescue.X - me.Feet.X, 0, rescue.Z - me.Feet.Z)
			if flat.Magnitude > STEER.WaypointRadius then
				move = flat.Unit
				if rescue.Y - me.Feet.Y > STEER.JumpEdgeRise and now >= brain.JumpReadyAt and me.Grounded then
					nav.NeedJump = true
				end
			else
				brain.RescueTarget = nil
			end
		end
	end
	local wantMove = move.X * move.X + move.Z * move.Z > 0.01
	-- The body follows the path (stuck recovery applies); false while a fight strafes / backs off.
	local following = wantMove

	-- Actions.
	local fire, squid, jump = false, false, false
	local hold, painting, repress = false, false, false
	local targetDistance: number? = nil
	local wantYaw = if wantMove then BotMath.YawOf(move) else me.BodyYaw
	local wantPitch = AIM.FightPitchIdle
	local fighting = false
	local aimDistance = AIM.PaintAimDistance
	local aimTarget: Vector3? = nil -- aim exactly at this point (a wall strip being inked)
	local archetype = me.Archetype

	local climb = nav.Climb
	if climb == nil then
		brain.ClimbEdge = 0
	elseif climb.Edge ~= brain.ClimbEdge then
		brain.ClimbEdge = climb.Edge
		brain.ClimbStartedAt = now
		count(brain, "Climbs")
	end
	if climb ~= nil and now - brain.ClimbStartedAt > CLIMB.Timeout then
		-- Give up (INKWAVE HEAD): no climbs for a while, pick another goal.
		brain.NoClimbUntil = now + CLIMB.Cooldown
		Navigator.Clear(nav)
		brain.GoalUntil = now
		brain.ClimbEdge = 0
		climb = nil
		count(brain, "ClimbGiveUps")
	end

	if climb ~= nil and mode == "Paint" then
		-- Climb: ink the wall from the lowest un-inked strip up, then swim up it as a squid.
		local normal = climb.Normal
		local flatNormal = Vector3.new(normal.X, 0, normal.Z).Unit
		local offset = me.Feet - climb.Point
		local fromWall = offset:Dot(flatNormal) -- horizontal distance in front of the wall
		local along = offset - flatNormal * fromWall
		local lateral = Vector3.new(-along.X, 0, -along.Z) -- back in front of the climb point
		local lowest: number? = nil
		local height = climb.BaseY + CLIMB.SampleStartHeight
		local top = climb.TopY - CLIMB.SampleTopMargin
		while height <= top do
			local sample = Vector3.new(climb.Point.X, height, climb.Point.Z)
			if world.OwnerAt(sample, normal) ~= me.OwnerId then
				lowest = height
				break
			end
			height += CLIMB.SampleStep
		end
		if lowest == nil and world.OwnerAt(Vector3.new(climb.Point.X, top, climb.Point.Z), normal) ~= me.OwnerId then
			lowest = top -- the band at the top edge (WallSwim's ink line reaches it before the ledge pop)
		end
		if lowest == nil and me.ClimbCapped then
			-- Held below un-inked wall the samples missed: ink the strip the ink line sees, then climb again.
			lowest = math.min(me.Feet.Y + WALL_SWIM.InkLineProbeHeight, top)
			count(brain, "ClimbCaps")
		end
		brain.ClimbLowest = lowest
		brain.ClimbFromWall = fromWall
		if lowest == nil then
			-- Inked to the top: swim into the wall (WallSwim attaches on own ink and climbs; ledge pop).
			squid = true
			move = (-flatNormal + lateral * 0.3)
			move = if move.Magnitude > 1 then move.Unit else move
			wantYaw = BotMath.YawOf(-flatNormal)
		else
			-- Stand back far enough to aim at the strip, and ink it (a little above the gap: the splat
			-- covers the gap and reaches higher).
			local aimHeight = math.min((lowest :: number) + CLIMB.AimAbove, climb.TopY - 0.5)
			local strip = Vector3.new(climb.Point.X, aimHeight, climb.Point.Z)
			local rise = aimHeight - (me.Feet.Y + AIM.EyeHeight)
			local standoff = BotMath.Clamp(rise / math.tan(CLIMB.PaintPitchMax), CLIMB.StandoffMin, CLIMB.StandoffMax)
			local approach = Vector3.zero
			if fromWall < standoff - CLIMB.StandoffSlack then
				approach = flatNormal
			elseif fromWall > standoff + CLIMB.StandoffSlack then
				approach = -flatNormal
			end
			move = approach + lateral * 0.3
			move = if move.Magnitude > 1 then move.Unit else move
			local yaw, pitch, distance = BotMath.AnglesTo(AimModel.EyeOf(me.Feet), strip)
			wantYaw, wantPitch = yaw, pitch
			aimTarget = strip
			aimDistance = distance
			fire = me.Ink > PAINT.MinInkToPaint
			hold, painting = fire, true
			repress = archetype == "Roller" -- flicks ink walls; a standing roller would only hold
		end
		wantMove = move.Magnitude > 0.1
		brain.Firing = false
	elseif (mode == "Fight" or mode == "Retreat") and targetId ~= nil and threatFeet ~= nil then
		local targetFeet = threatFeet :: Vector3
		brain.VelocityEstimate = AimModel.TrackVelocity(brain.VelocityEstimate, threatVelocity, profile.TrackingLag, dt)
		local distance = BotMath.HorizontalDistance(targetFeet, me.Feet)
		local lead = AimModel.LeadTime(archetype, distance, me.ProjectileSpeed)
		local point = AimModel.AimPoint(targetFeet, brain.VelocityEstimate, threatSquid, lead)
		local idealYaw, idealPitch, idealDistance = BotMath.AnglesTo(AimModel.EyeOf(me.Feet), point)
		aimDistance = idealDistance
		local errorYaw, errorPitch = AimModel.ErrorOffsets(brain.AimError, profile, now)
		wantYaw = idealYaw + errorYaw
		wantPitch = idealPitch + errorPitch
		if mode == "Fight" then
			fighting = true
			targetDistance = distance
			local preferred = me.PreferredRange
			if now >= brain.StrafeUntil then
				brain.StrafeUntil = now + BotMath.Uniform(rng, FIGHT.StrafeInterval)
				brain.Strafe = BotMath.RandomSign(rng)
				brain.StrafeAmplitude = BotMath.Uniform(rng, FIGHT.StrafeAmplitude)
			end
			brain.StrafeSmooth += (brain.Strafe * brain.StrafeAmplitude - brain.StrafeSmooth) * (1 - math.exp(-FIGHT.StrafeEaseRate * dt))
			local toTarget = Vector3.new(targetFeet.X - me.Feet.X, 0, targetFeet.Z - me.Feet.Z)
			local nx, nz = toTarget.X / math.max(distance, 0.01), toTarget.Z / math.max(distance, 0.01)
			local mx, mz = 0, 0
			following = false
			if distance > preferred + FIGHT.ApproachSlack and wantMove then
				mx, mz = move.X, move.Z
				following = true
			elseif distance < preferred - FIGHT.BackOffSlack and archetype ~= "Roller" then
				mx, mz = -nx, -nz
			end
			if not (archetype == "Charger" and (me.WeaponBusy or me.Held)) then -- no strafing while a charger charges
				mx += -nz * brain.StrafeSmooth * FIGHT.StrafeWeight
				mz += nx * brain.StrafeSmooth * FIGHT.StrafeWeight
			end
			if archetype == "Roller" and distance < FIGHT.RollerChargeDistance then
				mx, mz = nx, nz
				following = false
			end
			local length = math.sqrt(mx * mx + mz * mz)
			move = if length > 0.01 then Vector3.new(mx / length, 0, mz / length) else Vector3.zero

			-- Fire only when the ACTUAL aim is on the body (shots follow the visible aim). Chargers and
			-- splatlings keep charging while the target blinks out of sight; the release waits for the aim.
			local offset = AimModel.AimOffset(brain.Aim.Yaw, brain.Aim.Pitch, idealYaw, idealPitch)
			local aimed = offset < AimModel.FireTolerance(distance, brain.Firing)
			local inRange = fightTrigger(me, distance) and me.Ink > AIM.MinInkToFire
			local ready = Perception.ReactionReady(perception, now)
			brain.Firing = false
			if chargesUp(archetype) then
				hold = inRange and ready
			elseif archetype == "Roller" then
				hold = inRange and visible and ready -- press (flick), then keep rolling into the target
			end
			if visible and ready and aimed and inRange then
				fire = true
				hold = true
				brain.Firing = true
				if
					me.BombRules ~= nil
					and UtilityAI.BombWindow(distance, me.InkAmount, me.BombRules, now >= brain.BombReadyAt)
					and BotMath.Roll(rng, UtilityAI.BombRate(profile), dt)
				then
					intent.Bomb = targetFeet
					brain.BombReadyAt = now + BotMath.Uniform(rng, ACTIONS.BombCooldown)
					count(brain, "BombTries")
				end
			end
			-- Out of range with own ink underfoot: swim in (fast, hard to hit) instead of walking.
			if not (fire or hold) and not me.WeaponBusy and distance > me.Range * FIGHT.SwimInRange and me.OnOwnInk then
				squid = true
			end
			if archetype == "Dualies" then
				-- Dualies roll instead of hopping: while firing, when hit or an enemy is close, to a side.
				local close = me.DodgeDistance ~= nil and distance < (me.DodgeDistance :: number)
				if
					(fire or me.Held)
					and me.Grounded
					and now >= brain.DodgeReadyAt
					and (close or now - me.LastDamageAt < WEAPONS.DualiesRollHitWindow)
					and BotMath.Roll(rng, UtilityAI.DualiesRollRate(), dt)
					and not Navigator.NearWater(world.Graph, me.Feet, WEAPONS.DualiesRollWaterRadius)
				then
					local side = BotMath.RandomSign(rng)
					intent.Dodge = Vector3.new(-nz * side, 0, nx * side)
					brain.DodgeReadyAt = now + BotMath.Uniform(rng, WEAPONS.DualiesRollCooldown)
					count(brain, "Rolls")
				end
			elseif
				-- Dodge: a hop right after taking a hit.
				now - me.LastDamageAt < FIGHT.DodgeWindow
				and now >= brain.DodgeReadyAt
				and me.Grounded
				and archetype ~= "Charger"
				and BotMath.Roll(rng, UtilityAI.DodgeRate(), dt)
				and not Navigator.NearWater(world.Graph, me.Feet, FIGHT.DodgeWaterRadius)
			then
				jump = true
				brain.DodgeReadyAt = now + BotMath.Uniform(rng, FIGHT.DodgeCooldown)
				count(brain, "Dodges")
			end
			if me.SpecialReady and UtilityAI.SpecialUseful(me.SpecialRange, distance) then
				intent.Special = true
				intent.SpecialTarget = targetFeet
			end
		else
			-- Retreat: swim away through own ink, eyes on the threat (a flag carrier stays a kid); off
			-- own ink a kid runs faster than a dry squid.
			squid = not (plan ~= nil and plan.Carrying) and me.OnOwnInk
			brain.Firing = false
		end
	elseif mode == "Objective" and tactic ~= nil and targetId ~= nil and threatFeet ~= nil and visible and not chargesUp(archetype) then
		-- (Chat 45, CTF tuning) Follow the objective path (take / carry / return the flag, hunt the carrier, escort)
		-- and shoot the visible target on the way, as a player does: no strafing, kid form while the trigger is
		-- busy (a carrier always), the path move unchanged so the stuck recovery keeps working. Not chargers: a charge
		-- slows them to a crawl (measured: an Ink Sniper attacker charging at enemies on TidewaterPlaza's mid ramp
		-- stood within 3 studs for 31 s); they run their objective and leave the shooting to Fight mode.
		local targetFeet = threatFeet :: Vector3
		brain.VelocityEstimate = AimModel.TrackVelocity(brain.VelocityEstimate, threatVelocity, profile.TrackingLag, dt)
		local distance = BotMath.HorizontalDistance(targetFeet, me.Feet)
		local lead = AimModel.LeadTime(archetype, distance, me.ProjectileSpeed)
		local point = AimModel.AimPoint(targetFeet, brain.VelocityEstimate, threatSquid, lead)
		local idealYaw, idealPitch, idealDistance = BotMath.AnglesTo(AimModel.EyeOf(me.Feet), point)
		aimDistance = idealDistance
		local errorYaw, errorPitch = AimModel.ErrorOffsets(brain.AimError, profile, now)
		wantYaw = idealYaw + errorYaw
		wantPitch = idealPitch + errorPitch
		fighting = true
		targetDistance = distance
		local offset = AimModel.AimOffset(brain.Aim.Yaw, brain.Aim.Pitch, idealYaw, idealPitch)
		local aimed = offset < AimModel.FireTolerance(distance, brain.Firing)
		local inRange = fightTrigger(me, distance) and me.Ink > AIM.MinInkToFire
		local ready = Perception.ReactionReady(perception, now)
		brain.Firing = false
		hold = (chargesUp(archetype) or archetype == "Roller") and inRange and ready
		if ready and aimed and inRange then
			fire = true
			hold = true
			brain.Firing = true
			count(brain, "ObjectiveShots")
		end
		local carrying = plan ~= nil and plan.Carrying
		if
			not inRange
			and not (fire or hold or carrying)
			and not me.WeaponBusy
			and me.OnOwnInk
			and Navigator.PathRemaining(nav, me.Feet) > PAINT.SwimTravelDistance
		then
			squid = true -- the target is out of range: swim on through own ink
		end
	elseif mode == "Paint" or mode == "Objective" then
		-- Paint the way (INKWAVE paint mode); in Objective mode the path leads to the objective and a
		-- flag carrier never turns squid.
		local carrying = mode == "Objective" and plan ~= nil and plan.Carrying
		brain.Firing = false
		brain.Sweep += dt * (if archetype == "Charger" then PAINT.SweepRateCharger else PAINT.SweepRate)
		if archetype ~= "Roller" then
			wantYaw += math.sin(brain.Sweep) * PAINT.SweepAmplitude
		end
		wantPitch = PAINT.Pitch[archetype] or PAINT.Pitch.Shooter
		if now >= brain.NeedPaintAt and world.CanAffordOptional() then
			brain.NeedPaintAt = now + STEER.LookAheadInterval
			local ahead = me.Feet + BotMath.FlatDirectionOf(wantYaw) * PAINT.NeedPaintAhead
			local stats = world.RegionStats(ahead, PAINT.NeedPaintRadius, me.OwnerId)
			brain.NeedPaint = stats.Samples == 0 or stats.Own < PAINT.NeedPaintOwnBelow
		end
		-- INKWAVE paint triggers: rollers roll while moving, chargers charge to 70 % then pause,
		-- splatlings spin to 60 % then pause (the pauses are BotWeapon's), others fire while needed.
		if archetype == "Roller" then
			fire = me.Ink > WEAPONS.RollerPaintMinInk and brain.NeedPaint and wantMove
		elseif archetype == "Charger" then
			fire = brain.NeedPaint and me.Ink > WEAPONS.ChargerPaintMinInk
		elseif archetype == "Splatling" then
			fire = brain.NeedPaint and me.Ink > WEAPONS.SplatlingPaintMinInk
		else
			fire = brain.NeedPaint and me.Ink > PAINT.MinInkToPaint
		end
		hold, painting = fire, true
		-- Travel as a squid through own ink when not painting.
		if not fire and not me.Held and not carrying and Navigator.PathRemaining(nav, me.Feet) > PAINT.SwimTravelDistance and me.OnOwnInk then
			squid = true
		end
		if me.SpecialReady and BotMath.Roll(rng, UtilityAI.PaintSpecialRate(), dt) then
			local around = world.RegionStats(me.Feet, PAINT.SpecialRegionRadius, me.OwnerId)
			if around.Own < PAINT.SpecialOwnBelow then
				intent.Special = true
			end
		end
	elseif mode == "Refill" then
		brain.Firing = false
		local remaining = Navigator.PathRemaining(nav, me.Feet)
		squid = me.OnOwnInk or remaining > REFILL.SquidPathDistance
		if not me.OnOwnInk and remaining < REFILL.PuddleDistance and me.Ink > REFILL.PuddleMinInk then
			-- No ink here: paint a puddle to swim in.
			squid = false
			fire = true
			hold, painting = true, true
			repress = archetype == "Roller"
			wantPitch = REFILL.PuddlePitch
			aimDistance = AIM.RefillAimDistance
		end
	end

	-- Aim spring (stiff in fights and while inking a wall strip), and the point the aim ray designates.
	local omega, turnRate = AimModel.SpringFor(profile, fighting or aimTarget ~= nil)
	AimModel.StepSpring(brain.Aim, wantYaw, wantPitch, omega, turnRate, dt)
	local eye = AimModel.EyeOf(me.Feet)
	if aimTarget ~= nil then
		-- The actual aim ray at the target's distance (never the target itself).
		intent.AimPoint = AimModel.RayPoint(eye, brain.Aim.Yaw, brain.Aim.Pitch, aimDistance, nil)
	else
		local rayDistance = if fighting then aimDistance elseif mode == "Refill" then AIM.RefillAimDistance else AIM.PaintAimDistance
		intent.AimPoint = AimModel.RayPoint(eye, brain.Aim.Yaw, brain.Aim.Pitch, rayDistance, if fighting then nil else me.Feet.Y)
	end
	intent.AimYaw, intent.AimPitch = brain.Aim.Yaw, brain.Aim.Pitch

	-- Smoothed move command, edge guard.
	local command = Navigator.Smooth(nav, dt, move)
	if nav.MoveMagnitude > 0.05 and me.Grounded then
		local v = me.Velocity
		command = Navigator.EdgeGuard(world.Graph, me.Feet, math.sqrt(v.X * v.X + v.Z * v.Z), command)
	end

	-- Stuck recovery: hop -> skip a waypoint -> replan.
	local trying = Navigator.HasPath(nav) and following and not (archetype == "Charger" and me.WeaponBusy)
	if not trying then
		nav.NoProgress = 0
	end
	if nav.NoProgress > STEER.StuckHop and now >= brain.JumpReadyAt and me.Grounded and not Navigator.NearWater(world.Graph, me.Feet, STEER.StuckWaterRadius) then
		jump = true
		brain.JumpReadyAt = now + STEER.StuckHopCooldown
		count(brain, "StuckHops")
		-- Diagnostics: where the last few hops happened (and in which mode).
		table.insert(brain.StuckSpots, { Feet = me.Feet, Mode = mode, Squid = squid })
		if #brain.StuckSpots > 8 then
			table.remove(brain.StuckSpots, 1)
		end
	end
	if nav.NoProgress > STEER.StuckSkip then
		Navigator.SkipWaypoint(nav)
	end
	if nav.NoProgress > STEER.StuckReplan then
		nav.NoProgress = 0
		Navigator.Clear(nav)
		brain.GoalUntil = now
		brain.RepathAt = now
		count(brain, "StuckReplans")
	end
	if nav.NoProgress == 0 then
		nav.Skipped = false
	end
	if nav.NeedJump and now >= brain.JumpReadyAt and me.Grounded then
		jump = true
		brain.JumpReadyAt = now + STEER.JumpCooldown
		nav.NeedJump = false
	end

	intent.Move = command
	intent.Jump = jump
	-- Never a squid on or onto a grate: it would fall through (Chat 06B).
	intent.Squid = squid and not me.OnGrate and not Navigator.GrateAhead(nav)
	intent.Fire = fire
	intent.Hold = hold or fire
	intent.Painting = painting
	intent.Repress = repress
	intent.TargetDistance = targetDistance
	intent.FaceAim = fighting or fire or hold
	return intent
end

-- Dev/test hook: make `position` the next paint goal (climbs allowed) and keep it `hold` seconds.
function BotBrain.ForceGoal(brain: Brain, position: Vector3, hold: number)
	brain.ForcedGoal = position
	brain.ForcedHold = hold
	brain.NoClimbUntil = -math.huge
end

-- The goal teammates avoid crowding (paint mode), or nil.
function BotBrain.GetGoal(brain: Brain): Vector3?
	if brain.Utility.Mode ~= "Paint" then
		return nil
	end
	return brain.GoalPosition
end

return table.freeze(BotBrain)
