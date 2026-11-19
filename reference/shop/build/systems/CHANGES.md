# Shop build — store systems (shop-systems), 2026-11-04

Session "Shop build: store systems (gems, packs, deals)". Contract: `reference/shop/build/CONTRACT.md` §4.7, §5, §6.
Everything here is in the WIP place (Edit mode). Nothing was published and no playtest was started.

Checksums are `h = (h * 31 + byte) % 2^32` over the source bytes
(`python3 ~/.claude/skills/roblox-ui-go-live/scripts/checksum.py <file>`).
- `before/` holds exact copies of every script as it was before my first edit.
- `code/` holds exact copies as pushed; each matched Studio after its push.
- `edits/*.json` holds every exact-string edit (old → new). Each edit was pushed with `multi_edit`; edits to the dotted
  spec names went through ScriptEditorService with the same strings.

## 1. Gems (agreed with the Missions lead, 2026-11-04)

The Missions lead ("Missions page design plan") agreed by message: one field, additive at v12, no v13. Missions codes
against it, and its systems session ("Missions build: systems (daily, claim, track)") later added its own additive
`Missions` field to ProfileSchema without touching the Gems lines (checked: all 9 Gems anchors are still there at
73790 / 2096706258).

- **Profile field** `Gems`: a whole number in 0..`ProfileSchema.MaxGems` (= `ProgressionConfig.CurrencyMax`, 1e9).
  - Additive at schema v12, like SkinByGun: no version bump, no migration.
  - A profile saved before the field has none. reconcile makes it 0 without a repair; a bad value (12.7, NaN) is
    floored / clamped and repaired.
  - validate accepts it absent, or a whole number in range.
  - The owner view carries `view.Gems` (0 when absent), through the untyped alias like WeaponKills / KeyBinds, because
    Types/Player is the coordinator's file.
- **One write rule**: `ServerScriptService.Server.Services.DataService.Gems` (new). Use it inside a
  `DataService:Update` mutator so the gems land atomically with the writer's own state.
  - `Gems.Max`
  - `Gems.get(profile) -> number`
  - `Gems.check(profile, amount) -> (ok, reason?)`
  - `Gems.add(profile, amount) -> (ok, reason?)`: a positive amount grants (clamped at Max); a negative amount spends
    and is refused "NotEnough" when the balance is short; a non-whole or non-finite amount is "BadAmount"; a refusal
    leaves the profile untouched; 0 changes nothing.
- **Wrapper** `DataService:AddGems(player, amount) -> (ok, reason?, balance?)`: one Update around `Gems.add`, for
  writers that change nothing else.
- **Client**: ProfileAdapter `LobbyData.Gems` (a number, 0 when the view has none), read in `fromView` and `empty()`.
- **Trade-off (as specced)**: a server rolled back to before Gems drops the unknown field when it saves. While product
  ids are 0 that loses nothing, but once real gems exist, a code rollback past this change would wipe them. A later
  schema bump (v13) closes the gap, because an older server then reads newer profiles read-only.

## 2. `ReplicatedStorage.Shared.Config.ShopCatalog` (new, pure, frozen)

- **Featured** (D2): the live bundle `TestBundle`.
  - Title "TEST BUNDLE", Subtitle "KOI SKIN BUNDLE", Rarity "Legendary" / RarityTag "LEGENDARY".
  - Tags { "FEATURED", "LEGENDARY" }.
  - IncludesText "INCLUDES 2 WEAPON SKINS", computed from the bundle's items plus any guns nobody starts with.
  - ListPrice 799 / PriceText "R$ 799"; OldPrice 1149 / OldPriceText "1,149"; DiscountPercent 30 / DiscountText "-30%".
  - `Art = nil`: the template's Chronos picture stays until a render of the bundle exists (D2 stand-in).
- **DealPool** (D3): 48 entries, the crate skins. The two bundle-only premium Koi skins are excluded because they are
  sold in their bundle. Each entry has:
  - Id (= skin id), Kind "Skin", ItemId, SkinId.
  - Name (the skin's name in capitals) and Sub ("INK AK SKIN").
  - Rarity / RarityTag.
  - Tag: "EPIC" or "LEGENDARY" for those tiers, else nil. "LEGENDARY" is outside the contract's four tags; told to
    shop-controller.
  - Item = nil: no skin pictures exist, so the frame's placeholder stays (D28).
  - ProductId 0.
  - ListPrice by rarity: Common 149, Uncommon 199, Rare 279, Epic 349, Legendary 449 (D6).
  - PriceText, and RefundGems = floor(ListPrice × 500 / 99), paid if the skin was owned meanwhile.
  - `DealOrder` lists the ids sorted.
- **Packs** (D4, D6), in `PackOrder`:
  | Pack | Gems | Price | Sub | Tag |
  |---|---|---|---|---|
  | Gems500 | 500 | R$ 99 | "Currency" | none |
  | Gems1200 | 1,200 | R$ 219 | "+8% Bonus" | POPULAR |
  | Gems3000 | 3,000 | R$ 479 | "+24% Bonus" | BEST VALUE |

  The bonus line is computed from the prices. Item = nil (D28).
- **Rotation**: `dealsFor(day)`, `dealsAt(unix)`, `isDealOn(id, unix)`. 3 a day, the same for everyone, from a seed of
  the UTC day: a Park-Miller shuffle of the pool per 16-day cycle, plus a swap rule so a cycle's first day never repeats
  the previous cycle's last day.
  - Checked in Studio over 801 days: always 3 distinct, none from the day before, and every deal once per 16-day cycle.
- **Time**: `dayIndex(unix)`, `resetsAt(unix)`, `secondsToReset(unix)` (00:00 UTC).
  - `shortTime(seconds)` gives "2D 14H" / "5H 12M" / "12M"; the last minute reads "1M" and 0 reads "0M".
  - `refreshText(unix)` gives "REFRESH IN 5H 12M"; `endsText(unix)` gives "ENDS IN 72D 01H", or "" once the sale ends.
- **Lookups and text**: `formatCount`, `priceText`, `deal(id)`, `pack(id)`, `featuredBundle()`,
  `ofProduct(productId) -> (entry, "Pack" | "Deal")` (0 → nil), `studioTest(productId, isStudio)`,
  `canBuy(productId, isStudio)`, `Keys`, `DealPrices`, `DaysPerCycle`, and `StudioTestPurchases = true`.
- **Product ids** are the user's to fill: `PACK_PRODUCT_IDS` (3 products) and `DEAL_PRODUCT_IDS` (one product per deal
  skin, 48) at the top of the module. Also the TestBundle's `ProductId` in BundleCatalog.
- **PolicyService**: nothing random is sold on this screen. Every price buys one known skin, bundle or gem count, so no
  PolicyService check is needed here. Gems buying crates later (D5) is where it will matter.

## 3. StoreService (+ Store, StoreConfig), RequestSchemas, Types/Net

- **Requests**: `RequestStorePurchase { Kind = "Pack", PackId }` and `{ Kind = "Deal", DealId }`. No new remote.
  - The validator (`RequestSchemas.storePurchase`) takes a closed table carrying exactly the id its Kind needs.
  - RecipientUserId is allowed only with a bundle, as before.
  - Store checks, in order:
    - the entry exists; an unknown id is reported as "Store.Request" Low, like an unknown bundle;
    - a deal is not misconfigured ("Unavailable");
    - a deal is one of today's ("NotOnSale") and not owned ("AlreadyOwned");
    - the product id is not 0 ("NoProduct");
    - then the server prompts the product.
  - A pack or deal prompt uses the bundle prompt's busy rule. A closed prompt answers "Cancelled".
- **The one ProcessReceipt**: a product no bundle sells is looked up with `ShopCatalog.ofProduct`.
  - ONE profile update records the PurchaseId in Receipts and grants:
    - a pack: its Gems, through `Gems.add`;
    - a deal: its skin, plus the gun's base weapon when missing (as bundles grant), through
      `Inventory.GrantCopiesAsync`. If the skin was owned by the time of the update, it pays `RefundGems` instead
      (Reason "Refunded"), so no Robux is lost to a race.
  - Then SaveAsync, and only then PurchaseGranted. A failed save is NotProcessedYet, and the retry answers once.
  - A replayed PurchaseId grants nothing.
  - A deal receipt is granted whatever today's deals are, because it was paid.
- **StoreResult**:
  - Every result carries `Kind`; a bundle's equals its Action.
  - Pack / Deal results add Action "Buy", PackId / DealId, `Gems` (gems granted) and `Balance` (the balance after), and
    a deal's Granted / Serials.
  - `Simulated = true` on a Studio test purchase.
  - New refusal reasons: UnknownPack | UnknownDeal.
- **StoreCatalog** adds:
  - `Packs { [id] = { PriceRobux?, Purchasable } }`;
  - `Deals { [today's id] = { PriceRobux?, Owned, Purchasable } }`;
  - `Day`, and `StudioTest` (whether this server accepts id-0 test purchases).
  - Prices are read for the bundles, the packs, and today's and tomorrow's deals (product ids ≠ 0).
  - Every loaded player's catalog is sent again when the UTC day turns (`StoreConfig.DayCheck = 15` s).
- **Studio test path** (CONTRACT §6): on a server where `RunService:IsStudio()` and `ShopCatalog.StudioTestPurchases`
  are both true, a Buy / Pack / Deal request for a product id 0 runs a fake receipt ("studio-<guid>") through the real
  handler instead of a prompt. Its StoreResult says `Simulated = true`; the client shows its own stand-in prompt before
  sending, so Cancel never reaches the server.
  - Live servers keep answering "NoProduct" for id 0.
  - A Store built without the `StudioTest` dependency never tests.
- **Dev commands**: `StoreSimulate { Kind = "Pack", PackId? }` / `{ Kind = "Deal", DealId? }` and
  `StoreReset { Kind = "Pack" }` (gems back to 0) / `{ Kind = "Deal", DealId? }` (that skin's copies; default today's
  three; never base weapons). Bundles work as before.
- **Types/Net** (approved by the lead, type-only): StorePurchaseRequest gains Kind "Pack" | "Deal" and PackId? / DealId?
  (BundleId becomes optional). StoreResult gains Kind / PackId / DealId / Gems / Balance / Simulated. New
  `StoreShopState`, and StoreCatalog gains Packs / Deals / Day / StudioTest.
- **Client routing** (lead, LobbyController 123430 / 1167237476): StoreResults whose `Kind` is "Pack" or "Deal" return
  before the bundle-card / showroom handling. ShopController has its own listener.

## 3b. D18 server half: the Shop visit as a Seen key (asked by the lead after the store push)

- `InventoryService.Passives` (shared; exact-string edits under the push lock):
  - `isSeenKey` also accepts a canonical `"Shop:<UTC day>"`: 1-6 digits, no leading zero, the day as
    `ShopCatalog.dayIndex` counts it. Refused: "Shop:020761", "Shop:abc", "shop:…", "Shopping:7", "Shop:-1",
    "Shop:1.5", 7 digits.
  - `newSeen` ignores a Shop day that is not newer than the newest one stored (or sent earlier in the same request).
  - `addSeen` keeps only the newest Shop key and drops the older ones.
  - New `Passives.shopDay(key) -> number?`.
- The client's `RequestMarkSeen { Keys = { "Shop:<day>" } }` (shop-controller) therefore stores exactly one visit.
- Checked ProfileSchema (as shop-controller noted): `reconcileSeen` keeps unique short strings with no prefix rule, so
  the key survives a reload. The owner view copies Seen, so `LobbyData.Seen` sees it. The StorePacks spec covers it.

## 4. Pushed scripts (before → after; every after-sum matched Studio)

| Script | Before | After |
|---|---|---|
| ServerScriptService.Server.Services.DataService.ProfileSchema | 69760 / 1495467866 | 71733 / 1876010779 (then Missions' edit: 73790 / 2096706258) |
| …DataService (module) | 16313 / 1148923537 | 18054 / 2906429992 |
| …DataService.Gems | (new) | 3162 / 3479034972 |
| ReplicatedStorage.Shared.Config.ShopCatalog | (new) | 19449 / 1132528643 |
| …Services.StoreService | 11509 / 1413345050 | 14437 / 4077889083 |
| …StoreService.Store | 47186 / 2864977718 | 68940 / 2053526126 |
| …StoreService.StoreConfig | 2095 / 1719742547 | 2251 / 1903160590 |
| ReplicatedStorage.Shared.Networking.RequestSchemas | 6655 / 1558432703 | 8277 / 4125118540 (then Missions' edit: 9690 / 2564921544) |
| ReplicatedStorage.Shared.Types.Net | 23219 / 2721264628 | 25187 / 3956711361 (then Missions' edit: 27045 / 731171658) |
| StarterPlayer…LobbyController.ProfileAdapter | 17346 / 391667261 | 17802 / 1339792004 |
| ServerStorage.Tests.Data["StoreService.spec"] | 31234 / 2838582537 | 31502 / 654748789 (4 exact-shape asserts gain Kind) |
| ServerStorage.Tests.QA.Integration["RemoteFuzz.spec"] | 24702 / 684685183 | 24973 / 733388993 (template gains PackId / DealId; then Missions' edit: 25555 / 2288196285) |
| ServerStorage.Tests.Shop["ShopCatalog.spec"] | (new) | 13788 / 1132288158 |
| ServerStorage.Tests.Shop["StorePacks.spec"] | (new) | 26225 / 3134694638, then + the D18 test: 27880 / 152953841 |
| …Services.InventoryService.Passives | 6961 / 3606195582 | 8824 / 264922278 (D18) |

Shared scripts were edited only with exact strings, after a checksum check, under `reference/shop/build/.push_lock`
(taken and released twice).

**Moved by Missions after the Shop push** (ms-systems, "Missions build: systems", by message; the last three about 04:00
UTC 2026-11-05): ProfileSchema, RequestSchemas, Types/Net and RemoteFuzz.spec were edited on top of my versions, with my
lines kept. The "then Missions' edit" sums above are the "before" for any later Shop edit to them. For these four,
`code/` holds my pushed versions, not what Studio holds now. Missions also changed `Remotes` (15464 / 3635151554), which
the Shop build never edited. Per ms-systems, `Shop/StorePacks` 15 / 0 and `Data/StoreService` 21 / 0 still pass after its
push. That was its own run; it was not re-run here, because the Shop build is paused.

## 5. Specs (filtered, Edit mode)

- New: Shop/ShopCatalog 13 / 0; Shop/StorePacks 14 / 0, and 15 / 0 with the D18 case. Data/Passives was 10 / 0 after
  the D18 edit.
- Touched: Data/StoreService 21 / 0, Data/BundleCatalog 8 / 0, UIKit/Contracts 10 / 0, Data/ProfileSchema 21 / 0,
  Data/Migrations 67 / 0, Data/WearSkin 12 / 0. Data/Integration was 0 / 0 with 2 skipped (playtest-only).
- After the ProfileAdapter edit: Lobby/LoadoutData 13 / 0, Lobby/LoadoutModel 61 / 0, Lobby/ShopModel 17 / 0,
  Lobby/WeaponsModel 50 / 0, Quests/QuestBurst 13 / 0. Data/ProfileSchema was 21 / 0 again, with Missions' field in.
- QA/Integration/RemoteFuzz only runs in a playtest; that run belongs to the lead with the full suite.

## 6. Owed / for the user

**PAUSED (lead, about 23:55 UTC 2026-11-04): the Shop build waits until the other builds are done with Studio.** Left for
shop-systems on resume. Take `reference/shop/build/.studio_lock` first (CONTRACT §8); each item is one short call.
Update: the scheduled run did finish before the stall. Studio's log, read locally, shows `Shop/StorePacks` 15 passed /
0 failed. 15 means the D18 case was in, so the timed-out UpdateSourceAsync applied. It also shows `Data/Passives`
10 passed / 0 failed.
1. Only one read is left: confirm `Tests.Shop["StorePacks.spec"]` sums to 27880 / 152953841, matching
   `code/StorePacks.spec.lua`. If it doesn't, re-apply `edits/StorePacksD18.json`: 2 exact strings, through
   ScriptEditorService, because the dotted name defeats multi_edit. In the same call, check that every "new" string in
   the RequestSchemas, Types/Net and RemoteFuzz edits is still present word for word. Missions moved those files (§4),
   and the rollback swap below needs those strings unchanged.
2. Done: `Shop/StorePacks` 15/0, `Data/Passives` 10/0. `InventoryService.Passives` was verified in Studio
   (8824 / 264922278).

- **Real product ids** (D6): 3 gem packs, 48 deal skins and the TestBundle (`BundleCatalog.TestBundle.ProductId`). Until
  then live servers show SOON and refuse with NoProduct, and Studio runs test purchases.
- **Item pictures** (D28): no skin renders exist, so every deal and pack keeps the frame's placeholder art.
- **RemoteFuzz** and a live store pass (a real prompt) need a playtest (lead).
- **Rollback**: `before/` holds the exact previous sources. Each change is additive and keyed by `(Shop build)` comments;
  to undo one, swap its `edits/*.json` strings back new → old. Never restore a whole `before/` file for ProfileSchema,
  RequestSchemas, Types/Net or RemoteFuzz.spec: Missions edited them after the Shop build, so a whole-file restore would
  delete its work. Use the string swap.
