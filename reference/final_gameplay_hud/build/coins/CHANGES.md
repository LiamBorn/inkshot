# FinalGameplayHUD build: coins piece, CHANGES (2026-10-21)

Owner: session "final-coins" (Coins piece of the FinalGameplayHUD build; the lead is "Splatoon GameplayHUD animations and
interactions"). Spec: `PLAN.md` §8 (coin feed M1-M7) and §9 (currency pill B1-B5) with every 10-21 change, D18-D20, D29, D30;
names in `../CONTRACT.md`. Motion ported from `preview/src/final.js` (coinReward / stepCoins / renderCoins / the currency
code) and checked frame by frame against `videos/final_coins.mp4`.

## What changed in the WIP place

Two new scripts. Nothing that existed before was edited.

| Script | Before | After (length / checksum) |
|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew.Final.Coins` (ModuleScript) | (none) | **83189 / 568390642** |
| `ServerStorage.Tests.Hud.FinalCoins.spec` (ModuleScript) | (none) | **50205 / 3184657767** |

Checksum = `(h * 31 + byte) % 2^32` over the source. Local copies: `after/Coins.lua`, `after/FinalCoins.spec.lua` (and
`code/`, the working copies; identical).

Push history (each a whole-file push of my own new scripts, verified by checksum in Studio):
1. First push: Coins 66975 / 570159099 + spec 27986 / 1459823534 (18/18). Written before the Figma import draft existed:
   it assumed a 354 x 246 CoinFeed box and plain TextLabels. Copy kept in `before/Coins_v1_pushed_2026-10-21.lua`.
2. Second push: Coins 74317 / 2472775813 + spec 36267 / 2710329126 (20/20). They bind the parts as
   `Drafts.FinalGameplayHUDScreen_Import` actually draws them (below). Copies in `before/*_v2_pushed_2026-10-21.lua`.
3. Third push: Coins 75501 / 2797867507 (unchanged until the fifth push) + spec 36694 / 2373099499 (20/20).
   - `Coins.Art` now uses the `build/import/assets.json` pictures: the goo plate is one 9-slice `Body` (GooPlate), plus
     GooDrop1-5, the coin, the 9-slice Currency Panel / Gloss, CoinBack, and the CurrencyFill picture as the pill's Shine.
   - Every 9-slice part carries `SlicePngHeight`. Its SliceScale follows its height (assets.json's rule: height / the png's)
     while the screen and the animation scale it.
   - Built history rows are CanvasGroups, as the import draws them.

4. Fourth push, the spec only: 37980 / 2709129454 (20/20). Its real-parts case now binds copies of the Final template's
   own parts and fails on any runtime part in the template, and on anything structural built at bind (only the per-bind
   Shade copies may be).
5. Fifth push (10-21 evening, the lead's urgent check after the top-10 cards stayed invisible in real rounds): Coins
   81419 / 3848021656 + spec 46417 / 1321593079 (24/24). Coins had the same fault as the roster: it read the plate
   layers', droplets' and Shadows' transparencies at bind, so a bind during the HUD's show fade would have kept the
   fade's ~1 for good (the plate invisible). See "Screen fades" below. Copies of push 3 / 4 in
   `before/*_v3_pushed_2026-10-21.lua`.
6. Sixth push (10-21 night, a user-reported bug: the "13 Splatted silentneon!" line showed a smeared double edge):
   Coins 83189 / 568390642 + spec 50205 / 3184657767 (26/26). Every Shade now lays its words out exactly like its Text.
   See "Shades match their words" below. Copies of push 5 in `before/*_v4_pushed_2026-10-21.lua`.

The template (`StarterGui.UI.Drafts.GameplayHUDScreen_Final`) is covered under "Baked into the Final template" below.

## Baked into the Final template (Drafts.GameplayHUDScreen_Final)

- The lead's `build/lead/template_sections.lua` (18:11) copied the import's CoinFeed and Currency in, as drawn.
  - CoinFeed: raised 60 px, then x0.8 toward (961, 842); box centre (963.24, 753.20), 230.40 x 176.64, ZIndex 4.
  - Currency: x0.85 toward (1887, 540); box centre (1774.12, 540.08), 225.25 x 44.88.
- `bake_into_draft.lua` (run 10-21 after the lead's playtest) added the parts Final.Coins would otherwise build at
  runtime, as authored parts: Archivable, no HudNewRuntime, each with a `Note`.
  - `CoinFeed.Bonus4`: a copy of Bonus3, one row step lower.
  - `CoinFeed.Unit.Smear`: a white streak, UIGradient 1 -> 0.1.
  - `Currency.Shine`: assets.json CurrencyFill 9-slice, white, `SlicePngHeight` 106, SliceScale 0.425 at 1080p, its band
    UIGradient.
  - `FlyingCoins`: a full-screen holder, ZIndex 30.
- **Rest state:** the CoinFeed frame is visible (GameplayHUDNew shows / hides it with the map) and its rows are hidden. The
  pill is hidden.
- **Result:** CoinFeed 100, Currency 8, FlyingCoins 0 descendants; 0 runtime or non-archivable parts. Nothing else in the
  draft was touched.
- **No ChangeHistory step was granted.** The undo is `rollback_bake_into_draft.lua` (it removes the four parts by their Note
  and shows the rows and the pill again).
- `bake.lua` (an earlier whole-build variant for a template without the parts) is kept for the record. It was not used.
- **Per-bind extras stay runtime work on the HUD's clone:** each wrapped label's Shade copy (its Shadow hidden) and exact text
  sizes. Baking them would leave stale duplicates at the next bind.

## What it does

`Final.Coins` (required by the lead's `Final`, child context `{ Screen, Store, Gui, Goo, ... }`):
- **M1:** a reward lands as the "Splatted <Name>!" line on the orange goo plate.
  - The plate and its line move as one, the calmed wiggle giggle: `Final.Goo.plateMotion` (x0.7 -> 1.04 -> 1, no turn;
    x1.02 / x0.96 with a 1.6 deg tilt, settled in ~0.6 s).
  - The five droplets nudge out from under it (`Goo.dropNudge`). No drips.
  - The coin pops (x0.85 -> 1.05 -> 1, no spin), the reason fades in (no slide).
  - The amount counts up from 0 (0.28 s, from 0.06 s after it lands) with the white smear behind it, and punches x1.08.
  - The splatted player's name is in their team's ink (D30: `Goo.teamInk`, the match palette). Wording D16: "Splatted
    <Name>!", "Headshot!", "Dominating!", "Assist!".
- **M2:** the lines of one splat arrive 0.35 s apart.
  - Each bonus line drops in on top of the bonus stack (from -14 px, pop x1.15, its coin spins once); older lines step
    down.
  - The total counts up to the new value and punches; the plate and its line pulse x1.05 together.
- **M3:** a new reward shrinks the one on show into the history lines (x1.4 -> 1, 30 px), at 42 % / 22 %.
- **M4:** 3 s after its last line, the bonus lines fade bottom-up, 0.12 s apart. Then the plate dries with its line (shrinks
  15 %, fades, 0.26 s). The history lines go 0.5 s later.
- **M5 (D20):** 3-6 coins arc from the line's coin to the pill (0.55 s, 0.06 s apart, spinning and growing). Each landing
  bumps the pill's coin x1.18.
- **M6:** at most 4 bonus lines and 2 history lines. **M7:** the feed, the flying coins and the pill hide while the big
  map is open.
- **B1-B4 (D19):** the pill is hidden off the right edge.
  - It slides in (320 px, outBack 0.4 s) when coins start flying, and a shine crosses its panel.
  - The number counts up in yellow (0.5 s), then turns white with a x1.12 pop; the coin spins while it counts.
  - It slides out (inBack 0.35 s) 3.5 s after its count ends.
- **D18:** the pill's number = `store.Profile.Currency` + this round's coins as they land.
  - The round's coins reset on a new MatchId.
  - They fold into the profile at the payout: a new `store.Reward` waits for the profile (PlayerDataSync) that carries
    them, up to 3 s, so there is never a double count.
- **B5:** coins granted mid-match (a quest) slide the pill in and count up the same way; no coins fly.
- **D29:** on Touch (`Screen.PhoneLayout ~= false`), only the main line shows and the pill sits 120 px higher.
- **D26:** `Screen.GooFx = false` hides the droplets.

## How it binds the template (CONTRACT names, as the import draws them)

- **CoinFeed:** the box is calibrated on its plate.
  - `Unit.Plate` is 354 feed px wide and centred on (961, 640.5), the preview's spot raised 60 px (D15).
  - So the template may place and scale the box anywhere: no attribute is needed.
  - Every line is laid out in feed px with FredokaOne widths (StripFeed's advance table) and explicit TextSize.
- **Unit:** sized x (sx, sy) and turned about its centre.
  - Every plate layer (Outline, Body, Bar, Waves, BarLine, Gloss) fades from its own authored transparency. The import's
    Gloss is see-through.
  - A long line stretches the Plate from its middle; the droplets stay round.
- **Amount / Reason:** TextLabels, or Frames holding `Text` + `Shadow` as the import draws them.
  - The Text label is driven: TextScaled and FitLine off, centred.
  - The template Shadow is hidden, and its copy `Shade` shows the plain words. UiScale mirrors a "Shadow"'s sibling "Text"
    into it, and on the RichText reason that would show the `<font>` tags as words.
  - An outline with a `BaseThickness` keeps it (x UiScale's factor x the animation's scale).
- **Hist1-2:** CanvasGroups fade as one (GroupTransparency).
- **Built when missing:**
  - Bonus4: a copy of the template's Bonus3 (the import has three).
  - The pill's Shine: a white copy of its Panel picture, so the band keeps to the slanted, rounded shape.
  - FlyingCoins: a full-screen holder.
  - Smear: inside the Unit.
- **A whole missing CoinFeed / Currency** is built from the import's pictures (`Coins.Art`), x0.8 toward (961, 842) and
  x0.85 toward (1887, 540).
- **Currency:** calibrated on its Coin (45 px, centred on (1649.5, 539.5)). A TextScaled Amount (the import's) pops with
  its box.
- **Today's coin feed** (a `CoinFeed` with Line1 / Line2) is left alone: a `CoinFeedFinal` is built beside it.
- **Runtime parts** carry `HudNewRuntime` and are non-Archivable. `Destroy` removes them and puts the template's parts back
  at their authored poses.

## Screen fades (UiScreens.Transitions), fixed in the fifth push

`UiScreens.Transitions` records every part under transparency 1 when the HUD's show / hide fade starts from rest, drives
them every Heartbeat while it runs, and writes the recorded values back when it ends. Screen code may change transparencies
only between fades. Coins now keeps to that:
- **The looks it fades from are read at rest only:** the plate layers' and droplets' transparencies and each Shadow's (the
  Shade's look). At bind when no fade runs, else at the first Step after it (`Transitions.IsRunning(gui)` false). Nothing
  is read from a fresh clone.
- **No transparency is written while a fade runs** (a module flag `suspended` around the Step's stages; `fade()` returns).
  Poses, sizes, words and visibility go on, so a line keeps its timing.
- **Every write compares with the live value** (no cached alpha), so the first quiet Step heals whatever a fade left, even
  a fade that never wrote back.
- **A row Coins copied during a fade** (Bonus4 from Bonus3, Hist2 from Hist1, when the template lacks them) carries the
  fade's driven values and the fade never recorded it. At rest it takes its source's transparencies, part by part
  (`matchLooks`). The Final draft has Bonus4 baked, so this is the fallback only.
- **Destroy** also puts the plate layers and droplets back at their authored looks, so a later bind on the same template
  reads the right ones.
- GroupTransparency (the CanvasGroup history rows) is not a fade property, so Coins keeps driving it.
- `ctx.Transitions` overrides the module (specs); by default it is `Controllers.UiScreens.Transitions`, found as the
  roster finds it. `:Inspect()` reports `Transitions`, `Fading` and `Looked`.

## Shades match their words (sixth push)

**The bug** (the lead measured it live at a 1464 x 640 viewport, 1 s after a splat): each Text drew bigger than its Shade,
so the shadow drifted off the letters, up to 7 px at the ends of the reason. Unit.Amount Text 19 x 22 vs Shade 15.5 x 18;
Unit.Reason 95 x 13 vs 80.5 x 11; Bonus1 the same.
- **Cause:** `UiScale.Attach` watches every `FitLine` label from the moment the HUD is attached and, at every size change
  of its box, re-fits it (`TextScaled = true`). It never reads the attribute again, so clearing `FitLine` at bind did
  nothing, and Coins changes those boxes' sizes every frame (pop, wiggle, count punch). The Shades were Coins' own copies
  (never watched), drawn at the computed TextSize, and plain text (not RichText).

**The fix:**
- `exact()` clears `FitLine`, removes a `BigText` UIScale, and takes the label out of its parent and back in, so UiScale
  forgets it. A Shade copy gets `FitLine = false` before it joins the screen. `drawText` also turns TextScaled off every
  frame on both, as a backstop.
- **Text and Shade alike:** RichText on both; the TextSize Coins computes written to both whenever it changes; the
  Shade takes the Text's FontFace, LineHeight, TextTruncate and MaxVisibleGraphemes; the same box. The Shade shows the plain
  words, escaped (`& < > " '`).
- Measured in Studio (CoreGui, 18 px FredokaOne): a RichText line with a `<font color>` name and the same words escaped
  measure the same at 11 to 38.7 px; plain (non-RichText) text drifts at 38.7 px (306.5 vs 298.5).
- On the live template (`StarterGui.UI.GameplayHUDScreen`, Design Final) with the real UiScale attached first, as live:
  Unit.Amount 15.5 x 18 both, Unit.Reason 91.5 x 11 both ("Splatted silentneon!"), Bonus1 5.5 x 12 and 36 x 7 both,
  TextScaled off and RichText on everywhere.

## Interface (wired by the lead, checked in Studio 10-21)

- `Final.new` -> `Coins.new(childCtx)`.
- `GameplayHUDNew:OnReward` -> `Final:OnReward(lines, now)` -> `Coins:OnReward(lines, now, event?)`.
- `MatchHud._onEvent` -> `GameplayHUDNew:OnEvent` -> `Final:OnEvent` -> `Coins:OnEvent(name, payload, now)`.
  - MatchHud forwards each event first, with the same `now` it later gives OnReward.
  - So "Splatted <Name>!" resolves at once. The optional 3rd `event` argument and a later OnEvent are handled too.
- `Coins:Step(frame, info)` every frame (Device, MapOpen, Visible), plus `:Reset()`, `:Inspect()` and `:Destroy()`.
- GameplayHUDNew skips its own `stepCoins` on Final, so its UIScale pose never touches this CoinFeed.

## Checks

- **`Hud/FinalCoins`: 26 passed, 0 failed** (filtered run, 6.6 s, after the sixth push). It covers:
  - the pure layout, words and curves;
  - the runtime build;
  - the import-shaped tree: calibration, wrapped labels, the hidden Shadow, the plate layers' bases, the CanvasGroup
    history, Bonus4 / Shine copies, Destroy restoring;
  - copies of the real parts (the live Final template, else `Drafts.GameplayHUDScreen_Final`, else the import). It now runs
    on the Final draft: no runtime part in the template, nothing structural built at bind, the line and pill drawn, no
    RichText tags shown as words;
  - M1-M7, B1-B5, D18, D29 and GooFx;
  - names from OnEvent in either order;
  - Reset / Destroy;
  - screen fades: 1 written into every part mid-fade stays while the fade runs and is restored at the next quiet Step;
    bound during a show fade, the looks are read after it (Gloss back at 60 %, the Shade at the Shadow's 25 %, the copied
    Bonus4 at Bonus3's looks); Destroy restores the authored looks; the real `Transitions` (Play "In" then Cancel on the
    spec's ScreenGui) flips `Fading` and Coins writes nothing in between; Coins finds the module where it lives.
  - The fade cases fail on the push 3 code (it wrote mid-fade and read the plate's looks at bind).
  - shades: every Shade lays its words out like its Text (TextScaled off and RichText on for both, the same TextSize, font
    and box, and the same TextBounds where Studio lays the screen out, in CoreGui, never the place) for the main, bonus
    and history lines, on the import's parts and on a copy of the real template; with the real UiScale attached before
    Coins binds (as live), the Text labels stay off TextScaled after the boxes change size.
  - The shade cases fail on the push 5 code (UiScale had turned TextScaled back on; the Shade was not RichText).
- **The full suite was not run** (the lead runs it).
- **Visual, by dump + redraw** (Studio was not drawing, so screen_capture failed). The video's own script ran in an Edit
  preview, every part's on-screen box was dumped and redrawn with the real goo plate, coin and FredokaOne, through the
  video's 1.45x camera.
  - The results are in `captures/video_vs_studio_*.jpg` (built parts) and `captures/video_vs_import_parts_*.jpg` (copies of
    the import's real parts).
  - They match the video frame for frame within a frame of timing: positions, sizes, counts, bonus stack, history,
    leaving, flying coins, and the pill's yellow count.
  - Two differences are redraw-script limits: it ignores CanvasGroup GroupTransparency and TextScaled. The spec checks both.
  - Tools: `tools/redraw_cam.py`, `tools/receiver.py`. The preview folder was removed from StarterGui afterwards.

## Small refinements over the preview (same look)

- An older history line eases down to the second slot (0.25 s), and the history lines ease when the bonus stack grows. The
  preview jumped.
- A second splat's call lands any lines of the first still waiting at once, so two splats never mix their bonus lines.
- A landing coin re-arms the pill's last 0.1 s of slide and its shine, as the preview does (the small push left as coins
  land).

## Live checks still owed (the lead's playtest)

1. TDM: a splat shows the line on the plate with the victim's name in their ink, the coins fly, the pill slides in and
   counts. A headshot splat shows the bonus line 0.35 s later.
2. An assist line; three quick splats (history 42 % / 22 %); the feed leaving.
3. A quest completed mid-match (B5); the match-end payout (no double count).
4. The open map (M7); a Touch device (D29).
5. The text sizes and outlines on the real template at 1080p and on a phone.
6. After the HUD's show fade (round start, respawn): the first reward's plate, gloss and shadows look as drawn (not
   invisible or faint); a reward that lands during a fade shows once the fade ends.
   - Seen on push 3 (75501) in the lead's real round, 10-21 about 23:52-23:58 UTC: one second after a splat, all 31
     visible CoinFeed parts were opaque and the pill's parts too ("Splatted Matt0860!"). That bind had happened at rest.
   - Push 5 (81419) has not been seen live yet: the lead's next playtest is its first.
7. The splatted line's shadow (sixth push): the shade sits exactly under its letters, a clean 1.5 px drop, no double edge,
   on the main line and the bonus and history lines, at the playtest's viewport.
   - **Seen live** (the lead, 10-21 22:27, a real TDM join): Unit.Amount Text = Shade 9 x 18, Reason 87.5 x 11 both,
     Bonus1 rows equal; TextScaled off and RichText on for all; the zoomed capture showed a clean 1.5 px drop under
     "Splatted Matt0860!" and no double edge.

## Rollback

- Delete `Final.Coins`: `Final` treats it as optional (a missing child leaves the others running).
- The Final template's rollback is the lead's swap / rollback.
- Switches: `Screen.GooFx = false` (no droplets), `Screen.PhoneLayout = false` (the PC layout on phones).
