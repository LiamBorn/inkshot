# Third-person shooter: review and polish (2026-11-11)

> "Review the entire 3rd person shooter system w/ camera movement and polish it. You'll be taking inspiration of
> video listed above and how that games system is designed. 1. You'll be polishing the Running Animation 2. Polishing
> the shooting animation 3. Polishing Squid animation when moving around the different slats of ink 4. Adding recoil
> to all the weapons. Add anything else that im missing."

**Status:** built in the WIP place the same evening, behind switches, specs green. **On screen only the body's turn
to the aim was seen** (the sniper's held charge: 90 degrees off to on the aim in 0.4 s); the run, the stance, the
kicks and the squid rest on measurement (see CHANGES.md, "On-screen check"). Not published. The first-person half is the sibling build
(`reference/fps_polish/`); the two share ONE recoil model.

## 1. The reference

The video (`source/reference_2026-11-11_1911.mov`, 21.25 s, 2940 x 1834, about 31 frames a second) is a recording of
the **original INKWAVE**, the game this project ports: its HUD strings ("Special ready! Press F", "DOUBLE SPLAT!")
are in `reference/inkwave/src`. So "how that game's system is designed" could be read from its code
(`src/game/cameraRig.js`, `src/game/character.js`, 4 studs to the metre) and checked against the frames
(`frames/coarse_*.jpg`, one frame every 0.25 s; `frames/fine_NN.jpg`, every frame of ten key seconds, cropped on the
player). Behaviour and numbers were taken; no art, names, sounds or UI.

What the frames show:

| | Measured in the video |
|---|---|
| Framing | The player stands in the middle (0.49 to 0.50 of the width), low in the picture: head top at 0.62 to 0.67 of the height, feet at 0.91 to 0.95, so the kid is 0.28 to 0.30 of the screen's height. The crosshair is in the centre, above the head. |
| Run | The body faces where it RUNS while it is not shooting (seen from the side at 9.0 s, 15.87 s). Long strides, a clear forward lean. |
| Shoot | The moment it shoots, the body faces the AIM (its back square to the camera, 6.43 to 6.97 s, 9.33 to 9.83 s) and strafes from there. A thin stream runs from the gun to the crosshair. No climb of the view. |
| Squid on bare ground | It stands up and hops, about 4 to 5 hops a second, tipping forward into each hop and back for the landing (1.0 to 1.7 s). |
| Squid in ink | Only its outline, a ring and bubbles show. Coming up at the edge of a patch takes 3 to 4 video frames (15.1 to 15.2 s), with droplets and a double ring. |
| Kid to squid and back | A ring pulse, the new form within 2 to 3 frames. As a squid the camera sits closer and lower, so the kid looks large for a moment when it comes back (1.77 s, 10.2 s), then the camera eases out. |

## 2. Today's system against the reference

The port already follows the original closely (the follow camera, the gait, the form change and the squid's hop are
ports of the same formulas). The gaps are where the port simplified the original's 87-bone character onto a small
skeleton, plus two things the original never had (the 3RD PERSON over-the-shoulder view of 2026-11-11, R6 bodies).
"Today" is measured on the live modules stepped at 60 Hz (`tools/measure.lua`, results in `measure/`).

### Camera

| | Today (measured) | Reference | Change |
|---|---|---|---|
| Follow rig | A port of `cameraRig.js _follow`: pivot springs with 72 % velocity feed-forward, strafe look-ahead (1.28 studs), soft hop follow, landing dip, 15-ray boom probe, forced-short shoulder slide | the same code | none needed |
| Framing | 3RD PERSON match view (your 11-11 picks): over the right shoulder 2.8 studs, pivot 5.0, boom 20; while firing boom 13 | centred, pivot 7.4, boom 18 (16.4 as a squid) | **kept as you set it.** `CameraConfig.MatchThird.Enabled = false` gives the reference's centred camera |
| Fire view | boom 20 to 13: 90 % in after 0.50 s, back 2.42 s after the trigger is let go; the dolly starts with a snap (top acceleration 363 studs/s^2) | no fire view | **built:** the fire view moves on a spring: 0.58 s in, top acceleration 140 studs/s^2 |
| A shoot / swim loop (0.5 s firing, 1.1 s swimming) | the boom swings 11.4 to 13.4 studs | constant | left: the slow way out already keeps it calm |
| Shot kick | pitch only, and only the shotgun, sniper and RPG had any | pitch only, blaster / charger / roller | **built with the first-person build:** every gun kicks (pitch and a small yaw) through one model; the follow rig turns the sideways part too |
| Less camera motion | none | a camera-shake setting | **built (wired):** the follow rig's own extras scale with the VIEW MOTION factor; the setting's row is the first-person build's |

### 1. Running

| | Today (measured) | Reference | Change |
|---|---|---|---|
| Forward run | lean 8.0 deg, 3.16 cycles/s, the foot swings 2.41 studs along the travel | lean 0.05 to 0.3 rad through the spine, planted feet | kept |
| Strafe while firing | the legs play the forward run on the spot: the foot swings 0.09 studs along the travel and 2.08 ACROSS it; "steps with the travel" 0.01 of 1 | "strafing twists the hips up to 0.8 rad and banks into the direction of travel" | **built:** legs turn 46 deg to the travel and step sideways for the rest: 1.67 studs along, 0.36 across, score 1.00; the body banks 2.9 deg into the strafe |
| Backpedal while firing | the forward run played backward over the ground (a moonwalk: score -1.00), leaning 5.8 deg FORWARD | "the lean reverses when backpedalling" | **built:** the cycle runs backward (score 1.00), shorter strides, lean -0.8 deg |
| Aiming on the move | lean 5.8 deg | "55 % less when aiming" | **built:** 2.6 deg |
| Start and stop | leans 12.4 deg into a start, rocks back 2.7 deg on a stop, on a plain ease | lean springs (2.2 Hz) | **built:** a spring: 13.8 deg into the start, 7.1 deg back on the stop, then it settles |
| Hips and head | none | hip roll per step, a stabilised head | **built:** the hips roll 2.9 deg over the planted leg, the head nods 1.7 deg per footfall |

### 2. Shooting

| | Today | Reference | Change |
|---|---|---|---|
| Body turns to the aim | only on an actual shot (0.5 s) or while zoomed. Holding a charge (the sniper) or the trigger through a reload leaves the body on its last move direction: measured 70 deg off the aim on 11-11, the gun pointing sideways | "fireFacing lasts 0.5 s after a shot, 0.4 s while charging" | **built:** the body faces the aim while the trigger is down or the aim is held (`WeaponController`, attribute `HeldFacing`) |
| Stance | the idle stance with the arm up | per-weapon aim stance; sustained fire leans into the gun, a slow muzzle wander | **built:** the hips sink 0.1 stud, the chest goes 5 deg into the gun, feet apart; sustained fire leans 3 deg more and the muzzle wanders 0.7 deg |
| Aim hold | 0.5 s after the last shot | the same | kept |

### 3. The squid between patches of ink

| | Today (measured) | Reference | Change |
|---|---|---|---|
| Swimming a turn (2.5 rad/s) | a rigid plank: 0 deg of bank, scale 1.000 | rolls into turns (0.08 rad per rad/s), rocks with the stroke, stretches 1 + 0.2 v / 11 m/s | **built:** banks 7 to 16 deg, stretch 1.197 at full speed, a small bob |
| Dry hop | height 0.51 studs, scale 0.78 to 1.12, the nose never tips | tilt 0.3 cos(pi air) - 0.1 rad | **built:** the nose tips 7 deg forward at take-off, 21 deg back for the landing |
| Standing still | frozen (scale 1.000) | breathes 3.5 %, sways | **built:** scale 0.960 to 1.034, a slow sway |
| Ink to bare ground and back | a turn of 33 deg per frame, no bounce | the same ease | **built:** a stretch on coming up, a squash and a nose dip on diving in (springs) |
| A hairline gap between two patches (2 frames of "dry") | the body snaps 33 deg per frame, jumps 0.55 studs and the swim mound switches off and on | (finer paint grid) | **built:** a swimmer stays under for 0.06 s first: 0 deg, 0.004 studs, no flicker |
| Kid to squid | the original's gesture, ported | the same | kept (the ink-edge bounce does not play on a form change) |

### 4. Recoil on the body

| Gun | Today (every gun the same) | Now |
|---|---|---|
| Pistol, one shot | muzzle up 2.0 deg at 0.05 s, chest 0.5 deg, nothing pushed back | 4.3 deg, chest 1.3 deg, pushed back 0.14 studs, over in 0.10 s |
| AK, 10 shots a second | 1.6 deg on average, 1.0 deg of ripple | 2.1 deg on average, 3.4 deg of ripple (a visible chatter that does not climb) |
| Shotgun | 2.0 deg | 11.7 deg, chest 4.0 deg, back 0.24 studs |
| Sniper (full charge) | 2.0 deg | 14.1 deg, chest 4.9 deg, back 0.27 studs |
| RPG | 2.0 deg | 16.2 deg, chest 5.8 deg, back 0.29 studs, over in 0.17 s |

A gun's kick is sized by its **strength** (0 to 1) from the shared recoil model
(`Shared.Weapons.Recoil` / `Shared.Config.RecoilConfig`, the first-person build): light guns kick small and fast
(6.5 Hz), heavy guns big and slow (3.4 Hz), as in the original's per-weapon springs. Everyone who sees the body
sees it: other players, bots, the death cam.

## 3. What was built

| # | Part | Where | Switch (false = as on 2026-11-10) |
|---|---|---|---|
| 1 | The run: travel-direction legs, lean that follows the travel, lean springs, hip roll, head nod | `Gait.travel`, `KidPoser`, `PuppetAnimator` | `CharacterVisualConfig.Polish.Run.Enabled` |
| 2 | Shooting: firing stance, sustained-fire lean and wander | `KidPoser`, `PuppetAnimator` | `CharacterVisualConfig.Polish.Shoot.Enabled` |
| 2 | Shooting: the body faces the aim while the trigger or a charge is held | `WeaponController` (one block) | attribute `HeldFacing = false` on the script |
| 3 | The squid: swim bank / rock / stretch / bob, hop tilt, idle breath, ink-edge bounce, hairline-gap hold | `PuppetAnimator` | `CharacterVisualConfig.Polish.Squid.Enabled` (`ExitHold = 0` for the hold alone) |
| 4 | Recoil on the body per gun | `PuppetAnimator.kickShot`, `KidPoser`, `Puppet` | `CharacterVisualConfig.Polish.Recoil.Enabled` |
| 4 | Recoil on the follow camera: the sideways kick | `FollowRig` (input `RecoilYaw`) | `RecoilConfig.Enabled` (the first-person build's) |
| + | The fire view on a spring | `ThirdFrame`, `CameraConfig.MatchThird.FireSpring` | `FireSpring = nil` |
| + | The VIEW MOTION factor on the follow rig | `FollowRig` (input `Motion`), `CameraController` (one line) | the setting itself |

## 4. Recommended next (not built)

A star marks what I would build next.

- ★ **A tuning pass on screen.** Every number above comes from the original and from measurement, none from looking.
  Recoil sizes, the stance and the squid's bounce are the ones most likely to want a nudge.
- ★ **The gun in the fire view.** Seen on screen 2026-11-12 (`captures/sniper_charge_body_on_aim.jpg`): with the
  camera in close for firing, the player's head top is at 0.67 of the screen's height and the gun sits at the bottom
  edge, behind the ability cards. You asked on 11-11 to see the weapon when firing. Two ways: lower the camera's
  look point about 1.6 studs more while firing (a `FireLower` number next to `FireBoom`; the player rises about a
  tenth of the screen), or lift / shrink the ability cards in this view (a HUD change). The framing is your pick, so
  neither is built.
- ★ **Body yaw at low frame rates.** `Shared.Movement.Facing.step` integrates the body-yaw spring in one step per
  frame; the Aim profile (omega 36) wobbles under about 18 frames a second (measured 1 to 59 degrees off the aim at
  4 fps). Splitting the step into pieces of 1/60 s fixes it for slow phones. Movement code, so not touched here.
- ★ **Camera punch on a splat**: a short, small widening and a touch of shake when YOUR shot splats someone. One hook
  in the hit feedback, for both views, so it belongs to the two polish builds together.
- ★ **A shoulder swap** (a key and a pad button to put the camera over the left shoulder): useful at right-hand
  corners. Needs a key bind, a touch button and a Settings line.
- **Hit reaction**: the body already flinches away from the attacker; the original adds a stagger step after several
  hits and a slump under 45 % health.
- **Landings**: the squash and crouch exist; the original adds a hand on the ground for the hardest ones.
- **Planted feet**: the original locks each foot to the ground and swings it to a predicted landing. On R6's one-piece
  legs it would show little; worth it only for R15 bodies.
- **Reference framing as a setting**: `MatchThird.Enabled = false` already gives the video's centred camera; it could
  be a third CAMERA VIEW choice.

## Addendum, 2026-11-12: what the pictures added

The body was looked at in an Edit-mode preview (CHANGES.md, "On-screen check 2"; pictures in `captures/preview/`).
Three things in this review change with it:

- **The gun in the 3RD PERSON fire view** (listed above as "sits behind the ability cards"): measured with the real
  camera code at the game's field of view, the gun is at 64 % of the screen height in open ground, above the cards.
  It sinks to them only with a wall close behind the player. The real limit is the R6 right arm, which hides all
  but the muzzle tip from behind; no camera offset tried changes that. Recommended, the user's pick: hold the gun a
  little higher or further out while firing in 3RD PERSON.
- **R6 is the body nearly everyone has, and its legs hang from the chest.** The stance of this build tipped the
  whole body (fixed in round 2 through `KidPoser.Params.Rigid`). The same happens in poses this build did not
  write: a landing crouch bows the whole body, a throw's wind-up swivels the legs. Recommended: in
  `AvatarRig.solveR6` hang the legs from the pelvis's turn only. It changes the look of every R6 pose, so it needs
  the user's go and a look at the emotes and the inspect afterwards.
- **The sniper's kick depends on the charge only on the shooter's own screen** (7 degrees uncharged, 14 charged);
  a remote shot carries no charge, so everyone else sees 7. Recommended: send the charge with the shot's action, or
  let the puppet estimate it from how long the aim was held.
