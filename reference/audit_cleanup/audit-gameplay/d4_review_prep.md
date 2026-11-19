# D4 / shared #3 review prep (audit-gameplay, 2026-11-12 ~21:40Z)

Who reads each server-only field, from every script in the 14:41Z recovery copy (1910 scripts, offline: no Studio scan).
Re-check the few live sources that matter in my window if audit-server's hunks touch them.

## Must stay readable on the client (Shared code that the client requires reads them)

| Field | Reader | When | If moved |
|---|---|---|---|
| `PlayerConfig.Movement.Validation.SpeedWindow` | `Shared.Movement.Slide`:34 `local SPEED_WINDOW = PlayerConfig.Movement.Validation.SpeedWindow` | at require | `MovementController` (client) requires Slide: the client's movement fails to load |
| `SlideConfig.Server.Cooldown`, `.LagSlack` | `Shared.Movement.Slide`:210 `WhyNotGrant`, :225 `GrantSeconds` | at call (server grant only) | Slide (Shared) would have to require a server module or take them as arguments |
| `WeaponConfig.Framework.Validation.IntervalTolerance` | `Shared.Weapons.Archetypes.Common.ShooterRules`:38 `local GAP_SLACK = ...` | at require | ShooterRules is client prediction (WeaponData, Archetypes.Shooter, Showroom Gun / TestFire): every shooter fails to load on the client |
| `NetworkConfig.MaxVectorMagnitude`, `.MaxStringLength` | `Shared.Networking.Schema`:204, :255 (defaults); `Shared.Paint.PaintTransport`:59 (at require) | both | Schema validators and PaintTransport run on the client too |
| `NetworkConfig.MaxSequenceJump`, `.MaxClientTimeSkew`, `.MaxLagCompensation` | `Shared.Weapons.Subs.RequestGate`:47, :63, :85 (defaults) | at call | only BombService / SpecialService require RequestGate (server), but it is Shared code: either the callers pass the three values (its optional args) or RequestGate moves server-side (a restructure: the lead's call) |

## Server (+ specs) only: movable

- `PlayerConfig.Movement.Validation` (all but SpeedWindow): `MovementValidationService.MovementValidator`:169,
  `MovementValidationService`:110, `SpecialService.InkTempest`:32 (MaxRiseSpeed).
- `PlayerConfig.Squid.Validation`: `MovementValidator`:170.
- `WeaponConfig.Framework.Validation` (all but IntervalTolerance): `WeaponService.FireValidator`:57,
  `WeaponService.Archetypes.Common.ServerKit`:50, `WeaponService`:258, `WeaponService.Melee`:38, `ProjectileService`:174.
- `SubWeaponConfig.Framework.Validation`: `BombService`:140.
- `MeleeConfig.Server`: `WeaponService.Melee`:167, :230, :231 (`MeleeMath.judge` gets CooldownSlack as a fact; the client's
  `MeleeMath.gate` never reads it). MeleeConfig's `export type Config` (`Server: {...}`) and `table.freeze(MeleeConfig.Server)`
  go with it.
- `NetworkConfig.MaxMuzzleOffset`: `WeaponService`:260.
- Specs that read moved fields (audit-server updates them in the same window): Movement.Integration.Validation,
  Movement.LagStalls, Movement.MovementValidator, Movement.Slide (x5 for Slide.Server), Security.Integration.
  SpecialAndLobbyExploits, Squid.Integration.SquidLive, Squid.SquidValidation, Weapons.OriginLead, QA.Probe.ThreeHitSplat,
  Weapons.Archetypes.ArchetypeConfig, Weapons.FireValidator, Weapons.Integration.WeaponLive, Bombs.GrenadeCooldown (x2),
  Weapons.Melee, Weapons.WeaponConfig, Weapons.ShotGeometry; NetworkConfig bounds also in Foundation.Schema,
  Security.WeaponTiming, Character.CombatantStore, QA.Integration.RemoteFuzz.

## BalanceConfig.Apply (shared #5)

- `BalanceConfig.Paths` has no id under any Validation / Server block (Rules.* -> PlayerConfig Health / Ink / EnemyInk /
  Respawn; Melee.* -> MeleeConfig Damage / Range / HalfAngle / WindUp / Cooldown; Slide.* -> SlideConfig Duration /
  PeakScale / Cooldown). Moving the blocks loses no balance value.
- One derived write: `deriveSlide` sets `SlideConfig.Server.Cooldown = max(0, round(Cooldown - 0.3, 2))` once the
  editor moved Slide.Cooldown (today BalanceConfig's Slide.Cooldown 1.6 = the default, so it does not fire; the server
  runs on the hand-written 1.3). If SlideConfig.Server moves, deriveSlide becomes a silent no-op (its `type(tbl.Server)`
  guard): the server module must derive the cooldown from SlideConfig.Cooldown itself, or a later editor change of the
  slide cooldown leaves the server refusing grants the client predicts (the speed checks then flag real slides).

## Rollback copies that would break if restored after the move

- `ServerStorage.WeaponInspect_Rollback.WeaponService_before`:251-253 reads `FRAMEWORK.Validation` and
  `NetworkConfig.MaxMuzzleOffset + VALIDATION.MuzzleSlack` at require: restoring weapon inspect's rollback after D4
  fails at load. Tell weapon inspect / the lead, or leave read-only aliases.

## Not in D4's list (note)

- `Shared.Movement.JumpPads`:30 reads `JumpPadConfig.Validation` (Shared, client): JumpPadConfig must keep it.

## Agreed plan (audit-server, ~21:50Z; my OK with notes)

KEEP in Shared: Movement.Validation.SpeedWindow (the table stays as its shell), the whole SlideConfig.Server block,
Framework.Validation.IntervalTolerance (shell table), NetworkConfig MaxVectorMagnitude / MaxStringLength /
MaxSequenceJump / MaxClientTimeSkew / MaxLagCompensation. MOVE to `ServerScriptService.Server.Services.SecurityService.
ValidationConfig` (data only, frozen; the Loader only boots direct children of the service folders): Movement (+ SpeedWindow
re-read from Shared), Squid, Weapon (+ IntervalTolerance re-read), SubWeapon, Melee (MeleeConfig's type field and freeze
line go), Network = { MaxMuzzleOffset }. Readers change one require + the indexed table; specs in the same push; number-
bearing comments move with their fields. Aliases: BombService FRAMEWORK = SubWeaponConfig.Framework -> SubWeapon;
ServerKit / ProjectileService / WeaponService / WeaponService.Melee via WeaponData.Framework (= WeaponConfig.Framework)
-> Weapon. Next: audit-server sends exact hunks with live checksums after its window 2; I check them read-only.

## Review of audit-server's exact hunks (audit-server/shared3/HUNKS.md, ~22:4xZ): OK with one must + notes

Checked offline: every hunk replayed on audit-server's pulled_w2 copies (22:27Z): 30 files, each old once, each result
= the stated after checksum / bytes = its staged_s3 copy; the new ValidationConfig 4233862557 (8695 B) = staged. All 59
moved values and their comment lines carried verbatim (only MuzzleSlack's comment re-pointed); SpeedWindow /
IntervalTolerance re-read from Shared. Post-D4 view (14:41Z copy + their 22:27Z pulls + my after/ + their afters): no code
reads a moved field (comments and WeaponInspect_Rollback.WeaponService_before only). Aliases right; BalanceConfig.Paths
untouched, deriveSlide intact; top-level locals far from 200 (WeaponService ~154); no overlap with my edits.
MUST: the window-3 live re-grep also covers ServerScriptService + ServerStorage.Tests (scripts / specs made after 14:41Z
by other sessions are in neither copy). Notes: two stale comments ("Squid.Validation.StateTimeout" in
MovementValidationService:14, MovementValidator:19); restoring weapon inspect's WeaponService_before after D4 errors at
require (nil MaxMuzzleOffset + nil MuzzleSlack) and the Loader fail-fasts the server boot: D4's rollback first;
SecurityConfig.Validation (Shared) holds more server-only knobs: for the lead later, not this push.

Follow-up (~22:5xZ): audit-server took the must (its window-3 grep3.lua scans every script, ServerScriptService and
Tests included, skipping the 30 handled files and _Rollback copies) and note 1 (the two comments). Re-replayed the
rebuilt HUNKS.md: all 30 still exact; only MovementValidator (1674475165 -> 2327316905) and MovementValidationService
(162507978 -> 3271643116) changed, comment-only. Rollback order recorded by audit-server (its D4 rollback first, then
weapon inspect's). Correction to note 3: SecurityConfig was already made server-only in D4 (21:1xZ,
ServerScriptService.Server.Services.SecurityService.SecurityConfig; the lead deleted the Shared copy ~22:3xZ); my 14:41Z
copy predated that. None of my live scripts (after/) and no client / Shared script required it.
