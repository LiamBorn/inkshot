--!strict
--[[
	LocalQueuePool — the phase 1 (single place) QueuePool: in-memory and synchronous. Entries keep
	their original EnqueuedAt through claim/release so a failed launch never costs a group its place.
	(matchmaking 2026-10-20) + ReleaseLease / TakeTickets / Refresh (one server: no leases, every ticket is this
	server's, entries never expire).
	Owner: Chat 21. Interface: QueueTypes.QueuePool.
]]

local QueueTypes = require(script.Parent.QueueTypes)

type QueueEntry = QueueTypes.QueueEntry
type MatchTicket = QueueTypes.MatchTicket
type QueuePool = QueueTypes.QueuePool

type Stored = { Entry: QueueEntry, ClaimedBy: string? }

local LocalQueuePool = {}

local function copyEntry(entry: QueueEntry): QueueEntry
	return {
		EntryId = entry.EntryId,
		QueueId = entry.QueueId,
		PartyId = entry.PartyId,
		LeaderUserId = entry.LeaderUserId,
		UserIds = table.clone(entry.UserIds),
		EnqueuedAt = entry.EnqueuedAt,
		SourceJobId = entry.SourceJobId,
		Region = entry.Region, -- (audit 2026-11-14, round 8: Regions) the search's region (nil = any)
	}
end

function LocalQueuePool.new(): QueuePool
	local queues: { [string]: { [string]: Stored } } = {}
	local tickets: { [number]: MatchTicket } = {}
	local pool = { Kind = "Local" }

	local function queueOf(queueId: string): { [string]: Stored }
		local queue = queues[queueId]
		if queue == nil then
			queue = {}
			queues[queueId] = queue
		end
		return queue
	end

	function pool.Publish(_self: QueuePool, entry: QueueEntry): (boolean, string?)
		queueOf(entry.QueueId)[entry.EntryId] = { Entry = copyEntry(entry), ClaimedBy = nil }
		return true, nil
	end

	function pool.Unpublish(_self: QueuePool, queueId: string, entryId: string)
		local queue = queues[queueId]
		if queue then
			queue[entryId] = nil
		end
	end

	function pool.Snapshot(_self: QueuePool, queueId: string, limit: number): { QueueEntry }
		local list: { QueueEntry } = {}
		local queue = queues[queueId]
		if queue then
			for _, stored in queue do
				if stored.ClaimedBy == nil then
					table.insert(list, copyEntry(stored.Entry))
				end
			end
		end
		table.sort(list, function(a: QueueEntry, b: QueueEntry)
			if a.EnqueuedAt ~= b.EnqueuedAt then
				return a.EnqueuedAt < b.EnqueuedAt
			end
			return a.EntryId < b.EntryId
		end)
		while #list > limit do
			table.remove(list)
		end
		return list
	end

	function pool.Claim(_self: QueuePool, queueId: string, entryIds: { string }, matchId: string): boolean
		local queue = queues[queueId]
		if queue == nil then
			return false
		end
		for _, entryId in entryIds do
			local stored = queue[entryId]
			if stored == nil or stored.ClaimedBy ~= nil then
				return false
			end
		end
		for _, entryId in entryIds do
			queue[entryId].ClaimedBy = matchId
		end
		return true
	end

	function pool.Release(_self: QueuePool, queueId: string, entryIds: { string }, matchId: string)
		local queue = queues[queueId]
		if queue == nil then
			return
		end
		for _, entryId in entryIds do
			local stored = queue[entryId]
			if stored and stored.ClaimedBy == matchId then
				stored.ClaimedBy = nil
			end
		end
	end

	function pool.Remove(_self: QueuePool, queueId: string, entryIds: { string })
		local queue = queues[queueId]
		if queue == nil then
			return
		end
		for _, entryId in entryIds do
			queue[entryId] = nil
		end
	end

	function pool.AcquireLease(_self: QueuePool, _queueId: string): boolean
		return true -- one server, one matchmaker
	end

	function pool.ReleaseLease(_self: QueuePool, _queueId: string) end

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
	end

	function pool.TakeTicket(_self: QueuePool, userId: number): MatchTicket?
		local ticket = tickets[userId]
		tickets[userId] = nil
		return ticket
	end

	return pool :: any
end

return LocalQueuePool
