--!strict
--[[
	Adapter — DamageService's single seam to the other services, the active map, the remotes and the
	clock. DamageModel only ever sees the Environment built here, which is what lets specs run it on
	fakes (and lets integration specs swap single entries through DamageService:SetEnvironmentOverrides).

	Queries go straight to the services (CharacterService, TeamService, MovementValidationService,
	MapService): their errors surface to the caller. Side effects that must never break an elimination
	half-way — the victim burst (PaintService:Paint) and the remotes (Net) — are isolated: a failure is
	logged (throttled) and the elimination still completes.

	Feet: CharacterService's root is a Ball whose centre is CharacterRig.GetFeetOffset() above the
	feet (ARCHITECTURE §9, Chat 03), the same offset MovementValidationService uses.
	(2026-10-11, base forcefields) IsSheltered asks Shared/Maps/BaseFields.sheltered with the live zones of
	Workspace.ActiveMap, the two combatants' teams, the victim's root centre and the request's SourcePosition.
	(2026-10-14, admin dashboard N10) OneShot asks AdminService.Powers whether the attacker has the OneShot power.
	Owner: Chat 08.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local BaseFieldConfig = require(ReplicatedStorage.Shared.Config.BaseFieldConfig)
local BaseFields = require(ReplicatedStorage.Shared.Maps.BaseFields)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local DamageModel = require(script.Parent.DamageModel)
local Powers = require(script.Parent.Parent.AdminService.Powers) -- (2026-10-14, admin dashboard N10) pure: requires only Players

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type Environment = DamageModel.Environment

-- The dependency modules (the live services, or fakes in specs).
export type Services = {
	CharacterService: any,
	TeamService: any,
	MapService: any,
	MovementValidationService: any,
	PaintService: any,
}

-- Server-to-client sends (Net.Server in the game; a recorder in specs).
export type NetApi = {
	FireAll: (name: string, payload: any) -> boolean,
	Fire: (name: string, player: Player, payload: any) -> boolean,
}

export type Options = {
	Logger: Log.Logger?,
	Net: NetApi?,
	Clock: (() -> number)?,
	ServerNow: (() -> number)?,
}

local ERROR_LOG_INTERVAL = 5 -- seconds between repeated error lines for the same call

local Adapter = {}

-- A signal the service must provide (created in its Init, which runs before ours).
local function requireSignal(service: any, serviceName: string, name: string): any
	local value = if type(service) == "table" then service[name] else nil
	if type(value) ~= "table" or type(value.Connect) ~= "function" then
		error(string.format("DamageService: %s.%s is missing (is %s initialised?)", serviceName, name, serviceName), 0)
	end
	return value
end

-- Runs `fn(...)` protected; failures are logged at most once per interval per label.
local function isolator(log: Log.Logger): (label: string, fn: (...any) -> ...any, ...any) -> ()
	local lastError: { [string]: number } = {}
	return function(label: string, fn: (...any) -> ...any, ...: any)
		local ok, problem = pcall(fn, ...)
		if not ok then
			local now = os.clock()
			local last = lastError[label]
			if last == nil or now - last >= ERROR_LOG_INTERVAL then
				lastError[label] = now
				log:Error("%s failed: %s", label, tostring(problem))
			end
		end
	end
end

-- The feet of a character whose root centre is `root.Position` (CharacterRig convention).
function Adapter.feetOf(root: BasePart): Vector3
	return root.Position - Vector3.new(0, CharacterRig.GetFeetOffset(), 0)
end

--[[
	The live Environment. `services` are the dependency modules; options inject the logger, the Net
	API (default Net.Server), and the clocks (default os.clock / workspace:GetServerTimeNow).
]]
function Adapter.live(services: Services, options: Options?): Environment
	local opts: Options = options or {}
	local log = opts.Logger or Log.new("DamageService")
	local net: NetApi = opts.Net or (require(ReplicatedStorage.Shared.Networking.Net) :: any).Server
	local characters = services.CharacterService
	local teams = services.TeamService
	local maps = services.MapService
	local movement = services.MovementValidationService
	local paint = services.PaintService
	local isolate = isolator(log)

	-- Kill volumes and the ground-probe filter, cached per loaded map instance.
	local cachedMap: Model? = nil
	local cachedVolumes: { BasePart } = {}
	local cachedParams: RaycastParams? = nil
	local function activeMap(): Model?
		local map = maps:GetActiveMap()
		local active: Model? = if typeof(map) == "Instance" and map:IsA("Model") and map.Parent ~= nil then map else nil
		if active ~= cachedMap then
			cachedMap = active
			if active ~= nil then
				cachedVolumes = MapQuery.getKillVolumes(active)
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Include
				params.FilterDescendantsInstances = { active }
				params.RespectCanCollide = true
				cachedParams = params
			else
				cachedVolumes = {}
				cachedParams = nil
			end
		end
		return active
	end

	local environment: Environment = {
		Clock = opts.Clock or os.clock,
		ServerNow = opts.ServerNow or function(): number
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
		HasModifier = function(id: CombatantId, name: string): boolean
			return characters:HasModifier(id, name) == true
		end,
		GetModifierValue = function(id: CombatantId, name: string): number?
			return characters:GetModifierValue(id, name)
		end,
		GetFeetPosition = function(id: CombatantId): Vector3?
			local root = characters:GetRootPart(id)
			return if root ~= nil then Adapter.feetOf(root) else nil
		end,
		CombatantAdded = requireSignal(characters, "CharacterService", "CombatantAdded"),
		CombatantRemoving = requireSignal(characters, "CharacterService", "CombatantRemoving"),
		StateChanged = requireSignal(characters, "CharacterService", "StateChanged"),

		GetGroundSample = function(id: CombatantId): DamageModel.GroundSample?
			return movement:GetGroundSample(id)
		end,

		CanDamage = function(attackerId: CombatantId, victimId: CombatantId): boolean
			return teams:CanDamage(attackerId, victimId) == true
		end,
		AreHostile = function(a: CombatantId, b: CombatantId): boolean
			return teams:AreHostile(a, b) == true
		end,
		GetPaintOwnerId = function(id: CombatantId): number
			return teams:GetPaintOwnerId(id)
		end,

		Paint = function(source: any, spec: any)
			isolate("PaintService:Paint (victim burst)", function()
				paint:Paint(source, spec)
			end)
		end,

		IsInKillVolume = function(position: Vector3): boolean
			if activeMap() == nil or #cachedVolumes == 0 then
				return false
			end
			return MapQuery.isInKillVolume(cachedVolumes, position)
		end,
		-- (2026-10-11, base forcefields) the victim in its own base, or the hit out of the attacker's base: blocked
		IsSheltered = function(request: any): boolean
			local zones = BaseFields.Active().Zones
			if #zones == 0 or type(request.AttackerId) ~= "number" then
				return false
			end
			-- contained: a lookup problem must never stop a hit from being resolved (it just isn't sheltered)
			local ok, sheltered = pcall(function(): boolean
				local attacker = characters:GetCombatant(request.AttackerId)
				local victim = characters:GetCombatant(request.VictimId)
				if attacker == nil or victim == nil then
					return false
				end
				local attackerTeam = if type(attacker.TeamId) == "number" then attacker.TeamId else 0
				local victimTeam = if type(victim.TeamId) == "number" then victim.TeamId else 0
				local root = characters:GetRootPart(request.VictimId)
				local victimPoint: Vector3? = if root ~= nil
					then Adapter.feetOf(root) + Vector3.new(0, BaseFieldConfig.Damage.VictimLift, 0)
					else nil
				local source = request.SourcePosition
				return BaseFields.sheltered(zones, attackerTeam, victimTeam, victimPoint, if typeof(source) == "Vector3" then source else nil)
			end)
			return ok and sheltered == true
		end,
		-- (2026-10-14, admin dashboard N10) the attacker's admin One Shot power
		OneShot = function(attackerId: CombatantId): boolean
			return Powers.Has(attackerId, "OneShot")
		end,
		HasGroundBelow = function(origin: Vector3, length: number): boolean
			local map = activeMap()
			local params = cachedParams
			if map == nil or params == nil then
				return true -- no map loaded: there is no sea to fall into
			end
			return Workspace:Raycast(origin, Vector3.new(0, -length, 0), params) ~= nil
		end,

		FireAll = function(name: string, payload: any)
			isolate("Net.Server.FireAll(" .. name .. ")", net.FireAll, name, payload)
		end,
		FireTo = function(player: Player, name: string, payload: any)
			isolate("Net.Server.Fire(" .. name .. ")", net.Fire, name, player, payload)
		end,

		Logger = log,
	}
	return environment
end

-- Every Environment entry name (integration specs override entries by name).
local ENTRY_NAMES = table.freeze({
	Clock = true,
	ServerNow = true,
	GetCombatant = true,
	GetCombatants = true,
	GetState = true,
	SetState = true,
	HasModifier = true,
	GetModifierValue = true,
	GetFeetPosition = true,
	CombatantAdded = true,
	CombatantRemoving = true,
	StateChanged = true,
	GetGroundSample = true,
	CanDamage = true,
	AreHostile = true,
	GetPaintOwnerId = true,
	Paint = true,
	IsInKillVolume = true,
	IsSheltered = true, -- (2026-10-11, base forcefields)
	OneShot = true, -- (2026-10-14, admin dashboard N10)
	HasGroundBelow = true,
	FireAll = true,
	FireTo = true,
	Logger = true,
})

Adapter.EntryNames = ENTRY_NAMES

-- A copy of `base` with some entries replaced (integration specs keep the real map and remotes).
function Adapter.withOverrides(base: Environment, overrides: { [string]: any }): Environment
	local merged = table.clone(base :: any)
	for key, value in overrides do
		if type(key) ~= "string" or not ENTRY_NAMES[key] then
			error("DamageService:SetEnvironmentOverrides: unknown environment entry " .. tostring(key), 3)
		end
		merged[key] = value
	end
	return merged :: Environment
end

return Adapter
