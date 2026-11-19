--!strict
--[[
	MemoryStoreQueuePool — the phase 2 QueuePool: one MemoryStoreService sorted map per playlist,
	shared by every lobby server. Every method YIELDS (MemoryStore calls), so callers run it in a
	spawned thread, never in Init/Start or a synchronous API.

	Maps (all names prefixed, default "Inkwave_"):
	  Queue_<QueueId>  key EntryId  -> { Entry, ClaimedBy?, ClaimedAt? }, sort key = EnqueuedAt
	  Leases           key QueueId  -> { Owner = JobId, ExpiresAt }  (one matchmaker per playlist)
	  Tickets          key "<JobId>|<UserId>" -> MatchTicket         (read by the player's server)
	(matchmaking 2026-10-20, BACKEND C7 / C8 / D4) A lobby server reads ALL its tickets in one GetRangeAsync
	(TakeTickets; the keys start with its JobId), gives a playlist's lease up when nobody searches it (ReleaseLease),
	and re-arms its own entries' EntryTtl (Refresh: a dead server's searches vanish within EntryTtl). A ticket posted
	without a JobId is keyed by the UserId alone (TakeTicket).
	Claims are per-entry UpdateAsync transforms (atomic on the MemoryStore side); a multi-entry
	claim is all-or-nothing with rollback. A claim older than ClaimTimeout is treated as abandoned
	(the claiming server died), so entries never get stuck until their TTL.
	`Store` is MemoryStoreService in live servers and SocialKit/MockMemoryStore in Studio and specs.
	Owner: Chat 21. Interface: QueueTypes.QueuePool.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Validate = require(script.Parent.Parent.PartyService.SocialKit.Validate)
local QueueTypes = require(script.Parent.QueueTypes)

type QueueEntry = QueueTypes.QueueEntry
type MatchTicket = QueueTypes.MatchTicket
type QueuePool = QueueTypes.QueuePool

export type Options = {
	Store: any, -- MemoryStoreService or a MockMemoryStore
	JobId: string, -- this server
	Now: () -> number, -- server time
	EntryTtl: number,
	LeaseDuration: number,
	TicketTtl: number,
	ClaimTimeout: number?, -- default LeaseDuration * 3
	Retries: number?, -- attempts per call, default 3
	RetryDelay: number?, -- seconds between attempts, default 0.5 (0 in specs)
	MapPrefix: string?,
	Log: Log.Logger?,
}

local MAX_ID_LENGTH = 128
local MAX_GROUP = 16
local MAX_RANGE = 200 -- GetRangeAsync's largest count
local MAX_TEAM_SIZE = 8

local MemoryStoreQueuePool = {}

-- (audit 2026-11-14, round 8: Regions) an entry's region bucket: 1-8 capital letters (QueueCore.IsRegion's rule);
-- any other value is dropped, so the entry searches with no region (fits any) and is never trusted further
local function isRegion(value: any): boolean
	return type(value) == "string" and #value >= 1 and #value <= 8 and string.match(value, "^%u+$") ~= nil
end

local function parseEntry(value: any): QueueEntry?
	if type(value) ~= "table" then
		return nil
	end
	local entry = value.Entry
	if type(entry) ~= "table" then
		return nil
	end
	if type(entry.EntryId) ~= "string" or #entry.EntryId == 0 or #entry.EntryId > MAX_ID_LENGTH then
		return nil
	end
	if type(entry.QueueId) ~= "string" or not Validate.isUserId(entry.LeaderUserId) then
		return nil
	end
	if not Validate.isArrayOf(entry.UserIds, MAX_GROUP, Validate.isUserId) or #entry.UserIds == 0 then
		return nil
	end
	if not Validate.isFiniteNumber(entry.EnqueuedAt) then
		return nil
	end
	if entry.PartyId ~= nil and type(entry.PartyId) ~= "string" then
		return nil
	end
	return {
		EntryId = entry.EntryId,
		QueueId = entry.QueueId,
		PartyId = entry.PartyId,
		LeaderUserId = entry.LeaderUserId,
		UserIds = table.clone(entry.UserIds),
		EnqueuedAt = entry.EnqueuedAt,
		SourceJobId = if type(entry.SourceJobId) == "string" then entry.SourceJobId else nil,
		Region = if isRegion(entry.Region) then entry.Region else nil, -- (audit 2026-11-14, round 8: Regions)
	}
end

local function parseTicket(value: any): MatchTicket?
	if type(value) ~= "table" then
		return nil
	end
	if
		type(value.MatchId) ~= "string"
		or type(value.QueueId) ~= "string"
		or type(value.ModeId) ~= "string"
		or type(value.MapId) ~= "string"
		or type(value.AccessCode) ~= "string"
		or not Validate.isInteger(value.PlaceId)
		or not Validate.isInteger(value.TeamId)
		or not Validate.isFiniteNumber(value.CreatedAt)
	then
		return nil
	end
	return {
		MatchId = value.MatchId,
		QueueId = value.QueueId,
		ModeId = value.ModeId,
		MapId = value.MapId,
		PlaceId = value.PlaceId,
		AccessCode = value.AccessCode,
		TeamId = value.TeamId,
		CreatedAt = value.CreatedAt,
		-- (matchmaking 2026-10-20)
		TeamSize = if Validate.isInteger(value.TeamSize) and value.TeamSize >= 1 and value.TeamSize <= MAX_TEAM_SIZE
			then value.TeamSize
			else nil,
		Late = if value.Late == true then true else nil,
	}
end

local function entryRecord(entry: QueueEntry): { [string]: any }
	return {
		EntryId = entry.EntryId,
		QueueId = entry.QueueId,
		PartyId = entry.PartyId,
		LeaderUserId = entry.LeaderUserId,
		UserIds = table.clone(entry.UserIds),
		EnqueuedAt = entry.EnqueuedAt,
		SourceJobId = entry.SourceJobId,
		Region = entry.Region, -- (audit 2026-11-14, round 8: Regions) nil (RegionFirst off) writes no key: records as today
	}
end

function MemoryStoreQueuePool.new(options: Options): QueuePool
	assert(type(options) == "table" and options.Store ~= nil, "MemoryStoreQueuePool.new: Store required")
	assert(type(options.JobId) == "string" and #options.JobId > 0, "MemoryStoreQueuePool.new: JobId required")
	local store = options.Store
	local jobId = options.JobId
	local now = options.Now
	local prefix = options.MapPrefix or "Inkwave_"
	local retries = options.Retries or 3
	local retryDelay = options.RetryDelay or 0.5
	local claimTimeout = options.ClaimTimeout or options.LeaseDuration * 3
	local log = options.Log or Log.new("MemoryStoreQueuePool")
	local pool = { Kind = "MemoryStore" }

	local function queueMap(queueId: string): any
		return store:GetSortedMap(prefix .. "Queue_" .. queueId)
	end

	-- Runs `call` with retries; returns (ok, result).
	local function attempt(label: string, call: () -> any): (boolean, any)
		local lastError: any = nil
		for try = 1, retries do
			local ok, result = pcall(call)
			if ok then
				return true, result
			end
			lastError = result
			if try < retries and retryDelay > 0 then
				task.wait(retryDelay * try)
			end
		end
		log:Warn("MemoryStore %s failed after %d attempt(s): %s", label, retries, tostring(lastError))
		return false, lastError
	end

	local function claimIsLive(value: any): boolean
		return type(value) == "table"
			and value.ClaimedBy ~= nil
			and type(value.ClaimedAt) == "number"
			and now() - value.ClaimedAt < claimTimeout
	end

	function pool.Publish(_self: QueuePool, entry: QueueEntry): (boolean, string?)
		local record = entryRecord(entry)
		if record.SourceJobId == nil then
			record.SourceJobId = jobId
		end
		local ok, err = attempt("Publish", function()
			return queueMap(entry.QueueId):SetAsync(entry.EntryId, { Entry = record }, options.EntryTtl, entry.EnqueuedAt)
		end)
		if not ok then
			return false, tostring(err)
		end
		return true, nil
	end

	function pool.Unpublish(_self: QueuePool, queueId: string, entryId: string)
		attempt("Unpublish", function()
			return queueMap(queueId):RemoveAsync(entryId)
		end)
	end

	function pool.Snapshot(_self: QueuePool, queueId: string, limit: number): { QueueEntry }
		local count = math.clamp(math.floor(limit), 1, 200)
		local ok, items = attempt("Snapshot", function()
			return queueMap(queueId):GetRangeAsync(Enum.SortDirection.Ascending, count)
		end)
		local list: { QueueEntry } = {}
		if not ok or type(items) ~= "table" then
			return list
		end
		for _, item in items do
			if type(item) == "table" and not claimIsLive(item.value) then
				local entry = parseEntry(item.value)
				if entry and entry.QueueId == queueId then
					table.insert(list, entry)
				end
			end
		end
		table.sort(list, function(a: QueueEntry, b: QueueEntry)
			if a.EnqueuedAt ~= b.EnqueuedAt then
				return a.EnqueuedAt < b.EnqueuedAt
			end
			return a.EntryId < b.EntryId
		end)
		return list
	end

	local function releaseOne(queueId: string, entryId: string, matchId: string)
		attempt("Release", function()
			return queueMap(queueId):UpdateAsync(entryId, function(value: any, sortKey: any)
				if type(value) ~= "table" or value.ClaimedBy ~= matchId then
					return nil
				end
				value.ClaimedBy = nil
				value.ClaimedAt = nil
				return value, sortKey
			end, options.EntryTtl)
		end)
	end

	function pool.Claim(_self: QueuePool, queueId: string, entryIds: { string }, matchId: string): boolean
		local claimed: { string } = {}
		for _, entryId in entryIds do
			local ok, result = attempt("Claim", function()
				return queueMap(queueId):UpdateAsync(entryId, function(value: any, sortKey: any)
					-- (audit 2026-11-13, Lows: server_match#41) our own earlier claim (a retry after a call that wrote it but reported an
					-- error) is ours: claimed again, not refused as another matchmaker's (it stayed claimed until ClaimTimeout)
					if type(value) ~= "table" or parseEntry(value) == nil or (claimIsLive(value) and value.ClaimedBy ~= matchId) then
						return nil -- gone, malformed or already claimed by another matchmaker
					end
					value.ClaimedBy = matchId
					value.ClaimedAt = now()
					return value, sortKey
				end, options.EntryTtl)
			end)
			if not ok or type(result) ~= "table" or result.ClaimedBy ~= matchId then
				if not ok then
					-- (audit 2026-11-13, Lows: server_match#41) a call that failed may still have written our claim: released too
					-- (Release clears only a claim made under matchId)
					releaseOne(queueId, entryId, matchId)
				end
				for _, done in claimed do
					releaseOne(queueId, done, matchId)
				end
				return false
			end
			table.insert(claimed, entryId)
		end
		return true
	end

	function pool.Release(_self: QueuePool, queueId: string, entryIds: { string }, matchId: string)
		for _, entryId in entryIds do
			releaseOne(queueId, entryId, matchId)
		end
	end

	function pool.Remove(_self: QueuePool, queueId: string, entryIds: { string })
		for _, entryId in entryIds do
			attempt("Remove", function()
				return queueMap(queueId):RemoveAsync(entryId)
			end)
		end
	end

	function pool.AcquireLease(_self: QueuePool, queueId: string): boolean
		local ok, result = attempt("AcquireLease", function()
			return store:GetSortedMap(prefix .. "Leases"):UpdateAsync(queueId, function(value: any): any
				local current = now()
				if type(value) == "table" and value.Owner ~= jobId and type(value.ExpiresAt) == "number" and value.ExpiresAt > current then
					return nil -- another server leads this playlist
				end
				return { Owner = jobId, ExpiresAt = current + options.LeaseDuration }
			end, options.LeaseDuration * 2)
		end)
		return ok and type(result) == "table" and result.Owner == jobId
	end

	-- (matchmaking 2026-10-20, D4) keyed "<JobId>|<UserId>" when the player's lobby server is known
	function pool.PostTicket(_self: QueuePool, userId: number, ticket: MatchTicket, targetJobId: string?): boolean
		local key = if type(targetJobId) == "string" and #targetJobId > 0
			then targetJobId .. "|" .. tostring(userId)
			else tostring(userId)
		local ok = attempt("PostTicket", function()
			return store:GetSortedMap(prefix .. "Tickets"):SetAsync(key, ticket, options.TicketTtl)
		end)
		return ok
	end

	function pool.TakeTicket(_self: QueuePool, userId: number): MatchTicket?
		local key = tostring(userId)
		local tickets = store:GetSortedMap(prefix .. "Tickets")
		local ok, value = attempt("TakeTicket", function()
			return tickets:GetAsync(key)
		end)
		if not ok or value == nil then
			return nil
		end
		attempt("TakeTicket.Remove", function()
			return tickets:RemoveAsync(key)
		end)
		return parseTicket(value)
	end

	-- (matchmaking 2026-10-20, D4) every ticket for the lobby server `targetJobId`, in ONE ranged read (one request
	-- unit per ticket found, one when there is none), each removed once read.
	function pool.TakeTickets(_self: QueuePool, targetJobId: string): { [number]: MatchTicket }
		local found: { [number]: MatchTicket } = {}
		local tickets = store:GetSortedMap(prefix .. "Tickets")
		local lower = targetJobId .. "|"
		local ok, items = attempt("TakeTickets", function()
			return tickets:GetRangeAsync(Enum.SortDirection.Ascending, MAX_RANGE, { key = lower }, { key = targetJobId .. "}" })
		end)
		if not ok or type(items) ~= "table" then
			return found
		end
		for _, item in items do
			local key = if type(item) == "table" then item.key else nil
			if type(key) == "string" and string.sub(key, 1, #lower) == lower then
				attempt("TakeTickets.Remove", function()
					return tickets:RemoveAsync(key)
				end)
				local userId = tonumber(string.sub(key, #lower + 1))
				local ticket = parseTicket(item.value)
				if userId ~= nil and Validate.isUserId(userId) and ticket ~= nil then
					found[userId] = ticket
				end
			end
		end
		return found
	end

	-- (matchmaking 2026-10-20, C8) nobody searches the playlist any more: our lease ends now (the next server that
	-- needs it takes it at once); a lease held by another server is left alone.
	function pool.ReleaseLease(_self: QueuePool, queueId: string)
		attempt("ReleaseLease", function()
			return store:GetSortedMap(prefix .. "Leases"):UpdateAsync(queueId, function(value: any): any
				if type(value) ~= "table" or value.Owner ~= jobId then
					return nil
				end
				return { Owner = jobId, ExpiresAt = now() - 1 }
			end, 1)
		end)
	end

	-- (matchmaking 2026-10-20, C7) re-arms EntryTtl on our published entries; a claim on one is kept. An entry that is
	-- gone (matched and removed, or expired) is never re-created here: its EntryId is returned.
	function pool.Refresh(_self: QueuePool, entries: { QueueEntry }): { string }
		local missing: { string } = {}
		for _, entry in entries do
			local ok, result = attempt("Refresh", function()
				return queueMap(entry.QueueId):UpdateAsync(entry.EntryId, function(value: any, sortKey: any)
					if type(value) ~= "table" or parseEntry(value) == nil then
						return nil
					end
					return value, sortKey
				end, options.EntryTtl)
			end)
			if ok and result == nil then
				table.insert(missing, entry.EntryId)
			end
		end
		return missing
	end

	return pool :: any
end

-- Exposed for specs.
MemoryStoreQueuePool.parseEntry = parseEntry
MemoryStoreQueuePool.parseTicket = parseTicket

return MemoryStoreQueuePool
