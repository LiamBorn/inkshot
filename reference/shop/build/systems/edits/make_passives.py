import json
edits = []
def e(old, new):
    edits.append({"old": old, "new": new})
e("""	  * A Seen key is "Skin:<SkinId>" of a catalog skin (ItemCatalog.Skins) or "Passive:<ItemId>.<PassiveId>" of a
	    PassiveConfig passive (PassiveConfig.seenKey); anything else is ignored.
""",
"""	  * A Seen key is "Skin:<SkinId>" of a catalog skin (ItemCatalog.Skins) or "Passive:<ItemId>.<PassiveId>" of a
	    PassiveConfig passive (PassiveConfig.seenKey); anything else is ignored.
	  * (Shop build, shop-systems, 2026-11-04, PLAN D18) ... or "Shop:<UTC day>" (the player's last Shop visit, the day as
	    Shared/Config/ShopCatalog.dayIndex counts it: 1-6 digits, no leading zero). Seen keeps only the newest one: newSeen
	    ignores a day that is not newer than the stored one and addSeen drops the older Shop keys.
""")
e("""	  Passives.isSeenKey(key, skins?) -> boolean
""",
"""	  Passives.isSeenKey(key, skins?) -> boolean
	  Passives.shopDay(key) -> number?                    (Shop build, D18) the day of a "Shop:<day>" key, else nil
""")
e("""local PASSIVE_PREFIX: string = PassiveConfig.seenKey("Passive", "") -- "Passive:"
""",
"""local PASSIVE_PREFIX: string = PassiveConfig.seenKey("Passive", "") -- "Passive:"
local SHOP_PREFIX = "Shop:" -- (Shop build, D18) the last Shop visit: "Shop:<UTC day>"
""")
e("""function Passives.isSeenKey(key: any, skins: { [string]: any }?): boolean
""",
"""-- (Shop build, 2026-11-04, D18) The UTC day of a "Shop:<day>" key (1-6 digits, no leading zero), else nil.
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
""")
e("""		return PassiveConfig.find(string.sub(rest, 1, dot - 1), string.sub(rest, dot + 1)) ~= nil
	end
	return false
end
""",
"""		return PassiveConfig.find(string.sub(rest, 1, dot - 1), string.sub(rest, dot + 1)) ~= nil
	end
	return Passives.shopDay(key) ~= nil -- (Shop build, D18) the last Shop visit
end
""")
e("""	local have: { [string]: boolean } = {}
	if type(profile.Seen) == "table" then
		for _, key in ipairs(profile.Seen) do
			if type(key) == "string" then
				have[key] = true
			end
		end
	end
	for index, key in ipairs(keys) do
		if index > PassiveConfig.MaxSeenPerRequest then
			break
		end
		if Passives.isSeenKey(key, skins) and not have[key] then
			have[key] = true
			table.insert(fresh, key)
		end
	end
	return fresh
""",
"""	local have: { [string]: boolean } = {}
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
""")
e("""	local added = 0
	for _, key in ipairs(keys) do
		if not have[key] then
			have[key] = true
			table.insert(seen, key)
			added += 1
		end
	end
	local extra = #seen - PassiveConfig.MaxSeen
""",
"""	local added = 0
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
""")
json.dump(edits, open("edits/Passives.json", "w"), ensure_ascii=False, indent=1)
print(len(edits), "Passives edits")
