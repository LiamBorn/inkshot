# PartyUI round 2 — match-parties (2026-11-08)

Owner: session **match-parties** (matchmaking + match servers). Contract: `reference/party_ui/build/r2/CONTRACT.md`.
Studio only, nothing published. Rollback copies of every script below (before this work): `ServerStorage.PartyUI_Rollback_R2`.

## What changed, for players

- **D8** Free-for-all takes parties: no code from me (config pushed by the lead); the two spec pins now say 4.
- **D10** a party dropping into a running TDM / CTF match lands on one team, and the arcade vote's next match keeps it on
  one team (behind `QueueConfig.Matchmaking.PartyDropInTogether`, on).
- **D9 (match side)** a party comes back to the lobby together (behind `QueueConfig.Party.KeepAfterMatch`, on): the party
  leader's LOBBY takes every member present along; at the match end each party travels in its own call. Every party trip
  writes a `PartyTrips` record first (the lobby re-forms the party from it) and carries `ReturnData.Party = { Id }`.

## Checksums (before → after: bytes / `(h*31+byte) mod 2^32`)

| Script | Before | After |
|---|---|---|
| `Services.MatchmakingService` | 66209 / 2765723668 | 72057 / 758108052 (review fixes; first round 72106 / 2476713230) |
| `Services.MatchmakingService.Launcher` | 6568 / 3610204393 | 6942 / 2838620696 |
| `Services.MatchmakingService.OpenMatches` | 19195 / 2280845285 | 22698 / 2124076309 |
| `Services.MatchmakingService.MatchPlaceReceiver` | 44234 / 863540931 | 63738 / 3899553484 (review fixes; first round 60663 / 3956597851) |
| `Services.MatchService` | 25192 / 3801256076 | 25717 / 1119049915 |
| `Services.MatchService.MatchMachine` | 141353 / 2806631555 | 144248 / 2639422485 |
| `Services.BotService` | 60567 / 406643623 | 61342 / 4177584493 |
| `Tests.Social["Structure.spec"]` | 10657 / 1894108001 | 10752 / 3977902898 |
| `Tests.Lobby["GamemodesMinimal.spec"]` | 32881 / 1027664722 | 32976 / 2880579065 |
| `Tests.Social["PartyMatch.spec"]` (new) | — | 32518 / 2435277579 (review fixes; first round 29274 / 2753363213) |
| `Tests.Social["OpenMatches.spec"]`, `["MatchVote.spec"]`, `Tests.MatchEnd["MatchServerLobby.spec"]` | unchanged | 19931 / 3340055443, 34223 / 3958399818, 20291 / 3606952528 |

Every after-value was verified with a `loadstring` compile check. Exact local copy of the new spec:
`match-parties/PartyMatch.spec.lua` (checksum verified).

## Per script

**OpenMatches** — `Claim(queueId, psid, userIds, party?)` stores `Parties[party.Id] = { Leader, Members }`; `IsAdmitted -> (boolean, party?)`;
`Keep` prunes a party when none of its members is admitted or here; `parse` validates `Parties` (a bad party is dropped, not the
entry; ≤ 16 parties, ≤ 8 members); `placeLate` claims a party entry's seats under its name.

**Launcher** — `LaunchRequest.Parties`, passed into the record. **MatchmakingService `launchPlan`** builds it from the plan's entries with a
`PartyId` and 2+ `UserIds`.

**MatchPlaceReceiver** — `MatchRecord.Parties` (`parseRecord`: ≤ 16, members on the roster), `ReturnData.Party`; options `PartyTrips` /
`KeepParties` / `TripTtl` / `PartyTeams` (defaults: the real `SocialKit.PartyTrips`, `Party.KeepAfterMatch`, `Party.TripTtl`,
`Matchmaking.PartyDropInTogether`); pure `nextTeams(userIds, previous, teamCount, groups?)` (a party never splits; solos move
first; a whole party moves only when that brings the teams closer; `groups` nil behaves exactly as before), pure
`lateTeam(members, teams, placed)`, `nextSettings(..., groups?)`; receiver `AddParty` and `AssignLateTeam` (the record's
TeamAssignments), parties in `GetState().Parties`. `Leave`: the party's leader (else the first member here when the leader never
arrived) takes every member present along, everyone else leaves alone and drops out (leadership passes on in Members order);
`ReturnAll`: each party's members here in their own call (the record first), everyone else in one call; requeue reasons
(`NoMatchRecord`, `StartFailed`, ...) stay one call with no party (they re-queue alone). QUIT MATCH and disconnects drop out.

**MatchService / MatchMachine** — NEW `AssignLateTeam(userIds, teamId)`: a fresh frozen copy of `Settings.TeamAssignments` (a fresh frozen
`Settings` around it), and any listed player **already in the match** moves to that team now (`SetTeam`, a new `SpawnNow` in Intro /
live phases, `_enforceTeamSize` keeps TeamSize: bots move first). Returns `NoMatch`, `NotJoinable`, `NotTeams`, `BadTeam`, `BadUsers`, `Failed`.

**BotService** — making room for a joining human prefers a bot on the joiner's assigned team (behind the flag); so does
**`ensureInMatch`'s** own Full fallback.

**MatchmakingService** — `placeLateParty` (team choice: `lateTeam` on the roster + assignments, recorded on the receiver and on MatchService;
idempotent), called from `ensureInMatch` (via `admitLate`, which also does `receiver:AddParty`) and from `keepOpenMatch` after every
`Keep`. A placement failure is logged, never fatal (a valid seat is never refused because of it).

## A finding that changes the design (for the lead's records)

The contract has `AssignLateTeam` run BEFORE the combatant joins. In the live flow that order does not exist for the first arrivals:
`CharacterService` registers a player's combatant inside `Players.PlayerAdded`, and `MatchMachine.HandleCombatantAdded` admits them right
there (on the balancer's team), before the match server can ask the registry who they are (`IsAdmitted` yields). So:
1. `MatchMachine.AssignLateTeam` also moves a listed player who is already in (and respawns them at their new base).
2. `keepOpenMatch` places every party that claimed seats at the next registry `Keep` (every `OpenMatchRefresh`, 5 s), which is usually before
   it lands (a claim -> ticket -> `TeleportDelay` 3 s -> teleport leaves several seconds), so most parties never need the move.
3. The "already placed" rule in `lateTeam` means placed **on purpose** (`TeamAssignments`), not "on the roster": a member the balancer just
   admitted does not decide the party's team, or the party would just follow the balancer.

## Specs (Edit mode, filtered runs)

Final batch on the final code: Social/ **422 passed, 0 failed, 7 skipped** (includes `Social/PartyMatch` 38) · MatchEnd/ **281/0** ·
Lobby/GamemodesMinimal **23/0** · Match/ **308/0**, 4 skipped. Also Bots/ **115/0**, 8 skipped, Rotation/ **128/0**, 4 skipped.

`Social/PartyMatch` covers: `parseRecord` Parties, `nextTeams` groups, `nextSettings`, `lateTeam`, `OpenMatches` Claim / IsAdmitted / Keep /
parse / placeLate on `MockMemoryStore`, the receiver's Leave / ReturnAll / QUIT / disconnect / AddParty / AssignLateTeam / KeepParties off (fake
`PartyTrips`) plus one round trip through the real `PartyTrips` module, and `MatchMachine.AssignLateTeam` on the fake environment (frozen
copies, moved player + respawn, TeamSize overflow, refusals).

Note on the Studio lock: my final batch started about 08:56:50 while the lead held `.studio_lock` (my lock check ran in the same tool batch as
the run, so I missed it). The lead was told. All of the lead's and my runs in that window passed.

## Review fixes (later on 2026-11-08, the lead's independent review; all three findings verified against the code)

Only `MatchPlaceReceiver`, `MatchmakingService` and `PartyMatch.spec` changed (checksums in the table above).

- **Finding 3, travellers unguarded during the record write.** `sendPartyTrip` now sets `sentBack`, removes the party and marks the players
  `onTrip` BEFORE the `PartyTrips.write` yield, so `playing()` no longer counts them (`startNext` can't seat them) and a `ReturnAll` in that window
  can't send them again. `returnEveryone` also leaves out `onTrip` players: `sentBack` alone would not have been enough, because the end-of-match
  call sends everyone present, already-sent players included. That is unchanged for players not on a party trip (a quitter still in the server
  is re-sent as before), and with KeepParties off nothing changes at all.
- **Finding 4, trips in series.** `returnEveryone` runs each party's trip with `task.spawn`, so one party's write and teleport hold up nobody else.
  `deliver` (the last step before every teleport, not only party trips) drops players whose `Parent` is nil: `TeleportWatch:Send` passes its list straight to
  `TeleportAsync` and does not filter.
- **Finding 5, ghost parties.** A leader's trip that ends with fewer than two travellers deletes the party. The team counts no longer use the
  receiver's memory: `MatchmakingService` keeps the last Keep's `Parties` (`claimedParties`) and the new pure `MatchPlaceReceiver.lateRows` counts an
  assigned-but-absent player only while they are here or their party is still listed by the registry, so a no-show stops counting when `Keep` drops it.
- **`lateTeam` and TeamSize: left as is, with a comment.** The team with the fewest humans is the only one that could fit a party, so a capacity test could only
  change the case where NO team fits (impossible while MaxHumans 4 = TeamSize 4); even then one over-full team beats a split party
  (`_enforceTeamSize` moves bots off it first).

Specs after the fixes (under `.studio_lock`): Social/PartyMatch **42/0** (the 38 before + a ReturnAll during the record write sends nobody twice, a one-traveller
trip leaves no ghost, two for `lateRows` including a no-show party stops counting) · Social/MatchVote **28/0** · MatchEnd/ **281/0** · Social/OpenMatches **16/0**.
`deliver`'s `Parent` filter only acts on real `Player` instances, so it has no spec (Edit-mode fakes are tables); it is covered by reading the code and by the live check below.
Compile-checked, and `PartyMatch.spec.lua` re-saved (checksum verified).

## Can only be checked on the published place with two accounts

- A party queuing TDM / CTF drops into a running match on one team, in real teleports (bot seats on the right team freed, the arrival
  screen's team colour right, no visible double spawn for the first member).
- `BotService`'s make-room preference and `ensureInMatch`'s Full fallback (live services; no spec).
- The party leader's LOBBY (show / vote) and the match-end trip re-forming the party in the lobby (`PartyTrips` + party-server's arrival path).
- A member QUIT MATCH / disconnect dropping out and leadership passing on, on real servers.
