# Points feed motion: built (WIP place, 2026-10-11)

Your request, after the plan (`PLAN.md`), the preview and the Claude doc:
> Please make this plan live if needed open up multiple chats/worktrees to speed up the process.

How I read it:
- Build the plan with every recommendation (D1–D9), because no answers were picked in the doc: 1× speed, combo with a
  running total, 0.72× size, the PC spot below the crosshair line, 2.4 s hold, 60 % splash dim, droplets on, extras
  E1 (enemy-ink splash), E2 (dim while zoomed) and E3 (long names cut), and a Classic switch.
- "Worktrees" don't apply: the project isn't a git repository and the code lives in one shared Studio place. The
  parallel work went to helper agents instead: one made the tintable splash art (`art/`), one rewrote the feed tests.
  Studio itself was only touched from this session.

## What it does now

`MatchHud.Screens.CombatTextScreen`, unless `PointsFeed` has the attribute `Motion = "Classic"`:

| Time | What happens |
|---|---|
| 0–0.18 s | The number stamps (×1.6 → ×0.96 → ×1) and flashes yellow. |
| 0–0.24 s | The splash shoots out to the right from behind it, uncovered by a `UIGradient` wipe (`FeedWipe`), never squeezed, and lands with one squash. |
| 0.02–0.22 s | The name decodes, as before. |
| 0.10 s | Droplets in the splash's ink fly off its tip and tail (`InkSplat.Spray` on a `FeedDrops` layer; 6 on High, 4 on Medium, none on Low). |
| 0.10 / 0.145 s | The bonus rows slide in from the left while they decode; their numbers stamp. |
| 0.04–0.64 s | The number counts up to the total, then punches (×1.12). |
| 0.9–1.2 s | The splash dims to 60 %. |
| 2.4 s after the latest event | Rows slide out to the right, bottom first; then the text fades and the splash dries away (≈ 0.26 s). |
| a splat while it shows | The line punches (×1.1), the new name decodes, the number keeps counting to the running total (0.45 s), old rows slide out, new rows slide in, the hold restarts. |
| an assist while it shows | "+3p Assisting" slides in on top, the rows under it move down a slot, the total counts up by 3. |

- **E1:** the splash is drawn in the victim's ink: `KillRow.Ink` (white splash, rbxassetid://92768625920078) tinted
  with `store:InkColor(victim)`, plus the untinted `KillRow.Shine` (rbxassetid://79425599577182). Without an ink
  (previews, specs) the authored orange `Art` shows.
- **E2:** while the weapon in hand is zoomed, the whole feed fades to 35 % (0.12 s).
- **E3:** names longer than 16 letters end in "…".
- **Touch:** the feed uses its `TouchPosition` attribute (today's old spot), because the PC spot would cover the
  grenade button on phones.
- **Reduced motion:** no slides, stamps, squash or droplets; the exit is a 0.12 s fade.
- **Tunables** on `CombatTextScreen`: `FeedTimeScale` (1; 4 = the death screen's ¼ speed), `FeedSplatHold`,
  `FeedDimAt` / `FeedDimFor` / `FeedDim`, `FeedComboCount`, `FeedNameMax`, `FeedZoomAlpha`, `FeedDroplets`.
- **Inspect()** adds `FeedMotion`, `FeedPhase` (In / Combo / Hold / Out / Hidden / Classic), `FeedRunning`, `FeedDim`,
  `FeedInk`, `FeedTinted`, `FeedTouch`, `FeedZoom`, `FeedDroplets`.

## Template (`StarterGui.UI.CombatTextScreen`)

- Backup first: `StarterGui.UI.Drafts.CombatTextScreen_PreMotion`.
- `Screen.PointsFeed`: Size ×0.72 → (0.17925, 0.126); Position → (0.662542, 0.614852) = top-left (1100, 596), 344 × 136
  px at 1080p. Attributes: `TouchPosition` (0.652125, 0.516704) = top-left (1080, 490); `PrevPosition` / `PrevSize`;
  `DX/DY/DW/DH`; `Note`.
- Its 12 UIStrokes: `BaseThickness` 3.8 → 2.7 (`PrevBaseThickness`), so outlines match the smaller text.
- `KillRow.Ink` (z 1) and `KillRow.Shine` (z 2) added (copies of `Art`, hidden); `KillRow.Line.ZIndex` 2 → 3
  (`PrevZIndex`).

## Scripts

Checksums are `(h*31 + byte) mod 2^32`; each "before" matched the live place when pushed.

| Script | Before | After |
|---|---|---|
| `MatchHud.Screens.CombatTextScreen` | 3040823975 | 3535556861, then **3258007675** (review fixes below) |
| `UIController.MatchHud` | 2116194519 | **2390843645** |
| `Tests.Hud.HudScreens.spec` | 1365791926 | **701690968** |

- `MatchHud`: CombatText `OnKill` / `OnAssist` get `store:InkColor(event.VictimId)`; CombatText's `Step` frame gets
  `Device` and `Zoomed` (`viewerZoomed`: `Weapon:GetWeapon():IsZoomed()`).
- Copies: `code/received/` (before), `code/new/` (after), `code/make_new.py` and `code/make_matchhud.py` (how
  after was made from before), `code/push.lua` (guarded push), `code/preview_feed.lua` (Edit-mode frames).

**Review fixes (second push).** The spec helper read the new module against the plan and found:
1. The constructor no longer hid PointsFeed (the splice dropped `feedRoot.Visible = false`), so the template's sample
   line could show before the first splat. Fixed.
2. A combo threw 1 droplet instead of 3 (the "-2 for the tail" applied to every spray). Fixed.
3. With reduced motion, rows waited for their stagger and vanished at the exit. Now they show at once and fade with
   the line. Fixed.
Left as is: droplets sit one ZIndex above the feed (they fly off the splash) and ignore the E2 dim (they live
under 1 s); rows drawn in the bottom slot by BonusRow1 or a copy use the feed's MaxRight 1.2 (x 1513, still clear of
the gun list at x 1563).

## Specs (`Tests/Hud/HudScreens.spec`, CombatTextScreen block only)

- Kept: damage numbers, the splat's coins and count-up, the 2026-10-08 entrance (decode, flash, row stagger).
- Changed: the assist test (an assist while a splat shows is now a row on top, the total adds up); the layout test
  (also Lobby / Emote keys, AmmoSlot, IncomingShot, the crosshair line 960..1440 x 500..580, and the TouchPosition
  spot).
- New: combo, assist push-out, dim, wipe (not squeezed), exit order, E1 ink, E2 zoom, E3 name cut, touch spot, reduced
  motion, Classic rollback. `t.afterEach(UiFx.ResetConfiguration)` keeps a failed test's settings from leaking.

## Checks

- **Hud group:** 217 passed, 0 failed, 3 skipped (before the spec change: 205 / 1 failed = the old assist test, as
  expected).
- **Full suite:** 4424 passed, 3 failed, 92 skipped (349 s; Studio in the background). The failures:
  `Maps/TidewaterPlaza` "TestingMap validates without errors" (23 map errors, failing since 2026-10-09);
  `Foundation/Schema` (a timing check) and `Hud/DeathFlow` (the respawn swap), both load flakes: run alone they pass
  (36 / 0 and 25 / 0).
- **Edit-mode frames** (`code/preview_feed.lua`, the live module on copies of the live templates, stepped clock, the
  victim's ink blue): `captures/edit_0.07s_shooting.jpg`, `edit_0.70s_all_in.jpg`, `edit_1.10s_combo.jpg`.
- **Smoke run** of the module on a template copy: kill → dim 0.60 at 1.2 s → combo (8 → 13, name cut with "…") →
  assist row (16) → exit, hidden 2.66 s after the assist.
- **Playtest** (bot round, TeamDeathmatch on TestingMap; a temporary server Script credited the player with a
  headshot splat, a splat 1.3 s later and an assist): the live feed bound, ran on the real events (it ended on the
  second victim's name, with its FeedDrops layer and FeedRow3/4) and hid itself. A per-frame log and a frozen
  capture failed because Studio was in the background (1–6 fps). **Owed: a look in a round with Studio in front.**
  The playtest wrote XP to the Studio test profile only.

## Roll back

- **Motion only:** set `StarterGui.UI.CombatTextScreen.Screen.PointsFeed` attribute `Motion = "Classic"`.
- **Layout:** set PointsFeed `Position` / `Size` back to `PrevPosition` / `PrevSize`, strokes' `BaseThickness` back to
  3.8, Line `ZIndex` 2, delete `Ink` / `Shine`; or swap in `Drafts.CombatTextScreen_PreMotion` (rename both).
- **Code:** push `code/received/` copies back, but only if the live checksums still match the "After" column.

## Later changes by other sessions

- **2026-10-11, "Gameplay HUD redesign" session:** `MatchHud` 2390843645 → 3499228147 (checked here: the three
  points-feed hooks are intact: OnKill / OnAssist pass `store:InkColor(event.VictimId)`, CombatText's Step frame passes
  Device + `viewerZoomed(self)`); `HudScreens.spec` 701690968 → 181396188 (only its two kill-feed tests; this
  CombatTextScreen block untouched). `code/new/` is now stale for those two files: re-pull before any edit or rollback.
- **2026-10-11, the HUD redesign went LIVE** (`GameplayHUDScreen` = the redesign, old one in
  `Drafts.GameplayHUDScreen_PreRedesign`; GameplayScreen 736989354, MatchHud 3499228147, HudScreens.spec 1274958630).
  Re-checked here: none of the new template's 202 drawn parts overlaps the feed or a long name's reach (feed 1099..1443
  x 596..732), and every CombatTextScreen test passes. One `Hud/HudScreens` test outside the feed failed once (the gun
  inspect key-cap bump, line 296). The redesign session traced it to a frame-rate sampling flake: the test samples a 0.19 s tween bump with task.wait() while Studio was starting a playtest; SetInspecting is unchanged and it passed in their three Hud runs (273 / 0). The redesign session saw
  the feed in its bot-round playtest under the crosshair line, with nothing off.
- **2026-10-11, user request to the HUD redesign session: the feed moved "up to the middle and to the right more"**
  (template only): PointsFeed top-left **(1290, 472)**, 1290..1634 x 472..608, same 0.72x; `PrevPositionBelowLine` =
  this plan's (1100, 596); `TouchPosition` unchanged. HudScreens.spec 1851053822 (its crosshair-line band now ends at
  x 1280, citing the user). Re-checked here against the live HUD: a full-width kill line reaches x 1702, 14 px short of
  the key column's visible text (Settings starts at x 1716; the label boxes reach further left but are empty there);
  the bonus rows' real words end near x 1520, left of the gun-list plate (x 1672). UX at this spot: 2.3 % of the screen,
  about 25 % of the crosshair line right of the crosshair (today 75 %, the plan's spot 0 %), 2.2 % of the centre 40 % box
  (today 13.7 %, the plan's spot 9.1 %), 330 px right of the crosshair.
