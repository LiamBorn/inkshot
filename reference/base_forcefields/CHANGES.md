# Base forcefields (2026-10-11)

User request (verbatim): "Not sure but make forcefields for each base to actually do protect the players and also to
stop bullets always like if you shot to it it wont go through and so u cannot base camp and also not to get spawn
killed and other team members cannot go inside your base through it."

## What existed before

- **TestingMap** already had the walls from the screenshot: `ServerStorage.Maps.TestingMap.TeamForcefields.1` / `.2`,
  two `Forcefield` Parts per team (ForceField material, 0.75 x 32.9 x 62.8, two striped Beams), one in each base gate.
  They were **pure visuals**: `CanCollide = false`, `CanQuery = false`, no tags, and no script read them.
  TestingMap's bases are closed rooms (walls + roof); the two gates per base are the only openings.
- **Tidewater Plaza / Test Arena** had no fields at all (open spawn decks).
- **No spawn protection beyond 1.6 s**: `SpawnProtected` after each spawn, nothing positional.
  `SpawnService:GetSpawnBarriers / IsInEnemySpawnBarrier` exist (16.8-stud radius) but nothing enforces them
  (only bots' nav and the minimap read the radius).
- Every shot query on server and client goes through `Shared/Weapons/WorldQuery` (raycasts with `RespectCanCollide`),
  so the non-colliding field parts were invisible to shots, splash line of sight and muzzle checks.
- Movement is physics on a client-owned ball collider + raycast probes (`MovementEnvironment`); the server only
  samples (`MovementValidationService` / `MovementValidator`) and pulls back teleports.

## Design

One shared module, `ReplicatedStorage.Shared.Maps.BaseFields`, reads the map data and answers every question; one
config, `ReplicatedStorage.Shared.Config.BaseFieldConfig`, has a master switch and a switch per feature.

Map data (per map, the convention for new maps): `<map>.TeamForcefields.<TeamId>/`
- **panels** = block Parts tagged `BaseForcefield` (any untagged BasePart in a team folder also counts), non-colliding
  in the template. The visible walls.
- **zone** = an invisible block Part tagged `BaseZone` (named `BaseZone`): the protected inside of the base, from the
  panels' enemy-facing face to the back wall, floor to roof/top.
- team = part `TeamId` attribute, else the folder's `TeamId`, else the folder name.

Rules:
1. **Shots** (`WorldQuery.Cast`): a panel nearer than the world hit ends the cast there. So rounds, hitscans,
   chargers, bombs/grenades, rockets, Ink Tempest canisters/rain line of sight, Tidal Slam LOS, blaster/rocket splash
   LOS (`ServerKit`, `BombService`, `InkTempest`, `TidalSlam`, `Roller`), muzzle checks (server + client), and every
   client visual round / charger laser stop on the field, from both sides, for every team. The ShotVfx impact splat
   plays on the panel (that is the "small impact"; nothing extra was added).
2. **Damage** (`DamageModel` + `Adapter.IsSheltered` -> `BaseFields.sheltered`): a hit with an attacker of another team
   is blocked (like spawn protection: Blocked, "immune" feedback) when the victim stands in its own team's zone, or when
   the hit's source (round origin / blast centre) is inside the attacker's own zone and the victim is not.
3. **Entry**: client side, `BaseFieldController` puts an invisible colliding copy of every panel of another team in a
   client-only `Workspace.BaseFieldColliders` folder (own-team panels get none) -> walking, squid swimming, wall
   swimming and jumping are physically stopped, no rubber-band. The map parts themselves are never changed on the
   client: `SurfaceMapping` treats colliding map parts as paint solids and `TurfRaster` (minimap) draws them, so
   flipping the panels' CanCollide could have made the client's paint grid differ from the server's (a first version
   did flip it; replaced before handover). Server side (authoritative), `MovementValidator` fence: a free-moving combatant whose root is inside
   another team's zone is pulled back to its last recorded position outside (fenced positions never enter the
   history), reported as `Movement.BaseField` (Low, every 2 s, SecurityConfig class Noise) and distrusted while the
   pull-back is pending. Bots in a zone are moved back too. Admin-exempt combatants and scripted states (super jump
   flight, specials) are not fenced; a history point that is itself fenced (team change inside the old base) is never
   used as a target.
4. **Super Jump** (`SuperJumpModel` + `Adapter.IsFenced`): a teammate landing spot inside another team's zone falls
   back to the teammate's feet; if those are fenced too the jump is cancelled (`TargetFenced`).
5. **Bots**: `NavBuilder` passes the zones to `NavGrid` (`BaseZones`): nodes inside belong to that team, so the
   existing enemy-zone blocking in PathFinder keeps enemy bots out and they are no paint goals. `BotService`
   line of sight also fails through a panel (bots don't see / shoot targets behind it). Bot shots use WorldQuery.
6. **Paint (decision: blocked)**: `PaintService:Paint` clips a splat of another team so its rasterised reach never
   gets into a zone (radius x room/reach; dropped when tiny or the centre is inside). It clips the SPEC before
   quantising, so clients rasterise the identical record (no grid divergence). `PaintRenderer:PredictSplat` applies
   the same clip so the shooter never sees predicted ink inside an enemy base.
   Side effect: enemy splats right in front of an enemy field are smaller (the clip is conservative).
7. **FFA** (TeamId 0): nobody is fenced or sheltered, panels still stop shots.

## Edits (Studio, place WIP)

New scripts:
- `ReplicatedStorage.Shared.Config.BaseFieldConfig`
- `ReplicatedStorage.Shared.Maps.BaseFields`
- `ReplicatedStorage.Shared.Maps.MapValidator.BaseFieldRules` (Field.* rules)
- `StarterPlayer.StarterPlayerScripts.Client.Controllers.BaseFieldController` (local colliders; Studio DevBridge child:
  Invoke("State") -> Team, Panels, Zones, Colliders, InEnemyZone, ZoneTeam)
- `ServerStorage.DevTools.MapBuilders.BaseForcefields` (re-runnable installer: `Build.Run(mapId, { Replace = true })`)
- `ServerStorage.Tests.Maps.BaseFields.spec` (18 tests)

Edited scripts (small multi_edits, each marked `(2026-10-11, base forcefields)`):
- `Shared.Weapons.WorldQuery` — Cast checks panels (old loop renamed `castWorld`).
- `Shared.Types.Keys` — `MapFolders.TeamForcefields`, `Tags.BaseForcefield`, `Tags.BaseZone`.
- `Shared.Maps.MapConventions` — `Folders.TeamForcefields`, new `FeatureFolders` list.
- `Shared.Maps.MapValidator` (runs BaseFieldRules), `.Context` (role "Field"), `.StructureRules` (FeatureFolders known).
- `Shared.Config.SecurityConfig` — category `Movement.BaseField` = Noise.
- `Server.Services.DamageService.DamageModel` (optional env `IsSheltered`) and `.Adapter` (implements it, pcall'd).
- `Server.Services.MovementValidationService` (fence + bot pull-back) and `.MovementValidator` (`SetFence`, Observe's
  3rd result "BaseField").
- `Server.Services.SuperJumpService.SuperJumpModel` (`IsFenced`, reason `TargetFenced`) and `.Adapter`.
- `Server.Bots.NavGrid` (`BuildInput.BaseZones`), `Server.Bots.NavBuilder` (collects zones; signature counts them).
- `Server.Services.BotService` — `lineOfSight` checks panels.
- `Server.Services.PaintService` — `clipForFields` before quantising.
- `Client.Rendering.PaintRenderer` — `PredictSplat` clip.
- Not touched: WeaponController, CameraController, MatchHud, GameplayScreen, ProjectileRenderer, MovementController.

Map data (`ServerStorage.Maps`, built by `DevTools.MapBuilders.BaseForcefields`):
- TestingMap: the user's 4 panels got the tag `BaseForcefield` + `TeamId`; folders got `TeamId`; added `BaseZone`
  per team: team 1 x -606.24..-339.99, y 119.44..152.34, z 257.16..294.93; team 2 mirrored (z -177.74..-139.97).
  Backup of the original folder: `ServerStorage.DevTools.BaseFieldBackups.TestingMap_TeamForcefields_2026-10-11`.
- TidewaterPlaza: new `TeamForcefields.1/.2`, 5 panels per team (front, west, east, back above the 14.4 wall, top at
  y 34.8) around the spawn deck x -36..36, z -173.6..-140 (team 1), + BaseZone (y 7.8..34.8). Team 2 = Rotate180.
- TestArena: new `TeamForcefields.1/.2`, 5 panels per team around x -16..16, z -96..-68 (team 1), y 0..36 (the walls
  are 24; the top is 12 above them so nobody can stand on it), back panel y 24..36, + BaseZone (y -1..36).
- New panels copy the user's panel (material + beams, rescaled), attribute `BuiltBy = "BaseForcefields"`.

## Specs

- `Maps/BaseFields` 18/18: geometry, shelter + paint rules, WorldQuery with a live panel, the client colliders, the
  movement fence, NavGrid
  zones, Super Jump landing, DamageModel shelter hook, Field.* validator rules, and for every rotation map: both
  teams have panels + a zone holding their pads, and NO straight line from 50 random outside points (+ one above) to
  the pads / zone interior is clear of panels and solid geometry (with a control: the same lines without panels are
  clear somewhere, so the test can see a leak).
- Regression roots, run 1 (Maps, Damage, Movement, Bots, SuperJump, Paint, Weapons, Bombs, Specials, Grates, Squid,
  Security, Combat, Foundation, Core): 1332 passed, 1 failed, 37 skipped.
- Regression roots, run 2 (Maps, Paint, PaintVisual, AudioFX, Security, Foundation, Objectives, Rotation, Match, Modes,
  Movement, Damage, SuperJump, Bots, Weapons, Bombs, Specials, Squid, Grates): 2061 passed, 1 failed, 53 skipped.
- The one failure both times is pre-existing: `Maps/TidewaterPlaza > TestingMap validates without errors` (the user's
  own 23 geometry errors on TestingMap: z-fighting, a cylinder; unchanged count).

## Rollback

- Everything off: `BaseFieldConfig.Enabled = false` (or one feature: `Shots.Enabled`, `Damage.ShelterVictims` /
  `ShelterShooters`, `Movement.Enabled`, `SuperJump.Enabled`, `Paint.Enabled`, `Bots.NavZones` / `SightBlocked`,
  `Client.LocalCollision`).
- Map data: delete `TeamForcefields` from TidewaterPlaza and TestArena; on TestingMap delete the two `BaseZone`
  parts (or replace the folder with the backup clone in `DevTools.BaseFieldBackups`).
- Scripts: `before/` = the exact pre-change sources (StructureRules / SecurityConfig rebuilt by reversing the one
  edit each); `after/scripts_live/` = every changed or new script as it is in Studio now; `after/*.lua` = the new
  modules' sources.

## Live checks still owed (not run: no playtest of mine)

See the hand-off report; in short: DevBridge State on the client, walk / swim / jump into an enemy base, a forced
root teleport into an enemy zone (server pull-back + `Movement.BaseField`), shots / grenade / rocket at an enemy
field from outside and from inside your own base, paint at an enemy gate, 60 s of a 10 v 10 TestingMap bot round
(no bot inside an enemy zone), a Super Jump to a teammate standing at the enemy gate.
