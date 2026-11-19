# Shop build — lead CHANGES (2026-11-04)

Record of the lead session "Detailed Shop Plan with videos". Contract: `../CONTRACT.md`.

## Pushed

| Script | Bytes | Checksum | Note |
|---|---|---|---|
| `LobbyController.Screens.ShopFinal` | 387 | 3619217380 | STUB (shop-screen replaces the source; children stay) |
| `LobbyController.Screens.ShopFinal.ShopMotion` | 15503 | 2282669920 | PLAN §5 as data + helpers; require OK, Fade found |
| `LobbyController.Screens.WeaponShopScreenV1` | 48194 | 3726054272 | the Group 364 binder, RENAMED from WeaponShopScreen (source unchanged) |
| `LobbyController.Screens.WeaponShopScreen` | 1687 | 915466850 | NEW dispatcher: Version "ShopFinal" -> ShopFinal, else V1; re-exports V1's fields + types |
| `LobbyController` | 123171 | 2439410728 | was 119611 / 3000666570; 8 exact-string edits (`edits_lobbycontroller_1.py`): SetCurrency gems x2, OnReveal -> ShopFinal:PlayIntro, Back -> ShopFinal:HandleBack, `shopFinal()` + soonRoute (D1), SHOP badge (D18), `WireShopBadge` + its call; no new top-level locals; compiles |

| `ShopFinal.ShopMotion` (edit 1) | 15855 | 26986576 | asked by shop-screen: `T.Counter` (E7 0.6 Cubic Out), `T.Toast` (0.15 / 2.6 / 0.35), Close.Gap comment; spec 8488 / 3342294874 (pace-rule exceptions + Counter, Toast.Out), 11 / 0 |
| `LobbyController` (edit 2) | 123430 | 1167237476 | `edits_lobbycontroller_2.py` (asked by shop-systems): StoreResult with Kind "Pack" / "Deal" returns early (ShopController's) |
| `LobbyController` (edit 3) | 125198 | 3798944650 | proposed by shop-controller (`../controller/proposals/`), reviewed + applied by the lead: `LobbyController:OpenShowroom({ BundleId } or { ItemId, SkinId?, Name? })` (D8 Inspect: bundle room or try-out over the Shop), closeRoom treats a Shop-opened room as a try-out (back to the Shop, no bundle card), module field `RoomFromShop`; no new top-level locals; compiles |
| `ServerStorage.Tests.Shop.ShopMotion.spec` | 8383 | 1961019804 | NEW: PLAN §5 numbers, the pace rule, switches, helpers, the dispatcher (11 / 0) |

Specs after the dispatcher: Lobby/LobbyScreens 10 / 0. After the LobbyController edits: Lobby 765 / 3 / 1 — the 3 are
LobbyDrips + LobbySpawnShine ×2, the known tween-timing specs that fail while Studio isn't drawing (92 s run = throttled);
re-run with Studio in front before the swap.

## Specs that read the live shop template (retarget at the swap)

- `Tests.Lobby.LobbyScreens.spec` (describe "WeaponShopScreen": V1 flows) → DONE before the swap: new helper `cloneShop364()`
  (the live shop while it is Group 364, else `Drafts.WeaponShopScreen_Group364`), used by its 3 Group 364 tests;
  36023 / 660097850 → 36665 / 3361614266 (inline edit, compiles); Lobby/LobbyScreens 10 / 0.
- `Tests.Lobby.LobbyLayout.spec` ("the weapons and shop screens fit every screen, clear of the top bar") → the Final
  template must pass, or audit it after ShopLayout's touch layout.
- `Tests.UIKit.UiScale.spec` (`authoredScreen(WeaponShopScreen)`) → check what it asserts on the shop.
- Name-only (no change expected): UIKit.UiScreens, UIKit.OpenWipe, Lobby.LobbyFlow, Lobby.BundleCard, Lobby.LateScreens, Lobby.LobbyCamera.

## Live scripts before the build (checksums 2026-11-04)

`studio_sums_2026-11-04.txt`; exact copies in `pull/` and `before/`.

## Notes

- Studio 0.746 (updated 2026-11-04 ~21:19 UTC) refuses HttpService to localhost from execute_luau ("not in the Assistant
  HTTP allowlist"). Every push goes through multi_edit / inline execute_luau + a checksum check.

## Cross-build agreements (2026-11-04)

- Gems: ONE additive `Gems` field at v12, owned by shop-systems (Missions lead agreed; Missions adds its own additive
  `Missions` field later). shop-systems pushed it: ProfileSchema 71733 / 1876010779, `DataService.Gems` 3162 / 3479034972,
  DataService 18054 / 2906429992 (`DataService:AddGems(player, n)`). Trade-off: a server rolled back to before Gems drops
  the field on save (harmless while product ids are 0).
- Missions' screen session adds a Pass branch after the Shop line in soonRoute + `WirePassBadge()` next to WireShopBadge;
  both builds message each other LobbyController's checksum after every edit.
- The Inventory build calls `ShopController:OpenAtPacks()` / `:Open()` from its "+" and empty-state SHOP buttons (lazy
  pcall-require, "Soon!" fallback) and reads `view.Gems`.

## Session pushes reported to the lead

| Session | Script | Bytes | Checksum | Note |
|---|---|---|---|---|
| shop-layout | `ShopFinal.ShopLayout` | 57568 | 1300612871 | (was 54952 / 869143870) fixed for the real template: "+" hit areas inside the screen and grown to 44 pt by the button itself, parts placed by centre (strokes / turns), soft-end value, float tolerances; spec 47207 / 2960638259 applied (rename + run unconfirmed: Studio dropped) |
| (first push) | `ShopFinal.ShopLayout` | 54952 | 869143870 | modeFor: Phone / Tablet / Board / Wide / Console; API Rest / Px / Box / ScrollTo / TouchAreas; the B glyph on BACK whenever a gamepad drives the screen (lead OK: the plan's console rule, as FinalSettings) |
| shop-controller | `Controllers.ShopController` | 50303 | 4187293205 | D18 client half: last visit = newest `Shop:<day>` in LobbyData.Seen (RequestMarkSeen once per day), else the session's; switch `ShopController.PersistVisit`; InspectItem → OpenShowroom |
| shop-controller | `ShopController.ShopView` | 31274 | 4068051857 | |
| shop-controller | `Tests.Shop.ShopController.spec` | 42405 | 268473351 | 25 / 0 / 0 |
| shop-controller | `LobbyScreen.HudPolished` | 100461 | 2034047828 | (was 99498 / 3125597986) the coin / gem "+" → `ShopController:OpenAtPacks()` (lazy pcall-require, Soon! fallback); Lobby/LobbyHudPolished 25 / 0 / 0 |
| (earlier) | `Controllers.ShopController` | 48689 | 330017307 | |
| shop-controller | `Tests.Shop.ShopController.spec` | 38160 | 1772654594 | 22 / 0 (fakes only): views, every buy path + the Studio stand-in prompt, StoreResult / PromptProductPurchaseFinished / timeout, timers, 00:00 UTC flip, D18 badge, OpenAtPacks, Open, Inspect |
| (first push) | `Controllers.ShopController` | 48661 | 2149433786 | `:Bind`, `:Open`, `:OpenAtPacks` (false while the live Shop isn't ShopFinal), `:GetBadge`, `.BadgeChanged`, `:HandleBack`, `:InspectItem` |
| shop-controller | `ShopController.ShopView` | 29566 | 459043298 | (was 29499 / 1100805875) |
| (first push) | `ShopController.ShopView` | 29499 | 1100805875 | pure view builder (Day 20761, REFRESH IN 1H 14M, ENDS IN 72D 01H, TEST BUNDLE R$ 799 in Studio test mode) |
| shop-ink | `ShopFinal.ShopInk` | 62180 | 4284204409 | (was 61797 / 1322243514) Deny(btn) = the grey flick only, the binder owns the SOON shake; the price Splat's authored Rotation is its rest. |
| shop-ink | `Tests.Shop.ShopInk.spec` | 45049 | 184071071 | 35 / 0 / 1 skipped (the StandIn / template pass switches on once they exist): parts, anchors, TimeScale 4, the droplet budget per tier, every switch, authored Rotation / Size kept, Close within 0.40 s, clean-up |
| (first push) | `ShopFinal.ShopInk` | 61797 | 1322243514 | compiles + requires; smoke test clean; spec next. InkFx = false keeps the clicked price's still Splat, the Point header splat, E6 gems, E5 shake (lead: keep) |
| shop-systems | `DataService.ProfileSchema` | 71733 | 1876010779 | `Gems` additive at v12 (absent → 0, validate 0..1e9, `view.Gems`) |
| shop-systems | `DataService.Gems` (new) | 3162 | 3479034972 | `get / check / add` inside Update mutators |
| shop-systems | `DataService` | 18054 | 2906429992 | `DataService:AddGems(player, n) -> (ok, reason?, balance?)` |
| shop-systems | `Tests.Shop.ShopCatalog.spec` | 13788 | 1132288158 | 13 / 0: rotation over 801 days, per-cycle coverage, UTC reset, shortTime, price ladder, Featured fields, pool, packs, product lookups, Studio switch |
| shop-systems | `Tests.Shop.StorePacks.spec` | 27880 | 152953841 | 14 / 0 before the D18 case was added (pack / deal requests, receipts saved first, replay, failed save, Refunded race, Studio test path vs NoProduct, catalog, validator, StoreSimulate / StoreReset, Gems); D18 case run pending |
| shop-systems | `InventoryService.Passives` | 8824 | 264922278 | (was 6961 / 3606195582) D18: `Shop:<UTC day>` accepted by isSeenKey (canonical digits), only the newest Shop key kept, older days ignored |
| shop-systems | `StoreService.Store` | 68940 | 2053526126 | (was 47186 / 2864977718) Pack / Deal purchases + grants (idempotent), Studio test path (product id 0 → simulated receipt through the real handler, StoreResult Simulated = true; live servers: NoProduct) |
| shop-systems | `StoreService` | 14437 | 4077889083 | (was 11509 / 1413345050) |
| shop-systems | `StoreService.StoreConfig` | 2251 | 1903160590 | (was 2095 / 1719742547) DayCheck 15 |
| shop-systems | `Shared.Networking.RequestSchemas` | 8277 | 4125118540 | (was 6655 / 1558432703) RequestStorePurchase Kind Pack / Deal |
| shop-systems | `Shared.Types.Net` | 25187 | 3956711361 | (was 23219 / 2721264628) types only |
| shop-systems | `Tests.Data.StoreService.spec` | 31502 | 654748789 | 4 exact-shape asserts gained Kind; 21 / 0 |
| shop-systems | `Tests.QA.Integration.RemoteFuzz.spec` | 24973 | 733388993 | template + PackId / DealId (playtest-only: run with the suite) |
| shop-systems | `LobbyController.ProfileAdapter` | 17802 | 1339792004 | `LobbyData.Gems` (0 when absent) |
| shop-systems | `Shared.Config.ShopCatalog` (new) | 19449 | 1132528643 | Featured TEST BUNDLE (R$ 799 struck 1,149, -30%, Art nil); 48 deal skins by rarity (149–449), `dealsFor(day)` 3/day, no repeats in a day or vs yesterday, all 48 per 16-day cycle; packs 500 / 1,200 / 3,000 Gems at R$ 99 / 219 / 479; `shortTime`, `refreshText`, `endsText`; `StudioTestPurchases = true` |

## 22:38 UTC: app restart + Studio reconnect

The app restarted twice (≈ 21:45 and ≈ 22:18 UTC) and paused every linked session; each was resumed with a message.
Studio's MCP link reconnected with a new studio_id `b278d768-3c21-4f96-8fee-002646e87c81` (Studio itself did NOT restart:
its process has run since 21:20 UTC, so the "Team Create" reason I gave first was unverified — my check for it was wrong).
Everything pushed was still there: LobbyController 123430 / 1167237476, dispatcher 1687 / 915466850, V1 48194 / 3726054272, ShopFinal stub
387 / 3619217380, ShopMotion 15855 / 26986576, ShopInk 62180 / 4284204409, ShopLayout 124 (stub), ShopCatalog
19449 / 1132528643, ProfileSchema 71733 / 1876010779, DataService.Gems 3162 / 3479034972, Tests.Shop.ShopMotion.spec.

## The raw import (shop-import, ~23:00 UTC)

`StarterGui.UI.Drafts.ShopScreen_Import` (Enabled false, Board mode): 176 parts (Frame 46, ImageButton 10, ImageLabel 76,
TextLabel 44), anchors not 0.5: 0, 0 missing assets. Checks at 11 sizes: nothing off screen, no new overlaps, max section
error vs Figma 0.00 px; inner 176 / 176 worst 0.00 px (rotation-aware); 44 labels, none squeezed. 34 uploads
(`import/uploads.json`). Studio wasn't drawing, so the compare is a redraw from the uploaded PNGs vs the Figma render
(`import/compare_import.jpg`, mean diff 2.5 / 255). Lead nit sent: BEST VALUE's label touches its tag's right edge.
Figma lock released 17:17 local, TEMP page deleted by id.

## Other builds' edits to shared files (mirror kept exact)

- FinalWeapons (wf-range) edited `LobbyController.openRoom` (3 exact strings, `reference/final_weapons/build/range/LEAD_EDITS.md`)
  on top of my edit 3 → LobbyController 125529 / 2782974317; my `code/LobbyController.lua` rebuilt from their edits and
  matches. Showroom is 44,569 / 2765481810 (their Test Range). Effect on the Shop: Inspect on a daily-deal skin
  (`Showroom.tryOutBundle` via `OpenShowroom`) opens their Test Range; the Featured bundle still opens the bundle room;
  rollback switch Showroom attribute `TryOutScene = "Room"`.

## The template (shop-import, ~23:10 UTC)

`StarterGui.UI.Drafts.WeaponShopScreen_Final` (Enabled false; Version "ShopFinal"; ScreenGui settings copied from the
live WeaponShopScreen): CONTRACT §3 tree exactly. Frame 45, ImageButton 10 (7 BuyBtn, BackBtn, 2 PlusBtn), ImageLabel 83,
TextLabel 46, 56 Pose UIScales; anchors not 0.5: only OldPrice.Strike (0, 0.5) by contract. Every BuyBtn: Face /
SelectedFace (halftone baked) / OwnedFace / Splat (#FFC25A, ImageTransparency 1, Rotation −33.57 cards / −41.39 Featured)
/ Label / Pose; rests flat. Checks: 11 sizes, no off-screen, no new overlaps, 0.00 px vs Figma; inner 184 / 184 at 0.00 px;
42 labels, none squeezed. Redraw compare `import/compare.jpg` (mean diff 2.5 / 255). Owed when Studio draws: a real capture
+ a fetch check of the 34 picture ids. Binder notes: `import/README.md` §2 (the "Name" child trap: use FindFirstChild).
`ServerStorage.ShopImportStage` kept for quick rebuilds; delete once final.

## The binder (shop-screen, ~23:25 UTC)

`LobbyController.Screens.ShopFinal` = 108491 / 3416558290 (replaced the stub; children kept) + `ShopFinal.StandIn`
17384 / 344572151. Smoke on a clone of the template with the real ShopLayout (Board) + ShopInk: PlayIntro → closed pose,
M1 ends 0.61 s after Start, OldPrice −8°, strike drawn; click → selected look; SetShop fills + SOON dark; HandleBack → M9 →
closed at 0.40 s, actions.Back() once; Destroy leaves 0 runtime parts. HandleBack asks ShopController's OnBack first (the
Studio prompt), else PlayClose(actions.Back). OnBuy at the click (the controller owns PromptDelay). Spec next.

Studio hung ≈ 23:09–23:24 UTC (process state U, log stalled); the log moved again at 23:24; my MCP client lost the
Studio connection for a while (other sessions kept pushing).

## 23:25–23:35 UTC: Studio's MCP link down

Studio's log shows its built-in MCP websocket failing from ≈ 23:04 (`Disconnected - Websocket closed`, a
WebSocketTransport error at 23:07); `list_roblox_studios` has been empty for every session since ≈ 23:25. The Studio
process (pid 63293, up since 21:20 UTC) shows state U. Sessions told to hold. Whether the place is Team Create (edits
saved as they're made) is NOT verified: save in Studio before any restart.

Cause found by shop-ink (23:29 UTC): the Mac is out of memory — swap 9.0 of 10 GB used on an 8 GB Mac, Studio paged out
(RSS 56 MB, state U), its log ~14 min behind; ~25 Claude sessions (4 builds), ~60 Chrome processes and Discord are open.
shop-ink's template pass ran once at 23:04: 35 / 1 (its spec called `ink:Dot(card.Name)`: the card's Name property, not
the label; fixed locally, ShopInk 63,572 / 2790280724 + spec 45,977 / 2348780902 not pushed yet).

## PAUSED 2026-11-04 ≈ 23:50 UTC (the user: "Just wait till the other stuff is done then start on this")

The Mac ran out of memory (swap 9.4–9.7 of 10 GB; four builds ≈ 25 sessions + Studio up 2.5 h), Studio was paged out and
its MCP link kept dropping. The user chose to finish the other builds (FinalWeapons, Inventory, Missions) first. Every Shop
session was told to stop touching Studio. The other leads will message me when their builds no longer need Studio
(Weapons and Inventory acknowledged; Missions messaged).

Everything pushed is inert until the swap: the live shop is still Group 364; LobbyController's Shop branches act only
when the live WeaponShopScreen has Version "ShopFinal"; ShopController:OpenAtPacks() returns false until then.

### Resume checklist (in order)

1. Studio responsive (`return 1`); re-check every Shop script against the tables above (re-push anything missing).
2. Dispatcher bind-failure fallback: verify / push `code/WeaponShopScreen.lua` 2928 / 2745223834 (a pcall around
   ShopFinal.new, gui attribute BindError, an inert V1-API binder; `edits_dispatcher_1.json`), and LobbyController edit 4
   (`shopFinal()` also requires no BindError; `edits_lobbycontroller_4.json`; on the 125529 base → 125671 / 1954077919;
   rebuild on the current Studio copy if others edited it meanwhile).
3. ~~Missions overwrote RequestSchemas / Types.Net / RemoteFuzz~~ FALSE ALARM (Missions lead, ≈ 00:00 UTC): its checksums were an
   announcement; every Studio call timed out before writing, so the Shop's RequestSchemas 8277 / 4125118540, Types.Net
   25187 / 3956711361 and RemoteFuzz 24973 / 733388993 are untouched. When Studio answers, Missions adds its hunks on top
   of the live files (keeping every PackId / DealId line) and sends the new checksums. Resume check: those files still
   carry Kind "Pack" / "Deal" + PackId / DealId.
4. Sessions' Studio steps, one at a time under `.studio_lock` (shop-import's BEST VALUE check is DONE: 106 / 121 of its tag in
   the template + Templates.Tags + the raw import; inner checks 184 / 184 and 176 / 176 at 0.00 px): shop-ink (push ShopInk 63,572 / 2790280724 + spec 45,977 /
   2348780902, template pass), shop-layout (rename ShopLayoutSpec → ShopLayout.spec, top-bar audit, run), shop-systems (D18 run DONE per Studio's log: Shop/StorePacks 15 / 0 incl. the D18 case, Data/Passives 10 / 0; left: one read
   confirming StorePacks.spec = 27880 / 152953841), shop-screen (push the one-line StandIn fix + the 33-case ShopFinal.spec, run it; the binder in Studio is now
   109554 / 1972975774), shop-layout (push ShopLayout 63,124 / 1028860171 + spec 53,647 / 62988184, rename, run: the spec
   now audits the safe frame + top bar in 44 device layouts; NEW switch `ShopLayout.ClearTopbar` (default true, lead OK)
   moves the phone row below Roblox's top bar when the real inset needs it — ~14 pt lower / ~4 % smaller than the approved
   phone video; false = the video's layout exactly; tell the user).
5. Swap (`lead/swap.lua`, inline), then retarget UIKit/UiScale.spec (the Final bakes its shadows: require UIShadows only for
   the Group 364 shop) and Lobby/LobbyLayout.spec (the Final's layout is audited by Shop/ShopLayout).
6. Filters Shop, Lobby, UIKit; the full suite; RemoteFuzz (playtest-only).
7. Live playtest (PC, phone / tablet emulation, gamepad): SHOP tab → wipe → M1; hover, click → Studio prompt → granted /
   cancel; packs → gems fly; OWNED; Inspect → bundle room / Test Range → back; "+" → packs; Back / B / Backspace → M9.
8. Records: this file, PLAN.md status, memory.

23:50–00:00 UTC: Studio stuck at ~10 GB resident, 0 % CPU, ~38 MB free on the Mac; every Shop session paused with nothing in flight.
00:25 UTC: FinalWeapons done with Studio except its live playtest (after the save + restart the Missions lead is arranging
with the user); LobbyController unchanged at 125,529 / 2782974317. Its full suite showed the known Shop/ShopInk template-pass
failure (ShopInk:301, the spec's `ink:Dot(card.Name)`): fixed locally by shop-ink, pushed on resume.
00:30 UTC: the user is saving + restarting Studio (Missions lead's note; it was at ~7 GB). On resume, re-check every Shop checksum first (checklist step 1): the studio_id will change.
03:41 UTC: Studio is back after a real app restart (Missions lead's note). New studio_id **5ba61b59-c4fe-4c66-8797-77c63de7e1a1**.
Queue before the Shop resumes:
  1. the Weapons live playtest (~15–20 min, .playtest_lock);
  2. the Missions pushes. ms-systems sends the new Remotes / RequestSchemas / Types.Net / RemoteFuzz checksums, and
     ms-screen sends LobbyController's.
Then checklist step 1, with the new id. Step 2 rebuilds edit 4 on Missions' LobbyController. Step 3 checks that Missions' hunks kept every
PackId / DealId line. The six Shop sessions get the new id when each one resumes; they are not messaged now, because waking
six idle sessions costs memory.
03:45 UTC (22:45 EST): the Missions pushes started (Missions lead). The user put off the Weapons playtest. Missions passed on my
asks: ms-systems keeps the Shop's Pack / Deal lines and sends me Remotes / RequestSchemas / Types.Net / RemoteFuzz, and ms-screen
sends LobbyController's new checksum. Missions sends one "done with Studio" line once its swap, suites and playtest are done.
The Shop resumes after that line and the Inventory lead's. Before resuming, check that no .playtest_lock is held: the
put-off Weapons playtest may claim Studio at any time.

## RESUMED 2026-11-05 03:50 UTC (the user: "continue working on this")

Studio 5ba61b59-c4fe-4c66-8797-77c63de7e1a1 (restarted ≈ 03:39 UTC). The Missions build is pushing at the same time. Shop
sessions run one at a time under `.studio_lock`. The swap, full suite and playtest wait for Missions' "done with Studio" line.

- **Step 1 (03:50 UTC):** every Shop script survived the restart with the sums in the tables above, including:
  - ShopFinal 109554 / 1972975774, ShopMotion, StandIn 17384, ShopInk 62180, ShopLayout 57568, V1;
  - LobbyController 125529 / 2782974317 (Missions has not edited it yet);
  - ShopController, ShopView, HudPolished, ProfileAdapter, DataService + Gems, Store / StoreService / StoreConfig,
    Passives, ShopCatalog;
  - every Shop spec.

  The template is still Version ShopFinal with 250 descendants, the raw import has 181 descendants, and ShopImportStage
  is still there.
- **Step 2:** the dispatcher fallback **had landed** before the "Connection closed": WeaponShopScreen = 2928 / 2745223834.
  LobbyController edit 4 waits for ms-screen's LobbyController push; it will be rebuilt on that copy.
- **shop-systems' last item is done:** StorePacks.spec = 27880 / 152953841.
- **Step 3 (ms-systems still pushing):** Missions' new versions keep every Shop line.

  | File | Now | What the Shop needs in it |
  |---|---|---|
  | ProfileSchema | 73790 / 2096706258 | Gems: field, MaxGems, default 0, repair, validate, view (Missions sits beside it) |
  | RequestSchemas | 9690 / 2564921544 | Kind Pack / Deal, PackId x4, DealId x4 |
  | Types.Net | 27045 / 731171658 | PackId x5, DealId x5 |
  | RemoteFuzz.spec | 25555 / 2288196285 | PackId, DealId |
  | Remotes | 15464 / 3635151554 | (Missions') |

  Re-check when ms-systems sends its final sums.
- **Step 5 prep (lead; no-ops until the swap):**

  | Spec | Before | After | Change |
  |---|---|---|---|
  | UIKit/UiScale.spec | 10117 / 3907572478 | 10284 / 57024549 | UIShadows are required only when the shop isn't ShopFinal; the Final has 3 based UIStrokes and 0 UIShadows |
  | Lobby/LobbyLayout.spec | 13365 / 247722376 | 13896 / 2396342932 | both shop loops skip a ShopFinal shop, which ShopLayout.spec audits |

  Both compile. The exact strings are in `edits_specs_swap.json`.
- 03:52 UTC: shop-ink resumed (push ShopInk + spec, template pass).
- ~04:00 UTC: ms-screen (Missions) edited LobbyController, 125529 / 2782974317 → 129448 / 19023051, with five exact
  strings: the Pass branch after the Shop line in soonRoute, WirePassBadge after WireShopBadge, the PassScreen Back hook,
  TabPrev / TabNext for PassScreen, and the module fields PassCall / WirePassBadge. Their copy is kept as
  `pull/LobbyController_129448_ms-screen.lua`.
- **LobbyController edit 4, rebuilt on that copy and pushed** (one exact string in `shopFinal()`; `edits_lobbycontroller_4.json`):
  129448 / 19023051 → **129590 / 3203544509**. It compiles, and ms-screen has been told. The mirror is `code/LobbyController.lua`;
  the old edit-4-on-125529 mirror is kept as `code/LobbyController.edit4_on_125529.lua`. Step 2 is DONE.
- ~04:05 UTC: ms-systems (Missions) sent its final sums for the shared files:

  | File | Final sum |
  |---|---|
  | Remotes | 15464 / 3635151554 |
  | RequestSchemas | 9690 / 2564921544 |
  | Types.Net | 27045 / 731171658 |
  | RemoteFuzz.spec | 25555 / 2288196285 |
  | ProfileSchema | 73790 / 2096706258 (unchanged) |

  These are exactly the versions checked at 03:50 UTC, so **step 3 is DONE**: the Shop's Pack / Deal, PackId / DealId and
  Gems lines are all there. Their Edit-mode runs after the push:

  | Filter | Result |
  |---|---|
  | Shop/StorePacks | 15 / 0 |
  | Data/StoreService | 21 / 0 |
  | UIKit/Contracts | 10 / 0 |
  | Core/Contracts | 10 / 0 |
  | Foundation/Net | 34 / 0 |
  | Damage/NoClientDamage | 3 / 0 |

  RemoteFuzz skips in Edit mode, so it runs with the playtest suite (step 6).
- 03:58 UTC (shop-ink): **ShopInk pushed**, 62180 / 4284204409 → 63572 / 2790280724, as 16 exact strings in one multi_edit.
  The lead verified it at 04:03 UTC. **The spec push is blocked:** Claude Code's auto-mode permission check refused shop-ink's
  execute_luau that renamed `ShopInk.spec` → `ShopInkSpec` ("Interfere With Workloads"). ShopInk.spec is still
  45049 / 184071071, and nothing else was created. Per the permission rules the lead does NOT do that step for it. **Asked the
  user.** The ready edits are in `ink/push/ShopInk.spec.lua.edits.json` (target 45977 / 2348780902).
- 04:01 UTC: one "Target is not reachable" from Studio. The Mac is nearly out of memory again: swap 8.6 of 9.2 GB, and
  RobloxStudio is at 7.8 GB footprint (7.4 GB compressed) after only 22 min. There are 48 `claude` processes (~250 MB each),
  and Discord's helper is at 1.3 GB.
- 04:04 UTC: shop-layout resumed (push ShopLayout + spec, rename, run), with instructions to stop and report if a call is refused.
- ~04:16 UTC (shop-layout, while the lead waited on the user's answers):
  - **ShopLayout pushed and run:** Shop/ShopLayout **17 / 0 / 0** on the real template (11.5 s).
  - The module is now 63,283 / 929089069 (local fix after run 2: the 720p board sat 0.1 px under the bar). The spec was
    renamed ShopLayoutSpec → ShopLayout.spec (that rename was allowed).
  - ClearTopbar = true keeps Roblox's top bar clear (phones: k = 449 / (H − bar − 1)). The gui attribute ClearTopbar = false
    restores the plan's layout exactly.
- 04:22–04:29 UTC (Missions lead): full suite with the Missions and Inventory swaps live, Shop not swapped, screen locked:
  **7609 / 8 / 94**. None of the failures are from Missions, Inventory or the Shop; 6 of the 8 are draw-timed specs.
- **11:16 UTC, the user's answers (≈ 7 h later):**
  - "You update it in place" (the ink test): **done.** Tests.Shop["ShopInk.spec"] 45049 / 184071071 → **45977 / 2348780902**,
    with shop-ink's 3 edits applied in place and no rename. The write happened only after the old sum, single matches, the
    result sum and compiling all checked out.
  - "Archive them": **done.** shop-import, shop-systems and shop-controller are archived.
- 11:17 UTC: **Shop/ShopInk 37 passed, 0 failed, 0 skipped** (8.7 s, the template pass included), under .studio_lock. The
  execute_luau reply was "Target is not reachable", but Studio's log has the TESTS PASSED line. Lock released 11:18 UTC.
  Studio is at 8.15 GB footprint, and the screen is unlocked.
- 11:20 UTC, **HOLD again** (Missions lead): Studio was not restarted. It is still the 10 GB process from 03:39 UTC, and the user
  only unlocked the Mac. The Missions lead has asked the user for ⌘Q + reopen WIP. The order after the restart:
  1. the Inventory playtest;
  2. the Missions playtest;
  3. "Missions done with Studio" to me, with the new studio_id;
  4. the Shop: shop-screen's StandIn + ShopFinal.spec push and run, the swap, the filters + one full suite, the Shop playtest.

  shop-screen had just started its push, so it was told (by title, for delivery mid-turn) to finish only its current write,
  verify it, skip the spec run, release `.studio_lock` and wait. My 11:19 proposal (Shop swap before the restart) is withdrawn.
- 11:19:47 UTC (shop-screen): held cleanly. It took the lock, made one read-only call and released the lock, with **no
  writes**. Studio has:
  - ShopFinal 109,554 / 1972975774 (= local);
  - StandIn 17,384 / 344572151 (old; local 17,714 / 1069185873, not pushed);
  - Tests.Shop.ShopFinalSpecSource 32,455 / 2922072816 (old draft, not renamed, never run).

  There are no staged StringValues and no DevTools attribute. All four of its owed steps remain, and it is waiting for
  "resume" with the new studio_id.
- 11:26 UTC: **Studio restarted** (the user). The new studio_id is **5bfbe2fc-ef4a-48c4-88ec-3846648332f5**.
- 11:47 UTC: the Inventory lead edited LobbyController, 129590 / 3203544509 → **129958 / 3855641186**. It added 5 lines in
  runAction "Back" after the Inventory CloseCard block: `InventoryCall("HandleBack")`, active only while the InventoryScreen
  is shown.
- Lead check (read-only, ~11:50 UTC): every Shop line is intact.
  - shopFinal() with the BindError check (line 3007), the Shop HandleBack block (2183), the StoreResult Pack / Deal early
    return (1744), WireShopBadge / ShopBadge, OpenShowroom (3175) and PlayIntro.
  - The local mirror was rebuilt by adding those 5 lines and matches 129958 / 3855641186. The previous mirror is kept as
    `code/LobbyController.129590_shop_edit4.lua`.
- Studio queue: the Inventory re-test (holds .playtest_lock), then the Missions playtest, then the Shop.
- 11:55 UTC: **the Inventory is done with Studio** (Inventory lead). Its live playtest passed with two small fixes, and it
  released .playtest_lock. Final shared sums: LobbyController 129958 / 3855641186 (= the lead's mirror) and
  InventoryController 54318 / 1241190754. Missions' live playtest goes next, then the Shop.
- Shop playtest checklist addition: the Final Inventory's "+" and empty-state SHOP buttons call
  `ShopController:OpenAtPacks()` / `:Open()` (pcall, "Soon!" fallback). After the swap they must open the Final Shop at
  the packs.
- 12:36 UTC: **Missions done with Studio** (Missions lead). Studio is the Shop's now. studio_id 5bfbe2fc-ef4a-48c4-88ec-3846648332f5.
  Shared files are unchanged: LobbyController 129958 / 3855641186, RequestSchemas 9690 / 2564921544, Remotes
  15464 / 3635151554, Types.Net 27045 / 731171658, RemoteFuzz.spec 25555 / 2288196285. At 12:37 Studio was at 5.2 GB, swap
  6.9 / 8.2 GB, the screen was unlocked, and the Missions lead's caffeinate was stopped.
- 12:37 UTC: shop-screen resumed under .studio_lock. Its first Shop/ShopFinal run (12:39:56 UTC) was **28 passed, 6 failed**,
  with log warnings `[ShopFinal] ShopLayout:Apply failed: The Parent property of UIAspectRatioConstraint is locked`.
  shop-screen is fixing.
- 12:43 UTC: the Missions lead pushed a user-asked follow-up (hide the Quest Completed banner while Missions is open):
  MissionsController 16067 / 2064279189 and its spec 11309 / 3128045840; no Shop or shared files. The lead gave it a "go"
  for one ~5 s `Missions/MissionsController` filter in shop-screen's fix gap.
- Lead prep: `PLAYTEST.md` (15 steps, through the ShopController / LobbyController DevBridges).
- 12:48:52 UTC (shop-screen): **Shop/ShopFinal 33 passed, 0 failed, 0 skipped** (run 2; run 1 was 27 / 6). Lock released.

  | Script | Now | Change |
  |---|---|---|
  | ShopFinal (binder) | **110052 / 133482867** | 7 exact edits: hover / pad-focus / device anims started one Step late; Step now passes its clock from before the advance to `_render` |
  | ShopFinal.StandIn | **17714 / 1069185873** | `template()` returns the live UI.WeaponShopScreen once it is Version ShopFinal |
  | Tests.Shop.ShopFinal.spec | **34020 / 835785938** | renames were allowed |

  The spec's other fixes: `perPx` (a ServerStorage clone IS laid out against the Edit viewport, so it takes the production
  drawn-parent path), and `_rest()`'s Size vs Position.
- **12:51 UTC: SWAPPED LIVE.** UI.WeaponShopScreen is now the Final Shop (250 descendants, Version ShopFinal). The Group 364
  screen is parked as `Drafts.WeaponShopScreen_Group364` (Note attribute), under one undo step. Before writing, the swap
  checked 12 sums:

  | Script | Sum |
  |---|---|
  | ShopFinal | 110052 |
  | StandIn | 17714 |
  | ShopInk | 63572 |
  | ShopLayout | 63283 |
  | ShopMotion | 15855 |
  | dispatcher | 2928 |
  | V1 | 48194 |
  | LobbyController | 129958 / 3855641186 |
  | ShopController | 50303 |
  | ShopView | 31274 |
  | HudPolished | 100461 |
  | ShopFinal.spec | 34020 |

  The ScreenGui settings were copied over: DisplayOrder 0, IgnoreGuiInset true, ResetOnSpawn false, ZIndexBehavior
  Sibling, ScreenInsets DeviceSafeInsets, Enabled false (the runtime enables it). Rollback: `rollback.lua` (inline,
  Edit mode).
- 12:51 UTC: filters Shop → UIKit → Lobby started in task.spawn (DevTools attributes `ShopLead_<filter>`).
- 12:52 UTC, filters after the swap (Edit, Studio behind other windows):

  | Filter | Passed | Failed | Skipped | Time |
  |---|---|---|---|---|
  | **Shop** | **195** | **0** | 0 | 6.6 s |
  | UIKit | 128 | 3 | 1 | 10.7 s |
  | Lobby | 952 | 3 | 1 | 31.2 s |

  The 6 failures are exactly the known draw-timed specs: UiFx ×2, UiFxOoze ×1, LobbyDrips ×1, LobbySpawnShine ×2. They fail
  whenever Studio isn't drawing, and the Missions lead listed the same 6. The retargeted UIKit/UiScale and Lobby/LobbyLayout
  pass with the Final shop live, and so does Lobby/LobbyScreens (cloneShop364 → the parked Group 364).
- Specs outside Shop / UIKit / Lobby that mention the shop: only Data/StoreService.spec (StorePacks; 21 / 0 at 04:05, Store
  unchanged since).
- Order from here: live playtest first, while Studio is ~5 GB; then the full suite plus the 6 draw-timed specs with Studio
  in front. The last full suite left Studio at 10.7 GB, and a playtest on top risks a crash. Waiting for the user to bring
  Studio to the front.
- **13:13–13:24 UTC, LIVE PLAYTEST** (Studio in front, 15 fps, viewport 1464×640, .playtest_lock). The user was asked
  first ("Studio is in front").
  - **PASSED:**
    - Bind: Live, Design Final, layout and ink real, no BindError.
    - SHOP tab → wipe → M1 (OldPrice −8°, strike, the −30 % stamp, BACK slides in).
    - Wide layout at 1464×640.
    - D7 click rule: yellow splat on the left, then the Studio stand-in "nothing is charged".
    - Cancel: dries, nothing granted.
    - Deal3 MOON DUST bought (server: `bought Deal InkPistol_MoonDust`, receipt studio-…), ✓ OWNED, splat dried.
    - Pack1: `bought Pack Gems500` ×2, gems fly (E6), "+500".
    - Inspect Featured → bundle room (KOI · INK AK) → the room's BACK → the Shop.
    - Inspect Deal3 → the FinalWeapons Test Range → EXIT → the Shop.
    - BACK → M9, the lobby at 0.38 s.
    - The lobby's gem "+" → OpenAtPacks → the Shop + M8 point.
    - Gamepad: B glyph and focus ring.
    - Logs: no Shop / Store errors on Client or Server.
  - The join bundle card popped over the Shop once per join (pre-existing).
  - Studio test profile writes: +InkPistol_MoonDust skin, +1,000 gems (70 → 1,070).
  - **BUG 1, FIXED (lead):** the gem counter counted twice: 570 → 1,070 from the profile, then the landing gems →
    1,385 → back to 1,070. The profile reached the client ~1.2 s before the StoreResult.
    - Fix: ShopController `gemsShown` holds `p.GemsBefore` while a purchase is pending. ShopController 50303 / 4187293205
      → **50757 / 2930929159**.
    - New spec case: Tests.Shop.ShopController.spec 42405 / 268473351 → **43820 / 1789950834** (in place).
    - Shop/ 196 / 0 / 0 at 13:25:54 UTC.
    - Before copies and edits are in `../controller/before_lead_fix/`. Re-check live: pending.
  - **BUG 2, test artefact only:** LobbyController DevBridge "Back" (a flow-level dispatch) leaves a Shop-opened room
    open, and the next Inspect says "The preview room isn't ready yet". The player paths (the room's BACK, Esc / B →
    closeRoom) return to the Shop correctly.
  - **BUG 3, OPEN → shop-layout (13:27 UTC):** touch at 1464×640 → Mode Tablet. The cards are 229×511 in a row 391 tall,
    so names and prices are clipped. The Featured price, ENDS IN and −30 % are clipped too. FEATURED / LEGENDARY text
    overflows its tags, and REFRESH overlaps the CURRENCY PACKS header. It is the same on a fresh open. Captures are in
    the session's tool-results.
- 13:26:27 UTC: FULL SUITE started (Edit, task.spawn → DevTools `ShopLead_Full`). `.studio_lock` released for shop-layout.
- **13:30:27 UTC: FULL SUITE with the Final Shop live** (Edit, Studio in front): **7661 passed, 2 failed, 94 skipped**
  (238.8 s). Both failures are known from before these builds (the Weapons lead's 11-04 suite and the Missions lead's
  04:22 suite had them too):
  - InputCamera/KeyBindsRuntime "HudKeycaps … Reload";
  - Maps/TidewaterPlaza "TestingMap validates without errors".

  All 6 draw-timed specs pass with Studio drawing, and nothing from the Shop fails.
- **13:49 UTC (shop-layout): BUG 3 FIXED in ShopLayout; the binder is untouched.**
  - Cause: the Row's CanvasSize was `fromScale(CW/W, 1)`. A ScrollingFrame's CanvasSize Scale counts in its PARENT (the
    Board, 800 canvas px), not in the row (489), so the canvas was 640 px tall inside a 391 px row and every card drew
    1.64× too tall. The TextScaled tag and header texts grew with their boxes.
  - Fix: `fromScale(CW/W, RH/H)`. ENDS IN with two-digit days is now kept inside its pill on touch.
  - Sums: ShopLayout **63,875 / 1800575136**, Tests.Shop.ShopLayout.spec **66,766 / 3713516238** (the lead verified both
    at ~14:00 UTC).
  - New spec section "drawn on touch: the binder and ShopLayout together" at 11 sizes (1464×640, 1024×768, 1180×820,
    1366×1024, 1280×800, 1366×768, 667×375, 844×390, 932×430, 915×412, + ClearTopbar off).
  - Shop/ **155 / 0 / 0**.
- ~14:00 UTC: the Mac's screen is locked again (CGSSessionScreenIsLocked), so Studio isn't drawing. The 5-minute live
  re-check (touch layout + gem counter + a PC look) waits for the user to unlock with Studio in front.
- PLAN.md status: **BUILT + LIVE in WIP (2026-11-05)**.
- **13:53–13:58 UTC, live re-check** (the user: "Studio is in front"; viewport 1464×640, 15 fps):
  - **Touch: VERIFIED LIVE.** Mode Tablet, row 1464×391 with a canvas exactly 391 tall. Card1 229×312 inside the row;
    Featured 408×381 with its Price, Timer and −30 % inside; nothing outside the row. FEATURED / LEGENDARY fit their
    tags, and REFRESH clears CURRENCY PACKS. Capture: ShopTouch_Fixed.
  - **Gem counter: STILL double-counted live** (1,070 → 1,570 → 1,884 → 1,570). There was a second source:
    LobbyController calls `shopBinder:Refresh(shopView())` on every profile change while the Shop shows, and the binder's
    `_dataCounters` counted the raw profile gems at once.
    - **Fix 2 (lead):** the binder's `_dataCounters` returns early on the Refresh path when ShopController is bound
      (`self._ctlBound`). Screens.ShopFinal 110052 / 133482867 → **110434 / 1291303652**.
    - New spec case: Tests.Shop.ShopFinal.spec 34020 / 835785938 → **34736 / 1075525673** (in place).
    - Filter Shop **200 / 0 / 0** (13:56:25 UTC).
    - Before copies and edits: `../screen/before_lead_fix/`.
  - Re-check after fix 2: the screen locked again at ~13:57 (0 RenderStepped, viewport 1×1), so no frames. The binder's
    state proves the fix: after the profile (2,070) and the grant, Counters.Gems = Target 1570 (unmoved), Hold 2070,
    Flying true, so the landing gems will count 1,570 → 2,070 with no overshoot. With the old code, Target jumped to
    2,070 before the flight. **The animation itself has not been seen drawn.**
  - Studio test profile: 2,070 gems after three 500-gem test packs.
  - Play stopped 13:58; `.playtest_lock` released.
