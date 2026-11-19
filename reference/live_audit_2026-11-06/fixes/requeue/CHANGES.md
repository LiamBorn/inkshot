# Re-queue a player bounced from a closed match (lead, 2026-11-07)
Optional leftover #2 from `../../FINDINGS.md` (the user: "Fix them"). The "Matchmaking player prioritization" session
left this lobby-side piece for us.

**Before:** a searcher placed in a match whose server had no match for them came back to the lobby with their search
lost. That happens when the server closed (a fresh instance: NoMatchRecord), the record was unreadable, the seat was
gone (NotInMatch), nobody else arrived, or the start failed.

**Now:**
- **Match server** (`MatchPlaceReceiver.sendToLobby`): for `REQUEUE_REASONS` (NoMatchRecord, RecordUnavailable,
  NotInMatch, NobodyArrived, StartFailed), each player's trip-back data carries `Requeue = <the playlist they came
  for>`.
  - The playlist comes from their arrival TeleportData (Kind "Match", not a reconnect), read by the new
    `options.JoinQueueOf` (default `Player:GetJoinData()`) and `MatchPlaceReceiver.joinQueueFromData`.
  - Players are grouped per playlist; anyone without one goes back as before.
  - MatchEnded / Quit / Aborted never re-queue: those players played.
  - `deliver()` is the old send tail, factored out.
- **Lobby** (`MatchmakingService` PlayerAdded, phase 2 only): `MatchReconnect.requeueOf(joinData)` reads `Requeue`
  from a trip-back arrival.
  - It waits until the save is loaded and the client sent ClientReady (`CharacterService:IsClientReady`, ≤ 45 s), plus
    1.5 s.
  - Then `QueueService:Requeue(player, queueId, nil, "TeleportFailed")`, unless the player left, is searching already,
    or is deployed. The banner shows the existing "could not join, searching again".
  - Logged: "user N searches <queue> again after a trip back: ok".
- TeleportData passes through the client, but a forged `Requeue` only queues the player themselves, which they could
  do anyway, and QueueService still checks the playlist and the eligibility.

| Script | Before | After |
|---|---|---|
| MatchmakingService.MatchPlaceReceiver | 41293 / 2595977948 | 44234 / 863540931 |
| MatchmakingService.MatchReconnect | 3324 / 4013229939 | 3837 / 3177349269 |
| MatchmakingService | 64654 / 2579830389 (the matchmaking session's round-2 after) | 66209 / 2765723668 |
| Tests.Social["Teleport.spec"] | 26075 / 2480837228 | 28831 / 1281064694 (+2 tests) |

Exact copies are in `before/` and `after/`. The spec was edited by UpdateSourceAsync (anchor: the end of the retry test).

**Specs (03:24–03:25 UTC):** Social/Teleport 28 / 0, Social/StudioTrip 12 / 0, Social/MatchVote 28 / 0,
Lobby/Matchmaking 32 / 0.

**Not playtestable in Studio.** The Studio trip never re-joins a lobby server, so PlayerAdded with a Return never
happens there. Live check after publishing: queue an arcade mode, get placed into a match that just closed (rare), and
expect "searching again" in the lobby.
