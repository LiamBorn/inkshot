# InCombat on the combatant records (Teleporting build, incombat-server stream, 2026-10-16)

Plan: reference/teleport_inkshot/PLAN.md, D9 "In combat: show it" and the §8 row "Server: combat timer → Store".
Shared rules: ../RULES.md.

## Contract (for mapview-motion / TargetPins)

- **Where:** a boolean attribute **`InCombat`** on every `ReplicatedStorage.Combatants.<id>` record, for players and
  bots. The key is `Keys.CombatantAttributes.InCombat` (= `"InCombat"`).
- **True** while the combatant **dealt or took** weapon / ability damage in the last **4 s**. That means a hit with
  `SourceKind` Weapon, Bomb or Special that actually took HP. Each new hit restarts the 4 s, and a window is never
  shortened.
- **False** otherwise:
  - The record gets `false` as soon as DamageService tracks it.
  - Never set by enemy ink, sea or kill-volume deaths, or System damage.
  - Never set by blocked hits: spawn protection, base shelter, friendly fire, or hitting yourself.
- **Cleared at once:**
  - On a splat (the victim; the killer stays in combat).
  - On a respawn (a new life).
  - On leaving the fight without a splat (QUIT MATCH bench, despawn).
  - On `ResetHealth` (match setup).
  - **At match end**: any phase where `MatchPhases.ControlsLocked` is true, i.e. Ended (time's up), Results,
    Resetting, Loading and Intro. Hits are ignored until the phase frees controls again (Playing / FinalPhase / Lobby).
- A splatted attacker's rounds still in flight never put it back in combat. A dead combatant is always `false`.
- **Written only on change** (`setIfChanged` plus the record's last-written value). Expiry is checked on DamageService's
  existing damage tick (WorldConfig.ServerTickRate), so `false` lands within one tick of the 4 s, plus replication.
- Clients: treat a missing attribute as `false`. It is on enemies too, like HP; showing it only for teammates is up
  to the HUD.
- Server code can ask `DamageService:IsInCombat(id)`, which uses the same rule.
- No new remotes and nothing from the client: the attribute comes only from DamageModel's `ApplyDamage` (the
  server's only HP path).

## What exists already (looked at first)

The Lobby button's "5 s InCombat lock" (reference/lobby_button) is server-side, but it isn't reused:
- It lives in `MatchService.Environment` (local `hurtAt`, os.clock).
- It records victims only (`DamageService.Damaged`, Applied > 0), with no attacker side.
- It is private to the MatchMachine environment.

It is left unchanged; its QuitCombatLock stays 5 s, victim-only. The new window lives where HP, deaths and new lives
already live: `DamageService.DamageModel`. The phase rule follows the pattern BombService and SpecialService already
use: a `ReplicatedStorage` MatchPhase attribute watcher with `MatchPhases.ControlsLocked`.

## Scripts

Checksum `h = (h*31 + byte) % 2^32` over the source. Before and after copies are in `before/` and `after/`. The live
checksums were verified after the push.

| Script | Before | After | How |
|---|---|---|---|
| ServerScriptService.Server.Services.DamageService.CombatWindow | (new) | 445802962 | new ModuleScript, whole-file push (`after/CombatWindow.new.lua`) |
| ServerScriptService.Server.Services.DamageService.DamageModel | 691842936 | 637474744 | multi_edit, 10 exact edits |
| ServerScriptService.Server.Services.DamageService | 2834078833 | 3473847556 | multi_edit, 8 exact edits |
| ReplicatedStorage.Shared.Types.Keys | 2491367792 | 3837839135 | multi_edit, 1 edit (`CombatantAttributes.InCombat`) |
| ServerStorage.Tests.Damage.InCombat.spec | (new) | 1800816881 | new spec (`after/InCombat_spec.new.lua`) |

`before/MatchService.Environment.ref.lua` (641126319) is a reference copy only. It is unchanged.

### DamageModel
- Requires `script.Parent.CombatWindow`. HealthRecord gains `CombatUntil` and `InCombat`, and ModelData gains `_combatOff`.
- `Track` writes `InCombat = false` on every new record.
- `_clearHistory` now takes `self` and ends the window. It is called on a splat, a new life, leaving the fight and
  ResetHealth.
- `ApplyDamage` calls `_combatHit(request, result, now)` just before `Damaged:Fire`, so listeners see the attribute
  already set.
- `Step` calls `_stepCombat` right after `_reconcile`, which handles expiry.
- New methods:
  - `_publishCombat`, `_enterCombat` (alive only), `_combatHit`, `_stepCombat`.
  - `SetCombatTracking(enabled)`: false clears all and ignores hits.
  - `IsInCombat(id)`.
- Header bullet added.

### DamageService
- Requires Keys and MatchPhases. New local `combatAllowed()`, which is `not ControlsLocked(MatchPhase)`.
- `buildModel` applies it, also on `SetEnvironmentOverrides` rebuilds.
- `Start` connects `ReplicatedStorage:GetAttributeChangedSignal(MatchPhase)` to `model:SetCombatTracking(combatAllowed())`.
  `Stop` disconnects it.
- Additive `DamageService:IsInCombat(id)`. The header was updated.

## Specs (filtered, Edit mode)

| Filter | Result |
|---|---|
| Damage/InCombat (new) | 25 passed, 0 failed, 0 skipped |
| Damage (all Damage specs: DamageModel, NoClientDamage, OneShot, HitZoneFeedback, Respawn/Spawn…) | 224 passed, 0 failed, 3 skipped |
| Contracts | 19 passed, 0 failed, 0 skipped |
| Characters | 204 passed, 0 failed, 1 skipped |
| Character | 281 passed, 0 failed, 2 skipped |
| Security | 83 passed, 0 failed, 3 skipped |

The skips are the existing live/playtest-only cases. The full suite was not run (the coordinator runs it).

The InCombat spec covers:
- Pure rules: what counts, `extend` / `active`, and the phases that lock controls.
- The model on DamageFakes:
  - false on track; dealt and took; the 4 s expiry boundary; extension by later hits.
  - Blocked, friendly-fire, enemy-ink and system hits start nothing.
  - A splat clears the victim while the killer stays in combat; a world death clears too.
  - A dead attacker's in-flight hit doesn't count; a new life starts false.
  - Leaving the fight, ResetHealth and `SetCombatTracking(false/true)` clear it.
  - Exactly 2 attribute writes for 5 hits plus the expiry.
- DamageService wiring, checked from its source (requiring the service would start live dependencies).

## Rollback

Restore `before/DamageModel.lua`, `before/DamageService.lua` and `before/Keys.lua` (check the after checksums first).
Then delete `DamageService.CombatWindow` and `Tests.Damage.InCombat.spec`. Nothing else references them. A record
keeps a stale `InCombat` attribute only until the server restarts.

## Live checks owed (coordinator, in a playtest)

1. In a bot round, shoot an enemy bot. Both `Combatants.<you>` and `Combatants.<bot>` should read `InCombat = true`,
   then `false` about 4 s after the last hit.
2. A teammate bot fighting shows true on its record. That is what TargetPins' red pulse reads.
3. When the player is splatted, their record goes false at once and stays false after the respawn.
4. Time's up (MatchPhase Ended) turns every record false.
5. No new warnings from DamageService in the log.

The DevBridge recipes in the wip-place-codebase memory apply. For instance, a temporary server Script can call
`DamageService:ApplyDamage({VictimId, AttackerId = enemy bot, Amount, SourceKind = "Weapon"})`.
