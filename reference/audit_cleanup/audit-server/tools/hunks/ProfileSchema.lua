-- path: ServerScriptService.Server.Services.DataService.ProfileSchema
-- High #1 (server_meta#1): keep ids this build does not know (crates, consumables, boost kinds, passives, worn title);
-- shape and range checks only; the owner view lists known ids only. Plus knownFields() for the resetdata spec.
return {
	{ [==[(2026-11-06, live audit: v13 is a version-only bump, Migrations v12ToV13.]==], [==[(audit 2026-11-12, server_meta#1) Id-keyed fields (Crates, Consumables, Boosts, Passives, EquippedTitle) keep ids this build
does not know (a newer build's or a retired config's): reconcile and validate check only shape and range (MaxCrateKinds,
MaxConsumableKinds, MaxBoostKinds, MaxPassiveWeapons), the owning services ignore unknown ids and the owner view lists
known ids only. Where the notes above say reconcile "drops unknown ids", it now keeps them.
(2026-11-06, live audit: v13 is a version-only bump, Migrations v12ToV13.]==] },
	{ [==[ProfileSchema.MaxBoostUntil = 2 ^ 32 -- unix seconds (year 2106)
]==], [==[ProfileSchema.MaxBoostUntil = 2 ^ 32 -- unix seconds (year 2106)
-- (audit 2026-11-12, server_meta#1) Id-keyed fields keep ids this build does not know (a crate, consumable or boost kind
-- from a newer build, or one a rolled-back config dropped): these caps bound the kinds stored (known ids kept first).
ProfileSchema.MaxCrateKinds = 64
ProfileSchema.MaxConsumableKinds = 64
ProfileSchema.MaxBoostKinds = 16
]==] },
	{ [==[}

local function isSkinSlot(key: any): boolean]==], [==[}

-- (audit 2026-11-12) Every stored top-level field, sorted (Audit/Server's resetdata spec checks each one is classified).
function ProfileSchema.knownFields(): { string }
⇥local list: { string } = {}
⇥for key in KNOWN_FIELDS do
⇥⇥table.insert(list, key)
⇥end
⇥table.sort(list)
⇥return list
end

local function isSkinSlot(key: any): boolean]==] },
	{ [==[-- (v7, titles build) The stored EquippedTitle, kept only when it is a known title the profile owns (in `owned`, the
-- reconciled OwnedCosmetics), else "". The Developer title follows the same rule (owned = granted to a developer by
-- TitleService, which also takes it back from anyone who is not a developer on load).
local function reconcileTitle(raw: any, owned: { string }): string
⇥if TitleConfig.IsTitle(raw) and table.find(owned, raw) ~= nil then]==], [==[-- (audit 2026-11-12, server_meta#1) The ids of `raw` (a table) with short-string keys whose value passes `valid`, at most
-- `limit`: the ids this build knows (`known`) first, then the others, each group sorted.
local function keptIds(raw: { [any]: any }, valid: (any) -> boolean, known: (string) -> boolean, limit: number): { string }
⇥local first: { string } = {}
⇥local rest: { string } = {}
⇥for id, value in raw do
⇥⇥if Util.isShortString(id, ID_LENGTH) and valid(value) then
⇥⇥⇥table.insert(if known(id) then first else rest, id)
⇥⇥end
⇥end
⇥table.sort(first)
⇥table.sort(rest)
⇥local ids: { string } = {}
⇥for _, group in { first, rest } do
⇥⇥for _, id in group do
⇥⇥⇥if #ids >= limit then
⇥⇥⇥⇥return ids
⇥⇥⇥end
⇥⇥⇥table.insert(ids, id)
⇥⇥end
⇥end
⇥return ids
end

local function anyValue(_value: any): boolean
⇥return true
end

local function isBoostKind(kind: string): boolean
⇥return table.find(ConsumableConfig.BoostKinds, kind) ~= nil
end

local function isPassiveWeapon(itemId: string): boolean
⇥return PassiveConfig.get(itemId) ~= nil
end

-- (audit 2026-11-12, server_meta#1) Whether `id` is a worn title this build may keep: a short id the profile owns that is
-- a known title, or that no config of this build knows at all (a newer build's title: stored as it is, TitleService
-- publishes it as none and the owner view shows none). An id this build knows as something else is never a title.
local function keepableTitle(id: any, owned: any): boolean
⇥if not Util.isShortString(id, ID_LENGTH) or type(owned) ~= "table" or table.find(owned, id) == nil then
⇥⇥return false
⇥end
⇥return TitleConfig.IsTitle(id) or ItemCatalog.Items[id] == nil
end

-- (v7, titles build) The stored EquippedTitle, kept only when it is a title the profile owns (in `owned`, the reconciled
-- OwnedCosmetics: keepableTitle), else "". The Developer title follows the same rule (owned = granted to a developer by
-- TitleService, which also takes it back from anyone who is not a developer on load).
local function reconcileTitle(raw: any, owned: { string }): string
⇥if keepableTitle(raw, owned) then]==] },
	{ [==[-- (v8) Unopened crates: known CrateConfig ids only (others dropped), counts floored and clamped into
-- 0..MaxCratesOwned (a negative, NaN or non-number count becomes 0).
local function reconcileCrates(raw: any): { [string]: number }
⇥local crates: { [string]: number } = {}
⇥if type(raw) ~= "table" then
⇥⇥return crates
⇥end
⇥for id, count in raw do
⇥⇥if CrateConfig.IsCrate(id) then
⇥⇥⇥crates[id] = wholeInRange(count, 0, ProfileSchema.MaxCratesOwned) or 0
⇥⇥end
⇥end
⇥return crates
end]==], [==[-- (v8) Unopened crates: counts floored and clamped into 0..MaxCratesOwned (a negative, NaN or non-number count becomes
-- 0). (audit 2026-11-12, server_meta#1) Ids this build does not know are KEPT (short strings; CrateConfig ids first, at
-- most MaxCrateKinds): a newer build's crate or a retired one survives a load and save here. CrateService only opens
-- CrateConfig ids and the owner view lists only those.
local function reconcileCrates(raw: any): { [string]: number }
⇥local crates: { [string]: number } = {}
⇥if type(raw) ~= "table" then
⇥⇥return crates
⇥end
⇥for _, id in keptIds(raw, anyValue, CrateConfig.IsCrate, ProfileSchema.MaxCrateKinds) do
⇥⇥crates[id] = wholeInRange(raw[id], 0, ProfileSchema.MaxCratesOwned) or 0
⇥end
⇥return crates
end]==] },
	{ [==[-- (v9, weapons screen) Equipped passives: only PassiveConfig weapons, only that weapon's own passive ids, in the stored
-- order without duplicates, at most PassiveConfig.Slots per weapon; empty lists are dropped. Unlocks are not checked
-- here (kills only grow; InventoryService checks them on every change).
local function reconcilePassives(raw: any): { [string]: { string } }
⇥local passives: { [string]: { string } } = {}
⇥if type(raw) ~= "table" then
⇥⇥return passives
⇥end
⇥for itemId, list in raw do
⇥⇥if type(itemId) ~= "string" or PassiveConfig.get(itemId) == nil or type(list) ~= "table" then
⇥⇥⇥continue
⇥⇥end
⇥⇥local kept: { string } = {}
⇥⇥for _, id in ipairs(list) do
⇥⇥⇥if #kept >= PassiveConfig.Slots then
⇥⇥⇥⇥break
⇥⇥⇥end
⇥⇥⇥if type(id) == "string" and PassiveConfig.find(itemId, id) ~= nil and table.find(kept, id) == nil then
⇥⇥⇥⇥table.insert(kept, id)
⇥⇥⇥end
⇥⇥end
⇥⇥if #kept > 0 then
⇥⇥⇥passives[itemId] = kept
⇥⇥end
⇥end
⇥return passives
end]==], [==[-- (v9, weapons screen) Equipped passives: per weapon the stored order without duplicates, at most PassiveConfig.Slots;
-- empty lists are dropped. Unlocks are not checked here (kills only grow; InventoryService checks them on every
-- change). (audit 2026-11-12, server_meta#1) Weapons and passive ids this build does not know are KEPT (short strings;
-- at most MaxPassiveWeapons weapons, PassiveConfig weapons first): WeaponTuning.effective and InventoryService use only
-- PassiveConfig ids and the owner view lists only those.
local function reconcilePassives(raw: any): { [string]: { string } }
⇥local passives: { [string]: { string } } = {}
⇥if type(raw) ~= "table" then
⇥⇥return passives
⇥end
⇥local lists: { [string]: { string } } = {}
⇥for itemId, list in raw do
⇥⇥if not Util.isShortString(itemId, ID_LENGTH) or type(list) ~= "table" then
⇥⇥⇥continue
⇥⇥end
⇥⇥local kept: { string } = {}
⇥⇥for _, id in ipairs(list) do
⇥⇥⇥if #kept >= PassiveConfig.Slots then
⇥⇥⇥⇥break
⇥⇥⇥end
⇥⇥⇥if Util.isShortString(id, ID_LENGTH) and table.find(kept, id) == nil then
⇥⇥⇥⇥table.insert(kept, id)
⇥⇥⇥end
⇥⇥end
⇥⇥if #kept > 0 then
⇥⇥⇥lists[itemId] = kept
⇥⇥end
⇥end
⇥for _, itemId in keptIds(lists, anyValue, isPassiveWeapon, ProfileSchema.MaxPassiveWeapons) do
⇥⇥passives[itemId] = lists[itemId]
⇥end
⇥return passives
end]==] },
	{ [==[-- (v10, Inventory build) Consumables: known ConsumableConfig ids only (others dropped), counts floored and clamped into
-- 0..MaxConsumablesOwned (a negative, NaN or non-number count becomes 0).
local function reconcileConsumables(raw: any): { [string]: number }
⇥local owned: { [string]: number } = {}
⇥if type(raw) ~= "table" then
⇥⇥return owned
⇥end
⇥for id, count in raw do
⇥⇥if ConsumableConfig.IsItem(id) then
⇥⇥⇥owned[id] = wholeInRange(count, 0, ProfileSchema.MaxConsumablesOwned) or 0
⇥⇥end
⇥end
⇥return owned
end

-- (v10) Boosts: only ConsumableConfig.BoostKinds keys with a readable time (floored, clamped into 0..MaxBoostUntil);
-- anything else is dropped (the boost reads as never used).
local function reconcileBoosts(raw: any): { [string]: number }
⇥local boosts: { [string]: number } = {}
⇥if type(raw) ~= "table" then
⇥⇥return boosts
⇥end
⇥for _, kind in ConsumableConfig.BoostKinds do
⇥⇥local value = wholeInRange(raw[kind], 0, ProfileSchema.MaxBoostUntil)
⇥⇥if value ~= nil then
⇥⇥⇥boosts[kind] = value
⇥⇥end
⇥end
⇥return boosts
end]==], [==[-- (v10, Inventory build) Consumables: counts floored and clamped into 0..MaxConsumablesOwned (a negative, NaN or
-- non-number count becomes 0). (audit 2026-11-12, server_meta#1) Ids this build does not know are KEPT (short strings;
-- ConsumableConfig ids first, at most MaxConsumableKinds): ConsumableService uses only ConsumableConfig ids and the
-- owner view lists only those.
local function reconcileConsumables(raw: any): { [string]: number }
⇥local owned: { [string]: number } = {}
⇥if type(raw) ~= "table" then
⇥⇥return owned
⇥end
⇥for _, id in keptIds(raw, anyValue, ConsumableConfig.IsItem, ProfileSchema.MaxConsumableKinds) do
⇥⇥owned[id] = wholeInRange(raw[id], 0, ProfileSchema.MaxConsumablesOwned) or 0
⇥end
⇥return owned
end

local function readableBoost(value: any): boolean
⇥return wholeInRange(value, 0, ProfileSchema.MaxBoostUntil) ~= nil
end

-- (v10) Boosts: kinds with a readable time (floored, clamped into 0..MaxBoostUntil); an unreadable time is dropped (the
-- boost reads as never used). (audit 2026-11-12, server_meta#1) Kinds this build does not know are kept the same way
-- (short strings; BoostKinds first, at most MaxBoostKinds); ConsumableService reads only BoostKinds.
local function reconcileBoosts(raw: any): { [string]: number }
⇥local boosts: { [string]: number } = {}
⇥if type(raw) ~= "table" then
⇥⇥return boosts
⇥end
⇥for _, kind in keptIds(raw, readableBoost, isBoostKind, ProfileSchema.MaxBoostKinds) do
⇥⇥boosts[kind] = wholeInRange(raw[kind], 0, ProfileSchema.MaxBoostUntil) :: number
⇥end
⇥return boosts
end]==] },
	{ [==[-- (v7, titles build) EquippedTitle: "" or a known title id the profile owns (in OwnedCosmetics).
local function validateTitle(data: any): (boolean, string?)
⇥local id = data.EquippedTitle
⇥if type(id) ~= "string" then
⇥⇥return false, "EquippedTitle must be a string"
⇥end
⇥if id == TitleConfig.None then
⇥⇥return true, nil
⇥end
⇥if not TitleConfig.IsTitle(id) then]==], [==[-- (v7, titles build) EquippedTitle: "" or a title id the profile owns (in OwnedCosmetics). (audit 2026-11-12,
-- server_meta#1) An owned id no config of this build knows counts as a title too (keepableTitle: a newer build's).
local function validateTitle(data: any): (boolean, string?)
⇥local id = data.EquippedTitle
⇥if type(id) ~= "string" then
⇥⇥return false, "EquippedTitle must be a string"
⇥end
⇥if id == TitleConfig.None then
⇥⇥return true, nil
⇥end
⇥if not TitleConfig.IsTitle(id) and not (Util.isShortString(id, ID_LENGTH) and ItemCatalog.Items[id] == nil) then]==] },
	{ [==[-- (v8, skin crates) Crates: known crate ids -> whole counts in 0..MaxCratesOwned; CrateLog: at most MaxCrateLog entries.
local function validateCrates(data: any): (boolean, string?)
⇥local crates = data.Crates
⇥if type(crates) ~= "table" then
⇥⇥return false, "Crates must be a table"
⇥end
⇥for id, count in crates do
⇥⇥if not CrateConfig.IsCrate(id) then
⇥⇥⇥return false, "Crates keys must be crate ids"
⇥⇥end
⇥⇥if not (Util.isInteger(count) and count >= 0 and count <= ProfileSchema.MaxCratesOwned) then
⇥⇥⇥return false, string.format("Crates.%s must be a whole number in 0..%d", id, ProfileSchema.MaxCratesOwned)
⇥⇥end
⇥end
⇥local log = data.CrateLog]==], [==[-- (v8, skin crates) Crates: at most MaxCrateKinds crate ids -> whole counts in 0..MaxCratesOwned (audit 2026-11-12,
-- server_meta#1: any short id, the ones this build does not know are kept); CrateLog: at most MaxCrateLog entries.
local function validateCrates(data: any): (boolean, string?)
⇥local crates = data.Crates
⇥if type(crates) ~= "table" then
⇥⇥return false, "Crates must be a table"
⇥end
⇥local kinds = 0
⇥for id, count in crates do
⇥⇥kinds += 1
⇥⇥if not Util.isShortString(id, ID_LENGTH) then
⇥⇥⇥return false, "Crates keys must be crate ids"
⇥⇥end
⇥⇥if not (Util.isInteger(count) and count >= 0 and count <= ProfileSchema.MaxCratesOwned) then
⇥⇥⇥return false, string.format("Crates.%s must be a whole number in 0..%d", id, ProfileSchema.MaxCratesOwned)
⇥⇥end
⇥end
⇥if kinds > ProfileSchema.MaxCrateKinds then
⇥⇥return false, "Crates holds too many kinds"
⇥end
⇥local log = data.CrateLog]==] },
	{ [==[-- (v10, Inventory build) Consumables: known item ids -> whole counts in 0..MaxConsumablesOwned; Boosts: BoostKinds ->
-- whole unix seconds in 0..MaxBoostUntil.
local function validateConsumables(data: any): (boolean, string?)
⇥local owned = data.Consumables
⇥if type(owned) ~= "table" then
⇥⇥return false, "Consumables must be a table"
⇥end
⇥for id, count in owned do
⇥⇥if not ConsumableConfig.IsItem(id) then
⇥⇥⇥return false, "Consumables keys must be item ids"
⇥⇥end
⇥⇥if not (Util.isInteger(count) and count >= 0 and count <= ProfileSchema.MaxConsumablesOwned) then
⇥⇥⇥return false, string.format("Consumables.%s must be a whole number in 0..%d", id, ProfileSchema.MaxConsumablesOwned)
⇥⇥end
⇥end
⇥local boosts = data.Boosts
⇥if type(boosts) ~= "table" then
⇥⇥return false, "Boosts must be a table"
⇥end
⇥for kind, untilValue in boosts do
⇥⇥if type(kind) ~= "string" or table.find(ConsumableConfig.BoostKinds, kind) == nil then
⇥⇥⇥return false, "Boosts keys must be boost kinds"
⇥⇥end
⇥⇥if not (Util.isInteger(untilValue) and untilValue >= 0 and untilValue <= ProfileSchema.MaxBoostUntil) then
⇥⇥⇥return false, string.format("Boosts.%s must be a whole unix time", kind)
⇥⇥end
⇥end
⇥return true, nil
end]==], [==[-- (v10, Inventory build) Consumables: at most MaxConsumableKinds item ids -> whole counts in 0..MaxConsumablesOwned;
-- Boosts: at most MaxBoostKinds kinds -> whole unix seconds in 0..MaxBoostUntil. (audit 2026-11-12, server_meta#1) Any
-- short id / kind: the ones this build does not know are kept by reconcile.
local function validateConsumables(data: any): (boolean, string?)
⇥local owned = data.Consumables
⇥if type(owned) ~= "table" then
⇥⇥return false, "Consumables must be a table"
⇥end
⇥local kinds = 0
⇥for id, count in owned do
⇥⇥kinds += 1
⇥⇥if not Util.isShortString(id, ID_LENGTH) then
⇥⇥⇥return false, "Consumables keys must be item ids"
⇥⇥end
⇥⇥if not (Util.isInteger(count) and count >= 0 and count <= ProfileSchema.MaxConsumablesOwned) then
⇥⇥⇥return false, string.format("Consumables.%s must be a whole number in 0..%d", id, ProfileSchema.MaxConsumablesOwned)
⇥⇥end
⇥end
⇥if kinds > ProfileSchema.MaxConsumableKinds then
⇥⇥return false, "Consumables holds too many kinds"
⇥end
⇥local boosts = data.Boosts
⇥if type(boosts) ~= "table" then
⇥⇥return false, "Boosts must be a table"
⇥end
⇥local boostKinds = 0
⇥for kind, untilValue in boosts do
⇥⇥boostKinds += 1
⇥⇥if not Util.isShortString(kind, ID_LENGTH) then
⇥⇥⇥return false, "Boosts keys must be boost kinds"
⇥⇥end
⇥⇥if not (Util.isInteger(untilValue) and untilValue >= 0 and untilValue <= ProfileSchema.MaxBoostUntil) then
⇥⇥⇥return false, string.format("Boosts.%s must be a whole unix time", kind)
⇥⇥end
⇥end
⇥if boostKinds > ProfileSchema.MaxBoostKinds then
⇥⇥return false, "Boosts holds too many kinds"
⇥end
⇥return true, nil
end]==] },
	{ [==[-- (v9, weapons screen) A deep copy of the equipped passives per weapon.
local function passivesView(data: ProfileData): { [string]: { string } }
⇥local copy: { [string]: { string } } = {}
⇥if type(data.Passives) == "table" then
⇥⇥for itemId, list in data.Passives do
⇥⇥⇥copy[itemId] = table.clone(list)
⇥⇥end
⇥end
⇥return copy
end]==], [==[-- (v9, weapons screen) A deep copy of the equipped passives per weapon. (audit 2026-11-12, server_meta#1) Only
-- PassiveConfig weapons and their own passive ids: ids this build does not know stay stored, unseen.
local function passivesView(data: ProfileData): { [string]: { string } }
⇥local copy: { [string]: { string } } = {}
⇥if type(data.Passives) == "table" then
⇥⇥for itemId, list in data.Passives do
⇥⇥⇥if not isPassiveWeapon(itemId) then
⇥⇥⇥⇥continue
⇥⇥⇥end
⇥⇥⇥local known: { string } = {}
⇥⇥⇥for _, id in list do
⇥⇥⇥⇥if PassiveConfig.find(itemId, id) ~= nil then
⇥⇥⇥⇥⇥table.insert(known, id)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥if #known > 0 then
⇥⇥⇥⇥copy[itemId] = known
⇥⇥⇥end
⇥⇥end
⇥end
⇥return copy
end

-- (audit 2026-11-12, server_meta#1) A copy of an id -> number table with only the ids `known` accepts (the owner view
-- of Crates, Consumables and Boosts: ids this build does not know stay stored, unseen).
local function knownCopy(raw: any, known: (string) -> boolean): { [string]: number }
⇥local copy: { [string]: number } = {}
⇥if type(raw) == "table" then
⇥⇥for id, value in raw do
⇥⇥⇥if type(id) == "string" and known(id) then
⇥⇥⇥⇥copy[id] = value
⇥⇥⇥end
⇥⇥end
⇥end
⇥return copy
end]==] },
	{ [==[⇥⇥EquippedTitle = if type(data.EquippedTitle) == "string" then data.EquippedTitle else TitleConfig.None, -- (v7, titles)
⇥⇥Crates = if type(data.Crates) == "table" then table.clone(data.Crates) else {}, -- (v8, skin crates) the counts]==], [==[⇥⇥-- (v7, titles) (audit 2026-11-12, server_meta#1) a stored title this build does not know shows as none
⇥⇥EquippedTitle = if TitleConfig.IsTitle(data.EquippedTitle) then data.EquippedTitle else TitleConfig.None,
⇥⇥Crates = knownCopy(data.Crates, CrateConfig.IsCrate), -- (v8, skin crates) the counts (audit 2026-11-12: known ids)]==] },
	{ [==[⇥⇥Consumables = if type(data.Consumables) == "table" then table.clone(data.Consumables) else {},
⇥⇥Boosts = if type(data.Boosts) == "table" then table.clone(data.Boosts) :: any else {},]==], [==[⇥⇥Consumables = knownCopy(data.Consumables, ConsumableConfig.IsItem), -- (audit 2026-11-12) known ids only
⇥⇥Boosts = knownCopy(data.Boosts, isBoostKind) :: any,]==] },
}
