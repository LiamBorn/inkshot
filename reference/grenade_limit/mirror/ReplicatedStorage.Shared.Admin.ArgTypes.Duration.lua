--!strict
--[[
	ArgType Duration: how long (bans).
	Owner: shared helper, admin panel 2026-10-08. CONTRACT.md §5.

	Typed / suggested: 10m, 1h, 1d, 7d, 30d, forever (also "<n><unit>" with s, m, h, d, w and their words,
	e.g. "2h", "3 days"; "permanent" = forever). Wire: whole seconds, -1 = forever. Parsed: the seconds.
	Options: Min (default 60 s), Max (default 365 days), Forever (default true; false refuses -1),
	Presets (tokens, default the six above).
	Parse refuses non-integers, 0 and other negatives, values outside Min..Max, and -1 when Forever = false.
]]

local Support = require(script.Parent.Support)

local MINUTE, HOUR, DAY, WEEK = 60, 3600, 86400, 604800
local DEFAULT_MIN, DEFAULT_MAX = MINUTE, 365 * DAY
local DEFAULT_PRESETS = { "10m", "1h", "1d", "7d", "30d", "forever" }
local FOREVER_WORDS: { [string]: boolean } = { forever = true, perm = true, permanent = true, never = true }
local UNITS: { [string]: number } = {
	s = 1, sec = 1, secs = 1, second = 1, seconds = 1,
	m = MINUTE, min = MINUTE, mins = MINUTE, minute = MINUTE, minutes = MINUTE,
	h = HOUR, hr = HOUR, hrs = HOUR, hour = HOUR, hours = HOUR,
	d = DAY, day = DAY, days = DAY,
	w = WEEK, wk = WEEK, week = WEEK, weeks = WEEK,
}
local PRESET_ALIASES: { [string]: { string } } = {
	["10m"] = { "10 minutes" },
	["1h"] = { "1 hour" },
	["1d"] = { "1 day" },
	["7d"] = { "7 days", "1 week" },
	["30d"] = { "30 days", "1 month" },
	forever = { "permanent" },
}

-- "2h" / "3 days" / "forever" -> seconds (-1 = forever), or nil.
local function parseToken(text: string): number?
	local token = string.lower(Support.trim(text))
	if FOREVER_WORDS[token] then
		return -1
	end
	local digits, unit = string.match(token, "^(%d+)%s*(%a*)$")
	if digits == nil or unit == nil or #digits > 9 then
		return nil
	end
	local scale = if unit == "" then 1 else UNITS[unit]
	if scale == nil then
		return nil
	end
	return (tonumber(digits) :: number) * scale
end

-- Seconds -> the shortest exact token ("forever", "7d", "90m", "45s").
local function describe(seconds: number): string
	if seconds == -1 then
		return "forever"
	end
	for _, unit in { { DAY, "d" }, { HOUR, "h" }, { MINUTE, "m" } } do
		local size = unit[1] :: number
		if seconds % size == 0 then
			return string.format("%d%s", seconds // size, unit[2] :: string)
		end
	end
	return string.format("%ds", seconds)
end

local function check(seconds: number, options: { [string]: any }): (boolean, string?)
	if seconds == -1 then
		if options.Forever == false then
			return false, "Pick a duration; forever isn't allowed here"
		end
		return true, nil
	end
	local min = if Support.isInteger(options.Min) then options.Min else DEFAULT_MIN
	local max = if Support.isInteger(options.Max) then options.Max else DEFAULT_MAX
	if seconds < min or seconds > max then
		return false, string.format("Pick a duration from %s to %s", describe(min), describe(max))
	end
	return true, nil
end

local Duration: Support.ArgType = {
	Prompt = "duration",
	Rest = false,
	Suggest = function(text: string, def: any, _env: any): { Support.Row }
		local options = Support.options(def)
		local rows: { Support.Row } = {}
		local presets = if type(options.Presets) == "table" then options.Presets else DEFAULT_PRESETS
		local presetSeconds: { [number]: boolean } = {}
		for _, token in presets do
			local seconds = if type(token) == "string" then parseToken(token) else nil
			if seconds ~= nil then
				presetSeconds[seconds] = true
			end
		end
		local typed = if type(text) == "string" and Support.trim(text) ~= "" then parseToken(text) else nil
		if typed ~= nil and not presetSeconds[typed] then
			local ok, why = check(typed, options)
			table.insert(rows, {
				Label = describe(typed),
				Value = describe(typed),
				Aliases = { Support.trim(text) },
				Dim = if ok then nil else true,
				Reason = why,
			})
		end
		for _, token in presets do
			local seconds = if type(token) == "string" then parseToken(token) else nil
			if seconds ~= nil and check(seconds, options) then
				local label = describe(seconds)
				table.insert(rows, { Label = label, Value = label, Aliases = PRESET_ALIASES[label] or {} })
			end
		end
		return rows
	end,
	Encode = function(value: any, _def: any, _slots: number?): (any, string?)
		local seconds: number? = nil
		if type(value) == "string" then
			seconds = parseToken(value)
		elseif Support.isInteger(value) then
			seconds = value
		end
		if seconds == nil or (seconds <= 0 and seconds ~= -1) then
			return nil, "Pick a duration (10m, 1h, 1d, 7d, 30d or forever)"
		end
		return seconds
	end,
	Parse = function(raw: any, def: any, _env: any): (boolean, any)
		if not Support.isInteger(raw) or (raw <= 0 and raw ~= -1) then
			return false, "Pick a duration (10m, 1h, 1d, 7d, 30d or forever)"
		end
		local ok, why = check(raw, Support.options(def))
		if not ok then
			return false, why
		end
		return true, raw
	end,
}

return table.freeze(Duration)
