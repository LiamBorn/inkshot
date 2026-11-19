# Map bug fixing: TestingMap bots (2026-10-09)

User request: on TestingMap, 10 bots per team (20 in the match), and bots that move around the map like
players instead of standing in one spot.

Originals of every edited script (Edit-mode sources, pulled before the change) are in `original/`.

## Why the bots stood still

Measured live on TestingMap (Capture the Flag, 9 bots):

- Every bot was in mode `Objective` with no path: `SearchFails` 57-92 and `SearchRescues` ~90 each, so the only
  movement was the 12-stud random "search rescue" walk every 4 s.
- **The flags stand on 15-stud platforms.** The way up for a kid is the 9-stud deck behind each flag (wedge
  ramps) and then a 6.0-stud step. Bot nav allows jumps up to `Nav.JumpMax` 5 studs (INKWAVE's 1.25 m), and
  objective paths don't allow climb edges. So both flags were unreachable and every attacker's A* search ran to
  `MaxIterations` (6000) and failed. Each failure ate 6000 expansions of the shared per-tick budget.
- **A quarter of the paint goals were unreachable.** NavGrid's "valid" set is the largest *undirected* component,
  so it includes wall tops and the upper decks only the jump pads reach (2 740 of 11 238 field nodes, y 140-183).
  Any goal there also failed after a whole-map search.
- **Objective re-plans restarted unfinished searches.** A flag at rest was re-planned every 4 s, and each request
  restarted A*. Under the budget squeeze, searches never finished.
- Reachable goals across this 13k-node map need up to ~7 700 expansions, more than the 6000 cap.

## Changes

| Script | Change |
| --- | --- |
| `ServerScriptService.Server.Bots.NavGrid` | New `strongCore` (iterative Kosaraju). `Graph.Core` = the largest strongly connected piece of the valid nodes (climbs included); `Graph.WalkCore` = the same without climb edges. `FieldIds` (paint goals) now come from `Core`. `Nearest(graph, pos, maxUp, rings?, among?)` takes an optional membership array in place of `Valid`. `Stats.Core` / `Stats.WalkCore`. |
| `ServerScriptService.Server.Bots.Navigator` | `Request` snaps the goal to a `Core` node (`WalkCore` when the search may not climb). The start node is unchanged (`Valid`). `Steer`: standing within `WaypointRadius` of a later node inside the current look-ahead window (same walkable stretch) advances the index past it. Before, a bot that cut a corner more than 2.4 studs from the corner waypoint stood on the next node "without progress", stuck-hopped every 0.7 s, and each hop reset the 1.5 s skip timer. Bots on TestingMap's east deck were held 10-40 s at the jump onto the window lip. |
| `ServerScriptService.Server.Bots.PathFinder` | Default iteration cap = `max(Nav.MaxIterations, #ValidIds)`; an explicit `MaxIterations` still wins. |
| `ServerScriptService.Server.Bots.NavBuilder` | Reads the map attribute named by `BotConfig.Nav.JumpMaxAttribute` (`BotJumpMax`) and builds that map's graph with it as `JumpMax`. The attribute is part of the graph-cache signature. |
| `ServerScriptService.Server.Bots.BotBrain` | Objective: a due re-plan toward a target that hasn't moved no longer restarts a search that is still running. Search-rescue and idle-rescue walks pick `WalkCore` nodes (not wall tops up to 12 studs above). |
| `ServerScriptService.Server.Services.BotService` | The nav log line also prints the core sizes. |
| `ReplicatedStorage.Shared.Config.BotConfig` | `Nav.JumpMaxAttribute = "BotJumpMax"` (default `JumpMax` stays 5). |
| `ReplicatedStorage.Shared.Config.RotationConfig` | `RotationMap.MinTeamSize?`; the TestingMap entry has `MinTeamSize = 10`. The global `MinTeamSize` stays 5. |
| `ServerScriptService.Server.Services.RotationService.RotationMachine` | `_minTeamSize(mapId?)`: test/admin override, then the map entry's `MinTeamSize`, then the config. `_roundBots(teamCount, mapId?)`; the next round's bot count uses the next round's map. |
| `ServerStorage.Maps.TestingMap` (attributes) | `MaxPlayers` 10 -> 20, new `BotJumpMax = 6.4`. |

A kid jumps about 5.7 studs, plus `PlayerConfig.Body.KidLedgeAssist` 1.4, so 6.4 is safe. Only TestingMap
sets it: on the other maps a 5-6.4 jump edge would become cheaper than the climb edges the BotClimb specs expect.

## Graph numbers (offline build, new code)

| Map | Nodes | Valid | Core | Walk core | Paint goals (FieldIds) |
| --- | --- | --- | --- | --- | --- |
| TestingMap | 13 291 | 12 024 | 8 994 | 8 946 | 8 498 (was 11 238) |
| TestArena | 1 692 | 1 692 | 1 510 | 1 468 | 1 378 |
| TidewaterPlaza | 4 224 | 4 224 | 4 224 | 3 985 | 4 084 |

TestingMap: both flags are in the walk core with `BotJumpMax` 6.4 (not with 5). Pad -> enemy flag without
climbs: found, ~4 870 expansions. 80 random paint-goal pairs: 0 failures (before: 11 of 60 failed), p90 3 887,
max 7 656 expansions.

## Tests

- Edit mode (also after the Navigator corner fix): `Bots` 114 passed / 0 failed / 10 skipped. `Rotation` 96 / 0 / 4. `UIKit/Contracts` 9 / 0. `Admin` 391 / 0.
- `Maps` 81 / 1 failed: "TestingMap validates without errors". MapValidator reports 23 geometry errors in the map
  itself (overlapping parts whose tops or sides coincide and z-fight, one Cylinder with PaintSurface). It isn't
  caused by this change and was left alone: it's the map's authoring.

## Live check (Studio playtests, CTF on TestingMap)

| | Before (9 bots) | After, first pass (20 bots) | After, + corner fix (20 bots, 90 s) |
| --- | --- | --- | --- |
| Search failures | 57-92 per bot | 0 | 1 in total |
| Search rescues (random 12-stud walks) | ~90 per bot | 2 in total | 4 in total |
| Bots > 40 studs from their start | few, all near spawn | 20 / 20 | 20 / 20 |
| Studs walked per bot | - | 630-1 100 in 45 s | 1 350-2 556 in 90 s (median 1 805) |
| Stuck hops (all bots) | - | 509 in 90 s | 108 in 90 s |
| Bot tick | avg 3.9 ms, 18 % over budget | avg 5.2 ms, 52 % over budget | avg 3.4 ms, p95 4.5 ms, 14 % over budget |

Capture the Flag: bots take, carry, drop and return both flags; one bot jumped onto the enemy flag platform via
the 6-stud step; team 1's bots captured once (score 1-0) within the first 60 s.

Rotation: the TestingMap round spawned 10 bots per team (20 bots, the human in the lobby). A deploying human
replaces a bot (RotationRules), so the match stays at 20 combatants.

Final copies of the edited scripts are in `new/` (checksums (h*31+byte) mod 2^32 at hand-off: NavGrid 4236743113,
NavBuilder 943519545, Navigator 431465875, PathFinder 319982151, BotBrain 1338605182, BotService 511046789,
RotationMachine 448801796, RotationConfig 1550955262, BotConfig 2125145970).

## Not done

- Bots don't plan routes over the JumpBoost pads, so the upper decks (y 152-183) stay player-only. The pad
  launch itself was handed to a separate task (reference/jump_pads).
- The bot tick budget (BotConfig.Tick.BudgetMs 4, ARCHITECTURE §13) was set for 10 bots; at 20 it runs
  ~3.4 ms on average and goes over on ~14 % of ticks (optional work deferred to the next tick).
- MapValidator's 23 geometry errors on TestingMap (z-fighting overlaps, a Cylinder) are the map's own.
