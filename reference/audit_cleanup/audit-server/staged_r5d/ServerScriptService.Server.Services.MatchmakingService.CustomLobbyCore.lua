--!strict
--[[
	CustomLobbyCore — custom / private lobbies ("rooms", Reference/INKWAVE_Systems.md §10.3-§10.4),
	with no Roblox services.

	* A lobby is identified by its 5-character room code (LobbyCodes); codes are unique among open
	  lobbies (CodeRegistry: this server in phase 1, every lobby server in phase 2).
	* The host (creator; on leave the oldest member) alone may change settings, assign other players'
	  teams, kick, start and close. Host rights are always re-derived from server state.
	* Settings are validated and clamped by SettingsRules; a settings change un-readies the guests.
	* Everyone picks a team (0 = AUTO); the host refuses a full team. Start requires every guest to
	  be ready (the host counts as ready), a roster that fits the mode, and with bots off at least
	  HumansOnlyMinPlayers humans with one per team; AUTO players go to the smaller team.
	* Start builds the MatchSettings (TeamAssignments = UserId -> TeamId, never ranked) and hands
	  them to the injected Launch (MatchService:StartMatch in phase 1). When that match ends the room
	  reopens with everyone un-readied (INKWAVE: back to the room).
	* Leavers are removed (host migrates); a disconnected member may rejoin within ReconnectGrace
	  and gets their team back. Failed code joins are rate limited (anti brute force).
	* Security (Chat 24B, Documentation/SECURITY.md §4): a kicked player cannot rejoin that lobby
	  ("Kicked", L3); a lobby cannot start again within SecurityConfig.Validation.Lobbies.StartCooldown
	  of its previous match ending ("StartCooldown", L2; phase 1 shares the server's only match with the
	  queue); a team the current mode does not have is a race with the host's mode change
	  ("TeamUnavailable", Info), not a forged payload (L3).
	Owner: Chat 21.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchTypes = require(ReplicatedStorage.Shared.Types.Match)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local RateLimiter = require(ReplicatedStorage.Shared.Utilities.RateLimiter)
local Validate = require(script.Parent.Parent.PartyService.SocialKit.Validate)
local Catalog = require(script.Parent.Catalog)
local CodeRegistry = require(script.Parent.CodeRegistry)
local LobbyCodes = require(script.Parent.LobbyCodes)
local SettingsRules = require(script.Parent.SettingsRules)

type MatchSettings = MatchTypes.MatchSettings
type CustomLobbyUpdated = NetTypes.CustomLobbyUpdated
type MatchFound = NetTypes.MatchFound
type PartyMemberPayload = NetTypes.PartyMember

export type Severity = "Info" | "Low" | "Medium" | "High"
export type Reporter = (player: Player?, category: string, severity: Severity, detail: string?) -> ()
export type CustomConfig = typeof(QueueConfig.Custom)

export type LobbyState = "Open" | "Starting" | "InMatch"

export type LobbyMember = {
	UserId: number,
	Player: Player,
	DisplayName: string,
	Ready: boolean,
	TeamId: number, -- 0 = AUTO
	JoinOrder: number,
}

export type Lobby = {
	Id: string, -- the room code
	HostUserId: number,
	Members: { LobbyMember }, -- join order: index 1 is the oldest member (next host)
	Settings: MatchSettings,
	State: LobbyState,
	MatchId: string?,
	CreatedAt: number,
	InMatchSince: number?,
	Kicked: { [number]: boolean }?, -- Chat 24B (L3): UserIds the host kicked (cannot rejoin this lobby)
	LastMatchEndedAt: number?, -- Chat 24B (L2): the start cooldown runs from here
	-- (audit 2026-11-13, round 4: server_match#36) when its code is next claimed again in the shared map
	-- (phase 2: RefreshCodes, on the tick); nil while that claim is in flight and after the shutdown's release
	CodeRefreshAt: number?,
}

-- Starts the match: (true, matchId, teleporting) or (false, reason).
export type LaunchFn = (lobby: Lobby, settings: MatchSettings, players: { Player }) -> (boolean, string?, boolean?)

export type Deps = {
	Now: () -> number,
	Rng: Random,
	Catalog: Catalog.Catalog,
	Codes: CodeRegistry.CodeRegistry,
	Publish: (player: Player, payload: CustomLobbyUpdated) -> (),
	Launch: LaunchFn,
	NotifyMatchFound: ((players: { Player }, payload: MatchFound) -> ())?,
	BeforeJoin: ((player: Player) -> ())?, -- e.g. cancel the player's queue search
	Created: ((lobbyId: string) -> ())?, -- e.g. claim the code globally (phase 2)
	Closed: ((lobbyId: string) -> ())?, -- e.g. release the code globally (phase 2)
	Config: CustomConfig?,
	Report: Reporter?,
	Changed: ((lobbyId: string) -> ())?,
	Log: Log.Logger?,
}

type ReconnectRecord = { LobbyId: string, TeamId: number, ExpiresAt: number }
type Rejection = { Category: string, Severity: Severity }

local ACTIONS = { "Create", "UpdateSettings", "AssignTeam", "Start", "Close", "Join", "Leave", "Kick" }
local MAX_PAYLOAD_KEYS = 8
local MAX_CODE_INPUT = 32
local MAX_TEAM_ID = 8

local REJECTIONS: { [string]: Rejection } = {
	InvalidPayload = { Category = "Lobby.Payload", Severity = "Medium" },
	UnknownAction = { Category = "Lobby.Payload", Severity = "Medium" },
	InvalidTarget = { Category = "Lobby.Payload", Severity = "Medium" },
	InvalidTeam = { Category = "Lobby.Payload", Severity = "Medium" },
	InvalidCode = { Category = "Lobby.Payload", Severity = "Low" },
	NotHost = { Category = "Lobby.NotHost", Severity = "Low" },
	TargetIsSelf = { Category = "Lobby.SelfTarget", Severity = "Low" },
	TooManyAttempts = { Category = "Lobby.CodeGuess", Severity = "Low" },
}
local DEFAULT_REJECTION: Rejection = { Category = "Lobby.Rejected", Severity = "Info" }

local CustomLobbyCore = {}
CustomLobbyCore.__index = CustomLobbyCore

-- (audit 2026-11-12, server_match#8) seconds between two rooms one player opens: every Create and Close claims or
-- releases the code across servers (about 3 MemoryStore calls), and the experience shares one MemoryStore budget
local CREATE_COOLDOWN = 5
-- (audit 2026-11-13, round 4: server_match#36) seconds between two claims of a living lobby's code in the
-- shared map (RefreshCodes, on MatchmakingService's tick); a claim lives CodeRegistry.CLAIM_TTL, a few of these
local CODE_REFRESH = 300
CustomLobbyCore.CODE_REFRESH = CODE_REFRESH
-- (audit 2026-11-13, round 4: server_match#36) seconds before a claim that met a MemoryStore "Error" is
-- tried again (not every tick: an outage would spend the experience's shared MemoryStore budget and log each second)
local CODE_RETRY = 15
CustomLobbyCore.CODE_RETRY = CODE_RETRY

type CustomLobbyCoreData = {
	_now: () -> number,
	_rng: Random,
	_catalog: Catalog.Catalog,
	_codes: CodeRegistry.CodeRegistry,
	_publish: (player: Player, payload: CustomLobbyUpdated) -> (),
	_launch: LaunchFn,
	_notifyMatchFound: ((players: { Player }, payload: MatchFound) -> ())?,
	_beforeJoin: ((player: Player) -> ())?,
	_created: ((lobbyId: string) -> ())?,
	_closed: ((lobbyId: string) -> ())?,
	_config: CustomConfig,
	_report: Reporter?,
	_changed: ((lobbyId: string) -> ())?,
	_log: Log.Logger,
	_codeOptions: LobbyCodes.Options,
	_lobbies: { [string]: Lobby },
	_lobbyOf: { [number]: string },
	_reconnect: { [number]: ReconnectRecord },
	_lastCreate: { [number]: number }, -- (audit 2026-11-12, server_match#8) UserId -> when they last opened a room
	_attempts: RateLimiter.RateLimiter,
	_attemptsLeft: { [number]: boolean }, -- (audit 2026-11-13, round 4: shared#33) players who left with a bucket not yet full
	_joinCounter: number,
}

export type CustomLobbyCore = typeof(setmetatable({} :: CustomLobbyCoreData, CustomLobbyCore))

local EMPTY_UPDATE: CustomLobbyUpdated = table.freeze({
	LobbyId = nil,
	HostUserId = nil,
	Settings = nil,
	Members = table.freeze({}),
	Teams = nil,
}) :: any

function CustomLobbyCore.new(deps: Deps): CustomLobbyCore
	assert(type(deps) == "table", "CustomLobbyCore.new: deps table required")
	assert(type(deps.Now) == "function", "CustomLobbyCore.new: deps.Now required")
	assert(typeof(deps.Rng) == "Random", "CustomLobbyCore.new: deps.Rng (Random) required")
	assert(type(deps.Catalog) == "table", "CustomLobbyCore.new: deps.Catalog required")
	assert(type(deps.Codes) == "table", "CustomLobbyCore.new: deps.Codes required")
	assert(type(deps.Publish) == "function", "CustomLobbyCore.new: deps.Publish required")
	assert(type(deps.Launch) == "function", "CustomLobbyCore.new: deps.Launch required")
	local config: CustomConfig = deps.Config or QueueConfig.Custom
	local self: CustomLobbyCoreData = {
		_now = deps.Now,
		_rng = deps.Rng,
		_catalog = deps.Catalog,
		_codes = deps.Codes,
		_publish = deps.Publish,
		_launch = deps.Launch,
		_notifyMatchFound = deps.NotifyMatchFound,
		_beforeJoin = deps.BeforeJoin,
		_created = deps.Created,
		_closed = deps.Closed,
		_config = config,
		_report = deps.Report,
		_changed = deps.Changed,
		_log = deps.Log or Log.new("CustomLobbyCore"),
		_codeOptions = { Alphabet = config.CodeAlphabet, Length = config.CodeLength, Attempts = config.CodeAttempts },
		_lobbies = {},
		_lobbyOf = {},
		_reconnect = {},
		_lastCreate = {},
		_attempts = RateLimiter.new(config.JoinAttemptBurst, config.JoinAttemptRefillPerSecond, deps.Now),
		_attemptsLeft = {}, -- (audit 2026-11-13, round 4: shared#33)
		_joinCounter = 0,
	}
	return setmetatable(self, CustomLobbyCore)
end

------------------------------------------------------------------------------------------------
-- Internal helpers
------------------------------------------------------------------------------------------------

local function findMember(lobby: Lobby, userId: number): (LobbyMember?, number?)
	for index, member in lobby.Members do
		if member.UserId == userId then
			return member, index
		end
	end
	return nil, nil
end

local function playersOf(lobby: Lobby): { Player }
	local players: { Player } = {}
	for _, member in lobby.Members do
		table.insert(players, member.Player)
	end
	return players
end

function CustomLobbyCore._notifyChanged(self: CustomLobbyCore, lobbyId: string)
	local changed = self._changed
	if changed then
		changed(lobbyId)
	end
end

function CustomLobbyCore._publishLobby(self: CustomLobbyCore, lobby: Lobby)
	local payload = self:BuildUpdate(lobby)
	for _, member in lobby.Members do
		self._publish(member.Player, payload)
	end
end

function CustomLobbyCore._newMember(self: CustomLobbyCore, player: Player, teamId: number): LobbyMember
	self._joinCounter += 1
	return {
		UserId = player.UserId,
		Player = player,
		DisplayName = player.DisplayName,
		Ready = false,
		TeamId = teamId,
		JoinOrder = self._joinCounter,
	}
end

function CustomLobbyCore._lobbyOfUser(self: CustomLobbyCore, userId: number): Lobby?
	local lobbyId = self._lobbyOf[userId]
	return if lobbyId then self._lobbies[lobbyId] else nil
end

function CustomLobbyCore._generateCode(self: CustomLobbyCore): string?
	local code = LobbyCodes.Generate(self._rng, function(candidate: string): boolean
		return self._lobbies[candidate] ~= nil or self._codes:IsTaken(candidate)
	end, self._codeOptions)
	if code == nil or not self._codes:Reserve(code) then
		return nil
	end
	return code
end

function CustomLobbyCore._close(self: CustomLobbyCore, lobby: Lobby)
	if self._lobbies[lobby.Id] ~= lobby then
		return
	end
	self._lobbies[lobby.Id] = nil
	for _, member in lobby.Members do
		if self._lobbyOf[member.UserId] == lobby.Id then
			self._lobbyOf[member.UserId] = nil
		end
		self._publish(member.Player, EMPTY_UPDATE)
	end
	table.clear(lobby.Members)
	self._codes:Release(lobby.Id)
	local closed = self._closed
	if closed then
		closed(lobby.Id)
	end
	self:_notifyChanged(lobby.Id)
end

-- Removes a member; the oldest remaining member becomes host; an empty lobby closes.
function CustomLobbyCore._removeMember(self: CustomLobbyCore, lobby: Lobby, userId: number)
	local _, index = findMember(lobby, userId)
	if index == nil then
		return
	end
	table.remove(lobby.Members, index)
	if self._lobbyOf[userId] == lobby.Id then
		self._lobbyOf[userId] = nil
	end
	if #lobby.Members == 0 then
		self:_close(lobby)
		return
	end
	if lobby.HostUserId == userId then
		lobby.HostUserId = lobby.Members[1].UserId
	end
	self:_publishLobby(lobby)
	self:_notifyChanged(lobby.Id)
end

-- After a mode change: drop team picks the new mode cannot honour (they become AUTO).
function CustomLobbyCore._normalizeTeams(self: CustomLobbyCore, lobby: Lobby)
	local limits = self._catalog.GetModeLimits(lobby.Settings.ModeId)
	local teamCount = if limits then limits.TeamCount else 0
	local perTeam = if limits then limits.MaxPerTeam else 0
	local counts: { [number]: number } = {}
	for _, member in lobby.Members do
		local teamId = member.TeamId
		if teamId > teamCount then
			member.TeamId = 0
		elseif teamId > 0 then
			local count = (counts[teamId] or 0) + 1
			if count > perTeam then
				member.TeamId = 0
			else
				counts[teamId] = count
			end
		end
	end
end

function CustomLobbyCore._reject(self: CustomLobbyCore, player: Player, action: string, reason: string?)
	local why = reason or "Rejected"
	local rejection = REJECTIONS[why] or DEFAULT_REJECTION
	local report = self._report
	if report then
		report(player, rejection.Category, rejection.Severity, action .. ": " .. why)
	end
	self:PublishTo(player)
end

function CustomLobbyCore._reportSettings(self: CustomLobbyCore, player: Player, rejected: { string })
	local report = self._report
	if report and #rejected > 0 then
		report(player, "Lobby.Settings", "Low", "rejected fields: " .. table.concat(rejected, ","))
	end
end

------------------------------------------------------------------------------------------------
-- Actions (server API)
------------------------------------------------------------------------------------------------

--[[
	Creates a lobby hosted by `host`. `patch` (optional, untrusted) is applied over the defaults.
	Returns (code, nil, rejectedFields) or (nil, reason).
]]
function CustomLobbyCore.Create(self: CustomLobbyCore, host: Player, patch: any?): (string?, string?, { string }?)
	if self._lobbyOf[host.UserId] ~= nil then
		return nil, "AlreadyInLobby", nil
	end
	-- (audit 2026-11-12, server_match#8) Create / Close spam can't burn the shared MemoryStore budget (a local code
	-- registry costs nothing: no cooldown there)
	local lastCreate = self._lastCreate[host.UserId]
	if self._codes.Kind == "MemoryStore" and lastCreate ~= nil and self._now() - lastCreate < CREATE_COOLDOWN then
		return nil, "CreateCooldown", nil
	end
	local code = self:_generateCode()
	if code == nil then
		return nil, "NoCodeAvailable", nil
	end
	local settings = SettingsRules.Defaults(self._catalog, self._config)
	local rejected: { string } = {}
	if patch ~= nil then
		settings, rejected = SettingsRules.Apply(settings, patch, self._catalog, self._config)
	end
	local beforeJoin = self._beforeJoin
	if beforeJoin then
		beforeJoin(host)
	end
	local lobby: Lobby = {
		Id = code,
		HostUserId = host.UserId,
		Members = { self:_newMember(host, 0) },
		Settings = settings,
		State = "Open",
		MatchId = nil,
		CreatedAt = self._now(),
		InMatchSince = nil,
		-- (audit 2026-11-13, round 4: server_match#36) the Created hook makes the first claim
		CodeRefreshAt = self._now() + CODE_REFRESH,
	}
	self._lobbies[code] = lobby
	self._lobbyOf[host.UserId] = code
	self._lastCreate[host.UserId] = self._now()
	self:_publishLobby(lobby)
	self:_notifyChanged(code)
	local created = self._created
	if created then
		created(code)
	end
	return code, nil, rejected
end

-- Joins by room code (any case, spaces/dashes ignored).
function CustomLobbyCore.Join(self: CustomLobbyCore, player: Player, rawCode: any): (boolean, string?)
	local userId = player.UserId
	if self._lobbyOf[userId] ~= nil then
		return false, "AlreadyInLobby"
	end
	if self._attempts:GetTokens(userId) < 1 then
		return false, "TooManyAttempts"
	end
	local code = LobbyCodes.Normalize(rawCode, self._codeOptions)
	if code == nil then
		self._attempts:Consume(userId)
		return false, "InvalidCode"
	end
	local lobby = self._lobbies[code]
	if lobby == nil then
		self._attempts:Consume(userId)
		return false, "RoomNotFound"
	end
	local kicked = lobby.Kicked
	if kicked ~= nil and kicked[userId] == true then
		return false, "Kicked" -- Chat 24B (L3)
	end
	if lobby.State ~= "Open" then
		return false, "MatchInProgress"
	end
	if #lobby.Members >= self._config.MaxPlayers then
		return false, "RoomFull"
	end
	local beforeJoin = self._beforeJoin
	if beforeJoin then
		beforeJoin(player)
	end
	table.insert(lobby.Members, self:_newMember(player, 0))
	self._lobbyOf[userId] = code
	self:_publishLobby(lobby)
	self:_notifyChanged(code)
	return true, nil
end

function CustomLobbyCore.Leave(self: CustomLobbyCore, player: Player): (boolean, string?)
	local lobby = self:_lobbyOfUser(player.UserId)
	if lobby == nil then
		return false, "NotInLobby"
	end
	self._reconnect[player.UserId] = nil
	self:_removeMember(lobby, player.UserId)
	self._publish(player, EMPTY_UPDATE)
	return true, nil
end

function CustomLobbyCore.Kick(self: CustomLobbyCore, host: Player, targetUserId: number): (boolean, string?)
	if not Validate.isUserId(targetUserId) then
		return false, "InvalidTarget"
	end
	local lobby = self:_lobbyOfUser(host.UserId)
	if lobby == nil then
		return false, "NotInLobby"
	end
	if lobby.HostUserId ~= host.UserId then
		return false, "NotHost"
	end
	if targetUserId == host.UserId then
		return false, "TargetIsSelf"
	end
	if lobby.State == "Starting" then
		return false, "MatchInProgress" -- (audit 2026-11-12, server_match#9) the launch already took the player list
	end
	local target = findMember(lobby, targetUserId)
	if target == nil then
		return false, "TargetNotMember"
	end
	local kicked = target.Player
	self._reconnect[targetUserId] = nil
	-- Chat 24B (L3): a kicked player stays out of this lobby (no rejoin by code).
	local list = lobby.Kicked or {}
	list[targetUserId] = true
	lobby.Kicked = list
	self:_removeMember(lobby, targetUserId)
	self._publish(kicked, EMPTY_UPDATE)
	return true, nil
end

--[[
	Host only. Returns (ok, reason, rejectedFields); accepted fields apply even when others are
	rejected.
]]
function CustomLobbyCore.UpdateSettings(self: CustomLobbyCore, host: Player, patch: any): (boolean, string?, { string })
	local lobby = self:_lobbyOfUser(host.UserId)
	if lobby == nil then
		return false, "NotInLobby", {}
	end
	if lobby.HostUserId ~= host.UserId then
		return false, "NotHost", {}
	end
	if lobby.State ~= "Open" then
		return false, "MatchInProgress", {}
	end
	local settings, rejected = SettingsRules.Apply(lobby.Settings, patch, self._catalog, self._config)
	if not SettingsRules.Equal(settings, lobby.Settings) then
		local modeChanged = settings.ModeId ~= lobby.Settings.ModeId
		lobby.Settings = settings
		if modeChanged then
			self:_normalizeTeams(lobby)
		end
		for _, member in lobby.Members do
			if member.UserId ~= lobby.HostUserId then
				member.Ready = false -- guests confirm the new settings again
			end
		end
		self:_publishLobby(lobby)
		self:_notifyChanged(lobby.Id)
	end
	return true, nil, rejected
end

--[[
	TeamId 0 = AUTO, 1..TeamCount = a team. Players pick their own team; only the host may move
	someone else. A full team is refused.
]]
function CustomLobbyCore.AssignTeam(self: CustomLobbyCore, requester: Player, targetUserId: number?, teamId: number): (boolean, string?)
	local lobby = self:_lobbyOfUser(requester.UserId)
	if lobby == nil then
		return false, "NotInLobby"
	end
	if lobby.State ~= "Open" then
		return false, "MatchInProgress"
	end
	local target = targetUserId or requester.UserId
	if not Validate.isUserId(target) then
		return false, "InvalidTarget"
	end
	if target ~= requester.UserId and lobby.HostUserId ~= requester.UserId then
		return false, "NotHost"
	end
	local member = findMember(lobby, target)
	if member == nil then
		return false, "TargetNotMember"
	end
	local limits = self._catalog.GetModeLimits(lobby.Settings.ModeId)
	if limits == nil then
		return false, "ModeUnavailable"
	end
	if not Validate.isInteger(teamId) or teamId < 0 then
		return false, "InvalidTeam"
	end
	if teamId > limits.TeamCount then
		-- Chat 24B (L3): a team the current mode does not have: a race with the host's mode change.
		return false, "TeamUnavailable"
	end
	if teamId > 0 and member.TeamId ~= teamId then
		local count = 0
		for _, other in lobby.Members do
			if other.TeamId == teamId then
				count += 1
			end
		end
		if count >= limits.MaxPerTeam then
			return false, "TeamFull"
		end
	end
	if member.TeamId ~= teamId then
		member.TeamId = teamId
		self:_publishLobby(lobby)
		self:_notifyChanged(lobby.Id)
	end
	return true, nil
end

function CustomLobbyCore.SetReady(self: CustomLobbyCore, player: Player, ready: boolean): (boolean, string?)
	if type(ready) ~= "boolean" then
		return false, "InvalidPayload"
	end
	local lobby = self:_lobbyOfUser(player.UserId)
	if lobby == nil then
		return false, "NotInLobby"
	end
	if lobby.State ~= "Open" then
		return false, "MatchInProgress"
	end
	local member = findMember(lobby, player.UserId) :: LobbyMember
	if member.Ready ~= ready then
		member.Ready = ready
		self:_publishLobby(lobby)
		self:_notifyChanged(lobby.Id)
	end
	return true, nil
end

--[[
	UserId -> TeamId for the current roster: explicit picks first (join order, overflow becomes
	AUTO), then AUTO players to the team with the fewest players (ties: lower TeamId). Free-for-all:
	everyone 0. (nil, reason) when the roster does not fit the mode.
]]
function CustomLobbyCore.ResolveTeams(self: CustomLobbyCore, lobby: Lobby): ({ [number]: number }?, string?)
	local limits = self._catalog.GetModeLimits(lobby.Settings.ModeId)
	if limits == nil then
		return nil, "ModeUnavailable"
	end
	local assignments: { [number]: number } = {}
	if limits.TeamCount == 0 then
		if #lobby.Members > limits.MaxPlayers then
			return nil, "TooManyPlayers"
		end
		for _, member in lobby.Members do
			assignments[member.UserId] = 0
		end
		return assignments, nil
	end
	if #lobby.Members > limits.TeamCount * limits.MaxPerTeam then
		return nil, "TooManyPlayers"
	end
	local counts: { number } = table.create(limits.TeamCount, 0)
	local autos: { LobbyMember } = {}
	for _, member in lobby.Members do
		local teamId = member.TeamId
		if teamId >= 1 and teamId <= limits.TeamCount and counts[teamId] < limits.MaxPerTeam then
			counts[teamId] += 1
			assignments[member.UserId] = teamId
		else
			table.insert(autos, member)
		end
	end
	for _, member in autos do
		local best = 0
		for teamId = 1, limits.TeamCount do
			if counts[teamId] < limits.MaxPerTeam and (best == 0 or counts[teamId] < counts[best]) then
				best = teamId
			end
		end
		if best == 0 then
			return nil, "TooManyPlayers"
		end
		counts[best] += 1
		assignments[member.UserId] = best
	end
	return assignments, nil
end

--[[
	The MatchSettings a Start would launch with, or (nil, reason) if the lobby cannot start.
]]
function CustomLobbyCore.BuildMatchSettings(self: CustomLobbyCore, lobby: Lobby): (MatchSettings?, string?)
	for _, member in lobby.Members do
		if member.UserId ~= lobby.HostUserId and not member.Ready then
			return nil, "NotAllReady"
		end
	end
	local assignments, reason = self:ResolveTeams(lobby)
	if assignments == nil then
		return nil, reason
	end
	local limits = self._catalog.GetModeLimits(lobby.Settings.ModeId)
	if limits == nil then
		return nil, "ModeUnavailable"
	end
	if not lobby.Settings.BotFill then
		if #lobby.Members < self._config.HumansOnlyMinPlayers then
			return nil, "NotEnoughPlayers"
		end
		if limits.TeamCount > 0 then
			for teamId = 1, limits.TeamCount do
				local found = false
				for _, assigned in assignments do
					if assigned == teamId then
						found = true
						break
					end
				end
				if not found then
					return nil, "NeedPlayersOnEveryTeam"
				end
			end
		end
	end
	if not self._catalog.IsModeAllowed(lobby.Settings.ModeId) then
		return nil, "ModeUnavailable"
	end
	if table.find(self._catalog.GetMapsForMode(lobby.Settings.ModeId), lobby.Settings.MapId) == nil then
		return nil, "MapUnavailable"
	end
	local settings = SettingsRules.Copy(lobby.Settings)
	-- Free-for-all takes no team map (ModeService rejects it); the roster is the room itself.
	settings.TeamAssignments = if limits.TeamCount > 0 then assignments else nil
	settings.Ranked = false
	settings.BotFill = lobby.Settings.BotFill == true
	local valid, problem = self._catalog.ValidateSettings(settings)
	if not valid then
		self._log:Warn("lobby %s settings refused: %s", lobby.Id, tostring(problem))
		return nil, "InvalidSettings"
	end
	return settings, nil
end

--[[
	Host only. Launches the match; on success the lobby is InMatch until OnMatchEnded.
	Returns (true, matchId) or (false, reason). May yield in phase 2 (reserved servers).
]]
function CustomLobbyCore.Start(self: CustomLobbyCore, host: Player): (boolean, string?)
	local lobby = self:_lobbyOfUser(host.UserId)
	if lobby == nil then
		return false, "NotInLobby"
	end
	if lobby.HostUserId ~= host.UserId then
		return false, "NotHost"
	end
	if lobby.State ~= "Open" then
		return false, "MatchInProgress"
	end
	-- Chat 24B (L2): not again right after this lobby's previous match (phase 1: one match per server).
	local ended = lobby.LastMatchEndedAt
	if ended ~= nil and self._now() - ended < SecurityConfig.Validation.Lobbies.StartCooldown then
		return false, "StartCooldown"
	end
	local settings, reason = self:BuildMatchSettings(lobby)
	if settings == nil then
		return false, reason
	end
	local players = playersOf(lobby)
	lobby.State = "Starting"
	local ok, result, teleporting = self._launch(lobby, settings, players)
	if self._lobbies[lobby.Id] ~= lobby then
		return ok, result -- everyone left while the launch yielded
	end
	if not ok or result == nil then
		lobby.State = "Open"
		self:_publishLobby(lobby)
		return false, result or "LaunchFailed"
	end
	local matchId = result :: string
	lobby.State = "InMatch"
	lobby.MatchId = matchId
	lobby.InMatchSince = self._now()
	for _, member in lobby.Members do
		member.Ready = false
	end
	local notify = self._notifyMatchFound
	if notify then
		notify(playersOf(lobby), {
			MatchId = matchId,
			ModeId = settings.ModeId,
			MapId = settings.MapId,
			Teleporting = teleporting == true,
		})
	end
	self:_publishLobby(lobby)
	self:_notifyChanged(lobby.Id)
	return true, matchId
end

function CustomLobbyCore.Close(self: CustomLobbyCore, host: Player): (boolean, string?)
	local lobby = self:_lobbyOfUser(host.UserId)
	if lobby == nil then
		return false, "NotInLobby"
	end
	if lobby.HostUserId ~= host.UserId then
		return false, "NotHost"
	end
	for _, member in lobby.Members do
		self._reconnect[member.UserId] = nil
	end
	self:_close(lobby)
	return true, nil
end

-- The lobby's match ended: back to the room, everyone un-readied. True if a lobby reopened.
function CustomLobbyCore.OnMatchEnded(self: CustomLobbyCore, matchId: string?): boolean
	if matchId == nil then
		return false
	end
	for _, lobby in self._lobbies do
		if lobby.MatchId == matchId then
			lobby.State = "Open"
			lobby.MatchId = nil
			lobby.InMatchSince = nil
			lobby.LastMatchEndedAt = self._now() -- Chat 24B (L2): the start cooldown
			for _, member in lobby.Members do
				member.Ready = false
			end
			self:_publishLobby(lobby)
			self:_notifyChanged(lobby.Id)
			return true
		end
	end
	return false
end

--[[
	Safety net: reopens lobbies whose match has clearly ended without a MatchEnded event
	(`isIdle()` true for longer than `grace` seconds after the start). Returns reopened match ids.
]]
function CustomLobbyCore.ReopenStale(self: CustomLobbyCore, isIdle: () -> boolean, grace: number): { string }
	local reopened: { string } = {}
	local now = self._now()
	local stale: { string } = {}
	for _, lobby in self._lobbies do
		local since = lobby.InMatchSince
		if lobby.State == "InMatch" and lobby.MatchId ~= nil and since ~= nil and now - since >= grace then
			table.insert(stale, lobby.MatchId :: string)
		end
	end
	if #stale > 0 and isIdle() then
		for _, matchId in stale do
			if self:OnMatchEnded(matchId) then
				table.insert(reopened, matchId)
			end
		end
	end
	return reopened
end

--[[
	Phase 2: the code turned out to be taken on another server. Moves the lobby to a new code and
	tells its members. Returns the new code (nil if none could be generated).
]]
function CustomLobbyCore.Rename(self: CustomLobbyCore, lobbyId: string): string?
	local lobby = self._lobbies[lobbyId]
	if lobby == nil then
		return nil
	end
	local code = self:_generateCode()
	if code == nil then
		return nil
	end
	self._lobbies[lobbyId] = nil
	self._codes:Release(lobbyId)
	lobby.Id = code
	self._lobbies[code] = lobby
	for _, member in lobby.Members do
		self._lobbyOf[member.UserId] = code
	end
	for _, record in self._reconnect do
		if record.LobbyId == lobbyId then
			record.LobbyId = code
		end
	end
	self:_publishLobby(lobby)
	self:_notifyChanged(lobbyId)
	self:_notifyChanged(code)
	return code
end

--[[
	Phase 2 (YIELDS): claims the lobby's code in the shared registry; on a collision with another
	server the lobby is renamed and the new code is claimed, up to `attempts` times. Returns the
	code the lobby ended up with, or nil (lobby gone / no code could be claimed). A lobby that
	closed while the claim was in flight releases the claim again.
]]
function CustomLobbyCore.ConfirmCodeAsync(self: CustomLobbyCore, lobbyId: string, attempts: number?): string?
	local code = lobbyId
	for _ = 1, attempts or 3 do
		if self._lobbies[code] == nil then
			return nil
		end
		-- (audit 2026-11-13, Lows: server_match#36) a MemoryStore "Error" is no collision: the lobby keeps its code
		-- (unique on this server, unconfirmed across servers; CodeRegistry logged it); only "Taken" renames
		if self._codes:ClaimAsync(code) ~= "Taken" then
			if self._lobbies[code] == nil then
				self._codes:ReleaseAsync(code)
				return nil
			end
			return code
		end
		local renamed = self:Rename(code)
		if renamed == nil then
			return nil
		end
		code = renamed
	end
	self._log:Warn("could not claim a global code for lobby %s", code)
	return nil
end

--[[
	(audit 2026-11-13, round 4: server_match#36) Phase 2, on MatchmakingService's tick: claims each living
	lobby's code in the shared map again once its CodeRefreshAt is due (every CODE_REFRESH s), so the claim
	(CodeRegistry.CLAIM_TTL) lasts while the lobby lives. Never renames a lobby: a "Taken" (another server holds the
	code: our claim had lapsed) is logged and the lobby keeps its code; an "Error" is tried again CODE_RETRY s later.
	One claim per lobby at a time, spawned (the tick never waits for MemoryStore); a lobby that closed while its claim
	was in flight releases the claim again, as ConfirmCodeAsync does. A local registry: nothing to do. Returns the
	codes whose claim it started.
]]
function CustomLobbyCore.RefreshCodes(self: CustomLobbyCore): { string }
	local started: { string } = {}
	if self._codes.Kind ~= "MemoryStore" then
		return started
	end
	local now = self._now()
	for code, lobby in self._lobbies do
		local due = lobby.CodeRefreshAt
		if due ~= nil and now >= due then
			lobby.CodeRefreshAt = nil -- in flight: set again when the claim answers
			table.insert(started, code)
			task.spawn(function()
				local outcome = self._codes:ClaimAsync(code)
				if outcome == "Claimed" and self._lobbies[code] == nil then
					self._codes:ReleaseAsync(code) -- the lobby closed meanwhile: its own release may have landed first
				end
				if self._lobbies[lobby.Id] ~= lobby then
					return -- closed: nothing left to refresh
				end
				if outcome == "Taken" and lobby.Id == code then
					-- another server holds the code (our claim had lapsed): logged, never renamed
					self._log:Warn("lobby %s keeps its code: another server holds its claim", code)
				end
				lobby.CodeRefreshAt = if outcome == "Error" then self._now() + CODE_RETRY else self._now() + CODE_REFRESH
			end)
		end
	end
	return started
end

--[[
	(audit 2026-11-13, round 4: server_match#36) Phase 2, at shutdown (MatchmakingService:Stop): releases
	every living lobby's code claim in the shared map now (a closing server's claims stayed 12 h) and stops their
	refresh. Spawned, one per code like the Closed hook's release, so no other service's Stop (DataService's saves)
	waits for MemoryStore; a release that does not finish lapses within CodeRegistry.CLAIM_TTL. The lobbies end with
	the server. A local registry: nothing to do. Returns the codes released.
]]
function CustomLobbyCore.ReleaseCodes(self: CustomLobbyCore): { string }
	local released: { string } = {}
	if self._codes.Kind ~= "MemoryStore" then
		return released
	end
	for code, lobby in self._lobbies do
		lobby.CodeRefreshAt = nil
		table.insert(released, code)
		task.spawn(self._codes.ReleaseAsync, self._codes, code)
	end
	return released
end

------------------------------------------------------------------------------------------------
-- Disconnect / reconnect
------------------------------------------------------------------------------------------------

-- (audit 2026-11-13, round 4: shared#33) a leave no longer refills the player's bucket (a rejoin used to reset it): it refills by time;
-- the buckets of players who left are dropped once full again (a full bucket and a forgotten one answer the same),
-- checked at every leave
local function keepBucketAfterLeave(limiter: RateLimiter.RateLimiter, left: { [number]: boolean }, userId: number)
	left[userId] = true
	for id in left do
		if limiter:GetTokens(id) >= limiter.Burst then
			limiter:Reset(id)
			left[id] = nil
		end
	end
end

function CustomLobbyCore.RemovePlayer(self: CustomLobbyCore, player: Player)
	local userId = player.UserId
	local lobby = self:_lobbyOfUser(userId)
	if lobby then
		local member = findMember(lobby, userId)
		local teamId = if member then member.TeamId else 0
		self:_removeMember(lobby, userId)
		if self._lobbies[lobby.Id] == lobby then
			self._reconnect[userId] = {
				LobbyId = lobby.Id,
				TeamId = teamId,
				ExpiresAt = self._now() + self._config.ReconnectGrace,
			}
		end
	end
	-- (audit 2026-11-13, round 4: shared#33) QueueConfig.Custom.KeepJoinAttemptsOnLeave (false = the old reset on leave)
	if self._config.KeepJoinAttemptsOnLeave == true then
		keepBucketAfterLeave(self._attempts, self._attemptsLeft, userId)
	else
		self._attempts:Reset(userId)
	end
	self._lastCreate[userId] = nil
end

-- Returns true when the player was put back into the lobby they dropped from.
function CustomLobbyCore.RestorePlayer(self: CustomLobbyCore, player: Player): boolean
	local record = self._reconnect[player.UserId]
	if record == nil then
		return false
	end
	self._reconnect[player.UserId] = nil
	if record.ExpiresAt <= self._now() or self._lobbyOf[player.UserId] ~= nil then
		return false
	end
	local lobby = self._lobbies[record.LobbyId]
	if lobby == nil or lobby.State == "Starting" or #lobby.Members >= self._config.MaxPlayers then
		return false
	end
	local limits = self._catalog.GetModeLimits(lobby.Settings.ModeId)
	local teamId = record.TeamId
	if limits == nil or teamId > limits.TeamCount then
		teamId = 0
	end
	table.insert(lobby.Members, self:_newMember(player, teamId))
	self._lobbyOf[player.UserId] = lobby.Id
	self:_normalizeTeams(lobby)
	self:_publishLobby(lobby)
	self:_notifyChanged(lobby.Id)
	return true
end

function CustomLobbyCore.Sweep(self: CustomLobbyCore)
	local now = self._now()
	for userId, record in self._reconnect do
		if record.ExpiresAt <= now then
			self._reconnect[userId] = nil
		end
	end
end

------------------------------------------------------------------------------------------------
-- Client entry point
------------------------------------------------------------------------------------------------

--[[
	RequestCustomLobbyAction handler body (Types/Net.CustomLobbyActionRequest, untrusted).
	"Join" / "Leave" / "Kick" with a `Code` field are the requested extension of that type
	(handoff: REQUESTED INTERFACE CHANGES); clients on the frozen type never send them.
]]
function CustomLobbyCore.HandleAction(self: CustomLobbyCore, player: Player, payload: any): (boolean, string?)
	if type(payload) ~= "table" or Validate.countKeys(payload, MAX_PAYLOAD_KEYS) == nil then
		self:_reject(player, "?", "InvalidPayload")
		return false, "InvalidPayload"
	end
	local action = payload.Action
	if not Validate.isOneOf(action, ACTIONS) then
		self:_reject(player, "?", "UnknownAction")
		return false, "UnknownAction"
	end
	local targetUserId = payload.TargetUserId
	if targetUserId ~= nil and not Validate.isUserId(targetUserId) then
		self:_reject(player, action, "InvalidTarget")
		return false, "InvalidTarget"
	end
	local teamId = payload.TeamId
	if teamId ~= nil and (not Validate.isInteger(teamId) or teamId < 0 or teamId > MAX_TEAM_ID) then
		self:_reject(player, action, "InvalidTeam")
		return false, "InvalidTeam"
	end
	local code = payload.Code
	if code ~= nil and (type(code) ~= "string" or #code > MAX_CODE_INPUT) then
		self:_reject(player, action, "InvalidCode")
		return false, "InvalidCode"
	end

	local ok: boolean, reason: string?
	if action == "Create" then
		local created, why, rejected = self:Create(player, payload.Settings)
		ok, reason = created ~= nil, why
		if rejected then
			self:_reportSettings(player, rejected)
		end
	elseif action == "UpdateSettings" then
		if payload.Settings == nil then
			ok, reason = false, "InvalidPayload"
		else
			local rejected
			ok, reason, rejected = self:UpdateSettings(player, payload.Settings)
			self:_reportSettings(player, rejected)
		end
	elseif action == "AssignTeam" then
		if teamId == nil then
			ok, reason = false, "InvalidTeam"
		else
			ok, reason = self:AssignTeam(player, targetUserId, teamId)
		end
	elseif action == "Start" then
		ok, reason = self:Start(player)
	elseif action == "Close" then
		ok, reason = self:Close(player)
	elseif action == "Join" then
		if code == nil then
			ok, reason = false, "InvalidCode"
		else
			ok, reason = self:Join(player, code)
		end
	elseif action == "Leave" then
		ok, reason = self:Leave(player)
	else
		if targetUserId == nil then
			ok, reason = false, "InvalidTarget"
		else
			ok, reason = self:Kick(player, targetUserId)
		end
	end
	if not ok then
		self:_reject(player, action, reason)
	end
	return ok, reason
end

------------------------------------------------------------------------------------------------
-- Queries
------------------------------------------------------------------------------------------------

function CustomLobbyCore.GetLobby(self: CustomLobbyCore, code: any): Lobby?
	local normalized = LobbyCodes.Normalize(code, self._codeOptions)
	return if normalized then self._lobbies[normalized] else nil
end

function CustomLobbyCore.GetLobbyOf(self: CustomLobbyCore, userId: number): Lobby?
	return self:_lobbyOfUser(userId)
end

function CustomLobbyCore.IsInLobby(self: CustomLobbyCore, userId: number): boolean
	return self._lobbyOf[userId] ~= nil
end

function CustomLobbyCore.GetLobbyIds(self: CustomLobbyCore): { string }
	local ids: { string } = {}
	for lobbyId in self._lobbies do
		table.insert(ids, lobbyId)
	end
	table.sort(ids)
	return ids
end

function CustomLobbyCore.CountLobbies(self: CustomLobbyCore): number
	local count = 0
	for _ in self._lobbies do
		count += 1
	end
	return count
end

-- The CustomLobbyUpdated payload for a lobby (nil = "not in a lobby").
function CustomLobbyCore.BuildUpdate(self: CustomLobbyCore, lobby: Lobby?): CustomLobbyUpdated
	if lobby == nil then
		return EMPTY_UPDATE
	end
	local members: { PartyMemberPayload } = {}
	local teams: { [string]: number } = {}
	for _, member in lobby.Members do
		table.insert(members, {
			UserId = member.UserId,
			DisplayName = member.DisplayName,
			Ready = member.Ready or member.UserId == lobby.HostUserId,
		})
		teams[tostring(member.UserId)] = member.TeamId
	end
	return {
		LobbyId = lobby.Id,
		HostUserId = lobby.HostUserId,
		Settings = SettingsRules.Copy(lobby.Settings),
		Members = members,
		Teams = teams,
	}
end

function CustomLobbyCore.PublishTo(self: CustomLobbyCore, player: Player)
	self._publish(player, self:BuildUpdate(self:_lobbyOfUser(player.UserId)))
end

return CustomLobbyCore
