--!strict
--[[
	Environment — the live MatchEnvironment: MatchService's single adapter to the other services,
	to replication and to the clock. MatchMachine never touches any of them directly, which is what
	lets tests run it with fakes.

	Services owned by other chats may still be skeletons while they are built in parallel: every
	call checks that the method exists (skipped until the service implements it) and runs protected,
	so a failing service is logged instead of breaking the match loop. Signals are looked up when the
	environment is built (MatchService:Init, after every dependency's Init created its signals).

	Replication: ReplicatedStorage attributes (Keys.MatchAttributes) and the messages
	MatchStateChanged, MatchScoreUpdated, MatchResults and Notify through
	Shared/Networking/Net (Net.Server.FireAll / Net.Server.Fire, CONTRACTS.md §3). A failing send is
	logged (throttled) and never breaks the match loop.
	(top 3 show, t3-server, 2026-10-21; reference/top3_show/build/CONTRACT.md "Data") GetLifetimeSplats (a player's
	profile Stats.Kills, DataService), RewardsWithheld (the admin-power reward rule: ProgressionService's RewardPolicy
	with AdminService.Powers) and GetTop3Spots (the active map's Showcase/Top3 spots: Shared/Maps/Top3Spots.list, else
	the folder's parts) feed the match-end Showcase's Top 3; their modules are required on first use (a match's end).
	Owner: Chat 09.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Match = require(ReplicatedStorage.Shared.Types.Match)
local Paint = require(ReplicatedStorage.Shared.Types.Paint)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local MatchMachine = require(script.Parent.MatchMachine)

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type TeamId = Core.TeamId
type Loadout = Combat.Loadout
type TurfCoverage = Paint.TurfCoverage
type MatchEnvironment = MatchMachine.MatchEnvironment

-- The dependency modules (typed loosely on purpose: several are skeletons until their chats merge).
export type Services = {
	CharacterService: any,
	TeamService: any,
	MapService: any,
	SpawnService: any,
	RespawnService: any,
	TurfGridService: any,
	PaintService: any,
	DamageService: any,
	ObjectiveService: any,
	WeaponService: any,
	InventoryService: any, -- (Chat 09B) saved loadouts restored after a match
}

local ERROR_LOG_INTERVAL = 5 -- seconds between repeated error lines for the same call

local Environment = {}

--[[
	Builds the live environment. `root` receives the match attributes (ReplicatedStorage).
]]
function Environment.live(services: Services, log: Log.Logger, root: Instance): MatchEnvironment
	local reported: { [string]: boolean } = {}
	local lastError: { [string]: number } = {}

	local function logFailure(key: string, problem: any)
		local now = os.clock()
		local last = lastError[key]
		if last == nil or now - last >= ERROR_LOG_INTERVAL then
			lastError[key] = now
			log:Error("%s failed: %s", key, tostring(problem))
		end
	end

	-- service:method(...) when implemented; (true, result) or (false, nil).
	local function call(serviceName: string, method: string, ...: any): (boolean, any)
		local service = (services :: any)[serviceName]
		local fn = if type(service) == "table" then service[method] else nil
		local key = serviceName .. ":" .. method
		if type(fn) ~= "function" then
			if not reported[key] then
				reported[key] = true
				log:Error("%s is not implemented; skipped", key) -- (audit 2026-11-12, server_match#35: was a Debug line)
			end
			return false, nil
		end
		local ok, result = pcall(fn, service, ...)
		if not ok then
			logFailure(key, result)
			return false, nil
		end
		return true, result
	end

	-- A service signal, or nil while the service does not provide it yet.
	local function signal(serviceName: string, name: string): any
		local service = (services :: any)[serviceName]
		local value = if type(service) == "table" then service[name] else nil
		if type(value) == "table" and type(value.Connect) == "function" then
			return value
		end
		return nil
	end

	local function fireAll(message: string, payload: any)
		local ok, problem = pcall(Net.Server.FireAll, message, payload)
		if not ok then
			logFailure("Net.Server.FireAll(" .. message .. ")", problem)
		end
	end

	local function fireTo(player: Player, message: string, payload: any)
		local ok, problem = pcall(Net.Server.Fire, message, player, payload)
		if not ok then
			logFailure("Net.Server.Fire(" .. message .. ")", problem)
		end
	end

	-- (top 3 show, 2026-10-21) A module the Top 3 extras read (path from `parent`), required on first use: they run
	-- only at a match's end, and MatchService does not depend on their services. nil while it is missing or fails.
	local loaded: { [Instance]: any } = {}
	local function lateModule(parent: Instance?, ...: string): any
		local target: Instance? = parent
		for _, name in { ... } do
			target = if target ~= nil then target:FindFirstChild(name) else nil
		end
		if target == nil or not target:IsA("ModuleScript") then
			return nil
		end
		if loaded[target] ~= nil then
			return loaded[target]
		end
		local ok, result = pcall(require, target :: any)
		if not ok then
			logFailure("require(" .. target:GetFullName() .. ")", result)
			return nil
		end
		loaded[target] = result
		return result
	end
	local servicesFolder: Instance? = script.Parent and script.Parent.Parent

	-- (top 3 show) The Player behind a combatant (CharacterService, else the CombatantId attribute the way
	-- ProgressionService resolves rewards); nil for bots and players who are leaving.
	local function playerOf(combatantId: CombatantId): Player?
		local found, combatant = call("CharacterService", "GetCombatant", combatantId)
		local player: any = if found and type(combatant) == "table" then combatant.Player else nil
		if typeof(player) == "Instance" and player:IsA("Player") and player.Parent ~= nil then
			return player
		end
		for _, candidate in Players:GetPlayers() do
			if candidate:GetAttribute(Keys.PlayerAttributes.CombatantId) == combatantId then
				return candidate
			end
		end
		return nil
	end

	-- (top 3 show) The spots under the map's Showcase/Top3 folder (CONTRACT.md "Spots"), read here when
	-- Shared/Maps/Top3Spots is missing or fails, the way its list() reads them: enabled BaseParts by name, Weight
	-- (default 1; 0 or less leaves the spot out).
	local function folderSpots(map: Instance): { { Name: string, Weight: number } }
		local spots: { { Name: string, Weight: number } } = {}
		local showcase = map:FindFirstChild("Showcase")
		local folder = if showcase ~= nil then showcase:FindFirstChild("Top3") else nil
		if folder == nil then
			return spots
		end
		for _, part in folder:GetChildren() do
			local given = part:GetAttribute("Weight")
			local weight = if type(given) == "number" and given == given and given < math.huge then given else 1
			if part:IsA("BasePart") and part:GetAttribute("Enabled") ~= false and weight > 0 then
				table.insert(spots, { Name = part.Name, Weight = weight })
			end
		end
		table.sort(spots, function(a, b): boolean
			return a.Name < b.Name
		end)
		return spots
	end

	-- (2026-10-11, the match HUD's Lobby button) When each combatant last lost health (os.clock), for
	-- SecondsSinceDamage (the rotation's QuitCombatLock). A respawn or the combatant leaving forgets it.
	local hurtAt: { [CombatantId]: number } = {}
	local function forget(combatant: any)
		if type(combatant) == "table" and type(combatant.Id) == "number" then
			hurtAt[combatant.Id] = nil
		end
	end
	local damaged = signal("DamageService", "Damaged")
	if damaged ~= nil then
		damaged:Connect(function(request: any, result: any)
			if
				type(request) == "table"
				and type(request.VictimId) == "number"
				and type(result) == "table"
				and type(result.Applied) == "number"
				and result.Applied > 0
			then
				hurtAt[request.VictimId] = os.clock()
			end
		end)
	end
	for _, source in { signal("RespawnService", "Respawned"), signal("CharacterService", "CombatantRemoving") } do
		source:Connect(forget)
	end

	local environment: MatchEnvironment = {
		Now = function(): number
			return Workspace:GetServerTimeNow()
		end,
		NewMatchId = function(): string
			return HttpService:GenerateGUID(false)
		end,

		GetCombatants = function(): { Combatant }
			local ok, list = call("CharacterService", "GetCombatants")
			if ok and type(list) == "table" then
				return table.clone(list)
			end
			return {}
		end,
		CombatantAdded = signal("CharacterService", "CombatantAdded"),
		CombatantRemoving = signal("CharacterService", "CombatantRemoving"),
		Eliminated = signal("DamageService", "Eliminated"),
		Respawned = signal("RespawnService", "Respawned"),
		ObjectiveEvent = signal("ObjectiveService", "ObjectiveEvent"),

		HasMap = function(mapId: string): boolean
			local ok, exists = call("MapService", "HasMap", mapId)
			return ok and exists == true
		end,
		MapSupportsMode = function(mapId: string, modeId: string): boolean
			local ok, supported = call("MapService", "SupportsMode", mapId, modeId)
			return ok and supported == true
		end,
		LoadMap = function(mapId: string): Model?
			local ok, map = call("MapService", "LoadMap", mapId)
			return if ok and typeof(map) == "Instance" and map:IsA("Model") then map else nil
		end,
		UnloadMap = function()
			call("MapService", "UnloadMap")
		end,
		GetActiveMapId = function(): string?
			local ok, mapId = call("MapService", "GetActiveMapId")
			return if ok and type(mapId) == "string" then mapId else nil
		end,
		PrepareMap = function(map: Model)
			-- TurfGridService registers surfaces itself on MapService.MapLoaded (Chat 04 wiring);
			-- the match only needs a fresh paint session and the map's spawn pads.
			call("TurfGridService", "ResetPaint")
			call("SpawnService", "LoadFromMap", map)
		end,
		ResetPaint = function()
			call("TurfGridService", "ResetPaint")
		end,
		GetTurfCoverage = function(): TurfCoverage
			local ok, coverage = call("TurfGridService", "GetCoverage")
			if ok and type(coverage) == "table" and type(coverage.ByOwner) == "table" then
				return coverage
			end
			return { TotalScoreableCells = 0, ByOwner = {} }
		end,
		ResetTurfPoints = function()
			call("PaintService", "ResetMatchStats")
		end,
		GetTurfPoints = function(combatantId: CombatantId): number
			local ok, points = call("PaintService", "GetTurfPoints", combatantId)
			return if ok and type(points) == "number" then points else 0
		end,
		SetupObjectives = function(map: Model, modeId: string, isParticipant: (CombatantId) -> boolean)
			call("ObjectiveService", "Setup", map, modeId)
			-- After Setup (which clears the previous filter); ObjectiveService:Clear drops it again.
			call("ObjectiveService", "SetParticipantFilter", isParticipant)
		end,
		ClearObjectives = function()
			call("ObjectiveService", "Clear")
		end,

		ConfigureTeams = function(teamType: Match.TeamType, teamCount: number, paletteId: string?)
			call("TeamService", "ConfigureMatch", teamType, teamCount, paletteId)
		end,
		AssignTeams = function(combatants: { Combatant }, assignments: { [number]: TeamId }?, roster: { Combatant }?)
			call("TeamService", "AssignTeams", combatants, assignments, roster)
		end,
		SetTeam = function(combatantId: CombatantId, teamId: TeamId)
			call("TeamService", "SetTeam", combatantId, teamId)
		end,
		ResetTeams = function()
			call("TeamService", "ResetToDefault")
		end,
		SetFriendlyFire = function(enabled: boolean)
			call("TeamService", "SetFriendlyFire", enabled)
		end,

		SetRespawnEnabled = function(enabled: boolean)
			call("RespawnService", "SetEnabled", enabled)
		end,
		SetRespawnDelay = function(seconds: number)
			call("RespawnService", "SetDelay", seconds)
		end,
		SpawnNow = function(combatantId: CombatantId)
			call("RespawnService", "SpawnNow", combatantId)
		end,
		ResetCombatant = function(combatantId: CombatantId)
			call("DamageService", "ResetHealth", combatantId)
			call("WeaponService", "ResetCombatant", combatantId)
		end,
		GetLoadout = function(combatantId: CombatantId): Loadout?
			local ok, loadout = call("WeaponService", "GetLoadout", combatantId)
			return if ok and type(loadout) == "table" then loadout else nil
		end,
		Equip = function(combatantId: CombatantId, loadout: Loadout): boolean
			local ok, equipped = call("WeaponService", "Equip", combatantId, loadout)
			return ok and equipped == true
		end,
		-- (Chat 09B) What WeaponService would equip outside a match: the player's saved loadout.
		GetPreferredLoadout = function(combatantId: CombatantId): Loadout?
			local found, combatant = call("CharacterService", "GetCombatant", combatantId)
			local player = if found and type(combatant) == "table" then combatant.Player else nil
			if typeof(player) ~= "Instance" or not player:IsA("Player") or player.Parent == nil then
				return nil -- bots, and players who are leaving
			end
			local ok, loadout = call("InventoryService", "GetLoadout", player)
			if not ok or type(loadout) ~= "table" or type(loadout.WeaponId) ~= "string" then
				return nil
			end
			-- A weapon without an archetype yet cannot be equipped (and would warn): keep the snapshot.
			local checked, implemented = call("WeaponService", "IsImplemented", loadout.WeaponId)
			if checked and implemented ~= true then
				return nil
			end
			return table.clone(loadout)
		end,

		SetAttribute = function(name: string, value: any)
			root:SetAttribute(name, value)
		end,
		FireAll = fireAll,
		FireTo = fireTo,

		-- (Chat 27B) QUIT MATCH: out of the world until the match resets. Dead first (a legal move
		-- from every living state), so removing the character is not a "lost character" that
		-- RespawnService brings back; Resetting's SpawnNow for everyone returns it to the lobby.
		-- (Chat 28) The respawn hold cancels a respawn that was pending when a dead player quit.
		Bench = function(combatantId: CombatantId)
			call("RespawnService", "SetHeld", combatantId, true)
			local okState, state = call("CharacterService", "GetState", combatantId)
			if okState and state ~= CharacterState.Id.Dead and state ~= CharacterState.Id.None then
				call("CharacterService", "SetState", combatantId, CharacterState.Id.Dead, "LeftMatch")
			end
			call("CharacterService", "DespawnCharacter", combatantId)
		end,
		-- (2026-10-11) seconds since the combatant last lost health (math.huge: not since its last spawn)
		SecondsSinceDamage = function(combatantId: CombatantId): number
			local at = hurtAt[combatantId]
			return if at ~= nil then os.clock() - at else math.huge
		end,
		-- (2026-10-12, live fix: slow devices) a human's client has the current map (its MapReady, else the timers):
		-- RespawnService:HasClientMap. True for bots and when the service cannot answer (never holds Loading forever).
		MapReady = function(combatant: Combatant): boolean
			local player: any = if type(combatant) == "table" then combatant.Player else nil
			if typeof(player) ~= "Instance" or not player:IsA("Player") then
				return true
			end
			local ok, has = call("RespawnService", "HasClientMap", player)
			return not ok or has ~= false
		end,

		-- (top 3 show, 2026-10-21) a player's lifetime splats before this match is granted: the profile's Stats.Kills
		-- (DataService:GetView); nil for bots, players who are leaving and profiles that are not loaded
		GetLifetimeSplats = function(combatantId: CombatantId): number?
			local player = playerOf(combatantId)
			local data = if player ~= nil then lateModule(servicesFolder, "DataService") else nil
			if player == nil or data == nil or type(data.GetView) ~= "function" then
				return nil
			end
			local ok, view = pcall(data.GetView, data, player)
			if not ok then
				logFailure("DataService:GetView", view)
				return nil
			end
			local stats = if type(view) == "table" then view.Stats else nil
			local kills = if type(stats) == "table" then stats.Kills else nil
			if type(kills) ~= "number" or kills ~= kills or kills < 0 or kills == math.huge then
				return nil
			end
			return kills
		end,
		-- (top 3 show) true when this match's grant skips the combatant: a player who used an admin power this round
		-- (ProgressionService's rule: RewardPolicy.isAdminRound with AdminService.Powers.UsedThisRound)
		RewardsWithheld = function(combatantId: CombatantId): boolean
			local player = playerOf(combatantId)
			if player == nil then
				return false
			end
			local policy = lateModule(servicesFolder, "ProgressionService", "RewardPolicy")
			local powers = lateModule(servicesFolder, "AdminService", "Powers")
			if policy == nil or powers == nil then
				return false
			end
			return policy.isAdminRound(player, powers.UsedThisRound) == true
		end,
		-- (top 3 show) the active map's enabled Showcase/Top3 spots, name and weight: Shared/Maps/Top3Spots.list, else
		-- the folder's parts (folderSpots); {} without a map or spots
		GetTop3Spots = function(): { { Name: string, Weight: number } }
			local found, map = call("MapService", "GetActiveMap")
			if not found or typeof(map) ~= "Instance" then
				return {}
			end
			local Top3Spots = lateModule(ReplicatedStorage:FindFirstChild("Shared"), "Maps", "Top3Spots")
			if Top3Spots == nil or type(Top3Spots.list) ~= "function" then
				return folderSpots(map)
			end
			local ok, list = pcall(Top3Spots.list, map)
			if not ok or type(list) ~= "table" then
				logFailure("Top3Spots.list", if ok then "not a list" else list)
				return folderSpots(map)
			end
			local spots: { { Name: string, Weight: number } } = {}
			for _, spot in list do
				if type(spot) == "table" and type(spot.Name) == "string" then
					local weight = if type(spot.Weight) == "number" then spot.Weight else 1
					table.insert(spots, { Name = spot.Name, Weight = weight })
				end
			end
			return spots
		end,
	}
	return environment
end

-- Every MatchEnvironment entry (signals may be absent in the live environment).
local ENTRY_NAMES = table.freeze({
	Now = true,
	NewMatchId = true,
	GetCombatants = true,
	CombatantAdded = true,
	CombatantRemoving = true,
	Eliminated = true,
	Respawned = true,
	ObjectiveEvent = true,
	HasMap = true,
	MapSupportsMode = true,
	LoadMap = true,
	UnloadMap = true,
	GetActiveMapId = true,
	PrepareMap = true,
	ResetPaint = true,
	GetTurfCoverage = true,
	ResetTurfPoints = true,
	GetTurfPoints = true,
	SetupObjectives = true,
	ClearObjectives = true,
	ConfigureTeams = true,
	AssignTeams = true,
	SetTeam = true,
	ResetTeams = true,
	SetFriendlyFire = true,
	SetRespawnEnabled = true,
	SetRespawnDelay = true,
	SpawnNow = true,
	ResetCombatant = true,
	GetLoadout = true,
	Equip = true,
	GetPreferredLoadout = true,
	SetAttribute = true,
	FireAll = true,
	FireTo = true,
	Bench = true, -- (Chat 27B)
	SecondsSinceDamage = true, -- (2026-10-11)
	MapReady = true, -- (2026-10-12)
	GetLifetimeSplats = true, -- (top 3 show, 2026-10-21)
	RewardsWithheld = true, -- (top 3 show, 2026-10-21)
	GetTop3Spots = true, -- (top 3 show, 2026-10-21)
})

Environment.EntryNames = ENTRY_NAMES

-- A copy of `base` with some entries replaced (tests keep the real services for the rest).
function Environment.withOverrides(base: MatchEnvironment, overrides: { [string]: any }): MatchEnvironment
	local merged = table.clone(base :: any)
	for key, value in overrides do
		if type(key) ~= "string" or not ENTRY_NAMES[key] then
			error("MatchService:SetEnvironmentOverrides: unknown environment entry " .. tostring(key), 3)
		end
		merged[key] = value
	end
	return merged :: MatchEnvironment
end

return Environment
