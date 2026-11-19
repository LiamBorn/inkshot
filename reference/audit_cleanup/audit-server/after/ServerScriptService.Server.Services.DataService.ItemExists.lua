--!strict
--[[
	DataService/ItemExists — the global "exists" counters (how many copies of each catalog key exist,
	for a future RAP / value system) and the serial numbers of item copies. They live in the SAME
	DataStore as the profiles, under ONE key (DataConfig.GlobalKey), written only with UpdateAsync.

	Record (Format 1): { Format = 1, Items = { [key] = { Exists: number, Serial: number } }, UpdatedAt }
	  key     ItemCatalog.KeyOf(itemId, skinId) (an item id or a skin id)
	  Exists  copies that exist (numbered copies held by profiles)
	  Serial  the highest serial handed out to any server (serials are unique per key; Exists <= Serial)

	Per server:
	  * Pool: reserved, unused serials per key. TakeSerial / ReturnSerial never yield.
	  * EnsureSerialsAsync(needs, timeout?): reserves what the pool lacks with one UpdateAsync. One
	    write of the key is in flight at a time; callers arriving meanwhile wait and retry. A key
	    reserved again within BlockGrowWindow reserves a doubled block (<= BlockMax), so busy keys
	    (starter items on a full server) are mostly served from the pool.
	  * Commit(key, n): n copies numbered from this server's serials now exist. These pending deltas
	    ride on every write of the key; Step writes them at most once per FlushInterval (non-critical:
	    it needs budget) and ShutdownAsync at BindToClose. A failed write keeps them for the next one
	    (nothing is lost unless the server dies without BindToClose).
	  * ShutdownAsync also returns the unused tail of this server's reservations when no other server
	    reserved after it (fewer gaps in the serials).
	  * GetCounts: the latest known Exists (+ this server's not yet written deltas) per key. Refreshed
	    by every write and by a GetAsync every RefreshInterval while active (other servers' copies);
	    OnCountsChanged fires when they change.
	Every UpdateAsync transform is pure (it may run more than once); the outcome of the last run is
	used. A stored value that is not this record (garbage, a newer Format) is never overwritten.
	Dependencies (store, clocks, wait, spawn, log) are injected: specs drive it on a MockDataStore.
	Owner: Chat 35.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local DataConfig = require(script.Parent.DataConfig)
local Util = require(script.Parent.Util)

export type RequestKind = "Get" | "Update"

-- The store shape (RobloxDataStore, MockDataStore, fakes): the same as ProfileManager.Store.
export type Store = {
	Name: string,
	Kind: string,
	GetAsync: (self: any, key: string) -> any,
	UpdateAsync: (self: any, key: string, transform: (any) -> any, userIds: { number }?) -> any,
	GetRequestBudget: (self: any, kind: RequestKind) -> number,
}

export type Logger = {
	Debug: (self: any, format: string, ...any) -> (),
	Info: (self: any, format: string, ...any) -> (),
	Warn: (self: any, format: string, ...any) -> (),
	Error: (self: any, format: string, ...any) -> (),
}

export type Entry = { Exists: number, Serial: number }

export type Record = {
	Format: number,
	Items: { [string]: Entry },
	UpdatedAt: number,
}

export type Config = DataConfig.ExistsConfig & {
	RetryAttempts: number,
	RetryBaseDelay: number,
	RetryMaxDelay: number,
	RetryJitter: number?, -- (audit 2026-11-13, Lows: server_meta#18) DataConfig.RetryJitter (nil / 0 = exact delays)
}

export type Deps = {
	Store: Store?,
	Key: string?,
	Config: Config?,
	Now: (() -> number)?, -- unix seconds
	Clock: (() -> number)?, -- monotonic seconds
	Wait: ((seconds: number) -> ())?,
	Random: (() -> number)?, -- (audit 2026-11-13, Lows: server_meta#18) [0, 1), the retry jitter's source (default: see new)
	Spawn: ((fn: () -> ()) -> ())?,
	Log: Logger?,
	OnCountsChanged: (() -> ())?,
}

export type Stats = {
	Writes: number,
	Reads: number,
	Failures: number,
	Corrupt: number,
	Pending: number, -- copies committed and not written yet
	Pooled: number, -- reserved serials not handed out yet
	LastError: string?,
}

local RECORD_FORMAT = 1
-- Error codes that retrying cannot fix (as in ProfileManager).
local ItemExists = {}
ItemExists.__index = ItemExists

type Fields = {
	_store: Store?,
	_key: string,
	_config: Config,
	_now: () -> number,
	_clock: () -> number,
	_wait: (number) -> (),
	_random: (() -> number)?, -- (audit 2026-11-13, Lows: server_meta#18) the retry jitter's source; nil = exact delays
	_spawn: (() -> ()) -> (),
	_log: Logger?,
	_onCountsChanged: (() -> ())?,
	_known: { [string]: Entry },
	_pending: { [string]: number },
	_inFlight: { [string]: number },
	_wanted: { [string]: number },
	_pool: { [string]: { number } },
	_block: { [string]: number },
	_lastReserveAt: { [string]: number },
	_writing: boolean,
	_reading: boolean,
	_closed: boolean,
	_lastWriteAt: number,
	_lastReadAt: number,
	_stats: Stats,
}

export type ItemExists = typeof(setmetatable({} :: Fields, ItemExists))

local function defaultConfig(): Config
	local merged = table.clone(DataConfig.Exists) :: any
	merged.RetryAttempts = DataConfig.RetryAttempts
	merged.RetryBaseDelay = DataConfig.RetryBaseDelay
	merged.RetryMaxDelay = DataConfig.RetryMaxDelay
	merged.RetryJitter = DataConfig.RetryJitter -- (audit 2026-11-13, Lows: server_meta#18)
	return merged :: Config
end

-- (audit 2026-11-13, Lows: server_meta#18) the retry jitter's default random source: [0, 1), unseeded (differs per server)
local jitterRandom = Random.new()
local function defaultRandom(): number
	return jitterRandom:NextNumber()
end

function ItemExists.new(deps: Deps): ItemExists
	local given: Deps = deps
	local clock = given.Clock or os.clock
	local fields: Fields = {
		_store = given.Store,
		_key = given.Key or DataConfig.GlobalKey,
		_config = given.Config or defaultConfig(),
		_now = given.Now or os.time,
		_clock = clock,
		_wait = given.Wait or function(seconds: number)
			task.wait(seconds)
		end,
		-- (audit 2026-11-13, Lows: server_meta#18) as in ProfileManager: deps.Random, else a per-server stream, but only with
		-- the real wait (a caller with its own Wait keeps exact delays unless it passes Random too)
		_random = given.Random or (if given.Wait == nil then defaultRandom else nil),
		_spawn = given.Spawn or function(fn: () -> ())
			task.spawn(fn)
		end,
		_log = given.Log,
		_onCountsChanged = given.OnCountsChanged,
		_known = {},
		_pending = {},
		_inFlight = {},
		_wanted = {},
		_pool = {},
		_block = {},
		_lastReserveAt = {},
		_writing = false,
		_reading = false,
		_closed = false,
		_lastWriteAt = clock(),
		_lastReadAt = -math.huge,
		_stats = { Writes = 0, Reads = 0, Failures = 0, Corrupt = 0, Pending = 0, Pooled = 0, LastError = nil },
	}
	return setmetatable(fields, ItemExists)
end

------------------------------------------------------------------------------------------------
-- Records (pure)
------------------------------------------------------------------------------------------------

local function wholeNonNegative(value: any): number?
	if Util.isInteger(value) and value >= 0 then
		return value
	end
	return nil
end

--[[
	The stored value as a record copy: nil -> an empty record; garbage or a newer Format -> nil + reason
	(never overwritten). Malformed entries are dropped from the copy (a later write stores the clean one).
]]
function ItemExists.normalize(value: any, now: number): (Record?, string?)
	if value == nil then
		return { Format = RECORD_FORMAT, Items = {}, UpdatedAt = now }, nil
	end
	if type(value) ~= "table" then
		return nil, "stored value is a " .. type(value)
	end
	if not Util.isInteger(value.Format) or value.Format < 1 then
		return nil, "record has no valid Format"
	end
	if value.Format > RECORD_FORMAT then
		return nil, string.format("record Format %d is newer than this server", value.Format)
	end
	local items: { [string]: Entry } = {}
	if type(value.Items) == "table" then
		for key, entry in value.Items do
			if type(key) == "string" and type(entry) == "table" then
				local exists = wholeNonNegative(entry.Exists)
				local serial = wholeNonNegative(entry.Serial)
				if exists ~= nil and serial ~= nil then
					items[key] = { Exists = exists, Serial = math.max(serial, exists) }
				end
			end
		end
	end
	return {
		Format = RECORD_FORMAT,
		Items = items,
		UpdatedAt = if MathUtil.isFinite(value.UpdatedAt) then value.UpdatedAt else now,
	},
		nil
end

local function entryOf(record: Record, key: string): Entry
	local entry = record.Items[key]
	if entry == nil then
		entry = { Exists = 0, Serial = 0 }
		record.Items[key] = entry
	end
	return entry
end

export type Change = {
	Reserved: { [string]: { From: number, To: number } },
	Returned: { [string]: { number } },
}

--[[
	Applies one write to a record copy (mutates it): reserves `wanted[key]` serials per key, adds the
	`deltas` (copies that now exist) and, with `returning`, gives back the unused tail of each key's
	pooled serials (only serials above everything anyone else reserved). Pure: same inputs, same result.
]]
function ItemExists.apply(
	record: Record,
	wanted: { [string]: number },
	deltas: { [string]: number },
	returning: { [string]: { number } }?
): Change
	local change: Change = { Reserved = {}, Returned = {} }
	for key, count in wanted do
		if count > 0 then
			local entry = entryOf(record, key)
			change.Reserved[key] = { From = entry.Serial + 1, To = entry.Serial + count }
			entry.Serial += count
		end
	end
	for key, delta in deltas do
		if delta ~= 0 then
			local entry = entryOf(record, key)
			entry.Exists = math.max(0, entry.Exists + delta)
			entry.Serial = math.max(entry.Serial, entry.Exists)
		end
	end
	if returning ~= nil then
		for key, serials in returning do
			local entry = record.Items[key]
			if entry ~= nil and #serials > 0 then
				local mine: { [number]: boolean } = {}
				for _, serial in serials do
					mine[serial] = true
				end
				local returned: { number } = {}
				while entry.Serial > entry.Exists and mine[entry.Serial] do
					table.insert(returned, entry.Serial)
					entry.Serial -= 1
				end
				if #returned > 0 then
					change.Returned[key] = returned
				end
			end
		end
	end
	return change
end

------------------------------------------------------------------------------------------------
-- Store access
------------------------------------------------------------------------------------------------

function ItemExists.SetStore(self: ItemExists, store: Store)
	self._store = store
	self._lastWriteAt = self._clock()
end

function ItemExists.GetStore(self: ItemExists): Store?
	return self._store
end

local isRetryable = Util.isRetryable -- (audit 2026-11-12, modular) the one list and test: DataService/Util

function ItemExists._logf(self: ItemExists, level: "Info" | "Warn" | "Error", format: string, ...: any)
	local log = self._log
	if log ~= nil then
		(log :: any)[level](log, format, ...)
	end
end

--[[
	Runs `request` with retries and backoff. Critical requests wait for budget (bounded) and then try;
	others give up at once ("Budget") when the budget is at or below BudgetReserve.
]]
function ItemExists._call(self: ItemExists, store: Store, kind: RequestKind, critical: boolean, request: () -> any): (boolean, any)
	local config = self._config
	local lastError = "no attempts"
	for attempt = 1, config.RetryAttempts do
		if critical then
			local waited = 0
			while store:GetRequestBudget(kind) < 1 and waited < config.ReserveTimeout do
				self._wait(config.WritePoll)
				waited += config.WritePoll
			end
		elseif store:GetRequestBudget(kind) <= config.BudgetReserve then
			return false, "Budget"
		end
		local ok, result = pcall(request)
		if ok then
			return true, result
		end
		lastError = tostring(result)
		if not isRetryable(lastError) then
			break
		end
		if attempt < config.RetryAttempts then
			-- (audit 2026-11-13, Lows: server_meta#18) jittered as in ProfileManager._call; never above RetryMaxDelay
			self._wait(Util.retryDelay(config.RetryBaseDelay, config.RetryMaxDelay, attempt, config.RetryJitter, self._random))
		end
	end
	return false, lastError
end

function ItemExists._setKnown(self: ItemExists, items: { [string]: Entry }): boolean
	local changed = false
	for key, entry in items do
		local old = self._known[key]
		if old == nil or old.Exists ~= entry.Exists or old.Serial ~= entry.Serial then
			changed = true
		end
		self._known[key] = { Exists = entry.Exists, Serial = entry.Serial }
	end
	return changed
end

function ItemExists._countsChanged(self: ItemExists)
	local callback = self._onCountsChanged
	if callback ~= nil then
		local ok, err = pcall(function()
			callback()
		end)
		if not ok then
			self:_logf("Warn", "exists counts listener failed: %s", tostring(err))
		end
	end
end

local function merge(into: { [string]: number }, from: { [string]: number })
	for key, value in from do
		into[key] = (into[key] or 0) + value
	end
end

--[[
	One UpdateAsync of the global key: reserves the wanted serials, writes the pending deltas and (when
	closing) returns unused pooled serials. Yields. Only one runs at a time (false when busy).
]]
function ItemExists._writeAsync(self: ItemExists, critical: boolean, closing: boolean): boolean
	local store = self._store
	if store == nil or self._writing then
		return false
	end
	-- Closing: nothing new is reserved (a leftover wish from a failed reservation is dropped).
	local wanted: { [string]: number } = if closing then {} else self._wanted
	self._wanted = {}
	local deltas = self._pending
	self._pending = {}
	merge(self._inFlight, deltas)
	local returning: { [string]: { number } }? = nil
	if closing then
		local pools: { [string]: { number } } = {}
		for key, pool in self._pool do
			if #pool > 0 then
				pools[key] = table.clone(pool)
			end
		end
		returning = pools
	end

	local outcome: { Kind: string, Change: Change?, Items: { [string]: Entry }?, Detail: string? } = { Kind = "Failed" }
	-- (audit 2026-11-13, Lows: server_meta#17) _writing is set right before the request (nothing above yields, so the check
	-- at the top still holds) and the request runs protected, so the flag always clears below: if anything in it threw (a
	-- budget read, say), no later write of the key could start. A throw is a failed write (everything kept for the next one).
	self._writing = true
	local called, ok, err = pcall(self._call, self, store, "Update" :: RequestKind, critical, function()
		return store:UpdateAsync(self._key, function(current: any): any
			local record, corrupt = ItemExists.normalize(current, self._now())
			if record == nil then
				outcome = { Kind = "Corrupt", Detail = corrupt }
				return nil
			end
			local change = ItemExists.apply(record, wanted, deltas, returning)
			record.UpdatedAt = self._now()
			outcome = { Kind = "Written", Change = change, Items = Util.deepCopy(record.Items) }
			return record
		end, nil)
	end)
	self._writing = false
	if not called then
		err = "crashed: " .. tostring(ok) -- (audit 2026-11-13, Lows: server_meta#17) pcall's error
		ok = false
	end
	for key, delta in deltas do
		local left = (self._inFlight[key] or 0) - delta
		if left ~= 0 then
			self._inFlight[key] = left
		else
			self._inFlight[key] = nil
		end
	end

	if not ok or outcome.Kind ~= "Written" then
		-- Keep everything for the next write.
		merge(self._pending, deltas)
		for key, count in wanted do
			self._wanted[key] = math.max(self._wanted[key] or 0, count)
		end
		self._stats.Failures += 1
		if outcome.Kind == "Corrupt" then
			self._stats.Corrupt += 1
		end
		local detail = if not ok then tostring(err) else (outcome.Detail or outcome.Kind)
		self._stats.LastError = detail
		if detail ~= "Budget" then
			self:_logf("Warn", "item exists write failed (%s); %d pending copies kept", detail, self:_pendingCount())
		end
		return false
	end

	local change = outcome.Change :: Change
	for key, range in change.Reserved do
		local pool = self._pool[key] or {}
		for serial = range.From, range.To do
			table.insert(pool, serial)
		end
		table.sort(pool)
		self._pool[key] = pool
	end
	for key, returned in change.Returned do
		local pool = self._pool[key]
		if pool ~= nil then
			for _, serial in returned do
				local index = table.find(pool, serial)
				if index ~= nil then
					table.remove(pool, index)
				end
			end
		end
	end
	self._stats.Writes += 1
	self._lastWriteAt = self._clock()
	self._lastReadAt = self._lastWriteAt
	local changed = self:_setKnown(outcome.Items :: { [string]: Entry })
	if changed or next(deltas) ~= nil then
		self:_countsChanged()
	end
	return true
end

function ItemExists._pendingCount(self: ItemExists): number
	local total = 0
	for _, delta in self._pending do
		total += delta
	end
	return total
end

------------------------------------------------------------------------------------------------
-- Serials
------------------------------------------------------------------------------------------------

-- How many serials of each key the pool lacks for `needs` (only keys that lack some).
function ItemExists._missing(self: ItemExists, needs: { [string]: number }): { [string]: number }
	local missing: { [string]: number } = {}
	for key, count in needs do
		local have = #(self._pool[key] or {})
		if count > have then
			missing[key] = count - have
		end
	end
	return missing
end

-- The block to reserve for `key` now (doubles when the key is reserved again soon).
function ItemExists._blockFor(self: ItemExists, key: string): number
	local now = self._clock()
	local last = self._lastReserveAt[key]
	local block = 1
	if last ~= nil and now - last <= self._config.BlockGrowWindow then
		block = math.min((self._block[key] or 1) * 2, self._config.BlockMax)
	end
	self._block[key] = block
	self._lastReserveAt[key] = now
	return block
end

--[[
	Makes sure the pool holds `needs[key]` serials per key, reserving what is missing (one write, which
	also carries the pending deltas). Yields. Returns whether every need is covered; false after
	`timeout` seconds, when the write failed, or when closed (the caller numbers its copies later).
]]
function ItemExists.EnsureSerialsAsync(self: ItemExists, needs: { [string]: number }, timeout: number?): boolean
	local deadline = self._clock() + (timeout or self._config.ReserveTimeout)
	while true do
		local missing = self:_missing(needs)
		if next(missing) == nil then
			return true
		end
		if self._closed or self._store == nil or self._clock() > deadline then
			return false
		end
		if self._writing then
			self._wait(self._config.WritePoll)
		else
			for key, count in missing do
				self._wanted[key] = math.max(self._wanted[key] or 0, math.max(count, self:_blockFor(key)))
			end
			if not self:_writeAsync(true, false) then
				return next(self:_missing(needs)) == nil
			end
		end
	end
end

-- A reserved serial of `key` (the smallest), or nil when the pool is empty. Never yields.
function ItemExists.TakeSerial(self: ItemExists, key: string): number?
	local pool = self._pool[key]
	if pool == nil or #pool == 0 then
		return nil
	end
	return table.remove(pool, 1)
end

-- Gives back a serial that was taken but not used (the grant failed). Never yields.
function ItemExists.ReturnSerial(self: ItemExists, key: string, serial: number)
	if not Util.isInteger(serial) or serial < 1 then
		return
	end
	local pool = self._pool[key] or {}
	if table.find(pool, serial) == nil then
		table.insert(pool, serial)
		table.sort(pool)
	end
	self._pool[key] = pool
end

-- `count` copies of `key` numbered from this server's serials now exist (negative: removed). Never yields.
function ItemExists.Commit(self: ItemExists, key: string, count: number?)
	local delta = count or 1
	if not Util.isInteger(delta) or delta == 0 then
		return
	end
	local value = (self._pending[key] or 0) + delta
	if value ~= 0 then
		self._pending[key] = value
	else
		self._pending[key] = nil
	end
	self:_countsChanged()
end

------------------------------------------------------------------------------------------------
-- Counts, flushing, refresh, shutdown
------------------------------------------------------------------------------------------------

-- The latest known number of copies of `key` (global Exists + this server's unwritten deltas).
function ItemExists.GetCount(self: ItemExists, key: string): number
	local known = self._known[key]
	local base = if known ~= nil then known.Exists else 0
	return math.max(0, base + (self._inFlight[key] or 0) + (self._pending[key] or 0))
end

-- GetCount for `keys` (or every key known or pending).
function ItemExists.GetCounts(self: ItemExists, keys: { string }?): { [string]: number }
	local counts: { [string]: number } = {}
	if keys ~= nil then
		for _, key in keys do
			counts[key] = self:GetCount(key)
		end
		return counts
	end
	for key in self._known do
		counts[key] = self:GetCount(key)
	end
	for key in self._pending do
		counts[key] = self:GetCount(key)
	end
	for key in self._inFlight do
		counts[key] = self:GetCount(key)
	end
	return counts
end

function ItemExists.HasPending(self: ItemExists): boolean
	return next(self._pending) ~= nil
end

-- Writes the pending deltas now (yields). Returns whether nothing is left pending.
function ItemExists.FlushAsync(self: ItemExists, critical: boolean?): boolean
	if next(self._pending) == nil then
		return true
	end
	if self._writing then
		return false
	end
	return self:_writeAsync(critical == true, false)
end

-- Reads the global key (yields): learns other servers' counts. Never writes.
function ItemExists.RefreshAsync(self: ItemExists): boolean
	local store = self._store
	if store == nil or self._reading then
		return false
	end
	self._reading = true
	-- (audit 2026-11-13, Lows: server_meta#17) protected like _writeAsync, so _reading always clears (Step starts no flush
	-- or refresh while it is set); a throw is a failed read
	local called, ok, value = pcall(self._call, self, store, "Get" :: RequestKind, false, function()
		return store:GetAsync(self._key)
	end)
	self._reading = false
	self._lastReadAt = self._clock()
	if not called then
		self:_logf("Warn", "item exists read failed: %s", tostring(ok))
		return false
	end
	if not ok then
		return false
	end
	self._stats.Reads += 1
	local record = ItemExists.normalize(value, self._now())
	if record == nil then
		return false
	end
	if self:_setKnown(record.Items) then
		self:_countsChanged()
	end
	return true
end

--[[
	Called every few seconds (DataService's loop; never yields): starts a flush when deltas are pending
	and the last write is FlushInterval old, or (while `active`) a refresh when nothing was read or
	written for RefreshInterval.
]]
function ItemExists.Step(self: ItemExists, active: boolean)
	if self._closed or self._store == nil or self._writing or self._reading then
		return
	end
	local now = self._clock()
	local config = self._config
	if next(self._pending) ~= nil and now - self._lastWriteAt >= config.FlushInterval then
		self._spawn(function()
			self:_writeAsync(false, false)
		end)
	elseif active and now - math.max(self._lastReadAt, self._lastWriteAt) >= config.RefreshInterval then
		self._spawn(function()
			self:RefreshAsync()
		end)
	end
end

--[[
	BindToClose: no new reservations; waits for a write in flight, then writes the pending deltas and
	returns unused serials (critical, with retries) within `timeout` seconds. Yields. Returns whether
	nothing is left pending.
]]
function ItemExists.ShutdownAsync(self: ItemExists, timeout: number?): boolean
	self._closed = true
	local limit = timeout or self._config.ShutdownTimeout
	local started = self._clock()
	while self._writing and self._clock() - started < limit do
		self._wait(self._config.WritePoll)
	end
	if self._store == nil then
		return next(self._pending) == nil
	end
	local pooled = false
	for _, pool in self._pool do
		if #pool > 0 then
			pooled = true
			break
		end
	end
	if next(self._pending) == nil and not pooled then
		return true
	end
	if self._writing then
		self:_logf("Error", "item exists: shutdown flush skipped (a write is still in flight); %d copies uncounted", self:_pendingCount())
		return false
	end
	local ok = self:_writeAsync(true, true)
	if not ok then
		self:_logf("Error", "item exists: shutdown flush failed; %d copies uncounted", self:_pendingCount())
	end
	return ok
end

function ItemExists.IsClosed(self: ItemExists): boolean
	return self._closed
end

function ItemExists.GetStats(self: ItemExists): Stats
	local stats = table.clone(self._stats)
	stats.Pending = self:_pendingCount()
	local pooled = 0
	for _, pool in self._pool do
		pooled += #pool
	end
	stats.Pooled = pooled
	return stats
end

-- Reserved, unused serials per key (diagnostics and specs).
function ItemExists.GetPool(self: ItemExists, key: string): { number }
	return table.clone(self._pool[key] or {})
end

return ItemExists
