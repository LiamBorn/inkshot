--!strict
--[[
	DamageService — HP, damage (the only path that lowers HP), attribution and assists, eliminations,
	regeneration, enemy-ink damage from the server's ground samples, sea and kill-volume deaths, the
	victim ink burst and the combat remotes (CombatantEliminated, CombatFeedback, DamageTaken).

	There is NO client -> server damage path: no remote reaches this service. Clients request actions
	(RequestWeaponFire, ...); server systems (weapons, projectiles, bombs, specials, modes) call
	ApplyDamage / Kill. The rules live in DamageModel; every outside effect goes through Adapter.

	Replicates HP / MaxHP and (2026-10-16) InCombat on the combatant records (Keys.CombatantAttributes); Alive is written by
	CharacterService from the same authoritative state (Dead on elimination, alive again on respawn).
	Public API: Documentation/CONTRACTS.md §DamageService plus the additive methods marked below.
	Owner: Chat 08.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys) -- (2026-10-16) InCombat: the MatchPhase attribute
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)

local CharacterService = require(script.Parent.CharacterService)
local MapService = require(script.Parent.MapService)
local MovementValidationService = require(script.Parent.MovementValidationService)
local PaintService = require(script.Parent.PaintService)
local TeamService = require(script.Parent.TeamService)

local Adapter = require(script.Adapter)
local DamageModel = require(script.DamageModel)

type CombatantId = Core.CombatantId
type DamageRequest = Combat.DamageRequest
type DamageResult = Combat.DamageResult
type DamageSourceKind = Combat.DamageSourceKind
type EliminationEvent = Combat.EliminationEvent

local log = Log.new("DamageService")

local STEP_ERROR_INTERVAL = 5 -- seconds between repeated tick error lines

local DamageService = {
	Name = "DamageService",
	Dependencies = { "CharacterService", "TeamService", "MapService", "MovementValidationService", "PaintService" },

	-- Every hit that reached a living, damageable victim (Blocked = true when protection stopped it).
	Damaged = Signal.new() :: Core.Signal<DamageRequest, DamageResult>,
	-- Every elimination, after the victim is Dead (MatchService counts K/D/A; RespawnService schedules).
	Eliminated = Signal.new() :: Core.Signal<EliminationEvent>,
}

local model: DamageModel.DamageModel? = nil
local liveEnvironment: DamageModel.Environment? = nil
local heartbeat: RBXScriptConnection? = nil
local worldGuard: DamageModel.WorldDeathGuard? = nil -- (Chat 46) kept across SetEnvironmentOverrides rebuilds
local phaseConnection: RBXScriptConnection? = nil -- (2026-10-16) InCombat: the MatchPhase watcher

local function current(method: string): DamageModel.DamageModel
	local active = model
	if active == nil then
		error("DamageService:" .. method .. " called before Init", 3)
	end
	return active
end

--[[
	(2026-10-16, Teleporting InkShot D9) In-combat windows (the InCombat record attribute; DamageService.CombatWindow)
	run only while the match phase leaves controls free: time's up, results, reset, loading and intro end them all.
]]
local function combatAllowed(): boolean
	return not MatchPhases.ControlsLocked(ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase))
end

local function buildModel(environment: DamageModel.Environment): DamageModel.DamageModel
	local built = DamageModel.new(environment, {
		Damaged = DamageService.Damaged,
		Eliminated = DamageService.Eliminated,
	})
	built:SetWorldDeathGuard(worldGuard)
	built:Connect()
	built:SetCombatTracking(combatAllowed()) -- (2026-10-16)
	return built
end

function DamageService:Init()
	local environment = Adapter.live({
		CharacterService = CharacterService,
		TeamService = TeamService,
		MapService = MapService,
		MovementValidationService = MovementValidationService,
		PaintService = PaintService,
	}, { Logger = log })
	liveEnvironment = environment
	model = buildModel(environment)
end

function DamageService:Start()
	current("Start"):TrackExisting()
	local interval = 1 / WorldConfig.ServerTickRate
	local accumulated = 0
	local lastError = -math.huge
	heartbeat = RunService.Heartbeat:Connect(PerfProbe.Wrap("DamageService", function(dt: number)
		accumulated += dt
		if accumulated < interval then
			return
		end
		local step = accumulated
		accumulated = 0
		local active = model
		if active == nil then
			return
		end
		local ok, problem = pcall(function(): any
			active:Step(step)
			return nil
		end)
		if not ok then
			local now = os.clock()
			if now - lastError >= STEP_ERROR_INTERVAL then
				lastError = now
				log:Error("damage tick failed: %s", tostring(problem))
			end
		end
	end))
	-- (2026-10-16) InCombat: a phase that locks controls ends every in-combat window; free controls resume tracking.
	phaseConnection = ReplicatedStorage:GetAttributeChangedSignal(Keys.MatchAttributes.MatchPhase):Connect(function()
		local active = model
		if active ~= nil then
			active:SetCombatTracking(combatAllowed())
		end
	end)
end

function DamageService:Stop()
	if heartbeat ~= nil then
		heartbeat:Disconnect()
		heartbeat = nil
	end
	if phaseConnection ~= nil then
		phaseConnection:Disconnect()
		phaseConnection = nil
	end
	local active = model
	if active ~= nil then
		active:Destroy()
	end
end

------------------------------------------------------------------------------------------------
-- Contract API (CONTRACTS.md §DamageService)
------------------------------------------------------------------------------------------------

--[[
	The ONLY way HP goes down. Raises on a malformed request (not a table, non-integer ids,
	non-finite or negative Amount, unknown SourceKind). Unknown/dead victims and zero amounts have no
	effect; friendly fire follows TeamService:CanDamage; SpawnProtected / Invulnerable block
	(Blocked = true); Armored multiplies the amount.
]]
function DamageService:ApplyDamage(request: DamageRequest): DamageResult
	return current("ApplyDamage"):ApplyDamage(request)
end

--[[
	Forced elimination (sea, kill volumes, mode rules): bypasses protection, armour and friendly
	fire. With no attacker, an "Environment" kill credits the last attacker within
	PlayerConfig.SeaDeath.KillCreditWindow. Dead or unknown victims are ignored.
]]
function DamageService:Kill(victimId: CombatantId, sourceKind: DamageSourceKind, attackerId: CombatantId?)
	current("Kill"):Kill(victimId, sourceKind, attackerId)
end

function DamageService:GetHealth(id: CombatantId): number
	return current("GetHealth"):GetHealth(id)
end

function DamageService:GetMaxHealth(id: CombatantId): number
	return current("GetMaxHealth"):GetMaxHealth(id)
end

function DamageService:IsAlive(id: CombatantId): boolean
	return current("IsAlive"):IsAlive(id)
end

-- Restores up to `amount` HP to a living combatant (never above max).
function DamageService:Heal(id: CombatantId, amount: number)
	current("Heal"):Heal(id, amount)
end

-- Clears the combat history and restores full HP to a living combatant (dead ones stay dead).
function DamageService:ResetHealth(id: CombatantId)
	current("ResetHealth"):ResetHealth(id)
end

------------------------------------------------------------------------------------------------
-- Additive API (documented in Documentation/handoffs/08-damage-respawn.md)
------------------------------------------------------------------------------------------------

--[[
	(Chat 46, handoffs/46-safe-spawn.md) The guard asked before every sea / kill-volume splat of the damage tick:
	guard(combatantId, "Sea" | "KillVolume") -> true claims the fall (the combatant is put back on its spawn), so
	no splat happens (no state change, no event, no kill feed row). RespawnService registers its fall guard here
	(it depends on DamageService, not the other way round). Must not yield; nil clears it. Forced Kill calls are
	never guarded.
]]
function DamageService:SetWorldDeathGuard(guard: DamageModel.WorldDeathGuard?)
	if guard ~= nil and type(guard) ~= "function" then
		error("DamageService:SetWorldDeathGuard: guard must be a function or nil (got " .. typeof(guard) .. ")", 2)
	end
	worldGuard = guard
	local active = model
	if active ~= nil then
		active:SetWorldDeathGuard(guard)
	end
end

--[[
	(2026-10-16, Teleporting InkShot D9) True while the combatant is alive and dealt or took weapon / ability damage
	(Weapon / Bomb / Special, HP lost) in the last CombatWindow.Seconds (4 s). The same rule is replicated as the record
	attribute InCombat (Keys.CombatantAttributes.InCombat), written only when it changes.
]]
function DamageService:IsInCombat(id: CombatantId): boolean
	return current("IsInCombat"):IsInCombat(id)
end

--[[
	Tests only: rebuild the damage model on the live environment with some entries replaced
	(Adapter.EntryNames); nil restores the live environment. Health state is reset. Never call
	from game code.
]]
function DamageService:SetEnvironmentOverrides(overrides: { [string]: any }?)
	local base = liveEnvironment
	if base == nil then
		error("DamageService:SetEnvironmentOverrides called before Init", 2)
	end
	local environment = if overrides == nil then base else Adapter.withOverrides(base, overrides)
	local previous = model
	if previous ~= nil then
		previous:Destroy()
	end
	local rebuilt = buildModel(environment)
	rebuilt:TrackExisting()
	model = rebuilt
end

return DamageService
