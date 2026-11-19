# New map plan: what a map needs for gameplay

Written 2026-10-08 from a read-only survey of the WIP place: MapConventions, MapInfo, MapValidator and its 7 rule
modules, MapReachability, SurfaceMapping, MapService/MapManager, Rotation, Spawn, Respawn, Objective, Bots and
NavBuilder, MapController, TurfRaster and the UIController menus. The design numbers come from INKWAVE @ 53b9aa3
(docs/inkwave-review/03-ink-stages-nav.md), converted at **4 studs per metre** (MapConventions.World).

Nothing was changed in the place.

---

## 1. How a map gets into the game

- **No registry.** MapManager lists every Model in `ServerStorage.Maps`. The model name is the MapId and must match
  `^%a[%w_]*$`, e.g. `KelplineTerminal`.
- **Loading:** `LoadMap` clones the model into `Workspace.ActiveMap` **at its authored position** (it is never
  moved). It sets streaming to Persistent and stamps `CanonicalFrame` on every part. The template must be Archivable.
- **No checks at load.** The validator only runs from MapCheck, the builders and the specs, so a broken map still
  loads. MapCheck has to pass before a map ships.
- **After load:** TurfGridService registers the paint grid, SpawnService reads the pads, and ObjectiveService places
  the CTF flags (CTF only).
- **Nothing is per map beyond the model.** There is no lighting, music, thumbnail, minimap image, intro camera or
  stage-map camera data. All of it is either generated from the geometry or global.

## 2. Gameplay layout brief

Every INKWAVE stage follows the same shape. Copy it unless there's a reason not to.

| Thing | INKWAVE value | In studs |
|---|---|---|
| Arena footprint | 48–50 × 88–96 m | ~192–200 × 352–384 (Tidewater: 200 × 352) |
| Main floor top | y = 0 | **y = 0** (required: anything not touching y ≈ 0 is "Floating") |
| Live turf (scoreable) | 3,200–4,800 m² | 51k–77k cells |
| All paint cells incl. walls | 125k–172k | budget 300k |
| Spawn deck | raised 2.2–3.2 m, two side ramps, parapets | +8.8–12.8, ramps ≤ 24° |
| Spawn pad | 2.2 m disc | 17.6 × 0.4 × 17.6 Part |
| Spawn barrier | radius 4.2 m | radius 16.8 → pads **> 33.6 apart** |
| Back wall behind each base | 3.6–4.8 m | 14–19 |
| Centre piece (tower/gantry) | 2.8 m high, ramp up | ~11, WedgePart ramp |
| Kid cover (crates) | 1.4 m | 5.6 |
| Sight-blocking walls | 2.4–3 m | 10–12 |
| Sea rails along the edges | 1.05 m | 4.2 |

**Teams:** Team 1 (Alpha) at **−Z**, Team 2 (Bravo) at **+Z**. The stage map snaps "own base at the bottom" to an
axis, so keep the bases on the Z axis.

**Symmetry:** both halves must be identical under a **180° turn about the vertical axis through the MapBounds
centre**. This covers shapes, CanCollide, painted faces and the Scoreable / WallSwimmable flags. Author one half and
mirror it in the builder, never by hand.

**Routes:** three lanes (left flank, mid, right flank). Give each side:
- one raised platform reachable by a ramp;
- swimmable walls (inkable vertical faces) as squid shortcuts;
- optional grate catwalks: kids walk on them, squids, ink and shots pass through.

**Movement limits:**

| Move | Limit (studs) |
|---|---|
| Walk step | ≤ 2 |
| Jump up | ≤ 5 straight ahead |
| Kid headroom | > 5.6 |
| Body radius | ≈ 1.5 |
| Ramp angle | ≤ 24° |

- Anything taller than the jump limit needs a ramp, or a swimmable wall to climb.
- Ramps between 24° and 60° are errors, except on test maps, where 24°–47° is only a warning.

**Hazards:**
- The sea kills below **y = −5.8** when there's no solid within 512 studs below.
- Walkable floors must stay above that line.
- Water notches at the sides make good risk spots, as in Tidewater.
- No invisible walls: bound the arena with high back walls and the sea.

## 3. Required model structure

```
ServerStorage.Maps.<MapId>  (Model, Archivable)
  attributes: DisplayName (string), SupportedModes ("*" or "TurfWar, TeamDeathmatch"), MaxPlayers (2–32),
              IsTestMap (bool; leaving it out = strict production rules)
  Geometry/    collidable, anchored level pieces. Each tagged PaintSurface OR NoPaint
  Spawns/      one pad per team, tag SpawnPoint, attribute TeamId 1 / 2
  Volumes/     KillVolume part(s) + exactly one MapBounds part
  Objectives/  (optional) ObjectiveMarker parts for CTF
  BotNodes/    (optional) BotNode hints
  Decor/       (optional) visuals only: CanCollide = false, CanQuery = false, anchored
```

### Geometry (paint and collision)

- **Paintable shapes:** only `Part` Block and **`WedgePart`**.
  - The validator also accepts `Part` with Shape = Wedge, but the ink renderer returns no texture for it
    (AtlasLayout.textureAxes line 136), so those ramps paint on the server but show no ink. **Use WedgeParts.**
  - Meshes, unions and cylinders can't be painted. Use them as Decor over invisible block colliders, or tag them
    NoPaint.
- **Optional attributes:**
  - `Paintable`, `Scoreable` (default: faces with normal Y > 0.7 count for Turf War) and `WallSwimmable` (default:
    vertical faces).
  - `PaintFaces = "Top,Front"` limits which faces get paint. It is case-sensitive in the validator.
- **No z-fighting:** overlapping blocks' tops must differ by ≥ 0.32 studs, and no two overlapping pieces may share a
  vertical side plane.
- **Buried faces:** faces fully inside other solids are dropped, so stacking is fine.
- **Budgets:**
  - ≤ 2,500 parts, ≤ 900 paint faces, ≤ 300k paint cells.
  - Ink texture density drops on big maps (1024² pages; 4/2/1 pages at High/Medium/Low quality).
  - The minimap needs MapBounds ≤ 1024 studs in X and Z.

### Spawns

| Requirement | Severity |
|---|---|
| Level pad (UpVector.Y ≥ 0.9999) | error |
| Pad ≥ 0.25 thick | warning |
| Pad tagged NoPaint | warning |
| Pad bottom within **0.06** of the deck top (walkable, normal Y ≥ 0.68) | error |
| Nothing solid 0.5–5.8 studs above the pad (centre + 4.4-stud cross) | error |
| Nothing solid 5.8–23.8 above (Super Jump drop path) | warning |
| Pad LookVector within 60° of the map centre (players spawn on a 4.4-stud ring facing it) | warning |
| Not inside a KillVolume or outside the bounds | error |
| Pads of different teams > 33.6 studs apart | error |
| Pad fully supported (corner checks at ±0.45) | warning |

- Super Jump "to base" lands on the team pad.
- Spawn protection is 1.6 s and global.

### Volumes

- **KillVolume:**
  - a block with CanCollide = false (error if true), CanQuery = false and Transparency = 1;
  - must cover the whole map footprint plus an 8-stud margin (checked every 32 studs);
  - must never overlap a walkable face. Tidewater's sea volume spans y −70..−6.
- **MapBounds:**
  - one axis-aligned block, also non-colliding and invisible;
  - every Geometry vertex must fit inside its XZ rectangle;
  - its centre is the symmetry centre, so centre it on the origin.
- **Decor size matters:** the lobby avatar pedestal sits 26 studs past the −Z edge of `ActiveMap:GetBoundingBox()`,
  which includes Decor. A huge sea plane pushes the pedestal far away.

## 4. Mode support

| Mode | Needs |
|---|---|
| Turf War | Scoreable PaintSurface floors (≥ 1 cell, or it's an error). Symmetry keeps the turf fair |
| Team Deathmatch, Duel | A pad for TeamId 1 and 2 (MapSupport.CanHost) |
| Capture the Flag | One `ObjectiveMarker` per team: `ObjectiveKind = "FlagBase"`, `TeamId`, unique `ObjectiveId`, inside the bounds. Tidewater's are at (±70, 5.7, ∓104). Without one, the flag sits 22 studs in front of the pad |
| Free for All, Gun Game | ≥ 1 pad. With only the two team pads, every FFA spawn is at one of the two bases (FarthestFromEnemies). Extra `TeamId = 0` pads would spread them; see §8 |

`SupportedModes = "*"` is fine once both pads exist. Quick-play matchmaking skips `IsTestMap` maps.

## 5. Bots

- **Nothing to bake.** NavBuilder builds a NavGrid at runtime from:
  - every collidable part and MapBounds;
  - the pads (enemy spawn zones are blocked);
  - the KillVolumes (no nodes there);
  - the swimmable walls.
- The grid is cached per MapId and prebuilt only for maps listed in `RotationConfig.Maps`.
- **BotNodes are optional paint-goal hints.** Bots pick one 25 % of the time. Each node needs:
  - the `BotNode` tag and a TeamId;
  - non-colliding and invisible;
  - ≤ 6 studs above walkable ground.

  `BotNodeKind` is read by nothing. Tidewater has 32 nodes in mirrored pairs at lane feet, platform tops and corners.
- MapReachability, run in the validator, warns about walkable pieces no one can reach from a pad. Treat those
  warnings as layout bugs.

## 6. Code registration (the only hard-coded lists)

1. `ReplicatedStorage.Shared.Config.RotationConfig`, `Maps` list (~line 56): needed for bot rounds, map voting and
   the bot nav prebuild.
2. `Client…UIController.Catalog`, `MAPS` (~line 113): the display name on the stage map, pause screen, GET READY wipe,
   profile history and rooms. It ignores the map's DisplayName attribute.
3. `Client…UIController.Menus.Screens.Room`, `local MAPS = {…}` (~line 27): the private-room stage picker.
4. `ServerStorage.Tests.Maps["TidewaterPlaza.spec"]` (~line 175): add the id to the list it validates, so the suite
   keeps the map valid.
5. Only if the map replaces TestArena: `MatchConfig.LobbyMapId` and the AutoRotation fallback, and `QueueConfig`
   `FallbackMapId` / `Custom.Defaults.MapId`.

(script_grep line numbers run 8–31 lines low, so search for the table name rather than trusting the number.)

## 7. Build plan

**Route:** a MapKit builder module `ServerStorage.DevTools.MapBuilders.<MapId>`, copied from the TidewaterPlaza
builder.
- It holds the stage data in metres (single pieces plus Alpha's half; the mirror is automatic).
- `buildGeometry` tags PaintSurface and PaintFaces.
- `addSpawnPad` / `addKillVolume` / `addMapBounds` / `addBotNode` / `addObjectiveMarker` / `buildDecor` add the rest.
- `Build()` validates and refuses to install on errors.

This keeps symmetry and the tagging exact. Art meshes (Blender FBX, as in blender/) only go in Decor, over block
colliders.

| Step | Work | Done when |
|---|---|---|
| 1. Blockout | Builder with the layout from §2: floor, bases, lanes, mid, cover. `IsTestMap = true` while iterating | `MapCheck.Run("<MapId>")` reports 0 errors, no Unreachable warnings, turf 51k–77k cells |
| 2. Gameplay pass | Register it (§6 items 1–3) and play bot rounds on it | Both teams spawn and face mid. Bots reach mid and flanks. Every floor takes ink and the judging % adds up. Sea death and Super Jump to base work. Minimap and stage map draw. CTF flags sit on solid ground |
| 3. Tuning | Sightlines, cover heights, flank timing, ink balance from playtests | No spawn-camping sightlines into the deck; both teams reach mid at the same time (symmetry should guarantee it) |
| 4. Art pass | Decor meshes, textures, props (non-colliding), sea plane sized sensibly | MapCheck still clean, part and paint budgets met, phone FPS fine |
| 5. Ship | `IsTestMap = false` (strict: ramps over 24° become errors), spec list (§6.4), full suite | Full suite green; map shows in voting and quick play |

**Check command (Edit mode):**
`local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); return F.new():Require(game.ServerStorage.DevTools.MapBuilders.MapCheck).Run("<MapId>")`

Use `MapPreview.Show(id)` / `Clear()` for screenshots.

## 8. Gaps found during the survey (they affect every map)

1. **The spawn barrier isn't enforced.** Nothing calls `SpawnService:GetSpawnBarriers` / `IsInEnemySpawnBarrier`, so
   enemy players can walk onto your pad. Only bots and the minimap use the radius. INKWAVE pushes intruders out.
2. **Two sources for map names.** The UI Catalog ignores the `DisplayName` attribute, while voting uses it.
3. **No per-map look.** `TimeOfDay` (Day/Dusk) is a match setting nothing applies. There's no per-map Lighting or
   sky, and the vote cards have no thumbnail. A themed map needs a small per-map environment hook if it should look
   different.
4. **FFA spawns** only use the two team pads unless TeamId 0 pads are added. Check how the barrier-overlap and
   symmetry rules treat TeamId 0 pads before relying on them.
5. **No validation at load.** A map that fails MapCheck still loads in a live server.

## 9. Decisions for the user

- Theme and name (MapId + DisplayName).
- Size and MaxPlayers (budgets are tuned for 4v4 on phones).
- Modes: `"*"` or a list.
- Build route: MapKit builder (recommended) or hand-built in Studio.
- Whether to fix gaps 1–4 alongside the map.
