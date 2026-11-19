--!strict
--[[
	Signal — the project's event primitive. Implements the Types/Core Signal<T...> / Connection contract.

	Owner: Chat 01. Contract: Documentation/CONTRACTS.md §2 (Signal).

		local Changed = Signal.new() :: Signal.Signal<string, number>
		local connection = Changed:Connect(function(key, value) ... end)
		Changed:Fire("Volume", 0.5)
		connection:Disconnect()

	Semantics (each one is covered by Tests/Foundation/Signal.spec):
	* Handlers run in connection order, each in its own thread: a handler that yields never blocks
	  Fire or the handlers after it. Fire itself never yields.
	* A handler that errors is reported with its traceback (see Signal.SetErrorReporter) and the
	  remaining handlers still run.
	* Disconnecting any connection during Fire is safe: a handler disconnected before its turn is
	  skipped. Handlers connected during a Fire are not called by that Fire.
	* Once disconnects before calling its handler, so it runs at most once even under re-entrant Fire.
	* Wait yields the calling thread until the next Fire and returns its arguments.
	* Destroy disconnects everything; afterwards Connect/Once return an already-disconnected
	  connection, Fire does nothing and Wait errors (it could never resume). (audit 2026-11-13, shared#35) A Wait
	  still pending when its signal is destroyed returns with no values instead of waiting forever.

	Implementation: a doubly linked list in connection order (O(1) connect/disconnect, no allocation
	per Fire, ids stop a Fire at the handlers that existed when it started) and one recycled runner
	thread shared by all signals — a new thread is only created while a previous handler is still
	suspended (the GoodSignal technique) or the runner is dead (audit 2026-11-13, shared#35: cancelled by code
	that held its thread).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoreTypes = require(ReplicatedStorage.Shared.Types.Core)

export type Connection = CoreTypes.Connection
export type Signal<T...> = CoreTypes.Signal<T...>
export type ErrorReporter = (message: string) -> ()

type Handler = (...any) -> ()

type SignalState = {
	_head: ConnectionState?,
	_tail: ConnectionState?,
	_lastId: number,
	_firing: number,
	_destroyed: boolean,
}

type ConnectionState = {
	Connected: boolean,
	_signal: SignalState?,
	_handler: Handler,
	_id: number,
	_prev: ConnectionState?,
	_next: ConnectionState?,
	_waiter: thread?, -- (audit 2026-11-13, shared#35) the thread a Wait suspended, resumed by Destroy
}

local Signal = {}

-- Re-raises the report in a fresh thread so it shows up as a real (red) error in the output and in
-- ScriptContext.Error, without interrupting the Fire that caught it.
local function defaultReporter(message: string)
	task.spawn(error, message, 0)
end

local reportError: ErrorReporter = defaultReporter

-- The suspended runner thread that will execute the next handler, if one is free.
local freeRunner: thread? = nil

local function onHandlerError(err: any): string
	return debug.traceback(tostring(err), 2)
end

local function runHandler(handler: Handler, ...: any)
	local acquired = freeRunner
	freeRunner = nil
	local ok, message = xpcall(handler :: (...any) -> ...any, onHandlerError, ...)
	if not ok then
		reportError("Signal handler error: " .. tostring(message))
	end
	-- The handler finished without leaving this thread suspended: it can run the next handler.
	freeRunner = acquired
end

local function runnerLoop()
	while true do
		runHandler(coroutine.yield())
	end
end

local ConnectionMethods = {}
ConnectionMethods.__index = ConnectionMethods

function ConnectionMethods.Disconnect(self: ConnectionState)
	if not self.Connected then
		return
	end
	self.Connected = false
	local signal = self._signal
	self._signal = nil
	if signal == nil then
		return
	end
	local prev, nextNode = self._prev, self._next
	if prev then
		prev._next = nextNode
	else
		signal._head = nextNode
	end
	if nextNode then
		nextNode._prev = prev
	else
		signal._tail = prev
	end
	-- A Fire standing on this node still needs `_next` to continue its walk; outside a Fire the links
	-- are dropped so a stale connection object does not keep later handlers alive.
	if signal._firing == 0 then
		self._prev = nil
		self._next = nil
	end
end

local SignalMethods = {}
SignalMethods.__index = SignalMethods

local function connect(self: SignalState, handler: Handler): ConnectionState
	local id = self._lastId + 1
	self._lastId = id
	local node: ConnectionState = {
		Connected = false,
		_signal = nil,
		_handler = handler,
		_id = id,
		_prev = nil,
		_next = nil,
	}
	setmetatable(node :: any, ConnectionMethods)
	if self._destroyed then
		return node
	end
	node.Connected = true
	node._signal = self
	local tail = self._tail
	node._prev = tail
	if tail then
		tail._next = node
	else
		self._head = node
	end
	self._tail = node
	return node
end

--[[
	Connects `handler`; it runs on every Fire until the returned connection is disconnected.
]]
function SignalMethods.Connect(self: SignalState, handler: Handler): Connection
	if type(handler) ~= "function" then
		error(string.format("Signal:Connect: handler must be a function (got %s)", typeof(handler)), 2)
	end
	return connect(self, handler) :: any
end

--[[
	Connects `handler` for the next Fire only. Disconnecting the returned connection cancels it.
]]
function SignalMethods.Once(self: SignalState, handler: Handler): Connection
	if type(handler) ~= "function" then
		error(string.format("Signal:Once: handler must be a function (got %s)", typeof(handler)), 2)
	end
	local node: ConnectionState? = nil
	node = connect(self, function(...: any)
		ConnectionMethods.Disconnect(node :: ConnectionState)
		handler(...)
	end)
	return node :: any
end

--[[
	(yields) Suspends the calling thread until the next Fire and returns that Fire's arguments.
]]
function SignalMethods.Wait(self: SignalState): ...any
	if self._destroyed then
		error("Signal:Wait: the signal is destroyed and will never fire", 2)
	end
	local thread = coroutine.running()
	local node: ConnectionState? = nil
	node = connect(self, function(...: any)
		ConnectionMethods.Disconnect(node :: ConnectionState)
		-- The waiter may have been cancelled (task.cancel / Maid) while it waited.
		if coroutine.status(thread) == "suspended" then
			task.spawn(thread, ...)
		end
	end)
	local waitNode = node :: ConnectionState
	waitNode._waiter = thread
	return coroutine.yield()
end

--[[
	Calls every connected handler, in connection order, each in its own thread. Never yields.
]]
function SignalMethods.Fire(self: SignalState, ...: any)
	local node = self._head
	if node == nil then
		return
	end
	local lastId = self._lastId
	self._firing += 1
	while node ~= nil and node._id <= lastId do
		if node.Connected then
			local runner = freeRunner
			-- (audit 2026-11-13, shared#35) a dead runner (cancelled by code that held its thread) is replaced
			if runner == nil or coroutine.status(runner) == "dead" then
				local created = coroutine.create(runnerLoop)
				coroutine.resume(created)
				freeRunner = created
				runner = created
			end
			task.spawn(runner :: thread, node._handler, ...)
		end
		node = node._next
	end
	self._firing -= 1
end

--[[
	Disconnects every handler (and every pending Wait/Once). The signal stays usable.
]]
function SignalMethods.DisconnectAll(self: SignalState)
	local node = self._head
	self._head = nil
	self._tail = nil
	local firing = self._firing > 0
	while node ~= nil do
		local nextNode = node._next
		node.Connected = false
		node._signal = nil
		if not firing then
			node._prev = nil
			node._next = nil
		end
		node = nextNode
	end
end

--[[
	Disconnects everything and retires the signal: later Connect/Once are inert, Fire does nothing,
	Wait errors.
]]
function SignalMethods.Destroy(self: SignalState)
	self._destroyed = true
	-- (audit 2026-11-13, Round 5, shared#35) a pending Wait returns (no values) instead of waiting forever
	local waiters: { thread } = {}
	local node = self._head
	while node ~= nil do
		local waiter = node._waiter
		if waiter ~= nil and node.Connected then
			table.insert(waiters, waiter)
		end
		node = node._next
	end
	SignalMethods.DisconnectAll(self)
	for _, waiter in waiters do
		if coroutine.status(waiter) == "suspended" then
			task.spawn(waiter)
		end
	end
end

--[[
	Creates a signal. Annotate the handler types at the creation site:
		local Died = Signal.new() :: Signal.Signal<Player, string>
]]
function Signal.new<T...>(): Signal<T...>
	local state: SignalState = {
		_head = nil,
		_tail = nil,
		_lastId = 0,
		_firing = 0,
		_destroyed = false,
	}
	return setmetatable(state :: any, SignalMethods) :: any
end

--[[
	Replaces how handler errors are reported (nil restores the default, which raises the traceback as
	an error in a new thread). Tests use this to capture reports; game code should not need it.
]]
function Signal.SetErrorReporter(reporter: ErrorReporter?)
	if reporter ~= nil and type(reporter) ~= "function" then
		error("Signal.SetErrorReporter: reporter must be a function or nil", 2)
	end
	reportError = reporter or defaultReporter
end

return Signal
