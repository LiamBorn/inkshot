# Shop v2 build — lead record (2026-11-11)

The user: "Build it" (the Shop v2 plan, `reference/shop_v2/PLAN.md`), then "Open up multiple chats/worktrees to speed up
the process". Contract: `reference/shop_v2/build/CONTRACT.md`. Sessions: shop2-import (import + template + ShopLayout v2),
shop2-page (ShopPage binder, ShopMotion, ShopInk, StandIn), shop2-server (catalog, gem buys, coin packs, gifts, policy).
Their records: `build/import/`, `build/page/`, `build/server/` CHANGES.md.

Studio sharing that day: two other builds in the same WIP place — Update List (lead "Update List: top bar + join pop",
LobbyController hunks) and FinalInventory pages (lead "FinalInventory frame design plan", InventoryController). Swap
grew 7 → 11 / 12 GB; Studio's Assistant plugin stalled once ("Assistant is not responding" dialog, ~22:25 UTC).
HTTP into Studio is still blocked (Assistant allowlist), so every push went through exact-string hunks or
`UpdateSourceAsync` with inline sources, each checked against the local file's checksum before it was written.

## Pushed by the lead

| Script | Before (bytes / sum) | After (bytes / sum) | What |
|---|---|---|---|
| `LC.Screens.ShopPage` (+ ShopMotion, ShopInk, ShopLayout, StandIn) | — | 110,434 / 1291303652 (copy of ShopFinal) | the starting point for shop2-page / shop2-import (22:20 UTC) |
| `C.ShopController.ShopView` | 31,274 / 4068051857 | 59,271 / 497476849 | additive: Result / Store fields; `buildPage`, `pageSignature`, `matchesPage`, `confirmOf`, `toastOf`, `offers`, `pagePacks`, `seenDays`, `isNewDeal`, `giftable`, `giftProduct`, `pageReasonText` |
| `C.ShopController` | 50,757 / 2930929159 | 76,763 / 2966046848 | page mode (binder `Design == "Page"`): gem offers, coin packs + hold, gifts, D44 "+", toast action, DevBridge page commands; the 11-05 path unchanged |
| `LC.Screens.WeaponShopScreen` (dispatcher) | 2,928 / 2745223834 | 3,581 / 3125903971 | Version "ShopPage" → ShopPage; "ShopFinal" → ShopFinal; else V1; inert binder per design |
| `LC.Screens.LobbyScreen.HudPolished` (3 hunks) | 114,245 / 2086540522 | 114,486 / 1675719551 | D44: `openShopAtPacks(which)` → `ShopController:OpenAtPacks(which)`; the rows pass their name ("Coins" / "Gems") |
| `C.LobbyController` (one hunk in `shopFinal()`) | 131,762 / 302032660 | 131,9xx (then 139,617 / 1148292374 with Update List's 6 hunks, verified by ul-lobby) | the SHOP tab routes to the Shop for Version "ShopPage" too |
| `C.LobbyController` (3 hunks, 23:2x UTC) | 139,617 / 1148292374 | 142,065 / 678543562 | the recipient's gift toast for Shop-page gifts: Notify GiftReceived with `Kind` / `Id` (no BundleId) is queued; `showGiftToast` names it (`LobbyController.shopGiftName`: "Golden Carp skin", "3,000 Gems"), Preview only for bundles |

| `C.ShopController.ShopView` (6 hunks, after shop2-server's ShopCatalog 36,711 / 2063095439) | 59,271 / 497476849 | 60,994 / 4228811616 | reads `GemPacks` / `GemPackOrder` (Packs + PackOrder stay the 11-05 three), `Featured.PageTitle / PageSubtitle / PageIncludes` ("KOI" / "SKIN BUNDLE"), DealPool `PageName / PageSub`, StoreCatalog `[id].Giftable` first; `giftReasonText` (gift "NoProduct" = "This can't be gifted yet"), NoRecipient / GiftKept lines |
| `C.ShopController` (2 hunks) | 76,763 / 2966046848 | 76,764 / 3653818259 | gift refusals through `ShopView.giftReasonText` |
| `C.LobbyController` (1 hunk) | 142,065 / 678543562 | 142,348 / 3139991 | `onStoreNotify` also returns early for Kind "Offer" and for gifts carrying DealId / PackId (they never reach the bundle card, the room's buttons or the old GiftPicker) |

Local copies: `lead/code/` (pulls in `lead/pull/`, Shop mirrors in `build/mirror/` with `SUMS.txt`); exact copies of the
shared scripts as last pushed: `lead/code/LobbyController.lua` (142,348 / 3139991), `lead/code/HudPolished.lua`
(114,486 / 1675719551).

## Swap / rollback

`lead/swap.lua` (2,009 / 3043471691) and `lead/rollback.lua` (2,009 / 3945954102), dry copies in `lead/dry/`:
UI.WeaponShopScreen (Version ShopFinal) → Drafts.WeaponShopScreen_Final; Drafts.WeaponShopScreen_Page (Version ShopPage)
→ UI.WeaponShopScreen. Rollback = the reverse, no code change.

## Specs

`Tests.Shop.ShopControllerPage.spec` (lead, `lead/code/ShopControllerPage.spec.lua`, 21,583 / 2427965269).

Runs (Edit, 23:24 UTC, after the catalog-shape fixes): Shop/ShopControllerPage **14 / 0**, Shop/ShopController **40 / 0**
(the 11-05 path unchanged), Shop/ShopFinal 33 / 1 — the one failure is "close (M9) and back … then Back runs once"
(ShopFinal.spec:769), the intermittent M9 timing case shop2-server also saw at its baseline before any v2 push (and that
passed in its 22:50 run, Shop 206 / 0). ShopFinal and its spec are untouched by this build. Studio was in the background
(the user's windows are maximized), where tween-timed cases are flaky.

| `C.ShopController.ShopView` (1 hunk, 02:3x UTC 11-12) | 60,994 / 4228811616 | 61,088 / 1129072214 | the Featured's gift button reads ShopCatalog.giftable, not StoreCatalog `Bundles[id].Giftable` (that keeps its 11-05 meaning: a real gift product only; shop2-server note) |

**shop2-server DONE (02:24 UTC 11-12):** GiftInbox 9,281 / 2524943774, Store 100,881 / 2443086012, StoreService 18,597 /
3607318585, StorePacks.spec 28,553 / 2076817631, ShopGems.spec 18,734 / 2997328397, ShopGifts.spec 23,725 / 659578472;
validators RequestSchemas 12,300 / 692512536, Remotes 17,087 / 1463727777, Types.Net 32,067 / 2479315261,
UIKit.Contracts.spec 25,510 / 2367758726 (19), RemoteFuzz.spec 26,986 / 3152063161. Specs: Shop 246 / 0, UIKit/Contracts
12 / 0, Damage 224 / 0, Data 488 / 1 (Data/ItemRarity HUD gradients, failing since before its pushes). Record:
`build/server/CHANGES.md`.

**shop2-import template (02:15 UTC):** Drafts.WeaponShopScreen_Page, 289 GuiObjects, 0.00 px from Figma, 11 sizes clean;
captures `build/captures/shop2-import_template_screen1.jpg`, `_screen2.jpg`.

**shop2-import (02:26–02:36 UTC):** Drafts.ShopScreen_PageImport (raw import, 581 parts, 581 / 581 within 0.00 px, 11 sizes
clean); `LC.Screens.ShopPage.ShopLayout` v2 pushed 85,333 / 64037500 (replaced the v1 copy 63,875 / 1800575136,
compile- and read-back-checked). **DONE 02:43 UTC:** Shop/ShopPageLayout 17 / 0 after two real fixes (the page canvas
height is now `math.ceil(PH·px − 1e-6)`: UDim Offsets truncate, so TV / 720p canvases were 1 px short; the Featured gift
button grows to 44 pt on phones like its price). Final ShopLayout 85,466 / 202144911; ShopPageLayout.spec 27,266 /
2642327464; 83 uploads (shines 105045300793228, 87482918086256). Record: `build/import/CHANGES.md`, `README.md`.

**shop2-page DONE (04:01 UTC):** ShopPage 202,300 / 3381460750 (19 hunks for the real template); ShopPage.spec 41,813 /
199808303 created, 27 / 27 against a clone of the template; Shop/ShopFinal 34 / 34. The "Shop/ShopPage" filter is 43 / 1:
the one is ShopPageLayout.spec's round-trip case "every authored part back" (varies run to run when both specs run
together; alone 17 / 0) — sent to shop2-import to find the cause.

**Lead re-verification (04:03 UTC):** all 13 Shop scripts match their reported checksums in Studio (ShopPage + 4 children,
ShopView, ShopController, dispatcher, ShopFinal, ShopCatalog, Store, StoreService, GiftInbox); dry-swap conditions hold.
**Integration smoke (Edit, real ShopController + real ShopCatalog / BundleCatalog / configs + ShopPage on a template clone):**
sections 3 / 3 / 5 / 5, every price Buy (Studio test) except the Featured (SOON only because the smoke's fake clock was
before the bundle's StartsAt), gift buttons on deals + packs, Featured "KOI / SKIN BUNDLE", Buy Offer2 → GemConfirm,
PointAt CoinPacks scrolls to the page end (1080 / 1080), controller LastError nil. **Found:** "1,200 Gems" wore the 11-05
POPULAR tag (my reader fell back to `Tag` when `PageTag` is empty on purpose). Fixed locally (ShopView 61,249 / 767975817):
a row with page copy owns its tag; push in the Shop's block.

**Live check of the rollback path (2026-11-12 00:49 UTC, in the Update List lead's playtest, at my request):** the live
11-05 Shop (Version ShopFinal) opened from the lobby's SHOP tab with the edited ShopController: DevBridge State Live = true,
Bound = true, Page = false, LastError = nil, Binder.Design = "Final"; prices drawn (TEST BUNDLE R$ 799, −30 %, 1,149 struck;
deals OWNED; gem packs R$ 99 / 219 / 479); BACK closed it; no Shop warnings or errors on client or server. Capture:
`build/captures/live_shopfinal_after_v2_client_0049Z.jpg`.

**Pause (2026-11-12 ~00:10 UTC):** the user answered "Pause the Shop" to "Run the builds one at a time, with the Shop
finishing first?"; Update List finished its Studio work at 00:52 UTC; FinalInventory next; the Shop resumes after it.

## Swap, suites and the live playtest (2026-11-12, the user asleep: "If you need to play test do it without my permission")

**Shop block (04:28:48 to 04:53 UTC; lead held `.studio_lock`, then `.playtest_lock` for the playtests).**

- ShopView tag fix pushed: 61,088 / 1129072214 → **61,249 / 767975817** (a row with page copy owns its tag: no PageTag
  = no tag; "1,200 Gems" lost the 11-05 POPULAR tag it had borrowed).
- **Swap 04:29 UTC** (`lead/swap.lua`): UI.WeaponShopScreen = the page (Version "ShopPage"); the 11-05 Shop (Version
  "ShopFinal") parked as Drafts.WeaponShopScreen_Final.
- First suites after the swap (Edit): Shop 286 passed / 4 failed, UIKit 145 / 0, Lobby 1,047 / 3. Every failure was
  a spec that took "any WeaponShopScreen whose Version isn't ShopFinal" to be the old Group 364 design. Both pickers now
  skip Version "ShopPage" too: `Tests.Lobby.LobbyScreens.spec` 36,665 / 3361614266 → **36,798 / 568676919**,
  `Tests.Shop.ShopMotion.spec` 8,488 / 3342294874 → **8,623 / 1912815201**. Reruns: Lobby/LobbyScreens 10 / 0,
  Shop/ShopMotion 11 / 0.

**Live playtest 1 (04:36–04:45 UTC, lobby only, Studio in front at 1,464 × 640): a real bug.** The page opened from
the lobby's SHOP tab (real click) with DevBridge State Live / Bound / Page = true, Design "Page", no LastError, prices
drawn. But:
- the three deal cards sat 8–14 px above their slots and the crate cards 15 px: the third deal card hid the bottom of
  "REFRESH IN 19H 21M" (`captures/live_shoppage_screen1_bug_0438Z.jpg`);
- the waiting GEM PACKS / COIN PACKS cards climbed ~230 px a second, forever: at 04:44 they were 88,825 px above the
  page and screen 2 showed only the two headers (`captures/live_shoppage_screen2_bug_0444Z.jpg`).

Cause: ShopPage `_makeCard` marked the card frame itself "Adopted", so its rest came from `ShopLayout:Rest(frame)`.
The layout's Adopt snapshots a card's PARTS only (it never lays out the card frame; its slot holds it), so for the frame
Rest answers the frame's live box. The card's mover then wrote rest + offset on top of its own last write every frame:
a stacked offset (the drop-in's From −14 px) that froze where the intro ended on screen 1 and grew without end on the
waiting lower sections (M14 holds them at From until they scroll in). ShopPage.spec's fake layout records the card in
Adopt too, so no spec saw it; the integration smoke checked prices and scroll, not positions over time.

**Fix (lead, after shop2-page's DONE):** the frame keeps the binder's own box; only its parts follow the layout.
- `LC.Screens.ShopPage` 202,300 / 3381460750 → **202,617 / 1931930907** (one hunk in `_makeCard`: `part == frame or`
  dropped, with a comment). Local copy `lead/code/ShopPage.lua`.
- `Tests.Shop.ShopPage.spec` 41,813 / 199808303 → **43,177 / 1198504069**: a new case with the REAL ShopLayout, "a card's
  rise never adds up: shown cards rest in their slots, waiting cards hold still". Red on the old binder first (04:45:43
  UTC, Shop/ShopPage 44 / 1: Deal1 at Y 0.313, not 0.5), then green: **whole Shop filter 291 / 0** (04:46:19 UTC). Local
  copy `lead/code/ShopPage.spec.lua`.

**Live playtest 2 (04:46–04:53 UTC): passed.** Captures `captures/live_shoppage_*.jpg`:
- screen 1: every deal / crate card in its slot (Y 0.5), "REFRESH IN 19H 12M" whole (`_screen1_fixed`); waiting pack
  cards hold still at From until they scroll in;
- Featured R$ 799 through the Studio stand-in ("TEST BUNDLE · nothing is charged", `_robux_prompt`) → "✓ OWNED" with
  its green splat (`_featured_owned`);
- gem buy: Cosmic Vault Crate → BUY WITH GEMS box with the odds (`_gem_confirm`); a real click on its BUY closed the box,
  600 gems paid, toast "+1 … added to your Inventory · OPEN" (`_gem_bought_toast`, Neon Arcade Crate 300);
- the counters' "+" (real click) glided to GEM PACKS: all ten pack cards drawn, gift buttons, Legendary shine on the coin
  cards (`_screen2_fixed`); GemPack1 + CoinPack1 through the stand-in: 4,670 → 5,170 gems ("+500"), 156,629 → 161,629
  coins ("+5,000"); the "+N" label back at its rest (`_packs_bought`);
- gift: a card's gift button (real click) → SEND A GIFT picker, "Nobody else is here - search any username"
  (`_gift_picker`); search "Roblox" → one row with GIFT (`_gift_search`); pick → "GIFT: 1,200 Gems to @Roblox · R$ 219"
  stand-in prompt (`_gift_prompt`), CANCELLED on purpose (nothing sent, no gems moved);
- Device Touch (Studio's 640 px tall view = the Tablet mode): the D42 touch row (`_touch_tablet`); Gamepad: the B glyph
  by BACK (`_gamepad`); BACK (real click) closed it in 1.55 s, lobby counters updated (`_back_to_lobby`); the lobby's
  gems "+" opened the Shop at GEM PACKS (`_lobby_gems_plus`, D44);
- client / server log: no Shop warning or error (one image failure, 106704634675254, is PartyUI's, already in
  `reference/update_list/build/lead/CHANGES.md`).

Studio test profile after the playtest: owns the KOI bundle, +Cosmic Vault Crate, +Neon Arcade Crate, 5,170 gems,
161,629 coins (Studio DataStore only; live profiles untouched).

**Fixed after the playtest (05:17 UTC, the polish sessions' playtests done):** the dim behind the pop-ups (GemConfirm,
GiftPicker) covered only the 16:9 window: on a wider screen the side margins stayed bright and BACK / the counters
(pinned to the screen's edges in Wide mode) stayed clickable behind a pop-up (`_gem_confirm`); on 16:10 (a MacBook) the
strips above and below stayed bright. Nothing lays the dim out (ShopLayout never names it; the binder only shows, fades
and wires it: a click on it cancels), so the template change is the whole fix: `UI.WeaponShopScreen.Screen.Board.Pop.Dim`
Size {1, 0}, {1, 0} → **{4, 0}, {4, 0}** (still centred, AnchorPoint 0.5, 0.5; attribute LeadNote), Pop.ClipsDescendants
false (it already was). The template build script has it too (`import/code/post_template.lua`, a lead block after the
dim's ShowTransparency).
Checked: Shop filter **291 / 0** (05:17:33 UTC); a short playtest (05:18 UTC): the GemConfirm's dim now covers the whole
1,464 × 640 view, margins, BACK and counters included (`captures/live_shoppage_dim_fullscreen.jpg`, the compact
5 × Quest Reroll confirm); a real click on the dimmed left margin cancelled the pop-up, the Shop stayed open and no gems
moved (`_dim_click_cancels`).

**Found, not changed:**
- Test tooling only: ShopController DevBridge "Confirm" calls the controller directly, so the binder's box stays open
  (a real BUY click closes it); DevBridge "Device" takes "Touch" ("Phone" is not in the binder's device list).
- Not seen live: the Phone mode (needs a view under 500 px tall), the pad focus ring (Studio's virtual pad doesn't reach
  the game). Both are covered by ShopPageLayout.spec (11 sizes) and ShopPage.spec (the pad graph).

**Full suite (Edit, 05:19–05:37 UTC, after the polish sessions' playtests): 8,524 passed, 4 failed, 94 skipped** (1,073 s:
three times the usual, swap 9.8 of 11.3 GB). No Shop, Lobby, UIKit or store failure. Two were failing before this build:
Maps/TidewaterPlaza "TestingMap validates without errors" (23 geometry errors) and Data/ItemRarity "the live match HUD's
WeaponName name gradients". Two were load flakes, green on a rerun at 05:38 UTC: Admin/AdminController 12 / 0 (an async
catalog pull) and Foundation/Schema 36 / 0 (a 0.05 s timing limit that measured 0.116 s under swap).

**Owed:** real product ids (every Robux price works only through the Studio stand-in until then); a live 2-account gift test; the
live RemoteFuzz pass; publishing.

**Rollback:** run `lead/rollback.lua` in Edit: the page goes back to Drafts.WeaponShopScreen_Page and the 11-05 Shop
returns to UI.WeaponShopScreen. No code change; the dispatcher picks the binder by Version.
