# 10-27 polish: xpfeed piece (Final.XPFeed + its hooks in Final and Final.Coins)

The XP Feed (Figma `XP Feed` 1244:2 in NewPolishedGameplay 1309:12) replaces the orange coin line: PLAN.md §16 "XP Feed"
XP1-XP9 with D31-D37 all ★ (CONTRACT.md). Pushed to the WIP place on 2026-10-27, Edit mode, no playtest. The live
template (FinalV1) has no `Screen.XPFeed` and no CoinFeed `Style`, so nothing changes in the running game until the
lead's FinalV2 swap.

## Files (Studio = `after/`, checked by checksum `(h*31+byte) % 2^32` after every push)

| Script | Before (bytes checksum) | After | How |
|---|---|---|---|
| `...MatchHud.Screens.GameplayHUDNew.Final.XPFeed` (new ModuleScript) | — | 45383 3879322386 | multi_edit placeholder, then the whole file via the 8891 server + UpdateSourceAsync |
| `...GameplayHUDNew.Final` | 35060 2937090382 | 36534 998270947 | multi_edit, 4 exact edits (`edits/Final.json`) |
| `...GameplayHUDNew.Final.Coins` | 83189 568390642 | 87389 3433801882 | multi_edit, 13 exact edits (`edits/Coins.json`) |
| `ServerStorage.Tests.Hud.FinalXPFeed.spec` (new) | — | 49567 1457021290 | multi_edit as `FinalXPFeedSpec`, renamed, then the whole file |
| `ServerStorage.Tests.Hud.FinalCoins.spec` | 50205 3184657767 | 50460 3560883563 | 1 edit (`edits/FinalCoins.spec.json`) via UpdateSourceAsync |
| `ServerStorage.Tests.Hud.FinalHud.spec` | 29625 58613765 | 29866 1613716566 | 1 edit (`edits/FinalHud.spec.json`) via UpdateSourceAsync |

`before/` = the sources as pulled (they still matched when pushed). `apply_edits.py` rebuilds `after/` from `before/` +
`edits_*.py` and prints the checksums. `ref/Goo.lua` = Final.Goo as read (21356 4041382628, not changed).

## Final.XPFeed

`XPFeed.new(childCtx)` returns nil unless `Screen.XPFeed` exists and `Screen.CoinFeed:GetAttribute("Style") == "XP"`
(or when `XPFeed.Templates.Line` lacks Icon / Words.Text; it warns). It reads every CONTRACT attribute (DesignX 945.65,
DesignBottom 817.8, LineStep 35.5, MaxLines 4, Life 3, Clear 0.1, Stagger 0.18, TouchMaxLines 2, TouchDY -98.8,
IconGap 10, Icon_*) and the template line's geometry. API: `OnReward(lines, now)`, `OnEvent` (no-op), `Step(frame,
info, entry)`, `Reset`, `Inspect` (`Design = "XP"`, `Lines` newest first with Kind / Amount / Shown / Y / Number /
Counting / Alpha / Leaving / Icon / Ink …), `Destroy`, `CoinOrigin(kind?, key?) -> Vector2?` (absolute screen px of the
newest line's number) and `CoinOriginDesign(kind?, key?) -> (Vector2?, key?)` (the same point in the Screen's 1920 x
1080 design space, which the flying coins use, plus the line's key).

- One clone of `Templates.Line` per reward line, `Line_<n>`, marked `HudNewRuntime`, not Archivable, parented to XPFeed.
  Words `"[+%d Coins] %s"`: Splat → Kill, Headshot, Dominating, Assist (another kind: its Label without "!"); icon from
  `Icon_Kill` / `_Headshot` / `_Dominating` / `_Assist`. Each line is centred on DesignX: width = 34 + IconGap + the
  measured words (TextService at the whole size the label draws, kerning in).
- Motion (the preview's numbers, `preview/src/final.js` XP FEED): a line shows Clear (0.1 s) after its push; a splat's
  lines are pushed Stagger (0.18 s) apart in their order; newest at DesignBottom, older lines step up LineStep on a
  spring (k 900, c 48, 1/240 s sub-steps); icon stamp (Goo Stamp preset at full speed: x1.6 → 0.96 → 1, a 6° turn);
  words wipe in left to right through a clipping frame with a 14 px slide (0.16 s from +0.05 s); the number counts up
  from 0 in gold #FFDE36 (0.28 s from +0.1 s), then white with a x1.18 punch (0.22 s); one glint (a white band on a copy
  of the words) 0.4 s from +0.55 s; blot in your ink (Goo Splat preset, dries with Goo.dry ts 1.8 from 0.3 s: gone by
  0.59 s) + 4 droplets (Goo Fx spray) + no drips; Headshot: quarter-turn spin + gold flash + dot pulse x1.45 + sparkle;
  Dominating: 10 px drop (outBack 2) + gold flash + sparkle; Assist: badge pop to x1.3; MaxLines 4 (a 5th pushes the
  oldest out, 0.15 s fade); Life 3 s after the newest line shows they leave oldest first 0.08 s apart (fade, rise 10 px,
  shrink 6 %, 0.25 s); a new line keeps the others up.
- Phones (`frame.Device == "Touch"` and Screen `PhoneLayout` not false): TouchMaxLines 2, every line TouchDY design px
  higher. Map open: `XPFeed.Visible = false` (restored on Destroy).
- Scaling: lines, icon, blot, words and the clip are all placed in Scale of their parents from design px; XPFeed keeps
  its UIAspectRatioConstraint, so phone / console / PC scale like the rest of the Final HUD. Text size = round(21.5 x
  screen px per design px).
- Fade trap: the template's authored transparencies (Blot, BlotRim, Icon, Text + its stroke 0.72, Shadow 0.58 + stroke
  0.58) are read at bind when `Transitions.IsRunning(gui)` is false, else at the first Step after the fade; no
  transparency is written while a fade runs; every write compares with the live value.
- Shadow-copy rule: the clone's Shadow is renamed `Shade` (UiScale keeps a `Shadow` equal to its sibling `Text`, which
  would copy the gold `<font>` into the shade); Text, Shade and Glint get the same RichText markup (colour only on
  Text), RichText on, TextScaled off, the same whole TextSize; FitLine / BigText cleared.

## Final

- Requires `Final.XPFeed` (optional like the others) and builds it between Announce and Coins, so it takes each reward
  and steps before Coins.
- After the children are built, wires `Coins:SetCoinOrigin(fn)` with `fn(kind, key) = XPFeed:CoinOriginDesign(kind,
  key)` when both exist.
- `OnReward` → XPFeed, then Coins (each pcall'd, as before). Header updated.

## Final.Coins

With `Screen.CoinFeed` `Style = "XP"` (read at bind): the orange line stays hidden (`stepFeed` hides the feed and draws
no group: no plate, line, bonus or history rows; `Inspect().Main` nil), the pill and the flying coins run as before, and:
- a line's coins start at the origin Final set (`SetCoinOrigin`), asked with the reward Kind at the line's arrival and
  again with the returned key as each coin leaves (the XP line may have stepped up); a line already gone keeps the
  spot; no origin set → the CoinFeed's centre;
- timed like the XP lines: the lines of a splat arrive `XPFeed.Stagger` (0.18 s) apart and the coins leave
  `XPFeed.Clear + Coins.XPFlyAfter` (0.1 + 0.32 s) after their line, the preview's XP8 timing;
- a late victim name no longer re-aims coins (the XP line has no name);
- `Inspect()` gains `Style` ("XP" / "Goo") and `CoinOrigin` (an origin is set).
Style absent / "Goo": every branch is the old code (FinalCoins.spec 26/0 unchanged).

## Spec edits (needed by the swap, valid before and after it)

- FinalCoins.spec `realTree`: the copied real CoinFeed drops its `Style` attribute, so the "real parts" and "shades"
  cases keep testing the orange line once the live template is FinalV2 (whose feed says "XP").
- FinalHud.spec: `Version` may be "FinalV1" or "FinalV2" (it read "FinalV1" only and would fail right after the swap).

## Specs (filtered only; final sources)

- Hud/FinalXPFeed: 18 passed, 0 failed, 0 skipped (binding rules; words / icons per kind; clones + template untouched;
  stagger order + XP_CLEAR + flush; bottom slot + spring + no overshoot; count-up / gold / punch / wipe / glint; icon
  motion; MaxLines push-out; leave timing oldest first + a new line keeps them; team-ink blot + 4 droplets + sparkle +
  GooFx off + FFA ink; Touch 2 lines + TouchDY + PhoneLayout off + map hidden; CoinOrigin on the number, key following,
  gone → nil; Coins XP: no orange line, coins from the origin, key re-ask, XP timing, pill + balance; Goo style
  unchanged; GameplayHUDNew + Final on the FinalV2 draft: wiring, no binder warning, nothing left; fade trap; shade =
  words incl. TextBounds in CoreGui; Reset / Destroy).
- Hud/FinalCoins 26/0/0, Hud/FinalHud 7/0/0, Hud/GameplayHUDNew 18/0/0 (FinalHud still reads the live FinalV1).
- Extra pre-swap check (execute_luau, not a spec): FinalHud's "steps without a warning" scenario (GameplayScreen +
  GameplayHUDNew, 5 splats with rewards incl. a 3-line splat, special ready, overtime, big map, Touch) on a CloneScreen of
  `Drafts.GameplayHUDScreen_FinalV2`: XPFeed bound (4 lines mid-way), Coins XP + origin wired, 0 binder warnings, 0
  runtime parts after Destroy.
- Seen on screen: the lead's DeviceCheck harness (StarterGui, 10-27) drew the three lines of a splat with their icons,
  shades and the lime blot under the crown, newest at the bottom (capture
  `tool-results/mcp-Roblox_Studio-blob-1793140667580-t3goza.jpg`, not copied here).

## Deviations

1. Text at a whole size (round(21.5 x scale); 22 px at 1080p): Roblox draws a fractional TextSize at the size below
   (21.5 drew like 21), and RichText `<font size>` must be whole (`size="25.4"` showed the raw tags).
2. The number's punch is a whole-size `<font size>` on the number in Text, Shade and Glint alike (identical layout), so
   the words after it shift by up to ~3 px for 0.22 s (the preview's CSS scale doesn't reflow).
3. The icons are single pictures: the Headshot dot pulse and the Assist badge pop are round crops (ImageRectOffset +
   UICorner) of the same picture laid over the drawn dot / badge, shown only while larger than it (the badge goes
   1 → 1.3 → 1 rather than from 0); the headshot spin turns the whole target (its baked shadow turns with it for 0.3 s).
   The crops are keyed to the four uploaded ids; another picture just stamps.
4. The 5th-line push-out fades in 0.15 s (the preview reused its 0.25 s exit).
5. Words start 34 + IconGap = 44 px from a line's left (the template's Words box starts at 44.1).
6. Coins in XP style use the XP timing (0.18 s stagger, 0.42 s after the line) instead of 0.35 / 0.15, and re-ask the
   origin as each coin leaves; `CoinOriginDesign` was added beside the contract's `CoinOrigin` (absolute px) because the
   flying coins live in the Screen's design space (on a non-16:9 screen the feed's drawn box differs from its design
   box, so the point goes through the drawn box).
7. The droplets' spray is dated 0.045 s before the line shows (`XPFeed.SprayLead`), working around the Goo Fx issue
   below.

## Found, not changed (lead's file)

`Final.Goo` Fx: `FxClass.Step` treats `Goo.drop(...) == nil` as dead, and `Goo.drop` returns nil while a droplet's own
start delay (up to 0.025 s x ts) hasn't passed, so a spray followed by a Step at the same `now` loses all its droplets
(measured: 4 sprayed, 0 alive after `Step(now)`, 1 alive after `Step(now + 1/60)`). Final's Points splat (S2) sprays and
steps in the same `stepPoints`, so its 12 droplets never show live. Suggested fix in the drop branch: keep the item alive
and hidden while `t / p.Ts <= p.D.Delay` (only kill it once its hold + fade has passed).

## Live checks owed (after the swap; on screen)

A splat with a headshot and a Dominating splat (three lines 0.18 s apart, gold count-up, punch, glint, ink blot +
droplets, coins leaving each line for the pill), an assist, five quick splats (push-out), the big map, Touch / phone and
console sizes (TouchDY with the touch ability row), a respawn (the show fade must not leave lines invisible), and that
UiScale leaves the clones' text alone.

## Rollback

Template: `Screen.CoinFeed` `Style` = "Goo" (or removed) → Final.XPFeed binds nothing and Final.Coins shows the orange
line again; or the lead's template rollback (FinalV1 has neither). Code: push `before/Final.lua` and `before/Coins.lua`
back, delete `Final.XPFeed` and `Hud/FinalXPFeed.spec` (the two spec edits work with either template).
