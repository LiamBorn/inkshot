-- audit-server rollback part 11 of 17 (2026-11-12): stores reverse jobs only, changes no script
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
if holder == nil then
	holder = Instance.new("Folder")
	holder.Name = "AuditServerRollback"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local part = holder:FindFirstChild("Part11") or Instance.new("StringValue")
part.Name = "Part11"
part.Archivable = false
part.Value = [======[
return {
{ "ServerScriptService.Server.Services.StoreService.Store", 3574222327, 2443086012, {
	{ [==[⇥⇥table.insert(profile.GiftTokens, { BundleId = current.Ref, PurchaseId = purchaseId, At = now, RecipientUserId = recipient })
⇥⇥Store.logPurchase(profile, { At = now, PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = "Gift", Id = current.Ref, Grant = "GiftToken" }) -- (audit 2026-11-13, decision 1)
]==], [==[⇥⇥table.insert(profile.GiftTokens, { BundleId = current.Ref, PurchaseId = purchaseId, At = now, RecipientUserId = recipient })
]==] },
	{ [==[⇥⇥⇥balance = Gems.get(profile)
⇥⇥⇥Store.logPurchase(profile, { At = now, PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = "Gift", Id = "Tier:" .. tostring(tier), Grant = "Refund:" .. tostring(refund) }) -- (audit 2026-11-13, decision 1)
⇥⇥⇥outcome = "Refunded"
]==], [==[⇥⇥⇥balance = Gems.get(profile)
⇥⇥⇥outcome = "Refunded"
]==] },
	{ [==[-- (audit 2026-11-13, decision 1) `robux` = the receipt's CurrencySpent, for the buyer's PurchaseLog row
function Store._grantItemGiftTokenAsync(self: Store, player: Player, purchaseId: string, productId: number, item: GiftItem?, tier: string?, robux: number?): Enum.ProductPurchaseDecision
]==], [==[function Store._grantItemGiftTokenAsync(self: Store, player: Player, purchaseId: string, productId: number, item: GiftItem?, tier: string?): Enum.ProductPurchaseDecision
]==] },
	{ [==[⇥⇥return self:_grantItemGiftTokenAsync(player, purchaseId, receipt.ProductId, item, tier, receipt.CurrencySpent) -- (audit 2026-11-13, decision 1) + Robux spent
]==], [==[⇥⇥return self:_grantItemGiftTokenAsync(player, purchaseId, receipt.ProductId, item, tier)
]==] },
	{ [==[⇥⇥return self:_grantShopAsync(player, kind, entry, purchaseId, receipt.ProductId, receipt.CurrencySpent) -- (audit 2026-11-13, decision 1) + Robux spent
]==], [==[⇥⇥return self:_grantShopAsync(player, kind, entry, purchaseId, receipt.ProductId)
]==] },
	{ [==[⇥⇥Store.addReceipt(profile, purchaseId)
⇥⇥-- (audit 2026-11-13, decision 1) a gem pack's gems; a deal's skin, or its RefundGems when it was owned meanwhile (amount > 0)
⇥⇥local grant = if kind == "Pack" then "Gems:" .. tostring(amount) elseif amount > 0 then "Refund:" .. tostring(amount) else entry.SkinId or entry.Id
⇥⇥Store.logPurchase(profile, { At = self._now(), PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = kind, Id = entry.Id, Grant = grant })
⇥⇥gems = amount
]==], [==[⇥⇥Store.addReceipt(profile, purchaseId)
⇥⇥gems = amount
]==] },
	{ [==[⇥⇥Store.addReceipt(profile, purchaseId)
⇥⇥Store.logPurchase(profile, { At = self._now(), PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = kind, Id = entry.Id, Grant = "Coins:" .. tostring(amount) }) -- (audit 2026-11-13, decision 1)
⇥⇥coins = amount
]==], [==[⇥⇥Store.addReceipt(profile, purchaseId)
⇥⇥coins = amount
]==] },
	{ [==[-- (audit 2026-11-13, decision 1) `robux` = the receipt's CurrencySpent, for the buyer's PurchaseLog row
function Store._grantShopAsync(self: Store, player: Player, kind: ShopKind, entry: any, purchaseId: string, productId: number, robux: number?): Enum.ProductPurchaseDecision
]==], [==[function Store._grantShopAsync(self: Store, player: Player, kind: ShopKind, entry: any, purchaseId: string, productId: number): Enum.ProductPurchaseDecision
]==] },
	{ [==[⇥⇥-- (audit 2026-11-13, decision 1) + the Robux spent (receipt.CurrencySpent), for the buyer's PurchaseLog
⇥⇥if kind == "Gift" then
⇥⇥⇥return self:_grantGiftTokenAsync(player, bundle, purchaseId, receipt.ProductId, receipt.CurrencySpent)
⇥⇥end
⇥⇥return self:_grantPurchaseAsync(player, bundle, purchaseId, receipt.ProductId, receipt.CurrencySpent)
]==], [==[⇥⇥if kind == "Gift" then
⇥⇥⇥return self:_grantGiftTokenAsync(player, bundle, purchaseId, receipt.ProductId)
⇥⇥end
⇥⇥return self:_grantPurchaseAsync(player, bundle, purchaseId, receipt.ProductId)
]==] },
	{ [==[⇥⇥Store.addReceipt(profile, purchaseId)
⇥⇥Store.logPurchase(profile, { At = now, PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = "Gift", Id = bundle.Id, Grant = "GiftToken" }) -- (audit 2026-11-13, decision 1)
⇥⇥local recipient: number? = nil
]==], [==[⇥⇥Store.addReceipt(profile, purchaseId)
⇥⇥local recipient: number? = nil
]==] },
	{ [==[-- (audit 2026-11-13, decision 1) `robux` = the receipt's CurrencySpent, for the buyer's PurchaseLog row
function Store._grantGiftTokenAsync(self: Store, player: Player, bundle: Bundle, purchaseId: string, productId: number, robux: number?): Enum.ProductPurchaseDecision
]==], [==[function Store._grantGiftTokenAsync(self: Store, player: Player, bundle: Bundle, purchaseId: string, productId: number): Enum.ProductPurchaseDecision
]==] },
	{ [==[⇥⇥Store.addReceipt(profile, purchaseId)
⇥⇥local grant = if asToken then "GiftToken" else bundle.Id -- (audit 2026-11-13, decision 1) the bundle, or the token it became
⇥⇥Store.logPurchase(profile, { At = now, PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = "Buy", Id = bundle.Id, Grant = grant })
⇥⇥return true
]==], [==[⇥⇥Store.addReceipt(profile, purchaseId)
⇥⇥return true
]==] },
	{ [==[-- (audit 2026-11-13, decision 1) `robux` = the receipt's CurrencySpent, for the buyer's PurchaseLog row
function Store._grantPurchaseAsync(self: Store, player: Player, bundle: Bundle, purchaseId: string, productId: number, robux: number?): Enum.ProductPurchaseDecision
]==], [==[function Store._grantPurchaseAsync(self: Store, player: Player, bundle: Bundle, purchaseId: string, productId: number): Enum.ProductPurchaseDecision
]==] },
	{ [==[⇥while #receipts > ProfileSchema.MaxReceipts do
⇥⇥table.remove(receipts, 1)
⇥end
end

-- (audit 2026-11-13, decision 1, server_meta#5) Logs one Robux purchase in the BUYER's PurchaseLog (server-only, profile v14):
-- row = { At, PurchaseId, ProductId, Robux (the receipt's CurrencySpent), Kind, Id, Grant }; the newest
-- ProfileSchema.MaxPurchaseLog are kept, like the receipts. Call it in the update that records the buyer's receipt (never
-- for a recipient's "gift:" receipt). Numbers are made whole (a bad one 0) and text is cut to
-- ProfileSchema.PurchaseLogTextLength ("?" when empty), so a row always passes ProfileSchema.validate: the log can never
-- fail the grant it records.
function Store.logPurchase(profile: any, row: { [string]: any })
⇥local function whole(value: any): number
⇥⇥return if type(value) == "number" and value >= 0 and value < math.huge then math.floor(value) else 0
⇥end
⇥local function text(value: any): string
⇥⇥local cut = if value == nil then "" else string.sub(tostring(value), 1, ProfileSchema.PurchaseLogTextLength)
⇥⇥return if cut == "" then "?" else cut
⇥end
⇥if type(profile.PurchaseLog) ~= "table" then
⇥⇥profile.PurchaseLog = {}
⇥end
⇥local log: { any } = profile.PurchaseLog
⇥table.insert(log, {
⇥⇥At = whole(row.At),
⇥⇥PurchaseId = row.PurchaseId,
⇥⇥ProductId = whole(row.ProductId),
⇥⇥Robux = whole(row.Robux),
⇥⇥Kind = text(row.Kind),
⇥⇥Id = text(row.Id),
⇥⇥Grant = text(row.Grant),
⇥})
⇥while #log > ProfileSchema.MaxPurchaseLog do
⇥⇥table.remove(log, 1)
⇥end
end
]==], [==[⇥while #receipts > ProfileSchema.MaxReceipts do
⇥⇥table.remove(receipts, 1)
⇥end
end
]==] },
	{ [==[function Store.Forget(self: Store, player: Player)
⇥self._prompts[player] = nil
⇥self._requesting[player] = nil
⇥self._claiming[player] = nil
⇥self._lookups[player] = nil -- (audit 2026-11-12)
end
]==], [==[function Store.Forget(self: Store, player: Player)
⇥self._prompts[player] = nil
⇥self._requesting[player] = nil
⇥self._claiming[player] = nil
end
]==] },
	{ [==[⇥Gems.add(profile, pack.Gems)
⇥return pack.Gems
end

-- (audit 2026-11-12, server_meta#29) Whether a pack's coins / gems would take `profile` past its balance cap (CurrencyMax /
-- Gems.Max), so the grant would be clamped: such a pack is refused before its prompt.
function Store.packOverCap(profile: any, pack: any): boolean
⇥if pack.Currency == "Coins" then
⇥⇥local before = if type(profile.Currency) == "number" and profile.Currency == profile.Currency then profile.Currency else 0
⇥⇥return before + pack.Coins > ProgressionConfig.CurrencyMax
⇥end
⇥return Gems.get(profile) + pack.Gems > Gems.Max
end
]==], [==[⇥Gems.add(profile, pack.Gems)
⇥return pack.Gems
end
]==] },
	{ [==[⇥⇥if Store.ownsDeal(data, entry, self._skins) then
⇥⇥⇥return false, "AlreadyOwned", nil
⇥⇥end
⇥end
⇥if kind == "Pack" and Store.packOverCap(data, entry) then
⇥⇥return false, "BalanceFull", nil -- (audit 2026-11-12, server_meta#29) the grant would be clamped: refused before the prompt
⇥end
⇥if entry.ProductId == 0 then
]==], [==[⇥⇥if Store.ownsDeal(data, entry, self._skins) then
⇥⇥⇥return false, "AlreadyOwned", nil
⇥⇥end
⇥end
⇥if entry.ProductId == 0 then
]==] },
	{ [==[⇥if outcome == "Full" then
⇥⇥self:_error("%s: %d undelivered gift tokens: gift receipt %s not processed", player.Name, ProfileSchema.MaxGiftTokensStored, purchaseId)
]==], [==[⇥if outcome == "Full" then
⇥⇥self:_error("%s: %d undelivered gift tokens: gift receipt %s not processed", player.Name, ProfileSchema.MaxGiftTokens, purchaseId)
]==] },
	{ [==[⇥⇥if #profile.GiftTokens >= ProfileSchema.MaxGiftTokensStored then -- (audit 2026-11-12, server_meta#26) a paid receipt fits
⇥⇥⇥outcome = "Full"
⇥⇥⇥return
⇥⇥end
]==], [==[⇥⇥if #profile.GiftTokens >= ProfileSchema.MaxGiftTokens then
⇥⇥⇥outcome = "Full"
⇥⇥⇥return
⇥⇥end
]==] },
	{ [==[⇥if full then
⇥⇥self:_error("%s: %d undelivered gift tokens: gift receipt %s not processed", player.Name, ProfileSchema.MaxGiftTokensStored, purchaseId)
]==], [==[⇥if full then
⇥⇥self:_error("%s: %d undelivered gift tokens: gift receipt %s not processed", player.Name, ProfileSchema.MaxGiftTokens, purchaseId)
]==] },
	{ [==[⇥⇥if #profile.GiftTokens >= ProfileSchema.MaxGiftTokensStored then -- (audit 2026-11-12, server_meta#26) a paid receipt fits
⇥⇥⇥full = true
⇥⇥⇥return
⇥⇥end
]==], [==[⇥⇥if #profile.GiftTokens >= ProfileSchema.MaxGiftTokens then
⇥⇥⇥full = true
⇥⇥⇥return
⇥⇥end
]==] },
	{ [==[⇥local asToken = false
⇥local full = false
⇥local ok, why, result = self._inventory:GrantCopiesAsync(player, Store.grantsFor(data, bundle, skins), function(profile): boolean
⇥⇥asToken = false
⇥⇥full = false
⇥⇥if Store.hasReceipt(profile, purchaseId) then
⇥⇥⇥return false
⇥⇥end
⇥⇥if Store.ownsBundle(profile, bundle, skins) then
⇥⇥⇥-- owned meanwhile (a gift raced the prompt): the purchase becomes a gift to send. (audit 2026-11-12,
⇥⇥⇥-- server_meta#25) a paid receipt fits up to MaxGiftTokensStored and is never granted as nothing beyond it
⇥⇥⇥if #profile.GiftTokens >= ProfileSchema.MaxGiftTokensStored then
⇥⇥⇥⇥full = true
⇥⇥⇥⇥return false
⇥⇥⇥end
⇥⇥⇥asToken = true
⇥⇥⇥table.insert(profile.GiftTokens, { BundleId = bundle.Id, PurchaseId = purchaseId, At = now })
⇥⇥end
⇥⇥Store.addReceipt(profile, purchaseId)
⇥⇥return true
⇥end)
⇥if not ok or result == nil then
⇥⇥self:_warn("%s: purchase %s of %s not applied (%s); not processed", player.Name, purchaseId, bundle.Id, tostring(why))
⇥⇥return NOT_YET
⇥end
⇥if full then
⇥⇥self:_error("%s: %d undelivered gift tokens: purchase %s of %s (owned already) not processed", player.Name, ProfileSchema.MaxGiftTokensStored, purchaseId, bundle.Id)
⇥⇥return NOT_YET
⇥end
]==], [==[⇥local asToken = false
⇥local ok, why, result = self._inventory:GrantCopiesAsync(player, Store.grantsFor(data, bundle, skins), function(profile): boolean
⇥⇥asToken = false
⇥⇥if Store.hasReceipt(profile, purchaseId) then
⇥⇥⇥return false
⇥⇥end
⇥⇥Store.addReceipt(profile, purchaseId)
⇥⇥if Store.ownsBundle(profile, bundle, skins) and #profile.GiftTokens < ProfileSchema.MaxGiftTokens then
⇥⇥⇥-- owned meanwhile (a gift raced the prompt): the purchase becomes a gift to send
⇥⇥⇥asToken = true
⇥⇥⇥table.insert(profile.GiftTokens, { BundleId = bundle.Id, PurchaseId = purchaseId, At = now })
⇥⇥end
⇥⇥return true
⇥end)
⇥if not ok or result == nil then
⇥⇥self:_warn("%s: purchase %s of %s not applied (%s); not processed", player.Name, purchaseId, bundle.Id, tostring(why))
⇥⇥return NOT_YET
⇥end
]==] },
	{ [==[⇥if recipientId == player.UserId then
⇥⇥return false, "SelfGift"
⇥end
⇥-- (audit 2026-11-12, server_meta#28) a recipient outside this server costs a web call and a DataStore read: one such
⇥-- lookup per player every GiftLookupGap s (TryAgain, as when a saved profile can't be read)
⇥if recipientId > 0 and math.floor(recipientId) == recipientId and self._getPlayer(recipientId) == nil then
⇥⇥local clock = self._clock()
⇥⇥local last = self._lookups[player]
⇥⇥if last ~= nil and clock - last < ((self._config :: any).GiftLookupGap or 3) then
⇥⇥⇥return false, "TryAgain"
⇥⇥end
⇥⇥self._lookups[player] = clock
⇥end
⇥local kept = Store.keptToken(data, item.Ref)
]==], [==[⇥if recipientId == player.UserId then
⇥⇥return false, "SelfGift"
⇥end
⇥local kept = Store.keptToken(data, item.Ref)
]==] },
	{ [==[⇥⇥_players = deps.GetPlayers or function(): { Player }
⇥⇥⇥return {}
⇥⇥end,
⇥⇥_lookups = {},
⇥}
⇥return setmetatable(fields, Store)
]==], [==[⇥⇥_players = deps.GetPlayers or function(): { Player }
⇥⇥⇥return {}
⇥⇥end,
⇥}
⇥return setmetatable(fields, Store)
]==] },
	{ [==[⇥_players: () -> { Player }, -- (Shop v2)
⇥_lookups: { [Player]: number }, -- (audit 2026-11-12, server_meta#28) the last gift lookup of a recipient elsewhere
}
]==], [==[⇥_players: () -> { Player }, -- (Shop v2)
}
]==] },
} },
{ "ServerScriptService.Server.Services.StoreService", 429278419, 3607318585, {
	{ [==[function StoreService:ProcessReceipt(receiptInfo: any): Enum.ProductPurchaseDecision
⇥local current = store
⇥-- (audit 2026-11-12, server_meta#27) a receipt that arrives between Init and Start waits for Start (RECEIPT_START_WAIT s
⇥-- at most) instead of going back to Roblox until the player's next join
⇥if current ~= nil and not running and not stopped then
⇥⇥local deadline = os.clock() + RECEIPT_START_WAIT
⇥⇥while not running and not stopped and os.clock() < deadline do
⇥⇥⇥task.wait(0.25)
⇥⇥end
⇥end
⇥if current == nil or not running then
]==], [==[function StoreService:ProcessReceipt(receiptInfo: any): Enum.ProductPurchaseDecision
⇥local current = store
⇥if current == nil or not running then
]==] },
	{ [==[function StoreService:Stop()
⇥running = false -- receipts arriving during shutdown are left for the next server (NotProcessedYet)
⇥stopped = true -- (audit 2026-11-12, server_meta#27)
]==], [==[function StoreService:Stop()
⇥running = false -- receipts arriving during shutdown are left for the next server (NotProcessedYet)
]==] },
	{ [==[function StoreService:Start()
⇥running = true
⇥-- (audit 2026-11-12, server_meta#30) a gift whose delivery failed is retried in the session too, not only at the
⇥-- buyer's next join (RetryTokensAsync is quiet, and a token being delivered is skipped)
⇥maid:Add(task.spawn(function()
⇥⇥while running do
⇥⇥⇥task.wait(GIFT_RETRY_SECONDS)
⇥⇥⇥local current = store
⇥⇥⇥if running and current ~= nil then
⇥⇥⇥⇥for _, player in Players:GetPlayers() do
⇥⇥⇥⇥⇥if DataService:IsLoaded(player) then
⇥⇥⇥⇥⇥⇥local ok, err = pcall(current.RetryTokensAsync, current, player)
⇥⇥⇥⇥⇥⇥if not ok then
⇥⇥⇥⇥⇥⇥⇥log:Warn("gift retry for %s failed: %s", player.Name, tostring(err))
⇥⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end
⇥end))
]==], [==[function StoreService:Start()
⇥running = true
]==] },
	{ [==[-- (audit 2026-11-12, server_meta#28) a failed lookup is remembered NAME_MISS_SECONDS; the cache starts over at
-- NAME_CACHE_MAX entries.
local function nameOf(userId: number): string?
⇥local cached = names[userId]
⇥if cached ~= nil and os.clock() - cached.At < (if cached.Name ~= nil then StoreConfig.NameCacheSeconds else NAME_MISS_SECONDS) then
⇥⇥return cached.Name
⇥end
⇥local ok, name = pcall(function(): string
⇥⇥return Players:GetNameFromUserIdAsync(userId)
⇥end)
⇥local found: string? = if ok and type(name) == "string" and name ~= "" then name else nil
⇥if names[userId] == nil then
⇥⇥if namesCount >= NAME_CACHE_MAX then
⇥⇥⇥table.clear(names)
⇥⇥⇥namesCount = 0
⇥⇥end
⇥⇥namesCount += 1
⇥end
⇥names[userId] = { Name = found, At = os.clock() }
⇥return found
end
]==], [==[local function nameOf(userId: number): string?
⇥local cached = names[userId]
⇥if cached ~= nil and os.clock() - cached.At < StoreConfig.NameCacheSeconds then
⇥⇥return cached.Name
⇥end
⇥local ok, name = pcall(function(): string
⇥⇥return Players:GetNameFromUserIdAsync(userId)
⇥end)
⇥if ok and type(name) == "string" and name ~= "" then
⇥⇥names[userId] = { Name = name, At = os.clock() }
⇥⇥return name
⇥end
⇥return nil
end
]==] },
	{ [==[⇥⇥⇥log:Warn("PolicyService for %s failed (%s): crate offers stay off sale for them", player.Name, tostring(info))
⇥⇥end
⇥end
⇥if player.Parent == nil then
⇥⇥return true
⇥end
⇥policies[player] = true
⇥local nextRound = (round or 0) + 1
⇥local delay = POLICY_LATER[nextRound]
⇥if delay ~= nil then
⇥⇥task.delay(delay, function()
⇥⇥⇥if player.Parent ~= nil and policies[player] == true and not fetchPolicyAsync(player, nextRound) then
⇥⇥⇥⇥local current = store
⇥⇥⇥⇥if current ~= nil and DataService:IsLoaded(player) then
⇥⇥⇥⇥⇥current:SendCatalog(player)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end)
⇥end
⇥return true
end
]==], [==[⇥⇥⇥log:Warn("PolicyService for %s failed (%s): crate offers stay off sale for them", player.Name, tostring(info))
⇥⇥end
⇥end
⇥policies[player] = true
⇥return true
end
]==] },
	{ [==[-- (audit 2026-11-12, server_meta#31) Only a player still in the server is written (no entry is left behind by one who
-- left during the call), and after a failed read it is read again later in the background (POLICY_LATER); an answer
-- that opens the crates re-sends that player's catalog.
local function fetchPolicyAsync(player: Player, round: number?): boolean
⇥for attempt = 1, POLICY_ATTEMPTS do
⇥⇥local ok, info = pcall(function(): any
⇥⇥⇥return PolicyService:GetPolicyInfoForPlayerAsync(player)
⇥⇥end)
⇥⇥if ok and type(info) == "table" then
⇥⇥⇥local restricted = info.ArePaidRandomItemsRestricted ~= false
⇥⇥⇥if player.Parent ~= nil then
⇥⇥⇥⇥policies[player] = restricted
⇥⇥⇥end
⇥⇥⇥return restricted
⇥⇥end
]==], [==[local function fetchPolicyAsync(player: Player): boolean
⇥for attempt = 1, POLICY_ATTEMPTS do
⇥⇥local ok, info = pcall(function(): any
⇥⇥⇥return PolicyService:GetPolicyInfoForPlayerAsync(player)
⇥⇥end)
⇥⇥if ok and type(info) == "table" then
⇥⇥⇥local restricted = info.ArePaidRandomItemsRestricted ~= false
⇥⇥⇥policies[player] = restricted
⇥⇥⇥return restricted
⇥⇥end
]==] },
	{ [==[local names: { [number]: { Name: string?, At: number } } = {} -- user names looked up for gifts (nil Name: no such user)
local namesCount = 0 -- (audit 2026-11-12, server_meta#28)
local NAME_MISS_SECONDS = 60 -- (audit 2026-11-12, server_meta#28) a failed name lookup is remembered this long
local NAME_CACHE_MAX = 500 -- (audit 2026-11-12, server_meta#28) the name cache starts over past this many entries
local stopped = false -- (audit 2026-11-12, server_meta#27) Stop ran: receipts go back to Roblox for the next server
local RECEIPT_START_WAIT = 10 -- (audit 2026-11-12, server_meta#27) s a receipt that arrives before Start waits for it
local POLICY_LATER = { 60, 300 } -- (audit 2026-11-12, server_meta#31) s before each background re-read after a failure
local GIFT_RETRY_SECONDS = 120 -- (audit 2026-11-12, server_meta#30) undelivered gifts are retried this often in a session
]==], [==[local names: { [number]: { Name: string, At: number } } = {} -- user names looked up for gifts
]==] },
} },
{ "ServerScriptService.Server.Services.ProgressionService.Progression", 2628811643, 1039850368, {
	{ [==[⇥else
⇥⇥-- (audit 2026-11-13, Lows: server_meta#35) results without a valid MatchId grant nothing: they could not be
⇥⇥-- recognised a second time (they were paid without de-duplication). MatchService gives every match a GUID.
⇥⇥if self._log then
⇥⇥⇥self._log:Error("GrantMatchRewards: results without a valid MatchId; nothing granted (they could not be de-duplicated)")
⇥⇥end
⇥⇥return reports
⇥end
]==], [==[⇥elseif self._log then
⇥⇥self._log:Warn("GrantMatchRewards: results without a valid MatchId; rewards cannot be de-duplicated")
⇥end
]==] },
	{ [==[⇥if self._sendReward then
⇥⇥local payload: RewardGranted = {
⇥⇥⇥Xp = gainedXp,
⇥⇥⇥Currency = currencyGained,
⇥⇥⇥Lines = boostedLines(reward, extraXp),
⇥⇥⇥LeveledUp = levelsGained > 0,
⇥⇥}
⇥⇥-- (audit 2026-11-12, client_ui_hud#9) the round's MatchId: an optional field the results screen matches rewards by
⇥⇥;(payload :: any).MatchId = matchId
⇥⇥self._sendReward(player, payload)
⇥end
]==], [==[⇥if self._sendReward then
⇥⇥self._sendReward(player, {
⇥⇥⇥Xp = gainedXp,
⇥⇥⇥Currency = currencyGained,
⇥⇥⇥Lines = boostedLines(reward, extraXp),
⇥⇥⇥LeveledUp = levelsGained > 0,
⇥⇥})
⇥end
]==] },
} },
{ "ServerStorage.Tests.Data.Progression.spec", 3401183320, 3017035837, {
	{ [==[⇥⇥⇥t.expect(env.Sent[1].Payload).toEqual({
⇥⇥⇥⇥MatchId = "m-late", -- (audit 2026-11-12, client_ui_hud#9)
⇥⇥⇥⇥Xp = 1400,
]==], [==[⇥⇥⇥t.expect(env.Sent[1].Payload).toEqual({
⇥⇥⇥⇥Xp = 1400,
]==] },
	{ [==[⇥⇥⇥t.expect(alpha.Payload).toEqual({
⇥⇥⇥⇥MatchId = "m-1", -- (audit 2026-11-12, client_ui_hud#9)
⇥⇥⇥⇥Xp = 2300,
]==], [==[⇥⇥⇥t.expect(alpha.Payload).toEqual({
⇥⇥⇥⇥Xp = 2300,
]==] },
} },
{ "ServerStorage.Tests.Shop.ShopGems.spec", 634791785, 2997328397, {
	{ [==[⇥⇥⇥⇥t.expect(catalog.Packs[id]).toEqual({ Purchasable = true, Giftable = true }) -- (audit 2026-11-13, round 4) real products, live
]==], [==[⇥⇥⇥⇥t.expect(catalog.Packs[id]).toEqual({ Purchasable = false, Giftable = false }) -- product ids 0, live
]==] },
	{ [==[⇥⇥t.it("runs Studio test purchases of coin packs and gem packs 4-5 (Simulated); live servers refuse NoProduct", function()
⇥⇥⇥local env = setup({ NoPackProducts = true }) -- (audit 2026-11-13, round 4) the 0-id paths, on the catalog before the products
]==], [==[⇥⇥t.it("runs Studio test purchases of coin packs and gem packs 4-5 (Simulated); live servers refuse NoProduct", function()
⇥⇥⇥local env = setup()
]==] },
	{ [==[⇥⇥⇥local env = setup({ NoPackProducts = true }) -- (audit 2026-11-13, round 4) a pack without a product, as before
⇥⇥⇥local alpha = join(env, 1)
⇥⇥⇥give(env, alpha, { Gems = 300 })
]==], [==[⇥⇥⇥local env = setup()
⇥⇥⇥local alpha = join(env, 1)
⇥⇥⇥give(env, alpha, { Gems = 300 })
]==] },
	{ [==[⇥⇥Shop = if options ~= nil and options.NoPackProducts then noPackProducts() else ShopCatalog, -- (audit 2026-11-13, round 4)
]==], [==[⇥⇥Shop = ShopCatalog,
]==] },
	{ [==[-- (audit 2026-11-13, round 4) the REAL ShopCatalog with every pack's product ids at 0, as it was before the products were created
-- (2026-11-13): the 0-id paths (Studio test purchases Simulated, NoProduct on live servers) stay covered
local function noPackProducts(): any
⇥local zeroed: { [string]: any } = {}
⇥for _, id in ShopCatalog.AllPackOrder do
⇥⇥local copy = table.clone(ShopCatalog.pack(id))
⇥⇥copy.ProductId = 0
⇥⇥copy.GiftProductId = 0
⇥⇥zeroed[id] = table.freeze(copy)
⇥end
⇥return setmetatable({
⇥⇥pack = function(id: string?): any
⇥⇥⇥return if type(id) == "string" then zeroed[id] else nil
⇥⇥end,
⇥⇥giftProductId = function(kind: string?, id: string?): number
⇥⇥⇥return if kind == "Pack" then 0 else ShopCatalog.giftProductId(kind, id)
⇥⇥end,
⇥}, { __index = ShopCatalog })
end

local function setup(options: { NoPackProducts: boolean? }?): any
]==], [==[local function setup(): any
]==] },
	{ [==[⇥⇥⇥t.expect(last(results(env, alpha)).CoinBalance).toBe(ProgressionConfig.CurrencyMax)
⇥⇥end)

⇥⇥t.it("(audit 2026-11-12, server_meta#29) refuses a pack that would pass the cap before its prompt (BalanceFull)", function()
⇥⇥⇥local env = setup()
⇥⇥⇥local alpha = join(env, 1)
⇥⇥⇥env.Studio = true -- even a Studio test purchase is refused first
⇥⇥⇥give(env, alpha, { Currency = ProgressionConfig.CurrencyMax - 100 })
⇥⇥⇥local ok, reason = env.Store:HandleRequestAsync(alpha, { Kind = "Pack", PackId = "Coins5000" })
⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥t.expect(reason).toBe("BalanceFull")
⇥⇥⇥t.expect(dataOf(env, alpha).Currency).toBe(ProgressionConfig.CurrencyMax - 100)
⇥⇥⇥give(env, alpha, { Gems = Gems.Max - 10 })
⇥⇥⇥t.expect((select(2, env.Store:HandleRequestAsync(alpha, { Kind = "Pack", PackId = "Gems6500" })))).toBe("BalanceFull")
⇥⇥⇥t.expect(Gems.get(dataOf(env, alpha))).toBe(Gems.Max - 10)
⇥⇥⇥t.expect(#env.Prompts).toBe(0)
⇥⇥⇥give(env, alpha, { Currency = 0, Gems = 0 }) -- a pack that fits is sold as before
⇥⇥⇥t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Pack", PackId = "Coins5000" }))).toBe(true)
⇥⇥end)

⇥⇥t.it("runs Studio test purchases of coin packs and gem packs 4-5 (Simulated); live servers refuse NoProduct", function()
]==], [==[⇥⇥⇥t.expect(last(results(env, alpha)).CoinBalance).toBe(ProgressionConfig.CurrencyMax)
⇥⇥end)

⇥⇥t.it("runs Studio test purchases of coin packs and gem packs 4-5 (Simulated); live servers refuse NoProduct", function()
]==] },
} },
{ "ServerStorage.Tests.Shop.ShopGifts.spec", 2652855017, 659578472, {
	{ [==[⇥⇥⇥t.expect(dataOf(env, alpha).GiftTokens).toEqual({})
⇥⇥end)

⇥⇥t.it("(audit 2026-11-12, server_meta#26) a paid gift receipt still fits when the buyer holds MaxGiftTokens tokens", function()
⇥⇥⇥local env = setup()
⇥⇥⇥local alpha = join(env, 1)
⇥⇥⇥local bravo = join(env, 2)
⇥⇥⇥t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Gift", PackId = "Coins5000", RecipientUserId = 2 }))).toBe(true)
⇥⇥⇥env.Store:OnPromptFinished(alpha, 9002, true)
⇥⇥⇥-- the buyer's tokens filled up while the prompt was open
⇥⇥⇥env.Server.Manager:Update(alpha, function(profile)
⇥⇥⇥⇥for index = 1, ProfileSchema.MaxGiftTokens do
⇥⇥⇥⇥⇥table.insert(profile.GiftTokens, { BundleId = "Pack:Gems500", PurchaseId = "t-" .. index, At = 1, RecipientUserId = 777 })
⇥⇥⇥⇥end
⇥⇥⇥end)
⇥⇥⇥t.expect(ProfileSchema.MaxGiftTokensStored > ProfileSchema.MaxGiftTokens).toBe(true)
⇥⇥⇥t.expect(env.Store:ProcessReceipt(receipt(alpha, 9002, "p-full"))).toBe(GRANTED)
⇥⇥⇥t.expect(dataOf(env, bravo).Currency).toBe(5000) -- delivered
⇥⇥end)

⇥⇥t.it("(audit 2026-11-12, server_meta#28) looks up a recipient outside this server at most once per GiftLookupGap s", function()
⇥⇥⇥local env = setup()
⇥⇥⇥local alpha = join(env, 1)
⇥⇥⇥t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Gift", DealId = "DealAK", RecipientUserId = 5005 }))).toBe(true)
⇥⇥⇥env.Store:OnPromptFinished(alpha, 9101, false) -- closed without buying
⇥⇥⇥t.expect((select(2, env.Store:HandleRequestAsync(alpha, { Kind = "Gift", DealId = "DealAK", RecipientUserId = 5006 })))).toBe("TryAgain")
⇥⇥⇥join(env, 2)
⇥⇥⇥t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Gift", DealId = "DealAK", RecipientUserId = 2 }))).toBe(true) -- here: no lookup
⇥⇥⇥env.Store:OnPromptFinished(alpha, 9101, false)
⇥⇥⇥env.Server.Clock.Wait(3)
⇥⇥⇥t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Gift", DealId = "DealAK", RecipientUserId = 5006 }))).toBe(true)
⇥⇥end)
⇥end)

⇥t.describe("GiftCheck (D41)", function()
]==], [==[⇥⇥⇥t.expect(dataOf(env, alpha).GiftTokens).toEqual({})
⇥⇥end)
⇥end)

⇥t.describe("GiftCheck (D41)", function()
]==] },
} },
{ "ServerStorage.Tests.Data.StoreService.spec", 3837715935, 654748789, {
	{ [==[⇥t.describe("receipts", function()
⇥⇥t.it("(audit 2026-11-12, server_meta#25) a bought bundle owned meanwhile becomes a token up to MaxGiftTokensStored, never nothing", function()
⇥⇥⇥local env = setup()
⇥⇥⇥local alpha = join(env, 1)
⇥⇥⇥t.expect(env.Store:ProcessReceipt(receipt(alpha, 1001, "own-1"))).toBe(GRANTED) -- owns Koi now
⇥⇥⇥env.Server.Manager:Update(alpha, function(profile)
⇥⇥⇥⇥for index = 1, ProfileSchema.MaxGiftTokensStored do
⇥⇥⇥⇥⇥table.insert(profile.GiftTokens, { BundleId = "Koi", PurchaseId = "t-" .. index, At = 1 })
⇥⇥⇥⇥end
⇥⇥⇥end)
⇥⇥⇥t.expect(env.Store:ProcessReceipt(receipt(alpha, 1001, "p-full"))).toBe(NOT_YET) -- left for later, never granted as nothing
⇥⇥⇥t.expect(table.find(dataOf(env, alpha).Receipts, "p-full")).toBeNil()
⇥⇥⇥env.Server.Manager:Update(alpha, function(profile)
⇥⇥⇥⇥for _ = 1, ProfileSchema.MaxGiftTokensStored - ProfileSchema.MaxGiftTokens do
⇥⇥⇥⇥⇥table.remove(profile.GiftTokens)
⇥⇥⇥⇥end
⇥⇥⇥end)
⇥⇥⇥t.expect(env.Store:ProcessReceipt(receipt(alpha, 1001, "p-full"))).toBe(GRANTED) -- MaxGiftTokens held: it still fits
⇥⇥⇥t.expect(#dataOf(env, alpha).GiftTokens).toBe(ProfileSchema.MaxGiftTokens + 1)
⇥⇥end)

]==], [==[⇥t.describe("receipts", function()
]==] },
	{ [==[⇥⇥⇥env.Server.Clock.Wait(3)
⇥⇥⇥env.Server.Store:FailNext(1)
⇥⇥⇥local _, third = ]==], [==[⇥⇥⇥env.Server.Store:FailNext(1)
⇥⇥⇥local _, third = ]==] },
	{ [==[⇥⇥⇥env.Server.Clock.Wait(3) -- (audit 2026-11-12, server_meta#28) one lookup of a recipient elsewhere per GiftLookupGap s
⇥⇥⇥local _, second = env.Store:HandleRequestAsync(alpha, { Kind = "Gift", BundleId = "Koi", RecipientUserId = 5005 })
]==], [==[⇥⇥⇥local _, second = env.Store:HandleRequestAsync(alpha, { Kind = "Gift", BundleId = "Koi", RecipientUserId = 5005 })
]==] },
	{ [==[local GiftInbox = require(Services.StoreService.GiftInbox)
local ProfileSchema = require(Services.DataService.ProfileSchema) -- (audit 2026-11-12)
]==], [==[local GiftInbox = require(Services.StoreService.GiftInbox)
]==] },
} },
}
]======]
part.Parent = holder
assert(loadstring(part.Value) ~= nil, "part does not compile")
return "stored part 11 of 17: " .. #(loadstring(part.Value) :: any)() .. " jobs"
