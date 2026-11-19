--!strict
--[[
	RequestSchemas — strict payload validators (Schema) for the wave H client requests
	(Documentation/WAVE_H.md §4.2; payload types in Types/Net). Each validator checks the shape and the
	contract ranges only (closed tables, finite numbers, integer slots / indices, bounded ids); the owner
	still checks state, ownership, rates and sequences.

		Net.Server.SetValidator("RequestDeploy", RequestSchemas.Validators.RequestDeploy)

	Owners (RotationService: Chat 31, WeaponService: Chat 32, InventoryService: Chat 35, StoreService: weapon
	showroom 2026-10-08) should register these (or stricter ones) with their handlers; they all do (the temporary
	RequestStubService is gone, Chat 39).
	Owner: Chat 30 (wave H contracts; RequestStorePurchase: weapon showroom stream B; RequestSetPassives /
	RequestMarkSeen: weapons screen build, helper S, 2026-10-13; RequestOpenCrate / RequestUseItem: InkShot Inventory build,
	helper S, 2026-10-13; RequestMapVote { OptionId | MapId }: map voting build, mv-server, 2026-10-22; RequestWearSkin:
	minimal Weapons screen W3, lm-weapons, 2026-10-30; RequestStorePurchase Kind "Pack" / "Deal": Shop build,
	shop-systems, 2026-11-04; RequestClaimMission / RequestMissionsReset: Missions build, ms-systems, 2026-11-04;
	RequestSetFavorite: FinalWeapons FAVORITE, 2026-11-08; RequestStorePurchase Kind "Offer" + gifts of deals / packs and
	RequestGiftCheck: Shop v2, shop2-server, 2026-11-11).
]]

local CrateConfig = require(script.Parent.Parent.Config.CrateConfig) -- (Inventory build) MaxOpen
local MissionsConfig = require(script.Parent.Parent.Config.MissionsConfig) -- (Missions build) slots per kind
local PassiveConfig = require(script.Parent.Parent.Config.PassiveConfig)
local QuestConfig = require(script.Parent.Parent.Config.QuestConfig) -- (Inventory build) SlotsPerWeek
local Schema = require(script.Parent.Schema)

type Validator = Schema.Validator

local MAX_ID_LENGTH = 64 -- item / skin / map / special / bundle ids
local LOADOUT_COUNT = 4
local SLOT_COUNT = 3 -- 1 Primary, 2 Secondary, 3 Utility
local MAX_USER_ID = 2 ^ 53 -- gift recipients (Studio test players have negative user ids)
-- (weapons screen) passive ids one RequestSetPassives may carry (more than PassiveConfig.Slots, so the server answers a
-- long list with TooMany), and the longest NEW-badge key (ProfileSchema.SeenKeyLength)
local MAX_PASSIVES_ASKED = 8
local SEEN_KEY_LENGTH = 64

local function id(): Validator
	return Schema.string({ minLength = 1, maxLength = MAX_ID_LENGTH })
end

local sequence = Schema.number({ min = 0, integer = true })
local clientTime = Schema.number({ min = 0 })
local slot = Schema.number({ min = 1, max = SLOT_COUNT, integer = true })
local loadoutIndex = Schema.number({ min = 1, max = LOADOUT_COUNT, integer = true })

-- (2026-10-14, Equip frame v2) slot names -> true: the slots that roll one owned item at every spawn (PLAN D7 A)
local function randomSlots(): Validator
	return Schema.optional(Schema.table({
		Primary = Schema.optional(Schema.boolean()),
		Secondary = Schema.optional(Schema.boolean()),
		Utility = Schema.optional(Schema.boolean()),
		Special = Schema.optional(Schema.boolean()),
	}))
end

local function slotSkins(): Validator
	return Schema.optional(Schema.table({
		Primary = Schema.optional(id()),
		Secondary = Schema.optional(id()),
		Utility = Schema.optional(id()),
	}))
end

--[[
	(map voting 2026-10-22, reference/map_voting/build/CONTRACT.md) RequestMapVote: { OptionId } (the vote screen V2: an
	offered option, "<MapId>:<ModeId>", or the reserved "Lobby") or { MapId } (the V1 screen, the rollback): a closed
	table with exactly one of the two, each a 1-64 byte UTF-8 string.
]]
local mapVoteFields = Schema.table({ OptionId = Schema.optional(id()), MapId = Schema.optional(id()) })
local function mapVote(value: any): (boolean, string?)
	local ok, problem = mapVoteFields(value)
	if not ok then
		return false, problem
	end
	if (value.OptionId == nil) == (value.MapId == nil) then
		return false, "exactly one of OptionId, MapId"
	end
	return true, nil
end

--[[
	(Shop build, shop-systems, 2026-11-04; reference/shop/build/CONTRACT.md §4.7) RequestStorePurchase: { Kind = "Buy" |
	"Gift", BundleId, RecipientUserId? } (the weapon showroom's Robux bundles), { Kind = "Pack", PackId } (a gem pack) or
	{ Kind = "Deal", DealId } (a daily deal): a closed table that carries exactly the id its Kind needs (1-64 byte UTF-8);
	RecipientUserId only with a bundle (as before). StoreService checks the ids, today's deals and ownership.
	(Shop v2, shop2-server, 2026-11-11; reference/shop_v2/build/CONTRACT.md §4.7) + { Kind = "Offer", OfferId } (CRATES &
	BOOSTS bought with gems), and a Gift names exactly one of BundleId / DealId / PackId (gifts of deals and packs, D34;
	RecipientUserId as before). Offers are never gifted (a Gift with an OfferId is refused here).
]]
local storePurchaseFields = Schema.table({
	Kind = Schema.string({ oneOf = { "Buy", "Gift", "Pack", "Deal", "Offer" } }),
	BundleId = Schema.optional(id()),
	PackId = Schema.optional(id()),
	DealId = Schema.optional(id()),
	OfferId = Schema.optional(id()), -- (Shop v2)
	RecipientUserId = Schema.optional(Schema.number({ min = -MAX_USER_ID, max = MAX_USER_ID, integer = true })),
})
local STORE_ID_FIELDS = { "BundleId", "PackId", "DealId", "OfferId" }
local STORE_ID_OF_KIND: { [string]: string } = { Buy = "BundleId", Gift = "BundleId", Pack = "PackId", Deal = "DealId", Offer = "OfferId" }
local GIFT_ID_FIELDS: { [string]: boolean } = { BundleId = true, DealId = true, PackId = true } -- (Shop v2)
local function storePurchase(value: any): (boolean, string?)
	local ok, problem = storePurchaseFields(value)
	if not ok then
		return false, problem
	end
	local kind: string = value.Kind
	if kind == "Gift" then
		-- (Shop v2) exactly one of BundleId / DealId / PackId; never an OfferId
		local named = 0
		for _, field in STORE_ID_FIELDS do
			if value[field] ~= nil then
				if not GIFT_ID_FIELDS[field] then
					return false, field .. ": not allowed with Kind Gift"
				end
				named += 1
			end
		end
		if named ~= 1 then
			return false, "exactly one of BundleId, DealId, PackId"
		end
		return true, nil
	end
	local needed = STORE_ID_OF_KIND[kind]
	for _, field in STORE_ID_FIELDS do
		if field == needed and value[field] == nil then
			return false, field .. ": required"
		elseif field ~= needed and value[field] ~= nil then
			return false, field .. ": not allowed with Kind " .. kind
		end
	end
	if value.RecipientUserId ~= nil and needed ~= "BundleId" then
		return false, "RecipientUserId: not allowed with Kind " .. kind
	end
	return true, nil
end

--[[
	(2026-11-04, Missions build, ms-systems; reference/missions/build/CONTRACT.md §4) RequestClaimMission: { Kind, Slot } with
	Slot in that kind's range (Daily 1..MissionsConfig.SlotsPerDay, Special 1..2, Tier 1..Track.Tiers); MissionsService checks
	the row is done and unclaimed. RequestMissionsReset: { Day } (the UTC day the client's view shows).
]]
local CLAIM_SLOTS: { [string]: number } = {
	Daily = MissionsConfig.SlotsPerDay,
	Special = 2,
	Tier = MissionsConfig.Track.Tiers,
}
local claimFields = Schema.table({
	Kind = Schema.string({ oneOf = { "Daily", "Special", "Tier" } }),
	Slot = Schema.number({ min = 1, max = 64, integer = true }),
})
local function claimMission(value: any): (boolean, string?)
	local ok, problem = claimFields(value)
	if not ok then
		return false, problem
	end
	if value.Slot > (CLAIM_SLOTS[value.Kind] or 0) then
		return false, "Slot out of range for " .. tostring(value.Kind)
	end
	return true, nil
end

--[[
	(2026-11-11, FinalInventory pages build, inv2-data; reference/final_inventory_v2/build/CONTRACT.md §4.6)
	RequestEquipTitle: { TitleId } with TitleId "" (take the worn title off) or a string no longer than the longest
	Shared/Config/TitleConfig id; TitleService checks it is a title the player owns, and Developer.
	(audit 2026-11-13, Round 5, shared#21) The longest id is read on the first check, not at require time.
]]
local equipTitleSchema: Validator? = nil
local function equipTitle(value: any): (boolean, string?)
	local schema = equipTitleSchema
	if schema == nil then
		local TitleConfig = require(script.Parent.Parent.Config.TitleConfig)
		local longest = 1
		for _, entry in TitleConfig.List do
			longest = math.max(longest, #entry.Id)
		end
		schema = Schema.table({ TitleId = Schema.string({ minLength = 0, maxLength = longest }) })
		equipTitleSchema = schema
	end
	return (schema :: Validator)(value)
end

local RequestSchemas = {}

RequestSchemas.LoadoutCount = LOADOUT_COUNT
RequestSchemas.SlotCount = SLOT_COUNT
RequestSchemas.SlotNames = table.freeze({ "Primary", "Secondary", "Utility" })

RequestSchemas.Validators = table.freeze({
	RequestDeploy = Schema.table({ LoadoutIndex = Schema.optional(loadoutIndex) }),
	RequestMapVote = mapVote, -- (map voting 2026-10-22) exactly one of OptionId / MapId (was { MapId = id() })
	RequestSwitchSlot = Schema.table({ Seq = sequence, Slot = slot, ClientTime = clientTime }),
	RequestReload = Schema.table({ Seq = sequence, Slot = slot, ClientTime = clientTime }),
	RequestSaveLoadout = Schema.table({
		Index = loadoutIndex,
		Primary = id(),
		Secondary = id(),
		Utility = id(),
		Special = id(),
		Skins = slotSkins(),
		Random = randomSlots(), -- (2026-10-14, Equip frame v2)
	}),
	RequestSelectLoadout = Schema.table({ Index = loadoutIndex }),
	-- (2026-10-14, Equip frame v2) the Equip frame's slots for the next spawn (InventoryService checks ownership)
	RequestEquipLoadout = Schema.table({
		Primary = id(),
		Secondary = id(),
		Utility = id(),
		Special = id(),
		Skins = slotSkins(),
		Random = randomSlots(),
	}),
	RequestPurchaseItem = Schema.table({ ItemId = id(), SkinId = Schema.optional(id()) }),
	-- (weapon showroom) buy or gift a Robux bundle; the server checks the bundle, the recipient and ownership.
	-- (Shop build, 2026-11-04) or buy a gem pack / a daily deal (storePurchase above: exactly the id its Kind needs)
	-- (Shop v2, 2026-11-11) or a CRATES & BOOSTS offer for gems (Kind "Offer"), or gift a deal / pack
	RequestStorePurchase = storePurchase,
	-- (Shop v2, shop2-server, 2026-11-11) the Shop gift picker: which players in this server own the item (StoreService
	-- answers Notify GiftCheck; an unknown id is answered with nobody and reported)
	RequestGiftCheck = Schema.table({ Kind = Schema.string({ oneOf = { "Bundle", "Deal", "Pack" } }), Id = id() }),
	-- (weapons screen build, 2026-10-13, helper S) the passives of one weapon (InventoryService checks the weapon, the
	-- ids, duplicates, PassiveConfig.Slots and the unlocks) and the NEW-badge keys seen (at most
	-- PassiveConfig.MaxSeenPerRequest; the server ignores unknown keys)
	RequestSetPassives = Schema.table({
		ItemId = id(),
		Passives = Schema.array(id(), { maxLength = MAX_PASSIVES_ASKED }),
	}),
	RequestMarkSeen = Schema.table({
		Keys = Schema.array(
			Schema.string({ minLength = 1, maxLength = SEEN_KEY_LENGTH }),
			{ maxLength = PassiveConfig.MaxSeenPerRequest }
		),
	}),
	-- (InkShot Inventory build, 2026-10-13, helper S) Inventory OPEN ×N (CrateService checks the crate, the lobby, the
	-- crates owned and the busy lock) and USE (ConsumableService checks the item, the count and the quest slot)
	RequestOpenCrate = Schema.table({
		CrateId = id(),
		Count = Schema.number({ min = 1, max = CrateConfig.MaxOpen, integer = true }),
	}),
	RequestUseItem = Schema.table({
		ItemId = id(),
		Slot = Schema.optional(Schema.number({ min = 1, max = QuestConfig.SlotsPerWeek, integer = true })),
	}),
	-- (minimal Weapons screen W3, 2026-10-30, lm-weapons) wear a skin on one gun, saved per gun (InventoryService checks
	-- the gun, the skin, that it is that gun's and ownership; "Default" takes the worn skin off)
	RequestWearSkin = Schema.table({ ItemId = id(), SkinId = id() }),
	-- (FinalWeapons FAVORITE, 2026-11-08) a gun's favourite star, saved in the profile's Favorites (InventoryService checks
	-- the gun, ownership and DataConfig.MaxFavorites)
	RequestSetFavorite = Schema.table({ ItemId = id(), On = Schema.boolean() }),
	-- (2026-11-04, Missions build, ms-systems) Missions CLAIM (a row's kind and slot) and the daily RESET (the client's UTC day)
	RequestClaimMission = claimMission,
	RequestMissionsReset = Schema.table({ Day = Schema.number({ min = 0, max = 2 ^ 31, integer = true }) }),
	-- (2026-11-11, FinalInventory pages build, inv2-data) the Inventory's EQUIP on a title: a title id or "" (take it off)
	RequestEquipTitle = equipTitle, -- (audit 2026-11-13, shared#21) the same schema, built on the first check
} :: { [string]: Validator })

return RequestSchemas
