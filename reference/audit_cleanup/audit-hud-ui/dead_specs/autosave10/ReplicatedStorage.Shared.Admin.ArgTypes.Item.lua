--!strict
--[[
	ArgType Item: what `give` hands out.
	Owner: shared helper, admin panel 2026-10-08. CONTRACT.md §5.

	Wire: "coins", "xp", or an id from env.ItemCatalog: a weapon (Hidden ones too), an arsenal sub weapon,
	a cosmetic, or a skin id from ItemCatalog.Skins. Specials (and non-arsenal sub weapons) are refused:
	they unlock by level and are never stored.
	Parsed: { Kind = "Coins" | "Xp" | "Item", Id: string?, SkinId: string?, Name: string }
	  * coins / xp: Id = nil. An item: Id = its id. A skin: Id = the skin's ItemId, SkinId = the skin id
	    (InventoryService:GrantItem(player, Id, source, SkinId)). Name: a display name for result lines.
	Suggest: coins, xp, then the arsenal items in shop order, the other weapons, the skins (by item, then
	SortOrder), then the cosmetics. Label = the id (Aliases: the display name). Without env.ItemCatalog
	(the client may omit it) only coins, xp and the typed text are offered.
]]

local Support = require(script.Parent.Support)

-- The grant rule for a catalog item: (true) or (false, reason).
local function grantable(item: any): (boolean, string?)
	local kind = item.Kind
	if kind == "Cosmetic" and item.Slot == "Title" then
		return false, "Titles use the title command" -- (titles build 2026-10-12) equip + Developer rules live there
	end
	if kind == "Weapon" or kind == "Cosmetic" then
		return true, nil
	end
	if kind == "SubWeapon" and item.Arsenal ~= nil then
		return true, nil
	end
	if kind == "Special" then
		return false, "Specials unlock by level and can't be given"
	end
	return false, "That item can't be given"
end

local function itemRows(env: any): { Support.Row }?
	local items, skins = Support.items(env)
	if items == nil then
		return nil
	end
	local catalog = env.ItemCatalog
	local rows: { Support.Row } = {}
	local listed: { [string]: boolean } = {}
	local function add(id: string, name: any)
		if listed[id] then
			return
		end
		listed[id] = true
		table.insert(rows, { Label = id, Value = id, Aliases = if type(name) == "string" and name ~= id then { name } else {} })
	end
	-- Arsenal items in shop order.
	if type(catalog.Arsenal) == "table" then
		for _, id in catalog.Arsenal do
			local item = items[id]
			if type(id) == "string" and item ~= nil and grantable(item) then
				add(id, item.DisplayName)
			end
		end
	end
	-- Then the other weapons, the skins and the cosmetics.
	local weapons: { any } = {}
	local cosmetics: { any } = {}
	for id, item in items do
		if type(id) == "string" and not listed[id] and grantable(item) then
			table.insert(if item.Kind == "Cosmetic" then cosmetics else weapons, item)
		end
	end
	Support.sortEntries(weapons)
	Support.sortEntries(cosmetics)
	for _, item in weapons do
		add(item.Id, item.DisplayName)
	end
	local skinList: { any } = {}
	for id, skin in skins do
		if type(id) == "string" and type(skin) == "table" then
			table.insert(skinList, { Id = id, ItemId = skin.ItemId, DisplayName = skin.DisplayName, SortOrder = skin.SortOrder })
		end
	end
	table.sort(skinList, function(a: any, b: any): boolean
		if a.ItemId ~= b.ItemId then
			return tostring(a.ItemId) < tostring(b.ItemId)
		end
		local ao, bo = tonumber(a.SortOrder) or 0, tonumber(b.SortOrder) or 0
		if ao ~= bo then
			return ao < bo
		end
		return a.Id < b.Id
	end)
	for _, skin in skinList do
		add(skin.Id, skin.DisplayName)
	end
	for _, item in cosmetics do
		add(item.Id, item.DisplayName)
	end
	return rows
end

local Item: Support.ArgType = {
	Prompt = "item",
	Rest = false,
	Suggest = function(text: string, _def: any, env: any): { Support.Row }
		local rows: { Support.Row } = {
			{ Label = "coins", Value = "coins", Aliases = { "coin", "money", "currency" } },
			{ Label = "xp", Value = "xp", Aliases = { "experience", "exp" } },
		}
		local catalogRows = itemRows(env)
		if catalogRows ~= nil then
			for _, row in catalogRows do
				table.insert(rows, row)
			end
		else
			local typed = if type(text) == "string" then Support.typedRow(text) else nil
			local lower = if typed ~= nil then string.lower(typed.Label) else ""
			if typed ~= nil and lower ~= "coins" and lower ~= "xp" then
				table.insert(rows, typed)
			end
		end
		return rows
	end,
	Encode = function(value: any, _def: any, _slots: number?): (any, string?)
		local id = Support.idString(value)
		if id == nil then
			return nil, "Pick an item"
		end
		local lower = string.lower(id)
		if lower == "coins" or lower == "xp" then
			return lower
		end
		return id
	end,
	Parse = function(raw: any, _def: any, env: any): (boolean, any)
		if not Support.isWireString(raw) or raw == "" then
			return false, "Pick an item"
		end
		if raw == "coins" then
			return true, { Kind = "Coins", Name = "coins" }
		elseif raw == "xp" then
			return true, { Kind = "Xp", Name = "XP" }
		end
		local items, skins = Support.items(env)
		if items == nil then
			return false, "The item catalog isn't available"
		end
		local item = items[raw]
		if item ~= nil then
			local ok, why = grantable(item)
			if not ok then
				return false, why
			end
			return true, { Kind = "Item", Id = raw, Name = if type(item.DisplayName) == "string" then item.DisplayName else raw }
		end
		local skin = skins[raw]
		if type(skin) == "table" and type(skin.ItemId) == "string" and items[skin.ItemId] ~= nil then
			return true, {
				Kind = "Item",
				Id = skin.ItemId,
				SkinId = raw,
				Name = if type(skin.DisplayName) == "string" then skin.DisplayName else raw,
			}
		end
		return false, "Unknown item"
	end,
}

return table.freeze(Item)
