--!strict
--[[
	ArgType Weapon: a weapon id from env.ItemCatalog (Kind = "Weapon"; Hidden ones too, listed last).
	Owner: shared helper, admin panel 2026-10-08. CONTRACT.md §5.

	Wire: the id. Parsed: the id. Whether it can be equipped (WeaponService:IsImplemented) is the
	command's check. Without env.ItemCatalog (the client may omit it) Suggest offers the typed text.
]]

local Support = require(script.Parent.Support)

local Weapon: Support.ArgType = {
	Prompt = "weapon",
	Rest = false,
	Suggest = function(text: string, _def: any, env: any): { Support.Row }
		local items = Support.items(env)
		if items == nil then
			local typed = if type(text) == "string" then Support.typedRow(text) else nil
			return if typed ~= nil then { typed } else {}
		end
		local weapons: { any } = {}
		for id, item in items do
			if type(id) == "string" and type(item) == "table" and item.Kind == "Weapon" then
				table.insert(weapons, item)
			end
		end
		Support.sortEntries(weapons)
		local rows: { Support.Row } = {}
		for _, item in weapons do
			table.insert(rows, Support.entryRow(item))
		end
		return rows
	end,
	Encode = function(value: any, _def: any, _slots: number?): (any, string?)
		local id = Support.idString(value)
		if id == nil then
			return nil, "Pick a weapon"
		end
		return id
	end,
	Parse = function(raw: any, _def: any, env: any): (boolean, any)
		if not Support.isWireString(raw) or raw == "" then
			return false, "Pick a weapon"
		end
		local items = Support.items(env)
		if items == nil then
			return false, "The item catalog isn't available"
		end
		local item = items[raw]
		if type(item) ~= "table" or item.Kind ~= "Weapon" then
			return false, "Unknown weapon"
		end
		return true, raw
	end,
}

return table.freeze(Weapon)
