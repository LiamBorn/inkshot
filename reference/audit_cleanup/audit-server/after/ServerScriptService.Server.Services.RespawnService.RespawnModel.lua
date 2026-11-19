--!strict
--[[
	RespawnModel — the respawn flow for every combatant (players and bots alike):

		eliminated (Dead) --delay--> Respawning --SpawnCharacter--> KidAir + SpawnProtected --> Respawned

	  * DamageService.Eliminated schedules the respawn at now + delay (SetDelay; default
	    PlayerConfig.Respawn.Time). The timer runs even while respawns are disabled, but a spawn only
	    starts while enabled (INKWAVE: respawn only while the match is playing). RespawnAt (record
	    attribute, ServerTime) is published while the respawn is pending and enabled.
	  * (2026-10-11, user request: auto respawn 5 s after the death screen's countdown reached 0, unless the player
	    pressed Respawn) The delay ends at the READY time: the countdown reaches 0 and RESPAWN NOW is allowed from
	    then (GetReadyTime; MatchService RespawnNowRules). The automatic respawn comes the environment's AutoGrace(id)
	    seconds later (players: PlayerConfig.Respawn.RespawnNow.AutoGrace; bots 0, so they respawn at the ready time).
	    RespawnReadyAt (record attribute) is published with RespawnAt, just before it. Retries, first spawns and the
	    release of a hold have no grace (ready = due).
	  * New combatants (CombatantAdded, or present at start) get an initial spawn as soon as
	    respawns are enabled. At boot (TrackExisting(true)) living combatants are re-spawned too:
	    their character came from Roblox's default loading, before CharacterAutoLoads was off.
	  * A living combatant whose state drops to None outside a spawn lost its character without an
	    elimination (its root fell out of the world, or another system despawned it): it comes back
	    after the delay, like after a death but without a kill-feed entry.
	  * SpawnNow spawns immediately, even while disabled, and cancels any pending timer. On a living
	    combatant it re-spawns it at its spawn point (match intro / reset).
	  * Never duplicates characters: one pending respawn and at most one SpawnCharacter call in flight
	    per combatant. A SpawnNow that arrives during a flight is coalesced into ONE follow-up spawn
	    after it. A flight whose combatant was eliminated or removed meanwhile is abandoned.
	  * SpawnCharacter may yield (players: LoadCharacter) and may deliver the character later
	    (returns nil, then CharacterService.CharacterSpawned): the flight waits up to
	    Respawn.CharacterTimeout. Errors and timeouts retry after Respawn.RetryDelay.
	  * A completed spawn moves a non-alive state to KidAir (a drop), adds SpawnProtected for the
	    match's RespawnRules.SpawnProtection (default PlayerConfig.Respawn.SpawnProtection) and fires
	    Respawned. DamageService grants full HP when the state becomes alive.
	  * CombatantRemoving forgets the combatant: nothing pending survives a disconnect.
	  * (Chat 28) SetHeld keeps a combatant out (QUIT MATCH bench): no timed respawn until SpawnNow or
	    SetHeld(false).
	  * (Chat 46) Safe spawns for humans (a friend who had just joined fell into the sea right after deploying):
	    every flight first runs the optional PrepareSpawn(id, feet) (may yield, bounded by the Adapter: the client
	    has been sent the map and the area around the spawn point), then spawns at that same point; a flight whose
	    combatant died, left or was superseded meanwhile is abandoned without a character. HandleWorldFall is
	    DamageService's guard before a sea / kill-volume splat: a player that falls right after a spawn
	    (Respawn.FallGuard) is put back on its spawn (a forced re-spawn) instead of being splatted.
	  * (admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §5.2 N12, D7 A) Instant Respawn: when the
	    environment's optional FastRespawn(id) answers a number of seconds, a life that ends is READY at once (RESPAWN NOW
	    allowed, the death screen's countdown at 0) and the automatic respawn comes that many seconds later (the Adapter:
	    1.5 s for a combatant with the admin power "FastRespawn", nil for everyone else), instead of the delay + grace.
	  * (audit 2026-11-13, decision 8, server_match#23; switch CANCEL_ABANDONED_SPAWNS) A flight abandoned by a death
	    (awaiting its character, or back without one after the life ended) cancels its spawn through the optional
	    CancelSpawn: a player's late character never attaches (it stays Dead until the respawn already scheduled).
	Owner: Chat 08 (safe spawns: Chat 46).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type Connection = Core.Connection
type Signal<T...> = Core.Signal<T...>
type StateId = CharacterState.StateId
type EliminationEvent = Combat.EliminationEvent

export type Environment = {
	Now: () -> number, -- ServerTime (workspace:GetServerTimeNow())

	-- CharacterService
	GetCombatant: (id: CombatantId) -> Combatant?,
	GetCombatants: () -> { Combatant },
	GetState: (id: CombatantId) -> StateId,
	SetState: (id: CombatantId, state: StateId, reason: string) -> boolean,
	AddModifier: (id: CombatantId, name: string, duration: number, value: number?) -> (),
	SpawnCharacter: (id: CombatantId, cframe: CFrame) -> Model?, -- may yield; raises on failure
	DespawnCharacter: (id: CombatantId) -> (),
	CombatantAdded: Signal<Combatant>?,
	CombatantRemoving: Signal<Combatant>?,
	CharacterSpawned: Signal<Combatant, Model>?,
	StateChanged: Signal<Combatant, StateId, StateId>?, -- lost characters (alive -> None outside a spawn)

	-- SpawnService
	GetSpawnCFrame: (id: CombatantId) -> CFrame,
	-- The running match's RespawnRules.SpawnProtection, else PlayerConfig.Respawn.SpawnProtection
	GetSpawnProtection: () -> number,
	-- (Chat 46) Optional; may yield (the Adapter bounds it): makes sure the combatant's client has the area
	-- around `feet` (the spawn FEET point) before its character is created. `replacing` = the combatant has a living
	-- character this spawn replaces (a match intro / reset re-spawn): it must not be held long (the old character may
	-- stand over a map that was just removed). Errors are logged; the spawn goes on.
	PrepareSpawn: ((id: CombatantId, feet: CFrame, replacing: boolean) -> ())?,
	-- (2026-10-11, respawn grace) Optional: seconds the automatic respawn waits after the ready time for this combatant
	-- (Adapter: PlayerConfig.Respawn.RespawnNow.AutoGrace for a player while RESPAWN NOW is on, 0 for bots). nil = 0.
	AutoGrace: ((id: CombatantId) -> number)?,
	-- (admin dashboard 2026-10-14) Optional: Instant Respawn. Seconds from the end of a life to the automatic respawn for
	-- this combatant, ready at once (Adapter: Adapter.FAST_RESPAWN_AUTO with the admin power, else nil). nil = normal.
	FastRespawn: ((id: CombatantId) -> number?)?,
	-- (audit 2026-11-13, decision 8, server_match#23) Optional: the flight was abandoned (its life ended while the
	-- character loaded): a player's late character must not attach (CharacterService:CancelSpawn). nil = no cancel.
	CancelSpawn: ((id: CombatantId) -> ())?,

	-- DamageService
	Eliminated: Signal<EliminationEvent>?,

	Logger: Log.Logger?,
}

export type Signals = {
	Respawned: Signal<Combatant>,
}

type Phase = "Idle" | "Spawning" | "Awaiting"

type Entry = {
	Id: CombatantId,
	Combatant: Combatant,
	DueAt: number?, -- pending spawn (ServerTime); nil = nothing pending
	ReadyAt: number?, -- (2026-10-11) its ready time (RESPAWN NOW allowed from here; = DueAt without a grace)
	Forced: boolean, -- the pending spawn ignores the enabled flag (SpawnNow retries)
	Phase: Phase,
	Flight: number, -- id of the current (or last) SpawnCharacter flight
	Life: number, -- increments on every elimination
	FlightLife: number, -- Life when the current flight started
	FlightForced: boolean,
	Requeued: boolean, -- SpawnNow arrived during a flight: spawn once more after it
	SawCharacter: boolean, -- CharacterSpawned arrived during the flight
	AwaitUntil: number,
	Failures: number,
	Held: boolean, -- (Chat 28) SetHeld: no timed respawn starts; SpawnNow releases it
	SpawnedAt: number, -- (Chat 46) Now() of the last completed spawn (-inf: none yet)
	Landed: boolean, -- (Chat 46) a grounded state since that spawn (the client had the floor)
	PutBacks: number, -- (Chat 46) falls put back in this life
	PutBack: boolean, -- (Chat 46) the current flight puts a fallen player back on its spawn
}

type ModelData = {
	_env: Environment,
	_signals: Signals,
	_log: Log.Logger,
	_entries: { [CombatantId]: Entry },
	_enabled: boolean,
	_delay: number,
	_flights: number,
	_connections: { Connection },
	_destroyed: boolean,
	_cancelAbandoned: boolean, -- (audit 2026-11-13, decision 8, server_match#23) CANCEL_ABANDONED_SPAWNS (a spec turns it off)
}

local RESPAWN = PlayerConfig.Respawn
local FALL_GUARD = PlayerConfig.Respawn.FallGuard
local STATE = CharacterState.Id
local MODIFIER = CharacterState.Modifier
local ATTRIBUTES = Keys.CombatantAttributes
-- (audit 2026-11-13, decision 8, server_match#23) switch: an abandoned spawn flight cancels its character (false = before:
-- a player's late character still attached and made the dead player alive, without spawn protection)
local CANCEL_ABANDONED_SPAWNS = true

local RespawnModel = {}
RespawnModel.__index = RespawnModel

export type RespawnModel = typeof(setmetatable({} :: ModelData, RespawnModel))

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

-- (Chat 46) A state only reachable with the map's geometry under / beside the character: on the ground, or swimming
-- up a wall. (Client-requested states, confirmed by the server's own ground sample.)
local function isLandedState(state: StateId?): boolean
	local info = if state ~= nil then CharacterState.Info[state] else nil
	return info ~= nil and info.Alive and (info.Grounded or info.Submerged)
end

function RespawnModel.new(env: Environment, signals: Signals): RespawnModel
	return setmetatable({
		_env = env,
		_signals = signals,
		_log = env.Logger or Log.new("RespawnService"),
		_entries = {},
		_enabled = true,
		_delay = RESPAWN.Time,
		_flights = 0,
		_connections = {},
		_destroyed = false,
		_cancelAbandoned = CANCEL_ABANDONED_SPAWNS,
	} :: ModelData, RespawnModel)
end

function RespawnModel.Connect(self: RespawnModel)
	local env = self._env
	local function connect(signal: any, handler: (...any) -> ())
		if type(signal) == "table" and type(signal.Connect) == "function" then
			table.insert(self._connections, signal:Connect(handler))
		end
	end
	connect(env.CombatantAdded, function(combatant: Combatant)
		if not self._destroyed then
			self:_onAdded(combatant)
		end
	end)
	connect(env.CombatantRemoving, function(combatant: Combatant)
		if not self._destroyed and type(combatant) == "table" then
			self._entries[combatant.Id] = nil
		end
	end)
	connect(env.CharacterSpawned, function(combatant: Combatant)
		if not self._destroyed and type(combatant) == "table" then
			self:_onCharacterSpawned(combatant.Id)
		end
	end)
	connect(env.Eliminated, function(event: EliminationEvent)
		if not self._destroyed and type(event) == "table" and isInteger(event.VictimId) then
			self:_onEliminated(event.VictimId)
		end
	end)
	connect(env.StateChanged, function(combatant: Combatant, newState: StateId, oldState: StateId)
		if not self._destroyed and type(combatant) == "table" and isInteger(combatant.Id) then
			self:_onStateChanged(combatant.Id, newState, oldState)
		end
	end)
end

--[[
	Tracks the combatants registered before the signals were connected: a first spawn for those
	without a life. With `respawnLiving` (boot) living ones are spawned too: their character came from
	Roblox's default loading before CharacterAutoLoads was turned off, so it stands on the default
	spawn instead of the team pad.
]]
function RespawnModel.TrackExisting(self: RespawnModel, respawnLiving: boolean?)
	for _, combatant in self._env.GetCombatants() do
		self:_onAdded(combatant)
		local entry = if respawnLiving == true then self._entries[combatant.Id] else nil
		if entry ~= nil and entry.Phase == "Idle" and entry.DueAt == nil then
			self:_schedule(entry, self._env.Now(), false)
		end
	end
end

function RespawnModel.Destroy(self: RespawnModel)
	self._destroyed = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	table.clear(self._entries)
end

------------------------------------------------------------------------------------------------
-- Entries
------------------------------------------------------------------------------------------------

function RespawnModel._track(self: RespawnModel, combatant: Combatant): Entry
	local existing = self._entries[combatant.Id]
	if existing ~= nil then
		return existing
	end
	local created: Entry = {
		Id = combatant.Id,
		Combatant = combatant,
		DueAt = nil,
		ReadyAt = nil,
		Forced = false,
		Phase = "Idle",
		Flight = 0,
		Life = 0,
		FlightLife = 0,
		FlightForced = false,
		Requeued = false,
		SawCharacter = false,
		AwaitUntil = 0,
		Failures = 0,
		Held = false,
		SpawnedAt = -math.huge,
		Landed = false,
		PutBacks = 0,
		PutBack = false,
	}
	self._entries[combatant.Id] = created
	return created
end

-- The entry for `id`, tracking an existing combatant lazily (robust to signal ordering).
function RespawnModel._entry(self: RespawnModel, id: CombatantId): Entry?
	local entry = self._entries[id]
	if entry ~= nil then
		return entry
	end
	local combatant = self._env.GetCombatant(id)
	if combatant == nil then
		return nil
	end
	return self:_track(combatant)
end

function RespawnModel._respawnTime(self: RespawnModel, entry: Entry): number?
	if entry.Phase ~= "Idle" or entry.DueAt == nil or not (self._enabled or entry.Forced) then
		return nil
	end
	return entry.DueAt
end

-- (2026-10-11, respawn grace) ServerTime from which the pending respawn may be asked for (nil whenever _respawnTime is).
function RespawnModel._readyTime(self: RespawnModel, entry: Entry): number?
	local dueAt = self:_respawnTime(entry)
	if dueAt == nil then
		return nil
	end
	local readyAt = entry.ReadyAt
	return if readyAt ~= nil and readyAt <= dueAt then readyAt else dueAt
end

-- Mirrors GetRespawnTime into the record's RespawnAt attribute ((2026-10-11) and GetReadyTime into RespawnReadyAt,
-- written first: a client that sees the new RespawnAt already has its ready time).
function RespawnModel._publish(self: RespawnModel, entry: Entry)
	local folder: any = entry.Combatant.Record
	if typeof(folder) ~= "Instance" then
		return
	end
	local ready = self:_readyTime(entry)
	if folder:GetAttribute(ATTRIBUTES.RespawnReadyAt) ~= ready then
		folder:SetAttribute(ATTRIBUTES.RespawnReadyAt, ready)
	end
	local value = self:_respawnTime(entry)
	if folder:GetAttribute(ATTRIBUTES.RespawnAt) ~= value then
		folder:SetAttribute(ATTRIBUTES.RespawnAt, value)
	end
end

-- `readyAt` (2026-10-11): the ready time when a grace follows it (nil: ready = due).
function RespawnModel._schedule(self: RespawnModel, entry: Entry, dueAt: number, forced: boolean, readyAt: number?)
	if entry.Held and not forced then
		-- (Chat 28) held: nothing timed is pending until the hold ends (SetHeld false / SpawnNow)
		entry.DueAt = nil
		entry.ReadyAt = nil
		entry.Forced = false
	else
		entry.DueAt = dueAt
		entry.ReadyAt = if readyAt ~= nil and readyAt <= dueAt then readyAt else dueAt
		entry.Forced = forced
	end
	self:_publish(entry)
end

-- (2026-10-11, respawn grace) The environment's AutoGrace for `id` (0 without one, or for a bad value).
function RespawnModel._graceFor(self: RespawnModel, id: CombatantId): number
	local grace = self._env.AutoGrace
	if grace == nil then
		return 0
	end
	local ok, seconds = pcall(grace, id)
	if not ok then
		self._log:Warn("AutoGrace(%d) failed (%s); no grace", id, tostring(seconds))
		return 0
	end
	return if isFiniteNumber(seconds) and seconds > 0 then seconds else 0
end

-- (2026-10-11, respawn grace) A life ended (elimination, lost character): ready after the delay, the automatic
-- respawn AutoGrace(id) seconds after that.
-- (admin dashboard 2026-10-14) The environment's FastRespawn for `id`: seconds to the automatic respawn (ready at once),
-- or nil (no entry, no power, an error or a bad value: the normal delay).
function RespawnModel._fastFor(self: RespawnModel, id: CombatantId): number?
	local fast = self._env.FastRespawn
	if fast == nil then
		return nil
	end
	local ok, seconds = pcall(fast, id)
	if not ok then
		self._log:Warn("FastRespawn(%d) failed (%s); the normal delay", id, tostring(seconds))
		return nil
	end
	return if isFiniteNumber(seconds) and seconds >= 0 then seconds else nil
end

function RespawnModel._scheduleAfterLife(self: RespawnModel, entry: Entry)
	local fast = self:_fastFor(entry.Id)
	if fast ~= nil then
		-- (admin dashboard 2026-10-14) Instant Respawn: ready now (RESPAWN NOW), the automatic respawn `fast` s later
		local now = self._env.Now()
		self:_schedule(entry, now + fast, false, now)
		return
	end
	local readyAt = self._env.Now() + self._delay
	self:_schedule(entry, readyAt + self:_graceFor(entry.Id), false, readyAt)
end

------------------------------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------------------------------

function RespawnModel._onAdded(self: RespawnModel, combatant: Combatant)
	if type(combatant) ~= "table" or not isInteger(combatant.Id) then
		return
	end
	local entry = self:_track(combatant)
	if entry.Phase == "Idle" and entry.DueAt == nil and not isAliveState(self._env.GetState(entry.Id)) then
		-- First spawn as soon as respawns are enabled.
		self:_schedule(entry, self._env.Now(), false)
	end
end

-- (audit 2026-11-13, decision 8, server_match#23) The abandoned flight's character must not attach when it arrives (a
-- player's loads asynchronously): the environment's optional CancelSpawn. Errors are logged.
function RespawnModel._cancelSpawn(self: RespawnModel, entry: Entry)
	local cancel = self._env.CancelSpawn
	if cancel == nil or not self._cancelAbandoned then
		return
	end
	local ok, problem = pcall(cancel, entry.Id)
	if not ok then
		self._log:Warn("cancelling the spawn of combatant %d failed (%s)", entry.Id, tostring(problem))
	end
end

function RespawnModel._onEliminated(self: RespawnModel, id: CombatantId)
	local entry = self:_entry(id)
	if entry == nil then
		return
	end
	entry.Life += 1
	entry.Requeued = false
	entry.PutBack = false -- (Chat 46) a put-back that was running is abandoned with the life
	if entry.Phase == "Awaiting" then
		entry.Phase = "Idle" -- the character we were waiting for no longer starts a life
		self:_cancelSpawn(entry) -- (audit 2026-11-13, decision 8, server_match#23) nor attaches when it arrives
	end
	self:_scheduleAfterLife(entry) -- (2026-10-11) the ready time, then the grace
end

--[[
	Lost character: alive -> None while no spawn of ours is running or pending (CharacterService
	detached the character: its root left the world, or another system despawned it). Leaving players
	pass through here too; CombatantRemoving forgets them right after.
	(Chat 46) A landed state after a spawn marks the spawn as landed (the client had the floor).
]]
function RespawnModel._onStateChanged(self: RespawnModel, id: CombatantId, newState: StateId, oldState: StateId)
	if isLandedState(newState) then
		local landed = self._entries[id]
		if landed ~= nil then
			landed.Landed = true
		end
		return
	end
	if newState ~= STATE.None or not isAliveState(oldState) then
		return
	end
	local entry = self:_entry(id)
	if entry == nil or entry.Phase ~= "Idle" or entry.DueAt ~= nil then
		return
	end
	self:_scheduleAfterLife(entry) -- (2026-10-11) the ready time, then the grace
end

function RespawnModel._onCharacterSpawned(self: RespawnModel, id: CombatantId)
	local entry = self._entries[id]
	if entry == nil then
		return
	end
	if entry.Phase == "Spawning" then
		entry.SawCharacter = true
	elseif entry.Phase == "Awaiting" then
		self:_complete(entry)
	end
end

------------------------------------------------------------------------------------------------
-- Spawning
------------------------------------------------------------------------------------------------

function RespawnModel._startSpawn(self: RespawnModel, entry: Entry, forced: boolean)
	if entry.Phase ~= "Idle" then
		entry.Requeued = true -- coalesced: one more spawn after the running flight
		return
	end
	local env = self._env
	local id = entry.Id
	self._flights += 1
	local flight = self._flights
	entry.Phase = "Spawning"
	entry.Flight = flight
	entry.FlightLife = entry.Life
	entry.FlightForced = forced
	entry.DueAt = nil
	entry.ReadyAt = nil
	entry.Forced = false
	entry.Requeued = false
	entry.SawCharacter = false
	self:_publish(entry)

	local state = env.GetState(id)
	local replacing = isAliveState(state) -- (Chat 46) a living character is re-spawned (match intro / reset)
	if state == STATE.Dead or state == STATE.None then
		env.SetState(id, STATE.Respawning, "Respawn")
	end
	-- SpawnCharacter may yield (LoadCharacter): run it in its own thread; the guards above make a
	-- second spawn for this combatant impossible until it returns.
	task.spawn(function()
		local ok, result = pcall(function(): Model?
			local feet = env.GetSpawnCFrame(id)
			if not self:_prepare(entry, flight, feet, replacing) then
				return nil -- (Chat 46) died, left or superseded while its client area was prepared: no character
			end
			return env.SpawnCharacter(id, feet)
		end)
		self:_onReturned(entry, flight, ok, result)
	end)
end

-- (Chat 46) Whether `flight` is still the combatant's running, wanted flight.
function RespawnModel._isCurrentFlight(self: RespawnModel, entry: Entry, flight: number): boolean
	return not self._destroyed
		and self._entries[entry.Id] == entry
		and entry.Flight == flight
		and entry.Phase == "Spawning"
		and entry.Life == entry.FlightLife
end

--[[
	(Chat 46) Runs the environment's PrepareSpawn (may yield; a failure is logged and the spawn goes on), then
	returns whether the flight should still create the character.
]]
function RespawnModel._prepare(self: RespawnModel, entry: Entry, flight: number, feet: CFrame, replacing: boolean): boolean
	local prepare = self._env.PrepareSpawn
	if prepare ~= nil then
		local ok, problem = pcall(function(): any
			prepare(entry.Id, feet, replacing)
			return nil
		end)
		if not ok then
			self._log:Warn("preparing the spawn of combatant %d failed (%s); spawning anyway", entry.Id, tostring(problem))
		end
	end
	return self:_isCurrentFlight(entry, flight)
end

function RespawnModel._onReturned(self: RespawnModel, entry: Entry, flight: number, ok: boolean, result: any)
	if self._destroyed then
		return
	end
	if self._entries[entry.Id] ~= entry then
		-- The combatant left while its character was being created: do not leave it behind.
		if ok and typeof(result) == "Instance" then
			self._env.DespawnCharacter(entry.Id)
		end
		return
	end
	if entry.Flight ~= flight or entry.Phase ~= "Spawning" then
		return
	end
	if entry.Life ~= entry.FlightLife then
		-- Eliminated while the character was being created: the new pending respawn stands.
		entry.Phase = "Idle"
		entry.PutBack = false
		if not entry.SawCharacter then
			self:_cancelSpawn(entry) -- (audit 2026-11-13, decision 8, server_match#23) a character still loading never attaches
		end
		self:_publish(entry)
		self:_afterFlight(entry)
		return
	end
	if not ok then
		self:_fail(entry, tostring(result))
		return
	end
	if (typeof(result) == "Instance" and result:IsA("Model")) or entry.SawCharacter then
		self:_complete(entry)
	else
		-- Delivered asynchronously: wait for CharacterService.CharacterSpawned.
		entry.Phase = "Awaiting"
		entry.AwaitUntil = self._env.Now() + RESPAWN.CharacterTimeout
	end
end

function RespawnModel._complete(self: RespawnModel, entry: Entry)
	local env = self._env
	local id = entry.Id
	entry.Phase = "Idle"
	entry.Failures = 0
	-- (Chat 46) the fall guard's clock restarts; a put-back keeps the life's count, any other spawn clears it
	entry.SpawnedAt = env.Now()
	entry.Landed = false
	if not entry.PutBack then
		entry.PutBacks = 0
	end
	entry.PutBack = false
	if not isAliveState(env.GetState(id)) then
		env.SetState(id, STATE.KidAir, "Spawned")
	end
	local protection = env.GetSpawnProtection()
	if isFiniteNumber(protection) and protection > 0 then
		env.AddModifier(id, MODIFIER.SpawnProtected, protection)
	end
	self._signals.Respawned:Fire(entry.Combatant)
	self:_afterFlight(entry)
end

function RespawnModel._fail(self: RespawnModel, entry: Entry, reason: string)
	entry.Phase = "Idle"
	entry.PutBack = false
	entry.Failures += 1
	if entry.Failures == 1 or entry.Failures % 10 == 0 then
		self._log:Warn(
			"spawn of combatant %d failed (%s); retrying in %.1f s (failure %d)",
			entry.Id,
			reason,
			RESPAWN.RetryDelay,
			entry.Failures
		)
	end
	local forced = entry.FlightForced or entry.Requeued
	entry.Requeued = false
	self:_schedule(entry, self._env.Now() + RESPAWN.RetryDelay, forced)
end

function RespawnModel._afterFlight(self: RespawnModel, entry: Entry)
	if entry.Requeued and entry.Phase == "Idle" and self._entries[entry.Id] == entry then
		self:_startSpawn(entry, true)
	end
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

function RespawnModel.SetEnabled(self: RespawnModel, enabled: boolean)
	if type(enabled) ~= "boolean" then
		error("RespawnService:SetEnabled: enabled must be a boolean (got " .. typeof(enabled) .. ")", 2)
	end
	self._enabled = enabled
	for _, entry in self._entries do
		self:_publish(entry)
	end
end

function RespawnModel.IsEnabled(self: RespawnModel): boolean
	return self._enabled
end

-- Delay from elimination to respawn for eliminations from now on.
function RespawnModel.SetDelay(self: RespawnModel, seconds: number)
	if not isFiniteNumber(seconds) or seconds < 0 then
		error("RespawnService:SetDelay: seconds must be a finite number >= 0 (got " .. tostring(seconds) .. ")", 2)
	end
	self._delay = seconds
end

function RespawnModel.GetDelay(self: RespawnModel): number
	return self._delay
end

--[[
	Spawns the combatant now (even while respawns are disabled), cancelling any pending timer. A
	living combatant is re-spawned at its spawn point. During a running spawn the request is
	coalesced into one follow-up spawn. Unknown combatants are ignored.
]]
function RespawnModel.SpawnNow(self: RespawnModel, id: CombatantId)
	if not isInteger(id) then
		error("RespawnService:SpawnNow: combatantId must be an integer (got " .. tostring(id) .. ")", 2)
	end
	local entry = self:_entry(id)
	if entry == nil then
		self._log:Debug("SpawnNow(%d): unknown combatant; ignored", id)
		return
	end
	entry.Held = false -- (Chat 28) an explicit spawn ends a hold (the match reset brings quitters back)
	self:_startSpawn(entry, true)
end

--[[
	(Chat 28) Holds a combatant out of the world: its pending respawn is cancelled and no timed
	respawn starts (eliminations, lost characters, retries) until the hold ends. A spawn already in
	flight still completes. SpawnNow ends the hold; SetHeld(id, false) ends it and schedules a spawn
	at once for a combatant without a living character. Used for QUIT MATCH (MatchService bench).
]]
function RespawnModel.SetHeld(self: RespawnModel, id: CombatantId, held: boolean)
	if not isInteger(id) then
		error("RespawnService:SetHeld: combatantId must be an integer (got " .. tostring(id) .. ")", 2)
	end
	if type(held) ~= "boolean" then
		error("RespawnService:SetHeld: held must be a boolean (got " .. typeof(held) .. ")", 2)
	end
	local entry = self:_entry(id)
	if entry == nil or entry.Held == held then
		return
	end
	entry.Held = held
	if held then
		entry.DueAt = nil
		entry.ReadyAt = nil
		entry.Forced = false
		entry.Requeued = false
		self:_publish(entry)
	elseif entry.Phase == "Idle" and entry.DueAt == nil and not isAliveState(self._env.GetState(id)) then
		self:_schedule(entry, self._env.Now(), false)
	end
end

function RespawnModel.IsHeld(self: RespawnModel, id: CombatantId): boolean
	local entry = self._entries[id]
	return entry ~= nil and entry.Held
end

-- ServerTime of the pending respawn (nil when alive, spawning, or respawns are disabled).
function RespawnModel.GetRespawnTime(self: RespawnModel, id: CombatantId): number?
	if not isInteger(id) then
		error("RespawnService:GetRespawnTime: combatantId must be an integer (got " .. tostring(id) .. ")", 2)
	end
	local entry = self._entries[id]
	return if entry then self:_respawnTime(entry) else nil
end

--[[
	(2026-10-11, respawn grace) ServerTime from which the pending respawn may be asked for (RESPAWN NOW: the death
	screen's countdown ends): GetRespawnTime minus the combatant's AutoGrace; nil whenever GetRespawnTime is nil.
]]
function RespawnModel.GetReadyTime(self: RespawnModel, id: CombatantId): number?
	if not isInteger(id) then
		error("RespawnService:GetReadyTime: combatantId must be an integer (got " .. tostring(id) .. ")", 2)
	end
	local entry = self._entries[id]
	return if entry then self:_readyTime(entry) else nil
end

-- True while a SpawnCharacter call for the combatant is running or awaiting its character.
function RespawnModel.IsSpawning(self: RespawnModel, id: CombatantId): boolean
	local entry = self._entries[id]
	return entry ~= nil and entry.Phase ~= "Idle"
end

--[[
	(Chat 46) DamageService's guard before a sea / kill-volume splat (DamageService:SetWorldDeathGuard). A HUMAN
	that falls right after a spawn most likely fell through a floor its client had not received yet (a join or a
	new round's map can beat the map's replication): it is put back on its spawn — a forced re-spawn through the
	normal flow (PrepareSpawn, a new character at the spawn point, SpawnProtected, Respawned) — and true is
	returned, so DamageService makes no splat (no event, no kill feed row, no score, no death).
	"Right after": within Respawn.FallGuard.Grace of the last completed spawn (or put-back), or within
	FallGuard.UnlandedGrace while the player has not landed since (no ground or wall state). At most
	FallGuard.MaxPutBacks per life, then the sea splats as usual. While any spawn of the player is running (a
	put-back, or a match intro / reset re-spawn of its living character) the falling old character is about to be
	replaced: true, no splat (a splat would only abandon that spawn for a respawn timer). Bots (server-simulated: the
	server has the whole map) and held combatants are never guarded. Must not yield.
]]
function RespawnModel.HandleWorldFall(self: RespawnModel, id: CombatantId): boolean
	if self._destroyed or not isInteger(id) then
		return false
	end
	local entry = self._entries[id]
	if entry == nil or entry.Held or (entry.Combatant :: any).Player == nil then
		return false
	end
	if entry.Phase ~= "Idle" then
		return true -- the fallen character is being replaced by the spawn in flight
	end
	local since = self._env.Now() - entry.SpawnedAt
	local fresh = since <= FALL_GUARD.Grace or (not entry.Landed and since <= FALL_GUARD.UnlandedGrace)
	if not fresh or entry.PutBacks >= FALL_GUARD.MaxPutBacks or not isAliveState(self._env.GetState(id)) then
		return false
	end
	entry.PutBacks += 1
	entry.PutBack = true
	self._log:Info(
		"combatant %d fell %.2f s after its spawn (landed: %s): put back on its spawn, no splat (%d/%d)",
		id,
		since,
		tostring(entry.Landed),
		entry.PutBacks,
		FALL_GUARD.MaxPutBacks
	)
	self:_startSpawn(entry, true)
	return true
end

-- (Chat 46) Falls put back in the combatant's current life (0 for unknown combatants).
function RespawnModel.GetPutBacks(self: RespawnModel, id: CombatantId): number
	local entry = self._entries[id]
	return if entry then entry.PutBacks else 0
end

-- Starts due spawns and times out characters that never arrived. Call every frame.
function RespawnModel.Step(self: RespawnModel)
	if self._destroyed then
		return
	end
	local now = self._env.Now()
	local ids: { CombatantId } = {}
	for id in self._entries do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local entry = self._entries[id]
		if entry == nil then
			continue
		end
		if entry.Phase == "Idle" then
			local dueAt = entry.DueAt
			if dueAt ~= nil and now >= dueAt and (self._enabled or entry.Forced) then
				self:_startSpawn(entry, entry.Forced)
			end
		elseif entry.Phase == "Awaiting" and now >= entry.AwaitUntil then
			self:_fail(entry, "the character never arrived")
		end
	end
end

return RespawnModel
