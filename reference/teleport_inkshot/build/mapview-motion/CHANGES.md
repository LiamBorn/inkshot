# mapview-motion: CHANGES (2026-10-16)

Stream: the InkShot "Teleporting" marker motion in `MapController.MapView` (+ `TargetPins`), per `../RULES.md` and
`../../PLAN.md` §3 (M6-M16) and §5 (A3, A8). All ★ picks. No teammate card (removed by the user). No playtest was
started (the coordinator runs those). Everything below is in the WIP place, Edit mode.

## What changed

| Script (StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.…) | How | Before (bytes, checksum) | After (bytes, checksum) |
|---|---|---|---|
| `MapView` | multi_edit, 30 exact-string hunks (`edits_MapController.MapView.lua.json`) | 56565, 2937604358 | 72987, **4228533857** |
| `MapView.MarkerMotion` (new ModuleScript) | created, whole-file push | — | 17512, **1115786044** |
| `MapView.MarkerFx` (new ModuleScript) | created, whole-file push | — | 38085, **2453345882** |
| `TargetPins` | multi_edit, 10 hunks (`edits_MapController.TargetPins.lua.json`) | 5879, 1515522222 | 7405, **3078859043** |
| `PinSpread` | unchanged | 5279, 1820896258 | same |
| `ServerStorage.Tests.SuperJump.Map.MarkerMotion.spec` (new) | created (placeholder via multi_edit, renamed, source pushed) | — | 22438, **4171799595** |

Checksum = `h = (h*31 + byte) % 2^32` over the source bytes. Every live source was re-read after the push and matches
`after/`. Copies: `before/` (live pull, plus MapController, MapCamera, MapCursor, JumpMarkers, specs for reference),
`after/` (what is live now). I did not edit MapDiorama.spec or PinSpread.spec. MapDiorama.spec's live checksum moved
from 155431789 to 2598490206 during the build: that edit was another stream's (camera-input), not mine.

## Design (how it fits today's contracts)

- `MarkerMotion` is pure: the curves of the preview (`preview/src/tp.js` render(), `kit.js`) as functions of "seconds
  since the event". Landing, punch and burst reuse the game's `Client.UI.InkSplat` curves at the preview's time scales,
  plus its Presets and the five white splat images (`InkSplat.Art.Splats`). Every number is in `MarkerMotion.Tuning`.
- `MarkerFx` is the runtime part. Per marker it holds:
  - the motion state;
  - the authored homes of the canvas parts (Body, `Pin` stem, Keycap + a `PopScale` UIScale, Username);
  - a `Flood` frame in the well's `AvatarClip`;
  - the well ring (`MarkerNRing`) and ground splat (`MarkerNSplat`) **beside** the CanvasGroup in the overlay. So they
    are never clipped, and their motion never forces the group to redraw. Canvas content is written only when it
    changes.
  - It also builds the ink arc (`ArcOutline`, `ArcInk`, `ArcDots`, `LandRing`, `LandFill`, `ArcBlobs`), the shared
    `GroundRing`, the ring cursor (`InkCursor`) and `MapToast`.
- `MapView` keeps the `Marker1` clone, the 160×213 / 97 px grab, the names, PinSpread and the z-order:
  - a new optional `ViewFrame.Clock` (specs, previews) and a K-driven timeline:
    - **open** = K rises from 0. A first frame with K ≥ 0.5 has no entrance, so the old specs and the DevBridge see the
      markers in place.
    - **close** = K falls.
  - `GetPinScreen` still returns the logical foot. Its "visible" is now also false while a marker is still in the air,
    so the cursor can't grab a falling marker.
  - A pick starts at `Flash(i, true)` (not while planning). It ends when the pins read pickable again after 0.25 s
    (refused, cancelled or landed), when planning starts, when the map closes, or 3 s after the charge.
- **Rollback:** attribute `Motion = "Classic"` on the MapView ModuleScript brings back the 2026-10-11 motion. Full
  revert: push `before/` MapView + TargetPins, then delete `MarkerMotion`, `MarkerFx` and `MarkerMotion.spec`.

## Built against the plan

| # | Built | Notes |
|---|---|---|
| M6 | Each marker falls 150 design px (0.22 s, gravity), starting at +0.34 s, 0.06 s apart (order: 1-3, Base, 4+). It squashes 0.7 → 1 on the preview's spring (k 380, c 15), the stem draws down, the key cap pops (InkSplat Dot), and the name fades in. A team-ink InkSplat splat lands under the foot and dries to a 0.42 dot (white for Base). | A marker that shows up mid-open drops in then. One that comes back from a splat pops instead (M14). |
| M7 | YOU pops in (Dot preset, +0.30 s). | |
| M8 | Bob ±3 design px, 2.2 rad/s, phase per pin. It eases in over 0.5 s after landing and stops while hovered. | YOU doesn't bob. |
| M9 | Hover (in 0.1 s / out 0.14 s): well ×1.13, a team-ink ring (122 px, 7 px), key cap lifts 7 px, name lifts 5 px, a ground ring pulses at 1.2 Hz. The hovered marker stays at ZIndex 80. | |
| A3 | Ink arc from YOU, drawn in over 0.22 s along INKWAVE's lob (`lobControl`): a dark 22 px outline at 55 %, a team-ink line (10 px, 18 px at the end of the charge), white dots every 20 px marching at 70 px/s, and a white landing ellipse ring (1.6 Hz) over an ink fill. It turns red toward an in-combat teammate. | Same rules as today: no arc while planning or closing. The arc goes to the charging pick even though every pin reads invalid while busy. |
| A8 | Ring cursor: a white ring on a dark outline, a centre dot, and a short streak (10 samples at 60 Hz, team ink lightened). It locks onto the hovered well as a dashed, turning (60°/s) team-ink ring, radius 24 → 56. It also locks onto the X: `PlayerGui.StageMapScreen.Screen.Close`, found by name and refreshed each second. The X lock has radius 64 and reaches 1.24 × the button's radius. A pick or refusal squashes it. | **D6 (hiding the OS arrow) is NOT done here.** That belongs to MapController / InputController (camera-input). Until then the OS arrow shows inside the ring. Touch has no cursor, so no ring. |
| M12 | The picked well floods with team ink over the 0.75 s charge (`PlayerConfig.SuperJump.ChargeTime`): 20 strips with a wavy surface (4 % amplitude), a shine, and 3 rising bubbles (the abilities' liquid look). The others fade to 45 % but keep their colour. Five ink blobs run down the arc, and the squash gets a kick. The flood drains in 0.25 s if the pick ends without the map closing. | The charge clock starts at the click, not at the server's Charge event (MapView doesn't get that event), so it leads by about one round trip. |
| M13 | Refused: 10 px shake (sin 62t, 0.34 s), the key cap gradient goes red for 0.5 s, and a 1.3 s toast rises above the marker: "Respawning in N", "Splatted" or "Super jumping". It switches to "Back in!" if that teammate respawns while the toast shows. | No toast for other refusals; MapController's server-reason toast still runs. |
| M14 | Respawn (Alive false → true): punch ×1.2 plus an ink burst through the ground splat, and a squash kick. | |
| M15 | `Pin.InCombat` and alive: a red pulse ring around the well at 1.4 Hz, plus the red arc and landing fill. | |
| M16 | Close: markers pop off in drop order, ×1.25 then shrinking to 0 over 0.18 s, 0.03 s apart. The gap is squeezed so the last one finishes before K reaches 0 (`closeStagger`). The splats shrink with them; YOU pops first. | This follows the plan text. tp.js's curve actually never passes ×1 (a bulging shrink). |

## InCombat read

`TargetPins.readInCombat(id)` returns
`ReplicatedStorage[Keys.Instances.CombatantsFolder][tostring(id)]:GetAttribute(Keys.CombatantAttributes.InCombat) == true`.
A missing attribute or record reads false. The attribute is written by DamageService (incombat-server stream); the
records are named by id (CombatantStore).

`TargetPins.build` resolves `Pin.InCombat` in this order:
1. `Record.InCombat`, when the caller filled it;
2. else the snapshot's optional `InCombat(id)` reader;
3. else `readInCombat`.

It is forced false for splatted teammates and for the Base. MapController's `readRecords` (camera-input's file) needs
no change. It may fill `Record.InCombat` later to keep `build` pure.

## Specs (filtered only; Edit mode)

- Baseline before any change: SuperJump/Map **51 passed / 0 failed / 0 skipped**.
- After: SuperJump/Map **67 / 0 / 0**, the 51 old ones plus 16 new in `MarkerMotion.spec`:
  - the pure curves;
  - TargetPins InCombat;
  - two MapView integration tests on a fixed clock with the live `Marker1`: open drop / splat / bob / close pop-off;
    and hover ring, key lift, arc, cursor lock, refusal shake + toast, pick flood + dim + drain, respawn burst,
    combat ring.
- SuperJump (all) **118 / 0 / 2**. Hud/DeathFlow **25 / 0 / 0**. Final re-run after cleanup: SuperJump/Map 67 / 0 / 0
  and Hud/DeathFlow 25 / 0 / 0.

## Edit-mode previews

- `preview/preview.lua` runs a real MapView (FreshRequire) on a fixed clock. It uses scenes drop / idle / hover /
  combat / pick / refuse / xlock / close, plus `cleanup`.
  - It sits beside a copy of the live InkShot StageMapScreen (title, X, version).
  - The backdrop is a flat projection of Tidewater's parts. A backgrounded Studio doesn't redraw the 3D view.
- Captured:
  - `captures/1_drop_t0.50.jpg`: markers mid-fall over their landing splats, the in-combat marker squashed with its
    red ring.
  - `captures/2_hover_t2.40.jpg`: the hovered well ring, the ink arc with its dots, the landing ring, the key cap up,
    and the red pulse on wild_spark.
- The other scenes were not captured: I wrapped up at the coordinator's request.
- All preview clones (`StarterGui.MvmPreview`, `Workspace.MvmPreviewMap`) were removed, and the edit camera is back
  at its original pose (0, 625.2, −455.4), FOV 70.

## Live checks owed (coordinator's playtest)

1. Tap M on Tidewater 5 v 5: markers drop one after another with splats, the bob starts, YOU pops. Check the drop's
   timing against the real crane (K over 0.42 s), and that the splat size reads on 16:9 and on a phone.
2. Hover: the ring, arc and landing ring, and the ring cursor locking. Hover the **X** to check the lock lands on
   `Screen.Close`, including the gui-inset conversion via AbsolutePosition.
3. Pick a live teammate: the well floods over the real charge and blobs run down the arc. Check that the flood
   neither ends early (pins must stay invalid while busy) nor hangs after the flight hand-over or a server Cancel.
4. Pick a splatted teammate: shake, red key cap, "Respawning in N"; they respawn and punch with the burst.
5. Get a teammate into combat: red pulse ring, red arc. This needs DamageService's InCombat on the record.
6. Close by M, VIEW, X, and after a pick: the pop-off finishes before the gui disables.
7. Phones: frame time while hovering or picking (CanvasGroup redraws during squash and flood; the arc is about 60 small
   frames).
8. D6: whoever owns the pointer should hide the OS arrow while the map is open. Not done in this stream.
