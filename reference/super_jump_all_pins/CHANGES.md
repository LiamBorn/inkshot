# Super Jump map: a pin for every teammate (WIP place, 2026-10-11)

User request: "While in map mode to super jump u only see 4 jumping ways like if there is multiple bots like 10 vs 10
u should see them all". Their screenshot (TestingMap, Capture the Flag, 10 v 10) showed 3 teammate pins
(keys 1-3) and Base (key 4), while the team had 9 teammates.

## Root cause

The cap was client-only, in four places:

1. `MapController.TargetPins`: `MAX_TEAMMATES = 3`. `teammates()` cut the sorted list to 3; Base was pin 4.
2. `MapController.MapView`: the diorama markers and the classic pins were built once, for indices 1..4 (`BaseIndex`).
3. `Shared.Config.InputConfig`: only `SuperJump1..SuperJump4` existed (keys 1-4, d-pad).
4. `MatchHud.Screens.StageMapScreen.barSegments`: `math.clamp(mates, 0, 3)` key caps.

The server has no cap. `SuperJumpModel.Submit` / `CheckTeammate` accept any living, trusted teammate by combatant id
(players and bots), and the request carries the id, not a pin index. No server change was needed.

## What it does now

- **Every teammate is a pin** (players and bots), in combatant-id order (stable through the match). Enemies are still
  never pins.
- **Keys:**
  - keyboard: teammates 1-9 on keys 1-9, Base on **0** (it was 4; 4 is now teammate 4);
  - gamepad: the d-pad keeps teammates 1-3 (left / up / right) and Base (down); everyone else via right stick + A;
  - touch: tap any pin.
  Teammates past 9 (bigger lobbies) have no key cap and are picked by click / A / tap.
- **Crowds stay readable** (new pure `MapController.PinSpread`):
  - with many pins the markers shrink a little (`MapView.crowdScale`: 1 up to 5 pins, 0.85 at 10 or more);
  - a marker whose box would cover one placed before it (Base first, then by key) moves to the cheapest free slot:
    sideways first, then rows above, below only near the top of the screen; never off screen while a slot on screen
    is free;
  - last frame's slot is kept while free (no flip-flopping), and a marker goes home when its own spot frees up;
  - each moved marker eases there (rate 14/s) and draws a thin leader line plus a ground dot down to its real spot;
  - the cursor grabs a marker where it is drawn; the preview arc still ends on the real ground point.
  - Ten markers on one spot (a 10 v 10 team at its base) become two rows of five above it
    (`preview_crowd_10v10.jpg`).
- **Key bar** (`preview_keybar.jpg`):
  - keyboard: `[1] [2] [3] Super Jump to a teammate [0] Base · Point + click a pin · [M] Release`;
  - four or more teammates: one cap names the range, `[1-9] Super Jump to a teammate [0] Base · ...`, capped at 9;
  - splatted: `[1-7] Plan your Super Jump for the respawn · ...`;
  - gamepad: `[←] [↑] [→] Super Jump to a teammate [↓] Base · Right stick + [A] to pick · [VIEW] Release`;
  - touch: unchanged.

- **A splatted teammate's pin** counts down to the record's `RespawnAt`, as before. Since the 2026-10-11 respawn-grace
  change (bug #2, another session) that is the automatic respawn: ready + 5 s for players, equal to ready for bots.
  A player may come back sooner with RESPAWN NOW (from `RespawnReadyAt`). This was kept on purpose: it is the one time
  that is certain. Switching to the ready time would be a one-line change in `TargetPins.build` (`record.RespawnAt`).
- **Shared with another session:** the respawn-grace session edited `StageMapScreen` (its splatted Description line,
  `splattedLine` / `autoRespawnLine`) before my edit. My hunks were applied on top of its version, and both are in the
  live source (checked by checksum during their playtest). Its run saw HudScreens / SuperJump/Map failures on
  `[1-7] ... [0] Base`, from the minutes between my code edit and my spec edits. Both specs pass now.

## What changed

Studio checksums use `h = (h*31 + byte) % 2^32` over the whole source.

| Script | What | Checksum after (before) |
| --- | --- | --- |
| `Controllers.MapController.TargetPins` | no cap; Base = pin 0 (`BaseIndex`); `KeyedTeammates = 9`; `actionOf(index)` | 1515522222 (2966396383) |
| `Controllers.MapController.PinSpread` | **new** pure module: crowd slots | 1820896258 (new) |
| `Controllers.MapController.MapView` | markers and classic pins built on demand per pin index from an unparented copy of Marker1; `crowdScale`; PinSpread placement, easing, leader line + ground dot (`Marker<N>Leader` / `Marker<N>Ground`); base marker `MarkerBase`, classic `PinBase`; YOU index -1; key caps from KeyText ("" hides); arc ends on the ground point; `IsDiorama` = prototype set | 2937604358 (4238879287) |
| `Controllers.MapController` | `pinKeys` for 0..9 ("" where the device has no binding); cursor snaps over every pin; KeyText always passed; legacy flat hint `[1-N] ... [0] Base`; header docs | 1833370387 (3897654914) |
| `Controllers.MapController.TestHooks` | doc: `Select` takes 1, 2, 3 ... or 0 (Base) | 3332573854 (3570612311) |
| `UIController.MatchHud.Screens.StageMapScreen` | `barSegments`: up to 9 keyed teammates, a range cap from 4 (`KEY_RANGE_FROM`), keys a device lacks are dropped, Base = `SuperJump0`; `barKeyOf` clamp 9; header | 2740261560 (1495884248, which already held another session's 2026-10-11 respawn-grace edit) |
| `Shared.Config.InputConfig` | `SuperJump4` loses D-pad down; new `SuperJump5..9` (keys 5-9, no pad button) and `SuperJump0` (key 0 + D-pad down, index 0); docs | 1788024149 (3601041432) |
| `Shared.Config.TouchConfig` | `MapUiActions` lists SuperJump1..9 and SuperJump0 | 1857661474 (89040512) |
| `Controllers.InputController` | header docs only | 257291830 (924010753) |
| `Controllers.InputController.InputBindings` | type comment only | 3603072989 (4290658299) |
| `Tests.CrossPlatform.Glyphs.spec` | keyboard-only Super Jump targets name no pad glyph (`Text` ""); expects SuperJump9 "9", SuperJump0 "0" / "DOWN" | 1578202105 (3621651765) |
| `Tests.CrossPlatform.Coverage.spec` | keyboard-only targets (SuperJump4..9 only) exempt from the pad binding rule; new test: the d-pad keeps 1-3 + Base; those targets are produced from their keys on the held map | 3702742051 (3677611943) |
| `Tests.InputCamera.InputProcessor.spec` | action list + SuperJump5..9, SuperJump0; D-pad down on the map = `+SuperJump0` | 1491811431 (869414252) |
| `Tests.Weapons.InspectGate.spec` | D-pad down = `{ SuperJump0, Inspect }`; `+SuperJump0` on the held map | 2412652427 (4213519488) |
| `Tests.SuperJump.Map.MapHelpers.spec` | TargetPins: all teammates, Base pin 0; new 10 v 10 / 13 v 13 test (keys, `actionOf`, no enemies) | 1379929079 (1695482568) |
| `Tests.SuperJump.Map.MapDiorama.spec` | marker test with Base pin 0 (`MarkerBase`, key "0"); new crowd test (10 markers on one spot: none overlap, Base stays, leaders; 12 spread teammates ease home; no cap past 9 or for pad-less keys; a leaving pin hides); bar tests (`[1-9]`, `[0] Base`, pad unchanged) | 155431789 (1538775533) |
| `Tests.SuperJump.Map.PinSpread.spec` | **new** (6 tests) | 2143418098 (new) |
| `Tests.Hud.HudScreens.spec` | StageMapScreen bar for 7 teammates: `[1-7] ... [0] Base`, 9 segments; splatted `[1-7] Plan ...` | 182718669 (1602233663, which already held another session's edits) |

- Exact copies: `before/` (pulled at the start; `UIController.MatchHud.Screens.StageMapScreen.live1.lua` is the live
  source right before my edit) and `after/`.
- `diffs/<file>.diff` is before → after. The HudScreens diff also shows another session's edits made in between; mine
  are only the two bar hunks.

## Specs (Edit mode, filtered)

| Filter | Result |
| --- | --- |
| SuperJump | 102 passed, 0 failed, 2 skipped (skips unchanged) |
| SuperJump/Map | 51 / 0 / 0 (PinSpread 6, MapDiorama 11, MapHelpers, MapHint, TurfRaster, JumpMarkers) |
| CrossPlatform | 83 / 0 / 0 |
| InputCamera | 121 / 0 / 0 |
| Weapons/InspectGate | 22 / 0 / 0 |
| Hud/HudScreens | 39 / 0 / 0 |
| Hud/DeathFlow | 25 / 0 / 0 |
| Hud/Leaderboard | 12 / 0 / 0 |
| Hud/HudData | 12 / 0 / 0 |
| UIKit/UiScreens | 15 / 0 / 0 |

The MapDiorama crowd test has two real-time 0.3 s waits; its easing step clamps dt to 0.25 s, so it does not depend
on Studio drawing.

## Rollback

1. Delete `MapController.PinSpread` and `Tests.SuperJump.Map.PinSpread.spec`, then revert MapView at the same time:
   it requires PinSpread.
2. For each script in the table, reverse my hunks on the live source. `diffs/` holds them; `patch -R` a fresh pull
   locally, then push with exact-string edits. Only overwrite from a `before/` copy if the live checksum still equals
   the "after" value above (nobody else edited it since).
3. Revert InputConfig together with its specs (Glyphs, Coverage, InputProcessor, InspectGate) and TouchConfig: the
   specs pin the action list.

## Re-apply after an InkSync / Rojo overwrite

1. Serve this folder: `python3 server.py` (port 8873; GET serves files, POST saves to `before/` or `after_` → `after/`).
2. Recreate `MapController.PinSpread` (ModuleScript) from `after/MapController.PinSpread.lua`.
3. Create the spec with multi_edit under a plain name, push `after/spec_SuperJump.Map.PinSpread.lua`, and rename it
   `PinSpread.spec`.
4. Re-apply the other hunks from `diffs/` with exact-string edits. multi_edit can't address names with a dot
   (`X.spec`): rename the spec to a plain name, edit it, and rename it back.

## Preview

`preview_pins.lua`: an Edit-mode preview of the real MapView with Marker1 in a non-Archivable `StarterGui.SJPinsPreview`
(Base + 6 teammates on the pad, 3 elsewhere; one splatted, one hovered). Run it, `screen_capture`, then delete the folder.
