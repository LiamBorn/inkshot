# Admin dashboard: weapons helper (2026-10-14)

Plan: `reference/admin_dashboard/PLAN.md` §5.2 N1 (infink), N2 (explosive), N9 (bigink), N10 (oneshot), N11 (firerate);
§11 D11 A (the RPG's blast: 10 studs, 90 -> 25). Contract: `../../CONTRACT.md`. Every hook is a no-op without its
`AdminService.Powers` flag (one lookup). Place: WIP, Studio `83455a0d-...`.

Folders here: `before/` (live sources pulled before any edit), `after/` (what is live now), `hunks/` (the exact
multi_edit hunks, `.txt` readable / `.json` as sent), `pull/` (reference copies of modules read, not edited).
Checksums are `(h*31+byte) mod 2^32`; every pushed script was verified live == `after/`.

## Scripts changed (all edits are multi_edit hunks; AdminTuning + the 4 specs are new)

| Script | before -> after | What |
|---|---|---|
| `SSS.Server.Services.CharacterService` | 3498314490 -> 279581594 | requires Powers; store option `InfiniteInk = CharacterService:HasInfiniteInk(id)`; new additive `:HasInfiniteInk(id)` (= `Powers.Has(id, "InfInk")`) |
| `...CharacterService.CombatantStore` | 2882859604 -> 3249206839 | `Options.InfiniteInk(id)`: `TryConsumeInk` returns true and takes nothing; `AddInk` with a negative amount (TopUp drain) does nothing; `Tick` fills a below-max tank at once. Stores built without the option (every spec store) are unchanged |
| `...PaintService` | 598903566 -> 3094702661 | requires Powers; `bigInk(source, spec)` before `clipForFields` (fields still win): BigInk painter -> a copy with `Radius x 2`, capped at `PaintConfig.MaxSplatRadius` (64; codec stores Radius x 32 in u16). Stripe: Radius is the half width (widens); explicit Length unchanged |
| `...DamageService.DamageModel` | 1208320904 -> 691842936 | Environment `OneShot(attackerId)?`; in `ApplyDamage`, after friendly fire / shelter / SpawnProtected / Invulnerable / armour: Weapon or Bomb hit from a flagged attacker -> `amount = max(amount, victim HP)` |
| `...DamageService.Adapter` | 2792729393 -> 4222664597 | requires Powers; live env `OneShot = Powers.Has(attackerId, "OneShot")`; `EntryNames.OneShot` |
| `...WeaponService` | 2619043811 -> 1276536998 | applied after the coordinator's "WeaponService clear" (on top of the Equip session's `spawnSlots`). Requires ServerKit + Powers. InfInk: `keepLoaded` before `Arsenal.CheckFire` (fills the magazine in hand, ends its reload) and after `Arsenal.Fire` the round comes back (no `autoReload`). FireRate: `interval /= adminFireScale(...)` before CheckRate / CommitShot; a lowered rate holds the old one 1 s (`FIRE_RATE_EASE`) so shots already in flight at the old cadence are not refused. Explosive: `WeaponService:AdminBlast(ownerId, centre, options?)` + `context.Projectiles` proxy (Spawn wraps OnHitCombatant / OnHitWorld of an Explosive owner's rounds; Hitscan blasts at the hit point); one blast per shot (key owner:seed:weapon, 1 s); never for a Blaster (the RPG) |
| `StarterPlayerScripts.Client.Controllers.WeaponController` | 2856687480 -> 2066606784 | requires AdminTuning (1 new top-level local; compiles). Ink: `GetInk` full and `SpendInk` skipped with AdminInfInk. `arsenal:SetInfinite(...)`; `stepArsenal` calls `arsenal:KeepFull()`. `equip`: key += `AdminTuning.key(rate)`, definition = `AdminTuning.applyFireRate`. Init: `AdminTuning.watchBlasts` plays `ProjectileRenderer:PlayExplosion(pos, owner ink, 12)` + `"RocketBoom"` |
| `...WeaponController.ArsenalPredictor` | 162171289 -> 175763506 | `SetInfinite(fn?)`, `IsInfinite()`, `KeepFull()`; infinite: `SpendRound` takes nothing, `NoteShot` schedules no reload |
| `...WeaponController.AdminTuning` (new) | -> 2575508233 | pure: `infiniteInk`, `ink`, `fireRate` (1..3), `key`, `applyFireRate`, `decodeBlast`, `watchBlasts`, `BlastFxRadius` (= InkRPG ExplosionFxRadius 12) |

New specs (created via multi_edit under a plain name, filled from `after/specs/`, renamed):

| Spec | sum | Tests |
|---|---|---|
| `Tests.Character.InfiniteInk.spec` | 3368315656 | 11 |
| `Tests.Paint.BigInk.spec` | 3352441816 | 7 |
| `Tests.Damage.OneShot.spec` | 4060703650 | 12 |
| `Tests.Weapons.AdminWeaponPowers.spec` | 3594491292 | 21 (client AdminTuning + ArsenalPredictor; server FireRate / InfInk / AdminBlast / Explosive rounds / shotgun dedupe / charger hitscan / RPG skip, Edit-mode stand-ins like Weapons/OriginLead) |

## How each power works

- **InfInk** (N1): server tank (CombatantStore via CharacterService), magazines (WeaponService), client prediction
  (WeaponController GetInk / SpendInk, ArsenalPredictor). The HUD gauge reads `WeaponController:GetPredictedInk()`
  and `AmmoChanged`, so it needed no change. Turning it on while a magazine is half empty or reloading: the server fills
  it on the next shot, the client on the next frame (KeepFull).
- **BigInk** (N9): every `PaintService:Paint` with a `source.CombatantId` (shots, trails, grenades, specials, blasts).
- **OneShot** (N10): `SourceKind` Weapon or Bomb only (AdminBlast splash is Weapon, so it counts too); Special /
  EnemyInk / Environment / System unchanged.
- **FireRate** (N11): the server divides every spacing it checks. The client shortens only what is safe:
  FireInterval for Shooter / Blaster / Slosher / Splatling / Dualies; a burst weapon's `Burst.ShotInterval` only (its
  FireInterval also groups bursts on the server); Charger and Roller keep their numbers (the server's charge-start and
  roll rules read FireInterval), so they fire at the normal rate. Bloom: the client recovers bloom slightly earlier
  than the server after a pause (cosmetic spread prediction only).
- **Explosive** (N2, D11 A): AdminBlast = InkRPG.Blaster numbers read from WeaponConfig (SplashRadius 10, Near 90,
  Far 25, CentreOffset 2.8, BurstPaintRadius 11, Probe 16, Lift 0.8, LosLift 0.5) through `ServerKit.Splash` /
  `ServerKit.PaintBelow` (so friendly fire, protection and OneShot apply; lag-compensated with the projectile's
  SimTime - ViewDelay). The RPG's explosion FX is client-predicted, and no remote could be added (Remotes /
  Types.Net are off limits), so the server writes the owner's record attribute `AdminBlast = "seq|x|y|z"`; every
  client's WeaponController watches all records and plays the same fireball + "RocketBoom" (camera shake comes
  from ProjectileRenderer's explosion log, as for the RPG). Attribute changes in one network frame can coalesce:
  two blasts by the same owner in the same frame may show one fireball (damage / paint are unaffected).

## Results (filtered, Edit mode)

- New: InfiniteInk 11/0, BigInk 7/0, OneShot 12/0, AdminWeaponPowers 21/0.
- Damage 199/0/3 (includes Damage/NoClientDamage), Paint 182/0/3, Character 281/0/2, Combat 66/0/0, Weapons 358/0/11.
- NoClientDamage 3/0/0, Squid 74/0/3, Bombs 23/0/1, Security 83/0/3, Contracts 19/0/0, Admin 588/0/1, Specials 40/0/2,
  Bots 117/0/10. Full suite not run (coordinator).

## Live checks owed (need a playtest; not run here)

1. `infink` on: hold fire with the AK / Shotgun / RPG: the gauge stays full, no "RELOADING", no reload sound; a grenade
   still throws; turn it off mid-fire: normal spending resumes.
2. `firerate 3` with the AK, Slosher, Splatling, Dualies, RPG (+ infink): ~3x cadence, no `Weapon.FireRate` /
   `Weapon.FireBurst` reports in the server log; `firerate 1` mid-fire: no refusals in the next second. Burst rifle:
   faster inside a burst only. Sniper / Roller: normal rate (by design).
3. `explosive` with the AK on a bot: fireball + boom at each landing (yours and another client's view), bots take
   splash, ground splat r 11; Shotgun: one blast per shot; Sniper: blast at the beam's end; RPG: unchanged.
4. `bigink`: AK splats twice as wide; Roller band twice as wide; base forcefields still clip enemy ink.
5. `oneshot`: any AK hit splats a bot; a spawn-protected or teammate target is still safe.
6. Bots via `infink/explosive/oneshot/bigink <bot>`: same behaviour (flags on the combatant).

## Follow-up fix: review #12, `AdminTuning.watchBlasts` connections (2026-10-14, weapons live session)

- **The problem:** `watchBlasts` kept one connection per combatant record ever seen in a session-long list. Bots
  respawn as new records, so that list only grew.
- **The fix:** it now keeps one connection per record in a table keyed by the record.
  - The folder's `ChildRemoved` drops and disconnects a record's connection. A record that comes back is watched once
    again.
  - The returned stop function disconnects both lists.
  - The API and the callbacks are unchanged.

| Script | before -> after | What |
|---|---|---|
| `...WeaponController.AdminTuning` | 2575508233 -> 3860286867 | `perRecord` table + `drop` on `ChildRemoved`; header line notes it |
| `Tests.Weapons.AdminWeaponPowers.spec` | 3594491292 -> 3406191474 | +1 test: a record that leaves the folder no longer calls back; back in the folder it calls back once; nothing after stop. It fails on the old code. |

- **How it was pushed:** multi_edit hunks in Edit mode, checksums checked before and after.
  - The spec was renamed to a plain name for the edit, then renamed back.
- **Copies:** `../../live/weapons/fix_watchblasts/`, with `before/`, `after/` and the hunks as JSON.
  - `after/` here is updated too.
- **Specs:** AdminWeaponPowers 22/0. The whole `Weapons/` folder: 293 passed, 1 failed, 10 skipped.
  - The one failure is InspectGate's input-binding test.
  - It comes from the GameplayNew InputConfig change (Emote shares Inspect's key), not from this fix.

