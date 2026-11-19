--!strict
--[[
	Hooks — BeforeRun / AfterRun hooks in priority order (CONTRACT §4.3 step 7 and 9, PLAN §7b; the
	same model as Cmdr's hooks).

	Hooks.new(warnFn?) -> HookSet     warnFn(message) reports bugs (default warn; specs capture it)
		:Register(kind, fn(ctx) -> string?, priority?) -> unregister
			kind "BeforeRun" | "AfterRun"; priority default 0, lower runs first, ties in registration order
		:RunBefore(ctx) -> (string?, number?)   the first string a BeforeRun hook returns refuses the
		                             command; a number returned with it is the active-arg index at fault
		:RunAfter(ctx)               AfterRun hooks only observe (ctx.Result is set); their answers are ignored
		:Count(kind) -> number

	Hooks must not yield (permissions come from cached data; missing data means deny). A hook that
	yields is cancelled and treated as a refusal ("A hook yielded"); one that errors refuses with
	"Something went wrong". Both are bugs, so they warn as [Admin].

	Hooks.callNoYield(fn, ...) -> (status, ...): status "ok" (then fn's results), "error" (message) or
	"yield" (the thread was cancelled). Registry and Dispatcher use it for guards and module loads.
	Owner: server helper, admin panel 2026-10-08.
]]

export type HookKind = "BeforeRun" | "AfterRun"
export type Hook = (ctx: any) -> (string?, number?)

export type HookSet = {
	Register: (self: HookSet, kind: HookKind, fn: Hook, priority: number?) -> () -> (),
	RunBefore: (self: HookSet, ctx: any) -> (string?, number?),
	RunAfter: (self: HookSet, ctx: any) -> (),
	Count: (self: HookSet, kind: HookKind) -> number,
}

type Entry = { Fn: Hook, Priority: number, Seq: number }

local Hooks = {}

local REFUSED_ERROR = "Something went wrong"
local REFUSED_YIELD = "A hook yielded"

type Packed = { n: number, [number]: any }

function Hooks.callNoYield(fn: (...any) -> ...any, ...: any): (string, ...any)
	local args = table.pack(...)
	local results: Packed? = nil
	local problem: any = nil
	local thread = coroutine.create(function()
		local packed = table.pack(xpcall(fn, debug.traceback, table.unpack(args, 1, args.n)))
		if packed[1] then
			results = table.pack(table.unpack(packed, 2, packed.n))
		else
			problem = packed[2]
		end
	end)
	local resumed, resumeError = coroutine.resume(thread)
	if not resumed then
		return "error", tostring(resumeError)
	end
	if coroutine.status(thread) ~= "dead" then
		pcall(task.cancel, thread)
		return "yield"
	end
	if results == nil then
		return "error", tostring(problem)
	end
	local packed = results :: Packed
	return "ok", table.unpack(packed, 1, packed.n)
end

function Hooks.new(warnFn: ((message: string) -> ())?): HookSet
	local report: (message: string) -> () = warnFn or function(message: string)
		warn(message)
	end
	local lists: { [string]: { Entry } } = { BeforeRun = {}, AfterRun = {} }
	local seq = 0

	local set = {} :: HookSet

	function set.Register(_self: HookSet, kind: HookKind, fn: Hook, priority: number?): () -> ()
		local list = lists[kind]
		if list == nil then
			error('AdminService:RegisterHook: kind must be "BeforeRun" or "AfterRun"', 3)
		end
		if type(fn) ~= "function" then
			error("AdminService:RegisterHook: hook must be a function", 3)
		end
		local order = if priority == nil then 0 else priority
		if type(order) ~= "number" or order ~= order then
			error("AdminService:RegisterHook: priority must be a number", 3)
		end
		seq += 1
		local entry: Entry = { Fn = fn, Priority = order, Seq = seq }
		table.insert(list, entry)
		table.sort(list, function(a: Entry, b: Entry): boolean
			if a.Priority ~= b.Priority then
				return a.Priority < b.Priority
			end
			return a.Seq < b.Seq
		end)
		return function()
			local index = table.find(list, entry)
			if index ~= nil then
				table.remove(list, index)
			end
		end
	end

	function set.RunBefore(_self: HookSet, ctx: any): (string?, number?)
		for _, entry in table.clone(lists.BeforeRun) do
			local status, answer, argIndex = Hooks.callNoYield(entry.Fn, ctx)
			if status == "yield" then
				report("[Admin] a BeforeRun hook yielded; the command was refused")
				return REFUSED_YIELD
			elseif status == "error" then
				report("[Admin] a BeforeRun hook failed: " .. tostring(answer))
				return REFUSED_ERROR
			elseif type(answer) == "string" then
				return answer, if type(argIndex) == "number" then argIndex else nil
			end
		end
		return nil, nil
	end

	function set.RunAfter(_self: HookSet, ctx: any)
		for _, entry in table.clone(lists.AfterRun) do
			local status, answer = Hooks.callNoYield(entry.Fn, ctx)
			if status == "yield" then
				report("[Admin] an AfterRun hook yielded (cancelled)")
			elseif status == "error" then
				report("[Admin] an AfterRun hook failed: " .. tostring(answer))
			end
		end
	end

	function set.Count(_self: HookSet, kind: HookKind): number
		local list = lists[kind]
		return if list then #list else 0
	end

	return table.freeze(set)
end

return Hooks
