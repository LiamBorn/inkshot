# mv-match — arcade match servers vote and play on (map voting build, 2026-10-22)

Helper **mv-match** of the map voting build (`../CONTRACT.md` "Match servers (mv-match, D1)", `../../PLAN.md` §2, §5,
§14 C12 / C13, §16 D1 / D5 / D18 / D22, §17 B6-B8). Studio WIP `42a5d023-6816-4654-b4b1-d3f436360906`, Edit only (no
playtest started or stopped, no full suite). Checksums are `(h*31 + byte) mod 2^32` over the exact bytes; `before/` = the
live sources pulled 2026-10-22 (= `../pull/`), `after/` = what was pushed. Tools: `tools/serve.py` (port 8899),
`tools/sum.py`, `tools/push.lua`.

STATUS (2026-10-22 ~21:45 UTC): **pushed to Studio, Edit-mode specs green; not playtested** (the lead plays). mv-server's
RotationService:SetVoteDelegate / RotationRules / RequestSchemas went live ~21:40 UTC, so the live path is complete on the
server side; mv-flow's MatchHud (Source "Match") and mv-screen's V2 screen are what the client still needs.

## What it does

After the round-end show on an **arcade** match server (a match formed from QuickCaptureTheFlag / QuickTeamDeathmatch /
QuickFreeForAll while `QueueConfig.Arcade.NextMatchVote = true`) the players vote the next mode + map and the next
match starts **on the same server**: the same players stay, bots refill for the new mode, the open-match registry entry
follows the winning mode. Duels, and every arcade server while the switch is off, keep today's trip back.

| T (s since MatchService Results) | Server | Client |
|---|---|---|
| 0 | `MatchPlaceReceiver` → `vote:BeginResults` (Results lasts 20.35 + 10 = **30.35 s** here: `MatchVote.resultsLength`, set with `SetPhaseDurations` before each StartMatch) | the show (MVP → bars → Top 3); `MatchTripController` prepares the return picture, but on a vote server (`MatchNextVote = true`) never shows RETURNING TO LOBBY on its own |
| 20.35 | the vote opens: `RotationStateChanged { Phase = "Voting", Vote, Source = "Match" }` (one card per `Arcade.VoteModes` mode on an arcade map: Tidewater only today = CTF · TDM · FFA on one map, REPLAY! on the mode just played) | mv-flow's MatchHud keeps it (Source "Match") → mv-screen's V2 vote screen |
| 20.35 → 30.35 | ballots: `RequestMapVote { OptionId }` / V1 `{ MapId }` → RotationService's one handler → `RotationService:SetVoteDelegate` → `MatchVote:HandleRequest` → `Notify MapVote { Ok, Reason?, OptionId, MapId }` | |
| 30.35 (Results end) | lock (EndsAt or Resetting, whichever first): `Phase = "Loading"`, `WinnerOptionId`, `WinnerMapId` | the reveal |
| Resetting + idle (~1 s) | the winner's mode + map start **here** (`MatchPlaceReceiver.nextSettings`: that mode's arcade playlist, the humans here kept on their teams / balanced, bots fill the rest); the record, `MatchQueueId` etc. and the registry entry follow the mode | |
| next Intro | `vote:Clear()` → `{ Phase = "Round", Vote = nil, Source = "Match" }` | the vote screen leaves; the team-ink start wipe + the new mode line play again |

Leaving: the show's LOBBY (`UIController.MainMenuRequested`) on a vote server sends `RequestMapVote { OptionId = "Lobby" }`
(the reserved option); the server answers `Notify MatchTrip { Phase = "Leave", Hint = { Kind = "Return", FromMatchId,
Reason = "Quit" } }` (RETURNING TO LOBBY) and sends that player back `Arcade.LeaveLead` (1.6 s) later; refused while a
match is live (`LeaveRefused`, Reason `MatchLive`: QUIT MATCH works then, unchanged). Nobody left after the vote:
nothing starts (the server closes as before). The winner can't start: the match just played is tried, then everyone
goes back (`StartFailed`, with a Leave notice first).

## Design decisions (and why)

- **One RequestMapVote handler per server = RotationService's.** Net allows exactly one handler per c2s message and
  `RotationService:Init` registers `RequestMapVote` on EVERY server (also match servers and the Studio trip's lobby
  server, which turns "Match" mid-session). So MatchVote never calls `Net.Server.On` / `SetValidator`: mv-server added
  `RotationService:SetVoteDelegate(fn)` (asked through the lead 2026-10-22; fn returns true = answered here) and
  `MatchVote.live` sets it while a vote server's receiver runs, clears it at Stop. Same validator, rate limit and
  Notify MapVote answer as the lobby; refusals are reported as "Rotation.VoteRejected" (Info). Until SetVoteDelegate
  exists, `MatchVote.live` returns nil and the arcade server keeps today's trip back (nothing half-works).
- **Leave now goes through RequestMapVote** (the lead: every new c2s use goes through it; no new remote, so RemoteFuzz /
  NoClientDamage are untouched): the reserved `OptionId = "Lobby"` (`MatchVote.LEAVE`). QUIT MATCH (RequestLeaveMatch)
  is refused once a match is over (LeaveRules "MatchOver" / "NoMatch"), so the show / vote needed its own way out.
  No MapVote answer for it (so a V2 screen never reverts a splat for it); the answer is Notify MatchTrip Leave /
  LeaveRefused. On a lobby server mv-server's handler answers "Lobby" NotAnOption without a report.
- **MatchService is unchanged.** The 30.35 s Results is set by the receiver through `MatchPort:SetPhaseDurations`
  before each StartMatch (with the PrematchHold Loading on the first match), exactly like the lobby rotation's
  `SetPhaseDurations`. `stopReceiver` (Studio trip end) already clears the overrides.
- **The vote lives with the receiver.** `MatchPlaceReceiver` owns one `MatchVote` per match server and drives it from
  MatchService's phases (Results → BeginResults, Resetting → Lock, idle after Resetting → the next match, Intro → Clear).
  The next match is started from a deferred thread (StartMatch must not run inside PhaseChanged), after MatchService is
  idle (≤ 5 s wait).
- **The open-match entry follows the mode without touching MatchmakingService** (nobody owns it this build): the
  receiver builds its own `OpenMatches` registry on the same store, reads its entry once while the first match runs
  (`registry:Get`; the access code exists only there), and when the next match starts publishes it again under the
  winning mode's playlist (`OpenMatches.moved`) and closes the old one; then `OnStarted(nextRecord)` starts
  MatchmakingService's existing keeper on the new playlist (it reads `record.QueueId`), and `Admit` checks the new
  playlist too (the receiver's record is the new match's). During the results + vote the entry is gone (the keeper
  closes it at Ended), so nobody drops in then (C13).
- **Active only on a running match server**: `IsActive` default `RunService:IsRunning() and Deployment.IsMatchServer()`
  (an Edit-mode spec's receiver never votes unless it says so; the Studio trip's end stops everything). The live vote
  also stops when `ServerRole` leaves "Match" (the trip's end) and clears its delegate; a later trip's vote replaces an
  older one.
- **The client knows it is on a vote server** from the ReplicatedStorage attribute **`MatchNextVote = true`** (set by
  the receiver at Run, cleared when the vote stops). Lead: fine (2026-10-22). A Keys entry (Keys owner) may name it later;
  both sides read `Keys.MatchmakingAttributes.MatchNextVote or "MatchNextVote"`.
- **The show's LOBBY on a vote server = leave now**, wired in `MatchTripController` on `UIController.MainMenuRequested`
  (the results' LOBBY and the V1 vote's X fire it); no MatchHud change. Lead: fine (2026-10-22).
- Cleared state at the next Intro = `{ Phase = "Round", Vote = nil, RoundEndsAt = nil, Source = "Match" }`: the HUD's
  clock (`GameplayScreen.remaining`) uses RoundEndsAt only when it is a number, so it keeps the match's MatchEndsAt.

## The lead's playtest recipe (Studio trip; one player is enough)

Needs live first: mv-server's RotationService (`SetVoteDelegate` + the `{ OptionId }` validator), mv-flow's MatchHud
(keeps `RotationState` with `Source = "Match"`), mv-screen's vote screen (V2, or the V1 rollback). Without
`SetVoteDelegate` the arcade server simply keeps today's RETURNING TO LOBBY (the server log says
"RotationService:SetVoteDelegate is missing").

1. Play. Client: `PlayerScripts.Client.Controllers.LobbyController.DevBridge:Invoke("Action", "Deploy")` (SPAWN →
   Gamemodes), then `PlayerScripts.Client.Controllers.GamemodesController.DevBridge:Invoke("Press", "TeamDeathmatchCard")`
   (or `CaptureTheFlagCard` / `FreeForAllCard`). The Studio trip starts the arcade match (1 human + 7 bots on Tidewater).
2. Check: `ReplicatedStorage:GetAttribute("MatchNextVote") == true`; server
   `game.ServerScriptService.Server.Services.MatchmakingService.DevBridge:Invoke("State").Receiver` has `Voting = true`,
   `Matches = 1`, `ListedAs = "QuickTeamDeathmatch"`; the vote's own bridge exists:
   `game.ServerScriptService.Server.Services.MatchmakingService.MatchVote.DevBridge:Invoke("State")` (`Phase = "Idle"`).
   Client: `PlayerScripts.Client.Controllers.MatchTripController.DevBridge:Invoke("State")` → `VoteServer = true`.
3. End the match: admin bar `AdminController.DevBridge:Invoke("Open")`, `("Type", "time 10")`, `("Run")`, `("Close")`.
   Ended (2.6 s) → Results (now **30.35 s**): the show (MVP → bars → Top 3) and **no** RETURNING TO LOBBY.
4. T + 20.35 s: the vote opens. Server log `vote open for 10.0 s: TidewaterPlaza:CaptureTheFlag,
   TidewaterPlaza:TeamDeathmatch (replay), TidewaterPlaza:FreeForAll`; MatchVote DevBridge "State" → `Phase =
   "Voting"`, `SecondsLeft`. (Skip the rest of the show: MatchVote DevBridge `Invoke("Open")`.)
5. Vote: click a card (real mouse, hold ~120 ms), or mv-flow's `UIController.DevBridge:Invoke("VoteClick",
   "TidewaterPlaza:FreeForAll")`, or server `MatchVote.DevBridge:Invoke("Vote", { OptionId = "TidewaterPlaza:FreeForAll" })`
   (first player; `UserId` to pick another). Change it once; "State".Ballots shows the latest.
6. Lock: wait for T + 30.35 s, or admin `skip` (Results end now → Resetting → the lock), or MatchVote DevBridge
   `Invoke("Lock")` (the reveal waits for Results' end). Log `vote locked: TidewaterPlaza:FreeForAll (ballots)`.
7. The next match here: Resetting (1 s) → log `next match … here: FreeForAll on TidewaterPlaza, 1 human(s), 8 seat(s)
   (match 2 on this server)` → Loading → Intro: the vote screen leaves (state `Phase = "Round"`, no Vote), the team-ink
   wipe + the mode line "TIDEWATER PLAZA · FREE-FOR-ALL"; bots refilled (7 FFA bots); MatchmakingService DevBridge
   "State".Receiver → `Matches = 2`, `ListedAs = "QuickFreeForAll"`; `ReplicatedStorage.MatchQueueId = "QuickFreeForAll"`.
8. Leave from the vote: `time 10` again; during the show / vote press the Top 3 screen's LOBBY (or client
   `MatchTripController.DevBridge:Invoke("LeaveNow")`, or server `MatchVote.DevBridge:Invoke("Leave")`): RETURNING TO
   LOBBY at once (`Notify MatchTrip Leave`), 1.6 s later the trip back; the Studio trip ends ("the last player left the
   match (Quit): the trip ends"), Return arrival → the lobby (rotation resumed, ServerRole "Lobby", MatchVote stopped:
   "State" → `Stopped = true, StopReason = "ServerRole"`).
9. Duels unchanged: SPAWN → `Duel1v1Card` → match → `time 10` → RETURNING TO LOBBY 1.6 s before Results end (20.35 s), as
   before. Rollback check (optional): `QueueConfig.Arcade.NextMatchVote = false` → arcade matches go back like Duels.

## Pushed (Studio WIP, Edit; checksum-guarded: `tools/push_code.lua`, `tools/push_specs.lua`, one ChangeHistory recording each)

The live source had to equal the `before/` copy (it did: nothing changed between the 10-22 pull and the push), each
fetched source had to equal its `after/` copy and compile; verified after the write.

| Script | Before (bytes / checksum) | After (bytes / checksum) |
|---|---|---|
| `ServerScriptService.Server.Services.MatchmakingService.MatchVote` (NEW) | — | 40104 / 1179794522 |
| `…MatchmakingService.MatchPlaceReceiver` | 18503 / 1571158564 | 38958 / 3130067060 |
| `…MatchmakingService.OpenMatches` | 13394 / 2207414158 | 16106 / 3277655208 |
| `ReplicatedStorage.Shared.Config.QueueConfig` | 20491 / 1455756497 | 22357 / 3172140645 |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchTripController` | 33793 / 1539397120 | 39964 / 3451679245 |
| `ServerStorage.Tests.Social.MatchVote.spec` (NEW, 28 tests) | — | 34223 / 3958399818 |
| `ServerStorage.Tests.Social.OpenMatches.spec` (+2 tests) | 9974 / 1597260330 | 13881 / 828601156 |

Not changed (on purpose): `MatchService` (the 30.35 s Results goes through `MatchPort:SetPhaseDurations`, as the rotation
does), `MatchmakingService` (the keeper / Admit follow the receiver's record), `Keys` (the attribute name is a literal with
a Keys fallback), `RotationService` / `RotationRules` / `RequestSchemas` / `Types.Net` (mv-server's; consumed, live
since ~21:40 UTC: RotationService 44645 / 3571346572, RotationRules 12688 / 3537557730, RequestSchemas 6305 / 3550213110,
Types.Net 22940 / 1652015908, RotationConfig 8187 / 1813532422).

## Specs (filtered, Edit mode, FreshRequire)

| Filter | Result | Note |
|---|---|---|
| Social/MatchVote | **28 / 0** | new: config (who votes, 30.35 s), options over the arcade pool (Tidewater = 3 cards + REPLAY; a 2nd map avoids the map just played; a mode with no host drops), ballots (one per player, changeable, order, leaver dropped, only requests count), lock (EndsAt / Resetting, idempotent, tie, no votes, no vote ran), Clear, late arrival, requests (MapVote answers, V1 MapId, Lobby = leave, stopped = handed back, RotationRules' rules), the receiver (next match here with the winner, teams, attributes, record QueueId, Intro clears; Duels / no delegate = trip back; nobody left; winner fails → replay → everyone back; leave now; the registry entry follows TDM; nextTeams) |
| Social/OpenMatches | **10 / 0** | baseline 8 / 0; + `Get` / `moved`, TDM searchers join after the switch, CTF ones don't, Keep keeps it |
| Social | **284 / 0 / 7** | mm-srv's last 254 / 0 / 7 + 30 new; re-run after mv-server's push with the real `PickModeOptions` / `ResolveVoteOption` / `OptionId`: 284 / 0 / 7, MatchVote 28 / 0 |
| Match | **863 / 0 / 15** | includes Social/Match*, Match/*, MatchEnd/*, Admin/MatchCommands |
| QA | **4 / 0 / 13** | the live-only ones (RemoteFuzz, Playtest) skip in Edit |
| Loading | **127 / 0** | LoadingArrival covers MatchTripController's words |
| Menus | **170 / 0 / 2** | QueueConfig's client readers |
| Core | **243 / 0** | Loader / Contracts |

## Rollback (lightest first)

1. `QueueConfig.Arcade.NextMatchVote = false` (one line): no receiver creates a vote; every arcade server sends everyone
   back after the 20.35 s show as before (MatchNextVote unset, the client's RETURNING TO LOBBY timing as before).
2. Everything: serve this folder (`python3 tools/serve.py 8899`) and run `tools/rollback.lua` in Edit (checksum-guarded:
   restores the `before/` MatchPlaceReceiver, OpenMatches, QueueConfig, MatchTripController and OpenMatches.spec only while
   they still hold this build's code; dry run `tools/rollback_dry.lua`, checked 2026-10-22). MatchVote and
   Social/MatchVote.spec may stay (nothing requires MatchVote then; its spec still passes) or be deleted by hand.

## For the others

- **mv-server** (done, thanks): `SetVoteDelegate` + the `{ OptionId }` validator are what this needs. RemoteFuzz is yours:
  no new remote from me; `{ OptionId = "Lobby" }` is a valid payload (leave now on a vote server, NotAnOption on a lobby).
- **mv-flow**: keep `RotationState` on a match server when `Source == "Match"`; the sequence there is Voting → Loading
  (WinnerOptionId) → `Phase = "Round"` with no Vote and no RoundEndsAt at the next Intro. The show's LOBBY already fires
  `UIController.MainMenuRequested`; MatchTripController turns it into leave now on a vote server (also the V1 vote's X), so
  MatchHud needs nothing for it. Please check MatchHud / RoundEnd across TWO matches on one match server (the show, the
  podium hold and the HUD of the second match: `_dismissedResults` and similar per-match state were never exercised
  without a server change before).
- **mv-screen**: a vote server never sends a MapVote answer for "Lobby" (only MatchTrip Leave / LeaveRefused). Answers
  carry `OptionId` (resolved) and `MapId` (the option's map).
- **lead**: Keys may add `MatchmakingAttributes.MatchNextVote = "MatchNextVote"` (both sides read Keys first). The
  receiver logs under the "MatchmakingService" tag (`next match … here`, `vote open …`, `vote locked …`).

## Live checks owed (only a playtest / a published test can show them)

- The whole Studio-trip loop (recipe above): vote opens at T + 20.35 on the client, ballots answered, lock at 30.35, the
  next match starts here with the winner + refilled bots, the vote leaves at its Intro, the second match's HUD / show, a
  third match, leave now from the show (RETURNING TO LOBBY → trip back → lobby).
- The MatchVote DevBridge from the Server datamodel (execute_luau Server → `MatchVote.DevBridge:Invoke`).
- Published two-server test: the open-match entry under the new playlist with live MemoryStore (a TDM late joiner
  teleports into match 2 with the original access code), leave now's real TeleportAsync, a player's reconnect into a
  later match (not supported: the reconnect records are forgotten at each MatchEnded and not re-made).
