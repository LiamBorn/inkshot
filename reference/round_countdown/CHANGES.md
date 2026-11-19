# Round countdown (2026-11-08)

The user: "Make it so that when a player first loads into the round they have 10 seconds till the round starts it'll give
all players plenty of time to select their loadout. Also add a count down UI on the screen so players can see how much
longer till the round starts".

**In WIP Studio. Not published.**

## How it behaves

1. A match forms and the players teleport to a match server (or the Studio trip). When the roster is in, `StartMatch`
   runs with Loading held open for 30.5 s (the 20 s wait + 10 s + the 0.5 s lock lead).
2. Each client sends `MatchLoadedIn` when its arrival screen reveals the world, the moment the loadout opens
   (`MatchTripController.arrived`). Until everyone here has, the screen shows the ring and WAITING FOR PLAYERS.
3. When everyone here has loaded in, or 20 s have passed (a slow or stuck player can't hold the others), the receiver cuts
   Loading to 10.5 s (`SkipPhase`) and the screen counts 10 ... 1 (ROUND STARTS IN). A player who left doesn't count.
4. At 0 the loadout locks (`EquipController.PrematchLead`), Intro starts 0.5 s later and everyone spawns.

It applies to the **first start on a match server**. Later rounds of a Duel, a vote server's next match, a drop-in into a
running match and the lobby rotation are unchanged.

## The UI

`StarterGui.UI.EquipScreen.Screen.Board.Content.Countdown { Phone (UIScale), Ring, Number { Shadow, Text }, Caption }`,
editable in Studio, every anchor 0.5, 0.5, all in scale. The look is the user's own Figma "Countdown" 965:1805 (Gameplay
Polishing) at 0.8: the mint ring (965:1807: 10 px stroke at 50 %, blur 10; `art/ring.png`, rbxassetid://85213021442213,
white and tinted) and a white Fredoka number with a dark outline and a hard shadow.

Position: bottom centre (960.5, 920), phones (1112, 930). The top is taken by the mode line and the title; a match
server has no PLAY or SPAWN at the bottom. Motion: the number pops x1.3 -> 1 in 0.2 s on every second (x1.5 for the last
three), the ring pulses x1.08; number and ring turn #FF5A4F for the last three seconds. Numbers: `EquipViewV5.Motion`,
`CountdownLast`, `CountdownLastColor`.

## Rollback

`QueueConfig.Matchmaking.RoundCountdown = 0`: PrematchHold as before, no number. No other change needed.

## Code

Every exact edit is in `edits.json` (file + old / new strings), the template builder in `template_countdown.lua`, the spec
edits in `spec_edits.lua`. Local copies of the Equip scripts: `reference/game_loadout/build/code/`.

| Script | Change | Bytes | Checksum |
|---|---|---|---|
| ReplicatedStorage.Shared.Networking.Remotes | + MatchLoadedIn | 16173 | 3043506488 |
| ReplicatedStorage.Shared.Types.Keys | + RoundCountdown | 19942 | 2435065772 |
| ReplicatedStorage.Shared.Config.QueueConfig | + RoundCountdown 10, Wait 20, Lead 0.5 | 28474 | 2804924372 |
| ReplicatedStorage.Shared.Config.SecurityConfig | MatchLoadedIn allowed while ignored | 17830 | 1549596653 |
| MatchmakingService.MatchPort | + SkipPhase | 10729 | 3894641498 |
| MatchmakingService.MatchPlaceReceiver | the countdown | 67093 | 191619274 |
| Services.MatchmakingService | options, MatchLoadedIn handler | 72703 | 3799202166 |
| Controllers.MatchTripController | sends MatchLoadedIn | 47668 | 2972969455 |
| Controllers.EquipController | roundCountdown, view:Countdown | 64909 | 3845528662 |
| EquipController.EquipViewV5 | :Countdown | 52986 | 4172808337 |
| Tests.Social.Teleport.spec | + 4 cases | 34230 | 2729925417 |
| Tests.QA.Integration.RemoteFuzz.spec | + MatchLoadedIn | 26048 | 1839076478 |
| Tests.Equip.EquipViewV5.spec | + 4 cases | 43133 | 499806090 |

## Checks

- Device check at 11 sizes (iPhone SE to 4K, two rows of cards, count running): nothing off screen; on phones the number is
  32 px, the caption 12 px; with two rows on a phone only the ring picture's transparent margin meets RANDOM.
- Studio trip, screen locked (nothing drawn, no reveal): Waiting at Loading start, the 20 s wait ran out, Running, 10.4 s
  later Intro, 4.2 s later Playing. Attribute gone at Intro.
- Studio trip with the real remote (`MatchLoadedIn` fired by the client, the loadout opened by the Prematch preview):
  Waiting and WAITING FOR PLAYERS, then Running 0.05 s after the message; the number read 10, 9 ... 1 about 1.00 s apart;
  phase Intro 10.56 s after the message.
- **On screen, a real Studio trip (15 fps):** the arrival screen revealed at 14.29 s, the frame opened and `MatchLoadedIn` went at once, Running 0.05 s later, the number showed 10 at 14.53 s and 1 at 23.35 s, about 1 s apart; the frame locked at 24.31 s (10.0 s after the reveal); Intro at 25.28 s, Playing at 29.07 s. No client errors. `captures/01_live_countdown_8.jpg`; the red last three seconds: `captures/02_preview_last_three_red.jpg`.
- Specs: Equip 221 passed, 0 failed; Teleport 63 passed, 0 failed; Social 454 passed, 0 failed, 7 skipped; Security 83 passed, 3 skipped; Loading 132 passed; RemoteFuzz 1 passed, 1 skipped. Full suite (before a last one-line guard in `:Countdown`; Equip and Teleport re-run after it): 8019 passed, 7 failed, 94 skipped. The 7, none from this change: TestingMap validation, LobbyDrips and LobbySpawnShine x2 (known), Data/ItemRarity's match HUD gradient, two Hud/HudScreens CombatText Pop cases (the last three also failed earlier the same day).

## Not seen

- A published two-player match (the wait for a slower player): covered by specs only.
