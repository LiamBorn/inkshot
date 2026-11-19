--!strict
--[[
	CombatantStore — the testable core of CharacterService (CONTRACTS §4-§6):

	  * registry of combatants (players AND bots): server-assigned CombatantIds, never reused;
	  * replicated records RecordsFolder.<Id> with Keys.CombatantAttributes, the Player attribute
	    CombatantId and the character model attribute CombatantId (set last: "rig ready" marker);
	  * the ONE authoritative CharacterState per combatant, changed only through
	    CharacterState.CanTransition, plus timed modifiers;
	  * the ink tank (TryConsumeInk / AddInk / MarkInkUse, refill by state from PlayerConfig.Ink,
	    attribute updates quantised and throttled to NetworkConfig.InkAttributeInterval);
	    (2026-10-14, admin dashboard N1) Options.InfiniteInk(id) = true makes that tank infinite: spends succeed
	    without taking ink, drains (negative AddInk) do nothing and Tick keeps it full;
	  * RequestCharacterState processing (sequence, clock skew, ownership, transition, physical
	    plausibility via the registered validator) -> confirm (State attribute) or correction.

	No Players/Workspace/Net access: CharacterService wires those. Specs build stores with a detached
	records folder, fake players and fake clocks.
	Owner: Chat 03 (squid/ink rules extended by Chat 06).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type Signal<T...> = Core.Signal<T...>
type StateId = CharacterState.StateId
type Correction = NetTypes.CharacterStateCorrection

export type Severity = "Info" | "Low" | "Medium" | "High"
export type Reporter = (player: Player?, category: string, severity: Severity, detail: string?) -> ()
export type StateRequestValidator = (combatantId: CombatantId, requested: StateId) -> (boolean, string?)

export type Options = {
	RecordsFolder: Instance,
	Clock: (() -> number)?, -- durations (default os.clock)
	ServerClock: (() -> number)?, -- shared clock for ClientTime (default workspace:GetServerTimeNow)
	Report: Reporter?,
	-- (2026-10-14, admin dashboard N1) true = this combatant's tank is infinite (CharacterService: the admin InfInk
	-- power). nil = never (every spec store).
	InfiniteInk: ((id: CombatantId) -> boolean)?,
}

type Modifier = { ExpiresAt: number, Value: number? }

type Entry = {
	Combatant: Combatant,
	State: StateId,
	Modifiers: { [string]: Modifier },
	Ink: number,
	LastInkUse: number,
	InkPublished: number,
	InkPublishedAt: number,
	LastSeq: number,
	ClientReady: boolean,
	Root: BasePart?,
}

local ATTR = Keys.CombatantAttributes
local Id = CharacterState.Id
local INK = PlayerConfig.Ink
local INK_INTERVAL = NetworkConfig.InkAttributeInterval
local INK_QUANTUM = 0.1
local INK_EPSILON = 1e-6
local MAX_NAME_LENGTH = 32
-- (2026-10-08) Server-owned holds whose in-flight client requests are corrected without a report
-- (HandleStateRequest): AdminLocked.
local QUIET_HOLDS: { [StateId]: boolean } = { [Id.AdminLocked] = true }

local CombatantStore = {}
CombatantStore.__index = CombatantStore

type StoreData = {
	CombatantAdded: Signal<Combatant>,
	CombatantRemoving: Signal<Combatant>,
	CharacterSpawned: Signal<Combatant, Model>,
	CharacterRemoving: Signal<Combatant, Model>,
	StateChanged: Signal<Combatant, StateId, StateId>,
	ModifierChanged: Signal<Combatant, string, boolean>,
	ClientReady: Signal<Combatant>,

	_records: Instance,
	_clock: () -> number,
	_serverClock: () -> number,
	_report: Reporter,
	_validator: StateRequestValidator?,
	_infiniteInk: ((id: CombatantId) -> boolean)?, -- (2026-10-14, admin dashboard N1)
	_entries: { [CombatantId]: Entry },
	_byPlayer: { [Player]: Entry },
	_byModel: { [Model]: Entry },
	_nextId: number,
}

export type Store = typeof(setmetatable({} :: StoreData, CombatantStore))

local function quantiseInk(value: number): number
	return math.floor(value / INK_QUANTUM + 0.5) * INK_QUANTUM
end

local function isInteger(value: any): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and math.abs(value) < 2 ^ 31
end

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function CombatantStore.new(options: Options): Store
	assert(typeof(options.RecordsFolder) == "Instance", "CombatantStore.new: RecordsFolder must be an Instance")
	local data: StoreData = {
		CombatantAdded = Signal.new(),
		CombatantRemoving = Signal.new(),
		CharacterSpawned = Signal.new(),
		CharacterRemoving = Signal.new(),
		StateChanged = Signal.new(),
		ModifierChanged = Signal.new(),
		ClientReady = Signal.new(),

		_records = options.RecordsFolder,
		_clock = options.Clock or os.clock,
		_serverClock = options.ServerClock or function(): number
			return workspace:GetServerTimeNow()
		end,
		_report = options.Report or function() end,
		_validator = nil,
		_infiniteInk = options.InfiniteInk,
		_entries = {},
		_byPlayer = {},
		_byModel = {},
		_nextId = 1,
	}
	return setmetatable(data, CombatantStore)
end

--------------------------------------------------------------------------------------------------
-- Registry
--------------------------------------------------------------------------------------------------

function CombatantStore._entry(self: Store, id: CombatantId): Entry?
	return self._entries[id]
end

function CombatantStore._create(self: Store, kind: Core.CombatantKind, player: Player?, name: string, displayName: string): Entry
	local id = self._nextId
	self._nextId += 1

	local record = Instance.new("Folder")
	record.Name = tostring(id)
	record:SetAttribute(ATTR.Id, id)
	record:SetAttribute(ATTR.Kind, kind)
	if player ~= nil then
		record:SetAttribute(ATTR.UserId, player.UserId)
		-- (Chat 36, wave H) whose avatar the combatant wears, for headshot thumbnails: a player wears
		-- their own (AvatarService sets bots' when their template is published; test ids <= 0: none)
		if player.UserId > 0 then
			record:SetAttribute(ATTR.AvatarUserId, player.UserId)
		end
	end
	record:SetAttribute(ATTR.DisplayName, displayName)
	record:SetAttribute(ATTR.TeamId, 0)
	record:SetAttribute(ATTR.PaintOwnerId, 0)
	record:SetAttribute(ATTR.State, Id.None)
	record:SetAttribute(ATTR.Alive, false)
	record:SetAttribute(ATTR.Ink, INK.Max)
	record:SetAttribute(ATTR.MaxInk, INK.Max)
	record.Parent = self._records

	local combatant: Combatant = {
		Id = id,
		Kind = kind,
		Player = player,
		Name = name,
		DisplayName = displayName,
		TeamId = 0,
		PaintOwnerId = 0,
		Character = nil,
		Record = record,
	}
	local now = self._clock()
	local entry: Entry = {
		Combatant = combatant,
		State = Id.None,
		Modifiers = {},
		Ink = INK.Max,
		LastInkUse = -math.huge,
		InkPublished = INK.Max,
		InkPublishedAt = now,
		LastSeq = 0,
		ClientReady = false,
		Root = nil,
	}
	self._entries[id] = entry
	return entry
end

function CombatantStore.RegisterPlayer(self: Store, player: Player): Combatant
	local existing = self._byPlayer[player]
	if existing ~= nil then
		return existing.Combatant
	end
	local entry = self:_create("Player", player, player.Name, player.DisplayName)
	self._byPlayer[player] = entry
	player:SetAttribute(Keys.PlayerAttributes.CombatantId, entry.Combatant.Id)
	self.CombatantAdded:Fire(entry.Combatant)
	return entry.Combatant
end

function CombatantStore.RegisterBot(self: Store, displayName: string): Combatant
	if type(displayName) ~= "string" or #displayName == 0 or #displayName > MAX_NAME_LENGTH then
		error(string.format("CharacterService:RegisterBot: displayName must be a string of 1..%d characters", MAX_NAME_LENGTH), 3)
	end
	local entry = self:_create("Bot", nil, "Bot" .. tostring(self._nextId), displayName)
	self.CombatantAdded:Fire(entry.Combatant)
	return entry.Combatant
end

function CombatantStore._remove(self: Store, entry: Entry)
	local combatant = entry.Combatant
	local character = combatant.Character
	if character ~= nil then
		self:DetachCharacter(combatant.Id, character)
	end
	self.CombatantRemoving:Fire(combatant)
	self._entries[combatant.Id] = nil
	local player = combatant.Player
	if player ~= nil then
		self._byPlayer[player] = nil
		player:SetAttribute(Keys.PlayerAttributes.CombatantId, nil)
	end
	combatant.Record:Destroy()
end

function CombatantStore.UnregisterPlayer(self: Store, player: Player)
	local entry = self._byPlayer[player]
	if entry ~= nil then
		self:_remove(entry)
	end
end

function CombatantStore.UnregisterBot(self: Store, id: CombatantId)
	if not isInteger(id) then
		error("CharacterService:UnregisterBot: id must be an integer CombatantId", 3)
	end
	local entry = self._entries[id]
	if entry == nil then
		return
	end
	if entry.Combatant.Kind ~= "Bot" then
		error(string.format("CharacterService:UnregisterBot: combatant %d is not a bot", id), 3)
	end
	self:_remove(entry)
end

function CombatantStore.GetCombatant(self: Store, id: CombatantId): Combatant?
	local entry = self._entries[id]
	return if entry then entry.Combatant else nil
end

function CombatantStore.GetCombatantByPlayer(self: Store, player: Player): Combatant?
	local entry = self._byPlayer[player]
	return if entry then entry.Combatant else nil
end

-- Any descendant of a registered character model (accessories, nested models) resolves.
function CombatantStore.GetCombatantByInstance(self: Store, instance: Instance): Combatant?
	local current: Instance? = instance
	while current ~= nil do
		if current:IsA("Model") then
			local entry = self._byModel[current]
			if entry ~= nil then
				return entry.Combatant
			end
		end
		current = current.Parent
	end
	return nil
end

function CombatantStore.GetCombatants(self: Store): { Combatant }
	local list: { Combatant } = {}
	for _, entry in self._entries do
		table.insert(list, entry.Combatant)
	end
	table.sort(list, function(a, b)
		return a.Id < b.Id
	end)
	return list
end

function CombatantStore.SetTeam(self: Store, id: CombatantId, teamId: number, paintOwnerId: number)
	if not isInteger(teamId) or teamId < 0 or teamId > 255 then
		error("CharacterService:SetTeam: teamId must be an integer 0..255", 3)
	end
	if not isInteger(paintOwnerId) or paintOwnerId < 0 or paintOwnerId > 255 then
		error("CharacterService:SetTeam: paintOwnerId must be an integer 0..255", 3)
	end
	local entry = self._entries[id]
	if entry == nil then
		return -- removed meanwhile (race with PlayerRemoving); nothing to update
	end
	local combatant = entry.Combatant
	combatant.TeamId = teamId
	combatant.PaintOwnerId = paintOwnerId
	combatant.Record:SetAttribute(ATTR.TeamId, teamId)
	combatant.Record:SetAttribute(ATTR.PaintOwnerId, paintOwnerId)
end

function CombatantStore.MarkClientReady(self: Store, player: Player): boolean
	local entry = self._byPlayer[player]
	if entry == nil or entry.ClientReady then
		return false
	end
	entry.ClientReady = true
	self.ClientReady:Fire(entry.Combatant)
	return true
end

function CombatantStore.IsClientReady(self: Store, id: CombatantId): boolean
	local entry = self._entries[id]
	return entry ~= nil and entry.ClientReady
end

--------------------------------------------------------------------------------------------------
-- Characters
--------------------------------------------------------------------------------------------------

-- Moves the state to the spawn state (KidAir, the spawn drop) through legal transitions only.
function CombatantStore._enterSpawnState(self: Store, entry: Entry)
	local id = entry.Combatant.Id
	if entry.State == Id.KidAir then
		return
	end
	if entry.State == Id.Dead then
		self:SetState(id, Id.Respawning, "Spawn")
	end
	if not CharacterState.CanTransition(entry.State, Id.KidAir) then
		self:SetState(id, Id.None, "Spawn")
	end
	self:SetState(id, Id.KidAir, "Spawn")
end

--[[
	Associates a configured character model with the combatant: fresh life (ink full, modifiers
	cleared), spawn state, model attribute CombatantId (set last), CharacterSpawned.
]]
function CombatantStore.AttachCharacter(self: Store, id: CombatantId, model: Model, root: BasePart?)
	local entry = self._entries[id]
	if entry == nil then
		error(string.format("CharacterService: cannot attach a character to unknown combatant %s", tostring(id)), 3)
	end
	local combatant = entry.Combatant
	local previous = combatant.Character
	if previous == model then
		return
	end
	if previous ~= nil then
		self:DetachCharacter(id, previous)
	end
	combatant.Character = model
	entry.Root = root
	self._byModel[model] = entry
	self:_clearModifiers(entry)
	entry.Ink = INK.Max
	entry.LastInkUse = -math.huge
	self:_publishInk(entry, true)
	self:_enterSpawnState(entry)
	model:SetAttribute(Keys.CharacterAttributes.CombatantId, id)
	self.CharacterSpawned:Fire(combatant, model)
end

--[[
	Clears the association (idempotent per model). Living states become None; Dead/Respawning are
	kept for the death flow (DamageService/RespawnService own them).
]]
function CombatantStore.DetachCharacter(self: Store, id: CombatantId, model: Model)
	local entry = self._entries[id]
	if entry == nil or entry.Combatant.Character ~= model then
		return
	end
	local combatant = entry.Combatant
	self.CharacterRemoving:Fire(combatant, model)
	combatant.Character = nil
	entry.Root = nil
	self._byModel[model] = nil
	if CharacterState.GetInfo(entry.State).Alive then
		self:SetState(id, Id.None, "Despawn")
	end
end

function CombatantStore.GetCharacter(self: Store, id: CombatantId): Model?
	local entry = self._entries[id]
	return if entry then entry.Combatant.Character else nil
end

function CombatantStore.GetRootPart(self: Store, id: CombatantId): BasePart?
	local entry = self._entries[id]
	if entry == nil then
		return nil
	end
	local root = entry.Root
	if root ~= nil and root.Parent ~= nil then
		return root
	end
	return nil
end

function CombatantStore.GetPosition(self: Store, id: CombatantId): Vector3?
	local root = self:GetRootPart(id)
	return if root then root.Position else nil
end

--------------------------------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------------------------------

function CombatantStore.GetState(self: Store, id: CombatantId): StateId
	local entry = self._entries[id]
	return if entry then entry.State else Id.None
end

--[[
	Server authority. Returns false when the transition is structurally illegal (CanTransition) or
	the combatant is unknown; true when applied or already in that state (no signal then).
]]
function CombatantStore.SetState(self: Store, id: CombatantId, state: StateId, reason: string): boolean
	if not CharacterState.IsValidId(state) then
		error(string.format("CharacterService:SetState: invalid state id %s", tostring(state)), 3)
	end
	if type(reason) ~= "string" then
		error("CharacterService:SetState: reason must be a string", 3)
	end
	local entry = self._entries[id]
	if entry == nil then
		return false
	end
	local old = entry.State
	if old == state then
		return true
	end
	if not CharacterState.CanTransition(old, state) then
		return false
	end
	entry.State = state
	local info = CharacterState.GetInfo(state)
	local record = entry.Combatant.Record
	record:SetAttribute(ATTR.State, state)
	record:SetAttribute(ATTR.Alive, info.Alive)
	if state == Id.Dead or state == Id.None then
		self:_clearModifiers(entry)
	end
	self.StateChanged:Fire(entry.Combatant, state, old)
	return true
end

--------------------------------------------------------------------------------------------------
-- Modifiers
--------------------------------------------------------------------------------------------------

local function checkModifier(name: any, method: string)
	if not CharacterState.IsModifier(name) then
		error(string.format("CharacterService:%s: unknown modifier %s", method, tostring(name)), 4)
	end
end

function CombatantStore._clearModifiers(self: Store, entry: Entry)
	local names: { string } = {}
	for name in entry.Modifiers do
		table.insert(names, name)
	end
	table.sort(names)
	table.clear(entry.Modifiers)
	for _, name in names do
		self.ModifierChanged:Fire(entry.Combatant, name, false)
	end
end

--[[
	Adds or refreshes a timed modifier. The expiry becomes max(current, now + duration); `value`
	replaces the stored value when given. duration may be math.huge (until removed).
]]
function CombatantStore.AddModifier(self: Store, id: CombatantId, name: string, duration: number, value: number?)
	checkModifier(name, "AddModifier")
	if type(duration) ~= "number" or not (duration > 0) then
		error("CharacterService:AddModifier: duration must be a positive number", 3)
	end
	if value ~= nil and not isFinite(value) then
		error("CharacterService:AddModifier: value must be a finite number or nil", 3)
	end
	local entry = self._entries[id]
	if entry == nil then
		return
	end
	local expiresAt = self._clock() + duration
	local existing = entry.Modifiers[name]
	if existing ~= nil then
		existing.ExpiresAt = math.max(existing.ExpiresAt, expiresAt)
		if value ~= nil then
			existing.Value = value
		end
		return
	end
	entry.Modifiers[name] = { ExpiresAt = expiresAt, Value = value }
	self.ModifierChanged:Fire(entry.Combatant, name, true)
end

function CombatantStore.RemoveModifier(self: Store, id: CombatantId, name: string)
	checkModifier(name, "RemoveModifier")
	local entry = self._entries[id]
	if entry == nil or entry.Modifiers[name] == nil then
		return
	end
	entry.Modifiers[name] = nil
	self.ModifierChanged:Fire(entry.Combatant, name, false)
end

function CombatantStore.HasModifier(self: Store, id: CombatantId, name: string): boolean
	checkModifier(name, "HasModifier")
	local entry = self._entries[id]
	local modifier = if entry then entry.Modifiers[name] else nil
	return modifier ~= nil and self._clock() < modifier.ExpiresAt
end

function CombatantStore.GetModifierValue(self: Store, id: CombatantId, name: string): number?
	checkModifier(name, "GetModifierValue")
	local entry = self._entries[id]
	local modifier = if entry then entry.Modifiers[name] else nil
	if modifier ~= nil and self._clock() < modifier.ExpiresAt then
		return modifier.Value
	end
	return nil
end

--------------------------------------------------------------------------------------------------
-- Ink tank
--------------------------------------------------------------------------------------------------

function CombatantStore._publishInk(self: Store, entry: Entry, force: boolean)
	local now = self._clock()
	local value = quantiseInk(entry.Ink)
	if value == entry.InkPublished then
		return
	end
	if force or now - entry.InkPublishedAt >= INK_INTERVAL then
		entry.InkPublished = value
		entry.InkPublishedAt = now
		entry.Combatant.Record:SetAttribute(ATTR.Ink, value)
	end
end

function CombatantStore.GetInk(self: Store, id: CombatantId): number
	local entry = self._entries[id]
	return if entry then entry.Ink else 0
end

-- Spends `amount` only if the tank holds enough; a spend restarts the kid refill delay.
function CombatantStore.TryConsumeInk(self: Store, id: CombatantId, amount: number): boolean
	if not isFinite(amount) or amount < 0 then
		error("CharacterService:TryConsumeInk: amount must be a finite number >= 0", 3)
	end
	local entry = self._entries[id]
	-- (2026-10-14, admin dashboard N1) Infinite Ink: the spend succeeds and nothing is taken
	local infinite = self._infiniteInk
	if entry ~= nil and infinite ~= nil and infinite(id) then
		return true
	end
	if entry == nil or entry.Ink + INK_EPSILON < amount then
		return false
	end
	entry.Ink = math.max(0, entry.Ink - amount)
	entry.LastInkUse = self._clock()
	return true
end

-- Adds (or with a negative amount drains) ink, clamped to 0..Max.
function CombatantStore.AddInk(self: Store, id: CombatantId, amount: number)
	if not isFinite(amount) then
		error("CharacterService:AddInk: amount must be a finite number", 3)
	end
	local entry = self._entries[id]
	if entry ~= nil then
		-- (2026-10-14, admin dashboard N1) Infinite Ink: a drain (the magazines' top-up) takes nothing
		local infinite = self._infiniteInk
		if amount < 0 and infinite ~= nil and infinite(id) then
			return
		end
		entry.Ink = math.clamp(entry.Ink + amount, 0, INK.Max)
	end
end

-- Restarts the kid refill delay without spending (shots that cost nothing, rolls, throws).
function CombatantStore.MarkInkUse(self: Store, id: CombatantId)
	local entry = self._entries[id]
	if entry ~= nil then
		entry.LastInkUse = self._clock()
	end
end

-- Refill rate for the combatant's server state (INKWAVE §5 priority order).
function CombatantStore._refillRate(self: Store, entry: Entry, now: number): number
	local state = entry.State
	if state == Id.DodgeRoll or state == Id.SuperJumpCharge or state == Id.SuperJumpTravel or state == Id.SpecialLocked then
		return 0
	end
	local info = CharacterState.GetInfo(state)
	if not info.Alive then
		return 0
	end
	local locked = entry.Modifiers[CharacterState.Modifier.InkRefillLocked]
	if locked ~= nil and now < locked.ExpiresAt then
		return 0
	end
	if info.RefillsInkFast then
		return INK.RefillSubmerged
	elseif info.Form == "Kid" then
		return if now - entry.LastInkUse >= INK.RefillKidDelay then INK.RefillKid else 0
	elseif info.Form == "Squid" then
		return INK.RefillSquidExposed
	end
	return 0
end

--[[
	Server tick: modifier expiry, ink refill and throttled ink attribute publication.
]]
function CombatantStore.Tick(self: Store, dt: number)
	if not (dt > 0) then
		return
	end
	local now = self._clock()
	for _, entry in self._entries do
		local expired: { string }? = nil
		for name, modifier in entry.Modifiers do
			if now >= modifier.ExpiresAt then
				expired = expired or {}
				table.insert(expired :: { string }, name)
			end
		end
		if expired ~= nil then
			table.sort(expired)
			for _, name in expired do
				entry.Modifiers[name] = nil
				self.ModifierChanged:Fire(entry.Combatant, name, false)
			end
		end

		if entry.Ink < INK.Max then
			-- (2026-10-14, admin dashboard N1) Infinite Ink: the tank is full again at once
			local infinite = self._infiniteInk
			if infinite ~= nil and infinite(entry.Combatant.Id) then
				entry.Ink = INK.Max
			else
				local rate = self:_refillRate(entry, now)
				if rate > 0 then
					entry.Ink = math.min(INK.Max, entry.Ink + rate * dt)
				end
			end
		end
		self:_publishInk(entry, false)
	end
end

--------------------------------------------------------------------------------------------------
-- State requests
--------------------------------------------------------------------------------------------------

-- Physical plausibility check (MovementValidationService registers it).
function CombatantStore.SetStateRequestValidator(self: Store, validator: StateRequestValidator?)
	self._validator = validator
end

local function correction(seq: number, state: StateId, reason: string): Correction
	return { Seq = seq, State = state, Reason = reason }
end

--[[
	Processes one RequestCharacterState payload from `player`. Returns (accepted, correction?): a
	correction is returned for every processed-but-rejected request; malformed or stale requests
	are dropped (nil correction). Every rejection is reported, except during a quiet hold (below).
]]
function CombatantStore.HandleStateRequest(self: Store, player: Player, payload: any): (boolean, Correction?)
	local entry = self._byPlayer[player]
	if entry == nil then
		self._report(player, "Character.StateRequest", "Low", "no combatant")
		return false, nil
	end
	if type(payload) ~= "table" then
		self._report(player, "Character.StateRequest", "Medium", "payload is not a table")
		return false, nil
	end
	local seq = payload.Seq
	if not isInteger(seq) or seq < 1 then
		self._report(player, "Character.StateRequest", "Medium", "invalid Seq")
		return false, nil
	end
	if seq <= entry.LastSeq then
		self._report(player, "Character.Sequence", "Low", string.format("stale Seq %s <= %s", tostring(seq), tostring(entry.LastSeq)))
		return false, nil
	end
	local current = entry.State
	if seq - entry.LastSeq > NetworkConfig.MaxSequenceJump then
		self._report(player, "Character.Sequence", "Medium", string.format("Seq jump %s -> %s", tostring(entry.LastSeq), tostring(seq)))
		return false, correction(seq, current, "SequenceJump")
	end
	entry.LastSeq = seq

	local state = payload.State
	if not CharacterState.IsValidId(state) then
		self._report(player, "Character.StateRequest", "Medium", "invalid State")
		return false, correction(seq, current, "InvalidState")
	end
	local clientTime = payload.ClientTime
	if not isFinite(clientTime) or math.abs(clientTime - self._serverClock()) > NetworkConfig.MaxClientTimeSkew then
		self._report(player, "Character.ClockSkew", "Low", "ClientTime outside the allowed skew")
		return false, correction(seq, current, "ClockSkew")
	end
	local info = CharacterState.GetInfo(state)
	if not info.ClientRequestable then
		self._report(player, "Character.StateOwnership", "Medium", "requested server-owned state " .. info.Name)
		return false, correction(seq, current, "NotRequestable")
	end
	-- (2026-10-08) Quiet holds: server-owned states the client never predicts or asks to leave (it adopts
	-- them on arrival). A request processed during one was sent before the hold reached the client, so it
	-- is corrected to the hold without a report (an exploit gets the same correction and changes nothing).
	if QUIET_HOLDS[current] then
		return false, correction(seq, current, "ServerOwned")
	end
	if state == current then
		return true, nil
	end
	if not CharacterState.CanTransition(current, state) then
		-- Usually a benign race (the client has not seen a death or a server-owned state yet).
		self._report(
			player,
			"Character.Transition",
			"Info",
			string.format("%s -> %s", CharacterState.GetName(current), info.Name)
		)
		return false, correction(seq, current, "IllegalTransition")
	end
	-- Chat 24 (security): server-owned states (DodgeRoll, SuperJumpCharge/Travel, SpecialLocked,
	-- Respawning, None) are only ever LEFT by the server too, or a client could end a roll, a super
	-- jump or a special early. Honest clients never ask while the server owns their state (they adopt
	-- it), so only a request in flight at the switch lands here: Low.
	if not CharacterState.GetInfo(current).ClientRequestable then
		self._report(
			player,
			"Character.ServerOwned",
			"Low",
			string.format("%s -> %s while the server owns the state", CharacterState.GetName(current), info.Name)
		)
		return false, correction(seq, current, "ServerOwned")
	end
	local validator = self._validator
	if validator ~= nil then
		local ok, reason = validator(entry.Combatant.Id, state)
		if not ok then
			local why = reason or "Rejected"
			self._report(player, "Movement.State", "Low", string.format("%s rejected: %s", info.Name, why))
			return false, correction(seq, current, why)
		end
	end
	self:SetState(entry.Combatant.Id, state, "ClientRequest")
	return true, nil
end

return CombatantStore
