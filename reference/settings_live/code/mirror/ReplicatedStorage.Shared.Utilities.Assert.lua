--!strict
--[[
	Assert — boundary checks that raise clear errors pointing at the CALLER (error level 2).

	Owner: Chat 01. Contract: Documentation/CONTRACTS.md §2 (Assert).

		function TurfGridService:ApplySplat(position: Vector3, radius: number)
			Assert.vector3(position, "TurfGridService:ApplySplat: position", 100000)
			Assert.range(radius, 0.1, 64, "TurfGridService:ApplySplat: radius")
			...

	Messages read "<label> must be ... (got <value>)". Numbers must be finite everywhere (NaN and
	+/-inf are rejected by finite, range and vector3). finite/range/vector3 return the checked value.
	For hostile client payloads prefer Schema (it reports instead of raising).
]]

local Assert = {}

-- Short, safe description of any value for error messages.
local function describe(value: any): string
	local kind = typeof(value)
	if kind == "number" then
		return tostring(value)
	elseif kind == "string" then
		if #value > 40 then
			return string.format("%q...", string.sub(value, 1, 40))
		end
		return string.format("%q", value)
	elseif kind == "boolean" or kind == "nil" then
		return tostring(value)
	elseif kind == "Vector3" then
		return string.format("Vector3(%s, %s, %s)", tostring(value.X), tostring(value.Y), tostring(value.Z))
	end
	return kind
end

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- Raises `message` (default "assertion failed") unless `condition` is truthy.
function Assert.that(condition: any, message: string?)
	if not condition then
		error(message or "assertion failed", 2)
	end
end

-- Raises unless typeof(value) == typeName ("number", "string", "Vector3", "Instance", ...).
function Assert.type(value: any, typeName: string, label: string): any
	if typeof(value) ~= typeName then
		error(string.format("%s must be a %s (got %s)", label, typeName, describe(value)), 2)
	end
	return value
end

-- Raises unless value is a number that is not NaN or +/-inf. Returns it.
function Assert.finite(value: any, label: string): number
	if not isFinite(value) then
		error(string.format("%s must be a finite number (got %s)", label, describe(value)), 2)
	end
	return value
end

-- Raises unless value is a finite number within [min, max] (inclusive). Returns it.
function Assert.range(value: any, min: number, max: number, label: string): number
	if not isFinite(value) then
		error(string.format("%s must be a finite number (got %s)", label, describe(value)), 2)
	end
	if value < min or value > max then
		local bounds = string.format("[%s, %s]", tostring(min), tostring(max))
		error(string.format("%s must be within %s (got %s)", label, bounds, describe(value)), 2)
	end
	return value
end

-- Raises unless value is a Vector3 with finite components (and |value| <= maxMagnitude). Returns it.
function Assert.vector3(value: any, label: string, maxMagnitude: number?): Vector3
	if typeof(value) ~= "Vector3" then
		error(string.format("%s must be a Vector3 (got %s)", label, describe(value)), 2)
	end
	if not (isFinite(value.X) and isFinite(value.Y) and isFinite(value.Z)) then
		error(string.format("%s must have finite components (got %s)", label, describe(value)), 2)
	end
	if maxMagnitude ~= nil and value.Magnitude > maxMagnitude then
		error(
			string.format("%s magnitude must be <= %s (got %s)", label, tostring(maxMagnitude), tostring(value.Magnitude)),
			2
		)
	end
	return value
end

return Assert
