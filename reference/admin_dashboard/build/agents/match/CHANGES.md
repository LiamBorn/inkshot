# Admin dashboard: match helper changes (2026-10-14)

Scope: PLAN §5.2 N8 (Infinite Special), N12 (Instant Respawn), N14 (pausetimer / freezebots / fillink / rotation), §11 D6 A
(no rewards for a round with admin powers) and D7 A (ready at once, auto respawn after 1.5 s). CONTRACT §1 rules: every
existing script was edited with `multi_edit` hunks only (additions; nothing removed except the 3 lines replaced in place
noted below), every hook is one `Powers` lookup (or one boolean) for anyone without the power.

Checksum = (h*31 + byte) mod 2^32 over the whole source. `before/` = the live source when I started (pulled with
HttpService:PostAsync, checksums matched Studio), `after/` = the live source when I finished (re-read from Studio).
`diff before/X.lua after/X.lua` gives the exact hunks to re-apply after a sync.

## 1. Changed scripts (ServerScriptService.Server.Services.*)

| Script | Before → After | What |
|---|---|---|
| `RespawnService.RespawnModel` | 1562939467 → 2500724111 | Optional env entry `FastRespawn(id) -> seconds?`; `_fastFor`; `_scheduleAfterLife`: with an answer the life is READY now (RespawnReadyAt = splat time, RESPAWN NOW allowed) and the auto respawn comes that many s later. Holds / disabled respawns / SpawnNow unchanged. |
| `RespawnService.Adapter` | 3895365381 → 3782382376 | Requires `AdminService.Powers`; `Adapter.FAST_RESPAWN_AUTO = 1.5`, `Adapter.fastRespawn(hasPower)`; live env `FastRespawn = Powers.Has(id, "FastRespawn")` → 1.5 / nil; `EntryNames.FastRespawn`. |
| `SpecialService` | 527461885 → 786247868 | Requires Powers. `adminFill(record)`: with `InfSpecial` → lock cleared + gauge full (when no special runs). Called from `lockFrom` (use end, cut-short use, every spawn: no lock at all), after a splat's `ApplyDeath`, the Loading reset, `refreshCost` (WeaponId / SpecialId change; through `adminSpecial.Fill`), `Powers.Changed` (power on / new combatant), and a 0.5 s Heartbeat check over the powered ids only (`adminSpecial.Ids`; empty = nothing runs). Spec hook `SpecialService:_AdminRefill(id)`. |
| `MatchService.MatchMachine` | 31473425 → 3515620532 | `PauseClock() / ResumeClock() / IsClockPaused()`, `_holdClock`, `_rehold`, `_dropPause`; `_pause` state; `_stepLive` skips call-outs / time up / FinalPhase switch while paused and moves the published end along every 0.25 s; `_elapsed` / `_remaining` frozen while paused; `_setPhase` drops the pause on any non-live phase; `SetTimeRemaining` keeps a pause (re-holds at the new time). Attribute `MatchClockPaused` (true / false). |
| `MatchService` | 68102667 → 1848179114 | Wrappers `PauseClock / ResumeClock / IsClockPaused` + header line. |
| `RotationService.RotationMachine` | 4014584473 → 923290748 | `_roundsOff`; `SetRoundsEnabled(on) / AreRoundsEnabled()`; `Step` starts a wanted round only while rounds are on; `Enable` waits when off; `Describe().RoundsOff`; optional env `IsClockPaused`; `_roundClock()` (nil while paused) used by `HandleMatchPhase`; `HandleRoundClock()`. 3 lines replaced in place (Enable's `_startNext()`, the `GetRoundEndsAt()` read, Step's `_wantStart` check). |
| `RotationService` | 3933734181 → 1862113711 | `SetRoundsEnabled(on)` (sets RS `RotationOff = not on`, defers a step when on) / `AreRoundsEnabled()`; live env `IsClockPaused`; RS `MatchEndsAt` / `MatchClockPaused` attribute signals → `HandleRoundClock`. |
| `BotService` | 1183808322 → 3141972038 | `botsFrozen`; `SetFrozen(on) / IsFrozen()` (RS `BotsFrozen`); `tickAgent`: frozen → `active = false` (body locked, no fire / bomb / special / super jump: the brain's not-active path). |
| `TurfGridService` | 2014640081 → 267912724 | `FillOwners(ownerId) -> cellsChanged` (TurfGrid.LoadOwners of a filled buffer; void cells stay neutral; new session "Filled" → PaintService PaintReset + snapshot; 0 / no session without a map; raises for a bad owner). Requires PaintConfig. |
| `ProgressionService.RewardPolicy` | 2427698117 → 3524495212 | `isAdminRound(player, usedThisRound)`, `withoutAdmins(resolve, usedThisRound, skipped)`. |
| `ProgressionService` | 2860075566 → 3734052605 | Requires Powers; `ResolvePlayer = RewardPolicy.withoutAdmins(resolvePlayer, Powers.UsedThisRound, adminSkipped)` (an admin's row is skipped like a bot's: no XP, coins, stats, RecentMatches, RewardGranted, Granted); `GetLastGrant().AdminSkipped`; `MatchService.MatchStarted → Powers.ResetRound()`. 3 lines replaced in place (ResolvePlayer, lastGrant line, GetLastGrant's return). |
| `QuestService` | 770079634 → 2849562403 | Requires Powers; `adminRound(player)` gates `deployedPlayer` (live splats, damage, specials, super jumps, flags, pads), the round-end rows, `onGranted` and `countLeaver`. 2 lines replaced in place (deployedPlayer's return, the round-end skip test). |

Untouched (read only): PaintService (its SessionChanged handler already sends Reset + snapshot), ProjectileService,
client HUD (GameplayScreen reads `rotation.RoundEndsAt` first, else `MatchEndsAt`), RespawnNowRules, Powers.

## 2. New specs (ServerStorage.Tests; local copies in `specs/`)

| Spec | Checksum | Result |
|---|---|---|
| `Respawn.FastRespawn.spec` (new folder `Tests.Respawn`) | 2790663684 | 13 / 0 / 0 |
| `Specials.InfSpecial.spec` | 3296786164 | 8 / 0 / 0 |
| `Match.AdminMatchTools.spec` | 4197462874 | 13 / 0 / 0 |
| `Rotation.AdminRotation.spec` | 2232878509 | 10 / 0 / 0 |
| `Paint.FillOwners.spec` | 2007081119 | 5 / 0 / 0 |
| `Data.AdminRewards.spec` (rewards + RewardPolicy) | 1812873709 | 8 / 0 / 0 |
| `Bots.BotFreeze.spec` | 4094613377 | 3 / 0 / 0 |

Each one has a "without the power / switch nothing changes" group.

## 3. Filtered runs after the last push (Edit mode, FreshRequire)

Match 631 / 0 / 15 · Rotation 114 / 0 / 4 · Respawn 115 / 0 / 0 · Specials 40 / 0 / 2 · Bots 117 / 0 / 10 ·
Paint 175 / 0 / 3 · Data 410 / 0 / 2 · Quests 92 / 0 / 1. Extra: Damage 187 / 0 / 3 · Admin 515 / 0 / 1 ·
Security 83 / 0 / 3 · Ranked 83 / 0 / 1 · Modes 122 / 0 / 6.

## 4. Decisions made here

- **Rotation name clash.** `RotationService:SetEnabled / IsEnabled` already exist (SetEnabled(false) aborts the round
  and leaves the rotation; DevBridge / SuspendForTests / specs use it), so the "rounds off" switch is
  `RotationService:SetRoundsEnabled(on) / AreRoundsEnabled()` (RS `RotationOff`). Told `main` (SendMessage). Off = the
  running round, its results and vote finish; then no new round starts and humans stay in the lobby (rotation reads
  "Loading"); on = next round within a Step. `StartNextRound` still starts one round while off. Kept until switched
  back (round ends, Disable / Enable of a test suspension don't clear it). Not the test suspension: that ends the round
  at once and sends humans to the classic flow.
- **BotsFrozen** is kept until switched off (not cleared at round end); new bots of a new round are frozen too.
- **MatchClockPaused** is cleared by any non-live phase (Ended by time / score / EndMatch, an abort, recovery). Pausing in
  Waiting / Lobby / Loading / Intro / Ended / Results / Resetting (map vote) answers NotLive / NoMatch; overtime answers
  Overtime; inside a transition Busy; twice: (true, "AlreadyPaused"); resume without a pause: NotPaused.
- **Frozen HUD clock without a client change.** Clients show the time left rounded up (TimerModel). While paused the server
  publishes `MatchEndsAt` / `PhaseEndsAt` = now + (the shown whole second − 0.001) every 0.25 s (attributes only, no
  MatchStateChanged spam), so every client shows the same number with < 0.75 s of lag tolerance; `RotationState.RoundEndsAt`
  is nil while paused, so GameplayScreen falls back to `MatchEndsAt`. The play clock (`_elapsed`) stops too: time played,
  Participation and DurationPlayed leave the pause out. Up to < 1 s is effectively added to the round on pause (the
  rest of the shown second) only in what clients see; the server resumes with the exact time left.
- **Side effect (a fix):** `RoundEndsAt` now follows `MatchEndsAt` when it moves without a phase change, so the existing
  `time` command (SetTimeRemaining) now shows on rotation-round HUDs at once (before, the rotation kept the old end until
  the next phase change).
- **FillOwners(ownerId):** owner = the TeamId in team modes (TurfGrid owners), 0 = neutral allowed. Projectiles in flight
  are dropped by the new session, as with `clearink`. Combatants' TurfPoints are not credited.
- **InfSpecial:** a bot can have it (Powers.SetForCombatant). A special that is running is never refilled mid-use.
- **D6 A:** `Powers.UsedThisRound` (a power switched on since the round's MatchStarted, or one still on) decides. Quest
  progress already counted live before the power came on stays (it is written at once); nothing after it counts.
- **FastRespawn 1.5 s** lives in `Adapter.FAST_RESPAWN_AUTO` (PlayerConfig is not mine).

## 5. Live checks owed (not run: no playtests per CONTRACT §1)

1. Instant Respawn in a match: death screen shows RESPAWN NOW at once, auto respawn ~1.5 s, Equip frame still shows; a bot
   with the power respawns in 1.5 s.
2. Infinite Special: gauge full and no 5 s lock after spawn / use / splat; the special usable back to back (player + bot).
3. Pause timer in a rotation round: HUD clock stands still on the client (and a 2nd client), resumes from the same
   number; call-outs / countdown don't fire while paused; refused in Intro / Results / vote.
4. Freeze bots: bots stand still and stop firing; unfreeze resumes; survives into the next round.
5. Fill ink: the whole map repaints on clients (snapshot), turf % on the HUD / judging follows; bots' nav ink ok.
6. Rotation off: after the round's results + vote everyone stays in the lobby, SPAWN refuses; on: the next round starts.
7. D6 A: an admin with a power gets no XP / coins / quest progress at round end (ProgressionService:GetLastGrant().AdminSkipped
   names them), a teammate is paid normally.

## 6. Live check fixes (admin-match-live, 2026-10-14 evening; `../../live/match/RESULTS.md`)

Live check results: `../../live/match/RESULTS.md`.
- 9 of 10 checks pass.
- Instant Respawn's Equip frame part needs a decision. It never opens: the 1.5 s auto respawn is shorter than
  EquipController's ~2.45 s open window. Options in RESULTS §1.

**Code review #1, the safety net.** A paused round clock now resumes by itself after `MaxClockPause` seconds and logs
one warning ("clock paused for N s, resumed by itself (MaxClockPause) with X s left"). Until now a pause only ended by
ResumeClock or a phase end, and a Turf War round has no other end. The code review's PowerEffects also releases the
pause when the last admin leaves.

| Script | Before → After | What |
|---|---|---|
| `MatchService.MatchMachine` | 3515620532 → 1363804990 | `CLOCK_MAX_PAUSE = 600`. `_stepLive` calls the new `_autoResume(match, now)` when `now - pause.At >= (config.MaxClockPause or 600)`. It does ResumeClock's maths (PlayStartedAt, RegulationEndsAt, PhaseEndsAt), clears MatchClockPaused, replicates and warns. It isn't ResumeClock because the step holds the busy count, so ResumeClock would answer Busy. |
| `ReplicatedStorage.Shared.Config.MatchConfig` (asked by the coordinator) | 2201741319 → 2642368631 | `MaxClockPause: number?` in the type, `MaxClockPause = 600` in the value. |
| `Tests.Match.AdminMatchTools.spec` | 4197462874 → 920542128 | +2 tests: with Configure MaxClockPause = 20, the pause resumes after 20 s from the same time left, warns once, and the round still ends; with the default, a 60 s pause stays paused with no warnings. 15 / 0 / 0. |

Copies: `../../live/match/before/`, `../../live/match/after/` (MatchService.MatchMachine.lua, MatchConfig.lua,
Match.AdminMatchTools.spec.lua). Hunks: `../../live/match/apply_maxpause*.py`, `apply_matchconfig.py`.
