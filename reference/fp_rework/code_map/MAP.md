# FP rework — code map of today's game (fp-code-map, 2026-10-20)

What the first-person rework touches in the WIP place today: files (place paths), key functions, real numbers,
and where each new feature plugs in. **Read-only work.** Roblox Studio was not connected (checked 2026-10-20 at the
start of this session; `list_roblox_studios` returned none), so every fact comes from the local script mirrors under
`reference/`; each section says which copy and which date it used. Things that may have changed since a copy are in
each section's *Unverified* list and in §9.

How to read it: **At a glance** (the numbers to quote) → §0 copies → §1 Camera → §2 View gun + animation → §3 Weapons →
§4 Crosshair → §5 Movement / anti-cheat / bots / maps → §6 Input → §7 Owner decisions → **§8 Hooks table** → **§9 Unverified**
→ **§10 Risks**. "(inferred)" = arithmetic or reading, not stated in code. Line numbers are in the copy named for that file.
Risks and recommendations (★) for the plan are in `reference/fp_rework/notes/fp-code-map.md`.
The section texts were written by seven read-only helpers and checked by fp-code-map; their raw files stay in
`code_map/parts/` (same content).

## At a glance (the numbers the plan should quote)

| Area | Today (copy date) | Where |
|---|---|---|
| FP availability | **Studio-only**: `CameraConfig.FirstPerson.StudioOnly = true`; live games always third person; Settings row hidden live (10-18) | CameraConfig:319 → `FirstPerson.allowedView` :91, `CameraController.stepFollow` :537, `SettingsLayout.isRowShown` |
| FP camera | eye feet + 3.45 (+0.35 fwd), springs ω 40 / 26; blend 9/s (95 % in 0.33 s); FOV = setting + 38° h (82 → 120° h / 88.5° v, cap 125); lean 3° strafe / 5° turn / max 8°; bob 0.08 studs at 3 steps/s (full at 24 studs/s); **no FP landing dip, no FP sensitivity, pitch −60.2°…+65.9° shared** (10-18) | `CameraController.FirstPerson`, `CameraConfig.FirstPerson` |
| Forced 3rd person | squid / swim (`SetFormProfile`), Super Jump flight, boom keys "Emote" / "Lobby"; death cam, match end, showroom leave Follow mode; map + admin spectate overwrite the camera but stay "FP" underneath | `FirstPerson.wanted` :99 |
| FP gun | the puppet's own held clone placed on `CameraController.Rendered` (Camera+1) with one BulkMoveTo; Offset (1.05, −1.15, −1.75), HipAngles (2, 6, 7)°, ADS (0, −1.25, −2.9); layers bob / run carry / inertia (ω 11 ζ 0.5) / look sway / breath / reload pose / wall pull; **no arms, no fire kick, no draw, no sprint pose** (10-18) | `CharacterVisualController.ViewGun` |
| 3rd-person animation | 100 % procedural (no AnimationTracks): PuppetAnimator → KidPoser → AvatarRig (IK) → one BulkMoveTo; each client poses every remote puppet from the replicated root; aim relayed at 20 Hz (no smoothing); **slide not replicated**; no reload / draw pose | `Shared.Characters.*`, CVC |
| Guns | AK 600 RPM / 30 mag / 160 studs/s; Burst 3 × 0.07 s + 0.3 s / 24; Shotgun 8 pellets 7° / 0.6 s / 6; Sniper charge 0.55 s + bolt 0.35 / 5, hitscan 56–138; RPG 1 round / 2.0 s reload / 82 studs/s; Pistol semi 0.15 s / 12; grenade 50 ink + 10 s cooldown; melee F 70 dmg 2.6 studs; switch 0.3 s (10-13..10-16) | `WeaponConfig`, `SubWeaponConfig`, `MeleeConfig` |
| Shot origin | root-based gameplay muzzle = chest (feet + 4.2) + 1 right + 2 fwd, converged on the camera-ray aim point; never the eye or view gun. In FP ≈ 0.75 up / 1 right / 1.65 ahead of the eye; visible AK tip ≈ 3.8 studs out bottom-right. Server accepts origin ≤ 8.32 studs from chest history (+ ≤ 36-stud velocity carry) (10-14/15) | `WeaponController.getAimSolution` :443, `WeaponService.validateOrigin` :1364 |
| ADS / zoom | per-gun FovKick added in **vertical degrees** → FP zoom weaker (AK ×1.29 vs ×1.43, sniper ×1.81 vs ×2.76); RMB hold / L3 toggle / touch ZOOM; **no scope overlay anywhere** (10-15) | `Shared.Weapons.Zoom`, `WeaponController.applyPresentation` :765 |
| Recoil | camera only: Shotgun 0.014, RPG 0.03, Sniper 0.005 (≈ 0.74° / 1.58° / 0.26° peak); AK / Burst / Pistol 0; recoil moves the real aim (10-13) | `WeaponController.handleShot` :1490, `CameraEffects` |
| Crosshair | Trythis rig: 6 per-class shapes (Rifle cross Rest 25, Pistol 17, Sniper "( · )" ±97 / ±70 zoomed, RPG ring r 19, Shotgun ring r 30, SMG unused); bloom only from air + firing (walking adds 0); squid tilt 20°; ink **arc** live (x 21–33 px right of centre); hit ticks from server `CombatFeedback` (150–250 ms late) (10-19) | `CrosshairRig`, `CrosshairConfig` |
| Movement | custom velocity driver on PreSimulation (no Humanoid control), bots on the same core at 30 Hz; run **24** (only ground speed), accel ≈ 0.13 s; jump 33.6 → apex 5.69 / 0.67 s air; gravity 100; air steer cannot exceed 24; swim 47.2; slide 0.45 s ×1.6 (38.4), cooldown 1.6 s, jump ends it; melee **no lunge**; pads 40 studs (89.4 up) TestingMap only (10-14) | `MovementController`, `MovementCore`, `PlayerConfig`, `SlideConfig` |
| Anti-cheat | 30 Hz samples; 0.5 s run limit 37.2 (report); **2 s sustained > 31.2 on dry ground → pull-back** + flag drop; teleport ≈ 18 studs/tick; Flight = 1.5 s airborne > 3 studs; grants `GrantSlide` / `GrantLaunch` / `GrantGrace`; Teleport + Flight = hard evidence toward a kick (live only) (10-14) | `MovementValidator` |
| Input | Shift = squid (both); C / LCtrl / LB slide; F / R3 melee; L3 zoom; **no free pad button**; free keys in a match Q, E, T, Y, U, I, O, H, J, N, CapsLock, MMB, F1–F5, F8; InputBindings errors on any clash at load; Coverage spec forbids keyboard-only actions (10-16/18) | `InputConfig`, `InputBindings`, `KeyBinds` |
| Owner picks to respect | FP Studio-only (user 10-11, bug #8; reconfirmed 10-15 D4) → this plan **reverses it on the user's 10-20 ask**, keep `StudioOnly` as the rollback; showroom 3rd person over FP arms (10-08 S2); inspect = one motion for all guns (10-10 I5 A); live CrosshairRig + hit colours (10-16 D19); no RELOADING / LOW INK text (10-12); ink arc (10-19); Reduce Motion ignored game-wide (10-12) | §7 |

## 0. Which copy each fact comes from

Newest **full** mirror: `reference/weapons_redesign/code/mirror/` (2026-10-13, 1345 scripts). Caution: its files dated 18:40
were pulled *before* that evening's passives push, so for WeaponService / WeaponController / Arsenal / ArsenalPredictor /
BombService / ScreenPolicy / InputRouting the live 10-13 copies are the short-named files in `weapons_redesign/code/new/`
(checksums in `weapons_redesign/effects/CHANGES.md` and `build/CHANGES.md`). Later **partial** pulls/pushes override it per
script. md5 = first 8 hex of the copy used; "same" = byte-identical to the 10-13 full mirror.

| Script (place path, shortened) | Copy used (under `reference/`) | Date | vs 10-13 mirror |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.CameraConfig` | `lobby_camera/code/new/` (pushed, md5 6d41d14d) | 10-18 | changed (PassTag, "Lobby" boom key) |
| `…Client.Controllers.CameraController` | `lobby_camera/code/new/` (pushed, md5 023fb808) | 10-18 | changed (AddLook, PassTag) |
| `…CameraController.FirstPerson` | `lobby_camera/before/` (md5 2618a5d5) | 10-18 | same |
| `…CameraController.ModeRigs` / `FollowRig` / `CameraEffects` / `CameraMath` / `CollisionProbe` / `Subject` | `lobby_camera/before/` | 10-18 | same |
| `…CameraController.AimSolver` | `admin_dashboard/build/agents/movement/after/` | 10-14 | changed (3-arg `deviceStrength`) |
| `…CameraController.AimTargets` | `weapons_redesign/code/mirror/` | 10-13 | — |
| `ReplicatedStorage.Shared.Config.SettingsConfig` | `lobby_camera/code/mirror/` (md5 148ae155) | 10-18 | changed (13 InkShot fields, 10-15) |
| `…Menus.Model.SettingsLayout` | `settings_inkshot/build/code/mirror/` | 10-15 | **pre-push** copy (the pushed one is not on disk) |
| `…Menus.Screens.SettingsInkShot` / `InkShotLayout` | `settings_inkshot/build/code/new/` / `teleport_inkshot/build/camera-input/after/` | 10-15 / 10-16 | new 10-15 |
| `ReplicatedStorage.Shared.Weapons.Zoom`, `.WeaponClient` | `settings_inkshot/build/zoom/after/` | 10-15 | changed |
| `…Controllers.WeaponController` (+ `AimSettings`) | `settings_inkshot/build/zoom/after/` (md5 e033b2d5) | 10-15 | changed (passives 10-13, melee 10-14, zoom 10-15) |
| `ReplicatedStorage.Shared.Config.WeaponConfig` | `admin_dashboard/build/agents/weapons/pull/` (md5 b5ea3283) | 10-14 | same |
| `ReplicatedStorage.Shared.Config.SubWeaponConfig` | `gameplay_hud_new/build/server/after/` | 10-16 | changed (`GrenadeCooldown` 10) |
| `ReplicatedStorage.Shared.Weapons.Arsenal` / `WeaponTuning` | `admin_dashboard/build/agents/weapons/pull/` (md5 3f7662cd) | 10-14 | changed (passives, TopUp) |
| `ServerScriptService.Server.Services.WeaponService` (+ `FireValidator`) | `gameplay_new_live/melee/live_after/` / `admin_dashboard/…/pull/` | 10-14 | changed |
| `…Services.ProjectileService` (+ `Simulator`, `HitHistory`) | `admin_dashboard/build/agents/weapons/pull/` | 10-14 | same |
| `…Rendering.ProjectileRenderer` / `.ShotVfx` / `ShotVfxConfig` | `weapons_redesign/code/mirror/` | 10-13 | — |
| `…Controllers.FXController` (+ `SpeedLines`, `ScreenFx`, `FeedbackMap`) | `gameplay_new_live/slide/after/` (children: 10-13 mirror) | 10-14 | changed (slide burst) |
| `…Controllers.CharacterVisualController` | `lobby_camera/code/new/` (pushed, md5 9aa0c045) | 10-18 | changed (unarmed walkers) |
| `…CharacterVisualController.ViewGun` / `Puppet` / `AvatarKid` / `Binder` | `lobby_camera/code/mirror/` (ViewGun md5 2f9df59a) | 10-18 | same |
| `ReplicatedStorage.Shared.Characters.PuppetAnimator` / `KidPoser` | `lobby_camera/code/new/` (pushed) | 10-18 | changed (+Unarmed) |
| `ReplicatedStorage.Shared.Characters.AvatarRig` / `InspectMotion`, `Config.CharacterVisualConfig` | `weapons_redesign/code/mirror/` | 10-13 | — |
| `…UIController.MatchHud.Screens.CrosshairRig` / `Shared.Config.CrosshairConfig` | `gameplay_hud_trythis/build/arc/code/` (pushed 80150 B / 15610 B) | 10-19 | changed (ink arc) |
| `…MatchHud` / `…MatchHud.Screens.GameplayScreen` | `gameplay_hud_trythis/build/feed/code/` (pushed) | 10-19 | changed |
| `…Controllers.MovementController` | `lobby_camera/code/mirror/` (md5 e8d05044 = `gameplay_new_live/slide/after/`) | 10-18 | changed (slide 10-14) |
| `ReplicatedStorage.Shared.Movement.MovementCore` / `KidMovement` / `GroundModel` / `CharacterDriver` … | `admin_dashboard/build/agents/movement/after/` | 10-14 | changed (admin scales) |
| `ReplicatedStorage.Shared.Movement.Slide`, `Config.SlideConfig` | `gameplay_new_live/slide/after/` | 10-14 | new |
| `ReplicatedStorage.Shared.Config.PlayerConfig` | `teleport_inkshot/build/camera-input/before/` (md5 8dc54cf0) | 10-16 | same |
| `ServerScriptService…MovementValidationService` + `.MovementValidator` | `gameplay_new_live/slide/after/` | 10-14 | changed (slide grant) |
| Melee (`MeleeConfig`, `MeleeMath`, `MeleeMotion`, `WeaponService.Melee`) | `gameplay_new_live/melee/{new,pull}/` | 10-14 | new |
| `ServerScriptService.Server.Bots.*`, `SuperJumpService.*`, `Shared.Maps.MapValidator.*` | `weapons_redesign/code/mirror/` (BotConfig: `remove_test_arena/delete/after/` 10-18) | 10-13 | — |
| `ReplicatedStorage.Shared.Config.InputConfig` | `lobby_camera/code/mirror/` (md5 47f03111 = 10-16 copies) | 10-18 | changed (HUD + map keys 10-16) |
| `…Controllers.InputController` / `.InputProcessor` | `lobby_camera/code/new/` (pushed) | 10-18 | changed (menu look) |
| `…InputController.InputBindings` | `lobby_camera/code/mirror/` | 10-18 | changed |
| `ReplicatedStorage.Shared.Input.KeyBinds`, `…KeyBindsController` | `teleport_inkshot/build/camera-input/after/`, `gameplay_hud_new/build/input/pull/` | 10-16 | new 10-15 |
| `…Controllers.MobileController`, `Shared.Config.TouchConfig` | `lobby_camera/code/mirror/`, `gameplay_hud_new/build/input/pull/` | 10-18 / 10-16 | changed |
| `ReplicatedStorage.Shared.Config.FXConfig` (quality tiers) | `weapons_redesign/code/mirror/` | 10-13 | — |

## 1. Camera — CameraController, FirstPerson, CameraConfig, StudioOnly gate, FOV, ADS zoom, forced 3rd person, speed lines, look input

Read-only map, 2026-10-20. Studio not connected: every fact is from local mirrors. Paths below are under `reference/`.

### 1.0 Copies used

| Script (place path) | Copy used | Date | Why / check |
|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController` | `lobby_camera/code/new/…CameraController.lua` (45763 B) | 10-18 12:40 (pushed, CHANGES checksum 1114629606) | newest; `lobby_camera/before` = `admin_dashboard/build/agents/movement/after` (md5 8aad7280, 10-14); the 10-18 diff only adds PassTag exclusion, `AddLook`, `scriptedLook` |
| `…CameraController.FirstPerson` | `lobby_camera/before/` (10306 B) | 10-18 | = 10-13 mirror (same size); no later copy |
| `…CameraController.FollowRig` / `ModeRigs` / `CameraEffects` / `CameraMath` / `CollisionProbe` / `Subject` | `lobby_camera/before/` | 10-18 | unchanged since 10-07 (same sizes in every mirror) |
| `…CameraController.AimSolver` | `admin_dashboard/build/agents/movement/after/Client.CameraController.AimSolver.lua` (15548 B) | 10-14 | NOT the 10-13 mirror (14702 B): the live CameraController calls `AimSolver.deviceStrength(device, enabled, adminAim)` (3 args) = the 10-14 version |
| `…CameraController.AimTargets` | `weapons_redesign/code/mirror/` (4289 B) | 10-13 | newest |
| `…CameraController.AdminSpectate` | `admin_dashboard/build/live/movement/after/` (18895 B) | 10-14 20:45 | newest |
| `ReplicatedStorage.Shared.Config.CameraConfig` | `lobby_camera/code/new/` (20589 B) | 10-18 (pushed, 740440295) | diff vs before: `Collision.PassTag`, `ThirdPersonBoomKeys` += "Lobby" |
| `ReplicatedStorage.Shared.Config.SettingsConfig` | `lobby_camera/code/mirror/` (4321 B) | 10-18 | includes the 13 InkShot fields (10-15) |
| `…Controllers.SettingsController` / `DataService.SettingsSchema` | `settings_inkshot/build/code/mirror/` | 10-15 | |
| `…UIController.Menus.Model.SettingsLayout` | `settings_inkshot/build/code/mirror/` (12597 B) | 10-15 16:09 = **pre-push**; the 10-15 push added rows for the 13 new fields (coordinator/CHANGES.md:41); no post-push copy on disk |
| `…Menus.Model.InkShotLayout` | `teleport_inkshot/build/camera-input/after/InkShotLayout.lua` (13495 B) | 10-16 | only the Map hint differs from `settings_inkshot/build/code/new` |
| `…Menus.Screens.SettingsInkShot` (live binder, `Design = "InkShot"`) | `settings_inkshot/build/code/new/SettingsInkShot.lua` | 10-15 | |
| `…Menus.Screens.SettingsClassic` / `SettingsDesigner` | `settings_inkshot/build/code/mirror/` | 10-15 | rollbacks |
| `ReplicatedStorage.Shared.Weapons.Zoom`, `…WeaponController` (+ `.AimSettings`) | `settings_inkshot/build/zoom/after/` | 10-15 | |
| `ReplicatedStorage.Shared.Config.WeaponConfig`, `Shared.Weapons.ShotMath`, `InspectConfig`, `FXConfig`, `PlayerConfig` | `weapons_redesign/code/mirror/` | 10-13 | |
| `…Controllers.InputController` / `.InputProcessor` | `lobby_camera/code/new/` | 10-18 (pushed) | |
| `ReplicatedStorage.Shared.Config.InputConfig` | `lobby_camera/code/mirror/` | 10-18 | |
| `…Controllers.CharacterVisualController` | `lobby_camera/code/new/` | 10-18 (pushed) | |
| `…CharacterVisualController.ViewGun` | `lobby_camera/code/mirror/` | 10-18 | |
| `…Controllers.MovementController` | `lobby_camera/code/mirror/` (md5 e8d05044 = `gameplay_new_live/slide/after`) | 10-18 | |
| `…Controllers.FXController` | `gameplay_new_live/slide/after/FXController.lua` | 10-14 | newest (slide burst) |
| `…FXController.SpeedLines` | `weapons_redesign/code/mirror/` (13262 B) | 10-13 | |
| `…Controllers.MapController` | `gameplay_hud_trythis/build/minimap/code/MapController.lua` | 10-19 | |
| `…Controllers.LobbyController.LobbyWalk` | `lobby_camera/code/new/` | 10-18 | |
| `…Controllers.EmoteController` | `gameplay_hud_new/build/input/pull/Client.EmoteController.lua` | 10-16 | |
| `ReplicatedStorage.Shared.Config.SlideConfig` | `gameplay_new_live/slide/after/SlideConfig.lua` | 10-14 | |

Line numbers below are in the copy named for that file.

---

### 1.1 `CameraController` (src: lobby_camera/code/new/…CameraController.lua, 10-18)

Scriptable third-person rig (INKWAVE cameraRig.js port). Forces `camera.CameraType = Scriptable` every frame (`:636-638`). Owns yaw/pitch (radians; +yaw turns left, +pitch up). Dependencies: InputController, SettingsController.

#### Modes (`type Mode`, `:116`; `SetMode` `:852`)
| Mode | Who sets it | Blend into it (`CameraConfig.Blend`, easeInOutCubic) |
|---|---|---|
| `Follow` (default; first person lives INSIDE it as a blend) | DeathCam give-back (`SetMode("Follow", instant)`), LobbyWalk, LobbyView, Showroom (restores previous), Menus `setLobbyCamera(false)` | from Spectate 0.7 s, from Scripted 0.6 s, from Overview 0.45 s; `instant=true` = cut + `fovKick, zoom = 0` |
| `Spectate` (death cam) | `UIController.MatchHud.DeathCam` (`:176`; only takes the camera from Follow) | 0.55 s |
| `Overview` (end-of-match crane / old lobby) | `MatchEndShow` Judge (`:1259`), `UIController.Menus.setLobbyCamera` (`Menus:1077-1090`, when presentation.LobbyCamera) | 1.2 s |
| `Scripted` (someone else writes the camera) | LobbyWalk (walker gone / showroom), LobbyView pedestal, Showroom `Suspend`, MatchEndShow MVP/Lineup | — (CameraController only tracks `camera.CFrame` / `FieldOfView`, `:646-653`) |

There is **no per-frame mode chooser**: `mode` changes only through `SetMode`; `onRenderStep` (`:624`) dispatches: Scripted → track & return (no `Rendered`); Follow → `stepFollow` (`:510`); Spectate → `stepSpectate` (`:551`); else `stepOverview` (`:596`). First vs third person is decided every Follow frame inside `stepFollow` (see 1.2).

#### `onRenderStep(frameDt)` order (`:624-709`)
1. `dt = clamp(frameDt, 0, Follow.MaxFrameDt 0.1)`; `frameIndex += 1`.
2. look scale = product of all `SetLookScale` keys, damped (`Zoom.LookSmoothing` 8/s) (`:631-635`).
3. `refreshExclusions` (characters, bots folder, subject model, `CameraPass`-tagged instances; every 0.25 s) (`:261-295`).
4. `resolveSubject` (explicit `SetSubject` root else `LocalPlayer.Character.HumanoidRootPart`; new subject → `onNewSubject` resets yaw to the root's facing, pitch to `Pitch.Initial` −5.73° (first) / `Pitch.Respawn` −6.88°, `followRig:Reset()`, `FirstPerson.reset` — **not** the FP Blend) (`:343-373`).
5. `lookDelta = InputController:ConsumeLookDelta() + scriptedLook` (`:641`).
6. `CameraEffects.stepRecoil`, `stepShake`.
7. Mode step → `(cframe, focusPoint)`.
8. FOV (`:669-674`): `h = SettingsController:GetValue("FieldOfView")`; in Follow `h = FirstPerson.fov(h, firstPerson.Blend)`; `v = CameraMath.horizontalToVerticalFov(h, 16/9) + (fovKick − zoom) * 0.8`.
9. Mode blend (`:675-695`): `From:Lerp(cframe, easeInOutCubic(t/Duration))`, FOV lerped, lens kept `SafetyMargin 0.5` in front of geometry seen from `focusPoint`.
10. Shake: `applyShake(cframe, shake.Time, trauma² × CameraShake setting)` (`:696-697`) — applies in FP too.
11. `fov = clamp(fov, 1, 120)`; write `camera.CFrame`, `camera.Focus = CFrame.new(focusPoint)` (in FP the focus is the 3rd-person pivot, not the eye), `FieldOfView` only if changed > 0.01 (`:700-704`).
12. `updateCrosshair()` (`:607`, Follow only: camera ray `AIM.RayLength 280` → `AimSolver.findCrosshairTarget` → `crosshairTarget`).
13. `CameraController.Rendered:Fire(cframe, dt)` (`:708`).

#### `stepFollow` (`:510-547`)
`feet = Subject.feetPosition(root, feetOffsetOverride)`; velocity = `AssemblyLinearVelocity` (anchored → frame difference); `lastGrounded = probeGrounded` (spherecast r = min(0.9, h×0.8), tolerance 0.75; `:376`); `applyLook` (`:456`: aim assist friction/tracking/magnetism, `stepFlight`, wrap yaw, clamp pitch −60.16°..+65.89°); `followRig:Step` (always runs, keeps springs warm); FOV kicks: `fovKick = damp(fovKick, output.AutoKick + widen, 5)`, `zoom = damp(zoom, narrow, 8)` where widen/narrow = sum of positive / −negative `SetFovKick` keys (`:318-328`, `:530-532`). Then first person (`:537-546`):
```lua
local view = FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO)   -- :537 (spec pins this exact string)
local wanted = FirstPerson.wanted(view, profile, flight.Active, boomModifiers)            -- :538
local first = FirstPerson.stepBlend(firstPerson, dt, wanted)                              -- :539
if first <= 0 then FirstPerson.reset(firstPerson); return output.CFrame, output.Pivot end
local eye = FirstPerson.stepEye(firstPerson, dt, root.Position, feet, velocity, yaw, cast) -- :544
local feel = FirstPerson.stepFeel(firstPerson, dt, velocity, yaw, lastGrounded)           -- :545
return FirstPerson.compose(output.CFrame, eye, yaw, pitch, recoilKick, first, feel), output.Pivot
```

#### Public API (line)
`GetCamera` 788 · `GetYawPitch` 792 · `GetAimRay` 796 (from `renderedCFrame`, origin moved by `AimSolver.aimStart`) · `GetAimPoint(maxDist, ignore?)` 801 (magnetism onto a hostile capsule → RaycastResult nil) · `SetSubject` 833 · `SetSubjectFeetOffset` 840 (slide dip) · `GetMode` 847 · `SetMode(mode, instant?)` 852 · `SetSpectateTarget` 898 · `SetFormProfile("Kid"|"Squid"|"Submerged")` 910 · `SetBoomModifier(key, studs?)` 917 · `SetFovKick(key, kick?)` 927 · `SetLookScale(key, scale?)` 938 · `GetZoomLookScale(kick)` 950 (uses FP-widened base in Follow) · `AddRecoil` 962 · `AddShake(amount, pos?)` 967 · `SetFlightMode(active, landing?, duration?)` 976 · `SetAimAssistRange` 998 · `SetAimAssistDevice` 1007 (Studio only) · `SetAimTargetProvider` 1014 · `GetCrosshairTarget` 1023 · `GetLookScale(key)` 1028 · `AddLook(yaw, pitch?)` 1034 (10-18) · `GetFirstPersonBlend()` 1044 (= Blend in Follow, **0 in every other mode**) · `GetFirstPersonStride()` 1050 (`Phase, Bob`) · `GetDebugState` 1054 (has `FirstPerson`, `Eye`, `FieldOfView`, `FovKick`, `Zoom`, `LookScale`, `AimAssist`, `Spectate`). `Rendered: Signal<(CFrame, dt)>` (`:155`). DevBridge (Studio only, `:733`): `Keys.Instances.DevBridge` BindableFunction under the module, `:Invoke(unit, method, ...)` for Camera/Input/SettingsController.

#### Render-step order (who runs when) — measured order: BindToRenderStep by priority → all RenderStepped → all PreRender → draw (memory particle-slots, 10-08)
`Enum.RenderPriority`: First 0, Input 100, Camera 200, Character 300, Last 2000.

| Priority | Binding | File:line (copy) | Camera-relevant work |
|---|---|---|---|
| 0 / 2001 | Diagnostics brackets | DiagnosticsController:104/107 (10-13) | timing |
| 100 | `InkwaveInput` | InputController:554 (10-18) | MouseBehavior/MouseIcon, `GetMouseDelta` → processor, pad stick integration |
| 101 | MobileController | MobileController:1082 (10-18 mirror) | touch drags → `AddVirtualLook` |
| 199 | `InkwaveLobbyWalk` (Camera−1) | LobbyWalk Tuning `:87` (10-18) | walker anchors / camera subject before the camera |
| **201** | **`InkwaveCamera`** | CameraController:774 | writes camera; fires `Rendered` → `CharacterVisualController.onCameraRendered` (CVC:969, connected CVC:1626) → `ViewGun.step` + one `BulkMoveTo` of the FP gun |
| 201 | `CharacterVisualController` | CVC:1671 (10-18) | puppets; reads `camera.CFrame` for the local aim (`:1050-1053`) and `GetFirstPersonBlend()` → `Puppet.FirstPersonHidden` (`:1059-1066`) |
| 202 | `InkwaveWeapon` | WeaponController:2094 (10-15) | `GetAimRay` / `GetAimPoint` (this frame's camera) → shots; `applyPresentation` (FOV kick, boom, look scale) |
| 202 | MapController | MapController:1732 (10-19) | Super Jump map crane **overwrites** the camera, blending from CameraController's pose (`stepCamera` :949, writes :1031-1032) |
| 202 | LobbyView / Showroom / MatchEndShow | LobbyView:434/520, Showroom:879 (10-18), MatchEndShow:627 (10-13) | Scripted owners |
| 203 | SubSpecialController | :619 (10-13) | reads aim only (`updateAim`); does not write the camera |
| 210 | `InkwaveAdminSpectate` (Camera+10) | AdminSpectate:448 (10-14) | writes the camera last; no mode change |
| RenderStepped | MatchHud (crosshair rig, reticle), Menus, ProjectileRenderer, TitleController, LobbyScreen.Hud | MatchHud:580, Menus:1619, ProjectileRenderer:1361 (10-13) | HUD reads the crosshair target set at 201 |
| PreRender | FXController → `Particles:Step` | FXController:2494 (10-14) | end-of-frame FX slots |
| Heartbeat | FXController `onHeartbeat` (`updateLocal` → speed lines `SetMotion`, then `SpeedLines:Step`) | FXController:1866/1882 | speed lines (one frame after the camera) |
| PreSimulation | MovementController (CharacterDriver) | MovementController:810 (10-13) | the body moves after the frame is drawn (standard Roblox order, inferred) |

Plugs in here:
- **FP camera feel hook** → `CameraController.stepFollow` (`:537-546`): pass extra state (sliding, sprint, landing speed) into `FirstPerson.stepFeel/stepEye`; risk **low** (pure module, specs drive it).
- **FP gun / per-gun FP animations** → listen to `CameraController.Rendered` (already the ViewGun's frame); risk **low**; keep one `BulkMoveTo` per frame.
- **Anything that must see the final FP pose (FP crosshair offsets, scope overlay)** → read `GetFirstPersonBlend()` + `GetLookScale("Zoom")` on RenderStepped (after 201/202); risk **low**.
- CameraController and CVC share priority 201 (order between them not guaranteed by Roblox docs) — any new FP logic that must run after the camera should hang off `Rendered`, not a new 201 binding; risk **medium** if ignored.

---

### 1.2 `CameraController.FirstPerson` (src: lobby_camera/before/…FirstPerson.lua, 10-18) — pure module

| Function | Line | What / numbers |
|---|---|---|
| `View` | 69 | `{ Third, First }` |
| `new()` | 71 | State `{Blend, Ready, X,VX,Y,VY,Z,VZ, Eye, Roll, LastYaw, Phase, Bob}` |
| `allowedView(view, studio)` | 91 | **the StudioOnly gate**: `if FIRST.StudioOnly == true and studio ~= true then return "Third"` |
| `wanted(view, profile, flight, boomModifiers)` | 99 | true only if view == First **and** profile == "Kid" **and** not flight **and** no key of `ThirdPersonBoomKeys` ({"Emote","Lobby"}) is set |
| `stepBlend(state, dt, wanted)` | 112 | `Blend = damp(Blend, 0/1, BlendRate 9, dt)`, snap within 0.002. Times: 95 % in 0.33 s, snap at 0.69 s; HideAt 0.6 reached 0.10 s after entering, left 0.057 s after leaving (computed) |
| `reset(state)` | 123 | Ready=false, Roll=0, LastYaw=nil, Bob=0 (Blend kept) |
| `fov(h, blend)` | 131 | `wide = min(h + 38, max(125, h))`; `h + (wide−h)·blend` (**linear** in blend; the pose is eased) → setting 65→103°, 82→120° (88.5° v), ≥87→125° (94.4° v) |
| `stepFeel(state, dt, velocity, yaw, grounded)` | 144 | lean: `strafe = −clamp(lateral/24, ±1)·3°`, `turn = clamp(yawRate/5 rad/s, ±1)·5°`, clamp ±8°, damp 7/s. Bob: strength damp → `clamp(speed/24,0,1)` (0 in air) at 7/s; `Phase += speed·dt·0.125·π` (1 dip per 8 studs = 3/s at 24 studs/s); offset = `(s·0.04, −s²·0.08, 0)·Bob`, roll += `s·0.5°·Bob` |
| `stepEye(state, dt, anchor, feet, velocity, yaw, cast)` | 175 | base = `feet + 3.45·Y + forward(yaw)·0.35`; snap if not Ready / > 12 studs / dt≤0; else critically damped springs ω 40 (XZ) / 26 (Y), lead = `1·2/ω − dt/2` × velocity; then a cast anchor→eye keeps the eye 0.6 short of geometry. **No landing dip, no pitch kick** in FP |
| `compose(third, eye, yaw, pitch, recoilKick, blend, feel?)` | 209 | `view = fromOrientation(pitch + recoilKick, yaw, 0)`; first = `CFrame.new(eye + view·feel.Offset) * view * Angles(0,0,feel.Roll)`; `third:Lerp(first, easeInOutCubic(blend))` |
| `hidesBody(blend)` | 225 | `blend >= HideAt 0.6` |

Consumers: CameraController (`:537-546`, `:671`, `:954`), CharacterVisualController (`FirstPerson.hidesBody(CameraController:GetFirstPersonBlend())` CVC:1059; ViewGun gets `GetFirstPersonStride()` CVC:990).

What applies in FP today (from the code paths): recoil (pitch spring), trauma shake (rotation + 0.1-stud translation), all FOV kicks (zoom, inspect −3, FxPunch, take-off 1.2, swim, flight), the slide's feet-offset dip (eye = feet + 3.45, so it drops 1 stud), the pitch limits −60.16°/+65.89°, aim assist. What does NOT apply in FP: boom modifiers (zoom Boom, inspect −9), shoulder slide, FollowRig landing dip / strafe look-ahead / pivot springs.

Plugs in here:
- **Landing dip in FP** → `FirstPerson.stepEye` (`:175`) or a new `FirstPerson.stepDip`: reuse FollowRig's rule (`FollowRig:255-270`: impulse when landing faster than 16 studs/s, 0.045 per stud/s, max 1.8; `Spring.stepDamped` ω 13 ζ 0.82; clamp −1.2..0.48) — needs `wasGrounded`/`airVelocityY` in State + `reset`; risk **low**.
- **Bob / lean tuning for fast movement** → `stepFeel` (`:144`): BobSpeed 24 is the normaliser for both lean and bob (a 38.4 studs/s slide is clamped to the 24 look); add separate sprint/slide gains; risk **low**.
- **Slide drop / tilt** → today only `SetSubjectFeetOffset` (MovementController:673-680, SlideConfig CameraDip 1 / DipIn 0.08 / DipOut 0.25); add roll/pitch via `feel` (extend `Feel` with `Pitch`) and apply in `compose` (`:209`); risk **low**.
- **Sprint FOV kick** → `CameraController:SetFovKick("Sprint", +deg)` from MovementController (positive kicks smooth at 5/s, vertical = kick × 0.8) — or extend `FollowRig.autoFovKick` (`FollowRig:273`, currently swim/flight/take-off only); risk **low**. Note: `AutoKick` is not scaled by CameraShake (tester DIGEST MOVE item).
- **Wider pitch range for FP** → `applyLook` clamp `:507` uses `PITCH.Min/Max` for both views; a per-view clamp would go there; risk **medium** (aim assist / FollowRig tests assume one range).

---

### 1.3 `CameraConfig` (src: lobby_camera/code/new/…CameraConfig.lua, 10-18). Units studs / degrees / s; Omega rad/s; Smoothing/Rate = damp lambda 1/s

#### `CameraConfig.FirstPerson` — every value (`:305-396`)
| Key | Value | Note |
|---|---|---|
| EyeHeight | 3.45 | above feet (kid head centre measured 3.33) |
| EyeForward | 0.35 | along flat aim |
| Clearance | 0.6 | eye short of geometry body→eye |
| Omega / VerticalOmega | 40 / 26 | eye springs |
| FeedForward | 1 | |
| SnapDistance | 12 | |
| BlendRate / SnapBlend | 9 / 0.002 | |
| HideAt | 0.6 | local puppet hidden |
| **StudioOnly** | **true** (`:319`) | |
| ThirdPersonBoomKeys | `{ "Emote", "Lobby" }` (`:327`) | history: {"Inspect"} 10-10 → {} 10-10 (FP inspect) → {"Emote"} 10-14 → +"Lobby" 10-18 |
| FovExtra / FovMaxHorizontal | 38 / 125 | |
| LeanStrafe / LeanTurn / LeanTurnRate / LeanMax / LeanRate | 3° / 5° / 5 rad/s / 8° / 7 | |
| BobSpeed / BobFrequency / BobHeight / BobSide / BobRoll / BobRate | 24 / 0.125 steps/stud / 0.08 / 0.04 / 0.5° / 7 | |
| Gun.Offset / ZoomOffset | (1.05, −1.15, −1.75) / (0, −1.25, −2.9) | camera space (X right, Y up, −Z fwd) |
| Gun.HipAngles | (2, 6, 7)° | 0 while aiming |
| Gun.ZoomRate / SwayRate / SwayMax | 14 / 16 / 6° | |
| Gun.BobSpeed / BobAmount / BobAngles / BobLag / BobZoom / BobRate | 24 / (0.075, 0.05) / (1.5, 1.5, 2.5)° / 30° / 0.15 / 8 | |
| Gun.Run | From 0.55, RateIn 5, RateOut 12, Offset (0.05, −0.06, 0.03), Angles (−5, 4, 5)° | |
| Gun.Inertia | Omega 11, Zeta 0.5, Scale (0.0035, 0.0028, 0.0025), Max (0.1, 0.13, 0.08), StrafeRoll 4°, RisePitch 0.1°/(stud/s), MaxPitch 5°, LandFrom 20, Land 0.025, LandMax 1.2, LandPitch 0.35, Zoom 0.35 | |
| Gun.LookShift | 0.45 studs/rad | |
| Gun.Breath | Hz 0.22, Amount (0.008, 0.006), Roll 0.4° | |
| Gun.ReloadDrop / ReloadTilt / ReloadRoll / ReloadRate | 0.5 / 30° / 12° / 9 | |
| Gun.WallGap / PullMax / PullRate | 0.25 / 1.4 / 20 | |

#### Third person (`:17-61`)
- **Boom**: Kid 18, Squid 16.4, Submerged 16.4, WantSmoothing 6, ChargeShorten 2.4, SwimExtra 1.4 (24→48 studs/s), FlightExtra 4.8, Min 1.8, InOmega 22 + InOmegaDeep 26 (DeepRange 4), OutOmega 3.6, MaxPastHard 0.
- **Pivot**: KidHeight 7.4, SquidHeight 5.2, SubmergedHeight 4.6, HeightOmega 11, LensLift 0.6.
- **Shoulder**: MaxOffset 2.2 (right), StartBoom 11.2 → FullBoom 4 (smoothstep), WallClearance 1, Smoothing 8.
- **Pitch**: Min −60.160568, Max 65.890146, Initial −5.729578, Respawn −6.875494.
- **Follow**: HorizontalOmega 30 (Flight 20), FeedForward 0.72, StrafeLookAhead 0.045 s / max 1.28 / ω 3.2, SnapDistance 24, VerticalVelocity smoothing 30 / clamp 120, Grounded ω 13 lead 0.5, Flight ω 16 lead 0.85, Falling ω 15 lead 0.8, Hop ω 7.5 lead 0.25, FallBelowTakeoff 1, **landing dip** DipMinSpeed 16, DipImpulsePerSpeed 0.045, DipMaxImpulse 1.8, DipOmega 13, DipZeta 0.82, DipMin −1.2, DipMax 0.48; GroundProbeRadius 0.9, Tolerance 0.75, MaxFrameDt 0.1.
- **Collision**: ProbeRadius 2.48, Padding 1.2, rings 6@0.5 w0.75 + 8@1.0 w0.4 phase 22.35°, FloorNormalY 0.6, SafetyMargin 0.5, ExclusionRefreshInterval 0.25, PassTag "CameraPass", lens-floor probe 0.8/1.2/2.4, clearance 0.96, rise ω 34 / fall ω 7.
- **Fov**: ReferenceAspect 16/9 (Hor+), KickToVertical 0.8, KickSmoothing 5, ZoomSmoothing 8, SwimKick (speed−24)·0.275 max 7, FlightKick 6, TakeoffKick 1.2 (rising > 8 studs/s), ChargeZoom 6/charge, full 14 at ≥0.99, SpectateKick −6 (rate 3; zoom rate 6), OverviewKick −12 (rate 2), Min/MaxVertical 1/120.
- **Zoom**: LookMatch 1, LookSmoothing 8.
- **Recoil**: ImpulseGain 3151.27°/s per unit, MaxVelocity 171.89°/s, Omega 22, kick −0.57°..+2.01°.
- **Shake**: FullRadius 16, FalloffRange 88, InputScale 0.75, FeedRate 14, DecayRate 2.1, NoiseRate 13, Pitch 0.80°, Yaw 0.57°, Roll 0.46°, Translation 0.1, MinIntensity 0.0005, Phase 37.5.
- **Blend**: ToSpectate 0.55, SpectateToFollow 0.7, ScriptedToFollow 0.6, ToOverview 1.2, OtherToFollow 0.45.
- **Spectate** (death cam): Hold 0.7 s (look rate 7), Swing 0.65 s + 0.004/stud ≤ 1.2, LostSwing 0.9, LookHeight 2, FollowBoom 18, FollowPivotHeight 2.6, FollowPitch −15°, FollowYawRate 3.2, PlanarRate 20, HeightRate 9, FollowSnapDistance 40, OrbitRadius 20, Height 10, OrbitRate 9°/s, PositionRate 3, WatchLookRate 4.5, OcclusionPullIn 0.12, MinPlanarOffset 0.4.
- **Overview**: Offset (0, 248, −72), LookOffset (0, 0, 12), Omega 1.9.
- **Flight** (Super Jump): YawRate 3.5 (≥ 4 studs away), PitchRate 4, Pitch −17.19° → −42.97° over progress 0.35→0.85, LandSettleTime 0.45, LandPitchThreshold −11.46°, LandPitch −9.17° (rate 7).
- **Aim**: RayLength 280, StartHeight 5.2, OnTargetReach 136, OnTargetMargin 0.8, MagnetFeetMargin 0.8, MagnetHeadMargin 0.48.
- **AimAssist**: GamepadStrength 1, TouchStrength 0.8; Aimed rules Gamepad {Zoom, Fire, Steer} / Touch {Zoom, Fire}; SteerMinSpeed 3°/s, SteerGrace 0.25; MagnetRate 3, MagnetMaxSpeed 10°/s, MagnetPitchScale 0.5, MagnetDeadZone 0.4, MagnetRampTime 0.2, MagnetAgainst 0, MagnetReferenceDistance 30; DefaultWeaponRange 48, MaxRange 128 = min(128, range·1.15 + 8), CameraRangeExtra 16, MinDistance 2, KidAimHeight 3.8, SquidAimHeight 1.2, Cone atan2(4, d) in 2.5°..10°, ScorePerStud 0.0025, ClosenessScale 1.3, FrictionMin 0.58, TrackingShare 0.42, TrackingPitchScale 0.7.
- Squid camera = `Boom.Squid/Submerged` 16.4 + `Pivot.SquidHeight` 5.2 / `SubmergedHeight` 4.6 + swim extras.
- Lobby walk camera = the match Follow camera on the walker (Kid profile, boom key "Lobby" = 0 studs) — see 1.8.

Plugs in here: all new FP tunables (landing dip, sprint kick, slide tilt, per-view pitch, FP zoom mode) → new keys under `CameraConfig.FirstPerson`; risk **low**; `Immutable.deepFreeze` (no runtime edits; tune via push).

---

### 1.4 Children of CameraController (all pure; world queries via an injected `Cast`)

#### `FollowRig` (lobby_camera/before, 10-18)
`profileHeight` 100, `profileBoom` 109, `new` 118, `Reset` 161, `Snap` 165, `stepPivot` 186 (horizontal springs + feed-forward + strafe look-ahead; teleport snap > 24; vertical spring picks Grounded/Flight/Falling/Hop; **landing dip** 255-270), `autoFovKick` 273 (Submerged swim kick / Flight 6 / take-off 1.2), `wantedBoom` 288, `clearLine` 301, `floorLift` 315, `Step` 328 (boom probe fast-in/slow-out, lens = pivot − forward·boom + 0.6 up, floor lift, shoulder slide, final pivot→lens test, `CFrame.new(lens) * fromOrientation(pitch + recoil, yaw, 0)`).
Rest frame (Kid): pivot feet + 7.4, lens 18 back + 0.6 up, pitch −5.73° (live check 10-18: Boom 18, FOV 52.1).
Zoomed shoulder (computed): AK boom 18−7 = 11 → shoulder ≈ 0.01 studs; Sniper / Inspect boom 9 → smoothstep 0.22 → ≈ 0.49 studs right.

#### `ModeRigs` (10-18)
`newSpectate` 96, `spectateKind` 120 (Hold < 0.7 s, then Follow with a killer / Orbit), `enter` 127, `stepHold` 157, `stepFollow` 164, `stepOrbit` 193, `stepSpectate` 222, `newOverview` 257, `stepOverview` 262. Always third-person poses.

#### `CameraEffects` (10-18)
`newRecoil` 35, `addRecoil` 39 (velocity += amount·55 rad/s, cap 3 rad/s), `stepRecoil` 44 (critically damped ω 22, clamp −0.01..+0.035 rad), `newShake` 49, `shakeFalloff` 54 (full ≤ 16, zero at 104), `addShake` 59 (Pending += amount·0.75, ≤ 1 − trauma), `stepShake` 70 (feed 14/s, decay 2.1/s), `shakeIntensity` 81 (trauma² × setting), `applyShake` 86 (two-sine noise on pitch/yaw/roll + right/up translation). Callers: `AddRecoil(Definition.Recoil)` WeaponController:1490-1492 (AK/Pistol/Burst 0, Roller 0.007, Sniper 0.005 + charge, Shotgun 0.014, RPG 0.03 — WeaponConfig 10-13); `AddShake`: MapController landing 0.35 (:610), SubSpecialController blasts (:447/:489), FXController (`shake()`; heavy hit (dmg−30)/220 ≤ 0.4, Splatted 0.25, RPG 0.75). FOV punches: FXController `punch()` (:402-418) → `SetFovKick("FxPunch", amount × CameraShake)` for 0.09 s: KillPunch +1.4, HitPunch −0.6, GoPunch +1.0 (FXConfig.Shake :693-696).

#### `CameraMath` (10-18)
`easeInOutCubic` 23, `horizontalToVerticalFov(h, aspect)` 35 (82 → 52.11), `noise` 41, `forward` 45, `right` 51, `yawPitchFromDirection` 56.

#### `CollisionProbe` (10-18)
15-ray layout 38, `probe` 70 (Hard / Soft / Floor), `resolveBoom` 105.

#### `Subject` (10-18)
`feetOffset` 18 (Humanoid R15: half + HipHeight; R6: half + 2; custom controller: half root height), `feetPosition(root, override?)` 31.

#### `AimSolver` (admin_dashboard/build/agents/movement/after, 10-14)
`aimStart` 81: ray starts at `cam + fwd·max(0, (feet + 5.2 − cam)·fwd)`. In FP (eye ≈ feet + 3.45, 0.35 ahead of the root) this is 0 looking level/down and grows to ~1.75 studs only when looking up past ~11° (computed) — the FP aim ray effectively starts at the eye. `segmentCapsuleDistance` 95, `findCrosshairTarget` 139, `magnetize` 165, `assistRange` 173, `pickAssistTarget` 182 (AimYaw/AimPitch measured from the aim origin, so it works the same in FP), `newMemory` 252, `updateMemory` 258, `deviceStrength` 292 (pad 1 / touch 0.8 / KBM 0 unless admin), `isAimed` 314, `magnetism` 332, `friction` 365, `tracking` 373.

#### `AimTargets` (weapons_redesign mirror, 10-13)
`collect` 86: hostile live combatants (players + bots folder) from `ReplicatedStorage.Combatants.<Id>`; Squid height from PlayerConfig.Hurtbox; Hidden = submerged; Protected = `SpawnProtected`.

#### `AdminSpectate` (admin_dashboard/build/live/movement/after, 10-14)
Tuning `:33-59`: RenderName "InkwaveAdminSpectate", Priority Camera+10, LookScaleKey "AdminSpectate" (mutes own look via `SetLookScale(…, 0)`), Distance 14 (6..40, wheel 2), Pitch −18° (−75..45), mouse 0.0055 rad/px, touch 0.0075, stick 3.2 rad/s, FocusHeight 1.6. No mode change: CameraController keeps running in Follow underneath.

**How shots are aimed (FP and TP alike):** `WeaponController.getAimSolution` (`:443-460`, 10-15): `chest = feet + 4.2` (squid 1.6), `forward = CameraController:GetAimRay().Direction`, `aimPoint = CameraController:GetAimPoint(280)`, `muzzle = chest + right·1.0 + aim·2.0` (WeaponConfig.Framework :78-87; fallback chest + aim·1.2 when blocked), `Direction = ShotMath.Converge(origin, aimPoint, forward)` (camera direction if the aim point is < 8 studs). So the shot is aimed from the camera ray; it **leaves the gameplay muzzle** (in FP ≈ 0.75 above / 1 right / 1.65 ahead of the eye, computed), while the trail is drawn from the ViewGun's visible `Grip.Muzzle` (settings_live/CHANGES.md; trail near-fade NearSpawn 9 / NearStart 7).

Plugs in here:
- Per-gun FP crosshair / spread visuals read `CameraController:GetCrosshairTarget()` via `WeaponClient` reticle state (`TargetHostile`, WeaponClient:354) — no camera change needed; risk **low**.

---

### 1.5 The StudioOnly gate, CameraView row, settings (FOV / sensitivity)

#### Where the gate is checked
1. **Camera**: `FirstPerson.allowedView(view, studio)` (FirstPerson:91-96), called once in `CameraController.stepFollow:537` with `IS_STUDIO = RunService:IsStudio()` (`:188`). Live game: always "Third" whatever the saved `CameraView` (value untouched).
2. **Settings rows**: `SettingsLayout` row `{ Key = "CameraView", Label "Camera view", Hint "Behind your character, or through its eyes (Studio testing only)", ValueLabels {Third="3RD PERSON", First="1ST PERSON"}, StudioOnly = CameraConfig.FirstPerson.StudioOnly == true }` (SettingsLayout:116-123, 10-15 pre-push mirror); `SettingsLayout.isRowShown(row, device, studio)` (`:328-339`) hides StudioOnly rows outside Studio (`studio` = `App.Studio` = `RunService:IsStudio()`, UIController:114).
   - **InkShot screen (live)**: `SettingsInkShot.isShown` (`:322-345`) → `SettingsLayout.findRow(key)` + `isRowShown`. Row = `InkShotLayout` GENERAL › GAMEPLAY `setting("CameraView", "Third Person Camera", …, { OnValue = "Third", OffValue = "First" })` (InkShotLayout:101-103, 10-16), a toggle (ON = third person). Info text: "OFF: first person … Squid form, swimming and Super Jumps always use third person." GENERAL lists 21 rows in Studio (coordinator CHANGES), 20 live.
   - **SettingsDesigner** (Figma 577:146, parked rollback) `:194-196`; **SettingsClassic** (code-built fallback) `:315-317`, `:493-495`. Both use `isRowShown`. Camera group = CameraView, FieldOfView (Format Degrees), InvertY.
3. No keybind, no other code path flips to first person (aim_assist_settings/CHANGES.md:108-110).

#### Specs that pin the gate (break when StudioOnly → false)
- `Tests.InputCamera.FirstPerson.spec` :57-64 (`expect(FIRST.StudioOnly).toBe(true)`, allowedView cases) and :67-79 (CameraController source must contain `FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO)`).
- `Tests.Menus.SettingsVisibility.spec` :136-139 (mirror) / :143-150 (after2 received): StudioOnly true, row hidden outside Studio.
- `Tests.Menus.SettingsInkShot.spec` :153-155 "hides Third Person Camera outside Studio".
- `Tests.Lobby.LobbyCamera.spec` :129 (lobby_hud_new pull 10-19): "Lobby" must be in ThirdPersonBoomKeys.

#### SettingsConfig (lobby_camera/code/mirror, 10-18) — camera fields
| Field | Kind | Default | Range |
|---|---|---|---|
| CameraView | enum | "Third" | {"Third","First"} |
| FieldOfView | number | 82 | 65–100 (**horizontal°, Hor+**) |
| MouseSensitivity / GamepadSensitivity / TouchSensitivity | number | 1 | 0.2–3 |
| AimSensitivity (10-15) | number | 1 | 0.2–3 |
| AimFovScale (10-15) | number | 1 | 0–1 |
| ToggleAim (10-15) | boolean | false | |
| InvertY | boolean | false | |
| AimAssist | boolean | true | pad/touch only |
| CameraShake | number | 1 | 0–1 (scales shake, FxPunch, speed lines) |
| ToggleSquid | boolean | false | |
Saved: `SettingsController:Set` → validate/clamp → `Changed` → debounced (1 s) full `RequestSaveSettings` (rate 1/s burst 3) → `DataService.SettingsSchema` (derived from `SettingsConfig.Fields`; out-of-range numbers clamped, unknown enum rejects the request) → profile `Settings` (Version 1, reconciled per field) (SettingsController header, SettingsSchema header, 10-15).

#### FOV mapping
- 3rd person: vertical = `2·atan(tan(h/2)/(16/9))` + kicks: 65→39.4°, 82→52.1°, 100→67.7° (computed; 82→52.11 matches live).
- 1st person: `FirstPerson.fov`: h + 38 capped at 125 (unless the setting is wider) → 65→103° (70.5° v), 82→120° (**88.5° v**, live check 88.5), 87..100→125° (94.4° v). Eased linearly with the blend.

Plugs in here:
- **Make FP a real option** → `CameraConfig.FirstPerson.StudioOnly = false` (`:319`): opens the camera gate and the row on all 3 screens at once; update the 4 specs above and the Classic/Designer hint "(Studio testing only)" (SettingsLayout:119). Risk **medium**: Studio test profiles with "First" saved go FP live; FP has never been checked in a published game (ViewGun, puppet hiding, near-trail fade).
- **View toggle key** → new InputConfig action (e.g. `CameraView`, Press, Gameplay) → `InputBindings` → `InputController` signal → handler calls `SettingsController:Set("CameraView", flip)` (persists via the 1 s debounce) or a non-saved CameraController override checked in `stepFollow:537`; add to `InkShotLayout.FALLBACK_BINDS` + KeyBinds rows; keys freed 10-16: 4 / Q (Special moved to X; InputController header) — E/Q are menu tab keys only in Menu; KeyBinds RESERVED (Escape, K, F9-F12, /, \, ], WASD, arrows). Key-pinning specs: CrossPlatform/Coverage, Glyphs, TouchParity, Hud/HudText, InputCamera/InputProcessor, Weapons/InspectGate, Lobby/PreviewInput. Risk **medium** (binding specs + touch/pad parity).

---

### 1.6 ADS zoom (Shared.Weapons.Zoom + WeaponController + AimSettings; src: settings_inkshot/build/zoom/after, 10-15)

- `Zoom` (`Shared.Weapons.Zoom`): `Params` 42, `Factor` 50 (ramp over InTime from the BeginZoom ClientTime; server-authoritative accuracy), `SpreadScale` 64, `PelletScale` 71, `MoveSpeed` 79, `ScaleKick(kick, scale)` 90, `CameraEffects(params, fovScale)` 100 (→ kick × AimFovScale, Boom unscaled), `Combine` 109 (deeper of zoom vs charge).
- `WeaponController.applyPresentation` (`:765-805`): `AimSettings.Current()` every frame (require inside the function: the chunk is at Luau's 200-register limit, 1 spare); `SetFovKick("Weapon", fov)`, `SetBoomModifier("Weapon", boom)`; while zoomed `look = AimSettings.LookScale(GetZoomLookScale(ScaleKick(FovKick, aimFovScale)), AimSensitivity)` → `SetLookScale("Zoom", look)`. Rollback attr `AimSettingsEnabled` on `WeaponController.AimSettings`.
- Look matching: `GetZoomLookScale(kick)` = `lerp(1, tan(zoomed/2)/tan(base/2), LookMatch 1)` on vertical FOVs, base = FP-widened FOV in Follow (`:950-960`).
- Input: hold RMB (or ToggleAim latch), pad L3 toggle, touch ZOOM toggle (InputConfig `Zoom` :307; WeaponConfig.Framework.Zoom MinChangeInterval 0.1, FacingTime 0.15).
- Per-gun `Zoom` blocks (WeaponConfig 10-13) and the resulting FOV (computed at FOV 82; TP base 52.1° v, FP base 88.5° v):

| Gun | FovKick | Boom | SpreadScale | InTime | MoveSpeed | TP v-FOV / mag / look | FP v-FOV / mag / look |
|---|---|---|---|---|---|---|---|
| InkAK | −18 | −7 | 0.4 | 0.2 | 15 | 37.7° / ×1.43 / 0.698 (live 37.8, 0.698) | 74.1° / ×1.29 / 0.775 |
| InkPistol | −14 | −6 | 0.5 | 0.15 | 17 | 40.9 / ×1.31 / 0.763 | 77.3 / ×1.22 / 0.821 |
| InkSniper | −40 (+ charge −6/charge, −14 full) | −9 | 1 | 0.25 | 11 | 20.1 / ×2.76 / 0.363 | 56.5 / ×1.81 / 0.552 |
| InkShotgun | −10 (PelletScale 0.7) | −5 | 0.5 | 0.15 | 17 | 44.1 / ×1.21 / 0.829 | 80.5 / ×1.15 / 0.869 |
| InkBurstRifle | −26 | −8 | 0.35 | 0.22 | 14 | 31.3 / ×1.74 / 0.573 | 67.7 / ×1.45 / 0.689 |
| InkRPG | −16 | −6 | 0.3 | 0.25 | 10 | 39.3 / ×1.37 / 0.731 | 75.7 / ×1.25 / 0.798 |
| SwellRoller / Slosher / Splatling | Retired (Roller has no Zoom block; Splatling has charge FovKickFull −14) | | | | | | |

  The kick is **additive in vertical degrees**, so the same gun zooms much less in FP (sniper ×1.81 vs ×2.76). Boom does nothing in FP. FP ADS moves the ViewGun to `ZoomOffset` (0, −1.25, −2.9), `HipAngles` → 0, bob kept 15 %. There is **no scope overlay** anywhere today.
- Gun inspect (V): `InspectConfig.Camera` Key "Inspect", BoomModifier −9, FovKick −3, EaseIn 0.45 / EaseOut 0.4 (WeaponController :933-955); not a third-person key any more → the inspect plays in FP on the ViewGun.

Plugs in here:
- **Per-gun ADS / scope overlay** → new optional fields in each `WeaponConfig` `Zoom` block (e.g. `Scope = "Sniper"`, `FirstPersonFov`), read in `WeaponController.applyPresentation` (`:765`) next to `zoomParams`; draw the overlay on RenderStepped when `GetFirstPersonBlend() >= HideAt` and `GetLookScale("Zoom") ~= nil`. Risk **medium**: WeaponController's register limit (put code in a child module like AimSettings), `Tests/Weapons/Zoom.spec` requires a Zoom block on every non-retired gun.
- **FP-specific zoom strength** → a multiplicative FOV path in CameraController (e.g. `SetFovScale(key, ratio)` applied before the vertical kick sum at `:673`) or per-view kicks chosen in `applyPresentation`; keep `GetZoomLookScale` matched to whatever is applied. Risk **medium** (look matching, AimFovScale semantics, sniper charge Combine).

---

### 1.7 What forces third person (and where)

| Situation | Mechanism | Check location |
|---|---|---|
| Squid form (dry) | `SetFormProfile("Squid")` | MovementController:565-577 (from predicted state) → `FirstPerson.wanted` profile ≠ "Kid" |
| Swimming / wall swimming | `SetFormProfile("Submerged")` | same |
| Super Jump flight | `SetFlightMode(true, landing, remaining)` at launch, `false` at landing (+ `AddShake(0.35)`) | MapController:645 / :607-610 → `wanted(…, flight.Active)` |
| Emote | `SetBoomModifier("Emote", 1.5)` while playing (key in ThirdPersonBoomKeys) | EmoteController:268; wheel open = `SetLookScale("EmoteWheel", 0)` (:433), no view change |
| Lobby plate walker | `SetBoomModifier("Lobby", 0)` + Kid + `SetMode("Follow", true)` | LobbyWalk:330-334, cleared :970-972 |
| Death cam | `SetMode("Spectate")` → `GetFirstPersonBlend()` returns 0 (Blend value itself kept) | DeathCam:176 / give-back :270; CameraController:1044 |
| Match end (MVP / lineup / judge) | `SetMode("Scripted")` / `"Overview"` | MatchEndShow:1237 / :1259 |
| Old menu lobby | `SetMode("Overview")` | Menus:1077-1090 |
| Showroom (bundle / inspect room), pedestal lobby | `SetMode("Scripted")` | Showroom:328 (restores :344), LobbyView:428 / :563 |
| **Not forced (stay FP if FP is on)** | gun inspect (plays on ViewGun), slide (feet-offset dip only, SlideConfig CameraDip 1), melee (ViewGun via `Kid.InspectView`), jump pads (40-stud launch; no flight mode), Tidal Slam rise (no camera call found), Super Jump **map** (Camera+2 overwrite on top of the FP pose, Follow stays), admin spectate (Camera+10 overwrite, Follow stays) | (inferred from absent calls) |

After a forced-third spell ends, FP comes back by the blend (≈ 0.33 s to 95 %). After a respawn the Blend is not reset, so FP returns at once under the respawn cut (inferred from `onNewSubject` / `FirstPerson.reset`).

Plugs in here:
- **Keep 3rd person in squid / flight / lobby** → already done by `FirstPerson.wanted` (FirstPerson:99-109); new forced cases (jump-pad launch, Tidal Slam, map open) = add a key to `ThirdPersonBoomKeys` and `SetBoomModifier(key, 0)` from the owner, or extend `wanted`'s signature. Risk **low**.
- Map / AdminSpectate overwrite the camera without leaving Follow, so `GetFirstPersonBlend()` stays 1: the local kid stays hidden on the map's crane view and the ViewGun is still placed at the FP eye. A rework should set a key (or Scripted) while those own the camera. Risk **medium**.

---

### 1.8 Lobby walk camera (src: lobby_camera/code/new/…LobbyWalk.lua + CHANGES.md, 10-18)
Match Follow camera on the walker: Boom 18, pivot 7.4, FOV setting (52.1° v), pitch −5.73° (live 10-18). Free mouse (Menu context, `MouseBehavior.Default`); turning = drag on open 3D area → `InputController:AddMouseLook(px)` (180 px = 21.7° at sensitivity 1), touch `AddVirtualLook`, pad right stick; only while `SetMenuLook("LobbyWalk", true)`. No wheel zoom. Walkers unarmed. Rollbacks: `CameraStyle = "Orbit"`, `LobbyGun = true` on LobbyWalk. Old orbit: 15 studs (8-26 wheel), focus 3.6, pitch −14°, FOV 60° v, drag 0.35°/px.

---

### 1.9 Speed lines (`FXController.SpeedLines`; src: weapons_redesign mirror 10-13 + FXController 10-14 + speedlines/CHANGES.md 10-01)
- Screen-space ScreenGui `InkFxSpeedLines` (DisplayOrder 2, below kill flash 3 / HUD 4,6), pooled ImageLabels (`rbxassetid://84185074145202`), 96 lanes (Low 48), ~half lit, MaxLines 160, dashes fly outward, radial mask 0.42→1.0 screen heights (gather at sides/corners), tint = local ink lerped 0.7 to white.
- Trigger: `FXController.updateLocal` → `SetMotion(alive and info.Submerged, speed, color)` — **only while the local squid swims in ink** (floor: horizontal speed; wall swim: full speed). Envelope `clamp((speed − 26)/(47.2 − 26), 0, 1) × 0.55`, rise 5/s, fall 3/s, drawn alpha × Gain 1.5, × CameraShake setting. Bursts: squid form change `Burst()` 0.4 (0.45 s, half strength standing, full at ≥ 24 studs/s); slide start `Burst(SlideConfig.Fx.SpeedLineBurst 0.6)` (FXController:2403-2417). Stepped on Heartbeat (FXController:1882).
- Kid run top speed is 24 studs/s (PlayerConfig:99) < MinSpeed 26 and the gate is `Submerged`, so running never shows lines today.
- API: `SetMotion` 265, `Burst` 284, `SetScale` 295, `SetTier` 299, `Force` 309, `Step` 322, `Reset` 381, `GetState` 390; pure helpers `target` 148, `mask` 156, `layout` 173. Spec `Tests.AudioFX.SpeedLines` (10 tests). DevBridge FX "SpeedLines".

Plugs in here:
- **RIVALS-style speed lines on fast kid movement** → `FXController.updateLocal` (~:1667-1675): widen the `active` condition (kid on ground / air above a speed, slide) and pass a per-form speed; add kid thresholds to `FXConfig.Screen.SpeedLines` (e.g. a `Kid = { MinSpeed, FullSpeed, Peak }` block; today 26/47.2 are swim numbers). Optional FP-only scaling via `CameraController:GetFirstPersonBlend()`. Risk **low** (pure module, own spec; CameraShake already scales it).

---

### 1.10 Look input, mouse lock, sensitivity (src: lobby_camera/code/new InputController / InputProcessor, InputConfig mirror, 10-18)
- `InputController.onRenderStep` (`:490-511`, priority Input 100): Gameplay context and no cursor reason → `MouseBehavior.LockCenter`, icon hidden; else `Default` (skipped while `GuiService.MenuIsOpen`). `GetMouseDelta()` only while locked and the window focused.
- Cursor-free reasons (`SetCursorFree` :621): "HudAlt" = hold `KeyBinds` "FreeCursor" (Left Alt), keyboard/mouse only, needs `InputConfig.GameplayNew`, suppresses Fire (`refreshAltCursor` :285-295); splatted screen; UiScreens menus. `SetCursorIconHidden` (map ring). `SetMenuLook(reason)` :643 (lobby).
- Mouse: `InputConfig.Mouse.DegreesPerPixel 0.120321` × MouseSensitivity (InputProcessor.AddMouseDelta :743-756); deltas already include Roblox's own sensitivity.
- Touch: `Touch.DegreesPerPixel 0.3` × TouchSensitivity (`AddVirtualLook` :775-787; MobileController at Input+1).
- Gamepad (`Update` :789-822): dead zone 0.11 / outer 0.96, curve knee 0.75 → 0.62, exponent 1.6, low-pass 60/s, YawRate 206.26°/s, PitchRate 137.51°/s × GamepadSensitivity, edge boost +55 % yaw after 0.16 s past 0.93 (ramp 0.3 s, cap 0.5, decay ×3).
- InvertY via `lookSign` (:422); look counts only when `lookEnabled` (:427: Look enabled in context, or menu look in Menu). Map context: no look.
- `ConsumeLookDelta` (:824 / InputController:564) → CameraController × aim-assist friction × smoothed look scale (product of keys: "Zoom", "EmoteWheel" 0, "AdminSpectate" 0).
- Same sensitivity in FP and TP: at 88.5° v vs 52.1° v the same mouse turn moves the scene fewer pixels on screen in FP (inferred). No FP-specific sensitivity exists.

Plugs in here:
- **FP sensitivity scale** → `CameraController:SetLookScale("FirstPerson", s)` (same mechanism as zoom) driven from the blend in `stepFollow`; risk **low** (but interacts with `GetZoomLookScale` products).

---

#### Unverified
- The pushed 10-15 `SettingsLayout` (rows for the 13 new fields, Format "Number") is not on disk; the 10-15 16:09 mirror is pre-push. The CameraView row text/flag (`:116-123`) is assumed unchanged by that push.
- `AimTargets`, `WeaponConfig`, `FXConfig`, `SpeedLines`, `InspectConfig`, `ShotMath`, `PlayerConfig` are 10-13/10-14 copies; later HUD sessions (10-16..10-20) could have touched them (the trythis gun-card work is HUD-only per memory).
- `FXController` newest copy is 10-14 (slide); later FX edits (if any) not mirrored.
- Order between CameraController and CharacterVisualController, both bound at Camera+1 (201), is not guaranteed; CVC's own `onRenderStep` may read last frame's `camera.CFrame` (the ViewGun is safe: it runs inside `Rendered`).
- Whether `UIController.Menus.setLobbyCamera` ("Overview") still fires with LobbyHUDNew (10-19) is not checked.
- Jump pads and the Tidal Slam rise staying in FP is inferred from the absence of `SetFlightMode` / boom-key calls (MovementController / SubSpecialController 10-13/10-18 copies).
- FP after respawn returning instantly (Blend not reset) is inferred from code, not seen live.
- FP strafe lean was never seen live (first_person_camera/CHANGES.md); FP walk bob unseen live (memory walk-anim-polish).
- Gameplay muzzle-to-eye offsets in FP (≈0.75 up, 1 right, 1.65 fwd) are computed from config, not measured.

#### Risks (for an FP + fast-movement rework)
1. **Specs pin Studio-only FP** (FirstPerson.spec :57-79 incl. an exact source-string check of `CameraController:537`, SettingsVisibility, SettingsInkShot, LobbyCamera :129) — editing `stepFollow:537` or the flag breaks them; update in the same push.
2. **Zoom is additive in vertical degrees**: FP ADS is weak (AK ×1.29, sniper ×1.81). A scope needs a multiplicative path; keep `GetZoomLookScale` and AimFovScale matched.
3. **Camera overwriters stay in Follow** (MapController Camera+2, AdminSpectate Camera+10): FP body hiding and the ViewGun persist under their views.
4. **BobSpeed 24 normalises bob and strafe lean**: faster movement (slide 38.4, admin speed, jump pads) saturates; FP has no landing dip; FollowRig's dip/hop springs do not reach the FP eye.
5. **Pitch clamp −60°/+66° is shared**: FP cannot look straight down/up; changing it touches aim assist + FollowRig.
6. **WeaponController and FXController are at Luau's 200-local limit** (zoom CHANGES, slide CHANGES): new FP/ADS/speed-line code must go in child modules or inside existing functions.
7. **Auto FOV kicks (swim 7, flight 6, take-off 1.2 on every jump) are not scaled by CameraShake**; adding sprint/slide kicks increases motion-sickness exposure (tester DIGEST MOVE item); Roblox Reduce Motion is ignored game-wide by design.
8. **Shake translation (0.1 studs) and recoil act on the FP eye directly**, and shake changes the aim ray (aim follows the rendered camera); stronger FP kicks change real aim.
9. **Persisted CameraView**: Studio test profiles left on "First" (settings_live, first_person_camera) will be FP the moment the gate opens; a toggle key writing `SettingsController:Set` hits the 1 s save debounce / 1/s rate limit.
10. **Shots leave the gameplay muzzle (chest-height, 1 stud right)**, not the eye: in FP a wall/edge just right of the eye can block shots the crosshair says are clear (fallback origin chest + 1.2 fwd) (inferred).

## 2. View gun + character animation — ViewGun layers, Puppet, PuppetAnimator / KidPoser / AvatarRig, InspectMotion, replication

Read-only map from the local mirrors (Studio not connected). Every path below is under `reference/`.
"same" = byte-identical (md5) to the 10-13 full mirror `weapons_redesign/code/mirror/`.

### 2.0 Copies used

| Script (place path) | Copy used | Date | md5 (8) | Note |
|---|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController` (CVC) | `lobby_camera/code/new/` (pushed) | 10-18 | 9aa0c045 | 1971 lines; +Unarmed over the 10-14 melee copy |
| `…CharacterVisualController.ViewGun` | `lobby_camera/code/mirror/` | 10-18 | 2f9df59a | same as 10-13 and as `walk_anim/code/new` (10-11): untouched since the 10-11 polish |
| `…CharacterVisualController.Puppet` | `lobby_camera/code/mirror/` | 10-18 | 15094bae | same as 10-13 (1444 lines) |
| `…CVC.AvatarKid` / `AvatarSource` / `AvatarPrewarm` / `Binder` / `PuppetPool` / `SpawnPop` / `TeamOutline` / `InkColors` | `lobby_camera/code/mirror/` | 10-18 | — | all same as 10-13 |
| `ReplicatedStorage.Shared.Characters.PuppetAnimator` | `lobby_camera/code/new/` | 10-18 | a0010a29 | 1332 lines; only +1 line (`kid.Unarmed = nil`) over `lobby_camera/before` = `gameplay_new_live/slide/after` (10-14) |
| `ReplicatedStorage.Shared.Characters.KidPoser` | `lobby_camera/code/new/` | 10-18 | 58d49174 | 527 lines; +Unarmed |
| `ReplicatedStorage.Shared.Characters.AvatarRig` | `weapons_redesign/code/mirror/` | 10-13 | 815784a7 | = `walk_anim/code/new` 10-11; no later copy |
| `ReplicatedStorage.Shared.Characters.InspectMotion` / `Config.InspectConfig` | `weapons_redesign/code/mirror/` | 10-13 | a1a76284 | no later copy |
| `ReplicatedStorage.Shared.Config.CharacterVisualConfig` | `weapons_redesign/code/mirror/` | 10-13 | d1e0aa80 | = walk_anim/code/new 10-11; no later copy |
| `ReplicatedStorage.Shared.Characters.Gait` / `GearRig` / `KidRig` / `RigSolver` / `SquidPoser` | `weapons_redesign/code/mirror/` | 10-13 | — | |
| `ReplicatedStorage.Shared.Config.CameraConfig` (`FirstPerson.Gun`) | `lobby_camera/code/new/` | 10-18 | 6d41d14d | |
| `…Controllers.CameraController` / `.FirstPerson` | `lobby_camera/code/new/` / `lobby_camera/code/mirror/` | 10-18 | — | only the hooks the gun uses (camera itself = part 1) |
| `ReplicatedStorage.Shared.Characters.MeleeMotion` / `Config.MeleeConfig` | `gameplay_new_live/melee/new/` (= `pull/new_*`) | 10-14 | 86d01f3b | |
| `ReplicatedStorage.Shared.Config.SlideConfig`, `FXController` slide hunk | `gameplay_new_live/slide/after/` | 10-14 | — | |
| `ReplicatedStorage.Shared.Characters.EmotePoser`, `Config.EmoteConfig` | `gameplay_new_live/emote/after/` | 10-14 | — | EmoteController newest = `gameplay_hud_new/build/input/pull/Client.EmoteController.lua` 10-16 (not diffed) |
| `…Controllers.WeaponController` (pose/aim calls only) | `settings_inkshot/build/zoom/after/` | 10-15 | — | |
| `ServerScriptService.Server.Services.CharacterService.AimRelay`, `Shared.Weapons.AimCodec`, `WeaponConfig.Framework.Aim` | `weapons_redesign/code/mirror/` | 10-13 | — | WeaponConfig recoil lines identical in `admin_dashboard/build/agents/weapons/pull/` 10-14 |
| `…LobbyController.Showroom.Motion` (Draw/Reload keys) | `lobby_camera/code/mirror/` | 10-18 | — | same as 10-13 |
| `Shared.Config.ShotVfxConfig.MuzzleShot` | `weapons_redesign/code/mirror/` | 10-13 | — | |

Docs read: `walk_anim/CHANGES.md`, `gun_inspect/{CHANGES,A_NOTES}.md` (+PLAN/B/C/D skimmed via CHANGES), `first_person_camera/CHANGES.md`,
`settings_live/CHANGES.md`, `lobby_camera/CHANGES.md`, `muzzle_barrel_check/NOTES.md`, `muzzle_vfx/CHANGES.md`,
`gameplay_new_live/{slide,emote,melee}/CHANGES.md`, `tester_build/audit/DIGEST.md` (CHAR-1..13), `arsenal/CHANGES.md`,
memory notes walk-anim-polish, gun-inspect-plan, settings-live, muzzle-shot, ivory-arsenal-weapons, lobby-camera.

### 2.1 Big picture (facts)

- **No AnimationTracks anywhere.** Characters are 100 % procedural code keyframes / springs. The gameplay character is an
  invisible collider; what everyone sees is a client-side **puppet** per combatant. The avatar clone has every body part
  **Anchored**, its **Motor6Ds disabled**, and `Animator` instances destroyed (AvatarKid `prepareClone` l.134, STRIPPED
  list incl. "Animator"). Each frame: PuppetAnimator (pure state) → KidPoser (bone channels P/Y/R/TX/TY/TZ on the KidRig
  skeleton) → AvatarRig.solve (retarget onto the R15 joints: `part1 = part0 * C0 * T * C1^-1`, no Motor6D.Transform
  writes) → AvatarRig.reachArm IK → **one `Workspace:BulkMoveTo` for every puppet part** (CVC `onRenderStep` l.1154).
  (src: CVC header l.1-26; AvatarKid l.1-10, 134-170; AvatarRig l.1-28; DIGEST "the place has 0 Animation instances")
- Avatars: the player's own R15 (AvatarService template, height-normalised to 5.3 studs, `AvatarConfig.BodyHeight`), Default
  template while loading, local Mannequin as last resort (CVC `applyTemplate` l.423).
- **Render order (per frame):** CameraController `BindToRenderStep` **Camera+1 (201)** → at its end fires
  `CameraController.Rendered(cframe, dt)` (l.708) → CVC `onCameraRendered` places the **FP view gun** (one BulkMoveTo).
  CVC's own puppet step is also bound at **Camera+1** (`"InkwaveCharacterVisuals"`, l.1671). WeaponController at **Camera+2**
  (l.2094) fires shots and reads `Muzzle`; ProjectileRenderer's muzzle flush runs on RenderStepped (after all binds).
  Avatar cache maintenance on Heartbeat (l.1656). (src: lobby_camera/code/new CameraController l.708/774, CVC l.1626/1656/1671;
  muzzle_vfx/CHANGES.md "Frame order")

### 2.2 `…Controllers.CharacterVisualController` (CVC) — lobby_camera/code/new 10-18

| Function (line) | What it does |
|---|---|
| `displayedState` (392) | local puppet shows MovementController's **predicted** state when both record + predicted are ClientRequestable & alive; server states (death, special, super jump, roll) come from the record |
| `weaponOf` (486) / `applyHeld` (516) | held model = record `Weapon<ActiveSlot>` + `Skin<Slot>` (legacy `WeaponId`), or the local override from `SetHeldWeapon` (WeaponController predicted slot) → `Puppet:SetWeaponModel` |
| `applyInspect` (540) | remote inspect: `elapsed = clamp(3.0 − (InspectEndsAt − ServerTimeNow), 0, 3)` → `PlayAction("Inspect",{Elapsed})` else `"InspectEnd"`; skipped for the local puppet |
| `applyMelee` (561) | remote melee: `elapsed = now − MeleeAt`; plays if `< MeleeMotion.Duration` (0.68 s) |
| `onAttribute` (576) | record attribute fan-out: State, PaintOwnerId/TeamId, Ink/MaxInk, SpecialReady, SpawnProtected, InspectEndsAt, MeleeAt, HELD_ATTRIBUTES (WeaponId, ActiveSlot, Weapon*/Skin*), HP drop → `"Flinch" {Amount}` |
| `onBind` (613) / `onUnbind` (662) | pool Acquire, template, held gun, backpack, inspect catch-up, spawn pop (SpawnPop) |
| `refreshGunPose` (859) / `applyGunPose` (899) | rotates a puppet's gun entries in the frame's bulk list about the gun box centre (`pivotAt` 0..1 toward the grip) — the showroom's draw/inspect/reload path, reused by the live inspect |
| `applyInspectGun` (946) | live puppets: `Kid.InspectGun` × `InspectMotion.withLift` applied with `PivotAt = 1` (turn in the hand) |
| **`onCameraRendered` (969)** | the FP gun (§2.3) |
| `onRenderStep` (1021) | per puppet: StateId, FlightProgress, aim (local = camera LookVector yaw/pitch l.1052-1054; remote = `aims[id]` if `< 1 s` old, `AIM_FRESH_SECONDS`), **`puppet.FirstPersonHidden = FirstPerson.hidesBody(CameraController:GetFirstPersonBlend())` for the local puppet only** (l.1059/1066), `puppet:Step`, inspect gun turn, events → signals; display puppets; outline tracker 10 Hz; one BulkMoveTo |
| `SetAim` (1729) | `aims[id] = {Yaw, Pitch, Time=os.clock()}` (fed by WeaponController.onAimSnapshots) |
| `SetHeldWeapon` (1763) | local predicted slot model (WeaponController l.1333) |
| `CreateDisplayPuppet` (1832) | `DisplayOptions.Unarmed` (10-18): `SetWeaponModel(nil)`, placeholder hidden, `Kid.Unarmed = true` |
| DevCommand (1289, Studio) | Stats, List, Describe, PlayAction, Inspect, SetAim, Profile, Freeze/FreezeOn/Unfreeze, LiveHidden… |

Stats on `Workspace.CharacterVisuals` attributes: Active, Pooled, Built, Parts (bulk count), UpdateMs (avg per frame, 1 s).

### 2.3 `…CharacterVisualController.ViewGun` — the FP gun (lobby_camera/code/mirror 10-18 = 10-11 polish)

**How it is built:** it is **the local puppet's OWN held gun model** (the clone `Puppet:SetWeaponModel` made from
`ReplicatedStorage.WeaponModels.<id>`, skin applied), **moved into camera space** — not a second clone. In FP
`Puppet._eyeHidden` stops `placeKid` from writing the gun parts (Puppet l.1185); CVC `onCameraRendered` computes the Grip
CFrame with pure `ViewGun.step` and writes every gun part with `Puppet:PlaceViewGun(grip)` (Puppet l.859: `grip * offset[i]`)
in **one `BulkMoveTo(…, FireCFrameChanged)`** (CVC l.1017). So skins, slot swaps, the grenade come for free and
`Grip.Muzzle` (= `GetAttachment("Muzzle")`) is on the visible gun. **No arms or hands in FP** (the whole kid avatar is
hidden; only gun parts are placed). Runs inside **CameraController.Rendered (Camera+1)**, before WeaponController (Camera+2).

Skip / reset conditions (CVC l.974): no local entry, no held model (`GetGunLength` nil), `SetLiveHidden`, Freeze,
`not puppet.FirstPersonHidden`, `puppet.Culled` → `ViewGun.reset` (Rotation nil, all springs/blends 0).

Inputs CVC passes (l.991-1009): Camera = rendered cframe; Speed/Velocity = **gameplay root `AssemblyLinearVelocity`**;
Grounded = `Kid.Grounded > 0.5` (animator, damped 20/s); **Zoomed = `CameraController:GetLookScale("Zoom") ~= nil`**
(WeaponController sets it while zoomed, l.798); **Reloading = record `ReloadEndsAt > ServerTimeNow`** (server attribute);
Length = `GetGunLength` (= `max(0.3, −Muzzle.Z)`, else 1.5; AK 2.08); Clearance = one `Workspace:Raycast` from the camera
along LookVector of `ViewGun.reach(len) = max(1.75, 2.9) + len + 0.25` (AK ≈ 5.2 studs) excluding character + puppet;
Inspect = `Kid.InspectView` (inspect AND melee); Stride = `CameraController:GetFirstPersonStride()` phase;
Aiming = `Kid.AimBlend`; Center = `Puppet:GetGunCenter()` (visible-part box centre in Grip frame).

`ViewGun.step` (l.142) layers and numbers (`CameraConfig.FirstPerson.Gun`, lobby_camera/code/new CameraConfig l.344-395):

| Layer (ViewGun lines) | Numbers |
|---|---|
| Base placement (231, 250) | `grip = CFrame.new(cam.Pos + camRot * offset) * lagged * hip * reloadTilt * motion`; **Offset (1.05, −1.15, −1.75)** studs camera space; **ZoomOffset (0, −1.25, −2.9)** |
| Hip angles (245) | **HipAngles (2, 6, 7)°** = muzzle up, yaw toward crosshair, cant in; × (1 − zoom) |
| ADS / zoom (161-164) | `Zoom` damp **ZoomRate 14**/s, smoothstepped; hipK = 1 − zoom |
| Look sway / lag (147-159, 220-222) | rotation lerps to the view at **SwayRate 16**/s (`1−e^(−16dt)`), never > **SwayMax 6°** behind; **LookShift 0.45** studs/rad slide toward the lag side (hip only) |
| Stride bob (166-190) | on the camera head-bob clock (FirstPerson **BobFrequency 0.125 steps/stud** → 3 steps/s at 24), trailing **BobLag 30°**; U path: side `sin ψ`, low `cos²ψ − 0.5`; **BobAmount (0.075 side, 0.05 depth)** studs, **BobAngles (1.5 dip, 1.5 yaw, 2.5 roll)°**; full at **BobSpeed 24** studs/s; fades **BobRate 8**/s; **BobZoom 0.15** kept in ADS |
| Run carry (192-197) | from **Run.From 0.55** × 24 = 13.2 studs/s (smoothstep to 24), grounded only; × (1 − Aiming) × (not Zoomed); in **RateIn 5**/s, out **RateOut 12**/s; **Offset (0.05, −0.06, 0.03)**, **Angles (−5, 4, 5)°** |
| Inertia spring (199-218) | under-damped `Spring.stepDamped` **ω 11 rad/s, ζ 0.5** on position + tilt; target = −localVel × **Scale (0.0035, 0.0028, 0.0025)** clamped **Max (0.1, 0.13, 0.08)** studs (saturates at 28.6 / 46 / 32 studs/s); strafe roll **4°**; rise pitch **0.1°/(stud/s)** max **5°**; landing kick if fall > **LandFrom 20** studs/s: SwayV.Y −= min((fall−20)×**0.025**, **1.2**), TiltV.X −= kick×**0.35**; **Zoom 0.35** kept in ADS |
| Breathing (224-229) | standing still (×(1−Bob)×(1−0.8 zoom)): figure-eight **0.22 Hz**, **Amount (0.008, 0.006)** studs, **Roll 0.4°** |
| Reload pose (162, 242-243) | **ReloadDrop 0.5** studs, **ReloadTilt 30°** muzzle up, **ReloadRoll 12°**, **ReloadRate 9**/s — one static pose, driven by the SERVER `ReloadEndsAt` |
| Wall pull (232-236, 242) | need = −offset.Z + len + **WallGap 0.25**; pull = clamp(need − clearance, 0, **PullMax 1.4**), **PullRate 20**/s, along +Z |
| Inspect (V) / melee (251-257) | applied LAST: `grip *= CFrame(inspect.Pos + center) * inspect.Rot * CFrame(−center)` (turn about the gun's middle) — InspectMotion.ViewKeys / MeleeMotion View (§2.8) |
| Fire recoil / kick | **none in ViewGun.** Only the camera's `AddRecoil` (WeaponController l.1490-1493, when `Definition.Recoil > 0`): AK 0, Pistol 0, BurstRifle 0, **Shotgun 0.014, RPG 0.03, Sniper 0.005 + 0.013×charge** (INKWAVE units). The gun follows the kicked camera (rotation lags at 16/s). |
| Equip / swap motion | **none**: `SetHeldWeapon` → `SetWeaponModel` destroys the old clone and clones the new one the same frame (pop) |
| Sprint pose | **none** (no sprint mechanic); the Run carry above is the "at speed" pose |
| Slide | **nothing FP-specific** in ViewGun; it sees root speed up to 38.4 → speed01 = 1 → full run carry/bob unless firing (inferred from the code path; the camera dips 1 stud via SlideConfig.CameraDip) |
| Charge (sniper) | nothing besides ADS zoom and `Aiming` (AimStart holds `Kid.AimBlend`) |

FP body hiding (`Puppet._step` l.1297-1321, `setKidVisible` l.1026, AvatarKid `SetVisible` l.368): `eyeHidden =
FirstPersonHidden and kidShown and not culled` → kidMode "Hidden" → `avatar:SetVisible(false)` writes
**`LocalTransparencyModifier = 1`** on every avatar BasePart + Decal (faces) (`_hideables`), code tank/placeholder hidden,
**backpack hidden** (`setPackShown(false)`), then `setGunShown(true)` keeps the gun parts at LTM 0. The hidden kid is
**still fully posed and bulk-moved every frame** (KidPoser.solve + placeKid l.1378-1380, incl. reachArm and backpack parts)
so HeadTop/Chest attachments and the Muzzle hint keep following. HideAt = blend ≥ **0.6** (FirstPerson.hidesBody l.225;
blend damped **BlendRate 9**/s ≈ 0.35 s). FP is refused in Squid/Submerged profile, flights and while boom keys
**"Emote"** or **"Lobby"** are set (`ThirdPersonBoomKeys`, CameraConfig l.327); **`FirstPerson.StudioOnly = true`**: outside
Studio the view is always third person (CameraConfig l.319). Eye = feet + **3.45**, +0.35 forward; FOV setting + **38°**
horizontal (82 → 120 ≈ 88.5° vertical).

**Plugs in here:**
- FP per-gun pose sets → `ViewGun.step` + `CameraConfig.FirstPerson.Gun`: add `Gun.Weapons[weaponId] = {Offset, ZoomOffset,
  HipAngles, Run, Bob*, Inertia scale, Reload keys…}` merged over the defaults, and an `Input.WeaponId` (CVC l.991 passes
  `puppet.WeaponModelId`). **low** (pure module, spec `Characters/ViewGun` 11 tests; one file).
- FP fire kick → `ViewGun` State: a new kick spring (back/up/pitch/roll per gun) fed by an `Input.Fire` impulse count, or
  zero-plumbing: pass `Recoil = kid.Recoil` (PuppetAnimator recoil spring, already kicked by every local "Fire" from
  WeaponController l.1484; ω 22, ζ 0.45, impulse 7). Must stay inside `onCameraRendered` (before Camera+2) so the muzzle
  rig stays on the tip. **low**.
- FP reload keyframes → replace the static drop with `Showroom.Motion` Reload keys (`LobbyController.Showroom.Motion`,
  stretched to `Magazine.ReloadTime`) driven by WeaponController's predicted `ReloadChanged(true, endTime)` instead of the
  server `ReloadEndsAt` (one RTT late, inferred). **low-medium** (new CVC input API).
- FP sprint / slide / jump / land poses → `ViewGun.step` new layers keyed on `Input.Sprinting` / `Input.Sliding`
  (MovementController `IsSliding()` / `SlideChanged`, a future sprint flag); jump/land already = Inertia (add per-gun
  scale, a jump-start impulse from `MovementController.Jumped`). **low**.
- FP draw / swap → CVC `SetHeldWeapon` (l.1763): when `entry.Puppet.IsLocal` and FP, start a ViewGun "Draw" timer
  (Showroom.Motion Draw: 0.6 s, from (−60°, 10°, −25°) low right with 0.3 studs drop). A holster-out phase needs the OLD
  clone kept alive (SetWeaponModel destroys it at once). **medium**.
- FP charge pose → new `Input.Charge` 0..1 from WeaponController (current charger weapon) via a new CVC setter. **low**.
- FP arms/hands → new pure module (e.g. `CharacterVisualController.ViewArms`) called in `onCameraRendered` after
  `ViewGun.step`: a dedicated arm model (clone of the local avatar's Right/Left UpperArm, LowerArm, Hand + shirt, or a
  stylised glove set), shoulders anchored in camera space, two-bone IK with the existing `AvatarRig.reachArm` maths to the
  grip (`avatar.GripOffset:Inverse()`) and the support point (`Puppet._gunSupport` / `Kid.Support.Points` / computed),
  parts appended to `viewParts` before the same BulkMoveTo. **medium**: re-using the hidden puppet's own arms is NOT
  viable as is (they are posed at the body's third-person shoulders; the view gun sits ~2 studs ahead of the eye, beyond
  `reachArm`'s OUT_OF_REACH 1.3 arm lengths with 1.77-stud arms → it lets go); Clothing (Shirt) only renders on parts in a
  Humanoid model (inferred); layered clothing; near-plane clipping at FOV 88. Cost ≈ +6 BulkMoved parts + 2 IK solves/frame.
- Hidden local body in FP → `Puppet._step` l.1378: when `eyeHidden`, place only Head + UpperTorso (like the squid branch
  l.1381-1394) instead of the full pose. Saves ~16 avatar + 4 backpack part moves and a KidPoser/AvatarRig solve per frame.
  **low-medium** (HeadTop/Chest/Muzzle consumers; a future FP arms module may want the solved torso).

### 2.4 `…CharacterVisualController.Puppet` (lobby_camera/code/mirror 10-18 = 10-13) — `--!native`

| Function (line) | Fact |
|---|---|
| `supportPoint` (592) | free hand point in Grip frame: Grip `Support` attachment (none of the 7 models has one, DIGEST) → `Kid.Support.Points[id]` (only InkPistol (−0.05, −0.15, −0.3)) → computed `(tip.X − 0.05, tip.Y × 0.1, tip.Z × 0.32)`; none if muzzle < 0.6 ahead (grenade) |
| `SetWeaponModel` (640) | `template:Clone()` + `SkinLook.apply` + all BaseParts Anchored/no collide/query/touch, LTM 1, offsets relative to Grip, `_gunMuzzle = Grip.Muzzle`, `_gunCenter` box centre, `_gunSupport`; old clone `:Destroy()`ed. **No weld**: parts are placed each pose at `grip = world[RightHand] * avatar.GripOffset` (`GripOffset = CFrame(0, −handSize.Y × GearRig.GripDrop 0.3, 0) * Angles(−90°,0,0)`, AvatarKid l.225) |
| `PlaceViewGun` (859), `GetGunLength` (871), `GetGunCenter` (881) | FP gun helpers |
| `placeKid` (1105) | `avatar:Solve(kidPose, KidBase·feet − presence sink)`; **two-handed hold**: carry (`KidPoser.carryWeight`) → right hand reached to `UpperTorso * CarryAnchor * GripOffset⁻¹` (pole RightPole (0.6, −0.8, 0.1)); support (`supportWeight`) → left hand reached to `grip:PointToWorldSpace(support)` (pole (−0.6, −0.8, 0.1)); skipped when `GunOffsetHeld`; gun parts appended unless `_eyeHidden`; backpack behind UpperTorso |
| `_step` (1228) | animator step; LOD: Near **45** (every frame), Mid **110** (every **2** frames; Crowded > 8 puppets → every **3**, distances × **0.6**), Far **220** (every **4**), Cull **800**; off-screen (view cone + 0.15 rad) every **8** frames; QualityScale Low 0.6 / Medium 1 / High 1.5; staggered by `combatantId % 4` |

### 2.5 Third-person animation — `PuppetAnimator` (10-18) + `KidPoser` (10-18)

Procedural: PuppetAnimator integrates damps/springs into `KidPoser.Params`; KidPoser writes bone channels; nothing uses
Motor6D.C0/C1/Transform at runtime (AvatarRig solves CFrames; parts are anchored). Remote locomotion is **derived locally
from the replicated root**: `trackRoot` (PA l.792) feet delta/dt → Velocity (lerp **VelocityLambda 14**), vy (**30**),
fast vy (**90**), yaw from root LookVector, yaw rate (12), teleport > **14** studs; step-pop smoothing `smoothY`
(threshold 0.24, clamp 2.8, ω 24). `Follow.MaxDt 0.1`.

PuppetAnimator key functions: `onStateChanged` 557, `PlayAction` 632, `TriggerJump` 769, `land` 781, `updateAirGround` 836,
`updateKidSprings` 875, `updateKidParams` 895, `Step` 1148. KidPoser: `legsAndBody` 156, `unarmedArms` 264, `weaponArms` 272,
`throwLayer` 350, `specialLayer` 364, `rollLayer` 390, `flinchLayer` 406, `emoteLayer` 421, `headLook` 464, `solve` 476,
`carryWeight` 514, `supportWeight` 518. (Config: CharacterVisualConfig 10-13.)

| Pose / state | Driver | Numbers |
|---|---|---|
| Idle | KidPoser layer 1 | breath **0.45 Hz**: pelvis −0.02 ± 0.012, chest ±0.025 rad, shoulders roll ∓0.12, elbow L 0.25, slight knee bend −0.1 |
| Walk / run | `Gait` (phase advances with DISTANCE) | RunSpeed **24** (PlayerConfig Run.TopSpeed); cycle **3.4 → 7.6 studs** (≈ 3.2 cycles/s = 6.3 footfalls/s at 24); thigh 0.3→0.95, knee 0.55→1.55 (+0.12 stance), arm 0.25→0.8, bob 0.03→0.14 studs, pelvis twist 0.12 (chest −1.4×); run weight full at speed01 **0.35** (MoveWeightSpeed); lean **0.14** rad at run + **0.0016**/(stud/s²) (clamp −0.08..0.15), max **0.3**, bank **0.0065**·yawRate·speed max **0.22**, LeanLambda **10**; footsteps ≥ 2 studs/s at phase 0.25 / 0.75. Above 24 studs/s speed01 clamps, cycle length stays 7.6, cadence keeps rising linearly (formula) |
| Carry (on the move) | weaponArms + Puppet IK | shoulder **0.5**, elbow **1.0**, CarryBob **0.06** rad per step (lag 0.06 cycle); CarrySupport **1**: left arm toward (0.62, yaw −0.62, roll 0.1, elbow 1.05) then IK; **CarryAnchor** Side 0, Height −0.15×torso, Front 0.45 studs, Yaw **48°**, Pitch 5° (gun across the chest) |
| Aim / fire | `PlayAction("Fire")` | AimTimer **AimHold 0.5 s**, AimBlend damp **16**/s; aim shoulder = π/2 + pitch − 0.35 − bodyPitch, elbow 0.35; chest twist 55 % of yaw (±0.6), shoulder yaw ±0.9; pitch clamp −1.2..1.3; **recoil** impulse **7** on a spring ω **22** ζ **0.45** → elbow +0.28·r, shoulder −0.12·r, chest +0.05·r (same for every gun); `"AimStart"/"AimEnd"` hold it (charge, zoom) |
| Jump / air | air detect (vy > **6** within 0.25 s) or local `MovementController.Jumped` → TriggerJump | stretch impulse **2.2** (squash spring ω 15 ζ 0.32), tank kick −0.9; air tuck/fall by AirRise (vy / **30**) |
| Land | settles when vyFast > −4 or 0.25 s | squash impulse **−2.4**, crouch **0.85** × CrouchDrop **0.62** studs (crouch spring ω 11), tank −1.8; full above **12** studs/s (LandFxSpeed) |
| Enemy ink | state KidEnemyInk | sink 0.08, 17 rad/s wobble |
| Throw (grenade G) | ThrowWindup/Throw/ThrowCancel | 0.42 s (release 0.14, follow 0.22), windup timeout 2.5 s |
| Dodge roll | Dodge action / DodgeRoll state | 360° tumble in **0.3 s** about RollPivot 0.42×height |
| Special (Tidal Slam) | SpecialLeap/Slam, SpecialLocked | arms up 2.75; dive; holds 1.2 / 0.9 s |
| Flinch | HP drop (`Amount` only, no `From`) | 1/35 per damage (0.15..1.5) × impulse 5, ω 16 ζ 0.4 |
| Squid (all modes) | code-built SquidRig + SquidPoser | hop length 2.88, height 0.56, undulation 2.2–5 Hz, swim depth 0.82, wall inset 0.62, PoseLambda 26; kid↔squid gesture ≈ 0.1–0.42 s (Gesture block) |
| Slide | `PlayAction("Slide",{Active})` — **local player only** (FXController l.2409) | stride fades out, Crouch **1** (×0.62), Lean **−0.12** rad, Rate **18**/s; ends in air / !CanFire (SlideConfig.Pose) |
| Melee (F) | `"Melee" {Elapsed}`; remote via `MeleeAt` | MeleeMotion 0.68 s (§2.8); arm held by Weight, aim twist, gun turn via `Kid.InspectGun` |
| Inspect (V) | `"Inspect" {Elapsed}` / `"InspectEnd" {Snap}`; remote via `InspectEndsAt` | §2.8 |
| Emotes | `SetEmote` ← Player attrs `Emote`/`EmoteAt` (every client, Heartbeat) | Wave 2.4, Cheer 2.2, Dance 4.8, Point 1.8, Laugh 2.6, Salute 2.2 s; fade in 0.2 / out 0.25; EmotePoser layer (left hand gestures, gun stays in right) ; local emote forces 3rd person (boom key "Emote" +1.5) |
| Victory / Defeat | results | hop 1.8 Hz 0.45 studs / sway 0.2 Hz |
| Unarmed lobby walk | `Kid.Unarmed` (display puppets) | right elbow gets the left's bend: 0.25 idle, lerp(0.25, 1.1, speed01) moving, 0.5 air; carry/support weights 0 |
| Head look | layer 10 | yaw ±0.8, pitch ×0.45 (−0.35..0.4); weight 0.55 → 1 aiming |
| Spawn / death | | pop 0.16 s overshoot 1.6, 6 Hz protection flash; death swell 0.1 s ×1.18 then "Died" burst |
| **Reload** | — | **no third-person reload pose** (DIGEST CHAR-1) |
| **Weapon swap / draw** | — | **none on live puppets** (model pops; CHAR-10). Showroom.Motion has Draw 0.6 s / Reload keys for the display character only |
| **Sprint / vault** | — | do not exist |

`AvatarRig` (10-13): `describe` 173, `solve` 318 (`out[part1] = parent * C0 * T * C1⁻¹`), `armChain` 349, `reachArm` 420
(two-bone, weight-blended goal + bend plane, lets go between 1 and **1.3** arm lengths).

**Plugs in here:**
- Per-gun TP holds → `KidPoser.weaponArms` (l.272) + a per-archetype hold table in `CharacterVisualConfig.Kid`
  (RPG shoulder, sniper cheek, pistol two-hand) and `Grip.Support` attachments on the WeaponModels. **medium** (avatar
  proportions vary; reachArm saves it).
- TP reload → new PuppetAnimator action `"Reload"` (driven like `applyInspect` by record `ReloadEndsAt` for every
  combatant, by WeaponController for the local one), gun turn through the existing `Kid.InspectGun` channel and
  `applyInspectGun`, keys from Showroom.Motion Reload. **low-medium**.
- TP draw/swap → CVC `onAttribute` HELD_ATTRIBUTES branch (l.598) + `SetHeldWeapon` → `"Draw"` action on the same gun
  channel. **low-medium**.
- Sprint pose → `PuppetAnimator.updateKidParams` (l.895) / `KidPoser` gait: today speed > 24 only raises cadence; add a
  sprint lean/arm layer keyed on a replicated flag or on speed01 > 1 (raise `Gait.RunSpeed` usage). **medium**.
- Vault → new timed action like `_meleeT` (PA l.973) + KidPoser layer (legs tuck, hand plant). **medium**.

### 2.6 Replication — how others see you

| Channel | What | Rate / size | Source |
|---|---|---|---|
| Gameplay root CFrame | player characters are normal Roblox characters (`LoadCharacterWithHumanoidDescription`), client-owned physics (inferred); bots `SetNetworkOwner(nil)` | Roblox physics replication (not set in code) | CharacterService l.370-392 |
| Body pose | **each client poses every remote puppet locally** from that root (velocity, yaw, air/land detection, gait) + record `State` | per frame, LOD | PuppetAnimator.trackRoot |
| Upper-body aim | C→S `AimUpdate {Yaw, Pitch}` (unreliable) from `CameraController:GetAimRay()`; S→C `AimSnapshots` packed 6 B/entry (u16 id, i16 yaw, i16 pitch), sent to each player without its own entry | send ≤ **20 Hz** (SendInterval 0.05), MinDelta **0.01 rad**, KeepAlive **0.5 s**, StaleAfter **1.0 s**, ≤120 entries; client uses it < 1 s old, **no interpolation** (set straight into `Kid.AimYaw/AimPitch`) | WeaponController.sendAim l.1527, onAimSnapshots l.1690; AimRelay l.83-157; AimCodec |
| Fire pose | `ShotFired` remote → `PlayAction(shooter, "Fire")` (Charger Begin → `"AimStart"`, Roller → `"Fire","Flick"`) | per shot | WeaponController.onShotFired l.1648-1687 |
| Held gun / skin | record `ActiveSlot`, `Weapon<Slot>`, `Skin<Slot>`, `WeaponId` | on change | CVC HELD_ATTRIBUTES |
| Inspect | record `InspectEndsAt` (server time; start + 3.0) | on change | CVC applyInspect |
| Melee | record `MeleeAt` | on change | CVC applyMelee |
| Emote | **Player** attrs `Emote` / `EmoteAt` | on change | EmoteController |
| Flinch | record `HP` drop | on change | CVC onAttribute |
| Super Jump | `SuperJumpEvent` Launch/Land | per event | CVC onSuperJumpEvent |
| Dodge | `DodgeRoll` state (+ local predicted action) | | |
| **Slide** | **not replicated** — remote players see a 38.4-studs/s run cycle | — | slide CHANGES "Third person only"; CHAR-2 |
| Reload | `ReloadEndsAt` exists but **no TP pose reads it** | | CHAR-1 |

**You in FP, seen by others:** nothing differs. `FirstPersonHidden`, ViewGun placement and its bob/inertia are local only
(CVC sets FirstPersonHidden only for `puppet.IsLocal`). Others see your normal TP puppet, aiming along your FP aim ray
(20 Hz). (fact from code; not checked with 2 clients)

**Plugs in here (replicating new moves):** copy the `MeleeAt` pattern — server writes a record attribute on a granted
request (`SlideAt` in `MovementValidationService.onSlideRequest`; `SprintOn` boolean or a CharacterState-contract
Modifier; `VaultAt` + target), CVC `onAttribute` (l.576) + `onBind` (l.613) call `PlayAction` for remote puppets
(`puppet.IsLocal` keeps the predicted local path). **medium** (CharacterState header forbids parallel state booleans —
use a Modifier/attribute; one-way latency; attribute traffic × combatants). Cost: one attribute message per event per
combatant to every client; pose cost unchanged (pure maths).

### 2.7 Gun models (`ReplicatedStorage.WeaponModels`)

- 7 Models: InkAK, InkBurstRifle, InkShotgun, InkSniper, InkRPG, InkPistol, InkGrenade (DIGEST). PrimaryPart **`Grip`**
  (invisible, at the palm), **−Z = barrel**, +Y = top, **`Grip.Muzzle`** attachment, MeshParts **`Ivory` + `Dark`** = the
  two halves of ONE gun (one atlas, both always rendered); `Scale` attribute = factor applied to the library mesh. Lengths
  AK 2.7, Burst 2.5, Shotgun 2.5, Sniper 3.4, RPG 3.3 studs, grenade 1.7 tall. No `Grip.Support` attachment on any.
  Skins: `Shared/Weapons/SkinLook.apply` (decor parts ride the grip). (src: arsenal/CHANGES.md; CharacterVisualConfig l.362-369;
  LobbyController.WeaponModels header)
- **Guns sit yawed 16° inside their models** (barrel toward the grip's −X): `Grip.Muzzle` is 0.26–0.48 studs beside the real
  tip. Measured tips (Grip space, `ShotVfxConfig.MuzzleShot.Tips`, GunYaw `math.rad(16)`): AK (−0.367, 0.437, −2.048),
  Burst (−0.31, 0.397, −1.8), Shotgun (−0.335, 0.51, −1.892), Sniper (−0.476, 0.463, −2.61), RPG (−0.361, 0.582, −2.302),
  Pistol (−0.256, 0.56, −1.569). `InspectMotion.GunYaw = rad(16)` too.
- Muzzle FX in FP: `FXController.hintBarrel` → `CVC:GetAttachment(id,"Muzzle")` (= the view gun's Grip.Muzzle in FP) →
  `ShotVfx.MuzzleShot` rig on `Grip × Tips[model name]`; verified **0.000 studs** from the tip in FP and TP (muzzle_barrel_check);
  barrels within **5 studs** of the camera draw ×**0.7**; MaxGap 6. Open: globs/drips fall right in front of the FP gun.
  The gameplay shot origin is NOT the barrel: chest **4.2** + right **1.0** + forward **2.0** (WeaponConfig.Framework);
  trails from within **9** studs of the camera start drawing **7** studs out (ShotVfxConfig.Trail NearSpawn/NearStart).

**Plugs in here:** FP muzzle goo → `ShotVfx.MuzzleShot` (skip globs/drips when Near, add an FP "spit" on the view gun);
any new gun model needs its tip measured into `MuzzleShot.Tips` + Tips-aware ADS sight alignment. **low**.

### 2.8 Inspect, melee, slide, emote in detail

- **InspectConfig** (10-13): Duration **3.0 s**; Beats FirstSide 0.40, Flip 1.38, SecondSide 1.68, Return 2.55, Settle 2.92;
  RestartSpacing 0.5; CancelBlend **0.12**; camera push-in Boom −9 / FOV −3 (EaseIn 0.45 / EaseOut 0.4; boom does nothing in FP,
  the −3° FOV still applies); server MinSpacing 0.5.
- **InspectMotion** (10-13): monotone cubic (Fritsch–Carlson) per channel; TP `Keys` (l.128-144) = Weight, AimPitch/Yaw
  (e.g. FirstSide 1.15/0.25), gun pitch/yaw/roll (roll 0→100→114→300→318→355→360°), lift 0.1; `PivotAt = 1` (turn about the
  grip); sniper/RPG lift ×1.6. FP `ViewKeys` (l.163-177): Move (−0.72, 0.34, −0.12) yaw 44 pitch 18 roll −48 → … → SecondSide
  (−1.15, 0.4, −0.16) −44/24/48 → back; middle ≈ 2.6 studs from the eye, stock ≥ 1.5. Measured peak 934°/s, no dead stops.
  PuppetAnimator: start/seek glide `max(CancelBlend, FirstSide)` = 0.4 s, seek tolerance 0.25, late-start 0.05; snapped by
  Fire/Flick/AimStart/Melee, faded by ThrowWindup/Dodge/Special/!CanFire, death snaps (PA l.482-555, 618-697).
- **MeleeMotion** (10-14, `gameplay_new_live/melee/new`): WindUp **0.25**, Strike **0.07** (ease-out cubic), Hold **0.08**,
  Recover **0.28** → **0.68 s**; cooldown 0.9; trigger held up 0.4 s. TP gun keys (32, −18, −22)° lift (0.15, 0.25, 0.4) →
  (−38, 26, 34)° lift (−0.2, 0.15, −0.9); **FP View** Move (0.3, −0.05, 0.45) view (−18, 16, 24)° → Move (−0.5, 0.12, −1.05)
  (38, −24, −48)°. Multiplied into `Kid.InspectGun` / `Kid.InspectView`, so FP = ViewGun Inspect input. Remote via `MeleeAt`.
- **Slide** (10-14): burst ×1.6 (38.4 studs/s) decaying over 0.45 s, cooldown 1.6 s, camera dip 1 stud (in 0.08 / out 0.25);
  pose local only (above). No FP gun reaction.
- **Emote**: plays in TP for the local player (boom key), EmotePoser on every puppet.
- **Squid**: the camera leaves FP (profile ≠ Kid) → blend < 0.6 → puppet shown again; squid form is always seen in TP.

### Unverified
- Anything changed in Studio after the copy dates: CVC / PuppetAnimator / KidPoser / CameraConfig after **10-18**;
  ViewGun / Puppet / AvatarKid confirmed unchanged only up to **10-18**; AvatarRig / InspectMotion / InspectConfig /
  CharacterVisualConfig / Gait / ShotVfxConfig have no copy after **10-13**; Melee/Slide/Emote modules after 10-14
  (EmoteController 10-16 not diffed). The 10-19/20 HUD sessions left no copies of these files.
- Order of the two **Camera+1** binds (CameraController vs CVC) within a frame is not set in code (both priority 201).
- Player-character root replication rate / interpolation (Roblox default; not in the code).
- FP reload pose starting one round trip late (reads server `ReloadEndsAt`) — inferred, not measured.
- FP during a slide reads as the run carry (root speed > 24) — inferred from the code path, not seen.
- The 16° gun yaw in ADS: ViewGun centres the Grip's −Z under the crosshair, so the visible barrel is ~9–10° off the view
  axis (atan of the Tips X/Z) — inferred, not checked on screen.
- Whether LTM-1 hidden avatar parts still cast shadows in FP.
- FP walk bob never seen in a live playtest (walk_anim memory); FP is Studio-only so testers never see it.
- Remote melee / emote / inspect never checked on a second client (DIGEST CHAR-7).
- Shirt texture on a cloned FP arm outside a Humanoid model (inferred Roblox behaviour).

### Risks (for an FP + fast-movement rework)
- **StudioOnly = true**: FP is not in the live game at all; turning it on exposes every untested FP path.
- ViewGun is tuned for 24 studs/s: speed01, bob strength and run carry clamp at 24; the bob *rate* keeps rising
  (0.125 steps/stud → 4.8 steps/s at 38.4); inertia saturates at 28.6 (strafe) / 32 (forward) studs/s; landing kick only
  above 20 studs/s falls. RIVALS speeds need retuning or speed-normalised layers.
- TP cadence: Gait cycle capped at 7.6 studs, so above 24 studs/s the legs just step faster (≈ 5 cycles/s at 38.4) — reads
  frantic; FP head bob (3 steps/s at 24) is already half the TP footfall rate (6.3/s).
- Remote aim steps at 20 Hz with no smoothing; fast flicks / strafes will look steppy on other screens.
- New moves are invisible to others until replicated (slide today = speed-hack look, CHAR-2).
- Weapon swap destroys + clones the model each press (no pooling): GC/instance churn on fast swaps, and no old model to
  animate a holster.
- Hidden local puppet is still fully solved and bulk-moved in FP (~20 parts/frame wasted) — fine today, matters on phones.
- Frame order is load-bearing: anything that moves the FP gun after Camera+2 breaks the verified 0.000-stud muzzle rig and
  trail start; new FP motion must live inside `onCameraRendered`.
- Avatar-dependent IK (2-stud torso, 1.77-stud arms, 5.3-stud height): FP arms built from avatar parts inherit odd sizes
  and accessories; a stylised arm set is safer.
- ADS alignment per gun is unsolved (yawed meshes, Grip.Muzzle off the tip); per-gun ZoomOffset/rotations will need measuring.
- Shared files (CVC, PuppetAnimator, KidPoser, CameraConfig, WeaponController) carry many sessions' hunks: pull live
  sources + checksums before editing (InkSync/Rojo overwrite risk).

## 3. Weapons — WeaponConfig per gun, fire path, shot origin, server validation, ShotVfx / ProjectileRenderer hooks

Read-only map of today's weapon code: config numbers per gun, the client fire path, server validation, shot visuals,
and where a first-person / fast-movement / per-gun-animation feature would hook in. All facts are from local mirrors
(Studio was not connected). "(inferred)" = my reading or arithmetic, not stated in code or docs.

### 3.0 Copies used (newest that reflects live)

| Script (place path) | Copy used (under `reference/`) | Date | Notes |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.WeaponConfig` | `admin_dashboard/build/agents/weapons/pull/WeaponConfig.lua` | 10-14 | md5 = `weapons_redesign/code/mirror` 10-13 (b5ea3283…). The straight-shots values (10-12) are in it. No later copy. |
| `…Config.SubWeaponConfig` | `gameplay_hud_new/build/server/after/SubWeaponConfig.lua` | 10-16 | Adds `GrenadeCooldown = 10` (pushed; `gameplay_hud_new/build/server/CHANGES.md`). |
| `…Config.MeleeConfig` | `gameplay_new_live/melee/new/MeleeConfig.lua` | 10-14 | Same size as `melee/pull/new_MeleeConfig.lua` (19:10). |
| `…Config.PassiveConfig` | `weapons_redesign/code/new/PassiveConfig.lua` | 10-13 20:28 | The live passives push (`weapons_redesign/effects/CHANGES.md`). |
| `…Config.PlayerConfig` / `NetworkConfig` / `ShotVfxConfig` / `CharacterVisualConfig` | `weapons_redesign/code/mirror/` | 10-13 | PlayerConfig = `teleport_inkshot/build/camera-input/before` 10-16 (same size). |
| `…Config.CameraConfig` | `lobby_camera/code/new/` | 10-18 | Pushed (lobby_camera CHANGES "code/new = pushed"). |
| `…Config.SecurityConfig` | `settings_inkshot/build/rebind/after/SecurityConfig.lua` | 10-15 | Only `Validation.Weapons` read. |
| `ReplicatedStorage.Shared.Weapons.Arsenal` | `admin_dashboard/build/agents/weapons/pull/Arsenal.lua` | 10-14 | md5 3f7662cd (has passives + TopUp). NOTE: `loadout_select/build/pull/Arsenal.lua` (10-17) is the *InventoryService* Arsenal (loadout validation/ownership), not this module. |
| `…Weapons.WeaponTuning` | `admin_dashboard/build/agents/weapons/pull/WeaponTuning.lua` | 10-14 | = `weapons_redesign/code/new` (6571 B). |
| `…Weapons.WeaponClient`, `…Weapons.Zoom` | `settings_inkshot/build/zoom/after/` | 10-15 | AimFovScale changes. |
| `…Weapons.ShotMath / Spread / Ballistics / ShooterRules / ChargerRules / AutoFire / Archetypes.{Shooter,Charger,Blaster}` | `weapons_redesign/code/mirror/` | 10-13 | ShooterRules / AutoFire also in admin pull 10-14 (same size). |
| `StarterPlayer…Controllers.WeaponController` | `settings_inkshot/build/zoom/after/…WeaponController.lua` | 10-15 16:24 | Newest; no later edit recorded in any CHANGES.md. Base = `gameplay_new_live/melee/live_after` 10-14 (melee). |
| `…WeaponController.AimSettings` | `settings_inkshot/build/zoom/after/` | 10-15 | |
| `…WeaponController.ArsenalPredictor` | `admin_dashboard/build/agents/weapons/after/ArsenalPredictor.lua` | 10-14 | Admin InfInk added. |
| `…WeaponController.InkPredictor` | `admin_dashboard/build/agents/weapons/pull/InkPredictor.lua` | 10-14 | Unchanged since 10-08. |
| `…WeaponController.TriggerGate / AutoReload / InspectGate` | `gameplay_new/code_map/src/` | 10-14 | Same sizes as mirror 10-13. |
| `…CameraController` (+`.CameraEffects`, `.FirstPerson`) | `lobby_camera/code/new` (CameraController), `lobby_camera/code/mirror` (children) | 10-18 | |
| `…CameraController.AimSolver` | `admin_dashboard/build/agents/movement/after/Client.CameraController.AimSolver.lua` | 10-14 | |
| `…CharacterVisualController` (+`.ViewGun`) | `lobby_camera/code/mirror/` | 10-18 | |
| `ReplicatedStorage.Shared.Characters.PuppetAnimator` | `lobby_camera/code/new/` | 10-18 | |
| `ServerScriptService.Server.Services.WeaponService` | `gameplay_new_live/melee/live_after/WeaponService.lua` | 10-14 19:16 | Newest (104489 B; md5 3a242282). No later copy in equip_frame_v2 / loadout_select / gameplay_hud_new. |
| `…WeaponService.FireValidator` | `admin_dashboard/build/agents/weapons/pull/FireValidator.lua` | 10-14 | = `live_fix_shots/after` 10-12. |
| `…WeaponService.Archetypes.{Shooter,Charger}` | `weapons_redesign/code/mirror/` | 10-13 | |
| `…Services.ProjectileService` (+`.Simulator`, `.HitHistory`) | `admin_dashboard/build/agents/weapons/pull/` (`proj/` for children) | 10-14 | md5 = mirror 10-13. |
| `…Services.BombService` | `gameplay_hud_new/build/server/after/BombService.lua` | 10-16 | Grenade cooldown. |
| `StarterPlayer…Client.Rendering.ProjectileRenderer` (+`.ShotVfx`) | `weapons_redesign/code/mirror/` | 10-13 | Includes the 10-11 near-fade and muzzle-shot pushes (checksums in trail_near_fade / muzzle_vfx CHANGES). |
| `StarterPlayer…Controllers.FXController` | `gameplay_new_live/slide/after/FXController.lua` | 10-14 | md5 of its base = mirror 10-13. |
| `ReplicatedStorage.Shared.Networking.Remotes` | `gameplay_hud_new/build/input/pull/` | 10-16 | Rate limits. |

Docs read: `bullet_drop`, `aim_zoom`, `arsenal`, `live_fix_shots`, `muzzle_vfx`, `muzzle_barrel_check/NOTES.md`,
`trail_near_fade`, `weapons_redesign/effects`, `fire_after_death`, `no_idle_reload`, `ammo_refill` (head),
`gameplay_new_live/{melee,slide}`, `settings_inkshot/build/zoom`, `gameplay_hud_new/build/server`, `tester_build/audit/DIGEST.md`
(WEAPONS section), memory `muzzle-shot`, `crosshair-redesign-plan`, `grenade-limit`, `gun-zoom-ads`.

---

### 3.1 Shared framework numbers (`WeaponConfig.Framework`, src: admin_dashboard/build/agents/weapons/pull/WeaponConfig.lua, 10-14, L71-189)

| Group | Values |
|---|---|
| Simulation | `SimulationStep` 1/60 s (server + client + bots, same integrator), `MaxStepsPerFrame` 12, `KillPlaneY` -13.6, `ActorBroadphase` 12 |
| Aim | `AimPointDistance` 280 (crosshair ray), `MinConvergeDistance` 8 (closer/behind aim points fire along the camera ray), `ChestHeightKid` **4.2**, `ChestHeightSquid` 1.6 |
| Gameplay muzzle | from the chest in the aim frame: `MuzzleRight` **1.0**, `MuzzleUp` 0, `MuzzleForward` **2.0**; `MuzzleFallbackForward` 1.2 (chest + aim×1.2 when chest→muzzle is blocked). "Visual muzzles … are cosmetic only." |
| BallisticSolve | MinDistance 6, MaxPitch 1.2 rad, Tolerance 1, MaxCorrection 0.35 rad, Iterations 8 (does nothing inside Range since straight shots) |
| Spread | `SpreadVerticalScale` 0.55 (cone is an ellipse) |
| Feel (client) | `MaxShotsPerFrame` 3, `FiringLinger` **0.35 s** (firing move speed lingers), `FireFacingTime` 0.5 s, `EmptyClickInterval` 0.45, `LowInkThreshold` 18 |
| Paint | `ImpactNormalOffset` 0.56, `TrailProbeDistance` 16 |
| Remote shots | `RemoteShotMaxCatchUp` 0.1 s, `RemoteShotMaxDistance` 600 studs |
| Validation | IntervalTolerance 0.015, BurstShots 3, BurstSeconds 1, MaxFutureSkew 0.25, InterpolationDelay 0.05, **MuzzleSlack 2**, MuzzleHistoryWindow 0.15, OriginLeadSlack 0.1, OriginLeadMax 0.35, OriginLeadMaxDistance 36, OriginLeadVelocitySpan 0.1, HistoryDuration 1.0 |
| Aim relay | SendInterval 0.05 (20 Hz), MinDelta 0.01 rad, KeepAlive 0.5, StaleAfter 1.0, MaxEntriesPerSnapshot 120 |
| HitZones | HeadMin 4.6, LimbMax 2.4 (above feet), Head ×1.75 / Body ×1 / Limb ×0.8, LineReach 4 |
| Slots | **SwitchTime 0.3 s**, Defaults Primary InkAK / Secondary InkPistol / Utility InkGrenade, DefaultSkin "Default", ReturnAfterThrow true |
| Magazine | AutoReloadDelay 0.2 s, TimingSlack 0.03 |
| SemiAuto | PressSlack 0.25 |
| Zoom | MinChangeInterval 0.1 s, FacingTime 0.15 s |

Other numbers the guns use: `PlayerConfig.Ink` Max **100**, RefillSubmerged 42/s, RefillKid 9/s after RefillKidDelay 0.9 s,
RefillSquidExposed 4.5/s; `Movement.Run.TopSpeed` **24**, `Movement.FireBuffer` 0.16, `EmergeDelay` 0.07;
`Health.Max` 200 (src: weapons_redesign/code/mirror/…PlayerConfig.lua, 10-13). `NetworkConfig`: MaxClientTimeSkew 1.0,
**MaxLagCompensation 0.3**, **MaxMuzzleOffset 6.32**, MaxSequenceJump 1000 (src: mirror …NetworkConfig.lua, 10-13).
`SecurityConfig.Validation.Weapons`: TimingSlack 0.2, RewindSlack 0.1, MuzzleLead 0.25 (src: settings_inkshot/build/rebind/after/SecurityConfig.lua L337-353, 10-15).

ADS FOV arithmetic used below (inferred, from `CameraController:GetZoomLookScale` L950 and `FirstPerson.fov`): vertical FOV =
2·atan(tan(h/2)/(16/9)) + kick×0.8. Default FieldOfView setting 82° h → **52.1° v** in third person (aim_zoom measured 52.1);
first person adds `FovExtra` 38 → 120° h → **88.5° v** (muzzle_barrel_check measured 88.5). Magnification = tan(base/2)/tan(zoomed/2);
zoomed look scale = 1/magnification (LookMatch 1) × AimSensitivity.

---

### 3.2 One table per gun

#### 2.1 Ink AK (`InkAK`) — src WeaponConfig L198-243
| Field | Value |
|---|---|
| Class / slot / reticle | Archetype `Shooter`, Slot **Primary**, Reticle "Shooter", Sound = archetype default (ShootShooter), Special TidalSlam 190 pts |
| Fire mode | full auto (cooldown accumulator, Shooter archetype) |
| Fire interval / RPM | 0.1 s → **600 RPM** |
| Burst / pellets | none / 1 round |
| Spread | Ground 5.5°, Air 11° (full bloom); FirstShotScale 0.45 → fresh shot **2.48°**; BloomPerShot 0.3 (full at the 5th shot, inferred); BloomRecoveryTime 0.28 s (recovers after a gap > 1 interval) |
| Ink / magazine | InkCost 0.95 (unused: magazine pays); Magazine Size **30**, ReloadTime **1.6 s**, InkPerRound 1 → full reload 30 ink |
| Recharge (TopUp) | 0.5 s after the last shot, +1 round every 1.6/30 = 0.053 s (≈19 rounds/s), 1 ink each (server only) |
| Damage | 34 body / 60 head / 27 limb, no falloff; 6 body (0.5 s) or 4 heads |
| Range | `Range` 64 (solve window, bots, aim assist) |
| Projectile | Speed **160** studs/s, StraightTime 0.4 (=64 studs straight), then Gravity 100 + Drag 0.5/s, Lifetime 0.8 (sky shot ends ~124), Radius 0.6, BallisticSolve true; level shot lands **109** studs from the feet (bullet_drop) |
| Paint | ImpactRadius 3.4 (jitter 0.85-1.15, stretch 0.7), TrailRadius 1.76, TrailEvery 4.2, TrailFirst 10 (~21 drips per level shot) |
| ADS zoom | FovKick **-18**, Boom -7, SpreadScale 0.4 (2.48→0.99° fresh, 5.5→2.2 full), InTime 0.2, MoveSpeed 15. TP 52.1→37.7° v (×1.43, look 0.698 measured); FP 88.5→74.1° (×1.29, inferred) |
| Move speed | MoveSpeedFiring **18.4** (run 24); zoomed 15 |
| Equip | SwitchTime 0.3 s |
| Camera recoil | `Recoil = 0` (no AddRecoil) |
| Muzzle tip (grip space) | (-0.367, 0.437, -2.048); Grip.Muzzle 0.375 off; model 2.7 studs long |
| Passives | QuickMag (Reload ×0.85 → 1.36 s), SteadyGrip (BloomPerShot ×0.75), DeepMag (Size +6 → 36) |

#### 2.2 Ink Burst Rifle (`InkBurstRifle`) — src WeaponConfig L512-561
| Field | Value |
|---|---|
| Class / slot / reticle | `Shooter` + `Burst`, **Primary**, Reticle "Shooter", Sound "BurstRifle", Special TidalSlam 185 |
| Fire mode | 3-round burst; a started burst finishes after release; a cut burst (no ammo/unusable) waits a full FireInterval |
| Interval | ShotInterval **0.07** inside a burst, FireInterval **0.3** after its last round → cycle 0.44 s / 3 rounds (≈409 rounds/min effective, 857 RPM inside a burst; inferred) |
| Spread | Ground 3.2, Air 8, FirstShotScale 0.5, BloomPerShot 0.2, Recovery 0.28 |
| Magazine | Size **24** (8 bursts), ReloadTime 1.8, InkPerRound 1.25 → 30 ink; TopUp every 0.075 s |
| Damage | 40 body / 70 head / 32 limb; 5 body hits (0.51 s); a 3-head burst splats in 0.14 s (DIGEST WEAPONS-5) |
| Range / projectile | Range 77; Speed **184**, StraightTime 0.42, Gravity 100, Drag 0.5, Lifetime 0.74 (sky ~135), Radius 0.6, BallisticSolve; level lands **128** |
| Paint | Impact 3.2, Trail 1.6, Every 4.6, First 10 |
| ADS zoom | FovKick **-26**, Boom -8, SpreadScale 0.35 (1.6→0.56°), InTime 0.22, MoveSpeed 14. TP 31.3° (×1.75); FP 67.7° (×1.45, inferred) |
| Move | MoveSpeedFiring 18; zoomed 14 |
| Recoil | 0 |
| Tip | (-0.31, 0.397, -1.8); Grip.Muzzle 0.314 off; 2.5 studs |
| Passives | SnapBurst (FireInterval ×0.9 → 0.27), TightGroup (Spread ×0.75), QuickScope (Zoom.InTime ×0.6 → 0.13) |
| Note | Each burst round is its own `RequestWeaponFire` + `LocalShot` + muzzle hint; burst index is NOT in ShotSpec (Shooter state `BurstCount`, client L94-149) |

#### 2.3 Ink Shotgun (`InkShotgun`) — src WeaponConfig L451-504
| Field | Value |
|---|---|
| Class / slot / reticle | `Shooter` + `Pellets`, **Primary**, Reticle "Blaster", Sound "Shotgun", Special InkTempest 180 |
| Fire mode | pump: 1 request → 8 pellets (first along the shot, 7 seeded from Seed+40503 inside the cone) |
| Interval | FireInterval **0.6** → 100 pumps/min |
| Pellets / spread | Count **8**, Cone **7°**, VerticalScale 0.7; aim error Ground 1° / Air 3°, no bloom |
| Magazine | Size **6**, ReloadTime 2.2, InkPerRound 5 → 30 ink; TopUp every 0.367 s |
| Damage | 16 body / 24 head (Zones Head ×1.5) / 13 limb per pellet; Falloff Start 13 → End 36 to MinScale 0.4 (by distance flown); max 128 body per pump → 2 pumps (0.6 s) |
| Range / projectile | Range 36; Speed **165**, StraightTime 0.22 (36.3 straight), Gravity 100, Drag 2.2, Lifetime 0.31 (fades ~52 studs mid-air), Radius 0.5, BallisticSolve false |
| Paint | Impact 2.6 (stretch 0.6), Trail 1.3, Every 7, First 8 |
| ADS zoom | FovKick -10, Boom -5, SpreadScale 0.5, **PelletScale 0.7** (7→4.9°), InTime 0.15, MoveSpeed 17. TP 44.1° (×1.21); FP 80.5° (×1.15, inferred). Remote copies get the zoom via `ShotFired.Charge` |
| Move | MoveSpeedFiring 17.6; zoomed 17 |
| Recoil | **0.014** (camera kick ≈0.74° peak, inferred §5.6) |
| Tip | (-0.335, 0.51, -1.892); 0.336 off; 2.5 studs |
| Passives | Choke (Cone ×0.85 → 6°), SlugReach (Falloff.Start +4 → 17), FastPump (Reload ×0.85 → 1.87) |

#### 2.4 Ink Sniper (`InkSniper`) — src WeaponConfig L386-443; rules ChargerRules
| Field | Value |
|---|---|
| Class / slot / reticle | Archetype `Charger`, **Primary**, Reticle "Charger", Special InkTempest 180 |
| Fire mode | hold to charge, **hitscan on release** (one RequestWeaponFire with `Charge`) |
| Charge | ChargeTime **0.55 s**; S-curve: c = 1.25·t below TapPortion 0.2 (c 0.25 at 0.11 s), then linear to 1; MinCharge 0.12; FullChargeThreshold 0.999; a full charge holds forever; "ChargerFull" cue at c≥1 |
| Interval | FireInterval (bolt) **0.35** → 0.35 + 0.55 = 0.9 s per full shot (≈67/min) |
| Spread | none (beam); HitRadius 2.08 from the capsule axis |
| Magazine | Size **5**, ReloadTime 2.4, InkPerRound 6 → 30 ink; TopUp every 0.48 s. InkCost 18 × max(0.12, c) only without a magazine |
| Damage | full 120 body / **210 head** (one-shot) / 96 limb; partial lerp(30, 75, c) body (never a one-shot) |
| Range | lerp(RangeMin 56, RangeMax **138**, c) |
| Paint | line splats every 4.8 (r 2.2×(0.8+0.4c), stretch 1.2, probe 14), end splat 4.8×(0.6+0.4c) |
| Charge camera | FovKickPerCharge -6·c, FovKickFull -14, BoomPerCharge -2.4·c |
| ADS zoom | FovKick **-40**, Boom -9, SpreadScale 1, InTime 0.25, MoveSpeed 11; zoom + charge = the deeper (`Zoom.Combine` = min). TP 20.1° (×2.76, "~2.8x scope"); FP 56.5° (**only ×1.81**, inferred) |
| Move | charging lerp(16.8, **7.2**, min(1, 3c)); after a shot MoveSpeedFiring 7.2 while `IsFiringRecently`; zoomed 11 |
| Recoil | Recoil 0.005 (≈0.26° peak). `RecoilPerCharge` 0.013 exists but is applied only in the lobby Showroom TestFire, NOT in a match (WeaponController.handleShot reads only `Definition.Recoil`) |
| Laser / telegraph | LaserWidth 0.08→0.2, BeamWidth 0.35; TelegraphInterval 0.5, TelegraphTtl 1.2 (remote laser via ShotFired "ChargeBegin/Hold/End") |
| Tip | (-0.476, 0.463, -2.61); 0.477 off; 3.4 studs |
| Passives | HairTrigger (ChargeTime ×0.9 → 0.5), FastScope (Zoom.InTime ×0.6 → 0.15), BoltOil (Reload ×0.85 → 2.04) |
| Server | charge clock from BeginPrimary (`ChargeTolerance` 0.05); claimed charge capped (Weapon.Charge); `ProjectileService:Hitscan` from the validated origin, lag-compensated (server Charger L122-160) |

#### 2.5 Ink RPG (`InkRPG`) — src WeaponConfig L570-630
| Field | Value |
|---|---|
| Class / slot / reticle | `Blaster` + `Blaster.Rocket`, Slot **Utility**, Reticle "Blaster", Sound "Rocket", Special InkTempest 200 |
| Fire mode | AutoFire at FireInterval 1.4 but **1-round magazine**: real cycle ≈ AutoReloadDelay 0.2 + ReloadTime 2.0 = 2.2 s (inferred) |
| Spread | Ground 0.6°, Air 2.5°, no bloom |
| Magazine | Size **1**, ReloadTime **2.0**, InkPerRound 25 (TopUp never runs: it needs Ammo ≥ 1) |
| Damage | direct **150** (rockets ignore zones) + splash (DirectSplash) lerp(90, 25, d/10) in SplashRadius 10 with LOS, centre +2.8 → any direct hit splats |
| Range / projectile | Range 98; Speed **82**, straight forever (Gravity 0, Drag 0), Lifetime 1.2 (bursts mid-air ~98-100), Radius 1.2, no solve |
| Paint | Impact 8; BurstPaintRadius 11; ExplosionFxRadius 12 (fireball; FXController ROCKET_SHAKE 0.75) |
| ADS zoom | FovKick -16, Boom -6, SpreadScale 0.3, InTime 0.25, MoveSpeed 10. TP 39.3° (×1.37); FP 75.7° (×1.25, inferred) |
| Move | MoveSpeedFiring **12**; zoomed 10 |
| Recoil | **0.03** (≈1.58° peak, inferred) |
| Tip | (-0.361, 0.582, -2.302); 0.382 off; 3.3 studs |
| Passives | BigBang (SplashRadius ×1.12), HotLoader (Reload ×0.85 → 1.7), LongFlight (Lifetime ×1.2, Range ×1.2 → 118) |
| Visuals | renderer kind "Rocket" (pooled body + fins + flame/smoke + ink trail), `PlayExplosion` + "RocketBoom" |

#### 2.6 Ink Pistol (`InkPistol`) — src WeaponConfig L253-299
| Field | Value |
|---|---|
| Class / slot / reticle | `Shooter` + `SemiAuto`, Slot **Secondary**, Reticle "Shooter", Sound "Pistol", Special InkTempest 170 |
| Fire mode | one shot per press; a press during the cooldown waits in FireBuffer 0.16; client sends BeginPrimary/EndPrimary; server arms one shot per press (window FireBuffer + PressSlack 0.25 = 0.41 s, Weapon.SemiAuto) |
| Interval | FireInterval **0.15** → max 400 RPM |
| Spread | Ground 2, Air 6, FirstShotScale 0.5, BloomPerShot 0.35, Recovery 0.3 |
| Magazine | Size **12**, ReloadTime 1.1, InkPerRound 1.5 → 18 ink; TopUp every 0.092 s |
| Damage | 32 body / 56 head / 26 limb; 7 body or 4 heads |
| Range / projectile | Range 59; Speed **154**, StraightTime 0.38, Gravity 100, Drag 0.5, Lifetime 0.75 (sky ~112), Radius 0.6, BallisticSolve; level lands **100** |
| Paint | Impact 3.4, Trail 1.6, Every 5, First 10 |
| ADS zoom | FovKick -14, Boom -6, SpreadScale 0.5, InTime 0.15, MoveSpeed 17. TP 40.9° (×1.31); FP 77.3° (×1.22, inferred) |
| Move | MoveSpeedFiring **21.6** (fastest); zoomed 17 |
| Equip | SwitchTime 0.3; **Quick Draw** passive ×0.5 → 0.15 s (the only per-weapon `SwitchTime`) |
| Recoil | 0 |
| Tip | (-0.256, 0.56, -1.569); 0.262 off; 1.9 studs |
| Passives | QuickDraw (SwitchTime ×0.5), ExtendedClip (Size +4 → 16), SteadyAim (Spread ×0.7) |

#### 2.7 Ink Grenade (`InkGrenade`, sub weapon) — src gameplay_hud_new/build/server/after/SubWeaponConfig.lua L20-135 (10-16)
| Field | Value |
|---|---|
| Class / slot | Kind "Bomb", Slot **Utility** (the throwable slot equips no WeaponClient; SubSpecialController throws it, BombService validates). Hold G to aim (arc preview), release throws (DIGEST ABIL). ReturnAfterThrow → back to the previous slot |
| Cost / limits | InkCost **50** (half the tank, paid on release, needs ≥ 50); **GrenadeCooldown 10 s** after every accepted throw in a live match (players + bots; record attr `GrenadeLockedUntil`; early throw → "Cooldown"); Validation.MinThrowInterval 0.25; MaxActivePerOwner 4 |
| Throw | SpawnHeight **5.4** above the feet; Speed **72**; PitchOffset 0.28 rad; Min/MaxPitch -0.3 / 1.1 rad; UpBoost 6; InheritVelocity 0.4 (clamped MaxInheritSpeed 60); level first contact ~48.5 studs, longest ~65 |
| Flight | Gravity 96; Bounce Restitution 1.35, FloorDamping 0.45, WallDamping 0.6, FloorNormalY 0.6; Fuse **0.95 s** from the first floor contact |
| Blast | Radius 12 (to feet + 2.8), FullDamageRadius 2, Damage 140 → 40 (k²), LosHeight 1.2 |
| Paint | Radius 10.8 + 5 satellites (2.8-4.8) |
| Camera | Shake 0.6, RumbleRange 56 |
| Visual | Model "InkGrenade", Diameter 1.6, ArcBeadEvery 2 steps, ArcMaxBeads 50, ArcBeadSize 0.35, Telegraph beeps 0.3→0.1 s (cosmetic; BombBeep never played, DIGEST WEAPONS-11), Swell ×1.35, DangerRing |
| Server origin check | MaxOriginOffset 6 studs vs history (+0.15 s window) + the same origin lead (0.1 s slack, max 0.35 s, 36 studs) |
| Zoom / recoil / anim | no Zoom block; no recoil; puppet "ThrowWindup" / "Throw" / "ThrowCancel" actions |
| Passives | LongThrow (Throw.Speed ×1.12 → 81), ShortFuse (Fuse ×0.75 → 0.71), BigSplash (Blast.Radius ×1.1 → 13.2) |
| Bots | MinRange 24, MaxRange 80, MinInk 58 |

#### 2.8 Quick Melee (`Melee`) — src gameplay_new_live/melee/new/MeleeConfig.lua L42-84 (10-14)
| Field | Value |
|---|---|
| Input / slot | F / pad R3 / touch MELEE (InputController.MeleePressed) → `WeaponController.tryMelee` (L1159); not a slot, works with any gun in kid form |
| Damage / reach | **70** (3 hits from 200), Range **2.6** studs chest → hurtbox surface, HalfAngle **60°**, MaxTargets 1, walls block |
| Timing | WindUp **0.25 s** (press → hit), Cooldown **0.9 s** (start → start), no ink; Motion Strike 0.07 / Hold 0.08 / Recover 0.28 (MeleeMotion Duration 0.68 s), HoldsTrigger **0.4 s** (no shot) |
| Server slack | RangeSlack 0.75 studs, AngleSlack 15°, CooldownSlack 0.05 s; victims rewound by the shots' view delay; attacker chest carried along velocity (origin lead) |
| Wire | `RequestMelee { Seq, ClientTime, Direction }` (rate burst 3, 2/s); record attr `MeleeAt` (others play the swing) |
| Aim | chest = ShotMath.GetChest(feet), direction = `CameraController:GetAimRay().Direction` (L1099-1105) |
| VFX / SFX | SplatSize 1.1, Globs 5, GlobScale 0.55, MissGlobs 3, WallReach 0.6; RollerFlick / InkHitBody / InkHitWall, Volume 0.8 |
| FP | the view gun moves through `Kid.InspectView` (melee CHANGES); camera unchanged |
| Rollback | MeleeConfig attribute `Enabled = false` |

---

### 3.3 `ReplicatedStorage.Shared.Weapons.Arsenal` + `WeaponTuning` (runtime effect)

**Arsenal** (src: admin_dashboard/build/agents/weapons/pull/Arsenal.lua, 10-14). Pure; WeaponService runs it authoritatively,
WeaponController predicts with it (ArsenalPredictor).
- `slotState` L92: each slot's Magazine / FireInterval / SwitchTime come from `WeaponTuning.resolve(itemId, passives)`.
- `Switch` L174: ready at max(time + slot.SwitchTime (0.3), lastShot + FireInterval); cancels a reload; each slot keeps its Ammo.
- `IsReady` L197 ("Switching" / "Reloading"), `CheckFire` L207 (+ "NoAmmo"), `Fire` L221 (consumes 1 round; returns
  AutoReloadAt = shot + 0.2 when emptied).
- `StartReload` L253 / `CompleteReload` L283: ends at start + ReloadTime, adds min(missing, ink / InkPerRound).
- `TopUp` L314 (`TopUpDelay` **0.5 s**, L90): the gun in hand, fired since it came into hand, gets +1 round every
  ReloadTime/Size from 0.5 s after its last shot, paid InkPerRound; no reload state; a shot stops it; skipped while reloading,
  switching, empty (auto reload owns that) or full. Server only (WeaponService.stepReloads L1933-1972, paid with
  `CharacterService:AddInk(id, -cost)` so the tank's kid-refill delay is not reset). **ArsenalPredictor has no TopUp**:
  the client adopts the server's Ammo only once "settled" (RTT + SETTLE_MARGIN 0.35 s without an own action)
  (src: admin after/ArsenalPredictor.lua L42, L156, L194; DIGEST WEAPONS-9). The WeaponController header (L43-48) still says
  a part-used magazine never refills — stale.
- `Refill` L133: every (re)spawn: full magazines, slot 1 active.

**WeaponTuning** (src: admin pull WeaponTuning.lua, 10-14) + PassiveConfig (weapons_redesign/code/new, 10-13).
- `resolve` L117: deep-copies the WeaponConfig / SubWeaponConfig entry and applies each passive's Mods (`Op "*"|"+"`, dotted
  Path; `SwitchTime` defaults to 0.3); memoised + frozen. `Enabled()` = module attribute `Enabled` else
  `PassiveConfig.EffectsEnabled` (true).
- Unlocks at 10 / 50 / 150 kills with that weapon; `Slots` = 2 equipped per weapon; bots never get passives.
- Server: `passivesFor` (WeaponService L953) at every equip → record `Passives` + combatant attribute `Passives_<Slot>`
  (comma list); `activate` (L921) runs the gun from the derived definition, so FireInterval / spread / pellets / charge / zoom /
  falloff / range / splash validation follow it. Changes apply on the next spawn.
- Client: `syncArsenal` (WeaponController L1393) reads `Passives_<Slot>` → `ArsenalPredictor:SyncSlots`; `equip` (L850) builds
  the weapon from `WeaponTuning.resolve` (and `AdminTuning.applyFireRate`) and rebuilds when the key changes.
- Paths changed by passives that matter to FP/anim: `Zoom.InTime` (QuickScope / FastScope ×0.6), `Charger.ChargeTime`
  (×0.9), `Magazine.ReloadTime` (×0.85 on 5 guns), `SwitchTime` (pistol ×0.5), `FireInterval` (burst ×0.9). **Any FP animation
  timing must read the derived definition (`weapon.Definition` / `Arsenal.GetSlot(state).Magazine` / `slot.SwitchTime`), not
  raw WeaponConfig.**

---

### 3.4 Client fire path

#### 4.1 `StarterPlayer…Client.Controllers.WeaponController` (src: settings_inkshot/build/zoom/after, 10-15; 2252 lines)
Bound with `RunService:BindToRenderStep("InkwaveWeapon", Camera + 2, update)` (L2094) — after the camera (and after the view
gun is placed on `CameraController.Rendered`).

`update(dt)` L1554, per frame in this order: `syncArsenal` (L1393) → `stepArsenal` (L1413: predicted reload completion,
pending auto reload, `AutoReload.ShouldStart`) → `equip(activeWeaponId())` (L850) → `TriggerGate.Step` → `stepInspect` →
`stepMelee` (L1191) → `syncZoom` (L1514: `weapon:SetZoom(IsDown("Zoom"))`, unlatch when it can't) → `syncTrigger` (L1496:
Fire down AND Gameplay context AND TriggerGate open AND `now >= melee.HoldUntil` → `BeginPrimary/EndPrimary`) →
`sendActions` (presses + zoom changes go out BEFORE the frame's shots) → `weapon:Predict(dt)` → `handleShot` per shot →
`sendActions` again → dodge requests → `MovementController:SetWeaponMoveSpeed(weapon:GetMoveSpeed())` (L1584) +
`SetWeaponBusy` + zoomed `SetFireFacing(0.15)` → `applyPresentation` (L765) → `sendAim` (L1527, AimUpdate ≤ 20 Hz).

Input edges (Init L1988-2087): `FirePressed` → `TriggerGate.Press` → `BeginPrimary` (+ cancel inspect); `FireReleased` →
`EndPrimary`; `SlotPressed` → `selectSlot` (L1358); `SlotCyclePressed` → `cycleSlot`; `ReloadPressed` → `startReload`
(L1337); `InspectPressed`, `ZoomPressed`, `MeleePressed` → `tryMelee`; `SubWeaponPressed` / `SpecialPressed` / `MapPressed` /
`FormChanged` / `CharacterRemoving` cancel inspect; `CharacterAdded` → ink reset, `arsenal:Respawn()`.

**Aim solution** `getAimSolution` L443-461 (the shot origin):
```
chest   = ShotMath.GetChest(ShotMath.GetFeet(root.Position))          -- feet + 4.2 (kid; never squid here)
forward = CameraController:GetAimRay().Direction.Unit                 -- rendered camera incl. recoil + shake
aimPoint= CameraController:GetAimPoint(280)                           -- world hit / magnetized onto a hostile
muzzle  = ShotMath.GetMuzzle(chest, forward)                          -- chest + flatRight*1 + up*0 + aim*2
origin  = muzzle, or ShotMath.GetFallbackOrigin(chest, forward) (= chest + aim*1.2) when chest->muzzle is blocked
Direction = ShotMath.Converge(origin, aimPoint, forward)              -- origin -> aimPoint; camera forward if < 8 studs or behind
```
This is the "chest 4.2 + right 1 + forward 2" of the 2026-10-11 notes (trail_near_fade, muzzle_vfx CHANGES; WeaponConfig L79-88;
ShotMath L62-95). The origin is **root-based only — never the camera, the eye or the view gun** (WeaponController header L24
"never visual rig parts"). `WeaponClient:GetAimSolution` (L655) then applies `Ballistics.CorrectDirection` for BallisticSolve guns
(no change inside Range since straight shots).

**Aim ray** (CameraController L796-831, lobby_camera/code/new 10-18; AimSolver L81-88 / L165): ray from the rendered camera
CFrame; its start is slid along the view to be level with feet + `StartHeight` **5.2** (`along = max(0, (feet+5.2 − cam)·fwd)`),
so geometry between the camera and the body never blocks it. `GetAimPoint` raycasts 280 studs; if a hostile capsule is under the
crosshair first, the point moves onto its axis at the crosshair height (clamped feet+0.8 … head−0.48).

`handleShot(current, shot)` L1464-1494 — **the one place every local shot passes** (one call per round of a burst, one per pump,
one per sniper release):
1. `send("RequestWeaponFire", current:BuildServerRequest(shot))` — payload `{ Seq, WeaponId, Origin, Direction (pre-spread),
   ClientTime (server clock, Workspace:GetServerTimeNow), Charge?, Variant? }` (WeaponClient L310).
2. `arsenal:NoteShot(ClientTime)` → pending auto reload when emptied.
3. `current:RenderShot(shot)` → archetype renders (Shooter: one `renderer:Spawn("Shot", shot.Origin, pellet*Speed, {Predicted
   = true, HitTargets, OnImpact})` per pellet after `GetFinalDirection` = seeded spread; Charger: `PlayBeam(shot.Origin, end)`;
   Blaster: Rounds.RenderPredicted "Rocket").
4. Charger: `predictChargerPaint`.
5. `WeaponController.LocalShot:Fire(shot)` (FXController: sound + muzzle hint).
6. `CharacterVisualController:PlayAction(id, "Fire")` (+ "Flick" for rollers).
7. `MovementController:SetFireFacing(0.5)`.
8. `if Definition.Recoil > 0 then CameraController:AddRecoil(Recoil)`.

Other events already exposed: `WeaponChanged(id?)`, `SlotChanged(slot, item?)`, `AmmoChanged(ammo, size)`,
`ReloadChanged(reloading, endsAt?)` (all from `announce` L1304-1335, which also calls `CharacterVisualController:SetHeldWeapon`),
`EmptyClicked`, `LocalImpact(impact)`, `InspectChanged(active)`, `MeleeChanged(true)`. Sounds: "ReloadStart" (startReload L1352),
"ReloadEnd" (stepArsenal L1434), "WeaponSwitch" (selectSlot L1375); reload pitch clamp(1.5/ReloadTime, 0.8, 1.25) (L1295).
`applyPresentation` L765-836: per-frame camera effects (`GetCameraEffects(aimFovScale)` → `SetFovKick("Weapon")`,
`SetBoomModifier("Weapon")`), zoom look scale (`GetZoomLookScale(ScaleKick(FovKick, aimFovScale))` × AimSensitivity →
`SetLookScale("Zoom")`), `IsAimHeld` edge → puppet "AimStart" / "AimEnd" (+ Roller "Roll", Splatling "Spin"), weapon sound loop
(Charger "ChargerCharge" pitch 1+0.3c, vol 0.55).

DevBridge (Studio): State, SetLatency, ResetStats, Trigger, Move, Jump, Slot, Cycle, Reload, Arsenal, Zoom, Inspect, Melee,
PredictInk, ShotProbe, Ping.

**Register limit:** the main chunk is at Luau's 200-register limit — one spare top-level local left; AimSettings is required
inside `applyPresentation` for that reason (L774; settings_inkshot/build/zoom/CHANGES.md L60-63).

#### 4.2 `ReplicatedStorage.Shared.Weapons.WeaponClient` (src settings_inkshot/build/zoom/after, 10-15)
Framework per equipped weapon. `BeginPrimary` L245 (queues action, `_pressTime`), `EndPrimary` L257, `CanFire` L277,
`Predict` L301 (archetype `Step`), `BuildServerRequest` L310, `GetReticleState` L346 `{Kind, Spread, Charge, CanFire, LowInk,
TargetHostile, Zoom}`, `GetMoveSpeed` L374 (archetype hook, else `MoveSpeedFiring` while `now < _firingUntil`; zoomed →
`Zoom.MoveSpeed` = min(zoom, firing)), `IsAimHeld` L427 (zoomed or archetype hold), `GetCameraEffects` L441, `CanZoom` L468,
`SetZoom` L486 (BeginZoom/EndZoom actions ≥ 0.1 s apart), `IsTriggerActive` L551 (held or a press within FireBuffer 0.16),
`CanUseWeapon` L597 (combatant, controls, CharacterState.CanFire, `IsWeaponReady` (switch/reload), `MovementController:CanFire`),
`MarkFiring` L620 (`_firingUntil = now + 0.35`; Shooter calls it every frame the trigger is active), `TrySpendInk` L626
(magazine → `SpendRound`), `GetAimSolution` L655, `FireShot` L679 (Seq, `ShotMath.ShotSeed(id, seq)`, cone remembered),
`GetFinalDirection` L711 (`Spread.Deviate` with the seed: the server's spread exactly).

Archetypes (mirror 10-13): **Shooter** `step` L94-149 (accumulator; shotTime = max(now+cooldown, last+spacing); bloom, zoom
spread scale, `ShooterRules.BurstCount / SpacingAfter`, semi-auto breaks after one), `renderShot` L156. **Charger** `step`
L93-149 (charging, `ChargeAt`, `setLaser` L56 with provider = `Context.GetAimSolution()` origin/direction; release → `FireShot(...,
charge)`), hooks `GetMoveSpeed`, `GetCameraEffects`, `IsBusy`, `GetLoop`, `IsAimHeld`, `RenderShot` → `PlayBeam`. **Blaster**
`step` via `AutoFire.Step` (no GetMoveSpeed hook → MoveSpeedFiring via MarkFiring in AutoFire L65).

#### 4.3 Small children of WeaponController
| Module | Copy | Rule |
|---|---|---|
| `TriggerGate` | gameplay_new/code_map/src (10-14) | shut while not alive; opens when Fire is released while alive or on a physical press while alive (fire_after_death fix 10-08) |
| `AutoReload` | same | `ShouldStart` only for an EMPTY magazine, not reloading, not due, ≥ `RetryInterval` 0.5 s since last try |
| `InspectGate` | same | blockers Dead/Locked/Map/Menu/Movement/NoGun/Fire/Charge/Zoom/Switch/Reload/Grenade; Fire/Zoom snap it; RestartSpacing 0.5 |
| `InkPredictor` | admin pull (10-14) | serverInk − spends newer than (RTT + 0.05); history 2 s |
| `ArsenalPredictor` | admin after (10-14) | SETTLE_MARGIN 0.35 s; `SpendRound`, `NoteShot`, `Reconcile`, `KeepFull` (admin InfInk); no TopUp |
| `AimSettings` | settings_inkshot zoom after (10-15) | AimSensitivity 0.2-3 (×zoom look), AimFovScale 0-1 (×zoom FovKick, camera only), ToggleAim; attribute `AimSettingsEnabled=false` = rollback |

#### 4.4 Remote shots (others' shots on my screen)
`onShotFired` L1648 (also `ShotsFired` batches via ShotCodec): ignores my own; `module.RenderRemoteShot(renderer, definition,
shot, color, age ≤ 0.1)` from `shot.Origin` (= the server-validated gameplay origin) along the server's final Direction (Shooter
re-derives pellets from Seed); puppet actions from `GetRemoteActions` (Charger: AimStart/AimEnd/Fire) else "Fire".
`onAimSnapshots` L1690 → `CharacterVisualController:SetAim` (upper-body aim of others).

---

### 3.5 Server

#### 5.1 `ServerScriptService.Server.Services.WeaponService` (src gameplay_new_live/melee/live_after, 10-14; 2340 lines)
Constants (L250-260): `MAX_MUZZLE_DISTANCE = MaxMuzzleOffset 6.32 + MuzzleSlack 2 = **8.32 studs**`, `MUZZLE_RISE = MuzzleForward
+ max(MuzzleUp, 0) = 2`, `TIMING_SLACK = 0.03`. Schema `validateFire` L273: Origin vector3, Direction **unitVector**, ClientTime
≥ 0, Charge 0..1.

Latency helpers: `oneWayLatency` L419 = `Player:GetNetworkPing()/2` (never a client claim); `timingAllowance` L434 =
clamp(oneWay + 0.2, 0, 1.0); `rewindAllowance` L439 = clamp(oneWay + 0.1, 0, 0.3); `originLead` L445 = clamp(oneWay + 0.1, 0,
0.35) (bots 0); `anchored` L454 = ClientTime moved up to `now − allowance`.

`submitFire` L1479-1651 pipeline: schema (Weapon.Malformed) → combatant → Seq (Duplicate / SequenceJump; contiguous = predictable
seed) → equipped weapon id (NotEquipped) → `CheckClock` (|skew| ≤ 1.0, future ≤ 0.25) → ends inspect → ControlsLocked →
CharacterState.CanFire + root (CannotFire) → `anchored` → `Arsenal.CheckFire(timed.ClientTime, 0.03)` (Switching / Reloading /
NoAmmo, Low reports) → archetype `Validate` (semi-auto press, charge clock) → interval (behaviour hook: burst spacing) /
admin fire rate → `FireValidator.CheckRate` (FireRate Medium / FireBurst Low) → `clientTime = Anchor(ClientTime, rewindAllowance)`
→ **`validateOrigin`** → ink (magazine: `MarkInkUse`; else TryConsumeInk) → `CommitShot` → `Arsenal.Fire` + auto reload +
`publishArsenal` → seed → `ValidatedShot {Origin, Direction, ClientTime, SpawnTime = clientTime, ViewDelay, Seed, Grounded,
Zoom = Zoom.Factor(record.ZoomSince, ClientTime)}` → `behaviour.Resolve` → AimRelay:SetAim(direction) → `sendShotFired`
`{ShooterId, WeaponId, Origin, Direction = final, Seed, ServerTime = clientTime, Charge, Variant (validated only)}`
(relevance ≤ 600 studs, batched) → `ShotResolved`.

`validateOrigin` L1364-1412:
1. distance = min over the HitHistory chest (feet + 4.2) in [rewind − 0.15, now] and the current root chest.
2. If > 8.32: carry the newest chest along the server-observed velocity (0.1 s span) for `originLead` s, capped 36 studs
   (`FireValidator.LeadPoint`), accepted if within 8.32 and the carry line is not blocked.
3. Refuse if still > 8.32 (Weapon.Muzzle, Medium).
4. W1 height cap: `origin.Y ≤ top + 2 + 2 + |vy|×0.25` (top = highest chest in the window / carried chest).
5. LOS from the nearest history chest (or carried chest) to the origin; blocked → `GetFallbackOrigin(from, direction)`.

**What the server trusts:** Direction (only unit-length checked; spread is re-rolled from the seed, not checked against the relayed
aim — inferred from code: `direction = fire.Direction.Unit`, no AimRelay comparison); Origin (within the checks above);
ClientTime (bounded by measured latency); Charge (capped by the server's charge clock). Never trusted: spread, damage, hits,
ammo, ink.

Other: `GetMuzzlePosition` L1339 (server muzzle = same ShotMath; bots), `submitAction` L1679 (BeginZoom latency-anchored,
EndZoom, Begin/EndPrimary, inspect), `submitSwitch` L1820, `submitReload` L1877, `stepReloads` L1933 (reload completion,
**TopUp**), `onCharacterSpawned` L1296 (Refill), melee `SubmitMelee` L2068 → `WeaponService.Melee`.
Remote rate limits (Remotes, gameplay_hud_new pull 10-16; `c2s(payload, owner, burst, perSecond)`): RequestWeaponFire burst 30 /
40 per s; RequestWeaponAction 20 / 20; AimUpdate 10 / 25 (unreliable); RequestSwitchSlot 12 / 10; RequestReload 4 / 4;
RequestMelee 3 / 2; RequestThrowBomb 4 / 3.

#### 5.2 `WeaponService.FireValidator` (src admin pull, 10-14)
`CheckSequence` L82, `CheckClock` L95, `refilledBudget` L111 (capacity = interval×(1+3) + min(arrival gap, 1 s)), `CheckRate` L129
(spacing: ClientTime ≥ last + interval − 0.015 → else "FireRate"; budget < interval − 0.015 → "FireBurst"), `Allowance` L145,
`Anchor` L151, `LeadPoint` L160, `CommitShot` L178, `ViewDelay` L192 = clamp(now − ClientTime + 0.05, 0, 0.3).

#### 5.3 `ProjectileService` + `Simulator` + `HitHistory` (src admin pull + proj/, 10-14)
- `recordHistory` L228: every server frame, each combatant's feet, hurtbox height (kid 5.8 / squid 2.2), alive (HistoryDuration
  1.0 s).
- `Spawn` L596: SpawnTime clamped to [now − 0.3, now], ViewDelay [0, 0.3]; caught up at once (`CATCH_UP_STEPS` =
  ceil(0.3/STEP)+2 = 20); every step samples victims at (step time − ViewDelay); world tested before characters.
- `Hitscan` L666 (sniper), `GetChestDistance` L736 / `FindChest` L748 (kid chest 4.2 above history feet),
  `GetObservedVelocity` L765, `IsLineBlocked` L774. Damage via DamageService; hit zone on the lag-compensated hurtbox; Falloff.
- Paint session change cancels in-flight rounds.

#### 5.4 Not enforced by the server
`MoveSpeedFiring`, charging speed and zoom MoveSpeed are client-only (`MovementController:SetWeaponMoveSpeed` →
`driverInput.MoveSpeed`, mirror MovementController L691/L857). `MovementValidationService` has no weapon references
(grep, mirror 10-13); it only checks state speed envelopes (SpeedTolerance 1.3 + 6 studs/s, Sustain 2 s ×1.3).

---

### 3.6 Visuals

#### 6.1 `StarterPlayer…Client.Rendering.ProjectileRenderer` (src mirror, 10-13; 1417 lines)
- RenderStepped loop (`Start` L1359): `stepVisuals` → bursts → `stepLasers` (L562) → flares → tier refresh → **muzzle flush**
  (L1378-1389: each queued shot gets the nearest barrel hint within `HintRadius` 1.5 → `ShotVfx:MuzzleShot`, else the old
  `Muzzle` splash + `MuzzleMisses`) → `ShotVfx:Step` → one `BulkMoveTo`.
- `Spawn` L1083: kinds "Shot" / "Rocket" / "Blast"; `NearCamera` = not a rocket AND `Predicted` AND origin < `Trail.NearSpawn` 9
  studs from the camera; queues the muzzle splash (`queueMuzzle` L364; rockets scale `Muzzle.Rocket` 0.62); remote rounds
  fast-forwarded by Age (≤ 0.1 s), no muzzle if Age > 0.3.
- `stepVisuals` L1017 / near reveal L1053-1066: a NearCamera round draws nothing until `NearStart` **7** studs from the camera, its
  head fades in over `NearFade` **3** studs, then the trail starts (`StartTrail`). Measured 10-11 FP: nearest trail start 6.4
  studs (before ~2.4).
- `PlayBeam` L511 (sniper): ribbon from `from` (= shot.Origin) to the first wall + impact; queues a Big muzzle (Muzzle.Beam 0.62).
  **Not near-faded.**
- `SetLaser` L527 / `stepLasers` L562: laser part from the provider origin (= gameplay muzzle) + `ShotVfx:Orb` at that origin
  (size = width × 4.6, 0.37-0.92 studs; clamp 0.3-1.1).
- `HintMuzzle(origin, barrel)` L1267 (max 64/frame), `PlayMuzzle` L1255 (External: Super Jump launch), `PlayInkSplat` L1302,
  `PlayInkGlobs` L1315, `PlayInkGoo` L1325 (GooBursts presets, `cameraSafe`), `PlayExplosion` L836 (+`Exploded` signal).
- `MAX_ROUNDS` 160, `ROUND_STRETCH` 2.4, `HEAD_SCALE` 0.62, `MUZZLE_MAX_AGE` 0.3.

#### 6.2 `ProjectileRenderer.ShotVfx` (src mirror, 10-13; 2445 lines)
- `nearReveal` L782: shown when distance ≥ 7; head transparency = clamp(1 − (d − 7)/3, 0, 1).
- `barrelTip` L1309: if the barrel's model name is in `MuzzleShot.Tips` → (Grip part, measured tip, yawed barrel axis GunYaw 16°)
  else the attachment position.
- `MuzzleShot(barrel, origin, direction, color, rounds, big)` L1326-1404: refuses if tip > `MaxGap` **6** studs from the shot's
  origin; culled past the tier MaxDistance (120 / 170 / 220); scale 1 (+0.06/extra pellet, max 1.4; Big 1.5); **`Near`: barrel ≤ 5
  studs from the camera → ×0.7** (L1349-1351, "first person"); flash + spikes + ring along the barrel axis; streak from the tip to
  the shot's path `Reach` 3.5 studs past the tip (Width 0.4 → ×0.45, Life 0.08 s); globs (1, Big 2, +1 / 3 pellets) within
  DripDistance; drip chance Medium 20 % / High 30 %, ≤ 1 / 0.35 s per barrel. Per-frame budget = tier MaxImpactsPerFrame
  (6/10/14) shared with `Muzzle`; over it only the flash.
- Rigs: `newRig` L1162 / `takeRig` L1220 / `stepRigs` L1408: one pooled `InkMuzzleRig` per barrel, emitters LockedToPart,
  moved every Step to the barrel (local offset kept), pooled after `Hold` 0.25 s, `MaxRigs` 24.
- `Muzzle` L1125 (old splash at the origin), `Orb` L1441, `GooBurst` L1899, `Step` L2047.

#### 6.3 `Shared.Config.ShotVfxConfig` (src mirror, 10-13)
`Trail` L692 (WidthPerRadius 1.086, Min 0.32 / Max 1.4, Lifetime 0.13, unlit paint colour, **NearSpawn 9 / NearStart 7 /
NearFade 3**); `Head.Scale` 0.62; `Drip.Every` 7; `Beam` L755 (Duration 0.24, WidthScale 2.2); `Muzzle` L771 (Scale 0.4, Globs 2,
Group 0.6, Beam/Rocket 0.62); **`MuzzleShot` L792** (Scale 1, PerExtraRound 0.06, MaxScale 1.4, Big 1.5, Near {5, 0.7},
FlashAhead 0.25, MaxGap 6, GunYaw 16°, `Tips` L806-813 per gun, HintRadius 1.5, Streak, Globs, Dribble, Hold 0.25, MaxRigs 24);
emitters `MuzzleFlash` L370 (splat flipbook 0.3→1.1 studs, 0.12-0.14 s, FacingCamera), `MuzzleSpikes` L392 (4, 26-38 studs/s,
16° cone, drag 18), `MuzzleRing` L414; `Orb` L836; `Quality` L1109 (Low / Medium / High: CountScale 0.5/0.75/1, MaxDistance
120/170/220, MuzzleShot {Spikes, Ring false/true/true, Streak, Dribble 0/0.2/0.3}). There is **no per-gun muzzle look** today:
only size (Scale / Big / pellets) and tip position differ by gun.

#### 6.4 `StarterPlayer…Controllers.FXController` (src gameplay_new_live/slide/after, 10-14; 2519 lines)
- `hintBarrel(id, origin)` L1388: `CharacterVisualController:GetAttachment(id, "Muzzle")` (the held gun's Grip.Muzzle; **in first
  person the same attachment, moved onto the view gun**), rejected if > MaxGap 6 from origin, → `ProjectileRenderer:HintMuzzle`.
- `onLocalShot` L1530 (LocalShot): shot cues (`FeedbackMap.soundOf`), then for non-Roller/Slosher: `hintBarrel(localId, origin)`
  and recipe "MuzzleSplash" (FXConfig mist, High only) at the barrel position.
- `onShotFired` L1408 (remote): charge telegraphs, `hintBarrel`, positional cues.
- `onEmptyClicked` L1557 ("DryFire" at the muzzle attachment). `shake` L390 (`CameraController:AddShake`), `punch` L402 (FOV
  "FxPunch" kick × CameraShake setting), RPG fireball shake 0.75 (L158, L2429).
- **No per-gun recoil or camera kick here**; the only per-shot camera kick is `WeaponController.handleShot → AddRecoil`.

#### 6.5 Camera recoil (`CameraController.CameraEffects`, lobby_camera mirror 10-18; `CameraConfig.Recoil`)
`addRecoil`: kick velocity += amount × **3151.27 °/s** (55 rad/s per unit), capped **171.9 °/s**; critically damped spring
Omega **22**; kick clamped **−0.57° … +2.01°** pitch-up. The aim ray comes from the rendered camera, so recoil really moves the aim.
Peak kick ≈ v0 / (22·e) (inferred): Shotgun 0.74°, RPG 1.58°, Sniper 0.26°, AK / Pistol / Burst 0. Puppet "Fire" (PuppetAnimator
L632-636, lobby_camera/code/new 10-18): AimHold 0.5 s + RecoilImpulse **7** (Omega 22, Zeta 0.45; CharacterVisualConfig mirror
L219-223) — the same for every gun, and **ViewGun does not read it** (ViewGun Input has no recoil field; only `Aiming =
kid.AimBlend`).

#### 6.6 First-person view gun (context; owned by the camera/char map)
`CharacterVisualController.onCameraRendered` L966-1018 (lobby_camera mirror 10-18) places the local puppet's own gun parts at
`ViewGun.step` (Grip at camera × Offset (1.05, −1.15, −1.75), ZoomOffset (0, −1.25, −2.9) when
`CameraController:GetLookScale("Zoom") ~= nil`, HipAngles (2, 6, 7)°, ReloadDrop 0.5 / Tilt 30° / Roll 12° while the record's
**`ReloadEndsAt`** (server attribute, not the prediction) is in the future). FP is Studio-only (`CameraConfig.FirstPerson.StudioOnly
= true`): live players are always third person.

---

### 3.7 What differs in first person today (facts + inferred geometry)

| Topic | Today |
|---|---|
| Shot origin | unchanged: root-based chest (feet + 4.2) + 1 right + 2 forward. FP eye = feet + 3.45 (+0.35 forward). For a level aim the muzzle sits **0.75 up, 1.0 right, 1.65 ahead of the eye ≈ 2.07 studs** (inferred; notes say "~2 / ~2.4 studs"). |
| Visible barrel | the view gun's AK tip ≈ 3.8-3.9 studs from the camera, bottom right (muzzle_barrel_check 3.82; muzzle_vfx 3.9). Inferred camera-space tip ≈ (0.68, −0.71, −3.8) vs gameplay muzzle (1.0, +0.75, −1.65): the round line starts ~1.5 studs above and ~2 studs behind the visible tip. |
| Crosshair alignment | rounds converge on the aim point (Converge), so hits land on the crosshair point beyond 8 studs; under 8 studs (or a point behind) they fly parallel to the view from the muzzle → land ~1 right / ~0.75 up of the crosshair (inferred). LOS from the muzzle (not the eye) can be blocked by a ledge/corner the eye sees past; then the fallback origin (chest + aim×1.2) is used client-side only if chest→muzzle is blocked. |
| Trails | own rounds within 9 studs of the camera hidden until 7 studs, fade-in over 3 (all guns except rockets). |
| Muzzle shot | rides the view-gun tip (0.000 studs measured 10-11), ×0.7 when ≤ 5 studs from the camera; streak bends from the tip up to the round's line. Globs/drips fall right in front of the view gun (memory muzzle-shot: "could be skipped when Near"). |
| Sniper | laser + charge orb + beam ribbon start at the gameplay muzzle (≈2 studs from the eye, upper right), with no near-fade (inferred from ProjectileRenderer L511-525, L562-590). Scope magnification only ×1.81 in FP vs ×2.76 TP (same −40 kick on a wider base FOV). No scope overlay exists (DIGEST: "Sniper scope overlay — missing"). |
| RPG | rocket body spawns at the gameplay muzzle with no near-fade (rocket excluded from NearCamera). |
| ADS | ViewGun eases to ZoomOffset (centred under the crosshair); no per-gun sight offset; magnification smaller in FP for every gun (§2). |
| Recoil | camera AddRecoil only (shotgun / RPG / sniper); no view-gun kick per shot; AK/Pistol/Burst have no kick at all. |
| Reload pose | ViewGun drop/tilt from the server's ReloadEndsAt (one round trip late, inferred); TopUp has no pose. |
| Remote view | others see my shots from my validated (gameplay) origin with the muzzle shot on my third-person gun. |

---

### 3.8 Plugs in here

- **Plugs in here (per-gun FP fire event):** `WeaponController.handleShot` L1464 → after `LocalShot:Fire`, pass per-gun data to
  the puppet: `CharacterVisualController:PlayAction(id, "Fire", { WeaponId = shot.WeaponId, Charge = shot.Charge, Pellets? })` and
  have PuppetAnimator / ViewGun pick a per-gun fire clip. Risk **low** (one call site for every local shot). Keep it out of the
  main chunk (register limit): put the per-gun table in a child module or config.
- **Plugs in here (burst rounds):** burst index is only in Shooter client state (`ShooterState.BurstCount`, Shooter L94-149).
  Derive it in a WeaponController child from shot ClientTimes with `ShooterRules.BurstCount(def, prev, lastTime, shotTime)` (the
  same rule the server uses) rather than adding a ShotSpec field. Risk **low**. Do NOT put it in `Variant` (sent to the server in
  `BuildServerRequest`; the server echoes only validated variants).
- **Plugs in here (charge start / hold / full / release):** `applyPresentation` L800-815 already detects the `IsAimHeld` edge
  (Charger = charging) → "AimStart"/"AimEnd"; full charge = Charger `weapon:PlayCue("ChargerFull")` (Context.PlayCue L735);
  live charge = `weapon:GetReticleState().Charge`; release = `handleShot` with `shot.Charge`. Risk **low**. Note zoom also sets
  IsAimHeld (zoom ≠ charge: check `weapon:IsBusy()` for charging).
- **Plugs in here (reload start / end):** `startReload` L1337 (manual + auto, plays "ReloadStart") and `stepArsenal` L1424-1435
  (completion, "ReloadEnd"); or subscribe to `WeaponController.ReloadChanged(reloading, endsAt)` (fires for server-started reloads
  too, via announce L1323). Duration = `Arsenal.GetSlot(state).Magazine.ReloadTime` (passive-tuned). Feed ViewGun from the
  predicted reload instead of the record `ReloadEndsAt` (CVC L978 / L993). Risk **low**. TopUp rounds have no event except
  AmmoChanged (+1 steps) — and the client doesn't predict them (§3).
- **Plugs in here (equip / draw):** `SlotChanged` (announce L1311) / `selectSlot` L1358; draw length = `slot.SwitchTime`
  (0.3; pistol Quick Draw 0.15) and readiness = `state.ReadyAt` (Arsenal.Switch). Risk **low**.
- **Plugs in here (empty click / inspect / melee / zoom edges):** `EmptyClicked`, `InspectChanged`, `MeleeChanged`, zoom edge in
  `applyPresentation` (L790-799). Risk **low**.
- **Plugs in here (FP muzzle ink-goo at the view-gun muzzle):** option A — `FXController.onLocalShot` L1530-1555: `barrel` there is
  the view gun's Muzzle in FP; gate on `CameraController:GetFirstPersonBlend() >= CameraConfig.FirstPerson.HideAt (0.6)` and play a
  per-gun goo (`ProjectileRenderer:PlayInkGoo` / `PlayInkGlobs`, or a new `ShotVfx` set) at `ShotVfx.barrelTip(barrel)`. Option B —
  `ShotVfx.MuzzleShot` L1326 already branches on `Near` (L1349) and knows the gun (`barrel.Parent.Parent.Name`, as `barrelTip`
  does): add a per-gun look table to `ShotVfxConfig.MuzzleShot` (next to `Tips`) and an FP variant. Risk **low-medium**: rigs are
  pooled (MaxRigs 24) and share the per-frame budget with bots' shots; the rig rides the barrel because ShotVfx steps in
  RenderStepped after the view gun is placed on Rendered/BindToRenderStep (frame order per muzzle_vfx CHANGES). A new gun model
  needs its tip measured into `Tips` (GunYaw 16°).
- **Plugs in here (sniper scope overlay in FP):** state = `WeaponController:GetWeapon():IsZoomed()` + `GetZoom()` (0..1 ramp over
  InTime) + `GetReticleState().Kind == "Charger"` and `.Charge`; camera FOV from `applyPresentation` (L775-799, AimFovScale). The
  overlay belongs in the HUD (crosshair rig "Sniper" style already has `Zoomed = 70`, CrosshairConfig 10-19); hide the view gun
  while scoped in `CharacterVisualController.onCameraRendered` (L966, it already gets `Zoomed`). An FP-only deeper kick needs a new
  field (e.g. `Zoom.FirstPersonFovKick`) read in `WeaponClient.GetCameraEffects` L441 / `Zoom.CameraEffects` — camera-only, the
  server's zoom accuracy (`Zoom.Factor/SpreadScale`) is unaffected. Also move the laser/orb/beam start to the barrel in FP
  (Charger `setLaser` provider L56; `PlayBeam` from) for visuals only. Risk **medium** (look scale and FOV interplay, laser parallax).
- **Plugs in here (per-gun recoil / camera kick):** `WeaponController.handleShot` L1490-1493 (`Definition.Recoil` →
  `CameraController:AddRecoil`) and `CameraConfig.Recoil` (MaxKick 2.0° clamp, Omega 22). Camera recoil changes the real aim
  (GetAimRay uses the rendered CFrame) → **medium** risk (accuracy/balance; Zoom and AimSolver friction interact). A purely visual
  per-gun view-gun kick: add an input to `ViewGun.step` (e.g. `Kick`) fed from a per-gun impulse (or PuppetAnimator `kid.Recoil`,
  L957, after making "Fire" accept a per-gun impulse) — **low** risk. Charger `RecoilPerCharge` is defined but unused in matches.
- **Plugs in here (server validation of shot origin with an FP camera):** keep `getAimSolution` L443 root-based (camera never
  feeds the origin) → server needs no change. If FP rounds should start at the eye or the visible barrel: the server accepts any
  origin within 8.32 studs of the chest history, ≤ top + 4 + |vy|×0.25 high, with chest→origin LOS (`validateOrigin` L1364); an eye
  origin (0.75 below the chest) or an AK view-gun tip (inferred ~3-4 studs from the chest) both fit. Then also: `ShotMath.Converge`
  from the eye = the camera ray (zero parallax); remote players would see rounds leave my head (ShotFired.Origin = validated origin);
  bots / `GetMuzzlePosition` / Charger telegraph (server Charger L75) still use `ShotMath.GetMuzzle`. Risk **low** if unchanged,
  **medium** if changed (specs pin muzzle geometry: Weapons/OriginLead, FireValidator, ShooterClient, WeaponRange; trail
  near-fade & MaxGap 6 hint matching assume the gameplay muzzle).
- **Plugs in here (moving-while-firing rules for fast movement):** `WeaponClient.GetMoveSpeed` L374 (MoveSpeedFiring while
  `_firingUntil`, FiringLinger 0.35; `Zoom.MoveSpeed` = min; Charger hook `ChargerRules.MoveSpeed`) → `WeaponController.update`
  L1584 → `MovementController:SetWeaponMoveSpeed` (driverInput.MoveSpeed). A slide already ignores it (`MoveSpeed = nil` during
  the 0.45 s slide; firing allowed). Spread uses `CharacterState.Grounded` on both sides (KidAir → Air cone: AK 11° vs 5.5°;
  pistol 6 vs 2; burst 8 vs 3.2; shotgun 3 vs 1; RPG 2.5 vs 0.6), so a bhop/air-heavy movement widens cones server-side too. Change
  per-gun speeds in WeaponConfig (client-only: no server enforcement) — risk **low** for code, **medium** for balance; changing the
  Air/Ground rule needs both `Spread.ConeDegrees` callers (client Shooter L135 + L153 getSpread, server Shooter Resolve L111) — **medium**.

---

#### Unverified
- WeaponController / WeaponClient / Zoom are from 10-15; WeaponService from 10-14; ProjectileRenderer / ShotVfx / ShotVfxConfig /
  archetypes from 10-13. No later edit is recorded in any CHANGES.md I found, but Studio-only edits by other sessions (or an
  InkSync/Rojo overwrite) after those dates cannot be ruled out.
- The ADS FOV / magnification numbers for first person and the recoil peak kicks are my arithmetic, not measured. The FP numbers
  assume the default FieldOfView 82 and AimFovScale 1.
- Whether `CameraController` applies the zoom's Boom in first person (boom modifiers vs the FP eye) — not read here (camera map).
- Geometry of the view-gun tip vs the gameplay muzzle in camera space is inferred (ignores HipAngles and sway).
- Server ignoring Direction vs the relayed aim: inferred from `submitFire` (no comparison found); not checked in archetype
  Validate hooks other than Shooter/Charger.
- `GetNetworkPing()` returning a round trip (all allowances halve it) is unverified (DIGEST WEAPONS-12).
- The 27 % bot muzzle-shot fallback is undiagnosed; the burst rifle's per-round muzzle shot was never fired live.
- `RecoilPerCharge` unused in matches: inferred from `handleShot` (L1490) and a grep (only Showroom / config / fixtures use it).
- Grenade client throw path (SubSpecialController arc from feet + 5.4) not read in this part.

#### Risks (for an FP + fast-movement rework)
- **Register limit** in WeaponController's main chunk (1 spare top-level local): new hooks must live in child modules or inside
  functions (cached requires), or the script stops compiling.
- **Origin vs view parallax**: the gameplay muzzle is above and right of the FP eye while the visible barrel is below and right;
  close-range (< 8 studs) shots and corner/ledge shots don't land where the FP crosshair says. Moving the origin fixes FP but
  touches server validation, remote visuals and many specs.
- **Near-camera visuals** not covered by the near-fade: sniper beam, laser, charge orb, rocket body, muzzle globs/drips.
- **FP zoom is weaker** for every gun (sniper ×1.81 vs ×2.76) because one FovKick serves both views; a scope needs its own FP kick
  and look-scale match (`GetZoomLookScale` uses the FP FOV already).
- **Recoil changes aim**: stronger FP camera kicks alter accuracy and the 2.0° clamp; keep FP gun kick visual-only unless balance
  is re-done.
- **Fast movement**: origin lead (36 studs, 0.35 s) and the 8.32-stud tolerance were tuned for jump pads/falls; a much faster
  ground speed (> ~40 studs/s sustained with ping) may raise Weapon.Muzzle refusals at the "launch onset" (live_fix_shots
  "unverified" sliver). Air time widens cones (Air spread) on both sides.
- **Passive-tuned timings**: animation lengths must come from the derived definition (reload ×0.85, switch ×0.5, charge ×0.9,
  zoom ×0.6, burst gap ×0.9), not WeaponConfig.
- **Prediction gaps**: the client does not predict TopUp; ViewGun reload pose uses the server's ReloadEndsAt; reload/top-up
  animations driven from these will lag or mismatch under ping.
- **FP is Studio-only today** (`StudioOnly = true`): any FP feature also needs the live switch; shot logic is view-independent, so
  the third-person game is not at risk from FP-only visuals.
- **Shared hot files**: WeaponController, ProjectileRenderer, ShotVfx, FXController, CharacterVisualController are edited by many
  sessions; always re-pull and apply exact-string hunks (InkSync/Rojo overwrite risk).

## 4. Crosshair + hit feedback — CrosshairRig per class, spread inputs, squid tilt, ink arc, hit markers

Read-only map of today's code. Paths are relative to `reference/`. "Design px" = the HUD's 1920 x 1080 design space;
the crosshair box is 200 x 200 of it and scales with the screen width (×0.75 on a 1440 x 900 window).

### 4.0 Which copy is LIVE (and why)

| Script (place path) | Copy used | Bytes / date | Why |
|---|---|---|---|
| `StarterPlayer…UIController.MatchHud.Screens.CrosshairRig` | `gameplay_hud_trythis/build/arc/code/CrosshairRig.lua` | 80150 B, 10-19 18:49 | arc CHANGES: final push 80150 / 2054044846 "verified in Studio at the end". The 57443 B copies (`arc/before`, `arc/pull`, `feed/before`, `feed/pull`, `gameplay_hud_new/build/crosshair/after`) are all md5 `5ea59017…`, the 10-16 version pulled at 18:09-18:10, before the arc push. No later push touched the rig: lead, weapons and fixes2 (10-20) list only Trythis / Cards / StripFeed / GameplayHUDNew. |
| `ReplicatedStorage.Shared.Config.CrosshairConfig` | `gameplay_hud_trythis/build/arc/code/CrosshairConfig.lua` | 15610 B, 10-19 18:36 | final push 15610 / 3619421187 (arc CHANGES). `arc/before` (10938 B) = the 10-16 version. |
| `…MatchHud.Screens.GameplayScreen` | `gameplay_hud_trythis/build/feed/code/GameplayScreen.lua` | 228640 B, 10-19 18:44 | feed and lead CHANGES: pushed 228640 / 2929813250 |
| `…UIController.MatchHud` | `gameplay_hud_trythis/build/feed/code/MatchHud.lua` | 130801 B, 10-19 18:53 | pushed 130801 / 2282628231 (lead CHANGES table) |
| `…MatchHud.Screens.CrosshairPreview` | `gameplay_hud_trythis/build/arc/before/CrosshairPreview.readonly.lua` | 9413 B, 10-19 | same size as the 10-15 `settings_inkshot/build/crosshair/after/CrosshairPreview.lua` |
| `…MatchHud.Screens.CombatTextScreen` / `DamageArcs` | `gameplay_hud_new/build/callouts/after/` | 60606 / 25507 B, 10-16 | newest after-copies |
| `ReplicatedStorage.Shared.Config.SettingsConfig` | `lobby_camera/code/mirror/…SettingsConfig.lua` | 4321 B, 10-18 | newest |
| `…CameraController` | `lobby_camera/code/new/…CameraController.lua` | 10-18 (pushed) | newest |
| WeaponConfig, Spread, WeaponClient, Types.Combat/Net, FXController(+FeedbackMap, ScreenFx), AudioCues, DamageModel, TeamOutline, EnemyBars | `weapons_redesign/code/mirror/` | 10-13 | newest full mirror; WeaponClient: `settings_inkshot/build/zoom/after` (10-15) |
| AudioConfig | `settings_inkshot/build/audio/after/…AudioConfig.lua` | 10-15 | newest |
| ScreenPolicy | `lobby_hud_new/build/code/ScreenPolicy.lua` | 10711 B, 10-19 21:22 | newest |

**What is live on screen (10-19 swap, `gameplay_hud_trythis/build/lead/CHANGES.md`):** `StarterGui.UI.GameplayHUDScreen` =
the Trythis template (ScreenGui `Layout = "GameplayHUDNew"`, `Design = "Trythis"`, `Version` later `TrythisCardsV1`),
`Screen.Crosshair` attribute **`GaugeStyle = "Arc"`** (set by `lead/template_trythis.lua` 467-470). So **the ink ARC is
live; the RIVALS drop + pill gauge is the fallback** (attribute absent, or module attribute `GaugeStyle = "Pill"` on
CrosshairRig). `CrosshairStyle = "Classic"` on `Screen.Crosshair` still brings back the 10-07 Reticle image + vertical
InkTank (no rig at all).

---

### 4.1 `StarterPlayer…UIController.MatchHud.Screens.CrosshairRig`
(src: `gameplay_hud_trythis/build/arc/code/CrosshairRig.lua`, 10-19, 2054 lines)

Runtime crosshair inside `GameplayHUDScreen.Screen.Crosshair`: a non-archived `Frame "CrosshairRig"` (200 x 200,
AnchorPoint 0.5, Position (0.5, 0.5), UIScale `RigScale`), all parts built in code. Pure state = `CrosshairRig.Sim`.

#### Key functions (line numbers in this copy)

| Line | Function | What |
|---|---|---|
| 78-80 | `DESIGN = 200`, `STYLE_ORDER` | six style names |
| 82-96 | `StepInput` type | WeaponId, Style (forced), Spread, Charge, Zoom, Hostile, Squid, Swim, Lateral, YawRate, Reloading, Ammo, Reduced |
| 148-192 | arc length table, `arcAt(share)` | polyline of the Figma arc (2 cubics × 64 steps), point + outward normal |
| 234 | `Sim.new` | state (Gap, Kick, Tilt, Side, Pop, Charge, Zoom, Hostile, HitAt/Kind, TintKind, Reloading, Loaded…) |
| 271 | `styleFor(weaponId)` | `CrosshairConfig.Weapons[id]` → `ByReticle[WeaponConfig.Weapons[id].Reticle]` → `Default` |
| 289 | `minSpread(weaponId)` | `Spread.Ground × FirstShotScale` (no bloom at rest) |
| 299-387 | `Sim.step` | bloom, kick decay, squid tilt, charge, zoom, hostile, reload / armed |
| 390 | `Sim.shot` | class kick (Brackets: set; others: add) |
| 401 / 415 | `Sim.hit` / `Sim.tint` | tick kind + whole-rig hit colour with priority |
| 432 | `Sim.arms` | Gap + Pop + kick px |
| 443-594 | settings: `SETTING_KEYS`, `lookFrom`, `settingsOn`, `switchOn`, `gaugeStyle`, `edgeTransparency`, `liveSettings`, `readSettings` | |
| 639 / 677 | `put` / `putFine` | write a part (offset px) / an arc picture (Scale, sub-pixel) |
| 979 / 1039 | `buildArc` / `applyGaugeStyle` | arc parts made at bind when `GaugeStyle = "Arc"` |
| 1061 | `CrosshairRig.new(crosshair, options?)` | builds every style's parts up front (counts table 1128-1136), rings, pill gauge, 18 bubbles, arc |
| 1175 | `:Step(now, dt, input)` | → Sim.step |
| 1180 / 1190 / 1197 | `:Shot(now)` / `:Hit(now, kind)` / `:Refused(now)` | |
| 1205 / 1211 | `:SetGauge(fraction, low, color?)` / `:SetGaugeAlpha(show)` | |
| 1215 | `:SetPose(scale, shown, kick, red)` | HUD entrance pose + feedback kick + splat red |
| 1224 / 1229 / 1254 | `:ApplySettings` / `:BindSettings` / `:SetBoxSize` | |
| 1287 / 1308 / 1370 | `stroke` / `ring` / `arc` primitives | every part = dark back Frame + white front Frame (UICorner, no UIStroke); rings = 2 Frames with UIStroke |
| 1383-1475 | `drawStyle(self, name, d, spread, kick)` | the six shapes (branch per `Kind`) |
| 1477 | `drawTicks` | hit-marker ticks |
| 1501 / 1509 | `arcPlace` / `drawArc` | the ink arc |
| 1655 | `drawGauge` | arc, else drop + pill |
| 1710 / 1770 | `spawnBubble` / `drawBubbles` | recharge bubbles |
| 1858-1949 | `:Render(now, still)` | scale, colour, hit tint, switch anim, draw, hide unused parts |
| 1951 | `:SetVisible(visible)` | **exists but nothing calls it** (grep of GameplayScreen / MatchHud) |
| 1956 / 1984 / 2040 | `:Reset` / `:Inspect` / `:Destroy` | |

#### Per-class shapes (CrosshairConfig.Styles, config lines 34-49; drawn by `drawStyle` 1383)

Distances in design px from the centre; widths are full widths. Frame offsets are whole px, so 2.7 draws as 2
(`settings_inkshot/build/crosshair/CHANGES.md`).

| Class (Kind) | Guns mapped | Geometry | Kick per shot | Bloom (PerDeg / Max) |
|---|---|---|---|---|
| **Rifle** (Cross) | InkAK, InkBurstRifle; Default for unknown ids (so **InkGrenade slot = Rifle**, inferred: InkGrenade is in SubWeaponConfig, not WeaponConfig.Weapons) | 4 radial dashes Len 8 × Width 2.7 at 0/90/180/270°, centre at Rest 25; dot 2.7 | +5 px (adds, decays KickClose 14/s) | 4 px/° / 62 |
| **Pistol** (Cross) | InkPistol | dashes 6 × 2.7, Rest 17, dot 2.7 | +13 px | 4 / 44 |
| **SMG** (Arcs) | none today (ByReticle Splatling, Dualies) | four 48° arcs (4 strokes each) centred on 45/135/225/315°, radius 17, width 2.7; dot 2.7; per-shot radius jitter ±1.4 px for 0.12 s | +3 px | 3.4 / 48 |
| **Sniper** (Brackets) | InkSniper (Charger) | "( · )": two bracket arcs Height 37, Sag 4 (circle R ≈ 44.8, ±24.4°), width 3.8 (2.8 with SoftEdge off), at ±Rest 97, ±Zoomed 70 (lerp by Zoom), closing to ±Charged 24 with easeOut(charge); charge ring r 11 of 16 ticks (RingWidth 2.4) filling clockwise from the top; dot 3.4; full charge: gold flash 0.22 s, ring ×1.35 | sets +62 px, decays SniperKickClose 9/s | 0 / 0 (Charger has no GetSpread) |
| **Explosive** (Blast) | InkRPG | ring r 19 w 2.6 + 4 inward notches 6 px at the diagonals + dot 2.7; dashed splash ring r 34 (8 dashes × 18°, w 2, alpha 0.55) only while loaded, re-arms in 0.3 s (radius 0.6 → 1 backOut, 45° spin); unloaded ring alpha 0.45 | ring ×(1 + 0.6) | 3 / 30 (r += spread × 0.5) |
| **Shotgun** (Ring) | InkShotgun (Reticle "Blaster" but mapped by id) | ring r 30 w 2.3 + 4 outer ticks 7 px at 0/90/180/270°, gap 3; dot 2.7 | ring ×1.24 | 3 / 40 |
| melee (F) | — | no crosshair change (no melee code in the rig) | | |

`ByReticle` (config 60-68): Shooter→Rifle, Charger→Sniper, Blaster→Explosive, Splatling→SMG, Dualies→SMG, Roller→Rifle,
Slosher→Rifle. `Weapons` (52-59) wins over it.

#### How spread / bloom feeds the crosshair

- Input = `ReticleState.Spread` (degrees) from `WeaponClient:GetReticleState` (src `settings_inkshot/build/zoom/after/…WeaponClient.lua` 346).
  Shooter's `getSpread` (`…Archetypes.Shooter.lua` 151) = `Spread.ConeDegrees(params, IsGrounded(), bloom) × GetZoomSpreadScale(now)`:
  **airborne (Air cone) and firing bloom only — walking/running adds nothing; ADS multiplies by `Zoom.SpreadScale`.**
  Bloom (`Shared.Weapons.Spread`): `+BloomPerShot` per shot, recovers over `BloomRecoveryTime` once shots stop.
- Rig (`Sim.step` 321-323): `over = max(0, Spread − minSpread)`; target = `min(Max, over × PerDeg)`; approach at
  `BloomOpen` 30/s up, `BloomClose` 14/s down. Parts sit at Rest + Gap + Pop + Kick (`Sim.arms` 432).
- Real ranges (WeaponConfig 10-13): AK cone 5.5° ground / 11° air, FSS 0.45 → min 2.475° → full ground bloom +12.1 px,
  full air +34 px; Burst 3.2 / 8, FSS 0.5 → +6.4 / +25.6 px; Pistol 2 / 6, FSS 0.5 → +4 / +20 px; Shotgun 1 / 3, no
  bloom → +6 px airborne; RPG 0.6 / 2.5 → +2.9 px (×0.5) airborne. **ADS:** AK SpreadScale 0.4 → full bloom 2.2° <
  2.475° → 0 px (the crosshair cannot shrink below rest; minSpread ignores zoom).
- Charge: `ReticleState.Charge` (sniper, ChargeTime 0.55 s). Zoom: `ReticleState.Zoom` 0..1 (only the sniper's brackets use it).

#### Motion (CrosshairConfig.Motion, config 71-110)

| Item | Numbers |
|---|---|
| Squid tilt | whole rig (parts' position + Rotation, gauge/arc included) turns **20°** toward camera-relative sideways move (`Lateral` = `GetMoveVector().X`, dead zone 0.3; right = clockwise), in `TiltIn` 0.05 s ease-out; side switch snaps across the same way; out: exp τ `TiltOutTau` 0.075 s (95 % in ~0.22 s). Centre never moves. Arms pop +27 px on the dive (`SquidPop`), settle to 12 × swim (0.4..1) at 4/s, +10 px on a side switch. Camera turn does NOT pick the side (removed 10-12). |
| Weapon switch | old style collapses ×0.45 in 0.08 s; new swings in over 0.22 s from −30° and +34 px wide (backOut) |
| Hit ticks (`drawTicks` 1477) | 4 diagonal ticks (45° + q·90), centre at r0 + len/2, r0 = 12 + 6·easeOut(p) (+4 kill); hit: len 8, w 2.6, 0.16 s, white; head: gold (255,208,70); kill: red (255,58,70), len 11, w 3.2, 0.36 s; alpha 1 − smooth(p) |
| Hit tint (whole rig, `HitTint` 161-165) | hit white hold 0.1 / fade 0.15 (prio 1); head #ffd23f 0.25 / 0.2 (2); kill #ff3b3b 0.45 / 0.25 (3); weaker never cuts a stronger one |
| Pose / kick / red from GameplayScreen (`SetPose`) | shot ×1.07 / 0.09 s; hit ×1.16 (heavy ×1.22) / 0.16 s; splat ×1.26 / 0.3 s + red (Red→White 0.2) fading 0.42 s (`GameplayScreen` 4004-4009, `reticleKick` 4367) |
| Hostile (enemy under crosshair) | colour → (255,76,86) at 25/s |
| Reloading | arms alpha 0.5 (dot stays 1); end of reload: "ready" pop ×(1 + 0.12·sin) over 0.16 s |
| Reduced motion | tilt 0, no switch swing, no arc shake / pop; **but Reduce Motion is ignored game-wide** (UiFx `HonorReducedMotion = false`, memory `live-reduce-motion.md`), so `Reduced` is false live |

#### Look (config `Look` 133-156)
Pure white parts (`Look.White`); soft edge = back layer rgb(10,14,24), 0.7 px wider each side, transparency 0.74 at the
default stroke setting (`Switches.SoftEdge`); SoftEdge off = navy rgb(14,22,32), 1.4 px. Root scale =
`box.AbsoluteSize.X / 200 × poseScale × kick × readyPop` (Render 1873-1880). Transparencies are only written when no
UiScreens fade owns the screen (`still`).

#### The two gauges (who is live, sizes, ink source)

| | **Ink ARC (LIVE, Trythis)** `drawArc` 1509 | Drop + pill (fallback) `drawGauge` 1655 |
|---|---|---|
| Switch | `Screen.Crosshair.GaugeStyle = "Arc"` | attribute absent / module `GaugeStyle = "Pill"` |
| Where | right of centre: Figma path top (981.2, 497.2) → (992.97, 536.93) → bottom (981.2, 576.67) in 1920×1080, i.e. (21.2, −42.8) → (33.0, −3.1) → (21.2, 36.7) px from centre; length 84.04 px; picture box x 12..42, y −52..46 | drop 30.7 px tall at (+63.7, +63); bar 42 × 8 at (+63.7, +93.3) |
| Look | track #2A2440 6.72 px over outline #0A0712 11.52 px (baked picture); fill = team ink, 6.72 px, round end; light line ink→white 0.42; fills bottom-up | track white at 0.66; fill from the left in team ink; drop ghost 0.62, filled share solid |
| Assets | track 127902056739413, stroke 135340527120985, shine 91332740625779, highlight 107459641280816, dot 84401350923897 | drop 109531835893317, outline 92395542418214 |
| Motion | ghost holds 0.18 s, drains 1.6/s, ≤ 0.14 over fill; meniscus r 2.6 pulsing (period 0.25 s) + bubbles off the outer side while refilling; full: 14 px shine in 0.3 s + pop ×1.1 (0.3 s); refused: shake ±3.2 px 26 Hz over 0.3 s + empty part flashes red twice (0.125 s), calls within 0.5 s ignored | bubbles up off the bar (25 % out of the drop) |
| Low | fill pulses toward #ff4b4b, up to 60 %, 9 rad/s | toward Look.Red, 9 rad/s |

Both: share/low/colour from `SetGauge`, fade from `SetGaugeAlpha`, turn with the squid tilt. Bubbles (config 171-197):
15/s, pool 18, r 1.6-3.4, rise 10-22 px, life 0.5-0.8 s, pop 0.12 s; none when full (≥ 0.995), gauge < 0.3 shown,
0.35 s after a switch, after a shot, during a fade.

**Where the share comes from** (`GameplayScreen._stepCrosshair` 3143, `SetGauge` 3283): magazine guns =
`entry.Ammo / entry.MagSize` (rounds; reload rises from the start value to `TankReadyLine` 0.82 by `ReloadEndsAt`,
then tops off); a slot without a magazine (grenade) = `entry.Ink / MaxInk` (PredictedInk when available); eased at
12/s (`_inkShown`). Low = `AmmoModel.isLow` (ammo ≤ max(1, floor(Size × LOW_FRACTION))), not while reloading; tank:
`≤ InkWarningModel.LowFraction` 0.25. Colour = `store:InkColor(entry.Id)` (team ink). Fade (`_stepTank` 2976): in
0.18 s on a shot or reload, stays while not full, out 0.45 s `TankIdle` 2 s later. Recharge = server `Arsenal.TopUp`
(0.5 s after the last shot, one round per ReloadTime / Size, paid InkPerRound via `AddInk`; `crosshair_redesign/build/CHANGES.md` "Recharge, take 2").

**Plugs in here:**
- `CrosshairConfig.Styles` + `CrosshairRig.drawStyle` → add an FP class, e.g. `Kind = "Brackets2"` for a RIVALS "( · )"
  tick crosshair, plus its entry in the `counts` table in `CrosshairRig.new` (1128-1136) and `STYLE_ORDER` (80). **medium**:
  a style without a `counts` entry indexes a nil seg → error → `rigCall` drops the rig to the Classic reticle for the match.
- `CrosshairConfig.Weapons` → per-view mapping, e.g. a new `FirstPerson = { InkAK = "…" }` table read by `styleFor`
  when a new `StepInput.View` (or `FirstPerson` 0..1) says FP. **low** (pure, spec-able through `Sim`).
- `Sim.step` 321-323 → add a movement term: `target += min(st.MoveMax, speed × st.PerStud)` from a new
  `StepInput.Speed` (studs/s) so brackets spread while moving (today only Air + firing bloom do). **low**.
- `CrosshairRig.Render` 1865 → hide for FP-only / 3P-only states with the existing unused `:SetVisible(false)` (it
  hides the root; Step keeps running). **low**.
- `drawTicks` 1477 → FP hit markers: ticks already exist at r 12-22 px; for FP maybe a bigger `MOTION.HitTickRadius` /
  `HitTickLen` per view. **low**.
- Sniper ADS in FP: `drawStyle` "Brackets" branch 1412 already reads `s.Zoom`; a scope overlay should be a separate
  layer (see §8), and the rig can be hidden or switched to a dot while `Zoom > 0.5` and FP. **medium** (the arc is
  drawn by the same rig: hiding the root hides the ink arc too; hide only the style parts if the arc must stay).

---

### 4.2 `ReplicatedStorage.Shared.Config.CrosshairConfig`
(src: `gameplay_hud_trythis/build/arc/code/CrosshairConfig.lua`, 10-19, 260 lines; `Immutable.deepFreeze`)

Sections: `Styles` 34-49, `Weapons` 52-59, `ByReticle` 60-68, `Default = "Rifle"` 69, `Motion` 71-110, `Gauge` 114-131,
`Look` 133-156, `HitTint` 161-165, `Bubbles` 171-197, `Switches` 201-205 (SoftEdge / Bubbles / HitTint = true),
`Arc` 212-254, `Reduced` 257-259. 10-19 vs `arc/before` (10-16): only `Arc` (+ header) added; the styles, motion and
look are the 10-16 values. Numbers are in §1. Measured from the RIVALS clip: design px = phys × 2/3.

**Plugs in here:** new FP styles / per-view weapon map / move-bloom numbers go here (a frozen table: specs read it).
**low**. Keep `Arc` untouched (the user's Figma "Ink Arc" 1059:1993).

---

### 4.3 `…MatchHud.Screens.GameplayScreen` (the rig's owner)
(src: `gameplay_hud_trythis/build/feed/code/GameplayScreen.lua`, 10-19)

| Line | What |
|---|---|
| 121 | `require(script.Parent.CrosshairRig)` |
| 492-495 | `TANK_FADE_IN 0.18`, `TANK_FADE_OUT 0.45`, `TankReadyLine 0.82`, `TankIdle 2` |
| 627 | `slotWeapon(entry, slot)` (slot 3 → SubWeaponId) |
| 1160-1175 | build: `CrosshairRig.new(Screen.Crosshair)` unless `CrosshairStyle = "Classic"`; hides `Crosshair.Reticle` |
| 2925 | `rigCall(self, method, …)`: pcall; on error warns, destroys the rig, shows the Reticle again |
| 2952 | `:OnRefused(now)` → `rig:Refused` (repeat guard `RefusedRepeat` 0.1 s) |
| 2976 | `_stepTank` → `SetGaugeAlpha(show)` |
| 3143-3197 | `_stepCrosshair`: one `ReticleState` read; `rig:Step` with WeaponId, Spread, Charge, Zoom, Hostile (`TargetHostile`), Squid (gated: not map open, not `_inspecting`, alive, not SuperJumpCharge/Travel), Swim, Lateral, YawRate, Reloading, Ammo, Reduced |
| 3198-3290 | share / reload rise / low / ink colour → `SetGauge` 3283 |
| 3333 | `SetMapOpen(open)`: `Visible = not open` on ModeLabel, Top, **Crosshair**, InkTank, Killstreak, Minimap |
| 3374 | `SetInspecting`: only bumps the "Inspect [V]" cap; the crosshair stays (gun_inspect PLAN: "the crosshair stays") |
| 4676-4692 | `stepAimCrosshair` → `rig:SetPose(pose.Scale, pose.Shown, kick, red)` (only when `self._reticle ~= nil` and the Redesign aim is on) |
| 4902 | `_stepAim` (returns unless `Redesign`) |
| 5162 / 5174 / 5186 | `OnShot` → `Shot`; `OnHit(now, heavy)` → `Hit("head"/"hit")`; `OnSplat` → `Hit("kill")` |
| 5311-5344 | `Step`: … `_stepCrosshair` … `_stepAim` … `rig:Render(now, fading(gui))` last |
| 5348 / 5568 | `Reset` → `rig:Reset`; `Destroy` |

**Positioning:** the crosshair box is the template's `Screen.Crosshair` (200 × 200 at the centre, fit to width); the rig
root is at (0.5, 0.5) of it and **never moves** (no aim-point projection; GameplayScreen has no code that repositions
`Crosshair`). The aim ray is the camera's centre: `CameraController:GetAimRay()` = `renderedCFrame.LookVector` from
`AimSolver.aimStart` (`lobby_camera/code/new/…CameraController.lua` 796-799). Bullet magnetism / aim assist move the
aim point / camera, not the crosshair. ViewGun turns the FP gun toward this centre crosshair.

**Plugs in here:**
- `_stepCrosshair` 3182 → add `Speed` (horizontal studs/s), `FirstPerson` (0..1) and `View` to the Step input,
  read from new `options.Move` fields (§4). **low**.
- `_stepCrosshair` → hide the rig in 3rd-person-only or FP-only states with `rigCall(self, "SetVisible", v)` (unused
  API). **low**; note `SetMapOpen` toggles the whole `Crosshair` box (rig + arc) by `Visible`, so don't fight it.
- `OnHit` 5174 → accept a `predicted` flag for an instant FP tick (§5). **medium** (dedupe vs the server hit).

---

### 4.4 `StarterPlayer…UIController.MatchHud` (inputs + hit routing)
(src: `gameplay_hud_trythis/build/feed/code/MatchHud.lua`, 10-19)

| Line | What |
|---|---|
| 219 / 223 | `REDESIGN.Attribute = "Redesign"`; `HeavyHit = 60` |
| 377 / 397 | `redesignOn` (GameplayHUDScreen attribute `Redesign == true`); `hudFeedback(method, …)` (5-error cut-off). **OnShot / OnHit / OnSplat only reach the rig when `Redesign = true`** (the Trythis template is a clone of the live HUD that had it, inferred) |
| 845-864 | GameplayScreen options: `PredictedInk`, `Reticle` (= `WeaponController.GetReticleState`, live source only), `Move = MatchHud.moveOption(self)` |
| 1129 / 1160 | `_noteRefused`, `_hookInkRefusals` (EmptyClicked) → `GameplayScreen:OnRefused` (arc shake) |
| 1198 | `_gameplayCall` (no Redesign gate) |
| 1264 | `_hookInspect` → `SetInspecting` |
| 1318 | `heavyHit(zone, damage)` = `Zone == "Head" or damage >= 60` |
| 1347-1406 | `moveOption`: `{ Squid = GetForm()=="Squid" and not IsFlying(), Swim = clamp(speed/30, 0.4, 1) (squid only), Lateral = GetMoveVector().X, YawRate (deg/s, smoothed 12/s) }` |
| 1418 | `_hookFeedback`: `WeaponController.LocalShot` → `OnShot(now)` (every predicted shot) |
| 1870-1886 | `CombatFeedback` → EnemyBars:OnHit, CombatText:OnHit, and `OnHit(now, heavyHit)` unless Blocked or self |
| ~1890-1899 | `CombatantEliminated` with KillerId = me → `OnSplat(now)` |
| 2122 | `MatchHud.wanted`: GameplayHUDScreen + CombatTextScreen shown only while `allowed and not splatted` |
| 2159 | `viewerZoomed` (weapon `IsZoomed`) → CombatText dims (E2); nothing for the crosshair |
| 2638 | `gameplay:SetMapOpen(wanted[StageMapScreen])` |
| 2767-2769 | NO INK / RELOAD raised → `OnRefused` |

No FP input reaches the HUD today: MatchHud never calls `CameraController:GetFirstPersonBlend()` (exists, newest
CameraController 1044: `Follow` mode → `firstPerson.Blend`, else 0).

**Plugs in here:** `moveOption` 1358-1404 → add `Speed` (the velocity is already read, only in squid) and
`FirstPerson = options.Camera:GetFirstPersonBlend()`; `_hookFeedback` 1418 → connect `WeaponController.LocalImpact`
(ImpactInfo with `HitCombatantId`, `Predicted = true`) for an instant FP tick. **low** / **medium**.

---

### 4.5 Hit feedback: sources and everything drawn

**Server confirm:** remote **`CombatFeedback`** (s2c, `Shared.Networking.Remotes` 108: "Hit marker / kill confirm to
the attacker"), fired by `DamageService.DamageModel._sendFeedback` (mirror 621-650) to the attacker's player:
`{ VictimId, Amount, Killed, Blocked, Position (victim feet), Zone, Damage }` (`Types.Net` 244). The victim gets
`DamageTaken { AttackerId, Amount, SourcePosition, SourceKind }`. Kill = `CombatantEliminated`.
**Predicted (client):** `WeaponController.LocalImpact` (`ImpactInfo { Position, Normal, HitCombatantId?, Predicted }`)
fires the frame a local shot hits; used by FX splats and TeamOutline, **not by the crosshair**. The tester audit
(`tester_build/audit/DIGEST.md` 782) notes ticks/ding/numbers trail the hit by 150-250 ms for this reason.

| Feedback | Trigger | What / numbers | Code |
|---|---|---|---|
| Crosshair ticks + whole-rig tint + pose kick | CombatFeedback (not Blocked) / own splat | §1 (white / gold head-or-≥60 / red kill) | CrosshairRig `Hit`, GameplayScreen 5174-5192 |
| Sounds | CombatFeedback | `HitMarker` = sample "HitTick" 9117373573, UI bus, gain 0.48, max 4, min gap 0.06; `Headshot` (Zone Head) same sample ×1.55 pitch, 0.66; `HitImmune` (Blocked) "Immune" 9119072899, 0.4; kill: `SplatEnemy` = "KillConfirm" 9113263454, 0.45 | `AudioController.AudioCues` 83-99, `AudioConfig` (10-15) 124, 225-226 |
| Damage numbers | CombatFeedback | `CombatTextScreen` (HudText layer 9): one number per enemy beside it in the world (projected, HeadLift 2.6 studs), White / Gold (Zone Head) / Red (kill); hits add up with a pop; NumberHold 1.0 s, fade 0.3; kill hold 0.8, out 0.25; pool 8 | `gameplay_hud_new/build/callouts/after/CombatTextScreen.lua` 201-242, `OnHit` 655 |
| "+5p" points feed | own splat / assist | off while the GameplayHUDNew-layout HUD is bound (`SetPointsFeedEnabled`, 10-16 D12); the HUD's coin feed shows coins | same file header |
| "+Np" by the crosshair | — | removed 10-10 (`MatchScoreUpdated` no longer calls `ShowPoints`; `Crosshair.Points` stays hidden, InkWarning copies its label) | `crosshair_points_off/CHANGES.md` |
| World sparks | CombatFeedback | `HitSpark` (local ink sparks + drops) at Position + `InkHitBody` (volume 0.4 + min(0.45, dmg/260), pitch 0.8 at ≥ 60 else 1.05); Blocked → grey `ImmuneSpark` | `FXController` 1283, `FXConfig` 447-463, `FeedbackMap.bodyHit` |
| Kill flash | own splat | ScreenFx edge flash in local ink (Peak 0.5, Attack 0.04, Decay 0.45, Thickness 0.16 of the screen; own ScreenGui DisplayOrder 3, IgnoreGuiInset true) + FOV `KillPunch` 1.4 | `FXController` 752-771, `ScreenFx` 100-146, `FXConfig` 687-703 |
| Enemy outline flash | LocalImpact or CombatFeedback | brief solid red Highlight fill on the enemy | `CharacterVisualController.TeamOutline` header |
| Enemy HP bar | TargetHostile or CombatFeedback | `EnemyBars:OnHit` shows the bar at once | `EnemyBars` 182 |
| Incoming damage indicator | DamageTaken | `DamageArcs` on `Screen.IncomingShot.Indicator`: ring around the screen centre (RingRadius 67.5 design px on the HUDNew-era template, else 216), turned toward the source from the camera every frame, shooter's team ink (10-16 D21), JellyPop; holds 0.75 + 0.55 × intensity s, settles to 80 % over 0.5 s, lingers to 6 s, fades 0.55 s; follows the live attacker for 2 s; max 6 | `damage_indicator_linger/CHANGES.md`, `DamageArcs.lua` header |
| Hurt | DamageTaken | sound `Hurt` 0.7; ScreenFx HurtPulse; camera shake only at ≥ 40 dmg: clamp((d − 30)/220, 0, 0.4), HitPunch −0.6 | `FeedbackMap.hurtShake`, FXConfig Shake |
| Enemy-ink border | standing in enemy ink | goo rim in the enemy ink + hit goo | `crosshair_ink/CHANGES.md`, GameplayScreen HitInk |

**FXController.FeedbackMap** (mirror, 290 lines) is a pure world-event → feedback mapper (paint impact recipes, body-hit
volume/pitch, hurt shake, footsteps, shot cues by archetype); it has **no crosshair logic**.

**Not installed / history:** `hitpops/` (10-03) "+Np / Crit! / Kill!" pops for the old code-built `UIController.Hud`
widget path: never installed, and that widget layer (`Widgets.Crosshair`, `HitMarkerModel`) is gone from the 10-13 mirror,
so its `hud_edits.lua` anchors can't apply (inferred). `combattext/` (10-02, Group 317): built and reverted the same day;
replaced by the 10-07 CombatTextScreen. `crosshair_ink/` (10-07): the Classic reticle (72 px image 139561836166974) and the
vertical InkTank, now only the `Classic` rollback. `tester_build/sfx/bank/hitmarker.wav` (10-18) is a plan asset, not built.

**Plugs in here (FP hit markers):** `MatchHud._hookFeedback` → `WeaponController.LocalImpact` with a hostile
`HitCombatantId` → `GameplayScreen:OnHit(now, false, true)` → `rig:Hit(now, "hit")` at once; keep the server
`CombatFeedback` for head / kill / sounds / numbers, and skip the server tick if a predicted one fired < ~0.3 s before for
that victim. **medium** (blocked/invulnerable targets would tick falsely; spawn-protected = `Blocked` only server-side).

---

### 4.6 Crosshair settings (InkShot Settings, live since 10-15)
(src: `lobby_camera/code/mirror/…SettingsConfig.lua` 10-18; `settings_inkshot/build/crosshair/CHANGES.md`;
`settings_inkshot/build/code/new/SettingsInkShot.lua` 10-15)

| Key | Default / range | Effect (every class, shapes kept) |
|---|---|---|
| `CrosshairDot` | 3 / 0-10 | every dot × v/3 (0 hides) |
| `CrosshairWidth` | 3 / 0-10 | every line + ring width × v/3 (also sniper charge ticks, rocket notches/dashes, shotgun ring/ticks) |
| `CrosshairLength` | 8 / 0-30 | Rifle / Pistol bars × v/8, growing outward (gap kept); other classes ignore it |
| `CrosshairR/G/B` | 255 / 0-255 | base colour (hostile red, splat red, sniper gold still mix from it) |
| `CrosshairOutline` | true | back layer on/off (hit ticks too) |
| `CrosshairOutlineT` | 0.2 / 0-1 | back-layer transparency; with SoftEdge 0.2 draws as 0.74 (`edgeTransparency`) |

There is **no style / shape picker and no overall size or opacity setting**; the shape is always per gun. Hit ticks keep
their sizes and colours; the gauge / arc keep their own look. The rig follows `SettingsController` live (GetValue +
Changed). Switch: `UseSettings = false` on the CrosshairRig module or the Crosshair box. The Settings panel's preview =
`CrosshairPreview` (draws the real rig idle at match size: 200 / 269.76 of the Figma Preview box height; Pop ×1.25 /
0.18 s; `SetStyle` over the six names, its own `STYLES` list at line 34). `CameraView` ("Third" / "First") lives in the
same SettingsConfig.

**Plugs in here:** an FP-only crosshair option (e.g. `CrosshairFirstPerson` enum) = a new SettingsConfig field +
`SETTING_KEYS` (rig 443) + `lookFrom` + a row in SettingsInkShot. **medium** (profile schema / DataService validation,
the CrosshairSettings spec pins the 8 fields).

---

### 4.7 Hiding rules (what hides the crosshair today)

| State | Crosshair | By |
|---|---|---|
| Lobby / not deployed / results / vote | whole GameplayHUDScreen hidden | `MatchHud.wanted` (`allowed`) |
| Splatted (death screen) | whole HUD hidden | `wanted` (`splatted`) |
| Stage map / Super Jump map open (M) | `Screen.Crosshair.Visible = false` (rig + arc) | `GameplayScreen.SetMapOpen` 3333 |
| HUD entrance (intro / reland) | hidden until the "Reticle" pose shows | `SetPose(…, pose.Shown)` → Render 1865 |
| Squid form | **shown**, tilted 20° | rig |
| Gun inspect (V) | **shown** (tilt gated off) | `_inspecting` |
| Super Jump charge / travel | shown, tilt gated off (map open hides it while the map is up) | `_stepCrosshair` 3180 |
| ADS / zoom | **shown**; sniper brackets 97 → 70; no scope overlay exists anywhere (grep "scope" finds only WeaponConfig comments: sniper FOV 52° → 20° vertical) | |
| Reloading | arms at 50 % | rig |
| First person | **shown, identical** (no FP code in the HUD) | — |
| Quest banner | not covered (`CoverParts` = Top / Points / Leading) | QuestCompletedScreen |

ScreenPolicy has no crosshair rule: `GameplayHUDScreen = { Layer = "Hud" (DisplayOrder 8), Transition = "Fade" }`,
`CombatTextScreen` HudText 9, overlays 22, Toast 55 (`lobby_hud_new/build/code/ScreenPolicy.lua` 7-9, 88).

**Plugs in here (3P-only hiding):** a per-state rule in `GameplayScreen._stepCrosshair` → `rig:SetVisible`, not a
ScreenPolicy layer (the whole HUD shares one ScreenGui). **low**.

---

### 4.8 Sniper scope overlay (FP ADS): where it could live

Nothing exists. Candidates:
- `FXController.ScreenFx` (own ScreenGui `DisplayOrder 3`, `IgnoreGuiInset = true`, under the HUD at 8): a vignette /
  scope ring sized to the viewport, driven by `ReticleState.Zoom`, `Kind == "Charger"` and
  `CameraController:GetFirstPersonBlend()`. The HUD's rig brackets would still draw over it. **medium** (ScreenFx is
  FXController-owned; needs the weapon state there).
- A new runtime layer in the GameplayHUDScreen clone (like DamageArcs). **medium** (UiScreens fades own HUD
  transparencies; a full-screen layer must respect `still`).
- Hide `ViewGun` while scoped (CharacterVisualController.ViewGun). **medium**, not this area.

---

#### Unverified
- `Redesign = true` on the live Trythis ScreenGui (cloned from the HUDNew live HUD, which had it per
  `gameplay_hud_trythis/code_map/MAP.md` 75); without it OnShot / OnHit / OnSplat never reach the rig (no ticks / tint / kick).
- GameplayHUDScreen's `IgnoreGuiInset` / `ScreenInsets`: not in any local copy. If the inset is not ignored, the HUD
  centre sits half the top-bar inset below the viewport centre that the aim ray uses (matters most up close in FP).
- `Screen.Crosshair` Position exactly (0.5, 0.5) on the Trythis template: inferred from the docs ("200×200 at the
  centre", `Arc.Centre = (960, 540)`); the template script does not touch it.
- The Trythis template's `Reticle` image still exists (needed for `stepAimCrosshair` to call `SetPose`; inferred from the clone).
- DamageArcs `RingRadius` 67.5 on the Trythis clone (inferred from the HUDNew template).
- The arc has not been seen in an on-screen match (lead CHANGES: Studio stopped drawing; on-screen playtest owed).
  Older owed checks: sniper charge, RPG re-arm, shotgun / pistol in hand, hit / kill ticks live, touch layout.
- WeaponConfig / Spread / WeaponClient numbers are from the 10-13 mirror (+ 10-15 WeaponClient); a later gun or spread
  change would not be in this map.
- `AmmoModel.LOW_FRACTION` value (assumed 0.25 from the docs).
- Whether FP squid form exists (if the camera stays FP in squid, the 20° tilt applies there too).

#### Risks (FP + fast-movement rework)
- **Rig error = Classic fallback for the whole match** (`rigCall`): every new style needs its `counts` entry, and new
  inputs must be finite (`finite()` in GameplayScreen). Specs pin "six crosshairs" (`CrosshairRig.spec` 408) and
  `CrosshairPreview` / `STYLE_ORDER` lists: update them together.
- **Move bloom is new**: today walking never opens the crosshair (only air + firing). A fast-movement mode (slides,
  jump pads at 40 studs) will spend lots of time airborne → AK +34 px air bloom already; adding speed bloom can stack
  to `Max` (62) often. Tune per class.
- **Arc overlap:** the live arc occupies x 15.4..38.7, y −48.6..42.4 px right of centre; a RIVALS bracket at ±25-40 px
  or a bloomed Rifle arm (25 + up to 62) crosses it. Keep FP shapes left/right symmetric outside or inside that band.
- **Squid tilt in FP**: rotating the crosshair 20° about the centre is a 3rd-person read; in FP it may feel wrong —
  gate `Squid` with `FirstPerson` in `_stepCrosshair`.
- **Hit-marker latency** (server only, 150-250 ms) is more visible in FP; predicted ticks risk false positives.
- **Redesign gate**: feedback silently stops if a future template drops `Redesign = true`.
- **Fade ownership**: transparencies are written only when `still` is false; a scope overlay inside the HUD must follow it.
- **Keep the Figma looks**: the arc (`CrosshairConfig.Arc`, `GaugeStyle = "Arc"`), the soft-edge white parts (D23),
  team-ink gauge (D24) and hit colours (D22) are user picks; FP work should add per-view variants behind switches,
  not edit those blocks (owner-picks rule).

## 5. Movement — MovementController, PlayerConfig, slide, melee, jump pads, Super Jump, anti-cheat, bots, maps, IP

Read-only map of today's movement stack for the FP + RIVALS-style fast-movement rework. Units: studs, studs/s,
studs/s², s, degrees (unless noted). 1 INKWAVE m = 4 studs (WorldConfig.StudsPerMeter).

### 5.0 Copies used (newest live state)

| Script | Copy used | Date | Why |
|---|---|---|---|
| `StarterPlayer…Controllers.MovementController` | `lobby_camera/code/mirror/…MovementController.lua` | 10-18 | md5 identical to `gameplay_new_live/slide/after/MovementController.lua` (10-14, 48289 B), so unchanged 10-14 → 10-18 |
| `…MovementController.TestHooks` | `gameplay_new_live/slide/after/TestHooks.lua` | 10-14 | later `TestHooks.lua` files (teleport_inkshot, gameplay_hud_trythis) are **MapController.TestHooks**, not this one |
| `…MovementController.InterimInput`, `.DebugOverlay` | `weapons_redesign/code/mirror/` | 10-13 | no later copy |
| `ReplicatedStorage.Shared.Config.PlayerConfig` | `teleport_inkshot/build/camera-input/before/PlayerConfig.lua` | 10-16 | md5 identical to the 10-13 mirror and `live_fix_movement/after` (10-12) |
| `Shared.Movement.{MovementCore, KidMovement, SquidMovement, GroundModel, WallSwim, MovementTypes, CharacterDriver, AdminScale}` | `admin_dashboard/build/agents/movement/after/` | 10-14 | newest; later than the 10-13 mirror (admin SpeedScale/JumpScale added) |
| `Shared.Movement.{CharacterRig, GroundProbe, SquidForm, JumpPads, Facing, FormFit, Grates, MovementEnvironment}`, `Shared.Config.{JumpPadConfig, WorldConfig, FlyConfig}` | `weapons_redesign/code/mirror/` | 10-13 | no later copy |
| `Shared.Movement.Slide`, `Shared.Config.SlideConfig` | `gameplay_new_live/slide/after/` | 10-14 | pushed (slide CHANGES.md) |
| `ServerScriptService…MovementValidationService` + `.MovementValidator` | `gameplay_new_live/slide/after/` | 10-14 | newest (57066 / 30108 B) |
| `Shared.Config.SecurityConfig` | `settings_inkshot/build/rebind/after/SecurityConfig.lua` | 10-15 | only diff vs 10-13: `RequestSaveKeyBinds` in Ignore.Allowed |
| Melee: `Shared.Config.MeleeConfig`, `Shared.Weapons.MeleeMath`, `Shared.Characters.MeleeMotion`, `WeaponService.Melee` | `gameplay_new_live/melee/pull/new_*.lua` | 10-14 | = `new/` copies (pushed, melee CHANGES.md) |
| `SuperJumpService` + `.SuperJumpModel/.SuperJumpMath/.Adapter` | `weapons_redesign/code/mirror/` | 10-13 | no later copy |
| `Server.Bots.*`, `BotService` | `weapons_redesign/code/mirror/` | 10-13 | no later copy |
| `Shared.Config.BotConfig` | `remove_test_arena/delete/after/` | 10-18 | differs from 10-13 only in comments (TestArena → SpecArena) |
| `Shared.Maps.MapValidator.GeometryRules`, `Shared.Maps.MapConventions` | `weapons_redesign/code/mirror/` | 10-13 | no later copy |
| `Shared.Config.InputConfig` | `lobby_camera/code/mirror/` | 10-18 | newest |
| `Shared.Config.WeaponConfig` (move speeds) | `admin_dashboard/build/agents/weapons/pull/WeaponConfig.lua` | 10-14 | md5 = 10-13 mirror |

Check made: no movement / validator / bot / PlayerConfig copy newer than 10-14 exists anywhere under `reference/` except the
unchanged MovementController (10-18) and PlayerConfig (10-16).

---

### 5.1 Architecture in one paragraph

**Not a Humanoid controller.** The character is a custom velocity driver.
- The Humanoid is neutralised: `EvaluateStateMachine = false`, `AutoRotate = false`, and the default `Animate` script is
  destroyed (`CharacterRig.NeutraliseHumanoid` l.197, `ConfigureDescendant` l.370). The default PlayerModule controls are
  disabled (`MovementController disableDefaultControls` l.356).
- The HumanoidRootPart is a **Ball of diameter 3.04** (2 × Radius 1.52) whose bottom sits 1.4 above the feet. The root
  centre is at **feet + 2.92** (`CharacterRig.GetFeetOffset` l.112). Massless welded pieces form the form colliders:
  - kid: the root ball + a waist cylinder + a top ball, a capsule from 1.4 to 5.8;
  - squid: one 0.78-radius ball from 0.64 to 2.2.
- Each simulation step (**client: `RunService.PreSimulation`**, MovementController l.980; **bots: the server's
  PreSimulation at 30 Hz**, BotService l.1386), `CharacterDriver.Step` (l.253) does this:
  1. it folds the solver's contacts back into the motor (`_applyContacts` l.191);
  2. it runs the pure deterministic `MovementCore.Step` on a **feet-position motor**;
  3. it writes `root.AssemblyLinearVelocity = (target − root)/dt` (closed loop).
- Physics helpers on the root:
  - an anti-gravity `VectorForce` cancels Workspace gravity, so MovementCore's gravity is the only one;
  - a rigid `AlignOrientation` holds the body yaw;
  - while grounded, a vertical `LinearVelocity` "ground hold" (MaxForce = mass × 20000) makes edges push back like
    walls (`CharacterRig.AttachDriver` l.404).
- **The client owns its root.** The server only samples it at 30 Hz, validates it and pulls it back
  (MovementValidationService).
- **Bots run the same `CharacterDriver` + `MovementCore` on the server**, with server-owned roots (`root:SetNetworkOwner(nil)`,
  CharacterService l.390).

---

### 5.2 `StarterPlayer…Controllers.MovementController` (lobby_camera mirror 10-18 = slide/after 10-14, 1208 lines)

#### Key functions (line numbers in that copy)

| Function | Line | What it does |
|---|---|---|
| `readMoveVector` | 209 | `InputController:GetMoveVector()` (Vector2, x right, y forward), else the InterimInput WASD |
| `consumeJumpPresses` | 218 | counts `InputController.JumpPressed` fires since the last step (+ DevBridge jumps) |
| `computeWantSquid` | 258 | `SquidForm.WantsSquid`: squid held, "most recent press wins" against Fire within FireBuffer 0.16, weapon busy, locks |
| `worldMove` | 286 | **camera-relative, flattened**: `camera.CFrame.LookVector` with Y = 0 (falls back to UpVector when looking straight up or down), magnitude ≤ 1. Camera pitch never changes the move, so it is FP-ready |
| `aimYaw` | 314 | the camera look yaw (used only while fire-facing) |
| `tryPadLaunch` | 629 | jump pad: grounded on a pad → `MovementCore.ApplyImpulse` in the same step, `SuppressHardLanding`, `Jumped:Fire(false)` |
| `cameraFeetOffset` / `updateSlideDip` | 650 / 671 | slide camera dip through `CameraController:SetSubjectFeetOffset(default + dip)`, back to nil after |
| `stepSlide` | 689 | per-step slide driving: `Slide.WhyEnd`, steering, `driverInput.MoveSpeed = nil`, `SpeedScale = admin × Slide.SpeedScale(t)` |
| `handleEvents` | 752 | fires FormChanged / Jumped(swimJump) / **Landed(landSpeed)** / Dived / Emerged / LedgePopped |
| **`step(dt)`** | 777 | the per-frame body (below) |
| `Start` | 935 | connects `InputController.SlidePressed` → `TrySlide` (fallback key C only if the signal is missing), `PreSimulation`, F6 overlay |
| `SetWeaponMoveSpeed(speed?)` | 1027 | kid top speed while firing / charging / ADS (WeaponController calls it every update, l.1577 of `melee/live_after/WeaponController.lua`) |
| `SetWeaponBusy` | 1035 | blocks squid form |
| `CanFire` | 1060 | kid form + CanFire state + emerge delay 0.07 over + no locks |
| **`ApplyImpulse(velocity)`** | 1076 | generic velocity change at the next sub-step. **No external callers exist** (grep of the 10-13 mirror: no knockback anywhere) |
| `StartDodgeRoll(dir, dist, dur)` | 1093 | `MovementCore.StartRoll` (Dualies archetype only; no Dualies gun is in today's WeaponConfig, inferred from the Ivory arsenal swap) |
| **`TrySlide()`** | 1114 | `Slide.WhyNotStart` → flat impulse to `Slide.StartVelocity` → `RequestSlide` remote → `SlideChanged(true)` |
| `GetSlideCooldown` / `IsSliding` | 1155 / 1160 | |
| `SetControlLocked(locked, reason)` | 1165 | lock set (specials, menus, `MatchPhase` lock from `refreshMatchLock` l.374) |
| `SetFireFacing(s)` | 1177 | body faces the aim for `s` (WeaponConfig FireFacingTime 0.5; zoom FacingTime 0.15) |
| `GetVisualOffset` | 1185 | `motor.SmoothY` (visual step smoothing for puppet and camera, never physics) |
| `GetFacingYaw`, `IsFlying`, `GetState`, `GetVelocity`, `IsGrounded`, `GetGroundSample` | 1191 / 1197 / 994 / 998 / 1003 / 1009 | public API |

#### `step(dt)` order (l.777-844)
1. The server state decides: `serverOwned = not ClientRequestable`; `scripted = serverOwned and Speed == "Locked"` →
   `driver:SetPassive(scripted or dead)`.
2. `jumps = consumeJumpPresses()`; `locked = any lock or scripted`.
3. Admin fly (`AdminFly` attribute and not server-owned) → `CharacterDriver.StepFly` (FlyConfig Speed 40, Fast 110,
   Acceleration 8/s). Otherwise the next steps run.
4. `driverInput` = { `Move` = worldMove, `JumpPressed`, `MoveSpeed` = weaponMoveSpeed, `Locked`, `AimYaw` (only while
   fire-facing), `Squid` = wantSquid, `SpeedScale` = AdminSpeed, `JumpScale` = AdminJump }.
5. A running slide overrides `Move` / `MoveSpeed` / `SpeedScale` (`stepSlide`).
6. `tryPadLaunch`.
7. `current:Step(dt, driverInput)` → `handleEvents`.
8. Prediction: `setPredicted(motor.State)` + `maybeRequest` → `RequestCharacterState {Seq, State, ClientTime}`.
   - It is re-sent every `Prediction.ResyncInterval` 0.25 s while the server disagrees.
   - A `CharacterStateCorrection` backs that state off for `CorrectionBackoff` 0.3 s.
9. `updateCameraProfile` (`CameraController:SetFormProfile("Kid"|"Squid"|"Submerged")`), slide dip, swim wake (every 0.1 s
   above 4 studs/s), trace, overlay.

#### Signals
`StateChanged(new, old)`, `Jumped(swimJump)`, `Landed(landSpeed)`, `Dived`, `Emerged`, `LedgePopped`, `FormChanged(form)`,
`SwimWake(feet, vel)`, `SlideChanged(sliding)`.
- Consumers (10-13 mirror): FXController (l.2392-2396, plus the inline slide handler), CharacterVisualController
  (l.1252) and PuppetAnimator.
- **`StepEvents.HardLanded` exists but no signal fires for it.**

#### Small modules
- **InterimInput** (10-13): a TEMPORARY WASD + Space adapter, used only when `InputController.GetMoveVector` is missing.
  It is dead in practice.
- **TestHooks** (10-14): the Studio-only BindableFunction `MovementController.DevBridge`. Commands: State, Override {Move,
  Squid}, Clear, Jump, TraceStart / TraceRead, Slide. The snapshot carries Slide {Enabled, Active, Elapsed, Scale,
  ReadyIn, Count, LastEnd, LastRefusal, Dip, Input}, PadLaunches, AdminSpeed / AdminJump, Velocity, Speed and more.
- **DebugOverlay** (10-13): a TextLabel ScreenGui, F6. It also works in live games (tester DIGEST).

#### The movement "state machine" as built
`CharacterState` (`Shared.Types.CharacterState` l.127-155):

| State | Form | Speed profile | Who sets it |
|---|---|---|---|
| KidGround | Kid | Run | client-predicted, then requested |
| KidAir | Kid | Air | client |
| KidEnemyInk | Kid | EnemyInk | client |
| SquidDry | Squid | DrySquid | client |
| SquidSwimming | Squid | Swim (Submerged) | client |
| SquidWallSwimming | Squid | WallSwim (Submerged) | client |
| SquidAir | Squid | Air | client |
| SquidEnemyInk | Squid | EnemyInk | client |
| DodgeRoll | Kid | Roll | **server-owned** (adopted; driver stays active) |
| SuperJumpCharge / SuperJumpTravel | Squid | Locked | **server-owned, driver passive** |
| SpecialLocked / AdminLocked | Kid | Locked | **server-owned, passive** |
| Dead / Respawning | None | None | server, passive |

**Not states today:**
- **walk vs run** (one speed, analog stick scales it);
- **sprint, crouch, land**: a hard landing is a decaying weight `motor.HardLand`, not a state;
- **slide**: a client flag plus a server speed grant; the character stays KidGround;
- **jump-pad launch**: an impulse plus a server grant;
- **melee lunge**: there is **no lunge** (§7);
- **knockback**: the API only, never called;
- **mantle / vault**: none for kids (the squid `LedgePop` only), plus the kid *landing* ledge assist 1.4.

---

### 5.3 `ReplicatedStorage.Shared.Config.PlayerConfig` (10-16 = 10-12, frozen table)

#### Speeds and handling

| Key | Value | Notes |
|---|---|---|
| `Movement.Run.TopSpeed` | **24** | the only kid ground speed (walk = analog fraction) |
| Run `Accel` / `AccelIn` / `InKnee` / `OutKnee` | 280 / 0.5 / 6.4 / 0.28 | S-curve; simulated 0 → 99 % in **0.13 s** (inferred, my sim of `GroundModel.StepGround`) |
| Run `Brake` / `BrakeMin` / `BrakeKnee` | 232 / 0.4 / 8.8 | simulated 24 → 0 in **0.125 s, 1.28 studs** (inferred) |
| Run `TurnRate` | 859.4 °/s | × (1 + `SlowTurnBoost` 1.5 × slowness) near a standstill |
| `ReverseBrake` / `ReverseAngle` / `ReverseMinSpeed` | 312 / 126.05° / 2 | plant-and-reverse: vector braking through zero |
| `MinAccelFactor` | 0.22 | ease-out floor |
| `DrySquid` Top / Accel / Brake / Turn | **11.6** / 136 / 104 / 744.8 °/s | |
| `Swim` Top / Accel / Brake / Turn | **47.2** / 256 / 168 / 630.3 °/s | 0 → 99 % in 0.25 s, brake 0.32 s / 6.8 studs (inferred) |
| `Air.KidAccel` / `KidDecel` / `KidMinTargetSpeed` | **80** / 16 / 18.4 | air target = max(weapon MoveSpeed or 24, 18.4) × admin scale |
| `Air.SquidAccel` / `SquidDecel` / `SquidMinTargetSpeed` | 56 / 12 / 11.6 | squid air keeps max(11.6, current speed) (the "dolphin jump") |
| `EnemyInk.SpeedCap` / `Accel` / `Brake` / `ReverseBrakeMultiplier` / `JumpMultiplier` | **7.6** / 120 / 120 / 0.5 / 0.72 | kid and squid; 40 DPS, cap 80 per exposure, MinHealth 1 |
| `WallSwim.ClimbSpeed` / `ClimbAccel` / `ClimbBrakeMultiplier` / `SideSpeed` / `HugSpeed` | **30** / 184 / 1.6 / 20.8 / 4.8 | own-inked walls only |
| WallSwim near-top cap | √(2 × 100 × 0.82 × (1.68 + 1.2)) = **21.7** | `WallSwim.NearTopSpeed` |
| WallSwim `HopOffOutSpeed` / `HopOffUpSpeed` | 12.8 / 12.8 | |
| WallSwim `LedgePop` | Clearance 1.68, ForwardCarry 10, Gravity 82, MinRise 1, MaxCarriedClimbSpeed 26 | |
| Firing / charging / ADS | per gun, `SetWeaponMoveSpeed` (§3a) | replaces 24 as the kid ground top speed |

#### Jump, gravity, timers

| Key | Value | Derived (my sim at 1 ms, inferred) |
|---|---|---|
| `Gravity` | **100** | Workspace gravity is cancelled |
| `FallGravityMultiplier` / `ApexGravityMultiplier` / `ApexBand` | 1.2 / 0.82 / 6.4 | ×1.2 falling, ×0.82 while \|vy\| < 6.4 |
| `TerminalVelocity` | **160** | max fall speed |
| `JumpVelocity` | **33.6** | apex **5.69 studs** at 0.35 s, airtime **0.67 s**, landing 36.8 |
| `SwimJumpVelocity` | 37.6 | apex 7.11, airtime 0.75 s |
| enemy-ink jump | 33.6 × 0.72 = 24.2 | apex 2.97 |
| `JumpBuffer` / `CoyoteTime` | **0.13 / 0.12** | both exist |
| `FireBuffer` / `EmergeDelay` | 0.16 / 0.07 | squid ↔ fire arbitration |
| `HardLanding.SpeedThreshold` | **46** | a fall from about **8.9 studs** |
| HardLanding weight | clamp((v − 46)/24 + 0.5, 0, 1) | kid top speed × (1 − 0.28 × weight), recovers 0.16 s per weight |
| `IgnoreRespawnDrop` / `IgnoreSuperJumpLanding` | true / true | |
| `LandFxSpeed` / `LandingMaxRiseSpeed` / `LandingTolerance` | 12 / 2 / 0.08 | |
| `RollPeakFactor` | 1.5 | roll v = 1.5 × d/T × (1 − u²) |
| `Visual.SmoothOmega` / `SmoothClamp` / `GroundedSnapThreshold` / `LandingPopThreshold` | 24 / 2.8 / 0.24 / 0.14 | smoothY for visuals only |
| `Driver.ContactEpsilon` / `ResyncDistance` / `HeadOnCutoff` | 0.05 / **1.5** / 0.26 | a body more than 1.5 from the motor is adopted (server pull-backs land here) |

#### Body / collision (`Body`)

| Key | Value |
|---|---|
| `Radius` | 1.52 |
| `KidHeight` / `SquidHeight` | 5.8 / 2.2 |
| `KidBodyLift` = step height | 1.4 |
| `KidStepUp` / `SquidStepUp` | **1.4** / 0.96 |
| `StepDown` (ground stick) | **1.8** |
| `KidLedgeAssist` / `SquidLedgeAssist` (landing probe reaches this far above the feet) | 1.4 / 0.96 |
| `WalkableNormalY` | **0.68 → max walkable slope ≈ 47.2°** |
| `ClearStepThreshold` | 0.48 |
| `GroundFollowMinNormalY` | 0.35 |
| `FootProbeRadius` | 0.96 (9-ray ring) |
| `PushSeparation` / `PushVerticalWindow` | 2.58 / 4.8 |
| `GroundHoldMaxAcceleration` | 20000 |
| `FormFitMaxPush` / `FormFitSkin` / `FormFitRetryInterval` | 1.8 / 0.05 / 0.05 |
| `RailEaseSpeed` | 4.4 |

Characters never collide with each other (collision groups).

#### Facing (body yaw springs)

| Profile | Omega | MaxRate | MaxAccel |
|---|---|---|---|
| Kid | 20 | 716.2 °/s | 9740 °/s² |
| Aim | 36 | 1375 °/s | 21772 °/s² |
| Squid | 26 | 974 °/s | 14897 °/s² |
| Swim | 26 | 802.1 °/s | (squid accel) |
| Climb | 26 | 1031 °/s | (squid accel) |

- `FireFacingAfterShot` 0.5, `WhileCharging` 0.4, `WhileAimingSub` 0.3.
- Target choice: aim while fire-facing, else the move input (|move| > 0.2), else the velocity (> 2.4).

#### Health / ink tie-ins
- **Health:** Max 200. `RegenDelay` 1.3 s, `RegenRate` 44 HP/s, `RegenRateSubmerged` 120 HP/s (grounded swim only).
  `EnemyInk.RegenBlockTime` 0.4.
- **Ink:** `RefillSubmerged` 42/s, `RefillKid` 9/s after 0.9 s, `RefillSquidExposed` 4.5/s.
- All colour-gated: see §11 IP.

#### 3a. Weapon move speeds (`Shared.Config.WeaponConfig`, 10-14)

| Gun | Firing (`MoveSpeedFiring`) | ADS (`Zoom.MoveSpeed`) | Other |
|---|---|---|---|
| InkAK | 18.4 | 15 | |
| InkPistol | 21.6 | 17 | |
| SwellRoller | 17.6 | — | rolling 17.6, windup × 0.45, flick linger 0.25 |
| InkSniper | 7.2 | 11 | charging 16.8 → 7.2 (ramp 3) |
| InkShotgun | 17.6 | 17 | |
| InkBurstRifle | 18 | 14 | |
| InkRPG | 12 | 10 | |
| TidebucketSlosher | 16.8 | — | heave 11.76 |
| GyreSplatling | 13.6 streaming | — | charging 18 → 9.6 |

- `FiringLinger` 0.35 s: the firing speed holds this long after the trigger.
- These are absolute studs/s. They do **not** scale with `Run.TopSpeed`.

---

### 5.4 `Shared.Movement.*`: the integration step

#### `MovementCore` (admin after 10-14, 617 lines)

**Functions:**
- `newMotor` l.142, `applyForm` l.205 (instant form switch), `onLand` l.246 (hard-landing weight), `stepRoll` l.258;
- `integrate` l.330, `substep` l.438;
- **`Step`** l.533;
- `StartRoll` l.559, `CancelRoll` l.576, **`ApplyImpulse`** l.581 (adds to `PendingImpulse`), `Teleport` l.588,
  `GetVisualOffset` l.612.

**Clock** (`WorldConfig`):
- `dt` is cut to `MaxFrameDt` **0.2**;
- then it is stepped in equal pieces of at most `MaxStepDt` **1/24 s**;
- each piece is split into **2 sub-steps** when it is longer than `SubstepThreshold` **1/45 s**;
- positions are integrated with the trapezoid rule;
- so 15, 20 and 60 fps cover the same distance (live fix 10-12, `SlowFrames.spec`).

**Per sub-step (`substep` l.438-527):**
1. jump buffer (edge press → 0.13) and timers;
2. **the pending impulse** (an upward one leaves the ground and zeroes coyote; any impulse releases a wall);
3. form switch → `env.SetForm` (squid probes skip grates);
4. squid: `WallSwim.Probe` (attach, ledge pop, hop off, ink ran out);
5. horizontal: the roll, else the state handler's `Horizontal`;
6. coyote (0.12) + jump (`handler.JumpVelocity`, × √JumpScale for admin);
7. `integrate`:
   - **grounded:** no gravity; vy follows the ground plane; `GroundProbe` stick with up = StepUp 1.4 and down =
     StepDown 1.8 (rails too); otherwise `LeftGround`;
   - **air:** gravity with the multipliers, terminal 160; while vy ≤ 2 and not climbing, a landing probe runs from the
     highest point + ledge assist + 0.08 down to just below the feet (no tunnelling; catches ledges ≤ 1.4 above the
     feet) → `onLand`;
8. classify the state **after** the move (ink sampled at the new ground hit);
9. smoothY spring.

**No collision here:** walls and ceilings come from the Roblox solver through `CharacterDriver._applyContacts`.

#### Ground and air handlers

**`KidMovement`** (admin after 10-14):
- `TopSpeed(motor, input)` l.36 = `input.MoveSpeed or 24`, × the hard-landing slow.
- Handlers l.48-77:
  - KidGround = `GroundModel.StepGround(RUN, TopSpeed, enemy=false, scale)`;
  - KidEnemyInk = the same with `enemyInk = true`, jump × 0.72;
  - KidAir = `StepAir(80·boost, 16·boost, max(MoveSpeed or 24, 18.4) × scale)`.
- `Classify` l.80: grounded → Hostile ? KidEnemyInk : KidGround; else KidAir.

**`SquidMovement`** (admin after 10-14):
- Handlers l.47-99: SquidDry (DRY 11.6), SquidSwimming (SWIM 47.2, jump 37.6), SquidEnemyInk, SquidAir (keeps
  max(11.6 × scale, current speed)), SquidWallSwimming (`WallSwim.StepClimb`, no gravity, no jump).
- `Classify` l.102.

**`GroundModel`** (admin after 10-14):
- `SpeedScale(input)` l.56.
- `StepGround` l.83:
  - a speed magnitude S-curve toward `targetSpeed = vt × |move|`;
  - braking with BrakeMin + smoothstep;
  - plant-and-reverse beyond 126°;
  - heading slew at TurnRate (× 2.5 at rest);
  - enemy ink caps vt to 7.6 and accel to 120, brake 120;
  - admin scale × top speed, and accel / brakes × max(1, scale).
- `StepAir` l.153: vector `approach(velocity, input·target, accel·dt)`; without input, decel 16.
  - **There is no way to gain speed in the air above `target`** (max(24, 18.4)).
  - A 38.4 slide-jump with the stick held bleeds to 24 in about 0.18 s (inferred: 14.4 / 80).

**`WallSwim`** (admin after 10-14):
- `Probe` l.150: a ray at 1.2 above the feet, 2.92 long, along the input; a wall = |normalY| < 0.5; attach dot > 0.5;
  the relation must be "Friendly" (own ink).
- `StepClimb` l.229: climb 30 × into × |move|, side 20.8, hug to `Radius + 0.06`.
- `LedgePop` l.121: rise = max(1, top + 1.68 − feet), vy = max(√(2 × 82 × rise), min(climb, 26)), forward 10, lockout 0.3.
- `Release` l.140.

**`MovementTypes`** (admin after 10-14):
- `StepInput` = { Move, JumpPressed, MoveSpeed?, Locked?, Squid?, SpeedScale?, JumpScale? }.
- `Motor` fields l.106-138: Position (feet), Velocity, Heading, Grounded, Ground*, State, Form, JumpBuffer, Coyote,
  HardLand, SuppressHardLanding, SmoothY, Roll, PendingImpulse, Climb*.
- `StepEvents` l.77-96 (includes `HardLanded`, `LeftGround`, `LedgePopped`).

#### Driver and rig

**`CharacterDriver`** (admin after 10-14):
- `new` l.117; `_fitKid` l.164 (squid → kid needs room, FormFit).
- `_applyContacts` l.191:
  - grounded: removes only the into-wall part of the motor velocity (a horizontal push-out); a near head-on hit
    (< 26 % kept) stops;
  - air: adopts the solver's horizontal motion; a ceiling zeroes the upward speed.
- **`Step`** l.253: closed loop, re-synced only after a contact or more than 1.5 studs of drift; `MovementCore.Step`;
  `_syncCollider`; writes the velocity; ground hold; anti-gravity; `Facing.step` → `Align.CFrame`.
- `StepFly` l.407 (admin fly), `FlyVelocity` l.388.
- `SetPassive` l.514: scripted motion; `Teleport`s the motor on hand-back.
- Bots: replication write thresholds (`NetworkConfig.ServerDriverWrites`).

**`CharacterRig`** (10-13):
- collision groups: InkwaveBody / Visual / Squid / Grate / GratePass;
- `ConfigureCharacter` l.350, `SetColliderForm` l.323, `AttachDriver` l.404;
- `BuildBotCharacter` l.481 (a root ball only).

#### Probes, ink, rails, facing
- **`GroundProbe.Probe`** l.54 (10-13): 9 vertical rays (centre + 8 on a 0.96 ring) from `up` above to `down` below
  the feet; walkable normals only (≥ 0.68). The centre hit wins unless a ring hit is a clear step more than 0.48 above
  the centre plane. **Ledges:** the feet stay on a ledge until the whole footprint is off it.
- **`MovementEnvironment`** (10-13): workspace raycasts in the body's collision group.
  - `BindInk` l.56 wires `GroundRelation` / `WallRelation` to `PaintController:GetOwnerOnSurface` (client) or TurfGrid
    (bots).
  - `new` l.77.
- **`Grates`** (10-13): tags `Grate` / `Rail` → the `InkwaveGrate` group.
  - Kids stand on them; squids, shots and the camera pass through.
  - Rails: `RailProbe` l.176; feet snap to rail tops and ease back onto the centre line at 4.4.
  - `Watch` l.80 (server).
- **`FormFit`** (10-13): headroom ray + horizontal push-out ≤ 1.8, verified with GetPartsInPart. `TryKid` l.249.
- **`SquidForm`** (10-13): `FireWins`, `WantsSquid` l.55, emerge tracker.
- **`Facing`** (10-13): `selectKidTarget` l.71, `selectSquidTarget` l.90, `step` l.110 (angular spring, rate / accel
  clamps).

**Slopes and ledges summary:**
- walkable up to **≈ 47.2°**;
- grounded step-up **1.4**, step-down **1.8**;
- landing ledge assist **1.4**;
- walls (|nY| < 0.5) are solver contacts;
- a ledge above 1.4 hits the root ball and is held back by the ground-hold constraint (it can't ride up);
- **there is no kid mantle.**

---

### 5.5 Slide (`gameplay_new_live/slide/after`, 10-14; LIVE behind `SlideConfig@Enabled`)

#### SlideConfig

| Key | Value |
|---|---|
| `Duration` | **0.45 s** |
| `PeakScale` | **1.6** (24 → **38.4**) |
| `DecayPower` | 1 (linear back to × 1) |
| `Cooldown` | **1.6 s** start-to-start |
| `MinMoveInput` | 0.2 |
| `AllowOnEnemyInk` | false (enemy ink refuses or ends the slide) |
| `Steer` | true (at the run turn rate); pulling back ends it |
| `FallbackKey` | C (not bound: `InputController.SlidePressed` exists) |
| Input (InputConfig 10-18) | `Slide` = C + **LeftControl** / pad **LB** / touch SLIDE |
| `CameraDip` / `DipIn` / `DipOut` | **1 stud** / 0.08 s / 0.25 s |
| `Server.Cooldown` / `Server.LagSlack` | 1.3 s / 0.3 s |
| `Fx.SpeedLineBurst` / `InkKick` / `InkKickScale` | 0.6 / true / 0.8 |
| `Pose.Crouch` / `Lean` / `Rate` | 1 (pelvis drop 0.62) / −0.12 rad / 18/s |

There is **no friction parameter** and **no minimum entry speed** (only move input ≥ 0.2, grounded, kid form,
KidGround).

#### Slide.lua (pure, client + server)
- `IsEnabled` l.73.
- `WhyNotStart` l.88: Disabled, NoCharacter, Sliding, Cooldown, Passive, ServerState, Locked, Flying, Form, Squid, Air,
  Roll, EnemyInk, State, Still.
- `SpeedScale(t)` l.124 = 1 + 0.6 × (1 − t/0.45).
- `StartVelocity` l.133 = flat unit × 24 × admin × 1.6.
- `WhyEnd` l.143: Passive, ServerState, Locked, Flying, Squid, **Jump**, **Air**, Roll, EnemyInk, Reverse, Done.
  **A jump ends the slide.**
- `IsReversed` l.171, `StepDip` l.180.
- Server side: `validateRequest` (empty table), `WhyNotGrant` l.207, `GrantSpeed` l.219 = 38.4, `GrantSeconds` l.224
  = 0.45 + 0.5 + 0.3 = **1.25 s**.

#### How it moves
- The start is a flat `ApplyImpulse` to the start velocity; the character stays grounded.
- Each step after: `SpeedScale` = the decaying scale, `MoveSpeed = nil` (firing does not slow it), `Move` = the slide
  direction.
- GroundModel brakes the speed down toward the decaying target. Measured extra distance over running ≈ 3.2 studs
  (CHANGES); my sim gives 14.2 studs in 0.45 s, 3.4 more than running (inferred).
- Firing is allowed. Bots never slide.

#### Server
- `RequestSlide`: c2s, burst 4, 2/s. `MovementValidationService.onSlideRequest` l.342 grants when the server state is
  KidGround / KidAir and 1.3 s have passed since the last grant.
- `MovementValidator.GrantSlide(id, 38.4, 1.25, now)` l.630 raises `AllowedSpeed` to ≥ 38.4. The 0.5 s limit becomes
  38.4 × 1.3 + 6 = **55.9**.
- **The sustained 2 s cap and the air carry ignore it** (`allowedWithoutSlide` l.719).
- Refusals are silent. `RequestSlide` is **not** in `SecurityConfig.Actions.Ignore.Allowed`: an Ignored player's
  slides go ungranted.

#### Look
- FXController: speed lines + an ink kick.
- PuppetAnimator "Slide" pose, local puppet only. Remote players see no pose and there is no sound (tester DIGEST
  MOVE-6).

---

### 5.6 Jump pads (`JumpPadConfig` + `Shared.Movement.JumpPads`, 10-13; `jump_pads/CHANGES.md` 10-09)

#### Config

| Key | Value |
|---|---|
| Map convention | BaseParts in `<map>.Interactables.JumpBoost`, or tagged `JumpPad` |
| `LaunchHeight` | **40 studs** above the pad top (attribute override 1–200) |
| `ForwardSpeed` | 0 (attribute 0–120, along the pad's flat LookVector) |
| `Cooldown` | 0.3 s |
| `SuppressHardLanding` | true |
| `Validation.Margin` / `TouchDepth` / `TouchHeight` / `ColumnExtra` / `WindowSlack` / `RescanInterval` | 4 / 1.5 / 3 / 10 / 0.75 s / 2 s |

#### Math
- `RiseSpeedFor(40)` l.102 = **89.4 studs/s** take-off.
- `FlightTime` l.137 = **1.74 s** back to the pad's height. My sim: apex 40.0 at 0.91 s, **landing about 98 studs/s**
  (the config comment says 69).

#### Flow
- Client: `MovementController.tryPadLaunch` l.629. The impulse **replaces** vy and the run momentum is kept.
- Server: `MovementValidationService.notePads` l.285 runs before each player sample:
  - `JumpPads.Touches` (l.282) or `Enters` (l.291) the launch column calls `MovementValidator.GrantLaunch(id, rise
    89.4, Forward, Flight + 0.75)` (l.607);
  - while the grant lasts: the rise cap = max(48, 89.4), the vertical teleport budget uses it, Forward is added to
    `AllowedSpeed`, and Flight is not judged.

**Where they exist:** TestingMap only (6 parts, 15 × 3 × 6). Bots never use them.

---

### 5.7 Quick Melee (`gameplay_new_live/melee`, 10-14; LIVE behind `MeleeConfig@Enabled`): **NO LUNGE**

#### MeleeConfig

| Key | Value |
|---|---|
| `Damage` | 70 (3 hits from 200) |
| `Range` / `HalfAngle` | 2.6 studs (chest to the hurtbox surface) / 60° |
| `WindUp` | 0.25 s |
| `Cooldown` | 0.9 s |
| `InkCost` / `MaxTargets` | 0 / 1 |
| `Server.RangeSlack` / `AngleSlack` / `CooldownSlack` | 0.75 / 15° / 0.05 s |
| `Motion.Strike` / `Hold` / `Recover` | 0.07 / 0.08 / 0.28 |
| `Motion.HoldsTrigger` | 0.4 s (no shots) |
| MeleeMotion | Duration 0.68 s, StrikeAt 0.25 |
| Input | F / pad R3 / touch MELEE (`InputController.MeleePressed` → `WeaponController:TryMelee`) |

- **None of the melee files or the WeaponController melee hunks moves the character.** A grep for impulse, velocity
  and dash finds only the server's origin lead.
- **Server** (`WeaponService.Melee`): Submit → shape, clock, Seq, then `MeleeMath.judge`. The strike lands at
  max(start + 0.25, arrival).
  - Victims are rewound by the view delay.
  - The attacker's chest is also tried carried along its observed velocity, capped at `OriginLeadMaxDistance` 36.
  - A cooldown refusal is reported as `Weapon.FireRate` Low.
  - Others see the swing through the record attribute `MeleeAt`.

---

### 5.8 Super Jump (`SuperJumpService` + Model / Math / Adapter, 10-13)

#### Numbers (PlayerConfig.SuperJump)

| Key | Value |
|---|---|
| `ChargeTime` | **0.75 s** (squid, frozen, vulnerable) |
| Flight time | `FlightBase` 1.15 + min(`FlightExtraMax` 0.6, d × 1/320): **1.15–1.75 s** (`FlightDuration` l.56) |
| Apex | `ApexBase` 44 + 0.08 × d studs above the from → to line (`ApexHeight` l.62) |
| Arc | lerp(from, to, easeInOutQuad(k)) + up × sin(π × k^0.86) × apex (`PositionAt` l.122) |
| Kid form | at k > 0.82 |
| Invulnerable | flight + 0.2 |
| `TeammateOffset` | 4.4 |
| `LandingVelocity` | 48 down |
| `LandingGrace` | 1 s (movement checks) |
| `LandingSplatRadius` | 5.6 |
| `MarkerRadius` | 6.4 |
| `AllowPlayerCancel` | false |
| `RespawnPlanWindow` | 4 s |

- Speed, inferred: horizontal peak = 2 × d/T. A 350-stud jump (Tidewater is 352 long) takes 1.75 s: about 200 studs/s
  on average, about 400 at the peak, apex about 72 studs.

#### Flow
- `Submit` l.462 → charge → `_launch` l.522:
  - the state becomes SuperJumpTravel (Locked, so the client driver goes passive);
  - `Adapter.BeginScripted` **takes network ownership** (`SetNetworkOwner(nil)`).
- `Step` (Heartbeat) poses the root: `Pose(feet = PositionAt(k), velocity, yaw, collide = false)`. There is no
  collision in flight.
- `_land` l.583: `EndScripted` gives ownership back with a 48 down velocity, KidAir, `GrantGrace(1 s)`.
- The client never hard-lands after SuperJumpTravel (`onServerStateChanged` l.427).

#### Camera
- `CameraController:SetFlightMode` (l.961, called by MapController): +4.8 boom, +6 FOV.
- **`FirstPerson.wanted` (l.99) returns false while the flight is active** (and in any squid profile), so the camera
  stays third person (lobby_camera mirror 10-18).

---

### 5.9 Anti-cheat: `MovementValidationService` + `MovementValidator` (slide/after 10-14)

#### Loop
- `Heartbeat` accumulator at **`WorldConfig.ServerTickRate` 30 Hz** (l.428), then `sampleAll`.
- Per combatant, `observe` l.303:
  1. `notePads` (players);
  2. a server ground sample (the same 9-ray probe, cast from the root centre, ink from TurfGrid);
  3. squid support probes;
  4. `validator:Observe(id, now, root.Position, sample, state)` (l.882);
  5. → a pull-back (`pullBack` l.271: `root.AssemblyLinearVelocity = 0; root.CFrame = rotation + target`; this
     replicates to the owner, and the client driver adopts it as > 1.5 studs of drift);
  6. → or a state demotion (`CharacterService:SetState`).
- Bots are server-driven: they are never pulled back (only a base-field put-back), never Flight-demoted, but still
  sampled.

#### Caps (`MovementValidator.CapFor` l.201; envelope = cap × `SpeedTolerance` 1.3 + `SpeedSlack` 6)

| State profile | Cap | 0.5 s window limit | Sustained 2 s limit (cap × 1.3, floor run) |
|---|---|---|---|
| Run (KidGround) | 24 | **37.2** | **31.2** |
| Air (Kid / SquidAir) | max(24, 18.4, 11.6) = 24, + the carried ground envelope ≤ 2.5 s (`AirCarrySeconds`) | 37.2+ | 31.2 (61.4 over friendly ink) |
| EnemyInk | 7.6 | 15.9 | 31.2 (floor) |
| DrySquid | 11.6 | 21.1 | 31.2 (floor) |
| Swim | 47.2 | 67.4 | 61.4 |
| WallSwim | √(30² + 20.8²) = 36.5 | 53.5 | 47.5 |
| Roll (DodgeRoll) | `RollMaxSpeed` 64 | 89.2 | 83.2 |
| Locked / None | not checked | — | — |
| + `GrantSlide` | ≥ 38.4 for 1.25 s | 55.9 | not lifted |
| + `GrantLaunch` | + Forward speed; rise cap 89.4 | | |

#### Every knob

**`PlayerConfig.Movement.Validation`:**
- History 2.5 s; `SpeedWindow` 0.5 s; `SpeedStrikes` **2** consecutive windows before a report;
  `RecentStateWindow` 1.5 s (momentum from the previous state's cap).
- `MaxRiseSpeed` **48**: a rise limit of 68.4 averaged over 0.5 s.
- `TeleportSlack` **16** studs; `TeleportHighFactor` 3.
- Stalls: `MaxStall` **3 s** (root moving when it froze), `TrustedStall` 1 s (idle root), `StallMoveSpeed` 4.
- `DropRepeatWindow` 10 s.
- Sustained check: `SustainWindow` 2 s, `SustainTolerance` 1.3.
- `RollMaxSpeed` 64.
- Flight: `HoverTime` 1.5 s, `HoverMinHeight` 3, `HoverMaxDrop` 1.
- Grounded rules: `GroundedTolerance` 1.2; `GroundedStateLeniency` 6; `RecentGroundedWindow` 0.5; `ProbeLength` 64;
  `GroundContactTime` 0.35.
- Spawn: `SpawnGrace` 1.5; `SpawnGraceMax` 8; `SpawnGraceTail` 0.3.

**`PlayerConfig.Squid.Validation`:** InkRecentWindow 0.4, InkLookahead 0.3 (6 samples), InkProbeDepth 6, WallReach
1.5, 8 directions, StateTimeout 0.75.

**`SecurityConfig.Validation.Movement`:** DistrustSeconds 2, CorrectionHold 1, SpawnGraceCap 3, ClientBootGraceCap 20,
AirCarrySeconds 2.5, FrozenSeconds 1, HandBackGrace 0.3.

#### Checks, in `Observe` order
1. **Base field**: inside another team's BaseZone → pull back to the last point.
2. **Exempt / grace**: grace windows, `SetExempt` reasons, Locked states → not judged. A displacement no locomotion
   explains during grace only distrusts.
3. **Teleport** (`_teleportRatio` l.824):
   - budget horizontal = max(AllowedSpeed, 47.2) × 1.3 × elapsed + 16; up = riseCap × 1.3 × elapsed + 16;
     down = 160 × elapsed + 16;
   - elapsed is capped at 3 s (a stalled, moving root) or 1 s (an idle root);
   - at 30 Hz that is about **18 studs per tick**;
   - over budget → `Movement.Teleport` Medium, or High above 3×, + **pull-back** + distrust + flag drop.
4. **Speed** (0.5 s window): average horizontal above the limit for 2 strikes → `Movement.Speed` Low, or Medium above
   2× (Medium distrusts). **Reported, not pulled back.**
5. **Rise**: above 48 × 1.3 + 6 (or the launch rise) → `Movement.Speed` Medium "rising".
6. **Sustained** (2 s, players only):
   - average horizontal above max(the window's per-point `Allowed` without the slide grant, 24) × 1.3 → **pull back
     to the window start**, `Movement.Speed` Medium, flag drop;
   - friendly ink under or ahead lifts the per-point cap to 47.2.
7. **Flight**: airborne more than 3 above the ground for 1.5 s without dropping 1 stud (not WallSwim, not launching,
   not frozen for 1 s) → `Movement.Flight` Medium + distrust.
8. **Ink states** (`_checkInkState` l.769): an unsupported Swimming / WallSwimming for 0.75 s, KidGround on enemy ink,
   or Air while grounded → `Movement.State` Low + demote.

#### State requests (`ValidateStateRequest` l.1228)
- Grounded states: within 6 studs of the ground, grounded within 0.5 s, in grace, or touching down within 0.35 s.
- Submerged states need friendly ink; WallSwim needs a friendly wall; KidGround is refused on enemy ink after 0.75 s.

#### Grants and exemptions

| API | Where | Effect |
|---|---|---|
| `GrantGrace(id, s)` | Service l.582 | no checks for `s` |
| `GrantLaunch(id, rise, speed, s)` | Validator l.607 | rise cap, speed add, no Flight |
| `GrantSlide(id, speed, s)` | Validator l.630 | AllowedSpeed floor; not sustained or air carry |
| `SetExempt(id, on, reason)` | Validator l.659 / Service l.594 | reasons "AdminFly", settle, **"AdminSpeed" / "AdminJump"** |

- The AdminSpeed / AdminJump exemptions come from `AdminService.PowerEffects` l.253: a fully exempt admin, not a
  scaled envelope.
- `CheckNow(id)` l.572; `GetSpeedEnvelope(id)` l.559 = AllowedSpeed × 1.3 + 6. WeaponService uses it (B1: replicated
  velocities above it are "not real").
- `IsTrusted` / `ShouldDropCarried` (flags), `GetTrustedPosition`.

#### What a violation costs (`SecurityConfig`, 10-15)
- Reports go to `SecurityService:ReportViolation`, then the suspicion score: severity weights Low 1 / Medium 4 /
  High 10, half-life 60 s.
- Classes:
  - `Movement.Speed`, `Movement.BaseField`: Noise × 0.5, cap 25, **LagArtefacts (never promoted)**;
  - `Movement.State`: Lag × 0.5, cap 15;
  - **`Movement.Teleport`, `Movement.Flight`: Plausibility × 1, Hard (evidence)**.
- `NonEvidenceCap` 45.
- Ping discount from 200 ms to 500 ms (× 0.25); JoinGrace 20 s.
- Levels: Watch 20 → Throttle 50 → Ignore 90 → **Kick 140 (needs 60 hard)**.
- **Live only:** `EnforceInStudio = false`; kicks never happen in Studio.
- `Ignore.Allowed` keeps `RequestCharacterState` and `AimUpdate` flowing. It does not list `RequestSlide` /
  `RequestMelee`.
- In-game enforcement is the **pull-back (rubber-band)** plus distrust (no flag pickup or capture for 2 s, a carried
  flag drops on hard cases).

#### Live fixes 10-12 (`live_fix_movement/CHANGES.md`, `live_audit_2026-10-12/FIXES.md`)
- **Stall tolerance:** a moving root may catch up 3 s of motion (swim: 200 studs).
- **Flag drops:** only on teleport, flight, a base field, a sustained pull-back, or a 2nd Medium within 10 s.
- **Sustained over-speed pull-back:** "Kid 1.5× (36) pulled back after about 1.2 s".
- **Slow devices:** MovementCore stepped in pieces.
- **Persistent characters:** `CharacterService.KeepStreamed` sets `ModelStreamingMode = Persistent` on bot and player
  models (live_fix_streaming).
- **Security:** `LagArtefacts`, `NonEvidenceCap`; `Ignore.Allowed` + RequestCharacterState.

---

### 5.10 Bots (`Server.Bots.*`, BotService; 10-13 mirror, BotConfig 10-18)

#### Movement
- **Own driver:** `BotBody` (Step l.163) runs `CharacterDriver.new(model, root)`, the same MovementCore at **30 Hz**.
  - `BotConfig.Tick.Rate` 30, `MaxDt` 1/15; the brain runs every 2nd tick; 4 ms CPU budget.
  - It requests states through `ValidateStateRequest` like a client.
  - The same speeds as players: run 24, swim 47.2, weapon `MoveSpeed` while firing.
- **Bots never slide and never use jump pads.** Bots never sprint (nothing to sprint with).

#### Pathing: `Navigator` + PathFinder + NavGrid (own A*, not Roblox PathfindingService)
- **NavGrid** (`BotConfig.Nav`): cell size 4, WalkStep 2, **`JumpMax` 5** (the map attribute **`BotJumpMax`** replaces
  it: TestingMap 6.4), DropMax 24, climb edges ClimbReach 5.2 (wall-swim up own-inked walls).
- **`Navigator.Request`** l.124: incremental A* with a shared budget of 900 expansions per tick.
- **`Steer`** l.268:
  - waypoint radius 2.4, −7.2 < dy < 3.6;
  - look-ahead to the farthest of the next 6 nodes in a fat line of sight;
  - jump on jump edges (> 1.6 higher, < 6.4 away);
  - separation within 5.6.
  - **Corner fix** (10-09, l.287-300): standing on a later look-ahead node counts as passing the earlier ones.
- **`Smooth`** l.420: heading slew ≤ 11 rad/s, magnitude ease 14/s.
- **`EdgeGuard`** l.448: never steers into the sea.

#### Aim (`AimModel`, `BotConfig.Difficulties`)
- Lead = target velocity × `LeadTime` (l.148: distance / projectileSpeed, default 120; Charger 0; Slosher windup +
  d/(0.88 × speed)).
- **The lead is HORIZONTAL only** (`AimPoint` l.160 keeps feet.Y + 3.4 kid / 1.2 squid).
- Target velocity = the replicated `root.AssemblyLinearVelocity` (BotService l.669), low-passed with `TrackingLag`
  (Chill 0.3 s, Fresh 0.15, Fierce 0.06).
- Aim spring: AimOmega 9 / 13 / 18 and turn caps **7 / 10 / 14 rad/s** (pitch × 0.7).
- Reaction 0.55 / 0.32 / 0.17 s; AimError 0.11 / 0.06 / 0.03 rad. The default difficulty is Fresh (nothing changes it
  live: DIGEST BOTS-2 / BOTS-3).

#### What fast player movement means for bots (inferred)
- Higher and more erratic horizontal speed means larger lead error with the 0.06–0.3 s tracking lag.
- Vertical motion (jumps, grapple, launches) is never led, so jumping players dodge bots more.
- At close range a 40 studs/s strafe at 5 studs needs about 8 rad/s of yaw, above the Chill cap of 7.
- **Open bug:** bots trigger `Movement.Flight` false positives ("airborne 3.9 s, 5.7 studs up") — DIGEST BOTS-4 /
  MOVE-2.

---

### 5.11 Maps

#### Rotation (RotationConfig, `remove_test_arena` 10-18)
- **TidewaterPlaza** (TDM, CTF; about **200 × 352 studs**, floor top y = 0, sea kill below −5.8).
- **TestingMap** (TDM, CTF; MinTeamSize 10):
  - floor y ≈ 119.4;
  - flags on 15-stud platforms (wedge ramp to a 9-stud deck, then a 6-stud step);
  - the 6 JumpBoost pads; upper decks 152–183 reachable by pad only;
  - **23 known validator geometry errors**.
- Test Arena was deleted; specs use `DevTools/MapBuilders/SpecArena`.
- The boot map is Tidewater. MaxPlayers 20, MinTeamSize 5.

#### Geometry rules (`MapValidator.GeometryRules`, `MapConventions.Limits`, 10-13; `new_map/PLAN.md`)

| Rule | Value |
|---|---|
| Ramps | ≤ **24°** (`MaxRampAngle`; production error / test-map warning) |
| Faces 47°–60° | always an error (`UnwalkableSlope`: not walkable, not a wall) |
| Wall | \|nY\| < 0.5 (> 60°) |
| Paintable ramps | must be **WedgePart** |
| Walk step | ≤ 2 (nav) |
| Jump up | ≤ 5 (nav / reachability) |
| Kid headroom | > 5.6 |
| Spawn pad | 17.6 × 0.4 × 17.6, pads > 33.6 apart |
| Layout sizes (PLAN) | kid cover 5.6, sight walls 10–12, sea rails 4.2, centre piece about 11, spawn deck +8.8–12.8 |
| Corridor widths | **not specified**; the nav clearance ring is 1.6 (body 1.52) |
| Symmetry | 180° about the MapBounds centre |
| Minimap | MapBounds ≤ 1024 |

#### Tags and folders a new mechanic would follow
- `Keys.Tags`: PaintSurface, SpawnPoint, KillVolume, ObjectiveMarker, BotNode, MapBounds, NoPaint, **Grate, Rail**,
  BaseForcefield, BaseZone.
- `JumpPadConfig.Tag` "JumpPad" + the folder `Interactables.JumpBoost`.
- `MapConventions.Folders`: Geometry, Spawns, Volumes, Objectives, BotNodes, Decor, TeamForcefields.
- **A grapple point or a vault / mantle ledge would need a new tag** (e.g. `GrapplePoint`, `Mantle` / `NoMantle`) or a
  folder `Interactables.GrapplePoints`. The shared module would copy the `JumpPads.Collect` / `Active` pattern (cached
  per `Workspace.ActiveMap`, rescanned every 2 s), with a `MapValidator` rule file (like `GrateRules`) and a NavBuilder
  edge for bots.

---

### 5.12 IP constraints on movement (`ip_safe_redesign/PLAN.md` 10-12; D1–D9 still open per memory)

**A new movement system must avoid:**
- **Anything that changes movement or look by the paint colour under you** ('492, '767): faster in own ink, slower in
  enemy ink, climbing only own-inked walls, hiding in ink. Today: Swim 47.2, WallSwim, EnemyInk 7.6 and
  `RegenRateSubmerged` are all **H**.
- **A button that changes form while on your own colour** ('986): today's squid button (Shift / LT / touch SQUID).
- **Charge-and-launch up an inked wall** ('991 / '666), **a direction-reversing jump out of hiding** ('265). Not built:
  don't build them.
- **Respawn → overhead map → pick a teammate to land on** ('698 family): Super Jump planning on the death screen.
  The mid-match Super Jump map is a "map family" medium risk.
- **Ink rails you paint yourself** (rejected: "faster on own colour").

**Recommended direction ("ink is ammo, not a road")**, the D1 / D2 / D6 recommendations:
- **Ink Surge**: a stamina slide on any surface, on the Shift key.
  - Stamina 0–100: drains 30/s, refills 35/s after 0.6 s, needs ≥ 20 to start.
  - A burst to about 40 settling to about 32 over 0.8 s; a slide-jump keeps horizontal speed; no shooting while
    sliding; the squid 2.2 collider.
  - Rollback switch `PlayerConfig.Movement.Style = "Surge"` / `"Classic"`.
- **Wall-run (≤ 1.0 s) + mantle (≤ about 6 studs)** on any wall, reusing `LedgePop` and the ledge assist.
- **Launch pads** instead of Super Jump; an optional **Ink Grapple** ability (option D, "far" from the patents);
  **Camo** for hiding.
- RIVALS-style sprint, slide, dash and grapple are "far" **as long as nothing is gated by paint colour or a form
  change**.

---

### 5.13 Plugs in here

| Feature | Client hook (file → function → what to add) | Server validation to extend | Risk |
|---|---|---|---|
| **Sprint** | Input: a new `Sprint` action in `InputConfig.ACTIONS`. **LeftShift / RightShift is Squid**, pad L3 = Zoom toggle, R3 = Melee, LB = Slide; LCtrl is the Slide spare; Z is reserved for Ability 2. `MovementController.step` l.811-818: a `driverInput.Sprint` (new `DriverInput` / `StepInput` field in CharacterDriver l.60 / MovementTypes l.64, copied in `CharacterDriver.Step` l.288-294) → `KidMovement.TopSpeed` l.36 returns the sprint speed when `MoveSpeed == nil`. Also lift the KidAir target (l.72), or air steering drags it back to 24 at 80/s². **Don't reuse `SpeedScale`**: the admin and `stepSlide` (l.716) own it | `MovementValidator.CapFor` l.201 ("Run" = 24) and the sustained floor at `Observe` l.1020 (`max(allowedWithoutSlide, Run.TopSpeed)`). A sprint above **31.2 sustained** is pulled back after about 1–2 s. Either a new client-requestable `CharacterState` (e.g. KidSprint, profile "Sprint") + `CharacterState.Info` / transitions + a `CapFor` branch, or raise `Run.TopSpeed` (that lifts Run / Air caps, `Slide.GrantSpeed`, `Slide.StartVelocity` and **bot speed** at once). `FASTEST_LOCOMOTION` l.174 (47.2) only matters above 47.2 | **high** (pull-backs feel like lag; touches the shared core used by bots) |
| **Faster slide / slide-hop** | `SlideConfig` (PeakScale, Duration, Cooldown); `Slide.WhyEnd` l.143 ends on `Jumped`. To carry slide speed into a hop, add an air-target floor that decays (e.g. `StepInput.AirCarry`) read by `KidMovement` KidAir l.65-76; `MovementController.stepSlide` l.689 / `TrySlide` l.1114 | `Slide.GrantSpeed` / `GrantSeconds` scale on their own, but `allowedWithoutSlide` l.719 keeps the slide out of the **air carry** (`_noteState` l.734) and the **sustained cap**. A chained slide-hop averaging > 31.2 over 2 s is pulled back. Extend `GrantSlide` l.630 with an air-carry / sustain allowance, bounded by the server cooldown 1.3 | **high** |
| **Air strafe** | `GroundModel.StepAir` l.153 / KidAir handler l.65: today a vector approach to input × max(24, 18.4) at 80; no speed gain possible. A Quake / RIVALS air-accel model goes here (the kid profile only, or a new `Air.KidStrafe*` in PlayerConfig) | Air cap 24 → 37.2 / 0.5 s, sustained 31.2, carry 2.5 s. Any gain needs a `CapFor("Air")` change or a grant | **medium-high** |
| **Mantle / vault** | Today only the landing ledge assist (1.4 above the feet, `MovementCore.integrate` l.402-432) and the squid `WallSwim.LedgePop` l.121. Add a kid ledge probe in `MovementCore.substep` (after `handler.Horizontal`, before `integrate`, l.491-520) using `env.Raycast` like `LedgePop`, or detect "blocked by a wall" from `CharacterDriver._applyContacts` l.191 and set `motor.Velocity` / `ApplyImpulse` (l.581). Fire a new `Mantled` StepEvent → a MovementController signal | Rise limit 48 × 1.3 + 6 = 68.4 average over 0.5 s, and the per-tick up budget about 18. A 6-stud mantle in 0.3 s (20 studs/s) passes. `ValidateStateRequest` grounded leniency 6. If faster, use `GrantLaunch(id, rise, 0, s)` | **medium** |
| **Dash ability** (RIVALS) | Reuse `MovementController:StartDodgeRoll` l.1093 → `MovementCore.StartRoll` l.559 (owns horizontal velocity, v = 1.5 × d/T × (1 − u²), gravity kept, forces kid form), or a flat `ApplyImpulse` like `TrySlide` | The roll precedent: `WeaponService.submitDodgeRoll` (melee/live_after l.1763) sets the server-owned **DodgeRoll** state (Roll cap 64 → 89.2). For a generic ability: a new remote like `RequestSlide` → `MovementValidationService` handler → a `GrantSlide`-style `GrantDash` (or `GrantLaunch` with rise 0); `SecurityConfig` remote rate limit + `Ignore.Allowed` decision | **medium** |
| **Grapple** | A new motor mode: per-step pull velocity through `ApplyImpulse`, or a driver mode like `StepFly` (`CharacterDriver.StepFly` l.407, the body as truth) / `MovementCore.Roll`. The hit point from a camera ray (FP aim) to tagged `GrapplePoint` parts (JumpPads-style module) | Reuse `MovementValidator.GrantLaunch` l.607 (rise cap, speed add, **Flight off**) from a new `RequestGrapple`. The server re-raycasts to the tagged point. Mind the teleport up budget (riseCap × 1.3 × dt + 16) and that `GrantLaunch` ends on `Reset` | **high** |
| **FP landing dip / camera drop** | `MovementController.handleEvents` l.752 already fires `Landed(landSpeed)` and `Jumped(swim)`; add `HardLanded(weight)` (StepEvents has `HardLanded`, `motor.HardLand`), `LeftGround`, a slide start / end (`SlideChanged` exists), `LedgePopped`. `GetVisualOffset()` (smoothY) is the step smoothing. Third person already dips in `CameraController.FollowRig` l.258-269 (CameraConfig DipMinSpeed 16, 0.045 / stud/s, max 1.8, ω 13, ζ 0.82, clamp −1.2..0.48), from its own probe. The slide dip reaches FP because `FirstPerson.stepEye` builds the eye from `feet` (`Subject.feetPosition(root, feetOffsetOverride)`) + EyeHeight 3.45 (inferred) | none | **low** |
| **FP body facing** | `MovementController.step` l.815 sets `AimYaw` only while fire-facing; in FP set it always (or a new "FP" facing profile in `Facing.selectKidTarget` l.71) so remote puppets face the aim while strafing | none | **low** |
| **Quick-melee lunge** (does not exist) | `WeaponController` `tryMelee` → `MovementController:ApplyImpulse` (flat, as `TrySlide`) | `WeaponService.Melee` already carries the attacker's chest along its observed velocity (≤ 36 studs); a lunge above 37.2 needs a `GrantSlide`-style grant | **medium** |

#### Phone / touch implications
- **Touch:** 9 round buttons in the right cluster (`TouchConfig` BUTTON_ORDER Fire, Squid, Jump, SubWeapon, Special,
  Reload, Zoom, Melee, Slide) plus Inspect, Emote, Map, Settings, Board.
  - A Sprint, Dash or Grapple button crowds it further. Auto-sprint on full stick deflection (`Gamepad.MoveOuterDeadZone`
    0.95 exists for pads) avoids a button.
  - The thumb conflict is already known: Squid (hold) and Jump share the right thumb, so swim jumps are lost on touch
    (DIGEST MOVE-4).
- **Keyboard:** Shift = Squid (Windows Sticky Keys risk, MOVE-5). A Shift-sprint means moving squid (or adopting Ink
  Surge on Shift as the IP plan says).
- **Slow devices:** 15–20 fps keep full speed (pieces of 1/24 s, frame cap 0.2 s). The probes run per sub-step; faster
  speeds mean longer per-sub-step travel (at 48 studs/s about 1 stud per sub-step at 60 fps, about 0.8 at 15 fps with
  4 sub-steps; inferred).
- **First person is Studio-only today** (`CameraConfig.FirstPerson.StudioOnly = true`, 10-18), so FP on phones is
  untested.
- Only keyboard keys are rebindable (`Shared.Input.KeyBinds`).

---

#### Unverified
- Live Studio state after the copy dates:
  - MovementController 10-18;
  - MovementCore, Validator and Slide 10-14 (no later pulls exist; Rojo / InkSync could have overwritten Studio-only
    edits, a known risk);
  - Bots, SuperJump and the maps 10-13.
- Whether `SlideConfig@Enabled` / `MeleeConfig@Enabled` are still true; the slide's live checks were owed (no playtest
  in slide CHANGES).
- Jump-pad landing speed: my sim gives about 98 studs/s for the 40-stud fall; the `JumpPadConfig` comment says 69.
- Nav and validator "walk step ≤ 2" (NavGrid WalkStep, PLAN) vs the code's grounded `KidStepUp` 1.4. A 1.4–2 stud step
  may need a jump in practice (inferred from `GroundProbe` up = 1.4 plus the ground-hold constraint).
- Whether the `FollowRig` landing dip applies in first person, and the frame order between PreSimulation (movement) and
  the render-step camera (one-frame lag, inferred) — the camera map should confirm.
- The user's IP picks D1–D9 may be recorded in the Claude Doc (memory `ip-risk-review`), not in PLAN.md.
- Whether any live gun still uses the Dualies dodge roll (no Dualies entry in WeaponConfig, inferred).
- Simulated timings (accel 0.13 s, brake 0.125 s, apex 5.69, slide +3.4) are my re-implementation of the formulas, not
  measured in game.

#### Risks (FP + fast-movement rework)
1. **The anti-cheat is tuned to run = 24.** Any sustained speed above **31.2 studs/s** (2 s) on dry ground is pulled
   back, and 0.5 s windows above 37.2 report. Raising speeds without matching `CapFor` / the sustained floor / grants
   gives rubber-banding that testers read as lag.
2. **Shared core = shared consequences.** `MovementCore`, `GroundModel` and `PlayerConfig.Movement` drive players,
   bots, the server sampling (probes) and specs (Movement 173 tests). A global speed change moves bots and breaks the
   pinned specs (`SlowFrames`, `MovementCore`, `JumpPads`, `Slide`, `LagStalls`).
3. **No air-speed gain model, and slides end on jump.** Slide-hop and air-strafe need new math in KidAir plus a server
   allowance. The slide grant is deliberately kept out of the air carry and the sustained cap.
4. **Input space is full.** Shift = Squid; pad L3 / R3 / LB taken; touch has 9 right-side buttons. The IP plan wants
   Shift for the Ink Surge slide.
5. **IP.** Keep every new move independent of paint colour and of a form change. The current squid / swim / wall-swim
   / enemy-ink rules are the patent hot spots. A grapple, dash, sprint or mantle on any surface is "far".
6. **Bots** lead horizontally only, with a tracking lag and turn caps: much faster or vertical players make bots weak
   (and Chill unable to track at close range). Bots never slide, sprint or use pads, and still trigger Flight false
   positives.
7. **Validation edge cases** for new verticality:
   - the Flight check (1.5 s more than 3 studs up without a 1-stud drop) hits grapple hangs and wall-runs unless
     granted;
   - the hard landing (46 studs/s, about 8.9-stud falls) slows kids after big drops;
   - `Movement.Teleport` / `Flight` are **hard evidence** toward kicks on live servers.
8. **Ownership switches:** server-scripted states (Super Jump, specials) make the driver passive and take network
   ownership. New abilities should stay client-predicted with server grants (like slide / pads), not scripted, to keep
   FP smooth.

## 6. Input bindings — every key / pad / touch binding, free keys, mouse lock, sensitivity, rebinding

Read-only map of today's input code for the first-person + fast-movement rework. All paths are under `reference/`.
"(inferred)" = my reading, not stated in code. Line numbers refer to the copy named in the table.

### 6.0 Copies used

| Script (place path) | Copy used | Date | Why |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.InputConfig` | `lobby_camera/code/mirror/ReplicatedStorage.Shared.Config.InputConfig.lua` | 10-18 12:33 | md5 `47f031…` is the same as `teleport_inkshot/build/camera-input/after/InputConfig.lua` and `gameplay_hud_new/build/input/after/InputConfig.lua` (10-16, 19449 B). It has had no edits since 10-16. |
| `StarterPlayer…Controllers.InputController` | `lobby_camera/code/new/…InputController.lua` | 10-18 13:21 | Pushed by the lobby-camera session (CHANGES.md "code/new = pushed"), 35736 B. The `mirror/` copy, 33344 B, is the 10-16 version without SetMenuLook / AddMouseLook. |
| `…InputController.InputProcessor` | `lobby_camera/code/new/…InputProcessor.lua` | 10-18 13:21 | Pushed (35669 B). `mirror/` is 34324 B, from before the push. |
| `…InputController.InputBindings` | `lobby_camera/code/mirror/…InputBindings.lua` | 10-18 | md5 = `teleport_inkshot/build/camera-input/after/InputBindings.lua` (10-16) |
| `…InputController.InputMath` | `lobby_camera/code/mirror/…InputMath.lua` | 10-18 | 3259 B, unchanged since 10-07 |
| `…InputController.FlagCarry` | `lobby_camera/code/mirror/…FlagCarry.lua` | 10-18 | 10937 B, the same as `gameplay_hud_new/build/input/new` |
| `ReplicatedStorage.Shared.Input.KeyBinds` | `teleport_inkshot/build/camera-input/after/KeyBinds.lua` | 10-16 16:51 | Newest (29150 B). It adds the Map hint to the gameplay_hud_new copy (29008 B). |
| `…Controllers.KeyBindsController` | `gameplay_hud_new/build/input/pull/Client.KeyBindsController.lua` | 10-16 | md5 = settings_inkshot/build/rebind/after (10-15) |
| `…Controllers.MobileController` | `lobby_camera/code/mirror/…MobileController.lua` | 10-18 | md5 = `gameplay_new_live/input/after/MobileController.lua` (10-14) |
| `ReplicatedStorage.Shared.Config.TouchConfig` | `gameplay_hud_new/build/input/pull/…TouchConfig.lua` | 10-16 | md5 = gameplay_new_live/input/after (10-14) |
| `ReplicatedStorage.Shared.Config.SettingsConfig` | `lobby_camera/code/mirror/…SettingsConfig.lua` | 10-18 | 4321 B, with the InkShot fields |
| `…WeaponController.AimSettings` | `settings_inkshot/build/zoom/after/…AimSettings.lua` | 10-15 | only copy |
| `…Controllers.CameraController` | `lobby_camera/code/new/…CameraController.lua` | 10-18 | pushed |
| `ReplicatedStorage.Shared.Config.CameraConfig` | `lobby_camera/code/new/…CameraConfig.lua` | 10-18 | pushed |
| `…Controllers.MovementController` | `lobby_camera/code/mirror/…MovementController.lua` | 10-18 | 48289 B, = gameplay_new_live/slide/after |
| `ReplicatedStorage.Shared.Movement.SquidForm` / `Config.PlayerConfig` / `Config.FlyConfig` | `weapons_redesign/code/mirror/` (PlayerConfig also `teleport_inkshot/build/camera-input/before/PlayerConfig.lua` 10-16, same size) | 10-13 / 10-16 | no later copies |
| `…LobbyController.InputRouting` | `lobby_hud_new/build/code/InputRouting.lua` | 10-19 21:22 | pushed with LobbyHUDNew (CHANGES "LIVE"). It only adds Gamemodes / Pass to Back. |
| `…Controllers.EquipController` | `lobby_hud_new/build/before/EquipController.lua` | 10-19 | Pulled live on 10-19. md5 size 49217 = loadout_select/build/flow/after. |
| `…Controllers.EmoteController` | `gameplay_hud_new/build/input/pull/Client.EmoteController.lua` | 10-16 | = gameplay_new_live/emote/after |
| `…LobbyController.Showroom.Input` | `lobby_camera/code/mirror/…Showroom.Input.lua` | 10-18 | |
| `…UIController.Menus` | `settings_inkshot/build/rebind/pull/…UIController.Menus.lua` | 10-15 | newest |
| `…UIController.MatchHud` | `gameplay_hud_trythis/build/feed/code/MatchHud.lua` | 10-19 | pushed (Trythis build) |
| `MatchHud.Screens.GameplayHUDNew` | `gameplay_hud_trythis/build/weapons/code/GameplayHUDNew.lua` | 10-19 | pushed (WeaponSlots cards) |
| `MatchHud.Screens.GameplayHUDNew.Trythis` | `gameplay_hud_trythis/build/fixes2/code/Trythis.lua` | 10-19 22:43 | pushed (fixes2 CHANGES "all live") |
| `MatchHud.HudKeycaps` | `gameplay_hud_trythis/build/lead/code/HudKeycaps.lua` | 10-19 | |
| `MatchHud.KeyHints` | `deathscreen_inkshot/build/before/KeyHints.lua` | 10-17 | pulled live (5197 B, = gameplay_hud_new after) |
| `ReplicatedStorage.Shared.Input.Glyphs` | `gameplay_hud_new/build/input/pull/…Glyphs.lua` | 10-16 | = settings_inkshot rebind after |
| `Menus.Model.InkShotLayout` | `teleport_inkshot/build/camera-input/after/InkShotLayout.lua` | 10-16 | newest |
| `MapController` | `gameplay_hud_trythis/build/minimap/code/MapController.lua` | 10-19 | |
| `AdminController` / `AdminDashboardController` / `AdminDashboardConfig` | `admin_dashboard/build/after/review_fixes/` | 10-14 | newest |

Coordinator note followed: I also searched short names (`InputRouting.lua`, `EquipController.lua`, `Trythis.lua`, …). For every script I took the newest copy that was after/new/pushed.

---

### 6.1 Architecture in one paragraph

**InputConfig** (a frozen table, read once at module load) declares the actions, keys, pad buttons, triggers and context rules.
- **InputBindings** builds lookup maps from it. The check at load is strict: two actions that share an input in a context where both are on throw an `error` (line 142), and InputController then fails to load.
- **InputProcessor** is the pure state machine: sources, Hold/Press, toggles, latches, long presses, look integration.
- **InputController** wires Roblox to it:
  - it binds every action through ContextActionService at priority **3000**;
  - it sinks an input only while its action is enabled;
  - it reads the sticks and triggers from UserInputService;
  - it locks the mouse every render step;
  - it fires Signals that the controllers subscribe to.
- **KeyBinds** (shared) and **KeyBindsController** (client) layer the player's keyboard/mouse rebinds over InputConfig through `InputBindings.Rebuild`. Pads and touch are never rebound.
- **MobileController** draws the touch controls and feeds `SetVirtualAction` / `SetVirtualMove` / `AddVirtualLook`.
- Some keys are read outside InputConfig with raw UserInputService: Tab, L, Left Alt, Z, K (CAS), `\`, `]`, F6, and the admin fly keys. They stay outside on purpose: CrossPlatform/Coverage forbids keyboard-only InputConfig actions.

**ContextActionService priority stack** (higher wins; a binding sinks its key only when its rule allows):

| Priority | Binder | Keys |
|---|---|---|
| 3200 | KeyBindsController capture (`Inkwave.KeyCapture`, only while capturing) | every key, MB1-3 |
| 3120 | EmoteController wheel (while open; EmoteConfig.Priority) | 1-6, pad A, pad B, Backspace |
| 3100 | UIController.Menus (settings panel etc.) | Backspace / B, Q / E / LB / RB, Return, C / X (queue cancel), P (not bound in settings-only mode) |
| 3100 | EquipController (LoadoutSelect, while open) | 1-9, 0, Q, E, LB, RB, pad X, Backspace, B |
| 3090 | Showroom.Input (lobby weapon room, while open) | RT, R / X, F / Y, V / DPadUp, Q / E, LB / RB, Esc / Backspace / B |
| 3060 | LobbyController bundle card | Esc, Backspace, B |
| 3050 | LobbyController.InputRouting (lobby **and** match) | F / pad X Deploy, Backspace / B Back, Q / LB, E / RB tabs, R / Y Skin, K / Start Settings |
| 3000 | InputController `Inkwave.<Action>`, `Inkwave.Move`, `Inkwave.Triggers` | all InputConfig inputs |
| 2000 | Roblox default control scripts | |

(src: lobby_hud_new/build/code/LobbyController.lua:137,148; gameplay_new_live/emote/after/…EmoteConfig.lua:121; lobby_hud_new/build/before/EquipController.lua:470; …Showroom.Input.lua:32; Menus.lua:99; KeyBindsController.lua:66)

---

### 6.2 Complete binding table

Contexts (InputConfig CONTEXTS, lines 372-446):
- **Gameplay**: deployed in a match, mouse locked.
- **Map**: the held or latched map, or SetContext("Map"). Move, Squid, Jump, Special, Map, SuperJump and Reload are on. Look, Fire, Sub, Slot, Zoom, Inspect, Emote, Slide and Melee are off.
- **Menu**: the lobby and every menu. Every gameplay action is off. Look is on only while `SetMenuLook` is set (lobby plate).
- **Disabled**: also used while the match phase locks controls (Loading / Intro / Ended / Results / Resetting).

"Rebind?" = has a row in the InkShot Settings CONTROLS tab (KeyBinds, keyboard/mouse only).

#### 2a. InputConfig actions (InputController, CAS 3000)

| Action | Keyboard / mouse | Gamepad | Touch | Context | Defined in | Rebind? |
|---|---|---|---|---|---|---|
| Move | W A S D + arrow keys (normalised ≤ 1) | left stick (radial DZ 0.14 / outer 0.95) | dynamic stick, left half (SplitX 0.5, radius 110 u, DZ 0.12 / 0.9, follows the finger) | Gameplay, Map | InputConfig MOVE_KEYS :356; InputProcessor.recomputeMove :232 | **no** (KeyBinds reserves WASD and arrows) |
| Look | locked mouse delta, 0.120321°/px × MouseSensitivity | right stick (see §4) | right-half drag, plus drags that start on FIRE / SQUID / BOMB (DragLook) | Gameplay; Menu only with SetMenuLook (lobby) | InputProcessor.AddMouseDelta :743, Update :789, AddVirtualLook :775 | no |
| Fire | LMB (Hold) | RT (trigger > 0.3) | FIRE 180 u (hold, drag aims) | Gameplay (off while Left Alt frees the cursor: SetSuppressed) | InputConfig :104 | yes "Shoot" |
| **Squid** (squid form / swim) | **LeftShift + RightShift** (Hold; the ToggleSquid setting turns it into a toggle) | **LT** (trigger > 0.3) | SQUID 130 u (hold, drag steers) | Gameplay, **Map** | InputConfig :113; InputProcessor isToggle :155 | yes "Squid Form" |
| Jump | Space (Press) | A | JUMP 130 u | Gameplay, Map | :121 | yes |
| SubWeapon (quick grenade) | G (Hold: aim, release: throw) | B | BOMB 116 u (hold, drag aims) | Gameplay | :131 | yes "Grenade" |
| Special | **X** (Press; 4 / Q when `HudNewInput = false`; F / Q before 10-14) | Y | SPECIAL 116 u | Gameplay, Map | :142-151 | yes |
| Map | M (Hold, `TapLatch = 0.3` s: a tap latches it open, a hold over 0.3 s peeks, the next tap closes) | View / Select | MAP target = the HUD minimap card (tap toggles) | Gameplay (it becomes the effective Map context) | :153-163; InputProcessor setSource :279-309 | yes |
| SuperJump1-3 | 1 / 2 / 3 | D-pad ← ↑ → | tap a pin | Map only | :166-189 | no (fixed) |
| SuperJump4-9 | 4-9 | — (map cursor: right stick + A) | pin | Map only | :190-237 | no |
| SuperJump0 (own base) | 0 | D-pad ↓ | pin | Map only | :239-246 | no |
| Slot1 / Slot2 / Slot3 | 1 / 2 / 3 | D-pad ← / ↑ / → | HUD slot cards (tap) | Gameplay (Group "Slot") | :251-276 | yes "Primary / Secondary / Utility" |
| SlotNext | mouse wheel down (≤ 1 step per 0.08 s) | RB (wraps 1→2→3→1) | — | Gameplay | :278; HandleWheel :650 | no |
| SlotPrevious | mouse wheel up | — (LB slides since 10-14) | — | Gameplay | :288 | no |
| Reload | R | X | RELOAD 84 u | Gameplay, Map | :297 | yes |
| Zoom (ADS) | RMB hold (the ToggleAim setting makes a click toggle) | **L3 click toggles** (ToggleOn.Gamepad) | ZOOM 84 u (tap toggles) | Gameplay | :307-313 | yes "Aim" |
| Inspect | V | D-pad ↓ **tap**, which fires on release | INSPECT HUD button (112 px, after SETTINGS) | Gameplay | :319-324 | yes |
| Emote (or flag Drop) | B (it drops the CTF flag while you carry it: FlagCarry) | D-pad ↓ **held 0.3 s** (LongPress) | EMOTE HUD button below the map card | Gameplay | :331-338; FlagCarry.Drop | yes |
| Slide | C, LeftControl | LB | SLIDE 94 u (above SPECIAL) | Gameplay | :339-345 | yes "Crouch / Slide" |
| Melee | F | R3 | MELEE 84 u (above RELOAD) | Gameplay | :346-352 | yes |
| (sink only) | — | LT / RT are also bound to `Inkwave.Triggers`. They are sunk while Fire or Squid is enabled so that R2 does not activate tools. | — | | InputConfig `SinkOnlyButtons` :504; InputController.onCasAction :361 | — |

(src: lobby_camera/code/mirror/ReplicatedStorage.Shared.Config.InputConfig.lua, 10-18; TouchConfig sizes from gameplay_hud_new/build/input/pull/…TouchConfig.lua, 10-16)

Rollback switches (module attributes on InputConfig, read at load, so they apply on the next join):
- `GameplayNewInput = false`: no Emote / Slide / Melee, the Special back on F / Q / R3, LB cycles slots, no Left Alt.
- `HudNewInput = false`: the Special on 4 (Gameplay only, KeyGroups gate) and Q, and B always emotes.
- `MapLatch = false`: the map is hold-only.

#### 2b. Keys read outside InputConfig

| Action | Keyboard / mouse | Gamepad | Touch | Context | Defined in | Rebind? |
|---|---|---|---|---|---|---|
| Score-Board | hold Tab | — (none: "every pad button is taken") | BOARD HUD button (toggles → `BoardToggled`) | match | MatchHud :2222 `KeyBinds.IsHeld("Leaderboard")` | yes, Hud row "Score-Board" |
| Lobby (leave the round) | L: the first press arms it ("Leave?", 3 s), the second sends RequestLeaveMatch; refused for 5 s in combat | — | — | match | MatchHud._hookLobbyKey :1292 `KeyBinds.Matches("Lobby")` | yes, Hud row |
| Free Cursor | hold LeftAlt (keyboard/mouse device only; Fire is suppressed meanwhile) | — | — | Gameplay | InputController.connectInput :452 / :471, refreshAltCursor :286 | yes, Hud row "FreeCursor" |
| Settings | K | Start / Menu | SETTINGS gear (112 px) | lobby and match (not while Busy) | InputRouting.Keys.Settings :38 (CAS 3050) | **no** (K is reserved in KeyBinds) |
| Ability 2 (SOON) | Z: shakes the HUD slot red only ("Refused") | — | — | match HUD | GameplayHUDNew :1213 | no |
| Admin bar | `\` (it also arrives gameProcessed: Roblox binds its keyboard UI navigation to `\`). While open: Up / Down history, Tab complete, Backspace, Esc, Ctrl | — | — | admins, anywhere | AdminController :790-816 | no (reserved) |
| Admin dashboard | `]` | while open: D-pad ← / → step, B back | lobby Admin badge / match row | admins | AdminDashboardConfig.Key :35; AdminDashboardController :360-376 | no (reserved) |
| Movement debug overlay | F6 (**not Studio-gated**) | — | — | anywhere | MovementController :115, :981 | no |
| Admin fly | Space up / LeftControl down / **LeftShift fast** (IsKeyDown, raw) | A up / L3 down / LT fast (Gamepad1) | JUMP goes up | while the Player attribute AdminFly is set (squid blocked) | FlyConfig Keys/Buttons; MovementController.flyKeyDown :320 | no |
| Emote wheel (while open) | 1-6 pick, B / Backspace close, click | right stick aims + A picks, B closes | tap an option | match | EmoteController NUMBER_KEYS :85, CAS :464 | no |
| Stage map (while open) | LMB on the hovered pin; on-screen X button (`StageMapScreen.Screen.Close`, a GUI button, **not** the X key) | A on the hovered pin; right stick cursor | tap a pin; a right-half drag swings the look | Map | MapController :1641-1650 | no |
| Slide fallback | C (only if `InputController.SlidePressed` doesn't exist) | | | | MovementController :966-978; SlideConfig.FallbackKey | — |
| Emote fallback | B (only if `EmotePressed` doesn't exist) | | | | EmoteController :704 | — |

#### 2c. Lobby / menu bindings (Menu context; they never reach gameplay)

| Binder | Keys (keyboard / pad) |
|---|---|
| LobbyController.InputRouting (3050) | Deploy **F** / pad X / tap SPAWN (the lobby screen, while spawning is possible or queued; opens LoadoutSelect then deploys) · Back Backspace / B (Loadouts, LoadoutEdit, Shop, Inventory, Gamemodes, Pass) · TabPrev Q / LB, TabNext E / RB (Shop, Loadouts, Inventory) · Skin R / Y (Shop, LoadoutEdit) · Settings K / Start |
| EquipController / LoadoutSelect (3100, while open) | 1-9 and 0 pick tiles (V3); Q / E, LB / RB switch the category; Backspace / B back (Join mode); pad X = spawn / RespawnNow. (V2 legacy: 1-4 quick loadouts, S / Y save.) |
| Showroom.Input (3090) | LMB / RT fire · R / X reload · F / Y inspect · **V / D-pad ↑ = View** (cycles the showroom camera Front → Shoulder → Item) · Q / E, LB / RB items · Esc / Backspace / B exit |
| Menus (3100) | Backspace / B back · Q / E, LB / RB tabs · Return / KeypadEnter confirm · C / pad X cancel a queue (only while queued) · P pause, which is **not bound** in settings-only mode (`RotationConfig.Enabled`) (inferred: it is off live) |
| WeaponsScreenV2 (UserInputService) | Left / Right, Return / KeypadEnter, `/` |
| LobbyWalk (lobby plate, Menu context) | WASD / arrows, Space, pad A, sticks walk the plate; a right or left mouse drag on the open 3D area turns the camera (`AddMouseLook`, 180 px = 21.66° at sensitivity 1); a touch drag uses AddVirtualLook. No wheel zoom. |
| KeyBinds capture (3200) | the next key or MB1-3; Escape or the Roblox menu cancels; times out after 5 s |

(src: lobby_hud_new/build/code/InputRouting.lua 10-19; lobby_hud_new/build/before/EquipController.lua:488-561; lobby_camera/code/mirror/…Showroom.Input.lua:29-39; settings_inkshot/build/rebind/pull/…Menus.lua:1344-1393,1580-1592; lobby_camera/CHANGES.md)

#### 2d. Gamepad: every button in Gameplay

| Button | Gameplay | Held map | Lobby / menus |
|---|---|---|---|
| A | Jump | Jump + pick the hovered pin (MapController reads A raw) (inferred: both happen) | GUI select / walk jump |
| B | Grenade (Hold) | — | Back |
| X | Reload | Reload | Deploy / Equip spawn |
| Y | Special | Special | Skin |
| LB | Slide | — | tab / category prev |
| RB | SlotNext (wraps) | — | tab / category next |
| LT | Squid (Hold / toggle) | Squid | — (sunk only while Squid is enabled) |
| RT | Fire | — | showroom fire |
| L3 | Zoom toggle | — | (admin fly: down) |
| R3 | Melee | — | — |
| View / Select | Map (tap-latch / peek) | Map | GUI auto-select is on only in Menu (InputController.applyContextSideEffects :336) |
| Menu / Start | Settings (InputRouting) | Settings | Settings |
| D-pad ← ↑ → | Slot 1 / 2 / 3 | Super Jump 1 / 2 / 3 | GUI navigation |
| D-pad ↓ | tap = Inspect, hold 0.3 s = Emote | Super Jump 0 (base) | GUI navigation |
| Left stick | Move | Move | walk / GUI |
| Right stick | Look | map cursor (MapCursor) | lobby look (menu look); emote wheel aim |

**Free gamepad buttons in Gameplay: none.** All 16 digital buttons and both triggers are used. The code says so itself:
- KeyHints :45 "every pad button is taken";
- the Lobby button is keyboard only for that reason (memory lobby-button.md).

The only ways to add a pad input today:
- a **LongPress** pair on a shared button (InputBindings allows one LongPress action plus one plain action on a pad button, `sharesByHold` :107);
- a **TapLatch**;
- a ToggleOn;
- moving an existing action.

#### 2e. Touch controls

- **Round buttons** (TouchConfig.ButtonOrder, 9 with GameplayNew), anchored bottom-right, offsets in design units:

  | Button | Offset (u) | Size (u) |
  |---|---|---|
  | FIRE | (-266, -120) | 180 |
  | SQUID | (-441, -95) | 130 |
  | JUMP | (-91, -95) | 130 |
  | BOMB | (-441, -245) | 116 |
  | SPECIAL | (-91, -245) | 116 |
  | RELOAD | (-200, -272) | 84 |
  | ZOOM | (-330, -272) | 84 |
  | MELEE | (-200, -372) | 84 |
  | SLIDE | (-91, -372) | 94 |

  - Every button has a hit slop of 14 u.
  - 1 u = clamp(HUD touch scale, 0.35, 0.72) px.
  - DragLook (drags on the button also turn the camera): FIRE, SQUID and BOMB.
- **HUD buttons** are real GuiButtons:
  - MAP target: the minimap card, or a standalone column at (42, 84), 150 × 278; it toggles;
  - SETTINGS: 112 px gear;
  - INSPECT: 112 px;
  - EMOTE and BOARD: 112 px, below the map card. They exist only with the card.
- **Look drag:** 0.3°/px yaw, PitchScale 0.8, ButtonDragSlop 6 px.
- **Default Roblox touch controls** are off (`GuiService.TouchControlsEnabled = false`, MobileController header). The ControlModule is disabled by MovementController.
- **On the map:** MobileController dims Fire / SubWeapon / Zoom / Melee / Slide (:427-431). While splatted only MAP stays ("MapOnly").
- **No touch** for: Lobby, Free Cursor, Super Jump 4-9 (pins), slot cycling (the slot cards take taps instead).

(src: gameplay_hud_new/build/input/pull/…TouchConfig.lua; lobby_camera/code/mirror/…MobileController.lua:141-154,336-440)

#### 2f. Aim assist (pad and touch only)

CameraController.applyLook :456-508; CameraConfig.AimAssist :263-301 (src: lobby_camera/code/new, 10-18).

- **Strength by device:** Gamepad 1, Touch 0.8, mouse/keyboard **never** (`AimSolver.deviceStrength`).
  - The admin "Auto Aim" power (Player attribute AdminAutoAim) gives mouse/keyboard the pad's assist at full strength.
  - The `AimAssist` setting (default on) applies to pad and touch only.
- **When it runs ("Aimed"):**
  - Pad: zoomed, firing, or steering (look ≥ 3°/s; it lasts 0.25 s after the look stops).
  - Touch: zoomed or firing only. A plain drag stays free.
- **What it does:**
  - Friction: look × lerp(1, 0.58, closeness × strength).
  - Tracking: share 0.42 (pitch × 0.7).
  - Magnet pull: rate 3/s, at most 10°/s × strength, pitch share 0.5, dead zone 0.4 studs, ramp 0.2 s.
- **Range and target cone:**
  - range = min(128, weaponRange × 1.15 + 8); default weapon range 48;
  - cone = clamp(atan2(4, d), 2.5°, 10°).
- It acts on `lookDelta` before yaw and pitch are integrated, so first person gets it the same way (one path).

---

### 6.3 Squid form and swimming: how they are entered (sprint collision)

- **Input:** the `Squid` action is a **Hold**:
  - keyboard LeftShift **and** RightShift, pad LT (trigger > 0.3), touch SQUID;
  - with the setting `ToggleSquid = true` (default false), any source's press toggles it instead (`InputProcessor.isToggle` :155, TOGGLEABLE_ACTION = "Squid" :130);
  - it is on in Gameplay **and** Map (you can swim with the map open).
- **Decision:** `Shared.Movement.SquidForm.WantsSquid` = squidHeld AND NOT fireWins AND NOT weaponBusy AND NOT blocked.
  - fireWins = (fire held OR pressed within `Movement.FireBuffer` 0.16 s) AND lastFirePress ≥ lastSquidPress ("most recent press wins").
  - Coming out (squid → kid) delays the first shot by `EmergeDelay` 0.07 s.
  - MovementController.computeWantSquid feeds it `inputDown("Squid")` and `inputDown("Fire")` (:240, :265-266) every PreSimulation step.
- **Swimming has no key of its own.** Squid form over own ink becomes SquidSwimming / SquidWallSwimming automatically (MovementEnvironment ink probe).
  - Top speeds: kid run 24, dry squid 11.6, swim 47.2 studs/s; swim jump 37.6 (PlayerConfig :99, :110, :121, :150).
- **Shift is fully taken in matches:** Squid (both Shifts), and the admin-fly "Fast" also reads LeftShift raw. A sprint on Shift therefore **collides** with Squid form.
  - KeyBinds' Squid row defaults are { LeftShift, RightShift } and the Settings hint says "Hold to swim as a squid".
  - Catalog's static fallback text for Squid is "SHIFT" (rebind CHANGES "Known limits").
- **Roblox Shift-lock:** InputController's header (:111) says it is disabled by the **place property `StarterPlayer.EnableMouseLockOption = false`**. No spec checks this, and Studio is not connected, so I can't verify it. Unverified.
  - In Gameplay and Map our CAS 3000 binding **sinks** Shift (Squid is enabled there), and the render step forces MouseBehavior every frame. Even with the option on, shift-lock could not toggle in a match (inferred).
  - In **Menu** (lobby) Shift is passed through, so a mouse-lock option would act there (inferred).
- **Camera:** squid form, swimming and Super Jump flights force third person (`FirstPerson.wanted(view, profile, flight, boomModifiers)`; CameraConfig.FirstPerson comment :302). The "Emote" and "Lobby" boom keys force it too (`ThirdPersonBoomKeys`).

---

### 6.4 Mouse lock, look deltas and sensitivity

**Lock: `InputController.onRenderStep` :490.** It is bound at `RenderPriority.Input` (100). CameraController runs later at `Camera + 1` (201, :774).
- `locked = effectiveContext == "Gameplay" and not (any SetCursorFree reason and device == "KeyboardMouse")`.
- While `GuiService.MenuIsOpen` is false it sets:
  - `UserInputService.MouseBehavior` = **LockCenter** when locked, Default otherwise;
  - `MouseIconEnabled = not locked and no SetCursorIconHidden reason`.
- The held or latched Map, Menu and Disabled are all "not Gameplay", so the mouse is free there.
- **Cursor-free reasons:**
  - UiScreens screens with `FreeCursor`: SplattedScreen, StageMapScreen, LeaderboardQuestsScreen, EquipScreen, and the Menu / Popup / Results / Settings layers (ScreenPolicy :69-114);
  - `"HudAlt"` (Left Alt held);
  - `"EmoteWheel"`.
  - A pad or touch device ignores them: they stay locked.
- `SetCursorIconHidden("StageMap")` hides the OS arrow over the open diorama map.
- Mouse look counts only while locked **and** the window is focused. Each frame: `processor:AddMouseDelta(UserInputService:GetMouseDelta())` :506-508.
- Released keys are dropped on WindowFocusReleased, TextBoxFocused and MenuOpened (`ReleaseAll`).
- `disableConflictingCoreGuis` (:513) turns off Backpack and PlayerList, so number keys and Tab are free of Roblox.

**Look integration** (InputProcessor; radians; yaw positive = turn left, pitch positive = look up):

| Device | Rate | Smoothing / curve | Code |
|---|---|---|---|
| Mouse | `0.120321°/px` × MouseSensitivity (GetMouseDelta already includes the player's own Roblox camera sensitivity) | none (raw delta). The device switches at ≥ 2 px. | AddMouseDelta :743 |
| Mouse drag, free cursor (lobby) | the same through `InputController:AddMouseLook` (only with SetMenuLook) | none | InputController :653 |
| Gamepad right stick | yaw `206.264806°/s`, pitch `137.509871°/s` × GamepadSensitivity | radial DZ 0.11 / 0.96; curve: m < 0.75 → 0.62 × (m/0.75)^1.6, then linear; low-pass λ 60/s (~16 ms); edge boost: past 0.93 for 0.16 s, yaw ramps +55 % over 0.3 s (timer cap 0.5, decays 3× faster) | Update :789; InputMath |
| Touch drag | `0.3°/px` yaw, ×0.8 pitch × TouchSensitivity | ButtonDragSlop 6 px | MobileController sink.AddLook :148 → AddVirtualLook :775 |
| Invert | `InvertY` flips pitch on every device | | lookSign :422 |

**Camera side:** `CameraController.onRenderStep` :624 calls `InputController:ConsumeLookDelta()` (+ the scripted `AddLook`), then `applyLook` :456:
1. delta × aim-assist friction × `lookScale`;
2. tracking and magnet pull are added;
3. yaw wraps, pitch is clamped to **-60.160568° .. +65.890146°** (CameraConfig.Pitch :56-59, Initial -5.73°).

- `lookScale` = the product of every `SetLookScale(key, s)`, damped at λ 8/s (Zoom.LookSmoothing). The keys: "Zoom" while aiming, "EmoteWheel" = 0, the admin spectate key.
- **First person uses the same yaw/pitch path.** `stepFollow` :510 runs the third-person rig, then `FirstPerson.compose(...)` eases to the eye when the blend > 0.
  - There is no separate FP sensitivity and no FP pitch limit.
  - The FP FOV is wider (+38° horizontal, 82 → 120, cap 125), so the same °/px feels slower on screen (inferred).
  - `GetZoomLookScale` :950 already uses the FP FOV for zoom matching (:954).
- **FP availability:** the CameraView setting ("Third" default / "First") is honoured **only in Studio**. `CameraConfig.FirstPerson.StudioOnly = true` (:319) and `FirstPerson.allowedView`. The InkShot Settings "Third Person Camera" row is Studio-only too (settings_inkshot PLAN D4 ★A).

**Sensitivity settings** (SettingsConfig, src: lobby_camera/code/mirror, 10-18; the InkShot GENERAL tab at InkShotLayout :96-114):

| Field | Default | Range | Notes |
|---|---|---|---|
| MouseSensitivity | 1 | 0.2-3 | one "Camera Sensitivity" row with per-device DeviceKeys |
| GamepadSensitivity | 1 | 0.2-3 | same row on a pad |
| TouchSensitivity | 1 | 0.2-3 | same row on touch |
| AimSensitivity (ADS) | 1 | 0.2-3 | look while zoomed = the FOV-matched zoom look scale × this (`AimSettings.LookScale`; WeaponController.applyPresentation → `SetLookScale("Zoom", …)`) |
| AimFovScale | 1 | 0-1 | share of each gun's zoom FOV kick (camera only) |
| ToggleAim | false | bool | a mouse click toggles Zoom (InputProcessor.isLatchSource :166) |
| InvertY | false | bool | |
| ToggleSquid | false | bool | |
| FieldOfView | 82 | 65-100 | horizontal, Hor+ |
| AimAssist | true | bool | pad / touch only |
| CameraView | "Third" | Third / First | First works in Studio only |
| CameraShake | 1 | 0-1 | |

Switch: the attribute `AimSettingsEnabled = false` on WeaponController.AimSettings ignores the three aim fields.
InputController re-applies the settings on `SettingsController.Changed` for the INPUT_SETTING_KEYS (:150): Mouse/Gamepad/TouchSensitivity, InvertY, ToggleSquid, ToggleAim.

---

### 6.5 Rebinding (InkShot Settings CONTROLS tab)

- **18 rows**, at most 2 keys each (main + spare), keyboard and MB1-3 only (`KeyBinds.ROW_SPECS` :265-291):
  - COMBAT: Fire LMB · Zoom RMB · Reload R · Melee F · SubWeapon G · Inspect V
  - MOVEMENT: Squid LShift / RShift · Jump Space · Slide C / LCtrl
  - EQUIPMENT: Slot1-3 = 1 / 2 / 3 · Special X
  - INTERFACE: Emote B · Map M · Leaderboard Tab · Lobby L · FreeCursor LAlt
  - "Hud" rows (Leaderboard, Lobby, FreeCursor) are read by their own readers through `KeyBinds.Matches` / `IsHeld`.
- **Not rebindable:**
  - pad and touch;
  - Move, Look, slot cycling, Super Jump 1-9 / 0;
  - the lobby keys (F, Backspace, Q / E, R, K);
  - the Equip frame's digits;
  - Z, `\`, `]`, F6.
- **Reserved keys** (`RESERVED` :123): Escape, K, F9-F12, Win / Meta / Menu / Print, `/` (chat), `\` (admin bar), `]` (dashboard), WASD and the arrows.
- **Clash rule D8:** a key belongs to one row; setting it moves it, and an emptied row gets its defaults back when they are free.
- **At runtime** (`InputController.applyKeyBinds` :423): release everything → `InputBindings.Rebuild(KeyBinds.InputOverrides())` → unbind and rebind every `Inkwave.<Action>`.
  - Rebuild is soft: clashing inputs are dropped and logged, a movement key is never taken, and a Super Jump digit on a non-Slot action gets the "Slot" gate.
- **Saving:** `KeyBindsController` sends `RequestSaveKeyBinds { Version = 1, Binds = Overrides() }` 1 s after the last edit, once the profile has arrived.
  - Only rows that differ from the defaults are stored.
  - The profile field `KeyBinds` arrived in **schema v12** (DataService.ProfileSchema / Migrations).
  - PlayerDataSync applies the stored binds unless local edits are unsent.
- **Switch:** the attribute `Enabled = false` on `Shared.Input.KeyBinds` restores the shipped keys at once; KeyBindsController becomes read-only.
- **Readers that follow `KeyBinds.Changed`:** InputController, Glyphs (`GlyphInputs`), KeyHints, HudKeycaps (`:RebindKeys`), MatchHud.
- `MaxActions = 24`: 6 rows are spare.

(src: teleport_inkshot/build/camera-input/after/KeyBinds.lua 10-16; settings_inkshot/build/rebind/CHANGES.md 10-15)

---

### 6.6 HUD key hints (where key text comes from)

- **`MatchHud.KeyHints.text(action, device)`:**
  - a rebound Hud row first, then `Catalog.key` (Glyphs, live InputConfig), then FALLBACK :33-50.
  - FALLBACK: Reload R / X, Settings K / MENU, Scoreboard / Board TAB / "", Map M / VIEW, Jump SPACE / A, Special X / Y, Lobby L / "", Ability2 Z / "".
  - ALIAS :53: Menu → Settings, Drop → Emote, Grenade → SubWeapon.
  - Touch always returns "".
- **Trythis key bar** (the live HUD, Design = Trythis):
  - four hints: SettingsBtn = Settings, BoardBtn = Scoreboard, GrenadeBtn = SubWeapon, LobbyBtn = Lobby (Trythis :902-907);
  - keyboard text = `ctx.KeyText` (KeyHints), else `KEY_TEXT` :86 = { Settings "K", Scoreboard "TAB", SubWeapon "G", Lobby "L" }. **D22: Settings shows the live K, not the frame's S, because S walks back;**
  - on a pad, Lobby and Scoreboard show no pad text, and Settings / Grenade flip to their buttons;
  - a held key brightens and dips its cap (`held` :1611 reads `HudKeycaps.keysFor`).
- **GameplayHUDNew ability row:** X (Special, `hook("SpecialPressed","X")` :1209), G (grenade), Z SOON (a raw read at :1213). The 10 s cooldown fallback is `GameplayHUDNew.Cooldown = 10` :110; GrenadeLockedUntil drives the grenade cooldown.
- **LoadoutSelect ability keys:** `Abilities = { "X", "Z", "" }`. Ability 3 has no key (EquipViewV3 :117, loadout_select/build/arrows/code 10-18).
- **`HudKeycaps.Caps`** :71-93: the caps that sink while their key is held. Lobby, Settings, Inspect, SubWeapon, Scoreboard, Map, Special, Emote, Slide, Reload, Melee, plus the Trythis KeyBar Settings / Grenade / Lobby caps.

---

### 6.7 First-person rework: which keys are FREE

#### Keyboard / mouse, in the Gameplay context

- **Taken:**
  - mouse: LMB, RMB, wheel;
  - movement: W A S D, arrows, Space, LShift, RShift, LCtrl, C;
  - letters: F, G, R, V, B, X, M;
  - digits: 1 2 3, and 4-9 / 0 on the held map;
  - interface: Tab, L, LAlt, K, Z (SOON shake);
  - other: F6 (debug overlay), Esc, `/`, `\`, `]`.
- **FREE today** (bound by nothing in a match):
  - letters: **Q, E** (free since 10-16: "4 and Q are free"; E has been free since 10-07), T, Y, U, I, O, H, J, N, P (only the Menus pause key outside settings-only mode, so off live, inferred);
  - modifiers and system keys: CapsLock, RightAlt, RightControl, Return, Backspace (it closes the emote wheel or goes Back in menus only);
  - punctuation: Backquote (free because the Backpack CoreGui is off, inferred), Minus, Equals, LeftBracket, Semicolon, Quote, Comma, Period;
  - navigation: Insert, Delete, Home, End, PageUp, PageDown, keypad;
  - function keys: F1-F5, F8;
  - **MMB** (MouseButton3).
  - Digits **4-9 / 0** are free in Gameplay. The held map uses them, and a rebind there is auto-gated "Slot". The Emote wheel takes 1-6 while it is open; the Equip frame takes 1-0 while it is open.
- **Caveats:**
  - `InputProcessor.spec` pins **Q, E and Z as unbound** (teleport_inkshot/…/spec__InputCamera__InputProcessor__spec.lua:289, 299, 309). Binding them means editing that spec.
  - In the lobby Q and E are tabs (InputRouting / Menus / Equip), which is harmless in a match.
- **Roblox / system reserved:**
  - Escape (Roblox menu), `/` (chat), `\` (Roblox keyboard UI navigation plus our admin bar), F9 (console), F10-F12, Win / Cmd / Menu / Print (KeyBinds RESERVED);
  - F7 (Roblox CoreGui, MovementController :115 comment);
  - Tab and the backquote are only free because the PlayerList and Backpack CoreGuis are disabled (InputController :513);
  - Shift is Roblox's mouse-lock key if the place option is on (unverified, §3);
  - default camera keys (I / O zoom, arrows, PageUp / PageDown) are inert because the camera is Scriptable every frame (CameraController :636) (inferred).

#### Per wanted action

| FP feature | Today | Collision? |
|---|---|---|
| View toggle 1st/3rd | none. CameraView is a Settings value (Studio-only); V = Inspect in matches, V = showroom View cycle in the lobby | V and C are taken. Free: T, H, Y, P, F5/F8, MMB, Q/E. **Pad: no free button** (a LongPress pair is needed, e.g. hold View/Select, but Select already has the Map TapLatch; or hold R3, which taps to Melee). **Touch:** a HUD button like INSPECT (`TouchConfig.HudButtonActions`). |
| Sprint (hold) | none (no sprint state; run TopSpeed 24) | **Left Shift = Squid** (and admin-fly Fast). Free keyboard options: CapsLock, Q, E, MMB, or a W double-tap (not expressible: movement keys can't be rebound). **Pad: L3 = Zoom toggle** (the classic sprint button); no free button. Touch: none; the stick edge (OuterDeadZone 0.9) could drive it (idea). |
| Crouch / slide | Slide exists: C / LCtrl / LB / SLIDE (Press). KeyBinds label "Crouch / Slide". No crouch-hold state | already bound; a hold-crouch would share C / LB (Press → Hold change) |
| Dash | none (Slide is the burst: 0.45 s, ×1.6, 1.6 s cooldown) | Q / E free on keyboard; pad full |
| Grapple / ability | X = Special, G = grenade, **Z = Ability 2 (SOON, HUD shake only)**, Ability 3 has no key | Z is the designed ability slot. Pad needs a button. |
| Vault (Space context) | Jump = Space / A / JUMP (Press); MovementController consumes JumpPressed | no new key: make it contextual on the Jump press |
| ADS (RMB) | Zoom = RMB hold (ToggleAim) / L3 toggle / ZOOM tap | already there; FP ADS can reuse `ZoomPressed` / `ZoomReleased` and `SetLookScale("Zoom")` |

---

### 6.8 Plugs in here

- **New InputConfig action** (ViewToggle "Press", Sprint "Hold", Dash "Press"): `InputConfig.ACTIONS`.
  - Add it inside the `if GAMEPLAY_NEW` block or behind a new load-time attribute switch (e.g. `FpInput`) (:330).
  - Add a field to the `ContextRules` type (:81-100) and to all 4 CONTEXTS tables (:372-446).
  - **Risk high:** an input shared in an overlapping context makes `InputBindings.claim` `error` at load (:142), and then there is no input at all. Run the InputCamera / CrossPlatform specs before pushing.
- **InputController:**
  - add a Signal to the controller table (:159-195);
  - add a branch in `onAction` (:207). Hold actions go through `fireEdge`; Press actions fire only on press;
  - document it in the header API.
  - Risk low.
- **Hold-or-toggle sprint:** `InputProcessor.isToggle` (:155) supports only `TOGGLEABLE_ACTION = "Squid"` (:130). Generalise it to a set and add a `ToggleSprint` field to `ProcessorSettings` (:77), SettingsConfig and `INPUT_SETTING_KEYS` (InputController :150). Risk medium (spec churn).
- **Pad button for a new action:**
  - use `LongPress = s` on a button whose plain action is enabled in the same context (InputProcessor.handleLongPress :374, as d-pad ↓ does: tap Inspect / hold Emote), or `ToggleOn = { Gamepad = true }` like Zoom;
  - **risk high:** every pad button is taken;
  - LongPress delays the plain tap to the release.
- **Touch:**
  - a round button needs `TouchConfig.BUTTONS` + `BUTTON_ORDER` (:47-130), TouchLayout zones, TouchView, MobileController `disabled.*` on the map (:427);
  - a HUD button needs `HudButtonActions` (:253) + TouchLayout / TouchView / MobileController tap (as `extraTap` :546);
  - **risk medium-high:** the right cluster already has 9 buttons and TouchLayout.spec checks overlaps on 21 screens.
- **Glyphs:** add a touch name (`TOUCH` table ~:190-208), or Tests/CrossPlatform/Glyphs fails. Risk low.
- **Specs to update:**
  - InputCamera/InputProcessor.spec: the exact `InputBindings.Actions` list (~:283) and the unbound pins (Q :289, E :299, Z :309);
  - CrossPlatform/Coverage: **no keyboard-only InputConfig action**, every action reachable on 3 devices;
  - CrossPlatform/Glyphs, TouchParity, TouchLayout;
  - InputCamera/KeyBinds (row count 18) and KeyBindsRuntime;
  - Hud/HudCues and HudText if caps change.
  - Risk medium.
- **Keyboard-only alternative** (the Lobby / Tab / Alt pattern): read the key raw (`UserInputService.InputBegan` + `KeyBinds.Matches(id, input)`) and add a `Hud = { "T" }` row in `KeyBinds.ROW_SPECS` (:265). This avoids Coverage and the pad problem, but gives pad and touch nothing. Risk low.
- **Rebind row in InkShot Settings:**
  - add a `ROW_SPECS` entry `{ Id, Label, Group = "MOVEMENT"|"INTERFACE", Hint }`. The CONTROLS tab builds itself from `KeyBinds.Actions` (InkShotLayout :151-153, :177-);
  - mirror it in `InkShotLayout.FALLBACK_BINDS` (:57-76, the read-only fallback);
  - stored binds hold only the diffs, so a new row needs **no schema bump** (inferred). Removing or renaming an id would fail `validateBinds` for stored profiles (inferred);
  - Risk low.
- **HUD key hints:**
  - `KeyHints.FALLBACK` / `ALIAS` (:33-53) for a new name;
  - `HudKeycaps.Caps` (:71-93) if a template cap exists;
  - the Trythis `hints` list (:902-907) and `KEY_TEXT` (:86) only if the Figma KeyBar gets a button;
  - GameplayHUDNew ability row (`hook(...)` :1209-1215) for Z / ability keys.
  - Risk low-medium (template-bound).
- **The view toggle itself:**
  - write `CameraView` through SettingsController (it persists via RequestSaveSettings), or add a session override that CameraController.stepFollow reads next to `FirstPerson.allowedView` (:537);
  - live games need `CameraConfig.FirstPerson.StudioOnly = false` (:319) and the Settings row un-hidden;
  - this **reverses the user's 2026-10-11 pick / D4 ★A**, so state it, dated, behind a switch.
  - Risk medium.
- **FP look feel:**
  - add `CameraController:SetLookScale("FirstPerson", s)` while `GetFirstPersonBlend() > 0`, if FP needs its own sensitivity (multiplies like Zoom; λ 8 easing);
  - pitch limits are shared (`CameraConfig.Pitch`).
  - Risk low.
- **Sprint on Shift** would mean moving Squid: InputConfig :115, the KeyBinds default, Glyphs / Catalog "SHIFT" text, onboarding / SwimHint texts and the touch layout. **Risk high**: it is the core Splatoon verb and the user's INKWAVE default.

---

#### Unverified
- **The place property** `StarterPlayer.EnableMouseLockOption = false` is claimed only in InputController's header comment. Neither code nor spec checks it, and Studio is not connected.
- **No copies after these dates:**
  - InputController / InputProcessor after 10-18 13:21, KeyBinds after 10-16 16:51;
  - TouchConfig after 10-16;
  - TouchRouter / TouchLayout / TouchView after 10-14: I did not re-read them; their numbers come from TouchConfig and the MobileController header.
- **The gamepad Start / Menu button** may be owned by Roblox's own menu on consoles. InputRouting binds it, but no live pad check is recorded.
- **Pad A on the open map:** whether it both jumps (Map context Jump = true) and picks the hovered pin (MapController reads A raw).
- **P (Menus pause):** whether it is bound live. It depends on `RotationConfig.Enabled`, which I inferred from the Menus code.
- **The backquote** and the default camera keys being free (inferred from Backpack off and a Scriptable camera).
- **The Trythis Grenade cap on a pad:** memory D21 says it shows "RB", but Glyphs gives "B" for ButtonB (SubWeapon). Not checked live.
- **`GuiService.TouchControlsEnabled = false`:** taken from the MobileController header, not traced line by line.
- **CameraView "First" in live games:** it is always blocked (`StudioOnly`). Verified in code, never seen live.

#### Risks
- **No free pad button.** Any new pad action needs a LongPress / TapLatch / ToggleOn share or displaces an existing one. L3 = Zoom is where a classic sprint would go.
- **Shift = Squid.** The most common FPS sprint key collides with the game's core verb. Admin fly also reads LeftShift / LeftControl / L3 / LT raw.
- **The strict load check in InputBindings:** one bad table entry errors InputController at require, and the client then has no input. InputConfig is frozen and its attribute switches apply only on the next join.
- **Specs pin the exact action list and Q / E / Z as unbound.** Coverage forbids keyboard-only actions, so every new action needs pad and touch too, or must be read raw outside InputConfig.
- **V is Inspect** (and the showroom's View cycle), so it can't be the view toggle without moving Inspect.
- **First person is Studio-only by the user's decision** (2026-10-11, D4 ★A). Emote and Lobby force third person, and squid / swim / Super Jump do too. A fast-movement FP mode would flip back to third person whenever squid is held (Shift).
- **The touch right cluster is full** (9 buttons at the kill-feed band edge). TouchLayout.spec guards overlaps; new buttons may need relayout.
- **Mouse look is raw** (no smoothing). FP's wider FOV (+38°) changes the felt speed at the same °/px. Aim assist is pad / touch only, which is a fairness choice the user made (2026-10-11).
- **Left Alt / menus free the cursor and suppress Fire.** FP code must not set MouseBehavior itself, because InputController rewrites it every render step.
- **F6 toggles the movement debug overlay for every player** in live games (not gated). It is not an option for new binds.
- **The d-pad ↓ tap / hold split** delays Inspect to the release. Another LongPress pair adds 0.3 s latency to its hold action.

## 7. Owner decisions — camera, gun motion, weapons, crosshair, movement, input, motion, IP, tester build (dated)

fp-code-map helper, 2026-10-20. Read-only. Sources are every `CHANGES.md` / `PLAN.md` / `NOTES.md` / `FINDINGS.md` /
`DIGEST.md` under `reference/` (`fp_rework/` skipped except `CONTRACT.md`), plus the memory notes in
`~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/` (cited as `mem:<file>`). Paths are relative to `reference/`.

**Who decided, in the Decision column:**
- **user**: the user's own words or an explicit pick (quoted when the doc records it, ≤ 15 words).
- **★-default**: the user said "go with all the recommendations" / "make it live" / "start on the plan" without picking,
  so the plan's ★ became the build. These still count as owner picks: later plans treat them as "your Dn pick"
  (src: tester_build/PLAN.md §12, 10-18).
- **session**: an implementer's own design choice that the user never ruled on. It is listed only when a rework would
  collide with it.

**Status:** live (in WIP) / live-Studio-only / reverted / planned-not-built / open (asked, no answer) / superseded.

---

### 7.0 The reversal this rework must state, in one line

| Date | What | Status | Switch | Source |
|---|---|---|---|---|
| 2026-10-11 | user, bug #8: "should only be visible while in Studio but Not inside the game". First person became Studio-only: `FirstPerson.allowedView` returns "Third" outside Studio, and the Camera view row is hidden live. The saved "First" value is kept. | live | `CameraConfig.FirstPerson.StudioOnly = true` (set `false` = live first person + row back) | aim_assist_settings/CHANGES.md |
| 2026-10-15 | ★-default, Settings D4 A: "Third Person Camera" row "stays Studio-only as you decided on 2026-10-11". The user's own Figma frame has the row (InkShotSettings1 "Third Person Camera OFF/ON"). | live | same | settings_inkshot/PLAN.md §8, build/coordinator/CHANGES.md |
| 2026-10-18 | tester plan L10 (Later, M): "First person for everyone ... only if you ask". It "needs arms, recoil and a draw on the view gun". | planned-not-built | — | tester_build/PLAN.md §8 |
| 2026-10-20 | user: FP rework, plus "give the user the option to ... switch from 3rd and 1st person". **This reverses the 10-11 pick (reconfirmed 10-15) because the user now asks for it.** Keep `StudioOnly` as the rollback. | open (this plan) | `StudioOnly` | fp_rework/CONTRACT.md |
| 2026-10-08 | user, showroom S2: the inspect room shows the gun "in third person, the way it looks in gameplay", not the reference's first-person arms. That is the only recorded owner ruling on FP arms. | live (showroom) | — | weapon_showroom/PLAN.md §1 ("Your change (S2)"), mem:weapon-showroom-plan |

---

### 7.1 Camera (1st / 3rd person, Studio-only, FOV, bob / lean, lobby, map and death cameras)

| Date | Decision | Status | Switch / rollback | Source |
|---|---|---|---|---|
| 10-10 | user: "add a feature ... change it from 3rd person to 1st person". Choice row 3RD PERSON / 1ST PERSON; `SettingsConfig.CameraView` "Third" (**default**) / "First", saved in the profile. | live-Studio-only (since 10-11) | restore code/before | settings_live/CHANGES.md |
| 10-10 | user: "add the gun to first person view". `ViewGun` places the puppet's OWN held gun in camera space (Grip, −Z barrel, Grip.Muzzle = the visible tip). There are **no arms or hands**. Kid hidden from blend 0.6. EyeHeight 5.4 → 3.45 after the playtest. | live-Studio-only | delete ViewGun + specs (rollback §2) | settings_live/CHANGES.md |
| 10-10 | session: third person kept in squid form, swim, Super Jump flight and (first) gun inspect. Blend 9/s ≈ 0.35 s, eased cubic. | live | `CameraConfig.FirstPerson.ThirdPersonBoomKeys` | settings_live/CHANGES.md |
| 10-10 | user: "Change the camera within the 1st person to look like the video reference". FOV = setting **+38° h** (82 → 120° h ≈ 88° v, cap 125). Lean 3° into a strafe, 5° into a turn, max 8°, damped 7/s. Bob 0.08-stud dip, 0.04 side, 0.5° roll, 3 steps/s. Gun Offset (1.05,−1.15,−1.75), HipAngles yaw 6 / pitch 2 / cant 7. | live-Studio-only; strafe lean never seen live (playtest stopped) | `CameraConfig.FirstPerson` FovExtra / Lean* / Bob*, `.Gun` | first_person_camera/CHANGES.md |
| 10-10 / 11 | session (gun-inspect + settings sessions): the inspect plays in first person; `ThirdPersonBoomKeys = {}` (was `{"Inspect"}`). | live-Studio-only | put "Inspect" back in the list | gun_inspect/CHANGES.md, mem:gun-inspect-plan |
| 10-11 | user: "fade the shot trail's near end in first person". Own rounds within 9 studs of the camera draw from 7 studs out, with the head faded over 3. | live | `ShotVfxConfig.Trail` NearSpawn / NearStart / NearFade | trail_near_fade/CHANGES.md |
| 10-11 | user, bug #8: Studio-only first person (see §0). | live | `StudioOnly` | aim_assist_settings/CHANGES.md |
| 10-11 | user, bug #7: aim assist on "console and Mobile Players. PC -users cannot use this." Pad 1, touch 0.8, mouse 0, only while "aimed". It works in first person too (aim-origin angles). | live | `MagnetRate = 0` gives the old feel; `HideOnOtherDevices` | aim_assist_settings/CHANGES.md |
| 10-15 | ★-default, Settings D2 A: keep the game's FOV units: 65–100 horizontal, default 82. The user's frame had 60–90 vertical (70 ≈ 102° h). | live | — | settings_inkshot/PLAN.md §8 |
| 10-15 | ★-default: Aiming Sensitivity 0.2–3, Aiming FOV Scale 0–1 and Toggle Aim (rows from the user's frame). These are camera only; server accuracy is unchanged. | live | defaults = old behaviour | settings_inkshot/build/zoom/CHANGES.md |
| 10-16 / 17 | ★-default D3 A, "Look-to" map camera. Then user: "turn left, right, up, and down more ... smoother", giving motion V2 (bank 17.4°·x, tilt 13°·y). | live | `MapCamera` `LookTuning = "V1"`, `LookStyle = "Lean"`; `MapView` `Motion = "Classic"` | teleport_inkshot/build/CHANGES.md |
| 10-17 | ★-default, death screen K17: the death camera is unchanged. It holds 0.7 s, swings to the killer (≤ 1.2 s) and follows from behind and above, "like your RIVALS screenshot". | live | — | deathscreen_inkshot/PLAN.md K17, §12 |
| 10-09 | ★-default, death goo D5: the full burst, camera-safe, on your own death. The killer's view is NOT camera-safe (tester VFX-16). | live | — | death_vfx/CHANGES.md; tester_build/audit/DIGEST.md VFX-16 |
| 10-18 | user: "Fix the camera movement within the lobby to match how the gameplay looks". A locked mouse was built first, then replaced the same day ("just be free mouse"). Walkers are unarmed. The lobby's boom key "Lobby" sits in ThirdPersonBoomKeys, so the **lobby is always third person**. | live | LobbyWalk `CameraStyle = "Orbit"`, `LobbyGun = true` | lobby_camera/CHANGES.md, mem:lobby-camera |
| 10-07 | session/INKWAVE port: holding M swoops the camera to an overhead diorama of the stage, for Super Jump. The IP plan flags this (map-family patents, '698). | live | — | teleporting_live/CHANGES.md; ip_safe_redesign/PLAN.md §3.1 |
| 10-20 | user: FP "smooth and clean like the video references", plus a 1st/3rd switch. | open | — | fp_rework/CONTRACT.md |

### 7.2 Gun motion and animation (walk anim, two-handed hold, inspect, muzzle on the visible barrel)

| Date | Decision | Status | Switch / rollback | Source |
|---|---|---|---|---|
| 10-08 | user, S2: the showroom uses the third-person character, not FP arms. It has motion keys Draw / Inspect / Reload (display character only). | live | — | weapon_showroom/PLAN.md |
| 10-10 | ★-default I1–I7 (user: "start on the plan", no picks). I1 A: push in over the shoulder (3rd). I2 A: everyone sees it (InspectEndsAt). I3: V / d-pad down / touch INSPECT. I4 A: V restarts. **I5 A: one motion for all guns, long guns lift a little more (B, a flourish per gun, was not chosen)**. I6 A: soft clicks. I7 A: matches only. | live | InspectConfig; rollback code/lead/before | gun_inspect/PLAN.md §11, CHANGES.md |
| 10-10 | user: "make it smoother". The inspect uses a monotone cubic per channel, with peak 934°/s (was 2170). | live | before copies code/lead/smooth/before | mem:gun-inspect-plan |
| 10-11 | user: "Fix the walking/running animation ... 1st & 3rd person ... gun look more smoothly", and inspect "more natural". FP ViewGun layers: stride bob on the head-bob clock, run carry (> 55 % of top speed), inertia spring (ω 11, ζ 0.5, 4° strafe roll, landing kick > 20 studs/s), look slide, breathing (0.22 Hz). Head-bob dip is s². FP inspect: left side → turned round → right side, no full spin. 3rd person: chest carry plus a **two-handed hold via IK** (`AvatarRig.reachArm`). | live; **FP walk bob never seen in a live playtest** | code/before + manifest swap | walk_anim/CHANGES.md, mem:walk-anim-polish |
| 10-11 | user: "Add a VFX shot effect from the muzzle of each gun", then "move the muzzle splash to the gun barrel in first person & 3rd person". The rig rides the visible barrel. Tips are measured because the guns are yawed 16° and Grip.Muzzle sits 0.26–0.48 studs off the tip. FP barrel within 5 studs: size × 0.7. Open: FP globs and drips fall in front of the view gun. | live (0.000 studs both views) | the old splash stays as the fallback | muzzle_vfx/CHANGES.md, muzzle_barrel_check/NOTES.md, mem:muzzle-shot |
| 10-14 | ★-default D7 A: Quick Melee is a gun-butt swing played in both views (MeleeMotion). | live | `MeleeConfig` attribute `Enabled` | gameplay_new_live/melee/CHANGES.md |
| 10-14 | ★-default D8 A: slide skid pose on the **local puppet only** (remote players see an upright glide). | live (partial) | `SlideConfig.Enabled` | gameplay_new_live/slide/CHANGES.md; tester MOVE-6 / CHAR-2 |
| 10-19 | ★-default WeaponSlots D29 A: "The row stays still" while shooting. This is the HUD gun card (B, a small kick per shot, was not chosen), not the 3D gun. | live | build/weapons/rollback.lua | gameplay_hud_trythis/PLAN.md §7b |
| 10-18 | tester plan, all planned-not-built: AN1 3rd-person reload (local + remote), AN2 draw on switch (reuse the showroom's 0.6 s Draw), AN3 others see the slide, AN7 melee pose by eye, MD8 / CHAR-11 `Grip.Support` on every gun + per-archetype holds (rifle chest, pistol two-hand low, RPG shoulder, sniper cheek), CHAR-12 clipping pass, **CHAR-18 FP view gun has no arms, recoil kick or draw** (P2, P1 if FP ships), WEAPONS-10 no reload / switch animation live. | planned-not-built | — | tester_build/PLAN.md §6, audit/DIGEST.md CHAR / WEAPONS |

### 7.3 Weapons (ADS zoom, straight shots, grenade, recharge, passives)

| Date | Decision | Status | Switch / rollback | Source |
|---|---|---|---|---|
| 10-03 | user wants the Ivory_Arsenal guns and mechanics (Burst / Pellets / Rocket / SemiAuto). The stats were Claude's. | live | — | mem:ivory-arsenal-weapons, arsenal/CHANGES.md |
| 10-07 | user ("Controls decision (asked)"): **hold RMB = zoom**; the quick grenade moves to **G** (E no longer throws). Pad: L3 toggles zoom (the tester plan calls this "your 10-07 L3-click zoom"). Touch: ZOOM toggle. Zoom accuracy is server-side. Per-gun `Zoom` blocks: FovKick, Boom, SpreadScale, MoveSpeed (e.g. AK −18 / −7 / 0.4 / walk 15; Sniper −40 ≈ ×2.8). | live | — | aim_zoom/CHANGES.md, mem:gun-zoom-ads |
| 10-07 | user: "The only way a user can see how much ammo ... the bar next to the scope". No ammo count. | live | template `AmmoCount = false` | ability_icons/CHANGES.md |
| 10-10 | user: grenade range up (Throw.Speed 54 → 72, kept). The 2-per-life limit was **REVERTED** the same evening, so grenades are unlimited at InkCost 50. Don't reintroduce caps unasked. | reverted (limit) / live (range) | code in grenade_limit/code/after | grenade_limit/CHANGES.md, mem:grenade-limit |
| 10-11 | user: "reloading is per each gun and keeps their ammo as it is". No idle auto-reload: reload only when empty or on R. | live | — | no_idle_reload/CHANGES.md |
| 10-12 | user: "remove the bullet/ink drop", "But add a little bit". Rounds fly straight across Range, then gravity 100 (RIVALS reference). | live (in-match visual check not done) | reference/bullet_drop/backup | bullet_drop/CHANGES.md, mem:straight-shots |
| 10-12 | user: the gun recharges when you stop firing. Built, then **reverted** the same evening ("change the reloading and firing like how it was before": ink ran out faster), then rebuilt on request ("if a user stops firing it'll recharge") with `AddInk` so tank regen isn't paused. TopUpDelay 0.5 s. | live | Arsenal / WeaponService before copies (build/refill) | crosshair_redesign/build/CHANGES.md, mem:crosshair-redesign-plan |
| 10-13 | ★-default D1–D16 (temp Weapons frame). Passives are live with combat effects (the tester plan: "you turned the effects on 10-13"). **Move-speed perks were left out on purpose**, because the anti-cheat scores speed. | live | `WeaponTuning` Enabled; `PassiveConfig` | weapons_redesign/PLAN.md (line ~259); tester_build/PLAN.md D32 |
| 10-16 | ★-default D9 A / D10 A: Special 10 s use lock (5 s spawn lock). Grenade 10 s cooldown + 50 ink. RPG no cooldown. | live | `SpecialConfig.Lock.UseSeconds`, `SubWeaponConfig.GrenadeCooldown = 0` | gameplay_hud_new/PLAN.md, build/lead/CHANGES.md |
| 10-18 | tester plan (planned): C1 balance outliers, D12 RPG 6–10 s re-arm, D13 keep the pace, D14 melee ~5 studs + lunge (reverses 10-14 D7 on tester servers only), WEAPONS-15 pad zoom (L3) vs LT = squid, WEAPONS-18 round pips, the asset list's "Sniper scope overlay: missing" (P2). | planned-not-built | G17 TesterBuild | tester_build/PLAN.md §5 / §12, audit/DIGEST.md WEAPONS |

### 7.4 Crosshair and HUD (CrosshairRig, squid tilt, no RELOADING / LOW INK, gauge vs ink arc, Figma looks)

| Date | Decision | Status | Switch / rollback | Source |
|---|---|---|---|---|
| 10-07 | user: "Reduce the size of the crosshair". The gauge works and hides ~2 s after the last shot. | live (behaviour kept in the rig) | — | crosshair_ink/CHANGES.md |
| 10-10 | user: "Remove the '+1' next to the enemy". Nothing pops beside the crosshair. | live | — | crosshair_points_off/CHANGES.md |
| 10-11 | user: the HUD key column went back to plain labels + caps (no pills), and the "+p" feed moved clear of the crosshair line. | live | pills in Drafts.HudRedesignBackups | mem:hud-redesign-plan |
| 10-12 | user: "make this live" (★-default D1–D9) gives the per-class **CrosshairRig**: Rifle (AK, Burst), Pistol (D5 compact cross), Shotgun (D6 pellet ring), Sniper "( · )" brackets + charge ring, Explosive (RPG), SMG (D8, ready for a future SMG); D7 hit ticks; bloom open 30/s, close 14/s. User follow-up: the squid tilt goes **±20° toward the way you move** (0.05 s snap). | live | `Screen.Crosshair` `CrosshairStyle = "Classic"` | crosshair_redesign/PLAN.md §2 / §4, build/CHANGES.md |
| 10-12 | user: "Remove the reloading text chat". No RELOADING text and no reload bar; a reload shows as the gauge rising. | live | — | crosshair_redesign/build/CHANGES.md |
| 10-12 | user: "Also remove the low ink text". **No LOW INK text** (the tester plan's owner-picks review protects this). | live | — | crosshair_redesign/build/CHANGES.md; mem:owner-picks-in-plans |
| 10-12 | user: "Change the color of the ink bar to the color of the team". This **reverses ★ D3 (white)**. | live | — | crosshair_redesign/build/CHANGES.md |
| 10-12 | user: "Crosshair shifting right and left when in squid mode". The side comes from sideways movement only (`Motion.SideTurn` removed). | live | — | mem:crosshair-redesign-plan, mem:live-reduce-motion |
| 10-15 | ★-default D5 A / D6 A: the player's crosshair settings (dot, width, length, colour, outline) restyle **every** gun's crosshair and keep the shapes. Defaults = today's look. | live | CrosshairRig attribute `UseSettings` | settings_inkshot/build/crosshair/CHANGES.md |
| 10-16 | **user (Decided) D19: "the live CrosshairRig, with your hit colours"**. ★-default D22 A (yellow = headshot or 60+ damage), D23 A (white with a faint soft edge; the navy outline went), D24 A (bubbles and bar in team ink), recharge bubbles. | live | `CrosshairConfig.Switches.SoftEdge / Bubbles / HitTint = false` | gameplay_hud_new/PLAN.md §9, build/crosshair/CHANGES.md |
| 10-16 | user (Decided) D4: the gun row is "just bigger ... no effects" (keep their Figma look). ★-default **D14 A: rows not in the frame (Reload, Slide, Inspect, Lobby) keep working with no hint**. The user wants the bottom rows big like RIVALS (BigRows 1.25). | live | `BigRows`; rollback.lua | gameplay_hud_new/PLAN.md, mem:gameplay-hud-new-plan |
| 10-11 | user pattern: the quest banner glow was added on request, then "Just remove the glow". | live (no glow) | Drafts.Backups.QuestBannerGlow | quest_toast_live/CHANGES.md |
| 10-19 | user: Trythis "Ink recharging" is replaced by the Figma **Ink Arc** (right of the crosshair, replacing the drop + pill). ★-default D12 A: it shows the magazine, topped up from the tank. D13 A: in on use, out 2 s after full. D19 A: only 4 key hints (Settings, Leaderboard, Grenade, Lobby); F / B work with no hint. D22 A: Settings shows **K**, not the drawn S (S walks back). | live | `Crosshair.GaugeStyle = "Arc"`; module attribute `GaugeStyle = "Pill"`; rollback.lua | gameplay_hud_trythis/PLAN.md §8, build/arc + build/lead/CHANGES.md |
| 10-18 | tester plan (planned): U4 tips beside the crosshair gauge (explicitly not the removed LOW INK text), U5 the G slot greys out with no text, U6 no new HUD caps for Squid / Slide, WEAPONS-18 round pips, sniper scope overlay (missing asset). | planned-not-built | — | tester_build/PLAN.md §5 / §12 header |

### 7.5 Movement (slide, melee, jump pads, Super Jump, respawn grace, InCombat lock, anti-cheat)

| Date | Decision | Status | Switch / rollback | Source |
|---|---|---|---|---|
| 10-01 | session (INKWAVE port): squid swim speed lines (FXController.SpeedLines). They are scaled by Camera Shake. | live | — | speedlines/CHANGES.md; DIGEST MOVE "now" |
| 10-09 | user: "make these jump pads work ... launched up". 40-stud launch; server `MovementValidator.GrantLaunch`, no remote. User verified 5 launches with 0 flags. **TestingMap only**; bots never use pads. | live | `JumpPadConfig` | jump_pads/CHANGES.md, mem:jump-pads |
| 10-11 | user: "only see 4 jumping ways". Super Jump pins 1–9, Base moved 4 → 0. | live | — | super_jump_all_pins/CHANGES.md |
| 10-11 | user: auto-respawn "after 5 seconds" past 0. `RespawnReadyAt` + AutoGrace 5; shortest death 5 s. | live | — | respawn_grace/CHANGES.md |
| 10-11 | user picked "out of combat only" for Lobby [L]. QuitCombatLock 5 s (`InCombat`). L is one press (lobby_leave_instant). | live | RotationService `AllowQuit` / `QuitCombatLock` | mem:lobby-button, mem:bugfix-batch-2026-10-11 |
| 10-12 | user picked **every** live-audit fix. Stall tolerance (MaxStall 3 s). Sustained over-speed pull-back (2 s window, cap × 1.3). Flag-drop rules (`ShouldDropCarried` on Teleport / Flight / pull-backs). Full speed below 24 fps (MaxFrameDt 0.2). Shot origin carried along the observed velocity (≤ 0.35 s, ≤ 36 studs) for "the shooter moving fast (jump pads, falls, ping)". Anti-cheat enforces only outside Studio. | live | per-fix rollbacks in live_audit_2026-10-12/FIXES.md | live_fix_movement, live_fix_shots/CHANGES.md, mem:live-audit-2026-10-12 |
| 10-13 | session (weapons redesign): no move-speed perks, because the anti-cheat speed watch and bots make per-player speed changes costly. | design rule | — | weapons_redesign/PLAN.md |
| 10-14 | ★-default D8 A (B, a squid-dash, was not chosen): **Slide** in kid form, grounded, moving. 0.45 s at ×1.6 (24 → 38.4 studs/s), 1.6 s cooldown, camera dip 1 stud. **Firing allowed.** No slide on enemy ink. Server `GrantSlide` 38.4 for 1.25 s (server cooldown 1.3 s). C / LB / touch SLIDE; LCtrl spare from 10-15. | live (no sound, local pose only) | `SlideConfig.Enabled` | gameplay_new/PLAN.md D8, gameplay_new_live/slide/CHANGES.md |
| 10-14 | ★-default D6 A / D7 A: **Quick Melee F** / R3 / touch. 70 damage, 2.6 studs, 0.25 s wind-up, 0.9 s cooldown, kid form only. | live | `MeleeConfig` attribute `Enabled` | gameplay_new_live/melee/CHANGES.md |
| 10-18 | user: Test Arena removed. The rotation is Tidewater + TestingMap, so pads exist only on TestingMap. | live | — | mem:test-arena-removed |
| 10-18 | tester plan (planned): C4 finish the slide (sound, replicated pose, skid trail, deny tick), MOVE-2 false Flight reports drop flags, MOVE-8 FOV pulses not scaled by Camera Shake, MOVE-12 near-camera self fade, V5 / MD2 / S11 readable jump pads, L8 bots use pads, N1 / WEAPONS-12 lag pass on shots fired off pads and falls, G12 / D19 anti-cheat log-only for testers. | planned-not-built | G17 | tester_build/PLAN.md, audit/DIGEST.md MOVE |

### 7.6 Input (keys)

| Date | Decision | Status | Switch / rollback | Source |
|---|---|---|---|---|
| 10-07 | user: RMB hold zoom, G grenade (E freed), pad L3 zoom toggle, touch ZOOM. | live | — | aim_zoom/CHANGES.md |
| 10-10 | ★-default I3: V inspect, d-pad down tap, touch INSPECT. | live | — | gun_inspect/PLAN.md |
| 10-11 | user: L lobby (keyboard only, no pad button). Super Jump 1–9 / 0 on the held map. | live | — | mem:lobby-button, super_jump_all_pins |
| 10-14 | ★-default GameplayNew input: B emote (pad d-pad down hold 0.3 s; a tap = inspect), C / LB slide, F / R3 melee, RB cycle, **hold Left Alt frees the cursor** (D13 A, firing paused). | live | InputConfig attribute `GameplayNewInput = false` | gameplay_new_live/input/CHANGES.md |
| 10-15 | ★-default rebind D7 A / D9 A / **D10 A**: keyboard and mouse only; 20 rebindable rows; WASD, Esc, K and Super Jump 1–9 fixed. **The user's own frame had "Crouch / Slide (C / SHIFT)" and "Aim (RMB / Q)". These were changed because Shift is squid and Q was the Special.** | live | — | settings_inkshot/PLAN.md §2 / §8 |
| 10-16 | ★-default D8 A: **Special → X** (4 and Q freed), G grenade, **Z = Ability 2 SOON (unbound)**. D6 A: B drops the flag while carrying. D7 A: Menu hint K. | live | InputConfig attribute `HudNewInput = false` | gameplay_hud_new/build/input/CHANGES.md |
| 10-17 | ★-default LoadoutSelect D14 A (Q / E + arrows; arrows hidden 10-18 via `ShowArrows`), D15 A (keys 1–5), D19 A (X / Z). These are menu context. | live | `ShowArrows` | loadout_select/PLAN.md, mem:loadout-select-plan |
| 10-19 | ★-default Trythis D22 A: the Settings cap reads K. | live | — | gameplay_hud_trythis/PLAN.md |
| 10-11 | weapon-ideas D2 proposed E and C for ability slots 2 and 3. **Superseded**: C = slide (10-14), Z = Ability 2 (10-16). | superseded | — | weapon_ideas/PLAN.md §5 |
| 10-18 | tester D29 ★: phone Toggle Squid ON, **PC Q as a 2nd squid key**, pad "FPS" preset opt-in only (LT zoom, B / L3 squid); L3 zoom stays the pad default. | planned-not-built | — | tester_build/PLAN.md §12 |

**Key map today** (DIGEST MOVE "now", 10-18; GameplayNew / HudNew input):
- Keyboard: LMB fire, **Shift squid**, Space jump, G grenade, X special, R reload, RMB zoom, C / LCtrl slide, F melee,
  B emote, V inspect, M map (tap latch), 1–3 slots, Tab board, L lobby, K settings, LAlt cursor.
- Pad: RT fire, LT squid, A jump, B grenade, Y special, X reload, LB slide, RB cycle, L3 zoom, R3 melee, View map,
  d-pad slots / emote / inspect. Every pad button is taken (HudKeycaps note in DIGEST MOVE-3).
- Free in gameplay (docs): Q, 4 (Gameplay; still pin 4 on the map), E (inferred: freed 10-07, used only in menus).
  Z is reserved (SOON). There is no CameraView keybind (only the Settings row; aim_assist_settings/CHANGES.md).

### 7.7 Motion and accessibility

| Date | Decision | Status | Switch / rollback | Source |
|---|---|---|---|---|
| 10-09 | user: UI ink-splat motion at **1/4 speed** (`InkSplat.TimeScale 4`). UI only, not 3D or camera. | live | `MotionStyle = "Goo"` | ui_motion/PLAN.md, mem:ui-motion-plan |
| 10-12 | user: "Full death animation playing" live. | live | `FullMotion = true` on SplattedScreen + SplatWipe (`false` = rollback) | live_bugs_2026-10-12/CHANGES.md |
| 10-12 | **user: "ignore it game-wide ... One switch; can be reverted."** Reduce Motion is ignored for everyone. The user's own Player has Reduce Motion ON. | live | `HonorReducedMotion = false` on `Client.UI.UiFx` and `ReplicatedFirst.LoadingScreen` | live_fix_motion/CHANGES.md, mem:live-reduce-motion |
| 10-12 | ★ D9 "no tilt with reduced motion" is in effect superseded by the game-wide ignore (inferred: it depends on CrosshairRig reading `UiFx.IsReducedMotion`). | superseded (inferred) | — | crosshair_redesign/PLAN.md D9 |
| existing | Camera Shake 0–1 scales shake, the kill FOV punch and speed lines. It does **not** scale the swim / takeoff / flight FOV kicks, the landing dip or the slide dip (MOVE-8). | live | — | tester_build/audit/DIGEST.md MOVE-8 |
| 10-18 | tester M3 / D30 ★: our own "Screen effects" toggle, **OFF by default** ("everyone gets the full motion you chose"). It would calm FOV pulses, speed lines, kill flash, wipes and goo. | planned-not-built | — | tester_build/PLAN.md §5 / §12 |

### 7.8 IP safety (`ip_safe_redesign/PLAN.md`, 2026-10-12/13; nothing built; D1–D9 still open on 10-18)

**Flagged as patent risk (Nintendo US patents, most to 2034–2044), relevant to movement:**
- Movement or look that depends on the colour underfoot ('492, '767): fast swim in your own ink, climbing inked walls,
  hiding in ink, enemy ink slowing or hurting you. **The live slide's "no slide on enemy ink" rule is on the tester
  plan's patent-close list (I2).**
- A form-change button while on your own colour ('986): the squid on Shift.
- Charge-and-launch up an inked wall ('991 / '666), a direction-reversing jump out of hiding ('265), three-team mode
  ('136): "Don't build them".
- Ink rails you paint yourself: rejected ("close"). Keeping the squid and renaming it: rejected.
- Dead → overhead stage view → pick a teammate to land on ('698, to ~2043) plus the map family (3D stage filmed by a
  second camera): today's respawn Super Jump and diorama map. The tester plan (I2) notes the user rebuilt Super Jump on
  10-11 and 10-16, so this "waits for your answer" (IP D6).
- One shot that paints and attacks ('953), paint pattern per weapon ('879), victim burst ('230), paint rendering ('186):
  these are not movement, but the rework's ink FX must not add colour rules.
- weapon_ideas B11 "Ink Trail" (a strip of your ink "for instant swim routes") is a colour-underfoot idea (inferred
  against the rules above).

**Recommended (★, open):**
- D1 A **Ink Surge**: a stamina slide on any surface, on the same Shift action. Burst ~40, settling to ~32 over 0.8 s.
  Stamina 0–100, drain 30/s, refill 35/s after 0.6 s, needs ≥ 20 to start. Slide-jump keeps speed.
  **No shooting while sliding.** A crouch-height collider. Stamina shown as a thin arc beside the crosshair gauge.
  Rollback `PlayerConfig.Movement.Style = "Surge"/"Classic"`.
- D2 **wall-run (≤ 1.0 s) + mantle (≤ ~6 studs) on any wall**. The other options are Ink Grapple or pads only.
- §5.2 D: **Ink Grapple as an ability** is "Far" from the patents (vertical ✔, size L), and "A, with D as an optional
  utility ability, is the strongest mix". It "fits the Roblox-FPS direction: RIVALS-style slides".
- D3 a Camo ability. D6 a: base respawn + launch pads (the JumpPads code). D7 a combat-charged special. A flat 2D map.
- No US claim was found for: ink refill in your own paint, a special gauge, a mid-life jump without death or overhead
  view, a flat 2D minimap.
- §9 keeps "the RIVALS-style crosshair and loading screen".

### 7.9 Tester build (10-18; plan only, nothing built). Items that touch camera, FP, movement, crosshair or gun animation

| ID | What | Recommendation | Source |
|---|---|---|---|
| L10 | First person for everyone | Later, M; "only if you ask"; needs arms, recoil, draw | PLAN §8 |
| CHAR-18 | FP view gun has no arms, recoil kick or draw (no Fire / switch / throw inputs) | P2; P1 if FP opens | DIGEST CHAR |
| CHAR (question) | "Should first person stay Studio-only for testers?" | asked, unanswered | DIGEST CHAR questions |
| VFX (question) | "Will testers ever play in first person?" It decides muzzle-glob and point-blank goo tuning near the camera | asked, unanswered | DIGEST VFX questions |
| WEAPONS-10 / CHAR-1 / AN1 | No reload pose live (only the FP ViewGun dip) | port the showroom Reload keys via ReloadEndsAt | DIGEST, PLAN §6 |
| CHAR-10 / AN2 | No draw on slot switch | the showroom's 0.6 s Draw on ActiveSlot change | DIGEST, PLAN §6 |
| CHAR-11 / MD8 | One generic hold; no `Grip.Support` on any of the 7 models | Support attachments + per-archetype holds | DIGEST, tables.md |
| CHAR-12 | Clipping (inspect behind the tank, barrels through walls in 3rd person) | 10-avatar sheet | DIGEST |
| C4 / MOVE-6 / ABIL-4 / ABIL-5 / ABIL-14 / AN3 / V16 / S3 | Slide: silent, local pose only, no cooldown readout, silent refusals | skid SFX, replicated pose, trail, deny tick; **no C cap (D14)** | PLAN §5, DIGEST |
| C3 / MOVE-7 / ABIL-10 / AN7 / V9 / D14 | Melee reach 2.6 misses moving targets | ★ ~5 studs + small lunge (tester servers, reverses 10-14) | PLAN §5 / §12 |
| M1 / MOVE-4 | Phone swim-jump with one thumb | ★ Toggle Squid ON on phones (D29) | PLAN §5 |
| M2 / MOVE-5 | Shift opens Windows Sticky Keys | ★ Q as a 2nd squid key (D29) | PLAN §5 |
| M3 / MOVE-8 / D30 | Comfort: FOV kicks and dips not scaled | ★ own "Screen effects" toggle, off by default | PLAN §5 / §12 |
| M4 / D35 | No haptics | ★ on for pads, light on phones | PLAN §5 / §12 |
| M5 / WEAPONS-15 | Pad LT = squid, zoom = L3 | ★ opt-in FPS preset only | PLAN §5 / §12 |
| M6 / MOVE-12 / MOVE-13 | Close camera doesn't fade your character; stale labels ("Crouch / Slide", Special 4 / Q, LCtrl = Mac right-click) | fade under ~5 studs; fix text | PLAN §5, DIGEST |
| MOVE-1 / G6 / U1 / U4 / U6 | Nothing teaches squid, refill, slide or Super Jump | controls card + tips; no new HUD caps | PLAN §4 / §5 |
| MOVE-2 | False Movement.Flight reports drop CTF flags | fix probe / exemption | DIGEST |
| MOVE-9 | Pull-backs invisible | count per player; "connection hiccup" toast | DIGEST |
| MOVE-10 / G9 | No real pad / phone pass | checklist incl. slide, melee, L3 zoom | DIGEST, PLAN §4 |
| MOVE-11 / V5 / MD2 / S11 / L8 | Jump pads have no own feedback; bots ignore them | geyser, sound, prop; bots later | PLAN §6 / §8 |
| N1 / WEAPONS-12 | Lag pass on shots fired off pads and falls | measure at 150–250 ms | PLAN §7 |
| VFX-16 / V11 | Killer's view not camera-safe at point blank | CameraSafe within ~6 studs | DIGEST, PLAN §6 |
| F10 / VFX-6 / VFX-7 | Double shakes; slam shake mid-air | fix | PLAN §6 |
| V10 | Hit-stop 40–70 ms on melee / slam; near-miss whiz | add (P2) | PLAN §6 |
| WEAPONS-18 + asset | Round pips for low-capacity guns; **sniper scope overlay missing** | add (P2) | DIGEST WEAPONS |
| U4 / U5 / U3 | Tips beside the crosshair gauge; the G slot greys with no text; ink colour already on the gauge | keep the owner's HUD rules | PLAN §5 |
| D19 / G12 | Anti-cheat kicks | ★ log-only for the closed test | PLAN §12 |
| D26 | Devices | ★ PC + phone + pad on PC (consoles off) | PLAN §12 |
| G17 | Tester-only reversals | one TesterBuild switch | PLAN §4 |
| I2 / I3 / D22 | Patent-close rules (incl. "the slide blocked by enemy ink"); squid / paint / map decisions | after IP D5 / D6; I3 before launch | PLAN §7 / §12 |

---

### 7.10 General working preferences the docs record

| Preference | Evidence (date) | Source |
|---|---|---|
| Never silently undo an earlier pick. State each reversal with its date, keep it behind a switch, and list all reversals in one place. | 10-18 tester review found ~10 quiet reversals | mem:owner-picks-in-plans; tester_build/PLAN.md §12 header |
| The user trims additions and keeps their Figma looks. | gun row "just bigger ... no effects" (10-16); quest glow removed (10-11); key pills reverted (10-11); grenade cap reverted (10-10); SpawnCut reverted (10-10); refill reverted, then rebuilt to the user's spec (10-12); lobby locked mouse replaced (10-18) | mem:gameplay-hud-new-plan, quest_toast_live, mem:hud-redesign-plan, grenade_limit, spawn_in, crosshair_redesign/build, lobby_camera |
| Every new thing ships behind a rollback switch or attribute (dispatcher + V1 for UI). | user's own words 10-12: "One switch; can be reverted."; go-live skill; kill-switch sheet | live_fix_motion/CHANGES.md; mem:roblox-ui-go-live-skill; tester_build/PLAN.md §11 |
| "Go with all the recommendations" is common, so ★ picks become builds. Mark ★ carefully, because they are later read as the user's picks. | inspect, crosshair, weapons, settings, teleport, Trythis, HUDNew | the CHANGES.md headers listed above |
| The user wants to see the look and motion first (videos / previews), and build only if they like it. | 10-11 HUD redesign; titles | mem:hud-redesign-plan, mem:titles-plan |
| "Open multiple chats/worktrees" = parallel agents with Studio-sharing rules; the coordinator runs suites and playtests one at a time. | 10-11, 10-14, 10-19 | mem:parallel-agents-workflow |
| The user playtests in the same Studio and stops other playtests ("I'll test it myself"). | 10-11, 10-12, 10-18 | mem:muzzle-shot, mem:crosshair-redesign-plan, mem:lobby-camera |
| Live-vs-Studio matters: the user's Player has Reduce Motion ON; anti-cheat enforces only live. | 10-12 | mem:live-reduce-motion, mem:live-audit-2026-10-12 |
| Ink is the limit (no per-life caps); ink economy and firing feel must not change by side effect. | 10-10, 10-12 | mem:grenade-limit, mem:crosshair-redesign-plan |
| RIVALS is the recurring reference (crosshair, straight shots, weapons, death screen, bottom rows). | 10-12..10-20 | crosshair_redesign, bullet_drop, weapons_redesign, deathscreen_inkshot, mem:gameplay-hud-new-plan |
| No extra key caps or hints. New keys work without a hint unless the user draws one. | HUDNew D14 (10-16), Trythis D19 (10-19) | gameplay_hud_new/PLAN.md, gameplay_hud_trythis/PLAN.md |
| No added effects on gun selection; keep slime to abilities, roster, points and call-outs. | 10-16 | mem:gameplay-hud-new-plan |
| Don't add Splatoon terms, colour-underfoot rules or teammate-pick respawns. | 10-12 | mem:ip-risk-review |

---

#### Unverified
- Whether `CameraConfig.FirstPerson.StudioOnly` is still `true` today. The last confirmation is the tester audit
  (CameraConfig:316-319, 10-18); nothing after 10-18 mentions it.
- The current `ThirdPersonBoomKeys` contents: `{}` on 10-11, with "Lobby" added 10-18 (inferred from lobby_camera).
- The Studio test profile (LiamBorn) CameraView value: left on "First" on 10-10 (first_person_camera), restored to
  "Third" in settings_live. Its current value is unknown.
- Whether CrosshairRig's squid tilt still checks `UiFx.IsReducedMotion` (D9) after the 10-12 game-wide ignore.
- The pad L3 zoom: aim_zoom/CHANGES.md records only RMB + G as "asked". The tester plan calls L3 "your 10-07" pick.
- Whether the user ever answered IP D1–D9 in the Claude Doc's "Your pick" dropdowns (artifact 6aee74d6…). Local docs
  say open as of 10-18.
- E key in gameplay: free per aim_zoom (10-07); not re-checked against today's InputConfig.
- Showroom S2 status: memory says the showroom was BUILT on 10-08 (not re-read here).

#### Risks (owner-decision side, for an FP + fast-movement rework)
- **Reversal risk:** opening FP reverses 10-11 + 10-15 picks. Say so, keep `StudioOnly` as the rollback, and default
  CameraView to "Third" unless the user says otherwise.
- **FP arms:** the only owner ruling (10-08 S2) preferred the third-person character to the reference's FP arms. The new
  references show hands, so ask rather than assume.
- **Per-gun animation vs I5:** the 10-10 ★ was "one motion for all guns". Per-gun FP sets are a new ask for run / fire,
  so leave the inspect alone unless asked.
- **HUD drift:** the rework must not bring back RELOADING / LOW INK text, ammo numbers, extra key caps, a white gauge
  (team ink since 10-12), the navy outline (D23), or effects on the gun row. Crosshair changes must keep the live
  CrosshairRig + hit colours (user-decided D19) and the player crosshair settings (D5). The Trythis ink arc is the live
  gauge.
- **Motion:** Reduce Motion is ignored game-wide by the user. FP bob, lean, roll and speed lines play for everyone;
  only Camera Shake (0–1) and the planned "Screen effects" toggle (off by default) can calm them.
- **Movement and IP:** any speed tied to ink colour, a form-change button on own colour, charge-launch up inked walls
  or ink rails is flagged. The live slide's enemy-ink block is already patent-close. Grapple, wall-run / mantle, a
  stamina slide on any surface and launch pads are the IP plan's safe set.
- **Movement and anti-cheat:** fast movement needs server grants (pattern: `GrantLaunch`, `GrantSlide`). The 10-12
  sustained pull-back (2 s × 1.3), the flag-drop rules and the shot-origin carry (≤ 36 studs) were fixes the user
  approved; faster moves must fit them. Move-speed perks were avoided on purpose (10-13).
- **Shift conflict:** Shift = squid today, and IP D1 A (Ink Surge) would reuse Shift. A Shift sprint collides with both.
  The user's own Figma frame put Slide on SHIFT (changed 10-15).
- **Shooting while sliding:** the live slide allows it (10-14). IP Ink Surge says no. The RIVALS reference fires on the
  move.

#### Open questions for the lead
1. **Default view**: should new players start in first person or third? Existing profiles keep "Third" unless the plan
   changes the default. Should the switch be offered on every device (phone / pad), or PC first?
2. **Keep the Studio-only switch** as the rollback (`StudioOnly = true` brings back 10-11), and say "reverses your
   10-11 pick (reconfirmed 10-15)" in the plan?
3. **A key to toggle 1st / 3rd** mid-match, or only the Settings row? Free keys are Q, 4, E (inferred). HUD rule: no
   extra caps.
4. **Sprint**: is there one at all (run 24 is the top speed today)? Hold or toggle? Which key, given Shift = squid
   (and Ink Surge), LCtrl / C = slide, Q free but proposed as a 2nd squid key (tester D29), and every pad button taken
   (L3 = zoom toggle, the user's 10-07)?
5. **Which RIVALS moves**: grapple (IP §5.2 D as an ability: on Z, today "SOON"?), a longer / faster slide (today 0.45 s
   ×1.6, 1.6 s cooldown), slide-jump momentum, wall-run / mantle (IP D2), double jump / dash (weapon ideas B1 / B3)?
   Each needs a server grant.
6. **Squid in FP**: keep today's pop to third person on Shift / swim / Super Jump / inspect-off, or a first-person squid
   view? This is tied to the open IP D1 (Ink Surge vs Goo Form).
7. **Shoot while sliding** (live) or not (IP Ink Surge)?
8. **FP hands / arms** (gloved like ref2 or bare), or keep the floating gun? This is against the 10-08 S2 "third person,
   not FP arms" showroom choice.
9. **Per-gun animation scope**: FP only, or also third-person puppets (AN1 reload, AN2 draw, CHAR-11 per-gun holds)?
   Keep the inspect as one motion for all guns (I5 A)?
10. **Recoil kick on the view gun and camera** (CHAR-18): how strong, per gun? Keep the HUD gun card still (D29)?
11. **Crosshair**: keep the live per-class rig (D19) as is in FP, or change shapes "if needed" (e.g. RIVALS brackets for
    rifles, spread while moving)? Add a **full-screen sniper scope** like ref1 (today: zoom ×2.8 + brackets ±70; the
    tester audit lists a scope overlay as missing)? The ink arc stays where it is?
12. **Bob / lean / roll / speed-line strength**, and should the Camera Shake slider or the planned "Screen effects"
    toggle scale them (Reduce Motion stays ignored)?
13. **FOV**: keep FP = setting +38° h (10-10 reference) or retune to the new references? Settings range 65–100 (D2 A).
14. **Shot origin in FP**: stay at the gameplay muzzle (chest + right 1 + forward 2, trail fade 7 studs) or move to the
    eye / visible barrel? The latter touches the 10-12 origin checks.
15. **Lobby, death cam, map / Super Jump flight**: stay third person (10-18 lobby = match camera, unarmed; 10-17 death cam
    unchanged; 10-17 map V2)?
16. **Testers**: does FP ship to the closed test? If so, CHAR-18 (arms / recoil / draw) moves to P1, and muzzle globs
    and point-blank goo near the lens need tuning (tester questions).

## 8. Hooks table — feature → file → function → risk

Line numbers are in the copies named in §0 and in each section. Risk: **low** = pure module / one call site with specs;
**medium** = touches shared state, specs pin it, or needs measuring; **high** = server validation, input space or many files.
"P" = place path prefix `StarterPlayer.StarterPlayerScripts.Client` (client) / `ServerScriptService.Server` (server) /
`ReplicatedStorage.Shared` (shared).

### 8a. Camera and the 1st / 3rd person switch
| Feature | File (place) | Function / line | Risk | Why |
|---|---|---|---|---|
| FP as a real player option | Shared `Config.CameraConfig` | `FirstPerson.StudioOnly` :319 (→ `FirstPerson.allowedView` :91; `SettingsLayout` row `StudioOnly`) | **medium** | one flag opens camera + Settings row on all 3 screens; 4 specs pin it (FirstPerson.spec :57-79 incl. exact source string at CameraController:537, SettingsVisibility, SettingsInkShot :153, LobbyCamera :129); test profiles saved on "First" go FP at once; reverses the user's 10-11 pick → state it, keep the flag as rollback |
| View toggle (key / pad / touch) | Shared `Config.InputConfig` + Client `Controllers.InputController` | new action in `ACTIONS` + 4 `CONTEXTS` (:372-446), Signal + `onAction` :207; handler → `SettingsController:Set("CameraView")` or a session override read beside `allowedView` (CameraController:537) | **medium-high** | InputBindings `error`s at load on any clash (:142) → no input at all; Coverage spec forbids keyboard-only actions; **no free pad button** (needs a LongPress / TapLatch share); V = Inspect; Set() hits the 1 s save debounce (rate 1/s) |
| View toggle, keyboard-only variant | Shared `Input.KeyBinds` | `ROW_SPECS` :265 `Hud` row + raw `UserInputService` read (Lobby / Tab / Alt pattern) | **low** | avoids Coverage; pad / touch get the Settings row only |
| FP landing dip / slide tilt / sprint bob | Client `Controllers.CameraController.FirstPerson` + `CameraConfig.FirstPerson` | `stepEye` :175, `stepFeel` :144, `compose` :209 (extend `Feel` with pitch / dip); pass slide / sprint / landing state from `stepFollow` :537-546 | **low** | pure module with specs; reuse FollowRig's dip (16 studs/s, 0.045 per stud/s, max 1.8, ω 13 ζ 0.82); `BobSpeed 24` normalises bob + lean today |
| Hard-landing / jump / slide events for the camera | Client `Controllers.MovementController` | `handleEvents` :752 (add `HardLanded(weight)` — StepEvents already has it); `Landed(landSpeed)`, `Jumped`, `SlideChanged` exist | **low** | signals only |
| Sprint FOV kick | Client `Controllers.CameraController` | `SetFovKick("Sprint", deg)` :927 (or `FollowRig.autoFovKick` :273) | **low** | kicks are not scaled by Camera Shake (tester MOVE-8) |
| FP sensitivity | `CameraController` | `SetLookScale("FirstPerson", s)` :938 driven by the blend | **low** | multiplies with the zoom look scale |
| Per-view pitch range | `CameraController` | `applyLook` clamp :507 (`CameraConfig.Pitch`) | **medium** | aim assist + FollowRig assume one range |
| Keep 3rd person in more states | `CameraController.FirstPerson` | `wanted` :99 / `ThirdPersonBoomKeys` :327 + `SetBoomModifier(key, 0)` from the owner | **low** | map / admin spectate overwrite the camera but keep FP hidden-body + view gun (**medium** if left) |
| Speed lines when running fast | Client `Controllers.FXController` (+ `.SpeedLines`, `FXConfig.Screen.SpeedLines`) | `updateLocal` ~:1667 (`SetMotion` gate is `Submerged` only; thresholds 26 / 47.2 are swim numbers) | **low** | FXController is at the 200-local limit → child module |
| Scope / FP zoom strength | Client `Controllers.WeaponController` + `CameraController` | `applyPresentation` :765 (+ new `Zoom.FirstPersonFovKick` or a multiplicative FOV path before the kick sum at CameraController :673); keep `GetZoomLookScale` :950 matched | **medium** | WeaponController main chunk has 1 spare register; Zoom.spec needs a Zoom block on every gun |

### 8b. View gun, arms and per-gun animation
| Feature | File (place) | Function / line | Risk | Why |
|---|---|---|---|---|
| Per-gun FP pose sets (idle / walk / sprint / slide / jump / land / ADS) | Client `CharacterVisualController.ViewGun` + `CameraConfig.FirstPerson.Gun` | `ViewGun.step` :142; add `Gun.Weapons[id]` overrides + `Input.WeaponId` (CVC `onCameraRendered` :969 passes `puppet.WeaponModelId`) | **low** | pure, 11 specs; must stay inside `onCameraRendered` (before Camera+2) or the 0.000-stud muzzle alignment breaks |
| FP fire kick (visual) | `ViewGun` | new kick spring input; zero-plumbing: pass `kid.Recoil` (PuppetAnimator spring, impulse 7 ω 22 ζ 0.45, already kicked by every local "Fire") | **low** | visual only, aim unchanged |
| Per-gun fire / burst / charge events | Client `Controllers.WeaponController` | `handleShot` :1464 (every local round passes here) → `PlayAction(id, "Fire", {WeaponId, Charge})`; burst index from `ShooterRules.BurstCount`; charge edges in `applyPresentation` :800-815 | **low** | keep tables out of the main chunk (register limit) |
| Reload keyframes | `ViewGun` + `WeaponController` | feed `ReloadChanged(reloading, endsAt)` (announce :1323) instead of the record `ReloadEndsAt` (CVC :981/:994); length = `Arsenal.GetSlot(state).Magazine.ReloadTime` | **low-medium** | server attribute is ~1 RTT late; TopUp is not predicted on the client |
| Draw / swap motion | Client `Controllers.CharacterVisualController` + `.Puppet` | `SetHeldWeapon` :1763, `Puppet:SetWeaponModel` :640 (destroys the old clone at once); length = `slot.SwitchTime` (0.3; pistol Quick Draw 0.15) | **medium** | a holster-out needs the old clone kept alive; reuse Showroom.Motion Draw (0.6 s) keys |
| FP arms / hands | new `CharacterVisualController.ViewArms` (suggested) | called in `onCameraRendered` after `ViewGun.step`; two-bone IK from `AvatarRig.reachArm` :420 to the grip and support point; parts in the same BulkMoveTo | **medium** | hidden avatar arms can't reach the view gun (≈ 2 studs ahead, beyond 1.3 arm lengths); clothing on a non-Humanoid clone; near-plane clipping at 88° v; owner's 10-08 S2 preferred no FP arms → ask |
| FP muzzle ink goo | Client `Controllers.FXController` or `Rendering.ProjectileRenderer.ShotVfx` (+ `ShotVfxConfig.MuzzleShot`) | `onLocalShot` :1530 gated on `GetFirstPersonBlend() >= 0.6`; or `MuzzleShot` :1326 `Near` branch :1349 + a per-gun look table beside `Tips` | **low-medium** | rigs pooled (MaxRigs 24), shared per-frame budget; globs / drips land in front of the FP gun today |
| Sniper scope overlay | HUD layer or `FXController.ScreenFx`; hide ViewGun in `onCameraRendered` :966 | state from `GetWeapon():IsZoomed()`, `GetZoom()`, `GetReticleState().Kind == "Charger"`, `.Charge` | **medium** | fades owned by UiScreens; laser / orb / beam start at the gameplay muzzle (no near-fade) |
| Cheaper hidden local body in FP | `CharacterVisualController.Puppet` | `_step` :1378 (place only Head + UpperTorso while `eyeHidden`) | **low-medium** | saves ~20 BulkMoved parts + a pose solve per frame (phones) |
| 3rd-person per-gun holds / reload / draw | Shared `Characters.KidPoser` / `PuppetAnimator` | `weaponArms` :272; new `"Reload"` / `"Draw"` actions via record `ReloadEndsAt` / held-gun attributes (CVC `onAttribute` :576) | **medium** | avatar proportions; `Grip.Support` attachments missing on all 7 models |
| Replicate new moves (slide, sprint, vault) to others | server grant handler + Client CVC | copy the `MeleeAt` pattern: server writes a record attribute (e.g. `SlideAt`), CVC `onAttribute` :576 / `onBind` :613 → `PlayAction` on remote puppets | **medium** | CharacterState contract forbids parallel booleans (use a Modifier / attribute); one message per event × combatants |

### 8c. Weapons and shooting in FP
| Feature | File (place) | Function / line | Risk | Why |
|---|---|---|---|---|
| Keep shots valid with an FP camera | Client `WeaponController` | `getAimSolution` :443 stays root-based → **no server change** | **low** | close-range (< 8 studs) / corner shots don't match the FP crosshair (parallax) |
| Shots from the eye or the visible barrel | `WeaponController.getAimSolution` + server `Services.WeaponService.validateOrigin` :1364 | origin within 8.32 studs of chest history, height cap, LOS | **medium** | both fit the tolerance; remote viewers see rounds leave your head; specs pin muzzle geometry (OriginLead, FireValidator, ShooterClient, WeaponRange); trail near-fade + MaxGap 6 assume the gameplay muzzle |
| Per-gun camera recoil | `WeaponController.handleShot` :1490 + `CameraConfig.Recoil` | `AddRecoil(Definition.Recoil)` | **medium** | changes real aim (balance, 2.0° clamp); keep FP kick visual-only unless rebalanced; Charger `RecoilPerCharge` unused in matches |
| Moving-while-firing for fast movement | Shared `Weapons.WeaponClient` | `GetMoveSpeed` :374 → `WeaponController.update` :1584 → `MovementController:SetWeaponMoveSpeed` :1027 | **low** code / **medium** balance | client-only (server never checks firing speed); air cones 2–4× ground on both sides |

### 8d. Crosshair
| Feature | File (place) | Function / line | Risk | Why |
|---|---|---|---|---|
| Per-gun FP crosshair style (e.g. RIVALS "( · )" ticks) | Client `UIController.MatchHud.Screens.CrosshairRig` + Shared `Config.CrosshairConfig` | `CrosshairConfig.Styles` 34-49 + `drawStyle` :1383 + `counts` table in `CrosshairRig.new` :1128-1136 + `STYLE_ORDER` :80 | **medium** | a style without a `counts` entry errors → `rigCall` drops to the Classic reticle for the whole match; specs pin "six crosshairs" |
| Per-view mapping | `CrosshairRig` | `styleFor` :271 + a new `StepInput.View` / `FirstPerson` | **low** | pure `Sim` |
| Spread while moving | `CrosshairRig` + `MatchHud` + `GameplayScreen` | `Sim.step` :321-323 ← `MatchHud.moveOption` :1347-1406 (add `Speed`, `FirstPerson = GetFirstPersonBlend()`) ← `GameplayScreen._stepCrosshair` :3143 | **low** | today walking adds 0 bloom; may stack to Max 62 px often with fast movement |
| Instant FP hit marker | `MatchHud._hookFeedback` :1418 → `GameplayScreen:OnHit` :5174 | connect `WeaponController.LocalImpact` (has `HitCombatantId`) with a dedupe vs `CombatFeedback` | **medium** | false ticks on blocked / spawn-protected targets |
| Hide / gate in FP-only or 3P-only states | `GameplayScreen._stepCrosshair` → `rig:SetVisible` :1951 (unused today) | gate the squid tilt with `FirstPerson` | **low** | `SetMapOpen` hides the whole box by `Visible` — don't fight it |
| Keep the arc clear | `CrosshairConfig.Arc` | do not edit (user's Figma Ink Arc 1059:1993) | — | any shape between x 15–39 px right of centre crosses the live arc |

### 8e. Movement and server validation
| Feature | Client hook | Server hook | Risk | Why |
|---|---|---|---|---|
| Sprint | Shared `Movement.KidMovement.TopSpeed` :36 + KidAir target :72 via a new `StepInput` / `DriverInput` field (`CharacterDriver` :60, :288-294; `MovementTypes` :64); not `SpeedScale` (admin + slide own it) | `MovementValidator.CapFor` :201 + sustained floor in `Observe` :1020 (or a new client-requestable `CharacterState` e.g. KidSprint + `CapFor` branch) | **high** | > 31.2 sustained is pulled back in ~1–2 s; raising `Run.TopSpeed` moves bots, slide grants and specs at once; no key (Shift = squid) |
| Faster slide / slide-hop | `SlideConfig`; `Slide.WhyEnd` :143 (a jump ends it); decaying air-target floor read by KidAir :65-76; `MovementController.stepSlide` :689 / `TrySlide` :1114 | extend `GrantSlide` :630 with an air-carry / sustain allowance (today `allowedWithoutSlide` :719 keeps it out) | **high** | chained slides > 31.2 / 2 s are pulled back |
| Air strafe | Shared `Movement.GroundModel.StepAir` :153 / KidAir handler | `CapFor("Air")` or a grant | **medium-high** | today no air speed gain is possible |
| Mantle / vault | `MovementCore.substep` :491-520 (ledge probe like `WallSwim.LedgePop` :121) or contacts in `CharacterDriver._applyContacts` :191 + `ApplyImpulse` :581; new `Mantled` StepEvent | rise limit 68.4 / 0.5 s; up budget ~18 studs/tick; else `GrantLaunch(id, rise, 0, s)` | **medium** | a 6-stud mantle in 0.3 s fits today's limits |
| Dash | `MovementController:StartDodgeRoll` :1093 → `MovementCore.StartRoll` :559, or a flat `ApplyImpulse` | new `RequestDash` → `GrantSlide`-style grant (or the server-owned DodgeRoll state, cap 64) + `SecurityConfig` rate limit | **medium** | |
| Grapple | new motor mode (per-step pull via `ApplyImpulse`, or a `StepFly`-like driver mode); target from the FP camera ray to tagged `GrapplePoint` parts (JumpPads-style module) | new `RequestGrapple` → `GrantLaunch` :607 (rise cap, speed add, Flight off) + server re-raycast | **high** | Flight check (1.5 s > 3 studs up) and teleport up-budget; maps need a new tag + MapValidator rule + nav edge |
| Melee lunge | `WeaponController.tryMelee` → `MovementController:ApplyImpulse` | `WeaponService.Melee` already carries the chest ≤ 36 studs; > 37.2 needs a grant | **medium** | tester plan D14 ★ (~5 studs + lunge, tester servers only) |
| FP body facing | `MovementController.step` :815 (`AimYaw` only while fire-facing) or an "FP" profile in `Facing.selectKidTarget` :71 | none | **low** | remote players see the body face the aim while strafing |

### 8f. Input, settings and HUD hints
| Feature | File (place) | Function / line | Risk | Why |
|---|---|---|---|---|
| Sprint / dash input | `InputConfig.ACTIONS` + `InputProcessor.isToggle` :155 (only "Squid" can toggle today) + `ProcessorSettings` :77 | | **high** | Shift = squid (core verb, user default); pad L3 = zoom; touch cluster full (9 buttons) — auto-sprint on full stick push avoids a button |
| Rebind rows | `KeyBinds.ROW_SPECS` :265 + `InkShotLayout.FALLBACK_BINDS` :57-76 | | **low** | 18 of 24 rows used; diffs only stored → no schema bump (inferred) |
| Touch button | `TouchConfig.BUTTONS` / `BUTTON_ORDER` :47-130 or `HudButtonActions` :253 + TouchLayout / TouchView / MobileController | | **medium-high** | TouchLayout.spec checks overlaps on 21 screens |
| Settings rows (FP options) | Shared `Config.SettingsConfig` + `SettingsInkShot` / `InkShotLayout` | new fields (e.g. FP FOV extra, bob strength, crosshair FP style) | **medium** | DataService SettingsSchema derives from it; CrosshairSettings spec pins its 8 fields |
| HUD key hints | `MatchHud.KeyHints` FALLBACK / ALIAS :33-53, `HudKeycaps.Caps` :71-93, Trythis `KEY_TEXT` :86 | | **low-medium** | owner rule: no extra caps / hints unless the user draws them (HUDNew D14, Trythis D19) |

---

## 9. Unverified (merged; details in each section's list)

1. **Studio was not connected.** Nothing here is confirmed against the live place. Copies: camera / CVC / PuppetAnimator /
   KidPoser / InputController / MovementController 10-18; CrosshairRig / HUD 10-19; WeaponController / Zoom / Settings 10-15;
   MovementCore / Validator / Slide / Melee / WeaponService 10-14; WeaponConfig / ShotVfx / ProjectileRenderer / AvatarRig /
   InspectMotion / bots / SuperJump / maps 10-13. Studio-only edits or an InkSync / Rojo overwrite after those dates can't be
   ruled out.
2. `CameraConfig.FirstPerson.StudioOnly` still `true` after 10-18 (last seen 10-18 in two copies).
3. The pushed 10-15 `SettingsLayout` is not on disk (the 10-15 copy is pre-push); the CameraView row is assumed unchanged.
4. Order of the two Camera+1 bindings (CameraController vs CharacterVisualController) is not set in code; the view gun is safe
   (it runs inside `Rendered`), CVC's own step may read last frame's camera.
5. `StarterPlayer.EnableMouseLockOption = false` (Shift-lock off) is only claimed in a header comment.
6. The Trythis HUD ScreenGui has `Redesign = true` (else hit ticks / kicks never reach the crosshair) and its `IgnoreGuiInset`
   (could put the crosshair a few px off the aim-ray centre) — neither is in any copy.
7. Computed, not measured: FP ADS magnifications, recoil peaks, FP muzzle-to-eye offsets (0.75 / 1 / 1.65), movement accel /
   brake / apex timings, slide extra distance, jump-pad landing speed (≈ 98 studs/s by simulation vs the config's 69 comment).
8. FP behaviour never seen live: strafe lean, walk bob, FP after respawn (blend not reset), FP under the Super Jump map and admin
   spectate, the 16° gun yaw in ADS (barrel ~9–10° off the view axis, inferred), FP squid / tilt.
9. Whether `SlideConfig@Enabled` / `MeleeConfig@Enabled` are still on; the slide / melee / remote inspect were never checked on a
   second client.
10. Owner picks recorded only in claude.ai docs (IP D1–D9 dropdowns) may differ from the local `PLAN.md` files (open as of 10-18).
11. Studio test profile's saved `CameraView` value (left "First" on 10-10, later restored) — matters the moment the gate opens.

---

## 10. Risks for a fast-movement + first-person rework

**Anti-cheat (server movement validation)**
- The validator is tuned to run = 24: a 0.5 s window above **37.2** reports, a 2 s average above **31.2** on dry ground is **pulled
  back** (rubber-band + flag drop + 2 s distrust). Any sprint / slide-hop / air-strafe gain must ship with matching `CapFor`,
  sustained-floor or grant changes in the same push, or testers read it as lag.
- Teleport (> ≈ 18 studs per 30 Hz tick) and Flight (1.5 s > 3 studs up without a 1-stud drop) are **hard evidence** toward a
  kick on live servers; grapple hangs, wall-runs and long air time trip Flight unless granted. Bots already raise false Flight
  reports.
- New moves should stay **client-predicted with server grants** (the slide / jump-pad pattern), not server-scripted (Super Jump
  takes network ownership and makes the driver passive — not smooth in FP).
- Shot origin tolerance (8.32 studs + ≤ 36-stud velocity carry, ≤ 0.35 s) was sized for pads and falls; sustained ground speeds
  > ~40 studs/s with ping may raise `Weapon.Muzzle` refusals.
- Firing move speeds are client-only; a faster base speed without per-gun firing speeds changes balance silently.

**Replication (what others see)**
- FP is local only: others always see your third-person puppet aiming along your camera ray at 20 Hz with **no smoothing** — fast
  flicks and RIVALS-speed strafes look steppy.
- Remote poses are derived from the replicated root velocity: above 24 studs/s the gait cycle stays 7.6 studs so legs just step
  faster (~5 cycles/s at 38.4) — reads frantic.
- New moves are invisible to others until replicated (the slide today looks like a speed hack, tester CHAR-2); each needs a
  server-written attribute + a remote pose.

**Bots**
- Bots share `MovementCore` / `PlayerConfig`: a global speed change moves them too and breaks pinned Movement specs (173 tests).
- Bot aim leads **horizontally only** with 0.06–0.3 s tracking lag and 7 / 10 / 14 rad/s turn caps: much faster or vertical
  players make bots weak; Chill can't track a 40 studs/s strafe at 5 studs. Bots never slide, sprint, use pads or grapple.

**Maps**
- Two maps in rotation: Tidewater (~200 × 352 studs, flat, sea kill below −5.8) and TestingMap (pads, 15-stud flag platforms,
  23 known geometry errors). Geometry rules: ramps ≤ 24°, faces 47–60° unwalkable, step-up 1.4 (nav says ≤ 2 — mismatch), jump-up
  ≤ 5, headroom > 5.6; corridor widths unspecified.
- Fast movement shrinks a 352-stud map (≈ 9 s end to end at 38.4); grapple points / mantle ledges need a new tag, a
  MapValidator rule file and NavBuilder edges.

**Phone / performance**
- FP has **never run on a phone** (Studio-only). The touch right cluster already has 9 buttons; new actions need a share or
  auto-behaviour (e.g. sprint on full stick push).
- Cost today per frame: every puppet posed procedurally (LOD: full ≤ 45 studs, every 2nd frame ≤ 110, every 3rd when > 8 puppets,
  every 4th ≤ 220, cull 800); the hidden local body in FP is still fully solved + ~20 parts BulkMoved; weapon swap destroys and
  re-clones the model (no pool). FP arms add ~6 parts + 2 IK solves.
- FX quality tiers: Low / Medium / High (`FXConfig.Quality`: CountScale 0.35 / 0.65 / 1, EffectsPerFrame 4 / 8 / 14); "Auto"
  = Roblox graphics level ≤ 3 Low, ≤ 7 Medium (`FXConfig.AutoQuality`, 10-13). Muzzle rigs pooled (MaxRigs 24, per-frame impact
  budget 6 / 10 / 14 shared with bots). Roblox draws ≤ 31 Highlights (TeamOutline budget). Matches run up to 20 players
  (10 v 10 bots on TestingMap).
- Slow devices keep full speed (movement stepped in ≤ 1/24 s pieces, frames capped 0.2 s); faster speeds mean ~1 stud of travel
  per sub-step (probe tunnelling margin shrinks).
- WeaponController and FXController are at Luau's **200-local register limit**; new code must go in child modules.

**Camera / feel**
- Specs pin Studio-only FP (incl. an exact source-string check of CameraController:537): change flag + specs together.
- FP zoom is weak (additive vertical kicks); a scope needs its own FP path and matched look scale.
- `BobSpeed 24` normalises bob, lean, run carry and inertia: slide 38.4 / pads / sprint saturate them; FP has no landing dip.
- Shake (0.1-stud translation) and recoil act on the FP eye and the real aim ray; stronger FP kicks change accuracy.
- Auto FOV kicks (swim 7, flight 6, take-off 1.2) are not scaled by Camera Shake; Reduce Motion is ignored game-wide by the
  user's choice → FP bob / roll / speed lines play for everyone unless a new comfort setting is added (tester D30 ★ "Screen
  effects", off by default).

**Input / owner picks / IP**
- Shift = squid (and the IP plan's Ink Surge wants Shift); every pad button is taken; InputBindings errors at load on a clash.
- Opening FP reverses the user's 10-11 pick (reconfirmed 10-15) — state it with dates; keep `StudioOnly` as the rollback; keep
  the live crosshair rig, hit colours, ink arc, no RELOADING / LOW INK text, no extra key caps.
- No movement that depends on paint colour under the player or on a form-change button; grapple, dash, sprint, mantle and
  launch pads on any surface are the IP plan's safe set. The live slide's "no slide on enemy ink" rule is already patent-close.
- Shared hot files (WeaponController, CVC, PuppetAnimator, CameraConfig, FXController, ShotVfx, CrosshairRig) carry many
  sessions' hunks: pull live sources + checksums before any edit.
