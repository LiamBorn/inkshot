# mv-flow — Map Voting client flow (2026-10-22)

Helper **mv-flow** under `../CONTRACT.md` ("Client flow (mv-flow)"; PLAN.md §2, §5, §9 B9–B11, §11 X1, §14, §16 D1 / D4 /
D6 / D15 / D19). Owns: `UIController.MatchHud`, `MatchHud.RoundEnd`, `MatchHud.Bindings`, `MatchHud.Store`,
`MatchHud.Preview`, `UIController`, `LobbyController`, `LobbyController.LobbyFlow`, specs `Hud.HudData.spec`,
`Lobby.LobbyFlow.spec`. Exact sources: `before/` (= `../pull/`, live at the start) and `after/` (pushed).

STATUS (2026-10-22 ~21:55Z): **PUSHED + specs green** in WIP (Studio 42a5d023…, Edit). MatchHud by one exact-string
`multi_edit` (17 hunks generated from before→after and verified to reproduce after/ byte for byte); every other script
by a checksum-guarded whole-file push (live == before checked, fetched == after checked, `loadstring` compile, then
`ScriptEditorService:UpdateSourceAsync`). Every live checksum re-read = after/ below. The Studio playtest from
21:00:44Z (the FinalGameplayHUD session's) delayed the pushes until 21:38:27Z; nothing was pushed during it.

| Script | before bytes / sum | after bytes / sum |
|---|---|---|
| UIController.MatchHud | 143843 / 2451271187 | 152025 / 2108705947 |
| MatchHud.RoundEnd | 35849 / 3891292872 | 39436 / 4125858973 |
| MatchHud.Bindings | 11962 / 390309547 | 12647 / 3139822592 |
| MatchHud.Store | 20381 / 2744346900 | 21687 / 4243656760 |
| MatchHud.Preview | 21517 / 615113707 | 25012 / 1694631562 |
| Controllers.UIController | 15336 / 383128895 | 15664 / 706408053 |
| Controllers.LobbyController | 116653 / 2985942841 | 116986 / 853390135 |
| LobbyController.LobbyFlow | 14966 / 1511953082 | 18205 / 3492439802 |
| Tests.Hud["HudData.spec"] | 16217 / 1727861511 | 41869 / 4179087343 |
| Tests.Lobby["LobbyFlow.spec"] | 17841 / 2445354844 | 23284 / 2223953146 |

Filtered specs after the pushes (Edit mode, FreshRequire + TestRunner.RunDetailed):
- Hud/HudData **20 / 0** (was 12 / 0; +8: D1 keep rule, D1 match server match after match, payload by design, B11
  Notify routing + ClickVote, D4 lobby viewer, D6 hold, D6 nothing to hold, D6 MatchHud passes Hold)
- Lobby/LobbyFlow **19 / 0** (was 17 / 0; old pull-in case → D4 lobby-player case + D4 round-player/switch case;
  LOBBY-button and VOTE-plate cases now use a deployed player; + the lock notice case)
- Hud/HudScreens 43 / 0 · Hud/DeathFlow 25 / 0 · Hud/HudCues 18 / 0 · all `Hud/` 618 / 0 / 3 skipped · MatchEnd 269 / 0
- Lobby (all) 575 / 3 / 1 — the 3 are Lobby/LobbyDrips (1) and Lobby/LobbySpawnShine (2), TweenService timing specs:
  a probe in the same session showed a 0.05 s tween still at 0 after 0.3 s (Studio not drawing), the known
  background-Studio flake; they touch UiFx tweens only (nothing here). Re-run them with Studio in front.
- Edit-mode smoke: Preview Voting / Reveal / MapOnly / Match / Results{VoteAfter, RoundAfter} through the real
  Bindings + Store + MatchHud (states as listed below); a real MapVotingScreenV2 (on a script-free clone of
  Drafts.MapVotingScreen_V2) under MatchHud: Design "V2", ClickVote → onVote("TidewaterPlaza:FreeForAll") → payload
  `{ OptionId }`, a Notify MapVote refusal → V2 `Refused = true`, pending cleared; `LobbyFlow.nextNotice` with the
  real ModeCatalog → "Next: TDM · Tidewater Plaza" / "Next: FFA · …" / "Next: CTF · …".

## What changed

### MatchHud (`StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud`)
- **D1 match-server vote kept.** `MatchHud.keepsRotation(store, matchServer)` (pure): on a match server the rotation state
  stands only when it is the match server's own vote — `Source == "Match"`, Phase `Voting` / `Loading`, a `Vote` — and no
  match phase is live (`Intro` / `Playing` / `FinalPhase` / `Ended`). Anything else is dropped there as on 10-21 (the
  Studio trip's lobby state). So the next match's Intro ends a Match vote state even if MatchVote never clears it.
- **Payload by design.** `MatchHud.votePayload(screen, id)`: `{ OptionId = id }` when the bound screen's
  `Inspect().Design == "V2"`, else `{ MapId = id }` (V1 rollback). `_vote(id)` fires it.
- **Notify MapVote → screen.** The Notify branch of `_onEvent` routes `Kind == "MapVote"` to `_voteAnswer(answer)` →
  `screen:OnVoteAnswer(answer)` when the bound screen has the method (pcall'd), then returns (no toast). `answer` is the
  sanitised `Store.VoteAnswer` `{ Ok, Reason?, OptionId?, MapId?, At }` (Bindings' `extra`), else the raw Data.
- **ClickVote(id)** passes the id through (option id on V2, MapId on V1); when the screen has no card for it and it is a
  MapId, the vote's first option on that map is clicked (`MatchHud.voteOptionFor`).
- `MatchHud.voteOpen` also needs `WinnerOptionId == nil`.
- **D6 podium hold.** Step passes `Hold = showVote and not lobbyViewer` to `RoundEnd:Step` (see RoundEnd). On a match
  server the hold lasts until the vote leaves (the next match's Intro / the vote state dropped). On a lobby server the
  lock takes the round's players out of the round (Resetting: Deployed false) and the lobby view takes the camera then
  (LobbyWalk sets Follow), so the hold ends there and the reveal plays over the lobby, as before — ending it is the safe
  way (no fight with the lobby camera; the Orbit rollback style writes the camera in Scripted mode).
- **D4 lobby viewer.** `MatchHud.lobbyViewer(store, matchServer)` (pure) = not a match server, the switch
  `LobbyController.LobbyFlow.PullLobbyIntoRoundEnd ~= true`, and `store.Player.Deployed == false`. For such a viewer:
  the results are dismissed for them (`_dismissedResults`, History `results:lobby`; no lobby request), the end callout is
  not played (`Ending` false), and a new vote starts closed (`_closedVote = true`, History `vote:lobby`) — the lobby's
  Vote button reopens it (`ReopenVote`), closing it calls `OnVoteClosed` as today's X.
- Inspect gains `LobbyViewer`, `MatchVote` (Source Match kept), `VoteAnswer`.
- Reads LobbyController's pure `LobbyFlow` through the guarded `optionalModule` (one D4 switch; missing = D4 on).

### RoundEnd (`…MatchHud.RoundEnd`)
- Input `Hold: boolean?`; option `HoldUnderVote: boolean?`; module switch `RoundEnd.HoldUnderVote = true`.
- `RoundEnd._stepHold(dt)`: with Hold, a running Results show on its **last** part whose wipe is done → `Show.Held`,
  note "Hold", the clock runs on and `show:Step(lastPart, t, dt, reduced)` keeps the 3D stage alive (camera drift, sway);
  no screen is wanted (NONE), no cue, no wipe. Returns nil (→ the old `_interrupt` / `_endShow`) when the switch is off,
  there is no show / the show already ended / the vote came mid-show (admin skip).
- When Hold goes (vote cleared by the Intro, panel closed, screen hidden) → `_interrupt` → `_endShow` exactly as before.
- Inspect gains `Holding`; `inspectShow` gains `Held`.

### Bindings / Store
- `Store.VoteAnswer` + `Store:OnVoteAnswer(data, clock)` (sanitised; cleared by `Clear`).
- `Bindings.applyState`: Notify `Kind == "MapVote"` → `store:OnVoteAnswer(payload.Data, clock)`, returned as `extra`.
- Notify validator: a `MapVote` needs a `Data` table.
- `Store.OnRotation`: a state with `Source == "Match"` never writes `Player.Deployed` (match servers have no Deployed
  attribute; MatchVote's flag must not stick into the next match).

### Preview (`…MatchHud.Preview`)
- `previewVote(now, reveal, options)`: Voting / Reveal scenes send the contract's mode options:
  `TidewaterPlaza:CaptureTheFlag` (Replay, 4 voters), `TestingMap:TeamDeathmatch` (2 voters incl. the viewer, MyVote),
  `TidewaterPlaza:FreeForAll` (1 voter); Reveal = Loading with `WinnerOptionId = "TidewaterPlaza:CaptureTheFlag"` +
  `WinnerMapId = "TidewaterPlaza"`. `options.MapOnly` = the old map-only vote (V1 rollback preview), `options.Match` =
  `Source = "Match"`, `options.Seconds`.
- Results scene: `options.VoteAfter` (the vote opens over the show's last shot: preview the D6 hold; live = 20.35) and
  `options.RoundAfter` (the next round clears it).

### UIController
- DevBridge `VoteClick <id>`: an option id (V2) or a MapId (V1; on V2 a MapId picks that map's first option); a table
  `{ OptionId }` / `{ MapId }` also works.

### LobbyFlow (`…LobbyController.LobbyFlow`)
- **D4.** `screensHidden` = Results / Voting, no lobby request, **and** (`Deployed` or `PullLobbyIntoRoundEnd`): lobby
  players keep their menus (no `backToLobby` at the phase change); the Vote plate (`present().Vote`) shows on their
  lobby screen as soon as the vote takes ballots. Switch `LobbyFlow.PullLobbyIntoRoundEnd = false` (true = rollback).
- **B10.** `LobbyFlow.nextNotice(vote, shortName)` (pure): "Next: <SHORT> · <Map>" from the `WinnerOptionId` option
  (ModeId → short name, DisplayName), "Next map: <Map>" for a vote without modes.

### LobbyController
- `onRotation`: `open` also needs `WinnerOptionId == nil`; the lock notice uses `LobbyFlow.nextNotice` with ModeCatalog's
  ShortName (`ReplicatedStorage.Shared.Modes.ModeCatalog.Get(modeId).ShortName`, pcall'd). No new top-level local (199).

## Rollback
- D6: `RoundEnd.HoldUnderVote = false` (one line in RoundEnd).
- D4: `LobbyFlow.PullLobbyIntoRoundEnd = true` (one line in LobbyFlow; MatchHud reads the same switch).
- Everything else follows the screen (V1 → `{ MapId }`) and the server data (no ModeId → old notice text).
- Full revert: push `before/` copies (checksums below).

## For the others / the lead
- **mv-match (MatchVote):** the client keeps `Source = "Match"` states while Phase is Voting / Loading with a Vote and
  no match phase is live; MatchVote's closing `Phase "Round"` (no Vote) is consumed as "the vote left" — the store
  forgets it on the next Step (History `rotation:cleared:MatchServer`), on purpose: a kept rotation phase "Round" would
  make the Results gate wait for a rotation "Results" a match server never sends, so match 2's show would never play.
  Match after match on one server is covered by spec (results / show / vote open again; per-match state is keyed by
  MatchId; the vote edge resets the screen and `_closedVote`). `Deployed` in Match states is ignored by the Store.
- **mv-screen:** MatchHud reads `Inspect().Design` of the object bound as `screens.Voting` (your dispatcher returns the
  binder itself: OK) and calls `OnVoteAnswer(answer)` with the sanitised `Store.VoteAnswer` `{ Ok, Reason?, OptionId?,
  MapId?, At }`. Your close rule (`not deployed and not match server`) matches MatchHud.lobbyViewer. No HudScreens.spec
  change is needed from my side.
- **mv-server:** a Notify MapVote without a `Data` table is now dropped by Bindings' validator (yours always has one).
- During the vote the Top 3 screen (with its LOBBY) is hidden, as before (MatchHud.wanted shows only the vote). If the
  arcade servers want LOBBY reachable during the vote, that is a MatchHud.wanted change: ask.
- A lobby viewer's MatchHud never plays the round end now: no TIME'S UP callout either (it used to stamp over the lobby).

## Live checks owed (the lead's playtest)
1. Arcade server (D6): after the Top 3 the vote opens over the podium — the stage keeps drifting / swaying behind the
   blur (RoundEnd Inspect `Holding` true, `Show.Held` true), the Top 3 plates already dried; at the next match's Intro the
   vote dries away and the camera / world / lighting come back (`Show.Finished`). Watch the map change during Loading
   behind the held shot (the podium spot is in the old map).
2. Lobby server round player: the podium holds through the 10 s ballot; at the lock (Resetting, Deployed false) the hold
   ends and the reveal plays over the lobby view.
3. Lobby player (D4): browsing the Shop / Gamemodes during a bot round's end is not interrupted (no callout, no show, no
   vote); on the lobby screen Gamemodes reads "Vote"; it opens the vote; Esc / B / tap outside returns to the lobby
   screen; at the lock the notice reads "Next: <SHORT> · <Map>". Gamepad selection after closing the vote not checked.
4. A refused ballot (RotationService DevBridge Vote with a stale option / after the lock) flies back on V2 (B11).
5. DevBridge `VoteClick TidewaterPlaza:FreeForAll` (and `VoteClick TidewaterPlaza`) on the live V2.
