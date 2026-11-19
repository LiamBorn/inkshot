# Matchmaking: how to test it (Studio simulation, then the live game)

2026-10-20, **mm-code-map**. Written before the build: the DevBridge commands, attributes and log lines marked *(new)* come
from `BACKEND.md` and do not exist yet. Existing log lines are quoted from the code (`MAP.md` line numbers).

---

## 1. What Studio can and cannot prove

| Part | Studio | Why |
|---|---|---|
| Queue rules, formation, Duel sizes, bot timing, reasons | **yes** (specs) | pure modules + LocalQueuePool / MockMemoryStore |
| Two lobby servers sharing one queue, leases, claims, tickets | **specs only** | `Social/Teleport.spec` 230- runs two simulated lobby servers on one MockMemoryStore; a Studio playtest has one server |
| The banner, Gamemodes cards, SPAWN switch, ✖, ADDING BOTS, MATCH FOUND | **yes** (playtest) | real remotes, real QueueService / MatchmakingService with mocks |
| The trip: teleport screen → arrival screen → Duel → results → lobby | **simulated** | the Studio trip (`BACKEND.md` §F): mock teleport, rotation paused, the match runs on the same server |
| Pairing two real players | **yes, on one server** | Test › Clients and Servers › 2 players: both clients on one Studio server queue and get paired |
| `TeleportService` (ReserveServerAsync, TeleportAsync, TeleportInitFailed, SetTeleportGui on screen, GetArrivingTeleportGui, TeleportData) | **no** | Roblox: "TeleportService doesn't support playtesting in Roblox Studio" |
| A real reserved match server booting (`ServerRole = "Match"` from `game.PrivateServerId` / owner 0), no rotation there | **no** (specs with injected game values only) | Studio servers are never reserved servers |
| VIP servers staying lobbies (`PrivateServerOwnerId ≠ 0`) | **no** (specs only) | |
| Real MemoryStore across servers: races, throttling, the quota (1000 + 120 × CCU / min) | **no** | Studio data is isolated and its quota assumes one user (1,120 units / min) |
| The save lock hand-off between two servers | **no** | needs two real servers |
| MatchReconnect after a real disconnect, the group landing in one lobby server | **no** | |

---

## 2. Studio: before you start

- `QueueConfig.Deployment.Mode = "LobbyAndMatch"` and `UseMocksInStudio = true` at boot (QueueService picks its pool in Init:
  QS 90). With mocks Studio never calls MemoryStoreService or TeleportService.
- LoadingScreen `StudioMode` attribute: `"Short"` (default) for quick runs, `"Full"` to see the real 10 s screen.
- Studio in front (memory: tweens and captures stall while Studio isn't drawing).
- Before acting in a running playtest, confirm it is yours (memory rule for this place).
- Specs first, filtered, in Edit (TestRunner): `Social/`, `Modes/Duel/`, `Rotation/RotationGuards`, `Menus/`, `Lobby/`,
  `UIKit/`, `Loading/`, `Equip/`. The full suite once at the end, from a `task.spawn` with the summary written into an
  attribute (the 10-18 / 10-19 recipe), baseline: 6191 passed / 1 known failure (TestingMap validation) / 93 skipped (10-19).

---

## 3. Studio recipe A — one player, the whole flow (simulated trip)

1. Play (Studio's own Play, one client). Wait for the lobby (`PlayerGui` `LoadingDoneAt`, memory recipe).
2. Lobby: the bot rotation runs as today (D7). Check `ReplicatedStorage:GetAttribute("ServerRole") == "Lobby"` *(new)*.
3. Press **SPAWN** (with LobbyScreen `SpawnAction = "Matchmaking"`): the Gamemodes screen opens with the lime menu-open wipe.
   Also press F and pad X: same result. Press SPAWN between rounds (results / vote): it still opens the screen (it must not
   queue a deploy).
4. Pick **1v1**: `RequestJoinQueue {QueueId = "Duels1v1"}`; the screen closes (no wipe); the banner lands "1V1 ·
   MATCHMAKING... · 0:00" and counts. Walk and drag the camera: the banner has no full-screen `Active` frame. Open Loadout /
   Shop: the banner stays (DisplayOrder 54).
5. At **20 s**: "ADDING BOTS..." (client-side from the playlist's SearchExpansion), then the server forms the match:
   - server log: `[MatchmakingService] match <id> formed for Duels1v1: 1 human(s), 1 bot slot(s), map TidewaterPlaza`
     (MMS 341-348);
   - the mock records a reservation (`mock-server-N`) and the ticket; the poll (≤ 2 s) marks the player `Joining` and sends
     `MatchFound {Teleporting = true}`;
   - the banner: "MATCH FOUND!" (lime; QueueStatus `Found`), 1.2 s later "TELEPORTING...", the lime splat wipe, the
     teleport screen; at `TeleportDelay` (3 s) the server publishes `Joining` and the (mock) teleport runs.
   - Skip the wait with `MatchmakingService.DevBridge:Invoke("Skip", {Seconds = 20})` *(new)*.
6. The **Studio trip** *(new)*: `RotationService:SuspendForTests()` runs (rotation bots leave), `ServerRole = "Match"`,
   `Notify MatchTrip Arrive` → the arrival screen (Match variant): LOADING, "WAITING FOR PLAYERS 1/1"; the receiver reads the
   mock record and starts the Duel at once (`MatchRosterReady = 1`).
7. Match start: the Equip frame (`OpenPrematch`), "TIDEWATER · 1V1 DUEL", ROUND 1. **Check the size: 1 vs 1** (one bot). Before
   `BACKEND.md` A3 a queued 1v1 fills to 2v2.
8. Play the Duel (first to 3 round wins; shorten with the admin `time` command if needed). Results: the round-end show plays its
   full 20.35 s **before** any trip back (B5.1).
9. Return: the rotation resumes, `ServerRole = "Lobby"`, `Notify MatchTrip Return`, the lobby's **full** opening, the banner
   gone, `QueueStatus` Idle.
10. Repeat with **2v2 / 3v3 / 4v4** (bots fill to the right size: 2 v 2 = 1 human + 3 bots, …) and with the Studio-only
    **DevSolo** (`DevBridge:Invoke("Queue", {QueueId = "DevSolo"})`): "SOLO · STARTING..." and the trip at once, no search.

Failure drills (Studio, mocks):

| Drill | How | Expect |
|---|---|---|
| ✖ while searching | click ✖ | `RequestLeaveQueue`; QueueStatus Idle with `Reason = "Left"`; the banner reads CANCELLED and dries away |
| Switch mode | reopen Gamemodes (SPAWN), pick 3v3 | old search `Requeued` (silent), new Searching; mode flips, timer restarts |
| TDM Join while searching | Gamemodes › Team Deathmatch | the search is cancelled first (`Deployed` reason server-side), then the Equip frame + deploy as today |
| Queue while deployed | `DevBridge:Invoke("Queue", ...)` during a round | refused `InRound` |
| Reserve fails | `DevBridge:Invoke("FailReserve", {Reason = "x"})` *(new)* | `[MatchmakingService] launch for Duels1v1 failed: ReserveFailed` (MMS 303); the claim is released; retried after 5 s |
| Teleport fails | `DevBridge:Invoke("FailTeleport", {Reason = "x"})` *(new)* | TeleportWatch: retries, then Searching again with `Reason = "TeleportFailed"` ("Couldn't join, searching again"), original start time kept |
| Old menus silent | queue, then cancel | **no** old top-centre toast ("The search was cancelled") from `InkMenuStatus` (BACKEND E2) |

## 4. Studio recipe B — two players on one server (pairing)

1. Test › Clients and Servers › **2 players** (local server).
2. Both open Gamemodes and pick 1v1 within a few seconds of each other.
3. Expect the match to form **at once** (two humans meet `RequiredHumans = 2` before the 20 s bots stage): one "formed for
   Duels1v1: 2 human(s), 0 bot slot(s)" line; both banners MATCH FOUND! within ~1-3 s; the Studio trip runs the Duel with both.
4. Also: player 1 searches 2v2, player 2 searches 1v1 → no pairing (different playlists) until each one's bots stage.

---

## 5. Live recipe (the real cross-server test)

### 5a. Before publishing

- `Mode = "LobbyAndMatch"`, `Places = "Same"`; the full suite green; the Studio recipes passed.
- **Everyone in the live game gets the SPAWN test** while `SpawnAction = "Matchmaking"` (lead risk): pick the moment.
- Game Settings › Max Players: reserved match servers use the place's Max Players too. **Do not lower it to 1 to split the
  test accounts**: a 1-player reserved server cannot hold a 1v1.
- Free private servers on (Creator Hub › the experience › Monetization / Access): the second account joins through a private
  server, which is the simplest way to be on a **different** server (and it tests that a VIP server stays a lobby:
  `PrivateServerOwnerId ≠ 0`).

### 5b. Two accounts, two devices

1. Account A joins the game normally (a public server). Account B joins **its own private server** (or any server other
   than A's). Confirm the servers differ: Developer Console (F9) › Server log, the *(new)* boot line
   `[MatchmakingService] lobby server <JobId> (role Lobby)`, on each device.
2. Both: SPAWN → Gamemodes → **1v1** within ~10 s of each other.
3. Expect, within ~2-5 s of the second search: both banners MATCH FOUND!, then TELEPORTING..., the teleport screen (a still
   picture during the transfer: scripts don't run in it), the arrival screen ("WAITING FOR PLAYERS 1/2" → "2/2"), the Equip
   frame, ROUND 1, A vs B in one match server. Server log on the matchmaker (one of the two lobby servers):
   `match <id> formed for Duels1v1: 2 human(s), 0 bot slot(s), map TidewaterPlaza`.
4. Play to the end: the round-end show, then both return together to a public lobby server (B's private server is not where
   they return: the trip goes to the place, D13) with the lobby's full opening.

### 5c. Live matrix

| Test | Do | Expect |
|---|---|---|
| Timer sync | both search the same mode | both timers read the same (they count from the server's `SearchStartedAt`) |
| Cancel | ✖ on one | that one Idle; the other keeps searching, gets ADDING BOTS at 20 s and a bot match (alone on its own server) |
| Switch | change 1v1 → 2v2 mid-search | Requeued, new search; no stale ticket teleports the player (Chat 24B Q2: tickets for another playlist are dropped, MMS 411-416) |
| No-show | close B during the teleport | A's match waits ≤ 20 s (`WAITING FOR PLAYERS 1/2`), then starts with a bot in B's seat |
| Reconnect | B rejoins the game mid-match | B's lobby server sends B back into the match (MatchReconnect, ≤ 15 min) |
| Quit | L (QUIT MATCH) on the match server | straight back to a lobby (B5.7), not benched |
| Solo | (only if a non-Studio solo playlist exists) | own server at once |
| Save | buy something / earn coins in the match, return | the change is in the lobby (one profile, released at PlayerRemoving; watch the arrival for a 5 s "Fetching your save..." stall: N5) |
| Throttling | watch the server logs during all of the above | no `[MemoryStoreQueuePool] MemoryStore <label> failed after 3 attempt(s)` (MSP 151) |

### 5d. What to watch in the logs (server, F9 › Server)

| Line | Source | Means |
|---|---|---|
| `match %s formed for %s: %d human(s), %d bot slot(s), map %s` | MMS 341-348 | a match was formed (on the matchmaker) |
| `launch for %s failed: %s` | MMS 303 | reserve / record / teleport step failed; retried after 5 s |
| `no map available for %s` / `settings for %s refused: %s` | MMS 261 / 269 | Duel map support or settings problem (check Tidewater's `SupportedModes`) |
| `dropped a %s ticket for user %d searching %s` | MMS 414 | a stale ticket (mode switch) was ignored |
| `MemoryStore %s failed after %d attempt(s): %s` | MSP 151 | throttling or outage (see BACKEND G1) |
| `ReserveServer(%d) failed: %s` / `TeleportAsync to %d failed: %s` | TA 84 / 75 | reserve / teleport errors (the *(new)* TeleportWatch adds its retries) |
| `match record for %s could not be written: %s` | La 144 | record write failed |
| `match record could not be read: %s` / `match place start failed: %s` | MPR 102 / MMS 661 | on the match server: no record, nobody arrived, start failed (with B5.2 they are sent back) |
| `rotation on` / `rotation did not start: %s` | RM 587 / RS 684 | **must not appear on a match server** |

Also: Creator Hub › Analytics › **Memory Stores** (request count by status, throttles, memory) during and after the test.

### 5e. Rollback if the live test goes wrong

`QueueConfig.Deployment.Mode = "SinglePlace"` + publish: queues are refused while the rotation runs, nobody is teleported,
`ServerRole` is always "Lobby"; LobbyScreen `SpawnAction = "Deploy"` gives SPAWN back.
