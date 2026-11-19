# Wave 2 ownership (admin panel)

Wave 2 started 2026-10-08, while wave 1 was still running. It adds to [CONTRACT.md](CONTRACT.md) §1. Every command module goes in `ServerScriptService.Server.Services.AdminService.Commands`.

Wave-2 helpers never create AdminService. They push their command modules only once `AdminService.Guards` exists in Studio; until then they work locally. Each module must follow CONTRACT §4.2 and pass the server helper's `Catalog.spec`.

| Helper | Port | Engine scripts it may change (additions only) | Commands | Specs (`ServerStorage.Tests.Admin` unless noted) |
|---|---|---|---|---|
| players | 8815 | `WeaponService`: public `RefillAmmo(id)`. `SpecialService`: public `ClearLock(id)`. | `kill`, `respawn`, `god`, `refill`, `charge`, `weapon`, `team` | `PlayerCommands.spec`, plus one spec each for RefillAmmo and ClearLock next to the existing Weapons / Special specs |
| match | 8816 | `MatchService` (+ `MatchMachine`): `EndMatch(reason, {Winner?, NoRewards?})`, `SkipPhase()`, `SetTimeRemaining(s)`. `RotationService` (+ `RotationMachine`): `StartNextRound()`, `SetNextRound(mapId, modeId)`, `SkipVote()`. | `startround`, `endround`, `skip`, `time`, `map`, `mode`, `bots`, `clearink`, `announce` | `MatchCommands.spec`, plus specs for the new Match / Rotation APIs in their folders |
| data | 8817 | none | `give`, `setlevel`, `stats`, `resetdata`, `kick`, `ban`, `unban` | `DataCommands.spec`, `ModerationCommands.spec` |

Rules on top of AGENT_RULES.md:
- Command specs use a fake `ctx` with fake `Services`. They must never write the real Studio profile store, kick, ban, end a real round or fire real remotes.
- Every engine change runs that engine's spec folders (Weapons, Special, Match, Rotation, Modes, Data…), and anything broken gets fixed.
- Local copies go in `reference/admin_panel/code/<helper>/`.
