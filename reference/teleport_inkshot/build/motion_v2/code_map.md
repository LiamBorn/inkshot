# Map Look-to motion: code map, constraints and screen limits (motion_v2, 2026-10-16)

Read-only survey for the "turn left / right / up / down more, smoother" request. Nothing in Studio was edited. No
playtest was started or stopped. During this survey a playtest started in the WIP Studio (`Players.LiamBorn` present).
It was not started by this session and was not touched. The fit and limit numbers after that point come from a
Python port of MapCamera. That port reproduces the Studio results exactly (see §6).

## 1. Live sources and drift

Studio `WIP (placeId 116196356143708)`, id `6086cbff-4b62-455f-97ab-ed1f6d845c5e`. That id has changed since RULES.md.
The source was read in Edit mode before the playtest started.

| Script | live bytes / checksum | after-copy (`camera-input/after/`) | drift |
|---|---|---|---|
| Controllers.MapController | 62637 / 1183899265 | 62637 / 1183899265 | none |
| MapController.MapCamera | 17912 / 2422970010 | 17912 / 2422970010 | none |
| MapController.TestHooks | 5282 / 1765318796 | 5282 / 1765318796 | none |
| Tests SuperJump/Map/MapDiorama.spec | 34867 / 2598490206 | 34867 / 2598490206 | none |
| MapController.MapCursor | 5324 / 3002073698 | (not copied; unchanged by camera-input) | n/a |
| MapController.MapView | 72987 / 4228533857 | mapview-motion's | n/a (off-limits) |
| MapController.MapProjection | 5013 / 2766848855 | | |
| MapController.TargetPins | 7405 / 3078859043 | | |
| MapController.PinSpread | 5279 / 1820896258 | | |
| MapController.JumpMarkers | 18196 / 2467937157 | | |
| MapController.MinimapView / TurfRaster | 8095 / 4241665423, 23883 / 4268616066 | | |
| Tests SuperJump/Map/MarkerMotion.spec | 22438 / 4171799595 | | |

The checksum is `h = (h*31 + byte) mod 2^32` over the whole Source. MapCamera has no attributes set, so `LookStyle` is
unset and Style is "LookTo".

## 2. Per-frame pipeline

The whole map runs in one callback:

- `RunService:BindToRenderStep("InkMapController", Camera+2 = 202, PerfProbe.Wrap("MapController", onRenderStep))`, at
  MapController.lua:1610.
- `dt` is the engine's render-step frame delta. It is not capped here, except inside `stepLook`.

Render-step order on the client:

| Priority | Callbacks |
|---|---|
| Input 100 | InputController (mouse lock and icon, the Map context) |
| Input+1 | MobileController |
| Camera+1 = 201 | CameraController (gameplay pose) and CharacterVisualController |
| **Camera+2 = 202** | **MapController**; also WeaponController, MatchEndShow and the lobby cameras |
| Camera+3 | SubSpecialController |
| after all of them | PreRender: FXController particles |

At the same priority the order is not defined. Of the other Camera+2 callbacks, only MatchEndShow writes the camera,
and only at match end.

`onRenderStep(dt)`, MapController.lua:1170-1384, does this when the map is open (it is never throttled then):

1. Housekeeping:
   - `sweepTouches`, `scanRoots`, `pollColors`;
   - `bindCloseButton`, `dropStuckLatch`, `closeOnDamage`;
   - `TargetPins.build` and `ensureLayout` (layout and stage box);
   - the turf raster `Step` (refresh slices: InkRefreshInterval 0.15 s, 3 bands).
2. `openFactor = MapCursor.stepOpen(openFactor, mapHeld(), dt)`. This is linear: +dt/0.42 while held, −dt/0.34 when
   released. dt is uncapped.
3. **`stepCamera(dt, Workspace.CurrentCamera, diorama)`** (887-934):
   1. It bails out with `cameraK = 0` and `resetLook()` when there is no camera, it is not diorama, or
      `CameraController:GetMode()` is not Follow or Spectate. A mode change mid-open is therefore a hard cut.
   2. `cameraK = stepOpen(cameraK, openFactor>0 and mapHeld() and not travelling, dt)`: the camera's own open factor.
      It eases down during the local Super Jump's Travel.
   3. **Fit cache.** The viewport is `camera.ViewportSize`, and the aspect is its width over its height. The fit is
      recomputed when the key `layout.Key|%.4f aspect` changes, as `cameraFit = MapCamera.fit(stage, projection.Down,
      aspect)`.
   4. **Look-to** (Style "LookTo"):
      - **`lookCursor()`** (870) picks the cursor:
        1. `devCursor` (DevBridge `Cursor`);
        2. on touch, `touchLook.Position` (the dragging finger, absolute px plus GuiInset) or nil;
        3. otherwise `cursor`, the map cursor from **the previous frame**, because `updateCursor` runs after
           `stepCamera`.
      - **`lookTarget(cursor, viewport)`** gives `((x/W−0.5)·2, (y/H−0.5)·2)`, clamped to −1..1 with y down. It is
        (0,0) without a cursor.
      - **`lookGoal(fit, c)`** is computed only while `pending == nil and localJump == nil`. Otherwise the goal holds
        (the freeze during a pick, the charge and the flight). It returns:
        - `Yaw = −11°·x` and `Pitch = +5°·y` (a low cursor gives a steeper view);
        - `Pan = 0.17 · (groundUnder(fit,x,y) − restLookPoint)`, flat (XZ). The ray is cast through the **rest** pose,
          so the goal depends on the cursor only and there is no feedback loop.
        - `Scale = 1 − 0.04·min(1,|c|)`.
      - **`stepLook(state, goal, dt)`** runs five independent damped springs: Yaw, Pitch, Pan.X, Pan.Z and Scale.
        - Settings: k 42, c 12, so ω = 6.48 rad/s and ζ = 0.926. Peak overshoot is 0.02 %, i.e. effectively none.
        - Timing: 50 % at 0.246 s, 67 % at 0.333 s, 90 % at 0.546 s, 99 % at 0.867 s. A moving cursor is followed
          with a steady lag of c/k = 0.286 s.
        - Integration: semi-implicit Euler in fixed 1/240 s sub-steps (4 per frame at 60 fps), with
          `dt` clamped to 0..0.25 s. A longer hitch loses time; it never jumps.
      - **`craneOrbit(cameraK, since)`**:
        - It rides in from k 0.55 to 1 up to 3°, as `3°·smooth(0.55,1,k)`.
        - `craneArrivedAt = os.clock()` the first frame k ≥ 1. The orbit then eases back as
          `3°·(1−smooth(0,0.25,since))`, using **wall-clock** time. k uses dt.
        - `craneArrivedAt` is reset only by `resetLook()`, i.e. when k reaches 0. A quick close and reopen does not
          replay the settle.
        - The orbit is +3°, the same sign as a cursor on the LEFT, whatever the cursor does.
      - **`lookPose(fit, pose, orbit)`** calls `place(fit.Center+Pan, fit.Down, fit.Distance·Scale, fit.Shift,
        Yaw+orbit, 55°+Pitch)`. It orbits about the rest look point plus the pan: the pivot is the screen-centre
        ground point, not the cursor's spot.
   5. **`MapCamera.blend(camera.CFrame, camera.FieldOfView, pose, look, MapCursor.ease(cameraK))`**:
      - It cranes from the **live gameplay pose** that CameraController wrote at 201 this frame, which includes its
        shake.
      - The position is lerped, with the height ahead of the travel (RISE 0.35).
      - The look point goes from 48 studs ahead to the stage look point.
      - The rotation is the gameplay rotation for t < 0.15 and goes to the stage rotation for t > 0.85.
      - The field of view is lerped to 30.
      - At e ≥ 0.999 (k ≥ 0.937) it returns the stage pose itself. The join pops about 1-2 px, which is negligible.
   6. It writes `camera.CFrame` and `camera.FieldOfView`. It never writes `camera.Focus`, which stays at the player.
4. `InputController:SetCursorIconHidden("StageMap", isOpen and diorama)`: no OS arrow; MapView's ring is the cursor.
5. **`updateCursor(dt, justOpened)`** (1013):
   - **Mouse:** `UserInputService:GetMouseLocation()`. These are full-window px including the inset. The Map context
     sets `MouseBehavior.Default`, so the free pointer moves the cursor and the look.
   - **Gamepad:** `MapCursor.stepStick`:
     - it starts at (0.5, 0.62) of the screen when opened, so the first goal is y = +0.24;
     - it moves at 0.75 screens/s linearly, with a hard 0.15 dead zone;
     - it is clamped to x 2-98 %, y 4-96 %, so lookTarget reaches at most ±0.96 / ±0.92.
   - **Touch:** `cursor = nil`. The look comes from `touchLook`.
   - **Hover:** `MapCursor.snap` over `view:GetPinScreen()`, i.e. the pins' positions from the **previous** frame's
     `view:Update`. Radius 72 px × pixelScale (height/1080, 0.6..2); the grab lift is `view:GetGrabLift()`.
6. `view:Update{..., Project = MapCamera.toScreen(camera.CFrame, camera.FieldOfView, viewport)}` (1318-1351):
   - The pins are projected through the camera this callback just wrote, so they are in sync with the 3D frame.
   - MapView's ScreenGui has `IgnoreGuiInset = true` (MapView:1457), so its px match `camera.ViewportSize`.
7. Touch input: `onTouchBegan` / `Moved` / `Ended` (1067-1112). A finger that is unprocessed, starts on the open map
   and, while alive, starts right of `TouchConfig.Stick.SplitX` becomes `touchLook` after a 14 px × pixelScale slop.
   The look follows the finger's **absolute** position (not a delta) and springs back to 0 on lift.

CameraController (Camera+1) keeps running underneath:

- It clamps its dt to `FOLLOW.MaxFrameDt`.
- It writes `camera.CFrame` every frame, and `FieldOfView` when the value differs by more than 0.01, which is every
  frame while the map holds 30°.
- Its own `renderedCFrame` is not polluted by the map, so there is no feedback.
- `CameraController.Rendered` (the first-person ViewGun in CharacterVisualController) fires with the gameplay pose,
  before the map overrides it.
- Look deltas are blocked in the Map context.

DevBridge (`MapController.DevBridge`, Studio):

- `State().Look = {Style, Yaw°, Pitch°, Pan, Scale, GoalYaw°, CraneOrbit°, TouchDragging}`. `State` also includes
  `CameraK` and `CameraFit {Distance, Shift}`.
- `Cursor(Vector2|nil)` forces the cursor; `Open(bool)`, `Close()`.

## 3. Knobs

| Knob | Value | Where |
|---|---|---|
| `LookStyle` attribute | unset → "LookTo" ("Lean" = rollback: pitch 63°, no settle) | MapCamera.lua:34 (read at load) |
| PITCH | `math.rad(55)` (Lean 1.1 rad) | MapCamera.lua:36 |
| FOV | 30 (vertical) | MapCamera.lua:37 |
| FIT_X / FIT_BOTTOM / FIT_TOP | 0.92 / −0.72 / 0.74 (NDC band) | MapCamera.lua:38-40 |
| DISTANCE_MIN / MAX, BISECT_STEPS, CENTRE_PASSES | 20 / 8000, 28, 4 | MapCamera.lua:41-44 |
| LOOK_AHEAD | 48 studs (crane look start) | MapCamera.lua:45 |
| LEAN_YAW / LEAN_PITCH / LEAN_RATE | 0.09 rad / 0.05 rad / 4 per s (Lean style only) | MapCamera.lua:46-48 |
| RISE | 0.35 (crane height lead) | MapCamera.lua:49 |
| Look.Yaw | 11° (−Yaw·x) | MapCamera.lua:53 |
| Look.Pitch | 5° (+Pitch·y) | MapCamera.lua:54 |
| Look.Pan | 0.17 of the way to the ground under the cursor | MapCamera.lua:55 |
| Look.Zoom | 0.04 (distance × (1−Zoom·\|c\|)) | MapCamera.lua:56 |
| Look.SpringK / SpringC | 42 / 12 (ζ 0.926) | MapCamera.lua:57-58 |
| SPRING_STEP / SPRING_MAX_DT | 1/240 s / 0.25 s | MapCamera.lua:60-61 |
| Crane.Overshoot / From / Settle | 3° / 0.55 / 0.25 s | MapCamera.lua:64-68 |
| blend thresholds | stage pose at e ≥ 0.999; rotation blends t < 0.15, t > 0.85 | MapCamera.lua:370, 385-390 |
| heightRange quantiles | FloorY q0.05, RoofY q0.98, ≥ floor+4 | MapCamera.lua:398-411 |
| lookTarget centre | (0.5, 0.5) of the viewport (Lean used 0.55) | MapCamera.lua:246-254 |
| TOUCH_DRAG_SLOP | 14 px × pixelScale | MapController.lua:120 |
| PIN_TAP_AFTER_DRAG | 0.2 s | MapController.lua:121 |
| render priority | Camera+2 | MapController.lua:1610 |
| freeze condition | `pending == nil and localJump == nil` | MapController.lua:919 |
| fit cache key | `layout.Key|%.4f aspect` | MapController.lua:905 |
| OpenTime / CloseTime | 0.42 s / 0.34 s (linear k; cubic `MapCursor.ease`) | PlayerConfig.SuperJump.Map; MapCursor.lua:85-109 |
| CursorStartX / Y | 0.5 / 0.62 | PlayerConfig.SuperJump.Map |
| CursorStickSpeed / DeadZone | 0.75 screens/s / 0.15; margins 2 % / 4 % | PlayerConfig.SuperJump.Map; MapCursor.lua:55-63 |
| SnapRadius / PinAnchorLift | 72 / 34 px at 1080p (× pixelScale 0.6..2) | PlayerConfig.SuperJump.Map; MapCursor.lua:43-82 |
| InteractiveAt / PinsFadeStart / OverlayFade | 0.7 / 0.62 / 0.3..0.95 | PlayerConfig.SuperJump.Map |
| Marker ZIndex | 30 + floor(y/H·40) (80 hovered) | MapView.lua:2285 (off-limits) |
| PinSpread slot ease | `marker.Spread:Lerp(slot, ease)` | MapView.lua:2519 (off-limits) |

## 4. Specs that pin these numbers or this behaviour

All of them are in `ServerStorage.Tests.SuperJump.Map`. Read dotted names via
`:FindFirstChild("MapDiorama.spec").Source`. Line numbers are in the after-copy, which matches the live spec.

- **MapDiorama.spec:192**, "(Look-to) turns toward the cursor and brings the spot under it toward the middle". It
  pins:
  - `Look.Yaw == 11°`, `Pitch == 5°`, `Pan == 0.17`, `Zoom == 0.04`;
  - `FitX == 0.92`;
  - `MapCamera.Pitch == 55°` (1.1 for Lean);
  - lookTarget's centre at (0.5, 0.5) and its clamp.

  It checks, for 3 stages × 4 downs × 6 cursors (±0.8 and the diagonals; max 0.9):
  - the spot under the cursor ends nearer the middle. **With Pan 0 this fails for a low cursor (0, 0.8)**: the steeper
    tilt pushes that spot away. Some pan, or a different pivot, is needed to keep it.
  - the view turns toward the cursor and tilts with it;
  - `goal.Scale < 1` and `≥ 1−Zoom`, which **fails if Zoom = 0**;
  - the look-vector change is under 16°. The look vector turns about yaw × cos 55° ≈ 0.57 × yaw, so yaw tops out near
    28° at a full sideways cursor;
  - the stage centre stays within ±0.5 NDC.
- **MapDiorama.spec:251**, "springs to the look in about a third of a second at any frame rate". It checks:
  - after 1/3 s, 30 fps and 144 fps agree within 1e-3 rad;
  - **the part done after 1/3 s is between 0.5 and 1**. This pins the spring speed: k 42 / c 12 gives 0.67.
  - it settles within 1 % by 1.5 s;
  - a 5 s hitch stays ≤ 1.05 × the goal;
  - it springs back to the middle.
- **MapDiorama.spec:280**, the crane settle: `Overshoot == 3°`, `Settle == 0.25`, `craneOrbit(From) == 0`, smooth
  joins, and 0 when closing after the settle. Lean gives 0.
- **MapDiorama.spec:82**, the fit: inside the band (FitX, FitBottom, FitTop), snug, centred within 0.03, the own base
  low, and `LookVector.Y == −sin(Pitch)`. It runs 3 stages × 4 downs × 6 aspects.
- **MapDiorama.spec:130**, the blend: exact at e = 0 and e = 1, monotonic climb, the field of view between 70 and 30,
  and the late orientation within 0.999.
- **MapDiorama.spec:173**, the Lean style: `leanTarget`, `stepLean` and `pose(fit, 1, 0)` turns less than 8°.
- **MapDiorama.spec:333 / 473**, the marker tests: they build pins through `fit` plus `pose(fit,0,0)` and depend on
  the fit and pitch.
- **MarkerMotion.spec:120-126** (mapview-motion's): `fit` plus `pose(fit,0,0)` plus `toScreen`. It depends on the fit
  and pitch, not on the Look numbers.
- **MapHelpers.spec:472-544**: `stepOpen` (OpenTime / CloseTime) and `MapCursor.ease`.
- Not pinning the look: TouchMath, TouchParity, TouchRouter and CrosshairSettings mention `.Look.` for the input
  Look action only. InputProcessor, Coverage and InspectGate pin the Map tap-latch, not the motion.

## 5. Jank risks, worst first

1. **Chase.** It comes from the lag plus the pan and the orbit about the centre pivot.
   - When the cursor stops over a marker, the spring keeps moving for about 0.3-0.9 s. That carries the spot under
     the cursor toward the middle.
   - At 1080p the settled shift of that spot is **157 px at x = 0.8, 219 px at the edge, and 195 px at (0.8, −0.8)**.
     The snap radius is 72 px.
   - To land on a marker that rests at x = 0.9, the cursor must settle at 0.764 (130 px short).
   - These numbers are the same on every map (pure projective geometry).
   - **Pan 0 alone still leaves 97 / 151 px**, because orbiting about the screen centre also sweeps the spot inward.
   - **Doubling the rotation with pan 0 gives 196 / 308 px.**
   - So more turn means more chase unless the pivot or anchoring changes.
2. **The touch look follows the finger's absolute position.** The goal jumps from 0 to the finger's offset as soon as
   the 14 px slop is passed, and back to 0 on lift. The springs smooth it, but a small drag gives a big swing, which
   is not the clip.
3. **Open, coupled with the crane.**
   - The look springs start on the first open frame, while the crane is moving. The +3° settle orbit always points
     the same way (as if the cursor were on the left), so with a cursor on the right it briefly opposes the look.
   - The crane's start pose is the live gameplay pose with CameraController's shake, so a hit or land shake during
     the 0.42 / 0.34 s crane wobbles the path.
   - `stepOpen` uses an uncapped dt: a 0.3 s hitch jumps k by 0.7.
   - The settle uses `os.clock()`: after a hitch it may skip to its end.
4. **The gamepad cursor starts at (0.5, 0.62)**, so on opening the goal is already y = 0.24 (+1.2° tilt and a pan
   toward the near ground). The stick has a hard dead zone and a linear speed, so the cursor velocity steps; the
   springs smooth it.
5. **One-frame stale inputs.** The look uses the previous frame's map cursor: `stepCamera` runs before
   `updateCursor`. Hover snapping uses the previous frame's pin screen positions, so a marker on the 72 px boundary
   can flicker its hover while the camera moves (about 5 px per frame at peak).
6. **Marker ZIndex comes from the screen y** (MapView 2285, 40 bands of about 27 px). Overlapping markers can swap
   draw order as the look moves them. PinSpread slots ease (`Lerp(slot, ease)`), so crowded markers trail the camera.
   Both are MapView, which is off-limits; note them, don't fix them here.
7. **Frame cost while open.** The single callback runs TargetPins, the raster refresh slices, the 72 KB MapView update
   and the camera. A spike shows as a camera stutter, because the springs are time-correct but presentation is not.
   Measure with DiagnosticsController's "RenderStepMs" or PerfProbe "MapController" in a live check.
8. **A CameraController mode change mid-open** (to Overview or Scripted) zeroes `cameraK` at once: a hard cut.
   `Camera.Focus` stays at the player 450-1100 studs away, which may cost LOD or shadow fidelity on the far stage.
9. **The springs themselves.** They are fine: ζ 0.926 on every axis, all with the same time constant, so the motion
   stays coherent; the 1/240 s sub-steps make them frame-rate independent. This is not a source of jank.
10. **The blend's e = 0.999 join** pops about 1-2 px. It is negligible.

## 6. Keeping the stage on screen, and how far it can turn

### How the fit works
`MapCamera.fit(stage, down, aspect)`:

1. **The box.** It takes the 8 corners of `bounds.X × FloorY..RoofY × bounds.Z`. The bounds come from the MapBounds
   part (`MapQuery.getBounds`). Floor and roof are the 5 % and 98 % quantiles of the top faces of the geometry and
   spawn pads.
2. **The distance.** For 4 passes, it bisects the distance (20..8000, 28 steps) until every corner projects inside
   x ∈ ±0.92 and y ∈ −0.72..0.74 (NDC, y up). The pose for this is pitch 55°, no yaw, looking along −Down.
3. **The centring.** It then slides the look point along the stage (`Shift`) so the box is centred vertically in the
   band.
4. **The cache.** The result is cached per layout and aspect.

The look is applied **after** the fit, around the rest look point. Nothing re-fits for the look; only the Scale shrinks
the distance.

### Stage boxes

These were measured from `ServerStorage.Maps`, the same way `ensureLayout` builds them:

| Map | X × Z (studs) | Floor..Roof | Down (team 1 / team 2) | Distance / Shift |
|---|---|---|---|---|
| TidewaterPlaza | 200 × 352 | 0..20 | −Z / +Z | 763 / −17.6 |
| TestArena | 136 × 200 | 1..24 | −Z / +Z | 458 / −4.9 |
| TestingMap | 272 × 479 | 128.4..179.3 | +Z / −Z | 1088 / −13.5 |

All three are long along Down, so the fit is **snug in y** (−0.72..0.74) at every aspect. The **x extent** is only:

| Aspect | x extent at rest (NDC) |
|---|---|
| 16:9 | ±0.31-0.37 |
| 19.5:9 | ±0.26-0.30 |
| 4:3 | ±0.42-0.49 |

So there is a lot of room left and right, and almost none up and down. The two teams give mirror-image results.

### Results

The limit used is the screen edge (NDC ±1, every box corner on screen). Box corners are a conservative proxy: the far
roof corners and the MapBounds margins may hold no geometry.

- **The live look already pushes the box off the bottom.**
  - With the cursor at a top corner (−1, −1) the worst corner reaches y = −1.19 (Tidewater 16:9), −1.20 (TestArena) and
    −1.18 (TestingMap). On a phone (19.5:9) Tidewater reaches −1.21; on 4:3, −1.17.
  - That is about 100 px off the bottom at 1080p, and it is the near floor corner on the side away from the cursor.
  - The cause is the **pan**. The ground under the top edge is about 300 studs (Tidewater) beyond the look point, so a
    17 % pan moves the look point about 52 studs forward. Pan alone puts the bottom at −1.00; the flatter tilt and the
    zoom add the rest.
  - Horizontally the worst is only |x| 0.53 (16:9), 0.47-0.51 (19.5:9) and 0.64-0.70 (4:3).
- **Pure rotation about the look point, with no pan or zoom, almost never leaves the screen.**
  - Yaw alone: more than 90° on every map and aspect, measured at the screen-border cursors.
  - Pitch alone: from 5° to 89° the box stays on screen; it only flattens.
  - The binding case is yaw and pitch together at a bottom corner cursor. There the steeper tilt plus the orbit swings
    a far roof corner past the **top**.
- **The largest Yaw that keeps every corner on screen for every border cursor**, with Pitch scaled with it at the live
  ratio 5/11 (degrees):

| Aspect | Map | pan 0 zoom 0 | 0.04 / 0 | 0.08 / 0 | 0.08 / 0.04 | 0.12 / 0 | 0.17 / 0 (live pan) | 0.17 / 0.04 (live) |
|---|---|---|---|---|---|---|---|---|
| 16:9 | Tidewater | 42.0 (pitch 19) | 37.5 | 33.0 | 16.0 | 8.5 | off at 0 | off at 0 |
| 16:9 | TestArena | 41.0 | 37.5 | 32.5 | 12.0 | 7.0 | off | off |
| 16:9 | TestingMap | 54.5 | 46.5 | 39.0 | 29.5 | 9.0 | off | off |
| 19.5:9 | Tidewater | 42.0 | 38.5 | 33.5 | 13.0 | 7.5 | off | off |
| 19.5:9 | TestArena | 41.0 | 38.5 | 21.0 | 10.5 | 6.5 | off | off |
| 19.5:9 | TestingMap | 54.5 | 47.0 | 40.0 | 14.5 | 7.5 | off | off |
| 4:3 | Tidewater | 42.0 | 37.0 | 32.0 | 24.5 | 10.5 | off | off |
| 4:3 | TestArena | 41.0 | 36.5 | 31.5 | 14.0 | 8.5 | off | off |
| 4:3 | TestingMap | 54.5 | 45.5 | 38.0 | 28.5 | 11.0 | off | off |

"off at 0" means the live pan of 0.17 already leaves the screen at the top-corner cursors, even with no turn.

Takeaways for v2:

- The orbit and tilt range is limited by the **pan and zoom**, not by the turn. A clip-like look (mostly rotation,
  pan of 0.08 or less, little or no zoom) leaves room for roughly 2-3× today's 11° / 5° on every map and aspect.
  - The weakest case is TestArena at 19.5:9 with pan 0.08: 21° yaw.
- Two other limits come first:
  - the MapDiorama 16° look-vector test (about 28° yaw);
  - and the chase, which grows with the turn (§5.1).

### Tools (reproducible, plain `python3 -I`)

They live in `motion_v2/tools/`:

- `mapcam.py`: a port of MapCamera with `fit`, `place`, `project`, `ground_under`, `look_goal` and `look_pose`, plus
  the three live stage boxes. It is cross-checked with Studio FreshRequire: Tidewater 16:9 gives Distance 763.24,
  Shift −17.65 and worst full look |x| 0.534, y −1.188..0.959 in both.
- `limits.py`: the rest extents, the pure yaw and pitch limits, the decomposition of the live look, and the pan/zoom
  grid above.
- `chase.py`: how far the spot under the cursor and the stage centre move once settled, and the fixed point a cursor
  must reach to land on a marker.
