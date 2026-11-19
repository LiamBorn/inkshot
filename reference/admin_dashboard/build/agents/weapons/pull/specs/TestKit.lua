--!strict
--[[
	TestKit — the minimal BDD test framework every *.spec module uses.

	A spec is a ModuleScript named "<Name>.spec" under ServerStorage.Tests that returns:

		return function(t: TestKit.Context)
			t.describe("Loader", function()
				t.it("sorts units by dependency", function()
					t.expect(order).toEqual({ "A", "B" })
				end)
			end)
		end

	Matchers: toBe, toEqual (deep), toBeCloseTo, toBeTruthy, toBeFalsy, toBeNil, toBeA, toThrow,
	toContain, toHaveLength, toBeGreaterThan, toBeGreaterThanOrEqual, toBeLessThan,
	toBeLessThanOrEqual. Prefix with `.never` to negate: t.expect(x).never.toBeNil().
	Owner: Chat 00 (tooling).
]]

export type Matchers = {
	toBe: (expected: any) -> (),
	toEqual: (expected: any) -> (),
	toBeCloseTo: (expected: any, epsilon: number?) -> (),
	toBeTruthy: () -> (),
	toBeFalsy: () -> (),
	toBeNil: () -> (),
	toBeA: (typeName: string) -> (),
	toThrow: (messagePart: string?) -> (),
	toContain: (item: any) -> (),
	toHaveLength: (length: number) -> (),
	toBeGreaterThan: (value: number) -> (),
	toBeGreaterThanOrEqual: (value: number) -> (),
	toBeLessThan: (value: number) -> (),
	toBeLessThanOrEqual: (value: number) -> (),
}

export type Expectation = Matchers & { never: Matchers }

export type Context = {
	describe: (name: string, body: () -> ()) -> (),
	it: (name: string, body: () -> ()) -> (),
	skip: (name: string, body: () -> ()) -> (),
	beforeEach: (hook: () -> ()) -> (),
	afterEach: (hook: () -> ()) -> (),
	expect: (value: any) -> Expectation,
	fail: (message: string) -> (),
}

export type TestCase = {
	Name: string, -- "describe > describe > it"
	Body: () -> (),
	Before: { () -> () },
	After: { () -> () },
	Skipped: boolean,
}

local TestKit = {}

local function show(value: any): string
	if type(value) == "string" then
		return string.format("%q", value)
	elseif type(value) == "table" then
		local parts = {}
		local count = 0
		for key, item in value do
			count += 1
			if count > 8 then
				table.insert(parts, "...")
				break
			end
			table.insert(parts, tostring(key) .. "=" .. (type(item) == "table" and "{...}" or show(item)))
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return tostring(value)
end

local function deepEqual(a: any, b: any, path: string): (boolean, string?)
	if a == b then
		return true, nil
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false, string.format("%s: %s ~= %s", path, show(a), show(b))
	end
	for key, value in a do
		local ok, why = deepEqual(value, b[key], path .. "." .. tostring(key))
		if not ok then
			return false, why
		end
	end
	for key in b do
		if a[key] == nil then
			return false, string.format("%s.%s: missing on the left side", path, tostring(key))
		end
	end
	return true, nil
end

local function closeTo(actual: any, expected: any, epsilon: number): boolean
	if type(actual) == "number" and type(expected) == "number" then
		return math.abs(actual - expected) <= epsilon
	elseif typeof(actual) == "Vector3" and typeof(expected) == "Vector3" then
		return (actual - expected).Magnitude <= epsilon
	elseif typeof(actual) == "Vector2" and typeof(expected) == "Vector2" then
		return (actual - expected).Magnitude <= epsilon
	end
	return false
end

local function contains(container: any, item: any): boolean
	if type(container) == "string" and type(item) == "string" then
		return string.find(container, item, 1, true) ~= nil
	elseif type(container) == "table" then
		for _, value in container do
			if value == item then
				return true
			end
		end
	end
	return false
end

local function makeMatchers(actual: any, negated: boolean): Matchers
	local function check(passed: boolean, description: string)
		if passed == negated then
			error((negated and "expected NOT: " or "expected: ") .. description, 3)
		end
	end
	local function number(value: any): number
		if type(value) ~= "number" then
			error("expected a number, got " .. show(value), 4)
		end
		return value
	end
	return {
		toBe = function(expected)
			check(actual == expected, string.format("%s to be %s", show(actual), show(expected)))
		end,
		toEqual = function(expected)
			local ok, why = deepEqual(actual, expected, "value")
			check(ok, string.format("deep equality (%s)", why or "values are equal"))
		end,
		toBeCloseTo = function(expected, epsilon)
			local tolerance = epsilon or 1e-6
			check(
				closeTo(actual, expected, tolerance),
				string.format("%s to be within %s of %s", show(actual), tostring(tolerance), show(expected))
			)
		end,
		toBeTruthy = function()
			check(actual ~= nil and actual ~= false, show(actual) .. " to be truthy")
		end,
		toBeFalsy = function()
			check(actual == nil or actual == false, show(actual) .. " to be falsy")
		end,
		toBeNil = function()
			check(actual == nil, show(actual) .. " to be nil")
		end,
		toBeA = function(typeName)
			check(typeof(actual) == typeName, string.format("%s to be a %s (is %s)", show(actual), typeName, typeof(actual)))
		end,
		toThrow = function(messagePart)
			if type(actual) ~= "function" then
				error("toThrow expects a function, got " .. show(actual), 3)
			end
			local ok, err = pcall(actual)
			local message = tostring(err)
			local passed = not ok and (messagePart == nil or string.find(message, messagePart, 1, true) ~= nil)
			check(
				passed,
				string.format(
					"function to throw%s (%s)",
					messagePart and (" containing " .. show(messagePart)) or "",
					ok and "it returned normally" or ("it threw " .. show(message))
				)
			)
		end,
		toContain = function(item)
			check(contains(actual, item), string.format("%s to contain %s", show(actual), show(item)))
		end,
		toHaveLength = function(length)
			check(#actual == length, string.format("length %d to be %d", #actual, length))
		end,
		toBeGreaterThan = function(value)
			check(number(actual) > value, string.format("%s > %s", show(actual), show(value)))
		end,
		toBeGreaterThanOrEqual = function(value)
			check(number(actual) >= value, string.format("%s >= %s", show(actual), show(value)))
		end,
		toBeLessThan = function(value)
			check(number(actual) < value, string.format("%s < %s", show(actual), show(value)))
		end,
		toBeLessThanOrEqual = function(value)
			check(number(actual) <= value, string.format("%s <= %s", show(actual), show(value)))
		end,
	}
end

function TestKit.expect(actual: any): Expectation
	local expectation = makeMatchers(actual, false) :: any
	expectation.never = makeMatchers(actual, true)
	return expectation :: Expectation
end

--[[
	Runs a spec function in collection mode and returns its flattened test cases.
]]
function TestKit.collect(spec: (Context) -> ()): { TestCase }
	local cases: { TestCase } = {}
	type Scope = { Name: string, Before: { () -> () }, After: { () -> () } }
	local stack: { Scope } = { { Name = "", Before = {}, After = {} } }

	local function fullName(name: string): string
		local parts = {}
		for _, scope in stack do
			if scope.Name ~= "" then
				table.insert(parts, scope.Name)
			end
		end
		table.insert(parts, name)
		return table.concat(parts, " > ")
	end

	local function hooks(): ({ () -> () }, { () -> () })
		local before, after = {}, {}
		for _, scope in stack do
			for _, hook in scope.Before do
				table.insert(before, hook)
			end
		end
		for index = #stack, 1, -1 do
			for _, hook in stack[index].After do
				table.insert(after, hook)
			end
		end
		return before, after
	end

	local function register(name: string, body: () -> (), skipped: boolean)
		local before, after = hooks()
		table.insert(cases, { Name = fullName(name), Body = body, Before = before, After = after, Skipped = skipped })
	end

	local context: Context = {
		describe = function(name, body)
			table.insert(stack, { Name = name, Before = {}, After = {} })
			body()
			table.remove(stack)
		end,
		it = function(name, body)
			register(name, body, false)
		end,
		skip = function(name, body)
			register(name, body, true)
		end,
		beforeEach = function(hook)
			table.insert(stack[#stack].Before, hook)
		end,
		afterEach = function(hook)
			table.insert(stack[#stack].After, hook)
		end,
		expect = TestKit.expect,
		fail = function(message)
			error("failed: " .. message, 2)
		end,
	}
	spec(context)
	return cases
end

return TestKit
