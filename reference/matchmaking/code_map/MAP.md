# Matchmaking code map (lobby queues, cross-server matches, the match server)

Mapped 2026-10-20 by **mm-code-map**, read-only. **Studio was not connected**: every fact below comes from a local copy,
named per script in §0 with its date and checksum. Line numbers are the real lines of that copy (lines = newlines + 1;
checksum = (h*31 + byte) mod 2^32 over the exact bytes, the same rule as `reference/lobby_hud_new/code_map/MAP.md`).
Re-pull and compare the checksums before building (BACKEND.md §0). No Studio tool, playtest or edit was used.

Short names: **QC** QueueConfig · **QS** QueueService · **QCore** QueueCore · **MSP** MemoryStoreQueuePool · **LQP**
LocalQueuePool · **QT** QueueTypes · **MMS** MatchmakingService · **MF** MatchFormer · **La** Launcher · **TA**
TeleportAdapter · **MPR** MatchPlaceReceiver · **MR** MatchReconnect · **MP** MatchPort · **Cat** Catalog · **SR**
SettingsRules · **Dep** PartyService.SocialKit.Deployment · **RS** RotationService · **RM** RotationMachine · **MS**
MatchService · **MM** MatchMachine · **DM** DuelMode · **LC** LobbyController · **LF** LobbyFlow · **HN** LobbyScreen.HudNew
· **IR** InputRouting · **GC** GamemodesController · **GM** GamemodesModel · **GS** GamemodesScreen (binder) · **LB**
LoadingBoot · **LSc** LoadingScreen · **V2** LoadingScreen.V2 · **LCt** LoadingController · **EC** EquipController ·
**Menus** UIController.Menus · **PM** PlaylistModel · **QM** QueueModel.

---

## 0. Sources (which copy, how new)

Folders: `M` = `reference/weapons_redesign/code/mirror/` (full mirror, 2026-10-13 18:40), `RTA` =
`reference/remove_test_arena/` (10-18), `LHN` = `reference/lobby_hud_new/build/` (10-19, `code/` = what was pushed live,
`pull/` = pulled that day), `GMD` = `reference/gamemodes/build/code/` (10-19, pushed live).

| Script | Copy used | Date | Newer than the mirror? / may have changed since |
|---|---|---|---|
| `Shared.Config.QueueConfig` | `RTA/after/` | 10-18 | yes (FallbackMapId + Custom MapId → TidewaterPlaza). Nothing later touched it in `reference/` |
| `Server.Services.QueueService` + `QueueCore`, `LocalQueuePool`, `MemoryStoreQueuePool`, `QueueTypes` | `M` | 10-13 | no newer copy anywhere; no later build lists them |
| `Server.Services.MatchmakingService` + `MatchFormer`, `Launcher`, `TeleportAdapter`, `MatchPlaceReceiver`, `MatchReconnect`, `MatchPort`, `Catalog`, `SettingsRules`, `CustomLobbyCore`, `CodeRegistry` | `M` | 10-13 | same |
| `PartyService` + `SocialKit/{Deployment, MockMemoryStore, NetPort, SocialSchemas, Validate}` | `M` | 10-13 | PartyService / PartyCore / SocialSchemas checksums equal the 10-19 code map's: unchanged to 10-19 |
| `RankedService` | `M` | 10-13 | — |
| `RotationService` | `RTA/delete/after/` | 10-18 | yes |
| `RotationService.RotationMachine` | `reference/admin_dashboard/build/agents/match/after/` | 10-14 | yes (rounds on/off) |
| `RotationService.MapSupport`, `FriendLinks` | `M` | 10-13 | FriendLinks = 10-19 checksum |
| `MatchService`, `MatchService.MatchMachine`, `Server.Bootstrap`, `Shared.Config.MatchConfig`, `Shared.Config.RotationConfig` | `RTA/delete/after/` | 10-18 | yes |
| `Server.Modes.DuelMode` | `M` | 10-13 | = the 10-17 deathscreen map's checksum: unchanged to 10-17 |
| `ModeService.ModeRegistry`, `Shared.Modes.ModeCatalog`, `MapService` (+`MapManager`), `BotService`, `Bots.FillPlan`, `DevTools.MapBuilders.TidewaterPlaza` | `M` | 10-13 | — |
| `DataService` | `reference/settings_inkshot/build/rebind/after/` | 10-15 | = the 10-19 checksum |
| `DataService.ProfileManager`, `DataConfig` | `M` | 10-13 | — |
| `Shared.Networking.Remotes` | `reference/gameplay_hud_new/build/input/pull/` | 10-16 | = the 10-19 checksum (704329971) |
| `Shared.Networking.Net`, `Shared.Types.Net` | `M` | 10-13 | — |
| `Shared.Config.SecurityConfig` | `reference/settings_inkshot/build/rebind/after/` | 10-15 | newest copy |
| `LobbyPlateService` | `reference/lobby_camera/code/mirror/` | 10-18 | — |
| `LobbyController`, `LobbyFlow`, `InputRouting`, `Screens.LobbyScreen`, `LobbyScreen.HudNew`, `Shared.Types.Keys`, `UiScreens.ScreenPolicy`, `Client.UI.SoonBubble` | `LHN/code/` | 10-19 | pushed live (CHANGES.md checksums match) |
| `UiScreens`, `EquipController`, `UiScreens.OpenWipe`, `Client.UI.UiFx` | `LHN/pull/` | 10-19 | — |
| `GamemodesController` (+`GamemodesModel`, `GamemodesScreen`) | `GMD` | 10-19 | pushed live |
| `ReplicatedFirst.LoadingBoot`, `LoadingScreen`, `LoadingScreen.V2`, `Controllers.LoadingController` | `M` | 10-13 | no newer copy (v2 went live 10-11, motion fix 10-12) |
| `UIController.Menus` (+`Model.PlaylistModel`, `Model.QueueModel`, `Screens.Play`, `Overlays.Status`), `RankedController` | `M` | 10-13 | Menus = the 10-15 pull's checksum |
| Specs | `RTA/delete/after/` where the 10-18 rename touched them, `LHN/code/specs/`, `GMD/specs/`, `reference/settings_inkshot/build/rebind/after/spec_RemoteFuzz.lua` (10-15), else `M` | | §15 |

Checksums of every copy: §16.

---

## 1. The phase switch: `QueueConfig.Deployment` and `Deployment`

- **QC 262-271** (frozen with `Immutable.deepFreeze`): `Deployment = { Mode = "SinglePlace" :: "SinglePlace" | "LobbyAndMatch",
  MatchPlaceId = 0, LobbyPlaceId = 0, UseMocksInStudio = true }`. Comment 263-264: phase 2 "splits lobby and match places,
  keeps queues in MemoryStoreService and sends matched players to reserved servers".
- **Dep** (59 lines; owner Chat 21; requires only QueueConfig + MockMemoryStore):
  - `IsLobbyAndMatch()` 23-25 — `QueueConfig.Deployment.Mode == "LobbyAndMatch"`.
  - `UseMocks()` 27-29 — `RunService:IsStudio() and UseMocksInStudio`.
  - `GetMemoryStore()` 32-37 — `MockMemoryStore.shared()` in Studio, else `MemoryStoreService`.
  - `GetJobId()` 40-50 — `game.JobId`, or a stable `"studio-<guid>"` (JobId is empty in Studio).
  - **`IsMatchServer()` 53-56** — `IsLobbyAndMatch() and MatchPlaceId ~= 0 and game.PlaceId == MatchPlaceId and
    game.PrivateServerId ~= ""`. It does **not** check `game.PrivateServerOwnerId`, so a VIP (private) server of the match
    place would count as a match server. With MatchPlaceId = 0 it is always false.
- Who reads the mode, and when (all at Init/Start: the mode cannot change at runtime):
  - **QS.createPool 72-86** (Init 90): LQP in phase 1, MSP (`Store`, `JobId`, `EntryTtl`, `LeaseDuration`, `TicketTtl`) in phase 2.
  - **MMS.buildLauncher 161-173**: `La.reservedServer{ MatchPlaceId = QC.Deployment.MatchPlaceId (166), RecordTtl, ... }` in
    phase 2, else `La.inServer(port)`.
  - **MMS:Init 490-506**: phase 2 → `TA.default(log)`, `MR.new{Ttl = ReconnectTtl}`, `CodeRegistry.newMemoryStore{PlaceId = game.PlaceId, Ttl = 43200}`.
  - **MMS:Start 638-665**: phase 2 → the ticket poll loop (639) and, on a match server, the receiver (640-664,
    `LobbyPlaceId = QC.Deployment.LobbyPlaceId` 647).
  - **MMS PlayerAdded 615-629**: phase 2 and not a match server → reconnect lookup + teleport back.
- `QueueConfig.Deployment` is consumed nowhere on the client today.

## 2. QueueService

### 2a. Config: playlists, timings (QC, 10-18)

- `Playlist` type **24-45**: `Id, DisplayName, Kind ("QuickPlay"|"Duels"|"Custom"|"Ranked"), Queueable, ModeId?, TeamCount,
  TeamSize, MaxPlayers, MaxPartySize, BotFill, BotDifficulty, Duration?, TimeOfDay?, MapPool?, SearchExpansion,
  Order, StudioOnly?, Ranked?`. **No `Solo` field** and no `TeamSize` is copied into MatchSettings by the formation (§7).
- Search expansion: `QUICK_EXPANSION` 53-57 (all humans at 0 s, half at 15 s, bots only at 30 s); **`DUEL_EXPANSION` 59-62**
  (`{After=0, 1}`, `{After=20, 0}`: a duel may start with bots after 20 s).
- `teamPlaylist(id, name, kind, modeId, teamSize, maxPartySize, order, expansion)` 64-92 → `TeamCount 2, MaxPlayers 2*teamSize,
  BotFill true, BotDifficulty "Fresh"`.
- Playlists **145-260**:

| Id | Line | Mode | Size | Party | Order | Notes |
|---|---|---|---|---|---|---|
| RankedTurfWar / RankedTeamDeathmatch | 146 / 147 | TurfWar / TDM | 4v4 | 4 | 10 / 11 | `Ranked = true`, `BotFill = false` (123-143) |
| QuickTurfWar / QuickTeamDeathmatch / QuickCaptureTheFlag | 148 / 149-158 / 159-168 | | 4v4 | 4 | 1 / 2 / 3 | QUICK_EXPANSION |
| QuickFreeForAll / QuickGunGame | 169 / 170 | FFA / GunGame | 8 players | 1 | 4 / 5 | 94-113 |
| **Duels1v1** | **171** | Duel | 1v1 | 1 | 6 | DUEL_EXPANSION |
| **Duels2v2** | **172** | Duel | 2v2 | 2 | 7 | DUEL_EXPANSION |
| DevDummy | 176-194 | Dummy | 1v1 | 1 | 99 | StudioOnly, starts at once with a bot (Social integration specs) |
| DevTurfWar | 198-216 | TurfWar | 4v4 | 4 | 98 | StudioOnly, bots at once, 60 s |
| DevRanked | 222-241 | TurfWar | 4v4 | 4 | 97 | StudioOnly, ranked, bot fill |
| Custom | 242-259 | — | 4v4 | 8 | 8 | `Queueable = false` (codes) |

- `Party` 273-285 (MaxSize 4, `RequireReadyToQueue = true` 281, ReconnectGrace 60).
- **`Queue` 287-291**: `MaxSearchTime = 900`, `StatusRefreshInterval = 5`, **`EntryTtl = 1200`** (MemoryStore expiry of a
  published entry).
- **`Matchmaking` 293-306**: `TickInterval = 1`, `MaxEntriesPerPass = 64`, `LaunchRetryDelay = 5`, **`LeaseDuration = 10`**,
  **`TicketTtl = 120`**, **`TicketPollInterval = 2`**, **`MatchRecordTtl = 1800`**, `ReconnectTtl = 900`, **`RosterWait = 20`**,
  `FoundHold = 3`, `DefaultTimeOfDay = "Day"`, `FallbackMapId = "TidewaterPlaza"` (305).
- `Custom.ModeLimits` 327-335: **`Duel = { TeamCount = 2, MaxPerTeam = 2, MaxPlayers = 4 }` (333)**; `Custom.MaxPlayers = 8` (316).

### 2b. QueueService unit (M, 251 lines)

- Dependencies **42**: `PartyService, MatchService, SecurityService`. Signal `QueueChanged(queueId)` **45**.
- **Init 88-141**: `NetPort.live`, the pool (90), one `QueueCore.new` (92-126) with `Publish = net:Fire("QueueStatus", player, status)`
  (97-99), party port (100-113), `Spawn = task.spawn` (115-117: pool writes yield in phase 2), `Report` → SecurityService
  (118-120), `Changed` → `QueueChanged` (121-123).
  - **`RequestJoinQueue` → `QCore:HandleJoin` with `SocialSchemas.JoinQueue` (128-130)**; **`RequestLeaveQueue` → `HandleLeave`
    with `SocialSchemas.LeaveQueue` (131-133)**; `PartyChanged` → `OnPartyChanged` (135-137); PlayerRemoving → `RemoveUser` (138-140).
- **Start 143-156**: every `TickInterval` (1 s) `QCore:Sweep()` (timeouts, Found → Idle, wait refresh).
- API: `Join(player, queueId) -> (ok, reason)` 168-171; `Leave(player)` 174-177 (no reason parameter, though QCore.Leave
  takes one); `GetPlaylist` 183; `GetEntryOf` 187; `GetEntries(queueId)` 191 (this server's only); `IsSearching` 195;
  `CountHumans` 199 (this server's only); `GetPool` 204-210; `MarkFound(entryIds, {MatchId, Teleporting})` 213-215;
  `SetEligibilityCheck` 217; `SetJoinFilter` 226 (RankedService); `SetWaitEstimator` 230; `SetPlaylistAvailability` 234;
  `GetStatus(userId)` 238; `GetCore` 242.

### 2c. QueueCore (M, 583 lines, pure; specs drive it directly)

- Deps type 46-62 (`Now, FindPlayer, Publish, Parties, Pool, Playlists?, Settings?, RequireReadyToQueue?, FoundHold?, Spawn?,
  IsPlaylistAvailable?, Report?, Changed?, JobId?, Log?`). `REJECTIONS` 70-74: `InvalidPayload`/`InvalidQueue` → "Queue.Payload"
  Medium, `NotLeader` → "Queue.NotLeader" Low; everything else "Queue.Rejected" Info (75).
- **`Join` 220-338** in this order (the first failing check returns `(false, reason)`):
  1. `Validate.isId(queueId, 64)` → `InvalidQueue`; unknown → `UnknownQueue`; `not Queueable` → `NotQueueable` (221-230);
  2. **playlist availability (MMS hook) 231-237** → its reason, else `PlaylistUnavailable`;
  3. party (239-261): not the leader → `NotLeader`; `NotInParty`; `PartyTooLarge` (> MaxPartySize); `PartyNotReady`;
  4. **eligibility per member (MMS hook) 263-275** → `MemberUnavailable` / its reason / `NotEligible`;
  5. same search already → `AlreadyQueued` (277-286);
  6. join filter (RankedService) 289-298 (`JoinCheckFailed` when it throws);
  7. any previous search of a member is cancelled with reason **`Requeued`** (299-304);
  8. the entry `{EntryId = "S:<userId>:<seq>" | "P:<partyId>:<seq>", QueueId, PartyId, LeaderUserId, UserIds, EnqueuedAt =
     Now(), SourceJobId = JobId}` (306-320); the pool write is **spawned** (321-332): a failed publish cancels with
     `QueueUnavailable`; a publish that lands after a cancel is taken back out (Chat 24B Q1, 327-331);
  9. `PublishStatus` to every member (333-335) and `QueueChanged` (336).
- `Leave(player, reason?)` 341-348 (`NotQueued` / reason default `Left`); `RemoveUser` 351-357 (`MemberLeft`); `OnPartyChanged`
  363-385 (`PartyChanged` / `JoinedParty`); **`MarkFound(entryIds, info)` 392-415**: entries leave the local queue, members get
  `State = "Joining"` when `info.Teleporting`, else `"Found"`, for `FoundHold` (3 s), then `Sweep` sends `Idle` (429-438).
- **`Sweep` 418-445**: `SearchTimeout` at `MaxSearchTime` (421-428) — **only on the server that owns the entry**; status refresh
  every `StatusRefreshInterval` (439-444).
- `HandleJoin` 452-467 / `HandleLeave` 470-480: payload checks (≤ 4 keys), then `Join`/`Leave`; every refusal is reported and
  answered with a QueueStatus carrying the reason (`_reject` 202-210).
- **`BuildStatus(userId, reason?)` 549-573**: `Searching` (with `SearchStartedAt = EnqueuedAt`, `EstimatedWait`) / `Found` |
  `Joining` / `Idle`. `PublishStatus` 575-580.

### 2d. Pools

- **QT** (56 lines): `QueueEntry` 15-23; **`MatchTicket` 26-35** `{MatchId, QueueId, ModeId, MapId, PlaceId, AccessCode, TeamId,
  CreatedAt}`; `QueuePool` interface 37-53 (`Publish, Unpublish, Snapshot, Claim, Release, Remove, AcquireLease, PostTicket,
  TakeTicket`).
- **LQP** (137 lines): in-memory; `AcquireLease` always true (118-120); tickets in a table (122-131).
- **MSP** (302 lines). Every method yields; callers spawn it. Maps (prefix `"Inkwave_"`, 127):

| Map | Key | Value | TTL | Calls |
|---|---|---|---|---|
| `Inkwave_Queue_<QueueId>` (134-136) | EntryId | `{Entry, ClaimedBy?, ClaimedAt?}`, **sort key = EnqueuedAt** | `EntryTtl` (1200 s) | `Publish` SetAsync 162-174 · `Unpublish` RemoveAsync 176-180 · **`Snapshot` GetRangeAsync(Ascending, ≤200) 182-206** · `Claim` UpdateAsync per entry, all-or-nothing with rollback 221-243 · `Release` 245-249 · `Remove` 251-257 |
| `Inkwave_Leases` (261) | QueueId | `{Owner = JobId, ExpiresAt}` | `LeaseDuration*2` | **`AcquireLease` UpdateAsync 259-270** (refuses while another live owner holds it) |
| `Inkwave_Tickets` (274, 281) | tostring(UserId) | MatchTicket | `TicketTtl` (120 s) | `PostTicket` SetAsync 272-277 · **`TakeTicket` GetAsync + RemoveAsync 279-292** |

  - `attempt(label, call)` 139-153: 3 tries, `0.5 s × try` between, then `Warn` and `(false, err)`.
  - A claim older than `ClaimTimeout = LeaseDuration*3` = **30 s** (130) counts as abandoned (`claimIsLive` 155-160): entries
    claimed by a server that died come back after 30 s with their original EnqueuedAt.
  - `parseEntry` 47-79 / `parseTicket` 81-107 validate everything read back (exposed for specs 298-299).
- **MockMemoryStore** (`SocialKit`, 274 lines): sorted maps with GetAsync / SetAsync / UpdateAsync (nil = cancel) /
  RemoveAsync / GetRangeAsync (≤ 200) / GetSizeAsync; keys 1-128 chars, expirations enforced, JSON-like values only (sparse
  numeric keys rejected 43-72), `SetFailureHook` (248-250), `GetCallCount` (252-254). **`shared()` 262-271 = one mock per server
  VM**, so in Studio "two servers" exist only inside specs.

## 3. MatchmakingService (M, 795 lines)

### 3a. Wiring

- Dependencies **71**: `QueueService, PartyService, MatchService, ModeService, MapService, SecurityService`. Signals
  `MatchFormed(info)` 73, `CustomLobbyChanged` 74.
- State 80-94: `inMatch` (phase 1 UserId → MatchId), `backoff` (QueueId → retry time), `lastMapByQueue`, `usingOverride`.
- **`rotationRuns()` 135-138** = `matchPort:IsReserved()` (§5).
- `buildLauncher` 161-173, `attachMatchService` 176-185 (also used by the Studio-only `SetMatchServiceOverride` 782-788).
- **Init 482-633**:
  - `pool = QS:GetPool()` 483; `Catalog.new{ModeService, MapService, ExtraModes = {"Dummy"} in Studio}` 484-488;
  - phase 2 objects 490-506 (§1); `attachMatchService(MatchService)` 507; CustomLobbyCore 510-545;
  - `RequestCustomLobbyAction` 547-556: refused while the rotation runs except `Leave` / `Close` (128) → "Lobby.Rejected" Info;
  - ready interceptor 558-569;
  - **eligibility 571-579**: `InCustomLobby`, `InMatch` (phase 1 `inMatch` only). Nothing checks `Deployed`.
  - **playlist availability 581-593**: **`rotationRuns()` → `"RotationRunning"` (582-584) for every playlist, in both phases**;
    StudioOnly outside Studio → `PlaylistUnavailable`; phase 1 without StartMatch → `MatchmakingUnavailable`; then
    `Cat.IsPlaylistAvailable` (`NotQueueable` / `ModeUnavailable` / `NoMapForMode`).
  - wait estimator 595-613: `MF.SecondsUntilStart` with this server's humans only (601), plus the running match's end in phase 1.
  - PlayerAdded 615-629: custom-lobby restore; phase 2 reconnect (`MR:LookupAsync` → `TA:TeleportToReserved({player}, ...,
    {MatchId, Reconnect = true})`) unless this is a match server.
- **Start 635-666**: `spawnLoop(TickInterval, tick)` 637 **on every server**; phase 2: `spawnLoop(TicketPollInterval,
  pollTickets)` 639 **on every server**, and on a match server the receiver (640-664): `MatchPlaceReceiver.new{Store,
  PrivateServerId = game.PrivateServerId, Port, Teleport, Reconnect, LobbyPlaceId, RosterWait, Now, GetPlayers}`,
  `port:OnMatchEnded → receiver:HandleMatchEnded` (655-657), `receiver:Run()` spawned (658-663).
- Public API 685-792 (custom lobbies; `IsInMatch` 756; `RunFormationPass()` 761; `GetCatalog` 765; `GetLobbyCore` 769;
  `SetMatchServiceOverride` Studio-only 782).

### 3b. The formation pass and the launch (both phases)

- **`tick()` 451-464**: lobby sweeps, `ReopenStale`, the phase 1 `inMatch` safety net (460-462), then `formationPass(now)`.
- **`formationPass(now)` 362-396**:
  - returns 0 when `launcher:CanLaunch()` fails (364-366) — phase 1 while the rotation runs ("RotationRunning"), phase 2 while
    `MatchPlaceId == 0` ("NoMatchPlace");
  - **for every playlist in `QC.Playlists`** that `MF.Forms(playlist, studio)` (queueable, not ranked, StudioOnly only in
    Studio) and is not in backoff: **`pool:AcquireLease(queueId)` (374)**, then `pool:Snapshot(queueId, 64)` (375). In phase 2
    that is one MemoryStore UpdateAsync per playlist per second per server, whether or not anyone searches (BACKEND §G).
  - longest-waiting playlist first (382-384); `MF.Form` + `launchPlan` per candidate; phase 1 launches one match per server (390-392).
- **`launchPlan(plan, playlist, now)` 255-359**:
  - `pickMap` 235-253: `MapPool` ∩ `Cat.GetMapsForMode`, else `Cat.GetQuickPlayMaps(modeId)` (skips `IsTestMap` maps when a real
    map exists), avoiding the playlist's last map (`MF.PickMap`).
  - **`MF.BuildSettings(plan, mapId, playlist, timeOfDay)` 264-265** → `Cat.ValidateSettings` (266-271) → claim with a GUID token
    (272-275);
  - phase 1: every matched player must still be here and searching that entry (277-291);
  - `launcher:Launch{Kind = "Queue", MatchId = token, Settings, UserIds, Players}` (293-299); a failure releases the claim and
    backs off 5 s (300-305); success removes the entries from the pool (306);
  - phase 1 (309-325): `QS:MarkFound(..., Teleporting = false)`, `MatchFound` to the local players, `inMatch`, party ready reset;
  - **phase 2 (326-340): one `MatchTicket` per matched user** (`TeamId = plan.Assignments[userId]`); nobody is told yet.
  - `MatchFormed` fires (349-357).
- **`pollTickets()` 399-449** (phase 2, every 2 s, every server): for each **local** player with a local search entry,
  `pool:TakeTicket(userId)` (410) — one GetAsync per searching player per poll (+ a RemoveAsync when one exists); a ticket for
  another playlist is dropped (Chat 24B Q2, 411-416); tickets are grouped by AccessCode (417-427). Per group (430-448):
  `QS:MarkFound(entryIds, {Teleporting = true})` (432) → players see `Joining`; **`MatchFound {MatchId, ModeId, MapId,
  Teleporting = true}`** (433-438); `MR:RememberAsync` (439-446, yields: one SetAsync per player, in turn); then
  **`TA:TeleportToReserved(players, placeId, accessCode, {MatchId})` (447) — its `(ok, err)` result is ignored**, and nothing
  listens to `TeleportService.TeleportInitFailed` anywhere in the code.

### 3c. MatchFormer (M, 226 lines, pure)

- `RequiredHumans(playlist, waited)` 58-69: no bot fill → MaxPlayers; else the last stage reached → `clamp(ceil(f*Max), 1, Max)`.
- `SecondsUntilStart` 75-88 (the wait estimate). `Forms(playlist, isStudio)` 94-96.
- **`Form(playlist, entries, now)` 102-180**: oldest first; parties never split; each group to the team with the most free room
  that fits (ties: lower TeamId); stops at MaxPlayers; `nil` until `total >= RequiredHumans(waited of the oldest)`. Plan fields
  25-39 (`Assignments` UserId → TeamId, `BotSlots`, `OldestWait`).
- `PickMap` 186-200.
- **`BuildSettings` 207-223** → `{ModeId, MapId, Duration, ScoreLimit = nil, BotFill, BotDifficulty, FriendlyFire = false,
  TimeOfDay, WeaponRestrictions = nil, SpecialsEnabled = true, TeamAssignments (team modes), Ranked = false}`. **No `TeamSize`.**
  RankedService sets `TeamSize = playlist.TeamSize` for its own matches (RankedService 1029); queue matches never do (§7).

### 3d. Launcher (M, 169 lines)

- `MATCH_RECORDS_MAP = "Inkwave_Matches"` 64. `sourced(request)` 68-77 stamps `Source` ("Queue" / "Custom") and, for customs,
  `RosterUserIds`.
- **`inServer(port)` 79-110**: `CanLaunch` 82-95 → `MatchServiceUnavailable`, **`RotationRunning` when `port:IsReserved()`
  (87-90)**, `ServerBusy` unless idle; `Launch` → `port:StartMatch(sourced(request))`.
- **`reservedServer(options)` 112-166**: `CanLaunch` → **`NoMatchPlace` while `MatchPlaceId == 0` (118-120)**; `Launch`:
  `options.Teleport:ReserveServer(placeId)` (130) → `ReserveFailed`; the record `{MatchId, Settings = SR.ToStorable(sourced),
  UserIds, CreatedAt}` → **`Inkwave_Matches[privateServerId]` with `RecordTtl` (1800 s) (134-146)** → `RecordFailed`; customs
  teleport their local players at once (154-161, `TeleportFailed`); queue matches return `{Teleporting = true, PlaceId,
  AccessCode, PrivateServerId}` (147-153).

### 3e. TeleportAdapter (M, 187 lines)

- `real(log)` 57-118: `TELEPORT_ATTEMPTS = 3` (47); `teleport()` 61-77 retries **only when `TeleportAsync` throws** (waits 1 s,
  2 s); **`ReserveServer` uses `TeleportService:ReserveServer(placeId)` (81) — deprecated; the current API is
  `ReserveServerAsync`**; `TeleportToReserved` 90-105 (`TeleportOptions.ReservedServerAccessCode`, `SetTeleportData`);
  `TeleportToPlace` 107-115.
- `mock()` 120-177: records `Reservations` / `Teleports`, fake codes `mock-access-N` / `mock-server-N`, `FailReserve` /
  `FailTeleport`. **Teleports are only recorded; nothing moves.**
- `default(log)` 179-184: mock when `Dep.UseMocks()`.

### 3f. MatchPlaceReceiver (M, 146 lines; runs on a match server)

- `parseRecord` 59-76 (MatchId, CreatedAt, ≤ 64 UserIds, `SR.FromStorable(Settings)`).
- **`Run()` 97-122**: reads `Inkwave_Matches[game.PrivateServerId]` (98-104) → `RecordUnavailable` / **`NoMatchRecord`**; waits
  while fewer roster players are present than listed, up to `RosterWait` (20 s), polling every 0.5 s (110-113; presence =
  `Players:GetPlayers()`, not "profile loaded"); **nobody → `NobodyArrived` (114-116)**; then `Port:StartMatch(settings)` (117).
  On every failure it only returns `(false, reason)` (MMS logs a Warn, 659-662): **nobody present is sent anywhere**.
  The record is never deleted after reading.
- **`HandleMatchEnded()` 124-136**: `TeleportToPlace(everyone present, LobbyPlaceId, {FromMatchId})` (127-131) and
  `MR:ForgetAsync(roster)` (132-135). It is wired to `MatchService.MatchEnded`, which fires **as the Results phase begins**
  (MM 1857-1866, §6), so players would leave before the round-end show (Results = 20.35 s, MatchConfig 92) plays.
  `AbortMatch` fires no MatchEnded (MS 463-471): an aborted match would never send anyone back.

### 3g. MatchReconnect, MatchPort, Catalog, SettingsRules

- **MR** (91 lines): map `Inkwave_Reconnect` (38); `RememberAsync(userIds, {MatchId, PlaceId, AccessCode})` 45-61 (TTL
  `ReconnectTtl` 900 s); `LookupAsync` 63-77; `ForgetAsync` 79-85.
- **MP** (139 lines): `IsAvailable` 54-56 (StartMatch exists); `IsIdle` 69-78 (phase Waiting / Lobby); **`IsReserved` 80-86 =
  `GetRosterPolicy().Owner` is a string**; `StartMatch` 88-100 (pcall, never throws); `OnMatchEnded` 106-124.
- **Cat** (336 lines): `GetModeLimits` 168-183 (a registered mode's MaxPlayers clamped to `Custom.MaxPlayers` = 8; else
  `Custom.ModeLimits`); `GetMapsForMode` 196-208 (`FallbackMapId` when MapService cannot list maps); **`GetQuickPlayMaps`
  210-220 (real maps first: `IsTestMap` maps only when nothing else supports the mode)**; `IsPlaylistAvailable` 231-243;
  `ValidateSettings` 245-264 (ModeService:ResolveSettings, `HasMap`, `SupportsMode`).
- **SR** (359 lines): **`ToStorable` 277-301 / `FromStorable` 304-354** (TeamAssignments with string keys). **Neither carries
  `TeamSize` (nor `NoRewards`)**: a phase 2 record would lose a TeamSize even if the formation set one.

### 3h. The phase 2 data flow, end to end (today's code)

```
lobby A: RequestJoinQueue → QCore.Join → MSP.Publish  ─┐            (EnqueuedAt = sort key)
lobby B: RequestJoinQueue → QCore.Join → MSP.Publish  ─┤ Inkwave_Queue_<QueueId>
every lobby, every 1 s: AcquireLease(QueueId) per playlist (Inkwave_Leases) ──► the holder:
   Snapshot ≤64 → MF.Form → BuildSettings → Claim (UpdateAsync per entry)
   → La.reservedServer: TA.ReserveServer → Inkwave_Matches[privateServerId] = record (1800 s)
   → MSP.Remove entries → PostTicket per user (Inkwave_Tickets, 120 s)
every lobby, every 2 s, per local searcher: TakeTicket → MarkFound (Joining) → MatchFound
   → MR.RememberAsync (Inkwave_Reconnect, 900 s) → TA.TeleportToReserved (result ignored)
match server (reserved, same place: today only if MatchPlaceId = this place):
   MPR.Run: read record → wait ≤20 s for the roster → MS:StartMatch(settings) (bots fill)
   MatchEnded (= Results start) → TeleportToPlace(LobbyPlaceId) → MR.ForgetAsync
```

## 4. PartyService and RankedService

- **PartyService** (M = 10-19, 234 lines): parties are **per server** (one PartyCore in memory). Signal `PartyChanged(partyId)`
  40. Remotes `RequestPartyAction` / `RequestSetReady` (104-107) → `PartyUpdated` (89-91). API 141-221: `GetParty`,
  `CreateParty`, `Invite`, `AcceptInvite`, `DeclineInvite`, `LeaveParty`, `Kick`, `Promote`, `SetReady`, `GetPartyIdOf`,
  `GetLeaderUserId`, `GetMemberUserIds`, `GetMemberPlayers`, `AreAllReady`, `ResetReady`, `SetReadyInterceptor`, `GetCore`.
  No client listens to `PartyUpdated` and nothing fires `RequestPartyAction` (10-19 code map §7a). A party does not travel
  with a teleport: the members land together, but the party record stays on the old server.
- **RankedService** (M, 1547 lines) touchpoints:
  - `QS:SetJoinFilter(joinFilter)` 1334 (ranked group rules, 903-916); `QS.QueueChanged` → `processQueue` 1338-1348, which
    **claims every accepted ranked entry in the pool with `HOLD_TOKEN`** (942) so MatchFormer never forms it;
  - **launches in-server only**: `formationPass` 1119- requires `matchServiceIdle()` (Waiting / Lobby, 202-207) — it does
    **not** look at the rotation's roster policy; `launch` 1016-1117 calls `MatchService:StartMatch` directly (1054-1056) with
    `TeamSize = playlist.TeamSize` (1029), `Ranked = true`, `NoRewards` in Studio.
  - Ranked searches are kept out of the rotation only by MMS's availability check refusing **every** playlist with
    "RotationRunning" (MMS 582-584). The client: `RankedController:JoinQueue(queueId)` fires `RequestJoinQueue` (228-243).

## 5. RotationService (the lobby's bot rounds) and the "RotationRunning" interplay

- RS header **1-45** (10-18): rounds run back to back; humans are held in the lobby until `RequestDeploy`; "Queue / Party /
  Matchmaking / Ranked stay in code but never find MatchService idle" (24-25). Signals `StateChanged` 100, **`DeployedChanged(player,
  deployed)` 102**.
- **`ROTATION_POLICY` 156-167**: `AutoJoin` bots only, `SpawnOnReset` nobody, `KeepMap = true`, `AllowQuit = true`,
  `QuitCombatLock = 5`, **`Owner = "Rotation"` (166)** — set with `MatchService:SetRosterPolicy` while enabled (env
  `SetRotationPolicy` 297-299).
- **Boot**: `Init` 526-653 sets `enablingAtBoot = RotationConfig.Enabled` (531) and holds every joiner in the lobby from the
  moment their combatant exists (558-572). **`Start` 655-700**: `RotationConfig.Enabled` → humans present are held (670-672),
  then a deferred `machine:Enable()` (678-687). Nothing here knows about match servers: **a reserved match server of the same
  place would boot the rotation** (bots, the lobby hold, the roster policy with `Owner`).
- RM (10-14): `Enable` 566-595 (aborts a non-idle match, rotation policy on, everyone held + `Deployed = false`); **`Disable`
  602-635** (policy off, `AbortMatch`, everyone released with `Deployed = true`: "the classic flow"); `HandlePlayerAdded`
  1593-1603 (rotation off → `SetDeployed(player, true)`); `Deploy` 1494 (`"Disabled"` when off); `GetState` 474-521.
- **The interplay**: MP.IsReserved (Owner set) → (a) `La.inServer.CanLaunch` → "RotationRunning" (La 87-90), (b) MMS
  availability refuses every queue join "RotationRunning" (MMS 582-584), (c) custom-lobby actions refused (MMS 547-556). In
  phase 2 the queue's launcher is `reservedServer`, which never asks the port, so only (b) still blocks searches.
- **`SuspendForTests()` 910-** (used by Bootstrap's DevBridge `RunTests`): the round ends without results, rotation bots
  leave, humans respawn in the classic flow, MatchService idle with its default policy; returns the resume function.
  `SetEnabled(on)` 764; `IsEnabled` 776; `IsDeployed` 754; `Deploy(player, loadoutIndex)` 744; `HandleDeployRequest` 418.
- **RotationConfig** (10-18, 94 lines): `Enabled = true` (72); maps (73-76) `TidewaterPlaza` and `TestingMap` (MinTeamSize 10),
  both with modes TDM + CTF only; `MaxPlayers = 20` (90). **Duel is not a rotation mode.**

## 6. MatchService / MatchMachine

- **MS** (10-18, 573 lines): signals `PhaseChanged` 104, `MatchStarted` 106, **`MatchEnded` 108 ("as Results begins")**,
  `ParticipantLeft` 112. API: `GetPhase` 245; **`StartMatch(settings)` 269-271** (raises; Waiting / Lobby only); `EndMatch`
  278-280; **`LeaveMatch`** (QUIT MATCH) 328-337: the player is **benched until the match resets** (header 17-21);
  `AddParticipant` 442-451; **`AbortMatch` 469-471 (no results, no MatchEnded)**; `SetRosterPolicy` 478-480 /
  `GetRosterPolicy` 482-484; `SetLobbyMapOverride` 491-493 (Studio specs); `SetPhaseDurations` 506-508.
- **MM** (10-18, 3514 lines):
  - `RosterPolicy` 198-216 (`AutoJoin`, `SpawnOnReset`, `KeepMap`, `AllowQuit`, `QuitCombatLock`, `Owner` 213-215);
    `SetRosterPolicy` 723-756 (unknown fields raise); `_allows` 800-811 (no policy = everyone).
  - `Boot` 522-531 loads the lobby map (`MatchConfig.Map.LobbyMapId = "TidewaterPlaza"`, MatchConfig 150) and enters Waiting.
  - **`StartMatch` 822-** : phase check 829-831 — **no check of the policy's `Owner`** (only matchmaking's launchers read it);
    `Source` 834-838 ("Custom" / "Test", else "Queue"); `RosterUserIds` 840-849; ModeService:ResolveSettings, `HasMap`,
    `MapSupportsMode` (856-870).
  - **Results start = `MatchEnded`**: `_setPhase("Results", duration)` 1857, `MatchResults` to all 1859, `OnMatchEnded` 1860-1866.
  - **`_enterResetting` 2214-2226** (after Results: paint / teams reset, back to the lobby map unless KeepMap) and
    `_finishReset` 2228-2239 (respawns by `SpawnOnReset`).
  - **Team caps**: `_teamCap` 2367-2373 = `Settings.TeamSize` in team modes, else nil; `_rosterCapacity` 2376-2383 =
    `min(mode.MaxPlayers, TeamSize × TeamCount)`.
- **MatchConfig** (10-18, 183 lines): phase lengths 87-94 (`Loading 1`, `Intro 4.2`, `Ended 2.6`, **`Results 20.35`**,
  `Resetting 1`); `AutoStartMatches = false` (85); `MapReady = {Enabled, MaxWait 6}` (159).
- Without a roster policy (a match server with the rotation off) every combatant joins on its own (AutoJoin nil) and everyone
  respawns at the reset: the queue match takes the humans on the server plus its bots.

## 7. DuelMode and the team-size caps (1v1 → 4v4)

| Where | Line | Today | Effect on 3v3 / 4v4 |
|---|---|---|---|
| DM `RULES.MaxPlayers` | 88 | `4 -- 2v2` | definition `MaxPlayers = RULES.MaxPlayers` (261): the roster and bot fill cap at 4 |
| DM header / Description | 3, 8, 257 | "Duels 1v1 / 2v2", "Short rounds of 1v1 or 2v2" | text only |
| `ModeCatalog` Duel entry | 102-115 | Description 106, `PlayersLabel = "1v1 / 2v2"` 109 | text only (client cards don't read it) |
| QC `Custom.ModeLimits.Duel` | 333 | `{2, 2, 4}` | fallback only (Cat uses the registered definition first) |
| `ModeRegistry` | 33, 44, 254-260 | `TeamSize` accepted, `MAX_TEAM_SIZE = 8` | 4 OK |
| Cat `GetModeLimits` | 175 | clamps to `Custom.MaxPlayers` = 8 | 8 OK |
| **MF `BuildSettings`** | **207-223** | **no `TeamSize`** | without TeamSize, `_rosterCapacity` and BotService's `FillPlan.Capacity(mode, settings.TeamSize, mapMax)` (BotService 1154-1165, FillPlan 50-59) fill to the **mode's** MaxPlayers: **today a queued Duels1v1 becomes 2v2 with bots** (4 = Duel MaxPlayers); with MaxPlayers 8 every duel would fill to 4v4 |
| **SR `ToStorable` / `FromStorable`** | **277-301 / 304-354** | **drop `TeamSize`** | a phase 2 record loses it even once BuildSettings sets it |
| DuelRules.spec | 62-65 | expects `MaxPlayers == 4`, "2 teams of up to 2" | must change |
| Tidewater map | builder Metadata 71-76 | `MaxPlayers = 8` attribute (live value per the 10-18 audit) | FillPlan caps at 8: 4v4 = 8 fits |

- Duel rules (DM 1-31, 81-89): 5:00 duel, first to 3 round wins (`ScoreLimit`), 60 s rounds, no respawn inside a round
  (`RespawnRules.Enabled = false` 269-274), 4 s intermission with respawns on (2 s delay), sudden-death overtime, forfeit when a
  side is empty; `SpawnRules = TeamBase` (275); `WeaponRules = Loadout` (276). Results `ModeData.TeamSize` 460-463.
- Duel has **not been reachable since wave H** (tester-build audit, `reference/tester_build/audit/DIGEST.md:586`): no live
  playtest of Duel with today's HUD, death screen and Equip frame exists.

## 8. Maps for Duel

- `MapService:SupportsMode(mapId, modeId)` 112-115 → the map's `SupportedModes` attribute (`"*"` = all). `GetMapIds` 79,
  `GetMapInfo` 83, `HasMap` 108.
- **TidewaterPlaza**: builder `Metadata = {DisplayName "Tidewater Plaza", SupportedModes = MapConventions.AllModes ("*",
  MapConventions:41), MaxPlayers = 8, IsTestMap = false}` (TidewaterPlaza builder 71-76); the 10-18 audit read `IsTestMap=false,
  MaxPlayers 8` on the live model. Spawn pads per team exist (TDM / CTF run there). **Hosts Duel** if the live attribute is
  still `"*"` (not re-read in Studio).
- **TestingMap**: `IsTestMap = true` (10-18 audit), `MaxPlayers 20` (map_bots 10-09); `SupportedModes` unknown locally.
  `Cat.GetQuickPlayMaps` skips test maps while a real map supports the mode (Cat 210-220), so **every queued duel would be on
  Tidewater** unless a playlist sets `MapPool`.
- The lobby/boot map is `TidewaterPlaza` (MatchConfig 150); the rotation uses both maps for TDM / CTF only.

## 9. Network contract

- **Remotes** (10-19, 150 lines; c2s need a RateLimit, s2c don't):

| Message | Line | Dir | Payload | Owner | Rate |
|---|---|---|---|---|---|
| `RequestJoinQueue` | 71 | c2s | `JoinQueueRequest {QueueId}` | QueueService | 3 / 1 s |
| `RequestLeaveQueue` | 72 | c2s | `ClientReady` (empty table) | QueueService | 3 / 1 s |
| `RequestPartyAction` / `RequestSetReady` | 73 / 74 | c2s | | PartyService | 6 / 2 s |
| `RequestCustomLobbyAction` | 75 | c2s | | MatchmakingService | 10 / 4 s |
| `RequestDeploy` | 86 | c2s | `DeployRequest {LoadoutIndex?}` | RotationService | 3 / 1 s |
| `Notify` | 135 | s2c | `Notify {Kind, Data, ...}` | MatchService | |
| **`QueueStatus`** | **138** | s2c | | QueueService | |
| `PartyUpdated` / `CustomLobbyUpdated` | 139 / 140 | s2c | | | |
| **`MatchFound`** | **141** | s2c | | MatchmakingService | |
| `RotationStateChanged` | 146 | s2c | `RotationState` | RotationService | |

- **Types/Net** (M): `ClientReady` 25; `JoinQueueRequest` 86; `DeployRequest` 127; **`QueueStatus` 350-356** `{QueueId?, State =
  "Idle" | "Searching" | "Found" | "Joining", SearchStartedAt? (server time), EstimatedWait?, Reason?}`; **`MatchFound` 376-381**
  `{MatchId, ModeId, MapId, Teleporting}`; `RotationPhase` 456; `RotationState` 472-479 `{Phase, MapId, ModeId, RoundEndsAt?,
  Vote?, Deployed}`.
- **SocialSchemas** (M = 10-19): `JoinQueue = Schema.table{QueueId = ID (1..64 chars)}` 50; `LeaveQueue = Schema.table{ClientVersion?}`
  53 (closed tables: unknown fields rejected).
- **NetPort** (M): one validator + one handler per c2s message (41-51); `Fire` / `FireList` pcall-wrapped (53-68).
- **Net** (M): server pipeline direction → one table arg → rate limit → validator → handler (23-30); **`Net.Server.On` allows
  one handler per message (529-532)**; **`Net.Client.On` is a Signal per message: any number of client listeners (841-868)**
  — a new MatchmakingController can listen to `QueueStatus` / `MatchFound` beside the old Menus.
- **SecurityConfig** (10-15): `Queue.NotLeader` / `Queue.Rejected` / `Lobby.Rejected` are class "Lag" (179-180, 187);
  `RequestLeaveQueue` stays allowed for ignored players (285); Studio never enforces (271).
- **TeleportService facts** (create.roblox.com, read 2026-10-20): `ReserveServer` is deprecated, `ReserveServerAsync(placeId)`
  is current (returns the access code first); `TeleportAsync(placeId, players, options)` can fail late "without throwing an
  error" → `TeleportService.TeleportInitFailed(player, teleportResult, errorMessage, placeId, teleportOptions)`; the guide retries
  `Flooded` (after 15 s) and `Failure` (after 1 s); **"TeleportService doesn't support playtesting in Roblox Studio"**; teleport
  data "is visible to the client and unencrypted"; `SetTeleportGui(gui)` is called on the client and **scripts inside that GUI
  don't run** (it is a still picture while the client transfers); the destination's ReplicatedFirst takes it with
  `GetArrivingTeleportGui()` and must parent it to PlayerGui; `DataModel.PrivateServerId` / `PrivateServerOwnerId` are "Not
  Replicated" (server-side reads; a reserved server has a non-empty id and owner 0, a VIP server a non-zero owner).
- **MemoryStore facts** (same date): request units **1000 + 120 × concurrent users per minute** (experience-wide);
  **`GetRangeAsync` costs one unit per returned item** (empty = 1); memory **64 KB + 1.2 KB × users**; a single sorted map lives
  on one partition, throttled at **about 30,000 units/min**; value ≤ 32 KB; Studio has the same limits ("you're the only user")
  and isolated data.

## 10. Server boot and the profile lock

- **Bootstrap** (10-18, 137 lines): `ServerBootState = "Booting"` on ReplicatedStorage (35-36) → `Net.Server.Init()` (40,
  creates every remote before any service Init) → `Loader.Load` → `"Ready"` (131-132). Studio DevBridge `RunTests` (76-112):
  holds SpecArena, `MatchService:SetLobbyMapOverride`, **`RotationService:SuspendForTests()`**, runs TestRunner, resumes.
  Header: "Do not add game logic here".
- **DataService** (10-15 = 10-19): `ProfileLoaded(player)` 80 / fired 244; PlayerRemoving → `ReleaseAsync(player, "Leave")`
  266-269; **`IsLoaded(player)` 339**. **DataConfig** (M): `SessionLockTimeout = 180`, **`LockRetryInterval = 5`, `LockWaitMax =
  30`** (78-80): a server that finds a live lock retries every 5 s and steals it after 30 s (ProfileManager 591-624). A
  teleporting player's old server releases on PlayerRemoving; the match server's first load try can land before that release
  and then waits 5 s.
- **LobbyPlateService** (10-18): builds the walkable plate when `LobbyPlateConfig.Enabled` (Start 246-249); walkers = players with
  `Deployed == false`. Nothing gates it on a match server.

## 11. Client: the lobby (LC 10-19 live)

- **Top level**: `enabled = RotationConfig.Enabled == true` **198**, `flow = LobbyFlow.new(enabled, os.clock())` **199** — both
  computed when the module is required. **194 / 200 top-level locals** (recounted from this copy; the comment at 2838 agrees;
  240-241 says 199, outdated). New state goes in fields / tables: `LobbyController.Loading`, `IntroOwed`, `ShownDepth`,
  **`Defaults`** (166-173), `EquipPassed` / `EquipIndex` (fields, 813-838), `weaponsUi` (224-237).
- **`LoadingHeld()` 176-183 / `LoadingUp()` 186-193** (the join's loading screen still covers / is up).
- `soon(button, what)` 430-445 (wobble + notice); `dispatch(event)` 475-480; `reopenVote` 466-473.
- **`deploy()` 806-859** (the SPAWN action):
  1. `LoadingUp()` → return (807-809);
  2. unless `EquipPassed`: the Equip frame first — `equip:Confirm()` when open (820-822), else `OpenJoin{Spawn = …}` when
     `flow.Deploy == "Idle" and LobbyFlow.canSpawn(flow)` (824-843); the frame's Spawn sets `EquipIndex` / `EquipPassed` and calls
     `deploy()` again (828-842);
  3. `LobbyFlow DeployPressed` → `fire("RequestDeploy", {LoadoutIndex = EquipIndex or data.Selected})` (851-858).
- **F / pad X**: `runAction("Deploy")` 2076-2100 → `UiFx.Activate(lobbyBinder.Spawn)` (2097): **keys and clicks share HudNew's
  SPAWN handler**. `routingContext` 2064-2074 (`SpawnQueue` 2070).
- **The binder's actions** (`bindScreens` 2478-2511, `LobbyScreen.new` 2487-2506): `Open(screen)` → `dispatch Open` (2488-2490),
  **`Deploy = deploy` (2491)**, `Settings`, `Soon`, `Vote = reopenVote`, `Has(screenId)` (2499-2502: the screen is registered),
  `Focus()` (2503-2505: EquipScreen shown).
- Public API: `IsInLobby` 2818; `GetScreen` 2823; `GetData` 2827; `OpenSettings` 2831; **`OpenScreen(screen)` 2840-2842**;
  **`Back()` 2844-2846**; **`Spawn()` 2853-2871** (back to the lobby screen, then `UiFx.Activate(spawn)` deferred: "exactly as a
  click"); `InventoryCall` 2873; `WireInventoryBadge` 2894.
- **LF** (10-19, 443 lines): `ScreenNames` 90-100 (`Gamemodes = "GamemodesScreen"` 98); `REASONS` 104-121 (deploy refusals);
  `lobbyActive` 164-172 (`Enabled` and not deployed, …); `canSpawn` 188-195 (phase nil or Round); `open` 229- (needs
  `lobbyActive` and `Deploy == "Idle"`); `present` 389-422 — **with `Enabled = false` the lobby never shows and `Context` /
  `HudVisible` are nil (LC leaves input and HUD alone)**.
- **IR** (10-19, 104 lines): `Deploy = {F, ButtonX}` 33; `allowed` 55-79 (Deploy only on screen "Lobby" with `SpawnEnabled or
  SpawnQueue`; Back on Gamemodes / Pass 70-71).
- **HN** (10-19 live binder, 1906 lines): `openScreen(screenId, b)` 817-827 (`actions.Has` → "Soon!" when missing, else
  `actions.Open`); Gamemodes button 842-850 (the vote while one runs, else `openScreen("Gamemodes")`); **SPAWN 904-933**:
  `deployNow()` 904-915 (burst + droplets → `actions.Deploy()`), the `Activated` handler 919-933 — Spawning / queued → ignore;
  `Ready and enabled` → `deployNow`; Loading / Waiting / Ready-disabled → **queued** ("SPAWNING...", deploys when the round
  opens). `self.CanQueue = true` 1575; `SetSpawn` 1578-; `fitScreenTopbar(gui, {"Screen.LobbySettingsBtn"})` 954.
- **LobbyScreen** dispatcher (10-19, 727 lines): gui `Version = "LobbyHUDNew"` → HudNew, else Hud; no `SpawnAction` attribute
  exists today.

## 12. Client: Gamemodes (GMD 10-19 live)

- **GM** (191 lines): `Cards` 31-40 — `Duel1v1Card` ModeId "Duel", `Duo2v2Card` "Duo", `Trio3v3Card` "Trio", `Squad4v4Card`
  "Squad", `RankedCard` "Ranked", `GunGameCard`, `TeamDeathmatchCard`, `FreeForAllCard`; `JoinCard = "TeamDeathmatchCard"` 43.
  The ModeIds are **card ids, not QueueIds** (no "Duels1v1" anywhere in the client).
- **GS** (516 lines): per card `ModeId` = the template attribute, else GM's (173); `Playable` = attribute (176); only one Join
  card (191-200). **`activate(button)` 245-273: `Playable` → `actions.Join(button)`, every other card → `actions.Soon(button)`**,
  BackBtn → `actions.Back()`, invites → Soon.
- **GC** (826 lines): `ACTIONS` 351-361 (`Join`, `Soon`, `Back`); `bind` 387-416; `Open` 689-703 (`LobbyController:OpenScreen("Gamemodes")`);
  `Back` 707-718; **`Join` 722-735 → `LobbyController:Spawn()`** (else Back); `Soon` 738-750 (SoonBubble); Studio DevBridge
  "State", "Mount", "Open", "Back", "Press", "Rotation", "Entrance" (583-). Template: `StarterGui.UI.GamemodesScreen`, gui
  `Version = "InkShotGamemodes"`, cards `Screen.Competitive.*` / `Screen.Arcade.*`, attributes `ModeId`, `Playable`
  (gamemodes CHANGES.md).

## 13. Screen registration (where a new banner screen would go)

- **Keys.UiScreens** (10-19 live) **238-272**: 23 names (… `GamemodesScreen`, `PassScreen` 270-271).
- **ScreenPolicy** (10-19 live): layers 69-81 — Hud 8, HudText 9, Overlay 22, Menu 40 (exclusive, frees the cursor, modal),
  Popup 46, Results 47, **Toast 55 (not exclusive, no cursor, not modal)**, Settings 57, Transition 70. Screens 87-123 with the
  orders in use: 8, 9, 22-24, **39-45** (Menu: Pass 39, Lobby 40, Weapons 41, Inventory 42, Shop 43, GunPreview 44, Gamemodes 45),
  46 (bundle card), 47-52 (results / vote / match-end), **53 (EquipScreen)**, **55 (QuestCompleted)**, 57 (Settings), 70
  (InkSplatter). **Free unique orders near the top of the lobby: 54 (Toast −1), 56 (Toast +1; the old code menu dim also
  sits at 56)**. Display orders must be unique (UiScreens.spec 32-51).
- **UiScreens** (10-19, 800 lines): `build()` 260-314 binds every **ScreenGui child** of `ReplicatedStorage.UITemplates`
  (= `StarterGui.UI`; `Drafts` is a Folder, never bound), sorted by name (287-292); smoke check expects `#Keys.UiScreens`
  screens (553-600). API 346-533 (`Get`, `WaitFor`, `Show` (OpenWipe per rule), `Hide`, `IsShown`, `SetDefaultSelection`).
- Specs pinning the count **23**: `UIKit/UiScreens.spec` (2, 32-39, 259-260), `UIKit/Contracts.spec` (259); OpenWipe list
  `UIKit/OpenWipe.spec` 67 (wiped) and 68-80 (never wiped).

## 14. Client: loading screen, teleport arrival, Equip frame, the old menus

### 14a. Loading (M 10-13)

- **LB** (46 lines, ReplicatedFirst LocalScript): waits for `LoadingScreen` (15), v2 parts unless `Style = "V1"` (20-23), then
  `LoadingScreen.ShouldShow()` → `Start({Template})` (31-36) and `RemoveDefaultLoadingScreen()` (43-45). **No TeleportService
  call: the arrival hook goes here** (read `GetLocalPlayerTeleportData()` / `GetArrivingTeleportGui()` before `Start`).
- **LSc** (core + V1 look, 1647 lines): API doc 37-60; **`Times.Cap = 45`** (110: the screen leaves by then whatever happens);
  **`Stages` 533-539**: `Join` (0.25, game.Loaded), `Boot` (0.15, 30 s), `Save` (0.25, 20 s, first PlayerDataSync), `Lobby`
  (0.20, 30 s), `Pictures` (0.15, 6 s); `studioMode()` 757-760 (`StudioMode` attribute: "Short" default / "Full" / "Off");
  events `Revealing` / `Done` / `Beat` 764-769; `Style()` 774-780; `newScreen` 1520-1526 (V2 when Style is V2); `ShouldShow`
  1529-1531; DevBridge (Studio) 1533-1589: `State`, **`Replay {Mode?, Hold?}`**, `Freeze`, `Stage`, `Outro`, `Tap`, `Shoot`,
  `Destroy`; `Start` 1592-1600; `Report` / `Finish` / `SetTips` / `Abort` / `IsActive` / `IsHolding` / `IsDone` / `Inspect`
  1606-1644.
- **V2** (1364 lines): beats `T` 44-85 (**`MinSeconds = 10`** 65, the module's `MinSeconds` attribute overrides it, read at
  395-396); `V2.new(options, core)` 383- (`options.Mode`, `MinSeconds`, `Fake`, `Manual`, `Watch`); the stage loop 1072-1145
  (READY when every stage is done, the bar filled, the logo shown 1.2 s and `readyEarliest` passed, or at the 45 s cap).
- **LCt** (210 lines): reports `Save` (first PlayerDataSync, 152-156), **`Lobby` (`lobbyReady()` 110-115: `LobbyController`
  presented when `RotationConfig.Enabled`, else `UiScreens:IsReady()`)**, `Pictures` (117-133), tips (70-108), music hold
  (60-68, 172-178). The "Roster" stage of an arrival screen would be reported here.

### 14b. Equip frame (LHN/pull 10-19)

- **EC** (1382 lines) opens on **Respawn** (≈0.55 s after the local player is splatted with `RespawnAt` set, 8-12, `openRespawn`
  619-, `watchRespawn` 920-1009) and on **Join** (`OpenJoin(actions)` 1238-1269, needs a loaded profile: `data.Source ~= "None"`
  1246). Module attributes `Enabled`, `Respawn`, `Join` (20-21, 174). **No trigger for "a match starts and everyone spawns at
  Intro"** (Duels spawn without a death first). `Confirm` 1271; `IsOpen` 1310; `Close` 1314; `Inspect` 1336.

### 14c. The old code-built menus (M 10-13 = 10-15)

- **Menus** run in settings-only mode while `RotationConfig.Enabled` (825; header 28-34) but **still listen to `QueueStatus` /
  `MatchFound`** (853-858 → `onQueueStatus` 469-475 / `onMatchFound` 477-484 → `handleQueueOutcome` 438-467), and their status
  overlay is created in `Mount` regardless of the mode (1551-1555). Its matchmaking panel stays hidden in settings-only mode
  (`statusVisible` 1104-1111 only shows it in Menu / Roam / Results flows), **but its toasts are not**: a refused or ended
  search would put an old-style toast at the top centre (`toast` 220-227 → `Status.Toast` 181-) and `Found` plays the Start cue
  (465) — on top of the new banner.
- **PM** (183 lines): `UNAVAILABLE` 42-50; **`REASON_TEXT` 54-95** (every QCore / MMS / ranked reason) — **no text for
  `RotationRunning`** (it reads "Couldn't start the search"); `SILENT = {Requeued}` 98-100; `reasonText` 116-121.
- **QM** (201 lines, pure, reusable): phases `Idle | Requesting | Cancelling | Searching | Found | Joining` 17; `onRequest` 67;
  `onCancel` 76; `onStatus` 93-143 (Requeued is transient; a refusal while another search runs names the requested playlist);
  `onMatchFound` 145; `step` 162-176 (`RequestTimeout = 6` s → `NoResponse`); `view` 178-198 (`clock` m:ss 61-64).
- **Play** screen (606 lines) and the status overlay's queue panel (Status 53-) are the old queue UI: unreachable today.
- **RankedController** `JoinQueue(queueId)` 228-243.

## 15. Specs that pin this behaviour

| Spec (copy) | What it pins |
|---|---|
| `Social/QueueCore` (M) | join / leave / party rules / requeue / statuses on LQP; Duels1v1 / 2v2 joins (158-198, 268-278) |
| `Social/MatchFormer` (RTA) | formation, bot fill timing, `Forms` (`Duels1v1` 178), BuildSettings fields |
| `Social/MemoryStore` (RTA) | MockMemoryStore contract; MSP claims, leases (`AcquireLease("Duels1v1")` 228), tickets, failure hooks |
| `Social/Teleport` (RTA) | phase 2 with mocks: TA mock (51-76), reserved launcher (78-153), receiver (155-228), **end-to-end Duels2v2 across two simulated lobby servers (230-)** |
| `Social/MatchPort`, `Social/SettingsRules`, `Social/SocialKit`, `Social/CustomLobbyCore`, `Social/LobbyCodes`, `Social/PartyCore` | ports, storable settings, Deployment / NetPort / schemas, custom lobbies, parties |
| `Social/Structure` (M) | the planned playlists exist (99-113: includes Duels1v1 / 2v2); every queueable playlist: `MaxPlayers == TeamCount × TeamSize`, `MaxPartySize <= TeamSize` and `<= Party.MaxSize`, expansion ordered (115-) |
| `Social/Integration/SocialFlow` (RTA) | live services through `Net.Server._Dispatch` during `RunTests` (rotation suspended); fake and real MatchService paths |
| `Menus/PlaylistQueue` (RTA) | PM listing (Turf War first, Studio-only after), QM transitions, the clock |
| `Menus/QueueReasons` (M) | `SERVER_REASONS` 26-52 must all have PM text (214-234); **`RotationRunning` is not in the list** |
| `Security/QueueRace` (M) | Q1: a search cancelled while its publish is in flight leaves the pool |
| `Rotation/RotationGuards` (RTA) | **the in-server launcher refuses "RotationRunning" while reserved (215-237)**; `MP.IsReserved` (203-213); QUIT MATCH rules |
| `Rotation/Integration/RotationLive` (RTA) | **a deployed player's `RequestJoinQueue {DevDummy}` is refused, `QS:Join` → `"RotationRunning"` (250-258)**; custom lobby refused (259-264) |
| `Rotation/RotationMachine`, `RotationRules`, `AdminRound`, `FriendLinks`, `VoteCountdown` | rotation behaviour (unchanged by matchmaking unless the boot gate changes) |
| `Modes/Duel/DuelRules` (M) | **definition: `MaxPlayers == 4`, both Duels playlists `MaxPlayers <= mode.MaxPlayers` (50-72)**; `ModeData.TeamSize` 180-193 |
| `Modes/Duel/DuelMatchFlow` (M), `Modes/Duel/Integration/DuelLive` (RTA) | duel flow with `TeamSize` passed explicitly (27; 45) |
| `Damage/NoClientDamage` (M) | no c2s message owned by Damage / Respawn / Spawn services; **c2s names / payloads must not contain "Damage", "Health", "Kill", "Eliminat", "Respawn", "Heal"** (14-16) unless reviewed |
| `QA/Integration/RemoteFuzz` (10-15 copy) | **a template for every c2s remote (494: "new remotes must be added here")**; `RequestJoinQueue {QueueId = "QaNoSuchQueue"}`, `RequestLeaveQueue` = READY_SHAPE; every template must be refused by the live server |
| `UIKit/Contracts` (LHN code) | wave H requests (13 `RequestSchemas` validators, 64-70); **23 screens (259)** |
| `UIKit/UiScreens` (LHN code) | **23 screens, unique display orders (32-51)**, templates present with a design size (259-) |
| `UIKit/OpenWipe` (LHN code) | which screens wipe (67) / never wipe (68-80) |
| `Lobby/LobbyHudNew`, `Lobby/LobbyHud`, `Lobby/LobbyFlow` (LHN code), `Lobby/LobbyLayout`, `Lobby/LateScreens` (LHN pull) | lobby template contract, routing, SPAWN + queue, top-bar audit (`TOP_ELEMENTS` LobbyLayout 42), `Prompt == "Press F"` |
| `Lobby/GamemodesScreen` (GMD) | **8 cards with ModeId, only TDM `Playable` (241-249)**; Join → Spawn (352-370); **"every other card and the invite slots answer Soon!" (372-388)** |
| `Loading/LoadingGate`, `LoadingProgress`, `LoadingV2`, `LoadingTimeline` (M) | the stages, the cap, v2's minimum and beats |
| `Core/Contracts` (M) | Keys / Remotes consistency, `Name` = module name for every service and controller (140) |

## 16. Checksums of the copies used

| Script (copy) | Lines | Checksum |
|---|---|---|
| Shared.Config.QueueConfig (RTA/after) | 367 | 3600019493 |
| …QueueService (M) | 251 | 2495293819 |
| …QueueService.QueueCore | 583 | 3863182439 |
| …QueueService.LocalQueuePool | 137 | 2825896565 |
| …QueueService.MemoryStoreQueuePool | 302 | 1129709794 |
| …QueueService.QueueTypes | 56 | 2378368177 |
| …MatchmakingService (M) | 795 | 3554523592 |
| …MatchmakingService.MatchFormer | 226 | 2616793727 |
| …MatchmakingService.Launcher | 169 | 2984992179 |
| …MatchmakingService.TeleportAdapter | 187 | 395294548 |
| …MatchmakingService.MatchPlaceReceiver | 146 | 935610135 |
| …MatchmakingService.MatchReconnect | 91 | 3719150841 |
| …MatchmakingService.MatchPort | 139 | 2718360153 |
| …MatchmakingService.Catalog | 336 | 2335930540 |
| …MatchmakingService.SettingsRules | 359 | 1589716390 |
| …MatchmakingService.CustomLobbyCore | 1041 | 2769897597 |
| …MatchmakingService.CodeRegistry | 143 | 2426359592 |
| …PartyService (M = 10-19) | 234 | 2560524738 |
| …PartyService.SocialKit.Deployment | 59 | 3249622665 |
| …SocialKit.MockMemoryStore | 274 | 3842148352 |
| …SocialKit.NetPort | 79 | 933855027 |
| …SocialKit.SocialSchemas (= 10-19) | 69 | 2849057238 |
| …SocialKit.Validate | 78 | 4199279622 |
| …RankedService (M) | 1547 | 701102858 |
| …RotationService (RTA/delete/after) | 961 | 2557139339 |
| …RotationService.RotationMachine (admin_dashboard after, 10-14) | 1727 | 923290748 |
| …RotationService.MapSupport (M) | 71 | 192349236 |
| …MatchService (RTA/delete/after) | 573 | 3801256076 |
| …MatchService.MatchMachine (RTA/delete/after) | 3514 | 3606091354 |
| Shared.Config.MatchConfig (RTA/delete/after) | 183 | 3266982362 |
| Shared.Config.RotationConfig (RTA/delete/after) | 94 | 4172557851 |
| Server.Bootstrap (RTA/delete/after) | 137 | 3527218808 |
| Server.Modes.DuelMode (M = 10-17) | 514 | 2698596135 |
| Shared.Modes.ModeCatalog (M) | 174 | 2656326189 |
| …ModeService.ModeRegistry (M) | 298 | 4194477908 |
| …MapService (M) | 118 | 2557034955 |
| …MapService.MapManager (M) | 278 | 1052435126 |
| …BotService (M) | 1669 | 1183808322 |
| Server.Bots.FillPlan (M) | 83 | 1742868791 |
| DevTools.MapBuilders.TidewaterPlaza (M) | 271 | 1755866446 |
| …DataService (settings_inkshot rebind after = 10-19) | 445 | 1148923537 |
| …DataService.ProfileManager (M) | 1018 | 3658748167 |
| …DataService.DataConfig (M) | 138 | 812020369 |
| Shared.Networking.Remotes (10-16 = 10-19) | 150 | 704329971 |
| Shared.Networking.Net (M) | 894 | 1311658970 |
| Shared.Types.Net (M) | 484 | 915327107 |
| Shared.Config.SecurityConfig (10-15) | 368 | 3847583416 |
| …LobbyPlateService (lobby_camera mirror 10-18) | 295 | 3351125344 |
| Client.Controllers.LobbyController (LHN code, live) | 2920 | 1231596728 |
| …LobbyController.LobbyFlow (LHN code) | 443 | 1511953082 |
| …LobbyController.InputRouting (LHN code) | 104 | 1094005340 |
| …Screens.LobbyScreen (LHN code) | 727 | 4005114055 |
| …LobbyScreen.HudNew (LHN code) | 1906 | 1843912681 |
| Client.UI.SoonBubble (LHN code) | 355 | 2466117761 |
| Shared.Types.Keys (LHN code) | 296 | 2248711081 |
| …UiScreens.ScreenPolicy (LHN code) | 176 | 3425564763 |
| Client.Controllers.UiScreens (LHN pull) | 800 | 1843097722 |
| Client.Controllers.EquipController (LHN pull) | 1382 | 3698175285 |
| …UiScreens.OpenWipe (LHN pull) | 278 | 3661662640 |
| Client.UI.UiFx (LHN pull) | 1588 | 3393644005 |
| Client.Controllers.GamemodesController (GMD) | 826 | 2201809237 |
| …GamemodesController.GamemodesModel (GMD) | 191 | 2421720470 |
| …GamemodesController.GamemodesScreen (GMD) | 516 | 1901927980 |
| ReplicatedFirst.LoadingBoot (M) | 46 | 3090781581 |
| ReplicatedFirst.LoadingScreen (M) | 1647 | 4595204 |
| ReplicatedFirst.LoadingScreen.V2 (M) | 1364 | 3123250078 |
| Client.Controllers.LoadingController (M) | 210 | 1298382510 |
| …UIController.Menus (M = 10-15) | 1948 | 61899855 |
| …Menus.Model.PlaylistModel (M) | 183 | 970732858 |
| …Menus.Model.QueueModel (M) | 201 | 1322035185 |
| …Menus.Screens.Play (M) | 606 | 4119657716 |
| …Menus.Overlays.Status (M) | 253 | 1568040329 |
| Client.Controllers.RankedController (M) | 283 | 2466693460 |
| Tests.Social["QueueCore.spec"] (M) | 482 | 724719140 |
| Tests.Social["MatchFormer.spec"] (RTA) | 235 | 4270403476 |
| Tests.Social["MemoryStore.spec"] (RTA) | 373 | 1061650886 |
| Tests.Social["Teleport.spec"] (RTA) | 354 | 3687737955 |
| Tests.Social["MatchPort.spec"] (RTA) | 156 | 620910967 |
| Tests.Social["SettingsRules.spec"] (RTA) | 228 | 1864342591 |
| Tests.Social["SocialKit.spec"] (RTA) | 255 | 214425418 |
| Tests.Social["CustomLobbyCore.spec"] (RTA) | 644 | 2018093947 |
| Tests.Social["LobbyCodes.spec"] (M) | 112 | 2571955750 |
| Tests.Social["PartyCore.spec"] (M) | 504 | 2174713208 |
| Tests.Social["Structure.spec"] (M) | 190 | 2860733577 |
| Tests.Social.Integration["SocialFlow.spec"] (RTA) | 299 | 2614170430 |
| Tests.Social.Fakes.SocialFakes (M) | 268 | 161974013 |
| Tests.Menus["PlaylistQueue.spec"] (RTA) | 165 | 3778686717 |
| Tests.Menus["QueueReasons.spec"] (M) | 279 | 1937387046 |
| Tests.Security["QueueRace.spec"] (M) | 64 | 3317794877 |
| Tests.Rotation["RotationGuards.spec"] (RTA) | 256 | 1752258240 |
| Tests.Rotation.Integration["RotationLive.spec"] (RTA) | 423 | 3031827698 |
| Tests.Rotation["RotationMachine.spec"] (M) | 1127 | 2978012229 |
| Tests.Rotation.Support.RotationFakes (RTA) | 478 | 2711561953 |
| Tests.Modes.Duel["DuelRules.spec"] (M) | 234 | 2176594772 |
| Tests.Modes.Duel["DuelMatchFlow.spec"] (M) | 67 | 34151917 |
| Tests.Modes.Duel.Integration["DuelLive.spec"] (RTA) | 106 | 1869433235 |
| Tests.Damage["NoClientDamage.spec"] (M) | 125 | 2262175750 |
| Tests.QA.Integration["RemoteFuzz.spec"] (10-15) | 628 | 4157290905 |
| Tests.Core["Contracts.spec"] (M) | 160 | 257739989 |
| Tests.UIKit["Contracts.spec"] (LHN code) | 345 | 661775801 |
| Tests.UIKit["UiScreens.spec"] (LHN code) | 359 | 3723211850 |
| Tests.UIKit["OpenWipe.spec"] (LHN code) | 287 | 2162886825 |
| Tests.Lobby["LobbyHudNew.spec"] (LHN code) | 558 | 2556438346 |
| Tests.Lobby["LobbyFlow.spec"] (LHN code) | 332 | 2445354844 |
| Tests.Lobby["LobbyLayout.spec"] (LHN pull) | 270 | 4257385500 |
| Tests.Lobby["LateScreens.spec"] (LHN pull) | 413 | 2482474122 |
| Tests.Lobby["GamemodesScreen.spec"] (GMD) | 499 | 3144301207 |
| Tests.Loading["LoadingGate.spec"] (M) | 146 | 3852873646 |
| Tests.Loading["LoadingV2.spec"] (M) | 371 | 4143005575 |
| Tests.Loading["LoadingProgress.spec"] (M) | 390 | 2264747130 |
| Tests.Match["MatchMachine.spec"] (RTA) | 714 | 2002377877 |

## Unverified

- **Everything after each copy's date.** The server queue / matchmaking scripts are 10-13 copies; no later build in
  `reference/` names them, but Studio was not read. Re-pull before the build.
- **Map attributes**: Tidewater's `SupportedModes` (builder says `"*"`) and `MaxPlayers 8` were not re-read on the live model
  (the Blender-built Tidewater may differ); TestingMap's `SupportedModes` is unknown.
- **`DataModel.PrivateServerId` on the client**: the docs mark it "Not Replicated"; not tested. The plan does not rely on it.
- **Duel with today's UI**: no playtest since wave H; how the death screen / Equip frame behave inside a round without
  respawns was not traced.
- **The old menus' toasts** in settings-only mode were traced in code, not seen.
- **ReserveServerAsync's second return value** (the private server id) is stated from memory of the API; the reference page
  only says "a tuple". Confirm when building (the deprecated `ReserveServer` returns `(accessCode, privateServerId)`).
