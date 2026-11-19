--!strict
-- Ranked persistence (RankedStore: sandbox mock, atomic transforms, retries, request budgets) and
-- the season ladder (Leaderboard: coalesced budget-aware writes, top reads).

local ServerScriptService = game:GetService("ServerScriptService")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local RankedServiceFolder = ServerScriptService.Server.Services.RankedService
local Leaderboard = require(RankedServiceFolder.Leaderboard) :: any
local RankedStore = require(RankedServiceFolder.RankedStore) :: any

local function quietLog(): any
	local noop = function() end
	return { Debug = noop, Info = noop, Warn = noop, Error = noop }
end

local function newStore(backend: any, extra: { [string]: any }?): any
	local deps: { [string]: any } = {
		Kind = "Mock",
		Backend = backend,
		KeyPrefix = "Sandbox_",
		Sleep = function() end,
		Log = quietLog(),
	}
	local more: { [string]: any } = extra or {}
	for key, value in more do
		deps[key] = value
	end
	return RankedStore.new(deps)
end

return function(t: TestKit.Context)
	t.describe("RankedStore", function()
		t.it("keeps sandbox keys apart and loads nothing for new players", function()
			local backend = RankedStore.newMockBackend()
			local store = newStore(backend)
			t.expect(store:KeyFor(42)).toBe("Sandbox_42")
			local ok, data = store:LoadAsync(42)
			t.expect(ok).toBe(true)
			t.expect(data).toBeNil()
		end)

		t.it("applies transforms atomically with copy semantics", function()
			local backend = RankedStore.newMockBackend()
			local store = newStore(backend)
			local ok, stored = store:UpdateAsync(7, function(old: any): any
				t.expect(old).toBeNil()
				return { Count = 1 }
			end)
			t.expect(ok).toBe(true)
			t.expect(stored.Count).toBe(1)
			stored.Count = 99 -- callers never alias the stored value
			local _, again = store:UpdateAsync(7, function(old: any): any
				return { Count = old.Count + 1 }
			end)
			t.expect(again.Count).toBe(2)
			t.expect(backend.Data["Sandbox_7"].Count).toBe(2)
		end)

		t.it("retries failures with backoff and gives up after the configured attempts", function()
			local backend = RankedStore.newMockBackend()
			local sleeps: { number } = {}
			local store = newStore(backend, {
				Attempts = 3,
				RetryBaseDelay = 1,
				Sleep = function(seconds: number)
					table.insert(sleeps, seconds)
				end,
			})
			backend.FailNext = 2
			local ok = store:UpdateAsync(1, function(): any
				return { A = true }
			end)
			t.expect(ok).toBe(true)
			t.expect(sleeps).toEqual({ 1, 2 })
			backend.FailNext = 5
			local failed, reason = store:LoadAsync(1)
			t.expect(failed).toBe(false)
			t.expect(tostring(reason)).toContain("simulated")
		end)

		t.it("waits for request budget above the reserve", function()
			local backend = RankedStore.newMockBackend()
			local budget = 0
			local waits = 0
			local store = newStore(backend, {
				BudgetReserve = 2,
				BudgetWait = 1,
				Budget = function(): number
					return budget
				end,
				Sleep = function()
					waits += 1
					if waits >= 3 then
						budget = 10
					end
				end,
			})
			local ok = store:LoadAsync(5)
			t.expect(ok).toBe(true)
			t.expect(waits).toBe(3)
			budget = 0
			local starved = newStore(backend, {
				Budget = function(): number
					return 0
				end,
				MaxBudgetWait = 3,
				BudgetWait = 1,
			})
			local denied, why = starved:LoadAsync(5)
			t.expect(denied).toBe(false)
			t.expect(why).toBe("BudgetExhausted")
		end)
	end)

	t.describe("Leaderboard", function()
		t.it("coalesces writes and reads the top of the ladder in order", function()
			local backend = Leaderboard.newMockBackend()
			local board = Leaderboard.new({ Backend = backend, Size = 3, Log = quietLog() })
			board:Submit(1, 500)
			board:Submit(2, 900)
			board:Submit(1, 650) -- the latest score wins
			board:Submit(3, 100)
			board:Submit(4, 1200)
			t.expect(board:PendingCount()).toBe(4)
			t.expect(board:Flush(10)).toBe(4)
			t.expect(backend.Data["1"]).toBe(650)
			t.expect(board:Refresh()).toBe(true)
			local entries = board:GetEntries()
			t.expect(#entries).toBe(3)
			t.expect(entries[1]).toEqual({ Rank = 1, UserId = 4, Score = 1200 })
			t.expect(entries[2].UserId).toBe(2)
			t.expect(entries[3].UserId).toBe(1)
			board:Submit(4, nil) -- unranked again: off the board
			board:Flush(10)
			board:Refresh()
			t.expect(board:GetEntries()[1].UserId).toBe(2)
		end)

		t.it("respects the write/read budgets and requeues failed writes", function()
			local backend = Leaderboard.newMockBackend()
			local budgets: { [string]: number } = { Write = 3, Read = 0 }
			local board = Leaderboard.new({
				Backend = backend,
				BudgetReserve = 2,
				Log = quietLog(),
				Budget = function(kind: string): number
					return budgets[kind]
				end,
			})
			board:Submit(1, 10)
			board:Submit(2, 20)
			t.expect(board:Flush(10)).toBe(2) -- budget 3 > reserve 2
			budgets.Write = 2
			board:Submit(3, 30)
			t.expect(board:Flush(10)).toBe(0)
			t.expect(board:PendingCount()).toBe(1)
			t.expect(board:Refresh()).toBe(false)
			budgets.Write = 10
			backend.FailNext = 1
			t.expect(board:Flush(10)).toBe(0)
			t.expect(board:PendingCount()).toBe(1)
			t.expect(board:Flush(10)).toBe(1)
			t.expect(backend.Data["3"]).toBe(30)
		end)
	end)
end
