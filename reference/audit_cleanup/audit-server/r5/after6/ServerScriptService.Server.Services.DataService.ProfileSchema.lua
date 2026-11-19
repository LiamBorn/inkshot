--!strict
--[[
	DataService/ProfileSchema — the stored profile (schema v15: CurrentVersion = Migrations.CurrentVersion; audit 2026-11-13, round 5: server_meta#55):
	defaults for new players, repair of
	loaded data (reconcile), strict validation after every server mutation, the migration entry
	point, and the Types/Player.ProfileView sent to the owner.

	Stored profile (server-only; the view is a subset; each field below says the version that added it):
	  SchemaVersion, Level, Xp (progress inside the level), TotalXp (lifetime), Currency (= coins),
	  OwnedCosmetics, Settings, Stats { Matches, Wins, Kills, Deaths, TurfInked },
	  Medals { [medalId]: count }, RecentMatchIds (reward idempotency), CreatedAt, LastLoginAt, Logins,
	  RecentMatches (v2, Chat 27B: MatchHistory summaries shown in PROFILE, newest first),
	  (v4, wave H, Chat 35)
	  Loadouts[1..4] = { Primary, Secondary, Utility, Special, Skins = { [slot] = SkinId }, Random? = { [slot] = true } },
	    (v11, 2026-10-14, Equip frame v2) Random = { [slot or "Special"] = true }: the slots that roll an owned item at every spawn
	  SelectedLoadout (1-4),
	  Inventory = { Items = { [instanceId] = { ItemId, SkinId?, Serial, AcquiredAt } }, NextId },
	  Favorites = { instanceId },
	  (v5, weapon showroom 2026-10-08: StoreService and the per-weapon kill counter, PLAN §§9-10, S18)
	  Receipts = { receiptId } (the newest MaxReceipts store receipts this profile was granted, oldest
	    first: a product's PurchaseId, "gift:<PurchaseId>" for a received gift; receipt idempotency),
	  GiftTokens = { { BundleId, PurchaseId, At, RecipientUserId? } } (gift products bought and not
	    delivered yet; RecipientUserId while a delivery is still being retried),
	  PendingGift = { BundleId, RecipientUserId, Expires }? (the gift being prompted: the next gift
	    receipt of BundleId goes to RecipientUserId until Expires),
	  WeaponKills = { [itemId]: count } (all-time splats per weapon / sub item, any skin; ProgressionService).
	  (v6, weekly quests 2026-10-10, reference/quests/CONTRACT.md §2; QuestService is its only writer)
	  Quests = { Week (the quest week the slots belong to, Shared/Quests/QuestWeek; 0 = never drawn),
	    Slots = { at most MaxQuestSlots Shared/Quests/QuestDraw.Slot: Template, Tier, Variant { Weapon? }, Text,
	    Target, Progress (0..Target), Reward { Kind, Amount }, DoneAt (unix, 0 = not done), Paid },
	    LastWeek = { the previous draw's template ids } }. The owner view (ProfileView.Quests) drops Template,
	    Variant and LastWeek and adds Enabled and ResetsAt.
	  (v7, titles build 2026-10-12, reference/titles/build/CONTRACT.md §2; TitleService is its only writer)
	  EquippedTitle = the Shared/Config/TitleConfig id worn over the head, "" = none. Titles are owned as OwnedCosmetics
	    (ItemCatalog Slot "Title"); reconcile keeps EquippedTitle only when it is a known title the profile owns (so an
	    unknown, unowned or not-granted Developer id becomes ""), and validate refuses anything else. The owner view
	    carries it as ProfileView.EquippedTitle.
	  (v8, skin crates build 2026-10-12, reference/skin_crates/build/CONTRACT.md §1 A; CrateService is its only writer)
	  Crates = { [CrateId]: count } (unopened crates: known Shared/Config/CrateConfig ids only, whole counts in
	    0..MaxCratesOwned = CrateConfig.MaxOwned), CrateLog = { { At, CrateId, SkinId, Rarity, Dupe, Refund } } (the
	    newest MaxCrateLog = CrateConfig.LogSize openings, oldest first: append at the end, drop from the front). Crate
	    skins are ordinary skin copies in Inventory.Items. reconcile drops unknown crate ids, turns a negative / NaN count
	    into 0, floors and clamps counts, drops unreadable log entries and trims the log; validate refuses anything else.
	    The owner view carries the counts as ProfileView.Crates (the log stays server-only).
	  (v9, weapons screen build 2026-10-13, reference/weapons_redesign/build/CONTRACT.md §2.1; InventoryService is its
	  only writer)
	  Passives = { [ItemId]: { PassiveId } } (the Shared/Config/PassiveConfig passives equipped per weapon, at most
	    PassiveConfig.Slots each, kept in every loadout; whether they are unlocked comes from WeaponKills and is never
	    stored), Seen = { key } (the NEW-badge keys the player has seen: "Skin:<SkinId>", "Passive:<ItemId>.<PassiveId>";
	    oldest first, at most MaxSeen = PassiveConfig.MaxSeen). reconcile keeps only PassiveConfig weapons and their own
	    passive ids (stored order, no duplicates, at most Slots, empty lists dropped; unlocks are not checked) and the
	    newest MaxSeen unique short keys; validate refuses anything else. The owner view carries both as
	    ProfileView.Passives and ProfileView.Seen (copies).
	  (v10, InkShot Inventory build 2026-10-13, reference/inventory/build/CONTRACT.md "Consumables"; ConsumableService and
	  QuestService (quest rewards) write it, ProgressionService reads the boosts)
	  Consumables = { [ItemId]: count } (Shared/Config/ConsumableConfig ids only, whole counts in 0..MaxConsumablesOwned =
	    ConsumableConfig.MaxOwned; a used-up item may stay at 0), Boosts = { Xp: unixUntil?, Coins: unixUntil? } (the 2×
	    boosts' end times, whole unix seconds in 0..MaxBoostUntil; a past time is an ended boost and is kept). reconcile
	    drops unknown ids / kinds and floors and clamps the numbers (a bad count becomes 0, a bad time is dropped); validate
	    refuses anything else. The owner view carries both as ProfileView.Consumables and ProfileView.Boosts (copies).
	(v12, InkShot Settings build: key rebinding 2026-10-15, reference/settings_inkshot/build/rebind/CHANGES.md; DataService's
	RequestSaveKeyBinds is its only writer)
	  KeyBinds = { [ActionId]: { KeyName } } (the CONTROLS tab's rebound keyboard / mouse keys: only the
	    Shared/Input/KeyBinds rows that differ from the defaults, 0..2 key names each, no key twice; {} = nothing rebound,
	    a row's {} = it has no key). reconcile keeps it as KeyBinds.sanitize makes it (unknown rows, bad or reserved names
	    and repeats dropped, rows equal to the defaults left out); validate refuses anything KeyBinds.validateBinds refuses.
	    The owner view carries a copy as ProfileView.KeyBinds.
	(2026-10-30, minimal Weapons screen W3 ★A, option b: ADDITIVE at v12, no version bump and no migration, so a rolled-back
	server simply drops it; reference/lobby_minimal/build/weapons/CHANGES.md; InventoryService's RequestWearSkin is its
	only writer)
	  SkinByGun = { [ItemId]: SkinId } (the skin worn per gun; only skins other than "Default", absent = "Default"; at most
	    MaxSkinGuns). A profile saved before it has none: reconcile makes it {} WITHOUT a repair, and validate accepts it
	    absent. reconcile keeps the short-string pairs (structural, like loadout skins: InventoryService checks the gun, the
	    skin and ownership when one is worn and at every spawn). The owner view carries a copy as ProfileView.SkinByGun.
	(2026-11-04, Shop build shop-systems, shared with the Missions build: ADDITIVE at v12 like SkinByGun, no version bump and
	no migration, so a rolled-back server simply drops it; reference/shop/build/systems/CHANGES.md; DataService/Gems is the
	one write rule, used inside Update mutators, and DataService:AddGems its one-update wrapper)
	  Gems = the gem balance, a whole number in 0..MaxGems (= ProgressionConfig.CurrencyMax). A profile saved before it
	    has none: reconcile makes it 0 WITHOUT a repair (a bad value is floored / clamped, NaN becomes 0) and validate accepts it
	    absent. The owner view carries it as ProfileView.Gems (0 when absent).
(2026-11-04, Missions build ms-systems: ADDITIVE at v12 like Gems, no version bump and no migration, so a rolled-back server
simply drops it; reference/missions/build/ms-systems/CHANGES.md; MissionsService is its only writer)
(audit 2026-11-12, server_meta#1) Id-keyed fields (Crates, Consumables, Boosts, Passives, EquippedTitle) keep ids this build
does not know (a newer build's or a retired config's): reconcile and validate check only shape and range (MaxCrateKinds,
MaxConsumableKinds, MaxBoostKinds, MaxPassiveWeapons), the owning services ignore unknown ids and the owner view lists
known ids only. Where the notes above say reconcile "drops unknown ids", it now keeps them.
(2026-11-06, live audit: v13 is a version-only bump, Migrations v12ToV13. "A rolled-back server simply drops it" was a
live data loss: an older build still running after a publish erased SkinByGun / Gems / Missions on its first save.
Servers before v13 now refuse v13 profiles as FutureVersion. RULE: a new top-level field = a version bump + a step.)
	  Missions = the daily challenges, the specials' claims, RESET and the season track (Shared/Missions/MissionsStore: Day,
	    Daily, LastDay, ResetDay, Special, Track). A profile saved before it has none: reconcile keeps it absent WITHOUT a
	    repair (MissionsService draws the first day on load) and validate accepts it absent; reconcile / validate are
	    MissionsStore's. The owner view carries it as ProfileView.Missions (Shared/Missions/MissionsView; nil until drawn).
(audit 2026-11-13, decision 1, server_meta#5: v14, a version-only bump, Migrations v13ToV14; StoreService/Store.logPurchase
is its only writer, inside the update that records the buyer's receipt)
	  PurchaseLog = { { At, PurchaseId, ProductId, Robux, Kind, Id, Grant } } (one row per Robux purchase the player made:
	    the receipt's PurchaseId and ProductId, Robux = its CurrencySpent, Kind "Buy" | "Gift" | "Pack" | "Deal", Id the
	    bundle / pack / deal id or the gift's ref, Grant a short text: the bundle id, the deal's skin id, "Gems:<n>",
	    "Coins:<n>", "GiftToken" or "Refund:<gems>"; the newest MaxPurchaseLog (= MaxReceipts), oldest first). A profile
	    saved before v14 has none: reconcile makes it {} WITHOUT a repair and validate accepts it absent. reconcile drops
	    unreadable rows (a bad time -> now, a bad number -> 0) and trims the log; validate refuses anything else.
	    Server-only: the owner view never carries it (support requests and refund notices are matched against it).
(audit 2026-11-13, decision 6, server_match#2: v15, a version-only bump, Migrations v14ToV15; RankedService is its only writer,
through DataService:Update (RankedService/RankedProfile), while RankedConfig.Storage.UseDataStores and UseProfile are on)
	  Ranked = the ranked record (RankedService/RankedRecord: rating, visible rank, placements, season and career stats, the
	    abandon penalty, RecentMatchIds so a match counts once, history, pending season rewards). Absent until the player's
	    first ranked match: reconcile keeps it absent WITHOUT a repair, normalises a stored table with RankedRecord.reconcile
	    and drops anything else; validate accepts it absent or as a record RankedRecord.reconcile keeps as it is. Server-only:
	    the owner view never carries it (RankedStatus does).
	Every owned weapon / skin is an item instance (one per copy); Serial is its number in the exists
	count of its key (ItemCatalog.KeyOf), 0 while not numbered yet (InventoryService numbers copies).
	Structural only: whether items exist / are owned / fit their slots is InventoryService's job.
	Owner: Chat 20 (v4: Chat 35; v5: weapon showroom stream B; v6: weekly quests build, server helper, 2026-10-10;
	v7: titles build, helper A, 2026-10-12; v8: skin crates build, helper A, 2026-10-12; v9: weapons screen build,
	helper S, 2026-10-13; v10: InkShot Inventory build, helper S, 2026-10-13; SkinByGun: minimal Weapons screen W3,
	lm-weapons, 2026-10-30; Gems: Shop build shop-systems, 2026-11-04; Missions: Missions build ms-systems, 2026-11-04).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatTypes = require(ReplicatedStorage.Shared.Types.Combat)
local ConsumableConfig = require(ReplicatedStorage.Shared.Config.ConsumableConfig)
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds) -- (v12, key rebinding)
local MissionsStore = require(game:GetService("ServerScriptService").Server.Services.MissionsService.MissionsStore) -- (2026-11-04, Missions build)
local MissionsView = require(ReplicatedStorage.Shared.Missions.MissionsView) -- (2026-11-04, Missions build)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local PassiveConfig: any = require(ReplicatedStorage.Shared.Config.PassiveConfig) -- (v9) its helpers are untyped
local PlayerTypes = require(ReplicatedStorage.Shared.Types.Player)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local QuestWeek = require(ReplicatedStorage.Shared.Quests.QuestWeek)
local TitleConfig = require(ReplicatedStorage.Shared.Config.TitleConfig)
local TableUtil = require(ReplicatedStorage.Shared.Utilities.TableUtil)
local DataConfig = require(script.Parent.DataConfig)
local MatchHistory = require(script.Parent.MatchHistory)
local Migrations = require(script.Parent.Migrations)
local SettingsSchema = require(script.Parent.SettingsSchema)
local Util = require(script.Parent.Util)
local RankedRecord = require(script.Parent.Parent.RankedService.RankedRecord) -- (v15, audit 2026-11-13, decision 6) the record's one shape

type Loadout = CombatTypes.Loadout
type PlayerSettings = PlayerTypes.PlayerSettings
type ProfileStats = PlayerTypes.ProfileStats
type ProfileView = PlayerTypes.ProfileView
type MatchSummary = PlayerTypes.MatchSummary
type InventoryView = PlayerTypes.InventoryView
type InventoryItemView = PlayerTypes.InventoryItemView
type LoadoutSlots = PlayerTypes.LoadoutSlots
type QuestsView = PlayerTypes.QuestsView
type QuestSlotView = PlayerTypes.QuestSlotView

-- (v4) One loadout as stored. Skins: slot name -> skin id (may omit slots: the default skin is shown).
export type LoadoutData = {
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string },
	Random: { [string]: boolean }?, -- (v11, Equip frame v2) slots ("Primary" ... "Special") -> true; absent = none
}

-- (v4) One owned copy.
export type ItemInstance = {
	ItemId: string,
	SkinId: string?,
	Serial: number, -- 0 = not numbered yet
	AcquiredAt: number, -- unix seconds
}

export type InventoryData = {
	Items: { [string]: ItemInstance },
	NextId: number, -- the next instance id is "i" .. NextId
}

-- (v5) A gift product the profile bought and has not delivered yet (StoreService).
export type GiftToken = {
	BundleId: string,
	PurchaseId: string, -- the gift product's receipt
	At: number, -- unix seconds
	RecipientUserId: number?, -- a delivery to this user is still being retried; nil = kept for the owner to send
}

-- (v5) The gift being prompted: the next gift receipt of BundleId goes to RecipientUserId (until Expires).
export type PendingGift = {
	BundleId: string,
	RecipientUserId: number,
	Expires: number, -- unix seconds
}

-- (v6, weekly quests 2026-10-10) One quest of the week as stored (the Shared/Quests/QuestDraw.Slot shape).
export type QuestSlot = {
	Template: string, -- Shared/Config/QuestCatalog template id
	Tier: string, -- QuestConfig.Tiers entry
	Variant: { Weapon: string? }, -- what the draw filled in ("$weapon" templates)
	Text: string,
	Target: number,
	Progress: number, -- 0..Target (Round-scoped quests: the best round so far)
	Reward: { Kind: string, Amount: number },
	DoneAt: number, -- unix seconds it completed, 0 = not yet
	Paid: boolean, -- the reward is in the profile
}

-- (v6) The week's quests.
export type QuestsData = {
	Week: number, -- Shared/Quests/QuestWeek week the slots belong to; 0 = never drawn
	Slots: { QuestSlot },
	LastWeek: { string }, -- the previous draw's template ids (avoided by the next draw)
}

-- (v8, skin crates) One opened crate in the CrateLog (CrateService appends; oldest first).
export type CrateLogEntry = {
	At: number, -- unix seconds
	CrateId: string, -- the Shared/Config/CrateConfig crate opened
	SkinId: string, -- the ItemCatalog skin it dropped
	Rarity: string, -- its tier (CrateConfig.Tiers)
	Dupe: boolean, -- already owned: refunded, not granted again
	Refund: number, -- coins refunded (0 unless Dupe)
}

-- (v14, audit 2026-11-13, decision 1) One Robux purchase in the PurchaseLog (StoreService/Store.logPurchase appends; oldest first).
export type PurchaseLogEntry = {
	At: number, -- unix seconds
	PurchaseId: string, -- the receipt's PurchaseId (also in Receipts)
	ProductId: number, -- the developer product bought (0 = a Studio test purchase)
	Robux: number, -- the receipt's CurrencySpent
	Kind: string, -- "Buy" (a bundle), "Gift" (a bundle / deal / pack gift), "Pack", "Deal"
	Id: string, -- the bundle / pack / deal id, or the gift's ref ("Deal:<id>" / "Pack:<id>"; "Tier:<rarity>" refunded)
	Grant: string, -- the bundle id, the deal's skin id, "Gems:<n>", "Coins:<n>", "GiftToken", "Refund:<gems>"
}

export type ProfileData = {
	SchemaVersion: number,
	Level: number,
	Xp: number,
	TotalXp: number,
	Currency: number,
	OwnedCosmetics: { string },
	Settings: PlayerSettings,
	Stats: ProfileStats,
	Medals: { [string]: number },
	RecentMatchIds: { string },
	CreatedAt: number,
	LastLoginAt: number,
	Logins: number,
	RecentMatches: { MatchSummary }, -- (v2, Chat 27B) newest first
	Loadouts: { LoadoutData }, -- (v4) exactly ItemCatalog.LoadoutCount
	SelectedLoadout: number, -- (v4) 1..LoadoutCount
	Inventory: InventoryData, -- (v4)
	Favorites: { string }, -- (v4) instance ids
	Receipts: { string }, -- (v5) store receipt ids, oldest first
	GiftTokens: { GiftToken }, -- (v5)
	PendingGift: PendingGift?, -- (v5)
	WeaponKills: { [string]: number }, -- (v5) item id -> all-time splats
	Quests: QuestsData, -- (v6) the week's quests (QuestService)
	EquippedTitle: string, -- (v7) the worn TitleConfig id, "" = none (TitleService)
	Crates: { [string]: number }, -- (v8) unopened crates per CrateConfig id (CrateService)
	CrateLog: { CrateLogEntry }, -- (v8) the newest MaxCrateLog openings, oldest first (CrateService)
	Passives: { [string]: { string } }, -- (v9) equipped PassiveConfig passive ids per weapon item id (InventoryService)
	Seen: { string }, -- (v9) the NEW-badge keys already seen, oldest first (InventoryService)
	Consumables: { [string]: number }, -- (v10) consumables held per ConsumableConfig id (ConsumableService, QuestService)
	Boosts: { [string]: number }, -- (v10) "Xp" / "Coins" -> unix seconds the 2× boost runs until (ConsumableService)
	KeyBinds: { [string]: { string } }, -- (v12) rebound keys: Shared/Input/KeyBinds rows that differ from the defaults
	SkinByGun: { [string]: string }?, -- (2026-10-30, W3; additive at v12) the skin worn per gun (InventoryService)
	Gems: number?, -- (2026-11-04, Shop build; additive at v12) the gem balance, 0..MaxGems (DataService/Gems)
	Missions: any?, -- (2026-11-04, Missions build; additive at v12) dailies, specials, RESET, track (Shared/Missions/MissionsStore)
	PurchaseLog: { PurchaseLogEntry }?, -- (v14, audit 2026-11-13, decision 1) the Robux purchases, oldest first (server-only)
	Ranked: RankedRecord.Record?, -- (v15, audit 2026-11-13, decision 6) the ranked record, absent until the first ranked match (server-only)
}

-- Server data merged into the owner view (DataService fills it).
export type ViewExtras = {
	Exists: { [string]: number }?,
}

export type LoadedProfile = {
	Data: ProfileData?,
	FromVersion: number,
	Migrated: boolean,
	Future: boolean, -- stored by a newer server: Data is a best-effort read-only interpretation
	Repairs: { string },
	Error: string?,
}

local ProfileSchema = {}

ProfileSchema.CurrentVersion = Migrations.CurrentVersion
ProfileSchema.InventoryViewVersion = 1

local STAT_KEYS = { "Matches", "Wins", "Kills", "Deaths", "TurfInked" }
local SLOT_KEYS = { "Primary", "Secondary", "Utility", "Special" }
local SKIN_SLOTS = ItemCatalog.SlotNames
local ID_LENGTH = ItemCatalog.MaxIdLength
local INSTANCE_ID_LENGTH = 16
local LEVEL = ProgressionConfig.Level
local LOADOUT_COUNT = ItemCatalog.LoadoutCount

-- (v5, weapon showroom 2026-10-08) Store and kill-counter bounds (StoreService and ProgressionService read them).
ProfileSchema.MaxReceipts = 200 -- the newest receipt ids kept (older ones are dropped first)
ProfileSchema.ReceiptIdLength = 128
ProfileSchema.MaxGiftTokens = 50
-- (audit 2026-11-12, server_meta#25 #26) a paid receipt always fits: prompts stop at MaxGiftTokens, the stored list
-- may hold this many (a purchase that turns into a token, gift receipts that were already in flight)
ProfileSchema.MaxGiftTokensStored = ProfileSchema.MaxGiftTokens + 10
ProfileSchema.MaxWeaponKillKinds = 32
local MAX_USER_ID = 2 ^ 53 -- Studio test players have negative user ids
-- (v6, weekly quests) Quest bounds (QuestService reads them): slots a week and LastWeek ids, the stored text.
ProfileSchema.MaxQuestSlots = QuestConfig.SlotsPerWeek
ProfileSchema.QuestTextLength = 80
-- (v8, skin crates) Crate bounds (CrateService reads them): the most of one crate a profile holds, the openings logged.
ProfileSchema.MaxCratesOwned = CrateConfig.MaxOwned
ProfileSchema.MaxCrateLog = CrateConfig.LogSize
-- (v9, weapons screen) Passive / Seen bounds (InventoryService reads them): weapons with passives stored, Seen keys kept,
-- the longest Seen key.
ProfileSchema.MaxPassiveWeapons = 16
ProfileSchema.MaxSeen = PassiveConfig.MaxSeen
ProfileSchema.SeenKeyLength = 64
-- (v10, Inventory build) Consumable bounds (ConsumableService reads them): the most of one item, the latest boost end.
ProfileSchema.MaxConsumablesOwned = ConsumableConfig.MaxOwned
ProfileSchema.MaxBoostUntil = 2 ^ 32 -- unix seconds (year 2106)
-- (audit 2026-11-12, server_meta#1) Id-keyed fields keep ids this build does not know (a crate, consumable or boost kind
-- from a newer build, or one a rolled-back config dropped): these caps bound the kinds stored (known ids kept first).
ProfileSchema.MaxCrateKinds = 64
ProfileSchema.MaxConsumableKinds = 64
ProfileSchema.MaxBoostKinds = 16
-- (2026-10-30, W3) SkinByGun bound: guns with a worn skin stored (more than the arsenal holds)
ProfileSchema.MaxSkinGuns = 64
-- (2026-11-04, Shop build) Gems bound: the most gems a profile holds (the coin cap; DataService/Gems clamps grants to it)
ProfileSchema.MaxGems = ProgressionConfig.CurrencyMax
-- (audit 2026-11-13, decision 1) PurchaseLog bounds (StoreService reads them): the purchases logged (as many as the receipts
-- kept), the longest Kind / Id / Grant text.
ProfileSchema.MaxPurchaseLog = ProfileSchema.MaxReceipts
ProfileSchema.PurchaseLogTextLength = 64

-- Every stored top-level field (anything else is dropped by reconcile and refused by validate).
local KNOWN_FIELDS: { [string]: boolean } = {
	SchemaVersion = true,
	Level = true,
	Xp = true,
	TotalXp = true,
	Currency = true,
	OwnedCosmetics = true,
	Settings = true,
	Stats = true,
	Medals = true,
	RecentMatchIds = true,
	CreatedAt = true,
	LastLoginAt = true,
	Logins = true,
	RecentMatches = true,
	Loadouts = true,
	SelectedLoadout = true,
	Inventory = true,
	Favorites = true,
	Receipts = true,
	GiftTokens = true,
	PendingGift = true,
	WeaponKills = true,
	Quests = true,
	EquippedTitle = true, -- (v7, titles build)
	Crates = true, -- (v8, skin crates build)
	CrateLog = true, -- (v8, skin crates build)
	Passives = true, -- (v9, weapons screen build)
	Seen = true, -- (v9, weapons screen build)
	Consumables = true, -- (v10, Inventory build)
	Boosts = true, -- (v10, Inventory build)
	KeyBinds = true, -- (v12, key rebinding)
	SkinByGun = true, -- (2026-10-30, W3; additive at v12)
	Gems = true, -- (2026-11-04, Shop build; additive at v12)
	Missions = true, -- (2026-11-04, Missions build; additive at v12)
	PurchaseLog = true, -- (v14, audit 2026-11-13, decision 1)
	Ranked = true, -- (v15, audit 2026-11-13, decision 6)
}

-- (audit 2026-11-12) Every stored top-level field, sorted (Audit/Server's resetdata spec checks each one is classified).
function ProfileSchema.knownFields(): { string }
	local list: { string } = {}
	for key in KNOWN_FIELDS do
		table.insert(list, key)
	end
	table.sort(list)
	return list
end

local function isSkinSlot(key: any): boolean
	return type(key) == "string" and table.find(SKIN_SLOTS, key) ~= nil
end

local function startOwned(kind: string): { string }
	local items = {}
	for _, item in ItemCatalog.Items do
		if item.Kind == kind and item.StartOwned then
			table.insert(items, item)
		end
	end
	table.sort(items, function(a, b)
		return a.SortOrder < b.SortOrder
	end)
	local ids: { string } = {}
	for _, item in items do
		table.insert(ids, item.Id)
	end
	return ids
end

-- The starter loadout with every slot's default skin.
function ProfileSchema.starterLoadout(): LoadoutData
	local source = ItemCatalog.StarterLoadout
	local skins: { [string]: string } = {}
	for _, slot in SKIN_SLOTS do
		local skin = ItemCatalog.DefaultSkinOf((source :: any)[slot])
		if skin ~= nil then
			skins[slot] = skin
		end
	end
	return {
		Primary = source.Primary,
		Secondary = source.Secondary,
		Utility = source.Utility,
		Special = source.Special,
		Skins = skins,
	}
end

local function emptyStats(): ProfileStats
	return { Matches = 0, Wins = 0, Kills = 0, Deaths = 0, TurfInked = 0 }
end

-- The starter copies (one per starter item), unnumbered.
local function starterInventory(now: number): InventoryData
	local items: { [string]: ItemInstance } = {}
	local nextId = 1
	for _, itemId in ItemCatalog.StarterItems do
		items["i" .. tostring(nextId)] = { ItemId = itemId, Serial = 0, AcquiredAt = now }
		nextId += 1
	end
	return { Items = items, NextId = nextId }
end

-- A brand-new profile (level 1, the starter items and loadouts, start-owned cosmetics, default settings).
function ProfileSchema.new(now: number): ProfileData
	local loadouts: { LoadoutData } = {}
	for _ = 1, LOADOUT_COUNT do
		table.insert(loadouts, ProfileSchema.starterLoadout())
	end
	return {
		SchemaVersion = ProfileSchema.CurrentVersion,
		Level = LEVEL.Start,
		Xp = 0,
		TotalXp = 0,
		Currency = 0,
		OwnedCosmetics = startOwned("Cosmetic"),
		Settings = SettingsSchema.defaults(),
		Stats = emptyStats(),
		Medals = {},
		RecentMatchIds = {},
		CreatedAt = now,
		LastLoginAt = now,
		Logins = 0,
		RecentMatches = {},
		Loadouts = loadouts,
		SelectedLoadout = 1,
		Inventory = starterInventory(now),
		Favorites = {},
		Receipts = {},
		GiftTokens = {},
		PendingGift = nil,
		WeaponKills = {},
		Quests = { Week = 0, Slots = {}, LastWeek = {} }, -- (v6) QuestService draws on load
		EquippedTitle = TitleConfig.None, -- (v7) no title (TitleService equips Developer for developers on load)
		Crates = {}, -- (v8) no crates
		CrateLog = {}, -- (v8) no openings
		Passives = {}, -- (v9) no passive equipped
		Seen = {}, -- (v9) nothing seen yet
		Consumables = {}, -- (v10) no consumables
		Boosts = {}, -- (v10) no boost used
		KeyBinds = {}, -- (v12) nothing rebound
		SkinByGun = {}, -- (2026-10-30, W3) every gun wears "Default"
		Gems = 0, -- (2026-11-04, Shop build) no gems
		PurchaseLog = {}, -- (v14, audit 2026-11-13, decision 1) no Robux purchase yet
		-- (v15, audit 2026-11-13, decision 6) no Ranked: it stays absent until the first ranked match
	}
end

local function wholeInRange(value: any, low: number, high: number): number?
	if not MathUtil.isFinite(value) then
		return nil
	end
	return math.clamp(math.floor(value), low, high)
end

-- The number in an instance id "i<N>" (0 when it has another form).
local function instanceNumber(id: string): number
	local digits = string.match(id, "^i(%d+)$")
	return if digits ~= nil then (tonumber(digits) or 0) else 0
end

-- A loadout repaired field by field (bad ids -> the starter's, bad skin entries dropped).
local function reconcileLoadout(raw: any): (LoadoutData, boolean)
	local starter = ProfileSchema.starterLoadout()
	if type(raw) ~= "table" then
		return starter, true
	end
	local changed = false
	local result: { [string]: any } = {}
	for _, key in SLOT_KEYS do
		if Util.isShortString(raw[key], ID_LENGTH) then
			result[key] = raw[key]
		else
			result[key] = (starter :: any)[key]
			changed = true
		end
	end
	local skins: { [string]: string } = {}
	if type(raw.Skins) == "table" then
		for slot, skin in raw.Skins do
			if isSkinSlot(slot) and Util.isShortString(skin, ID_LENGTH) then
				skins[slot] = skin
			else
				changed = true
			end
		end
	else
		changed = true
	end
	result.Skins = skins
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
	return (result :: any) :: LoadoutData, changed
end

local INSTANCE_FIELDS: { [string]: boolean } = { ItemId = true, SkinId = true, Serial = true, AcquiredAt = true }

local function validInstance(value: any): boolean
	return type(value) == "table"
		and Util.isShortString(value.ItemId, ID_LENGTH)
		and (value.SkinId == nil or Util.isShortString(value.SkinId, ID_LENGTH))
		and Util.isInteger(value.Serial)
		and value.Serial >= 0
		and MathUtil.isFinite(value.AcquiredAt)
		and value.AcquiredAt >= 0
end

-- A stored copy repaired (a bad serial -> 0 = numbered again, a bad time -> now), or nil when its
-- identity (ItemId / SkinId) is unreadable.
local function repairInstance(value: any, now: number): (ItemInstance?, boolean)
	if type(value) ~= "table" or not Util.isShortString(value.ItemId, ID_LENGTH) then
		return nil, true
	end
	if value.SkinId ~= nil and not Util.isShortString(value.SkinId, ID_LENGTH) then
		return nil, true
	end
	local changed = false
	local serial = value.Serial
	if not (Util.isInteger(serial) and serial >= 0) then
		serial = 0
		changed = true
	end
	local acquiredAt = value.AcquiredAt
	if not (MathUtil.isFinite(acquiredAt) and acquiredAt >= 0) then
		acquiredAt = now
		changed = true
	end
	for key in value do
		if not INSTANCE_FIELDS[key] then
			changed = true
		end
	end
	return { ItemId = value.ItemId, SkinId = value.SkinId, Serial = serial, AcquiredAt = acquiredAt }, changed
end

local function reconcileInventory(raw: any, now: number): (InventoryData, boolean)
	local changed = type(raw) ~= "table"
	local source: { [string]: any } = if type(raw) == "table" then raw else {}
	local items: { [string]: ItemInstance } = {}
	local highest = 0
	local count = 0
	if type(source.Items) == "table" then
		local ids: { string } = {}
		for id in source.Items do
			if Util.isShortString(id, INSTANCE_ID_LENGTH) then
				table.insert(ids, id)
			else
				changed = true
			end
		end
		table.sort(ids)
		for _, id in ids do
			local copy, repaired = repairInstance(source.Items[id], now)
			changed = changed or repaired
			if copy ~= nil and count < DataConfig.MaxInventoryItems then
				count += 1
				items[id] = copy
				highest = math.max(highest, instanceNumber(id))
			else
				changed = true
			end
		end
	else
		changed = true
	end
	for key in source do
		if key ~= "Items" and key ~= "NextId" then
			changed = true
		end
	end
	local nextId = if Util.isInteger(source.NextId) and source.NextId >= 1 then source.NextId else 1
	if nextId <= highest then
		nextId = highest + 1
	end
	changed = changed or nextId ~= source.NextId
	return { Items = items, NextId = nextId }, changed
end

-- (v5) A user id: a whole number other than 0 (Studio test players are negative).
local function validUserId(value: any): boolean
	return Util.isInteger(value) and value ~= 0 and math.abs(value) <= MAX_USER_ID
end

local TOKEN_FIELDS: { [string]: boolean } = { BundleId = true, PurchaseId = true, At = true, RecipientUserId = true }
local PENDING_FIELDS: { [string]: boolean } = { BundleId = true, RecipientUserId = true, Expires = true }

local function validToken(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	for key in value do
		if not TOKEN_FIELDS[key] then
			return false
		end
	end
	return Util.isShortString(value.BundleId, ID_LENGTH)
		and Util.isShortString(value.PurchaseId, ProfileSchema.ReceiptIdLength)
		and MathUtil.isFinite(value.At)
		and value.At >= 0
		and (value.RecipientUserId == nil or validUserId(value.RecipientUserId))
end

local function validPendingGift(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	for key in value do
		if not PENDING_FIELDS[key] then
			return false
		end
	end
	return Util.isShortString(value.BundleId, ID_LENGTH)
		and validUserId(value.RecipientUserId)
		and MathUtil.isFinite(value.Expires)
		and value.Expires >= 0
end

-- (v5) The newest MaxReceipts unique receipt ids, oldest first; anything else is dropped.
local function reconcileReceipts(raw: any): { string }
	local list: { string } = {}
	if type(raw) ~= "table" then
		return list
	end
	local seen: { [string]: boolean } = {}
	for _, id in ipairs(raw) do
		if Util.isShortString(id, ProfileSchema.ReceiptIdLength) and not seen[id] then
			seen[id] = true
			table.insert(list, id)
		end
	end
	while #list > ProfileSchema.MaxReceipts do
		table.remove(list, 1)
	end
	return list
end

-- (v5) Gift tokens are paid for: every one whose identity (BundleId, PurchaseId) is readable is kept (a bad time ->
-- now, a bad recipient -> none, extra fields dropped); duplicates by PurchaseId and anything over the cap are dropped.
local function reconcileTokens(raw: any, now: number): { GiftToken }
	local list: { GiftToken } = {}
	if type(raw) ~= "table" then
		return list
	end
	local seen: { [string]: boolean } = {}
	for _, value in ipairs(raw) do
		if #list >= ProfileSchema.MaxGiftTokensStored then -- (audit 2026-11-12, server_meta#26)
			break
		end
		if
			type(value) == "table"
			and Util.isShortString(value.BundleId, ID_LENGTH)
			and Util.isShortString(value.PurchaseId, ProfileSchema.ReceiptIdLength)
			and not seen[value.PurchaseId]
		then
			seen[value.PurchaseId] = true
			table.insert(list, {
				BundleId = value.BundleId,
				PurchaseId = value.PurchaseId,
				At = if MathUtil.isFinite(value.At) and value.At >= 0 then value.At else now,
				RecipientUserId = if validUserId(value.RecipientUserId) then value.RecipientUserId else nil,
			})
		end
	end
	return list
end

-- (v5) Per-weapon splat counts: short id keys, whole counts >= 0, at most MaxWeaponKillKinds (sorted ids first).
local function reconcileWeaponKills(raw: any): { [string]: number }
	local kills: { [string]: number } = {}
	if type(raw) ~= "table" then
		return kills
	end
	local ids: { string } = {}
	for id, count in raw do
		if Util.isShortString(id, ID_LENGTH) and wholeInRange(count, 0, math.huge) ~= nil then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	for index, id in ids do
		if index > ProfileSchema.MaxWeaponKillKinds then
			break
		end
		kills[id] = wholeInRange(raw[id], 0, math.huge) :: number
	end
	return kills
end

-- (v6, weekly quests) The fields of the stored quests and of one stored slot.
local QUESTS_FIELDS: { [string]: boolean } = { Week = true, Slots = true, LastWeek = true }
local QUEST_SLOT_FIELDS: { [string]: boolean } = {
	Template = true,
	Tier = true,
	Variant = true,
	Text = true,
	Target = true,
	Progress = true,
	Reward = true,
	DoneAt = true,
	Paid = true,
}

local function validQuestVariant(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	for key in value do
		if key ~= "Weapon" then
			return false
		end
	end
	return value.Weapon == nil or Util.isShortString(value.Weapon, ID_LENGTH)
end

local function validQuestReward(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	for key in value do
		if key ~= "Kind" and key ~= "Amount" then
			return false
		end
	end
	return Util.isShortString(value.Kind, ID_LENGTH)
		and Util.isInteger(value.Amount)
		and value.Amount >= 0
		and value.Amount <= ProgressionConfig.CurrencyMax
end

-- (v6) One stored quest slot, strictly: (true) or (false, reason).
local function validQuestSlot(value: any): (boolean, string?)
	if type(value) ~= "table" then
		return false, "must be a table"
	end
	for key in value do
		if not QUEST_SLOT_FIELDS[key] then
			return false, "has an unknown field"
		end
	end
	if not Util.isShortString(value.Template, ID_LENGTH) or not Util.isShortString(value.Tier, ID_LENGTH) then
		return false, "needs a Template and a Tier"
	end
	if not validQuestVariant(value.Variant) then
		return false, "Variant must be { Weapon? }"
	end
	if not Util.isShortString(value.Text, ProfileSchema.QuestTextLength) then
		return false, "Text must be a short string"
	end
	if not (Util.isInteger(value.Target) and value.Target >= 1) then
		return false, "Target must be a whole number >= 1"
	end
	if not (Util.isInteger(value.Progress) and value.Progress >= 0 and value.Progress <= value.Target) then
		return false, "Progress must be a whole number in 0..Target"
	end
	if not validQuestReward(value.Reward) then
		return false, "Reward must be { Kind, Amount }"
	end
	if not (Util.isInteger(value.DoneAt) and value.DoneAt >= 0) then
		return false, "DoneAt must be a whole number >= 0"
	end
	if type(value.Paid) ~= "boolean" then
		return false, "Paid must be a boolean"
	end
	return true, nil
end

--[[
	(v6) The stored quests repaired, never wiped: a bad Week becomes 0 (QuestService draws again on load); each
	slot gets fresh Variant / Reward tables with unknown fields dropped, Progress floored and clamped into
	0..Target and a bad DoneAt set to 0, and is then kept only if it is a valid slot (a slot whose identity, target,
	reward or Paid flag is unreadable is dropped: never paid twice, never guessed); slots and LastWeek ids beyond
	MaxQuestSlots, duplicate or bad LastWeek ids and unknown fields are dropped.
]]
local function reconcileQuests(raw: any): QuestsData
	local source: { [string]: any } = if type(raw) == "table" then raw else {}
	local week = if Util.isInteger(source.Week) and source.Week >= 0 then source.Week else 0
	local slots: { QuestSlot } = {}
	if type(source.Slots) == "table" then
		for _, value in ipairs(source.Slots) do
			if #slots >= ProfileSchema.MaxQuestSlots then
				break
			end
			if type(value) ~= "table" then
				continue
			end
			local variant: any = value.Variant
			if variant == nil then
				variant = {}
			elseif type(variant) == "table" then
				variant = { Weapon = variant.Weapon }
			end
			local reward: any = value.Reward
			if type(reward) == "table" then
				reward = { Kind = reward.Kind, Amount = reward.Amount }
			end
			local progress = value.Progress
			if Util.isInteger(value.Target) and value.Target >= 1 and MathUtil.isFinite(progress) then
				progress = math.clamp(math.floor(progress), 0, value.Target)
			end
			local candidate = {
				Template = value.Template,
				Tier = value.Tier,
				Variant = variant,
				Text = value.Text,
				Target = value.Target,
				Progress = progress,
				Reward = reward,
				DoneAt = if MathUtil.isFinite(value.DoneAt) and value.DoneAt >= 0 then math.floor(value.DoneAt) else 0,
				Paid = value.Paid,
			}
			if validQuestSlot(candidate) then
				table.insert(slots, (candidate :: any) :: QuestSlot)
			end
		end
	end
	return {
		Week = week,
		Slots = slots,
		LastWeek = Util.uniqueStrings(source.LastWeek, ID_LENGTH, ProfileSchema.MaxQuestSlots),
	}
end

-- (audit 2026-11-12, server_meta#1) The ids of `raw` (a table) with short-string keys whose value passes `valid`, at most
-- `limit`: the ids this build knows (`known`) first, then the others, each group sorted.
local function keptIds(raw: { [any]: any }, valid: (any) -> boolean, known: (string) -> boolean, limit: number): { string }
	local first: { string } = {}
	local rest: { string } = {}
	for id, value in raw do
		if Util.isShortString(id, ID_LENGTH) and valid(value) then
			table.insert(if known(id) then first else rest, id)
		end
	end
	table.sort(first)
	table.sort(rest)
	local ids: { string } = {}
	for _, group in { first, rest } do
		for _, id in group do
			if #ids >= limit then
				return ids
			end
			table.insert(ids, id)
		end
	end
	return ids
end

local function anyValue(_value: any): boolean
	return true
end

local function isBoostKind(kind: string): boolean
	return table.find(ConsumableConfig.BoostKinds, kind) ~= nil
end

local function isPassiveWeapon(itemId: string): boolean
	return PassiveConfig.get(itemId) ~= nil
end

-- (audit 2026-11-12, server_meta#1) Whether `id` is a worn title this build may keep: a short id the profile owns that is
-- a known title, or that no config of this build knows at all (a newer build's title: stored as it is, TitleService
-- publishes it as none and the owner view shows none). An id this build knows as something else is never a title.
local function keepableTitle(id: any, owned: any): boolean
	if not Util.isShortString(id, ID_LENGTH) or type(owned) ~= "table" or table.find(owned, id) == nil then
		return false
	end
	return TitleConfig.IsTitle(id) or ItemCatalog.Items[id] == nil
end

-- (v7, titles build) The stored EquippedTitle, kept only when it is a title the profile owns (in `owned`, the reconciled
-- OwnedCosmetics: keepableTitle), else "". The Developer title follows the same rule (owned = granted to a developer by
-- TitleService, which also takes it back from anyone who is not a developer on load).
local function reconcileTitle(raw: any, owned: { string }): string
	if keepableTitle(raw, owned) then
		return raw
	end
	return TitleConfig.None
end

-- (v8, skin crates) The fields of one stored CrateLog entry.
local CRATE_LOG_FIELDS: { [string]: boolean } = {
	At = true,
	CrateId = true,
	SkinId = true,
	Rarity = true,
	Dupe = true,
	Refund = true,
}

-- (v8) One stored CrateLog entry, strictly.
local function validCrateLogEntry(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	for key in value do
		if not CRATE_LOG_FIELDS[key] then
			return false
		end
	end
	return MathUtil.isFinite(value.At)
		and value.At >= 0
		and Util.isShortString(value.CrateId, ID_LENGTH)
		and Util.isShortString(value.SkinId, ID_LENGTH)
		and Util.isShortString(value.Rarity, ID_LENGTH)
		and type(value.Dupe) == "boolean"
		and Util.isInteger(value.Refund)
		and value.Refund >= 0
		and value.Refund <= ProgressionConfig.CurrencyMax
end

-- (v8) Unopened crates: counts floored and clamped into 0..MaxCratesOwned (a negative, NaN or non-number count becomes
-- 0). (audit 2026-11-12, server_meta#1) Ids this build does not know are KEPT (short strings; CrateConfig ids first, at
-- most MaxCrateKinds): a newer build's crate or a retired one survives a load and save here. CrateService only opens
-- CrateConfig ids and the owner view lists only those.
local function reconcileCrates(raw: any): { [string]: number }
	local crates: { [string]: number } = {}
	if type(raw) ~= "table" then
		return crates
	end
	for _, id in keptIds(raw, anyValue, CrateConfig.IsCrate, ProfileSchema.MaxCrateKinds) do
		crates[id] = wholeInRange(raw[id], 0, ProfileSchema.MaxCratesOwned) or 0
	end
	return crates
end

-- (v8) The opening log: each entry normalised (unknown fields dropped, a bad time -> now, a bad refund -> 0) and kept
-- only when readable (CrateId, SkinId, Rarity short strings, Dupe a boolean); the newest MaxCrateLog kept, oldest first.
local function reconcileCrateLog(raw: any, now: number): { CrateLogEntry }
	local list: { CrateLogEntry } = {}
	if type(raw) ~= "table" then
		return list
	end
	for _, value in ipairs(raw) do
		if type(value) == "table" then
			local candidate = {
				At = if MathUtil.isFinite(value.At) and value.At >= 0 then value.At else now,
				CrateId = value.CrateId,
				SkinId = value.SkinId,
				Rarity = value.Rarity,
				Dupe = value.Dupe,
				Refund = wholeInRange(value.Refund, 0, ProgressionConfig.CurrencyMax) or 0,
			}
			if validCrateLogEntry(candidate) then
				table.insert(list, (candidate :: any) :: CrateLogEntry)
			end
		end
	end
	while #list > ProfileSchema.MaxCrateLog do
		table.remove(list, 1)
	end
	return list
end

-- (v14, audit 2026-11-13, decision 1) The fields of one stored PurchaseLog row.
local PURCHASE_LOG_FIELDS: { [string]: boolean } = {
	At = true,
	PurchaseId = true,
	ProductId = true,
	Robux = true,
	Kind = true,
	Id = true,
	Grant = true,
}

-- (v14) One stored PurchaseLog row, strictly (StoreService/Store.logPurchase writes only rows like this).
local function validPurchaseLogEntry(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	for key in value do
		if not PURCHASE_LOG_FIELDS[key] then
			return false
		end
	end
	return MathUtil.isFinite(value.At)
		and value.At >= 0
		and Util.isShortString(value.PurchaseId, ProfileSchema.ReceiptIdLength)
		and Util.isInteger(value.ProductId)
		and value.ProductId >= 0
		and Util.isInteger(value.Robux)
		and value.Robux >= 0
		and Util.isShortString(value.Kind, ProfileSchema.PurchaseLogTextLength)
		and Util.isShortString(value.Id, ProfileSchema.PurchaseLogTextLength)
		and Util.isShortString(value.Grant, ProfileSchema.PurchaseLogTextLength)
end

-- (v14) The purchase log: each row normalised (unknown fields dropped, a bad time -> now, a bad product id / Robux -> 0)
-- and kept only when readable (PurchaseId, Kind, Id, Grant short strings); the newest MaxPurchaseLog kept, oldest first.
local function reconcilePurchaseLog(raw: any, now: number): { PurchaseLogEntry }
	local list: { PurchaseLogEntry } = {}
	if type(raw) ~= "table" then
		return list
	end
	for _, value in ipairs(raw) do
		if type(value) == "table" then
			local candidate = {
				At = if MathUtil.isFinite(value.At) and value.At >= 0 then value.At else now,
				PurchaseId = value.PurchaseId,
				ProductId = wholeInRange(value.ProductId, 0, math.huge) or 0,
				Robux = wholeInRange(value.Robux, 0, math.huge) or 0,
				Kind = value.Kind,
				Id = value.Id,
				Grant = value.Grant,
			}
			if validPurchaseLogEntry(candidate) then
				table.insert(list, (candidate :: any) :: PurchaseLogEntry)
			end
		end
	end
	while #list > ProfileSchema.MaxPurchaseLog do
		table.remove(list, 1)
	end
	return list
end

-- (v9, weapons screen) Equipped passives: per weapon the stored order without duplicates, at most PassiveConfig.Slots;
-- empty lists are dropped. Unlocks are not checked here (kills only grow; InventoryService checks them on every
-- change). (audit 2026-11-12, server_meta#1) Weapons and passive ids this build does not know are KEPT (short strings;
-- at most MaxPassiveWeapons weapons, PassiveConfig weapons first): WeaponTuning.effective and InventoryService use only
-- PassiveConfig ids and the owner view lists only those.
local function reconcilePassives(raw: any): { [string]: { string } }
	local passives: { [string]: { string } } = {}
	if type(raw) ~= "table" then
		return passives
	end
	local lists: { [string]: { string } } = {}
	for itemId, list in raw do
		if not Util.isShortString(itemId, ID_LENGTH) or type(list) ~= "table" then
			continue
		end
		local kept: { string } = {}
		for _, id in ipairs(list) do
			if #kept >= PassiveConfig.Slots then
				break
			end
			if Util.isShortString(id, ID_LENGTH) and table.find(kept, id) == nil then
				table.insert(kept, id)
			end
		end
		if #kept > 0 then
			lists[itemId] = kept
		end
	end
	for _, itemId in keptIds(lists, anyValue, isPassiveWeapon, ProfileSchema.MaxPassiveWeapons) do
		passives[itemId] = lists[itemId]
	end
	return passives
end

-- (v9) The NEW-badge keys seen: unique short strings (<= SeenKeyLength; the first occurrence kept), the newest MaxSeen
-- (the last ones) kept, oldest first.
local function reconcileSeen(raw: any): { string }
	local list = Util.uniqueStrings(raw, ProfileSchema.SeenKeyLength, math.huge)
	local extra = #list - ProfileSchema.MaxSeen
	if extra <= 0 then
		return list
	end
	local newest: { string } = {}
	for index = extra + 1, #list do
		table.insert(newest, list[index])
	end
	return newest
end

-- (2026-10-30, W3; additive at v12) The skin worn per gun: short-string item ids -> short-string skin ids other than
-- "Default" (structural only, like loadout skins); at most MaxSkinGuns entries, the first by item id kept.
local function reconcileSkinByGun(raw: any): { [string]: string }
	local byGun: { [string]: string } = {}
	if type(raw) ~= "table" then
		return byGun
	end
	local ids: { string } = {}
	for itemId, skinId in raw do
		if Util.isShortString(itemId, ID_LENGTH) and Util.isShortString(skinId, ID_LENGTH) and skinId ~= ItemCatalog.DefaultSkinId then
			table.insert(ids, itemId)
		end
	end
	table.sort(ids)
	for index = 1, math.min(#ids, ProfileSchema.MaxSkinGuns) do
		byGun[ids[index]] = raw[ids[index]]
	end
	return byGun
end

-- (v10, Inventory build) Consumables: counts floored and clamped into 0..MaxConsumablesOwned (a negative, NaN or
-- non-number count becomes 0). (audit 2026-11-12, server_meta#1) Ids this build does not know are KEPT (short strings;
-- ConsumableConfig ids first, at most MaxConsumableKinds): ConsumableService uses only ConsumableConfig ids and the
-- owner view lists only those.
local function reconcileConsumables(raw: any): { [string]: number }
	local owned: { [string]: number } = {}
	if type(raw) ~= "table" then
		return owned
	end
	for _, id in keptIds(raw, anyValue, ConsumableConfig.IsItem, ProfileSchema.MaxConsumableKinds) do
		owned[id] = wholeInRange(raw[id], 0, ProfileSchema.MaxConsumablesOwned) or 0
	end
	return owned
end

local function readableBoost(value: any): boolean
	return wholeInRange(value, 0, ProfileSchema.MaxBoostUntil) ~= nil
end

-- (v10) Boosts: kinds with a readable time (floored, clamped into 0..MaxBoostUntil); an unreadable time is dropped (the
-- boost reads as never used). (audit 2026-11-12, server_meta#1) Kinds this build does not know are kept the same way
-- (short strings; BoostKinds first, at most MaxBoostKinds); ConsumableService reads only BoostKinds.
local function reconcileBoosts(raw: any): { [string]: number }
	local boosts: { [string]: number } = {}
	if type(raw) ~= "table" then
		return boosts
	end
	for _, kind in keptIds(raw, readableBoost, isBoostKind, ProfileSchema.MaxBoostKinds) do
		boosts[kind] = wholeInRange(raw[kind], 0, ProfileSchema.MaxBoostUntil) :: number
	end
	return boosts
end

--[[
	Repairs a (current-version) profile table field by field: missing or invalid fields get defaults,
	numbers are clamped, lists are de-duplicated, unknown fields are dropped. Returns a fresh table
	and the names of repaired fields (empty when the input was already valid).
]]
function ProfileSchema.reconcile(source: any, now: number): (ProfileData, { string })
	local repairs: { string } = {}
	local data: { [string]: any } = if type(source) == "table" then source else {}
	local function note(field: string, changed: boolean)
		if changed then
			table.insert(repairs, field)
		end
	end

	local level = wholeInRange(data.Level, LEVEL.Start, LEVEL.Max) or LEVEL.Start
	note("Level", level ~= data.Level)
	local xp = wholeInRange(data.Xp, 0, math.huge) or 0
	if level >= LEVEL.Max then
		xp = math.min(xp, ProgressionConfig.XpToNextLevel(level))
	end
	note("Xp", xp ~= data.Xp)
	local totalXp = wholeInRange(data.TotalXp, 0, ProgressionConfig.TotalXpMax) or xp
	note("TotalXp", totalXp ~= data.TotalXp)
	local currency = wholeInRange(data.Currency, 0, ProgressionConfig.CurrencyMax) or 0
	note("Currency", currency ~= data.Currency)

	local ownedCosmetics = Util.uniqueStrings(data.OwnedCosmetics, ID_LENGTH, DataConfig.MaxOwnedItems)
	note("OwnedCosmetics", not Util.deepEqual(ownedCosmetics, data.OwnedCosmetics))

	local settings, settingsRepairs = SettingsSchema.reconcile(data.Settings)
	for _, key in settingsRepairs do
		table.insert(repairs, if key == "Settings" then key else "Settings." .. key)
	end

	local stats = emptyStats()
	local rawStats = if type(data.Stats) == "table" then data.Stats else {}
	note("Stats", type(data.Stats) ~= "table")
	for _, key in STAT_KEYS do
		local value = wholeInRange(rawStats[key], 0, math.huge) or 0
		note("Stats." .. key, type(data.Stats) == "table" and value ~= rawStats[key]);
		(stats :: any)[key] = value
	end

	local medals: { [string]: number } = {}
	local medalsChanged = type(data.Medals) ~= "table"
	if type(data.Medals) == "table" then
		local kinds = 0
		for id, count in data.Medals do
			local whole = wholeInRange(count, 0, math.huge)
			if Util.isShortString(id, ID_LENGTH) and whole ~= nil and kinds < ProgressionConfig.MaxMedalKinds then
				kinds += 1
				medals[id] = whole
				medalsChanged = medalsChanged or whole ~= count
			else
				medalsChanged = true
			end
		end
	end
	note("Medals", medalsChanged)

	local recent = Util.uniqueStrings(data.RecentMatchIds, ProgressionConfig.MatchIdMaxLength, math.huge)
	while #recent > ProgressionConfig.RecentMatchMemory do
		table.remove(recent, 1)
	end
	note("RecentMatchIds", not Util.deepEqual(recent, data.RecentMatchIds))

	local createdAt = if MathUtil.isFinite(data.CreatedAt) and data.CreatedAt >= 0 then data.CreatedAt else now
	note("CreatedAt", createdAt ~= data.CreatedAt)
	local lastLoginAt = if MathUtil.isFinite(data.LastLoginAt) and data.LastLoginAt >= 0 then data.LastLoginAt else now
	note("LastLoginAt", lastLoginAt ~= data.LastLoginAt)
	local logins = wholeInRange(data.Logins, 0, math.huge) or 0
	note("Logins", logins ~= data.Logins)
	local history, historyChanged = MatchHistory.repair(data.RecentMatches)
	note("RecentMatches", historyChanged)

	-- (v4) loadouts, inventory, favourites
	local loadouts: { LoadoutData } = {}
	local rawLoadouts = if type(data.Loadouts) == "table" then data.Loadouts else {}
	local loadoutsChanged = not Util.isArray(data.Loadouts) or #rawLoadouts ~= LOADOUT_COUNT
	for index = 1, LOADOUT_COUNT do
		local loadout, changed = reconcileLoadout(rawLoadouts[index])
		loadouts[index] = loadout
		loadoutsChanged = loadoutsChanged or changed
	end
	note("Loadouts", loadoutsChanged)
	local selected = wholeInRange(data.SelectedLoadout, 1, LOADOUT_COUNT) or 1
	note("SelectedLoadout", selected ~= data.SelectedLoadout)
	local inventory, inventoryChanged = reconcileInventory(data.Inventory, now)
	note("Inventory", inventoryChanged)
	local favorites: { string } = {}
	for _, id in Util.uniqueStrings(data.Favorites, INSTANCE_ID_LENGTH, DataConfig.MaxFavorites) do
		if inventory.Items[id] ~= nil then
			table.insert(favorites, id)
		end
	end
	note("Favorites", not Util.deepEqual(favorites, data.Favorites))
	-- (v5) store receipts, gift tokens, the pending gift, per-weapon splats
	local receipts = reconcileReceipts(data.Receipts)
	note("Receipts", not Util.deepEqual(receipts, data.Receipts))
	local giftTokens = reconcileTokens(data.GiftTokens, now)
	note("GiftTokens", not Util.deepEqual(giftTokens, data.GiftTokens))
	local pendingGift: PendingGift? = if validPendingGift(data.PendingGift) then table.clone(data.PendingGift) else nil
	note("PendingGift", data.PendingGift ~= nil and pendingGift == nil)
	local weaponKills = reconcileWeaponKills(data.WeaponKills)
	note("WeaponKills", not Util.deepEqual(weaponKills, data.WeaponKills))
	-- (v6) the week's quests
	local quests = reconcileQuests(data.Quests)
	note("Quests", not Util.deepEqual(quests, data.Quests))
	-- (v7) the worn title: a known, owned title id or ""
	local equippedTitle = reconcileTitle(data.EquippedTitle, ownedCosmetics)
	note("EquippedTitle", equippedTitle ~= data.EquippedTitle)
	-- (v8) unopened crates and the opening log
	local crates = reconcileCrates(data.Crates)
	note("Crates", not Util.deepEqual(crates, data.Crates))
	local crateLog = reconcileCrateLog(data.CrateLog, now)
	note("CrateLog", not Util.deepEqual(crateLog, data.CrateLog))
	-- (v9) equipped passives and the NEW-badge keys seen
	local passives = reconcilePassives(data.Passives)
	note("Passives", not Util.deepEqual(passives, data.Passives))
	local seen = reconcileSeen(data.Seen)
	note("Seen", not Util.deepEqual(seen, data.Seen))
	-- (v10) consumables held and the boosts' end times
	local consumables = reconcileConsumables(data.Consumables)
	note("Consumables", not Util.deepEqual(consumables, data.Consumables))
	local boosts = reconcileBoosts(data.Boosts)
	note("Boosts", not Util.deepEqual(boosts, data.Boosts))
	-- (v12, key rebinding) the rebound keys, as KeyBinds.sanitize keeps them
	local keyBinds = KeyBinds.sanitize(data.KeyBinds)
	note("KeyBinds", not Util.deepEqual(keyBinds, data.KeyBinds))
	-- (2026-10-30, W3; additive at v12) the skin worn per gun: absent (saved before W3) becomes {} without a repair
	local skinByGun = reconcileSkinByGun(data.SkinByGun)
	note("SkinByGun", data.SkinByGun ~= nil and not Util.deepEqual(skinByGun, data.SkinByGun))
	-- (2026-11-04, Shop build; additive at v12) the gem balance: absent (saved before the Shop) becomes 0 without a repair
	local gems = wholeInRange(data.Gems, 0, ProfileSchema.MaxGems) or 0
	note("Gems", data.Gems ~= nil and gems ~= data.Gems)
	-- (2026-11-04, Missions build; additive at v12) the missions: absent (saved before Missions) stays absent without a repair
	local missions, missionsChanged = MissionsStore.reconcile(data.Missions)
	note("Missions", data.Missions ~= nil and missionsChanged)
	-- (v14, audit 2026-11-13, decision 1) the Robux purchase log: absent (saved before v14) becomes {} without a repair
	local purchaseLog = reconcilePurchaseLog(data.PurchaseLog, now)
	note("PurchaseLog", data.PurchaseLog ~= nil and not Util.deepEqual(purchaseLog, data.PurchaseLog))
	-- (v15, audit 2026-11-13, decision 6) the ranked record: absent (never played ranked, or saved before v15) stays absent
	-- without a repair; a table is normalised by RankedRecord.reconcile; anything else is dropped
	local ranked: RankedRecord.Record? = if type(data.Ranked) == "table" then (RankedRecord.reconcile(data.Ranked, 0, now)) else nil
	note("Ranked", data.Ranked ~= nil and not Util.deepEqual(ranked, data.Ranked))
	note("SchemaVersion", data.SchemaVersion ~= ProfileSchema.CurrentVersion)

	for key in data do
		if type(key) ~= "string" or not KNOWN_FIELDS[key] then
			table.insert(repairs, "dropped " .. tostring(key))
		end
	end

	local result: ProfileData = {
		SchemaVersion = ProfileSchema.CurrentVersion,
		Level = level,
		Xp = xp,
		TotalXp = math.max(totalXp, 0),
		Currency = currency,
		OwnedCosmetics = ownedCosmetics,
		Settings = settings,
		Stats = stats,
		Medals = medals,
		RecentMatchIds = recent,
		CreatedAt = createdAt,
		LastLoginAt = lastLoginAt,
		Logins = logins,
		RecentMatches = history,
		Loadouts = loadouts,
		SelectedLoadout = selected,
		Inventory = inventory,
		Favorites = favorites,
		Receipts = receipts,
		GiftTokens = giftTokens,
		PendingGift = pendingGift,
		WeaponKills = weaponKills,
		Quests = quests,
		EquippedTitle = equippedTitle,
		Crates = crates,
		CrateLog = crateLog,
		Passives = passives,
		Seen = seen,
		Consumables = consumables,
		Boosts = boosts,
		KeyBinds = keyBinds,
		SkinByGun = skinByGun,
		Gems = gems, -- (2026-11-04, Shop build)
		Missions = missions, -- (2026-11-04, Missions build)
		PurchaseLog = purchaseLog, -- (v14, audit 2026-11-13, decision 1)
		Ranked = ranked, -- (v15, audit 2026-11-13, decision 6)
	}
	return result, repairs
end

local function validateLoadouts(data: any): (boolean, string?)
	if not Util.isArray(data.Loadouts) or #data.Loadouts ~= LOADOUT_COUNT then
		return false, string.format("Loadouts must be an array of %d", LOADOUT_COUNT)
	end
	for index, loadout in data.Loadouts do
		if type(loadout) ~= "table" then
			return false, "Loadouts[" .. index .. "] must be a table"
		end
		for key in loadout do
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
		end
		for _, key in SLOT_KEYS do
			if not Util.isShortString(loadout[key], ID_LENGTH) then
				return false, string.format("Loadouts[%d].%s must be an item id", index, key)
			end
		end
		if type(loadout.Skins) ~= "table" then
			return false, "Loadouts[" .. index .. "].Skins must be a table"
		end
		for slot, skin in loadout.Skins do
			if not isSkinSlot(slot) or not Util.isShortString(skin, ID_LENGTH) then
				return false, "Loadouts[" .. index .. "].Skins must map slot names to skin ids"
			end
		end
	end
	if not (Util.isInteger(data.SelectedLoadout) and data.SelectedLoadout >= 1 and data.SelectedLoadout <= LOADOUT_COUNT) then
		return false, "SelectedLoadout must be a loadout index"
	end
	return true, nil
end

local function validateInventory(data: any): (boolean, string?)
	local inventory = data.Inventory
	if type(inventory) ~= "table" or type(inventory.Items) ~= "table" then
		return false, "Inventory.Items must be a table"
	end
	if not (Util.isInteger(inventory.NextId) and inventory.NextId >= 1) then
		return false, "Inventory.NextId must be a whole number >= 1"
	end
	for key in inventory do
		if key ~= "Items" and key ~= "NextId" then
			return false, "Inventory has an unknown field"
		end
	end
	local count = 0
	for id, value in inventory.Items do
		count += 1
		if not Util.isShortString(id, INSTANCE_ID_LENGTH) then
			return false, "Inventory.Items keys must be instance ids"
		end
		if not validInstance(value) then
			return false, "Inventory.Items." .. tostring(id) .. " is not an item instance"
		end
		for key in value do
			if not INSTANCE_FIELDS[key] then
				return false, "Inventory.Items." .. tostring(id) .. " has an unknown field"
			end
		end
		if instanceNumber(id) >= inventory.NextId then
			return false, "Inventory.NextId must exceed every instance number"
		end
	end
	if count > DataConfig.MaxInventoryItems then
		return false, "Inventory.Items holds too many copies"
	end
	if not Util.isArray(data.Favorites) or #data.Favorites > DataConfig.MaxFavorites then
		return false, "Favorites must be a short array"
	end
	local seen: { [string]: boolean } = {}
	for _, id in data.Favorites do
		if type(id) ~= "string" or seen[id] or inventory.Items[id] == nil then
			return false, "Favorites must hold unique owned instance ids"
		end
		seen[id] = true
	end
	return true, nil
end

-- (v5) Receipts, GiftTokens, PendingGift and WeaponKills.
local function validateStore(data: any): (boolean, string?)
	local receipts = data.Receipts
	if not Util.isArray(receipts) or #receipts > ProfileSchema.MaxReceipts then
		return false, "Receipts must be a short array"
	end
	local seenReceipts: { [string]: boolean } = {}
	for _, id in receipts do
		if not Util.isShortString(id, ProfileSchema.ReceiptIdLength) or seenReceipts[id] then
			return false, "Receipts must hold unique receipt ids"
		end
		seenReceipts[id] = true
	end
	local tokens = data.GiftTokens
	if not Util.isArray(tokens) or #tokens > ProfileSchema.MaxGiftTokensStored then -- (audit 2026-11-12, server_meta#26)
		return false, "GiftTokens must be a short array"
	end
	local seenTokens: { [string]: boolean } = {}
	for _, token in tokens do
		if not validToken(token) or seenTokens[token.PurchaseId] then
			return false, "GiftTokens must hold unique gift tokens"
		end
		seenTokens[token.PurchaseId] = true
	end
	if data.PendingGift ~= nil and not validPendingGift(data.PendingGift) then
		return false, "PendingGift must be { BundleId, RecipientUserId, Expires }"
	end
	local kills = data.WeaponKills
	if type(kills) ~= "table" then
		return false, "WeaponKills must be a table"
	end
	local kinds = 0
	for id, count in kills do
		kinds += 1
		if not Util.isShortString(id, ID_LENGTH) or not (Util.isInteger(count) and count >= 0) then
			return false, "WeaponKills entries must be item id -> whole count"
		end
	end
	if kinds > ProfileSchema.MaxWeaponKillKinds then
		return false, "WeaponKills holds too many weapons"
	end
	return true, nil
end

-- (v6, weekly quests) Quests: Week, at most MaxQuestSlots valid slots, at most MaxQuestSlots unique LastWeek ids.
local function validateQuests(data: any): (boolean, string?)
	local quests = data.Quests
	if type(quests) ~= "table" then
		return false, "Quests must be a table"
	end
	for key in quests do
		if not QUESTS_FIELDS[key] then
			return false, "Quests has an unknown field"
		end
	end
	if not (Util.isInteger(quests.Week) and quests.Week >= 0) then
		return false, "Quests.Week must be a whole number >= 0"
	end
	if not Util.isArray(quests.Slots) or #quests.Slots > ProfileSchema.MaxQuestSlots then
		return false, string.format("Quests.Slots must be an array of at most %d", ProfileSchema.MaxQuestSlots)
	end
	for index, slot in quests.Slots do
		local ok, why = validQuestSlot(slot)
		if not ok then
			return false, string.format("Quests.Slots[%d] %s", index, why or "is invalid")
		end
	end
	if not Util.isArray(quests.LastWeek) or #quests.LastWeek > ProfileSchema.MaxQuestSlots then
		return false, string.format("Quests.LastWeek must be an array of at most %d", ProfileSchema.MaxQuestSlots)
	end
	local seen: { [string]: boolean } = {}
	for _, id in quests.LastWeek do
		if not Util.isShortString(id, ID_LENGTH) or seen[id] then
			return false, "Quests.LastWeek must hold unique template ids"
		end
		seen[id] = true
	end
	return true, nil
end

-- (v7, titles build) EquippedTitle: "" or a title id the profile owns (in OwnedCosmetics). (audit 2026-11-12,
-- server_meta#1) An owned id no config of this build knows counts as a title too (keepableTitle: a newer build's).
local function validateTitle(data: any): (boolean, string?)
	local id = data.EquippedTitle
	if type(id) ~= "string" then
		return false, "EquippedTitle must be a string"
	end
	if id == TitleConfig.None then
		return true, nil
	end
	if not TitleConfig.IsTitle(id) and not (Util.isShortString(id, ID_LENGTH) and ItemCatalog.Items[id] == nil) then
		return false, "EquippedTitle must be a title id"
	end
	if type(data.OwnedCosmetics) ~= "table" or table.find(data.OwnedCosmetics, id) == nil then
		return false, "EquippedTitle must be an owned title"
	end
	return true, nil
end

-- (v8, skin crates) Crates: at most MaxCrateKinds crate ids -> whole counts in 0..MaxCratesOwned (audit 2026-11-12,
-- server_meta#1: any short id, the ones this build does not know are kept); CrateLog: at most MaxCrateLog entries.
local function validateCrates(data: any): (boolean, string?)
	local crates = data.Crates
	if type(crates) ~= "table" then
		return false, "Crates must be a table"
	end
	local kinds = 0
	for id, count in crates do
		kinds += 1
		if not Util.isShortString(id, ID_LENGTH) then
			return false, "Crates keys must be crate ids"
		end
		if not (Util.isInteger(count) and count >= 0 and count <= ProfileSchema.MaxCratesOwned) then
			return false, string.format("Crates.%s must be a whole number in 0..%d", id, ProfileSchema.MaxCratesOwned)
		end
	end
	if kinds > ProfileSchema.MaxCrateKinds then
		return false, "Crates holds too many kinds"
	end
	local log = data.CrateLog
	if not Util.isArray(log) or #log > ProfileSchema.MaxCrateLog then
		return false, string.format("CrateLog must be an array of at most %d", ProfileSchema.MaxCrateLog)
	end
	for index, entry in log do
		if not validCrateLogEntry(entry) then
			return false, string.format("CrateLog[%d] must be { At, CrateId, SkinId, Rarity, Dupe, Refund }", index)
		end
	end
	return true, nil
end

-- (v14, audit 2026-11-13, decision 1) PurchaseLog: absent (a migrated profile not reconciled yet) or an array of at most
-- MaxPurchaseLog rows { At, PurchaseId, ProductId, Robux, Kind, Id, Grant }.
local function validatePurchaseLog(data: any): (boolean, string?)
	local log = data.PurchaseLog
	if log == nil then
		return true, nil
	end
	if not Util.isArray(log) or #log > ProfileSchema.MaxPurchaseLog then
		return false, string.format("PurchaseLog must be an array of at most %d", ProfileSchema.MaxPurchaseLog)
	end
	for index, entry in log do
		if not validPurchaseLogEntry(entry) then
			return false, string.format("PurchaseLog[%d] must be { At, PurchaseId, ProductId, Robux, Kind, Id, Grant }", index)
		end
	end
	return true, nil
end

-- (v9, weapons screen) Passives: at most MaxPassiveWeapons item ids -> arrays of at most PassiveConfig.Slots unique passive
-- ids; Seen: an array of at most MaxSeen unique keys of 1..SeenKeyLength characters.
local function validatePassives(data: any): (boolean, string?)
	local passives = data.Passives
	if type(passives) ~= "table" then
		return false, "Passives must be a table"
	end
	local kinds = 0
	for itemId, list in passives do
		kinds += 1
		if not Util.isShortString(itemId, ID_LENGTH) then
			return false, "Passives keys must be item ids"
		end
		if not Util.isArray(list) or #list > PassiveConfig.Slots then
			return false, string.format("Passives.%s must be an array of at most %d", itemId, PassiveConfig.Slots)
		end
		local ids: { [string]: boolean } = {}
		for _, id in list do
			if not Util.isShortString(id, ID_LENGTH) or ids[id] then
				return false, string.format("Passives.%s must hold unique passive ids", itemId)
			end
			ids[id] = true
		end
	end
	if kinds > ProfileSchema.MaxPassiveWeapons then
		return false, "Passives holds too many weapons"
	end
	local keys = data.Seen
	if not Util.isArray(keys) or #keys > ProfileSchema.MaxSeen then
		return false, string.format("Seen must be an array of at most %d", ProfileSchema.MaxSeen)
	end
	local seenKeys: { [string]: boolean } = {}
	for _, key in keys do
		if not Util.isShortString(key, ProfileSchema.SeenKeyLength) or seenKeys[key] then
			return false, "Seen must hold unique short keys"
		end
		seenKeys[key] = true
	end
	return true, nil
end

-- (2026-10-30, W3; additive at v12) SkinByGun: absent (a migrated profile not reconciled yet), or at most MaxSkinGuns
-- item ids -> skin ids other than "Default".
local function validateSkinByGun(data: any): (boolean, string?)
	local byGun = data.SkinByGun
	if byGun == nil then
		return true, nil
	end
	if type(byGun) ~= "table" then
		return false, "SkinByGun must be a table"
	end
	local count = 0
	for itemId, skinId in byGun do
		count += 1
		if not Util.isShortString(itemId, ID_LENGTH) or not Util.isShortString(skinId, ID_LENGTH) or skinId == ItemCatalog.DefaultSkinId then
			return false, "SkinByGun must map item ids to skin ids other than Default"
		end
	end
	if count > ProfileSchema.MaxSkinGuns then
		return false, "SkinByGun holds too many guns"
	end
	return true, nil
end

-- (v10, Inventory build) Consumables: at most MaxConsumableKinds item ids -> whole counts in 0..MaxConsumablesOwned;
-- Boosts: at most MaxBoostKinds kinds -> whole unix seconds in 0..MaxBoostUntil. (audit 2026-11-12, server_meta#1) Any
-- short id / kind: the ones this build does not know are kept by reconcile.
local function validateConsumables(data: any): (boolean, string?)
	local owned = data.Consumables
	if type(owned) ~= "table" then
		return false, "Consumables must be a table"
	end
	local kinds = 0
	for id, count in owned do
		kinds += 1
		if not Util.isShortString(id, ID_LENGTH) then
			return false, "Consumables keys must be item ids"
		end
		if not (Util.isInteger(count) and count >= 0 and count <= ProfileSchema.MaxConsumablesOwned) then
			return false, string.format("Consumables.%s must be a whole number in 0..%d", id, ProfileSchema.MaxConsumablesOwned)
		end
	end
	if kinds > ProfileSchema.MaxConsumableKinds then
		return false, "Consumables holds too many kinds"
	end
	local boosts = data.Boosts
	if type(boosts) ~= "table" then
		return false, "Boosts must be a table"
	end
	local boostKinds = 0
	for kind, untilValue in boosts do
		boostKinds += 1
		if not Util.isShortString(kind, ID_LENGTH) then
			return false, "Boosts keys must be boost kinds"
		end
		if not (Util.isInteger(untilValue) and untilValue >= 0 and untilValue <= ProfileSchema.MaxBoostUntil) then
			return false, string.format("Boosts.%s must be a whole unix time", kind)
		end
	end
	if boostKinds > ProfileSchema.MaxBoostKinds then
		return false, "Boosts holds too many kinds"
	end
	return true, nil
end

--[[
	Strict check of a profile after a server mutation (no repair). Returns (true) or (false, reason).
	A failing mutation is discarded by DataService:Update.
]]
function ProfileSchema.validate(data: any): (boolean, string?)
	if type(data) ~= "table" then
		return false, "profile is not a table"
	end
	if data.SchemaVersion ~= ProfileSchema.CurrentVersion then
		return false, "SchemaVersion changed"
	end
	for key in data do
		if type(key) ~= "string" or not KNOWN_FIELDS[key] then
			return false, "unknown field " .. tostring(key)
		end
	end
	if not (Util.isInteger(data.Level) and data.Level >= LEVEL.Start and data.Level <= LEVEL.Max) then
		return false, "Level must be a whole number in range"
	end
	if not (Util.isInteger(data.Xp) and data.Xp >= 0) then
		return false, "Xp must be a whole number >= 0"
	end
	if not (Util.isInteger(data.TotalXp) and data.TotalXp >= 0 and data.TotalXp <= ProgressionConfig.TotalXpMax) then
		return false, "TotalXp must be a whole number in range"
	end
	if not (Util.isInteger(data.Currency) and data.Currency >= 0 and data.Currency <= ProgressionConfig.CurrencyMax) then
		return false, "Currency must be a whole number in range"
	end
	local cosmetics = data.OwnedCosmetics
	if not Util.isArray(cosmetics) or #cosmetics > DataConfig.MaxOwnedItems then
		return false, "OwnedCosmetics must be an array"
	end
	local seenCosmetics = {}
	for _, id in cosmetics do
		if not Util.isShortString(id, ID_LENGTH) or seenCosmetics[id] then
			return false, "OwnedCosmetics must hold unique item ids"
		end
		seenCosmetics[id] = true
	end
	local settingsOk, settingsReason = SettingsSchema.isValid(data.Settings)
	if not settingsOk then
		return false, settingsReason
	end
	if type(data.Stats) ~= "table" then
		return false, "Stats must be a table"
	end
	for _, key in STAT_KEYS do
		local value = data.Stats[key]
		if not (Util.isInteger(value) and value >= 0) then
			return false, "Stats." .. key .. " must be a whole number >= 0"
		end
	end
	if type(data.Medals) ~= "table" or TableUtil.count(data.Medals) > ProgressionConfig.MaxMedalKinds then
		return false, "Medals must be a small dictionary"
	end
	for id, count in data.Medals do
		if not Util.isShortString(id, ID_LENGTH) or not (Util.isInteger(count) and count >= 0) then
			return false, "Medals entries must be id -> whole count"
		end
	end
	if not Util.isArray(data.RecentMatchIds) or #data.RecentMatchIds > ProgressionConfig.RecentMatchMemory then
		return false, "RecentMatchIds must be a short array"
	end
	for _, id in data.RecentMatchIds do
		if not Util.isShortString(id, ProgressionConfig.MatchIdMaxLength) then
			return false, "RecentMatchIds must hold match ids"
		end
	end
	for _, key in { "CreatedAt", "LastLoginAt" } do
		if not (MathUtil.isFinite(data[key]) and data[key] >= 0) then
			return false, key .. " must be a timestamp"
		end
	end
	if not (Util.isInteger(data.Logins) and data.Logins >= 0) then
		return false, "Logins must be a whole number >= 0"
	end
	local historyOk, historyReason = MatchHistory.validate(data.RecentMatches)
	if not historyOk then
		return false, historyReason
	end
	local loadoutsOk, loadoutsReason = validateLoadouts(data)
	if not loadoutsOk then
		return false, loadoutsReason
	end
	local inventoryOk, inventoryReason = validateInventory(data)
	if not inventoryOk then
		return false, inventoryReason
	end
	local storeOk, storeReason = validateStore(data)
	if not storeOk then
		return false, storeReason
	end
	local questsOk, questsReason = validateQuests(data)
	if not questsOk then
		return false, questsReason
	end
	local titleOk, titleReason = validateTitle(data)
	if not titleOk then
		return false, titleReason
	end
	local cratesOk, cratesReason = validateCrates(data)
	if not cratesOk then
		return false, cratesReason
	end
	local passivesOk, passivesReason = validatePassives(data)
	if not passivesOk then
		return false, passivesReason
	end
	local consumablesOk, consumablesReason = validateConsumables(data)
	if not consumablesOk then
		return false, consumablesReason
	end
	local keyBindsOk, keyBindsReason = KeyBinds.validateBinds(data.KeyBinds) -- (v12, key rebinding)
	if not keyBindsOk then
		return false, keyBindsReason
	end
	local skinByGunOk, skinByGunReason = validateSkinByGun(data) -- (2026-10-30, W3)
	if not skinByGunOk then
		return false, skinByGunReason
	end
	-- (2026-11-04, Shop build; additive at v12) Gems: absent (a migrated profile not reconciled yet) or a whole number in range
	if data.Gems ~= nil and not (Util.isInteger(data.Gems) and data.Gems >= 0 and data.Gems <= ProfileSchema.MaxGems) then
		return false, "Gems must be a whole number in range"
	end
	-- (2026-11-04, Missions build; additive at v12) Missions: absent (not drawn yet) or exactly MissionsStore's shape
	local missionsOk, missionsReason = MissionsStore.validate(data.Missions)
	if not missionsOk then
		return false, missionsReason
	end
	local purchaseLogOk, purchaseLogReason = validatePurchaseLog(data) -- (v14, audit 2026-11-13, decision 1)
	if not purchaseLogOk then
		return false, purchaseLogReason
	end
	-- (v15, audit 2026-11-13, decision 6) Ranked: absent (never played ranked) or a record RankedRecord.reconcile keeps as it is
	if data.Ranked ~= nil and not (type(data.Ranked) == "table" and Util.deepEqual((RankedRecord.reconcile(data.Ranked, 0, 0)), data.Ranked)) then
		return false, "Ranked must be a ranked record (RankedService/RankedRecord)"
	end
	local storable, why = Util.checkStorable(data)
	if not storable then
		return false, why
	end
	return true, nil
end

--[[
	Turns a stored profile (any version) into current data: migrate, then reconcile. Future versions
	are reconciled for read-only use (never saved back).
]]
function ProfileSchema.load(stored: any, now: number): LoadedProfile
	local migration = Migrations.run(stored, { Now = now })
	if migration.Error ~= nil then
		return {
			Data = nil,
			FromVersion = migration.FromVersion,
			Migrated = false,
			Future = false,
			Repairs = {},
			Error = migration.Error,
		}
	end
	local data, repairs = ProfileSchema.reconcile(migration.Data, now)
	if migration.Future then
		-- reconcile() stamps the current version; the stored copy keeps the newer one untouched.
		repairs = {}
	end
	return {
		Data = data,
		FromVersion = migration.FromVersion,
		Migrated = migration.FromVersion < migration.ToVersion,
		Future = migration.Future,
		Repairs = repairs,
		Error = nil,
	}
end

-- A loadout with every slot's skin filled (the slot item's default skin where none is stored).
function ProfileSchema.filledLoadout(loadout: LoadoutData): LoadoutSlots
	local skins: { [string]: string } = {}
	for _, slot in SKIN_SLOTS do
		local itemId = (loadout :: any)[slot] :: string
		local skin = loadout.Skins[slot] or ItemCatalog.DefaultSkinOf(itemId)
		if skin ~= nil then
			skins[slot] = skin
		end
	end
	local random: { [string]: boolean }? = nil -- (v11, Equip frame v2) the stored Random slots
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
end

-- Shop-order rank of a copy (arsenal items, each before its skins; then other items). (weapon showroom) Every
-- catalog key, so premium bundle skins (left out of the coin shop's ShopKeys) still sort right after their item.
local SHOP_RANK: { [string]: number } = {}
for index, key in ItemCatalog.CatalogKeys() do
	SHOP_RANK[key] = index
end

local function rankOf(copy: ItemInstance): number
	local rank = SHOP_RANK[ItemCatalog.KeyOf(copy.ItemId, copy.SkinId)]
	if rank ~= nil then
		return rank
	end
	local item = ItemCatalog.Items[copy.ItemId]
	return if item ~= nil then 1000 + item.SortOrder else 100000
end

-- The owned copies in view order.
local function itemViews(inventory: InventoryData): { InventoryItemView }
	local list: { InventoryItemView } = {}
	local ranks: { [string]: number } = {}
	for id, copy in inventory.Items do
		table.insert(list, { Id = id, ItemId = copy.ItemId, SkinId = copy.SkinId, Serial = copy.Serial })
		ranks[id] = rankOf(copy)
	end
	table.sort(list, function(a: InventoryItemView, b: InventoryItemView): boolean
		local ra, rb = ranks[a.Id], ranks[b.Id]
		if ra ~= rb then
			return ra < rb
		end
		local na, nb = instanceNumber(a.Id), instanceNumber(b.Id)
		if na ~= nb then
			return na < nb
		end
		return a.Id < b.Id
	end)
	return list
end

-- Net worth: the value of every owned copy (ItemCatalog.ValueOf; value = price until RAP exists).
function ProfileSchema.netWorth(data: ProfileData): number
	local total = 0
	for _, copy in data.Inventory.Items do
		total += ItemCatalog.ValueOf(ItemCatalog.KeyOf(copy.ItemId, copy.SkinId))
	end
	return total
end

-- The owned weapon item ids (legacy ProfileView.OwnedWeapons), catalog order.
local function ownedWeapons(data: ProfileData): { string }
	local seen: { [string]: boolean } = {}
	local ids: { string } = {}
	for _, copy in data.Inventory.Items do
		local item = ItemCatalog.Items[copy.ItemId]
		if copy.SkinId == nil and item ~= nil and item.Kind == "Weapon" and not seen[copy.ItemId] then
			seen[copy.ItemId] = true
			table.insert(ids, copy.ItemId)
		end
	end
	table.sort(ids, function(a: string, b: string): boolean
		return ItemCatalog.Items[a].SortOrder < ItemCatalog.Items[b].SortOrder
	end)
	return ids
end

-- (v6, weekly quests) The owner's view of the week's quests (Types/Player.QuestsView, CONTRACT.md §2): per slot the
-- tier, text, target, progress, reward and done; ResetsAt = QuestWeek.resetsAt(Week) (0 while never drawn).
local function questsView(data: ProfileData): QuestsView
	local quests: any = if type(data.Quests) == "table" then data.Quests else {}
	local week = if Util.isInteger(quests.Week) then quests.Week else 0
	local slots: { QuestSlotView } = {}
	for _, slot in (if type(quests.Slots) == "table" then quests.Slots else {}) do
		table.insert(slots, {
			Tier = slot.Tier,
			Text = slot.Text,
			Target = slot.Target,
			Progress = slot.Progress,
			Reward = { Kind = slot.Reward.Kind, Amount = slot.Reward.Amount },
			Done = slot.Paid == true or slot.Progress >= slot.Target,
		})
	end
	return {
		Enabled = QuestConfig.Enabled,
		Week = week,
		ResetsAt = if week > 0 then QuestWeek.resetsAt(week) else 0,
		Slots = slots,
	}
end

-- (v9, weapons screen) A deep copy of the equipped passives per weapon. (audit 2026-11-12, server_meta#1) Only
-- PassiveConfig weapons and their own passive ids: ids this build does not know stay stored, unseen.
local function passivesView(data: ProfileData): { [string]: { string } }
	local copy: { [string]: { string } } = {}
	if type(data.Passives) == "table" then
		for itemId, list in data.Passives do
			if not isPassiveWeapon(itemId) then
				continue
			end
			local known: { string } = {}
			for _, id in list do
				if PassiveConfig.find(itemId, id) ~= nil then
					table.insert(known, id)
				end
			end
			if #known > 0 then
				copy[itemId] = known
			end
		end
	end
	return copy
end

-- (audit 2026-11-12, server_meta#1) A copy of an id -> number table with only the ids `known` accepts (the owner view
-- of Crates, Consumables and Boosts: ids this build does not know stay stored, unseen).
local function knownCopy(raw: any, known: (string) -> boolean): { [string]: number }
	local copy: { [string]: number } = {}
	if type(raw) == "table" then
		for id, value in raw do
			if type(id) == "string" and known(id) then
				copy[id] = value
			end
		end
	end
	return copy
end

-- The owner's view (Types/Player.ProfileView): fresh tables, safe to hand to other code.
function ProfileSchema.toView(data: ProfileData, extras: ViewExtras?): ProfileView
	local xpToNext = ProgressionConfig.XpToNextLevel(data.Level)
	local loadouts: { LoadoutSlots } = {}
	for _, loadout in data.Loadouts do
		table.insert(loadouts, ProfileSchema.filledLoadout(loadout))
	end
	local selected = data.Loadouts[data.SelectedLoadout] or data.Loadouts[1]
	local exists: { [string]: number } = {}
	local known = if extras ~= nil then extras.Exists else nil
	if known ~= nil then
		for _, key in ItemCatalog.CatalogKeys() do -- (weapon showroom) premium skins too ("#0042 of N")
			exists[key] = known[key] or 0
		end
	end
	local inventory: InventoryView = {
		Version = ProfileSchema.InventoryViewVersion,
		Coins = data.Currency,
		NetWorth = ProfileSchema.netWorth(data),
		SelectedLoadout = data.SelectedLoadout,
		Loadouts = loadouts,
		Items = itemViews(data.Inventory),
		Favorites = table.clone(data.Favorites),
		Exists = exists,
	}
	local view: ProfileView = {
		SchemaVersion = data.SchemaVersion,
		Level = data.Level,
		Xp = math.min(data.Xp, if data.Level >= LEVEL.Max then xpToNext else math.huge),
		XpToNextLevel = xpToNext,
		Currency = data.Currency,
		Loadout = ItemCatalog.LegacyLoadout(selected),
		OwnedWeapons = ownedWeapons(data),
		OwnedCosmetics = table.clone(data.OwnedCosmetics),
		Settings = table.clone(data.Settings),
		Stats = table.clone(data.Stats),
		RecentMatches = MatchHistory.copy(data.RecentMatches),
		Inventory = inventory,
		Quests = questsView(data), -- (v6, weekly quests)
		-- (v7, titles) (audit 2026-11-12, server_meta#1) a stored title this build does not know shows as none
		EquippedTitle = if TitleConfig.IsTitle(data.EquippedTitle) then data.EquippedTitle else TitleConfig.None,
		Crates = knownCopy(data.Crates, CrateConfig.IsCrate), -- (v8, skin crates) the counts (audit 2026-11-12: known ids)
		Passives = passivesView(data), -- (v9, weapons screen) the equipped passives per weapon
		Seen = if type(data.Seen) == "table" then table.clone(data.Seen) else {}, -- (v9) the NEW-badge keys seen
		-- (v10, Inventory build) the consumables held and the boosts' end times (unix seconds)
		Consumables = knownCopy(data.Consumables, ConsumableConfig.IsItem), -- (audit 2026-11-12) known ids only
		Boosts = knownCopy(data.Boosts, isBoostKind) :: any,
		-- (2026-10-30, minimal Weapons screen W3) the skin worn per gun (a copy)
		SkinByGun = if type(data.SkinByGun) == "table" then table.clone(data.SkinByGun) else {},
	}
	-- (v5, weapon showroom S18) all-time splats per weapon item id (the showroom's KILLS chip). Types/Player.ProfileView
	-- does not declare WeaponKills yet (requested from the lead), hence the untyped alias.
	local extended: any = view
	extended.WeaponKills = if type(data.WeaponKills) == "table" then table.clone(data.WeaponKills) else {}
	-- (v12, key rebinding) the rebound keys (a copy; KeyBindsController applies them). Types/Player.ProfileView does not
	-- declare KeyBinds yet (the coordinator owns that file), hence the untyped alias.
	extended.KeyBinds = KeyBinds.sanitize(data.KeyBinds)
	-- (2026-11-04, Shop build; additive at v12) the gem balance (the lobby, Shop and Missions counters). Types/Player.ProfileView
	-- does not declare Gems yet (the coordinator owns that file), hence the untyped alias.
	extended.Gems = if type(data.Gems) == "number" then data.Gems else 0
	-- (2026-11-04, Missions build; additive at v12) the Missions screen's data (Shared/Missions/MissionsView: nil until the first
	-- day is drawn). Types/Player.ProfileView does not declare it (the coordinator owns that file), hence the untyped alias.
	extended.Missions = MissionsView.view(data.Missions, data.Quests, nil)
	return view
end

return ProfileSchema
