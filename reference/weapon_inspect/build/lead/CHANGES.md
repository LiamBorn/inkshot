# Weapon inspect build — lead record

**Status: BUILT in the WIP Studio place on 2026-11-10. Not published. Tests pass; a live server check passed.**
**Watched on screen on 2026-11-11** in two playtests. The user played in both and said: "Everything works". See
"On-screen check" below. Still owed: a published two-player test, the pad pill's `▼`, hold on the touch button,
a clear third-person view.

The user: "Build with recommended picks and then show me the plan within claude" (all ★ picks D1–D20 of
`../../PLAN.md` §8). Paused once mid-build at the user's word ("pause with what your your doing"), resumed on
"Resume build".

Three pieces: this one (the inspect itself), `../hud/CHANGES.md` (the `V Inspect` pill, the L key),
`../settings/CHANGES.md` (the LOBBY button in Settings).

## What the lead piece does

| Pick | Built |
|---|---|
| D1 Showcase sequence | `Shared/Characters/InspectShow` (new): four presets of keys, the monotone cubic of the 10-10 inspect, a small always-on drift, the settle. `InspectConfig.Style = "Showcase"`. |
| D3 length | Rifle 4.8 s, Long 5.0 s, Heavy 5.4 s, Pistol 4.2 s. Gun to preset: `InspectConfig.Showcase.Guns`; any other gun plays `DefaultPreset` (Rifle). |
| D4 sides | Left, top, right, underside (the keys). |
| D5 hold V | `WeaponController` keeps the Showcase clock. Key still down 0.22 s after a press, and the first side reached: the clock eases to a stop over 0.15 s, the gun sways a little, at most 8 s. `HoldInspect` / `ResumeInspect` tell the server. |
| D6 tap restarts | Decided as the key comes up. The first-person rig glides to the start in 0.28 s. Today's 0.5 s spacing stays. |
| D7 turn it yourself | Not built (the pick was "not now"). |
| D8 a hit ends it | HP drop on the local record: cause `Hit`, blend 0.16 s. Only in the Showcase style. |
| D9 moving / jumping | Do not end it; the gun keeps 40 % of the walk bob. |
| D10 pistol spin | One forward turn about the trigger guard (360° between 2.60 s and 3.22 s). |
| D11 shotgun pump | The left hand slides 0.24 studs back and forward before the right look (the model has no moving pump). |
| D12 gloves | `FpsViewModel` dresses both arm blocks: the avatar's arm colour, a dark glove block, a team-ink cuff. All of first person, as the pick says. |
| D13 others see it | `PuppetAnimator` + `Puppet`: the gun comes up level in front of the chest, the turn rides on top in the hand, the free arm goes to the gun, the head tips down. Remote puppets read `InspectEndsAt` and the new `InspectHoldAt`. |
| D14 camera | Field of view −4, no boom change; edges darken 16 % (`WeaponController/InspectVignette`, new). Both ease back with the gun. |
| D16 refused press | `WeaponController.InspectRefused: Signal<string>` (the blocker's name; never for the restart spacing). The pill's shake is the hud piece. |
| D18 sounds | Today's two clicks, at each preset's Flip and Settle times. The five own cues wait for the SFX plan. |
| D19 controls locked | Still refused. |
| D20 new models | Nothing to do yet (the six Blender guns are not in Studio). When they come in, add each to `Showcase.Guns`. |
| D2, D15, D17 | The hud and settings pieces. |

## How it works (for whoever opens this next)

- **One clock.** For a Showcase inspect `WeaponController` owns the clock (`inspectShow.Elapsed`), paces
  `InspectGate` with it (`InspectGate.Pace`) and pins the local puppet every frame
  (`"Inspect" { Elapsed, Preset, Weapon, Hold = true, Sway, SwayT }`). The Classic inspect is untouched and still
  runs on the animator's own clock.
- **First person.** `CharacterVisualController` passes `Show { Elapsed, Fade, Preset, Sway, SwayT }`, the gun's
  support point and the two colours into `FpsViewModel:Step`. `_stepShow` samples `InspectShow`, places the rig so
  the gun's centre is on its key, and `_placeArms` writes the two arm joints' **C0** (the Animator owns
  `Transform`): each arm block's front end sits on its hand point and the block points back at a shoulder below the
  screen. A snapped end (a shot, a zoom) returns in 0.10 s; a blended end follows the animator's fade.
- **Third person.** `Puppet.placeKid` reaches the right arm to a chest anchor (`Showcase.Chest`), the gun's Grip
  takes the anchor's angle, `applyInspectGun` turns the gun in the hand by `Kid.InspectGun`, and the left arm
  reaches its point on the turned gun by `Kid.InspectLeft`.
- **Server.** `beginInspect` uses the held gun's preset length. A hold only writes `InspectHoldAt` (seconds in);
  resume moves `InspectEndsAt`, then clears `InspectHoldAt`. A held inspect never expires by time; it resumes by
  itself after 8 s. Both kinds go through the existing `RequestWeaponAction` (no new remote).

## Scripts (checksum `h = (h*31 + byte) % 4294967296`)

| Script | Before | After |
|---|---|---|
| Shared.Config.InspectConfig | 3322501475 | 3241449204 |
| Shared.Characters.InspectShow | new | 1232428817 |
| Shared.Characters.InspectMotion | 3182986088 | unchanged |
| Shared.Characters.KidPoser | 201539133 | 561164081 |
| Shared.Characters.PuppetAnimator | 4025802440 | 2932164592 |
| Shared.Config.CameraConfig | 1536726632 | my part: `ViewModel.ArmSolver / ArmLook / Glove`. Live 70612663 also holds the camera-view build's later edit |
| Shared.Types.Keys | 2435065772 | 2175026744 |
| Shared.Types.Combat | 4126151015 | 3908177119 |
| Shared.Weapons.WeaponClient | 2627457334 | 14078491 |
| Shared.Input.KeyBinds | 1061161584 | 1388307240 (the Lobby key's hint text) |
| CharacterVisualController | 1539933172 | 498639834 |
| CVC.FpsViewModel | 3593887149 | 4291344517 |
| CVC.Puppet | 704603270 | 1454141443 |
| CVC.ViewGun | 408995289 | unchanged |
| WeaponController | 1059133028 | 1573479953 |
| WeaponController.InspectGate | 1922600000 | 378494817 |
| WeaponController.InspectVignette | new | 2096434553 |
| Menus.Model.FinalLayout | 1133295048 | 2633557442 (ONE line: the Lobby key's text; the camera-view build edits this file too) |
| WeaponService | 3503958675 | 833221792 |
| WeaponService.InspectRules | 2867326987 | 3503929027 |

Specs:

| Spec | Before | After | Result |
|---|---|---|---|
| Characters/InspectShow | new | 564391087 | 19 / 0 |
| Characters/PuppetAnimator | 2323573978 | 2217572014 | 39 / 0 (5 new) |
| Characters/TwoHandedHold | 2331119359 | 3204125177 | 10 / 0 (2 new, R15) |
| Avatars/AvatarRigR6 | 295888686 | 2853512960 | 23 / 0 (1 new, R6) |
| InputCamera/FpsViewModel | 988308454 | 4294754323 | 19 / 0 (4 new, on the real rigs) |
| Weapons/InspectGate | 1700706550 | 2714862960 | 27 / 0 (4 new) |
| Weapons/InspectServer | 452348914 | 3639605736 | 28 / 0 (4 new) |
| Weapons/Integration/InspectLive | 2905388570 | 2396130039 | 9 / 0 on a running server (1 new) |

Wider runs at the end, all three pieces in: Characters/ 230 / 0 / 1 skipped, InputCamera/ 232 / 0, Weapons/Zoom
13 / 0, Weapons/Melee 21 / 0, Hud/InspectPill 13 / 0, Hud/LobbyLeave 4 / 0, Menus/SettingsLobby 32 / 0,
Menus/SettingsFinal 31 / 0, MatchEnd/MatchServerLobbyKey 5 / 0, Menus/FinalRows 41 / 0, InputCamera/KeyBinds 31 / 0.
The helpers' own: Menus 305 / 0 / 2, MatchEnd/ 281 / 0, Hud/ 647 / 2 / 3 (the two are Hud/HudScreens "Pop look"
cases that read the editor camera; 37 / 0 with the camera level).

Run specs with `task.spawn` inside `execute_luau` and read `TESTS PASSED / FAILED ... [filter: X]` from the newest
`~/Library/Logs/Roblox/*Studio*_last.log`: a direct `RunDetailed` call makes the tool answer "Target is not
reachable".

## Measured, on the real code

- The motion (240 Hz): fastest turn 274.8 / 247.0 / 227.7 / 767.2 deg/s (Rifle / Long / Heavy / Pistol); it starts
  and ends exactly in the hip hold. These are the plan's numbers (275 / 247 / 228 / 767).
- First person, the real `AutoBlaster` and `Blaster` rigs stepped in Edit mode: at the long looks the gun's centre
  is on its key (error 0.0000 studs, 0.000°), each arm's front end is on its hand point (0.0001 studs) and points
  at its shoulder. A whole run at 60 fps: the AK's centre moves at most 0.053 studs and turns at most 4.57° a
  frame, the arm ends 0.062 / 0.099 studs; the pistol 0.122 studs, 12.76°. Afterwards the rig is exactly the
  template's again (both joints' C0 restored).
- Third person: R15 lands exactly on the chest anchor and the free hand on the gun (0.00 / 0.01 studs); R6 (the
  default avatar) ends 0.23 studs short of the anchor, as a one-piece arm must, with the barrel dead ahead and the
  free arm pointing at its place on the gun.

## On-screen check (2026-11-11, 05:59–06:17, two Quick TDM playtests)

The user took the controls in both runs (their own play, splats, gun swaps), so the scripted parts ran around them:
beats frozen with the DevBridge (`Inspect { HoldAt = t }`) whenever they were idle for 2.5 s, and the real V key
sent with the Studio input tool. A calm room came from the admin bar: `god`, `pausetimer`, `freezebots` (session
only). Captures: `captures/01..08`.

**Seen and measured**

- **Key row:** `V Inspect` in the Lobby pill's box. Its rim is white while an inspect plays. A refused press (V
  while zoomed) starts nothing and shakes the pill (it moved, and was at rest 0.1 s later): the real
  `InspectRefused` signal.
- **Gloves:** arm 204,142,105 (the avatar's own colour), cuff 255,63,158 (team ink), glove 48,52,63.
- **First person, frozen beats:** Long (sniper, left look: the plan's still), Pistol (left look, the finger spin),
  Heavy (RPG, left look), Rifle (AK, left and right look).
- **The real V key** (RPG, Heavy, 5.4 s), from a client logger:

  | What was pressed | What the game did |
  |---|---|
  | V | START; server `InspectEndsAt` in 5.37 s |
  | V held mid-play | HOLD begins 0.24 s later, at 1.98 s; server `InspectHoldAt` 1.94; clock stopped at 2.03 s, sway 1.00 |
  | V let go | hold ends; server `InspectEndsAt` in 3.40 s, `InspectHoldAt` nil |
  | a tap of V | RESTART (clock 3.37 → 0.02); server `InspectEndsAt` in 5.36 s |
  | nothing | END `Done` at 5.40 s |
  | V held from the start | HOLD begins at 0.73 s (the first side: holdFrom 0.70) |
  | a click during the hold | END `Fire`, snap; the shot left on that frame (Ammo 1 → 0); 0.25 s later the edge darkening is 0 and the field of view is back (76.5 → 79.1) |
  | HP 200 → 170 (written on the record) | END `Hit`, blend; server `InspectEndsAt` nil |

- **Edge darkening:** 0.155–0.16 while the gun is up, off by the Return beat.
- **Log:** no script error and no `[Security] Net.Schema` line in either run.
- **Settings in a match:** LOBBY left of RESET, RESET's art. Leaving through it went back to the lobby
  (`Studio trip ... ends (Quit)`).

**Notes**

- One click on LOBBY was followed by LEAVING... at once in my run. The press is wired once (`hookButton`, exactly as
  RESET) and a first press can only arm it (LEAVE?). Two of us were clicking in that window, so the second press was
  the other one. Not reproduced alone; Menus/SettingsLobby covers ask-first (32 / 0).
- The Ink AK looked blown out white: the equipped skin `InkAK_TidePool` has a Neon body, which blooms. Not the
  inspect.
- **A difference from the plan's video, left as it is** (the user: "Everything works"): on the AK the left glove
  sits under the middle of the gun, not on the front grip. First person takes the support point from the puppet
  (`Kid.Support.Points` / the muzzle formula); the plan's preview used palm points measured per gun, in the barrel
  frame at the Grip: AK (0, 0.16, −1.69), Burst (0, 0.33, −1.33), Shotgun (0, 0.13, −1.12), Sniper
  (0, 0.26, −1.05), RPG (0, −0.12, −1.59). To match the video: a `Support` per gun in
  `InspectConfig.Showcase.Guns`, preferred in `FpsViewModel._stepShow`.
- Third person was only glimpsed (the user switched CAMERA VIEW to 3rd person mid-run: the gun was up at chest
  height, turned). In Play the game's camera overrides the capture tool's camera, so no clear front view was taken.
- CAMERA VIEW: the Studio test profile had "Third" at the start of the second run. I set "First" for the captures
  and the run ended before I put it back.
- The input tool lagged 3–6 s per call. To test a cancel, hold V down first: the hold keeps the inspect open for up
  to 8 s.

## Not verified (owed)

1. `▼` drawing in the pill's font on a gamepad (hud piece).
2. Hold on the touch INSPECT button (`InputController:IsDown("Inspect")` is true for the keyboard: confirmed above).
3. A clear third-person view, and a published two-player test (Studio's is not the live game).

## Left simpler than the plan, on purpose

- Third person always sends the free hand to the handguard point on the turned gun, not to the "under the
  receiver" point. On R6 the arm cannot reach it while the gun points right; it points toward it.
- The edge darkening is four gradient strips (the game's CrateOverlay way), not a picture. Same look, no upload.
- The arm solver writes the joints' C0, not `Transform` (the plan's step 1 check: the Animator owns Transform).
- `ViewModel.ArmSolver = false` keeps the motion and lets the arms ride rigidly with the rig (it used to mean
  "nothing shows", which would have been a trap as a switch).

## Switches and rollback

- `InspectConfig` attribute `Style` = `"Classic"`: the 10-10 inspect (3.0 s, rigid, no hold, no hit cancel).
- `FpsViewModel` attributes `ArmLook` = `"Grey"`, `ArmSolver` = `false`.
- `rollback.lua` (this folder): `MODE = "Switches"` sets the first two; `MODE = "Scripts"` restores every script
  and spec from `ServerStorage.WeaponInspect_Rollback` (24 copies), each only while its live checksum equals the
  after value above, and all or none. Dry-run in Studio on 2026-11-10: 21 restores, 3 removals, the FinalLayout
  line found. Never run for real.
- The before copies of `InspectGate.spec`, `InspectServer.spec` and `InspectLive.spec` were rebuilt by reversing
  this build's edits; each matches the checksum read before the first edit.

## Things that happened

- **Paused mid-edit**: `CharacterVisualController` called `puppet:GetGunSupport()` before `Puppet` had it. Fixed
  first on resume.
- **The user playtested during the build** (20:33–20:41): with the client half in and the server half not yet,
  the server's validator refused `HoldInspect` / `ResumeInspect` and logged `[Security] Medium Net.Schema` for the
  user's own account (score 25.6, "Watch"). The server half went in right after; the same requests pass the live
  spec now. If the Security score is kept across sessions, it wants a look.
- **Another session shares the place**: the camera-view (MatchView) build edits `CameraConfig`, `FinalLayout`,
  `SettingsLayout`, `SettingsConfig`, `SettingsController`, `CameraController`, `FirstPerson`. Both builds apply
  hunks to live sources and restore a script only at its own after-checksum. The place-wide playtest lock is
  `reference/admin_dashboard/build/.playtest_lock`; this build's `.studio_lock` is only for its own three agents.
- `InspectGate.Pace`: paced to its end, the clock reads 1 ms past Duration, because a server-time clock
  (about 1.8e9 s) rounds `now - StartedAt` to 2.4e-7 s and "exactly Duration" could miss for a frame.
- **Lid closed, Studio closed (2026-11-11)**: the Mac's lid was shut at 06:24:50 (`pmset -g log`: Clamshell Sleep),
  in the middle of the camera-view session's playtest, and opened at 07:00:34. On waking, Team Create dropped the
  session (`Exceeded TimeAsleepDisconnectThreshold`), Studio wrote
  `~/Library/Application Support/Roblox/RobloxStudio/AutoSaves/116196356143708_AutoRecovery_9.rbxl` (07:00:41) and
  quit (about 07:04). The Studio log shows these as 11:25–11:29Z: its clock stops while the Mac sleeps.
  The network the Mac woke on answers for roblox.com with a Fortinet certificate (as on 10-21), so the place could
  not be reopened there.
  **Checked offline against that recovery copy** (`tools/rbxl_scripts.mjs` + `tools/check_recovery.py`, no Studio):
  all 44 scripts and specs of the three pieces match their recorded after-checksums (lead 19 + 8 specs, hud 12,
  settings 5), `CameraConfig` holds this build's `ArmSolver / ArmLook / Glove` next to the camera-view build's
  `MatchThird`, the KeyBar (`LastPill = Inspect`, `InspectBtn`, hidden `LobbyBtn`) and Settings
  (`LobbyButton`, `LobbyConfirm`, `Footer.Lobby`) templates are as built, and the rollback folders hold 24 / 11 / 5.
  **The live (cloud) place, 2026-11-11 16:56:** the place was open again. Every one of the 1,885 scripts in the
  recovery copy is byte-identical in the live place (0 changed, 0 gone; the 14 new ones are the Update List build's),
  so all 44 scripts of this build are intact in the cloud. Nothing was lost to the lid sleep.
- **Third person, the player's own view (2026-11-11)**: built on top of this piece; see `../third/CHANGES.md`.
- **The bug-fix batch changed one of this piece's specs (2026-11-12)**: `Tests.Weapons.InspectServer.spec` is now
  **35413256** (25585 B; this build left 3639605736, 25508 B). The batch's server session (audit-server, batch D4)
  moved the anti-cheat numbers to a server-only module
  (`ServerScriptService.Server.Services.SecurityService.SecurityConfig`, 3778025639, 19168 B), so the spec's one
  require line (line 29) points there instead of `ReplicatedStorage.Shared.Config.SecurityConfig`. They asked here
  first; the OK had two conditions (the new module lands first, `Weapons/InspectServer` runs after) and both were
  met: 28 / 0 / 0 on the live code (their run). Checked from this side at 21:36Z: the live spec and the new module
  have those checksums, and their `before/` and `after/` copies of the spec differ by exactly that line.
  - `rollback.lua` (MODE "Scripts") now says CHANGED SINCE for this spec and stops, which is right: roll their
    batch back first (`reference/audit_cleanup/audit-server/rollback.lua`, written when they finish; their before
    copy `reference/audit_cleanup/audit-server/before/ServerStorage.Tests.Weapons.InspectServer.spec.lua` is
    3639605736).
  - The copy this build keeps in `ServerStorage.WeaponInspect_Rollback` (452348914, the spec before the inspect
    build) still requires the shared `SecurityConfig`. Their lead plans to remove that shared module once no reader
    is left; after that, a spec restored from this copy needs the same one-line change before it can run.
  - `tools/check_recovery.py` holds the 11-11 checksums, so it prints DIFFERENT for this spec (as it does for every
    script the later rounds changed).
  - Studio had quit in a Mac sleep again (about 14:27Z) and was reopened later. At 21:36Z the later rounds' scripts
    are byte-identical in the live place (InspectConfig 3955580104, InspectThird 4165631328, WeaponController
    4123847596, CameraController 1896546650, FollowRig 4232635294, FpsViewModel 2739291031, InspectThird.spec
    3123757708, FpsShowWall.spec 2696487681) and the six rollback folders hold 24 / 11 / 5 / 5 / 6 / 2. The
    batch's other announced edits to this build's files (CameraController, WeaponController,
    CharacterVisualController, Menus, SettingsFinal) had not landed yet.
- **The same batch is on top of `WeaponService`, and its rollback has to run before this one (2026-11-12, read
  22:39Z).** The live `WeaponService` is **1855584495** (109605 B; this build left 833221792, 109169 B). The
  contract keeps only the inspect path in it hands-off (`InspectRules`, BeginInspect / HoldInspect / ResumeInspect),
  and their three hunks are outside it: the `SecurityConfig` require (D4), and in the fire path a clamp so a shot's
  ClientTime is never ahead of the server's (D2). Checked against their `before/` and `after/` copies: 2 lines out,
  8 in, none mentioning Inspect; the counts of `Inspect` (134), `InspectRules` (17), `InspectEndsAt` (18) and
  `InspectHoldAt` (16) are unchanged, and `InspectRules` (3503929027) and `InspectGate.spec` (2714862960) are as this
  build left them.
  - `rollback.lua` (MODE "Scripts") therefore says CHANGED SINCE for `WeaponService` as well and writes nothing. That
    is the protection, not a nuisance: **do not put `WeaponService_before` or the `InspectServer.spec` copy back by
    hand.** Both stored copies read config the batch has moved to the server:
    `ReplicatedStorage.Shared.Config.SecurityConfig` is gone from the place (seen 22:39Z; the server copy replaced
    it), and their next change ("shared #3", after a Studio restart) moves `WeaponConfig.Framework.Validation` (all
    but `IntervalTolerance`) and `NetworkConfig.MaxMuzzleOffset` to
    `ServerScriptService.Server.Services.SecurityService.ValidationConfig`. `WeaponService_before` (3503958675)
    reads `NetworkConfig.MaxMuzzleOffset + VALIDATION.MuzzleSlack` when it is required, so restored on its own it
    would stop the server from starting.
  - The order, told by audit-server and agreed: **their rollback first** (`reference/audit_cleanup/audit-server/`;
    it puts the Shared fields, the shared module and `WeaponService` 833221792 back), **then this build's**. They do
    not touch the copies in `ServerStorage.WeaponInspect_Rollback`. Their rollback is one all-or-none run (their
    words, 22:4xZ): `rollback_run.lua` dry-runs every job before applying any (79 on 11-12, `WeaponService` among
    them), refuses to start unless the shared `SecurityConfig` is back at 1549596653 (their lead's backup), and gets
    the reverse of "shared #3" added to the same run. So `WeaponService` never comes back alone.
  - The switches are not affected (`InspectConfig` attribute `Style = "Classic"`, `FpsViewModel` attribute
    `ArmLook = "Grey"`).
