--!strict
--[[
	MapInfo — reads and checks a map model's metadata attributes (Keys.MapAttributes).

	The record returned by MapInfo.read has exactly the shape of MapService:GetMapInfo
	(CONTRACTS.md §6), so MapService (Chat 09) can return it directly:
		{ Id, DisplayName, SupportedModes = { "*" } | { modeId... }, MaxPlayers, IsTestMap }
	A map supports every mode when SupportedModes is "*" (stored as { "*" }).
	Owner: Chat 16.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapConventions = require(script.Parent.MapConventions)

local MAP = Keys.MapAttributes

local MapInfo = {}

export type Info = {
	Id: string,
	DisplayName: string,
	SupportedModes: { string },
	MaxPlayers: number,
	IsTestMap: boolean,
}

export type Problem = {
	Attribute: string,
	Severity: "Error" | "Warning",
	Message: string,
}

local MAX_PLAYERS_LIMIT = 32

--[[
	Parses a SupportedModes attribute value: "*" or "ModeA, ModeB". Returns the list (or { "*" }),
	or nil and a message.
]]
function MapInfo.parseModes(value: string): ({ string }?, string?)
	if type(value) ~= "string" then
		return nil, "SupportedModes must be a string"
	end
	local trimmed = string.match(value, "^%s*(.-)%s*$") or ""
	if trimmed == MapConventions.AllModes then
		return { MapConventions.AllModes }, nil
	end
	local modes: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, token in string.split(trimmed, ",") do
		local id = string.match(token, "^%s*(.-)%s*$") or ""
		if id == "" then
			return nil, "empty mode id in the list"
		end
		if string.match(id, MapConventions.ModeIdPattern) == nil then
			return nil, string.format("mode id %q is not a valid identifier", id)
		end
		if seen[id] then
			return nil, string.format("mode id %q is listed twice", id)
		end
		seen[id] = true
		table.insert(modes, id)
	end
	return modes, nil
end

--[[
	Reads the metadata of `map`. Always returns a best-effort record plus the list of problems
	(missing or malformed attributes). Callers decide whether problems are fatal.
]]
function MapInfo.read(map: Instance): (Info, { Problem })
	if typeof(map) ~= "Instance" then
		error("MapInfo.read: map must be an Instance", 2)
	end
	local problems: { Problem } = {}
	local function problem(attribute: string, severity: "Error" | "Warning", message: string)
		table.insert(problems, { Attribute = attribute, Severity = severity, Message = message })
	end

	if string.match(map.Name, MapConventions.MapIdPattern) == nil then
		problem("Name", "Error", string.format("map name %q is not a valid MapId (letter, then letters/digits/_)", map.Name))
	end

	local displayName = map:GetAttribute(MAP.DisplayName)
	if displayName == nil then
		problem(MAP.DisplayName, "Error", "missing DisplayName attribute")
	elseif type(displayName) ~= "string" or string.match(displayName, "%S") == nil then
		problem(MAP.DisplayName, "Error", "DisplayName must be a non-empty string")
	end

	local modesValue = map:GetAttribute(MAP.SupportedModes)
	local modes: { string } = {}
	if modesValue == nil then
		problem(MAP.SupportedModes, "Error", 'missing SupportedModes attribute ("*" or a comma list of mode ids)')
	elseif type(modesValue) ~= "string" then
		problem(MAP.SupportedModes, "Error", "SupportedModes must be a string")
	else
		local parsed, why = MapInfo.parseModes(modesValue)
		if parsed then
			modes = parsed
		else
			problem(MAP.SupportedModes, "Error", "SupportedModes: " .. (why or "invalid"))
		end
	end

	local maxPlayers = map:GetAttribute(MAP.MaxPlayers)
	local players = 0
	if maxPlayers == nil then
		problem(MAP.MaxPlayers, "Error", "missing MaxPlayers attribute")
	elseif type(maxPlayers) ~= "number" or maxPlayers ~= math.floor(maxPlayers) then
		problem(MAP.MaxPlayers, "Error", "MaxPlayers must be an integer")
	elseif maxPlayers < 2 or maxPlayers > MAX_PLAYERS_LIMIT then
		problem(MAP.MaxPlayers, "Error", string.format("MaxPlayers must be between 2 and %d", MAX_PLAYERS_LIMIT))
	else
		players = maxPlayers
	end

	local isTestMap = map:GetAttribute(MAP.IsTestMap)
	if isTestMap == nil then
		problem(MAP.IsTestMap, "Warning", "missing IsTestMap attribute (treated as false)")
	elseif type(isTestMap) ~= "boolean" then
		problem(MAP.IsTestMap, "Error", "IsTestMap must be a boolean")
	end

	return {
		Id = map.Name,
		DisplayName = if type(displayName) == "string" then displayName else map.Name,
		SupportedModes = modes,
		MaxPlayers = players,
		IsTestMap = isTestMap == true,
	},
		problems
end

--[[
	True when the map lists `modeId` or supports every mode.
]]
function MapInfo.supportsMode(info: Info, modeId: string): boolean
	for _, id in info.SupportedModes do
		if id == MapConventions.AllModes or id == modeId then
			return true
		end
	end
	return false
end

--[[
	Writes the metadata attributes onto a map model (used by map builders).
]]
function MapInfo.write(map: Instance, info: { DisplayName: string, SupportedModes: string, MaxPlayers: number, IsTestMap: boolean })
	if typeof(map) ~= "Instance" or type(info) ~= "table" then
		error("MapInfo.write: expected (map: Instance, info: table)", 2)
	end
	map:SetAttribute(MAP.DisplayName, info.DisplayName)
	map:SetAttribute(MAP.SupportedModes, info.SupportedModes)
	map:SetAttribute(MAP.MaxPlayers, info.MaxPlayers)
	map:SetAttribute(MAP.IsTestMap, info.IsTestMap)
end

return MapInfo
