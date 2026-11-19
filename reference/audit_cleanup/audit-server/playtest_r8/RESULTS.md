# Round 8 bot playtest (audit-server; 2026-11-14 02:39:07–02:45:30Z, Studio f5befaa2, both locks 02:38:38–02:46:11Z)

One Play (QuirkFixes off, today). Probe `r8_probe_server.lua` as a temp, non-Archivable server Script (live modules):
forced rounds on TestingMap through RotationService (SetNextRound + StartNextRound, NoRewards), the Studio player in the
lobby (0 humans in the round, so every server cost below is bots + the match). Studio Play runs the client and server in
one process: the client rendered 20 bots, and the process ran at 30 fps (R6, 8 bots: 59 fps). Absolute numbers are
on the high side.

## Team Deathmatch 10 v 10 (20 bots), 56.1 s, 1,684 frames (30.0 fps)
- **Step total** (PerfProbe, every probed server unit per frame): mean 10.04 ms, p50 7.82, p90 19.37, p95 30.27, p99 44.00,
  max 99.40 ms. 68% of frames over 5 ms (1,144), 49% over 8 ms (824). Per second: about 301 ms of server script work.
- **Per service, ms per frame** (max): BotService 5.429 (498.3: the new map's nav build in the block), ProjectileService
  1.582 (50.2), MovementValidationService 1.355 (26.6), SpecialService 0.675, DamageService 0.417, WeaponService 0.196,
  CharacterService 0.189, RespawnService 0.162, MatchService 0.092, PaintService 0.082, SuperJumpService 0.070,
  AimRelay 0.043, BombService 0.038, RotationService 0.008, ObjectiveService 0.001.
- **Bot tick** (BotService:GetStats): 893 ticks (15.9 Hz: a 30 Hz tick on a 30 fps frame ran every other frame), average
  11.42 ms, p95 26.44, max 498 ms, against a 4 ms budget: 885 of 893 over (99%); 8,636 optional jobs deferred;
  79,076 A* expansions. Per tick: Agents 9.03 = Body 4.40 (BodyDriver 4.00) + Requests 1.83 + Brain 1.58 + Refresh
  0.98; Paths 0.86; Snapshots 0.34; 1.56 bots waiting for a path.
- **Bots:** 22 kills / 22 deaths; 11 grenades thrown, 0 refused for the cooldown (Rejected: only Special:Locked x4); 32
  specials, 11 Super Jumps; StuckHops 46, SearchFails 4, SearchRescues 2, IdleRescues 5; 8 bots with NoProgress at
  the end.
- **Targets** (4 Hz samples of live, active bots): 2,700 samples, 612 with a target, 0 on a spawn-protected enemy.

## Turf War through the rotation's test overrides: unusable (a probe artifact, not a game path)
`SetTestOverrides({ Maps = { TestingMap: TurfWar, MinTeamSize 10 }, RoundDuration 300, ScoreLimit 999 })` started a Turf
War round that kept adding bots: 356 by the end of the block, 2 fps, step mean 375 ms. Play was stopped at once.
The rotation never runs Turf War (RotationConfig.Modes has TDM / CTF / FFA; the Gamemode Selector offers the same),
so players cannot reach it; recorded so nobody forces Turf War through the rotation's overrides again.

## QuirkFixes (A2): not run ON
In Team Deathmatch the quirks did not show: 0 refused throws, 0 protected targets (the tactic modes already filter
them; (b) and (c) are Turf War only). Turf War, where (b) and (c) apply, is not playable today and could not be forced
safely. No difference to measure, so the switch stays OFF (R9B prepared, not pushed).

# Round 8b A/B (the lead's two bot optimizations; 2026-11-14, both locks 03:24:23–03:38:52Z, Studio f5befaa2)

One Play (03:32:17Z), the same setup as R8-3: a forced Team Deathmatch round on TestingMap, 10 v 10 (20 bots), the Studio
player in the lobby; probe `install_probe_8b.lua` (live modules). After an 8 s warm-up, four 50 s blocks back to back in
the same round, the switches set at runtime through their dev / A-B setters (BotService:SetTickOptions { SplitFrames },
MovementValidationService:SetBotFastPath). Both setters were cleared at the end. Studio ran slower than in R8-3 (about 20
fps with the split off, against 30), so compare the blocks with each other, not with R8-3.

| Block | fps | step mean / p50 / p95 (ms) | ms/s of server work | BotService ms/frame | MovementValidation ms/frame | bot ticks (Hz) |
|---|---|---|---|---|---|---|
| Off (today) | 19.8 | 13.24 / 9.20 / 32.36 | 262 | 7.57 | 1.42 | 652 (12.9) |
| Split on | 8.4 | 11.92 / 4.02 / 44.30 | 100 | 6.12 | 0.84 | 293 (5.9) |
| Fast path on | 19.5 | 7.73 / 3.96 / 26.72 | 151 | 4.68 | 0.62 | 536 (10.7) |
| Both on | 4.5 | 20.01 / 14.87 / 45.29 | 90 | 10.61 | 1.36 | 221 (4.4) |

What players could see (per block):
- Off: bots moved 11,615 studs (17.8 per tick), 13 kills / 13 deaths, StuckHops 21, SearchFails 2, 6 bot movement reports
  (Speed / Teleport, which go nowhere), 0 fence flags.
- Split: 5,905 studs (20.2 per tick), 20 / 20, StuckHops 8, 4 reports.
- Fast path: 9,441 studs (17.6 per tick), 18 / 18, StuckHops 20, SearchFails 2, 0 reports, 0 fence flags.
- Both: 7,013 studs (31.7 per tick), 13 / 13, StuckHops 14, 1 report.
- Enemy-ink damage on bots read 0 in every block, Off included. The probe's `Damaged` counter missed it, so this run cannot
  compare it. The fast path cannot change it by construction: the ground sample is taken before the validator, unchanged
  (the spec BotValidationFastPath pins the same demotions and corrections).

## Reading
- **The split (R9E): left OFF.** Both blocks with the split on collapsed the whole Studio frame rate: 8.4 and 4.5 fps,
  against 19.5–19.8 with it off. Bots then ticked 4–6 times a second, moved in bigger steps (20–32 studs per tick against
  about 18) and travelled less in total: a visible change. The measured server script work per second fell, so the lost
  frame time is outside what PerfProbe sees (the engine's physics or replication of half-stepped bot bodies, most likely;
  not isolated). It cannot be judged at a server's 60 Hz from here, and in Studio it is clearly worse.
- **The fast path (R9F): turned ON (R9H).** MovementValidation fell from 1.42 to 0.62 ms per frame (−56%) at the same frame rate.
  That is about 16 ms of server work a second, roughly 0.27 ms a frame on a 60 Hz server. Bot movement per tick was the
  same (17.6 against 17.8 studs), kills, deaths and pathing were in the same range, the base fence never fired either way,
  and the speed / teleport reports about bots (sent to nobody) went from 6 to 0. The larger BotService and SpecialService
  differences between the blocks are bot activity drift (fewer ticks and specials in that block), not the switch: the fast
  path does not touch them.
