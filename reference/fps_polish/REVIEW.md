# First-person feel: review and change list

2026-11-11. The user: "Review the entire 1st person FPS system w/ camera movement and polish it. You'll be taking
inspiration of Roblox Rivals ... 1. polishing the Running Animation 2. Polishing the shooting animation 3. Polishing
Squid animation when moving around the different slats of ink 4. Adding recoil to all the weapons. Add anything else
that im missing. Video: youtube.com/watch?v=jetOHdxUXDI (0:40 to 0:50)".

What was built is in `CHANGES.md`. This file is the review: what the clip shows (§2), what the game did before
(§3), the two side by side with the change list (§4), what was reused from the 2026-10-20 first-person plan (§5),
earlier picks of the owner this touches (§6), and what is recommended but not built (§7).

Only the FEEL was taken from RIVALS: timings, sizes and where the motion sits. No asset, animation file, sound,
name or UI of that game is used.

## 1. How it was measured

- **The clip**, in the built-in browser, not downloaded. The page's own video element was stepped frame by frame
  and measured in the page: 297 frames, 0:44.4 to 0:54.3, a true 30 frames per second capture at 1080p.
  - Camera: the shift of the background between two frames (block matching on a HUD-free band above the gun,
    960 px wide, sub-pixel). 1 px = 0.18 degrees at the clip's 80 degree vertical field of view.
  - Gun: the orange gun's colour mask (centroid, area), the muzzle flash, the ammo counter's digits.
  - Poses and the crosshair: contact sheets and close crops.
  - The first 4.4 s of the asked window (0:40 to 0:44.4) are a weapon menu; the play starts at 0:44.4. The frames up
    to 0:54.3 were measured too, because the firing and the sights fall there.
- **The game**: the live scripts of the WIP place, pulled with checksums (`pull/`), the template rig's animations
  read keyframe by keyframe (KeyframeSequenceProvider), and the new code stepped in Edit mode on the real rigs.

## 2. What the RIVALS clip shows

| What | Measured |
|---|---|
| Camera while standing | background shift exactly 0 px for 10 frames in a row: no idle sway of the camera at all |
| Camera while running straight | vertical flow steady at -1.15 +/- 0.15 px per frame: **no head bob** (under 0.05 % of the screen height) |
| Gun while standing (ready pose) | muzzle about 5 % of the width right and 8 % of the height below the crosshair; drift under 0.1 % of the width in 0.17 s |
| Run pose | after about 0.3 s of running the rifle drops into a low carry ACROSS the body, lying almost flat, barrel to the left, the left sleeve under its front. In: **0.27 to 0.30 s**. Out (stop, aim, fire): **0.10 to 0.13 s**, with a small overshoot (1.6 % of the width) |
| Run cycle | the carried gun swings side to side once per 0.55 to 0.65 s (**1.6 to 1.8 Hz**) and bobs at twice that (3.1 to 3.4 Hz), low in the middle and high at either side (a U). Swing of the gun's centre: about +/- 9 % of the width, +/- 2 % of the height |
| Draw | a 0.5 s flourish: the gun passes right in front of the lens, then settles |
| Fire, assault rifle | one round every 0.10 to 0.12 s. Each round the gun slides **straight back** toward the eye (the rear sight 27 % bigger, shifted 2 % of the width and 4.4 % of the height) with the front sight almost still; it stays back while the trigger is held and is 73 to 87 % home one frame (33 ms) after the last round, settled after 0.07 to 0.10 s |
| Camera while firing | +/- 0.5 to 1 px of jitter (**0.1 to 0.2 degrees**) and a net move of 0 px over each burst: **no climb**, nothing to pull down |
| Sights | in 0.20 s, out 0.10 s |
| Crosshair | four small ticks: +/- 1.0 % of the width standing, +/- 1.4 % running, almost no bloom from firing; a white X hit marker and damage numbers on a hit |

The earlier RIVALS clip measured on 2026-10-20 (`reference/fp_rework/analysis/REF.md`) agrees: no camera bob, no
roll on turns, an 80 degree vertical field of view, a run pose in 0.10 to 0.27 s and out in 0.03 to 0.15 s.

## 3. What InkShot did before this build

| Part | Before (measured from the live code) |
|---|---|
| Field of view, look | setting + 30 = 112 degrees wide, 80 high; look x 1.5 (2026-11-05, already "match Rivals") |
| Eye | springs 40 rad/s sideways, 26 up and down, with velocity feed-forward. A landing from a jump dips the eye about 0.5 studs by itself |
| Lean | 1.5 degrees into a strafe, none into a turn (2026-11-05) |
| Head bob | 0.08 studs dip per step (3.3 steps a second at 26.4 studs/s), 0.04 sideways, 0.5 degrees of roll |
| Gun at the hip | the template's arms rig placed RIGIDLY: Root at (0.9, -1.3, -1.3) x 0.83 in camera space. AK muzzle at (+0.17, +0.15) screen heights from the crosshair |
| Gun while walking | only the template's bob: +/- 0.05 studs at 1.68 / 3.36 Hz **on its own clock** (0.400 rad per stud against the head bob's 0.393: the two drift a whole cycle apart every 33 s) |
| Gun: sway, inertia, landing, breathing, run pose | **none**. The 2026-10-11 walk polish built all of these for the hands-free ViewGun; the six guns lost them on 2026-11-03 when they moved onto the template rig (ViewGun now only shows the grenade and specials) |
| Fire, long guns | the template's one Shoot animation for all five: **0.188 studs back and 3 degrees up for one frame**, 0.267 s long. The AK, the shotgun, the sniper and the rocket launcher kick identically |
| Fire, pistol | its own Shoot: a 27 degree flip that eases back over 0.43 s |
| Draw | the template's Equip (0.5 s, the charging handle racked, a sound) on **every** draw, also each time the player leaves squid form |
| Sights | gun eases to the sights at 14 /s (about 0.2 s), field of view at 8 /s |
| Camera recoil | a pitch-only spring (22 rad/s): **shotgun 0.74 degrees, sniper 0.26 to 0.95, rocket 1.58; AK, burst rifle and pistol 0** |
| Crosshair | per-class kick and bloom already exist (CrosshairConfig); hit markers and damage numbers too |
| Squid in first person | no body, gun or arms on screen. The eye is 1.7 studs up on dry ground and 1.0 in ink, and the target switches the instant the state flips. Over a row of patches that is a flip at every gap: measured **0.26 to 0.51 studs of flutter** several times a second (`InputCamera/SquidEye.spec` prints it). The swim's wider view (up to 5.6 degrees) is also dropped and re-applied at every gap |

## 4. Side by side, and what changed

★ = built in this pass. Every ★ is behind a switch (CHANGES.md "Switches").

| # | Topic | RIVALS | InkShot before | Change |
|---|---|---|---|---|
| 1 | Running: the stride | gun and view step together | gun bob on a second clock | ★ the gun's stride runs on the eye's own stride clock: a U-shaped swing, 0.055 studs wide at the hip |
| 2 | Running: the carry | low carry across the body after 0.3 s, pumping at 1.6 Hz; out in 0.1 s | none | ★ after 0.28 s at a run (62 % of top speed) the gun drops into a low carry: grip to (0.5, -1.02, -1.3), turned 64 degrees left; pump 0.16 studs wide. In: 90 % in 0.24 s. Out: 90 % in 0.09 s (after a slow-down has lasted 0.1 s: the body's speed dips for single frames, found in the 2026-11-12 live pass). The arm blocks follow their hand points, so the left forearm shows under the gun. The pistol has its own, smaller carry |
| 3 | Running: the first shot | fire cancels the carry at once | - | ★ the frame the trigger goes down 35 % of the carry is left, a tenth of a second later nothing; a round holds the gun up for 0.45 s |
| 4 | Running: the camera | no head bob | 0.08 / 0.04 studs, 0.5 degrees | ★ head bob x 0.5 (a taste switch; see §6) |
| 5 | Sway on a turn | calm, about 0.15 s of lag in the 10-20 reference | none | ★ the gun trails a turn by at most 4.5 degrees and catches up at 15 /s |
| 6 | Inertia, landing | - | none on the rig | ★ the 10-11 layers back: velocity lag, strafe roll, a float on the way down and a dip on landing (stronger than 10-11: a hard landing now dips the gun under its rest spot) |
| 7 | Standing | almost still | frozen (the Idle animation is two identical keyframes) | ★ breathing: a slow figure eight, under 0.01 studs |
| 8 | Fire: the gun | slides back per round, stays back while held, home in 0.1 s | one small kick, the same for five guns | ★ a per-gun kick on a spring, on top of the template's Shoot: back / muzzle rise per round = AK 0.10 studs / 1.2 degrees, burst 0.12 / 1.4, pistol 0.06 / 2.0, shotgun 0.42 / 7.5, sniper 0.26 to 0.52 / 3.5 to 8 by charge, rocket 0.55 / 9. Random side turn and roll. Rifles ride back while the trigger is held; heavy guns bounce a little. 55 % in the sights |
| 9 | Recoil: the camera | 0.1 to 0.2 degrees of jitter, no climb | three guns only | ★ every gun: AK 0.32 degrees up + 0.12 to a random side, burst 0.36 + 0.10, pistol 0.55 + 0.16, shotgun 1.25 + 0.30, sniper 0.40 to 1.35 + 0.10, rocket 1.75 + 0.35. Peaks 40 to 75 ms after the shot, home by itself, **no climb** (a held AK settles 0.45 degrees up and returns). A field-of-view punch and shake on the shotgun, sniper and rocket. Same kick in both views |
| 10 | Squid across ink | (not in RIVALS) | the eye pops 0.7 studs at every gap | ★ out of the ink nothing moves for 0.1 s, then a slow rise (90 % in 0.66 s); into the ink a quick plunge with a 0.05 stud dip under. Over rows of patches the eye now moves 0.000 to 0.011 studs. The swim's wider view holds 0.3 s across a gap |
| 11 | Squid: back to the kid | - | the 0.5 s Equip and its sound replay on every exit | ★ quick draw: the gun the player went in with comes up from below in 0.2 s, no rack, no sound. A respawn or a gun swap still plays the Equip |
| 12 | Sights | 0.20 s in, 0.10 s out | about 0.2 s both ways | not changed (close already) |
| 13 | Crosshair | small bloom, X hit marker | per-class kick and bloom, hit markers | not changed |

Measured on the new code (specs, 240 Hz): at a steady run in the carry the gun moves at most 1.74 studs/s and turns
at most 44 degrees/s, with no step in either speed above 0.1 studs/s or 2.6 degrees/s between two samples (no jolt).
Going down into the carry peaks at 367 degrees/s. On screen (computed from the real rig): the AK's muzzle goes from
(+0.17, +0.15) screen heights at the hip to (-0.37, +0.22) in the carry.

## 5. What was reused from the 2026-10-20 first-person plan

`reference/fp_rework/PLAN.md` was never built (its arms became the template's on 2026-11-03). From it:

- **Reused**: the measured RIVALS numbers (REF.md, RIVALS_LOOK.md); "the gun carries the steps, not the camera";
  the RIVALS run pose "at full run speed after 0.35 s, no sprint" (the user's 10-20 revision: built as the carry,
  0.28 s); fire cancels the run pose at once; strafe lean 1.5 degrees and no turn roll (already live since 11-05).
- **Changed**: that plan said "camera recoil values unchanged (visible kick on the gun only)". The user now asked for
  recoil on all weapons, so every gun kicks the camera too.
- **Not built from it** (still open there): the slide's 20 degree cant on the gun and crosshair, slide-jump, mantle
  and wall-run, reloads that dip the gun down-right, the bigger RIVALS framing of the hip pose, full-screen sniper
  scope, the crosshair changes. Sprint and the grapple stay removed, as the user decided on 10-20.

## 6. Earlier picks this touches

| Pick | Date | What this build does |
|---|---|---|
| Head bob from the user's reference video | 10-10 | **Halved** (0.04 studs dip, 0.02 sideways, 0.25 degrees). RIVALS has none and the gun carries the steps now. Back to the old bob: `ViewFeelConfig.HeadBob.Scale = 1` or the attribute `HeadBob = false` |
| Gun points at the crosshair, hip and scoped | 11-05 | Kept at the hip and in the sights. While running WITHOUT firing or aiming the gun is carried across the body and does not point at the crosshair; the trigger brings it back. Off: attribute `Carry = false` |
| The template's camera recoil stays off because it climbed in first person only | 11-03 | Still off. The new kick lives in the shared camera, so first and third person shoot the same, and nothing accumulates |
| Faster first person: look x 1.5, 80 degrees, no turn roll | 11-05 | Untouched |
| Keep InkShot guns in the template arms; gloves; arm solver | 11-03, 11-10 | Untouched; the carry reuses the arm solver's hand points |
| Squid form stays first person, eye 1.7 / 1.0 | 11-03 | Kept as the targets; only how the eye moves between them changed |
| Reduce Motion is ignored game-wide | 10-12 | Kept. A separate in-game VIEW MOTION setting is prepared (§7) but its row is not built |
| Weapon balance sheet | 11-04 | BalanceConfig, WeaponConfig and the Balance Editor are untouched. Recoil numbers are in a new RecoilConfig. The camera's kick is real but small and self-recovering; spread, damage and fire rates are unchanged |

## 7. Recommended, not built

1. ★ **A SETTINGS row "VIEW MOTION: FULL / REDUCED"** for players who want less motion. The code already reads a
   `ViewMotion` setting (Reduced = 40 % of the stride, sway, landing, breathing and of every kick, in both views);
   only the row in SettingsConfig and the two settings layouts is missing. About eight scripts and four specs.
2. ★ **The weapons screen's TEST range** is its own client-only system (`LobbyController.Showroom.Range`: its own
   fire path `Showroom.TestFire`, its own camera in `Range.Body` and its own view gun). It does not go through
   `WeaponController.handleShot` or `FpsViewModel`, so it still has the old recoil (three guns) and none of the new
   gun motion. Players try guns there, so it should match: a hunk in `Range.Body` (`CameraEffects.addKick` with
   `Recoil.shot`) and the feel on its view gun.
3. ★ **Recoil knobs in the Balance Editor**: the per-gun numbers are plain data (RecoilConfig), easy to add to the
   sheet so the owner can tune them next to damage and spread.
4. **A real climb** (the aim stays up and the player pulls down): `RecoilConfig.Camera.Climb` exists and is 0.
   RIVALS has none. Turning it on changes time-to-kill, so it belongs with a balance pass.
5. **The slide**: RIVALS cants the gun and crosshair 20 degrees and the camera 4 during a slide. InkShot's slide only
   dips the camera.
6. **Reload motion per gun** (the template's Reload is one animation stretched to each gun's time) and a fire pose
   per gun class (the shotgun's pump after each shot). Seen in the 2026-11-12 on-screen pass: during the sniper's
   reload the template animation lifts the left hand block over the middle of the screen, covering the crosshair
   (`captures/play_05_arm_across_view.jpg`). Not from this build; this item would fix it.
7. **Damage feedback on the view** (a short flinch toward the hit) and a small landing nod of the camera.
8. **The first-person hip pose itself** is further from the crosshair than RIVALS' (muzzle at +0.17 / +0.15 screen
   heights against +0.055 / +0.047). Changing it changes how every gun looks: the owner's call.
