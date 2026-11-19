# Live audit #2: the round-end LOBBY button on a live Duel server (2026-11-06)

Source: `../../FINDINGS.md` #2 and `../../server_roles_matchmaking.md` §1.1.

## The button
- **Top 3 show (live):** `StarterGui.UI.Top5PlayersScreen` (attribute `Version = "Top3"`).
  The `Top5PlayersScreen` dispatcher hands it to `MatchHud.Screens.Top3Screen`, whose `Screen.LobbyBtn` calls `onLobby`.
- **Old results (still bound):** `StarterGui.UI.ResultsScreen.Screen.Board.LobbyBtn` (`ResultsScreen`). The V1 vote's X
  goes the same way.
- **The path:** both call `MatchHud._lobby`. It marks the results dismissed, then calls `OnLobby`, which fires
  `UIController.MainMenuRequested`.

## Cause
On a live match server (a reserved server, `ServerRole = "Match"`), `MainMenuRequested` had three listeners, and none
of them acted on a Duel:
1. `Menus:MainMenu` returns at once in settings-only mode (`Menus:1773-1776`).
2. LobbyController is off (`LobbyController:200`), so its MainMenuRequested → LobbyRequested hookup never connects.
3. `MatchTripController.leaveNow` acted only on an arcade **vote** server (`not voteServer()`).

The server side had no way out after the match either:
- `RequestLeaveMatch` refuses `MatchOver` in Ended / Results.
- `RequestMapVote { OptionId = "Lobby" }` reaches the receiver's `Leave` only through MatchVote's delegate, which
  exists only on vote servers. A Duel answered `NotAnOption`.

So on a Duel, LOBBY only hid the show. The player stood on the bare map until the automatic trip back at
Resetting + ReturnDelay (up to ~18 s). Studio's trip keeps the lobby client, so LobbyController showed the lobby at once
and the bug never showed there.

## Fix (no new remote)
- **Client: `MatchTripController`.** A pure `leaveRoute(view)` decides:
  - `"Vote"` on an arcade vote server: unchanged (send the request, wait for the server's Leave).
  - `"Return"` on any other match server where LobbyController's keys (`"Inkwave.Lobby"`) are not bound, which means a
    live match server. It shows RETURNING TO LOBBY at once (`showReturn`) and sends the same
    `RequestMapVote { OptionId = "Lobby" }`.
  - Nothing on a lobby server or in Studio's trip (the lobby's keys are bound: LobbyController shows the lobby, as
    before), while a match is live, when RETURNING TO LOBBY is already up, or when the module is switched off.
  - The cover is always right on a Duel server: that server sends everyone back after the show anyway. A failed send
    still covers, and `ReturnGiveUp` (25 s) still hides a cover whose trip never comes.
  - `Inspect()` gains `LobbyKeys` and `LeaveRoute`.
  - Spec seams: `_leaveNow(effects)` and `_lobbyKeysBound`.
- **Server: `RotationService`.** It owns the one `RequestMapVote` handler. The vote delegate still answers first.
  Without one, `"Lobby"` now goes to the new pure module **`RotationService.MatchLeave`**:
  - On a match server with a receiver (`MatchmakingService:GetMatchReceiver()`, required lazily at the request), it
    calls `receiver:Leave(player)`, the same call MatchVote makes.
    - The receiver sends Notify MatchTrip Leave, then the trip back `LeaveLead` (1.6 s) later (Reason `"Quit"`).
    - Refusals are answered Notify MatchTrip LeaveRefused with no security report: `MatchLive`, `Returning` (the
      server already sends everyone back), `NotInMatch`, `NotStarted`, `Failed`.
  - A lobby server, or no receiver: `NotAnOption`, as before.
- **Harmless when the server is already sending everyone back:**
  - On the client, RETURNING TO LOBBY already up means no request.
  - On the server, after `ReturnAll` the answer is `Returning`. A leave that is still pending when `ReturnAll` runs
    finds the player in `sentBack` and sends nothing. A repeat press is answered `NotInMatch`.
- **Security:** `RequestMapVote` keeps its validator, rate limit (burst 5, 2 / s) and RemoteFuzz template. Nothing
  new reaches Damage / Respawn / SpawnService.
- **Not touched:** Menus, MatchHud, Top3Screen, LobbyController, MatchmakingService, MatchPlaceReceiver, MatchVote,
  SecurityConfig.

## Files (checksum = (h*31+byte) mod 2^32)
| Script | Before | After |
|---|---|---|
| StarterPlayer…Controllers.MatchTripController | 714118507 (40097 B) | 2482626993 (44437 B) |
| ServerScriptService.Server.Services.RotationService | 3571346572 (44645 B) | 789158354 (46286 B) |
| ServerScriptService.Server.Services.RotationService.MatchLeave (new) | — | 3326374444 (3239 B) |
| ServerStorage.Tests.MatchEnd.MatchServerLobby.spec (new) | — | 3606952528 (20291 B) |

- Copies are in `before/` and `after/`, with diffs `mtc.diff` and `rotation.diff`.
- `tools/fromlog.py` rebuilds a script that Studio printed as hex into its log. HttpService to this Mac is still
  blocked.
- `tools/checksum.py` prints the checksums.

## Specs
Filtered runs only, in Edit mode, at 03:05–03:08 UTC 11-07. All passed:

| Filter | Result |
|---|---|
| MatchEnd/MatchServerLobby (new) | 11 / 0 |
| Social/MatchVote | 28 / 0 |
| Loading/LoadingArrival | 29 / 0 |
| Menus/SettingsInMatch | 8 / 0 |
| Rotation/RotationGuards | 9 / 0 |
| UIKit/Contracts | 12 / 0 |
| Rotation/RotationMachine | 49 / 0 |
| Rotation/RotationRules | 20 / 0 |
| Social/StudioTrip | 12 / 0 |
| Hud/LobbyLeave | 4 / 0 |
| MatchEnd/Top3Screen | 33 / 0 |

- **How the spec simulates the role:** the client half goes through `leaveRoute` views and `_leaveNow` with stand-in
  effects, plus a stand-in `Inkwave.Lobby` binding. The server half uses a real Duel MatchPlaceReceiver on fakes, with
  MatchLeave's hooks saying "match server".
- **Timing:** a peer's playtest (02:59–03:04 UTC) ran after the code push and before the spec existed. The pushed
  checksums were rechecked after it ended.

## Rollback
- Paste `before/MatchTripController.lua` and `before/RotationService.lua` back. Check the after-checksum first.
- Delete `RotationService.MatchLeave` and the spec.
- A client-only rollback is possible: with the old MatchTripController, the server half is unused (only the client
  sends "Lobby" outside a vote).

## Live check (for the lead's playtest)
**Studio, simulating a live match server** (the lead's way, as with today's Settings-key fix):
1. Start a playtest and close the bundle card:
   `LobbyController.DevBridge:Invoke("Press", { Screen = "MonetizationPackScreen", Path = "Screen.Bundle.CloseBtn" })`.
2. Start a duel:
   - `MatchmakingController.DevBridge:Invoke("Join", "Duels1v1")`;
   - add 12 s for the real-player wait, or use the server DevBridge `Skip { Seconds = 12 }`.
   - It is a Studio trip into a bot duel.
3. On the **Client** datamodel, once deployed:
   `game:GetService("ContextActionService"):UnbindAction("Inkwave.Lobby")`. LobbyController's keys are gone, so
   MatchTripController takes the live match-server path.
   - Check `trip:Invoke("State")`, where
     `trip = game.Players.LocalPlayer.PlayerScripts.Client.Controllers.MatchTripController.DevBridge`.
   - Expect `MatchServer = true`, `InMatch = true`, `VoteServer = false`, `LobbyKeys = false`, and `LeaveRoute = nil`
     while the match is live.
4. End the round with the admin bar: `time 10`.
5. During Results, wait for the Top 3 LOBBY (`PlayerGui.Top5PlayersScreen.Screen.LobbyBtn` visible) and click it.
   - `trip:Invoke("LeaveNow")` is the same call minus MatchHud's dismiss.
6. **Expect:**
   - RETURNING TO LOBBY covers within a frame or two.
   - `State()` shows `ReturnShown = true`, and its `Log` has `leave now asked (Return)` and `returning`.
   - The Server output has `user <id> leaves from the vote: back to a lobby in 1.6 s`.
   - About 1.6 s later the Studio trip's Return arrival plays, long before the show would have ended (20.35 s).
   - In Studio, LobbyController's own MainMenuRequested hookup still runs, so the lobby also appears under the cover.
     That is Studio-only.
7. **Negative checks:**
   - Without the `UnbindAction` (a plain Studio trip): LOBBY shows the lobby at once, `State().LeaveAsked = false`, and
     no request is sent (unchanged).
   - An arcade vote server (Quick TDM / CTF / FFA) is unchanged.
   - Pressing twice is harmless.

**Published:**
1. Play a Duel (Duels1v1) to the end and press LOBBY on the Top 3 show.
2. Expect RETURNING TO LOBBY at once and the lobby a few seconds later (1.6 s plus the teleport), instead of ~18 s on
   the empty map.
3. F9 → Server should show the "leaves from the vote … 1.6 s" line.

## Notes / follow-ups (not done here)
- The receiver logs "user N leaves from the vote: back to a lobby in 1.6 s" for a Duel leave too
  (MatchPlaceReceiver, the lead's file). It is only a wording issue.
- The L key during Results on a match server still goes to `RequestLeaveMatch` (refused `MatchOver`). It could call the
  same leave if wanted (MatchHud).
- FINDINGS #5 (SecurityConfig `Ignore.Allowed`): `RequestMapVote` is also what LOBBY now uses on Duels, so a player at
  the Ignore level could still not leave early. They still go back with everyone at the show's end.

---

# Round 2: L after the match (2026-11-06)
The lead's playtest verified round 1 (LOBBY pressed 2 s into Results: RETURNING TO LOBBY +0.02 s, in the lobby +2.97 s).
Since then the lead has also:
- added `RequestMapVote` and `RequestLeaveMatch` to SecurityConfig `Ignore.Allowed` (FINDINGS #5);
- reworded the receiver's log line to "user N leaves after the match (LOBBY)".

## Cause
- The HUD's own leave is `MatchHud:PressLobby`. It is reached by L (`_hookLobbyKey`, after the death screen's LOBBY
  says no) and by a click or tap on the Final HUD's Lobby hint (`hudNewActions.Lobby`).
- PressLobby builds `RequestLeaveMatch` through `LobbyLeave` / `QuitModel`. Once the match is over, Ended / Results
  are not quittable: the row refuses "NoMatch" without sending, and the server would refuse `MatchOver` anyway.
- During the show the HUD is hidden, so PressLobby's HUD-shown gate returned before even that.
- Result: after the match on a live Duel server, L did nothing.
- The pad has no HUD Lobby key; pad Y is the death screen's LOBBY only. The death card's LOBBY is hidden once the match
  is over (`LobbyAllowed` uses the same QuitModel rule), so the hint tap and L are the after-match entry points.

## Fix
- **MatchTripController.** A new pure `hudLeaveRoute(view)` decides what the HUD's leave does:
  - `"Leave"` when a match just ended here (the new view field `AfterMatch`: phase Ended / Results / Resetting) and
    `leaveRoute` would leave. On a Duel that means RETURNING TO LOBBY + `RequestMapVote "Lobby"`; on an arcade vote
    server, the vote's leave.
  - `"Done"` when RETURNING TO LOBBY is already up. The press is taken and nothing more is sent.
  - `nil` (not taken) otherwise:
    - during a live match;
    - in the wait before a match (Lobby / Waiting). That phase is "over" for `leaveRoute` too, but the server would
      refuse `NotStarted` under the arrival screen, so it is left out on purpose.
    - on a lobby server;
    - in Studio's trip (the lobby's keys are bound);
    - when the module is switched off.
  - It is exposed as `:LeaveAfterMatch()`.
  - It is also a DevBridge command, `"LeaveAfterMatch"`.
  - `Inspect()` gains `HudLeaveRoute`.
  - Spec seam: `_leaveAfterMatch(effects)`.
- **MatchHud.** A new `MatchHud.leaveAfterMatch(sourceKind, hook)`:
  - It works on live presses only.
  - It looks MatchTripController up at the press with `optionalModule`, never at load, because MatchTripController
    requires UiScreens.
  - `options.LeaveAfterMatch` stands in for MatchTripController in specs.
  - `PressLobby` asks it first, before the HUD-shown gate, so L works over the round-end show. When it is not taken,
    the press continues exactly as before: `LobbyLeave` → `RequestLeaveMatch` with its lock.
  - The L handler, the Lobby hint and the death screen's LOBBY are unchanged.
- **Unchanged:**
  - **A live match:** L / QUIT MATCH, RequestLeaveMatch and the 5 s InCombat lock on lobby servers. Match servers set no
    lock (`MatchHud.leaveLock`), as before.
  - **Lobby servers and Studio's trip.**
  - **The server side:** round 1's RotationService.MatchLeave is reused. No new remote.

## Files (checksum (h*31+byte) mod 2^32)
| Script | Before | After |
|---|---|---|
| StarterPlayer…Controllers.MatchTripController | 2482626993 (44437 B) | 1186541244 (47428 B) |
| StarterPlayer…Controllers.UIController.MatchHud | 2572131781 (149100 B) | 3588279555 (151199 B) |
| ServerStorage.Tests.MatchEnd.MatchServerLobbyKey.spec (new) | — | 118465120 (8971 B) |

Copies are in `round2/before/` and `round2/after/`, with diffs `round2/mtc.diff` and `round2/matchhud.diff`.

## Specs
Filtered runs only, in Edit mode on Studio d80832c9. All passed:

| Filter | Result | Note |
|---|---|---|
| MatchEnd/MatchServerLobby | 16 / 0 | 11 round 1 + 5 new in MatchServerLobbyKey |
| Hud/LobbyLeave | 4 / 0 | |
| Hud/DeathLeave | 9 / 0 | |
| Loading/LoadingArrival | 29 / 0 | |
| Menus/QuitMatch | 11 / 0 | |
| KeyBindsRuntime | 10 / 0 | |
| Hud/HudScreens | 37 / 0 | |
| Hud/SplattedScreenV2 | 31 / 0 | |

## Studio check (no playtest run here; for the lead)
1. Studio trip into a duel: `MatchmakingController.DevBridge:Invoke("Join", "Duels1v1")`, plus 12 s or the server
   `Skip`.
2. On the Client:
   - Run `game:GetService("ContextActionService"):UnbindAction("Inkwave.Lobby")`.
   - Set `trip = game.Players.LocalPlayer.PlayerScripts.Client.Controllers.MatchTripController.DevBridge`.
3. **During the match:** press L (a real key: `user_keyboard_input` "L").
   - It must behave as today: a RequestLeaveMatch quit, back through the server's Quit.
   - `trip:Invoke("State").HudLeaveRoute` should be `nil`.
   - Rejoin for the next step.
4. End the round with the admin `time 10`. In Ended or Results, `State().HudLeaveRoute` should be `"Leave"`.
5. Press L, with or without the show on screen.
6. **Expect:**
   - RETURNING TO LOBBY at once;
   - `State()` showing `ReturnShown = true`, with Log lines `lobby key after the match`, `leave now asked (Return)` and
     `returning`;
   - the server log line "user N leaves after the match (LOBBY)";
   - the Studio Return arrival about 1.6 s later.
   - A second L does nothing (`HudLeaveRoute = "Done"`).
   - `trip:Invoke("LeaveAfterMatch")` is the same call without the key.
7. **Negative:** skip step 2's `UnbindAction`. L after the match then behaves as today: nothing is sent, and
   `HudLeaveRoute` is `nil` (Studio's trip unchanged).
8. **Published:** in a Duel, press L during the Top 3 show. The result should match pressing LOBBY.
