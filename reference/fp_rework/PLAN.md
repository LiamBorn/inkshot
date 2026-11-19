# First-Person Rework — plan (2026-10-20)

**Status: PLAN + mock-up videos. Nothing has been built or changed in the WIP place.**
Lead session + 5 parallel sessions (reference analysis, code map, preview engine + movement, weapon animations,
crosshairs). Inputs: `analysis/REF.md`, `code_map/MAP.md`, `notes/*.md`. Page: `page/index.html` (published as an
artifact). Videos: `videos/*.mp4` (real 3D mock-ups on the real Tidewater map with the real Ivory Arsenal gun meshes).

## 0. What you asked, and the short answer

<!-- media:fp_match -->


> Rework the camera to 1st person like the two reference videos · (1) animations for all weapons — running with the
> weapon and firing the ink/goo · (2) a fast-paced movement system like the 2nd video · (3) change the crosshair per
> weapon if needed · a switch between 3rd and 1st person · smooth and clean 1st person movement.

| Ask | Answer in this plan | Video |
|---|---|---|
| A camera like the references | A calmer, cleaner first person **framed like RIVALS** (your 2nd video): **112° h (= 80° v) instead of 120° h**, **no camera head bob** (the gun carries the motion), a **big gun coming up from the bottom centre-right toward the crosshair**, turn roll 0 / strafe lean 1.5°, critically damped springs everywhere (§3, C1–C12) | `fp_overview.mp4` |
| 1st ↔ 3rd switch | Opens first person for players in the last push, after the hands, crosshair and phone pass (today it is Studio-only by your 10-11 pick — **reversed because you now ask for it**, with `StudioOnly` kept as the rollback). Your Settings "Third Person Camera" row on every device + the **P** key on keyboard; a 0.34 s dolly into the head; squid / swim / Super Jump / Specials / lobby / death cam stay third person and hand back smoothly (§3 "The 1st ↔ 3rd switch", V1–V5) | `fp_views.mp4` |
| (1) Weapon animations | **RIVALS-style first-person arms** (a thick bare-skin forearm under the grip) on the **real in-game gun models** + per-gun sets for all 7 guns + melee: idle, walk, the **RIVALS run pose** while running, slide cant, jump / land, **fire** per class (AK goo stream, Burst triple kick, Shotgun pump, Sniper charge + ink beam, RPG shoulder kick + back-splash, Pistol snap, left-hand grenade throw, the melee gun-butt swing), **ink-tank refill reloads**, swap, ADS — all with **gooey team ink**: muzzle blobs, strung globs, falling drips, splats that stay (§4, W1–W17) | `weapons_run.mp4`, `weapons_fire.mp4` |
| (2) Fast movement like RIVALS | **M2 a longer slide** (0.85 s, eye at half height, gun + crosshair tilt), **M3 slide-jump that keeps speed**, M5 air control that keeps momentum, **M6 mantle / vault**, M7 wall-run + wall-jump (D17). **For raw speed you use squid mode (Shift), as today — no sprint and no grapple** (removed 10-20 at your request). Every faster move ships with its own anti-cheat grant; bots keep today's movement at first (§5) | `fp_movement.mp4` |
| (3) Crosshairs | **No new shapes needed** — your live per-class rig and hit colours stay. First person adds: the crosshair sits on the gun's **real spread cone**, a **20° slide tilt**, a **full-screen Ink Sniper scope** with ink filling the posts as it charges, an instant hit tick, the grenade arc from the hand (§6, X1–X14) | `crosshairs.mp4` |
| Smooth and clean | Springs with no overshoot, the gun (not the camera) moves, asymmetric run-pose timing (in 0.2 s / out 0.1 s), 60 fps-tested curves from video 1 | all |
| Everything together | — | `fp_match.mp4` |

## 1. What the two reference videos show — `analysis/REF.md`

- **Video 1** (cartoon water-gun game, clean 60 fps) — the reference for **calm gun handling, firing and the scope**.
- **Video 2** (RIVALS, stuttery capture) — the reference for **the first-person look and fast movement**: gun framing, arms, run pose, slide, spread.

| # | What | Measured |
|---|---|---|
| 1 | FOV | video 1 ≈ 73° v (≈ 105° h) · RIVALS ≈ **80° v / 109° h**. Today's first person is 120° h, wider than both |
| 2 | Gun at rest | big guns fill the bottom-right ~40 % W × 50 % H, barrel tip ~10–12 % W right / 4–6 % H below the crosshair, turned in |
| 3 | Bob | **tiny and on the gun only**: ±0.35 % H at 2 Hz; neither game bobs the camera |
| 4 | Turn sway | the gun trails a turn by ≈ 0.13–0.20 s, no overshoot; **turn roll ≈ 0**, strafe lean ≤ 1–2° |
| 5 | Recoil (heavy shot) | snaps in **1 frame**, muzzle up 7.7 % H + in 2.8 % W + back, holds 50 ms, home by **0.22 s**, no overshoot |
| 6 | Run pose (RIVALS) | moving fast drops the gun **low and sideways**; in 0.10–0.27 s, back to ready in 0.03–0.15 s (snaps back on fire) |
| 7 | Slide (RIVALS) | eye to **≈ half height**, the **gun + crosshair tilt 20°**, the world rolls only **≈ 4°**, held for the slide (0.88 s), back in ≈ 0.12–0.22 s |
| 8 | Speed lines | white wedges in the outer 60 % of the screen, **only at grapple top speed** (0.7 s), re-randomised every ~0.08 s |
| 9 | Crosshair spread | RIVALS brackets ±3.7 % W still → 4.6–5.1 walking → 7.7 slide → 9.6–9.8 in the air; grow in 1 frame, shrink in ≈ 0.3 s |
| 10 | Sniper scope | 0.12–0.17 s raise → gun hidden 1 frame → **full-screen black scope** (lens ≈ 93 % of screen height), thin cross + thick posts |

<!-- stills -->

Copy: the still camera, gun-only bob, the recoil shape, the run pose, the slide's low eye + tilted gun/crosshair, speed
lines over a threshold, the fast scope. Adapt: water → gooey team ink with drips and floor splats; RIVALS' framing → our guns (big, from the bottom
centre-right, one thick bare forearm). Don't copy: RIVALS' Grappler and sprint (you use squid mode for speed), the
Distortion field and its 1 s swap show-pose, any Splatoon-patented move (`reference/ip_safe_redesign/PLAN.md`).

## 2. What the game has today — `code_map/MAP.md`

From the local script copies dated 10-13 to 10-19 (Studio was not connected, so a Studio check comes first when building).

- **First person already exists end to end, behind one switch**: `CameraConfig.FirstPerson.StudioOnly = true`
  (CameraConfig:319 → `FirstPerson.allowedView`), Settings row hidden live. Eye feet + 3.45, springs ω 40 / 26, blend
  9/s (0.33 s), FOV = setting + 38° h (82 → 120° h / 88.5° v), lean 3° strafe / 5° turn, camera bob 0.08 studs.
- **The FP gun** (`CharacterVisualController.ViewGun`) is the puppet's own gun placed in camera space on
  `CameraController.Rendered`: bob, run carry, inertia spring, breath, ADS, reload dip, inspect. **No arms, no fire
  kick, no draw / swap, no sprint pose.**
- **All character animation is procedural** (no AnimationTracks): new poses are config tables + springs in pure
  modules, not animation assets.
- **Shots start at the gameplay muzzle** (chest + 1 right + 2 forward, converged on the camera ray) — first person needs
  **no server change**; the near-camera trail fade hides the parallax (the slide lowers the client origin with the eye, C9).
- **Zoom in FP is weak** (sniper ×1.81 vs ×2.76 in third person); **no scope overlay** anywhere.
- **Movement**: custom velocity driver shared with bots; **run 24 is the only ground speed**; slide 0.45 s ×1.6 (38.4),
  cooldown 1.6 s, not replicated; jump apex 5.69, gravity 100; air steering can't pass 24.
- **Anti-cheat**: a 2 s average over **31.2 studs/s** is pulled back (your 10-12 fix); Teleport / Flight reports count toward a kick;
  faster moves need server grants (`GrantSlide`, `GrantLaunch` exist).
- **Keys**: **Shift = squid**, C / LCtrl slide, F melee, G grenade, X special, Z "Ability 2 · SOON" (keyboard only), V inspect, R reload, RMB zoom;
  **every pad button is taken**; free keyboard keys in a match include Q, E, T, Y, H, CapsLock, MMB and P (the Menus pause key outside matches; checked in B0).
- **Limits to respect**: WeaponController / FXController are at Luau's 200-local limit (new code goes in child
  modules); hot shared files must be re-pulled before editing (InkSync / Rojo overwrite risk).

## 3. Camera (C) and the 1st/3rd switch (V) — `notes/fp-engine-movement.md`

All numbers live in `CameraConfig.FirstPerson`, plus one new switch `Style = "Rework" | "Classic"` (Classic = today's
10-10 / 10-11 camera **and** gun motion exactly). The camera stays still; **the gun carries the small motion** (§4).

<!-- media:fp_overview -->

| # | Item | Today | ★ Plan | Why |
|---|---|---|---|---|
| C1 | Eye | feet + 3.45 (0.35 fwd), springs ω 40 / 26 | same | already clean |
| C2 | FOV | setting + 38° h → 82 → **120° h / 88.5° v**, cap 125 | **setting + 30° h → 112° h = 80° v**; the FOV slider still works (65–100 → 95–125° h) | RIVALS measured 80° v; 120° h stretches the gun and the edges. **Changes your 10-10 tune** (`FovExtra` 38 = rollback) |
| C2b | FOV kicks | a take-off kick of 1.2 (rising > 8 studs/s, every jump), the FX punch and inspect −3 apply in FP | **none** for slides and jumps, and the automatic take-off kick is zeroed while in first person (it ignores Camera Shake) | neither reference zooms; speed lines + tilt carry speed |
| C3 | Camera head bob | 0.08-stud dip, 0.04 side, 0.5° roll, 3 steps/s | **off by default**; a "View Bob" OFF/ON row keeps today's bob as an option (D5) | neither reference bobs the camera. **Changes your 10-10 default** |
| C4 | Lean | 3° into a strafe, 5° into a turn, max 8° | **strafe 1.5°, turn 0°**, max 4°; a "Camera Tilt" 0–100 % row scales C4–C4c (D27) | refs: turn roll ≈ 0, strafe ≤ 1–2°. **Changes your 10-10 tune** |
| C4b | **Slide tilt** | none | world rolls **≈ 4°** (in ≤ 0.05 s, back in ≈ 0.12 s); the **gun and crosshair tilt 20° clockwise** (W4, X2) | RIVALS, measured with plumb lines |
| C4c | Wall-run roll | — | wall-run 5° away from the wall | readable, calm |
| C5 | Landing | no FP dip | **no camera dip**; the gun takes the landing (W5) | neither reference dips the camera |
| C6 | Speed lines | swim (third person) + a 0.6 burst on every slide start (10-14) | RIVALS edge wedges (10–14, outer 60 %, re-drawn every 0.08 s) **only at ≈ 46–50 studs/s and up** (jump pads, Super Jump, slide-jump starts, big drops), × Camera Shake; in first person the slide-start burst is replaced by the slide tilt (third person keeps it) | RIVALS: only at top speed |
| C7 | ADS (RMB) zoom | additive kick → weak in FP (AK ×1.29, sniper ×1.81) | **same magnification as third person**: AK ×1.43 (60.4° v from the 80° base), Burst ×1.75 (51.1°), Pistol ×1.31 (64.9°), Shotgun ×1.21 (69.3°), RPG ×1.37 (62.7°); **Ink Sniper scope 20.1° v**. Your 10-15 Aiming FOV Scale scales it as it does live (0 = no zoom), Aiming Sensitivity keeps the look speed matched, Toggle Aim latches the scope too | D24 |
| C8 | Recoil | camera recoil only on Shotgun 0.014 / RPG 0.03 / Sniper 0.005 | camera values **unchanged** (they move the real aim = balance); the visible kick is on the gun (W9–W14) | balance stays |
| C9 | Slide eye drop | 1 stud | **1.55 studs** (eye ≈ 1.9, about half height), ω 22. The client's gameplay muzzle drops with the eye (chest = feet + 4.2 − the slide dip), so shots don't start above low cover the eye sees past; ≤ 1.55 studs is inside the server's 8.32-stud origin tolerance, so still no server change | RIVALS 50–55 % |
| C10 | Pitch clamp | −60° / +66° (shared) | **±80° in first person** | look up at ledges and wall-runs, down off drops |
| C11 | Comfort | Reduce Motion ignored game-wide (your 10-12 pick) | kept; Camera Shake + "Camera Tilt" scale lean / roll / speed lines | keeps your 10-12 choice |
| C12 | Phones | FP never run on a phone | offered on every device; in FP skip the hidden body's full pose solve (~20 parts / frame saved); on touch, check at the 11 screen sizes that the view gun's muzzle goo and kick aren't hidden under the FIRE / JUMP cluster (a smaller touch-only placement if they are) | performance + layout |

**Settings rows (in your InkShot Settings, in its existing row style — no new look).** Your Figma "Third Person
Camera" OFF / ON row (ON = Third) is the switch (V1). Two new rows sit under it in GENERAL: **View Bob** OFF/ON (default
OFF) and **Camera Tilt** 0–100 % (default 100). CONTROLS gets a 21st rebind row, **Camera View = P**. They show only when
first person is allowed. D5 / D27 offer "no new rows" instead.

<!-- media:fp_views -->

**The 1st ↔ 3rd switch (V):**

| # | Item | ★ Plan |
|---|---|---|
| V1 | Open first person | your Figma **"Third Person Camera" OFF / ON** row (live since 10-15, hidden outside Studio) shows on every device — no new row. `StudioOnly` true → **false**: **reverses your 10-11 pick (reconfirmed 10-15) because you now ask for the option**. It is flipped only in the **last push** (B7), after the hands, crosshair and phone pass; `StudioOnly = true` brings it back |
| V1b | Key | **P** on keyboard, read raw through a KeyBinds `Hud` row like L / Tab / Left Alt (rebindable, no HUD cap — your "no extra key caps" rule; not an InputConfig action, so the Coverage spec still passes). B0 checks P isn't the live Menus pause key; else H or T. Pad and phone use the Settings row (every pad button is taken) |
| V1c | Transition | a **0.34 s smootherstep dolly** along the boom between the 18-stud third-person lens and the eye; the body fades over 30 → 62 % of the blend, the gun rises in from 78 %; going out, the gun lowers first, then the camera pulls back; FOV eases 82° → 112° h. No cut, no snap |
| V2 | Default | existing profiles keep their saved view (almost everyone is Third; a profile that saved First on 10-10 or in Studio opens in first person — B0 checks / resets the Studio test profile); new players start in **Third** (D2) |
| V3 | Forced third person | squid form + swim, **Super Jump flight**, emote, lobby, death cam, match end; also the **Super Jump map** while held or latched and **admin spectate** (today they keep the first-person blend on, which would float the view gun at the eye — each gets a `ThirdPersonBoomKeys` key while it owns the camera); and the **Specials (X)** Tidal Slam / Ink Tempest while they play (D28). It **comes back automatically** with the same dolly (0.25 s after a Super Jump landing) |
| V4 | What others see | your full avatar, now with: run lean 6° with **today's two-handed chest carry** (your 10-11 pick, unchanged), a **slide skid** (legs forward, body back 24°), slide-jump tuck, both hands up on a mantle, a wall-run body roll. FP players' bodies always face their aim (so strafers don't run sideways for others). Remote aim is smoothed (today 20 Hz, no smoothing) |
| V5 | Your own body in FP | hidden (as today) |

## 4. Weapon animations (W) — `notes/fp-weapon-anims.md`

The videos use the **real Ivory Arsenal meshes** (exported from Studio 10-13), so every gun looks exactly as in game.
All poses are config tables + springs in the pure `ViewGun` (no animation assets), timed by the passive-tuned
WeaponConfig numbers and the **predicted** reload (not the server's late `ReloadEndsAt`). All W layers follow
`FirstPerson.Style` (Classic = today's 10-10 hip pose and your 10-11 walk / run gun motion); the hands sit behind
`FirstPerson.Arms`.

**The RIVALS look (W2 + W3).** Your 2nd video frames every gun the same way, and the plan copies it (`analysis/RIVALS_LOOK.md`):
the gun is **big**, enters from the **bottom centre-right** and runs up-left so the barrel tip sits just right of /
below the crosshair, filling the bottom ~45 % of the screen; it is held by **one thick, flat-shaded bare-skin forearm** (≈ 0.26 of the screen height wide) coming
straight up from the bottom centre and disappearing under the gun at about three-quarters down the screen; the trigger
hand stays off-screen behind the gun (bare skin; gloves are an option). Reloads keep the hand low and right of the gun,
so it never covers the centre. FP-only, 2-bone IK (`CharacterVisualController.ViewArms`); the Pistol is one-handed in the same
framing. The left hand leaves for the tank cap on a reload, brings up the grenade and plants on a ledge in a mantle.
Your only ruling on FP arms (10-08, showroom S2) chose the third-person character **for the showroom**; both new
references show hands, so D7 asks. Others never see the FP hands.

<!-- img:rivals -->

<!-- media:weapons_run -->

<!-- img:guns -->

| # | Layer | ★ Plan (camera-space studs / degrees) |
|---|---|---|
| W1 | Guns | the real meshes, straightened (the 16° library yaw undone so the muzzle goo sits on the visible tip); an **ink-tank window + muzzle ink ring** (team ink, fill = magazine, everyone sees it — D11, a second ammo readout next to your 10-07 rule, see §7) |
| W3 | Placement + idle + walk | **RIVALS framing**: big, from the bottom centre-right, barrel tip just right of / below the crosshair (exact numbers in `analysis/RIVALS_LOOK.md`); breath 0.22 Hz; **gun-only walk bob** (side 0.026, dip 0.02, roll 1.2°) × 1.5 in the run pose; turn sway lags ≈ 0.15 s, no overshoot |
| W3b | **Run pose** | while **running at full speed (24) for ≥ 0.35 s** (there is no sprint): RIVALS swing-across, rifles low-left, side-on, barrel pointing right; in ≈ 0.2 s, out ≈ 0.12 s; **fire / slide / ADS cancel it at once**. RPG stays on the shoulder; Pistol low-left, muzzle down |
| W4 | Slide | gun cants 20° clockwise on screen (together with the crosshair, X2), barrel near the centre, a light scrape buzz; firing allowed (as live) |
| W5 | Jump / land | lags on take-off, floats when falling, one soft bounce on landing (the gun takes the landing, not the camera) |
| W6 | Swap (1–3) | lower **0.15 s** → raise **0.10 s** from the bottom-right (outCubic), every gun, inside the game's 0.3 s `SwitchTime` (scaled ×0.5 with Quick Draw); no RIVALS 1 s show pose |
| W7 | Reload (R) | **ink-tank refill**: tilt to show the tank, left hand to the cap, vent, team ink fills the window, settle kick; RPG warhead slides into the tube; Pistol one-hand flick |
| W8 | ADS (RMB) | lite ADS for every gun (the Ivory models have no iron sights): the sight point moves to the centre just under the crosshair, motion × 0.15, kick × 0.5; zoom = the same magnification as third person (C7 / D24); the Sniper raises into the eye in ≈ 0.17 s and hides under the scope (X5) |
| W8b | FOV lock | the gun keeps its size and spot at any FOV (one line: `Offset.Z × tan(44.25°)/tan(FOV/2)`) |
| W15 | Grenade (G) | hold G already aims with the arc today; new in FP: the **left hand** brings the grenade up by the face, release throws it (Speed 72, live numbers) and the gun stays in the right hand |
| W16 | Melee (F) | the live **gun-butt swing** (MeleeMotion, your 10-14 D7 pick), now held in both hands; timings unchanged (wind-up 0.25, strike 0.07, recover 0.28); hits burst goo |
| W17 | **Ink goo FX** | glossy team ink everywhere (never water): muzzle **blob + goo neck** (0.08 s), ink-tinted mist puff, fat rounds with strung tails, **droplets that fall and leave tiny splats**, impact splat + crown; RPG back-splash, rocket goo trail and an ink blast |
| — | Inspect (V) | unchanged — your 10-10 I5 "one motion for all guns"; it now turns the gun in both hands |

<!-- media:weapons_fire -->

**Per gun (W9–W14)** — fire numbers are the real WeaponConfig; recoil is a visual gun kick (the camera's real recoil
values stay, so balance doesn't move): **auto** = a damped kick per round; **heavy** = video 1's snap / hold / ease, no overshoot.

| Gun | Fire (game) | Gun kick | Fire FX | Reload | ADS zoom (from 80° v) |
|---|---|---|---|---|---|
| **Ink AK** (W9) | auto 10/s, mag 30 | +0.05 back, +1.8° per round, climbs while held | steady goo stream (glob + 7-stud tail), 2 droplets per round | 1.6 s tank refill | ×1.43 → 60.4° |
| **Ink Burst Rifle** (W10) | 3 × 0.07 s, 0.3 s gap, mag 24 | **three distinct kicks** (+2.1° each) | like the AK, shorter tails | 1.8 s: top tank + drum window | ×1.75 → 51.1° |
| **Ink Shotgun** (W11) | pump 0.6 s, 8 pellets in 7°, mag 6 | heavy: +0.17 back, +10°, home 0.2 s; **pump** slides 0.24 back / forward with the left hand | big blob + mist, 8 pellet globs | 2.2 s + a closing pump | ×1.21 → 69.3° |
| **Ink Sniper** (W12) | charge 0.55 s, bolt 0.35 s, mag 5 | **charge**: pulls in, trembles > 85 %; shot +13° (× charge), home 0.3 s; bolt roll −8° | charge glow climbs a barrel sleeve + tip orb; **ink beam** sheath + core, 12 goo drops rain off it | 2.4 s lower tank | **full-screen scope, 20.1°** |
| **Ink RPG** (W13) | 1 rocket, 2.0 s auto reload, 82 studs/s | heavy: +0.34 back, +15°, 3-wobble settle | **back-splash** of goo + smoke, rocket with goo trail, ink blast (26 globs, shock ring, splat 15) | 2.0 s: warhead slides in | ×1.37 → 62.7° |
| **Ink Pistol** (W14) | semi ≥ 0.15 s, mag 12 | snappy: +7°, home 0.12 s | small blob, 5-stud tail | 1.1 s one-hand flick | ×1.31 → 64.9° |

**What other players see (third person).** Same real gun + world FX. Follow-ups that reuse these timings: per-class
recoil shapes on the puppet, a 3P reload (gun tilt + left hand to a new `Grip.Tank` point by `reachArm`), the ink tank
window on the WeaponModel (everyone sees tanks drain and refill). Running in 3P keeps today's chest carry.

## 5. Fast movement (M) — `notes/fp-engine-movement.md`

Today: run **24** studs/s is the only ground speed, jump 33.6 (apex 5.69, 0.67 s air), slide 0.45 s to 38.4, swim 47.2.
The anti-cheat **pulls back anything averaging over 31.2 studs/s for 2 s** (your 10-12 live-audit fix), so every faster
move ships **with its own server grant** in `MovementValidator`, in the same push, with specs — and the 10-12 check
still catches a 1.5× (36) speed hack. The new moves are **players only** in phase 1 (gated on player input, not in the
bot path). **Speed = squid mode (Shift), as today: no sprint and no grapple** (removed 10-20 at your request). No **new** move depends on the ink colour underfoot (IP rules);
the live enemy-ink slow and the slide's enemy-ink block (your 10-14 pick) are unchanged.

<!-- media:fp_movement -->

| # | Move | Input | ★ Numbers | Server check | Bots (later — phase 1 keeps today's movement, D21) |
|---|---|---|---|---|---|
| M2 | **Slide+** (today's C / LCtrl / LB / touch) | C while moving | **0.85 s** (RIVALS 0.88; today 0.45), peak **38.4** from a run (1.4 × speed, up to 46 when you enter faster — off a drop or a jump pad), bleeds to 26, steer 65°/s, cooldown 1.6; firing allowed (as live); eye drop C9 + tilt C4b; enemy ink still refuses or ends it (your 10-14 pick) | `GrantSlide(46, ~1.6 s)`; in the sustained check each slide adds its own extra distance allowance (its burst over run speed) — it does **not** lift the window's cap, so chained slides can't raise the long-run limit | slide to close distance on long straights |
| M3 | **Slide-jump** | Space during a slide | keeps the slide speed (cap 44), jump 30 | the slide grant's air carry for 1 s | with M2 |
| M4 | Jump / land | Space | today's 33.6 / gravity 100 / coyote 0.12 | as today | as today |
| M5 | Air control | WASD in the air | a new **player-only air target** = max(18.4, run speed, min(current speed, 46)): the stick steers at 80 studs/s² but **no longer brakes carried speed down to 24** (so slide-jumps keep their speed); above 46 a 30 studs/s² drag bleeds jump-pad speed off smoothly; no bunny-hop gain | the M3 slide grant covers the carried air speed | bots keep today's target |
| M6 | **Mantle / vault** | jump into a ledge, or run into low cover | mantle ledges **2–6.5 studs** high in 0.30–0.34 s and keep running; vault cover ≤ 3.6 studs at > 20 studs/s in 0.30 s keeping 85 % speed | none needed (≈ 20 studs/s rise fits the 48 rise cap) | nav links for ledges ≤ 6.5 (`BotJumpMax` exists) |
| M7 | **Wall-run + wall-jump** (D17) | hold Space in the air beside a wall at ≥ 18 studs/s | ≤ 1.0 s at 28 studs/s, low gravity, wall-jump 26 out + 30 up, cooldown 0.4; roll C4c | fits under the run envelope (31.2 sustained / 37.2 per 0.5 s); ≤ 1 s < the 1.5 s hover check | not in v1 |
| — | Dash | — | not proposed (neither reference uses one) | — | — |

**Ink Surge interplay (IP plan D1, still open).** If you later pick the IP plan's stamina "Ink Surge" on Shift, M2 / M3
become its tap version on C (one slide model, two inputs). Until then Shift stays squid, the way you go fast.

## 6. Crosshairs (X) — `notes/fp-crosshairs.md`

**No gun needs a new shape.** Every live pick stays: the 10-12 per-class rig (Rifle cross, Pistol compact cross,
Shotgun pellet ring, Sniper "( · )" + charge ring, RPG blast ring), squid tilt toward movement, **no RELOADING / LOW INK
text**, the 10-15 crosshair settings, the 10-16 soft edge + hit colours (white / gold / red), the 10-19 Trythis ink arc.

<!-- media:crosshairs -->

<!-- img:hudsheet -->

| # | First-person addition | ★ |
|---|---|---|
| X1 | **True-cone bloom** — the crosshair sits on the gun's real WeaponConfig spread at the current FOV (AK ≈ 28 → 62 px at 80° v, up to 126 in the air) | yes |
| X2 | **Slide tilt** — on every slide the crosshair + ink arc turn **20° clockwise together with the gun** (W4), whatever the move direction, like RIVALS (the camera itself leans only 4°); in within a frame or two, back ≈ 0.2 s. The squid tilt (toward your sideways move) stays for squid form only | yes |
| X5 | **Ink Sniper full-screen scope** — 0.17 s raise, 0.07 s iris in; lens 93 % of the height; **ink fills the 4 posts** as it charges, gold at full; HUD + ink arc stay | yes |
| X6 | ADS on other guns — crosshair stays and tightens to the zoomed cone + a light vignette | yes |
| X8 | Splat marker — the live red ticks + tint, **plus a red ink burst** | asked (D25 C) |
| X9 | Grenade arc from the hand (first bead hidden), pulsing landing ring | yes |
| X10 | Melee swipe across the crosshair (a short white swipe; the gun-butt swing is the viewmodel) | yes |
| X11 | Run-pose cue — while the gun is in the run pose, the crosshair's lines dim to 45 % and spread 10 px; back in 0.12 s on fire | yes |
| X12 | Third person — unchanged | — |
| X14 | **Ink arc spacing** — in first person only, the ink arc sits 8 px further right so the larger first-person rest cross (AK / Burst arms 28–36 px at 80° v) doesn't run under it; third person keeps your Figma spot; eased with the view switch (D30) | yes |
| X13 | **Instant hit tick** — a predicted white tick the frame your shot lands (`LocalImpact`, de-duplicated with the server's); headshot / splat colours still come from the server (D25) | yes |

X3 (squid tilt), X4 (the centre never moves) and X7 (zoomed FOV = C7) are unchanged rules, so they aren't listed.

## 7. Your earlier picks — kept and changed (one place)

**Changed (each behind a switch, dated):**

| Your pick | Date | Plan | Switch back |
|---|---|---|---|
| First person Studio-only ("should only be visible while in Studio") | 10-11, reconfirmed 10-15 | **opened for players** in the last push, because you now ask for a 1st/3rd switch | `CameraConfig.FirstPerson.StudioOnly = true` |
| FP FOV +38° h, camera bob 0.08, lean 3° / 5° (from your 10-10 reference video) | 10-10 | 112° h, no camera bob ("View Bob" row keeps it as an option), strafe lean 1.5° / turn 0 | `CameraConfig.FirstPerson.Style = "Classic"` |
| FP gun motion: hip pose (1.05, −1.15, −1.75) / (2, 6, 7)°, and the walk / run layers you asked for on 10-11 (run-carry tuck, inertia spring with 4° strafe roll, landing kick) | 10-10 / 10-11 | RIVALS framing (big gun, one thick bare forearm), RIVALS run pose, critically damped sway, per-gun kicks, ink-tank reloads, hands | `FirstPerson.Style = "Classic"` (also restores the gun layers) + `FirstPerson.Arms = false` |
| Slide 0.45 s ×1.6, camera dip 1 stud, local pose only, a speed-line burst on every slide start | 10-14 (★ D8) | 0.85 s, peak 38–46, dip 1.55 (first person), replicated pose, slide-jump keeps speed; the start burst is off in first person only | `SlideConfig.Style = "Classic"` |
| The bar next to the crosshair is the only ammo readout ("the bar next to the scope"), no ammo count | 10-07 | each gun's ink-tank window also shows the magazine (D11) | `InkTankWindow = false` |
| The Trythis ink arc at its Figma spot (x +21…33 px right of centre) | 10-19 | first person only: 8 px further out (D30) | `CrosshairConfig.FirstPerson.ArcNudge = 0` |
| Your InkShot Settings frame | 10-15 | the existing "Third Person Camera" row shows on every device; + View Bob, Camera Tilt and a Camera View = P rebind row (D5 / D27 offer no new rows) | rows hidden when `StudioOnly = true` |

**Kept (unchanged):** the sustained over-speed pull-back, 31.2 studs/s (10-12 — untouched now that there is no sprint) · Z = Ability 2
"Rain Cloud" SOON on the HUD and in LoadoutSelect (10-16 / 10-17 — untouched now that there is no grapple) · RMB hold zoom / G grenade with the aim arc (10-07) · Aiming Sensitivity / Aiming FOV Scale / Toggle Aim
(10-15) · inspect = one motion for all guns (10-10 I5) · two-handed chest carry in third person (10-11) · shot trail
near-fade (10-11) · no idle reload (10-11) · straight shots (10-12) · per-class crosshair rig, squid tilt, no RELOADING /
LOW INK text, team-ink gauge (10-12) · crosshair settings (10-15) · soft edge + hit colours (10-16 D19 / D22 / D23) ·
Special on X (10-16) · ink arc (10-19) · no extra key caps (10-16 D14 / 10-19 D19) · melee gun-butt swing (10-14 D7) ·
the slide's enemy-ink block (10-14) · Reduce Motion ignored game-wide (10-12) · lobby always third person + free mouse
(10-18) · death camera (10-17) · Shift = squid · unlimited grenades at 50 ink + 10 s cooldown (10-10 / 10-16) · no
move-speed perks (10-13).

## 8. Videos

| File | Shows |
|---|---|
| `videos/fp_overview.mp4` | the switch into first person, the new calm view vs today's, idle / walk / run / strafe, a big drop, ADS |
| `videos/fp_views.mp4` | 1st ↔ 3rd both ways, forced third person (squid, Super Jump) and back, what other players see |
| `videos/weapons_run.mp4` | every gun: idle → walk → run pose → slide → jump / land, plus swaps |
| `videos/weapons_fire.mp4` | every gun firing its ink with recoil + reload, the sniper scope, grenade throw, melee |
| `videos/fp_movement.mp4` | slide+, slide-jump, mantle / vault, wall-run + wall-jump, squid mode for speed, speed lines |
| `videos/crosshairs.mp4` | true-cone bloom, slide tilt, hit / head / splat, ADS, every gun, the full-screen scope, ink arc, grenade arc, third person |
| `videos/fp_match.mp4` | a short match montage with everything on |

Mock-up limits: no sound; the movement is a simplified physics on the game's real collision boxes (close, not exact);
bots are keyframed stand-ins; the arms use a stand-in skin colour; the small "Camera view" pill in `fp_views` stands in for
your "Third Person Camera" Settings row.

## 9. Decisions (★ = recommended; "go with the recommendations" builds every ★)

**Decided by you (2026-10-20):** no sprint — squid mode is the way to go fast; no grapple hook; the first-person view
looks like the RIVALS video. (D16 sprint and D18 / D18b grapple are gone; the other numbers stay as they were.)

Source ids in brackets point to the session notes (CM = code map, R = references, EM = engine/movement, W = weapons,
X = crosshairs).

| # | Question | Options |
|---|---|---|
| **Camera + switch** | | |
| D1 | Open first person for players | **★ A** yes, in the last push (`StudioOnly = false`) — reverses your 10-11 pick (reconfirmed 10-15) because you now ask · B keep it Studio-only [CM-D1, EM9] |
| D2 | Default view for new players | **★ A** Third (as today; existing profiles keep their saved view) · B First [CM-D1] |
| D3 | How to switch | **★ A** your Settings row + **P** key · B Settings row only · C also a pad combo (needs a shared long-press) [CM-D3, EM8] |
| D4 | First-person FOV | **★ A** setting + 30° h (112° h = 80° v, RIVALS) · B keep +38 (120° h, your 10-10 tune) · C 108° h [R3, EM1] |
| D5 | Camera bob / lean | **★ A** no camera bob (a "View Bob" row keeps it as an option), strafe lean 1.5°, turn 0 · B your 10-10 values · C as A but no new Settings row [R4, EM2] |
| D6 | Slide view | **★ A** eye at half height, world 4°, gun + crosshair 20° clockwise · B no tilt · C whole picture 20° [R1, R7, EM3, DX3] |
| D7 | First-person arms | **★ A** RIVALS-style: one thick blocky bare-skin forearm under the grip, bare hands (`FirstPerson.Arms`) · B the same with dark gloves · C floating gun (today) [CM-D7, R2, DW1] |
| D29 | Gun framing | **★ A** RIVALS: big, from the bottom centre-right, barrel tip just right of / below the crosshair · B the first mock-up's smaller right-side framing · C today's ViewGun offset (1.05, −1.15, −1.75) [user 10-20] |
| D28 | Specials (X) in first person | **★ A** Tidal Slam / Ink Tempest force third person while they play, then dolly back · B a first-person special pose (more work) [new] |
| **Weapons** | | |
| D8 | Run pose while running | **★ A** RIVALS swing-across (low-left, side-on) after 0.35 s of full-speed running, in 0.2 s / out 0.12 s, cancelled by fire / slide / ADS · B today's run carry (your 10-11 fix) · C none [R5, DW2] |
| D9 | Recoil | **★ A** per-class visual gun kick (auto = per round, heavy = video 1's snap / hold / ease); camera recoil values unchanged · B also raise camera recoil (a balance change) [CM, DW11] |
| D10 | ADS style | **★ A** lite ADS (centred, sight under the crosshair, zoom as in D24) + the sniper's full scope · B true sights (the models have none; the tank blocks the view) [DW3] |
| D11 | Ink-tank window + muzzle ink ring on the guns | **★ A** add them (team ink, fill = magazine, everyone sees them — a second ammo readout next to your 10-07 "only the bar" rule) · B keep the models untouched [DW4] |
| D12 | Swap / reload look | **★ A** lower 0.15 s + raise 0.10 s, no show pose; ink-tank refill reloads · B RIVALS exact (1 s show pose) · C today's static reload dip [R6, DW7, DW8] |
| D13 | Grenade in first person | **★ A** the left hand brings the grenade up and throws, the gun stays in the right hand; hold G aims with today's arc · B the gun lowers and the right hand throws · C no FP throw animation (today's hold-aim / release, gun static) [DW6, DX12] |
| D14 | Shot look in first person | **★ A** fat goo rounds with strung tails + a muzzle goo neck + falling droplets + ink-tinted mist · B today's trails only [DW9, DW10] |
| **Movement** | | |
| D15 | Movement kit | **★ A** phase 1: M2 slide+, M3 slide-jump, M5 air control, M6 mantle / vault → phase 2: M7 wall-run (if D17 = A) · B everything at once · C only the slide upgrade [CM-D5, EM5–EM7] |
| D17 | Wall-run + wall-jump | **★ A** yes. This also settles the IP plan's open "vertical movement" question (its D2) with its own ★, wall-run + mantle (no grapple, as you decided) · B no (mantle only) [EM6] |
| D19 | Shoot while sliding | **★ A** yes (as live, RIVALS) · B no (the IP plan's Ink Surge rule) [CM] |
| D20 | Others see the new moves | **★ A** replicate slide / mantle / wall-run + smooth remote aim · B local only (today's slide) [CM-D10] |
| D21 | Bots | **★ A** keep today's movement in phase 1; slide / mantle rules + aim lead for sliding targets later (B8) · B bots use the full kit from day one [CM-D11] |
| **Crosshair** | | |
| D22 | Bloom in first person | **★ A** the true spread cone at your FOV (honest) · B today's px-per-degree (hides the spread at a wide FOV) [DX1] |
| D23 | Ink Sniper RMB in first person | **★ A** full-screen scope (0.17 s raise + 0.07 s iris; ink fills the posts as it charges) · B zoom only, as third person [CM-D6, DX4–DX6] |
| D24 | Zoom strength in first person | **★ A** same magnification as third person; sniper scope 20.1° v · B today's weak FP zoom [CM-D6, DX9] |
| D25 | Hit markers | **★ A** your live ticks + colours, plus an instant predicted tick (X13; server colours still confirm) · B server ticks only (150–250 ms late) · C A + a red ink burst on a splat (X8) [CM-D9, DX10] |
| D30 | Ink arc in first person | **★ A** 8 px further out in first person only (third person keeps your 10-19 Figma spot) · B your Figma spot everywhere (the AK / Burst rest cross touches it) · C keep today's rest crosshair size in X1 instead [DX19] |
| D26 | HUD while scoped | **★ A** HP bar, roster, ink arc and hit ticks stay over the black · B hide all but the arc and ticks (like video 1) [DX7] |
| **Comfort** | | |
| D27 | Motion scaling | **★ A** Camera Shake + a "Camera Tilt" row scale lean / roll / speed lines; Reduce Motion stays ignored (your 10-12 pick) · B a new "Screen effects" toggle now (tester D30) · C no new rows (Camera Shake alone) [CM-D12, EM3] |

## 10. Build plan (when you say "build it")

Each phase is one push with its specs and its own rollback switch. B0 does the Studio checks; hot files are re-pulled
with checksums; new code goes in child modules (the 200-local limit). **First person stays Studio-only until the last
push.**

| Phase | What | Switch / specs | Stream |
|---|---|---|---|
| B0 | Pull live sources + checksums; verify MAP §9: `StudioOnly` still true, Trythis `Redesign`, mouse-lock option off, P unbound live, the Studio test profile's saved CameraView | — | lead |
| B1 | Camera: C1–C12 in `FirstPerson` + `CameraConfig`, V1b–V5 (P key, transitions, forced-third keys incl. map / spectate / Specials), the Settings rows — built and tested with `StudioOnly` still **true** | `FirstPerson.Style`; the 4 specs that pin StudioOnly, SettingsLayout:119 hint text, Settings specs | camera |
| B2 | View gun: `ViewArms` (hands), per-gun tables W1–W16 (incl. W15 throw and W16 melee events), D11 tank window + muzzle ring on every WeaponModel incl. skins; events from `handleShot` / reload / switch / charge | `FirstPerson.Arms`, `InkTankWindow`; ViewGun specs | weapons-fp |
| B3 | FX: FP muzzle goo at the view-gun tip, near-camera fades for beams / rockets, falling drips (W17) | an FX switch; ShotVfx specs | vfx |
| B4 | Crosshair: X1–X14 + `ScopeOverlay` (one lens-mask upload) | `CrosshairConfig.Switches` (FirstPersonCone, SlideTilt, Scope); CrosshairRig + ScopeOverlay specs | hud |
| B5 | Movement phase 1: M2, M3, M5, M6 (players only) + validator grants + replication + remote aim smoothing | an `Enabled` per move; Movement / validator specs incl. "a 36 KidGround run is still pulled back" and "chained slides are still pulled back"; Bots specs + a 10v10 TestingMap match unchanged | movement |
| B6 | Movement phase 2: M7 wall-run + wall-jump (if D17 = A) | `WallRun.Enabled`; Movement / validator specs (no Flight report under 1.5 s) | movement |
| B7 | Third-person mirrors (reload / draw / per-gun holds); phone pass (performance + the view gun vs the touch cluster, C12) on a real phone; a Studio 2-client check (slide skid, mantle, wall-run, grapple line, smoothed aim); a published server with real latency (slide-jump chains, mantles and wall-runs must not be pulled back or raise Teleport / Flight flags); the full suite against its baseline; **last step: `StudioOnly = false` (D1)** | — | lead |
| B8 | Bots: slide / mantle rules + aim lead for sliding and wall-running targets | `BotConfig` switches; Bots specs | bots |

## 11. Risks

- **Anti-cheat**: any speed over 31.2 sustained without a grant is pulled back (feels like lag) —
  each move ships with its validator change, and the 10-12 speed-hack check must still pass.
- **Bots** share the movement core — never raise `Run.TopSpeed` globally; new moves are gated on player input.
- **Replication**: fast moves look steppy on other screens unless replicated + aim smoothed.
- **Pad / touch**: no free pad button and a full touch cluster — the view switch is in Settings; every remaining move
  uses today's inputs (slide C / LB / touch SLIDE, jump), so nothing new needs a button.
- **Phones**: FP never ran on one; a performance + layout pass is part of B7.
- **IP**: no new move tied to the ink colour underfoot; wall-run + mantle is the IP plan's own ★.
- **Unverified in Studio**: all facts come from mirrors dated 10-13…10-19 (MAP §9).
