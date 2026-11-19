# shared#35 (Low): Signal. A Wait pending when its signal is destroyed returns (no values) instead of waiting forever;
# the shared runner thread is checked before reuse (a runner cancelled by code holding its thread is dead and would
# make every later Fire of every signal throw). No game code waits on a project Signal (only specs and a doc
# example), and freeRunner is only ever read while its thread is suspended, so live behaviour is unchanged. The
# "no timeout" part stays a note: callers that need one use task.delay.
S = 'ReplicatedStorage.Shared.'
EDITS = [
    (S + 'Utilities.Signal', [
        ('''<T>* Destroy disconnects everything; afterwards Connect/Once return an already-disconnected
<T>  connection, Fire does nothing and Wait errors (it could never resume).
''', '''<T>* Destroy disconnects everything; afterwards Connect/Once return an already-disconnected
<T>  connection, Fire does nothing and Wait errors (it could never resume). (audit 2026-11-13, shared#35) A Wait
<T>  still pending when its signal is destroyed returns with no values instead of waiting forever.
'''),
        ('''<T>per Fire, ids stop a Fire at the handlers that existed when it started) and one recycled runner
<T>thread shared by all signals — a new thread is only created while a previous handler is still
<T>suspended (the GoodSignal technique).
''', '''<T>per Fire, ids stop a Fire at the handlers that existed when it started) and one recycled runner
<T>thread shared by all signals — a new thread is only created while a previous handler is still
<T>suspended (the GoodSignal technique) or the runner is dead (audit 2026-11-13, shared#35: cancelled by code
<T>that held its thread).
'''),
        ('''<T>_prev: ConnectionState?,
<T>_next: ConnectionState?,
}
''', '''<T>_prev: ConnectionState?,
<T>_next: ConnectionState?,
<T>_waiter: thread?, -- (audit 2026-11-13, shared#35) the thread a Wait suspended, resumed by Destroy
}
'''),
        ('''<T>local thread = coroutine.running()
<T>local node: ConnectionState? = nil
<T>node = connect(self, function(...: any)
<T><T>ConnectionMethods.Disconnect(node :: ConnectionState)
<T><T>-- The waiter may have been cancelled (task.cancel / Maid) while it waited.
<T><T>if coroutine.status(thread) == "suspended" then
<T><T><T>task.spawn(thread, ...)
<T><T>end
<T>end)
<T>return coroutine.yield()
''', '''<T>local thread = coroutine.running()
<T>local node: ConnectionState? = nil
<T>node = connect(self, function(...: any)
<T><T>ConnectionMethods.Disconnect(node :: ConnectionState)
<T><T>-- The waiter may have been cancelled (task.cancel / Maid) while it waited.
<T><T>if coroutine.status(thread) == "suspended" then
<T><T><T>task.spawn(thread, ...)
<T><T>end
<T>end)
<T>local waitNode = node :: ConnectionState
<T>waitNode._waiter = thread
<T>return coroutine.yield()
'''),
        ('''<T><T><T>local runner = freeRunner
<T><T><T>if runner == nil then
''', '''<T><T><T>local runner = freeRunner
<T><T><T>-- (audit 2026-11-13, shared#35) a dead runner (cancelled by code that held its thread) is replaced
<T><T><T>if runner == nil or coroutine.status(runner) == "dead" then
'''),
        ('''function SignalMethods.Destroy(self: SignalState)
<T>self._destroyed = true
<T>SignalMethods.DisconnectAll(self)
end
''', '''function SignalMethods.Destroy(self: SignalState)
<T>self._destroyed = true
<T>-- (audit 2026-11-13, Round 5, shared#35) a pending Wait returns (no values) instead of waiting forever
<T>local waiters: { thread } = {}
<T>local node = self._head
<T>while node ~= nil do
<T><T>local waiter = node._waiter
<T><T>if waiter ~= nil and node.Connected then
<T><T><T>table.insert(waiters, waiter)
<T><T>end
<T><T>node = node._next
<T>end
<T>SignalMethods.DisconnectAll(self)
<T>for _, waiter in waiters do
<T><T>if coroutine.status(waiter) == "suspended" then
<T><T><T>task.spawn(waiter)
<T><T>end
<T>end
end
'''),
    ]),
]
