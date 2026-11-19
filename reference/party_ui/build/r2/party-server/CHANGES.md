# party-server — PartyUI round 2 (2026-11-08)

Built to `../CONTRACT.md`: PartyTrips, D18 invite privacy, D19 Roblox invites, the lobby side of D9, and their specs.
Studio only (WIP place, Edit mode), nothing published. Before copies: `ServerStorage.PartyUI_Rollback_R2`.

## Scripts (bytes / checksum `(h*31 + byte) mod 2^32`)

| Script | Before | After |
|---|---|---|
| `ServerScriptService.Server.Services.PartyService` | 7937 / 2560524738 | 11551 / 1025691737 |
| `.PartyService.PartyCore` | 29099 / 1227215919 | 43007 / 1268223734 |
| `.PartyService.SocialKit.SocialSchemas` | 3207 / 2849057238 | 3221 / 2506132143 |
| `.PartyService.SocialKit.PartyTrips` | NEW | 4455 / 627601837 |
| `ServerStorage.Tests.Social["PartyCore.spec"]` | 20954 / 2923374507 | 51231 / 2067754972 |
| `ServerStorage.Tests.Social["PartyTrips.spec"]` | NEW | 6970 / 2620833196 |
| `ServerStorage.Tests.QA.Integration["RemoteFuzz.spec"]` | 25555 / 2288196285 | unchanged |

Every script compiles (`loadstring`). `PartyTrips.lua` and `PartyTrips.spec.lua` in this folder are exact copies, verified by
checksum. The edited scripts are described hunk by hunk below; their before copies are in the rollback folder.

`RemoteFuzz.spec` needs no change: it has one template per remote, not per action, and its `RequestPartyAction` template keeps
the action `"Kick"`. No Social spec pins the action list. `SocialKit.spec` only samples good and bad payloads.

## What changed

**`SocialKit.PartyTrips` (new).** Exactly the contract's `MAP_NAME`, `parse`, `write`, `read`, `partyIdOf`. `parse` is strict:
Id 1..64 chars of `[A-Za-z0-9_-]`, Leader and Members valid UserIds (1..8 different members, Leader among them), MatchId absent or
1..128 chars, At finite; unknown fields are dropped. `write` and `read` never throw (false / nil, with a log warning).

**`PartyCore`**
- D18: optional deps `InvitePrivacy`, `AreFriends`. While `Config.InvitePrivacy`, `Invite` refuses `TargetPrivate` (Nobody) and
  `TargetFriendsOnly` (Friends, not friends), through `_reject` so they report at Party.Rejected / Info. The check runs first,
  before any party state is read, because `AreFriends` may yield; after a friendship was asked both players must still be here
  (else `TargetNotFound`). "Friends" with no `AreFriends` dep refuses.
- D19: action `"GameInvite"` in `ACTIONS` and `HandleAction` → `PartyCore:GameInvite` (records per inviter, `GameInviteTtl`,
  `MaxGameInvites`, oldest dropped, a repeat renews, no party, no resync; TTL 0 = off, still a quiet success) and
  `JoinFromGameInvite` (per the contract). `Sweep` expires the records.
- D9: `Rejoin`, `Party.TripId`, `_tripParties` (trip id → party id, removed in `_disband`), `GetTripPartyId`.
- `Arrive(player, joinData, options)`: the whole arrival path with its outside world injected (JSON decode, trip read, wait), so
  specs cover it. `InviterFromLaunchData` validates the LaunchData JSON. Order: LaunchData, then TeleportData.
- `friendsCache(check, now, ttl)`: the `AreFriends` memory, here so specs cover it (per pair, either order, errors not kept,
  `Forget` on leave).

**`PartyService`**: `InvitePrivacy` = the target's `DataService:GetView(player).Settings.PartyInvites` (DataService lazily required
in a pcall; not loaded / nil = Everyone), `AreFriends` = `friendsCache` over `Player:IsFriendsWith`, `FriendsCacheTtl`, `Forget` on
PlayerRemoving. On PlayerAdded, after `RestorePlayer`: `task.spawn` + `xpcall(handleArrival)` → `GetJoinData()` → `Arrive`.
`ReadTrip` = `PartyTrips.read(Deployment.GetMemoryStore(), id)`, nil in Studio (no real trips); the match side's `options.Store`
is also `Deployment.GetMemoryStore()`.

**`SocialSchemas`**: `PartyAction` `oneOf` gains `"GameInvite"`.

## Fixes from the independent review (lead, same day)

The first pass was PartyService 10812 / 1152068407, PartyCore 41491 / 4160011842, PartyCore.spec 41572 / 3898918235. Both findings
were checked against that code and were real.

1. **Trip records could be replayed.** A record lives `TripTtl`, and a client can start a teleport with any TeleportData, so a
   kicked member could come back on the same `Party.Id` and be seated again (a recorded Leader would even retake the lead). The
   re-formed party now keeps `Party.Seated`; `Rejoin` refuses a UserId seated once with `AlreadySeated`. The set dies with the party;
   a `PartyFull` refusal doesn't use up the seat.
2. **Privacy didn't cover `JoinFromGameInvite`.** Anyone can file a GameInvite and craft a link, so a NOBODY player could be seated.
   - It now applies `_privacyRefusal(inviter, player)`. The record and party state are read after that possible yield, and both
     players must still be here.
   - `Arrive` calls the new `ArriveOptions.WaitForProfile` before the join (only with an inviter and `InvitePrivacy` on).
     `PartyService.waitForProfile` polls `DataService:IsLoaded` for up to 10 s (`PROFILE_WAIT`), then the profile counts as Everyone.
   - A refused LaunchData now falls through to the trip path; with no trip, `Arrive` still reports the invite's refusal.

## Choices the contract left open

- `JoinFromGameInvite` uses the record up only on success; a refusal (`PartyFull`, `AlreadyInParty`) keeps it until it expires.
- A member's invite when `MembersCanInvite` is off answers `NoInvite` (one of the contract's three refusals).
- `Arrive` returns `"GameInvite"` / `"Rejoin"` or a reason for the log only: `NoInvite`, the privacy refusals, `NoTrip`, `Left`, and the
  `Rejoin` refusals.
- Inviter records outlive the inviter leaving (until TTL): `JoinFromGameInvite` still needs the inviter to be here.

## Specs (filtered, Edit mode, with `../.studio_lock`)

- `Social/Party`: 100 passed, 0 failed, 0 skipped (PartyCore + PartyTrips + PartyModel).
- `Social`: **446 passed, 0 failed, 7 skipped** (final run after the review fixes, every script above at its After checksum). The
  first pass ran 367 / 1 / 7, then 368 / 0 / 7 once the lead fixed `QueueCore.spec`'s FFA pin (18755 / 1190584109). The count also
  includes specs other sessions added meanwhile.
- `Social/PartyTrips`: 14 passed. `Security/InviteFlood`: 1 passed. `Menus/QueueReasons`: 10 passed.
- `QA/Integration/RemoteFuzz` and `Security/Integration/ExploitSimulations`: skipped outside a playtest.

New `PartyCore.spec` groups: invite privacy (D18), Roblox invites (D19), back from a match (D9), Arrive. New `PartyTrips.spec`: parse, store round trip, partyIdOf.
The review fixes added: a kicked member and a departed leader refused after a replay, the first one back counts as seated, the seated
set dies with the party, a seat refused as full can be taken later; Nobody, Friends and the switch off on `JoinFromGameInvite`, a player
leaving or the record expiring during the friendship check; `Arrive`'s fall-through and the profile wait (judged after it, skipped when
not needed, the friend leaving during it).

## Needs a live or two-account check (Edit-mode specs can't reach these)

- D18: real `IsFriendsWith` and real saved `Settings.PartyInvites` (Friends / Nobody) between two accounts.
- D19: a real Roblox invite: `LaunchData` arriving on `GetJoinData()`. The friend only lands in the party if Roblox puts them in the
  inviter's server; elsewhere the record isn't there and they stay solo (`NoInvite`).
- D9: a real party trip back from a match with match-parties' side (trip record + `ReturnData.Party`): leader and member arriving
  in either order, the 4 s wait, leader restored.
- `PartyService`'s wiring itself (`handleArrival`, `GetView`, `IsFriendsWith`, `waitForProfile` on `IsLoaded`) never ran here: no
  players exist in Edit mode.
