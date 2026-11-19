--!strict
--[[
	RotationFakes — a fake RotationMachine Environment for the Rotation unit specs (not a spec itself).

	It plays MatchService and BotService in miniature: a clock (Time), the match phase (Phase), a roster
	(combatants on teams 1/2), bots that join the running round on their own (on the smallest team, like
	the balancer), human players (tables with Name / UserId / CombatantId), the held / Deployed flags,
	and a log of every StartMatch / AbortMatch / message. `fake:Advance(phase)` moves the fake match to a
	phase and tells the machine (PhaseChanged); `fake:Run(seconds)` advances the clock in 0.1 s Steps.
	(Chat 44) Every bot gets a name from a seeded BotIdentity generator (like BotService), and the fake logs
	the bots spawned / removed and every StageBotLooks request (the prebuilt looks, AvatarService).
	(Chat 47) Friends: `fake:Befriend(a, b)` (both directions) answers Environment.AreFriends, unless
	`fake.FriendLookup` replaces it (e.g. a real FriendLinks over the fake players); every AreFriends call is
	counted (FriendAsks). Players get UserIds 1, 2, 3, ... (never reused) and optional extra fields
	(`fake:AddPlayer(name, { FollowUserId = ..., PartyId = ... })`).
	(map voting 2026-10-22, mv-server) No-team modes like MatchService: a mode whose TeamCounts entry is 0 (FreeForAll)
	puts every combatant on TeamId 0 (the Loading roster and bots joining later), AddParticipant takes only 0 / nil then
	and 1..TeamCount in team modes (else "BadTeam"); fake.ModeId names the running match's mode; TeamSizes has [0].
	RotationFakes.modeConfig / modeCandidates: the vote's mode options (VoteModes CTF, TDM, FFA; both maps host all three).
	Owner: Chat 31.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local BotIdentity = require(ServerScriptService.Server.Bots.BotIdentity)
local RotationMachine = require(Services.RotationService.RotationMachine)

export type Entry = { Id: number, Kind: string, TeamId: number, Alive: boolean, Player: any?, Name: string? }

export type Fake = {
	Env: RotationMachine.Environment,
	Machine: RotationMachine.RotationMachine,
	Time: number,
	Phase: string,
	Roster: { [number]: Entry },
	TeamScores: { [number]: number },
	Bots: { [number]: boolean }, -- every registered bot
	BotNames: { [number]: string }, -- display names (default "Bot<id>")
	Players: { any },
	Held: { [any]: boolean },
	DeployedAttribute: { [any]: boolean },
	Loadouts: { [any]: number },
	Sent: { { Player: any, State: any } },
	Changed: { any },
	Started: { { [string]: any } },
	Aborted: { string },
	Policy: boolean,
	PhaseDurations: { [string]: number }?,
	Candidates: { RotationMachine.Candidate },
	TeamCounts: { [string]: number },
	StartError: string?,
	AddError: string?,
	NextId: number,
	EndsAt: number?,
	SpawnLog: { number }, -- (Chat 44) every bot SpawnBot added, in order
	RemoveLog: { number }, -- (Chat 44) every bot RemoveBot took out, in order
	StagedLooks: { number }, -- (Chat 44) every StageBotLooks(count) request, in order
	Friendships: { [any]: { [any]: boolean } }, -- (Chat 47) player -> player -> true (Befriend)
	FriendLookup: ((player: any, other: any) -> boolean)?, -- (Chat 47) replaces Friendships when set
	FriendAsks: number, -- (Chat 47) Environment.AreFriends calls
	NextUserId: number,
	ModeId: string?, -- (map voting 2026-10-22) the running match's mode (the last StartMatch)
	-- helpers
	AddPlayer: (self: Fake, name: string, extra: { [string]: any }?) -> any,
	Befriend: (self: Fake, a: any, b: any) -> (),
	Advance: (self: Fake, phase: string) -> (),
	Run: (self: Fake, seconds: number) -> (),
	TeamSizes: (self: Fake) -> { [number]: { Players: number, Humans: number, Bots: number } }, -- [0]: free-for-all
	LastState: (self: Fake, player: any) -> any,
	RosterCount: (self: Fake) -> number,
	BotCount: (self: Fake) -> number,
	Leave: (self: Fake, id: number) -> (),
}

export type FakeOptions = { Config: any?, Seed: number?, Candidates: { RotationMachine.Candidate }? }

local RotationFakes = {}

-- Two maps hosting both modes (like SpecArena / TidewaterPlaza) unless `candidates` says otherwise.
function RotationFakes.defaultCandidates(): { RotationMachine.Candidate }
	return {
		{ MapId = "MapA", DisplayName = "Map A", Modes = { "TeamDeathmatch", "CaptureTheFlag" } },
		{ MapId = "MapB", DisplayName = "Map B", Modes = { "TeamDeathmatch", "CaptureTheFlag" } },
	}
end

-- A RotationConfig-shaped table (unfrozen) with small, test-friendly numbers.
function RotationFakes.config(overrides: { [string]: any }?): any
	local config: { [string]: any } = {
		Enabled = true,
		Maps = {
			{ MapId = "MapA", Modes = { "TeamDeathmatch", "CaptureTheFlag" } },
			{ MapId = "MapB", Modes = { "TeamDeathmatch", "CaptureTheFlag" } },
		},
		Modes = {
			TeamDeathmatch = { Duration = 600, ScoreLimit = 100, OvertimeMax = 60 },
			CaptureTheFlag = { Duration = 600, ScoreLimit = 10, OvertimeMax = 60 },
		},
		VoteDuration = 10,
		VoteEarlyLock = 1.5, -- as RotationConfig (Chat 39)
		VoteLockWhenAllVoted = false, -- as RotationConfig (2026-10-11, user request: the vote runs its full time)
		VoteOptions = 3,
		ResultsDuration = 12,
		MinTeamSize = 5, -- as RotationConfig (5 v 5 bots since 2026-10-04)
		MaxPlayers = 20,
	}
	if overrides ~= nil then
		for key, value in overrides do
			config[key] = value
		end
	end
	return config
end

-- (map voting 2026-10-22) Two maps hosting all three vote modes (like TidewaterPlaza / TestingMap since FFA joined).
function RotationFakes.modeCandidates(): { RotationMachine.Candidate }
	return {
		{ MapId = "MapA", DisplayName = "Map A", Modes = { "TeamDeathmatch", "CaptureTheFlag", "FreeForAll" } },
		{ MapId = "MapB", DisplayName = "Map B", Modes = { "TeamDeathmatch", "CaptureTheFlag", "FreeForAll" } },
	}
end

-- (map voting 2026-10-22) RotationFakes.config with the live vote's mode options: VoteModes CTF, TDM, FFA (the order
-- drawn), VoteReplay, both maps hosting the three modes and FreeForAll's settings as RotationConfig (300 s, 15 splats,
-- MinPlayers 8). `overrides` as config's.
function RotationFakes.modeConfig(overrides: { [string]: any }?): any
	local config = RotationFakes.config({
		Maps = {
			{ MapId = "MapA", Modes = { "TeamDeathmatch", "CaptureTheFlag", "FreeForAll" } },
			{ MapId = "MapB", Modes = { "TeamDeathmatch", "CaptureTheFlag", "FreeForAll" } },
		},
		Modes = {
			TeamDeathmatch = { Duration = 600, ScoreLimit = 100, OvertimeMax = 60 },
			CaptureTheFlag = { Duration = 600, ScoreLimit = 10, OvertimeMax = 60 },
			FreeForAll = { Duration = 300, ScoreLimit = 15, MinPlayers = 8 },
		},
		VoteModes = { "CaptureTheFlag", "TeamDeathmatch", "FreeForAll" },
		VoteReplay = true,
	})
	if overrides ~= nil then
		for key, value in overrides do
			config[key] = value
		end
	end
	return config
end

local function quietLogger(): any
	local function noop(_self: any, _format: string, ...: any) end
	return { Tag = "RotationSpec", IsEnabled = function()
		return true
	end, Debug = noop, Info = noop, Warn = noop, Error = noop }
end

function RotationFakes.new(options: FakeOptions?): Fake
	local opts: FakeOptions = options or {}
	local fake: any = {
		Time = 1000,
		Phase = "Lobby",
		Roster = {},
		TeamScores = {},
		Bots = {},
		BotNames = {},
		Players = {},
		Held = {},
		DeployedAttribute = {},
		Loadouts = {},
		Sent = {},
		Changed = {},
		Started = {},
		Aborted = {},
		Policy = false,
		PhaseDurations = nil,
		Candidates = opts.Candidates or RotationFakes.defaultCandidates(),
		TeamCounts = { TeamDeathmatch = 2, CaptureTheFlag = 2, FreeForAll = 0 },
		StartError = nil,
		AddError = nil,
		NextId = 100,
		EndsAt = nil,
		SpawnLog = {},
		RemoveLog = {},
		StagedLooks = {},
		Friendships = {},
		FriendLookup = nil,
		FriendAsks = 0,
		NextUserId = 0,
		ModeId = nil,
	}
	local names = BotIdentity.new(opts.Seed or 31) -- like BotService: a new, never repeated name per bot

	-- (map voting 2026-10-22) the running match's teams (0 = free-for-all; no match yet: the team modes' 2)
	local function teamCount(): number
		local modeId = fake.ModeId
		local count = if modeId ~= nil then fake.TeamCounts[modeId] else nil
		return if count ~= nil then count else 2
	end

	local function joinable(): boolean
		return fake.Phase == "Intro" or fake.Phase == "Playing" or fake.Phase == "FinalPhase"
	end

	-- (Chat 44) Bots join a running match on their own from Loading on (MatchService admits AutoJoin
	-- combatants once the Loading roster exists).
	local function admitsBots(): boolean
		return fake.Phase == "Loading" or joinable()
	end

	-- The balancer: the team with the fewest roster members (ties: the lower TeamId); (map voting 2026-10-22)
	-- free-for-all: TeamId 0.
	local function smallestTeam(): number
		if teamCount() == 0 then
			return 0
		end
		local counts = { 0, 0 }
		for _, entry in fake.Roster do
			if entry.TeamId >= 1 and entry.TeamId <= 2 then
				counts[entry.TeamId] += 1
			end
		end
		return if counts[2] < counts[1] then 2 else 1
	end

	local function newId(): number
		fake.NextId += 1
		return fake.NextId
	end

	local env: RotationMachine.Environment = {
		Now = function(): number
			return fake.Time
		end,
		Log = quietLogger(),
		GetCandidates = function(maps: any): { RotationMachine.Candidate }
			local list: { RotationMachine.Candidate } = {}
			for _, candidate in fake.Candidates do
				for _, entry in maps do
					if entry.MapId == candidate.MapId then
						table.insert(list, candidate)
						break
					end
				end
			end
			return list
		end,
		GetTeamCount = function(modeId: string): number
			return fake.TeamCounts[modeId] or 0
		end,
		GetMatchPhase = function(): string
			return fake.Phase
		end,
		StartMatch = function(settings: { [string]: any }): string
			if fake.Phase ~= "Waiting" and fake.Phase ~= "Lobby" then
				error("a match is already running")
			end
			if fake.StartError ~= nil then
				error(fake.StartError)
			end
			table.insert(fake.Started, table.clone(settings))
			fake.Phase = "Loading"
			fake.ModeId = settings.ModeId -- (map voting 2026-10-22)
			local matchId = "round-" .. #fake.Started
			fake.Machine:HandleMatchStarted(matchId)
			-- The roster: every bot (the rotation's AutoJoin), balanced 1, 2, 1, 2 by id; (map voting 2026-10-22)
			-- free-for-all: everyone on TeamId 0.
			table.clear(fake.Roster)
			table.clear(fake.TeamScores)
			local ids: { number } = {}
			for id in fake.Bots do
				table.insert(ids, id)
			end
			table.sort(ids)
			local teamless = teamCount() == 0
			for index, id in ids do
				fake.Roster[id] = { Id = id, Kind = "Bot", TeamId = if teamless then 0 else (index - 1) % 2 + 1, Alive = true }
			end
			fake.Machine:HandleMatchPhase("Loading", "Lobby")
			return matchId
		end,
		AbortMatch = function(reason: string): boolean
			table.insert(fake.Aborted, reason)
			local was = fake.Phase ~= "Waiting" and fake.Phase ~= "Lobby"
			table.clear(fake.Roster)
			local old = fake.Phase
			fake.Phase = "Lobby"
			fake.Machine:HandleMatchPhase("Lobby", old)
			return was
		end,
		SetRotationPolicy = function(on: boolean)
			fake.Policy = on
		end,
		SetPhaseDurations = function(overrides: { [string]: number }?)
			fake.PhaseDurations = if overrides ~= nil then table.clone(overrides) else nil
		end,
		GetRoundEndsAt = function(): number?
			return fake.EndsAt
		end,
		GetRoster = function(): { RotationMachine.RosterEntry }
			local list: { RotationMachine.RosterEntry } = {}
			for _, entry in fake.Roster do
				local name = if entry.Kind == "Bot" then fake.BotNames[entry.Id] or ("Bot" .. entry.Id) else entry.Name
				table.insert(list, { Id = entry.Id, Kind = entry.Kind, TeamId = entry.TeamId, Alive = entry.Alive, Name = name })
			end
			table.sort(list, function(a, b)
				return a.Id < b.Id
			end)
			return list
		end,
		GetTeamScore = function(teamId: number): number
			return fake.TeamScores[teamId] or 0
		end,
		AddParticipant = function(combatantId: number, teamId: number): (boolean, string?)
			if fake.AddError ~= nil then
				return false, fake.AddError
			end
			if not joinable() then
				return false, "NotJoinable"
			end
			if fake.Roster[combatantId] ~= nil then
				return false, "AlreadyIn"
			end
			-- (map voting 2026-10-22) like MatchMachine.AddParticipant: team modes 1..TeamCount, free-for-all only 0
			local teams = teamCount()
			if teams == 0 and teamId ~= 0 or teams > 0 and (teamId < 1 or teamId > teams) then
				return false, "BadTeam"
			end
			local player: any = nil
			for _, candidate in fake.Players do
				if candidate.CombatantId == combatantId then
					player = candidate
				end
			end
			fake.Roster[combatantId] = { Id = combatantId, Kind = "Player", TeamId = teamId, Alive = true, Player = player }
			if player ~= nil then
				fake.Held[player] = nil -- SpawnNow ends the hold
			end
			return true, nil
		end,
		GetBotIds = function(): { number }
			local ids: { number } = {}
			for id in fake.Bots do
				table.insert(ids, id)
			end
			table.sort(ids)
			return ids
		end,
		SpawnBot = function(): number?
			local id = newId()
			fake.Bots[id] = true
			fake.BotNames[id] = names:Next()
			table.insert(fake.SpawnLog, id)
			if admitsBots() then
				fake.Roster[id] = { Id = id, Kind = "Bot", TeamId = smallestTeam(), Alive = true }
			end
			return id
		end,
		RemoveBot = function(combatantId: number)
			if fake.Bots[combatantId] then
				table.insert(fake.RemoveLog, combatantId)
			end
			fake.Bots[combatantId] = nil
			fake.Roster[combatantId] = nil
		end,
		GetPlayers = function(): { any }
			return table.clone(fake.Players)
		end,
		GetCombatantId = function(player: any): number?
			return player.CombatantId
		end,
		NameCollides = function(botName: string, player: any): boolean
			local key = string.lower(botName)
			return key == string.lower(player.Name) or key == string.lower(player.DisplayName or player.Name)
		end,
		PlayerOf = function(combatantId: number): any?
			for _, player in fake.Players do
				if player.CombatantId == combatantId then
					return player
				end
			end
			return nil
		end,
		Hold = function(player: any)
			fake.Held[player] = true
		end,
		Release = function(player: any)
			fake.Held[player] = nil
		end,
		SetDeployed = function(player: any, deployed: boolean)
			fake.DeployedAttribute[player] = deployed
		end,
		SelectLoadout = function(player: any, index: number)
			fake.Loadouts[player] = index
		end,
		Send = function(player: any, state: any)
			table.insert(fake.Sent, { Player = player, State = state })
		end,
		Changed = function(state: any)
			table.insert(fake.Changed, state)
		end,
		StageBotLooks = function(count: number)
			table.insert(fake.StagedLooks, count)
		end,
		AreFriends = function(player: any, other: any): boolean
			fake.FriendAsks += 1
			local lookup = fake.FriendLookup
			if lookup ~= nil then
				return lookup(player, other)
			end
			local set = fake.Friendships[player]
			return set ~= nil and set[other] == true
		end,
	}
	fake.Env = env
	fake.Machine = RotationMachine.new(env, {
		Config = opts.Config or RotationFakes.config(),
		Random = Random.new(opts.Seed or 31),
	})

	function fake.AddPlayer(self: any, name: string, extra: { [string]: any }?): any
		self.NextUserId += 1
		local player: { [string]: any } = { Name = name, UserId = self.NextUserId, CombatantId = newId() }
		if extra ~= nil then
			for key, value in extra do
				player[key] = value
			end
		end
		table.insert(self.Players, player)
		self.Machine:HandlePlayerAdded(player)
		return player
	end

	-- (Chat 47) Roblox friends, both directions.
	function fake.Befriend(self: any, a: any, b: any)
		local ofA = self.Friendships[a] or {}
		self.Friendships[a] = ofA
		ofA[b] = true
		local ofB = self.Friendships[b] or {}
		self.Friendships[b] = ofB
		ofB[a] = true
	end

	function fake.Advance(self: any, phase: string)
		local old = self.Phase
		self.Phase = phase
		if phase == "Playing" and self.EndsAt == nil then
			self.EndsAt = self.Time + 600
		end
		if phase == "Resetting" or phase == "Lobby" or phase == "Waiting" then
			self.EndsAt = nil
		end
		if phase == "Resetting" then
			table.clear(self.Roster)
		end
		self.Machine:HandleMatchPhase(phase, old)
	end

	function fake.Run(self: any, seconds: number)
		local remaining = seconds
		while remaining > 1e-9 do
			local step = math.min(0.1, remaining)
			self.Time += step
			remaining -= step
			self.Machine:Step()
		end
	end

	function fake.TeamSizes(self: any): { [number]: { Players: number, Humans: number, Bots: number } }
		local sizes = {
			[0] = { Players = 0, Humans = 0, Bots = 0 }, -- (map voting 2026-10-22) free-for-all
			[1] = { Players = 0, Humans = 0, Bots = 0 },
			[2] = { Players = 0, Humans = 0, Bots = 0 },
		}
		for _, entry in self.Roster do
			local size = sizes[entry.TeamId]
			if size ~= nil then
				size.Players += 1
				if entry.Kind == "Player" then
					size.Humans += 1
				else
					size.Bots += 1
				end
			end
		end
		return sizes
	end

	function fake.LastState(self: any, player: any): any
		for index = #self.Sent, 1, -1 do
			local sent = self.Sent[index]
			if sent.Player == player then
				return sent.State
			end
		end
		return nil
	end

	function fake.RosterCount(self: any): number
		local count = 0
		for _ in self.Roster do
			count += 1
		end
		return count
	end

	function fake.BotCount(self: any): number
		local count = 0
		for _ in self.Bots do
			count += 1
		end
		return count
	end

	-- A combatant leaves the server (CombatantRemoving): off the roster, then the machine hears of it.
	function fake.Leave(self: any, id: number)
		local player: any = nil
		for _, candidate in self.Players do
			if candidate.CombatantId == id then
				player = candidate
			end
		end
		self.Roster[id] = nil
		self.Bots[id] = nil
		if player ~= nil then
			local index = table.find(self.Players, player)
			if index ~= nil then
				table.remove(self.Players, index)
			end
			self.Machine:HandlePlayerRemoving(player)
		end
		self.Machine:HandleCombatantRemoved(id, player)
	end

	return fake :: Fake
end

return RotationFakes
