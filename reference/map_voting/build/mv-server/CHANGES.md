# mv-server — map voting build, server side of the lobby rotation vote (2026-10-22)

Contract: `../CONTRACT.md` ("Data contract", "Options"); plan `../../PLAN.md` §6 O1-O7, §14, §16 (all ★). Studio
`42a5d023-6816-4654-b4b1-d3f436360906` (WIP, Edit). Checksums are `(h*31+byte) mod 2^32` (`checksum.py`).

## What changed

**RotationRules** (append-only section, pure, shared with mv-match's MatchVote):
- `OptionId(mapId, modeId) -> "<MapId>:<ModeId>"`.
- `PickModeOptions(candidates, voteModes, last, random, replay?) -> { { Id, MapId, ModeId, Replay } }`: one option
  per mode of `voteModes` (in that order, duplicates once) that a candidate hosts (`candidates[i].Modes`); a mode no
  candidate hosts drops out. The mode just played keeps the map just played (Replay = true) while that map still
  hosts it, unless `replay == false`; every other mode takes a random host avoiding `last.MapId` when another host
  exists. Replay is true exactly when the option is last map + last mode. One NextInteger per mode whose pool has
  more than one map (a one-map pool draws nothing). Does not read RotationConfig (the caller passes VoteReplay).
- `ResolveVoteOption(options, optionId?, mapId?) -> string?`: OptionId exact; else the first option on MapId.
- TallyVotes unchanged (works on option ids).

**RotationMachine**:
- Mode options when `RotationConfig.VoteModes` is a non-empty list: `_openVote` builds options with
  `PickModeOptions` (last = the round just played: new `_previousMapId` + `_previousModeId`), Id
  "<MapId>:<ModeId>", DisplayName = the map's, Replay. Ballots / MyVote / Votes / Voters by option Id.
- The lock (`_lockModeVote`): the most voted option (ties / no votes: random among the tied) sets the next round's
  map AND mode (no PickMode); state gets `WinnerOptionId` + `WinnerMapId`.
- `VoteModes` nil = the map-only path, logic unchanged (`_mapOptions` / `_lockMapVote` are the old code; options now
  also carry `Id = MapId`, and `WinnerOptionId = WinnerMapId`).
- New internal `Vote.Locked` flag replaces the `WinnerMapId ~= nil` "locked" checks (`_closeRound`, `SubmitVote`,
  `_checkEarlyLock`, `SkipVote`, `HandlePlayerRemoving`, `Step`): identical whenever a vote has an option; with no
  option at all the lock no longer re-runs at the round close.
- Admin pins, mode options: the pin becomes one concrete map + mode (both = as pinned; map only = an offered card
  on it that is not the previous mode, else PickMode over the map's modes; mode only = that mode's card, else a map
  hosting it) and that card replaces its mode's option (else the last option when the vote is full, else appended),
  at the vote's open or AT ONCE when SetNextRound is called during an open vote (ballots on a replaced card are
  dropped); it wins the lock. A pin applied after the lock (between rounds) updates the locked vote's
  WinnerOptionId / WinnerMapId so the reveal names the round that starts next.
- `ResolveVoteOption(optionId?, mapId?) -> (id?, mapId?)` for RotationService / DevBridge.
- No-team modes (free-for-all, `GetTeamCount == 0`, every combatant on TeamId 0): `_teams()` gives one pool view
  (TeamId 0); bots fill it to `RotationConfig.Modes[mode].MinPlayers` (`_poolSize`; else MinTeamSize; a test /
  admin MinTeamSize override wins); a deploy picks TeamId 0, a bot makes room, `AddParticipant(id, 0)`, rule
  "FreeForAll" (no friend lookups); reconcile refills leavers. Before this, a deploy into an FFA round failed
  ("NoTeam": no team view) and reconcile did nothing.
- Describe gains `PreviousMapId`.

**RotationService**:
- `HandleVoteRequest`: the vote delegate first (the lead's spec for mv-match: `SetVoteDelegate(fn)`, fn returns
  true when it answered); `{ OptionId }` names a card, `{ MapId }` the first card on that map (V1 rollback); the
  reserved `"Lobby"` answers `NotAnOption` with no security report; answer
  `Notify MapVote { Ok, Reason?, OptionId? (the card named), MapId? (the request's, else the card's map) }`.
- `SetVoteDelegate(delegate?)` (new public API).
- DevBridge `Vote { UserId?, OptionId | MapId, Fake? }`: resolves like the remote; `Fake = true` with a UserId nobody
  in the server has = a stand-in voter (Studio checks of ties / crowds in a one-player playtest).
- `SubmitVote(player, optionId)` doc / param name (still "BadMap" for a non-string).

**RotationConfig**: `VoteModes = { "CaptureTheFlag", "TeamDeathmatch", "FreeForAll" }`, `VoteReplay = true`,
`Modes.FreeForAll = { Duration = 300, ScoreLimit = 15, MinPlayers = 8 }` (arcade QuickFreeForAll: playlist Duration
nil + MatchFormer ScoreLimit nil = FreeForAllMode's 300 s / 15 splats; bots to 8 like the arcade lobby; no
OvertimeMax: FFA has no overtime), "FreeForAll" added to both maps' Modes, types `VoteModes`, `VoteReplay`,
`RotationModeSettings.MinPlayers`, dated header.

**Shared.Types.Net** (vote types only): `MapVoteRequest = { OptionId: string?, MapId: string? }`;
`RotationVoteOption = { Id, MapId, ModeId: string?, DisplayName, Replay: boolean?, Votes, Voters }`;
`RotationVote` + `WinnerOptionId: string?`; `RotationState` + `Source: "Match"?`.
Deviation from CONTRACT.md: `ModeId` is optional because the map-only rollback path has no mode per option.

**RequestSchemas**: `RequestMapVote` = closed table with exactly one of OptionId / MapId, each 1-64 byte UTF-8
(hand-written validator over `Schema.table`; "Lobby" passes). **Remotes**: RequestMapVote description + comment only.

**Specs** (Tests.Rotation.*, UIKit.Contracts, QA.Integration.RemoteFuzz): see "Specs" below.

## Files (before -> after, bytes / checksum)

Pushed 2026-10-22 ~21:40Z in one ChangeHistory recording "Map voting mv-server (rotation mode options)" (pass 1
checked every live source against `before/` first; every target verified "match, compiles" after). Exact copies:
`before/` (= the live sources at the pull, `before/SUMS.txt`) and `after/` (= what is live now, `after/SUMS.txt`).
Push snippet: `work/push.lua` from `push_manifest.json` (gen_push.py, port 8897).

| Script | Before | After |
|---|---|---|
| ServerScriptService.Server.Services.RotationService.RotationRules | 8006 / 2264416245 | 12688 / 3537557730 |
| ServerScriptService.Server.Services.RotationService.RotationMachine | 67118 / 923290748 | 82995 / 155810052 |
| ServerScriptService.Server.Services.RotationService | 39632 / 1183356265 | 44645 / 3571346572 |
| ReplicatedStorage.Shared.Config.RotationConfig | 5859 / 4172557851 | 8187 / 1813532422 |
| ReplicatedStorage.Shared.Types.Net | 21296 / 1429948813 | 22940 / 1652015908 |
| ReplicatedStorage.Shared.Networking.RequestSchemas | 5480 / 4161326851 | 6305 / 3550213110 |
| ReplicatedStorage.Shared.Networking.Remotes (doc line + comment) | 13877 / 704329971 | 14101 / 3338441595 |
| ServerStorage.Tests.Rotation.Support.RotationFakes | 15065 / 2711561953 | 18041 / 1488790199 |
| ServerStorage.Tests.Rotation.RotationRules.spec | 12584 / 1796051357 | 20968 / 1942549228 |
| ServerStorage.Tests.Rotation.RotationMachine.spec | 50094 / 2978012229 | 64577 / 1036488082 |
| ServerStorage.Tests.Rotation.AdminRound.spec | 14183 / 3607296741 | 21333 / 2112599619 |
| ServerStorage.Tests.Rotation.Integration.RotationLive.spec | 19154 / 1609123237 | 22304 / 1722220843 |
| ServerStorage.Tests.Rotation.Integration.FreshBotsLive.spec | 15627 / 3780472659 | 16400 / 2553601068 |
| ServerStorage.Tests.Rotation.Integration.FriendsLive.spec | 10099 / 580081119 | 10872 / 3260742180 |
| ServerStorage.Tests.Rotation.Playtest.FreshBotsRounds.spec | 5317 / 1188836879 | 6120 / 577840923 |
| ServerStorage.Tests.UIKit.Contracts.spec | 16450 / 722256149 | 18708 / 1220547304 |
| ServerStorage.Tests.QA.Integration.RemoteFuzz.spec | 24148 / 4157290905 | 24369 / 2299238686 |

Not changed (no edit needed): Admin.MatchCommands.spec (fake RotationService; SetNextRound API unchanged),
Match.RotationSupport.spec, Rotation.VoteCountdown / RotationGuards / AdminRotation / MatchServerBoot / FriendLinks specs.

## Specs (filtered runs, Edit mode)

| Filter | Before (baseline today) | After |
|---|---|---|
| Rotation | 118 / 0 / 4 | **140 / 0 / 4** (+21 new tests; +1 because the filter also matches UIKit/Contracts' RotationConfig describe) |
| Admin/MatchCommands | 38 / 0 | 38 / 0 |
| UIKit/Contracts | 9 / 0 | **10 / 0** (+1: VoteModes / VoteReplay / FreeForAll pins) |
| Core/Contracts | 10 / 0 | 10 / 0 |
| Match/RotationSupport | 11 / 0 | 11 / 0 |
| Hud/Vote | 9 / 0 | 9 / 0 |

New tests: RotationRules.spec "mode options" (7): VoteModes order + Ids + REPLAY, random hosts avoiding the map just
played / only host keeps its modes / same seed, a mode nobody hosts drops out + duplicates + empty inputs, replay off
+ moved mode + nothing played, the arcade one-map pool (exact cards, no Random draws), ResolveVoteOption + TallyVotes
on option ids, the map-only rule unchanged. RotationMachine.spec "mode options" (9): cards / Replay / names / empty
voters; ballots by id + change + same ballot + bare map id refused + "Lobby" refused + ResolveVoteOption + leaver;
REPLAY wins = the same map + mode again (no PickMode) through Resetting / Intro; another card wins (FFA = one pool of
8, looks staged 8 / 10) and the next vote's REPLAY follows; no votes (all three modes can win over 24 seeds) and ties;
full VoteDuration + 2 cards when nobody hosts FFA; VoteReplay off; VoteModes nil rollback (Id = MapId, WinnerOptionId);
free-for-all rounds (TeamId 0 pool of 8, deploy + bot makes room, rule FreeForAll, no friend lookups, refill, admin
MinTeamSize override). AdminRound.spec (5): pinned map + mode replaces its mode's card in place and wins; pinned
mode = its card, pinned map = a card on it (not the previous mode); a pin during the vote swaps the card at once
(ballots on it dropped); a pin after the lock renames the winner; StartNextRound / SkipVote on a mode vote.
UIKit/Contracts: RequestMapVote accepts { OptionId } (incl. "Lobby", 64 chars) and still { MapId }; rejects empty /
65 / non-string / invalid UTF-8 / both / extra field / array / string / nil; RotationConfig VoteModes, VoteReplay,
Modes.FreeForAll, every vote mode listed by a map. RemoteFuzz template: { OptionId = "QaNoSuchMap:QaNoSuchMode" }.
Live specs (playtest only, not run here): RotationLive's vote now checks the mode cards, { MapId } -> first card on the
map, "Lobby" refused unreported, { OptionId }, WinnerOptionId / WinnerMapId, the card's mode played next; it and
FreshBotsLive / FriendsLive / FreshBotsRounds pass TestOverrides.Maps = the maps' team modes only (FFA joined the
rotation and these count two teams; MinTeamSize per map kept as live).

## Checks done in Edit mode

- Candidate filters on the REAL templates: TidewaterPlaza and TestingMap both have pads {1,2} and flag bases {1,2},
  SupportedModes "*"; TDM / CTF / FFA registered, supported and `MapSupport.CanHost` true (FFA needs one pad).
- ModeService's resolver accepts the rotation's FFA round: Duration 300, ScoreLimit 15 (FreeForAllMode: TeamType
  FreeForAll, TeamCount 0, MaxPlayers 10, AllowOvertime false).
- The live V1 VoteModel (19395 / 2380507193, mv-screen's appended copy) on a real mode-vote state: 3 cards keyed by
  MapId (two share a map), `Mine` false everywhere (MyVote is an option id), 2 cards lit as winner after the lock. So
  the V1 screen and VoteModes do not mix: swap V2 in with VoteModes on, or set VoteModes = nil while V1 is live.

## Findings for the lead / other helpers

1. **VoteModes is live now with the V1 screen still in place** (see above): a lobby playtest before the V2 swap shows
   duplicate map cards; a V1 click sends { MapId } = the first card on that map. Rollback = both switches together.
2. RotationVoteOption.ModeId is `string?` (CONTRACT says `string`): nil only on the map-only rollback path.
3. FFA in the rotation needed machine support (fixed here): before, a deploy into a free-for-all round failed
   "NoTeam" and the team fill did nothing (no team view for TeamCount 0). Remaining limits: the FFA roster cap is the
   mode's MaxPlayers 10 (MatchService answers "Full" above it); FFA results have Teams = {} (the client's round-end show
   on FFA was not checked here; arcade servers already run it); free-for-all has no overtime (no OvertimeMax).
4. RequestMapVote has one Net handler (RotationService) on every server: mv-match uses `SetVoteDelegate` (confirmed
   with mv-match by message; they feature-detect it). The "Lobby" OptionId is answered NotAnOption here, unreported.
   mv-match confirmed after this push: MatchVote now runs on the live PickModeOptions / ResolveVoteOption / OptionId
   (Tidewater -> CTF, TDM, FFA cards, REPLAY on the mode just played) and calls
   `pcall(rotation.SetVoteDelegate, rotation, fn)` (nil to clear); their Social 284/0/7 and Social/MatchVote 28/0
   after it; no new remote ({ OptionId = "Lobby" } = leave now on a vote server).
5. Pre-existing, not from this change: the live Rotation/Integration specs assume 5 v 5 (PER_TEAM = MinTeamSize), but
   TestingMap rounds are 10 v 10 since 2026-10-09 (Maps[].MinTeamSize), so a TestingMap round fails their team counts.
   Kept as is (decision for the lead: e.g. MinTeamSize = PER_TEAM in their OVERRIDES).
6. DevBridge for the live checks: `RotationService.DevBridge:Invoke("Vote", { UserId = 156, OptionId = "...", Fake =
   true })` adds a stand-in voter (a tie or a crowd in a one-player playtest); `{ MapId = ... }` votes the first card on
   that map.

## Live checks owed (lead, one playtest at a time)

- A lobby rotation vote end to end with the V2 screen: 3 cards CTF · TDM · FFA, REPLAY on the round just played, a
  click (OptionId) and its Notify answer, a change, a DevBridge Fake voter tie, the winner's map AND mode next.
- An FFA rotation round on TidewaterPlaza (e.g. admin `map TidewaterPlaza` + `mode FreeForAll` + `startround`, or
  `SetNextRound("TidewaterPlaza", "FreeForAll")` + `StartNextRound()` from a temp server Script): 8 combatants, a
  deploy (SpawnAction "Deploy") joins it, scoring to 15, results + vote after it.
- RequestMapVote on a match server through mv-match's delegate (arcade vote) and "Lobby" there.
- The playtest-only specs: Rotation/Integration (RotationLive, FreshBotsLive, FriendsLive), Rotation/Playtest, and
  QA/Integration/RemoteFuzz (the new template).

## Rollback

`RotationConfig.VoteModes = nil` (map-only cards; the mode picked after the lock; options keep Id = MapId) and, for
D3, "FreeForAll" out of both Maps' Modes. Whole files: `rollback.lua` (from `rollback_manifest.json`: writes `before/` back, each guarded by its `after/` checksum; serve this folder on 8897 first: `python3 ~/.claude/skills/roblox-ui-go-live/scripts/serve.py 8897 <this folder>`).
