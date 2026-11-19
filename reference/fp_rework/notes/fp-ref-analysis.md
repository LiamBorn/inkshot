# fp-ref-analysis — what to take from the two reference videos (2026-10-20)

Measured numbers live in `analysis/REF.md` (per-frame curves in `analysis/data/`, 14 page stills in
`analysis/stills/` + `index.json`). This note turns them into recommendations (★ = recommended) and decisions the
lead/user may want to make. Nothing here touches Studio or the WIP place.

## How to read the two refs
- **ref1 (water-gun game)** is the reference for **calm first-person gun handling + firing + the sniper scope**.
  Clean 60 fps, so its timing curves are reliable. Its movement is ordinary Roblox walking; nothing fast.
- **ref2 (RIVALS)** is the reference for **fast movement**: slide, grapple pull, run pose, crosshair spread and tilt.
  The capture stutters (15–30 unique frames/s), so its *poses and amounts* are reliable but its timings are ±50 ms.
- Both keep the **camera itself very still** (no head bob, no landing dip, no turn/strafe roll I could see). The "smooth and
  clean" feel the user asked for comes from that: the camera only moves when the player moves it (or during big moves:
  a 4° slide lean, the grapple roll), and the gun and crosshair do the rest.

## ★ Recommendations

### Camera (fp-engine-movement)
1. ★ **FOV**: ref1 ≈ 73° v (Roblox's default class), RIVALS ≈ 80° v / 109° h at 1.68:1. Today's first person is
   120° h (82 + 38). ★ Default first-person FOV **≈ 80° vertical (≈ 110° h at 16:9)** — the RIVALS value — with the
   existing slider. 120° h is wider than either ref and stretches the edges.
2. ★ **No camera head bob** while walking/running (both refs). Keep bob on the **gun only** (item 6). If the plan keeps
   camera bob, keep it far below today's 0.08 studs. (Engine `T.cam.bob.height 0.07` / `roll 0.45` are not in the refs.)
3. ★ **No landing dip / no FOV kick by default.** I could not see either in the refs (a ≤ 5° FOV change could hide in
   the noise). The refs sell speed with **speed lines + tilt + the run pose** instead. The engine's
   `fovKick {sprint 4, slide 8, grapple 12}` is an *addition*; if kept, keep it ≤ 4–5° and behind a setting.
4. ★ **Slide = small camera roll (≈ 4°) + big HUD/viewmodel tilt (20°)** — *corrected 2026-10-20*: RIVALS rolls the
   **world only ≈ 4°** (camera leans right; measured −3.9…−4.6° on screen, held), while the **crosshair group and the gun
   tilt 20° clockwise on screen**. **Eye drops to ~50–55 %** (*est.* −2 to −2.5 studs; engine `slide.drop` ≈ 2 matches).
   Both tilts start within one frame and are held for the whole slide; the HUD/gun tilt eases back in ≈ 0.22 s
   (τ ≈ 0.07 s), the world roll in ≈ 0.12 s. ★ Camera roll **≈ 4°** (engine `T.cam.lean.slide 3.5` was right after all),
   ★ viewmodel cant + crosshair tilt **20°**, fast ease-in (≈ 0.05–0.08 s) so it is clean at 60 fps (D-R1).
4b. ★ **No turn roll, ≤ 1–2° strafe lean.** Neither ref rolls the camera into turns (measured slope +0.8° / −0.3° per
   100°/s of yaw, i.e. ≈ 0) and world roll stays within ±2° (method noise) while strafing. Today's game rolls 3° into a
   strafe and 5° (max 8°) into a turn → ★ turn lean **0°**, strafe lean **0–1.5°** (D-R7).
5. ★ **Speed lines**: white radial wedges, outer 60 % of the screen (start at ~40–45 % of the half-diagonal, run off the
   edge), ~10–14 lines, ≈ 0.5 % W thick at the edge tapering inward, alpha fading toward the inner tip; **only above a
   speed threshold** (ref: only the top of the grapple pull, 0.7 s); on/off within ~2 frames; **re-randomise the line set
   every ~0.08 s**. Use for jump pads, Super Jump, slide-jump and any new fast move (not for plain sprint).

### Viewmodel (fp-weapon-anims)
6. ★ **Idle/walk**: gun-only vertical bob **±0.35 % H at 2 Hz** with a small pitch wobble (gun tips forward/back);
   almost no sideways slide. Idle drift ±0.3 % W / ±0.6 % H at ~0.3–0.5 Hz.
7. ★ **Turn sway**: gun trails the camera by **≈ 0.15 s**, opposite to the turn, critically damped (no overshoot);
   total travel ≤ 1 % W for normal turns.
8. ★ **Placement**: big guns (AK, Burst, Shotgun, RPG, Sniper) like ref1's Blaster / RIVALS' Distortion: fill the
   bottom-right ~40 % W × 50 % H, barrel tip **~5–12 % W right and 4–8 % H below** the crosshair, yawed in 10–15°.
   Pistol like ref1's Water Pistol: smaller (≈ 13 % W × 38 % H), upright, more to the right (x 0.80–0.93).
9. ★ **Arms**: show the avatar's own arm(s) (shirt-colour sleeve + skin hand, blocky Roblox style). ref1 shows one
   blocky dark arm; RIVALS shows bare forearms. Rifles two-handed (matches today's third-person two-handed hold) (D-R2).
10. ★ **Recoil (heavy single shot: Shotgun, RPG, Sniper hip, Pistol smaller)**: 1-frame snap, peak at ~33 ms:
    muzzle up ~7–8 % H (*est.* 4–6° pitch) + toward centre ~3 % W + back toward the camera; **hold ~50 ms**; return
    **home by ~0.22 s** with no overshoot (critically damped, ω ≈ 32–37 rad/s — engine `recoil {omega 32, zeta 0.8}`
    is close; ★ zeta 1.0 to remove the overshoot the ref doesn't have). Auto guns: scale per shot down to ~20–30 %.
11. ★ **Run pose** (RIVALS): when moving fast (sprint / long run) lower the gun to the bottom-left and turn it
    sideways (barrel pointing right, ~+10° on screen), arm mostly hidden. **Enter 0.15–0.25 s, exit 0.08–0.12 s;
    firing / ADS / slide cancels it at once.** This is the single biggest "RIVALS feel" item for running with a gun.
12. ★ **Swap**: lower 0.15 s → (≤ 0.08 s empty) → raise from bottom-right 0.1 s. **Skip RIVALS' 1-second show pose.**
13. ★ **Slide gun**: canted ready pose — on screen the gun turns ≈ 20° clockwise (more upright, centred under the
    crosshair), the same angle as the crosshair tilt, while the world tilts only ≈ 4°; barrel kept near the crosshair so
    the player can shoot while sliding.
14. ★ **Ink, not water** (ref1's look adapted): muzzle = a glossy team-ink blob/bubble (~6–8 % W at the muzzle, 2–3
    frames) + a short splash of droplets instead of white mist; heavy shots lob a goo orb like ref1's Blaster
    (rises ~6 % H, falls onto the target, shrinks with distance); impact = a splat that **stays on the floor** plus
    2–5 % W droplets living ~0.25–0.35 s (ref1 impact lifetime).

### Crosshair + scope (fp-crosshairs — their notes already match on tilt and scope)
15. ★ **Spread tiers like RIVALS' brackets**: still 3.7 % W · walk 4.6–5.1 · slide start 7.7 decaying with speed ·
    air 9.6–9.8 (cap). **Grow within one frame, shrink over ≈ 0.3 s.** (fp-crosshairs' true-cone X1 can produce these.)
16. ★ **Crosshair tilts 20° in the slide** — a HUD tilt (exactly 20.0°, held, eased back in ≈ 0.22 s), much bigger than the
    camera's own ≈ 4° roll. No crosshair tilt outside slides.
17. ★ **Sniper**: raise **0.12 s** (0.17 s with lead-in) → gun hidden 1 frame → **full-screen black overlay**, clear circle
    **≈ 93 % of screen height** (52.6 % W), thin cross + thick posts from the ring in to 0.63 R, HUD hidden, circle never sways; scoped shot =
    beam from the lens' bottom edge to the centre in one frame + an ink mist/splash fading in ~0.4 s; no kick while
    scoped. fp-crosshairs' 0.07 s iris instead of a hard cut is a fine smoothing (the ref hard-cuts).
18. ★ **Hit feedback**: neither ref has crosshair hit-markers worth copying (ref1 only pops "+4" pickups). Keep the live
    D7/D22 hit ticks and colours.

## Copy / adapt / don't copy (short)
- **Copy**: calm camera + small gun-only bob; recoil shape; run pose with asymmetric timing; slide = low camera + 4° camera
  roll + 20° gun/crosshair tilt;
  spread tiers; speed lines over a threshold; fast scope.
- **Adapt**: water stream/mist → gooey team ink with drips and floor splats; grapple speed/roll → jump pads, Super
  Jump, Ink Surge (IP-safe plan), slide-jump; ref1's single blocky arm / RIVALS skin forearms → the avatar's own arms.
- **Don't copy**: the Grappler and the Distortion field (RIVALS weapons), RIVALS' 1 s swap show pose, ref1's frozen
  viewmodel in dialogue, any Splatoon-patented move (see `reference/ip_safe_redesign/PLAN.md`).

## Decision candidates for the lead
| # | Question | Options | ★ |
|---|---|---|---|
| D-R1 | Slide tilt | RIVALS: camera ≈ 4° + gun/crosshair 20° · whole view 20° · softer · off | ★ the RIVALS split (4° world, 20° HUD/gun), tunable |
| D-R7 | Strafe / turn camera lean | refs: none (turn) / ≤ 1–2° (strafe) · today 3° / 5° (max 8°) | ★ turn 0°, strafe 0–1.5° |
| D-R2 | First-person arms | avatar arms (sleeve + hand) · gun only (today) · RIVALS skin forearms only | ★ avatar arms, two-handed rifles |
| D-R3 | Default FOV in first person | 80° v (RIVALS) · keep 120° h (today) · 70° v (ref1) | ★ 80° v ≈ 110° h at 16:9, slider kept |
| D-R4 | Camera bob / landing dip / FOV kicks | none (refs) · small · today's values | ★ none by default; gun carries the motion |
| D-R5 | Run pose (gun low + sideways while running) | yes (RIVALS) · no | ★ yes, cancelled instantly by fire/ADS/slide |
| D-R6 | Swap show pose | skip · RIVALS-style 1 s pose | ★ skip |

## Not measurable from these clips
RIVALS walk-bob and per-shot recoil (frame rate), absolute speeds in studs/s, exact grapple roll, ref1 ADS exit /
swap / reload / pistol firing (the clip has hard cuts at 6.90 and 10.25 s), sound.
