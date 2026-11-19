--!strict
-- Tests for Shared/Utilities/Assert (Chat 01).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assert = require(ReplicatedStorage.Shared.Utilities.Assert)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local NAN = 0 / 0
local INF = math.huge

-- The error message raised by fn, or nil if it did not raise.
local function errorOf(fn: () -> ...any): string?
	local ok, err = pcall(fn)
	return if ok then nil else tostring(err)
end

return function(t: TestKit.Context)
	t.describe("that", function()
		t.it("passes truthy conditions", function()
			for _, value in { true, 0, "", {} } :: { any } do
				t.expect(function()
					Assert.that(value, "never raised")
				end).never.toThrow()
			end
		end)

		t.it("raises the message for false or nil", function()
			t.expect(function()
				Assert.that(false, "custom message")
			end).toThrow("custom message")
			t.expect(function()
				Assert.that(nil)
			end).toThrow("assertion failed")
		end)

		t.it("reports the caller's position (error level 2)", function()
			local message = errorOf(function()
				Assert.that(false, "where")
			end) :: string
			t.expect(message).toContain("Assert.spec")
			t.expect(message).never.toContain("Utilities.Assert")
		end)
	end)

	t.describe("type", function()
		t.it("accepts matching types and returns the value", function()
			t.expect(Assert.type(5, "number", "n")).toBe(5)
			t.expect(Assert.type(Vector3.one, "Vector3", "v")).toBe(Vector3.one)
			local folder = Instance.new("Folder")
			t.expect(Assert.type(folder, "Instance", "folder")).toBe(folder)
			folder:Destroy()
		end)

		t.it("describes the mismatch", function()
			t.expect(function()
				Assert.type("five", "number", "Service:Do: count")
			end).toThrow('Service:Do: count must be a number (got "five")')
			t.expect(function()
				Assert.type(nil, "string", "name")
			end).toThrow("name must be a string (got nil)")
		end)
	end)

	t.describe("finite", function()
		t.it("accepts finite numbers and returns them", function()
			t.expect(Assert.finite(0, "x")).toBe(0)
			t.expect(Assert.finite(-12.5, "x")).toBe(-12.5)
		end)

		t.it("rejects NaN, infinities and non-numbers", function()
			for _, value in { NAN, INF, -INF, "1", true, {} } :: { any } do
				t.expect(function()
					Assert.finite(value, "speed")
				end).toThrow("speed must be a finite number")
			end
			t.expect(function()
				Assert.finite(nil, "speed")
			end).toThrow("speed must be a finite number (got nil)")
		end)

		t.it("reports the caller's position", function()
			local message = errorOf(function()
				Assert.finite(NAN, "x")
			end) :: string
			t.expect(message).toContain("Assert.spec")
		end)
	end)

	t.describe("range", function()
		t.it("accepts values within the inclusive bounds", function()
			t.expect(Assert.range(0, 0, 10, "r")).toBe(0)
			t.expect(Assert.range(10, 0, 10, "r")).toBe(10)
			t.expect(Assert.range(5.5, 0, 10, "r")).toBe(5.5)
		end)

		t.it("rejects values outside the bounds", function()
			t.expect(function()
				Assert.range(11, 0, 10, "radius")
			end).toThrow("radius must be within [0, 10] (got 11)")
			t.expect(function()
				Assert.range(-0.5, 0, 10, "radius")
			end).toThrow("must be within [0, 10]")
		end)

		t.it("rejects non-finite values before comparing", function()
			t.expect(function()
				Assert.range(NAN, 0, 10, "radius")
			end).toThrow("radius must be a finite number")
			t.expect(function()
				Assert.range(INF, 0, INF, "radius")
			end).toThrow("radius must be a finite number")
		end)
	end)

	t.describe("vector3", function()
		t.it("accepts finite vectors and returns them", function()
			t.expect(Assert.vector3(Vector3.new(1, 2, 3), "v")).toBe(Vector3.new(1, 2, 3))
			t.expect(Assert.vector3(Vector3.new(3, 4, 0), "v", 5)).toBe(Vector3.new(3, 4, 0))
		end)

		t.it("rejects non-vectors, non-finite components and oversized vectors", function()
			t.expect(function()
				Assert.vector3(Vector2.new(1, 2), "origin")
			end).toThrow("origin must be a Vector3 (got Vector2)")
			t.expect(function()
				Assert.vector3(Vector3.new(NAN, 0, 0), "origin")
			end).toThrow("origin must have finite components")
			t.expect(function()
				Assert.vector3(Vector3.new(0, -INF, 0), "origin")
			end).toThrow("origin must have finite components")
			t.expect(function()
				Assert.vector3(Vector3.new(30, 40, 0), "origin", 49.9)
			end).toThrow("origin magnitude must be <= 49.9")
		end)

		t.it("reports the caller's position", function()
			local message = errorOf(function()
				Assert.vector3("nope", "v")
			end) :: string
			t.expect(message).toContain("Assert.spec")
		end)
	end)
end
