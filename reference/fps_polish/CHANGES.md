# First-person polish: what changed (2026-11-11)

The user: "Review the entire 1st person FPS system w/ camera movement and polish it ... inspiration of Roblox Rivals
... 1. the Running Animation 2. the shooting animation 3. Squid animation when moving around the different slats of
ink 4. Adding recoil to all the weapons. Add anything else that im missing."

Built in the WIP place (not published). The review, with the measurements of the clip and of the game before, is
`REVIEW.md`. A sibling session did the same four items for the 3RD PERSON view (`reference/tps_polish/`); the two
share one recoil model (`Shared.Weapons.Recoil`).

**Status (2026-11-12 12:50Z): built, specs green on the final code, checked on screen in first person in four
passes** (stills of every pose in Edit mode; a live duel at 03:40Z; a scripted live duel at 04:55Z with every gun,
the sights and a line of ink; a re-check at 05:15Z; the landing dip and the sway behind a turn at 12:35Z to 12:45Z).
Three things changed from looking at it: the pistol's carry sits lower, the squid eye no longer sinks after a form
change on bare floor, and the run carry no longer flickers when the body's speed dips for a frame. The 12:35Z pass
changed nothing; it found that the landing dip starts about 0.09 s after touchdown and is small after a normal jump
(item 6 under "Verified", with a recommendation). Not seen on screen: the inspect or a melee swing while moving
(specs only); a phone, a pad, two players. Not published. See "Verified" at the end.

## What a player gets (first person)

1. **Running.** The gun steps with the eye (one stride clock for both). After 0.28 s at a run it drops into a low
   carry across the body, muzzle to the left, the left forearm under it, and pumps with the stride. The trigger,
   aiming, a reload or an inspect bring it back up in about a tenth of a second, slowing down in about a fifth; the frame the trigger
   goes down the gun is already two thirds of the way up. The pistol has its own smaller carry. The camera's own
   head bob is halved.
2. **Shooting.** Every round punches the gun back and tips its muzzle up on a spring, by the gun's own numbers
   (a rifle rides back while the trigger is held; the shotgun and the rocket launcher shove and bounce), with a random
   side turn and roll, on top of the template's Shoot animation. Less of it in the sights.
3. **Squid form across patches of ink.** The eye no longer pops up and down at every gap: out of the ink it waits a
   tenth of a second, then rises slowly; into the ink it plunges quickly with a small dip. The swim's wider view
   holds across a gap. Back in kid form the gun comes up from below in 0.2 s instead of replaying the 0.5 s Equip.
4. **Recoil on every gun.** The view kicks up and a little to a random side and comes home by itself; nothing builds
   up, nobody has to pull down. Heavy guns add a field-of-view punch and shake. The kick is in the shared camera, so
   first and third person shoot the same.
5. **Also**: the gun trails a turn of the view, trails the body's velocity, rolls into a strafe, dips on a hard
   landing and breathes while standing (the 2026-10-11 walk polish, which the guns lost when they moved onto the
   template's arms on 2026-11-03).

## Numbers

Recoil (`Shared.Config.RecoilConfig`; camera = the peak of one round from rest):

| Gun | Camera up | Camera side | Home after | Gun back | Muzzle rise | Before (camera) |
|---|---|---|---|---|---|---|
| Ink AK | 0.32 deg | 0.12 deg | 0.25 s | 0.10 studs | 1.2 deg | 0 |
| Ink Burst Rifle | 0.36 | 0.10 | 0.23 s | 0.12 | 1.4 | 0 |
| Ink Pistol | 0.55 | 0.16 | 0.23 s | 0.06 | 2.0 | 0 |
| Ink Shotgun | 1.25 | 0.30 | 0.4 s | 0.42 | 7.5 | 0.74 deg |
| Ink Sniper (tap .. full charge) | 0.40 .. 1.35 | 0.10 | 0.4 s | 0.26 .. 0.52 | 3.5 .. 8 | 0.26 .. 0.95 deg |
| Ink RPG | 1.75 | 0.35 | 0.45 s | 0.55 | 9.0 | 1.58 deg |

A held Ink AK settles 0.45 degrees up (one round is 0.32) and is home half a second after the last round. On a
60 Hz screen 80 to 90 % of each gun kick shows (the peak falls between two frames).

Feel (`Shared.Config.ViewFeelConfig`): carry after 0.28 s above 62 % of the run's top speed, out once the speed has
stayed under 45 % for 0.1 s (`Carry.Grace`: the body's speed dips for a frame on seams and steps); into it
at 16 rad/s (90 % in 0.24 s), out at 42 rad/s (90 % in 0.09 s); 35 % left on the trigger frame; a round holds the
gun up 0.45 s. Carry spot: grip at (0.5, -1.02, -1.3) camera space at 80 degrees, turned 64 degrees left; the
pistol (0.68, -1.2, -1.3), 34 degrees (lowered on 2026-11-12 from (0.6, -1.0, -1.25): on screen its tank sat on the
crosshair's right bracket). Stride: 0.055 x 0.04 studs at the hip, 0.16 x 0.07 in the carry. Sway: at
most 4.5 degrees behind a turn, caught up at 15 /s. Quick draw: 20 rad/s (home in 0.2 s). Squid eye: hold 0.1 s,
rise 7 rad/s, dive 18 rad/s with damping 0.65 (the hold only after real ink, never after a form change on bare
floor); the swim's view held 0.3 s. Head bob x 0.5.

## Switches (all live, no restart)

| Switch | Where | Off gives |
|---|---|---|
| Everything about how the view moves | attribute `Enabled = false` on `Shared.Config.ViewFeelConfig` | the first-person gun, eye and head bob exactly as before |
| One part | attribute `Run`, `Carry`, `Fire`, `Sway`, `Inertia`, `Breath`, `Draw`, `SquidEye` or `HeadBob` = false on the same module | that part only |
| Recoil on every gun | attribute `Enabled = false` on `Shared.Config.RecoilConfig` | the old recoil: shotgun, sniper and rocket only, no gun kick |
| How strong | attribute `Strength` (number) on RecoilConfig, or `RecoilConfig.Strength` | 0 = none, 1 = as built, 2 = double |
| A real climb | `RecoilConfig.Camera.Climb` (0) | a share of each kick stays in the aim |
| Head bob size | `ViewFeelConfig.HeadBob.Scale` (0.5) | 1 = the 2026-10-10 bob |

`rollback.lua` MODE "Switch" sets the two `Enabled` attributes; MODE "On" clears them.

## Scripts (checksum = bytes / `(h*31 + byte) mod 2^32`)

New:

| Script | Bytes / checksum |
|---|---|
| ReplicatedStorage.Shared.Config.RecoilConfig | 6001 / 3225513171 |
| ReplicatedStorage.Shared.Weapons.Recoil | 6152 / 425915441 |
| ReplicatedStorage.Shared.Config.ViewFeelConfig | 7369 / 3048197035 (7111 / 3819029602 until 03:46Z, the pistol's carry; 7233 / 4077150061 until 05:13Z, the grace) |
| Controllers.CharacterVisualController.ViewFeel | 19617 / 604165972 (19054 / 2313370734 until 05:13Z, the grace) |
| Controllers.CharacterVisualController.ViewMotion | 1258 / 3132288944 |
| Controllers.WeaponController.ShotRecoil | 2672 / 27293682 |
| Tests.Weapons.Recoil.spec | 13481 / 3520032087 |
| Tests.InputCamera.ViewFeel.spec | 28745 / 1296434592 (26 cases; 27086 / 4065805203 with 25 until 05:14Z) |
| Tests.InputCamera.SquidEye.spec | 10081 / 710193931 (7 cases; 8975 / 3043667880 with 6 until 04:24Z) |

Edited (small dated hunks on the live sources, staged and checked piece by piece, compiled before each write):

| Script | Before | After (this build) | Hunks |
|---|---|---|---|
| CameraController.CameraEffects | 4016 / 4103778092 | 6747 / 967700885 | `addKick`, the side spring, the field-of-view punch |
| CameraController.FirstPerson | 15480 / 3274123304 | 20831 / 3102776287 (20551 / 220274304 until the 04:24Z fix) | `stepHeight`, `swimKick`, the head bob's scale |
| CameraController | 54515 / 3231574525 | 56915 / 655968798 | `AddRecoilKick`, `RecoilYaw` for both views, the swim view's hold, the punch, debug fields |
| CharacterVisualController.FpsViewModel | 47052 / 4291344517 | 56173 / 3644962339 | ViewFeel in `Step`, `OnShot(kick)`, `_carryArms`, `MarkQuickDraw`, the quick draw |
| CharacterVisualController | 88267 / 498639834 | 89865 / 3244831532 | the feel's inputs, the squid mark, the kick to `OnShot` |
| WeaponController | 106259 / 2154648857 | 107306 / 1469378710 | `handleShot`: one kick for the gun, the puppet, the camera; `LocalRecoil` |
| Tests.InputCamera.FpsViewModel.spec | 35374 / 4294754323 | 35937 / 2919592231 | two pinned lines; its base input runs with the view-motion factor 0 |
| Tests.InputCamera.FirstPerson.spec | 23899 / 721546516 | 24166 / 1967538002 | the head bob case x the scale |

The third-person session then added its own hunks on top of two of them (its record: `reference/tps_polish/`):
**CameraController is now 57672 / 2887009298 and WeaponController 108598 / 3706521830** in the place (read at
05:41Z). WeaponController was 108057 / 3522407102 with the third-person hunks until 05:39Z, when the weapon-inspect
session added one hunk in `setInspectCamera` (the Showcase inspect's field-of-view kick x the first-person blend);
this build's lines in it are untouched (each still there exactly once). A whole-file restore of those two would
throw the others' work away: use the hunk files in `rollback/` for them.

**2026-11-12 morning, the weapon-inspect session on top again** (its record: `reference/weapon_inspect/build/`):
CameraController 59167 / 1896546650 (`GetCloseUpRoom`), WeaponController 109505 / 4123847596 (`stepInspectThird`),
and now also **FpsViewModel 58989 / 2739291031** (12:27Z: the Showcase inspect's own wall pull in `_stepShow`,
`_showPull`, three new functions before `armFrame`; switch: attribute `ShowWallPull = "Hip"` on the module). `Step`
outside `_stepShow` and every ViewFeel line are as this build left them. Checked read-only at 12:50Z
(`tools/hunk_probe.lua`: each hunk's new text looked up by length and checksum): all 19 hunks of
`rollback/FpsViewModel.lua`, the 4 of `rollback/WeaponController.lua` and the 8 of `rollback/CameraController.lua`
are in the live scripts exactly once, so the three hunk rollbacks still apply. (`code/FpsViewModel.hunks.json` is the
first push's record and misses the later `feelInput.Pose` line; the rollback files are derived from `pull/` and
`code/` and have it.)

**2026-11-12 about 22:10Z, the audit clean-up batch on top** (session "Audit fixes: shared + client gameplay", each
edit OK'd by the weapon-inspect session; its record and rollback: `reference/audit_cleanup/audit-gameplay/`):
CameraController 59776 / 321486699 (a pose that is not finite is never written to the camera; the rig and the eye
restart), WeaponController 109625 / 3502172708 (`current:Predict(math.min(dt, 0.1))`) and, new on this list,
**CharacterVisualController 90078 / 2463583659** (`onRenderStep`'s dt clamped to 0.1 after the frozen return;
`aims[id]` cleared on unbind). The feel does not change at normal frame rates: ViewFeel already clamps its own dt to
0.1, so the clamps only matter after a hitch longer than that. Checked read-only at 22:12Z with the regenerated
`tools/hunk_probe.lua` (every script this build edited or added): all 54 hunks are in the eight edited scripts
exactly once (CameraEffects 7, FirstPerson 6, CameraController 8, FpsViewModel 19, CharacterVisualController 6,
WeaponController 4, FpsViewModel.spec 3, FirstPerson.spec 1); CameraEffects, FirstPerson and the two specs are
byte-exact as this build left them, the nine new scripts too, and the 8 before copies are in
`ServerStorage.FpsPolish_Rollback`. Four scripts now carry other sessions' hunks: CameraController,
WeaponController, FpsViewModel, CharacterVisualController.

Before copies: `ServerStorage.FpsPolish_Rollback` (8, Source only, with Path / Bytes / Checksum attributes). Local:
`pull/` (the live sources as pulled, checksum-exact), `code/` (after), `specs/`, `push/` (the pieces as sent).

## How it works

| Piece | Where | What |
|---|---|---|
| The kick's numbers | `Shared.Config.RecoilConfig` | per gun: camera pitch / side / spring, punch, shake; gun back / rise / side / roll / spring; `Strength` 0..1 for the body |
| One round's kick | `Shared.Weapons.Recoil.shot(profile, ctx)` | radians and studs; seeded side kicks; x 0.7 (camera) and x 0.55 (gun) in the sights; x the VIEW MOTION factor |
| The fire path | `WeaponController.handleShot` -> `ShotRecoil.kick` | once per local round: `PlayAction(id, "Fire", { Recoil = kick })`, `ShotRecoil.camera`, `LocalRecoil:Fire(kick)`; a gun without a profile keeps `AddRecoil(Definition.Recoil)` |
| The camera | `CameraEffects.addKick` / `stepRecoil` | the kick is given by its PEAK; a critically damped spring per gun; side spring; the punch; `followInput.RecoilYaw` for the follow rig, `yaw - recoil.Yaw` for first person |
| The gun | `CharacterVisualController.ViewFeel` (pure) | one `step` per frame gives the Grip's move and the rig's turn about the Grip; `shot`, `draw`, `impulse` |
| On the rig | `FpsViewModel.Step` | `root = camera * (position + grip + Offset) * Turn * -grip`; `_carryArms` moves the two arm joints' C0 by the carry's weight (the inspect's hand points and shoulders) and `_placeArms` puts them back |
| The squid eye | `FirstPerson.stepHeight` / `swimKick` | the eye's height above the feet on its own spring while squid form stays squid form; the kid is untouched |
| The setting | `CharacterVisualController.ViewMotion` | reads `ViewMotion` ("Reduced" = 0.4) through SettingsController when that setting exists; 1 until then |

## Specs

| Filter | Result (Edit mode, 2026-11-12 ~01:30Z) | On the final code (Weapons/ 04:25Z; InputCamera/ 05:14Z, after the last push) |
|---|---|---|
| Weapons/Recoil (new) | 15 / 0 | 15 / 0 |
| InputCamera/ViewFeel (new) | 24 / 0 | 26 / 0 |
| InputCamera/SquidEye (new) | 6 / 0 | 7 / 0 |
| InputCamera/ | 282 / 0 | 285 / 0 |
| Weapons/ | 362 / 0, 10 skipped | 362 / 0, 10 skipped |
| Characters/, Movement/, Avatars/, Lobby/LobbyCamera, Lobby/TestRange, Lobby/Showroom | green in the third-person session's run on top of these edits (253 / 0 / 1, 128 / 0 / 1, 74 / 0 / 1, 15, 22, 63) | Characters/ 258 / 0 / 1 and Avatars/ 74 / 0 / 1 in its 03:05Z run |

The specs print the measured numbers (`[Recoil]`, `[ViewFeel]`, `[SquidEye]` lines in the Studio output), e.g.
"patches 0.15 s, gaps 0.075 s: the eye moved 0.43 studs before, 0.000 now" and "carry at a run: moves up to 1.74
studs/s (step 0.098), turns up to 44.4 deg/s (step 2.60)".

## Rollback

- Instant: `rollback.lua` MODE "Switch" (or set the two `Enabled` attributes by hand).
- The scripts: `rollback.lua` MODE "Scripts" (DRY = true first). It restores an edited script from its before copy
  only while that script is still exactly what this build left, and removes the new modules only when every edited
  script is back. For a script someone has edited since (as of 2026-11-12 22:12Z: CameraController,
  WeaponController, FpsViewModel and CharacterVisualController), paste `rollback/<Name>.lua`: it takes this build's
  hunks out by text and keeps theirs (every hunk looked up in the live scripts at 22:12Z, see "Scripts"; the
  rollback files themselves have not been run).

## Verified

**By specs and by stepping the real rigs in Edit mode** (2026-11-12 01:10Z to 01:32Z):

- the suites above;
- the integrated code on the real AutoBlaster / Blaster rigs, every frame through `FpsViewModel.Step`: the carry's
  place on screen (AK muzzle from (+0.17, +0.15) screen heights at the hip to (-0.37 .. -0.44, +0.17 .. +0.22) in the
  carry, grip at (+0.17 .. +0.22, +0.50), the left arm's front end at (-0.23, +0.36), both arm blocks pointing back at
  shoulders below and behind the lens), the trigger frame (0.295 of the carry left), a kick per gun, the quick draw
  (no Equip, home in 0.33 s), the arm joints back on the rig's own C0 afterwards;
- everything pushed survived the 01:33Z Studio restart (17 scripts re-checked by checksum at 01:36Z).

**On screen, first person** (2026-11-12, three Studio slots between 03:20Z and 05:16Z; pictures in `captures/`,
the drivers in `tools/preview_edit.lua` and `tools/live2/`):

1. *Stills in Edit mode* (the real `FpsViewModel` stepped to a moment, the real gun models, the arms in the Idle
   keyframes' pose; `edit_*.jpg`): the hip hold; the AK's carry at two points of the stride (the gun across the lower
   middle, muzzle left, its top just under the crosshair line); the trigger frame (the gun already near the hip);
   the kicks three frames after a round (AK 0.076 studs back / 0.9 degrees, shotgun 0.367 / 6.6, rocket launcher
   0.459 / 7.5: small, heavy, heavier); the quick draw's third frame; the pistol's hip hold and carry.
2. *A live duel in first person* (`play_*.jpg`; Starter Arena 1v1, the bot frozen with the admin bar's
   `freezebots on` in that playtest only; 15 fps while Studio was not the front app, 60 fps in front):
   - **Run carry** (sniper, 26 studs/s): at the hip until 0.24 s, 39 degrees at 0.37 s, 59 at 0.50 s, then steady at
     64 degrees left / 6 down, the grip swinging 0.69 .. 0.88 studs sideways with the stride. A second run showed
     the same on the way in.
   - **Recoil, whole chain** (`handleShot` -> `ShotRecoil` -> the camera spring and `OnShot`): the sniper at full
     charge kicked the view 1.23 degrees up (peak seen at 15 fps; 1.35 by design), 0.06 to the side, +1.8 field of
     view, the gun 0.67 studs back from its charge pose and 5.5 degrees up; the view was within 0.02 degrees of home
     0.4 s later and ended at exactly 0 (no climb). The pistol: 0.46 degrees up (0.55 by design), home in 0.2 s.
   - **Quick draw** out of squid form: the gun is 0.76 studs low and 31 degrees down 0.10 s after the form change
     and home at 0.34 to 0.39 s; no Equip replay.
   - **Squid eye**: on bare floor 563 frames with no profile flip and the eye at 1.700 (frame steps 0.0000 once
     settled); into an ink patch the eye plunges to 1.00; out of it, it is at 1.03 after 0.1 s, 1.28 after 0.3 s,
     1.49, 1.60, 1.66 and 1.70 after about 1.2 s (a slow, even rise, no pop); the swim's +2 degrees of view fades
     over the same time.
3. *A numeric check after it* (Edit mode, the rig stepped through hip -> carry -> trigger for the AK, the sniper
   and the pistol): no point of an arm block comes nearer the crosshair than 0.29 screen half-heights during this
   build's moves (0.31 at the hip).

4. *A second live duel, scripted* (04:55Z to 05:06Z, 60 fps, `tools/live2/`, `play2_*.jpg`; the bot frozen in the
   lobby before the duel formed, `pausetimer on`, `god me on`, the guns swapped with the admin `weapon` command):

   | Gun | Rounds | Camera up (peak / mean while held) | Side | View punch / shake | Gun back / rise | Home after the last round | Ends at |
   |---|---|---|---|---|---|---|---|
   | Ink AK, 1 s held | 11 | 0.48 / 0.35 deg | 0.14 | 0 / 0 | 0.11 studs / 1.2 deg | 0.22 s | 0.000 |
   | Ink Burst Rifle, 1 s held | 9 (3 bursts) | 0.60 / 0.24 | 0.14 | 0 / 0 | 0.14 / 1.5 | 0.23 s | 0.000 |
   | Ink Shotgun, 3 shots | 3 | 1.26 | 0.22 | +1.40 / 0.08 | 0.41 / 5.9 | home between shots | 0.000 |
   | Ink RPG, 1 rocket | 1 | 1.74 | 0.30 | +2.20 / 0.41 | 0.54 / 7.3 | 0.35 s | 0.000 |
   | Ink AK in the sights, 1 s held | 11 | 0.32 / 0.25 | 0.11 | 0 / 0 | 0.06 / 0.6 | 0.20 s | 0.000 |

   Every number is the designed one within what a 60 Hz sample can show (AK 0.32 a round and 0.45 held, shotgun
   1.25, rocket 1.75; x 0.7 on the camera and x 0.55 on the gun in the sights). The burst rifle comes home between
   bursts. The sights: field of view 79.7 -> 65.4, the rig from (0.75, -1.12, -0.90) to (-0.21, -0.90, -2.00).
   - **The squid fix**: kid -> squid on bare floor, twice: the eye 1.700 .. 1.700 from the first squid frame.
   - **A dotted line of ink** (5 AK taps at the feet while running, then swum back and forth four times): the camera
     profile changed 22 times in 6.2 s, with gaps of one or two frames between patches. Replaying that recorded
     sequence through the old path (`tools/gap_sim.py`), the eye would have bobbed 0.13 to 0.21 studs inside each
     swim (0.52 to 0.64 studs of travel); now it moves 0.05 to 0.07 (0.07 to 0.09 of travel): it stays at the swim
     height across the gaps and rises only after really leaving the ink (1.11, 1.45, 1.61, 1.67, 1.70 over a second).
   - **The pistol's lowered carry** in a match: 34 degrees left at the new spot, its tank just under the crosshair
     line (`play2_06_pistol_carry_lowered.jpg`).
   - Not run in this pass: the landing dip and the fast turn (block H): the time went into the bug below. Run on
     the morning of 2026-11-12: item 6.

**A second bug of this build found by that pass, fixed at 05:13Z:** at a full run the gun kept dropping out of
the carry and coming back, the pistol almost constantly, the long guns once every second or two. Cause: the feel
reads the body's speed from the character root's `AssemblyLinearVelocity`, and that dips for ONE frame now and then
while the run goes on (26 -> 7 studs/s for a frame, three times in a 1.6 s straight run on open floor); each dip
reset the run's timer, so the gun left the carry (0.09 s), waited the 0.28 s delay and came down again: half a
second of flicker per dip. Fix: a slow-down only ends the run once it has lasted `Carry.Grace` (0.1 s); the
trigger, the sights, a reload and an inspect still bring the gun up at once. A simulation of the carry's logic and
the new spec case: 36 dips of 1 to 3 frames drop the carry to 0 without the grace and never under 1.000 with it.
Pushed from `stage4/`: `ViewFeel` 19054 / 2313370734 -> 19617 / 604165972, `ViewFeelConfig` 7233 / 4077150061 ->
7369 / 3048197035, `ViewFeel.spec` 27086 / 4065805203 -> 28745 / 1296434592 (26 cases).

5. *The re-check in a match* (05:15Z, `tools/live2/R_recheck.lua`; straight runs on open floor, the root's velocity
   dips counted next to the carry's drops): the AK went into the carry at 0.38 to 0.41 s and held 64 degrees; the
   pistol at 0.41 to 0.43 s and held 34. Two single-frame dips to 0 studs/s happened (one with each gun) and
   neither dropped the carry. The one drop was a real stop (the body ran into a wall and stood at 0). After the run
   stops the gun is back at the hip 0.25 to 0.27 s later (0.47 s once): the body's own slow-down, the 0.1 s grace and
   the 0.09 s move.

6. *The landing dip and the sway behind a turn* (2026-11-12, one playtest 12:34Z to 12:45Z, first person, the
   sniper on the AutoBlaster rig, the bot frozen in the lobby, `pausetimer on`, `god me on`;
   `tools/live2/H2_land_sway.lua`, the raw lines in `captures/live3/`, no pictures: nothing in it holds still).
   Every render frame was recorded: the step's dt, the root's velocity as the feel reads it, the mover's ground
   flag, the camera, the field of view and the rig's place in camera space. `FpsViewModel.Step` puts the rig at
   `Camera * CFrame.new(P + G + Offset) * Turn * CFrame.new(-G)`, so the rig's turn in camera space IS the feel's
   Turn and the point G of its pivot frame sits at P + G + Offset. The same frames were then run through the real
   `ViewFeel` module (in the block) and through a port of its inertia layer (`tools/land_check.py`). Three runs of
   the block: two with Studio in the background (the render step at about 16 a second, Heartbeat still 60; the
   first run wrote every pose four times, so only its measured values count) and one with Studio in front (about
   58 a second; in front 12:43:16Z to 12:44:35Z, after 20 minutes without a key or mouse input).

   A standing jump (0.65 s in the air; the body leaves at 33 studs/s and lands at about 30 as the feel reads it):

   | Run | Way up | Way down | After touchdown | Landing kick |
   |---|---|---|---|---|
   | In front, 58 fps, as shipped | the gun sinks 0.073 studs, muzzle 2.4 deg down | floats 0.062 up, muzzle 2.6 deg up | through the hip line at 0.14 s, lowest 0.033 under the hip at 0.26 s (0.024 of it the landing, the rest the breathing drift), muzzle 0.59 deg down at 0.29 s, within 0.005 of the hip at 0.49 s | 0.69 studs/s, 86 ms (5 frames) after the mover's touchdown |
   | Background, 16 fps, as shipped | 0.067 | 0.062 | lowest 0.038 at 0.20 s, muzzle 0.79 deg | 0.71, 2 frames after |
   | Background, 16 fps, breathing off | 0.054 | 0.077 | lowest 0.045 at 0.20 s, muzzle 1.01 deg, within 0.005 at 0.40 s | 0.92, 2 frames after |

   Against the module for the same frames: the rig's pitch is the module's to 0.01 degrees (largest gap 0.007 in
   front, 0.008 and 0.005 in the background). What is left of the height once the module's inertia is taken away is
   the breathing drift (a slow 0.012 studs peak to peak) and, with the breathing off, the hip's own field-of-view
   shift (the view widens 79.7 -> 80.4 degrees in the air and FovMatch moves the rig 0.011 studs to keep its size on
   screen). Nothing is unexplained.

   Turns of the view while standing (in front, 58 fps; the scripted look is scaled x 1.5 by the camera's look scale,
   so the turns are as measured, not as asked):

   | Turn | Gun behind at most | Shift | Roll | Under 0.2 deg after the turn ends | Largest gap to the module |
   |---|---|---|---|---|---|
   | Flick left, 77 deg in 0.15 s (as shipped) | 4.50 deg (the limit) | 0.031 studs right | 1.1 deg | 0.22 s | 0.000 deg |
   | Flick right, 84 deg in 0.15 s | 4.51 | 0.031 left | 1.13 | 0.21 s | 0.011 (the jump before it overlapped) |
   | Steady left, 107 deg in 0.50 s | 4.50 | 0.031 right | 1.12 | 0.20 s | 0.000 |
   | Slow right, 52 deg in 0.99 s | 3.0 to 3.2 (3.52 at most) | 0.025 left | 0.88 | 0.18 s | 0.000 |
   | Flick down, 30 deg in 0.12 s | 4.50 (the gun stays up) | 0.031 up | 0 | 0.22 s | 0.000 |
   | Background, 16 fps: flick left 68 deg, right 86 deg, steady 115 deg | 4.50 each | 0.031 | 1.1 | 0.26 / 0.27 / 0.35 s | 0.000 |
   | Background, 16 fps: slow right 52 deg in 1.0 s | 2.0 (2.28 on one long frame) | 0.014 | 0.5 | 0.20 s | (first run: no replay) |

   The numbers are the designed ones: at most 4.5 degrees behind, caught up at 15 /s (4.5 -> 0.2 in 0.21 s), 0.4
   studs of slide per radian (0.0314 at the limit), 0.25 degrees of roll per degree. The gun trails the turn (view
   left: the gun points right of the view and slides right; view down: the gun stays up).

   What the pass says about the feel (nothing was changed):
   - **A normal jump's landing is a soft settle, not a thump.** The gun drops 0.095 studs and 3.2 degrees from its
     float within 0.26 s of touchdown and is home at 0.5 s. That is the design (the kick is for hard landings:
     over 20 studs/s, and a normal jump lands at about 30; the eye's own spring already dips the view half a stud on
     a landing). The kick comes 86 ms after touchdown because the feel takes "on the ground" from the puppet
     animator, which waits for the smoothed fall speed to settle (`PuppetAnimator.updateAirGround`,
     `GroundedSettleVy`). Replaying the recorded jump through the module shows the late kick is not a loss: the
     same kick ON the touchdown frame only cancels the float (0.009 under the hip instead of 0.024). If a firmer dip
     is wanted it is one number: `ViewFeelConfig.Inertia.LandFrom` 20 -> 12 gives 0.044 studs and 0.9 degrees under
     the hip at 0.23 s for the same jump (taste, not changed).
   - **The trail behind a SLOW turn depends on the frame rate**: about 3.1 degrees at 58 fps and 2.0 at 16 for the
     same 53 degrees a second (2.7 at 30 fps by the same formula). Flicks reach the limit at any frame rate. Cause:
     the feel takes the frame's whole turn off first and decays it afterwards. An exact form is a small change
     (not made).
   - **The root's vertical speed is uneven round a touchdown** as the feel reads it: the two frames after the
     mover's touchdown still read 20.6 and 29.6 studs/s down, and one reading in the air was far off in the first
     background run. The landing's fall speed is a maximum, so the kick does not change; same family as the run
     carry's speed dips.
   - **Studio stalled three times during the playtest** (single render frames of 1.4 s and 1.5 s in front, one of
     9.2 s in the background; no error in the log). They cost the breathing-off jump at 58 fps and the last two
     turns of the second background run. Cause not established (other sessions were reading scripts through the
     same Studio, and this Mac has 8 GB); nothing points at the game. Later that morning the audit build's lead
     reported swap at 9.6 of 10.2 GB and a Studio restart planned for about 13:20Z: memory pressure is the likely
     cause (not measured by this session).

**Changed from looking:** the pistol's carry was too high (its tank on the crosshair's right bracket, seen in the
still and in the match, `play_04_pistol_carry_before_tweak.jpg`): grip (0.6, -1.0, -1.25) -> (0.68, -1.2, -1.3),
`edit_11_carry_pistol_after.jpg`; seen in a match in the second duel (`play2_06_pistol_carry_lowered.jpg`).

**A bug of this build found in the live numbers, fixed at 04:24Z:** turning into a squid on BARE floor sank the
eye from the dry squid's 1.70 to about 1.04 within 0.2 s and took a second to bring it back (seen twice: 1.07 at
0.3 s, 1.04 at 0.2 s). Cause: `FirstPerson.stepHeight` started the 0.1 s surface hold at every form change, as if
the squid had just left the ink, so the eye plunged toward the swim height first. A simulation with the game's
springs gives the same curve (lowest 1.031 at 0.18 s) and 1.700 throughout with the fix: the hold only runs after
real ink (`state.Surface` starts at `math.huge` unless the first squid frame is Submerged). Pushed from `stage3/`:
`CameraController.FirstPerson` 20551 / 220274304 -> 20831 / 3102776287 and a seventh case in
`InputCamera/SquidEye.spec` (8975 / 3043667880 -> 10081 / 710193931; it prints "a kid turning into a squid on bare
floor: the eye 1.700 .. 1.700"). Watched in the second duel (item 4): 1.700 from the first squid frame, twice.

**Seen, not from this build:** while the sniper reloaded, the template's Reload animation put the left hand block
over the middle of the screen (`play_05_arm_across_view.jpg`; AutoBlaster Reload: Body 32 degrees up / 25 rolled,
LeftArm to (0.59, -0.82, 0.37 | 50 degrees), 1.5 s stretched to the reload). It was like that before this build
(the template's arms since 2026-11-03). Recommended follow-up: per-gun reload motion (REVIEW.md, not built).

**Still NOT seen on screen:**

- the inspect (V) or a melee swing while moving (specs only);
- a hard landing (a fall from a height: the capped kick), the strafe roll and the velocity lag while running (the
  12:35Z pass jumped on the spot; the layer they belong to matched the module in that pass);
- the breathing-off jump at 58 fps (Studio stalled during it; the as-shipped jump at 58 fps and both jumps at
  16 fps are in).

The landing dip and the sway behind a turn were owed until the morning of 2026-11-12 (the Mac's screen was locked
from about 05:41Z); they are item 6 above.

**Spec runs:** nothing owed. On the final code: `InputCamera/` 285 / 0 and `InputCamera/ViewFeel` 26 / 0 (05:14Z,
after the last push), `Weapons/` 362 / 0 with 10 skipped and `InputCamera/SquidEye` 7 / 0 (04:25Z; nothing they
cover changed since), `Weapons/Recoil` 15 / 0 (03:52Z). All 17 scripts of this build were re-checked by checksum in
the place at 05:16Z (no stray attributes, no preview parts left in the workspace, Studio in Edit mode).
On the morning of 2026-11-12 the weapon-inspect session ran, on top of its own pushes: `InputCamera/` 290 / 0 and
`Weapons/Inspect` 75 / 0 (12:27Z, after its FpsViewModel fix), `Weapons/` 365 / 0 with 10 skipped (12:11Z). This
session ran no specs that morning (it changed no script) and re-read its scripts by checksum at 12:20Z and 12:33Z:
all as left, apart from the three with other sessions' hunks on top ("Scripts").

**Left as found / not as found:**

- The test account had CAMERA VIEW saved as third person (`CameraView` Third, `MatchView` Third). The check set
  `MatchView` to First through the camera's DevBridge; the playtest was stopped from Studio (not by this session)
  before it was put back. The third-person session found it on First at the start of its 04:03Z playtest and ended
  with `MatchView` = Third (read back). This session's later playtests (04:55Z, 05:15Z) read the saved value in
  the lobby and put it back before stopping (Third, read back both times), so the saved pick is as it was found.
- The 12:34Z playtest on 2026-11-12 found `CameraView` Third / `MatchView` Third, set `MatchView` to First for the
  check and put it back before stopping (Third, read back). The breathing switch it used (attribute `Breath = false`
  on ViewFeelConfig) was set in that playtest's client only and cleared there; the place has no attribute on the
  two config modules. Play ran 12:34:20Z to 12:44:55Z under the playtest lock and, for that time, the audit build's
  `reference/audit_cleanup/.studio_lock`; both removed at 12:45:13Z, Studio in Edit mode.
- `SettingsController:GetValue("ViewMotion")` raises "unknown setting" until the SETTINGS row exists;
  `ViewMotion.scale()` catches it twice a second and uses 1 (as designed, noted here because it is an error path).

**Not checked at all:** a phone or a pad; two players; the weapons screen's TEST range (its own fire path and view
gun: it still has the old recoil, see REVIEW.md section 7); the published game.
