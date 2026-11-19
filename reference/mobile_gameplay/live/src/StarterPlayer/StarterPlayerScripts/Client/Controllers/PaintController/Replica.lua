--!strict
--[[
	Replica — the client-side paint replication state machine (pure logic, no Roblox services), used by
	PaintController and by the Edit-mode determinism specs.

	It keeps a TurfGrid in step with the server by applying the SAME quantised records with the SAME
	TurfGrid code (PAINT_API.md §6):
	* PaintReset(session): clear the grid, start the session, wait for the server's post-reset
	  snapshot (which also validates the map layout).
	* PaintSnapshot(session, sequence, data): check the layout hash against the local registration
	  (re-register the map if it differs), load the owners, verify the grid hash, then drain queued
	  batches. Stale snapshots (older session, or older than what is applied) are ignored.
	* PaintSplatBatch(session, first, count, data): applied in sequence order; records already
	  applied are skipped; a gap or a grid-hash mismatch requests a snapshot while the replica keeps
	  applying (prediction stays close to the truth until the snapshot lands). Batches that arrive
	  before the replica has a baseline are queued.
	Owner: Chat 04.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PaintCodec = require(ReplicatedStorage.Shared.Paint.PaintCodec)
local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)

type SplatRecord = PaintTypes.SplatRecord
type TurfGrid = TurfGrid.TurfGrid

export type Hooks = {
	RequestSnapshot: (reason: string) -> (), -- ask the server for a snapshot (caller rate-limits)
	RegisterLayout: () -> (), -- (re)register the grid from the current map
	OnRecordApplied: (record: SplatRecord, result: PaintTypes.SplatResult?) -> (), -- (Chat 37) + the grid's result
	OnReset: (session: number) -> (),
	OnSnapshotApplied: () -> (),
	Warn: (message: string) -> (),
	Now: () -> number, -- seconds (os.clock on the client)
}

export type ReplicaStats = {
	BatchesApplied: number,
	RecordsApplied: number,
	SnapshotsApplied: number,
	SnapshotRequests: number,
	HashChecks: number,
	HashMismatches: number,
	Gaps: number,
	DecodeErrors: number,
	LayoutMismatches: number,
	Queued: number,
}

type Batch = { Session: number, FirstSequence: number, Count: number, Data: buffer }
type Snapshot = { Session: number, Sequence: number, Data: buffer }

type Fields = {
	_grid: TurfGrid,
	_hooks: Hooks,
	_session: number,
	_lastSequence: number,
	_ready: boolean, -- the grid has a server baseline for (_session, _lastSequence)
	_desynced: boolean, -- a gap or hash mismatch was seen; a snapshot is on its way
	_queue: { Batch },
	_pending: Snapshot?,
	_lastRequestAt: number,
	_stats: ReplicaStats,
}

local REQUEST_RETRY = 5 -- seconds before an unanswered snapshot request is repeated

local Replica = {}
Replica.__index = Replica

export type Replica = typeof(setmetatable({} :: Fields, Replica))

function Replica.new(grid: TurfGrid, hooks: Hooks): Replica
	return setmetatable({
		_grid = grid,
		_hooks = hooks,
		_session = 0,
		_lastSequence = 0,
		_ready = false,
		_desynced = false,
		_queue = {},
		_pending = nil,
		_lastRequestAt = -math.huge,
		_stats = {
			BatchesApplied = 0,
			RecordsApplied = 0,
			SnapshotsApplied = 0,
			SnapshotRequests = 0,
			HashChecks = 0,
			HashMismatches = 0,
			Gaps = 0,
			DecodeErrors = 0,
			LayoutMismatches = 0,
			Queued = 0,
		},
	} :: Fields, Replica)
end

local function isInteger(value: any): boolean
	return type(value) == "number" and value % 1 == 0 and value >= 0 and value < 2 ^ 52
end

function Replica._NeedSnapshot(self: Replica, reason: string)
	local now = self._hooks.Now()
	if now - self._lastRequestAt < REQUEST_RETRY then
		return
	end
	self._lastRequestAt = now
	self._stats.SnapshotRequests += 1
	self._hooks.RequestSnapshot(reason)
end

function Replica._Enqueue(self: Replica, batch: Batch)
	local queue = self._queue
	if #queue >= PaintConfig.ClientQueueLimit then
		table.remove(queue, 1)
	end
	table.insert(queue, batch)
	self._stats.Queued = #queue
end

-- Joining: register the current map and ask for the current state.
function Replica.Start(self: Replica)
	self._hooks.RegisterLayout()
	self:_NeedSnapshot("join")
end

function Replica.HandleReset(self: Replica, payload: any)
	if type(payload) ~= "table" or not isInteger(payload.Session) then
		self._hooks.Warn("ignored malformed PaintReset")
		return
	end
	if payload.Session <= self._session and self._ready then
		return -- stale
	end
	self._session = payload.Session
	self._lastSequence = 0
	self._ready = false
	self._desynced = false
	self._pending = nil
	self._grid:ResetOwners()
	local kept = {}
	for _, batch in self._queue do
		if batch.Session == payload.Session then
			table.insert(kept, batch)
		end
	end
	self._queue = kept
	self._stats.Queued = #kept
	self._hooks.OnReset(payload.Session)
end

function Replica.HandleSnapshot(self: Replica, payload: any)
	if
		type(payload) ~= "table"
		or not isInteger(payload.Session)
		or not isInteger(payload.Sequence)
		or typeof(payload.Data) ~= "buffer"
	then
		self._hooks.Warn("ignored malformed PaintSnapshot")
		return
	end
	if payload.Session < self._session then
		return -- older session
	end
	if self._ready and payload.Session == self._session and payload.Sequence < self._lastSequence then
		-- Older than what is applied (cannot happen on an ordered channel); applying it would lose
		-- the records in between, which are never resent.
		return
	end
	self._pending = payload :: Snapshot
	self:_TryApplyPending()
end

function Replica._TryApplyPending(self: Replica)
	local snapshot = self._pending
	if snapshot == nil then
		return
	end
	local grid = self._grid
	local header, headerError = PaintCodec.ReadSnapshotHeader(snapshot.Data)
	if header == nil then
		self._pending = nil
		self._stats.DecodeErrors += 1
		self._hooks.Warn("bad snapshot header: " .. tostring(headerError))
		self:_NeedSnapshot("bad snapshot")
		return
	end
	local function matches(): boolean
		return header.LayoutHash == grid:GetLayoutHash()
			and header.SurfaceCount == grid:GetSurfaceCount()
			and header.TotalCells == grid:GetTotalCells()
	end
	if not matches() then
		if header.SurfaceCount == 0 then
			grid:Clear() -- the server has no map registered: follow it with an empty grid
		else
			self._hooks.RegisterLayout()
		end
		if not matches() then
			self._ready = false
			self._stats.LayoutMismatches += 1
			return -- keep the snapshot until LayoutChanged() finds a matching map
		end
	end
	if snapshot.Session == self._session and self._ready and snapshot.Sequence < self._lastSequence then
		self._pending = nil
		return
	end
	local ok, applyError = PaintCodec.ApplySnapshot(grid, snapshot.Data)
	self._pending = nil
	if not ok then
		self._ready = false
		self._stats.DecodeErrors += 1
		self._hooks.Warn("snapshot rejected: " .. tostring(applyError))
		self:_NeedSnapshot("snapshot rejected")
		return
	end
	self._session = snapshot.Session
	self._lastSequence = snapshot.Sequence
	self._ready = true
	self._desynced = false
	self._lastRequestAt = -math.huge
	self._stats.SnapshotsApplied += 1
	self._hooks.OnSnapshotApplied()
	local queue = self._queue
	self._queue = {}
	self._stats.Queued = 0
	for _, batch in queue do
		if batch.Session == self._session then
			self:_ApplyBatch(batch)
		end
	end
end

-- Drops the local state and asks for a fresh snapshot, exactly like a late joiner (debug / tests).
function Replica.Resync(self: Replica)
	self._ready = false
	self._desynced = false
	self._pending = nil
	self._queue = {}
	self._stats.Queued = 0
	self._lastRequestAt = -math.huge
	self._grid:ResetOwners()
	self._hooks.RegisterLayout()
	self:_NeedSnapshot("resync")
end

-- The map changed (new ActiveMap, parts streamed in): retry a snapshot that waits for its layout.
function Replica.LayoutChanged(self: Replica)
	if self._pending ~= nil then
		self:_TryApplyPending()
	elseif not self._ready then
		self._hooks.RegisterLayout()
		self:_NeedSnapshot("layout changed")
	end
end

function Replica.HandleBatch(self: Replica, payload: any)
	if
		type(payload) ~= "table"
		or not isInteger(payload.Session)
		or not isInteger(payload.FirstSequence)
		or not isInteger(payload.Count)
		or typeof(payload.Data) ~= "buffer"
	then
		self._hooks.Warn("ignored malformed PaintSplatBatch")
		return
	end
	local batch = payload :: Batch
	if batch.Session < self._session then
		return -- stale session
	end
	if not self._ready or batch.Session ~= self._session then
		self:_Enqueue(batch)
		if self._pending == nil then
			self:_NeedSnapshot("no baseline")
		end
		return
	end
	self:_ApplyBatch(batch)
end

function Replica._ApplyBatch(self: Replica, batch: Batch)
	local records, hash, decodeError = PaintCodec.DecodeBatch(batch.Data, batch.FirstSequence, batch.Count)
	if records == nil then
		self._stats.DecodeErrors += 1
		self._desynced = true
		self._hooks.Warn("bad paint batch: " .. tostring(decodeError))
		self:_NeedSnapshot("bad batch")
		return
	end
	local stats = self._stats
	local gap = batch.FirstSequence > self._lastSequence + 1
	if gap then
		stats.Gaps += 1
		self._desynced = true
		self:_NeedSnapshot("sequence gap")
	end
	local grid = self._grid
	local hooks = self._hooks
	for _, record in records do
		if record.Sequence <= self._lastSequence then
			continue
		end
		local result = grid:ApplyRecord(record)
		self._lastSequence = record.Sequence
		stats.RecordsApplied += 1
		-- (Chat 37) the grid result rides along: the renderer skips far records that changed no cell's owner
		hooks.OnRecordApplied(record, result)
	end
	stats.BatchesApplied += 1
	-- (after a gap the hash cannot match; the snapshot is already on its way)
	if hash ~= nil and not gap and self._lastSequence == batch.FirstSequence + batch.Count - 1 then
		stats.HashChecks += 1
		if grid:GetHash() == hash then
			self._desynced = false
		else
			stats.HashMismatches += 1
			self._desynced = true
			hooks.Warn(
				string.format(
					"paint hash mismatch at sequence %d (local %08x, server %08x)",
					self._lastSequence,
					grid:GetHash(),
					hash
				)
			)
			self:_NeedSnapshot("hash mismatch")
		end
	end
end

function Replica.IsReady(self: Replica): boolean
	return self._ready
end

function Replica.IsDesynced(self: Replica): boolean
	return self._desynced
end

function Replica.GetSession(self: Replica): number
	return self._session
end

function Replica.GetLastSequence(self: Replica): number
	return self._lastSequence
end

function Replica.HasPendingSnapshot(self: Replica): boolean
	return self._pending ~= nil
end

function Replica.GetStats(self: Replica): ReplicaStats
	return table.clone(self._stats)
end

return Replica
