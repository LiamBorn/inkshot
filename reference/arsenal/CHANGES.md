# Ivory arsenal — weapons replaced and added (WIP place, 2026-10-03)

The guns in `Workspace.Ivory_Arsenal_Library` are now the game's weapons.

| Old (id)                          | New (id)                       | Mechanics                                                                 |
|-----------------------------------|--------------------------------|---------------------------------------------------------------------------|
| Spritzer (`Spritzer`)             | Ink AK (`InkAK`)               | Shooter, full auto. Spritzer numbers unchanged (36 dmg, 10/s, 3 hits).     |
| Twinfin Dualies (`TwinfinDualies`)| Ink Burst Rifle (`InkBurstRifle`) | Shooter + `Burst`: 3 rounds 0.07 s apart, 0.3 s between bursts, 35 dmg (a full burst splats), range 60. |
| Popper Blaster (`PopperBlaster`)  | Ink Shotgun (`InkShotgun`)     | Shooter + `Pellets`: 8 pellets in a 7° cone, 18 dmg each, 0.8 s pump, fades out by ~36 studs. |
| Glint Charger (`GlintCharger`)    | Ink Sniper (`InkSniper`)       | Charger (hold to charge, hitscan, scope zoom). Glint Charger numbers unchanged. |
| Splat Bomb (`SplatBomb`)          | Ink Grenade (`InkGrenade`)     | Bomb. Splat Bomb numbers unchanged; drawn as the Ivory grenade.            |
| —                                 | Ink RPG (`InkRPG`) **new**     | Blaster + `Blaster.Rocket`: rocket 76 studs/s, 1.4 s reload, 22 ink, direct hit 160, blast lerp(120, 35) over 16 studs. Unlock level 8. |

The Dualies archetype has no weapon any more (its code stays; specs drive it with a fixture). The
Blaster archetype now serves the Ink RPG. `InkPistol` in the library is not used (not requested).

## Models (`ReplicatedStorage.WeaponModels`)

Built by `build_weapon_models.lua` from the library: per weapon a Model with PrimaryPart `Grip`
(invisible, at the palm), `-Z` = barrel, `+Y` = top, `Grip.Muzzle` at the barrel tip, the two library
MeshParts renamed `Ivory` / `Dark`. Lengths: AK 2.7, Burst 2.5, Shotgun 2.5, Sniper 3.4, RPG 3.3 studs;
grenade 1.7 tall. The library itself is untouched.

- `CharacterVisualController/Puppet`: `SetWeaponModel(weaponId)` clones the model, places its parts at
  the placeholder's grip every pose update (same bulk move), hides the placeholder, shows/hides the
  model with the kid form, and returns the model's `Grip.Muzzle` for `GetAttachment("Muzzle")`.
  `Release` keeps the clone (swapped on the next bind).
- `CharacterVisualController`: calls it on bind and on the record's `WeaponId` attribute change;
  `CreateDisplayPuppet` takes `WeaponId` (default: the combatant's equipped weapon).
- `SubSpecialController/BombVisuals`: subs with `Visual.Model` are drawn as that model (pooled) with an
  ink-coloured band (`GrenadeBand`) that takes the arming glow; the whole grenade swells.

## Mechanics code

- NEW `ReplicatedStorage.Shared.Weapons.Archetypes.Common.ShooterRules` (copy in `src/`): burst grouping
  (`BurstCount`, `SpacingAfter`) and `PelletDirections` (seeded from the shot seed). Client, server and
  bots use the same functions, so bursts and pellets never desync.
- `Archetypes/Shooter` (client): burst cadence; a started burst finishes after the trigger is
  released; a cut burst (out of ink / can't fire) waits a full FireInterval; pellets rendered for
  local and remote shots.
- `WeaponService/Archetypes/Shooter` (server): `FireInterval` hook (ShotInterval inside a burst,
  FireInterval after it), `BurstCount` state, one projectile per pellet.
- `Bots/BotWeapon`: `cadence(..., spacing?)`; burst shooters use the ShooterRules spacing.
- `Archetypes/Blaster` (client): `Blaster.Rocket` -> renderer kind `"Rocket"` and
  `PlayExplosion` + cue `RocketBoom` (else the old ink burst + `BlasterBoom`).
- `Client/Rendering/ProjectileRenderer`: pooled rocket (ivory body, ink nose, fins, flame + smoke
  emitters, glow light, smoke Trail); `PlayExplosion` (ink core, white-hot flash, fire, smoke, sparks,
  ink globs, ground shockwave ring, light flash; pooled anchors) and the `Exploded` signal.
- `FXController`: camera shake on `ProjectileRenderer.Exploded`; shot cues by `FeedbackMap.soundOf`
  (WeaponConfig `Sound`, else archetype). `FeedbackMap`: `Shotgun` / `Rocket` / `BurstRifle` cue sets.
- `AudioConfig`: cues `ShootShotgun`, `ShootBurst`, `ShootRocket`, `RocketBoom` (existing samples).
- `WeaponData`: types + validation for `Burst`, `Pellets`, `Sound`. `WeaponClient.Renderer`: `PlayExplosion`.

## Config / data

- `WeaponConfig`, `SubWeaponConfig`, `ItemCatalog` (8 weapons, default loadout Ink AK + Ink Grenade).
- Rosters: `BotConfig.Lobby.Weapons`, `GunGameConfig.Ladder` (catalog order, RPG last),
  `QueueConfig.FallbackWeaponIds` gained `InkRPG`.
- UI: `UIController/Catalog` (names/archetypes), `Menus/Model/LoadoutModel` (stat bars + blurbs).
- `DataService/Migrations`: step 2 -> 3 renames the ids in OwnedWeapons (deduped), Loadout and
  RecentMatches. The Studio test profile migrated on the first playtest ("migrated from v2").
- Everything else: the id rename (`rename_ids.lua`, ~120 scripts incl. specs and DevTools).

## Tests

Full suite after the change: **2667 passed, 0 failed, 71 skipped** (was 2650 / 69).
- NEW `Tests/Weapons/ShooterVariants.spec`, `Tests/Characters/WeaponModels.spec`; RPG tests in
  `Blaster.spec`; bot burst test in `BotWeaponServer.spec`; v2 -> v3 test in `Migrations.spec`.
- NEW `Tests/Weapons/Archetypes/Support/ArchetypeFixtures` (old TwinfinDualies / PopperBlaster
  definitions); `FakeClient.new` / `FakeServer.Runtime` accept a definition table.
- Skipped: the two bot dualies tests (bots equip by weapon id; no dualies weapon exists).
- Counts 7 -> 8 weapons and schema 2 -> 3 updated where specs pinned them.

## Icons (added later the same day)

- `UIController/UI/Icons`: new pictograms `Shotgun` (twin barrels + pump), `BurstRifle` (drum, scope,
  three rounds leaving the muzzle), `RPG` (tube, warhead, grips). `Icons.forWeapon` returns the
  weapon's own icon when it has one, else its archetype's.
- `UIController/Catalog`: `WeaponInfo.Icon` (WEAPONS entries `Icon = "Shotgun" | "BurstRifle" | "RPG"`).
- Menus used the archetype directly: `Menus/Screens/Locker` (`iconFor`) and `Menus/Screens/Home`
  (loadout card + `locker:SetIcon`) now call `Icons.forWeapon`.
- NEW `Tests/UI/WeaponIcons.spec`. Full suite: 2669 passed, 0 failed, 71 skipped.

## Ink Pistol (added later the same day)

- `WeaponConfig.InkPistol`: Shooter + `SemiAuto = true` (one shot per trigger press; a press made in
  the cooldown waits in the 0.16 s fire buffer), FireInterval 0.15, 40 dmg (3 hits), 1.4 ink,
  MoveSpeedFiring 21.6 (the fastest), Range 46, tight spread whose bloom recovers between paced
  clicks, special Ink Tempest, `Sound = "Pistol"` (cue `ShootPistol`).
- `ItemCatalog`: unlock level 1 = owned from the start (InventoryService grants it to existing
  profiles on load), SortOrder 2 (the others moved down one). Gun Game ladder: AK, Pistol, Roller, ...
- `ShooterRules.SemiAuto`; `Archetypes/Shooter` fires on `HasPendingPress()` and stops after one shot;
  `WeaponData` validates `SemiAuto` (not with `Burst`). The server only enforces FireInterval (it
  cannot see presses).
- Bots: `BotConfig.Weapons.SemiAutoClick = 0.21` s between trigger pulls (`BotWeapon.stepAuto`).
- Model `ReplicatedStorage.WeaponModels.InkPistol` (1.9 studs); icon `Pistol`; Catalog, LoadoutModel
  (stat bars + blurb), FeedbackMap fallbacks, Bot / Queue rosters.
- Specs: pistol tests in `ShooterVariants.spec` and `BotWeaponServer.spec`; counts 8 -> 9 weapons and
  the start-owned weapons (`{ "InkAK", "InkPistol" }`) updated. Full suite: 2673 passed, 0 failed,
  71 skipped. Playtest: a 1.5 s hold fired 1 shot, 3 clicks fired 3; the model shows in hand.

## Not done / follow-ups

- The Figma shop / loadout templates (`StarterGui.UI.WeaponShopScreen`, `LoadoutScreen`) are not wired.
- If Rojo / InkSync syncs over these scripts, re-run `rename_ids.lua` on the old sources and re-apply
  the hand edits above; `ReplicatedStorage.WeaponModels` is outside `Shared`, rebuild with
  `build_weapon_models.lua` if it is lost.
