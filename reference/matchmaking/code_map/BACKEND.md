# Matchmaking: the change list (server + client), for the ★ answers in CONTRACT.md

2026-10-20, **mm-code-map**. Every line reference points at the copy named in `MAP.md` §0 (Studio was not connected).
Names used by the lead's PLAN.md are kept: `SpawnAction`, `ServerRole`, C1-C10, B0-B10. Items marked **NEW FINDING** change
or add to the plan (also in `notes/mm-code-map.md`). Nothing here was built.

---

## 0. Before anything (B0)

1. Re-pull every script of `MAP.md` §16 (localhost receiver + `HttpService:PostAsync(url, script.Source)` in Edit, the
   10-19 recipe) and compare the checksums. The queue / matchmaking scripts are 10-13 copies; anything that differs gets a
   fresh read of the touched lines first.
2. Freeze peers: no other session may edit `Shared.Types.Keys`, `ScreenPolicy`, `LobbyController`, `HudNew`,
   `MatchmakingService`, `QueueService` or `RotationService` while this builds.
3. **One owner for `Shared.Types.Keys`**: both the server stream (new attribute names) and the lobby stream (the new screen
   name) need it. Give it to one stream (★ the server stream adds both, from CONTRACT values).

---

## A. Playlists Duels1v1–4v4, Duel up to 4 a side, the `Solo` flag (C1, C2)

### A1. `Shared.Config.QueueConfig` (10-18 copy)

- `Playlist` type (24-45): add `Solo: boolean?, -- one human vs bots: never searched or published; the player's own server
  reserves a match server and teleports them at once`.
- Playlists (171-172 + new): keep `Duels1v1` / `Duels2v2`; add
  ```lua
  Duels3v3 = teamPlaylist("Duels3v3", "Duels 3v3", "Duels", "Duel", 3, 3, 8, DUEL_EXPANSION),
  Duels4v4 = teamPlaylist("Duels4v4", "Duels 4v4", "Duels", "Duel", 4, 4, 9, DUEL_EXPANSION),
  ```
  (`MaxPartySize` 3 / 4 ≤ TeamSize and ≤ `Party.MaxSize` 4 — `Social/Structure.spec` 123-130 requires both.)
- The Studio-only solo example (D5, the "clearly labelled example"):
  ```lua
  DevSolo = { Id = "DevSolo", DisplayName = "Dev: Solo duel vs a bot", Kind = "Duels", Queueable = true, ModeId = "Duel",
      TeamCount = 2, TeamSize = 1, MaxPlayers = 2, MaxPartySize = 1, BotFill = true, BotDifficulty = "Fresh",
      Duration = nil, TimeOfDay = nil, MapPool = nil, SearchExpansion = { { After = 0, MinHumansFraction = 0 } },
      Order = 96, StudioOnly = true, Solo = true },
  ```
- `Custom.ModeLimits.Duel` (333): `{ TeamCount = 2, MaxPerTeam = 4, MaxPlayers = 8 }`.
- `Matchmaking` (293-306), new keys (read server-side; the client may read `TeleportDelay`):
  `TeleportDelay = 3.0` (MATCH FOUND! → `TeleportAsync`; must cover the client's choreography, D3), `TeleportHold = 30`
  (`Joining` lasts until the teleport or its last retry), `LeaseRetry = 5` (non-holders), `EntryRefresh = 20` with
  `Queue.EntryTtl = 60` (C7), `TeleportRetries = 3`, `SoloCooldown = 10` (one solo launch per player per 10 s),
  **`MatchRecordTtl = 300`** (was 1800, see G3), `ReturnDelay = 1` (seconds into Resetting before the trip back).
- `Deployment` (265-271): see B1.

### A2. `Server.Modes.DuelMode` (10-13 = 10-17)

- `RULES.MaxPlayers = 8` (88, comment "4v4"); header lines 3 / 8 and `Description` (257): "Short rounds of 1v1 to 4v4. Win the
  rounds, win the duel."
- `Shared.Modes.ModeCatalog` Duel entry (102-115): `Description` (106) the same text, `PlayersLabel = "1v1 – 4v4"` (109).
- Nothing else in DM depends on 4: round / wipe logic counts per team (`aliveFighters` 135-) and `BuildResults` reads
  `Settings.TeamSize` (460-463).

### A3. **NEW FINDING — queued duels never carry `TeamSize`**

Today `MatchFormer.BuildSettings` (207-223) builds no `TeamSize`, so `MatchMachine._rosterCapacity` (2376-2383) and BotService's
`FillPlan.Capacity(mode, settings.TeamSize, mapMax)` (BotService 1154-1165, FillPlan 50-59) use the mode's `MaxPlayers`: a
queued **Duels1v1 is filled to 2v2** with bots today, and with `MaxPlayers = 8` every duel would become 4v4.

- `MatchmakingService.MatchFormer.BuildSettings` (207-223): add `TeamSize = if plan.TeamCount > 0 then plan.TeamSize else nil,`.
- `MatchmakingService.SettingsRules.ToStorable` (277-301) / `FromStorable` (304-354): carry `TeamSize` (an integer 1-8) and
  `NoRewards` (boolean), or phase 2 match records drop them.
- Spec: `Social/MatchFormer` (settings carry TeamSize), `Social/SettingsRules` (round trip), and a capacity test: a Duels1v1
  plan with one human + `BotFill` → capacity 2.

### A4. `Solo` (C2) — no search, the player's own server launches

- `QueueService.QueueCore.Join` (220-338): after the checks, for `playlist.Solo` keep the entry **local only**: skip the pool
  `Publish` (321-332) and mark it `entry.Solo = true` (QueueTypes `QueueEntry` 15-23 gains `Solo: boolean?`). Parties are
  already refused by `MaxPartySize = 1` (255-257). Add a per-user cooldown (`SoloCooldown`) checked here →
  `"Cooldown"` (reason text "Please wait a moment").
- `MatchmakingService`: a `soloPass(now)` called from `tick()` (451-464) before `formationPass`, **lobby servers only**:
  for every Solo playlist, for each local entry (`QS:GetEntries(id)`, oldest first) that is not launching:
  `MF.Form(playlist, { entry }, now)` (one entry, so two solo players are never put together) → `launchPlan`-like path with
  `Kind = "Solo"` (no pool `Claim` / `Remove`: the entry is local; mark it launching in a table).
- `MatchmakingService.Launcher` (112-166): treat `Kind == "Solo"` like `"Custom"` for the direct teleport of local players
  (154-161), but stamp `Source = "Queue"` in `sourced` (68-77; rewards as any queue match — D-candidate N8).
- Phase 1 / Studio: the in-server launcher refuses while the rotation runs, so in Studio the solo trip goes through the
  simulation (§F).
- The banner reads `SOLO · STARTING...` from the playlist flag (QueueConfig is replicated: the client sees `Solo`).

### A5. Specs for A

`Modes/Duel/DuelRules` 50-72 (MaxPlayers 8; "2 teams of up to 4"; all four Duels playlists `MaxPlayers <= mode.MaxPlayers`),
`Social/Structure` 99-113 (Duels3v3 / 4v4 offered; a Solo playlist has `MaxPartySize == 1` and `BotFill`), `Social/MatchFormer`,
`Social/SettingsRules`, new `Social/Solo.spec` (never published, launched alone, cooldown, parties refused).

---

## B. Phase 2 on reserved servers of the same place (C3, C4)

### B1. `QueueConfig.Deployment` stays frozen config; "this place" is a value, not a number

```lua
Deployment = {
    Mode = "LobbyAndMatch" :: "SinglePlace" | "LobbyAndMatch", -- rollback: "SinglePlace"
    -- (matchmaking 2026-10-xx) "Same": lobby and match servers are servers of THIS place (reserved servers for matches);
    -- "Split": the place ids below. MatchPlaceId / LobbyPlaceId are read only with "Split".
    Places = "Same" :: "Same" | "Split",
    MatchPlaceId = 0,
    LobbyPlaceId = 0,
    UseMocksInStudio = true,
},
```

The ids cannot be written into the config as `game.PlaceId` (the table is frozen at require and shared with the client), so
`Deployment` resolves them.

### B2. `PartyService.SocialKit.Deployment` (59 lines)

- `GetMatchPlaceId()` / `GetLobbyPlaceId()`: `Places == "Same"` → `game.PlaceId` (in Studio with mocks a 0 PlaceId becomes a
  stand-in `1`, so `Launcher.reservedServer.CanLaunch` (118-120) passes in an unpublished copy); `"Split"` → the config ids.
- **`IsMatchServer()` (53-56)**: `IsLobbyAndMatch() and game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 and
  game.PlaceId == GetMatchPlaceId()`. The owner check keeps VIP / private servers lobbies (C3).
- `Role()` → `"Match"` | `"Lobby"` (+ a Studio-only override for specs: `Deployment._setGameForSpecs({PlaceId, PrivateServerId,
  PrivateServerOwnerId})`, so `IsMatchServer` can be specced without a reserved server).
- Call sites: `MatchmakingService.lua` 166 (`MatchPlaceId = Deployment.GetMatchPlaceId()`), 647 (`LobbyPlaceId =
  Deployment.GetLobbyPlaceId()`); `CodeRegistry.newMemoryStore{PlaceId = game.PlaceId}` (500) is already right.

### B3. Tell the clients: the `ServerRole` attribute

- **`Server.Bootstrap`** (137 lines): one line before `Net.Server.Init()` (40), next to `ServerBootState` (35-36):
  `ReplicatedStorage:SetAttribute("ServerRole", Deployment.Role())`. It is boot metadata like `ServerBootState`, and it is in
  place before any remote exists, so every client controller (they boot only after `Net.Client.Init()` has seen the remotes)
  can read it at require time. The header's "no game logic here" note: this is a flag, not logic; the alternative is a tiny
  service with no dependencies (it could race the first client).
- Keys: `Keys.MatchmakingAttributes = { ServerRole = "ServerRole", MatchQueueId = "MatchQueueId", MatchTeamSize =
  "MatchTeamSize", MatchSize = "MatchSize", MatchBots = "MatchBots", MatchRosterExpected = "MatchRosterExpected",
  MatchRosterReady = "MatchRosterReady", MatchTeamId = "MatchTeamId" }` (Core/Contracts 50 checks that each value equals its
  key; `MatchTeamId` is a Player attribute, the rest are on ReplicatedStorage).
- `DataModel.PrivateServerId` / `PrivateServerOwnerId` are "Not Replicated" (docs): the client must not compute the role itself.

### B4. Match servers boot without the rotation, the lobby plate or the queue (C4)

| File | Where | Change |
|---|---|---|
| `RotationService` (10-18) | `Init` 531, `Start` 670-687 | `local rotationOn = RotationConfig.Enabled and not Deployment.IsMatchServer()` (a pure call; `Deployment` is `script.Parent.PartyService.SocialKit.Deployment`, no new service dependency) and use it at 531, 670 and 678. With it false, joiners get `Deployed = true` (RM `HandlePlayerAdded` 1600-1602) and MatchService keeps its default policy (no `Owner`). `RequestDeploy` then answers "Disabled" (RM 1494-1496). |
| `LobbyPlateService` (10-18) | `Start` 246-249 | return when `Deployment.IsMatchServer()` (no plate, no walkers) |
| `MatchmakingService` | `Start` 635-666 | match servers: **no** `spawnLoop(tick)` formation (keep the custom-lobby sweeps only if wanted) and **no** `pollTickets` loop (637, 639 run on every server today); lobby servers: both |
| `MatchmakingService` | availability 581-593 | `Deployment.IsMatchServer()` → `false, "MatchServer"` first (no queue UI there; a crafted request is refused) |
| `MatchmakingService` | `PlayerAdded` 615-629 | already skips the reconnect teleport on match servers |
| `MatchPlaceReceiver` | see B5 | |

### B5. `MatchmakingService.MatchPlaceReceiver` fixes (C4) — **NEW FINDINGS**

1. **Send everyone back after the round-end show, not at its start.** `MatchEnded` fires as Results begins (MatchMachine
   1857-1866); Results lasts 20.35 s (MatchConfig 92). Wire the trip back to `MatchService.PhaseChanged(new == "Resetting")`
   (MM `_enterResetting` 2214-2226) + `Matchmaking.ReturnDelay`, instead of `port:OnMatchEnded` (MMS 655-657). MatchPort
   (139 lines) has no phase hook today: add a feature-detected `OnPhaseChanged(handler)` beside `OnMatchEnded` (106-124). Keep
   `HandleMatchEnded` for `ForgetAsync` (MR 79-85).
2. **Never strand anyone.** On `RecordUnavailable` / `NoMatchRecord` / `NobodyArrived` / a `StartMatch` failure (Run 97-122)
   and after an `AbortMatch` (no MatchEnded, MS 463-471: watch `PhaseChanged` to Waiting / Lobby without a Resetting), teleport
   every present player to `GetLobbyPlaceId()` with `TeleportData = { Returned = true, Reason = "<why>" }`.
3. **Delete the record after reading it** (`RemoveAsync` right after a good `parseRecord`, keep it in memory) and shorten
   `MatchRecordTtl` to 300 s. Today a reserved server that restarts (a reconnecting player's access code starts a fresh
   instance once the old one closed) would find the 30-minute record and start the old match again.
4. **Presence = arrived and profile loaded.** Count a roster member as in when `DataService:IsLoaded(player)` (10-15 copy 339;
   `ProfileLoaded` 80 / 244), passed in as `options.IsReady(player)`; still start at `RosterWait` with bots in the empty seats.
5. **Roster attributes for the arrival screen** (mm-teleport §6 needs): on ReplicatedStorage `MatchQueueId`,
   `MatchTeamSize`, `MatchSize` (TeamSize × TeamCount: the seats), `MatchRosterExpected = #UserIds` (the humans the record
   names), `MatchRosterReady = n` (arrived and loaded), `MatchBots` (seats bots take at the start); on each arriving Player
   `MatchTeamId` from the record's TeamAssignments (the segment's team ink before MatchService assigns teams at Loading).
   "Ready / started" needs no new flag: MatchService already replicates `MatchPhase` / `PhaseEndsAt` (Keys.MatchAttributes
   118-125) — Loading / Intro = started, and `PhaseEndsAt` during Intro is when Playing (round 1) begins.
6. **Strangers go back**: a player not in `record.UserIds` (PlayerAdded) is teleported to the lobby place at once.
7. **QUIT MATCH on a match server** (`MatchService.ParticipantLeft` with `Reason == "Quit"`, MS 112; LeaveMatch benches the
   player until the reset, MS 17-21 / 328-337) → teleport that player back to a lobby at once.

### B6. Client side of the role (details in §E)

- `LobbyController` 198: `local enabled = RotationConfig.Enabled == true and ReplicatedStorage:GetAttribute("ServerRole") ~=
  "Match"` (same local, no new one). With it false LobbyFlow never shows the lobby and leaves input / HUD alone (LF present
  389-422).
- `LoadingController.lobbyReady` (110-115): on the match role → `UiScreens:IsReady()` (the non-rotation path that exists).

---

## C. Lobby servers may queue while the rotation runs (C5, D7)

### C1. `MatchmakingService` availability (581-593), new order

```lua
QueueService:SetPlaylistAvailability(function(playlist: Playlist): (boolean, string?)
    if Deployment.IsMatchServer() then
        return false, "MatchServer"
    end
    local launcherKind = getLauncher().Kind
    -- (Chat 44) phase 1 only: the rotation owns this server's MatchService, and queue matches would run here
    if rotationRuns() and launcherKind == "InServer" then
        return false, "RotationRunning"
    end
    -- (matchmaking) ranked still forms in-server (RankedService 1119-, StartMatch 1054); it would take MatchService
    -- in the rotation's idle gap (StartMatch never checks the policy Owner, MM 822-831)
    if playlist.Ranked == true and launcherKind == "ReservedServer" then
        return false, "PlaylistUnavailable"
    end
    ... -- the existing StudioOnly / MatchmakingUnavailable / Catalog checks (585-592)
end)
```

- **NEW FINDING**: RankedService's `formationPass` only checks `matchServiceIdle()` (202-207), not the rotation. Today it is
  safe because every ranked search is refused "RotationRunning"; relaxing that check must keep ranked refused on lobby servers.
- Custom-lobby actions (547-556) stay refused while the rotation runs (no UI; customs can move to reserved servers later).

### C2. A search and a rotation deploy don't mix

- Eligibility (571-579): add `if player:GetAttribute(Keys.PlayerAttributes.Deployed) == true then return false, "InRound" end`
  (a deployed player has no queue UI; a crafted request must not teleport someone out of a round mid-fight).
- MMS:Init: `RotationService.DeployedChanged:Connect(function(player, deployed) if deployed and QS:IsSearching(player.UserId)
  then QS:Leave(player, "Deployed") end end)` (signal RS 102; add `RotationService` to MMS `Dependencies` 71 — RS does not
  depend on MMS, so no cycle). `QueueService:Leave` (174-177) gains the optional `reason` that `QueueCore.Leave` (341)
  already takes. The client cancels first anyway (Gamemodes TDM Join, §E3).

### C3. Specs for C

`Rotation/RotationGuards` (keep 215-237: the in-server launcher still refuses; add: in phase 2 a playlist is available while
reserved, ranked is not), `Rotation/Integration/RotationLive` 250-258 (a deployed player's join: `"InRound"` in phase 2,
`"RotationRunning"` in phase 1), `Menus/QueueReasons` (the new reasons: `RotationRunning`, `InRound`, `MatchServer`,
`Deployed`, `Cooldown`, `TeleportFailed`, `ReserveFailed`).

---

## D. Teleports (C6)

### D1. `MatchmakingService.TeleportAdapter.real` (57-118)

- `ReserveServer` (79-88): `TeleportService:ReserveServerAsync(placeId)` (the deprecated `ReserveServer` at 81 goes). Keep the
  `(true, accessCode, privateServerId)` contract.
- `teleport()` (61-77): keep the 3 tries on a thrown error, and **register the attempt** so the failure event can retry it.

### D2. **NEW** `MatchmakingService.TeleportWatch` (pure + one live wiring)

- Pending table `userId → { PlaceId, AccessCode?, Data, Attempts, QueueId?, EnqueuedAt?, Kind = "ToMatch" | "ToLobby",
  Since }`.
- Live wiring (MMS:Init, both roles): `TeleportService.TeleportInitFailed:Connect(function(player, result, message, placeId,
  options)`: only players in the table; `Enum.TeleportResult.Flooded` → retry after 5 s (Roblox's guide waits 15 s; 5 s keeps
  the retry inside the 20 s roster wait); `Failure` → after 1 s; others (`Unauthorized`, `GameEnded`, `GameNotFound`, …) →
  final. At most `TeleportRetries`; a "ToMatch" retry only while the match
  server can still take them (`now - Since < RosterWait`).
- Each retry re-publishes `Joining` with `Reason = "TeleportRetry"` (mm-teleport T13: "Teleport failed, retrying..." on the
  teleport screen) and keeps the hold alive.
- Final failure, "ToMatch": re-queue the player with the **original `EnqueuedAt`** (new `QueueService:Requeue(player, queueId,
  enqueuedAt, reason)` → `QueueCore.Join` with an `EnqueuedAt` override) and publish `Searching` with `Reason =
  "TeleportFailed"` (banner: "Couldn't join, searching again"; mm-teleport: the wipe covers again and opens on the lobby with
  the banner at MATCHMAKING...). The match server fills the empty seat with a bot after 20 s.
- Final failure, "ToLobby" (a match server sending players back): keep retrying every 5 s; after 60 s kick with "Please
  rejoin" (a match server must not keep a lone player).
- Clean the entry on PlayerRemoving (the teleport worked).

### D3. `MatchmakingService.pollTickets` (399-449)

- Today the adapter's `(ok, err)` is ignored (447), `MR:RememberAsync` yields once per player before the teleport
  (439-446), and `MarkFound(…, Teleporting = true)` (432) sends `Joining` at once and only for `FoundHold` (3 s), after which
  `Sweep` sends `Idle` (QCore 405-407, 429-438) even if the player is still waiting to be teleported.
- New order per group: `MarkFound` with **`State = "Found"`** (held until the teleport) → `MatchFound` →
  `task.spawn(RememberAsync)` → **wait `TeleportDelay`** → publish **`Joining`** (new `QueueCore:SetJoining(userIds, hold)`,
  hold = `TeleportHold`, 30 s) → `TeleportToReserved` → on `false`, TeleportWatch's failure path. So `Found` = "a match was
  formed" (MATCH FOUND!) and `Joining` = "the server is calling TeleportAsync now" (mm-teleport's cue to make the backdrop
  solid, their §5 step 3).
- **NEW FINDING — the beat must cover the client's choreography.** mm-teleport's timeline puts the teleport screen up (and
  `SetTeleportGui` on it) about 2.7 s after MATCH FOUND (1.2 s MATCH FOUND! + 0.9 s TELEPORTING... + 0.62 s wipe cover). A
  server that teleports 1.2 s after `MatchFound` (PLAN C6) can start the transfer before that. ★ `TeleportDelay = 3.0` (the
  choreography + 0.3 s), a QueueConfig value both sides read; the client also calls `SetTeleportGui` early (search start /
  `MatchFound`, E1) so a fast path never shows Roblox's default screen.
- Teleport data (display hint only; the match server never trusts it): `{ Kind = "Match", MatchId, QueueId, ModeId, MapId,
  TeamSize, SentAt = workspace:GetServerTimeNow() }` (`SentAt` lets the arrival screen count D11's 10 s from the teleport
  start).

### D4. Ticket polling cost (see G1) — batch it

- Key tickets `"<SourceJobId>|<UserId>"` (the matchmaker knows each entry's `SourceJobId`, QT 22) and read a server's tickets
  with one `GetRangeAsync(Ascending, 200, {key = jobId .. "|"}, {key = jobId .. "}"})` per poll, instead of one `GetAsync` per
  searching player (MSP `TakeTicket` 279-292). `MockMemoryStore.GetRangeAsync` (192-222) must then honour the bounds (it
  ignores `_lower` / `_upper` today).
- Later option: MessagingService push to `Inkwave_MM_<JobId>` with a 10 s fallback poll.

---

## E. Client (B3-B6)

### E1. **NEW** `Client.Controllers.MatchmakingController` (+ `MatchmakingModel` pure, + `MatchmakingBanner` binder)

- Loader unit, `Dependencies = { "UiScreens" }` (like GamemodesController); nothing yields in Init / Start.
- Listens to `QueueStatus` and `MatchFound` (`Net.Client.On` allows several listeners: Net 841-868) and `Notify` (for the
  Studio trip, §F).
- Model (copy the pure logic of `Menus.Model.QueueModel` 1-200 rather than require it across controllers): states `Idle |
  Requesting | Searching | AddingBots | Found | Teleporting | Starting (solo) | Cancelled`; mode label from the playlist
  (`Duels1v1` → `1V1`, …, `Solo` → `SOLO`); timer = `serverNow - SearchStartedAt` (m:ss, QM.clock 61-64); **`ADDING BOTS...`**
  once `elapsed >= the playlist's last SearchExpansion stage with MinHumansFraction 0` (QueueConfig is replicated; Duels: 20 s);
  reason texts for every server reason (PlaylistModel 54-95 plus `RotationRunning`, `InRound`, `MatchServer`, `Deployed`,
  `Cooldown`, `TeleportFailed`).
- API for other controllers: `:Join(queueId) -> boolean` (0.6 s client spacing like Menus `JOIN_COOLDOWN`; remote limit 3 /
  1 s), `:Leave() -> boolean`, `:GetState()`, `.StateChanged` (the Gamemodes SEARCHING chip, D17).
- ✖ → `Net.Client.Fire("RequestLeaveQueue", {})` (no new remote).
- **`TeleportService:SetTeleportGui(template)`** when a search starts and again at `MatchFound` (labels filled: `2V2 DUEL ·
  TIDEWATER`): the server teleports only after `TeleportDelay` (3 s), so the GUI is set in time. The screen is the teleport
  stream's (mm-teleport proposes `ReplicatedFirst.LoadingGuiV2` in a "Teleport" mode, cloned into PlayerGui). **It is a still picture during the transfer** (scripts inside don't run; the engine shows
  it while the client is torn down): design the dots / bar to read well frozen.
- **The screen**: ★ its own `StarterGui.UI.MatchmakingScreen` (lead D8), from the Figma banner `1160:242` alone:
  `Keys.UiScreens.MatchmakingScreen` (Keys 238-272), `ScreenPolicy.SCREENS.MatchmakingScreen = { Layer = "Toast", Order = -1,
  Transition = "None", OpenSound = false, CloseSound = false }` → **DisplayOrder 54** (free and unique; over the menus 39-45 and
  the Equip frame 53, under the quest banner 55, the settings panel 57 and the ink transition 70; Toast never takes the cursor).
  No full-screen `Active` frame; `ScreenInsets = DeviceSafeInsets`; its own `Common.fitScreenTopbar` call with the banner as a
  top element. Alternative (inside the lobby template as `Screen.Matchmaking`): no registration, but the exclusive Menu layer
  hides it with every lobby menu, HudNew's `fitScreenTopbar` list (954) and `LobbyLayout.spec` `TOP_ELEMENTS` (42) must name it,
  and the LobbyHudNew template contract changes.

### E2. The old menus would double the banner — **NEW FINDING**

`UIController.Menus` keeps its `QueueStatus` / `MatchFound` listeners in settings-only mode (853-858) and mounts its status
overlay regardless (1551-1555): refused / ended searches would also show an old toast at the top centre (`toast` 220-227 →
`Status.Toast` 181-) and `Found` plays the Start cue (465). Change: `onQueueStatus` (469-475) and `onMatchFound` (477-484)
return at once when `self._settingsOnly`. (`Menus/QueueReasons` and `PlaylistQueue` test the pure models only: unaffected.)

### E3. Gamemodes cards (GMD)

- `GamemodesModel.Cards` (31-40): add `QueueId` per competitive card (`Duel1v1Card = "Duels1v1"`, `Duo2v2Card = "Duels2v2"`,
  `Trio3v3Card = "Duels3v3"`, `Squad4v4Card = "Duels4v4"`); a template attribute `QueueId` overrides it (like `ModeId`, GS 173).
- `GamemodesScreen.activate` (245-273): a third branch before `Soon` — a card with a `QueueId` while the gui attribute
  `Matchmaking ~= false` → `actions.Queue(button, queueId)` (rollback: the attribute false = "Soon!" again).
- `GamemodesController.ACTIONS` (351-361): `Queue = function(card, queueId) MatchmakingController:Join(queueId);
  GamemodesController:Back() end` (Back = no wipe, the 10-13 rule); lazy, pcall-guarded require like `lobbyController()` (150).
- `GamemodesController:Join` (722-735, the TDM card): cancel a running search first (`MatchmakingController:Leave()`), then
  `LobbyController:Spawn({ Direct = true })` (E4).
- The SEARCHING chip on the searched card (D17): binder `SetSearching(queueId?, text)` driven by `MatchmakingController.StateChanged`.

### E4. The SPAWN test switch (D1)

- Attribute on the LobbyScreen gui: **`SpawnAction = "Matchmaking"`** (the test) / `"Deploy"` or absent (today).
- `LobbyController` actions table (2487-2506): add `SpawnAction = function(): string ... end`, reading the gui attribute and
  returning `"Deploy"` when `LobbyController.SpawnDirectAt` was set less than 1 s ago (then clearing it).
- `LobbyController:Spawn(options?)` (2853-2871): `options.Direct` → `LobbyController.SpawnDirectAt = os.clock()` before the
  deferred `UiFx.Activate(spawn)` (2865-2869). A field, not a local (§I).
- **`HudNew` SPAWN `Activated` (919-933)**, first line: `if actions.SpawnAction ~= nil and actions.SpawnAction() ==
  "Matchmaking" then pressButton(...) ; openScreen("Gamemodes", spawnBtn) ; return end`. It must sit **before** the queue
  branch (925-932): otherwise a press between rounds would queue a deploy instead of opening the screen. F / pad X reach the
  same handler (`runAction` → `UiFx.Activate(Spawn)`, LC 2094-2100), so keys and clicks agree. The parked LobyHUD binder (Hud)
  doesn't know the attribute: its rollback keeps today's SPAWN.
- `deploy()` (806-859) is unchanged.

### E5. Arrival (B6)

- **`ReplicatedFirst.LoadingBoot`** (46 lines): before `Start` (31-36):
  `local data = TeleportService:GetLocalPlayerTeleportData()`, `local arriving = TeleportService:GetArrivingTeleportGui()`;
  if `data.Kind == "Match"` (or `data.Returned`): parent `arriving` to PlayerGui as the first cover (else the engine drops it
  once the place loads) and `LoadingScreen.Start({ Template = template, Variant = "Match", Hint = data, Arriving = arriving })`.
- **`ReplicatedFirst.LoadingScreen`** core: a `Variant` option; for `"Match"` the stages become `Join, Boot, Save, Roster,
  Pictures` (`Roster` weight 0.2, timeout `RosterWait + 5`, status "WAITING FOR PLAYERS n/N"); `Lobby` is finished at once;
  the 45 s `Cap` (110) stays. **V2**: no NL studio card in the Match variant; `MinSeconds = max(0, 10 - (serverNow -
  Hint.SentAt))` (D11); texts LOADING / WAITING FOR PLAYERS.
- **`LoadingController`**: reports `Roster` from `MatchRosterReady` / `MatchRosterExpected` (finish when ready ≥ expected or
  when `MatchPhase` leaves Waiting / Lobby); `lobbyReady` per B6.

### E6. The match-server client flow

- No lobby HUD (B6). The match HUD shows from MatchService's phases as in the classic flow.
- **Equip frame at the start (D10 / D12)**: `EquipController` has no trigger for "everyone spawns at Intro" (opens on Respawn
  ≈0.55 s after a death, and on `OpenJoin`, 8-13 / 1238-1269). Add `OpenPrematch()` (the Join look without a SPAWN; locks at
  `MatchPhase == "Intro"`), called by the match-role client when the arrival screen reveals while the phase is Waiting / Lobby /
  Loading. Picks travel on the existing `RequestSaveLoadout` / `RequestEquipLoadout`. `OpenJoin` refuses without a loaded profile
  (`data.Source == "None"`, 1246): the arrival screen's `Save` stage normally covers that.
- The "TIDEWATER · 2V2 DUEL" line: client text from `MatchAttributes.MapId` / `ModeId` + `MatchTeamSize`.
- Return: at `MatchResults` (Results start) set the TeleportGui to its "RETURNING TO LOBBY" look; the server teleports at
  Resetting + `ReturnDelay` (B5.1).

---

## F. The Studio simulation (B7)

TeleportService does not work in Studio playtests; the mocks (`TeleportAdapter.mock` 120-177, `MockMemoryStore.shared`
262-271) already make phase 2 run up to the teleport. What is missing is the trip itself.

- **NEW** `MatchmakingService.StudioTrip` (Studio only, used when `teleport.IsMock`): wraps the mock's `TeleportToReserved` /
  `TeleportToPlace`:
  - **Leave** (`TeleportToReserved`): after the mock records it: `RotationService:SuspendForTests()` (RS 910-, the same pause
    `RunTests` uses: no results, bots leave, classic flow, MatchService idle with its default policy) → `ServerRole = "Match"`
    + the roster attributes → `Notify { Kind = "MatchTrip", Data = { Phase = "Arrive", Hint = <teleport data> } }` to the
    players (Notify is an existing s2c message) → a `MatchPlaceReceiver.new{ Store = MockMemoryStore.shared(), PrivateServerId =
    "mock-server-N" }` and `Run()`: the record is in the mock store under that id, the players are already here, so
    `StartMatch` runs at once with the record's settings.
  - **Return** (`TeleportToPlace` from the receiver at Resetting): `resume()` (rotation back on: everyone held in the lobby,
    `Deployed = false`) → `ServerRole = "Lobby"` → `Notify { Kind = "MatchTrip", Data = { Phase = "Return" } }`.
- Client in Studio: on `MatchTrip Arrive` the MatchmakingController plays what the real client would: the teleport screen, then
  `LoadingScreen.Start({ Variant = "Match", Hint = ... })` through a public start API (the module's DevBridge `Replay` exists
  but is Studio-only plumbing); on `Return` the lobby's full opening (the HUD's `PlayExit` before, so `PlayIntro` plays full).
  `LobbyController.enabled` stays true in the simulation (the role flips after require); the suspended rotation's
  `Deployed = true` hides the lobby, which is what the real match server shows.
- **MatchmakingService DevBridge** (a Studio-only BindableFunction child created in Init, like RotationService's 650-652):
  `"State"`, `"Queue" {UserId?, QueueId}` (as if the client sent it), `"Form"` (`RunFormationPass()` now), `"Skip" {Seconds}`
  (move the oldest local entry's `EnqueuedAt` back: ADDING BOTS without waiting 20 s), `"Arrive"`, `"Return"`, `"FailTeleport"
  {Reason}` (sets the mock's `FailTeleport`), `"FailReserve" {Reason}`.
- Studio needs `Mode = "LobbyAndMatch"` at boot (QS picks its pool in Init, 90).

---

## G. MemoryStore budget, failure cases, security (C7, C8)

### G1. Budget (quota = 1000 + 120 × CCU request units / minute, experience-wide; GetRangeAsync = 1 unit per item)

Per minute, today's code in phase 2 (P = playlists the formation pass leases = every queueable non-ranked public playlist:
7 today, 9 with Duels3v3 / 4v4; S = lobby servers):

| Call | Who | Units / min |
|---|---|---|
| `AcquireLease` (MMS 374, MSP 259-270) | **every lobby server, every playlist, every second** | 60 × P × S |
| `Snapshot` GetRangeAsync (375, MSP 182-206) | each playlist's lease holder | 60 × P × max(1, items) |
| `TakeTicket` GetAsync (+RemoveAsync) (410, MSP 279-292) | every searching player's server, every 2 s | 30 × searching players |
| Publish / Unpublish / Claim / Remove | per search | ≈ 2-3 per search |
| record, tickets, reconnect, receiver read / forget | per match | ≈ 2 + 3 × players |

| Case | Quota | Today (P = 9) | With C8 + D4 (below) |
|---|---|---|---|
| **Live test: 2 accounts in 2 lobby servers, both searching 1v1** (CCU 2) | 1,240 | 1,080 leases + ≥540 snapshots + 60 tickets ≈ **1,680 → throttled** | ≈ 24 leases + 120 snapshots + 60 polls ≈ **200** |
| 100 CCU, 5 lobby servers, 20 searching | 13,000 | ≈ 2,700 + 540 + 600 ≈ 3,840 (30 %) | < 600 |
| 1,000 CCU, 50 lobby servers | 121,000 | 27,000 lease calls on **one map** (`Inkwave_Leases`, one partition, ≈30,000 / min throttle) | a few hundred |

- **NEW FINDING**: at low CCU (exactly the first live test) the per-second, per-playlist, per-server lease polling alone
  exceeds the quota; at ~55 lobby servers it saturates the lease map's partition.
- **C8 (refined)**: lease a playlist only when this server has a local search for it, or already holds it; non-holders retry
  every `LeaseRetry` (5 s); the holder renews at half its lease (every 5 s) while its snapshot is non-empty, and deletes the lease
  key when the playlist is empty and it has no local searcher; formation reads (`Snapshot`) only by the holder, every 1 s.
  Form only the offered playlists (the four Duels; Solo never touches the pool).
- **D4**: ticket reads per server, not per player (30 units / min per lobby server that has a searcher).
- **Memory** (64 KB + 1.2 KB × users; a ~0.35 KB entry, ~0.3 KB ticket, ~0.5-1 KB match record, ~0.15 KB reconnect record):
  fine at small scale; the 30-minute match records are the biggest item (e.g. 100 CCU, ~90 match starts in 30 min ≈ 90 KB of a
  184 KB quota) → `MatchRecordTtl = 300` + delete after read (B5.3).
- Watch it live: Creator Hub › Analytics › Memory Stores (request count by status, throttles).

### G2. Failure cases

| Case | Today | With this plan |
|---|---|---|
| Lease holder dies | its lease expires after 10 s; its claims count as dead after 30 s (MSP 130, 155-160): entries come back with their EnqueuedAt | same; holder handover ≤ 10 s |
| `ReserveServerAsync` fails | `ReserveFailed` → claim released, playlist backs off 5 s (MMS 300-305) | same |
| Record write fails | `RecordFailed` → same (the reserved server is wasted, never used) | same |
| Teleport throws | 3 tries (TA 61-77), then `false`, **ignored** (MMS 447): player Idle with no reason, out of the queue | TeleportWatch: retries, then re-queue with the original time + "TeleportFailed" |
| Teleport fails late (`TeleportInitFailed`) | **not handled**: same silent drop | same as above |
| Player leaves during the teleport | match server waits 20 s, bots fill | same; reconnect record lets them rejoin the match (15 min) |
| A lobby server dies with searchers | entries stay in MemoryStore **20 min** (`EntryTtl` 1200) and can be matched (ghost players → bots after 20 s) | C7: `EntryTtl = 60`, the owner re-writes its entries every 20 s: gone within a minute |
| Ticket never taken (server died) | ticket expires after 120 s; match fills with bots | same |
| Duplicate searches | one per player per server (requeue replaces, QCore 299-304); a player is on one server at a time | same |
| Match server: no record / nobody / start fails / aborted | **players stranded** on an empty reserved server | B5.2: back to a lobby with a reason |
| Reserved server restarted later | the old record (30 min) **starts the old match again** | B5.3: record deleted after the first read |
| Match end | trip back at **Results start** (no round-end show) | B5.1: at Resetting |
| QUIT MATCH on a match server | benched until the reset | B5.7: straight back to a lobby |
| Save lock on arrival | the old server releases at PlayerRemoving (DataService 266-269); the new one retries every 5 s (DataConfig 79) | see N5 in the notes: ★ a 1 s retry for the first 10 s (C9 alternative) |

### G3. Security

- **No new client → server remote** is needed: `RequestJoinQueue {QueueId}` / `RequestLeaveQueue {}` exist with schema
  validators (SocialSchemas 50, 53), rate limits (Remotes 71-72: 3 / 1 s) and RemoteFuzz templates; the Equip frame on a match
  server uses the existing loadout requests; the Studio trip uses the existing `Notify` (s2c). So `QA/Integration/RemoteFuzz`
  and `Damage/NoClientDamage` need no change. Any later c2s remote needs a `TEMPLATES` entry (RemoteFuzz 494) and a name / payload
  free of "Damage", "Health", "Kill", "Eliminat", "Respawn", "Heal" (NoClientDamage 14-16).
- The server decides everything: the playlist (exists, queueable, not StudioOnly outside Studio, Solo from config), party size,
  eligibility (`InCustomLobby`, `InMatch`, `InRound`, `MatchServer`), teams (MatchFormer), map, server.
- Access codes never reach a client (`MatchFound` carries MatchId / ModeId / MapId / Teleporting only; tickets and reconnect
  records are server-side); a match server trusts only `Inkwave_Matches[game.PrivateServerId]`, never TeleportData (MPR 3-10).
- Solo launches reserve a server per request: the `SoloCooldown` guard (A4) plus the remote's rate limit.
- New rejection reasons stay in the "Queue.Rejected" Info class (QCore 75; SecurityConfig 180 = "Lag").

---

## H. Specs to add / update (C10)

| Spec | Add / update |
|---|---|
| `Social/Structure` | Duels3v3 / 4v4 offered; Solo ⇒ `MaxPartySize 1`, `BotFill` |
| `Social/MatchFormer` | settings carry `TeamSize`; one-entry forming for Solo |
| `Social/SettingsRules` | `TeamSize` / `NoRewards` round trip |
| `Social/MemoryStore` | GetRangeAsync key bounds in the mock; ticket batching; lease gating / renew / release |
| `Social/Teleport` | receiver: trip back at Resetting, failures send players back, record deleted, strangers sent back; ReserveServerAsync in the adapter contract |
| NEW `Social/Solo` | never published, launched alone, cooldown, parties refused |
| NEW `Social/TeleportWatch` | Flooded / Failure retries, final failure → requeue with the original `EnqueuedAt` + reason, unknown players ignored |
| NEW `Social/ServerRole` | `IsMatchServer` / `Role()` with injected game values: public, reserved, VIP (owner ≠ 0), Studio; `Places = "Same"` ids |
| NEW `Rotation/MatchServerBoot` | RotationService does not enable on the match role (injected role); LobbyPlateService doesn't build |
| `Rotation/RotationGuards`, `Rotation/Integration/RotationLive` | C3 |
| `Modes/Duel/DuelRules` | `MaxPlayers 8`; texts |
| `Menus/QueueReasons` | the new reasons (or move the reason table into `MatchmakingModel` and spec it there) |
| NEW `Lobby/Matchmaking` (client) | model states / strings / timer / ADDING BOTS; controller: QueueStatus + MatchFound mapping, ✖ → leave, SetTeleportGui through an env fake, the SEARCHING state |
| `Lobby/GamemodesScreen` | 372-388: the four competitive cards queue (others still "Soon!"); TDM Join leaves a search first |
| `Lobby/LobbyHudNew` | `SpawnAction = "Matchmaking"` opens Gamemodes (also between rounds), `Direct` deploys, rollback |
| `UIKit/UiScreens` + `UIKit/Contracts` | 24 screens, unique display orders (54 free) |
| `UIKit/OpenWipe` | `MatchmakingScreen` in the never-wiped list |
| NEW `Loading/LoadingArrival` | the Match variant: stages, Roster hold, the 45 s cap, MinSeconds from `SentAt` |
| `Equip/…` | `OpenPrematch` opens at the reveal, locks at Intro |

Run order: the filtered folders while building, the full suite once at the end (from a `task.spawn`, the summary into an
attribute; the 10-18 / 10-19 recipe), then the live `Social/Integration` and `Rotation/Integration` folders through DevBridge
`RunTests` (the rotation is suspended there).

---

## I. LobbyController stays at 194 / 200 top-level locals

- Recounted from the 10-19 live copy: **194** (bracket-aware count of every top-level `local` / `local function`).
- Changes here add **no** top-level local: line 198 is edited in place; `SpawnAction` lives in the actions table closure
  (2487-2506); `SpawnDirectAt` is a field on `LobbyController` (like `EquipPassed` 813-838); the matchmaking state lives in the
  new MatchmakingController, not in LC.

---

## J. Who edits what (the parallel build) and rollback

| Stream | Files (only these) |
|---|---|
| **server** | QueueConfig, QueueService (+QueueCore, QueueTypes, MemoryStoreQueuePool), SocialKit (Deployment, MockMemoryStore), MatchmakingService (+MatchFormer, Launcher, TeleportAdapter, MatchPlaceReceiver, SettingsRules, NEW TeleportWatch, NEW StudioTrip), DuelMode, ModeCatalog, RotationService (boot gate), LobbyPlateService (gate), Bootstrap (`ServerRole`), DataConfig (N5), **Keys** (all new names), the server specs |
| **lobby client** | NEW MatchmakingController (+Model, Banner), the banner template `StarterGui.UI.MatchmakingScreen`, ScreenPolicy, GamemodesController (+Model, Screen), LobbyController (198, actions, Spawn), HudNew (SPAWN handler), UIController.Menus (E2), the lobby / UIKit specs |
| **teleport client** | the teleport screen (a "Teleport" mode of `ReplicatedFirst.LoadingGuiV2`, per mm-teleport), LoadingBoot, LoadingScreen (+V2), LoadingController, EquipController (`OpenPrematch`), the match-start line, the loading / equip specs |

Contract values the streams share: the attribute names (B3, B5.5), the teleport data shape (D3), `TeleportDelay` and the
`Found` → `Joining` (+ `TeleportRetry` / `TeleportFailed` reasons) status sequence (D2-D3), `Notify Kind = "MatchTrip"` (F),
`MatchmakingController:Join / :Leave / :GetState / .StateChanged` (E1), who calls `SetTeleportGui` and on which screen, and
LobbyController line 198 (lobby stream edits it; the teleport stream relies on it).

**Rollback** (one switch each): `QueueConfig.Deployment.Mode = "SinglePlace"` (queue refused while the rotation runs, phase 1
code paths, `ServerRole` always "Lobby"); LobbyScreen `SpawnAction = "Deploy"`; GamemodesScreen `Matchmaking = false` (cards
say "Soon!"); `MatchmakingScreen.Enabled = false`; `LoadingScreen` without a `Variant` falls back to today's join screen.
