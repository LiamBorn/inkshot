--!strict
--[[
	SpawnService — spawn pads of the active map (SpawnPoint tags), pad choice per team and mode
	SpawnRules, INKWAVE ring slots and drop height, spawn facing, and the enemy spawn-barrier
	description for movement / validation code.

	Follows MapService (MapLoaded / MapUnloading) and MatchService's LoadFromMap calls, so the pads
	always belong to Workspace.ActiveMap. The rules live in SpawnModel; every outside effect goes
	through Adapter.
	Public API: Documentation/CONTRACTS.md §SpawnService plus the additive methods marked below.
	Owner: Chat 08.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

local CharacterService = require(script.Parent.CharacterService)
local MapService = require(script.Parent.MapService)
local ModeService = require(script.Parent.ModeService)
local MovementValidationService = require(script.Parent.MovementValidationService)
local TeamService = require(script.Parent.TeamService)

local Adapter = require(script.Adapter)
local SpawnModel = require(script.SpawnModel)

type CombatantId = Core.CombatantId
type TeamId = Core.TeamId

local log = Log.new("SpawnService")

local SpawnService = {
	Name = "SpawnService",
	-- (Chat 28) MovementValidationService: trusted positions (security M1); acyclic (it needs none of these)
	Dependencies = { "MapService", "TeamService", "CharacterService", "ModeService", "MovementValidationService" },
}

local model: SpawnModel.SpawnModel? = nil
local liveEnvironment: SpawnModel.Environment? = nil

local function current(method: string): SpawnModel.SpawnModel
	local active = model
	if active == nil then
		error("SpawnService:" .. method .. " called before Init", 3)
	end
	return active
end

function SpawnService:Init()
	local environment = Adapter.live({
		MapService = MapService,
		TeamService = TeamService,
		CharacterService = CharacterService,
		ModeService = ModeService,
		MovementValidationService = MovementValidationService,
	}, { Logger = log })
	liveEnvironment = environment
	local built = SpawnModel.new(environment)
	built:Connect()
	model = built
end

function SpawnService:Start()
	current("Start"):LoadActiveMap()
end

function SpawnService:Stop()
	local active = model
	if active ~= nil then
		active:Destroy()
	end
end

------------------------------------------------------------------------------------------------
-- Contract API (CONTRACTS.md §SpawnService)
------------------------------------------------------------------------------------------------

-- Reads the SpawnPoint pads of `map` (MatchService calls it after every map load; idempotent).
function SpawnService:LoadFromMap(map: Model)
	current("LoadFromMap"):LoadFromMap(map)
end

--[[
	Where the combatant spawns now: team pad (per the match's SpawnRules strategy) + ring slot + drop
	height, facing along the pad's LookVector. The position is the FEET point.
]]
function SpawnService:GetSpawnCFrame(combatantId: CombatantId): CFrame
	return current("GetSpawnCFrame"):GetSpawnCFrame(combatantId)
end

-- The team's pad (first by full name), nil if the active map has none.
function SpawnService:GetTeamSpawnPad(teamId: TeamId): BasePart?
	return current("GetTeamSpawnPad"):GetTeamSpawnPad(teamId)
end

------------------------------------------------------------------------------------------------
-- Additive API (documented in Documentation/handoffs/08-damage-respawn.md)
------------------------------------------------------------------------------------------------

-- The pad a spawn of this combatant would use now (strategy applied).
function SpawnService:GetSpawnPad(combatantId: CombatantId): BasePart?
	return current("GetSpawnPad"):GetSpawnPad(combatantId)
end

-- The combatant's ring slot (0-based).
function SpawnService:GetSpawnSlot(combatantId: CombatantId): number
	return current("GetSpawnSlot"):GetSlot(combatantId)
end

-- Every loaded pad by TeamId (copies).
function SpawnService:GetSpawnPads(): { [TeamId]: { BasePart } }
	return current("GetSpawnPads"):GetSpawnPads()
end

-- The rules in effect: { Strategy, DropHeight } (the match's SpawnRules, else the defaults).
function SpawnService:GetRules(): SpawnModel.ResolvedRules
	return current("GetRules"):GetRules()
end

--[[
	Enemy spawn barriers: { TeamId, Pad, Center (pad top centre), Radius (PlayerConfig
	.SpawnBarrierRadius), MinY } for every team pad. Combatants of other teams above MinY and closer
	than Radius (horizontally) must be pushed out (movement / validation).
]]
function SpawnService:GetSpawnBarriers(): { SpawnModel.SpawnBarrier }
	return current("GetSpawnBarriers"):GetSpawnBarriers()
end

function SpawnService:IsInEnemySpawnBarrier(combatantId: CombatantId, position: Vector3): boolean
	return current("IsInEnemySpawnBarrier"):IsInEnemySpawnBarrier(combatantId, position)
end

--[[
	Tests only: rebuild on the live environment with some entries replaced (Adapter.EntryNames);
	nil restores the live environment. The active map's pads are reloaded. Never call from game code.
]]
function SpawnService:SetEnvironmentOverrides(overrides: { [string]: any }?)
	local base = liveEnvironment
	if base == nil then
		error("SpawnService:SetEnvironmentOverrides called before Init", 2)
	end
	local environment = if overrides == nil then base else Adapter.withOverrides(base, overrides)
	local previous = model
	if previous ~= nil then
		previous:Destroy()
	end
	local rebuilt = SpawnModel.new(environment)
	rebuilt:Connect()
	rebuilt:LoadActiveMap()
	model = rebuilt
end

return SpawnService
