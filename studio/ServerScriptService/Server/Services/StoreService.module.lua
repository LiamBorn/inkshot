--!strict
--[[
	StoreService — the Robux skin-bundle store (weapon showroom, 2026-10-08; PLAN §§9-10; decisions S1 Robux developer
	products, S3 gifts to anyone, S4 limited bundles with serials, S11 the bundle includes its weapon, S13 fixed
	contents): buy and gift requests, the game's ONE MarketplaceService.ProcessReceipt, gift tokens and gift inboxes,
	serials through InventoryService's numbering, sale windows, and the Notify answers StoreCatalog / StoreResult /
	GiftReceived. The logic is StoreService/Store (specs drive it with fakes); this module wires the live services in.

	Public API:
	  :ProcessReceipt(receiptInfo): Enum.ProductPurchaseDecision   -- MarketplaceService.ProcessReceipt calls it
	  :GetCatalog(player): { Bundles }                              -- the StoreCatalog Data this player gets
	  :DevCommand(command, options): any                            -- Studio only, through Bootstrap's DevBridge:
	      StoreSimulate { UserId?, BundleId?, Kind = "Buy" | "Gift", RecipientUserId?, PurchaseId? }
	          a fake receipt through the real receipt handler (works while the product ids are still 0)
	      StoreReset { UserId?, BundleId?, Inbox? }
	          removes the bundle skins, receipts, gift tokens and pending gift of the test profile
	Remotes: RequestStorePurchase (RequestSchemas validator; an unknown bundle is reported as "Store.Request"), Notify.
	Prices: MarketplaceService:GetProductInfoAsync(id, Product).PriceInRobux, cached, refreshed every StoreConfig.PriceRefresh
	seconds (product id 0 = not created yet: no price, requests refused with "NoProduct").
	Data: profile v5 Receipts / GiftTokens / PendingGift (DataService:Update), gift inboxes as keys of the profile store
	(StoreConfig; the one-DataStore rule), copies and serials through InventoryService:GrantCopiesAsync.
	(Shop build, shop-systems, 2026-11-04; reference/shop/build/systems/CHANGES.md) Gem packs and daily deals
	(Shared/Config/ShopCatalog) go through the same request, the same receipt handler and the same Notify kinds (see
	StoreService/Store's header): their prices are read with the bundles' (the packs, today's and tomorrow's deals), every
	loaded player's StoreCatalog is sent again when the UTC day turns (StoreConfig.DayCheck), and in Studio
	(RunService:IsStudio() with ShopCatalog.StudioTestPurchases) a request for a product id 0 runs a test receipt through
	the real handler (StoreResult Simulated = true). StoreSimulate / StoreReset take Kind "Pack" / "Deal" too.
	(Shop v2, shop2-server, 2026-11-11; reference/shop_v2/build/CONTRACT.md §4.7, record build/server/CHANGES.md) CRATES &
	BOOSTS bought with gems (RequestStorePurchase Kind "Offer"), coin packs and gem packs 4-5 (every pack is priced),
	gift products' prices, the new c2s remote RequestGiftCheck (Store:GiftCheck, Notify GiftCheck) and PolicyService
	(D36): GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted, read once per player before their first
	StoreCatalog (2 retries; a failure or a missing answer counts as restricted: fail closed) and cached until they leave.
	In Studio only, the ReplicatedStorage attribute ShopPolicyTest = "Restricted" | "Open" overrides it (any other value:
	the real answer). Restricted players see the crate offers off sale and are refused "Restricted".
	Owner: weapon showroom stream B (packs and daily deals: Shop build, shop-systems; Shop v2: shop2-server).
]]

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService") -- (Shop v2, D36)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local ShopCatalog = require(ReplicatedStorage.Shared.Config.ShopCatalog) -- (Shop build) gem packs + daily deals
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local PlayerUtil = require(ReplicatedStorage.Shared.Utilities.PlayerUtil)
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local DataService = require(script.Parent.DataService)
local DataConfig = require(script.Parent.DataService.DataConfig)
local InventoryService = require(script.Parent.InventoryService)
local SecurityService = require(script.Parent.SecurityService)
local Store = require(script.Store)
local StoreConfig = require(script.StoreConfig)

local log = Log.new("StoreService")

local StoreService = {
	Name = "StoreService",
	Dependencies = { "DataService", "InventoryService", "SecurityService" },
}

local store: Store.Store? = nil
local maid = Maid.new()
local running = false
local prices: { [number]: number } = {} -- product id -> PriceInRobux
local names: { [number]: { Name: string?, At: number } } = {} -- user names looked up for gifts (nil Name: no such user)
local namesCount = 0 -- (audit 2026-11-12, server_meta#28)
local NAME_MISS_SECONDS = 60 -- (audit 2026-11-12, server_meta#28) a failed name lookup is remembered this long
local NAME_CACHE_MAX = 500 -- (audit 2026-11-12, server_meta#28) the name cache starts over past this many entries
local stopped = false -- (audit 2026-11-12, server_meta#27) Stop ran: receipts go back to Roblox for the next server
local RECEIPT_START_WAIT = 10 -- (audit 2026-11-12, server_meta#27) s a receipt that arrives before Start waits for it
local POLICY_LATER = { 60, 300 } -- (audit 2026-11-12, server_meta#31) s before each background re-read after a failure
local GIFT_RETRY_SECONDS = 120 -- (audit 2026-11-12, server_meta#30) undelivered gifts are retried this often in a session
local policies: { [Player]: boolean } = {} -- (Shop v2, D36) paid random items restricted, per player (nil = not read yet)

-- (Shop v2) Studio's test override of PolicyService: ReplicatedStorage attribute ShopPolicyTest (never read live).
local POLICY_TEST_ATTRIBUTE = "ShopPolicyTest"
local POLICY_ATTEMPTS = 3 -- the first read + 2 retries

local function policyOverride(): boolean?
	if not RunService:IsStudio() then
		return nil
	end
	local value = ReplicatedStorage:GetAttribute(POLICY_TEST_ATTRIBUTE)
	if value == "Restricted" then
		return true
	elseif value == "Open" then
		return false
	end
	return nil
end

-- (Shop v2, D36) Reads and caches whether paid random items are restricted for `player`; a failure (after 2 retries) or an
-- answer without the field counts as restricted (fail closed). Yields.
-- (audit 2026-11-12, server_meta#31) Only a player still in the server is written (no entry is left behind by one who
-- left during the call), and after a failed read it is read again later in the background (POLICY_LATER); an answer
-- that opens the crates re-sends that player's catalog.
local function fetchPolicyAsync(player: Player, round: number?): boolean
	for attempt = 1, POLICY_ATTEMPTS do
		local ok, info = pcall(function(): any
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if ok and type(info) == "table" then
			local restricted = info.ArePaidRandomItemsRestricted ~= false
			if player.Parent ~= nil then
				policies[player] = restricted
			end
			return restricted
		end
		if attempt < POLICY_ATTEMPTS then
			task.wait(attempt)
		else
			log:Warn("PolicyService for %s failed (%s): crate offers stay off sale for them", player.Name, tostring(info))
		end
	end
	if player.Parent == nil then
		return true
	end
	policies[player] = true
	local nextRound = (round or 0) + 1
	local delay = POLICY_LATER[nextRound]
	if delay ~= nil then
		task.delay(delay, function()
			if player.Parent ~= nil and policies[player] == true and not fetchPolicyAsync(player, nextRound) then
				local current = store
				if current ~= nil and DataService:IsLoaded(player) then
					current:SendCatalog(player)
				end
			end
		end)
	end
	return true
end

-- (Shop v2, D36) Whether crates bought with gems are refused for `player`: Studio's override, else the cached answer (not
-- read yet: restricted).
local function restrictedFor(player: Player): boolean
	local override = policyOverride()
	if override ~= nil then
		return override
	end
	local known = policies[player]
	if known == nil then
		return true
	end
	return known
end

local function fireNotify(player: Player, payload: { Kind: string, Data: { [string]: any } })
	if player.Parent == nil then
		return
	end
	local ok, err = pcall(Net.Server.Fire, "Notify", player, payload)
	if not ok then
		log:Warn("Notify %s to %s failed: %s", payload.Kind, player.Name, tostring(err))
	end
end

-- The profile store DataService resolved (InkwaveProfiles; Studio: InkwaveProfiles_Studio or the Studio mock).
-- DataService keeps the global exists record in that same store (ItemExists:GetStore()); nil until it is chosen.
local function profileStore(): any
	local exists = DataService:GetItemExists()
	if exists == nil then
		return nil
	end
	return (exists :: any):GetStore()
end

-- A user's name (gift recipients outside this server), nil when there is no such user. Yields; successes are cached.
-- (audit 2026-11-12, server_meta#28) a failed lookup is remembered NAME_MISS_SECONDS; the cache starts over at
-- NAME_CACHE_MAX entries.
local function nameOf(userId: number): string?
	local cached = names[userId]
	if cached ~= nil and os.clock() - cached.At < (if cached.Name ~= nil then StoreConfig.NameCacheSeconds else NAME_MISS_SECONDS) then
		return cached.Name
	end
	local ok, name = pcall(function(): string
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local found: string? = if ok and type(name) == "string" and name ~= "" then name else nil
	if names[userId] == nil then
		if namesCount >= NAME_CACHE_MAX then
			table.clear(names)
			namesCount = 0
		end
		namesCount += 1
	end
	names[userId] = { Name = found, At = os.clock() }
	return found
end

-- Reads every bundle product's price and (Shop build) every gem pack's and today's / tomorrow's daily deals' (so the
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
	for _, id in ShopCatalog.AllPackOrder do -- (Shop v2) every gem and coin pack, and their gift products
		local pack = ShopCatalog.pack(id)
		if pack ~= nil then
			table.insert(products, { ProductId = pack.ProductId, Of = id })
			table.insert(products, { ProductId = pack.GiftProductId, Of = id .. " (gift)" })
		end
	end
	for tier, productId in ShopCatalog.DealGiftProducts do -- (Shop v2) one gift product per deal rarity tier
		table.insert(products, { ProductId = productId, Of = tier .. " deals (gift)" })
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
				return MarketplaceService:GetProductInfoAsync(productId, Enum.InfoType.Product) -- (audit 2026-11-13, round 5: server_meta#53)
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

function StoreService:Init()
	local current = Store.new({
		Data = {
			GetData = function(player: Player): any
				return DataService:GetProfileData(player)
			end,
			Update = function(player: Player, mutator: (profile: any) -> ()): (boolean, string?)
				return DataService:Update(player, mutator)
			end,
			SaveAsync = function(player: Player): boolean
				return DataService:SaveAsync(player)
			end,
			IsSaved = function(player: Player): boolean
				local info = DataService:GetProfileInfo(player)
				return info ~= nil and info.SavedRevision >= info.Revision
			end,
			CanPersist = function(player: Player): boolean
				local info = DataService:GetProfileInfo(player)
				return info ~= nil and not info.ReadOnly and not info.Temporary
			end,
			RequestSave = function(player: Player)
				DataService:RequestSave(player)
			end,
		},
		Inventory = {
			GrantCopiesAsync = function(_self: any, player: Player, grants: { any }, apply: ((profile: any) -> boolean)?): (boolean, string?, any)
				return InventoryService:GrantCopiesAsync(player, grants, apply)
			end,
		},
		Market = {
			Prompt = function(player: Player, productId: number): (boolean, string?)
				local ok, err = pcall(function()
					MarketplaceService:PromptProductPurchase(player, productId)
				end)
				return ok, if ok then nil else tostring(err)
			end,
			PriceOf = function(productId: number): number?
				return prices[productId]
			end,
		},
		GetStore = profileStore,
		GetPlayer = function(userId: number): Player?
			return Players:GetPlayerByUserId(userId)
		end,
		NameOf = nameOf,
		Notify = fireNotify,
		Report = function(player: Player, category: string, severity: string, detail: string?)
			SecurityService:ReportViolation(player, category, severity :: any, detail)
		end,
		KeyPrefix = DataConfig.KeyPrefix,
		Shop = ShopCatalog, -- (Shop build) gem packs + daily deals
		-- (Shop build) Studio test purchases of product id 0 (live servers: never, id 0 stays "NoProduct")
		StudioTest = function(): boolean
			return RunService:IsStudio() and ShopCatalog.StudioTestPurchases == true
		end,
		Policy = restrictedFor, -- (Shop v2, D36)
		GetPlayers = function(): { Player } -- (Shop v2) GiftCheck
			return Players:GetPlayers()
		end,
		NewId = function(): string
			return HttpService:GenerateGUID(false)
		end,
		Log = log,
	})
	store = current

	Net.Server.SetValidator("RequestStorePurchase", RequestSchemas.Validators.RequestStorePurchase)
	maid:Add(Net.Server.On("RequestStorePurchase", function(player: Player, payload: any)
		-- Requests yield (name lookups, saved profiles, the prompt): never inside Net's dispatch.
		task.spawn(function()
			current:HandleRequestAsync(player, payload)
		end)
	end))
	-- (Shop v2) the gift picker's OWNED rows: read-only, no yield
	Net.Server.SetValidator("RequestGiftCheck", RequestSchemas.Validators.RequestGiftCheck)
	maid:Add(Net.Server.On("RequestGiftCheck", function(player: Player, payload: any)
		local ok, err = pcall(function()
			current:GiftCheck(player, payload)
		end)
		if not ok then
			log:Warn("GiftCheck for %s failed: %s", player.Name, tostring(err))
		end
	end))

	-- The game's ONE receipt handler: nothing else may set MarketplaceService.ProcessReceipt.
	MarketplaceService.ProcessReceipt = function(receiptInfo: any): Enum.ProductPurchaseDecision
		return StoreService:ProcessReceipt(receiptInfo)
	end
	maid:Add(MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, productId: number, purchased: boolean)
		local player = Players:GetPlayerByUserId(userId)
		if player ~= nil then
			current:OnPromptFinished(player, productId, purchased == true)
		end
	end))
	maid:Add(DataService.ProfileLoaded:Connect(function(player: Player)
		task.spawn(function()
			fetchPolicyAsync(player) -- (Shop v2, D36) before the first StoreCatalog (its Policy and crate offers)
			current:OnProfileLoadedAsync(player)
		end)
	end))
	maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)
		current:Forget(player)
		policies[player] = nil -- (Shop v2)
	end))
end

function StoreService:Start()
	running = true
	-- (audit 2026-11-12, server_meta#30) a gift whose delivery failed is retried in the session too, not only at the
	-- buyer's next join (RetryTokensAsync is quiet, and a token being delivered is skipped)
	maid:Add(task.spawn(function()
		while running do
			task.wait(GIFT_RETRY_SECONDS)
			local current = store
			if running and current ~= nil then
				for _, player in Players:GetPlayers() do
					if DataService:IsLoaded(player) then
						local ok, err = pcall(current.RetryTokensAsync, current, player)
						if not ok then
							log:Warn("gift retry for %s failed: %s", player.Name, tostring(err))
						end
					end
				end
			end
		end
	end))
	maid:Add(task.spawn(function()
		while running do
			if refreshPrices() then
				-- the first prices, or a price change: every loaded player's buttons
				local current = store
				for _, player in Players:GetPlayers() do
					if current ~= nil and DataService:IsLoaded(player) then
						current:SendCatalog(player)
					end
				end
			end
			task.wait(StoreConfig.PriceRefresh)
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

function StoreService:Stop()
	running = false -- receipts arriving during shutdown are left for the next server (NotProcessedYet)
	stopped = true -- (audit 2026-11-12, server_meta#27)
	maid:Cleanup()
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

-- MarketplaceService.ProcessReceipt. Never raises; NotProcessedYet before Start and after Stop.
function StoreService:ProcessReceipt(receiptInfo: any): Enum.ProductPurchaseDecision
	local current = store
	-- (audit 2026-11-12, server_meta#27) a receipt that arrives between Init and Start waits for Start (RECEIPT_START_WAIT s
	-- at most) instead of going back to Roblox until the player's next join
	if current ~= nil and not running and not stopped then
		local deadline = os.clock() + RECEIPT_START_WAIT
		while not running and not stopped and os.clock() < deadline do
			task.wait(0.25)
		end
	end
	if current == nil or not running then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return current:ProcessReceipt(receiptInfo)
end

-- What every bundle looks like to `player` (the StoreCatalog Notify Data).
function StoreService:GetCatalog(player: Player): { Bundles: { [string]: { [string]: any } } }
	local current = store
	if current == nil then
		return { Bundles = {} }
	end
	return current:CatalogFor(player)
end

--[[
	Studio-only test commands (Bootstrap's DevBridge forwards them; the player is options.UserId or the first one):
		local bridge = game.ServerScriptService.Server.DevBridge
		bridge:Invoke("StoreSimulate", { BundleId = "TestBundle", Kind = "Buy" })
		bridge:Invoke("StoreSimulate", { BundleId = "TestBundle", Kind = "Buy", PurchaseId = "<same id>" })  -- a replay
		bridge:Invoke("StoreSimulate", { BundleId = "TestBundle", Kind = "Gift", RecipientUserId = -2 })      -- Player2
		bridge:Invoke("StoreReset", { BundleId = "TestBundle", Inbox = true })
	(Shop build) gem packs and daily deals:
		bridge:Invoke("StoreSimulate", { Kind = "Pack", PackId = "Gems500" })       -- +500 gems through the real handler
		bridge:Invoke("StoreSimulate", { Kind = "Deal", DealId = "InkAK_Chalk" })   -- a deal's skin (default: today's first)
		bridge:Invoke("StoreReset", { Kind = "Pack" })                              -- gems back to 0
		bridge:Invoke("StoreReset", { Kind = "Deal", DealId = "InkAK_Chalk" })      -- that skin's copies (default: today's)
	(Shop v2) coin packs and gem packs 4-5 are packs; gifts of deals and packs:
		bridge:Invoke("StoreSimulate", { Kind = "Pack", PackId = "Coins12000" })    -- +12,000 coins through the real handler
		bridge:Invoke("StoreSimulate", { Kind = "Gift", DealId = "InkAK_Chalk", RecipientUserId = -2 })  -- to Player2
		bridge:Invoke("StoreSimulate", { Kind = "Gift", PackId = "Gems500" })      -- no recipient: kept as a gift token
]]
function StoreService:DevCommand(command: string, options: any): any
	if not RunService:IsStudio() then
		error("StoreService:DevCommand is Studio-only", 2)
	end
	local current = store
	if current == nil then
		error("StoreService:DevCommand: StoreService is not initialised", 2)
	end
	local opts: { [string]: any } = if type(options) == "table" then options else {}
	local player = if type(opts.UserId) == "number" then Players:GetPlayerByUserId(opts.UserId) else Players:GetPlayers()[1]
	if player == nil then
		return { Ok = false, Reason = "NoPlayer" }
	end
	if not DataService:IsLoaded(player) then
		return { Ok = false, Reason = "NotLoaded" }
	end
	if command == "StoreSimulate" then
		return current:SimulateAsync(player, opts)
	elseif command == "StoreReset" then
		local result = current:ResetAsync(player, opts)
		InventoryService:SyncUnlocks(player) -- loadouts that wore a removed skin go back to the default skin
		return result
	end
	error("StoreService:DevCommand: unknown command " .. tostring(command), 2)
end

return StoreService
