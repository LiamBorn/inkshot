--!strict
--[[
	ArgType Map: a map id from env.MapInfo.
	Owner: shared helper, admin panel 2026-10-08. CONTRACT.md §5.

	env.MapInfo: the maps as MapService:GetMapInfo records ({ Id, DisplayName, SupportedModes, MaxPlayers,
	IsTestMap }), as a list or keyed by id. Wire: the id. Parsed: the id. Whether it supports the mode is
	the command's check (MapService:SupportsMode). Suggest: the maps, test maps last; without
	env.MapInfo (the client may not know the maps) the typed text.
]]

local Support = require(script.Parent.Support)

local Map: Support.ArgType = {
	Prompt = "map",
	Rest = false,
	Suggest = function(text: string, _def: any, env: any): { Support.Row }
		local maps = Support.maps(env)
		if maps == nil then
			local typed = if type(text) == "string" then Support.typedRow(text) else nil
			return if typed ~= nil then { typed } else {}
		end
		local rows: { Support.Row } = {}
		for _, info in maps do
			table.insert(rows, Support.entryRow(info))
		end
		return rows
	end,
	Encode = function(value: any, _def: any, _slots: number?): (any, string?)
		local id = Support.idString(value)
		if id == nil then
			return nil, "Pick a map"
		end
		return id
	end,
	Parse = function(raw: any, _def: any, env: any): (boolean, any)
		if not Support.isWireString(raw) or raw == "" then
			return false, "Pick a map"
		end
		local maps = Support.maps(env)
		if maps == nil then
			return false, "The map list isn't available"
		end
		for _, info in maps do
			if info.Id == raw then
				return true, raw
			end
		end
		return false, "Unknown map"
	end,
}

return table.freeze(Map)
