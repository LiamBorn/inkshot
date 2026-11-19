--!strict
-- DataService/ItemExists (Chat 35): the global exists record under ONE key of the profile store —
-- pure record maths, unique serials across servers sharing the store, batched deltas (at most one
-- flush per FlushInterval, carried by reservations, kept on failures and retried), refreshes, the
-- shutdown flush that returns unused serials, budget gating, and records that are never overwritten.

local ServerScriptService = game:GetService("ServerScriptService")

local DataFolder = ServerScriptService.Server.Services.DataService
local DataConfig = require(DataFolder.DataConfig)
local ItemExists = require(DataFolder.ItemExists)
local MockDataStore = require(DataFolder.MockDataStore)
local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local KEY = DataConfig.GlobalKey
local FLUSH = DataConfig.Exists.FlushInterval

local function server(store: any, clock: Support.FakeClock?): (ItemExists.ItemExists, Support.FakeClock)
	local fake = clock or Support.fakeClock()
	local counter = Support.exists(store, fake)
	counter:SetStore(store)
	return counter, fake
end

-- Takes and commits `count` serials of `key` (a grant that succeeded). Returns the serials.
local function grant(counter: ItemExists.ItemExists, key: string, count: number): { number }
	if not counter:EnsureSerialsAsync({ [key] = count }) then
		error("EnsureSerialsAsync failed", 2)
	end
	local serials: { number } = {}
	for _ = 1, count do
		local serial = counter:TakeSerial(key) :: number
		table.insert(serials, serial)
		counter:Commit(key, 1)
	end
	return serials
end

return function(t: TestKit.Context)
	t.describe("record maths", function()
		t.it("normalises missing, valid and foreign records", function()
			local empty = ItemExists.normalize(nil, 5) :: ItemExists.Record
			t.expect(empty.Format).toBe(1)
			t.expect(empty.Items).toEqual({})
			local clean = ItemExists.normalize({ Format = 1, Items = { A = { Exists = 2, Serial = 5 }, B = { Exists = 3, Serial = 1 }, C = "x" }, UpdatedAt = 9 }, 5) :: ItemExists.Record
			t.expect(clean.Items).toEqual({ A = { Exists = 2, Serial = 5 }, B = { Exists = 3, Serial = 3 } })
			local newer, why = ItemExists.normalize({ Format = 2, Items = {} }, 5)
			t.expect(newer).toBeNil()
			t.expect(string.find(why :: string, "newer", 1, true) ~= nil).toBe(true)
			t.expect((ItemExists.normalize("garbage", 5))).toBeNil()
			t.expect((ItemExists.normalize({ Items = {} }, 5))).toBeNil()
		end)

		t.it("reserves ranges, adds deltas and returns only the unused tail nobody reserved after", function()
			local record = ItemExists.normalize(nil, 0) :: ItemExists.Record
			local change = ItemExists.apply(record, { A = 3, B = 1 }, {}, nil)
			t.expect(change.Reserved.A).toEqual({ From = 1, To = 3 })
			t.expect(change.Reserved.B).toEqual({ From = 1, To = 1 })
			ItemExists.apply(record, {}, { A = 1 }, nil)
			t.expect(record.Items.A).toEqual({ Exists = 1, Serial = 3 })
			-- serials 2 and 3 unused: both returned
			local back = ItemExists.apply(record, {}, {}, { A = { 2, 3 } })
			t.expect(back.Returned.A).toEqual({ 3, 2 })
			t.expect(record.Items.A).toEqual({ Exists = 1, Serial = 1 })
			-- someone reserved after us: our unused serial stays a gap
			ItemExists.apply(record, { B = 2 }, {}, nil) -- B: 2..3 (another server)
			local gap = ItemExists.apply(record, {}, {}, { B = { 1 } })
			t.expect(gap.Returned.B).toBeNil()
			t.expect(record.Items.B.Serial).toBe(3)
			-- negative deltas never go below zero; Serial never drops below Exists
			ItemExists.apply(record, {}, { A = -5, C = 4 }, nil)
			t.expect(record.Items.A.Exists).toBe(0)
			t.expect(record.Items.C).toEqual({ Exists = 4, Serial = 4 })
		end)
	end)

	t.describe("serials", function()
		t.it("hands out unique serials to two servers sharing the store", function()
			local store = MockDataStore.new("Shared")
			local alpha = server(store)
			local bravo = server(store)
			local seen: { [number]: boolean } = {}
			local total = 0
			for round = 1, 6 do
				local counter = if round % 2 == 0 then alpha else bravo
				for _, serial in grant(counter, "InkAK", round) do
					t.expect(seen[serial]).toBeNil()
					seen[serial] = true
					total += 1
				end
			end
			t.expect(total).toBe(21)
			t.expect(alpha:FlushAsync(true)).toBe(true)
			t.expect(bravo:FlushAsync(true)).toBe(true)
			local record = store:Peek(KEY)
			t.expect(record.Items.InkAK.Exists).toBe(21)
			t.expect(record.Items.InkAK.Serial >= 21).toBe(true)
		end)

		t.it("serves a pooled serial without a write, and returned serials come back first", function()
			local store = MockDataStore.new("Pool")
			local counter = server(store)
			t.expect(counter:EnsureSerialsAsync({ X = 3 })).toBe(true)
			local writes = store:GetStats().Writes
			t.expect(counter:EnsureSerialsAsync({ X = 2 })).toBe(true)
			t.expect(store:GetStats().Writes).toBe(writes)
			local one = counter:TakeSerial("X") :: number
			t.expect(one).toBe(1)
			counter:ReturnSerial("X", one)
			t.expect(counter:TakeSerial("X")).toBe(1)
			t.expect(counter:TakeSerial("Nope")).toBeNil()
		end)

		t.it("grows the block of a key reserved again soon (busy keys are pooled), resets after a quiet spell", function()
			local store = MockDataStore.new("Blocks")
			local counter, clock = server(store)
			grant(counter, "S", 1) -- block 1
			grant(counter, "S", 1) -- again soon: block 2
			t.expect(#counter:GetPool("S")).toBe(1)
			grant(counter, "S", 1) -- served from the pool
			grant(counter, "S", 1) -- block 4
			t.expect(#counter:GetPool("S")).toBe(3)
			for _ = 1, 3 do
				counter:TakeSerial("S")
			end
			clock.Time += DataConfig.Exists.BlockGrowWindow + 1
			grant(counter, "S", 1) -- quiet: block 1 again
			t.expect(#counter:GetPool("S")).toBe(0)
			grant(counter, "S", 1)
			grant(counter, "S", 1)
			for _ = 1, 10 do
				grant(counter, "S", 1)
			end
			t.expect(#counter:GetPool("S") < DataConfig.Exists.BlockMax).toBe(true)
		end)
	end)

	t.describe("batched deltas", function()
		t.it("writes committed copies at most once per FlushInterval", function()
			local store = MockDataStore.new("Batch")
			local counter, clock = server(store)
			counter:Commit("A", 1)
			counter:Commit("A", 2)
			counter:Step(true)
			t.expect(store:GetStats().Writes).toBe(0) -- the last write (SetStore) is not FlushInterval old
			t.expect(counter:GetCount("A")).toBe(3) -- known locally at once
			clock.Time += FLUSH
			counter:Step(true)
			t.expect(store:GetStats().Writes).toBe(1)
			t.expect(store:Peek(KEY).Items.A.Exists).toBe(3)
			counter:Commit("A", 1)
			clock.Time += FLUSH / 2
			counter:Step(true)
			t.expect(store:GetStats().Writes).toBe(1)
			clock.Time += FLUSH / 2
			counter:Step(true)
			t.expect(store:GetStats().Writes).toBe(2)
			t.expect(store:Peek(KEY).Items.A.Exists).toBe(4)
			counter:Step(true)
			t.expect(store:GetStats().Writes).toBe(2) -- nothing pending
		end)

		t.it("carries pending deltas on a reservation write", function()
			local store = MockDataStore.new("Carry")
			local counter = server(store)
			counter:Commit("A", 5)
			t.expect(counter:EnsureSerialsAsync({ B = 1 })).toBe(true)
			t.expect(store:GetStats().Writes).toBe(1)
			t.expect(store:Peek(KEY).Items.A.Exists).toBe(5)
			t.expect(counter:HasPending()).toBe(false)
		end)

		t.it("keeps pending deltas through failed writes and never loses or doubles them", function()
			local store = MockDataStore.new("Flaky")
			local counter, clock = server(store)
			counter:Commit("A", 2)
			store:FailNext(DataConfig.RetryAttempts)
			clock.Time += FLUSH
			counter:Step(true)
			t.expect(store:Peek(KEY)).toBeNil()
			t.expect(counter:HasPending()).toBe(true)
			t.expect(counter:GetCount("A")).toBe(2)
			t.expect(counter:GetStats().Failures).toBe(1)
			counter:Commit("A", 1)
			clock.Time += FLUSH
			counter:Step(true)
			t.expect(store:Peek(KEY).Items.A.Exists).toBe(3)
			t.expect(counter:HasPending()).toBe(false)
			t.expect(counter:GetCount("A")).toBe(3)
			-- a failed reservation keeps its wish and its deltas too
			counter:Commit("B", 1)
			store:FailNext(DataConfig.RetryAttempts)
			t.expect(counter:EnsureSerialsAsync({ C = 1 })).toBe(false)
			t.expect(counter:EnsureSerialsAsync({ C = 1 })).toBe(true)
			t.expect(store:Peek(KEY).Items.B.Exists).toBe(1)
		end)

		t.it("skips a flush when the request budget is short; reservations still go through", function()
			local store = MockDataStore.new("Budget")
			local counter, clock = server(store)
			store:SetBudget(DataConfig.Exists.BudgetReserve)
			counter:Commit("A", 1)
			clock.Time += FLUSH
			counter:Step(true)
			t.expect(store:Peek(KEY)).toBeNil()
			t.expect(counter:HasPending()).toBe(true)
			t.expect(counter:EnsureSerialsAsync({ B = 1 })).toBe(true) -- critical: waits, then tries
			t.expect(store:Peek(KEY).Items.A.Exists).toBe(1)
		end)

		t.it("never overwrites a record it cannot read", function()
			local store = MockDataStore.new("Foreign")
			store:Seed(KEY, { Format = 9, Items = { A = { Exists = 77, Serial = 77 } } })
			local counter, clock = server(store)
			counter:Commit("A", 1)
			clock.Time += FLUSH
			counter:Step(true)
			t.expect(store:Peek(KEY).Format).toBe(9)
			t.expect(store:Peek(KEY).Items.A.Exists).toBe(77)
			t.expect(counter:HasPending()).toBe(true)
			t.expect(counter:GetStats().Corrupt).toBe(1)
		end)
	end)

	t.describe("refresh and shutdown", function()
		t.it("learns other servers' copies by reading the key while active and nothing was written", function()
			local store = MockDataStore.new("Refresh")
			local alpha = server(store)
			local clock = Support.fakeClock()
			local changed = 0
			local bravo = Support.exists(store, clock, nil, function()
				changed += 1
			end)
			bravo:SetStore(store :: any)
			grant(alpha, "A", 2)
			t.expect(alpha:FlushAsync(true)).toBe(true)
			t.expect(bravo:GetCount("A")).toBe(0)
			bravo:Step(false)
			t.expect(bravo:GetCount("A")).toBe(0) -- inactive: no read
			clock.Time += DataConfig.Exists.RefreshInterval
			bravo:Step(true)
			t.expect(bravo:GetCount("A")).toBe(2)
			t.expect(changed).toBe(1)
		end)

		t.it("flushes pending copies and returns unused serials at shutdown, then reserves nothing more", function()
			local store = MockDataStore.new("Shutdown")
			local counter = server(store)
			t.expect(counter:EnsureSerialsAsync({ A = 4 })).toBe(true)
			counter:TakeSerial("A")
			counter:Commit("A", 1)
			t.expect(counter:ShutdownAsync()).toBe(true)
			local record = store:Peek(KEY)
			t.expect(record.Items.A).toEqual({ Exists = 1, Serial = 1 })
			t.expect(counter:IsClosed()).toBe(true)
			t.expect(counter:EnsureSerialsAsync({ A = 1 })).toBe(false)
			t.expect(#counter:GetPool("A")).toBe(0)
		end)

		t.it("does not write at shutdown when nothing is pending or pooled", function()
			local store = MockDataStore.new("Idle")
			local counter = server(store)
			t.expect(counter:ShutdownAsync()).toBe(true)
			t.expect(store:GetStats().Writes).toBe(0)
		end)

		t.it("reports a shutdown flush that fails (the copies stay uncounted)", function()
			local store = MockDataStore.new("Down")
			local counter = server(store)
			counter:Commit("A", 1)
			store:FailNext(DataConfig.RetryAttempts)
			t.expect(counter:ShutdownAsync()).toBe(false)
			t.expect(counter:HasPending()).toBe(true)
		end)
	end)
end
