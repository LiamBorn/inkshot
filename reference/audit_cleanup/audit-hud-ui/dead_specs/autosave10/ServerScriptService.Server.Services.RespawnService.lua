--!strict
--[[
	RespawnService — Dead -> Respawning -> spawn flow for every combatant, respawn timers, initial
	spawns, spawn protection, and character (re)creation without duplicates.

	* Eliminations (DamageService.Eliminated) respawn after the delay (SetDelay; MatchService sets the
	  mode's RespawnRules.Delay, default PlayerConfig.Respawn.Time), only while enabled. (2026-10-11, user request:
	  auto respawn 5 s after the death screen's countdown reached 0) The delay ends at the READY time (the countdown's
	  0; RESPAWN NOW is allowed from then: GetReadyTime, record attribute RespawnReadyAt); a PLAYER's automatic
	  respawn (GetRespawnTime, RespawnAt) comes PlayerConfig.Respawn.RespawnNow.AutoGrace s later, a bot's at once.
	* New combatants get their first spawn as soon as respawns are enabled; SpawnNow forces a spawn.
	  A living combatant that loses its character without an elimination (fell out of the world,
	  despawned elsewhere) is respawned after the delay.
	* Spawns go through CharacterService:SpawnCharacter at SpawnService:GetSpawnCFrame, then
	  SpawnProtected for the match's RespawnRules.SpawnProtection (default 1.6 s), then Respawned.
	* Players.CharacterAutoLoads is turned off AT RUNTIME in Start (this session only; the saved place
	  is never changed), so every character comes from here.
	* (Chat 46) Safe spawns for humans: before a player's character is created its client gets the spawn area
	  (Adapter PrepareSpawn: the persistent map sent + RequestStreamAroundAsync, bounded); and the fall guard
	  registered with DamageService:SetWorldDeathGuard puts a player that falls into the sea / a kill volume right
	  after a spawn back on it instead of splatting it (RespawnModel.HandleWorldFall).
	  (2026-10-12) "The map sent" includes the client's own confirmation of each new map (MatchService passes its
	  MapReady on: NoteMapReady); HasClientMap answers MatchService's Loading.
	* (2026-11-07, FFA on Testing Map) In a mode whose RespawnRules.ProtectionEndsOnAttack is true (FreeForAllMode), an
	  attack (shot, melee swing, thrown bomb, special) ends the attacker's SpawnProtected at once (AttackBreak).
	The rules live in RespawnModel; every outside effect goes through Adapter.
	Public API: Documentation/CONTRACTS.md §RespawnService plus the additive methods marked below.
	Owner: Chat 08 (safe spawns: Chat 46).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)

local CharacterService = require(script.Parent.CharacterService)
local DamageService = require(script.Parent.DamageService)
local ModeService = require(script.Parent.ModeService)
local SpawnService = require(script.Parent.SpawnService)

local Adapter = require(script.Adapter)
local AttackBreak = require(script.AttackBreak) -- (2026-11-07)
local ClientArea = require(script.ClientArea)
local RespawnModel = require(script.RespawnModel)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId

local log = Log.new("RespawnService")

local STEP_ERROR_INTERVAL = 5

local RespawnService = {
	Name = "RespawnService",
	Dependencies = { "CharacterService", "SpawnService", "DamageService", "ModeService" },

	-- Fired after every completed spawn (initial, respawn, SpawnNow): alive, protected, in place.
	Respawned = Signal.new() :: Core.Signal<Combatant>,
}

local model: RespawnModel.RespawnModel? = nil
local liveEnvironment: RespawnModel.Environment? = nil
local heartbeat: RBXScriptConnection? = nil
local clientArea: ClientArea.ClientArea? = nil -- (Chat 46) the live map / spawn-area tracker
local attackConnections: { any } = {} -- (2026-11-07) AttackBreak's signal connections

local function current(method: string): RespawnModel.RespawnModel
	local active = model
	if active == nil then
		error("RespawnService:" .. method .. " called before Init", 3)
	end
	return active
end

local function buildModel(environment: RespawnModel.Environment): RespawnModel.RespawnModel
	local built = RespawnModel.new(environment, { Respawned = RespawnService.Respawned })
	built:Connect()
	return built
end

function RespawnService:Init()
	-- (Chat 46) listening from Init: the boot round's map and the first joins come right after
	local area = ClientArea.new({ Logger = log })
	area:Start()
	clientArea = area
	local environment = Adapter.live({
		CharacterService = CharacterService,
		SpawnService = SpawnService,
		DamageService = DamageService,
		ModeService = ModeService,
	}, { Logger = log, ClientArea = area })
	liveEnvironment = environment
	model = buildModel(environment)
	-- (Chat 46) the fall guard reads the current model (SetEnvironmentOverrides rebuilds it)
	DamageService:SetWorldDeathGuard(function(id: CombatantId, _cause: string): boolean
		local active = model
		return active ~= nil and active:HandleWorldFall(id)
	end)
end

function RespawnService:Start()
	-- Session only: the saved place property is never changed (DEV_WORKFLOW studio content rules).
	-- From here on every character comes from RespawnService -> CharacterService:SpawnCharacter.
	Players.CharacterAutoLoads = false
	-- Everyone gets a first spawn; anyone already alive got a default character before the switch.
	current("Start"):TrackExisting(true)
	-- (2026-11-07, FFA spawn protection) an attack ends SpawnProtected in modes that ask for it. The attack services are
	-- required here, not at the top: SpecialService requires this module (every module has loaded by Start).
	local services = script.Parent :: any
	local weapons = require(services.WeaponService) :: any
	local bombs = require(services.BombService) :: any
	local specials = require(services.SpecialService) :: any
	local protected = CharacterState.Modifier.SpawnProtected
	attackConnections = AttackBreak.Connect({
		Enabled = function(): boolean
			local definition = Adapter.activeMode(ModeService, ReplicatedStorage)
			local rules = if definition ~= nil then (definition :: any).RespawnRules else nil
			return type(rules) == "table" and rules.ProtectionEndsOnAttack == true
		end,
		IsProtected = function(id: number): boolean
			return CharacterService:HasModifier(id, protected)
		end,
		Unprotect = function(id: number)
			CharacterService:RemoveModifier(id, protected)
		end,
	}, {
		ShotResolved = weapons.ShotResolved,
		MeleeSwung = weapons.MeleeSwung,
		BombEvent = bombs.BombEvent,
		SpecialActivated = specials.Activated,
	})
	local lastError = -math.huge
	heartbeat = RunService.Heartbeat:Connect(PerfProbe.Wrap("RespawnService", function()
		local active = model
		if active == nil then
			return
		end
		local ok, problem = pcall(function(): any
			active:Step()
			return nil
		end)
		if not ok then
			local now = os.clock()
			if now - lastError >= STEP_ERROR_INTERVAL then
				lastError = now
				log:Error("respawn tick failed: %s", tostring(problem))
			end
		end
	end))
end

function RespawnService:Stop()
	if heartbeat ~= nil then
		heartbeat:Disconnect()
		heartbeat = nil
	end
	for _, connection in attackConnections do
		connection:Disconnect()
	end
	attackConnections = {}
	DamageService:SetWorldDeathGuard(nil)
	local area = clientArea
	if area ~= nil then
		area:Destroy()
		clientArea = nil
	end
	local active = model
	if active ~= nil then
		active:Destroy()
	end
end

------------------------------------------------------------------------------------------------
-- Contract API (CONTRACTS.md §RespawnService)
------------------------------------------------------------------------------------------------

-- Respawns (and first spawns) start only while enabled; timers keep running while disabled.
function RespawnService:SetEnabled(enabled: boolean)
	current("SetEnabled"):SetEnabled(enabled)
end

-- Delay from elimination to respawn, for eliminations from now on (finite, >= 0).
function RespawnService:SetDelay(seconds: number)
	current("SetDelay"):SetDelay(seconds)
end

--[[
	Spawns the combatant now, even while respawns are disabled, cancelling any pending timer; a
	living combatant is re-spawned at its spawn point. Coalesced while a spawn is running (one
	follow-up spawn), so repeated calls never create extra characters.
]]
function RespawnService:SpawnNow(combatantId: CombatantId)
	current("SpawnNow"):SpawnNow(combatantId)
end

-- ServerTime of the pending (automatic) respawn; nil when alive, spawning, or while respawns are disabled.
function RespawnService:GetRespawnTime(combatantId: CombatantId): number?
	return current("GetRespawnTime"):GetRespawnTime(combatantId)
end

--[[
	(+, 2026-10-11, respawn grace) ServerTime from which the pending respawn may be asked for (the death screen's
	countdown ends; MatchService RespawnNowRules): GetRespawnTime minus a player's PlayerConfig.Respawn.RespawnNow
	.AutoGrace, = GetRespawnTime for bots; nil whenever GetRespawnTime is nil.
]]
function RespawnService:GetReadyTime(combatantId: CombatantId): number?
	return current("GetReadyTime"):GetReadyTime(combatantId)
end

------------------------------------------------------------------------------------------------
-- Additive API (documented in Documentation/handoffs/08-damage-respawn.md)
------------------------------------------------------------------------------------------------

function RespawnService:IsEnabled(): boolean
	return current("IsEnabled"):IsEnabled()
end

function RespawnService:GetDelay(): number
	return current("GetDelay"):GetDelay()
end

-- True while the combatant's character is being created.
function RespawnService:IsSpawning(combatantId: CombatantId): boolean
	return current("IsSpawning"):IsSpawning(combatantId)
end

--[[
	(Chat 28) Holds a combatant out of the world (QUIT MATCH bench): cancels its pending respawn and
	starts no timed respawn until SpawnNow (the match reset) or SetHeld(id, false). A spawn already in
	flight still completes. Unknown combatants are ignored.
]]
function RespawnService:SetHeld(combatantId: CombatantId, held: boolean)
	current("SetHeld"):SetHeld(combatantId, held)
end

function RespawnService:IsHeld(combatantId: CombatantId): boolean
	return current("IsHeld"):IsHeld(combatantId)
end

--[[
	(Chat 46) Falls put back on the spawn in the combatant's current life (a player that fell into the sea / a
	kill volume right after a spawn: PlayerConfig.Respawn.FallGuard). 0 after any other spawn.
]]
function RespawnService:GetPutBacks(combatantId: CombatantId): number
	return current("GetPutBacks"):GetPutBacks(combatantId)
end

--[[
	(+, 2026-10-12, live fix: slow devices; reference/live_fix_mapready) `player`'s client sent MapReady: it has a map
	(MatchService checked the MapId: `current` = the active map). From then on its spawns wait for its confirmation of
	each new map instead of the MapSettle timer (ClientArea; at most Respawn.ClientArea.MapWait).
]]
function RespawnService:NoteMapReady(player: Player, current: boolean)
	local area = clientArea
	if area ~= nil then
		area:NoteMapReady(player, current == true)
	end
end

-- (+, 2026-10-12) Whether nothing keeps `player`'s client from having the current map (ClientArea:HasMap; true
-- before Init). MatchService's Loading waits for every player's (MatchConfig.MapReady).
function RespawnService:HasClientMap(player: Player): boolean
	local area = clientArea
	return area == nil or area:HasMap(player)
end

--[[
	Tests only: rebuild on the live environment with some entries replaced (Adapter.EntryNames);
	nil restores the live environment. Pending respawns are dropped; the enabled flag and the delay
	carry over. Never call from game code.
]]
function RespawnService:SetEnvironmentOverrides(overrides: { [string]: any }?)
	local base = liveEnvironment
	if base == nil then
		error("RespawnService:SetEnvironmentOverrides called before Init", 2)
	end
	local environment = if overrides == nil then base else Adapter.withOverrides(base, overrides)
	local previous = model
	local enabled, delay = true, nil :: number?
	if previous ~= nil then
		enabled = previous:IsEnabled()
		delay = previous:GetDelay()
		previous:Destroy()
	end
	local rebuilt = buildModel(environment)
	rebuilt:SetEnabled(enabled)
	if delay ~= nil then
		rebuilt:SetDelay(delay)
	end
	rebuilt:TrackExisting()
	model = rebuilt
end

return RespawnService
