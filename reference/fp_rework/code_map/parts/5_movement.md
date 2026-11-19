# 5. Movement, anti-cheat, bots, maps: code map (fp-code-map, 2026-10-20)

Read-only map of today's movement stack for the FP + RIVALS-style fast-movement rework. Units: studs, studs/s,
studs/s², s, degrees (unless noted). 1 INKWAVE m = 4 studs (WorldConfig.StudsPerMeter).

## 0. Copies used (newest live state)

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

## 1. Architecture in one paragraph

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

## 2. `StarterPlayer…Controllers.MovementController` (lobby_camera mirror 10-18 = slide/after 10-14, 1208 lines)

### Key functions (line numbers in that copy)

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

### `step(dt)` order (l.777-844)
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

### Signals
`StateChanged(new, old)`, `Jumped(swimJump)`, `Landed(landSpeed)`, `Dived`, `Emerged`, `LedgePopped`, `FormChanged(form)`,
`SwimWake(feet, vel)`, `SlideChanged(sliding)`.
- Consumers (10-13 mirror): FXController (l.2392-2396, plus the inline slide handler), CharacterVisualController
  (l.1252) and PuppetAnimator.
- **`StepEvents.HardLanded` exists but no signal fires for it.**

### Small modules
- **InterimInput** (10-13): a TEMPORARY WASD + Space adapter, used only when `InputController.GetMoveVector` is missing.
  It is dead in practice.
- **TestHooks** (10-14): the Studio-only BindableFunction `MovementController.DevBridge`. Commands: State, Override {Move,
  Squid}, Clear, Jump, TraceStart / TraceRead, Slide. The snapshot carries Slide {Enabled, Active, Elapsed, Scale,
  ReadyIn, Count, LastEnd, LastRefusal, Dip, Input}, PadLaunches, AdminSpeed / AdminJump, Velocity, Speed and more.
- **DebugOverlay** (10-13): a TextLabel ScreenGui, F6. It also works in live games (tester DIGEST).

### The movement "state machine" as built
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

## 3. `ReplicatedStorage.Shared.Config.PlayerConfig` (10-16 = 10-12, frozen table)

### Speeds and handling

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

### Jump, gravity, timers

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

### Body / collision (`Body`)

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

### Facing (body yaw springs)

| Profile | Omega | MaxRate | MaxAccel |
|---|---|---|---|
| Kid | 20 | 716.2 °/s | 9740 °/s² |
| Aim | 36 | 1375 °/s | 21772 °/s² |
| Squid | 26 | 974 °/s | 14897 °/s² |
| Swim | 26 | 802.1 °/s | (squid accel) |
| Climb | 26 | 1031 °/s | (squid accel) |

- `FireFacingAfterShot` 0.5, `WhileCharging` 0.4, `WhileAimingSub` 0.3.
- Target choice: aim while fire-facing, else the move input (|move| > 0.2), else the velocity (> 2.4).

### Health / ink tie-ins
- **Health:** Max 200. `RegenDelay` 1.3 s, `RegenRate` 44 HP/s, `RegenRateSubmerged` 120 HP/s (grounded swim only).
  `EnemyInk.RegenBlockTime` 0.4.
- **Ink:** `RefillSubmerged` 42/s, `RefillKid` 9/s after 0.9 s, `RefillSquidExposed` 4.5/s.
- All colour-gated: see §11 IP.

### 3a. Weapon move speeds (`Shared.Config.WeaponConfig`, 10-14)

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

## 4. `Shared.Movement.*`: the integration step

### `MovementCore` (admin after 10-14, 617 lines)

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

### Ground and air handlers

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

### Driver and rig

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

### Probes, ink, rails, facing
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

## 5. Slide (`gameplay_new_live/slide/after`, 10-14; LIVE behind `SlideConfig@Enabled`)

### SlideConfig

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

### Slide.lua (pure, client + server)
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

### How it moves
- The start is a flat `ApplyImpulse` to the start velocity; the character stays grounded.
- Each step after: `SpeedScale` = the decaying scale, `MoveSpeed = nil` (firing does not slow it), `Move` = the slide
  direction.
- GroundModel brakes the speed down toward the decaying target. Measured extra distance over running ≈ 3.2 studs
  (CHANGES); my sim gives 14.2 studs in 0.45 s, 3.4 more than running (inferred).
- Firing is allowed. Bots never slide.

### Server
- `RequestSlide`: c2s, burst 4, 2/s. `MovementValidationService.onSlideRequest` l.342 grants when the server state is
  KidGround / KidAir and 1.3 s have passed since the last grant.
- `MovementValidator.GrantSlide(id, 38.4, 1.25, now)` l.630 raises `AllowedSpeed` to ≥ 38.4. The 0.5 s limit becomes
  38.4 × 1.3 + 6 = **55.9**.
- **The sustained 2 s cap and the air carry ignore it** (`allowedWithoutSlide` l.719).
- Refusals are silent. `RequestSlide` is **not** in `SecurityConfig.Actions.Ignore.Allowed`: an Ignored player's
  slides go ungranted.

### Look
- FXController: speed lines + an ink kick.
- PuppetAnimator "Slide" pose, local puppet only. Remote players see no pose and there is no sound (tester DIGEST
  MOVE-6).

---

## 6. Jump pads (`JumpPadConfig` + `Shared.Movement.JumpPads`, 10-13; `jump_pads/CHANGES.md` 10-09)

### Config

| Key | Value |
|---|---|
| Map convention | BaseParts in `<map>.Interactables.JumpBoost`, or tagged `JumpPad` |
| `LaunchHeight` | **40 studs** above the pad top (attribute override 1–200) |
| `ForwardSpeed` | 0 (attribute 0–120, along the pad's flat LookVector) |
| `Cooldown` | 0.3 s |
| `SuppressHardLanding` | true |
| `Validation.Margin` / `TouchDepth` / `TouchHeight` / `ColumnExtra` / `WindowSlack` / `RescanInterval` | 4 / 1.5 / 3 / 10 / 0.75 s / 2 s |

### Math
- `RiseSpeedFor(40)` l.102 = **89.4 studs/s** take-off.
- `FlightTime` l.137 = **1.74 s** back to the pad's height. My sim: apex 40.0 at 0.91 s, **landing about 98 studs/s**
  (the config comment says 69).

### Flow
- Client: `MovementController.tryPadLaunch` l.629. The impulse **replaces** vy and the run momentum is kept.
- Server: `MovementValidationService.notePads` l.285 runs before each player sample:
  - `JumpPads.Touches` (l.282) or `Enters` (l.291) the launch column calls `MovementValidator.GrantLaunch(id, rise
    89.4, Forward, Flight + 0.75)` (l.607);
  - while the grant lasts: the rise cap = max(48, 89.4), the vertical teleport budget uses it, Forward is added to
    `AllowedSpeed`, and Flight is not judged.

**Where they exist:** TestingMap only (6 parts, 15 × 3 × 6). Bots never use them.

---

## 7. Quick Melee (`gameplay_new_live/melee`, 10-14; LIVE behind `MeleeConfig@Enabled`): **NO LUNGE**

### MeleeConfig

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

## 8. Super Jump (`SuperJumpService` + Model / Math / Adapter, 10-13)

### Numbers (PlayerConfig.SuperJump)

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

### Flow
- `Submit` l.462 → charge → `_launch` l.522:
  - the state becomes SuperJumpTravel (Locked, so the client driver goes passive);
  - `Adapter.BeginScripted` **takes network ownership** (`SetNetworkOwner(nil)`).
- `Step` (Heartbeat) poses the root: `Pose(feet = PositionAt(k), velocity, yaw, collide = false)`. There is no
  collision in flight.
- `_land` l.583: `EndScripted` gives ownership back with a 48 down velocity, KidAir, `GrantGrace(1 s)`.
- The client never hard-lands after SuperJumpTravel (`onServerStateChanged` l.427).

### Camera
- `CameraController:SetFlightMode` (l.961, called by MapController): +4.8 boom, +6 FOV.
- **`FirstPerson.wanted` (l.99) returns false while the flight is active** (and in any squid profile), so the camera
  stays third person (lobby_camera mirror 10-18).

---

## 9. Anti-cheat: `MovementValidationService` + `MovementValidator` (slide/after 10-14)

### Loop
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

### Caps (`MovementValidator.CapFor` l.201; envelope = cap × `SpeedTolerance` 1.3 + `SpeedSlack` 6)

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

### Every knob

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

### Checks, in `Observe` order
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

### State requests (`ValidateStateRequest` l.1228)
- Grounded states: within 6 studs of the ground, grounded within 0.5 s, in grace, or touching down within 0.35 s.
- Submerged states need friendly ink; WallSwim needs a friendly wall; KidGround is refused on enemy ink after 0.75 s.

### Grants and exemptions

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

### What a violation costs (`SecurityConfig`, 10-15)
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

### Live fixes 10-12 (`live_fix_movement/CHANGES.md`, `live_audit_2026-10-12/FIXES.md`)
- **Stall tolerance:** a moving root may catch up 3 s of motion (swim: 200 studs).
- **Flag drops:** only on teleport, flight, a base field, a sustained pull-back, or a 2nd Medium within 10 s.
- **Sustained over-speed pull-back:** "Kid 1.5× (36) pulled back after about 1.2 s".
- **Slow devices:** MovementCore stepped in pieces.
- **Persistent characters:** `CharacterService.KeepStreamed` sets `ModelStreamingMode = Persistent` on bot and player
  models (live_fix_streaming).
- **Security:** `LagArtefacts`, `NonEvidenceCap`; `Ignore.Allowed` + RequestCharacterState.

---

## 10. Bots (`Server.Bots.*`, BotService; 10-13 mirror, BotConfig 10-18)

### Movement
- **Own driver:** `BotBody` (Step l.163) runs `CharacterDriver.new(model, root)`, the same MovementCore at **30 Hz**.
  - `BotConfig.Tick.Rate` 30, `MaxDt` 1/15; the brain runs every 2nd tick; 4 ms CPU budget.
  - It requests states through `ValidateStateRequest` like a client.
  - The same speeds as players: run 24, swim 47.2, weapon `MoveSpeed` while firing.
- **Bots never slide and never use jump pads.** Bots never sprint (nothing to sprint with).

### Pathing: `Navigator` + PathFinder + NavGrid (own A*, not Roblox PathfindingService)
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

### Aim (`AimModel`, `BotConfig.Difficulties`)
- Lead = target velocity × `LeadTime` (l.148: distance / projectileSpeed, default 120; Charger 0; Slosher windup +
  d/(0.88 × speed)).
- **The lead is HORIZONTAL only** (`AimPoint` l.160 keeps feet.Y + 3.4 kid / 1.2 squid).
- Target velocity = the replicated `root.AssemblyLinearVelocity` (BotService l.669), low-passed with `TrackingLag`
  (Chill 0.3 s, Fresh 0.15, Fierce 0.06).
- Aim spring: AimOmega 9 / 13 / 18 and turn caps **7 / 10 / 14 rad/s** (pitch × 0.7).
- Reaction 0.55 / 0.32 / 0.17 s; AimError 0.11 / 0.06 / 0.03 rad. The default difficulty is Fresh (nothing changes it
  live: DIGEST BOTS-2 / BOTS-3).

### What fast player movement means for bots (inferred)
- Higher and more erratic horizontal speed means larger lead error with the 0.06–0.3 s tracking lag.
- Vertical motion (jumps, grapple, launches) is never led, so jumping players dodge bots more.
- At close range a 40 studs/s strafe at 5 studs needs about 8 rad/s of yaw, above the Chill cap of 7.
- **Open bug:** bots trigger `Movement.Flight` false positives ("airborne 3.9 s, 5.7 studs up") — DIGEST BOTS-4 /
  MOVE-2.

---

## 11. Maps

### Rotation (RotationConfig, `remove_test_arena` 10-18)
- **TidewaterPlaza** (TDM, CTF; about **200 × 352 studs**, floor top y = 0, sea kill below −5.8).
- **TestingMap** (TDM, CTF; MinTeamSize 10):
  - floor y ≈ 119.4;
  - flags on 15-stud platforms (wedge ramp to a 9-stud deck, then a 6-stud step);
  - the 6 JumpBoost pads; upper decks 152–183 reachable by pad only;
  - **23 known validator geometry errors**.
- Test Arena was deleted; specs use `DevTools/MapBuilders/SpecArena`.
- The boot map is Tidewater. MaxPlayers 20, MinTeamSize 5.

### Geometry rules (`MapValidator.GeometryRules`, `MapConventions.Limits`, 10-13; `new_map/PLAN.md`)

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

### Tags and folders a new mechanic would follow
- `Keys.Tags`: PaintSurface, SpawnPoint, KillVolume, ObjectiveMarker, BotNode, MapBounds, NoPaint, **Grate, Rail**,
  BaseForcefield, BaseZone.
- `JumpPadConfig.Tag` "JumpPad" + the folder `Interactables.JumpBoost`.
- `MapConventions.Folders`: Geometry, Spawns, Volumes, Objectives, BotNodes, Decor, TeamForcefields.
- **A grapple point or a vault / mantle ledge would need a new tag** (e.g. `GrapplePoint`, `Mantle` / `NoMantle`) or a
  folder `Interactables.GrapplePoints`. The shared module would copy the `JumpPads.Collect` / `Active` pattern (cached
  per `Workspace.ActiveMap`, rescanned every 2 s), with a `MapValidator` rule file (like `GrateRules`) and a NavBuilder
  edge for bots.

---

## 12. IP constraints on movement (`ip_safe_redesign/PLAN.md` 10-12; D1–D9 still open per memory)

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

## 13. Plugs in here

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

### Phone / touch implications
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

### Unverified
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

### Risks (FP + fast-movement rework)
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
