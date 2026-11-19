# First-person camera like the reference video (2026-10-10)

## The request
> Change the camera within the 1st person to look like the video reference

The video is `reference.mov` (a copy of the user's Desktop recording, 7.6 s, 2922×1836). It shows a Roblox FPS:
- a very wide, wide-angle view, with strong stretching at the screen edges;
- the view tilting into strafes and turns;
- a lively step bob;
- big guns close to the camera at the bottom, turned in toward the crosshair;
- the guns dropping while reloading.

Frames: `frames_hd/` (every 0.5 s), `sheet_all.jpg`, `sheet_1to3.jpg`, `sheet_5to7.jpg`. Tools: `framegrab` /
`sheet` (Swift, see the video-frame-tools memory).

## What changed (on top of `../settings_live`: the first-person camera + gun)

| | Before | Now |
|---|---|---|
| FOV in first person | the FieldOfView setting (82° horizontal ≈ 51° vertical) | setting **+ 38°** horizontal: 82 → 120° (**≈ 88° vertical**); capped at 125° unless the setting is already wider. Eased in with the third → first blend. ADS zoom still narrows it, and the zoom look scale uses the wide base. |
| Lean | none | rolls **into a strafe** (3° at full speed) and **into a turn** (5° at 5 rad/s of yaw), 8° at most, damped 7/s. The aim (LookVector) never changes. |
| Head bob | none | while running on the ground: a 0.08-stud dip at each step, 0.04 side sway, 0.5° roll; 8-stud strides = 3 steps/s at full speed |
| Gun at the hip | (1.45, -1.5, -2.65), straight | **(1.05, -1.15, -1.75)**: closer and bigger, **turned toward the crosshair** (yaw 6°, muzzle up 2°, canted in 7°). Straightened while aiming down sights. |

Code:
- `CameraController/FirstPerson`:
  - `fov(setting, blend)` and `stepFeel(state, dt, velocity, yaw, grounded) -> { Roll, Offset }`;
  - `compose(..., feel?)` applies the head bob in the view frame and the roll about the view axis;
  - the state gains Roll / LastYaw / Phase / Bob.
- `CameraController`: stepFollow passes the feel into `compose`; onRenderStep and `GetZoomLookScale` use
  `FirstPerson.fov` in Follow mode.
- `CameraConfig.FirstPerson`: FovExtra, FovMaxHorizontal, LeanStrafe / LeanTurn / LeanTurnRate / LeanMax / LeanRate,
  BobSpeed / BobFrequency / BobHeight / BobSide / BobRoll / BobRate; `Gun.Offset` and the new `Gun.HipAngles`.
- `CharacterVisualController/ViewGun`: the hip angles, blended out by the ADS zoom.
- Specs:
  - `InputCamera/FirstPerson` gains 3 "FirstPerson feel" tests: the FOV, the lean signs and limit, the aim kept, the
    bob only on the ground and within its amplitudes;
  - `Characters/ViewGun` compares against the camera × HipAngles.

Done after the gun-inspect session's first-person inspect edits (their `ThirdPersonBoomKeys = {}`, `ViewGun`
`Input.Inspect` and CVC `Inspect`). Their edits were pulled live and mine applied on top (`code/apply_on_live.py`).

## Checksums ((h*31+byte) mod 2^32)

| Script | Before (live) | Now |
|---|---|---|
| Shared.Config.CameraConfig | 3011039747 | 762207935 |
| CameraController.FirstPerson | 4184247652 | 4260265333 |
| CameraController | 1084804934 | 4217881581 |
| CharacterVisualController.ViewGun | 1908654956 | 3229354106 |
| Tests Characters/ViewGun.spec | 147676486 | 143996689 |
| Tests InputCamera/FirstPerson.spec | 1018072432 | 2803865510 |

Before copies: `code/before/`. New: `code/new/`. Push: `code/new/push.lua` (bridge `code/server.py`, port 8847).

## Checks
- Specs: InputCamera 113 / 0, Characters 177 / 0.
- Playtest (rotation TDM, CameraView First): FieldOfView read 88.5 (vertical). `live_first_person_wide.jpg` shows the
  wide view and the big, angled gun (compare `reference_6.5s.jpg`).
  - The strafe-lean check was cut short: the playtest was stopped from outside before the strafe input landed.
  - The lean signs and sizes are covered by the specs, not seen live yet.
  - The Studio test profile was left on CameraView **First** (it was set before the stop).

## Tuning
All numbers are in `CameraConfig.FirstPerson` (FovExtra, Lean*, Bob*) and `.Gun` (Offset, HipAngles).
