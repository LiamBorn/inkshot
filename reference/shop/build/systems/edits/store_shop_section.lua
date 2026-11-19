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
function Store._grantShopAsync(self: Store, player: Player, kind: ShopKind, entry: any, purchaseId: string, productId: number): Enum.ProductPurchaseDecision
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
		gems = amount
		balance = Gems.get(profile)
		outcome = "Applied"
		return true
	end
	local fields: { [string]: any } = { Ok = true }
	if kind == "Pack" then
		local ok, why = self._data.Update(player, function(profile)
			outcome = "Failed"
			record(profile, entry.Gems)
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
	if gems > 0 then
		fields.Gems = gems
	end
	fields.Balance = balance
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
		if kind == "Pack" then string.format("%d gems", gems)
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
		return self:_grantShopAsync(player, kind, entry, purchaseId, receipt.ProductId)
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

