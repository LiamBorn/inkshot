# Shop v2 build — store systems (shop2-server), 2026-11-11

Session "Shop v2 build: store systems" (shop2-server). Contract: `reference/shop_v2/build/CONTRACT.md` §4.7, §5, §6.
Everything is in the WIP place (Edit mode). Nothing was published; no playtest was started by this session.

Checksums: `h = (h * 31 + byte) % 2^32` over the source bytes (`python3 ~/.claude/skills/roblox-ui-go-live/scripts/checksum.py`).
- `pull/` — exact copies of every script as it was before my first edit (each checksum-verified against Studio).
- `code/` — exact copies as pushed (`code/SUMS.txt`).
- `edits/*.json` — the exact-string hunks (old → new) for every edited script (`mkhunks.py pull/X code/X`).
- `tools/` — `gen_logpull.py` + `unpull.py` (pull sources through the Studio log: Studio has no HTTP to this Mac),
  `gen_chunks.py` (push a whole source in checksum-checked chunks through a non-Archivable StringValue),
  `gen_inline_push.py`.

## 1. ShopCatalog (pushed 22:48 UTC)

`ReplicatedStorage.Shared.Config.ShopCatalog` 19,449 / 1132528643 → **36,711 / 2063095439**. Every 11-05 field and function
is unchanged (the ShopFinal rollback reads `Keys`, `PackOrder` = the three 11-05 gem packs, their Name / Sub / Tag,
`Featured` Title / Subtitle / IncludesText, `DealPool`, `dealsFor` …). Added:
- `Sections` (Id, Title, Frame, Kind, Keys) and `PageKeys`.
- `Packs` holds all ten packs; `GemPackOrder` / `CoinPackOrder` / `AllPackOrder`, arrays `GemPacks` / `CoinPacks`.
  Gem packs 4–5: Gems6500 R$ 899 "+43% Bonus", Gems15000 R$ 1,799 "+65% Bonus" BEST VALUE wide. Coin packs (D45):
  5,000 / 12,000 / 30,000 (POPULAR) / 65,000 / 150,000 (BEST VALUE, wide) coins at R$ 99 / 219 / 479 / 899 / 1,799.
  Every pack: Currency, Amount, Gems, Coins, Rarity ("Rare" gems / "Legendary" coins), Wide, Pile ("Gem1".."Coin5"),
  PageName / PageSub / PageTag (the frame's copy; the 11-05 Sub / Tag stay), GiftProductId (0).
- `Offers` (array, frame order) / `OfferOrder` / `offer(id)`: NeonArcade 300 gems, CosmicVault 600 (POPULAR),
  QuestReroll5 (Quest Reroll ×5, 250, BEST VALUE, "x5"); crate gems = CrateConfig Value ÷ `OfferGemDivisor` (10);
  `Random` on crates (D36); no Street Paint / Koi (D49).
- Page copy: `Featured.PageTitle` "KOI", `PageSubtitle` "SKIN BUNDLE", `PageIncludes` "INCLUDES INK AK • INK PISTOL
  SKINS" (BundleCatalog's "TEST BUNDLE" kept: renaming it breaks Lobby.WeaponsModel, Lobby.WeaponsFinalModel,
  Shop.ShopController, Shop.ShopLayout and the rollback's Shop.ShopFinal specs); deals `PageName` / `PageSub`.
- Gifts (D34): `GiftKinds`, `giftProductId(kind, id)`, `giftable(kind, id, studio)`, `ofGiftProduct(productId)`,
  `DealGiftProducts` (one gift product per deal rarity tier), pack `GiftProductId`; `ofProduct` finds every pack.
- `Tests.Shop["ShopCatalog.spec"]` 13,788 / 1132288158 → **24,754 / 1036498530** (13 → 19 tests).
- Specs: baseline `Shop` 199 / 1 (the 1 = Shop/ShopFinal "close (M9) … Back runs once", a timing case that passed in
  the lead's run minutes earlier); after the push `Shop/ShopCatalog` 19 / 0, `Shop` 206 / 0.

## 2–5. Validators, gem offers, coin packs, PolicyService, gifts (see the status at the end)

Shared files (exact-string hunks after a live checksum check; owners told):
Rebased 2026-11-12 ~00:30 UTC onto the FinalInventory data session's versions (RequestEquipTitle; their exact copies
in `reference/final_inventory_v2/build/data/code/`, kept here as `pull2/`): "Before" = their after (to be checked live on
RESUME), my hunks (`edits/*_v2.json`, `tools/splice_uikit.lua`, `tools/splice_fuzz.lua`) apply on top unchanged except the
UIKit.Contracts count line (theirs 18 → mine 19, both comments kept). The FinalInventory data session confirmed all five
of its afters live at 00:25 UTC (= `pull2/`) and won't touch them again in its build without telling me first.
| Script | Before (11-11 22:15) | Before (theirs) | After (mine on top) |
|---|---|---|---|
| ReplicatedStorage.Shared.Networking.RequestSchemas | 9,998 / 1864181740 | 10,814 / 944792143 | 12,300 / 692512536 |
| ReplicatedStorage.Shared.Networking.Remotes | 16,173 / 3043506488 | 16,633 / 784560256 | 17,087 / 1463727777 |
| ReplicatedStorage.Shared.Types.Net | 28,169 / 3050882256 | 29,001 / 3406420310 | 32,067 / 2479315261 |
| ServerStorage.Tests.UIKit["Contracts.spec"] | 24,414 / 1529632871 | 25,274 / 2000352646 | 25,510 / 2367758726 |
| ServerStorage.Tests.QA.Integration["RemoteFuzz.spec"] | 26,048 / 1839076478 | 26,532 / 3977804726 | 26,986 / 3152063161 |

Mine:
| Script | Before | After |
|---|---|---|
| …Services.StoreService | 14,437 / 4077889083 | 18,597 / 3607318585 |
| …StoreService.Store | 68,940 / 2053526126 | 100,881 / 2443086012 |
| …StoreService.GiftInbox | 8,289 / 3053551226 | 9,281 / 2524943774 |
| …StoreService.StoreConfig | 2,251 / 1903160590 | unchanged |
| Tests.Shop["StorePacks.spec"] | 27,951 / 2109855005 | 28,553 / 2076817631 |
| Tests.Shop["ShopGems.spec"] | (new) | 18,734 / 2997328397 |
| Tests.Shop["ShopGifts.spec"] | (new) | 23,725 / 659578472 |

What changed:
- **RequestSchemas**: RequestStorePurchase gains Kind "Offer" (+ OfferId); a Gift names exactly one of BundleId /
  DealId / PackId (never an OfferId); new validator `RequestGiftCheck { Kind = "Bundle" | "Deal" | "Pack", Id }`
  (validators 18 → 19 with the FinalInventory build's RequestEquipTitle).
- **Remotes**: `RequestGiftCheck = c2s("GiftCheckRequest", "StoreService", 2, 0.5, …)` (read-only; NoClientDamage: no
  result word). **Types/Net**: StorePurchaseRequest, GiftCheckRequest, StoreShopState.Giftable, StoreOfferState,
  StoreCatalog Offers / Policy, StoreOfferGrant, StoreResult (Offer, OfferId, Coins, CoinBalance, Need, RecipientName),
  GiftReceived (Kind, Id, Gems, Coins; BundleId optional), GiftCheck.
- **UIKit.Contracts.spec**: REQUESTS + RequestGiftCheck, count 18 (after RequestEquipTitle) → 19. **RemoteFuzz.spec**: RequestStorePurchase
  template + OfferId (still invalid by its Kind); new template RequestGiftCheck (invalid Kind).
- **Store / StoreService**:
  - Offers (D31): `RequestStorePurchase { Kind = "Offer", OfferId }` → busy rule → offer exists (unknown: reported Low,
    "UnknownOffer") → on sale → crate + restricted → "Restricted" → ONE `DataService:Update`: `Gems.check` ("NotEnough",
    Need) → cap (`Crates` / `Consumables` + Count > 999 → "Full") → `Gems.add(-price)` → grant → RequestSave. StoreResult
    `{ Kind = "Offer", Action = "Buy", OfferId, Ok = true, Gems = -price, Balance, Granted = { Kind, Id, Count } }`.
  - Coin packs (D45): packs with Currency "Coins" through the same Pack request / prompt / receipt; the receipt's update
    adds `Currency` (capped at ProgressionConfig.CurrencyMax); StoreResult `Coins`, `CoinBalance` (gem packs unchanged).
    Studio test purchases cover coin packs and gem packs 4–5. StoreCatalog lists all ten packs (+ Giftable).
  - PolicyService (D36): `GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted` read once per player before
    their first StoreCatalog (2 retries; failure / missing field = restricted), cached until they leave; Studio-only
    override ReplicatedStorage attribute `ShopPolicyTest` = "Restricted" | "Open". StoreCatalog `Offers` (crates OnSale
    false when restricted) and `Policy = { PaidRandomItemsRestricted }`.
  - GiftCheck: `RequestGiftCheck` → Notify `GiftCheck { Kind, Id, Owned = { ["<userId>"] = true } }` (loaded players in
    this server; packs never; unknown = nobody, reported Low).
  - Gifts of deals and packs (D34): the bundle gift's rules; tokens / PendingGift / inbox entries store the gift's ref
    ("Deal:<id>" / "Pack:<id>") in their BundleId field (ProfileSchema untouched; an 11-05 server keeps such gifts);
    a pack's own gift product, a deal's rarity-tier gift product (PendingGift names the deal; none → RefundGems,
    Reason "Refunded"); in-server delivery (skin + base gun / gems / coins, receipt "gift:<id>", GiftReceived Kind / Id)
    or a GiftInbox entry `{ PurchaseId, Kind, Id, BundleId = ref, FromUserId, FromName, At }` (old entries = bundles);
    StoreResult `{ Kind = "Gift", Action = "Gift", DealId | PackId, Ok, RecipientUserId, RecipientName?, … }`; bundle
    answers unchanged; Studio test gifts (gift product 0) run through the real path (Simulated).
  - Dev: `StoreSimulate { Kind = "Gift", DealId | PackId, RecipientUserId? }`.
- **GiftInbox**: entries may carry Kind / Id (validated; BundleId stays required); same Format 1.

## Status / owed

**DONE 2026-11-12 02:25 UTC** (paused 00:17–00:59 UTC by the user's "Pause the Shop"; resumed on the lead's RESUME). Studio
restarted twice meanwhile (23:45 and 01:33 UTC; studio id now 0303b932-e19f-4d85-a3a6-2bf7cb91a582); every push below was
checked live by checksum after it landed.

Pushed (all after-sums verified in Studio):
| When (UTC) | Script | Bytes / checksum |
|---|---|---|
| 11-11 22:48 | ReplicatedStorage.Shared.Config.ShopCatalog | 36,711 / 2063095439 |
| 11-11 22:49 | Tests.Shop["ShopCatalog.spec"] | 24,754 / 1036498530 |
| 01:32 | ReplicatedStorage.Shared.Networking.RequestSchemas (multi_edit, 5 hunks) | 12,300 / 692512536 |
| 01:32 | ReplicatedStorage.Shared.Networking.Remotes (multi_edit, 1 hunk) | 17,087 / 1463727777 |
| 01:32 | ReplicatedStorage.Shared.Types.Net (multi_edit, 8 hunks) | 32,067 / 2479315261 |
| 01:35 | Tests.UIKit["Contracts.spec"] (splice; count 19) | 25,510 / 2367758726 |
| 01:35 | Tests.QA.Integration["RemoteFuzz.spec"] (splice) | 26,986 / 3152063161 |
| 02:17 | …StoreService.GiftInbox (splice) | 9,281 / 2524943774 |
| 02:18–02:20 | …StoreService.Store (2 splices via 85,041 / 4131596158) | 100,881 / 2443086012 |
| 02:21 | …Services.StoreService (splice) | 18,597 / 3607318585 |
| 02:21 | Tests.Shop["StorePacks.spec"] (splice) | 28,553 / 2076817631 |
| 02:22 | Tests.Shop["ShopGems.spec"] (new) | 18,734 / 2997328397 |
| 02:23 | Tests.Shop["ShopGifts.spec"] (new) | 23,725 / 659578472 |
StoreConfig and DataService/Gems unchanged (2,251 / 1903160590; 3,162 / 3479034972).

Specs (Edit mode, filtered):
- Validator step (01:36): UIKit/Contracts 12 / 0; Damage 224 / 0 / 3 skipped (Damage/NoClientDamage green);
  QA/Integration/RemoteFuzz 0 / 0 / 1 skipped (playtest-only: the lead's live run).
- Store step (02:24): Shop/ShopGems 13 / 0, Shop/ShopGifts 10 / 0, Shop/StorePacks 15 / 0, Shop/ShopCatalog 19 / 0;
  **Shop 246 / 0**; **Data 488 / 1 / 2 skipped** — the 1 = Data/ItemRarity "the live match HUD's WeaponName name gradients
  are the same colours" (HUD gradient colours vs ItemRarity; it already failed at 00:07 UTC, before any server push of
  mine; not in the Shop's files). Data/StoreService (the 11-05 bundle-gift shapes) passes unchanged.

Owed:
- The lead: the live RemoteFuzz run (playtest), a 2-account gift test (in-server + inbox), the Studio-test buy flows
  from the page (StoreSimulate examples in StoreService's header).
- The user: real product ids — gem packs 4–5, the 5 coin packs, the 10 pack gift products, the 5 deal-tier gift products
  (ShopCatalog PACK_PRODUCT_IDS / PACK_GIFT_PRODUCT_IDS / DEAL_GIFT_PRODUCT_IDS) and the TestBundle's (BundleCatalog). Until
  then live servers show SOON and hide gift buttons; Studio runs them as test purchases.
- Not in this build (CONTRACT §6): gifting CRATES & BOOSTS (offers are never giftable; the validator refuses Gift + OfferId).
- Note for the client (lead): the old bundle's StoreCatalog `Bundles[id].Giftable` keeps its 11-05 meaning (a real gift
  product only; the 11-05 bundle card reads it), so in Studio the Featured gift button should use
  `ShopCatalog.giftable("Bundle", id, StoreCatalog.StudioTest)`; the server accepts Studio test gifts of the bundle.
