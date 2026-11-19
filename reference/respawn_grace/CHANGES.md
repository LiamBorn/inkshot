# Respawn grace: auto respawn 5 s after the countdown (WIP place, 2026-10-11)

User report: "The respawn timer went to 0 and it instant respawned me not like after 5 seconds it reached 0 then it
will auto respawn. Basically it should auto respawn you when you didn't click respawn after the timer reached 0
seconds and like i said after 5 seconds".

## Root cause

There was only one time per death: `RespawnAt` = splat + the mode's delay (5 s in the rotation modes). The death
screen counted down to it, and RespawnService respawned everyone automatically at that same moment. RESPAWN NOW only
had an early window (`PlayerConfig.Respawn.RespawnNow.MinDelay` = 2.5 s after the splat). So the countdown's 0 was
the automatic respawn, and there was no time left to press anything.

## What it does now

| Time after the splat (rotation modes, delay 5 s) | Death screen | Server |
|---|---|---|
| 0–5 s | Countdown 5…1, "Respawn" dimmed, button inactive | RESPAWN NOW refused (`TooEarly`) |
| 5 s (the **ready time**) | "GO", green "Respawn Now" with its pop, ready cue and key cap; a small **"Auto respawn in 5"** line appears under it and counts down | RESPAWN NOW allowed |
| 5–~8.6 s | Click / tap the countdown, Space / pad A: the SplatWipe covers at the press and the player respawns | `RespawnService:SpawnNow` |
| ~8.6 s (SplatWipe CoverLead 1.4 s before) | The timer's wipe covers; label "Respawning...", the line goes | refused in the last 0.3 s (`AlmostDue`) |
| 10 s (`RespawnAt`) | — | automatic respawn |

- **Bots** don't press: they respawn at the ready time (no grace).
- With `RespawnNow.Enabled = false`, everyone respawns at the ready time.
- A lost character (alive → None, no splat) gets the same countdown, button and grace.
- **Chat 40's early window is gone** (the `MinDelay` key is removed). The countdown now ends exactly when the player
  may go, so it no longer lies. A quick player's shortest time dead goes from 2.5 s to 5 s. For shorter deaths, lower
  the mode's `RespawnRules.Delay` (the countdown follows it).

## Config

`PlayerConfig.Respawn.RespawnNow = { Enabled = true, AutoGrace = 5, MinRemaining = 0.3 }` (was `MinDelay = 2.5`).

## Replication

- `ReplicatedStorage.Combatants.<id>` gets a new attribute, **`RespawnReadyAt`** (ServerTime): the countdown's 0. It is
  added to `Keys.CombatantAttributes`.
- `RespawnAt` keeps its meaning, the automatic respawn: `RespawnReadyAt + AutoGrace` for a player, `= RespawnReadyAt`
  for a bot.
- `RespawnModel._publish` writes `RespawnReadyAt` first, so a client that sees the new `RespawnAt` already has it.
- Both attributes are cleared together: on a spawn, a hold, while respawns are disabled (match end), and so on.
- Clients without `RespawnReadyAt` treat the ready time as `RespawnAt` (no grace, no button).

## Scripts (checksums `(h*31+byte) mod 2^32`)

| Script | Before | After | Change |
|---|---|---|---|
| ReplicatedStorage.Shared.Config.PlayerConfig | 386080688 | 2849316526 | `RespawnNow.AutoGrace = 5`, `MinDelay` removed, comment |
| ReplicatedStorage.Shared.Types.Keys | 2939998232* | 1002039838 | `RespawnReadyAt` key |
| ServerScriptService.Server.Services.RespawnService | 2441070258 | 1885788249 | `GetReadyTime`, header |
| …RespawnService.RespawnModel | 1100542146 | 1562939467 | `Entry.ReadyAt`, env `AutoGrace`, `_readyTime`, `_graceFor`, `_scheduleAfterLife`, publish, `GetReadyTime` |
| …RespawnService.Adapter | 2369150224 | 3895365381 | `Adapter.autoGrace`, live `AutoGrace` (players only), `EntryNames.AutoGrace` |
| ServerScriptService.Server.Services.MatchService | 2013292961 | 1780052422 | RespawnNow facts: `ReadyAt = GetReadyTime` (was `Delay`), header |
| …MatchService.RespawnNowRules | 150461514 | 114852137 | `TooEarly` = before `ReadyAt`; Config / Facts types; header |
| …Modes.TeamDeathmatchMode / CaptureTheFlagMode | 12135994 / 3547756655 | 1705569172 / 2839032917 | header comment only |
| Client…UIController.MatchHud | 3499228147* | 137596384 | **2 small edits**: header doc, `deathInfo` adds `ReadyAt` |
| …MatchHud.Store | 3808298085 | 3124108238 | `Combatant.RespawnReadyAt` |
| …MatchHud.Preview | 960157168 | 4061138824 | Death scene: `RespawnReadyAt = now + 5`, `RespawnAt = now + 5 + AutoGrace` |
| …MatchHud.RespawnFlow | 2344257600 | 3658082944 | header comment only (its logic already leads `RespawnAt`, the automatic respawn) |
| …MatchHud.Screens.SplattedScreen | 3478815820 | 1529988133 | see below |
| …MatchHud.Screens.StageMapScreen | 2981670634* | 2740261560 | `autoRespawnLine`, `splattedLine`; the map's line while splatted |
| Client.Controllers.AudioController | 2750008495 | 2850876859 | 3-2-1 ticks before `RespawnReadyAt` (the countdown) |
| Tests.Match.RespawnNow.spec | 3249605915 | 2292773916 | rules from the ready time, the grace, config |
| Tests.Hud.SplattedScreen.spec | 1250409077 | 774333775 | ready at 5 s, auto line tests (32 tests) |
| Tests.Menus.Integration.QuitMatchLive.spec | 1671521822 | 1704045532 | waits delay + grace (Play-mode spec) |
| Tests.Damage.RespawnGrace.spec | new | 1905568986 | 15 tests: server grace |
| Tests.Hud.RespawnGrace.spec | new | 3916354726 | 6 tests: Store, RespawnFlow, map line, Preview, MatchHud → death screen |

\* Other sessions edited these files on the same day:
- Keys: the base forcefields keys.
- MatchHud: the "Lobby [L]" one-press change.
- StageMapScreen: the 10 v 10 map pins.

Their hunks are in the `after/` copies but **not** in `edits/*.json`.

**SplattedScreen changes:**
- `DeathInfo.ReadyAt`.
- `readyTime(info)`.
- `respawnNowState`: Waiting until the ready time, Ready until the automatic respawn's last `MinRemaining`.
- `autoRespawnText(info, now, state, pending)` gives "Auto respawn in n".
- The countdown counts to the ready time.
- `build` makes `SplatCard.AutoRespawn`: a non-Archivable TextLabel in the label's font with a 2.5 px black outline,
  white. It sits under "Respawn Now" at card (label X, 1.05), size 0.32 × 0.1. It is made after the entrance list, so
  only `stepPrompt` shows it and fades it in, over 0.3 s from the ready pop.
- `Inspect().AutoText`.
- Group 310 (rollback layout): "RESPAWN IN n" until the ready time, then "RESPAWN NOW". It has no auto line.

## Verified (Edit mode)

- **Spec runs:**

  | Spec | Passed | Failed | Skipped |
  |---|---|---|---|
  | Match/RespawnNow | 14 | 0 | |
  | Damage/RespawnGrace | 15 | 0 | |
  | Damage/ | 157 | 0 | 3 |
  | Match/ | 285 | 0 | 4 |
  | Hud/SplattedScreen | 32 | 0 | |
  | Hud/RespawnGrace | 6 | 0 | |
  | Hud/DeathFlow | 25 | 0 | |
  | UIKit/SplatWipe | 5 | 0 | |
  | UIKit/GooWipe | 6 | 0 | |
  | UIKit/Contracts | 9 | 0 | |
  | UIKit/UiScreens | 15 | 0 | |
  | AudioFX/ | 171 | 0 | 1 |
  | Modes/TeamDeathmatch | 19 | 0 | 1 |
  | Modes/CaptureTheFlag | 10 | 0 | 1 |
  | Hud/ | 281 | 1 | 3 |

- The one `Hud/` failure, HudScreens "shows the map name … on each device", comes from the map-pins session's
  StageMapScreen key bar ("[1-7] … [0] Base"). It is not from this change, and so are SuperJump/Map's 5 failures.
- `preview_grace.jpg`: the live template driven in Edit mode at 6.6 s after the splat. It shows "GO" with the SPACE
  cap, green "Respawn Now", and "Auto respawn in 4" under it, clear of the Super Jump hint.
- Not playtested live (no playtests allowed during the parallel fix).

## Re-apply after an InkSync / Rojo overwrite

1. Serve `code/`: `cd reference/respawn_grace/code && python3 -m http.server 8863`.
2. In `code/apply_edits.lua`, set `MODE = "apply"` and run it in Studio (Edit, execute_luau).
   - Each script's edits must match exactly once, or that script is skipped and reported.
3. Push the two new specs from `code/after/` with `UpdateSourceAsync`.
   - Create each under a plain name with multi_edit, then rename it to `RespawnGrace.spec`.

`code/patches/*.patch` are unified diffs before → after. They include the foreign hunks named above.

## Roll back

1. Serve `code/` as above.
2. Run `code/apply_edits.lua` with `MODE = "rollback"`.
   - It reverses only this change's edits, which were dry-run checked against the live sources (all 19 scripts
     matched).
   - It deletes `Tests.Damage.RespawnGrace.spec` and `Tests.Hud.RespawnGrace.spec`.
3. The old behaviour (MinDelay 2.5 s, respawn at the countdown's 0) comes back.

A quicker behavioural rollback without code: `PlayerConfig.Respawn.RespawnNow.AutoGrace = 0`.
- Players respawn at the countdown's 0 again.
- The button is never usable, because there is no early window.
