# PartyUI round 2: the plan's recommended picks — CONTRACT (2026-11-08)

The user, after the overnight build (`reference/party_ui/build/CHANGES.md`): **"Go with all the recommended picks"**, then
**"Open up multiple chats & worktrees to speed up the process"**. The project is not a git repo, so there are no worktrees:
the sessions share this folder and each OWNS separate Studio scripts. Plan: `reference/party_ui/PLAN.md` (§8 = the ★
picks, §6 = devices, §7 = build steps). Studio: the WIP place, studio_id `a7623667-bea2-46fe-8fc8-d6f15966ce1c`.
Nothing is published to Roblox (the user publishes). The lead session started you; reach it with SendMessage (its
`from` on any message, or `mcp__ccd_session_mgmt__list_sessions {"linked": true}` → the session that started you).

## What gets built (★ picks still open after the overnight build)

| Pick | What players get | Owner |
|---|---|---|
| D15 | every member's head + crown in the row next to PLAY | lead: DONE (`PartyController` attribute `RowStyle = "Heads"`) |
| D11 | the invite card also shows over other lobby menus | lead: DONE (`ToastOverMenus = true`; never during a search, unchanged) |
| D8 | parties may queue Free-for-all (the same match, everyone for themselves) | lead: config DONE (`FFA_PARTY_SIZE = 4`); match-parties: spec pins |
| D10 | a party dropping into a running TDM / CTF match lands on ONE team | match-parties |
| D9 | the party comes back together after a match and re-forms in the lobby | match-parties (match server) + party-server (lobby + `PartyTrips`) |
| D18 | Settings › GENERAL "PARTY INVITES: EVERYONE / FRIENDS / NOBODY" (default Everyone), enforced by the server | lead: config DONE; party-server: the check; party-client: the rows + refusal lines |
| D19 | a friend who joins from your Roblox invite lands in your party | party-server (arrival); party-client (fires `GameInvite`) |
| D7 | a member's PLAY shows a bubble "Your party leader starts the match" instead of opening Gamemodes | party-client |
| D17 | pad DECLINE: the invite card joins the pad selection graph (gear ▼ ACCEPT ▶ DECLINE); Y still accepts | party-client |
| D26 | a small "PARTY · 3 PLAYERS" line under the Matching Bar while a party searches (switch `PartyLine`) | party-client |
| §6 | the party screen's touch (tablet / phone) and TV layouts, pad focus, glyphs | lead |

Not built, on purpose: D23 (its ★ is "phase 2"), key hints on the invite card (the user's own "keys work with no hint"
pick: `KeyHints` stays false), `RequestPartyAction` in `SecurityConfig.Actions.Ignore.Allowed` (security).

## Ownership: edit ONLY your scripts. Anything else: message its owner (or the lead, who relays).

- **lead**: `ReplicatedStorage.Shared.Config.QueueConfig`, `.Config.SettingsConfig`, `.Types.Player`, `.Types.Net` (all four
  already edited: ask the lead for any change), `PartyController.PartyScreen`, `StarterGui.UI.PartyScreen`,
  `PartyController` attributes, the full suite, every playtest, the records (`build/CHANGES.md`, PLAN, page, memory).
- **party-server**: `ServerScriptService.Server.Services.PartyService`, `.PartyService.PartyCore`,
  `.PartyService.SocialKit.SocialSchemas`, NEW `.PartyService.SocialKit.PartyTrips`, `ServerStorage.Tests.Social["PartyCore.spec"]`,
  NEW `Tests.Social["PartyTrips.spec"]`, `Tests.QA.Integration["RemoteFuzz.spec"]` (only if its RequestPartyAction template
  must learn "GameInvite").
- **match-parties**: `ServerScriptService.Server.Services.MatchmakingService` (main module), `.MatchmakingService.Launcher`,
  `.OpenMatches`, `.MatchPlaceReceiver`, `.Services.MatchService`, `.MatchService.MatchMachine`, `.Services.BotService`,
  `Tests.Social["Structure.spec"]`, `["OpenMatches.spec"]`, `["MatchVote.spec"]`, `Tests.Lobby["GamemodesMinimal.spec"]`,
  `Tests.MatchEnd["MatchServerLobby.spec"]`, NEW `Tests.Social["PartyMatch.spec"]`.
- **party-client**: `StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController` (the main module ONLY),
  `PartyController.PartyModel`, `.PartyToast`, `.PartyRow`, `Controllers.LobbyController.Screens.LobbyScreen.HudPolished`,
  `Controllers.MatchmakingController` (+ `.Banner`, `.MatchmakingModel`), `Controllers.UIController.Menus.Model.FinalLayout`,
  `.Menus.Model.SettingsLayout`, `Tests.Social["PartyModel.spec"]`, `Tests.Menus["SettingsBinding.spec"]`,
  `["SettingsFinal.spec"]` (another settings / lobby spec that pins rows: tell the lead first).

Exact copies of every script above, taken before round 2, are in `ServerStorage.PartyUI_Rollback_R2` (attribute `From`,
`Bytes`, `Checksum`). Don't edit them.

## Shared values (lead, pushed and checked 2026-11-08)

`QueueConfig` 27814 bytes / checksum 150296612:
- `Playlists.QuickFreeForAll.MaxPartySize = 4` (FFA_PARTY_SIZE; QuickGunGame stays 1).
- `Party.InvitePrivacy = true` (D18 on), `Party.FriendsCacheTtl = 300`.
- `Party.GameInviteTtl = 600` (D19; 0 = off), `Party.MaxGameInvites = 20` (records per inviter).
- `Party.KeepAfterMatch = true` (D9), `Party.TripTtl = 600` (the trip record's MemoryStore life), `Party.RejoinWait = 4`
  (s a member back from a match waits for the leader).
- `Matchmaking.PartyDropInTogether = true` (D10).

`SettingsConfig` 5851 / 2388936816: `Fields.PartyInvites = { Kind = "enum", Default = "Everyone", Values = { "Everyone",
"Friends", "Nobody" } }` (persisted like every field: DataService reconciles old profiles to the default).
`Types.Player` 9902 / 3892715257: `PartyInvitePrivacy`, `PlayerSettings.PartyInvites`.
`Types.Net` 27866 / 1291265400: `PartyActionRequest.Action` gains `"GameInvite"`.

## Interfaces between the pieces

### `PartyService.SocialKit.PartyTrips` (party-server builds it FIRST, ≤ 20 min, then messages match-parties "PartyTrips pushed")
```lua
export type Trip = { Id: string, Leader: number, Members: { number }, MatchId: string?, At: number }
PartyTrips.MAP_NAME = "Inkwave_PartyTrips"           -- a MemoryStore sorted map, key = Trip.Id (the party's id)
PartyTrips.parse(value: any): Trip?                 -- store data is never trusted: Id 1..64 chars, Leader + Members valid
                                                     -- UserIds (1..8 members, Leader among them), At finite
PartyTrips.write(store: any, trip: Trip, ttl: number): boolean  -- YIELDS; SetAsync in pcall; false on error
PartyTrips.read(store: any, id: string): Trip?      -- YIELDS; GetAsync + parse; nil on error
PartyTrips.partyIdOf(teleportData: any): string?    -- TeleportData Kind "Return" with Party = { Id } -> Id, else nil
```
`store` = MemoryStoreService, or `SocialKit.MockMemoryStore` (specs, Studio). The match server uses the receiver's
`options.Store` (the same store its records use).

### Match side (match-parties)
- **The record carries parties.** `Launcher.LaunchRequest.Parties` / `MatchRecord.Parties`:
  `{ { Id: string, Leader: number, Members: { number } } }?`. `MatchmakingService` launchPlan builds it from
  `plan.Entries` with a `PartyId` and ≥ 2 `UserIds` (Leader = `entry.LeaderUserId`, Members = `entry.UserIds`);
  `MatchPlaceReceiver.parseRecord` validates it (≤ 16 parties, members ⊆ the record's UserIds).
- **ReturnData.Party = `{ Id: string }`** on a trip back that carries a party.
- **Trips (only while `Party.KeepAfterMatch`):** the receiver keeps the parties in memory (record + `receiver:AddParty`
  for late joiners). The party's LEADER pressing LOBBY (the show's / the vote's, `receiver.Leave`) takes every member
  present along (each gets the MatchTrip Leave notice; one `sendToLobby` call after LeaveLead, ReturnData.Party, after
  `PartyTrips.write(store, { Id, Leader, Members = the travelling UserIds, MatchId, At = Now() }, Party.TripTtl)`).
  `ReturnAll` sends each party's present members in their own call (with ReturnData.Party + the trip record) and everyone
  else in one call as today. A member leaving alone (LOBBY, QUIT MATCH, disconnect) drops out of the party here
  (leadership passes to the next member in Members order). The requeue trips may stay as they are.
- **OpenMatches:** `Claim(queueId, psid, userIds, party?)` stores `Parties[party.Id] = { Leader, Members }`;
  `IsAdmitted(queueId, psid, userId) -> (boolean, party?)`; `Keep` prunes parties none of whose members is admitted or
  here; `placeLate` passes `{ Id = entry.PartyId, Leader = entry.LeaderUserId, Members = entry.UserIds }` for a party entry.
- **D10 (only while `Matchmaking.PartyDropInTogether`):** `admitLate` → `receiver:AddParty(party)` + `ensureInMatch(player,
  party)`: the team of a party member already in the match, else the team with the fewest humans that fits the whole
  party (ties: the lower score); `MatchService:AssignLateTeam(userIds, teamId)` (NEW; MatchMachine stores it in a fresh,
  re-frozen copy of `Settings.TeamAssignments`: Settings are deep-frozen by ModeRegistry) BEFORE the combatant joins, so
  `HandleCombatantAdded` / `AddParticipant` place it; `BotService` (make room for a joining human) prefers a bot on the
  joiner's assigned team; `ensureInMatch`'s own Full fallback too. `MatchPlaceReceiver.nextTeams(userIds, previous,
  teamCount, groups?)`: the rebalance moves solo players first and never splits a party.
- **D8:** the FFA pins in `Structure.spec` (`toBe(1)` → 4) and `GamemodesMinimal.spec` (line ~449).

### Party server (party-server)
- `PartyCore.new` deps (optional): `InvitePrivacy: (userId) -> string?` (nil = "Everyone") and `AreFriends: (a, b) ->
  boolean` (may yield; PartyService caches answers `FriendsCacheTtl` s). While `Config.InvitePrivacy`: Invite refuses
  `"TargetPrivate"` (Nobody) and `"TargetFriendsOnly"` (Friends, not friends), Info severity.
- Action `"GameInvite" { TargetUserId }` (SocialSchemas + ACTIONS): remembers inviter → target until now + GameInviteTtl
  (at most MaxGameInvites per inviter, oldest dropped); never creates a party; no resync needed on success.
- `PartyCore:JoinFromGameInvite(player, inviterUserId): (boolean, string?)` — consumes a live record inviter → player;
  the inviter must be here; joins the inviter's party (creates it, the inviter leading, when they are solo); refuses
  `PartyFull`, `AlreadyInParty`, `NoInvite`.
- `PartyCore:Rejoin(player, tripId, leaderUserId): (boolean, string?)` — joins the party re-formed here for `tripId` (the
  first one back starts it); the recorded leader leads once back; the mapping goes when that party disbands.
- `PartyService` on PlayerAdded (after RestorePlayer, in task.spawn, pcall'd): `GetJoinData().LaunchData` JSON
  `{ PartyFrom = <userId> }` → JoinFromGameInvite; `GetJoinData().TeleportData` → `PartyTrips.partyIdOf` → (live store
  only; Studio has no real trips) `PartyTrips.read` → the player must be in `Members` → wait ≤ RejoinWait for the leader's
  re-formed party (unless they are the leader) → Rejoin.
- Refusal reasons for the client: `TargetPrivate`, `TargetFriendsOnly` (party-client words them).

### Client (party-client)
- D7: HudPolished's PLAY, for a party member who is not the leader: PLAY's own press pop + a bubble "Your party leader
  starts the match" in the SoonBubble look (fade 0.12 s + UIScale 0.8 → 1 Back Out 0.18 s, hold 1.9 s, out 0.15 s; PLAN
  §5 M18); Gamemodes does not open. HudPolished asks PartyController lazily (feature-detected; `Enabled = false` = no
  bubble, PLAY as today).
- D17: while the invite card shows, the lobby's settings gear ▼ ACCEPT ▶ DECLINE (and back) through NextSelection links
  (restored when the card goes); Y still accepts; B never declines.
- D26: `PARTY · N PLAYERS` under the Matching Bar while a party of ≥ 2 searches; `MatchmakingController` attribute
  `PartyLine` (default true; false = no line).
- D18: FinalLayout GENERAL gains `setting("PartyInvites", "PARTY INVITES", "Who can invite you to a party", { OptionLabels =
  { "EVERYONE", "FRIENDS", "NOBODY" } })`; SettingsLayout lists the field in exactly one classic group (its coverage spec).
- D19: `PartyController:GameInvite(userId)` also fires `{ Action = "GameInvite", TargetUserId = userId }` before the prompt.
- `PartyModel.Refusals`: `TargetPrivate = "%s isn't taking party invites"`, `TargetFriendsOnly = "%s only takes party
  invites from friends"` (+ PartyModel.spec).

## Studio-sharing rules (everyone)

- Load the tools: `ToolSearch "select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__search_game_tree"`.
- Read the memory notes `wip-place-codebase.md`, `party-ui-plan.md`, `party-ui-build.md` first.
- HttpService to localhost is BLOCKED in execute_luau: no serve.py / GetAsync pipelines.
- Before editing a script, check its checksum `(h*31 + byte) mod 2^32` is the one you last saw. Edit with `multi_edit`
  exact strings. Names with a dot (`X.spec`) can't be addressed by multi_edit / script_read: edit them from execute_luau
  with a plain `string.find(src, old, 1, true)` single-match replace on `.Source` (assert the match is unique). Create a
  script with multi_edit (className + empty old_string); a new spec: create it under a plain name, then rename it to
  `X.spec` from execute_luau. After every push: `loadstring` compile check + checksum, written in your CHANGES.md.
- Edit mode only. NEVER start or stop a playtest, never run the full suite. If `get_studio_state` says Play, wait: the
  lead is testing.
- Spec runs: take `reference/party_ui/build/r2/.studio_lock` (`mkdir` it; write who / what / until into `.studio_lock/owner`;
  `rm -r` when done; if it exists, wait and retry). Run filtered specs in a `task.spawn` that writes its summary to an
  attribute, then poll it (keep each execute_luau under ~25 s):
  `local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); task.spawn(function() local r = F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "Social/PartyCore" }); game.ServerStorage.DevTools:SetAttribute("PartyR2_<you>", ...) end)`
- The Mac is short of memory (swap ~9 of 10 GB): keep calls light, no screen captures, no big clones.
- Never put real players' or friends' UserIds in files (Studio test players have negative ids).
- Don't publish, don't write memory, don't edit another owner's scripts.
- Keep `reference/party_ui/build/r2/<your-name>/CHANGES.md` (what, why, before → after bytes + checksums, specs run) and
  exact local copies of the scripts you created or rewrote (strip script_read's line prefixes; verify by checksum).
- Finish with a report: what changed, checksums, specs (pass / fail with names), what needs a live / two-account check.
