--!strict
--[[
	ArgType Mode: a mode id from env.ModeCatalog.
	Owner: shared helper, admin panel 2026-10-08. CONTRACT.md §5.

	env.ModeCatalog: the Shared/Modes/ModeCatalog module (read with GetAll(true)) or a list of its entries.
	Wire: the id. Parsed: the id. Suggest: the modes in SortOrder, Hidden (test) modes last; Aliases are
	the DisplayName and ShortName. Without env.ModeCatalog: the typed text.
]]

local Support = require(script.Parent.Support)

local Mode: Support.ArgType = {
	Prompt = "mode",
	Rest = false,
	Suggest = function(text: string, _def: any, env: any): { Support.Row }
		local modes = Support.modes(env)
		if modes == nil then
			local typed = if type(text) == "string" then Support.typedRow(text) else nil
			return if typed ~= nil then { typed } else {}
		end
		local rows: { Support.Row } = {}
		for _, entry in modes do
			table.insert(rows, Support.entryRow(entry))
		end
		return rows
	end,
	Encode = function(value: any, _def: any, _slots: number?): (any, string?)
		local id = Support.idString(value)
		if id == nil then
			return nil, "Pick a mode"
		end
		return id
	end,
	Parse = function(raw: any, _def: any, env: any): (boolean, any)
		if not Support.isWireString(raw) or raw == "" then
			return false, "Pick a mode"
		end
		local modes = Support.modes(env)
		if modes == nil then
			return false, "The mode list isn't available"
		end
		for _, entry in modes do
			if entry.Id == raw then
				return true, raw
			end
		end
		return false, "Unknown mode"
	end,
}

return table.freeze(Mode)
