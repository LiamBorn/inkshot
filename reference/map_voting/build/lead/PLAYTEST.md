# Map Voting — playtests (lead)

## 1. Server-side playtest, 2026-10-22 22:08–22:22 UTC (Studio in the background, screen locked)

The client drew 0 frames (viewport 1 × 1, 61 heartbeats/s), so the loading screen and the HUD's show step never ran
(MatchHud `Shown` stayed empty). Everything below was driven and read on the **server** through the DevBridges
(RotationService `EndRound` / `Vote` / `Deploy` / `State`, MatchmakingService `Queue` / `Skip` / `Form` / `State`,
MatchmakingService.MatchVote `State` / `Vote` / `Leave`) and the Studio log. Client-side checks are in §2 (owed).

### Lobby rotation (D2, D3, D5, D14, D19 server side)

| Round end | Cards (in order) | Ballots | Result |
|---|---|---|---|
| TDM on Tidewater | TestingMap:CTF · TidewaterPlaza:TDM (REPLAY) · TestingMap:FFA | none (2 test ballots for a card not offered: refused `NotAnOption`) | server pick TestingMap:FFA → FFA round, 8 bots in one pool (team 0) |
| FFA on TestingMap | TidewaterPlaza:CTF · TidewaterPlaza:TDM · TestingMap:FFA (REPLAY) | me → TDM, stand-in 9001 → TDM, 9002 → CTF; then 9002 → FFA and me by MapId "TestingMap" → resolved TestingMap:FFA | FFA 2 – TDM 1 → TestingMap:FFA; a ballot after the lock → `NotVoting` |
| FFA on TestingMap | — | — | (third round, used for the queue test) TidewaterPlaza:CTF |

- Timeline: EndRound → Results 2.6–3.1 s → the vote opens at +23.1 s (the 20.35 s show) → locks 10 s later → Loading
  → the winner's round at +35.3 s.
- REPLAY: the mode just played keeps its map; the other modes take the other map.
- FFA in the rotation (D3): 8 combatants in one pool; a deploy (RotationService `Deploy`) joined it, a bot stepped out
  (7 bots + the player), the player spawned on TestingMap.

### Arcade match server (D1, D22, leave now)

| Step | Result |
|---|---|
| Queue QuickCaptureTheFlag + Form | Studio trip: ServerRole "Match", receiver Started, ListedAs QuickCaptureTheFlag, MatchNextVote = true |
| Match 1 ended | Results → `vote open for 10.0 s: TidewaterPlaza:CaptureTheFlag (replay), TidewaterPlaza:TeamDeathmatch, TidewaterPlaza:FreeForAll` 20.38 s after Results |
| Ballot FFA (MatchVote `Vote`) | Ok; `vote locked: TidewaterPlaza:FreeForAll (ballots)` |
| Match 2 | `next match … here: FreeForAll on TidewaterPlaza, 1 human(s), 8 seat(s) (match 2 on this server)`; 7 bots filled; receiver Matches 2, ListedAs **QuickFreeForAll**, MatchQueueId QuickFreeForAll (D22) |
| Match 2 ended, no ballots | cards CTF · TDM · FFA (REPLAY) → server pick FFA → match 3 |
| Match 3 ended, MatchVote `Leave` | the trip ends (Quit), ServerRole back to "Lobby", MatchVote Stopped |
| (first attempt) `{ OptionId = "Lobby" }` during the vote | `user … leaves from the vote: back to a lobby in 1.6 s` → the Studio trip ends → rotation back on, MatchVote stopped (ServerRole) |

Server log clean of vote errors (only avatar Wrap-deformer warnings and one unrelated asset fetch).
Studio test profile: rounds paid XP / coins (e.g. a draw +600 XP, +100 coins); nothing spent.

## 2. On-screen playtest, 2026-10-23 08:04–08:16 local (Studio in front, 16 fps, caffeinate holding the display)

Captures in `../captures/playtest/` (`vote_sequence.jpg` = open → ballots → last 3 s → reveal).

| Check | Result |
|---|---|
| Round player: the show, then the vote | Top 3 podium (01), the vote splats on over the blurred podium (D6) at Results + 20.4 s: VOTING, three cards with the real map pictures, REPLAY! on the mode just played, droplets (03) |
| A ballot + a crowd | DevBridge `VoteClick TidewaterPlaza:TeamDeathmatch` → my splat with the lavender ring, the card framed white; six stand-in voters (RotationService `Vote` Fake) land as white splats with headshots and jostle (04); the bar fills from the middle; the last 3 s pulse (05) |
| Lock + reveal | VOTING → NEXT!, the winner (TDM, 4 votes) grows with a lavender goo burst, the others dim; on a lobby server the lobby view comes back behind it (06); the winner's mode + map start next |
| Lobby player (D4) | not pulled in: the lobby stays, Gamemodes reads **Vote** with the seconds (07); pressing it opens the vote over the lobby with the 8 px blur (08); a click outside the panel closes it; Vote reopens it (10) |
| Keys 1 / 2 / 3 | not testable here: Studio's simulated key presses don't reach the game for number keys (same finding as mv-screen); the key path is covered by Hud/MapVotingScreenV2 `_key` cases |
| Gamepad B / Esc | inconclusive (the 10 s vote ended before the simulated ButtonB landed); covered by the spec's `_key("Back")` |
| **Found + fixed** | a picture shown for the first time landed blank and filled in ~1 s later (02, 08: the Testing Map cards on their first vote). Fix: MapVotingScreenV2 preloads every MapPictures image at bind (live games only; 101097 / 2303555560); Hud/MapVotingScreenV2 20/0, HudScreens 43/0, Vote 24/0, VoterIcons 5/0 |
| Arcade server on screen | started (Quick TDM via MatchmakingService `Queue` / `Skip` / `Form`, the match ended at 08:16), but the playtest was stopped from Studio before the vote opened; the arcade vote's server side passed in §1 |

Not checked on screen: a phone (Studio's device emulator is a manual setting; the 11-size layout probe covers the
layout, iPhone SE cards ≈ 73 px tall) and a real gamepad.
