# Match end build: what changed in WIP (2026-10-09)

The round-end show from [PLAN.md](PLAN.md): MVP shot → team bars → top-5 line-up, then the map vote. Interfaces in
[CONTRACT.md](CONTRACT.md). Built by the lead session and four helper agents (A data, B bars, C 3D stage, D
screens) in parallel, all edits made in Studio Edit mode with checksum checks ((h*31+byte) mod 2^32) before and
after every push. Local copies of every script are under `code/<area>/`, the sources they replaced under
`code/<area>/before/`.

Status: see "Go-live" at the end.

## How it plays

| T (s, from the Results phase) | What the player sees |
|---|---|
| −2.6 | TIME'S UP! / FINISH! (the old JudgingScreen's stamp, unchanged) |
| 0 – 0.3 | the goo wipe closes in (the viewer's ink) |
| 0.45 | the wipe opens on the MVP: their avatar with their main gun, background blurred, camera pushing in |
| 1.45 | the orange splash brushes in: "MVP: <name>", "Score: <n>" counting up (cue MvpReveal) |
| 5.25 – 5.55 | wipe |
| 5.7 | the team bars (JudgingMeterScreen) over the overview camera: "Judging...", both fills grow evenly while the numbers shuffle, "??" while the fronts jostle, the hit (drums), the fills crash, "<TEAM> WINS!", the loser dims, the totals strip |
| 10.8 – 11.1 | wipe |
| 11.25 | the top 5 standing on their cards (#1 in the middle): pull-back, cards pop in #5 → #1, award titles roll then change every 2 s, YOU, the XP strip, LOBBY (jingle Victory / Defeat / Draw) |
| 17.5 | the map vote |

Rollback: `ReplicatedStorage.Shared.Config.MatchEndConfig.Enabled = false` plays the old judge + results board
(RotationConfig.ResultsDuration back to 12 then). Results without a `Showcase` or a missing show module do the same.

## Lead

| Script | Before → after | What |
|---|---|---|
| `ReplicatedStorage.Shared.Config.MatchEndConfig` | new → 1175047012 → 830921208 (D's Mvp.Area) | every tunable of the show |
| `UIController.MatchHud.Models.ResultsTimeline` | 3020564772 → 4173405562 → 1309240916 | the show's schedule / frames / cues (`showSchedule`, `showAt`, `showCues`, `wipeTiming`, `meterTiming` with Suspense) |
| `UIController.MatchHud.RoundEnd` | 697345817 → 1792756742 → 1401464898 | plays the show on its clock: wipes (Manual + StepAt), stage swaps under the cover, screens, cues, guarded calls, interrupt = stage left; gamepad selects LOBBY once shown |
| `UIController.ViewModels.JudgeModel` | 4192122526 → 1954329988 | opt-in `Suspense` timing for score judges (shuffle, "??", reveal), `suspenseStart`, `suspenseBeats` |
| `UIController.MatchHud` | 2115475396 → 4292297976 | binds the 3 screens and MatchEndShow (modules loaded guarded), `wanted`, `ROUND_END_SCREENS`, LOBBY / results buttons, Inspect.MatchEnd |
| `UIController` | 3653609899 → 3107967487 | passes `Visuals = CharacterVisualController` to MatchHud |
| `UIController.MatchHud.Preview` | 1462228349 → 960157168 | the fake results carry a Showcase (Results / Ending scenes play the show) |
| `Tests.MatchEnd.ShowTimeline.spec` | new 2577817619 | 12 tests |
| `Tests.MatchEnd.RoundEndShow.spec` | new 167216881 | 7 tests (fake screens / stage, a real goo wipe on a detached copy) |
| `Tests.MatchEnd.JudgeSuspense.spec` | new 2813876995 | 6 tests |

## Helper A (data)

| Script | Checksum | What |
|---|---|---|
| `ReplicatedStorage.Shared.Modes.MatchScore` | new 2553079804 | 100·K + 50·A + 300·flags − 25·D (floor 0), tie order, rank (leavers out), mvp |
| `ReplicatedStorage.Shared.Modes.Accolades` | new 389111515 | the award list, `pick`, `describe`, weapon classes |
| `MatchService.MatchMachine` | → 3901006887 | `KillBonus.Best`, `_finishRows` → `_buildShowcase` (pcall'd), the MVP medal follows the Showcase MVP |
| `ReplicatedStorage.Shared.Types.Match` | → 3981924921 | ShowcaseEntry / ShowcaseTeam / Showcase, `MatchResults.Showcase?` |
| `ReplicatedStorage.Shared.Config.RotationConfig` | → 1027943750 | ResultsDuration 12 → 17.5 |
| `ReplicatedStorage.Shared.Config.MatchConfig` | → 1952296123 | PhaseDurations.Results 17.1 → 17.5 |
| Specs | MatchScore 3554168098, Accolades 3018682400, MatchEndShowcase 2558624493; fixed Match/SharedModes 3866970155, Match/MatchContext 2118381721, Modes/TurfWar/Integration/TurfWarLive 3936538033 | |

Note: the per-medal reward for "MVP" now goes to the match-score MVP, who can be on the losing team (D2).

## Helper B (bars)

| Script / instance | Checksum | What |
|---|---|---|
| `UIController.MatchHud.Screens.JudgingMeterScreen` | new 2315566671 | the binder (CONTRACT §7.1) |
| `Tests.MatchEnd.JudgingMeterScreen.spec` | new 1173038954 | 14 tests |
| `StarterGui.UI.Drafts.JudgingMeterScreen` | template | + Backdrop, LeftScore/RightScore.Unit, Meter.Splash, Totals.LeftTotals/RightTotals; Title.Label 1600 px, Value boxes 440 px; fill Art 9-slice (SliceHeight 161) |

At bind the markers move into `Meter` (LeftMarker / RightMarker) so both draw above both fills.

## Helper D (screens)

| Script / instance | Checksum | What |
|---|---|---|
| `UIController.MatchHud.Screens.MvpWinnerScreen` | new 185913078 | the MVP banner binder (CONTRACT §7.2) |
| `UIController.MatchHud.Screens.Top5PlayersScreen` | new 951645027 | the line-up binder (CONTRACT §7.3) |
| `Tests.MatchEnd.MvpWinnerScreen.spec` | new 2106387068 | 14 tests |
| `Tests.MatchEnd.Top5PlayersScreen.spec` | new 3413600047 | 21 tests |
| `StarterGui.UI.Drafts.Top5PlayersScreen` | template | PlaceN.Award {Title, Reason}, PlaceN.YouTag, Screen.LobbyBtn (ResultsScreen art), Screen.XpStrip {LevelUp}; attribute `MatchEndD` on each added part |
| `StarterGui.UI.Drafts.MVPWinnerScreen` | template | Title / Score widened right and left-aligned (`WasSize` / `WasPosition` / `WasAlignment` keep the old values) |

## Helper C (3D stage)

| Script | Checksum | What |
|---|---|---|
| `UIController.MatchHud.MatchEndShow` | new 2277088797 | the 3D stage (CONTRACT §8): display puppets, the MVP / line-up cameras, depth of field, live puppets hidden, exact restore in `Leave` |
| `UIController.MatchHud.Models.Lineup` | new 4115809495 | pure: card ray → floor placement, `aimAt`, `project`, `fitMvp`, `defaultCards` (matches WorldToViewportPoint / ViewportPointToRay within 0.0001 px) |
| `CharacterVisualController` | 3181709457 → 1914349572 | additive `SetLiveHidden(bool)` / `IsLiveHidden()` (live puppets stepped with a camera past the cull distance: a mid-swell puppet vanishes, a dead one stays dead), `GetAttachment` nil while hidden, Studio DevCommand "LiveHidden" |
| Specs | Lineup 2438104968 (14), MatchEndShow 266371382 (22), LiveHidden 1021799127 (4) | |

- No Showcase markers were added: the spawn-pad fallback places both shots on all three rotation maps for both
  teams (every foot on a floor, clear sight lines, card error 0.00 px, a wall 9–17 studs behind the MVP for the
  blur). Markers (`map.Showcase.MvpSpot` / `MvpCamera` / `LineupSpot` / `LineupCamera`) still override it.
- The line-up's puppets build one per Step during the MVP cover and the judge; the MVP's puppet at `Enter("Mvp")`
  (about 15–25 ms, under the cover).
- A `MatchEndGuiProbe` ScreenGui in PlayerGui (from `PrepareLineup` to `Leave`) gives the GUI → viewport offset.
- Optional tunables with defaults in `MatchEndShow.Defaults` (Stage: FrameHeight 6, EyeHeight 2.6, MvpTurn 25,
  VictoryTime 0.95; Lineup: Distance 16, Height 6.5, Sway 1.5, SwayHz 0.22).

## Go-live (lead)

One push, every live checksum checked first (ChangeHistory had no free recording, so there is no single undo
step: roll back with the "before" copies in `code/lead/before/`):

| Script / instance | Before → after | What |
|---|---|---|
| `StarterGui.UI.MVPWinnerScreen`, `JudgingMeterScreen`, `Top5PlayersScreen` | moved from `StarterGui.UI.Drafts` | live screens (Enabled = false; UiScreens binds them): 17 registered screens |
| `ReplicatedStorage.Shared.Types.Keys` | 3715344029 → 1362358533 | `UiScreens` + the three names |
| `UiScreens.ScreenPolicy` | 58636026 → 2923002119 | Results layer Orders 3-5 (DisplayOrder 50-52), Transition None |
| `ReplicatedStorage.Shared.Config.AudioConfig` | 1206374508 → 1238215747 | cues `MvpReveal` (Cymbal, pitch 1.12), `LineupPop` (Chime) |
| `UIController.MatchHud` | 4292297976 → 3856905493 | MatchEndShow gets `LowQuality` (no depth of field on graphics quality 1-3) |
| `Tests.UIKit.UiScreens.spec` | 587283525 → 4275527018 | 14 → 17 screens |
| `Tests.UIKit.Contracts.spec` | 72045335 → 3474258518 | 14 → 17 screens |
| `Tests.UIKit.Integration.UiTemplatesLive.spec` | 4045218014 → 507610994 | `>= 17` |
| `Tests.AudioFX.CueMapping.spec` | 366354880 → 2922059370 | USED_CUES + MvpReveal, LineupPop |
| `Tests.Hud.DeathFlow.spec` | 3210106968 → 1631044908 | the late-bind order now includes the three show screens |

To take the show out without touching code: `MatchEndConfig.Enabled = false` (and `RotationConfig.ResultsDuration`
back to 12). To take the screens out too: move the three ScreenGuis back to `StarterGui.UI.Drafts` and restore
Keys / ScreenPolicy / the four specs from `code/lead/before/`.

## Splat wipe (2026-10-09, later; the user's decision relayed by the UI ink-splat session)

The parts are now joined by the SPLAT wipe (Client.UI.SplatWipe, the respawn's ink-splat transition at 1/4 speed:
covered at SplatWipe.coverTime() 1.2 s), replacing D9's goo wipe; goo only plays when the InkSplatterScreen has no
Screen.SplatWipe. The part lengths grew so each part stays on screen as long as before (MVP 4.8 s, bars 5.1 s,
line-up 6.25 s after a 1.4 s cover): the Results phase is 20.35 s (was 17.5).

| Script | Before → after | What |
|---|---|---|
| `Shared.Config.MatchEndConfig` | 830921208 → 2179970265 | `Wipe = "Splat"`; Timeline MvpLength 6.2, JudgeLength 6.5, LineupLength 7.65 |
| `Shared.Config.RotationConfig` | 1027943750 → 1900652209 | ResultsDuration 17.5 → 20.35 |
| `Shared.Config.MatchConfig` | 1952296123 → 1151981320 | PhaseDurations.Results 17.5 → 20.35 |
| `Tests.MatchEnd.MatchEndShowcase.spec` | 2558624493 → 2823735821 | the show's length 20.35 |
| `Tests.Match.SharedModes.spec` | 3866970155 → 459426873 | 20.35 |
| `Tests.Match.MatchContext.spec` | 2118381721 → 2979285189 → 490503384 | Results PhaseEndsAt 20.35; two RunUntil budgets 20 → 30 s |
| `Tests.MatchEnd.ShowTimeline.spec` | 2577817619 → 1590524822 | the splat timings keep the planned visible times |
| `Tests.MatchEnd.RoundEndShow.spec` | 167216881 → 753441615 → 1004494475 | the configured wipe (splat, goo fallback); a run long enough for the line-up |

After: MatchEnd/ 151/0, Match/ 284/0, Modes/ 114/0, Hud/ 185/0, Rotation/ 83/0, QA/ 4/0, Data/Rewards 27/0.

## Look tweaks by the "UI element tweening (fork 3)" session (2026-10-09, the user's request)

Template-only (no script checksum changed); notes in `reference/match_end_look/CHANGES.md` (look_edits.lua,
idempotent, old values in `Was*` attributes):
- Top5PlayersScreen: each `PlaceN.Stats` 1.6× (Size 1.2166 × 0.6531 of the card), y 0.9306, just under Rank; the
  probes are clear at 11 sizes (LobbyBtn lifted 6 px).
- JudgingMeterScreen: a black `Bar.Track` pill (10, 7, 18; UICorner 0.5; ZIndex 3; fades / slides with the bar);
  both `Meter.*Meter.Fill.Art` now rbxassetid://93496892079520 (half-circle caps on both ends), SliceCenter
  (81, 80, 943, 81), SliceHeight 161, so the binder's SliceScale rule draws exact round caps.
- After: MatchEnd/ 151/0; full suite 4111 passed, 1 failed (Maps TestingMap validation, the map's own geometry).

## Checks (Edit mode, Studio not drawing)

- `MatchEnd/`: 151 passed, 0 failed (lead 25, A 42, B 14, C 40, D 35, and the suspense spec).
- Full suite after go-live: **4105 passed, 7 failed, 90 skipped** (73 s).
  - 6 are the known tween-timing specs that fail while Studio isn't drawing: LobbyDrips, LobbySpawnShine ×2, UiFx
    Button ×2, UiFxOoze.
  - 1 is `Maps/TidewaterPlaza` "TestingMap validates without errors": the map's own geometry (z-fighting parts, a
    cylinder floor). Nobody in this build touched the map; no Showcase folder was added.
- End-to-end smoke check: the real RoundEnd with the real MvpWinner / JudgingMeter / Top5Players binders on
  ScreenCloner copies of the live templates (3D stage faked), 1100 frames at 60 Hz.
  - All three parts entered, no part errors.
  - Cues in order: MvpReveal, JudgeDrumroll, JudgeReveal, Victory, LineupPop ×5.
  - "MVP: Player1 / Score: 1,125"; "LIME WINS!" with the KILLS unit; 5 cards, LOBBY shown.
- Lighting's `DepthOfField` (disabled) predates this build. The show uses its own `MatchEndDepthOfField` and
  switches any other enabled one off meanwhile.

## Edit-mode screenshots (2026-10-09, Studio drawing)

`captures/`: 1_mvp_banner (the splash at rest), 2a_bars_suspense (j 3.0: "??" over KILLS, fills jostling in team
inks), 2b_bars_result (j 4.6: LIME WINS!, 24 vs 18, the loser dimmed, the totals strip; the "·" draws fine in
FredokaOne), 3_top5 (l 3.0: award titles, YOU on LiamBorn in their ink, the stats, +340 XP +60 COINS, LEVEL UP!,
LOBBY). Rendered by the real binders on copies of the live templates with UiScale applied (preview scripts:
`code/lead/preview/`); no 3D (that needs a playtest).

## Still to verify live (playtest)

- the real look of the MVP and line-up shots on Tidewater / Test Arena / TestingMap;
- the GUI-inset probe under the real top bar (Edit mode has none);
- the Victory → gun-ready switch at 0.95 s;
- the splat wipe between the parts at its 1/4 speed;
- phone / gamepad layouts (LOBBY selection);
- a draw, Capture the Flag (FLAGS), a round with fewer than 5 players.
