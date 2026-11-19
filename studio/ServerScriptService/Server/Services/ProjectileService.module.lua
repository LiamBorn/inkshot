--!strict
--[[
	ProjectileService — server-simulated projectiles and hitscans for weapons, bombs and specials:
	fixed-step ballistics (Shared/Weapons/Ballistics), world hits (Shared/Weapons/WorldQuery), logical
	hurtboxes (Shared/Weapons/Hurtbox) with lag compensation (HitHistory), and the declared effects
	(damage through DamageService:ApplyDamage, impact and trail paint through PaintService).

	Public API (CONTRACTS §6):
		:Spawn(spec: ProjectileSpec): number
		:Cancel(projectileId)
		:Hitscan(ownerId, origin, direction, maxDistance, radius, viewDelay?): HitResult?
		:GetHistoricalHitbox(combatantId, serverTime): (CFrame, Vector3)?
	Additive: ProjectileEvent: Signal<(projectileId, Simulator.Event)> (World/Combatant/Expired),
		:ApplyDamage(request): DamageResult?   -- DamageService:ApplyDamage (+ the spec sink), for splash/rolls
		:GetChestDistance(combatantId, point, fromTime, toTime): number?   -- muzzle validation
		:IsLineBlocked(from, to): boolean
		:GetActiveCount(), :GetStats(), :ResetStats(), :_SetDamageSink(sink?) (specs)

	Lag compensation: a projectile spawned with SpawnTime in the past (a player's ClientTime) is
	caught up to the present immediately; every hit test samples victims at (step time - ViewDelay),
	both capped by NetworkConfig.MaxLagCompensation, so the shooter hits what they saw.
	Wave H (Chat 32, hit-zone resolution): the zone of every combatant hit is resolved on the
	lag-compensated hurtbox (Simulator / Shared/Weapons/HitZones). A spec with `Zoned = true` (weapon
	rounds) scales its Damage by the zone (`ZoneMultipliers` = the weapon's Zones overrides) and tags the
	DamageRequest with the zone; `Falloff` scales it by the distance the round flew first. Hitscan results
	carry `Zone` (the caller applies it).
	(Chat 41) A new paint session (TurfGridService.SessionChanged: a match's Loading / Resetting reset, a map
	registration) ends every projectile still in flight: it was fired before that reset, so its impact,
	trail drips, hooks (blasts, flick drops) and damage must not land in the next match. Sessions never
	change inside a running match. Counted in GetStats().CancelledAtReset; `:_CancelInFlight(reason)` is
	what the signal calls (specs).
	(audit 2026-11-13, round 5: server_match#43) At most Validation.Weapon.MaxActiveProjectilesPerOwner (128) live projectiles per
	owner, far above normal play: a Spawn past it returns 0 and spawns nothing (GetStats().Capped; a warning at most once a
	second per owner). Pierce: no hook asks for it today; one that does must re-test the rest of the step's segment against
	the world first (a pierced combatant's step could pass a wall).
	Owner: Chat 07.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local Ballistics = require(ReplicatedStorage.Shared.Weapons.Ballistics)
local HitZones = require(ReplicatedStorage.Shared.Weapons.HitZones)
local Hurtbox = require(ReplicatedStorage.Shared.Weapons.Hurtbox)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local WorldQuery = require(ReplicatedStorage.Shared.Weapons.WorldQuery)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local CharacterService = require(script.Parent.CharacterService)
local DamageService = require(script.Parent.DamageService)
local PaintService = require(script.Parent.PaintService)
local TeamService = require(script.Parent.TeamService)
local TurfGridService = require(script.Parent.TurfGridService)
local HitHistory = require(script.HitHistory)
local Simulator = require(script.Simulator)

type CombatantId = Core.CombatantId
type DamageRequest = Combat.DamageRequest
type DamageResult = Combat.DamageResult
type PaintSourceKind = PaintTypes.PaintSourceKind
type SplatSpec = PaintTypes.SplatSpec

export type ImpactPaint = {
	Radius: number,
	JitterMin: number?,
	JitterMax: number?,
	Stretch: number?,
	Kind: PaintSourceKind?, -- default "Weapon"
}

export type TrailPaint = {
	Radius: number,
	Every: number, -- studs of flight between drips
	First: number?, -- studs before the first drip (default Every)
	JitterMin: number?,
	JitterMax: number?,
	ProbeDistance: number?, -- how far below the round a drip may land (default Framework.TrailProbeDistance)
	Kind: PaintSourceKind?, -- default "Trail"
}

-- A live projectile as seen by behaviour hooks (they may change Sim.State to bounce, or read Spec.Data).
export type ActiveProjectile = {
	Id: number,
	Spec: ProjectileSpec,
	Sim: Simulator.Projectile,
	PaintOwnerId: number,
}

export type WorldImpact = {
	Position: Vector3,
	Normal: Vector3,
	Direction: Vector3,
	Instance: Instance?,
}

export type ProjectileSpec = {
	OwnerId: CombatantId, -- attacker (damage credit, paint, hostility)
	Origin: Vector3,
	Velocity: Vector3,
	Params: Ballistics.Params, -- StraightTime, Gravity, Drag, Lifetime
	Radius: number?, -- added to victims' hurtbox radius (default 0)
	SpawnTime: number?, -- server time the projectile left (default now; clamped to MaxLagCompensation)
	ViewDelay: number?, -- victims sampled this far in the past (default 0; clamped to MaxLagCompensation)
	Seed: number?, -- deterministic paint jitter
	PaintOwnerId: number?, -- default: the owner's PaintOwnerId at spawn
	HitCombatants: boolean?, -- default true
	HitWorld: boolean?, -- default true
	Damage: number?, -- direct damage on a combatant hit (DamageService:ApplyDamage)
	DamageTags: { string }?,
	-- Wave H (Chat 32): direct damage scaled by the victim's hit zone (Head / Body / Limb) and tagged
	-- with it; ZoneMultipliers overrides the framework multipliers (the weapon's `Zones`); Falloff scales
	-- the damage by the distance the round flew before the zone (the weapon's `Falloff`).
	Zoned: boolean?,
	ZoneMultipliers: { [string]: number }?,
	Falloff: WeaponData.FalloffParams?,
	SourceKind: Combat.DamageSourceKind?, -- default "Weapon"
	WeaponId: string?,
	SubWeaponId: string?,
	SpecialId: string?,
	ImpactPaint: ImpactPaint?, -- splat where the round meets the world
	TrailPaint: TrailPaint?, -- drips under the round while it flies
	-- Behaviour hooks (return true from a hit hook to keep the projectile flying).
	OnHitCombatant: ((projectile: ActiveProjectile, victimId: CombatantId, position: Vector3) -> boolean?)?,
	OnHitWorld: ((projectile: ActiveProjectile, impact: WorldImpact) -> boolean?)?,
	OnExpire: ((projectile: ActiveProjectile, reason: string) -> ())?,
	Data: any?,
}

export type HitResult = {
	Position: Vector3,
	Normal: Vector3?,
	Distance: number,
	CombatantId: CombatantId?,
	Instance: Instance?,
	Zone: Combat.HitZone?, -- wave H: the hit zone of a combatant hit (Shared/Weapons/HitZones)
}

export type Stats = {
	Spawned: number,
	HitWorld: number,
	HitCombatant: number,
	Expired: number,
	TrailDrips: number,
	PaintCalls: number,
	PaintClaimedCells: number,
	DamageRequests: number,
	Hitscans: number,
	CancelledAtReset: number, -- (Chat 41) in flight when the paint session changed: dropped unpainted
	Capped: number, -- (audit 2026-11-13, round 5: server_match#43) spawns refused at the per-owner cap
}

local FRAMEWORK = WeaponData.Framework
local STEP = FRAMEWORK.SimulationStep
local MAX_LAG = NetworkConfig.MaxLagCompensation
local CATCH_UP_STEPS = math.ceil(MAX_LAG / STEP) + 2
local TARGET_MOVE_SLACK = 20 -- studs a victim may have moved between its latest and its rewound sample
local QUERY_REFRESH_INTERVAL = 1

local log = Log.new("ProjectileService")

local ProjectileService = {
	Name = "ProjectileService",
	Dependencies = { "PaintService", "DamageService", "CharacterService", "TeamService", "TurfGridService" },

	ProjectileEvent = Signal.new() :: Signal.Signal<number, Simulator.Event>,
}

local maid = Maid.new()
local history = HitHistory.new(require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon.HistoryDuration) -- (audit 2026-11-12, D4 / shared#3) server only
local query: WorldQuery.Query? = nil
local queryDirty = true
local queryAge = 0
-- Specs only: a fake DamageService (nil = the real one).
export type DamageSink = (request: DamageRequest) -> DamageResult?
local damageSink: DamageSink? = nil

local active: { ActiveProjectile } = {}
local byId: { [number]: ActiveProjectile } = {}
local rngs: { [number]: Random } = {}
local trackedIds: { CombatantId } = {} -- combatants with a hurtbox this frame
local nextId = 0
-- (audit 2026-11-13, round 5: server_match#43) live projectiles per owner (kept with `active`), the cap's spec override, and when each
-- owner was last warned about the cap
local VALIDATION_WEAPON = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon
local activeByOwner: { [CombatantId]: number } = {}
local capOverride: number? = nil
local cappedWarnAt: { [CombatantId]: number } = {}
local stats: Stats

local function freshStats(): Stats
	return {
		Spawned = 0,
		HitWorld = 0,
		HitCombatant = 0,
		Expired = 0,
		TrailDrips = 0,
		PaintCalls = 0,
		PaintClaimedCells = 0,
		DamageRequests = 0,
		Hitscans = 0,
		CancelledAtReset = 0,
		Capped = 0,
	}
end
stats = freshStats()

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function getQuery(): WorldQuery.Query
	local current = query
	if current == nil then
		local created = WorldQuery.new()
		query = created
		queryDirty = false
		return created
	end
	if queryDirty then
		current:Refresh()
		queryDirty = false
	end
	return current
end

------------------------------------------------------------------------------------------------
-- History and targets
------------------------------------------------------------------------------------------------

local function recordHistory(time: number)
	table.clear(trackedIds)
	for _, combatant in CharacterService:GetCombatants() do
		local root = CharacterService:GetRootPart(combatant.Id)
		if root ~= nil then
			table.insert(trackedIds, combatant.Id)
			local stateId = CharacterService:GetState(combatant.Id)
			local info = CharacterState.GetInfo(stateId)
			history:Record(
				combatant.Id,
				time,
				ShotMath.GetFeet(root.Position),
				Hurtbox.GetHeight(info.Form == "Squid"),
				info.Alive
			)
		end
	end
end

local function canHit(ownerId: CombatantId, victimId: CombatantId): boolean
	if ownerId == victimId or CharacterService:GetCombatant(victimId) == nil then
		return false
	end
	local ok, allowed = pcall(TeamService.CanDamage, TeamService, ownerId, victimId)
	return ok and allowed == true
end

local function collectTargets(ownerId: CombatantId, time: number, center: Vector3, reach: number): { Simulator.Target }
	local targets: { Simulator.Target } = {}
	local window = reach + TARGET_MOVE_SLACK
	for _, id in trackedIds do
		local latest = history:GetLatest(id)
		if
			latest ~= nil
			and math.abs(latest.Feet.X - center.X) <= window
			and math.abs(latest.Feet.Z - center.Z) <= window
			and canHit(ownerId, id)
		then
			local sample = history:Sample(id, time)
			if sample ~= nil and sample.Alive then
				table.insert(targets, { CombatantId = id, Feet = sample.Feet, Height = sample.Height })
			end
		end
	end
	return targets
end

local WORLD: Simulator.World = {
	Raycast = function(origin: Vector3, displacement: Vector3): Simulator.WorldHit?
		return getQuery():Cast(origin, displacement)
	end,
	GetTargets = function(projectile: Simulator.Projectile, time: number, center: Vector3, reach: number)
		return collectTargets(projectile.OwnerId, time, center, reach)
	end,
}

------------------------------------------------------------------------------------------------
-- Effects
------------------------------------------------------------------------------------------------

local function rngFor(projectile: ActiveProjectile): Random
	local existing: Random? = rngs[projectile.Id]
	if existing ~= nil then
		return existing
	end
	local seed = projectile.Spec.Seed
	local rng = if seed ~= nil then Random.new(ShotMath.MixSeed(seed, 1)) else Random.new()
	rngs[projectile.Id] = rng
	return rng
end

local function jitter(rng: Random, low: number?, high: number?): number
	local a = low or 1
	local b = high or a
	if b <= a then
		return a
	end
	return rng:NextNumber(a, b)
end

local function paint(projectile: ActiveProjectile, kind: PaintSourceKind, splat: SplatSpec)
	if projectile.PaintOwnerId <= 0 then
		return
	end
	local ok, result = pcall(PaintService.Paint, PaintService, {
		OwnerId = projectile.PaintOwnerId,
		CombatantId = projectile.Spec.OwnerId,
		Kind = kind,
	}, splat)
	stats.PaintCalls += 1
	if ok then
		stats.PaintClaimedCells += (result :: any).CellsClaimed or 0
	else
		log:Error("PaintService:Paint failed for projectile %d: %s", projectile.Id, tostring(result))
	end
end

local function paintImpact(projectile: ActiveProjectile, event: Simulator.Event)
	local impact = projectile.Spec.ImpactPaint
	if impact == nil then
		return
	end
	local normal = event.Normal or Vector3.yAxis
	local rng = rngFor(projectile)
	paint(projectile, impact.Kind or "Weapon", {
		Position = event.Position + normal * FRAMEWORK.ImpactNormalOffset,
		Radius = impact.Radius * jitter(rng, impact.JitterMin, impact.JitterMax),
		Normal = normal,
		Direction = event.Direction,
		Stretch = impact.Stretch or 0,
	})
end

local function paintTrail(projectile: ActiveProjectile, event: Simulator.Event)
	local trail = projectile.Spec.TrailPaint
	if trail == nil then
		return
	end
	local probe = trail.ProbeDistance or FRAMEWORK.TrailProbeDistance
	local hit = getQuery():Cast(event.Position, Vector3.new(0, -probe, 0))
	if hit == nil then
		return
	end
	stats.TrailDrips += 1
	local rng = rngFor(projectile)
	paint(projectile, trail.Kind or "Trail", {
		Position = hit.Position + hit.Normal * FRAMEWORK.ImpactNormalOffset,
		Radius = trail.Radius * jitter(rng, trail.JitterMin, trail.JitterMax),
		Normal = hit.Normal,
	})
end

-- Weapon damage goes through here so specs can observe it; the real target is DamageService.
function ProjectileService:ApplyDamage(request: DamageRequest): DamageResult?
	stats.DamageRequests += 1
	local sink = damageSink
	if sink ~= nil then
		return sink(request)
	end
	return DamageService:ApplyDamage(request)
end

-- Wave H (Chat 32): a round's damage after its distance falloff and the victim's hit zone.
function ProjectileService.ResolveRoundDamage(spec: ProjectileSpec, travelled: number, zone: Combat.HitZone?): (number, { string }?)
	local amount = spec.Damage or 0
	if amount <= 0 then
		return 0, spec.DamageTags
	end
	local falloff = spec.Falloff
	if falloff ~= nil then
		amount *= HitZones.Falloff({ Falloff = falloff }, travelled)
	end
	if spec.Zoned == true and zone ~= nil then
		return HitZones.Apply(amount, zone, { Zones = spec.ZoneMultipliers }), HitZones.Tags(spec.DamageTags, zone)
	end
	if falloff ~= nil then
		amount = math.max(1, math.floor(amount + 0.5))
	end
	return amount, spec.DamageTags
end

local function damageVictim(projectile: ActiveProjectile, victimId: CombatantId, zone: Combat.HitZone?)
	local spec = projectile.Spec
	if spec.Damage == nil or spec.Damage <= 0 then
		return
	end
	local amount, tags = ProjectileService.ResolveRoundDamage(spec, projectile.Sim.Travelled, zone)
	local request: DamageRequest = {
		VictimId = victimId,
		AttackerId = spec.OwnerId,
		Amount = amount,
		SourceKind = spec.SourceKind or "Weapon",
		WeaponId = spec.WeaponId,
		SubWeaponId = spec.SubWeaponId,
		SpecialId = spec.SpecialId,
		SourcePosition = spec.Origin,
		Tags = tags,
	}
	-- Contained: one bad request must not stall every projectile in flight this frame.
	local ok, problem = pcall(ProjectileService.ApplyDamage, ProjectileService, request)
	if not ok then
		log:Error("DamageService:ApplyDamage failed for projectile %d: %s", projectile.Id, tostring(problem))
	end
end

local function callHook(name: string, fn: any, ...: any): any
	local ok, result = pcall(fn, ...)
	if not ok then
		log:Error("projectile %s hook failed: %s", name, tostring(result))
		return nil
	end
	return result
end

local function handleEvent(projectile: ActiveProjectile, event: Simulator.Event)
	local spec = projectile.Spec
	local kind = event.Kind
	if kind == "Trail" then
		paintTrail(projectile, event)
		return
	end
	if kind == "Combatant" then
		stats.HitCombatant += 1
		local victimId = event.CombatantId :: number
		damageVictim(projectile, victimId, event.Zone)
		if spec.OnHitCombatant ~= nil and callHook("OnHitCombatant", spec.OnHitCombatant, projectile, victimId, event.Position) == true then
			projectile.Sim.Ignore[victimId] = true
			projectile.Sim.Alive = true
		end
	elseif kind == "World" then
		stats.HitWorld += 1
		local keepFlying = false
		if spec.OnHitWorld ~= nil then
			keepFlying = callHook("OnHitWorld", spec.OnHitWorld, projectile, {
				Position = event.Position,
				Normal = event.Normal or Vector3.yAxis,
				Direction = event.Direction or Vector3.zero,
				Instance = event.Instance,
			}) == true
		end
		if keepFlying then
			projectile.Sim.Alive = true
		else
			paintImpact(projectile, event)
		end
	elseif kind == "Expired" then
		stats.Expired += 1
		if spec.OnExpire ~= nil then
			callHook("OnExpire", spec.OnExpire, projectile, event.Reason or "Lifetime")
		end
	end
	ProjectileService.ProjectileEvent:Fire(projectile.Id, event)
end

-- Steps `projectile` up to `time` (at most `maxSteps` fixed steps). Returns Alive.
local function advance(projectile: ActiveProjectile, time: number, maxSteps: number): boolean
	local sim = projectile.Sim
	local steps = 0
	-- Per call (not module-wide): hooks may spawn projectiles, which advance re-entrantly.
	local stepEvents: { Simulator.Event } = {}
	while sim.Alive and sim.SimTime + STEP <= time + 1e-9 and steps < maxSteps do
		steps += 1
		table.clear(stepEvents)
		Simulator.Step(sim, WORLD, STEP, stepEvents)
		for _, event in stepEvents do
			handleEvent(projectile, event)
		end
	end
	return sim.Alive
end

local function removeAt(index: number)
	local projectile = active[index]
	-- (audit 2026-11-13, round 5: server_match#43) the owner's live count
	local owner = projectile.Sim.OwnerId
	local left = (activeByOwner[owner] or 1) - 1
	activeByOwner[owner] = if left > 0 then left else nil
	local last = #active
	active[index] = active[last]
	active[last] = nil
	byId[projectile.Id] = nil
	rngs[projectile.Id] = nil
end

local function stepAll(time: number)
	local index = 1
	while index <= #active do
		local projectile = active[index]
		if projectile.Sim.Alive then
			advance(projectile, time, FRAMEWORK.MaxStepsPerFrame)
		end
		if projectile.Sim.Alive then
			index += 1
		else
			removeAt(index)
		end
	end
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

--[[
	(Chat 41) Ends every projectile in flight (no impact, drips, hooks or damage any more): the paint session
	changed under it (TurfGridService.SessionChanged), so it belongs to the match / map before the reset.
	Returns how many were cancelled.
]]
function ProjectileService:_CancelInFlight(reason: string?): number
	local cancelled = 0
	for _, projectile in active do
		if projectile.Sim.Alive then
			projectile.Sim.Alive = false
			cancelled += 1
		end
	end
	if cancelled > 0 then
		stats.CancelledAtReset += cancelled
		log:Debug("paint session changed (%s): %d projectile(s) in flight dropped", tostring(reason), cancelled)
	end
	return cancelled
end

function ProjectileService:Init()
	maid:Add(CharacterService.CharacterSpawned:Connect(function()
		queryDirty = true
	end))
	-- (Chat 41) a reset / new map: what is still flying was fired before it
	maid:Add(TurfGridService.SessionChanged:Connect(function(_session: number, reason: string)
		ProjectileService:_CancelInFlight(reason)
	end))
	maid:Add(CharacterService.CharacterRemoving:Connect(function()
		queryDirty = true
	end))
	maid:Add(CharacterService.CombatantRemoving:Connect(function(combatant)
		history:Remove(combatant.Id)
		for _, projectile in active do
			if projectile.Spec.OwnerId == combatant.Id then
				projectile.Sim.Alive = false
			end
		end
	end))
end

function ProjectileService:Start()
	maid:Add(RunService.Heartbeat:Connect(PerfProbe.Wrap("ProjectileService", function(dt: number)
		local time = now()
		recordHistory(time)
		queryAge += dt
		if queryAge >= QUERY_REFRESH_INTERVAL then
			queryAge = 0
			queryDirty = true
		end
		stepAll(time)
	end)))
end

function ProjectileService:Stop()
	maid:Cleanup()
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

local function checkVector(value: any, label: string)
	if not MathUtil.isFiniteVector3(value) or (value :: Vector3).Magnitude > NetworkConfig.MaxVectorMagnitude then
		error(string.format("ProjectileService:Spawn: %s must be a finite Vector3", label), 3)
	end
end

local function checkParams(params: any)
	if type(params) ~= "table" then
		error("ProjectileService:Spawn: spec.Params must be a Ballistics.Params table", 3)
	end
	for _, key in { "StraightTime", "Gravity", "Drag" } do
		local value = params[key]
		if type(value) ~= "number" or value ~= value or value < 0 then
			error(string.format("ProjectileService:Spawn: spec.Params.%s must be a number >= 0", key), 3)
		end
	end
	local lifetime = params.Lifetime
	if type(lifetime) ~= "number" or not (lifetime > 0) or lifetime == math.huge then
		error("ProjectileService:Spawn: spec.Params.Lifetime must be a finite number > 0", 3)
	end
end

local function ownerPaintId(ownerId: CombatantId): number
	local combatant = CharacterService:GetCombatant(ownerId)
	return if combatant ~= nil then combatant.PaintOwnerId else 0
end

function ProjectileService:Spawn(spec: ProjectileSpec): number
	if type(spec) ~= "table" then
		error("ProjectileService:Spawn: spec must be a ProjectileSpec table", 2)
	end
	if type(spec.OwnerId) ~= "number" then
		error("ProjectileService:Spawn: spec.OwnerId must be a CombatantId", 2)
	end
	checkVector(spec.Origin, "spec.Origin")
	checkVector(spec.Velocity, "spec.Velocity")
	checkParams(spec.Params)
	local radius = spec.Radius or 0
	if type(radius) ~= "number" or radius ~= radius or radius < 0 then
		error("ProjectileService:Spawn: spec.Radius must be a number >= 0", 2)
	end
	local trail = spec.TrailPaint
	if trail ~= nil and (type(trail.Every) ~= "number" or not (trail.Every > 0)) then
		error("ProjectileService:Spawn: spec.TrailPaint.Every must be a number > 0", 2)
	end

	-- (audit 2026-11-13, round 5: server_match#43) the per-owner cap: past it nothing spawns (0)
	local cap = if capOverride ~= nil then capOverride else VALIDATION_WEAPON.MaxActiveProjectilesPerOwner
	if (activeByOwner[spec.OwnerId] or 0) >= cap then
		stats.Capped += 1
		local clock = os.clock()
		if clock - (cappedWarnAt[spec.OwnerId] or -math.huge) >= 1 then
			cappedWarnAt[spec.OwnerId] = clock
			log:Warn("combatant %d is at the cap of %d live projectiles: a spawn was refused", spec.OwnerId, cap)
		end
		return 0
	end
	local time = now()
	local spawnTime = math.clamp(if type(spec.SpawnTime) == "number" then spec.SpawnTime else time, time - MAX_LAG, time)
	local viewDelay = math.clamp(if type(spec.ViewDelay) == "number" then spec.ViewDelay else 0, 0, MAX_LAG)
	nextId += 1
	local sim: Simulator.Projectile = {
		Id = nextId,
		OwnerId = spec.OwnerId,
		State = Ballistics.newState(spec.Origin, spec.Velocity),
		Params = spec.Params,
		Radius = radius,
		SimTime = spawnTime,
		ViewDelay = viewDelay,
		HitCombatants = spec.HitCombatants ~= false,
		HitWorld = spec.HitWorld ~= false,
		TrailEvery = if trail ~= nil then trail.Every else nil,
		TrailCounter = if trail ~= nil then -math.max(0, (trail.First or trail.Every) - trail.Every) else 0,
		Travelled = 0,
		Ignore = {},
		Alive = true,
	}
	local projectile: ActiveProjectile = {
		Id = nextId,
		Spec = spec,
		Sim = sim,
		PaintOwnerId = if type(spec.PaintOwnerId) == "number" then spec.PaintOwnerId else ownerPaintId(spec.OwnerId),
	}
	stats.Spawned += 1
	table.insert(active, projectile)
	byId[nextId] = projectile
	activeByOwner[spec.OwnerId] = (activeByOwner[spec.OwnerId] or 0) + 1 -- (audit 2026-11-13, round 5: server_match#43)
	-- Catch up to the present: the round left at spawnTime (lag compensation).
	advance(projectile, time, CATCH_UP_STEPS)
	return nextId
end

function ProjectileService:Cancel(projectileId: number)
	local projectile = byId[projectileId]
	if projectile ~= nil then
		projectile.Sim.Alive = false
	end
end

function ProjectileService:IsActive(projectileId: number): boolean
	local projectile = byId[projectileId]
	return projectile ~= nil and projectile.Sim.Alive
end

--[[
	Instant ray (chargers, specials). `radius` is added to the victims' hurtbox radius like a
	projectile's Radius. Walls stop the ray; the nearest hostile hurtbox before the wall wins.
	`viewDelay` rewinds victims (lag compensation, clamped to MaxLagCompensation).
]]
function ProjectileService:Hitscan(
	ownerId: CombatantId,
	origin: Vector3,
	direction: Vector3,
	maxDistance: number,
	radius: number,
	viewDelay: number?
): HitResult?
	if type(ownerId) ~= "number" then
		error("ProjectileService:Hitscan: ownerId must be a CombatantId", 2)
	end
	if not MathUtil.isFiniteVector3(origin) or not MathUtil.isFiniteVector3(direction) or direction.Magnitude < 1e-6 then
		error("ProjectileService:Hitscan: origin and direction must be finite Vector3s (direction non-zero)", 2)
	end
	if type(maxDistance) ~= "number" or not (maxDistance > 0) or maxDistance == math.huge then
		error("ProjectileService:Hitscan: maxDistance must be a finite number > 0", 2)
	end
	if type(radius) ~= "number" or radius ~= radius or radius < 0 then
		error("ProjectileService:Hitscan: radius must be a number >= 0", 2)
	end
	stats.Hitscans += 1
	local unit = direction.Unit
	local worldHit = getQuery():Cast(origin, unit * maxDistance)
	local length = if worldHit ~= nil then maxDistance * worldHit.Fraction else maxDistance
	local segmentEnd = origin + unit * length
	local rewind = math.clamp(viewDelay or 0, 0, MAX_LAG)
	local best: Simulator.Target? = nil
	local bestFraction = math.huge
	for _, target in collectTargets(ownerId, now() - rewind, (origin + segmentEnd) / 2, length / 2 + FRAMEWORK.ActorBroadphase) do
		local fraction = Hurtbox.TestSegment(origin, segmentEnd, target.Feet, target.Height, radius)
		if fraction ~= nil and fraction < bestFraction then
			best = target
			bestFraction = fraction
		end
	end
	if best ~= nil then
		local target = best :: Simulator.Target
		return {
			Position = origin + unit * (length * bestFraction),
			Normal = nil,
			Distance = length * bestFraction,
			CombatantId = target.CombatantId,
			Instance = nil,
			Zone = (HitZones.ForSegment(origin, segmentEnd, target.Feet, target.Height)),
		}
	end
	if worldHit ~= nil then
		return {
			Position = worldHit.Position,
			Normal = worldHit.Normal,
			Distance = length,
			CombatantId = nil,
			Instance = worldHit.Instance,
		}
	end
	return nil
end

function ProjectileService:GetHistoricalHitbox(combatantId: CombatantId, serverTime: number): (CFrame?, Vector3?)
	if type(serverTime) ~= "number" or serverTime ~= serverTime then
		error("ProjectileService:GetHistoricalHitbox: serverTime must be a number", 2)
	end
	local sample = history:Sample(combatantId, serverTime)
	if sample == nil then
		return nil, nil
	end
	return Hurtbox.ToBox(sample.Feet, sample.Height)
end

-- Smallest distance from `point` to the combatant's (kid) chest over [fromTime, toTime].
function ProjectileService:GetChestDistance(combatantId: CombatantId, point: Vector3, fromTime: number, toTime: number): number?
	return history:MinChestDistance(combatantId, point, fromTime, toTime, FRAMEWORK.ChestHeightKid)
end

function ProjectileService:GetHistorySample(combatantId: CombatantId, serverTime: number): HitHistory.Sample?
	return history:Sample(combatantId, serverTime)
end

--[[
	Chat 24B (W1, muzzle validation): the combatant's (kid) chest over [fromTime, toTime] that minimises
	`score(chest)`, with that score; nil without history.
]]
function ProjectileService:FindChest(
	combatantId: CombatantId,
	fromTime: number,
	toTime: number,
	score: (chest: Vector3) -> number
): (number?, Vector3?)
	local lift = Vector3.new(0, FRAMEWORK.ChestHeightKid, 0)
	local best, feet = history:BestFeet(combatantId, fromTime, toTime, function(sampleFeet: Vector3): number
		return score(sampleFeet + lift)
	end)
	if best == nil or feet == nil then
		return nil, nil
	end
	return best, feet + lift
end

-- Chat 24B (W1): the server-observed feet velocity over the `span` seconds before `serverTime`, or nil.
function ProjectileService:GetObservedVelocity(combatantId: CombatantId, serverTime: number, span: number): Vector3?
	local newest = history:Sample(combatantId, serverTime)
	local oldest = history:Sample(combatantId, serverTime - span)
	if newest == nil or oldest == nil or not (span > 0) then
		return nil
	end
	return (newest.Feet - oldest.Feet) / span
end

function ProjectileService:IsLineBlocked(from: Vector3, to: Vector3): boolean
	return getQuery():IsBlocked(from, to)
end

function ProjectileService:GetActiveCount(): number
	return #active
end

-- (audit 2026-11-13, round 5: server_match#43) live projectiles of one owner (the cap counts these)
function ProjectileService:GetActiveCountFor(ownerId: CombatantId): number
	return activeByOwner[ownerId] or 0
end

-- (audit 2026-11-13, round 5: server_match#43) Specs only: the per-owner cap instead of the config (nil restores it).
function ProjectileService:_SetMaxActivePerOwner(cap: number?)
	assert(RunService:IsStudio(), "ProjectileService:_SetMaxActivePerOwner is a spec hook (Studio only)")
	capOverride = cap
end

-- (audit 2026-11-13, round 5: server_match#43) Specs only: one step of every live projectile up to `time` (Edit mode has no Heartbeat).
function ProjectileService:_StepForSpec(time: number)
	assert(RunService:IsStudio(), "ProjectileService:_StepForSpec is a spec hook (Studio only)")
	stepAll(time)
end

function ProjectileService:GetStats(): Stats
	return table.clone(stats)
end

function ProjectileService:ResetStats()
	stats = freshStats()
end

-- Specs only: route damage to a fake DamageService (nil restores the real one).
function ProjectileService:_SetDamageSink(sink: DamageSink?)
	assert(RunService:IsStudio(), "ProjectileService:_SetDamageSink is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
	damageSink = sink
end

return ProjectileService
