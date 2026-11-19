# Aim assist that works (console / mobile only) + Studio-only first person (2026-10-11)

## The requests

> Bug #7: "Same as in the setting the Aim Assist to be actuallly working if u got on So it helps u aim while u aimed and
> u are close to a enemy with ur target to slowly follow so it aims better but not too op and OFC this is only for
> console and Mobile Players. PC -users cannot use this. So it shouldnt appear at all."

> Bug #8: "The setting 1st Person or 3rd Person should only be visible while in Studio but Not inside the game."

## What was wrong (bug #7)

Measured with the real `AimSolver` in a pure 60 Hz simulation of `CameraController.applyLook` (third-person boom 18,
pivot 7.4, target 30 studs out, gamepad strength 1, setting on):

| case (before) | result |
|---|---|
| still enemy 2.8 deg off the crosshair, no stick | picked all 121 frames, **0.00 deg of help in 2 s** |
| enemy strafing 16 studs/s, no stick | pick lost after 13 frames, 0.00 deg followed |
| same, tiny stick input | 0.83 deg followed in 0.5 s |
| stick sweeping past a still enemy | slowed only |

Root causes:
1. **No pull at all.** The assist was friction (slower look near a target) plus tracking (a share of the target's
   angular motion). With a still enemy, or with no stick input, it did literally nothing. Friction alone just feels
   like sluggish aim, so it read as "not working".
2. **Tracking was measured from the camera.** A third-person camera orbits its pivot, so the player's own turn
   moved the target's direction as seen from the lens (about 0.375x the turn at 30 studs). Tracking then added 42 %
   of that, about +16 % of the player's own turn, which partly undid the friction.
3. Tracking engaged on any look, any move or fire, with no "aimed" rule.
4. Spawn-protected enemies were still targets (`AimTargets` hard-coded `Protected = false`, although CharacterService
   replicates `SpawnProtected` since then).

These were fine: the device gate (KeyboardMouse strength was 0 through config), the AimAssist setting value
(default true), bots as targets (`AimTargets` reads `Workspace.BotCharacters` via the CombatantId attribute), and
the first-person / zoom camera paths (assist ran in both, just with no pull).

## What changed

### Aim assist (CameraController + AimSolver + CameraConfig.AimAssist)
- **Who:** `AimSolver.deviceStrength(device, enabled)`: Gamepad 1, Touch 0.8, everything else 0, even with the saved
  setting on. `KeyboardMouseStrength` is removed from the config. The device is `InputController:GetDevice()`.
  In Studio only, `CameraController:SetAimAssistDevice("Gamepad" | "Touch" | nil)` can override it for playtests;
  it is ignored in live games.
- **When ("aimed"):** `AimSolver.isAimed` with `CameraConfig.AimAssist.Aimed`:
  - Gamepad: zoom on (L3 toggle; the camera's "Zoom" look scale that WeaponController sets while aiming down the
    sights), OR fire held (RT), OR the right stick steering (look input faster than `SteerMinSpeed` 3 deg/s, plus
    `SteerGrace` 0.25 s).
  - Touch: zoom on (ZOOM button) OR FIRE held (FIRE is hold-and-drag). A plain look drag does not count, so swiping
    the camera around stays free.
  - Mouse and keyboard: never.
  Not aimed means no pick, no friction, no tracking and no pull, and the memory is reset.
- **What:** friction (unchanged, `FrictionMin` 0.58) + tracking (unchanged share 0.42, now only while aimed) + the
  new `AimSolver.magnetism`:
  - an exponential pull toward the target's aim point at `MagnetRate` 3/s x strength x closeness, so it is weak at
    the cone edge;
  - vertical error pulled at `MagnetPitchScale` 0.5;
  - capped at `MagnetMaxSpeed` 10 deg/s x strength;
  - no pull within `MagnetDeadZone` 0.4 studs of the body axis, so it never locks onto the centre;
  - ramps in over `MagnetRampTime` 0.2 s on a new target;
  - `MagnetAgainst` 0: no pull at all while the player steers away from the target.
  Target picking is unchanged: the camera cone (about one body wide) within min(128, range x 1.15 + 8) studs, line
  of sight, not submerged, and (new) not spawn-protected.
- **Aim-origin angles:** picks now carry `AimYaw` / `AimPitch` / `Distance` measured from `aimStart`. That is the
  point on the view ray level with the player, and it stays put while the camera orbits. The pull and the tracking
  use these angles, so in third person, first person and zoom the yaw/pitch they add is exactly what puts the
  crosshair on the body. Turning the camera is no longer read as target motion.
- **Server accuracy and zoom accuracy are untouched** (the change is client camera look only).

After (same simulation; also pinned by `InputCamera/AimSolver.spec`):

| case (after) | result |
|---|---|
| mouse and keyboard, zoom + fire | nothing (0 picks) |
| pad, nothing held | nothing |
| pad zoom, still enemy about 5 deg off, 3rd / 1st person | on the body after about 0.45 s, max pull 5.5-5.9 deg/s |
| touch FIRE, same | on the body after about 0.58 s |
| touch drag only | nothing |
| pad zoom, stick at 70 % of a walking enemy's speed | on the body 100 % of frames (40 % without the assist) |
| pad zoom, walking enemy, no stick | escapes (24 % on the body): not a lock |
| stick sweeping 1.5 rad/s past an enemy | passes over it (16 %), no hold |

`CameraController:GetDebugState().AimAssist` = { Device, Override, Strength, Aimed, Target, PullYaw, PullPitch
(deg/s), Range }.

### Settings visibility (both panels)
- `SettingsLayout` rows can be hidden, not just marked:
  - `HideOnOtherDevices`: Aim assist, Devices Gamepad / Touch. The hint is now "While you aim, your aim slowly
    follows a nearby enemy".
  - `StudioOnly`: Camera view, = `CameraConfig.FirstPerson.StudioOnly`. The hint now ends "(Studio testing only)".
  - `SettingsLayout.isRowShown(row, device, studio?)` / `shownRows`. `studio` nil = `RunService:IsStudio()`; the
    screens pass `App.Studio`.
- `SettingsDesigner` (the live Figma panel):
  - Each tab's shown rows take the Row1..Row4 slots in order, so there is no blank slot.
  - `DeviceChanged` re-runs `selectTab`, so while the panel is open the Aim assist row appears or disappears as the
    device switches and the list re-flows. Focus on a row that just hid moves to the first row.
  - A tab with no rows for the device hides, and Q / E / LB / RB skip it. With today's layout no tab empties:
    Controls keeps three rows on the mouse, Camera keeps two outside Studio.
  - RESET only resets the shown rows.
- `SettingsClassic` (fallback): the same rules. Its UIListLayout closes the gaps.
- `SettingsBinding.ResetGroup(groupId, shown?)` takes an optional row filter (additive).

### First person is Studio-only (bug #8)
- `CameraConfig.FirstPerson.StudioOnly = true`.
- `FirstPerson.allowedView(view, studio)` returns "Third" outside Studio. CameraController's only CameraView read
  goes through it (`IS_STUDIO = RunService:IsStudio()`), so a profile with "First" saved plays third person live.
  The saved value is not wiped, so Studio testing keeps it.
- No other path flips to first person: there is no keybind for CameraView, the CameraController DevBridge is
  Studio-only, and the HUD, puppet hiding and view gun all follow `GetFirstPersonBlend()`, which follows the camera.
  A spec checks that CameraController reads CameraView exactly once, through `allowedView`.
- The Camera view row is hidden outside Studio (above).

## Files (Studio "WIP"; checksums = (h*31+byte) mod 2^32)

| Script | before | after |
|---|---|---|
| Client.Controllers.CameraController (hot file) | 3924010416 | 3499742417 |
| CameraController.AimSolver | 778042307 | 2836276966 |
| CameraController.AimTargets | 2839266033 | 488548402 |
| CameraController.FirstPerson | 3517094712 | 53843231 |
| Shared.Config.CameraConfig | 2654822027 | 3525799914 |
| UIController.Menus.Model.SettingsLayout | 2352377127 | 372642702 |
| UIController.Menus.Model.SettingsBinding | 2117697163 | 3570412299 |
| UIController.Menus.Screens.SettingsDesigner | 3076689070 | 2167920048 |
| UIController.Menus.Screens.SettingsClassic | 966629368 | 1539333543 |
| Tests InputCamera/AimSolver.spec | 590099714 | 2312978311 |
| Tests InputCamera/FirstPerson.spec | 2803865510 | 3567909791 |
| Tests Menus/SettingsVisibility.spec (new) | - | 772778259 |

CameraController edits (8, all small and exact):
1. the header note;
2. the API line `:SetAimAssistDevice`;
3. new locals `IS_STUDIO`, `ZOOM_LOOK_KEY` and the `assist` state table after `aimAssistRange`;
4. `assistStrength()` replaced by `assistDevice()`;
5. the aim assist block of `applyLook`;
6. `stepFollow`'s CameraView read goes through `FirstPerson.allowedView`;
7. the new method `SetAimAssistDevice`;
8. `GetDebugState().AimAssist`.

Copies: `code/before/*.lua`, `code/after/*.lua`. Spec patches: `code/patches/*.py` (`code/patch.py`). Bridge:
`code/server.py` (127.0.0.1:8871).

## Specs (Edit mode, filtered)
- InputCamera/ 121 / 0 / 0. AimSolver is 16 (6 new); FirstPerson is 15 (2 new).
- Menus/ 146 / 0 / 2 skipped. SettingsVisibility (new) is 8; SettingsDesigner 7 and SettingsBinding 15 are
  unchanged and pass.
- UIKit/Contracts 9 / 0.
- CrossPlatform/ 82 / 0.
- Data/Settings 7 / 0.
- Characters/ViewGun 11 / 0.

## Rollback
Restore `code/before/<name>.lua` into each script with ScriptEditorService:UpdateSourceAsync, after checking that the
live checksum still equals the "after" value above. Then delete `ServerStorage.Tests.Menus["SettingsVisibility.spec"]`.
Partial rollbacks:
- Live first person again: set `CameraConfig.FirstPerson.StudioOnly = false`. The camera and the settings row both
  follow it.
- The old assist feel (no pull): set `MagnetRate = 0`.
- Show Aim assist on the mouse again: remove `HideOnOtherDevices` from the row.

## Live checks still owed (Play mode)
See the coordinator report. Studio always counts as Studio, so the camera-view row and the forced third person can only
be seen live in a published server.
