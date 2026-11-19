--!strict
-- Tests for Shared/Networking/Schema (Chat 01): every validator rejects NaN/inf, wrong types and
-- oversized input, never throws, and reports a precise path.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local NAN = 0 / 0
local INF = math.huge

-- Hostile values a client could send in place of anything.
local JUNK: { any } = {
	NAN,
	INF,
	-INF,
	"string",
	true,
	{},
	{ 1, 2, 3 },
	Vector3.new(NAN, 0, 0),
	Vector2.new(1, 1),
	CFrame.new(),
	buffer.create(4),
	Enum.KeyCode.E,
	Color3.new(1, 0, 0),
}

return function(t: TestKit.Context)
	-- Asserts that `validator` rejects `value` with a reason containing `fragment`.
	local function rejects(validator: Schema.Validator, value: any, fragment: string?)
		local ok, reason = validator(value)
		t.expect(ok).toBe(false)
		t.expect(type(reason)).toBe("string")
		if fragment ~= nil then
			t.expect(reason).toContain(fragment)
		end
	end

	local function accepts(validator: Schema.Validator, value: any)
		local ok, reason = validator(value)
		if not ok then
			t.fail("expected the value to be accepted, got: " .. tostring(reason))
		end
	end

	t.describe("number", function()
		t.it("accepts finite numbers", function()
			local validator = Schema.number()
			for _, value in { 0, -1, 1.5, 1e300, -1e-300 } do
				accepts(validator, value)
			end
		end)

		t.it("rejects NaN and infinities even without options", function()
			local validator = Schema.number()
			rejects(validator, NAN, "NaN")
			rejects(validator, INF, "infinity")
			rejects(validator, -INF, "infinity")
		end)

		t.it("rejects every non-number", function()
			local validator = Schema.number()
			rejects(validator, nil, "expected number, got nil")
			rejects(validator, "5", "expected number, got string")
			rejects(validator, true, "got boolean")
			rejects(validator, Vector3.zero, "got Vector3")
		end)

		t.it("applies inclusive min/max and integer", function()
			local validator = Schema.number({ min = 0, max = 10, integer = true })
			accepts(validator, 0)
			accepts(validator, 10)
			rejects(validator, -1, "must be >= 0")
			rejects(validator, 11, "must be <= 10")
			rejects(validator, 2.5, "expected an integer")
			rejects(validator, NAN, "NaN")
		end)

		t.it("validates its options when built", function()
			t.expect(function()
				Schema.number({ min = 5, max = 1 })
			end).toThrow("min must be <= max")
			t.expect(function()
				Schema.number({ min = NAN })
			end).toThrow("min must be a finite number")
			t.expect(function()
				Schema.number(5 :: any)
			end).toThrow("options must be a table")
		end)
	end)

	t.describe("vector3", function()
		t.it("accepts finite vectors within the magnitude bound", function()
			accepts(Schema.vector3(), Vector3.new(1, 2, 3))
			accepts(Schema.vector3({ maxMagnitude = 5 }), Vector3.new(3, 4, 0))
		end)

		t.it("rejects NaN and infinite components", function()
			local validator = Schema.vector3()
			rejects(validator, Vector3.new(NAN, 0, 0), "finite")
			rejects(validator, Vector3.new(0, INF, 0), "finite")
			rejects(validator, Vector3.new(0, 0, -INF), "finite")
		end)

		t.it("rejects oversized vectors, by default above NetworkConfig.MaxVectorMagnitude", function()
			rejects(Schema.vector3({ maxMagnitude = 4.9 }), Vector3.new(3, 4, 0), "exceeds")
			local limit = NetworkConfig.MaxVectorMagnitude
			accepts(Schema.vector3(), Vector3.new(limit * 0.99, 0, 0))
			rejects(Schema.vector3(), Vector3.new(limit * 1.01, 0, 0), "exceeds")
		end)

		t.it("rejects other types", function()
			local validator = Schema.vector3()
			rejects(validator, Vector2.new(1, 2), "expected Vector3, got Vector2")
			rejects(validator, { X = 1, Y = 2, Z = 3 }, "expected Vector3, got table")
			rejects(validator, nil, "got nil")
		end)
	end)

	t.describe("unitVector", function()
		t.it("accepts unit vectors within the tolerance", function()
			local validator = Schema.unitVector()
			accepts(validator, Vector3.new(1, 2, 3).Unit)
			accepts(validator, Vector3.new(0, 0, -1.005))
			accepts(Schema.unitVector({ tolerance = 0.5 }), Vector3.new(1.4, 0, 0))
		end)

		t.it("rejects other lengths, NaN and infinities", function()
			local validator = Schema.unitVector()
			rejects(validator, Vector3.new(2, 0, 0), "unit vector")
			rejects(validator, Vector3.zero, "unit vector")
			rejects(validator, Vector3.new(NAN, 1, 0), "finite")
			rejects(validator, Vector3.new(INF, 0, 0), "finite")
			rejects(validator, "up", "expected Vector3")
		end)
	end)

	t.describe("string", function()
		t.it("accepts strings within the default NetworkConfig.MaxStringLength", function()
			local validator = Schema.string()
			accepts(validator, "")
			accepts(validator, string.rep("a", NetworkConfig.MaxStringLength))
			rejects(validator, string.rep("a", NetworkConfig.MaxStringLength + 1), "longer than")
		end)

		t.it("applies maxLength and minLength in bytes", function()
			local validator = Schema.string({ maxLength = 4, minLength = 2 })
			accepts(validator, "ab")
			accepts(validator, "abcd")
			rejects(validator, "a", "shorter than 2")
			rejects(validator, "abcde", "longer than 4")
			rejects(validator, "ééé", "longer than 4") -- 6 bytes
		end)

		t.it("restricts values with oneOf", function()
			local validator = Schema.string({ oneOf = { "Create", "Leave" } })
			accepts(validator, "Create")
			rejects(validator, "create", "must be one of: Create, Leave")
			rejects(validator, "", "must be one of")
		end)

		t.it("rejects invalid UTF-8 and non-strings", function()
			local validator = Schema.string()
			rejects(validator, "\255\254", "invalid UTF-8")
			rejects(validator, 5, "expected string, got number")
			rejects(validator, nil, "got nil")
		end)

		t.it("validates its options when built", function()
			t.expect(function()
				Schema.string({ oneOf = {} })
			end).toThrow("oneOf must be a non-empty array")
			t.expect(function()
				Schema.string({ oneOf = { "a", 5 :: any } })
			end).toThrow("oneOf must be a non-empty array of strings")
			t.expect(function()
				Schema.string({ maxLength = -1 })
			end).toThrow("maxLength must be a finite number >= 0")
		end)
	end)

	t.describe("boolean, optional and buffer", function()
		t.it("accepts only booleans", function()
			local validator = Schema.boolean()
			accepts(validator, true)
			accepts(validator, false)
			rejects(validator, nil, "expected boolean")
			rejects(validator, 1, "expected boolean")
			rejects(validator, "true", "expected boolean")
		end)

		t.it("optional allows nil and otherwise defers to the inner validator", function()
			local validator = Schema.optional(Schema.number({ max = 1 }))
			accepts(validator, nil)
			accepts(validator, 0.5)
			rejects(validator, 2, "must be <= 1")
			rejects(validator, NAN, "NaN")
			t.expect(function()
				Schema.optional(nil :: any)
			end).toThrow("expected a validator function")
		end)

		t.it("accepts buffers up to maxLength", function()
			local validator = Schema.buffer({ maxLength = 8 })
			accepts(validator, buffer.create(0))
			accepts(validator, buffer.create(8))
			rejects(validator, buffer.create(9), "buffer longer than 8 bytes")
			rejects(validator, "12345678", "expected buffer, got string")
		end)

		t.it("requires maxLength for buffers", function()
			t.expect(function()
				Schema.buffer(nil :: any)
			end).toThrow("options with maxLength are required")
			t.expect(function()
				Schema.buffer({} :: any)
			end).toThrow("maxLength must be a finite number >= 0")
		end)
	end)

	t.describe("array", function()
		t.it("accepts proper sequences of valid elements", function()
			local validator = Schema.array(Schema.number(), { maxLength = 4 })
			accepts(validator, {})
			accepts(validator, { 1, 2, 3, 4 })
		end)

		t.it("rejects oversized arrays without walking all of them", function()
			local validator = Schema.array(Schema.number(), { maxLength = 4 })
			rejects(validator, { 1, 2, 3, 4, 5 }, "more than 4 elements")
			local huge = table.create(100000, 1)
			local started = os.clock()
			rejects(validator, huge, "more than 4 elements")
			t.expect(os.clock() - started).toBeLessThan(0.05)
		end)

		t.it("rejects holes, non-integer keys and string keys", function()
			local validator = Schema.array(Schema.number(), { maxLength = 10 })
			rejects(validator, { [1] = 1, [3] = 3 }, "holes")
			rejects(validator, { [1] = 1, [1.5] = 2 } :: any, "integer keys")
			rejects(validator, { 1, 2, x = 3 } :: any, "integer keys")
			rejects(validator, { [0] = 1 }, "integer keys")
			rejects(validator, { [1000000] = 1 }, "holes")
		end)

		t.it("reports the failing element's index", function()
			local validator = Schema.array(Schema.number(), { maxLength = 10 })
			rejects(validator, { 1, 2, NAN }, "[3]: NaN")
		end)

		t.it("applies minLength and requires maxLength", function()
			rejects(Schema.array(Schema.boolean(), { maxLength = 3, minLength = 2 }), { true }, "fewer than 2")
			t.expect(function()
				Schema.array(Schema.boolean(), nil :: any)
			end).toThrow("options with maxLength are required")
			t.expect(function()
				Schema.array(nil :: any, { maxLength = 1 })
			end).toThrow("expected a validator function")
		end)
	end)

	t.describe("table", function()
		local fire = Schema.table({
			Seq = Schema.number({ min = 0, integer = true }),
			WeaponId = Schema.string({ maxLength = 32 }),
			Origin = Schema.vector3({ maxMagnitude = 20000 }),
			Direction = Schema.unitVector(),
			Charge = Schema.optional(Schema.number({ min = 0, max = 1 })),
		})

		local function validFire(): { [string]: any }
			return {
				Seq = 12,
				WeaponId = "InkAK",
				Origin = Vector3.new(10, 5, -3),
				Direction = Vector3.new(0, 0, -1),
			}
		end

		t.it("accepts a valid payload with or without optional fields", function()
			accepts(fire, validFire())
			local withCharge = validFire()
			withCharge.Charge = 0.5
			accepts(fire, withCharge)
		end)

		t.it("names the failing field", function()
			local payload = validFire()
			payload.Direction = Vector3.new(0, 3, 0)
			rejects(fire, payload, "Direction: expected a unit vector")
			payload = validFire()
			payload.Seq = 1.5
			rejects(fire, payload, "Seq: expected an integer")
			payload = validFire()
			payload.Charge = 2
			rejects(fire, payload, "Charge: must be <= 1")
		end)

		t.it("rejects NaN and infinity in any numeric field", function()
			for _, field in { "Seq" } do
				for _, value in { NAN, INF, -INF } do
					local payload = validFire()
					payload[field] = value
					rejects(fire, payload, field .. ":")
				end
			end
			for _, field in { "Origin", "Direction" } do
				for _, value in { Vector3.new(NAN, 0, 0), Vector3.new(0, INF, 0), Vector3.new(0, 0, -INF) } do
					local payload = validFire()
					payload[field] = value
					rejects(fire, payload, field .. ": components must be finite")
				end
			end
			local payload = validFire()
			payload.Charge = NAN
			rejects(fire, payload, "Charge: NaN")
		end)

		t.it("reports missing required fields", function()
			local payload = validFire()
			payload.WeaponId = nil
			rejects(fire, payload, "WeaponId: required")
		end)

		t.it("rejects unknown fields and non-string keys by default", function()
			local payload = validFire()
			payload.Extra = true
			rejects(fire, payload, "unexpected field")
			local withIndex = validFire() :: any
			withIndex[1] = "array part"
			rejects(fire, withIndex, "unexpected non-string key")
			local open = Schema.table({ A = Schema.number() }, { allowExtra = true })
			accepts(open, { A = 1, B = "ignored" })
		end)

		t.it("rejects every junk value in place of the table or a field", function()
			for _, junk in JUNK do
				if type(junk) ~= "table" then
					rejects(fire, junk, "expected table")
				end
				local payload = validFire()
				payload.Seq = junk
				rejects(fire, payload, "Seq:")
			end
		end)

		t.it("builds nested paths", function()
			local lobby = Schema.table({
				Settings = Schema.table({
					ModeId = Schema.string({ maxLength = 16 }),
					Teams = Schema.array(Schema.table({ Id = Schema.number({ integer = true }) }), { maxLength = 4 }),
				}),
			})
			accepts(lobby, { Settings = { ModeId = "TurfWar", Teams = { { Id = 1 }, { Id = 2 } } } })
			rejects(lobby, { Settings = { ModeId = "TurfWar", Teams = { { Id = 1 }, { Id = 1.5 } } } }, "Settings.Teams[2].Id:")
			rejects(lobby, { Settings = { ModeId = string.rep("x", 17), Teams = {} } }, "Settings.ModeId: longer than 16")
			rejects(lobby, { Settings = 5 }, "Settings: expected table, got number")
		end)

		t.it("nests hand-written validators and contains their errors", function()
			local even = function(value: any): (boolean, string?)
				if type(value) == "number" and value % 2 == 0 then
					return true
				end
				return false, "must be even"
			end
			local throws = function(_value: any): (boolean, string?)
				error("validator bug")
			end
			local validator = Schema.table({ N = even, M = Schema.optional(throws) })
			accepts(validator, { N = 2 })
			rejects(validator, { N = 3 }, "N: must be even")
			rejects(validator, { N = 2, M = 1 }, "M: validator error")
		end)

		t.it("validates its shape when built", function()
			t.expect(function()
				Schema.table(nil :: any)
			end).toThrow("shape must be a table")
			t.expect(function()
				Schema.table({ A = 5 } :: any)
			end).toThrow('field "A" needs a validator function')
		end)
	end)

	t.describe("builder errors", function()
		t.it("point at the code that built the schema", function()
			local builders: { () -> ...any } = {
				function()
					return Schema.number(5 :: any)
				end,
				function()
					return Schema.vector3({ maxMagnitude = -1 })
				end,
				function()
					return Schema.string({ minLength = 0 / 0 })
				end,
				function()
					return Schema.optional(5 :: any)
				end,
				function()
					return Schema.buffer({ maxLength = -1 })
				end,
				function()
					return Schema.array(Schema.number(), { maxLength = math.huge })
				end,
				function()
					return Schema.table({}, 5 :: any)
				end,
			}
			for _, build in builders do
				local ok, err = pcall(build)
				t.expect(ok).toBe(false)
				t.expect(tostring(err)).toContain("Schema.spec")
			end
		end)
	end)

	t.describe("robustness", function()
		t.it("never throws on hostile input", function()
			local validators: { Schema.Validator } = {
				Schema.number({ min = 0, max = 1, integer = true }),
				Schema.vector3(),
				Schema.unitVector(),
				Schema.string({ oneOf = { "A" } }),
				Schema.boolean(),
				Schema.optional(Schema.number()),
				Schema.buffer({ maxLength = 2 }),
				Schema.array(Schema.number(), { maxLength = 2 }),
				Schema.table({ A = Schema.number() }),
			}
			for _, validator in validators do
				for _, junk in JUNK do
					t.expect(function()
						validator(junk)
					end).never.toThrow()
				end
				t.expect(function()
					validator(nil)
				end).never.toThrow()
			end
		end)
	end)
end
