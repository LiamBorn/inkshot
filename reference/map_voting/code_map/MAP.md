# Map Voting — code map of the CURRENT vote (2026-10-22)

Read-only map for the plan that replaces today's `StarterGui.UI.MapVotingScreen` (Figma Group 333, 10-03) with the new
Figma "Map Voting" frame (`../figma/mapvoting_frame.png`). Studio was OFFLINE: every claim comes from local copies under
`reference/`, newest copy of each script (mtimes compared with `ls -lt` / stat). Line numbers are those copies' lines.
Checksums are `(h*31+byte) mod 2^32` of the copy (compare with the live source before any edit).

## Files used (aliases; all paths under `reference/`)

`WR/` = `weapons_redesign/code/mirror/` (10-13 18:40), `…MH.` = `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.`

| Alias | Copy | Date | Bytes / checksum | Note |
|---|---|---|---|---|
| MVS | `WR/…MH.Screens.MapVotingScreen.lua` | 10-13 | 24627 / 1840790757 | identical md5 in 12 mirrors 10-07…10-13; no later copy exists (STALE RISK) |
| VM / VI | `WR/…MH.Models.VoteModel.lua` / `…Models.VoterIcons.lua` | 10-13 | 4974 / 921313417 · 4886 / 3815235105 | no later copy |
| SC | `WR/StarterGui.UI.MapVotingScreen.Scaler.lua` | 10-13 | 4123 / 4277262801 | template LocalScript |
| TREE | `gameplay_new/code_map/raw/MapVotingScreen.tree.txt` | 10-14 | 21740 | the only template dump |
| RM | `deathscreen_final/build/hud/ref/RotationMachine.lua` | 10-21 | 67118 / 923290748 | same md5 as admin_dashboard 10-14 after + matchmaking 10-20 pull |
| RR | `WR/ServerScriptService.Server.Services.RotationService.RotationRules.lua` | 10-13 | 8006 / 2264416245 | no later copy |
| RS | `deathscreen_final/build/hud/after/RotationService.lua` | 10-21 17:06 | 39632 / 1183356265 | = matchmaking srv/after (10-20) + QuitCombatLock attr |
| RC | `matchmaking/build/srv/pull/RotationConfig.lua` | 10-20 | 5859 / 4172557851 | = remove_test_arena/delete/after 10-18; matchmaking `after/` has none |
| HUD | `final_gameplay_hud/build/lead/after/MatchHud.lua` | 10-21 21:59 | 143843 / 2451271187 | pushed live (final_gameplay_hud/build/CHANGES.md:158-166) |
| RE / RT / MEC | `top3_show/build/lead/RoundEnd.lua` / `ResultsTimeline.lua` / `MatchEndConfig_live.lua` | 10-21 | 35849 / 3891292872 · 22372 · 7203 | |
| LC / LF | `deathscreen_final/build/hud/after/LobbyController.lua` / `…/hud/pull/LobbyFlow.lua` | 10-21 | 116653 / 2985942841 · 14966 / 1511953082 | |
| HN | `deathscreen_final/code_map/live/HudNew.lua` (live LobbyHUDNew binder) | 10-21 11:00 | 70468 / 2225503965 | = matchmaking banner/after 10-20 |
| UIC | `deathscreen_final/build/hud/ref/UIController.lua` | 10-21 | 15336 / 383128895 | |
| SP | `top3_show/build/pull/ScreenPolicy.lua` | 10-21 | 11388 / 1243448429 | = matchmaking banner/after 10-20 |
| NET / REM | `matchmaking/build/srv/after/Net.lua` (Types.Net) / `deathscreen_final/code_map/live/Remotes.lua` | 10-20 / 10-21 | 21296 · 13877 | |
| RQ | `equip_frame_v2/build/code/server/RequestSchemas.lua` | 10-14 | 5480 / 4161326851 | newest copy; STALE RISK |
| MS / MC / QC | `top3_show/build/server/pull/MatchService.lua` / `matchmaking/build/srv/pull/MatchConfig.lua` / `…/srv/after/QueueConfig.lua` | 10-21 / 10-20 / 10-20 | 25192 · 8261 · 20491 | |
| MTC / MPR | `deathscreen_final/code_map/live/MatchTripController.lua` / `MatchPlaceReceiver.lua` | 10-21 | 33793 · 18503 | |
| OM / MCAT | `matchmaking/build/srv/after/OpenMatches.lua` / `ModeCatalog.lua` | 10-20 | 13394 · 4730 | |
| CAT / PV | `deathscreen_final/code_map/live/Catalog.lua` / `Preview.lua` (UIController) | 10-21 | 12191 · 20856 | |
| FX / UI / AC | `top3_show/build/screen/pull/UiFx.lua` / `Ui.lua` / `top3_show/build/pull/AudioConfig.lua` | 10-21 | 53686 · 5289 · 21608 | |
| ST / BIND / KEYS | `final_gameplay_hud/build/lead/after/Store.lua` / `top3_show/build/pull/Bindings.lua` / `final_gameplay_hud/build/lead/after/Keys.lua` | 10-21 | 20381 · 11962 · 19396 | |
| SKIP | `admin_dashboard/build/agents/commands/pull/cmd_skip.lua` | 10-14 | 2686 | admin command |
| VT / MMC / MMK / T3M | `vote_timer/CHANGES.md` (10-11) / `matchmaking/build/CHANGES.md` / `matchmaking/build/CONTRACT.md` / `top3_show/code_map/MAP.md` | | | records |

---

## A. When and where the vote runs

- **Only lobby servers run it.** The vote belongs to the wave H rotation (RotationService/RotationMachine). The rotation
  boots only when `RotationConfig.Enabled` and the server is NOT a match server (RS:123-128; RC:72). Match servers: §F.
- **Phase sequence** (RM:3-34): Loading → Round → Results → Voting → Loading → Round… RotationPhase type
  `"Round" | "Results" | "Voting" | "Loading"` (NET:534-536).
- **Timeline (T = s since MatchService entered Results, server clock):**

| T | What happens | Source |
|---|---|---|
| −2.6 | MatchService Ended (TIME'S UP / FINISH callout) | MC:91 |
| 0 | MatchService Results; its length while the rotation runs = ResultsDuration + VoteDuration = **30.35 s** (SetPhaseDurations). Rotation phase → Results, `_resultsEndsAt = now + 20.35`; broadcast at the next 10 Hz Step | RM:356-366, 773-781; RS:108 |
| 0 → 20.35 | the round-end show: MVP 6.2 + bars 6.5 + line-up/Top3 7.65 = **20.35** (= RotationConfig.ResultsDuration) | MEC:56-67; RC:86-88 |
| ≈20.1 | Top3 plates dry away (ExitAt l 6.0) "before the vote at l 6.25"; the last part holds until the vote (Finish = math.huge) | MEC:126; RT:363, 420 |
| 20.35 (+≤0.1) | first Step past `_resultsEndsAt` → `_openVote`: phase **Voting**, `Vote.EndsAt = now + VoteDuration (10)` | RM:1700-1702, 827-865; RC:82 |
| 20.35 → ≈30.4 | ballots; clients count 10…1 (never skips since 10-11: `VoteLockWhenAllVoted = false`) | VT:21-35; RC:84 |
| ≈30.35 | MatchService Results ends → **Resetting** → `_closeRound` → `_lockVote` (or the Step at EndsAt, whichever first, ≤0.1 s apart): phase **Loading**, `WinnerMapId` set, state MapId/ModeId = next round; humans held in the lobby, Deployed = false | RM:782-783, 795-821, 1706-1709; VT:25 |
| +1 | Resetting 1 s → MatchService idle → `_startNext` → MatchService Loading (≥1 s; MapReady waits up to 6 s) | MC:89, 93; RM:675-722; tester_build/audit/DIGEST.md:585 |
| +4.2 | Intro: rotation phase **Round**, `_vote = nil` → the vote panel goes. The reveal ("NEXT!") therefore reads ≈2 s+ | MC:90; RM:755-766; VT:77 |

- **Hand-off from the show:** the client shows the vote when RotationState.Phase = "Voting" arrives (showVote,
  HUD:2266-2281). The same frame `RoundEnd.Step` gets `Results = showResults and not showVote` = false → `_interrupt` →
  `_endShow`: wipes cancelled, stage left (camera, world, lighting restored), show screens reset (HUD:2813-2821; RE:652-670,
  890-921). There is **no wipe into the vote**: a hard cut + the vote's Pop transition (0.24 s) (SP:111, 132-137).
- **Who sees it:** every player on the lobby server. RotationStateChanged goes to every player, per recipient
  (RM:1673-1688; RS:377-381); the Vote is in the state during Voting and Loading (RM:477); `showVote` has **no Deployed
  gate** (HUD:2277); the screen steps every frame while wanted (HUD:3036-3040).
  - Deployed players: the round HUD, combat text and Tab board hide while the vote shows (HUD:2281, 2334-2350); they stay
    combatants until Resetting (RM:814-820).
  - Lobby players (not deployed): LobbyFlow hides every lobby screen in Results / Voting (menus close: `backToLobby`)
    unless the player pressed the show's LOBBY or the vote's X (LF:16-26, 164-181, 308-323). So the results show and the
    vote interrupt lobby browsing (Gamemodes / Shop…) every rotation round (code path; see H).
  - Late joiners: `HandlePlayerAdded` sends the state at once (RM:1593-1603), again at ClientReady (RS:594-600).
- **What covers it** (ScreenPolicy DisplayOrders; the vote is 49): Equip frame 53, Matchmaking banner 54, Quest banner 55,
  Settings 57, TeleportScreen 69, InkSplatter 70 (SP:5-32, 119-128; TeleportScreen header line 16). Match servers: RETURNING
  TO LOBBY (§F).

## B. Server

- **Options** (`_openVote`, RM:827-865): candidates = `RotationConfig.Maps` kept by `getCandidates` (model in
  ServerStorage.Maps + `MapService:HasMap` + at least one listed mode that ModeService knows, `MapService:SupportsMode` and
  `MapSupport.CanHost` spawn/flag check) (RS:179-227). `RotationRules.PickVoteOptions(ids, VoteOptions = 3)` = min(3, #maps)
  distinct maps, random order (RR:174-184; RM:836). **Today: 2 options** (TidewaterPlaza, TestingMap: "2 maps < VoteOptions
  3, so every vote offers both") (RC:29-32, 73-76).
  - Option = a **map only**: Candidate `{ MapId, DisplayName, Modes }` (RM:89-93). The mode is chosen AFTER the lock by
    `PickMode(option.Modes, previousModeId)` (not the previous mode when the map hosts another → TDM / CTF alternate)
    (RR:218-236; RM:882).
  - No exclusion of the map just played, no replay / random option, no weights (RR:174-184; RM:827-858; grep "replay"
    finds nothing). `MinTeamSize` per map (TestingMap 10) only sizes the bot fill (RC:41, 75; RM:328-340).
  - Admin pin: a pinned map is forced into the options (replaces the last one when full) and wins (RM:839-857, 896-899).
- **Ballots** (RM:176-182, 911-943): `Ballots[player] = mapId` + `Order` (voters oldest first). One per player, changeable
  until the lock; the same ballot again is a no-op; a change moves the voter to the end of the new map's Voters list.
  Bots never vote (ballots are keyed by Player) (NET:538-542). A leaver's ballot is dropped before the lock (RM:1616-1627).
  Refusals: `Disabled`, `NotVoting` (not Voting or locked), `NotAnOption` (RM:914-930).
- **Remote** `RequestMapVote` (c2s, Reliable, payload `MapVoteRequest = { MapId: string }`, owner RotationService,
  RateLimit **Burst 5 / 2 per s**) (REM:87; NET:133-134). Validator `RequestSchemas.Validators.RequestMapVote =
  Schema.table({ MapId = id() })`: closed table, string 1-64 chars (RQ:25, 34-36, 69). Registered by RotationService itself
  (`Net.Server.SetValidator` + `Net.Server.On`, RS:560-566) — **no MatchService routing** (MatchService only owns the Notify
  remote, REM:135, and the Results length / `SkipPhase`, MS:506-520). Handler RS:443-455: pcall SubmitVote; a refusal →
  `SecurityService:ReportViolation(player, "Rotation.VoteRejected", "Info")`; every request answered with
  `Notify { Kind = "MapVote", Data = { Ok, Reason?, MapId } }` (RS:416-427, 454) — **no client code reads it** (grep: only
  RotationService copies). RemoteFuzz template: `RequestMapVote = { Fields = { field("MapId", "string", "QaNoSuchMap") } }`
  (`matchmaking/build/srv/before/specs/QA.Integration.RemoteFuzz.spec.lua:210`). Client side: `MatchHud._vote` →
  `options.Net.Fire("RequestMapVote", { MapId = mapId })`, Live source only (HUD:1129-1140).
- **Early lock switch** `VoteLockWhenAllVoted = false` (RC:62-64, 84): when true, once every player present
  (`env.GetPlayers()` — lobby players included) has a ballot, EndsAt = now + `VoteEarlyLock` 1.5 s, only ever moved up
  (RM:953-979). `VoteEarlyLock` is also SkipVote's reveal read time (RC:58-61; RM:1139-1148).
- **Lock, tie-break, winner** (`_lockVote`, RM:867-909): `TallyVotes` = most votes; ties and zero votes → random among the
  tied (RR:186-216); the winner's mode by PickMode; no playable mode → `_randomRound` (RM:892-894); an admin pin replaces
  WinnerMapId (RM:895-899); phase → Loading; `_mapId / _modeId` = the next round (RM:884-886); broadcast. Triggers: Step at
  EndsAt (RM:1706-1709), Resetting / idle via `_closeRound` (RM:782-788, 801-802), SkipVote, StartNextRound.
- **Reveal:** the locked Vote stays in the state through Loading (RM:477) until the Intro clears it (RM:762).
- **Admin** (all through RotationService): `skip` / `next` → `SkipVote()`: on the results screen it opens the vote now and
  sets MatchService's Results to end with it; during the vote it locks now and Results ends VoteEarlyLock later
  (SKIP:40-66; RS:843-849; RM:1114-1152). `map` / `nextmap`, `mode` / `nextmode` → `SetNextRound` pins (RM:1042-1100;
  cmd_map.lua / cmd_mode.lua headers). `startround` / `newround` → `StartNextRound` (open vote locks; RM:1154-1190).
  `rotation on|off|toggle` → `SetRoundsEnabled` (results + vote still run; RM:1192-1211). Dashboard button "Skip Phase —
  Intro, results or map vote" (`admin_dashboard/build/code/client/AdminDashboardConfig.lua:171`). DevBridge: RotationService
  `Vote { UserId?, MapId }` (RS:472-481, 513-519); UIController `VoteClick <mapId>` (UIC:364-366); MatchHud Preview scenes
  `Voting` / `Reveal` (fake 3 options incl. a fake "CoralDocks") (PV:18-19, 511-527).
- **Replicated state** = remote **`RotationStateChanged`** (s2c, per recipient) (REM:146; RS:377-381). No attributes carry
  the vote (only `RotationOff` / `QuitCombatLock` exist, RS:133-135, 308-310). Payload `RotationState` (NET:552-559):
  `{ Phase, MapId, ModeId, RoundEndsAt?, Vote?, Deployed }` with **`Vote` exactly** (NET:543-550; built RM:474-521):

```lua
Vote = {
  Options = { { MapId: string, DisplayName: string, Votes: number, Voters: { number } } }, -- Voters = UserIds, vote order, {} when none
  EndsAt = ServerTime,   -- Workspace:GetServerTimeNow() (RS:286-288)
  MyVote = string?,      -- per recipient
  WinnerMapId = string?, -- set at the lock
}
```
  Counts / Voters are coalesced to the next 10 Hz Step (`_dirty`, RM:49-50, 939, 1721-1723); every change re-sends the whole
  state to every player. Client: Bindings `RotationStateChanged` → `store:OnRotation` → `store.Rotation` / `RotationAt`
  (BIND:59, 99, 202-203; ST:102-103, 568-570).

## C. Client

- **Binder API** (MVS): `MapVotingScreen.new(gui, store, onVote(mapId), onClose())` (469-536) · `:GetDefaultSelection()`
  (539-546) · `:Step({ Now, ServerNow })` every frame (564-648) · `:Reset()` (650-665) · `:Inspect()` → `{ Open, Phase,
  SecondsLeft, Total, MyVote, Winner, Options = {"MapId=n (mine) (winner)"}, Countdown, Icons }` (667-702) · `:Click(mapId)`
  (705-713) · `:Destroy()` (715-720) · static `MapVotingScreen.blockedRects(slot)` (252-261).
- **How MatchHud binds and shows it:** `try(SCREENS.MapVotingScreen, …MapVotingScreen.new(gui, store, _vote, _closeVote))`
  on the UiScreens clone (HUD:1081-1087). `wanted[MapVotingScreen] = showVote` (HUD:2341) → `applyScreens` →
  `ui:Show(name, { Select = voting:GetDefaultSelection() })` with the ScreenPolicy transition (it is NOT in
  ROUND_END_SCREENS) (HUD:208-217, 2538-2556). A new vote (inVote edge) → `Reset()` + forgets the X (HUD:2769-2783).
  X → `_closeVote` → `options.OnVoteClosed` = UIController `MainMenuRequested` → LobbyController `LobbyRequested`
  (HUD:1704-1720; UIC:180-183; LC:2766-2769). `ReopenVote` / `IsVoteClosed` / `voteOpen` (HUD:1721-1742; UIC:274-283).
  `ClickVote(mapId)` for DevBridge (HUD:3187-3191); `Inspect().VoteClosed / .Voting` (HUD:3254-3255).
- **ScreenPolicy:** layer Results (base 47, FreeCursor, Modal, not exclusive), Order 2 → **DisplayOrder 49**; Transition
  Pop (In 0.24 / Out 0.16); OpenSound UiOpen, CloseSound UiClose; no OpenWipe (SP:77, 111, 132-137).
- **What it draws** (MVS:564-648):
  - up to 6 slots (`VoteModel.MAX_OPTIONS`); slot i = Options[i], unused slots hidden; gamepad 2-column grid
    (`UiFx.LinkGrid`, rows = ceil(i/2)) (581-592, 623-627);
  - card name = `option.Name`; MapName re-laid as one left-aligned line (x 0.045, width 0.72, no wrap) (140-149, 602-604);
  - card count `VoteTotal` (copy of MapName, right at 0.95, 0.72): blank at 0 votes, **yellow when leading** (150-163, 605-608);
  - anonymous votes only (Votes − known voters) as up to 8 neutral splats along the bottom (clones of `Slot2.Vote1`,
    0.13×0.36, y 0.72) (126-137, 595-596, 609);
  - voter icons: one token per voter (§VoterIcons), the viewer's own moved at once to the card they clicked (593-594);
  - stroke: winner GOLD (255,200,40); viewer's card YELLOW (255,226,64), WHITE once revealed; else the authored stroke (610-616);
  - Revealed: a black 45 % `Dim` over every non-winner, the winner pops 1.12→1 in 0.45 s; cards disabled unless Open
    (164-176, 617-621);
  - header: "Map Voting" (521-523), `(N)` total in VoteCount (628-630), countdown = runtime copy of VoteCount at X 0.8:
    `"Ns"` (Open, yellow at ≤3 s) / `"LOCKED"` / `"NEXT!"` (510-520, 631-636). Never a literal "0s" (VT:78).
- **Vote input:** a runtime `Pick` TextButton per card (full size, ZIndex 30, `UiFx.Button` HoverScale/PressScale 1,
  Sound false) (177-186). `_pick` (449-467): a click on the viewer's own card while Open re-rolls their icon (368-380,
  0.3 s cooldown); otherwise `VoteModel.canVote` → Confirm cue → `_pending = mapId` (shown at once, cleared when the server's
  MyVote matches or after `PENDING_TIMEOUT` 2 s) → onVote (91, 568-570). Gamepad A through UiFx selection; the default
  selection is the first visible card (539-546); the Modal layer keeps selection inside. **No keyboard hotkeys** (no 1-6
  keys) and no B / Esc close found in the copies; only the CloseBtn closes (524-534).
- **Motion already there:** Pop transition (SP:111); card hover 1.035 / press 0.97 tween 0.12 s on a "HudHover" UIScale
  (203-207); splat pop 0.4→1 in 0.3 s (553); icon pop-in 0.3→1 in 0.3 s (434); re-roll pop 1.4→1 in 0.28 s + random
  ±10° (377-378); icon drop scale→0 in 0.12 s (382-393); winner pop (620). Text via `UiFx.SetText` (no tween) (FX:1569-1585).
  No InkSplat / ooze / drips / wipes on this screen.
- **VoteModel** (VM, pure): `OptionView { MapId, Name, Votes, Mine, Leading, Winner, Voters? }`; `View { Options, Total,
  SecondsLeft, MyVote, WinnerMapId, Phase: "Open" | "Locked" | "Revealed" }` (17-38). Name = DisplayName, else
  `prettify(MapId)` (camel-case split) (44-47, 101); Votes floored ≥ 0; max 6 options; Mine = server MyVote (valid option),
  else the pending vote until a winner exists; Leading = best > 0 and Votes == best (ties lead together); `SecondsLeft =
  max(0, ceil(EndsAt − ServerNow − 1e-6))`; Phase = Revealed (winner) / Locked (0 s) / Open (85-136). `canVote` (139-149),
  `voters` sanitiser (50-63), `shownVoters` (70-82).
- **VoterIcons** (VI, pure): icon height 0.46 of the card (width 0.46 / card aspect, default aspect 2.75), margin 0.035,
  `MaxPerCard 12`, 40 random tries keeping the spot farthest from other icons, never over the name / count rects, re-roll
  cooldown 0.3 s; random per client, not synced (1-27, 48-56, 73-117). Token = clone of `Slot2.Vote1` (Splat tinted with the
  voter's ink) + a round `Ring` (voter ink, outline (10,7,18), the viewer's ring yellow 2.6 px) + `Photo` =
  `Ui.headshot(userId)` = `rbxthumb://type=AvatarHeadShot&id=<id>&w=150&h=150` (MVS:280-348; UI:142-144); UserId ≤ 0 keeps
  the designer's placeholder Icon (MVS:331-341). Ink = `Store:InkColor(combatant)` (team → paint owner → fallback), else
  neutral (235,235,245) (MVS:271-278; ST:466-478).
- **Template `StarterGui.UI.MapVotingScreen`** (TREE; group333_export/README.md:22-41). ScreenGui DesignWidth 1920 /
  DesignHeight 1080, `Figma = Group 333 (326:6290)`, IgnoreGuiInset (TREE:1) + `Scaler` LocalScript (BaseThickness /
  UIShadow / FitLine BigText, StateHovered / StatePressed on buttons; SC:1-148).

| Node | Scale pos / size (design px) | What |
|---|---|---|
| `Screen.VotePanel` (+UIAspectRatioConstraint) | (0.506, 0.512) / (0.555 × 0.758) ≈ 1066 × 819 | the window (TREE:4-5) |
| `VotePanel.Drip1-3` | bottom-left | jelly drips, images (TREE:6-8) |
| `VotePanel.Trim` → `Body`, `Jelly`, `Rim`, `Panel` (Splatter, Shine, Outline) | (0.953 × 0.893) | panel art + dark card backing (TREE:9-24) |
| `VotePanel.CloseBtn` **ImageButton** | (0.950, 0.105) / ≈106 × 110 | Drip, Face, Icon, StateHovered, StatePressed (TREE:25-30) |
| `VotePanel.Slots` | (0.494, 0.455) / (0.796 × 0.602) ≈ 849 × 493 | 6 cards, 2 columns × 3 rows (TREE:31) |
| `Slots.Slot1…Slot6` Frames | (0.471 × 0.294) ≈ 400 × 145 (aspect ≈ 2.76); x 0.236 / 0.760, y 0.147 / 0.486 / 0.853 | UIGradient, UICorner, UIStroke 2.14, UIShadow, Outline › Shine, MapNameShadow + MapName "Name" (FitLine) (TREE:32-136) |
| `Slot2.Vote1…Vote3` | Splat + Icon | vote-splat art; hidden at bind, Vote1 = the token / splat template (TREE:48-56; MVS:121-125, 497) |
| `VotePanel.Title(+Shadow)` "Map Voting", `VoteCount(+Shadow)` "(0)" | (0.210, 0.056) / (0.458, 0.056) | TextLabels FitLine (TREE:137-148) |

  No buttons in the template except CloseBtn; the binder adds per card `Pick`, `Dim`, `VoteSplat1-8`, `VoteTotal(+Shadow)`,
  `Voter<UserId>` tokens, and `Countdown(+Shadow)` on the panel (MVS:126-186, 289, 510-520).
- **Lobby "VOTE plate" (live = LobbyHUDNew's Gamemodes button):** while a vote takes ballots and the lobby screen shows
  (panel closed with X): `LobbyFlow.present().Vote = screenId == "Lobby" and VoteOpen and Phase == "Voting"` (LF:52-54,
  330-339, 420), fed by `onRotation` (LC:1080-1104) → `lobbyBinder:SetVote(shown, "7s")` each frame (LC:785-790, 2205-2209;
  `voteText` = plain ceil → reads "0s" briefly at the end, LC:459-465; VT:71). HudNew: the Gamemodes hotbar button's title
  becomes **"Vote"**, its badge shows the seconds (stamp per second), breath ±2 % + a title hop (HN:59, 505-509, 1311, 1336,
  1340-1348, 1639-1662); press → `actions.Vote` (HN:845-846) → `reopenVote` → UIController/MatchHud `ReopenVote` (false →
  notice "The vote is over") (LC:468-475, 2505); gamepad default selection moves to it (HN:1020; LC:788-789). When the
  vote locks under the lobby: notice "Next map: <DisplayName>" (LC:1091-1101). The parked LobyHUD binder used the orange
  plate "VOTE" (lobby_hud_new/build/pull/LobbyScreen.lua:19-20, 71, 83). The bundle-card popup counts the vote as Busy
  (LC:1799-1802).
- **MatchHud during the vote:** round HUD / CombatText / Tab board off (HUD:2281, 2334-2350); RoundEnd interrupted (A); no
  blur or camera code of its own. On a match server `store.Rotation` is dropped every frame (HUD:1540-1544, 2760-2768).

## D. Map and mode data

- **Rotation maps** (RC:73-76): `TidewaterPlaza` — "Tidewater Plaza", builder metadata SupportedModes "*", MaxPlayers 8,
  IsTestMap false, MinTeamSize 5 (matchmaking/code_map/MAP.md:399-401; RC:89); `TestingMap` — "Testing Map" (seen in the
  10-18 forced vote, remove_test_arena/CHANGES.md:30), IsTestMap true, MaxPlayers 20, MinTeamSize 10
  (matchmaking/code_map/MAP.md:403; RC:75). Both host TeamDeathmatch + CaptureTheFlag. TestArena left on 10-18 (RC:29-32).
  `Starter1v1…4v4` ("Starter Arena 1v1…4v4", Duel only) are matchmaking map pools, NOT in the rotation (QC:187-191,
  231-234; CAT:119-123).
- **Names:** server `DisplayName = MapService:GetMapInfo(mapId).DisplayName` = the model's `DisplayName` attribute,
  fallback the MapId (RS:219-222; WR/…MapService.MapManager.lua:140-156); client falls back to `prettify(MapId)` only when
  empty (VM:101). A second, separate list: UI `Catalog.MAPS` (CAT:116-124) — "two sources for map names" (new_map/PLAN.md:210).
- **Images: none.** No map thumbnail exists ("the vote cards have no thumbnail", new_map/PLAN.md:211-212); ModeCatalog
  `Icon = ""` for every mode (MCAT:27, 43-128).
- **Modes:** rotation `TeamDeathmatch { 600 s, ScoreLimit 100, OvertimeMax 60 }`, `CaptureTheFlag { 600 s, 10, 60 }`
  (RC:77-81). ModeCatalog (MCAT:30-131): TurfWar "Turf War"; TeamDeathmatch "Team Deathmatch" / TDM / #ff4150 / "4v4";
  CaptureTheFlag "Capture the Flag" / CTF / #2f5bff / "4v4"; FreeForAll "Free-for-all" / FFA; GunGame "Gun Game"; Duel
  "Duels"; Dummy (hidden). UI Catalog MODES: same plus "Duel", "Dummy Mode" (CAT:106-114). **No KOTH mode** in code.
- **On screen today:** each card shows only the map's DisplayName; no mode, no picture, no team size. The mode is unknown
  until the lock; after it `RotationState.ModeId` names it (RM:884-886) but MapVotingScreen never reads it.

## E. Specs that pin the vote (newest copies; will need updating)

| Spec (Tests.) | Copy (date) | What it asserts |
|---|---|---|
| Hud/VoteModel | remove_test_arena/delete/after (10-18) | 4 tests: options/counts/names/leaders (#Options 3, Total 6 :36-37); MyVote server or pending; lock at 0 + reveal; bad options, max 6 (:85) |
| Hud/VoterIcons | WR (10-13) | 5 tests: inside card, off name/count, spread, re-roll cooldown, VoteModel voters, and a **template clone** test using `MapVotingScreen.new`, `_userId`, `_random`, `_slots[].Tokens`, `blockedRects` == 2 (:160), `Inspect().Icons`, `Click` (:126-200) |
| Hud/HudScreens | final_gameplay_hud/build/specs/pull (10-21) | `MapVotingScreen` describe (:2502-2546): Phase "Open", Total 3, Options {"A=2","B=1 (mine)"}, Countdown "8s", default selection, `_pick` sends "A", pending MyVote, Revealed/Winner (43 tests in file) |
| Hud/HudData | same (10-21) | `MatchHud.wanted` shows only MapVotingScreen in Voting, closed-for-this-vote, reveal in Loading (:195-208); X closed stays closed across EndsAt moves (:250-262); close / reopen (:266-293) |
| Hud/DeathFlow, Hud/HudCues | deathscreen_final/build/specs/check_src (10-21) | late-bind screen lists include `SCREENS.MapVotingScreen` (DeathFlow :621, :796; HudCues :119) |
| UIKit/UiScreens | final_gameplay_hud/build/specs/pull (10-21) | **24 registered screens** (:32-40, :281-282; KEYS:257-293), ResultsScreen < MapVotingScreen (:65), MapVotingScreen frees the cursor (:113-118) |
| UIKit/OpenWipe / Lobby/LobbyCamera | 10-21 / lobby_hud_new/build/before (10-19) | MapVotingScreen has no OpenWipe (:76) / keeps the cursor free (:115) |
| UIKit/Contracts | matchmaking/build/banner/code/specs (10-20) | RequestMapVote owner + payload (:20), accepts / rejects (MapId "", 65 chars, number) (:100, :135-138), RotationConfig VoteDuration 10, VoteOptions 3, VoteEarlyLock 1.5, VoteLockWhenAllVoted false (:197-200) |
| QA/Integration/RemoteFuzz | matchmaking/build/srv/before/specs (10-20) | RequestMapVote fuzz template (:210) |
| Rotation/RotationMachine | WR (10-13) | 40 tests; vote: results→vote→lock→next map + different mode, `#vote.Options == 2` (:318-380, :336), no votes random (:383), Voters order (:413), full VoteDuration (:445), early lock opt-in (:481), "three of four maps offered" (:527-542), overrides (:591) |
| Rotation/RotationRules | WR (10-13) | PickVoteOptions min(VoteOptions, #maps) (:198), tally (:215), ties (:222), PickMode (:240) |
| Rotation/VoteCountdown | WR (10-13) | 4 tests: live config no early lock, solo 10…1, two humans, guard 8→2 (:131-197) |
| Rotation/AdminRound, Admin/MatchCommands | WR (10-13) / remove_test_arena/delete/after (10-18) | StartNextRound locks the vote, pins in options + win, SkipVote Opened / Locked (:107-324); `skip` opens / locks (:559), map / mode (:621-653) |
| Rotation/Integration/RotationLive (+FreshBotsLive, FriendsLive, Data/RewardShareLive) | matchmaking/build/srv/after/specs (10-20) / WR / settings_inkshot (10-15) | live vote: VoteDuration 2.5, #Options = min(3, candidates), RequestMapVote dispatch, Voters, winner (:41, :306-326); others only override VoteDuration (6 / 2.5 / 2.5) |
| Lobby/LobbyFlow, Lobby/LobbyHudNew, Lobby/LobbyScreens, Lobby/LobbyHud | lobby_hud_new/build/code/specs (10-19) / matchmaking/build/banner/code/specs (10-20) | lobby screens hidden in Results / Voting, LOBBY / X bring the lobby back, VOTE plate only on the lobby screen (LobbyFlow :210-303); HudNew `SetVote` → title "Vote", press → actions.Vote (:214-224); old Hud OrangePlate "VOTE" (rollback binder) |

## F. Match servers (matchmaking phase 2, 10-20/21)

- `Deployment.Mode = "LobbyAndMatch"`, same place; Duels 1v1-4v4 vs bots, arcade CTF / TDM / FFA ≤ 4 humans with
  join-in-progress (QC:97-98, 352; MMC:40-54, 100-104).
- **No vote there:** RotationService does not boot (RS:123-128); the client drops any rotation state (HUD:2760-2768,
  live-verified 10-21, final_gameplay_hud/build/CHANGES.md:158-166); LobbyFlow is disabled (LC:198-200).
- **Round end:** MatchService Results = MatchConfig's 20.35 s (MC:82, 92; no rotation durations). The client prepares
  the RETURNING TO LOBBY picture at Results start and shows it under a lime wipe `ReturnLead` 1.6 s before Results end
  (T ≈ 18.75; T3M:242-245), at Resetting, or on Notify MatchTrip Leave (MTC:16-20, 59, 662-669, 695-701); TeleportScreen order 69. The
  server teleports everyone at **Resetting + ReturnDelay 1 s** (MPR:20-21, 76, 401-413; QC:405).
- **No next round on a match server:** each arcade match is one match, then everyone goes back to a lobby (MMK:53-57; D13
  matchmaking/PLAN.md:283). OpenMatches keeps a server open to late joiners only while it has < MaxHumans 4 humans and
  > 60 s on the clock (OM:12-14; QC:410). Duel "ROUND n" banners are rounds inside one match, not new matches (MTC:12-15).
- **What a vote there would need:** (1) a server producer (RotationService is off; a match-server vote module, or reuse
  RotationRules + the RotationVote shape) and a "next match on this server" loop instead of `ReturnAll` at Resetting
  (MPR:401-413), MatchService Results = show + vote (SetPhaseDurations), roster kept (bots refilled, OpenMatches refreshed);
  (2) a candidate pool: today Duels have ONE map each (`MapPool = { StarterNvN }`, QC:187-191) and arcade pools are the
  quick-play maps, which skip test maps → Tidewater only (matchmaking/code_map/MAP.md:403-405) — nothing to vote on;
  (3) client: stop clearing / gating on store.Rotation (HUD:2760-2768, 2266-2281), move RETURNING TO LOBBY after the vote
  (MTC:59, 695-701), and decide what X does without a lobby (LC:198-200).

## G. Audio

- **The vote's cues** (FX:112-125 → AC cues :265-279): `UiFx.Sounds.VoteTick` = "UiVoteTick" (sample Tick 9119978034, UI
  bus, gain 0.24, max 2, min gap 0.08, pitch 1.2) once per second at 5…1 s while Open (MVS:638-641; AC:107, 278);
  `VoteLock` = "UiVoteLock" (UiConfirm sample 9119977025, gain 0.3, pitch 0.9) at Open→Locked or at the reveal
  (MVS:642-647; AC:151, 279); `Confirm` = "UiConfirm" on a vote (MVS:463); `Drip` = "UiDrip" (Drip sample, 0.24) on a
  re-roll (MVS:379; AC:105, 273); `Back` = "UiBack" on the X (MVS:527; AC:152, 268).
- **From the kit:** open / close "UiOpen" / "UiClose" (Whoosh 9119739860, 0.16 / 0.13) by ScreenPolicy (SP:85-86, 111;
  AC:97, 274-275); card hover "UiHover" (UiFx default, the Pick buttons don't override HoverSound) (FX:81, 1027; AC:265);
  a press on a disabled (locked) card "UiError" (FX:82, 1072; AC:153, 271); also available: "UiClick" (AC:266),
  "UiSplatIn" / "UiSplatClear" (AC:276-277). UI bus gain 0.9 (AC:297).
- No results / vote music bed: Ended / Results / the vote are silent apart from stingers (tester_build/audit/DIGEST.md:666-669).
  The UI cues are not in AudioFX CueMapping's USED_CUES (settings_inkshot/build/audio/after/Tests.AudioFX.CueMapping.spec.lua:21-34).

## H. Unknowns — re-check live in Studio

1. **Stale-risk copies (older than 10-20):** MVS, VM, VI, SC, RR (10-13), TREE (10-14), RQ (10-14), the RotationMachine /
   AdminRound / VoteCountdown / VoterIcons spec copies (10-13), VoteModel.spec (10-18). No later build in `reference/` touched
   them (grep), but re-pull and compare checksums (table above) before editing.
2. Re-dump `StarterGui.UI.MapVotingScreen` (asset ids, Enabled = false template, any edit since 10-14) and confirm UiScreens
   still binds it as one of 24 screens.
3. **Lobby players see the show + vote** on lobby servers (code path A); since 10-20 SPAWN opens Gamemodes and no card
   deploys into the rotation (MMK:29; LC:2516-2524), so rotation rounds are mostly bots-only yet still interrupt every lobby
   player each round (menus close at Results start, LF:308-323). Not seen in any playtest record; verify (and whether the
   matchmaking banner over the vote is fine).
4. Live map attributes: TestingMap DisplayName / SupportedModes, Tidewater SupportedModes (matchmaking/code_map/MAP.md:715-723).
5. Voter icon colours for lobby voters (TeamId 0 → paint owner / fallback colour) — never checked.
6. Refused votes are invisible to the player (Notify MapVote unread; the pending card reverts after 2 s) — confirm no client
   handler exists in the live place.
7. `Inspect().Voting` keeps "NEXT!" after the vote (Step stops when hidden) — cosmetic (memory bugfix-batch-2026-10-11;
   tester_build/PLAN.md:564).
8. No gamepad B / Esc close and no keyboard voting keys found; confirm in UiScreens / InputRouting.
9. A late joiner during the vote: the 10 s loading screen V2 likely covers most of it (not traced).
10. Real reveal length (Loading + MapReady up to 6 s) and whether the vote panel hides exactly at Intro.
11. During a Studio matchmaking trip the lobby rotation is paused and republishes "Loading" (MMC:88-91): no vote then.
12. **Design deltas vs `../figma/mapvoting_frame.png` (observed, not code):** "VOTING" title, **3 cards in one row** with
    mode-like art (crossed flags = CTF, team figures = TDM), voter splat tokens on the art, a progress bar under the cards, no
    X / count / seconds visible. Today the server sends 2 map-only options (VoteOptions 3 > 2 maps), no art exists, and the
    mode is decided after the lock — map × mode options or a 3rd map need server + data changes (B, D).
