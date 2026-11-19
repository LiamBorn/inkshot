# Live fix: lag never freezes or kicks (anti-cheat), 2026-10-12

Approved by the user: "Anti-cheat: lag never freezes/kicks — lag-type warnings can't add up to Throttle/Ignore/Kick on their own, and swim/movement requests still go through while a player is ignored. Real cheats are still rejected."

This is item 1 of `reference/live_audit_2026-10-12/FINDINGS.md`.

## Problem (live servers only: `EnforceInStudio = false`, Kick enabled)

- **Ignore dropped `RequestCharacterState`.**
  - The server kept the old state (KidGround cap 37.2, SquidDry 21.1, no wall swim) while the client swam at 47.2 studs/s.
  - MovementValidator then reported `Movement.Speed` every 0.5 s, plus `Movement.Flight` while the client wall-swam.
  - After 5 back-to-back windows, `Movement.Speed` was promoted to Integrity (hard evidence, x2.5, uncapped, no ping discount). The player was kicked about 15-35 s after Ignore began.
- **The per-category Noise cap (25) did not cap the total.**
  - Weapon.Muzzle + Movement.Speed = 50, which is Throttle.
  - Three Noise categories + one Lag category = 90, which is Ignore.

## What changed

| Script | Checksum before | Checksum after |
|---|---|---|
| ReplicatedStorage.Shared.Config.SecurityConfig | 302237922 (13231 B) | 1070656995 (17135 B) |
| ServerScriptService.Server.Services.SecurityService.SuspicionModel | 1343126269 (13774 B) | 602418934 (15685 B) |
| ServerStorage.Tests.Security.SuspicionModel.spec | 579209560 (18944 B) | 2435324020 (27571 B) |
| ServerStorage.Tests.Security.SecurityService.spec | 2109566566 (10041 B) | 4205653152 (13861 B) |
| ServerStorage.Tests.Security.Integration.ExploitSimulations.spec | 998090150 (36331 B) | 2009891195 (37141 B) |

The exact sources are in `before/` and `after/`. The checksum is (h*31+byte) mod 2^32.

SecurityService itself is unchanged (checksum 1759997662). It reads the new config through the model.

### 1. Non-evidence cap (SecurityConfig.NonEvidenceCap = 45)

- The non-evidence classes (Lag and Noise, `Hard = false`) together never make up more than 45 of the decayed score. That score is `Score - Hard`, and it decays like both of them.
- 45 is below Throttle.Enter (50), so lag alone reaches Watch at most (logged plus telemetry).
- Throttle, Ignore and Kick now need evidence: Plausibility, Integrity, or a promoted flood.
- Evidence is never capped. Once the soft part is full, more noise adds nothing.
- `nil` means no cap; `validatePolicy` checks that the value is >= 0.

### 2. Lag artefacts are never promoted (SecurityConfig.LagArtefacts)

- `Record` skips the sustained-window promotion for these exact category ids. The list is documented in the config:
  - Movement: `Movement.Speed` (horizontal speed and the rise check), `Movement.BaseField`, `Movement.State`.
  - Weapons: `Weapon.Muzzle`, `Weapon.FireRate`, `Weapon.FireBurst`, `Weapon.Timing`, `Weapon.Charge`, `Weapon.SemiAuto`, `Weapon.Ammo`, `Weapon.Reload`, `Weapon.Switch`, `Weapon.Inspect`.
  - Clocks: `Character.ClockSkew`, `Weapon.ClockSkew`, `Bomb.ClockSkew`, `Special.ClockSkew`.
- I found the list by scanning every reported category string in ServerScriptService, ReplicatedStorage and StarterPlayer.
- `Weapon.SemiAuto`, `Ammo`, `Reload`, `Switch` and `Inspect` were Noise only through the "Weapon." prefix, so they were promotable before.
- Two kinds of category are left out on purpose:
  - `Net.RateLimit`. A sustained remote flood is still evidence and still kicks, because lag bunches traffic but does not raise its average rate above the Remotes limits.
  - Every Plausibility and Integrity category. Their scoring is unchanged.

### 3. Movement keeps flowing while Ignored

- `Actions.Ignore.Allowed` gained `RequestCharacterState` and `AimUpdate`.
  - Their handlers and validators still check every message.
  - AimUpdate is cosmetic: AimRelay uses it only for remote upper-body aim.
- Throttle is unchanged. `RequestCharacterState` is sent only on state changes and resyncs, well under half of its 30/30 limit.

### Unchanged

- Plausibility and Integrity scoring, Remotes and Net rate limits, the Kick path, `EnforceInStudio = false` and the Levels.

## Specs (Edit mode, filtered runs only)

**Before the change:** Security/ had 68 passed, 0 failed, 3 skipped.

**After the change:** Security/ had 79 passed, 0 failed, 3 skipped. On the final re-run it had 78 passed and 1 failed. The failure is not from this change (see "For other fixers").

**Also run, all green:**
- Weapons/InspectServer: 24 passed
- Core/Contracts: 10 passed
- Movement/MovementValidator: 24 passed
- Social/CustomLobbyCore: 34 passed

**New and changed specs in SuspicionModel.spec:**
- The non-evidence cap holds across categories, evidence still adds in full, and the room comes back as the soft part decays.
- A listed lag artefact is never promoted; an unlisted Noise category still is.
- Policy validation covers the two new fields.
- The shipped config:
  - has a cap below Throttle;
  - lists only non-evidence categories as lag artefacts, and the key ones are among them;
  - leaves `Net.RateLimit` off the list;
  - allows RequestCharacterState and AimUpdate while ignored, and every allowed name is a real ClientToServer remote.
- Scenarios with the shipped config:
  - Movement.Speed every 0.5 s for 10 minutes is never evidence and never goes past Watch. This replaces "a speed hack is throttled within 20 s and kicked within 60 s".
  - Sustained Weapon.Muzzle, FireBurst and Timing for 5 minutes are never evidence and never kick.
  - Two Noise categories + one Lag, and three Noise categories + one Lag, both stay below Throttle.
  - A teleport hack (Plausibility) still goes Throttle, Ignore and Kick, reaching Kick at about 15 s.
  - Flight evidence on top of maxed-out noise still kicks.

**SecurityService.spec:**
- While ignored, RequestCharacterState and AimUpdate are admitted; RequestWeaponFire and RequestDeploy are dropped.
- On a simulated live server, 10 minutes of the kick-spiral mix gives no level past Watch, no kick, `Hard = 0`, and fire is still admitted.
- Evidence on top of maxed noise still goes Throttle, then Ignore (fire dropped, movement admitted), then a real kick.

**ExploitSimulations.spec (playtest-only, NOT run: playtests are not allowed in this task):**
- The enforcement test now expects the stale RequestCharacterState to reach its handler while ignored.
- It drops a non-admin DebugCommand on a simulated live server instead, then admits it after `ResetPlayer`.

## For other fixers / open issues

- **`Movement.Speed` is not corrected by MovementValidator (owner: the movement fixer).**
  - Only a blink past the teleport budget is pulled back: that budget is the fastest locomotion speed x tolerance x dt, plus `TeleportSlack = 16` studs per tick.
  - So a steady speed hack, for example running at swim speed in kid form, is now only logged at Watch.
  - Suggested fix in MovementValidator: pull back to the oldest point in the speed window when the speed strikes are sustained (or Medium). The validator would then neutralise it as this design assumes.
- **Security/WeaponTiming "says FireRate for spacing and FireBurst for an arrival-budget overflow" fails (line 78: `#reasons` is 0).**
  - The cause is the shots fixer's FireValidator change ("2026-10-12, live fix: shots"): a fresh entry now counts as a full 1 s gap (`BurstSeconds`), so 10 shots spaced one interval apart starting 1 s back no longer overflow.
  - The spec needs a gapless stream: commit a shot at the same arrival time first.
  - I left it alone because the semantics are theirs and may still be changing. Whoever finalises FireValidator should update the spec, or ask me to.
- `Bomb.Origin` and `Movement.Teleport` are Plausibility (evidence) and can still come from lag: jump-pad shots, and stalls over 1.6 s (findings 3 and 5).
  - With the soft part full at 45, a couple of Medium Plausibility reports reach Throttle.
  - The fixers who own BombService and MovementValidator decide whether those checks get more tolerance.

## Rollback

- **Behaviour only:** in SecurityConfig, delete the `NonEvidenceCap = 45` line, set `LagArtefacts = {}`, and remove `"RequestCharacterState"` and `"AimUpdate"` from `Actions.Ignore.Allowed`.
  - The model treats nil or empty as the old behaviour.
  - The new specs will then fail, so restore them too.
- **Full restore:**
  1. Serve this folder: `python3 -m http.server 8890` from `reference/live_fix_security`.
  2. In Studio (Edit), for each script: GetAsync `http://127.0.0.1:8890/before/<file>`, check that the current Source checksum still equals the "after" value in the table above, then `ScriptEditorService:UpdateSourceAsync(script, function() return before end)`.
  3. Abort if any checksum differs, because someone edited the script since.
- Rojo / InkSync may overwrite Studio-only edits: re-apply from `after/` if a sync reverts them.

## Live checks owed

- On a live server with the Developer Console (server log `[Security]`): a laggy or throttled-connection session should log at most "is now Watch" and never Throttle, Ignore or Kick.
- Swimming and wall-swimming while the server lags should give no Movement.Flight reports.
- An ignored test account (raise it with an admin tool, if one exists) should still swim and move without rubber-banding.
- ExploitSimulations (Security/Integration) should be run in a playtest through the DevBridge once a playtest slot is free.
