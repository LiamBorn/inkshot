# Top 3 build: contract for the parallel sessions (2026-10-21)

The user (2026-10-21): "Studio is open, build this entire plan. 1. Import from figma into Roblox Studio 2. Make sure
everything is under the WIP Place owned by Night X Liam. If there is anymore recommendations please do it" — then
"Open up multiple chats/worktrees to speed this up".

- Plan: `reference/top3_show/PLAN.md` (§3 timeline, §4 F1-F13, §5 A1-A8 + C1-C4, §6 R1-R5, §7-§8 data, §9 M1-M8, §10
  edge cases, §12 D1-D23). **Every ★ pick is chosen (user, 2026-10-21): build those.** Owner picks: no drips on the goo
  plate; 2nd right / 3rd left as drawn (switch `MatchEndConfig.Top3.SecondSide`); LOBBY + XP strip unchanged.
- Motion reference: the mock-up `reference/top3_show/preview/src/plates.js` (plate timings and curves, the exact
  numbers), `src/poses.js` (clips), `src/stage3d.js` (formation + landing ink), videos in `reference/top3_show/videos/`,
  page https://claude.ai/artifact/C5MavM2SbKrTNLdN79bb7J.
- Code map: `reference/top3_show/code_map/MAP.md` (A-I). It matched the live code exactly on 2026-10-21 (every
  checksum below equals the map's).
- Studio: place **WIP** (116196356143708, group 342089293 "NightKillerYT X LiamBorn"), studio_id
  `f25a5253-f018-42e7-afd6-ff40cae8f61e` (re-check with `list_roblox_studios`). Load the Studio tools with ToolSearch
  `select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__search_game_tree,mcp__Roblox_Studio__get_console_output,mcp__Roblox_Studio__screen_capture`.
- Read first: the memory note `wip-place-codebase.md` (FreshRequire, TestRunner, MCP limits) — it is in
  `~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/`.
- Skills: `~/.claude/skills/roblox-ui-go-live` (gen_pull / gen_push / serve.py / dispatcher + spec templates /
  `scripts/studio/run_tests.lua`, `references/gotchas.md`, `references/binder-patterns.md`) and
  `~/.claude/skills/figma-roblox-ui-import`.

## Sessions and ownership (Studio scripts and instances; nobody edits another's)

| Session | Owns (may edit / create) | Record |
|---|---|---|
| **lead** (coordinator) | `Shared.Config.MatchEndConfig` (pushed, see below); `MatchHud.RoundEnd`; `MatchHud.Models.ResultsTimeline`; `Shared.Config.AudioConfig` cue lines if needed; the swap (`StarterGui.UI.Top5PlayersScreen` ↔ `Drafts.Top5PlayersScreen_Top5`); swap.lua / rollback.lua; `Tests.MatchEnd.ShowTimeline.spec`, `RoundEndShow.spec`, `Tests.AudioFX.CueMapping.spec`; the full suite; **every playtest** | `build/lead/CHANGES.md` |
| **t3-import** | the Figma import: NEW `StarterGui.UI.Drafts.Top3Screen_Import` + its uploaded pictures; Figma TEMP page (delete when done) | `reference/top3_figma_export/README.md` |
| **t3-screen** | NEW `MatchHud.Screens.Top3Screen` (the V2 binder); `MatchHud.Screens.Top5PlayersScreen` (becomes the dispatcher; today's binder renamed `Top5PlayersScreenV1`, source unchanged); NEW `StarterGui.UI.Drafts.Top5PlayersScreen_Top3` (the runtime template built from t3-import's draft); NEW `Tests.MatchEnd.Top3Screen.spec`; `Tests.MatchEnd.Top5PlayersScreen.spec` (retarget to V1 + the parked template) | `build/screen/CHANGES.md` |
| **t3-stage** | `MatchHud.MatchEndShow` (the Top 3 mode); `MatchHud.Models.Lineup` (add-only section) or a NEW `MatchHud.Models.Top3Stage`; `Tests.MatchEnd.MatchEndShow.spec`, `Lineup.spec`, `LiveHidden.spec`; NEW `Tests.MatchEnd.Top3Stage.spec` | `build/stage/CHANGES.md` |
| **t3-server** | `ServerScriptService.Server.Services.MatchService.MatchMachine` (**only** `_buildShowcase` and its helpers + the `MatchEnvironment` type block); `MatchService.Environment`; `Shared.Types.Match`; `MatchHud.Preview` (the fake Showcase); `Tests.MatchEnd.MatchEndShowcase.spec`; tests of the environment if any | `build/server/CHANGES.md` |
| **t3-spots** | NEW `ReplicatedStorage.Shared.Maps.Top3Spots`; `Shared.Maps.MapConventions`; `Shared.Maps.MapValidator.StructureRules` (if needed); the NEW `Showcase/Top3` folders + spot parts in `ServerStorage.Maps.<Map>`; NEW `Tests.MatchEnd.Top3Spots.spec`; `Tests.Maps.*` only where the new folder must be known | `build/spots/CHANGES.md` |

**Peer build in the same Studio:** the FinalGameplayHUD lead ("Splatoon GameplayHUD animations and interactions",
session `local_cfe73bda-0778-4e16-a198-672ac8530ea0`; contract `reference/final_gameplay_hud/build/CONTRACT.md`) owns
`UI.GameplayHUDScreen`, `MatchHud.Screens.GameplayHUDNew*`, `MatchHud` (main module), `MatchHud.Store`,
`Shared.Types.Keys`, and in **MatchMachine** `HandleElimination`, `_resetStats`, `_timeUp`. We share only
MatchMachine: both sides edit it with `multi_edit` exact strings after a fresh read, never a whole-file push, and send
the other the new bytes + checksum after each edit (t3-server: message that session before and after).
**Nobody in this build edits `MatchHud` (main), `MatchHud.Store`, `Shared.Types.Keys` or any GameplayHUD file.**

**Second peer build:** the DeathScreenFinal lead ("Splatoon DeathScreen UI plan", session
`local_c555cc54-6ea1-4936-aea6-2de9bda73da2`; contract `reference/deathscreen_final/build/CONTRACT.md`) owns
`MatchHud.Screens.SplattedScreenV2`, `MatchHud.KeyHints`, `MatchHud.RespawnFlow`, `MatchHud.Models.LobbyLeave`,
`Shared.Config.CameraConfig`, `RotationService`, `Tests.Hud.SplattedScreenV2 / SplattedScreen / RespawnGrace / DeathFlow /
DeathLeave`, `Tests.InputCamera.DeathCamRig`, `StarterGui.UI.SplattedScreen`, `Drafts.SplattedScreen_*`, and the **Death**
scene of `MatchHud.Preview`. We share only **`MatchHud.Preview`**: t3-server edits the fake **Results** Showcase only,
with `multi_edit` exact strings after a fresh read, and messages that session before and after with bytes + checksum.
Nobody here touches `Tests.Hud.DeathFlow.spec` (the Top 5 screen keeps its name, so its bind order stays).

## Rules for everyone (one shared Studio, no git)

1. **Pull before you edit; checksum every push.** Use the go-live skill's `gen_pull.py` / `gen_push.py` (`expect`
   = your pulled copy) or `multi_edit` with exact strings for small edits. Never overwrite a script that changed since
   your pull: re-pull and merge. Keep `before/` and `after/` copies + `name bytes checksum` lines in your CHANGES.md.
   Checksum = `(h*31 + byte) % 2^32` over the Source.
2. **Never start or stop a playtest.** Only the lead playtests (lock dir `reference/admin_dashboard/build/.playtest_lock`,
   shared with the peer build). If Studio is in Play mode, only read (`script_read` / `script_grep`) and wait.
3. **Specs:** run only filtered specs for your area (`Filter = "MatchEnd/Top3Screen"`, `"MatchEnd"`, `"Maps"` …)
   through `~/.claude/skills/roblox-ui-go-live/scripts/studio/run_tests.lua`, never the full suite (the lead runs it).
   A failure in someone else's area: tell its owner / the lead (SendMessage), don't fix their file.
4. **ChangeHistory:** pair every `TryBeginRecording` with `FinishRecording` inside pcall.
5. **Local file servers:** your own port only: lead 8961, t3-import 8962, t3-screen 8963, t3-stage 8964, t3-server 8965,
   t3-spots 8966. Refuse a port that answers; stop yours when done. Headless Chrome (if you render anything): 9943-9949,
   refuse a port that answers.
6. **Load code in Edit mode through FreshRequire** (`loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new():Require(m)`).
7. **Don't write memory files and don't edit PLAN.md** (the lead does). Don't flip `MatchEndConfig.LineupStyle` (the
   lead flips it at the swap).
8. When you finish, end with a short report: what changed (script, bytes, checksum), specs run (pass / fail), what the
   lead must do or check live. Questions or blockers: SendMessage to the lead session ("Top 3 lead").
9. Low quality (`SavedQualityLevel <= 3`, MatchEndShow's `LowQuality` option): no 3D droplets, shock ring, camera kick,
   gold glow or sparkles.

## Interfaces

### Config (lead; LIVE in Studio: `Shared.Config.MatchEndConfig`, 7112 bytes, 3383386535)
`MatchEndConfig.LineupStyle = "Top5"` (the lead sets `"Top3"` at the swap) and `MatchEndConfig.Top3`:
`Count 3` · `Land = { 2.0, 1.3, 0.6 }` (part time l of rank 1, 2, 3's landing) · `MarkerLead 0.55` · `FallTime 0.42` ·
`FallHeight 34` · `PlateDelay 0.05` · `ButtonsAt 1.2` · `ExitAt 6.0` · `FeetDown 40` (design px under a plate's top) ·
`Camera { Fov 50, Height 7.2, Pitch 9, Back 16.88, Side -0.21, StartBack 14, StartUp 5, StartOrbit -12, StartFov 56,
StartPitch 6, PushTime 1.6, DriftDegrees 2.2, DriftRate 0.35, Kick 0.35, KickTime 0.35 }` ·
`Formation = { [3] = {(0,0), (10.15,-6.24), (-10.0,-6.24)}, [2] = {(-3.74,0), (4.55,-6.24)}, [1] = {(-0.21,0)} }`
(Vector2 X = screen right, Y = spot Z toward the camera) · `SecondSide "Right"` · `Clips = { {"Cheer","Victory"},
{"Inspect"}, {"Wave"} }` · `Sway 1.5` · `SwayHz 0.22` · `FirstGlow true`. Ask the lead for a new key.

**Spot space** (everyone uses this): a spot is a CFrame whose Position is the 1st's feet on the floor and whose
LookVector (flattened) `F` is the way the three face (toward the camera). `right = Vector3.yAxis:Cross(F)` (screen
right as the camera sees it). A spot-space point (x, y, z) → world `spot.Position + right * x + Vector3.yAxis * y + F * z`.
End camera = at (Side, Height, Back), looking along `-F` pitched `Pitch` degrees down, FOV `Fov` (vertical).

### Part time and order (lead's RoundEnd; everyone)
`l` = seconds since the line-up part's reveal (today's `T − 14.10`). Rank r lands at `Land[r]`; its marker at
`Land[r] − MarkerLead`; it falls from `Land[r] − FallTime`; its plate is revealed at `Land[r] + PlateDelay` (plate time
p = l − that). LOBBY + XP strip at `ButtonsAt`. Plates dry at `ExitAt`. The vote cut at l 6.25 (lobby servers);
match servers cover at l 4.65.

### Data (t3-server → everyone)
- `Showcase.Spot: string?` = the chosen spot's name under `map.Showcase.Top3` (nil = none on this map → the fallback).
  Picked in `_buildShowcase` from `env.GetTop3Spots()` (weighted random, seeded per match, the last pick on this server
  for this map skipped unless it is the only one).
- `ShowcaseEntry.Lifetime: number?` = the player's lifetime splats AFTER this match (profile `Stats.Kills` now +
  `LifetimeAdd`); nil for bots / no profile. `ShowcaseEntry.LifetimeAdd: number?` = this match's credited splats
  (min(Kills, the per-match cap 200), 0 for a no-reward / Custom / Test match). On every Top entry (the Showcase keeps
  `TopCount` 5 entries so the V1 rollback still works).
- `MatchEnvironment` gains two OPTIONAL fields: `GetLifetimeSplats: ((combatantId) -> number?)?` and
  `GetTop3Spots: (() -> { { Name: string, Weight: number } })?` (implemented in MatchService.Environment with DataService
  and `Top3Spots.list(activeMap)`). Without them: no Lifetime, no Spot.
- `MatchHud.Preview`'s fake Showcase carries `Spot` (`"AlphaStage"` on Tidewater) and Lifetime / LifetimeAdd (one bot
  with nil), so the Edit previews and specs exercise them.

### Spots (t3-spots → t3-server, t3-stage)
- Folder: `ServerStorage.Maps.<MapId>.Showcase.Top3`, one **BasePart per spot**, named (`AlphaStage`, …): Anchored,
  CanCollide / CanQuery / CanTouch false, Transparency 1, Position = the 1st's feet ON the floor, front face (LookVector)
  = the way the three face. Attributes: `Weight` (number, default 1), `Enabled` (bool, default true), `Fov` (optional).
  Maps are cloned into `Workspace.ActiveMap` at their authored position, so the parts come along. CanQuery false keeps
  them out of every raycast (MatchEndShow's floor / sight rays included).
- `ReplicatedStorage.Shared.Maps.Top3Spots` (pure, no side effects): `FOLDER = "Showcase"`, `SUB = "Top3"`;
  `list(map) -> { Spot }` (enabled spots sorted by Name; `Spot = { Name, CFrame, Weight, Fov? }`); `find(map, name) ->
  Spot?`; `axes(cframe) -> (F, right)`; `toWorld(cframe, x, y, z) -> Vector3`; `camera(cframe, cameraCfg?) -> CFrame`
  (the end pose); `stand(cframe, count, secondSide?) -> { Vector3 }` (Formation, before the floor snap); `check(map, spot,
  count?, params?) -> { Ok: boolean, Issues: { string } }` (floor under each stand point within ±1.5 studs, clear sight
  from the camera to each head, camera not inside geometry, inside MapBounds).
- MapConventions knows `Showcase` (no validator warning; the strict Starter maps stay at 0 warnings).
- Tidewater in WIP is the original ×8/7 (Alpha deck z −156.8, top 8.8; Tower top 11.2; Kiosk_Alpha (79, 6.4, −150);
  Container_Alpha (−84, 5, −120); Planter_Alpha (41, 1.8, −67) + palm; BackWall_Alpha z −174.8): the mock-up's spot
  coordinates (Blender export) are NOT WIP's — place the 9 Tidewater spots on WIP's geometry and check each.

### Screen (t3-screen → lead, t3-stage)
- Template: t3-import builds `Drafts.Top3Screen_Import` (names below); t3-screen builds the runtime template
  `Drafts.Top5PlayersScreen_Top3` from it (+ clones of the live template's `Screen.LobbyBtn` and `Screen.XpStrip`, same
  place and look), gui attribute **`Version = "Top3"`**, `Enabled = false`, the live Top5PlayersScreen's ScreenGui
  settings. The lead's swap renames it `StarterGui.UI.Top5PlayersScreen` and parks today's as
  `Drafts.Top5PlayersScreen_Top5`.
- Import names (t3-import): `Screen > First / Second / Third` (the 375×208 place groups at their Figma spots: First
  (790, 791), Second (1277, 669), Third (303, 669)), each with `Plate { Goo (ImageLabel: Outline + Body + Bar + Waves +
  Bar Line + Gloss in one picture), Drop1..Drop5 (ImageLabels) }`, `Title { PlaceWord, PlayerName }`, `Splatters`,
  `Lifetime`, `Using { Label, Weapon }`, and `Screen > Version`. Texts are TextLabels (gradients as UIGradient, the 2 px
  #0A0A12 outline as UIStroke, the 1.5 px hard shadow as the import skill does it). No part named `Name`.
- Dispatcher `MatchHud.Screens.Top5PlayersScreen` → `Top3Screen` when the gui's `Version == "Top3"`, else
  `Top5PlayersScreenV1`. Same API as today (`Top5PlayersScreen.lua` header): `.new(gui, onLobby?)`, `:Prepare({ Entries,
  NameOf, LocalId?, Colors, Describe? })`, `:GetCardPoints() -> { Vector2 }` (GUI px, per rank: the plate's centre x and
  `FeetDown` design px below its top, scaled like the screen, at the rest pose), `:Render(l, reduced, xp?, feet?)`,
  `:GetButtons()`, `:Reset()`, `:Inspect()` (`Design = "Top3"`), `:Destroy()`. **New:** `feet: { Vector2? }?` per rank in
  the same GUI px space = where that player's feet are this frame (MatchEndShow:FeetPoints()); when given, the plate
  rides there (its anchor on the point); nil = its rest spot. Entries = `Showcase.Top[1..3]` (Lifetime, LifetimeAdd,
  WeaponId, Skin, Kills read here). Tier = `ItemRarity.of(skin or weapon)`; name = skin `ItemCatalog.Skins[s].DisplayName
  .. " " .. gun name` (D9) else `ItemCatalog.Items[w].DisplayName`. `SecondSide "Left"` swaps the Second / Third spots.

### Stage (t3-stage → lead)
- `MatchEndShow:PrepareLineup(entries, colors, opts?)` with `opts = { Style = "Top3" }` builds `#entries` (≤ 3)
  puppets; `:Enter("Lineup", { CardPoints, Viewport, Style = "Top3", Spot = showcase.Spot })`; `:Step("Lineup", l, dt,
  reduced)` runs the drop-ins, clips, camera (push-in, drift, kick), landing ink; NEW `:FeetPoints() -> { Vector2? }`
  (GUI px of each rank's feet for this frame's camera; nil while that rank is hidden before its fall). Without
  `Style = "Top3"` everything stays today's line-up. Spot: `Top3Spots.find(map, Spot)`, else today's pad fallback
  (spot = the pad top, F toward the map centre, the camera from Top3.Camera turned through Headings to the first clear
  view). Players stand on the rays of the card points from the END camera (today's `standing` / `Lineup.place`), so at
  the end pose the plates sit exactly on the Figma spots.
- Landing ink: the Super Jump marker / trail / landing splash (teleport VFX through ShotVfx / JumpMarkers) in each
  puppet's team ink.

### RoundEnd glue (lead)
When `LineupStyle == "Top3"` and the screen's `Inspect().Design == "Top3"`: Entries = `Top[1..3]`, `PrepareLineup(…,
{ Style = "Top3" })`, `Enter("Lineup", { …, Style = "Top3", Spot = Showcase.Spot })`, `top5:Render(l, reduced, xp,
show:FeetPoints())`; cues: LineupPop per plate at `Land[r] + PlateDelay` (3rd, 2nd, 1st), a landing cue per rank.
Otherwise today's path.

## Pulled sources (2026-10-21 13:56, before any change; `build/before/`)

| Script | Bytes | Checksum |
|---|---|---|
| MatchHud.MatchEndShow | 46832 | 2277088797 |
| MatchHud.Screens.Top5PlayersScreen | 32643 | 951645027 |
| MatchHud.RoundEnd | 33997 | 1401464898 |
| MatchHud.Models.ResultsTimeline | 21532 | 1309240916 |
| MatchHud.Models.Lineup | 11130 | 4115809495 |
| MatchHud (main; peer's) | 130801 | 2282628231 |
| MatchHud.Preview | 20856 | 684465220 |
| MatchHud.Bindings | 11962 | 390309547 |
| Shared.Config.MatchEndConfig | 4461 → **7112** | 2179970265 → **3383386535** (lead, Top3 block) |
| Shared.Types.Match | 11053 | 3981924921 |
| Shared.Types.Keys (peer's) | 19071 | 229143883 |
| Shared.Modes.MatchScore | 5459 | 2553079804 |
| MatchService.MatchMachine (shared with the peer) | 132203 | 3606091354 |
| MatchService | 25192 | 3801256076 |
| MatchService.Environment | 13877 | 641126319 |
| DataService | 16313 | 1148923537 |
| ProgressionService / .Progression | 11470 / 16556 | 3734052605 / 1039850368 |
| Shared.Maps.MapConventions / MapQuery / MapValidator / .StructureRules | 5009 / 6531 / 5235 / 3811 | 2068213598 / 3137896032 / 1907937298 / 3742281784 |
| CharacterVisualController | 79841 | 2108529781 |
| Shared.Characters.KidPoser / PuppetAnimator / EmotePoser | 18774 / 53132 / 6527 | 201539133 / 4025802440 / 1967981108 |
| Shared.Config.EmoteConfig | 10396 | 2628413683 |
| ProjectileRenderer.ShotVfx / Shared.Config.ShotVfxConfig | 87956 / 49367 | 3536379352 / 2987612854 |
| MapController.JumpMarkers / CameraController | 18196 / 45763 | 2467937157 / 1114629606 |
| Shared.Config.ItemRarity / ItemCatalog / UIController.Catalog | 6192 / 24253 / 12191 | 3791178021 / 229821537 / 3542973649 |
| Shared.Config.AudioConfig | 21608 | 3426547459 |
| UiScreens / UiScreens.ScreenPolicy / UI.SplatWipe | 27824 / 11388 / 18581 | 1843097722 / 1243448429 / 54102899 |
| Tests.MatchEnd.MatchEndShow / MatchEndShowcase / Top5PlayersScreen / ShowTimeline / RoundEndShow / Lineup / LiveHidden .spec | 23213 / 16484 / 23464 / 9725 / 15576 / 10976 / 6208 | 266371382 / 2823735821 / 3413600047 / 1590524822 / 3340542457 / 2438104968 / 1021799127 |
