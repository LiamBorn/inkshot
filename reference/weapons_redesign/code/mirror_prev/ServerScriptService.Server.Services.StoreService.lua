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
	Prices: MarketplaceService:GetProductInfo(id, Product).PriceInRobux, cached, refreshed every StoreConfig.PriceRefresh
	seconds (product id 0 = not created yet: no price, requests refused with "NoProduct").
	Data: profile v5 Receipts / GiftTokens / PendingGift (DataService:Update), gift inboxes as keys of the profile store
	(StoreConfig; the one-DataStore rule), copies and serials through InventoryService:GrantCopiesAsync.
	Owner: weapon showroom stream B.
]]

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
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
local names: { [number]: { Name: string, At: number } } = {} -- user names looked up for gifts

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
local function nameOf(userId: number): string?
	local cached = names[userId]
	if cached ~= nil and os.clock() - cached.At < StoreConfig.NameCacheSeconds then
		return cached.Name
	end
	local ok, name = pcall(function(): string
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and type(name) == "string" and name ~= "" then
		names[userId] = { Name = name, At = os.clock() }
		return name
	end
	return nil
end

-- Reads every bundle product's price. Yields. Returns whether a price changed.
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
			current:OnProfileLoadedAsync(player)
		end)
	end))
	maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)
		current:Forget(player)
	end))
end

function StoreService:Start()
	running = true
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
end

function StoreService:Stop()
	running = false -- receipts arriving during shutdown are left for the next server (NotProcessedYet)
	maid:Cleanup()
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

-- MarketplaceService.ProcessReceipt. Never raises; NotProcessedYet before Start and after Stop.
function StoreService:ProcessReceipt(receiptInfo: any): Enum.ProductPurchaseDecision
	local current = store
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
