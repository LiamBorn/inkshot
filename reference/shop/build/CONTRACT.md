# Shop build — CONTRACT (2026-11-04)

Every Shop build session reads this first, then `reference/shop/PLAN.md` (the plan the user approved; every number in it is
the number to build). If this contract and the plan disagree, this contract wins; ask the lead if unsure.

**The user's ask (2026-11-04):** "Look at the entire plan and implement it into Studio 1. Make sure to import this frame from
Figma into Studio, make sure its scaled for all devices Mobile, Console, and PC 2. Make sure all the features that are from
the plan are working with Studio. I might change some stuff after its implemented if needed." Then: "Open up multiple
chats/worktrees to speed up the process".

**Lead:** session "Detailed Shop Plan with videos" (this contract's author). **Decisions:** every ★ in PLAN.md §8 is built
(D1–D29), with the user's own picks (D7 click rule, D24, D29 +8°). Nothing is re-asked.

---

## 1. Sessions and ownership

| Session (title) | Short name | Owns (creates / edits) | Folder |
|---|---|---|---|
| Detailed Shop Plan with videos | **lead** | this contract; `ShopFinal.ShopMotion`; the dispatcher `Screens.WeaponShopScreen` (+ rename of the old binder to `WeaponShopScreenV1`); every **LobbyController** edit; ScreenPolicy if needed; swap / rollback; full suite; every playtest; CHANGES.md; PLAN status; memory | `build/lead/` |
| Shop build: Figma import + template | **shop-import** | the Figma → Studio import `StarterGui.UI.Drafts.ShopScreen_Import` and the runtime template `StarterGui.UI.Drafts.WeaponShopScreen_Final` (§3); every uploaded picture | `build/import/` |
| Shop build: screen binder + motion | **shop-screen** | `LobbyController.Screens.ShopFinal` (the binder) + `ShopFinal.StandIn` (a code-built copy of §3 for specs before the template exists); spec `Tests.Shop.ShopFinal.spec` | `build/screen/` |
| Shop build: device layouts | **shop-layout** | `ShopFinal.ShopLayout` (PC / console / ultrawide / tablet / phone, the touch row, scroll, soft ends); spec `Tests.Shop.ShopLayout.spec` | `build/layout/` |
| Shop build: ink effects | **shop-ink** | `ShopFinal.ShopInk` (I1–I14, corner-splat switch, E5 grey flick, E6 gems fly, I5 / I6 bursts); spec `Tests.Shop.ShopInk.spec` | `build/ink/` |
| Shop build: store systems | **shop-systems** | `ReplicatedStorage.Shared.Config.ShopCatalog` (new); StoreService (+ `StoreService.Store`) pack purchases + grants; the profile **Gems** field (DataService / ProfileSchema / Migrations, agreed with the Missions lead); ProfileAdapter `LobbyData.Gems`; RequestSchemas (only if a new field is needed in RequestStorePurchase); specs `Tests.Shop.ShopCatalog.spec`, `Tests.Shop.StorePacks.spec` | `build/systems/` |
| Shop build: ShopController | **shop-controller** | `Client.Controllers.ShopController` (+ child `ShopView`, pure); the HudPolished "+" edit (→ Shop at the packs); the Showroom edit (Inspect returns to the Shop); spec `Tests.Shop.ShopController.spec` | `build/controller/` |

Each session writes `reference/shop/build/<folder>/CHANGES.md` (what, where, bytes + checksum of every pushed script, specs
run, what is owed) and keeps **exact local copies** of every script it pushes in `<folder>/code/`. Don't write memory; the
lead does.

## 2. Studio-sharing rules (read all of them)

The WIP Studio (`studio_id` from `list_roblox_studios`: "WIP (placeId: 116196356143708)") is shared with three other builds
right now: **FinalWeapons** (lead "Detailed Inventory plan with weapons" + sessions "FinalWeapons: …"; contract
`reference/final_weapons/build/CONTRACT.md`), the **Inventory** build (lead "Inventory detailed plan with animations") and
**Missions** (lead "Missions page design plan"). Read `~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/wip-place-codebase.md` once.

1. **No HTTP into Studio (new today).** Studio 0.746 (updated 2026-11-04) refuses `HttpService` calls to localhost from
   `execute_luau` ("domain 127.0.0.1:… is not in the Assistant HTTP allowlist"). The skills' serve.py / GetAsync / loadstring
   pipelines don't work until the user changes that. Instead:
   - **New script you own:** `multi_edit` with `className` and a first edit `old_string: ""` = the whole source. Then verify
     with `execute_luau` computing `#src` and the checksum `h = (h * 31 + byte) % 2^32` against your local file
     (`python3 ~/.claude/skills/roblox-ui-go-live/scripts/checksum.py <file>`).
   - **Replacing a script you own:** `execute_luau` with the source inline as a long-bracket string (`[=[ ... ]=]`, pick a
     level the source doesn't contain) and `ScriptEditorService:UpdateSourceAsync(script, function() return src end)` after
     checking the old checksum; or `multi_edit` exact strings for small changes. Big sources: split into chunks appended to a
     non-Archivable StringValue in ServerStorage, then one call joins and applies them.
   - **A shared script (anything in §1 you don't own, e.g. LobbyController, HudPolished, Showroom, StoreService):** only
     `multi_edit` exact-string edits, after checking the script's current checksum against your copy. Never a whole-file push.
     Mirror every edit in your local copy and re-check the checksum.
   - **Reading:** exact local mirrors of 32 live scripts (checksums verified 2026-11-04) are in `build/lead/pull/` (list +
     sums in `build/lead/studio_sums_2026-11-04.txt`). Re-check a script's checksum in Studio before editing it; read only what
     you lack with `script_read`.
2. **Locks** (mkdir = take; write an `owner` file: session, what, until when; `rm -r` = release):
   - Figma TEMP pages: `reference/admin_dashboard/build/.figma_lock` (shared by all builds). Delete only your own TEMP page,
     **by its id**, never by name.
   - Pushes into shared scripts: `reference/shop/build/.push_lock` (ours).
   - Playtests and the full suite: `reference/admin_dashboard/build/.playtest_lock`, **lead only**. Sessions never start or
     stop a playtest and never run the full suite.
3. **Specs:** filtered runs only, in Edit mode, through FreshRequire:
   `local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); return F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "Shop/ShopInk" })`.
   Long runs: `task.spawn` and write the summary + failures to an attribute on `ServerStorage.DevTools`, read it in the next call.
   Spec files live in the existing folder `ServerStorage.Tests.Shop` as `<Name>.spec` (multi_edit can create there; create
   under a plain name and rename to `X.spec` if a dotted name is refused).
4. **Play mode:** if `get_studio_state` says a playtest is running, it is someone else's: wait (read-only `script_read` and
   `script_grep` still work), never act in it.
5. **Studio must be drawing** for tweens and screen_capture; when it isn't (the Mac locked), previews can't be captured: say so
   and use dumps (AbsolutePosition) instead.
6. **Don't touch** other builds' files (FinalWeapons: `WeaponsScreen`, `WeaponsScreenFinal`, `WeaponsFinalModel`,
   `WeaponsMotion`, `GunPreviewScreen`'s Range frame; the Inventory and Missions screens). Showroom's try-out path belongs to
   FinalWeapons' "wf-range" session; ours only adds the bundle room's leave → back to the Shop (§4.6).
7. Message the lead (by its exact title) after each push, with the module, bytes and checksum. Ask the lead before anything
   outside your row in §1.

## 3. The template `StarterGui.UI.Drafts.WeaponShopScreen_Final` (shop-import builds it; everyone codes against these names)

ScreenGui settings as the live `UI.WeaponShopScreen` (IgnoreGuiInset true, ResetOnSpawn false, ZIndexBehavior Sibling,
`ScreenInsets` DeviceSafeInsets, Enabled false), attributes **`Version = "ShopFinal"`**, `Figma = "Splatoon UI › InkShot ›
FinalShop (1598:738)"`, `DesignWidth = 1920`, `DesignHeight = 1080`. AnchorPoint 0.5, 0.5 on every GuiObject; Scale units.
Positions = PLAN §3 / the preview's `BOARD` (`reference/shop/preview/shop.js` lines 82–119, measured from the `Base Color`
corner). Every animated part has a child **`Pose`** (UIScale, 1). Names are exact (case matters):

```
WeaponShopScreen_Final (ScreenGui)
└ Screen (Frame, full screen, transparent)
  ├ Background (Frame #C05CFF + Pattern ImageLabel: fills the whole screen, also outside the board)
  ├ Board (Frame, the 1920 × 1080 design, centred, aspect-locked 16:9; the importer's --board)
  │ ├ SplatsBehind (Frame): SplatTopLeft, SplatTopRight, SplatBottomRight   (ImageLabels, ImageColor3 #49F365)
  │ ├ Featured (Frame, the card box 81, 97, 871.7 × 814.1)
  │ │ ├ Art (ImageLabel: card art + white border + its shadow, one picture)
  │ │ ├ SplatOnBorder (ImageLabel, green, over Art, under the text)
  │ │ ├ FeaturedTag (Frame: Shape ImageLabel, Label TextLabel "FEATURED")
  │ │ ├ Title (TextLabel "CHRONOS"), Subtitle (TextLabel), RarityTag (Frame: Shape, Label "LEGENDARY"), Includes (TextLabel)
  │ │ ├ Timer (Frame: Pill ImageLabel, Clock ImageLabel, Label TextLabel "ENDS IN 2D 14H")
  │ │ └ Price (Frame)
  │ │   ├ BuyBtn   (ImageButton, transparent hit area = the flat button's box)          ← the card/price button pattern below
  │ │   ├ OldPrice (Frame, Rotation −8: Label TextLabel "3,600" Montserrat Black #8A8A8A, Strike Frame #8A8A8A AnchorPoint 0, 0.5)
  │ │   └ Discount (Frame: Shape ImageLabel (pink sticker, art already turned), Label TextLabel "-30%")
  │ ├ DailyDeals (Frame): Header (Frame: Shape, Label "DAILY DEALS"), Refresh (TextLabel "REFRESH IN 5H 12M"), Card1, Card2, Card3
  │ ├ CurrencyPacks (Frame): Header (Frame: Shape, Label "CURRENCY PACKS"), Card1, Card2, Card3
  │ ├ Left (Frame): BackBtn (ImageButton: Face ImageLabel, Label TextLabel "BACK", Pose)
  │ ├ Right (Frame): Coins, Gems (each Frame: Icon ImageLabel, Holder ImageLabel, Count TextLabel, PlusBtn ImageButton, Gain TextLabel "+500" hidden)
  │ ├ Toast (TextLabel, hidden; Notice() text)
  │ ├ FlyLayer (Frame, the whole board, transparent, top ZIndex; gems in flight + ink droplets)
  │ └ FocusRing (Frame + UIStroke white 4 px + a green glow; hidden; gamepad only)
  └ Templates (Frame, Visible false): Gem (ImageLabel, the gem icon for E6), anything else a binder clones
```

**A card** (`DailyDeals.CardN`, `CurrencyPacks.CardN`, N = 1..3 left to right; the plate box is the card's box):
`CardN` (Frame) → `Plate` (ImageLabel, the darker clipped plate), `Face` (Frame at +3.8, +4.1: `Art` ImageLabel = the coloured
face with its 2 px shadow, `Shade` ImageLabel = the #151515 fade, `Item` ImageLabel = the item art + `Pose`), `Tag` (Frame:
Shape, Label; hidden on cards without one), `Name` (TextLabel), `Sub` (TextLabel), `BuyBtn` (price button), `Pose`.

**A price button** (`BuyBtn`, also the Featured's): ImageButton (transparent, the flat box) with children `Face` (ImageLabel,
the flat yellow panel with its baked shadow), `SelectedFace` (ImageLabel, the same panel with the bold halftone baked in,
ImageTransparency 1 at rest), `OwnedFace` (ImageLabel, the dark #1B1B1B panel, hidden; also SOON's look), `Splat`
(ImageLabel, the user's yellow #FFC25A price splat at its Figma spot / size / turn, ImageTransparency 1 at rest, **under
Label**), `Label` (TextLabel "R$ 2,500", FredokaOne), `Pose` (UIScale). The selected look = the BuyBtn's `Rotation` (−2.15 on
cards, −2 on the Featured) + SelectedFace in + Splat stamped; the binder animates it, the template rests flat (D7).

Plus buttons, BackBtn and every BuyBtn are ImageButtons; nothing else is. Text: FredokaOne, TextSize = 1.155 × Figma.

## 4. Modules and APIs

Paths: `C = StarterPlayer.StarterPlayerScripts.Client.Controllers`; `LC = C.LobbyController`.

### 4.1 Dispatcher `LC.Screens.WeaponShopScreen` (lead)
`new(gui, ctx, actions)`: `gui:GetAttribute("Version") == "ShopFinal"` → `ShopFinal.new(gui, ctx, actions)`, else
`WeaponShopScreenV1.new(...)` (the Group 364 binder, renamed, source unchanged). Re-exports V1's types and fields
(`SoonChests`, `Design`, …) so LobbyController compiles unchanged.

### 4.2 Binder `LC.Screens.ShopFinal` (shop-screen)
`ShopFinal.new(gui: ScreenGui, ctx, actions) -> Binder`. The returned object implements **the whole V1 API** that LobbyController
calls (`Gui`, `Preview = nil`, `Open(view)`, `Refresh(view)`, `SelectTab`, `CycleTab`, `CycleSkin -> false`, `Select`,
`GetSelection -> nil`, `Step(dt)`, `Notice(text, kind)` = the Toast, `SetInkColor` no-op, `GetDefault()` = the Featured
BuyBtn (D14), `Inspect()`, `Destroy()`) plus:
- `PlayIntro()` — M1, called at the open wipe's reveal (the lead wires it into LobbyController's `showScreen` OnReveal).
- `PlayClose(onDone: () -> ())` — M9 (≈ 0.40 s), then `onDone` (the lead wires BACK / B / Backspace through it).
- `HandleBack() -> boolean` — (added 21:58, pushed in LobbyController) Esc / B / Backspace and the BACK button: close the
  Studio test prompt if open, else `PlayClose(actions.Back)`; true = handled (a second Back while closing does nothing).
- `SetShop(shop: ShopView)` — the data (§5.2); diff-aware (a changed deal day → M7 flip, a changed timer text → M6 roll).
- `SetCounters(coins: number, gems: number)` — E7 count-up + bump + "+N".
- `Purchase(key: string, phase: "Prompt" | "Cancelled" | "Granted" | "Failed" | "Soon", info: { [string]: any }?)` —
  M3 selected look → M4 (dim label while the prompt is open) → Granted (✓ OWNED for items, gems fly E6 for packs) / cancel.
- `PointAtPacks()` — M8.
- `SetDevice(device: "MouseKeyboard" | "Touch" | "Gamepad")`, `Refit()` — forwards to ShopLayout.
- `Inspect()` returns `{ Design = "Final", Shown, Phase, Selected, Prices = { [key] = state }, Layout = ShopLayout:Inspect(), Ink = ShopInk:Inspect(), … }`.
- Actions the binder calls (given by ShopController via `ShopController:Bind(binder)`, else no-ops): `OnBuy(key)`,
  `OnInspect(key)`, `OnPlus("Coins" | "Gems")`, `OnBack()`. The binder never fires remotes.
- Drives everything from `Step(dt)` with ShopMotion's specs (`TweenService:GetValue` easing), so specs can step a clock.

### 4.3 `LC.Screens.ShopFinal.ShopMotion` (lead, pushed first)
PLAN §5 as data, shaped like `SettingsMotion`: `ShopMotion.T.<Moment>.<Part> = { Time, Style, Dir, Delay?, Stagger?, From?, To?, Peak? }`
with moments `Open`, `Hover`, `Press`, `Select`, `Buy`, `Soon`, `Timer`, `Refresh`, `Point`, `Close`, `Scroll`, `Focus`;
helpers `info`, `tween`, `ease`, `at`, `bump`; colours `ShopMotion.C`; switches (gui attributes override these defaults):
`InkFx = true`, `InkSize = 0.6`, `InkTimeScale = 4`, `Textures = true`, `CornerSplats = true`, `ClickSplatSide = "Left"`,
`SelectSplat = true`, `RestSelected = false`, `SelectOn = "Click"`, `OldPriceTilt = 8`, `TagTexture = false`.

### 4.4 `LC.Screens.ShopFinal.ShopLayout` (shop-layout)
`ShopLayout.new(screen: Frame, opts) -> Layout` with `:Apply(mode?)`, `:Mode() -> "Board" | "Console" | "Wide" | "Tablet" | "Phone"`,
`:Rest(part) -> (UDim2, UDim2)` (the part's rest Position / Size in the current mode), `:ScrollTo(target, time?)` (M11, M8's
touch scroll), `:Step(dt)`, `:Inspect()`, `:Destroy()`. `ShopLayout.modeFor(viewport: Vector2, device, insets?) -> mode`
(pure). Board modes = the frame as designed (console ×0.92 TV-safe, B glyph on BACK; wide = BACK pinned left, coins / gems
pinned right, D13); touch modes = the preview's `touchGeom` (one sideways row: Featured, DAILY DEALS, CURRENCY PACKS; phone
< 500 pt tall at 1097 × 507 design px; tablet ×1.3), a ScrollingFrame with soft ends (E8) and a thin bar. The binder animates
offsets / UIScales **relative to `Rest`**; it never stores rest positions across an `Apply`.

### 4.5 `LC.Screens.ShopFinal.ShopInk` (shop-ink)
Built on `Client.UI.InkSplat` the way `UIController.Menus.Model.SettingsInk` is (read it first): `ShopInk.new(screen, motion) -> Ink`
with `:Open()` (I1, I12 when RestSelected), `:Press(button, color?)` (I3, from the left end), `:Stamp(buyBtn)` / `:Dry(buyBtn)`
(I14 on the price's own `Splat`), `:Grant(button)` (I5), `:Gems(fromGui, toGui, count, onEach)` (E6 + I6), `:Dot(gui, color)`
(I8), `:Sticker(discount)` (I9), `:Point(header)` (I10), `:Deny(button)` (E5 grey flick), `:Close()` (I11), `:Step(dt)`,
`:Inspect()`, `:Destroy()`. Colours from `ShopMotion.C`; droplets 10 / 6 / 0 by graphics quality; switch `InkFx`.

### 4.6 `C.ShopController` (shop-controller)
The client glue, like `C.InventoryController` (its header is the pattern; Init / Start, nothing yields in require). Public:
`:Bind(binder)` (called by ShopFinal.new), `:Open(options?)` (`LobbyController:OpenScreen("Shop")`), `:OpenAtPacks()` (open, then
`binder:PointAtPacks()`), `:Buy(key)`, `:InspectItem(key)`, `:GetBadge() -> number`, `.BadgeChanged: Signal`, `:GetState()`,
`:Inspect()`, `:Step(dt)`. It builds the `ShopView` (§5.2) from `ShopCatalog`, `BundleCatalog`, the server's StoreCatalog
Notify (prices, owned) and the profile (`LobbyController:GetData()`: coins, gems, owned skins), sends
`RequestStorePurchase` (spacing ≥ the lobby's STORE_SPACING), turns StoreResult / `MarketplaceService.PromptProductPurchaseFinished`
into `binder:Purchase(...)`, ticks the timers (the short formatter "5H 12M" / "2D 14H"), flips the deals at 00:00 UTC, keeps the
D18 badge (deals new since the last visit), and routes Inspect (D8) through `Showroom.tryOutBundle` with a return to the Shop.
DevBridge (Studio, BindableFunction `ShopController.DevBridge`): `State`, `Open`, `OpenAtPacks`, `Press {Path}`, `Buy {Key}`,
`FakeResult {Key, Ok, Reason?}`, `FakeDay {Offset}`, `Device {Name}`.

### 4.7 Server + shared (shop-systems)
- `ReplicatedStorage.Shared.Config.ShopCatalog` (pure, frozen): `Featured` (bundle id + the new fields: `OldPriceText`,
  `DiscountText`, `Tags`, `IncludesText`, `Art?`), `DealPool` (the 50 skins + bundles that can be deals, each with display
  name, sub line, rarity tag, item picture, product id, `ListPrice`), `Packs` (3: `Gems500`, `Gems1200`, `Gems3000`: gems,
  bonus line, tag, product id, `ListPrice`), `ShopCatalog.dealsFor(dayIndex) -> { DealId x3 }` (UTC seed, same for everyone,
  no repeats in a day), `ShopCatalog.dayIndex(unix)`, `ShopCatalog.secondsToReset(unix)`, `ShopCatalog.shortTime(seconds)`
  ("5H 12M" / "2D 14H" / "12M"), and the Studio-only test switch `StudioTestPurchases` (§6).
- StoreService: packs bought through `RequestStorePurchase { Kind = "Pack", PackId }` (no new remote; RequestSchemas updated
  for the new kind) and daily deals through `{ Kind = "Deal", DealId }`; the ONE ProcessReceipt grants them idempotently
  (receipt saved before the grant, a replay grants nothing); StoreResult carries `{ Ok, Reason?, Kind, BundleId? | PackId? | DealId?, Gems? }`.
- Gems: one shared profile field, agreed with the Missions lead (shop-systems talks to them first). Client: `LobbyData.Gems`.

## 5. Data shapes

### 5.1 Keys
A price is addressed by a key: `"Featured"`, `"Deal1"`..`"Deal3"`, `"Pack1"`..`"Pack3"` (left to right on the board).

### 5.2 `ShopView` (ShopController → binder:SetShop)
```lua
{ Day = number,                                   -- ShopCatalog.dayIndex(now)
  Featured = { Key = "Featured", Title, Subtitle, Rarity, Includes, EndsText, OldPrice, Discount, Price = PriceView, Art? },
  Deals = { DealView, DealView, DealView },       -- { Key, Id, Name, Sub, Tag = "EPIC" | "NEW" | "POPULAR" | "BEST VALUE" | nil, Item = image, Price = PriceView }
  Packs = { PackView, PackView, PackView },       -- { Key, Id, Name = "500 Gems", Sub, Tag, Item, Gems = 500, Price = PriceView }
  RefreshText = "REFRESH IN 5H 12M", Coins = number, Gems = number, Badge = number }
PriceView = { Text = "R$ 799", State = "Buy" | "Owned" | "Soon" | "Wait" }
```

## 6. Decisions as built (PLAN §8) and the stand-ins

- D1 the SHOP tab opens this screen: `soonRoute` stops sending Shop to `PassScreen.Minimal` while the live template is
  `ShopFinal` (lead). Pass stays "soon". Swapping the Group 364 template back restores the soon route by itself.
- D2 Featured = the live bundle (today TEST BUNDLE: Koi AK + Ink Pistol) with the new fields; the Chronos picture stays as the
  art until a render exists (stand-in, noted in CHANGES). D3 3 deals a day from the pool, UTC. D4 Gems. D5 gems buy crates later
  (nothing here). D6 prices = product ids (all **0** today → SOON live) with the plan's ladder as `ListPrice`.
- **Studio test purchases:** while a product id is 0, `ShopCatalog.StudioTestPurchases = true` lets a Studio click run the
  whole flow (selected look → a Studio stand-in for Roblox's prompt → the real receipt handler through StoreService's
  StoreSimulate path → grant → ✓ OWNED / gems fly). Live servers ignore it (`RunService:IsStudio()` on the server). Prices then
  read the `ListPrice` text in Studio.
- D7 prices rest flat, SelectedBuy on click; D8 Inspect (card art / Y) → the showroom; D9 ✓ OWNED; D10 SOON grey + shake; D11
  "+" → CURRENCY PACKS; D12 touch row; D13 edge pins; D14 pad starts on the Featured price; D15 ink Size 0.6, TimeScale 4; D16
  textures (halftone on the selected yellow prices; the FEATURED tag's texture is off, the user removed it); D17 green splats;
  D18 badge = new deals since the last visit; D19 sounds = today's UiFx open / click / back cues (no new sounds yet); D20 no new
  key; D21 board from Base Color; D22 no panel halftone; D23 click splats from the left end; D25 card face lifts on hover;
  D26 face presses on click; D27 yellow splat stamps on click, dries on cancel / bought; D28 the placeholder item art stays
  where no item picture exists; D29 the 3,600 tag turned 8°.

## 7. Hand-offs and timeline

1. lead: pushes `ShopMotion` and the empty `ShopFinal` folder module (stub) first, then messages everyone (≈ 20 min).
2. shop-import → lead + shop-screen + shop-layout + shop-ink when the template is built (with its node count and a Studio
   capture). Until then code against §3 with shop-screen's `StandIn`.
3. shop-systems → shop-controller + lead when ShopCatalog and the store changes are pushed.
4. Everyone → lead when their module's spec passes (`Filter = "Shop/<Name>"`), with bytes + checksums.
5. lead: dispatcher + LobbyController wiring, swap into `UI.WeaponShopScreen` (Group 364 parked as
   `Drafts.WeaponShopScreen_Group364`), specs (`Shop`, `Lobby`, `UIKit`), full suite, live playtest (PC, phone / tablet
   emulation, gamepad), CHANGES.md.

## 8. Studio turn lock (added 23:40 UTC, after Studio stalled on low memory)

The Mac is short of memory (swap ~9 / 10 GB) and Studio stalls under load. Before any spec run or push bigger than a few
KB, take `reference/shop/build/.studio_lock` (mkdir; `owner` file: session + what + until), keep each execute_luau short,
and `rm -r` it as soon as the call returns. If it's held, wait (a background `until` loop on the folder) instead of
retrying Studio.
