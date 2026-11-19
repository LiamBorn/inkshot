--!strict
--[[
	Adapter — SpawnService's single seam to TeamService, CharacterService, MapService, ModeService
	and the replicated match attributes. SpawnModel only sees the Environment built here (specs pass
	fakes; integration specs swap entries through SpawnService:SetEnvironmentOverrides).

	The running match's SpawnRules come from the ModeDefinition named by the ReplicatedStorage
	attribute Keys.MatchAttributes.ModeId while Keys.MatchAttributes.MatchPhase is an in-match phase
	(Shared/Modes/MatchPhases.IsInMatch) — MatchService depends on SpawnService, so SpawnService reads
	the replicated match state instead of requiring MatchService.

	Positions handed to SpawnModel are FEET positions (root centre minus CharacterRig.GetFeetOffset()).
	Owner: Chat 08.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Match = require(ReplicatedStorage.Shared.Types.Match)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local SpawnModel = require(script.Parent.SpawnModel)

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type TeamId = Core.TeamId
type Environment = SpawnModel.Environment

export type Services = {
	MapService: any,
	TeamService: any,
	CharacterService: any,
	ModeService: any,
	-- (Chat 28, security M1) positions come from GetTrustedPosition when present: a teleporting cheater
	-- cannot steer spawn-pad choices or barrier checks (nil while untrusted = not counted)
	MovementValidationService: any?,
}

export type Options = {
	Logger: Log.Logger?,
	MatchRoot: Instance?, -- where the match attributes live (default ReplicatedStorage)
}

local Adapter = {}

--[[
	The running match's ModeDefinition, or nil outside a match: MatchPhase attribute in-match and a
	registered ModeId attribute.
]]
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

local function optionalSignal(service: any, name: string): any
	local value = if type(service) == "table" then service[name] else nil
	return if type(value) == "table" and type(value.Connect) == "function" then value else nil
end

function Adapter.live(services: Services, options: Options?): Environment
	local opts: Options = options or {}
	local log = opts.Logger or Log.new("SpawnService")
	local root: Instance = opts.MatchRoot or ReplicatedStorage
	local teams = services.TeamService
	local characters = services.CharacterService
	local maps = services.MapService
	local modes = services.ModeService
	local movement = services.MovementValidationService
	local feetOffset = Vector3.new(0, CharacterRig.GetFeetOffset(), 0)

	local environment: Environment = {
		GetTeam = function(id: CombatantId): TeamId
			return teams:GetTeam(id)
		end,
		GetTeamMembers = function(teamId: TeamId): { Combatant }
			return teams:GetTeamMembers(teamId)
		end,
		AreHostile = function(a: CombatantId, b: CombatantId): boolean
			return teams:AreHostile(a, b) == true
		end,
		GetCombatants = function(): { Combatant }
			return characters:GetCombatants()
		end,
		IsAlive = function(id: CombatantId): boolean
			local info = CharacterState.Info[characters:GetState(id)]
			return info ~= nil and info.Alive
		end,
		GetPosition = function(id: CombatantId): Vector3?
			if movement ~= nil then
				-- (Chat 28, M1) the latest validated root position; nil while the combatant is untrusted
				local ok, trusted = pcall(movement.GetTrustedPosition, movement, id)
				if ok then
					return if typeof(trusted) == "Vector3" then trusted - feetOffset else nil
				end
			end
			local rootPart = characters:GetRootPart(id)
			return if rootPart ~= nil then rootPart.Position - feetOffset else nil
		end,
		GetSpawnRules = function(): Match.SpawnRules?
			local definition = Adapter.activeMode(modes, root)
			return if definition then definition.SpawnRules else nil
		end,
		GetActiveMap = function(): Model?
			local map = maps:GetActiveMap()
			return if typeof(map) == "Instance" and map:IsA("Model") then map else nil
		end,
		-- MapService creates these in its module body; optional so fakes may omit them.
		MapLoaded = optionalSignal(maps, "MapLoaded"),
		MapUnloading = optionalSignal(maps, "MapUnloading"),
		Logger = log,
	}
	return environment
end

local ENTRY_NAMES = table.freeze({
	GetTeam = true,
	GetTeamMembers = true,
	AreHostile = true,
	GetCombatants = true,
	IsAlive = true,
	GetPosition = true,
	GetSpawnRules = true,
	GetActiveMap = true,
	MapLoaded = true,
	MapUnloading = true,
	Logger = true,
})

Adapter.EntryNames = ENTRY_NAMES

function Adapter.withOverrides(base: Environment, overrides: { [string]: any }): Environment
	local merged = table.clone(base :: any)
	for key, value in overrides do
		if type(key) ~= "string" or not ENTRY_NAMES[key] then
			error("SpawnService:SetEnvironmentOverrides: unknown environment entry " .. tostring(key), 3)
		end
		merged[key] = value
	end
	return merged :: Environment
end

return Adapter
