--!strict
--[[
	StoreService/Store — the Robux store's server logic (weapon showroom, 2026-10-08; PLAN §§9-10, decisions S1
	Robux developer products, S3 gifts to anyone, S4 limited bundles with serials, S11 the bundle includes its weapon,
	S13 fixed contents). StoreService wires the live services into one Store; specs build their own on a
	ProfileManager + Inventory over a MockDataStore. Nothing here touches MarketplaceService or Players directly.

	Requests (RequestStorePurchase { Kind = "Buy" | "Gift", BundleId, RecipientUserId? }, Net-validated):
	  Buy:  the bundle exists and its skins are catalog skins, it is on sale (StartsAt <= now < EndsAt), the player
	        does not own every skin, ProductId ~= 0 ("NoProduct") -> the server prompts ProductId itself.
	  Gift: the same bundle checks, a recipient other than the buyer who exists (in this server, else a user name
	        lookup) and does not own the bundle (their loaded profile, else their saved profile) -> PendingGift
	        { BundleId, RecipientUserId, Expires } is written, then GiftProductId is prompted. A gift token the
	        player already holds for this bundle (a gift that could not be delivered) is sent instead: no new purchase.
	  Refusals answer StoreResult { Ok = false, Reason }; a closed prompt answers Reason = "Cancelled".
	ProcessReceipt (the game's ONE handler, set by StoreService):
	  * NotProcessedYet while the buyer is not in this server or their profile is not loaded (waits ReceiptLoadWait).
	  * Buy: ONE profile update (Inventory.GrantCopiesAsync, serials reserved first) adds the missing base weapon
	    (S11) and skins and records the PurchaseId in Receipts; a PurchaseId already there grants nothing again.
	    Then SaveAsync, and only then PurchaseGranted (any failure: NotProcessedYet, retried by Roblox).
	  * Gift: the buyer first gets a GiftToken { BundleId, PurchaseId, At, RecipientUserId = PendingGift's } (same
	    idempotency), saved; then the token is delivered: a recipient loaded in this server gets the copies at once
	    (their Receipts remember "gift:<PurchaseId>") and GiftReceived; anyone else gets a GiftInbox entry, claimed
	    on their next join. A failed delivery keeps the token with the buyer (retried on their join while it names a
	    recipient; a recipient who owns the bundle frees the token for another gift).
	  * A purchase whose bundle became fully owned meanwhile, or an inbox gift for someone who owns it, becomes a
	    gift token of that player instead (no Robux is lost to a race).
	Notify kinds (Shared/Types/Net, stream C's client): StoreCatalog { Bundles = { [id] = { PriceRobux?, OnSale,
	Owned, Purchasable, Giftable } } } on join and after every grant; StoreResult { BundleId, Action, Ok, Reason?,
	Granted?, Serials?, RecipientUserId?, Detail? }; GiftReceived { BundleId, FromUserId, FromName, Granted?,
	Serials?, AsToken? }.
	Studio tools (StoreService:DevCommand): SimulateAsync runs ProcessReceiptFor with a fake receipt (product ids may
	still be 0), ResetAsync removes the bundle skins, receipts, tokens and the pending gift of a test profile.
	(Shop build, shop-systems, 2026-11-04; reference/shop/build/CONTRACT.md §4.7, record build/systems/CHANGES.md) Gem
	packs and daily deals (Shared/Config/ShopCatalog) ride the same request and the same ONE receipt handler:
	  RequestStorePurchase { Kind = "Pack", PackId } / { Kind = "Deal", DealId }: the pack / deal exists (an unknown id is
	    reported like a bundle's), a deal is one of today's (ShopCatalog.dealsAt(now), else "NotOnSale") and not owned
	    ("AlreadyOwned"), its product id is not 0 ("NoProduct") -> the server prompts that product.
	  ProcessReceipt: a product no bundle sells is looked up in ShopCatalog (ofProduct). ONE profile update records the
	    PurchaseId in Receipts and grants: a pack its Gems (DataService/Gems, clamped at Gems.Max); a deal its skin (+ the
	    base weapon when missing, as bundles) through Inventory.GrantCopiesAsync, or its RefundGems instead when the skin
	    was owned meanwhile (Reason "Refunded", no Robux lost). Then SaveAsync, and only then PurchaseGranted; a replayed
	    PurchaseId grants nothing. A deal's receipt is granted whatever today's deals are (it was paid).
	  StoreResult always carries Kind ("Buy" | "Gift" | "Pack" | "Deal"; a bundle's = its Action); the new kinds add
	    Action "Buy", PackId / DealId, Gems + Balance (gems granted, the new balance) and a deal's Granted / Serials.
	  Studio test purchases (Deps.StudioTest; StoreService: RunService:IsStudio() and ShopCatalog.StudioTestPurchases): a
	    Buy / Pack / Deal request for a product id 0 runs a fake receipt ("studio-<id>") through the real handler instead
	    of a prompt and its StoreResult says Simulated = true; without it (live servers) id 0 stays "NoProduct".
	  StoreCatalog adds Packs { [PackId] = { PriceRobux?, Purchasable } }, Deals { [today's DealId] = { PriceRobux?,
	    Owned, Purchasable } }, Day (the server's UTC day) and StudioTest. SimulateAsync / ResetAsync take Kind "Pack" /
	    "Deal" (PackId / DealId; a reset puts the gems back to 0 or removes the deal skins' copies, never base weapons).
	(Shop v2, shop2-server, 2026-11-11; reference/shop_v2/build/CONTRACT.md §4.7, record build/server/CHANGES.md) The
	two-screen FinalShop page:
	  RequestStorePurchase { Kind = "Offer", OfferId } (CRATES & BOOSTS bought with gems, D31; no prompt, no receipt): the
	    offer exists (an unknown id is reported), is on sale, a crate (a paid random item) is refused "Restricted" for a
	    player whose PolicyService restricts them (Deps.Policy, fail closed, D36), then ONE profile update: Gems.check
	    (refused "NotEnough", Need = price - balance) -> the cap (Crates / Consumables + Count <= MaxOwned 999, else
	    "Full") -> Gems.add(-price) -> the grant. StoreResult { Kind = "Offer", Action = "Buy", OfferId, Ok = true,
	    Gems = -price, Balance, Granted = { Kind = "Crate" | "Consumable", Id, Count } } or { Ok = false, Reason, Need? }.
	  Coin packs (D45) are packs (ShopCatalog Packs with Currency "Coins"): the same request, prompt and ONE receipt
	    handler, whose update adds the coins to the profile's Currency (capped at ProgressionConfig.CurrencyMax);
	    StoreResult Coins + CoinBalance instead of Gems + Balance. Every pack (AllPackOrder) is priced and listed.
	  StoreCatalog adds Offers { [OfferId] = { OnSale, Gems } } (a crate OnSale = false where restricted), Policy
	    { PaidRandomItemsRestricted }, Giftable on Packs / Deals (its gift product exists, or Studio tests it).
	  GiftCheck (RequestGiftCheck { Kind = "Bundle" | "Deal" | "Pack", Id }): Notify GiftCheck { Kind, Id, Owned =
	    { [tostring(userId)] = true } } for the loaded players in this server who own it (Deps.GetPlayers; packs: never).
	  Gifts of deals and packs (D34): { Kind = "Gift", RecipientUserId, DealId | PackId } runs the bundle gift's rules
	    (not yourself, the recipient exists and does not own a skin, on sale = one of today's deals / any pack, the gift
	    product exists or Studio tests it, < MaxGiftTokens; a kept token is sent first). Gift tokens, PendingGift and inbox
	    entries keep their 11-05 fields: BundleId holds the gift's ref ("Deal:<id>" / "Pack:<id>", Store.giftRef), which
	    an 11-05 server cannot resolve and therefore keeps. Gift products: a pack's own, a deal's rarity tier's (the
	    buyer's PendingGift names the deal; a tier receipt with none pays RefundGems: Reason "Refunded"). Delivery: in this
	    server at once (a deal's skin + base gun, a pack's gems / coins, receipt "gift:<id>", Notify GiftReceived with
	    Kind / Id), else a GiftInbox entry { PurchaseId, Kind, Id, BundleId = ref, FromUserId, FromName, At } claimed on
	    join (entries without Kind are bundles). StoreResult { Kind = "Gift", Action = "Gift", DealId | PackId, Ok,
	    RecipientUserId, RecipientName?, Reason?, Detail?, Simulated? } (a bundle's answer is unchanged). Studio test gifts
	    (gift product 0): PendingGift, then a fake receipt through the real path (no prompt; the answer says Simulated).
	Owner: weapon showroom stream B (packs and daily deals: Shop build, shop-systems; Shop v2: shop2-server).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local ShopCatalog = require(ReplicatedStorage.Shared.Config.ShopCatalog) -- (Shop build) gem packs + daily deals
local ConsumableConfig = require(ReplicatedStorage.Shared.Config.ConsumableConfig) -- (Shop v2) MaxOwned
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig) -- (Shop v2) MaxOwned
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig) -- (Shop v2) CurrencyMax (coin packs)
local Arsenal = require(script.Parent.Parent.InventoryService.Arsenal)
local Gems = require(script.Parent.Parent.DataService.Gems) -- (Shop build) the gem balance's write rule
local ProfileSchema = require(script.Parent.Parent.DataService.ProfileSchema)
local GiftInbox = require(script.Parent.GiftInbox)
local StoreConfig = require(script.Parent.StoreConfig)

type Bundle = BundleCatalog.Bundle
type Grant = Arsenal.Grant

export type Action = "Buy" | "Gift"
-- (Shop build, 2026-11-04) the Shop's own request kinds beside a bundle's Buy / Gift
export type ShopKind = "Pack" | "Deal"

-- MarketplaceService.ProcessReceipt's receiptInfo (the fields used here).
export type Receipt = {
	PlayerId: number,
	ProductId: number,
	PurchaseId: string,
	CurrencySpent: number?,
}

-- BundleCatalog's surface (specs pass their own bundles).
export type CatalogLike = {
	Order: { string },
	get: (id: string?) -> Bundle?,
	isOnSale: (bundle: Bundle, now: number) -> boolean,
	ofProduct: (productId: number) -> (Bundle?, Action?),
}

-- (Shop build) ShopCatalog's surface (specs pass their own packs and deals).
export type ShopLike = {
	PackOrder: { string },
	pack: (id: string?) -> any,
	deal: (id: string?) -> any,
	dealsAt: (unix: number) -> { string },
	dayIndex: (unix: number) -> number,
	ofProduct: (productId: number) -> (any, ShopKind?),
	-- (Shop v2) optional: specs' shops may leave them out
	AllPackOrder: { string }?, -- every gem and coin pack (default PackOrder)
	OfferOrder: { string }?, -- CRATES & BOOSTS
	offer: ((id: string?) -> any)?,
	giftProductId: ((kind: string, id: string) -> number)?,
	ofGiftProduct: ((productId: number) -> (string?, any))?,
}

export type DataLike = {
	GetData: (player: Player) -> any, -- a private copy of the stored profile, nil while not loaded
	Update: (player: Player, mutator: (profile: any) -> ()) -> (boolean, string?),
	SaveAsync: (player: Player) -> boolean, -- yields
	IsSaved: (player: Player) -> boolean, -- every change in memory is saved
	CanPersist: (player: Player) -> boolean, -- not a read-only / temporary profile
	RequestSave: ((player: Player) -> ())?,
}

export type CopyGrant = {
	Applied: boolean,
	InstanceIds: { string },
	Keys: { string },
	Serials: { [string]: number },
}

export type InventoryLike = {
	GrantCopiesAsync: (self: any, player: Player, grants: { Grant }, apply: ((profile: any) -> boolean)?) -> (boolean, string?, CopyGrant?),
}

export type MarketLike = {
	Prompt: (player: Player, productId: number) -> (boolean, string?), -- PromptProductPurchase, never raises
	PriceOf: (productId: number) -> number?, -- cached PriceInRobux, nil while unknown
}

export type Logger = {
	Info: (self: any, format: string, ...any) -> (),
	Warn: (self: any, format: string, ...any) -> (),
	Error: (self: any, format: string, ...any) -> (),
}

export type Deps = {
	Data: DataLike,
	Inventory: InventoryLike,
	Market: MarketLike,
	GetStore: () -> GiftInbox.Store?, -- the profile store (gift inboxes, recipients' saved profiles)
	GetPlayer: (userId: number) -> Player?,
	NameOf: ((userId: number) -> string?)?, -- yields; nil = no such user
	Notify: ((player: Player, payload: { Kind: string, Data: { [string]: any } }) -> ())?,
	Report: ((player: Player, category: string, severity: string, detail: string?) -> ())?,
	Catalog: CatalogLike?, -- default BundleCatalog
	Shop: ShopLike?, -- (Shop build) default ShopCatalog
	-- (Shop build) whether this server runs Studio test purchases of product id 0 (default: never; StoreService passes
	-- RunService:IsStudio() and ShopCatalog.StudioTestPurchases)
	StudioTest: (() -> boolean)?,
	-- (Shop v2, D36) whether paid random items (crates bought with gems) are restricted for this player; StoreService reads
	-- PolicyService (fail closed: true until it answers). Default: never restricted (specs)
	Policy: ((player: Player) -> boolean)?,
	GetPlayers: (() -> { Player })?, -- (Shop v2) the players in this server (GiftCheck); default none
	Skins: { [string]: any }?, -- default ItemCatalog.Skins
	Config: StoreConfig.Config?,
	KeyPrefix: string?, -- profile keys (DataConfig.KeyPrefix, default "Player_")
	Now: (() -> number)?,
	Clock: (() -> number)?,
	Wait: ((seconds: number) -> ())?,
	Spawn: ((fn: () -> ()) -> ())?,
	NewId: (() -> string)?, -- simulated receipt ids
	Log: Logger?,
}

type Prompt = {
	Kind: Action | ShopKind, -- (Shop build) Pack / Deal prompts too
	BundleId: string, -- the bundle's id, or (Shop build) the pack's / deal's
	ProductId: number,
	Until: number, -- clock time after which it no longer blocks requests
	RecipientUserId: number?,
}

type Answer = {
	Keys: { string },
	Serials: { [string]: number },
	Reason: string?,
	Data: { [string]: any }?, -- (Shop build) a pack / deal StoreResult, sent as it is
}

type Sender = { UserId: number, Name: string }

local Store = {}
Store.__index = Store

type StoreFields = {
	_data: DataLike,
	_inventory: InventoryLike,
	_market: MarketLike,
	_getStore: () -> GiftInbox.Store?,
	_getPlayer: (number) -> Player?,
	_nameOf: (number) -> string?,
	_notify: ((Player, { Kind: string, Data: { [string]: any } }) -> ())?,
	_report: ((Player, string, string, string?) -> ())?,
	_catalog: CatalogLike,
	_shop: ShopLike, -- (Shop build)
	_skins: { [string]: any },
	_config: StoreConfig.Config,
	_keyPrefix: string,
	_now: () -> number,
	_clock: () -> number,
	_wait: (number) -> (),
	_spawn: (() -> ()) -> (),
	_newId: () -> string,
	_log: Logger?,
	_prompts: { [Player]: Prompt },
	_requesting: { [Player]: boolean },
	_claiming: { [Player]: boolean },
	_delivering: { [string]: boolean },
	_unanswered: { [string]: Answer }, -- purchases granted in memory whose save failed (answered on the retry)
	_studioTest: () -> boolean, -- (Shop build)
	_simulated: { [string]: boolean }, -- (Shop build) Studio test receipts in flight (their StoreResult says Simulated)
	_policy: (Player) -> boolean, -- (Shop v2) paid random items restricted
	_players: () -> { Player }, -- (Shop v2)
	_lookups: { [Player]: number }, -- (audit 2026-11-12, server_meta#28) the last gift lookup of a recipient elsewhere
}

export type Store = typeof(setmetatable({} :: StoreFields, Store))

-- Notify kinds (Shared/Types/Net). (Shop v2) + GiftCheck.
Store.NotifyKinds = table.freeze({ Catalog = "StoreCatalog", Result = "StoreResult", Gift = "GiftReceived", GiftCheck = "GiftCheck" })

local GRANTED = Enum.ProductPurchaseDecision.PurchaseGranted
local NOT_YET = Enum.ProductPurchaseDecision.NotProcessedYet

------------------------------------------------------------------------------------------------
-- Pure rules (specs call them directly)
------------------------------------------------------------------------------------------------

-- The skins of `bundle` that are not a catalog skin of the item the bundle lists them with (misconfigured).
function Store.unknownSkins(bundle: Bundle, skins: { [string]: any }): { string }
	local unknown: { string } = {}
	for _, item in bundle.Items do
		local skin = skins[item.SkinId]
		local base = ItemCatalog.Items[item.ItemId]
		if skin == nil or skin.ItemId ~= item.ItemId or base == nil or base.Arsenal == nil then
			table.insert(unknown, item.SkinId)
		end
	end
	return unknown
end

-- The profile holds every skin of the bundle.
function Store.ownsBundle(profile: any, bundle: Bundle, skins: { [string]: any }): boolean
	for _, item in bundle.Items do
		if not Arsenal.ownsSkin(profile, item.SkinId, skins) then
			return false
		end
	end
	return true
end

-- The copies the profile still lacks: per bundle item its base weapon (S11, once) and then its skin.
function Store.grantsFor(profile: any, bundle: Bundle, skins: { [string]: any }): { Grant }
	local grants: { Grant } = {}
	local weapons: { [string]: boolean } = {}
	for _, item in bundle.Items do
		if not weapons[item.ItemId] and not Arsenal.ownsItem(profile, item.ItemId) then
			weapons[item.ItemId] = true
			table.insert(grants, { ItemId = item.ItemId })
		end
		if not Arsenal.ownsSkin(profile, item.SkinId, skins) then
			table.insert(grants, { ItemId = item.ItemId, SkinId = item.SkinId })
		end
	end
	return grants
end

function Store.hasReceipt(profile: any, receiptId: string): boolean
	return type(profile.Receipts) == "table" and table.find(profile.Receipts, receiptId) ~= nil
end

-- Remembers a receipt id (the newest ProfileSchema.MaxReceipts are kept).
function Store.addReceipt(profile: any, receiptId: string)
	local receipts: { string } = profile.Receipts
	table.insert(receipts, receiptId)
	while #receipts > ProfileSchema.MaxReceipts do
		table.remove(receipts, 1)
	end
end

-- (audit 2026-11-13, decision 1, server_meta#5) Logs one Robux purchase in the BUYER's PurchaseLog (server-only, profile v14):
-- row = { At, PurchaseId, ProductId, Robux (the receipt's CurrencySpent), Kind, Id, Grant }; the newest
-- ProfileSchema.MaxPurchaseLog are kept, like the receipts. Call it in the update that records the buyer's receipt (never
-- for a recipient's "gift:" receipt). Numbers are made whole (a bad one 0) and text is cut to
-- ProfileSchema.PurchaseLogTextLength ("?" when empty), so a row always passes ProfileSchema.validate: the log can never
-- fail the grant it records.
function Store.logPurchase(profile: any, row: { [string]: any })
	local function whole(value: any): number
		return if type(value) == "number" and value >= 0 and value < math.huge then math.floor(value) else 0
	end
	local function text(value: any): string
		local cut = if value == nil then "" else string.sub(tostring(value), 1, ProfileSchema.PurchaseLogTextLength)
		return if cut == "" then "?" else cut
	end
	if type(profile.PurchaseLog) ~= "table" then
		profile.PurchaseLog = {}
	end
	local log: { any } = profile.PurchaseLog
	table.insert(log, {
		At = whole(row.At),
		PurchaseId = row.PurchaseId,
		ProductId = whole(row.ProductId),
		Robux = whole(row.Robux),
		Kind = text(row.Kind),
		Id = text(row.Id),
		Grant = text(row.Grant),
	})
	while #log > ProfileSchema.MaxPurchaseLog do
		table.remove(log, 1)
	end
end

-- The index and the token bought with `purchaseId`, if the profile holds it.
function Store.findToken(profile: any, purchaseId: string): (number?, any)
	for index, token in profile.GiftTokens do
		if token.PurchaseId == purchaseId then
			return index, token
		end
	end
	return nil, nil
end

-- A token of `bundleId` kept for its owner (no delivery pending), oldest first.
function Store.keptToken(profile: any, bundleId: string): any
	for _, token in profile.GiftTokens do
		if token.BundleId == bundleId and token.RecipientUserId == nil then
			return token
		end
	end
	return nil
end

------------------------------------------------------------------------------------------------
-- Construction
------------------------------------------------------------------------------------------------

function Store.new(deps: Deps): Store
	assert(type(deps) == "table" and type(deps.Data) == "table", "Store.new: deps.Data is required")
	assert(type(deps.Inventory) == "table", "Store.new: deps.Inventory is required")
	assert(type(deps.Market) == "table", "Store.new: deps.Market is required")
	assert(type(deps.GetPlayer) == "function", "Store.new: deps.GetPlayer is required")
	local fields: StoreFields = {
		_data = deps.Data,
		_inventory = deps.Inventory,
		_market = deps.Market,
		_getStore = deps.GetStore or function(): GiftInbox.Store?
			return nil
		end,
		_getPlayer = deps.GetPlayer,
		_nameOf = deps.NameOf or function(_userId: number): string?
			return nil
		end,
		_notify = deps.Notify,
		_report = deps.Report,
		_catalog = deps.Catalog or (BundleCatalog :: any),
		_shop = deps.Shop or (ShopCatalog :: any),
		_skins = deps.Skins or ItemCatalog.Skins,
		_config = deps.Config or StoreConfig,
		_keyPrefix = deps.KeyPrefix or "Player_",
		_now = deps.Now or os.time,
		_clock = deps.Clock or os.clock,
		_wait = deps.Wait or function(seconds: number)
			task.wait(seconds)
		end,
		_spawn = deps.Spawn or function(fn: () -> ())
			task.spawn(fn)
		end,
		_newId = deps.NewId or function(): string
			return string.format("%d-%06d", os.time(), math.random(0, 999999))
		end,
		_log = deps.Log,
		_prompts = {},
		_requesting = {},
		_claiming = {},
		_delivering = {},
		_unanswered = {},
		_studioTest = deps.StudioTest or function(): boolean
			return false
		end,
		_simulated = {},
		_policy = deps.Policy or function(_player: Player): boolean
			return false
		end,
		_players = deps.GetPlayers or function(): { Player }
			return {}
		end,
		_lookups = {},
	}
	return setmetatable(fields, Store)
end

------------------------------------------------------------------------------------------------
-- Answers
------------------------------------------------------------------------------------------------

function Store._send(self: Store, player: Player, kind: string, data: { [string]: any })
	local notify = self._notify
	if notify == nil then
		return
	end
	local ok, err = pcall(notify, player, { Kind = kind, Data = data })
	if not ok and self._log ~= nil then
		self._log:Warn("Notify %s to %s failed: %s", kind, player.Name, tostring(err))
	end
end

function Store._result(self: Store, player: Player, data: { [string]: any })
	if data.Kind == nil then
		data.Kind = data.Action -- (Shop build) every StoreResult names its request's Kind (a bundle's = its Action)
	end
	self:_send(player, Store.NotifyKinds.Result, data)
end

function Store._info(self: Store, format: string, ...: any)
	if self._log ~= nil then
		self._log:Info(format, ...)
	end
end

function Store._warn(self: Store, format: string, ...: any)
	if self._log ~= nil then
		self._log:Warn(format, ...)
	end
end

function Store._error(self: Store, format: string, ...: any)
	if self._log ~= nil then
		self._log:Error(format, ...)
	end
end

-- What every bundle looks like to this player (the StoreCatalog Data).
function Store.CatalogFor(self: Store, player: Player): { Bundles: { [string]: { [string]: any } } }
	local data = self._data.GetData(player)
	local now = self._now()
	local bundles: { [string]: { [string]: any } } = {}
	for _, id in self._catalog.Order do
		local bundle = self._catalog.get(id)
		if bundle ~= nil then
			local onSale = self._catalog.isOnSale(bundle, now)
			local usable = #Store.unknownSkins(bundle, self._skins) == 0
			local owned = data ~= nil and Store.ownsBundle(data, bundle, self._skins)
			bundles[id] = {
				PriceRobux = if bundle.ProductId ~= 0 then self._market.PriceOf(bundle.ProductId) else nil,
				OnSale = onSale,
				Owned = owned,
				Purchasable = onSale and usable and not owned and bundle.ProductId ~= 0,
				Giftable = onSale and usable and bundle.GiftProductId ~= 0,
			}
		end
	end
	-- (Shop build) the gem packs and today's deals: their price, whether they can be bought (a product, or Studio's test
	-- purchases while the id is 0) and the deals' ownership; Day = the server's UTC day those deals belong to
	local studio = self._studioTest()
	local packs: { [string]: { [string]: any } } = {}
	for _, id in self._shop.AllPackOrder or self._shop.PackOrder do -- (Shop v2) every gem and coin pack
		local pack = self._shop.pack(id)
		if pack ~= nil then
			packs[id] = {
				PriceRobux = if pack.ProductId ~= 0 then self._market.PriceOf(pack.ProductId) else nil,
				Purchasable = pack.ProductId ~= 0 or studio,
				Giftable = self:_giftProductOf("Pack", pack) ~= 0 or studio, -- (Shop v2)
			}
		end
	end
	local deals: { [string]: { [string]: any } } = {}
	for _, id in self._shop.dealsAt(now) do
		local deal = self._shop.deal(id)
		if deal ~= nil then
			local owned = data ~= nil and Store.ownsDeal(data, deal, self._skins)
			local bad = Store.badDeal(deal, self._skins)
			deals[id] = {
				PriceRobux = if deal.ProductId ~= 0 then self._market.PriceOf(deal.ProductId) else nil,
				Owned = owned,
				Purchasable = not owned and not bad and (deal.ProductId ~= 0 or studio),
				Giftable = not bad and (self:_giftProductOf("Deal", deal) ~= 0 or studio), -- (Shop v2)
			}
		end
	end
	-- (Shop v2) CRATES & BOOSTS: a crate is not on sale where paid random items are restricted (D36, fail closed)
	local restricted = self:_restricted(player)
	local offers: { [string]: { [string]: any } } = {}
	local getOffer = self._shop.offer
	if getOffer ~= nil then
		for _, id in self._shop.OfferOrder or {} do
			local offer = getOffer(id)
			if offer ~= nil then
				offers[id] = { OnSale = offer.OnSale ~= false and not (offer.Random == true and restricted), Gems = offer.Gems }
			end
		end
	end
	return {
		Bundles = bundles,
		Packs = packs,
		Deals = deals,
		Day = self._shop.dayIndex(now),
		StudioTest = studio,
		Offers = offers, -- (Shop v2)
		Policy = { PaidRandomItemsRestricted = restricted }, -- (Shop v2)
	}
end

-- (Shop v2, D36) Whether paid random items (crates for gems) are restricted for this player: Deps.Policy, and true when
-- it fails or answers anything but false (fail closed).
function Store._restricted(self: Store, player: Player): boolean
	local ok, restricted = pcall(self._policy, player)
	return not ok or restricted ~= false
end

-- (Shop v2) The gift product of a bundle / deal / pack entry (0 = none): the shop's giftProductId when it has one (a deal
-- uses its rarity tier's), else the entry's own GiftProductId.
function Store._giftProductOf(self: Store, kind: string, entry: any): number
	local lookup = self._shop.giftProductId
	if kind ~= "Bundle" and lookup ~= nil then
		local ok, productId = pcall(lookup, kind, entry.Id)
		if ok and type(productId) == "number" then
			return productId
		end
	end
	return if type(entry.GiftProductId) == "number" then entry.GiftProductId else 0
end

function Store.SendCatalog(self: Store, player: Player)
	if self._data.GetData(player) == nil then
		return
	end
	self:_send(player, Store.NotifyKinds.Catalog, self:CatalogFor(player))
end

------------------------------------------------------------------------------------------------
-- Requests
------------------------------------------------------------------------------------------------

function Store._busy(self: Store, player: Player): boolean
	if self._requesting[player] then
		return true
	end
	local prompt = self._prompts[player]
	if prompt ~= nil then
		if self._clock() < prompt.Until then
			return true
		end
		self._prompts[player] = nil
	end
	return false
end

function Store._clearPrompt(self: Store, player: Player, productId: number)
	local prompt = self._prompts[player]
	if prompt ~= nil and prompt.ProductId == productId then
		self._prompts[player] = nil
	end
end

-- (Shop v2) `id` is the bundle's id, or a gift's ref ("Deal:<id>" / "Pack:<id>", Store.giftRef).
function Store._prompt(self: Store, player: Player, kind: Action, id: string, productId: number, recipientId: number?): (boolean, string?)
	self._prompts[player] = {
		Kind = kind,
		BundleId = id,
		ProductId = productId,
		Until = self._clock() + self._config.PromptTimeout,
		RecipientUserId = recipientId,
	}
	local ok, err = self._market.Prompt(player, productId)
	if not ok then
		self._prompts[player] = nil
		self:_warn("%s: prompting product %d (%s %s) failed: %s", player.Name, productId, kind, id, tostring(err))
		return false, "PromptFailed"
	end
	self:_info("%s (%d): prompted %s of %s (product %d)", player.Name, player.UserId, kind, id, productId)
	return true, "Prompted"
end

-- The bundle a request names, or nil + reason (an unknown id is reported: the client only offers real bundles).
function Store._bundleOf(self: Store, player: Player, bundleId: any): (Bundle?, string?)
	local bundle = if type(bundleId) == "string" then self._catalog.get(bundleId) else nil
	if bundle == nil then
		local report = self._report
		if report ~= nil then
			report(player, self._config.ViolationCategory, "Low", "UnknownBundle " .. tostring(bundleId))
		end
		return nil, "UnknownBundle"
	end
	if #Store.unknownSkins(bundle, self._skins) > 0 then
		self:_error("bundle %s lists skins the catalog does not have: %s", bundle.Id, table.concat(Store.unknownSkins(bundle, self._skins), ", "))
		return nil, "Unavailable"
	end
	return bundle, nil
end

-- Whether `recipientId` may get `item` as a gift: exists, does not own it. Yields (name lookup, saved profile).
-- (Shop v2) `item` is a GiftItem (a bundle, deal or pack; a pack is never owned).
function Store._checkRecipientAsync(self: Store, recipientId: number, item: GiftItem): (boolean, string?)
	if recipientId == 0 or math.floor(recipientId) ~= recipientId then
		return false, "UnknownRecipient"
	end
	local present = self._getPlayer(recipientId)
	if present ~= nil then
		local data = self._data.GetData(present)
		if data ~= nil then
			if Store.ownsGift(data, item, self._skins) then
				return false, "RecipientOwns"
			end
			return true, nil
		end
	elseif recipientId < 0 then
		return false, "UnknownRecipient" -- negative ids are Studio test players, who can only be gifted while present
	elseif self._nameOf(recipientId) == nil then
		return false, "UnknownRecipient"
	end
	if item.Kind == "Pack" then
		return true, nil -- (Shop v2) nobody owns a pack: no saved profile to read
	end
	local readable, saved = self:_savedProfileAsync(recipientId)
	if not readable then
		return false, "TryAgain"
	end
	if saved ~= nil and Store.ownsGift(saved, item, self._skins) then
		return false, "RecipientOwns"
	end
	return true, nil
end

-- (Shop v2) A gift's recipient's name for its StoreResult: in this server, else the (cached) user name lookup. Yields.
function Store._recipientName(self: Store, userId: number): string?
	local present = self._getPlayer(userId)
	if present ~= nil then
		return present.Name
	end
	if userId < 0 then
		return nil
	end
	local ok, name = pcall(self._nameOf, userId)
	return if ok and type(name) == "string" then name else nil
end

-- A user's saved profile as current data (nil: never played). Yields. Returns (readable, data).
function Store._savedProfileAsync(self: Store, userId: number): (boolean, any)
	local store = self._getStore()
	if store == nil then
		return false, nil
	end
	local ok, value = pcall(function(): any
		return (store :: any):GetAsync(self._keyPrefix .. tostring(userId))
	end)
	if not ok then
		self:_warn("reading the saved profile of %d failed: %s", userId, tostring(value))
		return false, nil
	end
	if value == nil then
		return true, nil
	end
	local stored = if type(value) == "table" and value.Format ~= nil then value.Profile else value
	local loaded = ProfileSchema.load(stored, self._now())
	if loaded.Data == nil then
		return false, nil
	end
	return true, loaded.Data
end

--[[
	A gift's checks before its prompt and the PendingGift it leaves (requests and StoreSimulate). Yields.
	Returns (true) or (false, reason): NoRecipient | SelfGift | UnknownRecipient | RecipientOwns | TryAgain | UpdateFailed.
]]
function Store._prepareGiftAsync(self: Store, player: Player, item: GiftItem, recipientId: any): (boolean, string?)
	if type(recipientId) ~= "number" or recipientId ~= recipientId or math.floor(recipientId) ~= recipientId then
		return false, "NoRecipient"
	end
	if recipientId == player.UserId then
		return false, "SelfGift"
	end
	local found, why = self:_checkRecipientAsync(recipientId, item)
	if not found then
		return false, why
	end
	local expires = self._now() + self._config.PendingGiftSeconds
	local ok, problem = self._data.Update(player, function(profile)
		profile.PendingGift = { BundleId = item.Ref, RecipientUserId = recipientId, Expires = expires } -- (Shop v2) a ref
	end)
	if not ok then
		self:_warn("%s: pending gift not stored: %s", player.Name, tostring(problem))
		return false, "UpdateFailed"
	end
	return true, nil
end

function Store._requestBuyAsync(self: Store, player: Player, bundleId: any): (boolean, string?)
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded"
	end
	local bundle, why = self:_bundleOf(player, bundleId)
	if bundle == nil then
		return false, why
	end
	if not self._catalog.isOnSale(bundle, self._now()) then
		return false, "NotOnSale"
	end
	if Store.ownsBundle(data, bundle, self._skins) then
		return false, "AlreadyOwned"
	end
	if bundle.ProductId == 0 then
		if self._studioTest() then
			return self:_studioBundleAsync(player, bundle) -- (Shop build) Studio: the real handler, no prompt
		end
		return false, "NoProduct"
	end
	return self:_prompt(player, "Buy", bundle.Id, bundle.ProductId, nil)
end

-- (Shop v2) The bundle / deal / pack a Gift request names, or nil + reason (an unknown id is reported, as a Buy's).
function Store._giftRequestItem(self: Store, player: Player, kind: GiftKind, id: any): (GiftItem?, string?)
	if kind == "Bundle" then
		local bundle, why = self:_bundleOf(player, id)
		if bundle == nil then
			return nil, why
		end
		return { Kind = "Bundle", Id = bundle.Id, Ref = bundle.Id, Entry = bundle }, nil
	end
	local entry, why = self:_shopEntryOf(player, kind :: any, id)
	if entry == nil then
		return nil, why
	end
	return { Kind = kind, Id = entry.Id, Ref = Store.giftRef(kind, entry.Id), Entry = entry }, nil
end

-- (Shop v2) A gift can be bought now: a bundle in its sale window, one of today's deals, any pack.
function Store._giftOnSale(self: Store, item: GiftItem): boolean
	if item.Kind == "Bundle" then
		return self._catalog.isOnSale(item.Entry, self._now())
	elseif item.Kind == "Deal" then
		return table.find(self._shop.dealsAt(self._now()), item.Id) ~= nil
	end
	return true
end

-- (Shop v2, Studio test purchases) A gift whose gift product is still 0: its PendingGift is written, then a fake receipt
-- runs through the real handler (the token, then the delivery, whose StoreResult says Simulated). Yields.
function Store._studioGiftAsync(self: Store, player: Player, item: GiftItem): (boolean, string?)
	local purchaseId = "studio-" .. self._newId()
	self._simulated[purchaseId] = true
	local receipt: Receipt = { PlayerId = player.UserId, ProductId = 0, PurchaseId = purchaseId, CurrencySpent = 0 }
	local decision = if item.Kind == "Bundle"
		then self:ProcessReceiptFor(receipt, item.Entry, "Gift")
		else self:ProcessGiftReceiptFor(receipt, item, nil)
	self._simulated[purchaseId] = nil
	self._unanswered[purchaseId] = nil -- no retry comes for a fake receipt
	if decision ~= GRANTED then
		self:_warn("%s: Studio test gift of %s not granted (%s)", player.Name, item.Ref, decision.Name)
		return false, "Failed"
	end
	return true, "Simulated"
end

-- (Shop v2) `kind` / `id`: the bundle, deal or pack the Gift request names. A kept token of it (a gift paid before and
-- never delivered) is sent first, without a new purchase; else the item must be on sale, its gift product must exist
-- (or Studio tests it: a fake receipt, no prompt), the buyer holds fewer than MaxGiftTokens, then PendingGift and the
-- gift product's prompt.
function Store._requestGiftAsync(self: Store, player: Player, kind: GiftKind, id: any, recipientId: any): (boolean, string?)
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded"
	end
	local item, why = self:_giftRequestItem(player, kind, id)
	if item == nil then
		return false, why
	end
	if type(recipientId) ~= "number" then
		return false, "NoRecipient"
	end
	if recipientId == player.UserId then
		return false, "SelfGift"
	end
	-- (audit 2026-11-12, server_meta#28) a recipient outside this server costs a web call and a DataStore read: one such
	-- lookup per player every GiftLookupGap s (TryAgain, as when a saved profile can't be read)
	if recipientId > 0 and math.floor(recipientId) == recipientId and self._getPlayer(recipientId) == nil then
		local clock = self._clock()
		local last = self._lookups[player]
		if last ~= nil and clock - last < ((self._config :: any).GiftLookupGap or 3) then
			return false, "TryAgain"
		end
		self._lookups[player] = clock
	end
	local kept = Store.keptToken(data, item.Ref)
	if kept ~= nil then
		-- a gift bought before and never delivered: send it now (already paid, so even off sale)
		local found, problem = self:_checkRecipientAsync(recipientId, item)
		if not found then
			return false, problem
		end
		local purchaseId: string = kept.PurchaseId
		local assigned = self._data.Update(player, function(profile)
			local _, token = Store.findToken(profile, purchaseId)
			if token ~= nil then
				token.RecipientUserId = recipientId
			end
		end)
		if not assigned then
			return false, "UpdateFailed"
		end
		self:DeliverTokenAsync(player, purchaseId, false)
		return true, "Handled"
	end
	if not self:_giftOnSale(item) then
		return false, "NotOnSale"
	end
	local productId = self:_giftProductOf(item.Kind, item.Entry)
	local studio = productId == 0 and self._studioTest()
	if productId == 0 and not studio then
		return false, "NoProduct"
	end
	if #data.GiftTokens >= ProfileSchema.MaxGiftTokens then
		return false, "TooManyGifts"
	end
	local prepared, problem = self:_prepareGiftAsync(player, item, recipientId)
	if not prepared then
		return false, problem
	end
	if studio then
		return self:_studioGiftAsync(player, item)
	end
	return self:_prompt(player, "Gift", item.Ref, productId, recipientId)
end

--[[
	RequestStorePurchase (Net validated the shape). Yields: run it in its own thread. Prompts, or answers a
	refusal with StoreResult. Returns (true, "Prompted" | "Handled") or (false, reason).
]]
function Store.HandleRequestAsync(self: Store, player: Player, payload: any): (boolean, string?)
	local kind = if type(payload) == "table" then payload.Kind else nil
	if kind == "Pack" or kind == "Deal" then
		return self:_handleShopRequestAsync(player, kind, payload) -- (Shop build) a gem pack or a daily deal
	end
	if kind == "Offer" then
		return self:_handleOfferRequestAsync(player, payload) -- (Shop v2) CRATES & BOOSTS for gems
	end
	if kind ~= "Buy" and kind ~= "Gift" then
		return false, "Malformed"
	end
	local action: Action = kind
	local bundleId = payload.BundleId
	local recipientId = payload.RecipientUserId
	-- (Shop v2) a Gift names a bundle, a deal or a pack (RequestSchemas: exactly one of them)
	local giftKind: GiftKind = "Bundle"
	local giftId: any = bundleId
	if action == "Gift" and payload.DealId ~= nil then
		giftKind, giftId = "Deal", payload.DealId
	elseif action == "Gift" and payload.PackId ~= nil then
		giftKind, giftId = "Pack", payload.PackId
	end
	local answer: { [string]: any } = {
		BundleId = if giftKind == "Bundle" and type(bundleId) == "string" then bundleId else nil,
		Action = action,
		Ok = false,
		RecipientUserId = if action == "Gift" and type(recipientId) == "number" then recipientId else nil,
	}
	if giftKind ~= "Bundle" then
		answer[Store.giftIdField(giftKind)] = if type(giftId) == "string" then giftId else nil
	end
	if self:_busy(player) then
		answer.Reason = "Busy"
		self:_result(player, answer)
		return false, "Busy"
	end
	self._requesting[player] = true
	local ran, ok, reason = pcall(function(): (boolean, string?)
		if action == "Buy" then
			return self:_requestBuyAsync(player, bundleId)
		end
		return self:_requestGiftAsync(player, giftKind, giftId, recipientId)
	end)
	self._requesting[player] = nil
	if not ran then
		self:_error("%s: store request failed: %s", player.Name, tostring(ok))
		ok, reason = false, "Failed"
	end
	if ok then
		return true, reason
	end
	answer.Reason = reason
	if reason ~= "Malformed" then
		self:_result(player, answer)
	end
	if reason == "AlreadyOwned" or reason == "NotOnSale" then
		self:SendCatalog(player) -- the client's view was stale
	end
	return false, reason
end

-- MarketplaceService.PromptProductPurchaseFinished for this player.
function Store.OnPromptFinished(self: Store, player: Player, productId: number, purchased: boolean)
	local prompt = self._prompts[player]
	if prompt == nil or prompt.ProductId ~= productId then
		return
	end
	if purchased then
		if prompt.Kind == "Gift" then
			-- its receipt reads PendingGift: hold new requests until it arrives (ProcessReceipt clears this)
			prompt.Until = self._clock() + self._config.GiftReceiptWait
		else
			self._prompts[player] = nil
		end
		return
	end
	self._prompts[player] = nil
	if prompt.Kind == "Gift" then
		self._data.Update(player, function(profile)
			local pending = profile.PendingGift
			if pending ~= nil and pending.BundleId == prompt.BundleId then
				profile.PendingGift = nil
			end
		end)
	end
	if prompt.Kind == "Pack" or prompt.Kind == "Deal" then
		-- (Shop build) a pack / deal prompt closed without buying
		self:_result(player, Store.shopAnswer(prompt.Kind, prompt.BundleId, { Ok = false, Reason = "Cancelled" }))
		return
	end
	local answer: { [string]: any } = {
		BundleId = prompt.BundleId,
		Action = prompt.Kind,
		Ok = false,
		Reason = "Cancelled",
		RecipientUserId = prompt.RecipientUserId,
	}
	if prompt.Kind == "Gift" then
		-- (Shop v2) a gift of a deal / pack names its DealId / PackId (its prompt holds the ref)
		local kind, id = Store.parseGiftRef(prompt.BundleId)
		if kind ~= "Bundle" then
			answer.BundleId = nil
			answer.Kind = "Gift"
			answer[Store.giftIdField(kind)] = id
		end
	end
	self:_result(player, answer)
end

------------------------------------------------------------------------------------------------
-- Receipts
------------------------------------------------------------------------------------------------

-- The buyer, once their profile is loaded (waits ReceiptLoadWait), or nil.
function Store._waitForProfile(self: Store, userId: number): Player?
	local deadline = self._clock() + self._config.ReceiptLoadWait
	while true do
		local player = self._getPlayer(userId)
		if player == nil then
			return nil
		end
		if self._data.GetData(player) ~= nil then
			return player
		end
		if self._clock() >= deadline then
			return nil
		end
		self._wait(self._config.LoadPoll)
	end
end

-- A receipt already recorded: granted once its profile change is saved.
function Store._settleReplayAsync(self: Store, player: Player, purchaseId: string, bundle: Bundle, action: Action): Enum.ProductPurchaseDecision
	if not self._data.IsSaved(player) and not self._data.SaveAsync(player) then
		self:_warn("%s: receipt %s is recorded but not saved yet; not processed", player.Name, purchaseId)
		return NOT_YET
	end
	local pending = self._unanswered[purchaseId]
	if pending ~= nil then
		self._unanswered[purchaseId] = nil
		self:_result(player, {
			BundleId = bundle.Id,
			Action = action,
			Ok = true,
			Granted = pending.Keys,
			Serials = pending.Serials,
			Reason = pending.Reason,
		})
		self:SendCatalog(player)
	end
	return GRANTED
end

-- (audit 2026-11-13, decision 1) `robux` = the receipt's CurrencySpent, for the buyer's PurchaseLog row
function Store._grantPurchaseAsync(self: Store, player: Player, bundle: Bundle, purchaseId: string, productId: number, robux: number?): Enum.ProductPurchaseDecision
	local data = self._data.GetData(player)
	if data == nil then
		return NOT_YET
	end
	if Store.hasReceipt(data, purchaseId) then
		self:_clearPrompt(player, productId)
		return self:_settleReplayAsync(player, purchaseId, bundle, "Buy")
	end
	local skins = self._skins
	local now = self._now()
	local asToken = false
	local full = false
	local ok, why, result = self._inventory:GrantCopiesAsync(player, Store.grantsFor(data, bundle, skins), function(profile): boolean
		asToken = false
		full = false
		if Store.hasReceipt(profile, purchaseId) then
			return false
		end
		if Store.ownsBundle(profile, bundle, skins) then
			-- owned meanwhile (a gift raced the prompt): the purchase becomes a gift to send. (audit 2026-11-12,
			-- server_meta#25) a paid receipt fits up to MaxGiftTokensStored and is never granted as nothing beyond it
			if #profile.GiftTokens >= ProfileSchema.MaxGiftTokensStored then
				full = true
				return false
			end
			asToken = true
			table.insert(profile.GiftTokens, { BundleId = bundle.Id, PurchaseId = purchaseId, At = now })
		end
		Store.addReceipt(profile, purchaseId)
		local grant = if asToken then "GiftToken" else bundle.Id -- (audit 2026-11-13, decision 1) the bundle, or the token it became
		Store.logPurchase(profile, { At = now, PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = "Buy", Id = bundle.Id, Grant = grant })
		return true
	end)
	if not ok or result == nil then
		self:_warn("%s: purchase %s of %s not applied (%s); not processed", player.Name, purchaseId, bundle.Id, tostring(why))
		return NOT_YET
	end
	if full then
		self:_error("%s: %d undelivered gift tokens: purchase %s of %s (owned already) not processed", player.Name, ProfileSchema.MaxGiftTokensStored, purchaseId, bundle.Id)
		return NOT_YET
	end
	if not result.Applied then
		self:_clearPrompt(player, productId)
		return self:_settleReplayAsync(player, purchaseId, bundle, "Buy")
	end
	local answer: Answer = { Keys = result.Keys, Serials = result.Serials, Reason = if asToken then "GiftToken" else nil }
	if not self._data.SaveAsync(player) then
		self._unanswered[purchaseId] = answer
		self:_warn("%s: purchase %s of %s granted but not saved yet; not processed (retried)", player.Name, purchaseId, bundle.Id)
		return NOT_YET
	end
	self:_clearPrompt(player, productId)
	self:_info(
		"%s (%d): bought %s (receipt %s): %s",
		player.Name,
		player.UserId,
		bundle.Id,
		purchaseId,
		if #result.Keys > 0 then table.concat(result.Keys, ", ") else "nothing new (kept as a gift token)"
	)
	self:_result(player, {
		BundleId = bundle.Id,
		Action = "Buy",
		Ok = true,
		Granted = answer.Keys,
		Serials = answer.Serials,
		Reason = answer.Reason,
		Simulated = if self._simulated[purchaseId] then true else nil, -- (Shop build) a Studio test purchase
	})
	self:SendCatalog(player)
	return GRANTED
end

-- (audit 2026-11-13, decision 1) `robux` = the receipt's CurrencySpent, for the buyer's PurchaseLog row
function Store._grantGiftTokenAsync(self: Store, player: Player, bundle: Bundle, purchaseId: string, productId: number, robux: number?): Enum.ProductPurchaseDecision
	local data = self._data.GetData(player)
	if data == nil then
		return NOT_YET
	end
	if Store.hasReceipt(data, purchaseId) then
		self:_clearPrompt(player, productId)
		local decision = self:_settleReplayAsync(player, purchaseId, bundle, "Gift")
		if decision == GRANTED then
			self:_spawnDelivery(player, purchaseId, false) -- a token whose first save failed goes out now
		end
		return decision
	end
	local now = self._now()
	local full = false
	local ok, why = self._data.Update(player, function(profile)
		full = false
		if Store.hasReceipt(profile, purchaseId) then
			return
		end
		if #profile.GiftTokens >= ProfileSchema.MaxGiftTokensStored then -- (audit 2026-11-12, server_meta#26) a paid receipt fits
			full = true
			return
		end
		Store.addReceipt(profile, purchaseId)
		Store.logPurchase(profile, { At = now, PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = "Gift", Id = bundle.Id, Grant = "GiftToken" }) -- (audit 2026-11-13, decision 1)
		local recipient: number? = nil
		local pending = profile.PendingGift
		if pending ~= nil and pending.BundleId == bundle.Id then
			if pending.Expires >= now then
				recipient = pending.RecipientUserId
			end
			profile.PendingGift = nil
		end
		table.insert(profile.GiftTokens, { BundleId = bundle.Id, PurchaseId = purchaseId, At = now, RecipientUserId = recipient })
	end)
	if not ok then
		self:_warn("%s: gift token %s not applied (%s); not processed", player.Name, purchaseId, tostring(why))
		return NOT_YET
	end
	if full then
		self:_error("%s: %d undelivered gift tokens: gift receipt %s not processed", player.Name, ProfileSchema.MaxGiftTokensStored, purchaseId)
		return NOT_YET
	end
	if not self._data.SaveAsync(player) then
		self:_warn("%s: gift token %s of %s not saved yet; not processed (retried)", player.Name, purchaseId, bundle.Id)
		return NOT_YET
	end
	self:_clearPrompt(player, productId)
	self:_info("%s (%d): bought a gift of %s (receipt %s)", player.Name, player.UserId, bundle.Id, purchaseId)
	self:_spawnDelivery(player, purchaseId, false)
	return GRANTED
end

--[[
	A receipt whose bundle and kind are known (ProcessReceipt resolves them from the product id; StoreSimulate passes
	them). Never raises. Returns the ProductPurchaseDecision.
]]
function Store.ProcessReceiptFor(self: Store, receipt: Receipt, bundle: Bundle, kind: Action): Enum.ProductPurchaseDecision
	local ran, decision = pcall(function(): Enum.ProductPurchaseDecision
		local purchaseId = receipt.PurchaseId
		if #purchaseId > ProfileSchema.ReceiptIdLength - #self._config.GiftReceiptPrefix then
			self:_error("receipt id %q is too long to remember; not processed", purchaseId)
			return NOT_YET
		end
		local player = self:_waitForProfile(receipt.PlayerId)
		if player == nil then
			return NOT_YET -- not here or not loaded: Roblox retries (on their next join at the latest)
		end
		if not self._data.CanPersist(player) then
			self:_warn("%s: profile is read-only or temporary; receipt %s not processed", player.Name, purchaseId)
			return NOT_YET
		end
		if #Store.unknownSkins(bundle, self._skins) > 0 then
			self:_error("bundle %s lists unknown skins; receipt %s not processed", bundle.Id, purchaseId)
			return NOT_YET
		end
		-- (audit 2026-11-13, decision 1) + the Robux spent (receipt.CurrencySpent), for the buyer's PurchaseLog
		if kind == "Gift" then
			return self:_grantGiftTokenAsync(player, bundle, purchaseId, receipt.ProductId, receipt.CurrencySpent)
		end
		return self:_grantPurchaseAsync(player, bundle, purchaseId, receipt.ProductId, receipt.CurrencySpent)
	end)
	if not ran then
		self:_error("receipt %s failed: %s", tostring(receipt.PurchaseId), tostring(decision))
		return NOT_YET
	end
	return decision
end

-- MarketplaceService.ProcessReceipt. Never raises.
function Store.ProcessReceipt(self: Store, receipt: any): Enum.ProductPurchaseDecision
	if
		type(receipt) ~= "table"
		or type(receipt.PlayerId) ~= "number"
		or type(receipt.ProductId) ~= "number"
		or type(receipt.PurchaseId) ~= "string"
		or receipt.PurchaseId == ""
	then
		self:_error("malformed receipt: not processed")
		return NOT_YET
	end
	local bundle, kind = self._catalog.ofProduct(receipt.ProductId)
	if bundle == nil or kind == nil then
		-- (Shop build) a gem pack or a daily deal
		local entry, shopKind = self._shop.ofProduct(receipt.ProductId)
		if entry ~= nil and shopKind ~= nil then
			return self:ProcessShopReceiptFor(receipt, shopKind, entry)
		end
		-- (Shop v2) a pack's or a deal rarity tier's gift product
		local ofGift = self._shop.ofGiftProduct
		if ofGift ~= nil then
			local giftKind, info = ofGift(receipt.ProductId)
			if giftKind == "Pack" and info ~= nil then
				return self:ProcessGiftReceiptFor(receipt, { Kind = "Pack", Id = info.Id, Ref = Store.giftRef("Pack", info.Id), Entry = info }, nil)
			elseif giftKind == "Deal" and type(info) == "string" then
				return self:ProcessGiftReceiptFor(receipt, nil, info)
			end
		end
		self:_error("receipt %s is for product %d, which no bundle, pack or deal sells; not processed", receipt.PurchaseId, receipt.ProductId)
		return NOT_YET
	end
	return self:ProcessReceiptFor(receipt, bundle, kind)
end

------------------------------------------------------------------------------------------------
-- (Shop build, shop-systems, 2026-11-04) Gem packs and daily deals (Shared/Config/ShopCatalog)
------------------------------------------------------------------------------------------------

-- A pack / deal StoreResult: Kind, Action "Buy", PackId or DealId, then `fields`.
function Store.shopAnswer(kind: ShopKind, id: string?, fields: { [string]: any }?): { [string]: any }
	local data: { [string]: any } = { Kind = kind, Action = "Buy" }
	if kind == "Pack" then
		data.PackId = id
	else
		data.DealId = id
	end
	for key, value in fields or {} do
		data[key] = value
	end
	return data
end

-- The deal's skin is not a catalog skin of the arsenal gun it names (misconfigured).
function Store.badDeal(deal: any, skins: { [string]: any }): boolean
	local skin = skins[deal.SkinId]
	local base = ItemCatalog.Items[deal.ItemId]
	return skin == nil or skin.ItemId ~= deal.ItemId or base == nil or base.Arsenal == nil
end

-- The profile holds the deal's skin.
function Store.ownsDeal(profile: any, deal: any, skins: { [string]: any }): boolean
	return Arsenal.ownsSkin(profile, deal.SkinId, skins)
end

-- A deal's copies: its gun's base weapon (as bundles, S11) and its skin. GrantCopiesAsync skips the ones already owned
-- inside its update, so both are always asked for.
function Store.dealGrants(deal: any): { Grant }
	return { { ItemId = deal.ItemId }, { ItemId = deal.ItemId, SkinId = deal.SkinId } }
end

-- The pack or deal a request names, or nil + reason (an unknown id is reported, like an unknown bundle).
function Store._shopEntryOf(self: Store, player: Player, kind: ShopKind, id: any): (any, string?)
	local entry = if type(id) ~= "string" then nil elseif kind == "Pack" then self._shop.pack(id) else self._shop.deal(id)
	if entry == nil then
		local report = self._report
		if report ~= nil then
			report(player, self._config.ViolationCategory, "Low", (if kind == "Pack" then "UnknownPack " else "UnknownDeal ") .. tostring(id))
		end
		return nil, if kind == "Pack" then "UnknownPack" else "UnknownDeal"
	end
	if kind == "Deal" and Store.badDeal(entry, self._skins) then
		self:_error("deal %s names a skin the catalog does not have", tostring(entry.Id))
		return nil, "Unavailable"
	end
	return entry, nil
end

-- A pack / deal prompt, with a bundle prompt's bookkeeping (requests are Busy until it closes or PromptTimeout).
function Store._promptShop(self: Store, player: Player, kind: ShopKind, entry: any): (boolean, string?)
	self._prompts[player] = {
		Kind = kind,
		BundleId = entry.Id,
		ProductId = entry.ProductId,
		Until = self._clock() + self._config.PromptTimeout,
	}
	local ok, err = self._market.Prompt(player, entry.ProductId)
	if not ok then
		self._prompts[player] = nil
		self:_warn("%s: prompting product %d (%s %s) failed: %s", player.Name, entry.ProductId, kind, entry.Id, tostring(err))
		return false, "PromptFailed"
	end
	self:_info("%s (%d): prompted %s %s (product %d)", player.Name, player.UserId, kind, entry.Id, entry.ProductId)
	return true, "Prompted"
end

-- (Studio test purchases) A bundle whose product id is 0: a fake receipt through the real handler, its StoreResult
-- marked Simulated. Yields. Returns (true, "Simulated") or (false, "Failed").
function Store._studioBundleAsync(self: Store, player: Player, bundle: Bundle): (boolean, string?)
	local purchaseId = "studio-" .. self._newId()
	self._simulated[purchaseId] = true
	local decision = self:ProcessReceiptFor({ PlayerId = player.UserId, ProductId = 0, PurchaseId = purchaseId, CurrencySpent = 0 }, bundle, "Buy")
	self._simulated[purchaseId] = nil
	self._unanswered[purchaseId] = nil -- no retry comes for a fake receipt
	if decision ~= GRANTED then
		self:_warn("%s: Studio test purchase of %s not granted (%s)", player.Name, bundle.Id, decision.Name)
		return false, "Failed"
	end
	return true, "Simulated"
end

--[[
	A pack / deal request once its shape is valid: the entry, a deal is one of today's and not owned, then its prompt (or,
	for a product id 0 with Studio test purchases on, a fake receipt through the real handler). Yields. Returns
	(true, "Prompted" | "Simulated") or (false, reason, simulated?).
]]
function Store._requestShopAsync(self: Store, player: Player, kind: ShopKind, id: any): (boolean, string?, boolean?)
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded", nil
	end
	local entry, why = self:_shopEntryOf(player, kind, id)
	if entry == nil then
		return false, why, nil
	end
	if kind == "Deal" then
		if table.find(self._shop.dealsAt(self._now()), entry.Id) == nil then
			return false, "NotOnSale", nil
		end
		if Store.ownsDeal(data, entry, self._skins) then
			return false, "AlreadyOwned", nil
		end
	end
	if kind == "Pack" and Store.packOverCap(data, entry) then
		return false, "BalanceFull", nil -- (audit 2026-11-12, server_meta#29) the grant would be clamped: refused before the prompt
	end
	if entry.ProductId == 0 then
		if not self._studioTest() then
			return false, "NoProduct", nil
		end
		local purchaseId = "studio-" .. self._newId()
		self._simulated[purchaseId] = true
		local decision = self:ProcessShopReceiptFor({ PlayerId = player.UserId, ProductId = 0, PurchaseId = purchaseId, CurrencySpent = 0 }, kind, entry)
		self._simulated[purchaseId] = nil
		self._unanswered[purchaseId] = nil -- no retry comes for a fake receipt
		if decision ~= GRANTED then
			self:_warn("%s: Studio test purchase of %s %s not granted (%s)", player.Name, kind, entry.Id, decision.Name)
			return false, "Failed", true
		end
		return true, "Simulated", true
	end
	local prompted, reason = self:_promptShop(player, kind, entry)
	return prompted, reason, nil
end

-- RequestStorePurchase { Kind = "Pack", PackId } / { Kind = "Deal", DealId }: a bundle request's busy rules and answers.
-- Yields. Returns (true, "Prompted" | "Simulated") or (false, reason).
function Store._handleShopRequestAsync(self: Store, player: Player, kind: ShopKind, payload: any): (boolean, string?)
	local id = if kind == "Pack" then payload.PackId else payload.DealId
	local answer = Store.shopAnswer(kind, if type(id) == "string" then id else nil, { Ok = false })
	if self:_busy(player) then
		answer.Reason = "Busy"
		self:_result(player, answer)
		return false, "Busy"
	end
	self._requesting[player] = true
	local ran, ok, reason, simulated = pcall(function(): (boolean, string?, boolean?)
		return self:_requestShopAsync(player, kind, id)
	end)
	self._requesting[player] = nil
	if not ran then
		self:_error("%s: store request failed: %s", player.Name, tostring(ok))
		ok, reason, simulated = false, "Failed", nil
	end
	if ok then
		return true, reason
	end
	answer.Reason = reason
	answer.Simulated = if simulated then true else nil
	self:_result(player, answer)
	if reason == "AlreadyOwned" or reason == "NotOnSale" then
		self:SendCatalog(player) -- the client's view was stale
	end
	return false, reason
end

------------------------------------------------------------------------------------------------
-- (Shop v2, shop2-server, 2026-11-11) CRATES & BOOSTS bought with gems (D31, D36): no prompt, no receipt
------------------------------------------------------------------------------------------------

-- An Offer StoreResult: Kind "Offer", Action "Buy", OfferId, then `fields`.
function Store.offerAnswer(id: string?, fields: { [string]: any }?): { [string]: any }
	local data: { [string]: any } = { Kind = "Offer", Action = "Buy", OfferId = id }
	for key, value in fields or {} do
		data[key] = value
	end
	return data
end

--[[
	One gem purchase: the offer exists (an unknown id is reported), is on sale, a crate is refused "Restricted" where paid
	random items are (D36), then ONE profile update checks the gems ("NotEnough", Need), the cap ("Full": owned + Count
	over CrateConfig / ConsumableConfig MaxOwned), spends them (DataService/Gems) and adds the crates / consumables. The
	spend saves at the next autosave tick (RequestSave). Does not yield. Returns (true, nil, fields) or (false, reason,
	fields?).
]]
function Store._buyOffer(self: Store, player: Player, offerId: any): (boolean, string?, { [string]: any }?)
	if self._data.GetData(player) == nil then
		return false, "NotLoaded", nil
	end
	local getOffer = self._shop.offer
	local offer = if type(offerId) == "string" and getOffer ~= nil then getOffer(offerId) else nil
	if offer == nil then
		local report = self._report
		if report ~= nil then
			report(player, self._config.ViolationCategory, "Low", "UnknownOffer " .. tostring(offerId))
		end
		return false, "UnknownOffer", nil
	end
	if offer.OnSale == false then
		return false, "NotOnSale", nil
	end
	if offer.Random == true and self:_restricted(player) then
		return false, "Restricted", nil
	end
	local price: number = offer.Gems
	local count: number = offer.Count
	local itemId: string = offer.ItemId
	local isCrate = offer.Kind == "Crate"
	local field = if isCrate then "Crates" else "Consumables"
	local cap = if isCrate then CrateConfig.MaxOwned else ConsumableConfig.MaxOwned
	local outcome = "Failed"
	local need = 0
	local balance = 0
	local ok, why = self._data.Update(player, function(profile)
		outcome = "Failed"
		local allowed, problem = Gems.check(profile, -price)
		if not allowed then
			outcome = problem or "NotEnough"
			need = math.max(0, price - Gems.get(profile))
			return
		end
		local bucket = profile[field]
		if type(bucket) ~= "table" then
			bucket = {}
			profile[field] = bucket
		end
		local have = if type(bucket[itemId]) == "number" then bucket[itemId] else 0
		if have + count > cap then
			outcome = "Full"
			return
		end
		if not Gems.add(profile, -price) then
			outcome = "NotEnough"
			return
		end
		bucket[itemId] = have + count
		balance = Gems.get(profile)
		outcome = "Applied"
	end)
	if not ok then
		self:_warn("%s: offer %s not applied: %s", player.Name, tostring(offer.Id), tostring(why))
		return false, "UpdateFailed", nil
	end
	if outcome ~= "Applied" then
		return false, outcome, if outcome == "NotEnough" then { Need = need } else nil
	end
	local save = self._data.RequestSave
	if save ~= nil then
		save(player)
	end
	self:_info("%s (%d): bought %s x%d for %d gems (%d left)", player.Name, player.UserId, itemId, count, price, balance)
	return true, nil, { Gems = -price, Balance = balance, Granted = { Kind = offer.Kind, Id = itemId, Count = count } }
end

-- RequestStorePurchase { Kind = "Offer", OfferId }: a bundle request's busy rule, then _buyOffer; always answered with
-- StoreResult. Returns (true, "Bought") or (false, reason).
function Store._handleOfferRequestAsync(self: Store, player: Player, payload: any): (boolean, string?)
	local offerId = payload.OfferId
	local answer = Store.offerAnswer(if type(offerId) == "string" then offerId else nil, { Ok = false })
	if self:_busy(player) then
		answer.Reason = "Busy"
		self:_result(player, answer)
		return false, "Busy"
	end
	self._requesting[player] = true
	local ran, ok, reason, fields = pcall(function(): (boolean, string?, { [string]: any }?)
		return self:_buyOffer(player, offerId)
	end)
	self._requesting[player] = nil
	if not ran then
		self:_error("%s: offer request failed: %s", player.Name, tostring(ok))
		ok, reason, fields = false, "Failed", nil
	end
	for key, value in fields or {} do
		answer[key] = value
	end
	answer.Ok = ok == true
	answer.Reason = if ok then nil else reason
	self:_result(player, answer)
	if ok then
		return true, "Bought"
	end
	return false, reason
end

-- A recorded pack / deal receipt: granted once its profile change is saved (the unanswered StoreResult goes out then).
function Store._settleShopReplayAsync(self: Store, player: Player, purchaseId: string): Enum.ProductPurchaseDecision
	if not self._data.IsSaved(player) and not self._data.SaveAsync(player) then
		self:_warn("%s: receipt %s is recorded but not saved yet; not processed", player.Name, purchaseId)
		return NOT_YET
	end
	local pending = self._unanswered[purchaseId]
	if pending ~= nil and pending.Data ~= nil then
		self._unanswered[purchaseId] = nil
		self:_result(player, pending.Data)
		self:SendCatalog(player)
	end
	return GRANTED
end

--[[
	Grants a pack's gems or a deal's skin once per PurchaseId: ONE profile update records the receipt and grants (a deal
	the buyer came to own meanwhile pays its RefundGems instead), saved before PurchaseGranted; a replay grants nothing.
	Yields. Returns the ProductPurchaseDecision.
]]
-- (audit 2026-11-13, decision 1) `robux` = the receipt's CurrencySpent, for the buyer's PurchaseLog row
function Store._grantShopAsync(self: Store, player: Player, kind: ShopKind, entry: any, purchaseId: string, productId: number, robux: number?): Enum.ProductPurchaseDecision
	local data = self._data.GetData(player)
	if data == nil then
		return NOT_YET
	end
	if Store.hasReceipt(data, purchaseId) then
		self:_clearPrompt(player, productId)
		return self:_settleShopReplayAsync(player, purchaseId)
	end
	local skins = self._skins
	local outcome = "Failed"
	local gems = 0 -- gems granted
	local balance = 0
	local isCoins = kind == "Pack" and entry.Currency == "Coins" -- (Shop v2, D45) a coin pack
	local coins = 0 -- (Shop v2) coins granted
	local coinBalance = 0
	-- (Shop v2) a coin pack: the receipt and the coins (profile Currency, capped at CurrencyMax) in the same update
	local function recordCoins(profile: any, amount: number): boolean
		if Store.hasReceipt(profile, purchaseId) then
			outcome = "Replay"
			return false
		end
		local before = if type(profile.Currency) == "number" and profile.Currency == profile.Currency then profile.Currency else 0
		profile.Currency = math.clamp(math.floor(before + amount), 0, ProgressionConfig.CurrencyMax)
		Store.addReceipt(profile, purchaseId)
		Store.logPurchase(profile, { At = self._now(), PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = kind, Id = entry.Id, Grant = "Coins:" .. tostring(amount) }) -- (audit 2026-11-13, decision 1)
		coins = amount
		coinBalance = profile.Currency
		outcome = "Applied"
		return true
	end
	local function record(profile: any, amount: number): boolean
		if Store.hasReceipt(profile, purchaseId) then
			outcome = "Replay"
			return false
		end
		if amount > 0 and not Gems.add(profile, amount) then
			outcome = "BadGems"
			return false
		end
		Store.addReceipt(profile, purchaseId)
		-- (audit 2026-11-13, decision 1) a gem pack's gems; a deal's skin, or its RefundGems when it was owned meanwhile (amount > 0)
		local grant = if kind == "Pack" then "Gems:" .. tostring(amount) elseif amount > 0 then "Refund:" .. tostring(amount) else entry.SkinId or entry.Id
		Store.logPurchase(profile, { At = self._now(), PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = kind, Id = entry.Id, Grant = grant })
		gems = amount
		balance = Gems.get(profile)
		outcome = "Applied"
		return true
	end
	local fields: { [string]: any } = { Ok = true }
	if kind == "Pack" then
		local ok, why = self._data.Update(player, function(profile)
			outcome = "Failed"
			if isCoins then
				recordCoins(profile, entry.Coins)
			else
				record(profile, entry.Gems)
			end
		end)
		if not ok then
			self:_warn("%s: pack %s receipt %s not applied (%s); not processed", player.Name, tostring(entry.Id), purchaseId, tostring(why))
			return NOT_YET
		end
	else
		local refunded = false
		local ok, why, result = self._inventory:GrantCopiesAsync(player, Store.dealGrants(entry), function(profile): boolean
			outcome = "Failed"
			-- owned already (a crate or another server between the prompt and the receipt): its RefundGems instead of a
			-- second copy (GrantCopiesAsync skips the owned skin; a missing base weapon still comes, as with bundles)
			refunded = Store.ownsDeal(profile, entry, skins)
			return record(profile, if refunded then entry.RefundGems else 0)
		end)
		if not ok or result == nil then
			self:_warn("%s: deal %s receipt %s not applied (%s); not processed", player.Name, tostring(entry.Id), purchaseId, tostring(why))
			return NOT_YET
		end
		fields.Granted = result.Keys
		fields.Serials = result.Serials
		if refunded then
			fields.Reason = "Refunded"
		end
	end
	if outcome == "Replay" then
		self:_clearPrompt(player, productId)
		return self:_settleShopReplayAsync(player, purchaseId)
	elseif outcome ~= "Applied" then
		self:_error("%s: %s %s receipt %s not applied (%s); not processed", player.Name, kind, tostring(entry.Id), purchaseId, outcome)
		return NOT_YET
	end
	if isCoins then
		fields.Coins = coins -- (Shop v2) a coin pack answers in coins
		fields.CoinBalance = coinBalance
	else
		if gems > 0 then
			fields.Gems = gems
		end
		fields.Balance = balance
	end
	fields.Simulated = if self._simulated[purchaseId] then true else nil
	local answer = Store.shopAnswer(kind, entry.Id, fields)
	if not self._data.SaveAsync(player) then
		self._unanswered[purchaseId] = { Keys = {}, Serials = {}, Data = answer }
		self:_warn("%s: %s %s receipt %s granted but not saved yet; not processed (retried)", player.Name, kind, tostring(entry.Id), purchaseId)
		return NOT_YET
	end
	self:_clearPrompt(player, productId)
	self:_info(
		"%s (%d): bought %s %s (receipt %s): %s",
		player.Name,
		player.UserId,
		kind,
		tostring(entry.Id),
		purchaseId,
		if isCoins then string.format("%d coins", coins)
			elseif kind == "Pack" then string.format("%d gems", gems)
			elseif answer.Reason == "Refunded" then string.format("owned already, %d gems instead", gems)
			else table.concat(answer.Granted or {}, ", ")
	)
	self:_result(player, answer)
	self:SendCatalog(player)
	return GRANTED
end

--[[
	A pack or deal receipt (ProcessReceipt resolves it from the product id; Studio test purchases and StoreSimulate pass
	it): a bundle receipt's rules (NotProcessedYet until the buyer is here, loaded and can persist). Never raises.
	Returns the ProductPurchaseDecision.
]]
function Store.ProcessShopReceiptFor(self: Store, receipt: Receipt, kind: ShopKind, entry: any): Enum.ProductPurchaseDecision
	local ran, decision = pcall(function(): Enum.ProductPurchaseDecision
		local purchaseId = receipt.PurchaseId
		if #purchaseId > ProfileSchema.ReceiptIdLength - #self._config.GiftReceiptPrefix then
			self:_error("receipt id %q is too long to remember; not processed", purchaseId)
			return NOT_YET
		end
		local player = self:_waitForProfile(receipt.PlayerId)
		if player == nil then
			return NOT_YET -- not here or not loaded: Roblox retries (on their next join at the latest)
		end
		if not self._data.CanPersist(player) then
			self:_warn("%s: profile is read-only or temporary; receipt %s not processed", player.Name, purchaseId)
			return NOT_YET
		end
		if kind == "Deal" and Store.badDeal(entry, self._skins) then
			self:_error("deal %s names a skin the catalog does not have; receipt %s not processed", tostring(entry.Id), purchaseId)
			return NOT_YET
		end
		return self:_grantShopAsync(player, kind, entry, purchaseId, receipt.ProductId, receipt.CurrencySpent) -- (audit 2026-11-13, decision 1) + Robux spent
	end)
	if not ran then
		self:_error("receipt %s failed: %s", tostring(receipt.PurchaseId), tostring(decision))
		return NOT_YET
	end
	return decision
end

-- Studio (StoreSimulate { Kind = "Pack", PackId? } / { Kind = "Deal", DealId? }): a pack (default the first) or deal
-- (default today's first) receipt through the real handler (PurchaseId: pass the same id again to replay it).
function Store._simulateShopAsync(self: Store, player: Player, kind: ShopKind, options: { [string]: any }): { [string]: any }
	local id: string? = nil
	if kind == "Pack" then
		id = if type(options.PackId) == "string" then options.PackId else self._shop.PackOrder[1]
	else
		id = if type(options.DealId) == "string" then options.DealId else self._shop.dealsAt(self._now())[1]
	end
	local entry = if kind == "Pack" then self._shop.pack(id) else self._shop.deal(id)
	if entry == nil then
		return Store.shopAnswer(kind, id, { Ok = false, Reason = if kind == "Pack" then "UnknownPack" else "UnknownDeal" })
	end
	local purchaseId = if type(options.PurchaseId) == "string" and options.PurchaseId ~= "" then options.PurchaseId else "studio-" .. self._newId()
	local decision = self:ProcessShopReceiptFor({ PlayerId = player.UserId, ProductId = entry.ProductId, PurchaseId = purchaseId, CurrencySpent = 0 }, kind, entry)
	local data = self._data.GetData(player)
	return Store.shopAnswer(kind, entry.Id, {
		Ok = decision == GRANTED,
		Decision = decision.Name,
		PurchaseId = purchaseId,
		Gems = if data ~= nil then Gems.get(data) else 0,
		Coins = if data ~= nil then data.Currency else 0, -- (Shop v2) coin packs
		Owned = if kind == "Deal" then (data ~= nil and Store.ownsDeal(data, entry, self._skins)) else nil,
		Receipts = if data ~= nil then #data.Receipts else 0,
	})
end

-- Studio (StoreReset { Kind = "Pack" } / { Kind = "Deal", DealId? }): a pack reset puts the gems back to 0; a deal reset
-- removes the copies of that deal's skin (default today's three; never base weapons). Both forget Receipts. Yields.
function Store._resetShopAsync(self: Store, player: Player, kind: ShopKind, options: { [string]: any }): { [string]: any }
	local skinIds: { [string]: boolean } = {}
	if kind == "Deal" then
		local ids = if type(options.DealId) == "string" then { options.DealId } else self._shop.dealsAt(self._now())
		for _, id in ids do
			local deal = self._shop.deal(id)
			if deal ~= nil then
				skinIds[deal.SkinId] = true
			end
		end
	end
	local removed = 0
	local ok, why = self._data.Update(player, function(profile)
		removed = 0
		if kind == "Pack" then
			profile.Gems = 0
		else
			local items = profile.Inventory.Items
			local doomed: { string } = {}
			for instanceId, copy in items do
				if copy.SkinId ~= nil and skinIds[copy.SkinId] then
					table.insert(doomed, instanceId)
				end
			end
			for _, instanceId in doomed do
				items[instanceId] = nil
				removed += 1
			end
			local favorites: { string } = {}
			for _, instanceId in profile.Favorites do
				if items[instanceId] ~= nil then
					table.insert(favorites, instanceId)
				end
			end
			profile.Favorites = favorites
		end
		profile.Receipts = {}
	end)
	local saved = ok and self._data.SaveAsync(player)
	self._prompts[player] = nil
	self:SendCatalog(player)
	local data = self._data.GetData(player)
	return { Ok = ok, Reason = if ok then nil else why, Kind = kind, Removed = removed, Gems = if data ~= nil then Gems.get(data) else 0, Saved = saved }
end

------------------------------------------------------------------------------------------------
-- (Shop v2, shop2-server, 2026-11-11) Gift items: bundles, deals and packs (D34)
------------------------------------------------------------------------------------------------

export type GiftKind = "Bundle" | "Deal" | "Pack"
-- A giftable item. Ref is what a gift token, a PendingGift and an inbox entry store in their BundleId field (ProfileSchema
-- keeps tokens and PendingGift closed tables): the bundle id itself, "Deal:<DealId>" or "Pack:<PackId>". An 11-05 server
-- finds no bundle under a Deal: / Pack: ref, so it keeps such a gift (token or inbox entry) instead of losing it.
export type GiftItem = { Kind: GiftKind, Id: string, Ref: string, Entry: any }

-- The ref a gift of `kind` / `id` is stored under.
function Store.giftRef(kind: string, id: string): string
	if kind == "Deal" or kind == "Pack" then
		return kind .. ":" .. id
	end
	return id
end

-- The StoreResult field that names a gift of `kind`: "BundleId", "DealId" or "PackId".
function Store.giftIdField(kind: string): string
	return if kind == "Deal" then "DealId" elseif kind == "Pack" then "PackId" else "BundleId"
end

-- The kind and id a stored ref names ("Deal:X" -> "Deal", "X"; a plain id is a bundle's).
function Store.parseGiftRef(ref: string): (GiftKind, string)
	local kind, id = string.match(ref, "^(%a+):(.+)$")
	if (kind == "Deal" or kind == "Pack") and id ~= nil then
		return kind :: GiftKind, id
	end
	return "Bundle", ref
end

-- The bundle / deal / pack a gift names, when this server can grant it (unknown or misconfigured: nil). Pure.
function Store._giftItemOf(self: Store, kind: any, id: any): GiftItem?
	if type(id) ~= "string" then
		return nil
	end
	if kind == "Bundle" then
		local bundle = self._catalog.get(id)
		if bundle == nil or #Store.unknownSkins(bundle, self._skins) > 0 then
			return nil
		end
		return { Kind = "Bundle", Id = bundle.Id, Ref = bundle.Id, Entry = bundle }
	elseif kind == "Deal" then
		local deal = self._shop.deal(id)
		if deal == nil or Store.badDeal(deal, self._skins) then
			return nil
		end
		return { Kind = "Deal", Id = deal.Id, Ref = Store.giftRef("Deal", deal.Id), Entry = deal }
	elseif kind == "Pack" then
		local pack = self._shop.pack(id)
		if pack == nil then
			return nil
		end
		return { Kind = "Pack", Id = pack.Id, Ref = Store.giftRef("Pack", pack.Id), Entry = pack }
	end
	return nil
end

-- The gift item a stored ref names (a token's, PendingGift's or inbox entry's BundleId).
function Store._giftItemOfRef(self: Store, ref: any): GiftItem?
	if type(ref) ~= "string" then
		return nil
	end
	local kind, id = Store.parseGiftRef(ref)
	return self:_giftItemOf(kind, id)
end

-- The profile owns the gift already: every skin of a bundle, a deal's skin; a pack never.
function Store.ownsGift(profile: any, item: GiftItem, skins: { [string]: any }): boolean
	if item.Kind == "Bundle" then
		return Store.ownsBundle(profile, item.Entry, skins)
	elseif item.Kind == "Deal" then
		return Store.ownsDeal(profile, item.Entry, skins)
	end
	return false
end

--[[
	RequestGiftCheck { Kind = "Bundle" | "Deal" | "Pack", Id } (Net validated the shape): the loaded players in this server
	who own the item (the gift picker reads their rows OWNED and can't pick them, D41), answered with Notify GiftCheck
	{ Kind, Id, Owned = { [tostring(userId)] = true } }. Packs are never owned; an unknown item is reported (Low) and
	answered with nobody. Read-only, does not yield. Returns Owned.
]]
function Store.GiftCheck(self: Store, player: Player, payload: any): { [string]: boolean }
	local kind = if type(payload) == "table" and type(payload.Kind) == "string" then payload.Kind else nil
	local id = if type(payload) == "table" and type(payload.Id) == "string" then payload.Id else nil
	local owned: { [string]: boolean } = {}
	local item = self:_giftItemOf(kind, id)
	if item == nil then
		local report = self._report
		if report ~= nil then
			report(player, self._config.ViolationCategory, "Low", "UnknownGift " .. tostring(kind) .. " " .. tostring(id))
		end
	elseif item.Kind ~= "Pack" then
		for _, other in self._players() do
			local data = self._data.GetData(other)
			if data ~= nil and Store.ownsGift(data, item, self._skins) then
				owned[tostring(other.UserId)] = true
			end
		end
	end
	self:_send(player, Store.NotifyKinds.GiftCheck, { Kind = kind, Id = id, Owned = owned })
	return owned
end

-- (Shop v2) Adds a pack's gems (DataService/Gems, capped at Gems.Max) or coins (Currency, capped at CurrencyMax) to
-- `profile`. Call it inside an Update. Returns the amount the pack names.
function Store.addPackCurrency(profile: any, pack: any): number
	if pack.Currency == "Coins" then
		local before = if type(profile.Currency) == "number" and profile.Currency == profile.Currency then profile.Currency else 0
		profile.Currency = math.clamp(math.floor(before + pack.Coins), 0, ProgressionConfig.CurrencyMax)
		return pack.Coins
	end
	Gems.add(profile, pack.Gems)
	return pack.Gems
end

-- (audit 2026-11-12, server_meta#29) Whether a pack's coins / gems would take `profile` past its balance cap (CurrencyMax /
-- Gems.Max), so the grant would be clamped: such a pack is refused before its prompt.
function Store.packOverCap(profile: any, pack: any): boolean
	if pack.Currency == "Coins" then
		local before = if type(profile.Currency) == "number" and profile.Currency == profile.Currency then profile.Currency else 0
		return before + pack.Coins > ProgressionConfig.CurrencyMax
	end
	return Gems.get(profile) + pack.Gems > Gems.Max
end

-- (Shop v2) The gems a deal of `tier` refunds (its RefundGems: the tier's price at the base gem pack's rate), 0 unknown.
function Store._tierRefund(self: Store, tier: string?): number
	local prices = (self._shop :: any).DealPrices
	local base = self._shop.pack(self._shop.PackOrder[1])
	local price = if type(prices) == "table" and tier ~= nil then prices[tier] else nil
	if type(price) == "number" and base ~= nil and type(base.Gems) == "number" and type(base.ListPrice) == "number" and base.ListPrice > 0 then
		return math.floor(price * base.Gems / base.ListPrice)
	end
	return 0
end

--[[
	(Shop v2) A deal / pack gift receipt (Studio test gifts pass the item; a deal rarity tier's gift product passes the
	tier: the buyer's PendingGift names the deal): the bundle gift's rules. ONE update records the PurchaseId and gives
	the buyer a GiftToken { BundleId = the item's ref, PurchaseId, At, RecipientUserId = PendingGift's while unexpired },
	saved before PurchaseGranted, then the token is delivered (DeliverTokenAsync answers the buyer). A tier receipt with no
	pending deal of that tier pays the tier's RefundGems instead (StoreResult Kind "Gift", Ok = false, Reason "Refunded",
	Gems, Balance): no Robux is lost. A replayed PurchaseId grants nothing. Never raises.
]]
function Store.ProcessGiftReceiptFor(self: Store, receipt: Receipt, item: GiftItem?, tier: string?): Enum.ProductPurchaseDecision
	local ran, decision = pcall(function(): Enum.ProductPurchaseDecision
		local purchaseId = receipt.PurchaseId
		if #purchaseId > ProfileSchema.ReceiptIdLength - #self._config.GiftReceiptPrefix then
			self:_error("receipt id %q is too long to remember; not processed", purchaseId)
			return NOT_YET
		end
		local player = self:_waitForProfile(receipt.PlayerId)
		if player == nil then
			return NOT_YET
		end
		if not self._data.CanPersist(player) then
			self:_warn("%s: profile is read-only or temporary; receipt %s not processed", player.Name, purchaseId)
			return NOT_YET
		end
		return self:_grantItemGiftTokenAsync(player, purchaseId, receipt.ProductId, item, tier, receipt.CurrencySpent) -- (audit 2026-11-13, decision 1) + Robux spent
	end)
	if not ran then
		self:_error("gift receipt %s failed: %s", tostring(receipt.PurchaseId), tostring(decision))
		return NOT_YET
	end
	return decision
end

-- (audit 2026-11-13, decision 1) `robux` = the receipt's CurrencySpent, for the buyer's PurchaseLog row
function Store._grantItemGiftTokenAsync(self: Store, player: Player, purchaseId: string, productId: number, item: GiftItem?, tier: string?, robux: number?): Enum.ProductPurchaseDecision
	local data = self._data.GetData(player)
	if data == nil then
		return NOT_YET
	end
	if Store.hasReceipt(data, purchaseId) then
		self:_clearPrompt(player, productId)
		local decision = self:_settleShopReplayAsync(player, purchaseId)
		if decision == GRANTED then
			self:_spawnDelivery(player, purchaseId, false) -- a token whose first save failed goes out now
		end
		return decision
	end
	local now = self._now()
	local outcome = "Failed"
	local chosen: GiftItem? = item
	local refund = 0
	local balance = 0
	local ok, why = self._data.Update(player, function(profile)
		outcome = "Failed"
		chosen = item
		refund = 0
		if Store.hasReceipt(profile, purchaseId) then
			outcome = "Replay"
			return
		end
		if #profile.GiftTokens >= ProfileSchema.MaxGiftTokensStored then -- (audit 2026-11-12, server_meta#26) a paid receipt fits
			outcome = "Full"
			return
		end
		local pending = profile.PendingGift
		if chosen == nil and pending ~= nil then
			local pendingItem = self:_giftItemOfRef(pending.BundleId)
			if pendingItem ~= nil and pendingItem.Kind == "Deal" and pendingItem.Entry.Rarity == tier then
				chosen = pendingItem -- the tier's gift product paid for the deal the buyer was gifting
			end
		end
		Store.addReceipt(profile, purchaseId)
		local current = chosen
		if current == nil then
			refund = self:_tierRefund(tier)
			if refund > 0 then
				Gems.add(profile, refund)
			end
			balance = Gems.get(profile)
			Store.logPurchase(profile, { At = now, PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = "Gift", Id = "Tier:" .. tostring(tier), Grant = "Refund:" .. tostring(refund) }) -- (audit 2026-11-13, decision 1)
			outcome = "Refunded"
			return
		end
		local recipient: number? = nil
		if pending ~= nil and pending.BundleId == current.Ref then
			if pending.Expires >= now then
				recipient = pending.RecipientUserId
			end
			profile.PendingGift = nil
		end
		table.insert(profile.GiftTokens, { BundleId = current.Ref, PurchaseId = purchaseId, At = now, RecipientUserId = recipient })
		Store.logPurchase(profile, { At = now, PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = "Gift", Id = current.Ref, Grant = "GiftToken" }) -- (audit 2026-11-13, decision 1)
		outcome = "Applied"
	end)
	if not ok then
		self:_warn("%s: gift token %s not applied (%s); not processed", player.Name, purchaseId, tostring(why))
		return NOT_YET
	end
	if outcome == "Full" then
		self:_error("%s: %d undelivered gift tokens: gift receipt %s not processed", player.Name, ProfileSchema.MaxGiftTokensStored, purchaseId)
		return NOT_YET
	elseif outcome == "Replay" then
		self:_clearPrompt(player, productId)
		return self:_settleShopReplayAsync(player, purchaseId)
	elseif outcome ~= "Applied" and outcome ~= "Refunded" then
		return NOT_YET
	end
	local answer: { [string]: any }? = nil
	if outcome == "Refunded" then
		answer = { Kind = "Gift", Action = "Gift", Ok = false, Reason = "Refunded", Gems = refund, Balance = balance }
	end
	if not self._data.SaveAsync(player) then
		if answer ~= nil then
			self._unanswered[purchaseId] = { Keys = {}, Serials = {}, Data = answer }
		end
		self:_warn("%s: gift receipt %s not saved yet; not processed (retried)", player.Name, purchaseId)
		return NOT_YET
	end
	self:_clearPrompt(player, productId)
	if answer ~= nil then
		self:_warn("%s: gift receipt %s (%s deal) had no pending deal gift: %d gems refunded", player.Name, purchaseId, tostring(tier), refund)
		self:_result(player, answer)
		return GRANTED
	end
	self:_info("%s (%d): bought a gift of %s (receipt %s)", player.Name, player.UserId, (chosen :: GiftItem).Ref, purchaseId)
	self:_spawnDelivery(player, purchaseId, false)
	return GRANTED
end

------------------------------------------------------------------------------------------------
-- Gift delivery and inboxes
------------------------------------------------------------------------------------------------

function Store._inboxKey(self: Store, userId: number): string
	return self._config.InboxKeyPrefix .. tostring(userId)
end

function Store._inboxOptions(self: Store, userId: number): GiftInbox.Options
	return {
		Max = self._config.MaxInboxEntries,
		Attempts = self._config.InboxAttempts,
		RetryDelay = self._config.InboxRetryDelay,
		Wait = self._wait,
		Now = self._now,
		UserIds = if userId > 0 then { userId } else nil,
	}
end

-- A gift to a recipient loaded in this server. Yields. Returns (delivered, reason).
-- (Shop v2) `item` is a bundle (its copies), a deal (its skin + the base gun when missing) or a pack (its gems / coins,
-- added in the update that records the receipt); GiftReceived adds Kind and Id (BundleId only for bundles).
function Store._grantGiftAsync(self: Store, recipient: Player, item: GiftItem, purchaseId: string, from: Sender): (boolean, string?)
	local receiptId = self._config.GiftReceiptPrefix .. purchaseId
	local data = self._data.GetData(recipient)
	if data == nil then
		return false, "NotLoaded"
	end
	if Store.hasReceipt(data, receiptId) then
		return true, nil -- delivered by an earlier attempt
	end
	if Store.ownsGift(data, item, self._skins) then
		return false, "RecipientOwns"
	end
	local payload: { [string]: any } = {
		BundleId = if item.Kind == "Bundle" then item.Id else nil,
		Kind = item.Kind,
		Id = item.Id,
		FromUserId = from.UserId,
		FromName = from.Name,
	}
	local applied = false
	if item.Kind == "Pack" then
		local amount = 0
		local ok, why = self._data.Update(recipient, function(profile)
			applied = false
			if Store.hasReceipt(profile, receiptId) then
				return
			end
			Store.addReceipt(profile, receiptId)
			amount = Store.addPackCurrency(profile, item.Entry)
			applied = true
		end)
		if not ok then
			self:_warn("%s: gift %s not applied: %s", recipient.Name, purchaseId, tostring(why))
			return false, "UpdateFailed"
		end
		payload[if item.Entry.Currency == "Coins" then "Coins" else "Gems"] = amount
	else
		local grants = if item.Kind == "Bundle" then Store.grantsFor(data, item.Entry, self._skins) else Store.dealGrants(item.Entry)
		local ok, why, result = self._inventory:GrantCopiesAsync(recipient, grants, function(profile): boolean
			if Store.hasReceipt(profile, receiptId) then
				return false
			end
			Store.addReceipt(profile, receiptId)
			return true
		end)
		if not ok or result == nil then
			self:_warn("%s: gift %s not applied: %s", recipient.Name, purchaseId, tostring(why))
			return false, "UpdateFailed"
		end
		applied = result.Applied
		payload.Granted = result.Keys
		payload.Serials = result.Serials
	end
	if applied then
		self:_info("%s (%d): received %s from %s (receipt %s)", recipient.Name, recipient.UserId, item.Ref, from.Name, purchaseId)
		self:_send(recipient, Store.NotifyKinds.Gift, payload)
		self:SendCatalog(recipient)
	end
	if not self._data.SaveAsync(recipient) then
		return false, "SaveFailed" -- the buyer keeps the token; the retry finds "gift:<id>" and only spends it
	end
	return true, nil
end

-- A gift for someone who is not loaded here: their GiftInbox. Yields. Returns (delivered, reason).
-- (Shop v2) The entry adds Kind and Id; BundleId holds the item's ref, so an 11-05 server keeps a deal / pack entry.
function Store._inboxGiftAsync(self: Store, recipientId: number, item: GiftItem, purchaseId: string, from: Sender): (boolean, string?)
	local store = self._getStore()
	if store == nil then
		return false, "NoStore"
	end
	local ok, outcome = GiftInbox.addAsync(store, self:_inboxKey(recipientId), {
		PurchaseId = purchaseId,
		Kind = item.Kind,
		Id = item.Id,
		BundleId = item.Ref,
		FromUserId = from.UserId,
		FromName = from.Name,
		At = self._now(),
	}, self:_inboxOptions(recipientId))
	if ok then
		self:_info("gift %s of %s for %d is waiting in their inbox (%s)", purchaseId, item.Ref, recipientId, outcome)
		return true, nil
	end
	return false, if outcome == "Full" then "InboxFull" else "InboxFailed"
end

-- Delivers one token. Returns (delivered, reason, recipientId, ref): the token's BundleId (Shop v2: a gift ref).
function Store._deliver(self: Store, buyer: Player, purchaseId: string): (boolean, string?, number?, string?)
	local data = self._data.GetData(buyer)
	if data == nil then
		return false, "NotLoaded", nil, nil
	end
	local _, token = Store.findToken(data, purchaseId)
	if token == nil then
		return false, "NoToken", nil, nil -- delivered already
	end
	local bundleId: string = token.BundleId
	local recipientId: number? = token.RecipientUserId
	if recipientId == nil then
		return false, "NoRecipient", nil, bundleId
	end
	local item = self:_giftItemOfRef(bundleId) -- (Shop v2) a bundle, deal or pack
	if item == nil then
		return false, "Unavailable", recipientId, bundleId
	end
	local from: Sender = { UserId = buyer.UserId, Name = buyer.Name }
	local delivered, reason
	local recipient = self._getPlayer(recipientId)
	if recipient ~= nil and self._data.GetData(recipient) ~= nil then
		delivered, reason = self:_grantGiftAsync(recipient, item, purchaseId, from)
	else
		delivered, reason = self:_inboxGiftAsync(recipientId, item, purchaseId, from)
	end
	if delivered then
		self._data.Update(buyer, function(profile)
			local index = Store.findToken(profile, purchaseId)
			if index ~= nil then
				table.remove(profile.GiftTokens, index)
			end
		end)
		local save = self._data.RequestSave
		if save ~= nil then
			save(buyer)
		end
	elseif reason == "RecipientOwns" then
		-- for good: the token stays with the buyer, free for another recipient
		self._data.Update(buyer, function(profile)
			local _, kept = Store.findToken(profile, purchaseId)
			if kept ~= nil then
				kept.RecipientUserId = nil
			end
		end)
	end
	return delivered, reason, recipientId, bundleId
end

--[[
	Delivers the buyer's gift token `purchaseId` to the recipient it names, then spends it; on failure the token
	stays with the buyer. Answers the buyer with StoreResult (Action "Gift"; failures only when not `quiet`).
	Yields. Returns (delivered, reason).
]]
function Store.DeliverTokenAsync(self: Store, buyer: Player, purchaseId: string, quiet: boolean): (boolean, string?)
	if self._delivering[purchaseId] then
		return false, "Busy"
	end
	self._delivering[purchaseId] = true
	local ran, delivered, reason, recipientId, bundleId = pcall(function(): (boolean, string?, number?, string?)
		return self:_deliver(buyer, purchaseId)
	end)
	self._delivering[purchaseId] = nil
	if not ran then
		self:_error("%s: gift %s delivery failed: %s", buyer.Name, purchaseId, tostring(delivered))
		delivered, reason, recipientId, bundleId = false, "Failed", nil, nil
	end
	if bundleId ~= nil and (delivered or not quiet) then
		if not delivered then
			self:_warn("%s: gift %s of %s kept (not delivered: %s)", buyer.Name, purchaseId, bundleId, tostring(reason))
		end
		local answer: { [string]: any } = {
			BundleId = bundleId,
			Action = "Gift",
			Ok = delivered,
			Reason = if delivered then nil else "GiftKept",
			Detail = if delivered then nil else reason,
			RecipientUserId = recipientId,
		}
		-- (Shop v2) a deal / pack gift names its DealId / PackId and the recipient's name; a bundle's answer is as before
		local kind, id = Store.parseGiftRef(bundleId)
		if kind ~= "Bundle" then
			answer.BundleId = nil
			answer.Kind = "Gift"
			answer[Store.giftIdField(kind)] = id
			answer.RecipientName = if recipientId ~= nil then self:_recipientName(recipientId) else nil
		end
		if string.sub(purchaseId, 1, 7) == "studio-" then
			answer.Simulated = true -- (Shop v2) a Studio test gift
		end
		self:_result(buyer, answer)
	end
	return delivered, reason
end

function Store._spawnDelivery(self: Store, buyer: Player, purchaseId: string, quiet: boolean)
	self._spawn(function()
		self:DeliverTokenAsync(buyer, purchaseId, quiet)
	end)
end

-- Retries the buyer's tokens that still name a recipient (a delivery that failed before). Yields.
function Store.RetryTokensAsync(self: Store, buyer: Player): number
	local data = self._data.GetData(buyer)
	if data == nil then
		return 0
	end
	local delivered = 0
	for _, token in table.clone(data.GiftTokens) do
		if token.RecipientUserId ~= nil and (self:DeliverTokenAsync(buyer, token.PurchaseId, true)) then
			delivered += 1
		end
	end
	return delivered
end

function Store._claim(self: Store, player: Player): number
	local store = self._getStore()
	if store == nil or self._data.GetData(player) == nil then
		return 0
	end
	local key = self:_inboxKey(player.UserId)
	local options = self:_inboxOptions(player.UserId)
	local readable, entries = GiftInbox.readAsync(store, key, options)
	if not readable or entries == nil or #entries == 0 then
		return 0
	end
	local skins = self._skins
	local settled: { string } = {}
	local fresh = 0
	local now = self._now()
	for _, entry in entries do
		-- (Shop v2) an entry names its gift by Kind / Id, or (11-05 entries) by BundleId alone: a bundle
		local item = if entry.Kind ~= nil then self:_giftItemOf(entry.Kind, entry.Id) else self:_giftItemOfRef(entry.BundleId)
		if item == nil then
			self:_warn("%s: inbox gift %s names %s, which this server cannot grant; kept", player.Name, entry.PurchaseId, tostring(entry.BundleId))
			continue
		end
		local data = self._data.GetData(player)
		if data == nil then
			break
		end
		local receiptId = self._config.GiftReceiptPrefix .. entry.PurchaseId
		if Store.hasReceipt(data, receiptId) then
			table.insert(settled, entry.PurchaseId) -- claimed before; the removal did not happen
			continue
		end
		local outcome = "Failed"
		local asToken = false
		local result: CopyGrant? = nil
		local amount: number? = nil
		local ok = false
		if item.Kind == "Pack" then
			-- (Shop v2) a pack: its gems / coins and the receipt in one update (nobody owns a pack)
			ok = self._data.Update(player, function(profile)
				outcome = "Failed"
				if Store.hasReceipt(profile, receiptId) then
					outcome = "Present"
					return
				end
				Store.addReceipt(profile, receiptId)
				amount = Store.addPackCurrency(profile, item.Entry)
				outcome = "Applied"
			end)
		else
			local grants = if item.Kind == "Bundle" then Store.grantsFor(data, item.Entry, skins) else Store.dealGrants(item.Entry)
			local granted, _, copies = self._inventory:GrantCopiesAsync(player, grants, function(profile): boolean
				asToken = false
				if Store.hasReceipt(profile, receiptId) then
					outcome = "Present"
					return false
				end
				if Store.ownsGift(profile, item, skins) then
					if #profile.GiftTokens >= ProfileSchema.MaxGiftTokens then
						outcome = "Full"
						return false
					end
					asToken = true -- they own it already: the gift becomes theirs to send on
					table.insert(profile.GiftTokens, { BundleId = item.Ref, PurchaseId = entry.PurchaseId, At = now })
				end
				Store.addReceipt(profile, receiptId)
				outcome = "Applied"
				return true
			end)
			ok = granted and copies ~= nil
			result = copies
		end
		if ok and (outcome == "Applied" or outcome == "Present") then
			table.insert(settled, entry.PurchaseId)
			if outcome == "Applied" then
				fresh += 1
				self:_info("%s (%d): claimed %s from %s (receipt %s)%s", player.Name, player.UserId, item.Ref, entry.FromName, entry.PurchaseId, if asToken then " as a gift token" else "")
				local payload: { [string]: any } = {
					BundleId = if item.Kind == "Bundle" then item.Id else nil,
					Kind = item.Kind, -- (Shop v2)
					Id = item.Id,
					FromUserId = entry.FromUserId,
					FromName = entry.FromName,
					Granted = if result ~= nil then result.Keys else nil,
					Serials = if result ~= nil then result.Serials else nil,
					AsToken = if asToken then true else nil,
				}
				if amount ~= nil then
					payload[if item.Entry.Currency == "Coins" then "Coins" else "Gems"] = amount
				end
				self:_send(player, Store.NotifyKinds.Gift, payload)
			end
		end
	end
	if #settled == 0 then
		return 0
	end
	if fresh > 0 then
		self:SendCatalog(player)
	end
	if not self._data.SaveAsync(player) then
		self:_warn("%s: claimed gifts not saved yet; the inbox keeps them for the next join", player.Name)
		return fresh
	end
	if not GiftInbox.removeAsync(store, key, settled, options) then
		self:_warn("%s: claimed gifts could not be removed from the inbox (claimed again harmlessly next join)", player.Name)
	end
	return fresh
end

-- Claims the player's GiftInbox (on join). Idempotent. Yields. Returns how many gifts were new.
function Store.ClaimInboxAsync(self: Store, player: Player): number
	if self._claiming[player] then
		return 0
	end
	self._claiming[player] = true
	local ran, count = pcall(function(): number
		return self:_claim(player)
	end)
	self._claiming[player] = nil
	if not ran then
		self:_error("%s: gift inbox claim failed: %s", player.Name, tostring(count))
		return 0
	end
	return count
end

-- After the player's profile loaded: the catalog, their inbox, their undelivered gifts, the catalog again. Yields.
function Store.OnProfileLoadedAsync(self: Store, player: Player)
	self:SendCatalog(player)
	self:ClaimInboxAsync(player)
	self:RetryTokensAsync(player)
	self._wait(self._config.CatalogResendDelay)
	self:SendCatalog(player)
end

-- The player left.
function Store.Forget(self: Store, player: Player)
	self._prompts[player] = nil
	self._requesting[player] = nil
	self._claiming[player] = nil
	self._lookups[player] = nil -- (audit 2026-11-12)
end

------------------------------------------------------------------------------------------------
-- Studio tools (StoreService:DevCommand)
------------------------------------------------------------------------------------------------

-- "InkAK_Koi#12" for every copy of the bundle's skins the profile holds.
local function bundleCopies(profile: any, bundle: Bundle): { string }
	local list: { string } = {}
	local wanted: { [string]: boolean } = {}
	for _, item in bundle.Items do
		wanted[item.SkinId] = true
	end
	for _, copy in profile.Inventory.Items do
		if copy.SkinId ~= nil and wanted[copy.SkinId] then
			table.insert(list, string.format("%s#%d", copy.SkinId, copy.Serial))
		end
	end
	table.sort(list)
	return list
end

--[[
	Studio: a purchase (Kind "Buy") or gift (Kind "Gift", to RecipientUserId: the request's checks and PendingGift
	first) of `options.BundleId` (default the first bundle) through the real receipt handler with a fake receipt
	(PurchaseId `options.PurchaseId` or a new "studio-..." id: pass the same id again to replay it).
]]
function Store.SimulateAsync(self: Store, player: Player, options: { [string]: any }): { [string]: any }
	if options.Kind == "Pack" or options.Kind == "Deal" then
		return self:_simulateShopAsync(player, options.Kind, options) -- (Shop build)
	end
	if options.Kind == "Gift" and (options.DealId ~= nil or options.PackId ~= nil) then
		return self:_simulateItemGiftAsync(player, options) -- (Shop v2) a deal / pack gift
	end
	local bundleId = if type(options.BundleId) == "string" then options.BundleId else self._catalog.Order[1]
	local bundle = self._catalog.get(bundleId)
	if bundle == nil then
		return { Ok = false, Reason = "UnknownBundle", BundleId = bundleId }
	end
	local kind: Action = if options.Kind == "Gift" then "Gift" else "Buy"
	if kind == "Gift" and options.RecipientUserId ~= nil then
		local item: GiftItem = { Kind = "Bundle", Id = bundle.Id, Ref = bundle.Id, Entry = bundle }
		local prepared, why = self:_prepareGiftAsync(player, item, options.RecipientUserId)
		if not prepared then
			return { Ok = false, Reason = why, BundleId = bundle.Id, Kind = kind }
		end
	end
	local purchaseId = if type(options.PurchaseId) == "string" and options.PurchaseId ~= "" then options.PurchaseId else "studio-" .. self._newId()
	local productId = if kind == "Gift" then bundle.GiftProductId else bundle.ProductId
	local decision = self:ProcessReceiptFor({ PlayerId = player.UserId, ProductId = productId, PurchaseId = purchaseId, CurrencySpent = 0 }, bundle, kind)
	local data = self._data.GetData(player)
	return {
		Ok = decision == GRANTED,
		Decision = decision.Name,
		Kind = kind,
		BundleId = bundle.Id,
		PurchaseId = purchaseId,
		Owned = data ~= nil and Store.ownsBundle(data, bundle, self._skins),
		Copies = if data ~= nil then bundleCopies(data, bundle) else {},
		GiftTokens = if data ~= nil then #data.GiftTokens else 0,
		Receipts = if data ~= nil then #data.Receipts else 0,
	}
end

--[[
	(Shop v2) Studio: StoreSimulate { Kind = "Gift", DealId | PackId, RecipientUserId?, PurchaseId? }: a deal / pack gift
	through the real gift receipt path with a fake receipt (the request's checks and PendingGift first when a recipient
	is given; without one the gift stays with the player as a token). Pass the same PurchaseId again to replay it.
]]
function Store._simulateItemGiftAsync(self: Store, player: Player, options: { [string]: any }): { [string]: any }
	local kind: GiftKind = if options.DealId ~= nil then "Deal" else "Pack"
	local id = if kind == "Deal" then options.DealId else options.PackId
	local item = self:_giftItemOf(kind, id)
	local answer: { [string]: any } = { Kind = "Gift", Ok = false }
	answer[Store.giftIdField(kind)] = id
	if item == nil then
		answer.Reason = if kind == "Deal" then "UnknownDeal" else "UnknownPack"
		return answer
	end
	if options.RecipientUserId ~= nil then
		local prepared, why = self:_prepareGiftAsync(player, item, options.RecipientUserId)
		if not prepared then
			answer.Reason = why
			return answer
		end
	end
	local purchaseId = if type(options.PurchaseId) == "string" and options.PurchaseId ~= "" then options.PurchaseId else "studio-" .. self._newId()
	local productId = self:_giftProductOf(kind, item.Entry)
	local decision = self:ProcessGiftReceiptFor({ PlayerId = player.UserId, ProductId = productId, PurchaseId = purchaseId, CurrencySpent = 0 }, item, nil)
	local data = self._data.GetData(player)
	answer.Ok = decision == GRANTED
	answer.Decision = decision.Name
	answer.PurchaseId = purchaseId
	answer.GiftTokens = if data ~= nil then #data.GiftTokens else 0
	answer.Receipts = if data ~= nil then #data.Receipts else 0
	return answer
end

--[[
	Studio: removes the skin copies of `options.BundleId` (default every bundle) from the player's profile (never the
	base weapons), forgets their Receipts, GiftTokens and PendingGift and, with options.Inbox, empties their gift inbox.
	The global exists counts and serials are not rolled back. Loadouts wearing a removed skin are repaired by the
	caller (InventoryService:SyncUnlocks). Yields.
]]
function Store.ResetAsync(self: Store, player: Player, options: { [string]: any }): { [string]: any }
	if options.Kind == "Pack" or options.Kind == "Deal" then
		return self:_resetShopAsync(player, options.Kind, options) -- (Shop build)
	end
	local ids: { string } = if type(options.BundleId) == "string" then { options.BundleId } else table.clone(self._catalog.Order)
	local skinIds: { [string]: boolean } = {}
	for _, id in ids do
		local bundle = self._catalog.get(id)
		if bundle ~= nil then
			for _, item in bundle.Items do
				skinIds[item.SkinId] = true
			end
		end
	end
	local removed = 0
	local ok, why = self._data.Update(player, function(profile)
		removed = 0
		local items = profile.Inventory.Items
		local doomed: { string } = {}
		for instanceId, copy in items do
			if copy.SkinId ~= nil and skinIds[copy.SkinId] then
				table.insert(doomed, instanceId)
			end
		end
		for _, instanceId in doomed do
			items[instanceId] = nil
			removed += 1
		end
		local favorites: { string } = {}
		for _, instanceId in profile.Favorites do
			if items[instanceId] ~= nil then
				table.insert(favorites, instanceId)
			end
		end
		profile.Favorites = favorites
		profile.Receipts = {}
		profile.GiftTokens = {}
		profile.PendingGift = nil
	end)
	local inboxCleared: boolean? = nil
	if ok and options.Inbox == true then
		local store = self._getStore()
		inboxCleared = false
		if store ~= nil then
			local cleared = pcall(function()
				(store :: any):UpdateAsync(self:_inboxKey(player.UserId), function(_current: any): any
					return GiftInbox.empty(self._now())
				end, if player.UserId > 0 then { player.UserId } else nil)
			end)
			inboxCleared = cleared
		end
	end
	local saved = ok and self._data.SaveAsync(player)
	self._prompts[player] = nil
	self:SendCatalog(player)
	return { Ok = ok, Reason = if ok then nil else why, Removed = removed, Saved = saved, InboxCleared = inboxCleared }
end

return Store
