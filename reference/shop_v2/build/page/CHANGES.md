# Shop v2 build — shop2-page (binder + motion + ink + stand-in)

2026-11-11, session **shop2-page** (lead: "Splatoon Page InkShot frame"). The user: "Build it" (the Shop v2 plan), then
"Open up multiple chats/worktrees to speed up the process". Contract: `reference/shop_v2/build/CONTRACT.md` §4.2, §4.3,
§4.5 (this session's rows), §3 (the template), §5.2 (the PageView). Plan: `reference/shop_v2/PLAN.md` §5, §6, §8.

Status: **everything pushed. On 2026-11-12 04:01Z `ShopPage.spec` passed 27 of 27 on a clone of the real template
(shop2-import's `Drafts.WeaponShopScreen_Page`) and Shop/ShopFinal passed 34 of 34. The build was paused 00:19Z-03:53Z (the
user: "Pause the Shop", then "resume the shop").**

## What was pushed (WIP place, `LC = StarterPlayerScripts.Client.Controllers.LobbyController`)

| Script | Was | Now | Local copy |
|---|---|---|---|
| `LC.Screens.ShopPage.ShopMotion` | 15,855 / 26986576 (ShopFinal's copy) | 24,338 / 1104634749 (v1 24,200 / 615524545 at 23:10Z, + 2 Reveal rows at 00:18Z) | `code/ShopMotion.lua` |
| `LC.Screens.ShopPage` (binder v3) | 110,434 / 1291303652 (ShopFinal's copy) | 202,300 / 3381460750 (11-12 03:58Z: 195,439 / 2186967756 at 00:15Z + 19 hunks for the real template) | `code/ShopPage.lua` (`pull/ShopPage_pushed_0015Z.lua` = the 00:15Z push) |
| `LC.Screens.ShopPage.ShopInk` | 63,572 / 2790280724 | 72,472 / 4010097040 (00:17Z, 32 hunks) | `code/ShopInk.lua` |
| `LC.Screens.ShopPage.StandIn` | 17,714 / 1069185873 | 28,093 / 742217285 (00:19Z) | `code/StandIn.lua` |
| `ServerStorage.Tests.Shop["ShopPage.spec"]` | new | 41,813 / 199808303 (11-12 03:59Z, one hover case fixed 04:00Z) | `code/ShopPage.spec.lua` |

`LC.Screens.ShopPage.ShopLayout` is shop2-import's (untouched here). Nothing under `LC.Screens.ShopFinal`, the live
`UI.WeaponShopScreen`, ShopController / ShopView or the 11-05 specs was touched.

## ShopMotion (CONTRACT §4.3)

Every 11-05 row and number kept. Added: `T.PageScroll` {Wheel 0.18 Cubic Out Step 180, Section 0.32, Point 0.52, Margin 56};
`T.Reveal` (M14: header 0.15 slide −30 + fade, cards +0.06 then 35 ms apart, Margin 200, PointDelay 0.24 / PointStagger
0.12); `T.Gift` (M15: Press I15 1.7 / 7, Appear 0.28 Back Out from 0, RowHot 0.10, Search debounce 0.4 / 3 letters, Sent
pop 0.26 x1.08, SentBurst 2.0 / 10, SentDot 1.2 / 4, ToastDelay 0.10, ToastHold 2.4); `T.GemSpend` (M16: CountDown 0.40
Quad Out, Minus 0.9, Fly 0.48 InOut Cubic x5 0.04 apart EndScale 0.6 Lift 90 Spread 26 Size 30, ItemPop 0.26, Dot I17
1.0 / 4, Flat 0.75, CountPop 0.26 x1.15, ToastDelay 0.70); `T.Deny` (M17: shake ±7 px 0.25 s 3 swings, Flick 3, bubble
+0.05, 0.20 Back Out from 0.8, fade 0.12, hold 1.4, out 0.16, Rise 37, PointDelay 0.90); `T.Shine` (Stagger 0.12,
FeaturedPhase 0.3); `T.Buy.Coins` (E15 = E6); `T.Toast.Rise / Fade / Leave` (E17: 0.22 Back Out from +30, 0.16 fade,
leave 0.20 Quad In +16; In / Hold / Out kept for the 11-05 Notice); `T.Pop.Open / Fade / Close / Dim` (0.22 Back Out from
0.9, 0.14 fade, 0.12 Quad In to 0.96, dim 45 %; the numeric pop peaks kept); `T.Open` section delays (headers 0.08 /
0.20 / 0.30 / 0.42, cards 0.12 / 0.24 / 0.34 / 0.46), gift / count-splat / Koi skin specs; `T.Point.PageLead 0.50`,
`PageTouchLead 0.56`, `PlusDelay 0.08`; `T.Close.FoldMax 12`. Colours `C.Gift #BC01F5`, `C.Deny #8A8A8A`, `C.Panel`,
`C.Minus`, `C.HotRow`, `C.Rarity` (WeaponsFinalModel.Colors: Main = face, Back = plate). Switches (gui attributes
override): `PageScroll`, `RevealOnView`, `Gifts`, `GemConfirm`, `CardShine` = true, plus all the 11-05 ones.

## The binder (CONTRACT §4.2)

`ShopPage.Design = "Page"`, `ShopPage.Version = "ShopPage"`: picked by the dispatcher for Version "ShopPage"; the 11-05
ShopFinal binder stays untouched as the rollback. The whole ShopFinal API (Open, Refresh, Step, PlayIntro, PlayClose,
HandleBack, SetShop, SetCounters, Purchase, PointAtPacks, SetDevice, Refit, Notice, GetDefault, Inspect, Destroy …) plus
§4.2's `ConfirmGems`, `NotEnough`, `PointAt`, `OpenGiftPicker`, `UpdateGiftPicker`, `CloseGiftPicker`, `GiftSent`, `Toast`,
`ScrollTo`, `SetActions` (the 10 actions: OnBuy, OnGift, OnInspect, OnPlus, OnBack, OnConfirm, OnGiftSearch, OnGiftPick,
OnGiftCancel, OnToastAction; a missing one is a no-op). It never fires remotes or reads profile data.

- **Sections** (PageView §5.2): each card is a clone of `Templates.Card` / `CardWide` in `<Section>.Cards.Slot<i>` from
  the left, named `Card_<Key>` (attributes ShopCard, Key, Wide, Id, Rarity, LobbyRuntime). Fewer cards = the rest of the
  slots hidden (no gaps); more than slots = not drawn; a wide card in a small slot covers the next one. Diff by Key .. Id;
  a new `Day` flips the deals 60 ms apart (M7); timers roll (M6).
- **A card**: rarity colour (`Templates.Rarities` pictures, else the five `C.Rarity` pairs tint the template), tag
  (`Templates.Tags` looks), name / sub, count splat (`x5`), item (a weapon skin in a ViewportFrame via WeaponModels.icon,
  a `Templates.Piles` / `Items` picture placed by its own box when `FaceBox = true`, or an image), price (Robux, or gems
  with the GemIcon and the number moved to the label's `GemPosition` / `GemSize`), gift square only while
  `Gift.State == "Ready"` (pops in when it becomes ready: the 11-04 hide-until-usable rule), CardShine on `Shine` cards
  (`Rarities.Legendary.Shine` / `ShineWide` silhouettes, else a white panel inside the face) and on `Featured.PanelShine`.
- **The click rule** (D7, 11-05): prices rest flat; SelectedBuy and the splats (I3 / I14) only on click, from the left end,
  in the button's own colour. A Robux price dims until `Purchase`. A gem price calls OnBuy first: `ConfirmGems` keeps the
  click's look and opens the confirm; `NotEnough` never turns the price: shake ±7, grey Flick (I18), the bubble "Need N
  more gems", then `PointAt("GemPacks")` at +0.9 s (M17).
- **Gem confirm** (M16): the tile in the item's rarity colours, its picture, the name (`5 × Quest Reroll`), the price,
  `BUY N`, odds rows from `Templates.OddsRow` for crates (compact without odds). BUY → `OnConfirm(key, true)`; CANCEL, the
  dim or B → `OnConfirm(key, false)` and the price goes flat. Switch `GemConfirm = false` → `OnConfirm(key, true)` at once.
- **The spend** (E16 / I17): `Purchase(key, "Granted", { Gems = -N, Balance })` counts the gem counter down over 0.40 s
  with "−N", five gems fly counter → item (ShopInk:Spend), the last one pops the item with the Land ink, the price goes
  flat at +0.75, the counter pops; a toast waits until +0.70. Gem / coin packs fly gems / coins to their counter (E6 /
  E15), the counter holding the new total until the last one lands.
- **Gifts** (M15): the square bursts purple (I15) and calls `OnGift(key)`; `OpenGiftPicker(key, picker)` lists
  `Templates.PlayerRow` clones (OWNED rows dimmed to 0.5 and not selectable); the search calls `OnGiftSearch` after
  0.4 s with ≥ 3 letters (or empty); a row → `OnGiftPick(key, userId)`; CANCEL / dim / B → `OnGiftCancel`; `GiftSent`
  closes the picker, pops the square, plays I16 and toasts "Gift sent to X!" at +0.10.
- **Toast** (E17): rises from +30 px (0.22 s Back Out), holds 2.6 s (gifts 2.4), leaves in 0.20 s; its action button →
  `OnToastAction(action)`. `Notice(text, kind)` shows a toast.
- **The page** (M8 / M13 / M14): `PointAt(section)` = `ShopLayout:ScrollTo(section, 0.52)` (+0.08 after a "+" press),
  the header pops with its splat at +0.50 (touch +0.56), its prices bump 50 ms apart. GEM PACKS / COIN PACKS drop in the
  first time they come into view (once per open: `InView` with 200 px to spare, or at the scroll's beats: Point +0.24 /
  +0.12, Section +0.10 / +0.15); the touch rows play them with the open. Every open starts at the top.
- **The pad** (M12 / D43): the 17-price graph (rows by section; the Featured card holds columns 1-3 of the first two rows,
  the wide card two columns; ▲ from DAILY DEALS to the gem "+", ▼ from COIN PACKS to BACK); RB / LB (CycleTab) jump a
  section and move the ring to its first price; PageDown / PageUp jump on a keyboard; the page follows the ring
  (`ShopLayout:Follow(card, 0.32)`); X gifts, Y inspects (Featured, deals), B closes a pop-up first, then backs out.
- **Close** (M9): the cards on screen fold bottom-first (at most 12), then the 11-05 fade and shrink.
- **Degrades**: a missing ShopLayout method (Adopt, Release, Follow, SectionAt, InView, ScrollBy) is skipped; no
  ShopLayout = the board as designed (NoLayout); no ShopInk = NoInk; no ShopController = a click goes flat after the
  prompt delay. Card rests are the binder's own until the layout adopts the card.
- **Inspect()**: Design, Shown, Phase, Selected, Prices, Looks, Gifts, Cards, Sections {Cards, Keys, Slots, SlotsShown,
  Title, Revealed, HeaderAlpha}, Featured, Restricted, Toast, Bubble, Pop, PopView, Scroll, Focus, Ring, Intro, Reveal,
  Close, Point, Spend, Calls, Layout, Ink (11-12: `Ring.Glyphs`, `Cards[k].TagShifted`, `PopView.Sub`, picker rows' `Pill`).
- **The real template** (11-12, shop2-import's `Drafts.WeaponShopScreen_Page`, 289 GuiObjects; its notes by message):
  - GemConfirm: `Sub` = "<Rarity> · <the card's Sub>". The BUY label is the bare number when the authored text has no
    "BUY" (Figma: "600" beside the GemIcon). A clear `Tile.Face` Frame gives `Tile.Plate` the rarity's Main colour.
    Odds rows use `Odds.List`'s `RowHeight` / `RowPitch`.
  - GiftPicker: `Sub` = "<item name> · <price>". Rows use `List`'s `RowHeight` / `RowGap`. `PlayerRow.GiftPill` shows only
    on rows that can be picked.
  - FocusRing: its TextLabels fade too. Glyphs: A always; X where a gift square shows; Y on Featured and deals; never in
    a pop-up. Each is 40 × 40 · px, vertically centred, packed from 30 px right of the ring's right edge, 48 px apart
    (shop2-import's numbers), or leftwards from its left edge when that row would leave the board.
  - Card `Tag.LeftWithCount` (56): with the count splat shown, the tag starts there; it is a mover offset scaled to the
    drawn card, so the layout's snapshot is untouched.
  - `Pop.Dim`'s `ShowTransparency` (0.55) wins over `T.Pop.Dim`.

## ShopInk (CONTRACT §4.5)

ShopFinal's API plus `Gift` (I15), `GiftSent` (I16), `Coins` (E15), `Spend` (E16), `Land` (I17), `Flick` (I18); the three
flights share `_flight` (per-template pools `FlyGem` / `FlyCoin`; Spend shrinks to EndScale and has no dot; Coins lands
a gold dot). Page fixes: I1 lands behind the Featured's `Base` fitted to the card's own box when there is no `Art`; the
corner splats are found in `Page.Content.SplatsBehind`; a card clone's price key is its `Key` attribute (Inspect stamps,
I12). `Inspect().Flights = { Gem = n, Coin = n }`.

## StandIn

The CONTRACT §3 tree in code (`StandIn.build()`, `template()`, `clone()`), boxes from the preview's BOARD (1920 x 2160
page). Piles / Items carry `FaceBox = true` (Position / Size in Scale of the card face).

## Specs

`ServerStorage.Tests.Shop["ShopPage.spec"]` (`code/ShopPage.spec.lua`): 27 cases in 8 groups. It runs on the StandIn
with a fake ShopController (the 10 actions; an offer answers `ConfirmGems` or `NotEnough`) and a fake ShopLayout. The fake
layout uses authored rests and Px 1; ScrollTo returns the page Y the real one does (section top − 56, clamped to 0..1080);
InView is set per header by the test. Coverage:
- binding and the sections: the whole API, Design "Page", the ten actions. Every section from a PageView (3 deals,
  3 offers, 5 gem packs, 5 coin packs). Fewer cards than slots. A Key .. Id refill. A weapon in a ViewportFrame. The
  clock moves only through Step(dt), capped at 0.25 s.
- M1 / M14: the first screen drops in; GEM / COIN PACKS wait for their first view, once per open; RevealOnView off and
  touch rows play everything with the open.
- the click rule and Robux buys: SelectedBuy and the splat on click; Cancelled goes flat; hover is ×1.06 with no splat;
  Granted shows ✓ OWNED; gem and coin flights.
- gems: the confirm with odds, then BUY → `OnConfirm(true)`, the spend, and the toast on the spend's beat. CANCEL, B and
  the dim → `OnConfirm(false)`. The shorter confirm ("5 × Quest Reroll"). NotEnough: no SelectedBuy, shake + flick, the
  bubble, then PointAt GEM PACKS.
- gifts: hidden until Ready, then pop in. The picker: OWNED rows dimmed and not selectable; pick, debounced search,
  cancel. GiftSent: I16 and the toast.
- toasts: rise, hold, leave; the action; Notice.
- the page: "+" → OnPlus; PointAt timing; the D43 graph; RB / LB and PageDown / PageUp; X and Y.
- close and lifecycle: HandleBack order, the M9 folds, Destroy mid-open. The StandIn and the real template bind alike
  (the template is never touched). A smoke run with the real ShopLayout.

Results, 2026-11-12 (Studio 0303b932, my lock window 03:53-04:01Z, the lead's two filters only):
- Filter "Shop/ShopPage" (03:59Z): 42 passed, 2 failed. One failure was mine: the hover case used GemPack2, which still
  waits for its scroll-in (M14) at price scale 0.8. It now uses Deal2. The other was shop2-import's ShopPageLayout.spec
  (the filter matches it too).
- Filter "Shop/ShopPage" (04:01Z): **43 passed, 1 failed**. All 27 ShopPage.spec cases pass on a clone of the real
  template, plus one on the StandIn: the template-only checks, and the smoke case with the real ShopLayout v2 (85,466 /
  202144911). The failure is ShopPageLayout's round-trip case, "every authored part back": `Featured.Title`; at 03:59Z
  `Featured.Price.BuyBtn.Label` too. It varies run to run; I sent shop2-import the details.
- Filter "Shop/ShopFinal" (04:01Z): **34 passed, 0 failed** (the 11-05 rollback design is untouched).

## Owed / open

- shop2-import's ShopPageLayout round-trip case (`Featured.Title`, sometimes `BuyBtn.Label`): their own comparison. When
  ShopLayout restores a FitLine label, UiScale.FitLine may pick its BigText form (same drawn size, a different raw Size,
  depending on the parent's on-screen height at that moment), and the case compared raw Size. Fixed by shop2-import
  (ShopPageLayout.spec 29,311 / 4273278697 compares Size × the BigText scale): **the full Shop/ShopPage filter now passes
  44 of 44** (their run, 11-12), and theirs alone 17 of 17 twice.
- The swap to Version "ShopPage" (the lead's go-live) and a live 2-player gift test.
- On-screen checks on PC, console and phone are owed with the lead's go-live (no headless renders: the Mac is short on
  memory).
- CardShine needs the white silhouettes (`Featured.PanelShine`, `Rarities.Legendary.Shine` / `ShineWide`; shop2-import
  adds them). Without them the cards get a white panel and the Featured panel gets no shine.

## Lead fix after DONE (2026-11-12 04:45 UTC)

The lead's live playtest found the card frames' rest coming from `ShopLayout:Rest(frame)`, which answers the live box for
a frame the layout never adopted. Each card's mover then stacked its offset every frame (screen 1 cards lifted 8–15 px,
waiting pack cards 88,000 px off the page). `_makeCard` now marks only the frame's descendants "Adopted"; the frame keeps
the binder's box. ShopPage 202,300 / 3381460750 → **202,617 / 1931930907**; ShopPage.spec 41,813 / 199808303 →
**43,177 / 1198504069** (a new real-layout case; red before the fix, Shop 291 / 0 after). The current local copies are
`build/lead/code/ShopPage.lua` and `build/lead/code/ShopPage.spec.lua`; the copies in `code/` here are the DONE state.
Details: `build/lead/CHANGES.md` ("Swap, suites and the live playtest").
