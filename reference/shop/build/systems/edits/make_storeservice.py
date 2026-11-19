import json
edits = []
def e(old, new):
    edits.append({"old": old, "new": new})

e("""	Owner: weapon showroom stream B.
]]

local HttpService""",
"""	(Shop build, shop-systems, 2026-11-04; reference/shop/build/systems/CHANGES.md) Gem packs and daily deals
	(Shared/Config/ShopCatalog) go through the same request, the same receipt handler and the same Notify kinds (see
	StoreService/Store's header): their prices are read with the bundles' (the packs, today's and tomorrow's deals), every
	loaded player's StoreCatalog is sent again when the UTC day turns (StoreConfig.DayCheck), and in Studio
	(RunService:IsStudio() with ShopCatalog.StudioTestPurchases) a request for a product id 0 runs a test receipt through
	the real handler (StoreResult Simulated = true). StoreSimulate / StoreReset take Kind "Pack" / "Deal" too.
	Owner: weapon showroom stream B (packs and daily deals: Shop build, shop-systems).
]]

local HttpService""")

e("""local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
""",
"""local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local ShopCatalog = require(ReplicatedStorage.Shared.Config.ShopCatalog) -- (Shop build) gem packs + daily deals
""")

e("""-- Reads every bundle product's price. Yields. Returns whether a price changed.
local function refreshPrices(): boolean
	local changed = false
	for _, id in BundleCatalog.Order do
		local bundle = BundleCatalog.get(id)
		if bundle ~= nil then
			for _, productId in { bundle.ProductId, bundle.GiftProductId } do
				if productId ~= 0 then
					local ok, info = pcall(function(): any
						return MarketplaceService:GetProductInfo(productId, Enum.InfoType.Product)
					end)
					local price = if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then info.PriceInRobux else nil
					if price ~= nil and prices[productId] ~= price then
						prices[productId] = price
						changed = true
					elseif not ok then
						log:Warn("GetProductInfo(%d) for %s failed: %s", productId, id, tostring(info))
					end
				end
			end
		end
	end
	return changed
end
""",
"""-- Reads every bundle product's price and (Shop build) every gem pack's and today's / tomorrow's daily deals' (so the
-- next day's prices are cached before it starts). Yields. Returns whether a price changed.
local function refreshPrices(): boolean
	local changed = false
	local products: { { ProductId: number, Of: string } } = {}
	for _, id in BundleCatalog.Order do
		local bundle = BundleCatalog.get(id)
		if bundle ~= nil then
			table.insert(products, { ProductId = bundle.ProductId, Of = id })
			table.insert(products, { ProductId = bundle.GiftProductId, Of = id })
		end
	end
	for _, id in ShopCatalog.PackOrder do
		local pack = ShopCatalog.pack(id)
		if pack ~= nil then
			table.insert(products, { ProductId = pack.ProductId, Of = id })
		end
	end
	local now = os.time()
	for _, unix in { now, now + 86400 } do
		for _, id in ShopCatalog.dealsAt(unix) do
			local deal = ShopCatalog.deal(id)
			if deal ~= nil then
				table.insert(products, { ProductId = deal.ProductId, Of = id })
			end
		end
	end
	for _, product in products do
		local productId = product.ProductId
		if productId ~= 0 then
			local ok, info = pcall(function(): any
				return MarketplaceService:GetProductInfo(productId, Enum.InfoType.Product)
			end)
			local price = if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then info.PriceInRobux else nil
			if price ~= nil and prices[productId] ~= price then
				prices[productId] = price
				changed = true
			elseif not ok then
				log:Warn("GetProductInfo(%d) for %s failed: %s", productId, product.Of, tostring(info))
			end
		end
	end
	return changed
end
""")

e("""		KeyPrefix = DataConfig.KeyPrefix,
""",
"""		KeyPrefix = DataConfig.KeyPrefix,
		Shop = ShopCatalog, -- (Shop build) gem packs + daily deals
		-- (Shop build) Studio test purchases of product id 0 (live servers: never, id 0 stays "NoProduct")
		StudioTest = function(): boolean
			return RunService:IsStudio() and ShopCatalog.StudioTestPurchases == true
		end,
""")

e("""			task.wait(StoreConfig.PriceRefresh)
		end
	end))
end
""",
"""			task.wait(StoreConfig.PriceRefresh)
		end
	end))
	-- (Shop build) the UTC day turned: today's daily deals changed, so every loaded player's catalog again (prices first)
	maid:Add(task.spawn(function()
		local day = ShopCatalog.dayIndex(os.time())
		while running do
			task.wait(StoreConfig.DayCheck)
			local today = ShopCatalog.dayIndex(os.time())
			if running and today ~= day then
				day = today
				refreshPrices()
				local current = store
				for _, player in Players:GetPlayers() do
					if current ~= nil and DataService:IsLoaded(player) then
						current:SendCatalog(player)
					end
				end
			end
		end
	end))
end
""")

e("""		bridge:Invoke("StoreReset", { BundleId = "TestBundle", Inbox = true })
]]""",
"""		bridge:Invoke("StoreReset", { BundleId = "TestBundle", Inbox = true })
	(Shop build) gem packs and daily deals:
		bridge:Invoke("StoreSimulate", { Kind = "Pack", PackId = "Gems500" })       -- +500 gems through the real handler
		bridge:Invoke("StoreSimulate", { Kind = "Deal", DealId = "InkAK_Chalk" })   -- a deal's skin (default: today's first)
		bridge:Invoke("StoreReset", { Kind = "Pack" })                              -- gems back to 0
		bridge:Invoke("StoreReset", { Kind = "Deal", DealId = "InkAK_Chalk" })      -- that skin's copies (default: today's)
]]""")
json.dump(edits, open("edits/StoreService.json", "w"), ensure_ascii=False, indent=1)
print(len(edits), "StoreService edits")

c = []
c.append({"old": """	CatalogResendDelay: number,
""", "new": """	CatalogResendDelay: number,
	DayCheck: number, -- (Shop build)
"""})
c.append({"old": """	CatalogResendDelay = 6, -- StoreCatalog is sent again this long after the profile loaded (late listeners)
""", "new": """	CatalogResendDelay = 6, -- StoreCatalog is sent again this long after the profile loaded (late listeners)
	DayCheck = 15, -- (Shop build, 2026-11-04) seconds between looks at the UTC day (a new day re-sends every StoreCatalog)
"""})
json.dump(c, open("edits/StoreConfig.json", "w"), ensure_ascii=False, indent=1)
print(len(c), "StoreConfig edits")
