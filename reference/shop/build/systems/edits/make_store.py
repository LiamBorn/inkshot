import json
edits = []
def e(old, new):
    edits.append({"old": old, "new": new})

# S1 header
e("""	Studio tools (StoreService:DevCommand): SimulateAsync runs ProcessReceiptFor with a fake receipt (product ids may
	still be 0), ResetAsync removes the bundle skins, receipts, tokens and the pending gift of a test profile.
	Owner: weapon showroom stream B.
]]""",
"""	Studio tools (StoreService:DevCommand): SimulateAsync runs ProcessReceiptFor with a fake receipt (product ids may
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
	Owner: weapon showroom stream B (packs and daily deals: Shop build, shop-systems).
]]""")

# S2 requires
e("""local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Arsenal = require(script.Parent.Parent.InventoryService.Arsenal)
local ProfileSchema = require(script.Parent.Parent.DataService.ProfileSchema)
""",
"""local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local ShopCatalog = require(ReplicatedStorage.Shared.Config.ShopCatalog) -- (Shop build) gem packs + daily deals
local Arsenal = require(script.Parent.Parent.InventoryService.Arsenal)
local Gems = require(script.Parent.Parent.DataService.Gems) -- (Shop build) the gem balance's write rule
local ProfileSchema = require(script.Parent.Parent.DataService.ProfileSchema)
""")

# S3 types
e("""export type Action = "Buy" | "Gift"
""",
"""export type Action = "Buy" | "Gift"
-- (Shop build, 2026-11-04) the Shop's own request kinds beside a bundle's Buy / Gift
export type ShopKind = "Pack" | "Deal"
""")
e("""	ofProduct: (productId: number) -> (Bundle?, Action?),
}
""",
"""	ofProduct: (productId: number) -> (Bundle?, Action?),
}

-- (Shop build) ShopCatalog's surface (specs pass their own packs and deals).
export type ShopLike = {
	PackOrder: { string },
	pack: (id: string?) -> any,
	deal: (id: string?) -> any,
	dealsAt: (unix: number) -> { string },
	dayIndex: (unix: number) -> number,
	ofProduct: (productId: number) -> (any, ShopKind?),
}
""")
e("""	Catalog: CatalogLike?, -- default BundleCatalog
""",
"""	Catalog: CatalogLike?, -- default BundleCatalog
	Shop: ShopLike?, -- (Shop build) default ShopCatalog
	-- (Shop build) whether this server runs Studio test purchases of product id 0 (default: never; StoreService passes
	-- RunService:IsStudio() and ShopCatalog.StudioTestPurchases)
	StudioTest: (() -> boolean)?,
""")

# S4 Prompt + Answer
e("""type Prompt = {
	Kind: Action,
	BundleId: string,
""",
"""type Prompt = {
	Kind: Action | ShopKind, -- (Shop build) Pack / Deal prompts too
	BundleId: string, -- the bundle's id, or (Shop build) the pack's / deal's
""")
e("""type Answer = {
	Keys: { string },
	Serials: { [string]: number },
	Reason: string?,
}
""",
"""type Answer = {
	Keys: { string },
	Serials: { [string]: number },
	Reason: string?,
	Data: { [string]: any }?, -- (Shop build) a pack / deal StoreResult, sent as it is
}
""")

# S5 StoreFields
e("""	_catalog: CatalogLike,
	_skins: { [string]: any },
""",
"""	_catalog: CatalogLike,
	_shop: ShopLike, -- (Shop build)
	_skins: { [string]: any },
""")
e("""	_unanswered: { [string]: Answer }, -- purchases granted in memory whose save failed (answered on the retry)
}
""",
"""	_unanswered: { [string]: Answer }, -- purchases granted in memory whose save failed (answered on the retry)
	_studioTest: () -> boolean, -- (Shop build)
	_simulated: { [string]: boolean }, -- (Shop build) Studio test receipts in flight (their StoreResult says Simulated)
}
""")

# S6 Store.new
e("""		_catalog = deps.Catalog or (BundleCatalog :: any),
""",
"""		_catalog = deps.Catalog or (BundleCatalog :: any),
		_shop = deps.Shop or (ShopCatalog :: any),
""")
e("""		_unanswered = {},
	}
	return setmetatable(fields, Store)
""",
"""		_unanswered = {},
		_studioTest = deps.StudioTest or function(): boolean
			return false
		end,
		_simulated = {},
	}
	return setmetatable(fields, Store)
""")

# S7 _result
e("""function Store._result(self: Store, player: Player, data: { [string]: any })
	self:_send(player, Store.NotifyKinds.Result, data)
end
""",
"""function Store._result(self: Store, player: Player, data: { [string]: any })
	if data.Kind == nil then
		data.Kind = data.Action -- (Shop build) every StoreResult names its request's Kind (a bundle's = its Action)
	end
	self:_send(player, Store.NotifyKinds.Result, data)
end
""")

# S8 CatalogFor
e("""				Giftable = onSale and usable and bundle.GiftProductId ~= 0,
			}
		end
	end
	return { Bundles = bundles }
end
""",
"""				Giftable = onSale and usable and bundle.GiftProductId ~= 0,
			}
		end
	end
	-- (Shop build) the gem packs and today's deals: their price, whether they can be bought (a product, or Studio's test
	-- purchases while the id is 0) and the deals' ownership; Day = the server's UTC day those deals belong to
	local studio = self._studioTest()
	local packs: { [string]: { [string]: any } } = {}
	for _, id in self._shop.PackOrder do
		local pack = self._shop.pack(id)
		if pack ~= nil then
			packs[id] = {
				PriceRobux = if pack.ProductId ~= 0 then self._market.PriceOf(pack.ProductId) else nil,
				Purchasable = pack.ProductId ~= 0 or studio,
			}
		end
	end
	local deals: { [string]: { [string]: any } } = {}
	for _, id in self._shop.dealsAt(now) do
		local deal = self._shop.deal(id)
		if deal ~= nil then
			local owned = data ~= nil and Store.ownsDeal(data, deal, self._skins)
			deals[id] = {
				PriceRobux = if deal.ProductId ~= 0 then self._market.PriceOf(deal.ProductId) else nil,
				Owned = owned,
				Purchasable = not owned and not Store.badDeal(deal, self._skins) and (deal.ProductId ~= 0 or studio),
			}
		end
	end
	return { Bundles = bundles, Packs = packs, Deals = deals, Day = self._shop.dayIndex(now), StudioTest = studio }
end
""")

# S9 _requestBuyAsync: Studio test path for a bundle whose product id is 0
e("""	if bundle.ProductId == 0 then
		return false, "NoProduct"
	end
	return self:_prompt(player, "Buy", bundle, bundle.ProductId, nil)
""",
"""	if bundle.ProductId == 0 then
		if self._studioTest() then
			return self:_studioBundleAsync(player, bundle) -- (Shop build) Studio: the real handler, no prompt
		end
		return false, "NoProduct"
	end
	return self:_prompt(player, "Buy", bundle, bundle.ProductId, nil)
""")

# S10 HandleRequestAsync dispatch
e("""function Store.HandleRequestAsync(self: Store, player: Player, payload: any): (boolean, string?)
	local kind = if type(payload) == "table" then payload.Kind else nil
	if kind ~= "Buy" and kind ~= "Gift" then
""",
"""function Store.HandleRequestAsync(self: Store, player: Player, payload: any): (boolean, string?)
	local kind = if type(payload) == "table" then payload.Kind else nil
	if kind == "Pack" or kind == "Deal" then
		return self:_handleShopRequestAsync(player, kind, payload) -- (Shop build) a gem pack or a daily deal
	end
	if kind ~= "Buy" and kind ~= "Gift" then
""")

# S11 OnPromptFinished: a pack / deal prompt closed
e("""	self:_result(player, {
		BundleId = prompt.BundleId,
		Action = prompt.Kind,
		Ok = false,
		Reason = "Cancelled",
		RecipientUserId = prompt.RecipientUserId,
	})
end
""",
"""	if prompt.Kind == "Pack" or prompt.Kind == "Deal" then
		-- (Shop build) a pack / deal prompt closed without buying
		self:_result(player, Store.shopAnswer(prompt.Kind, prompt.BundleId, { Ok = false, Reason = "Cancelled" }))
		return
	end
	self:_result(player, {
		BundleId = prompt.BundleId,
		Action = prompt.Kind,
		Ok = false,
		Reason = "Cancelled",
		RecipientUserId = prompt.RecipientUserId,
	})
end
""")

# S13 _grantPurchaseAsync: Simulated on a Studio test purchase
e("""	self:_result(player, {
		BundleId = bundle.Id,
		Action = "Buy",
		Ok = true,
		Granted = answer.Keys,
		Serials = answer.Serials,
		Reason = answer.Reason,
	})
	self:SendCatalog(player)
	return GRANTED
end
""",
"""	self:_result(player, {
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
""")

# S12 ProcessReceipt: packs and deals
e("""	local bundle, kind = self._catalog.ofProduct(receipt.ProductId)
	if bundle == nil or kind == nil then
		self:_error("receipt %s is for product %d, which no bundle sells; not processed", receipt.PurchaseId, receipt.ProductId)
		return NOT_YET
	end
	return self:ProcessReceiptFor(receipt, bundle, kind)
end
""",
"""	local bundle, kind = self._catalog.ofProduct(receipt.ProductId)
	if bundle == nil or kind == nil then
		-- (Shop build) a gem pack or a daily deal
		local entry, shopKind = self._shop.ofProduct(receipt.ProductId)
		if entry ~= nil and shopKind ~= nil then
			return self:ProcessShopReceiptFor(receipt, shopKind, entry)
		end
		self:_error("receipt %s is for product %d, which no bundle, pack or deal sells; not processed", receipt.PurchaseId, receipt.ProductId)
		return NOT_YET
	end
	return self:ProcessReceiptFor(receipt, bundle, kind)
end
""")

# S14 the Shop section, before the gift delivery section
SHOP = open("edits/store_shop_section.lua", encoding="utf-8").read()
e("""------------------------------------------------------------------------------------------------
-- Gift delivery and inboxes
------------------------------------------------------------------------------------------------
""",
SHOP + """------------------------------------------------------------------------------------------------
-- Gift delivery and inboxes
------------------------------------------------------------------------------------------------
""")

# S15 SimulateAsync dispatch
e("""function Store.SimulateAsync(self: Store, player: Player, options: { [string]: any }): { [string]: any }
	local bundleId = if type(options.BundleId) == "string" then options.BundleId else self._catalog.Order[1]
""",
"""function Store.SimulateAsync(self: Store, player: Player, options: { [string]: any }): { [string]: any }
	if options.Kind == "Pack" or options.Kind == "Deal" then
		return self:_simulateShopAsync(player, options.Kind, options) -- (Shop build)
	end
	local bundleId = if type(options.BundleId) == "string" then options.BundleId else self._catalog.Order[1]
""")

# S16 ResetAsync dispatch
e("""function Store.ResetAsync(self: Store, player: Player, options: { [string]: any }): { [string]: any }
	local ids: { string } = if type(options.BundleId) == "string" then { options.BundleId } else table.clone(self._catalog.Order)
""",
"""function Store.ResetAsync(self: Store, player: Player, options: { [string]: any }): { [string]: any }
	if options.Kind == "Pack" or options.Kind == "Deal" then
		return self:_resetShopAsync(player, options.Kind, options) -- (Shop build)
	end
	local ids: { string } = if type(options.BundleId) == "string" then { options.BundleId } else table.clone(self._catalog.Order)
""")

json.dump(edits, open("edits/Store.json", "w"), ensure_ascii=False, indent=1)
print(len(edits), "edits")
