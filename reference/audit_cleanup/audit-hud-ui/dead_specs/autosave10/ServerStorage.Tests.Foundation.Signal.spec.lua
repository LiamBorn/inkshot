--!strict
-- Tests for Shared/Utilities/Signal (Chat 01).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoreTypes = require(ReplicatedStorage.Shared.Types.Core)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Connection = CoreTypes.Connection

return function(t: TestKit.Context)
	local reports: { string } = {}

	t.beforeEach(function()
		table.clear(reports)
		Signal.SetErrorReporter(function(message: string)
			table.insert(reports, message)
		end)
	end)

	t.afterEach(function()
		Signal.SetErrorReporter(nil)
	end)

	t.describe("Connect and Fire", function()
		t.it("satisfies the Types/Core Signal and Connection interfaces", function()
			-- Compile-time check (luau-lsp strict) plus a runtime smoke test.
			local signal: CoreTypes.Signal<number, string> = Signal.new()
			local received: { any } = {}
			local connection: Connection = signal:Connect(function(n: number, s: string)
				table.insert(received, n)
				table.insert(received, s)
			end)
			signal:Fire(7, "x")
			t.expect(received).toEqual({ 7 :: any, "x" })
			t.expect(connection.Connected).toBe(true)
			connection:Disconnect()
			t.expect(connection.Connected).toBe(false)
		end)

		t.it("calls handlers in connection order with the fired arguments", function()
			local signal = Signal.new() :: Signal.Signal<number, string>
			local log: { string } = {}
			for _, label in { "a", "b", "c", "d" } do
				signal:Connect(function(n: number, s: string)
					table.insert(log, label .. n .. s)
				end)
			end
			signal:Fire(1, "x")
			t.expect(log).toEqual({ "a1x", "b1x", "c1x", "d1x" })
		end)

		t.it("passes nil holes and the exact argument count", function()
			local signal = Signal.new()
			local packed: any = nil
			signal:Connect(function(...: any)
				packed = table.pack(...)
			end)
			signal:Fire(1, nil, 3, nil)
			t.expect(packed.n).toBe(4)
			t.expect(packed[1]).toBe(1)
			t.expect(packed[2]).toBeNil()
			t.expect(packed[3]).toBe(3)
		end)

		t.it("fires with no handlers without error", function()
			local signal = Signal.new()
			signal:Fire("nobody listens")
			t.expect(#reports).toBe(0)
		end)

		t.it("runs handlers outside the firing thread", function()
			local signal = Signal.new()
			local handlerThread: thread? = nil
			signal:Connect(function()
				handlerThread = coroutine.running()
			end)
			signal:Fire()
			t.expect(handlerThread).never.toBeNil()
			t.expect(handlerThread).never.toBe(coroutine.running())
		end)

		t.it("does not let a yielding handler block Fire or the handlers after it", function()
			local signal = Signal.new()
			local gate = Signal.new()
			local log: { string } = {}
			signal:Connect(function()
				table.insert(log, "first:start")
				gate:Wait()
				table.insert(log, "first:end")
			end)
			signal:Connect(function()
				table.insert(log, "second")
			end)
			signal:Fire()
			t.expect(log).toEqual({ "first:start", "second" })
			gate:Fire()
			t.expect(log).toEqual({ "first:start", "second", "first:end" })
		end)

		t.it("runs many handlers that all yield, each in its own suspended thread", function()
			local signal = Signal.new()
			local gate = Signal.new()
			local finished = 0
			local threads: { [thread]: boolean } = {}
			for _ = 1, 5 do
				signal:Connect(function()
					threads[coroutine.running()] = true
					gate:Wait()
					finished += 1
				end)
			end
			signal:Fire()
			local distinct = 0
			for _ in threads do
				distinct += 1
			end
			t.expect(distinct).toBe(5)
			t.expect(finished).toBe(0)
			gate:Fire()
			t.expect(finished).toBe(5)
		end)

		t.it("supports re-entrant Fire from a handler", function()
			local signal = Signal.new() :: Signal.Signal<number>
			local levels: { number } = {}
			signal:Connect(function(level: number)
				table.insert(levels, level)
				if level < 3 then
					signal:Fire(level + 1)
				end
			end)
			signal:Fire(1)
			t.expect(levels).toEqual({ 1, 2, 3 })
		end)

		t.it("rejects non-function handlers", function()
			local signal = Signal.new()
			t.expect(function()
				signal:Connect(5 :: any)
			end).toThrow("handler must be a function")
			t.expect(function()
				signal:Once("nope" :: any)
			end).toThrow("handler must be a function")
		end)
	end)

	t.describe("handler errors", function()
		t.it("reports an erroring handler and still runs the others", function()
			local signal = Signal.new()
			local log: { string } = {}
			signal:Connect(function()
				table.insert(log, "a")
			end)
			signal:Connect(function()
				error("boom")
			end)
			signal:Connect(function()
				table.insert(log, "c")
			end)
			signal:Fire()
			t.expect(log).toEqual({ "a", "c" })
			t.expect(#reports).toBe(1)
			t.expect(reports[1]).toContain("Signal handler error")
			t.expect(reports[1]).toContain("boom")
		end)

		t.it("includes a traceback in the report", function()
			local signal = Signal.new()
			signal:Connect(function()
				error("with trace")
			end)
			signal:Fire()
			t.expect(#reports).toBe(1)
			t.expect(reports[1]).toContain("Signal.spec")
		end)

		t.it("keeps working across repeated errors", function()
			local signal = Signal.new()
			local calls = 0
			signal:Connect(function()
				error("again")
			end)
			signal:Connect(function()
				calls += 1
			end)
			for _ = 1, 3 do
				signal:Fire()
			end
			t.expect(calls).toBe(3)
			t.expect(#reports).toBe(3)
		end)

		t.it("reports errors raised after a handler yielded", function()
			local signal = Signal.new()
			local gate = Signal.new()
			signal:Connect(function()
				gate:Wait()
				error("late failure")
			end)
			signal:Fire()
			t.expect(#reports).toBe(0)
			gate:Fire()
			t.expect(#reports).toBe(1)
			t.expect(reports[1]).toContain("late failure")
		end)

		t.it("reports non-string errors", function()
			local signal = Signal.new()
			signal:Connect(function()
				error({ code = 1 })
			end)
			signal:Fire()
			t.expect(#reports).toBe(1)
			t.expect(reports[1]).toContain("table")
		end)
	end)

	t.describe("disconnecting", function()
		t.it("stops future calls and is idempotent", function()
			local signal = Signal.new()
			local calls = 0
			local connection = signal:Connect(function()
				calls += 1
			end)
			signal:Fire()
			connection:Disconnect()
			connection:Disconnect()
			signal:Fire()
			t.expect(calls).toBe(1)
			t.expect(connection.Connected).toBe(false)
		end)

		t.it("skips a later handler that is disconnected during Fire", function()
			local signal = Signal.new()
			local log: { string } = {}
			local second: Connection? = nil
			signal:Connect(function()
				table.insert(log, "a");
				(second :: Connection):Disconnect()
			end)
			second = signal:Connect(function()
				table.insert(log, "b")
			end)
			signal:Connect(function()
				table.insert(log, "c")
			end)
			signal:Fire()
			t.expect(log).toEqual({ "a", "c" })
		end)

		t.it("lets a handler disconnect itself during Fire", function()
			local signal = Signal.new()
			local log: { string } = {}
			local own: Connection? = nil
			own = signal:Connect(function()
				table.insert(log, "a");
				(own :: Connection):Disconnect()
			end)
			signal:Connect(function()
				table.insert(log, "b")
			end)
			signal:Fire()
			signal:Fire()
			t.expect(log).toEqual({ "a", "b", "b" })
		end)

		t.it("lets a handler disconnect an earlier handler during Fire", function()
			local signal = Signal.new()
			local log: { string } = {}
			local first = signal:Connect(function()
				table.insert(log, "a")
			end)
			signal:Connect(function()
				table.insert(log, "b")
				first:Disconnect()
			end)
			signal:Connect(function()
				table.insert(log, "c")
			end)
			signal:Fire()
			signal:Fire()
			t.expect(log).toEqual({ "a", "b", "c", "b", "c" })
		end)

		t.it("stops the remaining handlers when DisconnectAll runs during Fire", function()
			local signal = Signal.new()
			local log: { string } = {}
			signal:Connect(function()
				table.insert(log, "a")
				signal:DisconnectAll()
			end)
			signal:Connect(function()
				table.insert(log, "b")
			end)
			signal:Fire()
			signal:Fire()
			t.expect(log).toEqual({ "a" })
		end)

		t.it("does not call handlers connected during a Fire until the next Fire", function()
			local signal = Signal.new()
			local log: { string } = {}
			local added = false
			signal:Connect(function()
				table.insert(log, "a")
				if not added then
					added = true
					signal:Connect(function()
						table.insert(log, "late")
					end)
				end
			end)
			signal:Connect(function()
				table.insert(log, "b")
			end)
			signal:Fire()
			t.expect(log).toEqual({ "a", "b" })
			signal:Fire()
			t.expect(log).toEqual({ "a", "b", "a", "b", "late" })
		end)

		t.it("handles disconnecting the tail and connecting a new handler in the same Fire", function()
			local signal = Signal.new()
			local log: { string } = {}
			local tail: Connection? = nil
			signal:Connect(function()
				table.insert(log, "a");
				(tail :: Connection):Disconnect()
				signal:Connect(function()
					table.insert(log, "new")
				end)
			end)
			signal:Connect(function()
				table.insert(log, "b")
			end)
			tail = signal:Connect(function()
				table.insert(log, "tail")
			end)
			signal:Fire()
			t.expect(log).toEqual({ "a", "b" })
			table.clear(log)
			-- The first handler connects another "new" each time; the earlier one is now live.
			signal:Fire()
			t.expect(log).toEqual({ "a", "b", "new" })
		end)

		t.it("keeps the list consistent under random connects and disconnects", function()
			local rng = Random.new(20260929)
			local signal = Signal.new()
			local connections: { Connection } = {}
			local alive: { boolean } = {}
			local calls: { number } = {}
			local function add()
				local id = #connections + 1
				connections[id] = signal:Connect(function()
					table.insert(calls, id)
				end)
				alive[id] = true
			end
			for _ = 1, 40 do
				add()
			end
			for _ = 1, 40 do
				for _ = 1, rng:NextInteger(0, 6) do
					local id = rng:NextInteger(1, #connections)
					if alive[id] then
						connections[id]:Disconnect()
						alive[id] = false
					end
				end
				for _ = 1, rng:NextInteger(0, 4) do
					add()
				end
				local expected: { number } = {}
				for id = 1, #connections do
					if alive[id] then
						table.insert(expected, id)
					end
				end
				table.clear(calls)
				signal:Fire()
				t.expect(calls).toEqual(expected)
			end
		end)

		t.it("honours every Fire invariant when handlers mutate the list while firing", function()
			local rng = Random.new(7)
			local signal = Signal.new()
			local connections: { Connection } = {}
			local alive: { boolean } = {}
			local calledThisFire: { [number]: boolean } = {}
			local order: { number } = {}
			-- victim id -> whether it had already run when it was disconnected during this Fire
			local disconnectedDuringFire: { [number]: boolean } = {}
			local add: () -> ()
			add = function()
				local id = #connections + 1
				connections[id] = signal:Connect(function()
					calledThisFire[id] = true
					table.insert(order, id)
					if rng:NextNumber() < 0.35 then
						local victim = rng:NextInteger(1, #connections)
						if alive[victim] then
							alive[victim] = false
							disconnectedDuringFire[victim] = calledThisFire[victim] == true
							connections[victim]:Disconnect()
						end
					end
					if rng:NextNumber() < 0.25 then
						add()
					end
				end)
				alive[id] = true
			end
			for _ = 1, 30 do
				add()
			end
			for _ = 1, 25 do
				local snapshot: { number } = {}
				for id = 1, #connections do
					if alive[id] then
						table.insert(snapshot, id)
					end
				end
				local inSnapshot: { [number]: boolean } = {}
				for _, id in snapshot do
					inSnapshot[id] = true
				end
				table.clear(calledThisFire)
				table.clear(order)
				table.clear(disconnectedDuringFire)
				signal:Fire()
				for index = 2, #order do
					t.expect(order[index]).toBeGreaterThan(order[index - 1])
				end
				for _, id in order do
					t.expect(inSnapshot[id]).toBe(true)
				end
				for _, id in snapshot do
					local removedEarly = disconnectedDuringFire[id] == false
					t.expect(calledThisFire[id] == true).toBe(not removedEarly)
				end
			end
		end)
	end)

	t.describe("Once", function()
		t.it("runs its handler for the next Fire only", function()
			local signal = Signal.new() :: Signal.Signal<string>
			local received: { string } = {}
			local connection = signal:Once(function(value: string)
				table.insert(received, value)
			end)
			signal:Fire("first")
			signal:Fire("second")
			t.expect(received).toEqual({ "first" })
			t.expect(connection.Connected).toBe(false)
		end)

		t.it("can be cancelled before it fires", function()
			local signal = Signal.new()
			local calls = 0
			local connection = signal:Once(function()
				calls += 1
			end)
			connection:Disconnect()
			signal:Fire()
			t.expect(calls).toBe(0)
		end)

		t.it("is not re-run by a re-entrant Fire from its own handler", function()
			local signal = Signal.new()
			local calls = 0
			signal:Once(function()
				calls += 1
				signal:Fire()
			end)
			signal:Fire()
			t.expect(calls).toBe(1)
		end)
	end)

	t.describe("Wait", function()
		t.it("returns the arguments of the next Fire", function()
			local signal = Signal.new()
			local result: any = nil
			task.spawn(function()
				result = table.pack(signal:Wait())
			end)
			t.expect(result).toBeNil()
			signal:Fire("a", nil, 3)
			t.expect(result).never.toBeNil()
			t.expect(result.n).toBe(3)
			t.expect(result[1]).toBe("a")
			t.expect(result[2]).toBeNil()
			t.expect(result[3]).toBe(3)
		end)

		t.it("consumes exactly one Fire", function()
			local signal = Signal.new() :: Signal.Signal<number>
			local results: { number } = {}
			task.spawn(function()
				table.insert(results, signal:Wait())
			end)
			signal:Fire(1)
			signal:Fire(2)
			t.expect(results).toEqual({ 1 })
		end)

		t.it("skips a waiter that was cancelled without reporting an error", function()
			local signal = Signal.new()
			local resumed = false
			local thread = task.spawn(function()
				signal:Wait()
				resumed = true
			end)
			task.cancel(thread)
			signal:Fire()
			t.expect(resumed).toBe(false)
			t.expect(#reports).toBe(0)
		end)

		t.it("errors on a destroyed signal instead of hanging forever", function()
			local signal = Signal.new()
			signal:Destroy()
			t.expect(function()
				signal:Wait()
			end).toThrow("destroyed")
		end)
	end)

	t.describe("DisconnectAll and Destroy", function()
		t.it("DisconnectAll disconnects every handler and keeps the signal usable", function()
			local signal = Signal.new()
			local calls = 0
			local a = signal:Connect(function()
				calls += 1
			end)
			local b = signal:Connect(function()
				calls += 1
			end)
			signal:DisconnectAll()
			signal:Fire()
			t.expect(calls).toBe(0)
			t.expect(a.Connected).toBe(false)
			t.expect(b.Connected).toBe(false)
			signal:Connect(function()
				calls += 10
			end)
			signal:Fire()
			t.expect(calls).toBe(10)
		end)

		t.it("Destroy disconnects everything and makes later connections inert", function()
			local signal = Signal.new()
			local calls = 0
			local before = signal:Connect(function()
				calls += 1
			end)
			signal:Destroy()
			local after = signal:Connect(function()
				calls += 1
			end)
			local once = signal:Once(function()
				calls += 1
			end)
			signal:Fire()
			t.expect(calls).toBe(0)
			t.expect(before.Connected).toBe(false)
			t.expect(after.Connected).toBe(false)
			t.expect(once.Connected).toBe(false)
			after:Disconnect()
		end)

		t.it("Destroy during Fire stops the remaining handlers", function()
			local signal = Signal.new()
			local log: { string } = {}
			signal:Connect(function()
				table.insert(log, "a")
				signal:Destroy()
			end)
			signal:Connect(function()
				table.insert(log, "b")
			end)
			signal:Fire()
			t.expect(log).toEqual({ "a" })
		end)

		t.it("SetErrorReporter rejects non-functions", function()
			t.expect(function()
				Signal.SetErrorReporter(5 :: any)
			end).toThrow("reporter must be a function")
		end)
	end)
end
