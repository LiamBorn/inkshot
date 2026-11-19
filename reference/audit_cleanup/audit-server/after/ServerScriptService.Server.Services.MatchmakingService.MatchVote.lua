--!strict
--[[
	MatchVote — (map voting 2026-10-22, mv-match; reference/map_voting/PLAN.md §2, §5, §14 C12 / C13, §16 D1 / D5 / D18 /
	D22, §17 B6-B8; build/CONTRACT.md "Match servers") the map + mode vote of an ARCADE match server, and what the next
	match on that server plays.

	Who votes: a match server whose match was formed from an arcade playlist (QuickCaptureTheFlag / QuickTeamDeathmatch /
	QuickFreeForAll: the QuickPlay playlists with MaxHumans) while QueueConfig.Arcade.NextMatchVote is true. Duels (and
	NextMatchVote = false) never vote: their players go back to a lobby after the show, as before. MatchPlaceReceiver owns
	one MatchVote per match server and drives it from MatchService's phases:

	  Results begins (T 0) ..... BeginResults: the vote opens ShowLength s later (the round-end show, MatchEndConfig's
	                             Timeline: MVP + bars + Top 3 = 20.35 s). MatchService's Results lasts ShowLength +
	                             VoteDuration = 30.35 s on these servers (resultsLength; the receiver sets it before each
	                             StartMatch, as the lobby rotation's SetPhaseDurations does).
	  T 20.35 .................. the vote opens: one card per QueueConfig.Arcade.VoteModes mode (CTF · TDM · FFA, D18) on a
	                             map of the arcade pool that hosts it (RotationRules.PickModeOptions over the quick-play
	                             maps: Tidewater only today, so three cards on one map, REPLAY! on the mode just played,
	                             D5); Phase "Voting", Vote.EndsAt = now + VoteDuration (RotationConfig.VoteDuration, 10 s,
	                             always the full time). One ballot per player (RequestMapVote { OptionId }, or the V1
	                             rollback's { MapId } = the first option on that map), changeable until the lock (a change
	                             moves the voter to the end of the new card's Voters); a leaver's ballot goes; bots never
	                             vote (ballots come only from players' requests).
	  T 30.35 (Results end) .... Lock (at EndsAt in Step, or MatchService's Resetting, whichever comes first):
	                             RotationRules.TallyVotes (most votes; ties and no votes: random among the tied), Phase
	                             "Loading" with WinnerOptionId / WinnerMapId (the reveal). No vote ran (the show was cut
	                             short, no options): a random option, another mode when there is one.
	  Resetting -> idle ........ the receiver starts the winner's mode + map ON THIS SERVER (bots refill for it).
	  the next Intro ........... Clear: Phase "Round" without a Vote (the vote screen leaves; no RoundEndsAt, so the HUD
	                             counts the match's own MatchEndsAt).

	The state goes out on the lobby's remote and shape, RotationStateChanged (Types.Net RotationState, per recipient:
	Deployed, Vote.MyVote), with Source = "Match"; ballot changes are coalesced to the next Step (10 Hz).
	Requests: RotationService keeps the one RequestMapVote handler of every server (Net: one handler per message; the
	same validator and rate limit) and hands each request to this vote first (RotationService:SetVoteDelegate, set by
	MatchVote.live, cleared at Stop). Every ballot is answered like the lobby's: Notify { Kind = "MapVote", Data = { Ok,
	Reason?, OptionId?, MapId? } }; a refused one (NotVoting, NotAnOption, Leaving) is reported as
	"Rotation.VoteRejected" (Info). The reserved OptionId "Lobby" (MatchVote.LEAVE: the show's LOBBY on this server) means
	leave now: the receiver's Leave answers Notify { Kind = "MatchTrip", Data = { Phase = "Leave", Hint } } and sends the
	player back LeaveLead s later; a refusal answers Notify MatchTrip { Phase = "LeaveRefused", Reason } (no report).
	No delegate hook in RotationService (an older build): MatchVote.live returns nil and the server keeps today's trip back.
	Studio: a DevBridge BindableFunction child of this module while a live vote runs ("State", "Open", "Vote" { UserId?,
	OptionId?, MapId? }, "Lock", "Leave" { UserId? }); the vote stops when the Studio trip ends (ServerRole -> "Lobby").
	Every rule shared with the lobby (options, option ids, resolving a request, the tally) comes from RotationRules when
	it has it (feature-detected; local copies of the same rules otherwise).
	Owner: map voting build (mv-match), 2026-10-22.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local RotationRules = require(script.Parent.Parent.RotationService.RotationRules)

export type Candidate = {
	MapId: string,
	DisplayName: string?,
	Modes: { string }, -- the vote modes this map hosts
}

export type Option = {
	Id: string, -- "<MapId>:<ModeId>"
	MapId: string,
	ModeId: string,
	DisplayName: string, -- the map's
	Replay: boolean, -- the map + mode just played (REPLAY!)
}

export type Played = { MapId: string, ModeId: string }

export type Phase = "Idle" | "Results" | "Voting" | "Loading" | "Stopped"

export type Hooks = {
	Now: () -> number, -- server time
	GetPlayers: () -> { any }, -- who gets the state and may vote: the match's players here
	Send: (player: any, state: { [string]: any }) -> (), -- RotationStateChanged
	Notify: (player: any, payload: { [string]: any }) -> (), -- Notify (the MapVote answer, LeaveRefused)
	GetCandidates: (voteModes: { string }) -> { Candidate }, -- the arcade pool
	Report: ((player: any, reason: string?) -> ())?, -- a refused ballot ("Rotation.VoteRejected", Info)
	IsDeployed: ((player: any) -> boolean)?, -- the state's Deployed (default true: everyone here plays)
	Leave: ((player: any) -> (boolean, string?))?, -- OptionId "Lobby": the receiver sends the player back
	OnStop: ((reason: string) -> ())?, -- the live wrapper's cleanup (delegate, step, DevBridge)
	Random: Random?,
	Log: Log.Logger?,
	Rules: any?, -- RotationRules (PickModeOptions / OptionId / ResolveVoteOption / TallyVotes); specs pass {} or fakes
	ShowLength: number?, -- default MatchVote.showLength()
	VoteDuration: number?, -- default RotationConfig.VoteDuration
	VoteModes: { string }?, -- default MatchVote.voteModes()
	Replay: boolean?, -- default QueueConfig.Arcade.VoteReplay ~= false
}

export type MatchVote = {
	BeginResults: (self: MatchVote, played: Played) -> (),
	OpenNow: (self: MatchVote) -> boolean,
	Step: (self: MatchVote) -> (),
	SubmitVote: (self: MatchVote, player: any, optionId: string) -> (boolean, string?),
	Request: (self: MatchVote, player: any, payload: any) -> (boolean, string?),
	HandleRequest: (self: MatchVote, player: any, payload: any) -> boolean,
	Lock: (self: MatchVote) -> Option?,
	GetWinner: (self: MatchVote) -> Option?,
	Clear: (self: MatchVote) -> (),
	HandlePlayerRemoving: (self: MatchVote, player: any) -> (),
	SendState: (self: MatchVote, player: any) -> (),
	GetState: (self: MatchVote, player: any?) -> { [string]: any },
	GetPhase: (self: MatchVote) -> Phase,
	IsStopped: (self: MatchVote) -> boolean,
	Stop: (self: MatchVote, reason: string?) -> (),
	Describe: (self: MatchVote) -> { [string]: any },
}

local MatchVote = {}

MatchVote.LEAVE = "Lobby" -- the reserved OptionId: leave now (the show's LOBBY on an arcade vote server)
MatchVote.SOURCE = "Match" -- RotationState.Source of a match server's vote
MatchVote.STEP = 0.1 -- seconds between two live Steps (10 Hz, as the lobby rotation)
MatchVote.REPORT = "Rotation.VoteRejected" -- the lobby's category for a refused ballot

local MAX_ID_LENGTH = 64
local SHOW_PARTS = { "MvpLength", "JudgeLength", "LineupLength" }

------------------------------------------------------------------------------------------------
-- Config (pure)
------------------------------------------------------------------------------------------------

local function arcadeConfig(override: { [string]: any }?): { [string]: any }
	if override ~= nil then
		return override
	end
	local value = (QueueConfig :: any).Arcade
	return if type(value) == "table" then value else {}
end

--[[
	The round-end show's length (s): MatchEndConfig's Timeline (MVP + bars + Top 3 = 20.35) while the show is on, else
	MatchService's own Results (MatchConfig: the old judge + board fit in it).
]]
function MatchVote.showLength(endConfig: any?, matchConfig: any?): number
	local ending = endConfig or MatchEndConfig
	local base = (matchConfig or MatchConfig).PhaseDurations.Results
	if type(ending) == "table" and ending.Enabled ~= false and type(ending.Timeline) == "table" then
		local total = 0
		for _, key in SHOW_PARTS do
			local seconds = ending.Timeline[key]
			if type(seconds) ~= "number" or seconds < 0 then
				return base
			end
			total += seconds
		end
		if total > 0 then
			return total
		end
	end
	return base
end

-- The vote's own length (s): the lobby's (RotationConfig.VoteDuration, 10).
function MatchVote.voteDuration(rotationConfig: any?): number
	return (rotationConfig or RotationConfig).VoteDuration
end

-- MatchService's Results on a vote server: the show + the vote (30.35 s), like the lobby rotation's.
function MatchVote.resultsLength(): number
	return MatchVote.showLength() + MatchVote.voteDuration()
end

-- The arcade playlist that queues `modeId` (the Gamemodes CTF / TDM / FFA cards: QuickPlay with MaxHumans), or nil.
function MatchVote.arcadePlaylistFor(modeId: string?): string?
	if type(modeId) ~= "string" then
		return nil
	end
	local best: string? = nil
	for id, playlist in QueueConfig.Playlists do
		if playlist.ModeId == modeId and playlist.Kind == "QuickPlay" and playlist.MaxHumans ~= nil and playlist.StudioOnly ~= true then
			if best == nil or id < (best :: string) then
				best = id
			end
		end
	end
	return best
end

-- Whether `queueId` is an arcade playlist (the one arcadePlaylistFor names for its mode).
function MatchVote.isArcade(queueId: string?): boolean
	if type(queueId) ~= "string" then
		return false
	end
	local playlist = QueueConfig.Playlists[queueId]
	return playlist ~= nil and MatchVote.arcadePlaylistFor(playlist.ModeId) == queueId
end

-- The vote's modes: QueueConfig.Arcade.VoteModes in order, each once, each with an arcade playlist.
function MatchVote.voteModes(arcade: { [string]: any }?): { string }
	local modes: { string } = {}
	local wanted = arcadeConfig(arcade).VoteModes
	if type(wanted) ~= "table" then
		return modes
	end
	for _, modeId in wanted do
		if type(modeId) == "string" and table.find(modes, modeId) == nil and MatchVote.arcadePlaylistFor(modeId) ~= nil then
			table.insert(modes, modeId)
		end
	end
	return modes
end

--[[
	Whether a match formed from `queueId` votes the next match here: an arcade playlist, the switch
	(QueueConfig.Arcade.NextMatchVote) on and at least one vote mode. Duels / custom / ranked: never.
]]
function MatchVote.votesAfter(queueId: string?, arcade: { [string]: any }?): boolean
	local config = arcadeConfig(arcade)
	return config.NextMatchVote == true and MatchVote.isArcade(queueId) and #MatchVote.voteModes(config) > 0
end

------------------------------------------------------------------------------------------------
-- The shared rules (RotationRules when it has them, else the same rules here)
------------------------------------------------------------------------------------------------

function MatchVote.optionId(mapId: string, modeId: string, rules: any?): string
	local fn = (rules or RotationRules :: any).OptionId
	if type(fn) == "function" then
		local ok, id = pcall(fn, mapId, modeId)
		if ok and type(id) == "string" and id ~= "" then
			return id
		end
	end
	return mapId .. ":" .. modeId
end

--[[
	The local copy of RotationRules.PickModeOptions (mv-server, 2026-10-22): one option per vote mode (in order, once
	each) that a candidate hosts; the mode just played keeps the map just played (Replay) while `replay` ~= false and that
	map still hosts it; every other mode takes a random host, avoiding the map just played when another host exists (a
	one-map pool draws nothing). Replay is true exactly for the map + mode just played.
]]
function MatchVote.fallbackOptions(candidates: { Candidate }, voteModes: { string }, last: Played?, random: Random, replay: boolean?): { any }
	local picked: { any } = {}
	local seen: { [string]: boolean } = {}
	for _, modeId in voteModes do
		if seen[modeId] then
			continue
		end
		seen[modeId] = true
		local hosts: { string } = {}
		for _, candidate in candidates do
			if table.find(candidate.Modes, modeId) ~= nil and table.find(hosts, candidate.MapId) == nil then
				table.insert(hosts, candidate.MapId)
			end
		end
		if #hosts == 0 then
			continue
		end
		local mapId: string
		if replay ~= false and last ~= nil and last.ModeId == modeId and table.find(hosts, last.MapId) ~= nil then
			mapId = last.MapId
		else
			local pool: { string } = {}
			for _, host in hosts do
				if last == nil or host ~= last.MapId then
					table.insert(pool, host)
				end
			end
			if #pool == 0 then
				pool = hosts
			end
			mapId = if #pool == 1 then pool[1] else pool[random:NextInteger(1, #pool)]
		end
		table.insert(picked, {
			Id = mapId .. ":" .. modeId,
			MapId = mapId,
			ModeId = modeId,
			Replay = last ~= nil and last.MapId == mapId and last.ModeId == modeId,
		})
	end
	return picked
end

-- The vote's options (RotationRules.PickModeOptions, else fallbackOptions), each with its map's DisplayName.
function MatchVote.pickOptions(candidates: { Candidate }, voteModes: { string }, last: Played?, random: Random, replay: boolean?, rules: any?): { Option }
	local source: any = rules or RotationRules
	local picked: { any }? = nil
	if type(source.PickModeOptions) == "function" then
		local ok, result = pcall(source.PickModeOptions, candidates, voteModes, last, random, replay)
		if ok and type(result) == "table" then
			picked = result
		end
	end
	if picked == nil then
		picked = MatchVote.fallbackOptions(candidates, voteModes, last, random, replay)
	end
	local names: { [string]: string } = {}
	for _, candidate in candidates do
		if type(candidate.DisplayName) == "string" and candidate.DisplayName ~= "" then
			names[candidate.MapId] = candidate.DisplayName :: string
		end
	end
	local options: { Option } = {}
	local seen: { [string]: boolean } = {}
	for _, entry in picked :: { any } do
		if type(entry) ~= "table" or type(entry.MapId) ~= "string" or type(entry.ModeId) ~= "string" then
			continue
		end
		local id = if type(entry.Id) == "string" and entry.Id ~= "" then entry.Id else MatchVote.optionId(entry.MapId, entry.ModeId, source)
		if seen[id] or #id > MAX_ID_LENGTH then
			continue
		end
		seen[id] = true
		table.insert(options, {
			Id = id,
			MapId = entry.MapId,
			ModeId = entry.ModeId,
			DisplayName = names[entry.MapId] or entry.MapId,
			Replay = entry.Replay == true,
		})
	end
	return options
end

--[[
	The option a request names (RotationRules.ResolveVoteOption, else the same rule): OptionId = an exact option id;
	else MapId = the FIRST option on that map (the V1 rollback's { MapId } payload); nil when it names none.
]]
function MatchVote.resolve(options: { Option }, optionId: string?, mapId: string?, rules: any?): string?
	local source: any = rules or RotationRules
	if type(source.ResolveVoteOption) == "function" then
		local ok, id = pcall(source.ResolveVoteOption, options, optionId, mapId)
		if ok then
			return if type(id) == "string" then id else nil
		end
	end
	if type(optionId) == "string" then
		for _, option in options do
			if option.Id == optionId then
				return option.Id
			end
		end
		return nil
	end
	if type(mapId) == "string" then
		for _, option in options do
			if option.MapId == mapId then
				return option.Id
			end
		end
	end
	return nil
end

-- The tally (RotationRules.TallyVotes: most votes; ties and no votes = random among the tied), else the same rule.
function MatchVote.tally(ids: { string }, ballots: { [any]: string }, random: Random, rules: any?): string?
	local source: any = rules or RotationRules
	if type(source.TallyVotes) == "function" then
		local ok, winner = pcall(source.TallyVotes, ids, ballots, random)
		if ok then
			return if type(winner) == "string" then winner else nil
		end
	end
	local counts: { [string]: number } = {}
	for _, id in ids do
		counts[id] = 0
	end
	for _, id in ballots do
		if counts[id] ~= nil then
			counts[id] += 1
		end
	end
	local best, tied = -1, {} :: { string }
	for _, id in ids do
		if counts[id] > best then
			best, tied = counts[id], { id }
		elseif counts[id] == best and table.find(tied, id) == nil then
			table.insert(tied, id)
		end
	end
	if #tied == 0 then
		return nil
	end
	return tied[random:NextInteger(1, #tied)]
end

-- No vote ran: a random option, another mode than the one just played when there is one.
function MatchVote.randomNext(options: { Option }, last: Played?, random: Random): Option?
	if #options == 0 then
		return nil
	end
	local pool: { Option } = {}
	for _, option in options do
		if last == nil or option.ModeId ~= last.ModeId then
			table.insert(pool, option)
		end
	end
	if #pool == 0 then
		pool = options
	end
	return pool[random:NextInteger(1, #pool)]
end

--[[
	(audit 2026-11-12, fix 10) The maps the configs list for `modeId`: the mode's arcade playlist's MapPool when it has one
	(QuickFreeForAll: TestingMap), else every RotationConfig map that hosts the mode. Never "whatever is in
	ServerStorage.Maps": a test run's SpecArena (a test map hosting every mode) was offered as "SpecArena: Free For All".
]]
function MatchVote.listedMaps(modeId: string): { string }
	local list: { string } = {}
	local queueId = MatchVote.arcadePlaylistFor(modeId)
	local playlist = if queueId ~= nil then QueueConfig.Playlists[queueId] else nil
	local pool = if playlist ~= nil then playlist.MapPool else nil
	if type(pool) == "table" and #pool > 0 then
		for _, mapId in pool do
			if type(mapId) == "string" and table.find(list, mapId) == nil then
				table.insert(list, mapId)
			end
		end
		return list
	end
	for _, entry in RotationConfig.Maps do
		if table.find(entry.Modes, modeId) ~= nil and table.find(list, entry.MapId) == nil then
			table.insert(list, entry.MapId)
		end
	end
	return list
end

local function isTestMap(mapService: any?, mapId: string): boolean
	if mapService == nil or type(mapService.GetMapInfo) ~= "function" then
		return false
	end
	local ok, info = pcall(mapService.GetMapInfo, mapService, mapId)
	return ok and type(info) == "table" and info.IsTestMap == true
end

-- The arcade pool, per vote mode: the maps the configs list for it (MatchVote.listedMaps) that the place has and that
-- support the mode (Catalog.GetMapsForMode), real maps before test maps (Catalog.GetQuickPlayMaps' rule: TestingMap, a
-- test map, still hosts free-for-all because no real map does). (audit 2026-11-12, fix 10: was every quick-play map in
-- ServerStorage.Maps.)
function MatchVote.arcadeCandidates(catalog: any, mapService: any?, voteModes: { string }): { Candidate }
	local byMap: { [string]: Candidate } = {}
	local order: { string } = {}
	for _, modeId in voteModes do
		if type(catalog.IsModeAllowed) == "function" and catalog.IsModeAllowed(modeId) ~= true then
			continue
		end
		local ok, present = pcall(catalog.GetMapsForMode, modeId)
		if not ok or type(present) ~= "table" then
			continue
		end
		local kept: { string } = {}
		local real: { string } = {}
		for _, mapId in MatchVote.listedMaps(modeId) do
			if table.find(present, mapId) ~= nil then
				table.insert(kept, mapId)
				if not isTestMap(mapService, mapId) then
					table.insert(real, mapId)
				end
			end
		end
		local maps = if #real > 0 then real else kept
		for _, mapId in maps do
			if type(mapId) ~= "string" then
				continue
			end
			local candidate = byMap[mapId]
			if candidate == nil then
				local name: string? = nil
				if mapService ~= nil and type(mapService.GetMapInfo) == "function" then
					local okInfo, info = pcall(mapService.GetMapInfo, mapService, mapId)
					if okInfo and type(info) == "table" and type(info.DisplayName) == "string" and info.DisplayName ~= "" then
						name = info.DisplayName
					end
				end
				candidate = { MapId = mapId, DisplayName = name or mapId, Modes = {} }
				byMap[mapId] = candidate :: Candidate
				table.insert(order, mapId)
			end
			if table.find((candidate :: Candidate).Modes, modeId) == nil then
				table.insert((candidate :: Candidate).Modes, modeId)
			end
		end
	end
	table.sort(order)
	local list: { Candidate } = {}
	for _, mapId in order do
		table.insert(list, byMap[mapId])
	end
	return list
end

------------------------------------------------------------------------------------------------
-- The vote
------------------------------------------------------------------------------------------------

type VoteData = {
	Options: { Option },
	EndsAt: number,
	Ballots: { [any]: string },
	Order: { any }, -- the voters, oldest ballot first (a changed ballot moves to the end)
	WinnerOptionId: string?,
}

local function userIdOf(player: any): number?
	local ok, id = pcall(function(): any
		return player.UserId
	end)
	return if ok and type(id) == "number" then id else nil
end

function MatchVote.new(hooks: Hooks): MatchVote
	assert(type(hooks) == "table", "MatchVote.new: hooks are required")
	local log = hooks.Log or Log.new("MatchVote")
	local random = hooks.Random or Random.new()
	local rules: any = hooks.Rules or RotationRules
	local showLength = hooks.ShowLength or MatchVote.showLength()
	local voteLength = hooks.VoteDuration or MatchVote.voteDuration()
	local modes = hooks.VoteModes or MatchVote.voteModes()
	local replay = if hooks.Replay ~= nil then hooks.Replay else arcadeConfig(nil).VoteReplay ~= false

	local phase: Phase = "Idle"
	local stopped = false
	local stopReason: string? = nil
	local played: Played? = nil -- the match the vote follows
	local shown: Played? = nil -- the state's MapId / ModeId (the match just played, then the winner)
	local openAt: number? = nil
	local current: VoteData? = nil
	local winner: Option? = nil
	local dirty = false
	local leaving: { [any]: boolean } = {}
	local self = {}

	local function deployed(player: any): boolean
		local fn = hooks.IsDeployed
		if fn == nil then
			return true
		end
		local ok, value = pcall(fn, player)
		return not ok or value == true
	end

	local function view(player: any?): { [string]: any }?
		local data = current
		if data == nil or (phase ~= "Voting" and phase ~= "Loading") then
			return nil
		end
		local counts: { [string]: number } = {}
		for _, id in data.Ballots do
			counts[id] = (counts[id] or 0) + 1
		end
		local voters: { [string]: { number } } = {}
		for _, voter in data.Order do
			local id = data.Ballots[voter]
			local userId = userIdOf(voter)
			if id ~= nil and userId ~= nil then
				local list = voters[id]
				if list == nil then
					list = {}
					voters[id] = list
				end
				table.insert(list :: { number }, userId)
			end
		end
		local cards = {}
		for _, option in data.Options do
			table.insert(cards, {
				Id = option.Id,
				MapId = option.MapId,
				ModeId = option.ModeId,
				DisplayName = option.DisplayName,
				Replay = if option.Replay then true else nil,
				Votes = counts[option.Id] or 0,
				Voters = voters[option.Id] or {},
			})
		end
		local chosen = winner
		return {
			Options = cards,
			EndsAt = data.EndsAt,
			MyVote = if player ~= nil then data.Ballots[player] else nil,
			WinnerOptionId = data.WinnerOptionId,
			WinnerMapId = if chosen ~= nil then chosen.MapId else nil,
		}
	end

	function self.GetState(_self: MatchVote, player: any?): { [string]: any }
		local statePhase = if phase == "Voting" then "Voting" elseif phase == "Loading" then "Loading" else "Round"
		local on = shown
		return {
			Phase = statePhase,
			MapId = if on ~= nil then on.MapId else "",
			ModeId = if on ~= nil then on.ModeId else "",
			RoundEndsAt = nil,
			Vote = view(player),
			Deployed = player ~= nil and deployed(player),
			Source = MatchVote.SOURCE,
		}
	end

	local function sendTo(player: any)
		if stopped then
			return
		end
		local ok, problem = pcall(hooks.Send, player, self.GetState(self :: any, player))
		if not ok then
			log:Warn("RotationStateChanged to %s failed: %s", tostring(userIdOf(player)), tostring(problem))
		end
	end

	local function broadcast()
		dirty = false
		if stopped then
			return
		end
		local ok, players = pcall(hooks.GetPlayers)
		if not ok or type(players) ~= "table" then
			return
		end
		for _, player in players do
			sendTo(player)
		end
	end

	local function drop(player: any): boolean
		local data = current
		if data == nil or data.WinnerOptionId ~= nil or data.Ballots[player] == nil then
			return false
		end
		data.Ballots[player] = nil
		local at = table.find(data.Order, player)
		if at ~= nil then
			table.remove(data.Order, at)
		end
		dirty = true
		return true
	end

	local function freshOptions(): { Option }
		local ok, candidates = pcall(hooks.GetCandidates, modes)
		if not ok or type(candidates) ~= "table" then
			log:Warn("the arcade map pool could not be read: %s", tostring(candidates))
			return {}
		end
		return MatchVote.pickOptions(candidates, modes, played, random, replay, rules)
	end

	local function open(now: number)
		openAt = nil
		local list = freshOptions()
		if #list == 0 then
			log:Warn("no arcade map hosts a vote mode: no vote (the next match replays this one)")
			phase = "Results"
			return
		end
		current = { Options = list, EndsAt = now + voteLength, Ballots = {}, Order = {}, WinnerOptionId = nil }
		phase = "Voting"
		local ids: { string } = {}
		for _, option in list do
			table.insert(ids, option.Id .. (if option.Replay then " (replay)" else ""))
		end
		log:Info("vote open for %.1f s: %s", voteLength, table.concat(ids, ", "))
		broadcast()
	end

	function self.BeginResults(_self: MatchVote, last: Played)
		if stopped then
			return
		end
		played = { MapId = last.MapId, ModeId = last.ModeId }
		shown = played
		current = nil
		winner = nil
		openAt = hooks.Now() + showLength
		phase = "Results"
	end

	-- Opens the vote now (the DevBridge's "Open": the rest of the show skipped). Only during the Results.
	function self.OpenNow(_self: MatchVote): boolean
		if stopped or phase ~= "Results" or played == nil then
			return false
		end
		open(hooks.Now())
		return phase == "Voting"
	end

	function self.Lock(_self: MatchVote): Option?
		if stopped then
			return nil
		end
		if winner ~= nil then
			return winner
		end
		if phase ~= "Results" and phase ~= "Voting" then
			return nil -- no match ended since the last Clear
		end
		local data = current
		openAt = nil
		if data ~= nil then
			local ids: { string } = {}
			for _, option in data.Options do
				table.insert(ids, option.Id)
			end
			local id = MatchVote.tally(ids, data.Ballots, random, rules)
			data.WinnerOptionId = id
			for _, option in data.Options do
				if option.Id == id then
					winner = option
					break
				end
			end
		else
			winner = MatchVote.randomNext(freshOptions(), played, random)
		end
		phase = "Loading"
		local chosen = winner
		if chosen ~= nil then
			shown = { MapId = chosen.MapId, ModeId = chosen.ModeId }
		end
		log:Info(
			"vote locked: %s (%s)",
			if chosen ~= nil then chosen.Id else "nothing",
			if data ~= nil then "ballots" else "no vote ran: random"
		)
		if data ~= nil then
			broadcast()
		end
		return chosen
	end

	function self.GetWinner(_self: MatchVote): Option?
		return winner
	end

	-- The next match's Intro: the vote leaves the screen (Phase "Round", no Vote), once.
	function self.Clear(_self: MatchVote)
		if stopped then
			return
		end
		local had = current ~= nil
		current = nil
		winner = nil
		openAt = nil
		played = nil
		phase = "Idle"
		if had then
			broadcast()
		end
	end

	function self.SubmitVote(_self: MatchVote, player: any, optionId: string): (boolean, string?)
		if stopped then
			return false, "Disabled"
		end
		if leaving[player] then
			return false, "Leaving"
		end
		local data = current
		if phase ~= "Voting" or data == nil or data.WinnerOptionId ~= nil then
			return false, "NotVoting"
		end
		local offered = false
		for _, option in data.Options do
			if option.Id == optionId then
				offered = true
				break
			end
		end
		if not offered then
			return false, "NotAnOption"
		end
		if data.Ballots[player] ~= optionId then
			data.Ballots[player] = optionId
			local at = table.find(data.Order, player)
			if at ~= nil then
				table.remove(data.Order, at)
			end
			table.insert(data.Order, player) -- vote order: a changed ballot is the newest on its card
			dirty = true
		end
		return true, nil
	end

	local function notify(player: any, payload: { [string]: any })
		local ok, problem = pcall(hooks.Notify, player, payload)
		if not ok then
			log:Warn("%s answer to %s failed: %s", tostring(payload.Kind), tostring(userIdOf(player)), tostring(problem))
		end
	end

	-- A request (the payload passed RequestSchemas' RequestMapVote validator): (ok, reason). The ballot's answer and
	-- report are HandleRequest's.
	function self.Request(_self: MatchVote, player: any, payload: any): (boolean, string?)
		local optionId = if type(payload) == "table" and type(payload.OptionId) == "string" then payload.OptionId else nil
		local mapId = if type(payload) == "table" and type(payload.MapId) == "string" then payload.MapId else nil
		if optionId == MatchVote.LEAVE then
			local leave = hooks.Leave
			if leave == nil then
				return false, "Unavailable"
			end
			local called, ok, reason = pcall(leave, player)
			if not called then
				log:Warn("Leave failed for %s: %s", tostring(userIdOf(player)), tostring(ok))
				return false, "Failed"
			end
			if ok ~= true then
				return false, if type(reason) == "string" then reason else "Refused"
			end
			leaving[player] = true
			drop(player) -- they will not play the next match
			return true, nil
		end
		local data = current
		if phase ~= "Voting" or data == nil or data.WinnerOptionId ~= nil then
			return false, if stopped then "Disabled" else "NotVoting"
		end
		-- (audit 2026-11-12, server_match#40) only the match's players vote (the state goes to them alone): a ballot from
		-- anyone else on the server is refused
		local listed, players = pcall(hooks.GetPlayers)
		if not listed or type(players) ~= "table" or table.find(players, player) == nil then
			return false, "NotInMatch"
		end
		local resolved = MatchVote.resolve(data.Options, optionId, mapId, rules)
		if resolved == nil then
			return false, "NotAnOption"
		end
		return self.SubmitVote(self :: any, player, resolved)
	end

	-- The RequestMapVote delegate (RotationService hands every request here first): true = answered here.
	function self.HandleRequest(_self: MatchVote, player: any, payload: any): boolean
		if stopped then
			return false -- not ours any more: the lobby rotation answers
		end
		local optionId = if type(payload) == "table" and type(payload.OptionId) == "string" then payload.OptionId else nil
		local mapId = if type(payload) == "table" and type(payload.MapId) == "string" then payload.MapId else nil
		local called, ok, reason = pcall(self.Request, self :: any, player, payload)
		if not called then
			log:Error("vote request from %s failed: %s", tostring(userIdOf(player)), tostring(ok))
			ok, reason = false, "Failed"
		end
		if optionId == MatchVote.LEAVE then
			-- leave now: Ok is the receiver's Notify MatchTrip Leave; a refusal is told (no report: it is not a ballot)
			if ok ~= true then
				notify(player, { Kind = "MatchTrip", Data = { Phase = "LeaveRefused", Reason = reason } })
			end
			return true
		end
		local data = current
		local resolved = if data ~= nil then MatchVote.resolve(data.Options, optionId, mapId, rules) else nil
		local answerMap = mapId
		if resolved ~= nil and data ~= nil then
			for _, option in data.Options do
				if option.Id == resolved then
					answerMap = option.MapId
					break
				end
			end
		end
		if ok ~= true then
			local report = hooks.Report
			if report ~= nil then
				pcall(report, player, reason)
			end
		end
		notify(player, {
			Kind = "MapVote",
			Data = { Ok = ok == true, Reason = if ok == true then nil else reason, OptionId = resolved or optionId, MapId = answerMap },
		})
		return true
	end

	function self.Step(_self: MatchVote)
		if stopped then
			return
		end
		local now = hooks.Now()
		local at = openAt
		if phase == "Results" and at ~= nil and now >= at then
			open(now)
		end
		local data = current
		if phase == "Voting" and data ~= nil and data.WinnerOptionId == nil and now >= data.EndsAt then
			self.Lock(self :: any)
		end
		if dirty then
			broadcast()
		end
	end

	function self.HandlePlayerRemoving(_self: MatchVote, player: any)
		leaving[player] = nil
		drop(player)
	end

	-- The vote's state to `player` now (a player joining or arriving while it shows).
	function self.SendState(_self: MatchVote, player: any)
		if current ~= nil and (phase == "Voting" or phase == "Loading") then
			sendTo(player)
		end
	end

	function self.GetPhase(_self: MatchVote): Phase
		return phase
	end

	function self.IsStopped(_self: MatchVote): boolean
		return stopped
	end

	function self.Stop(_self: MatchVote, reason: string?)
		if stopped then
			return
		end
		stopped = true
		stopReason = reason or "Stopped"
		phase = "Stopped"
		openAt = nil
		log:Info("match vote stopped (%s)", stopReason :: string)
		local onStop = hooks.OnStop
		if onStop ~= nil then
			local ok, problem = pcall(onStop, stopReason :: string)
			if not ok then
				log:Warn("match vote cleanup failed: %s", tostring(problem))
			end
		end
	end

	function self.Describe(_self: MatchVote): { [string]: any }
		local data = current
		local lines: { string } = {}
		local ballots: { [string]: string } = {}
		if data ~= nil then
			local counts: { [string]: number } = {}
			for voter, id in data.Ballots do
				counts[id] = (counts[id] or 0) + 1
				local userId = userIdOf(voter)
				if userId ~= nil then
					ballots[tostring(userId)] = id
				end
			end
			for _, option in data.Options do
				local text = string.format("%s=%d", option.Id, counts[option.Id] or 0)
				if option.Replay then
					text ..= " (replay)"
				end
				if data.WinnerOptionId == option.Id then
					text ..= " (winner)"
				end
				table.insert(lines, text)
			end
		end
		local away: { number } = {}
		for player in leaving do
			local userId = userIdOf(player)
			if userId ~= nil then
				table.insert(away, userId)
			end
		end
		table.sort(away)
		local chosen = winner
		return {
			Phase = phase,
			Stopped = stopped,
			StopReason = stopReason,
			OpenAt = openAt,
			EndsAt = if data ~= nil then data.EndsAt else nil,
			SecondsLeft = if data ~= nil then math.max(0, data.EndsAt - hooks.Now()) else nil,
			ShowLength = showLength,
			VoteDuration = voteLength,
			VoteModes = table.clone(modes),
			Replay = replay,
			Played = if played ~= nil then table.clone(played :: any) else nil,
			Options = lines,
			Ballots = ballots,
			Winner = if chosen ~= nil then chosen.Id else nil,
			Leaving = away,
			Rules = {
				PickModeOptions = type(rules.PickModeOptions) == "function",
				ResolveVoteOption = type(rules.ResolveVoteOption) == "function",
				OptionId = type(rules.OptionId) == "function",
			},
		}
	end

	return self :: any
end

------------------------------------------------------------------------------------------------
-- The live vote (a match server, or the Studio trip's)
------------------------------------------------------------------------------------------------

export type LiveHooks = {
	GetPlayers: () -> { Player }, -- the match's players here (the receiver's)
	Leave: (player: Player) -> (boolean, string?), -- the receiver's leave now
	OnStop: ((reason: string) -> ())?, -- the receiver's own cleanup (its MatchNextVote attribute)
	Log: Log.Logger?,
}

-- The live vote that holds RotationService's delegate now (one per server; a later Studio trip's replaces it).
local activeLive: MatchVote? = nil

--[[
	A MatchVote on the live services: the state on RotationStateChanged, the answers on Notify, refusals to
	SecurityService, the arcade pool from MatchmakingService's Catalog (ModeService + MapService), a 10 Hz Step on
	Heartbeat, RotationService:SetVoteDelegate for RequestMapVote, a Studio DevBridge, and a stop when the server stops
	being a match server (the Studio trip's end). nil when RotationService has no SetVoteDelegate: no request could
	reach the vote, so the server keeps today's trip back.
]]
function MatchVote.live(live: LiveHooks): MatchVote?
	local log = live.Log or Log.new("MatchVote")
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local Workspace = game:GetService("Workspace")
	local services = script.Parent.Parent
	local rotationModule = services:FindFirstChild("RotationService")
	local okRotation, rotation = pcall(function(): any
		return if rotationModule ~= nil and rotationModule:IsA("ModuleScript") then (require :: any)(rotationModule) else nil
	end)
	if not okRotation or type(rotation) ~= "table" or type(rotation.SetVoteDelegate) ~= "function" then
		log:Warn("RotationService:SetVoteDelegate is missing: RequestMapVote cannot reach a match server's vote, so this server keeps today's trip back")
		return nil
	end
	local Net = require(ReplicatedStorage.Shared.Networking.Net)
	local Catalog = require(script.Parent.Catalog)
	local ModeService = require(services.ModeService) :: any
	local MapService = require(services.MapService) :: any
	local SecurityService = require(services.SecurityService) :: any
	local catalog = Catalog.new({ ModeService = ModeService, MapService = MapService })
	local deployedKey = Keys.PlayerAttributes.Deployed
	local roleKey = Keys.MatchmakingAttributes.ServerRole
	local connections: { RBXScriptConnection } = {}
	local bridge: BindableFunction? = nil
	local vote: MatchVote

	local function cleanup()
		if activeLive == vote then
			activeLive = nil
			pcall(rotation.SetVoteDelegate, rotation, nil) -- RequestMapVote is the lobby rotation's again
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if bridge ~= nil then
			(bridge :: BindableFunction):Destroy()
			bridge = nil
		end
	end

	vote = MatchVote.new({
		Now = function(): number
			return Workspace:GetServerTimeNow()
		end,
		GetPlayers = live.GetPlayers,
		Send = function(player: any, state: { [string]: any })
			if player.Parent ~= nil then
				Net.Server.Fire("RotationStateChanged", player, state)
			end
		end,
		Notify = function(player: any, payload: { [string]: any })
			if player.Parent ~= nil then
				Net.Server.Fire("Notify", player, payload)
			end
		end,
		Report = function(player: any, reason: string?)
			SecurityService:ReportViolation(player, MatchVote.REPORT, "Info", tostring(reason))
		end,
		IsDeployed = function(player: any): boolean
			return player:GetAttribute(deployedKey) == true
		end,
		GetCandidates = function(voteModes: { string }): { Candidate }
			return MatchVote.arcadeCandidates(catalog, MapService, voteModes)
		end,
		Leave = function(player: any): (boolean, string?)
			return live.Leave(player)
		end,
		OnStop = function(reason: string)
			cleanup()
			local onStop = live.OnStop
			if onStop ~= nil then
				onStop(reason)
			end
		end,
		Log = log,
	})

	local delegated, problem = pcall(rotation.SetVoteDelegate, rotation, function(player: Player, payload: any): boolean
		return vote:HandleRequest(player, payload)
	end)
	if not delegated then
		log:Warn("RotationService:SetVoteDelegate failed (%s): this server keeps today's trip back", tostring(problem))
		vote:Stop("NoDelegate")
		return nil
	end
	local previous = activeLive
	activeLive = vote
	if previous ~= nil and previous ~= vote then
		previous:Stop("Replaced") -- an older trip's vote that never saw its end (its cleanup leaves the delegate alone)
	end

	local accumulated = 0
	table.insert(connections, RunService.Heartbeat:Connect(function(dt: number)
		accumulated += dt
		if accumulated < MatchVote.STEP then
			return
		end
		accumulated = 0
		local ok, err = pcall(vote.Step, vote)
		if not ok then
			log:Error("match vote step failed: %s", tostring(err))
		end
	end))
	-- the Studio trip ends (ServerRole back to "Lobby"): this vote is over, the lobby rotation answers again
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal(roleKey):Connect(function()
		if ReplicatedStorage:GetAttribute(roleKey) ~= "Match" then
			vote:Stop("ServerRole")
		end
	end))

	if RunService:IsStudio() then
		local old = script:FindFirstChild("DevBridge")
		if old ~= nil then
			old:Destroy()
		end
		local bindable = Instance.new("BindableFunction")
		bindable.Name = "DevBridge"
		bindable.Archivable = false
		bindable.OnInvoke = function(command: any, argument: any): any
			local args: { [string]: any } = if type(argument) == "table" then argument else {}
			local function playerOf(): Player?
				if type(args.UserId) == "number" then
					return Players:GetPlayerByUserId(args.UserId)
				end
				return Players:GetPlayers()[1]
			end
			if command == "State" then
				return vote:Describe()
			elseif command == "Open" then
				return { Ok = vote:OpenNow(), State = vote:Describe() }
			elseif command == "Lock" then
				local chosen = vote:Lock()
				return { Winner = if chosen ~= nil then chosen.Id else nil, State = vote:Describe() }
			elseif command == "Vote" or command == "Leave" then
				local player = playerOf()
				if player == nil then
					return { Ok = false, Reason = "NoPlayer" }
				end
				local payload = if command == "Leave"
					then { OptionId = MatchVote.LEAVE }
					elseif type(args.OptionId) == "string" then { OptionId = args.OptionId }
					else { MapId = args.MapId }
				local ok, reason = vote:Request(player, payload)
				return { Ok = ok, Reason = reason, State = vote:Describe() }
			end
			error("MatchVote DevBridge: unknown command " .. tostring(command), 0)
		end
		bindable.Parent = script
		bridge = bindable
	end
	log:Info("match vote ready (%s)", table.concat(MatchVote.voteModes(), ", "))
	return vote
end

return MatchVote
