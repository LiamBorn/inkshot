--!strict
--[[
	ProfileAdapter — the owner's profile view (PlayerDataSync, Types/Player ProfileView) as the lobby
	screens need it (LobbyData), pure.

	Profile v4 (Documentation/WAVE_H.md §4.5; Chat 35's owner view): the versioned block
	  view.Inventory = { Version, Coins, NetWorth, SelectedLoadout,
	    Loadouts = { { Primary, Secondary, Utility, Special, Skins = { [slot] = SkinId } } } (4),
	    Items = { { Id, ItemId, SkinId?, Serial } } (or a map instanceId -> the same),
	    Favorites = { instanceId } (item ids are accepted too), Exists = { [key] = n } }
	  where an exists key is "ItemId" or "ItemId/SkinId" (":" separators and nested { [ItemId] = { [SkinId]
	  = n } } tables are accepted). The same fields at the top level of the view are read as a fallback.
	Profile v3 (today): one Loadout { WeaponId, SubWeaponId, SpecialId } and OwnedWeapons; it becomes four
	copies of a wave H loadout (Primary = the weapon when it is a primary, Secondary Ink Pistol, Utility the
	sub weapon) with default skins, no net worth and no exists counts (the screens show "—").
	Skins: only the default skin exists; a missing SkinId and the old "Ivory" / "Dark" ids (two halves of
	one gun model, never skins) are the default skin.
	Sub weapons and specials the profile does not store are owned from their ItemCatalog UnlockLevel.
	(2026-10-08, weapon showroom) WeaponKills: the player's all-time kills per weapon (any skin; profile v5,
	`WeaponKills = { [ItemId] = n }` in the versioned block or at the top level). nil while the view has none: the
	showroom's kills chip hides then. ProfileAdapter.kills(data, itemId) -> number?
	(weekly quests, client helper 2026-10-10; reference/quests/CONTRACT.md §6) A quest pays its coins at once, but the
	lobby's coin counter waits for the reward's eruption to land: fromView shows Coins = the view's coins minus the
	quest coins still in the air (QuestController.QuestEvents: held from the Notify until FXController.QuestBurst's
	coins land, 6 s at most); RawCoins keeps the view's own number, HeldCoins what is held back (nil = nothing).
	ProfileAdapter.applyHold(data) re-applies the hold to a LobbyData; ProfileAdapter.HoldChanged (a Signal, nil without
	QuestEvents) fires when it changes (LobbyController refills its counter then).
	(2026-10-30, minimal Weapons screen W3, lm-weapons) SkinByGun: the skin worn per gun (ProfileView.SkinByGun, additive at
	profile v12; ItemId -> SkinId, strings only, "Default" dropped); {} while the view has none.
	(2026-11-04, Shop build shop-systems) Gems: the gem balance (ProfileView.Gems, additive at profile v12; a whole number,
	0 while the view has none). The lobby, Shop and Missions counters read LobbyData.Gems.
]]

local LoadoutRules = require(script.Parent.LoadoutRules)

-- (weekly quests) QuestController.QuestEvents, when there (the held quest coins); optional
local QuestEvents: any = (function(): any
	local controllers = script.Parent.Parent
	local unit = if controllers ~= nil then controllers:FindFirstChild("QuestController") else nil
	local module = if unit ~= nil then unit:FindFirstChild("QuestEvents") else nil
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			return result
		end
	end
	return nil
end)()

type Loadout = LoadoutRules.Loadout

export type Source = "v4" | "v3" | "None"

export type LobbyData = {
	Source: Source,
	Loadouts: { Loadout }, -- always LoadoutRules.LoadoutCount entries
	Selected: number, -- 1..4
	Owned: { [string]: { [string]: boolean } }, -- ItemId -> SkinId -> true
	Serials: { [string]: number }, -- "ItemId/SkinId" -> the lowest serial owned
	Favorites: { [string]: boolean },
	Coins: number,
	NetWorth: number?, -- nil = the view has none (v3)
	Exists: { [string]: number }, -- "ItemId" (every skin) and "ItemId/SkinId" -> copies in existence
	Level: number,
	WeaponKills: { [string]: number }?, -- (weapon showroom) all-time kills per weapon; nil = the view has none
	RawCoins: number?, -- (weekly quests) the view's own coins (Coins = this minus HeldCoins)
	HeldCoins: number?, -- (weekly quests) quest coins held off the counter until their eruption lands (nil = none)
	Passives: { [string]: { string } }, -- (2026-10-13, Weapons screen; profile v9) equipped passives per weapon
	Seen: { [string]: boolean }, -- (2026-10-13, Weapons screen; profile v9) "Skin:<id>" / "Passive:<item>.<id>" seen
	SkinByGun: { [string]: string }?, -- (2026-10-30, minimal Weapons screen W3) the skin worn per gun ({} = none)
	Gems: number?, -- (2026-11-04, Shop build) the gem balance (ProfileView.Gems; 0 when the view has none)
}

export type Options = {
	Weapons: { [string]: any }?, -- WeaponConfig.Weapons (slots)
	Catalog: { [string]: any }?, -- ItemCatalog.Items (kinds, unlock levels)
}

local ProfileAdapter = {}

-- (weekly quests) fires when the held quest coins change (nil without QuestController.QuestEvents)
ProfileAdapter.HoldChanged = if QuestEvents ~= nil then QuestEvents.HoldChanged else nil

local DEFAULT_SKIN = LoadoutRules.DefaultSkin

function ProfileAdapter.key(itemId: string, skinId: string?): string
	return if skinId ~= nil then itemId .. "/" .. skinId else itemId
end

local function str(value: any): string?
	return if type(value) == "string" and value ~= "" then value else nil
end

local function num(value: any): number?
	return if type(value) == "number" and value == value and math.abs(value) ~= math.huge then value else nil
end

local function grant(data: LobbyData, itemId: string, skinId: string?, serial: number?)
	local skin = LoadoutRules.normalSkin(skinId)
	local skins = data.Owned[itemId]
	if skins == nil then
		skins = {}
		data.Owned[itemId] = skins
	end
	(skins :: { [string]: boolean })[skin] = true
	if serial ~= nil then
		local key = ProfileAdapter.key(itemId, skin)
		local current = data.Serials[key]
		if current == nil or serial < current then
			data.Serials[key] = serial
		end
	end
end

-- Sub weapons and specials are owned from their unlock level (never stored before v4).
local function grantByLevel(data: LobbyData, catalog: { [string]: any }?)
	if catalog == nil then
		return
	end
	for id, item in catalog do
		if type(item) == "table" and (item.Kind == "SubWeapon" or item.Kind == "Special") then
			local unlock = num(item.UnlockLevel) or 1
			local owned = data.Owned[id]
			if data.Level >= unlock and (owned == nil or owned[LoadoutRules.DefaultSkin] ~= true) then
				grant(data, id, nil, nil) -- (2026-10-13) also when only a skin of it is owned
			end
		end
	end
end

local function readLoadout(raw: any, fallback: Loadout): Loadout
	if type(raw) ~= "table" then
		return LoadoutRules.copy(fallback)
	end
	local skins: { [string]: string } = {}
	if type(raw.Skins) == "table" then
		for _, slot in LoadoutRules.Slots do
			local skin = LoadoutRules.normalSkin(str(raw.Skins[slot]))
			if skin ~= DEFAULT_SKIN then
				skins[slot] = skin
			end
		end
	end
	-- (2026-10-14, Equip frame v2, profile v11) the slots that roll at every spawn; other screens ignore the field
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
end

local function readExists(data: LobbyData, raw: any)
	if type(raw) ~= "table" then
		return
	end
	for key, value in raw do
		if type(key) ~= "string" then
			continue
		end
		local count = num(value)
		if count ~= nil then
			local itemId, skinId = string.match(string.gsub(key, ":", "/"), "^([^/]+)/(.+)$")
			local normal = if itemId ~= nil then ProfileAdapter.key(itemId, LoadoutRules.normalSkin(skinId)) else key
			data.Exists[normal] = (data.Exists[normal] or 0) + count
		elseif type(value) == "table" then
			local total = 0
			for skin, n in value do
				local skinCount = num(n)
				if type(skin) == "string" and skinCount ~= nil then
					local normal = ProfileAdapter.key(key, LoadoutRules.normalSkin(skin))
					data.Exists[normal] = (data.Exists[normal] or 0) + skinCount
					total += skinCount
				end
			end
			if data.Exists[key] == nil then
				data.Exists[key] = total
			end
		end
	end
end

-- (weapon showroom) WeaponKills: { [ItemId] = n } (a list of { ItemId, Kills } is accepted too); nil when absent.
local function readKills(raw: any): { [string]: number }?
	if type(raw) ~= "table" then
		return nil
	end
	local kills: { [string]: number } = {}
	for key, value in raw do
		if type(key) == "string" then
			local count = num(value)
			if count ~= nil then
				kills[key] = math.max(0, math.floor(count))
			end
		elseif type(value) == "table" then
			local itemId = str(value.ItemId) or str(value.WeaponId)
			local count = num(value.Kills) or num(value.Count)
			if itemId ~= nil and count ~= nil then
				kills[itemId] = (kills[itemId] or 0) + math.max(0, math.floor(count))
			end
		end
	end
	return kills
end

-- Favorites: instance ids (Chat 35) mapped to their item ids, or item ids; a list or a set.
local function readFavorites(data: LobbyData, raw: any, itemOfInstance: { [string]: string })
	if type(raw) ~= "table" then
		return
	end
	for key, value in raw do
		local id = if type(key) == "number" then str(value) elseif type(key) == "string" and value == true then key else nil
		if id ~= nil then
			data.Favorites[itemOfInstance[id] or id] = true
		end
	end
end

function ProfileAdapter.empty(): LobbyData
	local loadouts: { Loadout } = {}
	for _ = 1, LoadoutRules.LoadoutCount do
		table.insert(loadouts, LoadoutRules.copy(LoadoutRules.Default))
	end
	return {
		Source = "None",
		Loadouts = loadouts,
		Selected = 1,
		Owned = {},
		Serials = {},
		Favorites = {},
		Coins = 0,
		NetWorth = nil,
		Exists = {},
		Level = 1,
		Passives = {},
		Seen = {},
		SkinByGun = {}, -- (2026-10-30, W3)
		Gems = 0, -- (2026-11-04, Shop build)
	}
end

-- (2026-10-13, Weapons screen) Passives: { [ItemId] = { PassiveId } } (strings only, at most 3 per weapon).
local function readPassives(raw: any): { [string]: { string } }
	local passives: { [string]: { string } } = {}
	if type(raw) ~= "table" then
		return passives
	end
	for itemId, list in raw do
		if type(itemId) == "string" and type(list) == "table" then
			local ids: { string } = {}
			for _, id in list do
				if type(id) == "string" and #ids < 3 then
					table.insert(ids, id)
				end
			end
			passives[itemId] = ids
		end
	end
	return passives
end

-- (2026-10-13, Weapons screen) Seen: a list of keys (or a set) -> a set.
local function readSeen(raw: any): { [string]: boolean }
	local seen: { [string]: boolean } = {}
	if type(raw) ~= "table" then
		return seen
	end
	for key, value in raw do
		if type(value) == "string" then
			seen[value] = true
		elseif type(key) == "string" and value == true then
			seen[key] = true
		end
	end
	return seen
end

-- (2026-10-30, minimal Weapons screen W3) SkinByGun: { [ItemId] = SkinId } (strings only; "Default" = no entry).
local function readSkinByGun(raw: any): { [string]: string }
	local byGun: { [string]: string } = {}
	if type(raw) ~= "table" then
		return byGun
	end
	for itemId, skinId in raw do
		if type(itemId) == "string" and type(skinId) == "string" and skinId ~= DEFAULT_SKIN then
			byGun[itemId] = skinId
		end
	end
	return byGun
end

function ProfileAdapter.fromView(view: any, options: Options?): LobbyData
	local opts: Options = options or {}
	local data = ProfileAdapter.empty()
	if type(view) ~= "table" then
		return data
	end
	data.Level = math.max(1, math.floor(num(view.Level) or 1))
	data.Coins = math.max(0, num(view.Currency) or num(view.Coins) or 0)
	data.Gems = math.max(0, math.floor(num(view.Gems) or 0)) -- (2026-11-04, Shop build) the gem balance
	local inventory = if type(view.Inventory) == "table" then view.Inventory else nil
	local isV4 = type(view.Loadouts) == "table" or inventory ~= nil
	if isV4 then
		data.Source = "v4"
		-- the versioned block first, the top level as a fallback
		local function field(name: string): any
			local value = if inventory ~= nil then inventory[name] else nil
			if value == nil then
				value = view[name]
			end
			return value
		end
		local coins = num(field("Coins"))
		if coins ~= nil then
			data.Coins = math.max(0, coins)
		end
		local items = field("Items")
		if items == nil and inventory ~= nil then
			items = inventory -- a bare instanceId -> item map
		end
		local itemOfInstance: { [string]: string } = {}
		if type(items) == "table" then
			for key, entry in items do
				if type(entry) == "table" then
					local itemId = str(entry.ItemId)
					if itemId ~= nil then
						grant(data, itemId, str(entry.SkinId), num(entry.Serial))
						local instanceId = str(entry.Id) or (if type(key) == "string" then key else nil)
						if instanceId ~= nil then
							itemOfInstance[instanceId] = itemId
						end
					end
				end
			end
		end
		local loadouts = field("Loadouts")
		if type(loadouts) == "table" then
			for index = 1, LoadoutRules.LoadoutCount do
				local raw = loadouts[index]
				if raw == nil then
					raw = loadouts[tostring(index)]
				end
				data.Loadouts[index] = readLoadout(raw, LoadoutRules.Default)
			end
		end
		data.NetWorth = num(field("NetWorth"))
		data.WeaponKills = readKills(field("WeaponKills"))
		data.Passives = readPassives(field("Passives")) -- (2026-10-13, Weapons screen)
		data.Seen = readSeen(field("Seen"))
		data.SkinByGun = readSkinByGun(field("SkinByGun")) -- (2026-10-30, W3)
		readFavorites(data, field("Favorites"), itemOfInstance)
		readExists(data, field("Exists") or field("ExistsCounts") or field("ItemExists"))
		local selected = num(field("SelectedLoadout"))
		if selected ~= nil and selected >= 1 and selected <= LoadoutRules.LoadoutCount then
			data.Selected = math.floor(selected)
		end
	else
		data.Source = "v3"
		if type(view.OwnedWeapons) == "table" then
			for _, id in view.OwnedWeapons do
				local itemId = str(id)
				if itemId ~= nil then
					grant(data, itemId, nil, nil)
				end
			end
		end
		local old = view.Loadout
		local base = LoadoutRules.copy(LoadoutRules.Default)
		if type(old) == "table" then
			local weapon = str(old.WeaponId)
			if weapon ~= nil and LoadoutRules.slotOf(weapon, opts.Weapons) == "Primary" then
				base.Primary = weapon
			end
			local sub = str(old.SubWeaponId)
			if sub ~= nil and LoadoutRules.slotOf(sub, opts.Weapons) == "Utility" then
				base.Utility = sub
			end
			base.Special = str(old.SpecialId) or base.Special
		end
		for index = 1, LoadoutRules.LoadoutCount do
			data.Loadouts[index] = LoadoutRules.copy(base)
		end
		data.WeaponKills = readKills(view.WeaponKills)
	end
	grantByLevel(data, opts.Catalog)
	-- (weekly quests) quest coins still in the air stay off the counter
	data.RawCoins = data.Coins
	if QuestEvents ~= nil then
		QuestEvents.noteCoins(data.Coins)
	end
	return ProfileAdapter.applyHold(data)
end

-- (weekly quests) Coins = RawCoins minus the quest coins held now (QuestEvents.shownCoins); returns `data`.
function ProfileAdapter.applyHold(data: LobbyData): LobbyData
	local raw = data.RawCoins or data.Coins
	data.RawCoins = raw
	local shown = if QuestEvents ~= nil then QuestEvents.shownCoins(raw) :: number else raw
	data.Coins = shown
	data.HeldCoins = if raw - shown > 0 then raw - shown else nil
	return data
end

-- (weapon showroom) The player's all-time kills with a weapon (any skin); nil when the view has no counts.
function ProfileAdapter.kills(data: LobbyData, itemId: string): number?
	local kills = data.WeaponKills
	if kills == nil then
		return nil
	end
	return kills[itemId] or 0
end

-- The profile owns the item, or that skin of it when `skinId` is given. (2026-10-13, review) The item itself means its own
-- copy (the Default entry), as the server's Arsenal.ownsItem: a crate skin of a gun never owns the gun.
function ProfileAdapter.owns(data: LobbyData, itemId: string, skinId: string?): boolean
	local skins = data.Owned[itemId]
	if skins == nil then
		return false
	end
	if skinId == nil then
		return skins[LoadoutRules.DefaultSkin] == true
	end
	return skins[LoadoutRules.normalSkin(skinId)] == true
end

-- A closure for LoadoutRules (owns(itemId, skinId?)).
function ProfileAdapter.ownsFn(data: LobbyData): LoadoutRules.Owns
	return function(itemId: string, skinId: string?): boolean
		return ProfileAdapter.owns(data, itemId, skinId)
	end
end

-- How many copies exist (nil = unknown): the skin's count, else the item's.
function ProfileAdapter.exists(data: LobbyData, itemId: string, skinId: string?): number?
	if skinId ~= nil then
		local count = data.Exists[ProfileAdapter.key(itemId, LoadoutRules.normalSkin(skinId))]
		if count ~= nil then
			return count
		end
	end
	return data.Exists[itemId]
end

function ProfileAdapter.serial(data: LobbyData, itemId: string, skinId: string?): number?
	return data.Serials[ProfileAdapter.key(itemId, LoadoutRules.normalSkin(skinId))]
end

-- Every skin of the item the profile owns, default skin first.
function ProfileAdapter.ownedSkins(data: LobbyData, itemId: string): { string }
	local list: { string } = {}
	local skins = data.Owned[itemId]
	if skins == nil then
		return list
	end
	for _, skin in LoadoutRules.Skins do
		if skins[skin] then
			table.insert(list, skin)
		end
	end
	local extra: { string } = {}
	for skin in skins do
		if table.find(LoadoutRules.Skins, skin) == nil then
			table.insert(extra, skin)
		end
	end
	table.sort(extra)
	for _, skin in extra do
		table.insert(list, skin)
	end
	return list
end

return ProfileAdapter
