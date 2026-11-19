--!strict
--[[
	DamageModel — the combat-health rules behind DamageService: HP per combatant, damage (the only
	path that lowers HP), friendly-fire and protection rules, attribution and assists, eliminations
	(state, event, victim ink burst, remotes), regeneration, enemy-ink damage from the server's ground
	samples, and world deaths (sea, KillVolume parts) with kill credit.

	DamageService owns one instance built on its live Adapter; specs build their own on fakes. Every
	outside effect goes through the Environment, so this module never touches another service, a
	remote or the clock directly.

	Rules (INKWAVE @ 53b9aa3: Reference/INKWAVE_Weapons.md §F, INKWAVE_Movement.md §6, §8, §9, §10;
	GAMEPLAY.md Q5, Q8):
	  * ApplyDamage ignores unknown or dead victims and zero amounts. TeamService:CanDamage decides
	    friendly fire (never yourself): a rejected hit never lands (Blocked, no signal, no feedback).
	    SpawnProtected / Invulnerable block the hit (Blocked = true, Damaged fires, the attacker gets
	    an "immune" CombatFeedback); Armored multiplies the amount by the modifier's value.
	  * HP <= 0 eliminates: state Dead, one EliminationEvent (killer, assists = other combatants
	    hostile to the victim who damaged it within Health.AssistWindow), the victim bursts into the
	    killer's ink (credited to the killer), CombatantEliminated to everyone. Attackers may already
	    be dead (shots in flight), so two combatants can eliminate each other in the same step.
	  * Enemy ink: EnemyInk.DamagePerSecond while grounded on hostile ink, at most
	    DamageCapPerExposure per exposure (the budget decays off ink), never below MinHealth, none
	    while protected; standing in it holds the time since damage at RegenBlockTime.
	  * Regen: after Health.RegenDelay without damage, RegenRate (RegenRateSubmerged when the state is
	    Submerged and Grounded, i.e. swimming in own ink; wall swimming uses RegenRate, as in INKWAVE).
	    Neither regen nor ink damage runs in Locked states (super jump, specials).
	  * Sea: feet below SeaDeath.Height with no solid map part below = eliminated; KillVolume parts
	    eliminate by position. The last attacker within SeaDeath.KillCreditWindow gets the splat.
	  * Aliveness follows the authoritative CharacterState: a combatant starts a new life (full HP)
	    when its state moves from a non-alive state (None, Dead, Respawning) to an alive one, and
	    leaves the fight silently (no event) when it becomes non-alive without an elimination.
	  * Wave H (Chat 32): 200 HP (PlayerConfig.Health). A request whose Tags carry a hit zone
	    ("Head" / "Body" / "Limb", Shared/Weapons/HitZones; the zone multiplier is already in Amount)
	    reports it to the attacker in CombatFeedback.Zone; CombatFeedback.Damage is the hit's damage
	    after armour (the number to show, overkill included); the EliminationEvent of a splat whose
	    finishing hit was a Head hit carries Headshot = true. Assists: unchanged (hostile damage within
	    Health.AssistWindow).
	  * Chat 42: every EliminationEvent carries KillerName / VictimName (display names at the splat) so the
	    kill feed never depends on a record the client may not have (a killer removed right after its kill).
	  * (2026-10-11, user request: base forcefields "actually do protect the players ... not to get spawn killed")
	    Environment.IsSheltered (optional; DamageService/Adapter -> Shared/Maps/BaseFields.sheltered): a hit with an
	    attacker that it rules sheltered (the victim stands in its own team's base zone, or the hit came out of the
	    attacker's own base zone) is blocked like spawn protection (Blocked = true, Damaged fires, immune feedback).
	  * (2026-10-14, admin dashboard N10; reference/admin_dashboard/PLAN.md §5.2) Environment.OneShot (optional;
	    DamageService/Adapter -> the admin OneShot power): a Weapon / Bomb hit by an attacker it flags takes every HP
	    left. It runs after friendly fire, the base shelter, SpawnProtected / Invulnerable and armour, so those still win.
	  * Chat 46: before a sea / kill-volume splat the world-death guard (SetWorldDeathGuard; RespawnService's fall
	    guard) may claim the fall — a player falling right after its spawn is put back on it — and then nothing
	    happens here (no state change, no event, no remote). The guard must not yield; a guard error is logged
	    (throttled) and the splat goes on. Forced Kill calls are never guarded.
	  * (2026-10-16, Teleporting InkShot D9; reference/teleport_inkshot/build/incombat/CHANGES.md) InCombat: a landed
	    Weapon / Bomb / Special hit (HP lost, not blocked) puts the victim and a living attacker in combat for
	    CombatWindow.Seconds (4 s): the record attribute InCombat is true meanwhile, written only when it changes. A
	    splat, a new life, ResetHealth and leaving the fight end the window (_clearHistory); Step ends expired ones;
	    SetCombatTracking(false) (DamageService: match phases that lock controls) ends every window and ignores hits
	    until it is true again.
	Owner: Chat 08.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Paint = require(ReplicatedStorage.Shared.Types.Paint)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local HitZones = require(ReplicatedStorage.Shared.Weapons.HitZones)
local CombatWindow = require(script.Parent.CombatWindow) -- (2026-10-16) InCombat

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type Connection = Core.Connection
type Signal<T...> = Core.Signal<T...>
type StateId = CharacterState.StateId
type DamageRequest = Combat.DamageRequest
type DamageResult = Combat.DamageResult
type DamageSourceKind = Combat.DamageSourceKind
type EliminationEvent = Combat.EliminationEvent
type PaintSource = Paint.PaintSource
type SplatSpec = Paint.SplatSpec
type InkRelation = Paint.InkRelation

-- MovementValidationService:GetGroundSample (CONTRACTS §6).
export type GroundSample = {
	Grounded: boolean,
	OwnerId: number,
	Relation: InkRelation,
	Normal: Vector3?,
	Part: BasePart?,
}

--[[
	Everything DamageModel needs from the outside world. The live one is DamageService/Adapter;
	specs pass fakes. Functions must not yield.
]]
export type Environment = {
	Clock: () -> number, -- monotonic seconds (regen delay, assists, kill credit)
	ServerNow: () -> number, -- workspace:GetServerTimeNow() (event timestamps)

	-- CharacterService
	GetCombatant: (id: CombatantId) -> Combatant?,
	GetCombatants: () -> { Combatant },
	GetState: (id: CombatantId) -> StateId,
	SetState: (id: CombatantId, state: StateId, reason: string) -> boolean,
	HasModifier: (id: CombatantId, name: string) -> boolean,
	GetModifierValue: (id: CombatantId, name: string) -> number?,
	GetFeetPosition: (id: CombatantId) -> Vector3?, -- bottom of the character's root, nil without a character
	CombatantAdded: Signal<Combatant>?,
	CombatantRemoving: Signal<Combatant>?,
	StateChanged: Signal<Combatant, StateId, StateId>?,

	-- MovementValidationService (server ground sample; never the client's claim)
	GetGroundSample: (id: CombatantId) -> GroundSample?,

	-- TeamService
	CanDamage: (attackerId: CombatantId, victimId: CombatantId) -> boolean,
	AreHostile: (a: CombatantId, b: CombatantId) -> boolean,
	GetPaintOwnerId: (id: CombatantId) -> number,

	-- PaintService
	Paint: (source: PaintSource, spec: SplatSpec) -> (),

	-- Active map (MapService): KillVolume parts and solid ground for the sea check
	IsInKillVolume: (position: Vector3) -> boolean,
	-- (2026-10-11, base forcefields) true = the base forcefields shelter this hit's victim from it (blocked); nil = never
	IsSheltered: ((request: DamageRequest) -> boolean)?,
	-- (2026-10-14, admin dashboard N10) true = this attacker's Weapon / Bomb hits splat (admin OneShot); nil = never
	OneShot: ((attackerId: CombatantId) -> boolean)?,
	HasGroundBelow: (origin: Vector3, length: number) -> boolean,

	-- Remotes (server -> client only)
	FireAll: (name: string, payload: any) -> (),
	FireTo: (player: Player, name: string, payload: any) -> (),

	Logger: Log.Logger?,
}

export type Signals = {
	Damaged: Signal<DamageRequest, DamageResult>,
	Eliminated: Signal<EliminationEvent>,
}

-- (Chat 46) What a world death would have been: the sea, or a KillVolume part of the map.
export type WorldCause = "Sea" | "KillVolume"

-- (Chat 46) True = the fall is handled elsewhere (the player is put back on its spawn): no splat. Must not yield.
export type WorldDeathGuard = (id: CombatantId, cause: WorldCause) -> boolean

type HealthRecord = {
	Id: CombatantId,
	Combatant: Combatant,
	Health: number,
	MaxHealth: number,
	Alive: boolean,
	LastState: StateId, -- the authoritative state as last observed
	LastDamageAt: number, -- Clock time of the last damage (NEVER = none)
	InkTaken: number, -- enemy-ink damage in the current exposure (cap budget)
	Attackers: { [CombatantId]: number }, -- attacker -> Clock time of their last applied damage
	LastAttackerId: CombatantId?,
	LastAttackedAt: number,
	Dirty: boolean, -- HP changed since the last attribute write (continuous changes)
	PublishedAt: number,
	CombatUntil: number, -- (2026-10-16) Clock time the in-combat window ends (CombatWindow.Never = none)
	InCombat: boolean, -- (2026-10-16) the InCombat attribute as last written
}

type Cause = {
	SourceKind: DamageSourceKind,
	KillerId: CombatantId?,
	WeaponId: string?,
	SubWeaponId: string?,
	SpecialId: string?,
	FallbackPosition: Vector3?,
	Headshot: boolean?, -- wave H: the finishing hit was a Head zone hit
}

type ModelData = {
	_env: Environment,
	_signals: Signals,
	_log: Log.Logger,
	_records: { [CombatantId]: HealthRecord },
	_connections: { Connection },
	_destroyed: boolean,
	_worldGuard: WorldDeathGuard?, -- (Chat 46)
	_guardErrorAt: number, -- (Chat 46) Clock time of the last logged guard error
	_combatOff: boolean, -- (2026-10-16) SetCombatTracking(false): hits start no in-combat window
	_leaveCredit: boolean?, -- (audit 2026-11-13, round 5: server_match#20) SetLeaveKillCredit's override of LEAVE_KILL_CREDIT
}

local GUARD_ERROR_INTERVAL = 5 -- (Chat 46) seconds between repeated guard error lines

local HEALTH = PlayerConfig.Health
local ENEMY_INK = PlayerConfig.EnemyInk
local SEA = PlayerConfig.SeaDeath
-- (audit 2026-11-13, round 5: server_match#20) a combatant that leaves the fight without an elimination (its character lost
-- below the destroy height, the player gone) while a recent attacker could still damage it is an Environment
-- elimination credited to that attacker (SeaDeath.KillCreditWindow, as a sea death), so a losing client can't deny
-- the kill. false = no event, no credit (today). Turn on only after a live check of a leave mid-fight.
local LEAVE_KILL_CREDIT = false
local RESPAWN = PlayerConfig.Respawn
local STATE = CharacterState.Id
local MODIFIER = CharacterState.Modifier
local ATTRIBUTES = Keys.CombatantAttributes

local NEVER = -math.huge

local SOURCE_KINDS: { [string]: boolean } = {
	Weapon = true,
	Bomb = true,
	Special = true,
	EnemyInk = true,
	Environment = true,
	System = true,
}

-- Paint kind of a victim burst: server-generated combat paint credited to the killer (turf points
-- and, per INKWAVE, special charge — see the handoff for SpecialService).
local BURST_PAINT_KIND: Paint.PaintSourceKind = "System"

-- (2026-10-14, admin dashboard N10) the damage kinds the admin One Shot power turns into splats
local ONE_SHOT_KINDS: { [string]: boolean } = { Weapon = true, Bomb = true }

local DamageModel = {}
DamageModel.__index = DamageModel

export type DamageModel = typeof(setmetatable({} :: ModelData, DamageModel))

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isInteger(value: any): boolean
	return isFiniteNumber(value) and value % 1 == 0
end

local function isAliveState(state: StateId?): boolean
	local info = if state ~= nil then CharacterState.Info[state] else nil
	return info ~= nil and info.Alive
end

local function checkId(value: any, method: string, label: string)
	if not isInteger(value) then
		error(string.format("DamageService:%s: %s must be an integer CombatantId (got %s)", method, label, tostring(value)), 3)
	end
end

local function checkOptionalString(value: any, label: string)
	if value ~= nil and type(value) ~= "string" then
		error(string.format("DamageService:ApplyDamage: %s must be a string or nil (got %s)", label, typeof(value)), 4)
	end
end

local function checkRequest(request: any)
	if type(request) ~= "table" then
		error("DamageService:ApplyDamage: request must be a DamageRequest table (got " .. typeof(request) .. ")", 3)
	end
	if not isInteger(request.VictimId) then
		error("DamageService:ApplyDamage: VictimId must be an integer CombatantId (got " .. tostring(request.VictimId) .. ")", 3)
	end
	if request.AttackerId ~= nil and not isInteger(request.AttackerId) then
		error("DamageService:ApplyDamage: AttackerId must be an integer CombatantId or nil (got " .. tostring(request.AttackerId) .. ")", 3)
	end
	if not isFiniteNumber(request.Amount) then
		error("DamageService:ApplyDamage: Amount must be a finite number (got " .. tostring(request.Amount) .. ")", 3)
	end
	if request.Amount < 0 then
		error("DamageService:ApplyDamage: Amount must be >= 0 (got " .. tostring(request.Amount) .. ")", 3)
	end
	if type(request.SourceKind) ~= "string" or not SOURCE_KINDS[request.SourceKind] then
		error("DamageService:ApplyDamage: SourceKind must be a DamageSourceKind (got " .. tostring(request.SourceKind) .. ")", 3)
	end
	checkOptionalString(request.WeaponId, "WeaponId")
	checkOptionalString(request.SubWeaponId, "SubWeaponId")
	checkOptionalString(request.SpecialId, "SpecialId")
	local source = request.SourcePosition
	if source ~= nil and (typeof(source) ~= "Vector3" or not (isFiniteNumber(source.X) and isFiniteNumber(source.Y) and isFiniteNumber(source.Z))) then
		error("DamageService:ApplyDamage: SourcePosition must be a finite Vector3 or nil", 3)
	end
	if request.Tags ~= nil and type(request.Tags) ~= "table" then
		error("DamageService:ApplyDamage: Tags must be an array of strings or nil", 3)
	end
end

local function noEffect(health: number): DamageResult
	return { Applied = 0, Blocked = false, Killed = false, VictimHealth = health }
end

local function setIfChanged(instance: Instance, name: string, value: any)
	if instance:GetAttribute(name) ~= value then
		instance:SetAttribute(name, value)
	end
end

------------------------------------------------------------------------------------------------
-- Construction and lifecycle
------------------------------------------------------------------------------------------------

function DamageModel.new(env: Environment, signals: Signals): DamageModel
	local self = setmetatable({
		_env = env,
		_signals = signals,
		_log = env.Logger or Log.new("DamageService"),
		_records = {},
		_connections = {},
		_destroyed = false,
		_worldGuard = nil,
		_guardErrorAt = NEVER,
		_combatOff = false,
		_leaveCredit = nil,
	} :: ModelData, DamageModel)
	return self
end

-- (Chat 46) Sets (nil clears) the guard asked before every sea / kill-volume splat (see the header).
function DamageModel.SetWorldDeathGuard(self: DamageModel, guard: WorldDeathGuard?)
	if guard ~= nil and type(guard) ~= "function" then
		error("DamageService:SetWorldDeathGuard: guard must be a function or nil (got " .. typeof(guard) .. ")", 3)
	end
	self._worldGuard = guard
end

-- Wires the CharacterService signals (combatants joining/leaving, authoritative state changes).
function DamageModel.Connect(self: DamageModel)
	local env = self._env
	local function connect(signal: any, handler: (...any) -> ())
		if type(signal) == "table" and type(signal.Connect) == "function" then
			table.insert(self._connections, signal:Connect(handler))
		end
	end
	connect(env.CombatantAdded, function(combatant: Combatant)
		if not self._destroyed then
			self:Track(combatant)
		end
	end)
	connect(env.CombatantRemoving, function(combatant: Combatant)
		if not self._destroyed and type(combatant) == "table" and isInteger(combatant.Id) then
			self:Untrack(combatant.Id)
		end
	end)
	connect(env.StateChanged, function(combatant: Combatant)
		-- Reads the current state rather than the event's, so late or duplicate events are harmless.
		local record = if not self._destroyed and type(combatant) == "table" then self._records[combatant.Id] else nil
		if record ~= nil then
			self:_reconcile(record)
		end
	end)
end

-- Tracks every combatant that already exists (registered before the signals were connected).
function DamageModel.TrackExisting(self: DamageModel)
	for _, combatant in self._env.GetCombatants() do
		self:Track(combatant)
	end
end

function DamageModel.Destroy(self: DamageModel)
	self._destroyed = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	table.clear(self._records)
end

------------------------------------------------------------------------------------------------
-- Combatant records
------------------------------------------------------------------------------------------------

-- Starts tracking a combatant (idempotent). Its HP follows its current state: full when alive.
function DamageModel.Track(self: DamageModel, combatant: Combatant): HealthRecord?
	if type(combatant) ~= "table" or not isInteger(combatant.Id) then
		return nil
	end
	local existing = self._records[combatant.Id]
	if existing ~= nil then
		existing.Combatant = combatant
		return existing
	end
	local state = self._env.GetState(combatant.Id)
	local alive = isAliveState(state)
	local record: HealthRecord = {
		Id = combatant.Id,
		Combatant = combatant,
		Health = if alive then HEALTH.Max else 0,
		MaxHealth = HEALTH.Max,
		Alive = alive,
		LastState = state,
		LastDamageAt = NEVER,
		InkTaken = 0,
		Attackers = {},
		LastAttackerId = nil,
		LastAttackedAt = NEVER,
		Dirty = false,
		PublishedAt = NEVER,
		CombatUntil = CombatWindow.Never,
		InCombat = false,
	}
	self._records[combatant.Id] = record
	self:_publish(record, true)
	self:_publishCombat(record, false, true) -- (2026-10-16) every record carries InCombat = false
	return record
end

--[[
	Forgets a combatant that is leaving (disconnect, bot removal): no elimination, and its id is
	purged from everyone else's attacker history so it can never be credited later.
]]
function DamageModel.Untrack(self: DamageModel, id: CombatantId)
	self._records[id] = nil
	for _, record in self._records do
		record.Attackers[id] = nil
		if record.LastAttackerId == id then
			record.LastAttackerId = nil
			record.LastAttackedAt = NEVER
		end
	end
end

function DamageModel.IsTracked(self: DamageModel, id: CombatantId): boolean
	return self._records[id] ~= nil
end

-- The record for `id`, tracking an existing combatant lazily (robust to signal ordering).
function DamageModel._resolve(self: DamageModel, id: CombatantId): HealthRecord?
	local record = self._records[id]
	if record ~= nil then
		return record
	end
	local combatant = self._env.GetCombatant(id)
	if combatant == nil then
		return nil
	end
	return self:Track(combatant)
end

function DamageModel._reconcile(self: DamageModel, record: HealthRecord)
	local state = self._env.GetState(record.Id)
	if state ~= record.LastState then
		self:_applyState(record, state)
	end
end

function DamageModel._applyState(self: DamageModel, record: HealthRecord, state: StateId)
	local previous = record.LastState
	record.LastState = state
	local nowAlive = isAliveState(state)
	if nowAlive and not isAliveState(previous) then
		if not record.Alive then
			-- A new life: the first spawn or a respawn moved the combatant out of None/Dead/Respawning.
			record.Alive = true
			record.Health = record.MaxHealth
			self:_clearHistory(record)
			self:_publish(record, true)
		end
	elseif not nowAlive and record.Alive then
		-- Left the fight without an elimination (despawned or reset elsewhere): no event, no credit.
		-- (audit 2026-11-13, round 5: server_match#20) unless LEAVE_KILL_CREDIT: while combat counts (never a match's reset) and a recent
		-- attacker could still damage it, the leave is an Environment elimination credited to that attacker
		local credit: EliminationEvent? = nil
		local creditOn = if self._leaveCredit ~= nil then self._leaveCredit else LEAVE_KILL_CREDIT
		if creditOn and not self._combatOff then
			local now = self._env.Clock()
			local killerId = self:_creditedAttacker(record, now)
			if killerId ~= nil then
				credit = self:_leaveEvent(record, killerId, now) -- before the history is cleared (assists)
			end
		end
		record.Alive = false
		record.Health = 0
		self:_clearHistory(record)
		self:_publish(record, true)
		if credit ~= nil then
			self._signals.Eliminated:Fire(credit)
			self._env.FireAll("CombatantEliminated", credit)
		end
	end
end

-- (audit 2026-11-13, round 5: server_match#20) The Environment elimination of a combatant that left the fight: no state change (it is
-- already out), no victim burst (there is no body); the same fields as _markEliminated's event.
function DamageModel._leaveEvent(self: DamageModel, record: HealthRecord, killerId: CombatantId, now: number): EliminationEvent
	local env = self._env
	local victimId = record.Id
	local assists = self:_collectAssists(record, killerId, now)
	table.freeze(assists)
	local event: EliminationEvent = {
		VictimId = victimId,
		KillerId = killerId,
		AssistIds = assists,
		SourceKind = "Environment",
		WeaponId = nil,
		SubWeaponId = nil,
		SpecialId = nil,
		Position = env.GetFeetPosition(victimId) or Vector3.zero,
		ServerTime = env.ServerNow(),
		Headshot = nil,
		KillerName = self:_displayName(killerId),
		VictimName = self:_displayName(victimId),
	}
	table.freeze(event)
	return event
end

function DamageModel._clearHistory(self: DamageModel, record: HealthRecord)
	table.clear(record.Attackers)
	record.LastAttackerId = nil
	record.LastAttackedAt = NEVER
	record.LastDamageAt = NEVER
	record.InkTaken = 0
	-- (2026-10-16) a splat, a new life, a reset or leaving the fight ends the in-combat window
	record.CombatUntil = CombatWindow.Never
	self:_publishCombat(record, false)
end

--[[
	Writes HP / MaxHP to the combatant record (continuous changes throttled). The Alive attribute is
	CharacterService's: it is derived from the same authoritative state this model follows.
]]
function DamageModel._publish(self: DamageModel, record: HealthRecord, force: boolean, now: number?)
	local time = now or self._env.Clock()
	if not force then
		if not record.Dirty then
			return
		end
		local reachedFull = record.Health >= record.MaxHealth
		if not reachedFull and time - record.PublishedAt < HEALTH.ReplicationInterval then
			return
		end
	end
	record.Dirty = false
	record.PublishedAt = time
	local folder: any = record.Combatant.Record
	if typeof(folder) == "Instance" then
		setIfChanged(folder, ATTRIBUTES.HP, record.Health)
		setIfChanged(folder, ATTRIBUTES.MaxHP, record.MaxHealth)
	end
end

------------------------------------------------------------------------------------------------
-- In combat (2026-10-16, Teleporting InkShot D9; the rules are CombatWindow's)
------------------------------------------------------------------------------------------------

-- Writes the InCombat attribute when `active` differs from the last write (`force`: always, e.g. a new record).
function DamageModel._publishCombat(_self: DamageModel, record: HealthRecord, active: boolean, force: boolean?)
	if active == record.InCombat and force ~= true then
		return
	end
	record.InCombat = active
	local folder: any = record.Combatant.Record
	if typeof(folder) == "Instance" then
		setIfChanged(folder, ATTRIBUTES.InCombat, active)
	end
end

-- Starts (or extends) a living combatant's window at `now`; dead and unknown combatants are skipped.
function DamageModel._enterCombat(self: DamageModel, id: CombatantId, now: number)
	local record = self:_resolve(id)
	if record == nil then
		return
	end
	self:_reconcile(record)
	if not record.Alive then
		return -- a splatted attacker's shots in flight, or the victim this hit splatted
	end
	record.CombatUntil = CombatWindow.extend(record.CombatUntil, now)
	self:_publishCombat(record, true)
end

-- A landed hit puts both sides in combat (CombatWindow.participants decides what counts).
function DamageModel._combatHit(self: DamageModel, request: DamageRequest, result: DamageResult, now: number)
	if self._combatOff then
		return
	end
	local victimId, attackerId = CombatWindow.participants(request, result)
	if victimId ~= nil then
		self:_enterCombat(victimId, now)
	end
	if attackerId ~= nil then
		self:_enterCombat(attackerId, now)
	end
end

-- Ends a window that ran out (every Step).
function DamageModel._stepCombat(self: DamageModel, record: HealthRecord, now: number)
	if record.InCombat and not CombatWindow.active(record.CombatUntil, now) then
		self:_publishCombat(record, false)
	end
end

--[[
	false ends every in-combat window and ignores hits until tracking is true again (DamageService: false while the
	match phase locks controls, i.e. time's up, results, reset, loading and intro); true only resumes.
]]
-- (audit 2026-11-13, round 5: server_match#20) Specs: LEAVE_KILL_CREDIT for this model (nil restores the constant).
function DamageModel.SetLeaveKillCredit(self: DamageModel, enabled: boolean?)
	self._leaveCredit = enabled
end

function DamageModel.SetCombatTracking(self: DamageModel, enabled: boolean)
	self._combatOff = not enabled
	if enabled then
		return
	end
	for _, record in self._records do
		record.CombatUntil = CombatWindow.Never
		self:_publishCombat(record, false)
	end
end

-- True while the combatant is alive and dealt or took weapon / ability damage within CombatWindow.Seconds.
function DamageModel.IsInCombat(self: DamageModel, id: CombatantId): boolean
	local record = self._records[id]
	return record ~= nil and record.Alive and CombatWindow.active(record.CombatUntil, self._env.Clock())
end

------------------------------------------------------------------------------------------------
-- Queries
------------------------------------------------------------------------------------------------

function DamageModel.GetHealth(self: DamageModel, id: CombatantId): number
	checkId(id, "GetHealth", "id")
	local record = self:_resolve(id)
	if record == nil then
		return 0
	end
	self:_reconcile(record)
	return record.Health
end

function DamageModel.GetMaxHealth(self: DamageModel, id: CombatantId): number
	checkId(id, "GetMaxHealth", "id")
	local record = self:_resolve(id)
	return if record then record.MaxHealth else HEALTH.Max
end

function DamageModel.IsAlive(self: DamageModel, id: CombatantId): boolean
	checkId(id, "IsAlive", "id")
	local record = self:_resolve(id)
	if record == nil then
		return false
	end
	self:_reconcile(record)
	return record.Alive
end

------------------------------------------------------------------------------------------------
-- Damage
------------------------------------------------------------------------------------------------

function DamageModel._isProtected(self: DamageModel, id: CombatantId): boolean
	local env = self._env
	return env.HasModifier(id, MODIFIER.SpawnProtected) or env.HasModifier(id, MODIFIER.Invulnerable)
end

function DamageModel._armoured(self: DamageModel, id: CombatantId, amount: number): number
	local env = self._env
	if not env.HasModifier(id, MODIFIER.Armored) then
		return amount
	end
	local factor = env.GetModifierValue(id, MODIFIER.Armored)
	if isFiniteNumber(factor) and (factor :: number) >= 0 then
		return amount * (factor :: number)
	end
	return amount -- an Armored modifier without a valid value changes nothing
end

-- Enemy-ink damage: capped per exposure, never below MinHealth, holds the regen timer.
function DamageModel._applyInk(_self: DamageModel, record: HealthRecord, amount: number, now: number): number
	record.LastDamageAt = math.max(record.LastDamageAt, now - ENEMY_INK.RegenBlockTime)
	local budget = ENEMY_INK.DamageCapPerExposure - record.InkTaken
	local room = record.Health - ENEMY_INK.MinHealth
	local applied = math.max(0, math.min(amount, budget, room))
	if applied > 0 then
		record.Health -= applied
		record.InkTaken += applied
		record.Dirty = true
	end
	return applied
end

--[[
	The ONLY way HP goes down. See the header for the rules. Raises on a malformed request
	(programming error); returns a no-effect result for unknown/dead victims and zero amounts.
]]
function DamageModel.ApplyDamage(self: DamageModel, request: DamageRequest): DamageResult
	checkRequest(request)
	local env = self._env
	local victimId = request.VictimId
	local record = self:_resolve(victimId)
	if record == nil then
		return noEffect(0)
	end
	self:_reconcile(record)
	if not record.Alive or request.Amount <= 0 then
		return noEffect(record.Health)
	end

	local attackerId = request.AttackerId
	if attackerId ~= nil and not env.CanDamage(attackerId, victimId) then
		-- Teammate without friendly fire, or yourself: the hit never lands.
		return { Applied = 0, Blocked = true, Killed = false, VictimHealth = record.Health }
	end

	-- (2026-10-11, base forcefields) a hostile hit into a base (or out of one) is blocked like spawn protection
	local shelter = env.IsSheltered
	local sheltered = attackerId ~= nil and shelter ~= nil and shelter(request) == true
	local amount = if sheltered or self:_isProtected(victimId) then 0 else self:_armoured(victimId, request.Amount)
	local zone: HitZones.HitZone? = HitZones.FromTags(request.Tags) :: any
	if amount <= 0 then
		local blocked: DamageResult = { Applied = 0, Blocked = true, Killed = false, VictimHealth = record.Health }
		self._signals.Damaged:Fire(request, blocked)
		self:_sendFeedback(request, record, blocked, zone, nil)
		return blocked
	end
	-- (2026-10-14, admin dashboard N10) One Shot: a flagged attacker's weapon / bomb hit takes every HP left (after the
	-- friendly-fire, shelter, protection and armour rules above, so all of those still win)
	local oneShot = env.OneShot
	if attackerId ~= nil and oneShot ~= nil and ONE_SHOT_KINDS[request.SourceKind] and oneShot(attackerId) then
		amount = math.max(amount, record.Health)
	end

	local now = env.Clock()
	local applied: number
	local killed = false
	if request.SourceKind == "EnemyInk" then
		-- Enemy ink can never splat and carries no attacker credit (INKWAVE).
		applied = self:_applyInk(record, amount, now)
	else
		applied = math.min(amount, record.Health)
		record.Health = math.max(0, record.Health - amount)
		record.LastDamageAt = now
		if attackerId ~= nil and attackerId ~= victimId then
			record.Attackers[attackerId] = now
			record.LastAttackerId = attackerId
			record.LastAttackedAt = now
		end
		killed = record.Health <= 0
	end

	-- State first, announcements last: a handler that re-enters sees a consistent (dead) victim.
	local event: EliminationEvent? = nil
	if killed then
		event = self:_markEliminated(record, {
			SourceKind = request.SourceKind,
			KillerId = attackerId,
			WeaponId = request.WeaponId,
			SubWeaponId = request.SubWeaponId,
			SpecialId = request.SpecialId,
			FallbackPosition = request.SourcePosition,
			Headshot = zone == "Head",
		}, now)
	else
		self:_publish(record, true, now)
	end
	local result: DamageResult = { Applied = applied, Blocked = false, Killed = killed, VictimHealth = record.Health }
	self:_combatHit(request, result, now) -- (2026-10-16) InCombat, before listeners hear of the hit
	self._signals.Damaged:Fire(request, result)
	self:_sendFeedback(request, record, result, zone, amount)
	if event ~= nil then
		self:_announce(event)
	end
	return result
end

--[[
	Hit marker / kill confirm to a human attacker; damage direction to a human victim. Wave H: `zone`
	(from the request's tags) and `damage` (the hit's damage after armour, nil when blocked) fill
	CombatFeedback.Zone / .Damage for the combat text.
]]
function DamageModel._sendFeedback(
	self: DamageModel,
	request: DamageRequest,
	record: HealthRecord,
	result: DamageResult,
	zone: HitZones.HitZone?,
	damage: number?
)
	local env = self._env
	local attackerId = request.AttackerId
	if attackerId ~= nil and attackerId ~= record.Id then
		local attacker = env.GetCombatant(attackerId)
		local player = if attacker then attacker.Player else nil
		if player ~= nil then
			env.FireTo(player, "CombatFeedback", {
				VictimId = record.Id,
				Amount = result.Applied,
				Killed = result.Killed,
				Blocked = result.Blocked,
				Position = env.GetFeetPosition(record.Id) or request.SourcePosition or Vector3.zero,
				Zone = zone,
				Damage = if damage ~= nil and not result.Blocked then math.floor(damage + 0.5) else nil,
			})
		end
	end
	if result.Applied > 0 then
		local victimPlayer = record.Combatant.Player
		if victimPlayer ~= nil then
			env.FireTo(victimPlayer, "DamageTaken", {
				AttackerId = attackerId,
				Amount = result.Applied,
				SourcePosition = request.SourcePosition,
				SourceKind = request.SourceKind,
			})
		end
	end
end

------------------------------------------------------------------------------------------------
-- Eliminations
------------------------------------------------------------------------------------------------

-- Other combatants hostile to the victim who damaged it within the assist window, by Id.
function DamageModel._collectAssists(self: DamageModel, record: HealthRecord, killerId: CombatantId?, now: number): { CombatantId }
	local env = self._env
	local ids: { CombatantId } = {}
	for attackerId, at in record.Attackers do
		if attackerId ~= killerId and attackerId ~= record.Id and now - at <= HEALTH.AssistWindow and env.AreHostile(attackerId, record.Id) then
			table.insert(ids, attackerId)
		end
	end
	table.sort(ids)
	return ids
end

-- The last attacker, if recent enough and still allowed to damage the victim (sea / volume credit).
function DamageModel._creditedAttacker(self: DamageModel, record: HealthRecord, now: number): CombatantId?
	local attackerId = record.LastAttackerId
	if attackerId ~= nil and now - record.LastAttackedAt <= SEA.KillCreditWindow and self._env.CanDamage(attackerId, record.Id) then
		return attackerId
	end
	return nil
end

-- (Chat 42) A combatant's display name for the elimination event: its health record's combatant, else the
-- live one; nil when unknown (the kill feed then falls back to the client's own cache).
function DamageModel._displayName(self: DamageModel, id: CombatantId?): string?
	if id == nil then
		return nil
	end
	local record = self._records[id]
	local combatant = if record ~= nil then record.Combatant else self._env.GetCombatant(id)
	local name = if combatant ~= nil then (combatant :: any).DisplayName else nil
	return if type(name) == "string" and name ~= "" then name else nil
end

--[[
	Marks the victim eliminated (HP 0, not alive, state Dead) and builds its event. Nothing is
	announced here: callers announce after their own bookkeeping so re-entrant handlers see a
	consistent world. (Chat 42) The event carries both display names (KillerName / VictimName).
]]
function DamageModel._markEliminated(self: DamageModel, record: HealthRecord, cause: Cause, now: number): EliminationEvent
	local env = self._env
	local victimId = record.Id
	local killerId = cause.KillerId
	if killerId == victimId then
		killerId = nil
	end
	local assists = self:_collectAssists(record, killerId, now)
	local position = env.GetFeetPosition(victimId) or cause.FallbackPosition or Vector3.zero

	record.Health = 0
	record.Alive = false
	self:_clearHistory(record)
	self:_publish(record, true, now)
	if not env.SetState(victimId, STATE.Dead, "Eliminated") then
		self._log:Warn("CharacterService refused Dead for combatant %d (state %s)", victimId, tostring(env.GetState(victimId)))
	end
	record.LastState = env.GetState(victimId)

	table.freeze(assists)
	local event: EliminationEvent = {
		VictimId = victimId,
		KillerId = killerId,
		AssistIds = assists,
		SourceKind = cause.SourceKind,
		WeaponId = cause.WeaponId,
		SubWeaponId = cause.SubWeaponId,
		SpecialId = cause.SpecialId,
		Position = position,
		ServerTime = env.ServerNow(),
		Headshot = if cause.Headshot == true then true else nil, -- wave H (Chat 32)
		KillerName = self:_displayName(killerId), -- Chat 42
		VictimName = self:_displayName(victimId),
	}
	-- Listeners share this table (MatchService clones it for the mode): never mutate it.
	table.freeze(event)
	return event
end

-- Victim burst in the killer's ink, then the Eliminated signal and the kill feed remote.
function DamageModel._announce(self: DamageModel, event: EliminationEvent)
	local env = self._env
	local killerId = event.KillerId
	if killerId ~= nil then
		local ownerId = env.GetPaintOwnerId(killerId)
		if ownerId ~= 0 then
			env.Paint(
				{ OwnerId = ownerId, CombatantId = killerId, Kind = BURST_PAINT_KIND },
				{ Position = event.Position, Radius = RESPAWN.VictimBurstRadius }
			)
		end
	end
	self._signals.Eliminated:Fire(event)
	env.FireAll("CombatantEliminated", event)
end

--[[
	Forced elimination (sea, kill volumes, mode rules, admin): bypasses protection, armour and
	friendly-fire rules. With no attacker, an "Environment" kill credits the last attacker within
	SeaDeath.KillCreditWindow. A dead or unknown victim is ignored. Returns the event, if any.
]]
function DamageModel.Kill(self: DamageModel, victimId: CombatantId, sourceKind: DamageSourceKind, attackerId: CombatantId?): EliminationEvent?
	checkId(victimId, "Kill", "victimId")
	if type(sourceKind) ~= "string" or not SOURCE_KINDS[sourceKind] then
		error("DamageService:Kill: sourceKind must be a DamageSourceKind (got " .. tostring(sourceKind) .. ")", 2)
	end
	if attackerId ~= nil then
		checkId(attackerId, "Kill", "attackerId")
	end
	local record = self:_resolve(victimId)
	if record == nil then
		return nil
	end
	self:_reconcile(record)
	if not record.Alive then
		return nil
	end
	local now = self._env.Clock()
	local killerId = attackerId
	if killerId == nil and sourceKind == "Environment" then
		killerId = self:_creditedAttacker(record, now)
	end
	local event = self:_markEliminated(record, { SourceKind = sourceKind, KillerId = killerId }, now)
	self:_announce(event)
	return event
end

------------------------------------------------------------------------------------------------
-- Healing
------------------------------------------------------------------------------------------------

-- Restores up to `amount` HP to a living combatant (never above max).
function DamageModel.Heal(self: DamageModel, id: CombatantId, amount: number)
	checkId(id, "Heal", "id")
	if not isFiniteNumber(amount) or amount < 0 then
		error("DamageService:Heal: amount must be a finite number >= 0 (got " .. tostring(amount) .. ")", 2)
	end
	local record = self:_resolve(id)
	if record == nil then
		return
	end
	self:_reconcile(record)
	if not record.Alive or amount == 0 then
		return
	end
	record.Health = math.min(record.MaxHealth, record.Health + amount)
	self:_publish(record, true)
end

--[[
	Clears the combat history (attackers, regen timer, ink exposure) and restores full HP to a
	living combatant. A dead combatant stays dead (it gets full HP when it respawns).
]]
function DamageModel.ResetHealth(self: DamageModel, id: CombatantId)
	checkId(id, "ResetHealth", "id")
	local record = self:_resolve(id)
	if record == nil then
		return
	end
	self:_reconcile(record)
	self:_clearHistory(record)
	if record.Alive then
		record.Health = record.MaxHealth
	end
	self:_publish(record, true)
end

------------------------------------------------------------------------------------------------
-- Simulation step (server tick)
------------------------------------------------------------------------------------------------

function DamageModel._ids(self: DamageModel): { CombatantId }
	local ids: { CombatantId } = {}
	for id in self._records do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

-- (Chat 46) Whether the world-death guard claims this fall (protected: an error means "not claimed").
function DamageModel._guarded(self: DamageModel, record: HealthRecord, cause: WorldCause, now: number): boolean
	local guard = self._worldGuard
	if guard == nil then
		return false
	end
	local ok, handled = pcall(guard, record.Id, cause)
	if not ok then
		if now - self._guardErrorAt >= GUARD_ERROR_INTERVAL then
			self._guardErrorAt = now
			self._log:Error("world-death guard failed for combatant %d: %s", record.Id, tostring(handled))
		end
		return false
	end
	return handled == true
end

-- Sea and kill volumes. Returns true when the combatant was eliminated (or its fall was claimed by the guard).
function DamageModel._checkWorld(self: DamageModel, record: HealthRecord, feet: Vector3, now: number): boolean
	local env = self._env
	local inVolume = env.IsInKillVolume(feet)
	local inSea = not inVolume
		and feet.Y < SEA.Height
		and not env.HasGroundBelow(feet + Vector3.new(0, SEA.GroundCheckWindow, 0), SEA.GroundProbeLength)
	if not inVolume and not inSea then
		return false
	end
	if self:_guarded(record, if inVolume then "KillVolume" else "Sea", now) then
		return true -- (Chat 46) put back on its spawn: no splat
	end
	local event = self:_markEliminated(record, {
		SourceKind = "Environment",
		KillerId = self:_creditedAttacker(record, now),
	}, now)
	self:_announce(event)
	return true
end

function DamageModel._stepEnemyInk(self: DamageModel, record: HealthRecord, dt: number, now: number)
	local sample = self._env.GetGroundSample(record.Id)
	local onEnemyInk = sample ~= nil and sample.Grounded == true and sample.Relation == "Hostile"
	if onEnemyInk and not self:_isProtected(record.Id) then
		self:_applyInk(record, ENEMY_INK.DamagePerSecond * dt, now)
	elseif record.InkTaken > 0 then
		record.InkTaken = math.max(0, record.InkTaken - ENEMY_INK.ExposureDecayPerSecond * dt)
	end
end

function DamageModel._stepRegen(_self: DamageModel, record: HealthRecord, dt: number, now: number, submerged: boolean)
	if record.Health >= record.MaxHealth or now - record.LastDamageAt < HEALTH.RegenDelay then
		return
	end
	local rate = if submerged then HEALTH.RegenRateSubmerged else HEALTH.RegenRate
	record.Health = math.min(record.MaxHealth, record.Health + rate * dt)
	record.Dirty = true
end

--[[
	One server tick: world deaths, enemy-ink damage, regeneration and throttled HP replication for
	every living combatant, in Id order.
]]
function DamageModel.Step(self: DamageModel, dt: number)
	if self._destroyed or not isFiniteNumber(dt) or dt < 0 then
		return
	end
	local env = self._env
	local now = env.Clock()
	for _, id in self:_ids() do
		local record = self._records[id]
		if record == nil then
			continue -- removed by a handler earlier in this step
		end
		self:_reconcile(record)
		self:_stepCombat(record, now) -- (2026-10-16) InCombat expiry
		if not record.Alive then
			continue
		end
		local feet = env.GetFeetPosition(id)
		if feet ~= nil and self:_checkWorld(record, feet, now) then
			continue
		end
		local info = CharacterState.Info[record.LastState]
		if info ~= nil and info.Speed ~= "Locked" then
			self:_stepEnemyInk(record, dt, now)
			-- INKWAVE actor.js:266,312: fast regen only while submerged on the ground (swimming in own
			-- ink); wall swimming regenerates at the normal rate.
			self:_stepRegen(record, dt, now, info.Submerged and info.Grounded)
		end
		self:_publish(record, false, now)
	end
end

return DamageModel
