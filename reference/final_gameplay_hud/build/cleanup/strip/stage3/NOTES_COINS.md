# Stage 3 (Coins piece): Final.Coins' orange "Goo" coin line out (2026-10-28)

Local files only (no Studio). Checksums are `(h*31+byte) % 2^32`, as in STRIP.md. The before/ copies match the 02:27Z
dump (`dump/stage3/src`) byte for byte (Final.Coins 87389 / 3433801882 is also the polish playtest's pushed value).
Edit scripts: `edits/Coins_Module.py`, `edits/Coins_FinalCoinsSpec.py`, `edits/Coins_FinalXPFeedSpec.py`. Apply only
them: `python3 -I tools/patch_stage.py stage3 Coins_Module Coins_FinalCoinsSpec Coins_FinalXPFeedSpec`. With no names
the tool would also re-apply the crosshair helper's `Rig_*` scripts.

## Files written to `after/`
| Script | Before (bytes / checksum / lines) | After | Change |
|---|---|---|---|
| `GameplayHUDNew.Final.Coins` | 87389 / 3433801882 / 2287 | 46748 / 4111127110 / 1182 | -40,641 B: the orange line out (≈55.7 KB of ranges replaced by ≈15.0 KB, most of that the new header and the dated notes) |
| `Tests.Hud.FinalCoins.spec` | 50182 / 2169371569 / 1102 | 33795 / 3311065880 / 724 | 26 -> 15 cases: 12 line-only cases out, 1 added, 13 kept (6 of them renamed) |
| `Tests.Hud.FinalXPFeed.spec` | 53921 / 647938414 / 1290 | 54325 / 3729876794 / 1292 | 20 -> 20 cases: the Goo-style case retargeted (renamed), 2 lines of the XP case, 2 header lines. **Guard: 53921 / 647938414 (the lead's).** |

**Not written** (checked; no change needed, so no edits were made):
- `GameplayHUDNew.Final`: it creates `Coins.new`, and calls `OnReward` (2 args), `OnEvent` (5 args), `Step`, `Reset`, `Inspect`, `Destroy` and `SetCoinOrigin`. All of these are kept.
- `GameplayHUDNew` (the binder).
- `Tests.Hud.FinalHud.spec`.

Only their comments are now slightly out of date (see "Optional hunks").

## Final.Coins: what changed (before line numbers)
| Lines | Bytes | What |
|---|---|---|
| 2-59 | 5477 -> 4357 | Header rewritten. It now describes the pill + flying coins and the hidden coin-feed box, and has a dated paragraph: the orange line is gone, and what a template without Style = "XP" gets. API lines: `OnReward`'s event isn't read; `OnEvent` has nothing to do. The Pure list is cut down to coinCount / flight / pillSlide / shineBand / feedRect / pillRect. |
| 67-71 | 227 -> 139 | `BLACK` (the line's shades) and `OUTLINE` (its label outline) out. |
| 73-95 | 1580 -> 980 | Config: out go `Stagger` 0.35, `Join`, `Life`, `Count`, `CountDelay`, `MaxBonus`, `MaxHistory`, `FlyDelay` 0.15, `Room`, `Names`, `BonusKinds`, `Words`. A dated comment lists them. `Fly`'s comment no longer names FlyDelay. Kept: `Fly`, `FlyGap`, `XPFlyAfter`, `PillCount`, `PillHold`, `PillSlide`, `PhoneRaise`, `PayoutWait`. |
| 96-112 | 1214 -> 650 | `Coins.Art.Plate` and `Coins.Art.Drops` out. `Art.Coin` stays: it's the flying coins' picture when the template has none. |
| 125-147 | 1076 -> 406 | `PLATE`, `ROW_H`, `Coins.Main`, `Coins.Bonus`, `Coins.History`, `Coins.Stroke`, `Coins.Shade` out. `FEED`, `FEED_ANCHOR` and `FeedScale` stay (the built box / `feedRect`). |
| 160-168 | 144 -> 0 | `export type Layout` (rowLayout's) out. |
| 202-301 | 3334 -> 977 | The local kit keeps `Gold`, `bump` and `comma`, verbatim. Out: `pop`, `plateMotion`, `dropNudge`, `teamInk`, `esc`, `rich`, `enabled`. `KIT_NEEDS` goes from 8 functions to `{ "bump", "comma" }`. |
| 340-401 | 2550 -> 152 | `ADVANCE`, `AVERAGE`, `textWidth`, `rowLayout`, `reasonFor` out, with a dated note. |
| 453-471 | 859 -> 0 | Types `TextPart`, `Line`, `Layer`, `Drop` out. `Home` stays. |
| 481-489 | 288 -> 0 | `copyOf` out (it made the line's shade and row copies). |
| 573-598 | 765 -> 735 | `newLabel`: now only for the pill's number. The `rich` param is gone (`RichText = false` is still written). The UIStroke it made is gone; the pill destroyed it straight away, so the label ends up the same. |
| 600-674 | 2395 -> 0 | `exact`, `sameType`, `unscaled`, `richPlain`, `strokeOf`, `place` out. |
| 717-732 | 489 -> 0 | `centreAnchor` out. |
| 754-775 | 854 -> 0 | `setStroke`, `transparencyOf` out. |
| 843-1089 | 9116 -> 1909 | `newShade`, `bindText`, `bindLine`, `rowFrame` out. `bindFeed` keeps its first 21 lines verbatim (the template's box, or `CoinFeedFinal` beside a Line1 feed, else a built box). Then it reads the picture of the template's `Unit.Coin` for the sprites (as before), hides every GuiObject child of the box and the box itself, and sets `_feedBox`. Out: the rows, the plate calibration, the unit / plate / drops / layers, the main line, the smear and every row binding. |
| 1123-1127 | 192 -> 103 | `bindPill`'s built number: no stroke to destroy. |
| 1197-1261 | 2366 -> 0 | `matchLooks`, `takeLooks`, `looks` out (the line's authored looks). |
| 1286-1296, 1315-1317 | 183 -> 117 | Fields `_looked`, `_twins`, `_group`, `_hist`, `_elims`, `_calls` (never read even before) and `_xp` out. |
| 1322-1339 | 836 -> 614 | `new()`: the `Style == "XP"` read is out. Screen.XPFeed's Stagger / Clear are still read (defaults 0.18 / 0.1). No `takeLooks` at bind. |
| 1353-1450 | 3625 -> 788 | `localId`, `victimOf`, `eventAt`, `wordsFor`, `feedToHud`, `shownTotal` out. `launch` loses its group / main params (the entries lose `Group` and `Main`); its delay is always Clear + XPFlyAfter. |
| 1452-1453 | 181 -> 167 | `xpOrigin`'s comment. |
| 1466-1545 | 2700 -> 385 | `mainCoin` out. `arrive` = `xpOrigin` + `launch`, which is what the XP branch did. The group, bonus and history bookkeeping is gone. |
| 1559-1591 | 1023 -> 871 | `OnReward`: entries are `{ Kind, Amount, Due }`; Due is Stagger apart (`_xpStagger`); the 3rd param is now `_event` (unused). |
| 1593-1594, 1599-1609 | 595 -> 412 | `SetCoinOrigin`'s comment. `OnEvent` is a no-op with `_` params, as XPFeed's is. |
| 1615-1640 | 819 -> 0 | `resolveNames` out. |
| 1707, 1719, 1721-1723 | 299 -> 264 | `step()`: the comment says Stagger. The `resolveNames` call is out. The origin re-ask runs whenever an origin is set (it was `_xp and ...`). |
| 1772-1777 | 194 -> 0 | (M4) the group's leave out. |
| 1790-2041 | 10795 -> 362 | `feedK`, `drawText`, `drawRow` and the line's `stepFeed` out. The new `stepFeed` is one write: `setVisible(self._feed, false)`. |
| 2163-2168 | 248 -> 179 | `Step`: the "looks" stage out (stages: state, feed, flying, pill). |
| 2184-2188, 2203-2209 | 261 -> 33 | `Reset`: group / hist / elims and the unit / row hiding out. |
| 2232-2237 | 231 -> 272 | `Inspect`: `Style = "XP"` (a constant). Out: `Looked`, `HasReward`, `FeedPx`, plus `Main`, `Bonuses` and `History` (they came from `_inspect`). |
| 2243-2264, 2280-2284 | 737 -> 140 | `Destroy`: the unit / plate / drop / layer restores and the group / hist clears out. The pill restore and the `_made` cleanup stay. |

**The pill and the flying coins are unchanged, write for write, from what Style = "XP" ran before.**
- `OnReward` / `flush` / pending lines: the same Due values.
- `launch`: the same At, X, Y, Amount, I, Kind, Key and Started. Group and Main are gone; only `resolveNames` read them, and under XP it returned before touching the coins.
- `step`, `trackBalance`, `stepFlying`, `stepPill`, `Reset` and `Destroy`: the pill parts get the same writes.
- On a FinalV2 clone, everything the old XP path did and the new one doesn't was:
  - reads: `wordsFor` (pcall'd store reads);
  - module-internal state: `_group`, `_hist`, `_elims`;
  - writes to hidden template parts: `exact()`, the Shadow / Shade copies, and the per-Step hiding of the already hidden Unit and rows.

  No player can see any of those.

I replayed the new timing logic in a Python port: every number the retargeted cases expect, 44 checks, 0 failures.

## How the template's CoinFeed parts are kept hidden (asked)
**Template.** I read `backup/templates/GameplayHUDScreen_FinalV1.rbxm` with a Visible-reading copy of `tools/rbxl_dump.js`. FinalV2 is `build/polish/template_v2.lua`'s clone of FinalV1 plus attributes; it doesn't change CoinFeed's Visible.
- `Screen.CoinFeed` is `Visible = true` with `BackgroundTransparency = 1`, so the box draws nothing.
- Its children `Unit`, `Bonus1-4` and `Hist1-2` are authored `Visible = false`.
- Everything inside them is `Visible = true`: Coin, the Amount / Reason frames with their Text and Shadow, the Plate layers, Drop1-5 and Smear.
- The live template itself isn't in the dump (tree.json only lists UI children's attributes). The lead may have changed it after V2 (1,074 -> 1,076 descendants); I couldn't check that locally.

**Today, under Style XP:**
- At bind, Coins hid the Unit, every row, every line's Coin / text / shade, the Smear and the Drops. It also re-wrote the labels (`exact()`) and made `Shade` copies.
- Every Step, `stepFeed` wrote `CoinFeed.Visible = not mapOpen and not xp`, which is `false`, plus the Unit and rows hidden. That per-Step write is needed: GameplayHUDNew.Step's map rule (GameplayHUDNew.lua :2392-2396) writes `CoinFeed.Visible = not mapOpen` every frame, which is `true` with the map closed. That happens before Final steps its children, so Coins hides the box again in the same frame.

**After:**
- The template is untouched.
- At bind, Coins hides the box and each GuiObject child of it (the same Unit / Bonus / Hist set) and nothing deeper.
- Every Step, `stepFeed` hides the box again.

On FinalV2 nothing can show either way. The one difference: the box is now hidden from bind instead of from the first Step. Its children were already hidden at bind, so this changes nothing on screen.

## Decisions
1. **A template without Style = "XP" gets what Style = "XP" got (the recommendation).**
   - No orange line.
   - Final.XPFeed (hands-off) binds only on Style "XP", so such a template shows no coin lines at all.
   - The coins leave from the origin when Final sets one. Final only sets one when an XPFeed is bound, so on a no-Style template that never happens. They leave from the centre of the coin-feed box instead (the template's CoinFeed, else the built §2b box).
   - Timing is the XP lines': Screen.XPFeed's Stagger / Clear (else 0.18 / 0.1), then Clear + XPFlyAfter (0.42 s by default). The orange line used FlyDelay 0.15 and Stagger 0.35.
   - The pill is unchanged. `Inspect().Style` is always "XP", so the polish snippet's `has(coins, '"XP"')` check still holds.
2. **The coin feed stays as a box only.** Its centre is the coins' fallback spot (FinalXPFeed.spec reads `_feedBox`). `Built.CoinFeed` stays "Template" / "Runtime": FinalHud.spec's binding case fails on "Runtime", and the live template gives "Template". A screen without one gets an empty built box, as the stand-in for the old built feed. The CoinFeedFinal-beside-Line1 rule is kept, so "leaves today's coin feed alone" still holds.
3. **The flying coins still take the picture of the template's `CoinFeed.Unit.Coin`** (kept as a shared read). On FinalV1 it's `rbxassetid://125777967907277`, the same id as `Coins.Art.Coin` and the pill's Coin. If the orange parts later leave the template, the fallback is that same picture.
4. **Final.Goo hookup.** Coins still takes Final.Goo when it has `Gold`, `bump` and `comma`; Final.Goo itself is untouched. I checked that Goo's bump / comma / Gold are identical to the local copies. `Inspect().Kit` stays "Goo" in the place.
   - Edge case: a Goo with bump / comma but missing plateMotion etc. was "Local" before and is "Goo" now. It makes no visible difference.
5. **API unchanged.** `new`, `OnReward`, `OnEvent`, `Step`, `SetCoinOrigin`, `Reset`, `Inspect`, `Destroy`, the pure functions and the `Box` / `Context` / `Coins` types all stay. `OnEvent` is a no-op: names only fed the line's words. `OnReward`'s event is ignored; MatchHud never passes it.
6. **Inspect.**
   - Kept, because something reads them:
     - polish snippets: Style, CoinOrigin, Flying, InFlight, Pending, Pill, Balance, Phone;
     - cleanup kit: Balance, Earned, InFlight, Style;
     - specs: Built, Kit, PillPx, Transitions, Fading, Earned, Balance, Pill.*;
     - also kept: Profile, MapOpen and Device.
   - Removed: Main, Bonuses and History (nil / {} / {} under XP anyway), plus HasReward, FeedPx and Looked. Their only readers were FinalCoins.spec and FinalXPFeed.spec :1054 / :1106, all updated.
7. **Kept although the line no longer needs them, because they're shared:**
   - `fade`'s `base` param and its TextLabel / UIStroke branches (generic; the sprites and shine use it);
   - `calibrate`, `boxIn` and `WHOLE` (the pill);
   - `labelOf` (the pill's number);
   - `FEED` / `FEED_ANCHOR` / `FeedScale` / `feedRect` (the built box).

## Grep results (whole dump minus CoreGui, the two playtest kits, and my after/ files)
- **Removed `Coins.*` exports.** The only readers outside Coins.lua are both updated:
  - `FinalCoins.spec`: textWidth, rowLayout, Main, Bonus, History, reasonFor (all in removed cases);
  - `FinalXPFeed.spec:1100`: FlyDelay (the retargeted case).
  - No hits for Stagger, Join, Life, Count, CountDelay, MaxBonus, MaxHistory, Room, Names, BonusKinds, Words, Stroke, Shade, Layout, Art.Plate. The one `Art.Drops` hit is `Announce.Art.Drops` (FinalAnnounce.spec:413), which isn't Coins'.
  - after/: 0 hits.
- **Removed private fields** (`_looked _twins _group _hist _elims _calls _xp _feedPx _unit* _plate* _drops _layers _main _smear _bonusRows _histRows`): no reader outside Coins. The hits found are other modules' own fields: XPFeed `_looked`, FormFit `_group`, Top3 `_xp`, etc. after/: 0.
- **Removed locals / types / kit members** (BLACK, OUTLINE, PLATE, ROW_H, ADVANCE, AVERAGE, copyOf, exact, sameType, unscaled, richPlain, strokeOf, place, centreAnchor, setStroke, transparencyOf, newShade, bindText, bindLine, rowFrame, matchLooks, takeLooks, looks, localId, victimOf, eventAt, wordsFor, feedToHud, shownTotal, mainCoin(), resolveNames, feedK, drawText, drawRow, TextPart, Line, Layer, Drop, pop, plateMotion, dropNudge, teamInk, esc, rich, enabled): all module-private. None is left in the after code (comments excluded). The only same-named words left are other things: the local `mainCoin` in `bindFeed` (the old function's own variable name), stepPill's local `pop`, and the `"Stagger"` attribute string.
- **Removed Inspect fields** (Main, Bonuses, History, HasReward, FeedPx, Looked):
  - read only by FinalCoins.spec and FinalXPFeed.spec :1054 / :1106 (the `Looked` hits in FinalXPFeed.spec are XPFeed's own);
  - 0 reads in `build/polish/playtest/snippets.lua`, `strip/playtest/kit.lua` and `PT_PolishRunner.lua`.
- **Structural check:** blocks (with if-expressions), brackets, free names and unused top-level locals.
  - All 6 files pass, before and after.
  - The other helper's indentation checker (shared `scratchpad/luacheck.py`) passes too.
  - Negative controls are caught: a missing `end`, `place(..., BLACK)`, a stray `(`, an unused local.

## Specs
**FinalCoins.spec: 26 -> 15 cases** (Hud/ -11). Renamed cases show up as removed + added in case lists.

Removed (line-only, 12):
- (pure) "measures FredokaOne like the strip feed and lays a line out coin | 3 | amount | gap | reason, centred"
- (pure) "words the lines (D16) and paints the splatted name in its team's ink (D30)"
- (coin feed M1-M7) "M1: the plate and its line pop up calmly together, wiggle a little, the name in its ink, the amount counts up"
- (coin feed M1-M7) "M1: the amount counts 0 -> its value over 0.28 s, 0.06 s after the line lands"
- (coin feed M1-M7) "M2: a bonus line drops in on top 0.35 s later, the total counts up to it and the plate + line pulse together"
- (coin feed M1-M7) "M3: a new reward shrinks the one on show into the history lines, 42 % then 22 % (M6: 2 at most)"
- (coin feed M1-M7) "M4: 3 s after its last line the bonus lines fade bottom-up, the plate dries with its line, history 0.5 s later"
- (coin feed M1-M7) "GooFx = false: no droplets (the flat look)"
- (coin feed M1-M7) "names the splatted player from OnEvent too, whichever call comes first"
- (UiScreens fades) "bound during the screen's show fade, it reads the authored looks once the fade ends (not its ~1), copies too"
- (shades) "every Shade lays its words out exactly like its Text: main, bonus and history lines (the same TextBounds)"
- (shades) "UiScale (the HUD's ScreenGui attached first, as live) no longer turns its Text labels back to TextScaled"

The whole "(shades)" describe went, and so did the helpers `transparencyOf` and `screenFade`.

Kept, same name:
- (pure) "M5 / B2-B4 curves…": unchanged.
- (parts) "builds every missing part at the §2b spots, hidden at rest, marked HudNewRuntime": the built feed is checked as an empty, hidden box (only its UIAspectRatioConstraint). Out: the orange part paths, the plate slice, the rows and FeedPx. The pill, flying coins and PillPx checks are kept.
- (parts) "leaves today's coin feed alone…": unchanged.
- (UiScreens fades) "a running screen fade owns the transparencies…": the same steps (fade on, 1 written, no writes, healed after a quiet Step) on the 3 flying coins' sprites, and their positions keep moving.
- (UiScreens fades) "asks the real UiScreens.Transitions…": the same steps on sprite `Coin1`.
- (UiScreens fades) "finds UiScreens.Transitions on its own…": unchanged.

Kept, renamed (body retargeted):
- (parts) "binds the parts as the import draws them: calibrated on the plate, wrapped labels, CanvasGroup rows, copies" -> "…: the coin feed's parts left as drawn and hidden, the pill calibrated on its coin".
  - Kept: Built, counts, PillPx, the white Shine, the scaled pill number, and Destroy removing what it made.
  - New, through a 5-line reward:
    - the box and every child stay hidden, even with the box set Visible as GameplayHUDNew does;
    - nothing is made in the feed, and there's no Bonus4 copy and no Shade;
    - the labels keep their text / TextScaled / FitLine, the Unit keeps its size and the Gloss its look;
    - Earned is 21.
- (parts) "binds copies of the real parts (the Final template's, else the import's) without tags or doubles" -> "binds copies of the real parts (the live Final template's, without its Style): nothing built in them, the coin feed hidden, the pill counting".
  - Kept: the template has no runtime parts, Built is Template, Pill.Shown, and nothing runtime in CoinFeed / Currency (no Shade exception now).
  - New:
    - Style "XP" on a copy without Style;
    - Earned 13;
    - the box and its children hidden;
    - sprite Coin1 shows the template's Unit.Coin picture.
- The describe "(coin feed M1-M7)" is renamed "(flying coins and the pill: M5-M7, B1-B5, D29)". That renames its 6 kept cases:
  - "M5 / B1-B4…": same title. Its timing moves to Clear + XPFlyAfter (`LEAVE` = 0.42 s, was FlyDelay 0.15).
  - "B5 / D18…": same title, with the same LEAVE timing shift.
  - "M6: at most 4 bonus lines; the total keeps them all" -> "M6: every line's coins fly and count, however many lines a splat has (the coin line's 4-row limit is gone)": 6 lines -> Earned 24, Balance 100484, nothing pending or in flight.
  - "M7: the coin feed, the flying coins and the pill step aside while the big map is open" -> "M7: the flying coins and the pill step aside while the big map is open (the coin feed's box stays hidden)".
  - "D29: on a phone only the main line shows and the pill rises 120 px; PhoneLayout = false turns it off" -> "D29: on a phone the pill rises 120 px; PhoneLayout = false turns it off". It also checks that the pill comes back down.
  - "Reset clears the feed and hides the pill; Destroy removes what it built" -> "Reset clears the lines waiting and the coins in flight and hides the pill; Destroy removes what it built". It checks Pending 1 -> 0, InFlight 6 -> 0, Earned 0, and the box hidden.

Added (1): "(2026-10-28) a template without Style = XP (absent / Goo) gets the XP style too: no coin line, the coins from the feed's centre or the origin, timed like the XP lines". It checks, on the import tree, which has no Style:
- Style "XP", no Main / Bonuses, the box hidden, and OnEvent accepted;
- the coins leave the feed's centre (963.8, 791) at T0 + 0.42, and the headshot's coins at T0 + 0.18 + 0.42;
- with an origin set, they leave it (X 900, Y 800, Key 1);
- Earned is 11;
- a Screen.XPFeed with Stagger 0.25 / Clear 0.2 sets the timing.

**FinalXPFeed.spec: 20 -> 20 cases.** The **new sum is 54325 / 3729876794** (guard: 53921 / 647938414).
- Changed, same name: "Final.Coins in the XP style: no orange line; the pill and flying coins as today, leaving the origin, timed like the lines".
  - `#view.Bonuses == 0` becomes `view.Bonuses == nil` (the field is gone).
  - The `Unit.Visible` check is tolerant of a feed without a Unit. The CONTRACT tree has none, and Coins no longer builds one there; the old line would error on that path. On the live template the check is the same as before.
- Retargeted and renamed: "Final.Coins with the Goo style (Style absent or \"Goo\") is today's orange line, origin or not" -> "(2026-10-28) Final.Coins without Style = \"XP\" (absent or \"Goo\", the old rollback) is the XP style too: no orange line, the coins from the origin, timed like the lines".
  - For Style none and "Goo": At = T0 + CLEAR + XPFlyAfter, X = the origin's 1, Style "XP", no Main, Earned 8, the box hidden.
  - Its tail ("an XP Feed never binds on it") is kept, with a note.
- Header :16-17: "the Goo style unchanged" is now "the same without Style = "XP"".
- **The lead's 3 XP10 cases are byte-identical** (extracted by title from before and after):

  | Case | Bytes / checksum (before = after) |
  |---|---|
  | "XP10 (2026-10-28): the kill streak's pose…" (streakPose) | 843 / 443635404 |
  | "XP2: the blot splats on…" (KillStreak = false) | 2400 / 1509381871 |
  | "XP10 (2026-10-28): a Kill line splats a goo streak…" | 2831 / 1006602135 |

  The diff touches only before :16-17, :1054, :1056, :1090, :1100-1102, :1104-1108 and :1112.
- itRig "Final on the template…" (children.Coins.Style "XP", CoinOrigin, `Inspect().Main` nil, `_flying` Kind / Key / Started) is unchanged and needs nothing.

**FinalHud.spec: unchanged.**
- The binding case reads Coins' `Built` and fails on "Runtime"; it's all "Template" on the live template.
- The template case still lists the orange parts in `NEW` (CoinFeed.Unit.*, Bonus1-4.*, Hist1-2.*). They are still in the template (hands-off), so it passes.

## Risks
- **The rollback for the orange line is gone (lead to note).** D42's rollback (Screen.CoinFeed Style absent / "Goo") and the FinalV1 rollback template both now give **no coin lines at all**. The FinalV1 template (`build/polish/rollback.lua`, with `Drafts.GameplayHUDScreen_FinalV1` restored from the .rbxm) has no XPFeed and no Style. Those players get the pill and the flying coins only, leaving from the coin feed's centre.
  - The template's `CoinFeed.StyleNote` ("absent / Goo = the orange line (rollback)") and the ScreenGui's `PolishNote` are now out of date. The template is hands-off, so that's for the lead.
  - The orange parts still sit in the template, hidden. Removing them is a template change for the lead.
- **On FinalV2 players see no change.** It's the Style "XP" path, write for write, for the pill and coins. The box is now hidden from bind instead of from the first Step, but its children were already hidden.
- **Not compiled here.** I ran structural checks and a Python replay of the timings. The Studio compile + Hud/ run is the real check.
  - Expect Hud/ to go down by 11 cases, with renames as above.
  - Expect the FinalCoins describe rename.
  - Without a template in the place, the 2 FinalXPFeed Coins cases run on the spec's CONTRACT tree, as before. The XP case's Unit check now tolerates that tree, which has no Unit.
- **Type-checker only (doesn't run):** the hide loop in `bindFeed` passes an `IsA("GuiObject")`-refined child to `setVisible(GuiObject?)`. The module already relies on IsA refinement elsewhere (`fade`'s UIStroke loop).
- **The new and retargeted cases read internals** (`_feedBox`, `_flying`), as FinalXPFeed.spec already did.
- **UiScale:** `exact()` no longer strips FitLine from the hidden template labels, so UiScale keeps watching them. Their boxes never change size now, so it has nothing to re-fit.

## Optional hunks (not applied: comments only, in files that don't need a push)
```diff
--- GameplayHUDNew.Final :18-20
-	Children (sessions, CONTRACT.md): Roster (the top 10), Announce (the announcement plate + ability banner), Coins (the
-	coin feed + currency pill), XPFeed (2026-10-27 polish, build/polish/CONTRACT.md: the XP Feed lines that replace the
-	orange coin line on a Screen.CoinFeed with Style = "XP"; Coins' flying coins then leave its lines, wired in new()).
+	Children (sessions, CONTRACT.md): Roster (the top 10), Announce (the announcement plate + ability banner), Coins (the
+	currency pill + the flying coins; its orange coin line went 2026-10-28), XPFeed (2026-10-27 polish,
+	build/polish/CONTRACT.md: the XP Feed lines; Coins' flying coins leave its lines, wired in new()).
--- GameplayHUDNew.Final :483-484
--- the coins the viewer earned: (2026-10-27 polish) the XP Feed's lines first, then the coin feed (its line or, on an XP
--- feed, only its flying coins and the pill)
+-- the coins the viewer earned: (2026-10-27 polish) the XP Feed's lines first, then Final.Coins (its flying coins and the
+-- pill; 2026-10-28: no line of its own)
--- GameplayHUDNew :1719
-	-- (2026-10-21, FinalGameplayHUD) the Final coin feed (Final.Coins) shows the coins
+	-- (2026-10-21, FinalGameplayHUD) the Final HUD shows the coins (Final.XPFeed's lines, Final.Coins' pill and coins)
--- Tests.Hud.FinalHud.spec :106, :120, :123-127 (only if the lead drops the orange parts from the template)
-	"CoinFeed.Unit.Plate", "CoinFeed.Unit.Coin", "CoinFeed.Unit.Amount", "CoinFeed.Unit.Reason", "CoinFeed.Unit.Smear",
+	"CoinFeed", -- (2026-10-28) its box only: Final.XPFeed reads its Style, Final.Coins its centre
-	table.insert(NEW, "CoinFeed.Unit.Plate.Drop" .. index)
-for _, row in { "Bonus1", "Bonus2", "Bonus3", "Bonus4", "Hist1", "Hist2" } do ... "CoinFeed." .. row .. "." .. part ... end
```
