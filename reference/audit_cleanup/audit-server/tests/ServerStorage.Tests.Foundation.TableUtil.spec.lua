--!strict
-- Tests for Shared/Utilities/TableUtil (Chat 01).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TableUtil = require(ReplicatedStorage.Shared.Utilities.TableUtil)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function sorted<T>(list: { T }): { T }
	local copy = table.clone(list)
	table.sort(copy :: any, function(a: any, b: any)
		return tostring(a) < tostring(b)
	end)
	return copy
end

return function(t: TestKit.Context)
	t.describe("copy", function()
		t.it("makes a shallow copy", function()
			local nested = { 1 }
			local source = { a = 1, nested = nested, 10, 20 }
			local copy = TableUtil.copy(source)
			t.expect(copy).never.toBe(source)
			t.expect(copy).toEqual(source)
			t.expect(copy.nested).toBe(nested)
		end)

		t.it("keeps the metatable and never returns a frozen table", function()
			local meta = { __index = { greeting = "hi" } }
			local source = setmetatable({ x = 1 }, meta)
			local copy = TableUtil.copy(source)
			t.expect(getmetatable(copy :: any)).toBe(meta)
			local frozen = table.freeze({ a = 1 })
			local thawed = TableUtil.copy(frozen)
			t.expect(table.isfrozen(thawed)).toBe(false)
			thawed.a = 2
			t.expect(frozen.a).toBe(1)
		end)

		t.it("rejects non-tables at the caller", function()
			t.expect(function()
				TableUtil.copy(5 :: any)
			end).toThrow("TableUtil.copy: expected a table (got number)")
			for _, call in {
				function()
					TableUtil.copy(5 :: any)
				end,
				function()
					TableUtil.keys(5 :: any)
				end,
				function()
					TableUtil.count(5 :: any)
				end,
			} do
				local ok, err = pcall(call :: () -> ...any)
				t.expect(ok).toBe(false)
				t.expect(tostring(err)).toContain("TableUtil.spec")
			end
		end)
	end)

	t.describe("deepCopy", function()
		t.it("copies nested tables", function()
			local source = { a = { b = { c = 1 } }, list = { 1, 2, { 3 } :: any } }
			local copy = TableUtil.deepCopy(source)
			t.expect(copy).toEqual(source)
			t.expect(copy.a).never.toBe(source.a)
			t.expect(copy.a.b).never.toBe(source.a.b)
			t.expect(copy.list[3]).never.toBe(source.list[3])
			copy.a.b.c = 2
			t.expect(source.a.b.c).toBe(1)
		end)

		t.it("preserves cycles and shared sub-tables", function()
			local shared = { value = 1 }
			local source: any = { left = shared, right = shared }
			source.self = source
			local copy = TableUtil.deepCopy(source)
			t.expect(copy.self).toBe(copy)
			t.expect(copy.left).toBe(copy.right)
			t.expect(copy.left).never.toBe(shared)
		end)

		t.it("keeps metatables and unfreezes", function()
			local meta = {}
			local source = table.freeze({ inner = table.freeze(setmetatable({ x = 1 }, meta)) })
			local copy = TableUtil.deepCopy(source)
			t.expect(table.isfrozen(copy)).toBe(false)
			t.expect(table.isfrozen(copy.inner :: any)).toBe(false)
			t.expect(getmetatable(copy.inner :: any)).toBe(meta)
		end)

		t.it("rejects non-tables", function()
			t.expect(function()
				TableUtil.deepCopy("text" :: any)
			end).toThrow("expected a table")
		end)
	end)

	t.describe("keys and count", function()
		t.it("lists every key", function()
			local keys = TableUtil.keys({ a = 1, b = 2, [3] = "c" } :: { [any]: any })
			t.expect(sorted(keys)).toEqual({ 3 :: any, "a", "b" })
			t.expect(TableUtil.keys({})).toEqual({})
		end)

		t.it("counts entries of any shape", function()
			t.expect(TableUtil.count({})).toBe(0)
			t.expect(TableUtil.count({ 1, 2, 3 })).toBe(3)
			t.expect(TableUtil.count({ a = 1, b = 2 })).toBe(2)
			t.expect(TableUtil.count({ 1, 2, x = 3, [10] = 4 } :: { [any]: any })).toBe(4)
		end)
	end)

	t.describe("shuffle", function()
		t.it("returns a permutation without touching the input", function()
			local source = {}
			for index = 1, 20 do
				source[index] = index
			end
			local shuffled = TableUtil.shuffle(source, Random.new(11))
			t.expect(shuffled).never.toBe(source)
			for index = 1, 20 do
				t.expect(source[index]).toBe(index)
			end
			local check = table.clone(shuffled)
			table.sort(check)
			t.expect(check).toEqual(source)
			t.expect(shuffled).never.toEqual(source)
		end)

		t.it("is deterministic for a seed", function()
			local source = { "a", "b", "c", "d", "e", "f", "g", "h" }
			local first = TableUtil.shuffle(source, Random.new(123))
			local second = TableUtil.shuffle(source, Random.new(123))
			local other = TableUtil.shuffle(source, Random.new(124))
			t.expect(first).toEqual(second)
			t.expect(first).never.toEqual(other)
		end)

		t.it("handles empty and single-element lists", function()
			t.expect(TableUtil.shuffle({}, Random.new(1))).toEqual({})
			t.expect(TableUtil.shuffle({ 7 }, Random.new(1))).toEqual({ 7 })
		end)

		t.it("requires a Random", function()
			t.expect(function()
				TableUtil.shuffle({ 1, 2 }, nil :: any)
			end).toThrow("rng must be a Random")
			t.expect(function()
				TableUtil.shuffle(nil :: any, Random.new(1))
			end).toThrow("expected a table")
		end)
	end)
end
