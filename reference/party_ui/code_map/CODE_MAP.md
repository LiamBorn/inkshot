# Party UI — code map (read-only survey, 2026-11-08)

Nothing in the game was changed. Sources, per fact:
- **[S]** live Studio, place WIP (placeId 116196356143708), Edit mode, read 2026-11-08 with `script_read` / `script_grep` /
  `inspect_instance` / `search_game_tree`. Line numbers are the live ones.
- **[M]** a local mirror under `reference/**` (path given); used only where Studio's tools can't open a dotted name
  (`X.spec`). The key lines were re-confirmed live with `script_grep` (marked [S+M]).
- **[Mem]** project memory notes, not re-verified today.

Short paths: `Svc.` = `ServerScriptService.Server.Services.`, `Ctl.` = `StarterPlayer.StarterPlayerScripts.Client.Controllers.`,
`Sh.` = `ReplicatedStorage.Shared.`, `Tests.` = `ServerStorage.Tests.`

---

## 0. Status table

✅ live (works today) · 🆕 small client work (no new server system) · 🔧 needs a new / changed server system · ⚠ live but with a party-relevant flaw

| # | Feature / element | Live module / field | Status | Note |
|---|---|---|---|---|
| 1 | Party rules: create, invite, accept, decline, leave, kick, promote, ready, invite expiry, leader migration, disconnect + 60 s reconnect grace | `Svc.PartyService` + `.PartyCore` (Chat 21) | ✅ server | **Same server only**: the invitee must be in this server (`TargetNotFound`). In memory, per server. |
| 2 | Party remotes | `RequestPartyAction`, `RequestSetReady` (c2s), `PartyUpdated` (s2c) in `Sh.Networking.Remotes` L73/74/149; validators `SocialSchemas` | ✅ | RemoteFuzz templates and Social/Structure owner pins already exist. A same-server party UI needs **no new remote**. |
| 3 | Client party controller (listens to `PartyUpdated`, fires `RequestPartyAction`) | — none | 🆕 | No client code references either remote today. |
| 4 | Lobby "+" square next to PLAY | `UI.LobbyScreen.Screen.Party.InviteBtn` → `LobbyScreen.HudPolished` L1475-1483 | 🆕 | Press = shake + SoonBubble "Soon!" ("(M8) parties aren't built yet"). |
| 5 | Lobby headshot square | `Party.Me.Headshot` ← `rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150` (HudPolished L72, L869-874) | ✅ (self) / 🆕 (members) | Only 2 squares exist (you, +). Server allows 4 members (`QueueConfig.Party.MaxSize`). |
| 6 | Gamemodes party slots | `UI.GamemodesScreen.Screen.Party` (MePlate, Me, Invite1-3) | not visible live | Invite1-3 → SoonBubble. Live binder is **GamemodesMinimal**, which hides `gui.Screen`; the Minimal frame has no party slots. |
| 7 | Queue a whole party (leader only, size, ready check, all present + eligible) | `Svc.QueueService.QueueCore.Join` L234-369 | ✅ | `RequireReadyToQueue = true`: members must send `RequestSetReady {Ready=true}` (no UI for it). |
| 8 | Party seated on one team (fresh match) | `MatchmakingService.MatchFormer.Form` L147-243 → `TeamAssignments` | ✅ | "Parties never split". A party alone on one side waits `RealPlayerWait` (Duels 12 s). |
| 9 | Party dropped into a running arcade match | `OpenMatches.placeLate` L262-330 (tickets `TeamId = 0`) → `ensureInMatch` | ⚠ 🔧 | Seats are claimed together, but each player is balanced alone: **a party can land on both teams**. Same for the arcade vote's next match (`nextTeams`). |
| 10 | Several lobby players teleported in one call | `MatchmakingService.pollTickets` L646-691 → `sendGroup` L574-621 → `TeleportWatch` → one `TeleportAsync` | ✅ | Grouped by the reserved server's access code. Retries are per player. |
| 11 | Cancel (the Matching Bar ✖) by any member | `MatchmakingController` L836 → `RequestLeaveQueue {}` → `QueueCore.Leave` L372-379 | ✅ | Cancels the whole party's search ("Left"). |
| 12 | Members see the Matching Bar + party reason lines | QueueStatus to every member (QueueCore L364-366); `MatchmakingModel.status` L498-560; texts L144-234 | ✅ (not seen live with 2 players) | LEADER ONLY, PARTY TOO BIG, PARTY NOT READY, PARTY BUSY, PARTY LEFT, PARTY CHANGED… already written. |
| 13 | Back to the lobby together | `MatchPlaceReceiver` ReturnAll → one `TeleportToPlace(everyone present)` | ⚠ | Only the automatic end-of-match trip goes together (to **any** lobby server). QUIT MATCH, the show's LOBBY and L go one by one. |
| 14 | Party survives a match | — | 🔧 | The party lives in the old lobby server's memory and dissolves when members teleport out. Nothing re-forms it. |
| 15 | Invite a friend in another server / platform invite | — (no MessagingService, no SocialService) | 🔧 | `CodeRegistry.LookupAsync` (code → JobId) exists for "future cross-server joins" but is never called. |
| 16 | Friends detection | `RotationService.FriendLinks` (`IsFriendsWith`, `FollowUserId`, `Player.PartyId`, `GetJoinData().Members`) | ✅ server-only | Used for the lobby round's "friends on one team" rule (owner request 2026-10-05). Not exposed to clients or to matchmaking. |
| 17 | Friends list | only `AvatarService.FriendSource` (`GetFriendsAsync`, ids only, for bot looks) | 🆕 / 🔧 | `GetFriendsOnline` / `IsFriendsWith` on the client: unused. |
| 18 | Headshots | rbxthumb AvatarHeadShot 150×150 everywhere; `UI.UiPreload` preloads them | ✅ | `GetUserThumbnailAsync` is never used. |
| 19 | Lobby "Leaderboard" (players list) rows | `UI.LobbyScreen.Screen.Players` + `LobbyScreen.HudCorner` | ✅ / 🆕 | 5 rows (top 4 + you): DisplayName + Wins. Rows are plain Frames: no click, no headshot. |
| 20 | Invite notification (Accept / Decline) | none for parties | 🆕 | Closest reuse: GiftPicker's "LobbyGiftToast" (2 buttons). Others listed in §3.3. |
| 21 | Title per player | Player attribute `TitleId` + `TitleController:RowBoard()` / `RowTitles:Restyle` | ✅ | Renders title looks into a GUI row. |
| 22 | Wins per player | Player attribute `Wins` (DataService L114-118) | ✅ | |
| 23 | Level of other players | owner-only (`PlayerDataSync`) | 🔧 small | Needs a Player attribute (like Wins). |
| 24 | Device of other players | not replicated | 🔧 small | |
| 25 | In lobby / in round / in a match elsewhere | `Deployed` attribute (this server only) | ✅ partial / 🔧 | Nothing is known about other servers. |
| 26 | "Party Invites EVERYONE / FRIENDS / NOBODY" setting | — | 🔧 small | Not in live Settings: the Account page was dropped 2026-11-02, no settings field exists. |
| 27 | A new registered screen | `Keys.UiScreens` + `ScreenPolicy` + template | 🆕 + spec edits | 25 screens pinned; DisplayOrders 46-55 are all taken (§7). A code-built ScreenGui avoids that (precedents exist). |
| 28 | Keyboard key / pad button for Party | none bound | 🆕 | Free: U / Y / O / H / N / J (P is the dormant CameraView row); pad ButtonY on the lobby main screen (§7). |
| 29 | Max Players per lobby server | `Players.MaxPlayers` (published) | info | 50 on live per an Open Cloud read 2026-11-07 [Mem]; Studio shows 60; `RotationConfig.MaxPlayers = 20`; the user still owes setting 20. |
| 30 | Open-match registry | `MatchmakingService.OpenMatches` (`Inkwave_OpenMatches_<QueueId>`) | ✅ | |

---

## 1. Is there a party system today?

### 1.1 Server: yes, complete for one server [S]
- **`Svc.PartyService`** (Chat 21; header L1-15). It wires one `PartyCore` to Net, Players and SecurityService:
  - Init L81-115: `RequestPartyAction` → `PartyCore:HandleAction` (validator `SocialSchemas.PartyAction`) and `RequestSetReady` → `handleReady` (validator `SocialSchemas.SetReady`).
  - The ready request is shared with custom lobbies: `MatchmakingService` installs an interceptor (MatchmakingService L1423-1434).
  - It also hooks PlayerAdded (`RestorePlayer`) and PlayerRemoving (`RemovePlayer`), and runs a sweep every `SweepInterval` s (L117-130).
- **Server API** (L141-231): `GetParty`, `CreateParty`, `Invite(player, targetUserId)`, `AcceptInvite`, `DeclineInvite`, `LeaveParty`, `Kick`, `Promote`, `SetReady`, `GetPartyIdOf`, `GetLeaderUserId`, `GetMemberUserIds`, `GetMemberPlayers`, `AreAllReady`, `ResetReady`, `SetReadyInterceptor`, `GetCore`, `IsRunning`. The signal `PartyChanged(partyId)` (L40) is what QueueService listens to.
- **`Svc.PartyService.PartyCore`** holds the rules. It is pure, and `Tests.Social.PartyCore.spec` covers it.
  - **Invite** (L357-429):
    - The target must be in this server: `FindPlayer` → `TargetNotFound` (L364-367).
    - Only the leader may invite (`MembersCanInvite = false`).
    - Limits: a full party (`PartyFull`), a per-pair cooldown (`InviteCooldown` 5 s), `MaxPendingInvites` 8 per party, `MaxInvitesPerTarget` 5 per target (`TargetBusy`), and a token bucket of 5 invites refilling at 0.2/s (`InviteRateLimited`).
    - **Inviting while solo creates the party**, with the inviter as leader (L408-413).
    - Invites live `InviteTtl` 60 s.
  - **Accept** leaves your previous party first (L431-462). **Decline** L464. **Leave** L475. **Kick** and **Promote** are leader-only (L486-533). **SetReady** L535.
  - **Leadership** passes to the oldest member (L279-297). An empty party disbands.
  - **Disconnect** (`RemovePlayer` L654-691): the player is removed from the party, their invites in and out are dropped, and the party is remembered for `ReconnectGrace` 60 s, **on this server only** (`RestorePlayer` L697-712).
  - **Rejected requests** (L558-567) are reported to SecurityService (`Party.Payload` Medium, `Party.NotLeader` Low, `Party.InviteSpam` Low/Info, else `Party.Rejected` Info). The requester is also re-sent `PartyUpdated` to resync.
  - **Reason strings a UI can map**: `AlreadyInParty, InvalidTarget, TargetIsSelf, TargetNotFound, NotLeader, TargetAlreadyMember, PartyFull, InviteCooldown, TooManyInvites, TargetBusy, InviteRateLimited, NoInvite, InviteExpired, PartyGone, AlreadyMember, NotInParty, TargetNotMember, InvalidPayload, UnknownAction`. The client receives none of these as text: a refusal only shows up as a resync.
- **`PartyUpdated` payload** (`Sh.Types.Net` L485-493):
  `{ PartyId?, LeaderUserId?, Members = { { UserId, DisplayName, Ready } }, PendingInviteFrom?, PendingInvites? }`.
  - `BuildUpdate` (PartyCore L846-868) fills only `PendingInviteFrom`, the newest inviter. **`PendingInvites` is declared but never filled.**
  - The leader is always sent with `Ready = true`.
- **Config `Sh.Config.QueueConfig.Party`** (L396-408): `MaxSize 4, InviteTtl 60, InviteCooldown 5, MaxPendingInvites 8, InviteBurst 5, InviteRefillPerSecond 0.2, MembersCanInvite false, RequireReadyToQueue true, ReconnectGrace 60, SweepInterval 1, IdPrefix "P"` (live parties get GUID ids).
- **Security config**: `SecurityConfig.Validation.Social.MaxInvitesPerTarget = 5` (L363-367). The categories `Party.NotLeader / InviteSpam / Rejected` are classed "Lag" (L181-183).
- **Boot**: `Server.Bootstrap` loads every module in `Services`, so PartyService runs on lobby **and** match servers.

### 1.2 Client: nothing [S]
- `script_grep` finds `PartyUpdated` / `RequestPartyAction` only in Remotes, Types, the server and specs. **No PartyController, no listener.** The only Party-named modules are `PartyService`, `PartyCore`, `Sh.Ranked.PartyRules` (ranked rank spread) and the PartyCore spec.
- The old code-built menus (`Ctl.UIController.Menus`) carry party reason texts (`Model.PlaylistModel` L64-89) and a PRIVATE ROOM button for custom lobbies (`Screens.Play` L455-470, `Screens.Room`). They now run in settings-only mode, so none of this is reachable.

### 1.3 The lobby party row [S]
- **Template**: `StarterGui.UI.LobbyScreen.Screen.Party` is a 106 × 50 design-px Frame centred at about (1125, 895), ZIndex 6.
  - `Me`: a 50 × 50 Frame, #1A1A1A, UICorner 0.1, UIStroke 2 px #666666 with a UIGradient, plus a UIShadow. Its `Headshot` ImageLabel (92 %, Crop) gets its image at runtime; the attribute `SampleImage rbxassetid://132848446092332` is the Figma sample.
  - `InviteBtn`: an ImageButton of the same look; its `Plus` ImageLabel is `rbxassetid://111394863007931` tinted (106,106,106) at 32 % size.
- **Binder `Ctl.LobbyController.Screens.LobbyScreen.HudPolished`**:
  - Header L25: "Screen.Party: your headshot + the '+' (Soon!: parties aren't built)".
  - Party section L703-711.
  - Your headshot is set when `UserId > 0` (L869-874), so Studio's negative test ids keep a blank square.
  - The + button: `bind(inviteButton…)` → `soon(inviteButton, "Party")` (L1480-1483) → `Client.UI.SoonBubble.show` (L1364-1373). gui `SoonStyle = "Notice"` would use the notice line instead; the template sets "Bubble".
  - Size switches: gui `PartySize = 1.25` (the party grows from its left edge beside PLAY) and `BottomDrop = 18`.
  - Phone: bottom row ×1.5 (`Factors` L124-129).
  - Pad links (L1568-1584): PLAY ▶ InviteBtn; InviteBtn ◀ PLAY, ▼ the Pass tab, ▲ the gear. While a search can be cancelled, MatchmakingController links the Matching Bar's ✖ above it (`Env.Invite`, MatchmakingController L255-264).
- **SoonBubble** (`Client.UI.SoonBubble` L1-51): the button shakes ±10° for 0.45 s and a "Soon!" bubble shows (FredokaOne 26 design px, text #FFE240 on a #2B2449→#110D22 gradient, ZIndex 60). It starts drying 1.35 s after the press.
- [Mem] The user's 11-02 correction: "the row next to SPAWN is the PARTY only: headshot + '+' ('limited to 2 … this represents a party')". Never put other squares there.

### 1.4 Gamemodes screen party slots [S]
- `UI.GamemodesScreen.Screen.Party` holds MePlate, Me, Invite1-3 (the InkShot template, Figma 962:26).
- `Ctl.GamemodesController` header L32-34: "Ranked and Party.Invite1-3 → SoonBubble"; Me = your headshot (`Headshot` L122).
- **Not visible live**: `Sh.Config.MinimalStyle.isMinimal()` (L135-137) is true, because the module has no `LobbyStyle` attribute. The GamemodesScreen gui has a `Minimal` frame and no `Style = "Current"`, so `GamemodesController.GamemodesMinimal` binds and hides `gui.Screen` (header L53-55). The Minimal frame has no party slots, but it does have its own `Shell.Toast`.

### 1.5 Profiles / settings
- No party, friend or privacy data in the profile (`Svc.DataService.ProfileSchema` header, schema v12/v13).
- No settings field. `script_grep` for "Privacy", "PartyInvite" or "Invites" finds only party code and SecurityConfig.

---

## 2. Queue + teleport with several players [S]

### 2.1 How a search starts
1. PLAY (gui `SpawnAction = "Matchmaking"`) opens the Gamemodes screen.
2. A card → `GamemodesController` → `MatchmakingController:Join(queueId)` → `Net.Client.Fire("RequestJoinQueue", { QueueId })` (MatchmakingController L817; 0.6 s client spacing; the remote allows burst 3 at 1/s, Remotes L71).
3. Server: `QueueService` `net:On("RequestJoinQueue", …, SocialSchemas.JoinQueue)` (L129-131) → `QueueCore.HandleJoin` (L518-533) → **`QueueCore.Join`** (L234-369).

What `QueueCore.Join` checks, in order:
- The playlist is known, queueable and available (`QueueRules.availability`).
- **Party**: if you are in a party, only the leader may queue (`NotLeader`). The members are added after the leader.
- Size: `#userIds > playlist.MaxPartySize` → `PartyTooLarge`.
- Ready: `RequireReadyToQueue` and not `AreAllReady` → `PartyNotReady` (L253-275).
- Every member must be **on this server** (`MemberUnavailable`) and eligible (L277-289; `QueueRules.eligibility`: `InCustomLobby`, `InMatch`, `InRound` = deployed in the lobby's round).
- `AlreadyQueued`, then the ranked JoinFilter, then the Solo cooldown.
- Any earlier search of any member is cancelled with "Requeued".

The entry it builds (L329-340; `QueueService.QueueTypes` L15-26):
```
{ EntryId = "P:<partyId>:<seq>" | "S:<userId>:<seq>", QueueId, PartyId?, LeaderUserId,
  UserIds (leader first), EnqueuedAt, SourceJobId = this lobby server's JobId, Solo? }
```
It is published to the shared pool (`MemoryStoreQueuePool`, map `Inkwave_Queue_<QueueId>`; `MAX_GROUP = 16`). **Every member** gets `QueueStatus Searching` (L364-366).

### 2.2 Party size per playlist (`QueueConfig` L131-379)

| Playlist | Teams × size | MaxPartySize | Humans cap | Notes |
|---|---|---|---|---|
| Duels1v1 / 2v2 / 3v3 / 4v4 | 2 × 1/2/3/4 | = team size (1/2/3/4) | MaxPlayers | `COMPETITIVE_FILL "RealFirst"`, `RealPlayerWait 12` |
| QuickTeamDeathmatch | 2 × 4 | 4 | `MaxHumans 4` | arcade, `JoinInProgress` |
| QuickCaptureTheFlag | 2 × 4 | 4 | `MaxHumans 4` | arcade, `JoinInProgress` |
| QuickFreeForAll | FFA, 8 | **1** (parties refused) | 4 | Testing Map only |
| QuickTurfWar / QuickGunGame / Ranked* / Dev* | — | 4 / 1 / 4 | — | not on the live cards |

`Tests.Social.Structure.spec` [M `gun_inspect/code/mirror`] pins `MaxPartySize ≤ TeamSize` and `≤ Party.MaxSize`.

### 2.3 Formation (`MatchmakingService.MatchFormer.Form` L147-243)
- Entries are taken oldest first and **a group is never split**. A group bigger than `TeamSize` or `MaxPartySize`, or past the human cap, is skipped.
- In team modes the group goes to the team with the most room that fits it. `BuildSettings` (L270-288) writes `TeamAssignments` (UserId → TeamId), so the match server keeps the party together.
- **Real players first** (L206-221): before `RealPlayerWait`, a match starts only when humans stand on two sides, or when it is full of humans. **A party alone on one side waits the 12 s too** (Duels), then bots fill. FFA counts each human as a side.

### 2.4 Reserving the match server
`launchPlan` (L300-429):
1. Claims the pool entries.
2. `Launcher.reservedServer` (L117-173): `TeleportService:ReserveServerAsync(placeId)`, with the deprecated `ReserveServer` as fallback (`TeleportAdapter` L81-100).
3. Writes the authoritative record `{ MatchId, Settings (+Source "Queue"), UserIds, CreatedAt, QueueId, Seats }` to MemoryStore sorted map **`Inkwave_Matches`**, keyed by PrivateServerId, TTL 300 s.
4. Posts a **ticket per UserId** in `Inkwave_Tickets`, keyed `"<SourceJobId>|<UserId>"` (TTL 120 s): `{ MatchId, QueueId, ModeId, MapId, PlaceId, AccessCode, TeamId, CreatedAt, TeamSize, Late? }` (L368-382).
5. Arcade playlists also publish an open-match entry (L385-406).

`Places = "Same"`: lobby and match servers are servers of this place (`SocialKit.Deployment` L86-100). `Role()` is "Match" on a reserved server with owner 0 (L111-125), published as the ReplicatedStorage attribute `ServerRole` by `Server.Bootstrap` L41-47.

### 2.5 The teleport: one call per lobby server
`pollTickets` (L646-691) runs every 2 s, and only while someone on this server searches:
- It reads **all** of this server's tickets in one `TakeTickets(JobId)`.
- It groups its players by `ticket.AccessCode` and runs `sendGroup` per group.

`sendGroup` (L574-621):
1. `MarkFound` (MATCH FOUND!) and `MatchFound` s2c to the group.
2. `MatchReconnect:RememberAsync` (map `Inkwave_Reconnect`, TTL 900 s).
3. Waits `TeleportDelay` 3 s, then `SetJoining`.
4. `TeleportWatch:Send{ Kind = "ToMatch", Players = every group member still here }` → `TeleportAdapter.real` → **one `TeleportService:TeleportAsync(placeId, players, TeleportOptions{ ReservedServerAccessCode = code, SetTeleportData(data) })`**, 3 attempts (L59-130).

So yes: a party, which is always on one lobby server, goes in one call, together with any other player of that server matched into the same match.
- A late `TeleportInitFailed` is retried **per player alone** (TeleportWatch L153-219: Flooded after 5 s, Failure after 1 s, at most 3 retries within RosterWait 20 s).
- On final failure the player is **re-queued alone** with the original search start (`giveUpTeleport` L624-642).

TeleportData is a display hint only; the match server trusts the MemoryStore record:
- To a match (L607-616): `{ Kind = "Match", MatchId, QueueId, ModeId, MapId, TeamSize, SentAt, Late? }`
- Reconnect (L1540-1546): `{ Kind = "Match", MatchId, Reconnect = true, Late = true, SentAt }`
- Custom lobby (Launcher L162-164): `{ MatchId }`
- Back to a lobby (`MatchPlaceReceiver.ReturnData` L91): `{ Kind = "Return", FromMatchId?, Reason?, Requeue? }`; `Sh.Types.Net` L528 also lists `RewardLine?`.

### 2.6 Leaving or cancelling while searching
- **✖ on the Matching Bar**: `MatchmakingModel.leave` L466-477, then `RequestLeaveQueue {}` (MatchmakingController L836; remote burst 3 at 1/s) → `QueueCore.Leave` L372-379. **Any member cancels the whole party's search** (reason "Left").
- A member **leaves the server**: `RemoveUser` cancels everyone's search with "MemberLeft" (L382-388).
- **The party changes**: `OnPartyChanged` (L394-416) → "PartyChanged". A member who joins a party while searching alone → "JoinedParty".
- A member **deploys into the lobby round**: `QueueService:Leave(player, "Deployed")` (MatchmakingService L1483-1487) cancels the whole entry.
- Searches time out after 900 s (`Queue.MaxSearchTime`).
- After MATCH FOUND nothing can be cancelled. A member who left before the teleport is skipped (`still`, L591-596), and the match server gives their seat to a bot after RosterWait 20 s.
- Members see all of this on their own Matching Bar: an unasked-for `Searching` makes the banner land (`MatchmakingModel.status` L559-560). The reason lines are listed in table row 12.

### 2.7 Arcade drop-in (TDM / CTF) [⚠]
- `OpenMatches.placeLate` (L262-330) puts the whole group into the lowest-scoring open match with at least `#UserIds` free seats (`pick` L183-213), claiming the seats atomically. The tickets carry `Late = true` and **`TeamId = 0`** (L311).
- On the match server, each joiner is admitted alone: `admitLate` → `ensureInMatch` (MatchmakingService L865-921) → `AddParticipant(id, nil)`. If the match is full, a bot leaves the **largest** team (ties: the team that is behind; `FillPlan.SeatToFree`). **Party members can end up on different teams.**
- An arcade server's next match after the vote (`MatchPlaceReceiver.nextSettings` / `nextTeams` L290-361) rebalances humans without knowing about parties.

### 2.8 Back to the lobby [⚠]
- **The automatic trip**: at `Resetting` + `ReturnDelay` 1 s, `ReturnAll("MatchEnded")` (MatchPlaceReceiver L1007-1011, L920-943) sends **every player present (both teams) in one call**: `SendToLobby` = `TeleportWatch "ToLobby"` (MatchmakingService L1025-1030) → `TeleportToPlace(players, Deployment.GetLobbyPlaceId() = game.PlaceId, ReturnData)`.
  - No server id is given, so they go to **some public lobby server**, not the one they came from. `QueueEntry.SourceJobId` is not kept in the match record.
  - Retries come every 5 s; after 60 s the player is kicked with "Please rejoin" (TeleportWatch L18-19).
- **Exits one by one**: QUIT MATCH (`HandleParticipantLeft` "Quit", L1018-1029), the round-end show's LOBBY (`receiver.Leave` L946-975; on Duels via `RotationService.MatchLeave`), and L after a Duel (`MatchTripController:LeaveAfterMatch` [Mem]). Each player lands wherever Roblox puts them. Arcade vote servers keep playing, and players leave one at a time.
- **Failures**: `REQUEUE_REASONS` (NoMatchRecord, RecordUnavailable, NotInMatch, NobodyArrived, StartFailed; L183-189) add `Requeue = <playlist>`. The lobby then re-queues **each player alone** (MatchmakingService L1497-1535), so a party bounced this way can be split.
- **The party itself** stays behind in the old lobby server's PartyService memory. Each member who teleports out is removed (the party disbands when empty). The 60 s reconnect grace only helps on that same server, so **after any match the party no longer exists**.
- **Studio is different** [S]: the mock teleport (`StudioTrip`) plays the match inside the same server, so the party **survives a Studio trip**. Studio can't show the live behaviour.

---

## 3. The lobby "Leaderboard" (players list) [S]

### 3.1 Template: `StarterGui.UI.LobbyScreen.Screen.Players`
Sizes are design px of the 1920 × 1080 frame.

| Part | Class | Size / place | Art / font / colour |
|---|---|---|---|
| `Players` | Frame | 340 × 246, centre (1716, 200): x 1546–1886, y 77–323, ZIndex 4, UIAspectRatioConstraint | attrs `YouSlot 3`, `RowText 1,1,1`, `YouText (20,20,24)` |
| `Header` | Frame | 256 × 34, centre y ≈ 94 | `Bar` ImageLabel `rbxassetid://86824988123910` (Stretch); `Title` TextLabel "PLAYERS [n / max]" FredokaOne, white, left-aligned, FitLine; `Trophy` `rbxassetid://74266135015636` |
| `Slot1`…`Slot5` | Frame | 256 × 34 each, centre lines y 136 / 179 / 222 / 265 / 306 (`SLOT_CY`) | `Bar` `rbxassetid://89435490100362` 266 × 44, Stretch (was 9-slice, `SliceHeight 88`); `PlayerName` FredokaOne, white, left, 174 × 17; `Wins` FredokaOne, white, centred, 50 × 17 |
| `YouBar` | ImageLabel | 344 × 46, ZIndex 0 | `rbxassetid://121936300807246` (white bar); your row's text is (20,20,24) |
| `Arrow` | ImageButton | ≈ 37 × 44 at the list's left | `rbxassetid://106895643467385`; ▶ slides the list off the right edge, then ◀ |

LobbyScreen gui attributes: `PlayersRows "Top4You"`, `PlayersArrow "Slide"`, `PlayersSize 1.3`, `PlayersTextSize 1.2`, `TopBarSize 1.75`, `TopBarAlign "Leaderboard"`, `StatusSize 1.25`.

### 3.2 Binder `Ctl.LobbyController.Screens.LobbyScreen.HudCorner`
Header L23-28 and L29-45.
- **Rows** (`readPlayers` L1446-1464): everyone in **this server** (`Players:GetPlayers()`), sorted by most wins (Player attribute `Wins`).
  - The list shows the top 4 plus you; your row always shows, under the gliding white YouBar.
  - Each row shows `DisplayName` (or `Name`) and the wins count.
  - The header shows "PLAYERS [count / Players.MaxPlayers]" (L1909-1912). Only 5 slots exist (L1921-1922).
  - Motion: a join slides in, a leave slides out, rows glide, a wins change stamps in lime (178,240,44), and the header count punches.
- **Inputs**: the ▶ toggle is remembered for the session (`HudCorner.Session`). Pad: View / ButtonSelect toggles the list (CAS 3055, L2108), and ButtonB closes the top bar (L2065).
- **Layout** (`applyLayout` L1565-1604, `layoutWith` L1616-1669): each section scales about the top-right corner (the safe area's on TV) by `K = max(device factor, gui size) × Factor`:
  - PC 1.3 · Tablet 1.3 · **Phone 2.0, starting tucked off-screen** (`Devices` L86-91, D8) · TV 1.3 × 1.12 = 1.456 inside 5 % insets.
  - At rest the list sits 8 top-bar px under the top bar's pill (`lay.Rest`). It drops further while a top-bar name pill shows (`lay.Need`).
- **Free space below the list**. These are my estimates from the template and HudCorner constants, not measured live:
  - **PC 1080p**: the list covers about x 1434–1876, y 124–450 (≈ 503 while a name pill shows). Below it the right column is empty down to the bottom. The hotbar spans x 583–1339, y ≈ 898–1080; PLAY (SpawnSize 1.55) + party (PartySize 1.25) sit around x 800–1260, y 820–950.
  - **TV**: the list's bottom is about y 559.
  - **Phone**: the list, when shown, reaches about y 672 and covers x ≈ 1170–1850. It starts hidden.
- The rows have no buttons or hover. A row-click "invite" needs runtime hit buttons (HudPolished's `TouchHit` pattern, L1619-) and a pad selection path.

### 3.3 Every toast / notice system today

| System | Where | Layer / DisplayOrder | Look / behaviour | Reuse for a party invite? |
|---|---|---|---|---|
| **GiftPicker "LobbyGiftToast"** | `Ctl.LobbyController.GiftPicker.ShowReceived` L741-804; queued by `LobbyController.showGiftToast` L1800-1834 | inside `LobbyScreen.Screen` (lobby DisplayOrder 40), ZIndex 55 | 0.4 × 0.13 of the screen (aspect 5.4), dark purple gradient (42,34,70)→(21,16,41), 4 px outline (10,7,18), hard shadow 6 px. Icon + FredokaOne message + **two buttons** (OPEN lime, PREVIEW cyan). Slides from y −0.12 to 0.12 (0.35 s Back Out); auto-dismiss after 14 s (0.2 s Quad In). Shown only when the lobby is up and nothing else is open. | **Best match** for Accept / Decline. Older style, and top-centre collides with the Matching Bar (661–1243 × 77–244). |
| Lobby notice line | `LobbyController.Common.notice` L306-355; `HudPolished.Notice` L2565-2567 (`NOTICE_POSITION` y 628, size 0.5 × 0.04); `LobbyController.overlayNotice` L1331-1343, `loadoutNotice` L1130-1136 | inside the current screen | One FredokaOne line with stroke 2.5: fade in 0.15 s, hold 2.6 s, fade out 0.35 s. "Error" red (255,120,120), "Good" lime, else white. | Results and errors ("Invite sent", "Party full"). |
| SoonBubble | `Client.UI.SoonBubble` | the button's ScreenGui, ZIndex 60 | Per-button "Soon!" bubble. | Not for invites. |
| Quest banner | `QuestController.QuestToast` on `UI.QuestCompletedScreen` | **Toast 55** (registered) | Pill + badge zoom; covers HUD parts. | Pattern only. |
| Matchmaking banner | `MatchmakingController.Banner.MatchingBar` on `UI.MatchmakingScreen` | **Toast −1 = 54** | Search, MATCH FOUND, red reason line. | Already shows party queue reasons. |
| Crate feed | `Ctl.CrateController.CrateOverlay` (pill) / `CrateFeedToast` ("CrateFeedMinimal") | **code-built ScreenGuis, DisplayOrder 45** | Top-centre 720 × 56 panel, star icon, 4 s. | Precedent for an unregistered toast ScreenGui. |
| Gamemodes Minimal toast | `UI.GamemodesScreen.Minimal.Canvas.Shell.Toast` | inside Gamemodes (45) | Minimal-kit toast. | — |
| Match callouts | `UIController:ShowCallout("Toast", …)` (MapController L665-670), HudCallouts | match HUD | Match only. | — |
| Top-bar name pill | HudCorner | LobbyScreen | "Soon!" in the pill for 1.35 s. | — |
| Server `Notify` s2c | `Remotes.Notify` (Kinds: Deploy, MapVote, LoadoutResult, PurchaseResult, WearSkinResult, StoreResult, GiftReceived, MatchTrip, …; `LobbyController.onNotify` L1138-) | transport | | A party invite already arrives via `PartyUpdated.PendingInviteFrom`; no Notify needed. |

---

## 4. Friends / social APIs [S]

| API | Used? | Where |
|---|---|---|
| `Players:GetFriendsAsync` | yes, **ids only** | `Svc.AvatarService.FriendSource` L100-116 (bots wear friends' avatars, paced, cached; names never read); `Tests.Rotation.Integration.FriendsLive.spec`, `Identity.IdentityLive.spec` |
| `Player:IsFriendsWith` | yes, server | `Svc.RotationService.FriendLinks.robloxCheck` L110-115 (background pair checks, cached; deploy team pick) |
| `Player.FollowUserId`, `Player.PartyId` (Roblox party), `Player:GetJoinData().Members` | yes, server | FriendLinks L83-104, L238-271 ("came together") |
| `Players:GetFriendsOnline` | **no** | — |
| `SocialService` (`PromptGameInvite`, `CanSendGameInviteAsync`, `GetPlayersByPartyId`, `PromptPhoneBook`) | **no** (the service is never referenced) | — |
| `ExperienceInviteOptions` | **no** | — |
| `MessagingService` | **no** | — |
| `Players:GetUserThumbnailAsync` | **no** | — |
| rbxthumb | yes | **AvatarHeadShot 150×150**: HudPolished L72, HudNew L88, GamemodesController L122, GiftPicker L57, MapView L1127, MatchHud.Ui L143, SplattedScreenV1/V2, MapVotingScreenV2 L2249, Final Roster L1384, UiPreload L51 (preloads headshots). **AvatarBust 420×420**: MatchingBar L76. **Avatar 420×420**: LoadingScreen V2 L915. |
| `Players:GetNameFromUserIdAsync` | yes | GiftPicker L208 (client), RankedService L559, StoreService L91 |
| `Players:GetUserIdFromNameAsync` | yes | GiftPicker L200-211 (username search) |

---

## 5. Cross-server plumbing [S]

**MemoryStore** (`Deployment.GetMemoryStore()`; MockMemoryStore in Studio). Sorted maps only, no queues or hash maps:

| Map | Owner | Key → value | TTL |
|---|---|---|---|
| `Inkwave_Queue_<QueueId>` | QueueService.MemoryStoreQueuePool | EntryId → { Entry, ClaimedBy?, ClaimedAt? } (sorted by EnqueuedAt) | `Queue.EntryTtl` 60 s, re-armed every 20 s |
| `Inkwave_Leases` | MemoryStoreQueuePool | QueueId → { Owner = JobId, ExpiresAt } (one matchmaker per playlist) | `LeaseDuration` 10 s |
| `Inkwave_Tickets` | MemoryStoreQueuePool | "<JobId>\|<UserId>" → MatchTicket | `TicketTtl` 120 s |
| `Inkwave_Matches` | Launcher L69 / MatchPlaceReceiver | PrivateServerId → match record | 300 s (deleted on read) |
| `Inkwave_Reconnect` | MatchReconnect L58 | UserId → { MatchId, PlaceId, AccessCode } | 900 s |
| `Inkwave_OpenMatches_<QueueId>` | OpenMatches L335-339 | PrivateServerId → OpenMatch { Humans, Admitted, Open, Score, KeptAt, AccessCode … } | 30 s, kept every 5 s |
| `Inkwave_LobbyCodes` | CodeRegistry L81 | custom-lobby code → { JobId, PlaceId } | 43200 s |

- **MessagingService**: not used anywhere.
- **Other servers' players**: the lobby has no idea who is in other servers. The players list is `Players:GetPlayers()` of this server; there is no presence or friends-online data. `CodeRegistry.LookupAsync` (code → host JobId) was built for "future cross-server joins" (header L1-11) and is never called in game code. No `TeleportOptions.ServerInstanceId` / place-instance teleport exists anywhere.
- **Max Players per lobby server**: `Players.MaxPlayers` (Game Settings). [Mem 2026-11-07] It is 50 per Open Cloud (Studio shows 60), and the user owes setting 20 to match `RotationConfig.MaxPlayers = 20` (L117).
- **Open-match registry**: `MatchmakingService.OpenMatches` (header L3-31).
  - The lobby that launches an arcade match publishes it at once.
  - The match server keeps it every 5 s with its humans, an `Open` flag (room left and > 60 s on the clock), and its score.
  - `pick` chooses the lowest score with a human in it, skipping entries not kept for 10 s.
  - The entry is closed when the match ends and at BindToClose (MatchmakingService L1040-1065).

---

## 6. Remotes + specs

- **Declaration**: every message is in `Sh.Networking.Remotes` [S]: 45 c2s + 27 s2c. c2s entries must declare a RateLimit, which `Sh.Networking.Net` enforces per player (over-limit requests are dropped and reported).
  - `Net` is the only code touching RemoteEvents (`OnServerEvent` appears only in Net L501). Admin tools ride on `DebugCommand` ("Admin.<name>").
  - Payload types live in `Sh.Types.Net`.
- **Validators**, two families:
  - **Social (Chat 21)**: `Svc.PartyService.SocialKit.SocialSchemas`, attached through `SocialKit.NetPort` (Net order: table → rate limit → schema → handler). Covers `RequestPartyAction` (L40-44: Action ∈ Create / Invite / Accept / Decline / Leave / Kick / Promote, TargetUserId?, PartyId?), `RequestSetReady` (L47), `RequestJoinQueue` (L50), `RequestLeaveQueue` (L53), `RequestCustomLobbyAction` (L59-67).
  - **"Wave H"**: `Sh.Networking.RequestSchemas.Validators`. These are pinned by **`Tests.UIKit.Contracts.spec`**: `#names = 16` (live L75; your note said 14, it is 16 since the Missions build added 2). The party remotes are **not** in this family.
- **Specs a new party request touches**:
  - **`Tests.QA.Integration.RemoteFuzz.spec`** [S+M `missions/build/ms-systems/after/`]: `TEMPLATES` must hold every c2s remote ("has a fuzz template for every ClientToServer remote", mirror L508). It already has `RequestPartyAction` (live L179: Action "Kick", TargetUserId 987654321, PartyId "QaNoSuchParty") and `RequestSetReady`. It runs only in a playtest.
  - **`Tests.Social.Structure.spec`** [S+M]: pins the owners of `RequestJoinQueue`, `RequestLeaveQueue`, `QueueStatus`, `RequestPartyAction`, `RequestSetReady`, `PartyUpdated`, `RequestCustomLobbyAction`, `CustomLobbyUpdated`, `MatchFound` (live L72-79). It also pins **exact Dependencies**: `PartyService = { "SecurityService" }`, `QueueService = { "PartyService", "MatchService", "SecurityService" }`, MatchmakingService's list.
  - **`Tests.Damage.NoClientDamage.spec`** [M `missions/build/ms-systems/before/`]: no c2s remote may be owned by DamageService / RespawnService / SpawnService, or contain Damage, Health, Kill, Eliminat, Respawn or Heal in its name or payload (the one reviewed exception is `RequestRespawnNow`). "Kick" is fine.
  - Others: `Tests.Security.Integration.ExploitSimulations.spec` (party payloads L574-578), `Tests.Security.InviteFlood.spec`, `Tests.Social.PartyCore.spec`, `Tests.Social.QueueCore.spec`, `Tests.Social.Integration.SocialFlow.spec`, `Tests.Social.SocialKit.spec`.
- **Rate-limit helpers**:
  - the per-message `RateLimit` in Remotes (Net token bucket);
  - `Sh.Utilities.RateLimiter` (token bucket; PartyCore's invite budget);
  - `SecurityService:ReportViolation`, with `SecurityConfig` classes (Party.* = "Lag") and levels Watch / Throttle / Ignore / Kick. `EnforceInStudio = false`.
  - **`SecurityConfig.Actions.Ignore.Allowed`** (L281-295) does not include `RequestPartyAction` / `RequestSetReady`, so an "Ignored" player can't leave or decline a party.
- **The path for a new Party request family**:
  - **(a) Same-server party UI**: no server change is needed. Use `RequestPartyAction` / `RequestSetReady` / `PartyUpdated` as they are; you only need client code.
  - Optional small server edits:
    - fill `PendingInvites` in `BuildUpdate`;
    - add `TitleId` (and a level) to `PartyMember` (a `Types.Net` change);
    - add an invite-privacy check in `PartyCore.Invite`. PartyService's Dependencies are pinned, so read DataService lazily, as MatchmakingService does at L852-858.
  - **(b) New actions** (e.g. invite a friend elsewhere, join a friend's server), either way:
    - extend the PartyAction `oneOf` (SocialSchemas L41) + `PartyCore.ACTIONS` (L73) + `Types.Net.PartyActionRequest` (L92-96); the RemoteFuzz template keeps working;
    - **or** add a c2s remote: a Remotes entry with RateLimit and Owner, a Types.Net payload, a validator (SocialSchemas; if RequestSchemas instead, also UIKit/Contracts `REQUESTS` + count 16→17), a RemoteFuzz template, Social/Structure's owned list, a NoClientDamage-safe name, and possibly `Ignore.Allowed`.
  - Cross-server delivery itself needs a new MessagingService or MemoryStore piece (🔧).

---

## 7. Screens + input

### 7.1 Registering a new screen [S]
Four pieces:
1. `Sh.Types.Keys.UiScreens` (L257-296; "frozen contract, integrator adds keys").
2. A rule in `Ctl.UiScreens.ScreenPolicy` (`SCREENS` L89-132): Layer, Order, Transition, OpenSound / CloseSound, FreeCursor, `OpenWipe`.
3. A template ScreenGui in `StarterGui.UI`. `UiTemplateService` moves it to `ReplicatedStorage.UITemplates` at boot; Drafts go to `ServerStorage.UITemplateDrafts` [Mem].
4. A controller that binds it after `UiScreens.Bound` / `Ready` (see `GamemodesController` / `LobbyController.LateScreens`). A lobby screen also needs a `LobbyFlow.ScreenNames` id (L100-110) to open via `LobbyController:OpenScreen`.

Layers (L71-83). DisplayOrder = base + Order:

| Layer | Base | Flags |
|---|---|---|
| Hud | 8 | |
| HudText | 9 | |
| Overlay | 22 | |
| Menu | 40 | exclusive, frees cursor, modal |
| Popup | 46 | frees cursor, modal |
| Results | 47 | frees cursor, modal |
| Toast | 55 | no cursor, not modal |
| Settings | 57 | frees cursor, modal |
| Transition | 70 | |

**DisplayOrders in use**:
- Registered: 8 GameplayHUD · 9 CombatText · 22 Splatted · 23 StageMap · 24 LeaderboardQuests · 38 CrateOpen · 39 Pass · 40 Lobby · 41 Weapons · 42 Inventory · 43 WeaponShop · 44 GunPreview · 45 Gamemodes · 46 MonetizationPack · 47 Judging · 48 Results · 49 MapVoting · 50 MVPWinner · 51 JudgingMeter · 52 Top5 · 53 Equip · 54 Matchmaking · 55 QuestCompleted · 57 Settings · 70 InkSplatter.
- Code-built: 2-4 FX · 6 old HUD · 7 MobileController · 12 EmoteWheel · 20 MapView · 31 JudgeScreen widget · 38 MenuTheme backdrop · 45 CrateOverlay / CrateFeedMinimal · 50 RankedController · 56 MatchTripController / InkMenuBackdrop · 57-59 InkMenu, Status, Transition (settings-only mode, Menus L143-148) · 60 MenuTheme transition · 69 TeleportScreen / LoadingScreen travel · 71 Showroom transition · 88 AdminDashboard · 90 admin bar / FpsCounter · 95 Shop stand-in (Studio) · 1000 loading / debug.
- **Free**: 10-11, 13-19, 25-30, 32-37, **61-68** (above Settings, below the teleport screen and the ink wipe), 72-87.

**Specs that pin this** [S+M `lobby_hud_polished/build/lead/code/UiScreens.spec.lua`]:
- `Tests.UIKit.UiScreens.spec`: **25 screens** (live L41) with **unique display orders**. The quest banner (55) must be above every screen not in the Settings or Transition layer, and below 56. MatchmakingScreen must be exactly 54, with every Menu / Popup / Results / Hud / Overlay screen below it.
- `Tests.UIKit.Contracts.spec`: `screens = 25` (live L328).
- `Tests.UIKit.OpenWipe.spec`: lists which screens wipe and which don't.
- `UiTemplatesLive.spec`: reads Keys.

So **a registered Toast-layer party screen has no free slot in 46–54**. The options:
- edit those specs;
- put it in the Settings layer (58+; 58 is also used by code-built InkMenuStatus in settings-only mode);
- build the overlay in code, outside the registry, like `EmoteWheel` (12), `CrateFeedMinimal` (45) and `MatchTripController` (56) do;
- or host it inside `LobbyScreen` like the gift toast (it then hides whenever a Menu-layer screen shows, because the Menu layer is exclusive).
- `OpenWipe = true` is only for menus a player opens (Weapons, Inventory, WeaponShop, MonetizationPack, Settings, Gamemodes, Pass). It's off for overlays and banners.

### 7.2 Keys and pad buttons in use [S]

**Lobby** (`Ctl.LobbyController.InputRouting.Keys` L33-40, bound by `LobbyController.bindInput` L2251-2259, CAS action "Inkwave.Lobby" priority **3050**):
- F / ButtonX Deploy
- Backspace / ButtonB Back
- Q / ButtonL1 TabPrev, E / ButtonR1 TabNext
- R / ButtonY Skin (**only in Shop / LoadoutEdit**; `allowed` L56-81)
- K / ButtonStart Settings

**Other bindings**:
- Bundle card 3060 (Escape / Backspace / B)
- HudCorner **3055** (ButtonB closes the top bar; ButtonSelect slides the players list)
- Map vote 3070
- Showroom 3090
- Menus facade **3100** (Backspace / B, tabs, …), with its settings key at 3040
- SettingsFinal / ShopFinal / InventoryPad / Missions pads 3101
- EquipController 3100
- Emote wheel 3120
- KeyBinds capture and Shop stand-in 3200
- InputController gameplay **3000**
- The Gamemodes Minimal keys: Enter, C / ButtonX (cancel), Q / E / L1 / R1, Up / Down
- The admin keys `\` (bar) and `]` (dashboard)

**Match keys** (`Sh.Input.KeyBinds` header L6-18): LMB fire, RMB zoom, R reload, F melee, G grenade, V inspect, LShift / RShift squid, Space jump, C / LCtrl slide, 1 / 2 / 3 slots, X special, B emote, M map, Tab leaderboard, L lobby, LAlt free cursor, P camera view.
- P is locked in matches since 11-06 and only acts in the Gameplay context (`CameraController.ViewToggle` L60-75), so it does nothing in the lobby.
- **Reserved** (L124-140): Escape, K, F9-F12, the system keys, `/`, `\`, `]`, WASD and the arrows. The map's Super Jump uses 1-9 / 0.

**Free for "Party"**:
- Keyboard: U, Y, O, H, N, J, I are bound nowhere in live code (they appear only in KeyBinds specs). T is only the Showroom range's reset; Z is only the old GameplayHUDNew L753. P is the mnemonic, but it is the CameraView row's default.
- Pad: on the lobby main screen **ButtonY** is not consumed (Skin passes there). The D-pad drives GUI selection, and ButtonSelect is taken by the players list.

---

## 8. Player info for cards [S]

| Data | Available to other clients? | Where |
|---|---|---|
| DisplayName, @Name, UserId (→ headshot) | yes | `Player` |
| Title | yes | Player attribute `TitleId` (`Keys.PlayerAttributes` L106-108, written by TitleService from `EquippedTitle`); render with `Ctl.TitleController:RowBoard()` (L231) → `RowTitles:Restyle(id, frame, titleId, name, ink)` |
| All-time wins | yes | Player attribute `Wins` (L109-111; DataService L114-118) |
| Ranked rank | yes, when set | `RankTier` / `RankDivision` (L79-82). Ranked doesn't form on phase-2 lobby servers, so probably unset |
| In the lobby's round | yes (this server) | `Deployed` (L84) |
| Admin | yes | `IsAdmin` (L87) |
| Level / XP | **no**: owner-only `PlayerDataSync` (ProfileView) | would need a Player attribute mirror |
| Device type | **no** | the local client knows its own (HudPolished device detection: PC / TV / Tablet / Phone) |
| In a match on another server, or online elsewhere | **no** | nothing cross-server |
| Came with / Roblox friend | server only | `RotationService.FriendLinks` |
| Party member payload | yes, to members | `{ UserId, DisplayName, Ready }` (`Types.Net.PartyMember` L485) |

---

## 9. FinalSettings "Party Invites" row [S + M]

- **Not in the live game.** `StarterGui.UI.SettingsScreen` (gui `Design = "Final"`, Figma 1549:38) has no Account, Party, Privacy, Invite or Social nodes, and no code mentions such a setting.
- `reference/final_settings/PLAN.md` L13-16, L184 and D9 (L468): the hidden Party Invites row lived on the Account page, which the user dropped on 2026-11-02. D9 is "Moot since 2 Nov".
- So there is no field name, no default and no hidden row today.
- Adding one: a `Sh.Config.SettingsConfig.Fields` enum (EVERYONE / FRIENDS / NOBODY), which the server's `DataService.SettingsSchema` picks up automatically into the `RequestSaveSettings` validator, plus `Types.Player.PlayerSettings`, a `Menus.Model.SettingsLayout` row, and a server check in `PartyCore.Invite`.

---

## Risks / gotchas

1. **Studio ≠ live for parties.**
   - The Studio trip plays the match in the same server, so the party survives in Studio but not live (§2.8).
   - Studio uses a mock MemoryStore and mock teleports, so cross-server behaviour can't be tested there. Two-player live tests need two accounts in the published game [Mem].
   - Studio test players have negative UserIds: Validate accepts them, FriendLinks ignores them, and the headshot isn't set.
2. **Parties dissolve on every teleport.** After a match, members arrive in an arbitrary lobby server (together only via the automatic end-of-match trip) with no party. A "stay in party" feature needs a cross-server party record (MemoryStore / MessagingService) or a return to a known server. 🔧
3. **Arcade drop-ins and vote rematches can split a party across teams** (`TeamId = 0` + per-player balancing, `nextTeams`). A requeue after a bounced trip also re-queues each member alone.
4. **The ready gate**: `QueueConfig.Party.RequireReadyToQueue = true`. Without a Ready UI, the leader always gets PARTY NOT READY unless every member sent `RequestSetReady`. Ready is reset after a launch only in phase 1 (MatchmakingService L360-364).
5. **Party size vs the design**: the server allows 4, the lobby row has 2 squares (you, +), Duels 1v1 / FFA refuse any party, and 2v2 allows 2.
6. **Pinned counts**:
   - 25 registered screens with unique DisplayOrders, plus the banner-order assertions; 46-55 are all used.
   - RequestSchemas = 16.
   - A RemoteFuzz template for every c2s remote.
   - Social/Structure Dependencies and owners; QueueConfig consistency (`MaxPartySize ≤ TeamSize`).
   - NoClientDamage result words.
7. **The profile rule (11-06)**: any new top-level profile field means a schema version bump plus a migration step [S ProfileSchema header L82-84].
8. **`LobbyController` is at 199 of Luau's 200 top-level locals** [Mem]. Put party state in a table or a new controller.
9. **InkSync / Rojo may overwrite Studio-only edits** [Mem]. Keep local copies and checksums.
10. **UiScale FitLine** re-fits labels live only, and UiScreens' Transitions own transparencies during fades [Mem]. The lobby HUD sets `UiScaleSelf`, so a new overlay must decide whether it applies FinalSettings' UI SCALE itself.
11. **No free top-centre space**: the Matching Bar sits at 661–1243 × 77–244 (DisplayOrder 54), where the gift-style toast would land.
12. **Max Players**: the published 50 [Mem] vs RotationConfig 20 vs Studio's 60. Never lower it during a test [Mem].
13. **Ignored players**: one at the "Ignore" suspicion level can't send `RequestPartyAction` (not in `Ignore.Allowed`).
14. **`PartyUpdated.PendingInvites`** is typed but never sent. Only the newest invite (`PendingInviteFrom`) reaches the client, and other pending invites stay invisible until it is answered.

## Not verified
- The Roblox engine behaviour that players teleported together in one `TeleportAsync` (no server id) land in the same public server. FriendLinks relies on it via `GetJoinData().Members`; needs a two-account test.
- A live two-player run of the party queue (banner on the member's screen, one-call teleport): verified from code only.
- The free-space pixel numbers in §3.2: computed, not measured on screen.
- Max Players 50, the TeleportService group semantics and everything marked [Mem].
- The full RemoteFuzz, NoClientDamage, Social/Structure and UiScreens spec bodies come from local mirrors (2026-10-12 → 11-04). Their key lines were re-confirmed live with `script_grep`.
