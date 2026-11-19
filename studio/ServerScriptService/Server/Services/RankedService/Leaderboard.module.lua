--!strict
--[[
	Leaderboard — the ranked season ladder on an OrderedDataStore (one store per season), with the
	DataStore request budgets respected.

	* Submit(userId, score) queues a write; the latest score per user wins (coalesced). Unranked
	  players (score nil) are removed from the board.
	* Flush(maxWrites) writes queued scores while SetIncrementSortedAsync budget stays above the
	  reserve (the rest waits for the next flush). Yields.
	* Refresh() reads the top Size entries with one GetSortedAsync when its budget allows. Yields.
	* GetEntries() is the cached top list ({ Rank, UserId, Score }).
	Studio uses the in-memory ordered mock (newMockBackend). Scores are Tiers.ladderScore values.
	Owner: Chat 22.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

export type RequestKind = "Write" | "Read"

export type Entry = { Rank: number, UserId: number, Score: number }

-- The subset of OrderedDataStore the leaderboard uses (reads return plain { key, value } rows).
export type Backend = {
	SetAsync: (self: any, key: string, value: number) -> (),
	RemoveAsync: (self: any, key: string) -> (),
	ReadTop: (self: any, count: number) -> { { key: string, value: number } },
}

export type Deps = {
	Backend: Backend,
	Size: number?,
	Budget: ((kind: RequestKind) -> number)?,
	BudgetReserve: number?,
	Log: Log.Logger?,
}

local Leaderboard = {}
Leaderboard.__index = Leaderboard

type LeaderboardData = {
	_backend: Backend,
	_size: number,
	_budget: (kind: RequestKind) -> number,
	_reserve: number,
	_log: Log.Logger,
	_pending: { [number]: number | false }, -- UserId -> score (false = remove)
	_order: { number }, -- pending UserIds in submission order
	_entries: { Entry },
	RefreshedAt: number?, -- os.clock of the last successful read
	Writes: number,
	Reads: number,
}

export type Leaderboard = typeof(setmetatable({} :: LeaderboardData, Leaderboard))

local LADDER = RankedConfig.Leaderboard

export type MockBackend = Backend & { Data: { [string]: number }, FailNext: number }

function Leaderboard.newMockBackend(): MockBackend
	local mock = { Data = {} :: { [string]: number }, FailNext = 0 }
	local function maybeFail(self: any)
		if self.FailNext > 0 then
			self.FailNext -= 1
			error("MockLadder: simulated failure", 0)
		end
	end
	function mock.SetAsync(self: any, key: string, value: number)
		maybeFail(self)
		self.Data[key] = value
	end
	function mock.RemoveAsync(self: any, key: string)
		maybeFail(self)
		self.Data[key] = nil
	end
	function mock.ReadTop(self: any, count: number): { { key: string, value: number } }
		maybeFail(self)
		local rows: { { key: string, value: number } } = {}
		for key, value in self.Data do
			table.insert(rows, { key = key, value = value })
		end
		table.sort(rows, function(a, b)
			if a.value ~= b.value then
				return a.value > b.value
			end
			return a.key < b.key
		end)
		while #rows > count do
			table.remove(rows)
		end
		return rows
	end
	return (mock :: any) :: MockBackend
end

-- Wraps a real OrderedDataStore.
function Leaderboard.fromOrderedDataStore(store: OrderedDataStore): Backend
	local backend = {}
	function backend.SetAsync(_self: any, key: string, value: number)
		store:SetAsync(key, value)
	end
	function backend.RemoveAsync(_self: any, key: string)
		store:RemoveAsync(key)
	end
	function backend.ReadTop(_self: any, count: number): { { key: string, value: number } }
		local pages = store:GetSortedAsync(false, math.clamp(count, 1, 100))
		local rows: { { key: string, value: number } } = {}
		for _, row in pages:GetCurrentPage() do
			table.insert(rows, { key = tostring(row.key), value = tonumber(row.value) or 0 })
		end
		return rows
	end
	return (backend :: any) :: Backend
end

function Leaderboard.new(deps: Deps): Leaderboard
	assert(deps.Backend ~= nil, "Leaderboard.new: deps.Backend required")
	local self: LeaderboardData = {
		_backend = deps.Backend,
		_size = deps.Size or LADDER.Size,
		_budget = deps.Budget or function(_kind: RequestKind): number
			return math.huge
		end,
		_reserve = deps.BudgetReserve or LADDER.BudgetReserve,
		_log = deps.Log or Log.new("RankedLeaderboard"),
		_pending = {},
		_order = {},
		_entries = {},
		RefreshedAt = nil,
		Writes = 0,
		Reads = 0,
	}
	return setmetatable(self, Leaderboard)
end

-- Queues `score` for `userId` (nil = remove from the board). Does not yield.
function Leaderboard.Submit(self: Leaderboard, userId: number, score: number?)
	if self._pending[userId] == nil then
		table.insert(self._order, userId)
	end
	self._pending[userId] = if score == nil then false else math.max(0, math.floor(score))
end

function Leaderboard.PendingCount(self: Leaderboard): number
	return #self._order
end

-- Writes up to `maxWrites` queued scores while the budget allows. Returns writes done. Yields.
function Leaderboard.Flush(self: Leaderboard, maxWrites: number?): number
	local limit = maxWrites or LADDER.WritesPerFlush
	local done = 0
	while done < limit and #self._order > 0 do
		if self._budget("Write") <= self._reserve then
			break
		end
		local userId = table.remove(self._order, 1) :: number
		local score = self._pending[userId]
		self._pending[userId] = nil
		local key = tostring(userId)
		local ok, err = pcall(function()
			if score == false or score == nil then
				self._backend:RemoveAsync(key)
			else
				self._backend:SetAsync(key, score :: number)
			end
		end)
		self.Writes += 1
		if not ok then
			self._log:Warn("ladder write for %d failed: %s (requeued)", userId, tostring(err))
			if self._pending[userId] == nil then
				self._pending[userId] = score :: any
				table.insert(self._order, userId)
			end
			break
		end
		done += 1
	end
	return done
end

-- Reads the top of the board. Returns whether it refreshed. Yields.
function Leaderboard.Refresh(self: Leaderboard): boolean
	if self._budget("Read") <= self._reserve then
		return false
	end
	self.Reads += 1
	local ok, rows = pcall(function()
		return self._backend:ReadTop(self._size)
	end)
	if not ok or type(rows) ~= "table" then
		self._log:Warn("ladder read failed: %s", tostring(rows))
		return false
	end
	local entries: { Entry } = {}
	for _, row in rows :: { { key: string, value: number } } do
		local userId = tonumber(row.key)
		if userId ~= nil and type(row.value) == "number" then
			table.insert(entries, { Rank = #entries + 1, UserId = userId, Score = row.value })
		end
	end
	self._entries = entries
	self.RefreshedAt = os.clock()
	return true
end

function Leaderboard.GetEntries(self: Leaderboard): { Entry }
	local copy: { Entry } = {}
	for _, entry in self._entries do
		table.insert(copy, { Rank = entry.Rank, UserId = entry.UserId, Score = entry.Score })
	end
	return copy
end

return Leaderboard
