# mm-maps — the Duels starter arenas (2026-10-20)

Session **mm-maps** of the matchmaking build (CONTRACT.md). The user, for the 1v1 / 2v2 / 3v3 / 4v4 Duels queues:
"Create base plates for these modes for right now" and "Make some starter maps for 1v1, 2v2, 3v3, and 4v4".
Studio: WIP, studio_id `a46a9051-c218-4187-8343-e9b3055f4398` (it changed after a Studio restart).

**Built and installed:** `ServerStorage.Maps.Starter1v1` / `Starter2v2` / `Starter3v3` / `Starter4v4` (the contract
ids), from MapKit builders in `ServerStorage.DevTools.MapBuilders`. All four pass `MapCheck.Run(id)` strict with
**0 errors and 0 warnings**, and every walkable spot is reachable from a pad. Nothing was playtested (CONTRACT rule 2).

## The four maps

| Map | DisplayName | Seats | Footprint (studs) | Pads apart | Middle platform | Geometry / all parts | Paint faces / turf cells | Bot hints | MapCheck |
|---|---|---|---|---|---|---|---|---|---|
| Starter1v1 | Starter Arena 1v1 | 2 | 96 × 128 | 104 | 16 × 16, 6 up | 41 / 71 | 121 / 10,888 | 26 | OK, strict, 0 / 0, 2284 / 2284 reachable |
| Starter2v2 | Starter Arena 2v2 | 4 | 112 × 160 | 136 | 20 × 20, 6 up | 47 / 83 | 151 / 16,328 | 32 | OK, strict, 0 / 0, 3460 / 3460 |
| Starter3v3 | Starter Arena 3v3 | 6 | 128 × 192 | 168 | 24 × 24, 8 up | 53 / 93 | 181 / 22,828 | 36 | OK, strict, 0 / 0, 4891 / 4891 |
| Starter4v4 | Starter Arena 4v4 | 8 | 160 × 224 | 200 | 28 × 28, 8 up | 57 / 105 | 201 / 33,856 | 44 | OK, strict, 0 / 0, 7473 / 7473 |

All: `SupportedModes = "Duel"`, `IsTestMap = false`. A kid runs 24 studs/s, so the 1v1 fighters reach the middle in
about 2 s; the 4v4 in about 4 s (squids swim 47 studs/s).

Cover on Alpha's half (Bravo's is the same turned 180 degrees; "east" = +X):
- **1v1:** the middle's ramp (east of the axis), two gate crates in front of the deck, a raised side platform on the
  west flank (6 up, its ramp facing the base), a tall wall on the east flank, a low wall and a box near the middle.
- **2v2:** the same, plus a crate by the deck's west ramp, a container on the east flank near the base and a second
  low wall.
- **3v3:** the same family, the middle 8 up (ramp 8 over 20), plus a tall lane wall between the west platform and the
  middle, a container with a box stacked on it (11.2 top) and a crate on the east flank.
- **4v4 (three lanes):** tall divider walls split the west flank / middle / east flank, with wide gaps around the
  centre; west flank: the raised side platform and a crate near the base; east flank: a stacked container, a crate and
  a low wall; middle lane: two low walls, a crate and a box.

## The kit (`MapBuilders/StarterArena`, shared by the four)

- **Floor = the baseplate:** one slab, top at y = 0, the Roblox Baseplate template's colour (91, 93, 105) and its
  8-stud "Grid" texture (`rbxassetid://6372755229`, Transparency 0.8) on the top face. The grid's `ZIndex` is 0, under
  the paint renderer's `InkPaint` textures (ZIndex 1), so ink covers it. Only the top takes ink (`PaintFaces = "Top"`).
  Under the place's lighting it reads blue-grey, like the template baseplate does in this sky.
- **Boundary:** a 16-stud wall on all four sides under a 4-stud sloped coping (63.4 degrees, a wall, never a floor), all
  `NoPaint`: it is never inked, so never climbed, and it has no walkable top. Nothing near it is high enough to jump it
  (highest standable surface next to a wall: 6, plus a 5.6 jump / 7.1 swim jump, under 16). Why not paintable: a
  climbable boundary lets squids stand on its top and drop out of the arena (a self-splat in a Duel), and its top would
  be an unreachable-top warning in MapCheck.
- **Falls:** `FallKillVolume` (512 × 64 × 512) with its top at `PlayerConfig.SeaDeath.Height` (-5.8), under the slab:
  the conventions' backstop; nobody can reach it through the boundary.
- **Spawn base (per team):** a deck 4 up (a kid jumps 5.6: on and off without the ramps), 20 deep, 24 / 28 / 32 / 40
  wide, against the end wall; the pad (17.6) centred on it, facing the centre; a WedgePart ramp down each side (4 over
  12 = 18.4 degrees); a parapet (6 × 1.2, 3.2 high) on each front corner, clear of the pad's 4.4-stud respawn ring.
- **Ramps:** WedgeParts only (never Part Shape = Wedge), built by `StarterArena.ramp`, which refuses anything steeper
  than 24 degrees: middle ramps 6 over 16 (20.6) / 8 over 20 (21.8), side platform ramps 6 over 16, all with yellow
  safety edges (a SurfaceGui on the slope, like MapKit's ramps).
- **Heights:** crates and containers 5.6 (INKWAVE kid cover), low walls 3.2, tall walls 11.2, middle pillar 5.6 on top
  of the middle (breaks the deck-to-deck sight line). Every cover side takes ink and squids climb it.
- **MapBounds** = the footprint, y -16 .. 64, centred on the origin (the Rotate180 centre). Alpha (Team 1) at -Z.
- **Bot hints:** 3 per base (in front of the pad, owned by the team; both deck ramp feet) plus 10-19 per half on the
  layout, mirrored.
- **Not included, on purpose:** no `TeamForcefields` (a Duel round is one life with no respawns; a protected base zone
  would let a fighter wait out the round), no `Objectives` (Duel has none), no `Decor`.
- Palette: TidewaterPlaza's INKWAVE colours (spawn #eae6de, stone #c7c2b8, cream #ece4d4, tile #d9dfe0, lavender
  #b3abd0, teal #8fb3b1, rust #cf9c88, wood #c9a27c; boundary slate #a9b4bc, coping #c9c1b0).

Rebuild (Edit mode): `FreshRequire.new():Require(ServerStorage.DevTools.MapBuilders.StarterArena).BuildAll()`, or one
map: `...Require(MapBuilders.Starter2v2).Build()`. Build validates first and refuses to install a map with errors.

## Files

| What | Studio path | Checksum `(h*31+byte) mod 2^32` |
|---|---|---|
| NEW kit | `ServerStorage.DevTools.MapBuilders.StarterArena` | 148195144 |
| NEW builder | `ServerStorage.DevTools.MapBuilders.Starter1v1` | 2271519102 |
| NEW builder | `ServerStorage.DevTools.MapBuilders.Starter2v2` | 229869965 |
| NEW builder | `ServerStorage.DevTools.MapBuilders.Starter3v3` | 1574614282 |
| NEW builder | `ServerStorage.DevTools.MapBuilders.Starter4v4` | 2411437207 |
| NEW spec | `ServerStorage.Tests.Maps["StarterArenas.spec"]` | 3710122247 |
| NEW models | `ServerStorage.Maps.Starter1v1` .. `Starter4v4` | (built by the kit) |
| EDIT | `...UIController.Catalog` (MAPS: the four display names) | 1377814683 → 3542973649 |
| EDIT | `...UIController.Menus.Screens.Room` (MAPS + MAP_MODES + `Room.nextMap`) | 955912892 → 4022040244 |

Local copies: `src/` (exact sources of everything new), `before/` and `after/` (the two edited scripts), `rollback.lua`
(not run; dry-run checked: it restores both before/ checksums exactly and removes the maps, builders and spec),
`captures/`. RotationConfig was not touched (these are not rotation maps).

**Why Room changed beyond its list:** the private room's STAGE button cycles a fixed list and the server keeps the old
map when the room's mode can't use the new one (`SettingsRules.Apply`). With Duel-only maps in a plain list, a TurfWar
room would get stuck on its current stage forever (each press asks for Starter1v1 again). `Room.nextMap` skips maps
the room's mode can't use (`MAP_MODES`, a copy of the four maps' SupportedModes): TurfWar cycles Tidewater ↔ Testing
Map as before; Duel cycles all six.

## Checks run (filtered specs only, CONTRACT rule 3)

- `MapCheck.Run(id)` on the four installed maps: OK, strict, 0 errors, 0 warnings, all walkable samples reachable.
- `Maps/StarterArenas` **20 passed, 0 failed** (6.1 s): each builder validates clean and keeps the kit (metadata,
  floor + grid under the ink, NoPaint boundary with coping over 60 degrees, every WedgePart ramp ≤ 24 degrees with safety
  edges, no Part Shape = Wedge, pads on the decks facing each other more than 2 × 16.8 apart, kill plane at -5.8,
  team-owned spawn-zone hints); sizes grow with the team size; the installed copies match their builders part for
  part; MapService's MapManager lists them as Duel-only (not TurfWar / TDM / CTF / FFA / Gun Game) and
  `MapSupport.CanHost` passes; **a Duel `StartMatch` on each (TeamSize 1-4) is accepted by the real MatchMachine with
  the real DuelMode (MatchFakes environment) and reaches Playing with n v n teams on that map, while another mode is
  refused** ("does not support mode"); Catalog names them; Room's STAGE offers them in Duel only.
- Neighbours: `Menus` 169 / 0 / 2 skipped, `Maps/BaseFields` 18 / 0, `Maps/SpecFixture` 4 / 0, `Maps/MapInfo` 8 / 0,
  `Maps/MapValidator` 38 / 0, `Match/MapManager` 14 / 0.
- Bot navigation (static: the real `NavBuilder.Build` on each template in Edit): nodes 749 / 1084 / 1493 / 2191;
  Core 657 / 968 / 1359 / 2027; WalkCore 622 / 915 / 1290 / 1943; 0.27-0.74 s wall time each. The only nodes outside
  Core are the boundary wall tops (y 16, unclimbable by design, never a goal). Both pads, the deck ramp feet, the
  middle top, the side platform tops and the lanes all sit on the walk-only core (nearest node ≤ 2.8 studs).
- Captures (Studio was drawing: a 0.05 s tween probe advanced; viewport 1464 × 721), previews 300 studs up, removed
  afterwards: `captures/Starter{1v1,2v2,3v3,4v4}_TopDown.jpg` (Alpha on the left) and `_PlayerView.jpg` (from Alpha's
  pad), plus `captures/StarterArenas_contact_sheet.jpg`. SurfaceGuis (pad faces, ramp edges) fade out beyond ~100 studs
  in the top-down shots: render distance, fine up close.

## What a playtest still has to prove (the lead plays)

- Bots move and fight on each map in a real Duel round. These maps are not in RotationConfig, so BotService does not
  prebuild their nav graphs at boot: the graph builds when the map loads (0.3-0.7 s of work in Edit).
- Ink shows on every surface type: the floor over the grid texture, WedgePart slopes, crate / wall / platform sides
  (the renderer's textures at ZIndex 1 over the grid at 0; not seen live).
- The look in the live client (global lighting): the floor reads blue-grey, like the template baseplate does here.
- 4 players spawning on one pad in the 4v4 (RingSlots 4, radius 4.4; clear of the parapets by construction).

## Notes for others

- mm-srv was told the models exist; the Duels playlists' MapPool names them.
- `GamemodesController.GamemodesModel` (mm-gm's) has its own short map-name table; without entries the starter ids
  prettify to "Starter 1v1" etc. (fine; optional).
- Quick play: other modes' pools skip these maps (SupportedModes "Duel"). A Duel playlist without a MapPool would also
  pick them, plus TidewaterPlaza (TestingMap is a test map).
