--!strict
--[[
	DataService/Migrations — forward-only profile schema migrations.

	A stored profile carries `SchemaVersion`; a table without one is version 0. `Migrations.run`
	applies Steps[v] (v -> v + 1) until CurrentVersion, each on a private copy, so the caller's table
	is never modified and a failing step leaves the stored data untouched (DataService then refuses
	the load instead of saving half-migrated data).

	Rules for new steps: never edit a shipped step; add Steps[N] producing SchemaVersion = N + 1 and
	bump CurrentVersion; steps are pure (no services, no yields) and must not depend on tunable
	config that may change later (hard-code what the step needs). Add a fixture + spec per step.

	Version history:
	  0  the unversioned INKWAVE prototype layout (localStorage "inkwave.profile":
	     { name, level, xp, wins, matches, totalTurf, weapon, settings? } with INKWAVE weapon keys)
	  1  first Roblox schema (see ProfileSchema)
	  2  (Chat 27B) + RecentMatches (match summaries, newest first), Settings.OnboardingDone set for
	     players who already finished a match (the other new settings get their defaults on reconcile)
	  3  (Ivory arsenal, 2026-10-03) renamed weapon / sub ids: Spritzer -> InkAK, TwinfinDualies ->
	     InkBurstRifle, PopperBlaster -> InkShotgun, GlintCharger -> InkSniper, SplatBomb -> InkGrenade
	  4  (wave H, Chat 35) item instances and four loadouts: OwnedWeapons + Loadout become
	     Inventory.Items (every weapon the v3 rules said was owned, plus the Ink Grenade, as unnumbered
	     copies: Serial 0, numbered by InventoryService after the load), Loadouts[1..4] (the v3 loadout
	     mapped into loadout 1), SelectedLoadout 1 and Favorites. Everything else is carried over.
	  5  (weapon showroom, 2026-10-08) the Robux store and the per-weapon kill counter: + Receipts (store
	     receipt ids), GiftTokens (undelivered gifts), WeaponKills (all-time splats per weapon item; nothing
	     to back-fill: counting starts at v5), all empty; PendingGift starts absent. Everything else is
	     carried over.
	  6  (weekly quests, 2026-10-10) + Quests = { Week = 0, Slots = {}, LastWeek = {} } (the week's quests; 0 = never
	     drawn: QuestService draws them on the first load, because a step must not read tunable config).
	     Everything else is carried over.
	  7  (titles build, 2026-10-12) + EquippedTitle = "" (no title worn; titles are owned in OwnedCosmetics, so nothing
	     else changes; TitleService equips the Developer title for developers on load). Everything else is carried over.
	  8  (skin crates build, 2026-10-12) + Crates = {} (unopened crates per crate id) and CrateLog = {} (the newest
	     openings, oldest first); nothing to back-fill: crates start at v8. Everything else is carried over.
	  9  (weapons screen build, 2026-10-13) + Passives = {} (the passives equipped per weapon; their unlocks come from
	     WeaponKills and are never stored) and Seen = {} (the NEW-badge keys already seen), with every skin copy the
	     profile already holds marked seen ("Skin:<SkinId>"), so the skins owned before the Weapons screen don't all
	     show NEW. Everything else is carried over.
	  10 (InkShot Inventory build, 2026-10-13) + Consumables = {} (the consumables held per item id) and Boosts = {} (the
	     2× boosts' end times); nothing to back-fill: consumables start at v10. Everything else is carried over.
	  11 (Equip frame v2, 2026-10-14) a loadout may hold Random = { [slot] = true }; only the version moves.
	  12 (InkShot Settings build: key rebinding, 2026-10-15) + KeyBinds = {} (nothing rebound: the profile keeps only the
	     CONTROLS rows that differ from the defaults). Everything else is carried over.
	  13 (live audit, 2026-11-06, reference/live_audit_2026-11-06/fixes/data_v13) only the version moves. SkinByGun,
	     Gems and Missions were added ADDITIVE at v12, so a server still running an older v12 build dropped them on its
	     first save (ProfileSchema.reconcile keeps known fields only). From v13 such a server refuses the profile as
	     FutureVersion ("Please rejoin") instead. RULE: every new top-level profile field bumps the version.
	  14 (audit 2026-11-13, decision 1, server_meta#5) only the version moves: + PurchaseLog (the server-only Robux
	     purchase log, StoreService/Store.logPurchase); ProfileSchema.reconcile gives a profile without one {} (no
	     repair), and a server before v14 refuses v14 profiles as FutureVersion instead of dropping the log.
	  15 (audit 2026-11-13, decision 6, server_match#2) only the version moves: + Ranked (the profile-backed ranked record,
	     RankedService/RankedRecord, written by RankedService through DataService:Update while RankedConfig.Storage
	     UseDataStores and UseProfile are on; absent until the first ranked match); a server before v15 refuses v15
	     profiles as FutureVersion instead of dropping the record.
	Owner: Chat 20 (step 3 -> 4: Chat 35; step 4 -> 5: weapon showroom stream B; step 5 -> 6: weekly quests build,
	server helper, 2026-10-10; step 6 -> 7: titles build, helper A, 2026-10-12; step 7 -> 8: skin crates build, helper A,
	2026-10-12; step 8 -> 9: weapons screen build, helper S, 2026-10-13; step 9 -> 10: InkShot Inventory build, helper S,
	2026-10-13; step 11 -> 12: InkShot Settings build, session settings-rebind, 2026-10-15; step 12 -> 13: live audit,
	2026-11-06; steps 13 -> 14 and 14 -> 15: audit-server, 2026-11-13).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local Util = require(script.Parent.Util)

export type MigrationContext = {
	Now: number, -- unix seconds, stamped into new fields
}

export type MigrationResult = {
	Data: any, -- migrated copy (nil when Error is set)
	FromVersion: number,
	ToVersion: number,
	Future: boolean, -- stored version is newer than this server understands (data returned untouched)
	Error: string?,
}

local Migrations = {}

Migrations.CurrentVersion = 15 -- (audit 2026-11-13) v13 -> v14: the PurchaseLog (decision 1); v14 -> v15: the ranked record (decision 6); both version only

-- INKWAVE weapon keys -> our WeaponIds, and the special each weapon carried (fixed kits in 53b9aa3).
local V0_WEAPONS: { [string]: { WeaponId: string, SpecialId: string } } = {
	shooter = { WeaponId = "Spritzer", SpecialId = "TidalSlam" },
	roller = { WeaponId = "SwellRoller", SpecialId = "TidalSlam" },
	charger = { WeaponId = "GlintCharger", SpecialId = "InkTempest" },
	blaster = { WeaponId = "PopperBlaster", SpecialId = "InkTempest" },
	dualies = { WeaponId = "TwinfinDualies", SpecialId = "TidalSlam" },
	slosher = { WeaponId = "TidebucketSlosher", SpecialId = "TidalSlam" },
	splatling = { WeaponId = "GyreSplatling", SpecialId = "InkTempest" },
}

local V0_QUALITY: { [string]: string } = { low = "Low", medium = "Medium", high = "High" }

-- The level curve as it was when v1 shipped (INKWAVE xpForLevel), frozen here on purpose.
local function v1XpToNextLevel(level: number): number
	return 800 + 350 * level
end

local function wholeNonNegative(value: any, fallback: number): number
	if MathUtil.isFinite(value) and value >= 0 then
		return math.floor(value)
	end
	return fallback
end

local function migrateV0Settings(source: any): { [string]: any }
	local settings: { [string]: any } = {}
	if type(source) ~= "table" then
		return settings
	end
	local numeric: { [string]: string } = {
		sensitivity = "MouseSensitivity",
		padSensitivity = "GamepadSensitivity",
		fov = "FieldOfView",
		cameraShake = "CameraShake",
		master = "MasterVolume",
		music = "MusicVolume",
		sfx = "SfxVolume",
	}
	for from, to in numeric do
		if MathUtil.isFinite(source[from]) then
			settings[to] = source[from]
		end
	end
	if type(source.invertY) == "boolean" then
		settings.InvertY = source.invertY
	end
	if type(source.showFps) == "boolean" then
		settings.ShowFps = source.showFps
	end
	if MathUtil.isFinite(source.aimAssist) then
		settings.AimAssist = source.aimAssist > 0
	elseif type(source.aimAssist) == "boolean" then
		settings.AimAssist = source.aimAssist
	end
	if type(source.quality) == "string" and V0_QUALITY[source.quality] then
		settings.GraphicsQuality = V0_QUALITY[source.quality]
	end
	return settings
end

--[[
	v0 -> v1. Level/xp/wins/matches/totalTurf carry over, the equipped INKWAVE weapon becomes the
	loadout weapon (and stays owned), lifetime XP is derived from the level reached, settings keys are
	renamed. Everything v0 did not have (currency, owned items, kills...) starts empty; ProfileSchema
	reconciles missing fields and InventoryService grants start/level unlocks on load.
]]
local function v0ToV1(v0: { [string]: any }, context: MigrationContext): { [string]: any }
	local level = math.max(1, wholeNonNegative(v0.level, 1))
	local xp = wholeNonNegative(v0.xp, 0)
	local totalXp = xp
	for reached = 1, level - 1 do
		totalXp += v1XpToNextLevel(reached)
	end

	local kit = if type(v0.weapon) == "string" then V0_WEAPONS[v0.weapon] else nil
	local ownedWeapons: { string } = {}
	local loadout: { [string]: any }
	if kit then
		table.insert(ownedWeapons, kit.WeaponId)
		loadout = { WeaponId = kit.WeaponId, SubWeaponId = "SplatBomb", SpecialId = kit.SpecialId }
	else
		loadout = { WeaponId = "Spritzer", SubWeaponId = "SplatBomb", SpecialId = "TidalSlam" }
	end

	return {
		SchemaVersion = 1,
		Level = level,
		Xp = xp,
		TotalXp = totalXp,
		Currency = 0,
		OwnedWeapons = ownedWeapons,
		OwnedCosmetics = {},
		Loadout = loadout,
		Settings = migrateV0Settings(v0.settings),
		Stats = {
			Matches = wholeNonNegative(v0.matches, 0),
			Wins = wholeNonNegative(v0.wins, 0),
			Kills = 0,
			Deaths = 0,
			TurfInked = wholeNonNegative(v0.totalTurf, 0),
		},
		Medals = {},
		RecentMatchIds = {},
		CreatedAt = context.Now,
		LastLoginAt = context.Now,
		Logins = 0,
	}
end

--[[
	v1 -> v2 (Chat 27B). Adds RecentMatches (finished-match summaries for the PROFILE screen; starts
	empty) and marks players who already finished a match as done with the first-time tips
	(Settings.OnboardingDone = Stats.Matches > 0), so only newcomers see them. Everything else is
	carried over unchanged. It only adds what is missing, so it stays correct if the integrator has
	to renumber it next to another additive step. `data` is run()'s private copy.
]]
local function v1ToV2(data: { [string]: any }, _context: MigrationContext): { [string]: any }
	data.SchemaVersion = 2
	if type(data.RecentMatches) ~= "table" then
		data.RecentMatches = {}
	end
	local settings: { [string]: any } = if type(data.Settings) == "table" then data.Settings else {}
	if type(settings.OnboardingDone) ~= "boolean" then
		local stats = data.Stats
		local matches = if type(stats) == "table" then stats.Matches else nil
		settings.OnboardingDone = MathUtil.isFinite(matches) and matches > 0
	end
	data.Settings = settings
	return data
end

-- The v2 ids that the Ivory arsenal renamed (frozen here on purpose, like every step's data).
local V2_RENAMES: { [string]: string } = {
	Spritzer = "InkAK",
	TwinfinDualies = "InkBurstRifle",
	PopperBlaster = "InkShotgun",
	GlintCharger = "InkSniper",
	SplatBomb = "InkGrenade",
}

local function renamedV2(value: any): any
	if type(value) == "string" then
		return V2_RENAMES[value] or value
	end
	return value
end

--[[
	v2 -> v3 (Ivory arsenal, 2026-10-03). The replaced weapons and the sub keep their owner: their ids
	are renamed in OwnedWeapons (duplicates dropped), the Loadout and the RecentMatches summaries
	(WeaponId / SubWeaponId). Everything else is carried over unchanged. `data` is run()'s private copy.
]]
local function v2ToV3(data: { [string]: any }, _context: MigrationContext): { [string]: any }
	data.SchemaVersion = 3
	if type(data.OwnedWeapons) == "table" then
		local owned: { any } = {}
		local seen: { [any]: boolean } = {}
		for _, id in data.OwnedWeapons do
			local new = renamedV2(id)
			if not seen[new] then
				seen[new] = true
				table.insert(owned, new)
			end
		end
		data.OwnedWeapons = owned
	end
	local loadout = data.Loadout
	if type(loadout) == "table" then
		loadout.WeaponId = renamedV2(loadout.WeaponId)
		loadout.SubWeaponId = renamedV2(loadout.SubWeaponId)
	end
	if type(data.RecentMatches) == "table" then
		for _, entry in data.RecentMatches do
			if type(entry) == "table" then
				entry.WeaponId = renamedV2(entry.WeaponId)
				entry.SubWeaponId = renamedV2(entry.SubWeaponId)
			end
		end
	end
	return data
end

-- The v3 ownership and loadout rules, frozen here on purpose (ItemCatalog as of schema v3 + the wave H
-- slots): every v3 weapon had price 0 and was owned from its unlock level (or listed in OwnedWeapons);
-- the Ink Grenade (the only sub) was owned from level 1.
local V3_WEAPON_UNLOCKS: { { Id: string, Level: number } } = {
	{ Id = "InkAK", Level = 1 },
	{ Id = "InkPistol", Level = 1 },
	{ Id = "SwellRoller", Level = 2 },
	{ Id = "InkBurstRifle", Level = 3 },
	{ Id = "InkShotgun", Level = 4 },
	{ Id = "TidebucketSlosher", Level = 5 },
	{ Id = "GyreSplatling", Level = 6 },
	{ Id = "InkSniper", Level = 7 },
	{ Id = "InkRPG", Level = 8 },
}
local V3_SUB = "InkGrenade"
local V4_SLOTS: { [string]: string } = {
	InkAK = "Primary",
	InkBurstRifle = "Primary",
	InkShotgun = "Primary",
	InkSniper = "Primary",
	InkPistol = "Secondary",
	InkGrenade = "Utility",
	InkRPG = "Utility",
}
local V4_SPECIALS: { [string]: boolean } = { TidalSlam = true, InkTempest = true }
local V4_STARTER: { [string]: string } = {
	Primary = "InkAK",
	Secondary = "InkPistol",
	Utility = "InkGrenade",
	Special = "TidalSlam",
}
local V4_SLOT_ORDER = { "Primary", "Secondary", "Utility" }
local V4_LOADOUTS = 4

local function shortString(value: any): boolean
	return type(value) == "string" and #value > 0 and #value <= 64
end

local V4_DEFAULT_SKIN = "Default" -- the free default skin of every wave H arsenal item (not an item)

local function v4Loadout(slots: { [string]: string }): { [string]: any }
	local skins: { [string]: string } = {}
	for _, slot in V4_SLOT_ORDER do
		skins[slot] = V4_DEFAULT_SKIN
	end
	return {
		Primary = slots.Primary,
		Secondary = slots.Secondary,
		Utility = slots.Utility,
		Special = slots.Special,
		Skins = skins,
	}
end

--[[
	v3 -> v4 (wave H, Chat 35). Owned items become item instances: every weapon the v3 rules owned
	(OwnedWeapons, or Level >= its unlock level) in catalog order, then the Ink Grenade, then any other
	stored id, each as { ItemId, Serial = 0, AcquiredAt = Now } under ids "i1".."iN" (InventoryService
	numbers them after the load). Loadout skins are the free "Default" skin. The v3 loadout goes into loadout 1 by
	slot (a weapon of no wave H slot keeps the starter item there), loadouts 2-4 are the starter
	loadout, SelectedLoadout = 1, Favorites = {}. OwnedWeapons and Loadout are removed (the record's
	MigrationBackup keeps the v3 profile). `data` is run()'s private copy.
]]
local function v3ToV4(data: { [string]: any }, context: MigrationContext): { [string]: any }
	data.SchemaVersion = 4
	local level = if MathUtil.isFinite(data.Level) then data.Level else 1
	local stored: { [string]: boolean } = {}
	local storedOrder: { string } = {}
	if type(data.OwnedWeapons) == "table" then
		for _, id in ipairs(data.OwnedWeapons) do
			if shortString(id) and not stored[id] then
				stored[id] = true
				table.insert(storedOrder, id)
			end
		end
	end

	local owned: { string } = {}
	local seen: { [string]: boolean } = {}
	local function own(id: string)
		if not seen[id] then
			seen[id] = true
			table.insert(owned, id)
		end
	end
	for _, unlock in V3_WEAPON_UNLOCKS do
		if stored[unlock.Id] or level >= unlock.Level then
			own(unlock.Id)
		end
	end
	own(V3_SUB)
	for _, id in storedOrder do
		own(id)
	end

	local items: { [string]: any } = {}
	for index, id in owned do
		items["i" .. tostring(index)] = { ItemId = id, Serial = 0, AcquiredAt = context.Now }
	end
	data.Inventory = { Items = items, NextId = #owned + 1 }

	local first: { [string]: string } = table.clone(V4_STARTER)
	local legacy = if type(data.Loadout) == "table" then data.Loadout else {}
	local weaponSlot = if shortString(legacy.WeaponId) then V4_SLOTS[legacy.WeaponId] else nil
	if weaponSlot ~= nil and seen[legacy.WeaponId] then
		first[weaponSlot] = legacy.WeaponId
	end
	local sub = legacy.SubWeaponId
	if shortString(sub) and V4_SLOTS[sub] == "Utility" and weaponSlot ~= "Utility" and seen[sub] then
		first.Utility = sub
	end
	if shortString(legacy.SpecialId) and V4_SPECIALS[legacy.SpecialId] then
		first.Special = legacy.SpecialId
	end
	local loadouts: { any } = { v4Loadout(first) }
	for _ = 2, V4_LOADOUTS do
		table.insert(loadouts, v4Loadout(V4_STARTER))
	end
	data.Loadouts = loadouts
	data.SelectedLoadout = 1
	data.Favorites = {}
	data.OwnedWeapons = nil
	data.Loadout = nil
	return data
end

--[[
	v4 -> v5 (weapon showroom, 2026-10-08). Adds the store and kill-counter fields: Receipts = {} (store receipt
	ids), GiftTokens = {} (gifts bought and not delivered), WeaponKills = {} (splats per weapon item; the v4 profile
	has no per-weapon history, so counting starts here). PendingGift stays absent. Only adds what is missing
	(additive like v1ToV2), so it stays correct if it ever has to be renumbered. `data` is run()'s private copy.
]]
local function v4ToV5(data: { [string]: any }, _context: MigrationContext): { [string]: any }
	data.SchemaVersion = 5
	if type(data.Receipts) ~= "table" then
		data.Receipts = {}
	end
	if type(data.GiftTokens) ~= "table" then
		data.GiftTokens = {}
	end
	if type(data.WeaponKills) ~= "table" then
		data.WeaponKills = {}
	end
	return data
end

--[[
	v5 -> v6 (weekly quests, 2026-10-10; reference/quests/PLAN.md §8). Adds Quests = { Week = 0, Slots = {},
	LastWeek = {} }: no quests drawn yet (Week 0); QuestService draws the week's quests on the first load, since a
	step must stay pure and must not read QuestConfig / QuestCatalog. Only adds what is missing (additive like
	v4ToV5), so it stays correct if it ever has to be renumbered. `data` is run()'s private copy.
]]
local function v5ToV6(data: { [string]: any }, _context: MigrationContext): { [string]: any }
	data.SchemaVersion = 6
	if type(data.Quests) ~= "table" then
		data.Quests = { Week = 0, Slots = {}, LastWeek = {} }
	end
	return data
end

--[[
	v6 -> v7 (titles build, 2026-10-12; reference/titles/PLAN.md §4.1). Adds EquippedTitle = "" (no title worn). Titles
	are owned as OwnedCosmetics, which every version already has, so nothing else changes; the Developer title is
	granted and equipped by TitleService on load, never by a step (a step must not read tunable config or know who the
	developers are). Only adds what is missing (additive like v5ToV6), so it stays correct if it ever has to be
	renumbered. `data` is run()'s private copy.
]]
local function v6ToV7(data: { [string]: any }, _context: MigrationContext): { [string]: any }
	data.SchemaVersion = 7
	if type(data.EquippedTitle) ~= "string" then
		data.EquippedTitle = ""
	end
	return data
end

--[[
	v7 -> v8 (skin crates build, 2026-10-12; reference/skin_crates/PLAN.md, build/CONTRACT.md §1 A). Adds Crates = {} (no
	crates owned) and CrateLog = {} (no openings yet): nothing to back-fill, crates start at v8. The crate skins are
	ordinary skin copies in Inventory.Items, which every version since v4 has. Only adds what is missing (additive like
	v6ToV7), so it stays correct if it ever has to be renumbered; it never reads CrateConfig (a step must not read
	tunable config). `data` is run()'s private copy.
]]
local function v7ToV8(data: { [string]: any }, _context: MigrationContext): { [string]: any }
	data.SchemaVersion = 8
	if type(data.Crates) ~= "table" then
		data.Crates = {}
	end
	if type(data.CrateLog) ~= "table" then
		data.CrateLog = {}
	end
	return data
end

-- (v9) Frozen here on purpose: the free default skin id (never an item, so never NEW) and the longest Seen key.
local V9_DEFAULT_SKIN = "Default"
local V9_SEEN_KEY_LENGTH = 64

-- The number in an instance id "i<N>" (math.huge for any other form, so those sort last).
local function v9InstanceNumber(id: string): number
	local digits = string.match(id, "^i(%d+)$")
	return if digits ~= nil then (tonumber(digits) or math.huge) else math.huge
end

--[[
	v8 -> v9 (weapons screen build, 2026-10-13, helper S; reference/weapons_redesign/build/CONTRACT.md §2.1). Adds
	Passives = {} (no passive equipped: passives unlock from WeaponKills and the unlocks are never stored) and Seen = {}
	(the NEW-badge keys the player has seen), then marks every skin copy the profile already holds as seen:
	"Skin:<SkinId>" for each copy in Inventory.Items whose SkinId is not the free "Default", unique, in instance order
	(i1, i2, ...), so the skins owned before the Weapons screen don't all show NEW. Only adds what is missing (additive
	like v7ToV8: a stored Seen keeps its keys and only gains the missing skin keys); it reads only the profile's own
	Inventory.Items, never PassiveConfig or ItemCatalog (a step must not read tunable config). `data` is run()'s private
	copy.
]]
local function v8ToV9(data: { [string]: any }, _context: MigrationContext): { [string]: any }
	data.SchemaVersion = 9
	if type(data.Passives) ~= "table" then
		data.Passives = {}
	end
	local seen: { any } = if type(data.Seen) == "table" then data.Seen else {}
	local known: { [any]: boolean } = {}
	for _, key in ipairs(seen) do
		known[key] = true
	end
	local inventory = data.Inventory
	local items: { [any]: any } = if type(inventory) == "table" and type(inventory.Items) == "table" then inventory.Items else {}
	local ids: { string } = {}
	for id, copy in items do
		if type(id) == "string" and type(copy) == "table" and shortString(copy.SkinId) and copy.SkinId ~= V9_DEFAULT_SKIN then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a: string, b: string): boolean
		local na, nb = v9InstanceNumber(a), v9InstanceNumber(b)
		if na ~= nb then
			return na < nb
		end
		return a < b
	end)
	for _, id in ids do
		local key = "Skin:" .. items[id].SkinId
		if #key <= V9_SEEN_KEY_LENGTH and not known[key] then
			known[key] = true
			table.insert(seen, key)
		end
	end
	data.Seen = seen
	return data
end

--[[
	v9 -> v10 (InkShot Inventory build, 2026-10-13, helper S; reference/inventory/build/CONTRACT.md "Consumables"). Adds
	Consumables = {} (no consumables held) and Boosts = {} (no boost used): nothing to back-fill, consumables start at v10.
	Only adds what is missing (additive like v7ToV8: a stored table is kept, anything else becomes empty); it never reads
	ConsumableConfig (a step must not read tunable config). `data` is run()'s private copy.
]]
local function v9ToV10(data: { [string]: any }, _context: MigrationContext): { [string]: any }
	data.SchemaVersion = 10
	if type(data.Consumables) ~= "table" then
		data.Consumables = {}
	end
	if type(data.Boosts) ~= "table" then
		data.Boosts = {}
	end
	return data
end

--[[
	v10 -> v11 (Equip frame v2, 2026-10-14; reference/equip_frame_v2/PLAN.md D7 A). A loadout may now hold an optional
	Random = { [slot] = true } (the slots that roll an owned item at every spawn). Nothing to back-fill: no stored
	loadout has one, so only the version moves (servers before v11 refuse v11 profiles as FutureVersion instead of
	dropping the field). `data` is run()'s private copy.
]]
local function v10ToV11(data: { [string]: any }, _context: MigrationContext): { [string]: any }
	data.SchemaVersion = 11
	return data
end

--[[
	v11 -> v12 (InkShot Settings build: key rebinding, 2026-10-15, session settings-rebind;
	reference/settings_inkshot/build/rebind/CHANGES.md). Adds KeyBinds = {} (nothing rebound). Only adds what is missing
	(additive like v9ToV10: a stored table is kept, anything else becomes empty; ProfileSchema.reconcile repairs the rows);
	it never reads Shared/Input/KeyBinds or InputConfig (a step must not read tunable config). `data` is run()'s private
	copy.
]]
local function v11ToV12(data: { [string]: any }, _context: MigrationContext): { [string]: any }
	data.SchemaVersion = 12
	if type(data.KeyBinds) ~= "table" then
		data.KeyBinds = {}
	end
	return data
end

--[[
	v12 -> v13 (live audit, 2026-11-06; reference/live_audit_2026-11-06/FINDINGS.md #1). Nothing to back-fill: SkinByGun,
	Gems and Missions already exist on v12 profiles saved by builds that know them (reconcile fills the defaults). Only
	the version moves, like v10ToV11, so servers before v13 refuse v13 profiles as FutureVersion instead of dropping
	those fields on their first save. `data` is run()'s private copy.
]]
local function v12ToV13(data: { [string]: any }, _context: MigrationContext): { [string]: any }
	data.SchemaVersion = 13
	return data
end

--[[
	v13 -> v14 (audit 2026-11-13, decision 1; reference/audit_cleanup/findings/server_meta.md #5). The capped, server-only
	PurchaseLog is new. Nothing to back-fill (older purchases are only in Receipts): only the version moves, like v12ToV13;
	ProfileSchema.reconcile gives a profile without one {} without a repair. Servers before v14 refuse v14 profiles as
	FutureVersion instead of dropping the log on their first save. `data` is run()'s private copy.
]]
local function v13ToV14(data: { [string]: any }, _context: MigrationContext): { [string]: any }
	data.SchemaVersion = 14
	return data
end

--[[
	v14 -> v15 (audit 2026-11-13, decision 6; reference/audit_cleanup/findings/server_match.md #2). The profile-backed ranked
	record (Ranked) is new. Nothing to back-fill (ranked records lived only in server memory): only the version moves, like
	v13ToV14; ProfileSchema.reconcile leaves a profile without one as it is (no repair). Servers before v15 refuse v15 profiles
	as FutureVersion instead of dropping the record on their first save. `data` is run()'s private copy.
]]
local function v14ToV15(data: { [string]: any }, _context: MigrationContext): { [string]: any }
	data.SchemaVersion = 15
	return data
end

Migrations.Steps = table.freeze({
	[0] = v0ToV1,
	[1] = v1ToV2,
	[2] = v2ToV3,
	[3] = v3ToV4,
	[4] = v4ToV5,
	[5] = v5ToV6,
	[6] = v6ToV7,
	[7] = v7ToV8,
	[8] = v8ToV9, -- (weapons screen build, 2026-10-13)
	[9] = v9ToV10, -- (InkShot Inventory build, 2026-10-13)
	[10] = v10ToV11, -- (Equip frame v2, 2026-10-14)
	[11] = v11ToV12, -- (InkShot Settings build: key rebinding, 2026-10-15)
	[12] = v12ToV13, -- (live audit: version-only bump that protects SkinByGun / Gems / Missions, 2026-11-06)
	[13] = v13ToV14, -- (audit 2026-11-13, decision 1) version-only bump that protects the PurchaseLog
	[14] = v14ToV15, -- (audit 2026-11-13, decision 6) version-only bump that protects the ranked record
}) :: { [number]: (data: { [string]: any }, context: MigrationContext) -> { [string]: any } }

-- The schema version of a stored profile table (0 when absent), or nil when it is malformed.
function Migrations.getVersion(data: any): number?
	if type(data) ~= "table" then
		return nil
	end
	local version = data.SchemaVersion
	if version == nil then
		return 0
	end
	if Util.isInteger(version) and version >= 0 then
		return version
	end
	return nil
end

-- Migrates `data` to CurrentVersion (see MigrationResult). Never modifies `data`.
function Migrations.run(data: any, context: MigrationContext): MigrationResult
	local version = Migrations.getVersion(data)
	if version == nil then
		return {
			Data = nil,
			FromVersion = -1,
			ToVersion = -1,
			Future = false,
			Error = "profile is not a table or has an invalid SchemaVersion",
		}
	end
	local fromVersion: number = version
	if fromVersion > Migrations.CurrentVersion then
		return { Data = Util.deepCopy(data), FromVersion = fromVersion, ToVersion = fromVersion, Future = true, Error = nil }
	end

	local current = Util.deepCopy(data)
	local at = fromVersion
	while at < Migrations.CurrentVersion do
		local step = Migrations.Steps[at]
		if step == nil then
			return {
				Data = nil,
				FromVersion = fromVersion,
				ToVersion = at,
				Future = false,
				Error = string.format("no migration step from version %d", at),
			}
		end
		local ok, result = pcall(step, current, context)
		if not ok then
			return {
				Data = nil,
				FromVersion = fromVersion,
				ToVersion = at,
				Future = false,
				Error = string.format("migration %d -> %d failed: %s", at, at + 1, tostring(result)),
			}
		end
		if type(result) ~= "table" or result.SchemaVersion ~= at + 1 then
			return {
				Data = nil,
				FromVersion = fromVersion,
				ToVersion = at,
				Future = false,
				Error = string.format("migration %d -> %d did not produce SchemaVersion %d", at, at + 1, at + 1),
			}
		end
		current = result
		at += 1
	end
	return { Data = current, FromVersion = fromVersion, ToVersion = at, Future = false, Error = nil }
end

return Migrations
