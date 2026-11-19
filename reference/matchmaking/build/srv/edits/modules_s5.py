"""Step 5 edits for the small modules. Run: python3 modules_s5.py (writes ../after/*.s5.lua)."""
import os

HERE = os.path.dirname(os.path.abspath(__file__))


def edit(src, out, pairs):
    s = open(os.path.join(HERE, src), encoding="utf-8").read()
    for old, new in pairs:
        n = s.count(old)
        assert n == 1, (src, n, old[:100])
        s = s.replace(old, new)
    path = os.path.join(HERE, out)
    open(path, "w", encoding="utf-8").write(s)
    data = s.encode()
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    print(len(data), h, out)


# TeleportAdapter: ReserveServerAsync
edit("../before/TeleportAdapter.lua", "../after/TeleportAdapter.s5.lua", [
    (
        """	* real(): TeleportService:ReserveServer + TeleportAsync with TeleportOptions (retried; every call
	  pcall-wrapped). All methods YIELD.""",
        """	* real(): TeleportService:ReserveServerAsync + TeleportAsync with TeleportOptions (retried; every call
	  pcall-wrapped). All methods YIELD. (matchmaking 2026-10-20, F5) ReserveServer is deprecated: it is only the
	  fallback now; a TeleportAsync that fails late fires TeleportService.TeleportInitFailed, which
	  MatchmakingService.TeleportWatch handles (retries, then the search starts again).""",
    ),
    (
        """	function adapter.ReserveServer(_self: TeleportAdapter, placeId: number): (boolean, string?, string?)
		local ok, accessCode, privateServerId = pcall(function()
			return TeleportService:ReserveServer(placeId)
		end)
		if not ok then
			logger:Warn("ReserveServer(%d) failed: %s", placeId, tostring(accessCode))
			return false, tostring(accessCode), nil
		end
		return true, accessCode, privateServerId
	end""",
        """	function adapter.ReserveServer(_self: TeleportAdapter, placeId: number): (boolean, string?, string?)
		-- (matchmaking 2026-10-20, F5) ReserveServerAsync -> (accessCode, privateServerId); the deprecated call stays the
		-- fallback should the new one fail or not name the private server (the match record is keyed by it)
		local ok, accessCode, privateServerId = pcall(function()
			return TeleportService:ReserveServerAsync(placeId)
		end)
		if ok and type(accessCode) == "string" and type(privateServerId) == "string" and privateServerId ~= "" then
			return true, accessCode, privateServerId
		end
		local asyncError = if ok then "no private server id" else tostring(accessCode)
		local legacyOk, legacyCode, legacyId = pcall(function()
			return (TeleportService :: any):ReserveServer(placeId)
		end)
		if legacyOk and type(legacyCode) == "string" and type(legacyId) == "string" and legacyId ~= "" then
			logger:Warn("ReserveServerAsync(%d) failed (%s); the deprecated ReserveServer worked", placeId, asyncError)
			return true, legacyCode, legacyId
		end
		logger:Warn("ReserveServer(%d) failed: %s / %s", placeId, asyncError, tostring(legacyCode))
		return false, asyncError, nil
	end""",
    ),
])

# MockMemoryStore: exclusive range bounds
edit("../before/MockMemoryStore.lua", "../after/MockMemoryStore.s5.lua", [
    (
        """	when the transform returns nil, ranges are ordered by sort key then key. `SetFailureHook` makes""",
        """	when the transform returns nil, ranges are ordered by sort key then key ((matchmaking 2026-10-20) and honour the
	exclusive { key?, sortKey? } bounds like the real service: a lobby server reads all its tickets in one call).
	`SetFailureHook` makes""",
    ),
    (
        """		function map.GetRangeAsync(
			_self: MockSortedMap,
			direction: Enum.SortDirection,
			count: number,
			_lower: any?,
			_upper: any?
		): { RangeItem }
			if type(count) ~= "number" or count < 1 or count > MAX_RANGE or count % 1 ~= 0 then
				error("MockMemoryStore: GetRangeAsync count must be an integer in 1.." .. MAX_RANGE, 0)
			end
			gate("GetRangeAsync", name, nil)
			local list: { RangeItem } = {}
			for key in items do
				local item = live(key)
				if item then
					table.insert(list, { key = key, value = deepCopy(item.Value, 0), sortKey = item.SortKey })
				end
			end""",
        """		function map.GetRangeAsync(
			_self: MockSortedMap,
			direction: Enum.SortDirection,
			count: number,
			lower: any?,
			upper: any?
		): { RangeItem }
			if type(count) ~= "number" or count < 1 or count > MAX_RANGE or count % 1 ~= 0 then
				error("MockMemoryStore: GetRangeAsync count must be an integer in 1.." .. MAX_RANGE, 0)
			end
			if (lower ~= nil and type(lower) ~= "table") or (upper ~= nil and type(upper) ~= "table") then
				error("MockMemoryStore: GetRangeAsync bounds must be { key?, sortKey? } tables", 0)
			end
			gate("GetRangeAsync", name, nil)
			-- (matchmaking 2026-10-20) exclusive bounds, ordered like the items (sort key, then key)
			local lowerItem: RangeItem? = if lower ~= nil
				then { key = if type(lower.key) == "string" then lower.key else "", value = nil, sortKey = lower.sortKey }
				else nil
			local upperItem: RangeItem? = if upper ~= nil
				then {
					key = if type(upper.key) == "string" then upper.key else string.rep("\\255", MAX_KEY_LENGTH),
					value = nil,
					sortKey = upper.sortKey,
				}
				else nil
			local list: { RangeItem } = {}
			for key in items do
				local item = live(key)
				if item then
					local entry: RangeItem = { key = key, value = deepCopy(item.Value, 0), sortKey = item.SortKey }
					local above = lowerItem == nil or lessThan(lowerItem, entry)
					local below = upperItem == nil or lessThan(entry, upperItem)
					if above and below then
						table.insert(list, entry)
					end
				end
			end""",
    ),
])

# MemoryStoreQueuePool: job-keyed tickets, TakeTickets, ReleaseLease, Refresh, ticket fields
edit("../before/MemoryStoreQueuePool.lua", "../after/MemoryStoreQueuePool.s5.lua", [
    (
        """	  Leases           key QueueId  -> { Owner = JobId, ExpiresAt }  (one matchmaker per playlist)
	  Tickets          key UserId   -> MatchTicket                   (read by the player's server)""",
        """	  Leases           key QueueId  -> { Owner = JobId, ExpiresAt }  (one matchmaker per playlist)
	  Tickets          key "<JobId>|<UserId>" -> MatchTicket         (read by the player's server)
	(matchmaking 2026-10-20, BACKEND C7 / C8 / D4) A lobby server reads ALL its tickets in one GetRangeAsync
	(TakeTickets; the keys start with its JobId), gives a playlist's lease up when nobody searches it (ReleaseLease),
	and re-arms its own entries' EntryTtl (Refresh: a dead server's searches vanish within EntryTtl). A ticket posted
	without a JobId is keyed by the UserId alone (TakeTicket).""",
    ),
    (
        """local MAX_ID_LENGTH = 128
local MAX_GROUP = 16
""",
        """local MAX_ID_LENGTH = 128
local MAX_GROUP = 16
local MAX_RANGE = 200 -- GetRangeAsync's largest count
local MAX_TEAM_SIZE = 8
""",
    ),
    (
        """		or not Validate.isInteger(value.TeamId)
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
	}
end""",
        """		or not Validate.isInteger(value.TeamId)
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
end""",
    ),
    (
        """	function pool.PostTicket(_self: QueuePool, userId: number, ticket: MatchTicket): boolean
		local ok = attempt("PostTicket", function()
			return store:GetSortedMap(prefix .. "Tickets"):SetAsync(tostring(userId), ticket, options.TicketTtl)
		end)
		return ok
	end""",
        """	-- (matchmaking 2026-10-20, D4) keyed "<JobId>|<UserId>" when the player's lobby server is known
	function pool.PostTicket(_self: QueuePool, userId: number, ticket: MatchTicket, targetJobId: string?): boolean
		local key = if type(targetJobId) == "string" and #targetJobId > 0
			then targetJobId .. "|" .. tostring(userId)
			else tostring(userId)
		local ok = attempt("PostTicket", function()
			return store:GetSortedMap(prefix .. "Tickets"):SetAsync(key, ticket, options.TicketTtl)
		end)
		return ok
	end""",
    ),
    (
        """		attempt("TakeTicket.Remove", function()
			return tickets:RemoveAsync(key)
		end)
		return parseTicket(value)
	end
""",
        """		attempt("TakeTicket.Remove", function()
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
""",
    ),
])

# LocalQueuePool: the same interface
edit("../before/LocalQueuePool.lua", "../after/LocalQueuePool.s5.lua", [
    (
        """	their original EnqueuedAt through claim/release so a failed launch never costs a group its place.
	Owner: Chat 21. Interface: QueueTypes.QueuePool.""",
        """	their original EnqueuedAt through claim/release so a failed launch never costs a group its place.
	(matchmaking 2026-10-20) + ReleaseLease / TakeTickets / Refresh (one server: no leases, every ticket is this
	server's, entries never expire).
	Owner: Chat 21. Interface: QueueTypes.QueuePool.""",
    ),
    (
        """	function pool.PostTicket(_self: QueuePool, userId: number, ticket: MatchTicket): boolean
		tickets[userId] = ticket
		return true
	end""",
        """	function pool.ReleaseLease(_self: QueuePool, _queueId: string) end

	function pool.PostTicket(_self: QueuePool, userId: number, ticket: MatchTicket, _jobId: string?): boolean
		tickets[userId] = ticket
		return true
	end

	function pool.TakeTickets(_self: QueuePool, _jobId: string): { [number]: MatchTicket }
		local all = tickets
		tickets = {}
		return all
	end

	function pool.Refresh(_self: QueuePool, entries: { QueueEntry }): { string }
		local missing: { string } = {}
		for _, entry in entries do
			local queue = queues[entry.QueueId]
			if queue == nil or queue[entry.EntryId] == nil then
				table.insert(missing, entry.EntryId)
			end
		end
		return missing
	end""",
    ),
])
