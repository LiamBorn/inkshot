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

## Polish (2026-10-16): one smooth crane turn from every facing, a gliding flick, a lighter pad path, NaN guards

**The issues (verifiers of motion v2).**
1. Twist kick at the crane's end when the map opens with the cursor off-centre: the roll carry (`roll x t`) and blend's
   last lerp (e > 0.85 toward the stage rotation) both closed the last 15 % of the roll, so the turn speed stepped up
   ×1.9 at e 0.85 and then braked hard.
2. (Older than v2) opening or closing the map while facing roughly toward your own base turned the view by up to 155°
   in one frame: the world-up look-at framing flipped as the look passed over the vertical, and the t < 0.15 slerp
   crossed about 170°.
3. Flick whip: a fast mouse flick from edge to edge turned the tray at about 142°/s (a 0.1 s flick), about 4× the
   clip's fastest (its stick cursor peaks near 2.1 half-widths/s, about 36°/s of bank).
4. Gamepad double smoothing: the stick cursor is already smooth, and the extra 0.04 s one-pole plus the spring made
   the map trail the ring by about 4° and keep gliding for about 0.32 s after the stick stopped.
5. `lookGoal` / `stepLook` / `craneDt` could store NaN or inf.
6. MapController's module header still described only the first Look-to and the Lean rollback.

**What was built** (WIP, studio 6086cbff-4b62-455f-97ab-ed1f6d845c5e; Edit mode only, no playtest started or stopped;
`multi_edit` exact strings only; `MapDiorama.spec` renamed to `MapDioramaSpecEdit` for its edit and straight back; no UI,
templates, MapView, StageMapScreen, markers, MapCursor or other sessions' hot files touched). Records in `polish/`.

### `MapController.MapCamera` (pure)
- **`Crane.Path`**: "Turn" in V2, "LookAt" in V1 / Lean. `blend(..., fov?, turn?)` now returns a third value.
  - "Turn" (new, `turnBlend`): the lens travels exactly as before (position lerp, the height ahead of the travel, the
    FOV lerp). The rotation turns **once**: heading, pitch and roll (`ToEulerAnglesYXZ`) go from the gameplay camera's
    to the stage pose's together, by `craneWeight(e)`, and `CFrame.fromEulerAnglesYXZ` rebuilds it. There is no look
    point to pass over, so the vertical flip is gone, and the roll arrives with the rest (no second closing).
  - The heading takes the short way round. While the crane moves, it takes the way the `turn` argument says (the
    heading turn the previous frame returned, fed back by MapController), so a stage heading that wobbles across the
    half-turn cannot flip it mid-crane. The tray's bank alone swings the stage heading by up to about ±20°. Both ends
    (e 0 and e 1) reset it to the short way, where it changes nothing on screen. The snap to the stage pose is now at
    e = 1, not 0.999.
  - **`craneWeight(e)`** = smoothstep of the open factor behind MapCursor.ease's cubic (its inverse). The turn starts
    and stops with the crane but peaks at 1.5 instead of 3 per unit of open factor: a half-turn crane peaks at
    815°/s instead of about 1530°/s with the cubic weight (`polish/sim/crane.txt`).
  - Not a quaternion slerp: a slerp between two unrolled poses adds roll mid-crane (a half-turn about a tilted axis
    when facing the base, about 22°), which the existing "adds no roll to an untilted shot" spec forbids.
- **`Look.Slew`** 2.4 lookTarget units per second (V1: `math.huge`) and **`slewAim(aim, target, dt)`**: the look target
  moves at most `Slew x dt` per frame along the move (the length, so a diagonal is no faster). It is frame-rate
  independent (a constant speed), and V1 returns `target` itself.
- **`Look.Pad`** `{SpringK 1024, SpringC 64, Smooth 0}` (omega 32, critically damped, no one-pole; V1 nil) and
  **`stepLook(state, goal, dt, filter?)`**: the filter replaces Look's springs. New type `LookFilter`.
- **NaN / inf** (every tuning; no finite input changes). `lookGoal`: a non-finite target reads as 0, a non-finite room
  as 1, a non-finite pan as zero. `stepLook`: a non-finite pose or goal reads as rest, velocity as 0, aim as the pose,
  dt as 0. `craneDt` and `slewAim`: a non-finite dt reads as 0. `blend` (Turn): a NaN e reads as 0, a non-finite turn
  as the short way.
- The header comment describes all of this, and both rollbacks now say "with the look-at crane".

### `Controllers.MapController`
- New state `cameraAim`, `cameraSource`, `craneTurn`; `resetLook` clears the aim and the turn.
- `lookTargetNow(viewport)` also returns its source: "Dev", "Touch", "Pad" (InputController device "Gamepad"), or
  "Mouse". It has no other callers.
- `stepCamera`:
  - a NaN / inf dt reads as 0;
  - unless frozen (pending / localJump), `cameraAim` = the touch target as it was, or `slewAim(cameraAim, target, dt)`
    for the mouse / stick / DevBridge;
  - the goal uses `cameraAim`, and `stepLook(..., if source == "Pad" then Look.Pad else nil)` runs;
  - `blend(..., nil, craneTurn)` stores its third return in `craneTurn`.
- DevBridge `State().Look` adds `Aim`, `Source`, `Slew` and `CraneTurn` (degrees).
- **Issue 6:** the module header has a new bullet for motion v2 (V2's tray tilt, lookRoom, dragTarget, craneDt, the
  settle on frame time), the polish (slew, pad springs, the one-turn crane, craneTurn) and both rollbacks: LookTuning
  "V1" and LookStyle "Lean", read at load.

### `Tests SuperJump/Map/MapDiorama.spec`
- `(Look-to V2) the crane rolls the tray in…`: the roll is `roll x craneWeight(e)` on the Turn path (`roll x e` on the
  look-at path, i.e. Lean with a banked pose). On the Turn path the late check is at `ease(0.99)`, with dots > 0.9999.
- New `(motion v2 polish) the crane turns once and smoothly from every facing…`: MapController's replay (stepOpen +
  craneDt, settle, orbit, blend with the turn fed back), open, hold and close, 16 facings × 3 spots × 3 cursors × 30 /
  60 / 144 fps. It requires a peak ≤ 900°/s (≤ 250°/s facing the stage's way) and an angular acceleration
  ≤ 11000°/s². Then the turn speed is sampled densely along the open factor for 5 facings: neighbours within 3 % of
  the peak, and ×(0.9..1.1) across e 0.85.
- New `(motion v2 polish) the crane keeps its way round while the stage heading crosses the half-turn`: it faces the
  own base exactly while the cursor sweeps -0.6 → 0.6 through the open. It requires ≤ 900°/s × dt per frame with the
  turn fed back, and > 90° in a frame without it (proof that the scenario crosses).
- New `(motion v2 polish) a mouse flick glides…`: it pins Slew 2.4 and the slewAim step. An edge-to-edge 0.1 s flick at
  30 / 60 / 144 / 150 fps must peak ≤ 45°/s, never pass the goal and be 99 % there by 1.2 s, with 30 vs 150 fps within
  1°. Moves of 0.3 in 0.3 s and 0.5 in 0.4 s pass straight through (the aim is the cursor every frame, and the bank
  equals the unslewed run).
- New `(motion v2 polish) the pad's lighter springs…`: it pins Look.Pad, then replays the stick through MapCursor.stepStick
  for 0.6 s and releases it. It requires a trail ≤ 2°, within 0.1° ≤ 0.15 s after the stop, never past the ring, and
  that the mouse filter on the same stick trails more and takes > 0.25 s.
- New `(motion v2 polish) NaN and inf never reach the look or the crane` (all of the guards above).
- New `(motion v2 polish) the V1 and Lean rollbacks keep the pre-polish crane, look and springs`: in V2 it pins
  Path "Turn", Slew and Pad. With LookTuning "V1" or LookStyle "Lean" set for the run, a 172-number fingerprint (fit,
  lookGoal, stepLook, lookPose, pose, 12 blends incl. facing the own base, craneOrbit, craneDt) must match the
  pre-polish module's digests within 1e-6 (`polish/golden_before.txt`).
- The V1 / Lean branches of the new tests check `Path "LookAt"`, `Slew math.huge`, `Pad nil`. The header has a polish bullet.
- Run against the pre-polish behaviour (the after/ module with the new helpers shimmed), the five behavioural tests
  fail (154° in a frame, a 135.8° flip, no slew, a 3.74° pad trail, NaN through), so they catch the bugs.

### Numbers (Edit mode, the real modules; `polish/measurements.txt`, `polish/sim/`)

Tidewater 16:9 Down +Z. The crane covers 16 facings × 3 spots × 3 cursors, open + hold + close.

| | before | after |
|---|---|---|
| Crane, worst turn in one frame at 30 / 60 / 144 fps | 154.0 / 155.4 / 140.7° (facing the own base) | 26.9 / 13.6 / 5.7° |
| Crane, peak turn speed at 30 / 60 / 144 fps | 4620 / 9323 / 20264°/s | 808 / 815 / 816°/s |
| Crane, peak speed facing the stage's way / sideways (60 fps) | 912 / 2203°/s | 203 / 473°/s |
| Crane, peak angular acceleration at 30 / 60 / 144 fps | 140k / 571k / 2.97M°/s² | 7725 / 8664 / 9239°/s² |
| Turn speed across e 0.85 (5 facings) | ×1.86-1.92 | ×0.99 |
| Worst neighbour jump in turn speed along the crane | 58-73 % of the peak | 1.0-1.1 % |
| Heading crossing the half-turn mid-crane: worst frame at 30 / 60 / 144 fps | 135.8 / 116.1 / 64.6° | 22.4 / 11.2 / 4.7° |
| Edge-to-edge flick (0.1 s), peak speed | 139-143°/s | **41.7°/s** (clip about 36) |
| Edge-to-edge flick, peak acceleration | 1777-2036°/s² | 181-185°/s² |
| Edge-to-edge flick, 90 % / 99 % | 0.35 / 0.53 s | 0.88 / 1.09 s (a glide, like the clip's stick) |
| Normal moves, time to 90 % | | +0.000 s up to 2.34 units/s peak (0.3 in 0.3 s, 0.5 in 0.4 s); +0.017 s for 0.5 in 0.25 s; +0.05 s for 0.7 in 0.35 s or 0.4 in 0.15 s |
| Pad stick 0.6 s then released: trail at 30 / 60 / 144 fps | 3.74 / 3.96 / 4.10° | 1.15 / 1.36 / 1.49° |
| Pad: within 0.1° of the ring after the stop | 0.32-0.33 s (10 / 19 / 46 frames) | 0.10 s (3 / 6 / 15 frames) |
| Pad: past the ring | 0 | 0 |
| Pad: peak acceleration | 126-129°/s² | 253-313°/s² |

A half-turn crane (facing the own base) can't be much gentler inside the 0.42 s open, because smoothstep is already
1.5× the mean rate. The cubic-weight variant would peak at 1526°/s (25.4° a frame at 60 fps); a quaternion slerp at
1485°/s plus the added roll. The slew was chosen from 2.0 (34.8°/s, t90 1.0 s), 2.4, 2.6 (45.1°/s, 0.83 s) and 3.0
(51.9°/s, 0.75 s), and the pad omega from 24, 28, 32 and 40 (`polish/sim/flick.txt`).

### V1 / Lean: bit for bit
- Issue 2's fix is **V2 only**. LookTuning "V1" and LookStyle "Lean" keep the look-at crane exactly, including its
  known flip when facing the own base, because the rollbacks must stay identical to what they were.
- `polish/sim/compare.lua` loaded the before/ module and the live one with the same attribute and compared every
  number and CFrame component with `==`. It covers 3 stages × 4 downs × 3 aspects × 7 cursors: fit, lookRoom,
  lookGoal, MapController's loop (slewAim → lookGoal → stepLook(Look.Pad) → stepOpen / craneDt → craneOrbit →
  lookPose → blend(turn), 40 mixed-dt frames), pose, 8 facings × 21 blends, groundUnder, lookCurve, dragTarget,
  craneDt, leanTarget and stepLean.
  - LookTuning=V1: **915,804 comparisons, 0 differences**.
  - LookStyle=Lean: 905,724, 0.
  - Both: 905,724, 0.
- The NaN / inf guards are in every tuning; they only change what non-finite inputs give.

### Optional item (4:3 top-left look under the MapName / Description text): not changed
- Counting a 21 × 21 floor + roof grid inside DESIGNER_TITLE on Tidewater 4:3: the rest pose already has 30 / 882 points
  under the title, the top-left look 2 / 882 and the top look 12 / 882 (16:9: 16 / 0 / 6). The look moves points out
  of the title, not under it.
- The overlap comes from the fit band (FitTop 0.74), which is unchanged and out of scope. A smaller pitch-up would not
  help (`polish/sim/title.txt`).

### Checksums (`h = (h*31 + byte) mod 2^32`, whole Source; `polish/before|after/`, `polish/checksums.txt`; all match live)

| Script | before polish | after polish |
|---|---|---|
| StarterPlayer…Controllers.MapController | 64304 / 1018297430 | 67290 / 4283698849 |
| MapController.MapCamera | 29477 / 1602042806 | 36864 / 2696294044 |
| ServerStorage.Tests.SuperJump.Map["MapDiorama.spec"] | 52596 / 3704455591 | 75271 / 3399706774 |
| MapController.MapCursor (read only) | 5324 / 3002073698 | unchanged |

The before checksums matched the values handed over (no drift).

### Specs (filtered, Edit mode, after the last edit)

| Filter | Result |
|---|---|
| SuperJump/Map | 80 passed, 0 failed, 0 skipped (was 74; +6 new) |
| SuperJump/Map with `LookTuning="V1"` for the run (then cleared) | 80 / 0 / 0 |
| SuperJump/Map with `LookStyle="Lean"` for the run (then cleared) | 80 / 0 / 0 |
| SuperJump | 131 / 0 / 2 skipped |
| InputCamera | 195 / 0 / 0 |
| CrossPlatform | 92 / 0 / 1 skipped (as before) |
| Weapons/InspectGate | 23 / 0 / 0 |

Both attributes are nil afterwards, and no `MapDioramaSpecEdit` was left behind. Both live modules compile.

### Live checks owed (coordinator, one playtest at a time)
1. Open and close the map while facing your own base, and while facing sideways, with the cursor at a side. The view
   should swing round in one smooth turn (no flip), and the tray's tilt should arrive with it (no twist at the end).
   DevBridge `State().Look.CraneTurn` should read about ±180 facing the base, and the short way once settled.
2. Flick the mouse from edge to edge. The tray should glide over about 0.9 s without whipping; `Look.Aim` trails the
   cursor at 2.4 units/s. Ordinary moves onto a marker should feel as before.
3. On the pad, push the stick and let go. The map should stay on the ring and stop with it (`Look.Source` "Pad").
4. On touch, a right-side drag behaves as in motion v2 (no slew, `Source` "Touch").
5. Both rollbacks (next join): `LookTuning="V1"` and `LookStyle="Lean"` give the look-at crane again.

**Rollbacks unchanged:** `LookTuning = "V1"`, `LookStyle = "Lean"`. To undo only the polish, push `polish/before/`
(checksum-verified; it is the same as `after/` of fix round 1).

## Polish fix round 1 (2026-10-17): the crane keeps the stage in frame, and a Super Jump launch closes it the short way

**The issues (verifiers of the polish, both blocking).**
1. *Smoothness.* The Super Jump close could spin the long way round, about 250-300° in 0.34 s. At Launch, MapController
   turns on CameraController's flight mode and closes the map, so the crane closes while the flight camera damps its yaw
   toward the landing (`CameraConfig.Flight.YawRate` 3.5/s). The polish crane fixed its way round at the last hold frame
   (the short way relative to the gameplay yaw at launch) and then kept it. When the flight camera turned the other way,
   the view went all the way round.
2. *Specs / usability.* The polish crane ("Turn": heading, pitch and roll blended in Euler angles by craneWeight) no
   longer kept the stage in frame during the open and close, from every facing. The lens climbed on the cubic ease plus
   the RISE lead while the view still looked out over the stage, then tipped down in the last third. On screen the stage
   sank to or below the bottom edge and came back. No spec checked the framing.

**What was built.** WIP, studio 9708c834-f01f-40b7-b11e-6da3fd6e0874 (the id changed: Studio was closed for about 80
minutes mid-round and reopened by the user; the live checksums still matched the polish after-copies before any edit).
- Edit mode only. No playtest was started or stopped.
- Existing scripts were edited only with `multi_edit` exact strings. `MapDiorama.spec` was renamed to
  `MapDioramaSpecEdit` for its edits and renamed straight back (twice).
- Not touched: UI, templates, MapView, StageMapScreen, markers, MapCursor, CameraController, CameraConfig (only read),
  InputConfig, InputController, MatchHud, GameplayScreen, GameplayHUDNew, WeaponController.
- Records are in `polish/fix1/`: `before/` copies, the exact edit pairs (`edits/*.json`, built by `edits_*.py`), the sims
  (`sim/`), `measurements.txt` and `checksums.txt`. The after copies are in `polish/after/` (which now holds this round)
  and `polish/fix1/after/`.

### `MapController.MapCamera` (pure)
- **`Crane.Path` "Arc"** (V2) replaces the polish build's "Turn". V1 and Lean still use "LookAt", unchanged. `arcBlend`
  keeps the look-at crane's framing without its flip:
  - The look point slides from `Crane.Ahead` (150) studs in front of the gameplay view to the stage's look point. Its flat
    distance and height are lerped, and the lens climbs ahead of its travel exactly as before (`RISE`), so the camera
    looks down at the stage while it climbs.
  - The look point goes **round** the lens. Its heading turns from the gameplay camera's yaw to the stage pose's yaw,
    taking the short way, or mid-crane the way the fed-back `turn` says (as in the polish). So it never passes over the
    lens, and facing the own base never flips the view.
  - The heading **leads** the crane the way the look-at crane's does (the stage look's flat length over
    `Crane.LeadFrom` 96 studs, at most `Crane.LeadMax` 4), so a sideways view turns toward the stage early. From
    `Crane.BigTurn` 60° it leads less, reaching plain craneWeight smoothstep at `Crane.FullTurn` 180°, so a half-turn
    swings round evenly at the polish build's speed.
  - The look point starts farther than 150 studs when the view would otherwise tip down more than `Crane.TipMax` 4 rad
    per unit of crane at the start. This happens with a gameplay view looking up or on a big stage.
  - The lens, the look's height and distance, the roll and the field of view run on the new **`craneEase(e)`**: quintic
    smootherstep of the open factor behind the cubic. It has zero acceleration at both ends (no jolt), peaks at 1.875
    per unit of open factor (the cubic peaks at 3), and the roll arrives with the rest (no late twist).
  - It is exact at both ends and returns the heading turn as before.
- **`closeTurn(gameplay, stagePose, gameplayTurn)`**: the `turn` to seed for a crane that closes while the gameplay
  camera itself turns `gameplayTurn`. It picks the way round from the stage heading that ends where the gameplay camera
  will be. A NaN turn reads as the short way.
- **`flightTurn(gameplay, from, to, rate, minDistance, seconds)`**: how far CameraController's flight yaw turns in
  `seconds` (dampAngle toward the landing heading, the short way, beyond `minDistance`). Non-finite input gives 0.
- `craneWeight` is unchanged (it now drives the big-turn heading). The header and the blend / Crane comments describe
  the Arc crane and the seed.

### `Controllers.MapController`
- It requires `ReplicatedStorage.Shared.Config.CameraConfig` (read only).
- New state `craneLaunchSeeded`, reset on every frame that is not travelling.
- New `launchTurn(gameplay)`: `MapCamera.flightTurn` from the root part to `localJump.To` with `CameraConfig.Flight`
  over the rest of the close (`cameraK x MAP.CloseTime`).
- `stepCamera`: on the first travelling frame (the Launch close), while the crane is up, it sets
  `craneTurn = MapCamera.closeTurn(camera.CFrame, pose, launchTurn(camera.CFrame))` once, before blend. This only happens
  when `Crane.Path ~= "LookAt"`. In V1 and Lean the blend ignores the turn, so nothing changes there.
- DevBridge `State().Look.LaunchSeeded` was added. The module header has a fix-round sentence.

### `Tests SuperJump/Map/MapDiorama.spec`
- The polish tests now gate on Path "Arc":
  - The roll test expects `roll x craneEase(e)`.
  - The turns-once test keeps the 900°/s peak and every other check. Its bound facing the stage's way rises 250 → 500°/s
    (measured about 400) and its acceleration bound 11000 → 16000°/s² (measured about 13400). The reason: the Arc crane
    tips the view down with the climbing lens to keep the stage framed.
  - The NaN test also checks `craneEase(NaN) = 0`.
  - The rollback test expects "Arc" in V2.
- New: `(motion v2 polish fix) the crane keeps the stage in frame as it climbs from the stage's way or sideways`.
  - It pins Ahead / TipMax / LeadFrom / LeadMax / BigTurn / FullTurn.
  - Setup: Tidewater and TestArena 16:9, 3 spots, facings 0 / ±22.5 / ±45 and ±90, cursors (0, 0) and (1, 0), the open at
    60 fps.
  - From k 0.4 on, the stage centre must be on screen in every frame.
  - The whole box must be on screen in at least 55 % (the stage's way) / 45 % (sideways) of the moving open's frames
    (k 0.25..1). Measured: Tidewater 66 / 54 %, TestArena 60 / 48 %. The Turn crane got 25-26 % and 11-44 frames with the
    centre off screen in each group, so it fails this test. The look-at crane got 70-74 %.
- New: `(motion v2 polish fix) a Super Jump launch closes the crane the short way while the flight camera turns toward
  the landing`.
  - It checks `closeTurn` / `flightTurn` in every tuning.
  - In V2 it replays MapController's launch close with the flight camera from `CameraConfig.Flight` (yaw damped toward
    the landing, pitch toward PitchStart, rising 60 studs/s). Grid: 24 facings x 12 landings x 2 cursors at 30 / 60 / 144
    fps.
  - With the seed, every close must turn at most 60° more than the direct turn. Without it, some closes must go the long
    way (proof that the scenario bites).
  - The flightTurn exactness check uses 1e-5, because lookAt's yaw is π only to about 1e-7.

### Numbers (Edit mode, the real modules; `polish/fix1/measurements.txt`, Python cross-checks in `polish/fix1/sim/`)

Tidewater 16:9 Down +Z. The polish crane ("Turn", before) against this round ("Arc", after); "look-at" is the pre-polish
crane.

| | look-at | Turn (before) | Arc (after) |
|---|---|---|---|
| Whole stage box on screen during the open (k 0.25..1), facing the stage's way / sideways / own base | 74 / 70 / 71 % | 26 / 24 / 21 % | **68 / 56 / 32 %** |
| Stage centre on screen from k 0.4, facing within 45° and sideways (worst open) | 100 % | 60-93 % | **100 %** |
| Lowest stage-centre y (NDC) facing the stage's way / sideways | -0.69 / -4.7 | -1.11 / -9.0 | -0.69 / -1.99 |
| Crane worst frame at 30 / 60 / 144 fps | 154 / 155 / 141° | 26.9 / 13.6 / 5.7° | 27.0 / 13.5 / 5.7° |
| Crane peak speed at 30 / 60 / 144 fps | 4620 / 9323 / 20264°/s | 808 / 815 / 816°/s | 811 / 813 / 814°/s |
| Crane peak speed facing the stage's way / sideways (60 fps) | 1091 / 2203°/s | 240 / 473°/s | 468 / 706°/s |
| Crane peak acceleration at 30 / 60 / 144 fps | 140k / 571k / 2.97M°/s² | 7725 / 8664 / 9221°/s² | 11913 / 13079 / 13404°/s² |
| Neighbour speed jump along the crane / step across e 0.85 | 58-73 % / ×1.9 | 1.0-1.1 % / ×0.99 | 1.1-1.7 % / ×0.97-0.99 |
| Heading crossing the half-turn mid-crane, worst frame at 30 / 60 / 144 fps | 136 / 116 / 65° | 22.4 / 11.2 / 4.7° | 21.6 / 10.9 / 4.5° |
| Launch close (1728 per frame rate): long-way closes at 30 / 60 / 144 fps | | 77 / 80 / 78 | **0 / 0 / 0** (80 without the seed) |
| Launch close: worst extra path | | 234-236° | 24-30° |
| Launch close: worst frame at 30 / 60 / 144 fps | | 44.8 / 22.5 / 9.4° | 34.7 / 17.4 / 7.3° |

- Framing costs some speed when facing the stage's way or sideways. To keep the stage in view the view has to tip down
  as the lens climbs. That is 468 / 706°/s at 60 fps, against the Turn crane's 240 / 473 and the look-at crane's
  1091 / 2203.
- The overall peak (the half-turn) is unchanged at about 813°/s. The peak acceleration rose from 8.7k to 13.1k°/s² at
  60 fps (the look-at crane: 571k).
- The quintic `craneEase` and `TipMax` were chosen so the acceleration stays the same at every frame rate (no jolt at
  either end). Plain smoothstep gave 14.7k / 18.5k at 60 / 144 fps.
- Alternatives compared in `sim/` (`frame.py`, `tune.py`, `final2.py`):
  - look-ahead 48 / 96 / 120 / 150 / 250
  - lead caps 3-6
  - BigTurn 30-90°
  - the cubic, smoothstep and quintic profiles
  - a decoupled lead distance
- Other stages and camera angles (Python port; it matched Studio to the digit on the Tidewater runs, 60 fps):
  - TestArena: 822°/s, 10.9k°/s².
  - A 440 x 120 stage: 816°/s, 12.2k°/s².
  - Gameplay camera looking 30° up: Arc 1007°/s and 14.9k°/s², 16.8° a frame (Turn: 876°/s, 9.3k°/s²). This is the one
    case over 900°/s: an 85° tip plus a turn inside 0.34 s.
  - Gameplay camera looking 50° down: Arc 813°/s, 11.3k°/s².

### V1 / Lean: still bit for bit
`polish/sim/compare.lua` compared every number and CFrame component with `==`. It loaded the pre-polish module
(`polish/before/`) and the polish build (`fix1/before/`) against this round's module, each with the attribute:
- LookTuning=V1: 915,804 comparisons, 0 differences against each.
- LookStyle=Lean: 905,724, 0 against each.
- Both attributes: 905,724, 0 against each.

The spec's golden fingerprints also pass with each attribute set. MapController's seed only runs on the Arc path.

### Checksums (`h = (h*31 + byte) mod 2^32`, whole Source; `polish/fix1/checksums.txt`; each matched live after the edits)

| Script | before this round | after this round |
|---|---|---|
| StarterPlayer…Controllers.MapController | 67290 / 4283698849 | 69413 / 839201849 |
| MapController.MapCamera | 36864 / 2696294044 | 42173 / 2642650410 |
| ServerStorage.Tests.SuperJump.Map["MapDiorama.spec"] | 75271 / 3399706774 | 85303 / 1930163098 |
| MapController.MapCursor (read only) | 5324 / 3002073698 | unchanged |

### Specs (filtered, Edit mode, after the last edit)

| Filter | Result |
|---|---|
| SuperJump/Map | 82 passed, 0 failed, 0 skipped (was 80; +2 new) |
| SuperJump/Map with `LookTuning="V1"` for the run (then cleared) | 82 / 0 / 0 |
| SuperJump/Map with `LookStyle="Lean"` for the run (then cleared) | 82 / 0 / 0 |
| SuperJump | 133 / 0 / 2 skipped (was 131) |
| InputCamera | 195 / 0 / 0 |
| CrossPlatform | 92 / 0 / 1 skipped (as before) |
| Weapons/InspectGate | 23 / 0 / 0 |

The first SuperJump/Map run failed one new check: the flightTurn exactness at 1e-9. The spec's tolerance was moved to
1e-5 (lookAt's yaw is π only to about 1e-7). The code was not changed.

After the run, both attributes are nil, no `MapDioramaSpecEdit` is left behind, and the temporary DevTools attribute
was removed. All three live sources are string-equal to `polish/fix1/work/` and compile. The MCP link dropped once while
the wider filters ran; Studio's log shows each filter's result line, and the link came back.

### Live checks owed (coordinator, one playtest at a time; the user should look at the crane before accepting it)
1. **Look at the crane first.** Open and close the map facing the stage's way, sideways (cursor centred, then at a side)
   and toward your own base. The view should tip down onto the stage as it climbs, with the stage centre never leaving
   the screen after the first ~40 % of the open. Facing the base, it should swing round once (no flip). There should be
   no jolt at the start or end, and the tray's tilt should arrive with the shot (no late twist).
2. **Super Jump** to a teammate while facing away from them and toward your own base (for example, the landing
   behind-left of you), and again with the landing on the other side. The map should close into the flight with the
   view turning the short way toward the landing, never spinning round. DevBridge `State().Look.LaunchSeeded` should be
   true during the close, and `CraneTurn` should end near the flight camera's heading.
3. Open the map while looking up at the sky, and on TestingMap / TestArena. Expect a quick but continuous tip-down.
4. Recheck the polish items: the flick glide, the pad ring, touch drags, the freeze through the charge / flight, and no
   strobe on a closing hitch.
5. Both rollbacks on the next join: `LookTuning="V1"` and `LookStyle="Lean"` should give the look-at crane
   (Path "LookAt"). `LaunchSeeded` stays false there.

**Rollbacks unchanged:** `LookTuning = "V1"`, `LookStyle = "Lean"`. To undo only this round, push `polish/fix1/before/`
(checksum-verified; it is the polish build). To undo the polish as well, push `polish/before/`.

## Polish 2 (2026-10-16): the look-at crane's framing without its flip or twist, a stiffer mouse, an unslewed DevBridge cursor

**The starting point.** The task named the polish build (MapController 67290, MapCamera 36864, spec 75271) as live. By the
time this round pulled the scripts (22:38), another session was still finishing "Polish fix round 1" (the "Arc" crane and
the launch seed, above): it renamed the spec, pushed it and wrote its record at 22:46. This round waited until that
session's edits had stopped. It then took fix round 1 as its before (MapController 69413 / 839201849, MapCamera
42173 / 2642650410, spec 85303 / 1930163098; string-equal to `polish/fix1/after/`), and edited nothing until then.

**The decision (verifiers of the polish).**
- A. Go back to the look-at crane's framing, the polish build's `before/` blend, and remove only its two defects:
  - the twist kick (the roll closed twice);
  - the flip when the look passes over the vertical.
  The view must turn no more than about 25° per frame at 60 fps from any facing, and the stage must stay framed.
- B. Seed the Super Jump close's way round. Fix round 1 already did this (`closeTurn` / `flightTurn`, seeded once per
  launch), so it is kept as it is.
- C. Stiffer springs for the mouse.
- D. The DevBridge cursor is not slewed.
- E. Optional: a smooth crane reversal.
- F. Specs for all of the above.

**What was built.** WIP, studio 9708c834-f01f-40b7-b11e-6da3fd6e0874.
- Edit mode only. No playtest was started or stopped.
- Existing scripts were edited only with `multi_edit` exact strings. Each push was checked by checksum against the work
  copy.
- `MapDiorama.spec` was renamed to `MapDioramaSpecEdit` for its edits and renamed straight back.
- Not touched: UI, templates, MapView, StageMapScreen, markers, MapCursor, CameraController, CameraConfig (read only),
  InputConfig, InputController, MatchHud, GameplayScreen, GameplayHUDNew and WeaponController.
- Records are in `polish2/`:
  - `before/` and `after/`, with `checksums.txt`;
  - the edit pairs, in `edits/*.json`, built by `edits/edits_*.py` through `edits/apply.py`;
  - the Studio harness and its results, in `sim/` (`measure2.lua`, `mouse2.lua`, `compare2.lua`, `*.txt`);
  - the Python design sims, in `sim/p2*.py` (they reuse `cam.py` and fix round 1's `frame.py`);
  - `measurements.txt`.

### `MapController.MapCamera` (pure)
- **`Crane.Path` is "Framed"** in V2. V1 and Lean still use "LookAt", unchanged. `framedBlend` replaces fix round 1's
  `arcBlend`. The Arc knobs (`Ahead`, `TipMax`, `LeadFrom`) and `craneEase` are gone; nothing else used them (script_grep).
  It keeps the look-at crane's own geometry:
  - The lens is lerped by e and climbs ahead of its travel by `RISE`.
  - The look point slides from `LookAhead` (48) studs in front of the gameplay view to the stage's look point, also by e.
  - The field of view is lerped by e.

  The view is built from a heading, a pitch and a roll (`fromEulerAnglesYXZ`) instead of world-up `lookAt`:
  - **Heading.** It follows the look point's flat direction from the lens, which is the chord between the look-ahead's
    flat offset and the stage look's. That is exactly the look-at crane's heading. It turns from the gameplay heading to
    the stage pose's:
    - it takes the short way, or mid-crane the fed-back `turn` (as in the polish), and the launch seed still applies;
    - its lead (the stage look's flat length over the look-ahead's) is capped at **`Crane.LeadMax` 4** (the look-at
      crane's own is about 9 on Tidewater);
    - from **`Crane.BigTurn` 90°** to **`FullTurn` 135°** it blends to craneWeight's even turn, and the look point's
      flat distance blends from the chord to the polar length. So facing the own base, the look point goes round the
      lens instead of over it, and the view no longer flips.
  - **Pitch.** It is the look direction's elevation. If the gameplay view looks up (**`Crane.UpFrom` -15°** to
    **`UpTo` 30°**), it blends to craneWeight's even tip. Otherwise the lens passing the look point's height swung the
    view more than 100° in a few frames, and fix round 1's Arc reached 28.5° a frame there.
  - **Roll.** It goes from the gameplay camera's roll to the stage pose's by `craneWeight`, once, with no slerp joins.
    The look-at crane's e 0.15 and e 0.85 lerps are gone, and the late lerp was the one that closed the roll a second time.
  - It is exact at both ends, and it snaps to the stage pose at e = 1 (the look-at crane snapped at 0.999).
- **`Look.Mouse`** `{SpringK 1024, SpringC 64, Smooth 0}` in V2 (omega 32, critically damped; nil in V1).
- **`aimFor(source, aim, target, dt)`**: the mouse and the stick slew (`slewAim`); a touch drag and the DevBridge cursor go
  straight through.
- **`lookFilter(source)`**: "Pad" → `Look.Pad`, "Mouse" and "Dev" → `Look.Mouse`, "Touch" → nil (Look's own springs).
  In V1 it returns nil for every source.
- The header, the `Crane` comments, `craneWeight`'s comment and blend's comment describe all of this.

### `Controllers.MapController`
- `stepCamera`:
  - `cameraAim = MapCamera.aimFor(source, cameraAim, target, dt)` (**D**: the DevBridge cursor is no longer slewed, so
    capture recipes are not half-turned);
  - `stepLook(..., MapCamera.lookFilter(source))` (**C**);
  - the launch seed's comment now names the "Framed" path. Its code (`Path ~= "LookAt"`) is unchanged.
- DevBridge `State().Look.Filter` is "Mouse", "Pad" or "Look".
- The module header has a polish 2 sentence.

### `Tests SuperJump/Map/MapDiorama.spec` (31 tests in the file, +2)
- `gameplayFacing` takes an optional pitch.
- The roll test: on "Framed" the roll is `roll x craneWeight(e)`.
- **Crane continuity** (the turns-once test, now on "Framed"):
  - grid: 16 facings x 3 spots x 3 cursors x gameplay pitch **-60 / -12 / +30 / +66** x 30 / 60 / 144 fps, with the turn
    fed back;
  - bounds: peak ≤ 1300°/s (under 22° a frame at 60 fps), ≤ 800°/s facing the stage's way, and ≤ 32000°/s²;
  - a dense speed sweep along the open factor at pitch -12 and +66, with neighbours within 3 % of the peak and ×0.9-1.1
    across e 0.85.
- The way-round test (cursor sweeping across the half-turn) and the launch close's way-round replay now gate on "Framed".
  The replay needs path ≤ direct + 60° with the seed, and some long-way closes without it.
- **Crane framing** (Tidewater and TestArena 16:9; 3 spots; facings 0, ±22.5, ±45 and ±90; two cursors):
  - It pins `LeadMax`, `BigTurn`, `FullTurn`, `UpFrom` and `UpTo`.
  - The stage centre must be on screen in every frame from k 0.4.
  - The whole box must be in view in at least **65 %** of the open's frames facing the stage's way and **60 %** sideways
    (before: 55 / 45). The look-at crane gets 70-74 %, the Arc 48-66 % and the Turn 25 %.
- The flick test replays MapController's mouse path: `aimFor("Mouse")` and `lookFilter("Mouse")`.
- The pad test now calls its comparison filter Look's own springs, which a touch drag uses now.
- The NaN test:
  - `stepLook` with `Look.Mouse` on bad input;
  - `aimFor` for every source with a non-finite target;
  - the "Framed" crane's NaN e and turn. The `craneEase` line is gone.
- The rollback test: V2 expects Path "Framed" and `Look.Mouse`; V1 expects no `Mouse`.
- **New: `(motion v2 polish 2) the mouse's springs follow the cursor about 60 ms behind and hide a 3 px jitter; the
  DevBridge cursor is not slewed`.**
  - In every tuning: `aimFor` passes Dev and Touch straight through and slews Mouse and Pad, and `lookFilter("Touch")` is
    nil.
  - In V1, every filter is nil.
  - In V2:
    - it pins `Look.Mouse` and the filter for each source;
    - a clip-speed sine sweep (0.6 sin(πt)) at 30 / 60 / 144 fps must lag the cursor's bank by 30-75 ms, while Look's own
      springs lag more than 120 ms;
    - a ±3 px every-frame jitter at 60 / 144 fps must move the bank less than 0.01° (peak to peak).
- **New: `(motion v2 polish 2) MapController feeds the crane's turn back and picks the look's aim and springs by source`.**
  It is a source contract, read in Edit mode and skipped where Source can't be read. It checks that:
  - lookTargetNow returns "Dev", "Touch", "Pad" and "Mouse";
  - `aimFor` and `lookFilter(source)` are called;
  - blend gets `craneTurn` and `craneTurn = turn` follows it;
  - the launch seed's `closeTurn` is there;
  - the old inline choices are gone.
- The header has a polish 2 bullet.
- The new checks catch the earlier builds, by the numbers below:
  - The Arc fails the turn test at pitch +66 (1708°/s) and the sideways framing (48-54 %).
  - The Turn fails the framing.
  - The old mouse filter fails the lag (150 ms).

### Numbers (Edit mode, the real modules; `polish2/measurements.txt`, `polish2/sim/*.txt`)

The crane setup: Tidewater 16:9, Down +Z, 16 facings x 3 spots x 3 cursors x gameplay pitch -60..+66, open + hold + close.

| | look-at (pre-polish) | Turn (polish) | Arc (fix round 1) | **Framed (polish 2)** |
|---|---|---|---|---|
| Crane, worst turn in one frame at 30 / 60 / 144 fps | 154.5 / 158.2 / 141.9° | 31.9 / 16.0 / 6.7° | 51.5 / 28.5 / 12.0° | **35.1 / 17.7 / 7.5°** |
| Crane, peak speed | 4635-20429°/s | 957-963 | 1545-1733 | **1052-1084** |
| Crane, peak acceleration | 143k-3.0M°/s² | 9.2k-11.6k | 27.9k-36.2k | **16.4k-24.9k** |
| 60 fps, the stage's way / sideways / own base | 2728 / 3263 / 9491°/s | 570 / 732 / 960 | 1589 / 1686 / 1708 | **626 / 1060 / 960** |
| Whole box in view, Tidewater: way / sideways / own base | 72.5 / 70.2 / 70.8 % | 26.1 / 25.0 / 23.7 % | 66.3 / 53.5 / 33.3 % | **73.0 / 67.1 / 30.7 %** |
| Whole box in view, TestArena | 73.7 / 70.2 / 66.7 % | 25.8 / 24.6 / 23.7 % | 60.0 / 48.2 / 31.3 % | **73.2 / 66.7 / 29.8 %** |
| Stage centre off screen from k 0.4 (the stage's way + sideways) | 0 / 630 | 55-60 / 630 | 0 / 630 | **0 / 630** |
| Turn speed across e 0.85 / worst neighbour jump | ×1.86-1.93 / 58-79 % | ×0.99 / 1.1 % | ×0.97-0.99 / 1.7 % | **×0.98-1.00 / 2.1 %** |
| Launch close (576 per frame rate): closes over direct + 60° | (not measured) | 56 at 60 fps (no seed) | 0 / 0 / 0 | **0 / 0 / 0** (56 without the seed) |
| Launch close: worst extra path | (not measured) | 220° | 24-29° | **32-38°** |
| Launch close: worst frame (with the flight camera's own turn) | | 22.5° at 60 fps | 34.4 / 17.3 / 7.2° | **43.7 / 22.2 / 9.5°** |

- Framing is back to the look-at crane's when facing the stage's way, and within 3 points of it sideways. The stage
  centre stays on screen from k 0.4.
- In the k 0.4-0.6 band the stage centre sits at y -0.09..0.38 (look-at -0.06..0.43) facing the stage's way and
  -0.31..0.40 sideways.
- Facing the own base is the one place the framing is lower (30 %). The look-at crane framed it by flipping 155° in one
  frame. A continuous half-turn at no more than about 22° a frame needs about 0.25 s, and the specs do not ask for that
  facing.
- The price of the look-at framing is speed. The view tips down onto the stage while the lens starts climbing, and a
  sideways view turns toward the stage early. That peaks at about 1060°/s (17.7° a frame at 60 fps), against the Turn's
  960, and it is about 9× calmer than the look-at crane.
- `LeadMax` 4 was chosen from 6 / 4 / 3 / 2 and `BigTurn` 90° from 60 / 90 (`sim/p2h.py`):
  - BigTurn 60 cuts the sideways framing to 60 % (a 37 % worst run);
  - LeadMax 4 lowers the launch close's worst frame from 23.9° to 22.2° and costs 0.4 points of sideways framing.

**The mouse** (Tidewater 16:9, slewed at 2.4 units/s; `sim/mouse.txt`):

| | before (Look's own k256 / c32 / 0.04) | after (`Look.Mouse` k1024 / c64 / 0) |
|---|---|---|
| Lag behind the clip's own cursor trace at 30 / 60 / 144 fps | 142 / 146 / 153 ms | **42 / 50 / 56 ms** |
| RMS to the cursor's own bank | 2.97-3.25° | 0.99-1.28° |
| Sine sweep 0.6 sin(πt) at 60 fps | 150 ms | **50 ms** |
| Edge-to-edge flick in 0.1 s: peak / acceleration | 41.7°/s / 181-185°/s² | 41.8°/s / 290-301°/s² |
| Flick: 90 % / 99 % | 0.87 / 1.09 s | 0.77 / 0.89 s (never past the goal) |
| ±3 px jitter every frame: bank peak to peak | 0.0001° | **0.0037°** (60 fps), 0.0009° (144 fps); the cursor's own is 0.109° |
| The stick through the mouse's springs: trail / settle | 3.74-4.10° / 0.32 s | the pad's: 1.15-1.49° / 0.10 s |

- `Look.Pad` is unchanged, and the pad numbers are identical to before.
- A touch drag keeps Look's own springs (no slew), as before.

**E (crane reversal): not built.** Ramping the crane's dk/dt through 0 over 0.07 s at a release mid-open leaves the crane
0.186 of open factor above the map's (the map closes 0.206 in the ramp, the crane 0.020). The crane would then come
down about 63 ms after the UI. That breaks fix round 1's `cameraK <= openFactor` invariant (the no-strobe fix) and its
spec, and a catch-up would change `CloseTime`. It is left for a later round if the live check asks for it.

### V1 / Lean: still bit for bit
`polish2/sim/compare2.lua` compares every number and CFrame component with `==`. It extends `polish/sim/compare.lua`
with MapController's look path for each source: Mouse, Pad, Touch and Dev, the old inline choice against
`aimFor` / `lookFilter`, and blend with the turn fed back.
- LookTuning=V1, LookStyle=Lean and both together: **2,125,426 comparisons each, 0 differences**, against fix round 1 and
  against the polish build.
- Against the pre-polish module there is 1 difference each: the `Crane.Path` field, which did not exist then.
- The spec's V1 and Lean fingerprints pass with each attribute set.

### Checksums (`h = (h*31 + byte) mod 2^32`, whole Source; `polish2/checksums.txt`; each matched live after the edits)

| Script | before this round (= fix round 1) | after this round |
|---|---|---|
| StarterPlayer…Controllers.MapController | 69413 / 839201849 | 70313 / 3320022876 |
| MapController.MapCamera | 42173 / 2642650410 | 43877 / 4109152438 |
| ServerStorage.Tests.SuperJump.Map["MapDiorama.spec"] | 85303 / 1930163098 | 94610 / 2912593314 |
| MapController.MapCursor (read only) | 5324 / 3002073698 | unchanged |

### Specs (filtered, Edit mode, after the last edit)

| Filter | Result |
|---|---|
| SuperJump/Map/MapDiorama | 31 passed, 0 failed, 0 skipped |
| SuperJump/Map | 84 / 0 / 0 (was 82; +2 new) |
| SuperJump/Map with `LookTuning="V1"` for the run (then cleared) | 84 / 0 / 0 |
| SuperJump/Map with `LookStyle="Lean"` for the run (then cleared) | 84 / 0 / 0 |
| SuperJump | 135 / 0 / 2 skipped (was 133) |
| InputCamera | 195 / 0 / 0 |
| CrossPlatform | 92 / 0 / 1 skipped (as before) |
| Weapons/InspectGate | 23 / 0 / 0 |

After the runs, both attributes are nil and no `MapDioramaSpecEdit` is left behind. All three live sources are
string-equal to `polish2/work/` (= `polish2/after/`) and compile.

### Live checks owed (coordinator, one playtest at a time)
1. **The crane.** Open and close the map facing the stage's way, sideways and toward your own base, with the cursor
   centred and then at a side. Also try once while looking up at the sky.
   - Facing the stage's way and sideways, the view should tip down onto the stage as the lens climbs, as the old crane
     did, and the stage should stay on screen from about 40 % of the open.
   - Facing the base, it should swing round once with no flip.
   - The tray's tilt should ride in with the shot, with no twist at the end and no jolt anywhere.
   - DevBridge `State().Look.CraneTurn` should be continuous.
2. **Super Jump** while facing away from the landing: the close should turn the short way (`LaunchSeeded` true).
3. **Mouse.** Sweep slowly: the tray should follow the cursor almost at once (about 50 ms). Flick edge to edge: it
   should still glide (about 0.9 s). Rest the hand on the mouse: no visible shimmer. `State().Look.Filter` should be
   "Mouse".
4. **Pad and touch** as before: `Filter` "Pad" and "Look". A right-side drag is not slewed.
5. **DevBridge `Cursor(...)`**: the look should reach the cursor's full turn within about 0.2 s (`Source` "Dev",
   `Aim` equal to the cursor).
6. Both rollbacks on the next join: `LookTuning="V1"` and `LookStyle="Lean"` should give the look-at crane (Path
   "LookAt") and Look's own springs for every source (`Filter` "Look").

**Rollbacks unchanged:** `LookTuning = "V1"`, `LookStyle = "Lean"`. To undo only this round, push `polish2/before/`
(checksum-verified; it is fix round 1's Arc). To go back further, push `polish/fix1/before/` (the polish build) or
`polish/before/` (pre-polish).

## Polish fix round 2 (2026-10-17): a Super Jump launch mid-crane keeps the crane's way round (no flip)

**The blocking issue (verifier of fix round 1).** MapController seeded the launch's way round (`closeTurn`) on the
first travelling frame at any crane height. blend's heading is `fromYaw + heading x along`, so a seed on the other
2π branch moves the view by 2π x along in one frame. At the top (along 1, the exact stage pose) that is invisible,
which is the only case fix round 1's spec replayed. Mid-crane it is a flip of up to 180°. That happens in normal play:
letting go of a held peek during the 0.75 s charge, damage closing the map (closeOnDamage), or a launch while the
crane still opens.

**The starting point.** The task named fix round 1 as live. While this round was measuring, the "Polish 2" session
pushed its Framed crane (23:14, above) and kept the seed as it was, so the flip was still live. This round's edit pairs
were dry-run against Polish 2's pending pairs in both orders, and both orders gave identical files. They were then
rebased on Polish 2's live sources, which match `polish2/after/` (checksums below). Polish 2's `MapController feeds the
crane's turn back` source contract was updated with the new seed lines.

**What was built.** WIP, studio 9708c834-f01f-40b7-b11e-6da3fd6e0874.
- Edit mode only. No playtest was started or stopped.
- Existing scripts were edited only with `multi_edit` exact strings, and each push was checked by checksum against the
  work copy.
- `MapDiorama.spec` was renamed to `MapDioramaSpecEdit` for the edit and renamed straight back.
- Not touched: UI, templates, MapView, StageMapScreen, markers, MapCursor, CameraController, CameraConfig (read only),
  InputConfig, InputController, MatchHud, GameplayScreen, GameplayHUDNew and WeaponController.
- Records are in `polish/fix2/`:
  - `before/` (= Polish 2) and `after/`, also copied to `polish/after/`;
  - `checksums.txt`, also appended to `polish/checksums.txt`;
  - the edit pairs in `edits/*.json`, built by `edits/edits_*.py` through `edits/apply.py`; the new test is
    `edits/spec_test.lua`;
  - the Studio harnesses in `sim/` (`mid.lua` = MapController's frame order with a launch at any crane height,
    `spec_harness.lua`, `compare2.lua`), with their outputs in `xfer/`;
  - `measurements.txt`.

### `MapController.MapCamera` (pure)
- **`seedTurn(gameplay, gameplayFov, stagePose, stageLook, e, current, seed, dt)`** picks the way round a launch's
  close takes.
  - It returns `seed` (closeTurn's way) when switching to it moves the view the player saw last frame by at most
    `SeedSpeed x dt`. That view is blend at last frame's eased open factor `e`, with this frame's gameplay camera and
    stage pose. Otherwise it returns `current`, the turn blend returned last frame, so the crane keeps its way.
  - The seed is taken with the crane at the top (both ways show the stage pose), just off it (a launch a frame or two
    after letting go) or nearly down. Mid-crane the crane keeps its way.
  - It works on any path because it asks blend. On the look-at crane, blend ignores the turn, so the seed is always
    "taken".
  - A missing or non-finite `current` takes the seed. A non-finite seed keeps `current`. A non-finite `dt` allows no
    move, and the frame is capped at 1/20 s, so a hitch can't buy a flip.
- **`SeedSpeed` = 600°/s**: 10° at 60 fps, 4.2° at 144 and 20° at 30. That is well under the crane's own top speed
  (about 1060°/s on Framed).
- A local `turnAngle` (rotation angle between two CFrames). The header has a fix round 2 line.
- Nothing else changed. Polish 2's compare2 shows the Framed crane and every V2 function are bit-for-bit unchanged
  (below).

### `Controllers.MapController`
- `stepCamera`:
  - keeps `craneShown = cameraK` before this frame's `stepOpen` (the crane the player saw last frame);
  - the seed is still once per launch, still only off "LookAt": `local seed = MapCamera.closeTurn(...)`, then
    `craneTurn = MapCamera.seedTurn(camera.CFrame, camera.FieldOfView, pose, look, MapCursor.ease(craneShown),
    craneTurn, seed, dt)`.
- New state `craneLaunchKept` (reset with `craneLaunchSeeded`): true when that launch came mid-crane and the crane kept
  its way.
- DevBridge `State().Look.LaunchKept`. The header's seed sentence names seedTurn.

### `Tests SuperJump/Map/MapDiorama.spec` (32 tests in the file, +1)
- **New: `(motion v2 polish fix 2) a Super Jump launch mid-crane never flips the view`.**
  - In every tuning, the helper. On LookAt (V1 / Lean) any seed is taken. On V2 it pins `SeedSpeed` at 600°/s. With
    the other way round (±2π), the seed is taken at e 1 and at e 0, and kept at e 0.5 (also with dt = huge, since the
    frame is capped). It also covers a nil current, a NaN seed and a NaN dt at the top.
  - On V2, it replays MapController's frame order: craneShown, stepOpen, the settle orbit, the seed once through
    seedTurn, and blend with the turn fed back.
    - Tidewater 16:9, cursor (-0.8, -0.6), 12 facings (15° + 30° steps) x 12 landings.
    - Launches at k 0.9 / 0.75 / 0.6 / 0.45 / 0.3 while closing (let go at the top) and 0.5 / 0.8 while opening, at
      30 / 60 / 144 fps.
    - The gameplay camera stands still, then becomes the flight camera from CameraConfig.Flight.
    - Every frame must turn at most **1500°/s past the flight camera's own turn**. Measured: at most 1173. Round 1:
      2000-26000.
    - A launch one frame after letting go must still close the short way: path ≤ direct + 60°.
    - Round 1's seed in its place must exceed the bound somewhere, so the scenario bites.
  - It runs in about 0.75 s.
- Polish 2's source contract now expects the `local seed = ...closeTurn`, `local way = MapCamera.seedTurn(...)` and
  `craneTurn = way` lines. It checks that `local craneShown = cameraK` comes before
  `cameraK = MapCursor.stepOpen(cameraK, craneOpen` and that `craneTurn = MapCamera.closeTurn(` is gone.
- The header has a fix round 2 bullet.
- It catches round 1, checked standalone with `sim/spec_harness.lua`:
  - seedTurn made "always the seed" fails the mid-crane check;
  - round 1's seed in the replay fails with 2014-4743°/s frames;
  - this round's module passes, and V1 / Lean pass.

### Numbers (Edit mode, the real modules, the live module after the push; `polish/fix2/measurements.txt`)
Setup: Tidewater 16:9, the Framed crane. 24 facings x 12 landings x 3 cursors = 864 launches per start. The gameplay
camera stands still, then the flight camera turns the yaw toward the landing at YawRate 3.5, the pitch at PitchRate 4,
and rises 60 studs/s. "Past the flight camera" is the view's turn in a frame minus the flight camera's own turn.

| 60 fps, launch at | round 1 (always seed): worst frame / frames over 30° / past the flight camera | **round 2**: worst / over 30° / past / kept / long-way | no seed: long-way |
|---|---|---|---|
| the top (k 1) | 22.2° / 0 / 1054°/s | **22.2° / 0 / 1054 / 0 / 0** | 41 |
| closing k 0.97 (one frame after letting go) | 22.4° / 0 / 1048 | **22.4° / 0 / 1048 / 0 / 0** | 34 |
| closing k 0.90 | 30.6° / 14 / 1692 | **22.4° / 0 / 1042 / 137 / 17** | 17 |
| closing k 0.75 | 89.0° / 123 / 5184 | **24.9° / 0 / 1077 / 123 / 0** | 0 |
| closing k 0.60 | 163.5° / 103 / 9680 | **26.7° / 0 / 1098 / 103 / 0** | 0 |
| closing k 0.45 | 132.7° / 83 / 7385 | **28.3° / 0 / 1100 / 83 / 0** | 0 |
| closing k 0.30 | 61.9° / 57 / 3202 | **22.1° / 0 / 817 / 57 / 0** | 0 |
| opening k 0.50 | 180.0° / 99 / 10560 | **28.2° / 0 / 1114 / 99 / 0** | 0 |
| opening k 0.80 | 37.5° / 134 / 2086 | **22.5° / 0 / 1051 / 135 / 10** | 10 |
| opening k 0.95 | 22.4° / 0 / 1046 | **22.4° / 0 / 1046 / 0 / 0** | 36 |

- Frames over 30° at 60 fps (1800°/s) across all starts, round 1 → round 2:
  - 30 fps: 410 → **0**;
  - 60 fps: 613 → **0**;
  - 144 fps: 715 → **0**.
- Worst single frame: 179.7 / 180.0 / 179.5° → **54.4 / 28.3 / 12.3°**. These are the no-seed numbers; the 30 fps
  frame is 1632°/s.
- Most past the flight camera: 5281 / 10560 / 25722 → **1047 / 1114 / 1173°/s**.
- Where round 2 keeps the crane's way, the close is exactly the no-seed close. Where it takes the seed, it is exactly
  round 1's.
- The band near the top, k 0.80-0.99 in 0.01 steps, closing and opening, 23040 launches per frame rate:
  - 0 frames over 30°;
  - at most 996 / 1040 / 1057°/s past the flight camera;
  - long-way closes 20 / 165 / 367 (0.1 / 0.7 / 1.6 %).
- TestArena, and a gameplay view looking 30° up or 50° down (8 starts, 4608 launches): round 1 has 404-479 frames over
  30° and 178.8-180° frames. Round 2 has **0** frames over 30°, a worst frame of 26.8-28.0° at 60 fps and 11.4-11.7° at
  144, and at most 1041-1123°/s past the flight camera.
- **Why a speed, and why 600.** First measured on fix round 1's Arc, before Polish 2 landed:
  - The verifier's suggestion was "along ≥ about 0.995", a fixed 2°. That refuses a launch one frame after letting go
    at 60 fps, where the other way is only 2.6° off: 34 of those 864 closes went the long way (up to 216° extra), and
    the near-top band left 159 / 125 long-way closes at 60 / 144 fps.
  - A fixed 10° makes a 1786°/s frame at 144 fps. A fixed 15° gives 43 frames over 30° at 144 fps.
  - 600°/s x the frame takes that near-top case at every frame rate (2.6 / 0.44 / 10.3° needed at 60 / 144 / 30) and
    never moves the launch frame faster than the crane already does.

### V1 / Lean: still bit for bit
`polish/fix2/sim/compare2.lua` is Polish 2's harness. It compares the live Polish 2 module with this round's, with `==`
on every number and CFrame component, including MapController's look path for each source and blend with the turn fed
back. LookTuning=V1, LookStyle=Lean, both together, and V2 (Framed): **2,125,426 comparisons each, 0 differences**. The
crane itself did not change; only the launch's choice of way did. MapController's seed still runs only off "LookAt".
The spec's V1 and Lean runs pass.

### Checksums (`h = (h*31 + byte) mod 2^32`, whole Source; `polish/fix2/checksums.txt`; each matched live after the edits)

| Script | before this round (= Polish 2) | after this round |
|---|---|---|
| StarterPlayer…Controllers.MapController | 70313 / 3320022876 | 71380 / 3648160 |
| MapController.MapCamera | 43877 / 4109152438 | 46909 / 2325021275 |
| ServerStorage.Tests.SuperJump.Map["MapDiorama.spec"] | 94610 / 2912593314 | 103829 / 3472707082 |
| MapController.MapCursor (read only) | 5324 / 3002073698 | unchanged |

### Specs (filtered, Edit mode, after the last edit)

| Filter | Result |
|---|---|
| SuperJump/Map/MapDiorama | 32 passed, 0 failed, 0 skipped (was 31; +1) |
| SuperJump/Map | 85 / 0 / 0 (was 84) |
| SuperJump/Map with `LookTuning="V1"` for the run (then cleared) | 85 / 0 / 0 |
| SuperJump/Map with `LookStyle="Lean"` for the run (then cleared) | 85 / 0 / 0 |
| SuperJump | 136 / 0 / 2 skipped (was 135) |
| InputCamera | 195 / 0 / 0 |
| CrossPlatform | 92 / 0 / 1 skipped (as before) |
| Weapons/InspectGate | 23 / 0 / 0 |

After the runs, both attributes are nil and no `MapDioramaSpecEdit` is left behind. All three live sources are
string-equal to `polish/fix2/after/` and compile.

### Not fixed (the trade-off)
- **A launch mid-crane can still close the longer way.** It keeps the crane's way, which is exactly the no-seed close,
  so the view swings round with the flight camera. This is continuous, at most about 1100°/s past the flight camera.
  - At 60 fps: 17 of 864 at k 0.9 and 10 of 864 opening at 0.8, up to 175° extra.
  - Below k 0.75: none.
  - Across k 0.80-0.99: 0.1 / 0.7 / 1.6 % at 30 / 60 / 144 fps. 144 fps keeps more, because its frame allows 4.2°.
  - With blend's turn as a branch picker, the only other choice is a one-frame jump of 2π x along. Easing the switch in
    would need a real-valued heading offset in the Framed path. Not done.
- **The verifier's bound of 900°/s x dt in every frame is not used as written.** The top case, the one round 1's test
  covers, already turns 22.2° in a 60 fps frame on Framed (17.8° on the Arc), because the flight camera itself swings
  up to about 630°/s. The new test bounds the turn past the flight camera's own turn at 1500°/s instead.
- **MapController's wiring can't run in Edit mode.** That covers craneShown, the once-per-launch seed through seedTurn
  and LaunchKept. Only the pure helper, the replay of its frame order and the source contract are tested.

### Live checks owed (coordinator, one playtest at a time)
1. **Super Jump with the map held at the top** while facing away from the landing (behind-left, then behind-right).
   The close should turn the short way, with `State().Look.LaunchSeeded` true and `LaunchKept` false.
2. **Let go of a held peek during the charge, then launch mid-close.** Do it with the crane about half way, facing your
   own base. There should be no jump at the launch, and `LaunchKept` should be true. Also try damage closing the map
   during the charge.
3. **Let go one frame before the launch** if you can time it. It should still close the short way (`LaunchKept`
   false).
4. Polish 2's crane checks still stand (above).
5. Both rollbacks on the next join: `LookTuning="V1"` and `LookStyle="Lean"` give the look-at crane, and
   `LaunchSeeded` / `LaunchKept` stay false.

**Rollbacks unchanged:** `LookTuning = "V1"`, `LookStyle = "Lean"`. To undo only this round, push `polish/fix2/before/`
(= Polish 2, checksum-verified).

## Polish 2 fix round 1 (2026-10-17): a level or upward gameplay view keeps the stage in frame (the tip and hand-back)

**The blocking issues (verifiers of Polish 2).**
- 1-3 (one defect, three lenses): the "Framed" crane kept the look-at framing only while the gameplay view looked down. The
  Polish 2 knob `Crane.UpFrom` -15° / `UpTo` 30° blended the pitch toward craneWeight's even tip over the whole crane, and
  that blend is already 26 % at a level gaze and 90 % at +20°. So from about 0° up, the stage sank below the bottom edge
  mid-crane and tipped into place late (decision A's own defect again). The framing spec only sampled pitch -12°.
- 4: fix round 1's launch seed flipped the view up to 180° when the launch came mid-crane. "Polish fix round 2" (above),
  pushed in parallel, was to be verified, not fixed again: launches at k 0.2-1, the worst frame about 25° or less at 60 fps,
  and no seeded close past direct + 60°.

**The starting point.** Live = Polish fix round 2 (MapController 71380 / 3648160, MapCamera 46909 / 2325021275, spec
103829 / 3472707082; string-equal to `polish/fix2/after/`). The task's own numbers (Polish 2) had drifted. Studio was in
someone else's playtest when this round began, so the design work ran in the Python port first, and nothing was pushed
until Studio was back in Edit mode and the checksums matched.

**What was built.** WIP, studio 9708c834-f01f-40b7-b11e-6da3fd6e0874.
- Edit mode only. No playtest was started or stopped.
- Existing scripts were edited only with `multi_edit` exact strings, and each push was checked by checksum against the work
  copy. `MapDiorama.spec` was renamed to `MapDioramaSpecEdit` for the edit and renamed straight back.
- Only MapCamera and the spec changed. MapController is unchanged (it already feeds the turn back and seeds through seedTurn).
- Not touched: UI, templates, MapView, StageMapScreen, markers, MapCursor, CameraController, CameraConfig (read only),
  PlayerConfig, InputConfig, InputController, MatchHud, GameplayScreen, GameplayHUDNew and WeaponController.
- Records are in `polish2/fix1/`:
  - `before/` (= fix round 2) and `after/`, with `checksums.txt`. `polish2/after/` and `polish/after/` were refreshed to
    the live sources (Polish 2's own after is string-equal to `polish/fix2/before/`), and both checksum files were appended.
  - the edit pairs in `edits/*.json`, built by `edits/edits_*.py` through `edits/apply.py`;
  - the Python design sims in `sim/up.py` (+ `prof.py`, `peak.py`), with their summary in `sim/candidates.txt`;
  - the Studio harnesses `sim/measure3.lua`, `sim/spec_harness.lua` + `sim/spec_tests.lua`, with outputs in `xfer/`;
  - `measurements.txt`.

### `MapController.MapCamera` (pure)
- **The look-up handling.** The up weight is unchanged: `smooth(UpFrom -15°, UpTo 30°, the gameplay pitch)`. What it
  blends to is new:
  - a **tip** from the gameplay camera's pitch to the stage pose's pitch by **`Crane.TipBy` 0.45** of open factor
    (smoothstep). A swing bigger than **`Crane.TipSpan` 90°** takes proportionally longer (+66°: about 0.6);
  - the blend **hands back to the look-at pitch** from **`Crane.TipBackFrom` 0.7** to **`TipBackTo` 1.2** times the
    tip's open factor, so the late open keeps the look-at framing exactly.
  - So an upward view starts tipping down at once, at a bounded rate, instead of the look-at elevation's plunge (the lens
    passing the look point's height: 2900°/s at +66° without any handling). And it no longer looks out over the stage
    the way Polish 2's even tip did.
- A local `openOf(t)` (the open factor behind MapCursor.ease's cubic) is shared by craneWeight and the tip. craneWeight is
  bit-identical.
- The header, the `Crane` comments and framedBlend's comment say all this. Nothing else changed: the heading, the roll,
  the lead cap, the big-turn blend, seedTurn / closeTurn / flightTurn, the look, the springs and the slew.

### `Tests SuperJump/Map/MapDiorama.spec` (32 tests in the file, unchanged count)
- **Crane framing** now runs at gameplay pitch **-12, `CameraConfig.Pitch.Respawn` (-6.88), 0, +10, +20, +30 and +45**, on
  Tidewater and TestArena, keeping the thresholds:
  - whole box in view for at least 65 % (the stage's way) / 60 % (sideways) of the open, per pitch;
  - the stage centre on screen in every frame from k 0.4.
  - It pins `TipBy`, `TipSpan`, `TipBackFrom` and `TipBackTo`, and its messages name the pitch.
- **Crane continuity (turns once)**: gameplay pitch -60 / -12 / **0 / +10 / +20** / +30 / **+45** / +66, at 30 / 60 / 144
  fps, with the same bounds (1300°/s, 800°/s facing the stage's way at -12, 32000°/s²). The dense e-sweep also runs at
  +20°, the tip and hand-back's own range. The accel comment now says about 25400 at worst.
- The header has a polish 2 fix round 1 bullet.
- **The new checks catch both failure modes**, run standalone with `sim/spec_harness.lua`:
  - Polish 2's crane fails the framing at 0° (61 / 52 %), +10° (29 %) and +20° (centre off at k 0.44-0.48).
  - This round's module with the up handling switched off fails the turns test (1637°/s, 54.6° a frame at 30 fps, 37.7k°/s²
    at +66°).
  - This module passes, and V1 / Lean pass (the LookAt branch).

### Numbers (Edit mode, the real modules; `polish2/fix1/measurements.txt`, `xfer/*.txt`)
Framing: Tidewater (TestArena), 16:9, the spec's spots and cursors. The whole box in view, the stage's way / sideways.

| Gameplay pitch | Polish 2 (live before) | **This round** |
|---|---|---|
| -12 | 73.0 / 67.1 % | **72.3 / 66.2 %** (73.9 / 66.7) |
| -6.9 (respawn) | 72.1 / 64.9 % | **73.0 / 67.1 %** (73.0 / 66.7) |
| 0 | 61.2 / 51.8 % | **73.5 / 67.1 %** (72.1 / 66.7) |
| +10 | 29.3 / 28.9 %, centre off 2 frames | **73.5 / 66.7 %** (71.8 / 65.4) |
| +20 | 21.1 %, centre off 150 / 66 frames | **73.3 / 67.5 %** (71.1 / 64.9) |
| +30 | 20.7 / 19.3 %, centre off 208 / 83 | **73.0 / 67.5 %** (70.9 / 64.5) |
| +45 | 15.8 %, centre off 235 / 94 | **71.8 / 65.4 %** (70.0 / 64.0) |
| +66 | 15.8 %, centre off 255 / 105 | **64.9 / 61.0 %**, centre off 3 sideways frames (64.9 / 59.6) |

- From -12° to +45° the stage centre stays on screen in every frame from k 0.4, on both stages.
- For scale, the look-at crane with no up handling at all frames 72.3-74.0 / 66.2-67.1 % here.

Crane motion: Tidewater, 16 facings x 3 spots x 3 cursors x 17 gameplay pitches from -60° to +66°, open + hold + close.

| | Polish 2 | **This round** |
|---|---|---|
| Peak speed at 30 / 60 / 144 fps | 1052 / 1060 / 1084°/s | **1222 / 1244 / 1256°/s** (all at +66°, in the close) |
| Worst frame at 30 / 60 / 144 fps | 35.1 / 17.7 / 7.5° | **40.7 / 20.7 / 8.7°** |
| Peak acceleration | 16.7k-25.2k°/s² | **19.2k-25.4k°/s²** |
| 60 fps at -12 / 0 / +10 / +20 / +30 / +45 | 972 / 969 / 962 / 954 / 973 / 1007 | **972 / 986 / 1023 / 1085 / 1144 / 1197** |
| Facing the stage's way at -12 (bound 800) | 511-567 | **514-571** |
| Dense sweep: worst neighbour jump / step at e 0.85 | 2.23 % / within 2.1 % | **2.23 % / within 2.1 %** |

- The price of the framing is speed when looking up: the view now tips down onto the stage instead of drifting. It stays
  under the spec's 1300°/s and 32k°/s², and under 21° a frame at 60 fps.
- Pitches -60° to -15° are bit-identical to Polish 2; between -15° and 0° the up weight is below 0.27, and the change is a
  few °/s.
- **How it was chosen** (`sim/candidates.txt`), against the alternatives:
  - The verifiers' "move UpFrom / UpTo" (15 / 60, 10 / 45) keeps the look-at elevation at +10° to +20°. That runs
    1166-1447°/s and 32-41k°/s² there, over the bounds (the spec's old grid skipped those pitches).
  - Rotating the look-ahead point down to the horizon: +30° at 1240-1467°/s, +66° at 1900-2070°/s.
  - A tip without the hand-back: sideways framing stuck at 61-63 % from +20°.
  - TipBy 0.4: faster at +66° (1285°/s). Hand-back 0.8-1.4 or 1.0-1.6: 1-4 points less sideways framing, no gain at +66°.

**Polish fix round 2, verified (blocking issue 4).** `polish/fix2/sim/mid.lua`, rule "fix2", launches at k 0.2-1 (closing at
0.2 / 0.35 / 0.5 / 0.65 / 0.8 / 0.9 / 0.97, the top, opening at 0.2 / 0.35 / 0.5 / 0.65 / 0.8 / 0.95), 24 facings x 12 landings
x 2 cursors = 8064 launches per frame rate. Live and this round give the same numbers; the launch's gameplay pitch is -12° to
-17°.

| | 30 fps | 60 fps | 144 fps |
|---|---|---|---|
| Worst frame (round 1's seed: 180°) | 54.4° | **28.7°** | 12.1° |
| Launches with a frame over 25° at 60 fps (round 1: 322 of 2880) | | **25 of 8064 (0.3 %)**, none over 30° | |
| Most past the flight camera's own turn | 1047°/s | 1143°/s | 1166°/s |
| Seeded closes past direct + 60° | 3 (worst 65.8°) | 1 (61.6°) | 1 (61.5°) |
| Kept closes past direct + 60° (fix round 2's documented trade-off) | 21 of 576 | 79 of 696 | 105 of 718 |

- **Not a flip any more.** The frames over 25° are the crane's own close at its fastest (k 0.35-0.65) plus the flight
  camera's turn. The worst one (closing at k 0.50, facing 240°, landing 60°) turns 26.3 / 28.7 / 22.3° in its first three
  frames, and 10.2 / 9.6 / 9.1° of that is the flight camera itself (3.5 x π = 630°/s toward a landing straight behind).
  The crane's part stays under its 1300°/s bound.
- **The four seeded closes past +60°** are out-and-backs, not long-way spins. They all have the landing straight behind the
  facing (facing 120° / landing 300°, facing 150° / landing 330°): the view swings about 31-34° out and back, for a path of
  61.7-67.1° and a direct turn of 0.1-6.7°.
- So issue 4's targets hold except at these edges: the worst frame is 28.7° against "about 25°", in 0.3 % of launches, and
  1 / 3 seeded closes are 1.5-7° past +60°. Getting under 25° would need the crane to close more slowly than the map during a
  launch (fix round 1's no-strobe invariant forbids that) or a slower flight camera (CameraController, off-limits). Not done.

**V1 / Lean: still bit for bit.** `polish/fix2/sim/compare2.lua`, live vs this round, same attributes:
- LookTuning=V1, LookStyle=Lean and both: **2,125,426 comparisons each, 0 differences**.
- V2 differs as intended (381,213 differences; compare2's gameplay views look 11.3° down, up weight 0.019).
- The spec's V1 and Lean runs pass (85 / 85).

### Checksums (`h = (h*31 + byte) mod 2^32`, whole Source; `polish2/fix1/checksums.txt`; each matched live after the edits)

| Script | before this round (= fix round 2) | after this round |
|---|---|---|
| StarterPlayer…Controllers.MapController | 71380 / 3648160 | unchanged |
| MapController.MapCamera | 46909 / 2325021275 | **48305 / 786466894** |
| ServerStorage.Tests.SuperJump.Map["MapDiorama.spec"] | 103829 / 3472707082 | **105730 / 2646047320** |
| MapController.MapCursor (read only) | 5324 / 3002073698 | unchanged |

### Specs (filtered, Edit mode, after the last edit)

| Filter | Result |
|---|---|
| SuperJump/Map/MapDiorama | 32 passed, 0 failed, 0 skipped (10.1 s) |
| SuperJump/Map | 85 / 0 / 0 |
| SuperJump/Map with `LookTuning="V1"` for the run (then cleared) | 85 / 0 / 0 |
| SuperJump/Map with `LookStyle="Lean"` for the run (then cleared) | 85 / 0 / 0 |
| SuperJump | 136 / 0 / 2 skipped |
| InputCamera | 195 / 0 / 0 |
| CrossPlatform | 92 / 0 / 1 skipped (as before) |
| Weapons/InspectGate | 23 / 0 / 0 |

After the runs, both attributes are nil and no `MapDioramaSpecEdit` is left behind. The live MapCamera and spec are
string-equal to `polish2/fix1/work/` (= `after/`) and compile.

### Not fixed
- **Looking nearly straight up (+66°):** the whole box is in view in 65 / 61 % of the open, and the stage centre leaves the
  screen in 3 sideways frames just after k 0.4. Tipping 121° any sooner would pass the 1300°/s bound. The spec's framing
  pitches stop at +45°.
- **The upward views are faster than in Polish 2** (1244 vs 1060°/s at +66°, 1144 vs 973 at +30°, at 60 fps). That is the cost
  of tipping down onto the stage early. It is within the bounds.
- **Launch edges (issue 4):** see above (28.7° frames in 0.3 % of launches, 1-3 out-and-back closes 1.5-7° past +60°).
- Not verified live: Studio was not playtested (Edit-mode replays and specs only).

### Live checks owed (coordinator, one playtest at a time)
1. **Open the map while looking level, then about 20-30° up**, facing the stage's way and sideways. The view should tip
   down onto the stage as the lens climbs, as it does when looking down. The stage should be on screen from about 40 % of the
   open, with no late tip into place.
2. **Look straight up and open the map:** one quick, smooth tip-down with no whip. The stage may come in a moment later.
3. Polish 2's checks still stand (facing the own base: one swing, no flip; tray tilt with no twist; mouse / pad / touch /
   Dev filters).
4. Polish fix round 2's launch checks still stand (a launch mid-crane: no jump; `LaunchKept`).
5. Both rollbacks on the next join: `LookTuning="V1"` and `LookStyle="Lean"` give the look-at crane (Path "LookAt").

**Rollbacks unchanged:** `LookTuning = "V1"`, `LookStyle = "Lean"`. To undo only this round, push `polish2/fix1/before/`
(= polish fix round 2, checksum-verified).
