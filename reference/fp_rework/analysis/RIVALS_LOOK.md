# RIVALS first-person look — target spec vs our render (fp-ref-analysis, 2026-10-20)

User (via lead): remove sprint + grapple; *"1st person view to look more like this video"* (= `ref/ref2_movement.mov`).
Still: `analysis/stills/rivals_vs_ours.jpg` (both at the same 80° vertical FOV, scaled to the same height, crosshair centred).

**Units.** Both views use **80° vertical FOV**, so positions are given as offsets from the crosshair in **units of
screen height H** (x right +, y down +). That's aspect-independent. For a **1920×1080** render:
`px = 960 + dx·1080`, `py = 540 + dy·1080`. Screen right edge = +0.889 H, bottom edge = +0.5 H.
Camera space (three.js, 80° v): a point (x, y, z<0) lands at `dx = x / (−z) / 1.678`, `dy = −y / (−z) / 1.678`.

Measured on RIVALS **ready** frames 10.7–11.3, 12.2, 14.9–16.0, 22.98–23.17 s (median; spread ±0.01 H unless noted),
firing 12.2–13.8 s, slide 17.07–17.42 s, run 18.30–18.45 s; ours on `videos/weapons_run.mp4` 3.4 s (AK hold) and
`weapons_fire.mp4` 3.3 s (same pose). Per-frame RIVALS numbers: `analysis/data/rivals_pose.json`.

## 1. The gun — ready / hip pose (the one that matters most)
| | **RIVALS (target)** | **Ours today (AK)** | Change |
|---|---|---|---|
| Nearest gun pixel to the crosshair | **(+0.066, +0.022) H**, 0.07 H away → px (1031, 564) | (+0.141, +0.093) H, **0.17 H** away | **move in 2.4×** |
| Muzzle / barrel-tip centre | **(+0.055, +0.047) H** → px (1019, 591) | (+0.148, +0.106) H → px (1120, 654) | tip ~0.1 H closer, up-left |
| Gun box (left, top) | **(+0.018, +0.005) H** → px (979, 545): the gun's top-left corner sits right at the crosshair's lower-right | (+0.139, +0.081) H → px (1110, 628) | |
| Gun box (right, bottom) | **runs off the right edge and off the bottom** | right +0.769 H (px 1790), bottom | must reach both edges |
| Where it meets the **bottom edge** | **from +0.15 H (px 1122) to the right corner** | +0.36…+0.77 H only | anchor in the corner |
| Where it meets the **right edge** | **from ≈ +0.29 H (py ≈ 853) down to the corner** | doesn't touch (0.12 H gap) | |
| On-screen axis (muzzle → near end) | **≈ 30° below horizontal** (21–35° frame to frame) | ≈ 29–31° | **keep** |
| Visible area | **≈ 13–15 % of the frame** (8.6–9 % outside the HUD box) | ≈ 6–7 % | **~2× bigger** |
| Centroid | (+0.27, +0.265) H → px (1252, 826) | ≈ (+0.42, +0.32) H | |
| View of the gun | barrel points **almost straight ahead** (yaw-in *est.* 10–15°): you see the **top face along its whole length** + a sliver of the left side; strong perspective — the near end is **≈ 3× wider** than the muzzle end (close to the lens) | **side profile** (yaw *est.* 35–40°): the side panel + tank fill the view, top face barely seen; near end only ≈ 1.6× the muzzle width | **cut the yaw, bring the near end to the lens** |
| Pitch | gun sits below the eye and points slightly up toward the crosshair (*est.* 5–10°) | similar | keep |

**Camera-space recipe (80° v).** Pin the **muzzle** at screen (+0.055, +0.047) H — e.g. at depth 2.3 studs:
**x ≈ +0.21, y ≈ −0.18, z = −2.3**. Then make the gun's **near end project past the bottom-right corner** — e.g. a
point at z = −0.45 needs **x ≥ +0.67, y ≤ −0.38**. That line has **yaw-in ≈ 14°, pitch-up ≈ 6°**, which is the RIVALS
look. (If the AK's near end can't reach z ≈ −0.45 without clipping the near plane, scale the viewmodel or push the
near plane to ~0.05 — RIVALS' gun clearly passes very close to the lens.)

## 2. Arms / hands
| | **RIVALS (target)** | **Ours today** |
|---|---|---|
| Which | **one forearm** — the support (left) arm; **no hand visible** (it disappears under the gun); the trigger hand is off-screen bottom-right behind the gun | left forearm to the foregrip (+ a small yellow hand block) |
| Shape | **thick flat-shaded block** (Roblox arm, square-cut), no rounding | thin round cylinder, smooth shading |
| Position at the bottom edge | **−0.115 … +0.147 H** (px 836 … 1119): **0.26 H wide** (≈ 283 px) | −0.05 … +0.05 H: 0.10 H wide |
| Top end | hidden under the gun at **+0.25 H** below the crosshair (py ≈ 810) | reaches the foregrip at ≈ (+0.19, +0.21) H |
| Angle | **≈ vertical: 0° ± 5°** (−7…+8° frame to frame) | leans ≈ 35° to the right |
| Colour | avatar skin, flat: lit **#E1BC9A** (225,188,154), shade **#C49475** (196,148,117) | pale peach, gradient-shaded |
| Grappler (glove) | black glove on the hand — not needed now (grapple removed) | — |

## 3. Other poses
| Pose | RIVALS | Note |
|---|---|---|
| **Firing** | **same as the ready pose** (no separate stance). Each shot lifts the gun's top to **−0.05 H** (above the crosshair) and steepens the axis to **41–55°** for 1–2 frames, then back; a small white-teal flash at the muzzle | keep "hip = fire" |
| **Run** (full run speed; sprint is removed) | gun lies across the **bottom-left**: box x **−0.61 … ≥ +0.44 H**, y **+0.17 H … bottom**; nearest point (−0.16, +0.28) H (0.31–0.34 H from the crosshair); axis **≈ 10°**; **no arm visible**. Enter 0.10–0.27 s, exit 0.03–0.15 s (fire cancels at once) | your `sprint` pose is this |
| **Slide** | gun swings in and **cants ≈ 20° clockwise**: nearest point **(+0.033, +0.033) H** (the closest of any pose), axis **44–47°**, forearm from the **bottom-left** (−0.43 … −0.10 H, 0.30–0.33 H wide) leaning **38–43° right**, top at +0.17…+0.19 H. World roll only ≈ 4° | |

## 4. Everything else in the view that differs
| Item | RIVALS | Ours (videos) | ★ |
|---|---|---|---|
| Centre of the screen | only the bracket crosshair + a small ability icon/bar below-right | crosshair + ink arc (fine) | keep minimal |
| HUD clutter | panels at the left edge (tasks) and bottom-right (weapons), HP bottom-left; nothing in the top half | mock-up keycap strip (top-left), STATE readout (top-right), big captions bottom-left that cover the forearm area | in the RIVALS-look clips, shrink/hide the readout + keycaps during gun shots; keep captions clear of the bottom-centre forearm |
| Gun shading | dark, flat-shaded faceted body with bright emissive accents → reads heavy and close | bright ivory, soft shading → reads lighter/further | optional: a touch less specular / slightly darker viewmodel exposure (keep the user's two-tone colours) |
| Horizon | usually 0.05–0.10 H above the crosshair (camera pitched slightly down while playing) | at the crosshair (pitch 0) | optional: pitch the demo camera −3…−5° in gun shots |
| Motion at rest | very still (±0.3 % W / ±0.6 % H drift, 0.3–0.5 Hz), no camera bob | matches after the engine change | keep |
| Camera roll | none on turns/strafe; ≈ 4° in the slide only | engine updated | keep |
| FOV | 80° v (≈ 109° h at 1.68:1) | 80° v (112° h at 16:9) | keep |

## 5. Quick checklist for the re-pose (render one frame, measure these)
1. Nearest gun pixel ≈ **0.07 H** from the crosshair, at its lower-right (+0.066, +0.022).
2. Muzzle centre ≈ **(+0.055, +0.047) H**.
3. Gun touches the **bottom edge from +0.15 H** to the corner and the **right edge from +0.29 H** down.
4. Axis ≈ **30°**; top face visible along the gun; near end ≈ 3× the muzzle-end width.
5. Gun ≈ **13–15 %** of the frame.
6. One thick, vertical, flat skin-tone forearm at the bottom centre, **0.26 H wide**, top hidden at **+0.25 H**.
7. Firing doesn't change the pose; run = bottom-left side-on; slide = 20° cant, tip 0.05 H from the crosshair.
