# FinalV5 piece D: damage numbers, Look "Video" (2026-11-18)

Contract: `reference/gameplay_ui_build/CONTRACT.md` piece D. Plan: `reference/gameplay_ui_plan/PLAN.md` round 3 point 3, M20,
D26–D28 (all ★ chosen). Owner of `MatchHud.Screens.CombatTextScreen` for this build.

## What changed

`StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.CombatTextScreen` gets a fourth damage
number look, **"Video"** (the user's reference video, 2:01.4–2:35):

- **One running total per enemy, in Luckiest Guy**, written at once on every hit. Upright, never stacked, no shards.
- **Where and how big:** the live Pop spot and world size, read from `CombatTextScreen.Pop` (one source for both looks):
  `Pop.Place` "Shoulder" (the user's 11-07 pick: the digits' bottom-left corner 0.1 stud over the enemy's screen-right
  shoulder, 0.6 stud out), `DigitStuds` 1.5, `MinDigit` 30 / `MaxDigit` 74 px at 1080p. It follows the enemy
  (`SetLocate`) and is drawn over walls like Pop.
- **Colour = the latest hit** (`CombatTextScreen.Video.Body` / `.Head`):

  | Hit | Fill (light → aged) | Edge (lower-left) | Outline |
  |---|---|---|---|
  | Body | `#FFDCEB` → `#F25A8A` | `#D8336A` | `#3A1519` |
  | Headshot | `#FFF8E0` → `#F7E07A` | `#E8B83A` | `#3A2A14` |

  The fill is a UIGradient (`Rotation` 135 = the plan's CSS 225deg: keypoint 0 at the top-right, 1 at the lower-left;
  keypoints fill / fill at 0.42 / edge, as the plan's preview draws it). The outline is a UIStroke on a second label with
  invisible text behind the fill label (a stroke on the fill's own label takes the fill's gradient: measured below), Round
  joins, `StrokePerDigit` 0.08 of the digits' height (3 px on a 38 px number; the video's outline is 0.065–0.08).
- **A hit:** x1 → x1.25 in 0.03 s (Quad Out) and back to x1 in 0.12 s (Quad Out), about the digits' bottom-left corner
  (the corner stays on the shoulder spot); the fill is white for 0.05 s, then back in 0.08 s (Quad Out); the edge takes
  60 % of the flash (the plan's `white * 0.6`).
- **No new hit:** from +0.15 s it settles to x0.65 (0.25 s Quad Out); from +0.12 s the fill ages light → aged (0.35 s
  Linear). The next hit snaps it back to x1 and pops it (the video: 123.683 small deep "84" → 123.717 big white "108").
- **Life:** holds 1.5 s after the latest hit, then fades in 0.2 s (Quad Out), no rise. A hit while it fades adds on and
  brings it back.
- **A splat:** pinned where the enemy fell (the live rule), keeps its hit colour: no red (D27). The enemy's next life gets
  a new number.
- **Merge window:** hits on one enemy within `Pop.MergeWindow` (0.06 s, a shotgun's pellets) are one hit: one pop timed
  from the first pellet, cream if any pellet was a headshot.
- **Reduced motion** (only if `UiFx` honours it again; it is ignored game-wide since 10-12): no pop or settle, the
  colours unchanged.
- `Inspect()` adds `VideoNumbers` (per number: Total, Text, Kind, Scale, Digit, White, Age, Alpha, Fill, Edge, Outline,
  Killed, Pinned) and `HudVersion`; `Numbers` reads `"<total>:VideoBody"` / `"VideoHead"`; `Stacked` is false on Video.
- `Destroy()` removes the VideoHit template and its copies (RUNTIME-marked like PopHit).
- Its spot is set in whole pixels, rounded (`math.round`; a plain `UDim2.fromOffset` truncates, up to 1 px off).
- **Pop, Ink and Classic behave exactly as before.** Their step functions and OnHit branches are untouched. The Video
  code is separate: `videoTemplate`, `setVideoText`, `stepVideoNumber`, `hudVersion` and the Video branch of `OnHit`.
  `takeNumber` / `newNumber` only gained a third pool; `Inspect` gained the Video fields. `Hud/HudScreens` passes
  unchanged.

### The switch (chosen: automatic, with the attribute as an override)

`lookOf` picks **Video by itself while the `GameplayHUDScreen` beside this screen has `Version` "FinalV5"**
(`CombatTextScreen.VideoHuds`). Both screens are UiScreens' copies in `PlayerGui`, so this follows the live HUD: the
lead's `swap.lua` turns Video on and `rollback.lua` (FinalV4) turns Pop back on, **with no attribute to set at the swap**.
Overrides on the template's `Screen.DamageNumbers`:

| Attribute | Value | Effect |
|---|---|---|
| `Look` | `"Pop"` (unchanged template value) or none | automatic: Video beside FinalV5, Pop otherwise |
| `Look` | `"Video"` | Video beside any HUD |
| `Look` | `"Ink"` / `"Classic"` | the older looks, as before |
| `AutoVideo` | `true` (set in the template) | allows the automatic switch (absent = true) |
| `AutoVideo` | `false` | Pop stays on FinalV5 too: the rollback of the numbers alone |

A spec's detached copy (no HUD beside it) stays Pop, so `Hud/HudScreens`' Pop cases keep passing after the swap.

## Luckiest Guy measured (the world size stays right)

Edit capture `captures/measure_font_stroke_gradient.jpg` (labels at TextSize 100, a 100-px white bar for scale):

- FredokaOne digits 61–62 px (the live `Pop.DigitRatio` 0.63, row extent 0.623–0.630: the method holds).
- **LuckiestGuy digits 71–75 px a digit** (median 72), the row from 4.4 px above the line's top to 71.6 px below it.
  The font file agrees exactly with Roblox using the **hhea** line (ascender 1440 + descender 608 = 2048 = 1 em): digits
  0.70–0.75 em, top at −0.042, baseline at 0.703 (`code/fontmetrics.py`). So `Video.DigitRatio` = **0.73** (a 2–3 digit
  total spans 0.72–0.75 with the bouncy baseline) and `DigitBottom` = 0.71 (where the digits' bottom sits below the line's
  top). The number is placed by that bottom-left corner.
- Same capture: **UIScale does scale UIStroke thickness** (a 12-px stroke under UIScale 0.5 = a 6-px stroke at TextSize
  50), so the outline's thickness is set once at TextSize 100; **a TextLabel's UIGradient also tints its own UIStroke**
  (a white stroke came out green), hence the separate outline label; **UIGradient Rotation 135 puts keypoint 0 at the
  top-right** and the gradient spans the label's box (so the label box hugs the digits).

## Video re-check (the user asked: "re look at the video")

Frame sheets `dmg11_A`, `B`, `Bend`, `Bfade`, `C`, `Cend`, `Cfade`, `kill`, `killfade` and `dmgcol/_all.png`:

- One running total per enemy (24 → 84 → 108 → 132; 48 → 72 → 96 → 108 → 120 → … → 168): ✓ (+12 body pink, +24 head
  cream).
- The colour follows the latest hit: 96 (cream, headshots) → 108 (pink, a body hit) at 151.90: ✓.
- Each hit: the new total at once, one frame later big and white (121.463 → 121.497; 123.483 → 123.517), back to its
  colour by the 3rd frame: ✓ (x1.25 at 0.03 s, white 0.05 + 0.08 s).
- No new hit: it shrinks to about two thirds and deepens (123.55 → 123.683 "84"; 124.117 → 124.25 "132"): ✓ (x0.65 from
  0.15 s, aged from 0.12 s).
- Life: "132" (last hit 123.95) is still on screen at 125.40 (1.45 s) and gone by 125.50, though the camera is turning
  away then: consistent with the plan's hold 1.5 s + fade 0.2 s.
- The splat (190.6–192.0): the last total stays where the enemy fell, small, in its hit colour (cream "180"), no red: ✓.
- Placement: the video's numbers float above-right of the head, about 1–2 heads higher than our spot just above the
  shoulder. We keep the live Pop spot (the contract: "the live Pop placement"; the user's 11-07 pick). `Pop.Place =
  "AboveRight"` moves both looks to the higher spot (one switch), if the lead / user wants the video's height.

Comparison sheet: `captures/compare_video_vs_draft.jpg` (top: the video's crops; bottom: ours in Edit, five states).

## Bytes / checksums ((h*31+byte) mod 2^32 over .Source)

| Script | Before | After |
|---|---|---|
| `MatchHud.Screens.CombatTextScreen` | 102156 / 1293118163 | **119355 / 934681085** |
| `ServerStorage.Tests.Hud.FinalV5Damage.spec` (new) | — | **27922 / 445612452** |

- Copies: `before/CombatTextScreen.lua`, `after/CombatTextScreen.lua`, `after/FinalV5Damage.spec.lua` (all match the
  Studio checksums above).
- The 28 hunks (exact `multi_edit` strings, one call) come from `code/make_after.py`, which writes `code/hunks.json` (what
  was pushed) and `code/hunks_dry.lua` (the same hunks as Lua strings; `code/dry_apply.lua` applies them to the live Source).
- **Dry run before the push:** the hunks were applied in Studio to the live Source as a draft kept in `_G`, through a
  FreshRequire-style loader that compiles the draft in place of the module. Result: the same bytes and checksum as the
  local after file; it compiled; the smoke test passed; `Hud/HudScreens` passed 37 / 0; the new spec passed 11 / 0, run
  from a scratch root (`code/dry_run_spec.lua`). The scratch root was removed afterwards.
- **Push:**
  - The live script equals the draft byte for byte (119355 / 934681085) and compiles.
  - **The dry run caught one real slip.** `UDim2.fromOffset` truncates to whole pixels, which put the digits' corner up
    to 1.2 px off its spot. The Video number now rounds its offsets (`math.round`, ±0.5 px). The spec allows 0.75 px for
    whole-pixel rounding.
- **The spec:**
  - Created through `multi_edit` as `Tests.Hud.FinalV5DamageSpec` (27373 / 4020794879).
  - Fixed with 3 exact hunks (`code/spec_fix.json`, whole-pixel tolerances), then renamed `FinalV5Damage.spec` in
    `execute_luau` (Archivable).

## Template

`code/template_damage.lua` (idempotent, run in Edit) adds to `StarterGui.UI.CombatTextScreen.Screen.DamageNumbers`:
- `AutoVideo = true`;
- `VideoNote` (552 characters: the switch explained).

`Look` stays "Pop". No new parts: VideoHit is built in code at the first Video number (like PopHit), so the template's
DamageNumbers still holds only UIAspectRatioConstraint, RedHit, GoldHit, WhiteHit, InkHit and Spike.

## Specs (filtered only, Edit, live code after the push)

| Filter | Result |
|---|---|
| `Hud/FinalV5Damage` (new) | 11 passed, 0 failed, 0 skipped |
| `Hud/HudScreens` (the Pop / Ink / Classic damage-number cases) | 37 / 0 / 0 |
| `Audit/Hud/Teardown` (CombatTextScreen bound twice + Destroy) | 9 / 0 / 0 |
| `Hud/HudRedesignCallouts` (CombatTextScreen's points-feed switch) | 8 / 0 / 0 |
| `Hud/DeathFlow` (CombatTextScreen hidden while splatted) | 25 / 0 / 0 |
| `UIKit/UiScreens` (screen order) | 16 / 0 / 0 |

`Hud/FinalV5Damage` cases:
1. **The switch:**
   - Video beside a FinalV5 HUD with nothing set.
   - `AutoVideo = false` keeps Pop; Ink / Classic stay explicit.
   - The HUD back to FinalV4 gives Pop.
   - `Look = "Video"` forces Video; alone gives Pop.
2. **One running total in Luckiest Guy:** written at once; upright; no shards; another enemy gets its own number;
   blocked and zero hits show nothing; the text's line box is the frame.
3. **Colour by the latest hit:** exact fills, aged fills, edges and outlines; gradient Rotation 135 with keypoints at 0,
   0.42 and 1; body → head → body.
4. **The pop:**
   - x1, 1.1875 at 0.015 s, 1.25 at 0.03 s, 1.0625 at 0.09 s, x1 at 0.15 s.
   - The white flash: 1 to 0.05 s, 0.25 at 0.09 s, 0 at 0.13 s; the edge flash.
   - The corner stays on the spot.
   - Reduced motion: no pop.
5. **The settle:** 0.7375 at 0.275 s, 0.65 at 0.4 s; age 0 at 0.12 s, 0.5 at 0.295 s, 1 at 0.47 s; a new hit snaps it
   back.
6. **Life:**
   - Held to 1.5 s; at mid-fade the transparency is 0.75 (Quad Out) on the text and the stroke; no rise; gone after
     0.2 s.
   - A hit during the fade adds on; after it is gone, a hit starts over.
7. **The splat:**
   - Follows the enemy, then is pinned.
   - Keeps its colour: a headshot splat ages to `#F7E07A`, a body splat to `#F25A8A`; never red.
   - The enemy's next life gets a new number; the pinned one holds 1.5 s.
8. **Merge window:** 5 pellets in 0.04 s with one headshot give one "40" cream number, its pop timed from the first
   pellet; the next blast pops again.
9. **World size:**
   - Pop's DigitStuds 1.5 / MinDigit 30 / MaxDigit 74 through LG's 0.73.
   - Close = 74, far = 30, mid world-sized.
   - The UIScale settled x0.65; the corner on the shoulder spot; the stroke 5.84 at TextSize 100.
   - The camera is levelled during the case and restored afterwards.
10. **Beside FinalV4, Pop is unchanged:** FredokaOne, stacked, tilt −8, red elimination, no VideoHit.
11. **`Destroy`** removes VideoHit and its copies.

## Edit previews / captures (`captures/`)

- `measure_font_stroke_gradient.jpg`: the font / UIScale / gradient measurement.
- `preview_draft_five_states.jpg`: the draft (identical to the live code except the rounding) on a far stage, with a
  FinalV5 HUD beside it and five states:
  - 24 at its peak (white);
  - 108 with the flash fading;
  - 120 settled + aged (pink);
  - 132 headshot (cream);
  - 168 headshot splat settled (yellow, pinned).
- `compare_video_vs_draft.jpg`: the video's crops over ours.
- Another helper's preview panel (`_CrosshairC_GradTest`, DisplayOrder 1000) was covering the top half of the
  viewport, so the stage was framed low. Every copy I made (stage, ScreenGuis, scratch spec root, `_G` state, DevTools
  attributes) is removed, and the Edit camera is restored to (0, 60, 90).
- A last capture with the live module (one number's life at t = 0 / 0.03 / 0.09 / 0.27 / 1.0 s) could not be taken:
  **the Mac's screen locked** (loginwindow in front, RenderStepped 0). Its state readout matched the plan: scale
  1 / 1.25 / 1.063 / 0.745 / 0.65, white 1 / 1 / 0.25 / 0 / 0, fill ffffff / ffffff / ffe5f0 / f9a4c1 / f25a8a. The
  preview was removed.

## Owed

- **At the swap (lead):** nothing to set. Video comes on with the FinalV5 HUD and goes with `rollback.lua`. To roll back
  the numbers alone, set `DamageNumbers.AutoVideo = false` on `StarterGui.UI.CombatTextScreen.Screen.DamageNumbers`.
- **Live checks (lead):** in a FinalV5 match:
  - body hits show pink, headshots cream → yellow;
  - each hit pops with a white flash, then the number shrinks and deepens;
  - it holds about 1.5 s, then fades;
  - a splat leaves its total where the enemy fell, in its hit colour;
  - a shotgun blast is one pop;
  - the numbers read well at 30–74 px on PC / phone (the world size is Pop's).
  - Before the swap, `Look = "Video"` on the PlayerGui copy's DamageNumbers shows it beside FinalV4.
- **Placement call (user / lead):** the video's numbers float higher (above-right of the head) than the live Pop spot
  (just over the shoulder, the user's 11-07 pick, kept as the contract asks). `CombatTextScreen.Pop.Place = "AboveRight"`
  moves both looks there, if wanted.
- **D29, not done here:** the CombatTextScreen template's other labels (the WhiteHit / GoldHit / RedHit / InkHit
  rollback templates and the PointsFeed rows) stay FredokaOne. They never show on V5: the "+5p" feed is off on the
  GameplayHUDNew layout (both V4 and V5 have `Layout = "GameplayHUDNew"`), and Classic / Ink are rollbacks. Say so if
  they should change too.
