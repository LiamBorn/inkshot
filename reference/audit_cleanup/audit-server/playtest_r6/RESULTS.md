# Round 6 measurement playtest (audit-server; 2026-11-14 01:14:57–01:17:34Z, Studio f5befaa2, both locks)

One Play. A Studio rotation round was already running: 8 bots, the Studio player in the lobby (0 humans in the round).
Probe: `r6_probe_server.lua` as a temp, non-Archivable server Script (live modules), plus a 10 s `BotService:GetStats()`
read. Studio Play runs the client and server in one process, so absolute numbers are on the high side, and
the per-label max spikes appear across every label (whole-process hitches, not the labels' own work).

## server frame (PerfProbe, 20 s, 1,187 frames ≈ 59.4 fps)
- Measured work per frame: p50 2.29 ms, p95 7.87 ms, max 24.6 ms.
- BotService 1.702 ms/frame (max 17.7), MovementValidationService 0.452, ProjectileService 0.349, SpecialService 0.151,
  DamageService 0.118, WeaponService 0.086, CharacterService 0.059, MatchService 0.042, PaintService 0.036, RespawnService
  0.033, AimRelay 0.026, SuperJumpService 0.013, BombService 0.010, RotationService 0.005.

## server_match #47, bots (BotService:GetStats, 10 s, 264 ticks)
- Per tick: average 3.24 ms, p95 5.35 ms, max 11.7 ms, against a 4 ms budget; 57 of 264 ticks over budget (22%); 160
  optional jobs deferred; 20,525 A* expansions.
- Section averages per tick (ms): Agents 2.55 = Body 1.27 (BodyDriver 1.17) + Brain 0.52 + Paths 0.46 + Requests 0.50 +
  Refresh (look-ahead) 0.21 + Snapshots 0.12 + Ink 0.10. Searching 0.38 bots waiting per tick.
- Worst sections (ms): Agents 11.6, Agent 9.8, Brain 8.1, Body 6.5, Requests 4.0, Paths 2.5, Ink 0.8.
- Nav graph: 13,291 nodes, 93,358 edges, built in 2.57 s.

## server_match #49, paint
- Per-splat overhead (clipForFields' pcall + closure + require) is 1.01 µs against 0.13 µs for a cached call, so 0.88 µs
  extra.
- Rate: 121 splats/s in the round, so about 0.11 ms per second (0.002 ms per frame).
- It only runs while base-field zones exist: Paint.Enabled is true, but there were 0 zones in this round.

## server_meta #21, profile updates (the Studio player's profile, 18,389 B as JSON)
- `DataService:Update` (a no-op mutator, 200 runs): mean 1,506 µs, max 9,041 µs. It is two deep copies plus a full
  validate.
- `GetProfileData` (one full copy): mean 196 µs. `GetView`: mean 332 µs. So the validate is about 1.1 ms of an update.
- Updates during the window: 0.00/s, because the player was not in the round.
- From the code: QuestService writes damage every DamageFlushSeconds (2 s) while a player deals damage. Splats and
  missions write per event, rewards at match end. That is about 0.5–1.5 updates/s per fighting player, about 1–2% of
  a core at 10 players.
