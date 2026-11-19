# Map Voting build — CONTRACT (2026-10-22)

The user (2026-10-22): "Replace the images with the actual pics of the map. 1. Import the from figma to studio 2. Make sure
everything is scaled for all devices (Mobile, Console, and PC) 3. Look at the plan and build it". Every ★ pick D1–D23 of
`../PLAN.md` is chosen (§16). This file is the shared truth for the lead and the helpers (mv-screen, mv-server, mv-flow,
mv-match). If something here is wrong, say so in your report; don't silently diverge.

**One change from the plan (user, today):** the cards show **real pictures of the map** instead of the Figma mode art
(flags / team players / splats). The mode stays readable from the mode tag (D7). Pictures come from
`ReplicatedStorage.Shared.Config.MapPictures` (lead writes it after uploading the captures): `MapPictures.For(mapId,
modeId) -> "rbxassetid://…"?` (per-mode picture, else the map's default, else nil → keep the template picture).

## Studio and shared rules (every helper)

- Studio id `42a5d023-6816-4654-b4b1-d3f436360906` (WIP place 116196356143708, Edit). Load the Studio tools with
  ToolSearch `select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,
  mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__search_game_tree,
  mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__get_console_output`.
- Read the project memory note `~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/wip-place-codebase.md` first
  (TestRunner, FreshRequire, sandbox limits, checksum push).
- **Pulled sources** (exact live copies, 2026-10-22, with checksums in `pull_sums.txt`): `build/pull/` (== `build/before/`).
  Start from these. Re-check a script's live checksum right before you push it; if it changed, re-pull and merge.
- **Edit only the scripts you own** (table below). Existing scripts: exact-string `multi_edit`, or a whole-file
  `UpdateSourceAsync` push guarded by the before-checksum (see `wip-place-codebase.md` "Push big sources", or the go-live
  skill's `gen_push.py` at `~/.claude/skills/roblox-ui-go-live/scripts/`). New scripts: create them (multi_edit under a
  plain name then rename to `X.spec` for specs; execute_luau cannot parent into ServerStorage.Tests).
- `loadstring`-compile a big source in Studio before pushing it (a failed compile after a push leaves a broken module live).
- **Never start or stop a playtest. Never run the full suite.** Filtered specs only (`RunDetailed({ Filter = "X" })`, from a
  `task.spawn` that writes its summary to an attribute when it may take > 20 s). The lead runs the full suite and every
  playtest, one at a time.
- Hot shared files and their only owner this build: **MatchHud → mv-flow**, LobbyController → mv-flow, RotationMachine →
  mv-server, MatchPlaceReceiver → mv-match. Nobody else edits them; ask the lead (your report) for a change in someone
  else's file.
- Ports (local file servers, if you need one; check `curl` → 000 first): lead 8894, mv-screen 8896, mv-server 8897,
  mv-flow 8898, mv-match 8899.
- **Record:** `build/<helper>/CHANGES.md` + `build/<helper>/before/` and `after/` copies of every script you change or create
  (exact sources), with `(h*31+byte) mod 2^32` checksums and byte counts, and the filtered spec results. Don't write memory.
- Finish with a report: what you pushed (script, bytes, checksum), specs run (numbers), what the lead must do next, and
  the live checks you could not do.

## Ownership

| Helper | Owns (edit / create) |
|---|---|
| lead | Figma frame (map pictures), the import `Drafts.MapVotingScreen_Import`, the runtime template `Drafts.MapVotingScreen_V2` (template_v2.lua), `Shared.Config.MapPictures`, swap / rollback, UIKit count specs if needed, full suite, playtests, records, the plan page |
| mv-screen | `MatchHud.Screens.MapVotingScreen` (becomes the dispatcher; today's binder renamed `MapVotingScreenV1`, source unchanged), new `MatchHud.Screens.MapVotingScreenV2`, new `MatchHud.Models.VoterField` (pure splat physics), `MatchHud.Models.VoteModel` (append-only section at the end), specs `Hud.VoteModel.spec` (+ cases), `Hud.VoterIcons.spec` (retarget to V1 + the parked template), new `Hud.MapVotingScreenV2.spec`, new `Hud.VoterField.spec`, and the `MapVotingScreen` describe in `Hud.HudScreens.spec` (exact-string edits inside that describe only) |
| mv-server | `RotationService.RotationRules` (append), `RotationService.RotationMachine`, `RotationService` (the handler + DevBridge), `Shared.Config.RotationConfig`, `Shared.Types.Net` (vote types only), `Shared.Networking.RequestSchemas` (RequestMapVote only), `Shared.Networking.Remotes` (RequestMapVote doc line only, if any), specs `Rotation.*`, `Admin.MatchCommands.spec` (pins), `UIKit.Contracts.spec` (RequestMapVote + RotationConfig pins only), `QA.Integration.RemoteFuzz.spec` (RequestMapVote template only), `Match.RotationSupport.spec` if it breaks |
| mv-flow | `UIController.MatchHud` (vote wiring + match-server vote state + podium hold call), `MatchHud.RoundEnd` (hold), `MatchHud.Bindings` / `MatchHud.Store` (Notify MapVote → store), `MatchHud.Preview` (fake vote with modes), `UIController` (DevBridge `VoteClick <optionId>`), `LobbyController` (lobby notice), `LobbyController.LobbyFlow` (D4), specs `Hud.HudData.spec`, `Lobby.LobbyFlow.spec`, `Lobby.LobbyHudNew.spec` (only if they break), `Hud.HudCues.spec` / `Hud.DeathFlow.spec` (only if they break) |
| mv-match | new `MatchmakingService.MatchVote`, `MatchmakingService.MatchPlaceReceiver`, `MatchmakingService.OpenMatches`, `Shared.Config.QueueConfig` (arcade vote keys), `MatchService` (only the Results length for arcade vote servers), client `Controllers.MatchTripController`, specs `Social.OpenMatches.spec`, new `Social.MatchVote.spec`, match-trip specs if they break |

## Data contract (mv-server writes it, everyone reads it)

`Shared.Types.Net`:
```lua
export type MapVoteRequest = { OptionId: string?, MapId: string? } -- exactly one; OptionId = new screen, MapId = V1 rollback
export type RotationVoteOption = {
	Id: string,            -- "<MapId>:<ModeId>", e.g. "TidewaterPlaza:TeamDeathmatch"
	MapId: string,
	ModeId: string,        -- "CaptureTheFlag" | "TeamDeathmatch" | "FreeForAll" | …
	DisplayName: string,   -- the MAP's display name ("Tidewater Plaza")
	Replay: boolean?,      -- true = the map + mode just played (REPLAY! tag, D5)
	Votes: number,
	Voters: { number },    -- UserIds, oldest ballot first
}
export type RotationVote = {
	Options: { RotationVoteOption }, -- in VoteModes order: CTF, TDM, FFA (D18)
	EndsAt: number,                  -- server time (Workspace:GetServerTimeNow())
	MyVote: string?,                 -- an option Id (per recipient)
	WinnerOptionId: string?,         -- set at the lock
	WinnerMapId: string?,            -- = the winner's MapId (kept for the lobby notice / V1)
}
export type RotationState = { Phase: RotationPhase, MapId: string, ModeId: string, RoundEndsAt: number?, Vote: RotationVote?,
	Deployed: boolean, Source: ("Match")? } -- Source "Match" = sent by a match server's MatchVote (mv-match), else nil
```
- **Remote** `RequestMapVote` (unchanged name, rate limit and owner): payload `{ OptionId = id }` from the new screen; `{ MapId
  = id }` still accepted (resolves to the first option with that MapId) so the V1 rollback keeps working. Validator: closed
  table, exactly one of the two, string 1–64.
- **Answer** (exists today, unread): `Notify { Kind = "MapVote", Data = { Ok, Reason?, OptionId?, MapId? } }`. mv-flow
  routes it to the screen (`screen:OnVoteAnswer(data)`), mv-screen reverts your splat when `Ok == false` (B11, D19).
- **Options** (mv-server, `RotationRules.PickModeOptions(candidates, voteModes, last, random) -> { {MapId, ModeId,
  Replay} }`, pure): one option per mode in `RotationConfig.VoteModes = { "CaptureTheFlag", "TeamDeathmatch",
  "FreeForAll" }` that at least one candidate map hosts; the mode just played keeps its map (`Replay = true`) when
  `RotationConfig.VoteReplay ~= false` and that map still hosts it; other modes take a random host, avoiding the map just
  played when another host exists. `VoteModes = nil` → today's map-only options (rollback). FFA joins
  `RotationConfig.Modes` (D3) with the arcade FFA length / score limit. Admin pins: the pinned map + mode replaces that
  mode's option (or the last one) and wins. The winner sets map AND mode (no PickMode after the lock).
- Timings unchanged: Results 20.35 s show + 10 s vote (`VoteDuration`), full time always (`VoteLockWhenAllVoted = false`),
  the locked vote stays in the state through Loading until the Intro clears it.

## Match servers (mv-match, D1)

- Arcade playlists only (QuickCaptureTheFlag / TDM / FFA; `QueueConfig` key `Arcade.NextMatchVote = true` (switch) +
  `Arcade.VoteModes`); Duels unchanged (return to lobby).
- `MatchVote` (server, match servers only): at MatchService Results start, schedule the vote at +`ResultsShow` (20.35 s) for
  `VoteDuration` (10 s); options = `RotationRules.PickModeOptions` over the arcade pool (Tidewater today: three cards,
  same map, REPLAY on the mode just played); ballots, tally, lock at Results end. Send the state on the existing
  `RotationStateChanged` remote with the data contract above + `Source = "Match"` (Phase "Voting", then "Loading" with
  `WinnerOptionId` until the next match's Intro). Handle `RequestMapVote` there (RotationService doesn't run on match servers).
- MatchService Results on those servers = 30.35 s. At Resetting: `MatchPlaceReceiver` starts the winning mode + map on this
  server instead of `ReturnAll` (bots refilled for the new mode; the open-match registry entry follows the mode, D22; no
  humans left → close as today). Players who pressed LOBBY / L leave as today.
- Client `MatchTripController`: RETURNING TO LOBBY only for a player who is leaving (Leave notice) or when the server will
  return everyone (vote off, Duels); on arcade vote servers the show's LOBBY button = leave now.

## Client flow (mv-flow)

- MatchHud: keep `store.Rotation` on match servers when `state.Source == "Match"` (today it drops all rotation state there);
  `_vote(optionId)` fires `RequestMapVote { OptionId = optionId }` (V1 passes a MapId: fire `{ MapId = … }` when the screen's
  `Design ~= "V2"`); route Notify MapVote answers to the screen (`OnVoteAnswer`, if the method exists); `ClickVote(id)`.
- **Podium hold (D6):** when the vote opens, RoundEnd keeps its last shot (the Top 3 stage, camera, world) instead of
  `_interrupt`/`_endShow`, until the vote screen leaves (Intro / vote cleared) → then the normal `_endShow`. If the show
  wasn't running (lobby players, late joiners), nothing changes. The plates already dried at l 6.0.
- LobbyFlow (D4): lobby (never-deployed) players are no longer pulled out of menus for Results / Voting; the lobby
  "Vote" button (live) keeps opening the vote; the lobby notice at the lock reads "Next: <MODE SHORT> · <Map>".
- Preview: fake vote options with modes (CTF Tidewater Plaza Replay, TDM Testing Map, FFA Tidewater Plaza) + voters.

## The screen (mv-screen codes against this; the lead builds the template)

- **Dispatcher** `MatchHud.Screens.MapVotingScreen`: same API as today (`new(gui, store, onVote, onClose)`, `GetDefaultSelection`,
  `Step({Now, ServerNow})`, `Reset`, `Inspect`, `Click(id)`, `Destroy`, static `blockedRects`); picks V2 when the gui has
  `Screen.Board.Cards.Card1.Clip.Picture` (corrected 2026-10-22: the picture sits in the card's `Clip`; the dispatcher
  also accepts `Card1.Picture`) and `gui:GetAttribute("Version") == "InkShotVote"`, else V1.
- **V2 extras:** `OnVoteAnswer(data)`, `Close()` (lobby close path = the old X: calls `onClose`), `Design = "V2"` in Inspect,
  `_press(i)` test hook, `_key(n)` test hook. Inspect: `{ Design, Open, Phase ("Open"|"Locked"|"Revealed"), SecondsLeft,
  Total, MyVote, Winner, Options = {"<Id>=<votes> (mine) (winner) (replay)"}, Cards = {{Id, MapId, ModeId, Mode, Title,
  Picture, Replay, Votes, Splats}}, BarFrac, Roulette, Label, Blur }`.
- Behaviour = PLAN.md §7–§13 (E1–E6, I1–I7, B1–B11, V1–V8, R1–R5, X1, S1–S9, devices, low graphics) with the mock-up's
  numbers (`../preview/src/vote.js` is the reference implementation: port its curves). Card art = the map picture
  (`MapPictures.For`), plus the card's own Grain / Shade / Halftone / Gloss. Blur = a `BlurEffect` in Lighting named
  `MapVoteBlur` created / destroyed by the binder (14 px; 8 px when the local player is not deployed; none on low graphics).
- Keys 1–4 via ContextActionService (bound only while open and unlocked); Esc / ButtonB / tap outside the panel = `Close`
  only when the local player is not deployed (lobby) — on a match server / deployed: no close.
- **Runtime tree** (`Drafts.MapVotingScreen_V2`, ScreenGui keeps the live name `MapVotingScreen` at the swap, attribute
  `Version = "InkShotVote"`, IgnoreGuiInset, DeviceSafeInsets, `Scaler`, Enabled false, ResetOnSpawn false):
```
MapVotingScreen
  Scaler
  Screen
    Tint                         Frame full screen #0B0816, BackgroundTransparency 1 (E1 tint)
    Board                        Frame 16:9 board (UIAspectRatioConstraint), centred — every part below in Scale of it
      Title { Label {Shadow, Text (UIGradient)}, StarL, StarR, LineL, LineR }
      Panel                      #272727 at 0.5, UICorner
      Cards                      1212 x 210 holder
        Card1..Card3             393 x 210 each (Card4 made by the binder by cloning Card3 when 4 options)
          Face                   Frame: card gradient (UIGradient) + UICorner 8 + UIShadow
          Clip                   Frame ClipsDescendants (or CanvasGroup), UICorner 8
            Picture              ImageLabel, ScaleType Crop — the map picture
            Grain, Shade, Halftone, Gloss   card treatment (as drawn)
            Glint                Frame white band (I2), hidden at rest
            Voters               Frame full card: the binder parents voter splats here
          Border                 Frame transparent + UIStroke 3 px black 85 % + UICorner 8 (drawn above the art)
          MapName {Shadow, Text}
          ModeTag {Shadow, Text}  "CTF" / "TDM" / "FFA"
          Replay  {Shadow, Text (UIGradient yellow)}  hidden unless the option replays
          Dim                    Frame black, BackgroundTransparency 1
          Mine                   Frame transparent + UIStroke white 4 px + UICorner 10, hidden (your pick, B3)
          Focus                  Frame transparent + UIStroke white 3–5 px + UICorner 10, hidden (hover / pad / roulette)
      Bar { Track, Fill (UIGradient + UIStroke white 0.6 + UICorner) { Shine, Flash } }
      Version                    TextLabel
    Templates                    Frame, Visible false
      VoterSplat { Splat (ImageLabel, the white splat), Head (Frame circle UICorner 0.5) { Photo (ImageLabel) }, Ring (Frame
                   circle + UIStroke #B994FF 3 px, hidden) }
      PlusSplat  { Splat, Count (TextLabel "+N") }
      Drop       ImageLabel (a round goo droplet; tint per use)
      Burst      ImageLabel (a lavender goo splat for the winner, R3)
```
  Every GuiObject AnchorPoint 0.5, 0.5, Scale sizes. The binder clones Templates, never moves them; runtime clones are
  named `Voter_<UserId>`, `Drop_<n>`, `Pick` (a full-card TextButton per card, ZIndex top, UiFx.Button Hover/PressScale 1).
