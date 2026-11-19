# Top 3 build — the stage (t3-stage), 2026-10-21

The Top 3 mode of `MatchHud.MatchEndShow` (build/CONTRACT.md "Stage"; PLAN.md §5 A1-A7 + C1-C4, §9 M3 / M5 / M6,
§10). Nothing changes on screen until the lead's swap: the mode runs only when RoundEnd passes `Style = "Top3"`
(MatchEndConfig.LineupStyle "Top3"). Without it every call is today's line-up: of the old code only three lines changed
(the `EnterArgs` type, `PrepareLineup`'s signature, and `Step`'s line-up branch now also routes to the Top 3).

## Scripts (WIP, pushed with gen_push.py checksum guards; `before/` and `after/` are exact copies)

| Script | Before (bytes / checksum) | v1 (first push) | Now (v2: base forcefields hidden) |
|---|---|---|---|
| `…UIController.MatchHud.MatchEndShow` | 46832 / 2277088797 | 69205 / 1439467884 | **71715 / 1035844326** |
| `…MatchHud.Models.Top3Stage` (NEW, the pure maths) | — | 16137 / 3509344812 | (same) |
| `ServerStorage.Tests.MatchEnd.MatchEndShow.spec` | 23213 / 266371382 | 42484 / 3360677695 | **44850 / 3106318534** |
| `ServerStorage.Tests.MatchEnd.Top3Stage.spec` (NEW; made with multi_edit as `Top3StageSpec`, renamed) | — | 21093 / 3113346177 | (same) |
| `Models.Lineup`, `Lineup.spec`, `LiveHidden.spec` | unchanged: 11130 / 4115809495, 10976 / 2438104968, 6208 / 1021799127 | | |

Copies: `before/`, `after_v1/`, `after/` (now). Diffs: `MatchEndShow.diff` / `MatchEndShow.spec.diff` (before → now;
no old spec case changed, the shared rig now also passes a recording `Effects` table and a `LowQuality` switch that
stays off) and `MatchEndShow_forcefields.diff` (v1 → v2). v1 went in with `push.json` (port 8964); its call lost the
connection mid-way but its thread finished, and every checksum was re-read afterwards and after the app restart. v2
went in the same way (checksum-guarded, live = v1 first, one ChangeHistory recording, `task.spawn` + an attribute for
the result). Server stopped.

## What the Top 3 mode does

- **API** (contract): `PrepareLineup(entries, colors, { Style = "Top3" })` builds `Top3.Count` puppets (the MVP's is
  reused for rank 1 as before); `Enter("Lineup", { CardPoints, Viewport, Style = "Top3", Spot })`;
  `Step("Lineup", l, dt, reduced)`; NEW `FeetPoints() -> { Vector2? }`; new option `Effects` (the landing ink; `false` =
  none; default ProjectileRenderer's ink API on a running client, looked up lazily, so requiring stays side-effect free).
  `Inspect()` gains `Style` and `Top3 { Source, Spot, SpotCFrame, Heading, Count, Stand, Phases, Lands, EndCamera,
  EndFov, StartScale, Cards, Ink }`.
- **The spot**: `Shared.Maps.Top3Spots.find(map, Spot)` (pcall'd require; a local copy of the same lookup when the module
  is absent): its CFrame and its `Fov` attribute. No / unknown / disabled spot: rank 1's team pad facing the map centre,
  the Top 3 end camera turned through `MatchEndShow.Headings` to the first view that sees the stage and every player
  (`Source "Pad"`, `Heading`).
- **Stand points**: each player stands on the ray of their plate's card point (GUI px + the measured GUI origin) from the
  END camera, refined onto the real floor along that ray (today's `Lineup.place` + `standing`), so at the end pose the
  feet project onto the cards; everyone faces the end camera (the side players turn ~24°). No card points: the
  formation's own points (`Top3Stage.designCards`: on 16:9 they are the Figma anchors within 0.3 px).
- **Camera** (C1-C4, `Top3.Camera`): spot frame × orbit × (Side, Height + up, Back + back) × pitch. Push-in from
  (StartBack, StartUp, StartOrbit, StartFov, StartPitch) over PushTime, in-out cubic; then the drift
  `DriftDegrees · sin(DriftRate · (l − PushTime))` round the spot; the 1st's landing kick (Kick studs shaking off over
  KickTime, in the camera's right / up). No depth of field. A spot's own Fov keeps the start's widening.
  **Clearance**: the push-in's start offsets are brought in (scale 1 / 0.7 / 0.4 / 0, `Source "…+Closer"`) when the
  path from the stage to the camera crosses geometry or visible non-queryable parts (MatchEndShow's `freeFraction`).
- **Drop-in** (A1-A3): parked until `Land[r] − FallTime`; falls `FallHeight · (1 − u²)` studs (accelerating) in
  `SetState(KidAir)`; at `Land[r]` `SetState(KidGround)` on its stand point: the display puppet's animator detects the
  landing from the anchor's own fall speed and plays its landing squash + crouch (no new pose code).
- **Landing ink** (`Top3Stage.landingInk`, the teleport VFX numbers from `ShotVfxConfig.SuperJump` /
  `PlayerConfig.SuperJump.MarkerRadius`): from `Land − MarkerLead` the marker (Field "JumpMarker" every frame + a
  "JumpRipple" swirl every PulseEvery.Launch); during the fall the "SuperJump" trail (CarryInk), "JumpTrail" teardrops
  every DropsEvery studs and "JumpGoo" drips every GooEvery; at `Land` DropInk + the big splat (LandSize) + the glob
  ring (MarkerRadius) + a ripple, all in the puppet's team ink; the 1st's marker / splash / ring × `BigLanding` 1.35.
  On the part clock: one-shots fire when crossed, a late first Step (a late joiner) skips the past ones; `Leave()`
  drops a trail still in the air.
- **Clips** (A4-A7, `Top3.Clips`): from `Land + ClipDelay` (0.42 s, after the landing squash): 1st `Cheer` handed to
  `Victory` ClipOverlap (0.38 s) before Cheer ends — Cheer's 4th beat (both arms up, no hop) meets Victory's first
  frame, so no gun-ready snap between them; Victory loops as the hold. 2nd `Inspect`: `PlayAction("Inspect",
  { Elapsed })` every frame on the part clock (the arm motion) + `SetWeaponOffset(InspectMotion.sample(e).Gun)` (the gun's
  turn: CharacterVisualController applies the animator's inspect turn to LIVE puppets only), `InspectEnd` + offset
  cleared after 3.0 s. 3rd `Wave` (2.4 s). After its clips (not a Victory): gun-ready with `Top3.Sway` (±1.5° at
  0.22 Hz, a phase per rank), eased in over SwayIn 0.6 s.
- **FeetPoints**: per rank, the GUI px of the stand point (+ the fall height while falling) through the pose the last
  Step wrote, minus the GUI origin; nil while parked before the fall or behind the camera; `{}` outside the Top 3.
- **Reduced motion**: the end pose from the first frame, no drift or kick, no fall (each appears on its spot at its
  landing), no flight trail, no sway. **Low quality** (contract rule 9): no camera kick, no glob ring, no ripples, no goo
  drips, the splat under ShotVfx's big-impact size (5.5).
- **Base forcefields** (v2, the lead's go on finding 1 option d): from the Top 3's Enter to Leave the map's team base
  forcefield panels (`Shared.Maps.BaseFields.Collect(map).Panels`; zones excluded) get `LocalTransparencyModifier = 1`
  on this client (never replicated). Each panel's own value comes back at `Leave()` (the interrupted show's path too),
  at an Enter of another part, or at once when the Top 3 finds no stage. Meanwhile the clearance checks
  (`freeFraction`: the push-in's start scale, the fallback's heading search, the sight lines) look through them. The
  10-09 line-up and the MVP shot never hide them and still treat them as walls. `Inspect().Top3.Panels` = how many are
  hidden. Measured on Tidewater with v2 (all 9 spots, private WorldModel): every spot keeps its full push-in (start
  scale 1.0, `Source "Spot"`, no `+Closer`); 10 panels hidden during (both bases' Front / West / East / Back / Top; the
  two BaseZones left alone) and all 10 back to 0 after `Leave()`. Not seen on screen yet (the playtest).
- **Optional `MatchEndConfig.Top3` keys** (fallbacks in `MatchEndShow.Defaults`, the existing pattern; add them to the
  config only to tune): `ClipDelay 0.42`, `ClipOverlap 0.38`, `SwayIn 0.6`, `BigLanding 1.35`. No other new key.
- Not used by the Top 3: today's `map.Showcase.LineupSpot / LineupCamera` markers (no map has them).

## Specs (Edit, `Filter = "MatchEnd"` only)

- Baseline before the push: 170 passed, 1 failed (MvpWinnerScreen long-name fit; not mine, gone on the next runs).
- `MatchEnd/Top3Stage`: **19 passed, 0 failed, 0 skipped** (spot space; end camera; 3/2/1-player formations on the Figma
  anchors; SecondSide Left; push-in / drift / kick / reduced / own FOV / StartScale; times and the fall; clips and the
  hand-over; sway; landing ink incl. late start, low quality, reduced, Stop; agreement with t3-spots' `Top3Spots`
  axes / toWorld / camera / stand).
- `MatchEnd/MatchEndShow`: 31 passed (17 old + 14 new Top 3 cases: the named spot and its rays, the spot's Fov,
  the pad fallback for no / unknown / disabled spots, a wall turning the fallback camera, the drop-in, the landing ink
  per rank, the clips, the sway, the camera, reduced motion, low quality, FeetPoints, Count + today's path untouched,
  Leave mid-fall).
- Whole `MatchEnd`: **266 passed, 0 failed, 0 skipped** (twice: after the push, and after the app restart against
  Top3Spots 22357 / 4090131166); against Top3Spots v3 (23589 / 3264697950): Top3Stage 19 / 0 / 0, `MatchEnd`
  **267 passed, 0 failed, 0 skipped**.
- v2 (base forcefields): one new MatchEndShow case (a team panel across the push-in's path: hidden from Enter, full
  push-in, exactly back to its own LocalTransparencyModifier 0.25 at Leave; a zone left alone; today's line-up leaves
  it; control: the same wall as plain decor still brings the push-in in). `MatchEnd/MatchEndShow` 49 passed (32 mine +
  17 MatchEndShowcase); whole `MatchEnd` **268 passed, 0 failed, 0 skipped**.

## Edit-mode capture + preview recipe

- `captures/top3_stage_AlphaStage_l2.6.jpg`, `captures/top3_stage_AlphaPalm_l2.6.jpg`: Tidewater copies with the real
  stage code driving Mannequin stand-ins (no poses, no ink), the 3rd-left / 1st-centre / 2nd-right composition of the
  Figma frame, everyone facing the end camera. (CVC display puppets can't be built in Edit.)
- Recipe: paste `preview_top3.lua` into execute_luau (Edit); it builds the map copy 3000 studs aside (non-Archivable),
  steps the show to `L`, marks FeetPoints in a ScreenGui, and returns the stand points. Capture with screen_capture's
  `camera_position` / `look_at_position` set to the pose it reports (`Inspect().Pose`), because other sessions move the
  shared Edit camera; set `CLEANUP = true` and run it again to remove everything. A full-screen opaque preview GUI of
  another session hides the 3D view.

## Findings for the lead

1. **(Resolved in v2: the lead chose option (d), see "Base forcefields" above.)** As found with v1: **the stage spots
   got no push-in.** On Tidewater (all 9 spots run in a private WorldModel): AlphaStage / BravoStage
   start scale **0**, AlphaKiosk / BravoKiosk **0.4**, the other five 1.0. Their push-in path crosses a base forcefield
   panel (ForceField material): the stages' end cameras stand inside the base (z −144.1, the panel
   `TeamForcefields.<n>.Forcefield_Front` at z ±140.4) with the start pose outside it; the kiosks' start poses fall
   inside the base, behind `Forcefield_East` (x ±35.6). Raycasts miss these panels (CanQuery off), the clearance check
   counts them as visible walls. Also (t3-spots' captures, and `captures/top3_stage_AlphaStage_l2.6.jpg`): from inside
   the base the stages' end shot has `Forcefield_Back`'s stripes filling the top ~40 % of the frame.
   Options: (a) keep (safe, no fly-through); (b) let the Top 3 push-in pass through ForceField-material panels (a few
   lines in MatchEndShow's `startScale`, Top 3 only); (c) t3-spots moves those spots; (d) t3-spots' suggestion: hide
   the map's `TeamForcefields` panels on this client while the Top 3 is on (`LocalTransparencyModifier = 1`,
   client-only, never replicated, back at `Leave()`; like the live puppets) and leave them out of the clearance check:
   it clears both the back-panel stripes and the stage / kiosk push-ins. (d) changes the look beyond the plan, so it
   waits for the lead's / the user's OK; it is a small MatchEndShow change plus a spec case.
2. **The 2nd's twirl is the gun inspect** (lift, show a side, flip, turn, back: 3.0 s). On a display puppet the gun
   turns about its middle (SetWeaponOffset), not in the hand (the live inspect pivots at the grip): the handle can
   drift off the hand by ~0.6-0.9 studs mid-flip. Judge it live from the show camera; a dedicated twirl would need a
   KidPoser / CVC change (not in my scope).
3. **The landing squash** comes from the animator's own landing detection (fall speed ~160 studs/s at touchdown, full
   amplitude). Below ~12 fps a frame's fall can exceed CVC's TeleportDistance (14 studs): no squash then.
4. Victory snaps in (KidPoser has no emote blend); the Cheer hand-over is timed to make that invisible, the 1st is the
   only one that ever switches emotes mid-clip.

## What the lead must check live (playtest)

- The drop-ins 3rd → 2nd → 1st on a few spots: the KidAir fall pose, the landing squash, the marker / trail / splat in
  each player's ink (and the 1st's bigger one), the 1st's camera kick.
- The push-in on every spot, through a base's forcefield on the stages and kiosks, with the panels hidden while the
  Top 3 is on and back right after (also after an interrupted show and on the next round).
- Cheer → Victory (no snap), the inspect as the twirl (finding 2), Wave → gun-ready sway.
- The plates riding on `FeetPoints` (t3-screen) at 16:9, 4:3 and a phone, with the real top-bar GUI inset.
- A 2-player duel and a 1-player round (no card points from the screen: the formation's own), a bot in the top 3, a map
  without spots (TestingMap / Starter*: the pad fallback + heading search), low graphics quality.

## Rollback

- Behaviour: `MatchEndConfig.LineupStyle = "Top5"` (RoundEnd then never passes Style "Top3"; the stage is today's).
- Only the forcefield hiding: push `after_v1/MatchEndShow.lua` + `after_v1/MatchEndShow.spec.lua` (expect = `after/`).
- Code: push `before/MatchEndShow.lua` and `before/MatchEndShow.spec.lua` back (expect = the `after/` copies), delete
  `Tests.MatchEnd.Top3Stage.spec` and `Models.Top3Stage` (nothing else requires it).
