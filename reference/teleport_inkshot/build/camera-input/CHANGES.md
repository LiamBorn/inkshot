# Teleporting build: camera-input stream (2026-10-16)

Scope: PLAN.md §4 (Look-to), §7 (opening / closing), D2 D3 D4 D5 D13 D16, M1. Edit mode only, in the WIP place. All
existing scripts were edited with `multi_edit` exact strings. The `.spec` files were renamed for the edit and then
renamed straight back (`multi_edit` can't address a name with a dot). **No playtest was run.**

## What changed

### 1. MapCamera: Look-to (D3 / D4), pitch 55° (D5), crane settle (M1)
- `MapCamera.Look` = `{ Style = "LookTo", Yaw = 11°, Pitch = 5°, Pan = 0.17, Zoom = 0.04, SpringK = 42, SpringC = 12 }`.
  The table is frozen.
- New pure functions:
  - `lookTarget(cursor, viewport)`: the cursor's offset from the screen centre, −1..1 each way, y down. Zero without a
    cursor.
  - `groundUnder(fit, x, y)`: the floor point under a screen point, cast through the **rest** pose.
  - `lookGoal(fit, c)` returns these offsets:
    - yaw −Yaw·x, so the view turns toward the cursor;
    - pitch +Pitch·y, so a low cursor gives a steeper view;
    - pan = Pan × (the ground under the cursor − the look point), flat;
    - scale = 1 − Zoom·|c|.
  - `stepLook(state, goal, dt)`: one spring per value, in fixed 1/240 s sub-steps. dt is capped at 0.25 s.
  - `lookPose(fit, look, orbit)`.
  - `craneOrbit(k, since)`.
  - `restLook()` / `newLook()`.
- The signs match the approved preview (`preview/src/tp.js:294`) and were checked by eye in an Edit-mode capture of
  Tidewater:
  - the spot under the cursor comes toward the middle (1.00 → 0.81 NDC for a full sideways look);
  - the view turns toward the cursor;
  - a low cursor tilts the view steeper.
- Pitch `1.1` → `math.rad(55)`. The fit is otherwise unchanged, and `FitX` stays 0.92.
- Crane settle:
  - `Crane = { Overshoot = 3°, From = 0.55, Settle = 0.25 }`;
  - an extra orbit rides in over the crane's last part (k 0.55 → 1) up to 3°, then eases back to 0 over 0.25 s once the
    crane arrives;
  - both joins have zero slope, so there is no kink.
  - 0.42 s up / 0.34 s down are unchanged.
- **Rollback:** set the `LookStyle` attribute on the MapCamera ModuleScript to `"Lean"`. It is read when the module loads.
  It gives `Look.Style = "Lean"`, pitch 63° and no settle. MapController then runs today's exact lean code (`leanTarget` /
  `stepLean` / `pose`, all kept).

### 2. MapController
- **Look:** in `stepCamera`, Style `"LookTo"` springs toward `lookGoal(lookTarget(lookCursor()))` and applies
  `lookPose(..., craneOrbit)`. Style `"Lean"` is today's code.
- `lookCursor()` is chosen in this order:
  1. the DevBridge `Cursor`;
  2. on touch, the finger dragging the stage (else nil: the look springs back to the middle);
  3. otherwise the map cursor (mouse or stick).
- **Freeze (item 5):** while `pending` (a pick sent) or `localJump` (charge or flight) is set, the goal holds. The
  springs settle where they were heading and stop following the cursor.
- **Touch (D13):**
  - Only some touches can swing the look. The touch must start on the open map and be unprocessed (not on a button, a
    menu or Roblox UI). While alive, it must also start right of `TouchConfig.Stick.SplitX`, because the left half is
    MobileController's move stick.
  - Such a touch swings the look once it has moved 14 px × pixelScale, and follows the finger.
  - When the finger lifts, the look springs back to the middle.
  - Taps still pick pins (their `Hit` buttons). A pin tap is ignored while a drag that began on a button is moving, and
    for 0.2 s after it lifts.
  - Cancelled touches are swept each frame.
  - Drags are cleared when the map closes.
- **`Close()`** (also callable as `MapController.Close()`) runs `closeMap()`:
  - clears a DevBridge `Open(true)`;
  - calls `InputController:Release("Map")`, which ends the latch and any held peek;
  - calls `SetVirtualAction("Map", false)` for the touch toggle.
- `:IsOpen()` already existed.
- **X button:** the PlayerGui copy's `StageMapScreen.Screen.Close`, if it is a GuiButton, is looked up once a second.
  Its `Activated` is connected to `closeMap`, and a re-bound screen's new button is reconnected. If the button is
  missing, nothing happens.
- **The map closes on:**
  - damage (D16): the local record's `HP` drops while the map is open, you are alive and you are not planning;
  - the local Super Jump's **Launch**: the latched map closes into the flight, so it doesn't crane back up after the
    landing;
  - a stuck latch: the Roblox menu is open or there is no record. Menus and locked phases already clear the latch in
    InputProcessor, and `MenuOpened` calls `ReleaseAll`.
- `DevBridge`:
  - new `Close` and `Cursor` (Vector2 | nil) commands;
  - `State` now includes `Look` {Style, Yaw, Pitch, Pan, Scale, GoalYaw, CraneOrbit, TouchDragging}, `MapDown`,
    `CloseButton` and `DevCursor`.

### 3. Map input: tap-latch / hold-peek (D2)
- **InputConfig:** Map has `TapLatch = 0.3`. The new `ActionBinding.TapLatch` field is documented in the header.
  - **Rollback:** set the `MapLatch` attribute on InputConfig to `false`. It is read when the module loads, i.e. on the
    next join, and makes the map hold-only again.
- **InputBindings:** `ActionInfo.TapLatch` is passed through.
- **InputProcessor** (pure). These rules apply to key and pad sources only; the touch virtual source is excluded, so
  the MAP card's toggle is unchanged.
  - A press shorter than 0.3 s latches the action; it stays down after the release.
  - A longer hold is a peek: the release closes it.
  - A press while latched closes it at once, and that press is ignored until it lifts.
  - A latched Map keeps the effective context "Map", so Fire, Look, Zoom and the rest stay off and the Super Jump keys
    work.
  - Disabling the action (Menu, Disabled, locked phases), `ReleaseAll` and `Unlatch` clear the latch.
- **InputController:** new `:Release(action)`, which runs `Unlatch` and then `CancelAction` (keys and buttons count again
  on their next press).

## Checksums (`(h*31+byte) mod 2^32`, whole Source; copies in `before/` and `after/`)

| Script | before | after |
|---|---|---|
| MapController | 50871 / 1833370387 | 62107 / 4171569547 |
| MapController.MapCamera | 10402 / 2687843713 | 17912 / 2422970010 |
| MapController.TestHooks | 4440 / 3332573854 | 5282 / 1765318796 |
| InputController ¹ | 29328 / 1318595711 | 32079 / 1761627825 |
| InputController.InputBindings | 17142 / 1523968534 | 17431 / 646206714 |
| InputController.InputProcessor | 31971 / 2530906830 | 34324 / 3040662443 |
| Shared.Config.InputConfig ¹ | 17246 / 516969458 | 19449 / 3195665017 |
| Tests SuperJump/Map/MapDiorama.spec | 28014 / 155431789 | 34867 / 2598490206 |
| Tests InputCamera/InputProcessor.spec | 23865 / 3094097025 | 28423 / 32907634 |
| Tests CrossPlatform/Coverage.spec | 16029 / 4277287986 | 19940 / 3073714358 |
| Tests CrossPlatform/TouchParity.spec ² | 8672 / 1291283986 | 8800 / 1800428840 |
| Tests Weapons/InspectGate.spec | 22962 / 789787213 | 24285 / 1700706550 |

¹ **Another session edited InputConfig and InputController at the same time.** It was the GameplayHUDNew input build
(`reference/gameplay_hud_new/build/input`, not in this group): Special on X, `HudNewInput`, FlagCarry, `PressEmote`.
- Both sets of edits are in; their saved after-copies already include mine.
- The "after" checksums above include their changes too.
- Their rollback is attribute-only, so it doesn't undo mine.

² TouchParity was not pulled before the edit. Its "before" copy was rebuilt by reversing the one edit.

Unchanged and not edited: MapCursor, PlayerConfig.SuperJump.Map (OpenTime 0.42 / CloseTime 0.34 kept), Glyphs.spec.

## Specs (filtered, Edit mode, Studio drawing)

| Filter | Result |
|---|---|
| SuperJump/Map | 54 passed, 0 failed, 0 skipped (MapDiorama + 3 new camera tests, MapHelpers, PinSpread, JumpMarkers, TurfRaster) |
| InputCamera | 195 / 0 / 0 (InputProcessor + 2 latch tests, ZoomInput, AimSettings, KeyBinds…) |
| CrossPlatform | 92 / 0 / 1 skipped (Coverage + 1 test, Glyphs, TouchParity, TouchRouter) |
| Weapons/InspectGate | 23 / 0 / 0 (+1 test) |
| Hud/DeathFlow | 25 / 0 / 0 |
| UIKit/UiScreens | 15 / 0 / 0 |
| Hud/HudScreens | 40 / **1 failed**: "GameplayScreen > lists every gun on the plate…" (0.5 vs 0.16). That is GameplayScreen's gun plate. This stream didn't touch it; the GameplayHUDNew sessions are working on the HUD. |

New tests:
- MapDiorama:
  - Look-to direction and middle-ward at 3 stages × 4 sides × 6 cursors;
  - springs: the same at 30 and 144 fps, settle, hitch and spring-back;
  - crane settle.
- InputProcessor:
  - tap / next tap / peek on keyboard and pad, with the exact event stream;
  - menu, lock, ReleaseAll, Unlatch and Release clear the latch; touch is unchanged.
- Coverage: a tap opens the map on keyboard and pad; the MAP target still works on touch.
- InspectGate: a latched map keeps d-pad down on the base until the next tap.
- Updated so they still mean "hold": the InputProcessor SESSION map step (+0.5 s), Coverage's 4-on-the-map test
  (release at 1.5 s) and TouchParity (release at 1 s).

## Measured, worth a look in the live check
- **Drift is bigger than the plan says.** With the approved 17 % pan, the stage centre moves about **134 px at 1920 wide
  for a cursor 80 % of the way to an edge**, and 189 px in a corner.
  - Pan alone gives 17 % of the cursor offset; the orbit adds to it.
  - PLAN §4 said "about 70 px", which is about the clip's 3.5 % of the width. That number was an estimate.
  - If it feels too strong, `Look.Pan` ≈ 0.08 matches the clip.
- At full corner looks a corner of the stage box can go up to about 7 % past the bottom edge, e.g. cursor up-left looks
  far, so the near edge drops. Turn ≤ 11°, centre ≤ 0.2 NDC.
- Spring k 42 / c 12 (as approved): about 67 % of the way at 0.33 s, about 90 % at 0.55 s, essentially no overshoot
  (damping ratio 0.93).

## Live checks owed (coordinator)
1. Keyboard:
   - tap M: opens and stays; tap M again: closes at the press;
   - hold M about 1 s: a peek that closes on release;
   - Esc (Roblox menu) while latched: closed and stays closed after the menu.
2. Pad: the same with View. The stick cursor drives the look; A picks.
3. The look:
   - mouse to each edge: the stage turns toward it and that spot comes toward the middle, on a soft lag;
   - `DevBridge State.Look` shows the numbers;
   - `DevBridge Cursor` can drive it without the mouse.
4. Crane: opening ends with a small 3° swing back over about 0.25 s, and doesn't snap.
5. Pick a teammate:
   - the look holds through the 0.75 s charge;
   - at Launch the map closes into the flight and doesn't crane back up after the landing.
6. X:
   - once the new template has `Screen.Close`, clicking or tapping it closes the map (`State.CloseButton` shows the
     path);
   - it must be a GuiButton directly under `Screen`.
7. D16:
   - take damage with the map open: it closes;
   - while splatted or planning, damage doesn't close it.
8. Touch:
   - drag on the right half: the stage swings with the finger and springs back on release;
   - a tap on a pin still jumps;
   - the left half still walks;
   - the MAP card still toggles.
9. Rollbacks: `MapCamera` attribute `LookStyle = "Lean"`, `InputConfig` attribute `MapLatch = false` (both take effect
   on the next join).

## Follow-up (same day, coordinator request): D6 and the hint texts

### D6: no OS arrow while the map is open
- **InputController:** new `:SetCursorIconHidden(reason, hidden)`. While any reason is set, the render step keeps
  `MouseIconEnabled` off even where the mouse is free.
  - It applies on keyboard and mouse only; pad and touch are untouched.
  - The Roblox menu keeps its own arrow, because the render step skips the icon while `GuiService.MenuIsOpen`.
- **MapController:** every full step it sets the reason `"StageMap"` to `isOpen and diorama`. The arrow hides while
  the diorama map is open or opening, and MapView's ring (restyled by mapview-motion) is the only cursor. The reason
  clears on the step where the map has closed; Gameplay then locks and hides the mouse as before.
- **Rollback:** none needed beyond the LookStyle / MapLatch switches. To bring the arrow back alone, remove the one
  `SetCursorIconHidden` line in MapController's onRenderStep.

### Hint texts (tap to open, hold to peek)
- `Shared.Input.KeyBinds` Map row: "Tap to open the stage map (it stays open), hold to peek; 1-9 Super Jump to a
  teammate, 0 to your base." It was "Hold to open the stage map; …".
- `UIController.Menus.Model.InkShotLayout` Settings row: "Tap to open the map, hold to peek." It was "Hold to see the
  map.".
- SplattedScreen's "Hold [M] to plan a Super Jump" is left as it is. It is still true, and the GameplayHUDNew sessions
  own MatchHud's screens.

### Checksums (re-pulled and checked before each edit; copies in `before/` and `after/`)

| Script | before | after |
|---|---|---|
| InputController | 32079 / 1761627825 (= the earlier after) | 33344 / 355479270 |
| MapController | 62107 / 4171569547 (= the earlier after) | 62637 / 1183899265 |
| Shared.Input.KeyBinds ¹ | 29008 / 1701702372 | 29150 / 1045084884 |
| Menus.Model.InkShotLayout | 13401 / 2887679412 | 13495 / 2830638159 |

¹ The GameplayHUDNew input build had already edited KeyBinds (Special row, Emote hint). Its edits are kept.

### Specs (filtered)

| Filter | Result |
|---|---|
| InputCamera | 195 / 0 / 0 (KeyBinds, KeyBindsRuntime included) |
| Menus/SettingsInkShot | 21 / 0 / 0 |
| Data/KeyBindsStorage | 5 / 0 / 0 |
| CrossPlatform | 92 / 0 / 1 skipped |
| SuperJump/Map | 67 / 0 / 0 (mapview-motion's new tests included) |
| Weapons/InspectGate | 23 / 0 / 0 |

### Live checks owed (add to the list above)
10. Keyboard and mouse: with the map open there is no OS arrow, only the ring. Clicking the X and the pins still
    works. After closing, the gameplay mouse lock is as before. Esc while it's open shows the Roblox menu's arrow.
11. Pad and touch: no change.
12. Settings: the Controls tab's Map row reads "Tap to open the map, hold to peek."

## Not done here (follow-ups for other owners)
- D6 and the two hint texts were done in the follow-up above.
- SplattedScreen's "Hold [M] to plan a Super Jump" is left as it is: it is still true, and the screen is the
  GameplayHUDNew sessions'.
