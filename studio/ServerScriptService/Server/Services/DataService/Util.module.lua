--!strict
--[[
	DataService/Util — persistence-specific helpers (DataStore-safe value checks and list/shape
	helpers). Generic helpers come from Shared/Utilities (TableUtil, MathUtil).
	Owner: Chat 20.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local TableUtil = require(ReplicatedStorage.Shared.Utilities.TableUtil)

local Util = {}

-- True for a finite whole number.
function Util.isInteger(value: any): boolean
	return MathUtil.isFinite(value) and math.floor(value) == value
end

-- True for a non-empty string no longer than maxLength.
function Util.isShortString(value: any, maxLength: number): boolean
	return type(value) == "string" and #value > 0 and #value <= maxLength
end

-- True when `value` is a table whose keys are exactly 1..n (an empty table counts as an array).
function Util.isArray(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for key in value do
		if type(key) ~= "number" then
			return false
		end
		count += 1
	end
	for index = 1, count do
		if value[index] == nil then
			return false
		end
	end
	return true
end

-- TableUtil.deepCopy for tables; any other value (nil, strings, ...) is returned as-is.
function Util.deepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	return TableUtil.deepCopy(value)
end

-- Structural equality of plain data.
function Util.deepEqual(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, value in a do
		if not Util.deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

-- Copies a list of unique short strings, dropping anything else. Keeps the first occurrence order.
function Util.uniqueStrings(value: any, maxLength: number, maxCount: number): { string }
	local result: { string } = {}
	if type(value) ~= "table" then
		return result
	end
	local seen: { [string]: boolean } = {}
	for _, item in ipairs(value) do
		if #result >= maxCount then
			break
		end
		if Util.isShortString(item, maxLength) and not seen[item] then
			seen[item] = true
			table.insert(result, item)
		end
	end
	return result
end

--[[
	Checks that `value` can be stored in a DataStore without silent loss: only UTF-8 strings, finite
	numbers, booleans and tables that are either arrays (1..n) or string-keyed dictionaries; no
	cycles; bounded depth. Returns (true) or (false, "path: reason").
]]
function Util.checkStorable(value: any, maxDepth: number?): (boolean, string?)
	local depthLimit = maxDepth or 32
	local visiting: { [any]: boolean } = {}
	local function check(item: any, path: string, depth: number): (boolean, string?)
		local kind = type(item)
		if kind == "boolean" then
			return true, nil
		elseif kind == "string" then
			if utf8.len(item) == nil then
				return false, path .. ": string is not valid UTF-8"
			end
			return true, nil
		elseif kind == "number" then
			if MathUtil.isFinite(item) then
				return true, nil
			end
			return false, path .. ": non-finite number"
		elseif kind ~= "table" then
			return false, path .. ": cannot store a " .. typeof(item)
		end
		if depth > depthLimit then
			return false, path .. ": nested too deeply"
		end
		if visiting[item] then
			return false, path .. ": cyclic table"
		end
		visiting[item] = true
		local isArray = Util.isArray(item)
		for key, child in item do
			if not isArray and type(key) ~= "string" then
				visiting[item] = nil
				return false, path .. ": mixed or non-string keys"
			end
			local ok, why = check(child, path .. "." .. tostring(key), depth + 1)
			if not ok then
				visiting[item] = nil
				return false, why
			end
		end
		visiting[item] = nil
		return true, nil
	end
	return check(value, "value", 0)
end

-- (audit 2026-11-12, modular) DataStore error codes that retrying cannot fix (invalid key / name / value, value too large):
-- the one list and test (ProfileManager and ItemExists use them).
-- (audit 2026-11-13, Lows: server_meta#18) + 107, 403, 509 and 511-513: the rest of the codes Roblox's "Saving correctly"
-- guidance lists as permanent (a retry only spends budget and time; 403 = Studio API access is off).
local NON_RETRYABLE = { "101:", "102:", "103:", "104:", "105:", "106:", "107:", "403:", "509:", "511:", "512:", "513:" }

function Util.isRetryable(message: string): boolean
	for _, code in NON_RETRYABLE do
		if string.find(message, code, 1, true) then
			return false
		end
	end
	return true
end

-- (audit 2026-11-13, Lows: server_meta#18) The wait after failed attempt `attempt` (1, 2, ...): baseDelay * 2^(attempt - 1),
-- capped at maxDelay, then shortened by a random part of up to `jitter` of it (`random` returns [0, 1)), so servers that
-- failed together (an outage) do not all retry at the same moments. Never above maxDelay (nor below 0); no jitter or no
-- `random` = the exact delay. ProfileManager._call and ItemExists._call use it.
function Util.retryDelay(baseDelay: number, maxDelay: number, attempt: number, jitter: number?, random: (() -> number)?): number
	local delay = math.min(baseDelay * 2 ^ (attempt - 1), maxDelay)
	if jitter ~= nil and jitter > 0 and random ~= nil then
		delay *= 1 - math.clamp(jitter * random(), 0, 1)
	end
	return delay
end

return Util
