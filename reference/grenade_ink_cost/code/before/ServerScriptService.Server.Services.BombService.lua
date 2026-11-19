--!strict
--[[
	BombService — sub weapons (the Ink Grenade): validates throws from players (RequestThrowBomb) and
	bots (the same SubmitThrow), simulates the bombs on the server (arc, bounce, roll, fuse; shared
	Shared/Weapons/Subs/BombSim at the fixed 1/60 s step), and resolves explosions: paint through
	PaintService (credited to the thrower, charges its special gauge), damage with falloff and line of
	sight through DamageService. Clients get BombEvent (Thrown / Bounced / Exploded / Removed) and draw
	the bombs with the same simulation.

	Public API (CONTRACTS §6):
		:SubmitThrow(combatantId, request: BombThrowRequest): (boolean, string?)   -- remotes AND bots
	Additive:
		BombEvent: Signal<(NetTypes.BombEvent)>        -- every event also sent to clients
		ThrowRejected: Signal<(CombatantId, reason)>
		:GetThrowOrigin(combatantId, subWeaponId?): Vector3?   -- the server spawn point (bots' Origin)
		:GetThrowSequence(combatantId): number
		:GetActiveBombs(): { BombInfo }
		:Clear(reason?)                                  -- removes every live bomb (no blast)
		:GetStats() / :ResetStats()
		:GetGrenadesLeft(combatantId): number?          -- throws left this life (nil = no limit)
		spec-only :_SetThrowSequence(id, seq), :_SetDamageSink(sink?), :_SetLimitEnforced(on?)

	Throw pipeline (the first failure rejects; security category when reported):
	schema (Malformed, Bomb.Malformed) -> combatant (NoCombatant) -> Seq (Duplicate / SequenceJump,
	Bomb.Sequence) -> the equipped sub (record SubWeaponId) and a known SubWeaponConfig entry
	(NotEquipped, Bomb.NotEquipped) -> clock skew (ClockSkew, Bomb.ClockSkew) -> match phase controls
	lock (ControlsLocked) -> mode WeaponRules.AllowSubWeapons (Disabled) -> alive in a CanThrowBomb
	(kid) state (CannotThrow) -> live bombs cap (TooManyBombs) -> spacing (Rate, Bomb.Rate) -> origin
	vs the thrower's history (Origin, Bomb.Origin; an origin inside geometry falls back to the
	server's spawn point) -> throws left this life (NoGrenades, no security report) -> ink via
	CharacterService:TryConsumeInk (NoInk) -> spawn.
	(grenade limit, 2026-10-10, user request) Throws per life: SubWeaponConfig.Subs.<Id>.PerLife (2 for the Ink
	Grenade), refilled on every spawn (CharacterService.CharacterSpawned) and replicated as the record attribute
	GrenadesLeft (nil = no limit). Counted and enforced only while a match is live (MatchPhases.IsLive), like
	SpecialService's lock; spec hook _SetLimitEnforced. :GetGrenadesLeft(id).
	Lag compensation: a player's bomb starts at clamp(ClientTime, now - MaxLagCompensation, now) and
	is caught up at once; bots start now.
	Security (Chat 24B, SECURITY.md §4): the inherited thrower velocity is capped by the thrower's
	movement envelope (MovementValidationService:GetSpeedEnvelope; B1 — the client-replicated velocity
	is a claim), and the origin history window starts at max(ClientTime, now - MaxLagCompensation)
	(B2 — a ClientTime up to 1 s old searched 1 s of history).
	Late joiners (Chat 25): the Thrown / Bounced events of bombs still in flight are replayed to a
	client when it sends ClientReady (Shared/Networking/LateJoinReplay).
	Owner: Chat 11.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local LateJoinReplay = require(ReplicatedStorage.Shared.Networking.LateJoinReplay)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local WorldQuery = require(ReplicatedStorage.Shared.Weapons.WorldQuery)
local BlastMath = require(ReplicatedStorage.Shared.Weapons.Subs.BlastMath)
local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)
local RequestGate = require(ReplicatedStorage.Shared.Weapons.Subs.RequestGate)
local ThrowMath = require(ReplicatedStorage.Shared.Weapons.Subs.ThrowMath)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local CharacterService = require(script.Parent.CharacterService)
local DamageService = require(script.Parent.DamageService)
local ModeService = require(script.Parent.ModeService)
local MovementValidationService = require(script.Parent.MovementValidationService)
local PaintService = require(script.Parent.PaintService)
local ProjectileService = require(script.Parent.ProjectileService)
local SecurityService = require(script.Parent.SecurityService)
local TeamService = require(script.Parent.TeamService)

type CombatantId = Core.CombatantId
type BombThrowRequest = NetTypes.BombThrowRequest
type BombEventPayload = NetTypes.BombEvent
type DamageRequest = Combat.DamageRequest
type DamageResult = Combat.DamageResult
type Signal<T...> = Core.Signal<T...>

export type Bomb = {
	Id: number,
	OwnerId: CombatantId,
	SubWeaponId: string,
	PaintOwnerId: number,
	Definition: any,
	Params: BombSim.Params,
	State: BombSim.State,
	SimTime: number, -- server time of State
	FuseEndsAt: number?,
	BounceEvents: number,
	Seed: number,
}

export type BombInfo = {
	Id: number,
	OwnerId: CombatantId,
	SubWeaponId: string,
	Position: Vector3,
	Velocity: Vector3,
	Armed: boolean,
	FuseEndsAt: number?,
	Age: number,
}

export type Stats = {
	Thrown: number,
	Rejected: { [string]: number },
	Exploded: number,
	Lost: number,
	Expired: number,
	Removed: number,
	DamageRequests: number,
	DamageApplied: number,
	PaintCalls: number,
	PaintClaimedCells: number,
	EventsSent: number,
}

export type DamageSink = (request: DamageRequest) -> DamageResult?

local FRAMEWORK = SubWeaponConfig.Framework
local VALIDATION = FRAMEWORK.Validation
local SUBS = SubWeaponConfig.Subs :: any
local STEP = FRAMEWORK.SimulationStep
local CHEST_HEIGHT = WeaponData.Framework.ChestHeightKid
local ATTRIBUTES = Keys.CombatantAttributes
local MESSAGE_THROW = "RequestThrowBomb"
local MESSAGE_EVENT = "BombEvent"
local QUERY_REFRESH_INTERVAL = 2
local STREAM = "Throw"

local log = Log.new("BombService")

local BombService = {
	Name = "BombService",
	Dependencies = {
		"CharacterService",
		"ProjectileService",
		"PaintService",
		"DamageService",
		"SecurityService",
		"TeamService",
		"ModeService",
		"MovementValidationService", -- Chat 24B (B1): the thrower's speed envelope
	},

	BombEvent = Signal.new() :: Signal<BombEventPayload>,
	ThrowRejected = Signal.new() :: Signal<CombatantId, string>,
}

local validateThrow = Schema.table({
	Seq = Schema.number({ min = 1, integer = true }),
	SubWeaponId = Schema.string({ maxLength = 32 }),
	Origin = Schema.vector3(),
	Direction = Schema.unitVector(),
	ClientTime = Schema.number({ min = 0 }),
})

local maid = Maid.new()
-- Chat 25: the Thrown / Bounced events of bombs still in flight, replayed to late joiners.
local replay = LateJoinReplay.new()
local active: { Bomb } = {}
local entries: { [CombatantId]: RequestGate.Entry } = {}
local nextId = 0
local query: WorldQuery.Query? = nil
local queryDirty = true
local queryAge = 0
local damageSink: DamageSink? = nil
local stepEvents: { BombSim.Event } = {}
local stats: Stats
-- (grenade limit, 2026-10-10) throws left this life per combatant (no entry: a full PerLife), and the spec override
local thrownLeft: { [CombatantId]: number } = {}
local limitOverride: boolean? = nil

local function freshStats(): Stats
	return {
		Thrown = 0,
		Rejected = {},
		Exploded = 0,
		Lost = 0,
		Expired = 0,
		Removed = 0,
		DamageRequests = 0,
		DamageApplied = 0,
		PaintCalls = 0,
		PaintClaimedCells = 0,
		EventsSent = 0,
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

local world: BombSim.World = {
	Raycast = function(origin: Vector3, displacement: Vector3): BombSim.Hit?
		return getQuery():Cast(origin, displacement)
	end,
}

local function playerOf(combatantId: CombatantId): Player?
	local combatant = CharacterService:GetCombatant(combatantId)
	return if combatant ~= nil then combatant.Player else nil
end

local function report(player: Player?, category: string, severity: "Info" | "Low" | "Medium" | "High", detail: string)
	if player ~= nil then
		SecurityService:ReportViolation(player, category, severity, detail)
	else
		log:Debug("bot throw rejected (%s): %s", category, detail)
	end
end

local function reject(combatantId: CombatantId, reason: string): (boolean, string?)
	stats.Rejected[reason] = (stats.Rejected[reason] or 0) + 1
	BombService.ThrowRejected:Fire(combatantId, reason)
	return false, reason
end

local function entryFor(combatantId: CombatantId): RequestGate.Entry
	local entry = entries[combatantId]
	if entry == nil then
		entry = RequestGate.newEntry()
		entries[combatantId] = entry
	end
	return entry
end

local function matchPhase(): string?
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	return if type(phase) == "string" then phase else nil
end

-- The running mode's WeaponRules.AllowSubWeapons (outside a match: allowed).
local function subWeaponsAllowed(): boolean
	if not MatchPhases.IsInMatch(matchPhase()) then
		return true
	end
	local modeId = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.ModeId)
	if type(modeId) ~= "string" then
		return true
	end
	local definition = ModeService:Get(modeId) :: any
	local rules = if definition ~= nil then definition.WeaponRules else nil
	return rules == nil or rules.AllowSubWeapons ~= false
end

local function countActive(ownerId: CombatantId): number
	local count = 0
	for _, bomb in active do
		if bomb.OwnerId == ownerId then
			count += 1
		end
	end
	return count
end

-- (grenade limit, 2026-10-10) The sub's throws per life (SubWeaponConfig PerLife); nil = no limit.
local function perLife(definition: any): number?
	local count = if type(definition) == "table" then definition.PerLife else nil
	return if type(count) == "number" and count >= 0 then math.floor(count) else nil
end

-- Counted and enforced while a match is live (the spec override wins).
local function limitEnforced(): boolean
	if limitOverride ~= nil then
		return limitOverride
	end
	return MatchPhases.IsLive(matchPhase())
end

-- Throws of `definition` the combatant has left this life (nil = no limit).
local function grenadesLeft(combatantId: CombatantId, definition: any): number?
	local full = perLife(definition)
	if full == nil then
		return nil
	end
	local left = thrownLeft[combatantId]
	return if left ~= nil then math.min(left, full) else full
end

-- Stores the count and replicates it as GrenadesLeft (nil clears both: a full PerLife / no limit).
local function publishLeft(combatantId: CombatantId, left: number?)
	thrownLeft[combatantId] = left
	local combatant = CharacterService:GetCombatant(combatantId)
	if combatant ~= nil and combatant.Record ~= nil then
		combatant.Record:SetAttribute(ATTRIBUTES.GrenadesLeft, left)
	end
end

-- A new life: a full PerLife of the equipped sub.
local function refill(combatant: any)
	local record = combatant.Record
	local equipped = if record ~= nil then record:GetAttribute(ATTRIBUTES.SubWeaponId) else nil
	publishLeft(combatant.Id, perLife(if type(equipped) == "string" then SUBS[equipped] else nil))
end

local function sendEvent(bomb: Bomb, kind: "Thrown" | "Bounced" | "Exploded" | "Removed", position: Vector3, velocity: Vector3?, time: number)
	local payload: BombEventPayload = {
		Kind = kind,
		BombId = bomb.Id,
		OwnerId = bomb.OwnerId,
		SubWeaponId = bomb.SubWeaponId,
		Position = position,
		Velocity = velocity,
		ServerTime = time,
		FuseEndsAt = bomb.FuseEndsAt,
	}
	stats.EventsSent += 1
	Net.Server.FireAll(MESSAGE_EVENT, payload)
	if kind == "Thrown" then
		replay:Start(bomb.Id, payload)
	elseif kind == "Bounced" then
		replay:Add(bomb.Id, payload)
	end
	BombService.BombEvent:Fire(payload)
end

local function applyDamage(request: DamageRequest): DamageResult?
	stats.DamageRequests += 1
	local sink = damageSink
	local result: DamageResult? = if sink ~= nil then sink(request) else DamageService:ApplyDamage(request)
	if result ~= nil and result.Applied > 0 then
		stats.DamageApplied += result.Applied
	end
	return result
end

local function explode(bomb: Bomb, center: Vector3)
	stats.Exploded += 1
	local definition = bomb.Definition
	local source = { OwnerId = bomb.PaintOwnerId, CombatantId = bomb.OwnerId, Kind = "Bomb" :: "Bomb" }
	local rng = Random.new(bomb.Seed)
	for _, splat in BlastMath.PaintPattern(center, definition.Paint, rng) do
		local ok, result = pcall(function()
			return PaintService:Paint(source, { Position = splat.Position, Radius = splat.Radius })
		end)
		stats.PaintCalls += 1
		if ok and result ~= nil then
			stats.PaintClaimedCells += result.CellsClaimed
		elseif not ok then
			log:Warn("bomb %d paint failed: %s", bomb.Id, tostring(result))
		end
	end

	local blast = definition.Blast
	local losFrom = BlastMath.LosOrigin(center, blast)
	local currentQuery = getQuery()
	for _, combatant in CharacterService:GetCombatants() do
		local victimId = combatant.Id
		if victimId ~= bomb.OwnerId and DamageService:IsAlive(victimId) and TeamService:CanDamage(bomb.OwnerId, victimId) then
			local root = CharacterService:GetRootPart(victimId)
			if root ~= nil then
				local point = BlastMath.VictimPoint(ShotMath.GetFeet(root.Position), blast)
				local amount = BlastMath.Damage((point - center).Magnitude, blast)
				if amount ~= nil and not currentQuery:IsBlocked(losFrom, point) then
					local request: DamageRequest = {
						VictimId = victimId,
						AttackerId = bomb.OwnerId,
						Amount = amount,
						SourceKind = "Bomb",
						SubWeaponId = bomb.SubWeaponId,
						SourcePosition = center,
						Tags = { "Blast" },
					}
					local ok, err = pcall(applyDamage, request)
					if not ok then
						log:Warn("bomb %d damage failed: %s", bomb.Id, tostring(err))
					end
				end
			end
		end
	end
	sendEvent(bomb, "Exploded", center, nil, bomb.SimTime)
end

-- Handles one simulation step's events (after the step).
local function handleEvents(bomb: Bomb, events: { BombSim.Event }): boolean
	local armed = false
	local hardBounce: BombSim.Event? = nil
	for _, event in events do
		local kind = event.Kind
		if kind == "Armed" then
			armed = true
			bomb.FuseEndsAt = bomb.SimTime + math.max(0, bomb.State.FuseLeft)
		elseif kind == "Bounce" then
			local speed = event.Speed or 0
			if speed >= FRAMEWORK.BounceEventMinSpeed then
				hardBounce = event
			end
		elseif kind == "Explode" then
			explode(bomb, event.Position)
		elseif kind == "Lost" then
			stats.Lost += 1
			sendEvent(bomb, "Removed", event.Position, nil, bomb.SimTime)
		elseif kind == "Expired" then
			stats.Expired += 1
			sendEvent(bomb, "Removed", event.Position, nil, bomb.SimTime)
		end
	end
	if not bomb.State.Alive then
		return false
	end
	if armed or (hardBounce ~= nil and bomb.BounceEvents < FRAMEWORK.MaxBounceEvents) then
		bomb.BounceEvents += 1
		sendEvent(bomb, "Bounced", bomb.State.Position, bomb.State.Velocity, bomb.SimTime)
	end
	return true
end

local function removeAt(index: number)
	replay:Finish(active[index].Id)
	local last = #active
	active[index] = active[last]
	active[last] = nil
end

local function stepAll(time: number)
	local index = 1
	while index <= #active do
		local bomb = active[index]
		local steps = 0
		while bomb.State.Alive and bomb.SimTime + STEP <= time + 1e-9 and steps < FRAMEWORK.MaxStepsPerFrame do
			table.clear(stepEvents)
			BombSim.Step(bomb.State, bomb.Params, world, STEP, stepEvents)
			bomb.SimTime += STEP
			steps += 1
			local ok, err = pcall(handleEvents, bomb, stepEvents)
			if not ok then
				log:Error("bomb %d event handling failed: %s", bomb.Id, tostring(err))
				bomb.State.Alive = false
			end
		end
		if bomb.State.Alive then
			index += 1
		else
			removeAt(index)
		end
	end
end

-- Removes live bombs (no blast) and tells clients.
local function removeWhere(predicate: (Bomb) -> boolean, reason: string)
	local index = 1
	while index <= #active do
		local bomb = active[index]
		if predicate(bomb) then
			bomb.State.Alive = false
			stats.Removed += 1
			sendEvent(bomb, "Removed", bomb.State.Position, nil, now())
			removeAt(index)
			log:Debug("bomb %d removed (%s)", bomb.Id, reason)
		else
			index += 1
		end
	end
end

local function spawnBomb(ownerId: CombatantId, paintOwnerId: number, definition: any, origin: Vector3, velocity: Vector3, spawnTime: number): Bomb
	nextId += 1
	local bomb: Bomb = {
		Id = nextId,
		OwnerId = ownerId,
		SubWeaponId = definition.Id,
		PaintOwnerId = paintOwnerId,
		Definition = definition,
		Params = BlastMath.BombParams(definition),
		State = BombSim.newState(origin, velocity),
		SimTime = spawnTime,
		FuseEndsAt = nil,
		BounceEvents = 0,
		Seed = ShotMath.MixSeed(ownerId * 7919 + nextId, math.floor(spawnTime * 1000) % 65536),
	}
	table.insert(active, bomb)
	stats.Thrown += 1
	sendEvent(bomb, "Thrown", origin, velocity, spawnTime)
	return bomb
end

------------------------------------------------------------------------------------------------
-- Throw pipeline
------------------------------------------------------------------------------------------------

local function submitThrow(combatantId: CombatantId, player: Player?, request: any): (boolean, string?)
	local shapeOk, shapeProblem = validateThrow(request)
	if not shapeOk then
		report(player, "Bomb.Malformed", "Medium", tostring(shapeProblem))
		return reject(combatantId, "Malformed")
	end
	local throw = request :: BombThrowRequest
	local combatant = CharacterService:GetCombatant(combatantId)
	if combatant == nil then
		return reject(combatantId, "NoCombatant")
	end
	local entry = entryFor(combatantId)
	local sequenceOk, sequenceReason = RequestGate.CheckSequence(entry, STREAM, throw.Seq)
	if not sequenceOk then
		local reason = sequenceReason or "Duplicate"
		report(player, "Bomb.Sequence", if reason == "Duplicate" then "Low" else "Medium", string.format("Seq %s (%s)", tostring(throw.Seq), reason))
		return reject(combatantId, reason)
	end
	local definition = SUBS[throw.SubWeaponId]
	local equipped = combatant.Record:GetAttribute(ATTRIBUTES.SubWeaponId)
	if type(definition) ~= "table" or equipped ~= throw.SubWeaponId then
		report(player, "Bomb.NotEquipped", "Low", string.format("%s (equipped %s)", throw.SubWeaponId, tostring(equipped)))
		return reject(combatantId, "NotEquipped")
	end
	local time = now()
	if not RequestGate.CheckClock(throw.ClientTime, time, nil, VALIDATION.MaxFutureSkew) then
		report(player, "Bomb.ClockSkew", "Low", string.format("ClientTime %.3f vs %.3f", throw.ClientTime, time))
		return reject(combatantId, "ClockSkew")
	end
	if MatchPhases.ControlsLocked(matchPhase()) then
		return reject(combatantId, "ControlsLocked")
	end
	if not subWeaponsAllowed() then
		return reject(combatantId, "Disabled")
	end
	local info = CharacterState.GetInfo(CharacterService:GetState(combatantId))
	local root = CharacterService:GetRootPart(combatantId)
	if not info.Alive or not info.CanThrowBomb or root == nil or not DamageService:IsAlive(combatantId) then
		return reject(combatantId, "CannotThrow")
	end
	if countActive(combatantId) >= FRAMEWORK.MaxActivePerOwner then
		return reject(combatantId, "TooManyBombs")
	end
	if not RequestGate.CheckSpacing(entry, STREAM, throw.ClientTime, VALIDATION.MinThrowInterval) then
		report(player, "Bomb.Rate", "Medium", string.format("ClientTime %.3f too soon", throw.ClientTime))
		return reject(combatantId, "Rate")
	end

	-- Origin: the claimed spawn point must match the thrower's recent positions (feet + SpawnHeight).
	local throwParams = definition.Throw
	local feet = ShotMath.GetFeet(root.Position)
	local serverOrigin = ThrowMath.SpawnOrigin(feet, throwParams)
	local origin = throw.Origin
	local chestPoint = origin - Vector3.new(0, throwParams.SpawnHeight - CHEST_HEIGHT, 0)
	local historyOffset: number? = ProjectileService:GetChestDistance(
		combatantId,
		chestPoint,
		-- Chat 24B (B2): no further back than the lag compensation window.
		math.max(throw.ClientTime, time - NetworkConfig.MaxLagCompensation) - VALIDATION.OriginHistoryWindow,
		time
	)
	local offset: number = if historyOffset ~= nil then historyOffset else (origin - serverOrigin).Magnitude
	if offset > VALIDATION.MaxOriginOffset then
		report(player, "Bomb.Origin", "Medium", string.format("origin %.1f studs from the thrower", offset))
		return reject(combatantId, "Origin")
	end
	if getQuery():IsBlocked(feet + Vector3.new(0, CHEST_HEIGHT, 0), origin) then
		origin = serverOrigin
	end

	-- (grenade limit, 2026-10-10) none left this life: an honest client can race its last throw, so no report
	local left = if limitEnforced() then grenadesLeft(combatantId, definition) else nil
	if left ~= nil and left <= 0 then
		return reject(combatantId, "NoGrenades")
	end
	if not CharacterService:TryConsumeInk(combatantId, definition.InkCost) then
		return reject(combatantId, "NoInk")
	end
	RequestGate.CommitTime(entry, STREAM, throw.ClientTime)
	if left ~= nil then
		publishLeft(combatantId, left - 1)
	end

	-- Chat 24B (B1): the replicated velocity is the client's claim: capped by its movement envelope.
	local inheritCap = math.min(FRAMEWORK.MaxInheritSpeed, MovementValidationService:GetSpeedEnvelope(combatantId))
	local velocity = ThrowMath.LaunchVelocity(
		throw.Direction,
		throwParams,
		root.AssemblyLinearVelocity,
		inheritCap,
		root.CFrame.LookVector
	)
	local spawnTime = if player ~= nil then RequestGate.SpawnTime(throw.ClientTime, time) else time
	spawnBomb(combatantId, combatant.PaintOwnerId, definition, origin, velocity, spawnTime)
	return true, nil
end

function BombService:SubmitThrow(combatantId: CombatantId, request: BombThrowRequest): (boolean, string?)
	if type(combatantId) ~= "number" then
		error("BombService:SubmitThrow: combatantId must be a CombatantId", 2)
	end
	return submitThrow(combatantId, playerOf(combatantId), request)
end

------------------------------------------------------------------------------------------------
-- Additive API
------------------------------------------------------------------------------------------------

-- The server's spawn point for a throw (feet + SpawnHeight): what bots send as Origin.
function BombService:GetThrowOrigin(combatantId: CombatantId, subWeaponId: string?): Vector3?
	local definition = SUBS[subWeaponId or "InkGrenade"]
	local root = CharacterService:GetRootPart(combatantId)
	if type(definition) ~= "table" or root == nil then
		return nil
	end
	return ThrowMath.SpawnOrigin(ShotMath.GetFeet(root.Position), definition.Throw)
end

function BombService:GetThrowSequence(combatantId: CombatantId): number
	local entry = entries[combatantId]
	return if entry ~= nil then RequestGate.PeekSequence(entry, STREAM) else 0
end

-- (grenade limit, 2026-10-10) Throws of the equipped sub left this life; nil = no limit (or no sub).
function BombService:GetGrenadesLeft(combatantId: CombatantId): number?
	local combatant = CharacterService:GetCombatant(combatantId)
	local equipped = if combatant ~= nil and combatant.Record ~= nil then combatant.Record:GetAttribute(ATTRIBUTES.SubWeaponId) else nil
	return grenadesLeft(combatantId, if type(equipped) == "string" then SUBS[equipped] else nil)
end

function BombService:GetActiveBombs(): { BombInfo }
	local list: { BombInfo } = {}
	for _, bomb in active do
		table.insert(list, {
			Id = bomb.Id,
			OwnerId = bomb.OwnerId,
			SubWeaponId = bomb.SubWeaponId,
			Position = bomb.State.Position,
			Velocity = bomb.State.Velocity,
			Armed = bomb.State.Armed,
			FuseEndsAt = bomb.FuseEndsAt,
			Age = bomb.State.Age,
		})
	end
	return list
end

function BombService:Clear(reason: string?)
	removeWhere(function()
		return true
	end, reason or "Clear")
end

function BombService:GetStats(): Stats
	local copy = table.clone(stats)
	copy.Rejected = table.clone(stats.Rejected)
	return copy
end

function BombService:ResetStats()
	stats = freshStats()
end

-- Specs only: hand a combatant's throw Seq back (a live player's client keeps counting from its own).
function BombService:_SetThrowSequence(combatantId: CombatantId, seq: number)
	RequestGate.SetSequence(entryFor(combatantId), STREAM, seq)
end

-- Specs only: route blast damage to a fake DamageService (nil restores the real one).
function BombService:_SetDamageSink(sink: DamageSink?)
	damageSink = sink
end

-- Specs only: count and enforce the throws per life whatever the match phase (true), never (false), or only while a
-- match is live (nil, the default).
function BombService:_SetLimitEnforced(on: boolean?)
	limitOverride = on
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function BombService:Init()
	maid:Add(CharacterService.CharacterSpawned:Connect(function(combatant: any)
		queryDirty = true
		-- (grenade limit, 2026-10-10) every life starts with a full PerLife
		if combatant ~= nil then
			refill(combatant)
		end
	end))
	maid:Add(CharacterService.CharacterRemoving:Connect(function()
		queryDirty = true
	end))
	-- Chat 25: a client that finished loading gets the bombs already in flight (Thrown + Bounced).
	maid:Add(CharacterService.ClientReady:Connect(function(combatant)
		local player = combatant.Player
		if player == nil or replay:Count() == 0 then
			return
		end
		local live: { [number]: boolean } = {}
		for _, bomb in active do
			live[bomb.Id] = true
		end
		for _, payload in replay:Entries(function(key: any): boolean
			return live[key] == true
		end) do
			Net.Server.Fire(MESSAGE_EVENT, player, payload)
		end
	end))
	maid:Add(CharacterService.CombatantRemoving:Connect(function(combatant)
		local id = combatant.Id
		entries[id] = nil
		thrownLeft[id] = nil
		removeWhere(function(bomb: Bomb)
			return bomb.OwnerId == id
		end, "OwnerRemoved")
	end))
	-- A phase that locks controls (loading, time's up, results, reset) clears the arena.
	maid:Add(ReplicatedStorage:GetAttributeChangedSignal(Keys.MatchAttributes.MatchPhase):Connect(function()
		if MatchPhases.ControlsLocked(matchPhase()) and #active > 0 then
			BombService:Clear("MatchPhase")
		end
	end))

	Net.Server.SetValidator(MESSAGE_THROW, validateThrow)
	maid:Add(Net.Server.On(MESSAGE_THROW, function(player: Player, payload: any)
		local combatant = CharacterService:GetCombatantByPlayer(player)
		if combatant == nil then
			return
		end
		submitThrow(combatant.Id, player, payload)
	end))
end

function BombService:Start()
	maid:Add(RunService.Heartbeat:Connect(PerfProbe.Wrap("BombService", function(dt: number)
		queryAge += dt
		if queryAge >= QUERY_REFRESH_INTERVAL then
			queryAge = 0
			queryDirty = true
		end
		if #active > 0 then
			stepAll(now())
		end
	end)))
end

function BombService:Stop()
	maid:Cleanup()
	table.clear(active)
	table.clear(thrownLeft)
	replay:Clear()
end

return BombService
