--!strict
--[[
	QueueCore — queue membership rules with no Roblox services: join / leave per playlist, party
	rules (leader queues the whole party, party size per playlist, ready check), eligibility (not in
	a custom lobby or a running match), search timeout, QueueStatus publishing and party-change
	cancellation. Local entries are mirrored into a QueuePool (LocalQueuePool now, the MemoryStore
	pool in phase 2) that MatchmakingService forms matches from.

	QueueService wires one QueueCore to remotes, PartyService and Players; specs drive it directly.
	(matchmaking 2026-10-20, BACKEND D2-D3) A formed match shows "Found" (MATCH FOUND!) until the server calls the
	teleport (SetJoining: "Joining", held while the teleport and its retries run); a failed teleport re-queues the
	player with the original search start (Join's EnqueuedAt option) and the reason "TeleportFailed".
	Owner: Chat 21.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Validate = require(script.Parent.Parent.PartyService.SocialKit.Validate)
local QueueTypes = require(script.Parent.QueueTypes)

type QueueStatus = NetTypes.QueueStatus
type QueueEntry = QueueTypes.QueueEntry
type QueuePool = QueueTypes.QueuePool
type Playlist = QueueConfig.Playlist

export type Severity = "Info" | "Low" | "Medium" | "High"
export type Reporter = (player: Player?, category: string, severity: Severity, detail: string?) -> ()

-- What QueueCore needs from parties (PartyService / PartyCore, or a fake).
export type PartyPort = {
	GetPartyIdOf: (userId: number) -> string?,
	GetLeaderUserId: (partyId: string) -> number?,
	GetMemberUserIds: (partyId: string) -> { number }?,
	AreAllReady: (partyId: string) -> boolean,
}

export type Eligibility = (player: Player) -> (boolean, string?)
-- (Chat 28) Playlist-aware check of a whole search group, run by Join before the search exists
-- (RankedService: ranked refusals never start a search). userIds[1] is the requesting player.
export type JoinFilter = (player: Player, playlist: Playlist, userIds: { number }) -> (boolean, string?)
export type WaitEstimator = (entry: QueueEntry) -> number?
export type QueueSettings = typeof(QueueConfig.Queue)

-- (matchmaking 2026-10-20) Hold: seconds "Found" lasts (default FoundHold; a teleporting match holds it until the
-- teleport, SetJoining).
export type FoundInfo = { MatchId: string, Teleporting: boolean, Hold: number? }
-- (matchmaking 2026-10-20) Join options: a re-queue keeps its original search start and says why.
export type JoinOptions = { EnqueuedAt: number?, Reason: string? }

export type Deps = {
	Now: () -> number,
	FindPlayer: (userId: number) -> Player?,
	Publish: (player: Player, status: QueueStatus) -> (),
	Parties: PartyPort,
	Pool: QueuePool,
	Playlists: { [string]: Playlist }?, -- default QueueConfig.Playlists
	Settings: QueueSettings?, -- default QueueConfig.Queue
	RequireReadyToQueue: boolean?, -- default QueueConfig.Party.RequireReadyToQueue
	FoundHold: number?, -- default QueueConfig.Matchmaking.FoundHold
	SoloCooldown: number?, -- (matchmaking 2026-10-20) default QueueConfig.Matchmaking.SoloCooldown
	Spawn: ((fn: () -> ()) -> ())?, -- runs pool writes (they yield in phase 2); default inline
	IsPlaylistAvailable: ((playlist: Playlist) -> (boolean, string?))?,
	Report: Reporter?,
	Changed: ((queueId: string) -> ())?,
	JobId: string?,
	Log: Log.Logger?,
	-- (audit 2026-11-14, round 8: Regions) the region bucket of a search led by this player (RegionFirst on:
	-- QueueService's background lookup; must not yield); nil (today) = searches carry no region
	RegionOf: ((userId: number) -> string?)?,
}

type FoundRecord = { QueueId: string, State: "Found" | "Joining", Until: number, EnqueuedAt: number? }
type Rejection = { Category: string, Severity: Severity }

local MAX_QUEUE_ID_LENGTH = 64
local MAX_PAYLOAD_KEYS = 4

local REJECTIONS: { [string]: Rejection } = {
	InvalidPayload = { Category = "Queue.Payload", Severity = "Medium" },
	InvalidQueue = { Category = "Queue.Payload", Severity = "Medium" },
	NotLeader = { Category = "Queue.NotLeader", Severity = "Low" },
}
local DEFAULT_REJECTION: Rejection = { Category = "Queue.Rejected", Severity = "Info" }

local QueueCore = {}
QueueCore.__index = QueueCore

type QueueCoreData = {
	_now: () -> number,
	_findPlayer: (userId: number) -> Player?,
	_publish: (player: Player, status: QueueStatus) -> (),
	_parties: PartyPort,
	_pool: QueuePool,
	_playlists: { [string]: Playlist },
	_settings: QueueSettings,
	_requireReady: boolean,
	_foundHold: number,
	_soloCooldown: number,
	_soloAt: { [number]: number }, -- (matchmaking 2026-10-20) UserId -> when their last solo search started
	_spawn: (fn: () -> ()) -> (),
	_isAvailable: ((playlist: Playlist) -> (boolean, string?))?,
	_report: Reporter?,
	_changed: ((queueId: string) -> ())?,
	_jobId: string?,
	_log: Log.Logger,
	_regionOf: ((userId: number) -> string?)?, -- (audit 2026-11-14, round 8: Regions)
	_entries: { [string]: QueueEntry },
	_entryOf: { [number]: string },
	_found: { [number]: FoundRecord },
	_eligibility: Eligibility?,
	_joinFilter: JoinFilter?,
	_estimator: WaitEstimator?,
	_sequence: number,
	_lastRefresh: number,
}

export type QueueCore = typeof(setmetatable({} :: QueueCoreData, QueueCore))

local function inline(fn: () -> ())
	fn()
end

local function sameSet(a: { number }, b: { number }): boolean
	if #a ~= #b then
		return false
	end
	for _, id in a do
		if table.find(b, id) == nil then
			return false
		end
	end
	return true
end

local function byAge(a: QueueEntry, b: QueueEntry): boolean
	if a.EnqueuedAt ~= b.EnqueuedAt then
		return a.EnqueuedAt < b.EnqueuedAt
	end
	return a.EntryId < b.EntryId
end

function QueueCore.new(deps: Deps): QueueCore
	assert(type(deps) == "table", "QueueCore.new: deps table required")
	assert(type(deps.Now) == "function", "QueueCore.new: deps.Now required")
	assert(type(deps.FindPlayer) == "function", "QueueCore.new: deps.FindPlayer required")
	assert(type(deps.Publish) == "function", "QueueCore.new: deps.Publish required")
	assert(type(deps.Parties) == "table", "QueueCore.new: deps.Parties required")
	assert(type(deps.Pool) == "table", "QueueCore.new: deps.Pool required")
	local requireReady = deps.RequireReadyToQueue
	if requireReady == nil then
		requireReady = QueueConfig.Party.RequireReadyToQueue
	end
	local self: QueueCoreData = {
		_now = deps.Now,
		_findPlayer = deps.FindPlayer,
		_publish = deps.Publish,
		_parties = deps.Parties,
		_pool = deps.Pool,
		_playlists = deps.Playlists or QueueConfig.Playlists,
		_settings = deps.Settings or QueueConfig.Queue,
		_requireReady = requireReady :: boolean,
		_foundHold = deps.FoundHold or QueueConfig.Matchmaking.FoundHold,
		_soloCooldown = deps.SoloCooldown or QueueConfig.Matchmaking.SoloCooldown,
		_soloAt = {},
		_spawn = deps.Spawn or inline,
		_isAvailable = deps.IsPlaylistAvailable,
		_report = deps.Report,
		_changed = deps.Changed,
		_jobId = deps.JobId,
		_regionOf = deps.RegionOf, -- (audit 2026-11-14, round 8: Regions)
		_log = deps.Log or Log.new("QueueCore"),
		_entries = {},
		_entryOf = {},
		_found = {},
		_eligibility = nil,
		_joinFilter = nil,
		_estimator = nil,
		_sequence = 0,
		_lastRefresh = deps.Now(),
	}
	return setmetatable(self, QueueCore)
end

------------------------------------------------------------------------------------------------
-- Internal
------------------------------------------------------------------------------------------------

function QueueCore._notifyChanged(self: QueueCore, queueId: string)
	local changed = self._changed
	if changed then
		changed(queueId)
	end
end

function QueueCore._cancel(self: QueueCore, entry: QueueEntry, reason: string)
	if self._entries[entry.EntryId] ~= entry then
		return
	end
	self._entries[entry.EntryId] = nil
	for _, userId in entry.UserIds do
		if self._entryOf[userId] == entry.EntryId then
			self._entryOf[userId] = nil
		end
	end
	local pool = self._pool
	if not entry.Solo then -- (matchmaking 2026-10-20) a solo search never reached the pool
		self._spawn(function()
			pool:Unpublish(entry.QueueId, entry.EntryId)
		end)
	end
	self._log:Debug("search %s cancelled: %s", entry.EntryId, reason)
	for _, userId in entry.UserIds do
		self:PublishStatus(userId, reason) -- (Chat 27B) why the search ended
	end
	self:_notifyChanged(entry.QueueId)
end

-- (audit 2026-11-14, round 8: Regions) The region bucket a search led by `userId` carries: RegionOf's answer when it
-- is a bucket code (QueueCore.IsRegion), else nil (unknown: fits any region). Without RegionOf (RegionFirst off,
-- today) always nil, so searches are exactly as before.
function QueueCore._leaderRegion(self: QueueCore, userId: number): string?
	local regionOf = self._regionOf
	if regionOf == nil then
		return nil
	end
	local ok, region = pcall(regionOf, userId)
	if ok and QueueCore.IsRegion(region) then
		return region
	end
	return nil
end

function QueueCore._reject(self: QueueCore, player: Player, action: string, reason: string?)
	local why = reason or "Rejected"
	local rejection = REJECTIONS[why] or DEFAULT_REJECTION
	local report = self._report
	if report then
		report(player, rejection.Category, rejection.Severity, action .. ": " .. why)
	end
	self:PublishStatus(player.UserId, why) -- (Chat 27B) why the request was refused
end

------------------------------------------------------------------------------------------------
-- Actions
------------------------------------------------------------------------------------------------

--[[
	Queues the player (solo) or their whole party (leader only). Returns (ok, reason).
	Re-queueing for another playlist replaces the previous search.
]]
function QueueCore.Join(self: QueueCore, player: Player, queueId: string, options: JoinOptions?): (boolean, string?)
	if not Validate.isId(queueId, MAX_QUEUE_ID_LENGTH) then
		return false, "InvalidQueue"
	end
	local playlist = self._playlists[queueId]
	if playlist == nil then
		return false, "UnknownQueue"
	end
	if not playlist.Queueable then
		return false, "NotQueueable"
	end
	local isAvailable = self._isAvailable
	if isAvailable then
		local ok, reason = isAvailable(playlist)
		if not ok then
			return false, reason or "PlaylistUnavailable"
		end
	end

	local userId = player.UserId
	local partyId = self._parties.GetPartyIdOf(userId)
	local userIds: { number } = { userId }
	if partyId ~= nil then
		if self._parties.GetLeaderUserId(partyId) ~= userId then
			return false, "NotLeader"
		end
		local members = self._parties.GetMemberUserIds(partyId)
		if members == nil then
			return false, "NotInParty"
		end
		for _, memberId in members do
			if memberId ~= userId then
				table.insert(userIds, memberId)
			end
		end
		if #userIds > playlist.MaxPartySize then
			return false, "PartyTooLarge"
		end
		if self._requireReady and not self._parties.AreAllReady(partyId) then
			return false, "PartyNotReady"
		end
	end

	local eligibility = self._eligibility
	for _, memberId in userIds do
		local member = if memberId == userId then player else self._findPlayer(memberId)
		if member == nil then
			return false, "MemberUnavailable"
		end
		if eligibility then
			local ok, reason = eligibility(member)
			if not ok then
				return false, reason or "NotEligible"
			end
		end
	end

	local existing = self:GetEntryOf(userId)
	if
		existing ~= nil
		and existing.QueueId == queueId
		and existing.PartyId == partyId
		and existing.LeaderUserId == userId
		and sameSet(existing.UserIds, userIds)
	then
		return false, "AlreadyQueued"
	end
	-- (Chat 28) The playlist's own rules (ranked) refuse before anything changes: no search starts,
	-- a running search is kept. A failing filter refuses (fail closed).
	local joinFilter = self._joinFilter
	if joinFilter then
		local called, ok, reason = pcall(joinFilter, player, playlist, table.clone(userIds))
		if not called then
			self._log:Warn("join filter failed for %s: %s", queueId, tostring(ok))
			return false, "JoinCheckFailed"
		elseif not ok then
			return false, if type(reason) == "string" then reason else "NotEligible"
		end
	end
	-- (matchmaking 2026-10-20) a Solo playlist reserves a match server for every search: one per player per
	-- SoloCooldown seconds
	local solo = playlist.Solo == true
	if solo then
		local last = self._soloAt[userId]
		if last ~= nil and self._now() - last < self._soloCooldown then
			return false, "Cooldown"
		end
	end
	for _, memberId in userIds do
		local previous = self:GetEntryOf(memberId)
		if previous then
			self:_cancel(previous, "Requeued")
		end
	end

	self._sequence += 1
	local entry: QueueEntry = {
		EntryId = (if partyId then "P:" .. partyId else "S:" .. tostring(userId)) .. ":" .. tostring(self._sequence),
		QueueId = queueId,
		PartyId = partyId,
		LeaderUserId = userId,
		UserIds = userIds,
		-- (matchmaking 2026-10-20) a re-queue after a failed teleport keeps its place
		EnqueuedAt = if options ~= nil and options.EnqueuedAt ~= nil then options.EnqueuedAt else self._now(),
		SourceJobId = self._jobId,
		Solo = if solo then true else nil,
		Region = self:_leaderRegion(userId), -- (audit 2026-11-14, round 8: Regions) nil with RegionFirst off (today)
	}
	if solo then
		self._soloAt[userId] = entry.EnqueuedAt
	end
	self._entries[entry.EntryId] = entry
	for _, memberId in userIds do
		self._entryOf[memberId] = entry.EntryId
		self._found[memberId] = nil
	end
	local pool = self._pool
	self._spawn(function()
		if solo then
			return -- (matchmaking 2026-10-20) kept local: this server launches it alone
		end
		local ok, err = pool:Publish(entry)
		if not ok and self._entries[entry.EntryId] == entry then
			self._log:Warn("could not publish search %s: %s", entry.EntryId, tostring(err))
			self:_cancel(entry, "QueueUnavailable")
		elseif ok and self._entries[entry.EntryId] ~= entry then
			-- Chat 24B (security Q1): cancelled while the publish was in flight (its Unpublish may have run
			-- first): take it back out, or matchmaking forms a match with a player who left the queue.
			pool:Unpublish(entry.QueueId, entry.EntryId)
		end
	end)
	for _, memberId in userIds do
		self:PublishStatus(memberId, if options ~= nil then options.Reason else nil)
	end
	self:_notifyChanged(queueId)
	return true, nil
end

-- Cancels the player's search (and their whole party's). Any member may cancel.
function QueueCore.Leave(self: QueueCore, player: Player, reason: string?): (boolean, string?)
	local entry = self:GetEntryOf(player.UserId)
	if entry == nil then
		return false, "NotQueued"
	end
	self:_cancel(entry, reason or "Left")
	return true, nil
end

-- A player left the server.
function QueueCore.RemoveUser(self: QueueCore, userId: number)
	local entry = self:GetEntryOf(userId)
	if entry then
		self:_cancel(entry, "MemberLeft")
	end
	self._found[userId] = nil
end

--[[
	A party changed: its search is cancelled when its members or leader no longer match the entry;
	members still searching solo (from before they joined) are cancelled too.
]]
function QueueCore.OnPartyChanged(self: QueueCore, partyId: string)
	local members = self._parties.GetMemberUserIds(partyId)
	local leader = self._parties.GetLeaderUserId(partyId)
	local stale: { QueueEntry } = {}
	for _, entry in self._entries do
		if entry.PartyId == partyId then
			if members == nil or leader ~= entry.LeaderUserId or not sameSet(members, entry.UserIds) then
				table.insert(stale, entry)
			end
		end
	end
	for _, entry in stale do
		self:_cancel(entry, "PartyChanged")
	end
	if members then
		for _, memberId in members do
			local entry = self:GetEntryOf(memberId)
			if entry and entry.PartyId ~= partyId then
				self:_cancel(entry, "JoinedParty")
			end
		end
	end
end

--[[
	Matchmaking formed a match with these entries: they stop searching locally and their players
	see "Found" for FoundHold seconds (info.Hold: a teleporting match keeps "Found" until SetJoining). Returns the
	entries it removed. The pool side is handled by the matchmaker.
]]
function QueueCore.MarkFound(self: QueueCore, entryIds: { string }, info: FoundInfo): { QueueEntry }
	local removed: { QueueEntry } = {}
	local now = self._now()
	for _, entryId in entryIds do
		local entry = self._entries[entryId]
		if entry then
			self._entries[entryId] = nil
			for _, userId in entry.UserIds do
				if self._entryOf[userId] == entryId then
					self._entryOf[userId] = nil
				end
				self._found[userId] = {
					QueueId = entry.QueueId,
					-- (matchmaking 2026-10-20) MATCH FOUND!; "Joining" only once the teleport is called (SetJoining)
					State = "Found",
					Until = now + (info.Hold or self._foundHold),
					EnqueuedAt = entry.EnqueuedAt,
				}
				self:PublishStatus(userId)
			end
			table.insert(removed, entry)
			self:_notifyChanged(entry.QueueId)
		end
	end
	return removed
end

--[[
	(matchmaking 2026-10-20, BACKEND D3) The server calls TeleportAsync now: these found players see "Joining" for
	`hold` seconds (the teleport and its retries). `reason` = "TeleportRetry" on a retry.
]]
function QueueCore.SetJoining(self: QueueCore, userIds: { number }, hold: number, reason: string?)
	local now = self._now()
	for _, userId in userIds do
		local found = self._found[userId]
		if found then
			found.State = "Joining"
			found.Until = now + hold
			self:PublishStatus(userId, reason)
		end
	end
end

-- (matchmaking 2026-10-20) The found record of `userId` (playlist, state, the search's start), or nil.
function QueueCore.GetFound(self: QueueCore, userId: number): { QueueId: string, State: string, EnqueuedAt: number? }?
	local found = self._found[userId]
	if found == nil then
		return nil
	end
	return { QueueId = found.QueueId, State = found.State, EnqueuedAt = found.EnqueuedAt }
end

-- (matchmaking 2026-10-20) Ends a found record now (a teleport given up): Idle with `reason`.
function QueueCore.ClearFound(self: QueueCore, userId: number, reason: string?)
	if self._found[userId] ~= nil then
		self._found[userId] = nil
		self:PublishStatus(userId, reason)
	end
end

-- Search timeouts, Found -> Idle transitions and periodic EstimatedWait refreshes.
function QueueCore.Sweep(self: QueueCore)
	local now = self._now()
	local expired: { QueueEntry } = {}
	for _, entry in self._entries do
		if now - entry.EnqueuedAt >= self._settings.MaxSearchTime then
			table.insert(expired, entry)
		end
	end
	for _, entry in expired do
		self:_cancel(entry, "SearchTimeout")
	end
	local idle: { number } = {}
	for userId, found in self._found do
		if found.Until <= now then
			table.insert(idle, userId)
		end
	end
	for _, userId in idle do
		self._found[userId] = nil
		self:PublishStatus(userId)
	end
	-- (audit 2026-11-13, Lows: server_match#41) a solo cooldown that ran out is forgotten (the table only grew); a running
	-- one is kept, so Join refuses exactly as before (the per-server cooldown itself is unchanged)
	for userId, startedAt in self._soloAt do
		if now - startedAt >= self._soloCooldown then
			self._soloAt[userId] = nil
		end
	end
	if now - self._lastRefresh >= self._settings.StatusRefreshInterval then
		self._lastRefresh = now
		for userId in self._entryOf do
			self:PublishStatus(userId)
		end
	end
end

------------------------------------------------------------------------------------------------
-- Client entry points
------------------------------------------------------------------------------------------------

-- RequestJoinQueue (Types/Net.JoinQueueRequest), untrusted.
function QueueCore.HandleJoin(self: QueueCore, player: Player, payload: any): (boolean, string?)
	if type(payload) ~= "table" or Validate.countKeys(payload, MAX_PAYLOAD_KEYS) == nil then
		self:_reject(player, "Join", "InvalidPayload")
		return false, "InvalidPayload"
	end
	local queueId = payload.QueueId
	if not Validate.isId(queueId, MAX_QUEUE_ID_LENGTH) then
		self:_reject(player, "Join", "InvalidQueue")
		return false, "InvalidQueue"
	end
	local ok, reason = self:Join(player, queueId)
	if not ok then
		self:_reject(player, "Join", reason)
	end
	return ok, reason
end

-- RequestLeaveQueue (empty payload table), untrusted.
function QueueCore.HandleLeave(self: QueueCore, player: Player, payload: any): (boolean, string?)
	if type(payload) ~= "table" or Validate.countKeys(payload, MAX_PAYLOAD_KEYS) == nil then
		self:_reject(player, "Leave", "InvalidPayload")
		return false, "InvalidPayload"
	end
	local ok, reason = self:Leave(player)
	if not ok then
		self:_reject(player, "Leave", reason)
	end
	return ok, reason
end

------------------------------------------------------------------------------------------------
-- Hooks and queries
------------------------------------------------------------------------------------------------

-- MatchmakingService: refuse players in a custom lobby or a running match.
function QueueCore.SetEligibility(self: QueueCore, eligibility: Eligibility?)
	self._eligibility = eligibility
end

-- (Chat 28) RankedService: playlist-aware group check before a search starts (nil clears it).
function QueueCore.SetJoinFilter(self: QueueCore, filter: JoinFilter?)
	self._joinFilter = filter
end

function QueueCore.SetWaitEstimator(self: QueueCore, estimator: WaitEstimator?)
	self._estimator = estimator
end

-- MatchmakingService: a playlist is joinable only when its mode (and a map for it) exists.
function QueueCore.SetPlaylistAvailability(self: QueueCore, check: ((playlist: Playlist) -> (boolean, string?))?)
	self._isAvailable = check
end

function QueueCore.GetPlaylist(self: QueueCore, queueId: string): Playlist?
	return self._playlists[queueId]
end

function QueueCore.GetEntryOf(self: QueueCore, userId: number): QueueEntry?
	local entryId = self._entryOf[userId]
	return if entryId then self._entries[entryId] else nil
end

function QueueCore.GetEntry(self: QueueCore, entryId: string): QueueEntry?
	return self._entries[entryId]
end

-- This server's searching entries for a playlist, oldest first.
function QueueCore.GetEntries(self: QueueCore, queueId: string): { QueueEntry }
	local list: { QueueEntry } = {}
	for _, entry in self._entries do
		if entry.QueueId == queueId then
			table.insert(list, entry)
		end
	end
	table.sort(list, byAge)
	return list
end

function QueueCore.CountHumans(self: QueueCore, queueId: string): number
	local count = 0
	for _, entry in self._entries do
		if entry.QueueId == queueId then
			count += #entry.UserIds
		end
	end
	return count
end

function QueueCore.IsSearching(self: QueueCore, userId: number): boolean
	return self._entryOf[userId] ~= nil
end

--[[
	The player's QueueStatus. `reason` (Chat 27B) says why a request was refused or a search ended
	(the REJECTIONS / cancel reason strings listed in handoff 21, e.g. "SearchTimeout", "PartyChanged");
	nil for ordinary updates.
]]
function QueueCore.BuildStatus(self: QueueCore, userId: number, reason: string?): QueueStatus
	local entry = self:GetEntryOf(userId)
	if entry then
		local wait: number? = nil
		local estimator = self._estimator
		if estimator then
			local ok, value = pcall(estimator, entry)
			if ok and Validate.isFiniteNumber(value) then
				wait = math.max(0, value :: number)
			end
		end
		return {
			QueueId = entry.QueueId,
			State = "Searching",
			SearchStartedAt = entry.EnqueuedAt,
			EstimatedWait = wait,
			Reason = reason,
		}
	end
	local found = self._found[userId]
	if found then
		return { QueueId = found.QueueId, State = found.State, SearchStartedAt = nil, EstimatedWait = nil, Reason = reason }
	end
	return { QueueId = nil, State = "Idle", SearchStartedAt = nil, EstimatedWait = nil, Reason = reason }
end

function QueueCore.PublishStatus(self: QueueCore, userId: number, reason: string?)
	local player = self._findPlayer(userId)
	if player then
		self._publish(player, self:BuildStatus(userId, reason))
	end
end

-- (audit 2026-11-14, round 8: Regions) a region bucket code as searches carry it: 1-8 capital letters ("NA", "EU")
function QueueCore.IsRegion(value: any): boolean
	return type(value) == "string" and #value >= 1 and #value <= 8 and string.match(value, "^%u+$") ~= nil
end

-- (audit 2026-11-14, round 8: Regions) country code -> bucket lookups, one per RegionCountries table (weak keys)
local regionLookups: { [any]: { [string]: string } } = setmetatable({}, { __mode = "k" }) :: any

--[[
	(audit 2026-11-14, round 8: Regions) The region bucket of an ISO 3166 country code ("US" -> "NA", any case) in
	`countries` (bucket -> space-separated codes; default QueueConfig.Matchmaking.RegionCountries), or nil: not a code,
	or not listed.
]]
function QueueCore.RegionForCountry(country: any, countries: { [string]: string }?): string?
	if type(country) ~= "string" or #country ~= 2 then
		return nil
	end
	local source: any = countries or (QueueConfig.Matchmaking :: any).RegionCountries or {}
	local lookup = regionLookups[source]
	if lookup == nil then
		local built: { [string]: string } = {}
		for region, codes in source do
			if QueueCore.IsRegion(region) and type(codes) == "string" then
				for code in string.gmatch(codes, "%u%u") do
					built[code] = region
				end
			end
		end
		regionLookups[source] = built
		lookup = built
	end
	return (lookup :: { [string]: string })[string.upper(country)]
end

return QueueCore
