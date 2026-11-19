--!strict
--[[
	ArgType Number: an amount, level, count or time.
	Owner: shared helper, admin panel 2026-10-08. CONTRACT.md §5.

	Options: Min, Max (inclusive), Integer (floors before the range check), Presets ({ number }, default
	{ 100, 1000, 10000 }; {} for none). Wire: a finite number. Parsed: the number.
	Suggest: the typed number first (Dim with a Reason when out of range), then the presets in range.
	Typed text may use commas, underscores and a k / m suffix: "1,500", "2k", "1.5m".
	Parse refuses non-numbers, NaN / inf and numbers outside Min..Max.
]]

local Support = require(script.Parent.Support)

local DEFAULT_PRESETS = { 100, 1000, 10000 }
local SUFFIX: { [string]: number } = { [""] = 1, k = 1e3, m = 1e6 }

-- Thousands separators for whole numbers, %g otherwise.
local function format(value: number): string
	if value ~= math.floor(value) or math.abs(value) >= 1e15 then
		return string.format("%g", value)
	end
	local digits = string.format("%d", math.abs(value))
	local grouped = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	if string.sub(grouped, 1, 1) == "," then
		grouped = string.sub(grouped, 2)
	end
	return (if value < 0 then "-" else "") .. grouped
end

-- "1,500" / "2k" / "-3" / "1.5m" -> number, or nil.
local function parseText(text: string): number?
	local compact = string.lower((string.gsub(Support.trim(text), "[,_%s]", "")))
	local sign, body, suffix = string.match(compact, "^([%-+]?)(%d*%.?%d+)([km]?)$")
	if body == nil or suffix == nil then
		return nil
	end
	local number = tonumber(body)
	if number == nil then
		return nil
	end
	number *= SUFFIX[suffix]
	if sign == "-" then
		number = -number
	end
	return if Support.isFiniteNumber(number) then number else nil
end

local function normalize(value: number, options: { [string]: any }): number
	if options.Integer == true then
		return math.floor(value)
	end
	return value
end

local function check(value: number, options: { [string]: any }): (boolean, string?)
	local min = if Support.isFiniteNumber(options.Min) then options.Min else nil
	local max = if Support.isFiniteNumber(options.Max) then options.Max else nil
	if (min ~= nil and value < min) or (max ~= nil and value > max) then
		if min ~= nil and max ~= nil then
			return false, string.format("Pick a number from %s to %s", format(min), format(max))
		elseif min ~= nil then
			return false, string.format("Pick a number of at least %s", format(min))
		end
		return false, string.format("Pick a number of at most %s", format(max :: number))
	end
	return true, nil
end

local NumberType: Support.ArgType = {
	Prompt = "number",
	Rest = false,
	Suggest = function(text: string, def: any, _env: any): { Support.Row }
		local options = Support.options(def)
		local rows: { Support.Row } = {}
		local typed = if type(text) == "string" then parseText(text) else nil
		if typed ~= nil then
			local value = normalize(typed, options)
			local ok, why = check(value, options)
			table.insert(rows, {
				Label = format(value),
				Value = value,
				Aliases = { Support.trim(text) },
				Dim = if ok then nil else true,
				Reason = why,
			})
		end
		local presets = if type(options.Presets) == "table" then options.Presets else DEFAULT_PRESETS
		for _, preset in presets do
			if Support.isFiniteNumber(preset) and preset ~= (if typed ~= nil then normalize(typed, options) else nil) then
				local value = normalize(preset, options)
				if check(value, options) then
					table.insert(rows, { Label = format(value), Value = value, Aliases = { string.format("%.15g", value) } })
				end
			end
		end
		return rows
	end,
	Encode = function(value: any, def: any, _slots: number?): (any, string?)
		local number: number? = nil
		if type(value) == "string" then
			number = parseText(value)
		elseif Support.isFiniteNumber(value) then
			number = value
		end
		if number == nil then
			return nil, "Type a number"
		end
		return normalize(number, Support.options(def))
	end,
	Parse = function(raw: any, def: any, _env: any): (boolean, any)
		if not Support.isFiniteNumber(raw) then
			return false, "Type a number"
		end
		local options = Support.options(def)
		local value = normalize(raw, options)
		local ok, why = check(value, options)
		if not ok then
			return false, why
		end
		return true, value
	end,
}

return table.freeze(NumberType)
