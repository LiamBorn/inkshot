# FFA on Testing Map (2026-11-07)

User request: "Now make it so that when a player wants to play FFA the only map that'll pop up will be
'Testing Map' ... 1. Remove all safe zones 2. Make sure when a player spawns they'll have a 3 second force field so
they can't get spawn killed 3. When a player spawns in it'll make it so that there is multiple different spawn points
in and around the map, so it'll be random everytime & when they join for the first time".

User picks (same day): safe zones off **in FFA only** (TDM / CTF keep their bases), **firing ends** the force field,
the look is the **Roblox force field bubble**.

Studio-only edits in the WIP place (placeId 116196356143708). Untouched copies of every edited script (except the
three big ones, whose edits are listed below) are in `before/` with their (h*31+byte) mod 2^32 checksums. A Rojo /
InkSync sync could overwrite these Studio edits: re-apply from this file.

## What changed

### 1. FFA map = Testing Map only
- `ServerStorage.Maps.TidewaterPlaza` attribute `SupportedModes`: `*` -> `TurfWar,TeamDeathmatch,CaptureTheFlag,GunGame,Duel,Dummy`
  (quick play, the arcade vote and custom rooms all read it through MapService:SupportsMode).
  Why this one matters: quick play prefers "real" maps and Testing Map is `IsTestMap = true`, so while Tidewater
  hosted FFA, quick-play FFA never picked Testing Map.
- `ServerStorage.DevTools.MapBuilders.TidewaterPlaza` Metadata.SupportedModes: same string (a rebuild keeps it).
- `ReplicatedStorage.Shared.Config.RotationConfig` Maps: TidewaterPlaza Modes = TDM, CTF (FreeForAll removed), so the
  lobby rotation's FFA vote card is always on Testing Map.
- `ReplicatedStorage.Shared.Config.QueueConfig` Playlists.QuickFreeForAll.MapPool = `{ "TestingMap" }`. Gun Game
  (also a free-for-all playlist) is unchanged.
- Client `UIController.Menus.Screens.Room` MAP_MODES: TidewaterPlaza listed without FreeForAll (the custom-room STAGE
  button skips it for FFA).
- `ServerStorage.Maps.SpecArena` deleted: it was a leftover from an aborted test run (SpecHolds = 1; it only exists
  during a TestRunner run). With Tidewater out, it would have become an FFA map candidate (IsTestMap, `*`).

### 2. No safe zones in FFA
- `ServerScriptService.Server.Modes.FreeForAllMode`: `MapRules = { RemoveFolders = { "TeamForcefields" } }`.
- `ServerScriptService.Server.Services.MatchService.MatchMachine` (big file, one edit right after
  `local map = env.LoadMap(match.MapId)` / `match.Map = map`): destroys the mode's MapRules.RemoveFolders from the
  loaded map before `env.PrepareMap(map)`. BaseFields re-reads the active map every 2 s (RescanInterval), long before
  Playing. The map in ServerStorage keeps its TeamForcefields, so TDM / CTF on Testing Map still have their bases.
- `ReplicatedStorage.Shared.Types.Match`: new `MapRules` type + `ModeDefinition.MapRules?`.
- `ServerScriptService.Server.Services.ModeService.ModeValidator`: checks the optional MapRules.

### 3. 3 s spawn force field that firing ends
- FreeForAllMode RespawnRules: `SpawnProtection = 3` (was PlayerConfig.Respawn.SpawnProtection 1.6),
  `ProtectionEndsOnAttack = true`. Every spawn gets it, the first deploy too (RespawnModel's normal spawn flow).
- New `ServerScriptService.Server.Services.RespawnService.AttackBreak` (pure; hooks + signals passed in): an accepted
  shot (WeaponService.ShotResolved), a quick-melee swing (new WeaponService.MeleeSwung), a thrown bomb
  (BombService.BombEvent Kind "Thrown") or a special (SpecialService.Activated) removes the attacker's SpawnProtected
  modifier when the running mode's RespawnRules.ProtectionEndsOnAttack is true. Other modes keep their full 1.6 s.
- `RespawnService`: requires AttackBreak; Start wires it (the attack services are required inside Start: SpecialService
  requires RespawnService); Stop disconnects.
- `WeaponService` (big file, two edits): `MeleeSwung = Signal.new()` after ShotRejected; the melee deps' `Publish`
  fires `WeaponService.MeleeSwung:Fire(combatantId)` after `endInspect`.
- Match types: `RespawnRules.ProtectionEndsOnAttack: boolean?`; ModeValidator checks it.
- The look: `ReplicatedStorage.Shared.Config.CharacterVisualConfig` Spawn.ForceField = { Enabled = true,
  Modes = { FreeForAll = true }, Color = (120, 200, 255), BubbleSize = 7.5, BubbleLift = 0, ArmCoat = 1.08 }.
  A Roblox `ForceField` INSTANCE draws nothing on the puppets or the first-person rig (they are not Humanoid
  characters; tested live, `captures/forcefield_instance_vs_material_test.jpg`: plain part / part with a ForceField
  instance / part with ForceField material), so the bubble is built from the ForceField MATERIAL:
  - `CharacterVisualController` (big file): module constants FORCE_FIELD / _COLOR / _SIZE / _LIFT + `forceFieldMode()`;
    `applySpawnProtection`: while SpawnProtected in a ForceField mode it sets `entry.Shielded`, passes `false` to the
    animator's SetSpawnProtected (no white flash), and gives OTHER combatants a Ball part "SpawnShield" (ForceField
    material, anchored, no collision / query / touch) in the puppet model; the per-frame puppet loop (after
    `puppet:Step`) moves it to the gameplay root (+ BubbleLift) and drops it if the puppet turned local; onUnbind
    destroys it before the puppet goes back to the pool; onCameraRendered calls
    `fpsView:SetShield(entry.Shielded == true, FORCE_FIELD_COLOR, FORCE_FIELD.ArmCoat)` after `fpsView:Step` and
    `fpsView:SetShield(false)` before `fpsView:Hide()`. Entry type: `Shielded: boolean?`, `Shield: BasePart?`.
  - `FpsViewModel.SetShield(on, color?, coat?)`: your own protection in first person: a ForceField-material copy of
    each visible part of the shown arms rig (children dropped, so no joints are copied), `coat` x its size, welded to
    it; rebuilt on a rig swap, removed when off. `_shield = { Rig, Parts }`. Destroy() calls SetShield(false).
  - Rollback of the look only: CharacterVisualConfig Spawn.ForceField.Enabled = false (the flash everywhere again).

### 4. Random spawn points
- `PlayerConfig.Respawn.RandomSpawn = { Folder = "FreeForAll", AvoidRadius = 30, AvoidRepeat = true }`.
- `SpawnModel`: SpawnRules.Strategy `"Random"`. A free-for-all combatant (TeamId 0) spawns on a random point of
  `<map>.Spawns.FreeForAll` (untagged BaseParts; top face + DropHeight, facing the part's LookVector). Points with a
  living enemy within 30 studs are skipped, and so is the point it used last while another is free; if every point
  has an enemy close, the point farthest from its nearest enemy. Team combatants or maps without points: the same pick
  among the pads. New `SpawnModel.readPoints(map)`, `:GetSpawnPoints()`, `Environment.Random?` (specs).
- FreeForAllMode SpawnRules = `{ Strategy = "Random", DropHeight = 3 }` (was FarthestFromEnemies, 18-stud drop).
- Match types / ModeValidator accept "Random".
- `ServerStorage.Maps.TestingMap.Spawns.FreeForAll`: 24 invisible points `Point_01..24` (4 x 1 x 4, Anchored,
  CanCollide / CanQuery / CanTouch false, Transparency 1, not tagged SpawnPoint so nothing else treats them as pads),
  facing the map centre. Chosen by scanning a copy of the map: flat floor with 10 studs of headroom and a clear
  4.5 x 6 x 4.5 box, away from the 6 jump pads, inside an open area (all 8 neighbouring 8-stud cells are floor at the
  same height), then farthest-point sampling. 14 on the ground floor (y 119.4), 4 on the bases' second floors (137.4),
  3 on the centre deck around the tower (149.4), 2 on the side jump-pad platforms (146.4), 1 on a low side ledge
  (122.4). Base rooftops (155), the high bridges (164-167) and the tower top were left out. Points are >= 43.8 studs
  apart. Move or add points in Studio: any untagged part in that folder counts.

## Tests
- New `ServerStorage.Tests.Modes.FreeForAll.FfaTestingMap.spec` (13): Random strategy, AttackBreak, FFA rules +
  validator, the force-field config, the first-person coat on a stand-in rig, the FFA map pool, Testing Map's points.
- Updated to the new contract: `Modes/FreeForAll/FreeForAllRules.spec` (RespawnRules / SpawnRules / MapRules),
  `Match/ModeValidation.spec` (the "unknown strategy" fixture was "Random"; now "Teleporter"),
  `Social/Structure.spec` (QuickFreeForAll.MapPool = { TestingMap }), `UIKit/Contracts.spec` (FreeForAll on
  TestingMap only).
- Full suite after the server changes: 7776 passed, 13 failed, 94 skipped; the 4 failures this change caused are the
  4 specs above (fixed and re-run green: Match/ModeValidation 85, Social/Structure 9, UIKit/Contracts 12,
  Rotation 152, Modes/FreeForAll 25). The other 9 were not this change: `Maps/TidewaterPlaza` "TestingMap validates
  without errors" (the known failure: 23 Geometry.SharedSidePlane errors in TestingMap's own parts, the same 23 with or
  without the new points), UI tween specs (LobbyDrips, LobbySpawnShine x2, UiFx x2, UiFxOoze, HudScreens CombatText
  Pop x2: the Mac's screen was locked, so Studio was not drawing and tweens did not advance) and
  `Data/ItemRarity` (the live HUD's WeaponName gradient colours; HUD work by another session).
- After the look rework: Modes/FreeForAll 25, Characters 204, InputCamera 223, Avatars 63, all green.

## Live checks (Studio playtest, 2026-11-07)
- Forced an FFA round on the lobby rotation (temp server Script: RotationService:SetNextRound("TestingMap",
  "FreeForAll") + StartNextRound; `pt_probe.lua`): MapId TestingMap, ModeId FreeForAll, `Workspace.ActiveMap` without
  TeamForcefields, 24 points in place.
- 8 bots spawned on 8 different points (0.0 studs from the point, feet 3 studs above it), each SpawnProtected 3.01 s.
- The player's first deploy (RotationService DevBridge Deploy) landed on point 10 (side platform) with protection.
- Firing ends it: protection set to 15 s on the player, one real click with the Ink Sniper 8.2 s in: protection gone
  0.002 s after the shot (ShotResolved).
- The look: `captures/live_forcefield_bubble.jpg` (a bot in its blue ForceField-material ball, the first-person arm
  coated). The first try with ForceField instances showed nothing (see above).
- The playtests wrote to the Studio test profile only (DataStore InkwaveProfiles_Studio).

## Rollback
- Map choice: TidewaterPlaza SupportedModes back to `*`, RotationConfig Tidewater Modes + "FreeForAll",
  QuickFreeForAll MapPool = nil.
- Safe zones in FFA: remove FreeForAllMode.MapRules (MatchMachine then removes nothing).
- Force field: FreeForAllMode SpawnProtection = PlayerConfig.Respawn.SpawnProtection, ProtectionEndsOnAttack = nil;
  look via CharacterVisualConfig Spawn.ForceField.Enabled = false.
- Spawns: FreeForAllMode SpawnRules = { Strategy = "FarthestFromEnemies", DropHeight = PlayerConfig.Respawn.DropHeight }.
