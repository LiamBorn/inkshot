--!strict
--[[
	Payload field checks shared by the social services. Every client payload is hostile: these
	helpers only answer "is this value exactly the shape we accept", they never coerce.
	Owner: Chat 21.
]]

local Validate = {}

local MAX_SAFE_INTEGER = 2 ^ 53

function Validate.isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function Validate.isInteger(value: any): boolean
	return Validate.isFiniteNumber(value) and value % 1 == 0 and math.abs(value) <= MAX_SAFE_INTEGER
end

-- Roblox UserIds are positive online; Studio test servers use negative ids (-1, -2, ...). 0 never.
function Validate.isUserId(value: any): boolean
	return Validate.isInteger(value) and value ~= 0
end

-- Identifier strings: 1..maxLength characters from [A-Za-z0-9_-].
function Validate.isId(value: any, maxLength: number): boolean
	if type(value) ~= "string" then
		return false
	end
	local length = #value
	return length >= 1 and length <= maxLength and string.find(value, "^[%w_%-]+$") ~= nil
end

function Validate.isOneOf(value: any, allowed: { string }): boolean
	return type(value) == "string" and table.find(allowed, value) ~= nil
end

function Validate.isBoolean(value: any): boolean
	return type(value) == "boolean"
end

--[[
	Counts the keys of a table, stopping early: returns nil when there are more than `limit` keys
	(so a hostile payload with a million keys costs at most `limit` iterations).
]]
function Validate.countKeys(value: { [any]: any }, limit: number): number?
	local count = 0
	for _ in value do
		count += 1
		if count > limit then
			return nil
		end
	end
	return count
end

--[[
	True when `value` is a plain array of 0..maxLength entries (keys exactly 1..n) and every entry
	passes `check`.
]]
function Validate.isArrayOf(value: any, maxLength: number, check: (any) -> boolean): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = Validate.countKeys(value, maxLength)
	if count == nil or count ~= #value then
		return false
	end
	for index = 1, count do
		if not check(value[index]) then
			return false
		end
	end
	return true
end

return Validate
