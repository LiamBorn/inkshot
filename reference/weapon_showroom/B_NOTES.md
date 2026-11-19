# Stream B: store server + data (PLAN §§9-10, phases 0b/7/8; S1, S3, S4, S6, S11, S13, S18), 2026-10-08

Studio `8248b112-…` (place WIP), Edit mode only. No playtest was started or stopped. Every write went through
the checksum protocol (fetch from the bridge, `loadstring`, live checksum must equal the base, then
`UpdateSourceAsync` / `.Source` for new modules, after-checksum verified). `ChangeHistoryService:TryBeginRecording`
returned **nil** every time (same as stream A), so there are no undo waypoints; no recording was left open.
Big changes were first run as an **override run**: the specs executed in FreshRequire against the new sources
before anything was written (Data/ 211/0, MatchMachine 29/0, TurfWarMatchFlow 3/0), then pushed and re-run live.

## What changed

| Script | What | Checksum before → after |
|---|---|---|
| `…DataService.ProfileSchema` | schema **v5**: `Receipts`, `GiftTokens`, `PendingGift`, `WeaponKills` in KNOWN_FIELDS / `new` / `reconcile` (paid gift tokens are repaired, never dropped while readable) / `validate` / `toView` (exposes `WeaponKills`); limits `MaxReceipts` 200, `ReceiptIdLength` 128, `MaxGiftTokens` 50, `MaxWeaponKillKinds` 32. A's request: view order and `Exists` use `ItemCatalog.CatalogKeys()` (premium skins sort after their item and get a count) | 2946459114 → 3573625768 |
| `…DataService.Migrations` | `CurrentVersion = 5`, `Steps[4] = v4ToV5` (additive: empty Receipts / GiftTokens / WeaponKills, no PendingGift) | 1427295786 → 3206413282 |
| `…DataService` | A's request: `SHOP_KEYS = ItemCatalog.CatalogKeys()` (Exists counts for premium skins) | 4291883089 → 388338565 |
| `…InventoryService.Inventory` | new `GrantCopiesAsync(player, grants, apply?)`: reserve serials (EnsureSerialsAsync) → ONE `Update` running the caller's `apply(profile)` first (false = change nothing) and adding the missing copies → settle serials (commit used, return unused) → `CopyGrant { Applied, InstanceIds, Keys, Serials }` | 1175222040 → 1458789334 |
| `…InventoryService` | `:GrantCopiesAsync` passthrough + `CopyGrant` type | 3326961604 → 1858758363 |
| `…StoreService` (new) + `.Store`, `.GiftInbox`, `.StoreConfig` | the store (below) | new → 1413345050 / 2864977718 / 3053551226 / 1719742547 |
| `ReplicatedStorage.Shared.Networking.Remotes` | `RequestStorePurchase = c2s("StorePurchaseRequest", "StoreService", 2, 1, …)` | 2436973943 → 1671347349 |
| `…Networking.RequestSchemas` | validator: `Kind` oneOf Buy/Gift, `BundleId` id, `RecipientUserId` optional integer ±2^53 (Studio test players are negative) | 2516245397 → 3866544383 |
| `ReplicatedStorage.Shared.Types.Net` | `StorePurchaseRequest`, `StoreBundleState`, `StoreCatalog`, `StoreResult`, `GiftReceived` (+ reason list) | 1681375853 → 1478469868 |
| `ServerScriptService.Server.Bootstrap` | DevBridge `StoreSimulate` / `StoreReset` → `StoreService:DevCommand` (Studio only) | 2204359811 → 2339383294 |
| `…MatchService.MatchMachine` | S18: `match.WeaponKills[killer][weapon] += 1` in HandleElimination (weapon hit → `WeaponId`, bomb → `SubWeaponId`; specials / environment count for no weapon); rows that splatted with a weapon get `WeaponKills` (present and leaver rows; other rows unchanged, so TurfWarMatchFlow's toEqual holds) | 1603259247 → 3469204837 |
| `…ProgressionService.Rewards` | `MatchStats.WeaponKills` (catalog Weapon/SubWeapon ids, whole, capped like Kills; pays nothing) | 2268766576 → 1186000423 |
| `…ProgressionService.Progression` | the reward update adds them to `profile.WeaponKills` (once per MatchId, like Stats) | 2997925000 → 3343764549 |
| `StarterPlayer…UIController.Catalog` | `Difficulty` (AK 1, Pistol 2, Grenade 2, Burst Rifle 3, Shotgun 3, RPG 4, Sniper 5) + a ≤ 99-char `Description` with a match-up tip for all 7 arsenal items, from WeaponConfig / SubWeaponConfig numbers; `Catalog.weapon(id)` returns them (0 / "" otherwise). Key-hint fallbacks unchanged (KB G / RMB, pad B / LS) | 2944714364 → 2013146880 |
| `ServerStorage.Tests.QA.Integration.RemoteFuzz.spec` | TEMPLATES `RequestStorePurchase`: `Kind = "QaNoSuchKind"` (validator) + `BundleId = "QaNoSuchBundle"` (handler) | 1174884578 → 2948936733 |
| `…Tests.Data.Migrations.spec` / `ProfileSchema.spec` / `RecentMatches.spec` | version 4 → 5 expectations; v4→v5 golden tests, v5 repair/validate, premium view order + Exists | 2813716896 → 1459978941 / 253284362 → 1889248825 / 1890539801 → 4058173713 |
| new specs | `Data.StoreService.spec`, `Data.WeaponKills.spec`, `Data.BundleCatalog.spec`, fixture `Data.Fixtures.ProfileV5` | 2838582537 / 4051197104 / 64937604 / 2024493711 |

`BundleCatalog` and `Rarity` are now mine but needed no change (238763190 / 391595829). Before / after copies of
everything: `code/B/before/`, `code/B/after/` (exact Studio sources); sources pushed: `code/new/B_*.lua`.

## How the store works (StoreService/Store)

- **Request** `RequestStorePurchase { Kind, BundleId, RecipientUserId? }` (spawned off Net's dispatch). Buy: bundle
  exists (unknown → reported `Store.Request` Low), its skins are catalog skins (`Unavailable`), on sale, not fully
  owned, `ProductId ~= 0` (`NoProduct`) → `PromptProductPurchase` by the server. Gift: same bundle checks, a
  recipient (`NoRecipient` / `SelfGift`), exists (in the server; else `GetNameFromUserIdAsync`; negative ids only
  while present) and doesn't own it (loaded profile, else their saved profile read through `ProfileSchema.load`,
  read failure → `TryAgain`) → `PendingGift { BundleId, RecipientUserId, Expires = now + 600 }` → `GiftProductId`
  prompt. One request / open prompt per player (`Busy`, 60 s timeout; a bought gift prompt holds until its
  receipt so a second gift can't steal the PendingGift). Closed prompt → `StoreResult Reason = "Cancelled"`.
- **ProcessReceipt** (the only one in the game; BundleCatalog spec audits the sources): waits ≤ 15 s for the
  buyer's profile, else `NotProcessedYet`; read-only/temporary profile → `NotProcessedYet`. Buy: Receipts has the
  PurchaseId → grant nothing (save if unsaved) → `PurchaseGranted`. Else `GrantCopiesAsync` (serials first, then
  ONE update: missing base weapon (S11) + skins + receipt id) → `SaveAsync` → only then `PurchaseGranted` +
  StoreResult `{ Ok, Granted, Serials }` + StoreCatalog. Failed save → `NotProcessedYet`; the retry finds the
  receipt, saves, answers once. A bundle owned meanwhile → the purchase becomes a gift token (`Reason = "GiftToken"`).
- **Gift receipt**: token `{ BundleId, PurchaseId, At, RecipientUserId = PendingGift's }` + receipt id in one
  update, saved, `PurchaseGranted`; then delivery: a recipient loaded here gets the copies (their Receipts get
  `gift:<PurchaseId>`, idempotent), `GiftReceived`, saved; anyone else → `GiftInbox_<userId>` (UpdateAsync,
  dedup by PurchaseId, ≤ 50 entries, garbage never overwritten). Delivered → token spent, buyer gets StoreResult
  Ok. Failed → token kept, StoreResult `Ok = false, Reason = "GiftKept", Detail = NoRecipient | RecipientOwns |
  InboxFailed | InboxFull | SaveFailed…`. A token that still names a recipient is retried on the buyer's next join;
  a kept token (no recipient) is **sent by the buyer's next Gift request for that bundle without a new purchase**.
- **Inbox claim** on every ProfileLoaded: grant each entry (an owner gets a gift token instead), save, then remove
  the claimed entries (a failed removal is harmless: the Receipts make the next claim a no-op).
- **Inbox storage**: keys of the PROFILE store (`InkwaveProfiles`, Studio `InkwaveProfiles_Studio` or the Studio
  mock, whatever DataService resolved; reached via `DataService:GetItemExists():GetStore()`), not a new DataStore:
  `Tests/Data/SingleStore.spec` enforces the WAVE_H one-DataStore rule. Serials reuse ItemExists (no Serials store).
- **StoreCatalog** `{ Bundles = { [id] = { PriceRobux?, OnSale, Owned, Purchasable, Giftable } } }`: on load, 6 s
  later (late client listeners), after grants, after AlreadyOwned/NotOnSale refusals, and when cached prices
  (`GetProductInfo`, refreshed every 600 s) change. Product id 0 → no price.

## Specs (Edit mode, FreshRequire TestRunner)

Mine: `Data/StoreService` 21/0/0 · `Data/WeaponKills` 4/0/0 · `Data/BundleCatalog` 8/0/0 · `Data/Migrations` 26/0/0 ·
`Data/ProfileSchema` 16/0/0 · `Data/RecentMatches` 10/0/0. Asked-for: `Core/Contracts` 10/0/0 ·
`Damage/NoClientDamage` 3/0/0 · `Data/Inventory` 10/0/0 · `Data/Shop` 13/0/0 · `Data/SingleStore` 3/0/0 ·
`QA/Integration/RemoteFuzz` skipped (needs a playtest). Sweep: `Data/` 244/0/2 · `Match/` 267/0/4 · `Modes/`
114/0/6 · `Damage/` 142/0/3 · `Foundation/` 230/0/1 · `Social/` 184/0/6 · `UI/` 50/0/0 · `Hud/` 168/0/3 · `Lobby/`
85/0/0 · `Menus/` 131/0/2. `UIKit/` 95/3/1: the expected count failures (my validator is not in
`UIKit/Contracts`' REQUESTS table; the two `14 to be 12` screen counts are stream C's).

## How to verify (playtest, Server datamodel)

```lua
local bridge = game.ServerScriptService.Server.DevBridge
local J = game:GetService("HttpService")
return J:JSONEncode(bridge:Invoke("StoreSimulate", { BundleId = "TestBundle", Kind = "Buy" }))
-- -> { Ok = true, Decision = "PurchaseGranted", PurchaseId = "studio-…", Owned = true, Copies = { "InkAK_Koi#n", "InkPistol_Koi#n" } }
-- replay the same receipt: grants nothing more
bridge:Invoke("StoreSimulate", { BundleId = "TestBundle", Kind = "Buy", PurchaseId = "<PurchaseId from above>" })
-- gift (2-player local server: Player1 = -1, Player2 = -2): Player2 gets GiftReceived and the skins
bridge:Invoke("StoreSimulate", { UserId = -1, BundleId = "TestBundle", Kind = "Gift", RecipientUserId = -2 })
-- gift with no recipient: the token stays with the buyer (StoreResult GiftKept); a later Gift request sends it
bridge:Invoke("StoreSimulate", { BundleId = "TestBundle", Kind = "Gift" })
-- reset the test profile (skins, receipts, tokens, pending gift; Inbox = true empties its gift inbox)
bridge:Invoke("StoreReset", { BundleId = "TestBundle", Inbox = true })
```
Then `RunTests { Filter = "QA/Integration/RemoteFuzz" }` and `{ Filter = "Data/Integration" }`. Real Robux flow:
create two Developer Products (Buy + "Gift: Test Bundle", same price) and put their ids in
`BundleCatalog.TestBundle.ProductId` / `GiftProductId`; Studio purchases are free test purchases and run ProcessReceipt.

## Rollback

`UpdateSourceAsync` the `code/B/before/<Full.Name>.lua` copies back (all 17 edited scripts), then delete
`ServerScriptService.Server.Services.StoreService` and the new specs / fixture. Rolling the schema back after v5
profiles were saved is NOT safe (a v4 server treats them as Future = read-only): roll forward instead.

## Left / not built

- MessagingService ping for a recipient on another server (they get the gift on their next join).
- No UI path to *list* kept gift tokens (they are used by the next Gift request; C may show `GiftKept`).
- Robux product ids are 0 until the user creates the products.

## REQUESTS

- **Lead, `UIKit/Contracts.spec`:** add `RequestStorePurchase = { Owner = "StoreService", Payload = "StorePurchaseRequest" }`
  to `REQUESTS` and change `t.expect(#names).toBe(7)` to 8 (rate limit 2 / 1 s fits its Burst / PerSecond check).
- **Lead, `Shared.Types.Player`:** `ProfileView.WeaponKills: { [string]: number }?` (item id → all-time splats); then
  the `extended: any` alias in `ProfileSchema.toView` can go. Also the `InventoryView.Exists` comment now means
  `ItemCatalog.CatalogKeys()`, not `ShopKeys()`.
- **Lead, `Shared.Types.Match`:** `CombatantResult.WeaponKills: { [string]: number }?` (only on rows that splatted with
  a weapon or sub); MatchMachine sets it through an untyped alias meanwhile.
- **Lead:** GiftInbox lives as `GiftInbox_<userId>` keys in the profile store, not a separate DataStore, because
  `Data/SingleStore.spec` forbids new `GetDataStore` calls. A separate store would need an ALLOWED entry there.
- **C (client contract notes):** `Catalog.weapon(id).Difficulty / .Description` for the stats card;
  `view.WeaponKills[itemId]` for the KILLS chip; StoreCatalog also carries `Giftable`; StoreResult may carry
  `Detail`; `Reason = "GiftKept"` means the buyer WAS charged and keeps the gift (the next Gift request for that
  bundle sends it free), so don't show "you weren't charged" there; `Reason = "GiftToken"` on an Ok buy means it was
  owned already and became a gift to send; GiftReceived may carry `Granted`, `Serials`, `AsToken`.
