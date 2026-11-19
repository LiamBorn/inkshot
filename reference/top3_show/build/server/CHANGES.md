# Top 3 build — t3-server (2026-10-21)

Session "Top 3: spot pick and lifetime splats in the results" (t3-server). Contract: `../CONTRACT.md` ("Data"); plan
`../../PLAN.md` §7–§9 (M2), D11 / D12 / D13; code map `../../code_map/MAP.md` §B, §C, §E. Server port 8965.

## What changed (WIP, Edit mode)

| Script | Before (bytes / checksum) | After (bytes / checksum) | How |
|---|---|---|---|
| `ReplicatedStorage.Shared.Types.Match` | 11053 / 3981924921 | 11779 / 3371276593 | checksum-guarded push (`push1.lua`) |
| `ServerScriptService.Server.Services.MatchService.MatchMachine` (shared with the FinalGameplayHUD lead) | 133447 / 3450857684 (the HUD lead's streak edit on top of 132203 / 3606091354) | 140731 / 4277206449 | `multi_edit`, 7 exact strings (`edits/MatchMachine_edits.json`) after a fresh checksum read; HUD lead told before + after |
| `ServerScriptService.Server.Services.MatchService.Environment` | 13877 / 641126319 | 19725 / 321828553, then **19897 / 422017988** | checksum-guarded pushes |
| `ServerStorage.Tests.MatchEnd.MatchEndShowcase.spec` | 16484 / 2823735821 | 30235 / 88483241, then **34195 / 1630856562** | checksum-guarded pushes |
| `StarterPlayer…UIController.MatchHud.Preview` (shared with the DeathScreenFinal lead) | 20856 / 684465220 | **21517 / 615113707** | `multi_edit`, 4 exact strings (`edits/Preview_edits.json`) after a fresh checksum read; DeathScreenFinal lead told before + after |

`before/` = the pulled sources (MatchMachine.lua = the 133447 base; MatchMachine_132203.lua = the contract's pull),
`after/` = what is live. `edits/*.json` are the exact-string edits (the spec's after/ file is authoritative: it was
edited further after its edits file).

### Shared.Types.Match
- `ShowcaseEntry.Lifetime: number?`, `ShowcaseEntry.LifetimeAdd: number?` — the player's lifetime splats once this
  match is granted, and this match's credited part. Both nil for bots / no loaded profile (the plate folds the line, D12).
- `Showcase.Spot: string?` — a part's name under the map's `Showcase/Top3`; nil = no spot (the stage's fallback, D14).

### MatchMachine (only the MatchEnvironment type block and the showcase section)
- `MatchEnvironment` gains three OPTIONAL fields: `GetLifetimeSplats: ((combatantId) -> number?)?` and
  `GetTop3Spots: (() -> { { Name, Weight } })?` (the contract's two), plus **`RewardsWithheld: ((combatantId) ->
  boolean)?`** (added by t3-server, see "Deviation" below).
- New helpers between `skinOf` and `_buildShowcase`:
  - `creditedSplats(match, results, row)` — exactly what `Progression._grant` adds to `profile.Stats.Kills` right
    after (MatchEnded): `Rewards.sanitizeStats(row).Kills` = the row's Kills, finite and > 0, `math.floor(math.min(kills,
    ProgressionConfig.MatchStatCaps.Kills))` (cap 200); 0 for a `Settings.NoRewards` match or a `Source` in
    RewardPolicy.UnrewardedSources (`Custom`, `Test`; an admin `EndMatch/SetTimeRemaining { NoRewards }` tags `Test`).
  - `lifetimeOf(self, match, results, row)` — (Lifetime, LifetimeAdd): nil for bots (`Kind ~= "Player"`), without
    `GetLifetimeSplats`, or when it returns nil / not a finite number ≥ 0; else `floor(before) + add, add`, with
    `add = 0` when `RewardsWithheld(id)` is true. A failing env call logs a WARN and drops only these fields.
  - `MatchMachine._pickTop3Spot(spots, matchId, last)` (pure, specs call it) — entries with a non-empty string Name
    (first of a repeated name) and a weight > 0 (missing / not finite → 1), sorted by name; `last` removed unless it is
    the only one; weighted pick with `Random.new(seedOf(matchId))` (seed = (h·31 + byte) mod 2^32 of the match id).
  - `top3SpotOf(self, match)` — `GetTop3Spots()` (pcall; failure → WARN, nil), the pick, remembered per machine (a
    weak-keyed module table, so MachineData is untouched) per `match.MapId`.
- `_buildShowcase`: each Top entry gets `Lifetime` / `LifetimeAdd`; the Showcase gets `Spot` (only when `#Top > 0`, so
  a show that will not run does not move the memory). `TopCount` stays 5; Version stays 1 (additive).

### MatchService.Environment
- `GetLifetimeSplats(id)`: the Player (CharacterService:GetCombatant(id).Player, else the Player with that
  `CombatantId` attribute — how ProgressionService resolves rewards) → `DataService:GetView(player).Stats.Kills`; nil
  for bots, leaving players, unloaded profiles.
- `RewardsWithheld(id)`: `RewardPolicy.isAdminRound(player, AdminService.Powers.UsedThisRound)` — the same call
  ProgressionService (withoutAdmins) and QuestService use; false for non-players.
- `GetTop3Spots()`: `MapService:GetActiveMap()` → `Shared.Maps.Top3Spots.list(map)` mapped to `{ Name, Weight }`; when
  that module is missing or fails, the `Showcase/Top3` BaseParts read the same way (Enabled ~= false, Weight default 1,
  ≤ 0 left out, by name). `{}` without a map.
- DataService / RewardPolicy / Powers / Top3Spots are required on first use (only at a match's end; MatchService has no
  dependency on DataService), cached; a failing require is logged (throttled) and the field answers nil / false / {}.
- `EntryNames` lists the three (so `MatchService:SetEnvironmentOverrides` accepts them).

### MatchHud.Preview (fake Results Showcase only)
- `SHOW_LIFETIME = { [1] = 1066, [2] = 2417, [4] = 52, [5] = 731 }`: each entry's `Lifetime`, `LifetimeAdd` = its
  Kills; **carlos (#3, a bot, rank 2) has none**, so the Top 3 preview shows the folded line on the 2nd plate.
- `Spot = "AlphaStage"` (Tidewater's Alpha deck).
- Preview ranks (score): 1 Matt0860 #2 (Lifetime 2417, +14), 2 carlos #3 (nil), 3 the viewer #1 (1066, +9),
  4 ninjabruh #5 (731, +7), 5 olilyo151 #4 (52, +8).

## Deviation from the contract (one, additive)
`RewardsWithheld` is a third optional env field. Reason: ProgressionService also skips a player who used an admin
power this round (`RewardPolicy.withoutAdmins`, admin dashboard D6 A, 2026-10-14). Without it the plate would show
"+N" for such an admin while the profile gets nothing. Only MatchMachine and MatchService.Environment (both t3-server)
use it; nothing changes for the other sessions.

## Specs
Filtered runs only (CONTRACT rule 3), Edit mode, `run_tests`-style in a `task.spawn` writing to the DevTools
attribute `T3ServerSpecs` (the MCP link dropped during long runs):

| When | Filter | Result |
|---|---|---|
| after MatchMachine + Types + Environment v1 + spec v1 | `MatchEnd/MatchEndShowcase` | 13 passed, 0 failed |
| same | `MatchEnd` | 167 passed, 0 failed |
| same | `Match` | 720 passed, **1 failed** (`Hud/RespawnGrace` "4" to be "5", a countdown under load: the DeathScreenFinal build's spec), 15 skipped |
| right after | `Hud/RespawnGrace` alone | 6 passed, 0 failed (flake; told its owner) |
| final (Environment v3, spec v3, Preview) | `MatchEnd/MatchEndShowcase` | **17 passed, 0 failed** |
| final | `MatchEnd` | **185 passed, 0 failed, 0 skipped** (peers' new MatchEnd specs included) |
| final | `Match` | **739 passed, 0 failed, 15 skipped** |

New cases in `Tests.MatchEnd.MatchEndShowcase.spec` (5 → 17):
- the first team-round case also checks: without the env fields no Lifetime / no Spot, `#Top == TopCount` (5);
- "the Top 3 lifetime splats": profile + credited splats, bots (even with a profile the env reports) and players
  without a profile nil, `LifetimeAdd == Rewards.sanitizeStats(row).Kills`; the cap (`MatchStatCaps.Kills` + 50 → cap,
  2.6 → 2, Kills on the entry unchanged); nothing credited for `NoRewards`, every `RewardPolicy.UnrewardedSources`
  source (results.Source checked), `EndMatch { NoRewards }` (Source Test) and a withheld (admin) player, while the other
  player still is; a failing `GetLifetimeSplats` drops only those fields;
- "the Top 3 spot": 10 rounds on one machine never repeat the previous pick and use all three spots; memory per map
  (TestMap / LobbyMap / TestMap) and the same match id on another machine gives the same spot; the only spot is kept;
  `{}`, nil and a failing `GetTop3Spots` give no Spot (rest of the Showcase intact); nobody ranked → no Spot;
  `_pickTop3Spot` bad entries, missing / NaN weight = 1, input order, same id, last left out, weights 1:1:2 over 400 ids;
- "the live environment's Top 3 entries (MatchService.Environment)" on fake MapService / CharacterService: the map's
  enabled spots by name with weights (string weight → 1, disabled / weight 0 / non-part left out) through
  Top3Spots.list AND through the folder fallback (list patched to fail), `{}` without a map or folder; bots / unknown
  ids: no lifetime, nothing withheld; `EntryNames` + `withOverrides` accept the three entries.

## Not covered / for the lead to check live
- **Lifetime vs the profile (the main live check):** in a rewarded round (Source Queue, no NoRewards override), for
  each human in the top 3: `results.Showcase.Top[i].Lifetime` must equal `DataService:GetView(player).Stats.Kills`
  read AFTER MatchEnded's grant, and `LifetimeAdd` must equal their Kills (≤ 200). Studio rotation rounds started with
  test overrides are NoRewards: there `LifetimeAdd = 0` and Lifetime = the unchanged profile count (also correct).
  Edit mode has no Players/profiles, so the DataService path (`GetLifetimeSplats` with a real Player) is unverified.
- **Spot:** t3-spots installed the spots later the same evening (Top3Spots v3, 23589 / 3264697950). Edit-mode check
  (read-only, FreshRequire): the live Environment's `GetTop3Spots` on each `ServerStorage.Maps` model equals
  `Top3Spots.list` exactly — TidewaterPlaza 9 (AlphaKiosk, AlphaKraken, AlphaPalm, AlphaStage, BravoKiosk, BravoKraken,
  BravoPalm, BravoStage, Tower), TestingMap 4 (CentreNorth, CentreSouth, NorthYard, SouthYard), Starter1v1–4v4 2 each
  (AlphaDeck, BravoDeck), all weight 1 — and five seeded rounds in a row never repeat a spot (Tidewater: Tower >
  AlphaStage > BravoKraken > AlphaKiosk > AlphaKraken). Still to see live: `Showcase.Spot` names a part under
  `Workspace.ActiveMap.Showcase.Top3` in a real round, and the next round on that server picks another.
- An admin with a power on during the round: `LifetimeAdd = 0` (RewardPolicy.isAdminRound through `RewardsWithheld`).
- Bots in the top 3: Lifetime / LifetimeAdd nil (plate folds the line). A player joining during Results gets the same
  numbers (SendSnapshot carries the same results table; unchanged mechanism, not re-tested).
- Match servers (matchmaking phase 2): profiles load there too; one look at a duel's Showcase is enough.
- Test mode (`ProgressionService:SetTestMode(true)`, specs only) makes grants dry runs; the Showcase does not know it
  and still shows `+LifetimeAdd` (specs only, not a player-facing case).
- Duplicate spot names: raised with t3-spots; handled in Top3Spots v3 (list() keeps one part per name, the lowest
  position, so every machine resolves the same part; check() flags repeated names; their spec asserts unique names).

## Coordination log
- FinalGameplayHUD lead ("Splatoon GameplayHUD animations and interactions"): told before (base 133447 / 3450857684,
  their streak edit) and after (140731 / 4277206449); they held MatchMachine meanwhile.
- DeathScreenFinal lead (session local_c555cc54-…, "Splatoon DeathScreen UI plan"): told before (base 20856 /
  684465220) and after (21517 / 615113707); also told about the RespawnGrace flake.
- Hand-over note for the sibling sessions: side-session-notes/…/t3-server.md.
- Local file server on 127.0.0.1:8965 (serve.py, root = this folder): stopped at the end.
