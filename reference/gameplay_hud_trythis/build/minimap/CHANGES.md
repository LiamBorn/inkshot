# Trythis round minimap: MinimapView round mode (2026-10-19)

Part of the Trythis HUD build (`../CONTRACT.md`, minimap agent). The request: make the Figma "Trythis" HUD live with
the recommended picks; this part is the **round, player-centred, heading-up minimap content** for `../../PLAN.md` §4
P2-P6 with D9 ★A (heading-up, you in the middle), D10 ★ (enemies as today, as diamonds) and D11 ★ (CTF flags added).

Nothing changes live until the lead swaps the Trythis template in: the round mode only runs under a card that says
`MapStyle = "Round"`. Under today's template (no `MapStyle`) the card mode runs exactly as before (same code path).

## What the round mode does

| Plan | Built |
|---|---|
| D9 A / P2 | Player-centred and heading-up: the circle shows a radius around you, panned so you sit in the middle and turned so the camera's facing points up; the heading eases with a 0.12 s time constant (the short way round). Your arrow (the Figma dart, white 17.3 x 19.2 with a #0A0712 2 px outline) and the white 16 % view cone (61.4 x 42.2) are fixed in the middle. |
| Zoom | View radius = **36 % of the map's shorter side, clamped to 56..100 studs**: **TidewaterPlaza 72 studs** (144 across the 224.6 px circle = 1.56 design px per stud), **TestingMap 98 studs** (196 across = 1.15 px per stud). Both maps frame the same share (72 % of their width). Override per card: attribute `MapRadius` (studs). |
| Markers upright | Teammates: 11.5 px dots in their ink with a white 2 px outline; off the circle they ride the rim (99 of 112.3 px) at 70 %. Enemies: 13.4 px diamonds in their ink with a #0A0712 1.5 px outline, shown as today (swimming ones are not sent by MapController), not drawn beyond 104 of 112.3 px. Pads and Super Jump marks as today (they ride the map; they are round). |
| P3 | A teammate that disappears (splatted) leaves an X (white over a dark edge) that pops 1.4 -> 1 in 0.2 s, holds to 1.2 s and fades over 0.8 s. A teammate that comes back pops 0 -> 1.25 -> 1 (0.35 s) with a ring in their ink (0.6 s). Dots glide between the 20 Hz updates (tau 0.06 s; jumps over 40 studs snap). |
| P4 | An enemy that appears (surfaced) pings 0 -> 1.3 -> 1 (0.25 s) with a ring (0.6 s); one that disappears (dived) fades over 0.4 s where it was. |
| P5 | **Not built** (see "Not done"): the fresh-ink flash is not live anywhere. |
| P6 / D11 | Both CTF flags as markers in their team's ink (pole + pennant, 2 px outline), a beat every 1.2 s (x1.12). Off the circle a flag rides the rim (96 of 112.3 px) with a chevron pointing at it (the flag x0.8, 11 px inside). Taken: two ripples 0.18 s apart (0.6 s each), a x1.35 bump (0.3 s) and the taker's ink. |
| D9 B fallback | Card attribute `MapTurn = false`: north-up (the map never turns), you still in the middle; the arrow and cone turn to the camera's facing instead. Flips live. |

Events need identity across updates, so MapController now sends each dot's combatant id (`Dot.Id`, the only
MapController change). An update after 0.75 s without one (the HUD was hidden) only places markers: no stale X or pings.

### CTF flag data (reachable on the client, nothing invented)

- Positions: ObjectiveService's `FlagVisual` models under the active map: `Workspace.ActiveMap.ObjectiveRuntime.<ObjectiveId>`
  (attribute `TeamId`; `Pole` = where the flag is: home, dropped, or riding the carrier, moved by the server every Heartbeat;
  `Base` = its stand).
- Status / carrier: `InputController.FlagCarry` already folds every `ObjectiveUpdated` payload (`Status`, `CarrierId`);
  MinimapView reads `FlagCarry.Inspect().Flags` (required lazily, only once a flag exists, pcall'd). Without a state yet,
  a pole more than 3 studs from its stand counts as carried. A carried flag takes the carrier's team ink (record
  `TeamId` -> PaintOwners / Teams colour), else the other team's (only enemies take a flag).
- Pure reader `MinimapView.flagsFrom(folder, states, inkOf, teamOf)` (specced on a detached folder). Live risk: the
  place has StreamingEnabled; on these small maps the flag parts should be streamed in, but a streamed-out Pole drops
  that flag from the map until it streams back.

## Code (checksum = (h*31+byte) % 2^32; all pushed with gen_push.py, `match, compiles`)

| Script | Before (bytes / sum) | After (bytes / sum) | What |
|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.MinimapView` | 8095 / 4241665423 | **56414 / 2502146151** | round mode (above); the card mode moved into `cardUpdate` unchanged |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController` | 71380 / 3648160 | **71542 / 2380569689** | one line: `Id = record.Id` on each minimap dot (+ a comment) |
| `ServerStorage.Tests.Hud.MinimapRound.spec` | new | **23461 / 3494837206** | 17 cases (below) |

Unchanged (read only): `MapController.MapProjection` 5013 / 2766848855, `TurfRaster` 23883 / 4268616066, `JumpMarkers`
18196 / 2467937157, GameplayScreen 220596 / 3622858290, MatchHud 124669 / 1600590918, `Tests.Hud.HudPolish.spec` 67455 /
1648279615, `Tests.SuperJump.Map.MapHelpers.spec` 15125 / 1379929079. Local copies: `code/` (as pushed), `pull/` and
`before/` (as found), `ref/` (read-only sources). Push: `push.json` -> `push_dry.lua` (5262 / 1087915300, dry run passed)
and `push.lua` (5263 / 2147001659).

New public bits on MinimapView (additive): `Dot.Id?`, `MinimapFrame.Flags? / CameraLook? / Now?` (specs and benches;
MapController sends none of them), `view:Step(now?)` (the frame step; live it runs from the view's own RenderStepped
while the card is on screen), `view:Inspect()`, `MinimapView.Round` (every motion number), pure helpers `autoRadius`,
`wrap`, `rotate`, `rim`, `pop`, `bump`, `toCircle`, `flagsFrom`.

### How it is built (native, no pictures, no asset ids)

`InkMinimap` (root, mounted by GameplayScreen:MountMinimap into `MapClip`) > `Round` >
- `Map` > `Heading` (turns about the middle, in 0.25 degree steps) > `World` (a **nested CanvasGroup**: the TurfRaster run
  view + pad discs; panned by Position) and `MarkLayer` (plain Frame beside it: Super Jump marks, which pulse every frame);
- `Markers` (upright, not under `Heading`): `Mate1-12`, `Foe1-12`, `Splat1-12`, `Flag1-4` + `Chevron1-4`, rings;
- `Fixed` (cone + arrow; turned only in north-up).

Triangles (cone, dart halves, pennants, chevrons) are a CanvasGroup masked by one hard-edged UIGradient holding a Frame
masked by another (UIGradient turns in the box's pixel space and spans its corners' projection, measured in Edit); the
outlines are the same shape grown 1 px behind the fill shrunk 1 px. Outlines are UIStrokes the view scales with the
circle itself (no `BaseThickness`, so the HUD Scaler leaves them alone; UIStroke does scale with UIScale, measured).
Writers skip unchanged values and glides land on their targets, so a still scene writes nothing (specced): anything
written inside the MapClip makes the CanvasGroup redraw.

## What the lead's template must carry

- `Screen.Minimap` with attribute **`MapStyle = "Round"`** (optional: `MapTurn = false` for north-up, `MapRadius = <studs>`).
  The view finds the nearest ancestor of its root that has a `MapStyle` attribute.
- `Screen.Minimap.MapScreen.MapClip` a **CanvasGroup** made round with a `UICorner` (0.5) (MountMinimap mounts there at
  full size). Your draft `Drafts.GameplayHUDScreen_Trythis` has exactly this (checked read-only), plus `MapScreen.Ring`
  and `Reveal` (yours; untouched).
- The ScreenGui **`ZIndexBehavior = Sibling`** (your draft is). Under `Global`, CanvasGroups draw like Frames: no circle
  clip, no group transparency, no gradient masks (measured in Edit), and the turned map would spill out of the circle.
- No asset ids: everything is native.

## Performance (Edit-mode benches in a shared, busy Studio: indicative, not a device measurement)

Studio drew the Edit viewport at ~15 fps; numbers are Stats.RenderCPUFrameTime per drawn frame on this Mac.

| Bench (script, result file) | Finding |
|---|---|
| `bench_ab.lua` -> `bench/ab.txt`, runs in a plain Frame (3000 runs) | still 3.24 ms; any change inside the MapClip (a marker move, a turn, a pan) redraws all 3000 runs: +2.0 ms (marker +1.96, turn +2.01, pos pan +2.04, rotation-pair pan +2.89) |
| `bench_ab_canvas.lua` -> `bench/ab_canvas.txt`, runs in a nested CanvasGroup | still 4.14; marker +0.12, turn +0.26, pos pan +0.30, rotation-pair pan +0.79 |
| `bench_ab2.lua` -> `bench/ab2.txt`, paired (5 rounds, cost = median of per-round differences, map reaching off screen) | Frame build: marker +2.18, turn +1.33, pos +1.17 ms. **Canvas build (shipped): marker +0.33, pos +0.12, turn +1.08 ms** (noisy: rounds +1.08 / +0.72 / -3.28 / +5.54 / +1.45) |
| `bench_cpu.lua` -> `bench/cpu.txt` (Lua cost on the shipped build, 200 updates, turning 90 deg/s + walking, 9 dots, 3000 runs) | round Update **0.10 ms avg / 0.45 ms p95** inside a ScreenGui (0.93 ms detached), the frame step alone **0.06 ms**; card-mode Update 0.03 ms |
| `bench_canvas.lua`, `bench_canvas2.lua`, `bench_round.lua` | early runs; forced-layout reads (set, then read a run's AbsolutePosition) gave contradictory numbers (a Position pan 0.002 to 1.8 ms, rotations 0.001 to 6.3 ms) and do not reflect the frame loop; kept for the record only |

Decisions taken from it: the turf sits in a **nested CanvasGroup** (its texture is reused while it only turns / pans,
so the 3000 runs redraw only when the ink changes, at most every 0.15 s while painting), panned by **Position** (a
rotation-pair pan that avoids any layout was built, verified pixel-identical (`probe_rotpan.lua`) and dropped: it cost
more), turned in 0.25 degree steps; Super Jump marks outside the nested group. Today's card redraws its whole MapClip at
20 Hz (markers move inside it); the round map redraws the outer MapClip every frame while anything moves, but that redraw
is now ~0.1-0.3 ms instead of ~2 ms.

**Fallbacks:** `MapTurn = false` (north-up: no turning, so the ~1 ms turn cost goes; pans and markers stay cheap), or
`MapStyle` removed / the old template (today's card). A real-device number (phone) is still owed: measure in the lead's
playtest (MicroProfiler, or `Inspect().Stepping` + frame times with MapTurn on / off).

## Specs

`Hud/MinimapRound` (new, 17): card fallback without `MapStyle = "Round"`; switch on and back (raster moves into the
nested `World` CanvasGroup and back, root clip off / on); zoom rule + `MapRadius`; centring maths (your map point at the
middle, another point where the turned frame draws it, toCircle agrees, 30 studs = 30/144 widths); heading-up (facing ->
up, tau 0.12 s easing, the short way through 180); upright markers (only `Heading` turns, diamond 45 degrees, outlines
the view's own); rim clamp (teammates at 70 % on the rim, enemies beyond it dropped); P3 splat X (1.4 -> 1, hold 1.2 s,
fade 0.8 s); P3 respawn pop + ring; P4 surface ping + dive fade + re-surface; fresh gap / no ids = no events; P6 flags
(ink, beat, rim + chevron, taken = ripples + bump + taker's ink, cleared); D11 data (`flagsFrom`: status inference,
FlagCarry state, carrier team, junk ignored); north-up (`MapTurn = false`, live flip); dead arrow hidden; still scene
writes nothing; pure helpers.

| Filter | Before | After |
|---|---|---|
| `Hud/MinimapRound` | n/a | **17 / 0 / 0** |
| `Hud/HudPolish` (incl. the card's "letterboxes ... or stretches with Fill") | 22 / 0 / 0 | **22 / 0 / 0** |
| `SuperJump/Map/MapHelpers` | (in the 85 below) | **19 / 0 / 0** |
| `SuperJump/Map/TurfRaster` | (in the 85 below) | **4 / 0 / 0** |
| `SuperJump/Map` (whole folder, baseline) | 85 / 0 / 0 | not re-run (62 s of blocking; MinimapView is not loaded by its other specs, MapController by none) |

Run through `run_specs.lua` (its own thread; results POSTed to `bench/specs_*.txt`), and before the push
`prepush_specs.lua` ran the spec against the build copy: 17 / 0.

## Verified in Edit (throwaway Sibling ScreenGuis in StarterGui, Archivable = false, destroyed right after)

- `preview_round.lua` over the REAL TidewaterPlaza turf (detached map clone, real TurfGrid with 259 ink splats,
  TurfRaster "Runs" view, 2280 runs), at 2x and 1x: heading-up at 35 degrees (`captures/round_heading_up.png`), the events
  0.14 s in (splat X, respawn ring, surface ping, flag taken: `captures/round_events.png`), north-up
  (`captures/round_north_up.png`).
- `preview_template.lua`: the pushed module mounted (as MountMinimap does) in a read-only clone of the lead's
  `Drafts.GameplayHUDScreen_Trythis.Screen.Minimap` (MAP pill, M cap, Outline, Ring): `captures/round_in_trythis_card.png`
  and the x3 crop `round_in_trythis_card_x3.png`.
- Shape probes (`probe_shapes.lua`, `probe_rotri.lua`): dart and cone exact, no seam; gradient triangles keep their shape
  under turned ancestors and inside the MapClip.
- Not checked live: no playtest (contract: only the lead playtests).

## Rollback

Template-only: the round mode runs only under `MapStyle = "Round"` (rollback = the lead's template swap). North-up
without code: `MapTurn = false` on `Screen.Minimap`. Code revert if ever needed: push `before/MinimapView.lua`
(8095 / 4241665423) and `before/MapController.lua` (71380 / 3648160) with `expect` = the After sums above.

## Not done / open

- **P5 fresh ink is not live**: `PlayerConfig.SuperJump.Map.FreshInkFlashTime = 0.45` exists but nothing reads it (script
  grep); TurfRaster refreshes ink without a flash, and MinimapView cannot tell fresh paint from run re-layouts (run slots
  are reassigned per row). Building P5 (flash white 0.45 s, grow in from x0.6) means TurfRaster marking newly claimed
  pixels in `refreshRows` and redrawing their runs during the flash. TurfRaster has no owner in the contract: lead's call.
- P1 (circle springs in, clockwise sweep, M / MAP drop) and P7 (M press, fly to the big map) are the card's own motion:
  lead (the draft already has a `Reveal` sweep).
- A device-side performance measurement (see Performance).
- A live CTF look at the flags (the data path is specced on a detached folder; the live ObjectiveRuntime / FlagCarry
  reads are only exercised in a match). StreamingEnabled note above.
- Splats show an X for any teammate whose dot disappears (a teammate leaving the match also gets one); enemies that
  disappear fade (dived or splatted alike), as the plan's P4.
