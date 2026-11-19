--!strict
--[[
	Adapter — RespawnService's single seam to CharacterService, SpawnService, DamageService,
	ModeService, the replicated match attributes and the clock. RespawnModel only sees the
	Environment built here (specs pass fakes; integration specs swap entries through
	RespawnService:SetEnvironmentOverrides).

	* SpawnService:GetSpawnCFrame is the FEET point; CharacterService:SpawnCharacter pivots the
	  model (root centre) to its CFrame, so the spawn CFrame is raised by CharacterRig.GetFeetOffset().
	* Players' characters arrive asynchronously (SpawnCharacter returns nil, CharacterSpawned follows);
	  bots' synchronously (the model is returned) — RespawnModel handles both.
	* The running match's RespawnRules.SpawnProtection comes from the ModeDefinition named by the
	  ReplicatedStorage attribute Keys.MatchAttributes.ModeId while Keys.MatchAttributes.MatchPhase is
	  an in-match phase (MatchService depends on RespawnService, so it cannot be required here).
	* (Chat 46) PrepareSpawn: a player's spawn first gets the spawn area to its client (ClientArea: the map hold
	  — skipped when the spawn replaces a living character — then RequestStreamAroundAsync, bounded); bots and an
	  Adapter built without a ClientArea skip it.
	* (2026-10-11, respawn grace) AutoGrace: a PLAYER's automatic respawn comes PlayerConfig.Respawn.RespawnNow.AutoGrace
	  seconds after the ready time (the death screen's countdown; they may press RESPAWN NOW from then); bots get 0
	  (Adapter.autoGrace).
	* (admin dashboard 2026-10-14, match helper; PLAN §5.2 N12, D7 A) FastRespawn: a combatant with the admin power
	  "FastRespawn" (AdminService.Powers, players and bots) is ready to respawn at once and respawns automatically
	  Adapter.FAST_RESPAWN_AUTO s after a splat; nil (the normal delay) for everyone else: one Powers lookup.
	Owner: Chat 08 (PrepareSpawn: Chat 46).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Match = require(ReplicatedStorage.Shared.Types.Match)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local ClientArea = require(script.Parent.ClientArea)
local RespawnModel = require(script.Parent.RespawnModel)
-- (admin dashboard 2026-10-14) Instant Respawn (the admin power "FastRespawn"); pure store, requires only Players
local Powers = require(script.Parent.Parent.AdminService.Powers)

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type Environment = RespawnModel.Environment

export type Services = {
	CharacterService: any,
	SpawnService: any,
	DamageService: any,
	ModeService: any,
}

export type Options = {
	Logger: Log.Logger?,
	MatchRoot: Instance?, -- where the match attributes live (default ReplicatedStorage)
	Now: (() -> number)?,
	-- (Chat 46) what PrepareSpawn uses for players; nil = no preparation (the spawn happens at once)
	ClientArea: ClientArea.ClientArea?,
}

local Adapter = {}

-- (admin dashboard 2026-10-14, D7 A) Instant Respawn: seconds from a splat to the automatic respawn (ready at once).
Adapter.FAST_RESPAWN_AUTO = 1.5

-- (admin dashboard 2026-10-14) The FastRespawn entry's rule: FAST_RESPAWN_AUTO with the power, else nil.
function Adapter.fastRespawn(hasPower: boolean): number?
	return if hasPower then Adapter.FAST_RESPAWN_AUTO else nil
end

-- A signal the service must provide (created in its module body or Init, before ours).
local function requireSignal(service: any, serviceName: string, name: string): any
	local value = if type(service) == "table" then service[name] else nil
	if type(value) ~= "table" or type(value.Connect) ~= "function" then
		error(string.format("RespawnService: %s.%s is missing (is %s initialised?)", serviceName, name, serviceName), 0)
	end
	return value
end

-- The running match's ModeDefinition, or nil outside a match.
function Adapter.activeMode(modeService: any, root: Instance): Match.ModeDefinition?
	local phase = root:GetAttribute(Keys.MatchAttributes.MatchPhase)
	if type(phase) ~= "string" or not MatchPhases.IsInMatch(phase) then
		return nil
	end
	local modeId = root:GetAttribute(Keys.MatchAttributes.ModeId)
	if type(modeId) ~= "string" then
		return nil
	end
	local definition = modeService:Get(modeId)
	return if type(definition) == "table" then definition else nil
end

-- The SpawnProtected duration in effect: the match's RespawnRules, else PlayerConfig.
function Adapter.spawnProtection(definition: Match.ModeDefinition?): number
	local rules = if definition then definition.RespawnRules else nil
	local seconds = if type(rules) == "table" then rules.SpawnProtection else nil
	if type(seconds) == "number" and seconds == seconds and seconds >= 0 and seconds < math.huge then
		return seconds
	end
	return PlayerConfig.Respawn.SpawnProtection
end

--[[
	(2026-10-11, respawn grace) Seconds a combatant's automatic respawn waits after its ready time: a player gets
	`config.AutoGrace` (PlayerConfig.Respawn.RespawnNow) while RESPAWN NOW is on, since they can press it from the
	ready time; bots never (they don't press it); 0 for a missing or bad value.
]]
function Adapter.autoGrace(config: any, isPlayer: boolean): number
	if not isPlayer or type(config) ~= "table" or config.Enabled ~= true then
		return 0
	end
	local seconds = config.AutoGrace
	if type(seconds) ~= "number" or seconds ~= seconds or seconds <= 0 or seconds == math.huge then
		return 0
	end
	return seconds
end

-- The CFrame CharacterService pivots the root to, for a spawn whose FEET point is `feet`.
function Adapter.rootCFrame(feet: CFrame): CFrame
	return feet + Vector3.new(0, CharacterRig.GetFeetOffset(), 0)
end

function Adapter.live(services: Services, options: Options?): Environment
	local opts: Options = options or {}
	local log = opts.Logger or Log.new("RespawnService")
	local root: Instance = opts.MatchRoot or ReplicatedStorage
	local characters = services.CharacterService
	local spawns = services.SpawnService
	local modes = services.ModeService

	local environment: Environment = {
		Now = opts.Now or function(): number
			return Workspace:GetServerTimeNow()
		end,

		GetCombatant = function(id: CombatantId): Combatant?
			return characters:GetCombatant(id)
		end,
		GetCombatants = function(): { Combatant }
			return characters:GetCombatants()
		end,
		GetState = function(id: CombatantId): number
			return characters:GetState(id)
		end,
		SetState = function(id: CombatantId, state: number, reason: string): boolean
			return characters:SetState(id, state, reason) == true
		end,
		AddModifier = function(id: CombatantId, name: string, duration: number, value: number?)
			characters:AddModifier(id, name, duration, value)
		end,
		SpawnCharacter = function(id: CombatantId, cframe: CFrame): Model?
			local model = characters:SpawnCharacter(id, Adapter.rootCFrame(cframe))
			return if typeof(model) == "Instance" and model:IsA("Model") then model else nil
		end,
		DespawnCharacter = function(id: CombatantId)
			characters:DespawnCharacter(id)
		end,
		-- (audit 2026-11-13, decision 8, server_match#23) an abandoned flight's late character never attaches
		CancelSpawn = function(id: CombatantId)
			characters:CancelSpawn(id)
		end,
		CombatantAdded = requireSignal(characters, "CharacterService", "CombatantAdded"),
		CombatantRemoving = requireSignal(characters, "CharacterService", "CombatantRemoving"),
		CharacterSpawned = requireSignal(characters, "CharacterService", "CharacterSpawned"),
		StateChanged = requireSignal(characters, "CharacterService", "StateChanged"),

		GetSpawnCFrame = function(id: CombatantId): CFrame
			return spawns:GetSpawnCFrame(id)
		end,
		GetSpawnProtection = function(): number
			return Adapter.spawnProtection(Adapter.activeMode(modes, root))
		end,
		PrepareSpawn = function(id: CombatantId, feet: CFrame, replacing: boolean)
			local area = opts.ClientArea
			local combatant = characters:GetCombatant(id)
			local player = if combatant ~= nil then combatant.Player else nil
			if area ~= nil and player ~= nil then
				area:Prepare(player, feet.Position, replacing)
			end
		end,
		-- (2026-10-11, respawn grace) players wait AutoGrace after the ready time (RESPAWN NOW), bots don't
		AutoGrace = function(id: CombatantId): number
			local combatant = characters:GetCombatant(id)
			return Adapter.autoGrace(PlayerConfig.Respawn.RespawnNow, combatant ~= nil and combatant.Player ~= nil)
		end,
		-- (admin dashboard 2026-10-14) Instant Respawn: one Powers lookup
		FastRespawn = function(id: CombatantId): number?
			return Adapter.fastRespawn(Powers.Has(id, "FastRespawn"))
		end,

		Eliminated = requireSignal(services.DamageService, "DamageService", "Eliminated"),

		Logger = log,
	}
	return environment
end

local ENTRY_NAMES = table.freeze({
	Now = true,
	GetCombatant = true,
	GetCombatants = true,
	GetState = true,
	SetState = true,
	AddModifier = true,
	SpawnCharacter = true,
	DespawnCharacter = true,
	CancelSpawn = true, -- (audit 2026-11-13, decision 8, server_match#23)
	CombatantAdded = true,
	CombatantRemoving = true,
	CharacterSpawned = true,
	StateChanged = true,
	GetSpawnCFrame = true,
	GetSpawnProtection = true,
	PrepareSpawn = true,
	AutoGrace = true, -- (2026-10-11)
	FastRespawn = true, -- (admin dashboard 2026-10-14)
	Eliminated = true,
	Logger = true,
})

Adapter.EntryNames = ENTRY_NAMES

function Adapter.withOverrides(base: Environment, overrides: { [string]: any }): Environment
	local merged = table.clone(base :: any)
	for key, value in overrides do
		if type(key) ~= "string" or not ENTRY_NAMES[key] then
			error("RespawnService:SetEnvironmentOverrides: unknown environment entry " .. tostring(key), 3)
		end
		merged[key] = value
	end
	return merged :: Environment
end

return Adapter
