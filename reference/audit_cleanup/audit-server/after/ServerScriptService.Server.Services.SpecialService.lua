--!strict
--[[
	SpecialService — the special gauge (charged by painting) and the specials (Tidal Slam, Ink
	Tempest): server-validated activation for players (RequestUseSpecial / RequestSpecialAction) and
	bots (the same SubmitUse / SubmitAction), server-driven motion, paint and damage.

	Public API (CONTRACTS §6):
		Activated: Signal<(CombatantId, SpecialId)>
		:GetCharge(id): number                   -- 0..1
		:IsReady(id): boolean
		:AddCharge(id, points)                   -- gauge points (ignored while the special runs)
		:SubmitUse(id, request: SpecialUseRequest): (boolean, string?)
		:SubmitAction(id, request: SpecialActionRequest): (boolean, string?)
	Additive:
		SpecialEvent: Signal<(NetTypes.SpecialEvent)>   -- every event also sent to clients
		UseRejected: Signal<(CombatantId, reason)>
		:SetCharge(id, fraction)  :GetPoints(id)  :GetCost(id)  :GetActive(id): SpecialId?
		:Cancel(id, reason?)  :GetStorms()  :GetUseSequence(id)  :GetStats() / :ResetStats()
		spec-only :_SetUseSequence(id, seq), :_SetDamageSink(sink?)

	Gauge (Shared/Weapons/Specials/SpecialGauge): PaintService.Painted credits CellsClaimed x
	PointsPerCell x ChargeRate to the painting combatant, except special-sourced paint (GAMEPLAY Q12)
	and while its special runs; clamped at the equipped weapon's SpecialPoints. DamageService.Eliminated
	keeps PlayerConfig.Special.KeepOnDeath (50 %) and RespawnService never touches it, so the half
	survives the respawn (GAMEPLAY Q1). Gauges reset when a match starts loading. Replicated as the
	record attributes SpecialCharge (0..1, quantised) and SpecialReady.

	Use pipeline (the first failure rejects; security category when reported): schema (Malformed,
	Special.Malformed) -> combatant (NoCombatant) -> Seq (Duplicate / SequenceJump, Special.Sequence)
	-> the equipped special (record SpecialId) with a behaviour (NotEquipped, Special.NotEquipped) ->
	clock skew (ClockSkew, Special.ClockSkew) -> match phase controls lock (ControlsLocked) -> the
	match's specials switch, MatchService:AreSpecialsEnabled (MatchSettings.SpecialsEnabled over the
	mode's WeaponRules.AllowSpecials, Chat 09B) (Disabled) -> already running (Active) -> alive in a CanUseSpecial state
	(CannotUse) -> gauge full (NotReady, Special.NotReady) -> behaviour Start (a failure refunds).
	SpecialEvent phases: "Activate", then the behaviour's ("Rise", "Hang", "Slam", "Impact" / "Throw",
	"Cloud", "CloudEnd"), "End" when the combatant is free again, "Cancel" when cut short.
	(2026-10-08) Every combatant's gauge (players and bots) fills when that lock ends: the special is a cooldown.
	(2026-10-07, Gameplay Polishing) Lock: SpecialConfig.Lock.Seconds after every spawn (CharacterService.
	CharacterSpawned) and after every use (from the moment it ends or is cut short) the special is locked:
	submitUse rejects "Locked" (no security report) while a match is live (MatchPhases.IsLive; spec hook
	_SetLockEnforced). Replicated as the record attribute SpecialLockedUntil (ServerTime); reset when a match starts
	loading. :GetLockedUntil(id).
	(2026-10-16, GameplayHUDNew D9) The lock after a use lasts SpecialConfig.Lock.UseSeconds (10 s; nil falls back to
	Lock.Seconds); the spawn lock stays Lock.Seconds (5 s) and never cuts a running use lock short.
	:GetLockSeconds("Spawn" | "Use"); spec-only :_LockAfter(id, kind, time?).
	(admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §5.2 N8) Infinite Special: a combatant with the
	admin power "InfSpecial" (AdminService.Powers, players and bots) is never locked and its gauge is full whenever its
	special is not running: refilled after a use (or one cut short), a spawn, a splat, a match start, a weapon / special
	change and when the power comes on, plus a 0.5 s check of the powered combatants only. Everyone else: one lookup.
	Late joiners (Chat 25): the events of what is still running — a special from "Activate" to "End" /
	"Cancel", an Ink Tempest canister ("Throw") and cloud ("Cloud" until "CloudEnd", keyed by StormId)
	— are replayed to a client when it sends ClientReady (Shared/Networking/LateJoinReplay).
	Owner: Chat 11.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local LateJoinReplay = require(ReplicatedStorage.Shared.Networking.LateJoinReplay)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WorldQuery = require(ReplicatedStorage.Shared.Weapons.WorldQuery)
local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)
local RequestGate = require(ReplicatedStorage.Shared.Weapons.Subs.RequestGate)
local SpecialGauge = require(ReplicatedStorage.Shared.Weapons.Specials.SpecialGauge)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local CharacterService = require(script.Parent.CharacterService)
local DamageService = require(script.Parent.DamageService)
local MatchService = require(script.Parent.MatchService)
local MovementValidationService = require(script.Parent.MovementValidationService)
local PaintService = require(script.Parent.PaintService)
local SecurityService = require(script.Parent.SecurityService)
local TeamService = require(script.Parent.TeamService)
local WeaponService = require(script.Parent.WeaponService)
local InkTempest = require(script.InkTempest)
local SpecialTypes = require(script.SpecialTypes)
local TidalSlam = require(script.TidalSlam)
-- (admin dashboard 2026-10-14) Infinite Special (the admin power "InfSpecial"); pure store, requires only Players
local Powers = require(script.Parent.AdminService.Powers)

type CombatantId = Core.CombatantId
type Combatant = Core.Combatant
type Signal<T...> = Core.Signal<T...>
type SpecialUseRequest = NetTypes.SpecialUseRequest
type SpecialActionRequest = NetTypes.SpecialActionRequest
type SpecialEventPayload = NetTypes.SpecialEvent
type DamageRequest = Combat.DamageRequest
type DamageResult = Combat.DamageResult
type Behaviour = SpecialTypes.Behaviour
type Active = SpecialTypes.Active
type Context = SpecialTypes.Context

type Record = {
	Id: CombatantId,
	Gauge: SpecialGauge.Gauge,
	Entry: RequestGate.Entry,
	Active: Active?,
	Behaviour: Behaviour?,
	LastCharge: number?,
	LastReady: boolean?,
	NextChargeWrite: number?, -- (Chat 28) os.clock() before which paint-driven charge writes wait
	LockedUntil: number?, -- (2026-10-07) ServerTime before which the special can't be used (spawn / use lock)
	LockFilled: number?, -- (2026-10-08) the LockedUntil whose end already filled the gauge
	Connections: { RBXScriptConnection },
}

export type Stats = {
	Activated: number,
	Ended: number,
	Cancelled: number,
	Rejected: { [string]: number },
	ActionsAccepted: number,
	PointsCharged: number,
	DamageRequests: number,
	DamageApplied: number,
	PaintCalls: number,
	PaintClaimedCells: number,
	EventsSent: number,
}

export type DamageSink = (request: DamageRequest) -> DamageResult?

local STEP = SpecialConfig.Framework.SimulationStep
local MAX_STEPS = SpecialConfig.Framework.MaxStepsPerFrame
local ATTRIBUTES = Keys.CombatantAttributes
local SPECIALS = SpecialConfig.Specials :: any
local RULES = PlayerConfig.Special
local MESSAGE_USE = "RequestUseSpecial"
local MESSAGE_ACTION = "RequestSpecialAction"
local MESSAGE_EVENT = "SpecialEvent"
local QUERY_REFRESH_INTERVAL = 2

local BEHAVIOURS: { [string]: Behaviour } = {
	Slam = TidalSlam :: any,
	Storm = InkTempest :: any,
}

local log = Log.new("SpecialService")

local SpecialService = {
	Name = "SpecialService",
	Dependencies = {
		"CharacterService",
		"PaintService",
		"DamageService",
		"WeaponService",
		"SecurityService",
		"TeamService",
		"MatchService", -- (Chat 09B) the resolved specials switch (was ModeService: the mode rule only)
		"MovementValidationService",
	},

	Activated = Signal.new() :: Signal<CombatantId, string>,
	SpecialEvent = Signal.new() :: Signal<SpecialEventPayload>,
	UseRejected = Signal.new() :: Signal<CombatantId, string>,
}

local validateUse = Schema.table({
	Seq = Schema.number({ min = 1, integer = true }),
	SpecialId = Schema.string({ maxLength = 32 }),
	ClientTime = Schema.number({ min = 0 }),
	AimDirection = Schema.optional(Schema.unitVector()),
	TargetPosition = Schema.optional(Schema.vector3()),
})

local validateAction = Schema.table({
	Seq = Schema.number({ min = 1, integer = true }),
	SpecialId = Schema.string({ maxLength = 32 }),
	Action = Schema.string({ oneOf = { "Steer" } }), -- Chat 24B (SA): the only in-special input
	ClientTime = Schema.number({ min = 0 }),
	AimDirection = Schema.optional(Schema.vector3({ maxMagnitude = 2 })),
	TargetPosition = Schema.optional(Schema.vector3()),
})

local maid = Maid.new()
-- Chat 25: events of specials, canisters and clouds still in progress, replayed to late joiners.
local replay = LateJoinReplay.new()
local records: { [CombatantId]: Record } = {}
-- (Chat 28) Records whose paint-driven SpecialCharge write is waiting for NextChargeWrite.
local pendingCharges: { [CombatantId]: boolean } = {}
local accumulator = 0
local query: WorldQuery.Query? = nil
local queryDirty = true
local queryAge = 0
local damageSink: DamageSink? = nil
local random = Random.new()
local stats: Stats

local function freshStats(): Stats
	return {
		Activated = 0,
		Ended = 0,
		Cancelled = 0,
		Rejected = {},
		ActionsAccepted = 0,
		PointsCharged = 0,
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

local function playerOf(combatantId: CombatantId): Player?
	local combatant = CharacterService:GetCombatant(combatantId)
	return if combatant ~= nil then combatant.Player else nil
end

local function report(player: Player?, category: string, severity: "Info" | "Low" | "Medium" | "High", detail: string)
	if player ~= nil then
		SecurityService:ReportViolation(player, category, severity, detail)
	else
		log:Debug("bot special request rejected (%s): %s", category, detail)
	end
end

local function reject(combatantId: CombatantId, reason: string): (boolean, string?)
	stats.Rejected[reason] = (stats.Rejected[reason] or 0) + 1
	SpecialService.UseRejected:Fire(combatantId, reason)
	return false, reason
end

local function matchPhase(): string?
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	return if type(phase) == "string" then phase else nil
end

-- (Chat 09B) The running match's resolved switch: MatchSettings.SpecialsEnabled (custom lobbies)
-- over the mode's WeaponRules.AllowSpecials; true outside a match.
local function specialsAllowed(): boolean
	return MatchService:AreSpecialsEnabled()
end

-- The gauge cost of the combatant's current loadout.
local function costOf(combatantId: CombatantId): number
	local loadout = WeaponService:GetLoadout(combatantId)
	if loadout ~= nil then
		return SpecialGauge.CostFor(loadout.WeaponId, loadout.SpecialId)
	end
	local combatant = CharacterService:GetCombatant(combatantId)
	local folder = if combatant ~= nil then combatant.Record else nil
	local weaponId = if folder ~= nil then folder:GetAttribute(ATTRIBUTES.WeaponId) else nil
	local specialId = if folder ~= nil then folder:GetAttribute(ATTRIBUTES.SpecialId) else nil
	return SpecialGauge.CostFor(
		if type(weaponId) == "string" then weaponId else nil,
		if type(specialId) == "string" then specialId else nil
	)
end

-- Writes SpecialCharge / SpecialReady when they changed.
local function publish(record: Record)
	pendingCharges[record.Id] = nil
	local combatant = CharacterService:GetCombatant(record.Id)
	if combatant == nil then
		return
	end
	local gauge = record.Gauge
	local ready = SpecialGauge.IsReady(gauge)
	local charge = if ready then 1 else SpecialGauge.Quantize(SpecialGauge.Fraction(gauge))
	if record.LastCharge ~= charge then
		record.LastCharge = charge
		combatant.Record:SetAttribute(ATTRIBUTES.SpecialCharge, charge)
	end
	if record.LastReady ~= ready then
		record.LastReady = ready
		combatant.Record:SetAttribute(ATTRIBUTES.SpecialReady, ready)
	end
end

--[[
	(Chat 28, PERFORMANCE.md §7.2) The paint-driven publish (one per painting splat): SpecialCharge is
	written at most every RULES.ReplicationInterval per combatant; READY and jumps of at least
	RULES.ReplicationJump are written at once, and a held-back value is flushed by the step. Every other
	change (SetCharge, use, death, match start) still publishes synchronously.
]]
local function publishPainted(record: Record, now: number)
	local gauge = record.Gauge
	local ready = SpecialGauge.IsReady(gauge)
	local charge = if ready then 1 else SpecialGauge.Quantize(SpecialGauge.Fraction(gauge))
	local last = record.LastCharge
	if last == charge and record.LastReady == ready then
		return
	end
	if SpecialGauge.WriteNow(last, charge, ready, now, record.NextChargeWrite) then
		record.NextChargeWrite = now + RULES.ReplicationInterval
		publish(record)
	else
		pendingCharges[record.Id] = true
	end
end

-- Writes the held-back paint-driven charges that are due (Heartbeat).
local function flushPendingCharges(now: number)
	for id in pendingCharges do
		local record = records[id]
		if record == nil then
			pendingCharges[id] = nil
		elseif now >= (record.NextChargeWrite or -math.huge) then
			record.NextChargeWrite = now + RULES.ReplicationInterval
			publish(record)
		end
	end
end

-- (admin dashboard 2026-10-14) Infinite Special: the powered combatants (checked every Every s), and the refill (set
-- below, after setLock)
local adminSpecial = {
	Ids = {} :: { [CombatantId]: boolean },
	Age = 0,
	Every = 0.5,
	Fill = nil :: ((record: Record) -> boolean)?,
}

local function refreshCost(record: Record)
	SpecialGauge.SetCost(record.Gauge, costOf(record.Id))
	publish(record)
	local fill = adminSpecial.Fill
	if fill ~= nil then
		fill(record) -- (admin dashboard 2026-10-14) Infinite Special: a dearer special stays full
	end
end

local function ensureRecord(combatant: Combatant): Record
	local record = records[combatant.Id]
	if record ~= nil then
		return record
	end
	local created: Record = {
		Id = combatant.Id,
		Gauge = SpecialGauge.new(costOf(combatant.Id)),
		Entry = RequestGate.newEntry(),
		Active = nil,
		Behaviour = nil,
		LastCharge = nil,
		LastReady = nil,
		LockedUntil = nil,
		Connections = {},
	}
	records[combatant.Id] = created
	local folder = combatant.Record
	for _, name in { ATTRIBUTES.WeaponId, ATTRIBUTES.SpecialId } do
		table.insert(
			created.Connections,
			folder:GetAttributeChangedSignal(name):Connect(function()
				if records[combatant.Id] == created then
					refreshCost(created)
				end
			end)
		)
	end
	publish(created)
	return created
end

local function recordFor(combatantId: CombatantId): Record?
	local record = records[combatantId]
	if record ~= nil then
		return record
	end
	local combatant = CharacterService:GetCombatant(combatantId)
	return if combatant ~= nil then ensureRecord(combatant) else nil
end

local function fireEvent(id: CombatantId, specialId: string, phase: string, position: Vector3?, data: { [string]: any }?)
	local payload: SpecialEventPayload = {
		CombatantId = id,
		SpecialId = specialId,
		Phase = phase,
		ServerTime = now(),
		Position = position,
		Data = data,
	}
	stats.EventsSent += 1
	Net.Server.FireAll(MESSAGE_EVENT, payload)
	-- storms (canister, then cloud) outlive the activation: their own key
	local stormId = if data ~= nil and type(data.StormId) == "number" then data.StormId else nil
	if stormId ~= nil then
		if phase == "CloudEnd" then
			replay:Finish("Storm" .. stormId)
		else
			replay:Start("Storm" .. stormId, payload) -- "Throw", then the "Cloud" that replaces it
		end
	elseif phase == "Activate" then
		replay:Start(id, payload)
	elseif phase == "End" or phase == "Cancel" then
		replay:Finish(id)
	else
		replay:Add(id, payload)
	end
	SpecialService.SpecialEvent:Fire(payload)
end

local function applyDamage(request: DamageRequest): DamageResult?
	stats.DamageRequests += 1
	local sink = damageSink
	local ok, result = pcall(function(): DamageResult?
		return if sink ~= nil then sink(request) else DamageService:ApplyDamage(request)
	end)
	if not ok then
		log:Warn("damage failed: %s", tostring(result))
		return nil
	end
	local applied = result :: DamageResult?
	if applied ~= nil and applied.Applied > 0 then
		stats.DamageApplied += applied.Applied
	end
	return applied
end

local function paint(source: PaintTypes.PaintSource, spec: PaintTypes.SplatSpec): number
	stats.PaintCalls += 1
	local ok, result = pcall(function()
		return PaintService:Paint(source, spec)
	end)
	if not ok then
		log:Warn("paint failed: %s", tostring(result))
		return 0
	end
	local claimed = (result :: PaintTypes.SplatResult).CellsClaimed
	stats.PaintClaimedCells += claimed
	return claimed
end

local function hostileTargets(attackerId: CombatantId): { SpecialTypes.Target }
	local list: { SpecialTypes.Target } = {}
	for _, combatant in CharacterService:GetCombatants() do
		local id = combatant.Id
		if id ~= attackerId and DamageService:IsAlive(id) and TeamService:CanDamage(attackerId, id) then
			local root = CharacterService:GetRootPart(id)
			if root ~= nil then
				table.insert(list, { Id = id, Feet = ShotMath.GetFeet(root.Position) })
			end
		end
	end
	return list
end

local context: Context = {
	Now = now,
	Random = random,
	GetRoot = function(id: number): BasePart?
		return CharacterService:GetRootPart(id)
	end,
	GetPlayer = playerOf,
	GetPaintOwnerId = function(id: number): number
		local combatant = CharacterService:GetCombatant(id)
		return if combatant ~= nil then combatant.PaintOwnerId else 0
	end,
	GetState = function(id: number): number
		return CharacterService:GetState(id)
	end,
	SetState = function(id: number, state: number, reason: string): boolean
		return CharacterService:SetState(id, state, reason)
	end,
	AddModifier = function(id: number, name: string, duration: number, value: number?)
		CharacterService:AddModifier(id, name, duration, value)
	end,
	RemoveModifier = function(id: number, name: string)
		CharacterService:RemoveModifier(id, name)
	end,
	IsAlive = function(id: number): boolean
		return DamageService:IsAlive(id)
	end,
	ApplyDamage = applyDamage,
	Paint = paint,
	HostileTargets = hostileTargets,
	World = {
		Raycast = function(origin: Vector3, displacement: Vector3): BombSim.Hit?
			return getQuery():Cast(origin, displacement)
		end,
	},
	IsBlocked = function(from: Vector3, to: Vector3): boolean
		return getQuery():IsBlocked(from, to)
	end,
	FireEvent = fireEvent,
	GrantGrace = function(id: number, seconds: number)
		pcall(function()
			MovementValidationService:GrantGrace(id, seconds)
		end)
	end,
	SpeedEnvelope = function(id: number): number
		local ok, envelope = pcall(function(): number
			return MovementValidationService:GetSpeedEnvelope(id)
		end)
		return if ok and type(envelope) == "number" then envelope else math.huge
	end,
}

-- Runs a behaviour hook, logging (never propagating) its errors.
local function protect(label: string, callback: () -> ())
	local ok, err = pcall(function(): boolean
		callback()
		return true
	end)
	if not ok then
		log:Error("%s failed: %s", label, tostring(err))
	end
end

-- (2026-10-07, Gameplay Polishing) the lock after a spawn / a use (lockFrom: SpecialConfig.Lock, see lockSeconds),
-- replicated as SpecialLockedUntil (nil clears it). Enforced only while a match is live, unless a spec forces it.
local lockOverride: boolean? = nil
local function setLock(record: Record, untilTime: number?)
	record.LockedUntil = untilTime
	local combatant = CharacterService:GetCombatant(record.Id)
	if combatant ~= nil and combatant.Record ~= nil then
		combatant.Record:SetAttribute(ATTRIBUTES.SpecialLockedUntil, untilTime)
	end
end

-- (admin dashboard 2026-10-14, match helper; PLAN §5.2 N8) Infinite Special: with the admin power "InfSpecial" the
-- combatant is never locked and its gauge is full whenever its special is not running. Returns whether the power is
-- on; without it this is one Powers lookup and nothing changes.
local function adminFill(record: Record): boolean
	if not Powers.Has(record.Id, "InfSpecial") then
		return false
	end
	if record.LockedUntil ~= nil then
		setLock(record, nil)
	end
	if record.Active == nil and not SpecialGauge.IsReady(record.Gauge) then
		SpecialGauge.SetCost(record.Gauge, costOf(record.Id))
		SpecialGauge.SetFraction(record.Gauge, 1)
		publish(record)
	end
	return true
end
adminSpecial.Fill = adminFill

-- (2026-10-16, GameplayHUDNew D9) how long the lock lasts: "Spawn" SpecialConfig.Lock.Seconds (5 s), "Use"
-- Lock.UseSeconds (10 s; nil or not a number >= 0 falls back to Lock.Seconds, the rollback). `lock` defaults to
-- SpecialConfig.Lock (specs pass their own table to check the fallback).
-- (2026-11-03, weapon balance; reference/weapon_balance) `specialId`: a special with its own Cooldown
-- (SpecialConfig.Specials.<Id>.Cooldown, set in BalanceConfig) is locked that long after ITS uses instead of UseSeconds.
local function lockSeconds(kind: "Spawn" | "Use", lock: any?, specialId: string?): number
	local config = lock or SpecialConfig.Lock
	if kind == "Use" then
		local special = if specialId ~= nil and lock == nil then (SpecialConfig.Specials :: any)[specialId] else nil
		local own = if type(special) == "table" then special.Cooldown else nil
		if type(own) == "number" and own >= 0 then
			return own
		end
		local useSeconds = config.UseSeconds
		if type(useSeconds) == "number" and useSeconds >= 0 then
			return useSeconds
		end
	end
	return config.Seconds
end

local function lockFrom(record: Record, time: number, kind: "Spawn" | "Use", specialId: string?)
	if adminFill(record) then
		return -- (admin dashboard 2026-10-14) Infinite Special: no lock, the gauge refilled
	end
	local untilTime = time + lockSeconds(kind, nil, specialId)
	-- (2026-10-16, GameplayHUDNew D9) a spawn never cuts a running (longer) use lock short
	local current = record.LockedUntil
	if kind == "Spawn" and current ~= nil and current > untilTime then
		untilTime = current
	end
	setLock(record, untilTime)
end

local function lockEnforced(): boolean
	if lockOverride ~= nil then
		return lockOverride
	end
	return MatchPhases.IsLive(matchPhase())
end

-- The combatant is free again: clear the activation (the gauge charges again).
local function finish(record: Record)
	record.Active = nil
	record.Behaviour = nil
	record.Gauge.Active = false
	publish(record)
end

local function cancelActive(record: Record, reason: string)
	local active = record.Active
	local behaviour = record.Behaviour
	if active == nil or behaviour == nil then
		return
	end
	protect(active.SpecialId .. " cancel", function()
		behaviour.Cancel(context, active, reason)
	end)
	-- Never leave a living combatant locked (a behaviour that could not restore its state).
	local id = record.Id
	if CharacterService:GetState(id) == CharacterState.Id.SpecialLocked and DamageService:IsAlive(id) then
		CharacterService:SetState(id, CharacterState.Id.KidAir, "SpecialCancel")
	end
	stats.Cancelled += 1
	finish(record)
	lockFrom(record, now(), "Use", active.SpecialId) -- (2026-10-07) a use cut short locks like one that ended
	fireEvent(record.Id, active.SpecialId, "Cancel", nil, { Reason = reason })
end

local function clearWorld(ownerId: CombatantId?, reason: string)
	for _, behaviour in BEHAVIOURS do
		local clear = behaviour.ClearWorld
		if clear ~= nil then
			protect("ClearWorld", function()
				clear(context, ownerId, reason)
			end)
		end
	end
end

local function stepOnce(dt: number)
	for _, record in records do
		local active = record.Active
		local behaviour = record.Behaviour
		if active ~= nil and behaviour ~= nil then
			local ok, running = pcall(behaviour.Step, context, active, dt)
			if not ok then
				log:Error("%s step failed: %s", active.SpecialId, tostring(running))
				cancelActive(record, "Error")
			elseif not running then
				if record.Active == active then
					local wasCancelled = CharacterService:GetState(record.Id) == CharacterState.Id.SpecialLocked
					if wasCancelled then
						-- The behaviour stopped without releasing the state (character gone): report a cancel.
						cancelActive(record, "Interrupted")
					else
						stats.Ended += 1
						finish(record)
						-- (2026-10-16) locked for SpecialConfig.Lock.UseSeconds after a use; (2026-11-03) or the special's own Cooldown
						lockFrom(record, now(), "Use", active.SpecialId)
					end
				end
			end
		end
	end
	-- (2026-10-08, user bug report: "when a user's ability first charges up when they respawn or anytime it doesn't allow them
	-- to use it ... faded out after it's supposed to allow the user to use it") A player's special is ready once the
	-- 5 s lock after a spawn / a use has counted down (the user's rule: "the only way to unlock them is by waiting for
	-- the 5 seconds"): the gauge fills when the lock ends. (Same day, user request) bots too.
	if lockEnforced() then
		local time = now()
		for _, record in records do
			local lockedUntil = record.LockedUntil
			if lockedUntil ~= nil and time >= lockedUntil and record.LockFilled ~= lockedUntil and record.Active == nil then
				record.LockFilled = lockedUntil
				if DamageService:IsAlive(record.Id) and not SpecialGauge.IsReady(record.Gauge) then
					SpecialGauge.SetCost(record.Gauge, costOf(record.Id))
					SpecialGauge.SetFraction(record.Gauge, 1)
					publish(record)
				end
			end
		end
	end
	for _, behaviour in BEHAVIOURS do
		local stepWorld = behaviour.StepWorld
		if stepWorld ~= nil then
			protect("StepWorld", function()
				stepWorld(context, dt)
			end)
		end
	end
end

------------------------------------------------------------------------------------------------
-- Requests
------------------------------------------------------------------------------------------------

local function submitUse(combatantId: CombatantId, player: Player?, request: any): (boolean, string?)
	local shapeOk, shapeProblem = validateUse(request)
	if not shapeOk then
		report(player, "Special.Malformed", "Medium", tostring(shapeProblem))
		return reject(combatantId, "Malformed")
	end
	local use = request :: SpecialUseRequest
	local combatant = CharacterService:GetCombatant(combatantId)
	if combatant == nil then
		return reject(combatantId, "NoCombatant")
	end
	local record = ensureRecord(combatant)
	local sequenceOk, sequenceReason = RequestGate.CheckSequence(record.Entry, "Use", use.Seq)
	if not sequenceOk then
		local reason = sequenceReason or "Duplicate"
		report(player, "Special.Sequence", if reason == "Duplicate" then "Low" else "Medium", string.format("use Seq %s (%s)", tostring(use.Seq), reason))
		return reject(combatantId, reason)
	end
	local definition = SPECIALS[use.SpecialId]
	local behaviour = if type(definition) == "table" then BEHAVIOURS[definition.Kind] else nil
	local equipped = combatant.Record:GetAttribute(ATTRIBUTES.SpecialId)
	if behaviour == nil or equipped ~= use.SpecialId then
		report(player, "Special.NotEquipped", "Low", string.format("%s (equipped %s)", use.SpecialId, tostring(equipped)))
		return reject(combatantId, "NotEquipped")
	end
	local time = now()
	if not RequestGate.CheckClock(use.ClientTime, time, nil, SpecialConfig.Framework.MaxFutureSkew) then
		report(player, "Special.ClockSkew", "Low", string.format("ClientTime %.3f vs %.3f", use.ClientTime, time))
		return reject(combatantId, "ClockSkew")
	end
	if MatchPhases.ControlsLocked(matchPhase()) then
		return reject(combatantId, "ControlsLocked")
	end
	if not specialsAllowed() then
		return reject(combatantId, "Disabled")
	end
	if record.Active ~= nil then
		return reject(combatantId, "Active")
	end
	local info = CharacterState.GetInfo(CharacterService:GetState(combatantId))
	if not info.Alive or not info.CanUseSpecial or not DamageService:IsAlive(combatantId) or CharacterService:GetRootPart(combatantId) == nil then
		return reject(combatantId, "CannotUse")
	end
	-- (2026-10-07, Gameplay Polishing) locked after a spawn / a use (SpecialConfig.Lock), while a match is live
	local lockedUntil = record.LockedUntil
	if lockedUntil ~= nil and time < lockedUntil and lockEnforced() then
		return reject(combatantId, "Locked")
	end
	local gauge = record.Gauge
	SpecialGauge.SetCost(gauge, costOf(combatantId))
	if not SpecialGauge.IsReady(gauge) then
		report(player, "Special.NotReady", "Low", string.format("gauge %.3f", SpecialGauge.Fraction(gauge)))
		return reject(combatantId, "NotReady")
	end
	-- Chat 24B (S2): the special's motion is exempt from the movement checks, so they run now: a teleport
	-- made just before the request is pulled back before the special starts from the root.
	if player ~= nil then
		protect("MovementValidationService:CheckNow", function()
			MovementValidationService:CheckNow(combatantId)
		end)
	end

	local points = gauge.Points
	SpecialGauge.Consume(gauge)
	gauge.Active = true
	local active: Active = {
		CombatantId = combatantId,
		SpecialId = use.SpecialId,
		Definition = definition,
		StartedAt = time,
		Data = nil,
	}
	record.Active = active
	record.Behaviour = behaviour
	local root = CharacterService:GetRootPart(combatantId)
	fireEvent(combatantId, use.SpecialId, "Activate", if root ~= nil then ShotMath.GetFeet(root.Position) else nil, {
		Kind = definition.Kind,
	})
	-- The special owns the body: charges, rolls and streams in progress are dropped (INKWAVE HEAD).
	protect("WeaponService:ResetCombatant", function()
		WeaponService:ResetCombatant(combatantId)
	end)
	local ok, started, reason = pcall(behaviour.Start, context, active, use)
	if not ok or started ~= true then
		if not ok then
			log:Error("%s start failed: %s", use.SpecialId, tostring(started))
			-- (audit 2026-11-13, Lows: server_match#44) a Start that threw part way may hold the body (SpecialLocked, the root
			-- anchored): the cancel guard gives it back as cancelActive does (the behaviour's Cancel, then never a living
			-- combatant left SpecialLocked); unlike a cancel, the gauge is still refunded and no use lock follows
			protect(use.SpecialId .. " cancel", function()
				behaviour.Cancel(context, active, "StartFailed")
			end)
			if CharacterService:GetState(combatantId) == CharacterState.Id.SpecialLocked and DamageService:IsAlive(combatantId) then
				CharacterService:SetState(combatantId, CharacterState.Id.KidAir, "SpecialCancel")
			end
		end
		gauge.Points = points
		finish(record)
		fireEvent(combatantId, use.SpecialId, "Cancel", nil, { Reason = "StartFailed" })
		return reject(combatantId, if ok and type(reason) == "string" then reason else "StartFailed")
	end
	publish(record)
	stats.Activated += 1
	SpecialService.Activated:Fire(combatantId, use.SpecialId)
	return true, nil
end

local function submitAction(combatantId: CombatantId, player: Player?, request: any): (boolean, string?)
	local shapeOk, shapeProblem = validateAction(request)
	if not shapeOk then
		report(player, "Special.Malformed", "Medium", tostring(shapeProblem))
		return reject(combatantId, "Malformed")
	end
	local action = request :: SpecialActionRequest
	local record = recordFor(combatantId)
	if record == nil then
		return reject(combatantId, "NoCombatant")
	end
	local sequenceOk, sequenceReason = RequestGate.CheckSequence(record.Entry, "Action", action.Seq)
	if not sequenceOk then
		local reason = sequenceReason or "Duplicate"
		report(player, "Special.Sequence", if reason == "Duplicate" then "Low" else "Medium", string.format("action Seq %s (%s)", tostring(action.Seq), reason))
		return reject(combatantId, reason)
	end
	if not RequestGate.CheckClock(action.ClientTime, now(), nil, SpecialConfig.Framework.MaxFutureSkew) then
		report(player, "Special.ClockSkew", "Low", "action ClientTime outside the allowed skew")
		return reject(combatantId, "ClockSkew")
	end
	local active = record.Active
	local behaviour = record.Behaviour
	if active == nil or behaviour == nil or active.SpecialId ~= action.SpecialId then
		return reject(combatantId, "NotActive") -- normal race after a special ended: not reported
	end
	local handler = behaviour.Action
	if handler == nil then
		-- Chat 24B (SA): reported (Low, Lag class: a Steer racing the end of the special's phase).
		report(player, "Special.Action", "Low", string.format("%s takes no %s", active.SpecialId, action.Action))
		return reject(combatantId, "BadAction")
	end
	local ok, accepted, reason = pcall(handler, context, active, action)
	if not ok then
		log:Error("%s action failed: %s", active.SpecialId, tostring(accepted))
		return reject(combatantId, "ActionFailed")
	end
	if accepted ~= true then
		local why = if type(reason) == "string" then reason else "BadAction"
		report(player, "Special.Action", "Low", string.format("%s %s refused: %s", active.SpecialId, action.Action, why))
		return reject(combatantId, why)
	end
	stats.ActionsAccepted += 1
	return true, nil
end

function SpecialService:SubmitUse(combatantId: CombatantId, request: SpecialUseRequest): (boolean, string?)
	if type(combatantId) ~= "number" then
		error("SpecialService:SubmitUse: combatantId must be a CombatantId", 2)
	end
	return submitUse(combatantId, playerOf(combatantId), request)
end

function SpecialService:SubmitAction(combatantId: CombatantId, request: SpecialActionRequest): (boolean, string?)
	if type(combatantId) ~= "number" then
		error("SpecialService:SubmitAction: combatantId must be a CombatantId", 2)
	end
	return submitAction(combatantId, playerOf(combatantId), request)
end

------------------------------------------------------------------------------------------------
-- Gauge API
------------------------------------------------------------------------------------------------

function SpecialService:GetCharge(id: CombatantId): number
	local record = records[id]
	return if record ~= nil then SpecialGauge.Fraction(record.Gauge) else 0
end

function SpecialService:IsReady(id: CombatantId): boolean
	local record = records[id]
	return record ~= nil and SpecialGauge.IsReady(record.Gauge)
end

function SpecialService:AddCharge(id: CombatantId, points: number)
	if type(points) ~= "number" or points ~= points then
		error("SpecialService:AddCharge: points must be a number", 2)
	end
	local record = recordFor(id)
	if record == nil then
		return
	end
	local added = SpecialGauge.AddPoints(record.Gauge, points)
	if added > 0 then
		stats.PointsCharged += added
		publish(record)
	end
end

-- Additive (dev commands, specs): sets the gauge to a fraction of the current cost.
function SpecialService:SetCharge(id: CombatantId, fraction: number)
	if type(fraction) ~= "number" or fraction ~= fraction then
		error("SpecialService:SetCharge: fraction must be a number", 2)
	end
	local record = recordFor(id)
	if record == nil then
		return
	end
	SpecialGauge.SetCost(record.Gauge, costOf(id))
	SpecialGauge.SetFraction(record.Gauge, fraction)
	publish(record)
end

function SpecialService:GetPoints(id: CombatantId): number
	local record = records[id]
	return if record ~= nil then record.Gauge.Points else 0
end

function SpecialService:GetCost(id: CombatantId): number
	local record = records[id]
	return if record ~= nil then record.Gauge.Cost else costOf(id)
end

function SpecialService:GetActive(id: CombatantId): string?
	local record = records[id]
	local active = if record ~= nil then record.Active else nil
	return if active ~= nil then active.SpecialId else nil
end

-- Cuts a running special short (the gauge stays empty).
function SpecialService:Cancel(id: CombatantId, reason: string?)
	local record = records[id]
	if record ~= nil then
		cancelActive(record, reason or "Cancelled")
	end
end

-- Live Ink Tempest canisters and clouds (snapshots).
function SpecialService:GetStorms(): { any }
	local getWorld = InkTempest.GetWorld
	return getWorld()
end

function SpecialService:GetUseSequence(id: CombatantId): number
	local record = records[id]
	return if record ~= nil then RequestGate.PeekSequence(record.Entry, "Use") else 0
end

function SpecialService:GetStats(): Stats
	local copy = table.clone(stats)
	copy.Rejected = table.clone(stats.Rejected)
	return copy
end

function SpecialService:ResetStats()
	stats = freshStats()
end

-- Specs only: hand a combatant's Use / Action Seq back (a live player's client keeps its own count).
-- (2026-10-07, Gameplay Polishing) ServerTime before which the special is locked (nil: not locked).
function SpecialService:GetLockedUntil(id: CombatantId): number?
	local record = records[id]
	return if record ~= nil then record.LockedUntil else nil
end

-- (2026-10-16, GameplayHUDNew D9) seconds the special stays locked after a spawn / a use (SpecialConfig.Lock; the
-- HUD's cooldown length). Specs may pass a Lock-shaped table to check the UseSeconds fallback.
function SpecialService:GetLockSeconds(kind: "Spawn" | "Use", lock: any?, specialId: string?): number
	return lockSeconds(kind, lock, specialId) -- (2026-11-03) specialId: that special's own Cooldown when it has one
end

-- (2026-10-16, GameplayHUDNew D9) spec-only: lock `id` the way a spawn / a use at `time` (default now) does.
function SpecialService:_LockAfter(id: CombatantId, kind: "Spawn" | "Use", time: number?)
	assert(RunService:IsStudio(), "SpecialService:_LockAfter is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
	local record = recordFor(id)
	if record ~= nil then
		lockFrom(record, time or now(), kind)
	end
end

-- spec-only: force the spawn / use lock on or off (nil: enforced only while a match is live).
function SpecialService:_SetLockEnforced(enforced: boolean?)
	assert(RunService:IsStudio(), "SpecialService:_SetLockEnforced is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
	lockOverride = enforced
end

-- spec-only: set (or clear, nil) a combatant's lock.
function SpecialService:_SetLockedUntil(id: CombatantId, untilTime: number?)
	assert(RunService:IsStudio(), "SpecialService:_SetLockedUntil is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
	local record = recordFor(id)
	if record ~= nil then
		setLock(record, untilTime)
	end
end

-- Admin panel 2026-10-08 (players helper, additive; CONTRACT.md §1 wave 2): lifts a combatant's spawn / use
-- lock now (as _SetLockedUntil(id, nil) does: LockedUntil and SpecialLockedUntil cleared). The gauge is left as it
-- is (the lock-end fill only runs for a lock that counts down), so a full gauge is usable at once.
function SpecialService:ClearLock(id: CombatantId)
	local record = recordFor(id) -- (audit 2026-11-12, server_match#54) not through the Studio-only _SetLockedUntil
	if record ~= nil then
		setLock(record, nil)
	end
end

-- (admin dashboard 2026-10-14) specs / diagnostics: one Infinite Special check of `id`, what every hook and the 0.5 s
-- check run. True when the power is on (lock cleared, gauge full unless its special runs); false: nothing changed.
function SpecialService:_AdminRefill(id: CombatantId): boolean
	local record = recordFor(id)
	return record ~= nil and adminFill(record)
end

function SpecialService:_SetUseSequence(id: CombatantId, seq: number, stream: string?)
	assert(RunService:IsStudio(), "SpecialService:_SetUseSequence is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
	local record = recordFor(id)
	if record ~= nil then
		RequestGate.SetSequence(record.Entry, stream or "Use", seq)
	end
end

-- Specs only: route special damage to a fake DamageService (nil restores the real one).
function SpecialService:_SetDamageSink(sink: DamageSink?)
	assert(RunService:IsStudio(), "SpecialService:_SetDamageSink is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
	damageSink = sink
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

local function onPainted(source: PaintTypes.PaintSource, result: PaintTypes.SplatResult)
	local id = source.CombatantId
	if id == nil or result.CellsClaimed <= 0 or not SpecialGauge.ChargesFrom(source.Kind, id) then
		return
	end
	local record = records[id]
	if record == nil then
		return
	end
	local added = SpecialGauge.AddPoints(record.Gauge, SpecialGauge.PointsForCells(result.CellsClaimed))
	if added > 0 then
		stats.PointsCharged += added
		publishPainted(record, os.clock())
	end
end

local function onEliminated(event: Combat.EliminationEvent)
	local record = records[event.VictimId]
	if record == nil then
		return
	end
	cancelActive(record, "Splatted")
	SpecialGauge.ApplyDeath(record.Gauge)
	publish(record)
	adminFill(record) -- (admin dashboard 2026-10-14) Infinite Special: no half gauge
end

local function onPhaseChanged()
	local phase = matchPhase()
	if phase == "Loading" and RULES.ResetOnMatchStart then
		for _, record in records do
			cancelActive(record, "MatchStart")
			SpecialGauge.Consume(record.Gauge)
			publish(record)
			setLock(record, nil) -- (2026-10-07) a new match starts unlocked (its spawns lock again)
			adminFill(record) -- (admin dashboard 2026-10-14) Infinite Special: full from the start
		end
		clearWorld(nil, "MatchStart")
	elseif MatchPhases.ControlsLocked(phase) then
		for _, record in records do
			cancelActive(record, "MatchPhase")
		end
		clearWorld(nil, "MatchPhase")
	end
end

function SpecialService:Init()
	for _, combatant in CharacterService:GetCombatants() do
		ensureRecord(combatant)
	end
	-- Chat 25: a client that finished loading gets the specials, canisters and clouds in progress.
	maid:Add(CharacterService.ClientReady:Connect(function(combatant: Combatant)
		local player = combatant.Player
		if player == nil or replay:Count() == 0 then
			return
		end
		local storms: { [number]: boolean } = {}
		for _, storm in InkTempest.GetWorld() do
			storms[storm.Id] = true
		end
		local entries = replay:Entries(function(key: any): boolean
			if type(key) == "number" then
				local record = records[key]
				return record ~= nil and record.Active ~= nil
			end
			return storms[tonumber(string.sub(key, 6)) or -1] == true -- "Storm<id>"
		end)
		for _, payload in entries do
			Net.Server.Fire(MESSAGE_EVENT, player, payload)
		end
	end))
	maid:Add(CharacterService.CombatantAdded:Connect(function(combatant: Combatant)
		ensureRecord(combatant)
	end))
	maid:Add(CharacterService.CombatantRemoving:Connect(function(combatant: Combatant)
		local record = records[combatant.Id]
		if record ~= nil then
			cancelActive(record, "Removed")
			for _, connection in record.Connections do
				connection:Disconnect()
			end
			records[combatant.Id] = nil
			pendingCharges[combatant.Id] = nil
		end
		clearWorld(combatant.Id, "OwnerRemoved")
	end))
	maid:Add(CharacterService.CharacterSpawned:Connect(function(combatant: Combatant?)
		queryDirty = true
		-- (2026-10-07, Gameplay Polishing) every spawn locks the special for SpecialConfig.Lock.Seconds
		if combatant ~= nil then
			local record = recordFor(combatant.Id)
			if record ~= nil then
				lockFrom(record, now(), "Spawn")
			end
		end
	end))
	maid:Add(CharacterService.CharacterRemoving:Connect(function(combatant: Combatant)
		queryDirty = true
		local record = records[combatant.Id]
		if record ~= nil and record.Active ~= nil then
			cancelActive(record, "CharacterRemoved")
		end
	end))
	maid:Add(PaintService.Painted:Connect(onPainted))
	maid:Add(DamageService.Eliminated:Connect(onEliminated))
	-- (admin dashboard 2026-10-14) Infinite Special switched on (or a powered player's new combatant): full at once
	maid:Add(Powers.Changed:Connect(function(_player: Player?, combatantId: number?, name: string, value: any)
		if name ~= "InfSpecial" or value ~= true or type(combatantId) ~= "number" then
			return
		end
		adminSpecial.Ids[combatantId] = true
		local record = recordFor(combatantId)
		if record ~= nil then
			adminFill(record)
		end
	end))
	maid:Add(ReplicatedStorage:GetAttributeChangedSignal(Keys.MatchAttributes.MatchPhase):Connect(onPhaseChanged))

	Net.Server.SetValidator(MESSAGE_USE, validateUse)
	Net.Server.SetValidator(MESSAGE_ACTION, validateAction)
	maid:Add(Net.Server.On(MESSAGE_USE, function(player: Player, payload: any)
		local combatant = CharacterService:GetCombatantByPlayer(player)
		if combatant ~= nil then
			submitUse(combatant.Id, player, payload)
		end
	end))
	maid:Add(Net.Server.On(MESSAGE_ACTION, function(player: Player, payload: any)
		local combatant = CharacterService:GetCombatantByPlayer(player)
		if combatant ~= nil then
			submitAction(combatant.Id, player, payload)
		end
	end))
end

function SpecialService:Start()
	maid:Add(RunService.Heartbeat:Connect(PerfProbe.Wrap("SpecialService", function(dt: number)
		queryAge += dt
		if queryAge >= QUERY_REFRESH_INTERVAL then
			queryAge = 0
			queryDirty = true
		end
		accumulator = math.min(accumulator + dt, STEP * MAX_STEPS)
		while accumulator >= STEP - 1e-9 do
			accumulator -= STEP
			stepOnce(STEP)
		end
		if next(pendingCharges) ~= nil then
			flushPendingCharges(os.clock())
		end
		-- (admin dashboard 2026-10-14) Infinite Special safety check: the powered combatants only (none: nothing runs)
		local powered = adminSpecial.Ids
		if next(powered) ~= nil then
			adminSpecial.Age += dt
			if adminSpecial.Age >= adminSpecial.Every then
				adminSpecial.Age = 0
				for id in powered do
					local record = records[id]
					if record == nil or not adminFill(record) then
						powered[id] = nil
					end
				end
			end
		end
	end)))
	-- Players already present when the service starts get their records (CombatantAdded covers later ones).
	for _, player in Players:GetPlayers() do
		local combatant = CharacterService:GetCombatantByPlayer(player)
		if combatant ~= nil then
			ensureRecord(combatant)
		end
	end
end

function SpecialService:Stop()
	maid:Cleanup()
	table.clear(pendingCharges)
	replay:Clear()
	for _, record in records do
		for _, connection in record.Connections do
			connection:Disconnect()
		end
	end
end

return SpecialService
