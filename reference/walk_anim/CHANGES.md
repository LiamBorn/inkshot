# Walk / run animation + gun inspect polish (2026-10-11)

## The request

> Fix the walking/running animation when a user is in 1st & 3rd person, add an extra animation for a player making
> the gun look more smoothly when a user is walking/running.
> 1. Also fix the inspect feature for the gun, make it so that when a user clicks "Inspect" when a person is looking
> at there gun it'll look more natural when inspecting.

The recording is `ref.mov`: a copy of the user's Desktop recording, 12.7 s, 2922×1836, in first person. Frames are in
`sheet_*.jpg` and `frames/`. The gun tracker is `track.py`.

## What the recording showed

- **Walking in first person.** The gun hardly moved on screen: ±5 px out of 960 (`track.py` on `frames/walk1`, `walk2`).
  The gun followed the camera rigidly. Its own bob was 0.05 studs, on a separate clock out of step with the head bob.
  - The gun's dip had a hard corner (`-|cos|`), and so did the head bob (`-|sin|`), three times a second at a run.
- **Inspect in first person (8.1–9.4 s).**
  - The old keys turned the gun about the palm and rolled it a full 360°.
  - After the flip, the stock swung to under a stud from the eye. The gun filled the lower-left screen, seen from
    behind.
  - The swing back passed through a flat, side-on gun (9.3 s).
- **Third person** (Edit-mode measurement, the user's avatar, `code/new/measure_hold.lua`):
  - The carried gun rode the run's arm swing (`0.5 + 0.3 × swing`). Its muzzle flapped between −31° and −3° every
    stride.
  - The free arm swung out to shoulder height.

## What changed

### First person: the gun's walk / run feel (`CharacterVisualController.ViewGun`, `CameraConfig.FirstPerson.Gun`)

| Layer | What it does |
|---|---|
| Stride bob | Runs on the camera's own head-bob clock (`CameraController:GetFirstPersonStride()`), trailing it by `BobLag` 30°. A smooth U path: side to side once per two steps, lowest crossing the middle. It adds a little muzzle dip, yaw and roll (`BobAmount` 0.075 / 0.05 studs, `BobAngles` 1.5 / 1.5 / 2.5°). It keeps 15 % while aiming down sights. |
| Run carry | Above 55 % of top speed on the ground, the gun tucks lower, in and canted (`Run`). Firing, holding aim (`Kid.AimBlend`) or ADS bring it back up in about 0.1 s. |
| Inertia | An under-damped spring (ω 11, ζ 0.5) toward a lag behind the body's velocity in camera space. It eases back as you set off and swings past when you stop. It drifts against a strafe and rolls 4° into it. It sinks while you rise and floats while you fall. A landing faster than 20 studs/s kicks it down. |
| Look sway | While the gun trails a turn (unchanged, max 6°), it also slides toward the side it lags on (`LookShift`). |
| Breathing | Standing still, the gun drifts on a slow figure eight (0.22 Hz). |

- Head bob (`CameraController.FirstPerson.stepFeel`): the dip is now `s²`, not `|s|`, so it's round at the top.
  Nothing else changed.
- `CharacterVisualController.onCameraRendered` now passes Velocity, Stride, Aiming (`Kid.AimBlend`) and Center
  (`Puppet:GetGunCenter()`).
- Grounded now comes from the animator's `Kid.Grounded`. The old `|vy| < 4` test was also true at the top of every
  jump.

### First person: a natural inspect (`InspectMotion.ViewKeys`, `ViewGun`)

- ViewGun turns the inspect about the gun's middle: the box centre from `Puppet:GetGunCenter()`.
  - `View.Position` is where that middle goes; `View.Rotation` is the turn about it.
  - The middle stays about 2.6 studs from the eye, and the stock at least 1.5.
- The new keys sit on the same beats (`InspectConfig.Beats`), with the same monotone cubic curves:
  1. The gun comes up to the middle: barrel at about 10 o'clock, its **left side** canted toward the eye.
  2. A slow drift: the barrel keeps rising.
  3. The gun is turned round in the hands, about 150° in 0.30 s, through the barrel pointing ahead.
  4. Barrel at about 2 o'clock, its **right side** canted toward the eye.
  5. A slow drift, then back to the bottom right while the wrist unwinds. There's no full spin.
- Some channel keeps moving through every key, so the gun never stops dead.
- The third-person inspect keys are unchanged.

### Third person: the run (`KidPoser`, `AvatarRig`, `AvatarKid`, `Puppet`, `PuppetAnimator`, `CharacterVisualConfig.Kid`)

- **The carry no longer follows the arm swing.**
  - It rides the chest with a small dip per step (`CarryBob`), now ±1.7° instead of ±14°.
  - The free hand's angles move toward the gun (`CarrySupport`, `CarrySupportPose`).
- **Two-handed hold on the move, on any avatar.**
  - `AvatarRig.armChain` / `reachArm`: a two-bone reach on the solved pose.
    - The weight blends with no pop: the goal and the bend plane move together.
    - It lets go of targets more than 1.3 arm lengths away, so an arm never points stiffly.
  - Puppet, after `avatar:Solve`:
    - **carry** (`KidPoser.carryWeight`: moving, grounded, not aiming): the gun's grip goes to `AvatarKid.CarryAnchor`.
      That's the gun across the chest, muzzle forward-left, scaled to the torso
      (`Kid.CarryAnchor` = Side 0, Height −0.15, Front 0.45, Yaw 48°, Pitch 5°). The right arm reaches the hand onto it.
    - **support** (`KidPoser.supportWeight`: the carry, or aiming): the left hand reaches the gun's handguard.
      - The point comes from the Grip's `Support` attachment if the model has one.
      - Otherwise `Kid.Support.Points[id]` (the pistol has one).
      - Otherwise from the muzzle: 0.32 of the way, low under the barrel.
      - The grenade gets none.
  - Both let go for a throw, the special, the dodge roll, an emote and the gun inspect (`Kid.InspectWeight`, new,
    set by PuppetAnimator). They also let go when the controller turns the gun (`Puppet.GunOffsetHeld`, set by the
    showroom's `SetWeaponOffset`).
  - Standing still keeps the old one-handed hip carry.
- Why across the chest: the user's avatar has a 2-stud-wide torso and 1.77-stud arms. A scan of carry spots
  (`code/new`, Edit-mode maths) found nothing lower or straighter that lets the left hand reach the handguard.
- Measured on the user's avatar:

| Situation | Before | After |
|---|---|---|
| Run, muzzle pitch over a stride | −31° .. −3° | −4.5° .. −3.9° |
| Run, left hand to the handguard | about 2.2 studs off | 0.00 |
| Run, right hand to the carry anchor | (none) | 0.00 |
| Walk (10 studs/s), both hands | (none) | both 0.00 |

- The same holds for all six guns. Aiming (firing) on this avatar can't reach the handguard, so the left hand keeps
  the old aim-pose angles there.

## Specs

| Spec | Result |
|---|---|
| `Characters/ViewGun` (rewritten: the new layers, the U's smoothness, the run carry, inertia, landing, the centre-pivot inspect) | 11/0 |
| `Characters/InspectMotion` (first-person tests rewritten for the new keys) | 23/0 |
| `Characters/TwoHandedHold` (new: reachArm, the hold weights, a Mannequin puppet running with three guns) | 8/0 |
| Characters 182/0/1, Avatars 42/0/1, InputCamera 113/0, ShowroomRoom 39/0 | run on the drafts before the push |

Full suite after the push: **4395 passed, 7 failed, 92 skipped** (81 s). All 7 failures are known and unrelated:
- 6 lobby / UiFx tween-timing specs that fail whenever Studio isn't drawing: `Lobby/LobbyDrips`,
  `Lobby/LobbySpawnShine` ×2, `UIKit/UiFx` Button ×2, `UIKit/UiFxOoze`. RenderStepped gave 0 frames during the run.
- `Maps/TidewaterPlaza` TestingMap validation, which was already failing before this change.

## Checksums ((h*31+byte) mod 2^32)

| Script | Before | After |
|---|---|---|
| Shared.Config.CameraConfig | 762207935 | 2654822027 |
| Shared.Config.CharacterVisualConfig | 1041914158 | 2845741382 |
| Shared.Characters.AvatarRig | 3266468253 | 3627475249 |
| Shared.Characters.InspectMotion | 2283732112 | 3182986088 |
| Shared.Characters.KidPoser | 3271986838 | 3442813478 |
| Shared.Characters.PuppetAnimator | 247114657 | 4090310635 |
| CharacterVisualController.AvatarKid | 1232251973 | 1655710515 |
| CharacterVisualController.Puppet | 514438851 | 1509519390 |
| CharacterVisualController.ViewGun | 3229354106 | 408995289 |
| CharacterVisualController | 116121108 | 3444379627 |
| CameraController.FirstPerson | 4260265333 | 3517094712 |
| CameraController | 4217881581 | 3924010416 |
| Tests Characters/ViewGun.spec | 143996689 | 906386929 |
| Tests Characters/InspectMotion.spec | 4005819789 | 1360692134 |
| Tests Characters/TwoHandedHold.spec | (new) | 2331119359 |

- Before copies: `code/before/`. New sources: `code/new/`.
- Push: `code/new/push.lua` + `manifest.json` (bridge `code/server.py`, port 8851). It refuses to overwrite a script
  whose live checksum isn't the "before".
- **Rollback:** serve `code/before/` as the new files and swap Before/New in the manifest. Then delete
  `TwoHandedHold.spec`.

Dev tools (never pushed): `code/new/WA_DEVTOOL.lua` (runners, first-person slots), `run_drafts.lua` (specs against
drafts), `measure_hold.lua`.

## Visual check (2026-10-11, Studio in front, live code)

- `fp_inspect_sequence.jpg`: the first-person inspect at 0.20 / 0.40 / 1.45 / 1.53 / 1.60 / 2.10 / 2.70 / 2.85 s, at
  FOV 88.5° vertical.
  - It lifts, shows the left side, drifts, then turns through the barrel pointing ahead.
  - The right side comes round and holds, then the gun swings back and settles.
  - No frame fills the screen with the gun or shows it lying flat. At 2.70 s the stock passes low in the middle
    for a moment.
- `third_person_run.jpg`, the user's avatar at FOV 52°:
  - side view at four points of one stride: the gun is steady, with no flap;
  - front 3/4: the gun is across the chest with both hands on it;
  - match camera (boom 18): the arms are tucked in front. Before, both upper arms stuck out sideways.
- Not seen yet: the first-person walk bob in motion (it needs a playtest), and other avatars in a live round.
