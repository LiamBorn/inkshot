"""Equip frame v2 data changes (PLAN D7 A: Random can be saved in a loadout; profile v11). Exact-string edits on
build/pull copies, written to build/code/server (data) and build/code/client (ProfileAdapter)."""
import os
P = "pull"
def edit(name, pairs, out):
    os.makedirs(out, exist_ok=True)
    src = open(os.path.join(P, name), encoding="utf-8").read()
    for old, new in pairs:
        n = src.count(old)
        assert n == 1, (name, n, old[:90])
        src = src.replace(old, new)
    open(os.path.join(out, name), "w", encoding="utf-8").write(src)
    print("edited", name)

RANDOM_DOC = "(v11, 2026-10-14, Equip frame v2) Random = { [slot or \"Special\"] = true }: the slots that roll an owned item at every spawn"

edit("ProfileSchema.lua", [(
'''	  Loadouts[1..4] = { Primary, Secondary, Utility, Special, Skins = { [slot] = SkinId } },''',
'''	  Loadouts[1..4] = { Primary, Secondary, Utility, Special, Skins = { [slot] = SkinId }, Random? = { [slot] = true } },
	    ''' + RANDOM_DOC + '''''',
), (
'''export type LoadoutData = {
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string },
}''',
'''export type LoadoutData = {
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string },
	Random: { [string]: boolean }?, -- (v11, Equip frame v2) slots ("Primary" ... "Special") -> true; absent = none
}'''), (
'''	result.Skins = skins
	for key in raw do
		if key ~= "Skins" and table.find(SLOT_KEYS, key) == nil then
			changed = true -- unknown field dropped
		end
	end
	return (result :: any) :: LoadoutData, changed''',
'''	result.Skins = skins
	-- (v11, Equip frame v2) Random slots: keep the valid entries (slot keys -> true), drop the rest; none = no field
	if raw.Random ~= nil then
		local random: { [string]: boolean } = {}
		local any = false
		if type(raw.Random) == "table" then
			for key, on in raw.Random do
				if table.find(SLOT_KEYS, key) ~= nil and on == true then
					random[key] = true
					any = true
				else
					changed = true
				end
			end
		else
			changed = true
		end
		if any then
			result.Random = random
		elseif type(raw.Random) == "table" then
			changed = true -- an empty table is stored as no field
		end
	end
	for key in raw do
		if key ~= "Skins" and key ~= "Random" and table.find(SLOT_KEYS, key) == nil then
			changed = true -- unknown field dropped
		end
	end
	return (result :: any) :: LoadoutData, changed'''), (
'''		for key in loadout do
			if key ~= "Skins" and table.find(SLOT_KEYS, key) == nil then
				return false, "Loadouts[" .. index .. "] has an unknown field"
			end
		end''',
'''		for key in loadout do
			if key ~= "Skins" and key ~= "Random" and table.find(SLOT_KEYS, key) == nil then
				return false, "Loadouts[" .. index .. "] has an unknown field"
			end
		end
		-- (v11, Equip frame v2) Random: absent, or a non-empty map of slot keys to true
		if loadout.Random ~= nil then
			if type(loadout.Random) ~= "table" or next(loadout.Random) == nil then
				return false, "Loadouts[" .. index .. "].Random must be a non-empty table"
			end
			for key, on in loadout.Random do
				if table.find(SLOT_KEYS, key) == nil or on ~= true then
					return false, "Loadouts[" .. index .. "].Random must map slot names to true"
				end
			end
		end'''), (
'''	return {
		Primary = loadout.Primary,
		Secondary = loadout.Secondary,
		Utility = loadout.Utility,
		Special = loadout.Special,
		Skins = skins,
	}
end''',
'''	local random: { [string]: boolean }? = nil -- (v11, Equip frame v2) the stored Random slots
	if type(loadout.Random) == "table" then
		random = table.clone(loadout.Random :: { [string]: boolean })
	end
	return {
		Primary = loadout.Primary,
		Secondary = loadout.Secondary,
		Utility = loadout.Utility,
		Special = loadout.Special,
		Skins = skins,
		Random = random,
	}
end''')], "code/server")

edit("Migrations.lua", [(
'''Migrations.CurrentVersion = 10''',
'''Migrations.CurrentVersion = 11'''), (
'''Migrations.Steps = table.freeze({''',
'''--[[
	v10 -> v11 (Equip frame v2, 2026-10-14; reference/equip_frame_v2/PLAN.md D7 A). A loadout may now hold an optional
	Random = { [slot] = true } (the slots that roll an owned item at every spawn). Nothing to back-fill: no stored
	loadout has one, so only the version moves (servers before v11 refuse v11 profiles as FutureVersion instead of
	dropping the field). `data` is run()'s private copy.
]]
local function v10ToV11(data: { [string]: any }, _context: MigrationContext): { [string]: any }
	data.SchemaVersion = 11
	return data
end

Migrations.Steps = table.freeze({'''), (
'''	[9] = v9ToV10, -- (InkShot Inventory build, 2026-10-13)
})''',
'''	[9] = v9ToV10, -- (InkShot Inventory build, 2026-10-13)
	[10] = v10ToV11, -- (Equip frame v2, 2026-10-14)
})''')], "code/server")

edit("TypesPlayer.lua", [(
'''export type LoadoutSlots = {
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string },
}''',
'''export type LoadoutSlots = {
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string },
	Random: { [string]: boolean }?, -- (profile v11, 2026-10-14, Equip frame v2) slots that roll an owned item per spawn
}''')], "code/server")

edit("ProfileAdapter.lua", [(
'''	return {
		Primary = str(raw.Primary) or fallback.Primary,
		Secondary = str(raw.Secondary) or fallback.Secondary,
		Utility = str(raw.Utility) or fallback.Utility,
		Special = str(raw.Special) or fallback.Special,
		Skins = skins,
	}
end''',
'''	-- (2026-10-14, Equip frame v2, profile v11) the slots that roll at every spawn; other screens ignore the field
	local random: { [string]: boolean }? = nil
	if type(raw.Random) == "table" then
		for _, slot in { "Primary", "Secondary", "Utility", "Special" } do
			if raw.Random[slot] == true then
				random = random or {}
				(random :: { [string]: boolean })[slot] = true
			end
		end
	end
	return {
		Primary = str(raw.Primary) or fallback.Primary,
		Secondary = str(raw.Secondary) or fallback.Secondary,
		Utility = str(raw.Utility) or fallback.Utility,
		Special = str(raw.Special) or fallback.Special,
		Skins = skins,
		Random = random,
	} :: any
end''')], "code/client")
print("done")
