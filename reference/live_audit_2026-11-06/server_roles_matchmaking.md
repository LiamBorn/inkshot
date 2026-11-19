# Live audit 2026-11-06: server roles, matchmaking and teleports

Auditor: server roles / matchmaking / teleports (read-only).

**Sources:**
- Studio WIP `2e70ede5-…`, Edit mode: script_read / script_grep / small execute_luau reads.
- The exact local copies of today's three matchmaking scripts. They were checksum-verified against Studio:

  | Script | Checksum | Bytes |
  |---|---|---|
  | MatchmakingService | 4194984112 | 61815 |
  | MatchPlaceReceiver | 3281343381 | 40456 |
  | MatchReconnect | 4013229939 | 3324 |

  Those copies live in `reference/bugfix_2026-11-06/join_kick/after/`. The `after/…:N` line numbers below refer to them.
  Every other `Script:N` reference is the Studio line.
- The live client log `~/Library/Logs/Roblox/0.746.0.7461264_20261107T003919Z_Player_e28c1_last.log`:
  - lobby job `6dd7c0a3`;
  - teleport at 00:40:20.8;
  - match job `e9b86c29`, joined at 00:40:30.2;
  - the client was closed on the match server at 00:43:29. The trip back never ran in this log.
- Studio logs for comparison: `*_20261107T013112Z_Studio_3854f_last.log`.

Nothing was edited. Live **server** output (F9 Server tab / Creator Hub) was not available.

---

## 1. Live-only: confirmed

### 1.1 (M) The results show's LOBBY does nothing on a Duel / non-arcade match server
- **Evidence:**
  - The LOBBY button (and the V1 vote's X) calls `MatchHud._lobby` (MatchHud:1702-1710). That marks the results
    dismissed and fires `UIController.MainMenuRequested` (UIController:168-170).
  - On a match server there are three listeners, and none of them acts:
    1. `Menus:MainMenu()` returns at once in settings-only mode (Menus:1773-1776). `_settingsOnly = RotationConfig.Enabled`
       (Menus:848), which is true there.
    2. LobbyController is off on match servers (LobbyController:200, 2820-2823), so its MainMenuRequested → LobbyRequested
       hookup (2848-2854) never connects.
    3. MatchTripController's `leaveNow` only acts on arcade **vote** servers (MatchTripController:752-753). Duels are
       not vote servers: `MatchNextVote` is set only for `MatchVote.votesAfter` arcade playlists (MatchPlaceReceiver.lua
       after/:787-790).
- **Live symptom:**
  - The player presses LOBBY and the show disappears. They are left on the bare match world for up to ~18 s:
    `PhaseDurations.Results = 20.35`, and RETURNING TO LOBBY only shows `ReturnLead = 1.6` s before Results end
    (MatchTripController:795-799).
  - The server's trip back comes at Resetting + 1 s.
  - L (`MatchHud._hookLobbyKey` → leave request) during Results is presumably refused, because the match is over (not
    verified).
  - In Studio's trip, LobbyController is on, so LOBBY shows the lobby at once.
- **Studio repro:**
  1. Run a Studio trip with `MatchmakingController.DevBridge:Invoke("Join", "Duels1v1")`.
  2. End it with the admin `time 10`.
  3. At LOBBY, the lobby appears. That is the Studio-only path.
  4. To see the live path, the MainMenuRequested hookup would have to be cut. That can't be done read-only. Check it in a
     published duel.
- **Fix sketch:** on a non-vote match server, MatchTripController should treat MainMenuRequested during Results / Ended as
  "leave now":
  - show RETURNING TO LOBBY;
  - send a server request through MatchService, per the NoClientDamage security invariant. For example, RequestLeaveMatch
    accepted after the match end on match servers → `receiver:Leave` / `sendToLobby(..."Quit")`. Today's `receiver.Leave`
    refuses unless a vote exists, because RequestMapVote is only delegated to MatchVote when a vote is live.
  - Or hide LOBBY on match servers.

### 1.2 (M) The TEST BUNDLE card pops up again after every match
- **Evidence:**
  - `LobbyController:256 local joinPending = true` is per client session ("client memory: every rejoin pops again",
    MonetizationPackScreen:131-150).
  - The trip back is a teleport. That means a new client DataModel and a new `joinPending = true` on every return.
- **Live symptom:** after each match, the lobby entrance plays and then the bundle card pops. It blocks hotkeys until it
  is closed (memory note). Studio's trip keeps the lobby client, so it never repeats there.
- **Fix sketch:** skip the join popup when `TeleportService:GetLocalPlayerTeleportData()` has `Kind == "Return"`, or keep
  "seen this session" in a Player attribute or the profile.

### 1.3 (L-M) Parties and VIP servers don't survive the trip; solo returns scatter friends
- **Evidence:**
  - PartyCore is in-memory per server. `RestorePlayer` only restores from that server's `_reconnect` (PartyService:109-110,
    PartyCore:652-697), so the party is gone after both teleports. This was already decided: PLAN.md D14 "Later".
  - `sendToLobby` uses `TeleportToPlace(LobbyPlaceId)` (after/MatchPlaceReceiver.lua:410-437):
    - a QUIT, NotInMatch or vote-leave sends one player alone, into any public lobby;
    - VIP-server players (`PrivateServerOwnerId ≠ 0`, so their Role is "Lobby", Deployment:121) come back to a public
      server, not their VIP server.
- **Live symptom:**
  - Friends who queued together lose the party after every match.
  - A QUIT puts the player in a random lobby.
- **Studio:** never seen there, because everything stays in one server.
- **Fix sketch:** this is D14. Carry the party id in the ToMatch / Return TeleportData plus a MemoryStore party record. For
  a solo return, `TeleportOptions.ServerInstanceId` = the lobby JobId the player came from (put in the match record).

### 1.4 (L) Custom-lobby actions are not refused on match servers
- **Evidence:**
  - `RequestCustomLobbyAction` (after/MatchmakingService.lua:1370-1380) only checks `rotationRuns()`, which is
    `port:IsReserved()` = a rotation policy Owner (MatchPort:97-103). Match servers have no Owner, so it is always false
    there.
  - `launchCustom` then uses the reserved-server launcher (after/:214-259). That reserves another server and teleports the
    room's players.
- **Live symptom:** a crafted remote, since the lobby UI is off there, can create and start a custom room from inside a
  match and pull players out mid-match.
  - It earns nothing: custom matches are Source "Custom", which grants no rewards.
  - It does write a 12 h MemoryStore code (CodeRegistry Ttl 43200, after/:1320-1326).
- **Fix sketch:** `if Deployment.IsMatchServer() then refuse` at the top of that handler (and PartyService's ready
  interceptor).

### 1.5 (L) Every match server boots the lobby map Tidewater, and BotService pre-builds the rotation maps' nav graphs
This is item 5 of the brief.
- **Evidence:**
  - `MatchConfig.Map.LobbyMapId = "TidewaterPlaza"` (read via FreshRequire). MatchService boots with it on every server.
  - RotationService is off on match servers (RotationService:132-134), but nothing else picks a holding map.
  - The live log line `00:40:33.478 [MapController] map layout TIDEWATER PLAZA` came 3.3 s after joining the reserved
    server `e9b86c29`. It is this boot map: `ensureLayout` (MapController:420-502) lays out whatever `Workspace.ActiveMap`
    is. It does not show the duel's map.
  - `BotService.prebuildGraphs` gates only on `RotationConfig.Enabled` (BotService:370-373), so match servers also build
    the Tidewater and TestingMap graphs during the prematch.
- **Live cost:**
  - the arriving client streams Tidewater first;
  - the server builds Tidewater's paint grid and two unused nav graphs while the duel's own graph (Starter1v1, ~4.5 s wall
    time in Studio) is built at the round's pace.
- **Fix sketch:**
  - On match servers, let MatchService boot onto the record's map, or an empty holding map, before `Run`.
  - `prebuildGraphs`: also return when `Deployment.IsMatchServer()`.

---

## 2. Live-only: suspected

### 2.1 (H if real) Tonight's live duel never laid out the duel map
- **Evidence:**
  - In every Studio trip today, the client logs `map layout STARTER ARENA 1V1` within ~1.3 s of `phase Lobby -> Loading
    (… Duel on Starter1v1)`: Studio log 01:37:03.17 → 01:37:04.78, and 00:24:31.
  - On the live match server, the client printed only the boot TIDEWATER line, then nothing for 3 min (00:40:33 → 00:43:29).
  - Starter1v1 is paintable: 29 `PaintSurface` parts, `SupportedModes=Duel`. Its layout would print as soon as
    `Workspace.ActiveMap` changed and the paint grid had surfaces. `ensureLayout` re-checks on every full step;
    `throttledWhileClosed` only skips a few frames.
  - The player was not sent back and not kicked. So the receiver did not hit a `fail(...)` path, because every fail path
    teleports or eventually kicks (TeleportWatch ToLobby gives up after 60 s → Kick).
- **Possible explanations:**
  1. The match started but the client never received Starter1v1's paint grid. Paint would then be broken or invisible in
     live duels.
  2. MatchService started the duel on the current map.
  3. `receiver:Run` threw. It runs unprotected inside `task.spawn` (after/MatchmakingService.lua:1057-1062). The receiver
     would then sit in Reading / Waiting forever, with no match and no send-back, leaving the player on Tidewater.
  4. The published build is older than Studio.
- **Check, needs the user:**
  1. In a published duel, open F9.
  2. Server tab: `[MatchmakingService] match … started: 1 of 1 human(s) here, 2 seat(s)`,
     `[MatchService] phase Lobby -> Loading (match …, Duel on Starter1v1)` and
     `[TurfGridService] registered 121 surfaces`.
  3. Client tab: `map layout STARTER ARENA 1V1`.
  4. Also ask what the user saw tonight: a small arena or Tidewater, and whether paint showed.

### 2.2 (M) One MemoryStore hiccup cancels the whole match
- **Evidence:** `receiver.Run` reads the record with one pcall'd `GetAsync` and no retry. An error → `fail("RecordUnavailable")`
  → everyone goes back (after/MatchPlaceReceiver.lua:738-746).
  - The lobby's Launcher write, by contrast, is also a single SetAsync (Launcher:147-153), but its failure only re-queues.
- **Live symptom:** a throttled or failed read at boot ends the trip: back to the lobby and the search lost.
  - Studio's mock store never fails.
- **Fix sketch:** retry 3× with 0.5 / 1 / 2 s backoff inside RosterWait, and wrap `Run` in xpcall so a throw still reaches
  `fail()`.

### 2.3 (M-L) A stale arcade "open match" entry can send a searcher into a closed server
- **Evidence:**
  - The match server keeps its entry every 5 s with TTL `OpenMatchTtl = 30`. It closes it only on a phase change
    (after/MatchmakingService.lua:932-972).
  - The BindToClose (after/:1016-1029) only forgets reconnect records.
  - `OpenMatches.pick` (OpenMatches:156-160) checks only `Open` and free seats, never `UpdatedAt`.
- **Live symptom:** the last human leaves an arcade server and the server shuts down. For ≤ 30 s a CTF / TDM / FFA searcher
  can still be placed there. Roblox then boots a fresh instance, which finds NoMatchRecord because the record was deleted
  at its first read. The player goes back to the lobby with their search gone. Studio never restarts reserved servers.
- **Fix sketch:**
  - `registry:Close(queueId, privateServerId)` in the match server's BindToClose;
  - `pick` skips entries older than 2 × `OpenMatchRefresh`;
  - the lobby re-queues a Return whose Reason is NoMatchRecord.

### 2.4 (L) Late members of multi-human matches, and reconnects into a running duel
- **Late members:**
  - At RosterWait (20 s), bots take every seat not "present" (`MatchBots = seats − present`, after/MatchPlaceReceiver.lua:782-783).
  - `ensureInMatch` (AddParticipant, removing a bot if Full) runs only for arcade late joiners (`admitLate`, after/:912-925).
  - A Duels 2v2–4v4 party member whose teleport is slow passes `check()` (MatchTeamId is set), but nothing frees a seat
    for them.
- **Reconnects:** a dropped duel player sent back by the lobby's reconnect (after/:1448-1469) has the same problem. Whether
  MatchService re-seats them is not verified.

### 2.5 (L) MemoryStore cost scales with searchers
These costs are per minute (quota is 1000 + 100 × CCU request units per minute):

| Who | What | Cost |
|---|---|---|
| A playlist's lease holder | `Snapshot` (GetRangeAsync, up to 64 items) every TickInterval 1 s | ≈ 60 × N, where N = searchers in that playlist |
| Every lobby server with a searcher | `TakeTickets` every 2 s | 30+ |
| | lease UpdateAsync every 5 s | 12 |
| | `Refresh` of each entry every 20 s | 3 × entries |
| Arcade servers | `Keep` every 5 s | 12 each |
| The arcade holder | `List` of open matches every tick | small |

Fine at today's numbers. Watch it if Quick playlists get busy: drop the holder's snapshot to every 2-3 s when nothing can
form.

### 2.6 (L) Publishing mid-session
After a publish with a ProfileSchema bump, a Return trip that lands in an old-version lobby server gets the FutureVersion
kick (ProfileManager:657-667). Roblox normally sends new joins to updated servers, so this should be rare.
- Old lobbies keep the old join-loop code until they close. Today's guard 1 in new match servers is enough
  (join_kick CHANGES).

### 2.7 (L) Hot DataStore keys with many short servers
- **Per hop:** every lobby → match → lobby hop writes the profile key twice within seconds: a release, then an acquire.
  DataStore's per-key write spacing (about 6 s) can delay the next server's load by up to ~6 s. That fits inside RosterWait
  20 s and the arrival screen.
- **Global key:** `Global_ItemExists` is one key that every server, match servers included, flushes at BindToClose
  (DataConfig Exists `ShutdownTimeout = 10`). Many match servers closing together can throttle it and drop pending serial
  deltas. It only matters for items granted on match servers.

### 2.8 Design notes, not bugs
- On match servers QUIT has no combat lock (MatchHud:1560-1563; no rotation policy there). A losing duelist can leave
  instantly mid-fight.
- Lobby servers keep running the bot rotation while everyone queues (D7).

---

## 3. Broken everywhere

- **(L) Ranked never persists.**
  - `RankedConfig.Storage.UseDataStores = false` (RankedConfig:173) → `createStore` returns the in-memory sandbox, live
    too (RankedService:1299-1301; ladder RankedService:505-506). This matches the Studio log's "in-memory sandbox …
    nothing persists".
  - Ranked playlists are refused on every phase 2 lobby anyway (QueueRules:54-56 "PlaylistUnavailable"; the Gamemodes
    Ranked card doesn't queue), so no ranked match can be played live today.
  - Any SR or leaderboard shown is per server and resets on each teleport.
  - Needs a decision before ranked ships (see §4).
- **(L) `Logins` / `LastLoginAt` grow on every teleport hop:** two per match (ProfileManager:670-671).
  - Nothing reads them today (grep: only ProfileSchema and admin).
  - Anything built on "logins" later (streaks, welcome-back) must not use them.
- **(L) Config hazard:** with `Places = "Split"`, `MatchPlaceId` and `LobbyPlaceId` are 0 (QueueConfig.Deployment).
  - Launches would refuse with "NoMatchPlace" (Launcher:122-125).
  - Match servers would warn "no lobby place".
  - TeleportWatch "ToLobby" teleports to place 0 → kick after 60 s.
  - Only if someone flips the switch without ids.

---

## 4. Needs the user

1. **Which build is published** (Creator Hub → WIP → Version History, date and time), and **what the live duel looked
   like tonight**: the small Starter Arena or Tidewater, and was paint visible? Then the F9 check in §2.1. This decides
   whether §2.1 is real.
2. **Publish**, then the live checks still owed:
   - a full duel **and the trip back**: tonight's log never exercised the Return. The client was closed on the match
     server;
   - press LOBBY on the results (§1.1);
   - see whether the bundle card pops after the return (§1.2);
   - K in a match (today's fix);
   - leave a duel mid-match and rejoin within 15 min (today's fix).
3. **Ranked storage:** turn `UseDataStores` on (with the single-store rule from Chat 35 revisited) before any ranked
   playlist is offered.
4. **Parties across servers (D14):** confirm "later" still stands, since friends lose their party every match.
5. **A two-account published test** (matchmaking TESTING.md §5): a 2v2 duel with two humans on different lobby servers.
   It checks that tickets reach each server and that both land in the same reserved server.

---

## 5. Checked and fine

- **Role publication:**
  - `Server.Bootstrap:41-47` sets `ServerRole` from `Deployment.Role()` (Deployment:111-125: reserved, owner 0, this
    place) before `Net.Server.Init()`.
  - Live log: the match server ran the Match arrival variant (`V2 Match Night: 0.15 Roster … 6.36 done`) and no
    LobbyController.
  - The lobby printed `[LobbyController] lobby ready`.
- **Real teleport path works live:**
  - `join-reserved-game` with an access code at 00:40:20.8;
  - 4 status-0 polls while the reserved server booted (~7.6 s);
  - joined `e9b86c29` at 00:40:30.2.
  - `TeleportService.ReserveServerAsync` and `ReserveServer` both exist in 0.746 (TeleportAdapter:81-100 uses the first,
    with the second as a fallback).
  - Teleports use `TeleportOptions.ReservedServerAccessCode` + `SetTeleportData` (TeleportAdapter:102-127), with 3 tries.
- **The match record is read live:** the arrival screen's "Roster" step at 0.15 s needs the `MatchRoster*` attributes,
  which the receiver sets only after a good record read.
- **TeleportData is never trusted for authority:**
  - Match servers read the record from MemoryStore keyed by `PrivateServerId` (Launcher:139-153, receiver Run).
  - The lobby trusts only `Kind == "Return"` to skip its own reconnect (MatchReconnect:36-39). A forged one can only skip
    the player's own auto-reconnect.
  - FriendLinks reads `GetJoinData().Members`, which Roblox sets, not TeleportData.
- **Access codes stay on the server:**
  - None of these carry one: the MatchFound payload (after/:544-556), the TeleportData (after/:588-603), and any remote.
  - The reconnect and OpenMatches records are server-only MemoryStore.
  - The Roblox client's own join request prints the code in the client log. That is inherent and unusable without a
    server-issued teleport.
- **TeleportInitFailed:** handled by TeleportWatch (TeleportWatch:106-116, 264-284):
  - Flooded → retry after 5 s; Failure → retry after 1 s; IsTeleporting is ignored;
  - a final failure re-queues with the original start;
  - "ToLobby" retries every 5 s and kicks with "Please rejoin" after 60 s.
- **Reserved instance restart / dead server:**
  - The record is deleted after its first read (after/MatchPlaceReceiver.lua:752-758), so nothing replays.
  - Today's three guards remove the reconnect loop:
    - forget before every send-back (after/:410-419);
    - BindToClose → `HandleMatchEnded(nil)` (after/MatchmakingService.lua:1016-1029);
    - the lobby skips `isTripBack` arrivals (after/:1448-1470).
- **Session locks across fast hops:**
  - A lock held by the previous server never fails a load. It retries every 1 s for 10 s, then every 5 s, and steals at
    30 s (DataConfig:80-87, ProfileManager:594-629).
  - `KickOnLoadFailure` only fires for Failed / Corrupt / TransformError / MigrationFailed (ProfileManager:572-578, 631-632).
  - The receiver counts a member as ready only once `DataService:IsLoaded` (after/MatchmakingService.lua:839-847) and
    starts at RosterWait regardless.
- **BindToClose budget:** these run in parallel, inside 30 s, and the profiles of teleported players were already
  released at PlayerRemoving:
  - DataService saves (`ShutdownTimeout = 25`);
  - the Exists flush beside them (10 s);
  - the reconnect forget (a few RemoveAsync).
- **TTLs vs real durations:**

  | TTL | Value | Against |
  |---|---|---|
  | MatchRecordTtl | 300 | read at boot, then deleted |
  | ReconnectTtl | 900 | 5:00 duel + ~21 s prematch + 20.35 s results |
  | TicketTtl | 120 | 2 s poll |
  | EntryTtl | 60 | 20 s refresh |
  | LeaseDuration | 10 | renewed at 5 s |
  | OpenMatchTtl | 30 | 5 s keep |
  | OpenMatchAdmitTtl | 45 | ~10 s teleport |
- **MemoryStore calls happen only where needed:**
  - leases only for playlists with a local searcher or held (after/:426-463);
  - tickets polled only while someone here searches (after/:633-683);
  - match servers run no formation, poll or refresh loops (after/:1490-1496).
- **Match servers offer nothing to queue** (QueueRules:47-49). Also off there: the rotation (RotationService:132-134) and
  the lobby plate (LobbyPlateService:254).
- **Features a match player still has** (things LobbyController does not own):
  - Settings K / Start: today's Menus fix (Menus:1471-1497), plus the touch button (MobileController:514-528).
  - Admin bar and dashboard: live log on the match server, `[AdminDashboard] ready` and `[Admin] sent god`.
  - Emotes (EmoteController, EmoteService), quests and missions (QuestService / MissionsService: no role gate),
    consumables (os.time expiries), titles (lobby-walk display only, by design), music (AudioController follows
    MatchPhase / Deployed).
  - Purchases: StoreService sets the one `ProcessReceipt` on every server (StoreService:215-217), so a receipt pending
    at a teleport is retried on the next server.
  - The arrival loading screen (LoadingController role path; live 6.36 s).
  - QUIT / death-screen LOBBY: MatchHud leave → `HandleParticipantLeft` "Quit" → sendToLobby (after/MatchPlaceReceiver.lua:929-940).
  - Lobby-only things that are lobby-only by design: crate drops (lobby plate), party UI, Shop / Inventory / Weapons
    screens.
- **Reverse (lobby servers):**
  - A VIP server is a lobby (owner ≠ 0).
  - The reconnect lookup is one GetAsync per join.
  - A deploy into the lobby round cancels a search (after/:1440-1446).
- **Place ids:** `Places = "Same"`, so match and lobby are both `game.PlaceId`. The live lobby and the match were both
  place 116196356143708.

### Could not verify
- Live **server** output: why §2.1 happened.
- Whether MatchService re-seats a reconnecting or late duel member (§2.4).
- Whether L / LeaveMatch is refused during Results.
- The trip back on live (not in tonight's log).
- MemoryStore and DataStore throttling under real load.
- Which build is published.
