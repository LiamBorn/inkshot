# Remove the map Test Arena — 2026-10-18

User request: "Remove the map Test Arena". Then: "Delete the Test Arena model fully: add a test-only lobby map
override, move the boot map, and re-point the specs that use it." Both parts were done in the WIP place (Studio).

**End state:**
- `ServerStorage.Maps` holds only TidewaterPlaza and TestingMap. Rounds and the map vote use those two.
- The server boots on TidewaterPlaza.
- Test runs build their own identical copy of the old arena, "SpecArena". It exists only while a run lasts.

---

## Part 1: out of play (5 scripts)

| Script | Change |
|---|---|
| `ReplicatedStorage.Shared.Config.RotationConfig` | `TestArena` entry removed from `Maps`, plus a header note. VoteOptions is 3 but there are only 2 maps, so every vote offers both (RotationRules.PickVoteOptions takes min(VoteOptions, #maps)). |
| `ReplicatedStorage.Shared.Config.MatchConfig` | `AutoRotation` (TurfWar) and `AutoRotationFallback` (Dummy) now run on `TidewaterPlaza`. They feed the old auto loop (off) and admin `startround` while the rotation is off. |
| `ReplicatedStorage.Shared.Config.QueueConfig` | `Matchmaking.FallbackMapId` and `Custom.Defaults.MapId` are now `TidewaterPlaza`. Custom rooms and the queue are dormant while the rotation is on. |
| `…UIController.Menus.Screens.Room` | The custom-room map cycle is `{ TidewaterPlaza, TestingMap }`. The "STAGE:" fallback reads `QueueConfig.Custom.Defaults.MapId`. |
| `…UIController.MatchHud.Preview` | The fake map-vote scene shows Testing Map (dev preview only). |

The record is in `before/`, `after/` and `rollback.lua`, the command-bar swap back to Part 1's starting point.

Checks:
- Full Edit suite before and after: 6057 passed, 1 failed, 93 skipped. The one failure is the known TestingMap validation (23 geometry errors from the user's authoring).
- Playtest:
  - The first round ran on Tidewater.
  - Live `GetCandidates()` returned TidewaterPlaza and TestingMap.
  - A forced vote offered exactly Tidewater Plaza and Testing Map.

## Part 2: the model deleted

### Deleted
- `ServerStorage.Maps.TestArena`: the model, 113 descendants.
- `ServerStorage.DevTools.MapBuilders.TestArena`: the old builder. Its source is in `delete/before/`.

### New
- **`ServerStorage.DevTools.MapBuilders.SpecArena`**: the specs' arena, built from code.
  - It was checked part by part against the deleted model: 113 instances and 0 differences in class, position, rotation, size, colour, material, transparency, collision, surfaces, attributes and tags. Only the name and DisplayName differ ("Spec Arena").
  - `Make()` returns a fresh, unparented copy: geometry, pads, volumes, flag bases, and the base forcefields through BaseForcefields plan "SpecArena".
  - `Hold() -> release` keeps `ServerStorage.Maps.SpecArena` alive for a run. Holders are counted in the model's `SpecHolds` attribute, so FreshRequire copies and the live VM share the count. The last release removes it. A copy installed by hand with `Build()` has no `SpecHolds` and is never removed.
  - `Build()` is a manual install.
- **`MatchMachine:SetLobbyMapOverride(mapId?)` / `GetLobbyMapId()`**, exposed through MatchService as well.
  - This is a test-only lobby map in place of `MatchConfig.Map.LobbyMapId`. `_loadLobbyMap` and `_returnToLobbyMap` read `GetLobbyMapId()`.
  - While idle (Waiting or Lobby, no match, no transition) the map is swapped at once and the MapId attribute is replicated, unless the roster policy keeps the map.
- **Specs:**
  - `Tests/Maps/SpecFixture.spec` (4 cases): the held copy, holder counting, `Make()`, and that no Test Arena is left anywhere.
  - 2 new cases in `Tests/Match/MatchMachine.spec` cover the override.

### Changed
- **`Server.Bootstrap`, DevBridge "RunTests":**
  - Before pausing the rotation, it holds SpecArena and calls `MatchService:SetLobbyMapOverride("SpecArena")`. The pause's AbortMatch then lands the live specs on the arena, as before.
  - After resuming, it clears the override and releases the arena.
- **`DevTools.TestRunner`:** every run (Edit and Play) holds SpecArena from start to end, so Edit-mode specs that read the template find it.
- **`MatchConfig.Map.LobbyMapId`:** `"TidewaterPlaza"`, the boot map. The old comment that said "TestArena doubles as the lobby" was reworded.
- **Rename across `ServerStorage.Tests` and `ServerStorage.DevTools`:**
  - 100 scripts, 332 replacements: `TestArena` → `SpecArena`, `Test Arena` → `Spec Arena`, `testArena` → `specArena`.
  - The new names have the same lengths, so no text width changes.
  - `Tests/Paint/TestArena.spec` was renamed to `Tests/Paint/SpecArena.spec`.
  - Every script was checked against its backup checksum first; none were refused.
- **`DevTools.PaintVisualHarness`:** uses the held copy, or `SpecArena.Make()` when none is held.
- **`DevTools.Perf.StressScenario`:** holds SpecArena for the stress run and releases it in its cleanup.
- **`DevTools.MapBuilders.BaseForcefields`:** plan key `SpecArena`.
- **`UIController.Catalog`:** the `TestArena` name entry was removed. Old Recent Matches rows still read "Test Arena" through `Catalog.prettify`.
- **Comments:**
  - BotConfig (4) and PaintVisualConfig (1) now say SpecArena; the arena still exists for specs.
  - FlagSetup lost its stale example.
  - The RotationService DevBridge usage example now votes TidewaterPlaza.
  - MatchService and RotationConfig headers were updated.
- **Left as written:** RotationService/MapSupport "Checked on 2026-10-04: TestArena and TidewaterPlaza …" (a dated record), and the dated notes this change added.

### Record and rollback
- `delete/before/`: the 116 scripts as they were before Part 2, with checksums in `MANIFEST.tsv`.
- `delete/after/`: the 114 changed or new scripts, with checksums in `MANIFEST.tsv`.
- `delete/patches/`: the MatchMachine.spec insertion.
- `delete/rollback_delete.lua`:
  - Restores every script that still matches its `after/` copy, puts back the old builder, and renames the spec.
  - Removes SpecArena and SpecFixture.spec, then rebuilds `ServerStorage.Maps.TestArena` with the old builder plus BaseForcefields.
  - Steps are in its header (serve `delete/` on port 8876). **Not run.**
- Studio recorded no undo step for the deletion: ChangeHistory returns nil from execute_luau.

### Checks
- The new modules compile and load: SpecArena, BaseForcefields, PaintVisualHarness, StressScenario, PerfBridge, TestRunner.
- `Hold()` counted 1 → 2 → 1, and the copy was removed after the last release. A double release is a no-op.
- **Full Edit suite: 6063 passed, 1 failed, 93 skipped.** That's the baseline 6057 plus the 6 new cases. The failure is the same TestingMap validation. ServerStorage.Maps was back to TidewaterPlaza and TestingMap after the run.
- **Playtest boot:** Tidewater loaded as the boot map (surfaces and nav graph), then the first round (CaptureTheFlag on Tidewater) started at once. No errors.
- **Live run** (DevBridge RunTests, Filter "Integration/", from the plugin VM):
  - During the run, SpecArena was held twice (Bootstrap and TestRunner) and was the active map: the specs' matches ran "on SpecArena".
  - Result: see "Live result" below.

### Live result

**Partial.** The playtest was stopped from the Studio window at 23:32:38 (`stopPlaySoloImpl`, not by this session), about 4 minutes into the run. TestRunner prints its report only at the end, so there is no pass/fail count.

The log up to the stop shows:
- `[BotService] nav graph for SpecArena: 1692 nodes`, the same as the old Test Arena graph.
- Turf War judged "of 24192" cells, the arena's hand-computed TotalScoreableCells.
- TurfWar, CaptureTheFlag and TeamDeathmatch spec matches ran "on SpecArena".
- No "lobby map not found", no RunTests warnings and no script errors.
- After the stop, Edit mode's ServerStorage.Maps was clean (TidewaterPlaza, TestingMap); the held copy lived in the play session only.

**Still owed:** a full live run with Studio free, one folder at a time, from the Server plugin VM (not a game Script):

```lua
task.spawn(function()
	local r = game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Integration/" })
	game.ServerStorage:SetAttribute("LiveReport", r)
end)
```

Then run the same for "Playtest/" and "Scenario/".

### Not checked
- The playtest-only specs outside the "Integration/" folders (QA/Playtest, QA/Scenario, Identity/Playtest, Weapons/Playtest, Security/Playtest).
- No clean live baseline from before the change:
  - The first full playtest run hit Roblox's per-script timeout about 7 minutes in. Calling RunTests from a game Script is subject to it; the plugin VM is not.
  - The second baseline was cut short when the playtest was stopped from outside at 23:18.
