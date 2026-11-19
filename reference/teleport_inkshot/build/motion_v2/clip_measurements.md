# Super Jump map: camera motion measured in the Splatoon 3 reference clip

Source: `reference/teleport_inkshot/reference/map_ref.mov`. It is the same file as the user's Desktop recording "Screen Recording
2026-10-16 at 1.40.49 PM.mov" (both are 30,399,373 bytes): 3.845 s, 60 fps, 2940x1652.

Frames used:
- 77 frames at 0.05 s, 1470 px wide, in `clip_frames/`;
- the same times at full resolution in `clip_full/`, used for the dot-lattice step below.

All scripts are in `tools/` (the files whose names start with `clip_`, plus `common.py`, `orient.py`, `track.py` and
`cursor*.py`). Check images are in `clip_check/`.

Normalised cursor: x = (px - 735)/735 and y = (py - 413)/413, measured from the screen centre with y pointing **down**.
So |x| = 1 is the screen edge and |y| = 1 is the top or bottom edge.

## The answer

| Quantity | Reference clip | Live game today (MapCamera.Look) |
|---|---|---|
| Axis the map "turns" about for left/right | **The world forward-horizontal axis**: the stage tips like a tray (a bank or roll of the camera about its flat look direction, around the look point). There is **no** spin about the vertical axis. | Yaw about the world **vertical** axis (11° at \|x\|=1) |
| Left/right amount | **+17.4° per unit x** (fit 17.36 ± 0.20; a second patch gives 15-16; the overall range is 16-19 once the pitch uncertainty is included). The measured extreme is **±12°** at the clip's cursor limit of \|x\| ≈ 0.70. | 11° yaw at \|x\|=1 |
| Response curve | **Linear** up to \|x\| = 0.70. The cubic term -2.5 ± 1.5 °/x³ is a hint of softening only: if extrapolated, it gives about 16° instead of 17.4° at \|x\|=1. No dead zone. Right side 18.4°/x, left side 16.5°/x. | linear spring goal |
| Spin about the vertical axis (yaw ψ) | **0**. ψ = 72.88° ± 0.24° (SD over all frames). Its slope against x is -0.19 ± 0.06°/x. | 11°/x |
| Rest pitch (view elevation) | **66-68°** (lattice 66.4 ± 0.9; edge orthogonality 67.8-68.6; vertical-edge lean 68.1) | 55° |
| Up/down amount | **About +13° per unit y**: lattice +13.6 ± 2.9; ground vertical scale gives +12.7. Cursor **lower → steeper** view. **Low confidence**: the cursor only moved over -0.06 < y < +0.09 in this clip. | +5°·y, same sign |
| Pan of the stage centre | **4.6 % of screen width per unit x, opposite to the cursor** (-0.0457 ± 0.0003·x). That is 3.2 % at the clip's \|x\|=0.70, about 61 px on a 1920 px screen. y drift is under 1 % of width. | about 6.8 % (130 px of 1920 at the edge, Pan 0.17) |
| Zoom | **None**. The lattice scale is 22.64 px ± 0.10 px (0.4 %), and there is no \|x\| term. | Zoom 0.04 |
| Lag | **Zero relative to the visible cursor.** Best delay is -0.005 s (lattice) and 0.000 s (shear). The cross-correlation of the derivatives peaks at 0 (0.984). Residuals don't correlate with cursor speed (0.08° per unit/s). | spring K=42, C=12 → 63 % at 0.31 s |
| Overshoot | **None.** At every turnaround and hold, the bank equals 17.4·x within ±0.7° (the lattice noise). | ≈0 |
| What makes it smooth | The **cursor itself** is stick-driven and eased. It peaks at 2.1 half-widths/s (≈1 screen width/s), turns around in ≈0.10-0.15 s, and stops at \|x\| ≈ 0.70 (the side cards). The map pose is simply a function of where the cursor is. | mouse cursor (jumps) + spring |
| Projection | **Near-orthographic.** The edge directions of the ground axes change by ≤ ~1° across the stage; a 30° FOV would bend them by about 7°. That implies a vertical FOV of roughly ≤10°. | FOV 30 |

**Sign, in words.** With the cursor on the right:
- the right half of the stage sinks away from the camera (it moves down the screen) and the left half rises;
- blocks and walls lean toward the cursor, so you see their left-facing sides;
- the stage as a whole slides a little to the left.

So the camera has swung to the left and is looking right, toward the cursor. A cursor on the left is the mirror image.

**Sign, in Roblox terms.** Take `flat` = the camera's look vector with its Y removed, normalised. Then rotate the whole camera
rig (position and orientation) about `flat` through the look point by `-bank`, with `bank = +Bank · x`:
`CFrame.fromAxisAngle(flat, -bank)`. For x > 0 this tips `Camera.CFrame.RightVector` upward (it gains +Y).

**Up/down sign.** A cursor below the centre makes the view steeper (more top-down), so the near edge sinks away.

**The motion is a bank, not a yaw.** In image terms:
- On the stage's ground plane it is a pure **vertical shear**, y' = y + k·x with k = 0.129·x_cursor. The horizontal
  coordinates don't change: L01 = -0.0005 ± 0.002 in every frame.
- So the long edges of the stage (at 72°) barely turn (≈±1°), while its short edges (at 164°) swing ±4.5°.
  - That swing is the "turn" you see in the clip.
  - A yaw about the vertical would instead rotate both edge sets about equally.
- The same tilt also makes tall blocks lean ±28° at the extremes (measured on the big block's wall: 28.7° at t=2.80).

## How it was measured

1. **Cursor (ring).**
   - Normalised cross-correlation (NCC) with ring templates at radii 12.5-19 px, on grey.
   - Candidates that never move (static UI and stage features) were dropped.
   - A greedy constant-velocity tracker found the ring in 69 of the 76 frames after t=0.05; 7 gaps were interpolated.
     The cursor appears at t=0.05; at t=0.00 the map is still opening.
   - Every frame was checked by eye in `clip_check/cursor_check.jpg`, interpolated ones included.

2. **Stage features.**
   - 420 Shi-Tomasi corners in the reference frame t=1.00.
   - Each was tracked into every frame by NCC (17x17 patch, ±12 px search), with the window rectified through the running
     homography.
   - 201 features score above 0.8 in every frame.
   - A per-frame robust (Huber) affine fit gives:
     - the shear k = L10;
     - L01 ≈ 0;
     - the stage centroid shift.
   - The residual is a pure horizontal parallax: its x-part is 351 against a y-part of 53, it correlates 0.997 with k, and
     tall points shift toward the cursor. That is what a bank predicts.
   - A planar homography can't explain this parallax.

3. **Dot lattice (the planar "rectangle" that gives the angles).**
   - The big block's dotted top has a regular dot grid. In each full-resolution frame, autocorrelation gives the two lattice
     vectors to about 0.1 px (lengths about 21 and 22.6 px).
   - Assuming a square grid and an orthographic view, the 2x2 matrix [v1 v2] gives 4 equations and 4 unknowns per frame:
     scale, pitch θ, yaw ψ and either a roll or a bank.
   - **Roll model:** ψ would swing from 46° to 98°, so it is rejected.
   - **Bank model:** ψ (72.9 ± 0.24°), θ (66.4 ± 0.9°) and the scale (22.64 ± 0.10) all stay constant. Only the bank
     moves, from +11.8° to -12.5°.
   - This is the main measurement: the **bank γ** column in the table.

4. **Cross-checks.**
   - (a) **Edge orthogonality.** The two dominant edge directions at rest (71.7-72.1° and 164.2-164.3°), taken with zero
     roll at rest, give θ = 67.8-68.6°. This doesn't need the square-grid assumption.
   - (b) **Wall lean.** The big block's left wall leans 28.7° at bank -11.6° (t=2.80) and stands vertical at rest. Since
     tan(lean) = tan(γ)/cos(θ), that gives θ ≈ 68°. At t=1.70 the wall runs almost parallel to the top edge, so it can't be
     separated cleanly there.
   - (c) **Second dotted patch** (at screen y≈920):
     - θ 65.8°, ψ 72.8° and scale within 0.5 % of the big block's;
     - its bank tracks the big block's with correlation 0.94 and slope 0.86.
     - A third patch near the top (y≈240) is a small 3-row strip; its results were inconsistent (θ 76°), so it was ignored.
   - (d) **Shear against lattice.** The bank derived from the shear, k/cos θ, matches the lattice bank; see
     `clip_check/bank_vs_cursor.png`.
   - (e) **Edge directions per screen region.** They vary ≤ ~1° (`tools/clip_orient2.py`), so the projection is
     near-orthographic. A perspective bundle adjustment at a 30° FOV fitted poorly and was dropped.

5. **Lag, overshoot and response curve.** These come from fitting each signal against cursor x:
   - a delay grid from -0.1 to 0.3 s, with linear interpolation;
   - first-order and spring models;
   - linear, cubic and split-slope regressions.

   The files are `tools/clip_lag.py`, `clip_lag2.py` and `clip_final.py`, with results in `lagfit*.json` and
   `final_fits.json`. All fits find zero lag; the spring fit is just the cursor passed straight through. The pitch and pan
   regressions are in `final_fits.json`.

6. **Quad in the table.**
   - The stage isn't a rectangle: its top-left is cut away and black ledges stick out.
   - So the quad is the ground-axis rectangle through two physical outer-rim corners: bottom-left (366, 690) and top-right
     (1104, 140) in the t=1.00 frame. Each corner was tracked by its 6 nearest features. The other two corners come from
     that frame's lattice axes.
   - Under this near-orthographic view the quad is a parallelogram. The near/far and left/right length ratios therefore
     carry no pitch or yaw information, so the lattice is used for the angles instead.
   - A silhouette bounding quad was also tried (`tools/clip_quad.py`, thin grey in the check images). It was dropped
     because its left side jumps between the rim and the black ledge.
   - Check frames with the quad, the cursor and the lattice axes: `clip_check/check_t*.jpg` and `check_sheet.jpg`.

## Notes for the build (inferences, not measurements)

- **Axis.** To look like the clip, the left/right motion should be a bank about the flat forward axis through the look
  point, not a yaw about world Y.
  - At the game's pitch of 55° and a 30° FOV, the same bank angle shears the floor less (k = γ·cos θ). It also leans walls
    differently (tan lean = tan γ / cos θ).
  - Matching the clip's floor shear (0.129 per unit x) needs ≈13° per unit x at 55°.
  - Matching its wall lean (≈38° at \|x\|=1, extrapolated) needs about the same 17° as the clip.
  - The clip's own rest pitch is 66-68°.
- **Range.** The clip's strongest tilt (±12°) happens at its cursor limit, \|x\| ≈ 0.70. Our cursor can reach \|x\|=1.
  - With 17.4·x, the game would tilt about 17° at the screen edge, more than the clip ever shows.
  - Use ≈12° at the edge to cap the tilt at the clip's own maximum.
- **Smoothness.** In the clip the map is locked to a cursor that is already smooth.
  - With a mouse, the cursor jumps. A fast, critically damped follow (ζ ≈ 1, 63 % at about 0.08-0.12 s) on the bank input
    would imitate the stick cursor without visible lag.
  - Today's spring (63 % at 0.31 s) is about 3x slower than the clip feels.
- **Pan and chase.** The clip's stage slides only 3.2 % of the width at its extreme, and its cursor snaps to fixed side
  cards. But on the stage itself, the spot under a cursor at x=+0.68 still moves about 46 px left and 44 px down
  (1470-wide frame).
- **Other measured values.** The clip has no zoom (the game uses 0.04).
- **Pitch.** The up/down value (≈13° per unit y) is an extrapolation from \|y\| ≤ 0.09. If the tilt is the same per pixel
  in both directions, the value would be ≈10° per unit y.

## Confidence

- **High.** The axis is a bank or tray tilt with no vertical yaw, its sign, linearity up to \|x\|=0.70, zero lag, no
  overshoot, no zoom, and the pan of -4.6 %W per x. Several independent signals agree on these: the lattice, the shear,
  the edge directions and the wall lean.
- **Medium.** The bank magnitude, 17.4°/x (range 16-19). It depends on the rest pitch, 66-68°, which in turn rests on the
  square-grid or zero-rest-roll assumptions. Those two assumptions agree to within 2°.
- **Low.**
  - Anything at \|x\| > 0.70 is extrapolated.
  - The up/down gain is based on \|y\| ≤ 0.09.
  - In the last 0.25 s (t ≥ 3.55), the shear fit reads about 10 % below the linear trend, but the lattice bank doesn't. It
    is most likely a tracking artifact. It could also be the start of a select or jump.

## Per-frame table

Column notes:
- **Cursor px:** a `*` marks an interpolated position.
- **Quad:** TL, TR, BR, BL in 1470x826 pixels.
- **Long-axis and short-axis angles:** screen angles with y pointing up, from the lattice.
- **Shear k:** L10 of the stage's affine motion relative to t=1.00.
- **Bank γ:** positive means the right side sinks.
- **Pitch θ:** the view elevation.
- **Yaw ψ:** the stage axis azimuth (a vertical-axis yaw would move it).
- **Centroid:** the tracked-feature centroid. Δcentroid is a fraction of screen width relative to t=1.00.
- **t = 0.00:** the map is mid-open and has no cursor.

| t (s) | cursor px (x, y) | cursor norm x | cursor norm y | quad TL | quad TR | quad BR | quad BL | long-axis ° | short-axis ° | shear k | **bank γ °** | pitch θ ° | yaw ψ ° | centroid (x, y) | Δcentroid x (%W) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 0.00 | — | — | — | 598, -3 | 1099, 144 | 866, 834 | 365, 687 | 71.39 | 163.64 | +0.0126 | +2.14 | 65.6 | 73.02 | 819.8, 336.0 | -0.44 |
| 0.05 | 762, 412 | +0.037 | -0.002 | 596, -0 | 1101, 142 | 868, 830 | 363, 688 | 71.28 | 164.27 | +0.0065 | +0.15 | 65.5 | 72.86 | 822.7, 335.7 | -0.23 |
| 0.10 | 806, 406 | +0.097 | -0.017 | 594, 2 | 1096, 145 | 862, 828 | 359, 684 | 71.06 | 164.03 | +0.0139 | +0.51 | 65.2 | 72.72 | 818.4, 336.4 | -0.52 |
| 0.15 | 862, 400 * | +0.172 | -0.033 | 586, -1 | 1093, 150 | 862, 831 | 355, 680 | 71.28 | 163.46 | +0.0230 | +2.40 | 65.5 | 72.94 | 813.8, 337.5 | -0.84 |
| 0.20 | 917, 393 | +0.248 | -0.048 | 583, -1 | 1088, 153 | 855, 830 | 350, 676 | 71.05 | 163.01 | +0.0341 | +2.44 | 66.7 | 72.57 | 807.7, 338.3 | -1.25 |
| 0.25 | 966, 392 * | +0.314 | -0.050 | 582, -9 | 1084, 156 | 848, 837 | 347, 672 | 70.96 | 161.80 | +0.0431 | +6.26 | 65.0 | 72.79 | 803.4, 338.8 | -1.55 |
| 0.30 | 1015, 392 | +0.381 | -0.051 | 576, -6 | 1078, 160 | 846, 835 | 344, 669 | 70.99 | 161.67 | +0.0515 | +6.38 | 65.8 | 72.72 | 798.2, 339.2 | -1.90 |
| 0.35 | 1076, 393 | +0.464 | -0.048 | 572, -8 | 1073, 163 | 840, 836 | 340, 665 | 70.95 | 161.13 | +0.0636 | +7.47 | 66.3 | 72.62 | 792.3, 339.4 | -2.30 |
| 0.40 | 1116, 395 | +0.518 | -0.044 | 570, -13 | 1069, 164 | 836, 838 | 337, 662 | 70.99 | 160.57 | +0.0694 | +8.87 | 66.5 | 72.62 | 788.2, 339.4 | -2.58 |
| 0.45 | 1183, 405 | +0.610 | -0.019 | 563, -10 | 1062, 166 | 832, 835 | 333, 658 | 71.02 | 160.47 | +0.0821 | +9.46 | 65.4 | 72.80 | 782.1, 339.0 | -3.00 |
| 0.50 | 1205, 412 | +0.639 | -0.002 | 560, -14 | 1059, 168 | 831, 840 | 332, 658 | 71.26 | 159.90 | +0.0861 | +10.96 | 66.7 | 72.82 | 780.4, 338.8 | -3.11 |
| 0.55 | 1217, 423 | +0.656 | +0.024 | 556, -16 | 1058, 168 | 832, 841 | 330, 658 | 71.45 | 159.96 | +0.0858 | +11.14 | 66.9 | 72.95 | 778.6, 338.2 | -3.24 |
| 0.60 | 1185, 436 | +0.612 | +0.056 | 558, -16 | 1061, 165 | 837, 842 | 333, 661 | 71.65 | 160.27 | +0.0803 | +10.59 | 68.1 | 72.98 | 781.6, 337.5 | -3.03 |
| 0.65 | 1141, 444 | +0.552 | +0.075 | 565, -10 | 1066, 162 | 836, 838 | 335, 665 | 71.19 | 160.97 | +0.0721 | +7.79 | 68.2 | 72.58 | 786.0, 337.2 | -2.73 |
| 0.70 | 1088, 450 | +0.480 | +0.090 | 566, -15 | 1072, 158 | 843, 842 | 338, 669 | 71.52 | 161.13 | +0.0637 | +8.30 | 67.5 | 72.97 | 791.3, 337.0 | -2.37 |
| 0.75 | 1022, 450 | +0.390 | +0.090 | 575, -14 | 1078, 155 | 846, 842 | 343, 673 | 71.37 | 161.46 | +0.0540 | +7.09 | 67.5 | 72.83 | 797.4, 336.6 | -1.96 |
| 0.80 | 953, 445 | +0.297 | +0.077 | 580, -10 | 1084, 152 | 852, 839 | 348, 677 | 71.36 | 162.19 | +0.0405 | +5.36 | 66.9 | 72.89 | 804.2, 336.3 | -1.50 |
| 0.85 | 890, 437 | +0.211 | +0.058 | 584, -3 | 1090, 150 | 859, 833 | 353, 680 | 71.33 | 163.20 | +0.0302 | +1.74 | 68.2 | 72.63 | 810.3, 336.0 | -1.08 |
| 0.90 | 833, 430 | +0.133 | +0.041 | 588, -4 | 1094, 146 | 863, 833 | 357, 684 | 71.43 | 163.58 | +0.0195 | +1.71 | 66.8 | 72.90 | 816.1, 335.7 | -0.69 |
| 0.95 | 778, 423 | +0.059 | +0.024 | 595, -3 | 1098, 143 | 865, 833 | 362, 687 | 71.35 | 163.83 | +0.0093 | +0.97 | 66.5 | 72.84 | 821.2, 335.3 | -0.34 |
| 1.00 | 726, 417 | -0.012 | +0.010 | 595, -2 | 1104, 140 | 875, 832 | 366, 690 | 71.70 | 164.46 | -0.0000 | -0.27 | 66.9 | 73.07 | 826.2, 334.8 | +0.00 |
| 1.05 | 681, 411 | -0.073 | -0.005 | 605, 4 | 1108, 137 | 872, 826 | 370, 692 | 71.15 | 165.11 | -0.0086 | -2.61 | 65.4 | 72.62 | 830.4, 334.2 | +0.29 |
| 1.10 | 655, 405 | -0.109 | -0.019 | 608, 3 | 1109, 137 | 874, 828 | 372, 694 | 71.19 | 165.06 | -0.0135 | -2.50 | 65.6 | 72.65 | 832.8, 334.0 | +0.45 |
| 1.15 | 666, 400 | -0.094 | -0.031 | 606, 3 | 1109, 137 | 875, 827 | 372, 693 | 71.26 | 165.05 | -0.0114 | -2.43 | 65.8 | 72.69 | 831.7, 334.5 | +0.38 |
| 1.20 | 709, 397 | -0.035 | -0.039 | 600, 4 | 1104, 140 | 871, 826 | 368, 690 | 71.30 | 164.88 | -0.0033 | -1.51 | 65.4 | 72.82 | 827.6, 335.4 | +0.10 |
| 1.25 | 772, 396 | +0.050 | -0.041 | 589, 2 | 1100, 145 | 873, 829 | 362, 686 | 71.64 | 164.35 | +0.0070 | +0.85 | 65.4 | 73.24 | 821.8, 336.4 | -0.30 |
| 1.30 | 843, 396 * | +0.147 | -0.041 | 584, -1 | 1093, 149 | 865, 831 | 356, 681 | 71.50 | 163.54 | +0.0193 | +2.34 | 66.2 | 73.05 | 815.1, 337.4 | -0.75 |
| 1.35 | 914, 396 | +0.244 | -0.041 | 581, -6 | 1088, 153 | 859, 835 | 351, 676 | 71.38 | 162.62 | +0.0329 | +4.94 | 65.3 | 73.11 | 808.2, 338.2 | -1.22 |
| 1.40 | 978, 397 * | +0.331 | -0.039 | 576, -7 | 1082, 157 | 852, 836 | 346, 672 | 71.30 | 161.98 | +0.0458 | +5.93 | 66.5 | 72.89 | 801.3, 338.7 | -1.69 |
| 1.45 | 1043, 398 | +0.419 | -0.036 | 571, -8 | 1076, 160 | 847, 835 | 342, 667 | 71.27 | 161.66 | +0.0571 | +6.47 | 67.2 | 72.78 | 795.1, 339.1 | -2.11 |
| 1.50 | 1101, 400 | +0.498 | -0.031 | 564, -11 | 1070, 163 | 844, 837 | 338, 663 | 71.47 | 161.06 | +0.0694 | +8.66 | 66.3 | 73.07 | 789.8, 339.2 | -2.47 |
| 1.55 | 1157, 402 | +0.574 | -0.027 | 563, -15 | 1064, 166 | 836, 841 | 335, 660 | 71.29 | 160.15 | +0.0769 | +10.66 | 65.5 | 73.01 | 784.2, 339.1 | -2.85 |
| 1.60 | 1209, 407 | +0.645 | -0.015 | 556, -17 | 1059, 169 | 829, 840 | 326, 654 | 71.09 | 159.69 | +0.0883 | +11.14 | 66.5 | 72.67 | 778.9, 338.7 | -3.22 |
| 1.65 | 1237, 413 | +0.683 | +0.000 | 550, -19 | 1056, 169 | 828, 839 | 322, 650 | 71.26 | 159.58 | +0.0908 | +11.77 | 66.2 | 72.86 | 776.7, 338.4 | -3.37 |
| 1.70 | 1229, 417 | +0.672 | +0.010 | 552, -19 | 1057, 169 | 826, 843 | 322, 655 | 71.12 | 159.57 | +0.0928 | +11.63 | 65.7 | 72.82 | 777.1, 338.5 | -3.33 |
| 1.75 | 1195, 417 | +0.626 | +0.010 | 562, -18 | 1061, 165 | 831, 842 | 333, 659 | 71.26 | 159.85 | +0.0828 | +11.01 | 67.0 | 72.77 | 780.9, 338.5 | -3.08 |
| 1.80 | 1153, 417 | +0.569 | +0.010 | 559, -16 | 1065, 165 | 835, 838 | 329, 657 | 71.16 | 160.40 | +0.0773 | +9.54 | 66.8 | 72.73 | 784.6, 338.5 | -2.83 |
| 1.85 | 1108, 416 | +0.507 | +0.007 | 569, -12 | 1069, 162 | 838, 839 | 338, 664 | 71.13 | 160.76 | +0.0694 | +8.44 | 67.3 | 72.63 | 789.1, 338.4 | -2.52 |
| 1.90 | 1055, 415 | +0.435 | +0.005 | 569, -10 | 1074, 161 | 847, 839 | 341, 668 | 71.45 | 161.33 | +0.0597 | +7.55 | 67.8 | 72.87 | 794.2, 338.3 | -2.17 |
| 1.95 | 1000, 413 | +0.361 | +0.000 | 575, -9 | 1080, 157 | 849, 837 | 344, 671 | 71.27 | 161.80 | +0.0489 | +6.33 | 66.6 | 72.86 | 799.8, 338.2 | -1.79 |
| 2.00 | 946, 410 * | +0.287 | -0.008 | 580, -7 | 1085, 154 | 853, 836 | 348, 675 | 71.21 | 162.31 | +0.0408 | +5.21 | 65.8 | 72.90 | 804.4, 337.8 | -1.48 |
| 2.05 | 892, 406 * | +0.214 | -0.016 | 587, -2 | 1089, 152 | 855, 832 | 352, 678 | 70.94 | 163.01 | +0.0297 | +2.84 | 65.5 | 72.64 | 809.7, 337.5 | -1.12 |
| 2.10 | 839, 403 * | +0.141 | -0.024 | 594, -1 | 1094, 149 | 857, 831 | 357, 682 | 70.83 | 163.34 | +0.0199 | +2.09 | 64.9 | 72.61 | 815.3, 337.0 | -0.74 |
| 2.15 | 785, 400 | +0.068 | -0.031 | 592, 3 | 1100, 145 | 869, 826 | 361, 685 | 71.22 | 164.44 | +0.0110 | +0.11 | 64.6 | 72.92 | 820.5, 336.5 | -0.39 |
| 2.20 | 733, 395 | -0.003 | -0.044 | 596, 7 | 1103, 143 | 872, 824 | 366, 688 | 71.25 | 164.97 | +0.0003 | -1.31 | 64.7 | 72.89 | 825.6, 335.7 | -0.04 |
| 2.25 | 683, 390 | -0.071 | -0.056 | 604, 3 | 1106, 138 | 872, 827 | 370, 691 | 71.25 | 164.88 | -0.0092 | -2.73 | 66.7 | 72.56 | 830.2, 335.1 | +0.27 |
| 2.30 | 631, 388 | -0.141 | -0.061 | 608, 6 | 1111, 135 | 878, 825 | 374, 695 | 71.32 | 165.55 | -0.0190 | -3.85 | 65.8 | 72.67 | 835.1, 334.3 | +0.61 |
| 2.35 | 593, 389 | -0.193 | -0.058 | 609, -3 | 1114, 133 | 882, 833 | 378, 697 | 71.70 | 164.93 | -0.0266 | -1.21 | 66.2 | 73.11 | 838.7, 333.4 | +0.86 |
| 2.40 | 534, 392 | -0.273 | -0.051 | 617, 4 | 1117, 129 | 884, 826 | 384, 701 | 71.47 | 166.02 | -0.0364 | -5.40 | 66.3 | 72.66 | 844.0, 332.0 | +1.21 |
| 2.45 | 478, 395 | -0.350 | -0.044 | 616, 10 | 1121, 126 | 894, 820 | 390, 705 | 71.91 | 167.12 | -0.0464 | -7.21 | 65.7 | 73.02 | 849.2, 330.4 | +1.56 |
| 2.50 | 427, 397 | -0.419 | -0.039 | 626, 4 | 1125, 120 | 893, 824 | 395, 708 | 71.77 | 166.89 | -0.0550 | -7.84 | 66.5 | 72.74 | 853.5, 329.1 | +1.86 |
| 2.55 | 380, 397 | -0.483 | -0.039 | 629, 6 | 1127, 117 | 898, 821 | 400, 711 | 71.93 | 167.50 | -0.0637 | -9.48 | 66.5 | 72.77 | 857.5, 327.7 | +2.13 |
| 2.60 | 333, 396 | -0.547 | -0.041 | 631, 12 | 1130, 118 | 904, 820 | 405, 713 | 72.15 | 167.96 | -0.0714 | -9.66 | 66.0 | 73.03 | 862.0, 326.3 | +2.44 |
| 2.65 | 283, 394 | -0.615 | -0.046 | 637, 5 | 1133, 108 | 906, 819 | 410, 716 | 72.33 | 168.32 | -0.0787 | -11.74 | 66.8 | 72.92 | 865.9, 325.0 | +2.70 |
| 2.70 | 238, 393 | -0.676 | -0.048 | 633, 11 | 1134, 111 | 917, 818 | 416, 719 | 72.90 | 168.76 | -0.0868 | -11.90 | 67.2 | 73.44 | 869.3, 323.7 | +2.93 |
| 2.75 | 219, 393 | -0.702 | -0.048 | 638, 12 | 1136, 109 | 916, 818 | 418, 720 | 72.71 | 168.89 | -0.0876 | -11.90 | 66.4 | 73.33 | 871.6, 323.0 | +3.09 |
| 2.80 | 222, 394 | -0.698 | -0.046 | 638, 10 | 1136, 109 | 915, 819 | 417, 720 | 72.74 | 168.70 | -0.0899 | -11.56 | 66.8 | 73.35 | 870.9, 323.0 | +3.04 |
| 2.85 | 247, 395 | -0.664 | -0.044 | 633, 13 | 1135, 112 | 916, 818 | 414, 719 | 72.82 | 168.80 | -0.0834 | -11.31 | 66.6 | 73.48 | 868.4, 323.9 | +2.87 |
| 2.90 | 286, 398 | -0.611 | -0.036 | 635, 12 | 1133, 109 | 908, 813 | 410, 716 | 72.27 | 169.04 | -0.0778 | -11.62 | 64.9 | 73.09 | 865.6, 325.0 | +2.68 |
| 2.95 | 326, 400 | -0.556 | -0.031 | 632, 5 | 1131, 111 | 905, 820 | 406, 714 | 72.32 | 167.99 | -0.0708 | -9.92 | 66.5 | 73.12 | 861.9, 326.2 | +2.43 |
| 3.00 | 364, 400 | -0.505 | -0.031 | 629, -1 | 1128, 115 | 901, 828 | 402, 712 | 72.32 | 166.91 | -0.0660 | -8.96 | 68.9 | 72.96 | 859.1, 327.1 | +2.24 |
| 3.05 | 406, 400 | -0.448 | -0.031 | 622, 6 | 1126, 119 | 900, 823 | 397, 709 | 72.24 | 167.33 | -0.0586 | -7.91 | 66.6 | 73.19 | 855.2, 328.2 | +1.98 |
| 3.10 | 460, 401 | -0.374 | -0.029 | 624, 8 | 1123, 122 | 890, 820 | 391, 706 | 71.56 | 167.10 | -0.0498 | -7.60 | 65.2 | 72.72 | 850.6, 329.7 | +1.66 |
| 3.15 | 524, 403 | -0.287 | -0.024 | 607, 1 | 1118, 126 | 896, 826 | 385, 702 | 72.39 | 166.31 | -0.0377 | -3.55 | 66.1 | 73.66 | 844.9, 331.2 | +1.28 |
| 3.20 | 587, 407 | -0.201 | -0.015 | 614, 4 | 1114, 130 | 879, 825 | 379, 698 | 71.31 | 165.84 | -0.0251 | -4.41 | 65.4 | 72.68 | 838.9, 332.5 | +0.87 |
| 3.25 | 625, 413 | -0.150 | +0.000 | 612, 3 | 1111, 133 | 874, 826 | 375, 696 | 71.13 | 165.44 | -0.0186 | -3.63 | 65.4 | 72.56 | 835.5, 333.1 | +0.64 |
| 3.30 | 618, 417 | -0.159 | +0.010 | 611, 6 | 1112, 132 | 877, 823 | 376, 697 | 71.23 | 165.84 | -0.0195 | -4.70 | 65.5 | 72.58 | 836.2, 332.8 | +0.68 |
| 3.35 | 564, 420 | -0.233 | +0.017 | 609, -5 | 1116, 128 | 888, 834 | 381, 700 | 72.09 | 165.27 | -0.0283 | -3.90 | 69.4 | 73.00 | 841.3, 331.7 | +1.03 |
| 3.40 | 487, 420 * | -0.337 | +0.016 | 620, 0 | 1121, 123 | 890, 828 | 389, 705 | 71.85 | 166.25 | -0.0425 | -6.30 | 67.5 | 72.84 | 848.6, 329.7 | +1.53 |
| 3.45 | 410, 419 | -0.442 | +0.015 | 632, 0 | 1126, 117 | 891, 827 | 397, 710 | 71.67 | 166.65 | -0.0565 | -7.49 | 66.7 | 72.66 | 854.8, 327.7 | +1.95 |
| 3.50 | 353, 413 | -0.520 | +0.000 | 635, 11 | 1129, 118 | 897, 820 | 403, 713 | 71.68 | 167.75 | -0.0654 | -11.23 | 66.4 | 72.38 | 859.6, 326.5 | +2.28 |
| 3.55 | 279, 406 | -0.620 | -0.017 | 634, 3 | 1131, 109 | 904, 821 | 407, 715 | 72.33 | 167.99 | -0.0740 | -11.07 | 67.3 | 72.95 | 863.3, 325.3 | +2.53 |
| 3.60 | 224, 404 | -0.695 | -0.022 | 633, 14 | 1132, 115 | 909, 817 | 410, 716 | 72.39 | 168.61 | -0.0783 | -11.44 | 66.1 | 73.09 | 864.9, 324.8 | +2.63 |
| 3.65 | 219, 404 | -0.702 | -0.022 | 634, 15 | 1132, 114 | 908, 815 | 411, 717 | 72.31 | 168.80 | -0.0772 | -11.27 | 65.3 | 73.12 | 866.2, 324.7 | +2.73 |
| 3.70 | 219, 405 | -0.702 | -0.019 | 636, 11 | 1133, 113 | 908, 819 | 411, 717 | 72.31 | 168.40 | -0.0798 | -12.41 | 67.0 | 72.83 | 866.1, 324.2 | +2.72 |
| 3.75 | 219, 406 | -0.702 | -0.017 | 632, 15 | 1133, 113 | 913, 816 | 412, 717 | 72.63 | 168.87 | -0.0818 | -12.17 | 66.5 | 73.22 | 866.4, 324.1 | +2.74 |
| 3.80 | 219, 409 | -0.702 | -0.010 | 635, 12 | 1132, 112 | 909, 818 | 412, 718 | 72.47 | 168.61 | -0.0813 | -12.48 | 66.9 | 72.99 | 867.0, 324.0 | +2.78 |
