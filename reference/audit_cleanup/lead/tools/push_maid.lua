-- Lead: Maid named slots (D1). Paste into execute_luau (Edit). Asserts each anchor once, compiles, then writes
-- through ScriptEditorService. Returns before/after bytes and checksums for Maid, Types.Core and Maid.spec.
local SES = game:GetService("ScriptEditorService")
local RS = game:GetService("ReplicatedStorage")
local function sum(s)
	local h = 0
	for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end
	return h
end
-- 4-space indents (as written here) -> tabs, as the game's sources use
local function T(s)
	-- Lua patterns cannot repeat a group, so convert line by line: each 4 leading spaces -> one tab
	local lines = string.split(s, "\n")
	for i, line in lines do
		local n = #(string.match(line, "^( *)") or "")
		if n >= 4 then
			lines[i] = string.rep("\t", n // 4) .. string.rep(" ", n % 4) .. string.sub(line, n + 1)
		end
	end
	return table.concat(lines, "\n")
end
local function rep(src, old, new, label)
	local a, b = string.find(src, old, 1, true)
	assert(a, label .. ": anchor not found")
	assert(not string.find(src, old, b + 1, true), label .. ": anchor not unique")
	return string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)
end
local out = {}
local function push(inst, newSrc, label, wantBefore)
	local old = inst.Source
	if wantBefore then assert(sum(old) == wantBefore, label .. ": live source changed since it was read") end
	local fn, err = loadstring(newSrc)
	assert(fn, label .. ": does not compile: " .. tostring(err))
	SES:UpdateSourceAsync(inst, function() return newSrc end)
	assert(inst.Source == newSrc, label .. ": write did not stick")
	table.insert(out, string.format("%s %d/%d -> %d/%d", label, #old, sum(old), #newSrc, sum(newSrc)))
end

-- 1. Shared.Utilities.Maid
local maid = RS.Shared.Utilities.Maid
local src = maid.Source
src = rep(src, T[==[    * Add rejects anything that is not a valid task (nil, numbers, strings, plain tables).
]]]==], T[==[    * Add rejects anything that is not a valid task (nil, numbers, strings, plain tables).
    * Named slots (2026-11-12, audit clean-up; like Janitor's keys): Set(key, task) owns one task per key and
      cleans the task the slot held before (not when it is the same task); Set(key, nil) and Remove(key) empty
      the slot. Cleanup and Destroy clean the slots after the unnamed tasks. After Destroy, Set cleans at once.
]]]==], "maid doc")
src = rep(src, T[==[type MaidState = {
    _tasks: { any },
    _destroyed: boolean,
}]==], T[==[type MaidState = {
    _tasks: { any },
    _named: { [string]: any },
    _destroyed: boolean,
}]==], "maid state type")
src = rep(src, T[==[--[[
    Cleans every task, newest first. Safe to call repeatedly and re-entrantly.
]]
function MaidMethods.Cleanup(self: MaidState)
    local tasks = self._tasks
    local count = #tasks
    while count > 0 do
        local item = tasks[count]
        tasks[count] = nil
        cleanTask(item)
        count = #tasks
    end
end]==], T[==[local function checkKey(key: any, method: string)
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
end]==], "maid cleanup + slots")
src = rep(src, "local state: MaidState = { _tasks = {}, _destroyed = false }",
	"local state: MaidState = { _tasks = {}, _named = {}, _destroyed = false }", "maid ctor")
local MAID_BEFORE = tonumber((maid:GetAttribute("AuditBefore"))) -- optional guard set by the caller
push(maid, src, "Maid", MAID_BEFORE)

-- 2. Shared.Types.Core (frozen contract: additive change by the integrator)
local core = RS.Shared.Types.Core
local csrc = rep(core.Source, T[==[export type Maid = {
    Add: <T>(self: Maid, task: T) -> T,
    Cleanup: (self: Maid) -> (),
    Destroy: (self: Maid) -> (),
}]==], T[==[export type Maid = {
    Add: <T>(self: Maid, task: T) -> T,
    -- Named slots (2026-11-12, audit clean-up): Set cleans the slot's previous task; Remove empties a slot.
    Set: <T>(self: Maid, key: string, task: T?) -> T?,
    Remove: (self: Maid, key: string) -> (),
    Get: (self: Maid, key: string) -> any,
    Cleanup: (self: Maid) -> (),
    Destroy: (self: Maid) -> (),
}]==], "core maid type")
push(core, csrc, "Types.Core")

-- 3. Tests.Foundation["Maid.spec"]: a "named slots" block before the file's last `end`
local spec = game.ServerStorage.Tests.Foundation["Maid.spec"]
local ssrc = rep(spec.Source, T[==[            end).toThrow("reporter must be a function")
        end)
    end)
end]==], T[==[            end).toThrow("reporter must be a function")
        end)
    end)

    t.describe("named slots", function()
        t.it("cleans a slot's task on Cleanup and on Destroy", function()
            local maid = Maid.new()
            local calls = 0
            maid:Set("a", function()
                calls += 1
            end)
            maid:Cleanup()
            t.expect(calls).toBe(1)
            t.expect(maid:Get("a")).toBeNil()
            maid:Set("b", function()
                calls += 10
            end)
            maid:Destroy()
            t.expect(calls).toBe(11)
        end)

        t.it("Set on a filled slot cleans the old task first", function()
            local maid = Maid.new()
            local log: { string } = {}
            maid:Set("wipe", function()
                table.insert(log, "old")
            end)
            maid:Set("wipe", function()
                table.insert(log, "new")
            end)
            t.expect(log).toEqual({ "old" })
            maid:Cleanup()
            t.expect(log).toEqual({ "old", "new" })
        end)

        t.it("Set with the task already in the slot keeps it", function()
            local maid = Maid.new()
            local container = Instance.new("Folder")
            local folder = Instance.new("Folder")
            folder.Parent = container
            maid:Set("f", folder)
            t.expect(maid:Set("f", folder)).toBe(folder)
            t.expect(folder.Parent).toBe(container)
            maid:Cleanup()
            t.expect(folder.Parent).toBeNil()
            container:Destroy()
        end)

        t.it("Set(key, nil) and Remove empty the slot", function()
            local maid = Maid.new()
            local calls = 0
            maid:Set("x", function()
                calls += 1
            end)
            maid:Set("x", nil)
            t.expect(calls).toBe(1)
            maid:Set("y", function()
                calls += 1
            end)
            maid:Remove("y")
            maid:Remove("missing")
            t.expect(calls).toBe(2)
            maid:Cleanup()
            t.expect(calls).toBe(2)
        end)

        t.it("returns the task, and Get reads the slot", function()
            local maid = Maid.new()
            local fn = function() end
            t.expect(maid:Set("k", fn)).toBe(fn)
            t.expect(maid:Get("k")).toBe(fn)
            maid:Cleanup()
        end)

        t.it("cleans unnamed tasks before the slots", function()
            local maid = Maid.new()
            local log: { string } = {}
            maid:Set("slot", function()
                table.insert(log, "slot")
            end)
            maid:Add(function()
                table.insert(log, "task")
            end)
            maid:Cleanup()
            t.expect(log).toEqual({ "task", "slot" })
        end)

        t.it("after Destroy, Set cleans the task at once", function()
            local maid = Maid.new()
            maid:Destroy()
            local folder = maid:Set("late", Instance.new("Folder"))
            t.expect(isDestroyed(folder :: Instance)).toBe(true)
            t.expect(maid:Get("late")).toBeNil()
        end)

        t.it("a cleanup that refills the slot loses to the Set", function()
            local maid = Maid.new()
            local log: { string } = {}
            maid:Set("s", function()
                table.insert(log, "old")
                maid:Set("s", function()
                    table.insert(log, "sneaky")
                end)
            end)
            maid:Set("s", function()
                table.insert(log, "new")
            end)
            t.expect(log).toEqual({ "old", "sneaky" })
            maid:Cleanup()
            t.expect(log).toEqual({ "old", "sneaky", "new" })
        end)

        t.it("rejects bad keys and non-tasks", function()
            local maid = Maid.new()
            t.expect(function()
                maid:Set(5 :: any, function() end)
            end).toThrow("key must be a string")
            t.expect(function()
                maid:Set("k", "text" :: any)
            end).toThrow("unsupported task")
            t.expect(function()
                maid:Remove(nil :: any)
            end).toThrow("key must be a string")
        end)
    end)
end]==], "spec slots")
push(spec, ssrc, "Maid.spec", 1557232670)
return table.concat(out, "\n")
