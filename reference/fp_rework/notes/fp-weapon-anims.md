# fp-weapon-anims — first-person weapon animations, hands and ink goo (2026-10-20)

User ask #1: *"Animations for all the different weapons (running with the weapons, and when a user is firing the
ink/gooey stuff from the weapon)"*. A plan with mock-ups only. Nothing was built in the WIP place.

Items are numbered **W1–W17**, and the decision candidates **DW1–DW12** (★ = recommended). The crosshair session uses X / DX
and the engine uses C / M / V, so these IDs don't clash.

## 0. What was made

| What | Where |
|---|---|
| Gun models: the **real** Ivory Arsenal meshes, straightened, plus ink-tank additions | `preview/weapons/guns.js` (+ `assets/meshes.js`, 1.9 MB) |
| FP hands: blocky skin forearms, dark gloves, a team-ink cuff, 2-bone IK | `preview/weapons/arms.js` (+ the per-frame hookup in `index.js`) |
| Animation sets + the engine firing table (`META`) | `preview/weapons/viewmodel.js` (`gunPose`, `vmStep`, `vmReset`) |
| Ink goo FX | `preview/weapons/fx.js` (`createFx`, impacts painted at event time) |
| Engine hook module | `preview/weapons/index.js` (`buildGun`, `buildArms`, `gunPose`, `vmStep`, `vmReset`, `META`, `createFx`, `paintsImpacts`) |
| Videos | `videos/weapons_run.mp4` / `.jpg` (33.2 s, 10.6 MB) and `videos/weapons_fire.mp4` / `.jpg` (31.6 s, 10.7 MB), 1920×1080 at 30 fps, 112° h / 80° v (scenes `preview/scenes/weapons_run.js`, `weapons_fire.js`) |
| Check stills | `preview/weapons/checks/` (`guns_side.jpg`, `guns_fp.jpg`, `hip_sheet.jpg`, `run_sheet5.jpg`, `wfire_sheet2.jpg`, …) |
| Dev pages | `preview/weapons/dev/` (`guns_still.html` model sheet, `pose.html` hip / fire, `sweep.html` pose sweeps) |

How to render them: `tools/render_video.sh preview/scenes/weapons_run.html weapons_run videos/weapons_run.mp4 9974 none 12`
(and the same for `weapons_fire`, with poster time 3.4).

The engine loads `weapons/index.js` on its own. The movement, overview and crosshair videos use these guns, hands and FX too.

## 0b. The RIVALS look (user request 2026-10-20) — what changed

The user's words: *"Remove these things 1. Sprinting (User will just be in squid mode) 2. Grapplehook (Wont be using this).
1st person view to look more like this video"* (= ref2, RIVALS). Everything below is ★ for every gun.

- **Framing (matched to `analysis/RIVALS_LOOK.md`):**
  - Each pose was checked by projecting the real gun mesh at 80° v and measuring the spec's checklist.
  - **AK:** muzzle (+0.055, +0.045) H (spec +0.055, +0.047), top edge at the crosshair (+0.012 H), right-edge contact from
    +0.30 H (spec +0.29), area 16 % (spec 13–15 %). Yaw-in 21°, pitch 12°, roll 4°, the near end at the lens.
  - Hip grips (88.5°-authored, depth FOV-locked):

    | Gun | Grip position | Rotation |
    |---|---|---|
    | AK | (0.958, −1.062, −0.701) | (12°, 21°, 4°) |
    | Burst | (0.878, −1.302, −0.943) | (16°, 22°, 4°) |
    | Shotgun | (0.906, −1.481, −0.9) | (16°, 22°, 4°) |
    | Sniper | (1.054, −1.216, −0.392) | (12°, 18°, 4°) |
    | RPG | (1.05, −1.638, −0.602) | (16°, 22°, 4°) |
    | Pistol | (0.784, −1.397, −1.169) | (16°, 22°, 4°) |

  - Our guns have tall top canisters that the Distortion doesn't. For Burst, Shotgun, RPG and Pistol the **top edge** is pinned at
    the crosshair (the spec's "the top-left corner sits at the crosshair's lower-right"), so their muzzles sit ≈ 0.1 H below it.
  - **Run pose:** box from x −0.62 H to the right edge, top +0.18 H (spec −0.61 / +0.17). (The lead's quick "top ≈ 0.78–0.8 of
    the frame" was before the measured spec; the spec's +0.17 H = 0.67 of the frame is used.)
  - **Slide:** nearest point (+0.036, +0.015) H, tip 0.05 H from the crosshair, cant 20° clockwise (spec +0.033, +0.033).
- **Arms:**
  - **Bare skin hands** by default (RIVALS Distortion). Gloves and the team-ink cuff are an option (`buildArms({gloves: true})`).
  - **One thick blocky forearm** (0.72 studs, ≈ 14 % W at the bottom edge) rises straight up from the bottom edge (x ≈ 0.45–0.62).
    The shoulder is placed below the hand (`shoulderMode: "below"`), so no thin diagonal arm crosses the view.
  - Support hands sit on each gun's underside: AK at the magazine front, Burst at the drum, Shotgun on the pump, Sniper at the
    lower canister, RPG at the front-grip foot. The forearm top hides under the gun at ≈ +0.25…+0.3 H. It sits slightly right of
    centre: our guns are slimmer than the Distortion, so there is no gun at x ≈ 0 there. Skin is flat (roughness 0.92), as in
    RIVALS (#E1BC9A lit / #C49475 shade).
  - The right hand sits on the grip at the bottom edge. The Pistol stays one-handed in the same framing.
- **Sprint removed → RUN POSE:**
  - The ref2 low-and-sideways pose (gun across the bottom, side-on, barrel right ~10° up: x 0.27 → 0.73, y 0.8–1.0) now
    plays while **running at full speed** (≥ 0.9 × 24 studs/s forward for ≥ 0.35 s, grounded, not firing / ADS / sliding /
    mantling).
  - In 0.2 s, out 0.1 s, and firing cancels it. It is driven by the engine's `state.runPose01` (λ 10 in / λ 25 out, the same signal
    as the crosshair's run dim). The module's own detector is the fallback. Captions say "run pose"; there is no SPRINT keycap.
- **Grapple removed:** the grapple-pull pose (gun to the bottom-right corner) stays in the code, inert. The engine dropped the
  grapple.

## 1. The guns (W1 models)

- **The real meshes, not traced silhouettes.** The weapons_redesign session exported every `ReplicatedStorage.WeaponModels`
  MeshPart from Studio on 2026-10-13 (EditableMesh, with the palette atlas colours baked per vertex). So each gun is exactly
  the in-game model: two-tone Ivory (242, 234, 223) and Dark (69, 65, 77 / 33, 30, 41). That is why the
  `gun_sketches_magenta.jpg` extrusion was not needed.
- **The 16° yaw is undone.** The library meshes sit yawed 16° inside their models (`ShotVfxConfig.MuzzleShot.GunYaw`, which
  is why `Grip.Muzzle` sits 0.26–0.48 studs beside the real tip). In the preview the mesh is turned −16° and centred on
  x = 0, so the barrel runs exactly along −Z and the `muzzle` child is the visible tip (the centre of the frontmost
  vertices). **For the build:** give first person straightened copies, or add GunYaw in ViewGun, or the muzzle goo and
  the hands will sit 0.3–0.5 studs off.
- **Hand points.** Measured from slab extents of the meshes, in gun space after straightening:

| Gun | Grip rake | Support hand (L) | Ink tank window (centre, r, length) | ADS sight point |
|---|---|---|---|---|
| InkAK | 24° | vertical foregrip (0, 0.16, −1.69) | top canister (0, 0.72, −0.43) r 0.166 × 0.33 | (0, 0.93, −1.12) |
| InkBurstRifle | 28° | under the handguard (0, 0.33, −1.33) | top canister (0, 0.84, −0.54) r 0.196 × 0.27 + the drum (0, −0.05, −0.63) r 0.29 | (0, 1.08, −0.6) |
| InkShotgun | 25° | on the pump (0, 0.13, −1.12); the lower tube is split off and slides 0.24 | top canister (0, 0.957, −0.385) r 0.18 × 0.42 | (0, 1.22, −0.4) |
| InkSniper | 20° | under the fore-end (0, 0.26, −1.05) | lower canister (0, 0.175, −0.785) r 0.14 × 0.28; charge sleeve on the barrel z −1.32 to −2.24 | scope eye (0, 0.765, 0.05) |
| InkRPG | 30° | front vertical grip (0, −0.12, −1.59) | side window on the tube (−0.255, 0.5, −0.92); the ink warhead in the bell | (0, 1.12, −0.95) |
| InkPistol | 14° | — (one hand) | top canister (0, 1.024, −0.23) r 0.186 × 0.34 | (0, 1.25, −0.25) |
| InkGrenade | — | — | ink band y 0.02, r 0.47 (the game's GrenadeBand) | — |

- **Additions the real models don't have (proposal, DW4):**
  - an ink-tank window on each gun's canister: glass over team ink, fill 0..1 = the magazine;
  - a thin ink ring at the muzzle that flashes on each shot;
  - the shotgun pump as its own part;
  - the RPG's team-ink warhead, visible in the bell while loaded;
  - the sniper's charge sleeve and tip orb.

  Together they make every gun read "INKWAVE" in first person and give reload and charge something to show.

## 2. FP hands (W2) — ★ ship them (DW1)

- Today first person shows **no arms**. The ViewGun moves only the gun's parts.
- **Proposal:** a small FP-only arm rig (`CharacterVisualController.ViewArms`, a pure module):
  - Look: blocky rounded **skin forearms**, 0.42 thick, with a white suit sleeve on the upper arm, matching the kid avatar's blocky arms. The skin is `#d39a6a`, a touch warmer than the engine body's `#e0ac7e` so it doesn't wash out to a "beige stick" under ACES.
  - Hands: **dark gloves** (#2a2d3a) with modelled fingers around the grip and a thumb on top.
  - A **team-ink cuff** at the wrist.
  - Movement: 2-bone IK (upper 1.3, fore 1.45 studs) from off-screen shoulders, R (1.55, −2.3, 0.6) and L (−1.1, −2.4, −0.5) in camera space, with the elbows pulled down and out.
  - This is the ref2 RIVALS look: bare forearms and a gloved hand. ref1 shows one dark blocky sleeve.
- Hold per gun:
  - **Two hands** for AK, Burst, Shotgun, Sniper and RPG. The left hand is on the foregrip, handguard or pump, and rides the pump on the shotgun.
  - **One hand** for the Pistol. The left arm stays down and only comes up for the grenade throw and the mantle.
  - During a reload the left hand leaves the support grip for the tank cap (two-handed guns).
- Why FP-only: the hidden 3P puppet's own arms can't reach the view gun. It sits about 2 studs ahead of the eye, past
  `reachArm`'s 1.3-arm-length limit with 1.77-stud arms (code map §2.3). A separate rig is needed. The cost is about 30 parts in
  the ViewGun BulkMoveTo and 2 IK solves per frame.
- The kid rig note: the avatar is the player's own R15 normalised to 5.3 studs, while the "kid" look is the blocky
  KidRig. FP arms should take the avatar's **skin colour** (BodyColors), not its shirt: Shirt textures only render on
  parts inside a Humanoid model (code map, inferred).
- Alternatives: DW1 B = no hands (today, gun only); DW1 C = gloves only, no forearms.
- **Ship behind a switch** (e.g. `CameraConfig.FirstPerson.Arms`). On 2026-10-08 the user picked the third-person character over
  first-person arms for the weapon **showroom** (S2). That was a different context (a 3P inspect room, not a match), so this is
  a new question for matches, not a reversal. The plan asks the user.

## 3. The viewmodel layers (W3–W8): one table for every gun

All poses are in camera space (studs, degrees). They are authored at 88.5° v and kept at any FOV by the **FOV lock**
(W8b, DW5): the pose's depth z × tan(44.25°)/tan(fov/2), so the grip keeps its spot on screen and the gun keeps its size. In
Roblox that is ViewGun `Offset.Z × k` each frame. At the lead's ★ 112° h / ≈ 80° v base, k ≈ 1.16 at the hip.
Both videos use the engine's final camera defaults: 112° h / 80° v, a +4° world roll (leaning right) on a slide, turn roll 0,
strafe lean 1.5°.

| Layer | Driver | Numbers (★ proposal unless marked game / ref) |
|---|---|---|
| Hip placement | per gun (§0b) | **RIVALS look:** big and close, the near end off the bottom-right edge, the tip ≈ +3–4 % W / +8 % H from the crosshair, the top of the gun in view (was: grip low right, muzzle 8–12 % W right; game HipAngles (2, 6, 7)) |
| Idle drift | always, × stillness | lead call: ±0.6 % H at 0.4 Hz (y 0.019) and ±0.3 % W at 0.3 Hz (x 0.017), pitch 0.4° (game breath 0.22 Hz, 0.008 / 0.006); × 0.15 in ADS |
| Walk bob | engine stride clock (π per step), `bob01` | gun-only (the engine dropped the camera bob, per both refs): side 0.026, dip 0.02 per step, roll 1.2°, yaw 0.6°, pitch 0.6° (ref2 ±0.35 % H); × 1.5 at sprint; phase lags the stride by 0.2–0.35 rad |
| Move lag | `velLocal`, spring ω 7 ζ 1 | x −0.0028/(stud/s) (max 0.08), z +0.0016 (max 0.06), roll −0.12°/(stud/s) (max 3°; the camera strafe lean is now 1.5°) |
| Turn sway | `yawRate` / `pitchRate`, springs ω 12–13 ζ 1 | x −0.00045/(°/s) (max 0.09), yaw +0.011 (max 6°), roll −0.008 (max 6°), y / pitch from the pitch rate. Lags ≈ 0.15 s, no overshoot (ref) |
| Air / land | `vel.y`, landing impulse | rising: sinks −0.0032/(stud/s) (max 0.11) and tips down; falling: floats up to 0.13. Landing: spring velocity −0.06 × landSpeed (studs) and −0.9 × landSpeed (°), ω 9 ζ 0.9 → ~0.1 studs and ~5° at 40 studs/s. The gun takes the landing because the camera dip is now ≤ 0.25 studs |
| Run pose (W3; sprint removed by the user) | full run speed ≥ 0.9 × 24 forward for ≥ 0.35 s, grounded, not firing / ADS / sliding / mantling; spring in ω 17 / out ω 30 | ref2 run pose: rifles swing across the lower left, side-on, barrel pointing right ~10° up: offset (−1.95, +0.06, −0.12), (+6.5°, −96°, −8°), in ≈ 0.2 s, out ≈ 0.12 s; fire / slide / ADS cancel it at once. Sniper (−2.3, 0.06, −0.2). RPG stays on the shoulder: (0.04, −0.1, 0.12), (−9°, 14°, −6°). Pistol low left, muzzle down: (−1.05, −0.06, 0.05), (−6°, −70°, −10°) |
| Slide (W4) | the engine's `state.slideTilt` / 20 (0 → 20° in a frame or two, back τ ≈ 0.07 s, shared with the crosshair tilt); fallback: own spring in ω 60 / out ω 17 | ref2 re-measured: the world rolls only ≈ 4°, the **gun** tilts. Its screen axis turns ≈ 20° clockwise (+37–45° vs +16–26°), more upright and centred under the crosshair, the forearm visible: offset (−0.5, +0.1, +0.05), (+5°, −5°, −20°), plus a 19 / 23 Hz scrape buzz of 0.003–0.004 studs. RPG (−0.3, 0.08, 0.05) / −14°; Pistol (−0.35, 0.1, 0.05) / −20°. Firing is allowed while sliding (live) |
| Jump / land (W5) | the air spring above | the gun lags on take-off and settles with one soft bounce on landing (ζ 0.9) |
| Wall-run / mantle (grapple removed) | `wallrun`, `mantle` | wall-run: lean off the wall 7°; mantle: gun dips 0.5 / −26° and the free hand plants on the ledge. (The grapple pose stays in the code, inert: the user dropped the grapple.) |
| Swap (W6) | `equipT`, plus a `holster` input 0.15 s before | **lead call:** lower 0.15 s (spring ω 30) to (+0.3, −1.05, +0.3), (−48°, −12°, +32°), then **raise 0.1 s** from the bottom right (outCubic), every gun, no show pose (RIVALS raises in 0.07–0.1 s and then shows the gun for ~1 s; that show pose is skipped). The engine blocks firing for 0.35 s |
| Reload (W7) | R (or auto when the RPG empties), the game ReloadTime | §4 per class: **ink-tank refill** (DW8) instead of today's static drop 0.5 / tilt 30° / roll 12°. With the gun at the lens (RIVALS look) the hand never rises to the camera: the gun dips down-right and rolls to show the tank, and the hand stays low (lead fix 2026-10-20) |
| ADS (W8) | `ads01` (λ 14) | **lite ADS** (DW3): the sight point moves to (0.1, −0.27, −2.3), a slight 3/4 view (yaw +2.5°, roll −4°) so the body never covers the crosshair, motion × 0.15, kick × 0.5–0.6 (Pistol sight (0.08, −0.24, −1.9)). **Zoom (lead DX9 ★ A, same as hud `zoomedFov`):** first person keeps each gun's third-person magnification (3P 52.1° v + 0.8 × FovKick): AK ×1.43, Burst ×1.75, Shotgun ×1.21, RPG ×1.37, Pistol ×1.31 on the live FP base. The Sniper scope is an absolute **20.1° v**. **Sniper:** the scope swings up into the eye in ≈ 0.17 s, and the viewmodel hides at 0.205 s held = the HUD scope crossing 0.5 (raise 0.17 + half the 0.07 iris; ref1 0.12–0.17 s, then a cut) |

## 4. Per gun (fire / reload / equip / ADS)

Fire numbers come from the real WeaponConfig (2026-10-13 mirror, matching code_map part 3): FireInterval, Burst,
Pellets, ChargeTime, Magazine. Recoil shapes:

- **auto** = a critically damped kick per round, `(τ/tp)·e^(1−τ/tp)`, peak at tp.
- **heavy** = ref1's measured shape: snap over tr (outCubic), hold th, ease home over td, no overshoot (REF §5: peak 33 ms, hold 50 ms, home by 0.22 s).

Kicks add up, so bursts and streams climb on their own. The **camera** recoil stays today's (lead call): AK / Burst / Pistol 0,
Shotgun 0.014, RPG 0.03, Sniper 0.005. `META.recoil` = 2.0 / 4.3 / 0.7 on the engine's critically damped spring, which peaks at
recoil / e (≈ 0.74° / 1.58° / 0.26°). The visible kick is on the **gun only**. The lead's call is a
1-frame snap, ~50 ms hold, home by 0.22 s, ζ 1.0 (no overshoot), and auto guns at 20–30 % per shot.

| Gun | Fire (game) | Gun kick | Fire FX | Reload (game time) | Equip | ADS |
|---|---|---|---|---|---|---|
| **InkAK** (W9) | auto 10/s, mag 30 | z +0.05 (tp 28 ms), pitch +1.8° (tp 40 ms; ≈ 20 % of a heavy kick, the lead's 20–30 %), roll ±0.8°, x ±0.008; held: lean in z +0.03, +1.4° (spring ω 9) | muzzle blob 0.17 + mist 0.75; a **steady goo stream**: head glob r 0.3 + a 7-stud tapered tail of 12 globs, a goo neck out of the muzzle for 0.08 s; 2 droplets per round fall and leave tiny splats; impact splat 2.2 + squash blob + 7-drop crown | 1.6 s: the gun dips down-right (−14°, +0.14 / −0.22 studs) and rolls 26° to show its tank; the left hand stays low on its support and slaps the gun at 0.3–0.42; vent 0.2–0.32, refill 0.36–0.8 with a tank glow, settle kick +3° at 0.86 | 0.1 s | ×1.43; kick ×0.5 |
| **InkBurstRifle** (W10) | 3 rounds 0.07 s apart, 0.3 s between bursts, mag 24 | z +0.055 (26 ms), +2.1° (40 ms) per round → a 3-kick climb | like the AK, glob r 0.32, tail 6 studs | 1.8 s: the top tank and the drum window refill | 0.1 s | ×1.75 |
| **InkShotgun** (W11) | pump 0.6 s, 8 pellets in 7°, mag 6 | heavy: z +0.17, +10°, y +0.03, roll +2.5°, snap 17 ms / hold 50 / home 150 ms (home by 0.22 s); **pump** 0.22–0.35 back, 0.35–0.5 forward (slide 0.24 studs, the left hand rides it, the gun rocks 6° / −3°) | big muzzle blob 0.28 + mist 1.25; 8 pellet globs r 0.18 with short tails; 1.4 splats per pellet | 2.2 s: tank refill, then a closing pump at 0.86–1.06 | 0.1 s | ×1.21 |
| **InkSniper** (W12) | charge 0.55 s (hold, release to fire), bolt 0.35 s, mag 5 | **charge**: pulls in 0.05, −0.8°, tremble 2–2.5 mm at > 85 %; shot heavy z +0.24, +13° (×0.5–1 by charge), snap 17 / hold 50 / home 150 ms; **bolt** 0.12–0.34 s: roll −8°, yaw −3° | charge glow climbs the barrel (sleeve) + a tip orb; **beam**: an ink sheath r 0.12–0.26 and a hot core, thins and fades over 0.3 s; 12 goo drops rain off it; splat 3.2 × charge | 2.4 s: the lower tank refills | 0.1 s | scope 20.1° v (HUD X5) |
| **InkRPG** (W13) | slot **3** (WeaponConfig Slot = Utility); 1 rocket, auto-reload 0.2 s after (2.0 s), flight 82 studs/s | heavy: z +0.34, +15°, y +0.05, roll −4°, snap 20 / hold 50 / home 160 ms, no overshoot (the lead's ζ 1) | big muzzle blob + mist; **back-splash** of goo and smoke out of the rear of the tube; the rocket (ivory body, ink nose, fins) with a goo trail and smoke puffs; **ink blast**: a core swell to r 5.5, a white flash, 26 flung globs, a ground shock ring, splat 15 + 4 satellites | 2.0 s auto: dip the bell (−16°), shift right 0.1, the fresh warhead slides 0.9 studs up the tube 0.3–0.7, clunk −2.5° (the hand stays on the gun) | 0.1 s | ×1.37 |
| **InkPistol** (W14) | semi-auto, ≥ 0.15 s apart, mag 12 | heavy: z +0.08, +7°, roll ±1.5°, snap 17 / hold 30 / home 120 ms (snappy) | blob 0.15, glob r 0.27, tail 5 studs | 1.1 s one-hand **flick**: muzzle up 20°, roll 18°, shift right 0.1, the tank refills, snap down −4° | 0.1 s | ×1.31 |

Every gun's ink tank window drains with each shot (1 / mag size) and refills on the reload. Today's live
`Arsenal.TopUp` (a round every 0.5 s after you stop firing) would fill it in steps: the window shows the same number
the HUD ink arc shows.

### W15 Ink Grenade (G) — hold to aim, release to throw (DW6)
- The held gun dips right (−12° pitch, −10° roll). The **left hand** comes up from below-left with the grenade (the model,
  shown at ×0.3), winds back beside the face and holds while G is held. The HUD draws the throw arc (X9, `throwAim`).
- On release: a fast forward throw (0.04 s to release). The world grenade leaves the hand at hand size and grows to full size
  over 0.3 s.
- Throw numbers (game SubWeaponConfig): Speed 72, +16° pitch offset, UpBoost 6, inherit 0.4 of the run velocity, gravity 96.
  Bounces use restitution 1.35, floor damping 0.45, wall damping 0.6. Fuse 0.95 s from the first floor contact, with a filling
  fuse ring of r 12. Blast: splat r 10.8 plus 5 satellites.
- The gun comes back after 0.62 s.
- Today's 3P throw is 0.42 s (release 0.14). The FP hold-to-aim is new. A tap (press and release at once) still throws
  after the 0.3 s wind-up.

### W16 Quick melee (F)
- Game MeleeConfig: wind-up 0.25 s (the gun pulls back right: x +0.22, yaw −28°, roll +18°), strike 0.07 (a swipe across to
  the left: x −0.62, yaw +58°, roll −42°), hold 0.08, recover 0.28.
- An ink smear of 18 stretched globs follows the swipe across the view.
- A hit (range 2.6, ±60°; bots or walls) bursts 10–15 goo globs and leaves a splat on the surface or under the bot.

## 5. Ink goo FX (W17)

- **Material:** glossy team ink (roughness 0.1, a slight emissive so it never goes muddy in shade) with a white specular from the
  sun. Gooey shapes everywhere (stretched blobs, strings, drops), never a tracer line or water spray. The muzzle mist is
  ink-tinted (55 % white), not white (ref1's water puff).
- Viewmodel-space pieces ride the recoiling gun: the muzzle blob (swell and pop in 0.1 s, plus a satellite blob), the mist
  puff (0.32 s), 3–5 muzzle dribbles, and the RPG back-splash. World-space pieces start at the visible muzzle position at shot
  time (hip or ADS, FOV-locked) and fly at the real projectile speed (AK 160, Burst 184, Shotgun 165, Pistol 154, RPG 82
  studs/s; the sniper is instant).
- **Impacts are painted at event time** (in `vmStep`, deterministic) into the engine's ink layer, which grows them in over
  0.12 s. `paintsImpacts = true`, so the engine's own impact splats are off while this module is loaded.
- Purity: all of it is a function of t: seeded per shot index, floor landings solved once at the event, no `Math.random`.
- **Build notes:**
  - In Roblox this is the existing ShotVfx path (commSplats2 trails, muzzle rigs on the tip, paint-matched colours).
  - What's new for first person: a goo **neck** out of the muzzle for 0.08 s, a fatter round with a strung tail, and droplets
    that leave tiny splats.
  - Today `ShotVfxConfig.Trail.NearStart 7` hides a round's first 7 studs in FP. The neck is a muzzle-rig effect and lives
    in that gap.
  - The live muzzle globs and drips "fall right in front of the view gun" (muzzle-shot memory). Keep them, but small: here
    0.025–0.05 studs.

## 6. What third-person players see

The preview's third-person body (engine `body.js`) carries the same real gun model and the same world FX. In the game the 3P
puppet already has its own procedural layers (code map §2.5):
- the fire recoil spring (impulse 7, ω 22), the same for every gun;
- the chest carry with both hands by IK;
- the throw (0.42 s), melee (0.68 s) and slide (local only).

Proposal:
- **(a)** Reuse this plan's per-class timings in 3P: the heavy shape for Shotgun / Sniper / RPG, and the pump / bolt / warhead
  moments as small gun-only rotations about the grip.
- **(b)** Reload in 3P: tilt the gun 30° and reach the left hand to the tank via `AvatarRig.reachArm` to a new
  `Grip.Tank` point (the table above).
- **(c)** The ink tank window is part of the WeaponModel, so everyone sees each player's tank drain and refill.
- **(d)** Sprint in 3P = today's chest carry (no change). The FP swing-across is first person only.
- **(e)** Remote players' shots keep today's muzzle rig on their visible barrel.

The FP hands are never seen by others.

## 7. Where it plugs into today's code (from code_map part 2)

- **ViewGun.step** (pure, 11 specs) gets per-gun `Gun.Weapons[id]` blocks: Offset / HipAngles / Sprint / Slide / Equip /
  Recoil / Reload keys / adsAt.
- New ViewGun inputs: `WeaponId`, `Fire` impulses (WeaponController fires LocalShot before Camera+2, so pass a shot counter),
  `Charge`, `Sprinting`, `Sliding` (MovementController `IsSliding`), predicted reload start/end
  (WeaponController `ReloadChanged`, not the server `ReloadEndsAt`, which arrives one RTT late), a `Holster` timer.
- **Swap:** `SetHeldWeapon` destroys the old clone at once. A 0.15 s holster needs the old clone kept for that time, or a pool
  per slot (medium).
- **Arms:** a new `ViewArms` module after `ViewGun.step` in `onCameraRendered`, with its parts appended to the same BulkMoveTo (medium).
- **FOV lock:** one line, `Offset.Z × tan(44.25°)/tan(FieldOfView/2)` (low).
- **Ink tank window:** one new MeshPart per WeaponModel ("InkTank", team colour, scaled by the magazine) plus a muzzle ink ring
  (low; ArsenalPredictor already knows the magazine).
- **Shot FX:** extend ShotVfx (neck, tail globs, droplet splats) (medium).
- **Sniper scope hide:** at the HUD's scope time (low).
- **Where new code goes:** WeaponController and FXController are at Luau's 200-local limit, so new code goes in **child modules**
  (e.g. `CharacterVisualController.ViewArms`, `ViewGun.Kick`, `ViewGun.Poses`, `ProjectileRenderer.ShotVfx.Goo`).
- **Shot origin:** gameplay shots start at the gameplay muzzle (chest, feet + 4.2, +1 right, +2 forward, converged to the
  camera ray) and are server-validated. Only the **visible** goo starts at the view gun's tip and converges on the same hit point.
  That is cosmetic and changes no gameplay (this is what `fx.js` does).

## 8. Decision candidates (★ = recommended)

| # | Question | Options |
|---|---|---|
| **DW1** | Hands in first person | **★ A: FP-only bare-skin kid hands, one thick forearm from the bottom edge (RIVALS), two-handed per gun, the pistol one-handed, behind an off switch** (the 10-08 showroom pick of the 3P character was a different context) · B: no hands (today) · C: gloves + a team-ink cuff (the earlier look, now an option) |
| **DW2** | Run pose (sprint removed 2026-10-20) | **★ A: ref2 RIVALS low-and-sideways at full run speed after 0.35 s, in 0.2 s, out 0.12 s, cancelled by fire / slide / ADS** · B: a simple tuck (today's Run carry made bigger) · C: none |
| **DW3** | ADS style | **★ A: lite ADS for every gun (sight just under the crosshair, a slight 3/4 view, the zoom = each gun's 3P magnification per DX9) + the sniper's full scope 20.1° v (HUD X5)** · B: true sights down the canister (the Ivory models have no iron sights; the canister blocks the view) |
| **DW4** | Ink tank window + muzzle ring on the WeaponModels | **★ A: add them (team ink, fill = magazine, seen by everyone)** · B: keep the models untouched (the HUD arc only) |
| **DW5** | Viewmodel FOV lock | **★ A: on (the gun keeps its size and place at any FOV, including ADS)** · B: off (the gun balloons in ADS and changes size with the FOV setting) |
| **DW6** | Grenade (G) in first person | **★ A: left-hand quick throw, hold to aim (arc) / release to throw, the gun stays in the right hand** · B: the gun lowers and the right hand throws · C: today's tap throw, no aim |
| **DW7** | Swap timing | **Decided by the lead (2026-10-20):** lower 0.15 s → raise 0.1 s, no show pose · the earlier proposal was a 0.24–0.42 s raise per gun |
| **DW8** | Reload look | **★ A: ink-tank refill (tilt to show the tank, left hand to the cap, vent, then refill with team ink); the RPG warhead slides in; the pistol one-hand flick** · B: today's static drop + tilt |
| **DW9** | Shot look in first person | **★ A: fat goo rounds with strung tails + a muzzle goo neck + falling droplets** · B: today's trails only |
| **DW10** | Muzzle puff | **★ A: an ink-tinted mist puff (ref1)** · B: none (blob only) |
| **DW11** | Recoil feel | **★ A: per-class shapes and numbers as in §4 (auto = a kick per round; heavy = ref1's snap / hold / ease, no overshoot)** · B: one shared kick (the 3P spring) |
| **DW12** | Hands in the lobby / inspect | **★ A: same rig (inspect V turns the gun in both hands)** · B: hide the hands in inspect |

## 9. Unverified, limits, and notes for the lead

- **Engine changes during the job:**
  - The engine moved to 108° h / no camera bob / a −20° slide roll mid-session. The lead then called 112° h, a ≈ 4° slide roll
    (the gun does the 20° cant) and turn roll ≈ 0.
  - The final renders use the engine's final defaults (112° h, +4° slide roll, `slideTilt`). The FOV lock keeps every pose as
    authored. The ADS zoom follows the base FOV live: AK ×1.43 → about 59° v at 80° v; sniper 20.1° v.
- **`META` overrides the engine's firing table:**
  - Real cadences: Shotgun 0.6 s, not 0.8; Sniper charge 0.55, not 0.85; Pistol 0.15 s, not 0.2; RPG one rocket per 2.2 s,
    because the magazine of 1 reloads in 2.0 s plus 0.2 s.
  - Real landing ranges of a level shot: AK 109, Burst 128, Shotgun 52, Pistol 100, Sniper 138, RPG 98.
  - The engine's movement videos now use these, so a shot at more than 109 studs no longer splats.
- **Recoil.** The real WeaponConfig per-gun recoil isn't in ViewGun today (camera AddRecoil only: Shotgun 0.014, RPG 0.03,
  Sniper 0.005 + 0.013 × charge). The gun kicks here are proposals tuned to ref1's measured curve.
- **Not in the preview:**
  - Skins: the default Ivory / Dark only.
  - The inspect (V): it exists live and is unchanged.
  - Squid / swim: third person.
  - Gamepad / touch.
- **Look caveats:**
  - The left forearm stretches when the IK target is beyond reach (FP arms are posed for the view, not the body).
  - The FP arms take the engine body's skin; the real avatar's skin colour is unverified.
- Mock-up only: Studio was never used and nothing was pushed.
