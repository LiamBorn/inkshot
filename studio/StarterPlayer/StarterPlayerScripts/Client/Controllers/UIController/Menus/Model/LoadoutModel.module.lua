--!strict
--[[
	LoadoutModel — the LOCKER's rules, pure: what the player owns, which loadouts are valid, what a
	pick changes, weapon stat bars, and the equip round trip (request -> PlayerDataSync confirms).

	Ownership and validation mirror InventoryService/Ownership (Chat 20) over the same
	Shared/Config/ItemCatalog, so the menu never sends a loadout the server would refuse
	(Tests/Menus/LoadoutModel.spec checks parity case by case). The server stays the authority: the
	equip is only shown as done when PlayerDataSync carries the new loadout.

	Stat bars: WeaponConfig.Weapons[id].Stats {Range, Damage, Rate, Mobility, Paint} (0..1) when a
	weapon config provides them, else the INKWAVE 53b9aa3 loadout display values (config.js
	`stats`, hand-tuned per weapon); the hard numbers under the bars (range in metres, damage, shots
	per second, special points) come from Shared/Config/WeaponConfig (LoadoutModel.facts). Weapons
	whose behaviour has not shipped (Shared/Weapons/ArchetypeRegistry.IsImplemented) are shown as
	coming soon and cannot be picked.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatTypes = require(ReplicatedStorage.Shared.Types.Combat)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)

type Loadout = CombatTypes.Loadout
type CatalogItem = ItemCatalog.CatalogItem

export type ProfileLike = {
	Level: number,
	OwnedWeapons: { string },
	OwnedCosmetics: { string }?,
	Loadout: Loadout?,
}

export type Kind = "Weapon" | "SubWeapon" | "Special"
export type ItemState = "Equipped" | "Owned" | "Locked"

export type ItemView = {
	Id: string,
	Kind: Kind,
	Name: string,
	Archetype: string?,
	State: ItemState,
	UnlockLevel: number,
	Price: number,
	Fits: boolean, -- compatible with the currently picked weapon (subs / specials)
	Implemented: boolean, -- false: the weapon's behaviour has not shipped yet ("coming soon")
	Equippable: boolean, -- owned, implemented and fitting: picking it sends a request
	Description: string,
}

export type StatLine = { Id: string, Label: string, Value: number }
export type Fact = { Id: string, Label: string, Value: string }

export type RejectReason = "Malformed" | "UnknownItem" | "WrongSlot" | "NotOwned" | "Incompatible"

export type EquipStatus = "Idle" | "Pending" | "Confirmed" | "Rejected"

export type EquipTracker = {
	Status: EquipStatus,
	Pending: Loadout?,
	SentAt: number?,
	Resolved: Loadout?, -- the confirmed loadout, or the one the server kept after a rejection
}

local SLOTS: { { Slot: string, Kind: Kind } } = {
	{ Slot = "WeaponId", Kind = "Weapon" },
	{ Slot = "SubWeaponId", Kind = "SubWeapon" },
	{ Slot = "SpecialId", Kind = "Special" },
}

local SLOT_OF: { [string]: string } = {
	Weapon = "WeaponId",
	SubWeapon = "SubWeaponId",
	Special = "SpecialId",
}

local STAT_LABELS: { { Id: string, Label: string } } = {
	{ Id = "Range", Label = "RANGE" },
	{ Id = "Damage", Label = "DAMAGE" },
	{ Id = "Rate", Label = "FIRE RATE" },
	{ Id = "Mobility", Label = "MOBILITY" },
	{ Id = "Paint", Label = "INKING" },
}

-- INKWAVE 53b9aa3 src/config.js loadout display bars (0..1); the Ivory arsenal's own (2026-10-03):
-- Ink AK = the Spritzer's, Ink Sniper = the Glint Charger's.
local FALLBACK_STATS: { [string]: { [string]: number } } = {
	InkAK = { Range = 0.5, Damage = 0.45, Rate = 0.85, Mobility = 0.7, Paint = 0.6 },
	SwellRoller = { Range = 0.35, Damage = 0.95, Rate = 0.3, Mobility = 0.55, Paint = 0.95 },
	InkSniper = { Range = 1, Damage = 1, Rate = 0.25, Mobility = 0.35, Paint = 0.45 },
	InkShotgun = { Range = 0.3, Damage = 0.95, Rate = 0.3, Mobility = 0.65, Paint = 0.55 },
	InkBurstRifle = { Range = 0.65, Damage = 0.6, Rate = 0.7, Mobility = 0.7, Paint = 0.5 },
	TidebucketSlosher = { Range = 0.58, Damage = 0.8, Rate = 0.4, Mobility = 0.6, Paint = 0.78 },
	GyreSplatling = { Range = 0.78, Damage = 0.55, Rate = 1, Mobility = 0.38, Paint = 0.7 },
	InkRPG = { Range = 0.85, Damage = 1, Rate = 0.15, Mobility = 0.4, Paint = 0.8 },
	InkPistol = { Range = 0.48, Damage = 0.5, Rate = 0.6, Mobility = 0.95, Paint = 0.45 },
}

-- Our own one-liners (display text, not INKWAVE's).
local DESCRIPTIONS: { [string]: string } = {
	InkAK = "Steady all-rounder: a fast stream of ink for painting and duels alike.",
	SwellRoller = "Push to paint wide lanes; flick for a heavy close-range splash.",
	InkSniper = "Charge up and release a long piercing line. A full charge splats.",
	InkShotgun = "Pump out a wide spray of pellets. Brutal up close, weak at range.",
	InkBurstRifle = "Fires precise three-round bursts. Land a full burst to splat.",
	InkRPG = "Launch a rocket that explodes in a huge blast of ink. A direct hit splats.",
	InkPistol = "A nimble sidearm: one precise shot per click. Three hits splat.",
	TidebucketSlosher = "Hurls a wave of ink in an arc, over cover and up ledges.",
	GyreSplatling = "Spin up, then unleash a long high-speed stream.",
	InkGrenade = "Throw it, and after a short fuse it blows up in a big splat of ink.",
	TidalSlam = "Leap into the air and slam down in a huge wave of ink.",
	InkTempest = "Summon a storm cloud that rains ink on everything below.",
}

local LoadoutModel = {}

LoadoutModel.Slots = table.freeze(table.clone(SLOTS))
LoadoutModel.StatLabels = table.freeze(table.clone(STAT_LABELS))

local function item(id: any): CatalogItem?
	if type(id) ~= "string" then
		return nil
	end
	return ItemCatalog.Items[id]
end

local STUDS_PER_METRE = 4 -- ARCHITECTURE D1

-- The weapon's entry in a WeaponConfig-shaped table (`Weapons.<id>` or `<id>`), or nil.
local function configEntry(weaponId: string, weaponConfig: any?): any
	if type(weaponConfig) ~= "table" then
		return nil
	end
	local weapons = if type(weaponConfig.Weapons) == "table" then weaponConfig.Weapons else weaponConfig
	local entry = weapons[weaponId]
	return if type(entry) == "table" then entry else nil
end

local function finite(value: any): number?
	if type(value) == "number" and value == value and value > -math.huge and value < math.huge then
		return value
	end
	return nil
end

local function autoUnlocked(entry: CatalogItem, level: number): boolean
	return entry.StartOwned or (entry.Price <= 0 and level >= entry.UnlockLevel)
end

-- Same rule as InventoryService/Ownership.owns.
function LoadoutModel.owns(profile: ProfileLike, itemId: any): boolean
	local entry = item(itemId)
	if entry == nil then
		return false
	end
	local level = if type(profile.Level) == "number" then profile.Level else 1
	if entry.Kind == "Weapon" then
		return table.find(profile.OwnedWeapons or {}, entry.Id) ~= nil or autoUnlocked(entry, level)
	elseif entry.Kind == "Cosmetic" then
		return table.find(profile.OwnedCosmetics or {}, entry.Id) ~= nil or autoUnlocked(entry, level)
	end
	return level >= entry.UnlockLevel
end

local function fits(weapon: CatalogItem, kind: Kind, id: string): boolean
	local allowed = if kind == "SubWeapon" then weapon.CompatibleSubWeapons else weapon.CompatibleSpecials
	return allowed == nil or table.find(allowed, id) ~= nil
end

--[[
	Same checks, order and reasons as InventoryService/Ownership.validateLoadout. Returns the clean
	loadout, or nil + reason + detail.
]]
function LoadoutModel.validate(profile: ProfileLike, loadout: any): (Loadout?, RejectReason?, string?)
	if type(loadout) ~= "table" then
		return nil, "Malformed", "loadout is not a table"
	end
	local picked: { [string]: CatalogItem } = {}
	for _, slot in SLOTS do
		local id = loadout[slot.Slot]
		if type(id) ~= "string" or #id == 0 or #id > ItemCatalog.MaxIdLength then
			return nil, "Malformed", slot.Slot .. " must be an item id"
		end
		local entry = ItemCatalog.Items[id]
		if entry == nil then
			return nil, "UnknownItem", slot.Slot .. " " .. id
		end
		if entry.Kind ~= slot.Kind then
			return nil, "WrongSlot", string.format("%s %s is a %s", slot.Slot, id, entry.Kind)
		end
		picked[slot.Slot] = entry
	end
	for _, slot in SLOTS do
		local entry = picked[slot.Slot]
		if not LoadoutModel.owns(profile, entry.Id) then
			return nil, "NotOwned", entry.Id
		end
	end
	local weapon = picked.WeaponId
	if not fits(weapon, "SubWeapon", picked.SubWeaponId.Id) then
		return nil, "Incompatible", picked.SubWeaponId.Id .. " with " .. weapon.Id
	end
	if not fits(weapon, "Special", picked.SpecialId.Id) then
		return nil, "Incompatible", picked.SpecialId.Id .. " with " .. weapon.Id
	end
	return { WeaponId = weapon.Id, SubWeaponId = picked.SubWeaponId.Id, SpecialId = picked.SpecialId.Id }, nil, nil
end

function LoadoutModel.current(profile: ProfileLike?): Loadout
	local loadout = if profile ~= nil then profile.Loadout else nil
	if loadout ~= nil and type(loadout.WeaponId) == "string" then
		return { WeaponId = loadout.WeaponId, SubWeaponId = loadout.SubWeaponId, SpecialId = loadout.SpecialId }
	end
	local default = ItemCatalog.DefaultLoadout
	return { WeaponId = default.WeaponId, SubWeaponId = default.SubWeaponId, SpecialId = default.SpecialId }
end

function LoadoutModel.same(a: Loadout?, b: Loadout?): boolean
	if a == nil or b == nil then
		return a == b
	end
	return a.WeaponId == b.WeaponId and a.SubWeaponId == b.SubWeaponId and a.SpecialId == b.SpecialId
end

function LoadoutModel.describe(itemId: string): string
	return DESCRIPTIONS[itemId] or ""
end

function LoadoutModel.name(itemId: string?): string
	local entry = item(itemId)
	return if entry ~= nil then entry.DisplayName else (itemId or "")
end

--[[
	Items of one kind for the grid, by SortOrder, with their state relative to `loadout`.
	`implemented(weaponId)` (optional) says whether a weapon's behaviour exists yet
	(Shared/Weapons/ArchetypeRegistry.IsImplemented); weapons without it show as coming soon and
	cannot be picked, so the menu never sends a loadout the match could not honour.
]]
function LoadoutModel.items(
	profile: ProfileLike,
	kind: Kind,
	loadout: Loadout,
	implemented: ((weaponId: string) -> boolean)?
): { ItemView }
	local list: { ItemView } = {}
	local weapon = item(loadout.WeaponId)
	local slot = SLOT_OF[kind]
	for id, entry in ItemCatalog.Items do
		if entry.Kind ~= kind then
			continue
		end
		local owned = LoadoutModel.owns(profile, id)
		local equipped = (loadout :: any)[slot] == id
		local ready = true
		if kind == "Weapon" and implemented ~= nil then
			local ok, result = pcall(implemented, id)
			ready = ok and result == true
		end
		local fitsWeapon = kind == "Weapon" or weapon == nil or fits(weapon, kind, id)
		table.insert(list, {
			Id = id,
			Kind = kind,
			Name = entry.DisplayName,
			Archetype = entry.Archetype,
			State = if equipped and owned then "Equipped" elseif owned then "Owned" else "Locked",
			UnlockLevel = entry.UnlockLevel,
			Price = entry.Price,
			Fits = fitsWeapon,
			Implemented = ready,
			Equippable = owned and ready and fitsWeapon and not equipped,
			Description = LoadoutModel.describe(id),
		})
	end
	table.sort(list, function(a: ItemView, b: ItemView): boolean
		local sa, sb = ItemCatalog.Items[a.Id].SortOrder, ItemCatalog.Items[b.Id].SortOrder
		if sa ~= sb then
			return sa < sb
		end
		return a.Id < b.Id
	end)
	return list
end

--[[
	The loadout after picking `itemId` in its slot. Picking a weapon keeps the current sub / special
	when they still fit it, otherwise switches them to the weapon's own kit. Returns nil for an
	unknown item or a cosmetic.
]]
function LoadoutModel.withItem(loadout: Loadout, itemId: string): Loadout?
	local entry = item(itemId)
	if entry == nil then
		return nil
	end
	local result: Loadout = { WeaponId = loadout.WeaponId, SubWeaponId = loadout.SubWeaponId, SpecialId = loadout.SpecialId }
	if entry.Kind == "Weapon" then
		result.WeaponId = entry.Id
		if not fits(entry, "SubWeapon", result.SubWeaponId) then
			result.SubWeaponId = entry.DefaultSubWeaponId or result.SubWeaponId
		end
		if not fits(entry, "Special", result.SpecialId) then
			result.SpecialId = entry.DefaultSpecialId or result.SpecialId
		end
	elseif entry.Kind == "SubWeapon" then
		result.SubWeaponId = entry.Id
	elseif entry.Kind == "Special" then
		result.SpecialId = entry.Id
	else
		return nil
	end
	return result
end

--[[
	Stat bars for a weapon. `weaponConfig` is Shared/Config/WeaponConfig when it exists (optional):
	a Stats table on the weapon entry wins over the fallback values; any missing value is 0.
]]
function LoadoutModel.stats(weaponId: string, weaponConfig: any?): { StatLine }
	local entry = configEntry(weaponId, weaponConfig)
	local fromConfig: any = if entry ~= nil and type(entry.Stats) == "table" then entry.Stats else nil
	local fallback = FALLBACK_STATS[weaponId] or {}
	local lines: { StatLine } = {}
	for _, stat in STAT_LABELS do
		local value = if fromConfig ~= nil then fromConfig[stat.Id] else fallback[stat.Id]
		if type(value) ~= "number" or value ~= value then
			value = 0
		end
		table.insert(lines, { Id = stat.Id, Label = stat.Label, Value = math.clamp(value, 0, 1) })
	end
	return lines
end

--[[
	Hard numbers under the bars, straight from Shared/Config/WeaponConfig (Range in studs shown in
	metres, Damage, shots per second from FireInterval, special points). Empty without a config.
]]
function LoadoutModel.facts(weaponId: string, weaponConfig: any?): { Fact }
	local entry = configEntry(weaponId, weaponConfig)
	local facts: { Fact } = {}
	if entry == nil then
		return facts
	end
	local range = finite(entry.Range)
	if range ~= nil and range > 0 then
		table.insert(facts, { Id = "Range", Label = "RANGE", Value = string.format("%.1f m", range / STUDS_PER_METRE) })
	end
	local damage = finite(entry.Damage)
	if damage ~= nil and damage > 0 then
		table.insert(facts, { Id = "Damage", Label = "DAMAGE", Value = tostring(math.floor(damage + 0.5)) })
	end
	local interval = finite(entry.FireInterval)
	if interval ~= nil and interval > 0 then
		local rate = 1 / interval
		table.insert(facts, {
			Id = "Rate",
			Label = "PER SECOND",
			Value = if rate >= 10 then tostring(math.floor(rate + 0.5)) else string.format("%.1f", rate),
		})
	end
	local points = finite(entry.SpecialPoints)
	if points ~= nil and points > 0 then
		table.insert(facts, { Id = "Special", Label = "SPECIAL", Value = tostring(math.floor(points + 0.5)) .. "p" })
	end
	return facts
end

-- The next locked weapon and the level that unlocks it (profile teaser), or nil.
function LoadoutModel.nextUnlock(profile: ProfileLike): CatalogItem?
	local best: CatalogItem? = nil
	for id, entry in ItemCatalog.Items do
		if entry.Kind == "Weapon" and not LoadoutModel.owns(profile, id) then
			if best == nil or entry.UnlockLevel < best.UnlockLevel then
				best = entry
			end
		end
	end
	return best
end

------------------------------------------------------------------------------------------------
-- Equip round trip
------------------------------------------------------------------------------------------------

LoadoutModel.ConfirmTimeout = 4 -- seconds before an unconfirmed request counts as rejected

function LoadoutModel.newTracker(): EquipTracker
	return { Status = "Idle", Pending = nil, SentAt = nil, Resolved = nil }
end

function LoadoutModel.request(tracker: EquipTracker, loadout: Loadout, now: number)
	tracker.Status = "Pending"
	tracker.Pending = { WeaponId = loadout.WeaponId, SubWeaponId = loadout.SubWeaponId, SpecialId = loadout.SpecialId }
	tracker.SentAt = now
	tracker.Resolved = nil
end

--[[
	A PlayerDataSync arrived with `profileLoadout`. Confirms a pending request when it matches. A
	mismatching sync does not reject at once (an unrelated sync may cross the request on the wire);
	the request is rejected by `step` after ConfirmTimeout. Returns true when the status changed.
]]
function LoadoutModel.onProfile(tracker: EquipTracker, profileLoadout: Loadout?): boolean
	if tracker.Status ~= "Pending" then
		return false
	end
	if LoadoutModel.same(tracker.Pending, profileLoadout) then
		tracker.Status = "Confirmed"
		tracker.Resolved = tracker.Pending
		tracker.Pending = nil
		return true
	end
	tracker.Resolved = profileLoadout
	return false
end

function LoadoutModel.step(tracker: EquipTracker, now: number): boolean
	if tracker.Status == "Pending" and tracker.SentAt ~= nil and now - tracker.SentAt >= LoadoutModel.ConfirmTimeout then
		tracker.Status = "Rejected"
		tracker.Pending = nil
		return true
	end
	return false
end

return table.freeze(LoadoutModel)
