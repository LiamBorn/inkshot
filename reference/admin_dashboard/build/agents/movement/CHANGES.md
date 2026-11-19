# Admin dashboard: movement helper (2026-10-14)

Scope: CONTRACT §4 "movement" + PLAN §5.2 N3 (speed), N4 (jump), N5 (auto aim), N13 (spectate), D3/D5/D8.
All client side. Every hook is a no-op without its Player attribute (nil = off; the movement maths stay bit-identical,
proved by a spec). Checksums are `(h*31+byte) mod 2^32` of the whole source. `before/` = live sources pulled right
before the first edit, `after/` = live sources after the last edit (both verified against Studio).

## Scripts

| Script | before → after | What |
|---|---|---|
| `ReplicatedStorage.Shared.Movement.AdminScale` (NEW) | — → 1302391264 | Pure: AdminSpeed → speed scale (clamp 0.5–3), AdminJump → jump-height scale (clamp 1–4); nil / 1 / non-number = nil. `forPlayer(player)`. Attribute names from `Keys.PlayerAttributes` when the commands helper adds them, else the literals. |
| `ReplicatedStorage.Shared.Movement.MovementTypes` | 2302552947 → 3744253145 | `StepInput.SpeedScale?`, `StepInput.JumpScale?` |
| `ReplicatedStorage.Shared.Movement.GroundModel` | 2301009757 → 236417510 | `GroundModel.SpeedScale(input)` (1 when nil/invalid); `StepGround(..., scale?)`: top speed and enemy-ink cap × scale, accel / brakes / reverse brake × max(1, scale) (same time to top speed). |
| `ReplicatedStorage.Shared.Movement.KidMovement` | 2874718291 → 3754416954 | KidGround / KidEnemyInk pass the scale to StepGround (weapon `MoveSpeed` path kept, scaled on top); KidAir target × scale, air accel/decel × max(1, scale). |
| `ReplicatedStorage.Shared.Movement.SquidMovement` | 230100642 → 1862827428 | SquidDry / SquidSwimming / SquidEnemyInk pass the scale; SquidAir min target × scale, accel/decel × max(1, scale). |
| `ReplicatedStorage.Shared.Movement.WallSwim` | 2409628827 → 3318811946 | `StepClimb`: ClimbSpeed and SideSpeed × scale, ClimbAccel × max(1, scale). Near-top cap, hug, ledge pop unchanged. Requires GroundModel (no cycle). |
| `ReplicatedStorage.Shared.Movement.MovementCore` | 4044133769 → 488649644 | Jump: `JumpScale > 1` → take-off × √JumpScale (D8: height × JumpScale; kid, squid, swim, enemy ink) and `SuppressHardLanding = true` for that landing. |
| `ReplicatedStorage.Shared.Movement.CharacterDriver` | 4220809849 → 2649304057 | `DriverInput.SpeedScale/JumpScale` copied into the core input; `FlyInput.SpeedScale`; `FlyVelocity(..., scale?)` × scale. |
| `Client.Controllers.MovementController` | 4093785931 → 1857017211 | Requires AdminScale; `adminScale` table refreshed from AdminSpeed / AdminJump attribute signals (in Start); every step sets `driverInput.SpeedScale/JumpScale` and `flyInput.SpeedScale`; DevBridge "State" has `AdminSpeed` / `AdminJump`. `SetWeaponMoveSpeed` untouched. |
| `Client.Controllers.LobbyController.LobbyWalk` | 2107467900 → 2585029593 | `LobbyWalk.applyAdminScale(humanoid, player)` (module function, not a LobbyController local): walker WalkSpeed × AdminSpeed, JumpHeight × AdminJump (config values otherwise), called in `steer()`, writes only on change. LobbyController itself NOT edited. |
| `Client.Controllers.CameraController.AimSolver` | 2836276966 → 4062726295 | `deviceStrength(device, enabled, admin?)`: admin → KeyboardMouse/Gamepad = GamepadStrength, Touch = TouchStrength, whatever the setting. `isAimed(..., admin?)`: admin + KeyboardMouse uses the Gamepad rule. |
| `Client.Controllers.CameraController` | 3499742417 → 3026260036 | applyLook reads `LocalPlayer:GetAttribute("AdminAutoAim")` (Keys name if present) and passes it to deviceStrength / isAimed; `assist.Admin` + `GetDebugState().AimAssist.Admin`; requires + starts `AdminSpectate` in `Start` (maid-owned); `GetDebugState().AdminSpectate`. |
| `Client.Controllers.CameraController.AdminSpectate` (NEW) | — → 2967605439 | Spectate camera (below). |
| `ServerStorage.Tests.Movement.AdminScale.spec` (NEW) | — → 3615609410 | 13 tests |
| `ServerStorage.Tests.InputCamera.AdminAutoAim.spec` (NEW) | — → 3095921107 | 6 tests (Tests.Camera does not exist; camera specs live in InputCamera, the "Camera" filter matches) |
| `ServerStorage.Tests.InputCamera.AdminSpectate.spec` (NEW) | — → 3616185930 | 9 tests |

## Spectate (CameraController.AdminSpectate)

- Attribute `AdminSpectate` (UserId string; a number works too; "-1" style Studio test ids allowed; your own id = off).
- While set, a render step `InkwaveAdminSpectate` at **Camera + 10** (after every camera writer: LobbyWalk Camera−1,
  CameraController +1, LobbyView / Showroom / MapController / MatchEndShow / WeaponController +2, SubSpecialController +3)
  writes the camera last each frame. No camera mode is changed, so the lobby / match cameras keep running underneath
  and clearing the attribute hands the camera straight back. A write-once owner gets its last pose back (the CFrame it
  wrote before our write); CameraType restored if we had to change it.
- Third-person orbit around root + 1.6: starts behind the target, pitch −18°, 14 studs (6–40 with the wheel); locked
  mouse = any move, free mouse = drag with LMB/RMB on the open 3D area, right stick, finger drag. One raycast keeps the
  lens in front of walls (target + own character excluded, RespectCanCollide).
- The admin's own look is muted meanwhile (`CameraController:SetLookScale("AdminSpectate", 0)`), cleared on release.
- No target / no character (lobby): current camera kept, lookup every 1 s. Lost character (splat / respawn): last pose
  held up to 8 s, a new character is picked up at once; after 8 s the camera is given back until one appears.
- Zero cost without the attribute (no render step bound).

## Specs (Edit mode, filtered)

- AdminScale 13/0, AdminAutoAim 6/0, AdminSpectate 9/0.
- Movement 158 passed / 0 failed / 1 skipped; Camera 154/0/0; Squid 74/0/3; Character 270/0/2.
- Lobby 329/3/1: the 3 failures are LobbyDrips + LobbySpawnShine ×2 tween-timing specs; Studio was not drawing
  (a 0.05 s NumberValue tween stayed at 0 after 0.3 s). Not chased (known, see wip-place-codebase memory).

## Live fix (2026-10-14, admin-movement-live)

- `CameraController.AdminSpectate` 2967605439 → **270108831**: a free-mouse drag orbit is now measured from
  `UserInputService:GetMouseLocation()` differences (`dragDelta`, `state.DragLast`). A free mouse's `InputObject.Delta`
  stayed 0, so the drag never turned. Verified live: a 180 px drag turned it −56.72°.
- `Tests.InputCamera.AdminSpectate.spec` 3616185930 → **4236451937**: + dragDelta test.
- Copies are in `../../live/movement/before|after/`; details in `../../live/movement/RESULTS.md`. A rollback of
  AdminSpectate checks 270108831 now.

## Rollback

Per script: check the live checksum equals the "after" sum, then put `before/<file>` back (UpdateSourceAsync).
Delete `Shared.Movement.AdminScale`, `CameraController.AdminSpectate` and the three specs. Restore order: CameraController
and MovementController / LobbyWalk / WallSwim first (they require the new modules), then the rest.

## Known limits / notes

- The server side (MovementValidationService exemptions "AdminSpeed" / "AdminJump", D4) belongs to the commands helper;
  without it a fast / high admin gets movement corrections.
- A scaled jump that never lands (wall attach, ledge pop) leaves `SuppressHardLanding` set until the next landing.
- Spectating in a match: the admin's own character still moves with WASD and LMB still fires their gun.
- Jump-pad launches (MovementController.tryPadLaunch) are not scaled by AdminJump.
