# GameplayHUDNew build: server session (2026-10-16)

Server half of "a 10 s cooldown every time an ability is used" (PLAN.md §4, D9 ★A, D10 ★A). Edit mode only, no
playtest, no new remote. RemoteFuzz / NoClientDamage untouched.

## What's live in WIP

**Special (ability X)**
- `SpecialConfig.Lock` now has two values:
  - `Seconds = 5`: the spawn lock (unchanged);
  - `UseSeconds = 10` (new): the lock after a use, counted from when the special ends or is cut short (the old rule).
- `SpecialService.lockFrom(record, time, kind)` takes `"Spawn"` or `"Use"`. Both use paths pass `"Use"`: the end in
  `stepOnce` and `cancelActive`, which covers a cut-short use. `CharacterSpawned` passes `"Spawn"`.
- **A spawn never cuts a running use lock short.** Example: you use the special, die, and RESPAWN NOW 2 s after it
  ended. The 10 s use lock keeps running; the spawn lock is now + 5 or the use lock's end, whichever is later. Without
  this, an early respawn would have shortened the 10 s cooldown to about 7 s.
- Unchanged:
  - `submitUse` still rejects `"Locked"` (no security report), and only while a match is live (`MatchPhases.IsLive`).
  - When the lock ends, the gauge fills, so the Special is a pure 10 s cooldown after a use.
  - The admin power InfSpecial still skips the lock.
  - Locks still reset when a match starts loading.
- New API:
  - `SpecialService:GetLockSeconds("Spawn" | "Use", lock?)`. `lock` is an optional `SpecialConfig.Lock`-shaped table
    that lets a spec check the fallback.
  - Spec-only `SpecialService:_LockAfter(id, kind, time?)`.

**Grenade (ability G)**
- New `SubWeaponConfig.GrenadeCooldown = 10`, a top-level key.
- How `BombService` uses it:
  - Every accepted throw writes `GrenadeLockedUntil = serverNow + 10` on the thrower's record (players and bots), but
    only while a match is live.
  - A throw before that time is refused with reason **`"Cooldown"`**: no security report, no ink paid, no Seq penalty.
  - The cooldown is checked right after the 0.25 s spacing check (`"Rate"`, still reported) and before the origin and
    ink checks. A refused throw never starts a cooldown.
  - The cooldown is anchored to the server's clock when the throw is accepted, not the client's `ClientTime`.
- The cooldown is kept through a splat. It is cleared when:
  - the match phase leaves Playing / FinalPhase;
  - the combatant leaves;
  - `BombService:Stop()` runs.
- **The Ink RPG is not affected.** It is a gun fired through WeaponService and never goes through BombService. With an
  RPG utility, G only selects slot 3.
- Unchanged:
  - ink cost 50;
  - `MinThrowInterval` 0.25 s;
  - `MaxActivePerOwner` 4;
  - bots' own pacing, `BotConfig.Actions.BombCooldown {5, 11}`: a bot try inside the server's 10 s is simply refused
    with "Cooldown", and the bot goes on firing.
- New API:
  - `BombService:GetGrenadeLockedUntil(id)`;
  - spec-only `:_SetCooldownEnforced(on?)` and `:_SetGrenadeLockedUntil(id, t?)`.
- **The attribute name** comes from `Keys.CombatantAttributes.GrenadeLockedUntil` when Keys lists it, otherwise the
  literal `"GrenadeLockedUntil"`. Keys has no owner in this build, so I didn't add it (see "For other sessions").

## For the HUD (lead)

| Slot | Record attribute on `ReplicatedStorage.Combatants.<id>` | Unit | Length |
|---|---|---|---|
| X Special | `SpecialLockedUntil` (existing) | ServerTime (`workspace:GetServerTimeNow()`), seconds; nil = unlocked | `SpecialConfig.Lock.UseSeconds` (10) after a use, `Lock.Seconds` (5) after a spawn |
| G Grenade | `GrenadeLockedUntil` (new) | ServerTime, seconds; nil or a time in the past = ready | `SubWeaponConfig.GrenadeCooldown` (10) |

- Time left = `attribute - workspace:GetServerTimeNow()`. Both configs live in ReplicatedStorage, so the client can
  read the lengths.
- For the liquid level, divide the time left by `UseSeconds` / `GrenadeCooldown` (10). A spawn lock then starts at
  half (5 of 10).
- The server answers an early press with `"Locked"` (Special) or `"Cooldown"` (Grenade). Neither is reported to
  security.

## Checksums (`(h*31+byte) mod 2^32` over the whole Source)

| Script | Before (= CONTRACT start) | After |
|---|---|---|
| `ReplicatedStorage.Shared.Config.SpecialConfig` | 6028 / 341857323 | 6284 / 2994033686 |
| `ServerScriptService.Server.Services.SpecialService` | 43096 / 786247868 | 44898 / 158535629 |
| `ServerScriptService.Server.Services.BombService` | 27525 / 2205760720 | 31374 / 2674920433 |
| `ReplicatedStorage.Shared.Config.SubWeaponConfig` | 6664 / 712225279 | 7103 / 1026047411 |
| `ServerStorage.Tests.Specials.Integration.SpecialLive.spec` | 21218 / 1781814390 | 21438 / 3973265544 |
| `ServerStorage.Tests.Bombs.Integration.BombLive.spec` | 15902 / 2317353910 | 17560 / 1054193381 |
| `ServerStorage.Tests.Specials.UseLock.spec` (new) | – | 6690 / 421389000 |
| `ServerStorage.Tests.Bombs.GrenadeCooldown.spec` (new) | – | 9979 / 3526204195 |

Exact copies are in `before/` and `after/` (specs under `*/specs/`). Every push was checked against the old checksum
first and verified after.

## Rollback (config values; nothing else to undo)

- Special back to one 5 s lock: in `SpecialConfig`, set `Lock.UseSeconds = 5`. Removing the line also works:
  `SpecialService` then falls back to `Lock.Seconds`.
- No grenade cooldown: in `SubWeaponConfig`, set `GrenadeCooldown = 0`. Nothing is throttled and no attribute is
  written.
- Full revert: push `before/*.lua` back. Check that the live checksum equals the "After" column first. Then delete the
  two new specs.

## Specs (Edit mode, filtered, in `task.spawn`)

| Filter | Result |
|---|---|
| `Specials` | 49 passed, 0 failed, 2 skipped (integration: playtest only) |
| `Bombs` | 31 passed, 0 failed, 1 skipped (integration: playtest only) |
| `Specials/UseLock` (new) | 9 / 0 / 0 |
| `Bombs/GrenadeCooldown` (new) | 8 / 0 / 0 |
| `Weapons/OriginLead` (drives `BombService:SubmitThrow`) | 12 / 0 / 0 |
| `Bots` | 117 / 0 / 10 |
| `Security` | 83 / 0 / 3 |
| `Admin` | 609 / 1 / 1. The one failure, `Admin/PanelView` "tweens open and closed in time", is a UI tween-timing flake under load: it passed alone (9 / 0 / 0) with the drawing probe green. Not related. |

- **New specs**
  - `Specials/UseLock`: lock lengths, the `UseSeconds` fallback, use vs spawn (a spawn never shortens a use lock),
    `SpecialLockedUntil` replication, the InfSpecial bypass.
  - `Bombs/GrenadeCooldown`: drives the real `SubmitThrow` on stand-ins (the OriginLead pattern). It checks:
    - the 10 s lock and the `GrenadeLockedUntil` attribute;
    - `"Cooldown"` with no report and no ink;
    - `"Rate"` is still checked first;
    - a throw goes through again after the lock;
    - a NoInk refusal starts no cooldown;
    - nothing is throttled outside a live match;
    - clearing the lock clears the attribute.
- **Playtest-only specs updated, not run** (they skip in Edit mode; the lead's playtest runs them):
  - `Specials/Integration/SpecialLive`: a cut-short use now expects the use lock (`GetLockSeconds("Use")`).
  - `Bombs/Integration/BombLive`:
    - the forged-requests test clears the thrower's cooldown before its second valid throw, which would otherwise be
      refused in a live round;
    - new live test: a throw starts the cooldown and the next one is refused with "Cooldown".

## For other sessions / follow-ups (not my files)

- **Keys** (`ReplicatedStorage.Shared.Types.Keys`, owner "integrator"): add
  `GrenadeLockedUntil = "GrenadeLockedUntil"` under `CombatantAttributes`, next to `SpecialLockedUntil`. BombService
  and the new spec already prefer the Keys entry once it exists. Nothing breaks without it.
- **Lobby loadout stats show the old number.** `LobbyController.WeaponsModel:463` and LoadoutModel show the Special's
  cooldown as `Lock.Seconds`, so they read "5 s". The use cooldown is now 10 s. Their specs pin `Lock.Seconds`
  (`Lobby/WeaponsModel.spec:1247/1263`, `Lobby/LoadoutModel.spec:728/741`), so they still pass. Whoever owns the lobby
  can switch both to `Lock.UseSeconds or Lock.Seconds`.
- **The V1 AbilityBar overfills (rollback HUD only).** `MatchHud.Screens.AbilityBar:243` fills with
  `left / Lock.Seconds`, so a 10 s use lock starts at 200 %. GameplayNew (live today) shows whole seconds, so it's
  fine.
- **Bots** could pace their grenades at 10 s or more (`BotConfig.Actions.BombCooldown {5, 11}` → `{10, 14}`) to stop
  wasting tries. Optional.
- **Admin InfInk** doesn't skip the grenade cooldown (InfSpecial does skip the Special lock). Say if admins should be
  exempt.
- PLAN §10 M3 also lists "the client caller for `DropFlag` on B". That's client input (InputController belongs to the
  input session), so it isn't in this server change.
