--!strict
--[[
	TeamService — team assignment, hostility (AreHostile), paint-owner mapping (team modes:
	owner = team; free-for-all: one slot per combatant) and team colours for the match.

	Until a match configures it, TeamService runs the default 2-team setup (TeamConfig) and
	auto-balances every combatant CharacterService registers, so paint and damage work in bare
	playtests. Replicates ReplicatedStorage.Teams.<TeamId> (attributes TeamId, DisplayName, Color)
	and ReplicatedStorage.PaintOwners.<OwnerId> (Color3Value). Combatant team fields are written
	through CharacterService:SetTeam (the only writer of Combatant fields).
	Public API: Documentation/CONTRACTS.md §TeamService, plus the additive methods marked below.
	Owner: Chat 09.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local Match = require(ReplicatedStorage.Shared.Types.Match)
local Paint = require(ReplicatedStorage.Shared.Types.Paint)
local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local CharacterService = require(script.Parent.CharacterService)
local TeamManager = require(script.TeamManager)

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type TeamId = Core.TeamId
type PaintOwnerId = Core.PaintOwnerId
type TeamType = Match.TeamType
type InkRelation = Paint.InkRelation

local log = Log.new("TeamService")

local TeamService = {
	Name = "TeamService",
	Dependencies = { "CharacterService" },

	-- Fires after a combatant's team or paint owner changed (CharacterService already updated).
	TeamChanged = Signal.new() :: Core.Signal<Combatant, TeamId>,
}

-- CharacterService's signals exist once Chat 03's registry is merged; until then nothing connects.
local function isSignal(value: any): boolean
	return type(value) == "table" and type(value.Connect) == "function"
end

local manager: TeamManager.TeamManager? = nil
local connections: { Core.Connection } = {}

local function current(method: string): TeamManager.TeamManager
	local active = manager
	if active == nil then
		error("TeamService:" .. method .. " called before Init", 3)
	end
	return active
end

-- CharacterService is the only writer of Combatant.TeamId/PaintOwnerId (CONTRACTS.md §4).
local function pushToCharacterService(combatant: Combatant, teamId: TeamId, ownerId: PaintOwnerId)
	local setTeam = (CharacterService :: any).SetTeam
	if type(setTeam) ~= "function" then
		return -- Chat 03's registry not merged yet: TeamService still answers every query itself.
	end
	local ok, problem = pcall(setTeam, CharacterService, combatant.Id, teamId, ownerId)
	if not ok then
		log:Error("CharacterService:SetTeam(%d, %d, %d) failed: %s", combatant.Id, teamId, ownerId, tostring(problem))
	end
end

function TeamService:Init()
	manager = TeamManager.new({
		Root = ReplicatedStorage,
		OnAssignmentChanged = function(combatant: Combatant, teamId: TeamId, ownerId: PaintOwnerId)
			pushToCharacterService(combatant, teamId, ownerId)
			TeamService.TeamChanged:Fire(combatant, teamId)
		end,
	})

	local characters = CharacterService :: any
	if isSignal(characters.CombatantAdded) then
		table.insert(
			connections,
			characters.CombatantAdded:Connect(function(combatant: Combatant)
				current("Track"):Track(combatant)
			end)
		)
	end
	if isSignal(characters.CombatantRemoving) then
		table.insert(
			connections,
			characters.CombatantRemoving:Connect(function(combatant: Combatant)
				current("Untrack"):Untrack(combatant.Id)
			end)
		)
	end
end

function TeamService:Start()
	-- Combatants registered before our connections existed (none expected, but never miss one).
	local getCombatants = (CharacterService :: any).GetCombatants
	if type(getCombatants) == "function" then
		for _, combatant in getCombatants(CharacterService) do
			current("Start"):Track(combatant)
		end
	end
end

function TeamService:Stop()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

-- Resolves a combatant TeamService has not seen yet through CharacterService.
local function ensureTracked(active: TeamManager.TeamManager, combatantId: CombatantId)
	if active:IsTracked(combatantId) then
		return
	end
	local getCombatant = (CharacterService :: any).GetCombatant
	local combatant = if type(getCombatant) == "function" then getCombatant(CharacterService, combatantId) else nil
	if combatant ~= nil then
		active:Track(combatant)
	end
end

------------------------------------------------------------------------------------------------
-- Contract API (CONTRACTS.md §TeamService)
------------------------------------------------------------------------------------------------

-- Team layout for a match; nil paletteId = TeamConfig.DefaultPaletteId. Re-places everyone.
function TeamService:ConfigureMatch(teamType: TeamType, teamCount: number, paletteId: string?)
	current("ConfigureMatch"):Configure(teamType, teamCount, paletteId)
end

--[[
	assignments: UserId -> TeamId for custom matches; everyone else is balanced against the other
	members of the match roster only (Chat 28). roster (optional, additive): the match roster, which
	replaces the balance pool; without it the pool is every combatant placed through AssignTeams since
	the last ConfigureMatch. Combatants outside the pool (spectators, benched quitters) never count.
]]
function TeamService:AssignTeams(combatants: { Combatant }, assignments: { [number]: TeamId }?, roster: { Combatant }?)
	current("AssignTeams"):AssignTeams(combatants, assignments, roster)
end

function TeamService:SetTeam(combatantId: CombatantId, teamId: TeamId)
	local active = current("SetTeam")
	ensureTracked(active, combatantId)
	active:SetTeam(combatantId, teamId)
end

function TeamService:GetTeam(combatantId: CombatantId): TeamId
	return current("GetTeam"):GetTeam(combatantId)
end

function TeamService:GetPaintOwnerId(combatantId: CombatantId): PaintOwnerId
	return current("GetPaintOwnerId"):GetPaintOwnerId(combatantId)
end

function TeamService:GetCombatantByPaintOwner(ownerId: PaintOwnerId): Combatant?
	return current("GetCombatantByPaintOwner"):GetCombatantByPaintOwner(ownerId)
end

function TeamService:AreHostile(a: CombatantId, b: CombatantId): boolean
	return current("AreHostile"):AreHostile(a, b)
end

function TeamService:GetInkRelation(viewerId: CombatantId, ownerId: PaintOwnerId): InkRelation
	return current("GetInkRelation"):GetInkRelation(viewerId, ownerId)
end

function TeamService:GetOwnerColor(ownerId: PaintOwnerId): Color3
	return current("GetOwnerColor"):GetOwnerColor(ownerId)
end

function TeamService:GetTeamMembers(teamId: TeamId): { Combatant }
	return current("GetTeamMembers"):GetTeamMembers(teamId)
end

------------------------------------------------------------------------------------------------
-- Additive API (documented in Documentation/handoffs/09-match-mode.md)
------------------------------------------------------------------------------------------------

-- { TeamType, TeamCount, PaletteId } currently in effect.
function TeamService:GetConfiguration(): TeamManager.Configuration
	return current("GetConfiguration"):GetConfiguration()
end

-- Back to the default 2-team setup (MatchService calls this after every match).
function TeamService:ResetToDefault()
	current("ResetToDefault"):Configure(TeamConfig.DefaultTeamType, TeamConfig.DefaultTeamCount, nil)
end

-- Palette ink name used as the team's display name ("Tangerine"); "" for no team.
function TeamService:GetTeamDisplayName(teamId: TeamId): string
	return current("GetTeamDisplayName"):GetTeamDisplayName(teamId)
end

-- MatchSettings.FriendlyFire for the running match (MatchService sets it; default false).
function TeamService:SetFriendlyFire(enabled: boolean)
	current("SetFriendlyFire"):SetFriendlyFire(enabled)
end

function TeamService:IsFriendlyFireEnabled(): boolean
	return current("IsFriendlyFireEnabled"):IsFriendlyFireEnabled()
end

-- Damage permission for DamageService: enemies always, teammates only with friendly fire, never self.
function TeamService:CanDamage(attackerId: CombatantId, victimId: CombatantId): boolean
	return current("CanDamage"):CanDamage(attackerId, victimId)
end

return TeamService
