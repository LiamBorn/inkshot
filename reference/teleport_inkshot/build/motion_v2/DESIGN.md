# Super Jump map camera, motion v2: final design (judge pass, 2026-10-16)

**The request.** The user asked for the stage map to turn left, right, up and down more, like the Splatoon 3 clip
(`reference/map_ref.mov`), with smoother motion. The UI stays as it is.

**The decision.** The left/right turn changes from a yaw to the clip's **tray tilt (bank)**:
- the side under the cursor sinks and the walls lean toward it;
- left/right is 17.4° per half-screen, up to 14.8° at the screen edge (the measured clip slope);
- up/down is 13° per half-screen (today 5°);
- the slide is smaller and screen-linear (0.09 of the half-width); there is no zoom;
- the filter is faster, critically damped and soft-started (90 % in 0.30 s instead of 0.55 s, with no overshoot);
- the roll now rides in through the crane, so it no longer twists at the end.

The change is confined to the pure `MapCamera` and the Look path of `MapController`. MapView, StageMapScreen, the
templates, the markers, MapCursor and PlayerConfig are not touched.

**Rollbacks:**
- the `MapCamera` attribute **`LookTuning = "V1"`** restores the 2026-10-16 Look-to numbers;
- `LookStyle = "Lean"` is the old pre-10-16 rollback and still works.

Nothing has been built yet. This page and `final/patch_final.lua` are the brief.

---

## 1. Scores

The scores run 1 to 10, where 10 is best. The safety score covers three things: the stage staying on screen, hover
use, and touch and pad. The simplicity score is the inverse of the change's risk.

| Design | Clip match | Smoothness | Safety | Simplicity | Notes |
|---|---|---|---|---|---|
| **clip-match** | **9** | 7 | 8 | 7 | The best match to the measurements: bank 17.4°/x linear to 0.7, pitch 13°/y, pan 0.09 half-width, no yaw and no zoom. It keeps today's code shape (one extra channel and a pre-filter) and has a per-fit room guard. Its ω 20 filter has the highest flick acceleration and jerk (1749°/s², 27.8k°/s³). Its crane up-vector lerp has a flaw: it **rolls an untilted shot by up to 6.4° mid-crane** whenever the player faces away from the map's Down (`final/crane_rate.txt`). Reusing `LookStyle` for a third style also complicates the rollback. |
| **feel-first** | 5 | 8 | 8 | 5 | It pivots on the floor point under the cursor, so the settled chase is zero. Its filter has the lowest jerk. The costs: the input is normalised to the stage's box, which gives about 43°/half-screen near the centre (2.5× the clip) and saturates at the stage edge. The stage bobs up to 85-92 px, and the clip's small counter-slide is gone. The lag (0.27 s ramp) is as floaty as today's. Touch stays absolute, and the late roll twist at the crane's end is kept. It is a new pose model next to LookTo. |
| **safety-first** | 7 | 7 | **9** | 4 | It rotates only, about the fitted look point, with a headroom factor that includes the settle. The bank is the clip's own cubic. Hover is best: hysteresis, aim slow-down and a dwell hold. There is no pan, against the clip's 4.6 % W, and the step has no pre-filter (an acceleration step at the start). The late roll twist stays. The dwell hold freezes the turn, which can feel sticky. It has the widest blast radius: MapCursor, PlayerConfig, a speed estimator, a hold state machine and per-device ω. |
| **FINAL** (below) | 9 | 8 | 8-9 | 7 | clip-match's look and code shape, a gentler filter (ω 16, τ 0.04), a correct crane roll, safety-first's relative touch drag, a 16-cursor room guard, a crane dt cap and a separate `LookTuning` rollback. |

---

## 2. Final values

| Knob | V2 (new default) | V1 (`LookTuning="V1"`) | Clip |
|---|---|---|---|
| `Look.Yaw` (about the vertical, per unit x) | **0** | 11° | 0 (ψ constant to 0.24°) |
| `Look.Bank` (tray tilt about the flat look axis, per unit x) | **17.4°** | 0 | 17.36 ± 0.20 °/x |
| `Look.Pitch` (per unit y; a low cursor is steeper) | **13°** | 5° | 13.6 / 12.7 °/y (low confidence) |
| `Look.Knee` (end of the linear part) | **0.7** | 1 (none) | linear to 0.70, the clip's cursor reach |
| `Look.Pan` / `PanMode` | **0.09 of the half-width per unit x, "Screen"** | 0.17 toward the ground under the cursor, "Ground" | 0.046 W/x = 0.092 half-width |
| `Look.Zoom` | **0** | 0.04 | none |
| `Look.SpringK` / `SpringC` | **256 / 32** (ω 16, ζ 1) | 42 / 12 | lag 0 on a stick cursor |
| `Look.Smooth` (one-pole before the springs) | **0.04 s** | 0 | n/a |
| `Look.TouchRange` | **0.4 × screen height past the slop** | 0 (the finger's place) | n/a |
| `Look.RoomEdge` / `RoomChase` | 0.98 NDC / 64 px at 1080p | (lookRoom returns {1, 1}) | n/a |
| `Crane.MaxDt` | **1/20 s** | math.huge | n/a |
| Unchanged | Pitch 55° (D5), FOV 30, fit band (FitX 0.92, -0.72..0.74), crane 3° / From 0.55 / Settle 0.25 s (M1), OpenTime 0.42 / CloseTime 0.34, render step Camera+2, MapCursor (snap 72 px, stick 0.75 screens/s, start (0.5, 0.62)) | | |

### Formulas

The look target c = (x, y) is `MapCamera.lookTarget`: -1..1 from the screen centre, with y down. For touch it is
`MapCamera.dragTarget` (§5).

**Response curve**, `MapCamera.lookCurve(v)`:
- Let a = min(|v|, 1).
- If a > 0.7, set u = (a - 0.7)/0.3 and a = 0.7 + 0.15·(1 - (1 - u)²).
- Then s(v) = sign(v)·a.

So s is linear to 0.7, has slope 1 at the knee (C1) and slope 0 at the edge, and s(1) = 0.85.

**Goal**, `lookGoal(fit, c, room)`, where room = {Turn, Pan} from `lookRoom`:
- Bank = 17.4°·s(x)·Turn
- Pitch = 13°·s(y)·Turn
- Yaw = 0
- Pan = right·(0.09·x·Distance·tan(15°)·Aspect·room.Pan), where right = (Down.Z, 0, -Down.X)
- Scale = 1

**Pose**, `lookPose`: `place(Center + Pan, Down, Distance, Shift, Yaw + craneOrbit, 55° + Pitch, Bank)`. `place` applies
the bank after the lookAt, about the look point:
`CFrame.new(target) * CFrame.fromAxisAngle(flatUnit(target - eye), -bank) * CFrame.new(-target) * lookAt`.
With x > 0 this tips RightVector up: the right half sinks and the walls lean right. That is the clip's sign, checked
in Studio by clip-match.

**Filter**, `stepLook`. In each 1/240 s sub-step, with dt clamped to 0..0.25:
1. Aim += (goal - Aim)·(1 - e^(-h/0.04)).
2. v += (256·(Aim - p) - 32·v)·h, then p += v·h.

This runs on six channels: Yaw, Bank, Pitch, Pan.X, Pan.Z and Scale.

| s or y | 0.35 | 0.5 | 0.7 | 0.8 | 0.9 | 1 (mouse edge) | 0.96 / 0.92 (pad clamp) |
|---|---|---|---|---|---|---|---|
| bank (°) | 6.1 | 8.7 | 12.2 | 13.6 | 14.5 | 14.8 | 14.7 |
| pitch change (°) | 4.6 | 6.5 | 9.1 | 10.2 | 10.8 | 11.05 | 10.9 |

The view pitch spans 44° (cursor at the top) to 66° (cursor at the bottom). 66° is the clip's own rest pitch.

---

## 3. What changes on screen (numbers)

| | Today (V1) | Final (V2) |
|---|---|---|
| Turn at the stage's edge (\|x\| ≈ 0.35) | 3.9° yaw: the plan spins, the walls stay upright | 6.1° bank, walls lean about 10° |
| Turn at the screen side (\|x\| 0.7 / 1) | 7.7° / 11° yaw | 12.2° / 14.8° bank, walls lean 20-25° (the clip shows about 28° at its 66°) |
| Up/down at the edge | ±5° | ±11° |
| Stage slide at the screen edge (1920 px) | about 130-168 px, perspective-amplified | 86 px (clip 88), horizontal only |
| Worst stage-box corner over every border cursor (live maps, all aspects) | -1.19..-1.28 NDC, **100-150 px off the bottom** | 0.90-0.94 NDC (0.92-0.96 with the +3° settle) |
| Settled chase (cursor parked on a floor spot, 1080p) | up to 73 px | ≤ 64 px (guarded; 48-61 px on the live maps at 16:9-4:3) |
| Dynamic chase (0.3 s glide onto a marker, then stop) | 45-47 px, back within 5 px after 0.43 s | **≤ 29 px, back within 5 px after ≤ 0.17 s** |
| Step 0→0.8: 50 % / 90 % / 99 % | 0.25 / 0.55 / 0.87 s | **0.15 / 0.30 / 0.48 s** |
| Overshoot | 0.02 % | 0 (never past the goal) |
| Ramp lag on the clip's own cursor trace / RMS error to the clip's zero-lag bank | 0.265 s / 4.90° | **0.165 s / 3.48°** (noise floor 0.85°) |
| Peak roll rate as the crane opens onto a sideways look | about 530°/s, in its last 15 % | **176°/s**, riding in linearly with the crane |
| Touch | jumps to the finger's absolute offset at the 14 px slop | follows the drag past the slop, so nothing jumps; a 0.4 × screen-height drag gives a full look |

Sources: `design_clip-match/static.txt`, `room3.txt` and `chase_dyn.txt`, plus `final/filters.txt`,
`final/final_check.txt` and `final/crane_rate.txt`.

### Filter choice

All candidates are critically damped (ζ 1) with a pre-filter where listed. Source: `final/filters.txt`.

| Filter | Clip RMS | Ramp lag | t90 | Flick peak speed | Flick peak accel | First-frame accel |
|---|---|---|---|---|---|---|
| Live k42 c12 | 4.90° | 0.265 s | 0.55 s | 37°/s | 380°/s² | 530 |
| feel-first-like ω9 τ.045 | 4.80° | 0.250 s | 0.50 s | 44 | 418 | 206 |
| safety-first ω10 | 3.87° | 0.190 s | 0.40 s | 54 | 729 | 1196 (a step) |
| ω14 τ.04 | 3.76° | 0.180 s | 0.33 s | 64 | 771 | 527 |
| **ω16 τ.04 (final)** | **3.48°** | **0.165 s** | **0.30 s** | **70** | **902** | **675** |
| clip-match ω20 τ.03 | 2.88° | 0.130 s | 0.23 s | 88 | 1240 | 1285 |

Why ω 16 with τ 0.04:
- The user asked for *smoother*. ω 20 is the closest to the clip's zero lag, but a 0.1 s mouse flick then whips the
  tray at 88°/s with 1.4× the jerk.
- The clip itself never moves faster than about 39°/s, because its cursor is a stick.
- ω 16 with τ 0.04 still halves today's lag (0.165 s vs 0.265 s) and nearly halves the 90 % time.
- It keeps the first-frame kick close to today's (675 vs 530) and holds the dynamic chase under 29 px.

---

## 4. Safety (stage on screen)

The motion is mostly rotation about the fitted look point, and the slide is small and screen-linear. Today's
perspective-amplified ground pan, which pushes the stage off the bottom, is gone. On top of that, a guard runs once
per fit.

**`MapCamera.lookRoom(fit, stage)`** returns {Turn, Pan} and is cached with the fit, under the same
`layout.Key|aspect` key. It checks two limits:
1. **Screen.** At the 16 border cursors (the corners, the edge mids and the half-points of each edge), all 8
   stage-box corners must stay within ±0.98 NDC.
2. **Chase.** For a 5×5 floor grid over the footprint, a cursor parked on a point's rest spot must leave that point
   within 64 px at 1080p.

If both hold, it returns {1, 1} after one pass (16 × 8 corner projections plus 25 poses, well under 2 ms). If not:
- when even Pan 0 fails, it bisects Turn with Pan 0 (10 steps);
- otherwise it keeps Turn 1 and bisects Pan.

So the slide gives way first, then the turn. Results (`final/final_check.txt`):

**Live maps** (Tidewater, TestArena, TestingMap; both teams; 16:9, 19.5:9, 4:3, 21:9, 16:10, 1:1):
- Turn = Pan = 1 everywhere except Tidewater at 1:1, where Pan is 0.75 (the chase guard).
- The worst corner over the full 64-cursor border is 0.902-0.942, or 0.917-0.962 with the +3° crane settle.

**Spec matrix** (3 stages × 4 downs × 6 aspects, including Down ±X, Wide, 9:16 and 1:1):
- The worst corner over the 16 room cursors is ≤ 0.9800.
- The lowest Turn is 0.424 (Wide at 21:9). The ±X layouts get 0.52-1.0.
- Tidewater and TestArena with ±Z at 16:9, 19.5:9, 21:9 and 4:3 all get {1, 1}.

**The filter can't overshoot.** It is critically damped with a one-pole in front, so each channel is a convex mix of
past goals. A 5 s hitch is clamped to 0.25 s, which reaches 0.84 of the goal.

**Known and unchanged:**
- At 9:16 the existing +3° yaw settle can already push a corner past 0.98 before any look (it is today's M1).
- Box corners are a conservative proxy: far roof corners may hold no geometry.

---

## 5. Grafts and fixes

| Piece | From | Why |
|---|---|---|
| Bank instead of yaw, 17.4°/x, knee 0.7 to s(1) = 0.85; pitch 13°/y; screen pan 0.09; no zoom | clip-match | The measured clip motion, within the clip's cursor range, eased past it. |
| Per-channel springs with an Aim pre-filter, extended from today's `stepLook` | clip-match | The same code shape. Smooth 0 is bit-identical to V1, which makes the rollback cheap. |
| Filter ω 16, τ 0.04 instead of ω 20, τ 0.03 | judge | Smoother flicks for half the lag. See §3. |
| `lookRoom` guard (slide first, then turn; 64 px chase cap) | clip-match, with safety-first's denser border | 16 cursors instead of 8. The spec checks the half-points too, and 8 cursors missed them by up to 0.002. |
| **Crane roll carry**: `rotation = lookAt(position, look) * CFrame.Angles(0, 0, rollOf(stagePose)·t)` | judge (replaces clip-match's up-vector lerp) | The up-lerp adds roll to a shot with **no** bank when the gameplay camera faces away from the map's Down: 5.4° at e 0.3, up to 6.4° mid-crane. The carry is exactly 0 without a bank, so it gives today's result there, and it is linear (176°/s peak) with one. |
| Touch `dragTarget` (the slop is subtracted, 0.4 × screen height for a full look, clamped) | safety-first | It removes the jump at the slop. Clip-match's gain-2 version still jumped by 0.03. V1 keeps the finger's absolute place. |
| `Crane.MaxDt` 1/20 s on the camera's open factor | feel-first / safety-first | A hitch at open (markers building) delays the crane instead of jumping it by 0.7. `openFactor` and the UI fades are unchanged. |
| The settle on frame time (`craneSince += min(dt, 0.1)`) | clip-match / safety-first | A hitch can no longer skip the 3° settle. Normal frames are unchanged. |
| `updateCursor` before `stepCamera` | clip-match / safety-first | The look reads this frame's mouse or stick, not last frame's. Hover still snaps to last frame's pins. |
| Separate `LookTuning` attribute ("V1") | task | `LookStyle` keeps its one meaning ("Lean"). V1 restores every 10-16 number, the ground pan, the zoom, the springs and absolute touch. |

### Considered and left out

Each of these can be added later if the live check asks for it.

- **feel-first's cursor-anchored pivot.** It gives zero chase, but the stage bobs up to 92 px and it departs from the
  clip's counter-slide. With the faster filter the dynamic chase is already under 29 px, inside the 72 px snap.
- **safety-first's dwell hover hold.** It freezes the turn while the cursor rests on a marker, which reads as sticky,
  and it needs a speed estimator and a state machine.
- **safety-first's snap hysteresis (SnapSticky 1.5), radial stick dead zone and hover slow-down.** These are good
  hover fixes, but they are MapCursor and PlayerConfig changes, outside this scope. They are the first follow-up if
  markers feel slippery on the pad.
- **Per-device ω.** On the pad the stick cursor is already smooth, so one ω is enough.
- **Raising the rest pitch to the clip's 66°.** That would undo D5 and refit every stage.
- **Bank about the cursor's ground point, or a bigger gain than the clip.** It would mean more chase for little
  visual gain.
- **The crane settle as pitch (safety-first).** M1 is approved as an orbit. It is small, on a different axis from the
  bank, and keeps its spec.

**Existing behaviour, unchanged.** When opening with the player facing about 90° off the map's Down, the first 15 % of
the crane (the gameplay-to-lookAt slerp) twists about 5.7° (`final/crane_rate.txt`). That is today's blend, outside
this request.

---

## 6. Implementation (summary; the exact brief is in the structured result and `final/patch_final.lua`)

**Studio rules.**
- WIP place, **Edit mode only, never start or stop a playtest.**
- Re-check the studio id with `list_roblox_studios`; the last one seen was 6086cbff-4b62-455f-97ab-ed1f6d845c5e.
- Use `multi_edit` exact strings on the live scripts.
- Pull before editing, check the checksum `h = (h*31 + byte) mod 2^32`, and save copies to
  `motion_v2/build/before/`, then after the edit to `motion_v2/build/after/`. The expected before-checksums are:

| Script | Size / checksum |
|---|---|
| MapController | 62637 / 1183899265 |
| MapController.MapCamera | 17912 / 2422970010 |
| Tests SuperJump/Map/MapDiorama.spec | 34867 / 2598490206 (rename it to edit, then rename it back, as camera-input did) |

**Steps:**
1. **MapCamera:**
   - `LookTuning` read at load;
   - the LOOK table (§2) and `Crane.MaxDt`;
   - `LookPose`, `LookState` and `LookRoom` types;
   - `place(..., bank?)`, `lookCurve`, `restLook` / `newLook` with Bank and Aim, `lookGoal(fit, c, room?)` with Screen
     and Ground pan;
   - `stepLook` with Aim (Smooth 0 sets Aim = goal exactly), `lookPose` passing Bank;
   - `RoomCursors`, `lookRoom`, `dragTarget`, `rollOf`;
   - the `blend` roll carry;
   - the header comment.
2. **MapController:**
   - `cameraRoom` and `craneSince` (remove `craneArrivedAt`);
   - `lookTargetNow(viewport)` replaces `lookCursor`;
   - in `stepCamera`: the room cached with the fit, `math.min(dt, Crane.MaxDt)` on cameraK, the goal with the room,
     the settle on frame time;
   - `updateCursor` moved before `stepCamera`;
   - the DevBridge `State.Look` keys.
3. **Specs:** see §7.
4. **Edit-mode checks.** FreshRequire `MapCamera` and check these on Tidewater 16:9, Down +Z:
   - for the cursor (0.8, 0): RightVector.Y > 0 (0.2357 measured);
   - `lookRoom` = {1, 1};
   - `rollOf(lookPose(lookGoal((1, 0))))` ≈ 0.4314 rad;
   - `stepLook` part at 1/3 s ≈ 0.938.
5. **Run filtered specs only:** `SuperJump/Map` (MapDiorama, MapHelpers, MarkerMotion, PinSpread, JumpMarkers,
   TurfRaster).
6. **Write `motion_v2/build/CHANGES.md`:** what changed, the checksums, the specs run and the live checks owed.

## 7. Spec changes (Tests SuperJump/Map/MapDiorama.spec)

**`:192` (Look-to) direction test.**
- Rename it "(Look-to V1)…" and keep its body when `Look.Tuning == "V1"`.
- In V2 it only asserts `Tuning == "V2"`.

**New "(Look-to V2) tips the stage toward the cursor like the clip".**
- It pins the V2 table: Yaw 0, Bank 17.4°, Pitch 13°, Knee 0.7, Pan 0.09 "Screen", Zoom 0, k256 c32, Smooth 0.04,
  TouchRange 0.4, FitX 0.92 and Pitch 55° (1.1 for Lean). It also checks lookTarget.
- For 3 stages × 4 downs at 16:9, with `room = lookRoom(fit, stage)`:
  - the rest equals `pose(fit, 0, 0)`;
  - the centre goal is all 0 with Scale 1.
- For the 6 cursors:
  - `goal.Yaw == 0` and `goal.Scale == 1`;
  - sign(pose.RightVector.Y) = sign(x) (a bank);
  - sign(LookVector · rest.Right) = sign(x);
  - the tilt sign follows y;
  - the look-vector change is < 20° (max 16.6°);
  - |centre x + 0.09·x·room.Pan| < 0.02 and |centre y| < 0.1 (measured 0.002 / 0.079).
- The old "spot comes toward the middle" check is dropped for V2. The new lookRoom test bounds the chase instead.

**`:251` springs.**
- V1 keeps the body unchanged.
- **New "(Look-to V2) glides to the look in about a quarter of a second…"** measures Bank toward
  `lookGoal(Tidewater 16:9, (1, 0.5))`, a 14.8° bank. It requires:
  - 30 and 144 fps within 1e-3 rad at 1/6 s and at 1/3 s (measured 6.6e-4 / 1.4e-5);
  - the first 1/60 s frame below 0.03 (0.007);
  - 1/6 s in [0.5, 0.75] (0.607);
  - 1/3 s in [0.88, 0.98] (0.938);
  - the peak over 2 s ≤ 1 + 1e-4 (1.000000);
  - within 1 % by frame 36, i.e. 0.6 s (reached at 0.483 s);
  - Pitch and Pan within 1 % by 1.5 s, and Scale 1;
  - a 5 s hitch ≤ 1.05 (0.84);
  - back within 1 % after 1 s on `restLook()`.

**New "(Look-to V2) response curve".**
- s(0) = 0, s(±0.5) = ±0.5, s(0.7) = 0.7, s(1) = 0.85, s(-1) = -0.85, s(2) = 0.85;
- monotonic on a 0.01 grid;
- (s(0.71) - s(0.70))/0.01 within 1 ± 0.03;
- s(1) - s(0.99) < 1e-3.

**New "(Look-to V2) lookRoom".**
- V1 returns {1, 1}.
- V2, over 3 stages × 4 downs × 6 aspects:
  - Turn and Pan are in [0, 1];
  - every corner is in front and within 0.98 + EPS for all 16 `RoomCursors`;
  - the 5×5 floor chase is ≤ 64.5 px;
  - Turn = Pan = 1 for Tidewater and TestArena with ±Z at 16:9, 4:3, 21:9 and 19.5:9;
  - the minimum Turn is ≥ 0.4 (0.424).

**New "dragTarget".**
- 0 inside the slop and at the slop;
- 1/432 just past it;
- 0.5 at slop + 216;
- -1 at -(slop + 432);
- clamped at 2000;
- (300, 400) gives (0.675, 0.9);
- range 0 gives zero.

**New "crane roll".**
- An untilted pose with a gameplay camera facing 90° off (`lookAt((20,14,60), (70,8,60))`) gives |rollOf(blend(e))|
  < 1e-3 at e 0.2, 0.4, 0.6 and 0.8.
- In V2 with a tilted pose (`lookGoal((1, 0))`, roll ≈ 0.431 rad):
  - the ends are exact;
  - |rollOf(blend(e)) - roll·e| < 1e-3 at e 0.3, 0.5 and 0.7;
  - at e 0.995 the LookVector and RightVector dots are both > 0.999.

**`:280` crane settle.** Unchanged, plus one line: `Crane.MaxDt` is 1/20 in V2 and math.huge for V1 and Lean.

**Unchanged:** `:82` fit, `:130` blend, `:173` Lean, the `:333` / `:473` markers, MarkerMotion.spec, MapHelpers.spec and
the input specs. TestHooks reads no Look fields. Update the MapDiorama header comment.

## 8. Live checks owed (coordinator, one playtest at a time)

1. **Mouse to each side.** The tray tilts toward the cursor (that side sinks, walls lean, you see their facing sides).
   Low gives a steeper view, high a flatter one. DevBridge `State.Look` shows `Tuning` "V2", Bank about ±14.8 at the
   edges, Pitch about ±11 and Room {1, 1}.
2. **A fast flick from edge to edge.** No overshoot, no jolt at the start, and it settles in about 0.3 s.
3. **Open the map with the mouse already at a side,** and once while facing sideways. The roll rides in with the crane
   with no twist at the end, and the 3° settle still plays.
4. **Hover a teammate marker** near the stage edge and in a far corner. The ring catches it and stays on it, and a
   pick works.
5. **Pad:** the stick cursor drives the same look. **Touch:** a right-side drag swings it with no jump, it springs back
   on lift, and a pin tap still jumps.
6. **Charge or flight freeze** still holds the look.
7. **Rollbacks.** `MapCamera` `LookTuning = "V1"` gives the 10-16 look on the next join. `LookStyle = "Lean"` gives
   the old lean.

## 9. Evidence

**This judge pass** (`motion_v2/final/`):
- `filters.py` / `filters.txt`: filter candidates on the clip trace, a step, a flick and the dynamic chase;
- `final_check.py` / `final_check.txt`: lookRoom with 16 cursors on the live maps and the spec matrix, the V2 spring
  numbers for the spec, the crane roll;
- `crane_rate.txt`: roll rates, and the up-lerp flaw;
- `patch_final.lua`: the reference code.

**Inputs:**
- `clip_measurements.md` and `code_map.md`;
- `design_clip-match/` (camv2.py and static, room, spec and crane checks);
- `design_feel-first/`;
- `design_safety-first/`.
