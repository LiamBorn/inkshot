# Teleporting stage map is live (WIP place, 2026-10-06)

The Figma "Teleporting" import (`reference/teleporting_export`) is now the live **StageMapScreen**, the screen you see while holding the map key: TAB or M on keyboard, VIEW on gamepad, the MAP button on touch. It works like the user's INKWAVE reference image.

1. **Title and description.** The top-left shows the map's name in the tilted title ("Tidewater Plaza") and the mode below it ("Turf War", "Team Deathmatch"…).
2. **Zoomed-out map.** The camera swoops up into an overhead shot of the whole stage, with your own base at the bottom.
   - Every teammate gets the designer's marker, standing on the teammate with their name, key cap and avatar headshot. A splatted teammate is greyed out, with the respawn countdown in the well.
   - Your base gets INKWAVE's land-here icon; YOU gets a facing arrow.
   - Pick a marker to Super Jump there:
     - press its key (1–3 for teammates, 4 for your base)
     - point at it and click, or use the right stick and A
     - tap it on touch
   - Releasing the key swoops back down.
3. **Bottom bar.** Built from the designer's key caps and labels, it explains how to use the map on your device:
   - keyboard: `[1] [2] [3] Super Jump to a teammate [4] Base · Point + click a pin · [TAB] Release`
   - gamepad: `[←] [↑] [→] Super Jump to a teammate [↓] Base · Right stick + [A] to pick · [VIEW] Release`
   - touch: `Tap a teammate or Base to Super Jump · Tap MAP to close`
   - while splatted: `[1] [2] [3] Plan your Super Jump for the respawn · …`

While the map is open, the HUD makes room:
- **Hidden:** the top bar, mode label, crosshair, ink tank, the killstreak meter (it ran under the title) and the minimap card. On touch the loadout row hides too, because the bar sits there.
- **Kept:** the kill feed (as on INKWAVE's map), the health bar, and the loadout on PC.
- **Bar placement:** the bar moves up just enough to stay 12 px clear of the health bar and the loadout. While splatted, it also clears the death screen's card and Super Jump hint, which draw under it.

The camera follows INKWAVE's own map view (`reference/inkwave/src/game/cameraRig.js`, `_diorama` / `_fitDiorama`):
- a 63° pitch and a 30° telephoto lens;
- the stage box (map bounds, floors to rooftops) fitted between the title and the bar;
- a crane move from the gameplay camera and back;
- a slight lean toward the mouse.

The gameplay camera keeps running underneath, so aim, audio and the death cam are untouched. The override only applies in CameraController's Follow / Spectate modes, and it eases out during your own Super Jump flight.

## Verified in playtests (WIP, Test Arena bot rounds)

- **Opening:** holding M swoops the camera to the stage (distance 491, own base at the bottom). The markers stood on the real teammates with their headshots, a splatted one showed its countdown, and Base its icon.
- **Picking:**
  - DevBridge Select 1 charged with the overhead view up; the camera eased back to the follow view for the flight, then swooped up again after landing.
  - A mouse click on the Base marker sent the jump.
- **Releasing M:** the camera returns 20 studs behind the player at the gameplay FOV, and the HUD comes back.
- **Fixed after the first playtest:**
  - The bar's keys and labels were invisible: they had been copied mid-fade.
  - The killstreak meter covered the title.
  - YOU's label sat on top of Base's at spawn.
  - The markers were a bit big.
- **Second playtest:**
  - the full keyboard bar showed
  - the gamepad bar text was checked
  - touch: the bar sits at its spot with the loadout row hidden, and the title shifts right of the MAP column
- **Tidewater Plaza round:** the whole stage with the sea, own base at the bottom. Hover, a greyed splatted teammate (countdown) and a "↑" mid-jump teammate all showed.
- **Final checks:**
  - the PC bar lifts 13.2 px, so it sits 12 px above the health bar
  - the touch bar lifts 20.9 px above the health bar
- **Lessons from the bar placement:**
  - Every ScreenGui shares one AbsolutePosition space, offset (0, −58) from the screen in Studio. Measure the bar from its parent's AbsolutePosition, never from screen size × scale.
  - The screen's pop-in (a `UiScreensPop` UIScale on `Screen`) shrinks the layout while the map opens. The placement key includes the parent's laid-out size, so the bar is placed again once the pop settles.
- **Not seen live:** the splatted case (bar above the death card). The QA `Kill` command sends the player back to the lobby, Test Arena has no sea, and the server pulls back a downward step. It uses the same obstacle code verified live above, and the other session confirmed the map opens while splatted on touch.

## What changed

| Where | What | Checksum after (before) |
| --- | --- | --- |
| `StarterGui.UI.StageMapScreen` | the Teleporting design. It was `Drafts.TeleportingScreen`; the old Group 311 screen is now `Drafts.StageMapScreen_Group311` | — |
| `Controllers.MapController.MapCamera` | **new** pure module: fit, pose, crane blend, projection, lean, floor/roof heights | 2687843713 (new) |
| `Controllers.MapController` | diorama mode:<br>• finds the template's `Screen.Marker1`<br>• overrides `Camera.CFrame` / `FieldOfView` after CameraController (render step Camera + 2)<br>• projects the pins through that camera<br>• passes headshots and key caps to MapView<br>• computes the stage box in `ensureLayout`<br>• DevBridge `State` gains `Diorama`, `CameraK`, `CameraFit` | 477691942 (3447942516) |
| `Controllers.MapController.MapView` | `SetDiorama(marker)` / `IsDiorama()` / `GetGrabLift()`. In diorama mode:<br>• each pin is a clone of the designer marker (0.8 of its size) in a CanvasGroup<br>• YOU is 0.85 of a pin, under the pins, and drops its label when a pin stands on it<br>• the flat panel, its title and its hint stay hidden | 4238879287 (2117105596) |
| `Controllers.MapController.MapCursor` | `snap(..., lift?)`: the markers are grabbed by their well | 3002073698 (3455847196) |
| `UIController.MatchHud.Screens.StageMapScreen` | feature-detected binder:<br>• Teleporting (`Screen.MapName`): title / description fitted to their text, the device bar built from untouched copies of the key cap and label, authored markers and `Weapons` hidden, touch shift, the bar lifted clear of the HUD health bar / loadout and the death screen's SplatCard / SuperJumpHint (`barLift`)<br>• Group 311 (`StageTitle`): unchanged | 4031616531 (2603551777) |
| `UIController.MatchHud.Screens.GameplayScreen` | `SetMapOpen`: also hides Killstreak and Minimap, keeps the KillFeed; on touch hides the Loadout (`_stepDevice` follows a device switch) | 1663830731 (608032047) |
| `Tests.Hud.HudScreens.spec` | StageMapScreen tests for the Teleporting design (name, mode, bar per device / splatted, long names), and the old test runs on the Group 311 backup | 3018343313 (261909345) |
| `Tests.SuperJump.Map.MapHint.spec` | the hint layout test reads the Group 311 backup (the hint only exists in flat mode) | 2914720890 (1387889364) |
| `Tests.SuperJump.Map.MapDiorama.spec` | **new**: camera fit at 6 screen shapes × 4 directions × 3 stages, blend ends, projection, lean, heights, grab lift, MapView markers (YOU under the pins, its label), the bar's segments, layout and lift | 1538775533 (new) |

The local copies are in `code/`; the pre-change sources are in `received/`. Full suite after the last push: 3249 passed, 0 failed, 88 skipped.

MatchHud is untouched: another session edited it the same evening (checksum 1962660691). That session owns the SplattedScreen. INKWAVE hides its splat screen while the map is open (hud.css `body.iw-dio-on .iw-spl { opacity: 0 }`); that option was suggested to it, and if it lands, the bar drops back to the bottom on its own.

## Undo

1. In `StarterGui.UI`, rename `StageMapScreen` back to `TeleportingScreen` and move it into `Drafts`. Then move `Drafts.StageMapScreen_Group311` back as `StageMapScreen`.
   - That alone restores the old look: the binder and MapController feature-detect the template. Without `Marker1` the map is the flat panel again; with `StageTitle` the binder is the old one.
2. To remove the code too, put back the `received/` sources:
   - MapController, MapView, MapCursor, StageMapScreen, GameplayScreen, and the two specs
   - delete `MapController.MapCamera` and `Tests.SuperJump.Map.MapDiorama.spec`
   - check each live checksum against the table first, in case another edit landed

## Re-apply (e.g. after an InkSync / Rojo overwrite)

1. Serve this folder: `python3 server.py` (port 8806).
2. In Studio, `HttpService:GetAsync("http://localhost:8806/code/<file>")`. Check that the live script's checksum `h = (h*31 + byte) % 2^32` matches the "before" value, then `ScriptEditorService:UpdateSourceAsync`.
3. Create `MapController.MapCamera` as a ModuleScript.
4. Create the new spec with `multi_edit` under a plain name, push its source, then rename it `MapDiorama.spec`.
5. Swap the templates as in Undo step 1, in reverse.

## 2026-10-07: the death screen hides while the map is open (user request)

Splatted with the map open, the death screen (SplattedScreen) fades out, as INKWAVE's map hides its splat screen. The map's description line counts down instead: "Respawn in 4" … "Respawning...". Releasing the map fades the death screen back in, and the respawn swap still takes it away as before. The key bar no longer needs to dodge the death screen, so that logic is gone.

| Where | What | Checksum after (before) |
| --- | --- | --- |
| `UIController.MatchHud` | The death screen's `SetShown` callback records what the screen asked for. A new pure `MatchHud.splatGate(asked, hiddenByMap, mapOpen)` and `stepSplatGate` (after `applyScreens`) hide it with a fade while the StageMapScreen is wanted, and show it again when the map closes. The SplattedScreen binder (the other session's) is untouched. | 1135417782 (1962660691) |
| `UIController.MatchHud.Screens.StageMapScreen` | Description = `StageMapScreen.respawnLine(RespawnAt − now)` while splatted; the SplattedScreen obstacles were removed | 2981670634 (4031616531) |
| `Tests.Hud.HudScreens.spec` | the splatted step checks "Respawn in 4", `respawnLine`, and the mode coming back | 3954114930 (3018343313) |
| `Tests.Hud.DeathFlow.spec` | new test for `MatchHud.splatGate` | 2586622326 (2934522847) |

Full suite after: 3250 passed, 0 failed, 88 skipped.

Verified live on Test Arena with sea deaths:
1. Dying with the map open: the map stays open, the death screen stays hidden, and the line counts down 5 → 1.
2. Releasing while dead: the death screen comes back at once and leaves at the respawn.
3. Splatted, then holding TAB: the death screen hides as the map opens, and the line counts down through "Respawning...".

Undo: put back the `received/` copies, which were re-pulled on 2026-10-07 before this change:
- `UIController.MatchHud.lua` (1962660691)
- `UIController.MatchHud.Screens.StageMapScreen.lua` (4031616531)
- `spec_Hud.HudScreens.lua` (3018343313)
- `spec_Hud.DeathFlow.lua` (2934522847)

This re-pull replaced the 2026-10-06 pre-change copies of StageMapScreen and HudScreens.spec in `received/`. To roll the whole stage map back, swap the templates (Undo step 1 above): the binder and MapController feature-detect the design.
