--!strict
--[[
	Format — pure text formatting shared by HUD view models.
]]

local Format = {}

-- 1022 -> "1,022"; 1234567 -> "1,234,567"; fractions are truncated toward zero.
function Format.thousands(value: number): string
	if value ~= value or value == math.huge or value == -math.huge then
		return "0"
	end
	local negative = value < 0
	local whole = if negative then math.ceil(value) else math.floor(value)
	local digits = tostring(math.abs(whole))
	local groups = {}
	local first = #digits % 3
	if first > 0 then
		table.insert(groups, string.sub(digits, 1, first))
	end
	for index = first + 1, #digits, 3 do
		table.insert(groups, string.sub(digits, index, index + 2))
	end
	local text = table.concat(groups, ",")
	if negative and whole ~= 0 then
		return "-" .. text
	end
	return text
end

-- 1270 -> "+1,270"; -5 -> "-5".
function Format.signed(value: number): string
	if value >= 0 then
		return "+" .. Format.thousands(value)
	end
	return Format.thousands(value)
end

-- 0.482 -> "48.2%" (decimals default 1).
function Format.percent(fraction: number, decimals: number?): string
	local places = decimals or 1
	if fraction ~= fraction then
		fraction = 0
	end
	return string.format("%." .. tostring(places) .. "f%%", fraction * 100)
end

-- Upper-cases for display labels ("Ink Sniper" -> "GLINT CHARGER").
function Format.caps(text: string): string
	return string.upper(text)
end

return Format
