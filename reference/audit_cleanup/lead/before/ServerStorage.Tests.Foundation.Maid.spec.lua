--!strict
-- Tests for Shared/Utilities/Maid (Chat 01).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoreTypes = require(ReplicatedStorage.Shared.Types.Core)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

-- True if `instance` was destroyed (its Parent is locked).
local function isDestroyed(instance: Instance): boolean
	local probe = Instance.new("Folder")
	local ok = pcall(function()
		instance.Parent = probe
	end)
	probe:Destroy()
	return not ok
end

return function(t: TestKit.Context)
	local reports: { string } = {}
	local signalReports: { string } = {}

	t.beforeEach(function()
		table.clear(reports)
		table.clear(signalReports)
		Maid.SetErrorReporter(function(message: string)
			table.insert(reports, message)
		end)
		Signal.SetErrorReporter(function(message: string)
			table.insert(signalReports, message)
		end)
	end)

	t.afterEach(function()
		Maid.SetErrorReporter(nil)
		Signal.SetErrorReporter(nil)
	end)

	t.describe("task kinds", function()
		t.it("satisfies the Types/Core Maid interface", function()
			local maid: CoreTypes.Maid = Maid.new()
			local called = false
			maid:Add(function()
				called = true
			end)
			maid:Destroy()
			t.expect(called).toBe(true)
		end)

		t.it("calls functions", function()
			local maid = Maid.new()
			local calls = 0
			maid:Add(function()
				calls += 1
			end)
			maid:Cleanup()
			t.expect(calls).toBe(1)
		end)

		t.it("disconnects RBXScriptConnections", function()
			local maid = Maid.new()
			local bindable = Instance.new("BindableEvent")
			local connection = maid:Add(bindable.Event:Connect(function() end))
			t.expect(connection.Connected).toBe(true)
			maid:Cleanup()
			t.expect(connection.Connected).toBe(false)
			bindable:Destroy()
		end)

		t.it("disconnects Signal connections", function()
			local maid = Maid.new()
			local signal = Signal.new()
			local calls = 0
			local connection = maid:Add(signal:Connect(function()
				calls += 1
			end))
			maid:Cleanup()
			signal:Fire()
			t.expect(connection.Connected).toBe(false)
			t.expect(calls).toBe(0)
		end)

		t.it("destroys Instances", function()
			local maid = Maid.new()
			local container = Instance.new("Folder")
			local child = maid:Add(Instance.new("Folder"))
			child.Parent = container
			maid:Cleanup()
			t.expect(child.Parent).toBeNil()
			t.expect(isDestroyed(child)).toBe(true)
			container:Destroy()
		end)

		t.it("cancels scheduled and waiting threads", function()
			local maid = Maid.new()
			local ran = false
			local delayed = maid:Add(task.delay(60, function()
				ran = true
			end))
			local signal = Signal.new()
			local waiting = maid:Add(task.spawn(function()
				signal:Wait()
				ran = true
			end))
			t.expect(coroutine.status(waiting)).toBe("suspended")
			maid:Cleanup()
			t.expect(coroutine.status(delayed)).toBe("dead")
			t.expect(coroutine.status(waiting)).toBe("dead")
			signal:Fire() -- the cancelled waiter must be skipped quietly
			t.expect(ran).toBe(false)
			t.expect(#reports).toBe(0)
			t.expect(#signalReports).toBe(0)
		end)

		t.it("ignores threads that already finished", function()
			local maid = Maid.new()
			local finished = maid:Add(task.spawn(function() end))
			t.expect(coroutine.status(finished)).toBe("dead")
			maid:Cleanup()
			t.expect(#reports).toBe(0)
		end)

		t.it("lets a running thread clean its own maid and cancels it at its next yield", function()
			local maid = Maid.new()
			local reachedEnd = false
			local thread = coroutine.create(function()
				maid:Cleanup()
				reachedEnd = true
			end)
			maid:Add(thread)
			local ok = coroutine.resume(thread)
			t.expect(ok).toBe(true)
			t.expect(reachedEnd).toBe(true)
			t.expect(#reports).toBe(0)
		end)

		t.it("calls Destroy on tables with itself as self", function()
			local maid = Maid.new()
			local object = { destroyedWith = nil :: any }
			function object.Destroy(self: any)
				self.destroyedWith = self
			end
			maid:Add(object)
			maid:Cleanup()
			t.expect(object.destroyedWith).toBe(object)
		end)

		t.it("calls Disconnect on tables without Destroy", function()
			local maid = Maid.new()
			local object = { Connected = true }
			function object.Disconnect(self: any)
				self.Connected = false
			end
			maid:Add(object)
			maid:Cleanup()
			t.expect(object.Connected).toBe(false)
		end)

		t.it("destroys Signals and nested Maids", function()
			local maid = Maid.new()
			local inner = maid:Add(Maid.new())
			local innerCalls = 0
			inner:Add(function()
				innerCalls += 1
			end)
			local signal = maid:Add(Signal.new())
			local connection = signal:Connect(function() end)
			maid:Cleanup()
			t.expect(innerCalls).toBe(1)
			t.expect(connection.Connected).toBe(false)
		end)

		t.it("returns the task it was given", function()
			local maid = Maid.new()
			local fn = function() end
			local folder = Instance.new("Folder")
			t.expect(maid:Add(fn)).toBe(fn)
			t.expect(maid:Add(folder)).toBe(folder)
			maid:Cleanup()
		end)

		t.it("rejects values that are not tasks", function()
			local maid = Maid.new()
			for _, value in { 5, "text", true, {}, { Destroy = 5 } } :: { any } do
				t.expect(function()
					maid:Add(value)
				end).toThrow("unsupported task")
			end
			t.expect(function()
				maid:Add(nil :: any)
			end).toThrow("unsupported task")
			t.expect(Maid.IsTask(function() end)).toBe(true)
			t.expect(Maid.IsTask({})).toBe(false)
		end)

		t.it("treats tables whose member access errors as non-tasks", function()
			local strict = setmetatable({}, {
				__index = function(_, key)
					error("no member " .. tostring(key))
				end,
			})
			t.expect(Maid.IsTask(strict)).toBe(false)
		end)
	end)

	t.describe("ordering and repetition", function()
		t.it("cleans in reverse order of addition", function()
			local maid = Maid.new()
			local log: { number } = {}
			for index = 1, 5 do
				maid:Add(function()
					table.insert(log, index)
				end)
			end
			maid:Cleanup()
			t.expect(log).toEqual({ 5, 4, 3, 2, 1 })
		end)

		t.it("can be cleaned repeatedly and reused", function()
			local maid = Maid.new()
			local calls = 0
			maid:Add(function()
				calls += 1
			end)
			maid:Cleanup()
			maid:Cleanup()
			t.expect(calls).toBe(1)
			maid:Add(function()
				calls += 10
			end)
			maid:Cleanup()
			t.expect(calls).toBe(11)
		end)

		t.it("cleans tasks added while cleaning in the same Cleanup", function()
			local maid = Maid.new()
			local log: { string } = {}
			maid:Add(function()
				table.insert(log, "first")
			end)
			maid:Add(function()
				table.insert(log, "adder")
				maid:Add(function()
					table.insert(log, "added")
				end)
			end)
			maid:Cleanup()
			t.expect(log).toEqual({ "adder", "added", "first" })
		end)

		t.it("survives re-entrant Cleanup calls", function()
			local maid = Maid.new()
			local log: { number } = {}
			maid:Add(function()
				table.insert(log, 1)
			end)
			maid:Add(function()
				table.insert(log, 2)
				maid:Cleanup()
			end)
			maid:Add(function()
				table.insert(log, 3)
			end)
			maid:Cleanup()
			t.expect(log).toEqual({ 3, 2, 1 })
		end)
	end)

	t.describe("errors and Destroy", function()
		t.it("reports a failing task and still cleans the rest", function()
			local maid = Maid.new()
			local log: { string } = {}
			maid:Add(function()
				table.insert(log, "a")
			end)
			maid:Add(function()
				error("kaboom")
			end)
			maid:Add(function()
				table.insert(log, "c")
			end)
			maid:Cleanup()
			t.expect(log).toEqual({ "c", "a" })
			t.expect(#reports).toBe(1)
			t.expect(reports[1]).toContain("Maid cleanup error")
			t.expect(reports[1]).toContain("kaboom")
		end)

		t.it("reports a failing Destroy method", function()
			local maid = Maid.new()
			maid:Add({
				Destroy = function()
					error("destroy failed")
				end,
			})
			maid:Cleanup()
			t.expect(#reports).toBe(1)
			t.expect(reports[1]).toContain("destroy failed")
		end)

		t.it("Destroy cleans up and cleans later tasks immediately", function()
			local maid = Maid.new()
			local log: { string } = {}
			maid:Add(function()
				table.insert(log, "owned")
			end)
			maid:Destroy()
			t.expect(log).toEqual({ "owned" })
			maid:Add(function()
				table.insert(log, "late")
			end)
			t.expect(log).toEqual({ "owned", "late" })
			local folder = maid:Add(Instance.new("Folder"))
			t.expect(isDestroyed(folder)).toBe(true)
		end)

		t.it("SetErrorReporter rejects non-functions", function()
			t.expect(function()
				Maid.SetErrorReporter("nope" :: any)
			end).toThrow("reporter must be a function")
		end)
	end)
end
