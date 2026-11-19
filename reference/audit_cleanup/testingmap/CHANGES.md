# TestingMap overlap fixes: round 4, session "testingmap" (2026-11-13)

## Report (for the lead; ROUND4 "testingmap")

- **MapValidator on TestingMap: 23 errors -> 0** (12 ZFighting + 10 SharedSidePlane + 1 UnsupportedShape; warnings
  860 -> 827, only `Paint.BuriedFace` changed). Look and play unchanged: every visible / walkable surface, spawn, jump
  pad and objective is where it was; the bot nav graph is identical node for node; reachability identical.
- **21 parts changed, 0 destroyed, no attribute changed:** 6 exact duplicate copies moved out of the map into
  `ServerStorage.AuditRollback.TestingMap` (decision R4-12); 6 parts lying wholly inside a twin shrunk 0.4 inside it
  with `PaintSurface` -> `NoPaint`; 4 corner pillars nudged 0.025 studs on the one face flush with the platform edge;
  4 lower step blocks lost the end hidden under the upper step; the central cylinder `PaintSurface` -> `NoPaint`.
- **Spec:** `Tests.Maps["TidewaterPlaza.spec"]` 4270595210 -> **1608043993**: the TestingMap ratchet is gone and the
  case is the plain "validates without errors" again, byte for byte the spec before 06:02Z.
- **Specs:** `Maps/` 116 / 0 / 0, `Bot` 150 / 0 / 16 skipped; also the specs that read TestingMap: JumpPads 10 / 0,
  FfaTestingMap 14 / 0, MapReady 23 / 0, Top3Spots 33 / 0, MinimapRound 17 / 0.
- **Playtest** (13:33–13:38Z, CTF on TestingMap, 20 bots): the server registered exactly the predicted paint grid,
  20 / 20 bots moved (0 path-search failures), 42,105 floor cells inked in 43 s, no new console errors.
- **Paint:** the paint grid loses only double-counted cells: 963 -> 936 surfaces, 668871 -> 623406 cells,
  234559 -> 223426 scoreable (-4.7 %). Per part (22:20Z, the runtime's own `TurfGrid:RegisterMap`): the 6 copies
  32973 cells (117 scoreable), the 6 buried twins 12492 (11016 scoreable), pillars / steps / cylinder 0. Those sums
  equal the totals' drop exactly, every removed live cell lies on a face that is still registered (and that cell is
  live), and the other 332 registered parts have identical cells. TestingMap hosts TDM / CTF / FFA (no Turf War), so
  no turf percentage shows on it.
- **Rollback:** `rollback.lua` (3181667586; paste into execute_luau, Edit, under the lock): all or none, gated on every
  part's after values, Geometry's 349 children and the spec's after checksum. Rehearsed 22:17-22:24Z on clones: all
  21 parts back at their exact before values AND their recorded child positions, the other 334 parts untouched, and it
  refuses (changing nothing) when run twice or when one part is off. The first rehearsal caught that a place reload
  had reordered Geometry, so the copy-position rule was fixed (see Rollback).
- **The lead's conditions (~13:40Z): all five met** (window 22:14:39-22:24:04Z, studio 46e3ce5c): the 6 pairs are
  identical in every readable property (ReflectionService: 272 properties per pair with their 6 textures, 144 for the
  wall pair with 2 textures; 0 differences); before.json holds each copy's parent, child position and full
  description; the live scan of 2024 scripts finds no global `PaintSurface` / `NoPaint` lookup; the turf accounting
  above; `Paint/` 75 / 0 / 2 skipped and `Turf` 79 / 0 / 1 skipped; decision row R4-12.
- **For the lead to remove** once the user accepts: `ServerStorage.AuditRollback.TestingMap` (the 6 copies). Optional:
  the 6 buried twins (B1-B6) could be deleted outright as well; they are inert hidden blocks now.
- Cross-owner edits: none. Memory not written. Nothing published. `Tests.Maps["TidewaterPlaza.spec"]` went back to
  audit-server; its shared #37 repoint (LIVE 23:3xZ) changed only the spec's require line, so the spec is now
  3016501230. **Rollback order: audit-server's `undo_37.lua` first (spec back at 1608043993), then `rollback.lua`
  unchanged** (see "Shared #37"). Needs the user: nothing for this round beyond accepting the audit batch.

## What was wrong

MapValidator on `ServerStorage.Maps.TestingMap` (read only, 12:59Z): **23 errors = 12 `Geometry.ZFighting` + 10
`Geometry.SharedSidePlane` + 1 `Paint.UnsupportedShape`** (the 06:02Z note said 13 + 9; the validator's own list is
12 + 10), 860 warnings. Every part involved is named "Part", carries `PaintSurface`, `PaintFaces = "Top,Front,Back,Left,Right"`
and a 2.99-stud grid `Texture` on each face, so the parts are found by position and size, never by name.

The rules (read in Edit first): `MapValidator.GeometryRules.checkOverlaps` looks at upright solid blocks of the Geometry
folder. Two of them that overlap by more than 0.01 studs (vertically and by the separating-axis depth) are
`ZFighting` when their tops differ by less than `MapConventions.Limits.TopSeparation` (0.32), else `SharedSidePlane`
when a side plane of one lies within 0.01 of a parallel side plane of the other. `PaintRules` rejects `PaintSurface`
on anything that is not a block or a wedge. `SymmetryRules` (an ERROR for geometry) needs every geometry piece to have
a 180-degree counterpart with the same vertices (0.05) and the same registered paint faces; TestingMap passes it.

The 22 overlaps fell into five groups (child index = position in `Geometry:GetChildren()`, positions rounded):

| Group | Errors | Parts | What it is |
|---|---|---|---|
| Exact copies | 6 ZFighting (#1 #2 #4 #5 #6 #12) | [48]/[129] beam (-592.8, 132.9, 30.2); [49]/[118] and [50]/[79] blocks (-583.8 / -601.8, 126.9, 30.2); [82]/[95] pole (-568.8, 141.9, 30.2); [78]/[96] crossbar (-586.8, 165.8, 30.2); [278]/[329] north wall (-473.1, 149.4, -179.2) | two identical parts in one place (same CFrame, size, colour, tags, attributes, textures); their mirror pieces are single parts |
| Blocks inside pillar tops | 2 ZFighting (#3 #8) | [180] in pillar [181] (-434.2, -77.5); [69] in pillar [75] (-512.0, 194.7) | a 12-stud block inside the top of a 33-stud pillar, same footprint and top (a mirrored pair) |
| NW / SE platforms | 4 ZFighting (#16 #18 #20 #21) + 2 SharedSidePlane (#10 #19) | NW: slab [213] 62.8 = piece [214] 59.8 + strip [205] 3.0; SE: slab [240] = piece [241] + strip [229] | the platform exists twice: once whole, once as the two pieces it was made of (mirrored pair) |
| Corner pillars | 4 SharedSidePlane (#11 #13 #17 #22) | [217] NW, [332] NE, [285] SE, [24] SW (2.99 x 32.9 x 2.99) | each pillar runs through its platform with one face flush with the platform's outer edge |
| Flag-platform steps | 4 SharedSidePlane (#7 #9 #14 #15) | lower [90] / upper [10]; [87] / [88]; [312] / [311]; [306] / [30] | the 3-stud upper step sits on one end of the lower deck block and shares its side planes |
| Cylinder | Paint.UnsupportedShape | [1] the central cylinder (74.8 tall, 56.8 across, at the map centre) | `PaintSurface` on a cylinder; the paint grid already skips it |

## The fix (21 parts + the spec)

| Id | Part | Change |
|---|---|---|
| D1-D6 | the later child of each exact pair: [129] [118] [79] [95] [96] [329] | moved out of the map to `ServerStorage.AuditRollback.TestingMap` (kept, not destroyed; nothing else about them changed) |
| B1 B2 | [180], [69] | shrunk 0.4 studs on every face (centre kept) so they sit wholly inside their pillar; `PaintSurface` -> `NoPaint` |
| B3-B6 | [214] [205] (NW pieces), [241] [229] (SE pieces) | the same: 0.4 inside the whole slab, `PaintSurface` -> `NoPaint`; the whole slabs [213] / [240] stay |
| P1 P2 | [217] NW, [332] NE | the +Z face (flush with the platform edge at Z -76.025) moves 0.025 into the pillar: size 2.992 -> 2.967 on that axis, centre Z -0.0125 |
| P3 P4 | [285] SE, [24] SW | the -Z face (flush at Z 193.218) moves 0.025 into the pillar, centre Z +0.0125 |
| S1-S4 | lower blocks [90] [87] [312] [306] | the end hidden under the upper step is cut off so the two blocks abut: 8.975 -> 2.991 ([90], [306]) and 20.941 -> 14.958 ([87], [312]) along world X, far end kept |
| C1 | [1] cylinder | `PaintSurface` -> `NoPaint` (PaintFaces attribute left as it was) |
| spec | `Tests.Maps["TidewaterPlaza.spec"]` | the TestingMap known-debt ratchet removed: "validates without errors" is the plain `if not report.Ok then t.fail(...)` again. 4270595210 -> 1608043993, which is byte for byte the spec before the 06:02Z ratchet (the lead's recorded checksum) |

Exact before / after values of every part: `before.json` (captured read only at 12:59Z, before any change) and
`after.json`. No attribute changed. Nothing was destroyed.

### Why these changes and not others

- **Exact copies (D1-D6) leave the map.** Any trim or shrink of a copy clears the overlap but adds a
  `Symmetry.MissingCounterpart` ERROR: the map is 180-degree clean and each copy's mirror side has ONE part. Moving the
  copy out (not deleting it) is the only fix with zero visible change. Asked the lead at 12:58Z; see the decision row.
- **Parts wholly inside a twin (B1-B6) are buried, not moved.** They come in mirrored pairs, so shrinking both keeps
  the symmetry check clean, and the instances stay in the map. 0.4 per face: >= TopSeparation 0.32 (clears ZFighting)
  and < the bots' NavGrid `HeightMerge` 0.6 (their tops still merge into the kept part's top, so no nav node moves).
  `NoPaint`: all their faces are inside other parts; registering them would only add dead canvases and
  `Paint.BuriedFace` warnings. For the platforms the whole slab is kept (one seamless top) and its pieces are buried.
- **Pillars (P1-P4): one face, 0.025 studs.** Only the face flush with the platform's edge moves. Inside the
  platform layer that face is now covered by the platform slab itself; above and below the platform it sits 0.025
  studs (about 7 mm at character scale) behind the rails / beam faces that were flush with it. The opposite face, which
  has a 9-stud block against it below the platform, stays put, so no crack opens anywhere. 0.025 is 2.5x the
  validator's 0.01 plane epsilon and under SupportTolerance 0.06 (still touching everything it touched). The faces'
  paint cells stay 3 across (`round(2.967) = 3`). The four are mirrored pairs (NW/SE, NE/SW), moved alike.
- **Steps (S1-S4): only hidden volume goes.** The cut part of the lower block was entirely inside the upper block (same
  Z range and bottom, upper 3 studs taller), so no visible surface moves. The cut is a whole number of 2.99-stud grid
  tiles, so the lower block's remaining grid texture and paint cells land exactly where they were (cells tile the face
  from its corner: 9 x 0.997 -> 3 x 0.997, 21 x 0.997 -> 15 x 0.997). Its walkable top (the visible 2.99 / 14.96 studs)
  is unchanged.
- **Cylinder (C1):** `NoPaint` rather than no tag, so `Paint.Untagged` stays quiet. The paint grid already skipped it.

## Proof before touching the place (dry run on two unparented clones, 12:59Z, read only)

| Check | TestingMap now (clone A) | With the fix (clone B) |
|---|---|---|
| MapValidator | 23 errors, 860 warnings | **0 errors**, 827 warnings |
| warnings by rule | Paint.BuriedFace 793, others | Paint.BuriedFace 760; every other rule's count identical (Floating 1, Unreachable 8, InvalidPaintFaces 12, Part.UnsupportedShape 1, PaintCellCount 1, PaintFaceCount 1, DropBlocked 4, Facing 2, MultiplePerTeam 2, NotSolid 4, MisplacedPart 6, StrayPart 24, UnknownChild 1) |
| reachability samples | 46972 / 52030 | 46972 / 52030 |
| bot nav graph (NavBuilder, BotJumpMax 6.4) | 13291 nodes, 12024 valid, core 8994, walk core 8946, 93358 edges, node-set hash 2642672418 | identical, same hash |
| paint grid (TurfGrid:RegisterMap) | 963 surfaces, 668871 cells, 234559 scoreable | 936 surfaces, 623406 cells, 223426 scoreable |
| validator paint stats | turf 233309, wall 348099, dead 194071, 1758 faces | turf 222176, wall 317214, dead 185758, 1698 faces |

The paint change is only the copies: the 11,133 scoreable cells (4.7 %) that go are the faces that lay exactly on a
kept part's face, so that ground was counted twice. Every walkable, visible floor keeps its cells; ink lands as before
(splats claim cells on every face near the splat, so the copies only ever mirrored the kept faces). TestingMap hosts
TDM, CTF and FFA in the rotation (no Turf War), so no turf percentage is shown on it.
The bot nav cache key (`NavBuilder.Signature`: part count and position sum) changes, so a server builds the graph
once more; the graph itself is identical.

## Live (Studio e52500d5-…, lock 13:13:08–13:18:21Z)

Studio hung and restarted at 13:07Z (new id `e52500d5-39c4-4122-acd1-ea211d074ba1`; nothing of mine had been applied).
In the lock window, in order:

1. **Rollback rehearsal on a clone** (the place untouched): the live map still held every before value after the
   restart (0 mismatches); the plan on a clone gave exactly the after values (0 mismatches); rollback.lua's restore
   found all 21 parts and put the clone back identical to an untouched clone (403 parts, 0 differences at 9 digits).
2. **Apply** (`tools/apply_template.lua`, all or none: before values + spec checksum checked first, every after value
   checked, self-revert on any mismatch): `APPLIED 21 parts (6 in ServerStorage.AuditRollback.TestingMap); spec
   4270595210 -> 1608043993 OK`. `ServerStorage.AuditRollback` already existed; the new `TestingMap` folder under it
   (Archivable) has a `Note` attribute pointing at rollback.lua.
3. **MapValidator on the live map:** `MAP TestingMap: OK (0 errors, 827 warnings) - 397 parts (349 geometry), 4 spawn
   pads, 1698 paint faces, 222176 turf cells, 317214 wall cells, 185758 dead cells, 46972/52030 walkable samples
   reachable` (the dry run's clone B exactly). Paint grid: 936 surfaces, 623406 cells, 223426 scoreable, 0 warnings.
4. **Filtered specs** (each in task.spawn, summary read back later):

| Filter | Result |
|---|---|
| `Maps/` | 116 passed, 0 failed, 0 skipped (68 s), incl. "TestingMap validates without errors" under the strict check |
| `Bot` | 150 passed, 0 failed, 16 skipped (9 s) |
| `JumpPads` (TestingMap's pads) | 10 passed, 0 failed |
| `FfaTestingMap` | 14 passed, 0 failed |
| `MapReady` | 23 passed, 0 failed |
| `Top3Spots` | 33 passed, 0 failed |
| `MinimapRound` | 17 passed, 0 failed |

The extra five are the specs (besides Maps/TidewaterPlaza) that name TestingMap and read its geometry (a scan of all
788 spec scripts for "TestingMap": also Social/Structure, Weapons/OriginLead, UIKit/Contracts, Hud/Leaderboard,
Hud/MapVotingScreenV2, Rotation fakes, Lobby/LobbyFlow, Lobby/GamemodesScreen, Titles/Rows, Audit/Hud/HudFrameWork,
Audit/Server/VoteMaps, which use the name only).

## Playtest (both locks 13:33:07–13:38:11Z, Studio e52500d5-…, server-side probe, the player stayed in the lobby)

Play started a TidewaterPlaza TDM rotation round. A temporary non-Archivable server Script (`tools/playtest_probe.lua`)
pinned the next round to `CaptureTheFlag` on TestingMap (`RotationService:SetNextRound` + `StartNextRound`: true /
true); the TestingMap round was Playing 10.6 s later with 20 bots (10 v 10). Sampled every 5 s for 43 s:

- **Map:** the server registered `936 surfaces from Workspace.ActiveMap: 623406 cells, 223426 scoreable` (the dry run's
  numbers exactly); ObjectiveService found both flags; the client's MapController built `TESTING MAP: 273x479 px`;
  the client confirmed the map 4.4 s after it was added.
- **Bots move:** 20 / 20 moved; 18 were more than 40 studs from their first sample after 26 s; net distance per bot
  over 43 s: 8, 83, 87, 94, 98, 116, 124, 151, 155, 160, 162, 178, 205, 211, 216, 221, 235, 240, 254, 297 studs. At the
  end: modes Paint 10 / Objective 8 / Retreat 2, 1630 shots, path-search failures 0, search rescues 40, stuck hops 19.
  The 19 stuck spots are scattered over the open floor and the east platforms; none is within 20 studs of a part this
  round changed.
- **Paint lands:** scoreable cells inked by the two teams 0 -> 7693 -> 12367 -> 21755 -> 27605 -> 35298 -> ... -> 42105
  (18.8 % of the floor) in 43 s.
- **Console:** nothing new. Only what earlier playtests show too: asset / thumbnail load failures (1700112,
  203785492, 79115521440368, two avatar headshots) and bot `[Security] Medium Movement.Flight` warnings ("airborne
  1.5-1.9 s, 5-11 studs up, no fall"; 5 bots, up to x11). The Flight warning also fired on TidewaterPlaza in this run
  before the switch (combatant 11) and on TestingMap in earlier playtests today (03:34Z, 12:46Z, 12:51Z), so it is not
  this change (for the movement-validation owner: it fires more often in a 20-bot CTF round).
- Play stopped, both locks released at once. The Studio test profile autosaved (the player was never deployed).

## The lead's conditions for the moved copies (reply received ~13:40Z, after the 13:15Z apply)

The lead approved moving the 6 copies with five conditions. The move had already been applied under the blanket
permission (no reply by then), so the conditions are checked after the fact. A pair that fails 1 goes back to the lead.

1. **Pairs identical: DONE (22:20Z).** `tools/verify_pairs.lua`, read only: each parked copy against its one twin in
   Geometry (found by position and size), EVERY readable property from ReflectionService (exact %.17g values), every
   attribute (type and value), the sorted tags and every child recursively, matched by class + name + face. Result: 6
   pairs, 1 twin each, **0 differences**; 272 properties compared per pair for D1-D5 (the part + its 6 Textures) and
   144 for D6 (the part + its 2 Textures). Earlier (13:xxZ) the same pairs had matched on the core list.
2. **Records + exact return: DONE.** before.json has each moved part's original parent
   (`ServerStorage.Maps.TestingMap.Geometry`), original child index (79, 95, 96, 118, 129, 329 of 355), CFrame,
   Size, tags and attributes, and now (`movedCopies`, merged by `tools/merge_full_dump.py`) the full description of
   each copy: 66 properties all 6 share, then each copy's own 14 (CFrame, Size, Position, Color, Mass ...), its
   attribute `PaintFaces`, its tag and its Textures with all their properties. `rollback.lua` (3181667586) puts the
   copies back at exactly those child positions and stays all or none (see Rollback for the 22:17Z / 22:23Z
   rehearsals).
3. **No global tag lookups.** The park folder is Archivable; the copies keep their only tag, `PaintSurface`.
   - Static: every local copy of the game's scripts (the full mirrors of 1127 / 1345 scripts plus every audit
     session's before / after copy) uses global `CollectionService` lookups only for `MapBounds`, the camera pass tag,
     `Grate` / `Rail`, `JumpPad`, `SpawnPoint` and a few vendor-script tags. Nothing looks up `PaintSurface` or
     `NoPaint`.
   - The paint grid (`SurfaceMapping.Build(root)`: `root:GetDescendants()` + `HasTag(PaintSurface)`), the bot nav
     (`NavBuilder.CollectSolids(map)`) and `MapQuery` ("without CollectionService:GetTagged") walk the map they are
     handed.
   - Live proof: in the 13:33Z playtest, with the copies already in `ServerStorage.AuditRollback.TestingMap`, the server
     logged `registered 936 surfaces from Workspace.ActiveMap: 623406 cells, 223426 scoreable`, exactly the predicted
     map-only grid.
   - **Live scan DONE (22:20Z):** all 2024 scripts of the live place (ServerScriptService, ReplicatedStorage,
     ReplicatedFirst, StarterPlayer, StarterGui, StarterPack, ServerStorage, Workspace, Lighting, Teams, SoundService):
     17 lines call `GetTagged` / `GetInstanceAddedSignal` / `GetInstanceRemovedSignal`, for `Keys.Tags.MapBounds`
     and `COLLISION.PassTag` (CameraController, 4 each), the grate and rail tags (`Movement.Grates`, Workspace only),
     `CONFIG.Tag` (`Movement.JumpPads`), `"SpawnPoint"` (a bot test probe) and `MapQuery`. `MapQuery.getTagged(map,
     tag)` uses the global `#CollectionService:GetTagged(tag)` only as a cache key and returns the map's own tagged
     descendants. Nothing looks up `PaintSurface` or `NoPaint` globally.
4. **Turf grid totals** (the runtime's own `TurfGrid:RegisterMap`, before = clone with every change undone, after =
   the live map, the server's log matches): **668871 cells / 234559 scoreable -> 623406 / 223426** (-45465 cells,
   -11133 scoreable). For the 6 copies the double count is exact by construction: a copy and its twin have identical
   geometry and paint attributes, and a cell's dead test excludes only its own part, so each copy registered exactly
   its twin's cells with the same flags. The runtime skips fully buried faces (963 registered of the validator's 1758
   listed), so the per-part split needs Studio. **Per part, DONE (22:20Z, `build/turf_accounting.lua`, read only:
   before = a clone with every change undone and the copies cloned back, after = the live map):**

   | Parts | Cells before -> after | Live cells | Scoreable | Every removed live cell on a still-registered face? |
   |---|---|---|---|---|
   | D1-D6, the copies | 32973 -> 0 (D1 162, D2 189, D3 189, D4 270, D5 243, D6 31920) | 30406 -> 0 | 117 -> 0 (D5) | yes, 30406 / 30406, all live there |
   | B1-B6, the buried twins | 12492 -> 0 (108, 108, 5580, 558, 5580, 558) | 11610 -> 0 | 11016 -> 0 | yes, 11610 / 11610, all live there |
   | P1-P4, the pillars | 297 -> 297 each | 180 -> 180 each | 0 | (unchanged) |
   | S1-S4, the steps | S1 / S4 54 -> 54, S2 / S3 0 -> 0 | same | 0 | yes (S1 / S4: 54 / 54 each) |
   | C1, the cylinder | 0 -> 0 (the grid never took it; its one build warning goes) | 0 | 0 | - |
   | **Sum = total drop** | **45465** (668871 -> 623406) | **42016** (582652 -> 540636) | **11133** (234559 -> 223426) | |

   The other 332 registered parts: identical cells before and after (0 differ, 0 gained, 0 lost). So the change is
   exactly double-counted cells: the copies' (as the lead expected) plus the buried twins' (their faces lay on their
   twin's faces). The after totals equal the live server's 13:33Z log line. **Specs, DONE (22:21Z):** `Paint/` 75
   passed / 0 failed / 2 skipped (9.0 s), `Turf` 79 / 0 / 1 skipped (9.5 s).
5. **Decision row:** R4-12 in DECISIONS_OVERNIGHT.md (updated with the lead's approval and conditions).

Studio became unreachable at ~14:27Z: the Mac slept 14:27-14:56Z, Studio's Team Create client logged
`Client:Disconnect`, and roblox.com now fails TLS verification on this network (`ssl_verify_result=20`, the
certificate-inspection problem seen on 10-21 and 11-11). Nothing was applied or changed after 13:18Z.
**Paused (~15:0xZ, the user, relayed by the lead):** no locks, no Studio calls, no watcher. The owed checks
(`verify_pairs.lua`, the full before.json dump, the clone rehearsal, the live-script scan, `turf_accounting.lua`, the
`Paint` / `Turf` specs) wait for the lead's "resume" and then run right after audit-lobby-ui's window.
**Resumed 21:0xZ** (the user: "continue where u left off"). Prepared offline: `tools/verify_pairs.lua` (compact
output: properties shared by all 6 copies once, then each copy's own; the live scan grouped by call + argument),
`build/turf_accounting.lua` (+ build warnings, bucket margin, the grid's own `FaceToCell`), `build/specs_paint_turf.lua`
(filters `Paint/`, `Turf`), `build/rehearse_rollback.lua` (rollback.lua's own gate + restore on clones, plus two
refusal cases), `tools/merge_full_dump.py`; the spec's reverse hunk re-checked offline (rebuilds 4270595210 byte for
byte). audit-lobby-ui handed over at 22:00:25Z, but the Gamemode Selector build took `.studio_lock` at 22:00:28Z; my
background lock-taker was stopped at 22:04:50Z (it had taken nothing) when the lead said HOLD: Studio is degraded (8 GB
Mac, swap 8.2 / 9.2 GB, 4.1 GB Lua heap, 13 fps), and the lead restarts Studio before my window.
**Window 22:14:39-22:24:04Z** (both locks; the lead had restarted Studio, new id 46e3ce5c): rollback rehearsal
(22:17Z), pair check + live scan and turf accounting (22:20Z), `Paint/` + `Turf` specs (22:21Z), the fixed
rollback's rehearsal (22:23Z); my 3 temporary DevTools values removed and the place re-checked (Geometry 349,
NoPaint 7, park 6, spec 1608043993) at 22:23:59Z. Everything read only for the place. Handed to audit-server at 22:24Z.

**Shared #37 (the user approved it; audit-server moved `Maps.MapValidator` + its children and `Maps.MapReachability`
from ReplicatedStorage to `ServerStorage.DevTools`; LIVE 23:3xZ, decision R4-51).** Where my files name them:
- By path: `tools/validate_live.lua` line 18 and `tools/dryrun.lua` line 123 (`build/dryrun.lua` line 285). Since
  23:41Z they take `ServerStorage.DevTools.MapValidator` when it is there and fall back to the old
  `RS.Shared.Maps.MapValidator`, so they work with #37 live and after `undo_37`. Not run since (no Studio window).
- Nothing of mine names `MapReachability`.
- `rollback.lua`, `build/apply.lua`, `build/rehearse_rollback.lua` and the two spec hunks only contain the spec's
  own text `MapValidator.Format(report, 30)` (the spec's local), not a path.
- **Rollback order (corrected 23:41Z; until then this said to edit line 132: don't).** #37 changed only the spec's
  require (line 14, outside my hunk at lines 179-182): the spec is now **3016501230**, so while #37 is live
  `rollback.lua`'s spec gate (`SPEC_AFTER` 1608043993, line 132) refuses the WHOLE rollback and changes nothing.
  Run audit-server's `audit-server/rollback/undo/undo_37.lua` FIRST (R4-51: "run BEFORE the main rollback"): its
  spec entry gates on 3016501230 and swaps line 14 back, leaving 1608043993; then `rollback.lua` runs unchanged.
  Setting line 132 to the #37 numbers instead would make whichever of the two runs second refuse. Checked offline
  23:41Z: my after copy (`after/`, 1608043993) with exactly undo_37's line 14 swapped in is 3016501230, the live
  value audit-server reported, and swapping it back gives 1608043993 again.
- `tools/rehearse_rollback.lua` checks the live spec against 1608043993, so a re-run while #37 is live reports
  3016501230 on that line; expected.

## Rollback

`rollback.lua` (17669 bytes, checksum 3181667586): paste into execute_luau (Edit mode, under `.studio_lock`, not
during a playtest). It first looks for each of the 21 parts by its AFTER values (the 6 copies only inside
`ServerStorage.AuditRollback.TestingMap`, so their twins left in Geometry can never be taken by mistake) and checks
the spec's checksum is 1608043993; if anything is off (or if Geometry no longer holds exactly the 349 children this
round left) it refuses and changes nothing. Otherwise it writes back every part's exact before CFrame, Size and tags,
moves the 6 copies back into `TestingMap.Geometry` at their original child positions (79, 95, 96, 118, 129, 329 of
355; checked after), swaps the spec hunk back and checks the spec is 4270595210 again. The empty
`AuditRollback.TestingMap` folder is left for the lead.

**Child positions (fixed 22:23Z).** The first rehearsal (22:17Z, the 13:50Z version 3655497790) restored every value
exactly but found the live order is NOT "the original order minus the 6 copies": the 15 other changed parts sit at
their ORIGINAL positions (B1 at 180 of 349, as at capture), so re-inserting the copies pushed 12 of them 1-6 places
later. A scratch test shows Roblox keeps sibling order when a child leaves (removing child 3 of 10 leaves
1,2,4,...,10), so the reorder most likely came from the place reloads (Studio was reopened at 13:07Z, by
21:0xZ and at 22:1xZ, a new studio id each time). New rule:
each copy takes its recorded position and the part sitting there now goes to the end. Rehearsed 22:23Z on clones:
all 21 parts at their exact before values AND recorded positions, 355 children, the other 334 parts unchanged
(328 of them at their present index; the 6 displaced ones at the end), and a second run refuses. The 22:17Z
rehearsal of the unchanged gate also showed: the live place holds the after state (349 / park 6 / spec 1608043993),
a clone keeps the live order, and a clone with ONE part nudged 0.5 makes it refuse and change nothing. The spec's
reverse hunk rebuilds 4270595210 byte for byte (offline, on the after copy that equals the live spec's checksum).
Child order is not durable in this place (a reload reorders it) and nothing reads it (the paint grid sorts its
surfaces; the nav graph was identical after the move), so positions are best effort, never a reason to refuse.
While shared #37 is live, run audit-server's `undo_37.lua` first and leave line 132 as it is (see "Shared #37").

## Files

- `before.json` / `after.json`: every touched part (path, child index, class, exact CFrame components, Size, tags,
  attributes) before and after; before.json's `movedCopies` holds the 6 copies' full description (22:20Z);
  `before/` and `after/`: the spec's two exact sources.
- `rollback.lua`; `build/apply.lua` (the apply, assembled from `tools/apply_template.lua` + `tools/lib.lua` + the
  ENTRIES; the call that ran used the same code and values with the helper library compacted onto fewer lines);
  `build/records.json` (the dry run's live capture and computed after values); `build/clonetest.lua`;
  `build/verify_result.json` (the 22:20Z pair check + live scan, as returned); `build/turf_accounting.lua`,
  `build/rehearse_rollback.lua`, `build/specs_paint_turf.lua`, `build/rollback_clone_test.lua` (what ran 22:17-22:24Z;
  the 22:23Z rehearsal used the new ordering block).
- `tools/`: `inspect.lua`, `dryrun.lua`, `lib.lua`, `make_records.py` (writes before.json / after.json / rollback.lua,
  keeps before.json's `movedCopies`), `apply_template.lua`, `clonetest.lua`, `validate_live.lua`, `scan_specs.lua`,
  `specs.lua`, `playtest_probe.lua`, `verify_pairs.lua`, `turf_accounting.lua`, `rehearse_rollback.lua`,
  `build_with_entries.py` (inlines rollback.lua's ENTRIES / restore code / spec hunks into a tool),
  `merge_full_dump.py`, `cks.py` (the (h*31+byte) mod 2^32 checksum), `assemble.py`.
