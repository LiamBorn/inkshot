# Weapon inspect — first person, a wall in front of the eye

2026-11-12. Found during the third-person live pass (`../third/CHANGES.md`); the user: "Yes, fix it".
Built in the WIP place (not published). Client only, first person only.

**Status (12:32Z / 07:32 EST): fixed, spec green, seen on screen.** Switch: attribute `ShowWallPull = "Hip"` on
`CharacterVisualController.FpsViewModel` (the old behaviour). Rollback: `rollback.lua` in this folder.

## What was wrong

In first person the gun backs off a wall in front of the eye so its barrel never pokes through (`FpsViewModel.Step`,
`self._pull`: the hip holds the barrel straight ahead, so the pull is sized for the gun's whole length, up to
`CameraConfig.FirstPerson.Gun.PullMax` = 1.4 studs). The 2026-11-10 Showcase inspect added that same pull, whole, to
its own pose (`_stepShow`: `+ Vector3.new(0, 0, self._pull * engage)`). But the pose holds the gun ACROSS the view,
1.8 studs out: with a wall about 3 studs ahead the sniper's inspect came 1.4 studs nearer (Grip at z -0.38 instead of
-1.78 in camera space, part of the gun behind the eye) and filled the screen
(`captures/before_sniper_left_look_wall_3_studs.jpg`). Any player who stood near a wall and pressed V saw it.

## What it does now

The pose backs off by its **own reach**:

- `FpsViewModel.showReach(still, center, muzzle)`: how far in front of the eye the gun reaches in the pose, the deeper
  of its two ends (the muzzle; the box centre mirrored for the back end) plus `Showcase.WallGirth` (0.15) for its
  thickness there.
- `FpsViewModel.showPull(reach, clearance)`: the pull that keeps that `Gun.WallGap` (0.25) short of the wall, 0 in
  the open, and **never more than `Showcase.WallPullMax` (0.7 studs)**. Nearer than that the far end may dip into
  the wall: a gun pulled further is 2x its size and more, which looks worse than a muzzle in a wall.
- `_stepShow` eases it at the hip's own rate (`Gun.PullRate`, state `_showPull`) and adds it times the pose's
  engage share; it is 0 again as soon as nothing shows.

The hip's own pull, the sights, the Classic inspect, the melee swing and everything outside `_stepShow` are
untouched.

| Wall in front of the eye | Before (sniper, left look) | Now |
|---|---|---|
| none, or further than the pose reaches (about 3.2 studs for the sniper) | Grip at z -1.78 | the same |
| 2.83 studs | -0.38 (pulled 1.40, the gun fills the screen) | -1.42 (pulled 0.36; the muzzle 0.40 short of the wall) |
| 1.68 studs (nose on the wall) | -0.38 | -1.08 (pulled 0.70, the cap) |

## Scripts (checksum `h = (h*31 + byte) % 4294967296`)

| Script | Before | After |
|---|---|---|
| Controllers.CharacterVisualController.FpsViewModel | 3644962339 (56173 B) | 2739291031 (58989 B) |
| Shared.Config.InspectConfig | 1055919479 (9126 B) | 3955580104 (9623 B) |
| Tests.InputCamera.FpsShowWall.spec | new | 2696487681 (10894 B; `FpsShowWall.spec.lua` here is the same bytes) |

Before copies: `ServerStorage.WeaponInspect_Rollback_Wall` (2, Source only, with Path / Bytes / Checksum attributes).
`FpsViewModel` also holds the FPS template port's, the 11-10 inspect's and the first-person polish build's code;
their lines are untouched.

The hunks in `FpsViewModel`, all dated `(2026-11-12 ...)`:

1. the field `_showPull: number` (the type, the constructor, the reset beside `self._pull = 0`);
2. before `armFrame`: `showOwnPull()`, `showReach(still, center, muzzle)`, `showPull(reach, clearance)`;
3. in `_stepShow`:
   ```lua
   local spot = pose.C + Vector3.new(bob.X, bob.Y, 0) * (SHOW.Bob * engage)
   local turn = pose.Rotation * hip.Barrel.Rotation
   local muzzleOffset = input.MuzzleOffset
   local muzzle = if muzzleOffset ~= nil then barrel:PointToObjectSpace(muzzleOffset) else Vector3.new(0, 0, -input.Length)
   local reach = FpsViewModel.showReach(CFrame.new(spot) * turn * CFrame.new(-center), center, muzzle)
   self._showPull = MathUtil.damp(self._showPull, FpsViewModel.showPull(reach, input.Clearance), GUN.PullRate, dt)
   spot += Vector3.new(0, 0, (if FpsViewModel.showOwnPull() then self._showPull else self._pull) * engage)
   local still = CFrame.new(spot) * turn * CFrame.new(-center)
   ```
   (it was `local spot = ... + Vector3.new(0, 0, self._pull * engage)` and `local still = CFrame.new(spot) *
   pose.Rotation * hip.Barrel.Rotation * CFrame.new(-center)`), and `self._showPull = 0` on the common no-show frame;
4. `Inspect().ShowPull` for DevBridges and specs.

`InspectConfig.Showcase`: `WallGirth = 0.15`, `WallPullMax = 0.7` (after `Bob`).

## Specs (Edit mode, 12:27Z, after the last push)

| Filter | Result |
|---|---|
| InputCamera/FpsShowWall (new) | 5 / 0 |
| InputCamera/ | 290 / 0 |
| Weapons/Inspect | 75 / 0 |
| Characters/ | 259 / 0, 1 skipped |

The new spec: the numbers; `showReach` (barrel-first, across the view, the muzzle toward the eye, half way round);
`showPull` (open, room, the shortfall, the cap); the real arms rig stepped at the left look for the sniper and the
AK (open = no pull; a wall the pose does not reach = the hip backs off as before and the pose does not move; the
switch = the old behaviour; a wall inside its reach = just enough; nose to the wall = the cap; the wall gone = the
open pose again; a wall coming up = eased, under half the cap in the first frame); the wiring. It prints:

- "InkSniper: the pose reaches 2.88 studs (the hip 4.50); a wall at 3.58 pulls the hip 1.31 and the pose 0 (drift
  0.0000); at 2.68 the pose backs off 0.60; nose to the wall 0.70 (the hip 1.40)"
- "InkAK: the pose reaches 2.38 studs (the hip 4.50); a wall at 3.08 pulls the hip 1.40 and the pose 0 (drift
  0.0000); at 2.18 the pose backs off 0.60; nose to the wall 0.70 (the hip 1.40)"

(the spec's gun is a made-up long gun, the same numbers for both rigs; the live numbers are in the table above).
The first run failed one line: `_showPull` kept 3e-7 of the last inspect's pull into the next one; hence the reset on
the no-show frame.

## Seen on screen (12:28Z to 12:31Z; bot duel, first person, the sniper; Studio behind the Claude app at 15 fps)

- Nose on a wall (1.68 studs): the hip is pulled as before (Grip z +0.15). The inspect's Grip at z -1.08; the whole
  gun reads (`captures/after_sniper_left_look_wall_1p7_studs.jpg`). With the switch on "Hip": -0.38, as before.
- 2.83 studs: Grip -1.42, the muzzle 2.43 deep (0.40 short of the wall): the whole sniper in view, a little larger
  than in the open (`captures/after_sniper_left_look_wall_2p8_studs.jpg`); the right look too
  (`captures/after_sniper_right_look_wall_2p8_studs.jpg`, Grip -2.30: there the back end is the deeper one).
- 5.7 studs and the open: Grip -1.78, the muzzle 2.79 deep, old and new alike.
- A whole tap inspect by the 2.83 stud wall, sampled every frame (94 frames at 15 fps): from the pulled hip up to
  the left look, across to the right look and back to the hip with no jump (the biggest move in one frame 0.44 studs,
  in the turn between the looks: 0.11 a frame at 60 fps, the keys' own speed).

## Not checked

- The other four guns against a wall on screen (the rule is per pose, from each gun's own muzzle and box centre; the
  spec steps the sniper's and the AK's presets).
- A phone or a pad; the published game.

## Rollback

- Live: attribute `ShowWallPull = "Hip"` on `CharacterVisualController.FpsViewModel` (remove it = the fix on).
- The scripts: `rollback.lua` here, MODE "Scripts" (DRY_RUN first). It restores `FpsViewModel` and `InspectConfig`
  from `ServerStorage.WeaponInspect_Rollback_Wall` only while both are still exactly what this fix left, and removes
  the new spec. `../third/rollback_r2.lua` gates on `InspectConfig` as it was BEFORE this fix, so run this rollback
  first if round 2 of the third-person view is to go back as well.
