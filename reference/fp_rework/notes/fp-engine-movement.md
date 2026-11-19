# fp-engine-movement: camera + movement design, preview engine (2026-10-20)

Session: fp-engine-movement (parallel plan session; nothing built in WIP, no Studio). Sources: today's values from the
code mirrors (`CameraConfig.FirstPerson`, `PlayerConfig.Movement`, `SlideConfig`) and the code-map session's parts
(`code_map/parts/1_camera.md`, `5_movement.md`, `6_input.md`); the reference numbers from `analysis/REF.md`
(fp-ref-analysis). ★ = my recommendation. Every number is in `preview/engine/sim.js` `T`, so the videos show exactly these.

## 0. What I made
| Path | What |
|---|---|
| `preview/engine/engine.js`, `sim.js`, `world.js`, `body.js`, `overlay.js` | the three.js first-person preview engine (API: `preview/engine/API.md`) |
| `preview/engine/arena/*.glb`, `collision.json` | **the real Tidewater** (blender/export FBX → GLB in studs, Blender headless) + the game's own 145 collision blocks |
| `preview/engine/tools/trace.mjs` | runs a scene's sim headless in Node and prints the path (routes tuned in seconds) |
| `preview/engine/tools/freemap.mjs`, `fbx2glb.py` | route-planning free-space map; the FBX → GLB converter |
| `preview/scenes/fp_overview|fp_movement|fp_views|fp_match.{html,js}` | the four scenes |
| `videos/fp_overview.mp4` (26 s), `fp_movement.mp4` (20 s), `fp_views.mp4` (29 s), `fp_match.mp4` (30 s) + `.jpg` posters | the videos, 1920×1080, 30 fps, each ≤ 11 MB |

The engine loads the peers' modules when present: `weapons/index.js` (real Ivory Arsenal meshes, FP arms, per-gun poses,
ink FX, `vmStep`, `META` cadences) and `hud/index.js` (crosshairs, scope, ink arc, hit markers). Everything is a pure
function of t (fixed 1/240 s sim steps from 0), so any frame can be re-rendered alone.

## 1. Camera (first person) — today → final (lead's calls 2026-10-20 + REF.md re-measure)
Every video renders exactly these values (`preview/engine/sim.js` `T.cam`; today's values = `TODAY` there, used for the
"today → new" moment in fp_overview).
| Id | Item | Today (code, 10-10 tune) | ★ Final | Why / ref | Switch |
|---|---|---|---|---|---|
| C1 | Eye | feet + 3.45, 0.35 forward, springs ω 40 (XZ) / 26 (Y) | keep | already clean | — |
| C2 | FOV | setting 82 + `FovExtra` 38 = **120° h / 88.5° v**, cap 125 | **82 + 30 = 112° h = 80° v** at 16:9 | RIVALS measured 80° v; Roblox FieldOfView is vertical, so matching v is the right match | `FovExtra` 30 ↔ 38. **Changes the user's 10-10 tune (said in the caption); the old value stays one switch away** |
| C2b | FOV kicks (slide / speed) | none | **none** | neither ref zooms | optional "Speed FOV" setting, off |
| C3 | Camera head bob | 0.08 studs down, 0.04 side, 0.5° roll, 3 steps/s at 24 | **0** — the **gun** carries the bob (weapons session) | both refs: no camera bob (REF §3) | "View bob" setting (On = today's numbers). **Changes the 10-10 tune** |
| C4 | Strafe / turn roll | strafe 3°, turn 5° (at 5 rad/s), max 8°, λ 7 | **strafe 1.5°, turn 0°, max 4°**, λ 7 | refs: strafe ≤ 1–2°, turn ≈ 0 (REF §3 re-measure) | "Camera tilt" 0–100 %. **Changes the 10-10 tune** |
| C4b | Slide | — | **world rolls +4°** (the camera leans right) within a frame or two (λ 40), held, back in ~0.12 s (λ 25); **gun + crosshair tilt 20° clockwise on screen** (`state.slideTilt`, in λ 40, back τ ≈ 0.07 s / 0.22 s) | RIVALS, REF §4.2 re-measured with plumb lines (the first-pass "whole view 20°" was wrong) | "Camera tilt" scales the 4°; the 20° is the gun / HUD pose |
| C4c | Wall-run roll | — | wall-run 5° away from the wall | — | "Camera tilt" |
| C5 | Landing | no FP dip (3rd person: 0.045 per stud/s over 16, max 1.8) | **no camera dip** — the gun dips and settles | neither ref dips the camera (REF §4.1) | — |
| C6 | Speed lines | swim only (26 → 47.2 → 0–0.55) + a 0.6 burst per slide | **RIVALS wedges** (10–14 white tapered wedges from 40–48 % of the half-diagonal, re-drawn every 0.08 s, on/off within a frame) **above ~44 studs/s** of total speed: jump pads, Super Jump, slide-jump starts, big drops — not a plain run or slide | REF §4.3 | threshold in `T.cam.speedLines` |
| C7 | ADS (RMB) | ZoomOffset (0, −1.25, −2.9), `GetLookScale("Zoom")` | FOV = the gun's zoom from the weapons session's `META.zoomH`; the Ink Sniper's full-screen scope from the crosshair session (viewmodel hidden while the scope is up); look speed FOV-matched (`LookMatch`) | unchanged behaviour | — |
| C8 | Recoil | camera recoil (moves the real aim): AK / Burst / Pistol **0**, Shotgun 0.014, RPG 0.03, Sniper 0.005 (rad) | **keep today's camera recoil** (the engine's `CAM_RECOIL`, spring ω 32, ζ 1.0, no overshoot); the visible kick is on the **gun** only (weapons `META.recoil`) | ref1: snap up in 1 frame, home by 0.22 s, no overshoot | — |
| C9 | Slide eye drop | 1 stud (in 0.08 s, out 0.25 s) | **1.55 studs → eye ≈ 1.9** (~half), spring ω 22 | RIVALS eye at ~half height in a slide | `SlideConfig.CameraDip` |
| C10 | Pitch clamp | −60.2° / +65.9° | FP ±80° | look up at high ledges, down off them | FP only |

Implementation notes (Roblox): `CameraController/FirstPerson` already owns eye springs, lean and bob → C2/C3/C4/C5/C9 are
config changes; C4b/C4c add a roll term fed by `SlideChanged` and the wall-run state, and the 20° gun / crosshair
tilt is a ViewGun pose + a HUD rotation (not the camera); C6 replaces the `SpeedLines` driver input (speed instead of
swim).

## 2. The 1st ↔ 3rd switch and what others see (ids follow the plan's V table)
| Id | Item | ★ Proposal |
|---|---|---|
| V1 | Option | **Settings row "Camera view: 3rd / 1st"** (the row exists, `SettingsConfig.CameraView`, saved in the profile). `FirstPerson.StudioOnly` true → **false** (reverses the 2026-10-11 "Studio only" pick because the user now asks for the option; the flag stays as the rollback) |
| V1b | Key | **P** (free in a match; rebindable via `Shared.Input.KeyBinds`); pad / touch follow the Settings row (every pad button is taken) |
| V1c | Transition | a **0.34 s smootherstep dolly** along the boom between the 18-stud third-person lens and the eye (today: `BlendRate` 9 exp ≈ 0.33 s to 95 %). Body fades from 30 % → 62 % of the blend (today: hidden at 60 %), viewmodel rises in from 78 %. Out: the gun lowers first, then the camera pulls back. FOV lerps 82° → 112° h. No cut, no snap |
| V2 | Default | the saved Settings value (third person until the player picks first person) |
| V3 | Forced third person | kept: squid form + swim (or the Surge if IP D1 picks it — then the slide plays in first person like M2 and this case disappears), **Super Jump flight** (+4.8-stud boom = `FlightExtra`), emote, lobby (`ThirdPersonBoomKeys` Emote / Lobby). Back to first person automatically when it ends (0.25 s after a Super Jump landing) |
| V4 | What others see | the full avatar: run lean 6°, **today's two-handed chest carry at a full run** (the user's 10-11 pick; a low carry would stop the left hand reaching the gun), **slide skid** (legs kicked forward, body leaning back 24°, hips down 1.15), slide-jump tuck, vault / mantle (both hands up on the ledge), wall-run (body rolled 12° off the wall), **FP players' puppets must face the aim**: set `AimYaw` always in FP (code map: `MovementController.step` l.815), or strafing FP players run sideways for others. Remote aim replicates at 20 Hz without smoothing; all third-person animation is procedural |
| V5 | Your own body in FP | hidden (as today); its shadow optional |

## 3. Movement kit ("fast-paced like the 2nd video") — numbers fit PlayerConfig / SlideConfig
Today: run 24 studs/s (top in ~0.13 s), jump 33.6 → 5.69-stud apex, 0.67 s air, gravity 100 (×1.2 falling, ×0.82 at
the apex), slide 0.45 s 24 → 38.4, cooldown 1.6 (server 1.3), jump pads 89.4 up, swim 47.2. **Anti-cheat: averaging over
31.2 studs/s for 2 s on dry ground is pulled back** (`SustainTolerance` 1.3 × 24) — the slide grant is not counted in
the sustained check or the air carry (code map §13), so every faster move below needs a grant.

| Id | Move | Input | ★ Numbers | Server validation | Bots | IP |
|---|---|---|---|---|---|---|
| ~~M1~~ | ~~Auto-sprint~~ — **removed 2026-10-20** | the user: "Remove these things 1. Sprinting (User will just be in squid mode)" | **run 24 is the only kid ground speed** (as today). The RIVALS run pose stays as a LOOK only: the engine's `runPose` flag (full speed ≥ 0.35 s forward, grounded, not firing / ADS / sliding) drives the gun's run pose, no speed change | none needed | — | — |
| M0 | **Speed = squid swim** (today) | Shift | today's squid swim (47.2 studs/s in own ink), forced third person and back (V3) | as today | as today | as today (IP D1 open) |
| M2 ★ | **Slide+** (C / LB, exists) | C while moving > 8 | **0.85 s** (RIVALS 0.88), peak = clamp(1.4 × speed, 38.4, 46) → 26, decay power 1.6 (holds then bleeds), steer 65°/s, cooldown 1.6; fire allowed (as today) + C4b tilt + C9 drop | `GrantSlide(46, 0.85+0.5+0.3)` and count the grant in the sustained check / air carry (`allowedWithoutSlide` l.719) | bots never slide today; **phase 1 keeps bots on today's movement (D21)**, later: slide to close distance / break sight on straights ≥ 30 studs | none (RIVALS-style) |
| M3 ★ | **Slide-jump** | Space during a slide | keeps the slide's horizontal speed (cap 44), vy 30 | the slide grant's air carry for 1 s | with M2 | the IP plan's "slide-jumps keep momentum" |
| M4 | Jump / land | Space | keep 33.6 / gravity 100 / coyote 0.12 / buffer 0.13; camera C5 | as today | as today | — |
| M5 | Air strafe | WASD in the air | keep (80 studs/s² toward max(18.4, speed)); **soft air cap 46 with 30 studs/s² drag** so launch-pad / Super Jump momentum bleeds off instead of snapping; no bunny-hop gain | Air cap + carry already; plus the M3 / M8 grants | — | — |
| M6 ★ | **Mantle / vault** | jump into a ledge, or run into it (≥ 22 studs/s) | **mantle** a ledge 2.0–6.5 studs above the feet within 2.4 studs: up-then-over in 0.30–0.34 s, keeps running; **vault** cover ≤ 3.6 studs with floor behind (≤ 4.5 studs) at > 20 studs/s: 0.30 s hop over keeping 85 % speed | none needed: ≈ 20 studs/s rise fits the 48 rise cap (code map) | mantle nav links for ledges ≤ 6.5 (`BotJumpMax` exists) | the IP plan's "mantle any ledge ~6 studs" |
| M7 | Wall-run + wall-jump | hold Space airborne beside a wall at ≥ 18 studs/s | ≤ 1.0 s at 28 studs/s, gravity ×0.22 (×0.66 while rising), sink ≤ 4, pressed 6 studs/s into the wall, wall-jump 26 out + 30 up, cooldown 0.4; camera C4c | 28 < the run envelope; ≤ 1 s < `HoverTime` 1.5 | not in v1 | ★ **only if IP D2 = "wall-run + mantle"** (that plan's recommendation); neither ref shows it |
| ~~M8~~ | ~~Ink Grapple~~ — **removed 2026-10-20** | the user: "Grapplehook (Wont be using this)" | — (Z stays "SOON") | | | |
| M9 | Dash | — | not proposed (refs don't use one); if wanted, reuse `StartDodgeRoll` + a `GrantDash` | | | |

Bots (all moves): **phase 1 keeps bots on today's movement (the plan's D21)**; the Bots column lists the later rule for each move.

Ink Surge (IP plan D1, open): if Shift becomes the stamina **Surge** slide, M2/M3 are its tap version on C — one slide
model, two inputs (C = a single 0.85 s slide, Shift = hold to keep sliding while stamina lasts). Without D1 = A, Shift
stays squid — today's speed move (M0). Either way **no Splatoon-specific mechanic is copied** (no colour-gated speed, no wall
surge, no squid jumps).

## 4. Decision candidates (★ = what the videos show, after the lead's calls)
| D | Question | Options (★ first) |
|---|---|---|
| D-EM1 | First-person FOV default | ★ 112° h = 80° v (`FovExtra` 30, ≈ RIVALS) · 120° h (today's +38, the 10-10 tune) |
| D-EM2 | Camera head bob | ★ off, gun-only bob (both refs) · today's 0.08-stud bob as a "View bob" option |
| D-EM3 | Camera roll | ★ strafe 1.5°, turn 0 · today's 3° / 5° (10-10) |
| D-EM4 | Slide look | ★ world +4°, gun + crosshair 20° (RIVALS) + a "Camera tilt" slider · no tilt |
| ~~D-EM5~~ | Sprint | **decided 2026-10-20 by the user: no sprint** (squid swim is the speed move); the RIVALS run pose stays as a look |
| D-EM6 | Slide+ | ★ 0.85 s, ×1.4 → 38.4–46, slide-jump carry (needs the slide grant in the sustained check) · today's 0.45 s / 38.4 |
| D-EM7 | Wall-run | ★ only if IP D2 = wall-run · never |
| ~~D-EM8~~ | Ink Grapple | **decided 2026-10-20 by the user: not used** |
| D-EM9 | View switch | ★ P + the Settings row · Settings only |
| D-EM10 | First person in live games | ★ yes (`StudioOnly` false; reverses the 10-11 pick because the user now asks; the flag stays as the rollback) · Studio only |
| D-EM11 | Ink form forced third person | ★ keep (today) · gone if IP D1 = Ink Surge |

## 5. Videos (each caption names its item id)
| Video | Length | What it shows |
|---|---|---|
| `videos/fp_overview.mp4` | 26 s | V1 3rd → 1st dolly (P / Settings), C1/C2 clean view at 112° h / 80° v, a **today → new** moment (running with today's 120° h + head bob + 3°/5° lean, then the still 112° h camera; captioned as a change to the 10-10 tune), C4 strafe lean 1.5° + gun sway, a run (24, the only ground speed) up the tower ramp, C5 a 61 studs/s drop off the tower with no camera dip, C7 aim + recoil on three bots (splats), V1 back to third person |
| `videos/fp_movement.mp4` | 21 s | one take on the west side at run 24: M6 vault → M2 slide (world 4°, gun + crosshair 20°, eye drop) → M3 slide-jump → M7 wall-run along the platform + wall-jump → M6 mantle up → C5 drop off its south end → up the next ramp → M2 / M3 slide chain → **"need speed? Shift = squid swim"** (forced third person and back, as today); a move feed names each move as it fires |
| `videos/fp_views.mp4` | 29 s | V1 Settings row + P both ways, V3 forced third for the ink form, V4 a spectator camera on a blue enemy (a run with the chest carry, slide skid, slide-jump, wall-run) + an inset on an orange ally (mantle, slide, slide-jump), V4 "what others see of you" inset while you drop and slide, V3 Super Jump flight forced third and back, then a look back across the map |
| `videos/fp_match.mp4` | 30 s (keys: guns 1, pistol 2, RPG 3 = the game's slots) | one take with the peers' guns (weapons/index.js) + crosshairs (hud/index.js): run + slide-shoot with the AK (tilted crosshair), Burst Rifle on a bot on a crate, up the ramp onto the tower with a reload on the move, the sniper's full-screen scope and two charged splats, a drop + shotgun slide, the RPG, the pistol, a slide-jump run-out; a splat counter (7 bots) and the move feed |

## 6. Unverified / limits
- The preview's physics is my own simplified sim on the game's real collision boxes, not `CharacterDriver` /
  `MovementCore`: the numbers are design targets and the feel is close, not exact (no S-curve accel, no 9-ray probes).
- No sound. Placeholder ink splats (raised decals), placeholder blocky avatars (not the user's avatar).
- The viewmodel is drawn in its own pass (depth cleared); Roblox has no such pass — today's `WallGap` / `PullMax` pull
  the gun back from walls instead.
- The body fade is a transparency ramp; in Roblox it is `LocalTransparencyModifier` (no dither).
- Bots in the videos are keyframed targets; the bot rules in §3 are proposals only. Shots in fp_match are aimed with the
  engine's `aimBot` assist (a scripted "player"), not real mouse input; hits use the game's collision boxes and a
  3 × 5.8-stud box per bot, damage from the weapons session's `META` (real WeaponConfig values).
