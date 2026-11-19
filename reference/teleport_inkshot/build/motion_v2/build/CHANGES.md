# Super Jump map camera, motion v2: build record (2026-10-16)

**The request.** "Make it so that the map can turn left, right, up and down more (like the video reference). Keep the
current UI. Just make the motion of it look better, and smoother."

**What was built.** `DESIGN.md` / `final/patch_final.lua` (the judged "Clip tray-tilt V2"), in the WIP place
(placeId 116196356143708, studio 6086cbff-4b62-455f-97ab-ed1f6d845c5e).
- Edit mode only. **No playtest was started or stopped.**
- Existing scripts were edited only with `multi_edit` exact strings. `MapDiorama.spec` was renamed to
  `MapDioramaSpecEdit` for the edit and renamed straight back.
- UI was not touched: MapView, StageMapScreen, the templates, the markers, MapCursor, PlayerConfig, InputConfig,
  InputController, CameraController, MatchHud, GameplayScreen and GameplayNew are unchanged.

## Values, before (2026-10-16 Look-to, now "V1") → after ("V2", the default)

| Knob | Before | After |
|---|---|---|
| Left / right | yaw 11° per unit x (the floor plan spins, walls stay upright) | **tray tilt (bank) 17.4° per unit x** about the flat look axis through the look point; yaw 0 |
| Up / down | pitch 5° per unit y | **13° per unit y** (low cursor = steeper) |
| Response curve | linear | linear to 0.7 (the clip's cursor reach), eased to 0.85 at the edge (C1 knee) |
| Turn at the screen edge | 11° yaw, ±5° tilt | **14.8° bank, ±11° tilt** (view pitch 44°-66°) |
| Slide | 0.17 of the way to the ground under the cursor (perspective-amplified, up to 100-150 px off the bottom) | 0.09 of the half-width per unit x, horizontal only ("Screen"); about 86 px at the 1920 px edge |
| Zoom | 0.04 | 0 |
| Filter | spring k 42 / c 12 (90 % in 0.55 s) | one-pole 0.04 s, then a critically damped spring k 256 / c 32: 50 / 90 / 99 % in 0.15 / 0.30 / 0.48 s, never past the goal |
| Touch look | the finger's absolute place (jumps at the 14 px slop) | the drag past the slop over 0.4 × screen height (no jump) |
| Crane open on a hitch | k jumps by dt | dt capped at 1/20 s (`Crane.MaxDt`) |
| Crane settle clock | `os.clock()` | frame time (`craneSince += min(dt, 0.1)`) |
| Roll during the crane | (no roll before) | the stage pose's roll rides in with the crane (`rollOf × t`); none without a bank |
| Stage-on-screen guard | none | `lookRoom`: 16 border cursors keep every stage-box corner within ±0.98 NDC, and a parked cursor's floor spot moves ≤ 64 px; the slide gives way first, then the turn |

Unchanged: pitch 55°, FOV 30, the fit band (FitX 0.92), the crane's 3° / 0.55 / 0.25 s settle, OpenTime 0.42 / CloseTime
0.34, the render priority (Camera+2), the freeze while a pick is pending or the local jump runs.

## Code changes

### `MapController.MapCamera` (pure)
- `V1_TUNING = script:GetAttribute("LookTuning") == "V1"`, read at load.
- `Look` gains `Tuning`, `Bank`, `Knee`, `PanMode`, `Smooth`, `TouchRange`, `RoomEdge`, `RoomChase`, each with
  V2 / V1 values (still frozen). `Crane.MaxDt` = 1/20 (V2), `math.huge` (V1 or Lean).
- Types: `LookPose` + `Bank`, `LookState` + `Aim`, new `LookRoom = {Turn, Pan}`.
- `place(..., bank?)`: after the lookAt, a nonzero bank rotates the rig about the flat look axis through the look point.
- New: `lookCurve`, `lookRoom`, `RoomCursors` (16), `dragTarget`, `rollOf`.
- `lookGoal(fit, c, room?)`: Bank / Pitch / Yaw through `lookCurve` × `room.Turn`; "Screen" or "Ground" pan × `room.Pan`.
- `stepLook`: the Aim one-pole per 1/240 s sub-step (Smooth 0 sets Aim = goal exactly), then the springs, on six
  channels. `restLook` / `newLook` carry Bank and Aim. `lookPose` passes the bank.
- `blend`: `roll = rollOf(stagePose)`, and the lookAt branch applies `CFrame.Angles(0, 0, roll × t)`. The ends and the
  t < 0.15 / t > 0.85 lerps are as before. Header comment updated.

### `Controllers.MapController`
- `craneArrivedAt` → `cameraRoom` (cached with the fit) + `craneSince` (frame time); `resetLook` clears `craneSince`.
- `lookCursor()` → `lookTargetNow(viewport)`: DevBridge cursor, touch `dragTarget` (V1: the finger's place), else
  the map cursor. It had no other callers (script_grep).
- `stepCamera`: `stepOpen(..., math.min(dt, Crane.MaxDt))`, `cameraRoom = lookRoom(fit, stage)` in the fit-cache block,
  the goal `lookGoal(fit, lookTargetNow(viewport), cameraRoom)` (still frozen while `pending` / `localJump`), the settle
  on `craneSince`. The Lean branch is untouched.
- `onRenderStep`: `updateCursor` now runs just before `stepCamera`, so the look uses this frame's mouse / stick.
- DevBridge `State().Look` adds `Tuning`, `Bank`, `GoalBank`, `GoalPitch`, `Room {Turn, Pan}`; `CraneOrbit` uses
  `craneSince`.

### `Tests SuperJump/Map/MapDiorama.spec`
- `(Look-to V1) turns toward the cursor…` and `(Look-to V1) springs…`: the old bodies, run only when `Tuning == "V1"`
  (in V2 they assert `Tuning == "V2"`).
- New `(Look-to V2) tips the stage toward the cursor like the clip and keeps its centre near the middle`: pins every V2
  number, then 3 stages × 4 downs × 6 cursors: rest = fit, centre goal = rest, no yaw / zoom, RightVector tips toward
  the cursor, the view turns and tilts toward it, < 20° of turn, the stage centre within 0.02 of the 0.09 slide and
  0.1 vertically.
- New `(Look-to V2) glides to the look in about a quarter of a second…`: 30 vs 144 fps within 1e-3 rad at 1/6 and 1/3 s,
  first frame < 0.03, 1/6 s in 0.5-0.75, 1/3 s in 0.88-0.98, within 1 % by frame 36, peak ≤ 1 + 1e-4, Pitch / Pan /
  Scale settle, a 5 s hitch ≤ 1.05, back within 1 % in 1 s.
- New `(Look-to V2) response curve`, `(Look-to V2) lookRoom…` (16 cursors × 72 layouts, corners ≤ 0.98 + 1e-3, chase
  ≤ 64.5 px, {1, 1} for Tidewater / TestArena ±Z at 16:9, 4:3, 21:9, 19.5:9, min Turn ≥ 0.4),
  `dragTarget follows a touch drag past the slop without a jump`, `(Look-to V2) the crane rolls the tray in…`.
- The crane-settle test also pins `Crane.MaxDt`. Header comment updated.

## Checksums (`h = (h*31 + byte) mod 2^32`, whole Source; copies in `before/` and `after/`, also `build/before|after/`)

| Script | before | after |
|---|---|---|
| StarterPlayer…Controllers.MapController | 62637 / 1183899265 | 63972 / 2101143133 |
| MapController.MapCamera | 17912 / 2422970010 | 28597 / 2555851421 |
| ServerStorage.Tests.SuperJump.Map["MapDiorama.spec"] | 34867 / 2598490206 | 49847 / 2820349995 |

The before checksums matched `code_map.md` / the camera-input after-copies (no drift).

## Checks

**Edit mode (FreshRequire of the live MapCamera, Tidewater {±100, ±176, 0..20}, Down +Z, 16:9):**
- `Look.Tuning` "V2" with no attribute; `Crane.MaxDt` 0.05.
- cursor (0.8, 0): bank 13.63°, `RightVector.Y` 0.2357.
- `lookRoom` = {1, 1} (1.4 ms).
- `rollOf(lookPose(lookGoal((1, 0))))` = 0.4314 rad.
- `stepLook` toward (1, 0.5) at 60 fps: part 0.0073 after one frame, 0.938 at 1/3 s.
- `lookCurve`: 0.5 → 0.5, 0.7 → 0.7, 1 → 0.85, −1 → −0.85, 2 → 0.85.
- **V1 rollback is bit-identical:** a `LookTuning="V1"` copy of the new module against the pre-edit module, over 3
  stages × 4 downs × 3 aspects × 7 cursors (fit, lookGoal, lookPose, 50 mixed-dt spring steps, blend at 8 points,
  craneOrbit): 68,904 comparisons, 0 differences.

**Live maps** (`ServerStorage.Maps` MapBounds; worst corner over a 64-cursor border, orbit 0 / +3° settle):

| Map | 16:9 | 19.5:9 | 4:3 | 21:9 | 16:10 | 1:1 |
|---|---|---|---|---|---|---|
| TidewaterPlaza (both teams) | {1,1} 0.934/0.952 | {1,1} 0.940/0.959 | {1,1} 0.928/0.944 | {1,1} 0.942/0.962 | {1,1} 0.932/0.949 | Pan 0.75, 0.920/0.934 |
| TestArena | {1,1} 0.924/0.946 | 0.930/0.953 | 0.918/0.938 | 0.932/0.956 | 0.921/0.943 | 0.913/0.932 |
| TestingMap | {1,1} 0.913/0.931 | 0.919/0.938 | 0.907/0.923 | 0.921/0.941 | 0.911/0.928 | 0.902/0.917 |

(All {1, 1} except Tidewater at 1:1; this matches `final/final_check.txt` exactly.)

**Specs (filtered, Edit mode):**

| Filter | Result |
|---|---|
| SuperJump/Map | 73 passed, 0 failed, 0 skipped (was 67; +6 new) |
| SuperJump/Map/MapDiorama with `LookTuning="V1"` set for the run (then cleared) | 20 / 0 / 0 |
| SuperJump/Map/MapDiorama (V2) | 20 / 0 / 0 |
| InputCamera | 195 / 0 / 0 |
| CrossPlatform | 92 / 0 / 1 skipped (as before) |
| Weapons/InspectGate | 23 / 0 / 0 |

**Visual check.** Studio was not drawing (RenderStepped 0 frames in Edit), so `screen_capture` timed out and the MCP
link dropped once (it reconnected; nothing was left half-done). Instead, the live MapCamera's settled poses (V2, and a
`LookTuning="V1"` copy) for Tidewater 16:9 were exported with every part of `ServerStorage.Maps.TidewaterPlaza` and drawn
offline (`build/preview/render.py`, flat-shaded boxes, white stage box, red 0.98 guard, yellow cross = the rest look
point, ring = the cursor), in `captures/`:
- `sheet_V2_down+Z.jpg` / `sheet_V2_down-Z.jpg`: 3 × 3 sheets laid out by cursor position. The side under the cursor
  sinks and the stage slides a little the other way; up / down tilts; every frame stays inside the guard.
- `sheet_V1_down+Z.jpg` / `sheet_V1_down-Z.jpg`: today's look for comparison; the top-row cursors push the stage off the
  bottom (the known ground-pan problem).
- Single frames `V2_cursor_*.jpg` / `V1_cursor_*.jpg` at (1,0), (0.7,0), (0.35,0), (0.5,0.5), (0,1), (−1,−1).
The temporary map clone was removed and the edit camera restored (CFrame, FOV 70, Scriptable).

## Rollbacks
1. **`MapCamera` attribute `LookTuning = "V1"`**: the first 2026-10-16 Look-to exactly (yaw 11°, pitch 5°, ground pan
   0.17, zoom 0.04, k 42 / c 12, no bank / knee / smoothing, uncapped crane dt, absolute touch). Read at load: the
   next join / play.
2. **`LookStyle = "Lean"`**: the camera before 2026-10-16 (unchanged).
3. Full revert: push `before/` (checksum-verified) over the three scripts.

Two MapController changes are not behind the attribute (they are neutral in V1): the crane settle runs on frame time
instead of `os.clock()`, and `updateCursor` runs before `stepCamera` (the look reads this frame's cursor).

## Live checks owed (coordinator, one playtest at a time)
1. Mouse to each side: the tray tilts toward the cursor (that side sinks, walls lean); low = steeper, high = flatter.
   DevBridge `State().Look`: `Tuning` "V2", `Bank` about ±14.8 at the edges, `Pitch` about ±11, `Room` {1, 1}.
2. A fast flick edge to edge: no overshoot, no jolt at the start, settles in about 0.3 s.
3. Open with the mouse already at a side, and once while facing sideways: the roll rides in with the crane, no twist at
   the end, the 3° settle still plays.
4. Hover and pick markers near the stage edge and in the far corners (snap 72 px; settled chase ≤ 64 px).
5. Pad: the stick cursor drives the same look. Touch: a right-side drag swings it with no jump at the slop, springs back
   on lift, a pin tap still jumps.
6. The freeze holds through the charge and flight.
7. Both rollback attributes (next join).

## Fix round 1 (2026-10-16): the crane cap no longer applies to the close (no strobe)

**The issue (verifier, math lens, blocking).** `stepCamera` capped the crane's dt (`Crane.MaxDt` 1/20 s) in **both**
directions. Closing, `cameraK` then fell slower than the map's `openFactor` after a frame over 50 ms in the 0.34 s close
(or at a steady frame rate under ~15 fps). The UI reached 0 while the crane was still raised, and
`throttledWhileClosed` (it only looked at `openFactor`) began skipping `onRenderStep`: on skipped frames
CameraController (Camera+1) drew the gameplay pose, and every 1/20 s (minimap shown) or 1/6 s MapController drew a
half-raised crane. The camera strobed between the two for up to about 2.5 s. V1 / before could not do this, because both
factors closed on the same dt, so `cameraK <= openFactor` always held.

**The fix** (Edit mode, `multi_edit` exact strings; `MapDiorama.spec` renamed to `MapDioramaSpecEdit` for its edit and
straight back, twice; no UI, no hot files, no playtest):
- `MapCamera`: a new pure helper `MapCamera.craneDt(dt, opening)`, which returns `min(dt, Crane.MaxDt)` while the
  crane opens and the whole `dt` while it closes. The `Crane.MaxDt` comment and the module header now say that the cap
  only applies to opening.
- `MapController.stepCamera`: `local craneOpen = openFactor > 0 and mapHeld() and not travelling`, then
  `cameraK = MapCursor.stepOpen(cameraK, craneOpen, MapCamera.craneDt(dt, craneOpen))`. Opening keeps the hitch
  protection (a 0.3 s hitch moves the crane at most 0.119 instead of 0.714). Closing is exactly as before, so
  `cameraK <= openFactor` holds again: the crane is fully down on the frame the UI closes.
- `MapController.throttledWhileClosed`, as a second safeguard: it returns false while `cameraK > 0`, so a raised crane
  always gets a full step every frame. That case can no longer arise, and the safeguard costs nothing once `cameraK` is 0.
- `MapDiorama.spec`, new test `(motion v2) caps only the opening crane, so it never trails the map's open factor after
  a hitch`:
  - It checks `craneDt` in each direction.
  - It replays MapController's order (map factor, then crane) using the real `MapCursor.stepOpen` and `craneDt` over
    10 frame-time cases: steady 60 fps; a 0.1 / 0.2 / 0.3 s hitch in the close; a 0.3 s hitch in the open, including a
    release mid-open; 30 fps with a 0.15 s hitch; steady 15 / 12 / 10 fps.
  - It asserts that crane - open <= 1e-9 on every frame, that the crane is 0 on every frame once the map is closed,
    and that the opening crane never steps more than `min(frame dt, MaxDt) / OpenTime` in one frame.
  - Against the old formula, the same replay gives crane - open = 0.147 / 0.441 / 0.735 / 0.294 / 0.392 / 0.441 in the
    hitch and slow-fps cases, so the test catches the bug. With the fix it is 0.0000.
  - The header has a line about it.
- In V1 / Lean (`MaxDt = math.huge`), `craneDt` returns `dt` both ways, so V1 is still bit-identical. The throttle
  guard is neutral there, because `cameraK <= openFactor` already held.

**Simulation** (`fix1/strobe_fix.py` → `fix1/strobe_fix.txt`; the real step order and throttle with both intervals;
"strobes" counts gameplay→crane flips after the UI closed):

| Case | uncapped (V1 / before) | capped both ways (the build) | fixed |
|---|---|---|---|
| 60 fps + 0.10 s hitch in the close | k 0 at UI close, 0 strobes | k 0.118, 2 | k 0, 0 |
| 60 fps + 0.20 s hitch in the close | 0, 0 | 0.412, 8 | 0, 0 |
| 60 fps + 0.30 s hitch in the close | 0, 0 | 0.706, 14 | 0, 0 |
| 30 fps + 0.15 s hitch in the close | 0, 0 | 0.265, 2 | 0, 0 |
| steady 12 fps / 10 fps (1/6 s throttle) | 0, 0 | 0.265 / 0.412, 1 / 2 | 0, 0 |
| 60 fps + 0.30 s hitch in the open (max crane step) | 0.714 | 0.119 | 0.119 |

Each half of the fix is enough on its own: the open-only cap with no guard gives 0 strobes and crane - open = 0, and
the guard with the old two-way cap also gives 0 strobes. Both are in.

**Checksums** (`h = (h*31 + byte) mod 2^32`, whole Source; pre-fix copies in `fix1/before/`, post-fix in `after/` and
`build/after/`; each matches live):

| Script | before fix round 1 | after fix round 1 |
|---|---|---|
| StarterPlayer…Controllers.MapController | 63972 / 2101143133 | 64304 / 1018297430 |
| MapController.MapCamera | 28597 / 2555851421 | 29477 / 1602042806 |
| ServerStorage.Tests.SuperJump.Map["MapDiorama.spec"] | 49847 / 2820349995 | 52596 / 3704455591 |
| MapController.MapCursor (read only, unchanged) | 5324 / 3002073698 | 5324 / 3002073698 |

**Specs (filtered, Edit mode, after the last edit):**

| Filter | Result |
|---|---|
| SuperJump/Map | 74 passed, 0 failed, 0 skipped (was 73; +1 new) |
| SuperJump/Map/MapDiorama (V2) | 21 / 0 / 0 |
| SuperJump/Map/MapDiorama with `LookTuning="V1"` for the run (then cleared; `craneDt(0.3, true)` = 0.3 there) | 21 / 0 / 0 |
| SuperJump | 125 / 0 / 2 skipped |
| InputCamera | 195 / 0 / 0 |
| CrossPlatform | 92 / 0 / 1 skipped (as before) |
| Weapons/InspectGate | 23 / 0 / 0 |

Edit-mode checks: both modules compile (`loadstring`). A FreshRequire of the V2 MapCamera gives `Tuning` "V2",
`MaxDt` 0.05, `craneDt(0.3, true)` = 0.05, `craneDt(0.3, false)` = 0.3 and `craneDt(0.01, true)` = 0.01. The
`LookTuning` attribute is nil afterwards, and no `MapDioramaSpecEdit` was left behind. No look, bank, pan, spring or
`lookRoom` math changed, so the earlier Edit-mode numbers, live-map table and captures still hold.

**Live check added:** close the map during a hitch, or with the frame rate capped low (for example a 0.2 s stall right
after release, or 10-12 fps). The camera should come straight back down to the gameplay view with no flicker between
the overhead and gameplay views. DevBridge `State().CameraK` should read 0 on the frame `Open` turns false.

**Rollbacks unchanged:** `LookTuning = "V1"` (the crane is uncapped there in both directions) and `LookStyle = "Lean"`.
For a full revert, push `before/`. To undo only this round, push `fix1/before/`, which has the pre-fix copies.
