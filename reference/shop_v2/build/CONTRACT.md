# Shop v2 build — CONTRACT (2026-11-11)

Every Shop v2 build session reads this first, then `reference/shop_v2/PLAN.md` (the approved plan: every ★ in §8,
D30–D49, is decided; every number in §5 is the number to build) and `reference/shop_v2/source/CODEMAP.md` (the code map:
module:line for everything the Shop touches). If this contract and the plan disagree, this contract wins. Ask the lead
(session title **"Splatoon Page InkShot frame"**) if unsure; never re-ask the user a decided question.

**The user's asks (2026-11-11):** "Build it" (the Shop v2 plan), then "Open up multiple chats/worktrees to speed up the
process".

**What we build:** the reworked Figma **FinalShop** (`6bTQxv11dp3IMSu63qjgwm`, page InkShot `863:146`, group `1598:738`,
a two-screen 1920 × 2160 page) as a new design **"ShopPage"** of the live `StarterGui.UI.WeaponShopScreen`, behind the live
dispatcher. The 11-05 design **"ShopFinal" stays untouched as the rollback** (its binder, children, template and specs
keep their checksums). Rollback = a template swap, never a code revert.

**The user's standing rules (apply everywhere):**
- Button splats sit at the LEFT end of a bar, appear ONLY on a click (never on hover / pad focus), in the button's own
  colour (memory `ui-splat-left-side`). Prices rest flat; SelectedBuy only on click (`SelectOn "Click"`, `RestSelected false`).
- Hide what isn't usable yet (no grey disabled copies): a gift button is hidden until its item can be gifted (D34).
- CardShine on Legendary-colour (orange) cards: the Featured panel + every coin pack (D38, the 11-08 rule).
- Reduce Motion is ignored game-wide (memory `live-reduce-motion`). Nintendo / Splatoon / Rivals art is placeholder.
- Never silently undo the user's earlier picks (memory `owner-picks-in-plans`; PLAN §2 lists the kept 11-04 picks).

---

## 1. Sessions and ownership

| Session (title) | Short | Owns (creates / edits) | Folder |
|---|---|---|---|
| Splatoon Page InkShot frame | **lead** | this contract; the dispatcher `LC.Screens.WeaponShopScreen`; `C.ShopController` + `ShopController.ShopView` (the PageView, every client flow); every **LobbyController** and **HudPolished** edit; swap / rollback; the full suite; every playtest; CHANGES.md; PLAN status; memory | `build/lead/` |
| Shop v2 build: import + page template | **shop2-import** | the Figma import `StarterGui.UI.Drafts.ShopScreen_PageImport` and the runtime template `StarterGui.UI.Drafts.WeaponShopScreen_Page` (§3); every uploaded picture; **then** `LC.Screens.ShopPage.ShopLayout` (§4.4) + spec `Tests.Shop.ShopPageLayout.spec` | `build/import/` |
| Shop v2 build: page binder + motion | **shop2-page** | `LC.Screens.ShopPage` (the v3 binder) and its children `ShopMotion`, `ShopInk`, `StandIn` (§4.2, 4.3, 4.5); spec `Tests.Shop.ShopPage.spec` (+ `ShopPageInk.spec` if you split it) | `build/page/` |
| Shop v2 build: store systems | **shop2-server** | `ReplicatedStorage.Shared.Config.ShopCatalog`; StoreService (+ `Store`, `StoreConfig`, `GiftInbox`); `RequestSchemas`; Remotes / Types.Net entries for `RequestGiftCheck`; PolicyService; specs `Tests.Shop.ShopCatalog.spec`, `Tests.Shop.StorePacks.spec`, new `Tests.Shop.ShopGems.spec`, `Tests.Shop.ShopGifts.spec`, and the count / template edits in `UIKit.Contracts.spec` and QA `RemoteFuzz.spec` | `build/server/` |

`LC.Screens.ShopPage` already exists: the lead cloned `ShopFinal` (+ ShopMotion, ShopInk, ShopLayout, StandIn) byte for byte
at 2026-11-11 ~22:20 UTC as everyone's starting point (110,434 / 1291303652; children = the ShopFinal sums in
`build/mirror/SUMS.txt`). **Never edit anything under `LC.Screens.ShopFinal`, the `WeaponShopScreenV1` binder, the live
`UI.WeaponShopScreen` template or `Tests.Shop.ShopFinal.spec` / `ShopLayout.spec` / `ShopInk.spec`** (the rollback).

Each session writes `build/<folder>/CHANGES.md` (what, where, bytes + checksum of every pushed script, specs run, what is
owed) and keeps **exact local copies** of every script it pushes in `build/<folder>/code/` (sources it pulled in
`build/<folder>/pull/`). Don't write memory; the lead does.

**Mirrors:** `build/mirror/` holds exact copies of the Shop modules, checksums in `SUMS.txt`, all equal to Studio at
22:15 UTC. Shared files that moved since 11-05 (RequestSchemas, Remotes, ProfileSchema, LobbyController, HudPolished,
RemoteFuzz.spec, StorePacks.spec, TypesNet) must be pulled fresh by whoever edits them (`script_read`, strip the
`N→` prefixes, verify the checksum).

## 2. Studio-sharing rules (read all of them)

Studio: `list_roblox_studios` → "WIP (placeId: 116196356143708)". Load the tools with one ToolSearch:
`select:mcp__Roblox_Studio__list_roblox_studios,mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__script_search,mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__search_game_tree,mcp__Roblox_Studio__screen_capture,mcp__Roblox_Studio__get_console_output`.
Read `~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/wip-place-codebase.md` once.

1. **No HTTP into Studio** (checked 22:16 UTC: "127.0.0.1:8960 is not in the Assistant HTTP allowlist"). So:
   - **New script you own:** `multi_edit` with `className` and a first edit `old_string: ""` = the whole source; verify with
     `execute_luau` (`#src` + `h = (h * 31 + byte) % 2^32`) against your local file
     (`python3 ~/.claude/skills/roblox-ui-go-live/scripts/checksum.py <file>`).
   - **Replacing a script you own:** `execute_luau` with the source inline as a long-bracket string (`[=[ ... ]=]`, a level the
     source doesn't contain) and `ScriptEditorService:UpdateSourceAsync(script, function() return src end)` after checking the
     old checksum; or `multi_edit` exact strings for small changes. Big sources (> ~40 KB): append chunks to a non-Archivable
     StringValue in ServerStorage, then one call joins, checks the checksum and applies. Dotted names (`X.spec`): edit from
     execute_luau (single-match `string.find(src, old, 1, true)` replace), not multi_edit.
   - **A shared script you don't own:** only `multi_edit` exact-string edits, after checking its current checksum against your
     copy; mirror the edit locally and re-check. Never a whole-file push. Tell the owner (by message) what you changed.
2. **Locks** (mkdir = take; write an `owner` file: session, what, until when; `rm -r` = release; wait with a background
   `until` loop, never by retrying Studio):
   - `reference/shop_v2/build/.studio_lock` — ours: take it for every spec run and every push bigger than a few KB; keep each
     execute_luau short; release right after.
   - `reference/admin_dashboard/build/.figma_lock` — Figma TEMP pages (all builds). Delete only your own TEMP page, by id.
   - `reference/admin_dashboard/build/.playtest_lock` — place-wide playtests and the full suite: **lead only**. Sessions never
     start or stop a playtest and never run the full suite.
3. **Specs:** filtered runs only, Edit mode, through FreshRequire, inside `task.spawn` writing the summary + failures to an
   attribute on `ServerStorage.DevTools` (read it in the next call; the Studio log `~/Library/Logs/Roblox/*Studio*_last.log`
   also gets `TESTS PASSED/FAILED … [filter: X]`):
   `local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "Shop/ShopPage" })`.
   Spec files live in `ServerStorage.Tests.Shop` as `<Name>.spec` (create under a plain name with multi_edit, rename in
   execute_luau). Baseline first: run your filter before your first push so later failures are clearly yours.
4. **Play mode:** if `get_studio_state` says a playtest is running it is someone else's: wait (read-only `script_read` /
   `script_grep` still work), never act in it.
5. **Studio must be drawing** for tweens and `screen_capture` (Mac unlocked, window not minimized). If it isn't, say so and use
   dumps (AbsolutePosition / Inspect) instead. Edit-mode preview: a non-Archivable Folder under StarterGui holding a clone, a
   fixed clock stepped by hand, deleted afterwards (`roblox-ui-go-live` §8).
6. **Peers in the same place:** three other sessions are planning (no Studio builds announced): "Weapon inspection
   animations plan", "Updatelist frame UI plan", "FinalInventory frame design plan". If you see a playtest or edits that
   aren't ours, tell the lead.
7. **Memory is short** (8 GB Mac, swap ~7 / 8 GB at launch): no headless Chrome renders, keep execute_luau output small,
   close anything you open.
8. Message the lead (exact title "Splatoon Page InkShot frame") after each push: module, bytes, checksum, spec result.
   Anything outside your row in §1: ask the lead first.

## 3. The template `StarterGui.UI.Drafts.WeaponShopScreen_Page` (shop2-import builds it; everyone codes against these names)

ScreenGui settings as the live `UI.WeaponShopScreen` (IgnoreGuiInset true, ResetOnSpawn false, ZIndexBehavior Sibling,
`ScreenInsets` DeviceSafeInsets, Enabled false). Attributes: **`Version = "ShopPage"`**, `Figma = "Splatoon UI › InkShot ›
FinalShop (1598:738)"`, `DesignWidth = 1920`, `DesignHeight = 1080`, `PageHeight = 2160`. AnchorPoint 0.5, 0.5 on every
GuiObject; Scale units. Text FredokaOne, TextSize = 1.155 × Figma (the old price: Montserrat Black). Every animated part
has a child **`Pose`** (UIScale 1). Names are exact (case matters). Figma coordinates are measured from `Base Color`'s
corner (the board, 1920 × 2160).

```
WeaponShopScreen_Page (ScreenGui)
└ Screen (Frame, full screen, transparent)
  ├ Background (Frame #C05CFF + Pattern ImageLabel: fills the whole screen; FIXED, never scrolls — D32; the top 1080 of the frame's background)
  ├ Board (Frame: the 1920 × 1080 window, centred, UIAspectRatioConstraint 16:9 — the importer's --board)
  │ ├ Page (ScrollingFrame: fills Board, ScrollingDirection Y, BackgroundTransparency 1, ScrollBarThickness 0 (we draw
  │ │   ScrollBar), ClipsDescendants true, CanvasSize fromScale(1, 2); ShopLayout re-sets CanvasSize in Offset on Apply)
  │ │ └ Content (Frame: the 1920 × 2160 canvas, Size fromScale(1, 1) of the canvas; children in Scale of Content)
  │ │   ├ SplatsBehind (Frame, all of Content): Splat1 … Splat6 (ImageLabels; 1–3 on the first screen, 4–6 on the second)
  │ │   ├ Featured (Frame, the card's Figma box)
  │ │   │ ├ Base (ImageLabel: white border + dark base + shadow)
  │ │   │ ├ Panel (ImageLabel: the diagonal Legendary panel with its textures — CardShine attaches here)
  │ │   │ ├ SplatOnBorder (ImageLabel)
  │ │   │ ├ KoiAK, KoiPistol (ImageLabels, the two skin renders, each with Pose)
  │ │   │ ├ FeaturedTag (Frame: Shape, Label "FEATURED", Pose)
  │ │   │ ├ Title (TextLabel "KOI"), Subtitle (TextLabel "SKIN BUNDLE")
  │ │   │ ├ RarityTag (Frame: Shape, Label "LEGENDARY", Pose)
  │ │   │ ├ Includes (TextLabel), Timer (Frame: Pill, Clock, Label "ENDS IN 2D 14H")
  │ │   │ ├ Price (Frame): BuyBtn (price button, below), OldPrice (Frame Rotation −8: Label "1,149", Strike), Discount (Frame: Shape, Label "-30%", Pose)
  │ │   │ ├ GiftBtn (gift button, below)
  │ │   │ └ Pose
  │ │   ├ DailyDeals   (Frame, section box): Header (Frame: Shape, Label "DAILY DEALS", Pose), Refresh (TextLabel "REFRESH IN 5H 12M"), Cards (Frame: Slot1 … Slot3)
  │ │   ├ CratesBoosts (Frame): Header ("CRATES & BOOSTS"), Cards (Slot1 … Slot3)
  │ │   ├ GemPacks     (Frame): Header ("GEM PACKS"),  Cards (Slot1 … Slot5; Slot5 has attribute Wide = true)
  │ │   └ CoinPacks    (Frame): Header ("COIN PACKS"), Cards (Slot1 … Slot5; Slot5 Wide = true)
  │ ├ Left  (Frame; pinned left on wide screens): BackBtn (ImageButton: Face, Label "BACK", Pose)
  │ ├ Right (Frame; pinned right): Coins, Gems (each Frame: Icon, Holder, Count TextLabel, PlusBtn ImageButton, Gain TextLabel hidden)
  │ ├ ScrollBar (Frame; pinned right; Figma 2037:163, x 1893, y 112, 10 × 938): Track (Frame #140828 18 %), Thumb (Frame white 55 %)
  │ ├ FlyLayer (Frame: all of Board, transparent, top ZIndex; gems / coins in flight, ink droplets)
  │ ├ Pop (Frame: all of Board, Visible false)
  │ │ ├ Dim (Frame, black, transparent at rest)
  │ │ ├ GemConfirm (Frame; Figma 2037:83): Panel, Title "BUY WITH GEMS", Tile (Frame: Plate, Face, Item), Name, Price (Frame: GemIcon, Label "600"),
  │ │ │   Odds (Frame: Title "ODDS", List Frame — rows cloned from Templates.OddsRow), CancelBtn (ImageButton: Face, Label), BuyBtn (ImageButton: Face, GemIcon, Label "BUY 600"), Pose
  │ │ ├ GiftPicker (Frame; Figma 2037:135): Panel, Title "SEND A GIFT", Search (Frame: Box TextBox "Search any username", Icon), List (ScrollingFrame — rows
  │ │ │   cloned from Templates.PlayerRow), Status (TextLabel, hidden), CancelBtn, Pose
  │ │ ├ Toast (Frame; Figma 2037:143 / 2037:156): Panel, Icon, Line1, Line2, ActionBtn (ImageButton: Face, Label "OPEN"), Pose
  │ │ └ Bubble (Frame; Figma 2037:159): Shape, Label "Need 300 more gems", Pose
  │ └ FocusRing (Frame + UIStroke white 4 px + glow; hidden; gamepad only; A / X / Y glyph labels as children)
  └ Templates (Frame, Visible false)
    ├ Card     (Frame 258.4 × 345.1: Plate ImageLabel; Face Frame at +3.8, +4.1 [Art ImageLabel, Item ImageLabel + Pose, Pose]; Tag (Frame: Shape, Label);
    │           Name, Sub (TextLabels); BuyBtn; GiftBtn; CountSplat (Frame: Shape, Label "x5", Pose); Pose)
    ├ CardWide (Frame 552.4 × 345.1: the same children at the wide card's spots)
    ├ Rarities (Frame): Common, Uncommon, Rare, Epic, Legendary — each a Frame holding ImageLabels Plate, Face, PlateWide, FaceWide
    │           (the uploaded pictures; the binder copies Image) and attributes Main, Back (Color3, WeaponsFinalModel.Colors)
    ├ Tags (Frame): EPIC, LEGENDARY, NEW, POPULAR, BEST VALUE (each Frame: Shape, Label)
    ├ Piles (Frame): Gem1 … Gem5, Coin1 … Coin5 (ImageLabels, the frame's piles)
    ├ Items (Frame): NeonArcade, CosmicVault, QuestReroll (ImageLabels, the frame's pictures)
    ├ Gem, Coin (ImageLabels: flight icons)
    ├ OddsRow (Frame: Dot, Rarity, Percent, Bar (Frame) > Fill (Frame))
    └ PlayerRow (ImageButton: Headshot ImageLabel, Name TextLabel, Handle TextLabel "@name", Owned TextLabel "OWNED" hidden, Pose)
```

**A price button** (`BuyBtn`, the Featured's and every card's), as built 11-05: ImageButton (transparent hit area = the flat
box) with `Face` (the flat yellow panel + baked shadow), `SelectedFace` (the same + bold halftone, ImageTransparency 1 at
rest), `OwnedFace` (dark #1B1B1B, hidden; also SOON's look), `Splat` (the yellow #FFC25A price splat, transparent at rest,
under Label), **`GemIcon`** (ImageLabel, hidden unless the price is in gems; the label then sits right of it), `Label`
(TextLabel "R$ 349" / "300"), `Pose`. Selected look = the BuyBtn's Rotation −2.15 (Featured −2) + SelectedFace in + Splat
stamped; the template rests flat.

**A gift button** (`GiftBtn`): ImageButton (transparent hit area, ≥ 44 pt on touch) with `Face` (the purple #BC01F5 rough
square), `Icon` (the white gift), `Pose`. Visible false in the template (the binder shows it per the view's `Gift.State`).

## 4. Modules and APIs

Paths: `C = StarterPlayer.StarterPlayerScripts.Client.Controllers`; `LC = C.LobbyController`.

### 4.1 Dispatcher `LC.Screens.WeaponShopScreen` (lead)
`designOf(gui)`: Version **"ShopPage"** → `ShopPage.new` (pcall; a failure sets `BindError` and returns the inert binder,
exactly like ShopFinal's branch); "ShopFinal" → `ShopFinal.new` (unchanged); else V1. LobbyController's `shopFinal()`
accepts both versions (lead).

### 4.2 Binder `LC.Screens.ShopPage` (shop2-page)
`ShopPage.new(screenGui, ctx, actions) -> Binder` with **the whole ShopFinal API** (`Gui`, `Preview = nil`, `Open(view)`,
`Refresh(view)`, `SelectTab`, `CycleTab(dir)`, `CycleSkin -> false`, `Select`, `GetSelection -> nil`, `Step(dt)`,
`Notice(text, kind)`, `SetInkColor` no-op, `GetDefault()` = the Featured BuyBtn, `PlayIntro()`, `PlayClose(onDone)`,
`HandleBack() -> boolean`, `SetShop(view)`, `SetCounters(coins, gems)`, `Purchase(key, phase, info?)`, `PointAtPacks()`,
`SetDevice(device)`, `Refit()`, `Inspect()`, `Destroy()`, `SetActions(actions)`), field **`Design = "Page"`**, plus:

| Method | Does |
|---|---|
| `SetShop(view: PageView)` | §5.2. Builds / updates every section from data: clones `Templates.Card` / `CardWide` into the section's slots **from the left** (fewer cards than slots = no gaps, the rest hidden), colours by `Rarity` (Templates.Rarities), tag, count splat, item, price (Robux or gems), gift button (`Gift.State == "Ready"` → shown), shine (`Shine`). Diff-aware: a changed deal day → M7 flip; a changed timer → M6 roll; a card's price state → its look. |
| `Purchase(key, phase, info?)` | phases as ShopFinal (`"Prompt" | "Cancelled" | "Granted" | "Failed" | "Soon"`). `Granted` info: `{ Gems = +3000 }` gem pack → E6 gems fly to the counter; `{ Coins = +12000 }` coin pack → E15 coins fly; `{ Gems = -600, Balance = n }` gem offer → M16 (counter counts down 0.4 s with "−600", 5 gems fly counter → item, item pops + I17, price flat); skin / bundle → ✓ OWNED. |
| `ConfirmGems(key, info: ConfirmView)` | M16's confirm (Pop.GemConfirm): `{ Name, Image, Rarity, Price = 600, Balance = 900, Odds = { { Rarity = "Common", Percent = 45 }, … }? }` (Odds only for crates). BUY → `actions.OnConfirm(key, true)`, CANCEL / B / Esc / Dim click → `actions.OnConfirm(key, false)`. `HandleBack` closes it first. |
| `NotEnough(key, need: number)` | M17: squash + shake ±7 px 0.25 s + grey flick (I18) + Bubble "Need N more gems" (1.4 s), then `PointAt("GemPacks")`. |
| `PointAt(section: "Deals" | "Offers" | "GemPacks" | "CoinPacks")` | M8: the page scrolls to the section (board 0.52 Cubic Out; touch 0.56), header pops 0.24 + its splat 2.2 s (I10), prices bump 50 ms apart. `PointAtPacks()` = `PointAt("GemPacks")`. |
| `OpenGiftPicker(key, picker: PickerView)` | M15 (Pop.GiftPicker): rows from `picker.Rows`; a row with `Owned = true` reads OWNED, dimmed, not selectable (D41); typing → `actions.OnGiftSearch(key, text)` (debounce 0.4 s, ≥ 3 chars); a row → `actions.OnGiftPick(key, userId)`; CANCEL / B → `actions.OnGiftCancel(key)`. `UpdateGiftPicker(picker)` refreshes rows / Status. `CloseGiftPicker()`. |
| `GiftSent(key, info: { Name: string })` | M15's end: the gift button pops 0.26 + purple burst + yellow dot (I16) + `Toast` "Gift sent to {Name}!" / "if they're offline, it waits in their gift inbox" (E18). |
| `Toast(view: ToastView)` | E17: `{ Icon = image, Line1, Line2, Action = "OPEN" | "USE" | nil, ActionKey = string? }`; in 0.22 Back Out, out after 2.6 s; ActionBtn → `actions.OnToastAction(ActionKey)`. |
| `ScrollTo(target)` | forwards to ShopLayout (section id, `"Top"`, `"End"`, or a GuiObject). |

Actions the binder calls (given by `ShopController:Bind(binder)`; missing ones are no-ops): `OnBuy(key)`, `OnGift(key)`,
`OnInspect(key)`, `OnPlus("Coins" | "Gems")`, `OnBack()`, `OnConfirm(key, ok)`, `OnGiftSearch(key, text)`,
`OnGiftPick(key, userId)`, `OnGiftCancel(key)`, `OnToastAction(actionKey)`. The binder never fires remotes and never
reads profile data; it draws what the view says.

Also the binder's: M14 (★ D33) GEM PACKS / COIN PACKS drop in the first time each scrolls into view (once per open); the
17-card pad graph (D43: ◀ ▶ along a row, ▲ ▼ between rows by column, the wide card catches columns 5–6, ▼ from CRATES &
BOOSTS scrolls to GEM PACKS, RB / LB = `CycleTab(±1)` → next / previous section, A buy, X gift, Y inspect, B back; the
page follows the ring via `ShopLayout:Follow`); PageDown / PageUp jump a section (keyboard); the coin "+" →
`OnPlus("Coins")`, the gem "+" → `OnPlus("Gems")` (the controller decides where they point, D44). `Inspect()` returns
`{ Design = "Page", Shown, Phase, Selected, Sections = { [id] = { Cards = n, Revealed = bool } }, Prices = { [key] = state },
Gifts = { [key] = shown }, Pop = "GemConfirm" | "GiftPicker" | nil, Scroll = { Y, Max, Section }, Layout = …, Ink = … }`.
Drive everything from `Step(dt)` (specs step a clock).

### 4.3 `LC.Screens.ShopPage.ShopMotion` (shop2-page)
ShopFinal's ShopMotion (keep every existing row and number) plus PLAN §5's new rows: `T.PageScroll.Wheel = { Time = 0.18,
Style = "Cubic", Dir = "Out", Step = 180 }` (board px a notch; queued notches add up), `T.PageScroll.Section = { Time = 0.32,
Style = "Cubic", Dir = "Out" }` (pad / RB / PageDown / follow), `T.PageScroll.Point = { Time = 0.52, Style = "Cubic", Dir = "Out" }`
(M8 on boards; touch keeps `T.Scroll` 0.52–0.70), `T.Reveal` (M14), `T.Gift` (M15), `T.GemSpend` (M16: CountDown 0.4,
Fly = { Time = 0.48, Style = "Cubic", Dir = "InOut", Stagger = 0.04, Count = 5, EndScale = 0.6 }, ItemPop 0.26), `T.Deny`
(M17: shake ±7 px 0.25, Bubble pop 0.20 Back Out, hold 1.4), `T.Toast` (in 0.22 Back Out, hold 2.6), `T.Pop` (fade 0.14 +
UIScale 0.9 → 1, 0.22 Back Out; close 0.12 Quad In); colours `C.Gift = #BC01F5`, `C.Deny`, the five rarity pairs; switches
(gui attributes override): `PageScroll = true`, `RevealOnView = true`, `Gifts = true`, `GemConfirm = true`, `CardShine = true`
plus all the 11-05 ones (`InkFx`, `InkSize 0.6`, `InkTimeScale 4`, `Textures`, `CornerSplats`, `ClickSplatSide "Left"`,
`SelectSplat`, `RestSelected false`, `SelectOn "Click"`, `OldPriceTilt 8`, `TagTexture false`). **Push it early** (the
layout reads `T.PageScroll`).

### 4.4 `LC.Screens.ShopPage.ShopLayout` (shop2-import, after the template)
Start from ShopFinal's ShopLayout (already copied into ShopPage). Same API — `new(screen, opts)`, `:Apply(mode?)`, `:Mode()`,
`:Rest(part)`, `:Px()`, `:ScrollTo(target, time?) -> number`, `:Step(dt)`, `:SetDevice(device)`, `:Inspect()`, `:Destroy()`,
`modeFor(viewport, device, insets?)` — plus:
- **Board modes (Board / Wide / Console):** the Page scrolls vertically: CanvasSize = 2 × the board's height in Offset;
  the mouse wheel steps `T.PageScroll.Wheel` (180 board px a notch, 0.18 s, queued notches add up; drive CanvasPosition
  yourself, ScrollingEnabled off on PC so the native wheel doesn't double it); dragging the ScrollBar thumb scrolls 1:1;
  the thumb follows (938 px track, thumb 469); `ScrollTo(section)` works in every mode (board: CanvasPosition Y to the
  section's top minus 56 board px; touch: the row X, as today); `:ScrollBy(boardPx)`; `:Follow(gui, time?)` (scroll just
  enough that gui's row is fully in view, `T.PageScroll.Section`); `:SectionAt() -> id` (the section whose header is
  nearest the top of the view); `:InView(gui, margin?) -> boolean` (for M14). Wide = BACK pinned left; coins, gems and
  the ScrollBar pinned right (D13). Console × 0.92.
- **Touch modes (Phone < 500 pt tall / Tablet × 1.3):** D42: one sideways Row with all five sections in order (Featured,
  DAILY DEALS, CRATES & BOOSTS, GEM PACKS, COIN PACKS), the preview's `touchGeom` sizes (`reference/shop_v2/preview/shopv2.js`):
  phone Featured 392 × 366, cards 225 × 300, the wide card 480 × 300; prices 58 px with a 58 px gift square; soft ends; the
  ScrollBar hidden; the 11-05 CanvasSize-is-relative-to-the-parent fix kept.
- Section ids used everywhere: `"Featured"`, `"Deals"` (DailyDeals), `"Offers"` (CratesBoosts), `"GemPacks"`, `"CoinPacks"`.
- `Inspect()` adds `Scroll = { Y, Max, Section, Queue }`.

### 4.5 `LC.Screens.ShopPage.ShopInk` (shop2-page)
ShopFinal's ShopInk API plus: `:Gift(button)` (I15: purple burst, centred), `:GiftSent(button)` (I16: bigger purple burst +
yellow dot), `:Coins(fromGui, toGui, count, onEach)` (E15 = E6 with Templates.Coin), `:Spend(fromGui, toGui, count, onEach)`
(E16: gems counter → item, shrinking to 60 %), `:Land(item)` (I17: blue dot + 4 droplets), `:Flick(button)` (I18: grey
flick from the left end, 3 droplets). Colours from ShopMotion.C; switch `InkFx`.

### 4.6 `C.ShopController` + `ShopView` (lead)
Detects the bound binder's `Design`: "Page" → builds the **PageView** (`ShopView.buildPage`, §5.2), else the 11-05 view
(rollback unchanged). Flows: Robux buys (as today) for the Featured, deals, gem and coin packs; gem offers (`OnBuy` → enough
gems? `ConfirmGems` : `NotEnough`; `OnConfirm(true)` → `RequestStorePurchase { Kind = "Offer", OfferId }` → StoreResult →
`Purchase(key, "Granted", { Gems = -n, Balance })` + `Toast` with OPEN (crates → the Inventory) / USE (rerolls → the
quests panel)); gifts (`OnGift` → `RequestGiftCheck` → `OpenGiftPicker` with the players in this server + username search
→ `OnGiftPick` → `RequestStorePurchase { Kind = "Gift", RecipientUserId, BundleId | DealId | PackId }` → Roblox's prompt →
StoreResult → `GiftSent`); the D48 NEW rule; D44 `OnPlus("Coins")` → `PointAt("CoinPacks")`, `"Gems"` → `PointAt("GemPacks")`;
the coin counter hold (as the 11-05 gems hold); the D36 PolicyService flag from StoreCatalog (crates left out).

### 4.7 Server + shared (shop2-server)
- **`ShopCatalog`** (pure, frozen; **every 11-05 field and function keeps working unchanged** — the rollback still reads
  `Keys`, `Packs` 1–3, `Featured`, `DealPool`, `dealsFor` …): add
  - `Sections` = `{ { Id = "Deals", Title = "DAILY DEALS" }, { Id = "Offers", Title = "CRATES & BOOSTS" }, { Id = "GemPacks",
    Title = "GEM PACKS" }, { Id = "CoinPacks", Title = "COIN PACKS" } }`.
  - gem packs 4 and 5: `Gems6500` (R$ 899, "+43% Bonus"), `Gems15000` (R$ 1,799, "+65% Bonus", BEST VALUE, `Wide = true`);
    page tags per the frame: Gems3000 POPULAR, Gems15000 BEST VALUE (Gems500 sub "Gem Pack"); rarity colour "Rare".
  - coin packs (D45, Robux): `Coins5000` R$ 99 "Coin Pack", `Coins12000` R$ 219 "+8% Bonus", `Coins30000` R$ 479 "+24% Bonus"
    POPULAR, `Coins65000` R$ 899 "+43% Bonus", `Coins150000` R$ 1,799 "+65% Bonus" BEST VALUE `Wide`; `Currency = "Coins"`;
    rarity colour "Legendary" (they shine, D38); product ids 0.
  - `Offers` (D31 gems; D49 no Street Paint / Koi): `NeonArcade` (crate NeonArcade, ×1, gems = CrateConfig.Value ÷ 10 = 300,
    "Neon Arcade Crate", "Weapon Skin Crate", colour "Uncommon"), `CosmicVault` (600, "Cosmic Vault Crate", colour "Epic",
    POPULAR), `QuestReroll5` (consumable QuestReroll ×5, 250 gems, "Quest Reroll", "Swaps a weekly quest", colour "Rare",
    BEST VALUE, count text "x5"); `Random = true` on the crates.
  - gift ids: `GiftProductId` per pack (0), deal gift products per rarity tier (0), and `ShopCatalog.giftable(kind, id,
    studio) -> boolean` (bundle / deal / pack: its gift product ≠ 0, or Studio with `StudioTestPurchases`; offers: false in
    this build).
  - page copy per the frame (names, subs, tags) — the preview's `D` data in `reference/shop_v2/preview/shopv2.js` lines 34–65.
- **StoreService / Store** (`RequestStorePurchase`, no new purchase remote):
  - `{ Kind = "Offer", OfferId }`: exists → crates refused with `"Restricted"` for policy-restricted players → ONE
    `DataService:Update`: `Gems.check` (refuse `"NotEnough"`, `Need = price − balance`) → cap (Crates / Consumables + n ≤ 999,
    else `"Full"`) → `Gems.add(−price)` → grant; then StoreResult `{ Ok = true, Kind = "Offer", OfferId, Gems = −price,
    Balance, Granted = { Kind = "Crate" | "Consumable", Id, Count } }` / `{ Ok = false, Kind = "Offer", OfferId, Reason, Need? }`.
  - coin packs: `{ Kind = "Pack", PackId = "Coins…" }` → prompt → the ONE ProcessReceipt grants `Currency += n` (cap 1e9)
    in the receipt's update → StoreResult `{ Ok, Kind = "Pack", PackId, Coins = n, CoinBalance }` (gem packs keep `Gems`,
    `Balance`).
  - gifts beyond bundles: `{ Kind = "Gift", RecipientUserId, BundleId | DealId | PackId }` (exactly one); same checks as the
    bundle gift (not yourself, recipient exists, doesn't own a skin, on sale, gift product ≠ 0 or Studio test, < 50 tokens) →
    PendingGift → the gift product's prompt → delivery: in this server at once (+ Notify `GiftReceived { FromName, Kind, Id }`),
    else a GiftInbox entry `{ PurchaseId, Kind = "Bundle" | "Deal" | "Pack", Id, BundleId (bundles, for old readers),
    FromUserId, FromName, At }` claimed on join (old entries without Kind = Bundle). StoreResult `{ Ok, Kind = "Gift",
    BundleId | DealId | PackId, RecipientUserId, RecipientName }`.
  - new c2s remote **`RequestGiftCheck { Kind = "Bundle" | "Deal" | "Pack", Id }`** (validator #18, RemoteFuzz template, rate
    ≈ burst 2, 0.5 / s) → Notify `GiftCheck { Kind, Id, Owned = { [tostring(userId)] = true } }` for the players in this
    server (packs: never owned).
  - **PolicyService (D36):** `GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted` (pcall, 2 retries; a failure =
    restricted, fail closed), cached per player; StoreCatalog Notify gains `Policy = { PaidRandomItemsRestricted = bool }`;
    Studio test override: `ReplicatedStorage` attribute `ShopPolicyTest = "Restricted" | "Open"` (read by the server only in
    Studio).
  - Studio test purchases (`StudioTestPurchases`) cover coin packs, gem packs 4–5 and gift products, through the existing
    stand-in prompt + StoreSimulate path.
  - Validators: `RequestStorePurchase` gains Kind "Offer" (+ OfferId) and Gift with DealId / PackId; `RequestGiftCheck` new;
    UIKit.Contracts 17 → 18; QA RemoteFuzz TEMPLATES for both; `Tests/Damage/NoClientDamage` still passes.

## 5. Data shapes

### 5.1 Keys and sections
A card is addressed by a key: `"Featured"`, `"Deal1"`–`"Deal3"`, `"Offer1"`–`"Offer3"`, `"GemPack1"`–`"GemPack5"`,
`"CoinPack1"`–`"CoinPack5"` (left to right; the 5th pack is the wide one). Sections: `"Deals"`, `"Offers"`, `"GemPacks"`,
`"CoinPacks"` (template frames DailyDeals, CratesBoosts, GemPacks, CoinPacks).

### 5.2 `PageView` (ShopController → `binder:SetShop`)
```lua
{ Version = 2, Day = number, RefreshText = "REFRESH IN 5H 12M", Coins = number, Gems = number, Badge = number,
  Featured = { Key = "Featured", Title, Subtitle, Rarity, Includes, EndsText, OldPrice, Discount, Price = PriceView,
               Gift = GiftView, Art? },
  Sections = { SectionView, … },          -- page order: Deals, Offers, GemPacks, CoinPacks
}
SectionView = { Id = "Deals", Title = "DAILY DEALS", Refresh = "REFRESH IN 5H 12M"?, Cards = { CardView, … } }
CardView = { Key, Kind = "Deal" | "Offer" | "GemPack" | "CoinPack", Id, Name, Sub,
             Tag = "EPIC" | "LEGENDARY" | "NEW" | "POPULAR" | "BEST VALUE" | nil,
             Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary",   -- the card colour (D47)
             Wide = boolean, Shine = boolean, Count = "x5"?, Amount = number?,  -- gems / coins a pack grants
             Item = { Image = "rbxassetid://…" } | { Pile = "Gem3" | "Coin2" … } | { Template = "NeonArcade" }
                  | { WeaponId = "InkSniper", SkinId = "GoldenCarp" },          -- deals: a ViewportFrame (WeaponModels.icon)
             Price = PriceView, Gift = GiftView }
PriceView = { Text = "R$ 349" | "300", State = "Buy" | "Owned" | "Soon" | "Wait", Currency = "Robux" | "Gems" }
GiftView  = { State = "Ready" | "Hidden" }
ConfirmView, PickerView = §4.2; PickerView = { Rows = { { UserId, Name, DisplayName, Headshot, Owned } }, Status = string? }
```
Tags (D48): Epic / Legendary deals wear EPIC / LEGENDARY; other deals wear NEW until you've seen them; offers and packs wear
the frame's tags.

## 6. Decisions as built and scope

- Every ★ D30–D49 is built. D1–D29 (11-04) stay as built 11-05 (D7 click rule, D11 → now D44, D12 → now D42, D13 pins,
  D14 pad starts on the Featured price, D15 ink 0.6 / 4, D17 green splats, D23 left-end splats, D25 / D26 face lift / press,
  D27 yellow splat on click, D29 the old price turned 8°).
- **Product ids are all 0** (yours): live servers show SOON on Robux prices and hide gift buttons; Studio runs every Robux
  flow through the stand-in prompt (`StudioTestPurchases`). Gem offers work everywhere (no product needed).
- **Not in this build** (hidden per your hide-until-usable rule, listed as owed): gift buttons on CRATES & BOOSTS (a gem gift
  needs its own decision: who pays, the recipient's PolicyService, offline delivery).
- Item pictures: the Featured Koi renders and the crates / reroll / piles are the frame's uploaded pictures; deal skins render
  in a ViewportFrame (no skin renders exist).

## 7. Hand-offs and timeline

1. lead (done 22:20): `ShopPage` copy; this contract. Next: ShopView.buildPage + ShopController v2 (against a fake binder),
   dispatcher, LobbyController / HudPolished edits, swap.lua / rollback.lua with a dry run.
2. shop2-import → lead + shop2-page when the template is built (node count + an Edit capture); then ShopLayout v2 → message
   with sums + spec result.
3. shop2-page: push ShopMotion first (→ shop2-import, lead), then the binder against `StandIn` (a code-built copy of §3) until
   the template exists, then against the template.
4. shop2-server → lead + shop2-page when ShopCatalog is pushed (≈ first), then each system as it lands, validators before the
   client code that uses them.
5. lead: swap into `UI.WeaponShopScreen` (ShopFinal's template parked as `Drafts.WeaponShopScreen_Final`), specs (`Shop`,
   `Lobby`, `UIKit`, `QA/RemoteFuzz`, `Damage`), full suite, live playtest (PC, gamepad, touch emulation), CHANGES.md.
