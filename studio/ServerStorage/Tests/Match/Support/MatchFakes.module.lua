--!strict
--[[
	MatchFakes — test doubles for the Match specs (not a spec itself).

	* environment(): a fake MatchEnvironment with a controllable clock, recorded calls, attributes
	  and messages, fake maps, turf points/coverage, loadouts (plus saved "Preferred" loadouts and
	  failing weapons, Chat 09B) and a real TeamManager (no replication root) that writes
	  TeamId/PaintOwnerId onto the fake combatants like CharacterService:SetTeam.
	* combatant(): a Combatant table with a real (unparented) record Folder.
	* validMode(): a valid no-op ModeDefinition with overrides (NIL removes a field).
	* harness(): a booted MatchMachine on a fake environment with DummyMode registered.
	Owner: Chat 09.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local Services = ServerScriptService.Server.Services
local MatchMachine = require(Services.MatchService.MatchMachine)
local ModeRegistry = require(Services.ModeService.ModeRegistry)
local TeamManager = require(Services.TeamService.TeamManager)
local DummyMode = require(ServerScriptService.Server.Modes.DummyMode)

type Combatant = Core.Combatant

local MatchFakes = {}

-- Sentinel for validMode overrides: removes the field.
MatchFakes.NIL = table.freeze({})

function MatchFakes.combatant(id: number, kind: ("Player" | "Bot")?, userId: number?): Combatant
	local record = Instance.new("Folder")
	record.Name = tostring(id)
	local actualKind: Core.CombatantKind = kind or "Player"
	local player: any = nil
	if actualKind == "Player" then
		player = { UserId = userId or (1000 + id), Name = "Player" .. id }
	end
	return {
		Id = id,
		Kind = actualKind,
		Player = player,
		Name = "C" .. id,
		DisplayName = "Combatant " .. id,
		TeamId = 0,
		PaintOwnerId = 0,
		Character = nil,
		Record = record,
	}
end

-- A logger that records "LEVEL message" lines instead of printing (Debug is dropped).
function MatchFakes.logger(): (Log.Logger, { string })
	local lines: { string } = {}
	local function add(level: string, format: string, ...: any)
		local ok, text = pcall(string.format, format, ...)
		table.insert(lines, level .. " " .. (if ok then text else format))
	end
	local logger = {
		Tag = "MatchSpec",
		IsEnabled = function(_self: any, _level: any): boolean
			return true
		end,
		Debug = function(_self: any, _format: string, ...: any) end,
		Info = function(_self: any, format: string, ...: any)
			add("INFO", format, ...)
		end,
		Warn = function(_self: any, format: string, ...: any)
			add("WARN", format, ...)
		end,
		Error = function(_self: any, format: string, ...: any)
			add("ERROR", format, ...)
		end,
	}
	return (logger :: any) :: Log.Logger, lines
end

-- A valid ModeDefinition whose callbacks do nothing; `overrides` replace fields (NIL removes).
function MatchFakes.validMode(overrides: { [string]: any }?): any
	local definition: { [string]: any } = {
		Id = "TestMode",
		DisplayName = "Test Mode",
		Description = "A mode used by the Match specs.",
		TeamType = "Teams",
		TeamCount = 2,
		MinPlayers = 1,
		MaxPlayers = 8,
		Duration = 60,
		ScoreLimit = nil,
		FinalPhaseDuration = 10,
		AllowOvertime = false,
		HideScoreDuringMatch = false,
		UsesTurf = false,
		UsesObjectives = false,
		RespawnRules = { Enabled = true, Delay = 2, SpawnProtection = 1, SuperJumpOnRespawn = false },
		SpawnRules = { Strategy = "TeamBase", DropHeight = 0 },
		WeaponRules = { Mode = "Loadout", AllowSubWeapons = true, AllowSpecials = true },
		CreateState = function(_ctx: any): any
			return {}
		end,
		OnMatchStarted = function(_ctx: any) end,
		OnPlayerJoined = function(_ctx: any, _combatant: any) end,
		OnPlayerLeft = function(_ctx: any, _combatant: any) end,
		OnPlayerKilled = function(_ctx: any, _event: any) end,
		OnPlayerRespawned = function(_ctx: any, _combatant: any) end,
		OnObjectiveEvent = function(_ctx: any, _event: any) end,
		Update = function(_ctx: any, _dt: number) end,
		CheckEndCondition = function(_ctx: any): string?
			return nil
		end,
		ShouldEnterOvertime = function(_ctx: any): boolean
			return false
		end,
		DetermineWinner = function(_ctx: any): any
			return { Kind = "Draw", Reason = "Test" }
		end,
		BuildResults = function(ctx: any, winner: any): any
			return {
				MatchId = ctx.MatchId,
				ModeId = ctx.ModeId,
				MapId = ctx.MapId,
				DurationPlayed = ctx:GetElapsed(),
				Winner = winner,
				Teams = {},
				Combatants = {},
			}
		end,
	}
	if overrides ~= nil then
		for key, value in overrides do
			if value == MatchFakes.NIL then
				definition[key] = nil
			else
				definition[key] = value
			end
		end
	end
	return definition
end

export type FakeEnvironment = {
	Env: MatchMachine.MatchEnvironment,
	Time: number,
	Calls: { { Name: string, Args: { any } } },
	Attributes: { [string]: any },
	Messages: { { Name: string, Payload: any, Player: any } },
	Combatants: { [number]: Combatant },
	Maps: { [string]: { string } },
	ActiveMapId: string?,
	ActiveMap: Model?,
	TurfPoints: { [number]: number },
	CoverageValue: any, -- what GetTurfCoverage returns
	Loadouts: { [number]: any },
	Preferred: { [number]: any }, -- players' saved loadouts (GetPreferredLoadout, Chat 09B)
	EquipFails: { [string]: boolean }, -- weapon ids whose Equip fails (Chat 09B)
	RespawnEnabled: boolean?,
	ObjectiveFilter: ((number) -> boolean)?, -- the roster query passed to SetupObjectives (Chat 09B)
	Teams: TeamManager.TeamManager,
	Signals: {
		CombatantAdded: Core.Signal<Combatant>,
		CombatantRemoving: Core.Signal<Combatant>,
		Eliminated: Core.Signal<any>,
		Respawned: Core.Signal<Combatant>,
		ObjectiveEvent: Core.Signal<any>,
	},
	-- helpers
	AddCombatant: (self: FakeEnvironment, combatant: Combatant, announce: boolean?) -> (),
	RemoveCombatant: (self: FakeEnvironment, id: number) -> (),
	Eliminate: (self: FakeEnvironment, victimId: number, killerId: number?, assists: { number }?) -> (),
	CallNames: (self: FakeEnvironment) -> { string },
	CountCalls: (self: FakeEnvironment, name: string) -> number,
	CallsNamed: (self: FakeEnvironment, name: string) -> { { any } },
	MessagesNamed: (self: FakeEnvironment, name: string) -> { any },
	Callouts: (self: FakeEnvironment) -> { string },
	ClearLogs: (self: FakeEnvironment) -> (),
}

function MatchFakes.environment(maps: { [string]: { string } }?): FakeEnvironment
	local fake: any = {
		Time = 1000,
		Calls = {},
		Attributes = {},
		Messages = {},
		Combatants = {},
		Maps = maps or { TestMap = { "*" }, LobbyMap = { "*" }, TurfOnlyMap = { "TurfWar" } },
		ActiveMapId = nil,
		ActiveMap = nil,
		TurfPoints = {},
		CoverageValue = { TotalScoreableCells = 100, ByOwner = { [0] = 100 } },
		Loadouts = {},
		Preferred = {},
		EquipFails = {},
		RespawnEnabled = nil,
		Signals = {
			CombatantAdded = Signal.new(),
			CombatantRemoving = Signal.new(),
			Eliminated = Signal.new(),
			Respawned = Signal.new(),
			ObjectiveEvent = Signal.new(),
		},
	}
	fake.Teams = TeamManager.new({
		Root = nil,
		OnAssignmentChanged = function(combatant: Combatant, teamId: number, ownerId: number)
			-- What CharacterService:SetTeam does to the Combatant table.
			combatant.TeamId = teamId
			combatant.PaintOwnerId = ownerId
		end,
	})

	local function record(name: string, ...: any)
		table.insert(fake.Calls, { Name = name, Args = table.pack(...) })
	end

	local env: MatchMachine.MatchEnvironment = {
		Now = function(): number
			return fake.Time
		end,
		NewMatchId = function(): string
			return "match-" .. tostring(#fake.Calls + 1) .. "-" .. tostring(fake.Time)
		end,
		GetCombatants = function(): { Combatant }
			local list = {}
			for _, combatant in fake.Combatants do
				table.insert(list, combatant)
			end
			table.sort(list, function(a, b)
				return a.Id < b.Id
			end)
			return list
		end,
		CombatantAdded = fake.Signals.CombatantAdded,
		CombatantRemoving = fake.Signals.CombatantRemoving,
		Eliminated = fake.Signals.Eliminated,
		Respawned = fake.Signals.Respawned,
		ObjectiveEvent = fake.Signals.ObjectiveEvent,

		HasMap = function(mapId: string): boolean
			return fake.Maps[mapId] ~= nil
		end,
		MapSupportsMode = function(mapId: string, modeId: string): boolean
			local modes = fake.Maps[mapId]
			if modes == nil then
				return false
			end
			return table.find(modes, "*") ~= nil or table.find(modes, modeId) ~= nil
		end,
		LoadMap = function(mapId: string): Model?
			record("LoadMap", mapId)
			if fake.Maps[mapId] == nil then
				error("unknown map " .. mapId)
			end
			if fake.ActiveMap ~= nil then
				fake.ActiveMap:Destroy()
			end
			local model = Instance.new("Model")
			model.Name = "ActiveMap"
			model:SetAttribute("FakeMapId", mapId)
			fake.ActiveMap = model
			fake.ActiveMapId = mapId
			return model
		end,
		UnloadMap = function()
			record("UnloadMap")
			if fake.ActiveMap ~= nil then
				fake.ActiveMap:Destroy()
			end
			fake.ActiveMap = nil
			fake.ActiveMapId = nil
		end,
		GetActiveMapId = function(): string?
			return fake.ActiveMapId
		end,
		PrepareMap = function(map: Model)
			record("PrepareMap", map:GetAttribute("FakeMapId"))
		end,
		ResetPaint = function()
			record("ResetPaint")
		end,
		GetTurfCoverage = function(): any
			record("GetTurfCoverage")
			return fake.CoverageValue
		end,
		ResetTurfPoints = function()
			record("ResetTurfPoints")
			table.clear(fake.TurfPoints)
		end,
		GetTurfPoints = function(id: number): number
			return fake.TurfPoints[id] or 0
		end,
		SetupObjectives = function(_map: Model, modeId: string, isParticipant: any)
			record("SetupObjectives", modeId)
			fake.ObjectiveFilter = isParticipant
		end,
		ClearObjectives = function()
			record("ClearObjectives")
		end,

		ConfigureTeams = function(teamType: any, teamCount: number, paletteId: string?)
			record("ConfigureTeams", teamType, teamCount, paletteId)
			fake.Teams:Configure(teamType, teamCount, paletteId)
		end,
		AssignTeams = function(combatants: { Combatant }, assignments: any, roster: { Combatant }?)
			record("AssignTeams", #combatants, assignments)
			fake.Teams:AssignTeams(combatants, assignments, roster)
		end,
		SetTeam = function(id: number, teamId: number)
			record("SetTeam", id, teamId)
			fake.Teams:SetTeam(id, teamId)
		end,
		ResetTeams = function()
			record("ResetTeams")
			fake.Teams:Configure("Teams", 2, nil)
		end,
		SetFriendlyFire = function(enabled: boolean)
			record("SetFriendlyFire", enabled)
			fake.Teams:SetFriendlyFire(enabled)
		end,

		SetRespawnEnabled = function(enabled: boolean)
			record("SetRespawnEnabled", enabled)
			fake.RespawnEnabled = enabled
		end,
		SetRespawnDelay = function(seconds: number)
			record("SetRespawnDelay", seconds)
		end,
		SpawnNow = function(id: number)
			record("SpawnNow", id)
		end,
		ResetCombatant = function(id: number)
			record("ResetCombatant", id)
		end,
		GetLoadout = function(id: number): any
			return fake.Loadouts[id]
		end,
		Equip = function(id: number, loadout: any): boolean
			record("Equip", id, loadout.WeaponId)
			if fake.EquipFails[loadout.WeaponId] then
				return false
			end
			fake.Loadouts[id] = table.clone(loadout)
			return true
		end,
		GetPreferredLoadout = function(id: number): any
			local preferred = fake.Preferred[id]
			return if preferred ~= nil then table.clone(preferred) else nil
		end,

		SetAttribute = function(name: string, value: any)
			fake.Attributes[name] = value
		end,
		FireAll = function(message: string, payload: any)
			table.insert(fake.Messages, { Name = message, Payload = payload, Player = nil })
		end,
		FireTo = function(player: Player, message: string, payload: any)
			table.insert(fake.Messages, { Name = message, Payload = payload, Player = player })
		end,
	}
	fake.Env = env

	function fake.AddCombatant(self: any, combatant: Combatant, announce: boolean?)
		self.Combatants[combatant.Id] = combatant
		self.Teams:Track(combatant)
		if announce then
			self.Signals.CombatantAdded:Fire(combatant)
		end
	end

	function fake.RemoveCombatant(self: any, id: number)
		local combatant = self.Combatants[id]
		if combatant == nil then
			return
		end
		self.Signals.CombatantRemoving:Fire(combatant)
		self.Combatants[id] = nil
		self.Teams:Untrack(id)
	end

	function fake.Eliminate(self: any, victimId: number, killerId: number?, assists: { number }?)
		self.Signals.Eliminated:Fire({
			VictimId = victimId,
			KillerId = killerId,
			AssistIds = assists or {},
			SourceKind = "Weapon",
			Position = Vector3.zero,
			ServerTime = self.Time,
		})
	end

	function fake.CallNames(self: any): { string }
		local names = {}
		for _, call in self.Calls do
			table.insert(names, call.Name)
		end
		return names
	end

	function fake.CountCalls(self: any, name: string): number
		local count = 0
		for _, call in self.Calls do
			if call.Name == name then
				count += 1
			end
		end
		return count
	end

	function fake.CallsNamed(self: any, name: string): { { any } }
		local list = {}
		for _, call in self.Calls do
			if call.Name == name then
				table.insert(list, call.Args)
			end
		end
		return list
	end

	function fake.MessagesNamed(self: any, name: string): { any }
		local list = {}
		for _, message in self.Messages do
			if message.Name == name then
				table.insert(list, message.Payload)
			end
		end
		return list
	end

	-- Callout ids in the order they were sent ("Ready", "Go", "Countdown:3", ...).
	function fake.Callouts(self: any): { string }
		local list = {}
		for _, payload in self:MessagesNamed("Notify") do
			if payload.Kind == "Callout" then
				local data = payload.Data
				table.insert(list, if data.Value ~= nil then data.Id .. ":" .. tostring(data.Value) else data.Id)
			end
		end
		return list
	end

	function fake.ClearLogs(self: any)
		table.clear(self.Calls)
		table.clear(self.Messages)
	end

	return fake :: FakeEnvironment
end

export type Harness = {
	Machine: MatchMachine.MatchMachine,
	Fake: FakeEnvironment,
	Registry: ModeRegistry.ModeRegistry,
	Config: any,
	Log: { string },
	Phases: { string },
	Started: { { Id: string, Settings: any } },
	Ended: { any },
	-- Advances the fake clock by `seconds` in `dt` steps (default 0.05), stepping the machine.
	Run: (self: Harness, seconds: number, dt: number?) -> (),
	-- Steps until predicate() is true (or maxSeconds pass); returns whether it became true.
	RunUntil: (self: Harness, predicate: () -> boolean, maxSeconds: number?, dt: number?) -> boolean,
	Phase: (self: Harness) -> string,
}

export type HarnessOptions = {
	Configure: ((config: any) -> ())?,
	Modes: { any }?,
	Maps: { [string]: { string } }?,
	Combatants: { Combatant }?,
	OnPhaseChanged: ((newPhase: string, oldPhase: string) -> ())?,
	OnMatchStarted: ((matchId: string, settings: any) -> ())?,
}

-- A booted MatchMachine on a fake environment (lobby map "LobbyMap") with DummyMode registered.
function MatchFakes.harness(options: HarnessOptions?): Harness
	local opts: HarnessOptions = options or {}
	local config: any = MatchMachine.CopyConfig()
	config.Map.LobbyMapId = "LobbyMap"
	if opts.Configure ~= nil then
		opts.Configure(config)
	end
	local fake = MatchFakes.environment(opts.Maps)
	local initial: { Combatant } = opts.Combatants or {}
	for _, combatant in initial do
		fake:AddCombatant(combatant, false)
	end
	local registry = ModeRegistry.new()
	registry:Register(DummyMode)
	local extraModes: { any } = opts.Modes or {}
	for _, mode in extraModes do
		registry:Register(mode)
	end
	local logger, lines = MatchFakes.logger()
	local harness: any = {
		Fake = fake,
		Registry = registry,
		Config = config,
		Log = lines,
		Phases = {},
		Started = {},
		Ended = {},
	}
	harness.Machine = MatchMachine.new({
		Environment = fake.Env,
		Modes = registry :: any,
		Config = config,
		Logger = logger,
		OnPhaseChanged = function(newPhase: any, oldPhase: any)
			table.insert(harness.Phases, newPhase)
			if opts.OnPhaseChanged ~= nil then
				opts.OnPhaseChanged(newPhase, oldPhase)
			end
		end,
		OnMatchStarted = function(matchId: string, settings: any)
			table.insert(harness.Started, { Id = matchId, Settings = settings })
			if opts.OnMatchStarted ~= nil then
				opts.OnMatchStarted(matchId, settings)
			end
		end,
		OnMatchEnded = function(results: any)
			table.insert(harness.Ended, results)
		end,
	})

	function harness.Run(self: any, seconds: number, dt: number?)
		local step = dt or 0.05
		local remaining = seconds
		while remaining > 1e-9 do
			local delta = math.min(step, remaining)
			self.Fake.Time += delta
			self.Machine:Step(delta)
			remaining -= delta
		end
	end

	function harness.RunUntil(self: any, predicate: () -> boolean, maxSeconds: number?, dt: number?): boolean
		local step = dt or 0.05
		local limit = maxSeconds or 120
		local elapsed = 0
		while not predicate() do
			if elapsed >= limit then
				return false
			end
			self.Fake.Time += step
			self.Machine:Step(step)
			elapsed += step
		end
		return true
	end

	function harness.Phase(self: any): string
		return self.Machine:GetPhase()
	end

	harness.Machine:Boot()
	return harness :: Harness
end

return MatchFakes
