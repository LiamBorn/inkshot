# Pick A Map — code map of today's vote (2026-11-17)

Read-only map for the plan that replaces the live vote screen (`StarterGui.UI.MapVotingScreen`, Version "InkShotVote",
binder `MapVotingScreenV2`) with the Figma **Pick A Map** board. Studio was not opened; every fact is from local files.

**Code state used.** The verified whole-place dump of **2026-11-14 02:36Z**: `reference/audit_cleanup/dead_code/dump/src/`
(file = `s<checksum>_<bytes>.lua`, path → file in `dump/tree.json`, attributes in `dump/extras.json`). The
`dead_code/test_dump/` named in the brief is an earlier tooling run (its tree has checksum 0) and is **stale for 20+
of the scripts below**, e.g. MapVotingScreenV2 102,371 B there vs **104,558 B live** (VoteCooldown, 11-14), MatchVote
40,104 vs **42,362** (arcade pool rule + `NotInMatch`, 11-12), the dispatcher 3,135 vs **3,508**, MapPictures 2,023 vs
**2,163** (deep-frozen), QueueConfig 28,474 vs **31,132**. Later than the dump and not vote-related: audit-hud-ui's
MatchHud 166,381 B (11-14 ~04Z, no vote hunk) and audit-server's QueueConfig 33,037 B (Regions; Arcade block unchanged).
Line numbers are the dump files' (aliases in "Files used" at the end).

Status: ✅ live already · 🆕 small client work · 🔧 needs a new system (server data / a new source of truth).

### Read first (the facts most likely to bite the new screen)
1. **The vote runs in two places**: every lobby server's bot rotation, and every **arcade match server** (Quick CTF /
   TDM / FFA) after each match; the winner plays **on the same server**. Duels never vote.
2. **A card is a map + a mode**, fixed order **CTF · TDM · FFA**. FFA is **Testing Map only** (since 11-07). On arcade
   servers today the three cards are **Tidewater Plaza (CTF) · Tidewater Plaza (TDM) · Testing Map (FFA)**; the Figma
   board's "Tidewater · Testing · Tidewater" order cannot come from today's options. Without the mode tag two cards
   read the same map name.
3. `MatchHud.votePayload` sends `{ OptionId }` **only when the bound screen's `Inspect().Design == "V2"`**, else
   `{ MapId = <option id> }`, which the server refuses (`NotAnOption`). A new binder must report Design "V2" or the
   payload rule must learn the new design (HUD:1259-1269).
4. The dispatcher, two specs and `rollback_all.lua` all key on `Version == "InkShotVote"` (+ `Drafts.MapVotingScreen_V2`
   for the parked copy). A new Version needs a dispatcher branch and the old template parked under that exact name.
5. **Level + XP exist** (ProfileView `Level` 1-100, `Xp` inside the level, `XpToNextLevel` = 800 + 350 × Level) and the
   vote binder already holds them (`store.Profile`), but **no live screen draws a level badge or XP bar**.
6. The version line already exists on this screen (`Board.Version`, refreshed every 1 s via the shared
   `LobbyController.LoadoutModel.version`). Commit / branch / server id: no source in the place.

---

## A. The vote flow today (server)

### A1. Where it runs

| Item | Live module · function (alias:line) | Data / default | Status |
|---|---|---|---|
| Lobby rotation | `ServerScriptService.Server.Services.RotationService` boots the rotation only off match servers: `rotationAtBoot()` RS:137 (`RotationConfig.Enabled == true and not Deployment.IsMatchServer()`); machine `RotationService.RotationMachine` (phases Loading → Round → Results → Voting → Loading) | `RotationConfig.Enabled = true` RC:90 | ✅ |
| Who sees the lobby vote | state to every player (per recipient); a lobby viewer (Deployed false) is **not pulled in**: the vote starts closed and the lobby's **VOTE** button opens it (`MatchHud.lobbyViewer` HUD:1750, `_closedVote` HUD:3096; `LobbyFlow.PullLobbyIntoRoundEnd = false` LF:96; button `HudPolished.VoteTitle = "VOTE"` HP:73, `SetVote` HP:2735, fed by LC:818) | rotation rounds are mostly bots-only since matchmaking | ✅ |
| Arcade match servers | `MatchmakingService.MatchPlaceReceiver` makes one `MatchmakingService.MatchVote` per server when `MatchVote.votesAfter(queueId)` MV:214 (arcade playlist + `QueueConfig.Arcade.NextMatchVote` + ≥ 1 vote mode) MPR:1478; sets ReplicatedStorage attr **`MatchNextVote = true`** MPR:92 (client: no RETURNING TO LOBBY, MTC:203) | arcade = Kind "QuickPlay" with `MaxHumans` (4): QuickCaptureTheFlag / QuickTeamDeathmatch / QuickFreeForAll (QC:245-271, `MatchVote.arcadePlaylistFor` MV:171) | ✅ |
| Duels / custom / ranked | never vote (`votesAfter` false): back to a lobby after the show | — | ✅ |
| Requests | one `RequestMapVote` handler per server (RotationService RS:488); a match server's MatchVote takes them first through `RotationService:SetVoteDelegate` RS:533 | — | ✅ |

### A2. Timing (T = s since MatchService entered Results)

| T | Lobby server (RotationMachine) | Arcade server (MatchVote via MPR) |
|---|---|---|
| 0 | Results: `_resultsEndsAt = now + 20.35` RM:849; MatchService Results = ResultsDuration + VoteDuration = **30.35 s** (`_phaseDurations` RM:415) | `BeginResults(played)` MPR:1642 → opens `showLength()` s later (MV:141: MatchEndConfig MvpLength 6.2 + JudgeLength 6.5 + LineupLength 7.65 = **20.35**, MEC:65-67); Results = `resultsLength()` = 30.35 MV:166 (set before each StartMatch MPR:1497, 1283) |
| 0 → 20.35 | round-end show (MVP → bars → Top 3) | same show |
| 20.35 | first 10 Hz Step past it → `_openVote` RM:1111: Phase **Voting**, `EndsAt = now + 10` | `Step` → `open(now)`: Phase Voting, `EndsAt = now + VoteDuration` |
| 20.35 → 30.35 | ballots; **full 10 s always** (`VoteLockWhenAllVoted = false` RC:108; early lock code RM:1296 only when true, `VoteEarlyLock = 1.5` RC:107) | ballots; no early lock in MatchVote (0 hits) |
| ≈ 30.35 | lock at `EndsAt` (Step) or MatchService **Resetting** → `_closeRound` RM:868 → `_lockVote` RM:1213, whichever first: Phase **Loading** + `WinnerOptionId` / `WinnerMapId` | lock at `EndsAt` (Step MV:872) or Resetting → `Lock()` MPR:1646: Phase Loading + winner |
| +1 s | Resetting (MatchConfig 1 s, MC:95) → idle → next round's Loading (1 s, MC:91) | Resetting 1 s → idle → `startNext` MPR:1244 (waits ≤ `IDLE_WAIT` 5 s) → `StartMatch(winner)` here; no countdown / PrematchHold on a next match (round_countdown/CHANGES.md:19) |
| Intro | rotation Phase **Round**, `_vote = nil` RM:835 → the screen hides | `Clear()` MPR:1654 → Phase "Round", no Vote; the client also drops it once a live match phase starts (`keepsRotation` HUD:1729, `LIVE_PHASES` HUD:242 = Intro/Playing/FinalPhase/Ended) |

So the reveal reads ≥ ~2 s (Resetting 1 s + Loading ≥ 1 s) before Intro clears it. Client side: a clear winner shows
0.15 s after the lock (`LOCK_REVEAL` V2:328); ties roll from lock + 0.1 s for 1.15 s (V2:329, VM:189); on hide the
screen pops out (Pop Out 0.16 s, SP:145) and the blur lifts over 0.3 s (`BLUR_LIFT` V2:336, watchdog V2:1883).

### A3. How options are built (map + mode per card)

| Rule | Where | Detail | Status |
|---|---|---|---|
| One card per vote mode, in order | lobby `RotationConfig.VoteModes = { "CaptureTheFlag", "TeamDeathmatch", "FreeForAll" }` RC:111 → `RotationMachine._modeOptions` RM:977; arcade `QueueConfig.Arcade.VoteModes` (same list) QC:533 → `MatchVote.pickOptions` MV:283 | both call `RotationRules.PickModeOptions` RR:277; a mode no candidate hosts drops out (2 cards); max 4 cards client-side (VM:186) | ✅ |
| Option id | `RotationRules.OptionId` RR:261 | `"<MapId>:<ModeId>"`, e.g. `TidewaterPlaza:TeamDeathmatch` (≤ 64 chars) | ✅ |
| REPLAY | `VoteReplay = true` RC:112 / QC:535 | the mode just played keeps the map just played (`Replay = true`); every other mode takes a random host, **avoiding the map just played** when another host exists | ✅ |
| Lobby hosts | `RotationConfig.Maps` RC:95-96, filtered at runtime (map present, `MapService:SupportsMode`, `MapSupport.CanHost` spawn / flag check; RS candidates) | **TidewaterPlaza: TDM, CTF** · **TestingMap: TDM, CTF, FFA** (MinTeamSize 10). FFA → always Testing Map; CTF / TDM → whichever map the last round did not use (REPLAY keeps it) | ✅ |
| Arcade pools (11-12 rule) | `MatchVote.listedMaps` MV:407 + `arcadeCandidates` MV:440 | per mode: the arcade playlist's `MapPool` if set (QuickFreeForAll `{ "TestingMap" }` QC:269) else the RotationConfig maps hosting it; kept if the place has the map and it supports the mode (`Catalog.GetMapsForMode` MCAT:196); **real maps before test maps** (TestingMap is `IsTestMap`). Result: **CTF → Tidewater, TDM → Tidewater, FFA → Testing Map** | ✅ |
| Tidewater excludes FFA | map attr `SupportedModes = "TurfWar,TeamDeathmatch,CaptureTheFlag,GunGame,Duel,Dummy"` (builder `DevTools.MapBuilders.TidewaterPlaza`; ffa_testing_map/CHANGES.md §1) | Testing Map's own SupportedModes string is not in any local file; it hosts FFA (forced FFA rotation round played on it 11-07) | ✅ |
| Starter arenas | `SupportedModes = "Duel"` (MapBuilders.StarterArena) | never in a vote | ✅ |
| No-vote fallback | arcade `MatchVote.randomNext` MV:386 (show cut short: a random option, another mode than the one played); lobby `_randomRound` | — | ✅ |
| Admin pin (lobby only) | `map` / `mode` → `SetNextRound`: the pinned pair replaces the card of its mode and wins the lock (RM header, `_lockModeVote` RM:1175) | client re-keys a swapped card mid-vote (V2 `_syncOptions` V2:1635) | ✅ |

### A4. The state sent to clients

Remote `RotationStateChanged` (s2c, per recipient) REM:166; types NET:679-716; built by `RotationMachine.GetState` RM:525
and `MatchVote GetState` MV:586 (adds `Source = "Match"`, Deployed default true). Client: Bindings BIND:210 →
`store:OnRotation` ST:608 → `store.Rotation`.

```lua
RotationState = { Phase: "Round"|"Results"|"Voting"|"Loading", MapId, ModeId, RoundEndsAt?, Vote?, Deployed, Source: "Match"? }
Vote = { Options = { RotationVoteOption }, EndsAt: ServerTime, MyVote: string?, WinnerOptionId: string?, WinnerMapId: string? }
RotationVoteOption = { Id, MapId, ModeId?, DisplayName (the MAP's), Replay: boolean?, Votes: number, Voters: { UserId } }
```
`Voters` = human UserIds, oldest ballot first (a change moves you to the end); bots never vote. Vote is present only in
Voting / Loading. Counts are coalesced to the next 10 Hz Step. On match servers only the match's players get it.

### A5. Remote, payload, answers, refusals

| Item | Where | Data | Status |
|---|---|---|---|
| `RequestMapVote` (c2s) | REM:90 `c2s("MapVoteRequest", "RotationService", 5, 2, …)` | rate limit **burst 5, 2 / s**; over it the request is dropped **without an answer** | ✅ |
| Payload | NET:141 `{ OptionId: string?, MapId: string? }`; validator `mapVote` RQ:71-81 | **exactly one** field, 1-64 bytes UTF-8; `{ MapId }` = the V1 rollback (first option on that map); `OptionId = "Lobby"` reserved = "leave now" on an arcade server | ✅ |
| Client send | `MatchHud._vote` HUD:1239 → `Net.Fire("RequestMapVote", MatchHud.votePayload(screen, id))` HUD:1259 | `{ OptionId }` only if `Inspect().Design == "V2"` (gotcha 3) | ✅ |
| Answer | `Notify { Kind = "MapVote", Data = { Ok, Reason?, OptionId?, MapId? } }` RS:506/523, MV:866 → BIND:212 → `store:OnVoteAnswer` ST:619 → `MatchHud._voteAnswer` HUD:1980 → `screen:OnVoteAnswer` | every ballot answered | ✅ |
| Refusal reasons | lobby `RotationMachine.SubmitVote` RM:1236: `Disabled`, `NotVoting` (not Voting / locked), `NotAnOption` (+ `Failed`); arcade MV:750-824: `Disabled`, `Leaving`, `NotVoting`, **`NotInMatch`** (not one of the match's players, 11-12), `NotAnOption`, `Failed` | refusals reported `Rotation.VoteRejected` (Info); "Lobby" on a lobby server = NotAnOption, no report | ✅ |
| Ballot rules | one per player, changeable until the lock; same ballot again = no-op; a leaver's ballot is dropped before the lock | — | ✅ |

### A6. Lock, ties, winner

- Tally `RotationRules.TallyVotes` RR:193 (MatchVote reuses it, MV:354): most votes; **ties and zero votes → random
  among the tied, picked by the server**. The winner sets map **and** mode (`WinnerOptionId`, `WinnerMapId`).
- The client only *shows* the server's pick: roulette over `VoteModel.rouletteCandidates` VM:419 (tied leaders, all
  cards when nobody voted; none for a clear winner or a pin), hops `VoteModel.rouletteHops` VM:385 (0.07 s, ×1.22 up to
  0.26 s, 1.15 s, 8 hops), landing on `WinnerOptionId`.
- Arcade extras: the server's open-match entry is re-listed under the winner's mode (`OpenMatches.moved` OM:261); no
  late joiners while < `OpenMatchMinTimeLeft` 60 s on the clock QC:491. Leave from the vote: `OptionId "Lobby"` →
  Notify MatchTrip Leave, trip back after `LeaveLead` 1.6 s QC:538 (MTC:850-903).

### A7. Server switches

`RotationConfig.VoteModes` (nil = map-only cards, mode picked after the lock: rollback) · `RotationConfig.VoteReplay` ·
`VoteDuration 10` · `ResultsDuration 20.35` · `QueueConfig.Arcade.NextMatchVote = true` QC:531 (false = everyone back
to a lobby after the show) · `Arcade.VoteModes / VoteReplay / LeaveLead`.

---

## B. The live client screen

### B1. Dispatcher + binder API

| Item | Where | Detail | Status |
|---|---|---|---|
| Dispatcher | `…UIController.MatchHud.Screens.MapVotingScreen` DISP:19-22 | `Mark = "Version"`, `MarkValue = "InkShotVote"`, `DetectPaths = { "Screen.Board.Cards.Card1.Clip.Picture", "Screen.Board.Cards.Card1.Picture" }`, `Binders = { V1 = "MapVotingScreenV1", V2 = "MapVotingScreenV2" }`; anything else → V1 (Group 333 binder) + one warning (DISP:60-64, 11-12) | ✅ |
| V2 API | `MapVotingScreenV2` (104,558 B) | `.new(gui, store, onVote(optionId), onClose(), options?)` V2:958; `:Step({ Now, ServerNow })` V2:1708; `:GetDefaultSelection()` V2:1559; `:Reset()` V2:2675; `:Inspect()` V2:2726; `:Click(id)` V2:1546 (option id or MapId); `:OnVoteAnswer(data)` V2:1519; `:Close()` V2:1486; `:Destroy()` V2:2857; statics `.layout(count)` V2:728, `.pictureHolders` V2:935, `Design = "V2"` V2:303, `RuntimeAttribute = "MapVoteRuntime"` | ✅ |
| Test hooks | `_press(index)` V2:1498, `_key(1..4 \| "Back")` V2:1503, `_outside()` V2:1514; fields `_userId`, `_random`, `_lowQuality` | specs use them | ✅ |
| Options | `{ LowQuality, Random, UserId, PlaySound, Pictures, Live, BlurParent }` (specs; MatchHud passes none) | — | ✅ |
| MatchHud wiring | bind `try(SCREENS.MapVotingScreen, …MapVotingScreen.new(gui, store, _vote, _closeVote))` HUD:1191; wanted `[MapVotingScreen] = showVote` HUD:2653 (`showVote` = Vote present, Phase Voting/Loading, not closed HUD:2589); Show with `Select = voting:GetDefaultSelection()` HUD:2857-2864; `voting:Step(frame)` every frame while wanted HUD:3354; new vote → `Reset()` HUD:3096 | `frame` also carries `Dt`, `Device`, `Camera` (HUD:3178-3184); V2 reads only Now / ServerNow | ✅ |
| Close / reopen | `_closeVote` HUD:1959 (→ OnVoteClosed → lobby); `ReopenVote` HUD:1999 (only while `voteOpen` HUD:1992); `ClickVote` HUD:3505 | lobby VOTE button → `ReopenVote` | ✅ |

### B2. What it draws

| Part | Where | Detail | Status |
|---|---|---|---|
| Cards | `layout(count)` V2:728; `_applyLayout` V2:1580 | 3 = as drawn (393 × 210 design px, 16 px gaps, panel 1252 × 241); 2 = centred on a narrower panel; 4 = ×0.8 with Card4 cloned from Card3; 1 = no vote, shows NEXT! (V2:1820) | ✅ |
| Card face | `_syncOptions` V2:1635 | map name = `option.Name` (DisplayName); **mode tag** = `VoteModel.modeShort` VM:236 (CTF / TDM / FFA, D7); **REPLAY!** unit when `Replay`; picture = `VoteModel.mapPicture` VM:502 (none → the card's own face, no wrong picture) | ✅ |
| Voter splats | `_splatFor` V2:2262, `_drawVoters` V2:2305, `Models.VoterField` | white splat (77 px) + **44 px headshot** `rbxthumb://type=AvatarHeadShot&id=<id>&w=150&h=150` V2:2281; **yours ×1.15 + lavender `Ring`** V2:2377; soft circles r 25 px jostle in the card's top 66 % off the tag box; wander 10 / 6 px/s; a change flies on a 70 px arc in 0.42 s; a leaver dries 0.5 s (VF:70-95); placements random per client (not synced) | ✅ |
| Crowd | `VoterField.crowdScale` VF:131, Cap 12 | ≤ 5 full size, 6-8 ×0.86, 9+ ×0.74; over 12 → 11 splats + a **"+N"** splat at the card's top-right (`_drawPlus` V2:2406) | ✅ |
| Your pick | card `Mine` (4 px white frame) + runtime `Glow` (lavender 9 px stroke, breathing) | hover / pad selection = `Focus` 3 px frame 75 % + ×1.035, 4 px up, in 0.1 / out 0.12 s, a ±2 % / 1° wiggle (V2:2121) | ✅ |
| Timer bar | `_drawBar` V2:2468, `VoteModel.voteClock` VM:467 | track opens from its centre (v 0.62 → 0.97); fill from a 20 px dot to the full width, linear from `EndsAt − 10` to `EndsAt` (**middle-out**); **I4** a 120 px white shine each second (0.25 s) V2:2511; **I5** last 3 s: ×1.3 tall + 35 % flash per tick V2:2488; **R1** lock: ×1.45 pop + flash, fades 1.2 → 1.5 s after the lock, 12 lavender droplets | ✅ |
| Reveal | `_phases` V2:1756 | title VOTING → **NEXT!** V2:1803; winner ×1.1 + 8 px up (0.45 s), others ×0.94 + 55 % dim (V2:2139); lavender goo burst; roulette = a 5 px frame hopping the tied cards | ✅ |
| Idle | `_drawCard` V2:2100 | picture drift in its overscan (12 s × 9 s ellipse), halftone drift, glint every 4.5 s (cards 0.6 s apart), stars twinkle + sparkle, REPLAY! sways ±3° / ±4 % | ✅ |
| Version line | `Board.Version` V2:1021, `_drawVersion` V2:2553 | see E | ✅ |
| Title text | `_label = "VOTING"` V2:1127, Reset V2:2719 | hard-coded strings | 🆕 for "PICK A MAP" |

### B3. Input, close rules, refusals

| Input | Where | Detail | Status |
|---|---|---|---|
| Mouse / tap / pad A | runtime `Pick` TextButton per card (UiFx.Button Hover/PressScale 1, no sounds/ring/drips; `SelectionImageObject` = an empty frame so the hover look is the selection look) V2:766-827 → `_pick` V2:1381 | your own card again = your splat hops + UiDrip; locked = UiError, nothing sent | ✅ |
| Pending vote | `_pick` | shown at once, cleared when the server's MyVote matches or after `PENDING_TIMEOUT` 2 s V2:325 | ✅ |
| Vote cooldown (11-14) | `MapVotingScreenV2.VoteCooldown = true` V2:309, `spendVote` V2:1369 | client copy of the server budget (burst 5, 2 / s, 0.25 s margin): a change over it does nothing (no send, no sound) | ✅ |
| Keys 1-4 | CAS `"MapVoteKeys"` at **priority 3070** V2:337-338 (`_bindKeys` V2:1436), `VOTE_KEYS` V2:355 (One…Four + Keypad) | bound only while live, open and unlocked; Studio's simulated number keys do not reach the game (10-23 record) | ✅ |
| Gamepad | `GetDefaultSelection` V2:1559 → `VoteModel.defaultCard` VM:371 (your vote, else the middle card); `UiFx.LinkSelection(picks, "Horizontal", false)` V2:1612 (← →, no wrap); Results layer is Modal (SelectionGroup) | — | ✅ |
| Close (lobby only) | CAS `"MapVoteBack"` Esc / ButtonB at 3070 (`_bindBack` V2:1460); full-screen `Outside` button + `Shield` over panel/title/bar V2:1197-1198 | `_canClose` V2:1321 = not deployed (Player attr `Deployed`, V2:1300) **and** not a match server (`Source == "Match"` or ReplicatedStorage `ServerRole == "Match"`, V2:1312); elsewhere Esc passes to Roblox's menu | ✅ |
| Arcade leave | the show's LOBBY / L → `RequestMapVote { OptionId = "Lobby" }` (MTC:903) | the vote itself has no close there | ✅ |
| Refused vote | `OnVoteAnswer` V2:1519 | `Ok = false` → pending dropped, your splat flies back, UiError | ✅ |

### B4. Sounds (UiFx.Sounds FX:112-125 → AudioConfig AC:297-311)

UiOpen / UiClose (ScreenPolicy show / hide) · UiHover (hovering an open card) · UiConfirm (vote / change) · UiDrip (your
own card) · UiError (locked press, refusal) · UiSplatIn at 0.35 volume, ≤ 1 per 0.15 s (others' ballots, V2:330) ·
UiVoteTick (5…1 s; roulette hops at pitch 0.8) · UiVoteLock (lock; the reveal after a roulette) · UiBack (lobby close). ✅

### B5. Blur, tint, podium hold, low graphics

| Item | Where | Detail | Status |
|---|---|---|---|
| E1 tint | `_environment` V2:1826-1845 → `Screen.Tint` (#0B0816) | 18 % (match / deployed), 12 % (lobby viewer), over 0.4 s | ✅ |
| E1 blur | `_setBlur` V2:1847 → Lighting `BlurEffect "MapVoteBlur"` | **14 px** (match), **8 px** (lobby), 0 on low graphics; lifted 0.3 s by the watchdog when MatchHud stops stepping | ✅ |
| D6 podium hold | `RoundEnd.HoldUnderVote = true` RE:168; MatchHud passes `Hold = showVote and not lobbyViewer` HUD:3153 | the Top 3 stage keeps stepping, blurred, behind the vote | ✅ |
| Low graphics | `defaultLowQuality` V2:658 (SavedQualityLevel 1-3, not Automatic) | no blur, droplets, goo burst, picture/halftone drift, glint, star twinkle / sparkle | ✅ |
| Reduce Motion | ignored (game-wide rule) | — | ✅ |

### B6. Switches and rollback

`MapVotingScreenV2.VoteCooldown` · dispatcher Version mark · `RotationConfig.VoteModes` · `QueueConfig.Arcade.NextMatchVote`
· `RoundEnd.HoldUnderVote` · `LobbyFlow.PullLobbyIntoRoundEnd`. Full rollback: `reference/map_voting/build/lead/rollback_all.lua`
(Edit, `DRY` flag): asserts `UI.MapVotingScreen` has Version "InkShotVote", parks it as `Drafts.MapVotingScreen_V2`, puts
`Drafts.MapVotingScreen_Group333` back, and flips the 4 switch lines (each must be found exactly once). VoteCooldown's
own undo: `ServerStorage.AuditRollback.Hud.MapVotingScreenV2_before` (BeforeSum 4244628179).

### B7. Template the binder reads (`StarterGui.UI.MapVotingScreen`, attrs at 02:36Z: Version "InkShotVote", Figma "1259:419 MapVoting…", Built "template_v2.lua 2026-10-22", DesignWidth/Height 1920/1080)

`Screen` { `Tint`, `Board` (centred **16:9 UIAspectRatioConstraint, FitWithinMaxSize**, map_voting_figma_export/build.lua:377-386)
{ `Title` { `Label`, `StarL/StarR` { `Sparkle` }, `LineL/LineR` }, `Panel`, `Cards` { `Card1..3` { `Face`, `Clip` { `Picture`
(Size 1.06, attr `Overscan`), `Grain`, `Shade`, `Halftone`, `Gloss`, `Glint`, `Voters` }, `Border`, `MapName`, `ModeTag`,
`Replay`, `Dim`, `Mine`, `Focus` } }, `Bar` { `Track`, `Fill` { `Shine`, `Flash` } }, `Version` }, `Templates` { `VoterSplat`
{ `Splat`, `Head` { `Photo` }, `Ring` }, `PlusSplat` { `Splat`, `Count` }, `Drop`, `Burst` } }. Required by `new`:
`Screen`, `Screen.Board`, `Board.Cards`, `Cards.Card1`, `Card1.Clip.Picture` (V2:965-969). ScreenGui: IgnoreGuiInset
true, ScreenInsets DeviceSafeInsets, ResetOnSpawn false (template_v2.lua:91-95). Runtime instances carry attr
`MapVoteRuntime`: Pick, Card4, Glow, Voter_<UserId>, Plus, Drop_n, Burst, FxLayer, BurstLayer, Outside, Shield,
NoSelection, Pose UIScales.

---

## C. MapPictures and map names

| Item | Where | Data | Status |
|---|---|---|---|
| `MapPictures.For(mapId, modeId)` | `ReplicatedStorage.Shared.Config.MapPictures` MP:35 (deep-frozen since 11-13, MP:52) | the mode's picture, else the map's `Default`, else nil (card hides its picture) | ✅ |
| TidewaterPlaza | MP:21-25 | Default `rbxassetid://86001896754087` (deck from above) · CTF `127807476283988` (a base end) · TDM `81297703493685` (centre tower) · FFA `86001896754087` (= Default; FFA never offers Tidewater now) | ✅ |
| TestingMap | MP:27-31 | Default `96577321993672` (arena from above) · CTF `104464226035177` · TDM `99862110954309` · FFA `79866181185643` | ✅ |
| Client lookup | `VoteModel.mapPicture` VM:502 (For(map, mode), then For(map, nil)); preload at bind (`pictureHolders` V2:935, V2:1218) | Studio captures 1024 × 547, cropped 393:210 (map_voting/build/captures/maps/uploads.json) | ✅ |
| Display names | server `MapService:GetMapInfo(mapId).DisplayName` = the map model's `DisplayName` attribute, fallback the MapId (MapService.MapManager:146-151); sent as `option.DisplayName` | "Tidewater Plaza" (MapBuilders.TidewaterPlaza:72), "Testing Map" | ✅ |
| Client fallbacks | `prettify(MapId)` in `VoteModel.buildModes` VM:272 when DisplayName is empty; a second list `UIController.Catalog` MAPS (`TidewaterPlaza = "Tidewater Plaza"`, `TestingMap = "Testing Map"`, Starter1v1…4v4) | two sources of names | ✅ |
| A new map | needs a capture + a MapPictures row (else the plain card face) | — | 🆕 per map |

---

## D. Player level and XP

| Item | Where | Data / formula | Status |
|---|---|---|---|
| Level system | `ReplicatedStorage.Shared.Config.ProgressionConfig` PGC:51-62, 147 | `Level.Start 1`, `Level.Max 100`; **`XpToNextLevel(L) = 800 + 350 × clamp(L, 1, 100)`** (L1→2 = 1,150; L50 = 18,300) | ✅ |
| XP earned | PGC XP rates; `ProgressionService` grants at `MatchService.MatchEnded` (as Results begin), `Rewards.applyXp` RWD:296 (carry-over) | win 1200 / loss 500 / draw ×0.5 + 1 per turf point + 40 per splat; base scaled by participation; 2× XP boosts (Inventory) | ✅ |
| Profile fields | `ProfileView` PT:151-155 (owner only, remote `PlayerDataSync` REM:156); built ProfileSchema PS:2044, 2070-2071 | `Level: number`, **`Xp: number` = progress inside the level**, `XpToNextLevel: number`; at Max level `Xp` is capped to `XpToNextLevel` (bar full) | ✅ |
| On the vote screen's store | Bindings BIND:207-208 → **`store.Profile`** ST:115 (the HUD store the binder already gets) | nil until a PlayerDataSync reaches the HUD; DataService re-syncs on every profile change (`scheduleSync` DS:137, 423) — incl. the match reward before the vote opens | ✅ data |
| Bar fraction rule | `Menus.Model.ProfileModel.card` PM:60, 84-85 | `XpFraction = clamp(Xp / XpToNextLevel, 0, 1)`; text `"1,280 / 1,500 XP"`; "MAX LEVEL" when XpToNextLevel ≤ 0 | ✅ reusable |
| This match's gain | `store.Reward` = `RewardGranted { Xp, Currency, Lines, LeveledUp }` NET:532; `MatchHud.Screens.ResultsScreen.GetXp` RSC:641 returns `{ Fresh, Gained, Coins, Level, ToNext, From, To, LeveledUp }` from store.Reward + store.Profile | `From` = bar before the match, `To` = now (0 → To after a level-up) | ✅ reusable model |
| Lobby copy | `LobbyController:GetData().Level` (ProfileAdapter PA → LobbyData; **no Xp**) | LobbyController is **off on match servers** (LC:201): not usable for the arcade vote | ✅ (lobby only) |
| Other players' levels | not replicated (Keys.PlayerAttributes has `Wins`, no `Level`) | — | 🔧 if voters should show levels |
| Level-up / XP UI today | Top 3 screen's XP strip "+N XP  +N COINS" + **LEVEL UP!** (T3:1454-1524) during the show; the in-match XP Feed is a **coin** feed (GameplayHUDNew.Final.XPFeed) | no level number, no bar | ✅ |
| Existing level badges | ResultsScreen's `LevelBadge.Level` + XP bar (`_drawXp` RSC:671) — **not shown** while the match-end show runs (RoundEnd wants `Board = false`, RE:715); old code-built Menus Home card / PROFILE screen (Level + `Kit.bar` XP bar via ProfileModel) — out of the player flow (Menus "Settings-only mode") | nothing live to reuse as art | 🆕 badge |
| Admin `setlevel` | `AdminService.Commands.setlevel` SETL:2-11 | `Level = clamp(L, 1, 100)`, `Xp = 0`, `TotalXp = max(TotalXp, Rewards.totalXpToReach(L))` (RWD:319); SyncUnlocks + save; no coins, no RewardGranted (a PlayerDataSync follows via DataService:Update) | ✅ |
| Avatar icon | `MatchHud.Ui.headshot(userId)` UIU:142 (same rbxthumb 150 px) with `Players.LocalPlayer.UserId` | — | ✅ helper |

---

## E. The version line

| Item | Where | Detail | Status |
|---|---|---|---|
| Shared formatter | `StarterPlayer…Controllers.LobbyController.LoadoutModel.version(placeVersion, country?, pingMs?)` LM:920 | `"v" .. floor(PlaceVersion) .. " (BETA)"`, then the country name (`LoadoutModel.Countries` LM:211: 43 ISO codes → names, else the code), then `round(ping) .. "ms"`, joined by `" • "` (LM:258); a missing part is left out; Studio = "v0 (BETA)" | ✅ |
| Country / ping | **not shared**: each screen calls `LocalizationService:GetCountryRegionForPlayerAsync(LocalPlayer)` once at bind and `LocalPlayer:GetNetworkPing() * 1000` itself | vote V2:1210 + V2:2566 (every `VERSION_EVERY` 1 s, V2:339; `loadoutModel()` V2:668 requires LoadoutModel lazily) | ✅ |
| Screens with this line | MapVotingScreenV2 (`Board.Version`), Top3Screen (T3:919/1497), StageMapScreen (model.version), lobby HudNew (versionText → LoadoutModel.version), PassController, GamemodesController (`GamemodesModel.version` fallback copy GM:217), WeaponsScreenV2 | text style per screen (HudNew `Versions.White` = white 45 % transparency) | ✅ |
| Other shapes | SettingsFinal `"V" .. PlaceVersion .. " (BETA)"` (own code); GameplayHUDNew.ServerStatus and lobby HudCorner: `"Version N"` + region (ReplicatedStorage attr `ServerRegion`, **set by no server script**, else your country) + ping + FPS chips | — | ✅ |
| Commit / branch / server id (Figma) | not found: no build-info string in the place; `game.JobId` is displayed by no client script | — | 🔧 commit/branch · 🆕 JobId |

---

## F. Screen plumbing

| Item | Where | Detail | Status |
|---|---|---|---|
| ScreenPolicy entry | `UiScreens.ScreenPolicy` SP:122 | `MapVotingScreen = { Layer = "Results", Order = 2, Transition = "Pop", OpenSound = "UiOpen", CloseSound = "UiClose" }`; Results layer SP:77 = DisplayOrder 47, Exclusive false, **FreeCursor true, Modal true** → **DisplayOrder 49**; **no OpenWipe**; Pop In 0.24 / Out 0.16 (SP:145) | ✅ |
| Above it | EquipScreen 53, MatchmakingScreen 54, QuestCompletedScreen 55, SettingsScreen 57, InkSplatterScreen 70 | — | ✅ |
| UiScreens Show / Hide | `UiScreens:Show(name, ShowOptions)` UIS:492; `ShowOptions` UIS:98 = `{ Transition?, Duration?, Exclusive?, Select?, Sound?, Wipe?, OnPresent?, OnReveal? }`; `:Hide(name, { Transition?, Duration?, Sound? })` UIS:459 | MatchHud shows the vote with `{ Select = GetDefaultSelection(), Transition = nil }` (policy Pop) | ✅ |
| Clone + scale | `UiScreens` clones each template once, **strips every script** (the template's `Scaler` LocalScript never runs), attaches `Client.UI.UiScale.Attach(gui)` UIS:272 | UiScale USC:19/76: pixel values (strokes `BaseThickness`, shadows, FitLine big text) × `f = min(w / 1920, h / 1080)`; layout = Scale inside the 16:9 Board, so it is **sized by height on wide screens, by width on 4:3** | ✅ |
| Phone sizes | probe in `MapVotingScreen` attr CheckResult: iPhone SE k 0.35, Android 20:9 k 0.36, iPad 4:3 k 0.53 | **no phone mode** in V2 (0 "Phone" hits); the roblox-ui-go-live convention is a `Phone` UIScale per top-level group when `AbsoluteSize.Y < 500` (binder-patterns §11; Top3Screen `PhoneHeight 500 / PhoneScale 1.3`) | 🆕 if wanted |
| UI Scale setting | `DisplaySettingsController.UiScaler` USR (setting `UiScale` 0.8-1.2); applied to every UiScreens screen but InkSplatter (DSC:43, 98) | a `Board` only shrinks; a ScreenGui with attr `UiScaleSelf = true` scales itself (the vote has none) | ✅ |
| Roblox top-left buttons | CoreGui; the vote gui is IgnoreGuiInset + DeviceSafeInsets | TopbarInset measured on PC 11-14: Roblox's buttons take the band's top-left **208 × 58 px** (audit-hud-ui/specs/TopBar.spec.lua header) | ✅ keep clear |
| Device | `InputController:GetDevice()` IC:713 (`"KeyboardMouse" \| "Gamepad" \| "Touch"`, `DeviceChanged` IC:194) → `MatchHud._readDevice` HUD:2684 → `frame.Device`; Touch guard `InputConfig` attr `TouchDeviceGuard` (default on, ICFG:85) | V2 reads no device (UiFx button states + selection only) | ✅ |
| Gamepad selection | `UiFx.Select` FX:833 (sets `GuiService.SelectedObject` if shown + selectable), `UiFx.FirstSelectable` FX:823, `UiFx.LinkSelection` FX:844 / `LinkGrid`; UiScreens `selectIn` UIS:207 on Show, `SelectionGroup = true` on Modal layers UIS:267, `topModal` UIS:226 | — | ✅ |
| CAS priorities in use | InputController gameplay `InputConfig.ActionPriority = 3000` (ICFG:459, IC:472) · Menus settings key 3040 · Party keys 3045 (P / J / N / Y) · LobbyController 3050 · HudCorner pad 3055 · bundle card 3060 · **vote keys + Back 3070** · Showroom 3090 · Menus facade / EquipController 3100 · ShopFinal / ShopPage / SettingsFinal / InventoryPad / Missions pads 3101 · UpdateList / Party screen 3102 · **EmoteController 3120 (sinks keys 1-6 while the emote wheel is open)** · KeyBinds capture / ShopController stand-in 3200 | — | ✅ |
| Motion helpers | `MatchHud.HudMotion.press(age)` HM:274 (0.93 → 1.06 → 1 in 0.26 s; V2 has a local copy), `stamp`, `punch`, `kick`, `HudMotion.Shine.new`; `UiFx.Button` FX:1178 (`HoverScale` 1.04, `PressScale` 0.95, `MinTouchSize` 44, SelectionRing, Drips), `UiFx.Shine` FX:1485, `UiFx.SetText` FX:1574, `UiFx.PlaySound` FX:191 | — | ✅ |
| InkSplat | `StarterPlayer.StarterPlayerScripts.Client.UI.InkSplat` exists (TimeScale 4, Presets, land / dry / punch / drops) | V2 plays its curves at 2-2.5× speed | ✅ (noted only) |

---

## G. What a new design must keep working

| Item | Where | What it pins / needs | Status |
|---|---|---|---|
| `Tests.Hud.MapVotingScreenV2.spec` (21) | template(): `UI.MapVotingScreen` with Version "InkShotVote", else `Drafts.MapVotingScreen_V2`, else **skip** (lines 32-45, 162) | a new Version on the live gui → this spec skips unless the old template is parked as `Drafts.MapVotingScreen_V2` | 🆕 park + keep |
| `Tests.Audit.Hud.VoteCooldown.spec` (2) | same template lookup (lines 23-31) | same | 🆕 |
| `Tests.Hud.HudScreens.spec` "MapVotingScreen" (line 1732) | binds the **live** template through the dispatcher; `Inspect()`: `Design`, `Phase` "Open/Locked/Revealed", `Total`, `Options` strings `"<Id>=<Votes>[ (mine)][ (winner)][ (replay)]"` (V2:2771), `BarFrac` (V2), `MyVote`, `Winner`; `_press(1)` when Design "V2"; `t.fail` if no template | a new binder must keep these fields (or the spec changes) | 🆕 |
| `Tests.Hud.HudData.spec` (20) | `MatchHud.wanted` shows only the vote in Voting / reveal in Loading; closed stays closed; `keepsRotation` (D1); **`votePayload` → `{ OptionId }` for Design "V2"** (lines 671-674) | — | ✅ |
| `Tests.Hud.VoteModel.spec` (11), `VoterField.spec` (8), `VoterIcons.spec` (5, V1 / Group 333) | pure models | reuse as they are | ✅ |
| `Tests.UIKit.UiScreens.spec` | **27** registered screens (not 24: line 43), ResultsScreen below MapVotingScreen, the vote frees the cursor | keep the ScreenGui name `MapVotingScreen` | ✅ |
| `UIKit.OpenWipe.spec:83`, `Lobby.LobbyCamera.spec:121` | the vote has **no OpenWipe**; frees the cursor | — | ✅ |
| `Hud.DeathFlow.spec:621/796`, `Hud.HudCues.spec:124` | late-bind screen lists include `SCREENS.MapVotingScreen` | — | ✅ |
| `UIKit.Contracts.spec` | RequestMapVote owner + payload, accepts / rejects (lines 111-175), VoteModes order, FFA on TestingMap only (295-298), VoteDuration 10 | server shape unchanged | ✅ |
| `QA.Integration.RemoteFuzz.spec:211` | `RequestMapVote { OptionId = "QaNoSuchMap:QaNoSuchMode" }` | — | ✅ |
| Server specs | `Social.MatchVote` (28), `Rotation.RotationRules` (20), `Rotation.RotationMachine` (49), `Rotation.VoteCountdown` (4), `Rotation.AdminRound` (20), `Admin.MatchCommands` (38), `MatchEnd.MatchServerLobby` (11), `Lobby.LobbyFlow` (20) | untouched by a client-only redesign | ✅ |
| Dispatcher | DISP:19-22 | new Version → add a branch (else V1 binds it, with a warning) | 🆕 |
| `rollback_all.lua` | asserts Version "InkShotVote" on `UI.MapVotingScreen` | must learn the new template / park order | 🆕 |
| DevBridge (client) | `UIController` DevBridge: `"VoteClick"` UIC:379 (option id, MapId or `{ OptionId }` → `MatchHud:ClickVote`), `"ReopenVote"` UIC:395, `"Device"` override, Preview scenes `"Voting"` / `"Reveal"` (UIC:353) | `MatchHud.Preview` fake vote PV:379-417: TidewaterPlaza:CaptureTheFlag (REPLAY!), TestingMap:TeamDeathmatch (yours), **TidewaterPlaza:FreeForAll** (no longer a real option since 11-07) | ✅ (preview data stale) |
| DevBridge (server) | RotationService `"Vote" { UserId?, OptionId? / MapId?, Fake? }`, `"State"`; MatchVote (Studio, live vote only) `"State"`, `"Open"`, `"Vote"`, `"Lock"`, `"Leave"` | — | ✅ |
| Admin | `skip` / `next` (SKIP:47-66): lobby Results → `RotationService:SkipVote()` (opens the vote now, or locks it); elsewhere `MatchService:SkipPhase()` (an arcade server: Results ends → Resetting → MatchVote:Lock; before the vote opened = a random next mode). `map` / `mode` / `startround`: lobby rotation only | — | ✅ |
| Lobby entry | VOTE button (HP:73, 2735; LC:818) + lock notice `"Next: TDM · Tidewater Plaza"` (LF:200, `"Next map: …"` on map-only votes LF:193); `"The vote is over"` LC:480 | — | ✅ |

---

## Summary table

| Figma element / behaviour | Live field / module | Status |
|---|---|---|
| Vote runs: lobby rotation + arcade match servers, next match on the same server | RotationMachine / MatchVote + MatchPlaceReceiver; `Arcade.NextMatchVote` | ✅ |
| 10 s vote after the 20.35 s show, full time, lock, reveal, clears at Intro | RC:106-115, MV:141-166, RM:823-868 | ✅ |
| Card = map + mode, CTF · TDM · FFA, REPLAY on the mode just played | `PickModeOptions` RR:277, `Vote.Options[i] { Id, MapId, ModeId, DisplayName, Replay }` | ✅ |
| Which maps: arcade CTF/TDM Tidewater, FFA Testing Map; lobby CTF/TDM either map, FFA Testing Map | `MatchVote.listedMaps` MV:407, RC:95-96, QC:269 | ✅ |
| Title "PICK A MAP" | `Title.Label` text "VOTING" / "NEXT!" (V2:1127, 1803) | 🆕 |
| Underline wedge = timer | `Bar.Track/Fill` middle-out fill, shine, last-3-s pulse, lock pop (V2:2468); `VoteModel.voteClock` | 🆕 (re-skin; logic ✅) |
| 3 cards in a row (2 / 4 layouts) | `MapVotingScreenV2.layout` V2:728 | ✅ logic · 🆕 art |
| Map picture per card | `MapPictures.For(mapId, modeId)` → `VoteModel.mapPicture` | ✅ |
| Shade gradient, checker texture, navy frame | template art (Clip.Shade / Grain / Halftone, Face) | 🆕 art |
| Map name bottom-left | card `MapName` = `option.DisplayName` | ✅ (restyle 🆕) |
| Mode on each card (not drawn in Figma) | `ModeTag` = `VoteModel.modeShort` (CTF / TDM / FFA) | ✅ data · decision |
| White voter splats with headshots | `VoterField` + `Templates.VoterSplat`, 44 px headshot, yours ×1.15 + ring, crowd + "+N" | ✅ |
| "Selected" card (white outline, slant, ×1.09) = your vote / hover | `Mine` frame + Glow, `Focus` frame, hover ×1.035 / 4 px up; no slant, no ×1.09 | 🆕 |
| Vote input: click / tap / pad A / keys 1-4 / change / own-card hop / refusal / cooldown | `Pick` buttons, CAS 3070, `OnVoteAnswer`, `VoteCooldown` | ✅ |
| Close: lobby Esc / B / tap outside; arcade no close | `_canClose`, `Outside` / `Shield` | ✅ |
| Tie roulette landing on the server's pick | `VoteModel.rouletteCandidates / rouletteHops` | ✅ |
| Sounds | UiFx cues (B4) | ✅ |
| LEVEL N badge | `store.Profile.Level` (ProfileView) | 🆕 (data ✅, no badge UI) |
| XP bar | `store.Profile.Xp / XpToNextLevel` (800 + 350 × L); `ResultsScreen.GetXp` for this match's gain | 🆕 |
| Badge avatar icon | `Ui.headshot(LocalPlayer.UserId)` | 🆕 |
| Version line "vN (BETA) • Country • Nms" | `Board.Version` ← `LoadoutModel.version` every 1 s | ✅ |
| Commit + branch text | no source in the place | 🔧 |
| Server id (GUID) | `game.JobId` (shown nowhere today) | 🆕 |
| Roblox top-left buttons | CoreGui; keep the top-left 208 × 58 px clear | ✅ |
| Blurred world + tint, podium held behind | `MapVoteBlur` 14 / 8 px, Tint 18 / 12 %, `RoundEnd.HoldUnderVote` | ✅ |
| Low graphics | SavedQualityLevel 1-3 rules | ✅ |
| Phone layout | 16:9 Board fit (k ≈ 0.35 on phones); no phone mode | 🆕 if wanted |
| Screen slot | ScreenPolicy Results / DisplayOrder 49 / Pop / no OpenWipe / cursor free / Modal | ✅ |
| New template + binder plumbing | dispatcher branch, `votePayload` Design gate, specs' template lookup, rollback_all | 🆕 |
| Other voters' levels (if wanted) | not replicated | 🔧 |

---

## Files used (all in `reference/audit_cleanup/dead_code/dump/src/`, 2026-11-14 02:36Z, bytes / checksum `h*31+byte mod 2^32`)

| Alias | Instance (`…C.` = `StarterPlayer.StarterPlayerScripts.Client.Controllers.`) | File |
|---|---|---|
| DISP / V2 / V1 | `…C.UIController.MatchHud.Screens.MapVotingScreen` / `…V2` / `…V1` | s2657939980_3508 / s412913608_104558 / s1840790757_24627 |
| VM / VF | `…MatchHud.Models.VoteModel` / `.VoterField` | s2380507193_19395 / s1384455536_19248 |
| HUD / ST / BIND / UIU | `…C.UIController.MatchHud` / `.Store` / `.Bindings` / `.Ui` | s28609225_165363 / s1225878044_23219 / s3996713588_12890 / s336578174_5289 |
| RE / RSC / T3 / PV | `…MatchHud.RoundEnd` / `.Screens.ResultsScreen` / `.Screens.Top3Screen` / `.Preview` | s1583348558_40107 / s1146465780_35388 / s1604910228_63021 / s1694631562_25012 |
| HM / FX / INK / USC | `…MatchHud.HudMotion` / `Client.UI.UiFx` / `Client.UI.InkSplat` / `Client.UI.UiScale` | s3916907438_14449 / s1964745552_53977 / s477999377_16924 / s2335908845_13929 |
| SP / UIS / UIC | `…C.UiScreens.ScreenPolicy` / `…C.UiScreens` / `…C.UIController` | s2929453656_12632 / s3569715094_30785 / s1477301537_16603 |
| LM / LC / LF / PA | `…C.LobbyController.LoadoutModel` / `…C.LobbyController` / `.LobbyFlow` / `.ProfileAdapter` | s2839124231_37260 / s3045770531_148224 / s1317661359_19401 / s1339792004_17802 |
| HP / HN / GM | `…LobbyScreen.HudPolished` / `…LobbyScreen.HudNew` / `…C.GamemodesController.GamemodesModel` | s2898045874_117133 / s2225503965_70468 / s3595922709_29117 |
| PM / USR / DSC | `…UIController.Menus.Model.ProfileModel` / `…C.DisplaySettingsController.UiScaler` / `…DisplaySettingsController` | s2014978341_8662 / s44336519_11434 / s226768887_9739 |
| IC / ICFG / MTC | `…C.InputController` / `Shared.Config.InputConfig` / `…C.MatchTripController` | s3652072895_44619 / s3571600716_20692 / s658434856_53021 |
| RS / RM / RR | `ServerScriptService.Server.Services.RotationService` / `.RotationMachine` / `.RotationRules` | s789158354_46286 / s3476541350_84162 / s3537557730_12688 |
| MV / MPR / OM / MCAT | `…Services.MatchmakingService.MatchVote` / `.MatchPlaceReceiver` / `.OpenMatches` / `.Catalog` | s2045323892_42362 / s4199742282_74867 / s3407574016_23518 / s2335930540_10387 |
| RC / QC / MP / PGC | `ReplicatedStorage.Shared.Config.RotationConfig` / `.QueueConfig` / `.MapPictures` / `.ProgressionConfig` | s759231629_8397 / s721448806_31132 / s3246942325_2163 / s70132331_4975 |
| MC / MEC / AC | `Shared.Config.MatchConfig` / `.MatchEndConfig` / `.AudioConfig` | s4154318922_9588 / s4095835505_7203 / s1979823296_24460 |
| NET / PT / REM / RQ | `Shared.Types.Net` / `Shared.Types.Player` / `Shared.Networking.Remotes` / `.RequestSchemas` | s3480977071_33335 / s3792432726_10676 / s1139142280_17365 / s2034445109_12642 |
| PS / DS / RWD / SETL / SKIP | `…Services.DataService.ProfileSchema` / `…DataService` / `…ProgressionService.Rewards` / `…AdminService.Commands.setlevel` / `.skip` | s2726941604_87974 / s2123652451_22039 / s3760280503_12639 / s795900682_3988 / s2851569978_2686 |

Other sources: `reference/map_voting/PLAN.md` (D1-D23), `map_voting/build/CHANGES.md`, `map_voting/build/lead/{template_v2,rollback_all}.lua`,
`map_voting_figma_export/{README.md,build.lua}`, `ffa_testing_map/CHANGES.md`, `round_countdown/CHANGES.md`,
`audit_cleanup/audit-hud-ui/CHANGES.md` (#33 VoteCooldown), `audit_cleanup/audit-hud-ui/specs/TopBar.spec.lua`,
`~/.claude/skills/roblox-ui-go-live/references/binder-patterns.md` §11.
