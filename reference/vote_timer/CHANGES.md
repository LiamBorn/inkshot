# Map vote countdown skipped seconds (bug #4), 2026-10-11

User report: "While testing i noticed when voting it skips the actuall time like from example 8 seconds goes to 1 second. so it shouldnt do that okay."

## Root cause

It's on the server: Chat 39's **early vote lock** in `ServerScriptService.Server.Services.RotationService.RotationMachine`.

- `SubmitVote` (and every `Step`) calls `_checkEarlyLock(now)`. Once **every human present** has a ballot, it sets `vote.EndsAt = now + RotationConfig.VoteEarlyLock` (1.5 s) and re-broadcasts.
- Bots never vote, so in a solo playtest the user's own ballot is "everyone voted". `Vote.EndsAt` jumped from about 8 s away to 1.5 s away.
- The client is correct. `MapVotingScreen.Step` runs every frame and calls `VoteModel.build(vote, Workspace:GetServerTimeNow())`, which computes `ceil(EndsAt - now)`. Both sides use `GetServerTimeNow` (RotationService `liveEnvironment().Now`), so the clocks are not mixed up. The client just showed the new deadline: 8 then 2 (for about 0.4 s, after the 10 Hz broadcast) then 1. That is "8 goes to 1".
- Pure-model proof (`repro.lua`, the live config numbers on RotationFakes plus the real VoteModel):
  - before: `10 9 8 [vote] 2 1`, locked at t+1.5 s with MatchService still in Results;
  - after: `10 9 8 [vote] 7 6 5 4 3 2 1`, locked at EndsAt.
- Ruled out:
  - no other code moves `Vote.EndsAt`, except admin `SkipVote`, which is on purpose;
  - no rounding problem (ceil with a 1e-6 epsilon);
  - the screen redraws every frame, not only on replication;
  - no tween touches the countdown text (`UiFx.SetText` every frame).

## Fix

The vote always runs its full `VoteDuration`, and the server stays authoritative.

- `Vote.EndsAt` never moves, so the countdown reads every second 10…1. At 0 the server locks: the first Step at or after `EndsAt`, or MatchService's Results end / Resetting → `_closeRound` → `_lockVote`, up to 0.1 s earlier. The early lock is kept behind a switch, so rolling back is a one-line change.

| Script | Edit |
|---|---|
| `ReplicatedStorage.Shared.Config.RotationConfig` | new `VoteLockWhenAllVoted: boolean?` (type + value **false**); `VoteEarlyLock` doc now says it is the reveal's read time (still used by admin `SkipVote`) and the early-lock delay only when the switch is on; dated header line |
| `ServerScriptService.Server.Services.RotationService.RotationMachine` | `_checkEarlyLock` returns at once unless `self._config.VoteLockWhenAllVoted == true`; header (Round end bullet) + function doc updated |
| `ServerStorage.Tests.Rotation.Support.RotationFakes` | fake config gets `VoteLockWhenAllVoted = false` (as RotationConfig) |
| `ServerStorage.Tests.Rotation.RotationMachine.spec` | new test "(2026-10-11, user request) the vote runs its full VoteDuration, also when every human voted"; the Chat 39 test now opts in with `VoteLockWhenAllVoted = true` (the rollback path stays covered); header line |
| `ServerStorage.Tests.Rotation.AdminRound.spec` | "still closes the round after an early vote lock" opts in to the switch; two pin tests that waited 1.7 s for the early lock now wait 10.5 s (the full time) |
| `ServerStorage.Tests.UIKit.Contracts.spec` | pins `RotationConfig.VoteLockWhenAllVoted == false` |
| `ServerStorage.Tests.Rotation.VoteCountdown.spec` (**new**) | end to end on pure models with the LIVE config numbers: a 10 Hz server and a 60 Hz client. A solo human votes at 8 → shown seconds exactly 10..1, each ~1 s, locks at 0 with the ballot. Two humans vote, change, leave → same. Guard: switch on → 8 jumps to 2 |

Not touched: MatchHud (its Chat 43 comment about an early lock moving EndsAt is still right when the switch is on), MapVotingScreen, VoteModel, LobbyController, WeaponController, CameraController.

Copies: `before/` and `after/` hold every changed script (the exact Source). `after/*.diff` holds the unified diffs.

Checksums ((h*31+byte) mod 2^32):

| file | before | after |
|---|---|---|
| RotationConfig | 4624 / 1900652209 | 5535 / 4245472358 |
| RotationMachine | 63442 / 448801796 | 64008 / 4014584473 |
| RotationFakes | 14956 / 2653986547 | 15065 / 220847466 |
| RotationMachine.spec | 47870 / 2528874830 | 50094 / 2978012229 |
| AdminRound.spec | 13923 / 1372543043 | 14183 / 3607296741 |
| Contracts.spec | 11997 / 1995768432 | 12143 / 1425494458 |
| VoteCountdown.spec | (new) | 8118 / 1644111359 |

## Specs (Edit mode, filtered)

| Filter | Result |
|---|---|
| Rotation (all Rotation/* + Match/RotationSupport) | 104 / 0 / 4 (baseline before the change: 99 / 0 / 4; +1 RotationMachine test, +4 VoteCountdown) |
| UIKit/Contracts | 9 / 0 / 0 |
| Hud/VoteModel | 4 / 0 / 0 |
| Hud/VoterIcons | 5 / 0 / 0 |
| Hud/HudData | 12 / 0 / 0 |
| Lobby/LobbyFlow | 15 / 0 / 0 |
| Hud/ResultsTimeline | 17 / 0 / 0 |
| MatchEnd/MatchEndShowcase | 5 / 0 / 0 |
| Characters/AvatarCache | 12 / 0 / 0 |

The Play-mode `Rotation/Integration/RotationLive` was not run. Its vote is 2.5 s and it waits 6 s for the winner, so it still fits without the early lock.

## Other countdowns checked

- **Lobby VOTE plate** (`LobbyController.voteText`, redrawn every frame from `step`): counts to the same `Vote.EndsAt`, so it had the same jump. The server fix covers it. It uses a plain `ceil` without the epsilon, so it reads "0s" for the moment between 0 and the reveal. That is cosmetic, and I didn't touch it: LobbyController is at 199/200 locals.
- **Match clock** (`GameplayScreen.remaining` / TimerModel): RoundEndsAt / MatchEndsAt. Only the admin `time` / `skip` commands move it on purpose, and a score-limit win ends the round. It is not the same bug.
- No "intermission" / "next round in" countdown exists on the client (grep), and the results screen times itself from the Results phase start.

## Behaviour notes / decisions

- With the full time, the winner reveal ("NEXT!" + the winner card pop) reads for about Resetting 1 s + Loading 1 s ≈ 2 s before the next round's Intro hides the panel. This is the pre-Chat 39 behaviour. If a vote everyone finished early used to feel snappier, that was the early lock.
- At 0 the countdown label reads "LOCKED" (a few frames at most) then "NEXT!". It never shows a literal "0s", and that is by design in MapVotingScreen. A literal "0s" would be a one-line text change there.

## Rollback

- Behaviour only: set `VoteLockWhenAllVoted = true` in RotationConfig. Then update `UIKit/Contracts` (the pin) and `Rotation/VoteCountdown` ("the live config runs the full vote" and the two full-time tests), or delete VoteCountdown.spec.
- Full: restore the six `before/` sources with ScriptEditorService:UpdateSourceAsync (check each live checksum equals the `after` value first) and delete `ServerStorage.Tests.Rotation["VoteCountdown.spec"]`.
