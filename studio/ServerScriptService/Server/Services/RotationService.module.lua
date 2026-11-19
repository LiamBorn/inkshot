--!strict
--[[
	RotationService — the wave H server rotation (Documentation/WAVE_H.md §3, §4.1, §4.2): a server runs one
	round after another (Team Deathmatch or Capture the Flag on RotationConfig.Maps), each started at once and
	filled with bots to RotationConfig.MinTeamSize per team (5 v 5); humans wait in the lobby until they
	deploy (RequestDeploy) into the running round; after every round come the results, a 10 s map vote
	(RequestMapVote) and the next round, and every human is back in the lobby. The rules and the state
	machine live in RotationMachine / RotationRules; this unit wires them to the live services, the remotes
	and the players.

	* Boot: RotationConfig.Enabled starts the rotation right after the boot (deferred from Start). Humans are
	  held out of the world (RespawnService:SetHeld + no character; Player attribute Deployed = false) from
	  the moment their combatant exists; a deploy spawns them through MatchService:AddParticipant.
	* MatchService runs with the rotation's roster policy while the rotation is on: bots join a match on
	  their own, humans only by deploying; nobody respawns at a reset; the match map stays between rounds.
	* (Chat 44) Every round starts with new bots (new names from BotIdentity, new looks): the finished round's
	  bots leave after its results and vote, at MatchService's reset; AvatarService prebuilds the next round's
	  bot looks meanwhile (StageBotLooks), so the new bots wear their real avatars from the round's Intro.
	* (Chat 47, owner request 2026-10-05) Friends play on the same team: a deploy joins the team holding the most
	  of the player's friends in the round (while it has room for another human), else the balance rule.
	  FriendLinks knows who came together (FollowUserId, PartyId, teleported together: read at the join) and who
	  are Roblox friends (Player:IsFriendsWith per pair, asked in the background from the join on, cached); a
	  deploy only reads that cache, so it never waits for the web (unknown = not friends).
	  Queue / Party / Matchmaking / Ranked stay in code but never find MatchService idle: the next round
	  starts in the same frame the previous one finishes resetting.
	* Remotes: RequestDeploy { LoadoutIndex? } and RequestMapVote { MapId } (RequestSchemas validators; every
	  request is answered with Notify { Kind = "Deploy" | "MapVote", Data = { Ok, Reason?, MapId? } }, no
	  text; refusals reported to SecurityService at Info), RotationStateChanged per recipient on every
	  change, to joiners (PlayerAdded) and again when their client is ready (CharacterService.ClientReady).
	* (map voting 2026-10-22, mv-server; reference/map_voting/build/CONTRACT.md) RequestMapVote is { OptionId } (the vote
	  screen V2: an offered option, "<MapId>:<ModeId>" with RotationConfig.VoteModes) or { MapId } (the V1 screen, the
	  rollback: the first offered option on that map); the answer is Notify MapVote { Ok, Reason?, OptionId?, MapId? }.
	  This service owns the remote's only handler (Net: one per message) on every server: a match server's next-match
	  vote (MatchmakingService.MatchVote, also in a Studio trip) takes requests through SetVoteDelegate first. The
	  reserved OptionId "Lobby" (the arcade show's LOBBY = leave now) is the delegate's; here it is NotAnOption.
	  (2026-11-06, live audit #2; reference/live_audit_2026-11-06/fixes/lobby_button/CHANGES.md) Except on a match server
	  with no vote delegate (a Duel): there "Lobby" goes to that server's receiver (MatchLeave: leave now, as the vote's
	  Leave does), so the show's LOBBY sends the player back at once instead of leaving them on the bare map.
	* Tests: SuspendForTests() pauses the rotation for a DevBridge "RunTests" run (Bootstrap): the round ends
	  without results (no rewards), rotation bots leave, humans respawn in the classic flow and MatchService
	  is idle with its default policy, as every live spec expects; the returned function restores it.
	  SetEnabled / SetTestOverrides drive it from specs and dev tools (Studio DevBridge child "DevBridge").
	* (admin panel 2026-10-08, match helper; reference/admin_panel PLAN §6) Admin round controls: StartNextRound,
	  SetNextRound, SkipVote, GetNextRound, GetTestOverrides, and IsSuspendedForTests (true while SuspendForTests
	  holds the rotation paused for a DevBridge "RunTests" run: admin round commands refuse then).
	* (admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §5.2 N14) SetRoundsEnabled(on) /
	  AreRoundsEnabled: off = no new round starts after the running one (humans stay in the lobby) until switched back
	  on; ReplicatedStorage attribute RotationOff. NOT SetEnabled (that one ends the round at once and leaves the
	  rotation). The round clock follows MatchService's when it moves without a phase change (the `time` command, a
	  paused clock: RoundEndsAt nil while paused, so clients read the standing MatchEndsAt).
	Public API: GetState(player?), StateChanged, DeployedChanged, SubmitVote, Deploy, SetEnabled, IsEnabled,
	GetCandidates, IsDeployed, GetBots, SetTestOverrides, SuspendForTests, Describe, (map voting) SetVoteDelegate.
	Owner: Chat 31.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)

local AvatarService = require(script.Parent.AvatarService)
local BotService = require(script.Parent.BotService)
local CharacterService = require(script.Parent.CharacterService)
local InventoryService = require(script.Parent.InventoryService)
local MapService = require(script.Parent.MapService)
local MatchService = require(script.Parent.MatchService)
local ModeService = require(script.Parent.ModeService)
local RespawnService = require(script.Parent.RespawnService)
local SecurityService = require(script.Parent.SecurityService)

local BotIdentity = require(script.Parent.Parent.Bots.BotIdentity)
local FriendLinks = require(script.FriendLinks)
local MapSupport = require(script.MapSupport)
local RotationMachine = require(script.RotationMachine)
-- (2026-11-06, live audit #2) pure: the show's LOBBY on a match server without a vote (RequestMapVote "Lobby")
local MatchLeave = require(script.MatchLeave)
-- (matchmaking 2026-10-20) pure: QueueConfig + the DataModel (no service dependency)
local Deployment = require(script.Parent.PartyService.SocialKit.Deployment)

type Combatant = Core.Combatant
type RotationState = NetTypes.RotationState

local log = Log.new("RotationService")

local RotationService = {
	Name = "RotationService",
	Dependencies = {
		"MatchService",
		"MapService",
		"ModeService",
		"BotService",
		"CharacterService",
		"RespawnService", -- the lobby: humans held out of the world until they deploy
		"InventoryService", -- RequestDeploy.LoadoutIndex (once InventoryService:SelectLoadout exists, Chat 35)
		"SecurityService",
		"AvatarService", -- (Chat 44) the next round's bot looks, prebuilt during the results and the vote
	},

	-- Every rotation change (the public state: Deployed false, no MyVote).
	StateChanged = Signal.new() :: Core.Signal<RotationState>,
	-- A player entered (true) or left (false) the running round.
	DeployedChanged = Signal.new() :: Core.Signal<Player, boolean>,
}

-- Steps per second of the rotation's timers (vote, retries, team fills); events act at once.
local STEP_RATE = 10
-- Seconds SuspendForTests waits for the humans' characters to come back.
local SUSPEND_WAIT = 10
-- Seconds a human's new character is left alone before the rotation removes it (pause / resume around tests):
-- Roblox's AvatarMood core script errors ("attempt to index nil with 'FindFirstChild'") when a character is
-- removed within about a second of its spawn.
local CHARACTER_SETTLE = 2.5

local machine: RotationMachine.RotationMachine? = nil
-- (Chat 47) Who came together / who are Roblox friends among the humans present (created in Init).
local friendLinks: FriendLinks.Links? = nil
local connections: { any } = {}
-- From Init until the deferred boot Enable ran: joiners already go to the lobby (RotationConfig.Enabled).
local enablingAtBoot = false

-- (matchmaking 2026-10-20, reference/matchmaking/build/CONTRACT.md) a reserved match server runs its one queued match:
-- no rotation and no lobby hold there; joiners get the classic flow (Deployed = true) and MatchService keeps its
-- default roster policy (no Owner), so the match server's receiver can start the match.
local function rotationAtBoot(): boolean
	return RotationConfig.Enabled == true and not Deployment.IsMatchServer()
end
local hostCache: { [string]: { Description: MapSupport.Description?, Problem: string? } } = {}
local humanSpawnedAt: { [Player]: number } = {} -- os.clock() of each human's latest character
-- (admin panel 2026-10-08) SuspendForTests pauses not yet restored (a DevBridge "RunTests" run is going on)
local testSuspensions = 0
-- (admin dashboard 2026-10-14) ReplicatedStorage attributes: rounds off (SetRoundsEnabled), MatchService's paused clock
local ROTATION_OFF: string = (Keys.MatchAttributes :: any).RotationOff or "RotationOff"
local ROUND_CLOCK_PAUSED: string = (Keys.MatchAttributes :: any).MatchClockPaused or "MatchClockPaused"
-- (map voting 2026-10-22) RequestMapVote's handler asks this first (SetVoteDelegate): a match server's next-match vote
-- (MatchmakingService.MatchVote) while its receiver runs; true = it answered the request
local voteDelegate: ((player: Player, payload: any) -> boolean)? = nil
-- (map voting 2026-10-22) the arcade show's LOBBY (leave now) on match vote servers: the delegate's, never a rotation option
local LOBBY_OPTION = "Lobby"
-- (map voting 2026-10-22) Studio DevBridge "Vote" stand-in voters (Fake = true): UserId -> voter
local devVoters: { [number]: { UserId: number, Name: string } } = {}

-- pcall for calls whose results are not needed: (true, nil) or (false, message).
local function protect(fn: (...any) -> ...any, ...: any): (boolean, string?)
	local ok, problem = pcall(fn, ...)
	return ok, if ok then nil else tostring(problem)
end

local function current(method: string): RotationMachine.RotationMachine
	local active = machine
	if active == nil then
		error("RotationService:" .. method .. " called before Init", 3)
	end
	return active
end

------------------------------------------------------------------------------------------------
-- Live environment
------------------------------------------------------------------------------------------------

-- While the rotation runs: bots join matches on their own (humans deploy), nobody respawns at a reset
-- (humans go to the lobby, bots respawn at the next Intro), the match map stays between rounds. (Chat 44)
-- The rotation owns the server's matches (matchmaking launches nothing: queue and custom-lobby requests are
-- refused, MatchPort:IsReserved).
-- (2026-10-11, user request: a "Lobby" button on the match HUD) QUIT MATCH is back for rotation rounds: the HUD's
-- Lobby [L] sends RequestLeaveMatch and HandleParticipantLeft takes the player to the lobby (a deploy brings them
-- back with their stats). Chat 44 had switched it off because a quit + redeploy dodged splats with full health:
-- QUIT_COMBAT_LOCK refuses it ("InCombat") for a player hit in the last few seconds (health regenerates
-- PlayerConfig.Health.RegenDelay = 1.3 s after a hit anyway, so a player out of combat gains nothing by it).
local QUIT_COMBAT_LOCK = 5
local ROTATION_POLICY = table.freeze({
	AutoJoin = function(combatant: Combatant): boolean
		return combatant.Kind == "Bot"
	end,
	SpawnOnReset = function(_combatant: Combatant): boolean
		return false
	end,
	KeepMap = true,
	AllowQuit = true,
	QuitCombatLock = QUIT_COMBAT_LOCK,
	Owner = "Rotation",
})

-- What the map template tells about spawn pads and flag bases (cached: templates do not change).
local function describeMap(mapId: string): (MapSupport.Description?, string?)
	local cached = hostCache[mapId]
	if cached == nil then
		local maps = ServerStorage:FindFirstChild(Keys.Instances.MapsFolder)
		local template = if maps ~= nil then maps:FindFirstChild(mapId) else nil
		if template == nil or not template:IsA("Model") then
			cached = { Description = nil, Problem = "not in ServerStorage.Maps" }
		else
			local ok, description = pcall(MapSupport.Describe, template)
			cached = if ok
				then { Description = description, Problem = nil }
				else { Description = nil, Problem = tostring(description) }
		end
		hostCache[mapId] = cached
	end
	return cached.Description, cached.Problem
end

local function getCandidates(maps: { RotationConfig.RotationMap }): { RotationMachine.Candidate }
	local candidates: { RotationMachine.Candidate } = {}
	for _, entry in maps do
		local mapId = entry.MapId
		local description, problem = describeMap(mapId)
		if description == nil or not MapService:HasMap(mapId) then
			log:Debug("rotation map %s skipped: %s", mapId, tostring(problem or "unknown map"))
			continue
		end
		local modes: { string } = {}
		for _, modeId in entry.Modes do
			local mode = ModeService:Get(modeId)
			if mode ~= nil and MapService:SupportsMode(mapId, modeId) then
				local hosts, reason = MapSupport.CanHost(description, mode.TeamType, mode.TeamCount)
				if hosts then
					table.insert(modes, modeId)
				else
					log:Debug("rotation map %s cannot host %s: %s", mapId, modeId, tostring(reason))
				end
			end
		end
		if #modes > 0 then
			local info = MapService:GetMapInfo(mapId)
			table.insert(candidates, {
				MapId = mapId,
				DisplayName = if info ~= nil then info.DisplayName else mapId,
				Modes = modes,
			})
		end
	end
	return candidates
end

local function isAlive(id: number): boolean
	return CharacterState.GetInfo(CharacterService:GetState(id)).Alive
end

-- The lobby: held out of the world (no respawn until a deploy), no character (Dead first, like the QUIT
-- MATCH bench, so removing the character is not a "lost character" RespawnService brings back).
local function holdInLobby(player: Player)
	local combatant = CharacterService:GetCombatantByPlayer(player)
	if combatant == nil then
		return
	end
	local id = combatant.Id
	RespawnService:SetHeld(id, true)
	local state = CharacterService:GetState(id)
	if state ~= CharacterState.Id.Dead and state ~= CharacterState.Id.None then
		CharacterService:SetState(id, CharacterState.Id.Dead, "Lobby")
	end
	CharacterService:DespawnCharacter(id)
end

-- Back to the classic flow: no hold (RespawnService spawns it when respawns allow).
local function releaseFromLobby(player: Player)
	local combatant = CharacterService:GetCombatantByPlayer(player)
	if combatant ~= nil then
		RespawnService:SetHeld(combatant.Id, false)
	end
end

local function setDeployed(player: Player, deployed: boolean)
	if player.Parent == nil then
		return
	end
	if player:GetAttribute(Keys.PlayerAttributes.Deployed) ~= deployed then
		player:SetAttribute(Keys.PlayerAttributes.Deployed, deployed)
		RotationService.DeployedChanged:Fire(player, deployed)
	end
end

-- RequestDeploy.LoadoutIndex: InventoryService:SelectLoadout(player, index) (Chat 35; it sets the LoadoutIndex
-- attribute and the loadout applies on the spawn that follows). A refusal keeps the selected loadout.
local function selectLoadout(player: Player, index: number)
	local inventory = InventoryService :: any
	local select = inventory.SelectLoadout
	if type(select) ~= "function" then
		return
	end
	local called, selected, reason = pcall(select, inventory, player, index)
	if not called then
		log:Warn("SelectLoadout(%s, %d) failed: %s", player.Name, index, tostring(selected))
	elseif selected == false then
		log:Debug("SelectLoadout(%s, %d) refused: %s; the selected loadout stays", player.Name, index, tostring(reason))
	end
end

local function liveEnvironment(): RotationMachine.Environment
	return {
		Now = function(): number
			return Workspace:GetServerTimeNow()
		end,
		Log = log,

		GetCandidates = getCandidates,
		GetTeamCount = function(modeId: string): number
			local mode = ModeService:Get(modeId)
			return if mode ~= nil and mode.TeamType == "Teams" then mode.TeamCount else 0
		end,

		GetMatchPhase = function(): string
			return MatchService:GetPhase()
		end,
		StartMatch = function(settings: { [string]: any }): string
			return MatchService:StartMatch(settings :: any)
		end,
		AbortMatch = function(reason: string): boolean
			return MatchService:AbortMatch(reason)
		end,
		SetRotationPolicy = function(on: boolean)
			MatchService:SetRosterPolicy(if on then ROTATION_POLICY :: any else nil)
			-- (2026-10-21, DeathScreenFinal E2) the leave's combat lock for the clients (0 = none): the death screen's LOBBY
			-- waits it out after a splat (MatchHud's DeathInfo.LobbyLockUntil)
			ReplicatedStorage:SetAttribute("QuitCombatLock", if on then QUIT_COMBAT_LOCK else 0)
		end,
		SetPhaseDurations = function(overrides: { [string]: number }?)
			MatchService:SetPhaseDurations(overrides)
		end,
		GetRoundEndsAt = function(): number?
			local value = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchEndsAt)
			return if type(value) == "number" then value else nil
		end,
		GetRoster = function(): { RotationMachine.RosterEntry }
			local entries: { RotationMachine.RosterEntry } = {}
			for teamId, members in MatchService:GetRoster() do
				for _, combatant in members do
					table.insert(entries, {
						Id = combatant.Id,
						Kind = combatant.Kind :: string,
						TeamId = teamId,
						Alive = isAlive(combatant.Id),
						Name = combatant.DisplayName,
					})
				end
			end
			return entries
		end,
		GetTeamScore = function(teamId: number): number
			return MatchService:GetTeamScore(teamId)
		end,
		AddParticipant = function(combatantId: number, teamId: number): (boolean, string?)
			return MatchService:AddParticipant(combatantId, teamId)
		end,

		GetBotIds = function(): { number }
			local ids: { number } = {}
			for _, combatant in CharacterService:GetCombatants() do
				if combatant.Kind == "Bot" then
					table.insert(ids, combatant.Id)
				end
			end
			return ids
		end,
		SpawnBot = function(): number?
			-- Team 0: MatchService places it (on the smallest team, the one that needs it) and spawns it.
			return BotService:SpawnBot(0, BotConfig.DefaultDifficulty)
		end,
		RemoveBot = function(combatantId: number)
			BotService:RemoveBot(combatantId)
		end,

		GetPlayers = function(): { any }
			return Players:GetPlayers()
		end,
		GetCombatantId = function(player: any): number?
			local combatant = CharacterService:GetCombatantByPlayer(player)
			return if combatant ~= nil then combatant.Id else nil
		end,
		NameCollides = function(botName: string, player: any): boolean
			return BotIdentity.CollidesWith(botName, player)
		end,
		PlayerOf = function(combatantId: number): any?
			local combatant = CharacterService:GetCombatant(combatantId)
			return if combatant ~= nil then combatant.Player else nil
		end,
		Hold = holdInLobby,
		Release = releaseFromLobby,
		SetDeployed = setDeployed,
		SelectLoadout = selectLoadout,

		Send = function(player: any, state: RotationState)
			if player.Parent ~= nil then
				Net.Server.Fire("RotationStateChanged", player, state)
			end
		end,
		Changed = function(state: RotationState)
			RotationService.StateChanged:Fire(state)
		end,

		StageBotLooks = function(count: number)
			AvatarService:StageBotLooks(count)
		end,

		AreFriends = function(player: any, other: any): boolean
			local links = friendLinks
			local a, b = player.UserId, other.UserId
			return links ~= nil and type(a) == "number" and type(b) == "number" and links:AreFriends(a, b)
		end,

		-- (admin panel 2026-10-08) SkipVote lines MatchService's Results phase up with the vote; StartNextRound
		-- refuses inside a MatchService transition
		SkipMatchPhase = function(after: number?): boolean
			return MatchService:SkipPhase(after)
		end,
		IsMatchBusy = function(): boolean
			return MatchService:IsTransitioning()
		end,
		-- (admin dashboard 2026-10-14) RoundEndsAt is nil while the round clock is paused
		IsClockPaused = function(): boolean
			local service = MatchService :: any
			return service.IsClockPaused ~= nil and service:IsClockPaused() == true
		end,
	}
end

------------------------------------------------------------------------------------------------
-- Requests
------------------------------------------------------------------------------------------------

local function reply(player: Player, kind: string, data: { [string]: any })
	local ok, problem = pcall(Net.Server.Fire, "Notify", player, { Kind = kind, Data = data })
	if not ok then
		log:Warn("%s answer to %s failed: %s", kind, player.Name, tostring(problem))
	end
end

local function reportRefusal(player: Player, category: string, reason: string?)
	pcall(function()
		SecurityService:ReportViolation(player, category, "Info", tostring(reason))
	end)
end

-- (2026-11-06, live audit #2) MatchLeave's live hooks. MatchmakingService is required at the request, not at load (it
-- is loaded by then; a top-level require would tie the two services' load order).
local matchLeaveHooks: MatchLeave.Hooks = {
	IsMatchServer = Deployment.IsMatchServer,
	GetReceiver = function(): any
		local module = script.Parent:FindFirstChild("MatchmakingService")
		if module == nil or not module:IsA("ModuleScript") then
			return nil
		end
		local service: any = (require :: any)(module)
		return if type(service) == "table" and type(service.GetMatchReceiver) == "function" then service:GetMatchReceiver() else nil
	end,
	Reply = reply,
	Warn = function(message: string)
		log:Warn("match leave: %s", message)
	end,
}

-- RequestDeploy (the payload passed RequestSchemas.Validators.RequestDeploy).
function RotationService:HandleDeployRequest(player: Player, payload: any)
	local index = if type(payload) == "table" then payload.LoadoutIndex else nil
	local called, ok, reason = pcall(RotationService.Deploy, RotationService, player, index)
	if not called then
		log:Error("Deploy failed for %s: %s", player.Name, tostring(ok))
		ok, reason = false, "Failed"
	end
	if not ok then
		reportRefusal(player, "Rotation.DeployRejected", reason)
	end
	reply(player, "Deploy", { Ok = ok == true, Reason = reason })
end

--[[
	RequestMapVote (the payload passed RequestSchemas.Validators.RequestMapVote: exactly one of OptionId / MapId).
	(map voting 2026-10-22) The vote delegate first (SetVoteDelegate: a match server's next-match vote answers what it
	takes); else { OptionId } names an offered option and { MapId } (the V1 screen, the rollback) the first offered option
	on that map. Answer: Notify MapVote { Ok, Reason?, OptionId? (the option named), MapId? (the request's, else the
	option's map) }. The reserved "Lobby" is NotAnOption here (no security report).
	(2026-11-06, live audit #2) On a match server without a delegate (a Duel) "Lobby" goes to MatchLeave first: the
	receiver's Leave (Notify MatchTrip Leave, the trip back) or Notify MatchTrip LeaveRefused; never a report.
]]
function RotationService:HandleVoteRequest(player: Player, payload: any)
	local delegate = voteDelegate
	if delegate ~= nil then
		local ran, handled = pcall(delegate, player, payload)
		if ran and handled == true then
			return -- the match server's vote answered (Notify MapVote) and reported refusals itself
		end
		if not ran then
			log:Error("vote delegate failed for %s: %s", player.Name, tostring(handled))
		end
	end
	local optionId = if type(payload) == "table" and type(payload.OptionId) == "string" then payload.OptionId else nil
	local mapId = if type(payload) == "table" and type(payload.MapId) == "string" then payload.MapId else nil
	if optionId == LOBBY_OPTION then
		-- (2026-11-06, live audit #2) a match server without a vote (a Duel): leave now through its receiver
		if MatchLeave.handle(player, matchLeaveHooks) then
			return
		end
		reply(player, "MapVote", { Ok = false, Reason = "NotAnOption", OptionId = optionId })
		return
	end
	local active = machine
	local resolvedId: string?, resolvedMap: string? = nil, nil
	if active ~= nil then
		resolvedId, resolvedMap = active:ResolveVoteOption(optionId, mapId)
	end
	-- an unresolved request is refused below (NotVoting / NotAnOption / Disabled)
	local called, ok, reason = pcall(RotationService.SubmitVote, RotationService, player, resolvedId or optionId or mapId)
	if not called then
		log:Error("SubmitVote failed for %s: %s", player.Name, tostring(ok))
		ok, reason = false, "Failed"
	end
	if not ok then
		reportRefusal(player, "Rotation.VoteRejected", reason)
	end
	reply(player, "MapVote", { Ok = ok == true, Reason = reason, OptionId = resolvedId or optionId, MapId = mapId or resolvedMap })
end

--[[
	(map voting 2026-10-22, the lead for mv-match) RequestMapVote has one Net handler (one per message) and it is this
	service's, on every server. `delegate(player, payload)` (the validated payload) is asked first on every request and
	returns true when it took it (it answered the player itself: Notify MapVote, and reported refusals); false / an error
	(logged) leaves the request to the rotation. MatchmakingService.MatchVote sets it while an arcade vote server's
	receiver runs (a real match server or a Studio trip) and clears it (nil) when that stops.
]]
function RotationService:SetVoteDelegate(delegate: ((player: Player, payload: any) -> boolean)?)
	if delegate ~= nil and type(delegate) ~= "function" then
		error("RotationService:SetVoteDelegate: delegate must be a function or nil", 2)
	end
	voteDelegate = delegate
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

local function step()
	local active = machine
	if active == nil then
		return
	end
	local ok, problem = protect(active.Step, active)
	if not ok then
		log:Error("rotation step failed: %s", tostring(problem))
	end
end

--[[
	Studio only: a BindableFunction child of this module for dev tools and manual checks (execute_luau runs
	in its own VM, so it reaches the live rotation only through this):
		local bridge = game.ServerScriptService.Server.Services.RotationService.DevBridge
		bridge:Invoke("State")                                   -- Describe() + MatchService phase and teams
		bridge:Invoke("SetEnabled", { Enabled = false })          -- e.g. before the Perf "Stress" scenario
		bridge:Invoke("SetTestOverrides", { RoundDuration = 30 }) -- {} clears them
		bridge:Invoke("Deploy", { UserId = 123?, LoadoutIndex = 2? })   -- default: the first player
		bridge:Invoke("Vote", { UserId = 123?, MapId = "TidewaterPlaza" })
		-- (map voting 2026-10-22) an option id, or a MapId (the first option on that map); Fake = true with a UserId no
		-- player in the server has: a stand-in voter (ties / crowds in a one-player playtest; its ballot lasts the vote)
		bridge:Invoke("Vote", { UserId = 156?, OptionId = "TidewaterPlaza:TeamDeathmatch", Fake = true? })
		bridge:Invoke("EndRound", { Reason = "Dev"? })
		bridge:Invoke("BotStats", { Reset = true? })             -- BotService:GetStats() (tick budget)
		bridge:Invoke("Friends")                                 -- (Chat 47) FriendLinks: who came with / is friends with whom
		-- (Chat 47) a test friend for the next deploys (CombatantIds; a bot may stand in for a deployed friend):
		bridge:Invoke("SetTestOverrides", { NoRewards = true, Friends = { { playerId, botId } } })
]]
local function createDevBridge()
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.OnInvoke = function(command: string, options: any): any
		local opts: { [string]: any } = if type(options) == "table" then options else {}
		local function playerOf(): Player?
			if type(opts.UserId) == "number" then
				return Players:GetPlayerByUserId(opts.UserId)
			end
			return Players:GetPlayers()[1]
		end
		if command == "State" then
			return RotationService:Describe()
		elseif command == "SetEnabled" then
			RotationService:SetEnabled(opts.Enabled == true)
			return RotationService:Describe()
		elseif command == "SetTestOverrides" then
			RotationService:SetTestOverrides(if next(opts) ~= nil then opts :: any else nil)
			return RotationService:Describe()
		elseif command == "Deploy" then
			local player = playerOf()
			if player == nil then
				return { Ok = false, Reason = "NoPlayer" }
			end
			local ok, reason = RotationService:Deploy(player, opts.LoadoutIndex)
			return { Ok = ok, Reason = reason }
		elseif command == "Vote" then
			local voter: any = playerOf()
			local userId = opts.UserId
			if opts.Fake == true and type(userId) == "number" and Players:GetPlayerByUserId(userId) == nil then
				-- (map voting 2026-10-22) a stand-in voter (never a Player: nothing is sent to it, it never leaves)
				local fake = devVoters[userId]
				if fake == nil then
					fake = { UserId = userId, Name = "DevVoter" .. tostring(userId) }
					devVoters[userId] = fake
				end
				voter = fake
			end
			if voter == nil then
				return { Ok = false, Reason = "NoPlayer" }
			end
			local active = current("DevBridge")
			local optionId = if type(opts.OptionId) == "string" then opts.OptionId else nil
			local mapId = if type(opts.MapId) == "string" then opts.MapId else nil
			local resolved = active:ResolveVoteOption(optionId, mapId)
			local target = resolved or optionId or mapId
			if type(target) ~= "string" then
				return { Ok = false, Reason = "BadMap" }
			end
			local ok, reason = active:SubmitVote(voter, target)
			return { Ok = ok, Reason = reason, OptionId = resolved }
		elseif command == "EndRound" then
			return MatchService:EndMatch(if type(opts.Reason) == "string" then opts.Reason else "DevBridge")
		elseif command == "BotStats" then
			-- perf checks with the rotation running (WAVE_H §4.10): the bot tick's own measurements
			if opts.Reset == true then
				BotService:ResetStats()
			end
			return BotService:GetStats()
		elseif command == "Friends" then
			local links = friendLinks
			return if links ~= nil then links:Describe() else nil
		end
		error("RotationService DevBridge: unknown command " .. tostring(command), 2)
	end
	bridge.Parent = script
	table.insert(connections, bridge)
end

function RotationService:Init()
	local links = FriendLinks.new()
	friendLinks = links
	local active = RotationMachine.new(liveEnvironment())
	machine = active
	enablingAtBoot = rotationAtBoot()

	-- (Chat 47) what a joiner came with is read at its join; its friendship requests start then (background)
	table.insert(
		connections,
		Players.PlayerAdded:Connect(function(player: Player)
			links:AddPlayer(player)
		end)
	)

	Net.Server.SetValidator("RequestDeploy", RequestSchemas.Validators.RequestDeploy)
	table.insert(
		connections,
		Net.Server.On("RequestDeploy", function(player: Player, payload: any)
			RotationService:HandleDeployRequest(player, payload)
		end)
	)
	Net.Server.SetValidator("RequestMapVote", RequestSchemas.Validators.RequestMapVote)
	table.insert(
		connections,
		Net.Server.On("RequestMapVote", function(player: Player, payload: any)
			RotationService:HandleVoteRequest(player, payload)
		end)
	)

	-- Humans: the lobby (or, rotation off, the classic flow) from the moment their combatant exists.
	-- Connected in Init, before RespawnService's first spawn of a joiner can run (its Step).
	table.insert(
		connections,
		CharacterService.CombatantAdded:Connect(function(combatant: Combatant)
			local player = combatant.Player
			if combatant.Kind ~= "Player" or player == nil then
				return
			end
			if enablingAtBoot and not active:IsEnabled() then
				holdInLobby(player)
				setDeployed(player, false)
			else
				active:HandlePlayerAdded(player)
			end
		end)
	)
	table.insert(
		connections,
		CharacterService.CombatantRemoving:Connect(function(combatant: Combatant)
			active:HandleCombatantRemoved(combatant.Id, combatant.Player)
			task.defer(step) -- after MatchService took it off the roster: refill the teams
		end)
	)
	table.insert(
		connections,
		(CharacterService :: any).ClientReady:Connect(function(combatant: Combatant)
			local player = combatant.Player
			if player ~= nil then
				active:SendState(player)
			end
		end)
	)
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			humanSpawnedAt[player] = nil
			active:HandlePlayerRemoving(player)
			links:RemovePlayer(player)
		end)
	)
	table.insert(
		connections,
		(CharacterService :: any).CharacterSpawned:Connect(function(combatant: Combatant, _model: Model)
			local player = combatant.Player
			if player ~= nil then
				humanSpawnedAt[player] = os.clock()
			end
		end)
	)
	table.insert(
		connections,
		RespawnService.Respawned:Connect(function(combatant: Combatant)
			local player = combatant.Player
			if combatant.Kind == "Player" and player ~= nil then
				active:HandleRespawned(player)
			end
		end)
	)

	-- MatchService: phases (synchronous; a round never starts inside the handler: the deferred step does)
	-- and the round's start (bots join before the roster is built).
	table.insert(
		connections,
		MatchService.PhaseChanged:Connect(function(newPhase: string, oldPhase: string)
			active:HandleMatchPhase(newPhase, oldPhase)
			task.defer(step)
		end)
	)
	table.insert(
		connections,
		MatchService.MatchStarted:Connect(function(matchId: string, _settings: any)
			active:HandleMatchStarted(matchId)
		end)
	)
	table.insert(
		connections,
		MatchService.ParticipantLeft:Connect(function(info: any)
			active:HandleParticipantLeft(info)
		end)
	)
	-- (admin dashboard 2026-10-14) the round clock moved without a phase change (`time`, a pause / resume)
	for _, name in { Keys.MatchAttributes.MatchEndsAt, ROUND_CLOCK_PAUSED } do
		table.insert(
			connections,
			ReplicatedStorage:GetAttributeChangedSignal(name):Connect(function()
				local ok, problem = protect(active.HandleRoundClock, active)
				if not ok then
					log:Error("round clock update failed: %s", tostring(problem))
				end
			end)
		)
	end

	if RunService:IsStudio() then
		createDevBridge()
	end
end

function RotationService:Start()
	local active = current("Start")
	-- (Chat 47) players who joined before Init (Studio Play Solo) are known too; the friendship requests run in
	-- the background from now on
	local links = friendLinks
	if links ~= nil then
		for _, player in Players:GetPlayers() do
			links:AddPlayer(player)
		end
		links:Start()
	end
	-- Players already present (Studio Play Solo): out of the world before RespawnService's first Step.
	for _, combatant in CharacterService:GetCombatants() do
		local player = combatant.Player
		if combatant.Kind == "Player" and player ~= nil then
			if rotationAtBoot() then
				holdInLobby(player)
				setDeployed(player, false)
			else
				setDeployed(player, true)
			end
		end
	end
	if rotationAtBoot() then
		-- Right after the boot (every unit started): the first round starts at once.
		task.defer(function()
			local ok, problem = protect(active.Enable, active)
			enablingAtBoot = false
			if not ok then
				log:Error("rotation did not start: %s", tostring(problem))
			end
		end)
	end
	local accumulated = 0
	local interval = 1 / STEP_RATE
	table.insert(
		connections,
		RunService.Heartbeat:Connect(PerfProbe.Wrap("RotationService", function(dt: number)
			accumulated += dt
			if accumulated >= interval then
				accumulated = 0
				step()
			end
		end))
	)
end

function RotationService:Stop()
	local links = friendLinks
	if links ~= nil then
		links:Stop()
	end
	for _, connection in connections do
		if typeof(connection) == "Instance" then
			connection:Destroy()
		else
			connection:Disconnect()
		end
	end
	table.clear(connections)
end

------------------------------------------------------------------------------------------------
-- Public API (Documentation/WAVE_H.md §4.1)
------------------------------------------------------------------------------------------------

-- The rotation state for `player` (Deployed / Vote.MyVote per recipient); nil = the public view.
function RotationService:GetState(player: Player?): RotationState
	return current("GetState"):GetState(player)
end

--[[
	A map vote by `player` (one per player, changeable until the vote locks). Returns (true, nil) or
	(false, reason): Disabled, NotVoting, NotAnOption, BadMap.
	(map voting 2026-10-22) `optionId` is an offered option's Id ("<MapId>:<ModeId>" with RotationConfig.VoteModes; the
	MapId on the map-only path); RequestMapVote's { MapId } is resolved to one first (the first option on that map).
]]
function RotationService:SubmitVote(player: Player, optionId: string): (boolean, string?)
	if type(optionId) ~= "string" then
		return false, "BadMap"
	end
	return current("SubmitVote"):SubmitVote(player, optionId)
end

--[[
	Lobby SPAWN: `player` joins the running round (the team holding the most of its friends while that team has
	room for another human (Chat 47), else the team with fewer players; a bot makes room) and spawns.
	`loadoutIndex` (1-4) selects that loadout first once InventoryService supports it. Returns (true, nil) or
	(false, reason): Disabled, Loading, RoundOver, NoCombatant, AlreadyDeployed, NoTeam, BadLoadout, or a
	MatchService:AddParticipant reason.
]]
function RotationService:Deploy(player: Player, loadoutIndex: number?): (boolean, string?)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		error("RotationService:Deploy: player must be a Player", 2)
	end
	if loadoutIndex ~= nil and (type(loadoutIndex) ~= "number" or loadoutIndex % 1 ~= 0 or loadoutIndex < 1 or loadoutIndex > RequestSchemas.LoadoutCount) then
		return false, "BadLoadout"
	end
	return current("Deploy"):Deploy(player, loadoutIndex)
end

function RotationService:IsDeployed(player: Player): boolean
	return current("IsDeployed"):IsDeployed(player)
end

--[[
	Starts (true) or stops (false) the rotation. Off: the round ends at once without results (no
	rewards), rotation bots leave, MatchService is idle with its default roster policy and phase lengths,
	humans respawn in the classic flow (Deployed = true). On: a running match is abandoned, humans go to
	the lobby and a round starts at once. Specs drive MatchService directly while it is off.
]]
function RotationService:SetEnabled(on: boolean)
	if type(on) ~= "boolean" then
		error("RotationService:SetEnabled: on must be a boolean", 2)
	end
	local active = current("SetEnabled")
	if on then
		active:Enable()
	else
		active:Disable("Rotation off")
	end
end

function RotationService:IsEnabled(): boolean
	return current("IsEnabled"):IsEnabled()
end

-- MapIds that can host a round (RotationConfig.Maps that exist and host at least one of their modes).
function RotationService:GetCandidates(): { string }
	return current("GetCandidates"):GetCandidates()
end

-- The bots the rotation added (sorted CombatantIds).
function RotationService:GetBots(): { number }
	return current("GetBots"):GetBots()
end

--[[
	Tests / dev only: { RoundDuration?, ScoreLimit?, ResultsDuration?, VoteDuration?, MinTeamSize?,
	NoRewards?, Maps?, Phases?, Seed? } for the next rounds (nil clears). Live specs set NoRewards.
]]
function RotationService:SetTestOverrides(overrides: RotationMachine.TestOverrides?)
	current("SetTestOverrides"):SetTestOverrides(overrides)
end

-- (+, admin panel 2026-10-08) A copy of the current test overrides (SetTestOverrides replaces them all).
function RotationService:GetTestOverrides(): RotationMachine.TestOverrides
	return current("GetTestOverrides"):GetTestOverrides()
end

------------------------------------------------------------------------------------------------
-- (+, admin panel 2026-10-08, match helper) Admin round controls (reference/admin_panel PLAN §6)
------------------------------------------------------------------------------------------------

--[[
	The next round now: the running round closes (an open vote locks; humans back to the lobby; its bots leave),
	its match is abandoned (no results, no rewards) and the next round starts at once. Returns (true, nil) or
	(false, reason): Disabled, Busy, AbortFailed, Retrying. Not from inside a MatchService handler.
]]
function RotationService:StartNextRound(): (boolean, string?)
	return current("StartNextRound"):StartNextRound()
end

--[[
	Pins the next round's map and/or mode (`mapId` nil: any rotation map hosting `modeId`; both nil clears it),
	checked with GetCandidates and MapService:SupportsMode (through the candidates). Returns (true, nil) or (false,
	reason): Disabled, UnknownMap, MapCannotHostMode, UnknownMode.
]]
function RotationService:SetNextRound(mapId: string?, modeId: string?): (boolean, string?)
	return current("SetNextRound"):SetNextRound(mapId, modeId)
end

-- The pinned or chosen next round ({ MapId?, ModeId?, Pinned }), or nil.
function RotationService:GetNextRound(): { MapId: string?, ModeId: string?, Pinned: boolean }?
	return current("GetNextRound"):GetNextRound()
end

--[[
	The map vote now: on the results screen it opens at once ("Opened"), during the vote it locks at once
	("Locked"); MatchService's Results phase follows. Returns (true, "Opened" | "Locked") or (false, reason):
	Disabled, NotVoting.
]]
function RotationService:SkipVote(): (boolean, string?)
	return current("SkipVote"):SkipVote()
end

-- True while SuspendForTests holds the rotation paused (a DevBridge "RunTests" run): round commands wait.
function RotationService:IsSuspendedForTests(): boolean
	return testSuspensions > 0
end

--[[
	(+, admin dashboard 2026-10-14, match helper) Rounds on / off (the `rotation` command). Off: no new round starts on
	its own after the running one (its results and vote still run; humans then stay in the lobby); on: the next round
	starts within a Step. The running round is never touched, StartNextRound still starts one, and the switch is kept
	until it is turned back (round ends, test suspensions). ReplicatedStorage attribute RotationOff = not on.
	Not SetEnabled: that ends the running round at once and leaves the rotation for the classic flow.
]]
function RotationService:SetRoundsEnabled(on: boolean)
	if type(on) ~= "boolean" then
		error("RotationService:SetRoundsEnabled: on must be a boolean", 2)
	end
	current("SetRoundsEnabled"):SetRoundsEnabled(on)
	ReplicatedStorage:SetAttribute(ROTATION_OFF, not on)
	if on then
		task.defer(step) -- a rotation already waiting starts its next round now
	end
end

function RotationService:AreRoundsEnabled(): boolean
	return current("AreRoundsEnabled"):AreRoundsEnabled()
end

-- Diagnostics: the rotation's state, deployed players, rotation bots, overrides.
function RotationService:Describe(): { [string]: any }
	local described = current("Describe"):Describe()
	described.MatchPhase = MatchService:GetPhase()
	local teams: { [string]: { number } } = {}
	for teamId, members in MatchService:GetRoster() do
		local ids: { number } = {}
		for _, combatant in members do
			table.insert(ids, combatant.Id)
		end
		teams[tostring(teamId)] = ids
	end
	described.Teams = teams
	described.Looks = AvatarService:GetStagedLooks() -- (Chat 44) the prebuilt bot looks
	local links = friendLinks
	described.FriendLinks = if links ~= nil then links:GetStats() else nil -- (Chat 47) DevBridge "Friends": details
	return described
end

-- Yields until no human character is younger than CHARACTER_SETTLE seconds (at most `maxWait` seconds).
local function waitForCharactersToSettle(maxWait: number)
	local deadline = os.clock() + maxWait
	while true do
		local remaining = 0
		for player, at in humanSpawnedAt do
			if player.Character ~= nil then
				remaining = math.max(remaining, at + CHARACTER_SETTLE - os.clock())
			end
		end
		local left = deadline - os.clock()
		if remaining <= 0 or left <= 0 then
			return
		end
		task.wait(math.min(remaining, left))
	end
end

--[[
	Studio tests (the DevBridge "RunTests" command, Bootstrap): pauses the rotation for the run so every
	live spec finds MatchService idle with its default policy, the lobby map, no rotation bots and the
	humans spawned (waits up to SUSPEND_WAIT s for their characters, then lets them settle). Returns the
	function that restores the state from before (test overrides are cleared first; it lets fresh characters
	settle before the rotation takes them out again). Both yield.
]]
function RotationService:SuspendForTests(): () -> ()
	local active = current("SuspendForTests")
	local wasEnabled = active:IsEnabled()
	testSuspensions += 1 -- (admin panel 2026-10-08) IsSuspendedForTests until the restore below has run
	local paused, failure = pcall(function()
		active:Disable("Tests")
		if wasEnabled then
			local deadline = os.clock() + SUSPEND_WAIT
			while os.clock() < deadline do
				local waiting = false
				for _, combatant in CharacterService:GetCombatants() do
					if combatant.Kind == "Player" and CharacterService:GetRootPart(combatant.Id) == nil then
						waiting = true
						break
					end
				end
				if not waiting then
					break
				end
				task.wait(0.1)
			end
			waitForCharactersToSettle(CHARACTER_SETTLE)
		end
	end)
	if not paused then
		testSuspensions = math.max(0, testSuspensions - 1)
		error(failure, 0)
	end
	local restored = false
	return function()
		if restored then
			return
		end
		restored = true
		local ok, problem = pcall(function()
			active:SetTestOverrides(nil)
			if wasEnabled then
				waitForCharactersToSettle(CHARACTER_SETTLE)
				active:Enable()
			else
				active:Disable("Tests")
			end
		end)
		testSuspensions = math.max(0, testSuspensions - 1)
		if not ok then
			error(problem, 0)
		end
	end
end

return RotationService
