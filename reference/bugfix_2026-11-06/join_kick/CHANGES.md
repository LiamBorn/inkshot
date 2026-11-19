# Bug 3 — "joining the game keeps booting players" (2026-11-06)

## What the clip shows
`clip/kick_clip.mp4` (Medal, DivineDutch, 18 s; sheets `clip/sheet_0_18.jpg`, `clip/sheet_labels.jpg`). It is not a kick
message. It's a teleport loop:

| t | screen |
|---|---|
| 0–2.5 s | Roblox's teleport screen (WIP card) |
| 3.0–3.5 s | our loading screen **LOADING 14% · MATCH** (TeleportData Kind "Match") |
| 4.0 s | teleported away again, ~1 s after arriving |
| 4.5–7.5 s | Roblox's teleport screen |
| 8.0–8.5 s | **LOADING 9% · BACK TO THE LOBBY** (TeleportData Kind "Return") |
| 9.0 s | black: teleported away again ~1 s after arriving |
| 9.5–18 s | Roblox's teleport screen again … |

## Cause
Phase 2 matchmaking (reserved match servers) keeps a **reconnect record** per player in MemoryStore
(`MatchReconnect`, map `Inkwave_Reconnect`, `QueueConfig.Matchmaking.ReconnectTtl` = **900 s**). It is written when a
lobby sends a player to a match, and cleared only by `MatchPlaceReceiver:HandleMatchEnded` (Results begin).

- Every lobby's PlayerAdded (`MatchmakingService`) looks the record up and **teleports the player straight to that
  match server's access code**.
- When a player leaves mid-match (closes Roblox), the reserved server empties and shuts down **before** its match
  ends, so `HandleMatchEnded` never runs and the record stays for 15 min.
- On rejoin, the lobby sends them to the access code. Roblox starts a **new instance** of that reserved server, which
  has no match record (deleted after the first read, F3), so it fails with `NoMatchRecord` and sends them back
  (TeleportData Return).
- The lobby finds the same record and sends them again. The loop lasts until the record expires (up to 15 min).

The same stale record also hit:
- anyone a match server sent back for another reason: NotInMatch, Quit, NobodyArrived, StartFailed, Aborted;
- QUIT MATCH players, who were reconnected into the match they had just quit.

Studio never showed it: the Studio trip runs on mocks in one server, and nothing restarts a reserved server there.

## Fix (three guards; any one of them breaks the loop)
1. **Match server sends someone back → forget their record first.** `MatchPlaceReceiver.sendToLobby` calls the new
   local `forgetReconnect(players, wait)` before the trip back:
   - waited on for every reason except `MatchEnded`, so it lands before the lobby's lookup;
   - spawned for `MatchEnded`, whose records MatchEnded already cleared (a safety net).
2. **Match server closes → forget every member's record.** `MatchmakingService.startReceiver` binds
   `game:BindToClose` → `receiver:HandleMatchEnded(nil)`. It only runs while the game runs and is pcall'd; the
   `current()` guard keeps an old Studio-trip receiver quiet.
3. **Lobby: never reconnect a player a match server sent back.** On PlayerAdded the lobby reads
   `player:GetJoinData()`. If `MatchReconnect.isTripBack(joinData)` (TeleportData Kind "Return") is true, it forgets
   the record and skips the reconnect. TeleportData passes through the client, but the worst a forged one can do is
   skip the player's own auto-reconnect.

A reconnect after a real drop still works: a member who only disconnects keeps their record while the match runs.

## Files (Studio, WIP) — checksums (h*31+byte) mod 2^32
| Script | before | after |
|---|---|---|
| `ServerScriptService.Server.Services.MatchmakingService` | 3962106121 (60588 B) | 4194984112 (61815 B) |
| `…MatchmakingService.MatchPlaceReceiver` | 3130067060 (38958 B) | 3281343381 (40456 B) |
| `…MatchmakingService.MatchReconnect` | 3719150841 (2886 B) | 4013229939 (3324 B) |
| `ServerStorage.Tests.Social["Teleport.spec"]` | 2430330036 (22099 B) | 2836788330 (24658 B) |

Exact copies: `before/`, `after/` (each verified against Studio by checksum).

## Specs
- New in Social/Teleport:
  - "forgets the reconnect record of anyone it sends back (no lobby <-> match loop)": NoMatchRecord on a fresh
    instance, NotInMatch, Quit, a plain disconnect keeps its record, HandleMatchEnded(nil) at close;
  - "a lobby never reconnects a player a match server sent back (TeleportData Kind Return)".
- Social/Teleport 25 / 0.
- Social 286 / 0 / 7 skipped; Matchmaking 44 / 0; Queue 99 / 0.

## Owed
- **Publish the place.** Live servers run the published version. Old lobby servers keep the old code until they
  close, but guard 1 is enough: every new match-server instance runs the new code.
- A live check after publishing:
  1. Queue a duel.
  2. Leave Roblox mid-match.
  3. Rejoin within 15 min: you should stay in the lobby, with no MATCH / BACK TO THE LOBBY ping-pong.
  4. Also QUIT MATCH from a duel: you should land in the lobby and stay there.
- Studio playtest (lead, today): the normal duel trip (Join Duels1v1 → deploy → QUIT / L → lobby) still works.
