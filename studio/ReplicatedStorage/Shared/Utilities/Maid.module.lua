--!strict
--[[
	Maid — owns cleanup work. Implements the Types/Core Maid contract.

	Owner: Chat 01. Contract: Documentation/CONTRACTS.md §2 (Maid).

		local maid = Maid.new()
		maid:Add(workspace.ChildAdded:Connect(onChild))    -- RBXScriptConnection: disconnected
		maid:Add(Signal.new())                              -- table with Destroy: Destroy() called
		local part = maid:Add(Instance.new("Part"))         -- Instance: destroyed
		maid:Add(task.delay(5, explode))                    -- thread: cancelled
		maid:Add(function() print("cleaned") end)           -- function: called
		maid:Cleanup()

	Semantics (covered by Tests/Foundation/Maid.spec):
	* Tasks are cleaned in reverse order of addition. A task added while cleaning is cleaned by the
	  same Cleanup. Cleanup may be called any number of times; the maid stays usable.
	* A table task is Destroy()ed if it has a Destroy method, otherwise Disconnect()ed.
	* A failing task is reported with its traceback (see Maid.SetErrorReporter) and the remaining
	  tasks are still cleaned: cleanup never stops half-way.
	* A thread is cancelled with task.cancel. A thread that is currently running (for example it is
	  the one calling Cleanup) is cancelled as soon as it next yields.
	* Destroy() cleans up and retires the maid: any task added afterwards is cleaned immediately, so
	  late asynchronous work cannot leak into a dead owner.
	* Add rejects anything that is not a valid task (nil, numbers, strings, plain tables).
	* Named slots (2026-11-12, audit clean-up; like Janitor's keys): Set(key, task) owns one task per key and
	  cleans the task the slot held before (not when it is the same task); Set(key, nil) and Remove(key) empty
	  the slot. Cleanup and Destroy clean the slots after the unnamed tasks. After Destroy, Set cleans at once.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoreTypes = require(ReplicatedStorage.Shared.Types.Core)

export type Maid = CoreTypes.Maid
export type MaidTask = CoreTypes.MaidTask
export type ErrorReporter = (message: string) -> ()

type MaidState = {
	_tasks: { any },
	_named: { [string]: any },
	_destroyed: boolean,
}

type TaskKind = "function" | "RBXScriptConnection" | "Instance" | "thread" | "Destroy" | "Disconnect"

local Maid = {}

local function defaultReporter(message: string)
	task.spawn(error, message, 0)
end

local reportError: ErrorReporter = defaultReporter

local function onCleanupError(err: any): string
	return debug.traceback(tostring(err), 2)
end

local function tableKind(item: any): TaskKind?
	if type(item.Destroy) == "function" then
		return "Destroy"
	elseif type(item.Disconnect) == "function" then
		return "Disconnect"
	end
	return nil
end

local function kindOf(item: any): TaskKind?
	local kind = typeof(item)
	if kind == "function" then
		return "function"
	elseif kind == "RBXScriptConnection" then
		return "RBXScriptConnection"
	elseif kind == "Instance" then
		return "Instance"
	elseif kind == "thread" then
		return "thread"
	elseif kind == "table" then
		-- Strict classes may error on unknown members; treat that as "not a task".
		local ok, tableTaskKind = pcall(tableKind, item)
		return if ok then tableTaskKind :: any else nil
	end
	return nil
end

local function cancelThread(thread: thread)
	local status = coroutine.status(thread)
	if status == "suspended" then
		task.cancel(thread)
	elseif status ~= "dead" then
		-- "running"/"normal": the thread is on the current call stack and cannot be cancelled from
		-- inside it. Cancel it at its next yield (nothing happens if it finishes first).
		task.defer(function()
			if coroutine.status(thread) == "suspended" then
				task.cancel(thread)
			end
		end)
	end
end

local function cleanTask(item: any)
	local kind = kindOf(item)
	local ok, err = true, nil
	if kind == "function" then
		ok, err = xpcall(item, onCleanupError)
	elseif kind == "RBXScriptConnection" then
		item:Disconnect()
	elseif kind == "Instance" then
		ok, err = xpcall(item.Destroy, onCleanupError, item)
	elseif kind == "thread" then
		ok, err = xpcall(cancelThread, onCleanupError, item)
	elseif kind == "Destroy" then
		ok, err = xpcall(item.Destroy, onCleanupError, item)
	elseif kind == "Disconnect" then
		ok, err = xpcall(item.Disconnect, onCleanupError, item)
	end
	if not ok then
		reportError("Maid cleanup error: " .. tostring(err))
	end
end

local MaidMethods = {}
MaidMethods.__index = MaidMethods

--[[
	Takes ownership of `item` and returns it unchanged (so `local c = maid:Add(signal:Connect(fn))`).
	After Destroy() the item is cleaned immediately instead.
]]
function MaidMethods.Add<T>(self: MaidState, item: T): T
	if kindOf(item) == nil then
		error(
			string.format(
				"Maid:Add: unsupported task (got %s); expected a function, RBXScriptConnection, Connection, "
					.. "Instance, thread or a table with Destroy/Disconnect",
				typeof(item)
			),
			2
		)
	end
	if self._destroyed then
		cleanTask(item)
	else
		table.insert(self._tasks, item)
	end
	return item
end

local function checkKey(key: any, method: string)
	if type(key) ~= "string" then
		error(string.format("Maid:%s: key must be a string (got %s)", method, typeof(key)), 3)
	end
end

--[[
	Named slot (like Janitor's keys): owns `item` under `key` and returns it. Whatever the slot held before is
	cleaned first, unless it is the same item. `item = nil` only empties the slot. After Destroy() the item is
	cleaned immediately instead.
]]
function MaidMethods.Set<T>(self: MaidState, key: string, item: T?): T?
	checkKey(key, "Set")
	if item ~= nil and kindOf(item) == nil then
		error(
			string.format(
				"Maid:Set: unsupported task (got %s); expected a function, RBXScriptConnection, Connection, "
					.. "Instance, thread or a table with Destroy/Disconnect",
				typeof(item)
			),
			2
		)
	end
	local named = self._named
	local old = named[key]
	if old ~= nil and old == item then
		return item
	end
	if old ~= nil then
		named[key] = nil
		cleanTask(old)
		-- A cleanup that filled the slot again loses to this Set.
		local refilled = named[key]
		if refilled ~= nil and refilled ~= item then
			named[key] = nil
			cleanTask(refilled)
		end
	end
	if item ~= nil then
		if self._destroyed then
			cleanTask(item)
		else
			named[key] = item
		end
	end
	return item
end

--[[
	Cleans and forgets the task in slot `key`; an empty slot is fine.
]]
function MaidMethods.Remove(self: MaidState, key: string)
	checkKey(key, "Remove")
	MaidMethods.Set(self, key, nil)
end

--[[
	The task in slot `key`, or nil.
]]
function MaidMethods.Get(self: MaidState, key: string): any
	return self._named[key]
end

--[[
	Cleans every task, newest first, then the named slots. Safe to call repeatedly and re-entrantly.
]]
function MaidMethods.Cleanup(self: MaidState)
	local tasks = self._tasks
	local named = self._named
	repeat
		local count = #tasks
		while count > 0 do
			local item = tasks[count]
			tasks[count] = nil
			cleanTask(item)
			count = #tasks
		end
		local key, item = next(named)
		while key ~= nil do
			named[key] = nil
			cleanTask(item)
			key, item = next(named)
		end
	until #tasks == 0 and next(named) == nil
end

--[[
	Cleans every task and retires the maid (tasks added later are cleaned on the spot).
]]
function MaidMethods.Destroy(self: MaidState)
	self._destroyed = true
	MaidMethods.Cleanup(self)
end

function Maid.new(): Maid
	local state: MaidState = { _tasks = {}, _named = {}, _destroyed = false }
	return setmetatable(state :: any, MaidMethods) :: any
end

--[[
	True if `value` is something Maid:Add accepts.
]]
function Maid.IsTask(value: any): boolean
	return kindOf(value) ~= nil
end

--[[
	Replaces how failing cleanup tasks are reported (nil restores the default, which raises the
	traceback as an error in a new thread). Tests use this to capture reports.
]]
function Maid.SetErrorReporter(reporter: ErrorReporter?)
	if reporter ~= nil and type(reporter) ~= "function" then
		error("Maid.SetErrorReporter: reporter must be a function or nil", 2)
	end
	reportError = reporter or defaultReporter
end

return Maid
