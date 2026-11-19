# Gun inspect, stream C: the HUD row and the touch button (2026-10-10)

Stream C of [WORKPLAN.md](WORKPLAN.md) (PLAN §5.1, §5.2). Edit mode only; no playtest was started; no input was sent.
Every push used the checksum protocol (live checksum checked before, read back after). `TryBeginRecording` returned
nil from `execute_luau` every time, so no ChangeHistory recording was opened (none left open).
Before / after copies: `code/C/before/`, `code/C/after/` (and `code/C/after_reverted/` for the two pushed-then-restored
files, see "Deviations").

## What changed

| Where | Before -> after checksum | Change |
|---|---|---|
| `StarterGui.UI.GameplayHUDScreen.Screen.Controls.InspectKey` (template) | Position `{0.535714269,0},{0.898230076,0}` -> `{0.535714269,0},{0.632743359,0}` | Moved into the Slide row's slot (Y = SlideKey's). New attribute `PrevPosition` = the old UDim2 as a string. Nothing else in the template changed. |
| `ReplicatedStorage.Shared.Config.TouchConfig` | 3641811077 -> 89040512 | New `Inspect = { Action = "Inspect", Gap = 14, Size = 112 }` and `HudButtonActions = { "Inspect" }`. `ButtonOrder` still has 7 round buttons. |
| `MobileController.TouchLayout` | 2787617108 -> 865918960 | `Layout.InspectButton`: after SETTINGS (rules below). The mode-label rule's column includes INSPECT on portrait. `findOverlaps` checks INSPECT like SETTINGS: zones except Minimap, SETTINGS, the standalone MAP button (when drawn), a live minimap ("InspectButton x Map"), round buttons and stick, screen edges, ModeLabel. |
| `MobileController.TouchView` | 1989088891 -> 1907807568 | `InspectButton`: a real TextButton in SETTINGS' look (ink square, white stroke, rounded 0.25) with the Inspect action's touch name ("INSPECT", from Glyphs; the default is the same word), sized like the round buttons' names (`fitText`). Pressed look while held. Hidden while splatted, while the map is open, and while `RenderState.InspectShown == false`. Included in `GetDrawnRects`. |
| `MobileController` (main) | 2159597512 -> 2547949361 | A tap is `InputController:SetVirtualAction("Inspect", true)`, then `false` 0.05 s later (like the HUD's slot taps). Both are pcall'd, so an InputController without the action makes the button do nothing. INSPECT waits for a fresh layout check when it comes back (map closed, respawn, menus), and that check is forced on the next frame. So it never flashes at the column's map-open place while the HUD's map card returns. DevBridge: `"Inspect"` has `InspectButton {X,Y,W,H,Visible,Text}` and `InspectTaps`; `"Audit"` checks INSPECT against the HUD's GuiObjects (`InspectShown` in the result); new `"InspectTap"` (what a tap does; returns whether the press went in). |
| `UIController.MatchHud.Screens.GameplayScreen` | 139855448 -> 2346855510 | `Controls.InspectKey` is off the "not in the game" list (Emote / Slide stay hidden). The row is hidden until the first frame knows the device, then shows where Inspect has a key (`KeyHints.text("Inspect", device) ~= ""`). The cap is set in `_stepDevice`'s pairs: V; DOWN on a pad (Glyphs text, like the slot caps' LEFT/UP/RIGHT). New `:SetInspecting(active)`: a start (restarts included) bumps `Controls.InspectKey.Keycap` x`InspectBump` (1.1) and back in `InspectBumpTime` (0.19 s) with `Ui.bump`. The same start reported twice inside one bump bumps once; reduced motion gives no motion. `Inspect()` gained the `Controls.InspectKey` hint, `Inspecting` and `InspectBumps`. |
| `UIController.MatchHud` (main) | 1124667191 -> 3491650940 | `_hookInspect()` (called from `new` after `_hookInkRefusals`) connects `options.Weapon.InspectChanged` -> `screens.Gameplay:SetInspecting(active == true)`. A missing or odd signal returns quietly; a failed Connect warns once. The connection is in `_connections` (disconnected by Destroy). |
| `Tests.Hud.HudScreens.spec` | 2986846167 -> 2651415353 | Inspect hint "V" (keyboard) / "(hidden)" (touch). New test: the template row in the Slide slot with PrevPosition; 14 px under Settings; the K/V cap column; clear of the weapon plate; shown only where it has a key; the bump (count, HudPop UIScale, peak <= 1.1 and back to 1 when TweenService runs; once per duplicate start; again on the next start; none with reduced motion); touch and the open map hide it; the pad shows the pad key. `Inspect` added to the points-feed overlap list. |
| `Tests.Hud.HudText.spec` | 106809907 -> 1590314041 | Inspect: V / `Glyphs.ForKeyCode(DPadDown).Text` ("DOWN") / "" on touch (`t.skip` while the action is unbound; it ran, B's action is in). No key anywhere before the action is bound. |
| `Tests.CrossPlatform.TouchLayout.spec` | 2857269343 -> 233089544 | The label helper includes INSPECT. INSPECT after SETTINGS on all 21 screens x 2 insets (SETTINGS' place re-asserted to 1e-3; on screen; >= 44 px on landscape phones). New INSPECT x zone / SETTINGS / MAP / Screen / Fire reports. A label over INSPECT (portrait) moves the column. INSPECT below SETTINGS beside a live minimap, never on it. New test: beside the real HUD's map card (a script-free GameplayHUDScreen copy stepped on Touch), INSPECT clears every HUD part that may show on touch on all 21 screens. |
| `Tests.CrossPlatform.Coverage.spec` | 4221525439 -> 3677611943 | `TouchConfig.HudButtonActions` count as touch-reachable. Each must be a real InputBindings action and not also a round button. The round-button count is still `toBe(7)`. |
| `UIController.MatchHud.Screens.StageMapScreen` | 2981670634 -> 475584074 -> **2981670634 (restored)** | Net: unchanged. See "Deviations" 2. |
| `Tests.SuperJump.Map.MapHint.spec` | 2914720890 -> 3942167848 -> **2914720890 (restored)** | Net: unchanged. See "Deviations" 2. |
| `MatchHud.KeyHints`, `TouchRouter`, `HudGeometry`, `TouchRouter.spec` | unchanged (3338618910, 1867978320, 1352032339, 952342500) | No fallback row is needed: B's InputConfig binds Inspect (V / DPadDown), so `Catalog.key` gives V / DOWN. INSPECT is a GuiButton, so the router never sees its taps. |

### Placement (TouchConfig.Inspect, 112 HUD design px, gap 14)

- **In a round** (the HUD's map card is the MAP target, SETTINGS beside it): INSPECT is **below SETTINGS** on every
  screen, landscape and portrait. Examples: 844x390 (89,104)-(147,162); 375x667 (45,162)-(84,201); 768x1024 (88,230)-(142,283).
- **No map card** (the standalone MAP column; that is the layout while the map is open, when INSPECT hides, or a HUD
  without a card): below SETTINGS on landscape, beside it on portrait (the lead's rule; below would reach the small
  portrait phone's centre banners).

## Deviations from the plan (please confirm)

1. **Portrait with the live map card: INSPECT goes below SETTINGS, not beside it.** Measured on the real designer HUD
   stepped on Touch (HudGeometry), "beside SETTINGS" covers the kill bar (`Top.Roster`) on every portrait screen:
   - 375x667: INSPECT (89,118)-(128,157) against the Roster (83,107)-(292,135);
   - 390x844: (90,154)-(129,194) against (86,138)-(304,167);
   - 768x1024: (149,169)-(202,223) against (169,160)-(598,216).

   Below SETTINGS is clear of every HUD part on all 21 test screens (the new TouchLayout test). This is the layout
   INSPECT actually shows in during a round. The no-card portrait rule stays "beside", as planned.
2. **`StageMapScreen.touchColumnRight` is NOT widened for INSPECT.** I pushed it, and the MapHint spec failed:
   375x667 Touch, at all 4 map aspects, "the stage title over List". The wider portrait column pushes the stage title
   onto the player list. INSPECT is never on screen with the stage map: MobileController hides it while
   `IsDown("Map")`, the same input MatchHud opens the StageMapScreen on, read earlier in the same frame. So the
   column the title must clear is still MAP + SETTINGS. I restored StageMapScreen and MapHint.spec to their original
   sources (checksums above); MapHint passes 4/0 unchanged. The pushed versions are kept in
   `code/C/after_reverted/` in case you want them anyway (they need the title or list fixed first).
3. **The PC row shows only where Inspect has a key** (no KeyHints fallback). Before B's action existed it stayed
   hidden instead of naming a key that did nothing. Now (B is in) it reads V, DOWN on a pad, hidden on touch.
4. **MobileController re-checks the layout on the frame after the full controls come back** (needed for INSPECT, see
   above). Side effect: after the map closes, SETTINGS also moves back beside the card one frame later instead of
   up to 0.2 s later.

## Specs (Edit mode, my filters only; run in `task.spawn`, results in `ServerStorage.DevTools` attribute `CInspectSpecs`)

| Filter | Result |
|---|---|
| `Hud/` (HudPolish included) | 201 passed, 0 failed, 3 skipped (the 3 Play-mode Hud specs) |
| `CrossPlatform/TouchLayout` | 21 passed, 0 failed |
| `CrossPlatform/Coverage` | 8 passed, 0 failed (B's Inspect action is live, so the strict "HUD button feeds a real action" check passes) |
| `CrossPlatform/TouchRouter` | 19 passed, 0 failed |
| `SuperJump/Map/MapHint` | 4 passed, 0 failed (after the restore; 3 / 1 with the widened column) |

The bump's timing check runs only when TweenService advances. Studio was in the background (not drawing) during
these runs, so that one check was skipped; the bump count, the UIScale and reduced motion were checked.

## Captures (`C_preview/`)

- `touch_sheet_round.jpg` + `touch_<WxH>_round.png`: the in-round touch layout on 9 screens (phones 844x390,
  667x375, 640x360; tablets 1024x768, 1366x1024, 1920x1080; portrait 375x667, 390x844, 768x1024). Each shows the
  real TouchLayout math and the real HUD parts' rects (HudGeometry on the template stepped on Touch): grey = shown
  parts, yellow = pop-ups, teal = the map card, lime = INSPECT.
- `touch_sheet_nocard.jpg` + `touch_<WxH>_nocard.png`: the same with no map card (the map-open column; INSPECT*
  is hidden then).
- `pc_row_geometry.png`: a **schematic** of the PC row from the template's real rects at 1920x1080, 1280x720 and
  2560x1080 (Settings 502-548, Inspect 562-608, plate from 657 at 1080p).
- A real Edit-mode viewport capture of the PC row was **not possible**: Studio was in the background the whole time
  (a 0.05 s tween probe stayed at 0; `screen_capture` timed out). The PLAN's `frames/mock_hud_inspect_row.jpg`
  shows the same placement. The recipe for when Studio is in front is under "How to verify".

## How to verify (lead)

- **Edit mode:** run the filters above.
- **Edit-mode PC capture** (Studio in front):
  1. Put a non-Archivable Folder in StarterGui.
  2. Put a `ScreenCloner.CloneScreen` copy of `GameplayHUDScreen` in it, Enabled.
  3. Drive it with `GameplayScreen.new({ Gui, Store })` and a world Store like HudScreens.spec's `world(3)`, and
     `Step` one KeyboardMouse frame.
  4. `screen_capture`; the image lands in the session's `tool-results/*.jpg`.
  5. Delete the folder.
- **Playtest** (DEV TURF WAR vs bots):
  - PC: "Inspect [V]" sits under "Settings [K]". V bumps the key cap. With
    `UIController.DevBridge:Invoke("Device", "Gamepad")` the cap reads DOWN. With `"Touch"` the row hides.
  - Touch (`MobileController.DevBridge:Invoke("ForceTouch", true)`):
    - `Invoke("Inspect").InspectButton` is visible below SETTINGS beside the map card, `Text` "INSPECT".
    - `Invoke("Audit")` lists no `InspectButton x ...` overlaps.
    - `Invoke("InspectTap")` returns true, and WeaponController's DevBridge `"Inspect", "State"` shows it active.
    - M (map open) hides INSPECT; splatted hides it; closing the map brings it back beside the card.
  - Portrait: `MobileController.DevBridge:Invoke("SetViewport", {X = 375, Y = 667})`, then the same checks.

## Rollback

- Scripts: push `code/C/before/<name>.lua` over the live script, checking that the live checksum is the "after"
  value above.
- Template: `InspectKey.Position = UDim2` from its `PrevPosition` attribute, then remove the attribute.
- Rolling back only GameplayScreen hides the row again, and an INSPECT-less MobileController ignores TouchConfig's
  extra keys. TouchLayout and TouchView must go back together with MobileController (MobileController reads
  `InspectButton`). TouchLayout.spec, Coverage.spec and HudScreens.spec go back with them.

## Open points

- The real PC viewport capture is still owed (Studio was not drawing); the schematic stands in.
- Pre-existing, not changed:
  - The abstract Chat 14 "Banners" zone flags SETTINGS beside the card on most screens, and INSPECT below it too.
    That's why the card case is checked against the real HUD parts instead.
  - SETTINGS beside the card touches the kill bar's bounding box by about 1 px at 375x667 portrait.
- The no-card portrait INSPECT (beside SETTINGS) would overlap the designer TopBar at 375x667. That layout only
  shows while the map is open (INSPECT hidden) or on a HUD without a card.
- The pad cap reads "DOWN" (Glyphs text, like the slot caps). An arrow would be a HUD-wide KeyHints choice.
- The touch button isn't dimmed when an inspect can't start (no CanInspect in the contracts). A refused tap just does
  nothing (B's gate). A "ring while inspecting" like ZOOM's would need MobileController to depend on
  WeaponController; I left that out.

## REQUESTS

- **Lead:** please confirm deviations 1 (portrait + card: INSPECT below SETTINGS) and 2 (`touchColumnRight` and
  MapHint unchanged). WORKPLAN's "included in the map column's right edge" / "MapHint (column right edge)" items
  are not done, on purpose.
- **Lead:** the PC viewport capture next time Studio is in front (recipe above), and the touch / PC checks in your
  playtest.
- No requests to streams A, B or D. B's `InspectChanged` (true on every start and restart, false once at the end)
  and the `Inspect` action / Glyphs touch name match what C uses.
