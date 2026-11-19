--!strict
--[[
	Schema — declarative validators for client payloads (Net.Server.SetValidator).

	Owner: Chat 01. Contract: Documentation/CONTRACTS.md §3.

		local validateFire = Schema.table({
			Seq = Schema.number({ min = 0, integer = true }),
			WeaponId = Schema.string({ maxLength = 32 }),
			Origin = Schema.vector3({ maxMagnitude = 20000 }),
			Direction = Schema.unitVector(),
			ClientTime = Schema.number({ min = 0 }),
			Charge = Schema.optional(Schema.number({ min = 0, max = 1 })),
			Variant = Schema.optional(Schema.string({ oneOf = { "Flick", "Roll" } })),
		})
		Net.Server.SetValidator("RequestWeaponFire", validateFire)
		validateFire(payload) --> true | false, "Direction: expected a unit vector (magnitude 3.2)"

	A validator is `(value: any) -> (boolean, string?)`. Validators never throw on any input and
	never yield; a failure returns false and "<path>: <reason>" (path like "Settings.ModeId" or
	"Items[3]"; empty for the root). Rules:
	* Every number check (numbers, vector components, unit vectors) rejects NaN and +/-inf.
	* Tables are closed by default: every key must be a declared string field; unknown and
	  non-string keys are rejected ({ allowExtra = true } ignores undeclared keys instead). A missing
	  field fails with "required" unless it is Schema.optional.
	* Strings are measured in bytes, default to NetworkConfig.MaxStringLength and must be valid UTF-8.
	* Vector3s default to |v| <= NetworkConfig.MaxVectorMagnitude.
	* Arrays and buffers MUST declare maxLength (a hostile client could otherwise send huge ones).
	  Arrays must be proper sequences (keys 1..n, no holes, no extra keys).
	* Any plain function with the validator signature can be nested (its reason gets the path).
	Builder arguments are checked when the schema is built and raise on misuse.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)

export type Validator = (value: any) -> (boolean, string?)

export type NumberOptions = { min: number?, max: number?, integer: boolean? }
export type VectorOptions = { maxMagnitude: number? }
export type UnitVectorOptions = { tolerance: number? }
export type StringOptions = { maxLength: number?, minLength: number?, oneOf: { string }? }
export type BufferOptions = { maxLength: number }
export type ArrayOptions = { maxLength: number, minLength: number? }
export type TableOptions = { allowExtra: boolean? }

-- Internal checker: validates `value` found at `path` (dotted/indexed, "" for the root).
type Check = (value: any, path: string) -> (boolean, string?)

-- Default |magnitude - 1| accepted by unitVector (the server renormalises directions anyway).
local DEFAULT_UNIT_TOLERANCE = 0.01
local MAX_DESCRIBED_STRING = 24

local Schema = {}

-- Checkers of validators built here (so nested paths compose), and which validators are optional.
local checkers: { [Validator]: Check } = setmetatable({}, { __mode = "k" }) :: any
local optionals: { [Validator]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function describe(value: any): string
	local kind = typeof(value)
	if kind == "number" then
		return tostring(value)
	elseif kind == "string" then
		if #value > MAX_DESCRIBED_STRING then
			return string.format("%q...", string.sub(value, 1, MAX_DESCRIBED_STRING))
		end
		return string.format("%q", value)
	end
	return kind
end

local function fail(path: string, message: string): (boolean, string?)
	if path == "" then
		return false, message
	end
	return false, path .. ": " .. message
end

local function join(path: string, key: string): string
	return if path == "" then key else path .. "." .. key
end

local function build(check: Check): Validator
	local function validator(value: any): (boolean, string?)
		return check(value, "")
	end
	checkers[validator] = check
	return validator
end

-- Runs any validator (built here or hand-written) with a path for its failure reason.
local function run(validator: Validator, value: any, path: string): (boolean, string?)
	local check = checkers[validator]
	if check ~= nil then
		return check(value, path)
	end
	local ok, valid, reason = pcall(validator, value)
	if not ok then
		return fail(path, "validator error: " .. tostring(valid))
	end
	if valid == true then
		return true, nil
	end
	return fail(path, if type(reason) == "string" then reason else "invalid")
end

--[[
	Builder argument checks RETURN the problem; each builder raises with error(problem, 2) itself,
	because error levels counted through small local helpers are unreliable once they are inlined.
]]
local function validatorProblem(value: any, fnName: string): string?
	if type(value) ~= "function" then
		return string.format("Schema.%s: expected a validator function (got %s)", fnName, typeof(value))
	end
	return nil
end

local function optionsProblem(options: any, fnName: string): string?
	if options ~= nil and type(options) ~= "table" then
		return string.format("Schema.%s: options must be a table (got %s)", fnName, typeof(options))
	end
	return nil
end

local function boundProblem(value: any, fnName: string, name: string, required: boolean): string?
	if value == nil and not required then
		return nil
	end
	if not isFinite(value) or value < 0 then
		return string.format("Schema.%s: %s must be a finite number >= 0 (got %s)", fnName, name, tostring(value))
	end
	return nil
end

--[[
	A finite number (never NaN or +/-inf). Options: min, max (inclusive), integer.
]]
function Schema.number(options: NumberOptions?): Validator
	local problem = optionsProblem(options, "number")
	if problem ~= nil then
		error(problem, 2)
	end
	local opts: NumberOptions = options or {}
	local min, max, integer = opts.min, opts.max, opts.integer == true
	if min ~= nil and not isFinite(min) then
		error("Schema.number: min must be a finite number", 2)
	end
	if max ~= nil and not isFinite(max) then
		error("Schema.number: max must be a finite number", 2)
	end
	if min ~= nil and max ~= nil and min > max then
		error("Schema.number: min must be <= max", 2)
	end
	return build(function(value: any, path: string): (boolean, string?)
		if type(value) ~= "number" then
			return fail(path, "expected number, got " .. typeof(value))
		end
		if value ~= value then
			return fail(path, "NaN is not allowed")
		end
		if value == math.huge or value == -math.huge then
			return fail(path, "infinity is not allowed")
		end
		if integer and math.floor(value) ~= value then
			return fail(path, "expected an integer, got " .. tostring(value))
		end
		if min ~= nil and value < min then
			return fail(path, string.format("must be >= %s (got %s)", tostring(min), tostring(value)))
		end
		if max ~= nil and value > max then
			return fail(path, string.format("must be <= %s (got %s)", tostring(max), tostring(value)))
		end
		return true, nil
	end)
end

local function checkVectorComponents(value: any, path: string): (boolean, string?)
	if typeof(value) ~= "Vector3" then
		return fail(path, "expected Vector3, got " .. typeof(value))
	end
	if not (isFinite(value.X) and isFinite(value.Y) and isFinite(value.Z)) then
		return fail(path, "components must be finite (no NaN or infinity)")
	end
	return true, nil
end

--[[
	A Vector3 with finite components and |v| <= maxMagnitude (default
	NetworkConfig.MaxVectorMagnitude).
]]
function Schema.vector3(options: VectorOptions?): Validator
	local problem = optionsProblem(options, "vector3")
	local opts: VectorOptions = if problem == nil and options ~= nil then options else {}
	problem = problem or boundProblem(opts.maxMagnitude, "vector3", "maxMagnitude", false)
	if problem ~= nil then
		error(problem, 2)
	end
	local maxMagnitude = opts.maxMagnitude or NetworkConfig.MaxVectorMagnitude
	return build(function(value: any, path: string): (boolean, string?)
		local ok, reason = checkVectorComponents(value, path)
		if not ok then
			return false, reason
		end
		local magnitude = value.Magnitude
		if magnitude > maxMagnitude then
			return fail(path, string.format("magnitude %.4g exceeds %s", magnitude, tostring(maxMagnitude)))
		end
		return true, nil
	end)
end

--[[
	A finite Vector3 of length 1 (+/- tolerance, default 0.01).
]]
function Schema.unitVector(options: UnitVectorOptions?): Validator
	local problem = optionsProblem(options, "unitVector")
	local opts: UnitVectorOptions = if problem == nil and options ~= nil then options else {}
	problem = problem or boundProblem(opts.tolerance, "unitVector", "tolerance", false)
	if problem ~= nil then
		error(problem, 2)
	end
	local tolerance = opts.tolerance or DEFAULT_UNIT_TOLERANCE
	return build(function(value: any, path: string): (boolean, string?)
		local ok, reason = checkVectorComponents(value, path)
		if not ok then
			return false, reason
		end
		local magnitude = value.Magnitude
		if math.abs(magnitude - 1) > tolerance then
			return fail(path, string.format("expected a unit vector (magnitude %.4g)", magnitude))
		end
		return true, nil
	end)
end

--[[
	A valid UTF-8 string of at most maxLength bytes (default NetworkConfig.MaxStringLength) and at
	least minLength bytes (default 0). oneOf restricts it to an exact set of values.
]]
function Schema.string(options: StringOptions?): Validator
	local problem = optionsProblem(options, "string")
	local opts: StringOptions = if problem == nil and options ~= nil then options else {}
	problem = problem
		or boundProblem(opts.maxLength, "string", "maxLength", false)
		or boundProblem(opts.minLength, "string", "minLength", false)
	if problem ~= nil then
		error(problem, 2)
	end
	local maxLength = opts.maxLength or NetworkConfig.MaxStringLength
	local minLength = opts.minLength or 0
	local allowed: { [string]: boolean }? = nil
	local allowedText = ""
	if opts.oneOf ~= nil then
		if type(opts.oneOf) ~= "table" or #opts.oneOf == 0 then
			error("Schema.string: oneOf must be a non-empty array of strings", 2)
		end
		local set: { [string]: boolean } = {}
		for _, item in opts.oneOf do
			if type(item) ~= "string" then
				error("Schema.string: oneOf must be a non-empty array of strings", 2)
			end
			set[item] = true
		end
		allowed = set
		allowedText = table.concat(opts.oneOf, ", ")
	end
	return build(function(value: any, path: string): (boolean, string?)
		if type(value) ~= "string" then
			return fail(path, "expected string, got " .. typeof(value))
		end
		local length = #value
		if length > maxLength then
			return fail(path, string.format("longer than %d bytes (%d)", maxLength, length))
		end
		if length < minLength then
			return fail(path, string.format("shorter than %d bytes (%d)", minLength, length))
		end
		if utf8.len(value) == nil then
			return fail(path, "invalid UTF-8")
		end
		if allowed ~= nil and not allowed[value] then
			return fail(path, string.format("must be one of: %s (got %s)", allowedText, describe(value)))
		end
		return true, nil
	end)
end

-- true or false.
function Schema.boolean(): Validator
	return build(function(value: any, path: string): (boolean, string?)
		if type(value) ~= "boolean" then
			return fail(path, "expected boolean, got " .. typeof(value))
		end
		return true, nil
	end)
end

-- nil, or a value accepted by `validator`.
function Schema.optional(validator: Validator): Validator
	local problem = validatorProblem(validator, "optional")
	if problem ~= nil then
		error(problem, 2)
	end
	local result = build(function(value: any, path: string): (boolean, string?)
		if value == nil then
			return true, nil
		end
		return run(validator, value, path)
	end)
	optionals[result] = true
	return result
end

-- A buffer of at most maxLength bytes (required).
function Schema.buffer(options: BufferOptions): Validator
	if type(options) ~= "table" then
		error("Schema.buffer: options with maxLength are required", 2)
	end
	local problem = boundProblem(options.maxLength, "buffer", "maxLength", true)
	if problem ~= nil then
		error(problem, 2)
	end
	local maxLength = options.maxLength
	return build(function(value: any, path: string): (boolean, string?)
		if typeof(value) ~= "buffer" then
			return fail(path, "expected buffer, got " .. typeof(value))
		end
		local length = buffer.len(value)
		if length > maxLength then
			return fail(path, string.format("buffer longer than %d bytes (%d)", maxLength, length))
		end
		return true, nil
	end)
end

--[[
	A sequence (keys exactly 1..n, n <= maxLength, n >= minLength) whose every element passes
	`element`. maxLength is required.
]]
function Schema.array(element: Validator, options: ArrayOptions): Validator
	local problem = validatorProblem(element, "array")
	if problem ~= nil then
		error(problem, 2)
	end
	if type(options) ~= "table" then
		error("Schema.array: options with maxLength are required", 2)
	end
	problem = boundProblem(options.maxLength, "array", "maxLength", true)
		or boundProblem(options.minLength, "array", "minLength", false)
	if problem ~= nil then
		error(problem, 2)
	end
	local maxLength = options.maxLength
	local minLength = options.minLength or 0
	return build(function(value: any, path: string): (boolean, string?)
		if type(value) ~= "table" then
			return fail(path, "expected array, got " .. typeof(value))
		end
		local count = 0
		local highest = 0
		for key in value do
			count += 1
			if count > maxLength then
				return fail(path, string.format("more than %d elements", maxLength))
			end
			if type(key) ~= "number" or key < 1 or math.floor(key) ~= key then
				return fail(path, "arrays may only have integer keys 1..n (found " .. describe(key) .. ")")
			end
			if key > highest then
				highest = key
			end
		end
		if highest ~= count then
			return fail(path, "array has holes")
		end
		if count < minLength then
			return fail(path, string.format("fewer than %d elements (%d)", minLength, count))
		end
		for index = 1, count do
			local ok, reason = run(element, value[index], path .. "[" .. index .. "]")
			if not ok then
				return false, reason
			end
		end
		return true, nil
	end)
end

--[[
	A table with the given string fields. Closed by default: undeclared or non-string keys are
	rejected unless options.allowExtra. Missing fields fail unless wrapped in Schema.optional.
]]
function Schema.table(shape: { [string]: Validator }, options: TableOptions?): Validator
	if type(shape) ~= "table" then
		error("Schema.table: shape must be a table of field validators", 2)
	end
	local problem = optionsProblem(options, "table")
	if problem ~= nil then
		error(problem, 2)
	end
	local allowExtra = options ~= nil and options.allowExtra == true
	local fieldNames: { string } = {}
	for name, validator in shape do
		if type(name) ~= "string" then
			error("Schema.table: field names must be strings", 2)
		end
		if type(validator) ~= "function" then
			error(string.format("Schema.table: field %q needs a validator function (got %s)", name, typeof(validator)), 2)
		end
		table.insert(fieldNames, name)
	end
	table.sort(fieldNames)
	return build(function(value: any, path: string): (boolean, string?)
		if type(value) ~= "table" then
			return fail(path, "expected table, got " .. typeof(value))
		end
		if not allowExtra then
			for key in value do
				if type(key) ~= "string" then
					return fail(path, "unexpected non-string key " .. describe(key))
				end
				if shape[key] == nil then
					return fail(path, "unexpected field " .. describe(key))
				end
			end
		end
		for _, name in fieldNames do
			local validator = shape[name]
			local fieldValue = value[name]
			local fieldPath = join(path, name)
			if fieldValue == nil and not optionals[validator] then
				local check = checkers[validator]
				if check ~= nil then
					return fail(fieldPath, "required")
				end
			end
			local ok, reason = run(validator, fieldValue, fieldPath)
			if not ok then
				return false, reason
			end
		end
		return true, nil
	end)
end

return Schema
