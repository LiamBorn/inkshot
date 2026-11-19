--!strict
--[[
	DamageFakes — test doubles for the Damage specs (not a spec itself).

	world(): one fake world that can build the Environment of DamageModel, SpawnModel and
	RespawnModel: a controllable clock, combatants with real (unparented) record Folders, an
	authoritative state machine that enforces CharacterState.CanTransition, timed modifiers, feet
	positions, ground samples, kill volumes and a ground probe, recorded paint and remote messages,
	and a character backend whose SpawnCharacter can complete synchronously, yield until released,
	deliver the character asynchronously or fail. Teams come from a real TeamManager (no
	replication root), exactly like TeamService.

	The backend counts SpawnCharacter calls in flight per combatant (MaxInFlight) and live
	characters: a duplicate spawn would show up as MaxInFlight > 1 or two live characters.
	(Chat 46) PrepareSpawn (the client-area step before a spawn) is recorded in PrepareCalls and follows
	PrepareMode: "Instant" (default) returns at once, "Yield" waits for ReleasePrepare(), "Error" raises.
	Owner: Chat 08 (PrepareSpawn: Chat 46).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local Services = ServerScriptService.Server.Services
local TeamManager = require(Services.TeamService.TeamManager)
local DamageModel = require(Services.DamageService.DamageModel)
local RespawnModel = require(Services.RespawnService.RespawnModel)
local SpawnModel = require(Services.SpawnService.SpawnModel)

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId

local STATE = CharacterState.Id

local DamageFakes = {}

DamageFakes.SERVER_TIME_OFFSET = 1000 -- ServerNow = Time + this (distinguishes the two clocks)

-- Sync: returns the character. SyncWithSignal: fires CharacterSpawned, then returns it.
-- SignalNoReturn: fires CharacterSpawned and returns nil. Yield: waits for ReleaseSpawn().
-- Async: returns nil; DeliverCharacter() delivers later. Error: raises.
export type SpawnMode = "Sync" | "SyncWithSignal" | "SignalNoReturn" | "Yield" | "Async" | "Error"

export type Message = { Kind: "All" | "To", Name: string, Payload: any, Player: any }

export type PendingSpawn = { Id: CombatantId, CFrame: CFrame, Thread: thread }

-- (Chat 46) How the fake PrepareSpawn behaves.
export type PrepareMode = "Instant" | "Yield" | "Error"

-- A logger that records "LEVEL message" lines instead of printing (Debug is dropped).
function DamageFakes.logger(): (Log.Logger, { string })
	local lines: { string } = {}
	local function add(level: string, format: string, ...: any)
		local ok, text = pcall(string.format, format, ...)
		table.insert(lines, level .. " " .. (if ok then text else format))
	end
	local logger = {
		Tag = "DamageSpec",
		IsEnabled = function(_self: any, _level: any): boolean
			return true
		end,
		Debug = function(_self: any, _format: string, ...: any) end,
		Info = function(_self: any, format: string, ...: any)
			add("INFO", format, ...)
		end,
		Warn = function(_self: any, format: string, ...: any)
			add("WARN", format, ...)
		end,
		Error = function(_self: any, format: string, ...: any)
			add("ERROR", format, ...)
		end,
	}
	return (logger :: any) :: Log.Logger, lines
end

function DamageFakes.world(): any
	local logger, logLines = DamageFakes.logger()
	local world: any = {
		Time = 0,
		Combatants = {} :: { [CombatantId]: Combatant },
		States = {} :: { [CombatantId]: number },
		Modifiers = {} :: { [CombatantId]: { [string]: { ExpiresAt: number, Value: number? } } },
		Feet = {} :: { [CombatantId]: Vector3 },
		Ground = {} :: { [CombatantId]: any },
		Characters = {} :: { [CombatantId]: Model },
		InFlight = {} :: { [CombatantId]: number },
		MaxInFlight = {} :: { [CombatantId]: number },
		SpawnCalls = {} :: { { Id: CombatantId, CFrame: CFrame } },
		DespawnCalls = {} :: { CombatantId },
		StateCalls = {} :: { { Id: CombatantId, State: number, Reason: string, Accepted: boolean } },
		ModifierCalls = {} :: { { Id: CombatantId, Name: string, Duration: number } },
		Paints = {} :: { { Source: any, Spec: any } },
		Messages = {} :: { Message },
		KillVolumes = {} :: { BasePart },
		GroundBelow = function(_origin: Vector3, _length: number): boolean
			return true
		end,
		SpawnMode = "Sync" :: SpawnMode,
		PendingSpawns = {} :: { PendingSpawn },
		PrepareMode = "Instant" :: PrepareMode, -- (Chat 46)
		PrepareCalls = {} :: { { Id: CombatantId, CFrame: CFrame, Replacing: boolean } },
		PendingPrepares = {} :: { thread },
		ReturnModelAfterRemoval = false, -- a backend that still returns a character for a combatant that left
		SpawnStartsLife = false, -- the backend itself clears modifiers and enters KidAir (CharacterService)
		SpawnRules = nil :: any,
		SpawnProtection = 1.6,
		ActiveMap = nil :: Model?,
		Logger = logger,
		LogLines = logLines,
		Signals = {
			CombatantAdded = Signal.new(),
			CombatantRemoving = Signal.new(),
			StateChanged = Signal.new(),
			CharacterSpawned = Signal.new(),
			MapLoaded = Signal.new(),
			MapUnloading = Signal.new(),
		},
	}
	world.Teams = TeamManager.new({
		OnAssignmentChanged = function(combatant: Combatant, teamId: number, ownerId: number)
			combatant.TeamId = teamId
			combatant.PaintOwnerId = ownerId
		end,
	})

	------------------------------------------------------------------------------------------
	-- Time
	------------------------------------------------------------------------------------------

	function world.Clock(): number
		return world.Time
	end

	function world.ServerNow(): number
		return world.Time + DamageFakes.SERVER_TIME_OFFSET
	end

	function world.Advance(seconds: number)
		world.Time += seconds
	end

	------------------------------------------------------------------------------------------
	-- Combatants and state
	------------------------------------------------------------------------------------------

	-- options: Team (default 1), Kind ("Player"/"Bot", default "Player"), State (default KidGround), Silent
	function world.AddCombatant(id: CombatantId, options: { [string]: any }?): Combatant
		local opts: { [string]: any } = options or {}
		local record = Instance.new("Folder")
		record.Name = tostring(id)
		local kind: Core.CombatantKind = opts.Kind or "Player"
		local player: any = if kind == "Player" then { UserId = 1000 + id, Name = "Player" .. id } else nil
		local combatant: Combatant = {
			Id = id,
			Kind = kind,
			Player = player,
			Name = "C" .. id,
			DisplayName = "Combatant " .. id,
			TeamId = 0,
			PaintOwnerId = 0,
			Character = nil,
			Record = record,
		}
		world.Combatants[id] = combatant
		world.States[id] = if opts.State ~= nil then opts.State else STATE.KidGround
		world.Modifiers[id] = {}
		world.Teams:Track(combatant)
		world.Teams:SetTeam(id, if opts.Team ~= nil then opts.Team else 1)
		if not opts.Silent then
			world.Signals.CombatantAdded:Fire(combatant)
		end
		return combatant
	end

	function world.RemoveCombatant(id: CombatantId)
		local combatant = world.Combatants[id]
		if combatant == nil then
			return
		end
		world.Signals.CombatantRemoving:Fire(combatant)
		world.Teams:Untrack(id)
		world.Combatants[id] = nil
		world.States[id] = nil
		world.Modifiers[id] = nil
		world.Feet[id] = nil
		world.Ground[id] = nil
		world._DropCharacter(id) -- the player left: Roblox removes the character (not a DespawnCharacter call)
	end

	function world.GetCombatant(id: CombatantId): Combatant?
		return world.Combatants[id]
	end

	function world.GetCombatants(): { Combatant }
		local list: { Combatant } = {}
		for _, combatant in world.Combatants do
			table.insert(list, combatant)
		end
		table.sort(list, function(a, b)
			return a.Id < b.Id
		end)
		return list
	end

	function world.GetState(id: CombatantId): number
		return world.States[id] or STATE.None
	end

	-- Like CharacterService: the record's State/Alive attributes, modifiers cleared on Dead/None.
	local function applyState(id: CombatantId, state: number, old: number)
		local combatant = world.Combatants[id]
		world.States[id] = state
		if combatant ~= nil then
			combatant.Record:SetAttribute("State", state)
			combatant.Record:SetAttribute("Alive", CharacterState.Info[state].Alive)
		end
		if (state == STATE.Dead or state == STATE.None) and world.Modifiers[id] ~= nil then
			world.Modifiers[id] = {}
		end
		world.Signals.StateChanged:Fire(combatant, state, old)
	end

	-- Enforces CharacterState.CanTransition like CharacterService; same state = true, no signal.
	function world.SetState(id: CombatantId, state: number, reason: string): boolean
		local combatant = world.Combatants[id]
		local old = world.GetState(id)
		local accepted = combatant ~= nil and (old == state or CharacterState.CanTransition(old, state))
		table.insert(world.StateCalls, { Id = id, State = state, Reason = reason, Accepted = accepted })
		if not accepted then
			return false
		end
		if old ~= state then
			applyState(id, state, old)
		end
		return true
	end

	-- Sets a state directly (test setup), still firing StateChanged.
	function world.ForceState(id: CombatantId, state: number)
		applyState(id, state, world.GetState(id))
	end

	function world.AddModifier(id: CombatantId, name: string, duration: number, value: number?)
		table.insert(world.ModifierCalls, { Id = id, Name = name, Duration = duration })
		local modifiers = world.Modifiers[id]
		if modifiers ~= nil then
			modifiers[name] = { ExpiresAt = world.Time + duration, Value = value }
		end
	end

	function world.RemoveModifier(id: CombatantId, name: string)
		local modifiers = world.Modifiers[id]
		if modifiers ~= nil then
			modifiers[name] = nil
		end
	end

	function world.HasModifier(id: CombatantId, name: string): boolean
		local modifiers = world.Modifiers[id]
		local modifier = if modifiers then modifiers[name] else nil
		return modifier ~= nil and world.Time < modifier.ExpiresAt
	end

	function world.GetModifierValue(id: CombatantId, name: string): number?
		local modifiers = world.Modifiers[id]
		local modifier = if modifiers then modifiers[name] else nil
		if modifier ~= nil and world.Time < modifier.ExpiresAt then
			return modifier.Value
		end
		return nil
	end

	function world.GetFeetPosition(id: CombatantId): Vector3?
		return world.Feet[id]
	end

	function world.GetGroundSample(id: CombatantId): any
		return world.Ground[id]
	end

	function world.SetGround(id: CombatantId, relation: string?)
		if relation == nil then
			world.Ground[id] = { Grounded = false, OwnerId = 0, Relation = "Neutral" }
		else
			world.Ground[id] = { Grounded = true, OwnerId = if relation == "Hostile" then 2 else 1, Relation = relation }
		end
	end

	------------------------------------------------------------------------------------------
	-- World queries
	------------------------------------------------------------------------------------------

	function world.IsInKillVolume(position: Vector3): boolean
		return #world.KillVolumes > 0 and MapQuery.isInKillVolume(world.KillVolumes, position)
	end

	function world.HasGroundBelow(origin: Vector3, length: number): boolean
		return world.GroundBelow(origin, length)
	end

	function world.AddKillVolume(center: Vector3, size: Vector3): Part
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.Size = size
		part.CFrame = CFrame.new(center)
		table.insert(world.KillVolumes, part)
		return part
	end

	------------------------------------------------------------------------------------------
	-- Paint and remotes
	------------------------------------------------------------------------------------------

	function world.Paint(source: any, spec: any)
		table.insert(world.Paints, { Source = source, Spec = spec })
	end

	function world.FireAll(name: string, payload: any)
		table.insert(world.Messages, { Kind = "All", Name = name, Payload = payload, Player = nil })
	end

	function world.FireTo(player: any, name: string, payload: any)
		table.insert(world.Messages, { Kind = "To", Name = name, Payload = payload, Player = player })
	end

	function world.MessagesNamed(name: string): { Message }
		local list: { Message } = {}
		for _, message in world.Messages do
			if message.Name == name then
				table.insert(list, message)
			end
		end
		return list
	end

	------------------------------------------------------------------------------------------
	-- Character backend
	------------------------------------------------------------------------------------------

	local live: { [Model]: CombatantId } = {}

	local function destroyCharacter(model: Model)
		live[model] = nil
		model:Destroy()
	end

	local function placeCharacter(id: CombatantId, cframe: CFrame): Model
		local previous = world.Characters[id]
		if previous ~= nil then
			destroyCharacter(previous) -- a spawn replaces the character (LoadCharacter / rig swap)
		end
		local model = Instance.new("Model")
		model.Name = "Character" .. id
		live[model] = id
		world.Characters[id] = model
		world.Feet[id] = cframe.Position
		local combatant = world.Combatants[id]
		if combatant ~= nil then
			combatant.Character = model
			if world.SpawnStartsLife then
				-- Chat 03's AttachCharacter: fresh life (modifiers cleared) and the spawn state, set by
				-- the backend itself through legal transitions (Dead -> Respawning -> KidAir).
				world.Modifiers[id] = {}
				local state = world.GetState(id)
				if state ~= STATE.KidAir then
					if state == STATE.Dead then
						world.SetState(id, STATE.Respawning, "Spawn")
					end
					if not CharacterState.CanTransition(world.GetState(id), STATE.KidAir) then
						world.SetState(id, STATE.None, "Spawn")
					end
					world.SetState(id, STATE.KidAir, "Spawn")
				end
			end
		end
		return model
	end

	function world.SpawnCharacter(id: CombatantId, cframe: CFrame): Model?
		table.insert(world.SpawnCalls, { Id = id, CFrame = cframe })
		world.InFlight[id] = (world.InFlight[id] or 0) + 1
		world.MaxInFlight[id] = math.max(world.MaxInFlight[id] or 0, world.InFlight[id])
		local mode: SpawnMode = world.SpawnMode
		local function finish()
			world.InFlight[id] -= 1
		end
		if mode == "Error" then
			finish()
			error("fake SpawnCharacter failure", 0)
		elseif mode == "Async" then
			finish()
			return nil
		elseif mode == "Yield" then
			table.insert(world.PendingSpawns, { Id = id, CFrame = cframe, Thread = coroutine.running() })
			coroutine.yield()
		end
		finish()
		if world.Combatants[id] == nil and not world.ReturnModelAfterRemoval then
			return nil -- removed while loading
		end
		local model = placeCharacter(id, cframe)
		if mode == "SyncWithSignal" or mode == "SignalNoReturn" then
			world.Signals.CharacterSpawned:Fire(world.Combatants[id], model)
		end
		return if mode == "SignalNoReturn" then nil else model
	end

	-- Resumes the oldest yielded SpawnCharacter call (mode "Yield").
	function world.ReleaseSpawn(): boolean
		local pending = table.remove(world.PendingSpawns, 1)
		if pending == nil then
			return false
		end
		task.spawn(pending.Thread)
		return true
	end

	-- (Chat 46) The client-area step RespawnModel runs before every SpawnCharacter (PrepareMode).
	function world.PrepareSpawn(id: CombatantId, feet: CFrame, replacing: boolean)
		table.insert(world.PrepareCalls, { Id = id, CFrame = feet, Replacing = replacing })
		local mode: PrepareMode = world.PrepareMode
		if mode == "Error" then
			error("fake PrepareSpawn failure", 0)
		elseif mode == "Yield" then
			table.insert(world.PendingPrepares, coroutine.running())
			coroutine.yield()
		end
	end

	-- (Chat 46) Resumes the oldest yielded PrepareSpawn (mode "Yield").
	function world.ReleasePrepare(): boolean
		local thread = table.remove(world.PendingPrepares, 1)
		if thread == nil then
			return false
		end
		task.spawn(thread)
		return true
	end

	-- Delivers a character for an "Async" spawn (CharacterSpawned).
	function world.DeliverCharacter(id: CombatantId)
		local model = placeCharacter(id, CFrame.new(world.Feet[id] or Vector3.zero))
		world.Signals.CharacterSpawned:Fire(world.Combatants[id], model)
	end

	function world._DropCharacter(id: CombatantId)
		local character = world.Characters[id]
		if character ~= nil then
			destroyCharacter(character)
			world.Characters[id] = nil
		end
	end

	function world.DespawnCharacter(id: CombatantId)
		table.insert(world.DespawnCalls, id)
		world._DropCharacter(id)
	end

	-- CharacterService detaching a character that left the world: living states become None.
	function world.LoseCharacter(id: CombatantId)
		world._DropCharacter(id)
		local combatant = world.Combatants[id]
		if combatant ~= nil then
			combatant.Character = nil
			if CharacterState.Info[world.GetState(id)].Alive then
				world.SetState(id, STATE.None, "Despawn")
			end
		end
	end

	-- Characters that exist for the combatant right now (a duplicate would make this 2).
	function world.LiveCharacters(id: CombatantId): number
		local count = 0
		for _, owner in live do
			if owner == id then
				count += 1
			end
		end
		return count
	end

	------------------------------------------------------------------------------------------
	-- Environments
	------------------------------------------------------------------------------------------

	function world.DamageEnv(): DamageModel.Environment
		return {
			Clock = world.Clock,
			ServerNow = world.ServerNow,
			GetCombatant = world.GetCombatant,
			GetCombatants = world.GetCombatants,
			GetState = world.GetState,
			SetState = world.SetState,
			HasModifier = world.HasModifier,
			GetModifierValue = world.GetModifierValue,
			GetFeetPosition = world.GetFeetPosition,
			CombatantAdded = world.Signals.CombatantAdded,
			CombatantRemoving = world.Signals.CombatantRemoving,
			StateChanged = world.Signals.StateChanged,
			GetGroundSample = world.GetGroundSample,
			CanDamage = function(attackerId: CombatantId, victimId: CombatantId): boolean
				return world.Teams:CanDamage(attackerId, victimId)
			end,
			AreHostile = function(a: CombatantId, b: CombatantId): boolean
				return world.Teams:AreHostile(a, b)
			end,
			GetPaintOwnerId = function(id: CombatantId): number
				return world.Teams:GetPaintOwnerId(id)
			end,
			Paint = world.Paint,
			IsInKillVolume = world.IsInKillVolume,
			HasGroundBelow = world.HasGroundBelow,
			FireAll = world.FireAll,
			FireTo = world.FireTo,
			Logger = world.Logger,
		}
	end

	function world.SpawnEnv(): SpawnModel.Environment
		return {
			GetTeam = function(id: CombatantId): number
				return world.Teams:GetTeam(id)
			end,
			GetTeamMembers = function(teamId: number): { Combatant }
				return world.Teams:GetTeamMembers(teamId)
			end,
			AreHostile = function(a: CombatantId, b: CombatantId): boolean
				return world.Teams:AreHostile(a, b)
			end,
			GetCombatants = world.GetCombatants,
			IsAlive = function(id: CombatantId): boolean
				return CharacterState.Info[world.GetState(id)].Alive
			end,
			GetPosition = world.GetFeetPosition,
			GetSpawnRules = function(): any
				return world.SpawnRules
			end,
			GetActiveMap = function(): Model?
				return world.ActiveMap
			end,
			MapLoaded = world.Signals.MapLoaded,
			MapUnloading = world.Signals.MapUnloading,
			Logger = world.Logger,
		}
	end

	-- `eliminated` is the DamageModel's Eliminated signal (or a fake one).
	function world.RespawnEnv(eliminated: any, getSpawnCFrame: ((CombatantId) -> CFrame)?): RespawnModel.Environment
		return {
			Now = world.ServerNow,
			GetCombatant = world.GetCombatant,
			GetCombatants = world.GetCombatants,
			GetState = world.GetState,
			SetState = world.SetState,
			AddModifier = world.AddModifier,
			SpawnCharacter = world.SpawnCharacter,
			DespawnCharacter = world.DespawnCharacter,
			CombatantAdded = world.Signals.CombatantAdded,
			CombatantRemoving = world.Signals.CombatantRemoving,
			CharacterSpawned = world.Signals.CharacterSpawned,
			StateChanged = world.Signals.StateChanged,
			GetSpawnCFrame = getSpawnCFrame or function(id: CombatantId): CFrame
				return CFrame.new(0, 18, id)
			end,
			GetSpawnProtection = function(): number
				return world.SpawnProtection
			end,
			PrepareSpawn = world.PrepareSpawn,
			Eliminated = eliminated,
			Logger = world.Logger,
		}
	end

	return world
end

-- A DamageModel on `world` with fresh signals, connected. Returns (model, signals, recorded events).
function DamageFakes.damage(world: any): (DamageModel.DamageModel, DamageModel.Signals, { any }, { any })
	local signals: DamageModel.Signals = {
		Damaged = Signal.new() :: any,
		Eliminated = Signal.new() :: any,
	}
	local eliminations: { any } = {}
	local hits: { any } = {}
	signals.Eliminated:Connect(function(event)
		table.insert(eliminations, event)
	end)
	signals.Damaged:Connect(function(request, result)
		table.insert(hits, { Request = request, Result = result })
	end)
	local model = DamageModel.new(world.DamageEnv(), signals)
	model:Connect()
	model:TrackExisting()
	return model, signals, eliminations, hits
end

-- A RespawnModel on `world` listening to `eliminated`. Returns (model, respawned list).
function DamageFakes.respawn(world: any, eliminated: any, getSpawnCFrame: ((CombatantId) -> CFrame)?): (RespawnModel.RespawnModel, { Combatant })
	local respawned: { Combatant } = {}
	local signal = Signal.new() :: any
	signal:Connect(function(combatant)
		table.insert(respawned, combatant)
	end)
	local model = RespawnModel.new(world.RespawnEnv(eliminated, getSpawnCFrame), { Respawned = signal })
	model:Connect()
	return model, respawned
end

--[[
	A map model with the SpecArena spawn pads (Documentation: DevTools/MapBuilders/SpecArena.luau):
	16 x 1 x 16 pads at (0, 0.5, -84) facing +Z (Team 1) and (0, 0.5, 84) facing -Z (Team 2).
	Extra pads: { { TeamId, CFrame, Name } }.
]]
function DamageFakes.arenaMap(extraPads: { { TeamId: number, CFrame: CFrame, Name: string } }?): Model
	local CollectionService = game:GetService("CollectionService")
	local model = Instance.new("Model")
	model.Name = "FixtureArena"
	local spawns = Instance.new("Folder")
	spawns.Name = "Spawns"
	spawns.Parent = model
	local function pad(name: string, teamId: number, cframe: CFrame)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = Vector3.new(16, 1, 16)
		part.CFrame = cframe
		part.Anchored = true
		part:SetAttribute("TeamId", teamId)
		CollectionService:AddTag(part, "SpawnPoint")
		part.Parent = spawns
	end
	pad("SpawnPad_Team1", 1, CFrame.new(0, 0.5, -84) * CFrame.Angles(0, math.pi, 0))
	pad("SpawnPad_Team2", 2, CFrame.new(0, 0.5, 84))
	local extras: { { TeamId: number, CFrame: CFrame, Name: string } } = extraPads or {}
	for _, extra in extras do
		pad(extra.Name, extra.TeamId, extra.CFrame)
	end
	return model
end

return DamageFakes
