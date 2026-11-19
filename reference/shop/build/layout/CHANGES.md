# Shop build: device layouts (shop-layout), 2026-11-04

The session "shop-layout" of the Shop build. It follows `reference/shop/build/CONTRACT.md` §4.4, and its numbers come
from `reference/shop/PLAN.md` §6, M10, M11 and E8. Nothing here went live; the lead does the swap, the suite and the
playtests.

## State (2026-11-05 13:50 UTC: the live touch bug fixed; `Filter = "Shop/"` 155 passed, 0 failed, 0 skipped)

Studio (5bfbe2fc-ef4a-48c4-88ec-3846648332f5, the Final shop LIVE since the lead's 12:51 UTC swap) and the local
copies (`code/`) are the same bytes:

| Studio path | Bytes | Checksum | Local copy |
|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopFinal.ShopLayout` | **63,875** | **1800575136** (compiles) | `code/ShopLayout.lua` |
| `ServerStorage.Tests.Shop.ShopLayout.spec` | **66,766** | **3713516238** (compiles) | `code/ShopLayout.spec.lua` |

## The live touch bug (2026-11-05, the lead's live check at 13:2x UTC)

- **Seen live:** Studio 1464 × 640 (GuiInset 58), Device Touch → Tablet; Px 0.800, canvas 1830 × 800. The row was
  1464 × 391, but every deal / pack card drew 229 × **511** and the Featured card 408 × **623**. Their names, prices,
  ENDS IN and the −30 % sticker were clipped. FEATURED / LEGENDARY drew wider than their tags, and REFRESH IN ran up
  against the CURRENCY PACKS header.
- **Reproduced in Edit:** the real binder (`Screens.ShopFinal`) and ShopLayout on a clone of the live
  `UI.WeaponShopScreen`, its Screen drawn at 1464 × 640, Touch. Same numbers: `AbsoluteCanvasSize` 1913.6 × **640** in
  a 391 px row.
- **The cause, in ShopLayout:** `row.CanvasSize = UDim2.fromScale(CW / W, 1)`. A ScrollingFrame's CanvasSize Scale
  counts in its **parent's** size (the Board: the whole 800-canvas-px-tall touch canvas), not the row's. So the canvas
  was 800 tall in a 489-tall row, and every part placed in it (all Scale, relative to the canvas) drew
  800 / 489 = 1.64 × too tall. The TextScaled labels inside grew with their boxes until their width stopped them, past
  their tags. The X scale was right only because the row is as wide as the Board. The tablet / phone geometry
  (touchGeom) and the binder's sizing were right; the old spec checked the layout's own boxes (`Box()`), not what
  Roblox draws, so it passed.
- **The fix:** `row.CanvasSize = UDim2.fromScale(CW / W, RH / H)`, i.e. the row's share of the Board. Phones whose row
  moved below the top bar have a Board shorter than the Screen, and the drawn check passes there too, which confirms
  the parent rule.
- **Found by the new spec, also fixed:** "ENDS IN 99D 23H" (`ShopCatalog.shortTime` is `%dD %02dH`, so any sale
  longer than 9 days) ran 1–3 px past the right end of its timer pill at 7 of 11 touch sizes. The label box is the
  importer's × 1.06 + 4 width, which reaches 9 canvas px past the pill. The touch `text()` helper got a `maxRight`, and
  the ENDS IN box now ends at the pill's right edge; TextScaled shrinks a long text to fit. Single-digit days don't
  change. A two-digit-day text is about 1–5 % smaller, down to about 13.3 pt on an iPhone SE (instead of leaving the
  pill).
- **Wide touch screens (the lead's hint: aspect ≥ 1.9 → the phone row?):** kept the plan's rule (touch under 500 px
  tall = Phone). Once the canvas was right, the tablet row fitted at 1464 × 640, so the mode was never the problem.
  Real touch screens that tall and that wide are rare (phones are under 500 px tall in landscape), and the phone row
  would draw everything about 21 % bigger there.
- **The new spec section**, "drawn on touch: the binder and ShopLayout together (the 2026-11-05 live check)", has 3
  tests. It runs the real binder with ShopLayout on a clone of the live shop, its Screen drawn at each size, opened
  and at rest (`ShopController = false`, the longest texts: LEGENDARY, BEST VALUE, REFRESH IN 23H 59M, ENDS IN 99D 23H).
  Sizes: 1464 × 640, 1024 × 768, 1180 × 820, 1366 × 1024, 1280 × 800, 1366 × 768, 667 × 375, 844 × 390, 932 × 430,
  915 × 412, and 844 × 390 with ClearTopbar off.
  - **The canvas:** the row's canvas is as tall as the row (±0.5 px) and as wide as the content.
  - **Clipping:** every card, its Face / Name / Sub / BuyBtn, the Featured card, its Price / BuyBtn / OldPrice /
    Discount / Timer and the headers and REFRESH IN sit inside the visible row. Everything else that draws sits inside
    the row where it is inside its parent: the Featured art's drop shadow overhangs the card by design, and the
    preview's strip clips its tail too.
  - **Texts** inside their shapes: FEATURED, the rarity, ENDS IN, −30 %, every price, both headers, every card's tag,
    name and sub line. REFRESH IN ends inside the deals block and at least 8 px before CURRENCY PACKS.
  - **The template:** the run uses the live `UI.WeaponShopScreen` when it is the Final shop.
- **Runs** (`.studio_lock` 13:31:46–13:49:56 UTC; the lead's full suite had ended 13:30:27):
  1. `Shop/` with the canvas fix: 154 passed, 1 failed (the ENDS IN pill).
  2. With the pill clamp: **155 passed, 0 failed, 0 skipped** (14.9 s, 13:49 UTC).
  - Cleanup: nothing left in ServerStorage; the live template is unchanged (250 descendants, 0 runtime parts).
- **Pushed with exact-string edits**, each checked by checksum afterwards:
  - the module: 63,283 / 929089069 → 63,613 / 662618280 (the canvas) → 63,875 / 1800575136 (the pill);
  - the spec: 53,647 / 62988184 → 66,766 / 3713516238. Its three edits were applied in one Luau call, because
    multi_edit reads the dot in `ShopLayout.spec` as a path. The call checked the old sum, the anchors and the new sum,
    and that it compiles, then wrote with `UpdateSourceAsync`.
- **Not checked:** on a real phone or tablet, and the live Touch view after the fix (the lead's re-check).

## Earlier state (2026-11-05 04:17 UTC: pushed, and the spec PASSES in Studio on the real template)

| Studio path | Bytes | Checksum | Local copy |
|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopFinal.ShopLayout` | 63,283 | 929089069 (compiles) | `code/ShopLayout.lua` |
| `ServerStorage.Tests.Shop.ShopLayout.spec` (renamed from `ShopLayoutSpec`) | 53,647 | 62988184 | `code/ShopLayout.spec.lua` |

**Resume, done** (Studio 5ba61b59-c4fe-4c66-8797-77c63de7e1a1; `.studio_lock` held 04:04–04:17 UTC; one call at a time; no
refusals):
1. Pushed the module (63,124 / 1028860171) over 57,568 / 1300612871 in 6 chunks and the spec (53,647 / 62988184) over
   47,207 / 2960638259 in 5 chunks. Each chunk was checked by length and checksum in a non-Archivable StringValue. Both
   compile and were applied with `UpdateSourceAsync`; the StringValues were removed afterwards.
2. Renamed `ShopLayoutSpec` → `ShopLayout.spec`.
3. Run 2, `Filter = "Shop/ShopLayout"`: 16 passed, 1 failed. At 1280 × 720 with a mouse the board moved below the bar
   when it didn't need to (the 720p case under "Roblox's top bar" below). Fixed with 3 exact-string `multi_edit`s
   → 63,283 / 929089069.
4. Run 3: **17 passed, 0 failed, 0 skipped** (11.5 s).
5. Cleanup: nothing left in ServerStorage; the template has 0 runtime parts (250 descendants); the DevTools result
   attribute is cleared.

## Roblox's top bar (local, 2026-11-04, the lead: LobbyLayout.spec's static audit of the shop moves into this spec)

- **The rule**, from LobbyLayout.spec (`reference/lobby_hud_polished/build/lead/code/LobbyLayout.spec.lua`, 11-02):
  - every part that draws stays inside the safe frame, give or take a 2.5 px bleed;
  - nothing sits under Roblox's 58 px top bar (`TOPBAR`, GetGuiInset at its tallest), except the right-half "strip"
    groups;
  - LayoutDecor parts are skipped.
  - For the shop, the strip group is the coins / gems (`Right`), level with the bar in the user's Figma. Decor is the
    green ink splats, the price splats and the soft ends.
- **What the first ShopLayout broke**, all fixed locally (`ShopLayout.ClearTopbar = true`):
  - **Real phones:** the approved row starts at canvas y 58 = 44.6 pt on the 844 × 390 phone, under a 58 px bar. The
    plan had kept only the canvas' top-left 56 px for the bar.
  - **Phone-sized windows** in Board / Wide / Console: the board's content (from 88.3 design px: the real template's
    Featured art; the preview's 91) lands at about 31 px.
  - **SplatTopLeft** at 1080p / 720p / 21:9 is decor and is skipped.
- **The fix**, as `Common.fitTopbar`'s Root mode did for the old shop. When the content would reach under the bar:
  - the board fits in the screen below the bar, its bottom edge where it was;
  - on touch, the row starts 1 px below the bar and the canvas scales to the height left (k = 449 / (H − 59) on a
    phone).
  - The 14 pt / 44 pt floors then grow the small texts and buttons a little, and a card's name and sub line stack
    above its price.
  - Nothing changes at 1080p, 720p, 21:9, 4K, on TVs or on tablets.
  - **The trigger** is the audit's own rule: a layout moves only when its content would start less than 0.5 px below
    the bar. When it does move, the content starts 1 px below the bar.
    - Run 2 found that a bar + 1 px trigger was too strict. At 720p the real template's Featured art starts at
      58.9 px (88.3 × 0.667), just below the 58 px bar. That trigger still moved it, shrinking the whole board about
      8 % for 0.1 px.
    - Fixed 2026-11-05 in `_board` and `_touch` (`< band - 0.5`). 720p keeps the approved board, and phones still clear.
  - **On phones this is a change from the approved video:** the row is about 14 pt lower and about 4 % smaller.
    `ShopLayout.ClearTopbar = false` (or the gui attribute `ClearTopbar = false`) brings back the plan's layout.
  - Live, the bar is `GuiService:GetGuiInset().Y`. If Roblox's real phone bar is 44.6 pt or shorter, the plan's
    layout stays on its own.
  - **Decided by the lead (2026-11-04):** keep `ClearTopbar = true` as the default, since the plan meant to keep
    Roblox's top bar clear. The lead's report tells the user it is a switch (false = the plan's video layout exactly).
- **Local check** (`golden/clear_sim.js`, the preview's own touchGeom): every device mode at the 11 sizes, 44 layouts,
  0 problems. Row tops are 59.0 on the phones, the counters stay in the right half, BACK stays on screen, and the card
  texts stack.
- **Spec additions:**
  - the 11 sizes × every mode a device gets there (mouse, pad, touch, TV → Board / Wide / Console / Phone / Tablet):
    safe frame + top bar;
  - a top-bar test: what clears and what keeps its layout, and the `ClearTopbar = false` plan layout;
  - the checks against the preview's exact numbers (golden boxes, scroll, Rest / Px) run with ClearTopbar off.
- **New Inspect fields:** `BoardBox` (the board / canvas on the screen, GUI px), `Band`, `Cleared`, `ContentTop`.
  Helpers `ShopLayout.draws(part)` and `ShopLayout.isDecor(part)`.

## What was built (first push)

| Studio path | Kind | Bytes | Checksum | Local copy |
|---|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopFinal.ShopLayout` | ModuleScript (child of the binder) | 57,568 | 1300612871 | superseded 2026-11-05 by 63,283 / 929089069 (State, above) |
| `ServerStorage.Tests.Shop.ShopLayoutSpec` → `ShopLayout.spec` | spec (`Filter = "Shop/ShopLayout"`) | 47,207 | 2960638259 | superseded 2026-11-05 by 53,647 / 62988184 (State, above) |

Checksum = `h = (h * 31 + byte) % 2^32` (`~/.claude/skills/roblox-ui-go-live/scripts/checksum.py`). Both were pushed
without HTTP: a placeholder made with `multi_edit`, then the source in about 11 KB long-bracket chunks, each checked by
length and checksum, joined in a non-Archivable StringValue and applied with `UpdateSourceAsync`. Later edits went in
as exact-string `multi_edit`s, and each was checked against the local file's checksum.
History of the module:
- 54,952 / 869143870: the first push.
- 57,568 / 1300612871: after the real template landed (the "+" hit boxes and the own-size parts below).
- 63,124 / 1028860171: Roblox's top bar.
- 63,283 / 929089069: the half-pixel trigger. This is the version in Studio now.

## ShopLayout: the modes (PLAN §6)

`ShopLayout.modeFor(viewport, device, insets?)` is pure: Touch → `Phone` (< 500 px tall) or `Tablet`, a ten-foot
screen → `Console` (`device = "Console"`, or `insets.TenFoot`), wider than 16:9 + 0.02 → `Wide`, else `Board`.
Touch wins over ten-foot.

- **Board**: the importer's board exactly. Nothing moves (`Inspect().Placed == 0`).
- **Wide (D13)**: the board stays centred. `Left` (BACK) shifts left and `Right` (coins / gems) shifts right, each by the
  screen's side margin: `(aspect / (16/9) − 1) / 2` board widths.
- **Console**: the Board's Size ×0.92 inside the 16:9 lock, so the board sits in the title-safe area. A B glyph
  (`Left.Glyph`) sits right of BACK: 44 px, 14 px right of it, 20 px down, #d8344e, with a 3 px drop shadow, as in
  console.mp4.
  - The glyph also shows on Board / Wide while the device is a gamepad (FinalSettings' rule). The plan only names
    console; that part is my reading of it, flagged to the lead.
- **Tablet / Phone (D12)**: the preview's `touchGeom`, number for number, on a canvas 507 tall (phone; k = 507 / H) or
  800 tall (tablet, ×1.3).
  - SplatsBehind, Featured, DailyDeals and CurrencyPacks move into a ScrollingFrame `Board.Row` between the counters
    and BACK. The template's own parts are moved; nothing is copied.
  - Every part takes its touch box in Scale units, so there are no size signals.
  - FitLine labels it resizes get the new box as their `BaseSize` plus `UiScale.FitLine` (the FinalSettings lesson).
  - Text follows the importer's rule: the line box is 1.155 × size (Montserrat 1.219) and the width × 1.06 + 4. On
    phones shorter than 390 pt, the 18.2 px texts and 58 px buttons grow just enough to stay ≥ 14 pt / ≥ 44 pt.
  - Soft ends (E8): `EdgeLeft` (22 px) and `EdgeRight` (30 px) are the background colour, faded in through their
    UIGradient where the row hides cards.
  - A thin `ScrollBar` sits under the row: 10 px in, 6u tall, white at 60 % see-through.
- **Scroll (M11)**: finger swipes use Roblox's native momentum, as FinalSettings' list does. `ScrollTo(target, time?)`
  (M8's "Packs", a GuiObject, "Start" / "Deals" / "End", or px) glides `ShopMotion.T.Scroll` Cubic Out: 0.52 s, up to
  `MaxTime` 0.70 s by distance. A finger touch cancels the glide.
- **The "+" tiles**:
  - On the real template, each PlusBtn is a see-through hit area with its picture in `Art`. On touch the PlusBtn grows
    to a 44 pt square (kept on screen), while `Art` keeps the picture's touch size and spot, so the binder wires
    nothing new.
  - A PlusBtn that draws its own picture gets an invisible `TouchArea` TextButton behind it instead
    (`:TouchAreas()`, `opts.OnTouchArea`).
- **Own-size parts**: the coin / gem Icon and Holder and the −30 % sticker go to their touch centre, sized from their
  own board box × (touch / BOARD). The importer's boxes carry strokes, and the gem icon is a 49.8 px node turned 15°
  (the preview's 61 px is its turned box). The 3,600 tag is placed the same way (×18.2u / 20.6).

API: `new(screen, opts)`, `Apply(mode?)`, `Mode()`, `Rest(part)`, `Px()`, `Box(part)`, `ScrollTo`, `Step(dt)`,
`SetDevice`, `SetViewport`, `TouchAreas()`, `Inspect()`, `Destroy()`. The module header has the details, and they were
sent to shop-screen.

## The spec

Each run uses one source: a clone of `Drafts.WeaponShopScreen_Final` when it exists (true since shop-import landed it),
else a code-built CONTRACT §3 fixture.

- modeFor at the importer's 11 sizes, plus device edges and name aliases.
- touchGeom against golden numbers dumped from the preview itself (`golden/gold_lua.js` → `golden/gold.lua`).
- Board vs BOARD within 0.5 px (own-size parts by centre).
- Wide pins, and the TV's ×0.92 and glyph.
- Phone 844 × 390 and tablet 1024 × 768 rest boxes within 0.5 px of the preview.
- At every touch size: nothing off screen, no overlaps on the row, text ≥ 14 pt, buttons ≥ 44 pt.
- The "+" targets.
- The scroll glide, soft ends and bar.
- SetDevice / SetViewport / ForceLayout, and Rest.
- The round trip Board → Phone → Tablet → Wide → TV → Board, plus Destroy (every part back, no runtime part left).

Runs:
- 1st run, on the real template: 8 passed, 7 failed. The real findings were the "+" touch areas reaching 2.6 px above
  the screen top, the template's own boxes for the counters / stickers, a stale soft-end value at the scroll end, and
  float32 tolerances. All of them are fixed in the module or the spec above.
- 2nd run, 2026-11-05 04:12 UTC, real template: 16 passed, 1 failed. The 720p board moved below the bar over
  0.1 px. Fixed (see "The trigger" above).
- 3rd run, 2026-11-05 04:16 UTC, real template: **17 passed, 0 failed, 0 skipped** (11.5 s).

## Owed / notes

- Not checked on a device or in Studio's emulator. A live phone / tablet / gamepad check is the lead's playtest.
- The binder must create ShopLayout before it captures its fades, re-read `Rest` after every `Apply`, and not write
  text labels' Size.
