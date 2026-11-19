local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.ServerScriptService.Server.Services.StoreService.Store
local src = m.Source
if #src ~= 68940 or sum(src) ~= 2053526126 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ [====[	    "Deal" (PackId / DealId; a reset puts the gems back to 0 or removes the deal skins' copies, never base weapons).
	Owner: weapon showroom stream B (packs and daily deals: Shop build, shop-systems).
]]]====], [====[	    "Deal" (PackId / DealId; a reset puts the gems back to 0 or removes the deal skins' copies, never base weapons).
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
]]]====] },
{ [====[local ShopCatalog = require(ReplicatedStorage.Shared.Config.ShopCatalog) -- (Shop build) gem packs + daily deals
local Arsenal = require(script.Parent.Parent.InventoryService.Arsenal)]====], [====[local ShopCatalog = require(ReplicatedStorage.Shared.Config.ShopCatalog) -- (Shop build) gem packs + daily deals
local ConsumableConfig = require(ReplicatedStorage.Shared.Config.ConsumableConfig) -- (Shop v2) MaxOwned
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig) -- (Shop v2) MaxOwned
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig) -- (Shop v2) CurrencyMax (coin packs)
local Arsenal = require(script.Parent.Parent.InventoryService.Arsenal)]====] },
{ [====[	ofProduct: (productId: number) -> (any, ShopKind?),
}]====], [====[	ofProduct: (productId: number) -> (any, ShopKind?),
	-- (Shop v2) optional: specs' shops may leave them out
	AllPackOrder: { string }?, -- every gem and coin pack (default PackOrder)
	OfferOrder: { string }?, -- CRATES & BOOSTS
	offer: ((id: string?) -> any)?,
	giftProductId: ((kind: string, id: string) -> number)?,
	ofGiftProduct: ((productId: number) -> (string?, any))?,
}]====] },
{ [====[	StudioTest: (() -> boolean)?,
	Skins: { [string]: any }?, -- default ItemCatalog.Skins]====], [====[	StudioTest: (() -> boolean)?,
	-- (Shop v2, D36) whether paid random items (crates bought with gems) are restricted for this player; StoreService reads
	-- PolicyService (fail closed: true until it answers). Default: never restricted (specs)
	Policy: ((player: Player) -> boolean)?,
	GetPlayers: (() -> { Player })?, -- (Shop v2) the players in this server (GiftCheck); default none
	Skins: { [string]: any }?, -- default ItemCatalog.Skins]====] },
{ [====[	_simulated: { [string]: boolean }, -- (Shop build) Studio test receipts in flight (their StoreResult says Simulated)
}]====], [====[	_simulated: { [string]: boolean }, -- (Shop build) Studio test receipts in flight (their StoreResult says Simulated)
	_policy: (Player) -> boolean, -- (Shop v2) paid random items restricted
	_players: () -> { Player }, -- (Shop v2)
}]====] },
{ [====[

-- Notify kinds (Shared/Types/Net).
Store.NotifyKinds = table.freeze({ Catalog = "StoreCatalog", Result = "StoreResult", Gift = "GiftReceived" })
]====], [====[

-- Notify kinds (Shared/Types/Net). (Shop v2) + GiftCheck.
Store.NotifyKinds = table.freeze({ Catalog = "StoreCatalog", Result = "StoreResult", Gift = "GiftReceived", GiftCheck = "GiftCheck" })
]====] },
{ [====[		_simulated = {},
	}]====], [====[		_simulated = {},
		_policy = deps.Policy or function(_player: Player): boolean
			return false
		end,
		_players = deps.GetPlayers or function(): { Player }
			return {}
		end,
	}]====] },
{ [====[	local packs: { [string]: { [string]: any } } = {}
	for _, id in self._shop.PackOrder do
		local pack = self._shop.pack(id)]====], [====[	local packs: { [string]: { [string]: any } } = {}
	for _, id in self._shop.AllPackOrder or self._shop.PackOrder do -- (Shop v2) every gem and coin pack
		local pack = self._shop.pack(id)]====] },
{ [====[				Purchasable = pack.ProductId ~= 0 or studio,
			}]====], [====[				Purchasable = pack.ProductId ~= 0 or studio,
				Giftable = self:_giftProductOf("Pack", pack) ~= 0 or studio, -- (Shop v2)
			}]====] },
{ [====[			local owned = data ~= nil and Store.ownsDeal(data, deal, self._skins)
			deals[id] = {]====], [====[			local owned = data ~= nil and Store.ownsDeal(data, deal, self._skins)
			local bad = Store.badDeal(deal, self._skins)
			deals[id] = {]====] },
{ [====[				Owned = owned,
				Purchasable = not owned and not Store.badDeal(deal, self._skins) and (deal.ProductId ~= 0 or studio),
			}]====], [====[				Owned = owned,
				Purchasable = not owned and not bad and (deal.ProductId ~= 0 or studio),
				Giftable = not bad and (self:_giftProductOf("Deal", deal) ~= 0 or studio), -- (Shop v2)
			}]====] },
{ [====[	end
	return { Bundles = bundles, Packs = packs, Deals = deals, Day = self._shop.dayIndex(now), StudioTest = studio }
end]====], [====[	end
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
end]====] },
{ [====[

function Store._prompt(self: Store, player: Player, kind: Action, bundle: Bundle, productId: number, recipientId: number?): (boolean, string?)
	self._prompts[player] = {
		Kind = kind,
		BundleId = bundle.Id,
		ProductId = productId,]====], [====[

-- (Shop v2) `id` is the bundle's id, or a gift's ref ("Deal:<id>" / "Pack:<id>", Store.giftRef).
function Store._prompt(self: Store, player: Player, kind: Action, id: string, productId: number, recipientId: number?): (boolean, string?)
	self._prompts[player] = {
		Kind = kind,
		BundleId = id,
		ProductId = productId,]====] },
{ [====[		self._prompts[player] = nil
		self:_warn("%s: prompting product %d (%s %s) failed: %s", player.Name, productId, kind, bundle.Id, tostring(err))
		return false, "PromptFailed"
	end
	self:_info("%s (%d): prompted %s of %s (product %d)", player.Name, player.UserId, kind, bundle.Id, productId)
	return true, "Prompted"]====], [====[		self._prompts[player] = nil
		self:_warn("%s: prompting product %d (%s %s) failed: %s", player.Name, productId, kind, id, tostring(err))
		return false, "PromptFailed"
	end
	self:_info("%s (%d): prompted %s of %s (product %d)", player.Name, player.UserId, kind, id, productId)
	return true, "Prompted"]====] },
{ [====[

-- Whether `recipientId` may get `bundle` as a gift: exists, does not own it. Yields (name lookup, saved profile).
function Store._checkRecipientAsync(self: Store, recipientId: number, bundle: Bundle): (boolean, string?)
	if recipientId == 0 or math.floor(recipientId) ~= recipientId then]====], [====[

-- Whether `recipientId` may get `item` as a gift: exists, does not own it. Yields (name lookup, saved profile).
-- (Shop v2) `item` is a GiftItem (a bundle, deal or pack; a pack is never owned).
function Store._checkRecipientAsync(self: Store, recipientId: number, item: GiftItem): (boolean, string?)
	if recipientId == 0 or math.floor(recipientId) ~= recipientId then]====] },
{ [====[		if data ~= nil then
			if Store.ownsBundle(data, bundle, self._skins) then
				return false, "RecipientOwns"]====], [====[		if data ~= nil then
			if Store.ownsGift(data, item, self._skins) then
				return false, "RecipientOwns"]====] },
{ [====[	end
	local readable, saved = self:_savedProfileAsync(recipientId)]====], [====[	end
	if item.Kind == "Pack" then
		return true, nil -- (Shop v2) nobody owns a pack: no saved profile to read
	end
	local readable, saved = self:_savedProfileAsync(recipientId)]====] },
{ [====[	end
	if saved ~= nil and Store.ownsBundle(saved, bundle, self._skins) then
		return false, "RecipientOwns"
	end
	return true, nil
end

-- A user's saved profile as current data (nil: never played). Yields. Returns (readable, data).]====], [====[	end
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

-- A user's saved profile as current data (nil: never played). Yields. Returns (readable, data).]====] },
{ [====[]]
function Store._prepareGiftAsync(self: Store, player: Player, bundle: Bundle, recipientId: any): (boolean, string?)
	if type(recipientId) ~= "number" or recipientId ~= recipientId or math.floor(recipientId) ~= recipientId then]====], [====[]]
function Store._prepareGiftAsync(self: Store, player: Player, item: GiftItem, recipientId: any): (boolean, string?)
	if type(recipientId) ~= "number" or recipientId ~= recipientId or math.floor(recipientId) ~= recipientId then]====] },
{ [====[	end
	local found, why = self:_checkRecipientAsync(recipientId, bundle)
	if not found then]====], [====[	end
	local found, why = self:_checkRecipientAsync(recipientId, item)
	if not found then]====] },
{ [====[	local ok, problem = self._data.Update(player, function(profile)
		profile.PendingGift = { BundleId = bundle.Id, RecipientUserId = recipientId, Expires = expires }
	end)]====], [====[	local ok, problem = self._data.Update(player, function(profile)
		profile.PendingGift = { BundleId = item.Ref, RecipientUserId = recipientId, Expires = expires } -- (Shop v2) a ref
	end)]====] },
{ [====[	end
	return self:_prompt(player, "Buy", bundle, bundle.ProductId, nil)
end

function Store._requestGiftAsync(self: Store, player: Player, bundleId: any, recipientId: any): (boolean, string?)
	local data = self._data.GetData(player)
	if data == nil then
		return false, "NotLoaded"
	end
	local bundle, why = self:_bundleOf(player, bundleId)
	if bundle == nil then
		return false, why
	end
	if type(recipientId) ~= "number" then]====], [====[	end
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
	if type(recipientId) ~= "number" then]====] },
{ [====[	end
	local kept = Store.keptToken(data, bundle.Id)
	if kept ~= nil then
		-- a gift bought before and never delivered: send it now (already paid, so even off sale)
		local found, problem = self:_checkRecipientAsync(recipientId, bundle)
		if not found then]====], [====[	end
	local kept = Store.keptToken(data, item.Ref)
	if kept ~= nil then
		-- a gift bought before and never delivered: send it now (already paid, so even off sale)
		local found, problem = self:_checkRecipientAsync(recipientId, item)
		if not found then]====] },
{ [====[		return true, "Handled"
	end
	if not self._catalog.isOnSale(bundle, self._now()) then
		return false, "NotOnSale"
	end
	if bundle.GiftProductId == 0 then
		return false, "NoProduct"]====], [====[		return true, "Handled"
	end
	if not self:_giftOnSale(item) then
		return false, "NotOnSale"
	end
	local productId = self:_giftProductOf(item.Kind, item.Entry)
	local studio = productId == 0 and self._studioTest()
	if productId == 0 and not studio then
		return false, "NoProduct"]====] },
{ [====[	end
	local prepared, problem = self:_prepareGiftAsync(player, bundle, recipientId)
	if not prepared then]====], [====[	end
	local prepared, problem = self:_prepareGiftAsync(player, item, recipientId)
	if not prepared then]====] },
{ [====[	end
	return self:_prompt(player, "Gift", bundle, bundle.GiftProductId, recipientId)
end]====], [====[	end
	if studio then
		return self:_studioGiftAsync(player, item)
	end
	return self:_prompt(player, "Gift", item.Ref, productId, recipientId)
end]====] },
{ [====[	end
	if kind ~= "Buy" and kind ~= "Gift" then]====], [====[	end
	if kind == "Offer" then
		return self:_handleOfferRequestAsync(player, payload) -- (Shop v2) CRATES & BOOSTS for gems
	end
	if kind ~= "Buy" and kind ~= "Gift" then]====] },
{ [====[	local recipientId = payload.RecipientUserId
	local answer: { [string]: any } = {
		BundleId = if type(bundleId) == "string" then bundleId else nil,
		Action = action,]====], [====[	local recipientId = payload.RecipientUserId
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
		Action = action,]====] },
{ [====[	}
	if self:_busy(player) then]====], [====[	}
	if giftKind ~= "Bundle" then
		answer[Store.giftIdField(giftKind)] = if type(giftId) == "string" then giftId else nil
	end
	if self:_busy(player) then]====] },
{ [====[		end
		return self:_requestGiftAsync(player, bundleId, recipientId)
	end)]====], [====[		end
		return self:_requestGiftAsync(player, giftKind, giftId, recipientId)
	end)]====] },
{ [====[	end
	self:_result(player, {
		BundleId = prompt.BundleId,]====], [====[	end
	local answer: { [string]: any } = {
		BundleId = prompt.BundleId,]====] },
{ [====[		RecipientUserId = prompt.RecipientUserId,
	})
end]====], [====[		RecipientUserId = prompt.RecipientUserId,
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
end]====] },
{ [====[		end
		self:_error("receipt %s is for product %d, which no bundle, pack or deal sells; not processed", receipt.PurchaseId, receipt.ProductId)]====], [====[		end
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
		self:_error("receipt %s is for product %d, which no bundle, pack or deal sells; not processed", receipt.PurchaseId, receipt.ProductId)]====] },
{ [====[

-- A recorded pack / deal receipt: granted once its profile change is saved (the unanswered StoreResult goes out then).]====], [====[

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

-- A recorded pack / deal receipt: granted once its profile change is saved (the unanswered StoreResult goes out then).]====] },
{ [====[	local balance = 0
	local function record(profile: any, amount: number): boolean]====], [====[	local balance = 0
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
		coins = amount
		coinBalance = profile.Currency
		outcome = "Applied"
		return true
	end
	local function record(profile: any, amount: number): boolean]====] },
}
for i, pair in H do
	local a, b = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 85041 or sum(src) ~= 4131596158 then return "after mismatch " .. #src .. " " .. sum(src) end
if not loadstring(src) then return "compile error" end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
return m.Name .. " " .. #m.Source .. " " .. sum(m.Source)
