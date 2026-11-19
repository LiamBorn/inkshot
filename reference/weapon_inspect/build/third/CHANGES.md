# Weapon inspect — third person (the player's own 3RD PERSON view)

2026-11-11. The user: "Before you continue build the Weapon Inspect for players that are in 3rd person also".
Built in the WIP place (not published). Client only: nothing new goes to the server.

**Status (2026-11-12 12:15Z / 07:15 EST): built, seen live in two playtests, specs green.** The camera fix of the
night works on screen. Looking at it changed two things (round 2, below): the gun now sits at mid-screen
(`Lower` 2.0 -> 2.9) and the close-up needs room behind the player (with a wall or a crate there the lens used to
jam 1.8 studs from the head). Switch: attribute `ThirdShow = false` on `Shared.Config.InspectConfig`. Rollback:
`rollback.lua` (the switch) and `rollback_r2.lua` (round 2's scripts) in this folder.

## Why it was needed

The 2026-11-10 build was designed while matches were first person only. Its third-person part was "what other
players see": the gun held in front of the chest, turned through its sides. The same day the CAMERA VIEW setting
(MatchView) let a player play in third person. That camera sits about 20 studs behind the player, over the right
shoulder, so a player who pressed V in third person saw their own back: the gun was hidden by the body and far too
small to read.

## What it does

A player in the 3RD PERSON match view presses V (same key, same rules, same clock, hold and tap as first person):

1. **The character turns round to the camera** (a turn to the right, 0.45 s) and shows the gun in the chest hold.
   It stops 17° short of square, so the gun hand is the nearer one.
2. **The camera comes in close** (the boom from 20 to 7 studs: the close-up part takes 0.5 s, the boom's own
   spring settles about 0.6 s after it; the lens about 5 studs from the gun), comes back from over the shoulder so
   the player is in the middle, and drops its aim point to the gun (2.9 studs; the gun at mid-screen, on the
   crosshair). The field of view does not change in third person (the first-person -4 would read as "zoomed" and
   bring the fire view in); the edge darkening is the first-person one (16 %).
3. The direction the body faces is taken once, when it engages. The player can look round their own character
   with the mouse while the inspect plays or is held.
4. **Moving lets go**: above 3 studs/s the body turns back to its real facing and the camera eases out, the gun
   stays in the chest hold. Standing still again (under 1.2 studs/s for 0.12 s) engages again.
5. From the Return beat (the gun on its way back to the hip) the body turns back (0.5 s) and the camera eases out
   (0.45 s, then the follow camera's own slow way out, about 2 s to the full 20 studs).
6. A cancel: fire / zoom = the body is back at once, the camera lets go in 0.10 s; a hit, a reload, a swap etc. =
   0.16 s.
7. **It needs room behind the player (round 2).** The close-up asks for a boom of 7 studs from a pivot at about
   waist height. With less than 5 studs free there (a wall, a crate, a ledge behind the player; or the fire view
   still on right after a shot) it does not engage: the view stays the plain 3RD PERSON one and the body keeps its
   real facing, with the gun in the chest hold as other players see it. If the player looks round into a wall
   while it plays (under 4.2 studs), it lets go; from 5 studs it comes back.

Other players are not affected: they still see the chest hold on the body's real facing (which follows the aim,
as before). First person is not affected.

## How it works

| Piece | Where | What |
|---|---|---|
| The rules | `WeaponController.InspectThird` (pure) | `step(state, input)`: standing still while a Showcase inspect plays before its Return beat, in third person, with room, engages: `Face` = the camera's yaw + pi + `FaceOffset` (kept until it lets go), `Camera` eases 0..1. `Input.Room` under `LetGoRoom` = `Tight` (never engages, lets go), from `MinRoom` roomy again, in between what it was; nil = roomy |
| The camera | `WeaponController.stepInspectThird` / `setInspectThirdCamera` | every frame; `SetBoomModifier("InspectThird", Boom x amount)` and `SetCloseUp("InspectThird", Center x amount, Lower x amount)`; while an inspect could engage it asks `CameraController:GetCloseUpRoom` (15 rays) |
| | `CameraController:SetCloseUp(key, center?, lower?)` (additive) | a close-up framing by key: read after ThirdFrame, before the rig steps |
| | `CameraController:GetCloseUpRoom(key, boom, lower)` (round 2, additive) | the boom that close-up would settle on right now: last frame's frame (ThirdFrame, a fire view still on) and everyone else's modifiers, without the key's own share; nil outside the kid's follow camera |
| | `CameraController.FollowRig` input `Center` (optional) | 0..1: both shoulder offsets (the 3RD PERSON view's and the forced-short slide) fade out by it |
| | `FollowRig.closeUpRoom(input, lower, want, cast)` (round 2, pure) | the collision probe from the pivot `lower` studs under the profile's height, straight above the feet, along the boom: its soft limit |
| The body | `PuppetAnimator` "Inspect" `{ Face }` + `stepShowTurn` | the kid's base yaw gets `ShowTurn` on top: to `Face` over `TurnIn` (smoothstep), kept continuous while the real facing moves, back over `TurnOut`, the cancel's blend, or at once on a snap |
| The pin | `WeaponController.poseInspectAt` | adds `data.Face = inspectThird.Face` to the action it already sends every frame |
| No narrowing in third person | `WeaponController.setInspectCamera` | the Showcase kick x `CameraController:GetFirstPersonBlend()` (the night's fix) |
| Numbers | `InspectConfig.Showcase.Third` | `Enabled, Boom -13, Lower 2.9, Center 1, CameraIn 0.5, CameraOut 0.45, FaceOffset 0.3, TurnIn 0.45, TurnOut 0.5, MoveSpeed 3, StopSpeed 1.2, StopTime 0.12, MinRoom 5, LetGoRoom 4.2` |

DevBridge (Studio): `WeaponController.DevBridge:Invoke("Inspect", "State").Third` = `{ Enabled, Engaged, Moving, Face,
Camera, Share, Speed, Tight, Room, Numbers }`; `Invoke("Inspect", { Third = { Boom = -10, Lower = 2.5 } })` tunes the
numbers live (`{ Third = false }` = the config's again). `CameraController` debug state has `CloseUp`, `Lower`,
`Shoulder`, `Hard`, `Soft`, `WantBoom`.

## Scripts (checksum `h = (h*31 + byte) % 4294967296`)

| Script | Before the build | After the build (11-11) | Before round 2 (others' hunks + the night's fix) | Now (round 2, 11-12) |
|---|---|---|---|---|
| Shared.Config.InspectConfig | 3241449204 (6507 B) | 2532563023 (8375 B) | same | 1055919479 (9126 B) |
| Shared.Characters.PuppetAnimator | 2932164592 (57557 B) | 354642947 (61180 B) | 1864422252 (76942 B, the third-person polish build's hunks) | not touched |
| Controllers.WeaponController | 1573479953 (101477 B) | 2154648857 (106259 B) | 3706521830 (108598 B) | 4123847596 (109505 B) |
| WeaponController.InspectThird | new | 2230919571 (4871 B) | same | 4165631328 (5926 B) |
| Controllers.CameraController | 2994573907 (52204 B) | 3231574525 (54515 B) | 2887009298 (57672 B) | 1896546650 (59167 B) |
| CameraController.FollowRig | 1919560141 (14258 B) | 2551187357 (15025 B) | 719669457 (16036 B) | 4232635294 (16920 B) |
| Tests.Weapons.InspectThird.spec | new | 876290512 (23181 B) | 57341892 (24359 B, 18 cases) | 3123757708 (31477 B, 20 cases) |

(`InspectConfig` is 3955580104 (9623 B) since 12:22Z: the first-person wall fix added `Showcase.WallGirth` and
`WallPullMax`; `../wall/CHANGES.md`.)

**Since about 22:10Z on 11-12 the bug-fix batch's gameplay session (audit-gameplay) is on top of two of them:**
`WeaponController` is now **3502172708** (109625 B) and `CameraController` **321486699** (59776 B). Its hunks were
agreed here first, one by one (its record and rollback: `reference/audit_cleanup/audit-gameplay/`):

- `CameraController`: an 11-line guard right before `camera.CFrame = cframe`. A pose or field of view that is not
  finite is not written; last frame's pose stays and the follow rig and the first-person eye start over. `closeUps`,
  `boomModifiers`, `followInput` and `lastFollow` are not touched, so `SetCloseUp` / `GetCloseUpRoom` are as before.
- `WeaponController`: one line, `local shots = current:Predict(math.min(dt, 0.1))`. Only shot prediction is capped on
  a long frame; `stepInspect(current, dt)` and `sendAim(dt)` still get the real dt (the condition set here: the
  inspect keeps its own clock).
- In the same push, `CharacterVisualController` 3244831532 → 2463583659 (`onRenderStep`'s dt capped at 0.1 after the
  frozen return, `aims[id]` cleared on unbind), `Binder`, `InkColors`, `TeamOutline` and its `Budget` (Maid slots;
  comments). None of them is this build's; `FpsViewModel` was not touched.

Checked from this side at 22:11Z (read-only): all seven live checksums; their `before/` copies of the two are this
build's 4123847596 / 1896546650 and the diffs are exactly those hunks; `Maid:Remove` destroys a nested Maid (the
condition on the `Binder` hunk); `InspectThird`, `FollowRig`, `InspectConfig`, `FpsViewModel`, both specs and the
six rollback folders are unchanged. Their runs after the push: `Weapons/` 365 / 0 / 10 skipped, `InputCamera/` 290 /
0, `Characters/` 259 / 0 / 1 skipped, the same counts as this build's last runs (`InspectThird` 20, `Inspect` 75
and `FpsShowWall` 5 are in them). Not re-run from here, and nothing was looked at on screen after their push.

Before copies: `ServerStorage.WeaponInspect_Rollback_Third` (5, the build) and
`ServerStorage.WeaponInspect_Rollback_Third2` (6, taken right before round 2, with Path / Bytes / Checksum
attributes). Every hunk is additive and dated. The lines other specs pin in `CameraController`
(`ThirdFrame.step(...)` once, `followInput.Shoulder = frame.Shoulder`, `followInput.BoomDelta += frame.Boom`, the
`allowedView` call) are untouched; the polish builds' hunks are untouched.

## Specs

Round 2 (Edit mode, 2026-11-12 12:05Z to 12:12Z, after the last push):

| Filter | Result |
|---|---|
| Weapons/InspectThird | 20 / 0 |
| Weapons/Inspect (InspectGate, InspectServer, InspectThird) | 75 / 0 |
| Weapons/ | 365 / 0, 10 skipped |
| InputCamera/ | 285 / 0 |
| Characters/ | 259 / 0, 1 skipped |
| Movement/Slide, Lobby/LobbyCamera, Hud/InspectPill | 15 / 0, 15 / 0, 13 / 0 |

The spec covers: the rules (engage, the face, the ease with no jump, moving and standing again, the Return beat, a
cut-short inspect, first person, the switch and its attribute, **room**: none = never, lost = lets go, back from
MinRoom, the band between, not known = roomy), the body's turn, FollowRig `Center`, **`FollowRig.closeUpRoom`**
(open, a wall's distance less the padding, a low wall the plain view sees over, the boom's minimum), the frame
(below), no narrowing in third person, and the wiring in CameraController and WeaponController.

The first build's runs (2026-11-11 17:27–18:35): Weapons/InspectThird 17 / 0, Characters/ 230 / 0 / 1, InputCamera/
243 / 0, and the lobby / HUD filters green.

## The frame case, and why it missed the low gun

The spec frames the close-up with the real puppet and the real follow rig and projects it to a screen. The first
build's version was wrong in two ways, found on 2026-11-12 by comparing it with the live captures:

1. **The camera's feet.** The camera measures from the bottom of the character's root collider
   (`CameraController/Subject`: root - 1.52), not from the ground under the avatar's feet (root - 2.92). The spec fed
   the ground, so its lens sat 1.4 studs too low and every gun looked 0.58 screen half-heights higher than it is.
2. **The field of view.** It projected at 67° high; the match camera is 52.1° high (the FieldOfView setting's 82°
   across at 16:9).

Together they turned "the gun a third of the way down from the middle" into "the gun at mid-height", and the case
passed. Corrected, with every gun that has a Showcase preset (it was the AK and the sniper), at the left look:

| Gun | Turn centre on screen (x, y; -1 .. 1, up = +) | Lens to gun | Grip to muzzle, share of the width |
|---|---|---|---|
| InkAK | 0.02, -0.37 | 4.9 studs | 24 % |
| InkBurstRifle | 0.01, -0.35 | 5.1 | 21 % |
| InkPistol | 0.02, -0.32 | 5.0 | 19 % |
| InkRPG | 0.02, -0.34 | 4.9 | 28 % |
| InkShotgun | 0.02, -0.29 | 5.0 | 22 % |
| InkSniper | 0.02, -0.36 | 4.7 | 32 % |

Head top 0.29, chest -0.32 at 7.1 studs, feet -1.13 (out of the picture: a head-and-chest shot). The point measured
is the centre the gun turns about, by the grip; on the live captures the gun's visual middle sits about 0.25 higher,
so the case's band -0.45 .. -0.15 is the middle band on screen. With `Lower` 2.0 it reads -0.75.

## Seen live, 2026-11-12 morning (two playtests, 11:42Z to 12:11Z; bot duel, `freezebots on`, `pausetimer on`)

Pictures: `captures/live_1112_*.jpg`.

1. **The camera fix works.** 3RD PERSON, standing still, `Inspect { HoldAt = 1.45 }`: boom 7.02, CloseUp 1, Zoom 0,
   field of view 52.12 (unchanged), the body facing the camera, the gun in view
   (`live_1112_fixed_sniper_left_lower_2p0.jpg`, `..._right_...`).
2. **The gun sat low.** Sniper: its box at 49 .. 91 % of the height; the pistol at 58 .. 104 %, its grip behind the
   ability cards (`live_1112_fixed_pistol_right_lower_2p0.jpg`). `Lower` 2.0 -> 2.9 puts it on the crosshair's
   height: sniper 31 .. 76 % (middle 54 %), pistol middle about 54 %, rocket launcher 56 %, AK 56 %
   (`live_1112_tuned_*.jpg`, `live_1112_final_ak_left_look.jpg`). Left and right looks balance about the screen's
   middle (sniper: its middle at x 56 % and 43 %).
3. **A whole tap inspect** (sampled every frame): the body turns 158° to the right in 0.45 s; the camera goes
   20 -> 7 studs with its speed rising to 32 studs/s and falling again (no step: frame by frame the boom follows
   its target); at the Return beat the pivot is back in 0.35 s, the body in 0.5 s, the boom at 19 studs 1.6 s
   later. Field of view 52.1 throughout.
4. **Moving** lets go at once (Engaged false, the close-up share 1 -> 0.47 in 0.25 s) and standing again engages
   again with a fresh face.
5. **Fire** ends it: 0.12 s after the trigger the inspect is over, the pivot back, the body snapped back.
6. **Looking up and down while it is held:** 33° down, the gun's middle at 64 % of the height; 19° up, the camera
   sinks to 2.4 studs above the floor and comes in to 5.4 studs: a low shot, the gun large in the upper middle, the
   head behind the top bar (`live_1112_tuned_sniper_looking_up.jpg`). Left as it is: the player chose the angle.
7. **A wall 3 studs behind the player: broken before round 2.** The camera asked for 7 studs, got 1.8 and the
   screen was a blown-up piece of the gun (`live_1112_wall_behind_boom_1p8_BEFORE_room_rule.jpg`). **After:** Room
   1.86, Tight, not engaged; the view is the plain 3RD PERSON one that spot always has
   (`live_1112_wall_behind_AFTER_room_rule_plain_view.jpg`). Turning the camera 90° (the wall to the side) gives
   Room 7.00 and it engages, facing the camera where it is by then; swinging back toward the wall it lets go at
   Room 3.82 (30° into the swing). Over the whole swing the lens never came nearer the head than 3.07 studs.
8. **V right after firing: also broken before round 2**, the same way (the fire view's -7 holds for 0.8 s and
   stacked on the close-up's -13). After: with the fire view on, Room reads 1.80 and the close-up waits; it engages
   1.4 s after the key, when the fire view has let go to Room 5.6. The lens stayed 6.8 studs or more from the head.
   The camera pulls back about 2 studs (13 -> 15) before it comes in. A shorter wait would need the close-up to
   end the fire view's hold (ThirdFrame, the camera-view build's): not done.
9. **First person is unchanged** in the open: Zoom 4, field of view 79.7 -> 76.5, the Grip at (0.55, -0.87, -1.78)
   in camera space at the left look, as on 2026-11-11.

**Found in first person, not from this build; FIXED the same morning (the user: "Yes, fix it"; `../wall/CHANGES.md`:
the pose now backs off by its own reach, 0.7 studs at most):** with a wall about 3 studs in FRONT of the camera,
`FpsViewModel`'s wall pull (`self._pull`, up to `GUN.PullMax` 1.4 studs, there so the barrel never pokes through a
wall) is applied to the Showcase inspect's pose too. The sniper's inspect then sits 1.4 studs nearer (Grip at
z -0.38) and fills the screen (`live_1112_first_person_wall_3_studs_ahead.jpg`; the hip view in the same spot:
`live_1112_first_person_hip_wall_3_studs_ahead.jpg`). The first-person polish build's switches change nothing
about it. It is the 2026-11-10 inspect's behaviour whenever the player stands against a wall. A fix would give the
show pose its own, shorter reach for the pull. The user decides.

**Seen, design as built:** the crosshair stays on screen during the inspect, as in first person, and the close-up
puts the gun on it.

## Not verified (owed)

- Hold V (the key itself) in third person; a hit, a reload and a swap during it, on screen. The rules are shared
  with first person and the cancel paths were seen for fire and for moving.
- Two players (what the other one sees is the 11-10 chest hold, unchanged).
- A phone or a pad in third person. Everything still owed from the 11-10 build.
- The user's own look at it ("I'll test it").

## Earlier: what was measured and tried before it was seen

- 2026-11-11: two playtests showed nothing (Studio behind the other windows: 0 frames; then 1-2 fps with the Mac
  out of memory after the spec runs). The numbers came from the spec's frame, which was wrong (above).
- 2026-11-11 22:03 EST, by the third-person polish session: the pose from the front in an Edit-mode preview with
  the real code and the user's R6 avatar (`captures/edit_preview_ak_left_look_1p45.jpg`, `..._right_look_3p40.jpg`):
  the body faces the camera, both one-piece arms fold across the chest and the gun sits in front of them. The R6
  arms look stiff (two blocks crossing); that is the R6 body, not this build.
- 2026-11-11 23:23 EST, the same session, live: **broken**, the camera 1.8 studs from the head in the open
  (`captures/live_sniper_*_boom_1p8.jpg`; debug `CloseUp = 1, Lower = 4.4, Shoulder = 3.2, Zoom = 4`). **Cause:**
  the Showcase inspect's field-of-view kick of -4 goes into the camera's zoom channel, and `CameraController`
  counts `zoom > 0.5` as firing, so ThirdFrame's fire view stacked its -7 boom on the close-up's -13
  (20 - 7 - 13 = 0). **Fix (2026-11-12 00:39 EST):** one hunk in `WeaponController.setInspectCamera`: for the
  Showcase inspect the kick is multiplied by `CameraController:GetFirstPersonBlend()`. Seen live on the morning of
  11-12 (item 1 above).
- That session also found its firing stance leaking into the inspect's pose and fixed that on its side.
- A Classic-style problem of the same kind exists and is left alone: `Style = "Classic"` sets a -3 kick and a -9
  boom in third person, which would stack with the fire view the same way. Classic is the rollback style.

## Switch and rollback

- Off, live: attribute `ThirdShow = false` on `Shared.Config.InspectConfig` (`rollback.lua` MODE "Switch"; "On"
  removes it). Or `Showcase.Third.Enabled = false` in the config.
- Round 2 only: `rollback_r2.lua` MODE "Scripts" (dry run first; its dry run answered "restore" for all six on
  2026-11-12 12:14Z). **Since 12:22Z the first-person wall fix (`../wall/`) has added two numbers to `InspectConfig`,
  so this script refuses until `../wall/rollback.lua` MODE "Scripts" has run first.** Or the numbers alone: `Lower` back to 2.0; `MinRoom` / `LetGoRoom` removed = no room rule
  (the code treats a missing `MinRoom` as always roomy).
  **Since about 22:10Z on 11-12 it also refuses for `WeaponController` and `CameraController`** (it gates on
  4123847596 / 1896546650 and the bug-fix batch's hunks are on top). The order is now: the batch's
  `reference/audit_cleanup/audit-gameplay/rollback.lua` first (it restores exactly those two checksums, and itself
  refuses unless every script of that batch is still at its after-checksum), then `../wall/rollback.lua`, then this
  one. `../wall/rollback.lua` is not affected (it gates on `FpsViewModel` and `InspectConfig` only), and neither is
  the switch.
  **And run it before the third-person polish build's.** That build regenerated `reference/tps_polish/rollback.lua`
  at 22:15Z: its "Scripts" mode had stopped since 12:20Z, because round 2 appended `closeUpRoom` to its `FollowRig`
  (safe, but no longer a rollback). It now takes its five `FollowRig` hunks out by text and leaves `closeUpRoom` in
  place. Checked in the live place at 22:18Z: the live `FollowRig` is that build's 719669457 plus one 884-byte block
  right before `return FollowRig`, nothing removed; and `closeUpRoom` only uses what `FollowRig` already had before
  that build (`profileHeight`, `CollisionProbe`, `CameraMath.forward`, `BOOM`). If theirs runs first, `FollowRig` is
  no longer 4232635294 and this script refuses (all or none): then use the numbers alone, or take `closeUpRoom` out
  by hand. Their dry run of the new file against the live place ran through at 22:23Z (their report: every result
  compiles, `closeUpRoom` stays, nothing written). Read from this side at 22:24Z: every script of theirs and of this
  build is at its expected checksum and both switches are on.
- All of the build out: `rollback.lua` MODE "Scripts" restores a script only if it is still exactly what the first
  build left. **Since the night of 2026-11-11 the first- and third-person polish builds have their own hunks in
  `WeaponController`, `CameraController`, `FollowRig` and `PuppetAnimator`, so it refuses, as it should.** Use the
  switch. To take this build's code out for good, roll those two builds back first (their own `rollback.lua`), or
  remove this build's dated hunks by hand.

## Things that happened

- **The live place after the lid sleep** (owed since the morning of 11-11): at 16:56 every one of the 1,885
  scripts in the recovery copy was byte-identical in the live place (0 changed, 0 gone; 14 new ones belong to the
  Update List build). The 44 scripts of the 11-10 build are therefore intact in the cloud.
- 11-11: the Mac ran out of memory during the on-screen attempt and Studio's MCP link dropped at 18:24 (the
  Assistant's WebSocket script hung). The playtest was already stopped and the lock released.
- 11-12 00:41 EST: the Mac's screen locked (the only display keep-awake was another session's and had ended) and
  ended every on-screen check of the night. The user unlocked it at 06:38 EST ("Unlocked, go").
- 11-12 morning: in the first playtest the duel's clock ran again about 5 minutes after `pausetimer on`, a ROUND
  DRAW respawned the player and the camera with it, in the middle of a first-person check: for a moment the wall
  pull above looked like a regression of the night's builds. It was not: the same spot with the wall behind showed
  the old pose.
- Lessons: on this 8 GB Mac the playtest comes before the spec runs, and Studio has to draw (front window: 60
  fps; behind the Claude app this morning: 15 fps, enough for stills and state). A frame check in a spec is only
  as good as its camera: feed it what the live camera is fed (the root's bottom, the real field of view), and
  compare one number with a live capture before trusting it.
