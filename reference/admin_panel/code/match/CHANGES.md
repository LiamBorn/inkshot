# Match helper changes (admin panel, 2026-10-08)

Studio-only edits: re-apply from these local copies if InkSync or Rojo overwrites them. The originals are in `original/`.

| Script | Before | After | Change (additions only) |
|---|---|---|---|
| `MatchService.MatchMachine` | 3469204837 | 2855020791 | `EndOptions`; `EndMatch(reason, options?)`; `ForcedWinner` in `_enterResults` (DetermineWinner still runs); `IsTransitioning`, `SkipPhase(after?)`, `SetTimeRemaining(seconds, {NoRewards?}?)` |
| `MatchService` | 3127633931 | 2013292961 | Wrappers for the four methods above |
| `RotationService.RotationMachine` | 1804660994 | 3152508810 | Optional env `SkipMatchPhase` / `IsMatchBusy`; `_pick`, which is honoured in `_lockVote`, `_closeRound`, `_startNext` and `_openVote` and cleared by `Disable`; `SetNextRound`, `GetNextRound`, `SkipVote`, `StartNextRound`; `Describe().Pick` |
| `RotationService` | 258688470 | 2798926787 | Live env entries; `StartNextRound`, `SetNextRound`, `GetNextRound`, `SkipVote`, `GetTestOverrides`, `IsSuspendedForTests` (a counter around `SuspendForTests`) |

**New command modules** (`AdminService.Commands`): `startround` 863574698, `endround` 2675126968, `skip` 2851569978, `time` 871136528, `map` 3377150060, `mode` 2175339091, `bots` 3563468188, `clearink` 3363768560, `announce` 2810050531.

**New specs:**
- `Tests.Admin["MatchCommands.spec"]` 1803163346 (32 pass)
- `Tests.Match["AdminControls.spec"]` 1535300237 (17 pass)
- `Tests.Rotation["AdminRound.spec"]` 1372543043 (15 pass)

**Folder runs in Edit mode:**

| Folder | Before | After |
|---|---|---|
| Match/ | 267 / 0 / 4 | 284 / 0 / 4 |
| Rotation/ | 68 / 0 / 4 | 83 / 0 / 4 |
| Modes/ | 114 / 0 / 6 | 114 / 0 / 6 |

Admin/Catalog 7/0, Admin/FailClosed 3/0, Admin/ForgedRequests 6/0, Security/MatchSource 5/0, Data/Progression 12/0, Ranked/MatchResolution 13/0. The QA Integration and Scenario match specs skip in Edit mode.
