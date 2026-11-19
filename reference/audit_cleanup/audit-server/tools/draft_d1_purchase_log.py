#!/usr/bin/env python3
"""Draft D1 (DECISIONS_OVERNIGHT.md row 1, finding server_meta#5): a capped, server-only PurchaseLog in the profile.

One row per Robux purchase the BUYER made, { At, PurchaseId, ProductId, Robux, Kind, Id, Grant }, written by the new
StoreService/Store.logPurchase inside the same profile update that records the buyer's receipt (bundle Buy, bundle Gift,
Pack, Deal, pack / deal Gift incl. a tier refund). Robux = the receipt's CurrencySpent (never read before), passed to the
four grant functions as a new trailing `robux: number?` argument. Recipient "gift:" receipts get no row. Cap
ProfileSchema.MaxPurchaseLog = MaxReceipts (200), oldest dropped first, like the receipts.

Schema: v14 = a VERSION-ONLY step (Migrations v13ToV14, like v12ToV13). reconcile turns an absent log into {} WITHOUT a
repair and validate accepts it absent (the SkinByGun / Gems pattern), so the migrated golden profiles and every
`loaded.Repairs == {}` / chain `expected` table in the specs stay as they are; only the version pins move 13 -> 14.
toView lists its fields one by one, so the log never reaches the client (checked by the new spec).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_d1_purchase_log.py
Text uses "⇥" for every tab.

ResetData.spec: this session's own Audit/Server spec has no instance-named copy; its live text is specs/ResetData.spec.lua
(2595804747, 10487 B = CHANGES.md). check_draft opens <base>/<path>.lua, so that job's path is a str whose `+ ".lua"`
names the specs/ file (and staged_d1/ResetData.spec.lua); the batch and the printout still use the instance path.
"""

NAME = "D1"

S = "ServerScriptService.Server.Services."
T = "ServerStorage.Tests."
NOTE = "(audit 2026-11-13, decision 1)"


class _SpecsCopy(str):
    """An Audit/Server spec this session pushed: its local copy is specs/<Name>.spec.lua (see the docstring)."""

    def __add__(self, suffix):
        parts = str(self).split(".")
        return parts[-2] + "." + parts[-1] + suffix


# ---------------------------------------------------------------------------------------------------------------------
# DataService/Migrations (pull/ is its only copy): v13 -> v14, version only
# ---------------------------------------------------------------------------------------------------------------------
MIGRATIONS = (S + "DataService.Migrations", "pull", [
    ("⇥     FutureVersion (\"Please rejoin\") instead. RULE: every new top-level profile field bumps the version.\n",
     "⇥     FutureVersion (\"Please rejoin\") instead. RULE: every new top-level profile field bumps the version.\n"
     "⇥  14 (audit 2026-11-13, decision 1, server_meta#5) only the version moves: + PurchaseLog (the server-only Robux\n"
     "⇥     purchase log, StoreService/Store.logPurchase); ProfileSchema.reconcile gives a profile without one {} (no\n"
     "⇥     repair), and a server before v14 refuses v14 profiles as FutureVersion instead of dropping the log.\n"),
    ("⇥2026-10-13; step 11 -> 12: InkShot Settings build, session settings-rebind, 2026-10-15; step 12 -> 13: live audit,\n"
     "⇥2026-11-06).\n",
     "⇥2026-10-13; step 11 -> 12: InkShot Settings build, session settings-rebind, 2026-10-15; step 12 -> 13: live audit,\n"
     "⇥2026-11-06; step 13 -> 14: audit-server, 2026-11-13).\n"),
    ("Migrations.CurrentVersion = 13\n",
     f"Migrations.CurrentVersion = 14 -- {NOTE} v13 -> v14: the PurchaseLog (version only)\n"),
    ("⇥data.SchemaVersion = 13\n⇥return data\nend\n",
     "⇥data.SchemaVersion = 13\n⇥return data\nend\n"
     "\n"
     "--[[\n"
     "⇥v13 -> v14 (audit 2026-11-13, decision 1; reference/audit_cleanup/findings/server_meta.md #5). The capped, server-only\n"
     "⇥PurchaseLog is new. Nothing to back-fill (older purchases are only in Receipts): only the version moves, like v12ToV13;\n"
     "⇥ProfileSchema.reconcile gives a profile without one {} without a repair. Servers before v14 refuse v14 profiles as\n"
     "⇥FutureVersion instead of dropping the log on their first save. `data` is run()'s private copy.\n"
     "]]\n"
     "local function v13ToV14(data: { [string]: any }, _context: MigrationContext): { [string]: any }\n"
     "⇥data.SchemaVersion = 14\n"
     "⇥return data\n"
     "end\n"),
    ("⇥[12] = v12ToV13, -- (live audit: version-only bump that protects SkinByGun / Gems / Missions, 2026-11-06)\n",
     "⇥[12] = v12ToV13, -- (live audit: version-only bump that protects SkinByGun / Gems / Missions, 2026-11-06)\n"
     f"⇥[13] = v13ToV14, -- {NOTE} version-only bump that protects the PurchaseLog\n"),
])

# ---------------------------------------------------------------------------------------------------------------------
# DataService/ProfileSchema (after/): the field, its bounds, new / reconcile / validate; toView untouched (server-only)
# ---------------------------------------------------------------------------------------------------------------------
PURCHASE_LOG_FNS = (
    "\n"
    f"-- (v14, {NOTE[1:]} The fields of one stored PurchaseLog row.\n"
    "local PURCHASE_LOG_FIELDS: { [string]: boolean } = {\n"
    "⇥At = true,\n"
    "⇥PurchaseId = true,\n"
    "⇥ProductId = true,\n"
    "⇥Robux = true,\n"
    "⇥Kind = true,\n"
    "⇥Id = true,\n"
    "⇥Grant = true,\n"
    "}\n"
    "\n"
    "-- (v14) One stored PurchaseLog row, strictly (StoreService/Store.logPurchase writes only rows like this).\n"
    "local function validPurchaseLogEntry(value: any): boolean\n"
    "⇥if type(value) ~= \"table\" then\n"
    "⇥⇥return false\n"
    "⇥end\n"
    "⇥for key in value do\n"
    "⇥⇥if not PURCHASE_LOG_FIELDS[key] then\n"
    "⇥⇥⇥return false\n"
    "⇥⇥end\n"
    "⇥end\n"
    "⇥return MathUtil.isFinite(value.At)\n"
    "⇥⇥and value.At >= 0\n"
    "⇥⇥and Util.isShortString(value.PurchaseId, ProfileSchema.ReceiptIdLength)\n"
    "⇥⇥and Util.isInteger(value.ProductId)\n"
    "⇥⇥and value.ProductId >= 0\n"
    "⇥⇥and Util.isInteger(value.Robux)\n"
    "⇥⇥and value.Robux >= 0\n"
    "⇥⇥and Util.isShortString(value.Kind, ProfileSchema.PurchaseLogTextLength)\n"
    "⇥⇥and Util.isShortString(value.Id, ProfileSchema.PurchaseLogTextLength)\n"
    "⇥⇥and Util.isShortString(value.Grant, ProfileSchema.PurchaseLogTextLength)\n"
    "end\n"
    "\n"
    "-- (v14) The purchase log: each row normalised (unknown fields dropped, a bad time -> now, a bad product id / Robux -> 0)\n"
    "-- and kept only when readable (PurchaseId, Kind, Id, Grant short strings); the newest MaxPurchaseLog kept, oldest first.\n"
    "local function reconcilePurchaseLog(raw: any, now: number): { PurchaseLogEntry }\n"
    "⇥local list: { PurchaseLogEntry } = {}\n"
    "⇥if type(raw) ~= \"table\" then\n"
    "⇥⇥return list\n"
    "⇥end\n"
    "⇥for _, value in ipairs(raw) do\n"
    "⇥⇥if type(value) == \"table\" then\n"
    "⇥⇥⇥local candidate = {\n"
    "⇥⇥⇥⇥At = if MathUtil.isFinite(value.At) and value.At >= 0 then value.At else now,\n"
    "⇥⇥⇥⇥PurchaseId = value.PurchaseId,\n"
    "⇥⇥⇥⇥ProductId = wholeInRange(value.ProductId, 0, math.huge) or 0,\n"
    "⇥⇥⇥⇥Robux = wholeInRange(value.Robux, 0, math.huge) or 0,\n"
    "⇥⇥⇥⇥Kind = value.Kind,\n"
    "⇥⇥⇥⇥Id = value.Id,\n"
    "⇥⇥⇥⇥Grant = value.Grant,\n"
    "⇥⇥⇥}\n"
    "⇥⇥⇥if validPurchaseLogEntry(candidate) then\n"
    "⇥⇥⇥⇥table.insert(list, (candidate :: any) :: PurchaseLogEntry)\n"
    "⇥⇥⇥end\n"
    "⇥⇥end\n"
    "⇥end\n"
    "⇥while #list > ProfileSchema.MaxPurchaseLog do\n"
    "⇥⇥table.remove(list, 1)\n"
    "⇥end\n"
    "⇥return list\n"
    "end\n"
)

VALIDATE_LOG_FN = (
    f"-- (v14, {NOTE[1:]} PurchaseLog: absent (a migrated profile not reconciled yet) or an array of at most\n"
    "-- MaxPurchaseLog rows { At, PurchaseId, ProductId, Robux, Kind, Id, Grant }.\n"
    "local function validatePurchaseLog(data: any): (boolean, string?)\n"
    "⇥local log = data.PurchaseLog\n"
    "⇥if log == nil then\n"
    "⇥⇥return true, nil\n"
    "⇥end\n"
    "⇥if not Util.isArray(log) or #log > ProfileSchema.MaxPurchaseLog then\n"
    "⇥⇥return false, string.format(\"PurchaseLog must be an array of at most %d\", ProfileSchema.MaxPurchaseLog)\n"
    "⇥end\n"
    "⇥for index, entry in log do\n"
    "⇥⇥if not validPurchaseLogEntry(entry) then\n"
    "⇥⇥⇥return false, string.format(\"PurchaseLog[%d] must be { At, PurchaseId, ProductId, Robux, Kind, Id, Grant }\", index)\n"
    "⇥⇥end\n"
    "⇥end\n"
    "⇥return true, nil\n"
    "end\n"
    "\n"
)

PROFILE_SCHEMA = (S + "DataService.ProfileSchema", "after", [
    ("⇥    MissionsStore's. The owner view carries it as ProfileView.Missions (Shared/Missions/MissionsView; nil until drawn).\n",
     "⇥    MissionsStore's. The owner view carries it as ProfileView.Missions (Shared/Missions/MissionsView; nil until drawn).\n"
     "(audit 2026-11-13, decision 1, server_meta#5: v14, a version-only bump, Migrations v13ToV14; StoreService/Store.logPurchase\n"
     "is its only writer, inside the update that records the buyer's receipt)\n"
     "⇥  PurchaseLog = { { At, PurchaseId, ProductId, Robux, Kind, Id, Grant } } (one row per Robux purchase the player made:\n"
     "⇥    the receipt's PurchaseId and ProductId, Robux = its CurrencySpent, Kind \"Buy\" | \"Gift\" | \"Pack\" | \"Deal\", Id the\n"
     "⇥    bundle / pack / deal id or the gift's ref, Grant a short text: the bundle id, the deal's skin id, \"Gems:<n>\",\n"
     "⇥    \"Coins:<n>\", \"GiftToken\" or \"Refund:<gems>\"; the newest MaxPurchaseLog (= MaxReceipts), oldest first). A profile\n"
     "⇥    saved before v14 has none: reconcile makes it {} WITHOUT a repair and validate accepts it absent. reconcile drops\n"
     "⇥    unreadable rows (a bad time -> now, a bad number -> 0) and trims the log; validate refuses anything else.\n"
     "⇥    Server-only: the owner view never carries it (support requests and refund notices are matched against it).\n"),
    ("⇥Refund: number, -- coins refunded (0 unless Dupe)\n}\n",
     "⇥Refund: number, -- coins refunded (0 unless Dupe)\n}\n"
     "\n"
     f"-- (v14, {NOTE[1:]} One Robux purchase in the PurchaseLog (StoreService/Store.logPurchase appends; oldest first).\n"
     "export type PurchaseLogEntry = {\n"
     "⇥At: number, -- unix seconds\n"
     "⇥PurchaseId: string, -- the receipt's PurchaseId (also in Receipts)\n"
     "⇥ProductId: number, -- the developer product bought (0 = a Studio test purchase)\n"
     "⇥Robux: number, -- the receipt's CurrencySpent\n"
     "⇥Kind: string, -- \"Buy\" (a bundle), \"Gift\" (a bundle / deal / pack gift), \"Pack\", \"Deal\"\n"
     "⇥Id: string, -- the bundle / pack / deal id, or the gift's ref (\"Deal:<id>\" / \"Pack:<id>\"; \"Tier:<rarity>\" refunded)\n"
     "⇥Grant: string, -- the bundle id, the deal's skin id, \"Gems:<n>\", \"Coins:<n>\", \"GiftToken\", \"Refund:<gems>\"\n"
     "}\n"),
    ("⇥Missions: any?, -- (2026-11-04, Missions build; additive at v12) dailies, specials, RESET, track (Shared/Missions/MissionsStore)\n",
     "⇥Missions: any?, -- (2026-11-04, Missions build; additive at v12) dailies, specials, RESET, track (Shared/Missions/MissionsStore)\n"
     f"⇥PurchaseLog: {{ PurchaseLogEntry }}?, -- (v14, {NOTE[1:]} the Robux purchases, oldest first (server-only)\n"),
    ("ProfileSchema.MaxGems = ProgressionConfig.CurrencyMax\n",
     "ProfileSchema.MaxGems = ProgressionConfig.CurrencyMax\n"
     f"-- {NOTE} PurchaseLog bounds (StoreService reads them): the purchases logged (as many as the receipts\n"
     "-- kept), the longest Kind / Id / Grant text.\n"
     "ProfileSchema.MaxPurchaseLog = ProfileSchema.MaxReceipts\n"
     "ProfileSchema.PurchaseLogTextLength = 64\n"),
    ("⇥Missions = true, -- (2026-11-04, Missions build; additive at v12)\n",
     "⇥Missions = true, -- (2026-11-04, Missions build; additive at v12)\n"
     f"⇥PurchaseLog = true, -- (v14, {NOTE[1:]}\n"),
    ("⇥⇥Gems = 0, -- (2026-11-04, Shop build) no gems\n",
     "⇥⇥Gems = 0, -- (2026-11-04, Shop build) no gems\n"
     f"⇥⇥PurchaseLog = {{}}, -- (v14, {NOTE[1:]} no Robux purchase yet\n"),
    ("⇥while #list > ProfileSchema.MaxCrateLog do\n⇥⇥table.remove(list, 1)\n⇥end\n⇥return list\nend\n",
     "⇥while #list > ProfileSchema.MaxCrateLog do\n⇥⇥table.remove(list, 1)\n⇥end\n⇥return list\nend\n" + PURCHASE_LOG_FNS),
    ("⇥note(\"Missions\", data.Missions ~= nil and missionsChanged)\n",
     "⇥note(\"Missions\", data.Missions ~= nil and missionsChanged)\n"
     f"⇥-- (v14, {NOTE[1:]} the Robux purchase log: absent (saved before v14) becomes {{}} without a repair\n"
     "⇥local purchaseLog = reconcilePurchaseLog(data.PurchaseLog, now)\n"
     "⇥note(\"PurchaseLog\", data.PurchaseLog ~= nil and not Util.deepEqual(purchaseLog, data.PurchaseLog))\n"),
    ("⇥⇥Missions = missions, -- (2026-11-04, Missions build)\n",
     "⇥⇥Missions = missions, -- (2026-11-04, Missions build)\n"
     f"⇥⇥PurchaseLog = purchaseLog, -- (v14, {NOTE[1:]}\n"),
    ("-- (v9, weapons screen) Passives: at most MaxPassiveWeapons item ids -> arrays of at most PassiveConfig.Slots unique passive\n",
     VALIDATE_LOG_FN
     + "-- (v9, weapons screen) Passives: at most MaxPassiveWeapons item ids -> arrays of at most PassiveConfig.Slots unique passive\n"),
    ("⇥if not missionsOk then\n⇥⇥return false, missionsReason\n⇥end\n",
     "⇥if not missionsOk then\n⇥⇥return false, missionsReason\n⇥end\n"
     f"⇥local purchaseLogOk, purchaseLogReason = validatePurchaseLog(data) -- (v14, {NOTE[1:]}\n"
     "⇥if not purchaseLogOk then\n"
     "⇥⇥return false, purchaseLogReason\n"
     "⇥end\n"),
])

# ---------------------------------------------------------------------------------------------------------------------
# StoreService/Store (after/; the Shop v2 peer's file): logPurchase + one call per BUYER-side receipt + CurrencySpent
# ---------------------------------------------------------------------------------------------------------------------
LOG_PURCHASE_FN = (
    "\n"
    f"-- {NOTE[:-1]}, server_meta#5) Logs one Robux purchase in the BUYER's PurchaseLog (server-only, profile v14):\n"
    "-- row = { At, PurchaseId, ProductId, Robux (the receipt's CurrencySpent), Kind, Id, Grant }; the newest\n"
    "-- ProfileSchema.MaxPurchaseLog are kept, like the receipts. Call it in the update that records the buyer's receipt (never\n"
    "-- for a recipient's \"gift:\" receipt). Numbers are made whole (a bad one 0) and text is cut to\n"
    "-- ProfileSchema.PurchaseLogTextLength (\"?\" when empty), so a row always passes ProfileSchema.validate: the log can never\n"
    "-- fail the grant it records.\n"
    "function Store.logPurchase(profile: any, row: { [string]: any })\n"
    "⇥local function whole(value: any): number\n"
    "⇥⇥return if type(value) == \"number\" and value >= 0 and value < math.huge then math.floor(value) else 0\n"
    "⇥end\n"
    "⇥local function text(value: any): string\n"
    "⇥⇥local cut = if value == nil then \"\" else string.sub(tostring(value), 1, ProfileSchema.PurchaseLogTextLength)\n"
    "⇥⇥return if cut == \"\" then \"?\" else cut\n"
    "⇥end\n"
    "⇥if type(profile.PurchaseLog) ~= \"table\" then\n"
    "⇥⇥profile.PurchaseLog = {}\n"
    "⇥end\n"
    "⇥local log: { any } = profile.PurchaseLog\n"
    "⇥table.insert(log, {\n"
    "⇥⇥At = whole(row.At),\n"
    "⇥⇥PurchaseId = row.PurchaseId,\n"
    "⇥⇥ProductId = whole(row.ProductId),\n"
    "⇥⇥Robux = whole(row.Robux),\n"
    "⇥⇥Kind = text(row.Kind),\n"
    "⇥⇥Id = text(row.Id),\n"
    "⇥⇥Grant = text(row.Grant),\n"
    "⇥})\n"
    "⇥while #log > ProfileSchema.MaxPurchaseLog do\n"
    "⇥⇥table.remove(log, 1)\n"
    "⇥end\n"
    "end\n"
)

ROBUX_ARG = f"-- {NOTE} `robux` = the receipt's CurrencySpent, for the buyer's PurchaseLog row\n"

STORE = (S + "StoreService.Store", "after", [
    ("⇥while #receipts > ProfileSchema.MaxReceipts do\n⇥⇥table.remove(receipts, 1)\n⇥end\nend\n",
     "⇥while #receipts > ProfileSchema.MaxReceipts do\n⇥⇥table.remove(receipts, 1)\n⇥end\nend\n" + LOG_PURCHASE_FN),
    # bundle Buy
    ("function Store._grantPurchaseAsync(self: Store, player: Player, bundle: Bundle, purchaseId: string, productId: number): Enum.ProductPurchaseDecision\n",
     ROBUX_ARG
     + "function Store._grantPurchaseAsync(self: Store, player: Player, bundle: Bundle, purchaseId: string, productId: number, robux: number?): Enum.ProductPurchaseDecision\n"),
    ("⇥⇥Store.addReceipt(profile, purchaseId)\n⇥⇥return true\n",
     "⇥⇥Store.addReceipt(profile, purchaseId)\n"
     f"⇥⇥local grant = if asToken then \"GiftToken\" else bundle.Id -- {NOTE} the bundle, or the token it became\n"
     "⇥⇥Store.logPurchase(profile, { At = now, PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = \"Buy\", Id = bundle.Id, Grant = grant })\n"
     "⇥⇥return true\n"),
    # bundle Gift
    ("function Store._grantGiftTokenAsync(self: Store, player: Player, bundle: Bundle, purchaseId: string, productId: number): Enum.ProductPurchaseDecision\n",
     ROBUX_ARG
     + "function Store._grantGiftTokenAsync(self: Store, player: Player, bundle: Bundle, purchaseId: string, productId: number, robux: number?): Enum.ProductPurchaseDecision\n"),
    ("⇥⇥Store.addReceipt(profile, purchaseId)\n⇥⇥local recipient: number? = nil\n",
     "⇥⇥Store.addReceipt(profile, purchaseId)\n"
     f"⇥⇥Store.logPurchase(profile, {{ At = now, PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = \"Gift\", Id = bundle.Id, Grant = \"GiftToken\" }}) -- {NOTE}\n"
     "⇥⇥local recipient: number? = nil\n"),
    ("⇥⇥if kind == \"Gift\" then\n"
     "⇥⇥⇥return self:_grantGiftTokenAsync(player, bundle, purchaseId, receipt.ProductId)\n"
     "⇥⇥end\n"
     "⇥⇥return self:_grantPurchaseAsync(player, bundle, purchaseId, receipt.ProductId)\n",
     f"⇥⇥-- {NOTE} + the Robux spent (receipt.CurrencySpent), for the buyer's PurchaseLog\n"
     "⇥⇥if kind == \"Gift\" then\n"
     "⇥⇥⇥return self:_grantGiftTokenAsync(player, bundle, purchaseId, receipt.ProductId, receipt.CurrencySpent)\n"
     "⇥⇥end\n"
     "⇥⇥return self:_grantPurchaseAsync(player, bundle, purchaseId, receipt.ProductId, receipt.CurrencySpent)\n"),
    # packs and deals
    ("function Store._grantShopAsync(self: Store, player: Player, kind: ShopKind, entry: any, purchaseId: string, productId: number): Enum.ProductPurchaseDecision\n",
     ROBUX_ARG
     + "function Store._grantShopAsync(self: Store, player: Player, kind: ShopKind, entry: any, purchaseId: string, productId: number, robux: number?): Enum.ProductPurchaseDecision\n"),
    ("⇥⇥Store.addReceipt(profile, purchaseId)\n⇥⇥coins = amount\n",
     "⇥⇥Store.addReceipt(profile, purchaseId)\n"
     f"⇥⇥Store.logPurchase(profile, {{ At = self._now(), PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = kind, Id = entry.Id, Grant = \"Coins:\" .. tostring(amount) }}) -- {NOTE}\n"
     "⇥⇥coins = amount\n"),
    ("⇥⇥Store.addReceipt(profile, purchaseId)\n⇥⇥gems = amount\n",
     "⇥⇥Store.addReceipt(profile, purchaseId)\n"
     f"⇥⇥-- {NOTE} a gem pack's gems; a deal's skin, or its RefundGems when it was owned meanwhile (amount > 0)\n"
     "⇥⇥local grant = if kind == \"Pack\" then \"Gems:\" .. tostring(amount) elseif amount > 0 then \"Refund:\" .. tostring(amount) else entry.SkinId or entry.Id\n"
     "⇥⇥Store.logPurchase(profile, { At = self._now(), PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = kind, Id = entry.Id, Grant = grant })\n"
     "⇥⇥gems = amount\n"),
    ("⇥⇥return self:_grantShopAsync(player, kind, entry, purchaseId, receipt.ProductId)\n",
     f"⇥⇥return self:_grantShopAsync(player, kind, entry, purchaseId, receipt.ProductId, receipt.CurrencySpent) -- {NOTE} + Robux spent\n"),
    # pack / deal gifts
    ("⇥⇥return self:_grantItemGiftTokenAsync(player, purchaseId, receipt.ProductId, item, tier)\n",
     f"⇥⇥return self:_grantItemGiftTokenAsync(player, purchaseId, receipt.ProductId, item, tier, receipt.CurrencySpent) -- {NOTE} + Robux spent\n"),
    ("function Store._grantItemGiftTokenAsync(self: Store, player: Player, purchaseId: string, productId: number, item: GiftItem?, tier: string?): Enum.ProductPurchaseDecision\n",
     ROBUX_ARG
     + "function Store._grantItemGiftTokenAsync(self: Store, player: Player, purchaseId: string, productId: number, item: GiftItem?, tier: string?, robux: number?): Enum.ProductPurchaseDecision\n"),
    ("⇥⇥⇥balance = Gems.get(profile)\n⇥⇥⇥outcome = \"Refunded\"\n",
     "⇥⇥⇥balance = Gems.get(profile)\n"
     f"⇥⇥⇥Store.logPurchase(profile, {{ At = now, PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = \"Gift\", Id = \"Tier:\" .. tostring(tier), Grant = \"Refund:\" .. tostring(refund) }}) -- {NOTE}\n"
     "⇥⇥⇥outcome = \"Refunded\"\n"),
    ("⇥⇥table.insert(profile.GiftTokens, { BundleId = current.Ref, PurchaseId = purchaseId, At = now, RecipientUserId = recipient })\n",
     "⇥⇥table.insert(profile.GiftTokens, { BundleId = current.Ref, PurchaseId = purchaseId, At = now, RecipientUserId = recipient })\n"
     f"⇥⇥Store.logPurchase(profile, {{ At = now, PurchaseId = purchaseId, ProductId = productId, Robux = robux, Kind = \"Gift\", Id = current.Ref, Grant = \"GiftToken\" }}) -- {NOTE}\n"),
])

# ---------------------------------------------------------------------------------------------------------------------
# AdminService/Commands/resetdata (after/): the log is paid history, kept (behaviour unchanged: unlisted fields are kept)
# ---------------------------------------------------------------------------------------------------------------------
RESETDATA = (S + "AdminService.Commands.resetdata", "after", [
    ("⇥CrateLog = true, -- (audit 2026-11-12) the record of the crate openings (support)\n",
     "⇥CrateLog = true, -- (audit 2026-11-12) the record of the crate openings (support)\n"
     f"⇥PurchaseLog = true, -- {NOTE} the record of the Robux purchases (support, refunds)\n"),
])

# ---------------------------------------------------------------------------------------------------------------------
# Specs that pin v13 or classify every profile field
# ---------------------------------------------------------------------------------------------------------------------
V14_BLOCK = (
    f"⇥-- {NOTE[:-1]}, server_meta#5) the server-only PurchaseLog arrives at v14, a version-only bump like\n"
    "⇥-- v12 -> v13: reconcile gives a profile without one {} (no repair), and servers before v14 refuse v14 profiles as\n"
    "⇥-- FutureVersion instead of dropping the log on their first save. Audit/Server/PurchaseLog checks the log itself.\n"
    "⇥t.describe(\"v13 -> v14 (audit 2026-11-13: the purchase log, version only)\", function()\n"
    "⇥⇥t.it(\"only moves the version: every field of a v13 profile is kept and no log is made up\", function()\n"
    "⇥⇥⇥local before = ProfileV12()\n"
    "⇥⇥⇥before.SchemaVersion = 13\n"
    "⇥⇥⇥before.Gems = 1200\n"
    "⇥⇥⇥before.SkinByGun = { InkAK = \"Koi\" }\n"
    "⇥⇥⇥local data = step(13, before)\n"
    "⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)\n"
    "⇥⇥⇥local expected = ProfileV12()\n"
    "⇥⇥⇥expected.Gems = 1200\n"
    "⇥⇥⇥expected.SkinByGun = { InkAK = \"Koi\" }\n"
    "⇥⇥⇥expected.SchemaVersion = 14\n"
    "⇥⇥⇥t.expect(data).toEqual(expected)\n"
    "⇥⇥⇥t.expect(data.PurchaseLog).toBeNil()\n"
    "⇥⇥end)\n"
    "\n"
    "⇥⇥t.it(\"loads a stored v13 profile with an empty log and no repairs; a stored log is kept as it is\", function()\n"
    "⇥⇥⇥local stored = ProfileV12()\n"
    "⇥⇥⇥stored.SchemaVersion = 13\n"
    "⇥⇥⇥local loaded = ProfileSchema.load(stored, NOW)\n"
    "⇥⇥⇥t.expect(loaded.Error).toBeNil()\n"
    "⇥⇥⇥t.expect(loaded.Migrated).toBe(true)\n"
    "⇥⇥⇥t.expect(loaded.FromVersion).toBe(13)\n"
    "⇥⇥⇥t.expect(loaded.Repairs).toEqual({})\n"
    "⇥⇥⇥local data = loaded.Data :: any\n"
    "⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)\n"
    "⇥⇥⇥t.expect(data.PurchaseLog).toEqual({})\n"
    "⇥⇥⇥t.expect((ProfileSchema.validate(data))).toBe(true)\n"
    "⇥⇥⇥local row = { At = NOW - 60, PurchaseId = \"p-1\", ProductId = 7001, Robux = 99, Kind = \"Pack\", Id = \"Gems500\", Grant = \"Gems:500\" }\n"
    "⇥⇥⇥local current = ProfileCurrent()\n"
    "⇥⇥⇥current.PurchaseLog = { row }\n"
    "⇥⇥⇥local again = ProfileSchema.load(current, NOW)\n"
    "⇥⇥⇥t.expect(again.Error).toBeNil()\n"
    "⇥⇥⇥t.expect(again.Migrated).toBe(false)\n"
    "⇥⇥⇥t.expect(again.Repairs).toEqual({})\n"
    "⇥⇥⇥t.expect((again.Data :: any).PurchaseLog).toEqual({ row })\n"
    "⇥⇥end)\n"
    "⇥end)\n"
    "\n"
)


def _chain(comment: str, fixture: str) -> tuple:
    """A golden fixture's chain run: ToVersion and the expected SchemaVersion 13 -> 14 (nothing else: version only)."""
    old = f"toBe(13){comment}\n⇥⇥⇥local expected = {fixture}()\n⇥⇥⇥expected.SchemaVersion = 13\n"
    return (old, old.replace("toBe(13)", "toBe(14)").replace("SchemaVersion = 13", "SchemaVersion = 14"))


MIGRATIONS_SPEC = (T + "Data.Migrations.spec", "after", [
    ("t.expect(Migrations.CurrentVersion).toBe(13) -- (live audit 2026-11-06) v12 -> v13 only moves the version\n",
     f"t.expect(Migrations.CurrentVersion).toBe(14) -- (live audit 2026-11-06) v12 -> v13 only moves the version; {NOTE} so does v13 -> v14\n"),
    ("t.expect(data.SchemaVersion).toBe(13)\n⇥⇥⇥t.expect(data.WeaponKills).toEqual({}) -- (v5) counting starts at v5\n",
     "t.expect(data.SchemaVersion).toBe(14)\n⇥⇥⇥t.expect(data.WeaponKills).toEqual({}) -- (v5) counting starts at v5\n"),
    ("t.expect(result.ToVersion).toBe(13)\n⇥⇥⇥local data = result.Data\n⇥⇥⇥t.expect(data.SchemaVersion).toBe(13)\n",
     "t.expect(result.ToVersion).toBe(14)\n⇥⇥⇥local data = result.Data\n⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)\n"),
    ("}).Data\n⇥⇥⇥t.expect(data.SchemaVersion).toBe(13)\n",
     "}).Data\n⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)\n"),
    _chain(" -- (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12", "ProfileV5"),
    _chain(" -- (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12", "ProfileV6"),
    _chain(" -- (crates) v7 -> v8 only adds Crates and CrateLog; (weapons screen) v8 -> v9; (Inventory) v9 -> v10; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12", "ProfileV7"),
    _chain(" -- (weapons screen) v8 -> v9 only adds Passives and Seen; (Inventory) v9 -> v10; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12", "ProfileV8"),
    _chain(" -- (Inventory) v9 -> v10 only adds Consumables and Boosts; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12", "ProfileV9"),
    _chain(" -- (Equip frame v2) v10 -> v11 only moves the version; (key rebinding) v11 -> v12", "ProfileV10"),
    _chain(" -- (key rebinding) v11 -> v12 adds KeyBinds", "ProfileV11"),
    ("t.expect(result.ToVersion).toBe(13)\n"
     "⇥⇥⇥local expectedV13 = ProfileV12()\n"
     "⇥⇥⇥expectedV13.SchemaVersion = 13 -- (live audit 2026-11-06) v12 -> v13 only moves the version\n"
     "⇥⇥⇥t.expect(result.Data).toEqual(expectedV13)\n",
     "t.expect(result.ToVersion).toBe(14)\n"
     "⇥⇥⇥local expected = ProfileV12()\n"
     f"⇥⇥⇥expected.SchemaVersion = 14 -- (live audit 2026-11-06) v12 -> v13 only moves the version; {NOTE} so does v13 -> v14\n"
     "⇥⇥⇥t.expect(result.Data).toEqual(expected)\n"),
    ("⇥t.describe(\"other versions\", function()\n",
     V14_BLOCK + "⇥t.describe(\"other versions\", function()\n"),
    ("t.expect(record.Profile.SchemaVersion).toBe(13)\n",
     "t.expect(record.Profile.SchemaVersion).toBe(14)\n"),
])

PROFILE_SCHEMA_SPEC = (T + "Data.ProfileSchema.spec", "after", [
    ("⇥⇥⇥-- v12: key rebinding (nothing rebound); v13: version only (live audit 2026-11-06)\n⇥⇥⇥t.expect(profile.SchemaVersion).toBe(13)\n",
     "⇥⇥⇥-- v12: key rebinding (nothing rebound); v13: version only (live audit 2026-11-06); v14: no Robux purchase logged\n"
     f"⇥⇥⇥-- {NOTE}\n"
     "⇥⇥⇥t.expect(profile.SchemaVersion).toBe(14)\n"
     "⇥⇥⇥t.expect(profile.PurchaseLog).toEqual({})\n"),
])

RECENT_MATCHES_SPEC = (T + "Data.RecentMatches.spec", "tests", [
    ("-> v13 (version only, 2026-11-06)\n⇥⇥⇥t.expect(result.ToVersion).toBe(13)\n⇥⇥⇥local data = result.Data\n⇥⇥⇥t.expect(data.SchemaVersion).toBe(13)\n",
     "-> v13 (version only, 2026-11-06)\n"
     f"⇥⇥⇥-- -> v14 (version only: the purchase log, {NOTE[1:-1]})\n"
     "⇥⇥⇥t.expect(result.ToVersion).toBe(14)\n⇥⇥⇥local data = result.Data\n⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)\n"),
    ("t.expect(record.Profile.SchemaVersion).toBe(13) -- (live audit 2026-11-06) the chain ends at v13\n",
     f"t.expect(record.Profile.SchemaVersion).toBe(14) -- {NOTE} the chain ends at v14\n"),
])

WEAR_SKIN_SPEC = (T + "Data.WearSkin.spec", "tests", [
    ("t.expect(ProfileSchema.CurrentVersion).toBe(13) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse instead of dropping it\n",
     "t.expect(ProfileSchema.CurrentVersion).toBe(14) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse instead of dropping it;"
     f" {NOTE} v14 likewise\n"),
])

STORE_PACKS_SPEC = (T + "Shop.StorePacks.spec", "tests", [
    ("t.expect(ProfileSchema.CurrentVersion).toBe(13) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse instead of dropping Gems\n",
     "t.expect(ProfileSchema.CurrentVersion).toBe(14) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse instead of dropping Gems;"
     f" {NOTE} v14 likewise\n"),
])

RESET_DATA_SPEC = (_SpecsCopy(T + "Audit.Server.ResetData.spec"), "specs", [
    ("local PAID = { \"Boosts\", \"CrateLog\", \"Crates\", \"Consumables\", \"Currency\", \"Gems\", \"GiftTokens\", \"PendingGift\", \"Receipts\" }\n",
     f"-- {NOTE} + PurchaseLog, the record of the Robux purchases (support, refunds)\n"
     "local PAID = { \"Boosts\", \"CrateLog\", \"Crates\", \"Consumables\", \"Currency\", \"Gems\", \"GiftTokens\", \"PendingGift\", \"PurchaseLog\", \"Receipts\" }\n"),
    ("⇥profile.Receipts = { \"r1\", \"gift:p2\" }\n",
     "⇥profile.Receipts = { \"r1\", \"gift:p2\" }\n"
     f"⇥profile.PurchaseLog = {{ -- {NOTE}\n"
     "⇥⇥{ At = NOW - 60, PurchaseId = \"r1\", ProductId = 1001, Robux = 99, Kind = \"Buy\", Id = \"TestBundle\", Grant = \"TestBundle\" },\n"
     "⇥}\n"),
])

JOBS = [
    MIGRATIONS,
    PROFILE_SCHEMA,
    STORE,
    RESETDATA,
    MIGRATIONS_SPEC,
    PROFILE_SCHEMA_SPEC,
    RECENT_MATCHES_SPEC,
    WEAR_SKIN_SPEC,
    STORE_PACKS_SPEC,
    RESET_DATA_SPEC,
]

# ---------------------------------------------------------------------------------------------------------------------
# New spec: Audit/Server/PurchaseLog
# ---------------------------------------------------------------------------------------------------------------------
PURCHASE_LOG_SPEC = """--!strict
-- Audit/Server (2026-11-13) server_meta#5, decision 1: the server-only PurchaseLog, profile schema v14 (Migrations v13ToV14,
-- a version-only bump). One row { At, PurchaseId, ProductId, Robux, Kind, Id, Grant } per Robux purchase, written by
-- StoreService/Store.logPurchase in the update that records the buyer's receipt: logPurchase appends, trims to
-- ProfileSchema.MaxPurchaseLog (the oldest go first) and always writes a valid row; reconcile keeps, trims and defaults the
-- log (absent = {} without a repair) and drops unreadable rows; validate refuses bad rows; the owner view never carries
-- it; a pack receipt through the real Store:ProcessReceipt logs one row with Robux = the receipt's CurrencySpent (a coin
-- pack too; no CurrencySpent = 0), and its replay logs nothing more.

local HttpService = game:GetService("HttpService")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local Migrations = require(Services.DataService.Migrations) :: any
local ProfileSchema = require(Services.DataService.ProfileSchema) :: any
local Store = require(Services.StoreService.Store) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local NOW = 1760000000
local GRANTED = Enum.ProductPurchaseDecision.PurchaseGranted
local ALICE: any = { Name = "Alice", UserId = 2001 }

-- A gem pack and a coin pack (ShopCatalog's shape, as Tests/Shop fakes it); no bundles, no deals.
local GEMS: any = { Id = "TestGems", Currency = "Gems", Gems = 500, Coins = 0, ProductId = 7001, GiftProductId = 0 }
local COINS: any = { Id = "TestCoins", Currency = "Coins", Gems = 0, Coins = 12000, ProductId = 7002, GiftProductId = 0 }

-- One valid log row (index: its time and purchase id).
local function row(index: number): any
⇥return { At = NOW + index, PurchaseId = "p-" .. index, ProductId = 7001, Robux = 99, Kind = "Pack", Id = "TestGems", Grant = "Gems:500" }
end

local function deepCopy(value: any): any
⇥if type(value) ~= "table" then
⇥⇥return value
⇥end
⇥local copy = {}
⇥for key, child in value do
⇥⇥copy[key] = deepCopy(child)
⇥end
⇥return copy
end

-- A DataService-shaped fake over ALICE's loaded profile: every Update runs on a copy that is kept only when
-- ProfileSchema.validate accepts it (as DataService:Update does); every save succeeds.
local function newData(): any
⇥local data: any = { Profile = ProfileSchema.new(NOW - 1000) }
⇥function data.GetData(_player: any): any
⇥⇥return deepCopy(data.Profile)
⇥end
⇥function data.Update(_player: any, mutator: (any) -> ()): (boolean, string?)
⇥⇥local working = deepCopy(data.Profile)
⇥⇥local ok, err = pcall(mutator, working)
⇥⇥if not ok then
⇥⇥⇥return false, "MutatorError: " .. tostring(err)
⇥⇥end
⇥⇥local valid, why = ProfileSchema.validate(working)
⇥⇥if not valid then
⇥⇥⇥return false, "Invalid: " .. tostring(why)
⇥⇥end
⇥⇥data.Profile = working
⇥⇥return true, nil
⇥end
⇥function data.SaveAsync(_player: any): boolean
⇥⇥return true
⇥end
⇥function data.IsSaved(_player: any): boolean
⇥⇥return true
⇥end
⇥function data.CanPersist(_player: any): boolean
⇥⇥return true
⇥end
⇥return data
end

-- The real Store over the fake data, a shop of the two packs and an empty bundle catalog; warnings and errors go to `logs`.
local function newStore(data: any, logs: { string }): any
⇥local shop: any = { PackOrder = { GEMS.Id, COINS.Id } }
⇥function shop.pack(id: string?): any
⇥⇥return if id == GEMS.Id then GEMS elseif id == COINS.Id then COINS else nil
⇥end
⇥function shop.deal(_id: string?): any
⇥⇥return nil
⇥end
⇥function shop.dealsAt(_unix: number): { string }
⇥⇥return {}
⇥end
⇥function shop.dayIndex(unix: number): number
⇥⇥return math.floor(unix / 86400)
⇥end
⇥function shop.ofProduct(productId: number): (any, string?)
⇥⇥if productId == GEMS.ProductId then
⇥⇥⇥return GEMS, "Pack"
⇥⇥elseif productId == COINS.ProductId then
⇥⇥⇥return COINS, "Pack"
⇥⇥end
⇥⇥return nil, nil
⇥end
⇥local catalog: any = { Order = {} }
⇥function catalog.get(_id: string?): any
⇥⇥return nil
⇥end
⇥function catalog.isOnSale(_bundle: any, _now: number): boolean
⇥⇥return false
⇥end
⇥function catalog.ofProduct(_productId: number): (any, string?)
⇥⇥return nil, nil
⇥end
⇥local function record(_self: any, format: string, ...: any)
⇥⇥table.insert(logs, string.format(format, ...))
⇥end
⇥return Store.new({
⇥⇥Data = data,
⇥⇥Inventory = {
⇥⇥⇥GrantCopiesAsync = function(): (boolean, string?, any)
⇥⇥⇥⇥return false, "unused", nil
⇥⇥⇥end,
⇥⇥},
⇥⇥Market = {
⇥⇥⇥Prompt = function(): (boolean, string?)
⇥⇥⇥⇥return false, "unused"
⇥⇥⇥end,
⇥⇥⇥PriceOf = function(): number?
⇥⇥⇥⇥return nil
⇥⇥⇥end,
⇥⇥},
⇥⇥GetPlayer = function(userId: number): any
⇥⇥⇥return if userId == ALICE.UserId then ALICE else nil
⇥⇥end,
⇥⇥Catalog = catalog,
⇥⇥Shop = shop,
⇥⇥Skins = {},
⇥⇥Now = function(): number
⇥⇥⇥return NOW
⇥⇥end,
⇥⇥Log = { Info = function() end, Warn = record, Error = record },
⇥})
end

return function(t: TestKit.Context)
⇥t.describe("PurchaseLog (server_meta#5)", function()
⇥⇥t.it("is profile schema v14: a known field, empty on a new profile, as long as the receipts", function()
⇥⇥⇥t.expect(Migrations.CurrentVersion).toBe(14)
⇥⇥⇥t.expect(ProfileSchema.CurrentVersion).toBe(14)
⇥⇥⇥t.expect(table.find(ProfileSchema.knownFields(), "PurchaseLog") ~= nil).toBe(true)
⇥⇥⇥t.expect(ProfileSchema.new(NOW).PurchaseLog).toEqual({})
⇥⇥⇥t.expect(ProfileSchema.MaxPurchaseLog).toBe(ProfileSchema.MaxReceipts)
⇥⇥end)

⇥⇥t.it("Store.logPurchase appends and keeps the newest MaxPurchaseLog rows, oldest first", function()
⇥⇥⇥local profile = ProfileSchema.new(NOW)
⇥⇥⇥for index = 1, ProfileSchema.MaxPurchaseLog + 3 do
⇥⇥⇥⇥Store.logPurchase(profile, row(index))
⇥⇥⇥end
⇥⇥⇥t.expect(#profile.PurchaseLog).toBe(ProfileSchema.MaxPurchaseLog)
⇥⇥⇥t.expect(profile.PurchaseLog[1]).toEqual(row(4))
⇥⇥⇥t.expect(profile.PurchaseLog[#profile.PurchaseLog]).toEqual(row(ProfileSchema.MaxPurchaseLog + 3))
⇥⇥⇥t.expect((ProfileSchema.validate(profile))).toBe(true)
⇥⇥end)

⇥⇥t.it("Store.logPurchase always writes a valid row: whole numbers (a bad one 0), text cut to PurchaseLogTextLength", function()
⇥⇥⇥local profile = ProfileSchema.new(NOW)
⇥⇥⇥profile.PurchaseLog = nil -- a migrated profile not reconciled yet: the log is made
⇥⇥⇥local long = string.rep("x", ProfileSchema.PurchaseLogTextLength + 10)
⇥⇥⇥Store.logPurchase(profile, { At = NOW + 0.5, PurchaseId = "p-odd", ProductId = 0 / 0, Robux = 79.9, Kind = "Deal", Id = long, Grant = "" })
⇥⇥⇥t.expect(profile.PurchaseLog).toEqual({
⇥⇥⇥⇥{ At = NOW, PurchaseId = "p-odd", ProductId = 0, Robux = 79, Kind = "Deal", Id = string.sub(long, 1, ProfileSchema.PurchaseLogTextLength), Grant = "?" },
⇥⇥⇥})
⇥⇥⇥t.expect((ProfileSchema.validate(profile))).toBe(true)
⇥⇥end)

⇥⇥t.it("reconcile keeps the log, makes a missing one {} without a repair, drops unreadable rows and trims it", function()
⇥⇥⇥local profile = ProfileSchema.new(NOW)
⇥⇥⇥profile.PurchaseLog = { row(1), row(2) }
⇥⇥⇥local kept, keptRepairs = ProfileSchema.reconcile(profile, NOW)
⇥⇥⇥t.expect(kept.PurchaseLog).toEqual({ row(1), row(2) })
⇥⇥⇥t.expect(keptRepairs).toEqual({})
⇥⇥⇥local before = ProfileSchema.new(NOW)
⇥⇥⇥before.PurchaseLog = nil
⇥⇥⇥t.expect((ProfileSchema.validate(before))).toBe(true) -- absent is valid (Migrations.run output)
⇥⇥⇥local filled, filledRepairs = ProfileSchema.reconcile(before, NOW)
⇥⇥⇥t.expect(filled.PurchaseLog).toEqual({})
⇥⇥⇥t.expect(filledRepairs).toEqual({})
⇥⇥⇥local odd = row(3)
⇥⇥⇥odd.At = -5
⇥⇥⇥odd.Robux = 12.6
⇥⇥⇥odd.Extra = true
⇥⇥⇥local broken = ProfileSchema.new(NOW)
⇥⇥⇥broken.PurchaseLog = { row(1), "garbage", { At = NOW, Kind = "Pack" }, odd }
⇥⇥⇥local fixed, fixes = ProfileSchema.reconcile(broken, NOW)
⇥⇥⇥t.expect(fixed.PurchaseLog).toEqual({
⇥⇥⇥⇥row(1),
⇥⇥⇥⇥{ At = NOW, PurchaseId = "p-3", ProductId = 7001, Robux = 12, Kind = "Pack", Id = "TestGems", Grant = "Gems:500" },
⇥⇥⇥})
⇥⇥⇥t.expect(fixes).toEqual({ "PurchaseLog" })
⇥⇥⇥t.expect((ProfileSchema.validate(fixed))).toBe(true)
⇥⇥⇥local full = ProfileSchema.new(NOW)
⇥⇥⇥full.PurchaseLog = {}
⇥⇥⇥for index = 1, ProfileSchema.MaxPurchaseLog + 2 do
⇥⇥⇥⇥table.insert(full.PurchaseLog, row(index))
⇥⇥⇥end
⇥⇥⇥local trimmed = ProfileSchema.reconcile(full, NOW)
⇥⇥⇥t.expect(#trimmed.PurchaseLog).toBe(ProfileSchema.MaxPurchaseLog)
⇥⇥⇥t.expect(trimmed.PurchaseLog[1]).toEqual(row(3))
⇥⇥⇥local garbage = ProfileSchema.new(NOW)
⇥⇥⇥garbage.PurchaseLog = 42
⇥⇥⇥t.expect(ProfileSchema.reconcile(garbage, NOW).PurchaseLog).toEqual({})
⇥⇥end)

⇥⇥t.it("validate refuses a log that is too long or holds a bad row", function()
⇥⇥⇥local function accepts(log: any): boolean
⇥⇥⇥⇥local profile = ProfileSchema.new(NOW)
⇥⇥⇥⇥profile.PurchaseLog = log
⇥⇥⇥⇥return (ProfileSchema.validate(profile))
⇥⇥⇥end
⇥⇥⇥local function with(field: string, value: any): any
⇥⇥⇥⇥local bad = row(1)
⇥⇥⇥⇥bad[field] = value
⇥⇥⇥⇥return { bad }
⇥⇥⇥end
⇥⇥⇥t.expect(accepts({ row(1), row(2) })).toBe(true)
⇥⇥⇥local long: { any } = {}
⇥⇥⇥for index = 1, ProfileSchema.MaxPurchaseLog + 1 do
⇥⇥⇥⇥table.insert(long, row(index))
⇥⇥⇥end
⇥⇥⇥t.expect(accepts(long)).toBe(false)
⇥⇥⇥for index, bad in {
⇥⇥⇥⇥"nope",
⇥⇥⇥⇥{ "x" },
⇥⇥⇥⇥{ [2] = row(1) },
⇥⇥⇥⇥with("At", 0 / 0),
⇥⇥⇥⇥with("PurchaseId", ""),
⇥⇥⇥⇥with("ProductId", "7001"),
⇥⇥⇥⇥with("Robux", -1),
⇥⇥⇥⇥with("Robux", 1.5),
⇥⇥⇥⇥with("Kind", nil),
⇥⇥⇥⇥with("Grant", string.rep("g", ProfileSchema.PurchaseLogTextLength + 1)),
⇥⇥⇥⇥with("Extra", true),
⇥⇥⇥} :: { any } do
⇥⇥⇥⇥if accepts(bad) then
⇥⇥⇥⇥⇥t.fail("bad PurchaseLog case " .. index .. " was accepted")
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("the owner view never carries the log (server-only)", function()
⇥⇥⇥local profile = ProfileSchema.new(NOW)
⇥⇥⇥local secret = row(1)
⇥⇥⇥secret.PurchaseId = "purchase-log-only"
⇥⇥⇥profile.PurchaseLog = { secret }
⇥⇥⇥t.expect((ProfileSchema.validate(profile))).toBe(true)
⇥⇥⇥local view = ProfileSchema.toView(profile, { Exists = {} }) :: any
⇥⇥⇥t.expect(view.PurchaseLog).toBeNil()
⇥⇥⇥t.expect((string.find(HttpService:JSONEncode(view), "purchase-log-only", 1, true))).toBeNil()
⇥⇥end)

⇥⇥t.it("a pack receipt logs one row with Robux = CurrencySpent in its grant's update; a replay logs nothing more", function()
⇥⇥⇥local data = newData()
⇥⇥⇥local logs: { string } = {}
⇥⇥⇥local store = newStore(data, logs)
⇥⇥⇥local receipt = { PlayerId = ALICE.UserId, ProductId = GEMS.ProductId, PurchaseId = "p-1", CurrencySpent = 99 }
⇥⇥⇥t.expect(store:ProcessReceipt(receipt)).toBe(GRANTED)
⇥⇥⇥t.expect(data.Profile.Gems).toBe(500)
⇥⇥⇥t.expect(data.Profile.Receipts).toEqual({ "p-1" })
⇥⇥⇥t.expect(data.Profile.PurchaseLog).toEqual({
⇥⇥⇥⇥{ At = NOW, PurchaseId = "p-1", ProductId = 7001, Robux = 99, Kind = "Pack", Id = "TestGems", Grant = "Gems:500" },
⇥⇥⇥})
⇥⇥⇥t.expect(store:ProcessReceipt(receipt)).toBe(GRANTED) -- a replay: granted once, logged once
⇥⇥⇥t.expect(#data.Profile.PurchaseLog).toBe(1)
⇥⇥⇥t.expect(data.Profile.Gems).toBe(500)
⇥⇥⇥local coins = { PlayerId = ALICE.UserId, ProductId = COINS.ProductId, PurchaseId = "p-2", CurrencySpent = 449 }
⇥⇥⇥t.expect(store:ProcessReceipt(coins)).toBe(GRANTED)
⇥⇥⇥t.expect(data.Profile.Currency).toBe(12000)
⇥⇥⇥t.expect(data.Profile.PurchaseLog[2]).toEqual({
⇥⇥⇥⇥At = NOW,
⇥⇥⇥⇥PurchaseId = "p-2",
⇥⇥⇥⇥ProductId = 7002,
⇥⇥⇥⇥Robux = 449,
⇥⇥⇥⇥Kind = "Pack",
⇥⇥⇥⇥Id = "TestCoins",
⇥⇥⇥⇥Grant = "Coins:12000",
⇥⇥⇥})
⇥⇥⇥t.expect(store:ProcessReceipt({ PlayerId = ALICE.UserId, ProductId = GEMS.ProductId, PurchaseId = "p-3" })).toBe(GRANTED)
⇥⇥⇥t.expect(data.Profile.PurchaseLog[3].Robux).toBe(0) -- no CurrencySpent: 0
⇥⇥⇥t.expect(logs).toEqual({})
⇥⇥⇥t.expect((ProfileSchema.validate(data.Profile))).toBe(true)
⇥⇥end)
⇥end)
end
"""

NEW_MODULES = [
    (T + "Audit.Server", "PurchaseLog.spec", PURCHASE_LOG_SPEC),
]
