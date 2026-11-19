# Audit findings: Server match (54)

Source: the InkShot code audit (12 Nov 2026), findings.json. Each id is AREA#n. Line numbers are from the audit's read of the place on 12 Nov; re-check the live source before editing.

## server_match#1 [High] `Services.MatchmakingService.MatchPlaceReceiver`:752, 980 (read at 852, 1450, 1566)
- **What:** `sentBack[userId]` is set every time a player is sent to the lobby and is never cleared (checked by grep: two writes, no reset). Case: on an arcade server a player quits, searches again and is placed back into the same open match. They stay on the server but are left out of `playing()` for good. Fairly sure.
- **Why:** That player gets no vote state, the LOBBY button is refused, they are not seated in the next match and nobody sends them back.
- **Fix:** In `HandlePlayerRemoving` clear `sentBack` and `onTrip` for the leaver. One or two lines.
- **Library page:** Networking and multiplayer/Reserved and Private Servers in Practice; Lessons/Give every freeze or lock its own end time

## server_match#2 [High] `Services.RankedService`:1299-1301, 505; `RankedConfig`:173; `QueueConfig`:238-239
- **What:** `RankedConfig.Storage.UseDataStores` is false, so ranked records, abandon lockouts and the ladder live only in one server's memory, while the two ranked playlists are queueable. Case: a player finishes placements; on any other server the record is new and a lockout is gone. The switch is deliberate (a test pins it). Sure about the code; not sure a ranked match can form on live today (see 18).
- **Why:** Rank and penalties are lost or dodged by changing server. The code and the Library rule "valuable data needs a durable store" disagree on purpose.
- **Fix:** Either make the ranked playlists not queueable while the switch is off, or store the ranked record in the player profile through DataService, keeping the MatchId check.
- **Library page:** Data and saving/MemoryStore Service; Networking and multiplayer/Session State Across Places

## server_match#3 [Medium] `MatchmakingService.MatchPlaceReceiver`:1408-1418; `MatchReconnect`:99-105
- **What:** At match end the server forgets the reconnect record of every user ever in `members` (which only grows), and `ForgetAsync` deletes by user id without checking the match. Case: a player who moved on to another match loses that match's reconnect record. Sure.
- **Why:** Reconnect silently stops working; the seat goes to a bot.
- **Fix:** Remove users from `members` when they leave, or delete only when the stored `MatchId` matches.
- **Library page:** Networking and multiplayer/Session State Across Places

## server_match#4 [Medium] `WeaponService.FireValidator`:95-104; `Archetypes.Roller`:332; `Archetypes.Charger`:138; `Archetypes.Splatling`:120
- **What:** A request may claim a `ClientTime` up to 0.25 s in the future, and the archetypes count that as charge or wind-up time. Case: a modified client sends the press and a flick with `now + 0.25`; the 0.22 s roller wind-up is skipped. Chargers and splatlings charge 0.25 s short. Checked in the code.
- **Why:** A fixed advantage honest players do not have.
- **Fix:** In the three `Validate` hooks use `math.min(request.ClientTime, time)`; the `time` argument is already passed.
- **Library page:** Lessons/Never trust the client; Roblox docs/Validating remotes on the server

## server_match#5 [Medium] `WeaponService`:1598, 1655
- **What:** The same future time is given to `Arsenal.CheckFire`, so the 0.3 s switch time, a reload end or a cooldown can probably be cut by 0.25 s. Likely; `Shared.Weapons.Arsenal` must confirm.
- **Why:** Balance numbers can be shortened by the client.
- **Fix:** Pass `math.min(timed.ClientTime, time)`.
- **Library page:** Lessons/Never trust the client

## server_match#6 [Medium] `WeaponService.FireValidator`:111-121
- **What:** After 1 s without firing the arrival budget accepts about one second of shots in one frame (more after a respawn or weapon change). This is the documented 2026-10-12 fix for network hiccups. Sure.
- **Why:** A player can peek, land a second of damage at once and hide. The Library pulls both ways: lag tolerance against tight limits.
- **Fix:** Lower `BurstSeconds` to 0.3 to 0.5 s or scale it with measured jitter; at least log when many shots land in one frame.
- **Library page:** Networking and multiplayer/Remote Abuse Patterns and Rate Limiting in Practice; Security/False Positives Lag and Fair Enforcement

## server_match#7 [Medium] `MatchmakingService.TeleportAdapter`:84-99, 110
- **What:** Reserved servers use `ReserveServerAsync`, the old `ReserveServer` as a fallback, and `ReservedServerAccessCode`. The Library says the whole access-code flow is deprecated since October 2026 in favour of `TeleportOptions.ReservedServerId`; the code comment calls only `ReserveServer` deprecated. Both sides reported; Roblox's docs were not checked.
- **Why:** The access code runs through tickets, reconnect records and open-match entries. If Roblox retires the calls, no match can launch.
- **Fix:** Check create.roblox.com, then plan a move to a server-made GUID inside `TeleportAdapter` only. Remove the `ReserveServer` fallback.
- **Library page:** Networking and multiplayer/Reserved and Private Servers in Practice; Engine reference/Deprecated APIs

## server_match#8 [Medium] `MatchmakingService`:1509-1521; `CodeRegistry`:100-127
- **What:** Every custom lobby Create and Close makes about 3 MemoryStore calls to claim the code across servers, but nothing live reads that map. Case: one client spamming Create and Close at the remote limit burns about 360 requests per minute. Sure.
- **Why:** MemoryStore has one experience-wide budget that matchmaking shares.
- **Fix:** Use the local registry until cross-server join exists, or add a per-player Create cooldown.
- **Library page:** Networking and multiplayer/Matchmaking Queues with MemoryStore

## server_match#9 [Medium] `MatchmakingService.Launcher`:165-171; `CustomLobbyCore`:686-690
- **What:** The custom-lobby player list is captured before the yielding launch and not checked again. Case: a guest disconnects in that window and the teleport likely fails for all; a kicked guest is still teleported. Likely.
- **Why:** A custom match fails to start, or starts with a removed player.
- **Fix:** Filter to players still in the game right before the teleport; refuse Kick while "Starting".
- **Library page:** Networking and multiplayer/Parties and Group Teleports

## server_match#10 [Medium] `MatchmakingService`:1538-1543
- **What:** Every custom-lobby action except Leave and Close is refused while the lobby rotation owns MatchService, although the match now starts on a reserved server. Design question; maybe.
- **Why:** If the rotation runs on live lobby servers, custom lobbies cannot be created at all.
- **Fix:** Decide on purpose: apply the check only for in-server launches, or hide the room UI.
- **Library page:** Networking and multiplayer/Reserved and Private Servers in Practice

## server_match#11 [Medium] `MatchService.MatchMachine`:2562-2569, 2743; `BotService`:1276-1283
- **What:** MatchService and BotService use different capacities (only BotService counts the map's MaxPlayers), and the delayed bot backfill never re-checks room. Case: a human leaves, another joins inside the delay, the backfill bot still spawns: either a stray bot outside the roster, or one combatant too many. Likely.
- **Why:** Uneven teams or an idle extra bot for the rest of the match.
- **Fix:** One capacity function for both; re-count before spawning the backfill bot.
- **Library page:** Gameplay/Map Voting and Rotation for Round Games

## server_match#12 [Medium] `MatchService.MatchMachine`:3078-3088
- **What:** A kill is counted for a roster killer even when the victim is not on the roster. Only matters if a non-participant can be hit (for example the stray bot from 11). Maybe.
- **Why:** Kills feed rewards, MVP and lifetime stats.
- **Fix:** Credit the killer only when the victim is on the roster.
- **Library page:** Lessons/Never trust the client

## server_match#13 [Medium] `MatchService.MatchMachine`:1903-1908; `ProgressionService.Rewards`:183
- **What:** A round of any length gives everyone still in it Participation 1, and the reward code pays the full base before its minimum-seconds check. Case: a round that errors in Loading still pays. Not sure; the rest of ProgressionService was not read.
- **Why:** Very short or failed rounds pay as normal ones.
- **Fix:** Give Participation 0 or mark NoRewards below a minimum play time and for failed matches.
- **Library page:** Security/Economy Exploits - Dupes Races and Purchase Abuse

## server_match#14 [Medium] `MatchService`:230-239; `Bootstrap`:153
- **What:** At server close a running match is dropped with no results and no `MatchEnded`. Sure; whether it is wanted is a design call.
- **Why:** Every shutdown or update loses that round's rewards for everyone.
- **Fix:** In `Stop`, build results once for a live match and fire `MatchEnded` before DataService flushes.
- **Library page:** Networking and multiplayer/Session State Across Places

## server_match#15 [Medium] `RankedService.ResultResolver`:158-161
- **What:** Teammates of an abandoner lose only half, even when the abandoner is in their own party (`PartyId` is stored but never read). Case: a premade rotates one quitter. Sure.
- **Why:** Losses are halved in every lost match.
- **Fix:** Give forgiveness only to teammates from another party.
- **Library page:** Lessons/Never trust the client

## server_match#16 [Medium] `RankedService.ResultResolver`:151-153
- **What:** A player at SecurityService level "Ignore" or "Kick" gets no rating change at all, also no loss. Likely; SecurityService thresholds were not read.
- **Why:** A loss can be dodged by raising one's own suspicion.
- **Fix:** Block gains for flagged players but still apply losses.
- **Library page:** Security/False Positives Lag and Fair Enforcement

## server_match#17 [Medium] `RankedService`:1379-1390
- **What:** `Stop()` voids the running ranked match and does not wait for result writes still running. Only bites once DataStores are on. Sure.
- **Why:** Results and abandons are lost at shutdown.
- **Fix:** Turn disconnected players into abandons, then wait for in-flight writes with a deadline.
- **Library page:** Data and saving/Saving Correctly - Autosave and BindToClose

## server_match#18 [Medium] `RankedService`:1119-1122
- **What:** Ranked forms and starts matches only inside the current server, although the game runs reserved match servers. Maybe; QueueService's entry scope was not followed.
- **Why:** Ranked either never starts on live or runs inside a lobby server.
- **Fix:** Decide if ranked is live; if yes, route it through the ticket and reserved-server path.
- **Library page:** Networking and multiplayer/Matchmaking Queues with MemoryStore

## server_match#19 [Medium] `MovementValidationService.MovementValidator`:946-953
- **What:** In a grace window a teleport is only distrusted for a while, never pulled back. Each spawn gives 1.5 s (up to 3 s). Sure.
- **Why:** One free teleport per life.
- **Fix:** In grace, still pull back when the move exceeds the budget measured from the spawn point.
- **Library page:** Security/Detecting Movement Exploits - Speed Fly Noclip Teleport

## server_match#20 [Medium] `DamageService.DamageModel`:455-461
- **What:** A living combatant that loses its character without an elimination leaves with "no event, no credit". Case: a player at 5 HP moves the root below the destroy height or leaves the game. Sure.
- **Why:** The losing client can deny a kill.
- **Fix:** Before closing the record, credit the last attacker as an Environment kill.
- **Library page:** Lessons/Never trust the client

## server_match#21 [Medium] `MovementValidationService.MovementValidator`:968-969
- **What:** The sampled position is never checked for NaN. A NaN sample skips the teleport, speed and flight checks. Not sure the engine lets a client replicate NaN.
- **Why:** A possible bypass of the teleport check.
- **Fix:** Treat a non-finite position as a teleport and pull back.
- **Library page:** Roblox docs/Validating remotes on the server

## server_match#22 [Medium] `MovementValidationService.MovementValidator`:1136-1163
- **What:** Flight is reported and distrusted but never corrected. Sure.
- **Why:** A hovering client keeps shooting from the air.
- **Fix:** After a second report, pull back to the last grounded position.
- **Library page:** Security/Detecting Movement Exploits - Speed Fly Noclip Teleport

## server_match#23 [Medium] `RespawnService.RespawnModel`:533-543; `CharacterService`:379-390
- **What:** A spawn flight abandoned because the player died is not cancelled, so the late character still attaches. Likely, rare.
- **Why:** The player is alive early without spawn protection, then respawns again.
- **Fix:** Cancel the pending spawn, or keep Dead when no spawn is expected.
- **Library page:** Lessons/Give every freeze or lock its own end time

## server_match#24 [Medium] `CharacterService`:126; `RotationService.FriendLinks`:112; `PartyService` friend check
- **What:** Old names of yielding methods: `LoadCharacterWithHumanoidDescription` and `IsFriendsWith`. The Library lists the `Async` names as current since January 2026. All calls are in pcall, so a removal would fail silently.
- **Why:** Characters would stop loading, and friends would silently stop being teamed.
- **Fix:** Rename to `LoadCharacterWithHumanoidDescriptionAsync` and `IsFriendsWithAsync`.
- **Library page:** Engine reference/Deprecated APIs

## server_match#25 [Medium] `Services.ObjectiveService`:223-238; `FlagVisual`:60-74
- **What:** The server sets the CFrame of two anchored parts per carried flag on every Heartbeat. Cost not measured.
- **Why:** Steady replication to all clients for a cosmetic object; the flag looks choppy.
- **Fix:** Weld the visual to the carrier, or let clients draw it from `ObjectiveUpdated`.
- **Library page:** Networking and multiplayer/Replication Rules

## server_match#26 [Medium] `Modes.DummyMode`:36; `ModeRegistry`:123-155; `MatchConfig`:141
- **What:** The 30-second test mode is registered on live servers and is the live `AutoRotationFallback`. Today it is dormant in MatchMachine (`AutoStartMatches` is false), but the admin `startround` command also reads the fallback, and it would start with rewards on. Sure.
- **Why:** A test mode can reach real players.
- **Fix:** Register DummyMode only in Studio; point the fallback at a real mode.
- **Library page:** Security/How Exploits Work - The Client Boundary

## server_match#27 [Medium] `Bots.BotIdentity`:187-271, 404-411
- **What:** Bot names are built to look like real Roblox usernames and are only checked against players in this server, while the bot wears another person's avatar. Policy question, not a code bug; no Roblox rule was confirmed.
- **Why:** A bot can carry a real outside account's name; players are not told it is a bot.
- **Fix:** Decide on purpose: mark bots in the UI or make names clearly not real usernames. Record the decision.
- **Library page:** (no Library page found)

## server_match#28 [Low] `MovementValidator`:758-763
- **What:** "Locked" states are exempt from all movement checks. Reported as High by the reader; downgraded after checking: the super jump takes server network ownership (`SuperJumpService.Adapter`:243) and specials anchor the root (`Motion.Begin`), so the client cannot move the body then. The validator itself has no backstop.
- **Why:** 
- **Fix:** Keep the pattern "every Locked state pins the body" as a written rule.
- **Library page:** Security/Detecting Movement Exploits - Speed Fly Noclip Teleport

## server_match#29 [Low] `SuperJumpModel`:410; :623; :589; `Adapter`:311
- **What:** No `CheckNow` before the charge (a teleport just before may go unjudged); no grace when a flight is ended from outside; the `SetState` result is ignored at landing; `IsTrusted` fails open without a log. All not certain.
- **Why:** 
- **Fix:** Call `CheckNow` at the charge; grant grace on every hand-back; check `SetState`; log the failure.
- **Library page:** Security/False Positives Lag and Fair Enforcement

## server_match#30 [Low] `SuperJumpModel`:277
- **What:** No cooldown between super jumps; flights are invulnerable. May be intended.
- **Why:** 
- **Fix:** Confirm; add a short cooldown if not wanted.
- **Library page:** Roblox docs/Validating remotes on the server

## server_match#31 [Low] `RotationMachine`:1919; :630
- **What:** `Deploy` sets the deployed flag before an un-pcalled `AddParticipant`; `Enable` sets `_enabled` before un-pcalled calls. One error leaves a player or the whole rotation stuck. Not certain these calls can raise.
- **Why:** 
- **Fix:** pcall and clear the flag; set `_wantStart` right after `_enabled`.
- **Library page:** Lessons/Give every freeze or lock its own end time

## server_match#32 [Low] `MatchService`:361; `RotationService`:473, 520; `PartyService.PartyCore`:104; `MatchVote`
- **What:** Ordinary refusals an honest player causes (pressed Lobby while shot, voted as the vote locked, invite just expired) are reported to SecurityService. Together with 16 this could exclude honest players. SecurityService weights not read.
- **Why:** 
- **Fix:** Report only reasons an honest client cannot produce.
- **Library page:** Security/False Positives Lag and Fair Enforcement

## server_match#33 [Low] `MatchMachine`:2428 `_recover`; :3006 `LeaveMatch`
- **What:** Recovery after a step error skips paint reset, friendly-fire off and the lobby map; `LeaveMatch` raises `_busy` without `xpcall`.
- **Why:** 
- **Fix:** One shared teardown helper; wrap in `xpcall`.
- **Library page:** Lessons/Give every freeze or lock its own end time

## server_match#34 [Low] `MatchMachine`:1949
- **What:** A player who presses QUIT MATCH (the HUD Lobby button) gets no results row and no reward; a player who disconnects gets one.
- **Why:** 
- **Fix:** Decide on purpose, or tell the player.
- **Library page:** Security/False Positives Lag and Fair Enforcement

## server_match#35 [Low] `MatchService.Environment`:81; `MatchMachine`:2093
- **What:** A missing service method is skipped with a Debug line; the unrewarded-sources list is a hand copy of ProgressionService's.
- **Why:** 
- **Fix:** Log missing methods at Error; read one shared list.
- **Library page:** (plain bug risk)

## server_match#36 [Low] `CodeRegistry`:101-113, 107; `Launcher`:151
- **What:** A failed MemoryStore call is treated as a code collision and renames the lobby; codes are claimed for 12 hours and never released at shutdown; the match record write has no retry.
- **Why:** 
- **Fix:** Three outcomes for the claim; short expiry; retry 2 to 3 times.
- **Library page:** Networking and multiplayer/Matchmaking Queues with MemoryStore

## server_match#37 [Low] `Launcher`:166; `MatchmakingService`:1670; `TeleportWatch`:167
- **What:** Custom-lobby and reconnect teleports bypass TeleportWatch, so a late failure is not retried; the 60 s lobby kick only starts after a reported failure.
- **Why:** 
- **Fix:** Send both through the watch; start one give-up timer per "ToLobby" send.
- **Library page:** Networking and multiplayer/Teleporting and Multi-Place Games

## server_match#38 [Low] `MatchmakingService`:1625-1667
- **What:** The lobby trusts `TeleportData { Kind = "Return" }` enough to drop the reconnect record. A forged value only makes the forger skip their own reconnect.
- **Why:** 
- **Fix:** Check `SourcePlaceId` or keep the flag server-side.
- **Library page:** Lessons/Never trust the client

## server_match#39 [Low] `MatchmakingService`:963-1006; :1644; :768
- **What:** `freed` is true even when no bot seat was found; the attribute name "CombatantId" is hard-coded once; a cancelled solo search wastes a reserved server.
- **Why:** 
- **Fix:** Return a boolean; use `Keys`; confirm the solo cooldown.
- **Library page:** (plain bugs)

## server_match#40 [Low] `MatchVote`:702-773
- **What:** A ballot is accepted from any player on the server, not only the match's players.
- **Why:** 
- **Fix:** Refuse when not in `hooks.GetPlayers()`.
- **Library page:** Roblox docs/Validating remotes on the server

## server_match#41 [Low] `QueueService.QueueCore`:99, 317; `MemoryStoreQueuePool`:232; `OpenMatches`:401
- **What:** `_soloAt` is never cleared and the solo cooldown is per server; a claim retry can leave an entry claimed until the timeout; `List` reads only the first 50 open matches.
- **Why:** 
- **Fix:** Sweep old entries; treat our own claim as success; pass a larger limit.
- **Library page:** Networking and multiplayer/Matchmaking Queues with MemoryStore

## server_match#42 [Low] `WeaponService`:1717; `Archetypes.Slosher`:131; `Archetypes.Roller`:201; `WeaponService`:1645
- **What:** The raw client `Charge` is echoed to other players for shooters; queued slosher globs are dropped on a slot switch; rolling damage ignores the switch time; ink is taken before `Resolve` can fail.
- **Why:** 
- **Fix:** Send `resolved.Charge` only; keep the queue in the service; check ready; refund on failure.
- **Library page:** Networking and multiplayer/Remote Abuse Patterns and Rate Limiting in Practice

## server_match#43 [Low] `ProjectileService.Simulator`:122; `ProjectileService`
- **What:** A piercing round can pass a wall in the same step (no hook uses pierce today); there is no cap on active projectiles.
- **Why:** 
- **Fix:** Re-test the segment; add a per-owner cap.
- **Library page:** Hitboxes and Hit Detection

## server_match#44 [Low] `BombService`:468; `SpecialService`:785; `SpecialService.Motion`:56
- **What:** Bomb removal during the step loop can drop the wrong bomb (needs a synchronous path); a behaviour whose `Start` throws leaves the combatant locked and anchored; the slam's exclude list is a snapshot, so a respawned player counts as world. All maybe or rare.
- **Why:** 
- **Fix:** Mark and remove after the loop; run the cancel guard on failure; exclude a container.
- **Library page:** Lessons/Give every freeze or lock its own end time

## server_match#45 [Low] `SpecialService`:178, 186
- **What:** `TargetPosition` is accepted in two payloads and never read.
- **Why:** 
- **Fix:** Remove it from the schemas.
- **Library page:** Roblox docs/Validating remotes on the server

## server_match#46 [Low] `BotService`:865; :374; `Bots.Perception`:85; `Bots.BotBrain`:303
- **What:** Bots do not read the grenade cooldown and re-solve the throw each update; `Deployment` is required late inside a pcall; in Turf War bots target spawn-protected enemies; a bot inside the blocked enemy zone may not path out in Turf War.
- **Why:** 
- **Fix:** Gate on `GetGrenadeLockedUntil`; require at the top; filter protected; always allow pathing out.
- **Library page:** Gameplay/NPC AI and Behaviour

## server_match#47 [Low] `Bots.Navigator`:332; `BotBrain`:677 and others; `NavBuilder`:29; `PathFinder`:120, 180
- **What:** Look-ahead rays (up to 18 per refresh per bot) are outside the tick budget; 60 to 100 short-lived tables per tick with 15 bots; the nav input pass does not yield; failed searches can use the whole budget; the path is built with front inserts. Not measured.
- **Why:** 
- **Fix:** Measure first with the server MicroProfiler, then gate, reuse and yield.
- **Library page:** Roblox docs/Avoiding per-frame allocations

## server_match#48 [Low] `ObjectiveService`:312; `ModeRegistry`:164-203; `Modes.DuelMode`:147; `TeamManager`:429
- **What:** DropFlag has no cooldown (banner spam, inflated Pickups); `ResolveSettings` has no upper bound or whole-number check on ScoreLimit and no size caps (custom lobbies clamp before it); a duel intermission never ends while a side has nobody alive; free-for-all owner slots run out at 255.
- **Why:** 
- **Fix:** Add a drop cooldown; cap the fields; end the wait at `IntermissionMax`; reuse slots.
- **Library page:** Roblox docs/Validating remotes on the server

## server_match#49 [Low] `PaintService`:273, 90, 80; `MapManager`:208
- **What:** A pcall, closure and lazy `require` per splat; `turfCells` not cleared per combatant; an unused SecurityService dependency; the old map is unloaded before the new one is known to clone.
- **Why:** 
- **Fix:** Resolve once in `Init`; clear on leave; remove; clone first.
- **Library page:** Roblox docs/Avoiding per-frame allocations

## server_match#50 [Low] `RespawnModel`:726; `CharacterService`:381; `MovementValidationService`:327
- **What:** The fall guard gives full HP and clears attacker history; `pendingSpawns` is shared by overlapping loads; bots run the full movement checks every tick; there is no noclip check.
- **Why:** 
- **Fix:** Keep HP on a put-back; use a token; skip checks for server-driven tracks.
- **Library page:** Security/Detecting Movement Exploits - Speed Fly Noclip Teleport

## server_match#51 [Low] `RankedService`:923, 705, 475, 1054, 509, 403
- **What:** A held ranked search is never re-checked; a failed result write is dropped after 20 tries; some player-keyed tables are not always cleared; the roster is built after `StartMatch`; a ladder fetch failure silently uses the mock; a future season-reward handler would grant twice. Most only matter with DataStores on.
- **Why:** 
- **Fix:** Re-check at launch; keep retrying; clean the tables; build the roster first; do not cache the mock; claim before granting.
- **Library page:** Data and saving/Data Loss Prevention and Recovery

## server_match#52 [Low] `PartyCore`:452-535; `PartyService`:105; `PartyCore`:993; `SocialKit.PartyTrips`:85
- **What:** A declined invite starts no cooldown for that party (a new card about every 1.25 s); an unloaded profile counts as "Everyone" for invite privacy; inviting parties are not updated when the invited player leaves; trip reads and writes have no retry.
- **Why:** 
- **Fix:** Cooldown per party and target; fail closed; publish; retry 2 to 3 times.
- **Library page:** Networking and multiplayer/Remote Abuse Patterns and Rate Limiting in Practice

## server_match#53 [Low] `DamageService.Adapter`:119; `SuperJumpService.Adapter`:130; `BotService`:199, 424; `SpecialService.Motion`:58
- **What:** `RaycastParams.FilterType` + `FilterDescendantsInstances` are the superseded form (they still work).
- **Why:** 
- **Fix:** Use `IncludeInstances` / `ExcludeInstances`.
- **Library page:** Engine reference/Deprecated APIs

## server_match#54 [Low] `BombService`:716-742; `SpecialService`:963-1007; `BotService`:1550-1723; `WeaponService` (`_SetAmmo`, `SetLatencyOverride` and others); `ProjectileService:_SetDamageSink`
- **What:** Test-only hooks live in production modules. They can switch off cooldowns or redirect damage. Server-only, so not reachable by a client today.
- **Why:** 
- **Fix:** Make each one error outside Studio.
- **Library page:** Security/How Exploits Work - The Client Boundary
