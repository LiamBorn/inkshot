#!/usr/bin/env python3
"""Batch G (prepared 2026-11-12 ~22:1xZ): the StoreService Lows server_meta #25-#31 (code only; their spec updates are
written after the window-2 pull of the live Shop / Store specs).

Bases: StoreService + Store from pull/ (12:25Z; window 2 checks the live checksums match before anything is pushed),
ProfileSchema from after/ (live since 21:1xZ). Writes staged_g/<path>.lua and <scratchpad>/batch_G_store.lua
(dry-run all, then apply all). Every hunk must match exactly once, in order.
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SCRATCH = "/private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/933a5989-e70f-4325-a4b1-a40ffe02880c/scratchpad"
TAB = "⇥"
S = "ServerScriptService.Server.Services."


def checksum(b: bytes) -> int:
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h


JOBS = [
    (S + "DataService.ProfileSchema", "after", [
        ("ProfileSchema.MaxGiftTokens = 50\n",
         "ProfileSchema.MaxGiftTokens = 50\n"
         "-- (audit 2026-11-12, server_meta#25 #26) a paid receipt always fits: prompts stop at MaxGiftTokens, the stored list\n"
         "-- may hold this many (a purchase that turns into a token, gift receipts that were already in flight)\n"
         "ProfileSchema.MaxGiftTokensStored = ProfileSchema.MaxGiftTokens + 10\n"),
        ("⇥for _, value in ipairs(raw) do\n⇥⇥if #list >= ProfileSchema.MaxGiftTokens then\n",
         "⇥for _, value in ipairs(raw) do\n⇥⇥if #list >= ProfileSchema.MaxGiftTokensStored then -- (audit 2026-11-12, server_meta#26)\n"),
        ("⇥if not Util.isArray(tokens) or #tokens > ProfileSchema.MaxGiftTokens then\n",
         "⇥if not Util.isArray(tokens) or #tokens > ProfileSchema.MaxGiftTokensStored then -- (audit 2026-11-12, server_meta#26)\n"),
    ]),
    (S + "StoreService.Store", "pull", [
        # fields: the per-player time of the last gift lookup of a recipient outside this server (#28)
        ("⇥_players: () -> { Player }, -- (Shop v2)\n}\n",
         "⇥_players: () -> { Player }, -- (Shop v2)\n"
         "⇥_lookups: { [Player]: number }, -- (audit 2026-11-12, server_meta#28) the last gift lookup of a recipient elsewhere\n}\n"),
        ("⇥⇥_players = deps.GetPlayers or function(): { Player }\n⇥⇥⇥return {}\n⇥⇥end,\n⇥}\n⇥return setmetatable(fields, Store)\n",
         "⇥⇥_players = deps.GetPlayers or function(): { Player }\n⇥⇥⇥return {}\n⇥⇥end,\n⇥⇥_lookups = {},\n⇥}\n⇥return setmetatable(fields, Store)\n"),
        # #28: at most one lookup of a recipient outside this server per player every GiftLookupGap s
        ("⇥if recipientId == player.UserId then\n⇥⇥return false, \"SelfGift\"\n⇥end\n⇥local kept = Store.keptToken(data, item.Ref)\n",
         "⇥if recipientId == player.UserId then\n⇥⇥return false, \"SelfGift\"\n⇥end\n"
         "⇥-- (audit 2026-11-12, server_meta#28) a recipient outside this server costs a web call and a DataStore read: one such\n"
         "⇥-- lookup per player every GiftLookupGap s (TryAgain, as when a saved profile can't be read)\n"
         "⇥if recipientId > 0 and math.floor(recipientId) == recipientId and self._getPlayer(recipientId) == nil then\n"
         "⇥⇥local clock = self._clock()\n"
         "⇥⇥local last = self._lookups[player]\n"
         "⇥⇥if last ~= nil and clock - last < ((self._config :: any).GiftLookupGap or 3) then\n"
         "⇥⇥⇥return false, \"TryAgain\"\n"
         "⇥⇥end\n"
         "⇥⇥self._lookups[player] = clock\n"
         "⇥end\n"
         "⇥local kept = Store.keptToken(data, item.Ref)\n"),
        # #25: an owned bundle's purchase becomes a token up to MaxGiftTokensStored; beyond it: not processed (never nothing)
        ("⇥local asToken = false\n"
         "⇥local ok, why, result = self._inventory:GrantCopiesAsync(player, Store.grantsFor(data, bundle, skins), function(profile): boolean\n"
         "⇥⇥asToken = false\n"
         "⇥⇥if Store.hasReceipt(profile, purchaseId) then\n"
         "⇥⇥⇥return false\n"
         "⇥⇥end\n"
         "⇥⇥Store.addReceipt(profile, purchaseId)\n"
         "⇥⇥if Store.ownsBundle(profile, bundle, skins) and #profile.GiftTokens < ProfileSchema.MaxGiftTokens then\n"
         "⇥⇥⇥-- owned meanwhile (a gift raced the prompt): the purchase becomes a gift to send\n"
         "⇥⇥⇥asToken = true\n"
         "⇥⇥⇥table.insert(profile.GiftTokens, { BundleId = bundle.Id, PurchaseId = purchaseId, At = now })\n"
         "⇥⇥end\n"
         "⇥⇥return true\n"
         "⇥end)\n"
         "⇥if not ok or result == nil then\n"
         "⇥⇥self:_warn(\"%s: purchase %s of %s not applied (%s); not processed\", player.Name, purchaseId, bundle.Id, tostring(why))\n"
         "⇥⇥return NOT_YET\n"
         "⇥end\n",
         "⇥local asToken = false\n"
         "⇥local full = false\n"
         "⇥local ok, why, result = self._inventory:GrantCopiesAsync(player, Store.grantsFor(data, bundle, skins), function(profile): boolean\n"
         "⇥⇥asToken = false\n"
         "⇥⇥full = false\n"
         "⇥⇥if Store.hasReceipt(profile, purchaseId) then\n"
         "⇥⇥⇥return false\n"
         "⇥⇥end\n"
         "⇥⇥if Store.ownsBundle(profile, bundle, skins) then\n"
         "⇥⇥⇥-- owned meanwhile (a gift raced the prompt): the purchase becomes a gift to send. (audit 2026-11-12,\n"
         "⇥⇥⇥-- server_meta#25) a paid receipt fits up to MaxGiftTokensStored and is never granted as nothing beyond it\n"
         "⇥⇥⇥if #profile.GiftTokens >= ProfileSchema.MaxGiftTokensStored then\n"
         "⇥⇥⇥⇥full = true\n"
         "⇥⇥⇥⇥return false\n"
         "⇥⇥⇥end\n"
         "⇥⇥⇥asToken = true\n"
         "⇥⇥⇥table.insert(profile.GiftTokens, { BundleId = bundle.Id, PurchaseId = purchaseId, At = now })\n"
         "⇥⇥end\n"
         "⇥⇥Store.addReceipt(profile, purchaseId)\n"
         "⇥⇥return true\n"
         "⇥end)\n"
         "⇥if not ok or result == nil then\n"
         "⇥⇥self:_warn(\"%s: purchase %s of %s not applied (%s); not processed\", player.Name, purchaseId, bundle.Id, tostring(why))\n"
         "⇥⇥return NOT_YET\n"
         "⇥end\n"
         "⇥if full then\n"
         "⇥⇥self:_error(\"%s: %d undelivered gift tokens: purchase %s of %s (owned already) not processed\", player.Name, ProfileSchema.MaxGiftTokensStored, purchaseId, bundle.Id)\n"
         "⇥⇥return NOT_YET\n"
         "⇥end\n"),
        # #26: a gift receipt fits up to MaxGiftTokensStored (the prompt still stops at MaxGiftTokens)
        ("⇥⇥if #profile.GiftTokens >= ProfileSchema.MaxGiftTokens then\n⇥⇥⇥full = true\n⇥⇥⇥return\n⇥⇥end\n",
         "⇥⇥if #profile.GiftTokens >= ProfileSchema.MaxGiftTokensStored then -- (audit 2026-11-12, server_meta#26) a paid receipt fits\n⇥⇥⇥full = true\n⇥⇥⇥return\n⇥⇥end\n"),
        ("⇥if full then\n⇥⇥self:_error(\"%s: %d undelivered gift tokens: gift receipt %s not processed\", player.Name, ProfileSchema.MaxGiftTokens, purchaseId)\n",
         "⇥if full then\n⇥⇥self:_error(\"%s: %d undelivered gift tokens: gift receipt %s not processed\", player.Name, ProfileSchema.MaxGiftTokensStored, purchaseId)\n"),
        ("⇥⇥if #profile.GiftTokens >= ProfileSchema.MaxGiftTokens then\n⇥⇥⇥outcome = \"Full\"\n⇥⇥⇥return\n⇥⇥end\n",
         "⇥⇥if #profile.GiftTokens >= ProfileSchema.MaxGiftTokensStored then -- (audit 2026-11-12, server_meta#26) a paid receipt fits\n⇥⇥⇥outcome = \"Full\"\n⇥⇥⇥return\n⇥⇥end\n"),
        ("⇥if outcome == \"Full\" then\n⇥⇥self:_error(\"%s: %d undelivered gift tokens: gift receipt %s not processed\", player.Name, ProfileSchema.MaxGiftTokens, purchaseId)\n",
         "⇥if outcome == \"Full\" then\n⇥⇥self:_error(\"%s: %d undelivered gift tokens: gift receipt %s not processed\", player.Name, ProfileSchema.MaxGiftTokensStored, purchaseId)\n"),
        # #29: a pack that would pass the balance cap is refused before its prompt
        ("⇥⇥if Store.ownsDeal(data, entry, self._skins) then\n⇥⇥⇥return false, \"AlreadyOwned\", nil\n⇥⇥end\n⇥end\n⇥if entry.ProductId == 0 then\n",
         "⇥⇥if Store.ownsDeal(data, entry, self._skins) then\n⇥⇥⇥return false, \"AlreadyOwned\", nil\n⇥⇥end\n⇥end\n"
         "⇥if kind == \"Pack\" and Store.packOverCap(data, entry) then\n"
         "⇥⇥return false, \"BalanceFull\", nil -- (audit 2026-11-12, server_meta#29) the grant would be clamped: refused before the prompt\n"
         "⇥end\n"
         "⇥if entry.ProductId == 0 then\n"),
        ("⇥Gems.add(profile, pack.Gems)\n⇥return pack.Gems\nend\n",
         "⇥Gems.add(profile, pack.Gems)\n⇥return pack.Gems\nend\n\n"
         "-- (audit 2026-11-12, server_meta#29) Whether a pack's coins / gems would take `profile` past its balance cap (CurrencyMax /\n"
         "-- Gems.Max), so the grant would be clamped: such a pack is refused before its prompt.\n"
         "function Store.packOverCap(profile: any, pack: any): boolean\n"
         "⇥if pack.Currency == \"Coins\" then\n"
         "⇥⇥local before = if type(profile.Currency) == \"number\" and profile.Currency == profile.Currency then profile.Currency else 0\n"
         "⇥⇥return before + pack.Coins > ProgressionConfig.CurrencyMax\n"
         "⇥end\n"
         "⇥return Gems.get(profile) + pack.Gems > Gems.Max\n"
         "end\n"),
        ("function Store.Forget(self: Store, player: Player)\n⇥self._prompts[player] = nil\n⇥self._requesting[player] = nil\n⇥self._claiming[player] = nil\nend\n",
         "function Store.Forget(self: Store, player: Player)\n⇥self._prompts[player] = nil\n⇥self._requesting[player] = nil\n⇥self._claiming[player] = nil\n⇥self._lookups[player] = nil -- (audit 2026-11-12)\nend\n"),
    ]),
    (S + "StoreService", "pull", [
        # #28 names cache bounded + misses remembered; #27 stopped flag; #31 later policy reads; #30 in-session gift retry
        ("local names: { [number]: { Name: string, At: number } } = {} -- user names looked up for gifts\n",
         "local names: { [number]: { Name: string?, At: number } } = {} -- user names looked up for gifts (nil Name: no such user)\n"
         "local namesCount = 0 -- (audit 2026-11-12, server_meta#28)\n"
         "local NAME_MISS_SECONDS = 60 -- (audit 2026-11-12, server_meta#28) a failed name lookup is remembered this long\n"
         "local NAME_CACHE_MAX = 500 -- (audit 2026-11-12, server_meta#28) the name cache starts over past this many entries\n"
         "local stopped = false -- (audit 2026-11-12, server_meta#27) Stop ran: receipts go back to Roblox for the next server\n"
         "local RECEIPT_START_WAIT = 10 -- (audit 2026-11-12, server_meta#27) s a receipt that arrives before Start waits for it\n"
         "local POLICY_LATER = { 60, 300 } -- (audit 2026-11-12, server_meta#31) s before each background re-read after a failure\n"
         "local GIFT_RETRY_SECONDS = 120 -- (audit 2026-11-12, server_meta#30) undelivered gifts are retried this often in a session\n"),
        ("local function fetchPolicyAsync(player: Player): boolean\n"
         "⇥for attempt = 1, POLICY_ATTEMPTS do\n"
         "⇥⇥local ok, info = pcall(function(): any\n"
         "⇥⇥⇥return PolicyService:GetPolicyInfoForPlayerAsync(player)\n"
         "⇥⇥end)\n"
         "⇥⇥if ok and type(info) == \"table\" then\n"
         "⇥⇥⇥local restricted = info.ArePaidRandomItemsRestricted ~= false\n"
         "⇥⇥⇥policies[player] = restricted\n"
         "⇥⇥⇥return restricted\n"
         "⇥⇥end\n",
         "-- (audit 2026-11-12, server_meta#31) Only a player still in the server is written (no entry is left behind by one who\n"
         "-- left during the call), and after a failed read it is read again later in the background (POLICY_LATER); an answer\n"
         "-- that opens the crates re-sends that player's catalog.\n"
         "local function fetchPolicyAsync(player: Player, round: number?): boolean\n"
         "⇥for attempt = 1, POLICY_ATTEMPTS do\n"
         "⇥⇥local ok, info = pcall(function(): any\n"
         "⇥⇥⇥return PolicyService:GetPolicyInfoForPlayerAsync(player)\n"
         "⇥⇥end)\n"
         "⇥⇥if ok and type(info) == \"table\" then\n"
         "⇥⇥⇥local restricted = info.ArePaidRandomItemsRestricted ~= false\n"
         "⇥⇥⇥if player.Parent ~= nil then\n"
         "⇥⇥⇥⇥policies[player] = restricted\n"
         "⇥⇥⇥end\n"
         "⇥⇥⇥return restricted\n"
         "⇥⇥end\n"),
        ("⇥⇥⇥log:Warn(\"PolicyService for %s failed (%s): crate offers stay off sale for them\", player.Name, tostring(info))\n"
         "⇥⇥end\n"
         "⇥end\n"
         "⇥policies[player] = true\n"
         "⇥return true\n"
         "end\n",
         "⇥⇥⇥log:Warn(\"PolicyService for %s failed (%s): crate offers stay off sale for them\", player.Name, tostring(info))\n"
         "⇥⇥end\n"
         "⇥end\n"
         "⇥if player.Parent == nil then\n"
         "⇥⇥return true\n"
         "⇥end\n"
         "⇥policies[player] = true\n"
         "⇥local nextRound = (round or 0) + 1\n"
         "⇥local delay = POLICY_LATER[nextRound]\n"
         "⇥if delay ~= nil then\n"
         "⇥⇥task.delay(delay, function()\n"
         "⇥⇥⇥if player.Parent ~= nil and policies[player] == true and not fetchPolicyAsync(player, nextRound) then\n"
         "⇥⇥⇥⇥local current = store\n"
         "⇥⇥⇥⇥if current ~= nil and DataService:IsLoaded(player) then\n"
         "⇥⇥⇥⇥⇥current:SendCatalog(player)\n"
         "⇥⇥⇥⇥end\n"
         "⇥⇥⇥end\n"
         "⇥⇥end)\n"
         "⇥end\n"
         "⇥return true\n"
         "end\n"),
        ("local function nameOf(userId: number): string?\n"
         "⇥local cached = names[userId]\n"
         "⇥if cached ~= nil and os.clock() - cached.At < StoreConfig.NameCacheSeconds then\n"
         "⇥⇥return cached.Name\n"
         "⇥end\n"
         "⇥local ok, name = pcall(function(): string\n"
         "⇥⇥return Players:GetNameFromUserIdAsync(userId)\n"
         "⇥end)\n"
         "⇥if ok and type(name) == \"string\" and name ~= \"\" then\n"
         "⇥⇥names[userId] = { Name = name, At = os.clock() }\n"
         "⇥⇥return name\n"
         "⇥end\n"
         "⇥return nil\n"
         "end\n",
         "-- (audit 2026-11-12, server_meta#28) a failed lookup is remembered NAME_MISS_SECONDS; the cache starts over at\n"
         "-- NAME_CACHE_MAX entries.\n"
         "local function nameOf(userId: number): string?\n"
         "⇥local cached = names[userId]\n"
         "⇥if cached ~= nil and os.clock() - cached.At < (if cached.Name ~= nil then StoreConfig.NameCacheSeconds else NAME_MISS_SECONDS) then\n"
         "⇥⇥return cached.Name\n"
         "⇥end\n"
         "⇥local ok, name = pcall(function(): string\n"
         "⇥⇥return Players:GetNameFromUserIdAsync(userId)\n"
         "⇥end)\n"
         "⇥local found: string? = if ok and type(name) == \"string\" and name ~= \"\" then name else nil\n"
         "⇥if names[userId] == nil then\n"
         "⇥⇥if namesCount >= NAME_CACHE_MAX then\n"
         "⇥⇥⇥table.clear(names)\n"
         "⇥⇥⇥namesCount = 0\n"
         "⇥⇥end\n"
         "⇥⇥namesCount += 1\n"
         "⇥end\n"
         "⇥names[userId] = { Name = found, At = os.clock() }\n"
         "⇥return found\n"
         "end\n"),
        ("function StoreService:Start()\n⇥running = true\n",
         "function StoreService:Start()\n⇥running = true\n"
         "⇥-- (audit 2026-11-12, server_meta#30) a gift whose delivery failed is retried in the session too, not only at the\n"
         "⇥-- buyer's next join (RetryTokensAsync is quiet, and a token being delivered is skipped)\n"
         "⇥maid:Add(task.spawn(function()\n"
         "⇥⇥while running do\n"
         "⇥⇥⇥task.wait(GIFT_RETRY_SECONDS)\n"
         "⇥⇥⇥local current = store\n"
         "⇥⇥⇥if running and current ~= nil then\n"
         "⇥⇥⇥⇥for _, player in Players:GetPlayers() do\n"
         "⇥⇥⇥⇥⇥if DataService:IsLoaded(player) then\n"
         "⇥⇥⇥⇥⇥⇥local ok, err = pcall(current.RetryTokensAsync, current, player)\n"
         "⇥⇥⇥⇥⇥⇥if not ok then\n"
         "⇥⇥⇥⇥⇥⇥⇥log:Warn(\"gift retry for %s failed: %s\", player.Name, tostring(err))\n"
         "⇥⇥⇥⇥⇥⇥end\n"
         "⇥⇥⇥⇥⇥end\n"
         "⇥⇥⇥⇥end\n"
         "⇥⇥⇥end\n"
         "⇥⇥end\n"
         "⇥end))\n"),
        ("function StoreService:Stop()\n⇥running = false -- receipts arriving during shutdown are left for the next server (NotProcessedYet)\n",
         "function StoreService:Stop()\n⇥running = false -- receipts arriving during shutdown are left for the next server (NotProcessedYet)\n"
         "⇥stopped = true -- (audit 2026-11-12, server_meta#27)\n"),
        ("function StoreService:ProcessReceipt(receiptInfo: any): Enum.ProductPurchaseDecision\n⇥local current = store\n⇥if current == nil or not running then\n",
         "function StoreService:ProcessReceipt(receiptInfo: any): Enum.ProductPurchaseDecision\n⇥local current = store\n"
         "⇥-- (audit 2026-11-12, server_meta#27) a receipt that arrives between Init and Start waits for Start (RECEIPT_START_WAIT s\n"
         "⇥-- at most) instead of going back to Roblox until the player's next join\n"
         "⇥if current ~= nil and not running and not stopped then\n"
         "⇥⇥local deadline = os.clock() + RECEIPT_START_WAIT\n"
         "⇥⇥while not running and not stopped and os.clock() < deadline do\n"
         "⇥⇥⇥task.wait(0.25)\n"
         "⇥⇥end\n"
         "⇥end\n"
         "⇥if current == nil or not running then\n"),
    ]),
    # client_ui_hud#9 (lead 22:2xZ, for audit-hud-ui): RewardGranted carries the round's MatchId
    (S + "ProgressionService.Progression", "pull", [
        ("⇥if self._sendReward then\n"
         "⇥⇥self._sendReward(player, {\n"
         "⇥⇥⇥Xp = gainedXp,\n"
         "⇥⇥⇥Currency = currencyGained,\n"
         "⇥⇥⇥Lines = boostedLines(reward, extraXp),\n"
         "⇥⇥⇥LeveledUp = levelsGained > 0,\n"
         "⇥⇥})\n"
         "⇥end\n",
         "⇥if self._sendReward then\n"
         "⇥⇥local payload: RewardGranted = {\n"
         "⇥⇥⇥Xp = gainedXp,\n"
         "⇥⇥⇥Currency = currencyGained,\n"
         "⇥⇥⇥Lines = boostedLines(reward, extraXp),\n"
         "⇥⇥⇥LeveledUp = levelsGained > 0,\n"
         "⇥⇥}\n"
         "⇥⇥-- (audit 2026-11-12, client_ui_hud#9) the round's MatchId: an optional field the results screen matches rewards by\n"
         "⇥⇥;(payload :: any).MatchId = matchId\n"
         "⇥⇥self._sendReward(player, payload)\n"
         "⇥end\n"),
    ]),
    ("ServerStorage.Tests.Data.Progression.spec", "tests", [
        ("⇥⇥⇥t.expect(alpha.Payload).toEqual({\n⇥⇥⇥⇥Xp = 2300,\n",
         "⇥⇥⇥t.expect(alpha.Payload).toEqual({\n⇥⇥⇥⇥MatchId = \"m-1\", -- (audit 2026-11-12, client_ui_hud#9)\n⇥⇥⇥⇥Xp = 2300,\n"),
        ("⇥⇥⇥t.expect(env.Sent[1].Payload).toEqual({\n⇥⇥⇥⇥Xp = 1400,\n",
         "⇥⇥⇥t.expect(env.Sent[1].Payload).toEqual({\n⇥⇥⇥⇥MatchId = \"m-late\", -- (audit 2026-11-12, client_ui_hud#9)\n⇥⇥⇥⇥Xp = 1400,\n"),
    ]),
    # specs (bases: tests/, 12:25Z; checked live in window 2)
    ("ServerStorage.Tests.Shop.ShopGems.spec", "tests", [
        ("⇥⇥⇥t.expect(last(results(env, alpha)).CoinBalance).toBe(ProgressionConfig.CurrencyMax)\n⇥⇥end)\n\n"
         "⇥⇥t.it(\"runs Studio test purchases of coin packs and gem packs 4-5 (Simulated); live servers refuse NoProduct\", function()\n",
         "⇥⇥⇥t.expect(last(results(env, alpha)).CoinBalance).toBe(ProgressionConfig.CurrencyMax)\n⇥⇥end)\n\n"
         "⇥⇥t.it(\"(audit 2026-11-12, server_meta#29) refuses a pack that would pass the cap before its prompt (BalanceFull)\", function()\n"
         "⇥⇥⇥local env = setup()\n"
         "⇥⇥⇥local alpha = join(env, 1)\n"
         "⇥⇥⇥env.Studio = true -- even a Studio test purchase is refused first\n"
         "⇥⇥⇥give(env, alpha, { Currency = ProgressionConfig.CurrencyMax - 100 })\n"
         "⇥⇥⇥local ok, reason = env.Store:HandleRequestAsync(alpha, { Kind = \"Pack\", PackId = \"Coins5000\" })\n"
         "⇥⇥⇥t.expect(ok).toBe(false)\n"
         "⇥⇥⇥t.expect(reason).toBe(\"BalanceFull\")\n"
         "⇥⇥⇥t.expect(dataOf(env, alpha).Currency).toBe(ProgressionConfig.CurrencyMax - 100)\n"
         "⇥⇥⇥give(env, alpha, { Gems = Gems.Max - 10 })\n"
         "⇥⇥⇥t.expect((select(2, env.Store:HandleRequestAsync(alpha, { Kind = \"Pack\", PackId = \"Gems6500\" })))).toBe(\"BalanceFull\")\n"
         "⇥⇥⇥t.expect(Gems.get(dataOf(env, alpha))).toBe(Gems.Max - 10)\n"
         "⇥⇥⇥t.expect(#env.Prompts).toBe(0)\n"
         "⇥⇥⇥give(env, alpha, { Currency = 0, Gems = 0 }) -- a pack that fits is sold as before\n"
         "⇥⇥⇥t.expect((env.Store:HandleRequestAsync(alpha, { Kind = \"Pack\", PackId = \"Coins5000\" }))).toBe(true)\n"
         "⇥⇥end)\n\n"
         "⇥⇥t.it(\"runs Studio test purchases of coin packs and gem packs 4-5 (Simulated); live servers refuse NoProduct\", function()\n"),
    ]),
    ("ServerStorage.Tests.Shop.ShopGifts.spec", "tests", [
        ("⇥⇥⇥t.expect(dataOf(env, alpha).GiftTokens).toEqual({})\n⇥⇥end)\n⇥end)\n\n⇥t.describe(\"GiftCheck (D41)\", function()\n",
         "⇥⇥⇥t.expect(dataOf(env, alpha).GiftTokens).toEqual({})\n⇥⇥end)\n\n"
         "⇥⇥t.it(\"(audit 2026-11-12, server_meta#26) a paid gift receipt still fits when the buyer holds MaxGiftTokens tokens\", function()\n"
         "⇥⇥⇥local env = setup()\n"
         "⇥⇥⇥local alpha = join(env, 1)\n"
         "⇥⇥⇥local bravo = join(env, 2)\n"
         "⇥⇥⇥t.expect((env.Store:HandleRequestAsync(alpha, { Kind = \"Gift\", PackId = \"Coins5000\", RecipientUserId = 2 }))).toBe(true)\n"
         "⇥⇥⇥env.Store:OnPromptFinished(alpha, 9002, true)\n"
         "⇥⇥⇥-- the buyer's tokens filled up while the prompt was open\n"
         "⇥⇥⇥env.Server.Manager:Update(alpha, function(profile)\n"
         "⇥⇥⇥⇥for index = 1, ProfileSchema.MaxGiftTokens do\n"
         "⇥⇥⇥⇥⇥table.insert(profile.GiftTokens, { BundleId = \"Pack:Gems500\", PurchaseId = \"t-\" .. index, At = 1, RecipientUserId = 777 })\n"
         "⇥⇥⇥⇥end\n"
         "⇥⇥⇥end)\n"
         "⇥⇥⇥t.expect(ProfileSchema.MaxGiftTokensStored > ProfileSchema.MaxGiftTokens).toBe(true)\n"
         "⇥⇥⇥t.expect(env.Store:ProcessReceipt(receipt(alpha, 9002, \"p-full\"))).toBe(GRANTED)\n"
         "⇥⇥⇥t.expect(dataOf(env, bravo).Currency).toBe(5000) -- delivered\n"
         "⇥⇥end)\n\n"
         "⇥⇥t.it(\"(audit 2026-11-12, server_meta#28) looks up a recipient outside this server at most once per GiftLookupGap s\", function()\n"
         "⇥⇥⇥local env = setup()\n"
         "⇥⇥⇥local alpha = join(env, 1)\n"
         "⇥⇥⇥t.expect((env.Store:HandleRequestAsync(alpha, { Kind = \"Gift\", DealId = \"DealAK\", RecipientUserId = 5005 }))).toBe(true)\n"
         "⇥⇥⇥env.Store:OnPromptFinished(alpha, 9101, false) -- closed without buying\n"
         "⇥⇥⇥t.expect((select(2, env.Store:HandleRequestAsync(alpha, { Kind = \"Gift\", DealId = \"DealAK\", RecipientUserId = 5006 })))).toBe(\"TryAgain\")\n"
         "⇥⇥⇥join(env, 2)\n"
         "⇥⇥⇥t.expect((env.Store:HandleRequestAsync(alpha, { Kind = \"Gift\", DealId = \"DealAK\", RecipientUserId = 2 }))).toBe(true) -- here: no lookup\n"
         "⇥⇥⇥env.Store:OnPromptFinished(alpha, 9101, false)\n"
         "⇥⇥⇥env.Server.Clock.Wait(3)\n"
         "⇥⇥⇥t.expect((env.Store:HandleRequestAsync(alpha, { Kind = \"Gift\", DealId = \"DealAK\", RecipientUserId = 5006 }))).toBe(true)\n"
         "⇥⇥end)\n"
         "⇥end)\n\n⇥t.describe(\"GiftCheck (D41)\", function()\n"),
    ]),
    ("ServerStorage.Tests.Data.StoreService.spec", "tests", [
        ("local GiftInbox = require(Services.StoreService.GiftInbox)\n",
         "local GiftInbox = require(Services.StoreService.GiftInbox)\n"
         "local ProfileSchema = require(Services.DataService.ProfileSchema) -- (audit 2026-11-12)\n"),
        ("⇥⇥⇥local _, second = env.Store:HandleRequestAsync(alpha, { Kind = \"Gift\", BundleId = \"Koi\", RecipientUserId = 5005 })\n",
         "⇥⇥⇥env.Server.Clock.Wait(3) -- (audit 2026-11-12, server_meta#28) one lookup of a recipient elsewhere per GiftLookupGap s\n"
         "⇥⇥⇥local _, second = env.Store:HandleRequestAsync(alpha, { Kind = \"Gift\", BundleId = \"Koi\", RecipientUserId = 5005 })\n"),
        ("⇥⇥⇥env.Server.Store:FailNext(1)\n⇥⇥⇥local _, third = ",
         "⇥⇥⇥env.Server.Clock.Wait(3)\n⇥⇥⇥env.Server.Store:FailNext(1)\n⇥⇥⇥local _, third = "),
        ("⇥t.describe(\"receipts\", function()\n",
         "⇥t.describe(\"receipts\", function()\n"
         "⇥⇥t.it(\"(audit 2026-11-12, server_meta#25) a bought bundle owned meanwhile becomes a token up to MaxGiftTokensStored, never nothing\", function()\n"
         "⇥⇥⇥local env = setup()\n"
         "⇥⇥⇥local alpha = join(env, 1)\n"
         "⇥⇥⇥t.expect(env.Store:ProcessReceipt(receipt(alpha, 1001, \"own-1\"))).toBe(GRANTED) -- owns Koi now\n"
         "⇥⇥⇥env.Server.Manager:Update(alpha, function(profile)\n"
         "⇥⇥⇥⇥for index = 1, ProfileSchema.MaxGiftTokensStored do\n"
         "⇥⇥⇥⇥⇥table.insert(profile.GiftTokens, { BundleId = \"Koi\", PurchaseId = \"t-\" .. index, At = 1 })\n"
         "⇥⇥⇥⇥end\n"
         "⇥⇥⇥end)\n"
         "⇥⇥⇥t.expect(env.Store:ProcessReceipt(receipt(alpha, 1001, \"p-full\"))).toBe(NOT_YET) -- left for later, never granted as nothing\n"
         "⇥⇥⇥t.expect(table.find(dataOf(env, alpha).Receipts, \"p-full\")).toBeNil()\n"
         "⇥⇥⇥env.Server.Manager:Update(alpha, function(profile)\n"
         "⇥⇥⇥⇥for _ = 1, ProfileSchema.MaxGiftTokensStored - ProfileSchema.MaxGiftTokens do\n"
         "⇥⇥⇥⇥⇥table.remove(profile.GiftTokens)\n"
         "⇥⇥⇥⇥end\n"
         "⇥⇥⇥end)\n"
         "⇥⇥⇥t.expect(env.Store:ProcessReceipt(receipt(alpha, 1001, \"p-full\"))).toBe(GRANTED) -- MaxGiftTokens held: it still fits\n"
         "⇥⇥⇥t.expect(#dataOf(env, alpha).GiftTokens).toBe(ProfileSchema.MaxGiftTokens + 1)\n"
         "⇥⇥end)\n\n"),
    ]),
]

lua = [
    "local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()",
    "local APPLY = true",
    "local out = {}",
    "local jobs = {",
]
os.makedirs(os.path.join(ROOT, "staged_g"), exist_ok=True)
for path, base_dir, hunks in JOBS:
    raw = open(os.path.join(ROOT, base_dir, path + ".lua"), "rb").read()
    text = raw.decode("utf-8")
    assert TAB not in text
    before = checksum(raw)
    for i, (old, new) in enumerate(hunks, 1):
        o, n = old.replace(TAB, "\t"), new.replace(TAB, "\t")
        a = text.find(o)
        assert a >= 0, f"{path} hunk {i}: not found"
        assert text.find(o, a + len(o)) < 0, f"{path} hunk {i}: matches twice"
        text = text[:a] + n + text[a + len(o):]
    out = text.encode("utf-8")
    after = checksum(out)
    with open(os.path.join(ROOT, "staged_g", path + ".lua"), "wb") as f:
        f.write(out)
    lua.append(f'{{ "{path}", {before}, {after}, {{')
    for old, new in hunks:
        assert "]==]" not in old + new and not old.startswith("\n") and not new.startswith("\n")
        lua.append(f"\t{{ [==[{old}]==], [==[{new}]==] }},")
    lua.append("} },")
    print(f"{path}: {len(raw)} -> {len(out)} bytes {before} -> {after}")
lua += [
    "}",
    "for _, j in jobs do",
    "\tlocal r = H.splice(j[1], j[2], j[4], false)",
    '\tlocal want = "-> " .. tostring(j[3])',
    '\tassert(string.sub(r, -#want) == want, "unexpected: " .. r)',
    "\tif not APPLY then table.insert(out, r) end",
    "end",
    "if APPLY then",
    "\tfor _, j in jobs do",
    "\t\ttable.insert(out, H.splice(j[1], j[2], j[4], true))",
    "\tend",
    "end",
    'return table.concat(out, "\\n")',
]
chunk = "\n".join(lua)
with open(os.path.join(SCRATCH, "batch_G_store.lua"), "w", encoding="utf-8") as f:
    f.write(chunk)
print(f"batch_G_store.lua {len(chunk.encode('utf-8'))} bytes")
