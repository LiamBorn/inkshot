--!strict
--[[
	OpenMatches — (matchmaking 2026-10-20, reference/matchmaking/build/CONTRACT.md "Arcade") the registry of arcade match
	servers that still take late joiners: one MemoryStore sorted map per playlist ("<prefix>OpenMatches_<QueueId>"), keyed
	by the reserved server's PrivateServerId. Server-side only: the entry holds the access code, which never reaches a
	client.

	  * The lobby server that launches an arcade match publishes its entry at once (Publish: the formed humans, open), so
	    later searchers can join it before the match server has even booted.
	  * The lease holder of the playlist sends searchers into the open match with room first (List + Pick), claiming the
	    seats atomically (Claim: UpdateAsync; refused when the match closed or is full): a claimed player is "Admitted".
	  * The match server keeps its entry fresh every OpenMatchRefresh s (Keep: the humans here; open only while it has
	    room (MaxHumans) and more than OpenMatchMinTimeLeft s on the clock), prunes the admitted players who arrived or
	    whose seat hold (OpenMatchAdmitTtl) ran out, answers IsAdmitted for an arriving stranger, and removes the entry
	    when the match ends (Close).
	  * (map voting 2026-10-22, mv-match; reference/map_voting PLAN D22) An arcade vote server (MatchVote) plays its next
	    match HERE, in the vote's winning mode: its receiver reads its own entry once while the first match runs (Get:
	    the access code exists only in the registry, the lobby server that reserved this server published it; it stays
	    in server memory), and when the next match starts it publishes that entry again under the winning mode's
	    playlist (moved: the new MatchId / ModeId / MapId / TeamSize / MaxHumans, the humans here, nobody admitted), so
	    TDM searchers can join it after a switch to TDM and CTF searchers no longer find it. Between two matches (the
	    results and the vote) the entry is gone (the keeper closed it at Ended): nobody joins then.
	  * (real players first 2026-11-06, reference/matchmaking/real_player_first; the user: "teleport them into the lowest
	    scoring gamemode", same mode only) The match server keeps its score in the entry (Score: the top team's, or in
	    free-for-all the top player's; ScoreTotal: everyone's together) and a searcher goes into the LOWEST-scoring open
	    match that has a real player in it (Pick); a match with no human left is never picked.
	  * (live audit 2026-11-06 #7, reference/live_audit_2026-11-06) An entry its match server kept (KeptAt, every Keep) but
	    has not refreshed for StaleAfter s (2 x OpenMatchRefresh) is skipped: that server is probably gone, and a searcher
	    sent there would land on a fresh, empty instance (NoMatchRecord). A match server also closes its entry when it
	    shuts down (MatchmakingService's BindToClose). A just-formed entry nobody kept yet lives by its TTL as before.
	  * (PartyUI r2 2026-11-08, D9 / D10, reference/party_ui/build/r2/CONTRACT.md) A party dropping in together claims its
	    seats as one (Claim stores Parties[party.Id] = { Leader, Members }); IsAdmitted hands the party to the match server
	    (it keeps it on one team and brings it back together); Keep drops a party none of whose members is still coming
	    or here.
	Every method YIELDS (MemoryStore). Seats: MaxHumans - humans here - admitted players still on their way.
	Owner: matchmaking build (mm-srv).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Validate = require(script.Parent.Parent.PartyService.SocialKit.Validate)

-- (PartyUI r2 2026-11-08, D10) A party dropping in together: the seats' claim stores it, IsAdmitted hands it over.
export type Party = { Id: string, Leader: number, Members: { number } }
export type PartySeats = { Leader: number, Members: { number } } -- an entry's Parties[Id]

export type OpenMatch = {
	MatchId: string,
	QueueId: string,
	PrivateServerId: string,
	PlaceId: number,
	AccessCode: string,
	ModeId: string,
	MapId: string,
	TeamSize: number?,
	MaxHumans: number,
	Humans: { number }, -- the humans in (or, until the match server keeps the entry, formed for) the match
	Admitted: { [string]: number }, -- UserId (string) -> server time its seat was claimed (a late joiner on its way)
	Open: boolean,
	EndsAt: number?, -- server time the match clock ends (once it started)
	UpdatedAt: number,
	-- (real players first 2026-11-06) the match's score, kept by its match server: the top team's (free-for-all: the top
	-- player's) and everyone's together; nil = not started yet (counts as 0)
	Score: number?,
	ScoreTotal: number?,
	-- (live audit 2026-11-06 #7) server time of the match server's last Keep; nil until it first keeps the entry
	KeptAt: number?,
	-- (PartyUI r2 2026-11-08, D10) parties that claimed seats: Id -> Leader + Members (nil = none)
	Parties: { [string]: PartySeats }?,
}

export type KeepState = {
	Humans: { number },
	Open: boolean,
	EndsAt: number?,
	Score: number?, -- (2026-11-06) MatchPort:GetScores()
	ScoreTotal: number?,
}

export type Options = {
	Store: any, -- MemoryStoreService or a MockMemoryStore
	Now: () -> number,
	Ttl: number, -- an entry's life without a refresh (Matchmaking.OpenMatchTtl)
	AdmitTtl: number, -- a claimed seat waits this long for its player (Matchmaking.OpenMatchAdmitTtl)
	MapPrefix: string?,
	Log: Log.Logger?,
}

export type OpenMatchesRegistry = {
	Publish: (self: OpenMatchesRegistry, entry: OpenMatch, ttl: number?) -> boolean,
	List: (self: OpenMatchesRegistry, queueId: string, limit: number?) -> { OpenMatch },
	Claim: (self: OpenMatchesRegistry, queueId: string, privateServerId: string, userIds: { number }, party: Party?) -> OpenMatch?,
	Keep: (self: OpenMatchesRegistry, queueId: string, privateServerId: string, state: KeepState) -> OpenMatch?,
	-- (PartyUI r2 2026-11-08, D10) (admitted, the party the seat was claimed for, if any)
	IsAdmitted: (self: OpenMatchesRegistry, queueId: string, privateServerId: string, userId: number) -> (boolean, Party?),
	Close: (self: OpenMatchesRegistry, queueId: string, privateServerId: string) -> (),
	-- (map voting 2026-10-22) one server's entry (nil when it has none), read by that match server itself
	Get: (self: OpenMatchesRegistry, queueId: string, privateServerId: string) -> OpenMatch?,
}

-- (map voting 2026-10-22) What an arcade vote server's next match changes in its entry (OpenMatches.moved).
export type MoveChanges = {
	QueueId: string,
	MatchId: string,
	ModeId: string,
	MapId: string,
	TeamSize: number?,
	MaxHumans: number,
	Humans: { number },
}

local MAX_RANGE = 200
local MAX_LIST = 1000 -- (audit 2026-11-13, Lows: server_match#41) List reads up to this many entries, MAX_RANGE a call
local MAX_HUMANS = 64
local MAX_ID_LENGTH = 128
local MAX_PARTIES = 16 -- (PartyUI r2 2026-11-08, D10)
local MAX_PARTY_MEMBERS = 8

local OpenMatches = {}

local function isId(value: any): boolean
	return type(value) == "string" and #value > 0 and #value <= MAX_ID_LENGTH
end

-- (PartyUI r2 2026-11-08, D10) An entry's Parties, validated (store data is never trusted blindly): a malformed party is
-- dropped, not the whole entry; nil when none is left.
local function parseParties(value: any): { [string]: PartySeats }?
	if type(value) ~= "table" then
		return nil
	end
	local parties: { [string]: PartySeats } = {}
	local count = 0
	for id, party in value do
		if
			count < MAX_PARTIES
			and isId(id)
			and type(party) == "table"
			and Validate.isUserId(party.Leader)
			and Validate.isArrayOf(party.Members, MAX_PARTY_MEMBERS, Validate.isUserId)
			and #party.Members > 0
			and table.find(party.Members, party.Leader) ~= nil
		then
			parties[id] = { Leader = party.Leader, Members = table.clone(party.Members) }
			count += 1
		end
	end
	return if next(parties) ~= nil then parties else nil
end

-- Validates a stored entry (store data is never trusted blindly); nil when malformed.
function OpenMatches.parse(value: any): OpenMatch?
	if type(value) ~= "table" then
		return nil
	end
	if not (isId(value.MatchId) and isId(value.QueueId) and isId(value.PrivateServerId) and isId(value.AccessCode)) then
		return nil
	end
	if not (isId(value.ModeId) and isId(value.MapId)) or not Validate.isInteger(value.PlaceId) then
		return nil
	end
	if not Validate.isInteger(value.MaxHumans) or value.MaxHumans < 1 or value.MaxHumans > MAX_HUMANS then
		return nil
	end
	if not Validate.isArrayOf(value.Humans, MAX_HUMANS, Validate.isUserId) then
		return nil
	end
	local admitted: { [string]: number } = {}
	if type(value.Admitted) == "table" then
		for key, at in value.Admitted do
			local userId = tonumber(key)
			if type(key) == "string" and userId ~= nil and Validate.isUserId(userId) and Validate.isFiniteNumber(at) then
				admitted[key] = at
			end
		end
	end
	return {
		MatchId = value.MatchId,
		QueueId = value.QueueId,
		PrivateServerId = value.PrivateServerId,
		PlaceId = value.PlaceId,
		AccessCode = value.AccessCode,
		ModeId = value.ModeId,
		MapId = value.MapId,
		TeamSize = if Validate.isInteger(value.TeamSize) and value.TeamSize >= 1 and value.TeamSize <= 8 then value.TeamSize else nil,
		MaxHumans = value.MaxHumans,
		Humans = table.clone(value.Humans),
		Admitted = admitted,
		Open = value.Open == true,
		EndsAt = if Validate.isFiniteNumber(value.EndsAt) then value.EndsAt else nil,
		UpdatedAt = if Validate.isFiniteNumber(value.UpdatedAt) then value.UpdatedAt else 0,
		Score = if Validate.isFiniteNumber(value.Score) and value.Score >= 0 then value.Score else nil,
		ScoreTotal = if Validate.isFiniteNumber(value.ScoreTotal) and value.ScoreTotal >= 0 then value.ScoreTotal else nil,
		KeptAt = if Validate.isFiniteNumber(value.KeptAt) then value.KeptAt else nil,
		Parties = parseParties(value.Parties), -- (PartyUI r2 2026-11-08, D10)
	}
end

-- Seats left for late joiners: MaxHumans - the humans in - admitted players still on their way (not in yet, not stale).
function OpenMatches.freeSeats(entry: OpenMatch, now: number, admitTtl: number): number
	local taken = #entry.Humans
	for key, at in entry.Admitted do
		local userId = tonumber(key)
		if userId ~= nil and table.find(entry.Humans, userId) == nil and now - at < admitTtl then
			taken += 1
		end
	end
	return math.max(0, entry.MaxHumans - taken)
end

--[[
	The open match a group of `size` joins. (real players first 2026-11-06) Only a match with room and a real player in
	it (or on the way); the LOWEST score first (its Score, then its ScoreTotal; not started = 0), then the most humans
	(fill servers up before starting new ones), then the one that ends last. nil = none fits (the search waits for
	another player, then a new match starts). (2026-10-20..11-06 it was the most humans first, ties: the one that ends
	last.) (live audit 2026-11-06 #7) `staleAfter`: an entry its match server kept (KeptAt) longer ago than this is
	skipped (that server is probably gone); nil = no staleness check.
]]
local function scoreOf(value: number?): number
	return if value ~= nil then value else 0
end

function OpenMatches.pick(list: { OpenMatch }, size: number, now: number, admitTtl: number, staleAfter: number?): OpenMatch?
	local best: OpenMatch? = nil
	local bestHumans = -1
	for _, entry in list do
		local free = OpenMatches.freeSeats(entry, now, admitTtl)
		local humans = entry.MaxHumans - free
		local keptAt = entry.KeptAt
		local stale = staleAfter ~= nil and keptAt ~= nil and now - keptAt > staleAfter
		if entry.Open and free >= size and humans > 0 and not stale then
			local better = true
			local current = best
			if current ~= nil then
				local score, bestScore = scoreOf(entry.Score), scoreOf(current.Score)
				local total, bestTotal = scoreOf(entry.ScoreTotal), scoreOf(current.ScoreTotal)
				if score ~= bestScore then
					better = score < bestScore
				elseif total ~= bestTotal then
					better = total < bestTotal
				elseif humans ~= bestHumans then
					better = humans > bestHumans
				else
					better = (entry.EndsAt or math.huge) > (current.EndsAt or math.huge)
				end
			end
			if better then
				best, bestHumans = entry, humans
			end
		end
	end
	return best
end

--[[
	(map voting 2026-10-22, mv-match; PLAN D22) The entry of an arcade vote server's next match: the same server (its
	PrivateServerId, PlaceId and access code) under the winning mode's playlist, with the new match, mode, map, team
	size and human cap, the humans here, nobody admitted (the previous match's late joiners came or timed out), open
	while it has room (the match server's Keep decides the rest from the next refresh on). Pure.
]]
function OpenMatches.moved(entry: OpenMatch, changes: MoveChanges, now: number): OpenMatch
	local humans = table.clone(changes.Humans)
	return {
		MatchId = changes.MatchId,
		QueueId = changes.QueueId,
		PrivateServerId = entry.PrivateServerId,
		PlaceId = entry.PlaceId,
		AccessCode = entry.AccessCode,
		ModeId = changes.ModeId,
		MapId = changes.MapId,
		TeamSize = changes.TeamSize,
		MaxHumans = changes.MaxHumans,
		Humans = humans,
		Admitted = {},
		Open = #humans < changes.MaxHumans,
		EndsAt = nil,
		UpdatedAt = now,
	}
end

export type PlaceOptions = {
	Registry: OpenMatchesRegistry,
	Pool: any, -- QueueTypes.QueuePool (Claim / Release / Remove / PostTicket)
	QueueId: string,
	Entries: { any }, -- QueueTypes.QueueEntry, oldest first
	Now: number,
	AdmitTtl: number,
	NewToken: () -> string, -- a claim token (a GUID)
	Log: Log.Logger?,
	StaleAfter: number?, -- (live audit 2026-11-06 #7) skip entries their match server stopped keeping (Pick)
}

export type Placement = { EntryId: string, UserIds: { number }, MatchId: string, PrivateServerId: string }

--[[
	The lease holder's late placement: each search (oldest first) goes into the open match with room (Pick), claimed in
	this order — the search in the pool (another matchmaker may have it: then it is left alone), then the seats in the
	registry (refused when full or closed: the search is released and the next open match tried) — then removed from
	the pool, and each of its players gets a Late ticket for that match (TeamId 0: the match's balancer picks; a bot
	makes room). (PartyUI r2 2026-11-08, D10) A party's seats are claimed under its name (Id, Leader, Members), so the match
	server can keep it on one team. Returns the searches still to form and what was placed. YIELDS.
]]
function OpenMatches.placeLate(options: PlaceOptions): ({ any }, { Placement })
	local remaining: { any } = {}
	local placements: { Placement } = {}
	if #options.Entries == 0 then
		return remaining, placements
	end
	local open = options.Registry:List(options.QueueId)
	if #open == 0 then
		return table.clone(options.Entries), placements
	end
	for _, entry in options.Entries do
		local handled = false
		local tried: { [string]: boolean } = {}
		while not handled do
			local candidates: { OpenMatch } = {}
			for _, match in open do
				if not tried[match.PrivateServerId] then
					table.insert(candidates, match)
				end
			end
			local target = OpenMatches.pick(candidates, #entry.UserIds, options.Now, options.AdmitTtl, options.StaleAfter)
			if target == nil then
				break
			end
			tried[target.PrivateServerId] = true
			local token = options.NewToken()
			if not options.Pool:Claim(options.QueueId, { entry.EntryId }, token) then
				handled = true -- another matchmaker has this search
				break
			end
			-- (PartyUI r2 2026-11-08, D10) a party claims its seats under its own name
			local party: Party? = if entry.PartyId ~= nil and #entry.UserIds >= 2
				then { Id = entry.PartyId, Leader = entry.LeaderUserId, Members = table.clone(entry.UserIds) }
				else nil
			local claimed = options.Registry:Claim(options.QueueId, target.PrivateServerId, entry.UserIds, party)
			if claimed == nil then
				options.Pool:Release(options.QueueId, { entry.EntryId }, token)
				continue
			end
			for index, match in open do
				if match.PrivateServerId == claimed.PrivateServerId then
					open[index] = claimed
				end
			end
			options.Pool:Remove(options.QueueId, { entry.EntryId })
			for _, userId in entry.UserIds do
				options.Pool:PostTicket(userId, {
					MatchId = claimed.MatchId,
					QueueId = options.QueueId,
					ModeId = claimed.ModeId,
					MapId = claimed.MapId,
					PlaceId = claimed.PlaceId,
					AccessCode = claimed.AccessCode,
					TeamId = 0,
					CreatedAt = options.Now,
					TeamSize = claimed.TeamSize,
					Late = true,
				}, entry.SourceJobId)
			end
			table.insert(placements, {
				EntryId = entry.EntryId,
				UserIds = table.clone(entry.UserIds),
				MatchId = claimed.MatchId,
				PrivateServerId = claimed.PrivateServerId,
			})
			handled = true
		end
		if not handled then
			table.insert(remaining, entry)
		end
	end
	return remaining, placements
end

function OpenMatches.new(options: Options): OpenMatchesRegistry
	assert(type(options) == "table" and options.Store ~= nil, "OpenMatches.new: Store required")
	local log = options.Log or Log.new("OpenMatches")
	local prefix = options.MapPrefix or "Inkwave_"
	local registry = {}

	local function map(queueId: string): any
		return options.Store:GetSortedMap(prefix .. "OpenMatches_" .. queueId)
	end

	local function safely(label: string, call: () -> any): (boolean, any)
		local ok, result = pcall(call)
		if not ok then
			log:Warn("OpenMatches %s failed: %s", label, tostring(result))
		end
		return ok, result
	end

	function registry.Publish(_self: OpenMatchesRegistry, entry: OpenMatch, ttl: number?): boolean
		local ok = safely("Publish", function()
			return map(entry.QueueId):SetAsync(entry.PrivateServerId, entry, ttl or options.Ttl)
		end)
		return ok
	end

	function registry.List(_self: OpenMatchesRegistry, queueId: string, limit: number?): { OpenMatch }
		local list: { OpenMatch } = {}
		-- (audit 2026-11-13, Lows: server_match#41) every open match up to `limit` (default MAX_LIST; it was the first 50),
		-- read in pages of MAX_RANGE (GetRangeAsync's largest count), each after the last key read (entries have no sort key)
		local wanted = math.clamp(math.floor(limit or MAX_LIST), 1, MAX_LIST)
		local after: string? = nil
		while wanted > 0 do
			local count = math.min(wanted, MAX_RANGE)
			local lower = if after ~= nil then { key = after } else nil
			local ok, items = safely("List", function()
				if lower == nil then
					return map(queueId):GetRangeAsync(Enum.SortDirection.Ascending, count)
				end
				return map(queueId):GetRangeAsync(Enum.SortDirection.Ascending, count, lower)
			end)
			if not ok or type(items) ~= "table" then
				break
			end
			for _, item in items do
				local entry = OpenMatches.parse(if type(item) == "table" then item.value else nil)
				if entry ~= nil and entry.QueueId == queueId then
					table.insert(list, entry)
				end
			end
			local last = items[#items]
			if #items < count or type(last) ~= "table" or type(last.key) ~= "string" then
				break
			end
			after = last.key
			wanted -= count
		end
		return list
	end

	function registry.Claim(_self: OpenMatchesRegistry, queueId: string, privateServerId: string, userIds: { number }, party: Party?): OpenMatch?
		local now = options.Now()
		local ok, result = safely("Claim", function()
			return map(queueId):UpdateAsync(privateServerId, function(value: any): any
				local entry = OpenMatches.parse(value)
				if entry == nil or not entry.Open or OpenMatches.freeSeats(entry, now, options.AdmitTtl) < #userIds then
					return nil -- closed, gone or full: refused
				end
				for _, userId in userIds do
					value.Admitted = value.Admitted or {}
					value.Admitted[tostring(userId)] = now
				end
				-- (PartyUI r2 2026-11-08, D10) the seats were claimed by a party: the match server keeps it on one team
				if party ~= nil then
					value.Parties = value.Parties or {}
					value.Parties[party.Id] = { Leader = party.Leader, Members = table.clone(party.Members) }
				end
				value.UpdatedAt = now
				return value
			end, options.Ttl)
		end)
		if not ok or result == nil then
			return nil
		end
		return OpenMatches.parse(result)
	end

	function registry.Keep(_self: OpenMatchesRegistry, queueId: string, privateServerId: string, state: KeepState): OpenMatch?
		local now = options.Now()
		local ok, result = safely("Keep", function()
			return map(queueId):UpdateAsync(privateServerId, function(value: any): any
				local entry = OpenMatches.parse(value)
				if entry == nil then
					return nil -- gone (expired): the match server re-publishes it itself (it knows nothing to rebuild it)
				end
				local admitted: { [string]: number } = {}
				for key, at in entry.Admitted do
					local userId = tonumber(key) :: number
					if table.find(state.Humans, userId) == nil and now - at < options.AdmitTtl then
						admitted[key] = at -- still on its way
					end
				end
				-- (PartyUI r2 2026-11-08, D10) a party stays listed while a member of it is still on the way or here
				local stored = entry.Parties
				if stored ~= nil then
					local kept: { [string]: PartySeats } = {}
					for id, party in stored do
						for _, member in party.Members do
							if admitted[tostring(member)] ~= nil or table.find(state.Humans, member) ~= nil then
								kept[id] = party
								break
							end
						end
					end
					value.Parties = if next(kept) ~= nil then kept else nil
				end
				value.Humans = table.clone(state.Humans)
				value.Admitted = admitted
				value.EndsAt = state.EndsAt
				value.Score = state.Score -- (real players first 2026-11-06) the lowest-scoring match takes searchers first
				value.ScoreTotal = state.ScoreTotal
				value.KeptAt = now -- (live audit 2026-11-06 #7) the match server's heartbeat (Pick skips a stale one)
				value.UpdatedAt = now
				local merged = OpenMatches.parse(value) :: OpenMatch
				value.Open = state.Open and OpenMatches.freeSeats(merged, now, options.AdmitTtl) > 0
				return value
			end, options.Ttl)
		end)
		if not ok or result == nil then
			return nil
		end
		return OpenMatches.parse(result)
	end

	-- (PartyUI r2 2026-11-08, D10) (admitted, the party the seat was claimed for, if any)
	function registry.IsAdmitted(_self: OpenMatchesRegistry, queueId: string, privateServerId: string, userId: number): (boolean, Party?)
		local ok, value = safely("IsAdmitted", function()
			return map(queueId):GetAsync(privateServerId)
		end)
		local entry = if ok then OpenMatches.parse(value) else nil
		if entry == nil then
			return false, nil
		end
		local at = entry.Admitted[tostring(userId)]
		if at == nil or options.Now() - at >= options.AdmitTtl then
			return false, nil
		end
		local stored = entry.Parties
		if stored ~= nil then
			for id, party in stored do
				if table.find(party.Members, userId) ~= nil then
					return true, { Id = id, Leader = party.Leader, Members = table.clone(party.Members) }
				end
			end
		end
		return true, nil
	end

	function registry.Close(_self: OpenMatchesRegistry, queueId: string, privateServerId: string)
		safely("Close", function()
			return map(queueId):RemoveAsync(privateServerId)
		end)
	end

	-- (map voting 2026-10-22) The match server reads its own entry (for its next match's move, OpenMatches.moved).
	function registry.Get(_self: OpenMatchesRegistry, queueId: string, privateServerId: string): OpenMatch?
		local ok, value = safely("Get", function()
			return map(queueId):GetAsync(privateServerId)
		end)
		local entry = if ok then OpenMatches.parse(value) else nil
		if entry ~= nil and entry.QueueId ~= queueId then
			return nil
		end
		return entry
	end

	return registry :: any
end

return OpenMatches
