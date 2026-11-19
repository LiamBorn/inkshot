#!/usr/bin/env python3
"""The exact-string edits of the FAVORITE server build (2026-11-08), applied to the copies in before/ to make after/.

Run: python3 reapply_edits.py
Each `old` must match exactly once. Its output (bytes + checksum per script) is what CHANGES.md lists. If an InkSync
overwrites Studio, these are the hunks to put back (with after/SetFavorite.spec.lua as the one new script).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))

INVENTORY_SECTION = """------------------------------------------------------------------------------------------------
-- (2026-11-08, FinalWeapons FAVORITE; reference/final_weapons/build_v2/favorite) a gun's favourite star
------------------------------------------------------------------------------------------------

-- RequestSetFavorite's checks, in order: Malformed (not a 1..MaxIdLength ItemId and a boolean On), UnknownItem (not a shown
-- arsenal item: specials, hidden and unknown ids), NotOwned (on or off), Full (a new favourite over DataConfig.MaxFavorites).
-- Returns the instance id of the gun's owned copy, or (nil, reason, detail).
local function planFavorite(profile: any, gun: any, on: any): (string?, string?, string?)
	if type(gun) ~= "string" or #gun == 0 or #gun > ItemCatalog.MaxIdLength or type(on) ~= "boolean" then
		return nil, "Malformed", nil
	end
	if ItemCatalog.SlotOf(gun) == nil then
		return nil, "UnknownItem", gun
	end
	local copy = Arsenal.findCopy(profile, gun, nil)
	if copy == nil then
		return nil, "NotOwned", gun
	end
	if on and #profile.Favorites >= DataConfig.MaxFavorites and table.find(profile.Favorites, copy) == nil then
		return nil, "Full", gun
	end
	return copy, nil, nil
end

--[[
	Saves whether the owned gun `itemId` is a favourite, after planFavorite's checks: `on` adds its owned copy's instance id
	to the profile's Favorites, off removes it (already so: nothing is written). Never yields. Returns (true) or
	(false, reason, detail): "NotLoaded" | "Malformed" | "UnknownItem" | "NotOwned" | "Full" | "UpdateFailed".
]]
function Inventory.SetFavorite(self: Inventory, player: Player, itemId: any, on: any): (boolean, string?, string?)
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded", nil
	end
	local planned, reason, detail = planFavorite(data, itemId, on)
	if planned == nil then
		return false, reason, detail
	end
	local copy = planned :: string
	if (table.find(data.Favorites, copy) ~= nil) == on then
		return true, nil, nil
	end
	local ok, why = self._data.Update(player, function(profile)
		local index = table.find(profile.Favorites, copy)
		if on and index == nil then
			table.insert(profile.Favorites, copy)
		elseif not on and index ~= nil then
			table.remove(profile.Favorites, index)
		end
	end)
	if not ok then
		return false, "UpdateFailed", why
	end
	return true, nil, nil
end

-- RequestSetFavorite { ItemId, On } (Net validated the shape): answered on Notify "SetFavoriteResult"
-- { Ok, ItemId?, On?, Reason? }; a refusal re-syncs, and UnknownItem is reported (Low) like WearSkin's unknown ids.
function Inventory.HandleSetFavoriteRequest(self: Inventory, player: Player, payload: any): (boolean, string?)
	local itemIdValue = if type(payload) == "table" then payload.ItemId else nil
	local onValue = if type(payload) == "table" then payload.On else nil
	local ok, reason, detail = self:SetFavorite(player, itemIdValue, onValue)
	if reason == "NotLoaded" then
		return ok, reason
	end
	if not ok then
		if reason == "UnknownItem" then
			local report = self._report
			if report ~= nil then
				report(player, Inventory.FavoriteCategory, "Low", string.format("%s: %s", tostring(reason), detail or tostring(itemIdValue)))
			end
		end
		self:_resync(player)
	end
	self:_answer(player, Inventory.FavoriteNotify, {
		Ok = ok,
		ItemId = if type(itemIdValue) == "string" then itemIdValue else nil,
		On = if type(onValue) == "boolean" then onValue else nil,
		Reason = reason,
	})
	return ok, reason
end

"""

EDITS = {
    "Remotes": [
        (
            'answered on Notify WearSkinResult."),',
            'answered on Notify WearSkinResult."),\n'
            "\t-- (2026-11-08, FinalWeapons FAVORITE; reference/final_weapons/build_v2/favorite) InventoryService: a gun's favourite\n"
            "\t-- star, saved in the profile's Favorites (instance ids; answered on Notify SetFavoriteResult).\n"
            '\tRequestSetFavorite     = c2s("SetFavoriteRequest", "InventoryService", 4, 1, "FAVORITE on the weapon-select screen: On adds the owned copy of ItemId to the saved Favorites, off removes it; validated by InventoryService, answered on Notify SetFavoriteResult."),',
        ),
    ],
    "RequestSchemas": [
        (
            "shop-systems, 2026-11-04; RequestClaimMission / RequestMissionsReset: Missions build, ms-systems, 2026-11-04).",
            "shop-systems, 2026-11-04; RequestClaimMission / RequestMissionsReset: Missions build, ms-systems, 2026-11-04;\n"
            "\tRequestSetFavorite: FinalWeapons FAVORITE, 2026-11-08).",
        ),
        (
            "\tRequestWearSkin = Schema.table({ ItemId = id(), SkinId = id() }),",
            "\tRequestWearSkin = Schema.table({ ItemId = id(), SkinId = id() }),\n"
            "\t-- (FinalWeapons FAVORITE, 2026-11-08) a gun's favourite star, saved in the profile's Favorites (InventoryService checks\n"
            "\t-- the gun, ownership and DataConfig.MaxFavorites)\n"
            "\tRequestSetFavorite = Schema.table({ ItemId = id(), On = Schema.boolean() }),",
        ),
    ],
    "Types.Net": [
        (
            "export type WearSkinRequest = { ItemId: string, SkinId: string }",
            "export type WearSkinRequest = { ItemId: string, SkinId: string }\n"
            "-- (2026-11-08, FinalWeapons FAVORITE) InventoryService: On adds the owned gun ItemId to the saved favourites (the profile's\n"
            "-- Favorites, instance ids), off removes it; answered on Notify SetFavoriteResult { Ok, ItemId?, On?, Reason? }.\n"
            "export type SetFavoriteRequest = { ItemId: string, On: boolean }",
        ),
    ],
    "Inventory": [
        (
            'pure rules in InventoryService/SkinWear; GetSpawnLoadout dresses a slot showing "Default" in its gun\'s worn skin.',
            'pure rules in InventoryService/SkinWear; GetSpawnLoadout dresses a slot showing "Default" in its gun\'s worn skin.\n'
            "\t(2026-11-08, FinalWeapons FAVORITE) SetFavorite / RequestSetFavorite: a gun's favourite star (the profile's Favorites,\n"
            '\tthe owned copy\'s instance id, at most DataConfig.MaxFavorites; answered on Notify "SetFavoriteResult").',
        ),
        (
            "local SkinWear = require(script.Parent.SkinWear) -- (2026-10-30, W3) the skin worn per gun",
            "local SkinWear = require(script.Parent.SkinWear) -- (2026-10-30, W3) the skin worn per gun\n"
            "local DataConfig = require(script.Parent.Parent.DataService.DataConfig) -- (2026-11-08, FAVORITE) MaxFavorites",
        ),
        (
            'Inventory.WearCategory = "Inventory.WearSkin" -- (2026-10-30, W3)',
            'Inventory.WearCategory = "Inventory.WearSkin" -- (2026-10-30, W3)\n'
            'Inventory.FavoriteCategory = "Inventory.SetFavorite" -- (2026-11-08, FAVORITE)',
        ),
        (
            'Inventory.WearNotify = "WearSkinResult" -- (2026-10-30, W3) { ItemId, SkinId, Ok, Reason? }',
            'Inventory.WearNotify = "WearSkinResult" -- (2026-10-30, W3) { ItemId, SkinId, Ok, Reason? }\n'
            'Inventory.FavoriteNotify = "SetFavoriteResult" -- (2026-11-08, FAVORITE) { Ok, ItemId?, On?, Reason? }',
        ),
        (
            "-- Forgets per-player state (the player left).\n",
            INVENTORY_SECTION + "-- Forgets per-player state (the player left).\n",
        ),
    ],
    "InventoryService": [
        (
            'Ok, Reason? }), followed by PlayerDataSync; GetSpawnLoadout dresses a "Default" slot in its gun\'s worn skin.',
            'Ok, Reason? }), followed by PlayerDataSync; GetSpawnLoadout dresses a "Default" slot in its gun\'s worn skin.\n'
            '\t(2026-11-08, FinalWeapons FAVORITE) RequestSetFavorite (Notify "SetFavoriteResult" { Ok, ItemId?, On?, Reason? }), followed\n'
            "\tby PlayerDataSync: a gun's favourite star, saved in the profile's Favorites.",
        ),
        (
            "\t\tcurrent:HandleWearSkinRequest(player, payload)\n\tend))\n",
            "\t\tcurrent:HandleWearSkinRequest(player, payload)\n\tend))\n"
            "\t-- (2026-11-08, FinalWeapons FAVORITE) a gun's favourite star (never yields)\n"
            '\tNet.Server.SetValidator("RequestSetFavorite", validators.RequestSetFavorite)\n'
            '\tmaid:Add(Net.Server.On("RequestSetFavorite", function(player: Player, payload: any)\n'
            "\t\tcurrent:HandleSetFavoriteRequest(player, payload)\n"
            "\tend))\n",
        ),
    ],
    "Contracts.spec": [
        (
            '\tRequestWearSkin = { Owner = "InventoryService", Payload = "WearSkinRequest" },\n',
            '\tRequestWearSkin = { Owner = "InventoryService", Payload = "WearSkinRequest" },\n'
            "\t-- (2026-11-08, FinalWeapons FAVORITE) a gun's favourite star (the profile's Favorites)\n"
            '\tRequestSetFavorite = { Owner = "InventoryService", Payload = "SetFavoriteRequest" },\n',
        ),
        (
            "t.expect(#names).toBe(16) --",
            "t.expect(#names).toBe(17) --",
        ),
        (
            "(2026-11-04, Missions build) + RequestClaimMission, RequestMissionsReset\n",
            "(2026-11-04, Missions build) + RequestClaimMission, RequestMissionsReset; (2026-11-08, FinalWeapons FAVORITE) + RequestSetFavorite\n",
        ),
    ],
    "RemoteFuzz.spec": [
        (
            '\tRequestWearSkin = { Fields = { field("ItemId", "string", "QaNoSuchItem"), field("SkinId", "string", "QaNoSuchSkin") } },\n',
            '\tRequestWearSkin = { Fields = { field("ItemId", "string", "QaNoSuchItem"), field("SkinId", "string", "QaNoSuchSkin") } },\n'
            "\t-- (2026-11-08, FinalWeapons FAVORITE) InventoryService. Persisted (the profile's Favorites): two independent invalid\n"
            "\t-- fields, an unknown gun (refused UnknownItem, reported) and a wrongly typed On (refused by the validator), so no single\n"
            "\t-- mutation can favourite a real gun.\n"
            '\tRequestSetFavorite = { Fields = { field("ItemId", "string", "QaNoSuchItem"), field("On", "bool", "not-a-bool") } },\n',
        ),
    ],
}


def checksum(data):
    h = 0
    for byte in data:
        h = (h * 31 + byte) % 4294967296
    return h


def main():
    before_dir = os.path.join(HERE, "before")
    after_dir = os.path.join(HERE, "after")
    os.makedirs(after_dir, exist_ok=True)
    for name, edits in EDITS.items():
        with open(os.path.join(before_dir, name + ".lua"), "rb") as f:
            source = f.read().decode("utf-8")
        for old, new in edits:
            count = source.count(old)
            if count != 1:
                sys.exit(f"{name}: expected one match, found {count}: {old[:80]!r}")
            source = source.replace(old, new)
        data = source.encode("utf-8")
        with open(os.path.join(after_dir, name + ".lua"), "wb") as f:
            f.write(data)
        print(f"{name}\t{len(data)}\t{checksum(data)}")
    with open(os.path.join(after_dir, "SetFavorite.spec.lua"), "rb") as f:
        data = f.read()
    print(f"SetFavorite.spec\t{len(data)}\t{checksum(data)}")


if __name__ == "__main__":
    main()
