--!strict
--[[
	InventoryService/Passives — the pure rules of the weapons' passive abilities and of the NEW-badge Seen list
	(2026-10-13, weapons screen build, helper S; reference/weapons_redesign/build/CONTRACT.md §2.2, PLAN.md §5). Never
	yields and never touches services: Inventory runs these on private profile copies (DataService:GetProfileData) and
	inside DataService:Update mutators (profile schema v9: Passives, Seen).

	Rules (Shared/Config/PassiveConfig):
	  * Every PassiveConfig weapon has three passives (tiers I-III), unlocked by the profile's all-time kills with that
	    weapon (WeaponKills[ItemId] >= PassiveConfig.Unlocks[tier]); unlocks are derived, never stored.
	  * Up to PassiveConfig.Slots passives are equipped per weapon (profile Passives[ItemId]); a weapon keeps them in
	    every loadout. Equipping needs the weapon itself (a copy without SkinId).
	  * A Seen key is "Skin:<SkinId>" of a catalog skin (ItemCatalog.Skins) or "Passive:<ItemId>.<PassiveId>" of a
	    PassiveConfig passive (PassiveConfig.seenKey); anything else is ignored.
	  * (Shop build, shop-systems, 2026-11-04, PLAN D18) ... or "Shop:<UTC day>" (the player's last Shop visit, the day as
	    Shared/Config/ShopCatalog.dayIndex counts it: 1-6 digits, no leading zero). Seen keeps only the newest one: newSeen
	    ignores a day that is not newer than the stored one and addSeen drops the older Shop keys.
	  * (2026-11-11, FinalInventory pages build, inv2-data; reference/final_inventory_v2/build/CONTRACT.md §4.2) ... or
	    "Title:<Id>" of a Shared/Config/TitleConfig title (the Inventory's one-time shine on a title card, D16).

	  Passives.plan(profile, itemId, list) -> ({ string }?, Reason?, string?)
	      the list RequestSetPassives stores for `itemId` (a copy), or nil with the first refusal and a detail, checked
	      in this order: Malformed | UnknownItem | NotOwned | UnknownPassive | Duplicate | TooMany | Locked. An empty
	      list is valid (takes every passive off).
	  Passives.same(a?, b?) -> boolean                      two stored lists are equal (nil = empty)
	  Passives.apply(profile, itemId, list)                 stores the list (nil for an empty one)
	  Passives.isSeenKey(key, skins?) -> boolean
	  Passives.shopDay(key) -> number?                    (Shop build, D18) the day of a "Shop:<day>" key, else nil
	  Passives.newSeen(profile, keys, skins?) -> { string } the known keys among the first PassiveConfig.MaxSeenPerRequest
	      of `keys` that Seen lacks (unique, request order)
	  Passives.addSeen(profile, keys) -> number             appends the keys Seen lacks, keeps the newest
	      PassiveConfig.MaxSeen (the oldest are dropped); returns how many were added
	`skins` defaults to ItemCatalog.Skins (specs pass future skins, like Arsenal).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local PassiveConfig: any = require(ReplicatedStorage.Shared.Config.PassiveConfig) -- its helpers are untyped
local TitleConfig = require(ReplicatedStorage.Shared.Config.TitleConfig) -- (2026-11-11, pages build) "Title:<Id>"
local Arsenal = require(script.Parent.Arsenal)

export type Reason = "Malformed" | "UnknownItem" | "NotOwned" | "UnknownPassive" | "Duplicate" | "TooMany" | "Locked"

local MAX_ID = ItemCatalog.MaxIdLength
local SEEN_KEY_LENGTH = 64 -- ProfileSchema.SeenKeyLength
local SKIN_PREFIX: string = PassiveConfig.seenKey("Skin", "") -- "Skin:"
local PASSIVE_PREFIX: string = PassiveConfig.seenKey("Passive", "") -- "Passive:"
local SHOP_PREFIX = "Shop:" -- (Shop build, D18) the last Shop visit: "Shop:<UTC day>"
local TITLE_PREFIX = "Title:" -- (2026-11-11, FinalInventory pages build) a title card the Inventory showed

local Passives = {}

local function shortString(value: any, maxLength: number): boolean
	return type(value) == "string" and #value > 0 and #value <= maxLength
end

-- An array 1..n of short id strings (an empty table counts).
local function idArray(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for key, item in value do
		count += 1
		if type(key) ~= "number" or not shortString(item, MAX_ID) then
			return false
		end
	end
	for index = 1, count do
		if value[index] == nil then
			return false
		end
	end
	return true
end

function Passives.plan(profile: any, itemId: any, list: any): ({ string }?, Reason?, string?)
	if not shortString(itemId, MAX_ID) then
		return nil, "Malformed", "ItemId is not an item id"
	end
	if not idArray(list) then
		return nil, "Malformed", "Passives is not a list of ids"
	end
	if PassiveConfig.get(itemId) == nil then
		return nil, "UnknownItem", itemId
	end
	if not Arsenal.ownsItem(profile, itemId) then
		return nil, "NotOwned", itemId
	end
	for _, id in ipairs(list) do
		if PassiveConfig.find(itemId, id) == nil then
			return nil, "UnknownPassive", itemId .. "." .. id
		end
	end
	local taken: { [string]: boolean } = {}
	for _, id in ipairs(list) do
		if taken[id] then
			return nil, "Duplicate", id
		end
		taken[id] = true
	end
	if #list > PassiveConfig.Slots then
		return nil, "TooMany", string.format("%d > %d", #list, PassiveConfig.Slots)
	end
	local kills = if type(profile.WeaponKills) == "table" then profile.WeaponKills[itemId] else nil
	for _, id in ipairs(list) do
		if not PassiveConfig.isUnlocked(itemId, id, kills) then
			return nil, "Locked", id
		end
	end
	local clean: { string } = {}
	for _, id in ipairs(list) do
		table.insert(clean, id)
	end
	return clean, nil, nil
end

function Passives.same(a: { string }?, b: { string }?): boolean
	local left: { string } = a or {}
	local right: { string } = b or {}
	if #left ~= #right then
		return false
	end
	for index, id in ipairs(left) do
		if right[index] ~= id then
			return false
		end
	end
	return true
end

function Passives.apply(profile: any, itemId: string, list: { string })
	if type(profile.Passives) ~= "table" then
		profile.Passives = {}
	end
	profile.Passives[itemId] = if #list > 0 then table.clone(list) else nil
end

-- (Shop build, 2026-11-04, D18) The UTC day of a "Shop:<day>" key (1-6 digits, no leading zero), else nil.
function Passives.shopDay(key: any): number?
	if type(key) ~= "string" or string.sub(key, 1, #SHOP_PREFIX) ~= SHOP_PREFIX then
		return nil
	end
	local digits = string.match(string.sub(key, #SHOP_PREFIX + 1), "^%d+$")
	if digits == nil or #digits > 6 or (#digits > 1 and string.sub(digits, 1, 1) == "0") then
		return nil
	end
	return tonumber(digits)
end

function Passives.isSeenKey(key: any, skins: { [string]: any }?): boolean
	if not shortString(key, SEEN_KEY_LENGTH) then
		return false
	end
	if string.sub(key, 1, #SKIN_PREFIX) == SKIN_PREFIX then
		local skinId = string.sub(key, #SKIN_PREFIX + 1)
		return skinId ~= "" and (skins or ItemCatalog.Skins)[skinId] ~= nil
	end
	if string.sub(key, 1, #PASSIVE_PREFIX) == PASSIVE_PREFIX then
		local rest = string.sub(key, #PASSIVE_PREFIX + 1)
		local dot = string.find(rest, ".", 1, true)
		if dot == nil then
			return false
		end
		return PassiveConfig.find(string.sub(rest, 1, dot - 1), string.sub(rest, dot + 1)) ~= nil
	end
	-- (2026-11-11, FinalInventory pages build) the Inventory's one-time shine on a title card
	if string.sub(key, 1, #TITLE_PREFIX) == TITLE_PREFIX then
		return TitleConfig.IsTitle(string.sub(key, #TITLE_PREFIX + 1))
	end
	return Passives.shopDay(key) ~= nil -- (Shop build, D18) the last Shop visit
end

function Passives.newSeen(profile: any, keys: any, skins: { [string]: any }?): { string }
	local fresh: { string } = {}
	if type(keys) ~= "table" then
		return fresh
	end
	local have: { [string]: boolean } = {}
	local lastShop = -1 -- (Shop build, D18) the newest Shop visit in Seen (then in this request)
	if type(profile.Seen) == "table" then
		for _, key in ipairs(profile.Seen) do
			if type(key) == "string" then
				have[key] = true
				lastShop = math.max(lastShop, Passives.shopDay(key) or -1)
			end
		end
	end
	for index, key in ipairs(keys) do
		if index > PassiveConfig.MaxSeenPerRequest then
			break
		end
		local day = Passives.shopDay(key)
		if Passives.isSeenKey(key, skins) and not have[key] and (day == nil or day > lastShop) then
			have[key] = true
			table.insert(fresh, key)
			if day ~= nil then
				lastShop = day
			end
		end
	end
	return fresh
end

function Passives.addSeen(profile: any, keys: { string }): number
	if type(profile.Seen) ~= "table" then
		profile.Seen = {}
	end
	local seen: { string } = profile.Seen
	local have: { [string]: boolean } = {}
	for _, key in ipairs(seen) do
		have[key] = true
	end
	local added = 0
	for _, key in ipairs(keys) do
		if not have[key] then
			have[key] = true
			table.insert(seen, key)
			added += 1
		end
	end
	-- (Shop build, 2026-11-04, D18) one Shop visit is kept: the newest "Shop:<day>" key; the older ones are dropped
	local newestShop = -1
	for _, key in ipairs(seen) do
		newestShop = math.max(newestShop, Passives.shopDay(key) or -1)
	end
	if newestShop >= 0 then
		local kept: { string } = {}
		for _, key in ipairs(seen) do
			local day = Passives.shopDay(key)
			if day == nil or day == newestShop then
				table.insert(kept, key)
			end
		end
		if #kept ~= #seen then
			seen = kept
			profile.Seen = kept
		end
	end
	local extra = #seen - PassiveConfig.MaxSeen
	if extra > 0 then
		local newest: { string } = {}
		for index = extra + 1, #seen do
			table.insert(newest, seen[index])
		end
		profile.Seen = newest
	end
	return added
end

return Passives
