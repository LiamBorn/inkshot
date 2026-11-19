# Weapon balance build — WIP place (2026-11-03/04)

The user: "Look through the entire Game and create a plan to rebalance all the Weapons & Abilities. Allow me to be able
to edit the balancing between all the Weapons & Abilities", then "Yes, build it" (build the in-game Balance file with
the plan's numbers). No picks were saved on the page, so every decision is the ★ (D1–D12 A; D6 reverses the user's
10-16 D9 "10 s special cooldown" for the two specials only, through their own `Cooldown`; the shared UseSeconds stays 10).

Plan + editor: `../PLAN.md`, page https://claude.ai/artifact/2QuYUXDvoKBDHCpo9HVFWR (saves the user's numbers to db
`sheets/yours` and picks to `sheets/decisions`).

## What is in the place now

**New** (ReplicatedStorage.Shared.Config):
| Script | Checksum | What |
|---|---|---|
| `BalanceConfig` | 986807132 | every balance number (184 ids, nested by item), the PLAN values (RPG direct 140); edit here. Attribute `Enabled = false` = rollback |
| `BalanceConfig.Paths` | 3539763041 | generated id → { config, path } map (`node model/export.cjs plan paths`) |
| `BalanceConfig.Apply` | 933277232 | the loader: writes the values into each config before it freezes; derived numbers; passive Detail texts; Report() |
| `ServerStorage.Tests.Weapons.BalanceConfig.spec` | 504519181 | 6 specs (paths, values held, rules, RPG cooldown + Hot Loader, specials, passive text) |

**Edited** (before copies in `before/`, checksums = live on 2026-11-03 before the edit; after copies in `after/`):
| Script | Before | After | Change |
|---|---|---|---|
| Shared.Config.WeaponConfig | 2979893950 | 3410578458 | `local config` + Apply hook; new `Framework.Magazine.TopUpDelay = 0.5`; `InkRPG.Cooldown = 0`; header note |
| Shared.Config.SubWeaponConfig | 1026047411 | 1428042823 | Apply hook |
| Shared.Config.SpecialConfig | 2994033686 | 3590808693 | Apply hook; note on a special's own `Cooldown` |
| Shared.Config.PlayerConfig | 1839912404 | 3524989753 | Apply hook |
| Shared.Config.MeleeConfig | 863297801 | 2089555961 | Apply hook (before the table.freeze calls) |
| Shared.Config.SlideConfig | 243899230 | 1801825235 | Apply hook |
| Shared.Config.PassiveConfig | 189364867 | 2206189986 | Apply hook; Hot Loader → `mod("Cooldown", "*", 0.85)`, "Recharges 15% faster" |
| Shared.Config.ItemCatalog | 229821537 | 3159922223 | Apply hook on `{ Arsenal = ARSENAL }` (shop prices) |
| Shared.Weapons.Arsenal | 3673475187 | 4167421174 | slot `Cooldown` / `CooldownUntil`; IsReady/CheckFire "Cooldown"; Fire starts it; `GetCooldownUntil`; TopUpDelay from WeaponConfig |
| Client WeaponController.ArsenalPredictor | 175763506 | 2002738083 | NoteShot starts the predicted cooldown |
| Server SpecialService | 158535629 | 1317581927 | `lockSeconds(kind, lock, specialId)`: a special's own Cooldown; lockFrom passes the special id; GetLockSeconds(…, specialId) |
| Server WeaponService | 3195592237 | 3680441305 | after an accepted shot of a cooldown weapon: record attribute `GrenadeLockedUntil` = the cooldown end |
| Client MatchHud.Screens.GameplayHUDNew | 1388029802 | 2706197091 | X slot total = the special's own Cooldown; G slot shows the RPG's cooldown (total = its Cooldown); grenadeOf returns the RPG lock |

Every config's hook is guarded (a copy of a config outside the Config folder, e.g. the melee rollback spec's clone,
loads its own numbers instead of failing).

**RPG direct hit 130 → 140 (found by Combat/Arsenal during the build):** a direct rocket bursts ~2.7 studs from the
blast's victim point (feet + 2.8), so it adds lerp(80, 25, 0.27) ≈ 65, not the ~76 the model first assumed; 130 + 63.5
(at 3 studs) = 193.5 would no longer splat. 140 keeps "any direct hit splats" (203.5). The model now uses the real
geometry (`directBlastDistance`), and the page / PLAN.md / sheet say 140.

**Specs updated** (exact-string edits through `spec_fix.luau`, dry run first; before → after):
| Spec | Before | After | What |
|---|---|---|---|
| Combat/Arsenal | 3892861667 | 3730187867 | Burst 36/63/29, Shotgun 21/25/17, Pistol 35/61/28; Burst 6 rounds 0.58 s, 4 heads; sniper bolt 1.0; pump 168, all-head pump splats; RPG 140 / 80; head x1.2 |
| Weapons/Archetypes/Blaster | 1131750703 | 1062413109 | direct = RPG.Damage; splash = lerp(Near, Far, 0.5) |
| Weapons/Archetypes/ArchetypeConfig | 4292865275 | 2738864582 | sniper ChargeTime 0.65 |
| Weapons/HitZones | 1956551912 | 3205141214 | shotgun head x1.2 = 25 |
| Weapons/ShooterVariants | 42711460 | 3586639963 | 3 pumps in 1 s (0.45 s pump) |
| Specials/SpecialGauge | 4139224347 | 604068141 | Slam radius 16 / kill 8 / armour x0.5 / 0.15 s; Tempest 76 |
| Specials/SpecialTimelines | 1392216524 | 3582636778 | Slam damage from the config's curve; ring follows Blast.Radius; Tempest per tick = PerSecond x TickInterval |
| Hud/GameplayHUDNew | 231787056 | 2172078157 | X level = 9.75 / the Slam's own Cooldown |
| Lobby/WeaponsMinModel | 2660342133 | 2777476421 | Burst vs AK damage-a-second delta ▼ 95 |
| Bots/UtilityAI | 2994971499 | 3447046892 | Slam bot range 9: useful at range - 1 |
| Weapons/BalanceConfig (new) | — | 504519181 | the 6 Balance specs |
| Specials/Integration/SpecialLive (Play only) | 3973265544 | 371706306 | Slam bots at half the kill radius / mid-ring (from the config); use lock = the Slam's own Cooldown; armour from the config; Tempest tick = PerSecond x TickInterval; the leaps test clears the shared event list first |

Filtered runs after the fixes (Edit): Combat/Arsenal 15/0, Weapons/Archetypes 54/0/2, Weapons/HitZones 9/0,
Weapons/ShooterVariants 11/0, Weapons/Melee 21/0, Weapons/BalanceConfig 6/0, Specials 49/0/2, Hud/GameplayHUDNew 11/0,
Lobby/WeaponsMinModel 21/0, Bots/UtilityAI 12/0.

**Pre-existing test bug fixed:** in SpecialLive the 10-07 lock test shares its describe's bots and event list with the
"leaps under server control" test, so that test always read Activate / Rise / Cancel (the lock test's cancelled slam)
before its own phases. It was masked by the armour check above it until today's armour change; a probe Script showed
the second slam was never cancelled. The test now clears `events` first.

**Results (2026-11-04):**
- Full suite (Edit), after every fix: 7104 passed, 10 failed, 94 skipped. The 10 are not weapon-related and were known:
  Lobby/LobbyDrips, Lobby/LobbySpawnShine x2, UIKit/UiFx x2, UIKit/UiFxOoze (Studio not drawing: the Mac's screen was
  locked), Hud/HudScreens CombatText shoulder (Edit camera), InputCamera/KeyBindsRuntime HudKeycaps (pre-existing,
  reported by the Mobile gameplay controls session), Maps TestingMap validation (pre-existing), Foundation/Schema
  oversized-array timing (throttled Studio).
- Play mode (server, through Server.DevBridge RunTests): Weapons/BalanceConfig 6/0, Weapons/Integration 35/0
  (ArsenalLive 8/0), Bombs/Integration 8/0, Specials/Integration 10/0. No script errors and no [BalanceConfig] warnings
  in the server / client log of the playtest.
- Not checked on screen (Studio was not drawing): the HUD's X / G countdowns with the new totals, the Weapons screen's
  passive texts. Both are covered by specs (Hud/GameplayHUDNew, Weapons/BalanceConfig).

Paint note: the Slam's ink ring sits at 0.55-0.85 x Blast.Radius, so with radius 16 it lands at 8.8-13.6 studs (was
11.4-17.7); the 15-stud centre splat is unchanged, so a Slam paints a little less ground.

Live check of the loader (Edit, FreshRequire): 180 values applied (4 optional per-gun head multipliers unset), 0
skipped, exactly the plan's 21 changes; passive texts rewritten only where numbers moved ("Charge 0.65 s -> 0.59 s",
"Cooldown 8 s -> 6.8 s"); Arsenal RPG: fires at 1, refused "Cooldown" at 4, ready at 9.01; Hot Loader cooldown 6.8.

## Rollback
- Everything at once: set `ReplicatedStorage.Shared.Config.BalanceConfig`'s attribute `Enabled` to false (press Play
  again). Every config uses its own literal numbers = the pre-rebalance game; the RPG's literal Cooldown is 0, the
  specials have no own Cooldown (shared 10 s), TopUpDelay 0.5.
- One number: edit it in BalanceConfig (its line comment shows the old value as "today …").
- Code: `before/` holds every edited script as it was.

## Known edge cases (not fixed)
- A loadout change at respawn builds a new Arsenal: a running RPG cooldown restarts at 0 on the server while the HUD
  still counts the old GrenadeLockedUntil down (rare: re-equip within 8 s of a rocket).
- A cooldown that was running when a match ends is kept by the Arsenal; BombService clears GrenadeLockedUntil at the
  next match start, so the HUD can show ready while the server waits the rest (≤ 8 s, only for a re-used arsenal).
- Passive short Text lines ("Reloads 15% faster") are not regenerated when a passive's VALUE changes; Detail is.
- UIController.Menus.Model.LoadoutModel FALLBACK_STATS (old INKWAVE menu bars) are still hand-set (that menu is not
  the live Weapons screen, which computes its rows from the configs).
