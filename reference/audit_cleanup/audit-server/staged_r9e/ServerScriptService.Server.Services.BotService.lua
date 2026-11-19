--!strict
--[[
	BotService — server-side bots (CONTRACTS §6 BotService): lifecycle, match fill, and the fixed bot
	tick that runs every bot's brain (Server/Bots/BotBrain, INKWAVE @ 53b9aa3 behaviour), body
	(CharacterDriver + MovementCore on the server, state requests validated like a client's) and
	trigger (WeaponService:SubmitFire, the players' pipeline).

	Lifecycle
	  * SpawnBot registers a combatant (CharacterService:RegisterBot); RespawnService spawns it,
	    WeaponService equips it, AvatarService dresses it, MatchService takes it into a match.
	  * RemoveBot / RemoveAllBots unregister cleanly (driver released, records removed).
	  * Only bots created here are driven (specs that register their own bots keep full control).
	Matches
	  * MatchService.MatchStarted: when MatchSettings.BotFill is on, bots are registered synchronously
	    (before the roster is built) so humans + bots reach the capacity (FillPlan); their difficulty
	    is MatchSettings.BotDifficulty. They are removed when the match resets.
	  * Mid-match: a human who leaves is backfilled after Fill.BackfillDelay; a human who joins a full
	    bot-filled match takes a bot's place.
	  * Bots act only while MatchPhases.IsLive and they take part (or in free roam, dev/tests, outside
	    matches); phases that lock controls lock them too.
	Tick
	  * One RunService.PreSimulation connection; Scheduler runs Tick.Rate Hz with a CPU budget: driving,
	    aiming and firing always run, optional work (perception, goal sampling, look-ahead, A* expansions,
	    nav ink refresh) waits for the next tick once the budget share is spent. GetStats() reports the
	    measured CPU time per tick.
	  * (audit 2026-11-14, round 8b: the bot tick split) SPLIT_TICK (default false = today; SetTickOptions SplitFrames for an
	    A/B): a due tick runs half of its bots at once and the rest at the top of the next frame (the tick's dt and
	    context), then the shared path search, the nav ink step and EndTick: one CPU budget over both halves
	    (Scheduler.PauseTick / ResumeTick), so a 60 Hz server spreads the bot tick over two frames.
	Navigation: a NavGrid per map (built in the background when MapService loads a map, cached per
	map), ink-aware routing through NavInk on the live TurfGrid.
	(2026-10-11, base forcefields) a team base's field panel blocks a bot's line of sight (BaseFieldConfig.Bots
	.SightBlocked: no aiming at targets behind it); its zone is in the nav graph (NavBuilder / NavGrid BaseZones).
	(admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §5.2 N14) SetFrozen(on) / IsFrozen(): frozen
	bots stand still and never fire, throw, use specials or super jump (each one ticks as not active, the way a locked
	phase holds them); ReplicatedStorage attribute BotsFrozen. Kept until switched off (round ends don't clear it).
	Owner: Chat 17.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig) -- (PartyUI r2 2026-11-08, D10)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local BaseFieldConfig = require(ReplicatedStorage.Shared.Config.BaseFieldConfig)
local BaseFields = require(ReplicatedStorage.Shared.Maps.BaseFields)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)

local CharacterService = require(script.Parent.CharacterService)
local DamageService = require(script.Parent.DamageService)
local MapService = require(script.Parent.MapService)
local MatchService = require(script.Parent.MatchService)
local ModeService = require(script.Parent.ModeService)
local MovementValidationService = require(script.Parent.MovementValidationService)
local ObjectiveService = require(script.Parent.ObjectiveService)
local SpawnService = require(script.Parent.SpawnService)
local TeamService = require(script.Parent.TeamService)
local TurfGridService = require(script.Parent.TurfGridService)
local WeaponService = require(script.Parent.WeaponService)
local BombService = require(script.Parent.BombService)
local SpecialService = require(script.Parent.SpecialService)
local SuperJumpService = require(script.Parent.SuperJumpService)

local Bots = script.Parent.Parent.Bots
local AimModel = require(Bots.AimModel)
local BotActions = require(Bots.BotActions)
local BotBody = require(Bots.BotBody)
local BotBrain = require(Bots.BotBrain)
local BotIdentity = require(Bots.BotIdentity)
local BotWeapon = require(Bots.BotWeapon)
local FillPlan = require(Bots.FillPlan)
local NavBuilder = require(Bots.NavBuilder)
local NavGrid = require(Bots.NavGrid)
local NavInk = require(Bots.NavInk)
local Navigator = require(Bots.Navigator)
local Perception = require(Bots.Perception)
local UtilityAI = require(Bots.UtilityAI)
local Scheduler = require(Bots.Scheduler)
local Tactics = require(Bots.Tactics)

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type TeamId = Core.TeamId

local log = Log.new("BotService")

local FEET = CharacterRig.GetFeetOffset()
local INK_MAX = PlayerConfig.Ink.Max
local NAV = BotConfig.Nav
local FILL = BotConfig.Fill

type Agent = {
	Id: CombatantId,
	Difficulty: string,
	Brain: BotBrain.Brain,
	Body: BotBody.Body,
	Weapon: BotWeapon.Weapon,
	Command: BotWeapon.Command, -- reused trigger command
	Input: BotBody.Input, -- reused body input
	MatchBot: boolean,
	Self: BotBrain.SelfView,
	World: BotBrain.WorldView,
	Distance: number, -- studs travelled (stats)
	SwimTime: number, -- seconds confirmed SquidSwimming (stats)
	LastFeet: Vector3?,
	Kills: number,
	Deaths: number,
	-- (Chat 37) staggered brain updates
	Phase: number, -- this bot thinks on ticks where (tick + Phase) % Tick.BrainEvery == 0
	BrainDt: number, -- seconds since its brain last ran
	Thought: boolean, -- its brain ran at least once (the intent is valid)
}

type Snapshot = {
	Id: CombatantId,
	TeamId: TeamId,
	OwnerId: number,
	Kind: string,
	InMatch: boolean,
	Available: boolean, -- (Chat 37) its state is client-requestable (a super jump target), read once per tick
	Candidate: Perception.Candidate,
}

-- (Chat 37) What every agent of one tick shares (built once per tick instead of once per agent).
type TickContext = {
	Snapshots: { Snapshot },
	ById: { [CombatantId]: Snapshot },
	Lookup: (id: number) -> Perception.Candidate?,
	Pads: { [TeamId]: Vector3 | false }, -- spawn pad tops read this tick (false = none)
	MatchExists: boolean,
	Live: boolean,
	Locked: boolean,
	TeamCount: number,
	Objectives: { UtilityAI.ObjectiveView },
	Tactic: string, -- (Chat 45) the running mode's tactic (Tactics.ForMode; "Turf" outside matches)
}

type NavState = {
	MapId: string?,
	Map: Model?,
	Graph: NavGrid.Graph?,
	Ink: NavInk.NavInk?,
	Building: number, -- build generation (a newer map cancels an older build)
	Error: string?,
}

local BotService = {
	Name = "BotService",
	Dependencies = {
		"CharacterService",
		"TeamService",
		"WeaponService",
		"BombService",
		"SpecialService",
		"SuperJumpService",
		"MatchService",
		"TurfGridService",
		"MovementValidationService",
		"DamageService",
		"SpawnService",
		"MapService",
		"ModeService",
		"ObjectiveService",
	},

	-- Additive: a bot was created / removed (CombatantId).
	BotAdded = Signal.new() :: Core.Signal<CombatantId>,
	BotRemoved = Signal.new() :: Core.Signal<CombatantId>,
}

local agents: { [CombatantId]: Agent } = {}
local order: { CombatantId } = {}
local rotation = 0
local tickIndex = 0 -- (Chat 37) staggered brain updates
local brainEveryOverride: number? = nil -- (Chat 37) dev / A-B measurements (SetTickOptions)
-- (audit 2026-11-14, round 8b: the bot tick split) the switch, OFF (false = today: every bot of a tick on one frame). true: a due
-- tick runs the bots at even loop positions at once and the others at the top of the next frame (the tick's dt and
-- context, a fresh clock) inside the same CPU budget, so a 60 Hz server spreads the bot tick over two frames.
-- SetTickOptions { SplitFrames } overrides it (dev / A-B measurements).
local SPLIT_TICK = false
local splitOverride: boolean? = nil
-- (audit 2026-11-14, round 8b: the bot tick split) a split tick's second half, run at the top of the next tick() call
type PendingHalf = {
	Ids: { CombatantId },
	Dt: number,
	Context: TickContext,
	BrainEvery: number,
	TickIndex: number,
	Count: number, -- #order when the tick began (the path-search pass walks the same order)
	AgentsMs: number, -- the first half's agent time (sectionTimes.Agents is the whole tick's)
}
local pendingHalf: PendingHalf? = nil
local scheduler = Scheduler.new()
local actions = BotActions.new({
	BombService = BombService,
	SpecialService = SpecialService,
	SuperJumpService = SuperJumpService,
	ServerNow = function(): number
		return Workspace:GetServerTimeNow()
	end,
})
local nav: NavState = { MapId = nil, Map = nil, Graph = nil, Ink = nil, Building = 0, Error = nil }
-- Nav graphs per map id (Graph nil while Building).
type GraphEntry = { Signature: string, Graph: NavGrid.Graph?, Building: boolean }
local graphCache: { [string]: GraphEntry } = {}
local lastDamageAt: { [CombatantId]: number } = {}
local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Include
losParams.FilterDescendantsInstances = {}
losParams.IgnoreWater = true
losParams.RespectCanCollide = true
local freeRoam = false
-- (admin dashboard 2026-10-14) SetFrozen: every bot ticks as not active (stands still, holds fire)
local botsFrozen = false
local botCounter = 0
local fillRandom = Random.new()
local connections: { any } = {}
local started = false
-- Worst tick time per section (ms) since the last ResetStats: where a spike came from. Agents = all
-- agents in one tick; Agent = one agent; its Brain (decisions), Requests (trigger, sub, special and
-- super jump requests, including the services' own work on them) and Body (driver + state requests).
local sectionTimes = { Agents = 0, Agent = 0, Brain = 0, Requests = 0, Body = 0, Paths = 0, Ink = 0 }
-- (Chat 37) Total ms per section since the last ResetStats (GetStats reports the average per tick) and the
-- bots waiting for a path search per tick.
type SectionTotals = {
	Ticks: number,
	Snapshots: number,
	Agents: number,
	Refresh: number,
	Brain: number,
	Requests: number,
	Body: number,
	Paths: number,
	Ink: number,
	Searching: number,
	Waiting: number, -- bots searching WITHOUT a path to follow (standing)
}
local function newSectionTotals(): SectionTotals
	return {
		Ticks = 0,
		Snapshots = 0,
		Agents = 0,
		Refresh = 0,
		Brain = 0,
		Requests = 0,
		Body = 0,
		Paths = 0,
		Ink = 0,
		Searching = 0,
		Waiting = 0,
	}
end
local sectionTotals = newSectionTotals()
local currentFill: { BotFill: boolean, Difficulty: string, Team: boolean, MatchId: string }? = nil

--------------------------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------------------------

local function matchPhase(): string?
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	return if type(phase) == "string" then phase else nil
end

local function lineOfSight(from: Vector3, to: Vector3): boolean
	if Workspace:Raycast(from, to - from, losParams) ~= nil then
		return false
	end
	-- (2026-10-11, base forcefields) nobody is seen (or shot at) through a field panel
	return not (BaseFieldConfig.Bots.SightBlocked and BaseFields.CastPanels(from, to - from) ~= nil)
end

local function regionStats(position: Vector3, radius: number, ownerId: number): BotBrain.RegionStats
	return TurfGridService:GetRegionStats(position, radius, ownerId)
end

-- Ink owner of the registered surface at a point (0 = none / neutral).
local function ownerAt(position: Vector3, normal: Vector3): number
	return TurfGridService:GetOwnerAt(position, normal, BotConfig.Climb.SampleDistance).OwnerId
end

-- The mode objectives everyone can see (Capture the Flag flags), empty in other modes.
local function objectiveViews(): { UtilityAI.ObjectiveView }
	local views: { UtilityAI.ObjectiveView } = {}
	local service = ObjectiveService :: any
	if type(service.GetObjectiveIds) ~= "function" then
		return views
	end
	local ok, ids = pcall(service.GetObjectiveIds, service)
	if not ok or type(ids) ~= "table" then
		return views
	end
	for _, objectiveId in ids do
		local stateOk, state = pcall(service.GetObjectiveState, service, objectiveId)
		if stateOk and type(state) == "table" and state.Kind == "Flag" and typeof(state.Position) == "Vector3" then
			table.insert(views, {
				Id = objectiveId,
				Kind = "Flag",
				TeamId = if type(state.TeamId) == "number" then state.TeamId else 0,
				Status = if type(state.Status) == "string" then state.Status else "Home",
				Position = state.Position,
				HomePosition = if typeof(state.HomePosition) == "Vector3" then state.HomePosition else state.Position,
				CarrierId = if type(state.CarrierId) == "number" then state.CarrierId else nil,
			})
		end
	end
	return views
end

local function padTop(teamId: TeamId): Vector3?
	if teamId == 0 then
		return nil
	end
	local ok, pad = pcall(SpawnService.GetTeamSpawnPad, SpawnService, teamId)
	if ok and pad ~= nil then
		return MapQuery.getPadTop(pad)
	end
	return nil
end

local function hostile(a: Snapshot, b: Snapshot): boolean
	if a.Id == b.Id then
		return false
	end
	if a.TeamId ~= 0 and b.TeamId ~= 0 then
		return a.TeamId ~= b.TeamId
	end
	return true -- free-for-all
end

--------------------------------------------------------------------------------------------------
-- Navigation per map
--------------------------------------------------------------------------------------------------

--[[
	The nav graph of `map` (yields): the cached one when the map's signature matches, else waits for a build
	of the same map already running (the boot prebuild), else builds it. `yield` runs between build slices
	(it may raise "superseded" to abandon the build). Returns the graph and whether it was reused.
]]
local function graphFor(mapId: string, map: Instance, yield: () -> ()): (NavGrid.Graph, boolean)
	local signature = NavBuilder.Signature(map)
	while true do
		local cached = graphCache[mapId]
		if cached ~= nil and cached.Signature == signature then
			local graph = cached.Graph
			if graph ~= nil then
				return graph, true
			end
			if cached.Building then
				-- another build of this map (the prebuild) is running: wait for it (always a real frame: the
				-- caller's yield may return at once during the boot)
				task.wait()
				yield()
				continue
			end
		end
		break
	end
	local entry: GraphEntry = { Signature = signature, Graph = nil, Building = true }
	graphCache[mapId] = entry
	local ok, result = pcall(NavBuilder.Build, map, yield)
	entry.Building = false
	if not ok then
		if graphCache[mapId] == entry then
			graphCache[mapId] = nil
		end
		error(result, 0)
	end
	entry.Graph = result
	return result, false
end

--[[
	(Chat 37) Builds the nav graphs of the rotation's maps from their templates (ServerStorage.Maps, the same
	geometry the loaded clone has) in the background after the boot, so a round on a new map does not leave
	its bots without a graph (TidewaterPlaza: ~0.4 s of work, ~13 s of wall time under load) when the map
	loads. Half rate (two frames per slice): it never competes with a live build; once a round on the map being
	prebuilt waits for it, the build continues at the round's pace.
	(live audit 2026-11-06, 1.5) Not on a match server: it plays one match on one map (a duel's starter map, or the arcade
	map it was formed on), whose graph is built when that map loads (stretched Loading); building every rotation map's
	graph there was wasted boot work competing with it.
]]
local function isMatchServer(): boolean
	local ok, result = pcall(function(): boolean
		local Deployment = require(script.Parent.PartyService.SocialKit.Deployment) :: any
		return Deployment.IsMatchServer() == true
	end)
	return ok and result == true
end

local function prebuildGraphs()
	if not RotationConfig.Enabled or isMatchServer() then
		return
	end
	local folder = ServerStorage:FindFirstChild(Keys.Instances.MapsFolder)
	if folder == nil then
		return
	end
	for _, entry in RotationConfig.Maps do
		local template = folder:FindFirstChild(entry.MapId)
		if template ~= nil and template:IsA("Model") and graphCache[entry.MapId] == nil then
			local ok, problem = pcall(function()
				graphFor(entry.MapId, template, function()
					if nav.MapId == entry.MapId then
						-- a round on this map waits for this graph now: the round's own pacing (setMap)
						if Workspace.DistributedGameTime < NAV.SyncBuildBootSeconds then
							return
						end
						task.wait()
						return
					end
					task.wait()
					task.wait()
				end)
			end)
			if ok then
				log:Debug("nav graph for %s prebuilt", entry.MapId)
			else
				log:Warn("nav graph prebuild for %s failed: %s", entry.MapId, tostring(problem))
			end
		end
	end
end

local function setMap(mapId: string?, map: Model?)
	nav.Building += 1
	local generation = nav.Building
	nav.MapId = mapId
	nav.Map = map
	nav.Graph = nil
	nav.Ink = nil
	nav.Error = nil
	losParams.FilterDescendantsInstances = if map ~= nil then { map } else {}
	if map == nil or mapId == nil then
		return
	end
	task.spawn(function()
		local reused = false
		local ok, result = pcall(function(): NavGrid.Graph
			local graph, wasCached = graphFor(mapId, map, function()
				-- (Chat 37) right after the boot the server's frames are long (rigs, avatars): the first round's
				-- graph (~0.4 s of work) took 13-15 s in slices while its bots had none; it is built in one go
				-- then (nobody plays yet: humans wait in the lobby)
				if Workspace.DistributedGameTime < NAV.SyncBuildBootSeconds then
					return
				end
				task.wait()
				if nav.Building ~= generation then
					error("superseded", 0)
				end
			end)
			reused = wasCached
			return graph
		end)
		if nav.Building ~= generation then
			return
		end
		if not ok then
			nav.Error = tostring(result)
			log:Warn("nav graph for %s failed: %s", mapId, tostring(result))
			return
		end
		local graph = result :: NavGrid.Graph
		nav.Graph = graph
		nav.Ink = NavInk.new(graph, TurfGridService:GetGrid() :: any)
		if reused then
			log:Debug("nav graph for %s reused from the cache", mapId)
			return
		end
		log:Info(
			"nav graph for %s: %d nodes (%d valid, %d core, %d walk core), %d edges, %d hints, %.0f ms of work over %.0f ms",
			mapId,
			graph.Stats.Nodes,
			graph.Stats.Valid,
			graph.Stats.Core,
			graph.Stats.WalkCore,
			graph.Stats.Edges,
			#graph.Markers,
			graph.Stats.CpuMs,
			graph.Stats.BuildMs
		)
	end)
end

--------------------------------------------------------------------------------------------------
-- Agents
--------------------------------------------------------------------------------------------------

local bodyPorts: BotBody.Ports = {
	GetState = function(id: number): number
		return CharacterService:GetState(id)
	end,
	SetState = function(id: number, state: number, reason: string): boolean
		return CharacterService:SetState(id, state, reason)
	end,
	ValidateState = function(id: number, state: number): (boolean, string?)
		return MovementValidationService:ValidateStateRequest(id, state)
	end,
	GetPaintOwnerId = function(id: number): number
		local combatant = CharacterService:GetCombatant(id)
		return if combatant ~= nil then combatant.PaintOwnerId else 0
	end,
	SampleInk = function(part: BasePart, position: Vector3, normal: Vector3)
		return TurfGridService:GetOwnerOnSurface(part, position, normal)
	end,
	IsWeaponBusy = function(id: number): boolean
		return WeaponService:IsBusy(id)
	end,
}

local weaponPorts: BotWeapon.Ports = {
	GetLoadout = function(id: number)
		return WeaponService:GetLoadout(id)
	end,
	GetMuzzle = function(id: number, direction: Vector3): Vector3?
		return WeaponService:GetMuzzlePosition(id, direction)
	end,
	SubmitFire = function(id: number, request: any): (boolean, string?)
		return WeaponService:SubmitFire(id, request)
	end,
	SubmitAction = function(id: number, request: any): (boolean, string?)
		return WeaponService:SubmitAction(id, request)
	end,
	SubmitDodgeRoll = function(id: number, request: any): (boolean, string?)
		return WeaponService:SubmitDodgeRoll(id, request)
	end,
	GetFireSequence = function(id: number): number
		return WeaponService:GetFireSequence(id)
	end,
	SetAim = function(id: number, yaw: number, pitch: number)
		WeaponService:SetAim(id, yaw, pitch)
	end,
	GetInk = function(id: number): number
		return CharacterService:GetInk(id)
	end,
	-- Wave H (Chat 32): magazines and reloads (BotWeapon).
	GetAmmo = function(id: number): (number, number, number)
		local ammo, size = WeaponService:GetAmmo(id)
		return ammo, size, WeaponService:GetActiveSlot(id)
	end,
	IsReloading = function(id: number): boolean
		return WeaponService:IsReloading(id)
	end,
	SubmitReload = function(id: number, request: any): (boolean, string?)
		return WeaponService:SubmitReload(id, request)
	end,
	GetReloadSequence = function(id: number): number
		return WeaponService:GetSequence(id, "Reload")
	end,
}

local function newSelf(id: CombatantId): BotBrain.SelfView
	return {
		Id = id,
		TeamId = 0,
		OwnerId = 0,
		Feet = Vector3.zero,
		Velocity = Vector3.zero,
		Grounded = false,
		OnOwnInk = false,
		OnGrate = false,
		ClimbCapped = false,
		Ink = 1,
		InkAmount = INK_MAX,
		Health = 1,
		LastDamageAt = -math.huge,
		Alive = false,
		Active = false,
		Scripted = false,
		BodyYaw = 0,
		Archetype = "Shooter",
		Range = 50,
		PreferredRange = 35,
		DodgeDistance = nil,
		ProjectileSpeed = nil,
		WeaponBusy = false,
		Held = false,
		Rolling = false,
		Streaming = false,
		SpecialId = "",
		SpecialReady = false,
		SpecialRange = 0,
		ActiveSpecial = nil,
		SubWeaponId = "",
		BombRules = nil,
		CanSuperJump = false,
	}
end

local function newWorld(): BotBrain.WorldView
	return {
		Graph = nil,
		Ink = nil,
		LineOfSight = lineOfSight,
		RegionStats = regionStats,
		Enemies = {},
		Lookup = function(_id: number): Perception.Candidate?
			return nil
		end,
		Others = {},
		Teammates = {},
		TeammateGoals = {},
		OwnPad = nil,
		EnemyPad = nil,
		EnemyZone = 0,
		CanAffordOptional = function(): boolean
			return Scheduler.CanAffordOptional(scheduler)
		end,
		OwnerAt = ownerAt,
		Objectives = {},
		Tactic = nil,
	}
end

local function createAgent(id: CombatantId, difficulty: string, matchBot: boolean): Agent
	local profile = BotConfig.Difficulties[difficulty]
	local agent: Agent = {
		Id = id,
		Difficulty = difficulty,
		Brain = BotBrain.new(profile, id * 7919 + 17, os.clock()),
		Body = BotBody.new(id, bodyPorts),
		Weapon = BotWeapon.new(id, weaponPorts, id * 104729 + 3),
		Command = {
			Fire = false,
			Hold = false,
			Painting = false,
			Repress = false,
			Yaw = 0,
			Pitch = 0,
			AimPoint = Vector3.zero,
			TargetDistance = nil,
			Feet = Vector3.zero,
			Grounded = false,
			Dodge = nil,
		},
		Input = { Move = Vector3.zero, Jump = false, Squid = false, Fire = false, FaceYaw = nil, MoveSpeed = nil },
		MatchBot = matchBot,
		Self = newSelf(id),
		World = newWorld(),
		Distance = 0,
		SwimTime = 0,
		LastFeet = nil,
		Kills = 0,
		Deaths = 0,
		Phase = #order % math.max(1, BotConfig.Tick.BrainEvery),
		BrainDt = 0,
		Thought = false,
	}
	agents[id] = agent
	table.insert(order, id)
	return agent
end

local function releaseAgent(id: CombatantId)
	local agent = agents[id]
	if agent == nil then
		return
	end
	agents[id] = nil
	local index = table.find(order, id)
	if index ~= nil then
		table.remove(order, index)
	end
	BotBody.Detach(agent.Body)
	BotActions.Forget(actions, id)
	lastDamageAt[id] = nil
end

--------------------------------------------------------------------------------------------------
-- The tick
--------------------------------------------------------------------------------------------------

local function takeSnapshots(matchExists: boolean): ({ Snapshot }, { [CombatantId]: Snapshot })
	local list: { Snapshot } = {}
	local byId: { [CombatantId]: Snapshot } = {}
	for _, combatant in CharacterService:GetCombatants() do
		local root = CharacterService:GetRootPart(combatant.Id)
		if root == nil then
			continue
		end
		local info = CharacterState.GetInfo(CharacterService:GetState(combatant.Id))
		-- Who takes part: the match's participants; outside matches (free roam) only bots, so a
		-- developer walking around in Studio is never a target.
		local participates = if matchExists then MatchService:IsInMatch(combatant.Id) else combatant.Kind == "Bot"
		local snapshot: Snapshot = {
			Id = combatant.Id,
			TeamId = combatant.TeamId,
			OwnerId = combatant.PaintOwnerId,
			Kind = combatant.Kind,
			InMatch = participates,
			Available = info.ClientRequestable,
			Candidate = {
				Id = combatant.Id,
				Feet = root.Position - Vector3.new(0, FEET, 0),
				Velocity = root.AssemblyLinearVelocity,
				Squid = info.Form == "Squid",
				Submerged = info.Submerged,
				Alive = info.Alive,
				-- (Chat 45) spawn-protected: bots of a mode tactic do not engage it (shots would do nothing)
				Protected = CharacterService:HasModifier(combatant.Id, CharacterState.Modifier.SpawnProtected),
			},
		}
		table.insert(list, snapshot)
		byId[combatant.Id] = snapshot
	end
	return list, byId
end

local function refreshSelf(agent: Agent, combatant: Combatant, active: boolean)
	local me = agent.Self
	local body = agent.Body
	local id = agent.Id
	local info = CharacterState.GetInfo(CharacterService:GetState(id))
	me.TeamId = combatant.TeamId
	me.OwnerId = combatant.PaintOwnerId
	local feet = BotBody.GetFeet(body)
	if feet == nil then
		local root = CharacterService:GetRootPart(id)
		feet = if root ~= nil then root.Position - Vector3.new(0, FEET, 0) else me.Feet
	end
	me.Feet = feet :: Vector3
	me.Velocity = BotBody.GetVelocity(body)
	me.Grounded = BotBody.IsGrounded(body)
	me.OnOwnInk = BotBody.GroundRelation(body) == "Friendly"
	me.OnGrate = BotBody.IsOnGrate(body)
	me.ClimbCapped = BotBody.IsClimbCapped(body)
	local ink = CharacterService:GetInk(id)
	me.InkAmount = ink
	me.Ink = ink / INK_MAX
	local maxHealth = DamageService:GetMaxHealth(id)
	me.Health = if maxHealth > 0 then DamageService:GetHealth(id) / maxHealth else 0
	me.LastDamageAt = lastDamageAt[id] or -math.huge
	me.Alive = info.Alive and BotBody.IsAttached(body)
	me.Active = active
	me.Scripted = info.Alive and not info.ClientRequestable
	me.BodyYaw = BotBody.GetFacingYaw(body)
	local weapon = agent.Weapon
	local definition = BotWeapon.Definition(weapon)
	local profile = BotWeapon.Profile(weapon)
	if definition ~= nil and profile ~= nil then
		me.Archetype = definition.Archetype
		local range = definition.Range
		if definition.Archetype == "Charger" then
			range *= BotConfig.Fight.ChargerRangeScale
		elseif definition.Archetype == "Roller" then
			range = BotConfig.Fight.RollerRange
		end
		me.Range = range
		me.PreferredRange = profile.PreferredRange
		me.DodgeDistance = profile.DodgeWhenCloserThan
		me.ProjectileSpeed = if definition.Projectile ~= nil then definition.Projectile.Speed else nil
	end
	me.WeaponBusy = WeaponService:IsBusy(id)
	local output = weapon.Output
	me.Held = output.Held
	me.Rolling = output.Rolling
	me.Streaming = output.Streaming
	local loadout = WeaponService:GetLoadout(id)
	me.SpecialId = if loadout ~= nil then loadout.SpecialId else ""
	me.SubWeaponId = if loadout ~= nil then loadout.SubWeaponId else ""
	me.BombRules = if me.SubWeaponId ~= "" then BotActions.BombRules(me.SubWeaponId) else nil
	-- (audit 2026-11-14, round 6: server_match#46) BotConfig.QuirkFixes: no throw rules while the server's throw cooldown runs
	-- (BombService:GetGrenadeLockedUntil), so the brain neither plans nor solves a throw BombService would refuse
	if me.BombRules ~= nil and BotConfig.QuirkFixes == true and BotActions.BombLocked(actions, id) then
		me.BombRules = nil
	end
	me.SpecialRange = if me.SpecialId ~= "" then BotActions.SpecialRange(me.SpecialId) else 0
	me.SpecialReady = me.SpecialId ~= "" and BotActions.SpecialReady(actions, id)
	me.ActiveSpecial = BotActions.ActiveSpecial(actions, id)
	me.CanSuperJump = true
end

-- (Chat 37) A team's spawn pad top, read once per tick for every agent (TickContext.Pads).
local function cachedPad(pads: { [TeamId]: Vector3 | false }, teamId: TeamId): Vector3?
	local cached = pads[teamId]
	if cached == nil then
		local top = padTop(teamId)
		pads[teamId] = if top ~= nil then top else false
		return top
	end
	return if typeof(cached) == "Vector3" then cached else nil
end

-- (Chat 45) A bot whose brain is fighting (nil for players: unknown).
local function fighting(id: CombatantId): boolean?
	local other = agents[id]
	if other == nil then
		return nil
	end
	return other.Brain.Utility.Mode == "Fight"
end

local function refreshWorld(agent: Agent, context: TickContext)
	local world = agent.World
	local me = agent.Self
	local byId = context.ById
	world.Graph = nav.Graph
	world.Ink = nav.Ink
	local selfSnapshot = byId[agent.Id]
	local enemies: { Perception.Candidate } = {}
	local others: { Vector3 } = {}
	local mates: { BotBrain.Teammate } = {}
	for _, snapshot in context.Snapshots do
		local candidate = snapshot.Candidate
		if snapshot.Id == agent.Id then
			continue
		end
		if candidate.Alive then
			table.insert(others, candidate.Feet)
		end
		if selfSnapshot == nil then
			continue
		end
		if snapshot.InMatch and candidate.Alive and hostile(selfSnapshot, snapshot) then
			table.insert(enemies, candidate)
		elseif snapshot.InMatch and me.TeamId ~= 0 and snapshot.TeamId == me.TeamId then
			table.insert(mates, {
				Id = snapshot.Id,
				Feet = candidate.Feet,
				Alive = candidate.Alive == true,
				Available = snapshot.Available,
				-- (Chat 45) a bot teammate in a fight (regroup goals, super jump target)
				Fighting = fighting(snapshot.Id),
			})
		end
	end
	world.Enemies = enemies
	world.Others = others
	world.Teammates = mates
	world.Lookup = context.Lookup
	local goals: { Vector3 } = {}
	for otherId, other in agents do
		if otherId ~= agent.Id and other.Self.TeamId == me.TeamId then
			local goal = BotBrain.GetGoal(other.Brain)
			if goal ~= nil then
				table.insert(goals, goal)
			end
		end
	end
	world.TeammateGoals = goals
	world.OwnPad = cachedPad(context.Pads, me.TeamId)
	local enemyTeam = if context.TeamCount == 2 and me.TeamId ~= 0 then 3 - me.TeamId else 0
	world.EnemyPad = cachedPad(context.Pads, enemyTeam)
	world.EnemyZone = enemyTeam
	world.Tactic = context.Tactic
	world.QuirkFixes = BotConfig.QuirkFixes == true -- (audit 2026-11-14, round 6: server_match#46) the brain's Turf War fixes
end

--[[
	The brain's requests through the players' pipelines: the trigger (BotWeapon, Chat 12 BotUse), the
	sub weapon, the special (Tidal Slam steering) and the super jump (BotActions, Chats 11 / 13).
	Returns the trigger's output for the body step.
]]
local function applyActions(agent: Agent, intent: BotBrain.Intent, now: number, serverNow: number): BotWeapon.Output
	local id = agent.Id
	local body = agent.Body
	local me = agent.Self
	local weapon = agent.Weapon
	if not me.Alive or me.Scripted then
		-- Death, a respawn, a super jump or a special took the body: the server dropped the trigger.
		BotWeapon.Reset(weapon)
	end
	local command = agent.Command
	command.Fire = intent.Fire and me.Active
	command.Hold = intent.Hold and me.Active
	command.Painting = intent.Painting
	command.Repress = intent.Repress
	command.Yaw = intent.AimYaw
	command.Pitch = intent.AimPitch
	command.AimPoint = intent.AimPoint
	command.TargetDistance = intent.TargetDistance
	command.Feet = me.Feet
	command.Grounded = me.Grounded
	command.Dodge = intent.Dodge
	local canFire = me.Alive and me.Active and not me.Scripted and BotBody.CanFire(body, now)
	local output = BotWeapon.Step(weapon, now, serverNow, command, canFire)
	if me.Alive and me.Active then
		BotWeapon.PublishAim(weapon, now, intent.AimYaw, intent.AimPitch)
	end
	local bomb = intent.Bomb
	if bomb ~= nil and me.BombRules ~= nil and canFire then
		BotActions.ThrowBomb(actions, id, me.SubWeaponId, bomb, me.Velocity)
	end
	if intent.Special and me.SpecialReady then
		local aim = intent.AimPoint - AimModel.EyeOf(me.Feet)
		local direction = if aim.Magnitude > 1e-3 then aim.Unit else nil
		BotActions.UseSpecial(actions, id, me.SpecialId, BotActions.SpecialAim(me.SpecialId, direction, intent.SpecialTarget, me.Feet, me.Velocity))
	end
	local steer = intent.Steer
	if steer ~= nil and me.ActiveSpecial == "TidalSlam" then
		BotActions.Steer(actions, id, "TidalSlam", steer, now)
	end
	local jumpTo = intent.SuperJumpTo
	if jumpTo ~= nil and BotActions.SuperJumpTargets(actions, id)[jumpTo] then
		BotActions.SuperJump(actions, id, jumpTo)
	end
	return output
end

-- (Chat 37) The part of SelfView the trigger and the body read on a tick without a brain update.
local function refreshVitals(agent: Agent, active: boolean)
	local me = agent.Self
	local body = agent.Body
	local info = CharacterState.GetInfo(CharacterService:GetState(agent.Id))
	local feet = BotBody.GetFeet(body)
	if feet ~= nil then
		me.Feet = feet
	end
	me.Velocity = BotBody.GetVelocity(body)
	me.Grounded = BotBody.IsGrounded(body)
	me.Alive = info.Alive and BotBody.IsAttached(body)
	me.Active = active
	me.Scripted = info.Alive and not info.ClientRequestable
end

-- (Chat 37) A tick without a brain update keeps the last intent (move, aim, trigger, form) minus its
-- one-shot requests, which the previous tick already delivered.
local function holdIntent(intent: BotBrain.Intent)
	intent.Jump = false
	intent.Dodge = nil
	intent.Bomb = nil
	intent.Special = false
	intent.SpecialTarget = nil
	intent.SuperJumpTo = nil
	-- (Steer stays: the Tidal Slam steering is continuous, not a one-shot request)
end

local function tickAgent(agent: Agent, dt: number, now: number, serverNow: number, context: TickContext, think: boolean)
	local id = agent.Id
	agent.World.Objectives = context.Objectives
	local combatant = CharacterService:GetCombatant(id)
	if combatant == nil then
		return
	end
	-- Follow the current character (every respawn builds a new rig).
	local body = agent.Body
	local model = CharacterService:GetCharacter(id)
	if body.Model ~= model then
		local root = CharacterService:GetRootPart(id)
		if model ~= nil and root ~= nil then
			BotBody.Attach(body, model, root)
			agent.LastFeet = nil
			think = true -- a new life decides at once
		else
			BotBody.Detach(body)
		end
	end
	local active = if context.MatchExists then context.Live and MatchService:IsInMatch(id) else freeRoam
	if botsFrozen then
		active = false -- (admin dashboard 2026-10-14) frozen by an admin (SetFrozen)
	end
	-- (Chat 37) Brains run every Tick.BrainEvery ticks (staggered across bots) with the time since their last
	-- update; triggers and bodies run every tick.
	agent.BrainDt += dt
	local refreshStart = os.clock()
	local intent: BotBrain.Intent
	local brainStart: number
	if think or not agent.Thought then
		refreshSelf(agent, combatant, active)
		refreshWorld(agent, context)
		brainStart = os.clock()
		intent = BotBrain.Update(agent.Brain, agent.BrainDt, agent.Self, agent.World, now)
		agent.BrainDt = 0
		agent.Thought = true
	else
		refreshVitals(agent, active)
		brainStart = os.clock()
		intent = agent.Brain.Intent
		holdIntent(intent)
	end
	-- The trigger first (its move speed, planting and dodge roll shape this tick's movement).
	local requestStart = os.clock()
	local trigger = applyActions(agent, intent, now, serverNow)
	local bodyStart = os.clock()
	sectionTimes.Brain = math.max(sectionTimes.Brain, (requestStart - brainStart) * 1000)
	sectionTimes.Requests = math.max(sectionTimes.Requests, (bodyStart - requestStart) * 1000)
	sectionTotals.Refresh += (brainStart - refreshStart) * 1000
	sectionTotals.Brain += (requestStart - brainStart) * 1000
	sectionTotals.Requests += (bodyStart - requestStart) * 1000
	local roll = trigger.Roll
	if roll ~= nil then
		BotBody.StartRoll(body, roll, trigger.RollDistance, trigger.RollDuration)
	end
	local faceAim = intent.FaceAim or trigger.Held or BotWeapon.IsFacingAim(agent.Weapon, now)
	local input = agent.Input
	input.Move = if trigger.MoveLocked then Vector3.zero else intent.Move
	input.Jump = intent.Jump and not trigger.MoveLocked
	input.Squid = intent.Squid
	input.Fire = intent.Fire or intent.Hold or trigger.Held
	input.FaceYaw = if faceAim then intent.AimYaw else nil
	input.MoveSpeed = trigger.MoveSpeed
	BotBody.Step(body, dt, input, now, context.Locked or not active)
	local bodyMs = (os.clock() - bodyStart) * 1000
	sectionTimes.Body = math.max(sectionTimes.Body, bodyMs)
	sectionTotals.Body += bodyMs

	-- Stats for specs and diagnostics.
	local feet = BotBody.GetFeet(body)
	if feet ~= nil and agent.Self.Alive then
		local last = agent.LastFeet
		if last ~= nil then
			local step = (feet - last).Magnitude
			if step < 20 then
				agent.Distance += step
			end
		end
		agent.LastFeet = feet
		if CharacterService:GetState(id) == CharacterState.Id.SquidSwimming then
			agent.SwimTime += dt
		end
	end
end

--[[
	Capture the Flag: every team keeps at least one attacker among its living bots (each life rolls
	Objectives.AttackerShare, so a small team could otherwise defend with everyone for a whole life).
	The lowest id of a team without one attacks.
]]
local function balanceAttackers()
	local byTeam: { [number]: { Agent } } = {}
	for _, agent in agents do
		local me = agent.Self
		if me.TeamId ~= 0 and me.Alive then
			local list = byTeam[me.TeamId]
			if list == nil then
				list = {}
				byTeam[me.TeamId] = list
			end
			table.insert(list, agent)
		end
	end
	for _, list in byTeam do
		local attacking = false
		for _, agent in list do
			if agent.Brain.Attacker then
				attacking = true
				break
			end
		end
		if not attacking then
			local chosen = list[1]
			for _, agent in list do
				if agent.Id < chosen.Id then
					chosen = agent
				end
			end
			chosen.Brain.Attacker = true
		end
	end
end

-- (audit 2026-11-14, round 8b: the bot tick split) one bot's step of a tick (moved out of tick() unchanged): the agents loop,
-- and a split tick's second half one frame later
local function stepAgent(
	id: CombatantId,
	dt: number,
	now: number,
	serverNow: number,
	context: TickContext,
	brainEvery: number,
	index: number
)
	local agent = agents[id]
	if agent ~= nil then
		local agentStart = os.clock()
		local think = (index + agent.Phase) % brainEvery == 0
		local ok, problem = pcall(tickAgent :: any, agent, dt, now, serverNow, context, think)
		if not ok then
			log:Error("bot %d tick failed: %s", id, tostring(problem))
		end
		sectionTimes.Agent = math.max(sectionTimes.Agent, (os.clock() - agentStart) * 1000)
	end
end

-- (audit 2026-11-14, round 8b: the bot tick split) the end of a tick (moved out of tick(), unchanged but for its own
-- sectionStart; `n` = #order when the tick began): the shared path search, the nav ink step and EndTick. A tick that
-- is not split runs it at once.
local function finishTick(n: number)
	-- Shared path-search budget (Chat 37): bots standing without a path first, then bots replanning while
	-- they follow an old one; round-robin slices; Tick.PathExpansionsMin of them are guaranteed every tick.
	local sectionStart = os.clock()
	local waiting: { Agent } = {}
	local replanning: { Agent } = {}
	for k = 0, n - 1 do
		local agent = agents[order[(rotation + k - 1) % n + 1]]
		if agent ~= nil and Navigator.IsSearching(agent.Brain.Nav) then
			table.insert(if Navigator.HasPath(agent.Brain.Nav) then replanning else waiting, agent)
		end
	end
	sectionTotals.Searching += #waiting + #replanning
	sectionTotals.Waiting += #waiting
	local function serve(list: { Agent }): boolean
		local progressed = true
		while progressed do
			progressed = false
			for _, agent in list do
				local brainNav = agent.Brain.Nav
				if Navigator.IsSearching(brainNav) then
					local granted = Scheduler.TakeExpansions(scheduler, NAV.PathChunk)
					if granted <= 0 then
						return false
					end
					local used = Navigator.Advance(brainNav, granted)
					Scheduler.ReportExpansions(scheduler, used)
					Scheduler.ReturnExpansions(scheduler, granted - used)
					if not Navigator.IsSearching(brainNav) and not Navigator.HasPath(brainNav) then
						-- (Chat 37) diagnostics: the search ended without a path
						local counters = agent.Brain.Counters
						counters.SearchFails = (counters.SearchFails or 0) + 1
					end
					progressed = true
				end
			end
		end
		return true
	end
	if serve(waiting) then
		serve(replanning)
	end
	local pathsMs = (os.clock() - sectionStart) * 1000
	sectionTimes.Paths = math.max(sectionTimes.Paths, pathsMs)
	sectionTotals.Paths += pathsMs
	sectionStart = os.clock()
	local ink = nav.Ink
	if ink ~= nil and Scheduler.CanAffordOptional(scheduler) then
		NavInk.Update(ink, NAV.InkBindPerTick, NAV.InkNodesPerTick)
	end
	local inkMs = (os.clock() - sectionStart) * 1000
	sectionTimes.Ink = math.max(sectionTimes.Ink, inkMs)
	sectionTotals.Ink += inkMs
	Scheduler.EndTick(scheduler)
end

--[[
	(audit 2026-11-14, round 8b: the bot tick split) A split tick's second half, at the top of the next tick() call (before a new
	tick can start): the queued bots (one removed meanwhile is skipped) with the tick's dt, context and brain stagger,
	inside the same CPU budget as the first half (Scheduler.ResumeTick), on a fresh clock: their requests carry the
	server time they are sent at. Then the end of the tick.
]]
local function finishPendingHalf()
	local half = pendingHalf
	if half == nil then
		return
	end
	pendingHalf = nil
	Scheduler.ResumeTick(scheduler)
	local now = os.clock()
	local serverNow = Workspace:GetServerTimeNow()
	for _, id in half.Ids do
		stepAgent(id, half.Dt, now, serverNow, half.Context, half.BrainEvery, half.TickIndex)
	end
	local agentsMs = (os.clock() - now) * 1000
	sectionTimes.Agents = math.max(sectionTimes.Agents, half.AgentsMs + agentsMs)
	sectionTotals.Agents += agentsMs
	finishTick(half.Count)
end

local function tick(frameDt: number)
	-- (audit 2026-11-14, round 8b: the bot tick split) the last tick's second half first, before a new tick can start
	if pendingHalf ~= nil then
		finishPendingHalf()
	end
	local dt = Scheduler.Accumulate(scheduler, frameDt)
	if dt == nil or #order == 0 then
		return
	end
	Scheduler.BeginTick(scheduler)
	local now = os.clock()
	local serverNow = Workspace:GetServerTimeNow()
	local phase = matchPhase()
	local matchExists = MatchPhases.IsInMatch(phase)
	sectionTotals.Ticks += 1
	tickIndex += 1
	local snapshots, byId = takeSnapshots(matchExists)
	local configuration = TeamService:GetConfiguration()
	local context: TickContext = {
		Snapshots = snapshots,
		ById = byId,
		Lookup = function(id: number): Perception.Candidate?
			local snapshot = byId[id]
			return if snapshot ~= nil then snapshot.Candidate else nil
		end,
		Pads = {},
		MatchExists = matchExists,
		Live = MatchPhases.IsLive(phase),
		Locked = MatchPhases.ControlsLocked(phase),
		TeamCount = if configuration.TeamType == "Teams" then configuration.TeamCount else 0,
		Objectives = if matchExists then objectiveViews() else {},
		Tactic = if matchExists
			then Tactics.ForMode(ReplicatedStorage:GetAttribute(Keys.MatchAttributes.ModeId))
			else Tactics.Turf,
	}
	if #context.Objectives > 0 then
		balanceAttackers()
	end
	local n = #order
	rotation = rotation % n + 1
	local brainEvery = math.max(1, brainEveryOverride or BotConfig.Tick.BrainEvery)
	-- (audit 2026-11-14, round 8b: the bot tick split) SPLIT_TICK / SetTickOptions SplitFrames: the bots at odd loop positions
	-- wait for the top of the next frame (finishPendingHalf); off (today), or a single bot: all of them now
	local split = n >= 2 and (if splitOverride ~= nil then splitOverride else SPLIT_TICK)
	local deferred: { CombatantId }? = if split then {} else nil
	local sectionStart = os.clock()
	sectionTotals.Snapshots += (sectionStart - now) * 1000
	for k = 0, n - 1 do
		local id = order[(rotation + k - 1) % n + 1]
		if deferred ~= nil and k % 2 == 1 then
			table.insert(deferred, id)
		else
			stepAgent(id, dt, now, serverNow, context, brainEvery, tickIndex)
		end
	end
	local agentsMs = (os.clock() - sectionStart) * 1000
	if deferred ~= nil then
		-- (audit 2026-11-14, round 8b: the bot tick split) the rest at the top of the next frame; the tick's one CPU budget
		-- waits with it (PauseTick)
		sectionTotals.Agents += agentsMs
		pendingHalf = {
			Ids = deferred,
			Dt = dt,
			Context = context,
			BrainEvery = brainEvery,
			TickIndex = tickIndex,
			Count = n,
			AgentsMs = agentsMs,
		}
		Scheduler.PauseTick(scheduler)
		return
	end
	sectionTimes.Agents = math.max(sectionTimes.Agents, agentsMs)
	sectionTotals.Agents += agentsMs
	finishTick(n)
end

--------------------------------------------------------------------------------------------------
-- Match fill
--------------------------------------------------------------------------------------------------

-- Tests only (SetEnvironmentOverrides): { Weapons = { ids } } hands new bots these weapons in order;
-- e.g. { CountHumans = function() return 0 end } so a Studio
-- playtest can run an all-bot match while the developer's player stays out of it.
local environmentOverrides: { [string]: any } = {}

local function humanCount(): number
	local override = environmentOverrides.CountHumans
	if type(override) == "function" then
		return override()
	end
	local count = 0
	for _, combatant in CharacterService:GetCombatants() do
		if combatant.Kind == "Player" then
			count += 1
		end
	end
	return count
end

local function managedBotCount(): number
	return #order
end

local function capacityFor(settings: any): (number, boolean)
	local mode = ModeService:Get(settings.ModeId)
	if mode == nil then
		return 0, false
	end
	local mapMax: number? = nil
	local info = MapService:GetMapInfo(settings.MapId)
	if info ~= nil then
		mapMax = info.MaxPlayers
	end
	return FillPlan.Capacity(mode :: any, settings.TeamSize, mapMax), mode.TeamType == "Teams"
end

-- A weapon for a new bot: `wanted`, else a uniform pick from Fill.Weapons (tests: override `Weapons`).
local function pickWeapon(wanted: string?): string?
	if wanted ~= nil then
		return if WeaponService:IsImplemented(wanted) then wanted else nil
	end
	local list = environmentOverrides.Weapons
	local source: { string } = if type(list) == "table" then list else FILL.Weapons
	local pool: { string } = {}
	for _, weaponId in source do
		if WeaponService:IsImplemented(weaponId) then
			table.insert(pool, weaponId)
		end
	end
	if #pool == 0 then
		return nil
	end
	if type(list) == "table" then
		return pool[(botCounter - 1) % #pool + 1] -- tests: deterministic, in order
	end
	return pool[fillRandom:NextInteger(1, #pool)]
end

local function spawnManaged(teamId: TeamId?, difficulty: string, matchBot: boolean, weaponId: string?): CombatantId
	botCounter += 1
	-- (Chat 36) a realistic, server-unique username (BotIdentity; never a present player's name)
	local combatant = CharacterService:RegisterBot(BotIdentity.NextName())
	-- WeaponService equipped the default kit on registration; a bot carries its own pick.
	local weapon = pickWeapon(weaponId)
	if weapon ~= nil then
		WeaponService:Equip(combatant.Id, { WeaponId = weapon, SubWeaponId = "", SpecialId = "" })
	end
	createAgent(combatant.Id, difficulty, matchBot)
	if teamId ~= nil and teamId ~= 0 then
		local configuration = TeamService:GetConfiguration()
		if configuration.TeamType == "Teams" and teamId <= configuration.TeamCount then
			TeamService:SetTeam(combatant.Id, teamId)
		end
	end
	BotService.BotAdded:Fire(combatant.Id)
	return combatant.Id
end

local function removeManaged(id: CombatantId)
	if agents[id] == nil then
		return
	end
	releaseAgent(id)
	CharacterService:UnregisterBot(id)
	BotService.BotRemoved:Fire(id)
end

local function onMatchStarted(matchId: string, settings: any)
	if type(settings) ~= "table" or settings.BotFill ~= true then
		currentFill = nil
		return
	end
	local difficulty = FillPlan.ResolveDifficulty(settings.BotDifficulty)
	local capacity, teamMode = capacityFor(settings)
	currentFill = { BotFill = true, Difficulty = difficulty, Team = teamMode, MatchId = tostring(matchId) }
	local needed = FillPlan.BotsNeeded(capacity, humanCount(), managedBotCount())
	for _ = 1, needed do
		spawnManaged(nil, difficulty, true)
	end
	if needed > 0 then
		log:Info("filled the match with %d %s bots (capacity %d)", needed, difficulty, capacity)
	end
end

local function removeMatchBots()
	local list: { CombatantId } = {}
	for id, agent in agents do
		if agent.MatchBot then
			table.insert(list, id)
		end
	end
	for _, id in list do
		removeManaged(id)
	end
end

-- Match bots leave when the match resets (after the results screen).
local function onPhaseChanged(phase: string, _old: string)
	if phase == "Resetting" or phase == "Lobby" or phase == "Waiting" then
		currentFill = nil
		removeMatchBots()
	end
end

-- A bot takes the slot of a human who left the bot-filled match `fill`, after Fill.BackfillDelay.
local function scheduleBackfill(fill: typeof(currentFill), teamId: TeamId?)
	task.delay(FILL.BackfillDelay, function()
		if fill == nil or currentFill ~= fill or not MatchPhases.IsLive(matchPhase()) then
			return
		end
		-- (audit 2026-11-12, server_match#11) a human may have taken the slot during the delay: re-count the match (the
		-- count and capacity onCombatantAdded uses) and add no bot when it is full again
		local settings = MatchService:GetMatchSettings()
		if settings ~= nil then
			local capacity = capacityFor(settings)
			local participants = 0
			for _, other in CharacterService:GetCombatants() do
				if MatchService:IsInMatch(other.Id) then
					participants += 1
				end
			end
			if participants >= capacity then
				log:Info("backfill skipped: the match is full again (%d of %d)", participants, capacity)
				return
			end
		end
		spawnManaged(teamId, fill.Difficulty, true)
	end)
end

-- A human left a bot-filled match: backfill the slot.
local function onCombatantRemoving(combatant: Combatant)
	local id = combatant.Id
	if agents[id] ~= nil then
		releaseAgent(id) -- unregistered elsewhere (a spec, a shutdown): forget it
		BotService.BotRemoved:Fire(id)
		return
	end
	lastDamageAt[id] = nil
	local fill = currentFill
	if combatant.Kind ~= "Player" or fill == nil or not MatchService:IsInMatch(id) then
		return
	end
	scheduleBackfill(fill, combatant.TeamId)
end

--[[
	(Chat 28) QUIT MATCH (MatchService.ParticipantLeft, Reason "Quit"): the quitter stays in the server
	(benched), so no CombatantRemoving comes; its slot is backfilled like a disconnect's. Disconnects
	keep going through onCombatantRemoving (their ParticipantLeft is ignored here: no double bot).
]]
local function onParticipantLeft(info: any)
	local fill = currentFill
	if fill == nil or type(info) ~= "table" or info.Reason ~= "Quit" or info.MatchId ~= fill.MatchId then
		return
	end
	local combatant = if type(info.CombatantId) == "number" then CharacterService:GetCombatant(info.CombatantId) else nil
	scheduleBackfill(fill, if combatant ~= nil then combatant.TeamId else nil)
end

-- A human joined a full bot-filled match: a bot makes room (before MatchService admits the human).
local function onCombatantAdded(combatant: Combatant)
	local fill = currentFill
	if combatant.Kind ~= "Player" or fill == nil or not MatchPhases.IsInMatch(matchPhase()) then
		return
	end
	local settings = MatchService:GetMatchSettings()
	if settings == nil then
		return
	end
	local capacity = capacityFor(settings)
	local participants = 0
	for _, other in CharacterService:GetCombatants() do
		if other.Id ~= combatant.Id and MatchService:IsInMatch(other.Id) then
			participants += 1
		end
	end
	if participants < capacity then
		return
	end
	-- Remove a match bot from the largest team (keeps the teams even). (real players first 2026-11-06) Ties: the team
	-- that is behind, so the joining human fills the losing side (FillPlan.SeatToFree).
	local counts: { [number]: number } = {}
	for _, other in CharacterService:GetCombatants() do
		if MatchService:IsInMatch(other.Id) then
			counts[other.TeamId] = (counts[other.TeamId] or 0) + 1
		end
	end
	local seats: { FillPlan.SeatBot } = {}
	for id, agent in agents do
		local bot = CharacterService:GetCombatant(id)
		if agent.MatchBot and bot ~= nil and MatchService:IsInMatch(id) then
			table.insert(seats, { Id = id, TeamId = bot.TeamId })
		end
	end
	local scores: { [number]: number } = {}
	for teamId in counts do
		local ok, score = pcall(MatchService.GetTeamScore, MatchService, teamId)
		scores[teamId] = if ok and type(score) == "number" then score else 0
	end
	-- (PartyUI r2 2026-11-08, D10) a joiner with an assigned team (a party dropping in together): a bot of THAT team
	-- gives up its seat, so the party has room where it lands
	if (QueueConfig :: any).Matchmaking.PartyDropInTogether == true then
		local assignments = settings.TeamAssignments
		local player: any = combatant.Player
		local assigned = if assignments ~= nil and player ~= nil then assignments[player.UserId] else nil
		if assigned ~= nil then
			local onTeam: { FillPlan.SeatBot } = {}
			for _, seat in seats do
				if seat.TeamId == assigned then
					table.insert(onTeam, seat)
				end
			end
			if #onTeam > 0 then
				seats = onTeam
			end
		end
	end
	local victim: CombatantId? = FillPlan.SeatToFree(seats, counts, scores)
	if victim ~= nil then
		removeManaged(victim)
	end
end

--------------------------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------------------------

function BotService:Init()
	table.insert(
		connections,
		DamageService.Damaged:Connect(function(request: any, result: any)
			if type(request) == "table" and type(result) == "table" and (result.Applied or 0) > 0 and agents[request.VictimId] ~= nil then
				lastDamageAt[request.VictimId] = os.clock()
			end
		end)
	)
	table.insert(
		connections,
		DamageService.Eliminated:Connect(function(event: any)
			if type(event) ~= "table" then
				return
			end
			local victim = agents[event.VictimId]
			if victim ~= nil then
				victim.Deaths += 1
			end
			local killer = if type(event.KillerId) == "number" then agents[event.KillerId] else nil
			if killer ~= nil then
				killer.Kills += 1
			end
		end)
	)
	table.insert(connections, MapService.MapLoaded:Connect(function(mapId: string, map: Model)
		setMap(mapId, map)
	end))
	table.insert(connections, MapService.MapUnloading:Connect(function(_mapId: string, _map: Model)
		setMap(nil, nil)
	end))
	table.insert(connections, MatchService.MatchStarted:Connect(onMatchStarted))
	table.insert(connections, MatchService.PhaseChanged:Connect(onPhaseChanged))
	table.insert(connections, MatchService.ParticipantLeft:Connect(onParticipantLeft))
	table.insert(connections, CharacterService.CombatantRemoving:Connect(onCombatantRemoving))
	table.insert(connections, CharacterService.CombatantAdded:Connect(onCombatantAdded))
end

function BotService:Start()
	started = true
	local active = MapService:GetActiveMap()
	if active ~= nil and nav.Map == nil then
		setMap(MapService:GetActiveMapId(), active)
	end
	table.insert(connections, RunService.PreSimulation:Connect(PerfProbe.Wrap("BotService", tick)))
	-- (Chat 37) the rotation's maps get their nav graphs in the background (live servers and playtests only)
	if RunService:IsRunning() then
		task.delay(BotConfig.Nav.PrebuildDelay, prebuildGraphs)
	end
end

function BotService:Stop()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	pendingHalf = nil -- (audit 2026-11-14, round 8b: the bot tick split) Stop: a split tick's second half is dropped
	for _, id in table.clone(order) do
		releaseAgent(id)
	end
end

--------------------------------------------------------------------------------------------------
-- Public API (CONTRACTS §6)
--------------------------------------------------------------------------------------------------

--[[
	Registers a bot on `teamId` (a hint: matches rebalance teams; 0 = let TeamService decide) with a
	difficulty ("Chill" | "Fresh" | "Fierce"; INKWAVE easy/normal/hard accepted). RespawnService
	spawns it. Additive: `weaponId` (optional) equips that weapon's kit, else a pick from
	BotConfig.Fill.Weapons. Returns its CombatantId.
]]
function BotService:SpawnBot(teamId: TeamId, difficulty: string, weaponId: string?): CombatantId
	if type(teamId) ~= "number" or teamId % 1 ~= 0 or teamId < 0 then
		error("BotService:SpawnBot: teamId must be an integer >= 0", 2)
	end
	if difficulty ~= nil and type(difficulty) ~= "string" then
		error("BotService:SpawnBot: difficulty must be a string", 2)
	end
	if weaponId ~= nil and type(weaponId) ~= "string" then
		error("BotService:SpawnBot: weaponId must be a string or nil", 2)
	end
	return spawnManaged(teamId, FillPlan.ResolveDifficulty(difficulty), false, weaponId)
end

function BotService:RemoveBot(combatantId: CombatantId)
	if type(combatantId) ~= "number" then
		error("BotService:RemoveBot: combatantId must be a number", 2)
	end
	removeManaged(combatantId)
end

--[[
	Brings every team of the current TeamService configuration to `perTeam` combatants (humans count)
	by adding bots, and removes extra bots beyond it. Free-for-all: `perTeam` is the total.
]]
function BotService:FillTeams(perTeam: number, difficulty: string)
	if type(perTeam) ~= "number" or perTeam % 1 ~= 0 or perTeam < 0 then
		error("BotService:FillTeams: perTeam must be an integer >= 0", 2)
	end
	local resolved = FillPlan.ResolveDifficulty(difficulty)
	local configuration = TeamService:GetConfiguration()
	if configuration.TeamType ~= "Teams" then
		local total = #CharacterService:GetCombatants()
		for _ = 1, math.max(0, perTeam - total) do
			spawnManaged(0, resolved, false)
		end
		return
	end
	for teamId = 1, configuration.TeamCount do
		local members = TeamService:GetTeamMembers(teamId)
		local bots: { CombatantId } = {}
		for _, member in members do
			if agents[member.Id] ~= nil then
				table.insert(bots, member.Id)
			end
		end
		local delta = FillPlan.TeamDelta(perTeam, #members, #bots)
		if delta > 0 then
			for _ = 1, delta do
				spawnManaged(teamId, resolved, false)
			end
		elseif delta < 0 then
			table.sort(bots, function(a, b)
				return a > b
			end)
			for index = 1, -delta do
				removeManaged(bots[index])
			end
		end
	end
end

function BotService:RemoveAllBots()
	for _, id in table.clone(order) do
		removeManaged(id)
	end
end

--------------------------------------------------------------------------------------------------
-- Additive API (dev tools, specs, matchmaking)
--------------------------------------------------------------------------------------------------

-- Every bot this service drives (ordered by creation).
function BotService:GetBots(): { CombatantId }
	return table.clone(order)
end

function BotService:IsBot(combatantId: CombatantId): boolean
	return agents[combatantId] ~= nil
end

function BotService:GetDifficulty(combatantId: CombatantId): string?
	local agent = agents[combatantId]
	return if agent ~= nil then agent.Difficulty else nil
end

function BotService:SetDifficulty(combatantId: CombatantId, difficulty: string)
	local agent = agents[combatantId]
	if agent == nil then
		return
	end
	local resolved = FillPlan.ResolveDifficulty(difficulty)
	agent.Difficulty = resolved
	agent.Brain.Profile = BotConfig.Difficulties[resolved]
end

-- Dev/tests: bots also act outside matches (never during one).
function BotService:SetFreeRoam(enabled: boolean)
	freeRoam = enabled == true
end

--[[
	(+, admin dashboard 2026-10-14, match helper) Freezes (true) or frees (false) every bot this service drives: a frozen
	bot stands still and does not fire, throw, use its special or super jump (it ticks as not active, the way a locked
	phase holds it; a special already running finishes). Kept until switched off, across rounds. ReplicatedStorage
	attribute BotsFrozen.
]]
function BotService:SetFrozen(on: boolean)
	if type(on) ~= "boolean" then
		error("BotService:SetFrozen: on must be a boolean", 2)
	end
	if botsFrozen ~= on then
		log:Info("bots %s (admin)", if on then "frozen" else "free")
	end
	botsFrozen = on
	ReplicatedStorage:SetAttribute((Keys.MatchAttributes :: any).BotsFrozen or "BotsFrozen", on)
end

function BotService:IsFrozen(): boolean
	return botsFrozen
end

function BotService:IsNavReady(): boolean
	return nav.Graph ~= nil
end

function BotService:GetNavGraph(): NavGrid.Graph?
	return nav.Graph
end

-- Per-bot state for specs and debugging.
function BotService:GetBotInfo(combatantId: CombatantId): { [string]: any }?
	local agent = agents[combatantId]
	if agent == nil then
		return nil
	end
	local brain = agent.Brain
	local weapon = agent.Weapon
	local body = agent.Body
	local definition = BotWeapon.Definition(weapon)
	return {
		Difficulty = agent.Difficulty,
		MatchBot = agent.MatchBot,
		Mode = brain.Utility.Mode,
		TargetId = brain.Perception.TargetId,
		HasPath = Navigator.HasPath(brain.Nav),
		Goal = brain.GoalPosition,
		Distance = agent.Distance,
		SwimTime = agent.SwimTime,
		WeaponId = if definition ~= nil then definition.Id else nil,
		Shots = weapon.Stats.Shots,
		ShotRejects = table.clone(weapon.Stats.Reasons),
		Presses = weapon.Stats.Presses,
		Rolls = weapon.Stats.Rolls,
		Flicks = weapon.Stats.Flicks,
		Charged = weapon.Stats.Charged,
		StateRequests = body.Stats.Requests,
		StateRejects = table.clone(body.Stats.Reasons),
		StatesVisited = table.clone(body.Stats.Visited),
		Kills = agent.Kills,
		Deaths = agent.Deaths,
		Counters = table.clone(brain.Counters),
		StuckSpots = (function(): { string }
			local spots: { string } = {}
			for _, spot in brain.StuckSpots do
				local feet = spot.Feet
				table.insert(spots, string.format("%s%s@(%.0f,%.0f,%.0f)", spot.Mode, if spot.Squid then "/squid" else "", feet.X, feet.Y, feet.Z))
			end
			return spots
		end)(),
		MotorState = CharacterState.GetName(BotBody.GetMotorState(body)),
		Feet = BotBody.GetFeet(body),
		-- (Chat 37) why a bot stands still: its path search, the tick's view of it, the last intent
		Searching = Navigator.IsSearching(brain.Nav),
		PathIndex = brain.Nav.Index,
		PathLength = if brain.Nav.Path ~= nil then #(brain.Nav.Path :: { number }) else 0,
		NoProgress = brain.Nav.NoProgress,
		Alive = agent.Self.Alive,
		Active = agent.Self.Active,
		Scripted = agent.Self.Scripted,
		IntentMove = brain.Intent.Move.Magnitude,
		IntentFire = brain.Intent.Fire,
		Held = agent.Self.Held,
		WeaponBusy = agent.Self.WeaponBusy,
		-- (Chat 45) the mode tactic: its name, a hunt in progress, inside the enemy spawn zone since / leaving it until
		Tactic = agent.World.Tactic,
		Hunting = brain.Hunting,
		ZoneSince = brain.Zone.Since,
		LeaveUntil = brain.Zone.LeaveUntil,
		Climb = if brain.Nav.Climb ~= nil
			then {
				TopY = (brain.Nav.Climb :: any).TopY,
				Lowest = brain.ClimbLowest,
				FromWall = brain.ClimbFromWall,
				Capped = body.Driver ~= nil and (body.Driver :: any).Motor.ClimbCapped,
			}
			else nil,
	}
end

function BotService:GetStats(): { [string]: any }
	local graph = nav.Graph
	local averages: { [string]: number } = {}
	local ticks = math.max(1, sectionTotals.Ticks)
	for key, total in sectionTotals :: { [string]: number } do
		if key ~= "Ticks" then
			averages[key] = total / ticks
		end
	end
	averages.BodyDriver = BotBody.Timing.DriverMs / ticks
	averages.BodyStates = BotBody.Timing.MirrorMs / ticks
	return {
		Bots = #order,
		Tick = Scheduler.GetStats(scheduler),
		WorstSectionMs = table.clone(sectionTimes),
		SectionAvgMs = averages, -- (Chat 37) per tick; Searching = bots waiting for a path per tick
		SectionTicks = sectionTotals.Ticks,
		Nav = if graph ~= nil then table.clone(graph.Stats) else nil,
		NavError = nav.Error,
		MapId = nav.MapId,
		Actions = {
			Bombs = actions.Stats.Bombs,
			Specials = actions.Stats.Specials,
			Steers = actions.Stats.Steers,
			SuperJumps = actions.Stats.SuperJumps,
			Rejected = table.clone(actions.Stats.Rejected),
		},
	}
end

function BotService:ResetStats()
	Scheduler.ResetStats(scheduler)
	BotActions.ResetStats(actions)
	sectionTimes = { Agents = 0, Agent = 0, Brain = 0, Requests = 0, Body = 0, Paths = 0, Ink = 0 }
	sectionTotals = newSectionTotals()
	BotBody.Timing.DriverMs = 0
	BotBody.Timing.MirrorMs = 0
	for _, agent in agents do
		agent.Distance = 0
		agent.SwimTime = 0
		agent.Kills = 0
		agent.Deaths = 0
		table.clear(agent.Brain.Counters)
		table.clear(agent.Brain.StuckSpots)
		agent.Weapon.Stats = { Shots = 0, Rejected = 0, Reasons = {}, Presses = 0, Rolls = 0, Flicks = 0, Charged = 0, Reloads = 0 }
		agent.Body.Stats = { Requests = 0, Accepted = 0, Rejected = 0, Reasons = {}, Visited = {} }
	end
end

-- Additive (tests): whether Start has run in this VM.
function BotService:IsStarted(): boolean
	return started
end

-- Dev/tests only: the bot's next paint goal is `position` (climbing allowed), kept `hold` seconds.
function BotService:_SetGoal(combatantId: CombatantId, position: Vector3, hold: number?)
	assert(RunService:IsStudio(), "BotService:_SetGoal is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
	local agent = agents[combatantId]
	if agent == nil or typeof(position) ~= "Vector3" then
		return
	end
	BotBrain.ForceGoal(agent.Brain, position, hold or 20)
end

-- (Chat 37) Dev / A-B measurements only: { BrainEvery = n? } (nil = BotConfig.Tick.BrainEvery).
-- (audit 2026-11-14, round 8b: the bot tick split) SplitFrames (nil = SPLIT_TICK): the bot tick split, for an A/B in a
-- playtest. Every call replaces both options (nil = the defaults).
function BotService:SetTickOptions(options: { BrainEvery: number?, SplitFrames: boolean? }?)
	local every = if options ~= nil then options.BrainEvery else nil
	brainEveryOverride = if type(every) == "number" and every >= 1 then math.floor(every) else nil
	local split = if options ~= nil then options.SplitFrames else nil
	splitOverride = if type(split) == "boolean" then split else nil
end

-- Tests only: { CountHumans = () -> number } replaces the human count used by the match fill; nil resets.
function BotService:SetEnvironmentOverrides(overrides: { [string]: any }?)
	if overrides ~= nil and type(overrides) ~= "table" then
		error("BotService:SetEnvironmentOverrides: overrides must be a table or nil", 2)
	end
	environmentOverrides = overrides or {}
end

return BotService
