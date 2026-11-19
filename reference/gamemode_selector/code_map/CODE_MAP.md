# GamemodeSelector: code map of today's Gamemodes screen (read-only)

Written 2026-11-13 (~18:15Z) for the UI plan that REPLACES `StarterGui.UI.GamemodesScreen` with the Figma
"GamemodeSelector" (a "★ CLASSIC GAMEMODES ★" header, Capture the Flag / Team Deathmatch / Free For All cards, each with
an ARCADE chip, and under them two small square party tiles: your headshot and a "+" invite tile copied from the lobby's
party squares beside PLAY; no Back button, no Duels / Ranked, no live-status strip). Nothing was changed in Studio or in
any file other than this one.

---------------------------------------------------------------------------------------------------------------------------

## 0. Sources, and how sure each fact is

**Studio could not be read.** `list_roblox_studios` returned no studio, no RobloxStudio app process was running (only the
StudioMCP helpers), and the last Studio log (`~/Library/Logs/Roblox/0.747.0.7471481_20261113T130731Z_Studio_a6182_last.log`)
ends 14:59Z. The audit lead's note (`reference/audit_cleanup/audit-lobby-ui/r4/CHANGES_R4.md` "PAUSED"): a Fortinet
firewall has intercepted TLS for roblox.com since 13:59Z, Team Create dropped, and the user paused the audit sessions
(~15:0xZ). So no `script_read` / `inspect_instance` of the live place.

**What I used instead (each checksum-verified, `(h*31 + byte) mod 2^32` as in every CHANGES.md):**
1. The newest Studio auto-recovery copy of WIP, `~/Library/Application Support/Roblox/RobloxStudio/AutoSaves/116196356143708_AutoRecovery_10.rbxl`
   (2026-11-12 14:39Z), read offline: scripts with `reference/weapon_inspect/tools/rbxl_scripts.mjs`, GUI properties and
   attributes with a read-only extension of it (scratchpad). A persistent dump of the same file's scripts already exists
   at `reference/audit_cleanup/audit-hud-ui/dead_specs/autosave10/` (another session's).
2. Every push recorded after that file that touches these scripts, re-applied and matched to its recorded checksum:
   audit-lobby-ui Modular + overnight decisions (11-13 ~04:12Z), audit-lobby-ui round 4 "window A" PerfProbe labels
   (LIVE 11-13 12:47Z), audit-server R4B (QueueConfig, 13:43-13:50Z), the Missions Panel build (HudPolished +
   HudMissions, 11-12 night / 11-13 03:39Z).
3. The templates (`StarterGui.UI.GamemodesScreen`, `LobbyScreen.Screen.Party`, `MatchmakingScreen`, `PartyScreen`) and
   module attributes come from file 1; no record after 11-12 14:39Z touches them (the Missions build added
   `LobbyScreen.Screen.Missions` only).

**Staged, NOT live (do not read as live):** audit-lobby-ui round-4 perf batches `push/batch_R4_1..6.lua` (incl.
`pf_gamemodes`, `pf_gmminimal`, `pf_mmctl`, `pf_matchingbar`, `pf_partyscreen`, `pf_partytoast`) and "Remove Ranked"
(planned in `reference/audit_cleanup/ROUND4.md` "Added 13:5xZ", drafting not started). The copies in
`reference/audit_cleanup/audit-lobby-ui/after/` of GamemodesController, GamemodesMinimal, MatchmakingController,
MatchingBar, PartyScreen and PartyToast are those STAGED versions. Those batches are first in the queue when Studio
comes back and are checksum-gated: a GamemodeSelector build that edits GamemodesController / GamemodesMinimal /
MatchmakingController / MatchingBar / PartyScreen / PartyToast first will make their prechecks fail (safe, but
coordinate with audit-lobby-ui).

**Best-known live sources (the files my line numbers refer to):**

| Script (StarterPlayerScripts.Client.… unless said) | live bytes / checksum | file cited (under `reference/`) |
|---|---|---|
| Controllers.GamemodesController | 46,300 / 1846114106 | `audit_cleanup/audit-hud-ui/dead_specs/autosave10/StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.lua` (46,104 / 2984489573). **Live = +1 line** from L78 (PerfProbe require, 11-13 12:47Z); nothing else differs |
| …GamemodesController.GamemodesMinimal (the live binder) | 45,457 / 1181266009 | `lobby_minimal/build/gamemodes/code/GamemodesMinimal.lua` (exact) |
| …GamemodesController.GamemodesModel | 28,059 / 2415938887 | `audit_cleanup/audit-lobby-ui/after/…GamemodesController.GamemodesModel.lua` (exact) |
| …GamemodesController.GamemodesScreen (InkShot binder, rollback) | 23,643 / 285405956 | `matchmaking/build/gm/code/GamemodesScreen.lua` (exact) |
| Controllers.LobbyController | 145,540 / 2152711346 | `…/autosave10/…Controllers.LobbyController.lua` (145,303). **Live = +1 line** at every line cited |
| …LobbyController.LobbyFlow | 18,795 / 3072827172 | `update_list/build/ul-lobby/after/LobbyFlow.lua` |
| …LobbyController.InputRouting | 4,416 / 1160459010 | `missions/build/ms-screen/after/InputRouting.lua` |
| …LobbyScreen.HudPolished | 117,133 / 2898045874 | `lobby_hud_polished/build/missions/code/HudPolished.lua` |
| …LobbyScreen.HudPolished.Motion | 19,451 / 851219963 | `lobby_hud_polished/build/play/code/HudPolished.Motion.lua` |
| Controllers.MatchmakingController | 45,023 / 1131421136 | `…/autosave10/…Controllers.MatchmakingController.lua` (44,825). **Live = +1 line** |
| …MatchmakingModel / Banner / Banner.MatchingBar | 30,269 / 4083142430 · 35,848 / 519619349 · 54,831 / 2533874687 | `audit_cleanup/audit-lobby-ui/after/` (Model, Banner), `…/after_mod/` (MatchingBar) |
| Controllers.PartyController / PartyModel | 31,050 / 2612422567 · 10,824 / 2076338749 | `audit_cleanup/audit-lobby-ui/after/` |
| …PartyRow / PartyLayout / PartyScreen / PartyToast | 6,787 / 1197052624 · 4,928 / 1792543623 · 39,532 / 4079468230 · 22,262 / 677149352 | `party_ui/build/code/` (Row, Layout); `…/autosave10/` (Screen, Toast) |
| Controllers.UiScreens / .OpenWipe / .ScreenPolicy | 30,785 / 3569715094 · 10,754 / 857187326 · 12,632 / 2929453656 | `live_audit_2026-11-06/fixes/ui_join/round2/after/UiScreens.lua`, `wipe_speed/new/OpenWipe.lua`, `…/autosave10/…ScreenPolicy.lua` |
| UI.MinimalKit / UiFx / InkSplat / SplatWipe / SoonBubble / CardShine / UiScale | 52,084 / 3124902407 · 53,977 / 1964745552 · 16,924 / 477999377 · 22,650 / 3761300131 · 12,699 / 4080232513 · 2,023 / 3479491734 · 13,929 / 2335908845 | `lobby_minimal/build/lead/code/MinimalKit.lua`, `audit_cleanup/audit-hud-ui/after/…UiFx.lua` / `…SplatWipe.lua`, `ui_motion/build/new/InkSplat.lua`, `lobby_hud_polished/build/lead/code/SoonBubble.lua`, `game_loadout/build/code/CardShine.lua`, `group367_live/code/received/UiScale.lua` |
| Controllers.DisplaySettingsController.UiScaler | 11,434 / 44336519 | `final_settings/build/systems/new/DisplaySettingsController.UiScaler.lua` |
| Shared.Config.MinimalStyle / QueueConfig / RankedConfig | 6,002 / 1501666347 · 29,559 / 2743267598 · 10,355 / 3419598432 | `shop/build/lead/pull/MinimalStyle.lua`; `audit_cleanup/audit-server/after/` |
| Server MatchmakingService.OpenMatches | 23,518 / 3407574016 | `audit_cleanup/audit-server/after/` |
| Tests.Lobby["GamemodesScreen.spec"] / ["GamemodesMinimal.spec"] | 28,603 / 1600430867 · 33,572 / 1239695572 | `audit_cleanup/audit-lobby-ui/after/` |

---------------------------------------------------------------------------------------------------------------------------

## 1. Which Gamemodes screen is live

**The Lobby Minimal frame (2026-10-30), not the InkShot 962:26 board.**

- `StarterGui.UI.GamemodesScreen` (ScreenGui): `Enabled false`, `ResetOnSpawn false`, `IgnoreGuiInset true`,
  `ScreenInsets DeviceSafeInsets`, `ZIndexBehavior Sibling`, DisplayOrder set at clone time (45). Gui attributes:
  `Version = "InkShotGamemodes"`, `Matchmaking = true`, `Figma = "962:26 Gamemodes"`, `FigmaNode`, `DesignWidth 1920`,
  `DesignHeight 1080`, `Built`, `MatchmakingBuilt`, `LiveSince "2026-10-19"`. **No** `Style`, `BackAfterQueue`,
  `ShowsSearch` on the template (`ShowsSearch` is written at runtime on the PlayerGui clone by the Minimal binder).
- Children: `Screen` (Frame, Visible true: the InkShot 962:26 board, 16:9 `UIAspectRatioConstraint` 1.7778),
  `Minimal` (Frame, Visible false in the template; attributes `Version "Minimal"`, `Design "Minimal"`,
  `Screen "GamemodesScreen"`, `Built "2026-10-29 lm-gamemodes"`), `Scaler` (LocalScript 4,123 / 4277262801: never runs,
  UiScreens strips scripts from the clone).
- `ReplicatedStorage.Shared.Config.MinimalStyle` has **no `LobbyStyle` attribute** → `MinimalStyle.isMinimal()` = true
  (`LobbyStyle ~= "Current"`, MinimalStyle L135-137).
- **Dispatcher** (GamemodesController, autosave lines): `binderModule(gui)` L265-277 →
  `useMinimal(gui)` L398-403: gui has a `Minimal` child AND gui `Style ~= "Current"` AND `env.Minimal()` (=
  `MinimalStyle.isMinimal()`, L378-385) → `GamemodesController.GamemodesMinimal`; else (or if the Minimal module fails to
  load) `GamemodesController.GamemodesScreen` (the InkShot binder). Lazy requires cache only successes, retry after 2 s
  (L192-212, audit #43).
- **So what runs:** `Client.Controllers.GamemodesController` (controller) + `GamemodesMinimal` (binder; builds nothing at
  runtime, binds the template's `Minimal`) + `GamemodesModel` (pure rules, its "Minimal" section). `GamemodesMinimal.bind`
  (L546-1259) hides `gui.Screen` (L549-553), shows `Minimal`, sets gui `ShowsSearch = true` (L555), `StayOpen = true`
  (L560). The InkShot `GamemodesScreen` binder is only the rollback.
- What the live frame is (template tree from the auto-recovery copy): `Minimal › Scrim (2 x 2) + Canvas (Offset 1920 x
  1080, UIScale "Fit") › Shell { Top { Back (TextButton, Kind Quiet), Title "Gamemodes", Currency }, Divider,
  Content { List { Sec_Arcade / Sec_Duels / Sec_Ranked, Tabs (phones), Rows { Row_<Card> x 8 } }, Panel, Body, Act },
  Foot (key hints), Toast }`. Rows carry attributes `Card` and `QueueId` (Ranked `""`).

## 2. How it opens and closes

**Open paths (all end in LobbyFlow route "Gamemodes" → screen "GamemodesScreen"):**
1. Lobby **PLAY** (`LobbyScreen.Screen.SpawnBtn`): HudPolished L1730-1772: UiFx `handle.Activated` → `actions.SpawnAction()`
   (LobbyController L2704-2711: `"Matchmaking"` because LobbyScreen gui `SpawnAction = "Matchmaking"`; a
   `LobbyController:Spawn({ Direct = true })` within 1 s returns `"Deploy"`) → **party member who is not the leader:**
   `HudPolished.leaderStarts()` (L148-159 → `PartyController:LeaderStartsMatch()`) shows PLAY's pop + bubble "Your party
   leader starts the match" and stops (D7) → `actions.Has("Gamemodes")` (LobbyController L2690: `LobbyFlow.ScreenNames`
   + `UiScreens:Get`) → `spawnPress()` (lime ring + spray at PLAY) → `actions.Open("Gamemodes")`.
2. **F / pad X** on the lobby screen: InputRouting `Deploy` (allowed only on Screen "Lobby") → `UiFx.Activate(spawn)` =
   the PLAY click above (LobbyController `runAction` L2227).
3. Lobby hotbar **GAMEMODES tab**: HudPolished L1663-1670 → `openScreen("Gamemodes", tab)` (L1634: `Has` false →
   SoonBubble "Game modes") — **during a lobby map vote the tab reads VOTE and opens the vote instead** (`SetVote` L2735,
   `actions.Vote` = LobbyController `reopenVote`). This tab does NOT check `leaderStarts` (only PLAY does).
4. Code / Studio: `LobbyController:OpenScreen("Gamemodes", { Wipe? })` (L3108), `GamemodesController:Open()`
   (L1063), DevBridges (§10).

**The chain:** `dispatch({ Kind = "Open", Screen = LobbyController.soonRoute(screen) })` → `LobbyFlow.handle` `open()`
(LobbyFlow L301-347: for Inventory / Gamemodes / Pass / Party / UpdateList it `backToLobby()` then pushes the screen:
stack `{ "Lobby", "Gamemodes" }`) → `showScreen("GamemodesScreen")` (LobbyController L593-672) →
`UiScreens:SetDefaultSelection(screen, defaultFor(screen))` (L569: `LobbyController.Defaults[screen]`) →
`UiScreens:Show(screen, { Select = default if device == "Gamepad", Wipe = false if going back / NoWipeOpen else nil,
OnPresent = placeAvatar })` (L638).

**ScreenPolicy** (L106): `GamemodesScreen = { Layer = "Menu", Order = 5, Transition = "Pop", OpenSound = "UiOpen",
CloseSound = "UiClose", OpenWipe = true }` → **DisplayOrder 45** (Menu base 40 + 5); Menu layer (L75) = Exclusive (the
lobby screen hides while it shows), FreeCursor, Modal (root frames get `SelectionGroup`). Pop = In 0.24 s / Out 0.16 s
(L145). Known low audit note: CrateOverlay (code-built) also uses DisplayOrder 45
(`audit_cleanup/audit-hud-ui/CHANGES.md` #38).

**Open wipe vs Minimal:** `UiScreens.showsMinimal(gui)` (UiScreens L82-95: `gui.Minimal` exists AND is Visible AND
`MinimalStyle.isMinimal()`) → `UiScreens:Show` L543-547: a minimal screen gets **no splat wipe and no transition**
(`present("None", 0)`); `Hide` (L476-478) uses "None" too. The Minimal binder plays its own K1 open instead. So **today the
Gamemodes screen opens with no OpenWipe** although the rule says `OpenWipe = true`. A template without a visible
`Minimal` frame gets the rule: the OpenWipe on open, Pop on close.
- `Controllers.UiScreens.OpenWipe` module attributes (auto-recovery copy): `Enabled = true`, `Style = "Full"`,
  `Hold = 0.1`, `Speed = 3` (≈ 0.8 s click → open; rollback `Speed 1`, `Hold 0.35`). Ink = `OpenWipe.inkColor()` (team
  ink in a round, else the paint owner's, else the lobby lime 178, 240, 44). `Client.UI.SplatWipe` attribute
  `SpawnSpeed = 2` (match entry only).
- `UiScreens:Show` options (UiScreens L98-107): `Transition`, `Duration`, `Exclusive`, `Select`, `Sound`, `Wipe`,
  `OnPresent` (screen goes up: at once or under the cover), `OnReveal` (comes into view: at once or as the hole opens).
  LobbyController passes `OnPresent = placeAvatar` only; GamemodesController does not use OnReveal: it polls
  `env.Revealed()` (L302-312: `OpenWipe.GetHandle():GetPhase()` is "Clearing" / "Done", or no wipe) each Step and plays the
  entrance then, at the latest `EntranceTimeout = 3` s after Shown (L118, L794-805).
- Controller on show (`onShown` L743-769): `Reset` → version/profile → `SetPreferred(lastQueued)` → `Prepare` →
  `feedMinimal` → `bindKeys`. Step runs on RenderStepped (`connectStep`), binder `Step(dt, serverNow)`.

**Close paths:**
| Path | Code | Result |
|---|---|---|
| Backspace / pad **B** | LobbyController CAS `"Inkwave.Lobby"`, priority **3050** (L136-137, `bindInput` L2331) → `runAction("Back")` (L2252): `InputRouting.allowed("Back")` is true for Screen "Gamemodes" (InputRouting L66-72) → `UiFx.PlaySound("UiBack")` → `dispatch({ Kind = "Back" })` | LobbyFlow pops (L416-425) → `showScreen("LobbyScreen")` with `back = true` (Wipe false) |
| BACK button | Minimal `Shell.Top.Back` (`Selectable = false`) → `actions.Back` → `GamemodesController:Back()` (L1081) → `LobbyController:Back()` (L3365) | same |
| **Esc** | never bound (InputRouting header L11; UiScreens: "Escape is untouched") | Roblox's menu |
| L | not bound in the lobby (L = LOBBY only in a match HUD) | — |
| Match found | `FoundHold = 1.2` s after Found / Teleporting while shown (G5; controller L547-557, L821-826) | `:Back()` |
| After a queue (rollback) | gui `BackAfterQueue = true` → quick Back `QueueBackDelay = 0.25` s after a press (L1115) | `:Back()` |
| Party "+" | `PartyController:Open()` → `OpenScreen("Party")`: LobbyFlow `backToLobby` + push Party | **replaces** Gamemodes; Back from Party returns to the **lobby**, not to Gamemodes |
| Exclusive swap | any other Menu screen shown | Gamemodes hidden with `Sound = false` |

Closing returns to the lobby screen: `HudPolished:PlayIntro()` plays the **quick pop M2** (the full M1 opening only on
arrival / after a match, `S.FullNext`). A running search's Matching Bar lands `LandAfterMenu = 0.17` s after the menu
hides (MatchmakingController L82). Minimal close = instant (transition "None", no K2; the binder `Reset`s on Hidden).

## 3. Cards → actions

**Queue ids** (GamemodesModel.Cards L42-51; the InkShot template's card attribute `QueueId` overrides, `""` = no queue):
`CaptureTheFlagCard → QuickCaptureTheFlag`, `TeamDeathmatchCard → QuickTeamDeathmatch`, `FreeForAllCard →
QuickFreeForAll`, `Duel1v1Card → Duels1v1`, `Duo2v2Card → Duels2v2`, `Trio3v3Card → Duels3v3`, `Squad4v4Card →
Duels4v4`, `RankedCard → none` (locked / Soon).

**Playlists** (QueueConfig, `audit-server/after`): CTF / TDM = `arcadePlaylist(teamPlaylist(…, TeamSize 4, MaxPartySize 4))`
(L242-261): TeamCount 2, **TeamSize 4, MaxPlayers 8, MaxHumans 4, JoinInProgress true**, `MapPool nil` (any non-test map
that hosts the mode = TidewaterPlaza today), no `RealPlayerWait` (`ARCADE_REAL_PLAYER_FIRST = false`, L128). FFA
(L264-269): TeamSize 0, **MaxPlayers 8**, MaxHumans 4, `MapPool { "TestingMap" }`, `MaxPartySize = FFA_PARTY_SIZE 4`.
Duels: TeamSize 1-4, `MapPool { Starter1v1..4v4 }`, `RealPlayerWait 12` (COMPETITIVE_FILL "RealFirst"). Other:
`Matchmaking.ReserveFlow = "AccessCode"` (R4B), `TeleportDelay 3.0`, `FoundHold 3` (server).

**The click (live Minimal binder):** a row tap = select (two taps on one row ≤ `DoubleClick 0.35` s = Play, G17; on a
gamepad A = select + Play); the panel's **Play** (or Enter / KeypadEnter) → `play()` (GamemodesMinimal L867-885) →
`actions.Queue(row, queueId)` → `GamemodesController:Queue` (L1097-1125) → `MatchmakingController:Join(queueId)`
(autosave L966-1004): refuses on match servers, on non-queueable / StudioOnly ids (banner NOT AVAILABLE), within
`JoinSpacing 0.6` s of the last join (returns false → the screen shows "Couldn't start the search" for `RefusedHold 2.2` s);
else `RequestJoinQueue { QueueId }`. **The screen stays open** (G4, `binder.StayOpen`, L406-408) and shows the search in
place (block "Searching Team Deathmatch · 0:12", row clock, Cancel); `lastQueued` = the card (G7).
**InkShot binder (rollback):** a card click → press dip ×0.97 + lime splash (ring r = 0.42 × min(w, h), width 12, 9
drops) → `actions.Queue` → quick Back 0.25 s later.

**Matching Bar next** (`StarterGui.UI.MatchmakingScreen`, Version "MatchingBar", DisplayOrder 54 = Toast −1, bound by
`MatchmakingController.Banner` → `Banner.MatchingBar`): gui attrs `Enabled true`, `Dock true`, `UiScaleSelf true`,
`FoundButton "Check"`, `Character "Avatar"` (rbxthumb AvatarBust 420), `CardArt "Shape"`, `ModeFit 100`, `PhoneHeight 500`,
`PhoneScale 1.25`, `TvScale 1.12`, `TvSafe 0.9`. Shows mode ("1v1"…"4v4", "TDM", "CTF", "FFA"), "Matching..." with
cycling dots and the m:ss clock from `SearchStartedAt` (server time), ✖ cancel, "Adding bots..." after a `RealPlayerWait`
(Duels), "Match found!" (lime ✓), "Teleporting..." `FoundToTeleport 1.2` s later, lime SplatWipe 0.9 s after that,
TeleportScreen; red reason lines (`NoteHold 2.2` s); party line "PARTY · N PLAYERS" for parties of 2+ (module attr
`PartyLine`, default on). **Under the Gamemodes screen it stays down:** `MatchmakingController.HideUnder =
"GamemodesScreen"` (L92; banner gui attribute `HideUnder` overrides, `""` = today's dock) + the screen's gui attribute
`ShowsSearch = true` (env `Under` L272-280); otherwise over a Menu / Popup / Results / Settings screen it docks ×0.8 at
the top edge, 62 px up.

**Cancel:** Minimal block Cancel, `C` / pad `X` → `GamemodesController:Cancel()` (L1151) → `MatchmakingController:Leave()`
(L1007, `RequestLeaveQueue {}`, cue UiBack) → toast "Search cancelled"; the bar's ✖ does the same. Any party member's
cancel ends the party's search (PartyUI D6).

**Already searching:** the same row → its block (no new request: `Join` returns true, "already searching it"); another
row → Primary "Switch to <mode>" (refresh icon) → `Join(new queue)` (the server re-queues; old search ends "Requeued",
silent); Found / Teleporting → other rows "Busy" (disabled), the found row "Match found" + its map, screen closes 1.2 s later.
States (GamemodesModel.actionState L530-586): Play · Searching · Starting · AddingBots · Switch · Found · Busy · Failed ·
Refused · Locked · Off. `Off` = no MatchmakingController or gui `Matchmaking = false` ("Matchmaking is off right now").

**Parties:** the server allows only the leader to queue (`ServerScriptService.Server.Services.QueueService.QueueCore`,
`audit_cleanup/audit-server/after/` copy, L256-274: `NotLeader`, `PartyTooLarge` vs the
playlist's `MaxPartySize`, `PartyNotReady` only if `RequireReadyToQueue` (false)); a leader's search takes the whole party
(drops in together, `PartyDropInTogether`). Client side only PLAY checks the leader (D7 bubble); the GAMEMODES tab still
opens the screen and a member's Play is refused by the server → red line "Only your party leader can start a search"
(MatchmakingModel reason `NotLeader`, banner "LEADER ONLY").

**SoonBubble:** the live Minimal binder never uses it. `ACTIONS.Soon` (controller L1167) serves the InkShot binder:
Ranked, `Party.Invite1-3`, and every queue card when `Matchmaking = false` or no MatchmakingController. In the lobby HUD:
the party "+" when `PartyController:Open()` returns false, coins / gems "+" without the Shop, a hotbar tab whose screen is
missing. API `SoonBubble.show(button, { Text?, Shake? = true, Layer?, Side? "Above" | "Right" })`: ±10° shake 0.45 s,
"Soon!" bubble holds 1.35 s.

**Card attributes on the templates:** InkShot `Screen.<Section>.<Card>` ImageButtons: `ModeId`, `QueueId`, `Playable`
(all false; a Playable card → `GamemodesController:Join()` → `LobbyController:Spawn({ Direct = true })`), CTF also
`Figma "962:343 Capture the Flag"`. Minimal `Row_<Card>` TextButtons: `Card`, `QueueId`.

## 4. Live data the screen can show

| Data | Where it is | Status |
|---|---|---|
| Searching / found state, which mode, clock | `MatchmakingController:GetState()` → `{ State, QueueId, StartedAt (server time), Reason }` + `.StateChanged` (L1026); controller refreshes at `SearchTick 0.25` s | ✅ |
| Party size, members, leader, full | `PartyController:GetState()` → `{ PartyId, LeaderUserId, Members { UserId, Name, Leader, Me }, Count, InParty, IsLeader, Pending, Full }` + `PartyController.Changed` (L59, L472) | ✅ |
| Your headshot | `rbxthumb://type=AvatarHeadShot&id=<UserId>&w=150&h=150` (no GetUserThumbnailAsync) | ✅ |
| Team size / player count chip | `QueueConfig.Playlists[QueueId]` TeamSize / MaxPlayers / MaxHumans / MaxPartySize (GamemodesModel `chipOf` L318-321: "4v4" / "8 players") | ✅ |
| Map line ("Map: Tidewater") | `GamemodesModel.Minimal.Modes[].Map`: CTF / TDM hard-coded "Tidewater"; FFA `mapOf("QuickFreeForAll")` = "Testing Map" (L323-326, L351-359). Pictures: `Shared.Config.MapPictures.For(mapId, modeId)` | ✅ static |
| Coins / gems / level | `LobbyController:GetData()` (controller env `Profile` L354-364) | ✅ |
| Players in this lobby server | `Players:GetPlayers()` | ✅ |
| Lobby's own background round ("Capture the Flag on Tidewater • 2:31") | Net `RotationStateChanged` `{ Phase, MapId, ModeId, RoundEndsAt, Vote, Deployed, Source }` (kept by the controller L785-792, L1008-1022; `GamemodesModel.strip` formats it). It is the LOBBY server's rotation, not the matchmaking playlists. The Minimal binder ignores it | ✅ data, 🆕 UI |
| Estimated wait while searching | server sends `QueueStatus.EstimatedWait` (MatchmakingService's estimator), but `MatchmakingModel.public` drops it (Model L765-767) | 🆕 small client work |
| Friends online | `PartyController` (GetFriendsOnline, refreshed every 30 s only while the party screen shows) | 🆕 to keep fresh elsewhere |
| Players playing / searching per mode | none on the client. Server only: `OpenMatches` (MemoryStore, per playlist, `Humans` per open arcade match; holds access codes, never sent to clients), `QueueService:CountHumans(queueId)` (this lobby server), MemoryStore queue pools | 🔧 new server system (aggregate + replicate) |
| Map of the match you would drop into | server only (`OpenMatches` entry `MapId`; arcade servers re-vote mode + map after each match) | 🔧 |

## 5. Gamepad

- **Default focus on open:** `GamemodesController.bind` registers `LobbyController.Defaults["GamemodesScreen"] =
  binder:GetDefault()` (L734, env `RegisterDefault` L343); `showScreen` passes it as `Select` only when
  `InputController:GetDevice() == "Gamepad"`, and the Modal Menu layer makes UiScreens select it (`selectIn` L207).
  Minimal `GetDefault()` = the selected row = `GamemodesModel.minimalDefault`: the searched mode, else the last mode
  queued this session, else **Team Deathmatch** (`DefaultCard`, L371). InkShot binder: the 1v1 card.
- **Focus ring:** Minimal rows: `Kit.wire(row, …, { OnFocus })` → `SelectionImageObject` = a blank frame, the binder
  draws its own K6 ring (`Kit.fxCard:Select`, lime accent 197, 242, 58); other kit buttons get the K6 ring (2 px accent
  stroke, ±5 px) — MinimalKit L1380-1423. Play / Cancel / Back are `Selectable = false`. Everything else on a screen:
  UiFx's ring (white UIStroke 3 px × scale, pad 6 px, corner 0.2; `UiFx.SelectionRingFor`, `SetRingScale`).
- **Navigation:** rows only; `NextSelectionUp / Down` through the list (phones: within the section), Left / Right =
  stay (`linkRows` L796-809). Selection follows focus on a pad (`OnFocus` → `Select`).
- **Pad buttons:** A = Play (row activated on a pad); B = Back (lobby, 3050); X = cancel search; LB / RB = section;
  Start = Settings (lobby); Y = accept a party invite only while the lobby screen is clear (not on this screen).
  Controller CAS `"GamemodesMinimalKeys"` (L127, L642-689) at `Enum.ContextActionPriority.High` (3000), bound only while
  shown, sunk only when `binder:Key` used the key: Return / KeypadEnter = Play, C / ButtonX = Cancel, Q / ButtonL1 = Prev,
  E / ButtonR1 = Next, Up / Down = rows. Other priorities around it: party keys `"Inkwave.PartyKeys"` 3045 (P / J / N /
  ButtonY), lobby 3050, bundle card 3060, settings Back 3100, party screen 3102.
- Footer hints (keyboard / pad only; none on touch or phones): Enter / A "Play" or "Switch", C / X "Cancel search",
  Q E / LB RB "Section", Backspace / B "Back" (`RefreshHints` L967-988).

## 6. Touch / phone / console scaling today

- **Minimal frame:** `Kit.fit(root, canvas, onMode)` (MinimalKit L698-745): Desktop canvas 1920 × 1080, Fit =
  min(W / 1920, H / 1080); **Phone when the root is under 500 px (pt) tall** (`MinimalStyle.PhoneHeight 500`, no touch
  check): canvas 1097 × 507, Fit = min(W / 1097, H / 507); `GamemodesMinimal.layout(r, "Phone")`: section tabs, rows of
  one section (60 px), 3 facts, 17 px small text, taps ≥ 56 px. Letterboxes on 4:3 / narrow phones (the scrim covers).
  No TV rule.
- **InkShot board (rollback):** `Screen` is a scale-built 16:9 board (`UIAspectRatioConstraint 1.7778`), `Backdrop`
  2 × 2 never Active; `UiScale.Attach` keeps strokes (`BaseThickness`), `UIShadow` (`BaseBlur` / `BaseOffset`) and
  `FitLine` labels at min(W / 1920, H / 1080). No phone or TV layout of its own.
- **Touch targets:** every GuiButton under a bound screen is `UiFx.BindAll`ed (hover ×1.04, press ×0.95, cues, ring,
  touch hit areas up to `MinTouchSize 44` px on touch devices).
- **Lobby HUD devices** (`HudPolished.detect` L439-457, for reference): gui `ForceDevice` override; TV =
  `GuiService:IsTenFootInterface()` → ×`TvScale 1.12` inside `TvSafe 0.9`; touch + no keyboard under `PhoneHeight 500` =
  Phone (bottom row ×1.5, coins ×1.4 of ×0.8), else Tablet; else PC. PartyLayout: Phone < 500 pt, TV board ×0.92.
- **TouchDeviceGuard** (InputConfig attribute, default on; `false` = rollback) keeps `InputController:GetDevice()` from
  flickering back to KeyboardMouse on phones; LobbyController's gamepad `Select` uses that device, the Minimal binder uses
  `Kit.inputKind()` (`UserInputService:GetLastInputType()`).
- **FinalSettings UI Scale:** setting `UiScale` (SettingsConfig: number, default 1, 0.8-1.2) → `DisplaySettingsController.
  UiScaler` gives each child of every root GuiObject a `SettingsUiScale` (grows only until it touches its root; `Board` /
  `Canvas` only shrink; ≥ 98 % wide/tall parts skipped), except ScreenGuis with `UiScaleSelf = true` (LobbyScreen,
  MatchmakingScreen). GamemodesScreen has no `UiScaleSelf`: today the Minimal `Canvas` only shrinks below 1.

## 7. Party tiles (the lobby's squares beside PLAY)

- **Template** `StarterGui.UI.LobbyScreen.Screen.Party` (Frame, transparent, `UIAspectRatioConstraint 2.12`): Size
  (0.05521, 0.0463) = **106 × 50 design px**, Position (0.58594, 0.8287) = centre (1125, 895) of 1920 × 1080, ZIndex 6.
  - `Me` (Frame 50 × 50, x 0.236 of the row): background #1A1A1A (26, 26, 26), UICorner, UIStroke 2 px #666666
    (`BaseThickness 2`) with a UIGradient, UIShadow black 65 % (`BaseBlur 5`, `BaseOffset (0, 7)`); child `Headshot`
    (ImageLabel 92 %, y 0.48; attr `SampleImage rbxassetid://132848446092332`).
  - `InviteBtn` (ImageButton 50 × 50, x 0.764; same fill / stroke / shadow): child `Plus` (ImageLabel 32 %, ImageColor3
    106, 106, 106). Gap 6 px.
- **Size / place:** gui `PartySize = 1.25` (HudPolished Defaults L304-323, `PartySize = 1` code default; `HudPolished.size`
  L500-511 clamps 0.5-2; a phone keeps max(1, PartySize / 1.5)); the row's **left edge hooks to PLAY's right edge** and
  scales from there (L1959-1966), `BottomDrop 18` lowers the bottom row with it.
- **Headshot:** HudPolished sets `Party.Me.Headshot.Image = rbxthumb AvatarHeadShot 150` of `LocalPlayer.UserId`
  (L1045, `HudPolished.Headshot` L75). No `GetUserThumbnailAsync`; the Matching Bar uses AvatarBust 420.
- **"+":** HudPolished L1699-1705 → `HudPolished.openParty()` (L130-141) → `PartyController:Open()` (L401: Enabled, not a
  match server, screen bound) → `LobbyController:OpenScreen("Party")` (PartyScreen: Menu −3 = DisplayOrder 37, Fade,
  OpenWipe = true, Lighting "PartyBlur" 12) — else SoonBubble "Party".
- **PartyController switches** (module attributes, auto-recovery): `RowStyle = "Heads"` (D15: every member's head;
  `"Two"` = your headshot + "+"), `ToastOverMenus = true` (invite card may show over menus, never during a search),
  `Enabled` absent (= on; `false` makes it inert and "+" says Soon!), `KeyHints` absent (off). Max party **4**
  (`PartyModel.MaxSize`, `QueueConfig.Party.MaxSize`, `PartyRow.MaxHeads`). Keys (lobby only): P opens / closes the party
  **only while the lobby screen is shown with nothing over it** (`lobbyClear`, L105) — so P does nothing on the Gamemodes
  screen; J / N answer an invite.
- **Heads + crown:** `PartyController.PartyRow` (L32-187): on every `PartyUpdated`, `row:Set(state.Members)` clones `Me`
  per other member (`PartyMember<n>`, headshot rbxthumb, pitch = InviteBtn.X − Me.X), pops it (UIScale 0 → 1, 0.28 s Back
  Out), glides the "+" after the last head (0.2 s Cubic Out), hides the "+" at 4/4, shrinks a leaver (0.16 s Cubic In);
  the leader's square wears `PartyCrown` (rbxassetid://132326869194996, colour 255, 210, 31, pos (0.86, −0.02),
  size (0.42, 0.28), rot 12, pop 0.25 s Back Out) once the party has 2+; a `PartyHit` button on every head opens the party.
- **Reusable API for a new screen:** `PartyRow.new({ Lobby = function() return <gui> end, Open = function()
  PartyController:Open() end })` finds the first descendant named `Party` with children `Me` (holding `Headshot`) and
  `InviteBtn`, then `row:Set(PartyController:GetState().Members)` on `PartyController.Changed`. It does not set your own
  headshot and it marks runtime parts `LobbyRuntime`. PartyController only drives the LOBBY's row (`Lobby = lobbyGui`),
  so a second row on the new screen is 🆕 (small).

## 8. UI motion helpers a new screen can use

| Module | What it gives |
|---|---|
| `Client.UI.UiFx` | `Button(button, opts)` (hover 1.04 / press 0.95, cues UiHover / UiClick, drips, gamepad ring, touch hit area; `handle.Activated` / `StateChanged`), `BindAll(root)` (UiScreens binds every GuiButton of a screen: pictures must not be buttons), `Activate`, `Select`, `FirstSelectable`, `LinkSelection(list, "Horizontal"/"Vertical", wrap)`, `LinkGrid`, `Shine(target, { Period, Width, Strength, Rotation, Sweep, Easing, Mask })`, `Gradient` / `ShadeSequence`, `SetText` (also the Shadow copy), `PlaySound`, `Sounds` (UiOpen, UiClose, UiBack, UiConfirm, UiError, UiSplatIn, UiSplatClear…), `Timing`. Module attr `HonorReducedMotion = false` (motion plays for everyone) |
| `Client.UI.InkSplat` | `TimeScale = 4` (all ink at ¼ speed); `land(t, preset, sign)` with `Presets` Splat / Panel / Stamp / Dot / Wipe, `landEnd`, `dry`, `punch`, `burst`, `scaled`, `drops`, `layer(parent, name, z)`, `Spray.new(layer)` |
| `Client.UI.SplatWipe` / `UiScreens.OpenWipe` | the SPAWN splat wipe (`Play({ Color, Hold, Speed, Skip })`, `coverTime`, `spawnSpeed`); OpenWipe = the menu version (attrs above) |
| `Client.UI.CardShine` | Legendary band: `attach(picture)`, `step(picture, since, shown)`, `offset(since)`; Period 2 s, Pass 0.8 s, Strength 0.9, Rotation 20 |
| `Client.UI.SoonBubble` | `show(button, opts)`, `clear`, `pose`, `shake`, `endTime` |
| `Client.UI.MinimalKit` | K1-K10 (MinimalStyle.Motion: K1 scrim 0.18 / content 0.22 outCubic, rise 16, stagger 0.03, blur 12), `motion()` clock, `fader`, `reveal`, `fxButton` / `fxCard` / `fxTabs` / `fxToast`, `blur` (Lighting "MinimalBlur"), `fit`, `wire`, `inputKind`, `setHints` |
| `LobbyScreen.HudPolished.Motion` | pure curves: `land`, `dry`, `punch`, `burst`, `press` (0.93 → 1.06 → 1), `pop`, `shake`, `wob`, `drop`, easing set, `val / valTo` (tweens without TweenService), timings `Open` (M1), `Quick` (M2), `Exit`, `Focus`, `Light`, `Spawn` |
| `UIController.Menus.Model.SettingsMotion` (FinalSettings) | data `T.<Moment>.<Part> = { Time, Style, Dir, Delay, Stagger, … }`, `info`, `tween`, `ease`, `at`, `bump`, `Fade` |
| Others with the same pattern | `UpdateListController.UpdateListMotion` (Val clock), `PassController.Missions.MissionsMotion` / `MissionsInk`, `ShopPage.ShopMotion` / `ShopInk`, `WeaponsMotion`, `EquipController.EquipMotion`, `InventoryController.InventoryMotion` / `InventoryInk`, `LobbyScreen.HudMissions` (Motion inside) |
| Old Gamemodes binder's own motion (GamemodesModel) | hover: lift 6 design px, ×1.04, title → yellow (255, 226, 64), press ×0.97 held 0.12 s, follow rate 18/s; press splash lime (178, 240, 44); entrance: headers `Stamp` at 0, cards `Splat` at (0.02 + 0.03 × (index − 1)) × 4 s, party `Panel` at 0.8 s, Back at 0.88 s (index = order in `GamemodesModel.Cards`, where the arcade cards are 6-8) |

Rules from the user's notes that apply: splats on bar buttons at the bar's LEFT end, on click only, in the button's own
colour; hide a not-yet-usable action (pop it in) instead of a disabled copy.

## 9. Specs that pin today's screen, and the rollback switches

| Spec | What it pins |
|---|---|
| `Tests.Lobby["GamemodesScreen.spec"]` (25) | finds ONLY `StarterGui.UI.GamemodesScreen` with `Version == "InkShotGamemodes"` (no draft fallback since 11-13; else the whole spec skips); template: Version, `Figma "962:26 Gamemodes"`, Design 1920 × 1080, `Matchmaking true`, `Enabled false`, `IgnoreGuiInset true`, `ScreenInsets DeviceSafeInsets`, `ZIndexBehavior Sibling`, `ResetOnSpawn false`, Scaler 4,123 / 4277262801; 8 cards under `Screen.Competitive` / `Screen.Arcade` with ModeId / QueueId / Playable false; CTF art + texts ("Steal the enemy flag to score!", `ArcadeChip.Label "ARCADE"`); `Screen.BackBtn`, `Screen.Version`, `Screen.Party.Me` + `Invite1-3`; SEARCHING chips; controller behaviour (queue + quick Back, Soon, headshot, 1v1 default, entrance, hover) on a clone **without** `Minimal` |
| `Tests.Lobby["GamemodesMinimal.spec"]` (23) | base gui = the live `GamemodesScreen` (any Version); frame = its `Minimal`, else `Drafts.LobbyMinimal.GamemodesScreen.Minimal`, else `GamemodesMinimal.build`; frame shape, phone layout, model rules vs QueueConfig, dispatcher (`Style "Current"`, `LobbyStyle` off), G4 / G5 / G7 / G16 / G17, `BackAfterQueue`, and MatchmakingController `HideUnder` |
| `Tests.UIKit["UiScreens.spec"]`, `["Contracts.spec"]` | 27 screens with unique DisplayOrders; `Keys.UiScreens` has 27 names (`GamemodesScreen` among them) |
| `Tests.UIKit["OpenWipe.spec"]` | `ScreenPolicy.rule("GamemodesScreen").OpenWipe == true` |
| `Tests.Loading["TeleportScreen.spec"]` | ORDERS `GamemodesScreen = 45`; uses it as "a screen under the teleport screen" |
| `Tests.Lobby["LobbyFlow.spec"]` | `Open "Gamemodes"` → Screen `"GamemodesScreen"`, stack `{ "Lobby", "Gamemodes" }`; Back allowed for Gamemodes / Pass |
| `Tests.Lobby["LobbyHudPolished.spec"]`, `["LobbyHudNew.spec"]`, `Tests.Social["PartyClientR2.spec"]` | PLAY / the Gamemodes tab call `Open("Gamemodes")`; leader-only bubble; Deploy rollback |
| `Tests.Lobby["Matchmaking.spec"]` | MatchmakingController / banner (HideUnder cases live in GamemodesMinimal.spec) |

Latest runs on record: Lobby/GamemodesScreen 25/0, Lobby/GamemodesMinimal 23/0 (11-13 06:20Z, after the dead-spec edits).

**Rollback switches (one value each):**
| Switch | Where | Today | Effect |
|---|---|---|---|
| `LobbyStyle` | attr on `Shared.Config.MinimalStyle` | absent (= "Minimal") | `"Current"`: every lobby screen binds its pre-10-29 design (Gamemodes → InkShot binder + OpenWipe + Pop) |
| `Style` | gui attr on GamemodesScreen | absent | `"Current"`: this screen alone → InkShot binder |
| `BackAfterQueue` | gui attr | absent | `true`: the 10-20 quick Back after a queue |
| `Matchmaking` | gui attr | `true` | `false`: Minimal shows "Off"; InkShot cards say Soon! |
| `HideUnder` | gui attr on MatchmakingScreen | absent (code `"GamemodesScreen"`) | `""`: the bar docks over Gamemodes again |
| `SpawnAction` | gui attr on LobbyScreen | `"Matchmaking"` | `"Deploy"`: PLAY = Equip frame + deploy |
| `Enabled` | gui attr on MatchmakingScreen | `true` | `false`: the bar never shows (searches still run) |
| OpenWipe `Enabled` / `Speed` / `Hold` | attrs on `UiScreens.OpenWipe` | true / 3 / 0.1 | false = old fade / pop; 1 / 0.35 = old pace |
| `QueueConfig.Deployment.Mode` | code | `"LobbyAndMatch"` | `"SinglePlace"`: matchmaking off |
| PartyController `Enabled` / `RowStyle` | module attrs | on / `"Heads"` | false = inert ("+" Soon!) / `"Two"` |

## 10. What a replacement must keep working

- **Names:** keeping the ScreenGui named `GamemodesScreen` keeps `Keys.UiScreens.GamemodesScreen`, ScreenPolicy (45,
  Menu, OpenWipe), `LobbyFlow.ScreenNames.Gamemodes`, InputRouting Back, the 27-screen specs and TeleportScreen.spec. A new
  name means editing all of them.
- **Controller ↔ binder contract** (what GamemodesController calls; missing methods warn once): `bind(gui, actions)` with
  `actions = { Queue(card, queueId), Cancel(), Join(card), Soon(button), Back() }`; binder `SetHeadshot`, `SetRotation`,
  `SetVersion`, `SetSearching`, `Reset`, `Prepare`, `PlayEntrance`, `Step(dt, serverNow)`, `GetDefault`, `Press(name)`,
  `Inspect`, `Destroy`; optional `SetMatchmaking`, `SetProfile`, `SetPreferred`, `Key`; fields `Design`, `StayOpen`.
  `GamemodesScreen.bind` errors if the template lacks BackBtn, Version, Party.Me, Party.Invite1-3 or any of the 8 cards
  (→ "could not bind", inert screen), so the new design needs its own binder (or a relaxed one).
- **ShowsSearch / HideUnder:** if the new screen does not show the search itself, it must NOT set gui `ShowsSearch`
  (then the bar docks over it); if it closes after a queue, the bar lands 0.17 s after it hides.
- **Leader-only:** PLAY's D7 bubble stays in HudPolished; the server refuses non-leaders regardless.
- **Map vote:** the lobby hotbar GAMEMODES tab becomes VOTE while a lobby vote takes ballots (HudPolished `SetVote`) and
  opens the vote; LobbyFlow `PullLobbyIntoRoundEnd = false` keeps lobby players' menus open through round ends.
- **DevBridges (Studio):** `GamemodesController.DevBridge` "State", "Mount", "Unmount", "Open", "Back", "Press"
  <name or path>, "Queue" <queueId>, "Searching", "Matchmaking" <bool>, "Rotation" <state>, "Entrance" (L945-1003; the
  Minimal binder's Press takes `Row_<Card>`, `Play`, `Cancel`, `Back` / `BackBtn`, `Tab_<i>`; the older memory recipe
  `Press "TeamDeathmatchCard"` only works with the InkShot binder); `MatchmakingController.DevBridge` "Join"
  <queueId> (e.g. `"Duels1v1"`: many test recipes rely on it; Duels must stay queueable even if the screen drops them),
  "Leave", "Press" "CancelBtn", "Status", "Found", "Notify"; `LobbyController.DevBridge` "Action" "Deploy" (presses PLAY
  → opens Gamemodes), "Open" <route>, "Press" { Screen, Path }; `PartyController.DevBridge`.
- **Analytics:** no client hook. Server `AnalyticsService.RobloxEvents` (LIVE 11-13 04:49Z) logs QueueTime / MatchFill /
  TeleportFailed keyed by QueueId: keep the same QueueIds through `MatchmakingController:Join`.
- **Admin:** nothing references the Gamemodes screen (admin bar `mode` / `startround` drive the lobby rotation only).
- **Party invites over the screen:** `ToastOverMenus = true` lets the invite card (its own ScreenGui at 61) show over it.
- **Preload:** `UiPreload` warms every picture of bound screens (hidden parts too) after the bind: new card art is covered.
- **Close on touch:** Esc is never bound and the new design has no BACK: on phones / tablets nothing could close the
  screen today except Play → Found. A touch close path is 🆕 (e.g. tap outside the cards; the map vote's click-outside
  close is a precedent).

## 11. Facts about the new design against this code

- The new Figma (still `reference/gamemode_selector/page/stills/check_figma.png`) is the old InkShot board's **arcade row**
  plus its party row: the old `Screen.ArcadeHeader` (Icon, Label{Shadow, Text} reading "COMPETITIVE", LineLeft /
  LineRight; 1212 × 24 at y 616) and `Screen.Arcade` (1212 × 210 at centre y 747; cards ≈ 393 × 210, each with
  `ArcadeChip` "ARCADE", `SearchChip`, `SearchGlow`, `Title` / `Subtitle` Text + Shadow, art layers). In the still the
  header sits at y ≈ 431, the cards ≈ 390 × 206 at y ≈ 459-665 (x ≈ 356-745 / 765-1155 / 1175-1565) and the two party
  tiles ≈ 97 px squares at x ≈ 857-955 / 965-1064, y ≈ 857-954 (measured by eye-level pixel scans of a still that may
  be upscaled from the user's 1240 px screenshot: ±3 px). The lobby's tiles are 50 px (×1.25 = 62.5 px drawn).
- Copy check: the still's CTF subtitle reads "Race to the final weapon to win!" (Gun Game's line); the live texts are
  "Steal the enemy flag to score!" (InkShot card, pinned by GamemodesScreen.spec) / "Steal the enemy flag to score"
  (Minimal row).
- Today's user picks that a 3-card design would reverse or keep (state reversals with dates): G4 stay open after Play
  (10-29), G5 close 1.2 s after Match found, G6 bar hidden under the screen, G7 default TDM, G16 pad keys, G17
  double-click (Lobby Minimal 10-29/30); the InkShot design's quick Back (10-20) is one switch away (`BackAfterQueue`).

---------------------------------------------------------------------------------------------------------------------------

## Final table

| Element | Live field / system | Range / unit / default | Status |
|---|---|---|---|
| Header "★ CLASSIC GAMEMODES ★" | InkShot template `Screen.ArcadeHeader` (Icon, Label{Shadow, Text}, LineLeft / LineRight) — text today "COMPETITIVE"; Minimal `Sec_Arcade.Label` "ARCADE" | static text; old header 1212 × 24 design px at y 616; still ≈ y 431 | ✅ parts exist / 🆕 text + place in the new template |
| Capture the Flag card | `CaptureTheFlagCard` → `QuickCaptureTheFlag` → `MatchmakingController:Join` | 4v4, MaxPlayers 8, MaxHumans 4, party ≤ 4, JoinInProgress, MapPool nil (Tidewater) | ✅ data / 🆕 binder |
| Team Deathmatch card | `TeamDeathmatchCard` → `QuickTeamDeathmatch` | same as CTF | ✅ / 🆕 binder |
| Free For All card | `FreeForAllCard` → `QuickFreeForAll` | no teams, 8 players, MaxHumans 4, party ≤ 4, MapPool {TestingMap} | ✅ / 🆕 binder |
| ARCADE chip | static "ARCADE" (InkShot `<Card>.ArcadeChip.Label`, FitLine); "arcade" = `arcadePlaylist` (MaxHumans + JoinInProgress + NextMatchVote) | text | ✅ |
| Card searching / found look | `MatchmakingController:GetState()` `{ State, QueueId, StartedAt, Reason }` + `StateChanged`; InkShot `SearchChip` "SEARCHING m:ss" + `SearchGlow` | 8 states; m:ss from server time; refresh 0.25 s | ✅ data / 🆕 on the new cards |
| Party me-tile | lobby `Screen.Party.Me` (Frame #1A1A1A, stroke 2 px #666666 + gradient, shadow blur 5 (0, 7)) + `Headshot` = rbxthumb AvatarHeadShot 150 of LocalPlayer.UserId; crown when leading a 2+ party | 50 × 50 design px in the lobby (PartySize 1.25 → 62.5); still ≈ 97 px | ✅ data / 🆕 tile on the new screen |
| Party "+" tile | `HudPolished.openParty()` → `PartyController:Open()` → `OpenScreen("Party")` (wipe), else SoonBubble "Party"; hidden at 4/4 (PartyRow) | party 1-4 | ✅ / 🆕 (opening Party replaces the selector; Back lands on the lobby) |
| Other members' heads | `PartyController:GetState().Members` + `Changed`; `PartyRow.new({ Lobby, Open })` + `row:Set(members)` | 0-3 extra heads | ✅ API / 🆕 second PartyRow |
| Open | PLAY (gui `SpawnAction "Matchmaking"`), F / pad X, GAMEMODES tab (VOTE during a vote) → `LobbyController:OpenScreen("Gamemodes")` → LobbyFlow → `UiScreens:Show("GamemodesScreen")` | DisplayOrder 45, Menu (exclusive, modal, frees cursor); no wipe while `Minimal` shows, else OpenWipe Speed 3 / Hold 0.1 (≈ 0.8 s) | ✅ |
| Close | Backspace / pad B (`"Inkwave.Lobby"` 3050) → LobbyFlow Back; Minimal BACK; Found + 1.2 s; `BackAfterQueue` + 0.25 s; returns to the lobby (quick pop M2) | Esc never bound; Minimal no out-transition; non-minimal Pop out 0.16 s | ✅ keys / 🆕 touch close (no BACK in the design) |
| Pad focus | `LobbyController.Defaults["GamemodesScreen"] = binder:GetDefault()`; Show `Select` on Gamepad; Minimal: blank SelectionImageObject + own lime K6 ring; UiFx white 3 px ring elsewhere | default = searched > last queued > TDM | ✅ / 🆕 nav for 3 cards + 2 tiles |
| Phone layout | Minimal `Kit.fit`: Desktop 1920 × 1080 / Phone 1097 × 507 when root < 500 px tall; InkShot 16:9 board + UiScale; touch hit areas ≥ 44 px | PhoneHeight 500 | ✅ kit / 🆕 layout of the new board |
| Console / TV | no TV rule in either Gamemodes binder (HudPolished / Matching Bar: TvScale 1.12 in TvSafe 0.9; PartyLayout TV 0.92) | — | 🆕 |
| UI Scale setting | SettingsConfig `UiScale` via UiScaler (`SettingsUiScale` on widgets; Board / Canvas shrink only) unless gui `UiScaleSelf = true` | 0.8-1.2, default 1 | ✅ |
| Live counts per mode | none on the client; server-only `OpenMatches` (Humans per open match), `QueueService:CountHumans` (this server) | — | 🔧 new server system |
| Estimated wait | `QueueStatus.EstimatedWait` arrives while searching; dropped by `MatchmakingModel.public` | seconds | 🆕 small client work |
| Map line | `GamemodesModel.Minimal.Modes[].Map` (CTF / TDM "Tidewater", FFA "Testing Map"); `MapPictures.For` | static | ✅ static / 🔧 live map of the match you'd join |
| Lobby round strip | Net `RotationStateChanged` (lobby's own round), kept by the controller; `GamemodesModel.strip` | Phase / MapId / ModeId / RoundEndsAt | ✅ data / 🆕 UI (not in the new design) |
| Party size | `PartyController:GetState().Count / InParty / IsLeader / Full`; bar line "PARTY · N PLAYERS" | 1-4 | ✅ |
| Matching Bar after a queue | `MatchmakingScreen` (54); stays down under GamemodesScreen while gui `ShowsSearch = true` (`HideUnder`); else docks ×0.8 over menus; lands 0.17 s after a menu's Back | — | ✅ |

## Not confirmed

- Nothing was read from a running Studio (closed / unreachable since 14:59Z). Every "live" fact is the 11-12 14:39Z
  auto-recovery copy plus the pushes recorded since (checksums matched). If someone changed a template or attribute in
  Studio without a record after 11-12 14:39Z, this map misses it: re-check with `inspect_instance` on
  `StarterGui.UI.GamemodesScreen`, `ReplicatedStorage.Shared.Config.MinimalStyle` and `StarterGui.UI.LobbyScreen.Screen.Party`
  before building.
- UICorner radii and the `Plus` / card image asset ids were not decoded by my offline reader (property types it does not
  parse); take them from Figma or Studio.
- The new design's pixel sizes in §11 are approximate (a still, ±3 px), not Figma node values.
- Behaviour of the party invite card (PartyToast) while the Gamemodes screen covers the lobby HUD it anchors to was not
  checked.
