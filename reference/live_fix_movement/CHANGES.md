# Live fix: lag stalls, flag drops, sustained over-speed, slow devices (2026-10-12)

The user approved two fixes from `reference/live_audit_2026-10-12/FINDINGS.md`:

- **Item 5:** after a lag freeze of 1-3 s, the player is no longer snapped back and keeps a carried flag.
- **Item 7, the movement half:** movement keeps full speed below 24 fps. The map-ready half is another fixer's (`reference/live_fix_mapready`).

The coordinator then added a third request. The security fixer had made `Movement.Speed` a LagArtefact that is never promoted to evidence, so a steady speed hack needed a pull-back.

Place: WIP. All edits are in Edit mode: exact-string `multi_edit`, or a checksum-guarded `UpdateSourceAsync` for the `.spec` file. No playtest was started.

## What changed and why

### 1. Stall tolerance (MovementValidator)

**The bug:**
- The teleport budget stopped growing after `MaxStall = 1` s, which is 77 studs.
- The 0.5 s speed window also read a stall's catch-up as 2-6x the real speed.
- Results: a 1.6 s+ swim stall was pulled back, and a 1.5 s run stall gave a Medium `Movement.Speed`. Either one meant distrust and a dropped flag.

**The fix:**
- **Stalled root:** a root that froze while moving (`MoveSpeed >= StallMoveSpeed`, 4 studs/s horizontal, seen at its last movement) may catch up with up to `MaxStall = 3` s of motion. For a swimmer that is 47.2 x 1.3 x 3 + 16 = 200 studs. It is not reported and not pulled back.
- **Idle root:** a root that stood still keeps the old 1 s allowance (`TrustedStall`). An idle hop is judged exactly as before.
- **Speed windows (0.5 s and the new 2 s one):** a window that starts inside the latest frozen run (`HoldStart` / `HoldEnd` / `HoldPosition`) is measured from the start of that run. The catch-up then reads as the average speed over the whole stall.
- **Large catch-up:** a catch-up past the `TrustedStall` allowance is only distrusted (`"CatchUp"`). `IsTrusted` is false for `DistrustSeconds`, so there is no flag pickup or capture. It never drops a flag. A stall and a client that moved, froze and then hopped look the same, so this bounds the exploit.

### 2. Flag drop rule

**`MovementValidator.ShouldDropCarried`** is true while `DropUntil` holds. `DropUntil` is set by:
- a `Movement.Teleport`;
- a `Movement.Flight`;
- a grace-window displacement no locomotion explains;
- a base-field pull-back (kept as before);
- a sustained over-speed pull-back;
- a second Medium speed or rise report within `DropRepeatWindow` (10 s).

A single Medium speed or rise report (`"Lag"`) and a stall catch-up only distrust.

**Other changes:**
- `MovementValidationService:ShouldDropCarried(id)` was added. Bots and unknown ids return false.
- `ObjectiveService.evaluate` now drops a carried flag on `ShouldDropCarried`. It used to drop on `not IsTrusted`.
- A distrusted carrier keeps the flag, because `FlagRules` keeps the flag on a carrier whose Position is nil. It cannot capture while distrusted.

### 3. Sustained over-speed pull-back (coordinator request)

**The check:** the average horizontal speed over `SustainWindow` (2 s) must stay at or below `cap x SustainTolerance` (1.3). Anything above is pulled back.
- The cap is the largest per-sample `Allowed` in the window. Each point stores `max(AllowedSpeed, Run.TopSpeed)`.
- Friendly ink under the character (grounded Friendly, FriendlyNear or WallFriendly) raises the cap to swim speed. This covers a squid request the server has not confirmed.
- Launches, rolls, momentum and air carry are all inside `AllowedSpeed`.

**What happens on a hit:**
- The target is the window's first point. The history after it is dropped, so it becomes the last validated position.
- `Correction` and `CorrectionHold` reuse the teleport pull-back path. A client that ignores the pull-back is silently pulled again, then reported as a Teleport.
- It is reported as `Movement.Speed` Medium "... sustained limit ...: pulled back". It counts as hard distrust, so a carried flag drops.
- Bots (`ServerDriven`) are never checked. The check is skipped while a correction is pending.

**What a stall does:** a stall that starts inside the window is measured from the stall start, so a catch-up averages out.

**Numbers:**

| Case | Average | Limit | Result |
|---|---|---|---|
| Kid running 1.5x (36 studs/s) | 36 | 31.2 | pulled back after about 1.2 s of hack |
| Kid form at swim speed off ink | 47.2 | 31.2 | pulled back |
| Kid form at swim speed on own ink | 47.2 | 61.4 | allowed |

The old 0.5 s check never even reported a 1.5x run, because 36 < 37.2.

**Config:** `HistorySeconds` went 1.5 -> 2.5 so the history covers the 2 s window.

### 4. Slow devices (MovementCore, WorldConfig, CharacterDriver)

**MovementCore.Step:**
- `dt` is capped at the new `WorldConfig.MaxFrameDt = 0.2`.
- The frame is then stepped in `ceil(dt / MaxStepDt)` equal pieces, each with the existing two-sub-step rule when the piece is longer than `SubstepThreshold`. JumpPressed is still edge-detected on the first sub-step only.
- The frame used to be clamped to 1/24 s, which ran at 83 % speed at 20 fps and 62 % at 15 fps.

**Sub-steps by frame rate:**

| Frame | Sub-steps |
|---|---|
| 15 fps | 4 x 1/60 s (identical to 60 fps) |
| 10 fps | 6 x 1/60 s |
| 1 s hitch | 0.2 s in 5 pieces, 10 sub-steps |

Frames at 1/24 s or shorter are unchanged.

**CharacterDriver:** only a comment changed. Its `velocity = (target - root) / dt` already uses the real dt. With the full frame simulated, the body now keeps real speed. Only a hitch longer than 0.2 s still slows it, which is the intended behaviour.

**Bots:** `BotService` ticks at 30 Hz with `BotConfig.Tick.MaxDt = 1/15`. A post-hitch bot tick used to move only 1/24 s worth; it now moves its real 1/15 s. That is an improvement, and server validation of players is not affected.

### Config added (PlayerConfig.Movement.Validation)

Edited by exact-string replacement only.
- `HistorySeconds` 1.5 -> 2.5
- `MaxStall` 1 -> 3
- new: `TrustedStall = 1`, `StallMoveSpeed = 4`, `DropRepeatWindow = 10`, `SustainWindow = 2`, `SustainTolerance = 1.3`
- `WorldConfig.MaxFrameDt = 0.2`

## Checksums ((h*31+byte) mod 2^32) before -> after

| Script | Before | After |
|---|---|---|
| ServerScriptService.Server.Services.MovementValidationService.MovementValidator | 875869444 | 3190367297 |
| ServerScriptService.Server.Services.MovementValidationService | 3741996764 | 3090966116 |
| ServerScriptService.Server.Services.ObjectiveService | 3498152903 | 3752636716 |
| ReplicatedStorage.Shared.Movement.MovementCore | 2552132206 | 4044133769 |
| ReplicatedStorage.Shared.Movement.CharacterDriver | 1942029028 | 4220809849 |
| ReplicatedStorage.Shared.Config.WorldConfig | 3088930014 | 1281034603 |
| ReplicatedStorage.Shared.Config.PlayerConfig | 2849316526 | 1839912404 |
| ServerStorage.Tests.Movement.MovementCore.spec | 1072497530 | 830940178 |
| ServerStorage.Tests.Movement.LagStalls.spec (new) | - | 1481246864 |
| ServerStorage.Tests.Movement.SlowFrames.spec (new) | - | 495263973 |

**PlayerConfig note:** the "after" copy also contains the map-ready fixer's `Respawn.ClientArea` lines (MapAck). They are not mine.

`before/` and `after/` hold exact copies, all verified by checksum. The MovementCore.spec "before" copy was rebuilt by reversing my two hunks, and it matches 1072497530.

## Specs (filtered runs, Edit mode)

**Changed spec:** in MovementCore.spec, "clamps huge dt to MaxStepDt" became "...to MaxFrameDt". A 5 s dt now moves exactly 24 x 0.2 studs.

**New: Movement/LagStalls (10 tests):**
- A 2 s stall plus a plausible catch-up: not pulled back, nothing reported, the flag is kept.
- A swimmer's 3 s stall: accepted and distrusted only.
- A catch-up onto the enemy flag is no pickup until the distrust ends.
- An instant 200-stud jump is pulled back (High) and the flag drops.
- An idle hop past the 1 s allowance is pulled back.
- A stall past MaxStall is pulled back.
- One Medium speed report keeps the flag; a second within 10 s drops it.
- A sustained 1.5x run for 3 s is pulled back and drops the flag.
- Kid form at swim speed: pulled back off ink, allowed on own ink.
- Swimming, a 2 s stall and bots are never pulled back.

**New: Movement/SlowFrames (5 tests):**
- 10, 15 and 20 fps run the same distance as 60 fps (within 0.15 studs over 2 s).
- Swimming at 15 fps matches 60 fps.
- The jump apex and airtime at 15 fps match.
- Sub-step counts are checked through the ray count.
- A 1 s hitch simulates about 0.2 s.

**Results:**

| Filter | Passed | Failed | Skipped |
|---|---|---|---|
| Movement/ | 100 | 0 | 1 |
| Objectives | 29 | 0 | 1 |
| CaptureTheFlag | 10 | 0 | 1 |
| BaseFields | 18 | 0 | 0 |
| Squid | 74 | 0 | 3 |
| Admin/Movement | 20 | 0 | 0 |
| SuperJump | 102 | 0 | 2 |
| Grates | 28 | 0 | 1 |
| Security | 83 | 0 | 3 |
| Bots | 114 | 0 | 10 |
| Contracts | 19 | 0 | 0 |
| Config | 103 | 0 | 0 |
| Perf | 26 | 0 | 3 |
| FlyDriver | 8 | 0 | 0 |

The Play-only `Security/Integration/ExploitSimulations` is skipped in Edit mode. My expectation, not run:
- Its idle-root teleport (146 studs onto the flag after 3 s anchored) still exceeds the 1 s idle allowance, so it is reported and pulled back.
- Its carrier teleport home is a short-gap teleport, so the flag drops "Unverified".
- Its 80 studs/s altitude run is now also pulled back by the sustained check. The spec only asserts Speed > 0 there.

## Rollback

**Config-only, quick:**
- **Stalls:** set `PlayerConfig.Movement.Validation.MaxStall = 1` (equal to TrustedStall). The old teleport budget returns. The Hold-based speed windows stay.
- **Sustained pull-back:** set `SustainTolerance = math.huge`.
- **Low fps:** set `WorldConfig.MaxFrameDt = 1 / 24`, which is exactly the old clamp. MovementCore.spec and SlowFrames.spec will then fail.

**Old flag rule:** in ObjectiveService, change `MovementValidationService:ShouldDropCarried(carrierId)` back to `not MovementValidationService:IsTrusted(carrierId)`.

**Full rollback:**
- Push each `before/` copy with `UpdateSourceAsync`, after checking that the live checksum equals the "after" one above.
- PlayerConfig: revert only my hunks (HistorySeconds plus the MaxStall block), so the map-ready fixer's MapAck lines survive.
- Delete `Movement/LagStalls.spec` and `Movement/SlowFrames.spec`.

## For other fixers

- `Movement.Teleport` is still Plausibility evidence. The stall tolerance is what keeps lag of 3 s or less (root moving when it froze) from producing it.
- A stall that starts while the root is idle, with the client then moving more than 77 studs, still gives a Teleport, as before.
- A stall longer than about 3-4 s while swimming still gives a Teleport.
- The sustained over-speed is reported as `Movement.Speed` Medium (a LagArtefact, never promoted). The pull-back is the enforcement.
- The `BotConfig.Tick.MaxDt` comment "(MovementCore clamps to 1/24 anyway)" is now stale. BotConfig is not mine.
- SuperJump uses `IsTrusted`. A teammate who just had a large stall catch-up is not a jump target for `DistrustSeconds`.

## Live checks owed

- **Lag test:** a real playtest with simulated replication lag, for example Studio's network simulator or a laggy client. Carry a flag, take a 2-3 s freeze, and confirm no snap-back, no drop, and a capture after the 2 s distrust.
- **Phone or capped fps:** at 15-20 fps, movement speed should match 60 fps.
- **ExploitSimulations:** run it in Play mode.
- **Sustained check in real matches:** watch the console for `sustained limit` pull-backs on honest players. Edge cases to watch are state mismatches on enemy ink (the floor is the run speed) and unusual knockbacks.
