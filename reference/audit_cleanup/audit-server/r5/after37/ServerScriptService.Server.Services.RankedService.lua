--!strict
--[[
	RankedService — competitive play: ranked queue formation, rating updates, placements, seasons,
	abandon handling, anti-farming, leaderboards and the ranked state every client sees.

	Queue: ranked playlists (QueueConfig Kind "Ranked") are joined through the normal queue
	(RequestJoinQueue -> QueueService). RankedService checks every new ranked search (profile
	loaded, abandon lockout, level, SecurityService level, not in a ranked match, party rank-spread
	rules) and cancels refused ones (RankedStatus.BlockReason says why), then HOLDS the accepted
	ones with a pool claim so Chat 21's quick-play formation never touches them, and forms matches
	itself (RankedFormer: widening rating windows, balanced teams, full 4v4 of humans) launched with
	MatchService:StartMatch({ Ranked = true, BotFill = false, TeamAssignments, ... }).
	Studio (RankedConfig.Studio): records live in the in-memory sandbox store and every ranked match
	is NoRewards, so the Studio profile is never touched; the Studio-only DevRanked playlist starts
	at once with bots (BotService fills; bots count as opponents at Rating.BotRating).

	Match: a MatchTracker snapshots the ratings at launch and follows presence. A player who leaves
	has Abandon.ReconnectGrace to rejoin (MatchService puts them back on their team through
	TeamAssignments); after that it is an abandon: rated at once as a loss (+ extra points, no
	demotion protection) with an escalating queue lockout, written with an atomic UpdateAsync even
	though they are offline. QUIT MATCH (MatchService.ParticipantLeft, Reason "Quit") is the same
	abandon without the grace (Chat 28). Early abandons make the match a remake (unrated for the others).
	MatchEnded: ResultResolver applies the anti-farming rules and builds per-player summaries;
	RankedRecord.applyMatch runs inside RankedStore:UpdateAsync (once per MatchId), and each player
	gets RankedStatus with LastResult (rank change, division progress, placement progress).

	Public API (additive; Documentation/handoffs/22-ranked.md):
	  Signals: StatusChanged(Player, RankedStatus), MatchFormed(info), ResultApplied(userId, result),
	           MatchResolved(matchId, rated, reason?), AbandonApplied(userId, matchId, lockoutSeconds),
	           SeasonRewardEarned(Player, { SeasonId, Tier })
	  :GetStatus(player) :GetLastResult(player) :CanQueue(player) :GetRecord(userId)
	  :GetActiveMatch() :IsRankedMatch(matchId) :GetLeaderboard() :IsSandbox()
	  :SetSeasonRewardHandler(fn?) :RunFormationPass() :LoadRecordAsync(userId) (yields)
	  Studio only: :SetTestOverrides(o?) :SimulateDisconnect(userId) :SimulateReconnect(userId)
	               :RefreshLeaderboardAsync() (yields) :ResetSandbox()
	Remotes: RankedStatus, RankedLeaderboard (server -> owner / all).
	Owner: Chat 22 (store access behind RankedConfig.Storage.UseDataStores: Chat 35).
	(audit 2026-11-13, decision 6, server_match#2: the proper fix) RankedConfig.Storage.UseProfile: with UseDataStores on, the
	records live in the player profiles (RankedService/RankedProfile: RankedStore Kind "Profile" over DataService:Update,
	profile schema v15 `Ranked`; no ranked DataStore, and the ladder stays in server memory). A result for a player whose
	profile is not loaded and saveable here (they left, or play on another server) waits in their ranked inbox (a key of the
	profile store, one entry per MatchId) and is applied with RankedRecord.applyMatch (MatchId check) the next time their
	record is loaded on any server (DataService.ProfileLoaded, the stale re-read before a ranked search). :LoadRecordAsync
	answers nil for a profile not loaded here. UseDataStores stays off: every server keeps the in-memory sandbox and live
	servers refuse ranked, exactly as before.
	(audit 2026-11-13, round 4: server_match#17) Server shutdown (:Stop): the running ranked match's rated players who are
	no longer in the server are rated as abandons, like a leave whose reconnect grace ran out (RankedService/RankedStop); for
	the players still here the match is void, as before. Every result write runs in its own tracked thread, and Stop waits
	for the ones in flight, at most RankedStop.WriteDeadline seconds, before DataService's profile saves.
	(audit 2026-11-13, round 4: Remove Ranked; the user: "Remove Ranked") RankedConfig.Enabled = false: dormant. Init opens no
	store (no sandbox, no DataStore, no profile reads) and hooks nothing (no queue join filter, no match, player or profile
	events), Start runs no loops and Stop has nothing to do, so no ranked session, RankedStatus or RankedLeaderboard exists;
	:CanQueue / :GetStatus answer RankedUnavailable, :LoadRecordAsync nil. Players' saved ranked records are not touched.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchTypes = require(ReplicatedStorage.Shared.Types.Match)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local PlayerUtil = require(ReplicatedStorage.Shared.Utilities.PlayerUtil)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local PartyRules = require(game:GetService("ServerScriptService").Server.Services.RankedService.PartyRules) -- (audit 2026-11-13, round 4: shared#37) server only
local Penalty = require(game:GetService("ServerScriptService").Server.Services.RankedService.Penalty) -- (audit 2026-11-13, round 4: shared#37) server only
local Placement = require(game:GetService("ServerScriptService").Server.Services.RankedService.Placement) -- (audit 2026-11-13, round 4: shared#37) server only
local Search = require(game:GetService("ServerScriptService").Server.Services.RankedService.Search) -- (audit 2026-11-13, round 4: shared#37) server only
local Season = require(game:GetService("ServerScriptService").Server.Services.RankedService.Season) -- (audit 2026-11-13, round 4: shared#37) server only
local Tiers = require(ReplicatedStorage.Shared.Ranked.Tiers)
local DataService = require(script.Parent.DataService)
local MatchService = require(script.Parent.MatchService)
local MatchmakingService = require(script.Parent.MatchmakingService)
local PartyService = require(script.Parent.PartyService)
local QueueService = require(script.Parent.QueueService)
local SecurityService = require(script.Parent.SecurityService)
local Leaderboard = require(script.Leaderboard)
local MatchTracker = require(script.MatchTracker)
local RankedStoreNames = require(script.RankedStoreNames) -- (audit 2026-11-12, shared#47) server only
local RankedFormer = require(script.RankedFormer)
local RankedProfile = require(script.RankedProfile) -- (audit 2026-11-13, decision 6) the profile-backed store and ranked inbox
local RankedRecord = require(script.RankedRecord)
local RankedStop = require(script.RankedStop) -- (audit 2026-11-13, round 4: server_match#17) the shutdown logic
local RankedStore = require(script.RankedStore)
local ResultResolver = require(script.ResultResolver)

type MatchResults = MatchTypes.MatchResults
type MatchSettings = MatchTypes.MatchSettings
type Playlist = QueueConfig.Playlist
type Record = RankedRecord.Record
type RankedStatus = NetTypes.RankedStatus
type RankedMatchResult = NetTypes.RankedMatchResult
type RankedLeaderboard = NetTypes.RankedLeaderboard
type Tracker = MatchTracker.MatchTracker

export type SeasonReward = RankedRecord.SeasonReward
export type RewardHandler = (player: Player, reward: SeasonReward) -> boolean

export type MatchFormedInfo = {
	MatchId: string,
	QueueId: string,
	UserIds: { number },
	Settings: MatchSettings,
	TeamMeans: { number },
	Dev: boolean,
}

export type TestOverrides = {
	ReconnectGrace: number?,
	RemakeWindow: number?,
	UnixNow: (() -> number)?,
}

type MatchInfo = { MatchId: string, QueueId: string, ModeId: string, Dev: boolean }
type CacheEntry = { Record: Record, LoadedAt: number }
type PendingWrite = { UserId: number, Summary: RankedRecord.MatchSummary, Info: MatchInfo, Attempts: number }

local REASONS = RankedConfig.Reasons
local HOLD_TOKEN = "RankedService:hold"
local LAUNCH_RETRY_DELAY = 5
local MAX_NAME_LOOKUPS = 10

local RankedService = {
	Name = "RankedService",
	Dependencies = { "DataService", "MatchService", "MatchmakingService", "PartyService", "QueueService", "SecurityService" },

	StatusChanged = Signal.new() :: Signal.Signal<Player, RankedStatus>,
	MatchFormed = Signal.new() :: Signal.Signal<MatchFormedInfo>,
	ResultApplied = Signal.new() :: Signal.Signal<number, RankedMatchResult>,
	MatchResolved = Signal.new() :: Signal.Signal<string, boolean, string?>,
	AbandonApplied = Signal.new() :: Signal.Signal<number, string, number>,
	SeasonRewardEarned = Signal.new() :: Signal.Signal<Player, SeasonReward>,
}

local log = Log.new("RankedService")
local maid = Maid.new()
local store: RankedStore.RankedStore? = nil
local sandbox = false
local profileAccess: RankedProfile.Access? = nil -- (audit 2026-11-13, decision 6) set when the store is the profile-backed one
local running = false
local enabled = RankedConfig.Enabled ~= false -- (audit 2026-11-13, round 4: Remove Ranked) false: dormant (see the header)

local cache: { [number]: CacheEntry } = {}
local loading: { [number]: boolean } = {}
local lastResults: { [number]: RankedMatchResult } = {}
local loadFailedAt: { [number]: number } = {} -- UserId -> os.clock of a failed load (retried)
local announced: { [number]: { [number]: boolean } } = {} -- UserId -> season rewards announced
local held: { [string]: string } = {} -- EntryId -> QueueId held by RankedService
local active: Tracker? = nil
local rankedMatchIds: { [string]: boolean } = {}
local pendingWrites: { PendingWrite } = {}
local writes = RankedStop.newWrites() -- (audit 2026-11-13, round 4: server_match#17) result writes in flight
local retryAt: { [string]: number } = {}
local lastMapByQueue: { [string]: string } = {}
local pendingPublish: { [Player]: boolean } = {}
local publishScheduled = false
local rewardHandler: RewardHandler? = nil
local overrides: TestOverrides = {}
local rng = Random.new()

local ladder: Leaderboard.Leaderboard? = nil
local ladderSeason = 0
local ladderDirty = false
local names: { [number]: string } = {}

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function unixNow(): number
	local custom = overrides.UnixNow
	if custom then
		return custom()
	end
	return os.time()
end

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function currentSeason(): Season.CurrentSeason
	return Season.current(unixNow())
end

local function isStudio(): boolean
	return RunService:IsStudio()
end

-- Studio DevRanked playlists: StudioOnly + BotFill (bots fill and count as opponents).
local function isDevPlaylist(playlist: Playlist): boolean
	return isStudio() and playlist.StudioOnly == true and playlist.BotFill
end

local function getStore(): RankedStore.RankedStore
	return store :: RankedStore.RankedStore
end

-- (audit 2026-11-13, decision 6) The profile access while the store is the profile-backed one; nil for the sandbox or the
-- ranked DataStore (also after :ResetSandbox).
local function profileBacked(): RankedProfile.Access?
	local current = store
	return if current ~= nil and current.Kind == "Profile" then profileAccess else nil
end

local function assertPlayer(player: any, method: string)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		error(string.format("RankedService:%s: player must be a Player", method), 3)
	end
end

local function rankedPlaylists(): { Playlist }
	local list: { Playlist } = {}
	for _, playlist in QueueConfig.Playlists do
		if playlist.Ranked == true and playlist.Queueable and playlist.ModeId ~= nil and (isStudio() or not playlist.StudioOnly) then
			table.insert(list, playlist)
		end
	end
	table.sort(list, function(a: Playlist, b: Playlist): boolean
		return a.Order < b.Order
	end)
	return list
end

local function matchServiceIdle(): boolean
	local ok, phase = pcall(function(): string
		return MatchService:GetPhase()
	end)
	return ok and (phase == "Waiting" or phase == "Lobby")
end

local function budget(requestType: Enum.DataStoreRequestType): number
	local ok, value = pcall(function(): number
		return DataStoreService:GetRequestBudgetForRequestType(requestType)
	end)
	return if ok then value else 0
end

local function isExcludedLevel(level: string): boolean
	return table.find(RankedConfig.AntiFarm.ExcludedLevels, level) ~= nil
end

------------------------------------------------------------------------------------------------
-- Status publishing (coalesced per frame)
------------------------------------------------------------------------------------------------

local function copyRank(visible: Tiers.Visible): NetTypes.RankedRank
	return { Tier = visible.Tier, Division = visible.Division, Points = visible.Points }
end

-- Rules that block one player from ranked (nil = allowed).
local function playerBlock(player: Player): string?
	if not enabled then
		return REASONS.Unavailable -- (audit 2026-11-13, round 4: Remove Ranked)
	end
	local userId = player.UserId
	local entry = cache[userId]
	if entry == nil then
		return REASONS.NotLoaded
	end
	if Penalty.remaining(entry.Record.Penalty, unixNow()) > 0 then
		return REASONS.Penalty
	end
	if not (isStudio() and RankedConfig.Studio.IgnoreMinLevel) then
		local view = DataService:GetView(player)
		if view == nil then
			return REASONS.NotLoaded
		end
		if view.Level < RankedConfig.AntiFarm.MinLevel then
			return REASONS.Level
		end
	end
	local ok, _, level = pcall(function(): (number, string)
		return SecurityService:GetSuspicion(player)
	end)
	if ok and isExcludedLevel(level) then
		return REASONS.Restricted
	end
	local tracker = active
	if tracker ~= nil and tracker:IsRated(userId) and tracker:GetPresence(userId) ~= "Abandoned" then
		return REASONS.InMatch
	end
	return nil
end

-- Rules for a whole search group (solo or party): every member allowed + party rank spread.
local function groupBlock(userIds: { number }): string?
	local members: { PartyRules.MemberRank } = {}
	for _, userId in userIds do
		local player = Players:GetPlayerByUserId(userId)
		if player == nil then
			return REASONS.NotLoaded
		end
		local block = playerBlock(player)
		if block ~= nil then
			return block
		end
		local record = cache[userId].Record
		table.insert(members, {
			Placed = Tiers.isRanked(record.Visible) and not Placement.isPlacing(record.Placement),
			Tier = record.Visible.Tier,
			Division = record.Visible.Division,
			Rating = record.Rating.Rating,
		})
	end
	local ok, reason = PartyRules.check(members)
	return if ok then nil else reason
end

-- The group `player` would queue ranked with (their party, else themselves).
local function groupOf(player: Player): { number }
	local partyId = PartyService:GetPartyIdOf(player.UserId)
	local members = if partyId then PartyService:GetMemberUserIds(partyId) else nil
	return members or { player.UserId }
end

local function buildStatus(player: Player): RankedStatus
	local userId = player.UserId
	local season = currentSeason()
	local now = unixNow()
	local endsIn = if season.State == "Extended" then nil else math.max(0, season.EndsAt - now)
	local block = groupBlock(groupOf(player))
	local tracker = active
	local inMatch = tracker ~= nil and tracker:IsRated(userId) and tracker:GetPresence(userId) ~= "Abandoned"
	local entry = cache[userId]
	if entry == nil then
		return {
			Loaded = false,
			SeasonId = season.Id,
			SeasonName = season.Name,
			SeasonState = season.State,
			SeasonEndsIn = endsIn,
			Rank = copyRank(Tiers.unranked()),
			Placed = false,
			Protection = 0,
			PlacementPlayed = 0,
			PlacementRequired = RankedConfig.Placement.Matches,
			SeasonMatches = 0,
			SeasonWins = 0,
			SeasonLosses = 0,
			SeasonDraws = 0,
			PeakRank = nil,
			PenaltySeconds = 0,
			CanQueue = false,
			BlockReason = REASONS.NotLoaded,
			InRankedMatch = inMatch,
			Sandbox = sandbox,
			LastResult = lastResults[userId],
		}
	end
	-- a season that turned over since the record was cached shows the rolled-over state
	local record = if entry.Record.SeasonId == season.Id then entry.Record else (RankedRecord.prepare(entry.Record, season.Id, now))
	local peak = if record.Season.PeakLadder >= 0 then copyRank(Tiers.fromLadderScore(record.Season.PeakLadder)) else nil
	return {
		Loaded = true,
		SeasonId = season.Id,
		SeasonName = season.Name,
		SeasonState = season.State,
		SeasonEndsIn = endsIn,
		Rank = copyRank(record.Visible),
		Placed = Tiers.isRanked(record.Visible),
		Protection = record.Protection,
		PlacementPlayed = record.Placement.Played,
		PlacementRequired = record.Placement.Required,
		SeasonMatches = record.Season.Matches,
		SeasonWins = record.Season.Wins,
		SeasonLosses = record.Season.Losses,
		SeasonDraws = record.Season.Draws,
		PeakRank = peak,
		PenaltySeconds = math.floor(Penalty.remaining(record.Penalty, now)),
		CanQueue = block == nil,
		BlockReason = block,
		InRankedMatch = inMatch,
		Sandbox = sandbox,
		LastResult = lastResults[userId],
	}
end

local function flushPublish()
	publishScheduled = false
	local players = pendingPublish
	pendingPublish = {}
	for player in players do
		if player.Parent ~= nil then
			local status = buildStatus(player)
			-- (Chat 28) Everyone's visible rank, for lobby / scoreboard UI (Keys.PlayerAttributes).
			player:SetAttribute(Keys.PlayerAttributes.RankTier, status.Rank.Tier)
			player:SetAttribute(Keys.PlayerAttributes.RankDivision, status.Rank.Division)
			Net.Server.Fire("RankedStatus", player, status)
			RankedService.StatusChanged:Fire(player, status)
		end
	end
end

local function publish(player: Player?)
	if player == nil then
		return
	end
	pendingPublish[player] = true
	if not publishScheduled then
		publishScheduled = true
		task.defer(flushPublish)
	end
end

local function publishUser(userId: number)
	publish(Players:GetPlayerByUserId(userId))
end

------------------------------------------------------------------------------------------------
-- Records
------------------------------------------------------------------------------------------------

local writeGeneration: { [number]: number } = {} -- UserId -> writes cached so far (stale-load guard)

local function cacheRecord(userId: number, stored: any)
	local season = currentSeason()
	local record = RankedRecord.reconcile(stored, season.Id, unixNow())
	cache[userId] = { Record = (RankedRecord.prepare(record, season.Id, unixNow())), LoadedAt = os.clock() }
end

-- Caches the value a write returned (newer than any load still in flight).
local function cacheWritten(userId: number, stored: any)
	writeGeneration[userId] = (writeGeneration[userId] or 0) + 1
	cacheRecord(userId, stored)
end

-- Fires the season reward hook for pending rewards; claimed rewards are removed from the record.
local function deliverRewards(player: Player)
	local userId = player.UserId
	local entry = cache[userId]
	if entry == nil or #entry.Record.PendingRewards == 0 then
		return
	end
	local claimed: { number } = {}
	local seen = announced[userId] or {}
	announced[userId] = seen
	for _, reward in entry.Record.PendingRewards do
		-- announced once per server session; the handler is offered it on every load until it claims it
		if not seen[reward.SeasonId] then
			seen[reward.SeasonId] = true
			RankedService.SeasonRewardEarned:Fire(player, { SeasonId = reward.SeasonId, Tier = reward.Tier })
		end
		local handler = rewardHandler
		if handler then
			local ok, accepted = pcall(handler, player, { SeasonId = reward.SeasonId, Tier = reward.Tier })
			if ok and accepted == true then
				table.insert(claimed, reward.SeasonId)
			elseif not ok then
				log:Warn("season reward handler failed for %d: %s", userId, tostring(accepted))
			end
		end
	end
	if #claimed == 0 then
		return
	end
	task.spawn(function()
		local seasonId = currentSeason().Id
		local ok, stored = getStore():UpdateAsync(userId, function(old: any): any
			local record = RankedRecord.reconcile(old, seasonId, unixNow())
			return RankedRecord.claimRewards(record, claimed)
		end)
		if ok then
			cacheWritten(userId, stored)
		end
	end)
end

local function loadRecord(player: Player)
	local userId = player.UserId
	if loading[userId] then
		return
	end
	loading[userId] = true
	task.spawn(function()
		local season = currentSeason()
		-- (audit 2026-11-13, decision 6) profile-backed: results that waited in the player's ranked inbox are applied first,
		-- each once (RankedRecord.applyMatch's MatchId check); then the record is read
		local backed = profileBacked()
		if backed ~= nil then
			local claimed, problem = pcall(RankedProfile.claimAsync, backed, userId, season.Id)
			if not claimed then
				log:Warn("ranked inbox of %d not claimed: %s", userId, tostring(problem))
			end
		end
		local generation = writeGeneration[userId] or 0
		local ok, data = getStore():LoadAsync(userId)
		if not ok then
			loading[userId] = nil
			loadFailedAt[userId] = os.clock()
			log:Warn("could not load the ranked record of %d: %s (retrying later)", userId, tostring(data))
			publish(player)
			return
		end
		loadFailedAt[userId] = nil
		local record = RankedRecord.reconcile(data, season.Id, unixNow())
		local _, info = RankedRecord.prepare(record, season.Id, unixNow())
		if info.RolledOver then
			-- persist the soft reset atomically (the transform re-applies it to whatever is stored)
			local written, stored = getStore():UpdateAsync(userId, function(old: any): any
				local fresh = RankedRecord.reconcile(old, season.Id, unixNow())
				return (RankedRecord.prepare(fresh, season.Id, unixNow()))
			end)
			if written then
				data = stored
				log:Info("%d: ranked record rolled into season %d (soft reset)", userId, season.Id)
			end
		end
		loading[userId] = nil
		if (writeGeneration[userId] or 0) == generation or cache[userId] == nil then
			cacheRecord(userId, data)
		else
			cache[userId].LoadedAt = os.clock() -- a result written meanwhile is newer than this read
		end
		if player.Parent ~= nil then
			deliverRewards(player)
			publish(player)
		end
	end)
end

------------------------------------------------------------------------------------------------
-- Leaderboard
------------------------------------------------------------------------------------------------

local function ladderBudget(kind: Leaderboard.RequestKind): number
	if sandbox or RankedConfig.Storage.UseProfile then -- (audit 2026-11-13, decision 6) UseProfile: the ladder is in memory
		return math.huge
	end
	return budget(if kind == "Write" then Enum.DataStoreRequestType.SetIncrementSortedAsync else Enum.DataStoreRequestType.GetSortedAsync)
end

local function ladderFor(seasonId: number): Leaderboard.Leaderboard
	local current = ladder
	if current ~= nil and ladderSeason == seasonId then
		return current
	end
	local config = RankedConfig.Leaderboard
	local backend: Leaderboard.Backend
	-- (audit 2026-11-13, decision 6) UseProfile opens no OrderedDataStore either (one DataStore): the ladder stays in this
	-- server's memory
	if sandbox or not RankedConfig.Storage.UseDataStores or RankedConfig.Storage.UseProfile then
		backend = Leaderboard.newMockBackend()
	else
		local name = (if isStudio() then RankedStoreNames.StudioLadderPrefix else RankedStoreNames.LadderPrefix) .. tostring(seasonId)
		local ok, ordered = pcall(function(): OrderedDataStore
			return DataStoreService:GetOrderedDataStore(name)
		end)
		backend = if ok then Leaderboard.fromOrderedDataStore(ordered) else Leaderboard.newMockBackend()
	end
	local board = Leaderboard.new({ Backend = backend, Budget = ladderBudget, Log = log })
	ladder = board
	ladderSeason = seasonId
	return board
end

local function nameOf(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	if player then
		names[userId] = player.DisplayName
		return player.DisplayName
	end
	return names[userId] or ("Player " .. tostring(userId))
end

local function leaderboardPayload(): RankedLeaderboard
	local entries: { NetTypes.RankedLeaderboardEntry } = {}
	local board = ladder
	if board ~= nil then
		for _, entry in board:GetEntries() do
			local visible = Tiers.fromLadderScore(entry.Score)
			table.insert(entries, {
				Rank = entry.Rank,
				UserId = entry.UserId,
				DisplayName = nameOf(entry.UserId),
				Tier = visible.Tier,
				Division = visible.Division,
				Points = visible.Points,
			})
		end
	end
	return { SeasonId = ladderSeason, Entries = entries, Sandbox = sandbox }
end

-- Resolves display names of ladder entries that are not online (yields; a few per refresh).
local function resolveNames()
	local board = ladder
	if board == nil then
		return
	end
	local lookups = 0
	for _, entry in board:GetEntries() do
		if names[entry.UserId] == nil and Players:GetPlayerByUserId(entry.UserId) == nil and lookups < MAX_NAME_LOOKUPS then
			lookups += 1
			local ok, name = pcall(function(): string
				return Players:GetNameFromUserIdAsync(entry.UserId)
			end)
			names[entry.UserId] = if ok and type(name) == "string" then name else ("Player " .. tostring(entry.UserId))
		end
	end
end

local function sendLeaderboard(player: Player?)
	local payload = leaderboardPayload()
	if player then
		Net.Server.Fire("RankedLeaderboard", player, payload)
	else
		Net.Server.FireAll("RankedLeaderboard", payload)
	end
end

-- One flush + (when due) refresh + broadcast. Yields.
local function ladderStep(force: boolean)
	local board = ladderFor(currentSeason().Id)
	local wrote = board:Flush()
	if wrote > 0 then
		ladderDirty = true
	end
	local config = RankedConfig.Leaderboard
	local due = board.RefreshedAt == nil or os.clock() - (board.RefreshedAt :: number) >= config.RefreshInterval
	if force or (#Players:GetPlayers() > 0 and (due or (sandbox and ladderDirty))) then
		if board:Refresh() then
			ladderDirty = false
			resolveNames()
			sendLeaderboard(nil)
		end
	end
end

local function submitLadder(userId: number, record: Record)
	ladderFor(currentSeason().Id):Submit(userId, Tiers.ladderScore(record.Visible))
end

------------------------------------------------------------------------------------------------
-- Results
------------------------------------------------------------------------------------------------

local function toResult(info: MatchInfo, change: RankedRecord.MatchChange): RankedMatchResult
	return {
		MatchId = info.MatchId,
		QueueId = info.QueueId,
		ModeId = info.ModeId,
		Rated = true,
		Reason = nil,
		Outcome = change.Outcome,
		Abandoned = change.Abandon,
		Before = copyRank(change.Before),
		After = copyRank(change.After),
		PointsDelta = change.PointsDelta,
		Promoted = change.Promoted,
		Demoted = change.Demoted,
		TierChanged = change.TierChanged,
		Protected = change.Protected,
		PlacementPlayed = change.Placement.Played,
		PlacementRequired = change.Placement.Required,
		JustPlaced = change.JustPlaced,
		LossForgiven = change.LossForgiven,
		PenaltySeconds = if change.PenaltySeconds > 0 then change.PenaltySeconds else nil,
		RatingDelta = if sandbox then math.floor((change.RatingAfter - change.RatingBefore) * 10 + 0.5) / 10 else nil,
	}
end

local function unratedResult(info: MatchInfo, userId: number, reason: string): RankedMatchResult
	local entry = cache[userId]
	local visible = if entry then entry.Record.Visible else Tiers.unranked()
	local placement = if entry then entry.Record.Placement else Placement.new(false)
	return {
		MatchId = info.MatchId,
		QueueId = info.QueueId,
		ModeId = info.ModeId,
		Rated = false,
		Reason = reason,
		Outcome = nil,
		Abandoned = false,
		Before = copyRank(visible),
		After = copyRank(visible),
		PointsDelta = 0,
		Promoted = false,
		Demoted = false,
		TierChanged = false,
		Protected = false,
		PlacementPlayed = placement.Played,
		PlacementRequired = placement.Required,
		JustPlaced = false,
		LossForgiven = false,
		PenaltySeconds = nil,
		RatingDelta = nil,
	}
end

-- Applies one summary through the store (yields). Returns whether it was written.
local function writeSummary(write: PendingWrite): boolean
	local userId, summary, info = write.UserId, write.Summary, write.Info
	local seasonId = currentSeason().Id
	local now = unixNow()
	-- (audit 2026-11-13, decision 6) profile-backed: a player whose profile is not loaded and saveable on this server (they
	-- left, or play on another server) gets the summary in their ranked inbox, applied when their record is next loaded
	local backed = profileBacked()
	if backed ~= nil and RankedProfile.loadedPlayer(backed, userId) == nil then
		local added, outcome = RankedProfile.addAsync(backed, userId, { At = now, Summary = summary })
		if added then
			log:Info("ranked result of %d for match %s waits in their ranked inbox (%s)", userId, info.MatchId, outcome)
		else
			log:Warn("ranked result of %d for match %s not put in their ranked inbox: %s (retried)", userId, info.MatchId, outcome)
		end
		return added
	end
	local change: RankedRecord.MatchChange? = nil
	local ok, stored = getStore():UpdateAsync(userId, function(old: any): any
		local record = RankedRecord.reconcile(old, seasonId, now)
		record = (RankedRecord.prepare(record, seasonId, now))
		local updated, applied = RankedRecord.applyMatch(record, summary, now)
		change = applied
		return updated
	end)
	if not ok then
		log:Warn("ranked result of %d for match %s not written: %s", userId, info.MatchId, tostring(stored))
		return false
	end
	local online = Players:GetPlayerByUserId(userId)
	if online ~= nil or (active ~= nil and active:IsRated(userId)) then
		cacheWritten(userId, stored)
	end
	local applied = change
	if applied == nil then
		return true -- already applied (idempotent retry)
	end
	local result = toResult(info, applied)
	if online ~= nil then
		lastResults[userId] = result
	end
	local record = RankedRecord.reconcile(stored, seasonId, now)
	if not Placement.isPlacing(record.Placement) then
		submitLadder(userId, record)
	end
	if applied.Abandon then
		RankedService.AbandonApplied:Fire(userId, info.MatchId, applied.PenaltySeconds)
	end
	RankedService.ResultApplied:Fire(userId, result)
	publishUser(userId)
	return true
end

-- (audit 2026-11-13, round 4: server_match#17) How a result write is named in the shutdown logs: "<UserId>/<MatchId>".
local function writeLabel(write: PendingWrite): string
	return string.format("%d/%s", write.UserId, write.Info.MatchId)
end

-- (audit 2026-11-13, round 4: server_match#17) One attempt of a result write, in its own thread tracked in `writes`
-- until it returns: Stop waits for it, and maid:Cleanup never cancels it half-way (a retry used to run inside the retry
-- loop's thread, which Stop cancels). A failed attempt waits in pendingWrites; after 20 attempts the result is given up.
local function attemptWrite(write: PendingWrite)
	writes:Run(writeLabel(write), function()
		write.Attempts += 1
		if not writeSummary(write) then
			if write.Attempts < 20 then
				table.insert(pendingWrites, write)
			else
				log:Error("gave up on the ranked result of %d for match %s", write.UserId, write.Info.MatchId)
			end
		end
	end)
end

local function queueWrite(userId: number, summary: RankedRecord.MatchSummary, info: MatchInfo)
	attemptWrite({ UserId = userId, Summary = summary, Info = info, Attempts = 0 })
end

local function retryPendingWrites()
	if #pendingWrites == 0 then
		return
	end
	local batch = pendingWrites
	pendingWrites = {}
	for _, write in batch do
		attemptWrite(write) -- (audit 2026-11-13, round 4: server_match#17) each in flight (was one after another)
	end
end

local function infoOf(tracker: Tracker): MatchInfo
	return { MatchId = tracker.MatchId, QueueId = tracker.QueueId, ModeId = tracker.ModeId, Dev = tracker.Dev }
end

-- Bots on each team of the running match (Studio DevRanked counts them as opponents).
local function liveBots(): { [number]: number }
	local bots: { [number]: number } = {}
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	if folder == nil then
		return bots
	end
	for _, record in folder:GetChildren() do
		local id = tonumber(record.Name)
		if record:GetAttribute(Keys.CombatantAttributes.Kind) == "Bot" and id ~= nil then
			local inMatch = pcall(function()
				assert(MatchService:IsInMatch(id))
			end)
			local teamId = record:GetAttribute(Keys.CombatantAttributes.TeamId)
			if inMatch and type(teamId) == "number" and teamId > 0 then
				bots[teamId] = (bots[teamId] or 0) + 1
			end
		end
	end
	return bots
end

-- Grace windows that ran out become abandons: rated as losses now, even for offline players.
local function processExpiry(tracker: Tracker)
	local abandoned = tracker:Expire(os.clock())
	if #abandoned == 0 then
		return
	end
	local bots = if tracker.Dev then liveBots() else {}
	for _, userId in abandoned do
		log:Info(
			"ranked match %s: %d did not return within %d s: abandon%s",
			tracker.MatchId,
			userId,
			overrides.ReconnectGrace or RankedConfig.Abandon.ReconnectGrace,
			if tracker.Remade then " (remake: the match will not be rated)" else ""
		)
		local summary = ResultResolver.abandonSummary(tracker, userId, bots)
		if summary then
			queueWrite(userId, summary, infoOf(tracker))
		end
	end
end

-- Maps the results' combatants to rated users (actual teams) and counts bots per team.
local function compose(tracker: Tracker, results: MatchResults): ResultResolver.Composition
	local bots: { [number]: number } = {}
	local byCombatant: { [number]: number } = {}
	for userId, combatantId in tracker.CombatantOf do
		byCombatant[combatantId] = userId
	end
	for _, player in Players:GetPlayers() do
		local id = player:GetAttribute(Keys.PlayerAttributes.CombatantId)
		if type(id) == "number" and tracker:IsRated(player.UserId) then
			byCombatant[id] = player.UserId
		end
	end
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	for _, row in results.Combatants do
		local userId = byCombatant[row.CombatantId]
		local record = if folder then folder:FindFirstChild(tostring(row.CombatantId)) else nil
		if userId == nil and record ~= nil then
			local recordUser = record:GetAttribute(Keys.CombatantAttributes.UserId)
			if type(recordUser) == "number" and tracker:IsRated(recordUser) then
				userId = recordUser
			end
		end
		if userId ~= nil then
			tracker:SetTeam(userId, row.TeamId)
		elseif record ~= nil and record:GetAttribute(Keys.CombatantAttributes.Kind) == "Bot" and row.TeamId > 0 then
			bots[row.TeamId] = (bots[row.TeamId] or 0) + 1
		end
	end
	return { Bots = bots }
end

local function finishMatch(tracker: Tracker, results: MatchResults)
	processExpiry(tracker)
	-- players SecurityService holds at an excluded level right now are excluded too
	for _, userId in tracker:GetUserIds() do
		local player = Players:GetPlayerByUserId(userId)
		if player then
			local ok, _, level = pcall(function(): (number, string)
				return SecurityService:GetSuspicion(player)
			end)
			if ok and isExcludedLevel(level) then
				tracker:Flag(userId, level)
			end
		end
	end
	tracker:End()
	if active == tracker then
		active = nil
	end
	local info = infoOf(tracker)
	local composition = compose(tracker, results)
	local resolution = ResultResolver.resolve(tracker, results, composition)
	for userId, summary in resolution.Summaries do
		queueWrite(userId, summary, info)
	end
	for userId, reason in resolution.Unrated do
		if Players:GetPlayerByUserId(userId) then
			lastResults[userId] = unratedResult(info, userId, reason)
			publishUser(userId)
		end
	end
	-- records of rated players who are gone were only kept for this match
	for _, userId in tracker:GetUserIds() do
		if Players:GetPlayerByUserId(userId) == nil then
			cache[userId] = nil
			writeGeneration[userId] = nil
		end
	end
	log:Info(
		"ranked match %s (%s) ended: %s, %d rated, %d unrated",
		tracker.MatchId,
		tracker.QueueId,
		if resolution.Rated then "rated" else "not rated (" .. tostring(resolution.Reason) .. ")",
		(function(): number
			local count = 0
			for _ in resolution.Summaries do
				count += 1
			end
			return count
		end)(),
		(function(): number
			local count = 0
			for _ in resolution.Unrated do
				count += 1
			end
			return count
		end)()
	)
	RankedService.MatchResolved:Fire(tracker.MatchId, resolution.Rated, resolution.Reason)
end

-- The tracked match ended without results (aborted / reset): nobody is rated for it.
local function voidActive(reason: string)
	local tracker = active
	if tracker == nil then
		return
	end
	tracker:End()
	active = nil
	local info = infoOf(tracker)
	for _, userId in tracker:GetUserIds() do
		if tracker:GetPresence(userId) ~= "Abandoned" and Players:GetPlayerByUserId(userId) then
			lastResults[userId] = unratedResult(info, userId, reason)
			publishUser(userId)
		end
	end
	log:Info("ranked match %s voided: %s", tracker.MatchId, reason)
	RankedService.MatchResolved:Fire(tracker.MatchId, false, reason)
end

------------------------------------------------------------------------------------------------
-- Queue: validation, holds, formation, launch
------------------------------------------------------------------------------------------------

-- RankedStatus.BlockReason (recomputed for every status) tells the members why.
local function rejectEntry(entry: any, reason: string)
	local leader = Players:GetPlayerByUserId(entry.LeaderUserId)
	if leader then
		QueueService:Leave(leader)
	end
	for _, userId in entry.UserIds do
		publishUser(userId)
	end
	log:Info("ranked search %s refused: %s", tostring(entry.EntryId), reason)
end

--[[
	(Chat 28) QueueService join filter: a ranked search the group rules refuse never starts (the
	reason reaches the client as QueueStatus.Reason and RankedStatus.BlockReason). processQueue still
	re-checks every search (a stale cached record is re-read there).
]]
local function joinFilter(player: Player, playlist: Playlist, userIds: { number }): (boolean, string?)
	if playlist.Ranked ~= true then
		return true, nil
	end
	-- (audit 2026-11-12, server_match#2) a live server whose ranked records live only in its memory (the sandbox store:
	-- RankedConfig.Storage.UseDataStores off) never opens a ranked search: its results could not be saved
	if sandbox and not isStudio() then
		log:Info("ranked search by %d for %s refused: ranked results can't be saved on this server", player.UserId, playlist.Id)
		return false, RankedConfig.Reasons.Unavailable
	end
	local block = groupBlock(userIds)
	if block == nil then
		return true, nil
	end
	for _, userId in userIds do
		publishUser(userId)
	end
	log:Info("ranked search by %d for %s refused before it started: %s", player.UserId, playlist.Id, block)
	return false, block
end

-- Checks new ranked searches, refuses bad ones and holds good ones away from quick play.
local function processQueue()
	local pool = QueueService:GetPool()
	for _, playlist in rankedPlaylists() do
		for _, entry in QueueService:GetEntries(playlist.Id) do
			if held[entry.EntryId] ~= nil then
				continue
			end
			-- a record cached long ago may miss a lockout another server applied: re-read first
			local stale = false
			for _, userId in entry.UserIds do
				local cached = cache[userId]
				local member = Players:GetPlayerByUserId(userId)
				if cached ~= nil and member ~= nil and os.clock() - cached.LoadedAt > RankedConfig.Storage.RefreshAfter then
					stale = true
					loadRecord(member)
				end
			end
			if stale then
				continue
			end
			local block = groupBlock(entry.UserIds)
			if block ~= nil then
				rejectEntry(entry, block)
			elseif pool:Claim(playlist.Id, { entry.EntryId }, HOLD_TOKEN) then
				held[entry.EntryId] = playlist.Id
			end
		end
	end
	local core = QueueService:GetCore()
	for entryId in held do
		if core:GetEntry(entryId) == nil then
			held[entryId] = nil
		end
	end
end

local function pickMap(playlist: Playlist): string?
	local modeId = playlist.ModeId :: string
	local catalog = MatchmakingService:GetCatalog()
	local candidates: { string }
	if playlist.MapPool then
		candidates = {}
		local supported = catalog.GetMapsForMode(modeId)
		for _, mapId in playlist.MapPool do
			if table.find(supported, mapId) then
				table.insert(candidates, mapId)
			end
		end
	else
		candidates = catalog.GetQuickPlayMaps(modeId)
	end
	local pool: { string } = {}
	for _, mapId in candidates do
		if mapId ~= lastMapByQueue[playlist.Id] then
			table.insert(pool, mapId)
		end
	end
	if #pool == 0 then
		pool = candidates
	end
	if #pool == 0 then
		return nil
	end
	return pool[rng:NextInteger(1, #pool)]
end

local function candidatesFor(playlist: Playlist): { RankedFormer.Candidate }
	local list: { RankedFormer.Candidate } = {}
	for _, entry in QueueService:GetEntries(playlist.Id) do
		if held[entry.EntryId] == nil then
			continue
		end
		local ratings: { [number]: number } = {}
		local values: { number } = {}
		local complete = true
		for _, userId in entry.UserIds do
			local cached = cache[userId]
			if cached == nil then
				complete = false
				break
			end
			ratings[userId] = cached.Record.Rating.Rating
			table.insert(values, cached.Record.Rating.Rating)
		end
		if complete then
			table.insert(list, {
				EntryId = entry.EntryId,
				UserIds = table.clone(entry.UserIds),
				EnqueuedAt = entry.EnqueuedAt,
				Rating = Search.partyRating(values),
				Ratings = ratings,
			})
		end
	end
	return list
end

local function launch(plan: RankedFormer.Plan, playlist: Playlist, now: number): boolean
	local mapId = pickMap(playlist)
	if mapId == nil then
		retryAt[playlist.Id] = now + LAUNCH_RETRY_DELAY
		log:Warn("no map available for %s", playlist.Id)
		return false
	end
	local dev = isDevPlaylist(playlist)
	local settings: MatchSettings = {
		ModeId = playlist.ModeId :: string,
		MapId = mapId,
		Duration = playlist.Duration,
		ScoreLimit = nil,
		TeamSize = playlist.TeamSize,
		BotFill = dev,
		BotDifficulty = playlist.BotDifficulty,
		FriendlyFire = false,
		TimeOfDay = playlist.TimeOfDay or QueueConfig.Matchmaking.DefaultTimeOfDay,
		WeaponRestrictions = nil,
		SpecialsEnabled = true,
		TeamAssignments = table.clone(plan.Assignments),
		Ranked = true,
		-- Studio never grants XP/currency to the real Studio profile from a ranked match.
		NoRewards = if isStudio() then true else nil,
	}
	local valid, problem = MatchmakingService:GetCatalog().ValidateSettings(settings)
	if not valid then
		retryAt[playlist.Id] = now + LAUNCH_RETRY_DELAY
		log:Warn("ranked settings for %s refused: %s", playlist.Id, tostring(problem))
		return false
	end
	for _, userId in plan.UserIds do
		local entry = QueueService:GetEntryOf(userId)
		if Players:GetPlayerByUserId(userId) == nil or entry == nil or held[entry.EntryId] == nil then
			return false
		end
	end

	local ok, matchId = pcall(function(): string
		return MatchService:StartMatch(settings)
	end)
	if not ok or type(matchId) ~= "string" then
		retryAt[playlist.Id] = now + LAUNCH_RETRY_DELAY
		log:Warn("ranked match for %s did not start: %s", playlist.Id, tostring(matchId))
		return false
	end

	QueueService:GetPool():Remove(playlist.Id, plan.EntryIds)
	QueueService:MarkFound(plan.EntryIds, { MatchId = matchId, Teleporting = false })
	for _, entryId in plan.EntryIds do
		held[entryId] = nil
	end
	lastMapByQueue[playlist.Id] = mapId

	local roster: { MatchTracker.RosterMember } = {}
	for _, userId in plan.UserIds do
		local record = cache[userId].Record
		table.insert(roster, {
			UserId = userId,
			TeamId = plan.Assignments[userId],
			Rating = record.Rating.Rating,
			Rd = record.Rating.Rd,
			PartyId = PartyService:GetPartyIdOf(userId),
		})
	end
	local tracker = MatchTracker.new({
		MatchId = matchId,
		QueueId = playlist.Id,
		ModeId = playlist.ModeId :: string,
		SeasonId = currentSeason().Id,
		Dev = dev,
		Roster = roster,
		LaunchedAt = os.clock(),
		ReconnectGrace = overrides.ReconnectGrace,
		RemakeWindow = overrides.RemakeWindow,
	})
	active = tracker
	rankedMatchIds[matchId] = true
	log:Info(
		"ranked match %s formed for %s: %d player(s), %d bot slot(s), team means %.0f / %.0f, map %s%s",
		matchId,
		playlist.Id,
		plan.HumanCount,
		if dev then plan.BotSlots else 0,
		plan.TeamMeans[1],
		plan.TeamMeans[2],
		mapId,
		if dev then " [DevRanked sandbox]" else ""
	)
	RankedService.MatchFormed:Fire({
		MatchId = matchId,
		QueueId = playlist.Id,
		UserIds = table.clone(plan.UserIds),
		Settings = settings,
		TeamMeans = table.clone(plan.TeamMeans),
		Dev = dev,
	})
	for _, userId in plan.UserIds do
		publishUser(userId)
	end
	return true
end

local function formationPass(): number
	if active ~= nil or not matchServiceIdle() then
		return 0 -- phase 1: one match per server
	end
	local now = serverNow()
	for _, playlist in rankedPlaylists() do
		if (retryAt[playlist.Id] or 0) > now then
			continue
		end
		local candidates = candidatesFor(playlist)
		if #candidates == 0 then
			continue
		end
		local plan = RankedFormer.Form({
			QueueId = playlist.Id,
			ModeId = playlist.ModeId :: string,
			TeamSize = playlist.TeamSize,
			MaxPlayers = playlist.MaxPlayers,
		}, candidates, now, {
			BotFill = isDevPlaylist(playlist),
			BotFillAfter = RankedConfig.Studio.BotFillAfter,
			BotRating = RankedConfig.Rating.BotRating.Rating,
		})
		if plan and launch(plan, playlist, now) then
			return 1
		end
	end
	return 0
end

------------------------------------------------------------------------------------------------
-- Event handlers
------------------------------------------------------------------------------------------------

local function onPhaseChanged(newPhase: string, _oldPhase: string)
	local tracker = active
	if tracker == nil then
		return
	end
	if newPhase == "Playing" then
		tracker:MarkPlaying(os.clock())
		for _, userId in tracker:GetUserIds() do
			local player = Players:GetPlayerByUserId(userId)
			local id = if player then player:GetAttribute(Keys.PlayerAttributes.CombatantId) else nil
			if type(id) == "number" then
				tracker:NoteCombatant(userId, id)
			end
		end
	elseif (newPhase == "Lobby" or newPhase == "Waiting") and not tracker.Ended then
		voidActive("Aborted")
	end
end

local function onMatchEnded(results: MatchResults)
	local tracker = active
	if tracker == nil or type(results) ~= "table" or results.MatchId ~= tracker.MatchId then
		return
	end
	finishMatch(tracker, results)
end

local function onPlayerAdded(player: Player)
	-- (audit 2026-11-13, decision 6) profile-backed: a profile still loading is read on DataService.ProfileLoaded instead
	if profileBacked() == nil or DataService:IsLoaded(player) then
		loadRecord(player)
	end
	local tracker = active
	if tracker ~= nil and tracker:GetPresence(player.UserId) == "Disconnected" then
		if tracker:Reconnected(player.UserId, os.clock()) then
			log:Info("ranked match %s: %d rejoined within the grace window", tracker.MatchId, player.UserId)
		end
	end
	task.defer(function()
		if player.Parent ~= nil and ladder ~= nil then
			sendLeaderboard(player)
		end
	end)
end

local function onPlayerRemoving(player: Player)
	local userId = player.UserId
	local tracker = active
	if tracker ~= nil and tracker:IsRated(userId) and tracker:Disconnected(userId, os.clock()) then
		log:Info(
			"ranked match %s: %d left; %d s to rejoin",
			tracker.MatchId,
			userId,
			overrides.ReconnectGrace or RankedConfig.Abandon.ReconnectGrace
		)
	end
	loadFailedAt[userId] = nil
	announced[userId] = nil
	lastResults[userId] = nil
	pendingPublish[player] = nil
	if not (tracker ~= nil and tracker:IsRated(userId)) then
		cache[userId] = nil
		writeGeneration[userId] = nil
	end
end

--[[
	(Chat 28) MatchService.ParticipantLeft: a QUIT MATCH from the tracked ranked match is an abandon
	at once (the player chose to leave: no reconnect grace), rated like an expired grace (loss, extra
	points, no protection, escalating lockout; a remake inside the remake window). Disconnects keep
	their grace through PlayerRemoving.
]]
local function onParticipantLeft(info: any)
	local tracker = active
	if tracker == nil or type(info) ~= "table" or info.Reason ~= "Quit" or info.MatchId ~= tracker.MatchId then
		return
	end
	local userId = info.UserId
	if type(userId) ~= "number" or not tracker:IsRated(userId) or not tracker:Quit(userId, os.clock()) then
		return
	end
	log:Info(
		"ranked match %s: %d quit: abandon%s",
		tracker.MatchId,
		userId,
		if tracker.Remade then " (remake: the match will not be rated)" else ""
	)
	local summary = ResultResolver.abandonSummary(tracker, userId, if tracker.Dev then liveBots() else {})
	if summary then
		queueWrite(userId, summary, infoOf(tracker))
	end
	publishUser(userId)
end

local function onLevelChanged(player: Player, level: string)
	local tracker = active
	if tracker ~= nil and tracker:IsRated(player.UserId) and isExcludedLevel(level) then
		tracker:Flag(player.UserId, level)
		log:Warn("ranked match %s: %d reached security level %s and is excluded from rating", tracker.MatchId, player.UserId, level)
	end
	publish(player)
end

local function tick()
	for userId, failedAt in loadFailedAt do
		local player = Players:GetPlayerByUserId(userId)
		if player == nil then
			loadFailedAt[userId] = nil
		elseif os.clock() - failedAt >= RankedConfig.Storage.LoadRetryAfter and not loading[userId] then
			loadFailedAt[userId] = nil
			loadRecord(player)
		end
	end
	processQueue()
	local tracker = active
	if tracker ~= nil then
		processExpiry(tracker)
	end
	formationPass()
end

local function spawnLoop(interval: number, step: () -> ())
	maid:Add(task.spawn(function()
		while true do
			task.wait(interval)
			local ok, err = xpcall(step :: any, debug.traceback)
			if not ok then
				log:Warn("loop step failed: %s", tostring(err))
			end
		end
	end))
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

local function createStore(): (RankedStore.RankedStore, boolean)
	local storage = RankedConfig.Storage
	local function mock(why: string): (RankedStore.RankedStore, boolean)
		log:Info("ranked records use the in-memory sandbox (%s); nothing persists", why)
		return RankedStore.new({
			Kind = "Mock",
			Backend = RankedStore.newMockBackend(),
			KeyPrefix = RankedStoreNames.StudioKeyPrefix, -- (audit 2026-11-12, shared#47) server only
			Log = log,
		}),
			true
	end
	-- (audit 2026-11-13, decision 6) the one choice: RankedProfile.storeKind (Audit/Server/RankedProfile pins it)
	local kind = RankedProfile.storeKind(storage, isStudio())
	if kind == "Mock" then
		-- (wave H, Chat 35) one DataStore (the profile store): ranked never opens its own stores.
		return mock(if not storage.UseDataStores then "RankedConfig.Storage.UseDataStores is off" else "Studio: RankedConfig.Storage.StudioMode = Mock")
	end
	if kind == "Profile" then
		-- (audit 2026-11-13, decision 6) the records live in the player profiles (profile schema v15 `Ranked`, written through
		-- DataService:Update); no ranked DataStore is opened. One attempt per request: a profile that is not loaded here does
		-- not load by waiting (writeSummary sends those results to the player's ranked inbox instead).
		local access: RankedProfile.Access = {
			GetPlayer = function(userId: number): Player?
				return Players:GetPlayerByUserId(userId)
			end,
			Data = DataService,
			-- the profile store DataService resolved (its global exists record and StoreService's gift inboxes live there too)
			GetStore = function(): any
				local exists = DataService:GetItemExists()
				return if exists ~= nil then (exists :: any):GetStore() else nil
			end,
			InboxPrefix = RankedStoreNames.ProfileInboxPrefix,
		}
		profileAccess = access
		log:Info("ranked records live in the player profiles (DataService); no ranked DataStore is opened")
		return RankedStore.new({
			Kind = "Profile",
			Backend = RankedProfile.newBackend(access),
			KeyPrefix = "", -- the key is the UserId (RankedProfile.newBackend)
			Attempts = 1,
			Log = log,
		}),
			isStudio()
	end
	local name = if isStudio() then RankedStoreNames.StudioStoreName else RankedStoreNames.StoreName
	local ok, dataStore = pcall(function(): DataStore
		return DataStoreService:GetDataStore(name)
	end)
	if not ok then
		if isStudio() then
			return mock(tostring(dataStore))
		end
		error("RankedService: GetDataStore(" .. name .. ") failed: " .. tostring(dataStore), 0)
	end
	log:Info("ranked records use DataStore %q", name)
	return RankedStore.new({
		Kind = "DataStore",
		Backend = (dataStore :: any) :: RankedStore.Backend,
		KeyPrefix = if isStudio() then RankedStoreNames.StudioKeyPrefix else RankedStoreNames.KeyPrefix,
		Budget = function(kind: RankedStore.RequestKind): number
			return budget(if kind == "Get" then Enum.DataStoreRequestType.GetAsync else Enum.DataStoreRequestType.UpdateAsync)
		end,
		Log = log,
	}),
		isStudio()
end

function RankedService:Init()
	-- (audit 2026-11-13, round 4: Remove Ranked) removed: no store and no hooks (see the header)
	if not enabled then
		log:Info("ranked is removed (RankedConfig.Enabled = false): no ranked store, queue, match or messages")
		return
	end
	store, sandbox = createStore()
	maid:Add(MatchService.PhaseChanged:Connect(onPhaseChanged))
	maid:Add(MatchService.MatchEnded:Connect(onMatchEnded))
	maid:Add(MatchService.ParticipantLeft:Connect(onParticipantLeft))
	QueueService:SetJoinFilter(joinFilter)
	maid:Add(function()
		QueueService:SetJoinFilter(nil)
	end)
	maid:Add(QueueService.QueueChanged:Connect(function(queueId: string)
		local playlist = QueueConfig.Playlists[queueId]
		if playlist ~= nil and playlist.Ranked == true then
			task.defer(function()
				local ok, err = pcall(processQueue :: any)
				if not ok then
					log:Warn("ranked queue check failed: %s", tostring(err))
				end
			end)
		end
	end))
	maid:Add(PartyService.PartyChanged:Connect(function(partyId: string)
		local members: { number } = PartyService:GetMemberUserIds(partyId) or {}
		for _, userId in members do
			publishUser(userId)
		end
	end))
	maid:Add(SecurityService.LevelChanged:Connect(function(player: Player, level: string)
		onLevelChanged(player, level)
	end))
	-- (audit 2026-11-13, decision 6) profile-backed: the record is read (and the ranked inbox claimed) once the profile loads
	maid:Add(DataService.ProfileLoaded:Connect(function(player: Player)
		if profileBacked() ~= nil then
			loadRecord(player)
		end
	end))
	maid:Add(PlayerUtil.onPlayerAdded(onPlayerAdded))
	maid:Add(PlayerUtil.onPlayerRemoving(onPlayerRemoving))
end

function RankedService:Start()
	if not enabled then
		return -- (audit 2026-11-13, round 4: Remove Ranked) dormant: no loops
	end
	running = true
	spawnLoop(RankedConfig.Search.TickInterval, tick)
	spawnLoop(RankedConfig.Storage.PendingRetryInterval, retryPendingWrites)
	spawnLoop(RankedConfig.Leaderboard.FlushInterval, function()
		ladderStep(false)
	end)
	log:Info(
		"ranked ready: season %d, %d playlist(s)%s",
		currentSeason().Id,
		#rankedPlaylists(),
		if isStudio() then ", Studio: sandbox store, NoRewards, DevRanked bot fill" else ""
	)
end

-- Server shutdown. (audit 2026-11-13, round 4: server_match#17) The running ranked match is no longer dropped whole: its
-- rated players who are no longer in the server (and anyone whose reconnect grace already ran out) are rated as abandons
-- now, as when a grace runs out (RankedStop.abandonsAtStop: ResultResolver.abandonSummary, a loss with the abandon penalty,
-- written like every result). For the players still here the match is void, as before: no rating change, an unrated
-- result (Reason ServerShutdown). Failed result writes get one last try, then Stop waits for the result writes in flight,
-- at most RankedStop.WriteDeadline seconds (BindToClose's budget is shared with DataService's profile saves, which run
-- after this), and logs the ones still running or lost. Queued ladder writes get one last try. With nothing in flight
-- (ranked off: the sandbox writes at once) it does not wait.
function RankedService:Stop()
	running = false
	if not enabled then
		return -- (audit 2026-11-13, round 4: Remove Ranked) dormant: nothing ran, nothing to write
	end
	local tracker = active
	if tracker ~= nil then
		local function isHere(userId: number): boolean
			return Players:GetPlayerByUserId(userId) ~= nil
		end
		local bots = if tracker.Dev then liveBots() else {}
		for _, abandon in RankedStop.abandonsAtStop(tracker, isHere, os.clock(), bots) do
			log:Info("ranked match %s: %d left before the server closed: abandon", tracker.MatchId, abandon.UserId)
			queueWrite(abandon.UserId, abandon.Summary, infoOf(tracker))
		end
	end
	voidActive("ServerShutdown")
	maid:Cleanup()
	if #pendingWrites > 0 then
		retryPendingWrites()
	end
	-- (audit 2026-11-13, round 4: server_match#17) the result writes still in flight, with a deadline
	local still = writes:Wait(RankedStop.WriteDeadline)
	if #still > 0 then
		log:Warn(
			"server closing: %d ranked result write(s) still running after %s s, not waited for: %s",
			#still,
			tostring(RankedStop.WriteDeadline),
			table.concat(still, ", ")
		)
	end
	if #pendingWrites > 0 then
		local lost: { string } = {}
		for _, write in pendingWrites do
			table.insert(lost, writeLabel(write))
		end
		log:Warn(
			"server closing: %d ranked result write(s) failed their last try and are lost: %s",
			#lost,
			table.concat(lost, ", ")
		)
	end
	local board = ladder
	if board ~= nil and board:PendingCount() > 0 then
		board:Flush(RankedConfig.Leaderboard.WritesPerFlush * 2)
	end
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

function RankedService:GetStatus(player: Player): RankedStatus
	assertPlayer(player, "GetStatus")
	return buildStatus(player)
end

function RankedService:GetLastResult(player: Player): RankedMatchResult?
	assertPlayer(player, "GetLastResult")
	return lastResults[player.UserId]
end

-- Whether `player` (with their party) may queue ranked now, and why not.
function RankedService:CanQueue(player: Player): (boolean, string?)
	assertPlayer(player, "CanQueue")
	local block = groupBlock(groupOf(player))
	return block == nil, block
end

-- A copy of the cached ranked record (online players and players of the running ranked match).
function RankedService:GetRecord(userId: number): Record?
	local entry = cache[userId]
	return if entry then RankedRecord.copy(entry.Record) else nil
end

-- Reads the stored record (yields; tests and tools). nil when the player never played ranked.
function RankedService:LoadRecordAsync(userId: number): Record?
	if store == nil then
		return nil -- (audit 2026-11-13, round 4: Remove Ranked) dormant: no store is opened
	end
	local ok, data = getStore():LoadAsync(userId)
	if not ok or data == nil then
		return nil
	end
	return (RankedRecord.reconcile(data, currentSeason().Id, unixNow()))
end

export type ActiveMatchInfo = {
	MatchId: string,
	QueueId: string,
	ModeId: string,
	Dev: boolean,
	UserIds: { number },
	Presence: { [number]: string },
	Remade: boolean,
}

function RankedService:GetActiveMatch(): ActiveMatchInfo?
	local tracker = active
	if tracker == nil then
		return nil
	end
	local presence: { [number]: string } = {}
	for _, userId in tracker:GetUserIds() do
		presence[userId] = tracker:GetPresence(userId) or "Present"
	end
	return {
		MatchId = tracker.MatchId,
		QueueId = tracker.QueueId,
		ModeId = tracker.ModeId,
		Dev = tracker.Dev,
		UserIds = tracker:GetUserIds(),
		Presence = presence,
		Remade = tracker.Remade,
	}
end

function RankedService:IsRankedMatch(matchId: string): boolean
	return rankedMatchIds[matchId] == true
end

function RankedService:GetLeaderboard(): RankedLeaderboard
	return leaderboardPayload()
end

function RankedService:IsSandbox(): boolean
	return sandbox
end

--[[
	The season reward hook: `handler(player, { SeasonId, Tier })` runs for every pending season
	reward when a player's record is loaded (after a soft reset); returning true claims it (removed
	from the record), anything else keeps it pending. SeasonRewardEarned fires either way.
]]
function RankedService:SetSeasonRewardHandler(handler: RewardHandler?)
	rewardHandler = handler
end

-- One queue check + formation pass now (tests / tools). Returns matches launched.
function RankedService:RunFormationPass(): number
	if not enabled then
		return 0 -- (audit 2026-11-13, round 4: Remove Ranked)
	end
	processQueue()
	return formationPass()
end

------------------------------------------------------------------------------------------------
-- Studio-only test hooks
------------------------------------------------------------------------------------------------

local function assertStudio(method: string)
	if not isStudio() then
		error("RankedService:" .. method .. " is Studio-only", 3)
	end
end

function RankedService:SetTestOverrides(value: TestOverrides?)
	assertStudio("SetTestOverrides")
	overrides = value or {}
end

-- Runs the leave path for a rated player without disconnecting them.
function RankedService:SimulateDisconnect(userId: number): boolean
	assertStudio("SimulateDisconnect")
	local tracker = active
	return tracker ~= nil and tracker:Disconnected(userId, os.clock())
end

function RankedService:SimulateReconnect(userId: number): boolean
	assertStudio("SimulateReconnect")
	local tracker = active
	return tracker ~= nil and tracker:Reconnected(userId, os.clock())
end

-- Flushes queued ladder writes, re-reads the ladder and broadcasts it. Yields.
function RankedService:RefreshLeaderboardAsync(): RankedLeaderboard
	assertStudio("RefreshLeaderboardAsync")
	ladderStep(true)
	return leaderboardPayload()
end

-- Clears the sandbox store and caches (sandbox only).
function RankedService:ResetSandbox()
	assertStudio("ResetSandbox")
	if not enabled then
		error("RankedService:ResetSandbox: ranked is removed (RankedConfig.Enabled = false)", 2) -- (audit 2026-11-13, round 4: Remove Ranked)
	end
	if not sandbox then
		error("RankedService:ResetSandbox: the store is not the sandbox", 2)
	end
	store = RankedStore.new({
		Kind = "Mock",
		Backend = RankedStore.newMockBackend(),
		KeyPrefix = RankedStoreNames.StudioKeyPrefix, -- (audit 2026-11-12, shared#47) the Studio keys
		Log = log,
	})
	table.clear(cache)
	table.clear(lastResults)
	table.clear(loadFailedAt)
	ladder = nil
	ladderSeason = 0
	for _, player in Players:GetPlayers() do
		loadRecord(player)
	end
end

function RankedService:IsRunning(): boolean
	return running
end

return RankedService
