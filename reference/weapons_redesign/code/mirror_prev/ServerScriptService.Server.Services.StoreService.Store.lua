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
	Owner: weapon showroom stream B.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Arsenal = require(script.Parent.Parent.InventoryService.Arsenal)
local ProfileSchema = require(script.Parent.Parent.DataService.ProfileSchema)
local GiftInbox = require(script.Parent.GiftInbox)
local StoreConfig = require(script.Parent.StoreConfig)

type Bundle = BundleCatalog.Bundle
type Grant = Arsenal.Grant

export type Action = "Buy" | "Gift"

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
	Kind: Action,
	BundleId: string,
	ProductId: number,
	Until: number, -- clock time after which it no longer blocks requests
	RecipientUserId: number?,
}

type Answer = {
	Keys: { string },
	Serials: { [string]: number },
	Reason: string?,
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
}

export type Store = typeof(setmetatable({} :: StoreFields, Store))

-- Notify kinds (Shared/Types/Net).
Store.NotifyKinds = table.freeze({ Catalog = "StoreCatalog", Result = "StoreResult", Gift = "GiftReceived" })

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
	return { Bundles = bundles }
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

function Store._prompt(self: Store, player: Player, kind: Action, bundle: Bundle, productId: number, recipientId: number?): (boolean, string?)
	self._prompts[player] = {
		Kind = kind,
		BundleId = bundle.Id,
		ProductId = productId,
		Until = self._clock() + self._config.PromptTimeout,
		RecipientUserId = recipientId,
	}
	local ok, err = self._market.Prompt(player, productId)
	if not ok then
		self._prompts[player] = nil
		self:_warn("%s: prompting product %d (%s %s) failed: %s", player.Name, productId, kind, bundle.Id, tostring(err))
		return false, "PromptFailed"
	end
	self:_info("%s (%d): prompted %s of %s (product %d)", player.Name, player.UserId, kind, bundle.Id, productId)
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

-- Whether `recipientId` may get `bundle` as a gift: exists, does not own it. Yields (name lookup, saved profile).
function Store._checkRecipientAsync(self: Store, recipientId: number, bundle: Bundle): (boolean, string?)
	if recipientId == 0 or math.floor(recipientId) ~= recipientId then
		return false, "UnknownRecipient"
	end
	local present = self._getPlayer(recipientId)
	if present ~= nil then
		local data = self._data.GetData(present)
		if data ~= nil then
			if Store.ownsBundle(data, bundle, self._skins) then
				return false, "RecipientOwns"
			end
			return true, nil
		end
	elseif recipientId < 0 then
		return false, "UnknownRecipient" -- negative ids are Studio test players, who can only be gifted while present
	elseif self._nameOf(recipientId) == nil then
		return false, "UnknownRecipient"
	end
	local readable, saved = self:_savedProfileAsync(recipientId)
	if not readable then
		return false, "TryAgain"
	end
	if saved ~= nil and Store.ownsBundle(saved, bundle, self._skins) then
		return false, "RecipientOwns"
	end
	return true, nil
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
function Store._prepareGiftAsync(self: Store, player: Player, bundle: Bundle, recipientId: any): (boolean, string?)
	if type(recipientId) ~= "number" or recipientId ~= recipientId or math.floor(recipientId) ~= recipientId then
		return false, "NoRecipient"
	end
	if recipientId == player.UserId then
		return false, "SelfGift"
	end
	local found, why = self:_checkRecipientAsync(recipientId, bundle)
	if not found then
		return false, why
	end
	local expires = self._now() + self._config.PendingGiftSeconds
	local ok, problem = self._data.Update(player, function(profile)
		profile.PendingGift = { BundleId = bundle.Id, RecipientUserId = recipientId, Expires = expires }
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
		return false, "NoProduct"
	end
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
	if type(recipientId) ~= "number" then
		return false, "NoRecipient"
	end
	if recipientId == player.UserId then
		return false, "SelfGift"
	end
	local kept = Store.keptToken(data, bundle.Id)
	if kept ~= nil then
		-- a gift bought before and never delivered: send it now (already paid, so even off sale)
		local found, problem = self:_checkRecipientAsync(recipientId, bundle)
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
	if not self._catalog.isOnSale(bundle, self._now()) then
		return false, "NotOnSale"
	end
	if bundle.GiftProductId == 0 then
		return false, "NoProduct"
	end
	if #data.GiftTokens >= ProfileSchema.MaxGiftTokens then
		return false, "TooManyGifts"
	end
	local prepared, problem = self:_prepareGiftAsync(player, bundle, recipientId)
	if not prepared then
		return false, problem
	end
	return self:_prompt(player, "Gift", bundle, bundle.GiftProductId, recipientId)
end

--[[
	RequestStorePurchase (Net validated the shape). Yields: run it in its own thread. Prompts, or answers a
	refusal with StoreResult. Returns (true, "Prompted" | "Handled") or (false, reason).
]]
function Store.HandleRequestAsync(self: Store, player: Player, payload: any): (boolean, string?)
	local kind = if type(payload) == "table" then payload.Kind else nil
	if kind ~= "Buy" and kind ~= "Gift" then
		return false, "Malformed"
	end
	local action: Action = kind
	local bundleId = payload.BundleId
	local recipientId = payload.RecipientUserId
	local answer: { [string]: any } = {
		BundleId = if type(bundleId) == "string" then bundleId else nil,
		Action = action,
		Ok = false,
		RecipientUserId = if action == "Gift" and type(recipientId) == "number" then recipientId else nil,
	}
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
		return self:_requestGiftAsync(player, bundleId, recipientId)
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
	self:_result(player, {
		BundleId = prompt.BundleId,
		Action = prompt.Kind,
		Ok = false,
		Reason = "Cancelled",
		RecipientUserId = prompt.RecipientUserId,
	})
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

function Store._grantPurchaseAsync(self: Store, player: Player, bundle: Bundle, purchaseId: string, productId: number): Enum.ProductPurchaseDecision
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
	local ok, why, result = self._inventory:GrantCopiesAsync(player, Store.grantsFor(data, bundle, skins), function(profile): boolean
		asToken = false
		if Store.hasReceipt(profile, purchaseId) then
			return false
		end
		Store.addReceipt(profile, purchaseId)
		if Store.ownsBundle(profile, bundle, skins) and #profile.GiftTokens < ProfileSchema.MaxGiftTokens then
			-- owned meanwhile (a gift raced the prompt): the purchase becomes a gift to send
			asToken = true
			table.insert(profile.GiftTokens, { BundleId = bundle.Id, PurchaseId = purchaseId, At = now })
		end
		return true
	end)
	if not ok or result == nil then
		self:_warn("%s: purchase %s of %s not applied (%s); not processed", player.Name, purchaseId, bundle.Id, tostring(why))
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
	})
	self:SendCatalog(player)
	return GRANTED
end

function Store._grantGiftTokenAsync(self: Store, player: Player, bundle: Bundle, purchaseId: string, productId: number): Enum.ProductPurchaseDecision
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
		if #profile.GiftTokens >= ProfileSchema.MaxGiftTokens then
			full = true
			return
		end
		Store.addReceipt(profile, purchaseId)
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
		self:_error("%s: %d undelivered gift tokens: gift receipt %s not processed", player.Name, ProfileSchema.MaxGiftTokens, purchaseId)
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
		if kind == "Gift" then
			return self:_grantGiftTokenAsync(player, bundle, purchaseId, receipt.ProductId)
		end
		return self:_grantPurchaseAsync(player, bundle, purchaseId, receipt.ProductId)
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
		self:_error("receipt %s is for product %d, which no bundle sells; not processed", receipt.PurchaseId, receipt.ProductId)
		return NOT_YET
	end
	return self:ProcessReceiptFor(receipt, bundle, kind)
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
function Store._grantGiftAsync(self: Store, recipient: Player, bundle: Bundle, purchaseId: string, from: Sender): (boolean, string?)
	local receiptId = self._config.GiftReceiptPrefix .. purchaseId
	local data = self._data.GetData(recipient)
	if data == nil then
		return false, "NotLoaded"
	end
	if Store.hasReceipt(data, receiptId) then
		return true, nil -- delivered by an earlier attempt
	end
	if Store.ownsBundle(data, bundle, self._skins) then
		return false, "RecipientOwns"
	end
	local ok, why, result = self._inventory:GrantCopiesAsync(recipient, Store.grantsFor(data, bundle, self._skins), function(profile): boolean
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
	if result.Applied then
		self:_info("%s (%d): received %s from %s (receipt %s)", recipient.Name, recipient.UserId, bundle.Id, from.Name, purchaseId)
		self:_send(recipient, Store.NotifyKinds.Gift, {
			BundleId = bundle.Id,
			FromUserId = from.UserId,
			FromName = from.Name,
			Granted = result.Keys,
			Serials = result.Serials,
		})
		self:SendCatalog(recipient)
	end
	if not self._data.SaveAsync(recipient) then
		return false, "SaveFailed" -- the buyer keeps the token; the retry finds "gift:<id>" and only spends it
	end
	return true, nil
end

-- A gift for someone who is not loaded here: their GiftInbox. Yields. Returns (delivered, reason).
function Store._inboxGiftAsync(self: Store, recipientId: number, bundle: Bundle, purchaseId: string, from: Sender): (boolean, string?)
	local store = self._getStore()
	if store == nil then
		return false, "NoStore"
	end
	local ok, outcome = GiftInbox.addAsync(store, self:_inboxKey(recipientId), {
		PurchaseId = purchaseId,
		BundleId = bundle.Id,
		FromUserId = from.UserId,
		FromName = from.Name,
		At = self._now(),
	}, self:_inboxOptions(recipientId))
	if ok then
		self:_info("gift %s of %s for %d is waiting in their inbox (%s)", purchaseId, bundle.Id, recipientId, outcome)
		return true, nil
	end
	return false, if outcome == "Full" then "InboxFull" else "InboxFailed"
end

-- Delivers one token. Returns (delivered, reason, recipientId, bundleId).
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
	local bundle = self._catalog.get(bundleId)
	if bundle == nil or #Store.unknownSkins(bundle, self._skins) > 0 then
		return false, "Unavailable", recipientId, bundleId
	end
	local from: Sender = { UserId = buyer.UserId, Name = buyer.Name }
	local delivered, reason
	local recipient = self._getPlayer(recipientId)
	if recipient ~= nil and self._data.GetData(recipient) ~= nil then
		delivered, reason = self:_grantGiftAsync(recipient, bundle, purchaseId, from)
	else
		delivered, reason = self:_inboxGiftAsync(recipientId, bundle, purchaseId, from)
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
		self:_result(buyer, {
			BundleId = bundleId,
			Action = "Gift",
			Ok = delivered,
			Reason = if delivered then nil else "GiftKept",
			Detail = if delivered then nil else reason,
			RecipientUserId = recipientId,
		})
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
		local bundle = self._catalog.get(entry.BundleId)
		if bundle == nil or #Store.unknownSkins(bundle, skins) > 0 then
			self:_warn("%s: inbox gift %s names bundle %s, which this server cannot grant; kept", player.Name, entry.PurchaseId, entry.BundleId)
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
		local ok, _, result = self._inventory:GrantCopiesAsync(player, Store.grantsFor(data, bundle, skins), function(profile): boolean
			asToken = false
			if Store.hasReceipt(profile, receiptId) then
				outcome = "Present"
				return false
			end
			if Store.ownsBundle(profile, bundle, skins) then
				if #profile.GiftTokens >= ProfileSchema.MaxGiftTokens then
					outcome = "Full"
					return false
				end
				asToken = true -- they own it already: the gift becomes theirs to send on
				table.insert(profile.GiftTokens, { BundleId = bundle.Id, PurchaseId = entry.PurchaseId, At = now })
			end
			Store.addReceipt(profile, receiptId)
			outcome = "Applied"
			return true
		end)
		if ok and result ~= nil and (outcome == "Applied" or outcome == "Present") then
			table.insert(settled, entry.PurchaseId)
			if outcome == "Applied" then
				fresh += 1
				self:_info("%s (%d): claimed %s from %s (receipt %s)%s", player.Name, player.UserId, bundle.Id, entry.FromName, entry.PurchaseId, if asToken then " as a gift token" else "")
				self:_send(player, Store.NotifyKinds.Gift, {
					BundleId = bundle.Id,
					FromUserId = entry.FromUserId,
					FromName = entry.FromName,
					Granted = result.Keys,
					Serials = result.Serials,
					AsToken = if asToken then true else nil,
				})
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
	local bundleId = if type(options.BundleId) == "string" then options.BundleId else self._catalog.Order[1]
	local bundle = self._catalog.get(bundleId)
	if bundle == nil then
		return { Ok = false, Reason = "UnknownBundle", BundleId = bundleId }
	end
	local kind: Action = if options.Kind == "Gift" then "Gift" else "Buy"
	if kind == "Gift" and options.RecipientUserId ~= nil then
		local prepared, why = self:_prepareGiftAsync(player, bundle, options.RecipientUserId)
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
	Studio: removes the skin copies of `options.BundleId` (default every bundle) from the player's profile (never the
	base weapons), forgets their Receipts, GiftTokens and PendingGift and, with options.Inbox, empties their gift inbox.
	The global exists counts and serials are not rolled back. Loadouts wearing a removed skin are repaired by the
	caller (InventoryService:SyncUnlocks). Yields.
]]
function Store.ResetAsync(self: Store, player: Player, options: { [string]: any }): { [string]: any }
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
