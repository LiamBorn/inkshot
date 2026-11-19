# SELECT A MODE: code map of the live mode picker (read-only)

Written 2026-11-17 for the plan of the Figma **SELECT A MODE** frame (NewInkShot page, GROUP 2242:3129), a new look for
the live **GamemodeSelector** (`StarterGui.UI.GamemodesScreen`, gui Version "GamemodeSelector", live in WIP since
2026-11-13 23:15Z, not published). No Studio / MCP call was made; no file other than this one was written.
Status: ✅ live · 🆕 small client work · 🔧 a new system, or a change to a shared module / the server.
`KEY:line` → **Sources used** at the end.

**Code state.** The whole-place script dump of 2026-11-14 02:36Z. Every script cited is the LIVE one of the audit's
final pass 2 (~05:10Z, `audit_cleanup/lead/compare_final2.txt`): GamemodesController 3192859517 and MatchmakingController
3272771336 are the selector's after-checksums; LobbyController 3045770531 is the dump's. The selector's records
(`gamemode_selector/build/binder/code`, `lead/code`, `lead/after`, `specs/code`) are byte-identical to the dump (cmp).
Nothing in `reference/` after 11-14 changes these scripts (11-15..17 = Figma boards and plans). Template / module
attributes: `dump/extras.json` (same dump). The one later change on this path, PartyToast (the invite card; live
2406276730 ≠ dump), is not cited.

## 1. How the screen is picked and opened

| Element | Live code | Default · range | Status |
|---|---|---|---|
| Screen | `StarterGui.UI.GamemodesScreen` = `Keys.UiScreens.GamemodesScreen` (KEYS:292) = `LobbyFlow.ScreenNames.Gamemodes` (LF:112) = `GamemodesController.ScreenName` (GC:116). Gui attrs (extras.json): Version / Design "GamemodeSelector", Figma "1761:1111 GamemodeSelector", DesignWidth / DesignHeight 1920 / 1080, Matchmaking, ShowsSearch, UiScaleSelf = true, switches §8 | 281 descendants | ✅ |
| Dispatcher | `binderModule(gui)` GC:266-289: Version "GamemodeSelector" → child `GamemodesSelector`; else a gui with a `Minimal` child (no `Style "Current"`, MinimalStyle on) → `GamemodesMinimal`; else `GamemodesScreen` (InkShot). Lazy pcall require, retried 2 s later (GC:193-213). `bind` GC:724-755 calls `Screen.bind(gui, ACTIONS)`; a throw = one warning "could not bind", the screen stays inert | — | ✅ |
| actions | `{ Queue(card, queueId), Cancel(), Join(card), Soon(button), Back() }` GC:628-644 → `:Queue` GC:1125-1153 (`MatchmakingController:Join`), `:Cancel` GC:1179-1192 (`:Leave`), `:Back` GC:1099-1110 (`LobbyController:Back`) | — | ✅ |
| Binder API, always called (missing = warn once, GC:450-468) | `bind(gui, actions) -> binder`; fields `Design`, `StayOpen` (GC:419, 743); `SetHeadshot(url)` GC:744, `SetRotation` GC:745, `SetVersion` GC:494, `SetSearching(queueId, text)` GC:593, `GetDefault()` GC:507, `Reset()` GC:763 / 792, `Prepare()` GC:775, `PlayEntrance()` GC:818, `Step(dt, serverNow)` GC:820, `Press(name)` GC:1214, `Inspect()` GC:1246, `Destroy()` GC:708 | — | ✅ |
| Called only if present | `SetMatchmaking(state, serverNow, { Off, Refused })` GC:538-575, `SetPreferred(card)` GC:772, `SetProfile` GC:495, `Key(name)` GC:679-703, `HandleBack()` GC:1115-1120. The selector has them all, plus `Hover / Focus / SetDevice / Refit / SetParty` for specs (GS:1845-2230) | — | ✅ |
| LobbyController's hooks | pad default `LobbyController.Defaults["GamemodesScreen"] = binder:GetDefault` (GC:355-365 → LC:578-585, used LC:634-636); B / Backspace asks `GamemodesCall("HandleBack")` (LC:2289, 3574-3585) | — | ✅ |
| PLAY | `LobbyScreen.Screen.SpawnBtn` → HP:1741-1775: gui `SpawnAction "Matchmaking"` (live attr; LC:2714-2721) → a party member who isn't the leader gets PLAY's pop + "Your party leader starts the match" and the screen stays shut (HP:146-159, 1752-1757) → `Has("Gamemodes")` (LC:2700-2707) → `spawnPress()` + `actions.Open("Gamemodes")` (HP:1762-1763) | — | ✅ |
| Other ways in | F / pad X on the lobby = a PLAY click (LC:2246-2251); hotbar GAMEMODES tab HP:1663-1670 (opens the VOTE during a lobby map vote; no leader check); `LobbyController:OpenScreen("Gamemodes", { Wipe? })` LC:3149-3159; `GamemodesController:Open()` GC:1081-1095; DevBridge GC:963-1020 | — | ✅ |
| Flow | `LobbyFlow.open` LF:305-339: `backToLobby` + push → stack `{ Lobby, Gamemodes }`; `showScreen` LC:594-662 → `UiScreens:Show` (US:492-579), `Select` = the default on a pad; going back = no wipe (LC:603, 639) | — | ✅ |
| Layer / order | ScreenPolicy SP:106: Menu, Order 5 → **DisplayOrder 45**; Menu = Exclusive (the lobby HUD hides), FreeCursor, Modal (SP:75); Pop In 0.24 / Out 0.16 s (SP:145) | 45 | ✅ |
| SPAWN open wipe | rule `OpenWipe = true`; skipped only when the gui has a VISIBLE `Minimal` child (US:82-93, 543-546); the gui goes up under the cover (US:548-562). OpenWipe module attrs (live): Enabled true, Style "Full", Hold 0.1, Speed 3 (code defaults OW:72-73; rollback Speed 1 / Hold 0.35) ≈ 0.8 s click → open | Speed 3 · Hold 0.1 | ✅ |
| Entrance timing | on Shown: `Reset`, `SetPreferred`, `Prepare` (the first pose, under the ink) GC:757-783; `PlayEntrance` once OpenWipe's phase is Clearing / Done (GC:314-324) or 3 s after Shown (GC:119, 813-819); presses are ignored until the open lands (GS:1173-1175) | EntranceTimeout 3 s | ✅ |
| New Version "SelectAMode" | (a) import to Drafts, then swap INTO `UI.GamemodesScreen` (keep the name) and park today's as **`Drafts.GamemodesScreen_Selector`** (keeps GamemodeSelector*.spec running, §9); (b) ScreenGui props as today (Enabled false, ResetOnSpawn false, IgnoreGuiInset, ScreenInsets DeviceSafeInsets, ZIndexBehavior Sibling), numeric DesignWidth / DesignHeight, ShowsSearch, UiScaleSelf, Matchmaking; **no `Minimal` child**; exactly one `Party`; (c) one dispatcher line in GC:270-277 (`Version == "SelectAMode"` → a new child binder; if it fails to load, the fall-through binders throw on this tree → inert screen); (d) a binder with the API above (a fork of GamemodesSelector plus a new Layout; GamemodesMotion's clock and SelectorFly reuse as they are). LobbyController, LobbyFlow and MatchmakingController have nothing Version-specific | — | 🆕 template + binder + Layout |

If the new tree kept the selector's names (§10) the existing binder would bind it, but card geometry, the header and the
horizontal party row are hard-coded in GamemodesLayout (GL:16-78) and pinned by GamemodeSelectorLayout.spec: tall cards,
a title and a bottom-left party column need a new Layout module (and a binder fork).

## 2. The queues

| Card idea | QueueId (QueueConfig) | Teams · seats | Humans max | Party cap | Bots / wait | Maps | Drop-in |
|---|---|---|---|---|---|---|---|
| Capture the Flag | `QuickCaptureTheFlag` (QC:255-264) | 4v4 · 8 | 4 (QC:123) | 4 | bots fill the rest; **no wait** (`ARCADE_REAL_PLAYER_FIRST` false, QC:131): the lowest-scoring open match of the same mode, else a new match at once | MapPool nil → the mode's quick-play maps (MS:279-299) = TidewaterPlaza today | ✅ JoinInProgress (QC:122) |
| Team Deathmatch | `QuickTeamDeathmatch` (QC:245-254) | 4v4 · 8 | 4 | 4 | same | same (Tidewater) | ✅ |
| Free For All | `QuickFreeForAll` (QC:267-272) | none · 8 | 4 | 4 (`FFA_PARTY_SIZE`, QC:134) | same | `{ TestingMap }` | ✅ |
| 1v1 | `Duels1v1` (QC:275) | 1v1 · 2 | 2 | 1 | waits **12 s** for a real opponent, then bots (`COMPETITIVE_FILL "RealFirst"` QC:105, `REAL_PLAYER_WAIT` QC:109, `duelPlaylist` QC:223-229) | `Starter1v1` (quick-play maps if missing, MS:294-297) | — |
| 2v2 | `Duels2v2` (QC:276) | 2v2 · 4 | 4 | 2 | same | `Starter2v2` | — |
| 3v3 | `Duels3v3` (QC:277) | 3v3 · 6 | 6 | 3 | same | `Starter3v3` | — |
| 4v4 | `Duels4v4` (QC:278) | 4v4 · 8 | 8 | 4 | same | `Starter4v4` | — |

- Duels are round-based (DuelMode, DM:3-20): no respawns in a round, first to 3 round wins (best of 5), 60 s rounds, a
  5:00 clock. The arcade cards play normal matches, then a next-match vote on the same server (QC:531 NextMatchVote).
  The Starter maps are Duel-only maps installed in ServerStorage.Maps (`Tests.Maps.StarterArenas.spec` header; the dump
  has scripts only, so not re-read).
- On no card: `QuickTurfWar` (4v4, QC:243) and `QuickGunGame` (FFA solo, QC:273), queueable by id, availability
  unconfirmed (Catalog.IsPlaylistAvailable); Ranked* off (`RankedConfig.Enabled` false: QC:23-24, QR:69-70); Dev* StudioOnly.
- **Who can join:** lobby servers only (MC:324, 1003-1006). Client: Queueable and not StudioOnly (MMo:314-320), 0.6 s
  between joins (MC:82, 1017-1020). Server: only the party leader (`NotLeader`, QCore:256-259); the whole party must fit
  MaxPartySize (`PartyTooLarge`, QCore:269-271); every member present and not in a custom lobby, a match or the lobby's
  running round (QR:87-97); no ready-up (QC:421). A search ends after 900 s (QC:442); Found → teleport 3.0 s (QC:466).
- **Duels 2v2 / 4v4 from a button today: no.** The live selector has only CTF / TDM / FFA (GL:20-46); "no Duels /
  Ranked on this screen (their queues stay)" is the user's **D5** pick of 11-13 (CONTRACT:313-316). Only the parked
  rollback `Drafts.GamemodesScreen_Minimal` still has Duels rows and cards (`Duo2v2Card → Duels2v2`, `Squad4v4Card →
  Duels4v4`, GM:43-46), plus Studio's `MatchmakingController.DevBridge:Invoke("Join", "Duels2v2")` (MC:1150).
- The server is ready for a Duels card: the selector reads each card's `QueueId` attribute before its Layout id
  (GS:232), so 1v1 / 2v2 / 4v4 → Duels1v1 / 2v2 / 4v4 is template attributes plus copy. Catches: the binder writes the
  CTF / TDM / FFA subtitles from GL (GS:362-369); `GamemodesModel.cardForQueue` (GM:436) knows only the old Duel card
  names, so G7's "last queued" default falls back to TDM. Mapping to Duels reverses D5: say so with dates.
- Correction to `select_a_mode_screen/NOTES.md`:59: 2v2 / 4v4 do exist (Duels2v2 / Duels4v4, no UI). The 10v10 / 20 is
  the LOBBY rotation on TestingMap (RotationConfig MinTeamSize 10), not matchmaking: matchmade TDM / CTF are 4v4 (8 seats,
  at most 4 humans).

## 3. Search state on a card

| Element | Live code | Default · range | Status |
|---|---|---|---|
| State API | `MatchmakingController:GetState()` → `{ State, QueueId, StartedAt (server time), Reason }` (MC:1059-1064, MMo:765-767); `.StateChanged` (MC:78, fired MC:851); `:Join(queueId)` MC:999-1037; `:Leave()` MC:1040-1057. States Idle, Requesting, Searching, AddingBots, Starting, Found, Teleporting, Cancelled (MC:31-32) | — | ✅ |
| Feed | GC listens to StateChanged and refreshes every `SearchTick` 0.25 s while shown → `SetMatchmaking(state, serverNow, { Off, Refused })` (GC:122, 538-594, 825-828); Off = no controller or gui `Matchmaking = false` (GC:573) → the cards say Soon! (GS:1208-1212) | 4 Hz | ✅ |
| Card mapping | SEARCHING = Requesting / Searching / AddingBots / Starting; FOUND = Found / Teleporting (GS:53-54); the card is found by QueueId (GS:916-927); `applySearch` GS:876-915 | — | ✅ |
| SEARCHING chip | `Text.SearchChip { Label "SEARCHING", Clock }` 140 × 22 px, top 12 / right 12 (GL:48); m:ss = serverNow − StartedAt, whole seconds (GS:1715-1732, SK:278); ARCADE → SEARCHING pop (GMo:114-122). Duels' "Adding bots…" (after 12 s) shows only on the Matching Bar (MMo:355) | — | ✅ |
| MATCH FOUND! | `Text.FoundChip` 126 × 22 (GL:48); SEARCHING → FOUND + a card bump 1.06 → 1 (GS:906-910; GMo:123-128) | — | ✅ |
| Lime ring | `SearchGlow` = card + 6 px, UIStroke 3 px #B2F02C, corner 13 (GL:49); in 0.16 s after 0.12 s (GMo:119); steps aside under the Selected look (GMo:66, 73) | — | ✅ |
| Close after Found | `FoundHold` 1.2 s (GC:126 = GM:393) → `HandleBack()` first (GC:835-844) → the close with the fly-in; fallback inside `Reset` (GS:1907-1915) | 1.2 s | ✅ |
| Fly-in to the Matching Bar | `SelectorFly.start(card, gui, opts)` SF:86: a CanvasGroup copy in its own ScreenGui at MatchmakingScreen.DisplayOrder + 1 = 55 (GS:1447-1450, SF:105), aimed at the bar's card (`Fly.target` SF:42-85, via `MatchingBar.layout`); gui attr `Leaving = true` at 0.04 s (GS:1350-1352, 1468-1471) → the bar lands at once, undocked (MC:244-252, 280-289) | Fly 0.30 s Cubic In; total 0.42 s (GMo:142-149) | ✅ |
| Bar under the screen | `MatchmakingController.HideUnder = "GamemodesScreen"` (MC:93) + gui `ShowsSearch = true` (MC:280-289, 383-392): the bar stays down while the screen shows; else it lands `LandAfterMenu` 0.17 s after a menu's Back (MC:83). Bar = `UI.MatchmakingScreen`, DisplayOrder 54 (SP:134) | — | ✅ |
| Press → queue | mouse down / touch down / pad A / Enter = M3 + the E6 splat, `actions.Queue` 0.12 s later (GS:1237-1270; GMo:91-98); the searched card again = Cancel, by any member (GS:1214-1222); another card = a re-queue (server ends the old search "Requeued", QCore:325) | — | ✅ |
| Refused | `Join` false → "Couldn't start the search" for 2.2 s (GC:1132-1137) → a SoonBubble with a shake over the pressed card (GS:1880-1888) | 2.2 s | ✅ |
| Leader-only | a member who isn't the leader (`PartyController:LeaderStartsMatch` PC:469-471; GS:1193-1203) → bubble "Your party leader starts the match" (GMo:182), no queue (GS:1226-1231); the server refuses anyway (`NotLeader`) | SoonBubble hold 1.35 s, no shake | ✅ |

## 4. Party

| Element | Live code | Default · range | Status |
|---|---|---|---|
| Template names | `Screen.Board.Content.Party { Me { Selected, Headshot }, InviteBtn (ImageButton) { Selected, Plus } }`, UIScale "Scale" on both (GSS:403-407); squares 100 px, 8 apart, top y 854, a centred row (GL:59, 74-78) | — | ✅ |
| Other members | `PartyController.PartyRow` clones `Me` as **`PartyMember2..4`** (not Member1-3), each with `Headshot` and a `PartyHit` TextButton (PR:35-50, 131); the binder wires them (GS:593-695) and keeps the row centred, 0.20 s Cubic Out (GS:683-690) | 0-3 extra heads | ✅ |
| How PartyRow finds it | `gui:FindFirstChild("Party", true)` = the FIRST descendant named Party (PR:90); heads are placed by an **X-Scale pitch only** = InviteBtn.X − Me.X (PR:103, 128, 163) | — | ✅ horizontal only |
| Crown | `PartyCrown` ImageLabel rbxassetid://132326869194996, colour (255, 210, 31), pos (0.86, −0.02), size (0.42, 0.28), rot 12, pops 0.25 s Back Out (PR:22-23, 52-83), on the leader's square **only once the party has 2+** (PR:121-123; Edit copy GS:718-743) | solo = no crown | ✅ |
| "+" | → `PartyController:Open()` (GS:1271-1300) → `LobbyController:OpenScreen("Party")` (PC:401-409); false → a Soon! bubble; hidden at 4 / 4 (PR:167, the hide-until-usable rule) | — | ✅ |
| Headshot | rbxthumb AvatarHeadShot 150 of LocalPlayer (GC:123, 744 → GS:1846-1851) | — | ✅ |
| Back from Party | D22 `LobbyFlow.PartyOverGamemodes = true` (LF:97-100): Party opened while Gamemodes is on top stacks `{ Lobby, Gamemodes, Party }` (LF:332-335); PartyController's own CAS B / Backspace at 3102 → `Close` → `LobbyController:Back` (PC:411-417, 519-525, 661-662) → back on the selector, no wipe | rollback: false | ✅ |
| Party size cap | 4: `QueueConfig.Party.MaxSize` (QC:407), `PartyModel.MaxSize` (PM:22), `PartyRow.MaxHeads` (PR:24); per-queue MaxPartySize in §2 | 1-4 | ✅ |
| Switches | PartyController module attrs (live): `RowStyle "Heads"`, `ToastOverMenus true`, `Enabled` absent = on (PC:84-93; extras.json); the selector always shows heads (`row:Set`, GS:764-778) | — | ✅ |

## 5. Leaving

| Element | Live code | Default · range | Status |
|---|---|---|---|
| Backspace / pad B | LobbyController CAS `"Inkwave.Lobby"` priority **3050** (LC:137-138, 2337-2345) → `runAction("Back")` LC:2253 → `InputRouting.allowed("Back")` on "Gamemodes" (IR:66-73) → `GamemodesCall("HandleBack")` (LC:2289) → `GamemodesController:HandleBack()` (GC:1115-1120) → the binder's `HandleBack` = `startClose("key")` (GS:2083-2085) | — | ✅ |
| The close | M7: cards drop right to left; header, squares, X, inks and backdrop fade; `actions.Back()` at 0.18 s (0.12 s with the fly-in), total 0.32 / 0.42 s (GS:1425-1530; GMo:131-150). UiScreens' Hide fires Hidden at once and Pops out 0.16 s (US:459-490); the binder steps its own tail after Hidden (GS:1535-1546); a refused Back brings the screen back after 0.5 s (GS:1508-1533) | — | ✅ |
| Red X | `CloseX` ImageButton (under `Screen`), switch **CloseX "Touch"** / "All" / "None" (GS:451-462); not Selectable (pad uses B, GS:316); press = M8 (×0.90 → 1) then M7 (GS:1440; GMo:152-157); 64 px at 24 / 24 (PC, tablet), 46 px at 8 / 12 (phone) (GL:138, 151) | Touch | ✅ |
| Backdrop click | a MOUSE click outside `Content`'s absolute rect closes; a touch tap does nothing (D3; GS:1805-1817, 2098-2106) | — | ✅ |
| Esc | never bound (IR:11) | — | ✅ |
| Screen keys | CAS `"GamemodesMinimalKeys"` at `ContextActionPriority.High` (3000) while shown (GC:656-703): Return / KeypadEnter = press the lit card or square, C / ButtonX = stop the search; Q / E / Up / Down pass (GS:2062-2081). Neighbours: party keys 3045 (P / J / N / Y), settings Back 3100, Party screen 3102 | — | ✅ |

## 6. Backdrop and blur

| Element | Live code | Default · range | Status |
|---|---|---|---|
| Backdrop switch | gui `Backdrop` (GS:336-370, 1553-1573): **"Purple"** (live) = the 2 × 2 `Backdrop` frame + UIGradient #382970 → #251A4B → #140F2D, `Fill.Glow` + corner splats `SplatBL` / `SplatBR` (GL:210-217); "Figma" = the `FigmaBackdrop` picture; **"Dim"** = black at BackgroundTransparency 0.2 (80 %) over the live lobby + a blur | Purple | ✅ |
| The selector's blur | "Dim" makes `Lighting.BlurEffect` **"GamemodesBlur"** (Size 0) at bind (GS:352-359); Size = 12 × the backdrop's alpha while not Hidden (GS:1571-1573), 0 at rest / hidden (GS:1415-1418). No TweenService: it rides the backdrop value (open: at once under the wipe; close: 0.18 s after 0.10, GMo:138) | 12 | ✅ switch |
| Other lobby blurs (same idea) | `PartyBlur` (PC:601-611, 663-666, 671-684: gui attr `Blur` 12, 0.15 s Quad, one instance reused), `UpdateListBlur` (ULC:211-232; Size 6 / 0.15 s, ULM:183), `MinimalBlur` (MinimalKit `Kit.blur`, MK:1300-1340), `EquipBlur` (EquipController), `InkShotSettingsBlur` (SettingsInkShot:2009-2010), `MapVoteBlur` (MapVotingScreenV2:335), `InkMenuBlur` (Menus.Overlays.Backdrop:18, under the camera) | — | ✅ |
| What is behind | the 3-D lobby and your avatar (showScreen keeps it for this screen, LC:608-611); the lobby HUD is hidden by the exclusive Menu layer; a Lighting blur blurs the 3-D world only, never GUIs | — | ✅ |
| Light tint + white square-grid overlay | none: "Dim" is a fixed 80 % black (GS:1558). Needs a tint value / switch and a tiled grid ImageLabel (Figma: ui-resources Checkerboard Alt grid, white 0 % top-right → 31 % bottom-left; `select_a_mode_screen/NOTES.md`:19-21) | — | 🆕 |

## 7. Device layouts

| Element | Live code | Default · range | Status |
|---|---|---|---|
| Detect | `Layout.detect` GL:93-108 (binder GS:376-396): gui `ForceDevice` / `SetDevice` wins ("TV" = Console); TenFoot → Console; touch without a keyboard: height < **500 pt** → Phone, else Tablet; else PC. Re-run on AbsoluteSize, LastInputType and switch changes (GS:1819-1832) | PhoneHeight 500 | ✅ |
| Board | Board UIScale "Fit" = min(W / 1920, H / 1080) of the safe area (DeviceSafeInsets) (GL:134; GS:422) | — | ✅ |
| Content block | `Content` 1212 × 536 at board (960, 685.5) (GL:17); its UIScale "Scale" = k: PC k = UI Scale; **Console 0.9 × 1.12 = 1.008** × UI Scale, subtitles ×1.2; **Tablet** fills 90 % W / 84 % H, centred (960, 540), subtitles ×1.25; **Phone** fills the width under a 70 pt X row with 8 pt edges, subtitles hidden, header ×1.15, X 46 pt; PC / Console are clamped to stay on screen (GL:129-207; GS:425-426) | — | ✅ |
| UI Scale setting | SettingsConfig `UiScale`: number, default 1, 0.8-1.2 (SET:94). Gui `UiScaleSelf = true` → DisplaySettingsController.UiScaler leaves the screen alone (USR:23-37, 64-68); the binder reads it itself (gui attr `UiScale`, else `SettingsController:GetValue`, clamped; SK:239-256) and re-fits on `Settings.Changed("UiScale")` (GS:1834-1843); it grows PC / Console and only shrinks touch (GL:127-128) | 1 · 0.8-1.2 | ✅ |
| Touch | no hover; a tap presses on touch-down (GS:1069-1080) | — | ✅ |
| UiFx defaults | UiScreens `UiFx.BindAll` gives every GuiButton hover ×1.04 / press ×0.95 / ring / drips (US:274); the binder turns them off per button with `Kit.quiet` (SK:258-266; GS:310-317, 633-634) and a blank SelectionImageObject (the Selected look is the focus) | — | ✅ |
| Same rules elsewhere | lobby HUD `HudPolished.detect` (HP:439, PhoneHeight 500 HP:77, TvScale 1.12 in TvSafe 0.9 HP:312-313); PartyLayout (PL:22-27, TV ×0.92); MatchmakingScreen attrs PhoneHeight 500, PhoneScale 1.25, TvScale 1.12, TvSafe 0.9 | — | ✅ |
| The new frame (tall cards, title, bottom-left party column) | GamemodesLayout holds the old frame's geometry only (GL:16-78) | — | 🆕 new Layout module |

## 8. Motion (GamemodesMotion) and the switches

- **Data shape** (GMo:17-183): `Motion.T.<Moment>.<Part> = { T, S = "Linear" | "Quad" | "Cubic" | "Sine" | "Back" (1.2) |
  "RobloxBack" (1.70158), D = "In" | "Out" | "InOut", Delay?, From?, To?, Stagger? }` plus plain numbers. Moments:
  `Open` (M1 from the wipe's reveal: Glow, SplatFade / SplatPop, LabelFade / LabelDrop, StarPop / StarSpin, Lines,
  CardDelay 0.10 + CardStagger 0.06, CardFade / CardRise 40 / CardScale 0.94, art, TitleFade / TitleStamp 1.18,
  Subtitle, Chip, SquareDelay 0.34 / SquareStagger 0.05, CloseXFade / CloseXSlide, Shine (E4), FocusAfter 0.45, Total
  0.62); `Hover` (SelectedFrom 0.85, SelectedPop 0.22 s RobloxBack Out, SelectedFade 0.08, BodyFade 0.08 after 0.04,
  Grow ×1.04 in 0.10, RingAside); `Leave`; `Lift` (the rollback hover); `Press` (Steps ×0.96 → 1.05 → 1, PickAfter
  0.12); `Ink` (E6: 1.45 × the card height, 10 % in from the left end, Land 0.12 Back, Hold 0.35, Dry 0.42); `Search`;
  `Found` (CloseAfter 1.2); `Close` (CardDrop, Header, Squares, CloseX, Inks, Backdrop, LobbyBackAt 0.18, Total 0.32;
  Fly, FlyFade, FlyRingOut, OthersDrop, BarLandAt 0.04, FlyLobbyBackAt 0.12, FlyTotal 0.42); `CloseXPress`; `Squares`
  (Grow, PlusTurn 90° in 0.20 Back, Press); `Party` (HeadPop, Recentre, PlusHide, Crown*); `LeaderBubble`.
- **Engine:** `Motion.ease(style, dir, u)` GMo:207-220; `Motion.info(spec)` → TweenInfo GMo:223-238; `Motion.clock()`
  → `clock:val(v0)` → `a:to(target, spec, extraDelay?)`, `a:tween(...)`, `:set`, `:target`, `:busy`;
  `clock:after(t, fn)`, `:cancel`, `:clear`, `:busy`, `:step(dt)` from the binder's Step (GMo:240-432). No
  TweenService, so specs and frozen captures are deterministic. A new screen can keep this engine and bring its own
  `T` table (a sibling module of the same shape keeps GamemodeSelectorMotion.spec green).
- **Switches** (gui attributes; defaults GS:62-63, read live by `switch()` GS:327-330; Backdrop / HoverStyle / CloseX /
  Copy / ForceDevice / UiScale / SearchChip / PreviewSize re-apply on change, GS:1827-1832): `Backdrop` Purple | Figma |
  Dim · `HoverStyle` Outline | Lift · `OpenShine` · `ClickSplat` · `FlyIn` · `SearchChip` · `CloseX` Touch | All | None
  · `Copy` Fixed | Figma (subtitles from GL:28, 36, 44) · `Matchmaking` · `ForceDevice` · `UiScale` · `PreviewSize`
  (Edit previews). Live values = the defaults (extras.json).

## 9. Specs that pin this screen

| Spec (live bytes / checksum) | What it pins | With a new Version "SelectAMode" |
|---|---|---|
| `Tests.Lobby["GamemodeSelector.spec"]` (56,498 / 3456790366) | template = `UI.GamemodesScreen` with Version "GamemodeSelector", else `Drafts.GamemodesScreen_Selector`, else skip (GSS:95-110, 289); every CONTRACT §4 name and class (GSS:390-418), geometry ±2 px, the binder's behaviour | runs on the parked copy if it is named `Drafts.GamemodesScreen_Selector`, else skips (silent loss of coverage) |
| `…GamemodeSelectorFlow.spec` (20,615 / 544260919) | names kept (Keys, ScreenNames, ScreenName, HideUnder, InputRouting Back), DisplayOrder 45 + OpenWipe + Pop, no `Minimal` child, D22, the dispatcher (GSF:62-96, 309-340) | same finder: the parked copy or a skip; its policy / D22 / name checks still pass |
| `…GamemodeSelectorLayout.spec` (23,815 / 4122209245), `…GamemodeSelectorMotion.spec` (29,079 / 1751314664) | every GamemodesLayout constant and fit; every GamemodesMotion row | pass while those modules stay as they are: put new numbers in NEW modules |
| `Tests.Lobby["GamemodesMinimal.spec"]` (37,803 / 1398326783) | `baseGui()` = `UI.GamemodesScreen` when its Version ≠ "GamemodeSelector", else the parked Minimal gui (GMS:80-90) | **BREAKS**: "SelectAMode" ≠ "GamemodeSelector", so it clones the new gui (the 11-13 swap problem again, `gamemode_selector/build/specs/SWAP_IMPACT.md`) → patch line 80 |
| `…GamemodesScreen.spec` (29,763 / 1960341172) | Version "InkShotGamemodes" live, else the parked `Drafts.GamemodesScreen_Minimal` (GSc:71-80) | passes |
| `UIKit["UiScreens.spec"]` (18,763 / 3053079892), `UIKit["Contracts.spec"]` (25,510 / 2367758726), `Core["Contracts.spec"]` | **27 screens** with unique DisplayOrders (UiScreens.spec:32-43, Contracts.spec:341-346); every template has numeric DesignWidth / DesignHeight (UiScreens.spec:290-291) | pass if the ScreenGui keeps the name `GamemodesScreen` and the two attributes; a new ScreenGui name makes 28 → fail |
| `UIKit["OpenWipe.spec"]`, `Loading["TeleportScreen.spec"]` (ORDERS GamemodesScreen = 45, :44), `Lobby["LobbyFlow.spec"]`, `LobbyHudPolished.spec` / `LobbyHudNew.spec` / `Social.PartyClientR2.spec` (PLAY → `Open("Gamemodes")`) | rule, order, route, PLAY path | pass (name kept) |

Last full run on record: 9,357 / 0 / 95 (11-14 ~05:10Z) and the on-screen playtest of 11-14 13:33Z
(memory `gamemode-selector-build.md`).

## 10. Risks and names to keep

- **Keep the ScreenGui name `GamemodesScreen`.** Menu DisplayOrders 36-45 are all taken (SP:95-118), and 45 is shared
  with the code-built `CrateOverlay` / `CrateFeedToast` (CrateController.CrateOverlay:59, CrateFeedToast:20; an old low
  note). A new screen = Keys + ScreenPolicy + LobbyFlow.ScreenNames + InputRouting + HideUnder + the 27-screen pins.
- **LobbyController is at its local limit** (194-195 / 200 top-level locals: LC:167, 1663, 3147, 3429): any hunk there
  must use module fields. A new Version needs none (`GamemodesCall` is generic).
- **PartyRow assumes a horizontal row** (X-Scale pitch PR:103, 128, 163; the binder's centring GS:683-690, 1668; the Edit
  `rowHere` GS:697-762). A vertical column ("+" above Me) gives pitch 0: the heads stack on Me and the "+" slides onto
  Me. 🔧 PartyRow needs a UDim2 (Y) pitch (it also drives the lobby's row; specs PartyLayout / PartyClientR2), or the
  new binder places the heads itself. `FindFirstChild("Party", true)` takes the first `Party`: keep exactly one.
- **Crown rule:** the Figma shows a crown on a solo player; the game shows it only on the leader of a 2+ party
  (PR:121-123). A decision for the plan.
- **Names the binder and specs need** (if reused): `Backdrop { UIGradient, Fill { Glow, SplatBL, SplatBR }, FigmaBackdrop }`,
  `Screen.Board (UIScale Fit).Content (UIScale Scale) { Header { LineLeft, StarLeft, Label { Shadow, Text }, StarRight,
  LineRight }, ClickInk, Cards { CaptureTheFlagCard, TeamDeathmatchCard, FreeForAllCard }, Party { Me { Selected,
  Headshot }, InviteBtn { Selected, Plus } } }`, `CloseX` (+ UIScale Scale); each card: `Shadow`, `Body` (a CanvasGroup,
  GS:236-237), `Selected`, `Text { Title, Subtitle, ArcadeChip, SearchChip { Label, Clock }, FoundChip }`, `SearchGlow`
  (GSS:390-418; GS:218-298). No `Cards` or a missing card = `error` → an inert screen (GS:84-96).
- **Import gotchas** from the 11-13 build (memory): `card.Selected` is GuiButton's boolean (use FindFirstChild); no
  `Base*` attributes under the UIScale-fitted Board (they scale twice); TextSize is whole; UIGradient multiplies
  BackgroundColor3 (white base); quiet every new GuiButton (UiFx.BindAll).
- **No `Minimal` child** directly under the gui, or the open wipe and Pop are skipped (US:82-93; GSF:334-340).
- **ShowsSearch / Leaving:** keep gui `ShowsSearch = true` while the cards show the search (else the bar docks over the
  screen), and set `Leaving` during a fly-in close (MC:244-289).
- Card geometry, card order and the subtitles live in GamemodesLayout and are spec-pinned: don't edit them in place
  (they are the rollback's).
- Presses are ignored until the open lands (GS:1173-1175): a click during the ~0.8 s wipe does nothing (by design).
- 1v1 / 2v2 / 4v4 → Duels reverses D5 (11-13); Duels wait 12 s for a real player and play rounds (§2); the bar labels
  them "1V1" / "2V2" / "4V4" (MMo:329-347).
- Owed on the live selector (memory): phone / tablet / pad on real devices, a 2-account party test, publish.
- **Unconfirmed:** the Starter maps in ServerStorage.Maps today (scripts-only dump; the spec says installed);
  QuickTurfWar / QuickGunGame availability; PartyToast's newer live copy (not read).

## Sources used

Unless noted, `reference/audit_cleanup/dead_code/dump/src/` (dump of 2026-11-14 02:36Z; file `s<checksum>_<bytes>.lua`;
index `audit_cleanup/dead_code/status_0236Z.tsv`; template / module attributes `dump/extras.json` + `tree.json`).

| Key | Script (StarterPlayerScripts.Client.… unless noted) | File |
|---|---|---|
| GC / GS / SK / SF | Controllers.GamemodesController / .GamemodesSelector / .SelectorKit / .SelectorFly | s3192859517_47807 / s1049392008_79045 / s3472769441_9260 / s1729187022_6617 (= `gamemode_selector/build/lead/after`, `binder/code`) |
| GMo / GL / GM | .GamemodesMotion / .GamemodesLayout / .GamemodesModel | s1228300478_18682 / s2143697804_10633 / s3595922709_29117 |
| LC / LF / IR | Controllers.LobbyController / .LobbyFlow / .InputRouting | s3045770531_148224 / s1317661359_19401 / s1160459010_4416 |
| HP | LobbyController.Screens.LobbyScreen.HudPolished | s2898045874_117133 |
| MC / MMo | Controllers.MatchmakingController / .MatchmakingModel | s3272771336_46913 / s4083142430_30269 |
| PC / PR / PM / PL | Controllers.PartyController / .PartyRow / .PartyModel / .PartyLayout | s2612422567_31050 / s1197052624_6787 / s2076338749_10824 / s1792543623_4928 |
| US / SP / OW | Controllers.UiScreens / .ScreenPolicy / .OpenWipe | s3569715094_30785 / s2929453656_12632 / s857187326_10754 |
| USR / SET / KEYS | DisplaySettingsController.UiScaler / Shared.Config.SettingsConfig / Shared.Types.Keys | s44336519_11434 / s3665448808_8062 / s2950668167_20514 |
| QC / QCore / QR / MS / DM | Shared.Config.QueueConfig / Server QueueService.QueueCore / MatchmakingService.QueueRules / MatchmakingService / Modes.DuelMode | s721448806_31132 / s774010967_22810 / s1714155867_4929 / s674761718_76974 / s1462625104_17672 |
| ULC / ULM / MK | UpdateListController / .UpdateListMotion / UI.MinimalKit | s2878105986_26278 / s3249383249_14786 / s3124902407_52084 |
| GSS / GSF / GSL / GSM | Tests.Lobby GamemodeSelector / …Flow / …Layout / …Motion .spec | s3456790366_56498 / s544260919_20615 / s4122209245_23815 / s1751314664_29079 (= `gamemode_selector/build/specs/code`) |
| GMS / GSc | Tests.Lobby GamemodesMinimal.spec / GamemodesScreen.spec | s1398326783_37803 / s1960341172_29763 |
| UiScreens.spec / Contracts.spec / TeleportScreen.spec | Tests.UIKit / Tests.UIKit / Tests.Loading | s3053079892_18763 / s2367758726_25510 / s1965308286_13542 |
| CONTRACT | the selector build's contract (user picks D1-D23 §8) | `reference/gamemode_selector/build/CONTRACT.md` |
| — | live checksums at ~05:10Z; the swap's spec impact; the Figma board notes | `audit_cleanup/lead/compare_final2.txt`; `gamemode_selector/build/specs/SWAP_IMPACT.md`; `select_a_mode_screen/NOTES.md` |
