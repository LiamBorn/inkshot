# Top 3 announce spots — t3-spots record (2026-10-21)

Session t3-spots of the Top 3 build (`../CONTRACT.md` "Spots", `../../PLAN.md` §9 M1, M3-M5, M7; every ★ pick
chosen by the user). Built in WIP (116196356143708). Nothing here plays on its own: t3-server picks a spot name
(`Showcase.Spot`) and t3-stage stands the three on it; the show switches to Top 3 when the lead sets
`MatchEndConfig.LineupStyle = "Top3"`.

## What is in WIP now

- **`ReplicatedStorage.Shared.Maps.Top3Spots`** (NEW): the contract's API (`FOLDER`, `SUB`, `list`, `find`, `axes`,
  `toWorld`, `camera`, `stand`, `check`) + a frozen `Limits` table (check's numbers). Pure, requires only
  MatchEndConfig / Keys / MapConventions / MapQuery.
- **21 spots** in `ServerStorage.Maps.<Map>.Showcase.Top3` (table below): TidewaterPlaza 9, TestingMap 4,
  Starter1v1-4v4 2 each. Every one passes `check` for 3, 2 and 1 players with SecondSide Right and Left.
- **MapConventions** knows `Showcase` (a FeatureFolder: known, not created by MapKit.newMap) and
  **MapValidator.StructureRules** treats parts under it as markers (no StrayPart / MisplacedPart); a Showcase part that
  collides, is queried or touched gets the new Warning `Structure.ShowcaseMarker`. The strict Starter maps stay at 0
  warnings (Tests/Maps/StarterArenas builders case, full validator).
- **`ServerStorage.DevTools.MapBuilders.Top3Spots`** (NEW, DevTools only): the spot plans + `Install` / `Run`, and
  **`MapBuilders.StarterArena.Create`** now installs AlphaDeck / BravoDeck, so a rebuilt arena keeps its spots (the
  lead's suggestion, 2026-10-21) and StarterArenas.spec's "installed copy = builder" fingerprint still holds.
- **`Tests.MatchEnd.Top3Spots.spec`** (NEW, 31 cases).

## Code (checksum = (h*31+byte) % 2^32)

| Script | Before | After | What |
|---|---|---|---|
| `ReplicatedStorage.Shared.Maps.Top3Spots` | new | **23589 / 3264697950** | pushed v1 21946 / 777627951 → v2 22357 / 4090131166 (the drop-in check covers a body's width, BodyRadius 1.2) → v3 (a repeated name counts once, lowest position kept; check flags it — t3-server's suggestion via the lead) |
| `Shared.Maps.MapConventions` | 5009 / 2068213598 | **5365 / 3079678231** | `Folders.Showcase = "Showcase"`, `FeatureFolders = { "TeamForcefields", "Showcase" }` |
| `Shared.Maps.MapValidator.StructureRules` | 3811 / 3742281784 | **4471 / 3598628257** | Showcase parts are markers; `Structure.ShowcaseMarker` Warning |
| `ServerStorage.DevTools.MapBuilders.Top3Spots` | new | **9190 / 2741664127** | `Plans` (TidewaterPlaza: Alpha four + Tower, Bravo = the 180° turn; TestingMap four), `PadMaps`, `padPlan(model)`, `planFor(model)`, `Ids()`, `Install(model, plan?)` (replaces only its own `BuiltBy = "Top3Spots"` parts; a hand-made part of the same name wins), `Run(mapId?)` (ServerStorage.Maps, one ChangeHistory recording) |
| `ServerStorage.DevTools.MapBuilders.StarterArena` | 19099 / 148195144 | **19353 / 2609889815** | `local Top3SpotsBuilder = require(script.Parent.Top3Spots)`; `Create` calls `Top3SpotsBuilder.Install(model, Top3SpotsBuilder.padPlan(model))`; doc line |
| `ServerStorage.Tests.MatchEnd.Top3Spots.spec` | new | **20556 / 1916698181** | 31 cases (below) |

Copies: `before/` (pre-change + pulled references), `code/` = `after/` (what is live), `pull/` (the pulls),
`push_*.json` / `push_*.lua` (the checksum-guarded pushes). Unchanged and only read: MapQuery, MapValidator,
Context, VolumeRules, GeometryRules, MatchEndConfig (7112 / 3383386535), Keys, MatchEndShow, Lineup, the Maps specs.

## Top3Spots API (as CONTRACT "Spots")

- `list(map?) -> { Spot }` — enabled spots (`Enabled ~= false`, `Weight` > 0) sorted by Name. `Spot = { Name, CFrame,
  Weight, Fov? }`; CFrame = the upright frame at the part (feet) facing its flattened LookVector; Weight: a number > 0
  (missing / non-number / NaN / inf → 1); Fov: 1..120 else nil. A repeated name counts once (lowest X, Y, Z).
- `find(map?, name?) -> Spot?` — enabled only (nil → the stage's fallback).
- `axes(cf) -> (F, right)` with `right = Vector3.yAxis:Cross(F)`; `toWorld(cf, x, y, z)`; `camera(cf, cfg?)` = end
  pose at spot-space (Side, Height, Back) looking along −F, Pitch down (cfg keys fall back one by one to
  `MatchEndConfig.Top3.Camera`, then the shipped numbers); `stand(cf, count, side?)` = `Top3.Formation[count]` (1..3,
  more → 3) on the spot plane, X mirrored when SecondSide is "Left".
- `check(map, spot, count?, params?) -> { Ok, Issues, Notes, Camera, Stand, Feet }` — spot = Spot / part / name
  (finds disabled parts too) / CFrame; rays in `params.World` or the WorldRoot holding the map (a ServerStorage map:
  check a copy in a WorldModel parented in the DataModel; a nil-parented WorldModel sees nothing). **Issues:** no floor
  (normal y ≥ 0.7) within ±1.5 of the spot's height under a stand point (ray 3 up → 6 down); anything (geometry, or a
  visible non-query part such as decor or a base forcefield) between the end camera and a head (feet + 5) or chest
  (+2.6), stopping 0.25 short; no room at the camera (each chest → camera + 0.75, catches a camera inside geometry);
  something solid over a stand point or within 1.2 of it up to FallHeight 34 (the drop-in); a stand point outside the
  MapBounds box or the camera outside its footprint; a spot part that is not Anchored / non-colliding / non-query /
  non-touch / Transparency 1; a name used by two parts. **Notes:** the push-in's start pose (the mock-up's spotCamera:
  Back + StartBack and Side turned StartOrbit° round +Y, Height + StartUp, Pitch + StartPitch) behind or seeing the
  three through something, or outside the footprint.

## The spots

Each is a Part 2 × 0.2 × 3 (longer along its facing), orange, CastShadow off, Anchored, CanCollide / CanQuery /
CanTouch false, Transparency 1, centre = the 1st's feet on the floor; attributes `Weight 1`, `Enabled true`,
`BuiltBy "Top3Spots"`. "Check" = variants passed of 6 (3 / 2 / 1 players × SecondSide Right / Left).

| Map | Spot | 1st's feet (x, y, z) | Faces (LookVector x, z; Orientation Y) | End camera | Check | Notes |
|---|---|---|---|---|---|---|
| TidewaterPlaza | AlphaStage | 0, 9.2, −161 | 0, 1 (+Z; 180) | −0.21, 16.4, −144.12 | 6/6 | push-in start behind Forcefield_Front |
| | AlphaKraken | −56, 0, −120 | 1, 0 (+X; −90) | −39.12, 7.2, −119.79 | 6/6 | — |
| | AlphaKiosk | 61.5, 0, −146.5 | −1, 0 (−X; 90) | 44.62, 7.2, −146.71 | 6/6 | push-in start behind Forcefield_East |
| | AlphaPalm | 25.1, 0, −57.1 | −0.866, 0.5 (120) | 10.38, 7.2, −48.84 | 6/6 | — |
| | Tower | 0, 11.2, −10.3 | 0, −1 (−Z; 0) | 0.21, 18.4, −27.18 | 6/6 | — |
| | BravoStage | 0, 9.2, 161 | 0, −1 (−Z; 0) | 0.21, 16.4, 144.12 | 6/6 | push-in start behind Forcefield_Front (team 2) |
| | BravoKraken | 56, 0, 120 | −1, 0 (−X; 90) | 39.12, 7.2, 119.79 | 6/6 | — |
| | BravoKiosk | −61.5, 0, 146.5 | 1, 0 (+X; −90) | −44.62, 7.2, 146.71 | 6/6 | push-in start behind Forcefield_East (team 2) |
| | BravoPalm | −25.1, 0, 57.1 | 0.866, −0.5 (−60) | −10.38, 7.2, 48.84 | 6/6 | — |
| TestingMap | CentreNorth | −473.12, 149.353, 20 | 0, −1 (0) | −472.91, 156.55, 3.12 | 6/6 | — |
| | CentreSouth | −473.12, 149.353, 97.2 | 0, 1 (180) | −473.33, 156.55, 114.08 | 6/6 | — |
| | NorthYard | −473.12, 119.437, −10 | 0, −1 (0) | −472.91, 126.64, −26.88 | 6/6 | — |
| | SouthYard | −473.12, 119.437, 127.2 | 0, 1 (180) | −473.33, 126.64, 144.08 | 6/6 | — |
| Starter1v1 | AlphaDeck / BravoDeck | 0, 4.4, ∓52 | 0, ±1 | ∓0.21, 11.6, ∓35.12 | 6/6 each | — |
| Starter2v2 | AlphaDeck / BravoDeck | 0, 4.4, ∓68 | 0, ±1 | ∓0.21, 11.6, ∓51.12 | 6/6 each | — |
| Starter3v3 | AlphaDeck / BravoDeck | 0, 4.4, ∓84 | 0, ±1 | ∓0.21, 11.6, ∓67.12 | 6/6 each | — |
| Starter4v4 | AlphaDeck / BravoDeck | 0, 4.4, ∓100 | 0, ±1 | ∓0.21, 11.6, ∓83.12 | 6/6 each | — |

(`dump/spot_table.txt` is the raw output; `check_spots.lua` (2220 / 1288382576) re-runs it on every map.)

How each was placed on WIP's own geometry (`dump/<Map>.txt` = every part; the mock-up's numbers are the Blender
export's, 7/8 of WIP's):
- **AlphaStage** — on the Alpha pad (top 9.2), 4.2 behind its centre; the 2nd / 3rd on the deck (8.8) 6.4 in front
  of the back wall (face z −173.6, top 14.4). The end camera (z −144.1) stays 3.4 inside the base's Forcefield_Front
  (z −140.4): from the mock-up's spot (WIP z −152) the camera would sit outside and see the three through the field.
- **AlphaKraken** — facing +X with the containers behind; the back row (x −62.24) is 2.6 east of the stacked
  container's overhang (x −88.8…−64.8, y 10…20). At x −62 the 2-player "Left" 2nd stood under it (check caught it).
- **AlphaKiosk** — facing −X, the back row 2.3 in front of the kiosk (x 70…88, z −160…−140); the 1st 1.9 north of
  the deck's east ramp, so all three stand on the harbour deck (y 0).
- **AlphaPalm** — the mock-up's spot ×8/7 (yaw −60) fits as is: planter + palm behind the 1st, the 2nd north of the
  planter, the 3rd west of it.
- **Tower** — the tower top facing Alpha's side, the 2nd / 3rd either side of the TowerCap; the whole Bravo half behind.
- **Bravo four** — the 180° turn of the Alpha four (the map is point-symmetric).
- **TestingMap** — centre x −473.12, mirror plane z 58.6 (`dump/TestingMap_height.csv` = a 2-stud height map): the
  centre platform's top (149.353) with its tower behind, and the yards (119.437) in front of the platform's walls,
  where the JumpBoost pads sit between the 2nd and the 3rd, behind the 1st (the first try at z −5 put the 1st on a pad).
  Its lanes failed (camera against the walls). The map's 23 MapCheck errors are untouched.
- **Starter arenas** — on each team's pad top facing the pad's front (the other team), end wall behind; the formation
  (≈ 20.2 wide) fits every deck (24…40 wide, 20 deep). No middle spot: the mid platform (16…28) is narrower than the
  formation and the middle is cluttered (ramp, low wall, box).

## Specs

`Tests.MatchEnd.Top3Spots.spec` — spot space (axes incl. a tilted / straight-down part, toWorld, camera pose incl.
custom / partial tables, stand for 3 / 2 / 1 with both sides and the facing), list / find (order, Enabled, Weight 0,
Fov range, non-parts, the upright frame, a repeated name), check on a fixture in a WorldModel (open floor via every
spot form and RaycastParams, wall, visible decor vs invisible, no floor / a step, a roof (and 2 players clear of it),
camera inside a crate, camera outside MapBounds, a solid spot part, a push-in note, no WorldRoot / missing spot / nil
map), the validator (Showcase spot = no warnings on MapFixtures.valid(); a colliding one = ShowcaseMarker, no
MisplacedPart / UnknownChild), and per planned map: its spot names, the part format + unique names + attributes,
StructureRules quiet for the Showcase folder, and every spot × 3 / 2 / 1 × Right / Left passing check on a copy.

| Run | Result |
|---|---|
| `MatchEnd/Top3Spots` (v3) | **31 passed, 0 failed, 0 skipped** (7.1 s) |
| `MatchEnd/Top3Spots` (v2, before the duplicate-name case) | 30 / 0 / 0 |
| `Maps` | **136 passed, 1 failed, 1 skipped** (122 s). The failure is the known one: TidewaterPlaza.spec "TestingMap validates without errors" (TestingMap MapCheck: 23 errors, as before; 379 parts = 375 + the 4 spots). StarterArenas (strict 0 warnings, installed = builder) and every other Maps case pass. |
| someone's `MatchEnd` run at 21:16:54 (incl. this spec) | 266 / 0 |

## Captures (Edit mode, each Tidewater spot from its end camera, FOV 50)

`captures/AlphaStage.jpg`, `AlphaKraken.jpg`, `AlphaKiosk.jpg`, `AlphaPalm.jpg`, `Tower.jpg`, `BravoStage.jpg`,
`BravoKraken.jpg`, `BravoKiosk.jpg`, `BravoPalm.jpg` (1870 × 1080 from a 1249 × 721 viewport). Stand-ins on the
snapped feet: gold = 1st, silver = 2nd (screen right), bronze = 3rd. Taken on a non-Archivable copy of TidewaterPlaza
in Workspace with temporary non-Archivable marker parts (all removed; camera FOV back to 70). The peer previews in
StarterGui (RosterPreview / AnnouncePreview / FinalCoinsPreview "Sky" frames) cover the 3D view, so
`StarterGui.ShowDevelopmentGui` was off during the captures (≈17 min, Studio busy with others' test runs) and is back
on; both owners were told. AlphaStage.jpg also shows t3-stage's preview puppets standing on the same three points.
What they show: Stage = the three on the deck / pad with the back wall behind and the base's Forcefield_Back filling
the top ≈ 40 %; Kraken = the containers centred behind; Kiosk = the kiosk wall behind, the deck's east ramp in the
lower left (under the 3rd's plate); Palm = brick planter + palm trunk behind (the crown is above the frame); Tower =
the whole other half of the map behind.

## Rebuilds and switches

- Starter arenas rebuilt by their builders keep AlphaDeck / BravoDeck (StarterArena.Create installs them).
- After rebuilding TidewaterPlaza or TestingMap run
  `loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new():Require(game.ServerStorage.DevTools.MapBuilders.Top3Spots).Run()`
  (Top3Spots.spec fails while a planned map has no spots). Run is idempotent (replaces its own parts).
- One spot off: `Enabled = false` (or `Weight = 0`) on its part. A map without spots: delete `Showcase.Top3` → the
  stage's pad fallback (D14). The whole show's rollback stays `MatchEndConfig.LineupStyle = "Top5"`.

## Open / for the lead

1. **Base forcefields in the Stage / Kiosk shots** — AlphaStage / BravoStage end shots are inside the forcefield box,
   so Forcefield_Back fills the top of the frame; on Stage and Kiosk spots the push-in starts outside / behind a
   forcefield panel (check Notes). Suggested to t3-stage: hide BaseForcefield panels (LocalTransparencyModifier)
   during the Top 3 part, as the live puppets are. Look at it in the live playtest.
2. **Palm spots** show the planter and trunk; the crown (y 21-23) is above the end frame. Moving the spot ~20 studs
   out would bring it in but lose the planter as the backdrop. Left as placed.
3. `Shared.Types.Keys.MapFolders` (the peer's file) does not list Showcase; nothing validates against it.
   MAP_AUTHORING.md (repo docs) does not mention Showcase / Structure.ShowcaseMarker yet.
4. Not seen live: the show on a real round (lead's playtest), the start-pose notes, phones / 4:3.
5. Weights are all 1 (Tower = 1 / 9 of Tidewater's picks).
