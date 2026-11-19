# mm-srv — server half of the matchmaking build (2026-10-20)

Session: "Matchmaking build: server" (mm-srv). Spec: `../CONTRACT.md`, `../../PLAN.md` §2-§3 + §11, `../../code_map/BACKEND.md`
§A-D, §F (server), §G, §H (server rows), §I-J. Studio: WIP, studio_id `a46a9051-c218-4187-8343-e9b3055f4398` (changed from
`35f21548-…` after a Studio restart at 21:14 UTC).

Folders: `before/` = exact live sources pulled 2026-10-20 ~21:20 UTC before any edit (checksums below all equal the code
map's §16 copies except `Shared.Types.Net`, which changed after 10-13); `after/` = the sources as pushed; `tools/` = the
pull / push snippets; `pull/` = scratch pulls. Checksum = `(h*31 + byte) mod 2^32` over the exact bytes.

## Before (live, pulled)

| Script | Bytes | Checksum |
|---|---|---|
| Shared.Types.Keys | 17568 | 2248711081 |
| Shared.Types.Net | 19893 | 2632173480 |
| Shared.Config.QueueConfig | 13257 | 3600019493 |
| Shared.Modes.ModeCatalog | 4684 | 2656326189 |
| QueueService | 8408 | 2495293819 |
| QueueService.LocalQueuePool | 3536 | 2825896565 |
| QueueService.MemoryStoreQueuePool | 9883 | 1129709794 |
| QueueService.QueueCore | 19281 | 3863182439 |
| QueueService.QueueTypes | 2508 | 2378368177 |
| MatchmakingService | 27592 | 3554523592 |
| MatchmakingService.Catalog | 10387 | 2335930540 |
| MatchmakingService.Launcher | 5886 | 2984992179 |
| MatchmakingService.MatchFormer | 6908 | 2616793727 |
| MatchmakingService.MatchPlaceReceiver | 4546 | 935610135 |
| MatchmakingService.MatchPort | 4638 | 2718360153 |
| MatchmakingService.MatchReconnect | 2886 | 3719150841 |
| MatchmakingService.SettingsRules | 11242 | 1589716390 |
| MatchmakingService.TeleportAdapter | 6140 | 395294548 |
| PartyService.SocialKit.Deployment | 1992 | 3249622665 |
| PartyService.SocialKit.MockMemoryStore | 8505 | 3842148352 |
| RotationService | 38769 | 2557139339 |
| LobbyPlateService | 9317 | 3351125344 |
| DataService | 16313 | 1148923537 |
| DataService.DataConfig | 5415 | 812020369 |
| DataService.ProfileManager | 33170 | 3658748167 |
| MatchService | 25192 | 3801256076 |
| Server.Bootstrap | 6209 | 3527218808 |
| Server.Modes.DuelMode | 17150 | 2698596135 |

## Changes

### 1. Keys (done 21:25 UTC)

- `Keys.MatchmakingAttributes = { ServerRole, MatchQueueId, MatchTeamSize, MatchSize, MatchBots, MatchRosterExpected,
  MatchRosterReady, MatchTeamId }` (new group after MatchAttributes) and `Keys.UiScreens.MatchmakingScreen`.
- multi_edit (2 exact-string edits). **Shared.Types.Keys 17568 / 2248711081 → 19071 / 229143883** (`after/Keys.lua`).
- Spec: Core/Contracts 10 passed / 0 failed. Lead + mm-banner / mm-gm / mm-tp / mm-maps told.

### 2. Playlists + modes (done ~21:55 UTC)

- **QueueConfig** (checksum-guarded whole push, `tools/push_s2a.lua`): Playlist type + `Solo`, `MaxHumans`, `JoinInProgress`;
  `COMPETITIVE_FILL = "Bots"` (one switch: "Bots" now = `{After 0, fraction 0}` + BotFill; "BotsAfter" = plan D4's 20 s;
  "HumansOnly" = BotFill false) mirrored as `Matchmaking.CompetitiveFill`; `duelPlaylist` → Duels1v1-4v4 (party = team
  size, `MapPool = {StarterNvN}`, Order 6-9); arcade (`MaxHumans = 4`, `JoinInProgress = true`, start at once; fallback
  `ARCADE_JOIN_IN_PROGRESS = false` = gather `ArcadeGather` 5 s or 4 humans) on QuickCaptureTheFlag / QuickTeamDeathmatch /
  QuickFreeForAll; `DevSolo` (Studio, `Solo = true`, Order 96); `Deployment.Places = "Same"` (Mode still SinglePlace);
  `Matchmaking` + TeleportDelay 3.0, TeleportHold 30, TeleportRetries 3, SoloCooldown 10, ReturnDelay 1, LeaseRetry 5,
  EntryRefresh 20, OpenMatch{Ttl 30, Refresh 5, MinTimeLeft 60, AdmitTtl 45}, ArcadeGather, **MatchRecordTtl 1800 → 300**;
  `Custom.ModeLimits.Duel = {2, 4, 8}`. **13257 / 3600019493 → 19716 / 2581446991.**
- **DuelMode** (multi_edit): `RULES.MaxPlayers = 8`, header + fallback Description "1v1 to 4v4". **17150 / 2698596135 →
  17247 / 1926994628.**
- **ModeCatalog** (multi_edit): Duel Description, `PlayersLabel = "1v1 – 4v4"`. **4684 / 2656326189 → 4730 / 3232134931.**
- **MatchFormer** (multi_edit): `HumanCap(playlist)` (MaxHumans, else MaxPlayers) caps Form's humans + RequiredHumans;
  `Forms` false for `Solo`; **BuildSettings carries `TeamSize` (F1)**. **6908 / 2616793727 → 7949 / 1775319448.**
- **SettingsRules** (multi_edit): ToStorable / FromStorable carry `TeamSize` (integer 1-8) and `NoRewards`. **11242 /
  1589716390 → 11752 / 3506298369.**
- **MatchmakingService** (multi_edit): `pickMap` falls back to the quick-play maps when none of a MapPool's maps is in the
  place (the starter maps before mm-maps builds them). **27592 / 3554523592 → 27789 / 1611243531.**
- **QueueTypes** (multi_edit): `QueueEntry.Solo`. **2508 / 2378368177 → 2689 / 1599695974.**
- **QueueCore** (multi_edit): Solo searches never published / unpublished; `Cooldown` = one solo search per player per
  `SoloCooldown`; deps `SoloCooldown`. **19281 / 3863182439 → 20219 / 3985264066.**
- Specs (push `tools/push_s2_specs.lua`): `Modes/Duel/DuelRules` (four playlists, MaxPlayers 8, a 4v4 round) 9481 /
  2176594772 → 10265 / 2589284776; `Social/MatchFormer` (generic cases on spec-built playlists; live Duels start at once;
  arcade cap; party of 4; gather fallback; TeamSize → FillPlan capacity 2·n) 9469 / 4270403476 → 14681 / 3956216207;
  `Social/SettingsRules` (+TeamSize / NoRewards round trip) 8822 / 1864342591 → 9715 / 781239959; `Social/Structure`
  (+Duels3v3/4v4, the CONTRACT playlist table, Solo rules, timings) 7499 / 2860733577 → 9684 / 635511367; NEW
  `Social/Solo` 6550 / 1147179302 (never published, no unpublish, cooldown, party refused, never formed).
- Runs: **Social 198 / 0 / 6 skipped, Modes/Duel 15 / 0 / 1, Menus/PlaylistQueue 11 / 0.**

### 3. Phase 2 on, same place (done ~22:40 UTC; the app restart at ~21:55 hit mid-step — every script was re-checked
by checksum before continuing: the five multi_edits had landed, the three whole pushes had not, and were pushed then)

- **PartyService.SocialKit.Deployment** (whole, guarded): `Places "Same"` → `GetMatchPlaceId()` / `GetLobbyPlaceId()` =
  this place (Studio mocks: PlaceId 0 → stand-in 1); `Role()` = "Match" only for a reserved server of the match place
  with **no owner** (`PrivateServerOwnerId == 0`; VIP servers stay lobbies), else "Lobby"; `IsMatchServer()` = Role;
  Studio-only `SetRoleOverride(role?)` (the Studio trip) and `_setGameForSpecs(values?)`. **1992 / 3249622665 → 5464 /
  351702083.**
- **Server.Bootstrap** (multi_edit): `ReplicatedStorage.ServerRole = Deployment.Role()` (pcall, else "Lobby") right
  after ServerBootState, before `Net.Server.Init()`. **6209 / 3527218808 → 6856 / 3522959849.**
- **RotationService** (multi_edit): `rotationAtBoot() = RotationConfig.Enabled and not Deployment.IsMatchServer()` at
  Init (`enablingAtBoot`) and both Start reads. **38769 / 2557139339 → 39356 / 2919432417.**
- **LobbyPlateService** (multi_edit): Start returns on a match server. **9317 / 3351125344 → 9681 / 3361127007.**
- **MatchPort** (multi_edit): feature-detected `OnPhaseChanged`, `OnParticipantLeft`, `AddParticipant`, `IsInMatch`,
  `GetTimeRemaining`. **4638 / 2718360153 → 8004 / 3039280743.**
- **Launcher** (multi_edit): request `Kind` + "Solo", `QueueId`, `Seats`; the record stores `QueueId` / `Seats`; Solo
  sourced "Queue". **5886 / 2984992179 → 6568 / 3610204393.**
- **MatchPlaceReceiver** (whole rewrite, guarded): record deleted right after a good read (F3); presence = arrived +
  `IsReady` (save loaded); ReplicatedStorage `MatchQueueId`, `MatchTeamSize`, `MatchSize`, `MatchRosterExpected`,
  `MatchRosterReady` (live while waiting), `MatchBots` (at the start); Player `MatchTeamId`; failures (RecordUnavailable,
  NoMatchRecord, NobodyArrived, StartFailed) send everyone present — and anyone arriving later — back
  (`{ Kind = "Return", FromMatchId, Reason }`); strangers → "NotInMatch" unless `Admit` (arcade hook); QUIT →
  "Quit"; trip back at `Resetting` + `ReturnDelay` (F2), an abort (idle without Resetting) → "Aborted";
  `HandleMatchEnded` only forgets the reconnect records; `SendToLobby` / `Admit` / `OnStarted` / `Delay` /
  `SetAttribute` hooks; attribute writes only while the game runs (no Edit-mode pollution from specs); `GetState`,
  `IsMember`, `AddMember`, `ReturnAll`. **4546 / 935610135 → 17211 / 725186884.**
- **MatchmakingService** (whole, guarded): match servers run only `startReceiver` (no formation tick, no ticket polls);
  `profileLoaded` (lazy DataService:IsLoaded); handlers spawned (never yield inside MatchService's signals);
  availability refuses `"MatchServer"` first; launcher `MatchPlaceId = Deployment.GetMatchPlaceId()`; launch request
  carries `QueueId` / `Seats`; `:GetMatchReceiver()`. **27789 / 1611243531 → 30674 / 2494162282.**
- **QueueConfig**: **`Deployment.Mode = "LobbyAndMatch"`** (rollback "SinglePlace"). **19716 / 2581446991 → 19817 /
  3345694421.**
- Specs: `Social/Teleport` (receiver cases rewritten: trip at Resetting, record deleted, IsReady + roster attributes,
  stranger / Admit, Quit / abort / late arrival, start failure) 13697 / 3687737955 → 20481 / 924669151;
  `Social/SocialKit` (phase 2 deployment) 10163 / 214425418 → 10512 / 37381023; `Social/Structure` (Mode
  LobbyAndMatch) 9684 / 635511367 → 9785 / 2733306791; NEW `Social/ServerRole` 4195 / 1060750174 (public / reserved /
  VIP / unpublished / override / Bootstrap order); NEW `Rotation/MatchServerBoot` 3275 / 886669098.
- Runs: **Social 210 / 0 / 6, Rotation 115 / 0 / 4, Core/Contracts 10 / 0, Modes/Duel 15 / 0 / 1,
  Rotation/MatchServerBoot 3 / 0.**
- Note: in phase 2 every queue join is still refused "RotationRunning" until step 4; the lease polling is still
  today's (every playlist, every second) until step 5 — **do not publish before step 5**.

### 4. Lobby queueing during the rotation (done ~22:55 UTC)

- NEW **MatchmakingService.QueueRules** (pure): `availability(playlist, ctx)` — "MatchServer" first; phase 1 refuses
  everything while the rotation runs ("RotationRunning", Chat 44); **ranked never on a phase 2 lobby (F8)**
  ("RotationRunning" while it runs, else "PlaylistUnavailable"); StudioOnly; "MatchmakingUnavailable"; then the
  catalog. `eligibility(member)` — "InCustomLobby", "InMatch", **"InRound"** (deployed while the rotation runs; the
  rotation off marks everyone Deployed, so it only counts while it runs). 3322 / 940976036.
- **MatchmakingService** (whole, guarded): eligibility + availability through QueueRules; a deploy cancels a running
  search (`Player.Deployed` → true → `QueueService:Leave(player, "Deployed")`; no new service dependency, the
  Structure spec's Dependencies list unchanged). **30674 / 2494162282 → 31152 / 1000816032.**
- **QueueService** (whole, guarded): `:Leave(player, reason?)` passes the reason to QueueCore. **8408 / 2495293819 →
  8589 / 3660911656.**
- Specs: NEW `Social/QueueRules` 5073 / 2278393735; `Rotation/MatchServerBoot` (matchmaking case on QueueRules) 3275 /
  886669098 → 3493 / 3840602710; `Rotation/Integration/RotationLive` (a deployed player's join → "InRound" in phase 2;
  live-only, **not run here** — needs the lead's DevBridge RunTests in a playtest) 18752 / 3031827698 → 19154 /
  1609123237.
- Runs: **Social 217 / 0 / 6, Rotation 118 / 0 / 4, Menus/QueueReasons 9 / 0, Security/QueueRace 1 / 0.**

### 5. Teleports (done ~23:40 UTC)

- NEW **MatchmakingService.TeleportWatch** (pure, specced): `Send` (ToMatch / ToLobby; registers each player);
  `HandleInitFailed` (wired to `TeleportService.TeleportInitFailed`): Flooded → retry after 5 s, Failure → 1 s,
  IsTeleporting ignored, other results final; ≤ `TeleportRetries` (3) retries and only within the seat's deadline
  (RosterWait 20 s, or OpenMatchAdmitTtl for a late join); `OnRetry` → QueueStatus Joining + "TeleportRetry";
  final → `OnGiveUp` → **requeue with the original EnqueuedAt + "TeleportFailed"** (or ClearFound when refused);
  ToLobby retries every 5 s and kicks ("Please rejoin") after 60 s; `Forget` at PlayerRemoving. 11339 / 1961897988.
- **TeleportAdapter**: `ReserveServerAsync` (the deprecated ReserveServer only as the fallback). **6140 / 395294548 →
  7184 / 860749836.**
- **QueueTypes**: MatchTicket + `TeamSize?`, `Late?`; QueuePool + `ReleaseLease`, `PostTicket(…, jobId?)`,
  `TakeTickets(jobId)`, `Refresh(entries)`. **2689 / 1599695974 → 3820 / 159992462.**
- **MemoryStoreQueuePool** (D4 / C7 / C8): tickets keyed `"<JobId>|<UserId>"`, `TakeTickets` = one ranged
  GetRangeAsync (+ one remove per ticket found); `ReleaseLease` (only our own lease, expires it now); `Refresh`
  (UpdateAsync keeps a claim, never re-creates a gone entry, returns the missing ids); parseTicket keeps TeamSize /
  Late. **9883 / 1129709794 → 13305 / 1428289800.**
- **LocalQueuePool**: the same interface (no-op lease release, all tickets, refresh = missing check). **3536 /
  2825896565 → 4221 / 322243326.**
- **MockMemoryStore**: GetRangeAsync honours exclusive `{ key?, sortKey? }` bounds. **8505 / 3842148352 → 9546 /
  1433585821.**
- **QueueCore**: `MarkFound` → always "Found" (hold `info.Hold`, default FoundHold) + keeps EnqueuedAt; NEW
  `SetJoining(userIds, hold, reason?)`, `GetFound`, `ClearFound`; `Join(…, { EnqueuedAt?, Reason? })` (the requeue).
  **20219 / 3985264066 → 22461 / 2075977571.**
- **QueueService**: `SetJoining`, `Requeue`, `GetFound`, `ClearFound`. **8589 / 3660911656 → 9659 / 1635677037.**
- **QueueConfig**: `Queue.EntryTtl 1200 → 60` (C7). **19817 / 3345694421 → 19972 / 1375961462.**
- **Shared.Types.Net** (multi_edit): MatchFound + `QueueId?`, `TeamSize?`, `JoinInProgress?`; NEW types
  `MatchTeleportData`, `ReturnTeleportData`; QueueStatus comment lists the sequence + new reasons. **19893 /
  2632173480 → 21296 / 1429948813.**
- **MatchmakingService** (whole, guarded): lease gating (`holdsLease`: only with a local search or while held;
  non-holders every LeaseRetry 5 s; holder renews every LeaseDuration/2; `releaseIfIdle`); tickets posted per entry with
  its SourceJobId + TeamSize; `pollTickets` = one `TakeTickets` per poll and only while someone here searches; per
  group `sendGroup`: MarkFound (Found, held TeleportDelay+TeleportHold) → MatchFound {MatchId, ModeId, MapId,
  Teleporting, QueueId, TeamSize, JoinInProgress?} → RememberAsync spawned → **TeleportDelay 3.0 s** → SetJoining
  (Joining, TeleportHold 30) → `TeleportWatch:Send` with TeleportData `{ Kind = "Match", MatchId, QueueId, ModeId, MapId,
  TeamSize, SentAt, Late? }`; `giveUpTeleport` (requeue + forget the reconnect record); `refreshEntries` every
  EntryRefresh 20 s (re-publish after two misses); **solo pass** (`launchSolo`: one entry, Launcher Kind "Solo", then
  the same sendGroup; refusals leave the search with the launcher's reason); the receiver's trip back through the watch
  (ToLobby); reconnect teleports carry `{ Kind = "Match", Reconnect, Late, SentAt }`. **31152 / 1000816032 → 43292 /
  1803081839.**
- **DataConfig** + **ProfileManager** (DC1): `LockRetryFast = 1`, `LockRetryFastFor = 10` — a held lock is retried
  every 1 s for the first 10 s of waiting, then every 5 s (steal still at 30 s). **5415 / 812020369 → 5888 /
  3982673935; 33170 / 3658748167 → 33404 / 3007234181.**
- Specs: `Social/MemoryStore` (+ bounds, job-keyed batched tickets with call counts, lease release, refresh) 14761 /
  1061650886 → 18924 / 1515525849; `Social/QueueCore` (Found → SetJoining → Joining → Idle; requeue keeps the start +
  reason; ClearFound) 16670 / 724719140 → 18662 / 3129134085; `Social/Teleport` (end-to-end with job-keyed tickets +
  TakeTickets) 20481 / 924669151 → 20819 / 355256965; `Social/Solo` (+ launched alone: one human + a bot seat, record
  names the playlist, seats 2, Source Queue) 6550 / 1147179302 → 8762 / 3546574147; `Data/SessionLock` (older cases opt
  out with LockRetryFastFor 0; + the fast window {1,1,1,5,5}) 11182 / 2673880735 → 12326 / 2197632050; NEW
  `Social/TeleportWatch` 9782 / 3612876232.
- Runs: **Social 233 / 0 / 6, Data 436 / 0 / 2, Rotation 118 / 0 / 4, Menus/QueueReasons 9 / 0,
  Security/QueueRace 1 / 0, Core/Contracts 10 / 0.**

### 6. Arcade join-in-progress (done ~00:15 UTC) — **shipped with `JoinInProgress = true`**

- NEW **MatchmakingService.OpenMatches**: registry map `Inkwave_OpenMatches_<QueueId>` keyed by the reserved server's
  PrivateServerId → `{ MatchId, QueueId, PrivateServerId, PlaceId, AccessCode (server-side only), ModeId, MapId,
  TeamSize?, MaxHumans, Humans, Admitted = { [UserId] = at }, Open, EndsAt?, UpdatedAt }`; `parse`, `freeSeats`
  (MaxHumans − humans − admitted still on their way within OpenMatchAdmitTtl 45 s), `pick` (the most humans with room;
  ties → ends later), `placeLate` (lease holder: claim the search, then the seats atomically — full / closed refuses
  → release and try the next — remove the search, post **Late** tickets on each player's own lobby server, TeamId 0);
  registry `Publish` / `List` / `Claim` / `Keep` (merges: prunes arrived + stale admitted, Open only with room) /
  `IsAdmitted` / `Close`. 13394 / 2207414158.
- **MatchmakingService** (whole, guarded): Init creates the registry (phase 2); `launchPlan` publishes a new arcade
  match at once (open while < 4 humans; TTL RosterWait + OpenMatchTtl until its server keeps it); `formationPass` runs
  `placeLate` before forming a drop-in playlist (open servers fill first, then a new server starts with bots); the match
  server's receiver gets `Admit` = `admitLate` (a stranger stays only with a claimed seat) + `ensureInMatch` (waits for
  the combatant; if MatchService did not admit it — BotService normally frees a bot seat first — removes a match bot of
  the fullest team and calls AddParticipant; sets the Player's MatchTeamId to its team) and `OnStarted` =
  `keepOpenMatch` (every OpenMatchRefresh 5 s: humans here, Open while live and > OpenMatchMinTimeLeft 60 s left;
  Close when the match is over). Late tickets → MatchFound `JoinInProgress = true` and TeleportData `Late = true`.
  **43292 / 1803081839 → 50904 / 1801950857.**
- NEW spec `Social/OpenMatches` 9974 / 1597260330 (rules, parse, free seats, pick, publish / claim / full / closed,
  Keep pruning + closing + no re-create, late placement across two lobby pools with Late tickets, nothing open).
- Runs: **Social 241 / 0 / 6, Rotation/MatchServerBoot 3 / 0.**
- Unverified (needs a published test): a late joiner's real arrival into a running bot-filled match (BotService's
  seat hand-over or the AddParticipant safety net), the registry under live MemoryStore latency.

### 7. Studio trip, server half (done ~00:40 UTC)

- NEW **MatchmakingService.StudioTrip** (Studio only; wraps the mock adapter in place): a teleport with TeleportData
  Kind "Match" → Notify `{ Kind = "MatchTrip", Data = { Phase = "Arrive", Hint } }` → SetRole "Match"
  (Deployment.SetRoleOverride + ReplicatedStorage ServerRole) → `RotationService:SuspendForTests()` (spawned) → the
  receiver on the reservation's PrivateServerId (mock store) starts the match here; later groups of the same match
  arrive into it; another match while one runs → refused "StudioTripBusy" (TeleportWatch retries / requeues); the
  receiver's ReturnAll (MatchEnded / Aborted / NoMatchRecord / RecordUnavailable / NobodyArrived / StartFailed) →
  StopReceiver → SetRole "Lobby" → Notify `{ Phase = "Return", Hint }` → the rotation resumes; a single player's
  return (NotInMatch / Quit) is only logged; `GetState`, `Arrive`, `Return`. 8177 / 539391958.
- **MatchmakingService**: wraps the mock in Studio before building the watch; `setRole`, `stopReceiver` (clears the
  Match* roster attributes and every Player's MatchTeamId); a finished receiver's handlers go quiet (`current()`
  guards; the arcade keeper stops with its receiver); **Studio DevBridge** (BindableFunction child "DevBridge"):
  `State` (mode, role, searches, leases, pending teleports, trip, receiver, mock), `Queue {UserId?, QueueId}`, `Form`,
  `Skip {Seconds?, UserId?}` (moves searches' start back, shared queue too), `Arrive {Hint?}`, `Return {Reason?}`,
  `FailTeleport {Reason?}`, `FailReserve {Reason?}`. **50904 / 1801950857 → 58835 / 4212189875.**
- `QueueConfig.Deployment.Mode = "LobbyAndMatch"` is what Studio boots with (since step 3).
- NEW spec `Social/StudioTrip` 6622 / 2499544502 (start order, same-match arrivals, busy, the end order, every
  trip-ending reason, failing mock / non-match / manual return).

### 8. Specs that pinned old behaviour (done ~00:50 UTC)

- `Menus/QueueReasons`: + MATCHMAKING_REASONS (RotationRunning, InRound, Deployed, MatchServer, Cooldown,
  TeleportRetry, TeleportFailed, Full, ReserveFailed, RecordFailed, NoMatchPlace) checked against the banner's
  `MatchmakingModel.knownReasons()` (mm-banner's model; skipped if absent). 10599 / 1937387046 → 11904 / 1821956815.
- `Social/Integration/SocialFlow` (live-only): the in-server queue / custom-lobby cases run only in phase 1
  (SinglePlace); NEW "[phase 2]" case: DevDummy → reserved mock server + record → Found → (TeleportDelay) Joining → the
  Studio trip starts the recorded match on the fake MatchService (TeamSize 1, TeamAssignments) with ServerRole
  "Match" → DevBridge Return → "Lobby". 13005 / 2614170430 → 15714 / 844831630. **Not run here (needs the lead's
  DevBridge RunTests in a playtest).**
- Final filtered runs (Edit, 00:50 UTC): **Social 246 / 0 / 7, Rotation 118 / 0 / 4, Modes/Duel 15 / 0 / 1, Menus 170 /
  0 / 2, Security 83 / 0 / 3, Data 436 / 0 / 2, Core/Contracts 10 / 0, Damage/NoClientDamage 3 / 0,
  QA/Integration/RemoteFuzz 0 / 0 / 1 (live-only).** No new c2s remote (RemoteFuzz / NoClientDamage unchanged).

## Final live checksums (Studio a46a9051…, 04:10 UTC, after §9-§11 below)

| Script | Bytes | Checksum | Was |
|---|---|---|---|
| Shared.Types.Keys | 19071 | 229143883 | 17568 / 2248711081 |
| Shared.Types.Net | 21296 | 1429948813 | 19893 / 2632173480 |
| Shared.Config.QueueConfig | 20491 | 1455756497 | 13257 / 3600019493 |
| Shared.Modes.ModeCatalog | 4730 | 3232134931 | 4684 / 2656326189 |
| Server.Modes.DuelMode | 17247 | 1926994628 | 17150 / 2698596135 |
| Server.Bootstrap | 6856 | 3522959849 | 6209 / 3527218808 |
| QueueService | 9659 | 1635677037 | 8408 / 2495293819 |
| QueueService.QueueCore | 22461 | 2075977571 | 19281 / 3863182439 |
| QueueService.QueueTypes | 3820 | 159992462 | 2508 / 2378368177 |
| QueueService.MemoryStoreQueuePool | 13305 | 1428289800 | 9883 / 1129709794 |
| QueueService.LocalQueuePool | 4221 | 322243326 | 3536 / 2825896565 |
| MatchmakingService | 60588 | 3962106121 | 27592 / 3554523592 |
| MatchmakingService.MatchFormer | 7949 | 1775319448 | 6908 / 2616793727 |
| MatchmakingService.Launcher | 6568 | 3610204393 | 5886 / 2984992179 |
| MatchmakingService.TeleportAdapter | 7184 | 860749836 | 6140 / 395294548 |
| MatchmakingService.MatchPlaceReceiver | 18503 | 1571158564 | 4546 / 935610135 |
| MatchmakingService.SettingsRules | 11752 | 3506298369 | 11242 / 1589716390 |
| MatchmakingService.MatchPort | 8566 | 2644864911 | 4638 / 2718360153 |
| MatchmakingService.QueueRules (NEW) | 3322 | 940976036 | — |
| MatchmakingService.TeleportWatch (NEW) | 11339 | 1961897988 | — |
| MatchmakingService.OpenMatches (NEW) | 13394 | 2207414158 | — |
| MatchmakingService.StudioTrip (NEW) | 12209 | 1254723291 | — |
| PartyService.SocialKit.Deployment | 5464 | 351702083 | 1992 / 3249622665 |
| PartyService.SocialKit.MockMemoryStore | 9546 | 1433585821 | 8505 / 3842148352 |
| RotationService | 39356 | 2919432417 | 38769 / 2557139339 |
| LobbyPlateService | 9681 | 3361127007 | 9317 / 3351125344 |
| DataService.DataConfig | 5888 | 3982673935 | 5415 / 812020369 |
| DataService.ProfileManager | 33404 | 3007234181 | 33170 / 3658748167 |

Specs: Social/{Structure 9785 / 2733306791, MatchFormer 14681 / 3956216207, SettingsRules 9715 / 781239959, SocialKit
10512 / 37381023, Teleport 22099 / 2430330036, MemoryStore 18924 / 1515525849, QueueCore 18662 / 3129134085, Solo 8762 /
3546574147, ServerRole 4195 / 1060750174, QueueRules 5073 / 2278393735, TeleportWatch 9782 / 3612876232, OpenMatches
9974 / 1597260330, StudioTrip 15180 / 3320224042, Integration/SocialFlow 15845 / 339005759}, Modes/Duel/DuelRules 10265 /
2589284776, Rotation/{MatchServerBoot 3493 / 3840602710, Integration/RotationLive 19154 / 1609123237},
Menus/QueueReasons 11904 / 1821956815, Data/SessionLock 12326 / 2197632050.

## Rollback

`QueueConfig.Deployment.Mode = "SinglePlace"` (one line): phase 1 again — every queue search refused while the rotation
runs, in-server launches, ServerRole always "Lobby", no StudioTrip (only the phase 2 mocks wrap). The other switches:
`COMPETITIVE_FILL` ("BotsAfter" / "HumansOnly"), `ARCADE_JOIN_IN_PROGRESS = false` (5 s gather window, no registry).

## Unverified (only a published, two-server test can prove)

- ReserveServerAsync's return shape (code + private server id; the deprecated call is the fallback), TeleportAsync +
  TeleportInitFailed retries, TeleportData arriving, `PrivateServerOwnerId == 0` on a reserved server (VIP stays lobby).
- The match server's boot: no rotation / plate / formation, the record read + delete, the roster wait with real
  arrivals and save loads (DC1 fast lock retry), the trip back as a group at Resetting + 1 s, QUIT / strangers back.
- MemoryStore budget and latency with the lease gating, batched tickets and the arcade registry (Analytics › Memory
  Stores); a late joiner's arrival into a running bot-filled match (BotService seat hand-over / the AddParticipant
  safety net); reconnect into a running match.
- The Studio trip end to end in a playtest (only its pure parts are specced; the SocialFlow "[phase 2]" case and the
  lead's playtest cover the rest).

### 9. Prematch hold for the opening loadout frame (mm-tp's request, ~01:05 UTC)

mm-tp: the arrival screen reveals at SentAt + ~9.7 s at the earliest and the opening Equip frame locks 0.5 s before
Loading ends, so a match that starts the moment its roster is in reaches Intro first and nobody gets the frame.
Picked (with mm-tp's suggestion): StartMatch as soon as the roster is in, Loading stretched so **Intro begins no sooner
than record.CreatedAt + `Matchmaking.PrematchHold` (21 s ≈ SentAt + 16–18 s)**, Loading capped at `PrematchHoldMax`
(20 s); later than that → MatchService's normal 1 s Loading. Client lock signal: MatchPhase "Loading" + PhaseEndsAt.

- **QueueConfig** (multi_edit): + `PrematchHold = 21`, `PrematchHoldMax = 20`. → **20491 / 1455756497.**
- **MatchPort** (multi_edit): + `SetPhaseDurations(overrides?) -> boolean` (feature-detected). → **8566 / 2644864911.**
- **MatchPlaceReceiver** (multi_edit): options `PrematchHold` / `PrematchHoldMax`; before StartMatch sets
  `{ Loading = min(CreatedAt + hold − now, max) }` when longer than MatchConfig's Loading; `GetState().LoadingHold`.
  → **18503 / 1571158564.**
- **MatchmakingService** (multi_edit): passes the two values; `stopReceiver` (Studio trip end) abandons a still-running
  trip match ("StudioTrip") and clears the phase overrides, so the rotation's rounds are never stretched. → **59375 /
  2882212958.**
- Spec `Social/Teleport` + "stretches Loading … capped" (15 s, cap 20, none when late). → **22099 / 2430330036.**
- Runs: **Social 247 / 0 / 7, Rotation/MatchServerBoot 3 / 0.**

### 10. Studio trip: QUIT goes back to the lobby (lead's request after the user's 03:36 UTC playtest)

Bug: in a Studio trip (QuickTeamDeathmatch, 1 human + 7 bots) QUIT MATCH only logged "would go back to a lobby (Quit);
a Studio player stays": the player stayed benched in the trip match with no way back.

- **StudioTrip** (whole, guarded): a trip player sent back alone (Reason "Quit") leaves the trip like a real match
  server's teleport — the LAST human out ends the whole trip (StopReceiver abandons the trip match: no results, no
  rewards → ServerRole "Lobby" → Notify MatchTrip Return (Hint `{ Kind = "Return", FromMatchId, Reason = "Quit" }`) →
  the rotation resumes); anyone else gets their own Notify Return while the others play on. A trip player leaving the
  server counts the same (NEW `HandlePlayerRemoving`, reason "Left"). A stranger sent back ("NotInMatch") is only
  logged. The teardown is always **deferred** (`Defer`, default task.defer): QUIT fires ParticipantLeft from inside
  MatchService:LeaveMatch, and the trip match must be abandoned after that call; a trip that is ending takes no new
  arrivals ("StudioTripBusy"); a manual Return is deferred too.
- **MatchmakingService** (multi_edit): PlayerRemoving → `studioTrip:HandlePlayerRemoving(player)`.
- The match-over path (Resetting + ReturnDelay → ReturnAll "MatchEnded" → TeleportWatch → the wrapped mock → the trip)
  is now exercised end to end in a spec (it worked before; it had only been covered at the trip's unit level).
- Specs: `Social/StudioTrip` (the old "Quit only logs" expectation replaced; + the only player quits, two players,
  leaving the server, and the real chain receiver → TeleportWatch → wrapped mock → trip for a QUIT and for the match's
  end); `Social/Integration/SocialFlow` [phase 2] waits for the deferred teardown after the DevBridge Return.
- Pushed at 03:49 UTC, right after the user's own playtest (03:44–03:47 UTC) ended (Edit-mode writes are refused in Play;
  the MatchmakingService hook had landed before it). **StudioTrip 8177 / 539391958 → 11385 / 656934993;
  MatchmakingService 59375 / 2882212958 → 59538 / 2137810995; `Social/StudioTrip` spec 6622 / 2499544502 → 13552 /
  2732675297; `Social/Integration/SocialFlow` 15714 / 844831630 → 15845 / 339005759.**
- Runs: **Social 252 / 0 / 7 (live-only skipped), Rotation/MatchServerBoot 3 / 0.**
- Follow-up (lead, 03:5x UTC): the user's 03:44 playtest ran between the two halves of this change (the
  MatchmakingService hook was live, StudioTrip was not) and logged "MatchmakingService:1440: attempt to call missing
  method 'HandlePlayerRemoving'" at PlayerRemoving. The call is now feature-detected and pcall'd (a partial push can
  never break PlayerRemoving again). **MatchmakingService 59538 / 2137810995 → 59834 / 3385564255.** Social 252 / 0 / 7,
  Rotation/MatchServerBoot 3 / 0.

### 11. The trip duel's HUD clock (lead's playtest: a queued Duels1v1 showed 8:40 a few seconds into ROUND 1)

Cause: not the duel's length. The match Duration is the Duel definition's 300 s (playlist Duration nil →
ModeService:ResolveSettings → definition.Duration; MatchEndsAt = PlayStartedAt + 300). The match HUD
(`MatchHud.Screens.GameplayScreen.remaining`) prefers `RotationState.RoundEndsAt` whenever the client's last rotation
state says Phase "Round", and `RotationMachine.Disable` (SuspendForTests, the Studio trip's pause) clears its round
but never broadcasts (its `_broadcast` returns while disabled), so clients kept the paused lobby round's state and the
HUD counted that round's time (checked: stale state → 520 s = 8:40; without the round → the match's 295 s). Only the
Studio trip is affected: a real match server never runs the rotation, so its clients have no rotation state.

- **StudioTrip**: NEW `StudioTrip.pausedRotationState(state, deployed)` — the paused rotation as clients should see it:
  Phase "Round" → "Loading", no RoundEndsAt / Vote, Deployed = the player's real attribute (true; never the paused
  rotation's false, which the HUD and the lobby read). **11385 / 656934993 → 12209 / 1254723291.**
- **MatchmakingService**: the trip's Suspend hook republishes `RotationStateChanged` to every player right after
  `SuspendForTests` (feature-detected helper; the resumed rotation broadcasts its own state again). **59834 /
  3385564255 → 60588 / 3962106121.**
- Spec `Social/StudioTrip` + "the paused rotation's state" (normalisation; the HUD's real `GameplayScreen.remaining`:
  stale 520 → fixed 295). **13552 / 2732675297 → 15180 / 3320224042.**
- Runs: **Social 254 / 0 / 7, Rotation/MatchServerBoot 3 / 0, Hud/HudText 8 / 0.**
