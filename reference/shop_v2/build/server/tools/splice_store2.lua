local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.ServerScriptService.Server.Services.StoreService.Store
local src = m.Source
if #src ~= 85041 or sum(src) ~= 4131596158 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ [====[			outcome = "Failed"
			record(profile, entry.Gems)
		end)]====], [====[			outcome = "Failed"
			if isCoins then
				recordCoins(profile, entry.Coins)
			else
				record(profile, entry.Gems)
			end
		end)]====] },
{ [====[	end
	if gems > 0 then
		fields.Gems = gems
	end
	fields.Balance = balance
	fields.Simulated = if self._simulated[purchaseId] then true else nil]====], [====[	end
	if isCoins then
		fields.Coins = coins -- (Shop v2) a coin pack answers in coins
		fields.CoinBalance = coinBalance
	else
		if gems > 0 then
			fields.Gems = gems
		end
		fields.Balance = balance
	end
	fields.Simulated = if self._simulated[purchaseId] then true else nil]====] },
{ [====[		purchaseId,
		if kind == "Pack" then string.format("%d gems", gems)
			elseif answer.Reason == "Refunded" then string.format("owned already, %d gems instead", gems)]====], [====[		purchaseId,
		if isCoins then string.format("%d coins", coins)
			elseif kind == "Pack" then string.format("%d gems", gems)
			elseif answer.Reason == "Refunded" then string.format("owned already, %d gems instead", gems)]====] },
{ [====[		Gems = if data ~= nil then Gems.get(data) else 0,
		Owned = if kind == "Deal" then (data ~= nil and Store.ownsDeal(data, entry, self._skins)) else nil,]====], [====[		Gems = if data ~= nil then Gems.get(data) else 0,
		Coins = if data ~= nil then data.Currency else 0, -- (Shop v2) coin packs
		Owned = if kind == "Deal" then (data ~= nil and Store.ownsDeal(data, entry, self._skins)) else nil,]====] },
{ [====[------------------------------------------------------------------------------------------------
-- Gift delivery and inboxes]====], [====[------------------------------------------------------------------------------------------------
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
		return self:_grantItemGiftTokenAsync(player, purchaseId, receipt.ProductId, item, tier)
	end)
	if not ran then
		self:_error("gift receipt %s failed: %s", tostring(receipt.PurchaseId), tostring(decision))
		return NOT_YET
	end
	return decision
end

function Store._grantItemGiftTokenAsync(self: Store, player: Player, purchaseId: string, productId: number, item: GiftItem?, tier: string?): Enum.ProductPurchaseDecision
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
		if #profile.GiftTokens >= ProfileSchema.MaxGiftTokens then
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
		outcome = "Applied"
	end)
	if not ok then
		self:_warn("%s: gift token %s not applied (%s); not processed", player.Name, purchaseId, tostring(why))
		return NOT_YET
	end
	if outcome == "Full" then
		self:_error("%s: %d undelivered gift tokens: gift receipt %s not processed", player.Name, ProfileSchema.MaxGiftTokens, purchaseId)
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
-- Gift delivery and inboxes]====] },
{ [====[-- A gift to a recipient loaded in this server. Yields. Returns (delivered, reason).
function Store._grantGiftAsync(self: Store, recipient: Player, bundle: Bundle, purchaseId: string, from: Sender): (boolean, string?)
	local receiptId = self._config.GiftReceiptPrefix .. purchaseId]====], [====[-- A gift to a recipient loaded in this server. Yields. Returns (delivered, reason).
-- (Shop v2) `item` is a bundle (its copies), a deal (its skin + the base gun when missing) or a pack (its gems / coins,
-- added in the update that records the receipt); GiftReceived adds Kind and Id (BundleId only for bundles).
function Store._grantGiftAsync(self: Store, recipient: Player, item: GiftItem, purchaseId: string, from: Sender): (boolean, string?)
	local receiptId = self._config.GiftReceiptPrefix .. purchaseId]====] },
{ [====[	end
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
		self:SendCatalog(recipient)]====], [====[	end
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
		self:SendCatalog(recipient)]====] },
{ [====[-- A gift for someone who is not loaded here: their GiftInbox. Yields. Returns (delivered, reason).
function Store._inboxGiftAsync(self: Store, recipientId: number, bundle: Bundle, purchaseId: string, from: Sender): (boolean, string?)
	local store = self._getStore()]====], [====[-- A gift for someone who is not loaded here: their GiftInbox. Yields. Returns (delivered, reason).
-- (Shop v2) The entry adds Kind and Id; BundleId holds the item's ref, so an 11-05 server keeps a deal / pack entry.
function Store._inboxGiftAsync(self: Store, recipientId: number, item: GiftItem, purchaseId: string, from: Sender): (boolean, string?)
	local store = self._getStore()]====] },
{ [====[		PurchaseId = purchaseId,
		BundleId = bundle.Id,
		FromUserId = from.UserId,]====], [====[		PurchaseId = purchaseId,
		Kind = item.Kind,
		Id = item.Id,
		BundleId = item.Ref,
		FromUserId = from.UserId,]====] },
{ [====[	if ok then
		self:_info("gift %s of %s for %d is waiting in their inbox (%s)", purchaseId, bundle.Id, recipientId, outcome)
		return true, nil]====], [====[	if ok then
		self:_info("gift %s of %s for %d is waiting in their inbox (%s)", purchaseId, item.Ref, recipientId, outcome)
		return true, nil]====] },
{ [====[

-- Delivers one token. Returns (delivered, reason, recipientId, bundleId).
function Store._deliver(self: Store, buyer: Player, purchaseId: string): (boolean, string?, number?, string?)]====], [====[

-- Delivers one token. Returns (delivered, reason, recipientId, ref): the token's BundleId (Shop v2: a gift ref).
function Store._deliver(self: Store, buyer: Player, purchaseId: string): (boolean, string?, number?, string?)]====] },
{ [====[	end
	local bundle = self._catalog.get(bundleId)
	if bundle == nil or #Store.unknownSkins(bundle, self._skins) > 0 then
		return false, "Unavailable", recipientId, bundleId]====], [====[	end
	local item = self:_giftItemOfRef(bundleId) -- (Shop v2) a bundle, deal or pack
	if item == nil then
		return false, "Unavailable", recipientId, bundleId]====] },
{ [====[	if recipient ~= nil and self._data.GetData(recipient) ~= nil then
		delivered, reason = self:_grantGiftAsync(recipient, bundle, purchaseId, from)
	else
		delivered, reason = self:_inboxGiftAsync(recipientId, bundle, purchaseId, from)
	end]====], [====[	if recipient ~= nil and self._data.GetData(recipient) ~= nil then
		delivered, reason = self:_grantGiftAsync(recipient, item, purchaseId, from)
	else
		delivered, reason = self:_inboxGiftAsync(recipientId, item, purchaseId, from)
	end]====] },
{ [====[		end
		self:_result(buyer, {
			BundleId = bundleId,]====], [====[		end
		local answer: { [string]: any } = {
			BundleId = bundleId,]====] },
{ [====[			RecipientUserId = recipientId,
		})
	end]====], [====[			RecipientUserId = recipientId,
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
	end]====] },
{ [====[	for _, entry in entries do
		local bundle = self._catalog.get(entry.BundleId)
		if bundle == nil or #Store.unknownSkins(bundle, skins) > 0 then
			self:_warn("%s: inbox gift %s names bundle %s, which this server cannot grant; kept", player.Name, entry.PurchaseId, entry.BundleId)
			continue]====], [====[	for _, entry in entries do
		-- (Shop v2) an entry names its gift by Kind / Id, or (11-05 entries) by BundleId alone: a bundle
		local item = if entry.Kind ~= nil then self:_giftItemOf(entry.Kind, entry.Id) else self:_giftItemOfRef(entry.BundleId)
		if item == nil then
			self:_warn("%s: inbox gift %s names %s, which this server cannot grant; kept", player.Name, entry.PurchaseId, tostring(entry.BundleId))
			continue]====] },
{ [====[		local asToken = false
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
			table.insert(settled, entry.PurchaseId)]====], [====[		local asToken = false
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
			table.insert(settled, entry.PurchaseId)]====] },
{ [====[				fresh += 1
				self:_info("%s (%d): claimed %s from %s (receipt %s)%s", player.Name, player.UserId, bundle.Id, entry.FromName, entry.PurchaseId, if asToken then " as a gift token" else "")
				self:_send(player, Store.NotifyKinds.Gift, {
					BundleId = bundle.Id,
					FromUserId = entry.FromUserId,
					FromName = entry.FromName,
					Granted = result.Keys,
					Serials = result.Serials,
					AsToken = if asToken then true else nil,
				})
			end]====], [====[				fresh += 1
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
			end]====] },
{ [====[	end
	local bundleId = if type(options.BundleId) == "string" then options.BundleId else self._catalog.Order[1]]====], [====[	end
	if options.Kind == "Gift" and (options.DealId ~= nil or options.PackId ~= nil) then
		return self:_simulateItemGiftAsync(player, options) -- (Shop v2) a deal / pack gift
	end
	local bundleId = if type(options.BundleId) == "string" then options.BundleId else self._catalog.Order[1]]====] },
{ [====[	if kind == "Gift" and options.RecipientUserId ~= nil then
		local prepared, why = self:_prepareGiftAsync(player, bundle, options.RecipientUserId)
		if not prepared then]====], [====[	if kind == "Gift" and options.RecipientUserId ~= nil then
		local item: GiftItem = { Kind = "Bundle", Id = bundle.Id, Ref = bundle.Id, Entry = bundle }
		local prepared, why = self:_prepareGiftAsync(player, item, options.RecipientUserId)
		if not prepared then]====] },
{ [====[		Receipts = if data ~= nil then #data.Receipts else 0,
	}
end
]====], [====[		Receipts = if data ~= nil then #data.Receipts else 0,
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
]====] },
}
for i, pair in H do
	local a, b = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 100881 or sum(src) ~= 2443086012 then return "after mismatch " .. #src .. " " .. sum(src) end
if not loadstring(src) then return "compile error" end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
return m.Name .. " " .. #m.Source .. " " .. sum(m.Source)
