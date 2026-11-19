# CTF: a capture counts even when your own flag is gone (2026-10-11)

User request (verbatim): "Also make it so that during the capture the flag a bug that I noticed. When a teammate or
enemy got a flag and if they try to return it back to there flag, it wont count as a point if there flag is gone.
(So make it o that they are able to do this even if there flag is gone)"

## Root cause

It was the classic CTF rule, written on purpose (Chat 15): `Shared.Objectives.FlagRules:Step` step 3 only scored a
carrier touching its own stand `and own.Status == "Home"`. With the own flag carried by an enemy or lying dropped,
standing on the stand did nothing. The bots followed the same rule: `UtilityAI.FlagObjective` marked such a carrier
`Waiting` (BotBrain shuffled it around its base instead of scoring), and in a standoff (both flags out) every bot
hunted the enemy carrier.

What was already right and is unchanged:
- The capture target is the stand point (`own.HomePosition`), not the flag model, so it works with the flag away.
- The stand stays visible: `ObjectiveService.FlagVisual` keeps the base disc at home; only pole + banner travel.
- Dedupe: step 3 visits each flag once per tick and sends the captured flag home at once, so later ticks find no
  carrier. Non-live phases: `ObjectiveService.evaluate` returns unless `MatchPhases.IsLive`, and
  `MatchMachine.HandleObjectiveEvent` drops events outside live phases / with frozen scores.
- Base forcefields: every flag stand on the three rotation maps is outside every `BaseZone` (Edit-mode probe:
  TestingMap 49 studs from its own zone, TidewaterPlaza 49.6, TestArena 6.0; never in an enemy zone), so a carrier
  is never fenced off its own stand. NavGrid zones only block ENEMY zones, so bot carriers path home as before.
- The client has no CTF objective HUD (nothing listens to `ObjectiveUpdated`); banners are the server's
  "FLAG CAPTURED!" etc. No "your flag must be home" text existed except the mode description.

## Decision: the carrier's own flag

Left exactly as it is (still carried by the enemy, or still on the ground with its ReturnAt timer). The captured
enemy flag goes home as before. Nothing in the code needed a reset.

## Edits (Studio, place WIP; small multi_edits, each marked "(2026-10-11 ...)")

- `ReplicatedStorage.Shared.Objectives.FlagConfig`: new `RequireOwnFlagHome = false` (type + header doc).
- `ReplicatedStorage.Shared.Objectives.FlagRules`: `Settings.RequireOwnFlagHome: boolean?` (nil = FlagConfig;
  non-boolean errors), resolved into `_requireOwnFlagHome`; new `FlagRules:RequiresOwnFlagHome()`; step 3 now
  `(own.Status == "Home" or not requireHome)`; header rule text.
- `ServerScriptService.Server.Bots.UtilityAI`: `FlagObjective(..., attacker, requireOwnFlagHome?)` (default
  FlagConfig). Without the rule: `Waiting` is never set (carrier runs straight onto its stand) and a standoff no
  longer makes the attackers hunt (attackers Escort their carrier, defenders still Hunt). BotBrain's call is
  unchanged (4 args -> FlagConfig default).
- `ServerScriptService.Server.Bots.BotBrain`: comment only (the wait branch is the classic rule's).
- `ReplicatedStorage.Shared.Config.BotConfig`: comments only (Objectives doc block, Wait* fields).
- `ReplicatedStorage.Shared.Modes.ModeCatalog`: CTF Description "Steal the enemy flag and bring it to your base to
  score." (was "... bring it home while yours is safe at base.").
- `ServerScriptService.Server.Modes.CaptureTheFlagMode`: header doc + the same Description fallback.
- Specs:
  - `ServerStorage.Tests.Objectives.FlagRules.spec`: `newRules(requireOwnFlagHome?)`; new tests: the switch follows
    FlagConfig / rejects non-booleans; scores with the own flag carried by an enemy (who keeps it); scores with the
    own flag dropped (keeps spot + ReturnAt, still times out); one arrival scores exactly once and both standoff
    carriers score on the same tick; the old "waits while ... away" test kept, pinned to `RequireOwnFlagHome = true`.
  - `ServerStorage.Tests.Bots.UtilityAI.spec`: own flag carried / dropped -> Carry, not Waiting; default follows
    FlagConfig; classic wait + standoff hunt kept with `true`; standoff without the rule: attacker Escort, defender Hunt.
  - `ServerStorage.Tests.Bots.BotBrainTactics.spec`: the carrier test follows FlagConfig: with the default the carrier
    runs from 38 studs out onto its stand in 4 s with no shuffles; with the rollback the old Chat 45 wait test runs.
  (Spec names have a dot: renamed to a plain name, multi_edit, renamed back.)

## Checksums ((h*31+byte) mod 2^32 of .Source)

| Script | before | after |
|---|---|---|
| Shared.Objectives.FlagConfig | 3554996130 (2174 B) | 3367398710 (2906 B) |
| Shared.Objectives.FlagRules | 3201192790 (17450 B) | 4015882537 (19397 B) |
| Server.Bots.UtilityAI | 3967729704 (13590 B) | 2623260231 (14438 B) |
| Server.Bots.BotBrain | 1338605182 (54059 B) | 147722990 (54275 B) |
| Shared.Config.BotConfig | 2125145970 (28790 B) | 1969360028 (29236 B) |
| Shared.Modes.ModeCatalog | 2686229092 (4598 B) | 2656326189 (4684 B) |
| Server.Modes.CaptureTheFlagMode | 2839032917 (13044 B) | 819055580 (13532 B) |
| Tests.Objectives.FlagRules.spec | 649776388 (11380 B) | 1079703142 (15638 B) |
| Tests.Bots.UtilityAI.spec | 1306141409 (14343 B) | 2994971499 (15741 B) |
| Tests.Bots.BotBrainTactics.spec | 2913094213 (16286 B) | 1950123430 (17135 B) |

`before/` = exact pre-change sources (plus untouched specs read for review); `after/` = the live sources now;
`changes.diff` = unified diff of all of them.

## Specs (Edit mode, filters)

Objectives 29/0/1, Modes/CaptureTheFlag 10/0/1, Bots/UtilityAI 12/0/0, Bots/BotBrainTactics 9/0/0,
Bots/BotBrain 22/0/0, Bots 114/0/10, Modes 122/0/6, Match 606/0/15, Quests 91/0/1. Full suite not run (coordinator).

## Rollback

- Rule only: `FlagConfig.RequireOwnFlagHome = true` (server rule and bots together; every spec holds either way).
- Full: push the `before/` sources back (check the live checksum equals the "after" column first).

## Live checks (owed; scripts in this folder)

- `live_check_capture_own_flag_away.server.lua`: deterministic check through ObjectiveService's test hook (your
  touches faked for 1.5 s): you take the enemy flag, an enemy takes yours, you score on your stand while yours is
  Carried (or Dropped with VARIANT = "Dropped"). Attribute `ServerStorage.CtfGoneCheck`.
- `live_watch_bot_captures.server.lua`: logs every real capture with the capturer's own flag status
  (`ServerStorage.CtfCaptures`).
