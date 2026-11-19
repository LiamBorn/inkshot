--!strict
--[[
	SpawnModel — spawn pads of the active map, pad choice per mode SpawnRules, INKWAVE ring slots
	and drop height, facing, and the enemy spawn-barrier description.

	Rules (INKWAVE @ 53b9aa3, Reference/INKWAVE_Movement.md §3.6 barrier, §10 respawn position;
	Documentation/MAP_AUTHORING.md §7):
	  * Pads are the map's SpawnPoint parts, grouped by their TeamId attribute (0 = any team / FFA).
	  * Candidate pads for a combatant: its team's pads; else the TeamId 0 pads; else every pad
	    (free-for-all maps without neutral pads share the team pads).
	  * Strategy "TeamBase": the first candidate (pads are sorted by full name). "Dispersed": the
	    candidate with the fewest living combatants within the barrier radius. "FarthestFromEnemies":
	    the candidate whose nearest living hostile is farthest away. Ties: the first candidate.
	  * Position: pad top + ring offset + DropHeight up. Slot k (the combatant's index among its
	    team's members, by Id, modulo Respawn.RingSlots) sits at angle k/RingSlots turns +
	    Respawn.RingAngleOffset, measured in the pad's frame from its LookVector toward its
	    RightVector, Respawn.RingRadius from the pad centre. The returned CFrame is the FEET point and
	    looks along the pad's LookVector (pads face the arena).
	  * DropHeight / Strategy: the active match's SpawnRules; PlayerConfig.Respawn.DropHeight and
	    "TeamBase" outside a match.
	  * (2026-11-07, FFA on Testing Map) Strategy "Random" (PlayerConfig.Respawn.RandomSpawn): a free-for-all
	    combatant (TeamId 0) spawns on a random free-for-all spawn POINT of the map (the BaseParts in
	    <map>.Spawns.<RandomSpawn.Folder>, not tagged SpawnPoint, so nothing else treats them as pads): the point's top
	    face centre + DropHeight up, facing its LookVector, no ring. Points with a living hostile within AvoidRadius
	    are skipped, so is the combatant's previous point (AvoidRepeat) while another is free; with none free, the
	    point farthest from its nearest hostile. Team combatants, or a map without points: the same random pick
	    among the candidate pads, on the ring slot. GetSpawnPad keeps answering the first candidate.
	  * Barrier: a cylinder of PlayerConfig.SpawnBarrierRadius around each team pad's top centre,
	    active above (pad top - Respawn.BarrierFloorOffset); combatants of other teams inside it are
	    to be pushed out by movement / validation code (INKWAVE pushes radially, reflecting 1.6x the
	    inward velocity). Pads with TeamId 0 have no barrier.
	Owner: Chat 08.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Match = require(ReplicatedStorage.Shared.Types.Match)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type Connection = Core.Connection
type Signal<T...> = Core.Signal<T...>
type TeamId = Core.TeamId
type SpawnRules = Match.SpawnRules

export type Environment = {
	-- TeamService
	GetTeam: (id: CombatantId) -> TeamId,
	GetTeamMembers: (teamId: TeamId) -> { Combatant }, -- ordered by Id
	AreHostile: (a: CombatantId, b: CombatantId) -> boolean,
	-- CharacterService
	GetCombatants: () -> { Combatant },
	IsAlive: (id: CombatantId) -> boolean,
	GetPosition: (id: CombatantId) -> Vector3?,
	-- The running match's SpawnRules (nil outside a match)
	GetSpawnRules: () -> SpawnRules?,
	-- MapService
	GetActiveMap: () -> Model?,
	MapLoaded: Signal<string, Model>?,
	MapUnloading: Signal<string, Model>?,
	Logger: Log.Logger?,
	-- (2026-11-07) the Random strategy's dice (specs pass a seeded one); nil = Random.new()
	Random: Random?,
}

export type SpawnBarrier = {
	TeamId: TeamId, -- the team this barrier protects; everyone on another team is pushed out
	Pad: BasePart,
	Center: Vector3, -- the pad's top centre
	Radius: number,
	MinY: number, -- the barrier acts on positions above this height
}

export type ResolvedRules = {
	Strategy: string,
	DropHeight: number,
}

type ModelData = {
	_env: Environment,
	_log: Log.Logger,
	_map: Model?,
	_pads: { [TeamId]: { BasePart } },
	_barriers: { SpawnBarrier },
	_points: { BasePart }, -- (2026-11-07) free-for-all spawn points, sorted by full name
	_lastSpot: { [CombatantId]: BasePart }, -- (2026-11-07) the point / pad each combatant's last Random spawn used
	_random: Random,
	_connections: { Connection },
	_warned: { [string]: boolean },
	_destroyed: boolean,
}

local RESPAWN = PlayerConfig.Respawn
local RANDOM_SPAWN = RESPAWN.RandomSpawn -- (2026-11-07)
local STRATEGIES: { [string]: boolean } = { TeamBase = true, Dispersed = true, FarthestFromEnemies = true, Random = true }

local SpawnModel = {}
SpawnModel.__index = SpawnModel
SpawnModel.Strategies = table.freeze(table.clone(STRATEGIES)) -- (audit 2026-11-12, modular) the one set (ModeValidator reads it)

export type SpawnModel = typeof(setmetatable({} :: ModelData, SpawnModel))

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isInteger(value: any): boolean
	return isFiniteNumber(value) and value % 1 == 0
end

local function checkId(value: any, method: string)
	if not isInteger(value) then
		error(string.format("SpawnService:%s: combatantId must be an integer (got %s)", method, tostring(value)), 3)
	end
end

-- The horizontal unit direction of `v`, or `fallback` when it is (nearly) vertical.
local function flatUnit(v: Vector3, fallback: Vector3): Vector3
	local flat = Vector3.new(v.X, 0, v.Z)
	if flat.Magnitude < 1e-4 then
		return fallback
	end
	return flat.Unit
end

local function horizontalDistance(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

function SpawnModel.new(env: Environment): SpawnModel
	return setmetatable({
		_env = env,
		_log = env.Logger or Log.new("SpawnService"),
		_map = nil,
		_pads = {},
		_barriers = {},
		_points = {},
		_lastSpot = {},
		_random = env.Random or Random.new(),
		_connections = {},
		_warned = {},
		_destroyed = false,
	} :: ModelData, SpawnModel)
end

--[[
	(2026-11-07) The free-for-all spawn points of `map`: every BasePart under <map>.Spawns.<RandomSpawn.Folder> that is
	not a SpawnPoint pad, sorted by full name. {} when the map has none.
]]
function SpawnModel.readPoints(map: Instance): { BasePart }
	local points: { BasePart } = {}
	local spawns = map:FindFirstChild(Keys.MapFolders.Spawns)
	local folder = if spawns ~= nil then spawns:FindFirstChild(RANDOM_SPAWN.Folder) else nil
	if folder == nil then
		return points
	end
	for _, item in folder:GetDescendants() do
		if item:IsA("BasePart") and not item:HasTag(Keys.Tags.SpawnPoint) then
			table.insert(points, item)
		end
	end
	table.sort(points, function(a: BasePart, b: BasePart): boolean
		return a:GetFullName() < b:GetFullName()
	end)
	return points
end

-- Follows MapService: pads of every map it loads; cleared when that map unloads.
function SpawnModel.Connect(self: SpawnModel)
	local env = self._env
	local mapLoaded: any = env.MapLoaded
	if mapLoaded ~= nil then
		table.insert(
			self._connections,
			mapLoaded:Connect(function(_mapId: string, map: Model)
				if not self._destroyed then
					self:LoadFromMap(map)
				end
			end)
		)
	end
	local mapUnloading: any = env.MapUnloading
	if mapUnloading ~= nil then
		table.insert(
			self._connections,
			mapUnloading:Connect(function(_mapId: string, map: Model)
				if not self._destroyed and map == self._map then
					self:Clear()
				end
			end)
		)
	end
end

-- Loads the map MapService already has in place (a map loaded before the signals were connected).
function SpawnModel.LoadActiveMap(self: SpawnModel)
	local map = self._env.GetActiveMap()
	if map ~= nil then
		self:LoadFromMap(map)
	end
end

function SpawnModel.Destroy(self: SpawnModel)
	self._destroyed = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self:Clear()
end

function SpawnModel._warnOnce(self: SpawnModel, key: string, format: string, ...: any)
	if not self._warned[key] then
		self._warned[key] = true
		self._log:Warn(format, ...)
	end
end

------------------------------------------------------------------------------------------------
-- Pads
------------------------------------------------------------------------------------------------

--[[
	Reads the SpawnPoint pads of `map` (idempotent; replaces the previous map's pads) and builds the
	barrier descriptions.
]]
function SpawnModel.LoadFromMap(self: SpawnModel, map: Model)
	if typeof(map) ~= "Instance" or not (map :: Instance):IsA("Model") then
		error("SpawnService:LoadFromMap: map must be a Model (got " .. typeof(map) .. ")", 2)
	end
	local pads = MapQuery.getSpawnPads(map)
	local barriers: { SpawnBarrier } = {}
	local count = 0
	local teamIds: { TeamId } = {}
	for teamId, list in pads do
		table.insert(teamIds, teamId)
		count += #list
	end
	table.sort(teamIds)
	for _, teamId in teamIds do
		if teamId <= 0 then
			continue
		end
		for _, pad in pads[teamId] do
			local top = MapQuery.getPadTop(pad)
			table.insert(barriers, {
				TeamId = teamId,
				Pad = pad,
				Center = top,
				Radius = PlayerConfig.SpawnBarrierRadius,
				MinY = top.Y - RESPAWN.BarrierFloorOffset,
			})
		end
	end
	self._map = map
	self._pads = pads
	self._barriers = barriers
	self._points = SpawnModel.readPoints(map) -- (2026-11-07)
	table.clear(self._lastSpot)
	if count == 0 then
		self._log:Warn("map %s has no SpawnPoint pads; spawns fall back to the world origin", map.Name)
	end
end

function SpawnModel.Clear(self: SpawnModel)
	self._map = nil
	self._pads = {}
	self._barriers = {}
	self._points = {}
	table.clear(self._lastSpot)
end

-- (2026-11-07) The loaded map's free-for-all spawn points (a copy).
function SpawnModel.GetSpawnPoints(self: SpawnModel): { BasePart }
	return table.clone(self._points)
end

function SpawnModel.GetMap(self: SpawnModel): Model?
	return self._map
end

-- Pads by TeamId (copies of the lists).
function SpawnModel.GetSpawnPads(self: SpawnModel): { [TeamId]: { BasePart } }
	local copy: { [TeamId]: { BasePart } } = {}
	for teamId, list in self._pads do
		copy[teamId] = table.clone(list)
	end
	return copy
end

-- The team's pad (the first by full name when a map has several), nil if none.
function SpawnModel.GetTeamSpawnPad(self: SpawnModel, teamId: TeamId): BasePart?
	if not isInteger(teamId) then
		error("SpawnService:GetTeamSpawnPad: teamId must be an integer (got " .. tostring(teamId) .. ")", 2)
	end
	local list = self._pads[teamId]
	return if list then list[1] else nil
end

function SpawnModel._allPads(self: SpawnModel): { BasePart }
	local teamIds: { TeamId } = {}
	for teamId in self._pads do
		table.insert(teamIds, teamId)
	end
	table.sort(teamIds)
	local all: { BasePart } = {}
	for _, teamId in teamIds do
		for _, pad in self._pads[teamId] do
			table.insert(all, pad)
		end
	end
	return all
end

-- Pads a combatant of `teamId` may spawn on, best first.
function SpawnModel._candidates(self: SpawnModel, teamId: TeamId): { BasePart }
	if teamId > 0 then
		local own = self._pads[teamId]
		if own ~= nil and #own > 0 then
			return own
		end
	end
	local shared = self._pads[0]
	if shared ~= nil and #shared > 0 then
		return shared
	end
	local all = self:_allPads()
	if teamId > 0 and #all > 0 then
		self:_warnOnce("noteampad" .. teamId, "no spawn pad for team %d; using any pad", teamId)
	end
	return all
end

------------------------------------------------------------------------------------------------
-- Rules and choice
------------------------------------------------------------------------------------------------

-- The SpawnRules in effect: the running match's, else TeamBase + PlayerConfig.Respawn.DropHeight.
function SpawnModel.GetRules(self: SpawnModel): ResolvedRules
	local rules = self._env.GetSpawnRules()
	local strategy = "TeamBase"
	local dropHeight = RESPAWN.DropHeight
	if type(rules) == "table" then
		if type(rules.Strategy) == "string" and STRATEGIES[rules.Strategy] then
			strategy = rules.Strategy
		end
		if isFiniteNumber(rules.DropHeight) and rules.DropHeight >= 0 then
			dropHeight = rules.DropHeight
		end
	end
	return { Strategy = strategy, DropHeight = dropHeight }
end

function SpawnModel._livingOthers(self: SpawnModel, id: CombatantId, hostileOnly: boolean): { Vector3 }
	local env = self._env
	local positions: { Vector3 } = {}
	for _, combatant in env.GetCombatants() do
		local otherId = combatant.Id
		if otherId == id or not env.IsAlive(otherId) then
			continue
		end
		if hostileOnly and not env.AreHostile(id, otherId) then
			continue
		end
		local position = env.GetPosition(otherId)
		if position ~= nil then
			table.insert(positions, position)
		end
	end
	return positions
end

-- The pad a spawn of `id` would use now (nil when no pads are loaded).
function SpawnModel.GetSpawnPad(self: SpawnModel, id: CombatantId): BasePart?
	checkId(id, "GetSpawnPad")
	local candidates = self:_candidates(self._env.GetTeam(id))
	if #candidates <= 1 then
		return candidates[1]
	end
	local strategy = self:GetRules().Strategy
	if strategy == "Dispersed" then
		local others = self:_livingOthers(id, false)
		local best, bestCount = candidates[1], math.huge
		for _, pad in candidates do
			local top = MapQuery.getPadTop(pad)
			local count = 0
			for _, position in others do
				if horizontalDistance(position, top) <= PlayerConfig.SpawnBarrierRadius then
					count += 1
				end
			end
			if count < bestCount then
				best, bestCount = pad, count
			end
		end
		return best
	elseif strategy == "FarthestFromEnemies" then
		local enemies = self:_livingOthers(id, true)
		if #enemies == 0 then
			return candidates[1]
		end
		local best, bestDistance = candidates[1], -math.huge
		for _, pad in candidates do
			local top = MapQuery.getPadTop(pad)
			local nearest = math.huge
			for _, position in enemies do
				nearest = math.min(nearest, (position - top).Magnitude)
			end
			if nearest > bestDistance then
				best, bestDistance = pad, nearest
			end
		end
		return best
	end
	return candidates[1]
end

-- The combatant's ring slot: its index among its team's members (by Id), modulo RingSlots.
function SpawnModel.GetSlot(self: SpawnModel, id: CombatantId): number
	checkId(id, "GetSlot")
	local env = self._env
	for index, member in env.GetTeamMembers(env.GetTeam(id)) do
		if member.Id == id then
			return (index - 1) % RESPAWN.RingSlots
		end
	end
	return id % RESPAWN.RingSlots
end

-- The feet point and facing for pad `pad`, ring `slot`, `dropHeight` studs above the pad top.
function SpawnModel.SlotCFrame(pad: BasePart, slot: number, dropHeight: number): CFrame
	local top = MapQuery.getPadTop(pad)
	local look = flatUnit(pad.CFrame.LookVector, Vector3.zAxis)
	local right = look:Cross(Vector3.yAxis)
	local angle = math.rad(slot / RESPAWN.RingSlots * 360 + RESPAWN.RingAngleOffset)
	local offset = (look * math.cos(angle) + right * math.sin(angle)) * RESPAWN.RingRadius
	local position = top + offset + Vector3.new(0, dropHeight, 0)
	return CFrame.lookAt(position, position + look)
end

--[[
	(2026-11-07) The Random strategy's choice among `spots` (points or pads) standing on `tops`: an index into both.
	Spots with a living hostile within RandomSpawn.AvoidRadius are out; so is the combatant's previous spot while another
	is free (AvoidRepeat); a uniform pick among the rest. Nothing free: the spot farthest from its nearest hostile
	(ties: the first).
]]
function SpawnModel._pickRandom(self: SpawnModel, id: CombatantId, spots: { BasePart }, tops: { Vector3 }): number
	local enemies = self:_livingOthers(id, true)
	local radius = RANDOM_SPAWN.AvoidRadius
	local last = if RANDOM_SPAWN.AvoidRepeat then self._lastSpot[id] else nil
	local free: { number } = {}
	local fresh: { number } = {}
	local best, bestDistance = 1, -math.huge
	for index, top in tops do
		local nearest = math.huge
		for _, position in enemies do
			nearest = math.min(nearest, (position - top).Magnitude)
		end
		if nearest > bestDistance then
			best, bestDistance = index, nearest
		end
		if nearest >= radius then
			table.insert(free, index)
			if spots[index] ~= last then
				table.insert(fresh, index)
			end
		end
	end
	local pool = if #fresh > 0 then fresh else free
	if #pool == 0 then
		return best
	end
	return pool[self._random:NextInteger(1, #pool)]
end

-- (2026-11-07) The Random strategy's spawn: a free-for-all point (TeamId 0 on a map with points), else a random
-- candidate pad on the combatant's ring slot; nil without any.
function SpawnModel._randomSpawn(self: SpawnModel, id: CombatantId, dropHeight: number): CFrame?
	local teamId = self._env.GetTeam(id)
	local points = self._points
	if teamId == 0 and #points > 0 then
		local tops: { Vector3 } = {}
		for index, point in points do
			tops[index] = MapQuery.getPadTop(point)
		end
		local index = self:_pickRandom(id, points, tops)
		local point = points[index]
		self._lastSpot[id] = point
		local look = flatUnit(point.CFrame.LookVector, Vector3.zAxis)
		local position = tops[index] + Vector3.new(0, dropHeight, 0)
		return CFrame.lookAt(position, position + look)
	end
	local candidates = self:_candidates(teamId)
	if #candidates == 0 then
		return nil
	end
	local tops: { Vector3 } = {}
	for index, pad in candidates do
		tops[index] = MapQuery.getPadTop(pad)
	end
	local pad = candidates[self:_pickRandom(id, candidates, tops)]
	self._lastSpot[id] = pad
	return SpawnModel.SlotCFrame(pad, self:GetSlot(id), dropHeight)
end

--[[
	Where combatant `id` spawns now: its pad (per the SpawnRules strategy), its ring slot, the drop
	height, facing along the pad's LookVector. The position is the FEET point. Without any pad:
	the world origin raised by the drop height (logged once). (2026-11-07) Strategy Random: _randomSpawn.
]]
function SpawnModel.GetSpawnCFrame(self: SpawnModel, id: CombatantId): CFrame
	checkId(id, "GetSpawnCFrame")
	local rules = self:GetRules()
	if rules.Strategy == "Random" then
		local spawn = self:_randomSpawn(id, rules.DropHeight)
		if spawn ~= nil then
			return spawn
		end
	end
	local pad = self:GetSpawnPad(id)
	if pad == nil then
		self:_warnOnce("nopads", "no spawn pads loaded; spawning at the world origin")
		return CFrame.new(0, rules.DropHeight, 0)
	end
	return SpawnModel.SlotCFrame(pad, self:GetSlot(id), rules.DropHeight)
end

------------------------------------------------------------------------------------------------
-- Barriers
------------------------------------------------------------------------------------------------

function SpawnModel.GetSpawnBarriers(self: SpawnModel): { SpawnBarrier }
	return table.clone(self._barriers)
end

-- True when `position` is inside the barrier of a team other than the combatant's (team modes only).
function SpawnModel.IsInEnemySpawnBarrier(self: SpawnModel, id: CombatantId, position: Vector3): boolean
	checkId(id, "IsInEnemySpawnBarrier")
	if typeof(position) ~= "Vector3" then
		error("SpawnService:IsInEnemySpawnBarrier: position must be a Vector3", 2)
	end
	local teamId = self._env.GetTeam(id)
	if teamId == 0 then
		return false
	end
	for _, barrier in self._barriers do
		if barrier.TeamId ~= teamId and position.Y > barrier.MinY and horizontalDistance(position, barrier.Center) < barrier.Radius then
			return true
		end
	end
	return false
end

return SpawnModel
