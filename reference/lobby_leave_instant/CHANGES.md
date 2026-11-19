# Lobby [L]: one press leaves (WIP place, 2026-10-11)

## The user's request

> The Leave - L should be instant once u pressed to be able to go to lobby not to double click it.

Follows `reference/lobby_button/CHANGES.md` (the "Lobby [L]" row above Settings, built earlier the same day).

## Root cause

It was by design. `MatchHud.Models.LobbyLeave` had a confirm step:

- the first press went Idle -> **Armed** ("Leave?", yellow, `LobbyLeave.ConfirmTime` = 3 s) and sent nothing;
- only a second press within those 3 s sent `RequestLeaveMatch`.

## What changed

**One press of L (or a click/tap on the row's Hit button) sends `RequestLeaveMatch` at once.** The row reads
"Leaving..." and the key cap bumps. The confirm step, the Armed stage/tone, the yellow "Leave?" and `ConfirmTime` are gone.

Kept:
- One request at a time: presses while a request is out, or after the server said Ok, do nothing.
- The server's answer on the row:
  - Ok: "Leaving..." until the HUD goes.
  - **InCombat** (hit in the last 5 s, `QUIT_COMBAT_LOCK`): **"In combat"** in red for 2 s (`RefusedHold`), with the
    error sound and a cap bump.
  - Any other refusal, or no answer after 6 s (`QuitModel.Timeout`): "Can't now" in red.
- A press while a refusal still shows asks the server again (the fight may be over).

New, because one press per request makes spamming easy: the server's `RequestLeaveMatch` rate limit (Remotes: Burst 2,
0.2/s per player) drops an over-limit request **with no answer**. With mashing, that would have shown "Leaving..." for 6 s and
then "Can't now". The model now keeps a copy of that token bucket (`LobbyLeave.Burst` / `PerSecond`, read from
`Remotes.RequestLeaveMatch.RateLimit`, plus `Margin` = 0.25 s of refill for the trip to the server). A press with no budget
left reads **"Wait a sec"** (reason `RateLimited`) at once and sends nothing. `Reset()` (the HUD hid) keeps the budget,
because the server's bucket belongs to the player. In practice: two quick tries, then one every 5 s. A first press in a
match always has the budget.

## The trip to the lobby (second part of the task)

Read the whole accepted path for real waits. **There is none in code:**

- Server, all synchronous in the one remote handler, in one server frame:
  `Net` dispatch (direction, rate, schema, security admission: drop-only, never a delay)
  -> `MatchService:HandleLeaveRequest` -> `MatchService:LeaveMatch` -> `MatchMachine.LeaveMatch`
  (`LeaveRules.check` incl. `_inCombat`, mode `OnPlayerLeft`, `env.Bench` = SetHeld + SetState Dead + `DespawnCharacter`,
  all synchronous) -> `_participantLeft` -> `MatchService.ParticipantLeft` -> `RotationMachine.HandleParticipantLeft`
  (`SetDeployed(false)` = the `Deployed` player attribute, then `RotationStateChanged` to the player) -> back in the
  handler, `Notify LeftMatch`. No `task.wait`, no `task.delay` and no deferred step on this path.
- Client: the `Deployed` attribute change -> `LobbyController` dispatches `{ Kind = "Deployed" }` ->
  `LobbyFlow.onDeployed` (Deploy Idle, back to the lobby stack) -> `apply` in the same frame:
  `LobbyView:Start` (lobby camera, no tween), `UIController:SetHudVisible(false)`, `UiScreens:Show(LobbyScreen)`.
  There is no cover transition on the way out. The only animations are the screen fades from `ScreenPolicy`
  (GameplayHUDScreen out in 0.14 s, LobbyScreen in in 0.18 s) and the lobby's cosmetic entrance (`PlayIntro`),
  which plays over a screen that is already up.
- MatchHud gets the Notify straight from the Bindings callback (`_onEvent`), not from a queue drained by Step.

So the ~8 s answer seen in the earlier playtest was not a code wait. It is consistent with Studio being throttled in the
background (RenderStepped stops and the client crawls; the HUD clock `MatchHud._now` only advances in Step). It was never
measured, so the live check below measures it.

## Scripts

Checksums use `(h*31 + byte) mod 2^32` over the source. Local copies are in `code/`.

| Script | Before | After |
|---|---|---|
| ...UIController.MatchHud.Models.LobbyLeave | 799584048 | 2138916268 |
| ...UIController.MatchHud | 3499228147 | 1013186954 |
| ...UIController.MatchHud.Screens.GameplayScreen | 736989354 | 1148586155 |
| ServerStorage.Tests.Hud.LobbyLeave.spec | 2708210678 | 3694244831 |
| ServerStorage.Tests.Hud.HudScreens.spec | 1851053822 | 1602233663 |

MatchHud's "After" is the source right after these edits. Minutes later another session (the respawn fix) edited
MatchHud too: the live checksum was 137596384 at hand-over, with these hunks still in place (checked) and compiling.

Edits (all small exact-string edits on the live sources; the before/after diffs of MatchHud and GameplayScreen are only these):
- `LobbyLeave`: header doc; Stage/Tone without "Armed"; `ConfirmTime` removed; `Burst`/`PerSecond`/`Margin` and
  `Tokens`/`TokensAt` (the rate budget); `press` sends at once (NoMatch check, then the budget); `step` lost the Armed
  branch; `label` lost "Leave?" and gained "Wait a sec" (RateLimited).
- `MatchHud` (hot file): header doc lines ~70-75, the `_lobbyLeave` field comment, the `PressLobby` doc comment, and
  in `PressLobby` the `Armed` branch (`Click` sound + `remember "lobby:armed"`) was removed. L handling (`_hookLobbyKey`),
  the Hit wiring, Step and the Notify branch are unchanged.
- `GameplayScreen` (hot file): header line ~42; `SetLobby` doc; colour `Refused` red else white (no Armed yellow); the
  key cap now bumps on Busy (the press) or Refused (was Armed or Refused). `YELLOW` stays (used elsewhere).
- `HudScreens.spec`: the SetLobby check writes "Leaving..." / Busy (white) instead of "Leave?" / Armed (yellow).
- `LobbyLeave.spec`: rewritten for one press: send at once, one at a time, refusals (InCombat / other / no reason),
  asking again during a refusal, the rate budget (Wait a sec, Reset keeps it, refill), a 60 s L-mash simulated against
  the server's real `RateLimiter` with 0.05-0.21 s trips (no request is ever dropped), NoMatch / foreign answers /
  timeout.

Unchanged on purpose: `QuitModel` (the QUIT MATCH menu path shares it), `Menus`, `LeaveRules`, `MatchMachine`,
`MatchService`, `RotationService`, `Remotes` (the rate limit), `LobbyController`.

## Rollback

Restore the five `code/*.before.lua` sources (check each live checksum against the "After" column first, since
another session may have edited MatchHud / GameplayScreen / HudScreens.spec since then; if it changed, revert only the
hunks listed above).

## Checks

- Targeted specs (Edit mode): Hud/LobbyLeave 4/0/0, Hud/HudScreens 39/0/0, Hud/HudData 12/0/0, Hud/HudCues 18/0/0,
  Hud/HudRedesignAim 11/0/0, Hud/Leaderboard 12/0/0, Menus/Quit 11/0/0. MatchHud, GameplayScreen and LobbyLeave compile.
- Live (owed: no playtest was started, other sessions were working in Edit mode):
  1. Deploy into a round, wait 6+ s without being hit, press **L once**: "Leaving..." immediately, the lobby comes back.
     Measure: on the Client, before pressing, connect `LocalPlayer:GetAttributeChangedSignal("Deployed")` and
     `UserInputService.InputBegan` (L) and write `os.clock()` deltas to PlayerGui attributes. Expect well under 1 s
     with Studio in front.
  2. Get hit (a bot, or `DamageService:ApplyDamage` from a temp server Script), press L within 5 s: "In combat" red
     for 2 s, still deployed. Press again after 5 s with no hit: it leaves.
  3. Mash L while being hit: "In combat", "In combat", then "Wait a sec". On the server,
     `SecurityService:GetViolationCount(player, "Net.RateLimit")` does not grow (read it from a temp server Script).
  4. Click the row with a free cursor: leaves in one click. Redeploy with SPAWN: back in the same round.
  5. The QUIT MATCH menu path is untouched (QuitModel unchanged).
